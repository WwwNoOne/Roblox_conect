# GDD — Backrooms Coop (título provisional)

> **Cambio de dirección (2026-11-25):** la temática deja de ser submarina/oceánica y pasa a **espacios liminales tipo Backrooms**, con distintas ambientaciones por nivel. Se elimina todo lo relacionado con el océano (agua, presión, oxígeno, profundidad, fauna marina). El diseño anterior está archivado en [`docs/archivo_oceano/`](../docs/archivo_oceano/) y **no es vigente**.
>
> **Fusión (2026-11-25):** este documento unifica el GDD anterior con el "Documento de Diseño: Exploración Liminal en Ascensor". Es la única versión vigente.
>
> **Rediseño (2026-11-28):** el avance depende de la energía y la evacuación. Esta revisión define el diseño objetivo; el prototipo puede conservar sistemas anteriores hasta su migración.
>
> **Ajustes tras las pruebas (2026-11-28):** reloj a 0 = derrota; se baja con una palanca en la cabina (sin botón Avanzar); la Estación de Control va integrada en la cabina; la batería de la cabina empieza al 50 % y cada generador reparado la llena; el radar es un holograma 3D con filtro por plantas. El pantano (antiguo `Level_2`) se retiró y los niveles se renumeraron en orden (§3).
>
> Las secciones marcadas **[POR DEFINIR]** se detallarán más adelante. No implementarlas hasta que se definan.

## 1. Concepto
De **1 a 5 jugadores** (solitario y cooperativo) descienden por biomas liminales (oficinas vacías, fábricas, almacenes, pantanos, piscinas sin agua, etc.) usando un **Ascensor** que es la **única zona segura** y el centro de operaciones. Restauran la energía, mantienen operativo el Ascensor y escapan contra reloj mientras criaturas tipo nextbot los persiguen. El terror analógico y la cordura acompañan el ritmo frenético: explorar y escuchar, actuar bajo presión y correr al cierre del piso.

## 2. Game Loop
1. **Lobby:** un jugador crea una sala por código o invitación (1–5). El host inicia.
2. **Traslado:** el equipo entra en la cabina. Al cerrar la puerta hay crujidos, vibración y fundido a negro; el servidor lleva el Ascensor al `ElevatorDock` del siguiente piso.
3. **Preparación:** la cabina arranca con batería limitada. El equipo consulta los objetivos, el mutador activo y las cámaras disponibles.
4. **Exploración y energía:** localizar generadores por su indicador cercano y chispas, calibrarlos y evitar amenazas. Cada reparación ilumina su sector, recarga la cabina y habilita cámaras. Las monedas y los archivos confidenciales justifican desvíos opcionales.
5. **Desbloqueo:** alcanzar la energía requerida y cumplir el objetivo adicional del piso, si lo hay. Puede ser instalar una pieza o hackear una terminal.
6. **Clímax y escape:** al completar los objetivos obligatorios empieza la alerta roja y las criaturas buscan activamente. En ciertos pisos, un cortocircuito exige destrabar las puertas desde `RepairStation`. Con los objetivos obligatorios cumplidos, el Ascensor baja al accionar la **palanca de descenso** de la cabina, con al menos un jugador vivo dentro y la puerta sin trabar. Si quedan compañeros vivos fuera, se habilita su rescate en el siguiente piso jugable.
7. **Parada:** comprar equipo con el fondo común antes del siguiente piso. En el último nivel, evacuar completa la partida. **[POR DEFINIR]** destino de quienes queden fuera al evacuar el último piso y número definitivo de pisos. Si todos mueren, derrota.

Secuencia de prueba (5 pisos): `Level_1 → Parada → Level_2 → Parada → Level_3 → Parada → Level_4 → Parada → Level_5`. Los objetivos de cada piso están en §3 («Rotación actual»).

## 3. Mecánicas

### Movimiento y cámara
* PC: `WASD` mover, `Shift` **correr** (con estamina), `Espacio` saltar, `E` interactuar, `F` linterna. Mobile: joystick táctil + botones.
* **Primera persona fija:** sin zoom, cuerpo visible (brazos, manos, torso, piernas) pero sin cabeza; puntito central; el cursor se libera solo en menús (tienda, panel del Ascensor) o con `Alt` izquierdo.
* **Sprint con estamina:** mantener `Shift`; la estamina se gasta al correr y se recupera tras una pausa; al vaciarse queda agotado hasta recuperar un mínimo. **Correr hace ruido** y atrae enemigos.
* **Linterna** (`F`): luz portátil con batería; encenderla protege de la oscuridad y facilita que las criaturas te detecten.
* **Eliminado:** nadar, oxígeno, agua de Terrain, flotación, niebla por profundidad, dash.

