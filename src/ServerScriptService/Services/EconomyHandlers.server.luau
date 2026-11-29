--!strict
-- Conecta Economy con el mundo: la vendedora de la Parada (prompt en Parada.ShopStation) y el remoto de compra.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Economy = require(script.Parent:WaitForChild("Economy"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopOpen = remotes:WaitForChild("ShopOpen") :: RemoteEvent
local requestPurchase = remotes:WaitForChild("RequestPurchase") :: RemoteFunction

local MESSAGES: { [string]: string } = {
	NOT_ENOUGH_MONEY = "Fondos insuficientes",
	NOT_AT_PARADA = "Solo en la Parada",
	NOT_INSIDE = "Debes estar dentro del ascensor",
	NOT_AT_SHOP = "Acércate a la vendedora",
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

-- ===== Tienda de la Parada (vendedora) =====
-- Decisión 29/11: la tienda ya no está en la cabina; se compra a la vendedora de la Parada (Workspace.Maps.Parada, que Runs
-- guarda en ServerStorage.MapStorage cuando no es la etapa actual). El prompt va en Parada.ShopStation.PromptAttachment.
local SHOP_RANGE = 16 -- studs: distancia máxima a la ShopStation para comprar (también por el remoto)
local shopPrompt: ProximityPrompt? = nil
local shopPart: BasePart? = nil

local function findParada(): Instance?
	local maps = workspace:FindFirstChild("Maps")
	local store = game:GetService("ServerStorage"):FindFirstChild("MapStorage")
	return (maps and maps:FindFirstChild("Parada")) or (store and store:FindFirstChild("Parada"))
end

local function nearShop(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local part = shopPart
	return root ~= nil and root:IsA("BasePart") and part ~= nil and part:IsDescendantOf(workspace)
		and (root.Position - part.Position).Magnitude <= SHOP_RANGE
end

task.spawn(function()
	local parada: Instance? = nil
	for _ = 1, 60 do
		parada = findParada()
		if parada then
			break
		end
		task.wait(0.5)
	end
	local station = parada and parada:FindFirstChild("ShopStation", true)
	local att = station and station:FindFirstChild("PromptAttachment", true)
	if not att or not station:IsA("BasePart") then
		warn("[Economy] Falta Maps.Parada.ShopStation.PromptAttachment: no hay tienda")
		return
	end
	shopPart = station
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShopPrompt"
	prompt.ActionText = "Comprar"
	prompt.ObjectText = "Vendedora"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = att
	prompt.Triggered:Connect(function(player)
		local state = Economy.ShopState(player)
		if state then
			shopOpen:FireClient(player, state)
		end
	end)
	shopPrompt = prompt
end)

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
				notice(p, "Parada segura. Salgan a comprarle a la vendedora.")
			end
		end
	end
	if shopPrompt then
		shopPrompt.Enabled = state == "Stopover"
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
	if not nearShop(player) then
		return { ok = false, err = "NOT_AT_SHOP" }
	end
	local result = Economy.Buy(player, itemId)
	fail(player, result.err)
	result.state = Economy.ShopState(player)
	return result
end

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
