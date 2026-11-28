# Guía de Estilo y Arquitectura: Enemigos Robloxian Estilizados (Deformables)

## 1. Identidad Visual Core (ADN del Estilo)
Todo enemigo debe partir de la **arquitectura modular de Roblox (R6 / R15)**, fusionando la lectura clara de bloques articulados con un acabado moderno **Chunky Low Poly**.

* **Geometría Base:** Bloques primitivos modificados (cubos, prismas cónicos y cilindros de pocos lados).
* **Biselado Obligatorio (Bevel):** Ningún bloque debe conservar esquinas cortantes de 90°. Toda pieza principal requiere un bisel suave (`1 a 2 segmentos` en Blender) para capturar reflejos en los bordes y lograr un acabado de "vinilo/juguete estilizado".
* **Materiales en Roblox Studio:**
  * **Cuerpo y armadura:** `SmoothPlastic` (acabado mate limpio, colores sólidos o degradados suaves por paleta).
  * **Puntos focales:** `Neon` reservado exclusivamente para ojos, núcleos de energía, grietas internas o armas elementales (máximo 10% de la superficie total).
* **Prohibiciones Estéticas:** No usar esculpido orgánico (*sculpting*), no usar anatomía humana realista, no aplicar texturas fotorrealistas/ruidosas y no dejar cubos crudos sin biselar.

---

## 2. Sistema de Deformación Controlada (Escala de Flexibilidad)
La IA debe clasificar cada enemigo en uno de estos **3 niveles de deformación** para mantener coherencia visual sin limitar la creatividad:

### Nivel 1: Robloxian Clásico + Kitbashing (Fiel a R6/R15)
* **Proporciones:** Idénticas al avatar estándar de Roblox.
* **Variación:** Se logra añadiendo piezas externas (costillas expuestas, bolsas/máscaras en la cabeza, ropa desgarrada geométrica, props o cadenas).
* **Uso ideal:** Enemigos básicos de horda, variantes rápidas y enemigos con temática urbana o retro.

### Nivel 2: Deformación de Silueta (Estándar Recomendado)
* **Proporciones:** Se conservan las 6 o 15 partes articuladas, pero se deforman sus escalas en Blender (torsos ensanchados, brazos hipertrofiados más largos que las piernas, extremidades cónicas o cabezas flotantes/hundidas).
* **Variación:** Siluetas exageradas con bordes biselados gruesos, garras geométricas o fragmentos flotantes.
* **Uso ideal:** Arquetipos especializados (Tanques, *Rushers*, Espectros, Golems).

### Nivel 3: Mutación / Amalgama (Jefes y Élites)
* **Proporciones:** Asimetría intencional. Fusión de múltiples bloques o cabezas Robloxian en un mismo torso, reemplazo de brazos por armas/tenazas geométricas y extremidades desiguales.
* **Variación:** Mantiene los puntos de pivote articulados pese a la deformación extrema.
* **Uso ideal:** Mini-jefes, jefes de oleada y mutantes avanzados.

---

## 3. Reglas de Silueta por Arquetipo de Juego
Para que el jugador identifique el peligro en menos de 1 segundo durante una oleada, aplica estas reglas de proporción:

| Arquetipo | Nivel | Modificación de Proporciones | Rasgo Visual Clave |
| :--- | :---: | :--- | :--- |
| **Básico / Horda** | 1 | Proporción R6 estándar (1:1). | Cabeza modificada o torso con detalle simple (ej. costillas, grietas). |
| **Rusher / Ágil** | 2 | Torso estrecho, brazos muy largos y pesados, piernas cortas. | Garras gruesas, postura encorvada hacia adelante, ojos `Neon` intensos. |
| **Brute / Tanque** | 2 - 3 | Torso masivo (2x ancho), hombros altos, cabeza pequeña o hundida. | Placas gruesas biseladas, asimetría en un brazo, bloques incrustados. |
| **Espectral / Mago** | 2 | Sin contacto con el suelo, piezas separadas flotando alrededor de un eje. | Cabeza estilo calavera estilizada, núcleos o llamas `Neon` en cuencas. |
| **Amalgama / Jefe** | 3 | Cuerpo compuesto por bloques asimétricos de distintos tonos y tamaños. | Múltiples cabezas/rostros incrustados, cadenas, púas y brazo-arma. |

---

## 4. Especificaciones Técnicas (Blender → Roblox Studio)

1. **Presupuesto de Triángulos:**
   * Enemigos comunes (Niveles 1 y 2): **600 a 1,500 triángulos**.
   * Jefes / Amalgamas (Nivel 3): **1,500 a 2,200 triángulos**.
2. **Estructura para Rigging (`Motor6D`):**
   * En Studio conserva los nombres del dummy elegido. El R6 usa espacios en `Left Arm`, `Right Arm`, `Left Leg` y `Right Leg`.
   * Exportar siempre las extremidades principales como mallas separadas (`Head`, `Torso`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg` o sus equivalentes R15).
   * Mantener los puntos de origen (*pivots*) en las articulaciones estándar para reutilizar sets de animaciones base entre distintos enemigos.
3. **Separación de Detalles y Hitboxes:**
   * Todos los adornos sobresalientes (púas, costillas externas, mechones de hierba/cabello en bloques, cadenas, props) deben exportarse como piezas hijas independientes.
   * En Roblox Studio, unirlas con `WeldConstraint` y configurar `CanCollide = false` y `CanQuery = false` para evitar que interfieran con los disparos o el movimiento.

---

## 5. Plantilla de Instrucción para Generar Nuevos Enemigos
Cuando solicites a la IA diseñar o modelar un enemigo nuevo bajo esta guía, usa esta estructura:

```text
Diseña un enemigo siguiendo las reglas de `enemy_style_guide.md`:
- Rol / Arquetipo: [Ej. Tanque pesado / Rusher rápido / Invocador]
- Nivel de Deformación: [Nivel 1, Nivel 2 o Nivel 3]
- Temática / Elemento: [Ej. Infectado por musgo, esqueleto espectral, mutante de chatarra]
- Paleta de Colores: [2 colores base mate SmoothPlastic + 1 color acento Neon]
- Detalle de Hitbox: Indica qué piezas son estructura base (Motor6D) y qué detalles son adornos sin colisión (CanQuery = false).
```
