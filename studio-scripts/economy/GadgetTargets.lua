-- Claude (Nov 18, Carlos: "make the Brainrots able to attack the turrets and barricades to break them down").
-- Class gadgets (workspace.ClassGear, built by Server/Services/GearService) are targets for Brainrots too. Each
-- gadget model has a HumanoidRootPart and a Humanoid whose Health is the gadget's health, so a Brainrot that picks
-- a gadget walks up to it and bites it like a player. The enemy behaviours call GadgetTargets.nearest() inside their
-- own nearest(): a gadget wins when it is closer than the nearest player and within AGGRO studs.
-- Bosses keep going for players (their stomps are aimed at people).
-- Studio location: ServerScriptService.GadgetTargets (ModuleScript). Repo mirror, Nov 21 2026.
local GadgetTargets = {}

GadgetTargets.AGGRO = 26 -- studs: Brainrots this close to a gadget (and closer to it than to any player) attack it

local function folder()
	return workspace:FindFirstChild("ClassGear")
end

-- Claude (Nov 21, Ronaldo: "make it so they don't target the turret"): turrets are left alone; barricades and the
-- other gadgets are still fair targets
local function targetable(model)
	return model:GetAttribute("Gadget") == true and model:GetAttribute("Item") ~= "Turret"
end

function GadgetTargets.is(model)
	return typeof(model) == "Instance" and model:IsA("Model") and targetable(model)
end

-- The nearest standing gadget to `position` within AGGRO, or nil. Marks the enemy (if given) as going for it.
function GadgetTargets.nearest(position, enemy)
	local f = folder()
	local best, bestDist
	if f then
		for _, m in f:GetChildren() do
			if targetable(m) then
				local root = m:FindFirstChild("HumanoidRootPart")
				local h = m:FindFirstChildOfClass("Humanoid")
				if root and h and h.Health > 0 then
					local d = (root.Position - position).Magnitude
					if d <= GadgetTargets.AGGRO and (not bestDist or d < bestDist) then
						best, bestDist = m, d
					end
				end
			end
		end
	end
	if enemy then
		enemy:SetAttribute("TargetGadget", if best then best.Name else nil)
	end
	return best, bestDist
end

-- Used by the behaviours: the closer of the player they picked and the nearest gadget.
function GadgetTargets.pick(enemy, position, character, distance)
	local g, gd = GadgetTargets.nearest(position, enemy)
	if g and (not distance or gd < distance) then
		return g, gd
	end
	if enemy then
		enemy:SetAttribute("TargetGadget", nil)
	end
	return character, distance
end

return GadgetTargets
