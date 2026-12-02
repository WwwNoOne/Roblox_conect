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
| `lamp.fbx` | Sin uso: la linterna se retiró el 2026-12-02. |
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
`Workspace.Elevator` (con `Body`, `Gate.Door/Frame`, `InteriorZone`, `SpawnPoint1…4`, `SellStation`, `ShopStation`, `StatusGauge.Screen`), `ElevatorDock` en cada mapa (`Workspace.Maps.<Nivel>`), y plantillas de objetos en `ServerStorage.GameAssets` (`Kit_Objetos_De_Recoleccion`, `Beacon`).

## Prioridad 1 (primer prototipo)
| Id | Descripción | Presupuesto / Formato |
| :-- | :-- | :-- |
| `Elevator` | Re-exportar `submarine_A01_v2` con la tabla de renombrados y estética de ascensor | 8000 tris |
| `Level_1` | Primer nivel liminal de prueba (propuesta: oficinas/pasillos amarillos). Con `ElevatorDock`, `TreasureSpawn`, `MachineSpawn`, `CreatureSpawn`, `Patrol1…N` | — |
| `Parada` | Mapa de parada: base y `ElevatorDock`. Nadie sale | — |
| `machine_comm` | Máquina de comunicación reparable (radio/terminal/transmisor). Partes: `Body` (PrimaryPart), `PromptAttachment`, `Screen` (SurfaceGui), `StatusLight` (Neon, rojo→verde) | 3000 tris |
| `puzzle_door` | Puerta bloqueada por puzzle. `Door` (Part móvil), `Frame`, `PromptAttachment`, `StatusLight` | 2500 tris |
| `puzzle_chest` | Cofre/tesoro bloqueado por puzzle | 1500 tris |

## Prioridad 2 **[POR DEFINIR]**
Más niveles, incluido un sustituto del pantano retirado (propuesta de temáticas: piscina vacía / almacén / hotel / estacionamiento), más tipos de criaturas, kit modular de pasillos y salas, props de puzzle (palancas, teclados, fusibles), lobby y traje del jugador.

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

### Interfaz de la tienda de La Parada

La [interfaz editable](assets_build/exports/tienda/TiendaParada.rbxmx) incluye vistas horizontal y
vertical, catálogo desplazable y ficha 3D del arma. La [guía de integración](docs/tienda_ui.md)
documenta la conexión con el controlador de la tienda y la incorporación de armas nuevas.

### Enemigos del próximo prototipo
La [guía de estilo de enemigos](docs/enemy_style_guide.md) fija las proporciones, el rig, los biseles y el presupuesto de cada arquetipo. El prototipo de oleadas usa el zombi clásico.

| Modelo | Arquetipo y nivel | Triángulos | Archivos |
| :-- | :-- | --: | :-- |
| `Zombie_Clasico` | Horda básica, nivel 1. Piel verde, ropa café y brazos al frente en reposo | 1.012 | [Rig en Roblox](assets_build/exports/zombies/Zombie_Clasico.rbxmx) · [GLB](assets_build/exports/zombies/Zombie_Clasico.glb) · [Vista en Studio](assets_build/exports/zombies/Vista_Zombie_Clasico.jpg) |

El modelo tiene seis mallas corporales y seis `Motor6D` con los pivotes del Dummy R6. La cara y la costura de la cintura son cinco detalles soldados, con colisión, consultas y toque desactivados. `HumanoidRootPart` es la `PrimaryPart`, con pivote en el suelo y frente hacia −Z. La carpeta `ClipsEditables` contiene `Idle`, `Walk`, `Run` y `Attack`, con el marcador `Contact` a 0,28 s. La plantilla de arte está en `ServerStorage.GameAssets.Creatures.Zombie_Clasico`. La integración de juego tendrá que definir las hitboxes y los disparadores de animación.

#### Bestiario de cinco pisos

Se entregaron 15 plantillas animadas con sonidos del Creator Store. El [bestiario](docs/bestiario.md)
reúne los identificadores de importación, las vistas y los marcadores de las nueve habilidades.
La configuración de oleadas y la lógica de combate quedan pendientes de integración.

#### Bocetos previos de fábrica

`Zombie_Operario` y `Zombie_Mantenimiento` se conservan como referencias de una exploración previa, con presupuestos superiores al rango vigente de la horda.

| Modelo de revisión | Apariencia | Triángulos | Archivos |
| :-- | :-- | --: | :-- |
| `Zombie_Operario` | Uniforme azul, cabeza grande, ojos marfil, puños anchos y degradado por altura | 1.920 | [Rig en Roblox](assets_build/exports/zombies/Zombie_Operario.rbxmx) · [GLB](assets_build/exports/zombies/Zombie_Operario.glb) |
| `Zombie_Mantenimiento` | Casco ocre, peto gris, guante y bandas reflectantes | 2.024 | [Rig en Roblox](assets_build/exports/zombies/Zombie_Mantenimiento.rbxmx) · [GLB](assets_build/exports/zombies/Zombie_Mantenimiento.glb) |

