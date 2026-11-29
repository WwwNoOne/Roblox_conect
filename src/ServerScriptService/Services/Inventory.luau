--!strict
-- Inventario rápido por jugador (GDD §3, Config.Inventory), servidor autoritativo. Cinco ranuras fijas por categoría
-- (Config.Inventory.Slots): 1 principal, 2 secundaria, 3 salud, 4-5 utilidades. Se publica en atributos del Player:
--   * Inventory: ids por ranura separados por comas, con huecos vacíos (",,Botiquin,,").
--   * CarryCapacity: número de ranuras (el HUD solo muestra las ranuras si es > 0).
--   * HeldSlot: ranura seleccionada (objeto en la mano); 0 = manos vacías.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local I = Config.Inventory
local SLOTS = #I.Slots

local Inventory = {}

local heldChanged = Instance.new("BindableEvent")
Inventory.HeldChanged = heldChanged.Event -- (player: Player, itemId: string?)

function Inventory.Capacity(_player: Player): number
	return SLOTS
end

function Inventory.CategoryOf(id: string): string?
	local d = (I.Items :: any)[id]
	return d and d.Category
end

function Inventory.Get(player: Player): { string }
	local raw = player:GetAttribute("Inventory")
	local list = if type(raw) == "string" then string.split(raw, ",") else {}
	local out = table.create(SLOTS, "")
	for i = 1, SLOTS do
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

-- Ranura para `id`: la primera libre de su categoría. Si están todas ocupadas devuelve (nil, ranura a cambiar): la que está en
-- la mano si es de esa categoría, o la primera de la categoría.
function Inventory.SlotFor(player: Player, id: string): (number?, number?)
	local category = Inventory.CategoryOf(id)
	if not category then
		return nil, nil
	end
	local list = Inventory.Get(player)
	local first: number? = nil
	for i, slot in I.Slots do
		if slot.Category == category then
			if list[i] == "" then
				return i, nil
			end
			first = first or i
		end
	end
	local held = Inventory.HeldSlot(player)
	if held > 0 and I.Slots[held] and I.Slots[held].Category == category then
		return nil, held
	end
	return nil, first
end

local function put(player: Player, slot: number, id: string)
	local list = Inventory.Get(player)
	list[slot] = id
	write(player, list)
	if Inventory.HeldSlot(player) == slot then
		heldChanged:Fire(player, id)
	end
end

-- Mete el objeto en una ranura libre de su categoría. Devuelve la ranura o nil si su categoría está llena.
function Inventory.Add(player: Player, id: string): number?
	local free = Inventory.SlotFor(player, id)
	if free then
		put(player, free, id)
	end
	return free
end

-- Como Add, pero si la categoría está llena cambia el objeto por el de la ranura elegida (SlotFor). Devuelve la ranura y el
-- objeto que salió (para soltarlo en el suelo), o nil si no cabe en ninguna.
function Inventory.AddOrSwap(player: Player, id: string): (number?, string?)
	local free, swap = Inventory.SlotFor(player, id)
	if free then
		put(player, free, id)
		return free, nil
	end
	if not swap then
		return nil, nil
	end
	local old = Inventory.ItemAt(player, swap)
	put(player, swap, id)
	return swap, old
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

-- Inventario inicial: Config.Inventory.StartItems (la pistola) y el resto vacío; empieza con la primera en la mano.
function Inventory.Reset(player: Player)
	player:SetAttribute("CarryCapacity", SLOTS)
	write(player, table.create(SLOTS, ""))
	Inventory.Select(player, 0)
	local first: number? = nil
	for _, id in I.StartItems do
		local slot = Inventory.Add(player, id)
		first = first or slot
	end
	if first then
		Inventory.Select(player, first)
	end
end

return Inventory
