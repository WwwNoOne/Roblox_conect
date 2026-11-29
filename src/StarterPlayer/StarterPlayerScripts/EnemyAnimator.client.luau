--!strict
-- Animación de los enemigos (Workspace.Enemies) en el cliente, sin subir animaciones: reproduce los KeyframeSequence de
-- ReplicatedStorage.EnemyClips.<Enemy> escribiendo Motor6D.Transform cada fotograma. El servidor (WaveService) elige el clip
-- con los atributos Anim ("Idle" | "Walk" | "Run" | "Attack" | "Dead") y AnimAt (hora de servidor del inicio). Cambiar de clip
-- funde durante FADE. HitAt (Enemies.Damage) da un destello rojo corto.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FADE = 0.15
local MAX_DISTANCE = 220 -- más lejos no se anima
local HIT_FLASH = 0.12

type Key = { t: number, poses: { [string]: CFrame } }
type Clip = { length: number, loop: boolean, keys: { Key } }
type Clips = { [string]: Clip }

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
	local out: Clips = {}
	for _, ks in folder:GetChildren() do
		if ks:IsA("KeyframeSequence") then
			local keys: { Key } = {}
			for _, kf in ks:GetKeyframes() do
				local poses: { [string]: CFrame } = {}
				for _, pose in kf:GetDescendants() do
					if pose:IsA("Pose") then
						poses[pose.Name] = pose.CFrame
					end
				end
				table.insert(keys, { t = (kf :: Keyframe).Time, poses = poses })
			end
			table.sort(keys, function(a, b)
				return a.t < b.t
			end)
			out[ks.Name] = { length = if #keys > 0 then keys[#keys].t else 0, loop = ks.Loop, keys = keys }
		end
	end
	clipCache[enemy] = out
	return out
end

-- Pose de un clip en el instante t (interpolación lineal, como los clips de Codex).
local function sample(clip: Clip, t: number, part: string): CFrame
	local keys = clip.keys
	if #keys == 0 then
		return CFrame.identity
	end
	if clip.loop and clip.length > 0 then
		t %= clip.length
	else
		t = math.clamp(t, 0, clip.length)
	end
	for i = 2, #keys do
		local b = keys[i]
		if t <= b.t then
			local a = keys[i - 1]
			local ca = a.poses[part] or CFrame.identity
			local cb = b.poses[part] or CFrame.identity
			local span = b.t - a.t
			return if span > 0 then ca:Lerp(cb, (t - a.t) / span) else cb
		end
	end
	return keys[#keys].poses[part] or CFrame.identity
end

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
	local motors: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 then
			motors[d.Part1.Name] = d
		end
	end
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
		if anim == "Dead" or (root.Position - eye).Magnitude > MAX_DISTANCE then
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
		end
		local clip = st.clips[st.anim] or st.clips.Idle
		if not clip then
			continue
		end
		local t = math.max(now - st.startAt, 0)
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
