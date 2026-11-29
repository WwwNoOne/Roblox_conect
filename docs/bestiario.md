# Bestiario de los pisos

Quince modelos de enemigos distribuidos entre los cinco pisos. Cada `.rbxmx` contiene la geometría de Roblox, un rig de seis articulaciones, clips editables y sonidos 3D del Creator Store. Los biseles se concentran en carcasas, blindajes y marcos. Los vendajes, las garras y los paneles de tiza conservan aristas visibles.

[Vista del bestiario](../assets_build/exports/enemies/Vista_Bestiario.jpg) · [Vista en movimiento](../assets_build/exports/enemies/Vista_Movimiento.mp4)

## Modelos

Las velocidades de marcha y carrera son valores iniciales de prueba en studs/s. Las dimensiones son ancho × alto × fondo en reposo, medidos en Studio. Las piezas incluyen la raíz y los adornos.

| Nivel | Modelo | Rol | Silueta y movimiento | Piezas | Medidas | Marcha / carrera |
| --- | --- | --- | --- | ---: | ---: | ---: |
| 1 · Fábrica | [Pinza Ferro](../assets_build/exports/enemies/Pinza_Ferro.rbxmx) | Duelista | Carcasa carmesí, pinza en un brazo y pistón en el otro. Camina a pulsos y ataca con un gancho. | 71 | 3,57 × 4,92 × 1,20 | 6 / 12 |
| 1 · Fábrica | [Vigía Baliza](../assets_build/exports/enemies/Vigia_Baliza.rbxmx) | Especial a distancia | Sonda baja de cuatro patas, con lente frontal y tapa que gira. Avanza en diagonal y se alza antes de escanear. | 76 | 3,57 × 3,34 × 2,13 | 7 / 13 |
| 1 · Fábrica | [Bastión Alarma](../assets_build/exports/enemies/Bastion_Alarma.rbxmx) | Tanque | Blindaje industrial y señal triangular. Se balancea bajo su peso y golpea con un guante ancho. | 71 | 4,52 × 5,86 × 1,74 | 4 / 8 |
| 2 · Hospital | [Paciente Vendado](../assets_build/exports/enemies/Paciente_Vendado.rbxmx) | Horda | Bata verde, bandas desiguales y un ojo visible. Arrastra un pie y se abalanza con ambos brazos. | 25 | 3,33 × 4,77 × 1,10 | 5 / 10 |
| 2 · Hospital | [Celador Válvula](../assets_build/exports/enemies/Celador_Valvula.rbxmx) | Especial a distancia | Máscara de dos filtros, cilindros en la espalda y boquilla en el brazo. Apunta antes de soltar vapor. | 51 | 3,50 × 4,78 × 1,98 | 5 / 9 |
| 2 · Hospital | [Bomba Suero](../assets_build/exports/enemies/Bomba_Suero.rbxmx) | Explosivo | Ampolla lila con baliza superior. Se acerca a saltitos y sacude el depósito antes de la ruptura. | 40 | 2,52 × 3,29 × 1,78 | 6 / 12 |
| 3 · Escuela | [Títere de Tiza](../assets_build/exports/enemies/Titere_Tiza.rbxmx) | Horda | Máscara de tiza y soporte de marioneta. Los hombros y la cabeza se inclinan en sentidos distintos. | 47 | 2,99 × 5,24 × 1,09 | 6 / 11 |
| 3 · Escuela | [Timbre Averiado](../assets_build/exports/enemies/Timbre_Averiado.rbxmx) | Especial de área | Caja de timbre rojo con badajo marfil. Balancea la carcasa y se echa hacia atrás antes de sonar. | 38 | 3,05 × 4,48 × 1,40 | 6 / 11 |
| 3 · Escuela | [Garabato](../assets_build/exports/enemies/Garabato.rbxmx) | Corredor | Figura encorvada de garras de tiza, púas y ojos cian. Corre con los antebrazos por delante. | 69 | 3,53 × 4,71 × 1,64 | 8 / 16 |
| 4 · Mansión | [Topiario Rosado](../assets_build/exports/enemies/Topiario_Rosado.rbxmx) | Control de zona | Seto articulado con flor rosa y hojas en relieve. Se inclina como una rama cargada y barre desde abajo. | 46 | 3,73 × 5,22 × 1,27 | 4 / 9 |
| 4 · Mansión | [Custodio de Brasas](../assets_build/exports/enemies/Custodio_Brasas.rbxmx) | Élite tanque | Broquel de piedra con horno en el pecho. Levanta ambos puños y descarga el peso hacia el suelo. | 82 | 4,98 × 5,12 × 1,85 | 4 / 7 |
| 4 · Mansión | [Retrato Hueco](../assets_build/exports/enemies/Retrato_Hueco.rbxmx) | Espectral a distancia | Marco flotante con máscara y fragmentos articulados. Sus piezas oscilan mientras se desliza. | 55 | 3,57 × 4,85 × 1,43 | 6 / 10 |
| 5 · Centro comercial | [Maniquí de Escaparate](../assets_build/exports/enemies/Maniqui_Escaparate.rbxmx) | Acechador | Figura de escaparate de cara agrietada con marcha de pasarela. Gira los hombros al atacar. | 40 | 3,03 × 5,28 × 1,04 | 5 / 12 |
| 5 · Centro comercial | [Mascota Promocional](../assets_build/exports/enemies/Mascota_Promocional.rbxmx) | Corredor | Conejo de vinilo verde con orejas desiguales y un remiendo. Bota con pasos amplios y un abrazo brusco. | 39 | 3,35 × 4,99 × 1,45 | 7 / 15 |
| 5 · Centro comercial | [Megáfono de Liquidación](../assets_build/exports/enemies/Megafono_Liquidacion.rbxmx) | Invocador | Altavoz de liquidación con antena y maletín. Levanta la bocina para pedir refuerzos. | 53 | 3,71 × 5,32 × 1,72 | 5 / 10 |

