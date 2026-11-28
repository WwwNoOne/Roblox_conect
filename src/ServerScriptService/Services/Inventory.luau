--!strict
-- Inventario rápido por jugador (GDD §3, Config.Inventory), servidor autoritativo. Se publica en atributos del Player:
--   * Inventory: ids por ranura separados por comas, con huecos vacíos ("Linterna,,,").
--   * CarryCapacity: número de ranuras (el HUD solo muestra las ranuras si es > 0).
--   * HeldSlot: ranura seleccionada (objeto en la mano); 0 = manos vacías.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local I = Config.Inventory

local Inventory = {}

local heldChanged = Instance.new("BindableEvent")
Inventory.HeldChanged = heldChanged.Event -- (player: Player, itemId: string?)

function Inventory.Capacity(player: Player): number
	local c = player:GetAttribute("CarryCapacity")
	return if type(c) == "number" and c > 0 then c else I.Slots
end

function Inventory.Get(player: Player): { string }
	local raw = player:GetAttribute("Inventory")
	local list = if type(raw) == "string" then string.split(raw, ",") else {}
	local out = table.create(Inventory.Capacity(player), "")
	for i = 1, #out do
		out[i] = list[i] or ""
	end
	return out
end

local function write(player: Player, list: { string })
	player:SetAttribute("Inventory", table.concat(list, ","))
end

function Inventory.ItemAt(player: Player, slot: number): string?
	local id = Inventory.Get(player)[slot]
	return if id and id ~= "" then id else nil
end

function Inventory.Has(player: Player, id: string): boolean
	return table.find(Inventory.Get(player), id) ~= nil
end

function Inventory.HeldSlot(player: Player): number
	local s = player:GetAttribute("HeldSlot")
	return if type(s) == "number" then s else 0
end

function Inventory.Held(player: Player): string?
	local slot = Inventory.HeldSlot(player)
	return if slot > 0 then Inventory.ItemAt(player, slot) else nil
end

-- Selecciona la ranura (0 = manos vacías). Seleccionar una ranura vacía también deja las manos vacías.
function Inventory.Select(player: Player, slot: number)
	local before = Inventory.Held(player)
	player:SetAttribute("HeldSlot", slot)
	local after = Inventory.Held(player)
	if before ~= after then
		heldChanged:Fire(player, after)
	end
end

-- Mete el objeto en la primera ranura libre. Devuelve la ranura o nil si está lleno.
function Inventory.Add(player: Player, id: string): number?
	local list = Inventory.Get(player)
	for i, v in list do
		if v == "" then
			list[i] = id
			write(player, list)
			if Inventory.HeldSlot(player) == i then
				heldChanged:Fire(player, id)
			end
			return i
		end
	end
	return nil
end

function Inventory.RemoveAt(player: Player, slot: number): string?
	local list = Inventory.Get(player)
	local id = list[slot]
	if not id or id == "" then
		return nil
	end
	list[slot] = ""
	write(player, list)
	if Inventory.HeldSlot(player) == slot then
		heldChanged:Fire(player, nil)
	end
	return id
end

function Inventory.SetCapacity(player: Player, n: number)
	local list = Inventory.Get(player)
	n = math.clamp(n, 1, I.MaxSlots)
	player:SetAttribute("CarryCapacity", n)
	local out = table.create(n, "")
	for i = 1, n do
		out[i] = list[i] or ""
	end
	write(player, out)
end

-- Inventario inicial: linterna en su ranura, el resto vacío, capacidad base y manos vacías.
function Inventory.Reset(player: Player)
	player:SetAttribute("CarryCapacity", I.Slots)
	local list = table.create(I.Slots, "")
	for i, id in I.StartItems do
		list[i] = id
	end
	write(player, list)
	Inventory.Select(player, 0)
end

return Inventory
