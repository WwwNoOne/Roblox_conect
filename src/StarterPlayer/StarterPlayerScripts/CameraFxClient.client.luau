--!strict
-- Sacudida y destello al recibir daño (Config.CameraFx).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local C = Config.CameraFx
local playerHit = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerHit") :: RemoteEvent

local player = Players.LocalPlayer

-- ===== Destello rojo =====
local gui = Instance.new("ScreenGui")
gui.Name = "ImpactFx"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = C.FlashColor
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Active = false
flash.Parent = gui

-- ===== Sacudidas puntuales =====
type Shake = { t0: number, duration: number, angle: number, frequency: number, seed: number }
local shakes: { Shake } = {}
local seedCounter = 0

local function addShake(angle: number, duration: number, frequency: number)
	seedCounter += 1
	table.insert(shakes, { t0 = os.clock(), duration = duration, angle = angle, frequency = frequency, seed = seedCounter * 17.3 })
end

playerHit.OnClientEvent:Connect(function(damage: unknown)
	local amount = if type(damage) == "number" then damage else C.ImpactRefDamage
	local scale = math.clamp(amount / C.ImpactRefDamage, 0.6, 1.5)
	addShake(C.ImpactAngle * scale, C.ImpactSeconds, C.ImpactFrequency)
	flash.BackgroundTransparency = C.FlashTransparency
	TweenService:Create(flash, TweenInfo.new(C.FlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	Sfx.Play(Config.Sfx.Impact)
end)

-- ===== Aplicar sobre la cámara =====
RunService:BindToRenderStep("CameraFx", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local now = os.clock()
	local rx, ry, rz = 0, 0, 0

	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local a = (now - s.t0) / s.duration
		if a >= 1 then
			table.remove(shakes, i)
		else
			local envelope = (1 - a) * (1 - a)
			local t = (now - s.t0) * s.frequency
			rx += math.noise(t, s.seed, 0) * 2 * s.angle * envelope
			ry += math.noise(s.seed, t, 1) * 2 * s.angle * envelope
			rz += math.noise(0, s.seed, t) * 2 * s.angle * envelope * 0.6
		end
	end

	local camera = workspace.CurrentCamera -- se resuelve cada cuadro: Roblox puede recrearla
	if camera and (rx ~= 0 or ry ~= 0 or rz ~= 0) then
		camera.CFrame = camera.CFrame * CFrame.Angles(rx, ry, rz)
	end
end)
