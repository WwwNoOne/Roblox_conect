# Modelos requeridos (hand-off Claude -> Codex)

> **Cambio de dirección (2026-11-25):** temática Backrooms / espacios liminales. Todo el contenido oceánico anterior está en `assets_build/archive_oceano/` y su manifiesto en `docs/archivo_oceano/`. **No usar nombres ni modelos del archivo.** Ver [GDD](game_designs/GDD.md). Los ítems **[POR DEFINIR]** esperan especificación.

## Estándar de entrega

- Entrega los modelos y mapas en formato Roblox `.rbxmx` dentro de `assets_build/exports/`.
- Usa geometría **low poly estilizada**, con siluetas claras, caras amplias y texturas o materiales de color plano.
- Ambiente liminal: espacios vacíos, iluminación artificial, repetición, sensación de "lugar equivocado". Cada nivel tiene su paleta y temática; usa luz para guiar o destacar.
- Incluye el rig y los clips editables en el `.rbxmx` para criaturas y otros modelos que deban animarse.
- Evita caras visibles coplanares superpuestas. Comprueba en Studio acabado, colisiones, recorridos transitables y animaciones.

## Estado de los archivos existentes

| Archivo | Estado |
| :-- | :-- |
| `submarine_A01_v2.*` (y `submarine_A01.*`, `submarine.fbx`) | **Se conserva como Ascensor.** Codex debe re-exportarlo con los nombres nuevos (tabla de abajo). Hasta entonces los archivos conservan el nombre antiguo. |
| `treasure_small/medium/large.*`, `abismo_A03.blend` | Se conservan (tesoros genéricos). Revisar que no tengan motivos marinos. `abismo_A03.blend` se renombrará al re-exportar. |
| `beacon.*` | Se conserva como candidato a salida/objetivo final **[POR DEFINIR]**. |
| `lamp.fbx` | Se conserva (linterna). |
| `Kit_10_Salas_Vacias_16`, `Kit_Pasillos_Industriales_16`, `Kit_Pasillos_Verticales_16`, `Salas_02_10_Industriales`, `Sala_01_Planta_De_Filtrado`, `Sala_De_Bombeo_160`, `Caja_Industrial_Rectangular`, `Kit_Decoracion_Salas_Ligero`, `Kit_Objetos_De_Recoleccion`, `Kit_Tesoros_Minerales` | **Por revisar.** Posible reciclaje como kit modular liminal. Quitar o reemplazar todo detalle marino (algas, musgo, tuberías de agua, etc.). |
| Todo lo demás (`archive_oceano/`) | Archivado. No usar. |

## Renombrados del Ascensor (antes submarino)

| Antiguo | Nuevo | Nota |
| :-- | :-- | :-- |
| `Submarine` | `Elevator` | Model raíz |
| `Submarine.Hull` | `Elevator.Body` | PrimaryPart, centrado en el interior |
| `Hatch` / `Hatch.Door` / `Hatch.Frame` | `Gate` / `Gate.Door` / `Gate.Frame` | Puerta de salida |
| `HullGauge` | `StatusGauge` | **[POR DEFINIR]** qué muestra; mientras tanto, dinero común/nivel |
| `RepairStation` | **Retirar** | El casco ya no existe. **[POR DEFINIR]** si se reutiliza |
| `SellStation`, `ShopStation` | Sin cambios | |
| `SpawnPoint1…4`, `InteriorZone`, `Lights`, `AlarmLight` | Sin cambios | `AlarmLight` se usa para avisos de criaturas |
| `SubDock` (en mapas) | `ElevatorDock` | Donde se acopla el Ascensor |

El resto de atributos (puntos de entrada/salida, `PromptAttachment`, escala 1.5 sobre la v2: interior 22,3 × 12 × 29,1 studs, puerta 9,3 × 9,6) se mantiene. Quitar toda estética de submarino (casco redondo, ojos de buey, remaches marinos): debe leerse como cabina/ascensor industrial.

## Nombres que el código ya espera (2026-11-26)
`Workspace.Elevator` (con `Body`, `Gate.Door/Frame`, `InteriorZone`, `SpawnPoint1…4`, `SellStation`, `ShopStation`, `StatusGauge.Screen`), `ElevatorDock` en cada mapa (`Workspace.Maps.<Nivel>`), y plantillas de criaturas/objetos en `ServerStorage.GameAssets` (`Creatures/creature_agresivo_01`, `Creatures/creature_acosador_01`, `Creatures/creature_acechador_01`, `Kit_Objetos_De_Recoleccion`, `Beacon`).

