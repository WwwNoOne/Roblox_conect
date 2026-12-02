--!strict
-- Objetivos del piso en grande (decisión 2026-12-02): Config.Briefing.Delay segundos después de llegar a un nivel, en el centro de la
-- pantalla, durante Config.Briefing.Seconds. Lee los objetivos del payload de UpdateHUD (los mismos que el panel de energía):
-- generadores, bobina, terminal y jefe; al final, volver al ascensor y tirar de la palanca (o evacuar en el último piso).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local S = require(script.Parent:WaitForChild("HudStyle"))
local updateHud = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("UpdateHUD") :: RemoteEvent
local B = Config.Briefing

local player = Players.LocalPlayer

local gui = S.new("ScreenGui", { Name = "ObjectiveBriefing", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true, DisplayOrder = 25 }, player:WaitForChild("PlayerGui"))
local root = S.new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(640, 160), BackgroundTransparency = 1 }, gui)
S.fit(root, 360)
local panel = S.panel({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.25 }, root)
S.text({ Text = "OBJETIVOS DEL PISO", FontFace = S.MONO_BOLD, TextSize = 30, TextColor3 = S.AMBER, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 36) }, panel)
local list = S.text({
	Text = "",
	TextSize = 22,
	RichText = true,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(24, 72),
	Size = UDim2.new(1, -48, 1, -84),
}, panel)

local last: Types.HudPayload? = nil
local session = 0

local function lines(q: Types.HudPayload): { string }
	local out: { string } = {}
	local power = q.powerNeeded or 0
	if power > 0 then
		table.insert(out, string.format("Repara %d generador%s", power, if power == 1 then "" else "es"))
	end
	if (q.partNeeded or 0) > 0 then
		table.insert(out, "Encuentra la bobina e instálala en el ascensor")
	end
	if (q.hackNeeded or 0) > 0 then
		table.insert(out, "Hackea la terminal")
	end
	if (q.bossNeeded or 0) > 0 then
		table.insert(out, "Derrota al Investigador corrupto")
	end
	local final = (q.zone or 0) >= #Config.Run.Stages
	table.insert(out, if final then "Vuelve al ascensor y evacúa" else "Vuelve al ascensor y tira de la palanca para bajar")
	return out
end

local function show()
	session += 1
	local mine = session
	task.delay(B.Delay, function()
		local q = last
		if mine ~= session or not q or q.runState ~= "Level" or player:GetAttribute("InRun") ~= true then
			return
		end
		local text = {}
		for i, l in lines(q) do
			table.insert(text, string.format("%d.  %s", i, l))
		end
		list.Text = table.concat(text, "\n")
		root.Size = UDim2.fromOffset(640, 96 + #text * 30) -- el panel crece con los objetivos
		root.GroupTransparency = 1
		gui.Enabled = true
		TweenService:Create(root, TweenInfo.new(0.4), { GroupTransparency = 0 }):Play()
		task.wait(B.Seconds)
		if mine ~= session then
			return
		end
		local out = TweenService:Create(root, TweenInfo.new(0.8), { GroupTransparency = 1 })
		out:Play()
		out.Completed:Wait()
		if mine == session then
			gui.Enabled = false
		end
	end)
end

updateHud.OnClientEvent:Connect(function(payload: Types.HudPayload)
	local before = last and last.runState
	last = payload
	if payload.runState == "Level" and before ~= "Level" then
		show()
	elseif payload.runState ~= "Level" and before == "Level" then
		session += 1 -- cancela uno pendiente o visible
		gui.Enabled = false
	end
end)