## Habilidades con animación y marcadores

El clip `Special` incluye `Cue` para el aviso y `Release` para el efecto. Los tiempos se miden desde `AnimAt`. La tabla describe el comportamiento que debe resolver el servidor.

| Criatura | Habilidad | Aviso / efecto / duración | Comportamiento propuesto |
| --- | --- | --- | --- |
| Vigía Baliza | Destello de escaneo | 0,16 / 0,72 / 1,08 s | Barre un cono visible antes de emitir un pulso corto. Sal del cono o busca cobertura. |
| Bastión Alarma | Pisotón de alarma | 0,14 / 0,80 / 1,32 s | Alza el pie y enciende la señal. El impacto aplica daño en un radio corto alrededor del tanque. |
| Celador Válvula | Nube de vapor | 0,19 / 0,70 / 1,20 s | Apunta la boquilla antes de soltar vapor. Aplica ralentización breve en el área visible. |
| Bomba Suero | Ruptura de ampolla | 0,07 / 0,83 / 1,17 s | Se inmoviliza y agita el depósito. La ruptura afecta un área pequeña y elimina a la criatura. |
| Timbre Averiado | Toque de salida | 0,12 / 0,76 / 1,29 s | El badajo retrocede de forma visible antes del toque. La onda aplica un empuje corto. |
| Topiario Rosado | Raíces rastreras | 0,18 / 0,87 / 1,38 s | Se agacha y raspa el suelo con los brazos. Las raíces ralentizan brevemente en una franja frontal visible. |
| Custodio de Brasas | Descarga de brasas | 0,20 / 0,88 / 1,45 s | Abre el pecho luminoso y golpea el suelo. Una franja de suelo anunciada queda caliente unos segundos. |
| Retrato Hueco | Proyección | 0,13 / 0,79 / 1,31 s | Fija su marco y señala una línea. Una proyección recorre el pasillo y se detiene al chocar con cobertura. |
| Megáfono de Liquidación | Aviso de refuerzos | 0,16 / 0,96 / 1,45 s | Apunta el altavoz hacia arriba y emite una llamada interrumpible. Al terminar pide un refuerzo sujeto al límite de activos. |

## Integración en Studio

