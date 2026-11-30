# Faro — GRC Challenge

Solución de Governance, Risk & Compliance para una fintech de pagos ficticia
(ArcaNube), uniendo el mapeo normativo ISO/IEC 27001 × DORA con un registro
de riesgos funcional. Máster en Ciberseguridad (Universidad Europea, 2026–2027).

**Todos los datos de este repositorio son ficticios.**

## Ejecución 100% local (sin depender de ningún servicio externo)

Requisitos: Ruby 3.2, PostgreSQL, Node (para los assets).

```bash
bundle install
bin/rails db:setup   # crea la base de datos, carga el esquema y db/seed_data
bin/rails server
```

Abrir `http://localhost:3000` e iniciar sesión con cualquiera de los usuarios de
demostración (contraseña `faro1234` para todos):

| Correo | Rol |
|---|---|
| admin@arcanube-demo.test | Admin |
| marta.soler@arcanube-demo.test | Gestor de riesgos |
| diego.ruiz@arcanube-demo.test | Responsable de tratamiento |
| ana.torres@arcanube-demo.test | Validador |
| comite@arcanube-demo.test | Consulta |
| direccion@arcanube-demo.test | Consulta (inactivo: no puede iniciar sesión) |

Política de contraseñas (detalle en `docs/metodologia-riesgo.md`, §8): mínimo
8 caracteres; caducan a los 30 días del último cambio (configurable con
`PASSWORD_EXPIRES_AFTER_DAYS`) y entonces hay que definir una nueva, distinta
de la actual; tras 5 intentos fallidos la cuenta se bloquea 15 minutos. Las
cuentas de demostración no caducan durante 30 días desde el último
`bin/rails db:seed`.

Si el despliegue público estuviera "dormido" por inactividad (plan gratuito),
el primer acceso puede tardar unos segundos en responder — por eso esta vía
local es la forma garantizada de probar la aplicación sin ajustes adicionales.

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

Los textos en `db/seed_data/framework_requirements.csv` y `crosswalk.csv` están
marcados como `[PLACEHOLDER — verificar]`: son resúmenes ilustrativos para que
la aplicación funcione de extremo a extremo, **no han sido verificados contra
el texto oficial** de la ISO/IEC 27001:2022 ni del DORA (EUR-Lex). El equipo
debe revisar y corregir cada referencia antes de la entrega — es un requisito
explícito del enunciado.

## Stack

Ruby on Rails 7.1 + PostgreSQL · Devise (autenticación) · Pundit (autorización
por rol, con scopes que restringen de verdad el acceso) · PaperTrail
(auditoría e historial) · Ransack (filtros) · Chart.js vía el bundle de
Chartkick / Chart.js (gráfico por categoría del panel) · WickedPDF (informe en PDF) · Tailwind CSS.
