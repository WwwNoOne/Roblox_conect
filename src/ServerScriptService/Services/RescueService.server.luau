--!strict
-- Rescate de compañeros (GDD §3, Config.Rescue). Quien sigue vivo fuera cuando el ascensor baja queda retenido:
--   1. Durante el viaje (y la Parada, si la hay) espera en una sala sellada lejos del mapa (atributo Retained = "Hold").
--   2. Al llegar al siguiente piso jugable, todos aparecen juntos en una celda (marcador RescueRoom o, sin él, un hueco amplio junto
--      a un TreasureSpawn lejos del ascensor). Atributo Retained = "Cell". Una señal de auxilio la marca para el resto del equipo.
--   3. Dentro, una pantalla muestra una secuencia de colores. Fuera, el panel de 4 colores (prompt RescuePanel, RescueClient): hay
--      que introducirla. Desde dentro, «Enviar señal» enciende en el panel el siguiente color (para jugar sin voz).
--   4. Si el piso termina (el ascensor baja o se acaba la partida) con la celda cerrada, los encerrados mueren (espectadores).
-- Remoto RescueAction: ("State") -> estado del panel; ("Press", color) -> introduce un color; ("Signal") -> señal desde dentro.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Hiding = require(script.Parent:WaitForChild("Hiding"))

local R = Config.Rescue
local rescueAction = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RescueAction") :: RemoteFunction
local rng = Random.new()

local COLOR_RGB = {
	Color3.fromRGB(220, 60, 50),
	Color3.fromRGB(90, 210, 100),
	Color3.fromRGB(70, 130, 240),
	Color3.fromRGB(240, 210, 60),
}

type Cell = {
	code: string, -- partida
	model: Model,
	panel: BasePart,
	lamp: BasePart,
	sequence: { number },
	progress: number,
	members: { number },
	lockedUntil: number,
	lastSignal: number,
}
local cell: Cell? = nil

local function notice(player: Player, text: string)
	player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
end

local function noticeRun(run: Runs.Run, text: string)
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			notice(p, text)
		end
	end
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and h.Health > 0 and r and r:IsA("BasePart") then
		return r
	end
	return nil
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- ===== Sala de espera (durante el viaje) =====
local hold = Instance.new("Model")
hold.Name = "RescueHold"
do
	local c = CFrame.new(R.HoldPosition)
	local dark = Color3.fromRGB(16, 16, 15)
	block(hold, "Floor", Vector3.new(24, 1, 24), c * CFrame.new(0, -0.5, 0), dark)
	block(hold, "Roof", Vector3.new(24, 1, 24), c * CFrame.new(0, 10.5, 0), dark)
	for _, w in { { 12, 0 }, { -12, 0 }, { 0, 12 }, { 0, -12 } } do
		local size = if w[1] ~= 0 then Vector3.new(1, 11, 24) else Vector3.new(24, 11, 1)
		block(hold, "Wall", size, c * CFrame.new(w[1], 5, w[2]), dark)
	end
end
hold.Parent = workspace

local function spread(center: Vector3, i: number): CFrame
	local a = (i - 1) * (math.pi * 2 / 5)
	return CFrame.new(center + Vector3.new(math.cos(a) * 2.2, 3, math.sin(a) * 2.2))
end

-- ===== Celda =====
local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { hold }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _, name in { "RunLoot", "RunObjectives", "RunCameras" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

-- Busca dónde poner la celda: CFrame en el suelo (mirando hacia el lado más despejado, por donde se entra al panel).
local function findSpot(): CFrame?
	local maps = workspace:FindFirstChild("Maps")
	if not maps then
		return nil
	end
	local params = rayParams()
	local marker = maps:FindFirstChild("RescueRoom", true)
	if marker and marker:IsA("BasePart") then
		return marker.CFrame - Vector3.new(0, marker.Size.Y / 2, 0)
	end
	local dock = maps:FindFirstChild("ElevatorDock", true)
	local from = if dock and dock:IsA("BasePart") then dock.Position else Vector3.zero
	local candidates: { { cf: CFrame, score: number } } = {}
	local dirs = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
	for _, d in maps:GetDescendants() do
		if d:IsA("Attachment") and d.Name == "TreasureSpawn" then
			local p = d.WorldPosition
			if (p - from).Magnitude < R.MinElevatorDistance then
				continue
			end
			local origin = p + Vector3.new(0, 3, 0)
			local floor = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
			if not floor then
				continue
			end
			local minFree, bestDir, bestFree = math.huge, Vector3.zAxis, -1
			for _, dir in dirs do
				local hit = workspace:Raycast(origin, dir * 20, params)
				local free = if hit then hit.Distance else 20
				minFree = math.min(minFree, free)
				if free > bestFree then
					bestFree, bestDir = free, dir
				end
			end
			local up = workspace:Raycast(origin, Vector3.new(0, 8, 0), params)
			if minFree >= R.MinClearance and (not up or up.Distance > R.CellSize.Y - 2) then
				local ground = floor.Position
				table.insert(candidates, { cf = CFrame.lookAt(ground, ground + bestDir), score = minFree + rng:NextNumber(0, 4) })
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.score > b.score
	end)
	return if #candidates > 0 then candidates[1].cf else nil
