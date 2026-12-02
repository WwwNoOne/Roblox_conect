--!strict
-- Oleadas (GDD §3 «Oleadas y dificultad», Config.Waves, T13) con el bestiario de Codex (docs/bestiario.md): cada mapa tiene su
-- grupo de enemigos (Waves.Pools) y cada tipo sus estadísticas y su habilidad (Waves.Enemies).
--   * Director: al empezar un nivel espera FirstDelay; cada oleada tiene un tamaño según oleada, jugadores y profundidad. Los
--     zombis aparecen de uno en uno (SpawnEvery) sin pasar de MaxActive vivos. Cuando no queda ninguno (o pasa MaxWaveSeconds)
--     hay un respiro de Calm segundos y empieza la siguiente.
--   * Aparición: marcadores CreatureSpawn / PatrolN / TreasureSpawn del mapa, entre MinSpawnDistance y MaxSpawnDistance del
--     jugador más cercano, fuera de la vista de todos y nunca en el ascensor.
--   * IA (10 Hz): persigue al jugador vivo más cercano que no esté en el ascensor ni escondido (PathfindingService si no lo ve,
--     directo si lo ve); a AttackRange golpea (clip Attack, daño en el marcador Contact si sigue a HitRange). Sin objetivo
--     (todos en la cabina) se alejan del ascensor.
--   * Habilidades (Special): el enemigo se para, marca en el suelo el área (círculo o franja, Workspace.EnemyFx) y el efecto se
--     resuelve en el marcador Release del clip con las posiciones del servidor. Morir o cambiar de piso lo cancela.
-- Estado para el HUD en atributos de Workspace: WaveNumber, WaveLeft (zombis que faltan por eliminar), WaveCalmUntil.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Enemies = require(script.Parent:WaitForChild("Enemies"))
local SafeZone = require(script.Parent:WaitForChild("SafeZone"))

local playerHit = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerHit") :: RemoteEvent
local W = Config.Waves
local Z = W.Zombie
local Defs = W.Enemies :: any
local rng = Random.new()

local fxFolder = require(script.Parent:WaitForChild("EnemyFx")).Folder -- avisos en el suelo (compartido con BossService)

-- ===== Estado del nivel =====
local activeRun: string? = nil
local session = 0 -- cambia con cada nivel: corta los bucles del anterior
local spawnPoints: { Vector3 } = {}

local function setHud(number: number?, left: number?, calmUntil: number?)
	workspace:SetAttribute("WaveNumber", number)
	workspace:SetAttribute("WaveLeft", left)
	workspace:SetAttribute("WaveCalmUntil", calmUntil)
end

local function currentMap(): Instance?
	local run = activeRun and Runs.Get(activeRun)
	if not run then
		return nil
	end
	local stage = Config.Run.Stages[run.zone]
	local maps = workspace:FindFirstChild("Maps")
	return stage and maps and maps:FindFirstChild(stage.Map)
end

local function collectSpawnPoints(map: Instance): { Vector3 }
	local points: { Vector3 } = {}
	for _, d in map:GetDescendants() do
		if d:IsA("Attachment") and (d.Name == "CreatureSpawn" or d.Name:match("^Patrol%d+$") or d.Name == "TreasureSpawn") then
			table.insert(points, d.WorldPosition)
		elseif d:IsA("BasePart") and (d.Name == "CreatureSpawn" or d.Name:match("^Patrol%d+$")) then
			table.insert(points, d.Position)
		end
	end
	return points
end

