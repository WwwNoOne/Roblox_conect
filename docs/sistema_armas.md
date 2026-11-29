# Sistema de armas, munición y balance

> **Estado:** propuesta de diseño del usuario (29/11/2026). Primer prototipo implementado: ver [§0](#0-implementado-en-el-prototipo-29112026).
> **Referencia de balance:** enemigo básico de 100 HP.
> Los valores son provisionales y se ajustarán con pruebas de juego.

## 0. Implementado en el prototipo (29/11/2026)

Valores en `Config.Weapons` y `Config.Inventory.Items`. Código: `WeaponService`, `Weapons`, `WeaponClient`, `Pickups`, `Economy`.

| Arma (id) | Modelo de Codex | Ranura | Cargador / reserva máx. (inicial) | Daño | Cadencia | Notas |
| --- | --- | --- | ---: | ---: | --- | --- |
| Pistola estándar (`Pistola`) | `Pistola_LowPoly` | 2 | 12 / 96 (48) | 34 | 0,2 s, semiautomática | Se empieza con ella. |
| Subfusil estándar (`Subfusil`) | `MP5_LowPoly` | 1 | 30 / 240 (90) | 22 | 0,085 s (~700 RPM), automática | Dispersión 1,2° (×0,35 apuntando). Tienda: 220. |
| Escopeta de corredera (`Escopeta`) | `Escopeta_LowPoly` | 1 | 8 / 48 (24) | 8 × 20 = 160 | 0,85 s + clip `Cycle` | Dispersión 4,5°. Daño pleno hasta 15 studs, baja hasta ×0,35 a 45. Recarga cartucho a cartucho (disparar la interrumpe). Tienda: 260. |
| Cuchillo (`Cuchillo`) | `Cuchillo_LowPoly` | 2 | — | 35 | 0,45 s | Cuerpo a cuerpo, 6 studs, 1 objetivo, impacto en el marcador `Contact`. Sustituye a la pistola en la ranura 2. Tienda: 60. |
| Rifle de asalto equilibrado (`Rifle`) | `Rifle_LowPoly` | 1 | 30 / 180 (60) | 34 | 0,1 s (600 RPM), automático | Dispersión 0,9° (×0,25 apuntando). Tienda: 300. |
| Bate (`Bate`) | `Bate_LowPoly` | 2 | — | 55 | 0,8 s | 7 studs, hasta 2 objetivos, **empuje** de 4 studs y tambaleo de 0,6 s (`StaggerUntil`: la IA no persigue). Clip `Swing`. Tienda: 90. |
| Machete (`Machete`) | `Machete_LowPoly` | 2 | — | 80 | 0,55 s | 7 studs, **hasta 3 objetivos** (daño múltiple). Tienda: 140. |

* **Zombi básico:** 100 HP (antes 60). Pistola: 3 al cuerpo, 2 a la cabeza.
* **Multiplicadores por zona** (`Config.Weapons.Zones`): cabeza ×2, punto débil ×2,5, torso ×1, brazos ×0,85, piernas ×0,75, blindaje ×0,35. Se reconocen por el nombre de la pieza (`Head`/`Eye`/`Mouth`, `Arm`/`Hand`, `Leg`/`Foot`) o por el atributo `HitZone` de la pieza (`Head`, `WeakPoint`, `Torso`, `Arm`, `Leg`, `Armor`), que sirve para criaturas no humanoides.
* **Munición universal:** cajas pequeña (15 %), mediana (30 %) y grande (50 %) de la reserva máxima, redondeando hacia abajo y sin pasar del máximo. Cada caja abastece **una** arma: la que está en la mano si es de fuego y no está llena; si no, la del inventario con la reserva más baja. En la tienda, **recarga completa** (100 %, 40 monedas). Los enemigos no sueltan munición.
* **Armas en la tienda de la Parada:** comprar un arma da cargador lleno y la reserva inicial. Si la ranura está ocupada, el arma anterior cae al suelo. No se puede comprar un arma que ya se lleva.
* **Respuesta al acertar:** el servidor confirma cada impacto. La marca es blanca en un acierto normal, ámbar en la cabeza o un punto débil y roja en una baja.

Pendiente en el prototipo:
* Integrar el rifle de asalto equilibrado, el bate y el machete al inventario, la tienda y el combate. Los modelos y sus clips ya están en [Modelos requeridos](../creation_models.md#rifle-bate-y-machete-del-primer-prototipo).
* Puños como último recurso, granada y botiquín en la mano.

## 1. Objetivo del sistema

El combate debe ser rápido, frenético y satisfactorio, y favorecer la cooperación entre jugadores.

Principios generales:

- Eliminar enemigos básicos debe resultar rápido y satisfactorio.
- La dificultad debe venir sobre todo de la cantidad y la combinación de enemigos.
- Cada categoría de armas debe tener ventajas y desventajas.
- La munición debe generar tensión sin interrumpir demasiado el combate.
- Las armas cuerpo a cuerpo deben permitir seguir combatiendo cuando se agote la munición.
- El combate debe complementar la reparación de generadores y la evacuación en el Ascensor.

## 2. Armas de fuego

El cargador es la munición disponible antes de recargar. La reserva máxima es la munición adicional que puede llevar el jugador.

| Categoría | Variante | Cargador | Reserva máxima | Daño por disparo |
| --- | --- | ---: | ---: | ---: |
| Pistola | Estándar | 12 | 96 | 34 |
| Pistola | Táctica | 18 | 108 | 26 |
| Pistola | Automática | 20 | 120 | 18 |
| Revólver | Pesado | 6 | 48 | 85 |
| Subfusil | Compacto | 25 | 200 | 18 |
| Subfusil | Estándar | 30 | 240 | 22 |
| Subfusil | Alta capacidad | 50 | 250 | 16 |
| Rifle de asalto | Equilibrado | 30 | 180 | 34 |
| Rifle de asalto | Pesado | 25 | 150 | 45 |
| Rifle de asalto | Ráfagas | 30 | 180 | 38 |
| Escopeta | Doble cañón | 2 | 40 | 200 |
| Escopeta | Corredera | 8 | 48 | 160 |
| Escopeta | Semiautomática | 10 | 60 | 110 |
| Escopeta | Automática | 12 | 72 | 90 |
| Ametralladora | Ligera | 75 | 300 | 28 |
| Ametralladora | Pesada | 100 | 400 | 36 |
| Francotirador | Cerrojo | 5 | 30 | 250 |
| Francotirador | Semiautomático | 10 | 60 | 125 |
| Rifle de precisión | Táctico | 15 | 90 | 85 |
| Arma especial | Minigun | 200 | 600 | 20 |
| Arma especial | Lanzacohetes | 1 | 8 | 600 |
| Arma especial | Lanzagranadas | 6 | 24 | 350 |

### Consideraciones

- El daño de las escopetas es la suma de todos los perdigones si impactan en el objetivo.
- El daño de las armas explosivas es el daño máximo de la explosión.
- Las armas explosivas pueden reducir el daño según la distancia al centro de la explosión.
- Las variantes de una misma categoría deben ofrecer estilos de juego distintos.
- No todas las armas tienen que estar disponibles en el lanzamiento.

## 3. Identidad de cada categoría

| Categoría | Ventajas | Desventajas |
| --- | --- | --- |
| Pistolas | Versátiles, ligeras y eficientes. | Menor potencia contra hordas. |
| Revólveres | Daño elevado por disparo. | Cargador reducido. |
| Subfusiles | Cadencia elevada y buena movilidad. | Consumo rápido de munición. |
| Rifles de asalto | Equilibrio entre daño y cadencia. | Sin especialización extrema. |
| Escopetas | Gran daño a corta distancia. | Alcance efectivo reducido. |
| Ametralladoras | Excelente control de hordas. | Recarga lenta y menor movilidad. |
| Francotiradores | Daño elevado y precisión. | Poco eficientes contra grupos numerosos. |
| Rifles de precisión | Potencia y precisión equilibradas. | Menor cadencia que los rifles de asalto. |
| Armas especiales | Gran potencia y control de grupos. | Munición limitada y mayor coste. |

## 4. Armas cuerpo a cuerpo

Permiten seguir combatiendo sin munición. También se pueden usar a propósito para ahorrar recursos o para jugar de otra manera.

| Arma | Daño | Velocidad de ataque | Alcance | Efecto especial propuesto |
| --- | ---: | --- | --- | --- |
| Puños | 15 | Rápida | Muy corto | Ninguno |
| Cuchillo | 35 | Muy rápida | Corto | Ninguno |
| Bate | 55 | Media | Medio | Empuje |
| Tubería | 65 | Media | Medio | Aturdimiento leve |
| Palanca | 70 | Media | Medio | Empuje |
| Machete | 80 | Rápida | Medio | Daño múltiple |
| Katana | 95 | Rápida | Largo | Daño múltiple |
| Hacha | 130 | Lenta | Medio | Daño múltiple |
| Martillo | 160 | Muy lenta | Medio | Aturdimiento |
| Motosierra | 40 por impacto | Continua | Corto | Daño continuo |
| Pala | 75 | Media | Largo | Empuje |
| Sierra circular | 50 por impacto | Continua | Corto | Daño continuo |

### Reglas propuestas

- Las armas cuerpo a cuerpo convencionales no usan munición.
- Las armas pesadas tardan más en recuperarse entre ataques.
- Algunas armas pueden golpear a varios enemigos a la vez.
- Algunas armas pueden empujar o aturdir enemigos.
- Al principio, atacar no debería gastar la misma estamina que correr.
- El cuerpo a cuerpo debe exponer más al peligro que las armas de fuego.

**[POR DEFINIR]**

- Durabilidad de las armas.
- Combustible para armas motorizadas.
- Intervalos exactos entre ataques.
- Alcance en studs.
- Número máximo de enemigos golpeados a la vez.
- Duración del aturdimiento.
- Ataques pesados y secundarios.

## 5. Multiplicadores de daño

| Zona de impacto | Multiplicador |
| --- | ---: |
| Cabeza | x2.00 |
| Punto débil especial | x2.50 |
| Torso | x1.00 |
| Brazos | x0.85 |
| Piernas | x0.75 |
| Zona blindada | x0.35 |

### Fórmulas

    DañoEfectivo = DañoBase * Multiplicador
    Disparos = math.ceil(VidaEnemigo / DañoEfectivo)
    Bajas = math.floor(Cargador / Disparos)
    BajasTotales = math.floor((Cargador + Reserva) / Disparos)

Estas fórmulas no tienen en cuenta fallos, regeneración, dispersión, daño en área ni efectos especiales.

### Puntos débiles

No todas las criaturas tienen que tener la cabeza como punto débil. Según su anatomía pueden tener órganos expuestos, ojos, núcleos energéticos, extremidades concretas, partes sin blindaje o zonas vulnerables durante ciertos ataques. Así se pueden crear enemigos variados que no dependan solo de una anatomía humanoide.

## 6. Vida de referencia de los enemigos

| Categoría | Vida mínima | Vida máxima |
| --- | ---: | ---: |
| Enemigo pequeño | 25 | 50 |
| Corredor | 60 | 80 |
| Enemigo básico | 100 | 100 |
| Enemigo resistente | 150 | 250 |
| Enemigo especial | 300 | 600 |
| Élite | 800 | 1500 |
| Tanque | 2000 | 4000 |
| Minijefe | 5000 | 10000 |
| Jefe | 15000 | 30000 |

Son referencias iniciales. Se ajustarán según el número de jugadores, la profundidad, el daño de las armas y la composición de las oleadas.

### Escalado de dificultad

Por orden de prioridad:

1. Más enemigos.
2. Nuevas variantes de criaturas.
3. Combinaciones de enemigos especiales.
4. Oleadas más frecuentes.
5. Ataques desde distintas rutas.
6. Subidas moderadas de vida y daño.

Hay que evitar que los enemigos básicos se conviertan en esponjas de balas en los pisos avanzados.

## 7. Sistema de munición universal

### Decisiones aprobadas

- La munición es universal como recurso de abastecimiento.
- No hay cajas de munición separadas por calibre.
- Cada arma tiene su propio cargador y su reserva máxima.
- La munición está repartida por los mapas.
- La munición también se puede comprar en la tienda entre pisos.
- Los enemigos no sueltan munición como mecánica habitual.
- Quien agota la munición puede seguir combatiendo con armas cuerpo a cuerpo.

### Funcionamiento

Recoger una caja de munición universal recupera un porcentaje de la reserva máxima del arma seleccionada. Así nunca se encuentra munición incompatible. Cada recogida abastece una sola arma para no duplicar recursos.

| Suministro | Reserva recuperada |
| --- | ---: |
| Caja pequeña | 15% |
| Caja mediana | 30% |
| Caja grande | 50% |
| Compra completa en tienda | 100% |

### Ejemplos de recuperación (redondeo hacia abajo)

| Arma | Reserva máxima | Caja pequeña | Caja mediana | Caja grande |
| --- | ---: | ---: | ---: | ---: |
| Pistola estándar | 96 | 14 | 28 | 48 |
| Revólver pesado | 48 | 7 | 14 | 24 |
| Subfusil estándar | 240 | 36 | 72 | 120 |
| Rifle equilibrado | 180 | 27 | 54 | 90 |
| Escopeta de corredera | 48 | 7 | 14 | 24 |
| Escopeta automática | 72 | 10 | 21 | 36 |
| Ametralladora ligera | 300 | 45 | 90 | 150 |
| Francotirador de cerrojo | 30 | 4 | 9 | 15 |
| Minigun | 600 | 90 | 180 | 300 |
| Lanzacohetes | 8 | 1 | 2 | 4 |
| Lanzagranadas | 24 | 3 | 7 | 12 |

### Fórmula de recuperación

    MunicionRecuperada = math.floor(ReservaMaxima * Porcentaje)
    NuevaReserva = math.min(ReservaActual + MunicionRecuperada, ReservaMaxima)

## 8. Distribución de munición por el mapa

- Los suministros aparecen en puntos predefinidos elegidos al azar.
- El reparto debe animar a explorar las habitaciones secundarias.
- No hay que concentrar todos los suministros cerca del Ascensor.
- La cantidad debe ajustarse al tamaño del equipo.
- Pueden aparecer cerca de generadores, estanterías, cajas fuertes y zonas de riesgo.
- Las cajas de munición deben reconocerse a simple vista.

**[POR DEFINIR]**

- Cantidad de cajas por piso.
- Probabilidad de aparición.
- Reparto según la profundidad.
- Si las cajas son individuales o compartidas.
- Si pueden reaparecer durante las oleadas.
- Si reparar generadores habilita estaciones de suministros.
- Si los jefes pueden soltar suministros como recompensa excepcional.

## 9. Tienda entre pisos

Permite prepararse antes de seguir bajando. Productos posibles: armas de fuego, armas cuerpo a cuerpo, munición universal, botiquines, consumibles, mejoras de armas, equipamiento defensivo y herramientas de apoyo.

**[POR DEFINIR]**

- Precios de las armas.
- Precio de la recarga completa.
- Productos disponibles al azar.
- Rarezas.
- Sistema de mejoras.
- Límites de compra.
- Venta o intercambio de armas.
- Economía individual o compartida.

## 10. Respuesta del combate

Las respuestas visuales y sonoras deben ser claras y satisfactorias.

**Sonido:** disparo distinto por arma, recarga, impactos en enemigos y en superficies, confirmación de puntos débiles y de bajas, aviso de cargador casi vacío, recogida de munición, sonidos propios de los enemigos especiales y música dinámica durante las oleadas.

**Imagen:** retroceso del arma, fogonazo, reacción de los enemigos al recibir daño, marca de impacto, marca de baja, animaciones de muerte, partículas de impacto, posibles indicadores de daño y posibles bajas múltiples y rachas.

No hay que saturar la pantalla con efectos que impidan reconocer las amenazas.

## 11. Armas para el primer prototipo

| Arma | Propósito |
| --- | --- |
| Pistola estándar | Arma inicial equilibrada. |
| Subfusil estándar | Combate de alta cadencia. |
| Rifle de asalto equilibrado | Arma versátil. |
| Escopeta de corredera | Daño elevado a corta distancia. |
| Bate | Control de enemigos en combate cercano. |
| Machete | Combate cuerpo a cuerpo ofensivo. |

Cuando el combate básico esté validado se añadirán más categorías y variantes.

## 12. Datos pendientes de balance

Cada arma necesitará: daño base, cargador, reserva máxima, cadencia (RPM), tiempo de recarga, tiempo de equipamiento, modo de disparo, retroceso, dispersión, alcance efectivo, reducción de daño por distancia, velocidad al llevarla, multiplicadores de daño, precio, rareza y efectos especiales.

Los valores de daño no son definitivos hasta fijar la cadencia y los tiempos de recarga de cada arma.

## 13. Lista de implementación

- [x] Integrar armas de fuego (pistola, subfusil, escopeta).
- [x] Integrar armas cuerpo a cuerpo (cuchillo).
- [x] Configurar cargadores y reservas individuales.
- [x] Implementar munición universal.
- [x] Implementar cajas de munición por el mapa.
- [x] Integrar la compra de munición en la tienda.
- [x] Implementar multiplicadores de daño.
- [x] Ajustar la vida de los enemigos.
- [ ] Implementar la respuesta sonora del combate.
- [ ] Implementar la respuesta visual del combate (marca de impacto y de baja hechas).
- [x] Validar daño y munición en el servidor.
- [ ] Probar el combate contra oleadas.
- [ ] Probar la reparación de generadores bajo presión.
- [ ] Probar partidas en solitario.
- [ ] Probar partidas cooperativas de hasta cinco jugadores.
- [ ] Ajustar la dificultad y la munición disponible.
- [ ] Evaluar el rendimiento en PC y en móvil.

## 14. Filosofía final

Las armas de fuego dan potencia y seguridad a cambio de recursos. Las armas cuerpo a cuerpo dan autonomía a cambio de exponerse al peligro. La escasez de munición debe provocar adrenalina, no aburrimiento.

El combate debe ser rápido, contundente y satisfactorio, y complementar el ciclo principal del juego:

**REPARAR — COMBATIR — SOBREVIVIR — DESCENDER.**

## Verificado en Play con 1 cliente (29/11/2026)

* Subfusil: 22 al torso y 44 a la cabeza (×2). Escopeta: un disparo a 8 studs mata a un zombi de 100. Cuchillo: 2 golpes = 70 de daño. Las marcas «Hit», «Weak» y «Kill» llegan al tirador.
* Recarga de la escopeta cartucho a cartucho (3 → 5 → 6) y un disparo la interrumpe.
* Munición universal: caja mediana en la escopeta +14; con la escopeta llena, la pequeña va a la pistola (+14); tope en 96; con todo lleno no se gasta; con el cuchillo en la mano abastece la escopeta (+7). El mapa reparte `MunicionP/M`.
* Vista en primera persona del subfusil, la escopeta y el cuchillo, y HUD correctos (el cuchillo muestra «— · [CLIC] ATACAR»).
* **Corregido:** el zombi solo podía recibir disparos en la caja de la raíz, porque la plantilla trae todas las piezas con `CanQuery = false`, y nunca había habido disparos a la cabeza. Ahora `Enemies.Spawn` activa las piezas del cuerpo y desactiva la raíz.
* Sin probar: el disparo automático manteniendo el ratón (las sondas no pueden pulsar), la compra en la Parada (la está modelando el usuario) y 2 clientes.

## Sonidos y brazos (29/11/2026, tarde)

Los sonidos de las armas están en el lugar, en `Workspace.sonidos.Armas`, con una carpeta por arma. `Config.Weapons.<arma>.Sounds` los busca por el principio del nombre (`Sfx`), así que se pueden cambiar desde Studio sin tocar código. Con varias variantes (`_1`, `_2`) se elige una al azar.

| Carpeta | Sonidos | Origen |
| --- | --- | --- |
| Pistola | `Pistola_Disparo`, `_CargadorFuera`, `_CargadorDentro`, `_Corredera` | Snake (.22LR, Angel Mag, Semi 22LR Rack) |
| Subfusil | `Subfusil_Disparo`, `_CargadorFuera`, `_CargadorDentro`, `_Corredera` | Snake (5.56 aislado, AR) |
| Escopeta | `Escopeta_Disparo`, `_Palanca` (clip `Cycle`), `_Cartucho` (cada cartucho) | Snake (7.62x54R, Lever, Pump Shell) |
| Rifle | `Rifle_Disparo`, `_CargadorFuera`, `_CargadorDentro`, `_Corredera` | Snake (7.62x39, AK). Preparado para el rifle. |
| Cuchillo | `Cuchillo_Aire` (al atacar), `Cuchillo_Golpe_1/2` (al acertar) | Usuario |
| Bate, Katana, Hacha, Martillo, Motosierra | `<Arma>_Aire`, `<Arma>_Golpe_n`, `Hacha_Suelo`, `Motosierra_Bucle` | Usuario (preparados para cuando haya modelos) |
| Comun | `Arma_Vacia` (sin balas, Shapeforms), `bullet_hit` (acierto con arma de fuego) | Shapeforms / usuario |

Los sonidos del usuario se renombraron; el nombre original queda en su atributo `Original`. Los MP3 de Snake subidos (assetIds) están en `assets_build/_privado/sonidos_armas/subir/ids.json`, fuera de git.

**Brazos en primera persona:** vuelven a ser bloques (mano y antebrazo) color piel, iguales para todos (`Config.Weapons.Arms`: `UseAvatar = false`, `Sleeve`/`Glove`). Con `UseAvatar = true` se recuperan las manos del avatar.

Verificado en Play: los 31 sonidos de `Armas` cargan, cada nombre de `Config` encuentra su sonido y los bloques se ven con la pistola y la escopeta. Falta oírlos disparando de verdad (con el ratón).

## Rifle, bate y machete (29/11/2026)

Verificado en Play con 1 cliente: rifle 34 al cuerpo + 68 a la cabeza = baja; el machete golpea a 3 zombis juntos (80 cada uno); el bate quita 55, empuja al zombi unos 2 studs (con la pared detrás) y lo deja tambaleándose; las tres armas se ven en la mano con los bloques color piel. El machete usa de momento `Katana_Aire` y `Hacha_Golpe` (no tiene sonidos propios).

## Cajas de munición con color y contorno (29/11/2026)

Cada tamaño tiene su color y un contorno (`Highlight`) del mismo color, y el prompt indica cuánto da: **verde** pequeña (+15 %), **azul** mediana (+30 %), **dorada** grande (+50 %). Verificado en Play.
