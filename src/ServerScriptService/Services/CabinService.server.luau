--!strict
-- Cabina del ascensor (GDD §3 «Ascensor», §6 «Estación de Control»; Config.Cabin):
--   * Palanca de descenso (se construye en Equipment): baja con los objetivos obligatorios cumplidos y la puerta sin trabar; en la
--     Parada, continúa el viaje.
--   * RepairStation (Equipment.RepairStation, o la antigua SellStation): instalar la bobina y destrabar las puertas.
--   * Estación de Control (Equipment.ControlStation): abre el panel (ControlStationClient). Remoto ControlAction:
--       "State"            -> batería, cámaras, persianas y costes
--       "RadarMap"         -> silueta del piso (una vez por nivel)
--       "Radar"            -> puntos en movimiento (jugadores y criaturas, sin distinguir) y objetivos; gasta batería
--       "ViewCamera", id   -> mira una cámara (ReplicationFocus en ella); gasta batería mientras dura
--       "StopCamera"
--       "Door", id, open   -> abre/cierra una persiana a distancia
--       "Alarm", Vector2   -> alarma en ese punto (ruido real que distrae)
--       "Hint"             -> enviar código: resuelve un paso del hackeo
--   * Cortocircuito (etapas ShortCircuit): al empezar la alerta la puerta se traba (Runs.SetJammed).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local WorldRefs = require(Shared:WaitForChild("WorldRefs"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))
local ObjectiveApi = require(script.Parent:WaitForChild("ObjectiveApi"))
local Noise = require(script.Parent:WaitForChild("Noise"))

local C = Config.Cabin
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local controlOpen = remotes:WaitForChild("ControlOpen") :: RemoteEvent
local controlAction = remotes:WaitForChild("ControlAction") :: RemoteFunction

local sub = WorldRefs.WaitElevator(30)
if not sub then
	warn("[Cabin] No hay ascensor")
	return
end
local elevator = sub :: Model
local equipment = elevator:FindFirstChild("Equipment") or elevator
local zone = elevator:FindFirstChild("InteriorZone", true) :: BasePart

local function notice(player: Player, text: string)
	player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
end

local function runOf(player: Player): Runs.Run?
	local run = Runs.GetByUser(player.UserId)
	return if run and not run.ended then run else nil
end

local function noticeRun(run: Runs.Run, text: string)
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			notice(p, text)
		end
	end
end

local function missingText(run: Runs.Run): string
	local parts = {}
	if run.powerDone < run.powerNeeded then
		table.insert(parts, string.format("generadores %d/%d", run.powerDone, run.powerNeeded))
	end
	if run.partDone < run.partNeeded then
		table.insert(parts, "instalar la bobina")
	end
	if run.hackDone < run.hackNeeded then
		table.insert(parts, "hackear la terminal")
	end
	return "Falta: " .. table.concat(parts, ", ")
end

-- ===== Palanca de descenso =====
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local lever = equipment:FindFirstChild("DescentLever")
if lever then
	lever:Destroy()
end
local leverModel = Instance.new("Model")
leverModel.Name = "DescentLever"
-- En la pared derecha (+X de InteriorZone), cerca de la puerta (+Z), a la altura de la mano, mirando al interior (-X).
local half = zone.Size / 2
local mount = zone.CFrame * CFrame.new(half.X - 0.55, -half.Y + 4.2, half.Z - 6) * CFrame.Angles(0, math.rad(90), 0)
part(leverModel, "Plate", Vector3.new(1.4, 2.4, 0.2), mount, Color3.fromRGB(40, 42, 40))
part(leverModel, "Stripe", Vector3.new(1.2, 0.25, 0.05), mount * CFrame.new(0, 1.0, -0.12), Color3.fromRGB(214, 172, 52), Enum.Material.SmoothPlastic)
local led = part(leverModel, "Led", Vector3.new(0.25, 0.25, 0.05), mount * CFrame.new(0, -1.0, -0.12), Color3.fromRGB(220, 50, 40), Enum.Material.Neon)
local hinge = mount * CFrame.new(0, 0.1, -0.2)
local UP, DOWN = math.rad(-35), math.rad(-145)
local arm = part(leverModel, "Arm", Vector3.new(0.18, 1.2, 0.18), hinge * CFrame.Angles(UP, 0, 0) * CFrame.new(0, 0.6, 0), Color3.fromRGB(150, 150, 140))
local knob = part(leverModel, "Knob", Vector3.new(0.4, 0.4, 0.4), hinge * CFrame.Angles(UP, 0, 0) * CFrame.new(0, 1.2, 0), Color3.fromRGB(200, 40, 30), Enum.Material.SmoothPlastic)
knob.Shape = Enum.PartType.Ball
local promptAtt = Instance.new("Attachment")
promptAtt.Name = "PromptAttachment"
promptAtt.Parent = led
promptAtt.WorldPosition = (mount * CFrame.new(0, 0, -1.2)).Position
leverModel.Parent = equipment

