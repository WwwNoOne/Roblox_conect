--!strict
-- Ambiente de la instalación abandonada (salas decoradas con el kit de ForgeGUI):
--  * lámparas de jaula (etiqueta "LamparaInstalacion", atributo Parpadeo) que parpadean de vez en cuando;
-- (2026-11-28: se retiraron el bucle de estática «Ambiente_Instalacion» y los gemidos de tubería aleatorios, a petición del
-- usuario; solo queda el parpadeo.)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))


-- ===== Lámparas que parpadean =====
type Lamp = { light: PointLight, base: number, nextAt: number, offUntil: number }
local lamps: { [Instance]: Lamp } = {}

local function addLamp(inst: Instance)
	if inst:GetAttribute("Parpadeo") ~= true then
		return
	end
	local light = inst:FindFirstChildWhichIsA("PointLight", true)
	if light then
		lamps[inst] = { light = light, base = light.Brightness, nextAt = os.clock() + math.random() * 6, offUntil = 0 }
	end
end
for _, inst in CollectionService:GetTagged("LamparaInstalacion") do
	addLamp(inst)
end
CollectionService:GetInstanceAddedSignal("LamparaInstalacion"):Connect(addLamp)
CollectionService:GetInstanceRemovedSignal("LamparaInstalacion"):Connect(function(inst)
	lamps[inst] = nil
end)

-- Factor de energía del sector (SectorLighting.client lo deja en el atributo PowerScale; nil = sin sectores).
local function scaleOf(light: Light): number
	local v = light:GetAttribute("PowerScale")
	return if type(v) == "number" then v else 1
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for inst, l in lamps do
		if not inst.Parent then
			lamps[inst] = nil
		elseif now < l.offUntil then
			l.light.Brightness = l.base * scaleOf(l.light) * (if math.random() < 0.5 then 0.05 else 0.6)
		elseif now >= l.nextAt then
			-- ráfaga corta de parpadeo y luego varios segundos estable
			l.offUntil = now + 0.15 + math.random() * 0.5
			l.nextAt = l.offUntil + 2 + math.random() * 7
		else
			l.light.Brightness = l.base * scaleOf(l.light)
		end
	end
end)
