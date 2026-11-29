--!strict
-- Ganchos de pruebas para sondas del servidor, solo en Studio (fuera de Studio no hace nada). El panel de admin del cliente
-- (invencibilidad, cámara libre) se retiró el 29/11.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

-- Gancho de pruebas (solo Studio) para sondas del servidor: ServerStorage.AdminRun:Invoke(acción, ...).
--   "Complete", partes?  -> marca como cumplidos los objetivos del piso ("power", "part", "hack"; sin lista, todos)
--   "Info"                -> estado de la partida
--   "Zone", n             -> la próxima llegada será a la etapa n (deja el viaje a punto de terminar)
--   "Depart"              -> baja ya (quien esté fuera queda retenido)
--   "Battery", n          -> fija la batería de la cabina (%)
--   "Money", n            -> fija el fondo común (pruebas de la tienda)
--   "Lever", userId?      -> tira de la palanca como ese jugador (o el primero): mismas reglas que el prompt
do
	local Runs = require(script.Parent:WaitForChild("Runs"))
	local hook = Instance.new("BindableFunction")
	hook.Name = "AdminRun"
	hook.Parent = game:GetService("ServerStorage")
	hook.OnInvoke = function(action: string, arg: any)
		local run: any = nil
		for _, p in Players:GetPlayers() do
			run = run or Runs.GetByUser(p.UserId)
		end
		if not run then
			return "sin partida"
		end
		if action == "Complete" then
			local which = arg or { "power", "part", "hack" }
			if table.find(which, "power") then
				run.powerDone = run.powerNeeded
			end
			if table.find(which, "part") then
				run.partDone = run.partNeeded
			end
			if table.find(which, "hack") then
				run.hackDone = run.hackNeeded
			end
			Runs.CheckObjectives(run.code)
		elseif action == "Battery" then
			run.cabinBattery = arg
		elseif action == "Money" then
			run.money = arg
		elseif action == "Depart" then
			Runs.DebugDepart(run.code)
		elseif action == "Lever" then
			local id = arg or run.members[1]
			local r = Runs.RequestDescend(id)
			if not r.ok then
				return "palanca: " .. tostring(r.err)
			end
		elseif action == "Zone" then
			run.zone = arg - 1
			run.travelT = 1e6
		end
		return {
			state = run.state,
			zone = run.zone,
			power = { run.powerDone, run.powerNeeded },
			part = { run.partDone, run.partNeeded },
			hack = { run.hackDone, run.hackNeeded },
			battery = run.cabinBattery,
			money = run.money,
			jammed = run.jammed,
			alert = run.alert,
			retained = run.retained,
		}
	end
end
