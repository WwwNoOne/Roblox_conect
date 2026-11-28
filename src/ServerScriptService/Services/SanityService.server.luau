--!strict
-- Desgaste y recuperación de la cordura (Config.Sanity). Cada segundo, por miembro vivo de la partida en un nivel:
--   * dentro del ascensor recupera ElevatorRegen;
--   * en oscuridad total (sector sin energía, linterna apagada y ninguna luz tenue de circuito principal cerca) pierde DarkDrain;
--   * por debajo de Threshold respira agitado: ruido real (Noise) que las criaturas pueden oír.
-- Ver morir a un aliado cerca resta WitnessLoss. El screamer y mirar al Acosador llaman a Sanity.Add desde MonsterService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PowerShared = require(Shared:WaitForChild("PowerShared"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Rooms = require(script.Parent:WaitForChild("Rooms"))
local Sanity = require(script.Parent:WaitForChild("Sanity"))
local Noise = require(script.Parent:WaitForChild("Noise"))

local S = Config.Sanity
local rng = Random.new()

-- Luces de circuito principal del mapa cargado (se recalculan al empezar cada nivel).
local mainLights: { Vector3 } = {}

local function collectMainLights()
	table.clear(mainLights)
	local maps = workspace:FindFirstChild("Maps")
	if not maps then
		return
	end
	for _, d in maps:GetDescendants() do
		if d:IsA("Light") then
			local pos = PowerShared.LightPosition(d)
			if pos and PowerShared.IsMain(pos) then
				table.insert(mainLights, pos)
			end
		end
	end
end

-- ¿El sector más cercano tiene energía?
local function sectorPowered(pos: Vector3): boolean
	local grid = ReplicatedStorage:FindFirstChild("PowerGrid")
	if not grid then
		return true
	end
	local best: Instance?, bestD = nil, math.huge
	for _, v in grid:GetChildren() do
		if v:IsA("Vector3Value") then
			local d = (v.Value - pos).Magnitude
			if d < bestD then
				best, bestD = v, d
			end
		end
	end
	return best == nil or best:GetAttribute("Powered") == true
end

local function inTotalDark(pos: Vector3): boolean
	if sectorPowered(pos) then
		return false
	end
	local r2 = S.DimLightRadius * S.DimLightRadius
	for _, l in mainLights do
		local d = l - pos
		if d.X * d.X + d.Y * d.Y + d.Z * d.Z <= r2 then
			return false
		end
	end
	return true
end

local nextBreath: { [Player]: number } = {}

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

-- Muerte de un aliado: pierde cordura quien lo ve cerca.
local function watchDeaths(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not humanoid then
			return
		end
		humanoid.Died:Connect(function()
			local run = Runs.GetByUser(player.UserId)
			local dead = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not run or not dead then
				return
			end
			for _, id in run.members do
				local other = Players:GetPlayerByUserId(id)
				local root = other and other ~= player and rootOf(other)
				if other and root and (root.Position - dead.Position).Magnitude <= S.WitnessRange then
					Sanity.Add(other, -S.WitnessLoss)
				end
			end
		end)
	end)
end

Players.PlayerAdded:Connect(function(p)
	Sanity.Reset(p)
	watchDeaths(p)
end)
for _, p in Players:GetPlayers() do
	Sanity.Reset(p)
	watchDeaths(p)
end
Players.PlayerRemoving:Connect(function(p)
	nextBreath[p] = nil
end)

Rooms.Started:Connect(function(code: string)
	local room = Rooms.Get(code)
	for _, id in if room then room.members else {} do
		local p = Players:GetPlayerByUserId(id)
		if p then
			Sanity.Reset(p)
		end
	end
end)

Runs.StateChanged:Connect(function(_code: string, state)
	if state == "Level" then
		task.delay(0.6, collectMainLights) -- con el mapa ya cargado
	end
end)

while true do
	task.wait(1)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local run = Runs.GetByUser(player.UserId)
		local root = rootOf(player)
		if not run or run.ended or not root then
			continue
		end
		if Runs.IsUserInside(player.UserId) then
			Sanity.Add(player, S.ElevatorRegen)
		elseif run.state == "Level" then
			local lampOn = player:GetAttribute("LampOn") == true
			if not lampOn and player:GetAttribute("Hidden") ~= true and inTotalDark(root.Position) then
				Sanity.Add(player, -S.DarkDrain)
			end
		end
		-- Respiración agitada: ruido real por debajo del umbral.
		if run.state == "Level" and Sanity.Get(player) < S.Threshold then
			local at = nextBreath[player]
			if not at then
				nextBreath[player] = now + rng:NextNumber(S.BreathEvery[1], S.BreathEvery[2])
			elseif now >= at then
				nextBreath[player] = now + rng:NextNumber(S.BreathEvery[1], S.BreathEvery[2])
				player:SetAttribute("BreathAt", workspace:GetServerTimeNow()) -- SanityFx reproduce la respiración
				Noise.Emit(root.Position, S.BreathNoiseRadius, "Breath")
			end
		else
			nextBreath[player] = nil
		end
	end
end
