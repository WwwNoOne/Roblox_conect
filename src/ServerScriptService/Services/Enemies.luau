--!strict
-- Enemigos vivos (Workspace.Enemies), servidor autoritativo. Lo usan WaveService (aparición e IA) y, en T14, las armas
-- (Enemies.Damage). Cada enemigo es un clon de ServerStorage.GameAssets.Creatures.<Template> con un Humanoid R6 añadido.
-- Las animaciones NO van por Animator: el cliente (EnemyAnimator) reproduce los clips de ReplicatedStorage.EnemyClips.<Template>
-- según los atributos del modelo:
--   * Anim: "Idle" | "Walk" | "Run" | "Attack" | "Special";  AnimAt: hora de servidor en que empezó (golpe y especial no se repiten).
-- Al morir suelta Config.Loot.CoinsPerKill monedas (una moneda con ese valor) y se deshace; con el atributo NoLoot (la Bomba que
-- revienta sola) no suelta nada.
-- Bestiario de Codex: los adornos (carpeta Detalles, soldados a una pieza del rig) heredan la zona de daño de esa pieza (atributo
-- HitZone) y las piezas invisibles del rig no reciben disparos.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Pickups = require(script.Parent:WaitForChild("Pickups"))
local KeyframeClips = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KeyframeClips"))

local Enemies = {}

local folder = Instance.new("Folder")
folder.Name = "Enemies"
folder.Parent = workspace
Enemies.Folder = folder

local killed = Instance.new("BindableEvent")
Enemies.Killed = killed.Event -- (model: Model, killer: Player?)

local clipsRoot = Instance.new("Folder")
clipsRoot.Name = "EnemyClips"
clipsRoot.Parent = ReplicatedStorage

local templates: { [string]: Model } = {}

-- Zona de daño de una pieza del rig por su nombre (las mismas reglas que WeaponService).
local function rigZone(name: string): string
	if name == "Head" then
		return "Head"
	elseif name:find("Arm") then
		return "Arm"
	elseif name:find("Leg") then
		return "Leg"
	end
	return "Torso"
end

-- Plantilla preparada una vez: sin clips (van a ReplicatedStorage), sin AnimationController, con Humanoid R6.
local function template(name: string): Model?
	local cached = templates[name]
	if cached then
		return cached
	end
	local assets = ServerStorage:FindFirstChild("GameAssets")
	local creatures = assets and assets:FindFirstChild("Creatures")
	local source = creatures and creatures:FindFirstChild(name)
	if source and source:IsA("Model") and not source.PrimaryPart then
		local r = source:FindFirstChild("HumanoidRootPart")
		source.PrimaryPart = if r and r:IsA("BasePart") then r else nil
	end
	if not source or not source:IsA("Model") or not source.PrimaryPart then
		warn("[Enemies] falta la plantilla GameAssets/Creatures/" .. name)
		return nil
	end
	local m = source:Clone()
	local clips = m:FindFirstChild("ClipsEditables")
	if clips and not clipsRoot:FindFirstChild(name) then
		clips.Name = name
		clips.Parent = clipsRoot
	elseif clips then
		clips:Destroy()
	end
	for _, d in m:GetDescendants() do
		if d:IsA("AnimationController") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanTouch = false
			-- Solo el torso y la raíz chocan: las extremidades no se enganchan en puertas y esquinas.
			d.CanCollide = d.Name == "HumanoidRootPart" or d.Name == "Torso"
			d.Massless = d.Name ~= "HumanoidRootPart"
		end
	end
	local detalles = m:FindFirstChild("Detalles")
	if detalles then
		for _, w in detalles:GetDescendants() do
			if w:IsA("WeldConstraint") and w.Part0 and w.Part1 then
				local rig, deco = w.Part0, w.Part1
				if rig:IsDescendantOf(detalles) then
					rig, deco = deco, rig
				end
				if not rig:IsDescendantOf(detalles) and deco:GetAttribute("HitZone") == nil then
					deco:SetAttribute("HitZone", rigZone(rig.Name))
				end
			end
		end
	end
	local root = m.PrimaryPart :: BasePart
	root.Transparency = 1
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = true
	humanoid.RequiresNeck = false
	humanoid.Parent = m
	templates[name] = m
	return m
end

