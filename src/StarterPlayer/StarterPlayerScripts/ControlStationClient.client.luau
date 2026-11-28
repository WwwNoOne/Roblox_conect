--!strict
-- Panel de la Estación de Control de la cabina (GDD §6; servidor: CabinService). Se abre con E en la estación. Pestañas:
--   [1] RADAR: silueta del piso, puntos en movimiento (jugadores y criaturas, sin distinguir), objetivos y el ascensor.
--   [2] CÁMARAS: cámaras de seguridad; solo las de los sectores con energía. Ver una pone la vista en ella (Q/X para volver).
--   [3] SOPORTE: abrir/cerrar persianas a distancia, alarma en un punto del radar y enviar código a la terminal.
-- Todo gasta batería de la cabina (la muestra la cabecera). X cierra. Sin placas de metal: estilo del HUD (HudStyle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local S = require(script.Parent:WaitForChild("HudStyle"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local controlOpen = remotes:WaitForChild("ControlOpen") :: RemoteEvent
local controlAction = remotes:WaitForChild("ControlAction") :: RemoteFunction
local player = Players.LocalPlayer

local ERRORS: { [string]: string } = {
	NO_BATTERY = "Batería de la cabina insuficiente",
	CAMERA_OFF = "Cámara sin energía: repara el generador de su sector",
	NOT_INSIDE = "Debes estar dentro del ascensor",
	NOT_LEVEL = "Solo en un piso",
	NO_TERMINAL = "No hay terminal que hackear",
	DOOR = "Esa persiana no responde",
}

local gui = S.new("ScreenGui", { Name = "ControlStation", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 30 }, player:WaitForChild("PlayerGui"))
local root = S.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(780, 520) }, gui)
S.fit(root, 560)

local title = S.text({ Text = "ESTACIÓN DE CONTROL", FontFace = S.MONO_BOLD, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(300, 18) }, root)
local batteryLabel = S.text({ Text = "", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -110, 0, 12), Size = UDim2.fromOffset(260, 18), TextColor3 = S.AMBER }, root)
local batteryTrack = S.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -110, 0, 34), Size = UDim2.fromOffset(260, 4), BackgroundColor3 = S.PAPER, BackgroundTransparency = 0.85, BorderSizePixel = 0 }, root)
local batteryFill = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = S.AMBER, BorderSizePixel = 0 }, batteryTrack)
local status = S.text({ Text = "", TextSize = 12, TextColor3 = S.DIM, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -10), Size = UDim2.new(1, -32, 0, 16) }, root)

local function say(text: string, color: Color3?)
	status.Text = text
	status.TextColor3 = color or S.DIM
end

local function call(action: string, a: any?, b: any?): any
	local r = controlAction:InvokeServer(action, a, b)
	if r and not r.ok and r.err and ERRORS[r.err] then
		say(ERRORS[r.err], S.RED)
	end
	return r
end

-- ===== Pestañas =====
local body = S.new("Frame", { Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 1, -104), BackgroundTransparency = 1 }, root)
local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}
local current = "Radar"
local close: () -> ()

local function showTab(name: string)
	current = name
	for k, p in pages do
		p.Visible = k == name
	end
	for k, t in tabs do
		S.setActive(t, k == name)
	end
end

local TAB_LABELS = { Radar = "RADAR", ["Cámaras"] = "CÁMARAS", Soporte = "SOPORTE" }
for i, name in { "Radar", "Cámaras", "Soporte" } do
	pages[name] = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, body)
	tabs[name] = S.button(TAB_LABELS[name], tostring(i), { Position = UDim2.fromOffset(16 + (i - 1) * 140, 42), Size = UDim2.fromOffset(130, 24) }, root, function()
		showTab(name)
	end)
end
S.button("CERRAR", "X", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(90, 24) }, root, function()
	close()
end)

-- ===== Radar =====
local radarPage = pages["Radar"]
local RADAR_PX = 380
local radar = S.new("Frame", { Size = UDim2.fromOffset(RADAR_PX, RADAR_PX), BackgroundColor3 = Color3.fromRGB(6, 10, 8), BorderSizePixel = 0, ClipsDescendants = true }, radarPage)
S.new("UIStroke", { Color = S.GREEN, Transparency = 0.6 }, radar)
local mapLayer = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, radar)
local blipLayer = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, radar)
local sweep = S.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.5, 0, 0, 2), BackgroundColor3 = S.GREEN, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 4 }, radar)
local radarInfo = S.text({ Text = "", TextSize = 12, TextColor3 = S.DIM, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(RADAR_PX + 20, 0), Size = UDim2.new(1, -RADAR_PX - 20, 1, 0) }, radarPage)
radarInfo.Text = "Puntos blancos: movimiento (compañeros o criaturas, el radar no los distingue).\n\n"
	.. "G generador (verde = reparado)\nT terminal\nB bobina\n■ ascensor\n\n"
	.. string.format("Consume %.2f%%/s mientras está abierto.", Config.Cabin.RadarDrain)

