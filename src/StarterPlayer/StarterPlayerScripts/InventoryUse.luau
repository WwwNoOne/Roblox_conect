--!strict
-- Acciones del inventario rápido (las valida InventoryService). Las llaman SurvivalHud (teclas 1..N, clic, G y toque en la ranura).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local inventoryAction = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InventoryAction") :: RemoteFunction
local player = Players.LocalPlayer

local InventoryUse = {}

function InventoryUse.Items(): { string }
	local raw = player:GetAttribute("Inventory")
	return if type(raw) == "string" then string.split(raw, ",") else {}
end

function InventoryUse.Held(): number
	local s = player:GetAttribute("HeldSlot")
	return if type(s) == "number" then s else 0
end

local function call(action: string, arg: any)
	task.spawn(function()
		local r = inventoryAction:InvokeServer(action, arg)
		if r and not r.ok and r.err then
			player:SetAttribute("InventoryError", r.err .. "|" .. tostring(os.clock()))
		end
	end)
end

-- Selecciona la ranura; volver a elegir la misma deja las manos vacías.
function InventoryUse.Select(slot: number)
	call("Select", if InventoryUse.Held() == slot then 0 else slot)
end

function InventoryUse.Use()
	local camera = workspace.CurrentCamera
	call("Use", if camera then camera.CFrame.LookVector else nil)
end

function InventoryUse.Drop()
	call("Drop", nil)
end

return InventoryUse
