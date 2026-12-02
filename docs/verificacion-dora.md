# Verificación del lado DORA del mapeo normativo

> Apoyo al punto 2/3 del informe técnico (selección de marcos + metodología de
> mapeo), que corresponde a Alex. Cubre los 23 requisitos DORA de
> `db/seed_data/framework_requirements.csv`. El lado ISO/IEC 27001 **no** se
> verifica aquí: su texto es de pago, y citarlo o pegarlo rompería derechos de
> autor — solo se puede contrastar por número y estructura de cláusula, no por
> contenido textual.

## Qué se hizo

EUR-Lex (fuente oficial, eur-lex.europa.eu) bloqueó el acceso automatizado al
Reglamento (UE) 2022/2554 en los 5 patrones de URL probados (HTML en ES/EN,
enlaces ELI, PDF) — todos devolvieron un `202 Accepted` vacío, probablemente
una protección anti-bot. **Una persona abriendo el enlace en un navegador
normal no debería tener este problema.**

Como alternativa se usó **digital-operational-resilience-act.com**, un
espejo comercial del texto final del reglamento (operado por Cyber Risk GmbH),
contrastando los 23 títulos cortos de nuestro CSV contra los títulos reales de
cada artículo (y, para el Art. 9, contra el texto completo de sus apartados).

**Esto no sustituye una verificación contra el EUR-Lex o el DOUE — es una
fuente secundaria.** Antes de entregar, conviene que alguien abra
`https://eur-lex.europa.eu/legal-content/ES/TXT/?uri=CELEX:32022R2554` en un
navegador normal y confirme al menos los artículos marcados con nota abajo.

## Resultado: 23/23 títulos correctos, 2 notas menores

| Código | Nuestro título | Veredicto |
|---|---|---|
| Art.5 | Gobernanza y organización | ✅ |
| Art.6 | Marco de gestión del riesgo TIC | ✅ |
| Art.7 | Sistemas, protocolos y herramientas de TIC | ✅ |
| Art.8 | Identificación | ✅ |
| Art.9.2 | Protección: seguridad de los datos y sistemas | ✅ |
| Art.9.4.b | Gestión de redes e infraestructuras | ✅ |
| Art.9.4.c | Limitación del acceso físico y lógico | ✅ |
| Art.9.4.d | Autenticación robusta y protección de claves | ✅ |
| Art.9.4.e | Gestión de cambios TIC | ✅ |
| Art.9.4.f | Parches y actualizaciones | ✅ |
| Art.10 | Detección | ✅ |
| Art.11 | Respuesta y recuperación | ✅ |
| Art.12 | Copias de seguridad, restauración y recuperación | ✅ |
| Art.13 | Aprendizaje y evolución | ✅ |
| Art.17 | Proceso de gestión de incidentes TIC | ✅ |
| Art.18 | Clasificación de incidentes y ciberamenazas | ✅ |
| Art.19 | Notificación de incidentes graves | ⚠️ incompleto (ver nota) |
| Art.24 | Programa de pruebas de resiliencia operativa digital | ✅ |
| Art.25 | Pruebas de herramientas y sistemas TIC | ✅ |
| Art.26 | Pruebas de penetración guiadas por amenazas (TLPT) | ✅ |
| Art.28 | Gestión del riesgo de terceros proveedores de TIC | ⚠️ ver nota |
| Art.30 | Disposiciones contractuales clave | ✅ |
| Art.45 | Intercambio de información sobre ciberamenazas | ✅ |

**No se encontró ningún artículo mal citado o inexistente.**

### Notas

- **Art.19**: el título real completo es «Notificación de incidentes TIC
  graves **y notificación voluntaria de ciberamenazas significativas**». El
  nuestro cubre solo la primera mitad — no está mal, pero es incompleto si el
  requisito también trata la notificación voluntaria.
- **Art.28**: el encabezado literal del artículo es solo «Principios
  generales»; nuestro título («Gestión del riesgo de terceros proveedores de
  TIC») describe la **sección** en la que está («Principios fundamentales para
  una gestión adecuada del riesgo de terceros proveedores de TIC»), no el
  artículo en sí. Sigue siendo fiel al contenido, pero conviene aclararlo en
  la memoria con una nota al pie o citando la sección además del artículo.

## Pendiente

- Confirmar Art.19 y Art.28 contra el EUR-Lex o el DOUE (L 333, 27.12.2022)
  directamente, idealmente abriendo el enlace en un navegador normal.
- El lado ISO/IEC 27001 del crosswalk sigue sin verificar — requiere acceso al
  texto de pago, tarea que no se puede delegar a una búsqueda automatizada.
