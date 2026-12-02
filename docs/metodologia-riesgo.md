# Metodología de gestión de riesgos — Faro

> Responde a la sección 2.2 del enunciado. Toma como referencia ISO/IEC 27005
> y NIST SP 800-30, adaptada al contexto de ArcaNube. Implementada en
> `app/models/risk.rb` y `app/services/risk_calculator.rb`.

## 1. Clasificación y tipología de activos

Catálogo cerrado de valores en `AssetType` (seleccionable, no texto libre):
Servicio cloud, Base de datos, Infraestructura de pagos, Aplicación web,
Proveedor externo. Cada activo tiene además una **criticidad** (`Asset#criticality`:
baja/media/alta) y un propietario (`Asset#owner`).

Adicionalmente, cada riesgo se clasifica por **categoría** (`Risk#risk_category`:
acceso, proveedores, continuidad, datos, resiliencia) — esta clasificación no
la pide el enunciado explícitamente, pero es la que alimenta el gráfico por
categoría del panel (ver más abajo) y agrupa los riesgos por el tipo de "trabajo" que
representan para la organización.

### Catálogo de vulnerabilidades (NVD)

La vulnerabilidad de cada riesgo se elige de un catálogo cerrado (`Vulnerability`,
desplegable en el formulario), no de texto libre — evita que cada persona
describa la misma vulnerabilidad con palabras distintas. El catálogo combina:

- CVEs reales del **NVD** (nvd.nist.gov), con su CVSS y severidad oficial,
  cacheados en `db/seed_data/vulnerabilities_nvd.json` (actualizable con
  `rails nvd:refresh`) para no depender de la disponibilidad de la API en
  tiempo de ejecución.
- Vulnerabilidades **internas** sin CVE (fallos de proceso: falta de MFA,
  revisión de accesos, pruebas de restauración) — igual de reales en un
  registro de riesgos, solo que no tienen un identificador público.

### Catálogo de amenazas (MAGERIT v3 / ISO 27005)

La amenaza de cada riesgo también se elige de un catálogo cerrado (`Threat`,
cargado de `db/seed_data/threats.csv`), agrupado por origen como en MAGERIT:
desastres naturales, de origen industrial, errores y fallos no intencionados y
ataques intencionados. Incluye, entre otras, secuestro de dominio/DNS, robo de
credenciales/cuentas, phishing e ingeniería social, ransomware, caída de
proveedor TIC, error humano, acceso no autorizado y fuga de datos. Cada entrada
lleva su referencia (p. ej. MAGERIT v3 [A.30]), **marcada para verificar**
contra el texto oficial, como el resto del contenido normativo.

El detalle concreto se recoge aparte en «Escenario de la amenaza» (opcional),
p. ej. «Campaña de phishing dirigida a agentes de soporte». Al migrar las
amenazas de texto libre, ese texto pasó a ser el escenario y cada riesgo se
asoció a la amenaza del catálogo que le corresponde; los que no correspondían
a ninguna quedaron en «Otra (revisar)».

Los activos se clasifican con el catálogo de tipos de la página **Activos**
(Gestor de riesgos y Admin), que incluye también «Equipamiento físico»,
«Dominio/DNS» e «Identidades y cuentas».

## 2. Escalas de probabilidad e impacto

Escala 1–5 para ambas dimensiones, consistente con el uso más extendido en
ISO 27005 y MAGERIT:

| Valor | Probabilidad | Impacto |
|---|---|---|
| 1 | Rara (menos de 1 vez cada 5 años) | Insignificante |
| 2 | Improbable | Menor |
| 3 | Posible | Moderado |
| 4 | Probable | Mayor |
| 5 | Casi segura (mensual o más frecuente) | Catastrófico |

Los niveles 4–5 de impacto se ancoran, cuando aplica, en los criterios de
severidad de incidente de la propia DORA (RTS de clasificación de incidentes)
— esto refuerza el crosswalk: un mismo hecho (p. ej. caída del proveedor
cloud) se valora con el mismo criterio de gravedad que usaría el regulador.

