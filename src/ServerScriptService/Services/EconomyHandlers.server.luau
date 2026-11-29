--!strict
-- Conecta Economy con el mundo: panel de tienda del ascensor (Parada) y remoto de compra.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Economy = require(script.Parent:WaitForChild("Economy"))
local WorldRefs = require(Shared:WaitForChild("WorldRefs"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopOpen = remotes:WaitForChild("ShopOpen") :: RemoteEvent
local requestPurchase = remotes:WaitForChild("RequestPurchase") :: RemoteFunction

local MESSAGES: { [string]: string } = {
	NOT_ENOUGH_MONEY = "Fondos insuficientes",
	NOT_AT_PARADA = "Solo en la Parada",
	NOT_INSIDE = "Debes estar dentro del ascensor",
	MAX_LEVEL = "Nivel máximo",
	INVENTORY_FULL = "Inventario lleno",
	AMMO_FULL = "Munición al máximo (o sin armas de fuego)",
	ALREADY_OWNED = "Ya llevas esa arma",
}

local function notice(player: Player, text: string)
	player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
end

local function fail(player: Player, err: string?)
	if err and MESSAGES[err] then
		notice(player, MESSAGES[err])
	end
end

-- ===== Paneles del ascensor =====
local sub = WorldRefs.WaitElevator(30)
local panelPrompts: { { prompt: ProximityPrompt, state: string } } = {}
if sub then
	local function panel(stationName: string, action: string, activeIn: string, handler: (Player) -> ())
		local station = sub:FindFirstChild(stationName, true)
		local att = station and station:FindFirstChild("PromptAttachment", true)
		if not att then
			warn("[Economy] Falta " .. stationName .. ".PromptAttachment")
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = action
		prompt.ObjectText = stationName
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = att
		prompt.Triggered:Connect(handler)
		table.insert(panelPrompts, { prompt = prompt, state = activeIn })
	end

	panel("ShopStation", "Tienda", "Stopover", function(player)
		local state = Economy.ShopState(player)
		if state then
			shopOpen:FireClient(player, state)
		end
	end)
end

-- ===== Estados =====
Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if not run then
		return
	end
	if state == "Stopover" then
		for _, userId in run.members do
			local p = Players:GetPlayerByUserId(userId)
			if p then
				notice(p, "Parada segura. Aprovechen para comprar suministros.")
			end
		end
	end
	for _, p in panelPrompts do
		p.prompt.Enabled = state == p.state
	end
end)

-- ===== Remotos (validados en servidor; mismo camino que los paneles) =====
local last: { [Player]: number } = {}
local function throttled(player: Player): boolean
	local now = os.clock()
	if now - (last[player] or 0) < 0.3 then
		return true
	end
	last[player] = now
	return false
end

-- itemId: id de una mejora o de un consumible de la tienda.
requestPurchase.OnServerInvoke = function(player: Player, itemId: unknown)
	if throttled(player) then
		return { ok = false, err = "TOO_FAST" }
	end
	local result = Economy.Buy(player, itemId)
	fail(player, result.err)
	result.state = Economy.ShopState(player)
	return result
end

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
