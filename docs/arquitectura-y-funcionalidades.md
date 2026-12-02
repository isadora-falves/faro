# Arquitectura, tecnologías y funcionalidades — Faro

> Borrador para los puntos 6 y 7 del informe técnico («Arquitectura, tecnologías
> utilizadas y justificación de las decisiones adoptadas» y «Funcionalidades
> implementadas y aportaciones propias»). Sin dueño asignado en el reparto del
> equipo (30/11) — pendiente de confirmar quién lo revisa y ajusta.

## 6. Arquitectura, tecnologías y justificación de las decisiones

**Stack**: Ruby on Rails 7.1 + PostgreSQL, Hotwire (Turbo + Stimulus), Tailwind
CSS. Una sola aplicación servidor + plantillas, sin API separada ni frontend
desacoplado.

**Por qué Rails + Postgres y no una SPA con backend aparte**: el enunciado
exige que la restricción de acceso sea *efectiva*, no solo una interfaz que
oculta botones. Con Rails, la autorización vive en el servidor (Pundit) y se
aplica sobre las mismas consultas que devuelven los datos — no hay forma de
que el cliente la eluda, porque el cliente nunca decide qué ve. Separar un
frontend de un backend solo para esta entrega habría añadido una capa de
riesgo (duplicar la lógica de permisos, o fiarse de que el frontend respete lo
que diga una API) sin aportar nada que pidiera el enunciado.

**Pundit con Scopes, no solo con guards de acción**: cada controlador filtra
la consulta con `policy_scope(Risk)` antes de aplicar cualquier acción — un
responsable de tratamiento nunca recibe de la base de datos un riesgo que no
le pertenece, ni siquiera dentro de una respuesta vacía disimulada. Verificado
con tests de request (`spec/requests/authorization_spec.rb`) que comprueban
403/404/redirect reales, no solo que un botón esté oculto en la vista.

**Columnas generadas en PostgreSQL**: `inherent_risk_score` y
`residual_risk_score` son columnas `GENERATED ALWAYS AS (likelihood * impact)
STORED` — el cálculo vive en la base y nunca puede desincronizarse entre lo
guardado y lo mostrado, ni depender de que alguien recuerde invocar un método.

**PaperTrail**: versiona automáticamente riesgos, controles de riesgo y
activos. Es la base de la Auditoría y del Historial de cada riesgo — se
decidió traducir esas versiones a frases en español legibles por personas
(`AuditDescription`) en vez de mostrar el diff técnico tal cual.

**Devise + extensiones de seguridad**: `Lockable` (bloqueo tras 5 intentos
fallidos), `Timeoutable` (expira la sesión a los 30 minutos de inactividad) y
una caducidad de contraseña a los 30 días implementada a mano sobre
`password_changed_at`, porque Devise no la trae de serie.

**Ransack**: filtros de búsqueda en el listado de riesgos, sin tener que
escribir cada condición a mano.

**WickedPDF + wkhtmltopdf-binary**: genera el informe en PDF de cada riesgo.
Esto obligó a una decisión de arquitectura de *despliegue*, no solo de código:
el binario de wkhtmltopdf necesita librerías del sistema (fontconfig, libX11,
etc.) que la imagen Docker de producción no traía, y además se autoextrae la
primera vez que se ejecuta — algo que falla si el contenedor corre, como el
nuestro, con un usuario sin privilegios. Se resolvió instalando esas librerías
y forzando la extracción durante la construcción de la imagen (como root),
para que funcione igual en local y en producción.

**caxlsx**: exportación del registro de riesgos a Excel con formato (cabecera
fijada con filtro, celdas coloreadas por nivel de riesgo).

**NVD (National Vulnerability Database) como fuente de datos externa, pero
cacheada**: el catálogo de vulnerabilidades se nutre de CVEs reales
consultados en vivo a la API pública del NVD, guardados en un archivo JSON
local. `rails db:seed` solo lee ese caché — nunca depende de que el NVD esté
disponible el día de la demo — y hay una tarea (`rails nvd:refresh`) para
volver a consultarlo cuando se quiera actualizar.

**Despliegue**: Fly.io, con una imagen Docker generada por `dockerfile-rails`
y una base de datos PostgreSQL gestionada. La ejecución 100% local (sin
ningún servicio externo) también está soportada y documentada en el README,
porque el enunciado la exige explícitamente como forma garantizada de probar
la solución.

## 7. Funcionalidades implementadas y aportaciones propias

- **Ciclo de vida completo del riesgo** en pestañas: Activo → Responsable →
  Evaluación inherente → Controles → Evaluación residual → Tratamiento →
  Validación → Historial.
- **Catálogo unificado de controles** con trazabilidad N:N a requisitos de
  ambos marcos (23 controles, 81 enlaces) — un mismo control puede cubrir
  requisitos de ISO y de DORA a la vez, sin duplicarse.
- **Catálogo de vulnerabilidades sobre CVEs reales del NVD** combinado con
  vulnerabilidades internas de proceso (sin CVE) — selección cerrada en vez de
  texto libre, para que el mismo hallazgo no se describa de formas distintas
  según quién lo registre.
- **Catálogo de amenazas basado en MAGERIT v3 / ISO 27005**, con un escenario
  concreto opcional en texto libre para el detalle del caso.
- **Cálculo de nivel de riesgo parametrizable por organización** y
  **sugerencia automática y justificada del residual** a partir de los
  controles que realmente están en marcha (no arbitraria) — la persona
  siempre confirma el valor final, nunca se impone en silencio.
- **Próxima revisión programada automáticamente** según el nivel residual (o
  el inherente, si aún no hay residual confirmado).
- **Autorización real, verificada con tests**: Pundit restringe qué registros
  puede *leer* cada rol (scopes) y qué puede *editar* (`permitted_attributes`
  por rol y por pestaña) — no solo qué ve en pantalla.
- **Segregación de funciones**: quien es responsable del riesgo o de su
  tratamiento no puede validarlo, aunque además tenga asignado el rol de
  validador.
- **Flujo de validación con firma del servidor**: queda registrado quién
  decidió y cuándo, la evidencia es obligatoria, y mientras el riesgo está
  pendiente de validación queda bloqueado para quien no sea gestión.
- **Archivado en vez de eliminación**: un riesgo archivado conserva sus
  controles, notificaciones e historial completos, con motivo y responsable
  del archivo — nunca se pierde trazabilidad.
- **Exportación CSV y Excel** con las 29 columnas que pide el enunciado,
  respetando siempre los permisos y filtros de quien exporta.
- **Auditoría legible para personas**: las versiones técnicas de PaperTrail se
  traducen a frases en español, no se muestran como un diff de columnas.
- **Notificaciones in-app** (campana) de riesgos nuevos y asignaciones, con
  historial completo.
- **Seguridad de cuentas**: bloqueo tras intentos fallidos, caducidad de
  contraseña, expiración de sesión por inactividad, cuentas inactivas sin
  acceso.
- **Panel con 3 vistas según el rol** (gestión / tratamiento / validación) y
  un gráfico por categoría de riesgo (peor caso, no promedio) junto a una
  matriz de calor 5×5 inherente y residual.
- **Datos de demostración ficticios pero coherentes**: cada etapa del ciclo de
  vida del riesgo está representada por al menos un caso en el seed.
