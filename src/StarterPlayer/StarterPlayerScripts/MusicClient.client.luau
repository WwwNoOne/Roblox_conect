--!strict
-- Música y ambiente por contexto (Config.Audio). Dos capas en bucle que se cruzan con fundido:
--   * Música: lobby, ascensor bajando (Descending), Parada (Stopover) y una pista por nivel.
--   * Ambiente: zumbido bajo la música en los niveles y en la Parada.
-- Las pistas son Sound de Workspace.sonidos (cualquier subcarpeta), buscadas por nombre sin distinguir mayúsculas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local A = Config.Audio :: any
local M = A.Music
local updateHud = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("UpdateHUD") :: RemoteEvent
local player = Players.LocalPlayer

local function findTrack(name: string): Sound?
	local root = workspace:FindFirstChild("sonidos")
	if not root then
		return nil
	end
	local lower = string.lower(name)
	for _, d in root:GetDescendants() do
		if d:IsA("Sound") and string.lower(d.Name) == lower then
			return d
		end
	end
	return nil
end

type Layer = { name: string?, sound: Sound?, gain: number, volume: number }
local music: Layer = { name = nil, sound = nil, gain = 1, volume = M.Volume }
local ambience: Layer = { name = nil, sound = nil, gain = 1, volume = A.Ambience.Volume }

local function fadeOut(sound: Sound)
	local tween = TweenService:Create(sound, TweenInfo.new(M.FadeSeconds), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function setTrack(layer: Layer, name: string?)
	if name == layer.name and (name == nil or layer.sound ~= nil) then
		return
	end
	layer.name = name
	if layer.sound then
		fadeOut(layer.sound)
		layer.sound = nil
	end
	if not name then
		return
	end
	local template = findTrack(name)
	if not template then
		return -- se reintenta en el siguiente refresco (los sonidos pueden replicarse tarde)
	end
	local sound = template:Clone()
	sound.Name = "Music_" .. name
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	layer.gain = tonumber(template:GetAttribute("MixGain")) or 1
	sound:Play()
	layer.sound = sound
end

local state: string? = nil
local zone = 0

local function refresh()
	if player:GetAttribute("InRun") ~= true then
		setTrack(music, M.Lobby)
		setTrack(ambience, nil)
	elseif state == "Level" then
		local stage = (Config.Run.Stages :: any)[zone]
		setTrack(music, stage and (M.Levels :: any)[stage.Map])
		setTrack(ambience, A.Ambience.Level)
	elseif state == "Stopover" then
		setTrack(music, M.Stopover)
		setTrack(ambience, A.Ambience.Stopover)
	elseif state == "Descending" then
		setTrack(music, M.Descending)
		setTrack(ambience, nil)
	else
		setTrack(music, nil)
		setTrack(ambience, nil)
	end
end

updateHud.OnClientEvent:Connect(function(payload: any)
	state = payload.runState
	zone = payload.zone or 0
	refresh()
end)
player:GetAttributeChangedSignal("InRun"):Connect(function()
	if player:GetAttribute("InRun") ~= true then
		state = nil
		zone = 0
	end
	refresh()
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed >= 0.2 then
		elapsed = 0
		refresh()
	end
	local k = 1 - math.exp(-dt / M.FadeSeconds)
	for _, layer in { music, ambience } do
		local s = layer.sound
		if s then
			s.Volume += (layer.volume * layer.gain - s.Volume) * k
		end
	end
end)

task.spawn(function()
	workspace:WaitForChild("sonidos", 10)
	refresh()
end)
