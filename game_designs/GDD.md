# GDD — Backrooms Coop (título provisional)

> **Cambio de dirección (2026-11-25):** la temática deja de ser submarina/oceánica y pasa a **espacios liminales tipo Backrooms**, con distintas ambientaciones por nivel. Se elimina todo lo relacionado con el océano (agua, presión, oxígeno, profundidad, fauna marina). El diseño anterior está archivado en [`docs/archivo_oceano/`](../docs/archivo_oceano/) y **no es vigente**.
>
> **Fusión (2026-11-25):** este documento unifica el GDD anterior con el "Documento de Diseño: Exploración Liminal en Ascensor". Es la única versión vigente.
>
> **Rediseño (2026-11-28):** el avance depende de la energía y la evacuación. Esta revisión define el diseño objetivo; el prototipo puede conservar sistemas anteriores hasta su migración.
>
> **Ajustes tras las pruebas (2026-11-28):** reloj a 0 = derrota; se baja con una palanca en la cabina (sin botón Avanzar); la Estación de Control va integrada en la cabina; la batería de la cabina empieza al 50 % y cada generador reparado la llena; el radar es un holograma 3D con filtro por plantas. El pantano (antiguo `Level_2`) se retiró y los niveles se renumeraron en orden (§3).
>
> **Nueva dirección de enemigos (2026-11-28).** Se aprueba como objetivo de diseño un survival horror cooperativo de acción con combate y oleadas. El combate, las oleadas y su balance están pendientes de prototipo. Se retiraron del proyecto las cinco criaturas 2.5D del prototipo y su lógica. La versión actual permite recorrer los mapas sin esas criaturas. Los mapas, los generadores y los sistemas existentes siguen disponibles para esas pruebas.
>
> **Decisiones tras los cambios de criaturas y bucle (2026-11-28):**
> * **Siguiente paso:** oleadas con el zombi básico (`Zombie_Clasico`) y armas en primera persona con animaciones, empezando por `Pistola_LowPoly`; mejorar el aspecto de la vista en primera persona (brazos, arma y retroceso).
> * **Monedas:** las sueltan los enemigos al morir. Las monedas repartidas por el mapa se retiran.
> * **Linterna:** vuelve a ser un botón (`F`, más un botón táctil) y deja de ocupar un espacio del inventario. Conserva la batería.
> * **Cordura:** se descarta (medidor, alucinaciones, respiración y pastillas). Es la única mecánica descartada; el resto del diseño se mantiene.
>
> Las secciones marcadas **[POR DEFINIR]** se detallarán más adelante. No implementarlas hasta que se definan.

## 1. Concepto
Survival horror de acción para **1 a 5 jugadores**, en solitario o cooperativo. El equipo desciende por pisos liminales en un **Ascensor**, su única zona segura y centro de operaciones. En cada piso combate oleadas, restaura la energía y evacúa hacia el siguiente. La meta de la nueva dirección es llegar lo más abajo posible.

* **Ritmo y cooperación.** *Left 4 Dead* orienta la alternancia entre presión y respiros y la necesidad de apoyarse. *DOOM* es la referencia de intensidad y respuesta del combate.
* **Identidad de terror.** La luz, el sonido, los diseños de enemigos y la sensación de quedar rodeado sostienen el terror. La historia puede desarrollarse después de validar la jugabilidad.
* **Historia.** Un robloxiano se infiltra como investigador en el ascensor de un hotel aparecido de la nada para encontrar un artefacto capaz de dar vida y salvar a su hermanita enferma. Texto completo y decisiones sobre los jefes en [historia.md](historia.md). Esta versión cierra con un último piso cuyo jefe es un investigador corrupto, el primero de muchos jefes futuros. En esta versión la historia no se cuenta en el juego; como mucho, en la descripción o en algún diálogo de la vendedora.
* **Objetivos bajo presión.** El equipo se reparte entre combatir, reparar y mantener una ruta de regreso a la cabina.

