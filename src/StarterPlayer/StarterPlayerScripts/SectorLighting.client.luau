--!strict
-- Iluminación por sectores (GDD §3 «Iluminación mixta», Config.Power). Solo visual y local; el estado lo publica el servidor:
--   * ReplicatedStorage.PowerGrid: un Vector3Value por generador colocado (posición) con el atributo Powered.
--   * Workspace.PowerRestored: energía requerida completa = alerta roja hasta que el ascensor baja.
-- Cada luz del mapa cargado (Workspace.Maps) pertenece al generador más cercano. Sin energía su sector queda a oscuras salvo los
-- circuitos principales (una fracción fija de luces, tenues y algunas intermitentes). Reparado, vuelve la luz original. En alerta,
-- las luces encendidas laten en rojo. Sin sectores (lobby, Parada, viaje) todo queda como en el mapa.
-- Las lámparas que ya parpadea FacilityAmbience (etiqueta LamparaInstalacion) reciben el factor en el atributo PowerScale.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local P = Config.Power

local grid = ReplicatedStorage:WaitForChild("PowerGrid", 60)
local maps = workspace:WaitForChild("Maps", 60)
if not grid or not maps then
	return
end

type Entry = {
	light: Light,
	base: number,
	color: Color3,
	main: boolean, -- circuito principal: sigue tenue sin energía
	flicker: boolean,
	managed: boolean, -- lo parpadea FacilityAmbience: se le pasa el factor por atributo
	part: BasePart?, -- tubo de neón que la contiene (se apaga y se tiñe con la luz)
	partColor: Color3?,
	partMaterial: Enum.Material?,
	sector: string?,
	lastFactor: number,
	lastAlert: boolean,
	burstUntil: number,
	nextBurst: number,
}

type Sector = { name: string, pos: Vector3, powered: boolean }

local entries: { [Light]: Entry } = {}
local sectors: { Sector } = {}
local OFF_COLOR = Color3.fromRGB(40, 40, 38)

-- Hash estable por posición: todos los clientes eligen las mismas luces como circuito principal.
local function hash(v: Vector3, salt: number): number
	local x = math.sin(v.X * 12.9898 + v.Y * 37.719 + v.Z * 78.233 + salt) * 43758.5453
	return x - math.floor(x)
end

local function positionOf(light: Light): Vector3?
	local parent = light.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return nil
end

local function isManaged(light: Light): boolean
	local node: Instance? = light.Parent
	while node and node ~= maps do
		if CollectionService:HasTag(node, "LamparaInstalacion") and node:GetAttribute("Parpadeo") == true then
			return node:FindFirstChildWhichIsA("PointLight", true) == light
		end
		node = node.Parent
	end
	return false
end

local function nearestSector(pos: Vector3): string?
	local best, bestD = nil, math.huge
	for _, s in sectors do
		local d = (s.pos - pos).Magnitude
		if d < bestD then
			best, bestD = s.name, d
		end
	end
	return best
end

local function track(inst: Instance)
	if not inst:IsA("Light") or entries[inst] then
		return
	end
	local pos = positionOf(inst)
	if not pos then
		return
	end
	local parent = inst.Parent
	local neon = if parent and parent:IsA("BasePart") and parent.Material == Enum.Material.Neon then parent else nil
	entries[inst] = {
		light = inst,
		base = inst.Brightness,
		color = inst.Color,
		main = hash(pos, 0) < P.MainCircuitFraction,
		flicker = hash(pos, 1.7) < P.FlickerChance,
		managed = isManaged(inst),
		part = neon,
		partColor = if neon then neon.Color else nil,
		partMaterial = if neon then neon.Material else nil,
		sector = nearestSector(pos),
		lastFactor = -1,
		lastAlert = false,
		burstUntil = 0,
		nextBurst = os.clock() + math.random() * 4,
	}
end