-- Relativos a la placa (el ascensor se mueve con PivotTo; la palanca se anima respecto a ella).
local plate = leverModel:FindFirstChild("Plate") :: BasePart
local hingeRel = plate.CFrame:ToObjectSpace(hinge)
local function setLever(angle: number)
	local h = plate.CFrame * hingeRel
	arm.CFrame = h * CFrame.Angles(angle, 0, 0) * CFrame.new(0, 0.6, 0)
	knob.CFrame = h * CFrame.Angles(angle, 0, 0) * CFrame.new(0, 1.2, 0)
end

local leverPrompt = Instance.new("ProximityPrompt")
leverPrompt.Name = "DescentPrompt"
leverPrompt.ActionText = "Bajar"
leverPrompt.ObjectText = "Palanca de descenso"
leverPrompt.KeyboardKeyCode = Enum.KeyCode.E
leverPrompt.HoldDuration = C.LeverHold
leverPrompt.MaxActivationDistance = 8
leverPrompt.RequiresLineOfSight = false
leverPrompt.Enabled = false
leverPrompt.Parent = promptAtt

local LEVER_ERRORS: { [string]: string } = {
	NOT_INSIDE = "Debes estar dentro del ascensor",
	NOT_DOCKED = "El ascensor está en movimiento",
	JAMMED = "Cortocircuito: destraben la puerta en la estación de reparación",
}
leverPrompt.Triggered:Connect(function(player: Player)
	local run = runOf(player)
	if not run then
		return
	end
	local r = Runs.RequestDescend(player.UserId)
	if r.ok then
		local alpha = Instance.new("NumberValue")
		alpha.Value = 0
		alpha.Changed:Connect(function(a: number)
			setLever(UP + (DOWN - UP) * a)
		end)
		local t = TweenService:Create(alpha, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Value = 1 })
		t.Completed:Once(function()
			task.delay(1.5, function()
				setLever(UP)
				alpha:Destroy()
			end)
		end)
		t:Play()
	elseif r.err == "OBJECTIVES" then
		notice(player, missingText(run))
	elseif r.err and LEVER_ERRORS[r.err] then
		notice(player, LEVER_ERRORS[r.err])
	end
end)

-- ===== RepairStation =====
local repairStation = equipment:FindFirstChild("RepairStation") or equipment:FindFirstChild("SellStation")
local repairAtt = repairStation and repairStation:FindFirstChild("PromptAttachment", true)
local repairPrompt = Instance.new("ProximityPrompt")
repairPrompt.Name = "RepairPrompt"
repairPrompt.ObjectText = "Estación de reparación"
repairPrompt.KeyboardKeyCode = Enum.KeyCode.E
repairPrompt.MaxActivationDistance = 8
repairPrompt.RequiresLineOfSight = false
repairPrompt.Enabled = false
repairPrompt.Parent = repairAtt or promptAtt

repairPrompt.Triggered:Connect(function(player: Player)
	local run = runOf(player)
	if not run or run.state ~= "Level" or not Runs.IsUserInside(player.UserId) then
		return
	end
	if run.jammed then
		Runs.SetJammed(run.code, false)
		noticeRun(run, player.DisplayName .. " destrabó la puerta del ascensor")
		return
	end
	if run.partDone < run.partNeeded then
		local slot = table.find(Inventory.Get(player), "Bobina")
		if not slot then
			notice(player, "Necesitas la bobina del ascensor")
			return
		end
		Inventory.RemoveAt(player, slot)
		run.partDone += 1
		if not Runs.MandatoryDone(run) then
			noticeRun(run, player.DisplayName .. " instaló la bobina")
		end
		Runs.CheckObjectives(run.code)
	end
end)

