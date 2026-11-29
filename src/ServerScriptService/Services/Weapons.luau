--!strict
-- Munición por jugador y arma (Config.Weapons, docs/sistema_armas.md), servidor autoritativo. Atributos del Player:
--   * Mag_<arma>, Res_<arma>: balas en el cargador y en la reserva (solo armas de fuego).
--   * ReloadUntil: hora de servidor hasta la que se está recargando (el HUD y el clip Reload la usan).
-- Munición universal (§7): una caja recupera una fracción de la reserva máxima de UNA arma (AmmoTarget).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))

local W = Config.Weapons :: any
local Items = Config.Inventory.Items :: any

local Weapons = {}

-- Definición de un arma (de fuego o cuerpo a cuerpo).
function Weapons.Def(weapon: string): any
	local d = W[weapon]
	return if type(d) == "table" and d.Model and d.Damage then d else nil
end

-- Definición solo si es de fuego (tiene munición).
function Weapons.Firearm(weapon: string): any
	local d = Weapons.Def(weapon)
	return if d and d.MagSize then d else nil
end

function Weapons.Mag(player: Player, weapon: string): number
	local v = player:GetAttribute("Mag_" .. weapon)
	return if type(v) == "number" then v else 0
end

function Weapons.Reserve(player: Player, weapon: string): number
	local v = player:GetAttribute("Res_" .. weapon)
	return if type(v) == "number" then v else 0
end

function Weapons.SetAmmo(player: Player, weapon: string, mag: number, reserve: number)
	player:SetAttribute("Mag_" .. weapon, mag)
	player:SetAttribute("Res_" .. weapon, reserve)
end

-- Suma a la reserva sin pasar del máximo. Devuelve cuánto entró.
function Weapons.AddReserve(player: Player, weapon: string, amount: number): number
	local d = Weapons.Firearm(weapon)
	if not d then
		return 0
	end
	local before = Weapons.Reserve(player, weapon)
	local after = math.min(before + math.max(amount, 0), d.ReserveMax)
	player:SetAttribute("Res_" .. weapon, after)
	return after - before
end

-- Arma de fuego que abastece una caja de munición: la de la mano si no está llena; si no, la del inventario con la reserva más
-- baja (en proporción a su máximo). nil si no lleva ninguna o todas están llenas.
function Weapons.AmmoTarget(player: Player): string?
	local function weaponOf(itemId: string?): string?
		local item = itemId and Items[itemId]
		local w = item and item.Category ~= "Ammo" and item.Weapon
		return if type(w) == "string" and Weapons.Firearm(w) then w else nil
	end
	local held = weaponOf(Inventory.Held(player))
	if held and Weapons.Reserve(player, held) < W[held].ReserveMax then
		return held
	end
	local best, bestFrac = nil, 1
	for _, itemId in Inventory.Get(player) do
		local w = weaponOf(itemId)
		if w then
			local frac = Weapons.Reserve(player, w) / W[w].ReserveMax
			if frac < bestFrac then
				best, bestFrac = w, frac
			end
		end
	end
	return best
end

-- Aplica una caja de munición universal (fracción de la reserva máxima, redondeo hacia abajo). Devuelve el arma y las balas
-- añadidas (0 si no había a quién).
function Weapons.ApplyAmmo(player: Player, fill: number): (string?, number)
	local weapon = Weapons.AmmoTarget(player)
	if not weapon then
		return nil, 0
	end
	return weapon, Weapons.AddReserve(player, weapon, math.floor(W[weapon].ReserveMax * fill))
end

-- Arma nueva (comprada): cargador lleno y reserva inicial.
function Weapons.Fresh(player: Player, weapon: string)
	local d = Weapons.Firearm(weapon)
	if d then
		Weapons.SetAmmo(player, weapon, d.MagSize, d.ReserveStart)
	end
end

-- Munición inicial de todas las armas.
function Weapons.Reset(player: Player)
	for id in W do
		Weapons.Fresh(player, id)
	end
	player:SetAttribute("ReloadUntil", nil)
end

return Weapons
