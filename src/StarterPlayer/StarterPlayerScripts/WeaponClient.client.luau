--!strict
-- Armas en primera persona (GDD §3 «Combate armado», Config.Weapons, T14). Servidor: WeaponService.
--   * Vista: con un arma en la mano (atributo HeldSlot + Config.Inventory.Items[id].Weapon) se dibuja una copia local del modelo
--     (ReplicatedStorage.WeaponModels) delante de la cámara, con los antebrazos y manos del avatar R15 del jugador (clonados y
--     llevados a un tamaño fijo, Config.Weapons.Arms.Avatar) agarrando el arma por sus marcadores. Sin brazos R15 (R6 o fallo),
--     brazos de bloques de respaldo (manga oscura y guante).
--     Los brazos reales y el arma soldada a la mano (la ven los demás) se ocultan solo para el jugador local.
--   * Clips de Codex (Idle, Fire, Reload) con KeyframeClips; marcadores MuzzleFX y MagazineIn para el fogonazo y el sonido.
--   * Clic izquierdo dispara (mantenido en las automáticas; ataca con el cuerpo a cuerpo), botón derecho apunta (vista centrada),
--     R recarga; sin balas recarga sola. La escopeta recarga cartucho a cartucho y disparar lo interrumpe.
--     En móvil, botones «Disparar» y «Recargar». Solo con el ratón bloqueado (fuera de menús).
--   * Efectos locales inmediatos (sonido, fogonazo, retroceso, chispa, marcador de impacto). El daño lo decide el servidor.
--   * HUD: munición abajo a la derecha (icono de bala, cargador / reserva, RECARGANDO).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KeyframeClips = require(Shared:WaitForChild("KeyframeClips"))
local S = require(script.Parent:WaitForChild("HudStyle"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local weaponFire = remotes:WaitForChild("WeaponFire") :: RemoteEvent
local weaponReload = remotes:WaitForChild("WeaponReload") :: RemoteEvent
local weaponShot = remotes:WaitForChild("WeaponShot") :: RemoteEvent
local weaponHit = remotes:WaitForChild("WeaponHit") :: RemoteEvent
local modelsFolder = ReplicatedStorage:WaitForChild("WeaponModels")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Items = Config.Inventory.Items :: any
local WCFG = Config.Weapons :: any

local ARM_PARTS = { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Right Arm", "Left Arm" }

-- ===== Sonidos =====
-- Sonido de arma por nombre (Workspace.sonidos.Armas, Config.Weapons.<arma>.Sounds). Con `parent` = BasePart es 3D.
local function playSound(name: string?, volume: number, parent: Instance?)
	if name then
		Sfx.Play(name, parent, volume, if parent then 250 else nil)
	end
end

-- ===== HUD de munición y marcador de impacto =====
local gui = S.new("ScreenGui", { Name = "WeaponHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, Enabled = false }, playerGui)
local ammoPanel = S.panel({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -28), Size = UDim2.fromOffset(210, 58) }, gui)
S.fit(ammoPanel, 600)
S.new("ImageLabel", { Image = WCFG.AmmoIcon, BackgroundTransparency = 1, ImageColor3 = S.AMBER, Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(36, 36), ScaleType = Enum.ScaleType.Fit }, ammoPanel)
local magLabel = S.text({ Text = "12", FontFace = S.MONO_BOLD, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(50, 6), Size = UDim2.fromOffset(56, 34) }, ammoPanel)
local reserveLabel = S.text({ Text = "/ 48", TextSize = 16, TextColor3 = S.DIM, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 14), Size = UDim2.fromOffset(90, 22) }, ammoPanel)
local weaponLabel = S.text({ Text = "PISTOLA · [R] RECARGAR", TextSize = 10, TextColor3 = S.DIM, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(52, 40), Size = UDim2.fromOffset(150, 12) }, ammoPanel)

local hitGui = S.new("ScreenGui", { Name = "HitMarker", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 7 }, playerGui)
local hitMarker = S.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false }, hitGui)
local hitArms: { Frame } = {}
for i = 0, 3 do
	local arm = S.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(2, 7), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Rotation = 45 + i * 90 }, hitMarker)
	local a = math.rad(45 + i * 90)
	arm.Position = UDim2.new(0.5, math.sin(a) * 8, 0.5, -math.cos(a) * 8)
	table.insert(hitArms, arm)