-- ===== Estación de Control =====
local station = equipment:FindFirstChild("ControlStation")
local stationAtt = station and station:FindFirstChild("PromptAttachment", true)
local stationPrompt = Instance.new("ProximityPrompt")
stationPrompt.Name = "ControlPrompt"
stationPrompt.ActionText = "Usar"
stationPrompt.ObjectText = "Estación de control"
stationPrompt.KeyboardKeyCode = Enum.KeyCode.E
stationPrompt.HoldDuration = 0.2
stationPrompt.MaxActivationDistance = 8
stationPrompt.RequiresLineOfSight = false
stationPrompt.Enabled = false
stationPrompt.Parent = stationAtt or promptAtt
stationPrompt.Triggered:Connect(function(player: Player)
	local run = runOf(player)
	if run and run.state == "Level" and Runs.IsUserInside(player.UserId) then
		controlOpen:FireClient(player)
	end
end)

-- Estado de los prompts (2 Hz): textos según la etapa y el estado.
local function refreshPrompts()
	local run: Runs.Run? = nil
	for _, p in Players:GetPlayers() do
		local r = runOf(p)
		if r then
			run = r
			break
		end
	end
	local state = run and run.state
	leverPrompt.Enabled = state == "Level" or state == "Stopover"
	if run then
		local ready = state == "Stopover" or (Runs.MandatoryDone(run) and not run.jammed)
		leverPrompt.ActionText = if state == "Stopover" then "Continuar viaje" elseif run.zone >= #Config.Run.Stages then "Evacuar" else "Bajar"
		led.Color = if ready then Color3.fromRGB(90, 220, 110) else Color3.fromRGB(220, 50, 40)
		local repairNeeded = state == "Level" and (run.jammed or run.partDone < run.partNeeded)
		repairPrompt.Enabled = repairNeeded
		if run.jammed then
			repairPrompt.ActionText = "Destrabar puertas"
			repairPrompt.HoldDuration = C.UnjamHold
		else
			repairPrompt.ActionText = "Instalar bobina"
			repairPrompt.HoldDuration = C.RepairHold
		end
	else
		repairPrompt.Enabled = false
	end
	stationPrompt.Enabled = state == "Level"
end

-- ===== Cámaras de seguridad =====
local camFolder = Instance.new("Folder")
camFolder.Name = "CCTV"
camFolder.Parent = ReplicatedStorage
local camParts = Instance.new("Folder")
camParts.Name = "RunCameras"
camParts.Parent = workspace

local function clearCameras()
	camFolder:ClearAllChildren()
	camParts:ClearAllChildren()
end

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { camParts, elevator }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

local function addCamera(label: string, sector: string?, eye: Vector3, target: Vector3)
	local n = #camFolder:GetChildren() + 1
	local cf = CFrame.lookAt(eye, target)
	local body = Instance.new("Part")
	body.Name = "Cam" .. n
	body.Size = Vector3.new(0.6, 0.45, 0.9)
	body.CFrame = cf * CFrame.new(0, 0, 0.6)
	body.Color = Color3.fromRGB(35, 36, 35)
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = camParts
	local v = Instance.new("CFrameValue")
	v.Name = "Cam" .. n
	v.Value = cf
	v:SetAttribute("Label", string.format("CAM %02d · %s", n, label))
	v:SetAttribute("Sector", sector)
	v.Parent = camFolder
end