end

local function buildCell(base: CFrame, sequence: { number }): (Model, BasePart, BasePart, BasePart)
	local m = Instance.new("Model")
	m.Name = "RescueCell"
	local s = R.CellSize
	local steel = Color3.fromRGB(78, 82, 78)
	local half = s / 2
	block(m, "Roof", Vector3.new(s.X, 0.5, s.Z), base * CFrame.new(0, s.Y + 0.25, 0), steel)
	-- Luz de emergencia roja y tenue: dentro se ve la pantalla y poco más.
	local emergency = block(m, "Emergency", Vector3.new(0.6, 0.2, 0.6), base * CFrame.new(0, s.Y - 0.1, 0), Color3.fromRGB(255, 50, 40), Enum.Material.Neon)
	local el = Instance.new("PointLight")
	el.Color = emergency.Color
	el.Range = 9
	el.Brightness = 0.7
	el.Parent = emergency
	block(m, "Floor", Vector3.new(s.X, 0.4, s.Z), base * CFrame.new(0, 0.2, 0), Color3.fromRGB(40, 40, 38))
	block(m, "Back", Vector3.new(s.X, s.Y, 0.5), base * CFrame.new(0, half.Y, half.Z), steel)
	block(m, "Left", Vector3.new(0.5, s.Y, s.Z), base * CFrame.new(-half.X, half.Y, 0), steel)
	block(m, "Right", Vector3.new(0.5, s.Y, s.Z), base * CFrame.new(half.X, half.Y, 0), steel)
	-- Frente (-Z, hacia el lado despejado): puerta con franjas de peligro y el panel por fuera.
	local front = block(m, "Door", Vector3.new(s.X, s.Y, 0.5), base * CFrame.new(0, half.Y, -half.Z), Color3.fromRGB(104, 110, 104))
	block(m, "Hazard", Vector3.new(s.X - 1, 0.5, 0.05), base * CFrame.new(0, 1, -half.Z - 0.28), Color3.fromRGB(214, 172, 52), Enum.Material.SmoothPlastic)
	-- Pantalla interior (pared del fondo) con la secuencia.
	local screen = block(m, "Screen", Vector3.new(4.5, 1.6, 0.1), base * CFrame.new(0, 5, half.Z - 0.3), Color3.fromRGB(10, 12, 10), Enum.Material.SmoothPlastic)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(450, 160)
	sg.LightInfluence = 0
	sg.Parent = screen
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 18)
	list.Parent = sg
	for _, c in sequence do
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(80, 80)
		f.BackgroundColor3 = COLOR_RGB[c]
		f.BorderSizePixel = 0
		f.Parent = sg
	end
	-- La pantalla mira al interior: su cara Front hacia -Z (lookAt hacia la puerta).
	screen.CFrame = CFrame.lookAt(screen.Position, screen.Position - base.LookVector * -1)
	local signalAtt = Instance.new("Attachment")
	signalAtt.Parent = screen
	signalAtt.WorldPosition = (base * CFrame.new(0, 3.5, half.Z - 2.5)).Position
	local signal = Instance.new("ProximityPrompt")
	signal.Name = "RescueSignal"
	signal.ActionText = "Enviar señal"
	signal.ObjectText = "Pantalla de la celda"
	signal.HoldDuration = 0.3
	signal.MaxActivationDistance = 7
	signal.RequiresLineOfSight = false
	signal.Parent = signalAtt
	-- Panel exterior.
	local panelCf = base * CFrame.new(half.X - 2, 4.2, -half.Z - 0.4)
	local panel = block(m, "Panel", Vector3.new(2.6, 2.4, 0.3), panelCf, Color3.fromRGB(32, 34, 33))
	for i = 1, 4 do
		local x = -1.5 + i * 0.6
		block(m, "Button" .. i, Vector3.new(0.45, 0.45, 0.12), panelCf * CFrame.new(-x + 0.0, -0.4, -0.2), COLOR_RGB[i], Enum.Material.SmoothPlastic)
	end
	local lamp = block(m, "Lamp", Vector3.new(0.7, 0.7, 0.12), panelCf * CFrame.new(0, 0.65, -0.2), Color3.fromRGB(40, 40, 40), Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Range = 10
	pl.Brightness = 0
	pl.Parent = lamp
	local panelAtt = Instance.new("Attachment")
	panelAtt.Parent = panel
	panelAtt.WorldPosition = (panelCf * CFrame.new(0, -0.5, -1.6)).Position
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RescuePanel"
	prompt.ActionText = "Liberar"
	prompt.ObjectText = "Panel de la celda"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = panelAtt
	-- Señal de auxilio visible desde lejos.
	local beacon = block(m, "Beacon", Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(0, s.Y + 1, 0), Color3.fromRGB(255, 80, 60), Enum.Material.Neon)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 34)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 2000
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.Parent = beacon
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "◆ AUXILIO"
	t.TextColor3 = Color3.fromRGB(255, 110, 90)
	t.TextStrokeTransparency = 0.4
	t.Font = Enum.Font.RobotoMono
	t.TextScaled = true
	t.Parent = bb
	m.Parent = workspace
	return m, panel, lamp, front
