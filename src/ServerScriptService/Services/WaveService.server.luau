--!strict
-- Oleadas (GDD §3 «Oleadas y dificultad», Config.Waves, T13). Primer prototipo con el zombi básico.
--   * Director: al empezar un nivel espera FirstDelay; cada oleada tiene un tamaño según oleada, jugadores y profundidad. Los
--     zombis aparecen de uno en uno (SpawnEvery) sin pasar de MaxActive vivos. Cuando no queda ninguno (o pasa MaxWaveSeconds)
--     hay un respiro de Calm segundos y empieza la siguiente.
--   * Aparición: marcadores CreatureSpawn / PatrolN / TreasureSpawn del mapa, entre MinSpawnDistance y MaxSpawnDistance del
--     jugador más cercano, fuera de la vista de todos y nunca en el ascensor.
--   * IA (10 Hz): persigue al jugador vivo más cercano que no esté en el ascensor ni escondido (PathfindingService si no lo ve,
--     directo si lo ve); a AttackRange golpea (clip Attack, daño en el marcador Contact si sigue a HitRange). Sin objetivo
--     (todos en la cabina) se alejan del ascensor.
-- Estado para el HUD en atributos de Workspace: WaveNumber, WaveLeft (zombis que faltan por eliminar), WaveCalmUntil.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Enemies = require(script.Parent:WaitForChild("Enemies"))
local SafeZone = require(script.Parent:WaitForChild("SafeZone"))

local playerHit = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerHit") :: RemoteEvent
local W = Config.Waves
local Z = W.Zombie
local rng = Random.new()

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
	local list: { Instance } = { Enemies.Folder }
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

local function attack(b: Brain, t: Target, mySession: number)
	b.attacking = true
	b.nextAttack = os.clock() + Z.AttackCooldown
	b.humanoid:MoveTo(b.root.Position)
	b.model:SetAttribute("Anim", "Attack")
	b.model:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	-- Mirar al objetivo.
	local flat = Vector3.new(t.root.Position.X, b.root.Position.Y, t.root.Position.Z)
	if (flat - b.root.Position).Magnitude > 0.1 then
		b.root.CFrame = CFrame.lookAt(b.root.Position, flat)
	end
	task.delay(Z.ContactTime, function()
		if session ~= mySession or not Enemies.IsAlive(b.model) then
			return
		end
		if t.humanoid.Health > 0 and (t.root.Position - b.root.Position).Magnitude <= Z.HitRange and huntable(t) then
			t.player:SetAttribute("DeathCause", "Zombie")
			t.humanoid:TakeDamage(Z.Damage)
			playerHit:FireClient(t.player, Z.Damage)
		end
		task.wait(0.45)
		b.attacking = false
	end)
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
	if best then
		b.wanderTo = nil
		b.humanoid.WalkSpeed = Z.ChaseSpeed
		if bestD <= Z.AttackRange and now >= b.nextAttack and math.abs(best.root.Position.Y - pos.Y) < 4 then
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
		b.humanoid.WalkSpeed = Z.WalkSpeed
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
	brains[model] = {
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

-- ===== Director =====
local function waveSize(run: Runs.Run, wave: number): number
	local players = #targets(run)
	return W.BaseCount + (wave - 1) * W.PerWave + math.max(players - 1, 0) * W.PerExtraPlayer + (depthOf(run) - 1) * W.PerLevel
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
		for _, p in targets(run) do
			p.player:SetAttribute("HudNotice", string.format("OLEADA %d|%f", wave, os.clock()))
		end
		print(string.format("[Waves] oleada %d: %d zombis (nivel %d)", wave, total, depthOf(run)))
		local function remaining(): number
			local alive = 0
			for _, m in waveEnemies do
				if Enemies.IsAlive(m) then
					alive += 1
				end
			end
			return alive + (total - spawned)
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
					local m = Enemies.Spawn(Z.Template, p, { Health = Z.Health, WalkSpeed = Z.WalkSpeed })
					if m then
						spawned += 1
						table.insert(waveEnemies, m)
						register(m)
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
	Enemies.Clear()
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
			table.insert(info, string.format("%s hp=%d anim=%s", tostring(m.PrimaryPart and m.PrimaryPart.Position), h.Health, tostring(m:GetAttribute("Anim"))))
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
