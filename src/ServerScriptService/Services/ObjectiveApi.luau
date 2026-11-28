--!strict
-- Puente entre ObjectiveService (script) y otros servicios (CabinService: soporte remoto y radar). ObjectiveService rellena las
-- funciones al arrancar; hasta entonces devuelven vacío.
export type DoorInfo = { id: string, label: string, position: Vector3, opened: boolean }
export type Marker = { kind: string, position: Vector3, done: boolean }

local ObjectiveApi = {
	ListDoors = function(): { DoorInfo }
		return {}
	end,
	SetDoorOpen = function(_id: string, _open: boolean): boolean
		return false
	end,
	TerminalHint = function(): boolean
		return false
	end,
	Markers = function(): { Marker }
		return {}
	end,
}

return ObjectiveApi