type RadarMap = { grid: string, n: number, min: Vector2, size: Vector2 }
local map: RadarMap? = nil
local alarmMode = false

local function toRadar(x: number, z: number): UDim2?
	local m = map
	if not m then
		return nil
	end
	local u = (x - m.min.X) / m.size.X
	local v = (z - m.min.Y) / m.size.Y
	return UDim2.fromScale(u, v)
end

local function drawMap(m: RadarMap)
	mapLayer:ClearAllChildren()
	local cell = 1 / m.n
	for z = 1, m.n do
		local row = (z - 1) * m.n
		local x = 1
		while x <= m.n do
			local c = string.sub(m.grid, row + x, row + x)
			if c ~= "0" then
				-- Junta celdas iguales seguidas en una sola franja (menos instancias).
				local run = 1
				while x + run <= m.n and string.sub(m.grid, row + x + run, row + x + run) == c do
					run += 1
				end
				S.new("Frame", {
					Position = UDim2.fromScale((x - 1) * cell, (z - 1) * cell),
					Size = UDim2.fromScale(cell * run, cell),
					BackgroundColor3 = S.GREEN,
					BackgroundTransparency = if c == "2" then 0.55 else 0.88,
					BorderSizePixel = 0,
				}, mapLayer)
				x += run
			else
				x += 1
			end
		end
	end
end

local blipPool: { Frame } = {}
local function blip(i: number): Frame
	local b = blipPool[i]
	if not b then
		b = S.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = S.PAPER, BorderSizePixel = 0, ZIndex = 3 }, blipLayer)
		S.new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
		blipPool[i] = b
	end
	return b
end
local markerPool: { TextLabel } = {}
local function marker(i: number): TextLabel
	local m = markerPool[i]
	if not m then
		m = S.text({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), FontFace = S.MONO_BOLD, TextSize = 12, ZIndex = 2 }, blipLayer)
		markerPool[i] = m
	end
	return m
end

local function updateRadar()
	if not map then
		local r = call("RadarMap")
		if r and r.ok and r.map then
			map = r.map
			drawMap(r.map)
		end
	end
	local r = call("Radar")
	if not r or not r.ok then
		return
	end
	local n = 0
	for _, p in r.blips do
		local pos = toRadar(p.X, p.Y)
		if pos then
			n += 1
			local b = blip(n)
			b.Position = pos
			b.Visible = true
		end
	end
	for i = n + 1, #blipPool do
		blipPool[i].Visible = false
	end
	local k = 0
	local function put(text: string, x: number, z: number, color: Color3)
		local pos = toRadar(x, z)
		if pos then
			k += 1
			local m = marker(k)
			m.Text = text
			m.TextColor3 = color
			m.Position = pos
			m.Visible = true
		end
	end
	for _, mk in r.markers do
		local letter = if mk.kind == "Generator" then "G" elseif mk.kind == "Terminal" then "T" else "B"
		put(letter, mk.x, mk.z, if mk.done then S.GREEN else S.AMBER)
	end
	put("■", r.elevator.X, r.elevator.Y, S.AMBER)
	for i = k + 1, #markerPool do
		markerPool[i].Visible = false
	end
end

-- Clic en el radar con la alarma preparada: alarma en ese punto.
radar.InputBegan:Connect(function(input)
	if not alarmMode or not map then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local rel = (Vector2.new(input.Position.X, input.Position.Y) - radar.AbsolutePosition) / radar.AbsoluteSize
	local m = map :: RadarMap
	local world = Vector2.new(m.min.X + rel.X * m.size.X, m.min.Y + rel.Y * m.size.Y)
	alarmMode = false
	local r = call("Alarm", world)
	if r and r.ok then
		say("Alarma activada en el punto marcado", S.AMBER)
	end
end)

