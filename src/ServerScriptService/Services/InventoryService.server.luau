--!strict
-- Inventario rápido (GDD §3, Config.Inventory): reparte el inventario inicial, pone en la mano el objeto seleccionado y aplica
-- el uso de cada objeto. Remoto InventoryAction (validado aquí):
--   ("Select", slot)  -> selecciona la ranura (0 = manos vacías). Cambiar de objeto apaga la linterna.
--   ("Use", dir?)     -> usa el objeto en la mano (dir: mirada de la cámara, para arrojar el señuelo).
--   ("Drop")          -> lo suelta delante (se recoge con E).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))
local Lamp = require(script.Parent:WaitForChild("Lamp"))
local Pickups = require(script.Parent:WaitForChild("Pickups"))
local Sanity = require(script.Parent:WaitForChild("Sanity"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Rooms = require(script.Parent:WaitForChild("Rooms"))
local Runs = require(script.Parent:WaitForChild("Runs"))

local I = Config.Inventory
local Items = I.Items :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local inventoryAction = remotes:WaitForChild("InventoryAction") :: RemoteFunction
local S = Config.Objectives.Sounds

local function notice(player: Player, text: string)
	player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
end

local function aliveHumanoid(player: Player): Humanoid?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

-- ===== Objeto en la mano =====
local function attachHeld(player: Player, id: string?)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("HeldItem")
	if old then
		old:Destroy()
	end
	if not id then
		return
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local model = Pickups.MakeModel(id)
	model.Name = "HeldItem"
	model:SetAttribute("ItemId", id)
	local handle = model.PrimaryPart
	if not handle then
		model:Destroy()
		return
	end
	local grip = hand:FindFirstChild("RightGripAttachment")
	local gripCF = model:GetAttribute("Grip")
	local weld = Instance.new("Weld")
	weld.Name = "HeldGrip"
	weld.Part0 = hand
	weld.Part1 = handle
	-- Igual que un Tool de Roblox: RightGripAttachment * Grip:Inverse() = Handle.
	weld.C0 = if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.new(0, -hand.Size.Y / 2, 0)
	weld.C1 = if typeof(gripCF) == "CFrame" then gripCF else CFrame.identity
	-- Primero se coloca el modelo entero en la mano y luego se suelda: si no, las WeldConstraint internas guardan el desfase
	-- entre la plantilla y la mano.
	local target = hand.CFrame * weld.C0 * weld.C1:Inverse()
	model:PivotTo(model:GetPivot() * handle.CFrame:Inverse() * target)
	model.Parent = character
	weld.Parent = handle
end

Inventory.HeldChanged:Connect(function(player: Player, id: string?)
	if id ~= "Linterna" and player:GetAttribute("LampOn") == true then
		Lamp.SetOn(player, false) -- la linterna solo alumbra en la mano
	end
	player:SetAttribute("UsingItem", nil) -- cambiar de objeto cancela una aplicación en curso
	attachHeld(player, id)
end)

-- ===== Usos =====
local throwFolder = Instance.new("Folder")
throwFolder.Name = "RunThrown"
throwFolder.Parent = workspace

local function beep(at: BasePart)
	local s = Instance.new("Sound")
	s.SoundId = S.Wrong.Id
	s.Volume = 0.6
	s.RollOffMaxDistance = 120
	s.Parent = at
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

local function throwDecoy(player: Player, dir: Vector3)
	local d = Items.Senuelo
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Senuelo"
	part.Size = Vector3.new(0.6, 0.6, 0.6)
	part.Color = d.Color
	part.Material = Enum.Material.Neon
	part.CFrame = CFrame.new(head.Position + dir * 2)
	part.CanQuery = false
	part.Parent = throwFolder
	part:SetNetworkOwner(nil)
	part.AssemblyLinearVelocity = dir * d.ThrowSpeed + Vector3.new(0, 12, 0)
	task.spawn(function()
		task.wait(0.8) -- en el aire
		local t = 0
		while t < d.Seconds and part.Parent do
			Noise.Emit(part.Position, d.NoiseRadius, "Decoy")
			beep(part)
			task.wait(d.NoiseEvery)
			t += d.NoiseEvery
		end
		part:Destroy()
	end)
end

type UseResult = { ok: boolean, err: string? }

local function useHeld(player: Player, slot: number, id: string, arg: unknown): UseResult
	local d = Items[id]
	local humanoid = aliveHumanoid(player)
	if not d or not humanoid then
		return { ok = false, err = "NOT_AVAILABLE" }
	end
	if id == "Linterna" then
		local err = Lamp.Toggle(player)
		if err == "NO_BATTERY" then
			notice(player, "Linterna sin batería")
		end
		return { ok = err == nil, err = err }
	elseif id == "Pastillas" then
		Sanity.Add(player, d.SanityRestore)
		Sanity.Shield(player, d.ShieldSeconds)
		Inventory.RemoveAt(player, slot)
		notice(player, "Pastillas: cordura estable")
	elseif id == "Botiquin" then
		if humanoid.Health >= humanoid.MaxHealth then
			return { ok = false, err = "FULL_HEALTH" }
		end
		if player:GetAttribute("UsingItem") then
			return { ok = false, err = "BUSY" }
		end
		local untilT = workspace:GetServerTimeNow() + d.UseSeconds
		player:SetAttribute("UsingItem", id)
		player:SetAttribute("UsingUntil", untilT)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Noise.Emit(root.Position, d.NoiseRadius, "Medkit")
		end
		task.delay(d.UseSeconds, function()
			-- Sigue con el botiquín en la mano, vivo y sin cancelar.
			if player:GetAttribute("UsingItem") ~= id or player:GetAttribute("UsingUntil") ~= untilT then
				return
			end
			player:SetAttribute("UsingItem", nil)
			local h = aliveHumanoid(player)
			if h and Inventory.HeldSlot(player) == slot and Inventory.ItemAt(player, slot) == id then
				h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * d.HealFraction)
				Inventory.RemoveAt(player, slot)
				notice(player, "Botiquín aplicado")
			end
		end)
	elseif id == "Bateria" then
		if Lamp.Battery(player) >= 0.99 then
			return { ok = false, err = "BATTERY_FULL" }
		end
		Lamp.SetBattery(player, 1)
		Inventory.RemoveAt(player, slot)
		notice(player, "Linterna recargada")
	elseif id == "Adrenalina" then
		player:SetAttribute("StaminaRefill", true)
		player:SetAttribute("FreeSprintUntil", os.clock() + d.FreeSprintSeconds)
		Inventory.RemoveAt(player, slot)
		notice(player, "Adrenalina")
		task.delay(d.FreeSprintSeconds, function()
			if player.Parent then
				Sanity.Add(player, -d.SanityCost)
			end
		end)
	elseif id == "Senuelo" then
		local dir = if typeof(arg) == "Vector3" and arg.Magnitude > 0.5 and arg.Magnitude < 1.5 then arg.Unit else nil
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local throwDir: Vector3 = dir or (if root then root.CFrame.LookVector else Vector3.zAxis)
		Inventory.RemoveAt(player, slot)
		throwDecoy(player, throwDir)
	else
		return { ok = false, err = "NOT_USABLE" }
	end
	return { ok = true }
end

local function dropHeld(player: Player, slot: number, id: string): UseResult
	local d = Items[id]
	if not d or d.Droppable == false then
		return { ok = false, err = "NOT_DROPPABLE" }
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return { ok = false, err = "DEAD" }
	end
	local ahead = root.Position + root.CFrame.LookVector * I.DropDistance
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Model, Pickups.Folder }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(ahead + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
	local ground = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
	Inventory.RemoveAt(player, slot)
	Pickups.SpawnItem(id, ground)
	return { ok = true }
end

-- ===== Remoto =====
local last: { [Player]: number } = {}
local lastUse: { [Player]: number } = {}

inventoryAction.OnServerInvoke = function(player: Player, action: unknown, arg: unknown)
	local now = os.clock()
	if now - (last[player] or 0) < 0.08 then
		return { ok = false, err = "TOO_FAST" }
	end
	last[player] = now
	if player:GetAttribute("InRun") ~= true or not aliveHumanoid(player) then
		return { ok = false, err = "NOT_AVAILABLE" }
	end
	if action == "Select" then
		if type(arg) ~= "number" or arg ~= math.floor(arg) or arg < 0 or arg > Inventory.Capacity(player) then
			return { ok = false, err = "BAD_SLOT" }
		end
		Inventory.Select(player, arg)
		return { ok = true }
	end
	local slot = Inventory.HeldSlot(player)
	local id = if slot > 0 then Inventory.ItemAt(player, slot) else nil
	if not id then
		return { ok = false, err = "EMPTY_HAND" }
	end
	if action == "Use" then
		if now - (lastUse[player] or 0) < I.UseCooldown then
			return { ok = false, err = "TOO_FAST" }
		end
		lastUse[player] = now
		return useHeld(player, slot, id, arg)
	elseif action == "Drop" then
		return dropHeld(player, slot, id)
	end
	return { ok = false, err = "BAD_ACTION" }
end

-- ===== Inicio =====
local function reset(player: Player)
	Inventory.Reset(player)
	Lamp.SetBattery(player, 1)
end

local function watch(player: Player)
	reset(player)
	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("UsingItem", nil)
		Inventory.Select(player, 0)
		-- Si muere con la bobina del ascensor, cae al suelo (es un objetivo del piso).
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local slot = table.find(Inventory.Get(player), "Bobina")
				if slot and root then
					Inventory.RemoveAt(player, slot)
					Pickups.SpawnItem("Bobina", root.Position - Vector3.new(0, 2.5, 0))
				end
			end)
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(function(p)
	last[p] = nil
	lastUse[p] = nil
end)

Rooms.Started:Connect(function(code: string)
	local room = Rooms.Get(code)
	for _, userId in if room then room.members else {} do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			reset(p)
		end
	end
end)

-- Los señuelos lanzados desaparecen al dejar el nivel.
Runs.StateChanged:Connect(function(_code: string, state)
	if state ~= "Level" then
		throwFolder:ClearAllChildren()
	end
end)
