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

-- ===== Radar: holograma 3D =====
-- Maqueta del piso (paredes y suelos que envía CabinService en un buffer) en un ViewportFrame. Arrastrar gira la vista, la rueda
-- acerca; los botones de planta muestran solo hasta esa planta (las de arriba se ocultan y las de abajo se atenúan). Los puntos y
-- marcas se dibujan en 2D proyectando su posición 3D.
local radarPage = pages["Radar"]
local HOLO_W, HOLO_H = 500, 400
local radar = S.new("Frame", { Size = UDim2.fromOffset(HOLO_W, HOLO_H), BackgroundColor3 = Color3.fromRGB(4, 10, 8), BorderSizePixel = 0, ClipsDescendants = true }, radarPage)
S.new("UIStroke", { Color = S.GREEN, Transparency = 0.6 }, radar)
local viewport = S.new("ViewportFrame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Ambient = Color3.fromRGB(90, 200, 140),
	LightColor = Color3.fromRGB(160, 255, 200),
	LightDirection = Vector3.new(-0.6, -1, -0.4),
}, radar)
local world = S.new("WorldModel", {}, viewport)
local holoCam = Instance.new("Camera")
holoCam.FieldOfView = 40
holoCam.Parent = viewport
viewport.CurrentCamera = holoCam
local overlay = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, radar)
local noPower = S.text({ Text = "SIN BATERÍA\nRepara un generador para recargar la cabina", TextSize = 16, FontFace = S.MONO_BOLD, TextColor3 = S.RED, Size = UDim2.fromScale(1, 1), ZIndex = 6, Visible = false }, radar)
noPower.BackgroundTransparency = 0.25
noPower.BackgroundColor3 = S.INK
local loading = S.text({ Text = "Cargando holograma…", TextSize = 13, TextColor3 = S.DIM, Size = UDim2.fromScale(1, 1), ZIndex = 5, Visible = false }, radar)
S.text({ Text = "Arrastra: girar · Rueda: acercar", TextSize = 11, TextColor3 = S.DIM, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -6), Size = UDim2.fromOffset(300, 14), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, radar)

local side = S.new("Frame", { Position = UDim2.fromOffset(HOLO_W + 16, 0), Size = UDim2.new(1, -HOLO_W - 16, 1, 0), BackgroundTransparency = 1 }, radarPage)
S.text({
	Text = "● movimiento (compañeros o criaturas: el radar no los distingue)\nG generador (verde = reparado)\nT terminal · B bobina\n■ ascensor\n\n"
		.. string.format("Consume %.2f%%/s mientras está abierto.", Config.Cabin.RadarDrain),
	TextSize = 11,
	TextColor3 = S.DIM,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Size = UDim2.new(1, 0, 0, 120),
}, side)
S.text({ Text = "PLANTA", TextSize = 12, FontFace = S.MONO_BOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 16) }, side)
local floorButtons = S.new("Frame", { Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1 }, side)
S.new("UIGridLayout", { CellSize = UDim2.fromOffset(110, 26), CellPadding = UDim2.fromOffset(6, 6) }, floorButtons)

type HoloPart = { part: BasePart, base: number, bottom: number }
local holoParts: { HoloPart } = {}
local holoCenter = Vector3.zero
local floorsY: { number } = {}
local cutLevel = 0 -- 0 = todas las plantas
local yaw, pitch, dist = 0.7, 0.95, 400
local holoReady = false
local holoId = 0 -- maqueta cargada; si el servidor anuncia otra (nuevo piso) se recarga
local holoLoading = false
local alarmMode = false
local hasPower = true

local WALL = Color3.fromRGB(120, 255, 180)
local FLOOR = Color3.fromRGB(50, 170, 110)

-- Planta de una altura: índice de la planta más alta cuyo suelo está por debajo (con margen).
local function floorOf(y: number): number
	local idx = 1
	for i, fy in floorsY do
		if y >= fy - 1.5 then
			idx = i
		end
	end
	return idx
end

local function applyCut()
	for _, hp in holoParts do
		local f = floorOf(hp.bottom + 0.5)
		if cutLevel == 0 or f == cutLevel then
			hp.part.Transparency = hp.base
			hp.part.CanQuery = true
		elseif f < cutLevel then
			hp.part.Transparency = 0.93
			hp.part.CanQuery = false
		else
			hp.part.Transparency = 1
			hp.part.CanQuery = false
		end
	end
