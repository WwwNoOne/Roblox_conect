--!strict
-- Objetos del mundo (Workspace.RunLoot): suministros que se recogen con E (ocupan ranura) y monedas liminales que se recogen al
-- pasar cerca (LootService). También construye el modelo de cada objeto: GameAssets/Items/<Model> si existe; si no, una pieza
-- de color (Config.Inventory.Items[id].Color) con el código del objeto.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Assets = require(script.Parent:WaitForChild("Assets"))
local Inventory = require(script.Parent:WaitForChild("Inventory"))
local Weapons = require(script.Parent:WaitForChild("Weapons"))

local I = Config.Inventory

local Pickups = {}

local folder = Instance.new("Folder")
folder.Name = "RunLoot"
folder.Parent = workspace
Pickups.Folder = folder

local function def(id: string): any
	return (I.Items :: any)[id]
end

-- Modelo del objeto, sin anclar, sin colisión ni masa. PrimaryPart = agarre. Atributo Grip (CFrame) si viene del modelo de Codex.
function Pickups.MakeModel(id: string): Model
	local d = def(id)
	local template = d and d.Model and Assets.Find(d.Model)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
		if d.PickupScale then
			model:ScaleTo(d.PickupScale) -- p. ej. cajas de munición: la mediana y la grande se ven más grandes
		end
	else
		model = Instance.new("Model")
		local part = Instance.new("Part")
		part.Name = "Handle"
		part.Size = if d and d.PickupSize then d.PickupSize else Vector3.new(0.5, 0.8, 0.35)
		part.Color = if d and d.Color then d.Color else Color3.fromRGB(200, 200, 200)
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		model.PrimaryPart = part
		model:SetAttribute("Grip", CFrame.new(0, 0, 0))
	end
	model.Name = id
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationController") or (d:IsA("Folder") and d.Name == "ClipsEditables") then
			d:Destroy() -- clips de Codex: no hacen falta en el objeto suelto ni en la mano
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
		end
	end
	if not model.PrimaryPart then
		model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
	end
	-- Suelda de nuevo cada pieza a la principal (las soldaduras de la plantilla no siempre sobreviven al clon).
	local primary = model.PrimaryPart
	if primary then
		for _, d in model:GetDescendants() do
			if d:IsA("WeldConstraint") or d:IsA("Weld") then
				d:Destroy()
			end
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p ~= primary then
				local w = Instance.new("WeldConstraint")
				w.Part0 = primary
				w.Part1 = p
				w.Parent = p
			end
		end
	end
	return model
end

local function notice(player: Player, text: string)
	player:SetAttribute("HudNotice", text .. "|" .. tostring(os.clock()))
end

-- Suministro en el suelo: E para recogerlo (si hay ranura libre).
function Pickups.SpawnItem(id: string, position: Vector3): Model?
	local d = def(id)
	if not d then
		return nil
	end
	local model = Pickups.MakeModel(id)
	local root = model.PrimaryPart :: BasePart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanQuery = true
		end
	end
	local _, size = model:GetBoundingBox()
	model:PivotTo(CFrame.new(position + Vector3.new(0, size.Y / 2 + 0.05, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	-- Munición: contorno del color de su tamaño (cuánta da) y el porcentaje en el nombre del prompt.
	if d.Category == "Ammo" and d.Color then
		local hl = Instance.new("Highlight")
		hl.Name = "AmmoOutline"
		hl.Adornee = model
		hl.FillColor = d.Color
		hl.FillTransparency = 0.8 -- el modelo de la caja se sigue viendo; el contorno marca el tamaño
		hl.OutlineColor = d.Color
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = model
	end
	local glow = Instance.new("PointLight")
	glow.Name = "LootGlow"
	glow.Range = 6
	glow.Brightness = 0.6
	glow.Color = d.Color or Color3.new(1, 1, 1)
	glow.Parent = root
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Recoger"
	prompt.ObjectText = if d.Category == "Ammo" and d.Fill then string.format("%s · +%d %%", d.Name, math.floor(d.Fill * 100 + 0.5)) else d.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = I.PickupDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player: Player)
		if not model.Parent then
			return
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or player:GetAttribute("InRun") ~= true then
			return
		end
		-- Munición universal: no ocupa ranura, abastece una sola arma (Weapons.AmmoTarget).
		if d.Category == "Ammo" then
			local weapon, added = Weapons.ApplyAmmo(player, d.Fill or 0)
			if weapon and added > 0 then
				model:Destroy()
				notice(player, string.format("+%d balas (%s)", added, string.lower((Config.Weapons :: any)[weapon].Label)))
			else
				notice(player, "Munición al máximo")
			end
			return
		end
		-- Con su categoría llena, se cambia por el que se lleva (que cae donde estaba este).
		local slot, old = Inventory.AddOrSwap(player, id)
		if slot then
			model:Destroy()
			if old then
				Pickups.SpawnItem(old, position)
				notice(player, string.format("%s recogido (sueltas %s)", d.Name, def(old).Name))
			else
				notice(player, d.Name .. " recogido")
			end
		else
			notice(player, "No cabe en el inventario")
		end
	end)
	model:SetAttribute("ItemId", id)
	model.Parent = folder
	return model
end

-- Moneda liminal: disco dorado con brillo; la recoge LootService por proximidad.
function Pickups.SpawnCoin(position: Vector3, value: number): BasePart
	local coin = Instance.new("Part")
	coin.Name = "Moneda"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.15, 0.9, 0.9)
	coin.CFrame = CFrame.new(position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, math.random() * math.pi, math.rad(90))
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	coin.CanTouch = false
	coin.Material = Enum.Material.Neon
	coin.Color = Color3.fromRGB(255, 205, 80)
	coin:SetAttribute("Value", value)
	local glow = Instance.new("PointLight")
	glow.Range = 5
	glow.Brightness = 0.7
	glow.Color = coin.Color
	glow.Parent = coin
	coin.Parent = folder
	return coin
end

function Pickups.Clear()
	folder:ClearAllChildren()
end

return Pickups
