--!strict
-- Tienda de la Parada con el fondo común (GDD §3 «Economía de partida»). Mejoras del equipo (Config.Economy.Shop) y consumibles
-- (Config.Inventory.Items con Price, van al inventario de quien compra). Todo en el servidor, sin yields: cada operación es
-- atómica frente a solicitudes simultáneas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))
local Weapons = require(script.Parent:WaitForChild("Weapons"))
local Pickups = require(script.Parent:WaitForChild("Pickups"))

export type Result = { ok: boolean, err: string?, state: Types.ShopState? }

local Economy = {}

-- Vivo (la tienda está fuera del ascensor, en la Parada: EconomyHandlers comprueba la distancia a la vendedora).
local function aliveInside(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function Economy.ShopState(player: Player): Types.ShopState?
	local run = Runs.GetByUser(player.UserId)
	if not run then
		return nil
	end
	local items: { Types.ShopItem } = {}
	local upgrades: { Types.ShopItem } = {}
	for id, def in Config.Economy.Shop :: any do
		local level = run.upgrades[id] or 0
		table.insert(upgrades, { id = id, kind = "Upgrade", name = def.Name, level = level, maxLevel = #def.Prices, price = def.Prices[level + 1], order = def.Order } :: any)
	end
	table.sort(upgrades, function(a: any, b: any)
		return (a.order or 99) < (b.order or 99)
	end)
	local consumables: { Types.ShopItem } = {}
	for id, def in Config.Inventory.Items :: any do
		if def.Price then
			table.insert(consumables, { id = id, kind = "Consumable", name = def.Name, level = 0, maxLevel = 0, price = def.Price })
		end
	end
	table.sort(consumables, function(a, b)
		return (a.price or 0) < (b.price or 0)
	end)
	for _, it in consumables do
		table.insert(items, it)
	end
	for _, it in upgrades do
		table.insert(items, it)
	end
	return { money = run.money, items = items }
end

-- Aplica una mejora a toda la tripulación: publica Up_<id> = nivel en cada miembro. Hoy no hay mejoras (Config.Upgrades vacío).
local function applyUpgrade(run: Runs.Run, id: string, level: number)
	for _, userId in run.members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			p:SetAttribute("Up_" .. id, level)
		end
	end
end

function Economy.Buy(player: Player, itemId: unknown): Result
	local run = Runs.GetByUser(player.UserId)
	if not run or run.ended or run.state ~= "Stopover" then
		return { ok = false, err = "NOT_AT_PARADA" }
	end
	if not aliveInside(player) or type(itemId) ~= "string" then
		return { ok = false, err = "NOT_INSIDE" }
	end
	local consumable = (Config.Inventory.Items :: any)[itemId]
	if consumable and consumable.Price then
		if run.money < consumable.Price then
			return { ok = false, err = "NOT_ENOUGH_MONEY" }
		end
		if consumable.Category == "Ammo" then
			local _, added = Weapons.ApplyAmmo(player, consumable.Fill or 0)
			if added <= 0 then
				return { ok = false, err = "AMMO_FULL" }
			end
		elseif consumable.Weapon then
			-- Arma: nueva, con cargador lleno. Si su ranura está ocupada, la anterior cae a los pies.
			if table.find(Inventory.Get(player), itemId) then
				return { ok = false, err = "ALREADY_OWNED" }
			end
			local slot, old = Inventory.AddOrSwap(player, itemId)
			if not slot then
				return { ok = false, err = "INVENTORY_FULL" }
			end
			Weapons.Fresh(player, consumable.Weapon)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if old and root then
				Pickups.SpawnItem(old, root.Position - Vector3.new(0, 2.5, 0) + root.CFrame.LookVector * 2)
			end
		elseif not Inventory.Add(player, itemId) then
			return { ok = false, err = "INVENTORY_FULL" }
		end
		run.money -= consumable.Price
		return { ok = true, state = Economy.ShopState(player) }
	end
	local def = (Config.Economy.Shop :: any)[itemId]
	if not def then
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
	applyUpgrade(run, itemId, level + 1)
	return { ok = true, state = Economy.ShopState(player) }
end

return Economy