## 2. Game Loop
1. **Lobby.** Un jugador crea una sala por código o invitación (1–5). El host inicia.
2. **Traslado y preparación.** La puerta se cierra con crujidos, vibración y fundido a negro. El servidor lleva el Ascensor al `ElevatorDock` del piso. Con batería limitada, el equipo dispone de un intervalo breve para revisar objetivos, mutadores y cámaras.
3. **Primera oleada.** La presión comienza en los primeros momentos del piso.
4. **Combate y energía.** El equipo localiza los generadores por sus indicadores y chispas y los repara mientras contiene a las criaturas. Cada reparación ilumina un sector, recarga la cabina y habilita cámaras. Las siguientes oleadas dejan ventanas cortas para recargar, reparar, recoger recursos o reagruparse. Las monedas y los archivos confidenciales siguen siendo desvíos opcionales.
5. **Alerta y evacuación.** Al completar los objetivos obligatorios empieza la alerta roja. En ciertos pisos, un cortocircuito exige destrabar las puertas desde `RepairStation`. Con la puerta operativa y al menos un jugador vivo dentro, se acciona la **palanca de descenso**. Los objetivos obligatorios siguen siendo la condición de avance. Según el piso, incluyen instalar una pieza del Ascensor o hackear una terminal. **[POR DEFINIR]** Si un encuentro especial puede exigir eliminar una oleada completa.
6. **Parada y descenso.** El equipo puede gastar el fondo común antes del siguiente piso. **[POR DEFINIR]** La oferta de armas, munición, consumibles y mejoras. Aumenta la dificultad con la profundidad. Los compañeros que quedaron vivos atrás pueden ser rescatados en el siguiente piso jugable. Si todos mueren, se pierde la partida.

Rotación actual de prueba: `Level_1 → Parada → Level_2 → Parada → Level_3 → Parada → Level_4 → Parada → Level_5`. En el prototipo actual, evacuar en `Level_5` completa la partida. **[POR DEFINIR]** La continuación del descenso y el destino de quienes queden fuera al cerrar esa rotación.

## 3. Mecánicas

### Movimiento y cámara
* PC: `WASD` mover, `Shift` **correr** (con estamina), `Espacio` saltar, `E` interactuar, `F` linterna. Mobile: joystick táctil + botones.
* **Primera persona fija:** sin zoom, cuerpo visible (brazos, manos, torso, piernas) pero sin cabeza; puntito central; el cursor se libera solo en menús (tienda, panel del Ascensor) o con `Alt` izquierdo.
* **Sprint con estamina:** mantener `Shift`; la estamina se gasta al correr y se recupera tras una pausa; al vaciarse queda agotado hasta recuperar un mínimo. **Correr hace ruido.** **[POR DEFINIR]** Qué roles reaccionan al ruido en el nuevo combate.
* **Linterna** (`F`, botón táctil en móvil): luz portátil con batería. No ocupa espacio del inventario ni la mano del arma (decisión 2026-11-28). **[POR DEFINIR]** Qué enemigos del nuevo bestiario reaccionan a la luz.
* **Eliminado:** nadar, oxígeno, agua de Terrain, flotación, niebla por profundidad, dash.

### Temporizador
* **10 minutos por nivel (600 s)** como valor inicial de prueba. Tras las pruebas se evaluará si hace falta más tiempo. Avisos a 2 min, 1 min, 30 s y 10 s. Reloj arriba al centro (ámbar < 2 min, rojo < 1 min).
* Al agotarse, **se pierde la partida** (decisión 2026-11-28; una salida de emergencia queda como posible variante). La alerta y el cortocircuito usan el mismo reloj del piso. Se conserva como referencia para las primeras pruebas de combate. **[POR DEFINIR]** Su duración definitiva y cómo convive con el ritmo de las oleadas.

### Ascensor
* Cabina transitable compartida: puerta, **palanca de descenso** (en la Parada, «Continuar viaje»; en el último piso de la rotación actual, «Evacuar»), `RepairStation`, indicador de estado y **Estación de Control** integrada (§6). Se conserva el modelo `submarine_A01_v2` renombrado a **Ascensor** (ver `creation_models.md`).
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

| Nivel | Bioma | Ejemplos de enemigos por probar |
| :-- | :-- | :-- |
| `Level_1` | Fábrica / complejo industrial | Obreros infectados, criaturas mecánicas, mutaciones industriales |
| `Level_2` | Hospital (varias plantas) | Pacientes mutados, anomalías médicas, criaturas deformadas |
| `Level_3` | Escuela | Marionetas, figuras humanoides extrañas, objetos animados |
| `Level_4` | Mansión | Entidades sobrenaturales, estatuas vivientes, monstruos grotescos |
| `Level_5` | Centro comercial | Maniquíes, mascotas deformadas, criaturas absurdas y hordas mixtas |

