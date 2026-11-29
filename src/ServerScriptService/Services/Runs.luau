--!strict
-- Estado de partida en memoria (T03): dinero común, energía del nivel, alerta, paradas y viaje entre niveles.
-- Un solo servidor aloja la partida (sin matchmaking entre servidores). Los miembros vienen de Rooms.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local WorldRefs = require(Shared:WaitForChild("WorldRefs"))

export type Run = {
	code: string,
	members: { number },
	state: Types.RunState,
	money: number,
	zone: number, -- índice de la etapa alcanzada (0 = inicio)
	travelT: number,
	ended: boolean,
	upgrades: { [string]: number }, -- niveles de mejora del equipo
	levelDeadline: number?, -- os.clock() en que se acaba el tiempo del nivel (Config.Run.LevelSeconds); nil fuera de un nivel
	powerNeeded: number, -- generadores que hay que reparar para poder bajar (ObjectiveService; 0 = sin requisito)
	powerDone: number, -- generadores reparados en el nivel actual
	alert: boolean, -- objetivos obligatorios cumplidos: alerta roja hasta que el ascensor baja (GDD §2 «Clímax y escape»)
	partNeeded: number, -- bobina del ascensor a instalar en RepairStation (etapas con Part)
	partDone: number,
	hackNeeded: number, -- terminales a hackear (etapas con Terminal)
	hackDone: number,
	bossNeeded: number, -- jefe del piso (Config.Run.Stages[i].Boss): 1 hasta que muere (BossService)
	bossDone: number,
	cabinBattery: number, -- % de la batería de la cabina (Estación de Control)
	jammed: boolean, -- cortocircuito: puerta del ascensor trabada (etapas con ShortCircuit)
	retained: { number }, -- UserIds que se quedaron fuera al bajar y esperan rescate en el siguiente piso
	closingUntil: number?, -- os.clock() en que termina de cerrarse la puerta tras la palanca (nil = no se está cerrando)
	departAt: number?, -- puerta ya cerrada: se parte en este instante (pausa para que se vea morir a los zombis de dentro)
}

export type Result = { ok: boolean, err: string? }

local Runs = {}

local homePivot: CFrame? = nil -- posición inicial del ascensor (se restaura al empezar otra partida)
local defaultRespawn = Players.RespawnTime
local RESPAWN_LOCK = 1e5 -- durante una partida los muertos no reaparecen (espectador)

local runs: { [string]: Run } = {}
local runOf: { [number]: string } = {}

local stateChanged = Instance.new("BindableEvent")
Runs.StateChanged = stateChanged.Event -- (code: string, state: Types.RunState)
local alertStarted = Instance.new("BindableEvent")
Runs.AlertStarted = alertStarted.Event -- (code: string)
local leftBehind = Instance.new("BindableEvent")
Runs.LeftBehind = leftBehind.Event -- (code: string, userIds: { number }) quedaron fuera al bajar (RescueService)
local ended = Instance.new("BindableEvent")
Runs.Ended = ended.Event -- (code: string, result: "Won" | "Lost", reason: string)
local doorClosing = Instance.new("BindableEvent")
Runs.DoorClosing = doorClosing.Event -- (code: string, seconds: number) la palanca cierra la puerta despacio (ElevatorService)
local doorShut = Instance.new("BindableEvent")
Runs.DoorShut = doorShut.Event -- (code: string) puerta cerrada justo antes de partir: mueren los zombis de dentro (WaveService)

local function elevator(): Model?
	return WorldRefs.Elevator()
end

-- ===== Carga de mapas bajo demanda =====
-- Los mapas (Workspace.Maps.<Nivel>) se guardan en ServerStorage.MapStorage al arrancar el servidor y solo el de la etapa
-- actual está en el Workspace. En Studio (edición) no se toca nada: solo ocurre al jugar.
local ServerStorage = game:GetService("ServerStorage")
local mapStore = ServerStorage:FindFirstChild("MapStorage") or Instance.new("Folder")
mapStore.Name = "MapStorage"
mapStore.Parent = ServerStorage

