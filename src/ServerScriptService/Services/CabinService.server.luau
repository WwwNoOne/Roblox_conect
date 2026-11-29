--!strict
-- Cabina del ascensor (GDD §3 «Ascensor», §6 «Estación de Control»; Config.Cabin):
--   * Palanca de descenso (se construye en Equipment): baja con los objetivos obligatorios cumplidos y la puerta sin trabar; en la
--     Parada, continúa el viaje.
--   * RepairStation (Equipment.RepairStation, o la antigua SellStation): instalar la bobina y destrabar las puertas.
--   * Estación de Control (Equipment.ControlStation): abre el panel (ControlStationClient). Remoto ControlAction:
--       "State"            -> batería, cámaras, persianas y costes
--       "Holo"             -> maqueta 3D del piso para el holograma (una vez por nivel; buffer, ver buildHolo)
--       "Radar"            -> puntos en movimiento (jugadores y criaturas, sin distinguir) y objetivos; gasta batería
--       "ViewCamera", id   -> mira una cámara (ReplicationFocus en ella); gasta batería mientras dura
--       "StopCamera"
--       "Door", id, open   -> abre/cierra una persiana a distancia
--       "Alarm", Vector3   -> alarma en ese punto del holograma (ruido real que distrae)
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
	CLOSING = "La puerta ya se está cerrando",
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
	leverPrompt.Enabled = (state == "Level" or state == "Stopover") and not (run and Runs.IsClosing(run))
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

-- ===== Radar (holograma 3D) =====
-- Maqueta del piso para el ViewportFrame del cliente (que con StreamingEnabled no tiene el mapa entero): paredes y suelos del mapa
-- cargado, empaquetados en un buffer. Por caja, 19 bytes: tipo (u8: 1 suelo, 2 pared), posición (3 x i16, medio stud),
-- tamaño (3 x u16, cuarto de stud) y giro XYZ (3 x i16, décimas de grado).
type Holo = { data: buffer, count: number, min: Vector3, max: Vector3, id: number }
local holo: Holo? = nil
local holoSerial = 0 -- sube con cada maqueta: el cliente la recarga al cambiar de piso
local BOX_BYTES = 19