-- Una cámara por sector (junto a su generador, a media altura) y otra en la salida del ascensor.
local function buildCameras()
	clearCameras()
	local params = rayParams()
	local grid = ReplicatedStorage:FindFirstChild("PowerGrid")
	local maps = workspace:FindFirstChild("Maps")
	local dock = maps and maps:FindFirstChild("ElevatorDock", true)
	local gate = elevator:FindFirstChild("Gate")
	local exitAtt = gate and gate:FindFirstChild("ExitPoint", true)
	if exitAtt and exitAtt:IsA("Attachment") then
		local out = exitAtt.WorldCFrame
		local eye = out.Position + out.LookVector * 10 + Vector3.new(0, 7, 0)
		addCamera("SALIDA", nil, eye, out.Position)
	elseif dock and dock:IsA("BasePart") then
		addCamera("SALIDA", nil, dock.Position + Vector3.new(0, 9, 12), dock.Position)
	end
	local sectorN = 0
	for _, v in if grid then grid:GetChildren() else {} do
		if not v:IsA("Vector3Value") then
			continue
		end
		sectorN += 1
		local label = string.format("SECTOR %d", sectorN)
		local target = v.Value + Vector3.new(0, 2, 0)
		local placed = false
		for k = 0, 7 do
			local a = k * math.pi / 4
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local eye = target + dir * C.CameraDistance + Vector3.new(0, C.CameraHeight - 2, 0)
			-- El ojo debe ver el generador sin paredes por medio y no estar dentro de una pared.
			local hit = workspace:Raycast(target, eye - target, params)
			if not hit then
				addCamera(label, v.Name, eye, target)
				placed = true
				break
			end
		end
		if not placed then
			-- Sin hueco libre: más cerca, justo encima.
			addCamera(label, v.Name, target + Vector3.new(3, 6, 3), target)
		end
	end
end

local function cameraOnline(v: Instance): boolean
	local sector = v:GetAttribute("Sector")
	if type(sector) ~= "string" then
		return true
	end
	local grid = ReplicatedStorage:FindFirstChild("PowerGrid")
	local s = grid and grid:FindFirstChild(sector)
	return s ~= nil and s:GetAttribute("Powered") == true
end

-- ===== Radar =====
type RadarMap = { grid: string, n: number, min: Vector2, size: Vector2 }
local radarMap: RadarMap? = nil