local function mapNames(): { [string]: boolean }
	local names: { [string]: boolean } = {}
	for _, def in Config.Run.Stages do
		names[def.Map] = true
	end
	return names
end

local function setMapLoaded(name: string, loaded: boolean)
	local maps = workspace:FindFirstChild("Maps")
	if not maps then
		return
	end
	local from = if loaded then mapStore else maps
	local to = if loaded then maps else mapStore
	for _, m in from:GetChildren() do
		if m.Name == name then
			m.Parent = to
		end
	end
end

-- Deja en el Workspace solo el mapa `keep` (nil = ninguno, p. ej. en el lobby).
local function showOnlyMap(keep: string?)
	if keep then
		setMapLoaded(keep, true)
	end
	for name in mapNames() do
		if name ~= keep then
			setMapLoaded(name, false)
		end
	end
end

showOnlyMap(nil)

local function dockOf(stage: number): BasePart?
	local def = Config.Run.Stages[stage]
	local maps = workspace:FindFirstChild("Maps")
	local map = def and maps and maps:FindFirstChild(def.Map)
	local dock = map and map:FindFirstChild("ElevatorDock", true)
	return if dock and dock:IsA("BasePart") then dock else nil
end

local function aliveRoot(userId: number): BasePart?
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function isInsideElevator(root: BasePart): boolean
	local sub = elevator()
	local zone = sub and sub:FindFirstChild("InteriorZone", true)
	if not zone or not zone:IsA("BasePart") then
		return true -- sin modelo de ascensor (pruebas): no se exige
	end
	local rel = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2 + Vector3.new(0.5, 1, 0.5)
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

local function setState(run: Run, state: Types.RunState)
	if run.state ~= state then
		run.state = state
		stateChanged:Fire(run.code, state)
	end
end

local function finish(run: Run, result: "Won" | "Lost", reason: string)
	if run.ended then
		return -- solo una vez, aunque coincidan dos condiciones de final
	end
	run.ended = true
	run.closingUntil = nil
	run.departAt = nil
	setState(run, result)
	ended:Fire(run.code, result, reason)
end

-- Mueve el ascensor y la tripulación que está dentro al dock de la parada (si el escenario existe).
local function moveElevatorTo(run: Run, zone: number)
	local def = Config.Run.Stages[zone]
	if def then
		showOnlyMap(def.Map) -- carga el mapa de la etapa y descarga los demás
	end
	local sub, dock = elevator(), dockOf(zone)
	if not sub or not dock then
		return
	end
	local old = sub:GetPivot()
	local new = dock.CFrame * CFrame.new(0, Config.Run.DockLift, 0)
	local delta = new * old:Inverse()
	local riders: { BasePart } = {}
	for _, userId in run.members do
		local root = aliveRoot(userId)
		if root and isInsideElevator(root) then
			table.insert(riders, root)
		end
	end
	sub:PivotTo(new)
	for _, root in riders do
		root.CFrame = delta * root.CFrame
	end
end

function Runs.Start(code: string, members: { number })
	local run: Run = {
		code = code,
		members = table.clone(members),
		state = "Descending",
		money = Config.Run.StartMoney,
		zone = 0,
		travelT = 0,
		ended = false,
		upgrades = {},
		levelDeadline = nil,
		powerNeeded = 0,
		powerDone = 0,
		alert = false,
		partNeeded = 0,
		partDone = 0,
		hackNeeded = 0,
		hackDone = 0,
		bossNeeded = 0,
		bossDone = 0,
		cabinBattery = Config.Cabin.BatteryStart,
		jammed = false,
		retained = {},
		closingUntil = nil,
		departAt = nil,
	}
	runs[code] = run
	for _, userId in members do
		runOf[userId] = code
	end
	-- Colocar a la tripulación en los SpawnPoint del ascensor.
	local sub = elevator()
	if sub then
		if not homePivot then
			homePivot = sub:GetPivot()
		end
		sub:PivotTo(homePivot :: CFrame)
		for i, userId in run.members do
			local spawn = sub:FindFirstChild("SpawnPoint" .. i, true)
			local root = aliveRoot(userId)
			if spawn and spawn:IsA("BasePart") and root then
				root.CFrame = spawn.CFrame + Vector3.new(0, 0.5, 0)
			end
		end
	end
	Players.RespawnTime = RESPAWN_LOCK
	for _, userId in members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			p:SetAttribute("InRun", true)
			p:SetAttribute("RunAlive", true)
		end
	end
	stateChanged:Fire(code, "Descending")