### Temporizador
* **10 minutos por nivel (600 s)** como valor inicial de prueba. Tras las pruebas se evaluará si hace falta más tiempo. Avisos a 2 min, 1 min, 30 s y 10 s. Reloj arriba al centro (ámbar < 2 min, rojo < 1 min).
* Al agotarse, **se pierde la partida** (decisión 2026-11-28; una salida de emergencia queda como posible variante). La alerta y el cortocircuito usan el mismo reloj del piso.

### Ascensor
* Cabina transitable compartida: puerta, **palanca de descenso** (en la Parada, «Continuar viaje»; en el último piso, «Evacuar»), `RepairStation`, indicador de estado y **Estación de Control** integrada (§6). Se conserva el modelo `submarine_A01_v2` renombrado a **Ascensor** (ver `creation_models.md`).
* **Indicador del Ascensor:** rombo con la distancia sobre el Ascensor o flecha al borde de la pantalla si está fuera de vista; se oculta cuando se está cerca. Solo en niveles.
* **Eliminado:** casco compartido, presión, implosión. La batería de la cabina alimenta la Estación de Control (§6).

### Niveles: mapas fijos por bioma
Cada nivel es un **mapa fijo diseñado a mano**, con identidad visual y navegación limpia para el *pathfinding*. La rejugabilidad viene de los sistemas de §5, no de generación procedural.

Principios de diseño espacial:
* **El Ascensor en el centro del mapa**, con **3 o 4 salidas** distintas para que un enemigo no bloquee la única entrada/salida.
* **Circuitos cerrados (*loops*):** pasillos y salas forman anillos alrededor de estructuras sólidas. Sin callejones sin salida largos en rutas principales, para poder rodear a los enemigos.
* **Verticalidad táctica:** pasarelas, escaleras y plataformas altas como rutas de escape o zonas de riesgo/recompensa.
* **Escondites** repartidos en pasillos y salas.

Niveles actuales (numerados en el orden de juego):

| Nivel | Bioma |
| :-- | :-- |
| `Level_1` | Fábrica / complejo industrial |
| `Level_2` | Hospital (varias plantas) |
| `Level_3` | Escuela |
| `Level_4` | Mansión |
| `Level_5` | Centro comercial (final) |

El pantano (antiguo `Level_2`) se retiró el 2026-11-28 porque su diseño daba problemas. Se rehará de otra manera más adelante; su export está en `assets_build/exports/Pantano_retirado.rbxmx`.

Ejemplos de biomas (**[POR DEFINIR]** número final y temática; ver `creation_models.md`):
* **Cerrado (Fábrica / Complejo industrial):** pasillos estrechos, luz artificial controlada, puertas de seguridad electrónicas, pasarelas metálicas sobre maquinaria.
* **Abierto ilusorio (Pantano / Exterior; pendiente de rehacer):** mapa delimitado por obstáculos naturales y niebla densa (`Lighting.Atmosphere`); pasarelas de madera sobre agua que ralentiza y hace ruido; **perímetro exterior de castigo** donde una criatura embosca a quien salga de los límites. (Es un charco de ambientación, no el sistema de agua oceánico eliminado.)

Cada nivel contiene `ElevatorDock`, `MachineSpawn`, marcadores de puzzles, `CreatureSpawn`, `Patrol` y puntos de aparición de monedas o suministros. **[POR DEFINIR]** si se reutilizan los `TreasureSpawn` actuales para monedas.

### Iluminación mixta
* Base oscura con sombras. Los circuitos principales conservan fluorescentes tenues o intermitentes para orientarse durante persecuciones. Las salas secundarias y algunos objetivos pueden estar a oscuras, con monedas, cajas fuertes y amenazas.
* Cada generador recupera la iluminación de su sector y reduce las zonas de desgaste de cordura. Al entrar en alerta, las luces activas cambian a rojo hasta el cierre. **[POR DEFINIR]** cadencia y opción de luz roja fija con efectos reducidos.

