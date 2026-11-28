# Energía, sectores y evacuación (rediseño 2026-11-28, fase 1 del GDD §7)

Implementa el bucle de la revisión del GDD del 28/11/2026: el avance depende de la energía, no de tesoros.

## Qué cambia
* **Sin tesoros ni cuota.** Se retiraron `TreasureSpawner`, el depósito (`SellStation`, remoto `DepositTreasure`), la cuota, los fallos, la carga y su penalización de velocidad. La tienda de la Parada (`ShopStation`, `RequestPurchase`) sigue igual con el fondo común.
* **Cajas fuertes:** al abrirlas suman `Config.Objectives.Safe.Coins` (60) al fondo común. Es provisional hasta las monedas y suministros de la fase 2.
* **Generadores necesarios** según el tamaño del grupo: `Config.Objectives.Generator.NeededByPlayers = {2, 3, 3, 4, 4}` (1 a 5 jugadores), más `Spare` de reserva.
* **Iluminación por sectores** (`SectorLighting.client`, `Config.Power`): cada generador colocado define un sector y cada luz del mapa pertenece al más cercano. Sin energía solo quedan tenues los circuitos principales (30 % de las luces, el 35 % de ellas intermitentes). Los tubos de neón se apagan con su luz. Al reparar el generador vuelve la luz original del sector.
* **Alerta:** al completar la energía requerida, aviso «¡ALERTA!…» y las luces encendidas laten en rojo hasta que el ascensor baja. `Runs.AlertStarted` queda listo para que las criaturas pasen a búsqueda activa cuando vuelvan.
* **Evacuación:** cualquier vivo dentro del ascensor baja en cuanto hay energía, sin cuenta atrás. Quien siga fuera sube a bordo (`Config.Run.BoardStragglers`), provisional hasta el rescate. En el último nivel (Level_6), evacuar gana la partida (`Evacuated`). Se retiró la baliza (`BeaconService`).
* **Reloj:** 10 min por piso. Al llegar a 0 se pierde la partida (`TimeUp`), decisión del 28/11/2026.
* **Criaturas desactivadas:** `Config.Monster.Enabled = false` (no aparecen ni se construye la navegación). Ponerlo a `true` las devuelve.

## Inventario rápido y linterna (28/11/2026)
* `Config.Inventory`: 4 ranuras. La **linterna ocupa la ranura 1** desde el principio. Las demás quedan vacías para las utilidades, que siguen por decidir en el GDD.
* Servidor: `Inventory.luau` publica el atributo `Inventory` en el Player (`"Linterna,,,"`) y también `CarryCapacity`. `InventoryService` lo reinicia al entrar y al empezar cada partida. `LampService` solo enciende si el jugador lleva la linterna.
* Cliente: con el ratón bloqueado, `1`–`4` usan la ranura; también se puede tocar la ranura (móvil). `F` sigue encendiendo y apagando la linterna. La ranura se ilumina en ámbar con la luz encendida.
* Se quitó el aura de luz del jugador (`PlayerGlow`).

## Contrato servidor → cliente
* `ReplicatedStorage.PowerGrid`: un `Vector3Value` por generador (`Name` = id del generador, `Value` = posición, atributo `Powered`). Está en ReplicatedStorage porque con StreamingEnabled los generadores lejanos no llegan al cliente.
* `Workspace.PowerRestored` (atributo): alerta activa.
* `UpdateHUD`: `powerDone`, `powerNeeded`, `alert`, `money`, `levelLeft`. Ya no lleva `quota`, `deposited`, `failures` ni `advanceIn`.
* Las lámparas de `FacilityAmbience` (etiqueta `LamparaInstalacion`) reciben el factor del sector en el atributo `PowerScale`.

## Pendiente (fases siguientes del GDD)
* Variantes de reparación (cables y palanca), batería de cabina, cámaras por sector.
* Monedas, inventario rápido, tienda nueva, cordura, rescate, pieza del ascensor y cortocircuito.
