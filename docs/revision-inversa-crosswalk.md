# Revisión inversa del crosswalk ISO ↔ DORA — RESUELTA

## Qué pasó

Esta revisión (ver historial del documento para el checklist original) ya se cerró: Isa
tenía acceso legítimo al texto oficial de la ISO/IEC 27002:2022 (ejemplar con licencia) y
se obtuvo el contenido real de los artículos DORA relevantes (OJ L 333, 27.12.2022). Con
eso se verificaron, de verdad, los 20 códigos ISO que nunca se habían comparado
directamente contra el texto de la DORA. El resultado ya está aplicado en
`db/seed_data/crosswalk.csv` y propagado a memoria, presentación y conteos (crosswalk:
29 → 44 filas).

## Resultado por código

**15 correspondencias nuevas confirmadas** (todas "Parcial" — nunca "Total": o la ISO
excede a la DORA, o al revés):

| Código ISO | DORA | Dirección |
|---|---|---|
| A.5.1 | Art.5 | DORA exige más |
| A.5.16 | Art.9.4.c | ISO exige más |
| A.5.17 | Art.9.4.d | ISO exige más |
| A.5.21 | Art.28 | DORA exige más |
| A.5.23 | Art.30 | DORA exige más |
| A.5.29 | Art.11 | DORA exige más |
| A.8.1 | Art.9.2 | ISO exige más |
| A.8.5 | Art.9.4.d | ISO exige más |
| A.8.7 | Art.10 | ISO exige más |
| A.8.14 | Art.12 | ISO exige más |
| A.8.15 | Art.10 | ISO exige más |
| A.8.22 | Art.9.4.b | ISO exige más |
| A.8.25 | Art.25 | ISO exige más |
| A.8.26 | Art.25 | ISO exige más |
| A.8.28 | Art.25 | ISO exige más |

**Caso A.8.24 ↔ Art.9.4.d corregido**: pasó de "Total" a "Parcial" — solo cubre la mitad
de protección de claves. La mitad de autenticación robusta la cubre **A.8.5** (no A.8.2),
que es ahora su propia fila en el crosswalk.

**4 confirmados como realmente específicos** (sin equivalencia en DORA, ahora con
justificación verificada en vez de "no encontrado"): A.5.34, A.7.10, A.8.11, A.8.17.

**1 caso sigue abierto — necesita el criterio de Alex**: **A.8.12** (prevención de fuga de
datos / DLP). La relación con la exigencia general de confidencialidad de la DORA (Art.9.2)
es plausible, pero ningún artículo exige DLP de forma explícita. Mientras no se decida,
sigue clasificado como específico en el anexo de la memoria, marcado "pendiente de
confirmar".

## Qué falta

- Que Alex revise A.8.12 contra el texto oficial y decida si se añade una fila o se deja
  como específico confirmado.
- El resto de las correspondencias **originales** (no estas 16) siguen con el lado ISO
  pendiente del mismo contraste manual — esta revisión solo cerró el hueco de los 20
  códigos que nunca habían tenido una fila directa.