-- Silueta del piso: suelos (1) y paredes (2) rasterizados en una cuadrícula RadarGrid x RadarGrid.
local function buildRadarMap()
	radarMap = nil
	local maps = workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChildWhichIsA("Model")
	if not map then
		for _, c in if maps then maps:GetChildren() else {} do
			map = c
			break
		end
	end
	if not map then
		return
	end
	local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
	local parts: { BasePart } = {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and d.Transparency < 0.95 then
			table.insert(parts, d)
			local p = d.Position
			minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
			minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
		end
	end
	if #parts == 0 then
		return
	end
	local n = C.RadarGrid
	local side = math.max(maxX - minX, maxZ - minZ) + 20
	local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
	local origin = Vector2.new(cx - side / 2, cz - side / 2)
	local cell = side / n
	local cells = table.create(n * n, 0)
	for i, p in parts do
		local size = p.Size
		local cf = p.CFrame
		-- Extensión horizontal aproximada (caja alineada a ejes).
		local ex = math.abs(cf.RightVector.X) * size.X / 2 + math.abs(cf.UpVector.X) * size.Y / 2 + math.abs(cf.LookVector.X) * size.Z / 2
		local ez = math.abs(cf.RightVector.Z) * size.X / 2 + math.abs(cf.UpVector.Z) * size.Y / 2 + math.abs(cf.LookVector.Z) * size.Z / 2
		local height = math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
		local value = if height >= 6 then 2 elseif height <= 2.5 and ex * ez >= 4 then 1 else 0
		if value > 0 then
			local x0 = math.clamp(math.floor((cf.X - ex - origin.X) / cell) + 1, 1, n)
			local x1 = math.clamp(math.floor((cf.X + ex - origin.X) / cell) + 1, 1, n)
			local z0 = math.clamp(math.floor((cf.Z - ez - origin.Y) / cell) + 1, 1, n)
			local z1 = math.clamp(math.floor((cf.Z + ez - origin.Y) / cell) + 1, 1, n)
			for z = z0, z1 do
				for x = x0, x1 do
					local k = (z - 1) * n + x
					if cells[k] < value then
						cells[k] = value
					end
				end
			end
		end
		if i % 2000 == 0 then
			task.wait()
		end
	end
	local chars = table.create(n * n, "0")
	for k, v in cells do
		chars[k] = tostring(v)
	end
	radarMap = { grid = table.concat(chars), n = n, min = origin, size = Vector2.new(side, side) }
end

-- ===== Batería =====
local radarSeen: { [Player]: number } = {} -- última consulta del radar
local viewing: { [Player]: Instance } = {} -- cámara que mira cada jugador

local function spend(run: Runs.Run, amount: number): boolean
	if run.cabinBattery < amount then
		return false
	end
	run.cabinBattery = math.max(0, run.cabinBattery - amount)
	return true
end

local function stopCamera(player: Player)
	viewing[player] = nil
	player.ReplicationFocus = nil
end

-- ===== Remoto =====
local last: { [Player]: number } = {}

local function alarmAt(run: Runs.Run, xz: Vector2)
	local top = Vector3.new(xz.X, 400, xz.Y)
	local hit = workspace:Raycast(top, Vector3.new(0, -800, 0), rayParams())
	local pos = if hit then hit.Position + Vector3.new(0, 2, 0) else Vector3.new(xz.X, 10, xz.Y)
	local spot = Instance.new("Part")
	spot.Name = "Alarma"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.Size = Vector3.new(0.6, 0.6, 0.6)
	spot.Material = Enum.Material.Neon
	spot.Color = Color3.fromRGB(255, 60, 40)
	spot.Position = pos
	spot.Parent = camParts
	local light = Instance.new("PointLight")
	light.Color = spot.Color
	light.Range = 16
	light.Brightness = 3
	light.Parent = spot
	local sound = Instance.new("Sound")
	sound.SoundId = Config.Objectives.Sounds.Wrong.Id
	sound.Volume = 1
	sound.RollOffMaxDistance = 160
	sound.Parent = spot
	task.spawn(function()
		local t = 0
		while t < C.AlarmSeconds and spot.Parent do
			sound:Play()
			light.Enabled = not light.Enabled
			Noise.Emit(pos, C.AlarmNoiseRadius, "Alarm")
			task.wait(0.5)
			t += 0.5
		end
		spot:Destroy()
	end)
	noticeRun(run, "Alarma remota activada")
end

controlAction.OnServerInvoke = function(player: Player, action: unknown, a: unknown, b: unknown)
	local now = os.clock()
	if now - (last[player] or 0) < 0.1 then
		return { ok = false, err = "TOO_FAST" }
	end
	last[player] = now
	local run = runOf(player)
	if not run or run.state ~= "Level" then
		stopCamera(player)
		return { ok = false, err = "NOT_LEVEL" }
	end
	if not Runs.IsUserInside(player.UserId) then
		stopCamera(player)
		return { ok = false, err = "NOT_INSIDE" }
	end
	if action == "State" then
		local cams = {}
		for _, v in camFolder:GetChildren() do
			table.insert(cams, { id = v.Name, label = v:GetAttribute("Label"), online = cameraOnline(v) })
		end
		table.sort(cams, function(x, y)
			return x.id < y.id
		end)
		return {
			ok = true,
			battery = run.cabinBattery,
			cameras = cams,
			doors = ObjectiveApi.ListDoors(),
			hack = run.hackNeeded > run.hackDone,
			costs = { door = C.DoorCost, alarm = C.AlarmCost, hint = C.HintCost },
		}
	elseif action == "RadarMap" then
		return { ok = radarMap ~= nil, map = radarMap }
	elseif action == "Radar" then
		if run.cabinBattery <= 0 then
			return { ok = false, err = "NO_BATTERY" }
		end
		radarSeen[player] = now
		local blips: { Vector2 } = {}
		for _, id in run.members do
			local p = Players:GetPlayerByUserId(id)
			local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local hum = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and hum and hum.Health > 0 and not Runs.IsUserInside(id) then
				table.insert(blips, Vector2.new(root.Position.X, root.Position.Z))
			end
		end
		local creatures = workspace:FindFirstChild("Creatures")
		for _, m in if creatures then creatures:GetChildren() else {} do
			if m:IsA("Model") then
				local pos = m:GetPivot().Position
				table.insert(blips, Vector2.new(pos.X, pos.Z))
			end
		end
		local markers = {}
		for _, mk in ObjectiveApi.Markers() do
			table.insert(markers, { kind = mk.kind, x = mk.position.X, z = mk.position.Z, done = mk.done })
		end
		local ep = elevator:GetPivot().Position
		return { ok = true, blips = blips, markers = markers, elevator = Vector2.new(ep.X, ep.Z), battery = run.cabinBattery }
	elseif action == "ViewCamera" then
		local v = if type(a) == "string" then camFolder:FindFirstChild(a) else nil
		if not v or not v:IsA("CFrameValue") then
			return { ok = false, err = "NO_CAMERA" }
		end
		if not cameraOnline(v) then
			return { ok = false, err = "CAMERA_OFF" }
		end
		if run.cabinBattery <= 0 then
			return { ok = false, err = "NO_BATTERY" }
		end
		viewing[player] = v
		player.ReplicationFocus = camParts:FindFirstChild(v.Name) :: BasePart?
		return { ok = true, cframe = v.Value, label = v:GetAttribute("Label") }
	elseif action == "StopCamera" then
		stopCamera(player)
		return { ok = true }
	elseif action == "Door" then
		if type(a) ~= "string" or type(b) ~= "boolean" then
			return { ok = false, err = "BAD" }
		end
		if run.cabinBattery < C.DoorCost then
			return { ok = false, err = "NO_BATTERY" }
		end
		if not ObjectiveApi.SetDoorOpen(a, b) then
			return { ok = false, err = "DOOR" }
		end
		spend(run, C.DoorCost)
		return { ok = true }
	elseif action == "Alarm" then
		if typeof(a) ~= "Vector2" or a.X ~= a.X or a.Y ~= a.Y then
			return { ok = false, err = "BAD" }
		end
		if not spend(run, C.AlarmCost) then
			return { ok = false, err = "NO_BATTERY" }
		end
		alarmAt(run, a)
		return { ok = true }
	elseif action == "Hint" then
		if run.cabinBattery < C.HintCost then
			return { ok = false, err = "NO_BATTERY" }
		end
		if not ObjectiveApi.TerminalHint() then
			return { ok = false, err = "NO_TERMINAL" }
		end
		spend(run, C.HintCost)
		noticeRun(run, "Código enviado a la terminal")
		return { ok = true }
	end
	return { ok = false, err = "BAD_ACTION" }
end

Players.PlayerRemoving:Connect(function(p)
	last[p] = nil
	radarSeen[p] = nil
	viewing[p] = nil
end)

-- ===== Estados =====
Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if state == "Level" and run then
		task.delay(0.8, function() -- tras ObjectiveService (PowerGrid)
			if run.state == "Level" and not run.ended then
				buildCameras()
				buildRadarMap()
			end
		end)
	elseif state ~= "Level" then
		clearCameras()
		radarMap = nil
		for p in viewing do
			stopCamera(p)
		end
		if run then
			Runs.SetJammed(code, false)
		end
	end
	refreshPrompts()
end)

