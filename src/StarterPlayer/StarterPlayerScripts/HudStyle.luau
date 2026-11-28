--!strict
-- Estilo común de los paneles (el mismo que SurvivalHud): tinta translúcida, borde fino de papel, ámbar para lo activo y
-- tipografía monoespaciada. Lo usan ControlStationClient, RescueClient y ShopClient. Sin placas de metal (UiArt retirado).
local HudStyle = {}

HudStyle.INK = Color3.fromRGB(12, 11, 9)
HudStyle.PAPER = Color3.fromRGB(231, 225, 203)
HudStyle.DIM = Color3.fromRGB(150, 144, 124)
HudStyle.AMBER = Color3.fromRGB(226, 184, 86)
HudStyle.RED = Color3.fromRGB(214, 70, 56)
HudStyle.GREEN = Color3.fromRGB(150, 205, 120)
HudStyle.MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)
HudStyle.MONO_BOLD = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

function HudStyle.new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(class)
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = parent
	return inst
end

function HudStyle.panel(props: { [string]: any }, parent: Instance): Frame
	local f = HudStyle.new("Frame", props, parent)
	f.BackgroundColor3 = HudStyle.INK
	if props.BackgroundTransparency == nil then
		f.BackgroundTransparency = 0.12
	end
	f.BorderSizePixel = 0
	HudStyle.new("UICorner", { CornerRadius = UDim.new(0, 3) }, f)
	HudStyle.new("UIStroke", { Color = HudStyle.PAPER, Transparency = 0.82, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	return f
end

function HudStyle.text(props: { [string]: any }, parent: Instance): TextLabel
	local t = HudStyle.new("TextLabel", props, parent)
	t.BackgroundTransparency = 1
	if not props.FontFace then
		t.FontFace = HudStyle.MONO
	end
	if not props.TextColor3 then
		t.TextColor3 = HudStyle.PAPER
	end
	if not props.TextSize then
		t.TextSize = 13
	end
	return t
end

-- Botón de texto con borde; `key` se muestra delante ("[1] RADAR").
function HudStyle.button(label: string, key: string?, props: { [string]: any }, parent: Instance, onClick: () -> ()): TextButton
	local b = HudStyle.new("TextButton", props, parent)
	b.AutoButtonColor = false
	b.BackgroundColor3 = HudStyle.INK
	b.BackgroundTransparency = 0.2
	b.BorderSizePixel = 0
	b.FontFace = HudStyle.MONO_BOLD
	b.TextSize = props.TextSize or 13
	b.TextColor3 = HudStyle.PAPER
	b.Text = if key then string.format("[%s] %s", key, label) else label
	HudStyle.new("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	local stroke = HudStyle.new("UIStroke", { Color = HudStyle.PAPER, Transparency = 0.7, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.MouseEnter:Connect(function()
		stroke.Color = HudStyle.AMBER
		stroke.Transparency = 0.1
	end)
	b.MouseLeave:Connect(function()
		stroke.Color = HudStyle.PAPER
		stroke.Transparency = 0.7
	end)
	b.Activated:Connect(onClick)
	return b
end

-- Marca un botón como activo/inactivo (pestañas, opciones deshabilitadas).
function HudStyle.setActive(b: TextButton, active: boolean)
	b.TextColor3 = if active then HudStyle.AMBER else HudStyle.PAPER
	b.BackgroundColor3 = if active then Color3.fromRGB(40, 33, 18) else HudStyle.INK
end

function HudStyle.setEnabled(b: TextButton, enabled: boolean)
	b.Active = enabled
	b.AutoButtonColor = false
	b.TextTransparency = if enabled then 0 else 0.6
end

-- Escala el panel con la altura de la pantalla (diseñado a 1080 px) sin pasar de 1.
function HudStyle.fit(frame: GuiObject, designHeight: number)
	local scale = HudStyle.new("UIScale", {}, frame)
	local function update()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
		scale.Scale = math.min(1, (vp.Y - 40) / designHeight, vp.Y / 1080 * 1.25)
	end
	update()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
end

return HudStyle
