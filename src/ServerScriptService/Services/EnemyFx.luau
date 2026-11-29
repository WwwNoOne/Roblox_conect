--!strict
-- Avisos en el suelo de las habilidades de enemigos y jefes (Workspace.EnemyFx): un disco o una franja de neón que se intensifica
-- durante el aviso y se apaga al soltar el golpe. Los usan WaveService y BossService.
local TweenService = game:GetService("TweenService")

local EnemyFx = {}

local folder = workspace:FindFirstChild("EnemyFx") or Instance.new("Folder")
folder.Name = "EnemyFx"
folder.Parent = workspace
EnemyFx.Folder = folder

local function base(color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "Aviso"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.85
	return part
end

local function rise(part: BasePart, windup: number)
	part.Parent = folder
	TweenService:Create(part, TweenInfo.new(math.max(windup, 0.05), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 0.45 }):Play()
end

-- Disco de radio `radius` centrado en `center` (a ras de suelo).
function EnemyFx.Disc(center: Vector3, radius: number, color: Color3, windup: number): BasePart
	local part = base(color)
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.1, radius * 2, radius * 2)
	part.CFrame = CFrame.new(center + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	rise(part, windup)
	return part
end

-- Franja de width × length que sale de `origin` (a ras de suelo) hacia su LookVector.
function EnemyFx.Strip(origin: CFrame, width: number, length: number, color: Color3, windup: number): BasePart
	local part = base(color)
	part.Size = Vector3.new(width, 0.1, length)
	part.CFrame = origin * CFrame.new(0, 0.06, -length / 2)
	rise(part, windup)
	return part
end

function EnemyFx.FadeOut(part: BasePart, seconds: number)
	part.Transparency = 0.15
	local tw = TweenService:Create(part, TweenInfo.new(seconds), { Transparency = 1 })
	tw.Completed:Once(function()
		part:Destroy()
	end)
	tw:Play()
end

function EnemyFx.Clear()
	folder:ClearAllChildren()
end

return EnemyFx