end

-- ¿Esa posición está dentro de InteriorZone? (diagnóstico: posición de una muerte)
function Runs.IsPositionInside(pos: Vector3): boolean
	local sub = elevator()
	local zone = sub and sub:FindFirstChild("InteriorZone", true)
	if not zone or not zone:IsA("BasePart") then
		return false
	end
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local half = zone.Size / 2 + Vector3.new(0.5, 1, 0.5)
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

-- ¿El jugador vivo está dentro de InteriorZone? (true si no hay modelo de ascensor: pruebas)
function Runs.IsUserInside(userId: number): boolean
	local root = aliveRoot(userId)
	return if root then isInsideElevator(root) else false
end

function Runs.Get(code: string): Run?
	return runs[code]
end

function Runs.GetByUser(userId: number): Run?
	local code = runOf[userId]
	return if code then runs[code] else nil
end

local function aliveMembers(run: Run): { number }
	local list = {}
	for _, id in run.members do
		if aliveRoot(id) then
			table.insert(list, id)
		end
	end
	return list
end

-- ¿Están cumplidos todos los objetivos obligatorios del piso?
function Runs.MandatoryDone(run: Run): boolean
	return run.powerDone >= run.powerNeeded and run.partDone >= run.partNeeded and run.hackDone >= run.hackNeeded
		and run.bossDone >= run.bossNeeded
end

-- Lo llama ObjectiveService/CabinService tras completar un objetivo: con todo cumplido empieza la alerta.
function Runs.CheckObjectives(code: string)
	local run = runs[code]
	if run and not run.ended and run.state == "Level" and not run.alert and Runs.MandatoryDone(run) then
		run.alert = true
		alertStarted:Fire(run.code)
	end
end

-- Parte hacia la siguiente etapa: empieza el viaje sellado.
local depart: (run: Run) -> ()

