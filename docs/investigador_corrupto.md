# Investigador corrupto

Primer jefe del proyecto y cierre del último piso de esta versión. Conserva una manga de bata, visor, respirador, credencial y equipo de campo. Las placas minerales y las flores marfil se concentran en el lado de la garra. El pecho contiene un núcleo ámbar que las placas exponen durante el pulso.

[Modelo editable para Roblox Studio](../assets_build/exports/jefes/Investigador_Corrupto.rbxmx) · [Vistas y escala](../assets_build/exports/jefes/Vista_Investigador.jpg) · [Poses de los ataques](../assets_build/exports/jefes/Poses_Ataques.jpg) · [Vista en movimiento](../assets_build/exports/jefes/Ataques_Investigador.mp4)

## Ataques

Los tiempos son segundos desde que se activa el clip. Cada aviso y cada impacto tiene un sonido distinto.

| Ataque | Clip | Aviso | Impacto | Duración | Lectura para el jugador |
| --- | --- | ---: | ---: | ---: | --- |
| Barrido de garra | `Attack` | 0,19 `Cue` | 0,96 `Contact` | 1,86 | Retuerce el torso y abre las garras. El brazo cruza de lado a lado por delante. |
| Golpe de ruptura | `Special` | 0,24 `Cue` | 1,17 `Release` | 2,30 | Levanta la garra sobre la cabeza y la descarga contra el suelo. |
| Pulso de contención | `Pulse` | 0,34 `Cue` | 1,63 `Release` | 2,77 | El zumbido sube y las placas dejan ver el núcleo. `Reveal` está a 0,95 y `Close` a 2,56. |

Los otros seis clips son `Intro`, `Idle`, `Walk`, `Run`, `Stagger` y `Defeat`. Reposo, marcha y carrera están en bucle. La derrota tiene dos marcadores, `Break` y `Fall`.

## Escala para la arena

- Silueta en reposo de **20,2 × 24,1 × 10,8 studs** de ancho, alto y fondo. La pose más alta, con la garra levantada, llega a **34,9 studs**. El radio máximo de la geometría durante los clips es **20,9 studs** desde el pivote.
- Dejar **42 studs de altura libre** y al menos **50 studs de diámetro sin obstáculos** en la zona de combate del jefe. Una sala de referencia de **90 × 90 studs útiles** deja espacio para rodear ese centro. Las medidas se tomaron con los clips en su escala de entrega y sirven para el futuro mapa.
- El pivote va al suelo y el modelo mira hacia `−Z`. En `Special.Release`, `ClawTipFX` queda aproximadamente en X −7,0, Y 1,2 y Z −9,6 respecto al pivote en coordenadas del modelo. Proyectar ese punto al suelo para fijar la marca de ruptura. `AbilityFX` sigue la palma, `PulseFX` sale del pecho y `FootL`/`FootR` siguen los botines.

## Integración del encuentro

1. Importar `Investigador_Corrupto` en `ServerStorage.GameAssets.Creatures`. La `HumanoidRootPart` es la `PrimaryPart` con pivote al suelo. El rig tiene una base R6 ampliada de 20 `Motor6D` para codos, piernas, garra, placas del núcleo y faldones.
2. Los nueve `KeyframeSequence` viven en `ClipsEditables`. `EnemyAnimator` puede muestrearlos por nombre con los atributos `Anim` y `AnimAt`. La selección y los efectos de los tres ataques deben quedar en el controlador del jefe. `Enemies.Timing` recoge hoy los tiempos de `Attack` y `Special`. El controlador puede leer `Pulse` del mismo modo.
3. La pieza `Nucleo` y su interior tienen `HitZone = "WeakPoint"`. Activar la vulnerabilidad en el servidor entre `Reveal` y `Close`. El servidor también debe definir qué piezas reciben consultas en ese estado, porque el cliente aplica el movimiento visual de los obturadores. Las partes del rig que están ocultas se usan como pivotes.
4. Los clips tienen sus `KeyframeMarker.Value` vinculados a `HumanoidRootPart.AudioEmitter`. El reproductor del bestiario clona el `Sound` indicado por ese valor. `Defeat` necesita mantener juntas las piezas hasta `Fall` y durante el cierre del encuentro. El flujo de muerte normal del bestiario cambia a `Dead` y desarma las juntas.
5. Probar los avisos y alcances en el mapa dedicado. La etapa, la aparición, el daño y la condición de victoria se conectan en Luau.

## Sonidos de Toolbox

Los once `Sound` están incluidos en el modelo y configurados para reproducción espacial. Los avisos se recortaron para ajustarlos a la anticipación de cada animación.

| Instancia | Uso | Recurso |
| --- | --- | --- |
| `Move` | Pisada sobre hormigón | [9118587494](https://create.roblox.com/store/asset/9118587494) |
| `Wake` | Gruñido de la entrada | [9125467848](https://create.roblox.com/store/asset/9125467848) |
| `SweepCue` | Arrastre metálico | [9116893503](https://create.roblox.com/store/asset/9116893503) |
| `SweepHit` | Ráfaga del barrido | [9113080422](https://create.roblox.com/store/asset/9113080422) |
| `SlamCue` | Carraspeo del golpe cargado | [9114623923](https://create.roblox.com/store/asset/9114623923) |
| `SlamHit` | Impacto grave | [9114036511](https://create.roblox.com/store/asset/9114036511) |
| `Charge` | Ascenso del sintetizador | [9117953934](https://create.roblox.com/store/asset/9117953934) |
| `PulseHit` | Descarga eléctrica | [9116272374](https://create.roblox.com/store/asset/9116272374) |
| `Shutter` | Movimiento metálico de las placas | [9116437006](https://create.roblox.com/store/asset/9116437006) |
| `Stagger` | Rotura seca | [9114199750](https://create.roblox.com/store/asset/9114199750) |
| `Defeat` | Caída de escombros | [9125869505](https://create.roblox.com/store/asset/9125869505) |

## Verificación

Studio abrió el .rbxmx, leyó los nueve clips con el módulo `KeyframeClips` y comprobó las 20 articulaciones, los enlaces de los adornos, el pivote al suelo, la apertura del núcleo y la posición de la garra en el impacto. Las pruebas de audio confirmaron carga y duración de los once IDs. La vista en movimiento muestra los tres clips consecutivos en un escenario de previsualización.