end
local hitUntil = 0
-- Marca de impacto: blanca (acierto), ámbar (cabeza o punto débil), roja y más grande (baja). Confirmada por el servidor.
local HIT_STYLE = {
	Hit = { color = Color3.new(1, 1, 1), size = 22, time = 0.12 },
	Weak = { color = Color3.fromRGB(255, 190, 60), size = 26, time = 0.16 },
	Kill = { color = Color3.fromRGB(235, 50, 40), size = 32, time = 0.3 },
}
local hitRank = { Hit = 1, Weak = 2, Kill = 3 }
local shownKind = "Hit"
local function showHit(kind: string)
	local st = HIT_STYLE[kind]
	if not st then
		return
	end
	-- Una marca más importante no se pisa con una menor mientras se ve.
	if os.clock() < hitUntil and hitRank[shownKind] > hitRank[kind] then
		return
	end
	shownKind = kind
	hitUntil = os.clock() + st.time
	hitMarker.Size = UDim2.fromOffset(st.size, st.size)
	for _, a in hitArms do
		a.BackgroundColor3 = st.color
	end
end

-- ===== Vista en primera persona =====
type View = {
	weapon: string,
	def: any,
	model: Model,
	root: BasePart,
	frame: BasePart,
	motors: { [string]: Motor6D },
	clips: KeyframeClips.Clips,
	arms: { [string]: BasePart },
	avatar: AvatarArms?, -- manos del avatar; si es nil, bloques
	flash: PointLight,
	flashPart: BasePart,
	aimHeight: number, -- altura de la mira sobre la empuñadura (escalada)
}
local view: View? = nil
local clip = "Idle"
local clipStart = 0
local clipSpeed = 1
local firedMarkers: { [string]: boolean } = {}
local aiming = 0 -- 0..1
local drawT = 0 -- 0..1 al sacar el arma
local recoilBack, recoilPitch = 0, 0
local swayX, swayY = 0, 0
local lastCamLook: Vector3? = nil
local lastShotAt = 0
local reloadRequested = 0

