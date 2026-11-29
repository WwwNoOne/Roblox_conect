--!strict
-- Reproduce los KeyframeSequence de Codex (carpetas ClipsEditables) sin subir animaciones a Roblox: se leen las poses y se
-- escriben en Motor6D.Transform. Lo usan EnemyAnimator (zombis) y WeaponClient (pistola). Interpolación lineal, como los clips.
local KeyframeClips = {}

export type Key = { t: number, poses: { [string]: CFrame } }
-- markers: nombre -> tiempo (el último si se repite); cues: todos los marcadores en orden, con su Value (p. ej. el sonido).
export type Cue = { t: number, name: string, value: string }
export type Clip = { length: number, loop: boolean, keys: { Key }, markers: { [string]: number }, cues: { Cue } }
export type Clips = { [string]: Clip }

function KeyframeClips.Load(folder: Instance): Clips
	local out: Clips = {}
	for _, ks in folder:GetChildren() do
		if ks:IsA("KeyframeSequence") then
			local keys: { Key } = {}
			local markers: { [string]: number } = {}
			local cues: { Cue } = {}
			for _, kf in ks:GetKeyframes() do
				local k = kf :: Keyframe
				local poses: { [string]: CFrame } = {}
				for _, pose in k:GetDescendants() do
					if pose:IsA("Pose") then
						poses[pose.Name] = pose.CFrame
					end
				end
				for _, m in k:GetMarkers() do
					markers[m.Name] = k.Time
					table.insert(cues, { t = k.Time, name = m.Name, value = (m :: KeyframeMarker).Value })
				end
				table.insert(keys, { t = k.Time, poses = poses })
			end
			table.sort(keys, function(a, b)
				return a.t < b.t
			end)
			table.sort(cues, function(a, b)
				return a.t < b.t
			end)
			out[ks.Name] = { length = if #keys > 0 then keys[#keys].t else 0, loop = ks.Loop, keys = keys, markers = markers, cues = cues }
		end
	end
	return out
end

-- Pose de `part` (nombre del Part1 del Motor6D) en el instante t.
function KeyframeClips.Sample(clip: Clip, t: number, part: string): CFrame
	local keys = clip.keys
	if #keys == 0 then
		return CFrame.identity
	end
	if clip.loop and clip.length > 0 then
		t %= clip.length
	else
		t = math.clamp(t, 0, clip.length)
	end
	for i = 2, #keys do
		local b = keys[i]
		if t <= b.t then
			local a = keys[i - 1]
			local ca = a.poses[part] or CFrame.identity
			local cb = b.poses[part] or CFrame.identity
			local span = b.t - a.t
			return if span > 0 then ca:Lerp(cb, (t - a.t) / span) else cb
		end
	end
	return keys[#keys].poses[part] or CFrame.identity
end

-- Motor6D del modelo indexados por el nombre de su Part1.
function KeyframeClips.Motors(model: Instance): { [string]: Motor6D }
	local motors: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 then
			motors[d.Part1.Name] = d
		end
	end
	return motors
end

return KeyframeClips
