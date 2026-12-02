--!strict
-- Jefe del último piso (Config.Run.Stages[].Boss, Config.Bosses; docs/investigador_corrupto.md). Servidor autoritativo:
--   * Aparece en el marcador BossSpawn del mapa, dormido e invulnerable. Cuando alguien entra a AggroRadius de su punto de
--     aparición despierta (clip Intro) y empieza el combate. El objetivo «DERROTAR AL INVESTIGADOR» (run.bossNeeded) se cumple al
--     morir; con los generadores reparados empieza la alerta y la palanca del ascensor termina la partida (Runs).
--   * Se mueve por CFrame (raíz anclada) dentro de MoveRadius alrededor de su punto de aparición y gira hacia su objetivo.
--   * Tres ataques con aviso en el suelo (EnemyFx), resueltos en los marcadores del clip:
--       Barrido (Attack, Contact): franja delante, empuja. Golpe de ruptura (Special, Release): disco donde cae la garra.
--       Pulso (Pulse, Release): onda alrededor que la cobertura detiene. Entre Reveal y Close el núcleo queda expuesto (punto débil
--       ×2,5); si recibe StaggerDamage en ese tiempo, el jefe se aturde (clip Stagger).
--   * Al morir reproduce Defeat (las juntas no se rompen) y el cuerpo queda hasta que se deja el piso.
-- Estado para el HUD (BossHud): atributos del modelo Boss, Awake, Invulnerable y la vida del Humanoid.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local KeyframeClips = require(Shared:WaitForChild("KeyframeClips"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local Enemies = require(script.Parent:WaitForChild("Enemies"))
local SafeZone = require(script.Parent:WaitForChild("SafeZone"))
local EnemyFx = require(script.Parent:WaitForChild("EnemyFx"))

local playerHit = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerHit") :: RemoteEvent
local rng = Random.new()

type Target = { player: Player, root: BasePart, humanoid: Humanoid }
type Boss = {
	code: string,
	name: string,
	def: any,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	rootOffset: CFrame,
	home: CFrame,
	pivot: CFrame,
	clips: KeyframeClips.Clips,
	state: "Dormant" | "Intro" | "Fight" | "Dead",
	busy: boolean,
	moveTo: Vector3?,
	face: Vector3?,
	ready: { [string]: number },
	session: number,
}

local boss: Boss? = nil
local session = 0

-- ===== Utilidades =====
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

local function refreshSight()
	local list: { Instance } = { Enemies.Folder, EnemyFx.Folder }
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

local function targets(run: Runs.Run): { Target }
	local out: { Target } = {}
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		local character = p and p.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if p and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			if not SafeZone.IsPlayerSafe(root.Position) and p:GetAttribute("Retained") == nil then
				table.insert(out, { player = p, root = root, humanoid = humanoid })
			end
		end
	end
	return out
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function hurt(b: Boss, t: Target, damage: number, push: Vector3?)
	t.player:SetAttribute("DeathCause", b.name)
	-- Config.PlayerDamage: escala y tope por golpe (menos del 2 % de la vida).
	damage = math.min(damage * Config.PlayerDamage.Scale, t.humanoid.MaxHealth * Config.PlayerDamage.MaxFraction)
	t.humanoid:TakeDamage(damage)
	playerHit:FireClient(t.player, damage, push)
end

local function setAnim(b: Boss, anim: string, restart: boolean?)
	if restart or b.model:GetAttribute("Anim") ~= anim then
		b.model:SetAttribute("Anim", anim)
		b.model:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	end
end

local function marker(b: Boss, clip: string, name: string, fallback: number): number
	local c = b.clips[clip]
	return if c and c.markers[name] then c.markers[name] else fallback
end

local function clipLength(b: Boss, clip: string, fallback: number): number
	local c = b.clips[clip]
	return if c and c.length > 0 then c.length else fallback
end

local function alive(b: Boss): boolean
	return boss == b and b.session == session and b.humanoid.Health > 0 and b.model.Parent ~= nil
end

local function faceNow(b: Boss, at: Vector3)
	local dir = flat(at - b.pivot.Position)
	if dir.Magnitude > 0.1 then
		b.pivot = CFrame.lookAt(b.pivot.Position, b.pivot.Position + dir)
		b.root.CFrame = b.pivot * b.rootOffset
	end
end

-- Núcleo expuesto o cerrado: las piezas WeakPoint reciben disparos solo mientras está abierto.
local function setCore(b: Boss, open: boolean)
	b.model:SetAttribute("CoreOpen", open)
	for _, d in b.model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("HitZone") == "WeakPoint" and d.Transparency < 1 then
			d.CanQuery = open
		end
	end
end

-- ===== Ataques =====
local function sweep(b: Boss, t: Target, run: Runs.Run)
	local a = b.def.Sweep
	b.busy = true
	b.ready.Sweep = os.clock() + a.Cooldown
	faceNow(b, t.root.Position)
	setAnim(b, a.Clip, true)
	local contact = marker(b, a.Clip, "Contact", 0.96)
	local origin = b.pivot
	local fx = EnemyFx.Strip(origin, a.Width, a.Range, a.Color, contact)
	task.delay(contact, function()
		if not alive(b) then
			fx:Destroy()
			b.busy = false
			return
		end
		for _, target in targets(run) do
			local rel = origin:PointToObjectSpace(target.root.Position)
			if rel.Z <= 2 and -rel.Z <= a.Range + 2 and math.abs(rel.X) <= a.Width / 2 and math.abs(rel.Y) < 12 then
				hurt(b, target, a.Damage, origin.LookVector * a.Push)
			end
		end
		EnemyFx.FadeOut(fx, 0.4)
		task.wait(math.max(clipLength(b, a.Clip, 1.86) - contact, 0.2))
		b.busy = false
	end)
end

local function slam(b: Boss, t: Target, run: Runs.Run)
	local a = b.def.Slam
	b.busy = true
	b.ready.Slam = os.clock() + a.Cooldown
	faceNow(b, t.root.Position)
	setAnim(b, a.Clip, true)
	local release = marker(b, a.Clip, "Release", 1.17)
	local hit = (b.pivot * CFrame.new(a.ClawOffset)).Position
	local center = Vector3.new(hit.X, b.pivot.Position.Y, hit.Z)
	local fx = EnemyFx.Disc(center, a.Radius, a.Color, release)
	task.delay(release, function()
		if not alive(b) then
			fx:Destroy()
			b.busy = false
			return
		end
		for _, target in targets(run) do
			local d = flat(target.root.Position - center).Magnitude
			if d <= a.Radius and math.abs(target.root.Position.Y - center.Y) < 10 then
				hurt(b, target, a.Damage, nil)
			end
		end
		EnemyFx.FadeOut(fx, 0.5)
		task.wait(math.max(clipLength(b, a.Clip, 2.3) - release, 0.2))
		b.busy = false
	end)
end

local function pulse(b: Boss, run: Runs.Run)
	local a = b.def.Pulse
	b.busy = true
	b.ready.Pulse = os.clock() + a.Cooldown
	setAnim(b, a.Clip, true)
	local reveal = marker(b, a.Clip, "Reveal", 0.95)
	local release = marker(b, a.Clip, "Release", 1.63)
	local close = marker(b, a.Clip, "Close", 2.56)
	local length = clipLength(b, a.Clip, 2.77)
	local center = b.pivot.Position
	local fx = EnemyFx.Disc(center, a.Radius, a.Color, release)
	local hpAtReveal = b.humanoid.Health
	task.delay(reveal, function()
		if alive(b) then
			hpAtReveal = b.humanoid.Health
			setCore(b, true)
		end
	end)
	task.delay(release, function()
		if not alive(b) then
			fx:Destroy()
			return
		end
		refreshSight()
		local fxAtt = b.model:FindFirstChild("PulseFX", true)
		local from = if fxAtt and fxAtt:IsA("Attachment") then fxAtt.WorldPosition else center + Vector3.new(0, 12, 0)
		for _, target in targets(run) do
			local d = flat(target.root.Position - center).Magnitude
			if d <= a.Radius then
				-- Los parapetos de la arena paran la onda.
				local hit = workspace:Raycast(from, target.root.Position - from, sightParams)
				if not hit then
					hurt(b, target, a.Damage, nil)
				end
			end
		end
		EnemyFx.FadeOut(fx, 0.6)
	end)
	task.delay(close, function()
		if not alive(b) then
			b.busy = false
			return
		end
		setCore(b, false)
		local taken = hpAtReveal - b.humanoid.Health
		if taken >= a.StaggerDamage then
			-- Núcleo castigado: se aturde.
			setAnim(b, "Stagger", true)
			for _, p in Players:GetPlayers() do
				if table.find(run.members, p.UserId) then
					p:SetAttribute("HudNotice", "¡El Investigador se tambalea!|" .. tostring(os.clock()))
				end
			end
			task.wait(clipLength(b, "Stagger", 1.5) + 0.5)
		else
			task.wait(math.max(length - close, 0.2))
		end
		b.busy = false
	end)
end

-- ===== Cerebro =====
local function think(b: Boss, run: Runs.Run)
	if b.busy or b.state == "Dead" or b.state == "Intro" then
		return
	end
	refreshSight()
	local home = b.home.Position
	local def = b.def
	local ts = targets(run)
	if b.state == "Dormant" then
		for _, t in ts do
			if flat(t.root.Position - home).Magnitude <= def.AggroRadius then
				b.state = "Intro"
				b.model:SetAttribute("Awake", true)
				faceNow(b, t.root.Position)
				setAnim(b, "Intro", true)
				for _, p in Players:GetPlayers() do
					if table.find(run.members, p.UserId) then
						p:SetAttribute("HudNotice", "EL INVESTIGADOR DESPIERTA|" .. tostring(os.clock()))
					end
				end
				task.delay(clipLength(b, "Intro", 2.5), function()
					if alive(b) then
						b.model:SetAttribute("Invulnerable", nil)
						b.state = "Fight"
						b.ready.Pulse = os.clock() + 4
						setAnim(b, "Idle")
					end
				end)
				return
			end
		end
		return
	end
	-- Objetivo: el más cercano dentro de la zona de combate.
	local best: Target? = nil
	local bestD = math.huge
	for _, t in ts do
		local fromHome = flat(t.root.Position - home).Magnitude
		local d = flat(t.root.Position - b.pivot.Position).Magnitude
		if fromHome <= def.AggroRadius + 20 and d < bestD then
			best, bestD = t, d
		end
	end
	local now = os.clock()
	if not best then
		b.moveTo = home
		b.face = nil
		return
	end
	b.face = best.root.Position
	if now >= (b.ready.Pulse or 0) and bestD <= def.Pulse.Radius and rng:NextNumber() < 0.6 then
		b.moveTo = nil
		pulse(b, run)
	elseif bestD <= def.Sweep.Range and now >= (b.ready.Sweep or 0) then
		b.moveTo = nil
		sweep(b, best, run)
	elseif bestD <= def.Slam.MaxRange and bestD > 8 and now >= (b.ready.Slam or 0) then
		b.moveTo = nil
		slam(b, best, run)
	else
		b.moveTo = best.root.Position
	end
end

-- Movimiento (cada fotograma): hacia moveTo sin salir de MoveRadius y girando hacia el objetivo.
RunService.Heartbeat:Connect(function(dt)
	local b = boss
	if not b or not alive(b) or b.state ~= "Fight" then
		return
	end
	if b.busy then
		return
	end
	local def = b.def
	local pos = b.pivot.Position
	local moving = false
	local goal = b.moveTo
	if goal then
		local home = b.home.Position
		local offset = flat(goal - home)
		if offset.Magnitude > def.MoveRadius then
			offset = offset.Unit * def.MoveRadius
		end
		local clamped = Vector3.new(home.X + offset.X, pos.Y, home.Z + offset.Z)
		local delta = clamped - pos
		local stop = if b.face then def.Sweep.Range * 0.6 else 1
		local toTarget = if b.face then flat(b.face - pos).Magnitude else math.huge
		if delta.Magnitude > 0.5 and toTarget > stop then
			local step = math.min(delta.Magnitude, def.WalkSpeed * dt)
			pos += delta.Unit * step
			moving = true
		end
	end
	local look = b.pivot.LookVector
	local want = if b.face then flat(b.face - pos) elseif moving and goal then flat(goal - pos) else look
	if want.Magnitude > 0.1 then
		local current = math.atan2(-look.X, -look.Z)
		local target = math.atan2(-want.X, -want.Z)
		local diff = (target - current + math.pi) % (2 * math.pi) - math.pi
		local turn = math.clamp(diff, -def.TurnSpeed * dt, def.TurnSpeed * dt)
		b.pivot = CFrame.new(pos) * CFrame.Angles(0, current + turn, 0)
	else
		b.pivot = CFrame.new(pos) * b.pivot.Rotation
	end
	b.root.CFrame = b.pivot * b.rootOffset
	setAnim(b, if moving then "Walk" else "Idle")
end)

-- ===== Ciclo del piso =====
local function despawn()
	session += 1
	boss = nil
end

local function spawnBoss(code: string)
	local run = Runs.Get(code)
	local stage = run and (Config.Run.Stages :: any)[run.zone]
	local name = stage and stage.Boss
	local def = name and (Config.Bosses :: any)[name]
	if not run or not name or not def then
		return
	end
	local maps = workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(stage.Map)
	local spawnAtt = map and map:FindFirstChild("BossSpawn", true)
	local home = if spawnAtt and spawnAtt:IsA("Attachment") then spawnAtt.WorldCFrame else nil
	if not home then
		warn("[Boss] el mapa " .. tostring(stage.Map) .. " no tiene BossSpawn")
		return
	end
	home = CFrame.new(home.Position) * CFrame.Angles(0, math.atan2(-home.LookVector.X, -home.LookVector.Z), 0)
	local health = math.floor(def.Health * (1 + math.max(#run.members - 1, 0) * def.HealthPerExtraPlayer))
	local model = Enemies.SpawnBoss(name, home, health)
	if not model then
		return
	end
	model:SetAttribute("Invulnerable", true)
	model:SetAttribute("BossName", def.Name)
	local root = model.PrimaryPart :: BasePart
	local clipsFolder = ReplicatedStorage:FindFirstChild("EnemyClips")
	local folder = clipsFolder and clipsFolder:FindFirstChild(name)
	local b: Boss = {
		code = code,
		name = name,
		def = def,
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = root,
		rootOffset = home:ToObjectSpace(root.CFrame),
		home = home,
		pivot = home,
		clips = if folder then KeyframeClips.Load(folder) else {},
		state = "Dormant",
		busy = false,
		moveTo = nil,
		face = nil,
		ready = {},
		session = session,
	}
	boss = b
	run.bossNeeded = 1
	run.bossDone = 0
	b.humanoid.Died:Connect(function()
		if boss ~= b then
			return
		end
		b.state = "Dead"
		b.busy = true
		setCore(b, false)
		b.model:SetAttribute("Invulnerable", nil)
		setAnim(b, "Defeat", true)
		local r = Runs.Get(code)
		if r and not r.ended then
			r.bossDone = 1
			Runs.CheckObjectives(code)
			for _, p in Players:GetPlayers() do
				if table.find(r.members, p.UserId) then
					p:SetAttribute("HudNotice", "¡EL INVESTIGADOR HA CAÍDO!|" .. tostring(os.clock()))
				end
			end
		end
	end)
	print(string.format("[Boss] %s con %d de vida", name, health))
	-- Cerebro
	local mySession = session
	task.spawn(function()
		while session == mySession and boss == b do
			local r = Runs.Get(code)
			if not r or r.ended or r.state ~= "Level" then
				break
			end
			if b.state ~= "Dead" then
				think(b, r)
			end
			task.wait(def.ThinkEvery)
		end
	end)
end

Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	despawn()
	if state == "Level" then
		-- Tras WaveService (que limpia Workspace.Enemies al empezar el piso) y la carga del mapa.
		local mySession = session
		task.delay(1.5, function()
			if session == mySession then
				spawnBoss(code)
			end
		end)
	end
end)

Runs.Ended:Connect(function()
	despawn()
end)

-- Gancho de pruebas (Studio): ServerStorage.AdminBoss:Invoke(acción, arg).
--   "Info" | "Wake" (despierta ya) | "Damage", n | "Attack", "Sweep"|"Slam"|"Pulse"
if RunService:IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "AdminBoss"
	hook.Parent = game:GetService("ServerStorage")
	hook.OnInvoke = function(action: string, arg: any)
		local b = boss
		if not b then
			return "sin jefe"
		end
		local run = Runs.Get(b.code)
		if action == "Damage" then
			b.model:SetAttribute("Invulnerable", nil)
			Enemies.Damage(b.model, arg or 500, nil)
		elseif action == "Attack" and run then
			local ts = targets(run)
			if arg == "Pulse" then
				pulse(b, run)
			elseif ts[1] and arg == "Slam" then
				slam(b, ts[1], run)
			elseif ts[1] then
				sweep(b, ts[1], run)
			end
		end
		return {
			state = b.state,
			busy = b.busy,
			hp = b.humanoid.Health,
			max = b.humanoid.MaxHealth,
			anim = b.model:GetAttribute("Anim"),
			pos = b.pivot.Position,
			core = b.model:GetAttribute("CoreOpen"),
		}
	end
end