end

local function freeCell(by: Player?)
	local c = cell
	if not c then
		return
	end
	cell = nil
	local run = Runs.Get(c.code)
	for _, id in c.members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			p:SetAttribute("Retained", nil)
		end
	end
	c.model:Destroy()
	if run then
		noticeRun(run, if by then by.DisplayName .. " liberó a los compañeros retenidos" else "Compañeros liberados")
	end
end

-- El piso se cierra con la celda cerrada: mueren los que siguen fuera del ascensor. Quien ya está dentro (salió de la celda de
-- algún modo y volvió a la cabina) se salva: antes moría igualmente al bajar.
local function killCell(reason: string): number
	local c = cell
	if not c then
		return 0
	end
	cell = nil
	local killed = 0
	for _, id in c.members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			p:SetAttribute("Retained", nil)
			if not Runs.IsUserInside(id) then
				local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then
					p:SetAttribute("DeathCause", "RescueCell")
					h.Health = 0
					killed += 1
				end
				notice(p, reason)
			end
		end
	end
	c.model:Destroy()
	return killed
end

-- ===== Retenidos =====
Runs.LeftBehind:Connect(function(code: string, ids: { number })
	local run = Runs.Get(code)
	if not run then
		return
	end
	local inCell = if cell then cell.members else {}
	local n = 0
	for _, id in ids do
		if table.find(inCell, id) then
			continue -- seguían encerrados: mueren al cerrarse el piso (killCell)
		end
		local p = Players:GetPlayerByUserId(id)
		if p and Hiding.IsHidden(p) then
			Hiding.Release(p)
		end
		local root = p and rootOf(p)
		if p and root then
			n += 1
			if not table.find(run.retained, id) then
				table.insert(run.retained, id)
			end
			root.CFrame = spread(R.HoldPosition, n)
			root.AssemblyLinearVelocity = Vector3.zero
			p:SetAttribute("Retained", "Hold")
		end
	end
end)