-- ===== Cámaras =====
local camPage = pages["Cámaras"]
local camList = S.new("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4 }, camPage)
S.new("UIGridLayout", { CellSize = UDim2.fromOffset(230, 40), CellPadding = UDim2.fromOffset(8, 8) }, camList)

local viewing: string? = nil
local camOverlay = S.new("ScreenGui", { Name = "CCTVView", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 31 }, player.PlayerGui)
local camLabel = S.text({ Text = "", FontFace = S.MONO_BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(24, 20), Size = UDim2.fromOffset(500, 24), TextColor3 = S.PAPER }, camOverlay)
S.text({ Text = "● REC   [Q] VOLVER AL PANEL", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 20), Size = UDim2.fromOffset(400, 24), TextColor3 = S.RED }, camOverlay)
local grain = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 40, 25), BackgroundTransparency = 0.82, BorderSizePixel = 0 }, camOverlay)
local scan = S.new("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = S.PAPER, BackgroundTransparency = 0.85, BorderSizePixel = 0 }, camOverlay)
local camCFrame: CFrame? = nil
local savedType: Enum.CameraType? = nil
-- Visión nocturna: iluminador infrarrojo local delante de la cámara y gradación verde (las cámaras ven en la oscuridad).
local Lighting = game:GetService("Lighting")
local nightGrade = S.new("ColorCorrectionEffect", { Name = "CCTVGrade", Enabled = false, Brightness = 0.12, Contrast = 0.3, Saturation = -0.9, TintColor = Color3.fromRGB(170, 255, 180) }, Lighting)
local irPart = S.new("Part", { Name = "CCTVIlluminator", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one })
local ir = S.new("SpotLight", { Range = 60, Angle = 80, Brightness = 2.5, Shadows = true, Color = Color3.fromRGB(200, 255, 210), Face = Enum.NormalId.Front }, irPart)
local _ = ir

local function stopViewing(silent: boolean?)
	if not viewing then
		return
	end
	viewing = nil
	RunService:UnbindFromRenderStep("CCTVView")
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = savedType or Enum.CameraType.Custom
	end
	camOverlay.Enabled = false
	nightGrade.Enabled = false
	irPart.Parent = nil
	root.Visible = true
	if not silent then
		task.spawn(call, "StopCamera")
	end
end

local function viewCamera(id: string)
	local r = call("ViewCamera", id)
	if not r or not r.ok then
		return
	end
	viewing = id
	camCFrame = r.cframe
	camLabel.Text = r.label or id
	root.Visible = false
	camOverlay.Enabled = true
	nightGrade.Enabled = true
	irPart.CFrame = r.cframe
	irPart.Parent = workspace
	local cam = workspace.CurrentCamera
	savedType = if cam then cam.CameraType else nil
	RunService:BindToRenderStep("CCTVView", Enum.RenderPriority.Last.Value + 50, function()
		local c = workspace.CurrentCamera
		if c and camCFrame then
			c.CameraType = Enum.CameraType.Scriptable
			c.CFrame = camCFrame
			c.FieldOfView = 80
		end
		scan.Position = UDim2.fromScale(0, (os.clock() * 0.35) % 1)
		grain.BackgroundTransparency = 0.8 + math.random() * 0.06
	end)
end

local function renderCameras(cams: { any })
	for _, c in camList:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	for _, c in cams do
		local b = S.button(if c.online then c.label else c.label .. " · SIN SEÑAL", nil, { Size = UDim2.fromOffset(230, 40), TextSize = 12 }, camList, function()
			if c.online then
				viewCamera(c.id)
			else
				say(ERRORS.CAMERA_OFF, S.RED)
			end
		end)
		S.setEnabled(b, c.online)
	end
end

-- ===== Soporte =====
local supPage = pages["Soporte"]
local doorList = S.new("ScrollingFrame", { Size = UDim2.new(0.6, -8, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4 }, supPage)
S.new("UIListLayout", { Padding = UDim.new(0, 6) }, doorList)
local actions = S.new("Frame", { Position = UDim2.new(0.6, 8, 0, 0), Size = UDim2.new(0.4, -8, 1, 0), BackgroundTransparency = 1 }, supPage)
S.new("UIListLayout", { Padding = UDim.new(0, 8) }, actions)
local costs = { door = Config.Cabin.DoorCost, alarm = Config.Cabin.AlarmCost, hint = Config.Cabin.HintCost }

local alarmBtn = S.button(string.format("ALARMA EN EL RADAR  (%d%%)", costs.alarm), nil, { Size = UDim2.new(1, 0, 0, 36), TextSize = 12 }, actions, function()
	alarmMode = true
	showTab("Radar")
	say("Haz clic en el radar donde quieras la alarma (distrae con ruido real)", S.AMBER)
end)
local hintBtn = S.button(string.format("ENVIAR CÓDIGO A LA TERMINAL  (%d%%)", costs.hint), nil, { Size = UDim2.new(1, 0, 0, 36), TextSize = 12 }, actions, function()
	local r = call("Hint")
	if r and r.ok then
		say("Código enviado: un paso del hackeo resuelto", S.GREEN)
	end
end)
S.text({ Text = "Abrir una persiana a distancia evita resolver su panel; cerrarla corta el paso (también a las criaturas).", TextSize = 11, TextWrapped = true, TextColor3 = S.DIM, Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Left }, actions)
local _ = alarmBtn

local function renderDoors(doors: { any })
	for _, c in doorList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for _, d in doors do
		local row = S.panel({ Size = UDim2.new(1, -6, 0, 36) }, doorList)
		S.text({ Text = d.label, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -150, 1, 0), TextColor3 = if d.opened then S.GREEN else S.PAPER }, row)
		S.button(if d.opened then string.format("CERRAR (%d%%)", costs.door) else string.format("ABRIR (%d%%)", costs.door), nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(130, 26), TextSize = 11 }, row, function()
			local r = call("Door", d.id, not d.opened)
			if r and r.ok then
				say(if d.opened then "Persiana cerrada" else "Persiana abierta", S.GREEN)
			end
		end)
	end
	if #doors == 0 then
		S.text({ Text = "No hay persianas en este piso.", TextSize = 12, TextColor3 = S.DIM, Size = UDim2.new(1, 0, 0, 30) }, doorList).Parent = doorList
	end