local function makeArmPart(name: string, size: Vector3, color: Color3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = WCFG.Arms.Material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- ===== Manos del avatar =====
-- Cada lado: mano y antebrazo clonados, y las uniones ya escaladas (agarre de la mano, muñeca en la mano y en el antebrazo).
type AvatarSide = { hand: BasePart, fore: BasePart, grip: CFrame, handWrist: CFrame, foreWrist: CFrame, baseDir: Vector3 }
type AvatarArms = { right: AvatarSide, left: AvatarSide }

local function attachmentCF(part: Instance, name: string, scale: Vector3): CFrame?
	local a = part:FindFirstChild(name)
	if not a or not a:IsA("Attachment") then
		return nil
	end
	local cf = a.CFrame
	return CFrame.new(cf.Position * scale) * cf.Rotation
end

local function cloneArmPart(src: BasePart, size: Vector3, parent: Instance): BasePart
	local p = src:Clone()
	p:ClearAllChildren() -- sin uniones, WrapTarget ni accesorios: solo la malla
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Transparency = 0
	p.LocalTransparencyModifier = 0
	p.Parent = parent
	return p
end

local function buildAvatarSide(character: Model, side: "Right" | "Left", k: number, parent: Instance): AvatarSide?
	local A = WCFG.Arms.Avatar
	local hand = character:FindFirstChild(side .. "Hand")
	local fore = character:FindFirstChild(side .. "LowerArm")
	if not hand or not fore or not hand:IsA("BasePart") or not fore:IsA("BasePart") then
		return nil
	end
	-- Tamaño fijo: la mano a HandWidth de ancho (uniforme); el antebrazo con ese grosor y ForeLength de largo.
	local fh = A.HandWidth * k / hand.Size.X
	local handScale = Vector3.new(fh, fh, fh)
	local foreScale = Vector3.new(A.ForeWidth * k / fore.Size.X, A.ForeLength * k / fore.Size.Y, A.ForeWidth * k / fore.Size.X)
	local grip = attachmentCF(hand, side .. "GripAttachment", handScale)
	local handWrist = attachmentCF(hand, side .. "WristRigAttachment", handScale)
	local foreWrist = attachmentCF(fore, side .. "WristRigAttachment", foreScale)
	if not grip or not handWrist or not foreWrist then
		return nil
	end
	-- Dirección del codo (eje +Y del antebrazo) en el espacio del marcador cuando la mano agarra sin girar.
	local baseDir = (grip:Inverse() * handWrist * foreWrist:Inverse()).UpVector
	return {
		hand = cloneArmPart(hand, hand.Size * handScale, parent),
		fore = cloneArmPart(fore, fore.Size * foreScale, parent),
		grip = grip,
		handWrist = handWrist,
		foreWrist = foreWrist,
		baseDir = baseDir,
	}
end

-- Mano en el marcador del arma (como un Tool: mano * agarre = marcador), girada sobre el marcador para que el codo apunte a
-- `elbow` (espacio del arma: +X derecha, -Y abajo, +Z hacia la cámara) y luego `twist` grados sobre el propio brazo. El
-- antebrazo sale de la muñeca en línea con la mano.
local function placeAvatarSide(s: AvatarSide, marker: CFrame, elbow: Vector3, twist: number)
	local target = elbow.Unit
	local rot = CFrame.fromAxisAngle(target, math.rad(twist)) * CFrame.fromRotationBetweenVectors(s.baseDir, target)
	local handCF = marker * rot * s.grip:Inverse()
	s.hand.CFrame = handCF
	s.fore.CFrame = handCF * s.handWrist * s.foreWrist:Inverse()
end

local function destroyView()
	if view then
		view.model:Destroy()
		view = nil
	end
	gui.Enabled = false
end

local function buildView(weapon: string, def: any): View?
	local src = modelsFolder:FindFirstChild(weapon)
	if not src or not src:IsA("Model") then
		return nil
	end
	local m = src:Clone()
	m.Name = "WeaponView"
	local clipsFolder = m:FindFirstChild("ClipsEditables")
	local clips = if clipsFolder then KeyframeClips.Load(clipsFolder) else {}
	if clipsFolder then
		clipsFolder:Destroy()
	end
	m:ScaleTo(def.Scale)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
		end
	end
	local root = m.PrimaryPart :: BasePart
	root.Anchored = true
	-- Pieza que lleva los marcadores (Frame en las armas de fuego, Handle en el cuchillo).
	local gripAtt = m:FindFirstChild("RightGripAttachment", true)
	local frame = (if gripAtt and gripAtt.Parent and gripAtt.Parent:IsA("BasePart") then gripAtt.Parent else m:FindFirstChild("Frame", true)) :: BasePart
	-- Brazos de bloques en los marcadores de mano.
	local arms: { [string]: BasePart } = {}
	local A = WCFG.Arms
	local k = A.Scale -- mismo tamaño de brazos con todas las armas
	local avatar: AvatarArms? = nil
	local character = player.Character
	if A.UseAvatar and character then
		local right = buildAvatarSide(character, "Right", k, m)
		local left = buildAvatarSide(character, "Left", k, m)
		if right and left then
			avatar = { right = right, left = left }
		else
			for _, side in { right, left } do
				if side then
					side.hand:Destroy()
					side.fore:Destroy()
				end
			end
		end
	end
	if not avatar then
		arms.RightHand = makeArmPart("RightHand", A.HandSize * k, A.Glove, m)
		arms.RightFore = makeArmPart("RightFore", A.ForeSize * k, A.Sleeve, m)
		arms.LeftHand = makeArmPart("LeftHand", A.HandSize * k, A.Glove, m)
		arms.LeftFore = makeArmPart("LeftFore", A.ForeSize * k, A.Sleeve, m)
	end
	-- Fogonazo.
	local muzzle = frame:FindFirstChild("Muzzle") :: Attachment?
	local flashPart = makeArmPart("Flash", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(255, 210, 120), m)
	flashPart.Shape = Enum.PartType.Ball
	flashPart.Material = Enum.Material.Neon
	flashPart.Transparency = 1
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 200, 120)
	flash.Range = 14
	flash.Brightness = 3
	flash.Enabled = false
	flash.Parent = if muzzle then muzzle else frame
	local aim = m:FindFirstChild("Aim", true) :: Attachment?
	local aimHeight = if aim then root.CFrame:PointToObjectSpace(aim.WorldPosition).Y else 0.6
	m.Parent = workspace.CurrentCamera
	return {
		weapon = weapon,
		def = def,
		model = m,
		root = root,
		frame = frame,
		motors = KeyframeClips.Motors(m),
		clips = clips,
		arms = arms,
		avatar = avatar,
		flash = flash,
		flashPart = flashPart,
		aimHeight = aimHeight,
	}
