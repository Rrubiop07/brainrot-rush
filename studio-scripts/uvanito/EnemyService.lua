-- Formatted by Claude (Nov 2026). Claude also added the optional forcedKind argument for the Studio test menu.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local PathfindingService = game:GetService("PathfindingService")
local Debris = game:GetService("Debris")
local EnemyService = {}
local SpawnPresentation = require(script.Parent:WaitForChild("EnemySpawnPresentation"))
local INITIAL_ENEMIES = 5
local SPAWN_INTERVAL = 5
local FrigoDeath = require(script.Parent:WaitForChild("FrigoDeathService"))
local Uvanito = require(script.Parent:WaitForChild("UvanitoBehavior"))
local Rimbombo = require(script.Parent:WaitForChild("RimbomboBehavior"))
local Lirili = require(script.Parent:WaitForChild("LiriliBehavior"))
local WaveConfig = require(script.Parent:WaitForChild("BrainrotWaveConfig"))
-- Claude: bosses spawn at the most open spot of the map (scanned in the background, cached per map).
local BossSpawnPoint = require(script.Parent:WaitForChild("BossSpawnPoint"))
task.defer(function()
	local arena = workspace:FindFirstChild("ArenaFloor")
	if arena then
		BossSpawnPoint.Warm(arena)
	end
end)
-- Claude: copies of each brainrot for the HUD's "brainrots left" pictures (clients can't see ServerStorage).
task.defer(function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	if ReplicatedStorage:FindFirstChild("EnemyIcons") then
		return
	end
	local icons = Instance.new("Folder")
	icons.Name = "EnemyIcons"
	for _, template in ServerStorage:WaitForChild("EnemyTemplates"):GetChildren() do
		if template:IsA("Model") then
			local copy = template:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") or d:IsA("Sound") or d:IsA("BillboardGui") then
					d:Destroy()
				end
			end
			for _, tag in CollectionService:GetTags(copy) do
				CollectionService:RemoveTag(copy, tag)
			end
			copy.Parent = icons
		end
	end
	icons.Parent = ReplicatedStorage
end)

local function flatDistance(a, b)
	local delta = a - b
	return Vector3.new(delta.X, 0, delta.Z).Magnitude
end
local function getTarget(participants, position)
	local nearest, nearestDistance
	for player, character in participants do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if
			player.Parent == Players
			and player.Character == character
			and character.Parent
			and humanoid
			and humanoid.Health > 0
			and character:GetAttribute("Downed") ~= true -- Claude (Nov 21, Ronaldo): downed players are not targets
			and root
		then
			local distance = (root.Position - position).Magnitude
			if not nearestDistance or distance < nearestDistance then
				nearest, nearestDistance = character, distance
			end
		end
	end
	return nearest, nearestDistance
end
local function getSpawns(arena)
	local pointer = arena:FindFirstChild("MapModel")
	local map = pointer and pointer.Value
	local folder = map and map:FindFirstChild("EnemySpawns")
	local points = folder and folder:GetChildren() or {}
	table.sort(points, function(a, b)
		return a.Name < b.Name
	end)
	return points
end

