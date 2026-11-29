# Armas en primera persona: pistola (T14, 2026-11-28)

> **29/11/2026:** el sistema completo (subfusil, escopeta, cuchillo, munición universal, zonas de daño, zombi de 100 HP) está en [sistema_armas.md](sistema_armas.md). Los valores de daño y munición de abajo son los del 28/11 y ya no rigen.

Valores de prueba en `Config.Weapons` (la pistola) y `Config.Inventory.Items.Pistola`.

## Juego
* Se empieza con la **pistola** en la ranura 2 (secundaria) y en la mano: 12 balas en el cargador y 48 en reserva (máx. 120).
* **Clic izquierdo** dispara (semiautomática, 0,2 s entre disparos). **Clic derecho** apunta: el arma se centra y la mira queda en el punto central. **R** recarga (1,5 s). Sin balas suena el clic vacío y recarga sola. En móvil, botones «Disparar» y «Recargar».
* Daño 20 (el zombi tiene 60: 3 al cuerpo, 2 a la cabeza ×2). Sin fuego amigo. Cada baja suelta 12 monedas.
* **Munición** (`Municion`, +24): aparece entre los suministros del mapa y se compra en la Parada (30). No ocupa ranura; va a la reserva.

## Piezas
* **`WeaponService`** (servidor): valida cadencia, munición, recarga y que el arma esté en la mano; el rayo de daño sale de la cabeza del jugador (si el origen que manda el cliente se aleja más de 8 studs se ignora) y solo daña `Workspace.Enemies` (`Enemies.Damage`). Avisa a los demás clientes (`WeaponShot`) para el sonido y el fogonazo. Copia los modelos de arma a `ReplicatedStorage.WeaponModels`.
* **`Weapons`** (módulo): munición por jugador en atributos `Mag_<arma>`, `Res_<arma>` y `ReloadUntil`.
* **`WeaponClient`** (cliente): vista en primera persona con el modelo de Codex `Pistola_LowPoly` a escala 0,44 (ajustada por el usuario: −20 % de tamaño, +10 % a la derecha, +5 % abajo), antebrazos y manos del **avatar R15 del jugador** (clonados, a tamaño fijo `Config.Weapons.Arms.Avatar`; la ropa no se copia) agarrando el arma en `RightGripAttachment` / `SupportGripAttachment`: la mano se coloca como un Tool y se gira para que el codo apunte a `RightElbow`/`LeftElbow`, más `LeftTwist` para que la izquierda rodee la empuñadura. Respaldo para avatares sin brazos R15: brazos de bloques (manga oscura y guante). En Studio se afina en vivo con los atributos `DebugElbowR/L` y `DebugTwistR/L` del jugador, clips `Idle`/`Fire`/`Reload` (módulo compartido `KeyframeClips`), fogonazo en el marcador `MuzzleFX`, sonido del cargador en `MagazineIn`, retroceso, balanceo al girar, marcador de impacto y contador de munición. Oculta localmente los brazos reales, la ropa en capas y la pistola soldada a la mano (la ven los demás, con el brazo levantado por `HeldPose`).

## Sonidos (Shapeforms Audio, subidos como audio de la experiencia)
| Uso | Archivo | assetId |
| :-- | :-- | :-- |
| Disparo | GUNPis_Pistol Fire Longer Tail_05 | 118929150684929 |
| Sin balas | GUNMech_Empty Clip Burst B_01 | 93457860586891 |
| Cargador dentro | GUNMech_Insert Clip_04 | 71274913532421 |
| Corredera (sacar / fin de recarga) | GUNMech_Mechanical_12 | 136377311832323 |
| Impacto en enemigo | BLLTImpt_Hit Marker_07 | 118149081773716 |

Icono de bala: `bullet.png` invertido a blanco → 95794518362848. Los originales están en `assets_build/_privado/` (ignorado por git: el repositorio es público).

## Verificado en Play con 1 cliente (2026-11-28)
Pistola en la ranura 2 al empezar, vista y HUD (12/48), disparos con clic real (el cargador baja y los zombis pierden vida), recarga con R (9 → 12, reserva 48 → 45, «RECARGANDO…»), 3 zombis abatidos a tiros → fondo común $36, mira alineada al apuntar y pistola orientada hacia delante en la mano para los demás.

Pendiente: probar con 2 clientes (sonido y fogonazo ajenos), ajustar sensación (retroceso, escala) en manos del usuario, sonidos de zombi.

## Audio del usuario (2026-11-28)
* Acierto: `Workspace.sonidos.bullet_hit` (`Config.Sfx.Hit`); si falta, el de Shapeforms.
* Monedas: `Workspace.sonidos.coin2` (`Config.Sfx.Coin`, LootService).
* Música de los cinco niveles: `Workspace.sonidos.musica_niveles.Acid Factory` (`Config.Audio.Music.Levels`). El lobby mantiene su pista.
* Retirados: la música antigua de nivel (`Musica_background/Nivel(1)`, `Nivel(2)`, `Pendiente(2)`), el bucle de estática `Ambiente_Instalacion` y los gemidos de tubería aleatorios de `FacilityAmbience`, el latido `Heartbeat` de la cordura y los 4 `RoomTone` de estática de radio de Level_4 (también quitados de `tools/audio/install.luau`).
