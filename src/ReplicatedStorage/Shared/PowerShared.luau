--!strict
-- Reglas de iluminación por sectores compartidas por servidor (cordura: ¿hay oscuridad total?) y cliente (SectorLighting).
local Config = require(script.Parent:WaitForChild("Config"))
local P = Config.Power

local PowerShared = {}

-- Hash estable por posición: todos eligen las mismas luces como circuito principal.
function PowerShared.Hash(v: Vector3, salt: number): number
	local x = math.sin(v.X * 12.9898 + v.Y * 37.719 + v.Z * 78.233 + salt) * 43758.5453
	return x - math.floor(x)
end

-- ¿Esta luz del mapa sigue tenue sin energía (circuito principal)?
function PowerShared.IsMain(pos: Vector3): boolean
	return PowerShared.Hash(pos, 0) < P.MainCircuitFraction
end

function PowerShared.Flickers(pos: Vector3): boolean
	return PowerShared.Hash(pos, 1.7) < P.FlickerChance
end

function PowerShared.LightPosition(light: Light): Vector3?
	local parent = light.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return nil
end

return PowerShared