### Objetivos e interacción
* **Generadores:** se conserva el minijuego actual de calibración de fase (detener la aguja dentro de la franja en tres fases). Se añaden dos variantes al diseño: conectar cables con sus terminales correspondientes y accionar una palanca para restablecer el circuito. El zumbido durante la reparación atrae amenazas; un fallo alerta a patrullas cercanas con un chispazo. El indicador cercano y las chispas ayudan a localizar la máquina averiada. La cantidad escala con el grupo (ejemplo: 2 en solitario, 3–4 en cooperativo). Implementado de forma provisional (2026-11-28): cada generador recibe una variante al azar, sin repetir mientras queden, y el progreso se conserva al interrumpir. La palanca obliga a soltar cuando avisa la sobrecarga. **[POR DEFINIR]** reparto definitivo de variantes y tabla por tamaño de grupo.
* **Pieza del Ascensor:** en ciertos pisos o mutadores, recuperar una bobina o módulo en una sala cerrada e instalarlo en `RepairStation`. Ocupa un espacio, sin penalización de velocidad. Un cortocircuito de clímax puede exigir que el Operador o el primer jugador que regrese destrabe las puertas con una interacción breve. **[POR DEFINIR]** pisos y condiciones del cortocircuito.
* **Terminales, cajas fuertes y puertas:** el hackeo puede ser un objetivo del piso. Las cajas fuertes dan monedas o suministros. Se reaprovechan los diales y los paneles de interruptores de las puertas; fallar puede alertar a criaturas cercanas.
* **Escondites:** interactuar con `E`; algunas criaturas pueden descubrir al jugador si se quedan cerca.
* **Rotación actual** (valores de prueba; los generadores escalan con el grupo):

| Nivel | Objetivos obligatorios |
| :-- | :-- |
| `Level_1` | Generadores |
| `Level_2` | Generadores y pieza del Ascensor |
| `Level_3` | Generadores, hackeo de terminal y cortocircuito |
| `Level_4` | Generadores, pieza del Ascensor y cortocircuito |
| `Level_5` | Generadores, pieza, hackeo y cortocircuito (final) |

### Rescate de compañeros
* Si el Ascensor baja y deja a uno o más compañeros vivos fuera, todos aparecen encerrados juntos en una sola sala de servicio del siguiente piso jugable. Si hay una Parada intermedia, el rescate empieza al entrar al piso. Quienes ya murieron siguen como espectadores.
* El resto del equipo recibe una pista para localizar la sala. Completar un único puzzle en la puerta libera a todos los retenidos. Una variante para probar es que desde dentro se vea una secuencia y desde fuera se introduzca en el panel, con señales disponibles para jugar sin voz.
* El rescate es opcional y comparte los 10 minutos del piso. El equipo puede completar los objetivos y bajar sin rescatar. Si el piso termina con compañeros todavía encerrados, mueren y pasan a espectador.

### Cordura
* Medidor independiente de `Health`. Se desgasta al permanecer en oscuridad total con la linterna apagada, mirar fijamente al Acosador, recibir el screamer del Acechador o presenciar la muerte de un aliado. El apagón y la alerta pueden añadir presión.
* Por debajo del 40%, aparecen siluetas locales 2.5D que se disipan al alumbrarlas, pasos falsos y golpes lejanos. La respiración agitada sí es un ruido real que las criaturas cercanas pueden detectar. La viñeta y la aberración cromática interfieren de forma leve con la calibración. La cordura por sí sola no causa muerte.
* Recuperación lenta y gratuita en el Ascensor o inmediata con pastillas. **[POR DEFINIR]** ritmos de desgaste y recuperación, y cómo limitar la acumulación de efectos.

### Inventario rápido
De 3 a 4 espacios por jugador (**[POR DEFINIR]** capacidad base); acceso con `1`–`4`, soltar con `G` y equivalentes táctiles. Valores iniciales de balance:

| Ítem | Efecto | Obtención |
| :--- | :--- | :--- |
| Pastillas estabilizadoras | Recuperan 50% de cordura y bloquean su pérdida durante 45 s. | Parada, cajas fuertes |
| Botiquín | Recupera 60% de vida. Aplicación de 3 s con ruido leve. | Parada, cajas fuertes |
| Batería de repuesto | Recarga la linterna o la Estación de Control. | Parada, estanterías |
| Adrenalina | Recupera estamina al 100%. Da 8 s de sprint sin consumo y resta 15% de cordura al terminar. | Parada, puzzles de interruptores |
| Señuelo sonoro | Dispositivo arrojadizo. Distrae al Agresivo emitiendo ruido durante 10 s. | Parada, cajas fuertes |

