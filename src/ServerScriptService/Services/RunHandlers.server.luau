--!strict
-- Conecta Rooms con Runs, RunEnded y envía UpdateHUD (única fuente del HUD). Se baja con la palanca de la cabina (CabinService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Rooms = require(script.Parent:WaitForChild("Rooms"))
local Runs = require(script.Parent:WaitForChild("Runs"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local updateHud = remotes:WaitForChild("UpdateHUD") :: RemoteEvent
local runEnded = remotes:WaitForChild("RunEnded") :: RemoteEvent

Rooms.Started:Connect(function(code: string)
	local room = Rooms.Get(code)
	if room then
		Runs.Start(code, room.members)
	end
end)

Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	Rooms.SetState(code, state)
end)

-- Registro de muertes en partida: causa (atributo DeathCause si la puso quien mató), estado, si estaba dentro del ascensor y la
-- posición. Ayuda a diagnosticar informes de las pruebas («morí al subir al ascensor»).
local function watchDeaths(player: Player)
	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("DeathCause", nil)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if not humanoid then
			return
		end
		local lastPos = if root then root.Position else Vector3.zero
		local conn = game:GetService("RunService").Heartbeat:Connect(function()
			if root and root.Parent then
				lastPos = root.Position
			end
		end)
		humanoid.Died:Connect(function()
			conn:Disconnect()
			local run = Runs.GetByUser(player.UserId)
			if not run then
				return
			end
			warn(string.format(
				"[Muerte] %s · causa=%s · estado=%s etapa=%d · dentro=%s · retenido=%s · raíz=%s · pos=%s",
				player.Name,
				tostring(player:GetAttribute("DeathCause") or "desconocida"),
				run.state,
				run.zone,
				tostring(Runs.IsPositionInside(lastPos)),
				tostring(player:GetAttribute("Retained")),
				tostring(root ~= nil and root.Parent ~= nil),
				tostring(lastPos)
			))
		end)
	end)
end
Players.PlayerAdded:Connect(watchDeaths)
for _, p in Players:GetPlayers() do
	watchDeaths(p)
end

Runs.Ended:Connect(function(code: string, result: string, reason: string)
	local run = Runs.Get(code)
	if not run then
		return
	end
	for _, userId in run.members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			runEnded:FireClient(p, result, reason)
		end
	end
	-- Pantalla final y vuelta a la sala (T06): los muertos reaparecen y se puede iniciar otra partida.
	task.delay(Config.Run.EndScreenSeconds, function()
		local ended = Runs.Get(code)
		if not ended then
			return
		end
		local ids = table.clone(ended.members)
		-- Lobby en otra experiencia (Config.Run.LobbyPlaceId): se teletransporta a la tripulación. Sin PlaceId (hoy) el lobby es
		-- este mismo lugar y Runs.Close los devuelve a la sala.
		local lobbyPlace = Config.Run.LobbyPlaceId
		if lobbyPlace then
			local list: { Player } = {}
			for _, userId in ids do
				local p = Players:GetPlayerByUserId(userId)
				if p then
					table.insert(list, p)
				end
			end
			if #list > 0 then
				local ok, err = pcall(function()
					game:GetService("TeleportService"):TeleportAsync(lobbyPlace, list)
				end)
				if not ok then
					warn("[Run] no se pudo volver al lobby: " .. tostring(err))
				end
			end
		end
		Runs.Close(code)
		Rooms.SetState(code, "Lobby")
		for _, userId in ids do
			local p = Players:GetPlayerByUserId(userId)
			local humanoid = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if p and (not humanoid or humanoid.Health <= 0) then
				p:LoadCharacter()
			end
		end
	end)
end)

-- Avisos del temporizador del nivel (Config.Run.LevelWarnings): una vez por umbral y nivel, a todos los miembros.
local warned: { [string]: boolean } = {}
local function warnTimer(run: Runs.Run, left: number)
	for _, threshold in Config.Run.LevelWarnings do
		local key = string.format("%s:%d:%d", run.code, run.zone, threshold)
		if left <= threshold and not warned[key] then
			warned[key] = true
			local text = if threshold >= 60
				then string.format("Quedan %d min para el cierre del piso", threshold // 60)
				else string.format("¡Quedan %d s para el cierre del piso!", threshold)
			for _, userId in run.members do
				local p = Players:GetPlayerByUserId(userId)
				if p then
					p:SetAttribute("HudNotice", string.format("%s|%f", text, os.clock()))
				end
			end
		end
	end
end

-- Bucle de simulación + HUD (4 Hz, límite del proyecto 20 Hz).
while true do
	local dt = task.wait(Config.HudUpdateInterval)
	Runs.Step(dt)
	for _, player in Players:GetPlayers() do
		local payload: Types.HudPayload = {}
		local run = Runs.GetByUser(player.UserId)
		if run then
			payload.money = run.money
			payload.runState = run.state
			payload.zone = run.zone
			payload.powerDone = run.powerDone
			payload.powerNeeded = run.powerNeeded
			payload.alert = run.alert
			payload.partNeeded = run.partNeeded
			payload.partDone = run.partDone
			payload.hackNeeded = run.hackNeeded
			payload.hackDone = run.hackDone
			payload.bossNeeded = run.bossNeeded
			payload.bossDone = run.bossDone
			payload.cabinBattery = math.floor(run.cabinBattery + 0.5)
			payload.jammed = run.jammed
			local left = Runs.LevelTimeLeft(run)
			payload.levelLeft = if left then math.ceil(left) else nil
			if left then
				warnTimer(run, left)
			end
		end
		updateHud:FireClient(player, payload)
	end
end
