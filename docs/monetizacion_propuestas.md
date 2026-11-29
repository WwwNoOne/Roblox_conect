# Propuestas de monetización (borrador para decidir el 30/11)

El juego es cooperativo, así que una compra que ayuda a uno ayuda a todo el grupo y no se percibe como «pagar para ganar» contra otros jugadores. Aun así conviene poner límites para que la partida siga teniendo tensión. Todo se vende con Robux mediante `MarketplaceService`:
- **Developer Products:** compras que se repiten, como revivir o fondos.
- **Game Passes:** compras permanentes, como cosméticos y ventajas fijas.

## 1. Revivir (la más obvia) — producto repetible

- **Qué hace:** quien ha muerto en un piso compra «Revivir» desde la pantalla de espectador y reaparece dentro del ascensor con la vida llena. Conserva su inventario, o recibe el equipo inicial si se le cayó.
- **Precio orientativo:** 25 R$ la primera vez en la partida, 50 R$ la segunda y 75 R$ las siguientes. El precio sube para que no sea infinito y barato.
- **Límites propuestos:**
  - Como mucho una vez por piso y jugador, para que morir siga importando.
  - No se puede durante la pelea con el jefe una vez despierto, o solo cuando no queden compañeros vivos (por decidir).
  - Si muere todo el grupo, la partida se pierde igual. Podría haber un «Revivir al grupo» más caro (150 R$) disponible unos segundos antes de la derrota.
- **Variante social:** «Revivir a un compañero», que compra otro jugador para el caído. Fomenta la cooperación y suele vender bien en juegos cooperativos.
- **Integración:**
  - `ProcessReceipt` en el servidor, idempotente: guardar el `PurchaseId` en DataStore para no aplicar dos veces la misma compra.
  - Comprobar en el servidor que el jugador sigue en partida, muerto y en un piso válido. Si no, devolver `NotProcessedYet` o no ofrecer la compra.
  - El botón va en `SpectatorClient`. El revivir reutiliza la reaparición en el ascensor de `Runs` y `RescueService`.

## 2. Otros productos dentro de la partida (repetibles)

| Producto | Qué hace | Precio orientativo | Límite / nota |
| --- | --- | --- | --- |
| Fondos de la tripulación | +300 $ al fondo común en la Parada | 40 R$ | Una vez por Parada. Ayuda a todo el grupo |
| Caja de munición instantánea | Recarga completa de todas tus armas | 15 R$ | Dos veces por piso |
| Botiquín de emergencia | Un botiquín en tu ranura de salud | 15 R$ | Una vez por piso; no se puede si ya tienes uno |
| Tiempo extra | +2 min al reloj del piso | 35 R$ | Una vez por piso; afecta a todo el grupo |

## 3. Game Passes (permanentes)

| Pase | Qué da | Precio orientativo |
| --- | --- | --- |
| Arsenal de inicio | Elegir el arma principal inicial entre varias, por ejemplo M4A1 o Benelli, en vez del subfusil | 199 R$ |
| Ranura extra | Una ranura de utilidad más en el inventario | 149 R$ |
| Linterna táctica | Haz más largo y de color a elegir; cosmético con una ligera ventaja | 99 R$ |
| VIP | Etiqueta en el chat, más fondo común al empezar (+100 $), color del nombre | 249 R$ |

## 4. Cosméticos (sin ventaja; los más seguros a largo plazo)

- **Acabados de arma:** colores y camuflajes aplicados a los modelos low poly cambiando colores y materiales. Son baratos de producir con Codex.
- **Linterna y efectos:** colores del haz y estela al correr.
- **Lobby:** gestos y marcos de perfil.

Se venden sueltos (25–75 R$) o en paquetes. Más adelante podrían venderse también por una moneda permanente que se gane jugando, como recoge el GDD §9.

## 5. Ingresos sin venta directa

- **Servidores privados:** se activan en la configuración del juego (por ejemplo, 50 R$ al mes). Encajan bien en un cooperativo de amigos.
- **Premium Payouts:** Roblox paga según el tiempo que juegan los usuarios Premium, así que mejorar la retención también da ingresos.
- **Anuncios recompensados** (Rewarded Video Ads): por ejemplo, ver un anuncio para revivir gratis una vez al día. Hay que confirmar su disponibilidad y sus requisitos para este juego.

## Normas a respetar

- **Nada aleatorio pagado** (cajas o recompensas al azar por Robux): Roblox exige mostrar las probabilidades y en varios países está restringido. Mejor que todo sea directo.
- **Los precios se validan en el servidor**, nunca en el cliente, y cada compra se registra con `ProcessReceipt` idempotente.
- **Texto claro** en cada botón de compra: qué se obtiene y por cuánto tiempo.

## Propuesta para empezar mañana

1. Revivir, con sus límites, y Revivir a un compañero.
2. Fondos de la tripulación.
3. Un pase permanente: Arsenal de inicio.
4. Servidores privados, desde la configuración del juego.

Después, medir qué se vende y añadir cosméticos.
