# Faro — GRC Challenge

Solución de Governance, Risk & Compliance para una plataforma B2B de pedidos
ficticia (ArcaNube, que opera como entidad de pago), uniendo el mapeo
normativo ISO/IEC 27001 × DORA con un registro de riesgos funcional. Máster
en Ciberseguridad (Universidad Europea, 2026–2027).

**Todos los datos de este repositorio son ficticios.**

## Acceso rápido (demo en producción)

[faro-qaqoda.fly.dev](https://faro-qaqoda.fly.dev) — mismos usuarios y
contraseña que la tabla de abajo. Si lleva unos minutos sin tráfico, la
máquina está "dormida" (plan gratuito) y el primer acceso puede tardar unos
segundos en responder.

## Ejecución 100% local (sin depender de ningún servicio externo)

Requisitos: Ruby 3.2, PostgreSQL, Node (para los assets).

```bash
bundle install
bin/rails db:setup   # crea la base de datos, carga el esquema y db/seed_data
bin/rails server
```

Abrir `http://localhost:3000` e iniciar sesión con cualquiera de los usuarios de
demostración (contraseña `Faro#2026` para todos):

| Correo | Rol |
|---|---|
| admin@arcanube-demo.test | Admin |
| marta.soler@arcanube-demo.test | Gestor de riesgos |
| diego.ruiz@arcanube-demo.test | Responsable de tratamiento |
| ana.torres@arcanube-demo.test | Validador |
| comite@arcanube-demo.test | Consulta |
| direccion@arcanube-demo.test | Consulta (inactivo: no puede iniciar sesión) |

Política de contraseñas (detalle en `docs/metodologia-riesgo.md`, §8): mínimo
8 caracteres con mayúscula, minúscula y carácter especial; caducan a los 30
días del último cambio (configurable con
`PASSWORD_EXPIRES_AFTER_DAYS`) y entonces hay que definir una nueva, distinta
de la actual; tras 5 intentos fallidos la cuenta se bloquea 15 minutos; la
sesión caduca a los 30 minutos sin actividad (configurable con
`SESSION_TIMEOUT_MINUTES`). Las
cuentas de demostración no caducan durante 30 días desde el último
`bin/rails db:seed`.

Esta vía local es la forma garantizada de probar la aplicación sin depender
de que la demo en producción esté despierta.

## Catálogo de vulnerabilidades (NVD)

Al crear o editar un riesgo, el campo **Vulnerabilidad** es un desplegable
alimentado por dos fuentes:

- **NVD** (`db/seed_data/vulnerabilities_nvd.json`): CVEs reales del National
  Vulnerability Database (nvd.nist.gov), cacheados localmente para que
  `rails db:seed` no dependa de que el NVD esté disponible el día de la demo.
  Para volver a consultar la API pública y refrescar el caché: `rails nvd:refresh`
  (ver `app/services/nvd_importer.rb`).
- **Interno**: vulnerabilidades de proceso que no corresponden a un CVE (p. ej.
  "falta de autenticación multifactor"), igual de válidas en un registro de
  riesgos real.

## Exportación de datos

- **Registro de riesgos** (lista de Riesgos → «Exportar registro»): CSV y Excel
  (.xlsx) con las 29 columnas del apartado 2.1 del enunciado, en su orden y con
  sus nombres (Risk ID … Next Review Date), seguidas de Risk Category,
  Identification Date, Inherent Rationale, Residual Rationale, Risk Acceptance
  Owner, Target Residual Score, Planned Controls y Threat Scenario. «Existing
  Controls» y «Control Effectiveness» incluyen solo los controles actualmente
  implantados (Existente o Implementado); los planificados van en «Planned
  Controls». Exporta solo los riesgos que puede ver quien exporta, con los
  filtros aplicados. El Excel tiene la cabecera fijada con filtro y las celdas
  de nivel coloreadas; el CSV va en UTF-8 con BOM y separado por «;», para
  abrirse bien en Excel en español.
- `db/seed_data/*.csv`: catálogo normativo (frameworks, requisitos, crosswalk,
  catálogo unificado de controles) — reconstruible en cualquier momento con
  `rails db:seed`.
- Para exportar el estado completo de una base ya poblada: `pg_dump faro_development > export.sql`.

## Qué verificar

1. `bundle exec rspec spec/requests/authorization_spec.rb` — prueba que la
   restricción de acceso por rol es efectiva (bloquea en el servidor, no solo
   oculta en la interfaz).
2. Iniciar sesión con cada uno de los 5 usuarios y confirmar que el **Resumen**
   cambia según el rol (Gestión / Tratamiento / Validación), y que el botón
   "+ Nuevo riesgo" solo aparece para Gestión.
3. Recorrer el flujo completo de un riesgo (`/risks/1`): pestañas Activo →
   Responsable → Evaluación inherente → Controles → Evaluación residual →
   Tratamiento → Validación → Historial.
4. Descargar el informe PDF de un riesgo (botón en la parte superior de su ficha).

## Advertencia sobre el contenido normativo

El catálogo normativo (`db/seed_data/`) cubre **ISO/IEC 27001:2022 y DORA**,
sin PCI DSS (la ArcaNube no procesa tarjetas: el proveedor de pagos tokeniza):
70 requisitos (47 ISO y 23 DORA, este citado por apartado donde procede, p. ej.
`Art.9.4.c`), 45 correspondencias ISO↔DORA con grado de equivalencia, dirección
de la exigencia y justificación, y un catálogo unificado de 23 controles con
81 enlaces de trazabilidad a los requisitos. Procede del análisis normativo de
otra versión del reto, adaptado a la ArcaNube.

Los resúmenes y justificaciones son **paráfrasis propias del equipo**, no el
texto legal: cada una está marcada `[VERIFICAR — …]` para dejar explícito,
fila por fila, qué sigue pendiente de contrastar contra el texto oficial de
la ISO/IEC 27001:2022 y del Reglamento (UE) 2022/2554 (EUR-Lex) antes de la
entrega — es un requisito explícito del enunciado. Una fila ya contrastada
no debería seguir marcada así (ver `docs/revision-inversa-crosswalk.md` para
las que ya se verificaron).

## Stack

Ruby on Rails 7.1 + PostgreSQL · Devise (autenticación) · Pundit (autorización
por rol, con scopes que restringen de verdad el acceso) · PaperTrail
(auditoría e historial) · Ransack (filtros) · Chart.js vía el bundle de
Chartkick / Chart.js (gráfico por categoría del panel) · WickedPDF (informe en PDF) · Tailwind CSS.
