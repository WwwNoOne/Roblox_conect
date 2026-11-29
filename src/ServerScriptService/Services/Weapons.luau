--!strict
-- Munición por jugador y arma (Config.Weapons), servidor autoritativo. Atributos del Player:
--   * Mag_<arma>, Res_<arma>: balas en el cargador y en la reserva.
--   * ReloadUntil: hora de servidor hasta la que se está recargando (el HUD y el clip Reload la usan).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local W = Config.Weapons :: any

local Weapons = {}

function Weapons.Def(weapon: string): any
	local d = W[weapon]
	return if type(d) == "table" and d.MagSize then d else nil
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

-- Suma a la reserva (munición recogida o comprada). Devuelve cuánto entró.
function Weapons.AddReserve(player: Player, weapon: string, amount: number): number
	local d = Weapons.Def(weapon)
	if not d then
		return 0
	end
	local before = Weapons.Reserve(player, weapon)
	local after = math.min(before + amount, d.ReserveMax)
	player:SetAttribute("Res_" .. weapon, after)
	return after - before
end

-- Munición inicial de todas las armas.
function Weapons.Reset(player: Player)
	for id, d in W do
		if type(d) == "table" and d.MagSize then
			Weapons.SetAmmo(player, id, d.MagSize, d.ReserveStart)
		end
	end
	player:SetAttribute("ReloadUntil", nil)
end

return Weapons
