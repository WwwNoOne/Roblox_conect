--!strict
-- Tienda de la Parada con el fondo común. Todo ocurre en el servidor, sin yields,
-- así que cada operación es atómica frente a solicitudes simultáneas.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))

export type Result = { ok: boolean, err: string?, earned: number?, state: Types.ShopState? }

local Economy = {}

local function aliveInside(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and Runs.IsUserInside(player.UserId)
end

function Economy.ShopState(player: Player): Types.ShopState?
	local run = Runs.GetByUser(player.UserId)
	if not run then
		return nil
	end
	local items: { Types.ShopItem } = {}
	for id, def in Config.Economy.Shop :: any do
		local level = run.upgrades[id] or 0
		table.insert(items, {
			id = id,
			name = def.Name,
			level = level,
			maxLevel = #def.Prices,
			price = def.Prices[level + 1],
		})
	end
	table.sort(items, function(a, b)
		return a.id < b.id
	end)
	return {
		money = run.money,
		items = items,
	}
end

function Economy.Buy(player: Player, itemId: unknown): Result
	local run = Runs.GetByUser(player.UserId)
	if not run or run.ended or run.state ~= "Stopover" then
		return { ok = false, err = "NOT_AT_PARADA" }
	end
	if not aliveInside(player) then
		return { ok = false, err = "NOT_INSIDE" }
	end
	local def = if type(itemId) == "string" then (Config.Economy.Shop :: any)[itemId] else nil
	if not def or type(itemId) ~= "string" then
		return { ok = false, err = "UNKNOWN_ITEM" }
	end
	local level = run.upgrades[itemId] or 0
	local price = def.Prices[level + 1]
	if not price then
		return { ok = false, err = "MAX_LEVEL" }
	end
	if run.money < price then
		return { ok = false, err = "NOT_ENOUGH_MONEY" }
	end
	run.money -= price
	run.upgrades[itemId] = level + 1
	return { ok = true, state = Economy.ShopState(player) }
end

return Economy
