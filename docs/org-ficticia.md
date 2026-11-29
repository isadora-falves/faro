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
- Una **entidad financiera** — lo que confirma la aplicabilidad directa de
  **DORA** (Reglamento (UE) 2022/2554), obligatorio desde enero de 2025 para
  el sector financiero y sus proveedores de TIC críticos.

## Por qué ISO/IEC 27001 + DORA

ArcaNube ya cuenta con la certificación **ISO/IEC 27001:2022** de su Sistema
de Gestión de Seguridad de la Información. La pregunta que debe responder
este trabajo es la que plantea el propio reto: **¿tener la ISO certificada
garantiza cumplir con DORA?** La respuesta, documentada en el crosswalk
(`db/seed_data/crosswalk.csv`), es que no del todo: DORA exige explícitamente
la gestión de proveedores TIC críticos (Art. 28), la notificación de
incidentes graves al supervisor (Art. 19) y pruebas periódicas de resiliencia
operativa digital (Art. 11) — obligaciones que la ISO no cubre con el mismo
nivel de especificidad regulatoria.

## Activos principales (ver `db/seeds.rb`)

| Activo | Tipo | Criticidad | Por qué importa |
|---|---|---|---|
| ArcaPedidos | Servicio cloud | Alta | Procesa pedidos de los 4.000 comercios; su caída detiene el negocio |
| Base de datos de clientes | Base de datos | Alta | Contactos, direcciones e historial — datos personales (RGPD) |
| Proveedor de pagos (tokenización) | Proveedor externo | Alta | Proveedor TIC crítico bajo DORA Art. 28 |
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
