--!strict
-- Disparo y recarga (GDD §3 «Combate armado», Config.Weapons, T14). Servidor autoritativo:
--   * WeaponFire(origin, dir): el arma en la mano (Inventory) debe tener munición, no estar recargando y respetar la cadencia.
--     El rayo de daño sale de la cabeza del jugador (si el origen del cliente está lejos, se ignora) en la dirección de la
--     cámara. Solo daña enemigos (Workspace.Enemies): sin fuego amigo. Cabeza = HeadMultiplier.
--   * WeaponReload(): mueve balas de la reserva al cargador tras ReloadSeconds; cambiar de objeto la cancela.
--   * WeaponShot(shooter, from, hit) a todos: los demás clientes oyen el disparo y ven el fogonazo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))
local Weapons = require(script.Parent:WaitForChild("Weapons"))
local Enemies = require(script.Parent:WaitForChild("Enemies"))
local Noise = require(script.Parent:WaitForChild("Noise"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local weaponFire = remotes:WaitForChild("WeaponFire") :: RemoteEvent
local weaponReload = remotes:WaitForChild("WeaponReload") :: RemoteEvent
local weaponShot = remotes:WaitForChild("WeaponShot") :: RemoteEvent

local Items = Config.Inventory.Items :: any
local MAX_ORIGIN_OFFSET = 8 -- studs entre el origen del cliente y la cabeza
local CADENCE_TOLERANCE = 0.7 -- latencia: se acepta un disparo algo antes de FireInterval

local lastShot: { [Player]: number } = {}

-- Copia de cada modelo de arma (con sus clips) para la vista en primera persona del cliente: ReplicatedStorage.WeaponModels.
do
	local Assets = require(script.Parent:WaitForChild("Assets"))
	local folder = Instance.new("Folder")
	folder.Name = "WeaponModels"
	for id, def in Config.Weapons :: any do
		if type(def) == "table" and def.Model then
			local src = Assets.Find(def.Model)
			if src then
				local m = src:Clone()
				m.Name = id
				for _, d in m:GetDescendants() do
					if d:IsA("AnimationController") then
						d:Destroy()
					end
				end
				m.Parent = folder
			else
				warn("[Weapons] falta el modelo " .. def.Model)
			end
		end
	end
	folder.Parent = ReplicatedStorage
end

local function heldWeapon(player: Player): (string?, any)
	local id = Inventory.Held(player)
	local item = id and Items[id]
	local weapon = item and item.Weapon
	if item and item.Category ~= "Ammo" and type(weapon) == "string" then
		return weapon, Weapons.Def(weapon)
	end
	return nil, nil
end

local function aliveParts(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then
		return humanoid, head
	end
	return nil, nil
end

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function reloading(player: Player): boolean
	local untilT = player:GetAttribute("ReloadUntil")
	return type(untilT) == "number" and workspace:GetServerTimeNow() < untilT
end

local function enemyOf(part: Instance): Model?
	local node: Instance? = part
	while node and node.Parent ~= Enemies.Folder do
		node = node.Parent
	end
	return if node and node:IsA("Model") then node else nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function refreshFilter()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character) -- sin fuego amigo: los jugadores no bloquean ni reciben
		end
	end
	for _, name in { "RunLoot", "RunThrown" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

weaponFire.OnServerEvent:Connect(function(player: Player, origin: unknown, dir: unknown)
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or not finite(origin) or not finite(dir) then
		return
	end
	if dir.Magnitude < 0.5 or dir.Magnitude > 1.5 or player:GetAttribute("InRun") ~= true then
		return
	end
	local humanoid, head = aliveParts(player)
	local weapon, def = heldWeapon(player)
	if not humanoid or not head or not weapon or not def or reloading(player) then
		return
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < def.FireInterval * CADENCE_TOLERANCE then
		return
	end
	local mag = Weapons.Mag(player, weapon)
	if mag <= 0 then
		return
	end
	lastShot[player] = now
	player:SetAttribute("Mag_" .. weapon, mag - 1)

	local from = if (origin - head.Position).Magnitude <= MAX_ORIGIN_OFFSET then origin else head.Position
	refreshFilter()
	local result = workspace:Raycast(from, dir.Unit * def.Range, rayParams)
	local hitPos: Vector3? = nil
	if result then
		hitPos = result.Position
		local enemy = enemyOf(result.Instance)
		if enemy then
			local damage = def.Damage * (if result.Instance.Name == "Head" then def.HeadMultiplier else 1)
			Enemies.Damage(enemy, damage, player)
		end
	end
	Noise.Emit(head.Position, def.NoiseRadius, "Gunshot")
	weaponShot:FireAllClients(player, from, hitPos)
end)

weaponReload.OnServerEvent:Connect(function(player: Player)
	local humanoid = aliveParts(player)
	local weapon, def = heldWeapon(player)
	if not humanoid or not weapon or not def or reloading(player) then
		return
	end
	local mag, reserve = Weapons.Mag(player, weapon), Weapons.Reserve(player, weapon)
	if mag >= def.MagSize or reserve <= 0 then
		return
	end
	local untilT = workspace:GetServerTimeNow() + def.ReloadSeconds
	player:SetAttribute("ReloadUntil", untilT)
	task.delay(def.ReloadSeconds, function()
		if player:GetAttribute("ReloadUntil") ~= untilT then
			return -- cancelada
		end
		player:SetAttribute("ReloadUntil", nil)
		local w = heldWeapon(player)
		if w ~= weapon then
			return
		end
		local m, r = Weapons.Mag(player, weapon), Weapons.Reserve(player, weapon)
		local take = math.min(def.MagSize - m, r)
		Weapons.SetAmmo(player, weapon, m + take, r - take)
	end)
end)

-- Cambiar de objeto o morir cancela la recarga.
Inventory.HeldChanged:Connect(function(player: Player)
	player:SetAttribute("ReloadUntil", nil)
end)

Players.PlayerRemoving:Connect(function(p)
	lastShot[p] = nil
end)