**[POR DEFINIR]** Cómo continuar más allá de los cinco mapas actuales. Se pueden probar variaciones de los pisos existentes, nuevos biomas o ciclos de dificultad.

El pantano (antiguo `Level_2`) se retiró el 2026-11-28 porque su diseño daba problemas. Se rehará de otra manera más adelante; su export está en `assets_build/exports/Pantano_retirado.rbxmx`.

Ejemplos de biomas (**[POR DEFINIR]** número final y temática; ver `creation_models.md`):
* **Cerrado (Fábrica / Complejo industrial):** pasillos estrechos, luz artificial controlada, puertas de seguridad electrónicas, pasarelas metálicas sobre maquinaria.
* **Abierto ilusorio (Pantano / Exterior; pendiente de rehacer):** mapa delimitado por obstáculos naturales y niebla densa (`Lighting.Atmosphere`); pasarelas de madera sobre agua que ralentiza y hace ruido; **perímetro exterior de castigo** con emboscadas como idea para ese bioma. (Es un charco de ambientación, no el sistema de agua oceánico eliminado.)

Cada nivel contiene `ElevatorDock`, `MachineSpawn`, marcadores de puzzles, `CreatureSpawn`, `Patrol` y puntos de aparición de monedas o suministros. **[POR DEFINIR]** si se reutilizan los `TreasureSpawn` actuales para monedas.

### Iluminación mixta
* Base oscura con sombras. Los circuitos principales conservan fluorescentes tenues o intermitentes para orientarse durante persecuciones. Las salas secundarias y algunos objetivos pueden estar a oscuras, con monedas, cajas fuertes y amenazas.
* Cada generador recupera la iluminación de su sector. Al entrar en alerta, las luces activas cambian a rojo hasta el cierre. **[POR DEFINIR]** cadencia y opción de luz roja fija con efectos reducidos.

### Objetivos e interacción
* **Generadores:** se conserva el minijuego actual de calibración de fase (detener la aguja dentro de la franja en tres fases). Se añaden dos variantes al diseño: conectar cables con sus terminales correspondientes y accionar una palanca para restablecer el circuito. El zumbido de reparación y el chispazo de fallo dan señales sonoras. **[POR DEFINIR]** Qué enemigos reaccionan a esas señales. El indicador cercano y las chispas ayudan a localizar la máquina averiada. La cantidad escala con el grupo (ejemplo: 2 en solitario, 3–4 en cooperativo). Implementado de forma provisional (2026-11-28): cada generador recibe una variante al azar, sin repetir mientras queden, y el progreso se conserva al interrumpir. La palanca obliga a soltar cuando avisa la sobrecarga. **[POR DEFINIR]** reparto definitivo de variantes y tabla por tamaño de grupo.
* **Pieza del Ascensor:** en ciertos pisos o mutadores, recuperar una bobina o módulo en una sala cerrada e instalarlo en `RepairStation`. Ocupa un espacio, sin penalización de velocidad. Un cortocircuito de clímax puede exigir que el Operador o el primer jugador que regrese destrabe las puertas con una interacción breve. **[POR DEFINIR]** pisos y condiciones del cortocircuito.
* **Terminales, cajas fuertes y puertas:** el hackeo puede ser un objetivo del piso. Las cajas fuertes dan monedas o suministros. Se reaprovechan los diales y los paneles de interruptores de las puertas; los fallos producen señales sonoras que pueden usarse en el nuevo comportamiento de enemigos.
* **Escondites:** interactuar con `E`. **[POR DEFINIR]** Su utilidad durante las oleadas y qué enemigos pueden descubrir a un jugador oculto.
* **Rotación actual** (valores de prueba; los generadores escalan con el grupo):

| Nivel | Objetivos obligatorios |
| :-- | :-- |
| `Level_1` | Generadores |
| `Level_2` | Generadores y pieza del Ascensor |
| `Level_3` | Generadores, hackeo de terminal y cortocircuito |
| `Level_4` | Generadores, pieza del Ascensor y cortocircuito |
| `Level_5` | Generadores, pieza, hackeo y cortocircuito (cierre de la rotación actual) |