end

-- ===== Estado =====
local lastDoors = ""
local lastCams = ""
local function refreshState()
	local r = call("State")
	if not r or not r.ok then
		if r and (r.err == "NOT_INSIDE" or r.err == "NOT_LEVEL") then
			close()
		end
		return
	end
	local b = r.battery or 0
	batteryLabel.Text = string.format("BATERÍA CABINA %d%%", math.floor(b + 0.5))
	batteryLabel.TextColor3 = if b < 15 then S.RED else S.AMBER
	batteryFill.Size = UDim2.fromScale(math.clamp(b / 100, 0, 1), 1)
	batteryFill.BackgroundColor3 = if b < 15 then S.RED else S.AMBER
	-- Solo se redibujan las listas si cambian (los botones no parpadean bajo el cursor).
	local camKey = ""
	for _, c in r.cameras do
		camKey ..= c.id .. tostring(c.online)
	end
	if camKey ~= lastCams then
		lastCams = camKey
		renderCameras(r.cameras)
	end
	local doorKey = ""
	for _, d in r.doors do
		doorKey ..= d.id .. tostring(d.opened)
	end
	if doorKey ~= lastDoors then
		lastDoors = doorKey
		renderDoors(r.doors)
	end
	S.setEnabled(hintBtn, r.hack == true)
end

local open = false
function close()
	stopViewing()
	open = false
	alarmMode = false
	gui.Enabled = false
end

controlOpen.OnClientEvent:Connect(function()
	if open then
		return
	end
	open = true
	map = nil
	lastDoors, lastCams = "", ""
	mapLayer:ClearAllChildren()
	say("")
	gui.Enabled = true
	root.Visible = true
	showTab(current)
	task.spawn(function()
		local t = 0
		while open do
			if t % 4 == 0 then
				refreshState()
			end
			if open and current == "Radar" and root.Visible then
				updateRadar()
			end
			t += 1
			task.wait(1 / Config.Cabin.RadarHz)
		end
	end)
end)

RunService.RenderStepped:Connect(function()
	if gui.Enabled and current == "Radar" then
		local a = (os.clock() * 1.4) % (math.pi * 2)
		sweep.Rotation = math.deg(a)
	end
end)

local KEYS = { [Enum.KeyCode.One] = "Radar", [Enum.KeyCode.Two] = "Cámaras", [Enum.KeyCode.Three] = "Soporte" }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not open then
		return
	end
	if viewing then
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.Backspace then
			stopViewing()
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.X then
		close()
	elseif KEYS[input.KeyCode] then
		showTab(KEYS[input.KeyCode])
	end
end)

player.CharacterAdded:Connect(function()
	close()
end)

showTab("Radar")
