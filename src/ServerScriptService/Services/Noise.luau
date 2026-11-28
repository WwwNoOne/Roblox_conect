--!strict
-- Señal compartida de ruidos del mundo, como generadores y cajas fuertes.
local Noise = {}

local emitted = Instance.new("BindableEvent")
Noise.Emitted = emitted.Event -- (position: Vector3, radius: number, source: string)

function Noise.Emit(position: Vector3, radius: number, source: string)
	emitted:Fire(position, radius, source)
end

return Noise
