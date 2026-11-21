-- Crocodilo behaviour, added by Claude (Nov 2026). Obstacle awareness + roaming added Nov 2026 (Claude).
-- Server-authoritative: chases the nearest match player fast (WalkSpeed 14), bites at close range, and every
-- DanceEvery seconds of chasing stops for DanceSeconds to dance (6 side steps, arms out like a DJ).
-- Same contract as the other brainrots: Bind(enemy, participants, wave) from EnemyService. The client
-- (CrocodiloAnimation) poses him from the attributes CrocState + StateStartedAt + MotionSpeed.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")

local Behavior = {}

local TICK = 1 / 20
local STEP_HEIGHT = 2.2
local BITE_HIT_AT = 0.22 -- seconds into the bite when damage lands
local BITE_TIME = 0.55
local BITE_COOLDOWN = 1.1
local DANCE_STEP_SIDE = 0.9 -- studs each dance step slides sideways

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function unit(v, fallback)
	return if v.Magnitude > 0.001 then v.Unit else fallback
end
local function eligible(player, char)
	local h = char and char:FindFirstChildOfClass("Humanoid")
	return player.Parent == Players
		and player.Character == char
		and char:IsDescendantOf(workspace)
		and h
		and h.Health > 0
		and char:GetAttribute("Downed") ~= true -- Claude (Nov 21, Ronaldo): downed players are not targets
		and char:FindFirstChild("HumanoidRootPart")
end

