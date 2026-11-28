--!strict
-- Última medición de conectividad de MapNav en Studio.
local LevelState = {
	nav = nil :: any,
	container = nil :: Instance?, -- mapa activo
	entry = nil :: Vector3?,
}

return LevelState
