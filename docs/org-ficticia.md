# Contexto de la organización — ArcaNube

> Base para la sección 1 de la memoria técnica ("Contexto, características y
> necesidades de seguridad de la organización"). Todos los datos son ficticios.

## Quiénes somos

**ArcaNube** es una plataforma B2B ficticia con sede en Valencia, similar en
su modelo a un marketplace mayorista (al estilo de Amazon Business). Opera
**ArcaPedidos**, una plataforma cloud que conecta a **4.000 comercios** con
sus operadores logísticos, gestionando contactos, direcciones de entrega e
historial de pedidos. Para facilitar los cobros entre esos comercios y sus
clientes dentro de la plataforma, ArcaNube opera como **entidad de pago
autorizada por el Banco de España**, gestionando los pagos con tarjeta y
operando la pasarela de pago de los 4.000 comercios de su red; el
procesamiento del dato de tarjeta en sí se delega en un
**proveedor externo de tokenización de tarjetas**.

ArcaNube se encuentra dentro del ámbito de aplicación del Reglamento (UE)
2022/2554 (**DORA**, aplicable desde el 17 de enero de 2025) al operar como
entidad de pago autorizada por el Banco de España. Su actividad depende de
forma crítica de sistemas y servicios TIC para la prestación de servicios de
pago, por lo que debe gestionar los riesgos asociados a la resiliencia
operativa digital conforme a los requisitos establecidos por dicho
reglamento — no por un contrato puntual, sino por la propia actividad
regulada que presta.

ArcaNube está además en proceso de firmar contratos con dos tipos de clientes
nuevos que modifican su contexto operativo:

- Un **ayuntamiento** (entidad del sector público) — lo que activa posibles
  obligaciones del Esquema Nacional de Seguridad (ENS), no cubiertas en el
  alcance de este trabajo pero documentadas como limitación.
- Una **entidad financiera**, que además de contratarla por sus servicios
  TIC, hace más urgente demostrar el grado de alineamiento con DORA que
  ArcaNube ya debe cumplir como entidad de pago.

## Por qué ISO/IEC 27001 + DORA

ArcaNube ya cuenta con la certificación **ISO/IEC 27001:2022** de su Sistema
de Gestión de Seguridad de la Información. La pregunta que debe responder
este trabajo es la que plantea el propio reto: **¿tener la ISO certificada
garantiza cumplir con DORA?** La respuesta, documentada en el crosswalk
(`db/seed_data/crosswalk.csv`, página **Catálogo**), es que no del todo: de los
70 requisitos mapeados (47 ISO + 23 DORA), hay 45 correspondencias — 3
totales (duplicidades), 41 parciales (complementarios) y 1 inexistente
(específico: las pruebas de penetración guiadas por amenazas, TLPT, art. 26).
DORA añade, entre otros, la gestión y supervisión de proveedores TIC críticos
(art. 28), las cláusulas contractuales mínimas (art. 30), la clasificación y
notificación de incidentes graves (arts. 18 y 19) y el programa de pruebas de
resiliencia operativa digital (arts. 24 a 26).

## Qué exige DORA directamente

Como entidad de pago, ArcaNube debe cumplir el Reglamento de forma directa e
íntegra, no solo lo que un cliente le traslade por contrato. En la práctica
esto implica:

- **gestión del riesgo TIC propia** (gobierno, protección, detección,
  continuidad, copias), no solo controles "equivalentes" a los de un tercero;
- **clasificar y notificar** sus propios incidentes graves a la autoridad
  competente dentro de los plazos exigidos (arts. 18 y 19);
- **someterse a su propio programa de pruebas** de resiliencia operativa
  digital, incluidas las TLPT si la autoridad la designa (arts. 24 a 26);
- **gestionar el riesgo de sus propios proveedores TIC críticos** (el
  proveedor de tokenización, en este caso) bajo los arts. 28 a 30.

El contrato con la entidad financiera cliente es, además, una vía de
exigencia adicional: esa entidad puede auditar a ArcaNube como su proveedor
TIC. Pero la obligación de fondo con DORA es directa, por ser ArcaNube misma
una entidad de pago. Las referencias a artículos y apartados están **por
verificar** con el texto oficial en EUR-Lex.

## Activos principales (ver `db/seeds.rb`)

| Activo | Tipo | Criticidad | Por qué importa |
|---|---|---|---|
| ArcaPedidos | Servicio cloud | Alta | Procesa pedidos de los 4.000 comercios; su caída detiene el negocio |
| Base de datos de clientes | Base de datos | Alta | Contactos, direcciones e historial — datos personales (RGPD) |
| Proveedor de pagos (tokenización) | Proveedor externo | Alta | Proveedor TIC crítico de ArcaNube; su riesgo lo gestiona la propia ArcaNube bajo DORA (arts. 28-30), como entidad de pago |
| Panel de soporte interno | Aplicación web | Media | Punto de entrada típico de phishing dirigido |
| Sistema de autenticación y gestión de identidades | Identidades y cuentas | Alta | Controla el acceso a todos los demás sistemas |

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