function Behavior.Bind(enemy, participants, wave)
	local root = enemy:FindFirstChild("HumanoidRootPart")
	local h = enemy:FindFirstChildOfClass("Humanoid")
	assert(root and h, "Crocodilo needs a root and humanoid")
	local groundOffset = enemy:GetAttribute("GroundOffset") or 2.5
	local walkSpeed = enemy:GetAttribute("WalkSpeed") or 14
	local attackRange = enemy:GetAttribute("AttackRange") or 4.5
	local danceEvery = enemy:GetAttribute("DanceEvery") or 5
	local danceSeconds = enemy:GetAttribute("DanceSeconds") or 2.4

	local direction = unit(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local state, age = "Seeking", 0
	local chaseTime = 0
	local nextBite = 0
	local biteTarget, biteDone = nil, false
	local danceOrigin, danceRight = nil, nil
	local nodes, nodeIndex, nextPath, pathPending = nil, 2, 0, false
	-- Claude: obstacle awareness / roaming (detour heading held briefly; stuck check every 1.5 s).
	local detourHeading, detourUntil = nil, 0
	local progressPos, progressAt, stuckUntil = root.Position, os.clock(), 0
	local connection, deadConnection, healthConnection, destroyConnection
	local deadHandled = false

	local function setState(value)
		state = value
		age = 0
		enemy:SetAttribute("CrocState", value)
		enemy:SetAttribute("StateStartedAt", workspace:GetServerTimeNow())
		if value ~= "Seeking" then
			enemy:SetAttribute("MotionSpeed", 0)
		else
			progressPos, progressAt = root.Position, os.clock()
		end
	end

	local function params()
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.RespectCanCollide = true
		local ignore = { wave.Folder }
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(ignore, player.Character)
			end
		end
		local corpses = workspace:FindFirstChild("EnemyCorpses")
		if corpses then
			table.insert(ignore, corpses)
		end
		p.FilterDescendantsInstances = ignore
		return p
	end
	local function groundBelow(pos, maxStep)
		local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params())
		if not hit or hit.Normal.Y < 0.55 then
			return nil
		end
		local y = hit.Position.Y + groundOffset
		if maxStep and math.abs(y - root.Position.Y) > maxStep then
			return nil
		end
		return Vector3.new(pos.X, y, pos.Z)
	end
	local function place(pos, heading)
		direction = unit(flat(heading), direction)
		root.CFrame = CFrame.lookAt(pos, pos + direction)
	end
	local function blocked(delta)
		if delta.Magnitude < 0.001 then
			return false
		end
		-- Body-sized sweep above the feet so kerbs and small steps don't stop him.
		return workspace:Blockcast(root.CFrame * CFrame.new(0, 0.9, 0), Vector3.new(2.6, 4.2, 2.4), delta, params()) ~= nil
	end
	local function clearSight(char)
		local target = char.HumanoidRootPart.Position
		return workspace:Raycast(root.Position + Vector3.new(0, 1.5, 0), target - root.Position - Vector3.new(0, 1.5, 0), params()) == nil
	end
	local function nearest()
		local best, dist
		for p, c in pairs(participants) do
			if eligible(p, c) then
				local d = (c.HumanoidRootPart.Position - root.Position).Magnitude
				if not dist or d < dist then
					best, dist = c, d
				end
			end
		end
		return best, dist
	end
	local function requestPath(char)
		if pathPending or os.clock() < nextPath then
			return
		end
		nextPath = os.clock() + 1.2
		pathPending = true
		local start, finish = root.Position, char.HumanoidRootPart.Position
		task.spawn(function()
			local path = PathfindingService:CreatePath({
				AgentRadius = enemy:GetAttribute("AgentRadius") or 1.8,
				AgentHeight = enemy:GetAttribute("AgentHeight") or 9,
				AgentCanJump = false,
				WaypointSpacing = 4,
			})
			local ok = pcall(function()
				path:ComputeAsync(start, finish)
			end)
			pathPending = false
			if enemy.Parent and h.Health > 0 and state == "Seeking" then
				if ok and path.Status == Enum.PathStatus.Success then
					nodes = path:GetWaypoints()
					nodeIndex = 2
				else
					nodes = nil
				end
			end
		end)
	end

	-- Claude: look around before giving up. Sweep his body along ten headings fanned around the way he
	-- wants to go, and pick the clear one that keeps closest to that way (sticking with the last pick for
	-- a moment so he doesn't jitter). He keeps his own chase speed; this only stops him freezing in place.
	local function sweep(heading, distance)
		local frame = CFrame.lookAt(root.Position, root.Position + heading) * CFrame.new(0, 0.9, 0)
		return workspace:Blockcast(frame, Vector3.new(2.6, 4.2, 2.4), heading * distance, params())
	end
	local function roamHeading(goal)
		local now = os.clock()
		if
			detourHeading
			and now < detourUntil
			and not sweep(detourHeading, 3)
			and groundBelow(root.Position + detourHeading * 3, STEP_HEIGHT)
		then
			return detourHeading
		end
		local towards = unit(flat(goal - root.Position), direction)
		local best, bestScore
		for _, degrees in { 0, 35, -35, 70, -70, 100, -100, 135, -135, 180 } do
			local heading = CFrame.Angles(0, math.rad(degrees), 0) * towards
			local hit = sweep(heading, 5)
			local travel = if hit then math.max(0, hit.Distance - 0.2) else 5
			if travel >= 1 and groundBelow(root.Position + heading * travel, STEP_HEIGHT) then
				local score = heading:Dot(towards) * 2 + travel * 0.3 + heading:Dot(detourHeading or direction) * 0.8
				if not bestScore or score > bestScore then
					best, bestScore = heading, score
				end
			end
		end
		detourHeading = best
		detourUntil = now + 0.8
		return best
	end
	local function tryStep(heading, distance)
		if distance < 0.01 then
			return false
		end
		-- sweep along the step direction itself (not the way he faces) and slide up to anything in the way
		local hit = sweep(heading, distance)
		if hit then
			distance = hit.Distance - 0.05
			if distance < 0.05 then
				return false
			end
		end
		local grounded = groundBelow(root.Position + heading * distance, STEP_HEIGHT)
		if not grounded then
			return false
		end
		place(grounded, heading)
		return true
	end

	-- Health bar, same look as the other brainrots.
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHealth"
	gui.Adornee = enemy:FindFirstChild("Head") or root
	gui.Size = UDim2.fromOffset(180, 48)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = 85
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(24, 20, 30)
	panel.BackgroundTransparency = 0.16
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = panel
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.48)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = Color3.fromRGB(235, 222, 248)
	title.Text = "CROCODILO"
	title.Parent = panel
	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.Position = UDim2.fromScale(0, 0.44)
	amount.Size = UDim2.fromScale(1, 0.34)
	amount.BackgroundTransparency = 1
	amount.Font = Enum.Font.GothamMedium
	amount.TextSize = 12
	amount.TextColor3 = Color3.new(1, 1, 1)
	amount.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Position = UDim2.fromScale(0, 0.8)
	fill.Size = UDim2.fromScale(1, 0.2)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Color3.fromRGB(226, 172, 62)
	fill.Parent = panel
	gui.Parent = enemy
	local function updateHealth()
		fill.Size = UDim2.fromScale(math.clamp(h.Health / h.MaxHealth, 0, 1), 0.2)
		amount.Text = string.format("%d / %d", math.ceil(h.Health), h.MaxHealth)
	end
	updateHealth()

	local function cleanup()
		for _, c in { connection, deadConnection, healthConnection, destroyConnection } do
			if c then
				c:Disconnect()
			end
		end
		connection, deadConnection, healthConnection, destroyConnection = nil, nil, nil, nil
	end
	local function onDeath()
		if deadHandled then
			return
		end
		deadHandled = true
		cleanup()
		setState("Dead")
		gui.Enabled = false
		require(script.Parent:WaitForChild("CrocodiloDeath")).Play(enemy, direction)
	end
	deadConnection = h.Died:Connect(onDeath)
	healthConnection = h.HealthChanged:Connect(function()
		updateHealth()
		if h.Health <= 0 then
			onDeath()
		end
	end)
	destroyConnection = enemy.Destroying:Connect(cleanup)

	setState("Seeking")
	local accumulated = 0
	connection = RunService.Heartbeat:Connect(function(dt)
		if h.Health <= 0 then
			onDeath()
			return
		end
		if not wave.Active or not enemy:IsDescendantOf(workspace) then
			cleanup()
			return
		end
		accumulated += dt
		if accumulated < TICK then
			return
		end
		dt = math.min(accumulated, 0.1)
		accumulated = 0
		age += dt

		if state == "Seeking" then
			chaseTime += dt
			if chaseTime >= danceEvery then
				-- Dance break: stop where he is, facing the way he was going.
				chaseTime = 0
				danceOrigin = root.Position
				danceRight = Vector3.new(-direction.Z, 0, direction.X)
				setState("Dancing")
				return
			end
			local target = nearest()
			if not target then
				enemy:SetAttribute("MotionSpeed", 0)
				return
			end
			local targetPos = target.HumanoidRootPart.Position
			local diff = flat(targetPos - root.Position)
			local visible = clearSight(target)
			if visible and diff.Magnitude <= attackRange and math.abs(targetPos.Y - root.Position.Y) < 6 and os.clock() >= nextBite then
				place(root.Position, diff)
				biteTarget, biteDone = target, false
				nextBite = os.clock() + BITE_COOLDOWN
				setState("Biting")
				return
			end
			local destination
			local now = os.clock()
			if now < stuckUntil then
				destination = nil -- Claude: just got stuck; roam around the obstacle for a moment
			elseif visible and not blocked(unit(diff, direction) * math.min(diff.Magnitude, 3)) then
				destination = targetPos
				nodes = nil
			else
				requestPath(target)
				if nodes then
					while nodes[nodeIndex] and flat(nodes[nodeIndex].Position - root.Position).Magnitude < 2 do
						nodeIndex += 1
					end
					destination = nodes[nodeIndex] and nodes[nodeIndex].Position
				end
			end
			local step = walkSpeed * dt
			local moved = false
			if destination then
				local d = flat(destination - root.Position)
				-- Stop just short of the target instead of walking into them.
				local reach = if destination == targetPos then math.max(0, d.Magnitude - attackRange * 0.7) else d.Magnitude
				local v = unit(d, direction)
				if math.min(reach, step) < 0.01 then
					place(root.Position, d)
					enemy:SetAttribute("MotionSpeed", 0)
					progressPos, progressAt = root.Position, now
					return
				end
				moved = tryStep(v, math.min(reach, step))
				if not moved then
					nodes = nil
					requestPath(target)
				end
			end
			-- Claude: no clear way (blocked, no path yet, or stuck): roam toward the player around obstacles.
			if not moved then
				local heading = roamHeading(targetPos)
				if heading then
					moved = tryStep(heading, step)
				end
			end
			enemy:SetAttribute("MotionSpeed", if moved then walkSpeed else 0)
			-- Claude: barely moved in 1.5 s while chasing → stuck; drop the path and roam for 1.2 s.
			if now - progressAt > 1.5 then
				if flat(root.Position - progressPos).Magnitude < 2 then
					nodes = nil
					nextPath = 0
					detourHeading = nil
					stuckUntil = now + 1.2
				end
				progressPos, progressAt = root.Position, now
			end
		elseif state == "Biting" then
			if not biteDone and age >= BITE_HIT_AT then
				biteDone = true
				for p, c in pairs(participants) do
					if c == biteTarget and eligible(p, c) then
						local d = c.HumanoidRootPart.Position - root.Position
						if flat(d).Magnitude <= attackRange + 0.6 and math.abs(d.Y) < 6 and clearSight(c) then
							c:FindFirstChildOfClass("Humanoid"):TakeDamage(enemy:GetAttribute("BiteDamage") or 10)
						end
					end
				end
			end
			if age >= BITE_TIME then
				setState("Seeking")
			end
		elseif state == "Dancing" then
			-- Six side steps: right, left, right, left, right, left (the client sways and holds the arms out).
			local stepTime = danceSeconds / 6
			local step = math.min(5, math.floor(age / stepTime))
			local within = (age - step * stepTime) / stepTime
			local side = if step % 2 == 0 then 1 else -1
			local offset = side * DANCE_STEP_SIDE * math.sin(math.min(within, 1) * math.pi)
			local pos = danceOrigin + danceRight * offset
			local grounded = groundBelow(pos, STEP_HEIGHT)
			if grounded then
				root.CFrame = CFrame.lookAt(grounded, grounded + direction)
			end
			if age >= danceSeconds then
				nextPath = 0
				setState("Seeking")
			end
		end
	end)
	return { Stop = cleanup }
end

return Behavior
