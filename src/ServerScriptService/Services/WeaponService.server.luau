--!strict
-- Disparo, golpe y recarga (GDD §3 «Combate armado», docs/sistema_armas.md, Config.Weapons). Servidor autoritativo:
--   * WeaponFire(origin, dir, aiming): el arma en la mano (Inventory) debe respetar la cadencia.
--     - De fuego: munición en el cargador y sin recargar (con ReloadPerShell disparar interrumpe la recarga). Cada perdigón
--       (Pellets) es un rayo propio desde la cabeza del jugador (si el origen del cliente está lejos, se ignora) en un cono de
--       Spread grados (× AimSpread apuntando), con caída de daño por distancia (Falloff).
--     - Cuerpo a cuerpo (Melee): sin munición; en el marcador Contact (ContactTime) golpea hasta MaxTargets enemigos delante.
--     Solo daña enemigos (Workspace.Enemies): sin fuego amigo. Daño × multiplicador de zona (Config.Weapons.Zones).
--   * WeaponReload(): mueve balas de la reserva al cargador tras ReloadSeconds (o cartucho a cartucho); cambiar de objeto la cancela.
--   * WeaponShot(shooter, weapon, from, hits) a todos: los demás clientes oyen el disparo y ven el fogonazo.
--   * WeaponHit(kind) al tirador: "Hit", "Weak" (cabeza o punto débil) o "Kill".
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
local weaponHit = remotes:WaitForChild("WeaponHit") :: RemoteEvent

local Items = Config.Inventory.Items :: any
local Zones = Config.Weapons.Zones :: { [string]: number }
local MAX_ORIGIN_OFFSET = 8 -- studs entre el origen del cliente y la cabeza
local CADENCE_TOLERANCE = 0.7 -- latencia: se acepta un disparo algo antes de FireInterval
local MAX_PELLETS = 16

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

-- Multiplicador de la zona alcanzada: atributo HitZone de la pieza o su nombre. Devuelve también si es zona débil (> ×1).
local function zoneOf(part: Instance): (number, boolean)
	local z = part:GetAttribute("HitZone")
	local zone: string
	if type(z) == "string" and Zones[z] then
		zone = z
	else
		local n = part.Name
		if n == "Head" or n:find("Eye") or n:find("Mouth") then
			zone = "Head"
		elseif n:find("Arm") or n:find("Hand") then
			zone = "Arm"
		elseif n:find("Leg") or n:find("Foot") then
			zone = "Leg"
		else
			zone = "Torso"
		end
	end
	local mult = Zones[zone] or 1
	return mult, mult > 1
end

local function falloff(def: any, distance: number): number
	local f = def.Falloff
	if not f or distance <= f.Start then
		return 1
	end
	local t = math.clamp((distance - f.Start) / math.max(f.End - f.Start, 0.01), 0, 1)
	return 1 + (f.Min - 1) * t
end

