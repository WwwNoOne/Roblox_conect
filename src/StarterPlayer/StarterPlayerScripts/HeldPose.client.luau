--!strict
-- Brazo derecho levantado mientras el personaje lleva un objeto en la mano (modelo HeldItem que pone InventoryService), para que
-- la linterna y las utilidades se vean en primera persona. Se aplica en cada cliente a todos los personajes (no se replica):
-- el propio sigue la inclinación de la cámara; los demás, la de LampDir. Config.Inventory.HeldPose.
-- Se escribe Transform del hombro (Motor6D o AnimationConstraint) después del animador, en PreSimulation y PreRender. Con
-- AnimationConstraint, girar su Attachment0 no sirve: el animador lo compensa.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local H = Config.Inventory.HeldPose
local localPlayer = Players.LocalPlayer

type Pose = { joint: Motor6D | AnimationConstraint, weight: number }
local poses: { [Model]: Pose } = {}

local function findShoulder(character: Model): (Motor6D | AnimationConstraint)?
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = arm and arm:FindFirstChild("RightShoulder")
	if not joint then
		local torso = character:FindFirstChild("Torso")
		joint = torso and torso:FindFirstChild("Right Shoulder")
	end
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint :: any
	end
	return nil
end

local function pitchOf(player: Player): number
	if player == localPlayer then
		local camera = workspace.CurrentCamera
		return if camera then math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)) else 0
	end
	local dir = player:GetAttribute("LampDir")
	if player:GetAttribute("LampOn") == true and typeof(dir) == "Vector3" then
		return math.asin(math.clamp(dir.Unit.Y, -1, 1))
	end
	return 0
end

local function update(dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local holding = character:FindFirstChild("HeldItem") ~= nil
		local pose = poses[character]
		if not pose then
			if not holding then
				continue
			end
			local joint = findShoulder(character)
			if not joint then
				continue
			end
			pose = { joint = joint, weight = 0 }
			poses[character] = pose
		end
		local p = pose :: Pose
		local target = if holding then 1 else 0
		p.weight += (target - p.weight) * (1 - math.exp(-12 * dt))
		if not holding and p.weight < 0.01 then
			poses[character] = nil
			continue
		end
		local raise = math.rad(H.Raise) + pitchOf(player) * H.PitchFollow
		local held = CFrame.Angles(0, math.rad(H.Inward), 0) * CFrame.Angles(raise, 0, 0)
		p.joint.Transform = p.joint.Transform:Lerp(held, p.weight)
	end
	for character in poses do
		if not character.Parent then
			poses[character] = nil
		end
	end
end

-- Tras el animador (física) y antes de dibujar (cámara), para que el brazo no tiemble.
RunService.PreSimulation:Connect(update)
RunService.PreRender:Connect(function(dt)
	update(0)
end)