local function buildHolo()
	holo = nil
	local maps = workspace:FindFirstChild("Maps")
	local map: Instance? = nil
	for _, c in if maps then maps:GetChildren() else {} do
		map = c
		break
	end
	if not map then
		return
	end
	type Box = { kind: number, cf: CFrame, size: Vector3 }
	local boxes: { Box } = {}
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for i, p in map:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p.Transparency < 0.95 then
			local cf, sz = p.CFrame, p.Size
			local h = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
			local ex = math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z
			local ez = math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z
			local kind = if h >= C.HoloWallHeight and math.max(ex, ez) >= C.HoloWallLength then 2
				elseif h <= 2.5 and ex * ez >= C.HoloFloorArea then 1
				else 0
			if kind > 0 and #boxes < C.HoloMaxParts then
				table.insert(boxes, { kind = kind, cf = cf, size = sz })
				minV = minV:Min(cf.Position - Vector3.new(ex, h, ez) / 2)
				maxV = maxV:Max(cf.Position + Vector3.new(ex, h, ez) / 2)
			end
		end
		if i % 3000 == 0 then
			task.wait()
		end
	end
	if #boxes == 0 then
		return
	end
	local buf = buffer.create(#boxes * BOX_BYTES)
	local function i16(v: number): number
		return math.clamp(math.floor(v + 0.5), -32768, 32767)
	end
	for k, b in boxes do
		local o = (k - 1) * BOX_BYTES
		local pos = b.cf.Position
		local rx, ry, rz = b.cf:ToEulerAnglesXYZ()
		buffer.writeu8(buf, o, b.kind)
		buffer.writei16(buf, o + 1, i16(pos.X * 2))
		buffer.writei16(buf, o + 3, i16(pos.Y * 2))
		buffer.writei16(buf, o + 5, i16(pos.Z * 2))
		buffer.writeu16(buf, o + 7, math.clamp(math.floor(b.size.X * 4 + 0.5), 1, 65535))
		buffer.writeu16(buf, o + 9, math.clamp(math.floor(b.size.Y * 4 + 0.5), 1, 65535))
		buffer.writeu16(buf, o + 11, math.clamp(math.floor(b.size.Z * 4 + 0.5), 1, 65535))
		buffer.writei16(buf, o + 13, i16(math.deg(rx) * 10))
		buffer.writei16(buf, o + 15, i16(math.deg(ry) * 10))
		buffer.writei16(buf, o + 17, i16(math.deg(rz) * 10))
	end
	holoSerial += 1
	holo = { data = buf, count = #boxes, min = minV, max = maxV, id = holoSerial }
	print(string.format("[Cabin] Holograma: %d piezas (%d KB)", #boxes, math.ceil(buffer.len(buf) / 1024)))
end

-- ===== Batería =====
local radarSeen: { [Player]: number } = {} -- última consulta del radar
local viewing: { [Player]: Instance } = {} -- cámara que mira cada jugador

local function hasBattery(run: Runs.Run): boolean
	return run.cabinBattery >= C.MinBattery
end

local function spend(run: Runs.Run, amount: number): boolean
	if not hasBattery(run) or run.cabinBattery < amount then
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

local function alarmAt(run: Runs.Run, at: Vector3)
	local pos = at + Vector3.new(0, 2, 0)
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
			powered = hasBattery(run),
			cameras = cams,
			doors = ObjectiveApi.ListDoors(),
			hack = run.hackNeeded > run.hackDone,
			costs = { door = C.DoorCost, alarm = C.AlarmCost, hint = C.HintCost },
		}
	elseif action == "Holo" then
		local h = holo
		if not h then
			return { ok = false, err = "NOT_READY" }
		end
		return { ok = true, data = h.data, count = h.count, min = h.min, max = h.max, id = h.id }
	elseif action == "Radar" then
		if not hasBattery(run) then
			return { ok = false, err = "NO_BATTERY", battery = run.cabinBattery }
		end
		radarSeen[player] = now
		local blips: { Vector3 } = {}
		for _, id in run.members do
			local p = Players:GetPlayerByUserId(id)
			local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local hum = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and hum and hum.Health > 0 and not Runs.IsUserInside(id) then
				table.insert(blips, root.Position)
			end
		end
		local creatures = workspace:FindFirstChild("Creatures")
		for _, m in if creatures then creatures:GetChildren() else {} do
			if m:IsA("Model") then
				table.insert(blips, m:GetPivot().Position)
			end
		end
		local markers = {}
		for _, mk in ObjectiveApi.Markers() do
			table.insert(markers, { kind = mk.kind, position = mk.position, done = mk.done })
		end
		local h = holo
		return { ok = true, blips = blips, markers = markers, elevator = zone.Position, battery = run.cabinBattery, holoId = if h then h.id else 0 }
	elseif action == "ViewCamera" then
		local v = if type(a) == "string" then camFolder:FindFirstChild(a) else nil
		if not v or not v:IsA("CFrameValue") then
			return { ok = false, err = "NO_CAMERA" }
		end
		if not cameraOnline(v) then
			return { ok = false, err = "CAMERA_OFF" }
		end
		if not hasBattery(run) then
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
		if not hasBattery(run) or run.cabinBattery < C.DoorCost then
			return { ok = false, err = "NO_BATTERY" }
		end
		if not ObjectiveApi.SetDoorOpen(a, b) then
			return { ok = false, err = "DOOR" }
		end
		spend(run, C.DoorCost)
		return { ok = true }
	elseif action == "Alarm" then
		local h = holo
		if typeof(a) ~= "Vector3" or a.X ~= a.X or a.Y ~= a.Y or a.Z ~= a.Z or not h then
			return { ok = false, err = "BAD" }
		end
		local margin = Vector3.one * 20
		if a ~= a:Max(h.min - margin) or a ~= a:Min(h.max + margin) then
			return { ok = false, err = "BAD" }
		end
		if not spend(run, C.AlarmCost) then
			return { ok = false, err = "NO_BATTERY" }
		end
		alarmAt(run, a)
		return { ok = true }
	elseif action == "Hint" then
		if not hasBattery(run) or run.cabinBattery < C.HintCost then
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
				buildHolo()
			end
		end)
	elseif state ~= "Level" then
		clearCameras()
		holo = nil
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
			if not hasBattery(run) and viewing[p] then
				stopCamera(p)
			end
		end
	end
end