### Criaturas (sin combate)
* **Representación inicial (2.5D + Screamer 2D):** planos animados mirando siempre a cámara (`BillboardGui` multicapa con sprite sheets, cuerpo sensible a la linterna y ojos emisivos en la oscuridad, más partículas/sombra en el piso). Los screamers usan secuencias 2D animadas (sprite sheet + flash + aberración cromática/glitch + sacudida de cámara). Especificación completa y guía de creación en [`docs/criaturas.md`](../docs/criaturas.md).
* **No hay armas:** se sobrevive huyendo, apagando la linterna, agachándose (`C`), escondiéndose en cajas y evitando ruido.
* **Categorías aprobadas para prototipo:**
  1. **Agresivo:** patrulla por el mapa, detecta por vista (mayor con linterna) y oído (`Sprint`, fallos de máquinas/puertas), persigue con frenesí y **mata al atraparte** (con breve aviso previo `Windup` para poder esquivar). Olfatea escondites si te ve entrar o queda pegado.
  2. **Acosador:** observa a distancia desde pasillos oscuros. Si lo miras/alumbras fijo unos segundos se retira a otro sector; si lo ignoras mientras te observa, delata tu posición atrayendo al Agresivo.
  3. **Acechador:** espera en esquinas o junto a cajas `Escondite` (con pista sonora sutil de proximidad). Al pasar o interactuar, lanza un **screamer 2D animado**, **quita vida** (no letal directo) y huye a otra zona.