### Rescate de compañeros
* Si el Ascensor baja y deja a uno o más compañeros vivos fuera, todos aparecen encerrados juntos en una sola sala de servicio del siguiente piso jugable. Si hay una Parada intermedia, el rescate empieza al entrar al piso. Quienes ya murieron siguen como espectadores.
* El resto del equipo recibe una pista para localizar la sala. Completar un único puzzle en la puerta libera a todos los retenidos. Una variante para probar es que desde dentro se vea una secuencia y desde fuera se introduzca en el panel, con señales disponibles para jugar sin voz.
* El rescate es opcional y comparte los 10 minutos del piso. El equipo puede completar los objetivos y bajar sin rescatar. Si el piso termina con compañeros todavía encerrados, mueren y pasan a espectador.

### Cordura (descartada)
* Descartada el 2026-11-28 con la dirección de combate y oleadas. Se retiran el medidor, el desgaste por oscuridad, las alucinaciones, la respiración ruidosa y las pastillas estabilizadoras. La tensión la sostienen las oleadas, la luz y el sonido.

### Inventario rápido
Inventario clásico de shooter cooperativo, **5 espacios fijos por categoría** (decisión 2026-11-28). Se seleccionan con `1`–`5` y se suelta con `G`, con equivalentes táctiles. La linterna no ocupa espacio (§3, Movimiento).

| Tecla | Espacio | Contenido |
| :-- | :-- | :-- |
| `1` | Arma principal | Fusil, escopeta, subfusil… |
| `2` | Secundaria | Pistola **o** arma cuerpo a cuerpo |
| `3` | Salud | Botiquín o vendaje |
| `4` | Utilidad | Granadas, señuelo, adrenalina, batería… |
| `5` | Utilidad | Igual que el 4 |

Recoger un objeto de una categoría ocupada lo cambia por el que se lleva, que cae al suelo. Las mejoras de un espacio adicional dejan de tener sentido. **[POR DEFINIR]** Arma inicial (pistola), si los objetos de utilidad se apilan y si las granadas son la primera utilidad nueva.

Valores iniciales de balance:

| Ítem | Efecto | Obtención |
| :--- | :--- | :--- |
| Botiquín | Recupera 60% de vida. Aplicación de 3 s con ruido leve. | Parada, cajas fuertes |
| Vendaje | Curación menor y más rápida que el botiquín. **[POR DEFINIR]** valores. | Parada, cajas fuertes |
| Granada | Utilidad arrojadiza con daño en área. **[POR DEFINIR]** daño, radio y precio. | Parada |
| Batería de repuesto | Recarga la linterna o la Estación de Control. | Parada, estanterías |
| Adrenalina | Recupera estamina al 100% y da 8 s de sprint sin consumo. | Parada, puzzles de interruptores |
| Señuelo sonoro | Dispositivo arrojadizo. Emite ruido durante 10 s. Su efecto sobre el nuevo bestiario queda por probar. | Parada, cajas fuertes |

### Enemigos y roles de combate

El bestiario puede incluir zombis, alienígenas, monstruos, anomalías, humanoides y criaturas absurdas, incluidas ideas inspiradas en el humor de los brainrots. Algunas pueden resultar grotescas, extrañas o cómicas. La mayoría se relacionará con el bioma del piso y habrá enemigos recurrentes de otros biomas. La coherencia vendrá de materiales, iluminación, animación y sonido. **[POR DEFINIR]** La proporción de enemigos temáticos y recurrentes.

Cada enemigo necesita una silueta reconocible y una función jugable. Estas funciones pueden asignarse a los modelos disponibles o servir para diseñar criaturas nuevas.

| Rol propuesto | Comportamiento | Qué le exige al equipo |
| :-- | :-- | :-- |
| Básico / corredor | Corre, tiene poca vida y suele atacar en grupo | Controlar la horda |
| Tanque | Lento, resistente y de golpes fuertes | Priorizarlo y cambiar de posición |
| Explosivo | Se acerca y explota. Se puede probar daño en área al eliminarlo | Mantener distancia o aprovechar una reacción en cadena |
| Invocador | Genera o atrae enemigos adicionales | Interrumpir el refuerzo antes de que crezca la horda |
| Especial a distancia | Ataca desde lejos o desde zonas elevadas | Moverse y disputar posiciones altas |
| Secuestrador | Inmoviliza o separa temporalmente a un jugador | Rescatar o cubrir al compañero |
| Jefe | Usa ataques y comportamientos propios | Coordinarse en encuentros que marquen el progreso del descenso |

