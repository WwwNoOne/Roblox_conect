--!strict
-- Barra de vida del jefe (BossService): arriba en el centro mientras el jefe de Workspace.Enemies está despierto (atributo Awake).
-- Ámbar con el núcleo expuesto (CoreOpen: punto débil) y vacía al caer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local S = require(script.Parent:WaitForChild("HudStyle"))
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BossHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = S.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 112),
	Size = UDim2.fromOffset(520, 40),
	BackgroundTransparency = 1,
}, gui)
local title = S.text({
	Text = "",
	TextSize = 14,
	FontFace = S.MONO_BOLD,
	TextColor3 = S.PAPER,
	Size = UDim2.new(1, 0, 0, 18),
}, frame)
local track = S.new("Frame", {
	Position = UDim2.fromOffset(0, 22),
	Size = UDim2.new(1, 0, 0, 10),
	BackgroundColor3 = S.INK,
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
}, frame)
S.new("UIStroke", { Color = S.DIM, Thickness = 1 }, track)
local fill = S.new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = S.RED,
	BorderSizePixel = 0,
}, track)

local enemies = workspace:WaitForChild("Enemies")

local function findBoss(): Model?
	for _, m in enemies:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Boss") == true then
			return m
		end
	end
	return nil
end

local shown = 1
RunService.RenderStepped:Connect(function(dt)
	local m = findBoss()
	local humanoid = m and m:FindFirstChildOfClass("Humanoid")
	if not m or not humanoid or m:GetAttribute("Awake") ~= true then
		gui.Enabled = false
		return
	end
	gui.Enabled = true
	local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
	shown += (ratio - shown) * (1 - math.exp(-8 * dt))
	fill.Size = UDim2.fromScale(shown, 1)
	local core = m:GetAttribute("CoreOpen") == true
	fill.BackgroundColor3 = if core then S.AMBER else S.RED
	local name = tostring(m:GetAttribute("BossName") or "JEFE")
	title.Text = if humanoid.Health <= 0 then name .. " · DERROTADO" elseif core then name .. " · ¡NÚCLEO EXPUESTO!" else name
	title.TextColor3 = if core then S.AMBER else S.PAPER
end)