end

local floorBtns: { TextButton } = {}
local function renderFloorButtons()
	for _, b in floorBtns do
		b:Destroy()
	end
	table.clear(floorBtns)
	local function add(label: string, level: number)
		local b = S.button(label, nil, { Size = UDim2.fromOffset(110, 26), TextSize = 11 }, floorButtons, function()
			cutLevel = level
			applyCut()
			for i, x in floorBtns do
				S.setActive(x, i - 1 == level)
			end
		end)
		table.insert(floorBtns, b)
		S.setActive(b, level == cutLevel)
	end
	add("TODAS", 0)
	for i = 1, #floorsY do
		add(if i == 1 then "PLANTA BAJA" else string.format("PLANTA %d", i - 1), i)
	end
end

local function loadHolo()
	if holoReady or holoLoading then
		return
	end
	holoLoading = true
	loading.Visible = true
	local r = controlAction:InvokeServer("Holo")
	if not r or not r.ok or typeof(r.data) ~= "buffer" then
		holoLoading = false
		loading.Text = "Holograma no disponible todavía"
		return
	end
	world:ClearAllChildren()
	table.clear(holoParts)
	local buf: buffer = r.data
	local floorTops: { { y: number, area: number } } = {}
	for k = 0, r.count - 1 do
		local o = k * 19
		local kind = buffer.readu8(buf, o)
		local pos = Vector3.new(buffer.readi16(buf, o + 1), buffer.readi16(buf, o + 3), buffer.readi16(buf, o + 5)) / 2
		local size = Vector3.new(buffer.readu16(buf, o + 7), buffer.readu16(buf, o + 9), buffer.readu16(buf, o + 11)) / 4
		local rx = math.rad(buffer.readi16(buf, o + 13) / 10)
		local ry = math.rad(buffer.readi16(buf, o + 15) / 10)
		local rz = math.rad(buffer.readi16(buf, o + 17) / 10)
		local cf = CFrame.new(pos) * CFrame.fromEulerAnglesXYZ(rx, ry, rz)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Size = size
		p.CFrame = cf
		p.Color = if kind == 2 then WALL else FLOOR
		local base = if kind == 2 then 0.45 else 0.72
		p.Transparency = base
		p.Parent = world
		local h = math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
		table.insert(holoParts, { part = p, base = base, bottom = pos.Y - h / 2 })
		if kind == 1 then
			table.insert(floorTops, { y = pos.Y + h / 2, area = size.X * size.Z })
		end
		if k % 500 == 499 then
			task.wait()
		end
	end
	-- Plantas: alturas de suelo agrupadas (saltos de más de 8 studs separan plantas). Solo cuentan las que tienen superficie de suelo
	-- de verdad (al menos un 12 % de la mayor): fuera tejados sueltos, rellanos y tarimas.
	table.sort(floorTops, function(a, b)
		return a.y < b.y
	end)
	table.clear(floorsY)
	local groups: { { y: number, area: number } } = {}
	for _, f in floorTops do
		local g = groups[#groups]
		if g and f.y - g.y <= 8 then
			g.area += f.area
		else
			table.insert(groups, { y = f.y, area = f.area })
		end
	end
	local maxArea = 0
	for _, g in groups do
		maxArea = math.max(maxArea, g.area)
	end
	for _, g in groups do
		if g.area >= maxArea * 0.12 then
			table.insert(floorsY, g.y)
		end
	end
	if #floorsY == 0 then
		floorsY = { r.min.Y }
	end
	holoCenter = (r.min + r.max) / 2
	local extent = r.max - r.min
	dist = math.max(extent.X, extent.Z) * 1.35
	cutLevel = 0
	renderFloorButtons()
	applyCut()
	holoId = tonumber(r.id) or 0
	holoReady = true
	holoLoading = false
	loading.Visible = false
end

local function updateHoloCamera(dt: number, dragging: boolean)
	if not dragging then
		yaw += dt * 0.05 -- giro lento de holograma
	end
	holoCam.CFrame = CFrame.new(holoCenter) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0) * CFrame.new(0, 0, dist)