Cada boceto R15 tiene 15 mallas rígidas, 15 uniones `Motor6D`, `HumanoidRootPart` con pivote en el suelo, frente `−Z` y un `AnimationController` con `Animator`. La carpeta `ClipsEditables` contiene `Idle`, `Walk`, `Run` y `Attack`. El marcador `Contact` está a 0,28 s. El GLB contiene la geometría segmentada y su atlas mate de 128 × 128 px. [Vista frontal, tres cuartos y posterior](assets_build/exports/zombies/Vista_Zombis.png).

### Arsenal de las referencias

La [armería de La Parada](docs/arsenal_referencias.md) contiene 30 armas low poly con mira,
rig de primera persona, clips editables y banco de sonidos. La ficha enlaza los siete paquetes
de modelos e identifica cada arma para el inventario y la tienda.

### Primer jefe del último piso

El [Investigador corrupto](assets_build/exports/jefes/Investigador_Corrupto.rbxmx) es un gigante
de 24,1 studs con bata de campo, garra mineral y núcleo que se abre durante el pulso. Incluye
nueve clips y once sonidos de Toolbox. La [ficha del jefe](docs/investigador_corrupto.md) registra
los marcadores, puntos de efectos, medidas para la arena y la integración pendiente.

La [Unidad de Contención](docs/nivel_6_contencion.md) es su mapa dedicado, `Level_6`.
Contiene la arena de 100 × 100 studs, diez salas de generadores y la bahía sur del ascensor.

### Arma de referencia para primera persona

`Pistola_LowPoly` es un accesorio de primera persona de 1.296 triángulos. La plantilla está en `ServerStorage.GameAssets.Weapons.Pistola_LowPoly`. [Rig en Roblox](assets_build/exports/weapons/Pistola_LowPoly.rbxmx) · [GLB](assets_build/exports/weapons/Pistola_LowPoly.glb) · [Vistas en Studio](assets_build/exports/weapons/Vista_Pistola_LowPoly.jpg).

| Elemento | Uso en el modelo |
| :-- | :-- |
| `ViewmodelRoot` | `PrimaryPart` con pivote en la empuñadura y frente hacia −Z. |
| `Frame` | Cuerpo, con un `Motor6D` al pivote para el retroceso y la inclinación. |
| `Slide`, `Magazine`, `Trigger` | Corredera, cargador y gatillo, articulados de forma independiente con `Motor6D`. |
| `RightGripAttachment`, `SupportGripAttachment` | Marcadores de las manos en `Frame`. |
| `Muzzle`, `Aim` | Marcador de efectos en `Frame` y referencia de mira en `Slide`. |
| `ClipsEditables` | `Idle`, `Fire` y `Reload`. Marcadores visuales `MuzzleFX`, `MagazineOut` y `MagazineIn`. |

Las piezas tienen colisión, consultas y toque desactivados. La integración en juego deberá montar el modelo en la cámara, alinear las manos con los marcadores y disparar los clips según el estado del arma.

### Kit low poly para primera persona

Las cinco plantillas usan `ViewmodelRoot` como pivote y miran hacia −Z. Cada pieza móvil está en una malla separada con su `Motor6D`, y los clips se guardan como `KeyframeSequence` en `ClipsEditables`. Las mallas tienen desactivadas las colisiones, las consultas y los eventos de toque. [Geometría del kit en GLB](assets_build/exports/combat-kit/Kit_Combate_LowPoly.glb) · [Modelos y poses](assets_build/exports/combat-kit/Vista_Kit_Combate.jpg).

| Plantilla | Carpeta de `ServerStorage.GameAssets` | Triángulos | Piezas animables y clips |
| :-- | :-- | --: | :-- |
| [`MP5_LowPoly`](assets_build/exports/combat-kit/MP5_LowPoly.rbxmx) | `Weapons` | 1.056 | Cuerpo, cargador y palanca lateral. `Idle`, `Fire`, `Reload`. |
| [`Escopeta_LowPoly`](assets_build/exports/combat-kit/Escopeta_LowPoly.rbxmx) | `Weapons` | 672 | Cuerpo, palanca y martillo. `Idle`, `Fire`, `Cycle`, `Reload`. |
| [`Cuchillo_LowPoly`](assets_build/exports/combat-kit/Cuchillo_LowPoly.rbxmx) | `Weapons` | 400 | Mango, guarda y hoja. `Idle`, `Slash`, `Inspect`. |
| [`Botiquin_LowPoly`](assets_build/exports/combat-kit/Botiquin_LowPoly.rbxmx) | `Utilities` | 600 | Estuche con suministros visibles, tapa y cierres. `Idle`, `Use`. |
| [`Granada_LowPoly`](assets_build/exports/combat-kit/Granada_LowPoly.rbxmx) | `Utilities` | 604 | Cuerpo y conjunto superior. `Idle`, `Equip`, `Throw`. |