-- Cortocircuito al empezar la alerta en las etapas ShortCircuit.
Runs.AlertStarted:Connect(function(code: string)
	local run = Runs.Get(code)
	local stage = run and (Config.Run.Stages :: any)[run.zone]
	if run and stage and stage.ShortCircuit then
		Runs.SetJammed(code, true)
		noticeRun(run, "¡Cortocircuito! La puerta del ascensor está trabada: destrábenla")
	end
end)

-- Gasto de batería (4 Hz) y refresco de prompts (2 Hz).
local tick = 0
while true do
	local dt = task.wait(0.25)
	tick += 1
	if tick % 2 == 0 then
		refreshPrompts()
	end
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local run = runOf(p)
		if not run or run.state ~= "Level" then
			if viewing[p] then
				stopCamera(p)
			end
			continue
		end
		local drain = 0
		if radarSeen[p] and now - radarSeen[p] < 1 then
			drain += C.RadarDrain
		end
		local cam = viewing[p]
		if cam then
			if not cameraOnline(cam) or not Runs.IsUserInside(p.UserId) then
				stopCamera(p)
			else
				drain += C.CameraDrain
			end
		end
		if drain > 0 then
			run.cabinBattery = math.max(0, run.cabinBattery - drain * dt)
			if run.cabinBattery <= 0 and viewing[p] then
				stopCamera(p)
			end
		end
	end
end
