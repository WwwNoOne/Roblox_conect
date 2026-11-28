--!strict
-- Panel de tienda del ascensor (provisional; la UI final es de Codex). Consumibles (van a tu inventario) y mejoras del equipo.
-- Teclado: 1, 2, 3... activan los botones por orden y X cierra (en PC, además, el panel libera el cursor: FirstPersonClient).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopOpen = remotes:WaitForChild("ShopOpen") :: RemoteEvent
local requestPurchase = remotes:WaitForChild("RequestPurchase") :: RemoteFunction
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Shop"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local S = require(script.Parent:WaitForChild("HudStyle"))
local frame = S.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 0), AutomaticSize = Enum.AutomaticSize.Y }, gui)
S.fit(frame, 560)
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = frame
local pad = Instance.new("UIPadding")
pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 12), UDim.new(0, 12), UDim.new(0, 12), UDim.new(0, 12)
pad.Parent = frame
local order = 0

local function label(text: string, color: Color3?): TextLabel
	order += 1
	return S.text({ Text = text, TextSize = 14, FontFace = S.MONO_BOLD, TextColor3 = color or S.PAPER, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = order }, frame)
end

-- Acciones de los botones numerados, en orden (las usa el teclado: 1, 2, 3...).
local actions: { () -> () } = {}

local function button(text: string, onClick: () -> (), key: string?): TextButton
	local k = key
	if not k then
		table.insert(actions, onClick)
		k = tostring(#actions)
	end
	order += 1
	return S.button(text, k, { Size = UDim2.new(1, 0, 0, 30), TextSize = 12, LayoutOrder = order, TextXAlignment = Enum.TextXAlignment.Left }, frame, onClick)
end

local function render(state: Types.ShopState)
	table.clear(actions)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	order = 0
	label("TIENDA DE LA PARADA")
	label(string.format("FONDO COMÚN $%d", state.money), S.AMBER)
	for _, item in state.items do
		local text
		if item.kind == "Consumable" then
			text = string.format("%s  ($%d)", item.name, item.price or 0)
		elseif item.price then
			text = string.format("Mejora: %s  Nv %d/%d  ($%d)", item.name, item.level, item.maxLevel, item.price)
		else
			text = string.format("Mejora: %s  Nv %d/%d  (MAX)", item.name, item.level, item.maxLevel)
		end
		button(text, function()
			local r = requestPurchase:InvokeServer(item.id)
			if r and r.state then
				render(r.state)
			end
		end)
	end
	button("Cerrar", function()
		gui.Enabled = false
	end, "X")
end

shopOpen.OnClientEvent:Connect(function(state: Types.ShopState)
	render(state)
	gui.Enabled = true
end)

local DIGITS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
}
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not gui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.X then
		gui.Enabled = false
		return
	end
	local n = DIGITS[input.KeyCode]
	local action = if n then actions[n] else nil
	if action then
		action()
	end
end)
