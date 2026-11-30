# Contexto de la organización — ArcaNube

> Base para la sección 1 de la memoria técnica ("Contexto, características y
> necesidades de seguridad de la organización"). Todos los datos son ficticios.

## Quiénes somos

**ArcaNube** es una fintech de pagos ficticia con sede en Valencia. Opera
**ArcaPedidos**, un servicio cloud de pedidos B2B que conecta a **4.000
comercios** con sus operadores logísticos, gestionando contactos, direcciones
de entrega e historial de pedidos. Los pagos se procesan a través de un
**proveedor externo de tokenización de tarjetas**.

ArcaNube está en proceso de firmar contratos con dos tipos de clientes nuevos
que cambian su perfil regulatorio:

- Un **ayuntamiento** (entidad del sector público) — lo que activa posibles
  obligaciones del Esquema Nacional de Seguridad (ENS), no cubiertas en el
  alcance de este trabajo pero documentadas como limitación.
- Una **entidad financiera**, que contrata a la ArcaNube como **proveedor de
  servicios TIC**. **DORA** (Reglamento (UE) 2022/2554, aplicable desde el
  17 de enero de 2025) obliga a las entidades financieras, no a sus
  proveedores: a la ArcaNube le llega de forma **indirecta**, a través del
  contrato con su cliente (arts. 28 a 30).

## Por qué ISO/IEC 27001 + DORA

ArcaNube ya cuenta con la certificación **ISO/IEC 27001:2022** de su Sistema
de Gestión de Seguridad de la Información. La pregunta que debe responder
este trabajo es la que plantea el propio reto: **¿tener la ISO certificada
garantiza cumplir con DORA?** La respuesta, documentada en el crosswalk
(`db/seed_data/crosswalk.csv`, página **Catálogo**), es que no del todo: de los
23 requisitos DORA mapeados, 4 tienen un equivalente total en la ISO
(duplicidades), 18 solo uno parcial (complementarios) y 1 ninguno (específico:
las pruebas de penetración guiadas por amenazas, TLPT, art. 26). DORA añade,
entre otros, el registro de acuerdos y la estrategia de salida de proveedores
TIC (art. 28), las cláusulas contractuales mínimas (art. 30), la clasificación
y notificación de incidentes graves (arts. 18 y 19) y el programa de pruebas de
resiliencia operativa digital (arts. 24 a 26).

## Por qué mapeamos el DORA completo

Aunque la ArcaNube no es destinataria directa del Reglamento, mapeamos DORA
entero porque la entidad financiera cliente lo traslada por contrato. Cuando
encarga a un proveedor TIC servicios que soportan funciones críticas o
importantes, el art. 28 le exige gestionar ese riesgo de tercero y el art. 30
fija las cláusulas contractuales mínimas. En la práctica, el cliente exige a la
ArcaNube:

- **controles de seguridad equivalentes** a los que DORA le pide a él (gestión
  del riesgo TIC, protección, detección, continuidad, copias);
- **colaborar en los incidentes**: avisarle a tiempo y aportar la información
  que necesita para clasificarlos y notificarlos a su autoridad (la ArcaNube no
  notifica directamente);
- **participar en sus pruebas** de resiliencia, incluidas las TLPT cuando el
  cliente esté obligado a ellas y la incluya en el alcance;
- permitir **auditorías** y acordar **estrategias de salida**.

Por eso DORA es el **marco de referencia contractual** de la ArcaNube: cada
requisito mapeado es algo que el cliente puede exigir y auditar. Las
referencias a artículos y apartados están **por verificar** con el texto
oficial en EUR-Lex.

## Activos principales (ver `db/seeds.rb`)

| Activo | Tipo | Criticidad | Por qué importa |
|---|---|---|---|
| ArcaPedidos | Servicio cloud | Alta | Procesa pedidos de los 4.000 comercios; su caída detiene el negocio |
| Base de datos de clientes | Base de datos | Alta | Contactos, direcciones e historial — datos personales (RGPD) |
| Proveedor de pagos (tokenización) | Proveedor externo | Alta | Proveedor TIC de la propia ArcaNube: su riesgo entra en la cadena que el cliente financiero gestiona bajo DORA (arts. 28-30) |
| Panel de soporte interno | Aplicación web | Media | Punto de entrada típico de phishing dirigido |

## Equipo responsable de ciberseguridad (usuarios de demostración)

| Persona | Rol en Faro | Responsabilidad |
|---|---|---|
| Admin Faro | Admin | Administración de usuarios y supervisión general |
| Marta Soler | Gestor de riesgos | Identifica y registra riesgos, define tratamientos a alto nivel |
| Diego Ruiz | Responsable de tratamiento | Ejecuta las medidas de tratamiento asignadas |
| Ana Torres | Validador | Aprueba/rechaza los tratamientos antes de cerrar un riesgo |
| Comité de Riesgos | Consulta | Solo lectura, visión ejecutiva |
| Equipo Dirección | Consulta | Usuario inactivo de ejemplo: no puede iniciar sesión |

## Necesidades de seguridad que Faro debe resolver

1. Saber en todo momento qué riesgos son críticos y cuáles tratamientos están
   vencidos, sin depender de hojas de cálculo dispersas.
2. Justificar ante la dirección por qué la certificación ISO no basta para
   DORA, con trazabilidad concreta requisito → control → riesgo → tratamiento.
3. Garantizar que cada persona solo accede a lo que le corresponde según su
   rol — restricción real, no solo una interfaz que oculta botones.
4. Dejar evidencia auditable de cada cambio (quién, cuándo, qué) para
   sustentar una eventual revisión externa.