Para el primer prototipo se puede reutilizar un enemigo básico y unas pocas variantes diferenciadas. **[POR DEFINIR]** El inventario de modelos disponibles y sus funciones definitivas. El [registro del prototipo 2.5D](../docs/criaturas.md) documenta las cinco criaturas retiradas.

### Combate armado y cooperación

El prototipo usará modelos propios para las armas. La primera es `Pistola_LowPoly` (`assets_build/exports/weapons/`), animable en primera persona: sacar, disparar con retroceso, recargar e inactividad. La vista en primera persona se mejora a la vez para que brazos y arma se vean bien al apuntar y moverse. Implementado de forma provisional (2026-11-28, [armas.md](../docs/armas.md)): pistola inicial en la ranura 2, 12 balas por cargador, recarga con R, apuntar con clic derecho y munición como suministro.

* El combate ocurre mientras se cumplen los objetivos del piso. En cooperativo, un jugador puede reparar mientras otros contienen la horda. Puede interrumpir la reparación para defenderse y retomarla con el progreso conservado según las reglas actuales.
* La munición, la recarga y las herramientas de apoyo pueden abrir ventanas para cubrirse y coordinarse. La Estación de Control conserva inicialmente sus funciones de cámaras, radar y apoyo remoto. Se probará su utilidad con el nuevo ritmo.
* Al morir, el jugador pasa a espectador. Al recibir daño se aplica una sacudida corta de cámara y un destello rojo.
* **[POR DEFINIR]** Armas iniciales, inventario de armas, munición, recarga, daño, fuego amigo, recompensas por bajas y economía entre pisos.

### Oleadas y dificultad

* **Primer prototipo:** oleadas solo con `Zombie_Clasico` (básico / corredor), con número, intervalo y límite de activos en `Config`. Las variantes y roles especiales llegan después. Implementado de forma provisional (2026-11-28, [oleadas.md](../docs/oleadas.md)).
* Empezar con oleadas simples configurables. Alternar combinaciones de enemigos básicos y especiales con ventanas breves de menor presión. Escalar la dificultad por profundidad y tamaño del equipo.
* Aprovechar los puntos de aparición variables y las rutas alternativas de los mapas fijos. Evitar apariciones repentinas delante del jugador y limitar los enemigos activos para impedir acumulaciones. La navegación trata las puertas cerradas como obstáculos y mantiene abiertas las rutas de vuelta al Ascensor.
* El Ascensor es zona segura. Los enemigos no detectan ni atacan a jugadores dentro de la cabina. Si todo el equipo está dentro, los enemigos se alejan del acceso.
* Más adelante se puede probar un director de IA inspirado en *Left 4 Dead* que ajuste composición, frecuencia y procedencia de las oleadas al estado del equipo.
* **[POR DEFINIR]** Límite de enemigos activos, duración y frecuencia de oleadas, puntos elegibles de aparición, daño, vida, velocidad, reglas de jefes, escalado por jugadores y presupuesto de rendimiento en móvil.

### Dirección artística y señales de combate