Todos llevan `RightGripAttachment`. Los dos modelos largos y el botiquín llevan también `SupportGripAttachment`. El MP5 y la escopeta incluyen `Muzzle` y `Aim`; los demás incluyen `Tip`, `UseFX` o `ThrowOrigin` según corresponda.

Los marcadores de animación son referencias para la presentación. MP5 usa `MuzzleFX`, `MagazineOut` y `MagazineIn`. La escopeta usa `MuzzleFX`, `CycleBeat` y `ReloadBeat`. El cuchillo usa `Contact`, el botiquín `LidOpen` y `UseFX`, y la granada `Release`. Quedan por integrar la cámara, las manos y la activación de los clips desde el juego.

### Rifle, bate y machete del primer prototipo

Las tres plantillas están en `ServerStorage.GameAssets.Weapons`. Usan `ViewmodelRoot` en la empuñadura, frente hacia −Z, `Motor6D`, `RightGripAttachment` y clips `KeyframeSequence` en `ClipsEditables`. [Geometría en GLB](assets_build/exports/prototype-weapons/Armas_Prototipo_LowPoly.glb) · [Vistas y poses de Studio](assets_build/exports/prototype-weapons/Vista_Armas_Prototipo.jpg).

| Plantilla | Triángulos | Piezas y clips |
| :-- | --: | :-- |
| [`Rifle_LowPoly`](assets_build/exports/prototype-weapons/Rifle_LowPoly.rbxmx) | 1.684 | Cuerpo, cargador y palanca lateral. `Idle`, `Fire`, `Reload`. |
| [`Bate_LowPoly`](assets_build/exports/prototype-weapons/Bate_LowPoly.rbxmx) | 586 | Mango y cuerpo de madera. `Idle`, `Swing`, `Inspect`. |
| [`Machete_LowPoly`](assets_build/exports/prototype-weapons/Machete_LowPoly.rbxmx) | 1.008 | Mango y hoja. `Idle`, `Slash`, `Inspect`. |

El rifle tiene `SupportGripAttachment`, `Aim` y `Muzzle`, y sus clips incluyen `MuzzleFX`, `MagazineOut` y `MagazineIn`. Las armas cuerpo a cuerpo incluyen `Tip` y un marcador `Contact` en cada clip de ataque. El bate añade un marcador de apoyo para la mano. Queda pendiente conectar las tres plantillas al inventario, la tienda y el combate.

### Suministros de munición

Las tres cajas de munición universal están en `ServerStorage.GameAssets.Items`. Comparten la malla original de 616 triángulos y las dimensiones de 1 × 0,6145 × 0,75 studs. La variante se distingue por la paleta y, en las dos nuevas, por el código de la tapa. [GLB de la malla compartida](assets_build/exports/supplies/Municion_LowPoly.glb).

| Suministro | Plantilla | Identificación |
| :-- | :-- | :-- |
| `MunicionP` | [`Municion_LowPoly`](assets_build/exports/supplies/Municion_LowPoly.rbxmx) | Pequeña, verde con franja amarilla. |
| `MunicionM` | [`Municion_Mediana_LowPoly`](assets_build/exports/supplies/Municion_Mediana_LowPoly.rbxmx) | Mediana, azul con franja cian y código `M30`. |
| `MunicionG` | [`Municion_Grande_LowPoly`](assets_build/exports/supplies/Municion_Grande_LowPoly.rbxmx) | Grande, cobriza con franja naranja y código `M50`. |

Queda pendiente asignar las plantillas a los suministros en la configuración del juego.

### Máquinas y puzzles
`machine_comm`: `Body`, `PromptAttachment`, `Screen`, `StatusLight`. `puzzle_door`: `Door`, `Frame`, `PromptAttachment`, `StatusLight`. `puzzle_chest`: `Handle`/`Lid`, `PromptAttachment`.

### Lobby (`Workspace.Lobby`)
`LobbySpawn1…4`, `RoomTerminal` (`Screen`, `PromptAttachment`). Ascensor: `Gate.Door` con `Gate.Frame.DoorClosed` / `DoorOpen` / `EntryPoint` / `ExitPoint` e `InteriorZone`.