-- Nivel de profundidad (1 = primer nivel jugable) para el escalado.
local function depthOf(run: Runs.Run): number
	local n = 0
	for i = 1, math.min(run.zone, #Config.Run.Stages) do
		if Config.Run.Stages[i].Kind == "Level" then
			n += 1
		end
	end
	return math.max(n, 1)
end

-- ===== Jugadores =====
type Target = { player: Player, root: BasePart, humanoid: Humanoid }

local function targets(run: Runs.Run): { Target }
	local out: { Target } = {}
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		local character = p and p.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if p and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			table.insert(out, { player = p, root = root, humanoid = humanoid })
		end
	end
	return out
end

local function huntable(t: Target): boolean
	return not SafeZone.IsPlayerSafe(t.root.Position) and t.player:GetAttribute("Retained") == nil
end

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

local function refreshSightFilter()
	local list: { Instance } = { Enemies.Folder, fxFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local loot = workspace:FindFirstChild("RunLoot")
	if loot then
		table.insert(list, loot)
	end
	sightParams.FilterDescendantsInstances = list
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, sightParams) == nil
end

-- ===== Aparición =====
local function pickSpawn(run: Runs.Run): Vector3?
	local ts = targets(run)
	if #ts == 0 then
		return nil
	end
	refreshSightFilter()
	local candidates: { Vector3 } = {}
	for _, p in spawnPoints do
		if not SafeZone.BarsMonster(p) then
			local nearest = math.huge
			local seen = false
			for _, t in ts do
				local d = (t.root.Position - p).Magnitude
				nearest = math.min(nearest, d)
				if d < W.MaxSpawnDistance and clearLine(t.root.Position + Vector3.new(0, 1.5, 0), p + Vector3.new(0, 3, 0)) then
					seen = true
					break
				end
			end
			if not seen and nearest >= W.MinSpawnDistance and nearest <= W.MaxSpawnDistance then
				table.insert(candidates, p)
			end
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[rng:NextInteger(1, #candidates)]
end

-- ===== IA =====
type Brain = {
	name: string,
	def: any,
	timing: Enemies.Timing,
	nextSpecial: number,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	path: { Vector3 },
	pathIndex: number,
	nextRepath: number,
	nextAttack: number,
	attacking: boolean,
	computing: boolean, -- ComputeAsync en curso (cede): no se piensa otra vez a la vez
	wanderTo: Vector3?,
}
local brains: { [Model]: Brain } = {}

local function setAnim(b: Brain, anim: string)
	if b.model:GetAttribute("Anim") ~= anim then
		b.model:SetAttribute("Anim", anim)
		b.model:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	end
end

local function computePath(from: Vector3, to: Vector3): { Vector3 }?
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5.5,
		AgentCanJump = false,
		AgentCanClimb = false,
		WaypointSpacing = 6,
	})
	local ok = pcall(function()
		path:ComputeAsync(from, to)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local out: { Vector3 } = {}
	for i, wp in path:GetWaypoints() do
		if i > 1 then
			if SafeZone.BarsMonster(wp.Position) then
				break -- nunca dentro del ascensor
			end
			table.insert(out, wp.Position)
		end
	end
	return out
end

-- Daño a un jugador (golpe o habilidad). push: velocidad de empujón (la aplica su cliente).
local function hurt(t: Target, damage: number, cause: string, push: Vector3?)
	if damage <= 0 and not push then
		return
	end
	t.player:SetAttribute("DeathCause", cause)
	if damage > 0 then
		-- Config.PlayerDamage: escala y tope por golpe (menos del 2 % de la vida).
		damage = math.min(damage * Config.PlayerDamage.Scale, t.humanoid.MaxHealth * Config.PlayerDamage.MaxFraction)
		t.humanoid:TakeDamage(damage)
	end
	playerHit:FireClient(t.player, damage, push)
end

local function attack(b: Brain, t: Target, mySession: number)
	local def = b.def
	b.attacking = true
	b.nextAttack = os.clock() + def.AttackCooldown
	b.humanoid:MoveTo(b.root.Position)
	b.model:SetAttribute("Anim", "Attack")
	b.model:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	-- Mirar al objetivo.
	local flat = Vector3.new(t.root.Position.X, b.root.Position.Y, t.root.Position.Z)
	if (flat - b.root.Position).Magnitude > 0.1 then
		b.root.CFrame = CFrame.lookAt(b.root.Position, flat)
	end
	task.delay(b.timing.contact, function()
		if session ~= mySession or not Enemies.IsAlive(b.model) then
			b.attacking = false
			return
		end
		if t.humanoid.Health > 0 and (t.root.Position - b.root.Position).Magnitude <= def.HitRange and huntable(t) then
			hurt(t, def.Damage, b.name, nil)
		end
		task.wait(math.max(b.timing.attackLength - b.timing.contact, 0.3))
		b.attacking = false
	end)
end

-- ===== Habilidades =====
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function groundY(pos: Vector3): number
	groundParams.FilterDescendantsInstances = sightParams.FilterDescendantsInstances
	local hit = workspace:Raycast(pos, Vector3.new(0, -12, 0), groundParams)
	return if hit then hit.Position.Y else pos.Y - 3
end

-- Marca en el suelo (círculo de radio r o franja width × length delante de `cf`) que se intensifica hasta el efecto.
local function telegraph(sp: any, cf: CFrame, length: number, windup: number): BasePart
	local part = Instance.new("Part")
	part.Name = "Aviso"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = sp.Color or Color3.fromRGB(255, 80, 60)
	part.Transparency = 0.85
	local y = groundY(cf.Position) + 0.06
	local flat = CFrame.new(cf.Position.X, y, cf.Position.Z) * cf.Rotation
	if sp.Kind == "Radius" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.1, sp.Radius * 2, sp.Radius * 2)
		part.CFrame = CFrame.new(flat.Position) * CFrame.Angles(0, 0, math.rad(90))
	else
		part.Size = Vector3.new(sp.Width, 0.1, length)
		part.CFrame = flat * CFrame.new(0, 0, -length / 2)
	end
	part.Parent = fxFolder
	TweenService:Create(part, TweenInfo.new(math.max(windup, 0.05), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 0.45 }):Play()
	return part
end

local function fadeOut(part: BasePart, seconds: number)
	part.Transparency = 0.15
	local tw = TweenService:Create(part, TweenInfo.new(seconds), { Transparency = 1 })
	tw.Completed:Once(function()
		part:Destroy()
	end)
	tw:Play()
end

-- ¿Está t dentro del área? (cf = enemigo mirando al frente al empezar; length = largo efectivo de la franja)
local function inArea(sp: any, cf: CFrame, length: number, t: Target): boolean
	local rel = cf:PointToObjectSpace(t.root.Position)
	if math.abs(rel.Y) > 7 then
		return false
	end
	if sp.Kind == "Radius" then
		return Vector2.new(rel.X, rel.Z).Magnitude <= sp.Radius
	end
	return rel.Z <= 0 and -rel.Z <= length and math.abs(rel.X) <= sp.Width / 2 + 1
end

local spawnEnemy: (name: string, position: Vector3, run: Runs.Run) -> Model?
local waveList: { Model }? = nil -- enemigos de la oleada en curso (los refuerzos se suman)

local function summon(b: Brain, sp: any, run: Runs.Run)
	local made = 0
	for i = 1, sp.Count or 1 do
		if #Enemies.Alive() >= W.MaxActive then
			break
		end
		local a = (i / (sp.Count or 1)) * math.pi * 2
		local p = b.root.Position + Vector3.new(math.cos(a) * 5, 0, math.sin(a) * 5)
		if not SafeZone.BarsMonster(p) and clearLine(b.root.Position, p) then
			local m = spawnEnemy(sp.Type, Vector3.new(p.X, groundY(p), p.Z), run)
			if m then
				made += 1
				if waveList then
					table.insert(waveList, m)
				end
			end
		end
	end
	return made
end

local function special(b: Brain, t: Target, run: Runs.Run, mySession: number)
	local sp = b.def.Special
	local timing = b.timing
	local release = timing.release or 0.8
	b.attacking = true
	b.nextSpecial = os.clock() + (sp.Cooldown or 8)
	b.humanoid:MoveTo(b.root.Position)
	local flat = Vector3.new(t.root.Position.X, b.root.Position.Y, t.root.Position.Z)
	if (flat - b.root.Position).Magnitude > 0.1 then
		b.root.CFrame = CFrame.lookAt(b.root.Position, flat)
	end
	setAnim(b, "Special")
	b.model:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	local cf = b.root.CFrame
	local length = sp.Length or 0
	if sp.Kind == "Strip" and sp.StopAtCover then
		local hit = workspace:Raycast(cf.Position, cf.LookVector * length, sightParams)
		if hit then
			length = hit.Distance
		end
	end
	local marker = if sp.Kind ~= "Summon" then telegraph(sp, cf, length, release) else nil
	local hpStart = b.humanoid.Health
	task.delay(release, function()
		local alive = session == mySession and Enemies.IsAlive(b.model)
		local interrupted = sp.Interrupt and hpStart - b.humanoid.Health >= sp.Interrupt
		if not alive or interrupted then
			if marker then
				marker:Destroy()
			end
			if alive then
				setAnim(b, "Idle")
				task.wait(0.4)
			end
			b.attacking = false
			return
		end
		if sp.Kind == "Summon" then
			summon(b, sp, run)
		else
			for _, target in targets(run) do
				if huntable(target) and inArea(sp, cf, length, target) and (not sp.Sight or clearLine(cf.Position, target.root.Position)) then
					local push: Vector3? = nil
					if sp.Push then
						local away = (target.root.Position - cf.Position) * Vector3.new(1, 0, 1)
						push = (if away.Magnitude > 0.1 then away.Unit else cf.LookVector) * sp.Push
					end
					hurt(target, sp.Damage or 0, b.name, push)
					if sp.Slow then
						target.player:SetAttribute("SlowFactor", sp.Slow[1])
						target.player:SetAttribute("SlowUntil", workspace:GetServerTimeNow() + sp.Slow[2])
					end
				end
			end
		end
		if marker then
			local linger = sp.Linger
			if linger then
				-- Suelo dañino: tic de daño mientras dura.
				marker.Transparency = 0.35
				local t0 = os.clock()
				task.spawn(function()
					while os.clock() - t0 < linger.Seconds and session == mySession do
						for _, target in targets(run) do
							if huntable(target) and inArea(sp, cf, length, target) then
								hurt(target, linger.Damage, b.name, nil)
							end
						end
						task.wait(linger.Tick)
					end
					fadeOut(marker, 0.5)
				end)
			else
				fadeOut(marker, 0.45)
			end
		end
		if sp.SelfDestruct then
			b.model:SetAttribute("NoLoot", true)
			b.humanoid.Health = 0
			return
		end
		task.wait(math.max((timing.specialLength or release) - release, 0.2))
		b.attacking = false
	end)
end

-- ¿Le está mirando alguien? (acechador: se frena cuando le ven)
local function watched(b: Brain, ts: { Target }, angle: number): boolean
	local cosA = math.cos(math.rad(angle))
	for _, t in ts do
		local to = b.root.Position - t.root.Position
		if to.Magnitude < 120 and to.Magnitude > 0.1 then
			local look = t.root.CFrame.LookVector
			if look:Dot(to.Unit) >= cosA and clearLine(t.root.Position + Vector3.new(0, 1.5, 0), b.root.Position + Vector3.new(0, 1, 0)) then
				return true
			end
		end
	end
	return false
end

local function think(b: Brain, run: Runs.Run, ts: { Target }, mySession: number)
	if b.attacking or b.computing then
		return
	end
	-- Tambaleo por un golpe con empuje (bate, WeaponService): no persigue mientras dura.
	local stagger = b.model:GetAttribute("StaggerUntil")
	if type(stagger) == "number" and workspace:GetServerTimeNow() < stagger then
		return
	end
	local pos = b.root.Position
	-- Objetivo: el más cercano que se puede cazar.
	local best: Target? = nil
	local bestD = math.huge
	for _, t in ts do
		if huntable(t) then
			local d = (t.root.Position - pos).Magnitude
			if d < bestD then
				best, bestD = t, d
			end
		end
	end
	local now = os.clock()
	local def = b.def
	if best then
		b.wanderTo = nil
		local speed = def.ChaseSpeed
		if def.Stalker and watched(b, ts, def.Stalker.Angle) then
			speed *= def.Stalker.WatchedFactor
		end
		b.humanoid.WalkSpeed = speed
		local sp = def.Special
		if sp and now >= b.nextSpecial and bestD >= sp.Trigger[1] and bestD <= sp.Trigger[2] and math.abs(best.root.Position.Y - pos.Y) < 5
			and (not sp.Sight or clearLine(pos + Vector3.new(0, 1, 0), best.root.Position)) then
			special(b, best, run, mySession)
			return
		end
		-- A distancia (Ranged): dentro de su franja y viéndote se queda quieto apuntando; solo pega si te le echas encima.
		if sp and def.Ranged and bestD > sp.Trigger[1] and bestD <= sp.Trigger[2] * 0.85 and clearLine(pos + Vector3.new(0, 1, 0), best.root.Position) then
			b.path = {}
			b.humanoid:MoveTo(pos)
			local flat = Vector3.new(best.root.Position.X, pos.Y, best.root.Position.Z)
			if (flat - pos).Magnitude > 0.1 then
				b.root.CFrame = CFrame.lookAt(pos, flat)
			end
			setAnim(b, "Idle")
			return
		end
		if bestD <= def.AttackRange and now >= b.nextAttack and math.abs(best.root.Position.Y - pos.Y) < 4 then
			attack(b, best, mySession)
			return
		end
		setAnim(b, "Run")
		local goal = best.root.Position
		if math.abs(goal.Y - pos.Y) < 4 and clearLine(pos + Vector3.new(0, 1, 0), goal) then
			b.path = {}
			b.humanoid:MoveTo(goal)
			return
		end
		if now >= b.nextRepath or b.pathIndex > #b.path then
			b.nextRepath = now + Z.RepathEvery
			b.computing = true
			-- A los pies del jugador (la raíz va ~3 studs por encima del suelo; en el aire no hay ruta).
			local found = computePath(pos, goal - Vector3.new(0, 3, 0))
			b.computing = false
			b.path = found or {}
			b.pathIndex = 1
			if not found then
				b.humanoid:MoveTo(goal) -- sin ruta: directo
				return
			end
			b.pathIndex = 1
		end
	else
		-- Nadie a quien cazar: alejarse del ascensor y deambular.
		b.humanoid.WalkSpeed = def.WalkSpeed
		if not b.wanderTo or (b.wanderTo - pos).Magnitude < 4 or now >= b.nextRepath + 8 then
			local far: Vector3? = nil
			for _ = 1, 12 do
				local p = spawnPoints[rng:NextInteger(1, math.max(#spawnPoints, 1))]
				if p and not SafeZone.BarsMonster(p) and (p - pos).Magnitude < 80 then
					local elevatorNear = Runs.IsPositionInside(p)
					if not elevatorNear then
						far = p
						break
					end
				end
			end
			b.wanderTo = far
			b.nextRepath = now
			b.computing = true
			b.path = if far then computePath(pos, far) or {} else {}
			b.computing = false
			b.pathIndex = 1
		end
		setAnim(b, if #b.path > 0 then "Walk" else "Idle")
	end
	-- Seguir la ruta.
	local wp = b.path[b.pathIndex]
	while wp and (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 2.5 do
		b.pathIndex += 1
		wp = b.path[b.pathIndex]
	end
	if wp then
		b.humanoid:MoveTo(wp)
	elseif not best then
		b.humanoid:MoveTo(pos)
	end
end

local function register(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local name = tostring(model:GetAttribute("Enemy"))
	brains[model] = {
		name = name,
		def = Defs[name] or Z,
		timing = Enemies.Timing(name),
		nextSpecial = os.clock() + rng:NextNumber(0.5, 2),
		model = model,
		humanoid = humanoid,
		root = model.PrimaryPart :: BasePart,
		path = {},
		pathIndex = 1,
		nextRepath = 0,
		nextAttack = 0,
		attacking = false,
		computing = false,
		wanderTo = nil,
	}
	model.AncestryChanged:Connect(function()
		if not model.Parent then
			brains[model] = nil
		end
	end)
	humanoid.Died:Connect(function()
		brains[model] = nil
	end)
end

spawnEnemy = function(name: string, position: Vector3, run: Runs.Run): Model?
	local def = Defs[name] or Z
	local health = math.floor(def.Health * (1 + (depthOf(run) - 1) * (W.HealthPerLevel or 0)) + 0.5)
	local m = Enemies.Spawn(name, position, { Health = health, WalkSpeed = def.WalkSpeed })
	if m then
		register(m)
	end
	return m
end

-- Tipo para la siguiente aparición según el mapa (peso, oleada mínima y tope de vivos por tipo).
local function pickType(run: Runs.Run, wave: number): string
	local stage = Config.Run.Stages[run.zone]
	local pool = stage and (W.Pools :: any)[stage.Map]
	if not pool then
		return Z.Template
	end
	local alive: { [string]: number } = {}
	for _, m in Enemies.Alive() do
		local n = m:GetAttribute("Enemy")
		if type(n) == "string" then
			alive[n] = (alive[n] or 0) + 1
		end
	end
	local total = 0
	local options: { { name: string, weight: number } } = {}
	for _, e in pool do
		if wave >= (e.MinWave or 1) and (alive[e.Type] or 0) < (e.MaxAlive or math.huge) then
			table.insert(options, { name = e.Type, weight = e.Weight })
			total += e.Weight
		end
	end
	if total <= 0 then
		return pool[1].Type
	end
	local r = rng:NextNumber() * total
	for _, o in options do
		r -= o.weight
		if r <= 0 then
			return o.name
		end
	end
	return options[#options].name
end

-- ===== Director =====
local function waveSize(run: Runs.Run, wave: number): number
	local players = #targets(run)
	local base = W.BaseCount + (wave - 1) * W.PerWave + math.max(players - 1, 0) * W.PerExtraPlayer + (depthOf(run) - 1) * W.PerLevel
	local stage = (Config.Run.Stages :: any)[run.zone]
	local scale = (W.CountMultiplier or 1) * (if stage and stage.WaveScale then stage.WaveScale else 1)
	return math.max(math.floor(base * scale + 0.5), 1)
end

local forceNext = false

local function runDirector(code: string, mySession: number)
	local function live(): Runs.Run?
		local run = Runs.Get(code)
		if session ~= mySession or not run or run.ended or run.state ~= "Level" then
			return nil
		end
		return run
	end
	setHud(nil, nil, workspace:GetServerTimeNow() + W.FirstDelay)
	local t0 = os.clock()
	while os.clock() - t0 < W.FirstDelay and not forceNext do
		task.wait(0.25)
		if not live() then
			return
		end
	end
	local wave = 0
	while live() do
		forceNext = false
		wave += 1
		local run = live() :: Runs.Run
		local total = waveSize(run, wave)
		local spawned, failed = 0, 0
		local started = os.clock()
		local waveEnemies: { Model } = {}
		waveList = waveEnemies
		print(string.format("[Waves] oleada %d: %d enemigos (nivel %d)", wave, total, depthOf(run)))
		local function remaining(): number
			local alive = 0
			for _, m in waveEnemies do
				if Enemies.IsAlive(m) then
					alive += 1
				end
			end
			return alive + math.max(total - spawned, 0)
		end
		while live() do
			local left = remaining()
			setHud(wave, left, nil)
			if left <= 0 or os.clock() - started > W.MaxWaveSeconds or forceNext then
				break
			end
			if spawned < total and #Enemies.Alive() < W.MaxActive then
				local p = pickSpawn(live() :: Runs.Run)
				if p then
					local m = spawnEnemy(pickType(live() :: Runs.Run, wave), p, live() :: Runs.Run)
					if m then
						spawned += 1
						table.insert(waveEnemies, m)
					else
						break -- sin plantilla
					end
				else
					failed += 1
				end
				task.wait(W.SpawnEvery)
			else
				task.wait(0.5)
			end
		end
		if not live() then
			return
		end
		if failed > 0 then
			print(string.format("[Waves] oleada %d: %d intentos sin punto de aparición válido", wave, failed))
		end
		local calmUntil = workspace:GetServerTimeNow() + W.Calm
		setHud(wave, 0, calmUntil)
		local c0 = os.clock()
		while os.clock() - c0 < W.Calm and not forceNext do
			task.wait(0.25)
			if not live() then
				return
			end
		end
	end
end

local function stop()
	session += 1
	activeRun = nil
	waveList = nil
	Enemies.Clear()
	fxFolder:ClearAllChildren()
	table.clear(brains)
	setHud(nil, nil, nil)
end

Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	if state == "Level" then
		if not W.Enabled then
			return
		end
		stop()
		activeRun = code
		local mySession = session
		task.delay(0.5, function() -- tras cargar el mapa y los objetivos
			if session ~= mySession then
				return
			end
			local map = currentMap()
			spawnPoints = if map then collectSpawnPoints(map) else {}
			print(string.format("[Waves] %d puntos de aparición", #spawnPoints))
			runDirector(code, mySession)
		end)
	elseif code == activeRun then
		stop()
	end
end)

Runs.Ended:Connect(function(code: string)
	if code == activeRun then
		stop()
	end
end)

-- IA a 10 Hz.
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	local run = activeRun and Runs.Get(activeRun)
	if not run or run.state ~= "Level" then
		return
	end
	refreshSightFilter()
	local ts = targets(run)
	local mySession = session
	for _, b in brains do
		if b.humanoid.Health > 0 then
			task.spawn(think, b, run, ts, mySession) -- ComputeAsync cede
		end
	end
end)

-- Gancho de pruebas (Studio): forzar la siguiente oleada.
if RunService:IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "AdminWaves"
	hook.Parent = game:GetService("ServerStorage")
	hook.OnInvoke = function(action: string, arg: any)
		if action == "Next" then
			forceNext = true
		elseif action == "KillAll" then
			for _, m in Enemies.Alive() do
				Enemies.Damage(m, 1e6, nil)
			end
		elseif action == "Spawn" then
			-- arg = { type, position }: aparece ese enemigo allí (pruebas del bestiario)
			local run = activeRun and Runs.Get(activeRun)
			if run and type(arg) == "table" then
				spawnEnemy(arg[1], arg[2], run)
			end
		elseif action == "Damage" then
			for _, m in Enemies.Alive() do
				Enemies.Damage(m, arg or 30, nil)
				break
			end
		end
		local alive = Enemies.Alive()
		local info = {}
		for _, m in alive do
			local h = m:FindFirstChildOfClass("Humanoid") :: Humanoid
			table.insert(info, string.format("%s %s hp=%d anim=%s", tostring(m:GetAttribute("Enemy")), tostring(m.PrimaryPart and m.PrimaryPart.Position), h.Health, tostring(m:GetAttribute("Anim"))))
		end
		return { wave = workspace:GetAttribute("WaveNumber"), left = workspace:GetAttribute("WaveLeft"), alive = #alive, list = info }
	end
end

-- La puerta del ascensor se cerró tras la palanca (Runs.DoorShut): los zombis que se colaron dentro mueren.
Runs.DoorShut:Connect(function(_code: string)
	for _, m in Enemies.Alive() do
		local root = m.PrimaryPart
		if root and Runs.IsPositionInside(root.Position) then
			local humanoid = m:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.Health = 0
			end
		end
	end
end)
