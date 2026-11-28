--!strict
-- Música de lobby y exploración.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local SoundService = game:GetService('SoundService')
local TweenService = game:GetService('TweenService')
local Config = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('Config'))
local M = Config.Audio.Music
local updateHud = ReplicatedStorage:WaitForChild('Remotes'):WaitForChild('UpdateHUD') :: RemoteEvent
local player = Players.LocalPlayer
local function findTrack(name: string): Sound?
	local root = workspace:FindFirstChild('sonidos')
	if not root then return nil end
	for _, d in root:GetDescendants() do
		if d:IsA('Sound') and string.lower(d.Name) == string.lower(name) then return d end
	end
	return nil
end
local current: Sound? = nil
local currentName: string? = nil
local currentGain = 1
local state: string? = nil
local zone = 0
local function fadeOut(sound: Sound)
	local tween = TweenService:Create(sound,TweenInfo.new(M.FadeSeconds),{Volume=0})
	tween.Completed:Once(function() sound:Destroy() end)
	tween:Play()
end
local function setTrack(name: string?)
	if name == currentName and (name == nil or current ~= nil) then return end
	currentName = name
	if current then fadeOut(current);current=nil end
	if not name then return end
	local template = findTrack(name)
	if not template then return end -- Retry on refresh if assets replicate late.
	local sound = template:Clone()
	sound.Name='Music_'..name;sound.Looped=true;sound.Volume=0;sound.Parent=SoundService
	currentGain=tonumber(template:GetAttribute('MixGain')) or 1
	sound:Play();current=sound
end
local function refresh()
	if player:GetAttribute('InRun') ~= true then setTrack(M.Lobby)
	elseif state == 'Level' then
		local stage=(Config.Run.Stages :: any)[zone]
		setTrack(stage and (M.Levels :: any)[stage.Map])
	else setTrack(nil) end
end
updateHud.OnClientEvent:Connect(function(payload: any)
	state=payload.runState;zone=payload.zone or 0;refresh()
end)
player:GetAttributeChangedSignal('InRun'):Connect(function()
	if player:GetAttribute('InRun') ~= true then state=nil;zone=0 end
	refresh()
end)
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
	elapsed+=dt
	if elapsed>=0.2 then
		elapsed=0
		refresh()
	end
	if current then
		local target=M.Volume*currentGain
		current.Volume+=(target-current.Volume)*(1-math.exp(-dt/M.FadeSeconds))
	end
end)
task.spawn(function()
	workspace:WaitForChild('sonidos',10);refresh()
end)