## 3. Método de cálculo del riesgo

```
score = probabilidad × impacto     (rango 1–25)
```

Implementado como columna generada por PostgreSQL (`t.virtual ... stored: true`
en la migración de `risks`), nunca recalculada a mano — evita inconsistencias
entre lo guardado y lo mostrado.

**El riesgo inherente se valora sin considerar ningún control**, tampoco los
que ya existían antes del análisis. Esos controles se registran en la pestaña
de controles con estado `existing` y se reflejan en el residual: así un mismo
control no se cuenta dos veces (una al rebajar el inherente y otra al
calcular el residual).

## 4. Niveles de criticidad

| Nivel | Rango de score |
|---|---|
| Bajo | 1–4 |
| Medio | 5–9 |
| Alto | 10–15 |
| Crítico | 16–25 |

Los límites están parametrizados por organización en `RiskMethodologyParam#risk_level_thresholds`
(con un valor por defecto en `RiskMethodologyParam::DEFAULT_THRESHOLDS`), no
hardcodeados — una organización distinta podría usar una matriz 3×3 con otros
límites sin cambiar el código.

## 5. Criterios de aceptación del riesgo

**Apetito de riesgo de ArcaNube: solo se trata obligatoriamente el riesgo Crítico.** Por debajo de ese
nivel, el riesgo se considera dentro del apetito de la organización (aceptable), sin que eso excluya
tratarlo igualmente si el `risk_owner` lo considera oportuno.

| Nivel | Criterio |
|---|---|
| Bajo | Aceptable sin acción adicional. |
| Medio | Aceptable, con justificación documentada del `risk_owner` (`inherent_rationale`/`residual_rationale`) por si se revisa más adelante. |
| Alto | Aceptable dentro del apetito de riesgo; se recomienda tratamiento pero no es obligatorio. |
| Crítico | **Único nivel que exige tratamiento obligatorio**, con plazo (`treatment_deadline`) y validación formal del rol `validator` antes de poder cerrarse o aceptarse. |

## 6. Estrategias de tratamiento

`Risk#risk_treatment_strategy`: **Aceptar** (riesgo dentro del apetite de la
organización; exige `acceptance_owner`, el responsable de la aceptación) ·
**Mitigar** (reforzar o añadir controles — la estrategia más común) ·
**Evitar** (eliminar la actividad o proceso que genera el riesgo) ·
**Transferir/Compartir** (traspasar el riesgo a un tercero vía contrato o seguro).

### Regla de reducción del riesgo residual (no arbitraria)

El punto que el profesor advirtió explícitamente: *"no será suficiente asignar
valores de probabilidad e impacto de forma arbitraria"*. La regla implementada
en `RiskCalculator#suggested_residual`:

1. Solo cuentan los controles asociados que ya operan: `status: existing`
   (ya estaban antes del análisis) o `implemented` (aplicados como
   tratamiento). Uno `planned` todavía no reduce nada. Esto es intencional: es la razón por la
   que el **paso 9 de la demo** (reevaluar tras el tratamiento) cambia el
   resultado una vez que el control pasa de planificado a implementado.
2. Se usa la **mayor** efectividad entre los controles existentes o implementados de cada
   tipo (no arbitraria en el sentido de ser la más favorable y, por tanto, la
   más defendible ante una auditoría exigente).
3. Controles **preventivos, detectivos y directivos** reducen la
   **probabilidad**: efectividad alta → −2 niveles, media → −1 nivel,
   baja/ninguna → 0 (piso en 1). Los **directivos** (políticas, contratos,
   requisitos exigidos a proveedores) actúan antes del incidente, orientando
   cómo se trabaja, y por eso se tratan como los preventivos.
4. Controles **correctivos/de recuperación** (backup, continuidad) reducen el
   **impacto**, con la misma regla de niveles.

Esta separación (preventivo/detectivo/directivo vs. correctivo/recuperación) es lectura
estándar de ISO 27005 y NIST SP 800-30: un control que previene o detecta
reduce la probabilidad de que el incidente ocurra; un control que permite
recuperarse reduce las consecuencias cuando ya ocurrió.