local function placeRetained(run: Runs.Run)
	local spot = findSpot()
	if not spot then
		warn("[Rescue] Sin sitio para la celda: los retenidos vuelven al ascensor")
		local sub = workspace:FindFirstChild("Inicial") and (workspace.Inicial :: Instance):FindFirstChild("Elevator")
		local entry = sub and sub:FindFirstChild("EntryPoint", true)
		for i, id in run.retained do
			local p = Players:GetPlayerByUserId(id)
			local root = p and rootOf(p)
			if p and root and entry and entry:IsA("Attachment") then
				root.CFrame = entry.WorldCFrame * CFrame.new((i - 1) * 2.5, 0, 0)
				p:SetAttribute("Retained", nil)
			end
		end
		table.clear(run.retained)
		return
	end
	local sequence = {}
	for i = 1, R.CodeLength do
		sequence[i] = rng:NextInteger(1, #R.Colors)
	end
	local model, panel, lamp = buildCell(spot, sequence)
	local members = table.clone(run.retained)
	table.clear(run.retained)
	cell = {
		code = run.code,
		model = model,
		panel = panel,
		lamp = lamp,
		sequence = sequence,
		progress = 0,
		members = members,
		lockedUntil = 0,
		lastSignal = 0,
	}
	local center = spot.Position
	for i, id in members do
		local p = Players:GetPlayerByUserId(id)
		local root = p and rootOf(p)
		if p and root then
			root.CFrame = CFrame.lookAt(spread(center, i).Position, center + spot.LookVector * -10)
			root.AssemblyLinearVelocity = Vector3.zero
			p:SetAttribute("Retained", "Cell")
			notice(p, "Encerrado. Muestra la secuencia de la pantalla a tu equipo (o envía señales)")
		end
	end
	for _, id in run.members do
		if not table.find(members, id) then
			local p = Players:GetPlayerByUserId(id)
			if p then
				notice(p, "Señal de auxilio: hay compañeros encerrados en este piso")
			end
		end
	end
end

local function flash(c: Cell, color: number)
	local light = c.lamp:FindFirstChildOfClass("PointLight")
	c.lamp.Color = COLOR_RGB[color]
	if light then
		light.Color = COLOR_RGB[color]
		light.Brightness = 3
	end
	task.delay(1.2, function()
		if c.lamp.Parent then
			c.lamp.Color = Color3.fromRGB(40, 40, 40)
			if light then
				light.Brightness = 0
			end
		end
	end)
end

rescueAction.OnServerInvoke = function(player: Player, action: unknown, arg: unknown)
	local c = cell
	if not c then
		return { ok = false, err = "NO_CELL" }
	end
	local root = rootOf(player)
	local run = Runs.GetByUser(player.UserId)
	if not root or not run or run.code ~= c.code then
		return { ok = false, err = "NOT_AVAILABLE" }
	end
	local inside = table.find(c.members, player.UserId) ~= nil
	if action == "State" then
		return { ok = true, length = #c.sequence, progress = c.progress, colors = R.Colors, lockedUntil = c.lockedUntil, inside = inside }
	elseif action == "Press" then
		if inside or (root.Position - c.panel.Position).Magnitude > 12 then
			return { ok = false, err = "TOO_FAR" }
		end
		if os.clock() < c.lockedUntil then
			return { ok = false, err = "LOCKED" }
		end
		if type(arg) ~= "number" or arg ~= math.floor(arg) or arg < 1 or arg > #R.Colors then
			return { ok = false, err = "BAD" }
		end
		flash(c, arg)
		if c.sequence[c.progress + 1] == arg then
			c.progress += 1
			if c.progress >= #c.sequence then
				freeCell(player)
				return { ok = true, progress = #c.sequence, solved = true }
			end
			return { ok = true, progress = c.progress }
		end
		c.progress = 0
		c.lockedUntil = os.clock() + 1.5
		Noise.Emit(c.panel.Position, R.WrongNoiseRadius, "RescuePanel")
		return { ok = true, progress = 0, wrong = true, lockedUntil = c.lockedUntil }
	elseif action == "Signal" then
		if not inside then
			return { ok = false, err = "NOT_INSIDE" }
		end
		if os.clock() - c.lastSignal < R.SignalCooldown then
			return { ok = false, err = "TOO_FAST" }
		end
		c.lastSignal = os.clock()
		flash(c, c.sequence[c.progress + 1] or c.sequence[1])
		for _, id in run.members do
			local p = Players:GetPlayerByUserId(id)
			if p and not table.find(c.members, id) then
				notice(p, "Señal desde la celda: mira la luz del panel")
			end
		end
		return { ok = true }
	end
	return { ok = false, err = "BAD_ACTION" }
end

-- El prompt de señal es del servidor: el cliente que lo activa llama a "Signal" (RescueClient); aquí no hace falta nada más.

Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if not run then
		return
	end
	if state == "Level" then
		if #run.retained > 0 then
			task.delay(1, function() -- tras objetivos y botín
				if run.state == "Level" and not run.ended then
					placeRetained(run)
				end
			end)
		end
	elseif state == "Descending" or state == "Won" or state == "Lost" then
		if cell and cell.code == code then
			if killCell("El piso se cerró contigo dentro") > 0 then
				noticeRun(run, "Los compañeros encerrados no salieron a tiempo")
			end
		end
		if state ~= "Descending" then
			for _, id in run.retained do
				local p = Players:GetPlayerByUserId(id)
				if p then
					p:SetAttribute("Retained", nil)
				end
			end
			table.clear(run.retained)
		end
	end
end)

Runs.Ended:Connect(function(code: string)
	if cell and cell.code == code then
		killCell("La partida terminó")
	end
end)
