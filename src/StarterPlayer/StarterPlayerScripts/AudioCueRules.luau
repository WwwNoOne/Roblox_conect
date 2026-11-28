--!strict
-- Client presentation policy only: no gameplay state or remotes.
local Rules = {}
Rules.GeneratorRange = 42
Rules.SparkRange = 55
function Rules.CanUse(inRun: boolean, alive: boolean, hidden: boolean, safe: boolean): boolean
	return inRun and alive and not hidden and not safe
end
function Rules.ShowGenerator(state: string, distance: number, canUse: boolean): boolean
	return canUse and state == 'Broken' and distance <= Rules.GeneratorRange
end
return table.freeze(Rules)
