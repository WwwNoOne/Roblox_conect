--!strict
-- Reparte el inventario inicial (Config.Inventory.StartItems) al entrar y al empezar cada partida.
local Players = game:GetService("Players")

local Inventory = require(script.Parent:WaitForChild("Inventory"))
local Rooms = require(script.Parent:WaitForChild("Rooms"))

Players.PlayerAdded:Connect(Inventory.Reset)
for _, p in Players:GetPlayers() do
	Inventory.Reset(p)
end

Rooms.Started:Connect(function(code: string)
	local room = Rooms.Get(code)
	for _, userId in if room then room.members else {} do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			Inventory.Reset(p)
		end
	end
end)