## Prioridad 1 (primer prototipo)
| Id | Descripción | Presupuesto / Formato |
| :-- | :-- | :-- |
| `Elevator` | Re-exportar `submarine_A01_v2` con la tabla de renombrados y estética de ascensor | 8000 tris |
| `Level_1` | Primer nivel liminal de prueba (propuesta: oficinas/pasillos amarillos). Con `ElevatorDock`, `TreasureSpawn`, `MachineSpawn`, `CreatureSpawn`, `Patrol1…N` | — |
| `Parada` | Mapa de parada: base y `ElevatorDock`. Nadie sale | — |
| `machine_comm` | Máquina de comunicación reparable (radio/terminal/transmisor). Partes: `Body` (PrimaryPart), `PromptAttachment`, `Screen` (SurfaceGui), `StatusLight` (Neon, rojo→verde) | 3000 tris |
| `puzzle_door` | Puerta bloqueada por puzzle. `Door` (Part móvil), `Frame`, `PromptAttachment`, `StatusLight` | 2500 tris |
| `puzzle_chest` | Cofre/tesoro bloqueado por puzzle | 1500 tris |
| `creature_agresivo_01` | Criatura **Agresivo** (perseguidor letal, estilo *Cave Dweller/Nextbot*). Plano 2.5D + sprite sheet cuerpo/ojos. Ver [docs/criaturas.md](docs/criaturas.md) | 2 PNG ≤1024² + `.rbxmx` |
| `creature_acosador_01` | Criatura **Acosador** (observador a distancia, estilo *Herobrine/Watcher*). Plano 2.5D + ojos emisivos. Ver [docs/criaturas.md](docs/criaturas.md) | 2 PNG ≤1024² + `.rbxmx` |
| `creature_acechador_01` | Criatura **Acechador** (emboscada en esquinas/escondites con screamer 2D). Plano 2.5D + sprite sheet screamer. Ver [docs/criaturas.md](docs/criaturas.md) | 2-3 PNG ≤1024² + `.rbxmx` |
| `sujetoFeliz` | Variante agresiva de máscara flotante. Observa inmóvil, embiste ante una mirada sostenida y desaparece si el objetivo aparta la vista. `Category = "Aggressive"`, `Behavior = "SujetoFeliz"`. Ver [docs/criaturas.md](docs/criaturas.md#24-variante-agresiva--sujetofeliz-sujetofeliz). | 1 PNG 1024² + `.rbxmx` |
| `creature_acosador_final_01` | Variante 2.5D del Acosador con persecución lenta y persistente en el tramo final. `Category = "Stalker"`, `Behavior = "FinalPursuit"`. Ver [docs/criaturas.md](docs/criaturas.md#25-variante--acosador-del-tramo-final-creature_acosador_final_01). | 2 PNG 1024² + `.rbxmx` |

## Prioridad 2 **[POR DEFINIR]**
Más niveles, incluido un sustituto del pantano retirado (propuesta de temáticas: piscina vacía / almacén / hotel / estacionamiento), más tipos de criaturas, kit modular de pasillos y salas, props de puzzle (palancas, teclados, fusibles), lobby y traje/linterna del jugador.

## Lobby
Escena simple con `LobbySpawn1…4` y `RoomTerminal` (+ `Screen`, `PromptAttachment`). El Ascensor real (`Workspace.Inicial.Elevator`) está encajado en la pared norte (`NorthWall_West` + `NorthWall_Lintel`) y se entra andando por su `Gate.Door` (26/11: sustituye al antiguo `ElevatorPreview` decorativo).

## Contrato de nombres (Claude -> Codex)
Los scripts buscan por **nombre exacto** (sensible a mayúsculas) con `FindFirstChild(..., true)`. No renombrar. Los `ProximityPrompt`, `SurfaceGui` y sonidos los añade el script. Partes decorativas: `CanCollide = false`. Partes de control: transparentes, `CanCollide = false`, `Anchored = true`.

### Ascensor (`Elevator`, Model)
`Body` (PrimaryPart), `SpawnPoint1…4`, `InteriorZone` (volumen), `Gate` (`Door`, `Frame`; Attachments `InsidePrompt`, `OutsidePrompt`, `EntryPoint`, `ExitPoint`, `DoorOpen`, `DoorClosed`), `SellStation`, `ShopStation` (cada una con `PromptAttachment`), `StatusGauge` (`Screen`, `Fill`), `Lights`.

### Tesoros (`Treasure_Small`, `Treasure_Medium`, `Treasure_Large`)
`Handle` (PrimaryPart), `GripPoint` (Attachment), `Glow` opcional. Valor y peso los asigna el script.

### Puntos en los niveles
| Nombre | Tipo | Uso |
| :-- | :-- | :-- |
| `TreasureSpawn` | Attachment | Atributo `Size` = `Small`/`Medium`/`Large` |
| `MachineSpawn` | Attachment | Dónde va una `machine_comm` |
| `PuzzleSpawn` | Attachment | Según el nombre del Part padre: `Cofre*` → caja fuerte; `Puerta*` → persiana con panel de interruptores en el vano (atributos opcionales `Width`/`Height` en el Part). Otros tipos **[POR DEFINIR]** |
| `CreatureSpawn` | Attachment | Origen de una criatura |
| `Patrol1…N` | Attachment | Ruta de patrulla, orden numérico |
| `HideSpot` | Part (volumen) | Zona donde esconderse **[POR DEFINIR]** |
| `TerminalSpawn` | Attachment | Terminal de hackeo (etapas con `Terminal`). Sin él se usa un `MachineSpawn` libre |
| `PartSpawn` | Attachment | Bobina del ascensor (etapas con `Part`), idealmente en una sala cerrada. Sin él, el `MachineSpawn` libre más lejano al ascensor |
| `RescueRoom` | Part (volumen) | Sala de servicio donde aparecen los compañeros retenidos (la celda se apoya en su base, frente = `-Z`). Sin ella se busca un hueco amplio junto a un `TreasureSpawn` lejos del ascensor |

### Mapas (`Workspace.Maps`)
| Mapa | Hijos mínimos |
| :-- | :-- |
| `Maps.Level_1…N` | `Platform` (base) y `ElevatorDock` (eje Z = frente), más los puntos de arriba |
| `Maps.Parada` | `Platform` y `ElevatorDock` |

Opcional: `Bounds`. El ascensor debe quedar oculto en un nicho/cuarto de acople; `Gate.ExitPoint` da al área explorable.

### Criaturas (`Model`, estándar 2.5D inicial — ver [docs/criaturas.md](docs/criaturas.md))
* **Planos 2.5D (prototipo y primera línea):** `Root` (`Part` invisible, `PrimaryPart`, frente = `-Z`), `BodyBillboard` (`AlwaysOnTop = false`, `LightInfluence = 1`, hijo `Sprite` `ImageLabel`), `EyesBillboard` (`AlwaysOnTop = false`, `LightInfluence = 0`, hijo `Eyes` `ImageLabel`), opcionales `FloorShadow`, `AuraParticles`, `EyeLight`, `Grab` (`Attachment`). Atributos en el `Model`: `Category`, `BodyImage`, `EyesImage`, `SpriteCols`, `SpriteRows`, `AnimFps`, y para `Ambusher`: `ScreamerImage`, `ScreamerCols`, `ScreamerRows`, `ScreamerFrames`.
* **Si más adelante pasan a 3D:** conservan `Root`, `Hitbox` y `Grab`, añadiendo `AnimationController` + `Animator` con clips `Idle`, `Walk`/`Run`, `Attack`.

### Máquinas y puzzles
`machine_comm`: `Body`, `PromptAttachment`, `Screen`, `StatusLight`. `puzzle_door`: `Door`, `Frame`, `PromptAttachment`, `StatusLight`. `puzzle_chest`: `Handle`/`Lid`, `PromptAttachment`.

### Lobby (`Workspace.Lobby`)
`LobbySpawn1…4`, `RoomTerminal` (`Screen`, `PromptAttachment`). Ascensor: `Gate.Door` con `Gate.Frame.DoorClosed` / `DoorOpen` / `EntryPoint` / `ExitPoint` e `InteriorZone`.
