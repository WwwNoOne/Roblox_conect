--!strict
-- Linterna con batería (GDD §3, Config.LampBattery). Atributos del Player: LampOn, LampBattery (0..1). Decisión 2026-11-28: es un
-- botón (F) y no ocupa ranura ni la mano; la luz sale de la cabeza (LampClient).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Lamp = {}

function Lamp.Battery(player: Player): number
	local b = player:GetAttribute("LampBattery")
	return if type(b) == "number" then b else 1
end

function Lamp.SetBattery(player: Player, v: number)
	player:SetAttribute("LampBattery", math.clamp(math.floor(v * 1000 + 0.5) / 1000, 0, 1))
end

local function alive(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function Lamp.SetOn(player: Player, on: boolean): string?
	if not on then
		player:SetAttribute("LampOn", false)
		return nil
	end
	if not alive(player) then
		return "DEAD"
	end
	if Lamp.Battery(player) <= 0 then
		player:SetAttribute("LampOn", false)
		return "NO_BATTERY"
	end
	player:SetAttribute("LampOn", true)
	return nil
end

function Lamp.Toggle(player: Player): string?
	return Lamp.SetOn(player, player:GetAttribute("LampOn") ~= true)
end

return Lamp