* **SujetoFeliz (variante agresiva):** aparece lejos y observa inmóvil. Si su objetivo mantiene la mirada, se abalanza a gran velocidad. Si el objetivo lo ignora o aparta la mirada antes del umbral, desaparece. Ver [diseño de SujetoFeliz](../docs/criaturas.md#24-variante-agresiva--sujetofeliz-sujetofeliz).
* **Acosador del Tramo Final:** conserva el acecho habitual. En los últimos segundos aparece y empieza a perseguir despacio hasta el cierre del nivel. Ver [diseño de la variante](../docs/criaturas.md#25-variante--acosador-del-tramo-final-creature_acosador_final_01).
* **Categorías futuras (en estudio):** Ciego/Sonoro (reacciona solo al ruido) y Estatua (solo se mueve cuando nadie la mira).
* **Reglas técnicas ya fijadas:**
  * **Anti-camping en el Ascensor:** al estar todos los jugadores dentro del volumen seguro, los enemigos limpian su objetivo (`Target = nil`) y patrullan hacia nodos lejanos para no bloquear la puerta. Dentro del Ascensor no se puede ser detectado ni atacado.
  * **`PathfindingModifier` / red de navegación:** navegación sobre los mapas fijos respetando puertas cerradas (`Puerta*`) como obstáculo hasta abrirse.
* Muerto → **espectador**. Al recibir daño: sacudida corta de cámara y destello rojo; temblor leve creciente con la cercanía de un enemigo que persigue.

### Economía de partida y progreso permanente
* **Monedas liminales:** recogida instantánea en zonas oscuras, rutas elevadas y cajas fuertes. Se suman al fondo común temporal, sin ocupar inventario ni condicionar el descenso.
* **Parada:** consumibles y mejoras temporales como mayor alcance de linterna, un espacio adicional o radar portátil. Los terminales de emergencia del mapa permiten gastar saldo en batería de cabina o una distracción remota. **[POR DEFINIR]** precios, recargas y autorización del gasto común.
* **Archivos confidenciales:** cintas o disquetes opcionales en zonas peligrosas. Insertarlos en la consola del Ascensor concede moneda permanente y desbloquea historias de biomas o criaturas para consultar en el Lobby. **[POR DEFINIR]** si se pueden repetir recompensas y en qué momento se guardan.

## 4. Arquitectura de datos y eventos (Roblox)
* **En memoria:** sala, miembros, piso, mutador y estado de la partida. La partida guarda fondo común, energía de cabina, sectores y cámaras habilitados, objetivos requeridos/completados y alerta. Cada jugador tiene vida, estamina, cordura, batería de linterna e inventario.
* **DataStore:** moneda permanente, archivos desbloqueados y cosméticos. El dinero y equipo temporal se reinician con la partida.
* **Servidor:** valida interacción, distancia, minijuegos, inventario, recogida, gasto, batería, ruido, guardado y cierre del piso. El cliente presenta controles, HUD, sonidos y alucinaciones locales. El ruido ficticio de las alucinaciones no alimenta la IA.
* **Eventos del diseño:** `CreateRoom`, `JoinRoom`, `StartRun`, `RequestPurchase`, `RepairMachine`, `SubmitPuzzle`, `SubmitHack`, `ControlAction`, `UpdateHUD` y `RunEnded`. Al migrar, revisar los contratos reales y retirar los flujos antiguos de depósito, venta y cuota. El HUD muestra energía, objetivos, reloj, cordura, inventario y saldo. Límite documentado de 20 Hz por cliente (ver `Docs/CLAUDE.md`).

## 5. Rejugabilidad (sin generación procedural)
1. **Spawns variables:** varios puntos posibles para monedas, suministros, archivos, cajas fuertes, generadores y terminales; en cada partida se activa un subconjunto aleatorio.
2. **Rutas variables:** alternar qué puertas están abiertas, cerradas con llave o bloqueadas por escombros.
3. **Mutadores de bioma** (condición aleatoria por piso):
   * *Apagón total:* puertas y computadoras sin energía hasta reparar un generador maestro.
   * *Fuga / inundación:* zonas bajas peligrosas o lentas que obligan a usar el segundo nivel.
   * *Cierre de emergencia:* compuertas que se sellan periódicamente y requieren hackeo rápido.
   * *Inestabilidad acústica:* sin música ambiental; pasos e interacciones atraen enemigos desde más lejos.
4. **Escalado de tensión:** al completar los objetivos obligatorios, las luces pasan a estado de alerta y los enemigos entran en búsqueda activa hasta que el Ascensor se cierra.
5. **Escalado por jugadores:** número de generadores y agresividad de la IA se ajustan automáticamente al número de jugadores (1 a 5).

## 6. Estación de Control (cooperativo y solitario)
Estación **integrada en la cabina** del Ascensor (decisión 2026-11-28), para que un jugador asuma el rol de **Operador** mientras el resto explora.

* **Mapa radar táctico (holograma 3D):** maqueta del piso que se puede girar y acercar, con filtro por plantas para los mapas de varios pisos. Muestra puntos en movimiento sin distinguir claramente aliados de enemigos (tensión en la comunicación), los objetivos y el Ascensor.
* **Cámaras de seguridad (CCTV):** vigilar intersecciones clave y detectar amenazas silenciosas. Cada generador habilita las cámaras de su sector.
* **Batería de la cabina:** empieza al 50 % en cada piso y cada generador reparado la llena al 100 %. El radar y las cámaras gastan mientras se usan; las acciones remotas tienen un coste fijo. Sin batería no funciona ningún servicio de la estación.
* **Soporte remoto (con enfriamiento/energía):** abrir o cerrar puertas de seguridad a distancia, activar alarmas o luces en salas lejanas para distraer, enviar códigos de desbloqueo para acelerar hackeos.
* **Modo solitario:** antes de salir se pueden revisar cámaras y radar para trazar una ruta. La tableta comprable extiende el radar fuera del Ascensor. **[POR DEFINIR]** autonomía de la tableta.

## 7. Hoja de ruta sugerida (MVP)
1. Probar un piso en solitario y en dúo con generadores, iluminación por sectores y evacuación. Validar orientación, interrupciones y clímax con el reloj de 10 minutos. Probar la calibración existente antes de incorporar cables y palanca.
2. Añadir monedas, tienda de Parada, inventario y una herramienta de distracción. Después probar cordura y consumibles.
3. Añadir variantes por piso: pieza del Ascensor, terminal y cortocircuito. Probar el rescate entre dos pisos con varios compañeros retenidos, además de batería, radar y cámaras con el Operador.
4. Añadir archivos, progreso permanente y cosméticos cuando esté validado el bucle.

## 8. Alcance
El diseño conserva lobby por códigos, mapas fijos, primera persona, sprint, linterna, escondites, temporizador, espectador y traslado entre pisos. Quedan fuera los tesoros pesados y su cuota, el rescate de NPCs, el combate, la generación procedural de salas y los sistemas oceánicos del prototipo anterior.

## 9. Monetización
* **Dirección:** el juego es cooperativo y admite compras que ayuden durante la partida. También habrá opciones cosméticas por moneda permanente o Robux, como modelos de linterna, colores de haz y marcos de perfil.
* **[POR DEFINIR] Pase de Operador:** insignia de Lobby y posible +15% de moneda permanente tras completar partidas, si esa moneda se limita a cosméticos. El doble voto propuesto afecta la selección del grupo y requiere decisión.
* **[POR DEFINIR] Catálogo de ventajas:** kit inicial con batería o linterna mejorada, reanimación en el Ascensor al activar el siguiente generador (una vez por partida), fondos temporales para el equipo en Parada y selección pagada del próximo mutador. La categoría está permitida. Falta elegir qué productos ofrecer, fijar límites y acordar cómo se decide el mutador cuando la compra afecta a todo el grupo.
