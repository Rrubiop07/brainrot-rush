-- Spawn effects added/edited by Claude (Nov 2026): formatted, plus the fixes marked "Claude:" below.
-- Spawn entrances for Frigo Camello (sand tornado) and Uvanito Pecorarito (bush).
-- Prepare runs BEFORE the enemy is parented, so clients never receive the rig visible at its spawn point.
-- The server only hides/freezes the rig and stamps timing attributes; EnemySpawnEffects draws the effects
-- on each client from those attributes so every viewer sees the same entrance.
local Tags = game:GetService("CollectionService")

local Presentation = {}

-- Seconds between Prepare and the entrance starting, so the clone can reach clients first.
local LEAD_IN = 0.12

-- enemy -> record of everything we changed, so it can be restored exactly.
local pending = setmetatable({}, { __mode = "k" })

function Presentation.Prepare(enemy)
	local kind = enemy.Name == "FrigoCamello" and "Sand"
		or enemy.Name == "UvanitoPecorarito" and "Bush"
		or enemy.Name == "Crocodilo" and "Pot" -- Claude: pot entrance
		or enemy.Name == "UdinDinDinDun" and "Bench" -- Claude: bench press entrance (drawn by UdinAnimation)
		or enemy.Name == "LiriliLarila" and "Storm" -- Claude: boss countdown + sand storm (drawn by LiriliBossEntrance)
		or enemy.Name == "LaVacaSaturnita" and "Cosmos" -- Claude: supernova + black hole (drawn by SaturnitaEntrance)
		or enemy.Name == "BrrBrrPatapimBoss" and "Tree" -- Claude: a big tree grows, splits, he roars (PatapimBossClient)
		-- Claude (Nov 16): any template can pick one of the shared entrances ("Sand" tornado or "Bush") by the
		-- SpawnEntrance attribute; the imported Merge a Brainrot roster does (RosterTemplateBuilder).
		or (enemy:GetAttribute("SpawnEntrance") == "Sand" and "Sand")
		or (enemy:GetAttribute("SpawnEntrance") == "Bush" and "Bush")
	if not kind or pending[enemy] then
		return
	end

	local root = enemy:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local started = workspace:GetServerTimeNow() + LEAD_IN
	local duration = kind == "Sand" and 1.05
		or kind == "Pot" and 3.3
		or kind == "Bench" and 4.6
		or kind == "Storm" and 13.7
		or kind == "Cosmos" and 10.9
		or kind == "Tree" and 13.0 -- Shared.Logic.TreeBoss.Config.SpawnDuration (Claude, Nov 17: a 10 s boss countdown while the tree grows, then 3 s to step out through the tear and roar)
		or 1.65
	-- Frigo becomes visible inside the tornado; Uvanito when he jumps out of the full-grown bush.
	-- Claude: Crocodilo appears inside the pot's leaves at 1.35 s, dances on top, hops off at 3.3 s.
	-- Claude: Udin Din Din Dun is on the bench from the start: press, throw, hop off, roar, then chase at 4.6 s.
	-- Claude: Lirili's storm: 10 s countdown, tornado forms at 0 and hides him for ~2.5 s, revealed at 13.0 s as
	-- it breaks, fights from 13.7 s once it has cleared.
	local revealAt = kind == "Sand" and 0.9
		or kind == "Pot" and 1.35
		or kind == "Bench" and 0.2
		or kind == "Storm" and 13.0
		or kind == "Cosmos" and 10.0 -- Claude: Saturnita appears inside the black hole at 0
		or kind == "Tree" and 10.0 -- Shared.Logic.TreeBoss.Config.TreeReveal: at 0 on the countdown he tears the trunk apart
		or 1
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	local record = {
		parts = {},
		root = root,
		anchored = root.Anchored,
		humanoid = humanoid,
		displayDistance = humanoid and humanoid.DisplayDistanceType,
	}
	pending[enemy] = record

	-- Timing and size info for the client effects.
	local size = enemy:GetExtentsSize()
	enemy:SetAttribute("SpawnKind", kind)
	enemy:SetAttribute("SpawnAt", started)
	enemy:SetAttribute("SpawnDuration", duration)
	enemy:SetAttribute("SpawnHeight", size.Y)
	enemy:SetAttribute("SpawnRadius", math.max(size.X, size.Z) * 0.55)
	enemy:SetAttribute("SpawnGround", root.Position - Vector3.yAxis * (enemy:GetAttribute("GroundOffset") or size.Y / 2))
	enemy:SetAttribute("Spawning", true)

	-- Hide the whole rig and make it untouchable until the reveal.
	for _, p in enemy:GetDescendants() do
		if p:IsA("BasePart") then
			record.parts[p] = { p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch }
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		elseif p:IsA("Decal") or p:IsA("Texture") then
			record.parts[p] = { p.Transparency }
			p.Transparency = 1
		end
	end
	-- Claude: the built-in Humanoid name/health bar would otherwise float over the invisible rig.
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	root.Anchored = true
	Tags:AddTag(enemy, "BrainrotSpawnPresentation")

	-- Claude: a death handler (ragdoll) owns the rig's look from then on, so never undo its changes.
	local function stillOurs()
		return pending[enemy] == record and enemy:IsDescendantOf(workspace) and not enemy:GetAttribute("Ragdolled")
	end

	-- Reveal: make the rig visible again.
	task.delay(LEAD_IN + revealAt, function()
		if not stillOurs() then
			return
		end
		for p, v in record.parts do
			if p.Parent then
				p.Transparency = v[1]
			end
		end
		if humanoid then
			humanoid.DisplayDistanceType = record.displayDistance
		end
	end)

	-- Finish: restore collisions, unfreeze, and hand back to the normal AI.
	task.delay(LEAD_IN + duration, function()
		if pending[enemy] ~= record then
			return
		end
		local ours = stillOurs()
		pending[enemy] = nil
		if not ours then
			return
		end
		for p, v in record.parts do
			if p.Parent then
				p.Transparency = v[1]
				if p:IsA("BasePart") then
					p.CanCollide = v[2]
					p.CanQuery = v[3]
					p.CanTouch = v[4]
				end
			end
		end
		if humanoid then
			humanoid.DisplayDistanceType = record.displayDistance
		end
		root.Anchored = record.anchored
		if not root.Anchored then
			root:SetNetworkOwner(nil)
			-- Claude: being anchored knocks a physics Humanoid (Frigo) into FallingDown; without this he
			-- sinks ~3 studs into the floor when released. Put him back to normal walking.
			if humanoid and humanoid.Health > 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.Running)
			end
		end
		enemy:SetAttribute("Spawning", false)
	end)
end

-- Yields until the entrance is over. Returns true if the enemy is still alive and in the world.
function Presentation.Wait(enemy)
	local record = pending[enemy]
	while record and pending[enemy] == record and enemy:IsDescendantOf(workspace) do
		task.wait(0.03)
	end
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	return enemy:IsDescendantOf(workspace) and humanoid and humanoid.Health > 0
end

return Presentation