end

-- Proyección propia (la cámara del ViewportFrame no es la actual): posición 3D -> escala 0..1 del marco.
local function project(p: Vector3): Vector2?
	local rel = holoCam.CFrame:PointToObjectSpace(p)
	if rel.Z >= -0.1 then
		return nil
	end
	local size = viewport.AbsoluteSize
	if size.Y <= 0 then
		return nil
	end
	local t = math.tan(math.rad(holoCam.FieldOfView) / 2)
	local x = (rel.X / -rel.Z) / (t * size.X / size.Y)
	local y = (rel.Y / -rel.Z) / t
	return Vector2.new((x + 1) / 2, (1 - y) / 2)
end

local dotPool: { Frame } = {}
local function dot(i: number): Frame
	local b = dotPool[i]
	if not b then
		b = S.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = S.PAPER, BorderSizePixel = 0, ZIndex = 4 }, overlay)
		S.new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
		dotPool[i] = b
	end
	return b
end
local markPool: { TextLabel } = {}
local function mark(i: number): TextLabel
	local m = markPool[i]
	if not m then
		m = S.text({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), FontFace = S.MONO_BOLD, TextSize = 14, ZIndex = 3, TextStrokeTransparency = 0.3 }, overlay)
		markPool[i] = m
	end
	return m
end

-- Últimos datos del radar (se reproyectan cada cuadro al girar).
local lastBlips: { Vector3 } = {}
local lastMarks: { { text: string, pos: Vector3, color: Color3 } } = {}

local function visibleAt(p: Vector3): (boolean, number)
	if cutLevel == 0 then
		return true, 0
	end
	local f = floorOf(p.Y - 2.5)
	if f > cutLevel then
		return false, 0
	end
	return true, if f < cutLevel then 0.6 else 0
end

local function drawOverlay()
	local n = 0
	for _, p in lastBlips do
		local ok, fade = visibleAt(p)
		local uv = ok and project(p)
		if uv then
			n += 1
			local d = dot(n)
			d.Position = UDim2.fromScale(uv.X, uv.Y)
			d.BackgroundTransparency = fade
			d.Visible = hasPower
		end
	end
	for i = n + 1, #dotPool do
		dotPool[i].Visible = false
	end
	local k = 0
	for _, m in lastMarks do
		local ok, fade = visibleAt(m.pos)
		local uv = ok and project(m.pos)
		if uv then
			k += 1
			local l = mark(k)
			l.Text = m.text
			l.TextColor3 = m.color
			l.TextTransparency = fade
			l.Position = UDim2.fromScale(uv.X, uv.Y)
			l.Visible = true
		end
	end
	for i = k + 1, #markPool do
		markPool[i].Visible = false
	end
end

local function setPower(powered: boolean)
	hasPower = powered
	noPower.Visible = not powered
end

local function updateRadar()
	loadHolo()
	if not hasPower then
		return -- sin batería no se consulta (ni se gasta)
	end
	local r = call("Radar")
	if not r then
		return
	end
	if not r.ok then
		if r.err == "NO_BATTERY" then
			setPower(false)
			table.clear(lastBlips)
		end
		return
	end
	if r.holoId ~= holoId then
		holoReady = false -- otro piso: la maqueta se pide de nuevo en el siguiente refresco
		loading.Text = "Cargando holograma…"
	end
	lastBlips = r.blips
	table.clear(lastMarks)
	for _, mk in r.markers do
		local letter = if mk.kind == "Generator" then "G" elseif mk.kind == "Terminal" then "T" else "B"
		table.insert(lastMarks, { text = letter, pos = mk.position + Vector3.new(0, 3, 0), color = if mk.done then S.GREEN else S.AMBER })
	end
	table.insert(lastMarks, { text = "■", pos = r.elevator, color = S.AMBER })
end

