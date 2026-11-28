# Fase 2 del GDD: inventario, utilidades, monedas, tienda y cordura (2026-11-28)

Valores de prueba en `Config.Inventory`, `Config.LampBattery`, `Config.Loot`, `Config.Sanity` y `Config.Economy.Shop`. Las utilidades son las de la tabla «Inventario rápido» del GDD; la lista sigue en decisión y se cambia solo en Config (más su efecto en `InventoryService.useHeld`).

## Inventario rápido
* 4 ranuras (`Slots`; la mejora «Ranura extra» sube a 5). La **linterna ocupa la ranura 1**.
* **`1`–`4` seleccionan** la ranura y ponen el objeto en la mano. Volver a pulsar la misma tecla deja las manos vacías. **Clic izquierdo usa** lo que está en la mano y **`G` lo suelta** delante (se recoge con `E`). `F` enciende o apaga la linterna y la pone en la mano.
* Móvil: tocar una ranura la selecciona; tocar la ya seleccionada la usa.
* Las teclas solo actúan con el ratón bloqueado (en menús y minijuegos los números son de la interfaz).
* La linterna **solo alumbra en la mano**: cambiar de objeto la apaga. No se puede soltar.
* Servidor: `Inventory.luau` (atributos `Inventory`, `CarryCapacity`, `HeldSlot`), `InventoryService` (remoto `InventoryAction`: `Select` / `Use` / `Drop`).

## Objeto en la mano
* `InventoryService` suelda el modelo `HeldItem` a `RightHand` como un Tool (`RightGripAttachment` · `Grip`). Antes de soldar coloca el modelo en la mano; si no, las soldaduras internas guardan el desfase.
* Modelo: `ServerStorage.GameAssets.Items.<Model>`. La linterna es el modelo que insertó el usuario (Toolbox), limpio y sin scripts; el Tool original queda en `GameAssets._Duplicados`. Su lente se llama `LampOrigin`, así que la luz sale de la mano. Los objetos sin modelo usan una pieza de su color.
* `HeldPose.client` levanta el brazo derecho escribiendo `Transform` del hombro tras el animador (`PreSimulation` y `PreRender`). Girar el `Attachment0` del `AnimationConstraint` no sirve: el animador lo compensa. El brazo sigue la inclinación de la cámara (`Config.Inventory.HeldPose`).

## Utilidades (GDD)
| Objeto | Efecto implementado |
| :-- | :-- |
| Pastillas | +50 de cordura y 45 s sin pérdida (escudo). |
| Botiquín | 3 s de aplicación con ruido leve; +60 % de vida. Cambiar de objeto la cancela. |
| Batería | Linterna al 100 %. |
| Adrenalina | Estamina al 100 %, 8 s de sprint sin gasto y −15 de cordura al terminar. |
| Señuelo | Se arroja hacia donde miras; emite ruido (`Noise`, radio 90) cada segundo durante 10 s. |

* **Batería de la linterna:** 240 s de luz. A 0 se apaga sola; se ve en la ranura (roja por debajo del 20 %).

## Monedas, suministros y tienda
* `LootService`: al empezar un nivel, en los `TreasureSpawn` libres, 18 monedas (5–15 $, se recogen al pasar a 4,5 studs y van al fondo común) y 4 suministros (se recogen con `E`). Reutilizar `TreasureSpawn` es provisional (el GDD no lo ha decidido).
* Cajas fuertes: 40 $ al fondo común y un suministro dentro (`SafeSupplyPool`).
* Tienda de la Parada: consumibles (van al inventario de quien compra) y mejoras del equipo (Ranura extra, Luz potente; esta última ahora sí aplica `Up_Lamp`).

## Cordura
* `Sanity.luau` + `SanityService`: atributo `Sanity` (0–100). Pierde 1/s en oscuridad total, es decir, sector sin energía, linterna apagada y ninguna luz tenue de circuito principal a 18 studs (en Level_1 sin energía, unas 147 de 187 zonas). Pierde 20 al ver morir a un aliado cerca, 15 por screamer y 4/s mirando al Acosador. Recupera 1,5/s en el ascensor. Por sí sola no mata.
* Por debajo de 40: respiración agitada cada 7–13 s. Es **ruido real** (`Noise`) que pueden oír las criaturas.
* `SanityFx.client` (solo local): viñeta violeta que late, leve desenfoque y desfase de color. El cliente comprueba cada 9–20 s si reproduce pasos falsos o golpes (prefijos en `Config.Sanity.Sounds`). La silueta del Acosador y su susurro se retiraron junto con el prototipo 2.5D.
* HUD: barra CORDURA sobre la estamina («ESTABLE» con el escudo de las pastillas).

## Verificado en Play (1 cliente)
Linterna en la mano y visible en primera persona, encendida con clic y apagada al cambiar de objeto. Pastillas, botiquín, batería, adrenalina y señuelo. Soltar y recoger. Moneda al fondo. Efectos de cordura baja activos.

**Pendiente:** 2 clientes (pose del brazo de otros jugadores y objetos en la mano), revisar el `Grip` de la linterna a ojo, sonidos propios y la decisión final de utilidades.
