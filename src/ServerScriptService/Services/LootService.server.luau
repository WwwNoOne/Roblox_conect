--!strict
-- Suministros del mapa y recogida de monedas (GDD §3 «Economía de partida», Config.Loot). Al empezar un nivel reparte
-- SupplyCount suministros (se recogen con E) en los TreasureSpawn del mapa que no tapan un objetivo. Las monedas ya no salen en
-- el mapa (decisión 2026-11-28): las sueltan los enemigos (Pickups.SpawnCoin) y aquí se recogen al pasar cerca, al fondo común.
-- Todo se limpia al dejar el nivel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Pickups = require(script.Parent:WaitForChild("Pickups"))
local Sfx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sfx"))

local L = Config.Loot
local rng = Random.new()
local activeRun: string? = nil

local pickupSound = Instance.new("Sound")
pickupSound.SoundId = Config.Objectives.Sounds.Pickup.Id
pickupSound.Volume = Config.Objectives.Sounds.Pickup.Volume

-- Huecos TreasureSpawn libres (los generadores, cajas y puertas de ObjectiveService ya están colocados).
local function collectSlots(): { Vector3 }
	local slots: { Vector3 } = {}
	local maps = workspace:FindFirstChild("Maps")
	if not maps then
		return slots
	end
	local blockers: { { cf: CFrame, half: Vector3 } } = {}
	local objectives = workspace:FindFirstChild("RunObjectives")
	if objectives then
		for _, m in objectives:GetChildren() do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				table.insert(blockers, { cf = cf, half = size / 2 + Vector3.new(1.5, 2, 1.5) })
			end
		end
	end
	for _, d in maps:GetDescendants() do
		if d:IsA("Attachment") and d.Name == "TreasureSpawn" then
			local p = d.WorldPosition
			local free = true
			for _, b in blockers do
				local rel = b.cf:PointToObjectSpace(p)
				if math.abs(rel.X) <= b.half.X and math.abs(rel.Y) <= b.half.Y and math.abs(rel.Z) <= b.half.Z then
					free = false
					break
				end
			end
			if free then
				table.insert(slots, p)
			end
		end
	end
	for i = #slots, 2, -1 do
		local j = rng:NextInteger(1, i)
		slots[i], slots[j] = slots[j], slots[i]
	end
	return slots
end

local function spawnLoot()
	-- Sin Pickups.Clear(): la bobina del piso (ObjectiveService) ya está colocada; se limpia todo al dejar el nivel.
	local slots = collectSlots()
	local i = 0
	for _ = 1, L.SupplyCount do
		i += 1
		if not slots[i] then
			break
		end
		Pickups.SpawnItem(L.SupplyPool[rng:NextInteger(1, #L.SupplyPool)], slots[i])
	end
	print(string.format("[Loot] %d huecos: %d suministros", #slots, math.min(L.SupplyCount, #slots)))
end

Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if state == "Level" and run then
		activeRun = code
		task.delay(0.4, function() -- tras ObjectiveService
			if run.state == "Level" and not run.ended then
				spawnLoot()
			end
		end)
	elseif code == activeRun and state ~= "Level" then
		activeRun = nil
		Pickups.Clear()
	end
end)

-- Recogida de monedas por proximidad (5 Hz).
local r2 = L.CoinRadius * L.CoinRadius
while true do
	task.wait(0.2)
	local run = activeRun and Runs.Get(activeRun)
	if not run or run.state ~= "Level" then
		continue
	end
	local roots: { { player: Player, root: BasePart } } = {}
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		local character = p and p.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if p and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			table.insert(roots, { player = p, root = root })
		end
	end
	for _, coin in Pickups.Folder:GetChildren() do
		if coin.Name == "Moneda" and coin:IsA("BasePart") then
			for _, r in roots do
				local d = r.root.Position - coin.Position
				if d.X * d.X + d.Y * d.Y + d.Z * d.Z <= r2 then
					local value = coin:GetAttribute("Value")
					local amount = if type(value) == "number" then value else 0
					Runs.AddMoney(run.code, amount)
					r.player:SetAttribute("HudNotice", string.format("+$%d (fondo común)|%f", amount, os.clock()))
					-- Sonido de moneda del usuario (Workspace.sonidos.coin2, Config.Sfx.Coin); si falta, el de recogida.
					if not Sfx.Play(Config.Sfx.Coin, r.root, 0.8, 60) then
						local s = pickupSound:Clone()
						s.Parent = r.root
						s:Play()
						s.Ended:Connect(function()
							s:Destroy()
						end)
					end
					coin:Destroy()
					break
				end
			end
		end
	end
end
