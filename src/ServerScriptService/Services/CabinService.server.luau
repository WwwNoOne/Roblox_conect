--!strict
-- Cabina del ascensor (GDD §3 «Ascensor», §6 «Estación de Control»; Config.Cabin):
--   * Palanca de descenso (se construye en Equipment): baja con los objetivos obligatorios cumplidos y la puerta sin trabar; en la
--     Parada, continúa el viaje.
--   * RepairStation (Equipment.RepairStation, o la antigua SellStation): instalar la bobina y destrabar las puertas.
--   * Estación de Control (Equipment.ControlStation): abre el panel (ControlStationClient). Remoto ControlAction:
--       "State"   -> batería, coste, generadores sin reparar y el marcado activo
--       "Reveal"  -> marca al equipo el generador sin reparar más cercano (uno a la vez; gasta batería)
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

-- ===== Revelar generador =====
-- La Estación de Control tiene un solo botón: marca a todo el equipo el generador sin reparar más cercano al ascensor durante
-- RevealSeconds o hasta que se repare. Solo uno a la vez. Gasta RevealCost de batería; reparar un generador la rellena.
-- El marcador viaja como atributo RevealedUntil (hora del servidor) en el Vector3Value del generador de ReplicatedStorage.PowerGrid,
-- porque con StreamingEnabled el cliente no tiene los generadores lejanos. Lo dibuja GeneratorReveal.client.
local function gridValues(): { Vector3Value }
	local grid = ReplicatedStorage:FindFirstChild("PowerGrid")
	local list: { Vector3Value } = {}
	for _, v in if grid then grid:GetChildren() else {} do
		if v:IsA("Vector3Value") and v:GetAttribute("Powered") ~= true then
			table.insert(list, v)
		end
	end
	return list
end

local function activeReveal(): Vector3Value?
	local now = workspace:GetServerTimeNow()
	for _, v in gridValues() do
		local t = v:GetAttribute("RevealedUntil")
		if type(t) == "number" and t > now then
			return v
		end
	end
	return nil
end

local function generatorLabel(v: Instance): string
	local n = tonumber(string.match(v.Name, "%d+"))
	return if n then string.format("G-%02d", n) else v.Name
end

local function hasBattery(run: Runs.Run): boolean
	return run.cabinBattery >= C.MinBattery
end

local function revealNext(run: Runs.Run): (boolean, string?)
	if activeReveal() then
		return false, "ACTIVE"
	end
	local best: Vector3Value? = nil
	local bestD = math.huge
	for _, v in gridValues() do
		local d = (v.Value - zone.Position).Magnitude
		if d < bestD then
			best, bestD = v, d
		end
	end
	if not best then
		return false, "NO_GENERATOR"
	end
	if not hasBattery(run) or run.cabinBattery < C.RevealCost then
		return false, "NO_BATTERY"
	end
	run.cabinBattery = math.max(0, run.cabinBattery - C.RevealCost)
	best:SetAttribute("RevealedUntil", workspace:GetServerTimeNow() + C.RevealSeconds)
	noticeRun(run, string.format("Generador %s marcado en el mapa", generatorLabel(best)))
	return true, nil
end

-- ===== Remoto =====
local last: { [Player]: number } = {}

controlAction.OnServerInvoke = function(player: Player, action: unknown)
	local now = os.clock()
	if now - (last[player] or 0) < 0.2 then
		return { ok = false, err = "TOO_FAST" }
	end
	last[player] = now
	local run = runOf(player)
	if not run or run.state ~= "Level" then
		return { ok = false, err = "NOT_LEVEL" }
	end
	if not Runs.IsUserInside(player.UserId) then
		return { ok = false, err = "NOT_INSIDE" }
	end
	if action == "State" then
		local active = activeReveal()
		return {
			ok = true,
			battery = run.cabinBattery,
			powered = hasBattery(run),
			cost = C.RevealCost,
			pending = #gridValues(),
			active = if active then generatorLabel(active) else nil,
			activeUntil = if active then active:GetAttribute("RevealedUntil") else nil,
		}
	elseif action == "Reveal" then
		local ok, err = revealNext(run)
		return { ok = ok, err = err }
	end
	return { ok = false, err = "BAD_ACTION" }
end

Players.PlayerRemoving:Connect(function(p)
	last[p] = nil
end)

-- ===== Estados =====
Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if state ~= "Level" and run then
		Runs.SetJammed(code, false)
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

-- Refresco de prompts (2 Hz).
while true do
	task.wait(0.5)
	refreshPrompts()
end
