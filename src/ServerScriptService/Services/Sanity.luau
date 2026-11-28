--!strict
-- Cordura por jugador (GDD §3 «Cordura», Config.Sanity), servidor autoritativo. Atributos del Player:
--   * Sanity: 0..Max (la lee SanityFx y el HUD).
--   * SanityShieldUntil: hora de servidor (workspace:GetServerTimeNow) hasta la que no se pierde cordura (Pastillas).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local S = Config.Sanity

local Sanity = {}

function Sanity.Get(player: Player): number
	local v = player:GetAttribute("Sanity")
	return if type(v) == "number" then v else S.Max
end

function Sanity.Shielded(player: Player): boolean
	local u = player:GetAttribute("SanityShieldUntil")
	return type(u) == "number" and workspace:GetServerTimeNow() < u
end

-- delta < 0 pierde (salvo con escudo), > 0 recupera. Se redondea a décimas para no inundar la red.
function Sanity.Add(player: Player, delta: number)
	if delta < 0 and Sanity.Shielded(player) then
		return
	end
	local v = math.clamp(Sanity.Get(player) + delta, 0, S.Max)
	player:SetAttribute("Sanity", math.floor(v * 10 + 0.5) / 10)
end

function Sanity.Shield(player: Player, seconds: number)
	player:SetAttribute("SanityShieldUntil", workspace:GetServerTimeNow() + seconds)
end

function Sanity.Reset(player: Player)
	player:SetAttribute("Sanity", S.Max)
	player:SetAttribute("SanityShieldUntil", nil)
end

return Sanity