La sugerencia solo **pre-rellena** los campos de "Evaluación residual" — el
valor que se guarda siempre es el que la persona confirma, nunca uno impuesto
en silencio.

En la pestaña se ven **tres valores a la vez**, para que la trazabilidad quede
explícita: el **inherente** (el que se fijó al crear el riesgo, nunca cambia),
el **sugerido** (recalculado en cada carga de la pestaña a partir de los
controles existentes/implementados — nunca se guarda por sí solo) y el
**confirmado** (vacío, "Sin confirmar", hasta que la persona guarda un valor —
solo ese es el que cuenta para el nivel de riesgo real del sistema). La razón
de separar sugerido de confirmado: el cálculo es una fórmula mecánica que no
sabe si, por ejemplo, un control recién implementado todavía no fue probado en
producción — por eso el enunciado exige que una persona dé la última palabra,
nunca el algoritmo solo.

### Riesgo residual objetivo (campo adicional)

Campo adicional sugerido por el propio enunciado: `target_residual_likelihood`/
`target_residual_impact`, definidos al planificar el tratamiento (antes de
ejecutarlo), para comparar después con el residual real medido — distingue
"lo que planeamos lograr" de "lo que efectivamente logramos".

El objetivo debe ser **alcanzable por la regla**: coincide con el residual que
sugeriría el cálculo si los controles planificados se implementaran con la
efectividad esperada que tienen registrada. Si se quiere un objetivo mejor, hay
que añadir o reforzar controles, no fijar un valor más bajo. La explicación del
objetivo se recoge en las acciones de tratamiento (`treatment_actions`).

## 7. Criterios de validación, revisión y seguimiento

