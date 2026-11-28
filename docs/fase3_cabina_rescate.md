# Fase 3 del GDD: cabina, Estación de Control, pieza, terminal, cortocircuito y rescate (2026-11-28)

Valores de prueba en `Config.Cabin`, `Config.Rescue` y en las etapas de `Config.Run.Stages` (`Part`, `Terminal`, `ShortCircuit`).

## Descenso: palanca en la cabina (decisión del usuario)
* Se retiró el panel antiguo de placa metálica (`ElevatorPanelClient`, `UiArt`) y con él los botones Avanzar/Salir (y los remotos `RequestDescend` / `RequestExit`).
* `CabinService` construye la **palanca de descenso** en la pared derecha de la cabina, junto a la puerta. Mantener `E` 1 s.
  * **En un piso:** baja si los objetivos obligatorios están cumplidos y la puerta no está trabada. Si no, el aviso dice qué falta. El piloto está verde cuando se puede bajar.
  * **En la Parada:** «Continuar viaje».
  * **En el último piso:** «Evacuar», que gana la partida.
* Quien siga fuera al bajar queda **retenido** (ver Rescate). `Config.Run.BoardStragglers = false`.

## Objetivos por etapa
| Etapa | Objetivos |
| :-- | :-- |
| Level_1 (Fábrica) | Generadores |
| Level_2 (Hospital) | Generadores + bobina |
| Level_3 (Escuela) | Generadores + terminal + cortocircuito |
| Level_4 (Mansión) | Generadores + bobina + cortocircuito |
| Level_5 (Centro comercial) | Todo (final) |

El pantano (antiguo Level_2) se retiró el 28/11/2026: su diseño daba problemas. Se quitó de las etapas, de la ambientación y de la música, y el mapa se borró del place. Los demás niveles se renumeraron en orden (Hospital = Level_2 … Centro comercial = Level_5). El export del pantano queda en `assets_build/exports/Pantano_retirado.rbxmx` para rehacerlo más adelante.

* **Bobina** (`Part`): aparece en `PartSpawn` o, sin él, en el `MachineSpawn` libre más lejano. Se recoge con E y ocupa una ranura. Se instala en la **estación de reparación** (la antigua `SellStation`, o un `RepairStation` si Codex lo entrega), manteniendo E 2 s. Si muere quien la lleva, cae al suelo.
* **Terminal** (`Terminal`): modelo de piezas (`Props.BuildTerminal`) en `TerminalSpawn` o en un `MachineSpawn` libre. Se hackea con el mismo minijuego de interruptores que las persianas.
* Con todo cumplido empieza la **alerta**: luces rojas y aviso (`Runs.CheckObjectives` → `Runs.AlertStarted`).
* **Cortocircuito** (`ShortCircuit`): al empezar la alerta, la puerta del ascensor se traba (chispas) y no deja entrar ni salir. Se destraba manteniendo E 3 s en la propia puerta, desde fuera o desde dentro, o en la estación de reparación. Hasta entonces la palanca no baja.

## Estación de Control (integrada en la cabina)
Prompt en `Equipment.ControlStation`. El panel nuevo usa el estilo del HUD (`HudStyle`) y tiene tres pestañas:
* **[1] Radar · holograma 3D** (cambio del 28/11/2026 tras la prueba con 2 jugadores: la silueta 2D no se entendía en mapas de varias plantas):
  * El servidor empaqueta las paredes y suelos del mapa en un buffer de 19 bytes por pieza (hospital, Level_2: 3446 piezas, 64 KB) y el cliente monta la maqueta en un `ViewportFrame`.
  * Se gira arrastrando, la rueda acerca y gira sola despacio.
  * **Plantas:** se detectan por la altura de los suelos y solo cuentan las que tienen superficie real. Al elegir una, se ocultan las de arriba y se atenúan las de abajo.
  * Puntos blancos de movimiento (compañeros y criaturas, sin distinguir), objetivos (G, T, B; en verde si están hechos) y el ascensor, proyectados sobre la maqueta.
  * La alarma se coloca haciendo clic en la maqueta (rayo contra el `WorldModel`).
  * Gasta 0,25 %/s.
* **[2] Cámaras:** una en la salida del ascensor (siempre activa) y una por sector, junto a su generador, que solo funciona con el sector reparado. Al verla, la vista pasa a la cámara con visión nocturna; Q para volver. El servidor pone `ReplicationFocus` en la cámara para que el mapa cargue allí. Gasta 0,6 %/s.
* **[3] Soporte:**
  * Abrir o cerrar persianas a distancia (10 %). Cerrar una vuelve a mezclar su panel.
  * Alarma en un punto del radar: ruido real durante 6 s (8 %).
  * Enviar código a la terminal: resuelve un paso del hackeo (12 %).
* **Batería de la cabina** (ajustada el 28/11/2026):
  * Empieza al 50 % en cada piso y **reparar un generador la llena al 100 %**.
  * Por debajo del 1 % la estación queda **SIN BATERÍA**: el holograma muestra el aviso, se sale de la cámara y se bloquean botones y acciones (antes un 0,4 % se mostraba como 0 % y seguía funcionando).
  * Se ve en el HUD, en el panel de objetivos.

## Rescate
1. Al bajar, quien sigue vivo fuera pasa a una sala sellada lejos del mapa, con pantalla negra «RETENIDO». Ahí espera durante el viaje y la Parada.
2. En el siguiente piso jugable aparece en una **celda**: el marcador `RescueRoom` o, sin él, un hueco amplio junto a un `TreasureSpawn` a más de 70 studs del ascensor. La celda tiene una luz de emergencia roja y una señal «◆ AUXILIO» visible desde lejos.
3. Dentro, la pantalla muestra 4 colores. Fuera, el panel tiene 4 botones (1-4 o clic) y hay que introducir la secuencia; un fallo hace ruido y reinicia. Desde dentro, «Enviar señal» (E en la pantalla, cada 4 s) enciende en el panel el siguiente color, para jugar sin voz.
4. Si el piso termina con la celda cerrada, los encerrados mueren y pasan a espectador.

## Pruebas (Play, 1 cliente)
* **Hospital (hoy Level_2; entonces con terminal):** terminal colocada y 4 cámaras (salida + 3 sectores). Respuestas de la Estación de Control:
  * Radar y silueta.
  * La cámara de salida se ve; la de un sector sin energía da `CAMERA_OFF`.
  * La persiana se abre a distancia y el código resuelve un paso.
  * La batería se descuenta.
* Objetivos completos → alerta → puerta trabada. La palanca se niega («Cortocircuito…»). Se destraba en la estación de reparación y la palanca baja.
* **Pantano (antiguo Level_2, ya retirado):** bobina en el mapa. Fuera al bajar → retenido en la sala de espera. En el siguiente piso, celda con la secuencia visible, señal desde dentro y botones bloqueados desde dentro. Al cerrarse el piso, el encerrado muere.
* Gancho de pruebas solo en Studio: `ServerStorage.AdminRun:Invoke("Complete" | "Info" | "Zone", n | "Depart")`.

**Pendiente:**
* Probar con 2 clientes: introducir la secuencia desde fuera y la bajada con un compañero fuera.
* Instalar la bobina a mano.
* Hackear la terminal entera con el minijuego.
* Recorrer la Parada con la palanca.
* Codex: marcadores `TerminalSpawn` / `PartSpawn` / `RescueRoom` y modelo de `RepairStation`.
* Terminales de emergencia del mapa: el GDD aún tiene por definir los precios.
