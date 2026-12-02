--!strict
-- Panel de la Estación de Control de la cabina (GDD §6; servidor: CabinService). Se abre con E en la estación. Un solo botón
-- (decisión 2026-12-02): marcar al equipo el generador sin reparar más cercano al ascensor. Uno a la vez; gasta batería de la
-- cabina y reparar un generador la rellena. El marcador lo dibuja GeneratorReveal.client. X cierra. Estilo del HUD (HudStyle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local S = require(script.Parent:WaitForChild("HudStyle"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local controlOpen = remotes:WaitForChild("ControlOpen") :: RemoteEvent
local controlAction = remotes:WaitForChild("ControlAction") :: RemoteFunction
local player = Players.LocalPlayer
local C = Config.Cabin

local ERRORS: { [string]: string } = {
	NO_BATTERY = "Batería insuficiente: repara un generador para recargar la cabina",
	ACTIVE = "Ya hay un generador marcado",
	NO_GENERATOR = "No quedan generadores por reparar",
	NOT_INSIDE = "Debes estar dentro del ascensor",
	NOT_LEVEL = "Solo en un piso",
}

local gui = S.new("ScreenGui", { Name = "ControlStation", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 30 }, player:WaitForChild("PlayerGui"))
local root = S.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 236) }, gui)
S.fit(root, 300)

S.text({ Text = "ESTACIÓN DE CONTROL", FontFace = S.MONO_BOLD, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(280, 18) }, root)
local batteryLabel = S.text({ Text = "", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 18), TextColor3 = S.AMBER }, root)
local batteryTrack = S.new("Frame", { Position = UDim2.fromOffset(16, 68), Size = UDim2.new(1, -32, 0, 6), BackgroundColor3 = S.PAPER, BackgroundTransparency = 0.85, BorderSizePixel = 0 }, root)
local batteryFill = S.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = S.AMBER, BorderSizePixel = 0 }, batteryTrack)
local info = S.text({ Text = "", TextSize = 12, TextColor3 = S.DIM, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(16, 84), Size = UDim2.new(1, -32, 0, 52) }, root)
local status = S.text({ Text = "", TextSize = 12, TextColor3 = S.DIM, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -10), Size = UDim2.new(1, -32, 0, 28) }, root)

local open = false
local close: () -> ()
local refresh: () -> ()
local canReveal = false

local function say(text: string, color: Color3?)
	status.Text = text
	status.TextColor3 = color or S.DIM
end

local revealBtn = S.button("MARCAR GENERADOR", nil, { Position = UDim2.fromOffset(16, 142), Size = UDim2.new(1, -32, 0, 44), TextSize = 15 }, root, function()
	if not canReveal then
		return
	end
	local r = controlAction:InvokeServer("Reveal")
	if r and r.ok then
		say("Generador marcado para todo el equipo", S.GREEN)
	elseif r and r.err and ERRORS[r.err] then
		say(ERRORS[r.err], S.RED)
	end
	refresh()
end)
S.button("CERRAR", "X", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(90, 24) }, root, function()
	close()
end)

function refresh()
	local r = controlAction:InvokeServer("State")
	if not open then
		return
	end
	if not r or not r.ok then
		if r and (r.err == "NOT_INSIDE" or r.err == "NOT_LEVEL") then
			close()
		end
		return
	end
	local cost = r.cost or C.RevealCost
	local b = r.battery or 0
	local low = b < cost
	batteryLabel.Text = string.format("BATERÍA CABINA %d%%", math.floor(b))
	batteryLabel.TextColor3 = if low then S.RED else S.AMBER
	batteryFill.Size = UDim2.fromScale(math.clamp(b / 100, 0, 1), 1)
	batteryFill.BackgroundColor3 = if low then S.RED else S.AMBER
	local lines = {
		string.format("Marca el generador sin reparar más cercano durante %d s o hasta repararlo. Cuesta %d%%.", C.RevealSeconds, cost),
	}
	if r.active then
		local left = math.max(0, math.ceil((r.activeUntil or 0) - workspace:GetServerTimeNow()))
		table.insert(lines, string.format("Marcado: %s (%d s)", r.active, left))
	else
		table.insert(lines, string.format("Generadores sin reparar: %d", r.pending or 0))
	end
	info.Text = table.concat(lines, "\n")
	canReveal = not r.active and (r.pending or 0) > 0 and not low
	S.setEnabled(revealBtn, canReveal)
	S.setActive(revealBtn, canReveal)
end

function close()
	open = false
	gui.Enabled = false
end

controlOpen.OnClientEvent:Connect(function()
	if open then
		return
	end
	open = true
	say("")
	gui.Enabled = true
	task.spawn(function()
		while open do
			refresh()
			task.wait(0.5)
		end
	end)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not open then
		return
	end
	if input.KeyCode == Enum.KeyCode.X then
		close()
	end
end)

player.CharacterAdded:Connect(function()
	close()
end)