-- Arrastrar gira; clic con la alarma preparada la pone donde apunta (rayo contra la maqueta).
local dragging = false
local lastMouse = Vector2.zero
radar.InputBegan:Connect(function(input)
	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	if not isClick then
		return
	end
	if alarmMode and holoReady then
		local rel = (Vector2.new(input.Position.X, input.Position.Y) - viewport.AbsolutePosition) / viewport.AbsoluteSize
		local t = math.tan(math.rad(holoCam.FieldOfView) / 2)
		local aspect = viewport.AbsoluteSize.X / viewport.AbsoluteSize.Y
		local dir = holoCam.CFrame:VectorToWorldSpace(Vector3.new((rel.X * 2 - 1) * t * aspect, (1 - rel.Y * 2) * t, -1)).Unit
		local hit = world:Raycast(holoCam.CFrame.Position, dir * 10000)
		alarmMode = false
		if hit then
			local r = call("Alarm", hit.Position)
			if r and r.ok then
				say("Alarma activada en el punto marcado", S.AMBER)
			end
		else
			say("Marca un punto del mapa (suelo o pared)", S.RED)
		end
		return
	end
	dragging = true
	lastMouse = Vector2.new(input.Position.X, input.Position.Y)
end)
UserInputService.InputChanged:Connect(function(input)
	if not gui.Enabled then
		return
	end
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local delta = pos - lastMouse
		lastMouse = pos
		yaw -= delta.X * 0.01
		pitch = math.clamp(pitch + delta.Y * 0.008, 0.2, 1.5)
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and current == "Radar" then
		local m = UserInputService:GetMouseLocation()
		local a, s = radar.AbsolutePosition, radar.AbsoluteSize
		if m.X >= a.X and m.X <= a.X + s.X and m.Y >= a.Y and m.Y <= a.Y + s.Y + 60 then
			dist = math.clamp(dist * (if input.Position.Z > 0 then 0.88 else 1.12), 40, 3000)
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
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
			if not hasPower then
				say(ERRORS.NO_BATTERY, S.RED)
			elseif c.online then
				viewCamera(c.id)
			else
				say(ERRORS.CAMERA_OFF, S.RED)
			end
		end)
		S.setEnabled(b, c.online and hasPower)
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

local function renderDoors(doors: { any })
	for _, c in doorList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for _, d in doors do
		local row = S.panel({ Size = UDim2.new(1, -6, 0, 36) }, doorList)
		S.text({ Text = d.label, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -150, 1, 0), TextColor3 = if d.opened then S.GREEN else S.PAPER }, row)
		local doorBtn = S.button(if d.opened then string.format("CERRAR (%d%%)", costs.door) else string.format("ABRIR (%d%%)", costs.door), nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(130, 26), TextSize = 11 }, row, function()
			local r = call("Door", d.id, not d.opened)
			if r and r.ok then
				say(if d.opened then "Persiana cerrada" else "Persiana abierta", S.GREEN)
			end
		end)
		S.setEnabled(doorBtn, hasPower)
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
	setPower(r.powered ~= false)
	if not hasPower and viewing then
		stopViewing()
	end
	batteryLabel.Text = if hasPower then string.format("BATERÍA CABINA %d%%", math.floor(b)) else "SIN BATERÍA"
	batteryLabel.TextColor3 = if b < 15 then S.RED else S.AMBER
	batteryFill.Size = UDim2.fromScale(math.clamp(b / 100, 0, 1), 1)
	batteryFill.BackgroundColor3 = if b < 15 then S.RED else S.AMBER
	-- Solo se redibujan las listas si cambian (los botones no parpadean bajo el cursor).
	local camKey = tostring(hasPower)
	for _, c in r.cameras do
		camKey ..= c.id .. tostring(c.online)
	end
	if camKey ~= lastCams then
		lastCams = camKey
		renderCameras(r.cameras)
	end
	local doorKey = tostring(hasPower)
	for _, d in r.doors do
		doorKey ..= d.id .. tostring(d.opened)
	end
	if doorKey ~= lastDoors then
		lastDoors = doorKey
		renderDoors(r.doors)
	end
	S.setEnabled(hintBtn, r.hack == true and hasPower)
	S.setEnabled(alarmBtn, hasPower)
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
	lastDoors, lastCams = "", ""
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

RunService.RenderStepped:Connect(function(dt)
	if gui.Enabled and root.Visible and current == "Radar" and holoReady then
		updateHoloCamera(dt, dragging)
		drawOverlay()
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
