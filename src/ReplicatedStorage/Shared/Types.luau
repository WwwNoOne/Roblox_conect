--!strict
-- Tipos compartidos Cliente/Servidor.

-- Forma de UpdateHUD. Dinero y progreso son datos de partida (compartidos).
-- Los campos de partida son nil fuera de una partida (lobby).
export type HudPayload = {
	money: number?,
	runState: RunState?,
	zone: number?, -- etapa actual/última alcanzada (0 = inicio)
	levelLeft: number?, -- segundos que quedan del nivel (temporizador de 10 min); nil fuera de un nivel
	powerDone: number?, -- generadores reparados en el nivel actual
	powerNeeded: number?, -- generadores necesarios para poder bajar (0/nil = sin requisito)
	alert: boolean?, -- objetivos cumplidos: alerta roja hasta que el ascensor baja
	partNeeded: number?, -- bobina del ascensor (0/1)
	partDone: number?,
	hackNeeded: number?, -- terminal a hackear (0/1)
	hackDone: number?,
	bossNeeded: number?, -- jefe del piso a derrotar (0/1)
	bossDone: number?,
	cabinBattery: number?, -- % batería de la cabina
	jammed: boolean?, -- cortocircuito: puerta trabada
}

-- Minijuego de un generador: la aguja va de 0 a 1 y vuelve en `period` segundos por tramo, desde la hora de servidor `t0`.
export type GeneratorChallenge = { t0: number, period: number, center: number, width: number }
-- Variantes: Calibration (aguja), Wires (cables) y Lever (palanca con sobrecargas). Ventanas rojas en hora de servidor.
export type WiresState = { colors: { number }, terminals: { number }, connected: { boolean } }
export type LeverState = { progress: number, windows: { { number } }, seconds: number, warn: number }
export type GeneratorOpen = {
	label: string,
	variant: string,
	steps: number,
	done: number,
	challenge: GeneratorChallenge?,
	wires: WiresState?,
	lever: LeverState?,
}
export type SafeOpen = { label: string, numbers: number, steps: number, step: number, lockedUntil: number }
-- Puerta con panel de interruptores: lights[i] encendida; presses usadas de budget antes del cortocircuito.
export type DoorOpen = { label: string, lights: { boolean }, presses: number, budget: number, lockedUntil: number }

-- Level = explorando (puerta abierta); Stopover = en la Parada (puerta cerrada); Descending = viaje sellado.
-- kind "Upgrade": mejora del equipo (level/maxLevel); "Consumable": va al inventario de quien compra.
export type ShopItem = { id: string, kind: string, name: string, level: number, maxLevel: number, price: number? }
export type ShopState = { money: number, items: { ShopItem } }

export type RunState = "Lobby" | "Descending" | "Level" | "Stopover" | "Won" | "Lost"

export type RoomState = {
	code: string,
	host: number, -- UserId
	members: { number },
	state: RunState,
}

return {}
