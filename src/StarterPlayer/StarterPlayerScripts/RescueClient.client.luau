--!strict
-- Rescate (servidor: RescueService). Tres cosas en este cliente:
--   * Retenido en espera (atributo Retained = "Hold"): pantalla negra con aviso mientras el ascensor viaja.
--   * Encerrado en la celda (Retained = "Cell"): aviso arriba; el prompt «Enviar señal» de la pantalla interior llama a "Signal".
--   * Panel exterior (prompt RescuePanel): 4 colores; teclas 1-4 o clic. Hay que introducir la secuencia que se ve dentro.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local S = require(script.Parent:WaitForChild("HudStyle"))
local rescueAction = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RescueAction") :: RemoteFunction
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local COLORS = {
	Color3.fromRGB(220, 60, 50),
	Color3.fromRGB(90, 210, 100),
	Color3.fromRGB(70, 130, 240),
	Color3.fromRGB(240, 210, 60),
}
local NAMES = { "ROJO", "VERDE", "AZUL", "AMARILLO" }

-- ===== Retenido =====
local holdGui = S.new("ScreenGui", { Name = "RescueHold", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 90 }, playerGui)
S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, holdGui)
S.text({
	Text = "RETENIDO\n\nEl ascensor bajó sin ti.\nDespertarás encerrado en el siguiente piso: tu equipo puede rescatarte.",
	TextSize = 20,
	TextWrapped = true,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(700, 200),
	TextColor3 = S.PAPER,
}, holdGui)

local cellGui = S.new("ScreenGui", { Name = "RescueCellHud", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 6 }, playerGui)
local cellBanner = S.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(620, 40) }, cellGui)
S.text({ Text = "ENCERRADO · enseña la secuencia de la pantalla a tu equipo · E en la pantalla: enviar señal", TextSize = 13, Size = UDim2.fromScale(1, 1), TextColor3 = S.AMBER }, cellBanner)

local function refreshRetained()
	local r = player:GetAttribute("Retained")
	holdGui.Enabled = r == "Hold"
	cellGui.Enabled = r == "Cell"
end
player:GetAttributeChangedSignal("Retained"):Connect(refreshRetained)
refreshRetained()

-- ===== Panel exterior =====
local gui = S.new("ScreenGui", { Name = "RescuePanel", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 30 }, playerGui)
local root = S.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, 250) }, gui)
S.fit(root, 300)
S.text({ Text = "PANEL DE LA CELDA", FontFace = S.MONO_BOLD, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(300, 18) }, root)
local info = S.text({ Text = "Introduce la secuencia que ven los encerrados.", TextSize = 12, TextColor3 = S.DIM, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -32, 0, 16) }, root)
local dotsRow = S.new("Frame", { Position = UDim2.fromOffset(16, 64), Size = UDim2.new(1, -32, 0, 16), BackgroundTransparency = 1 }, root)
S.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, dotsRow)
local dots: { Frame } = {}
local buttonsRow = S.new("Frame", { Position = UDim2.fromOffset(16, 96), Size = UDim2.new(1, -32, 0, 90), BackgroundTransparency = 1 }, root)
S.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }, buttonsRow)
local panelOpen = false
local panelPart: BasePart? = nil

local function setDots(length: number, progress: number)
	while #dots < length do
		local d = S.new("Frame", { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = S.PAPER, BorderSizePixel = 0 }, dotsRow)
		S.new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		table.insert(dots, d)
	end
	for i, d in dots do
		d.Visible = i <= length
		d.BackgroundColor3 = if i <= progress then S.GREEN else S.PAPER
		d.BackgroundTransparency = if i <= progress then 0 else 0.8
	end
end

local busy = false
local function press(i: number)
	if busy then
		return
	end
	busy = true
	local r = rescueAction:InvokeServer("Press", i)
	busy = false
	if not r or not r.ok then
		if r and r.err == "LOCKED" then
			info.Text = "Panel bloqueado un momento…"
			info.TextColor3 = S.RED
		elseif r and r.err == "NO_CELL" then
			gui.Enabled = false
			panelOpen = false
		end
		return
	end
	if r.solved then
		info.Text = "¡Celda abierta!"
		info.TextColor3 = S.GREEN
		setDots(#dots, #dots)
		task.delay(1, function()
			gui.Enabled = false
			panelOpen = false
		end)
	elseif r.wrong then
		info.Text = "Secuencia incorrecta: vuelve a empezar"
		info.TextColor3 = S.RED
		setDots(#dots, 0)
	else
		info.Text = string.format("%s ✓", NAMES[i])
		info.TextColor3 = S.GREEN
		setDots(#dots, r.progress or 0)
	end
end

for i = 1, 4 do
	local b = S.button(NAMES[i], tostring(i), { Size = UDim2.fromOffset(92, 90), TextSize = 12 }, buttonsRow, function()
		press(i)
	end)
	b.BackgroundColor3 = COLORS[i]
	b.BackgroundTransparency = 0.35
end
S.button("CERRAR", "X", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.fromOffset(100, 26) }, root, function()
	gui.Enabled = false
	panelOpen = false
end)

local function openPanel(prompt: ProximityPrompt)
	local r = rescueAction:InvokeServer("State")
	if not r or not r.ok or r.inside then
		return
	end
	panelPart = prompt.Parent and prompt.Parent.Parent :: BasePart?
	info.Text = "Introduce la secuencia que ven los encerrados."
	info.TextColor3 = S.DIM
	setDots(r.length, r.progress)
	gui.Enabled = true
	panelOpen = true
	-- Se cierra si te alejas.
	task.spawn(function()
		while panelOpen do
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local p = panelPart
			if not hrp or not hrp:IsA("BasePart") or not p or not p.Parent or (hrp.Position - p.Position).Magnitude > 12 then
				gui.Enabled = false
				panelOpen = false
			end
			task.wait(0.3)
		end
	end)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
	if who ~= player then
		return
	end
	if prompt.Name == "RescuePanel" then
		openPanel(prompt)
	elseif prompt.Name == "RescueSignal" then
		local r = rescueAction:InvokeServer("Signal")
		local text = if r and r.ok then "Señal enviada: el panel de fuera muestra el siguiente color" elseif r and r.err == "TOO_FAST" then "Espera un momento antes de otra señal" else nil
		if text then
			player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
		end
	end
end)

local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not panelOpen then
		return
	end
	if input.KeyCode == Enum.KeyCode.X then
		gui.Enabled = false
		panelOpen = false
	elseif KEYS[input.KeyCode] then
		task.spawn(press, KEYS[input.KeyCode])
	end
end)