-- Dirección aleatoria dentro de un cono de `degrees` alrededor de `dir`.
local rng = Random.new()
local function spread(dir: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return dir
	end
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local angle = math.rad(degrees) * math.sqrt(rng:NextNumber())
	local roll = rng:NextNumber() * math.pi * 2
	return (cf * CFrame.Angles(0, 0, roll) * CFrame.Angles(angle, 0, 0)).LookVector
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

-- Resultado de un disparo o golpe para la marca del tirador: lo más importante que ocurrió.
type Tally = { hit: boolean, weak: boolean, kill: boolean }
local function report(player: Player, t: Tally)
	if t.kill then
		weaponHit:FireClient(player, "Kill")
	elseif t.weak then
		weaponHit:FireClient(player, "Weak")
	elseif t.hit then
		weaponHit:FireClient(player, "Hit")
	end
end

local function damage(player: Player, enemy: Model, part: Instance, amount: number, t: Tally)
	local mult, weak = zoneOf(part)
	t.hit = true
	t.weak = t.weak or weak
	if Enemies.Damage(enemy, amount * mult, player) then
		t.kill = true
	end
end

local function fireGun(player: Player, head: BasePart, weapon: string, def: any, origin: Vector3, dir: Vector3, aiming: boolean)
	local mag = Weapons.Mag(player, weapon)
	if mag <= 0 then
		return
	end
	player:SetAttribute("Mag_" .. weapon, mag - 1)
	local from = if (origin - head.Position).Magnitude <= MAX_ORIGIN_OFFSET then origin else head.Position
	refreshFilter()
	local cone = (def.Spread or 0) * (if aiming then def.AimSpread or 1 else 1)
	local hits: { Vector3 } = {}
	local tally: Tally = { hit = false, weak = false, kill = false }
	for _ = 1, math.clamp(def.Pellets or 1, 1, MAX_PELLETS) do
		local result = workspace:Raycast(from, spread(dir.Unit, cone) * def.Range, rayParams)
		if result then
			table.insert(hits, result.Position)
			local enemy = enemyOf(result.Instance)
			if enemy then
				damage(player, enemy, result.Instance, def.Damage * falloff(def, result.Distance), tally)
			end
		end
	end
	report(player, tally)
	Noise.Emit(head.Position, def.NoiseRadius, "Gunshot")
	weaponShot:FireAllClients(player, weapon, from, hits)
end

-- Golpe cuerpo a cuerpo en el marcador Contact: primero el rayo de la mirada; si no basta, los enemigos más cercanos delante
-- del jugador a Radius del punto de golpe.
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- Empuje del cuerpo a cuerpo (bate): el enemigo retrocede `distance` studs en 0,2 s (sin atravesar paredes) y se tambalea
-- (atributo StaggerUntil: WaveService no lo mueve mientras dura).
local PUSH_SECONDS = 0.2
local STAGGER_SECONDS = 0.6
local function knockback(enemy: Model, from: Vector3, distance: number)
	local root = enemy.PrimaryPart
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or not Enemies.IsAlive(enemy) or root.Anchored then
		return
	end
	local away = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
	if away.Magnitude < 0.01 then
		return
	end
	away = away.Unit
	refreshFilter()
	local wall = workspace:Raycast(root.Position, away * (distance + 1.5), rayParams)
	local push = if wall then math.max(wall.Distance - 1.5, 0) else distance
	enemy:SetAttribute("StaggerUntil", workspace:GetServerTimeNow() + STAGGER_SECONDS)
	humanoid:MoveTo(root.Position)
	if push <= 0.1 then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(away.X, away.Z) * (push / PUSH_SECONDS)
	lv.MaxForce = 1e6
	lv.Parent = root
	task.delay(PUSH_SECONDS, function()
		lv:Destroy()
		att:Destroy()
	end)
end

local function swingMelee(player: Player, weapon: string, def: any, dir: Vector3)
	task.delay(def.ContactTime or 0, function()
		local humanoid, head = aliveParts(player)
		if not humanoid or not head or heldWeapon(player) ~= weapon then
			return
		end
		local look = dir.Unit
		local maxTargets = def.MaxTargets or 1
		local tally: Tally = { hit = false, weak = false, kill = false }
		local struck: { [Model]: boolean } = {}
		local count = 0
		refreshFilter()
		local result = workspace:Raycast(head.Position, look * def.Range, rayParams)
		local enemy = result and enemyOf(result.Instance)
		if result and enemy then
			struck[enemy] = true
			count += 1
			damage(player, enemy, result.Instance, def.Damage, tally)
		end
		if count < maxTargets then
			overlap.FilterDescendantsInstances = { Enemies.Folder }
			local center = head.Position + look * (def.Range * 0.6)
			local candidates: { { model: Model, part: BasePart, d: number } } = {}
			for _, part in workspace:GetPartBoundsInRadius(center, def.Radius or 2.5, overlap) do
				local m = enemyOf(part)
				local offset = part.Position - head.Position
				if m and not struck[m] and Enemies.IsAlive(m) and offset.Magnitude <= def.Range + 1 and offset.Unit:Dot(look) > 0.3 then
					table.insert(candidates, { model = m, part = part, d = offset.Magnitude })
				end
			end
			table.sort(candidates, function(a, b)
				return a.d < b.d
			end)
			for _, c in candidates do
				if count >= maxTargets then
					break
				end
				if not struck[c.model] then
					struck[c.model] = true
					count += 1
					damage(player, c.model, c.part, def.Damage, tally)
				end
			end
		end
		if def.Knockback then
			for m in struck do
				knockback(m, head.Position, def.Knockback)
			end
		end
		report(player, tally)
		Noise.Emit(head.Position, def.NoiseRadius or 10, "Melee")
	end)
end

weaponFire.OnServerEvent:Connect(function(player: Player, origin: unknown, dir: unknown, aiming: unknown)
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or not finite(origin) or not finite(dir) then
		return
	end
	if dir.Magnitude < 0.5 or dir.Magnitude > 1.5 or player:GetAttribute("InRun") ~= true then
		return
	end
	local humanoid, head = aliveParts(player)
	local weapon, def = heldWeapon(player)
	if not humanoid or not head or not weapon or not def then
		return
	end
	if reloading(player) then
		if not def.ReloadPerShell then
			return
		end
		player:SetAttribute("ReloadUntil", nil) -- escopeta: disparar interrumpe la recarga cartucho a cartucho
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < def.FireInterval * CADENCE_TOLERANCE then
		return
	end
	lastShot[player] = now
	if def.Melee then
		swingMelee(player, weapon, def, dir)
	else
		fireGun(player, head, weapon, def, origin, dir, aiming == true)
	end
end)

-- Recarga: todo el cargador de una vez, o un cartucho cada ReloadSeconds hasta llenarlo (ReloadPerShell).
local function reloadStep(player: Player, weapon: string, def: any)
	local untilT = workspace:GetServerTimeNow() + def.ReloadSeconds
	player:SetAttribute("ReloadUntil", untilT)
	task.delay(def.ReloadSeconds, function()
		if player:GetAttribute("ReloadUntil") ~= untilT then
			return -- cancelada
		end
		player:SetAttribute("ReloadUntil", nil)
		if heldWeapon(player) ~= weapon or not aliveParts(player) then
			return
		end
		local m, r = Weapons.Mag(player, weapon), Weapons.Reserve(player, weapon)
		local take = math.min(if def.ReloadPerShell then 1 else def.MagSize - m, def.MagSize - m, r)
		Weapons.SetAmmo(player, weapon, m + take, r - take)
		if def.ReloadPerShell and m + take < def.MagSize and r - take > 0 then
			reloadStep(player, weapon, def)
		end
	end)
end

weaponReload.OnServerEvent:Connect(function(player: Player)
	local humanoid = aliveParts(player)
	local weapon, def = heldWeapon(player)
	if not humanoid or not weapon or not def or def.Melee or reloading(player) then
		return
	end
	local mag, reserve = Weapons.Mag(player, weapon), Weapons.Reserve(player, weapon)
	if mag >= def.MagSize or reserve <= 0 then
		return
	end
	reloadStep(player, weapon, def)
end)

-- Cambiar de objeto o morir cancela la recarga.
Inventory.HeldChanged:Connect(function(player: Player)
	player:SetAttribute("ReloadUntil", nil)
end)

Players.PlayerRemoving:Connect(function(p)
	lastShot[p] = nil
end)