end

local function playClip(name: string, speed: number?)
	clip = name
	clipStart = os.clock()
	clipSpeed = speed or 1
	table.clear(firedMarkers)
end

-- Arma en la mano según los atributos que publica el servidor.
local function heldWeapon(): (string?, any)
	local slot = player:GetAttribute("HeldSlot")
	local raw = player:GetAttribute("Inventory")
	if type(slot) ~= "number" or slot <= 0 or type(raw) ~= "string" then
		return nil, nil
	end
	local id = string.split(raw, ",")[slot]
	local item = id and Items[id]
	local weapon = item and item.Weapon
	if item and item.Category ~= "Ammo" and type(weapon) == "string" and WCFG[weapon] then
		return weapon, WCFG[weapon]
	end
	return nil, nil
end

local function ammo(weapon: string): (number, number)
	local m, r = player:GetAttribute("Mag_" .. weapon), player:GetAttribute("Res_" .. weapon)
	return if type(m) == "number" then m else 0, if type(r) == "number" then r else 0
end

local function reloading(): boolean
	local u = player:GetAttribute("ReloadUntil")
	return type(u) == "number" and workspace:GetServerTimeNow() < u
end

local function canAct(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return view ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and player:GetAttribute("InRun") == true
		and player:GetAttribute("Hidden") ~= true
		and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or UserInputService.TouchEnabled)
end

local function requestReload()
	local v = view
	if not v or v.def.Melee or reloading() or os.clock() - reloadRequested < 0.5 then
		return
	end
	local mag, reserve = ammo(v.weapon)
	if mag >= v.def.MagSize or reserve <= 0 then
		return
	end
	reloadRequested = os.clock()
	weaponReload:FireServer()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function impactSpark(at: Vector3, normal: Vector3, enemy: boolean)
	local p = Instance.new("Part")
	p.Size = Vector3.new(0.25, 0.25, 0.25)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = if enemy then Color3.fromRGB(150, 30, 25) else Color3.fromRGB(255, 220, 150)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(at + normal * 0.05)
	p.Parent = workspace.CurrentCamera
	task.delay(0.08, function()
		p:Destroy()
	end)
end

