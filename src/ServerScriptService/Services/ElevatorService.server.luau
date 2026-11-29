--!strict
-- Puerta del ascensor durante la partida (decisión 29/11: sin botón de salir). La hoja (Gate.Door) se desliza entre los
-- marcadores DoorClosed y DoorOpen y se cruza andando:
--   * Al llegar a un nivel o a la Parada se abre sola (Config.Run.DoorOpenDelay / DoorOpenSeconds).
--   * La palanca de la cabina (Runs.RequestDescend) la cierra despacio (Runs.DoorClosing, DoorCloseSeconds); al cerrarse se parte.
--   * Cortocircuito (Runs.SetJammed): se cierra de golpe y el botón «Destrabar puerta» (mantener) la vuelve a abrir.
-- En el lobby la puerta es de BoardingService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Runs = require(script.Parent:WaitForChild("Runs"))
local WorldRefs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldRefs"))
local Sfx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sfx"))
local descentFx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DescentFx") :: RemoteEvent

local sub = WorldRefs.WaitElevator(30)
if not sub then
	warn("[ElevatorService] No hay Workspace.Elevator; puerta desactivada")
	return
end

local R = Config.Run
local gate = sub:WaitForChild("Gate")
local door = gate:WaitForChild("Door") :: BasePart
local doorClosed = gate:FindFirstChild("DoorClosed", true) :: Attachment
local doorOpen = gate:FindFirstChild("DoorOpen", true) :: Attachment
local entryAtt = gate:FindFirstChild("EntryPoint", true) :: Attachment

-- ===== Movimiento de la hoja =====
local doorTween: Tween? = nil
local cycle = 0 -- invalida aperturas programadas

local function moveDoor(open: boolean, seconds: number)
	if doorTween then
		doorTween:Cancel()
		doorTween = nil
	end
	local target = if open then doorOpen.WorldCFrame else doorClosed.WorldCFrame
	local tween = TweenService:Create(door, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = target })
	doorTween = tween
	tween.Completed:Connect(function()
		if doorTween == tween then
			doorTween = nil
		end
	end)
	tween:Play()
	Sfx.Play(if open then Config.Sfx.ElevatorExit else Config.Sfx.ElevatorEnter, door, Config.Audio.ElevatorVolume, Config.Audio.ElevatorRollOff)
end

-- Cierre inmediato (al partir o al empezar el viaje): sin animación.
local function snapClosed()
	cycle += 1
	if doorTween then
		doorTween:Cancel()
		doorTween = nil
	end
	door.CFrame = doorClosed.WorldCFrame
	door.CanCollide = true
end

-- Quien esté en el umbral cuando la puerta termina de cerrarse pasa dentro (la hoja es anclada y lo dejaría atrapado).
local function clearDoorway(run: Runs.Run)
	local n = 0
	for _, userId in run.members do
		local p = Players:GetPlayerByUserId(userId)
		local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local rel = doorClosed.WorldCFrame:PointToObjectSpace(root.Position)
			if math.abs(rel.Z) < Config.Boarding.DoorwayClear and math.abs(rel.X) < door.Size.X / 2 + 1 and math.abs(rel.Y) < 6 then
				local offset = Vector3.new(((n % 3) - 1) * 2.5, 0, -math.floor(n / 3) * 2.5)
				n += 1
				root.CFrame = entryAtt.WorldCFrame * CFrame.new(offset)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end

-- ===== Cortocircuito: botón para destrabar =====
local unjamPrompt = Instance.new("ProximityPrompt")
unjamPrompt.Name = "UnjamPrompt"
unjamPrompt.ActionText = "Destrabar puerta"
unjamPrompt.ObjectText = "Ascensor"
unjamPrompt.KeyboardKeyCode = Enum.KeyCode.E
unjamPrompt.HoldDuration = Config.Cabin.UnjamHold
unjamPrompt.MaxActivationDistance = 12
unjamPrompt.RequiresLineOfSight = false
unjamPrompt.Enabled = false
unjamPrompt.Parent = gate:FindFirstChild("Frame") or door

local sparks = Instance.new("ParticleEmitter")
sparks.Name = "JamSparks"
sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90))
sparks.Rate = 25
sparks.Lifetime = NumberRange.new(0.2, 0.5)
sparks.Speed = NumberRange.new(6, 12)
sparks.SpreadAngle = Vector2.new(60, 60)
sparks.Size = NumberSequence.new(0.15)
sparks.Enabled = false
sparks.Parent = gate:FindFirstChild("Frame") or door

local function activeRun(): Runs.Run?
	for _, p in Players:GetPlayers() do
		local run = Runs.GetByUser(p.UserId)
		if run and not run.ended then
			return run
		end
	end
	return nil
end

local function refreshJam()
	local jammed = workspace:GetAttribute("ElevatorJammed") == true
	unjamPrompt.Enabled = jammed
	sparks.Enabled = jammed
	local run = activeRun()
	if not run or run.state ~= "Level" then
		return
	end
	cycle += 1
	if jammed then
		moveDoor(false, R.DoorJamSeconds)
	elseif not Runs.IsClosing(run) then
		moveDoor(true, R.DoorOpenSeconds)
	end
end
workspace:GetAttributeChangedSignal("ElevatorJammed"):Connect(refreshJam)

unjamPrompt.Triggered:Connect(function(player: Player)
	local run = Runs.GetByUser(player.UserId)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not run or not run.jammed or not humanoid or humanoid.Health <= 0 then
		return
	end
	Runs.SetJammed(run.code, false)
	for _, id in run.members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			p:SetAttribute("HudNotice", player.DisplayName .. " destrabó la puerta del ascensor|" .. tostring(os.clock()))
		end
	end
end)

-- ===== Palanca: cierre lento =====
Runs.DoorClosing:Connect(function(code: string, seconds: number)
	local run = Runs.Get(code)
	if not run then
		return
	end
	cycle += 1
	moveDoor(false, seconds)
	for _, userId in run.members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			p:SetAttribute("HudNotice", "La puerta del ascensor se está cerrando: ¡suban!|" .. tostring(os.clock()))
		end
	end
end)

Runs.DoorShut:Connect(function(code: string)
	local run = Runs.Get(code)
	if run then
		clearDoorway(run)
	end
	snapClosed()
end)

-- ===== Estados de la partida =====
Runs.StateChanged:Connect(function(code: string, state: Types.RunState)
	local run = Runs.Get(code)
	if not run then
		return
	end
	local phase: string? = nil
	if state == "Descending" then
		snapClosed()
		phase = "Start"
	elseif state == "Level" or state == "Stopover" then
		phase = "End"
		snapClosed()
		local myCycle = cycle
		task.delay(R.DoorOpenDelay, function()
			if cycle == myCycle and run.state == state and not run.jammed and not Runs.IsClosing(run) then
				moveDoor(true, R.DoorOpenSeconds)
			end
		end)
	elseif state == "Won" or state == "Lost" then
		snapClosed()
	end
	if phase then
		for _, userId in run.members do
			local p = Players:GetPlayerByUserId(userId)
			if p then
				descentFx:FireClient(p, phase, run.zone)
			end
		end
	end
end)
