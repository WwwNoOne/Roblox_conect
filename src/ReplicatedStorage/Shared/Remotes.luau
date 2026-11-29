--!strict
-- Contrato de remotos (GDD §4). Bootstrap los crea a partir de esta lista.
-- Todos los remotos usan al jugador que origina la llamada; el servidor valida todo.
local Remotes = {}

export type Kind = "Event" | "Function"

Remotes.List = table.freeze({
	-- Lobby / sala (T02)
	CreateRoom = "Function", -- () -> { ok: boolean, code: string?, err: string? }
	JoinRoom = "Function", -- (code: string) -> { ok: boolean, code: string?, err: string? }
	StartRun = "Event", -- cliente -> servidor: el anfitrión inicia
	RoomUpdate = "Event", -- servidor -> cliente: RoomState
	-- Partida (T03-T06)
	UpdateHUD = "Event", -- servidor -> cliente: HudPayload
	RequestPurchase = "Function", -- (itemId: string) -> { ok: boolean, err: string?, state: ShopState? } mejora o consumible
	ShopOpen = "Event", -- servidor -> cliente: ShopState (abrir panel de la tienda)
	DescentFx = "Event", -- servidor -> cliente: (phase: "Start" | "End") efecto de cabina sellada (ascensor)
	RunEnded = "Event", -- servidor -> cliente: (result: "Won" | "Lost", reason: string)
	PlayerHit = "Event", -- servidor -> cliente: (damage: number, push: Vector3?) un enemigo te golpeó (impacto, temblor; empujón opcional)
	SetSprint = "Event", -- cliente -> servidor: (held: boolean) mantiene/suelta el sprint; la estamina es del servidor
	SetStance = "Event", -- cliente -> servidor: (crouching: boolean) se agacha/levanta; el servidor lo publica en el atributo Crouching
	-- Objetivos: generadores y cajas fuertes (ObjectiveService / PuzzleClient)
	PuzzleOpen = "Event", -- servidor -> cliente: (kind: "Generator" | "Safe", id: string, data) abre el minijuego
	PuzzleClose = "Event", -- servidor -> cliente: (id: string, reason: string) lo cierra (lejos, muerto, fin del nivel...)
	PuzzleAction = "Function", -- (id: string, action: string, arg: any) -> resultado; el servidor valida todo
	-- Equipo (reutilizado del prototipo)
	ToggleLamp = "Event",
	-- Inventario rápido: (action: "Select" | "Use" | "Drop", arg: number | Vector3?) -> { ok, err? }
	InventoryAction = "Function",
	-- Estación de Control de la cabina (CabinService / ControlStationClient)
	ControlOpen = "Event", -- servidor -> cliente: () abre el panel (se usa el prompt de la estación)
	ControlAction = "Function", -- (action: string, arg: any) -> resultado; ver CabinService
	-- Rescate (RescueService / RescueClient)
	RescueAction = "Function", -- (action: "Open" | "Press" | "Signal", arg: any) -> resultado
	AimLamp = "Event",
	-- Armas (WeaponService / WeaponClient)
	WeaponFire = "Event", -- cliente -> servidor: (origin: Vector3, dir: Vector3, aiming: boolean?) disparo o golpe del arma en la mano
	WeaponReload = "Event", -- cliente -> servidor: () recargar
	WeaponShot = "Event", -- servidor -> clientes: (shooter: Player, weapon: string, from: Vector3, hits: { Vector3 }) sonido y fogonazo para los demás
	WeaponHit = "Event", -- servidor -> tirador: (kind: "Hit" | "Weak" | "Kill") confirmación de impacto (marca y sonido)
} :: { [string]: Kind })

return table.freeze(Remotes)