* La [guía de estilo y arquitectura de enemigos](../docs/enemy_style_guide.md) define la dirección **chunky low poly**. Los modelos parten de un rig modular R6 o R15, con volúmenes geométricos biselados, materiales mate y acentos `Neon` en hasta el 10 % de la superficie.
* **Silueta por rol.** La horda usa proporciones clásicas. Los enemigos especializados deforman la silueta y los jefes pueden combinar bloques de forma asimétrica. El uniforme, los accesorios y la paleta conectan cada variante con su bioma.
* **Primer enemigo de horda.** `Zombie_Clasico` es el modelo de referencia de nivel 1, con rig R6, piel verde mate, ropa café y brazos al frente en reposo. Su ficha de entrega está en [Modelos requeridos](../creation_models.md#enemigos-del-próximo-prototipo).
* Distinguir disparos, impactos, recargas y eliminaciones por el sonido. Mostrar reacciones al daño y usar señales reconocibles para enemigos especiales y llegadas de oleadas.
* Reforzar el progreso de generadores y la evacuación con señales claras. La música dinámica y las alarmas pueden acompañar los cambios de intensidad. **[POR DEFINIR]** Si las bajas múltiples, las rachas o sus recompensas aportan valor sin saturar el HUD.

### Economía de partida y progreso permanente
* **Monedas liminales:** las sueltan los enemigos al morir (decisión 2026-11-28; se retiran las monedas repartidas por el mapa). Recogida instantánea al pasar cerca. Se suman al fondo común temporal, sin ocupar inventario ni condicionar el descenso. Las cajas fuertes siguen dando recompensa. Valor inicial: **12 monedas** por zombi básico. **[POR DEFINIR]** valor del resto de tipos de enemigo y tiempo antes de que desaparezcan.
* **Parada:** consumibles y mejoras temporales como mayor alcance de linterna o radar portátil. Los terminales de emergencia del mapa permiten gastar saldo en batería de cabina o una distracción remota. **[POR DEFINIR]** precios, recargas, autorización del gasto común y oferta de armas, munición y mejoras de combate.
* **Archivos confidenciales:** cintas o disquetes opcionales en zonas peligrosas. Insertarlos en la consola del Ascensor concede moneda permanente y desbloquea historias de biomas o criaturas para consultar en el Lobby. **[POR DEFINIR]** si se pueden repetir recompensas y en qué momento se guardan.

## 4. Arquitectura de datos y eventos (Roblox)
* **En memoria:** sala, miembros, piso, mutador y estado de la partida. La partida guarda fondo común, energía de cabina, sectores y cámaras habilitados, objetivos requeridos/completados y alerta. Cada jugador tiene vida, estamina, batería de linterna, inventario y armas.
* **DataStore:** moneda permanente, archivos desbloqueados y cosméticos. El dinero y equipo temporal se reinician con la partida.
* **Servidor:** valida interacción, distancia, minijuegos, inventario, recogida, gasto, batería, ruido, guardado y cierre del piso. El cliente presenta controles, HUD y sonidos.
* **Combate y oleadas propuestos.** El servidor será responsable de validar disparos, recargas y daño, y de controlar las apariciones y el estado de las oleadas. El cliente presentará las animaciones, señales, sonido y HUD de combate. **[POR DEFINIR]** Contratos de eventos, datos de armas y oleadas, y replicación.
* **Eventos del diseño:** `CreateRoom`, `JoinRoom`, `StartRun`, `RequestPurchase`, `RepairMachine`, `SubmitPuzzle`, `SubmitHack`, `ControlAction`, `UpdateHUD` y `RunEnded`. Al migrar, revisar los contratos reales y retirar los flujos antiguos de depósito, venta y cuota. El HUD muestra energía, objetivos, reloj, inventario, munición y saldo. Límite documentado de 20 Hz por cliente (ver `Docs/CLAUDE.md`).

## 5. Rejugabilidad (sin generación procedural)
1. **Spawns variables:** varios puntos posibles para monedas, suministros, archivos, cajas fuertes, generadores y terminales; en cada partida se activa un subconjunto aleatorio.
2. **Rutas variables:** alternar qué puertas están abiertas, cerradas con llave o bloqueadas por escombros.
3. **Mutadores de bioma** (condición aleatoria por piso):
   * *Apagón total:* puertas y computadoras sin energía hasta reparar un generador maestro.
   * *Fuga / inundación:* zonas bajas peligrosas o lentas que obligan a usar el segundo nivel.
   * *Cierre de emergencia:* compuertas que se sellan periódicamente y requieren hackeo rápido.
   * *Inestabilidad acústica:* sin música ambiental. Se puede probar mayor alcance para pasos e interacciones que atraigan a enemigos sensibles al ruido.
4. **Composición de oleadas.** Variar roles, direcciones de aparición y presencia de enemigos recurrentes. Aumentar la exigencia con la profundidad para que el equipo pueda intentar superar su marca anterior.
5. **Clímax de evacuación.** Al completar los objetivos obligatorios, las luces pasan a estado de alerta hasta que el Ascensor se cierra. **[POR DEFINIR]** Cómo cambia la presión enemiga durante esa fase.
6. **Escalado por jugadores.** Los objetivos siguen ajustándose al tamaño del equipo. El escalado de las oleadas para 1 a 5 jugadores se ajustará en pruebas.

## 6. Estación de Control (cooperativo y solitario)
Estación **integrada en la cabina** del Ascensor (decisión 2026-11-28), para que un jugador asuma el rol de **Operador** mientras el resto explora, repara y combate. Su utilidad durante las oleadas queda por probar.

* **Mapa radar táctico (holograma 3D):** maqueta del piso que se puede girar y acercar, con filtro por plantas para los mapas de varios pisos. Muestra puntos en movimiento sin distinguir claramente aliados de enemigos (tensión en la comunicación), los objetivos y el Ascensor.
* **Cámaras de seguridad (CCTV):** vigilar intersecciones clave y detectar amenazas silenciosas. Cada generador habilita las cámaras de su sector.
* **Batería de la cabina:** empieza al 50 % en cada piso y cada generador reparado la llena al 100 %. El radar y las cámaras gastan mientras se usan; las acciones remotas tienen un coste fijo. Sin batería no funciona ningún servicio de la estación.
* **Soporte remoto (con enfriamiento/energía):** abrir o cerrar puertas de seguridad a distancia, activar alarmas o luces en salas lejanas para distraer, enviar códigos de desbloqueo para acelerar hackeos.
* **Modo solitario:** antes de salir se pueden revisar cámaras y radar para trazar una ruta. La tableta comprable extiende el radar fuera del Ascensor. **[POR DEFINIR]** autonomía de la tableta.

## 7. Hoja de ruta sugerida (MVP)

1. Reutilizar la fábrica, sus generadores y la iluminación por sectores. Enemigo básico: `Zombie_Clasico`.
2. Probar un arma funcional (`Pistola_LowPoly`, animada en primera persona) con daño, recarga y feedback sonoro. Los enemigos sueltan monedas. Añadir oleadas simples con límite de enemigos activos y probar unas pocas variantes cuando aporten decisiones distintas.
3. Validar reparación bajo presión, evacuación y descenso en solitario y cooperativo. En una prueba de dos pisos incluir el rescate, la Parada y el rol del Operador.
4. Ajustar navegación, rendimiento en móvil, munición, dificultad, tiempo de reparación y reloj. Ampliar el bestiario y las mejoras cuando esté validado el bucle de reparar, combatir, sobrevivir y descender.
5. Ampliar mutadores, archivos, progreso permanente y cosméticos según el resultado de esas pruebas.

## 8. Alcance

El diseño incorpora combate armado y oleadas a la estructura existente de lobby, mapas fijos, primera persona, linterna, generadores, iluminación por sectores, inventario, Ascensor, rescate y traslado entre pisos. Se probarán el temporizador, los escondites y la Estación de Control con el nuevo ritmo. El quinto mapa es el último disponible para el prototipo. El alcance deja fuera la cordura, los tesoros pesados y su cuota, el rescate de NPCs, la generación procedural de salas y los sistemas oceánicos del prototipo anterior.

## 9. Monetización
* **Propuestas del 29/11:** pagar por revivir primero, más productos de partida, pases y cosméticos. Ver [monetizacion_propuestas.md](../docs/monetizacion_propuestas.md); se decide el 30/11.
* **Dirección:** el juego es cooperativo y admite compras que ayuden durante la partida. También habrá opciones cosméticas por moneda permanente o Robux, como modelos de linterna, colores de haz y marcos de perfil.
* **[POR DEFINIR] Pase de Operador:** insignia de Lobby y posible +15% de moneda permanente tras completar partidas, si esa moneda se limita a cosméticos. El doble voto propuesto afecta la selección del grupo y requiere decisión.
* **[POR DEFINIR] Catálogo de ventajas:** kit inicial con batería o linterna mejorada, reanimación en el Ascensor al activar el siguiente generador (una vez por partida), fondos temporales para el equipo en Parada y selección pagada del próximo mutador. La categoría está permitida. Falta elegir qué productos ofrecer, fijar límites y acordar cómo se decide el mutador cuando la compra afecta a todo el grupo.