1. Importar los modelos en `ServerStorage.GameAssets.Creatures` con el nombre del archivo. Cada rig tiene una `HumanoidRootPart` anclada en la plantilla y frente hacia `−Z`. `Model:PivotTo` coloca el pivote en el suelo. `Enemies.Spawn` ya añade el `Humanoid` R6 y mueve `ClipsEditables` a `ReplicatedStorage.EnemyClips.<Template>` al preparar cada plantilla.
2. Configurar los grupos por nivel y el rol de cada enemigo. El director de oleadas lee `Config.Waves.Zombie` y usa velocidades y alcance comunes. Los atributos de cada modelo `Biome`, `Archetype`, `NominalWalkSpeed` y `NominalRunSpeed` son datos de referencia del asset.
3. Mantener `Idle`, `Walk` y `Run` en bucle. Usar `Attack` con `Contact` a los 0,28 s y luego volver a locomoción. Para los especiales, emitir `Anim = "Special"` y su `AnimAt`. El intérprete actual lee el clip por nombre. El servidor aplica el efecto en `Release` con la validación de vida, visión y zona segura que corresponda. `AbilityFX` marca el punto de montaje visual sobre la parte animada. El servidor debe calcular sus impactos a partir de la raíz y del objetivo, ya que el cliente aplica los `Motor6D.Transform`.
4. Reproducir el `Sound` indicado por el `Value` de los marcadores, dentro de `HumanoidRootPart.AudioEmitter`. `StepLeft` y `StepRight` usan `Move`. `Contact` usa `Attack`. Cada `Cue` y `Release` declara su propio sonido. `KeyframeClips.Load` recoge los tiempos de los marcadores, así que el integrador puede conservar también `KeyframeMarker.Value` o leerlo desde el clip. Limitar los pasos audibles por distancia para que la señal de los especiales se distinga en la horda.
5. Conservar `Detalles` como adornos soldados. `Enemies.Spawn` activa hoy `CanQuery` en todo el cuerpo salvo la raíz. Para los nuevos modelos, preservar la exclusión de adornos o resolver su región al `Part0` del `WeldConstraint`. La Baliza y el Retrato usan partes invisibles en el rig base, así que sus hitboxes se deben probar contra la silueta visible.
6. Probar el primer encuentro de cada rol en Play cooperativo. Comprobar el paso por puertas, el alcance, que los especiales se interrumpen al morir o al cambiar de piso y que el ascensor sigue siendo seguro.

## Sonidos del Creator Store

Los 39 IDs cargaron en el lugar de Studio de este proyecto con duración positiva. Cada instancia tiene alcance 3D, volumen propio y, cuando corresponde, una región breve de reproducción. Proveedor de las grabaciones: ProSoundEffects.

