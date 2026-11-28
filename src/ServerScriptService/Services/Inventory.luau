--!strict
-- Inventario rápido por jugador (GDD §3, Config.Inventory), servidor autoritativo. Se publica en atributos del Player:
--   * Inventory: ids por ranura separados por comas, con huecos vacíos ("Linterna,,,").
--   * CarryCapacity: número de ranuras (el HUD solo muestra las ranuras si es > 0).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local I = Config.Inventory

local Inventory = {}

local function write(player: Player, list: { string })
	local cells = table.create(I.Slots, "")
	for i = 1, I.Slots do
		cells[i] = list[i] or ""
	end
	player:SetAttribute("Inventory", table.concat(cells, ","))
	player:SetAttribute("CarryCapacity", I.Slots)
end

function Inventory.Get(player: Player): { string }
	local raw = player:GetAttribute("Inventory")
	local list = if type(raw) == "string" then string.split(raw, ",") else {}
	for i = 1, I.Slots do
		list[i] = list[i] or ""
	end
	return list
end

function Inventory.Has(player: Player, id: string): boolean
	return table.find(Inventory.Get(player), id) ~= nil
end

function Inventory.ItemAt(player: Player, slot: number): string?
	local id = Inventory.Get(player)[slot]
	return if id and id ~= "" then id else nil
end

-- Deja el inventario inicial (linterna en su ranura y el resto vacío).
function Inventory.Reset(player: Player)
	write(player, table.clone(I.StartItems))
end

return Inventory