-- Claude: optional forcedKind spawns that enemy instead of the wave mix (used by the Studio Test Brainrots menu).
function EnemyService.SpawnWave(arena, participants, count, roundId, waveNumber, forcedKind)
	waveNumber = waveNumber or 1
	local boss = WaveConfig.BossAt(waveNumber)
	local regularCount = count - (boss and 1 or 0)
	local multiplier = WaveConfig.RegularMultiplier(waveNumber)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "ActiveEnemies", workspace
	local wave = { Folder = folder, Remaining = count, Spawned = 0, Active = true }
	folder:SetAttribute("TotalEnemies", count)
	folder:SetAttribute("WaveNumber", waveNumber or 1)
	folder:SetAttribute("SpawnedEnemies", 0)
	folder:SetAttribute("QueuedEnemies", count)
	folder:SetAttribute("RemainingEnemies", count)
	function wave:Destroy()
		self.Active = false
		self.Folder:Destroy()
	end
	local spawns = getSpawns(arena)
	-- Claude: brainrots left per kind for the HUD counter (Left_<Kind> attributes on the wave folder).
	local function bumpLeft(kind, delta)
		local key = "Left_" .. kind
		folder:SetAttribute(key, math.max(0, (folder:GetAttribute(key) or 0) + delta))
	end
	for index = 1, regularCount do
		bumpLeft(forcedKind or WaveConfig.EnemyAt(waveNumber, index), 1)
	end
	if boss then
		bumpLeft(boss.Kind, 1)
	end
	local function spawnEnemy(index, bossStats)
		if not wave.Active or not folder.Parent then
			return
		end
		local kind = bossStats and bossStats.Kind or forcedKind or WaveConfig.EnemyAt(waveNumber, index)
		local enemy = ServerStorage:WaitForChild("EnemyTemplates"):WaitForChild(kind):Clone()
		enemy.Name = kind
		enemy:SetAttribute("RoundId", roundId)
		enemy:SetAttribute("WaveNumber", waveNumber or 1)
		if #spawns > 0 then
			enemy:PivotTo(spawns[(index - 1) % #spawns + 1].CFrame)
		else
			local angle = (index - 1) * math.pi * 2 / count
			local radius = math.min(arena.Size.X, arena.Size.Z) * 0.3
			enemy:PivotTo(
				arena.CFrame * CFrame.new(math.sin(angle) * radius, arena.Size.Y / 2 + 5, -math.cos(angle) * radius)
			)
		end
		if bossStats then
			local open = BossSpawnPoint.Get(arena)
			if open then
				enemy:PivotTo(open + Vector3.new(0, 5, 0))
			end
		end
		local spawnFrame = enemy:GetPivot()
		local groundParams = RaycastParams.new()
		groundParams.FilterType = Enum.RaycastFilterType.Exclude
		groundParams.FilterDescendantsInstances = { folder }
		local ground =
			workspace:Raycast(spawnFrame.Position + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), groundParams)
		local groundY = ground and ground.Position.Y or arena.Position.Y + arena.Size.Y / 2
		enemy:PivotTo(
			CFrame.new(
				spawnFrame.Position.X,
				groundY + (enemy:GetAttribute("GroundOffset") or 3),
				spawnFrame.Position.Z
			) * spawnFrame.Rotation
		)
		local humanoid = enemy:FindFirstChildOfClass("Humanoid")
		if bossStats then
			enemy:SetAttribute("IsBoss", true)
			humanoid.MaxHealth = bossStats.Health
			humanoid.Health = bossStats.Health
			enemy:SetAttribute("KillXP", bossStats.XP)
		else
			humanoid.MaxHealth = math.round(humanoid.MaxHealth * multiplier)
			humanoid.Health = humanoid.MaxHealth
			enemy:SetAttribute("KillXP", math.round((enemy:GetAttribute("KillXP") or 10) * multiplier))
			local damageAttribute = kind == "UvanitoPecorarito" and "ChargeDamage" or "BiteDamage"
			local baseDamage = enemy:GetAttribute(damageAttribute) or (kind == "UvanitoPecorarito" and 18 or 10)
			enemy:SetAttribute(damageAttribute, math.round(baseDamage * multiplier))
		end
		SpawnPresentation.Prepare(enemy)
		enemy.Parent = folder
		wave.Spawned += 1
		folder:SetAttribute("SpawnedEnemies", wave.Spawned)
		folder:SetAttribute("QueuedEnemies", count - wave.Spawned)
		local root = enemy:FindFirstChild("HumanoidRootPart")
		if not root.Anchored then
			root:SetNetworkOwner(nil)
		end
		if enemy:GetAttribute("Behavior") == nil then
			FrigoDeath.Bind(enemy)
		end
		local counted = false
		local function countDefeat()
			if counted or not wave.Active then
				return
			end
			counted = true
			wave.Remaining -= 1
			bumpLeft(kind, -1)
			folder:SetAttribute("RemainingEnemies", wave.Remaining)
			print("[Brainrot Rush] Enemies remaining:", wave.Remaining)
		end
		-- Some custom death handlers move the rig before Humanoid.Died can fire.
		humanoid.HealthChanged:Connect(function(health)
			if health <= 0 then
				countDefeat()
			end
		end)
		humanoid.Died:Connect(countDefeat)
		task.spawn(function()
			if not SpawnPresentation.Wait(enemy) or not wave.Active then
				return
			end
			if enemy:GetAttribute("Behavior") == "LiriliStomp" then
				Lirili.Bind(enemy, participants, wave)
				return
			end
			if enemy:GetAttribute("Behavior") == "RimbomboStomp" then
				Rimbombo.Bind(enemy, participants, wave)
				return
			end
			if enemy:GetAttribute("Behavior") == "UvanitoCharge" then
				Uvanito.Bind(enemy, participants, wave)
				return
			end
			-- Claude: Crocodilo (pineapple crocodile) has his own chase / bite / dance brain.
			if enemy:GetAttribute("Behavior") == "CrocodiloDance" then
				require(script.Parent:WaitForChild("CrocodiloBehavior")).Bind(enemy, participants, wave)
				return
			end
			-- Claude: Udin Din Din Dun (buff orange) chases and punches.
			if enemy:GetAttribute("Behavior") == "UdinPunch" then
				require(script.Parent:WaitForChild("UdinBehavior")).Bind(enemy, participants, wave)
				return
			end
			-- Claude: La Vaca Saturno Saturnita (wave 25 boss) throws rocks off her ring.
			if enemy:GetAttribute("Behavior") == "SaturnitaRocks" then
				require(script.Parent:WaitForChild("SaturnitaBehavior")).Bind(enemy, participants, wave)
				return
			end
			task.spawn(function()
				local path = PathfindingService:CreatePath({
					AgentRadius = enemy:GetAttribute("AgentRadius") or 2.2,
					AgentHeight = enemy:GetAttribute("AgentHeight") or 6,
					AgentCanJump = true,
					WaypointSpacing = 4,
				})
				local waypoints, waypointIndex
				local nextRepath, nextAttack = 0, 0
				local lastPosition, lastProgress = root.Position, os.clock()
				while wave.Active and enemy.Parent and humanoid.Health > 0 do
					local target, distance = getTarget(participants, root.Position)
					if target then
						local targetRoot = target:FindFirstChild("HumanoidRootPart")
						local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
						local params = RaycastParams.new()
						params.FilterType = Enum.RaycastFilterType.Exclude
						params.FilterDescendantsInstances = { folder, target }
						local clear = workspace:Raycast(root.Position, targetRoot.Position - root.Position, params)
							== nil
						local now = os.clock()
						local attackAge = workspace:GetServerTimeNow() - (enemy:GetAttribute("AttackStartedAt") or 0)
						if attackAge < 0.6 then
							humanoid:MoveTo(root.Position)
							task.wait(0.05)
							continue
						end
						if clear then
							enemy:SetAttribute("Navigation", "Direct")
							humanoid:MoveTo(targetRoot.Position)
							waypoints = nil
						elseif now >= nextRepath then
							nextRepath = now + 1.2
							local ok = pcall(function()
								path:ComputeAsync(root.Position, targetRoot.Position)
							end)
							if not wave.Active or not enemy.Parent or humanoid.Health <= 0 then
								break
							end
							if ok and path.Status == Enum.PathStatus.Success then
								waypoints, waypointIndex = path:GetWaypoints(), 2
								enemy:SetAttribute("Navigation", "Pathfinding")
							else
								waypoints = nil
								humanoid:MoveTo(root.Position)
								enemy:SetAttribute("Navigation", "WaitingForRoute")
							end
						end
						if not clear and waypoints then
							while
								waypointIndex <= #waypoints
								and flatDistance(root.Position, waypoints[waypointIndex].Position) < 2.5
							do
								waypointIndex += 1
							end
							local waypoint = waypoints[waypointIndex]
							if waypoint then
								if waypoint.Action == Enum.PathWaypointAction.Jump then
									humanoid.Jump = true
								end
								humanoid:MoveTo(waypoint.Position)
							end
						end
						if flatDistance(root.Position, lastPosition) > 0.8 then
							lastPosition, lastProgress = root.Position, now
						elseif now - lastProgress > 1.5 then
							humanoid.Jump = true
							nextRepath, lastProgress = 0, now
						end
						if
							flatDistance(root.Position, targetRoot.Position)
								<= (enemy:GetAttribute("AttackRange") or 4.5)
							and math.abs(root.Position.Y - targetRoot.Position.Y) < 8
							and clear
							and now >= nextAttack
						then
							nextAttack = now + 1.15
							local targetHead = target:FindFirstChild("Head") or targetRoot
							local neckJoint = enemy.FrigoJoints.NeckSway
							local neckFrame = neckJoint.Part0.CFrame * neckJoint.C0
							local muzzle = enemy:FindFirstChild("Muzzle", true)
							local localMuzzle = neckFrame:PointToObjectSpace(muzzle.Position)
							local radius = Vector2.new(localMuzzle.Y, localMuzzle.Z).Magnitude
							local targetHeight = targetHead.Position.Y - neckFrame.Position.Y
							local bitePitch = math.atan2(-localMuzzle.Z, localMuzzle.Y)
								- math.acos(math.clamp(targetHeight / radius, -1, 1))
							enemy:SetAttribute("BitePitch", math.clamp(bitePitch, -1.45, -0.35))
							enemy:SetAttribute("AttackStartedAt", workspace:GetServerTimeNow())
							humanoid:MoveTo(root.Position)
							task.delay(0.24, function()
								if
									not wave.Active
									or not enemy.Parent
									or humanoid.Health <= 0
									or not target.Parent
									or targetHumanoid.Health <= 0
								then
									return
								end
								if
									flatDistance(root.Position, targetRoot.Position)
										> (enemy:GetAttribute("AttackRange") or 4.5) + 0.4
									or math.abs(root.Position.Y - targetRoot.Position.Y) > 7
								then
									return
								end
								local biteParams = RaycastParams.new()
								biteParams.FilterType = Enum.RaycastFilterType.Exclude
								biteParams.FilterDescendantsInstances = { folder, target }
								if
									workspace:Raycast(root.Position, targetRoot.Position - root.Position, biteParams)
									== nil
								then
									targetHumanoid:TakeDamage(enemy:GetAttribute("BiteDamage") or 10)
								end
							end)
						end
					else
						humanoid:MoveTo(root.Position)
					end
					task.wait(0.15)
				end
			end)
		end) -- resume the existing AI after the entrance
	end
	local initial = math.min(INITIAL_ENEMIES, regularCount)
	for index = 1, initial do
		spawnEnemy(index)
	end
	task.spawn(function()
		for index = initial + 1, regularCount do
			task.wait(SPAWN_INTERVAL)
			if not wave.Active or not folder.Parent then
				return
			end
			spawnEnemy(index)
		end
		if boss then
			-- Remaining includes the reserved boss slot, even while he is off the map.
			while wave.Active and folder.Parent and wave.Remaining > 1 do
				task.wait(0.1)
			end
			if wave.Active and folder.Parent and wave.Remaining == 1 then
				spawnEnemy(count, boss)
			end
		end
	end)
	return wave
end
return EnemyService