- **Validación**: un tratamiento solo se considera validado con evidencia
  objetiva (`validation_evidence`, ej. "prueba de failover ejecutada el 18/12,
  12 minutos de recuperación") **y** aprobación del rol `validator` — no basta
  con marcar "Aprobado" sin evidencia adjunta.
- **Revisión**: la periodicidad de `next_review_date` se define según la banda
  de criticidad **residual** actual (o la **inherente**, si todavía no hay
  residual confirmado): Crítico → mensual, Alto → trimestral, Medio →
  semestral, Bajo → anual. Se recalcula **cada vez que el riesgo se evalúa**
  (al crearlo y al cambiar la probabilidad o el impacto, inherentes o
  residuales), con esa fecha como última revisión, y también al aprobar o
  rechazar la validación.
- **Responsables**: el responsable del riesgo (cualquier perfil salvo
  Consulta) gestiona su riesgo de la evaluación al tratamiento —pestañas 1 a 6,
  incluido el responsable de tratamiento— y lo envía a validación; no puede
  validarlo (segregación de funciones), ni marcarlo «Validado», «Cerrado» o
  «Aceptado», ni cambiar su propio responsable. Mientras está **pendiente de
  validación**, el riesgo queda en solo lectura para el responsable del riesgo y
  el de tratamiento: para modificarlo, el validador debe rechazarlo. Gestor de
  riesgos y Admin pueden seguir editándolo.
- **Archivo**: los riesgos **no se eliminan**. El Gestor de riesgos o el Admin
  los archivan con un motivo obligatorio (se registra quién y cuándo) y pueden
  desarchivarlos. Un riesgo archivado sale de la lista, el panel, la matriz y
  las notificaciones, pero se conserva con sus controles, notificaciones e
  historial: sigue accesible por enlace en solo lectura, se consulta con el
  filtro «Archivados» (que también lo incluye en la exportación) y el archivo
  queda en la Auditoría y el Historial.
- **Seguimiento**: los tratamientos con `treatment_deadline` vencido sin
  validación se calculan vía el scope `Risk.overdue_treatments` (no una
  columna booleana que quedaría desactualizada) y alimentan tanto el
  dashboard como las notificaciones in-app.

## 8. Política de acceso y contraseñas

El acceso a Faro protege la información del propio registro de riesgos, por
lo que se aplican estos controles (Devise, `config/initializers/devise.rb` y
`app/models/user.rb`):

| Control | Regla |
|---|---|
| Longitud | Mínimo 8 caracteres, máximo 128. Se exige al fijar o cambiar la contraseña; las cuentas anteriores conservan la suya hasta el siguiente cambio. |
| Complejidad | Debe incluir al menos una mayúscula, una minúscula y un carácter especial (`User`, validación de formato). Se exige en el mismo momento que la longitud: al crear la cuenta o al cambiar la contraseña. |
| Caducidad | La contraseña caduca a los **30 días** de su último cambio (`password_changed_at`). Configurable con la variable de entorno `PASSWORD_EXPIRES_AFTER_DAYS`. |
| Cambio obligatorio | Con la contraseña caducada, tras iniciar sesión solo se puede definir una nueva, **distinta de la actual**, o cerrar sesión. |
| Bloqueo | Tras **5 intentos fallidos** la cuenta se bloquea; el cuarto fallo avisa de que queda un intento. Se desbloquea sola a los **15 minutos**. |
| Inactividad | La sesión caduca a los **30 minutos** sin actividad (configurable con `SESSION_TIMEOUT_MINUTES`) y hay que volver a iniciar sesión. No hay opción «Recordarme», para que la caducidad valga siempre. |
| Usuarios inactivos | No pueden iniciar sesión, y desactivar a alguien cierra su sesión abierta. |

Al crear la columna `password_changed_at`, las cuentas existentes empiezan a
contar desde ese momento en lugar de quedar caducadas de golpe. Los usuarios
de demostración del seed fijan la fecha en el día en que se ejecuta
`db:seed`, para que no caduquen durante una presentación.

## Catálogo normativo: duplicidades, complementarios y específicos

La página **Catálogo** clasifica cada requisito de ISO/IEC 27001 y de DORA
según su relación con el otro marco (`NormativeCatalog`):

- **Duplicidad**: tiene una correspondencia de equivalencia **total**; un mismo
  control cumple ambos.
- **Complementario**: tiene una correspondencia **parcial**, o comparte un
  control del catálogo unificado con requisitos del otro marco; la ISO aporta
  evidencia, pero uno de los dos exige más o algo distinto.
- **Específico**: no tiene equivalente en el otro marco, o es el lado que exige
  de más en una correspondencia **inexistente** (p. ej. las TLPT de DORA, art.
  26, frente a la revisión independiente de ISO A.5.35).

Cada correspondencia indica además la **dirección** de la exigencia:
equivalentes, ISO exige más, DORA exige más o alcance distinto. Los controles
se clasifican igual: duplicidad si cubren una pareja con equivalencia total,
complementarios si cubren ambos marcos y específicos si cubren uno solo.

## Agregación por categoría en el panel

El panel compara el riesgo **inherente** y el **residual** de cada categoría en
un gráfico de barras agrupadas (una barra para cada uno, lado a lado), con el
número de riesgos de la categoría bajo su nombre. Las mismas cifras están en
una tabla («Ver como tabla»).

- **Peor caso, no media**: cada barra es la puntuación máxima de la categoría
  (`MAX(inherent_risk_score)`). Un único riesgo crítico aislado ya se ve, en
  vez de diluirse entre riesgos bajos de la misma categoría; comunica mejor el
  techo de exposición real a la dirección.
- **Riesgos sin residual confirmado**: en la barra residual cuentan con su
  valor inherente (`MAX(COALESCE(residual_risk_score, inherent_risk_score))`),
  nunca como 0. Contarlos como 0 haría parecer que el riesgo desapareció
  cuando en realidad todavía no se ha tratado. Debajo del gráfico se indica
  cuántos riesgos están en esa situación.
- **Categorías sin riesgos**: no se dibujan (una barra a 0 se leería como
  «riesgo nulo»); se listan aparte como «Sin riesgos».

Sustituye al radar anterior, que mostraba como 0 tanto los riesgos sin
residual como las categorías vacías.
