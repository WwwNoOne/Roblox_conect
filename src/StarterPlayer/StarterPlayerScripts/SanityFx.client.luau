--!strict
-- Efectos locales de la cordura baja (GDD §3 «Cordura», Config.Sanity). Solo visuales y sonoros en este cliente; no alimentan la IA
-- (la respiración agitada sí es ruido real, pero ese lo emite SanityService en el servidor):
--   * por debajo de Threshold: viñeta violeta que late, leve desenfoque y desfase de color (molestan un poco en la calibración);
--   * alucinaciones cada HallucinationEvery s: silueta 2.5D que se disipa al alumbrarla o acercarse, pasos falsos, golpes o susurros;
--   * respiración agitada cuando el servidor marca BreathAt.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sfx = require(Shared:WaitForChild("Sfx"))

local S = Config.Sanity
local player = Players.LocalPlayer
local rng = Random.new()

-- ===== Pantalla =====
local blur = Instance.new("BlurEffect")
blur.Name = "SanityBlur"
blur.Size = 0
blur.Parent = Lighting
local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "SanityGrade"
grade.Parent = Lighting

local gui = Instance.new("ScreenGui")
gui.Name = "SanityFx"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local function edge(anchor: Vector2, pos: UDim2, size: UDim2, rotation: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = Color3.fromRGB(40, 10, 60)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	f.Parent = gui
	return f
end
local edges = {
	edge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.33), 90),
	edge(Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.33), -90),
	edge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.25, 1), 0),
	edge(Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.25, 1), 180),
}

local function sanity(): number
	local v = player:GetAttribute("Sanity")
	return if type(v) == "number" then v else S.Max
end

local function inLevel(): boolean
	return player:GetAttribute("InRun") == true and player:GetAttribute("RunAlive") ~= false
end

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- ===== Alucinaciones =====
local spots = Instance.new("Folder")
spots.Name = "SanityHallucinations"
spots.Parent = workspace

local function soundAt(prefix: string, offset: Vector3, volume: number)
	local root = rootOf()
	if not root then
		return
	end
	local spot = Instance.new("Part")
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.one
	spot.Position = root.Position + offset
	spot.Parent = spots
	Sfx.Play(prefix, spot, volume, 90)
	task.delay(12, function()
		spot:Destroy()
	end)
end

local function behind(dist: number): Vector3
	local camera = workspace.CurrentCamera
	local back = if camera then -camera.CFrame.LookVector else Vector3.zAxis
	back = Vector3.new(back.X, 0, back.Z)
	back = if back.Magnitude > 0.01 then back.Unit else Vector3.zAxis
	local side = Vector3.new(-back.Z, 0, back.X) * rng:NextNumber(-0.6, 0.6)
	return (back + side).Unit * dist
end

type Silhouette = { part: BasePart, gui: BillboardGui, image: ImageLabel, born: number, fading: boolean }
local silhouette: Silhouette? = nil

local function spawnSilhouette()
	local root = rootOf()
	local camera = workspace.CurrentCamera
	if not root or not camera or silhouette then
		return
	end
	-- En el borde del campo de visión, a media distancia, sobre el suelo.
	local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local angle = math.rad(rng:NextNumber(25, 40)) * (if rng:NextNumber() < 0.5 then -1 else 1)
	local dir = CFrame.Angles(0, angle, 0):VectorToWorldSpace(look)
	local dist = rng:NextNumber(22, 38)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Model, spots }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local wall = workspace:Raycast(root.Position, dir * dist, params)
	if wall then
		dist = math.max(8, (wall.Position - root.Position).Magnitude - 3)
	end
	local base = root.Position + dir * dist
	local floor = workspace:Raycast(base + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), params)
	local ground = if floor then floor.Position else base - Vector3.new(0, 3, 0)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = ground + Vector3.new(0, 4, 0)
	part.Parent = spots
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(4, 8)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.Parent = part
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = S.SilhouetteImage
	img.ImageColor3 = Color3.new(0, 0, 0)
	img.ImageTransparency = 0.15
	img.Parent = bb
	silhouette = { part = part, gui = bb, image = img, born = os.clock(), fading = false }
end

local function hallucinate()
	local roll = rng:NextNumber()
	if roll < 0.4 then
		spawnSilhouette()
	elseif roll < 0.65 then
		soundAt(S.Sounds.Steps, behind(rng:NextNumber(10, 18)), 0.7)
	elseif roll < 0.85 then
		soundAt(S.Sounds.Knock, behind(rng:NextNumber(30, 50)), 0.8)
	else
		soundAt(S.Sounds.Whisper, behind(4), 0.5)
	end
end

task.spawn(function()
	while true do
		task.wait(rng:NextNumber(S.HallucinationEvery[1], S.HallucinationEvery[2]))
		if inLevel() and sanity() < S.Threshold and player:GetAttribute("Hidden") ~= true then
			hallucinate()
		end
	end
end)

-- Respiración agitada (el ruido real lo emite el servidor).
player:GetAttributeChangedSignal("BreathAt"):Connect(function()
	if inLevel() then
		Sfx.Play(S.Sounds.Breath, nil, 0.6)
	end
end)

-- ===== Bucle =====
local strength = 0
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local low = if inLevel() then math.clamp((S.Threshold - sanity()) / S.Threshold, 0, 1) else 0
	strength += (low - strength) * (1 - math.exp(-3 * dt))
	local pulse = 0.5 + 0.5 * math.sin(now * (2 + strength * 3))
	for _, e in edges do
		e.BackgroundTransparency = 1 - strength * (0.45 + 0.25 * pulse)
	end
	blur.Size = strength * (1.5 + 1.5 * pulse)
	-- Desfase de color: el tinte oscila entre rojo y cian (aberración aproximada).
	local shift = math.sin(now * 1.7) * 0.08 * strength
	grade.TintColor = Color3.new(1 + shift, 1 - math.abs(shift) * 0.5, 1 - shift)
	grade.Saturation = -0.35 * strength
	grade.Contrast = 0.1 * strength

	-- Silueta: se disipa si la alumbras, te acercas o pasa su tiempo.
	local sil = silhouette
	if sil then
		local root = rootOf()
		local camera = workspace.CurrentCamera
		local age = now - sil.born
		local toIt = if root then sil.part.Position - root.Position else Vector3.zero
		local lit = false
		if camera and player:GetAttribute("LampOn") == true and toIt.Magnitude > 0 then
			lit = camera.CFrame.LookVector:Dot(toIt.Unit) > math.cos(math.rad(Config.LampAngle * 0.6))
		end
		if not sil.fading and (lit or toIt.Magnitude < 12 or age > S.SilhouetteSeconds or not inLevel()) then
			sil.fading = true
		end
		if sil.fading then
			sil.image.ImageTransparency += dt * 2.5
			if sil.image.ImageTransparency >= 1 then
				sil.part:Destroy()
				silhouette = nil
			end
		end
	end
end)