local function restore(e: Entry)
	if e.managed then
		e.light:SetAttribute("PowerScale", nil)
	else
		e.light.Brightness = e.base
	end
	e.light.Color = e.color
	if e.part and e.partColor and e.partMaterial then
		e.part.Color = e.partColor
		e.part.Material = e.partMaterial
	end
	e.lastFactor = -1
	e.lastAlert = false
end

local function untrack(inst: Instance)
	local e = entries[inst :: Light]
	if e then
		entries[inst :: Light] = nil
	end
end

local function rebuildSectors()
	table.clear(sectors)
	for _, v in grid:GetChildren() do
		if v:IsA("Vector3Value") then
			table.insert(sectors, { name = v.Name, pos = v.Value, powered = v:GetAttribute("Powered") == true })
		end
	end
	for _, e in entries do
		local pos = positionOf(e.light)
		e.sector = if pos then nearestSector(pos) else nil
		if #sectors == 0 then
			restore(e)
		end
	end
end

local function watchSector(v: Instance)
	v:GetAttributeChangedSignal("Powered"):Connect(function()
		for _, s in sectors do
			if s.name == v.Name then
				s.powered = v:GetAttribute("Powered") == true
			end
		end
	end)
end

for _, d in maps:GetDescendants() do
	track(d)
end
maps.DescendantAdded:Connect(function(d)
	if d:IsA("Light") then
		task.defer(track, d) -- tras replicarse sus propiedades
	end
end)
maps.DescendantRemoving:Connect(untrack)

for _, v in grid:GetChildren() do
	watchSector(v)
end
local pending = false
local function scheduleRebuild()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		rebuildSectors()
	end)
end
grid.ChildAdded:Connect(function(v)
	watchSector(v)
	scheduleRebuild()
end)
grid.ChildRemoved:Connect(scheduleRebuild)
rebuildSectors()

local function poweredOf(name: string?): boolean
	for _, s in sectors do
		if s.name == name then
			return s.powered
		end
	end
	return false
end

local function apply(e: Entry, factor: number, alert: boolean)
	if e.managed then
		e.light:SetAttribute("PowerScale", factor)
	else
		e.light.Brightness = e.base * factor
	end
	if alert ~= e.lastAlert or e.lastFactor < 0 then
		e.light.Color = if alert then P.AlertColor else e.color
	end
	local part = e.part
	if part and e.partColor and e.partMaterial then
		local lit = factor > 0.02
		part.Material = if lit then e.partMaterial else Enum.Material.SmoothPlastic
		part.Color = if not lit then OFF_COLOR elseif alert then P.AlertColor else e.partColor
	end
	e.lastFactor = factor
	e.lastAlert = alert
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 20 then
		return
	end
	acc = 0
	if #sectors == 0 then
		return
	end
	local now = os.clock()
	local alert = workspace:GetAttribute("PowerRestored") == true
	local pulse = 1
	if alert then
		local wave = 0.5 + 0.5 * math.cos(now * 2 * math.pi / P.AlertPulseSeconds)
		pulse = P.AlertPulseMin + (1 - P.AlertPulseMin) * wave
	end
	for light, e in entries do
		if not light.Parent then
			entries[light] = nil
			continue
		end
		local factor
		if poweredOf(e.sector) then
			factor = 1
		elseif e.main then
			factor = P.DimFactor
			if e.flicker then
				if now >= e.nextBurst then
					e.burstUntil = now + 0.15 + math.random() * 0.45
					e.nextBurst = e.burstUntil + 1.5 + math.random() * 5
				end
				if now < e.burstUntil then
					factor *= if math.random() < 0.5 then 0.1 else 0.8
				end
			end
		else
			factor = 0
		end
		if alert and factor > 0 then
			factor *= pulse
		end
		-- Solo escribe si cambia (las fijas se quedan quietas; laten o parpadean las que toca).
		if math.abs(factor - e.lastFactor) > 0.01 or alert ~= e.lastAlert then
			apply(e, factor, alert)
		end
	end
end)
