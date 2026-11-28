--!strict
-- Usar la ranura n del inventario rápido (atributo Inventory del Player, lo valida el servidor). Lo llaman el teclado (1..Slots) y
-- el toque en la ranura (SurvivalHud). Linterna: enciende o apaga (igual que F).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local toggleLamp = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ToggleLamp") :: RemoteEvent
local player = Players.LocalPlayer

local InventoryUse = {}

function InventoryUse.Items(): { string }
	local raw = player:GetAttribute("Inventory")
	return if type(raw) == "string" then string.split(raw, ",") else {}
end

function InventoryUse.Use(slot: number)
	local id = InventoryUse.Items()[slot]
	if id == "Linterna" then
		toggleLamp:FireServer()
	end
	-- Resto de utilidades: por definir en el GDD.
end

return InventoryUse
