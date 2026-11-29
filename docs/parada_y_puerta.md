# Parada, puerta del ascensor y pantallas de carga (29/11/2026)

Decisiones del usuario: integrar la Parada que modeló (con vendedora), quitar la tienda de la cabina, puerta automática con cierre lento por la palanca, pantallas de carga del viaje y retirada de los escondites.

## Parada
* `Workspace.Parada` pasó a `Workspace.Maps.Parada` (cambio del lugar: **guardar en Studio**). El ascensor atraca en su `ElevatorDock`: suelo a la misma altura que la cabina, sin solapes y con la vendedora a ~18 studs de la salida.
* **Tienda:** prompt «Comprar · Vendedora» en `Parada.ShopStation.PromptAttachment`, activo solo en la Parada (`EconomyHandlers`). El remoto `RequestPurchase` exige estar a 16 studs de la `ShopStation` (`NOT_AT_SHOP`). La `ShopStation` de la cabina se movió a `ServerStorage.Respaldo_Cabina`.
* Al pulsar «Continuar viaje», quien siga fuera **sube a bordo** (no queda retenido).

## Puerta del ascensor (`ElevatorService`, `Config.Run`)
* Ya no hay botón de entrar/salir: la puerta se abre sola al llegar a un nivel o a la Parada (`DoorOpenDelay` 1 s + `DoorOpenSeconds` 1,6 s) y se cruza andando.
* La palanca (`Runs.RequestDescend`) la cierra despacio (`DoorCloseSeconds` 4 s; la palanca queda desactivada mientras). Al cerrarse, quien esté en el umbral pasa dentro, **los zombis que estén dentro mueren** (`Runs.DoorShut` → `WaveService`) y, tras `DepartPause` (0,8 s), el ascensor parte. En un nivel, quien siga fuera queda retenido como antes. En el último nivel, el cierre evacúa (victoria).
* Cortocircuito: la puerta se cierra de golpe y aparece «Destrabar puerta» (mantener `UnjamHold`); al destrabarla se vuelve a abrir.
* En el lobby la puerta sigue siendo de `BoardingService`.
* Prueba: `ServerStorage.AdminRun:Invoke("Lever")` tira de la palanca como el primer jugador (solo Studio).

## Pantallas de carga (`DescentFx`)
* `Carga_Ascensor.rbxmx` del usuario se dividió en `src/ReplicatedStorage/Shared/CargaAscensor.rbxmx` («DESCENDIENDO», clip `Descenso` en bucle) y `CargaAscensorTienda.rbxmx` («RUMBO A LA PARADA», clip `DescensoYLlegada` estirado al viaje para que la llegada coincida con el final). Barra y porcentaje según `Config.Run.TravelSeconds`. Sustituyen al fundido a negro con engranaje.

## Munición
* Modelos del usuario: `Municion_LowPoly` (pequeña), `Municion_Mediana_LowPoly`, `Municion_Grande_LowPoly`; la recarga de la tienda usa la grande. Las tres plantillas miden lo mismo, así que la mediana se escala ×1,25 y la grande ×1,5 (`PickupScale`), además del color y el contorno.

## Escondites
* Eliminados `Hiding`, `HidingHandlers` y `HidingView` y `Config.Hiding`; las taquillas quedan en los mapas como decoración. Los zombis ya no ignoran a nadie por estar escondido.

## Verificado en Play (1 cliente)
Lobby → «DESCENDIENDO» (cabina animada, porcentaje) → Level_1 con la puerta abierta sola → palanca: cierre en 4 s, muere solo el zombi de dentro (el de fuera sigue vivo) → «RUMBO A LA PARADA» → atraque en la Parada, puerta abierta, se sale andando hasta la vendedora, compra validada (sin fondos → «Fondos insuficientes»; lejos → `NOT_AT_SHOP`) → palanca con el jugador fuera: sube a bordo y no queda retenido → Level_2. Sin errores en la consola. Cajas de munición con los modelos nuevos y su contorno.
