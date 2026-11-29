# Level_6 · Unidad de Contención

[Modelo editable de Roblox](../assets_build/exports/Level_6.rbxmx) · [Planta](../assets_build/exports/Level_6_Planta.png) · [Vistas en Studio](../assets_build/exports/Level_6_Vista.jpg) · [Ficha del Investigador corrupto](investigador_corrupto.md)

## Recorrido

La cabina atraca en la bahía sur, entre los sectores 06 y 07. Desde el andén se llega al anillo de servicio por un acceso recto señalizado. El anillo mide 18 studs de ancho, conecta las diez salas y tiene cuatro pasos hacia la arena. Cada sala de generador tiene dos entradas abiertas de 11 studs y un puesto delimitado al fondo. La señalización de cada sector se lee desde el pasillo.

La arena mide 100 × 100 studs y tiene el techo a 46,2 studs. El centro queda libre para la garra y el pulso del Investigador. Cuatro parapetos sólidos alrededor del perímetro sirven de cobertura y las marcas en el suelo delimitan la zona de combate.

| Sector | Sala | Ala |
|---|---|---|
| 01 | Muestreo | Norte |
| 02 | Resonancia | Norte |
| 03 | Observación | Este |
| 04 | Refrigeración | Este |
| 05 | Diagnóstico | Este |
| 06 | Respaldo | Sur |
| 07 | Reserva | Sur |
| 08 | Ventilación | Oeste |
| 09 | Filtrado | Oeste |
| 10 | Archivo | Oeste |

## Puntos de integración

Las coordenadas corresponden al archivo recién importado, en studs.

| Instancia | Posición o uso |
|---|---|
| `ElevatorDock` | `PrimaryPart` en (0, 6, 115), giro Y de 180°. El eje +Z de la cabina apunta hacia el anillo. |
| `Platform` | Andén de 40 × 62 studs, con superficie en Y = 0. El `ExitPoint` de la cabina acoplada queda en Z = 96,5. |
| `Marcadores.BossSpawnAnchor.BossSpawn` | `Attachment` en (0, 0, 0) con giro Y de 180°. Su cara frontal −Z apunta hacia la bahía sur. |
| `Marcadores.BossArena` | Volumen guía invisible. `PivotRadius = 18` y `ClawVisualRadius = 20.9` mantienen la silueta del jefe dentro del espacio central en sus animaciones actuales. `ClearHeight = 42` marca la altura mínima. |
| `MachineSpawn` | Diez `Attachment`, uno por modelo `Sector01` a `Sector10`. La orientación de cada marcador señala al interior de su propia sala. |
| `Bounds` | `NavFloors = "0"` y `NavSpacing = 6`. |
| `Patrol1` a `Patrol15` | Puntos del grafo en arena, anillo y andén. |
| `ArenaGateN`, `ArenaGateE`, `ArenaGateS`, `ArenaGateW` | `Attachment` interiores para indicar los cuatro accesos. |

Importar el modelo como `Workspace.Maps.Level_6`. El ascensor, el jefe y las máquinas se colocan con las plantillas del juego. La etapa, las condiciones de victoria y el número de generadores activos quedan para la integración del encuentro. El selector actual de objetivos usa los marcadores disponibles según la cuota de la etapa. Al conectar el encuentro, definir el uso de las oleadas normales y acotar el pivote del jefe al radio del volumen guía.

## Verificación en Studio

En una partida temporal, `MapNav` construyó un único componente de 930 nodos. Desde el punto de salida del ascensor se alcanzaron el centro de la arena y los diez `MachineSpawn`. Se pasaron barridos de colisión por las 20 entradas de servicio y los cuatro pasos de la arena.

La cabina de juego, de 26,56 × 13,6 × 31,56 studs, encajó en la bahía acoplada al `ElevatorDock`. El paso desde `ExitPoint` hasta la arena quedó libre. `Props.Place` colocó los diez generadores a ras de suelo, mirando hacia la sala y sin colisiones con el mapa. El Investigador se comprobó a escala en el punto de aparición.

Estos comandos regeneran el modelo y la planta desde la raíz del proyecto.

```sh
python3 tools/levelgen/containment.py
python3 tools/levelgen/containment_plan.py
```

## Integración en el juego (29/11, Claude)

- **Mapa:** está en `Workspace.Maps.Level_6`, desplazado (−1600, 50, 1755) para no solaparse con los demás. El jefe está en `ServerStorage.GameAssets.Creatures.Investigador_Corrupto`. Son cambios del lugar: hay que guardarlo.
- **Etapa:** es la última de `Config.Run.Stages`, tras una Parada.
  - Aparecen 10 generadores y hacen falta todos (`Generators = 10`).
  - El tiempo del piso es de 15 min (`LevelSeconds = 900`).
  - Las oleadas van a la mitad (`WaveScale = 0.5`) y mezclan enemigos de todos los pisos (`Waves.Pools.Level_6`).
  - Para ganar hay que reparar los 10 generadores, derrotar al jefe y tirar de la palanca. Al cerrarse la puerta se gana.
- **Jefe (`BossService`, `Config.Bosses`):**
  - Duerme invulnerable hasta que alguien entra en la arena; entonces reproduce `Intro` y despierta.
  - Se mueve por CFrame, con la raíz anclada, dentro de un radio de 18 studs.
  - Barrido (`Attack`): franja de 30 de daño que empuja.
  - Golpe de ruptura (`Special`): disco donde cae la garra, 45 de daño.
  - Pulso (`Pulse`): onda de 45 studs con 32 de daño; los parapetos la paran. Entre `Reveal` y `Close` expone el núcleo (×2,5). Si el núcleo recibe 350 de daño en ese tiempo, el jefe se aturde.
  - Al morir reproduce `Defeat` sin desarmarse.
  - Tiene barra de vida (`BossHud`) y su objetivo en el panel de energía.
  - Gancho de pruebas: `ServerStorage.AdminBoss:Invoke("Info" | "Damage", n | "Attack", tipo)`.
- **Vuelta al lobby:** `Config.Run.LobbyPlaceId`. Hoy vale `nil` y se vuelve a la sala de este lugar. Cuando el lobby sea otra experiencia, se pone su PlaceId y `RunHandlers` teletransporta a la tripulación al terminar.
- **Comprobado en Play con 1 jugador:**
  - Llegada al piso con 10 generadores y el jefe dormido con 5000 de vida.
  - El jefe despierta y lanza el Pulso (32 de daño); el núcleo se abre.
  - Las armas le quitan vida.
  - Derrota con las juntas intactas y la alerta al completar los objetivos.
  - La palanca da victoria y a los 8 s se vuelve al lobby.
- **Pendiente:**
  - El mapa no tiene `TreasureSpawn`. En su lugar, cada generador tiene al lado una caja grande de munición (`Stages[].GeneratorLoot = "MunicionG"`, `LootService`). No hay botiquines en el piso.
  - Ajustar la vida y el daño del jefe jugando.
  - Probar con 2 jugadores.
