--!strict
-- Animación de los enemigos (Workspace.Enemies) en el cliente, sin subir animaciones: reproduce los KeyframeSequence de
-- ReplicatedStorage.EnemyClips.<Enemy> escribiendo Motor6D.Transform cada fotograma. El servidor (WaveService) elige el clip
-- con los atributos Anim ("Idle" | "Walk" | "Run" | "Attack" | "Dead") y AnimAt (hora de servidor del inicio). Cambiar de clip
-- funde durante FADE. HitAt (Enemies.Damage) da un destello rojo corto.
-- Sonidos (bestiario): al pasar por un marcador del clip suena el Sound de HumanoidRootPart.AudioEmitter cuyo nombre es el Value
-- del marcador (StepLeft/StepRight -> Move, Contact -> Attack, Cue/Release -> el suyo). Los pasos solo a STEP_DISTANCE y con
-- un tope por instante, para que en la horda se distinga el aviso de un especial.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FADE = 0.15
local MAX_DISTANCE = 220 -- más lejos no se anima
local HIT_FLASH = 0.12
local STEP_DISTANCE = 45
local MAX_STEPS = 3 -- pasos que pueden empezar en STEP_WINDOW
local STEP_WINDOW = 0.25

local KeyframeClips = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KeyframeClips"))
type Clips = KeyframeClips.Clips

local clipsRoot = ReplicatedStorage:WaitForChild("EnemyClips")
local clipCache: { [string]: Clips } = {}

local function loadClips(enemy: string): Clips?
	local cached = clipCache[enemy]
	if cached then
		return cached
	end
	local folder = clipsRoot:FindFirstChild(enemy)
	if not folder then
		return nil
	end
	local out = KeyframeClips.Load(folder)
	clipCache[enemy] = out
	return out
end
local sample = KeyframeClips.Sample

type State = {
	model: Model,
	clips: Clips,
	motors: { [string]: Motor6D }, -- por nombre de Part1
	anim: string,
	startAt: number,
	from: { [string]: CFrame }, -- pose al cambiar de clip (fundido)
	fadeAt: number,
	highlight: Highlight?,
	lastHit: number,
	prevT: number, -- tiempo del clip en el fotograma anterior (para los marcadores)
	emitter: Instance?,
}
local states: { [Model]: State } = {}

local function track(model: Model)
	local enemy = model:GetAttribute("Enemy")
	if type(enemy) ~= "string" or states[model] then
		return
	end
	local clips = loadClips(enemy)
	if not clips then
		return
	end
	local motors = KeyframeClips.Motors(model)
	states[model] = {
		model = model,
		clips = clips,
		motors = motors,
		anim = "",
		startAt = 0,
		from = {},
		fadeAt = -1,
		highlight = nil,
		lastHit = 0,
		prevT = -1,
		emitter = model:FindFirstChild("AudioEmitter", true),
	}
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			states[model] = nil
		end
	end)
end

local folder = workspace:WaitForChild("Enemies")
local function watchChild(child: Instance)
	if child:IsA("Model") then
		-- Con StreamingEnabled las piezas pueden llegar después que el modelo.
		task.delay(0.2, function()
			if child.Parent then
				track(child)
			end
		end)
	end
end
folder.ChildAdded:Connect(watchChild)
for _, c in folder:GetChildren() do
	watchChild(c)
end

local stepTimes: { number } = {}

local function playCue(st: State, value: string, distance: number)
	local emitter = st.emitter
	local sound = emitter and emitter:FindFirstChild(value)
	if not sound or not sound:IsA("Sound") then
		return
	end
	if value == "Move" then
		if distance > STEP_DISTANCE then
			return
		end
		local clock = os.clock()
		local n = 0
		for _, t in stepTimes do
			if clock - t < STEP_WINDOW then
				n += 1
			end
		end
		if n >= MAX_STEPS then
			return
		end
		table.insert(stepTimes, clock)
		if #stepTimes > 16 then
			table.remove(stepTimes, 1)
		end
	end
	sound:Play()
end

-- Marcadores entre a (exclusivo) y b (inclusivo) del clip; en bucle se envuelve.
local function fireCues(st: State, clip: KeyframeClips.Clip, a: number, b: number, distance: number)
	local cues = clip.cues
	if not cues or #cues == 0 or b <= a then
		return
	end
	if clip.loop and clip.length > 0 then
		if b - a >= clip.length then
			a = b - clip.length
		end
		local la, lb = a % clip.length, b % clip.length
		for _, c in cues do
			local inside = if lb >= la then (c.t > la and c.t <= lb) else (c.t > la or c.t <= lb)
			if inside then
				playCue(st, c.value, distance)
			end
		end
	else
		for _, c in cues do
			if c.t > a and c.t <= b then
				playCue(st, c.value, distance)
			end
		end
	end
end

local camera = workspace.CurrentCamera
RunService.RenderStepped:Connect(function()
	camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	local eye = camera and camera.CFrame.Position or Vector3.zero
	for model, st in states do
		local root = model.PrimaryPart
		if not root then
			continue
		end
		-- Destello al recibir daño.
		local hitAt = model:GetAttribute("HitAt")
		if type(hitAt) == "number" and hitAt ~= st.lastHit then
			st.lastHit = hitAt
			local h = st.highlight
			if not h then
				h = Instance.new("Highlight")
				h.FillColor = Color3.fromRGB(255, 60, 40)
				h.OutlineTransparency = 1
				h.DepthMode = Enum.HighlightDepthMode.Occluded
				h.Parent = model
				st.highlight = h
			end
			(h :: Highlight).FillTransparency = 0.35
			h.Enabled = true
			task.delay(HIT_FLASH, function()
				if st.lastHit == hitAt and st.highlight then
					st.highlight.Enabled = false
				end
			end)
		end
		local anim = model:GetAttribute("Anim")
		local distance = (root.Position - eye).Magnitude
		if anim == "Dead" or distance > MAX_DISTANCE then
			continue
		end
		local animAt = model:GetAttribute("AnimAt")
		local startAt = if type(animAt) == "number" then animAt else now
		if anim ~= st.anim or startAt ~= st.startAt then
			-- Fundido desde la pose actual.
			for name, motor in st.motors do
				st.from[name] = motor.Transform
			end
			st.anim = if type(anim) == "string" then anim else "Idle"
			st.startAt = startAt
			st.fadeAt = clock
			st.prevT = -1
		end
		local clip = st.clips[st.anim] or st.clips.Idle
		if not clip then
			continue
		end
		local t = math.max(now - st.startAt, 0)
		if clip == st.clips[st.anim] then
			fireCues(st, clip, st.prevT, t, distance)
		end
		st.prevT = t
		local fade = math.clamp((clock - st.fadeAt) / FADE, 0, 1)
		for name, motor in st.motors do
			local target = sample(clip, t, name)
			if fade < 1 then
				local from = st.from[name]
				if from then
					target = from:Lerp(target, fade)
				end
			end
			motor.Transform = target
		end
	end
end)