| Criatura | `Move` | `Attack` | `Special` |
| --- | --- | --- | --- |
| Pinza Ferro | [9118327942](https://create.roblox.com/store/asset/9118327942) | [9125782644](https://create.roblox.com/store/asset/9125782644) | — |
| Vigía Baliza | [9118365353](https://create.roblox.com/store/asset/9118365353) | [9125530551](https://create.roblox.com/store/asset/9125530551) | [9126154182](https://create.roblox.com/store/asset/9126154182) |
| Bastión Alarma | [9116541944](https://create.roblox.com/store/asset/9116541944) | [9125661438](https://create.roblox.com/store/asset/9125661438) | [9119159511](https://create.roblox.com/store/asset/9119159511) |
| Paciente Vendado | [9113844218](https://create.roblox.com/store/asset/9113844218) | [9113586144](https://create.roblox.com/store/asset/9113586144) | — |
| Celador Válvula | [9116873552](https://create.roblox.com/store/asset/9116873552) | [9120560491](https://create.roblox.com/store/asset/9120560491) | [9116495977](https://create.roblox.com/store/asset/9116495977) |
| Bomba Suero | [9125409791](https://create.roblox.com/store/asset/9125409791) | [9113263811](https://create.roblox.com/store/asset/9113263811) | [9125409840](https://create.roblox.com/store/asset/9125409840) |
| Títere de Tiza | [9120881818](https://create.roblox.com/store/asset/9120881818) | [9113781512](https://create.roblox.com/store/asset/9113781512) | — |
| Timbre Averiado | [9116873362](https://create.roblox.com/store/asset/9116873362) | [9113584010](https://create.roblox.com/store/asset/9113584010) | [9113420778](https://create.roblox.com/store/asset/9113420778) |
| Garabato | [9116893799](https://create.roblox.com/store/asset/9116893799) | [9113518876](https://create.roblox.com/store/asset/9113518876) | — |
| Topiario Rosado | [9114518070](https://create.roblox.com/store/asset/9114518070) | [9113581977](https://create.roblox.com/store/asset/9113581977) | [9120826936](https://create.roblox.com/store/asset/9120826936) |
| Custodio de Brasas | [9118630399](https://create.roblox.com/store/asset/9118630399) | [9118588165](https://create.roblox.com/store/asset/9118588165) | [9116495722](https://create.roblox.com/store/asset/9116495722) |
| Retrato Hueco | [9113080339](https://create.roblox.com/store/asset/9113080339) | [9113418097](https://create.roblox.com/store/asset/9113418097) | [9113080773](https://create.roblox.com/store/asset/9113080773) |
| Maniquí de Escaparate | [9120918288](https://create.roblox.com/store/asset/9120918288) | [9120918199](https://create.roblox.com/store/asset/9120918199) | — |
| Mascota Promocional | [9125994310](https://create.roblox.com/store/asset/9125994310) | [9125994553](https://create.roblox.com/store/asset/9125994553) | — |
| Megáfono de Liquidación | [9119584908](https://create.roblox.com/store/asset/9119584908) | [9125530957](https://create.roblox.com/store/asset/9125530957) | [9119160581](https://create.roblox.com/store/asset/9119160581) |

## Verificación de entrega

Studio deserializó los 15 archivos con `SerializationService`. Se comprobó la raíz, seis `Motor6D` por rig, los enlaces de los adornos y la lectura de los 69 clips mediante el módulo `KeyframeClips` del juego. Se verificaron el cierre de los bucles y los tiempos de los marcadores de contacto, aviso y efecto. El combate, la reproducción de sonido en partida y las oleadas con estos modelos quedan pendientes de integración y prueba.

## Integración en el juego (29/11, Claude)

- **Plantillas:** los 15 modelos están en `ServerStorage.GameAssets.Creatures` del lugar (hay que guardar el lugar). Rojo pierde el `PrimaryPart` al importar; `Enemies` lo repone con la `HumanoidRootPart`.
- **Estadísticas y pisos:** `Config.Waves.Enemies` guarda la vida, las velocidades, el daño y la habilidad de cada tipo. `Config.Waves.Pools` define qué sale en cada mapa, con peso, oleada mínima y tope de vivos por tipo. La vida sube un 10 % por nivel de profundidad (`HealthPerLevel`). El zombi clásico solo aparece en el nivel 1.
- **Habilidades:** el enemigo se para y marca en el suelo el área de efecto, un círculo o una franja de neón en `Workspace.EnemyFx`. El efecto se resuelve en el marcador `Release` del clip `Special`.
  - Daño en área: Bastión, Bomba y Timbre.
  - Franja: Vigía, Celador, Topiario, Custodio y Retrato. La franja de la Vigía, el Celador y el Retrato se corta en la primera pared y necesita línea de visión.
  - Ralentización: Celador y Topiario, con los atributos `SlowUntil` y `SlowFactor` del jugador, que lee `MovementController`.
  - Empujón: Bastión y Timbre, mediante `PlayerHit` con un vector.
  - Suelo ardiente: Custodio, durante 4 s.
  - Refuerzos: el Megáfono invoca dos Mascotas. Si recibe 30 de daño mientras avisa, se interrumpe.
  - La Bomba revienta y muere sin soltar monedas.
- **A distancia (`Ranged`):** la Vigía, el Celador y el Retrato se quedan quietos apuntando si te ven dentro de su alcance.
- **Acechador:** el Maniquí va a ×0,2 de velocidad mientras alguien lo mira.
- **Zonas de daño:** los adornos de `Detalles` heredan la zona de la pieza del rig a la que van soldados (atributo `HitZone`). Las piezas invisibles del rig no reciben disparos.
- **Sonido:** `EnemyAnimator` reproduce el `Sound` cuyo nombre es el `Value` de cada marcador. Los pasos solo suenan a menos de 45 studs y con un tope de 3 cada 0,25 s.
- **Pruebas:** `ServerStorage.AdminWaves:Invoke("Spawn", {tipo, posición})` hace aparecer un tipo concreto. `AdminRun:Invoke("Money", n)` fija el fondo común.
- **Verificado en Play con 1 jugador:** las 9 habilidades (daño, ralentización, empujón, suelo ardiente, refuerzos y autodestrucción sin botín), el acechador (17 → 3,4 de velocidad al mirarlo) y los sonidos de paso, golpe y especial.
- **Pendiente:** ajustar las cifras jugando, probar con 2 jugadores y ver cómo pasan los tanques por las puertas estrechas.