function Enemies.Spawn(name: string, position: Vector3, stats: { Health: number, WalkSpeed: number }): Model?
	local t = template(name)
	if not t then
		return nil
	end
	local m = t:Clone()
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.MaxHealth = stats.Health
	humanoid.Health = stats.Health
	humanoid.WalkSpeed = stats.WalkSpeed
	m:SetAttribute("Enemy", name)
	m:SetAttribute("Anim", "Idle")
	m:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	-- Los disparos deben tocar el cuerpo (zonas de daño: cabeza, brazos, piernas), no la caja de la raíz. La plantilla trae todo
	-- con CanQuery = false. Los rayos de la IA excluyen Workspace.Enemies, así que no les afecta.
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = d ~= m.PrimaryPart and d.Name ~= "HumanoidRootPart" and d.Transparency < 1
		end
	end
	-- Pivote en el suelo: se coloca de pie sobre `position`, mirando a un lado al azar.
	m:PivotTo(CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	m.Parent = folder
	local root = m.PrimaryPart :: BasePart
	root:SetNetworkOwner(nil)
	humanoid.Died:Connect(function()
		m:SetAttribute("Anim", "Dead")
		local tag = m:GetAttribute("LastHitBy")
		local killer: Player? = nil
		if type(tag) == "number" then
			killer = game:GetService("Players"):GetPlayerByUserId(tag)
		end
		if m:GetAttribute("NoLoot") ~= true then
			Pickups.SpawnCoin(root.Position - Vector3.new(0, 2.5, 0), Config.Loot.CoinsPerKill)
		end
		killed:Fire(m, killer)
		task.delay(Config.Waves.Zombie.CorpseSeconds, function()
			m:Destroy()
		end)
	end)
	return m
end

-- Tiempos de los clips de una plantilla (s desde el inicio): Contact del golpe y Cue / Release / duración del especial.
export type Timing = { contact: number, attackLength: number, cue: number?, release: number?, specialLength: number? }
local timings: { [string]: Timing } = {}
function Enemies.Timing(name: string): Timing
	local cached = timings[name]
	if cached then
		return cached
	end
	template(name)
	local folder = clipsRoot:FindFirstChild(name)
	local clips = if folder then KeyframeClips.Load(folder) else {}
	local attack, special = clips.Attack, clips.Special
	local t: Timing = {
		contact = if attack and attack.markers.Contact then attack.markers.Contact else Config.Waves.Zombie.ContactTime,
		attackLength = if attack then attack.length else 0.8,
		cue = special and special.markers.Cue,
		release = special and special.markers.Release,
		specialLength = special and special.length,
	}
	timings[name] = t
	return t
end

-- Jefe (BossService): misma plantilla, pero la raíz va anclada (lo mueve el servidor por CFrame: un Humanoid de 24 studs no
-- camina bien), las juntas no se rompen al morir (clip Defeat) y no se deshace solo. Las piezas del núcleo (HitZone WeakPoint)
-- empiezan sin recibir disparos: BossService las abre durante el Pulso.
function Enemies.SpawnBoss(name: string, pivot: CFrame, health: number): Model?
	local t = template(name)
	if not t then
		return nil
	end
	local m = t:Clone()
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.WalkSpeed = 0
	m:SetAttribute("Enemy", name)
	m:SetAttribute("Boss", true)
	m:SetAttribute("Anim", "Idle")
	m:SetAttribute("AnimAt", workspace:GetServerTimeNow())
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = d ~= m.PrimaryPart and d.Transparency < 1 and d:GetAttribute("HitZone") ~= "WeakPoint"
			d.CanCollide = false
		end
	end
	local root = m.PrimaryPart :: BasePart
	root.Anchored = true
	root.CanCollide = false
	m:PivotTo(pivot)
	m.Parent = folder
	humanoid.Died:Connect(function()
		killed:Fire(m, nil)
	end)
	return m
end

-- Daño a un enemigo (armas, T14). Devuelve true si lo mató. Con el atributo Invulnerable (jefe dormido) no recibe daño.
function Enemies.Damage(model: Model, amount: number, attacker: Player?): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or model.Parent ~= folder or model:GetAttribute("Invulnerable") == true then
		return false
	end
	if attacker then
		model:SetAttribute("LastHitBy", attacker.UserId)
	end
	model:SetAttribute("HitAt", workspace:GetServerTimeNow()) -- destello en el cliente
	humanoid:TakeDamage(amount)
	return humanoid.Health <= 0
end

function Enemies.IsAlive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return model.Parent == folder and humanoid ~= nil and humanoid.Health > 0
end

function Enemies.Alive(): { Model }
	local out = {}
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and Enemies.IsAlive(m) then
			table.insert(out, m)
		end
	end
	return out
end

function Enemies.Clear()
	folder:ClearAllChildren()
end

return Enemies