local function shotExclude(camera: Camera)
	local exclude: { Instance } = { camera }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	for _, name in { "RunLoot", "RunThrown" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(exclude, f)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
end

-- Dirección aleatoria dentro de un cono (solo para las chispas locales; el servidor tira sus propios perdigones).
local function coneDir(dir: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return dir
	end
	local angle = math.rad(degrees) * math.sqrt(math.random())
	return (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, 0, math.random() * math.pi * 2) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function fire()
	local v = view
	if not v or not canAct() then
		return
	end
	local isReloading = reloading()
	if isReloading and not v.def.ReloadPerShell then
		return
	end
	local now = os.clock()
	if now - lastShotAt < v.def.FireInterval then
		return
	end
	local camera = workspace.CurrentCamera
	local origin = camera.CFrame.Position
	local dir = camera.CFrame.LookVector
	-- Cuerpo a cuerpo: clip de ataque; el golpe lo resuelve el servidor en el marcador Contact (marca con WeaponHit).
	if v.def.Melee then
		lastShotAt = now
		weaponFire:FireServer(origin, dir)
		playClip(v.def.AttackClip or "Slash")
		playSound(v.def.Sounds.Swing, 0.7)
		return
	end
	local mag = ammo(v.weapon)
	if mag <= 0 then
		lastShotAt = now
		playSound(v.def.Sounds.Empty, 0.6)
		requestReload()
		return
	end
	lastShotAt = now
	local aimingNow = aiming > 0.5
	weaponFire:FireServer(origin, dir, aimingNow)
	playSound(v.def.Sounds.Fire, 0.9)
	playClip("Fire")
	recoilBack += v.def.RecoilKick
	recoilPitch += v.def.RecoilPitch * (if aimingNow then 0.6 else 1)
	-- Impactos locales inmediatos (el daño y la marca los decide el servidor).
	shotExclude(camera)
	local cone = (v.def.Spread or 0) * (if aimingNow then v.def.AimSpread or 1 else 1)
	local enemies = workspace:FindFirstChild("Enemies")
	for _ = 1, v.def.Pellets or 1 do
		local result = workspace:Raycast(origin, coneDir(dir, cone) * v.def.Range, rayParams)
		if result then
			impactSpark(result.Position, result.Normal, enemies ~= nil and result.Instance:IsDescendantOf(enemies))
		end
	end
end

-- Confirmación del servidor: marca y sonido de acierto.
weaponHit.OnClientEvent:Connect(function(kind: string)
	showHit(kind)
	-- Cuerpo a cuerpo: el golpe del arma (Cuchillo_Golpe...); armas de fuego: el acierto del usuario (bullet_hit, Config.Sfx.Hit).
	local v = view
	local meleeHit = v and v.def.Melee and v.def.Sounds.Hit
	playSound(meleeHit or Config.Sfx.Hit, if kind == "Kill" then 1 else 0.8)
end)

-- ===== Entrada =====
local touchTrigger = false -- botón «Disparar» mantenido (móvil)
local function onFireAction(_name: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		touchTrigger = true
		fire()
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		touchTrigger = false
	end
	return Enum.ContextActionResult.Pass
end
local function onReloadAction(_name: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin and canAct() then
		requestReload()
	end
	return Enum.ContextActionResult.Pass
end

local aimHeld = false
local triggerHeld = false -- clic mantenido: las automáticas siguen disparando
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not view then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		triggerHeld = true
		fire()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		aimHeld = true
	elseif input.KeyCode == Enum.KeyCode.R and canAct() then
		requestReload()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		aimHeld = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerHeld = false
	end
end)

local touchBound = false
local function setTouchButtons(on: boolean)
	if on == touchBound or not UserInputService.TouchEnabled then
		return
	end
	touchBound = on
	if on then
		ContextActionService:BindAction("WeaponFire", onFireAction, true)
		ContextActionService:SetTitle("WeaponFire", "Disparar")
		ContextActionService:SetPosition("WeaponFire", UDim2.new(1, -170, 1, -170))
		ContextActionService:BindAction("WeaponReload", onReloadAction, true)
		ContextActionService:SetTitle("WeaponReload", "Recargar")
		ContextActionService:SetPosition("WeaponReload", UDim2.new(1, -240, 1, -110))
	else
		ContextActionService:UnbindAction("WeaponFire")
		ContextActionService:UnbindAction("WeaponReload")
	end
end

-- ===== Disparos de los demás =====
weaponShot.OnClientEvent:Connect(function(shooter: Player, weapon: string, from: Vector3, hits: { Vector3 })
	if shooter == player then
		return
	end
	local character = shooter.Character
	local held = character and character:FindFirstChild("HeldItem")
	local at = if held and held:IsA("Model") and held.PrimaryPart then held.PrimaryPart else (character and character:FindFirstChild("Head"))
	local def = WCFG[weapon]
	if type(def) ~= "table" or not def.Sounds or not def.Sounds.Fire then
		def = WCFG.Pistola
	end
	if at and at:IsA("BasePart") then
		playSound(def.Sounds.Fire, 0.9, at)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 200, 120)
		light.Range = 14
		light.Brightness = 3
		light.Parent = at
		task.delay(0.05, function()
			light:Destroy()
		end)
	end
	if type(hits) == "table" then
		for i, hit in hits do
			if i > 16 then
				break
			end
			if typeof(hit) == "Vector3" then
				impactSpark(hit, (from - hit).Unit, false)
			end
		end
	end
end)

-- ===== Dibujo =====
local function hideOwnArms(hide: boolean)
	local character = player.Character
	if not character then
		return
	end
	for _, name in ARM_PARTS do
		local p = character:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.LocalTransparencyModifier = if hide then 1 else p.LocalTransparencyModifier
		end
	end
	-- Ropa en capas (WrapLayer) y accesorios de los brazos: taparían la vista del arma. FirstPersonBody los repone al guardarla.
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local att = handle:FindFirstChildWhichIsA("Attachment")
				local onArm = att ~= nil and (att.Name:find("Shoulder") or att.Name:find("Elbow") or att.Name:find("Wrist") or att.Name:find("Hand")) ~= nil
				if hide and (onArm or handle:FindFirstChildOfClass("WrapLayer")) then
					handle.LocalTransparencyModifier = 1
				end
			end
		end
	end
	local held = character:FindFirstChild("HeldItem")
	if held then
		for _, d in held:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = if hide then 1 else 0
			end
		end
	end
end

-- Coloca un antebrazo: de la mano hacia el codo (dirección en espacio de cámara).
local function placeArm(hand: BasePart, fore: BasePart, handCF: CFrame, camCF: CFrame, elbowDir: Vector3)
	hand.CFrame = handCF
	local dir = camCF:VectorToWorldSpace(elbowDir.Unit)
	local half = fore.Size.Z / 2
	local center = handCF.Position + dir * (half + hand.Size.Z * 0.3)
	fore.CFrame = CFrame.lookAt(center, center + dir, camCF.UpVector)
end

local wasHolding = false
RunService:BindToRenderStep("WeaponView", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local weapon, def = heldWeapon()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = humanoid ~= nil and humanoid.Health > 0
	local show = weapon ~= nil and alive and player:GetAttribute("InRun") == true
	if show and (not view or view.weapon ~= weapon) then
		destroyView()
		view = buildView(weapon :: string, def)
		drawT = 0
		playClip("Idle")
		if view then
			playSound(def.Sounds.Slide, 0.6)
		end
	elseif not show and view then
		destroyView()
	end
	if wasHolding ~= (view ~= nil) then
		wasHolding = view ~= nil
		setTouchButtons(wasHolding)
		if not wasHolding then
			hideOwnArms(false)
		end
	end
	hitMarker.Visible = os.clock() < hitUntil
	local v = view
	if not v then
		return
	end
	hideOwnArms(true)
	gui.Enabled = true

	-- Munición y recarga (el cuerpo a cuerpo no tiene).
	local isReloading = reloading()
	local label = v.def.Label or string.upper(v.weapon)
	if v.def.Melee then
		magLabel.Text = "—"
		magLabel.TextColor3 = S.PAPER
		reserveLabel.Text = ""
		weaponLabel.Text = label .. " · [CLIC] ATACAR"
		weaponLabel.TextColor3 = S.DIM
	else
		local mag, reserve = ammo(v.weapon)
		magLabel.Text = tostring(mag)
		magLabel.TextColor3 = if mag == 0 then S.RED elseif mag <= v.def.MagSize * 0.25 then S.AMBER else S.PAPER
		reserveLabel.Text = "/ " .. reserve
		weaponLabel.Text = if isReloading then "RECARGANDO…" elseif mag == 0 and reserve == 0 then "SIN MUNICIÓN" else label .. " · [R] RECARGAR"
		weaponLabel.TextColor3 = if isReloading then S.AMBER elseif mag == 0 and reserve == 0 then S.RED else S.DIM
	end
	-- Automáticas: mantener el clic (o el botón táctil) sigue disparando.
	if v.def.Auto and (triggerHeld or touchTrigger) then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or touchTrigger then
			fire()
		else
			triggerHeld = false
		end
	end
	if isReloading and clip ~= "Reload" and clip ~= "Fire" then
		local rc0 = v.clips.Reload
		if not v.def.ReloadPerShell and not (rc0 and rc0.markers.MagazineOut) then
			playSound(v.def.Sounds.MagOut, 0.7) -- el clip no marca cuándo sale el cargador: al empezar
		end
		local rc = v.clips.Reload
		playClip("Reload", if rc and rc.length > 0 then rc.length / v.def.ReloadSeconds else 1)
	elseif not isReloading and clip == "Reload" then
		playClip("Idle")
	end

	-- Animación del arma.
	local current = v.clips[clip]
	local t = (os.clock() - clipStart) * clipSpeed
	if current and not current.loop and t >= current.length then
		-- Escopeta: tras el disparo, la corredera (Cycle); luego reposo.
		local nextClip = if clip == "Fire" and v.def.CycleClip and v.clips[v.def.CycleClip] then v.def.CycleClip else "Idle"
		playClip(nextClip)
		current = v.clips[nextClip]
		t = 0
	end
	if current then
		for name, motor in v.motors do
			motor.Transform = KeyframeClips.Sample(current, t, name)
		end
		for marker, at in current.markers do
			if not firedMarkers[marker] and t >= at then
				firedMarkers[marker] = true
				if marker == "MuzzleFX" then
					v.flash.Enabled = true
					v.flashPart.Transparency = 0.1
					task.delay(0.05, function()
						v.flash.Enabled = false
						v.flashPart.Transparency = 1
					end)
				elseif marker == "MagazineOut" then
					playSound(v.def.Sounds.MagOut, 0.7)
				elseif marker == "MagazineIn" then
					playSound(v.def.Sounds.MagIn, 0.7)
				elseif marker == "ReloadBeat" then
					playSound(v.def.Sounds.Shell or v.def.Sounds.MagIn, 0.7)
				elseif marker == "CycleBeat" then
					playSound(v.def.Sounds.Cycle or v.def.Sounds.Slide, 0.7)
				end
			end
		end
		if clip == "Reload" and not v.def.ReloadPerShell and not firedMarkers.SlideBack and t >= current.length * 0.9 then
			firedMarkers.SlideBack = true
			playSound(v.def.Sounds.Slide, 0.6)
		end
	end

	-- Posición: cadera o apuntando, sacar, balanceo por giro de cámara y retroceso.
	local camera = workspace.CurrentCamera
	local camCF = camera.CFrame
	local canAim = aimHeld and not v.def.Melee and canAct() and not isReloading
	aiming += ((if canAim then 1 else 0) - aiming) * (1 - math.exp(-14 * dt))
	drawT = math.min(drawT + dt / 0.3, 1)
	local look = camCF.LookVector
	if lastCamLook then
		local d = camCF:VectorToObjectSpace(lastCamLook)
		swayX = math.clamp(swayX + d.X * 2.2, -0.12, 0.12)
		swayY = math.clamp(swayY + d.Y * 2.2, -0.12, 0.12)
	end
	lastCamLook = look
	local decay = 1 - math.exp(-10 * dt)
	swayX -= swayX * decay
	swayY -= swayY * decay
	recoilBack -= recoilBack * (1 - math.exp(-16 * dt))
	recoilPitch -= recoilPitch * (1 - math.exp(-12 * dt))
	local aimOffset = if v.def.AimOffset then Vector3.new(0, -v.aimHeight, v.def.AimOffset.Z) else v.def.HipOffset -- sin mira (cuerpo a cuerpo)
	local offset = v.def.HipOffset:Lerp(aimOffset, aiming)
	local sway = (1 - aiming * 0.7)
	local drawDrop = (1 - drawT) ^ 2 * 0.8
	local cf = camCF
		* CFrame.new(offset + Vector3.new(swayX * sway, swayY * sway - drawDrop, recoilBack))
		* CFrame.Angles(math.rad(recoilPitch) + swayY * 0.6 * sway, swayX * 0.6 * sway, 0)
	local hold = v.def.HoldAngles
	if hold then -- la empuñadura está en el origen del modelo: girar aquí la deja en la mano
		cf *= CFrame.Angles(math.rad(hold.X), math.rad(hold.Y), math.rad(hold.Z))
	end
	v.root.CFrame = cf

	-- Brazos: mano derecha en la empuñadura, izquierda en el apoyo.
	local rg = v.frame:FindFirstChild("RightGripAttachment") :: Attachment?
	local sg = v.frame:FindFirstChild("SupportGripAttachment") :: Attachment?
	local av = v.avatar
	if av then
		local A = WCFG.Arms.Avatar
		local rElbow, lElbow, rTwist, lTwist = A.RightElbow, A.LeftElbow, A.RightTwist, A.LeftTwist
		if RunService:IsStudio() then -- ajuste en vivo: atributos DebugElbowR/L (Vector3) y DebugTwistR/L (grados)
			local v1, v2 = player:GetAttribute("DebugElbowR"), player:GetAttribute("DebugElbowL")
			local t1, t2 = player:GetAttribute("DebugTwistR"), player:GetAttribute("DebugTwistL")
			rElbow = if typeof(v1) == "Vector3" then v1 else rElbow
			lElbow = if typeof(v2) == "Vector3" then v2 else lElbow
			rTwist = if type(t1) == "number" then t1 else rTwist
			lTwist = if type(t2) == "number" then t2 else lTwist
		end
		if rg then
			placeAvatarSide(av.right, rg.WorldCFrame, rElbow, rTwist)
		end
		-- Sin apoyo (cuchillo): la mano izquierda no se ve.
		av.left.hand.LocalTransparencyModifier = if sg then 0 else 1
		av.left.fore.LocalTransparencyModifier = if sg then 0 else 1
		if sg then
			placeAvatarSide(av.left, sg.WorldCFrame, lElbow, lTwist)
		end
	else
		if rg then
			placeArm(v.arms.RightHand, v.arms.RightFore, rg.WorldCFrame, camCF, Vector3.new(0.35, -0.75, 1))
		end
		v.arms.LeftHand.Transparency = if sg then 0 else 1
		v.arms.LeftFore.Transparency = if sg then 0 else 1
		if sg then
			placeArm(v.arms.LeftHand, v.arms.LeftFore, sg.WorldCFrame, camCF, Vector3.new(-0.55, -0.8, 0.9))
		end
	end
	local mz = v.frame:FindFirstChild("Muzzle")
	v.flashPart.CFrame = if mz and mz:IsA("Attachment") then mz.WorldCFrame else v.frame.CFrame
end)

player.CharacterAdded:Connect(function()
	destroyView()
end)
