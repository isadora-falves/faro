# Revisión inversa del crosswalk ISO ↔ DORA

## Por qué existe este documento

El crosswalk actual (`db/seed_data/crosswalk.csv`, 29 filas) se construyó partiendo de la
DORA: los **23 artículos DORA mapeados aparecen todos** en alguna fila. Pero del lado ISO
solo aparecen **27 de los 47 controles** — los otros 20 nunca se compararon directamente
contra el texto de la DORA.

De esos 20, el catálogo (`NormativeCatalog`) rescata 17 como "complementario" solo porque
comparten un control del catálogo unificado con algún artículo DORA (`control_requirement_links.csv`)
— no porque alguien haya comparado los dos textos legales. Eso es una señal más débil que
una fila real de crosswalk con justificación. Los otros 3 quedan como "específico" (sin
ninguna relación con la DORA, ni directa ni por control compartido).

**Tarea**: para cada código de abajo, revisar el texto completo de la DORA (y su RTS/ITS
cuando aplique) y decidir, **sin mirar lo que ya se mapeó antes** (para evitar sesgo de
confirmación), si la DORA exige esto también. Si sí: decidir el grado (total/parcial) y
añadir la fila correspondiente a `crosswalk.csv` con justificación. Si no: dejarlo como
específico, pero habiéndolo verificado de verdad.

## Prioridad 1 — sin ninguna pista previa (verificar desde cero)

Estos 3 hoy se dan como "sin equivalencia en DORA". Es la afirmación más fácil de estar
mal, porque nadie buscó activamente una contraparte.

| Código ISO | Título | ¿La DORA lo exige? (dónde) | Grado |
|---|---|---|---|
| A.5.34 | Privacidad y protección de datos personales | | |
| A.8.11 | Enmascaramiento de datos | | |
| A.8.12 | Prevención de la fuga de datos | | |

## Prioridad 2 — ya comparten un control con un artículo DORA (verificar si es real)

Estos 17 ya están "cubiertos" indirectamente porque un mismo control nuestro los satisface
a ambos. La pista en la columna "Posible DORA" es solo el punto de partida — confirmar
contra el texto si de verdad hay equivalencia (y de qué grado), o si es coincidencia de
implementación.

| Código ISO | Título | Posible DORA (pista) | ¿Es real? | Grado |
|---|---|---|---|---|
| A.5.1 | Políticas de seguridad de la información | Art.5 | | |
| A.5.16 | Gestión de identidades | Art.9.4.c | | |
| A.5.17 | Información de autenticación | Art.9.4.d | | |
| A.5.21 | Gestión de la seguridad en la cadena de suministro TIC | Art.28, Art.30 | | |
| A.5.23 | Seguridad en el uso de servicios en la nube | Art.28, Art.30 | | |
| A.5.29 | Seguridad durante una interrupción | Art.11, Art.12 | | |
| A.7.10 | Soportes de almacenamiento | Art.9.4.c | | |
| A.8.1 | Dispositivos finales de usuario | Art.9.2 | | |
| A.8.5 | Autenticación segura | Art.9.4.d | | |
| A.8.7 | Protección contra malware | Art.9.2 | | |
| A.8.14 | Redundancia de instalaciones de procesamiento | Art.11, Art.12 | | |
| A.8.15 | Registro de eventos | Art.10 | | |
| A.8.17 | Sincronización de relojes | Art.10 | | |
| A.8.22 | Segregación de redes | Art.9.4.b | | |
| A.8.25 | Ciclo de vida de desarrollo seguro | Art.25 | | |
| A.8.26 | Requisitos de seguridad de las aplicaciones | Art.25 | | |
| A.8.28 | Codificación segura | Art.25 | | |

## Nota sobre el caso ya detectado: A.8.24 ↔ Art.9.4.d

Aparte de esta revisión inversa, ya hay un caso confirmado de corrección pendiente: la fila
`A.8.24 ↔ Art.9.4.d = Total` está inflada, porque Art.9.4.d exige autenticación robusta
**y** protección de claves, y A.8.24 solo cubre la criptografía. Pendiente de que Alex
confirme los códigos ISO correctos para la parte de autenticación (¿A.8.2 o A.8.5?) antes
de corregirlo.

## Qué hacer con el resultado

1. Añadir una fila a `db/seed_data/crosswalk.csv` por cada "sí" confirmado, con
   justificación citando el artículo/anexo exacto.
2. Los que sigan sin equivalencia real quedan en el anexo de la memoria
   (`docs/memoria/index.html`, sección final) como específicos — pero ya verificados, no
   solo "no encontrado".
3. Isa actualiza memoria, presentación y conteos una vez cerrada la revisión (no antes, para
   no corregir los números dos veces).