-- Hueco n-ésimo junto a un punto de entrada/salida: varios jugadores teletransportados al mismo punto se solapan y la física
-- expulsa a alguno bajo el suelo (cae al vacío).
local SPREAD_OFFSETS = {
	Vector3.zero,
	Vector3.new(2.5, 0, 0),
	Vector3.new(-2.5, 0, 0),
	Vector3.new(0, 0, -2.5),
	Vector3.new(2.5, 0, -2.5),
	Vector3.new(-2.5, 0, -2.5),
}
local function spreadCFrame(att: Attachment, n: number): CFrame
	return att.WorldCFrame * CFrame.new(SPREAD_OFFSETS[(n - 1) % #SPREAD_OFFSETS + 1])
end

-- Sube a bordo (junto a la entrada) a quien sigue fuera del ascensor.
local function boardStragglers(run: Run)
	local sub = elevator()
	local entry = sub and sub:FindFirstChild("EntryPoint", true)
	local n = 0
	for _, id in aliveMembers(run) do
		local root = aliveRoot(id)
		if root and not isInsideElevator(root) and entry and entry:IsA("Attachment") then
			n += 1
			root.CFrame = spreadCFrame(entry, n)
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

depart = function(run: Run)
	if run.state == "Stopover" then
		boardStragglers(run) -- en la Parada nadie se queda: quien siga fuera sube a bordo
	elseif run.state == "Level" then
		local outside: { number } = {}
		for _, id in aliveMembers(run) do
			local root = aliveRoot(id)
			if root and not isInsideElevator(root) then
				table.insert(outside, id)
			end
		end
		if #outside > 0 then
			if Config.Run.BoardStragglers then
				boardStragglers(run)
			else
				leftBehind:Fire(run.code, outside)
			end
		end
	end
	run.closingUntil = nil
	run.departAt = nil
	run.levelDeadline = nil
	run.powerNeeded = 0
	run.powerDone = 0
	run.partNeeded = 0
	run.partDone = 0
	run.hackNeeded = 0
	run.hackDone = 0
	run.bossNeeded = 0
	run.bossDone = 0
	run.alert = false
	run.jammed = false
	workspace:SetAttribute("ElevatorJammed", nil)
	run.travelT = 0
	setState(run, "Descending")
end

-- Evacuación (GDD §2): la palanca de la cabina (CabinService) baja con un miembro vivo dentro en cuanto los objetivos obligatorios
-- están cumplidos y la puerta no está trabada. Quien siga fuera queda retenido (RescueService). En el último nivel, evacuar gana.
function Runs.RequestDescend(userId: number): Result
	local run = Runs.GetByUser(userId)
	if not run or run.ended then
		return { ok = false, err = "NO_RUN" }
	end
	if run.state ~= "Level" and run.state ~= "Stopover" then
		return { ok = false, err = "NOT_DOCKED" }
	end
	local root = aliveRoot(userId)
	if not root or not isInsideElevator(root) then
		return { ok = false, err = "NOT_INSIDE" }
	end
	if run.state == "Level" and not Runs.MandatoryDone(run) then
		return { ok = false, err = "OBJECTIVES" } -- faltan objetivos obligatorios
	end
	if run.jammed then
		return { ok = false, err = "JAMMED" }
	end
	if run.closingUntil or run.departAt then
		return { ok = false, err = "CLOSING" }
	end
	-- La puerta se cierra despacio; al terminar (Runs.Step) se parte o, en el último nivel, se evacúa.
	run.closingUntil = os.clock() + Config.Run.DoorCloseSeconds
	doorClosing:Fire(run.code, Config.Run.DoorCloseSeconds)
	return { ok = true }
end

-- ¿La puerta se está cerrando tras la palanca?
function Runs.IsClosing(run: Run): boolean
	return run.closingUntil ~= nil or run.departAt ~= nil
end

-- Solo pruebas (AdminService en Studio): baja ya, sin comprobar objetivos ni quién está dentro.
function Runs.DebugDepart(code: string)
	local run = runs[code]
	if run and not run.ended and (run.state == "Level" or run.state == "Stopover") then
		depart(run)
	end
end

-- Libera la partida terminada: los miembros dejan de ser espectadores y pueden reaparecer.
function Runs.Close(code: string)
	local run = runs[code]
	if not run then
		return
	end
	for _, userId in run.members do
		runOf[userId] = nil
		local p = Players:GetPlayerByUserId(userId)
		if p then
			p:SetAttribute("InRun", false)
			p:SetAttribute("RunAlive", true)
		end
	end
	runs[code] = nil
	if next(runs) == nil then
		Players.RespawnTime = defaultRespawn
	end
	Runs.ReturnHome(run.members)
	showOnlyMap(nil) -- de vuelta en el lobby no hace falta ningún nivel cargado
end

-- Devuelve el ascensor al lobby; quien estaba dentro viaja con él y quien estaba fuera aparece en la salida.
function Runs.ReturnHome(members: { number })
	local sub = elevator()
	if not sub or not homePivot then
		return
	end
	local old = sub:GetPivot()
	local delta = (homePivot :: CFrame) * old:Inverse()
	local inside: { BasePart } = {}
	local outside: { BasePart } = {}
	for _, userId in members do
		local root = aliveRoot(userId)
		if root then
			table.insert(if isInsideElevator(root) then inside else outside, root)
		end
	end
	sub:PivotTo(homePivot :: CFrame)
	for _, root in inside do
		root.CFrame = delta * root.CFrame
	end
	local exitAtt = sub:FindFirstChild("ExitPoint", true)
	for n, root in outside do
		if exitAtt and exitAtt:IsA("Attachment") then
			root.CFrame = spreadCFrame(exitAtt, n)
		end
	end
end

function Runs.RemoveUser(userId: number)
	local code = runOf[userId]
	runOf[userId] = nil
	local run = code and runs[code]
	if not run then
		return
	end
	local idx = table.find(run.members, userId)
	if idx then
		table.remove(run.members, idx)
	end
	if #run.members == 0 then
		runs[code] = nil
		if next(runs) == nil then
			Players.RespawnTime = defaultRespawn
		end
	end
end

function Runs.Step(dt: number)
	for _, run in runs do
		if run.ended then
			continue
		end
		-- Muertes: espectador; todos muertos = derrota.
		local alive = 0
		for _, userId in run.members do
			local p = Players:GetPlayerByUserId(userId)
			local humanoid = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local dead = humanoid ~= nil and humanoid.Health <= 0
			if p then
				p:SetAttribute("RunAlive", not dead)
			end
			if not dead then
				alive += 1
			end
		end
		if alive == 0 and #run.members > 0 then
			finish(run, "Lost", "AllDead")
			continue
		end
		-- Puerta cerrada tras la palanca: zombis de dentro fuera y se parte (o se gana en el último nivel).
		if run.closingUntil and os.clock() >= run.closingUntil then
			run.closingUntil = nil
			run.departAt = os.clock() + Config.Run.DepartPause
			doorShut:Fire(run.code)
		end
		if run.departAt and os.clock() >= run.departAt then
			run.departAt = nil
			if run.zone >= #Config.Run.Stages then
				finish(run, "Won", "Evacuated")
				continue
			end
			depart(run)
		end
		if run.state == "Descending" then
			run.travelT += dt
			local target = Config.Run.Stages[run.zone + 1]
			local alpha = math.clamp(run.travelT / Config.Run.TravelSeconds, 0, 1)
			if alpha >= 1 then
				run.zone += 1
				moveElevatorTo(run, run.zone)
				setState(run, if target.Kind == "Parada" then "Stopover" else "Level")
				run.levelDeadline = if target.Kind == "Parada" then nil else os.clock() + (target.LevelSeconds or Config.Run.LevelSeconds)
				run.cabinBattery = Config.Cabin.BatteryStart
			end
		end
		-- Se acabó el tiempo del nivel: derrota (Config.Run.LevelSeconds).
		if not run.ended and run.state == "Level" and run.levelDeadline and os.clock() >= run.levelDeadline then
			run.levelDeadline = nil
			finish(run, "Lost", "TimeUp")
		end
	end
end

-- T05/T06 usan estos para dinero y final.
-- Segundos que quedan del nivel (nil si no hay temporizador activo).
function Runs.LevelTimeLeft(run: Run): number?
	local d = run.levelDeadline
	return if d and run.state == "Level" then math.max(0, d - os.clock()) else nil
end

function Runs.AddMoney(code: string, amount: number)
	local run = runs[code]
	if run and not run.ended then
		run.money += amount
	end
end

-- Cortocircuito: traba o destraba la puerta del ascensor (ElevatorService lo refleja con el atributo Workspace.ElevatorJammed).
function Runs.SetJammed(code: string, jammed: boolean)
	local run = runs[code]
	if run then
		run.jammed = jammed
		workspace:SetAttribute("ElevatorJammed", if jammed then true else nil)
	end
end

function Runs.Finish(code: string, result: "Won" | "Lost", reason: string)
	local run = runs[code]
	if run then
		finish(run, result, reason)
	end
end

Players.PlayerRemoving:Connect(function(player)
	Runs.RemoveUser(player.UserId)
end)

return Runs
