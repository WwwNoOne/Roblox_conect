--!strict
-- Pantallas de carga del ascensor durante el viaje entre pisos (decisión 29/11, diseño del usuario: ReplicatedStorage.Shared
-- CargaAscensor / CargaAscensorTienda). DescentFx(phase, zone) llega de ElevatorService:
--   * "Start": el ascensor parte desde la etapa `zone`. Si la siguiente es la Parada se muestra CargaAscensorTienda («RUMBO A LA
--     PARADA», clip DescensoYLlegada estirado al viaje: la llegada coincide con el final); si no, CargaAscensor («DESCENDIENDO»,
--     clip Descenso en bucle). La barra y el porcentaje siguen Config.Run.TravelSeconds.
--   * "End": llega; barra al 100 % y fundido de salida.
-- Los clips son KeyframeSequence de la carpeta Rig.ClipsEditables (sin subir animaciones): KeyframeClips escribe Motor6D.Transform.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KeyframeClips = require(Shared:WaitForChild("KeyframeClips"))
local descentFx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DescentFx") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FADE_IN = 0.6
local FADE_OUT = 0.9

type Screen = {
	gui: ScreenGui,
	overlay: CanvasGroup,
	percent: TextLabel?,
	fill: Frame?,
	motors: { [string]: Motor6D },
	clip: KeyframeClips.Clip?,
	stretch: boolean, -- true: el clip dura todo el viaje (llegada al final); false: en bucle
	startedAt: number,
	ending: boolean,
}
local screen: Screen? = nil

local function destroyScreen(s: Screen)
	s.gui:Destroy()
	if screen == s then
		screen = nil
	end
end

local function show(toParada: boolean)
	if screen then
		destroyScreen(screen)
	end
	local template = Shared:FindFirstChild(if toParada then "CargaAscensorTienda" else "CargaAscensor")
	if not template or not template:IsA("ScreenGui") then
		return
	end
	local gui = template:Clone()
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local overlay = gui:FindFirstChild("Overlay") :: CanvasGroup
	local rig = gui:FindFirstChild("Rig", true)
	local clips = if rig and rig:FindFirstChild("ClipsEditables") then KeyframeClips.Load(rig:FindFirstChild("ClipsEditables") :: Instance) else {}
	local clip: KeyframeClips.Clip? = nil
	for _, c in clips do
		clip = c
		break
	end
	overlay.GroupTransparency = 1
	gui.Enabled = true
	gui.Parent = playerGui
	TweenService:Create(overlay, TweenInfo.new(FADE_IN), { GroupTransparency = 0 }):Play()
	screen = {
		gui = gui,
		overlay = overlay,
		percent = gui:FindFirstChild("Percent", true) :: TextLabel?,
		fill = gui:FindFirstChild("Fill", true) :: Frame?,
		motors = if rig then KeyframeClips.Motors(rig) else {},
		clip = clip,
		stretch = toParada,
		startedAt = os.clock(),
		ending = false,
	}
end

local function setProgress(s: Screen, p: number)
	p = math.clamp(p, 0, 1)
	if s.percent then
		s.percent.Text = string.format("%d%%", math.floor(p * 100))
	end
	if s.fill then
		s.fill.Size = UDim2.new(p, 0, s.fill.Size.Y.Scale, s.fill.Size.Y.Offset)
	end
end

local function hide()
	local s = screen
	if not s or s.ending then
		return
	end
	s.ending = true
	setProgress(s, 1)
	local tween = TweenService:Create(s.overlay, TweenInfo.new(FADE_OUT), { GroupTransparency = 1 })
	tween.Completed:Once(function()
		destroyScreen(s)
	end)
	tween:Play()
end

RunService.RenderStepped:Connect(function()
	local s = screen
	if not s then
		return
	end
	local elapsed = os.clock() - s.startedAt
	local travel = math.max(Config.Run.TravelSeconds, 0.1)
	if not s.ending then
		setProgress(s, elapsed / travel)
	end
	local clip = s.clip
	if clip and clip.length > 0 then
		local t = if s.stretch then math.min(elapsed / travel, 1) * clip.length else elapsed % clip.length
		for name, motor in s.motors do
			motor.Transform = KeyframeClips.Sample(clip, t, name)
		end
	end
end)

descentFx.OnClientEvent:Connect(function(phase: string, zone: number?)
	if phase == "Start" then
		local nextStage = (Config.Run.Stages :: any)[(zone or 0) + 1]
		show(nextStage ~= nil and nextStage.Kind == "Parada")
	elseif phase == "End" then
		hide()
	end
end)
