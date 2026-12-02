--!strict
-- Generador marcado desde la Estación de Control (CabinService «Reveal», decisión 2026-12-02). El servidor pone el atributo
-- Revealed en el Vector3Value del generador en ReplicatedStorage.PowerGrid; mientras siga sin reparar (Powered), aquí se dibuja
-- para todo el equipo:
--   * un rombo con «GENERADOR G-03  42 m» sobre él, o pegado al borde de la pantalla apuntando hacia él si no se ve;
--   * su silueta a través de las paredes (Highlight) cuando el modelo ha llegado al cliente (StreamingEnabled).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local COLOR = Config.Cabin.RevealColor
local MARGIN = 40
local BOTTOM = 150 -- margen inferior al pegarlo al borde: no se mete bajo las ranuras ni la munición del HUD
local DARK = Color3.fromRGB(40, 25, 5)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera :: Camera

local gui = Instance.new("ScreenGui")
gui.Name = "GeneratorReveal"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local marker = Instance.new("Frame")
marker.AnchorPoint = Vector2.new(0.5, 0.5)
marker.Size = UDim2.fromOffset(220, 44)
marker.BackgroundTransparency = 1
marker.Visible = false
marker.Parent = gui

local diamond = Instance.new("Frame")
diamond.AnchorPoint = Vector2.new(0.5, 0)
diamond.Position = UDim2.new(0.5, 0, 0, 2)
diamond.Size = UDim2.fromOffset(16, 16)
diamond.Rotation = 45
diamond.BackgroundColor3 = COLOR
diamond.BorderSizePixel = 0
diamond.Parent = marker
local stroke = Instance.new("UIStroke")
stroke.Color = DARK
stroke.Thickness = 2
stroke.Parent = diamond

local text = Instance.new("TextLabel")
text.AnchorPoint = Vector2.new(0.5, 0)
text.Position = UDim2.new(0.5, 0, 0, 22)
text.Size = UDim2.fromOffset(220, 20)
text.BackgroundTransparency = 1
text.Font = Enum.Font.GothamBold
text.TextSize = 14
text.TextColor3 = COLOR
text.TextStrokeColor3 = DARK
text.TextStrokeTransparency = 0.2
text.Parent = marker

local highlight = Instance.new("Highlight")
highlight.Name = "GeneratorRevealHighlight"
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.FillColor = COLOR
highlight.FillTransparency = 0.75
highlight.OutlineColor = COLOR
highlight.OutlineTransparency = 0
highlight.Enabled = false
highlight.Parent = gui

local function revealed(): Vector3Value?
	local grid = ReplicatedStorage:FindFirstChild("PowerGrid")
	for _, v in if grid then grid:GetChildren() else {} do
		if v:IsA("Vector3Value") and v:GetAttribute("Revealed") == true and v:GetAttribute("Powered") ~= true then
			return v
		end
	end
	return nil
end

local function hide()
	marker.Visible = false
	highlight.Enabled = false
	highlight.Adornee = nil
end

RunService.RenderStepped:Connect(function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local v = revealed()
	if not (v and root and player:GetAttribute("InRun") == true) then
		hide()
		return
	end
	local objectives = workspace:FindFirstChild("RunObjectives")
	local model = objectives and objectives:FindFirstChild(v.Name)
	highlight.Adornee = model
	highlight.Enabled = model ~= nil

	local target = v.Value
	local n = tonumber(string.match(v.Name, "%d+"))
	local label = string.format("GENERADOR %s  %d m", if n then string.format("G-%02d", n) else "", (target - root.Position).Magnitude)
	local view = camera.ViewportSize
	local screen, onScreen = camera:WorldToViewportPoint(target + Vector3.new(0, 6, 0))
	local pos = Vector2.new(screen.X, screen.Y)
	if screen.Z < 0 then
		pos = Vector2.new(view.X - pos.X, view.Y - pos.Y)
		onScreen = false
	end
	if not (onScreen and pos.X > MARGIN and pos.X < view.X - MARGIN and pos.Y > MARGIN and pos.Y < view.Y - BOTTOM) then
		-- Fuera de pantalla: lo pega al borde del rectángulo seguro en la dirección del generador.
		local minP, maxP = Vector2.new(MARGIN, MARGIN), Vector2.new(view.X - MARGIN, view.Y - BOTTOM)
		local center = (minP + maxP) / 2
		local half = (maxP - minP) / 2
		local dir = pos - center
		if dir.Magnitude < 1 then
			dir = Vector2.new(0, 1)
		end
		local scale = math.min(half.X / math.max(math.abs(dir.X), 1e-3), half.Y / math.max(math.abs(dir.Y), 1e-3))
		pos = center + dir * scale
		local arrow = if math.abs(dir.X) > math.abs(dir.Y) then (if dir.X < 0 then "< " else " >") elseif dir.Y < 0 then "^ " else "v "
		label = if arrow == " >" then label .. arrow else arrow .. label
	end
	marker.Position = UDim2.fromOffset(pos.X, pos.Y)
	text.Text = label
	marker.Visible = true
end)
