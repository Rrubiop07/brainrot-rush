-- La Vaca Saturno Saturnita behaviour, added by Claude (Nov 2026). Wave 25 boss.
-- Walks slowly after the nearest match player but hangs back (KeepDistance) and, every ThrowEvery seconds,
-- throws a volley of rocks off her Saturn ring at the player she targets. Each rock's landing spot is marked
-- on the ground by a red circle well before it lands, so players can dodge; anyone inside the circle when
-- the rock hits takes RockDamage. The server decides where and when; every client draws the same circles
-- and rocks from one RemoteEvent (SaturnitaRocks), and the server deals the damage at the landing time.
-- Movement and obstacle roaming follow Crocodilo/Udin's. Same Bind(enemy, participants, wave) contract.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Behavior = {}

local TICK = 1 / 20
local STEP_HEIGHT = 2.4
local THROW_TIME = 1.0 -- the throwing pose
local WARN_TIME = 1.35 -- red circle shows this long before the first rock lands
local FLIGHT_TIME = 1.1 -- seconds a rock is in the air
local STAGGER = 0.22 -- seconds between rocks in a volley

local remote = ReplicatedStorage:FindFirstChild("SaturnitaRocks")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "SaturnitaRocks"
	remote.Parent = ReplicatedStorage
end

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
		and char:FindFirstChild("HumanoidRootPart")
end

local function playDeath(enemy)
	if enemy:GetAttribute("Ragdolled") then
		return
	end
	enemy:SetAttribute("Ragdolled", true)
	local corpses = workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder")
	corpses.Name = "EnemyCorpses"
	corpses.Parent = workspace
	enemy.Parent = corpses
	for _, p in enemy:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	-- the client topples her backwards and lets the ring fall; fade out after a few seconds
	task.delay(5, function()
		if not enemy.Parent then
			return
		end
		for _, p in enemy:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(enemy, 7)
end

function Behavior.Bind(enemy, participants, wave)
	local root = enemy:FindFirstChild("HumanoidRootPart")
	local h = enemy:FindFirstChildOfClass("Humanoid")
	assert(root and h, "Saturnita needs a root and humanoid")
	local groundOffset = enemy:GetAttribute("GroundOffset") or 3
	local walkSpeed = enemy:GetAttribute("WalkSpeed") or 7
	local keepDistance = enemy:GetAttribute("KeepDistance") or 22
	local throwEvery = enemy:GetAttribute("ThrowEvery") or 3.2
	local throwRange = enemy:GetAttribute("ThrowRange") or 80

	local direction = unit(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local state, age = "Seeking", 0
	local nextThrow = os.clock() + 1.2
	local nodes, nodeIndex, nextPath, pathPending = nil, 2, 0, false
	local detourHeading, detourUntil = nil, 0
	local progressPos, progressAt, stuckUntil = root.Position, os.clock(), 0
	local connection, deadConnection, healthConnection, destroyConnection
	local deadHandled = false
	local volley = 0

	local function setState(value)
		state = value
		age = 0
		enemy:SetAttribute("SaturnState", value)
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
	local function groundAt(pos)
		local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params())
		return hit and hit.Position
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
	-- Sweep her feet and legs (the ring rides above most walls and props) along a heading.
	local function sweep(heading, distance)
		local frame = CFrame.lookAt(root.Position, root.Position + heading) * CFrame.new(0, 1, 0)
		return workspace:Blockcast(frame, Vector3.new(8, 5, 4), heading * distance, params())
	end
	local function nearest()
		local best, dist, bestPlayer
		for p, c in pairs(participants) do
			if eligible(p, c) then
				local d = (c.HumanoidRootPart.Position - root.Position).Magnitude
				if not dist or d < dist then
					best, dist, bestPlayer = c, d, p
				end
			end
		end
		return best, dist, bestPlayer
	end
	local function requestPath(char)
		if pathPending or os.clock() < nextPath then
			return
		end
		nextPath = os.clock() + 1.5
		pathPending = true
		local start, finish = root.Position, char.HumanoidRootPart.Position
		task.spawn(function()
			local path = PathfindingService:CreatePath({
				AgentRadius = enemy:GetAttribute("AgentRadius") or 4.5,
				AgentHeight = 8,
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
	local function roamHeading(goal)
		local now = os.clock()
		if detourHeading and now < detourUntil and not sweep(detourHeading, 3) and groundBelow(root.Position + detourHeading * 3, STEP_HEIGHT) then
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

	-- Throw a volley at the target: one rock where they are heading, the rest close around them.
	local function throwVolley(target)
		volley += 1
		local count = enemy:GetAttribute("RocksPerVolley") or 3
		local damage = enemy:GetAttribute("RockDamage") or 22
		local radius = enemy:GetAttribute("RockRadius") or 6
		local targetRoot = target.HumanoidRootPart
		local now = workspace:GetServerTimeNow()
		local lead = flat(targetRoot.AssemblyLinearVelocity) * (WARN_TIME * 0.5)
		local rng = Random.new()
		local ring = enemy:FindFirstChild("Ring")
		local ringCenter = ring and ring.Position or (root.Position + Vector3.new(0, 8, 0))
		local rocks = {}
		for i = 1, count do
			local aim = targetRoot.Position + (if i == 1 then lead else Vector3.zero)
			if i > 1 then
				local a = rng:NextNumber(0, math.pi * 2)
				aim += Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(radius * 0.9, radius * 2.2)
			end
			local ground = groundAt(aim)
			if ground then
				-- each rock leaves from the edge of the ring on the side facing its landing spot
				local out = unit(flat(ground - ringCenter), direction)
				local from = ringCenter + out * 11 + Vector3.new(0, 0.6, 0)
				local landAt = now + WARN_TIME + (i - 1) * STAGGER
				table.insert(rocks, { from = from, to = ground, launchAt = landAt - FLIGHT_TIME, landAt = landAt, radius = radius })
			end
		end
		if #rocks == 0 then
			return
		end
		remote:FireAllClients(enemy, rocks, volley)
		for _, rock in rocks do
			task.delay(math.max(0, rock.landAt - workspace:GetServerTimeNow()), function()
				if not wave.Active or not enemy.Parent then
					return
				end
				for p, c in pairs(participants) do
					if eligible(p, c) then
						local d = c.HumanoidRootPart.Position - rock.to
						if flat(d).Magnitude <= rock.radius and d.Y > -2 and d.Y < 8 then
							c:FindFirstChildOfClass("Humanoid"):TakeDamage(damage)
						end
					end
				end
			end)
		end
	end

	-- Health bar, same look as the other brainrots (a bit higher: she is tall).
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHealth"
	gui.Adornee = enemy:FindFirstChild("Torso") or root
	gui.Size = UDim2.fromOffset(220, 52)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	gui.MaxDistance = 140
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
	title.Text = "LA VACA SATURNO SATURNITA"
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
	fill.BackgroundColor3 = Color3.fromRGB(150, 200, 214)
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
		playDeath(enemy)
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

		local target, distance = nearest()
		if state == "Throwing" then
			if target then
				place(root.Position, flat(target.HumanoidRootPart.Position - root.Position))
			end
			if age >= THROW_TIME then
				setState("Seeking")
			end
			return
		end
		if not target then
			enemy:SetAttribute("MotionSpeed", 0)
			return
		end
		local targetPos = target.HumanoidRootPart.Position
		local diff = flat(targetPos - root.Position)
		local now = os.clock()
		if now >= nextThrow and distance <= throwRange then
			nextThrow = now + throwEvery
			place(root.Position, diff)
			setState("Throwing")
			throwVolley(target)
			return
		end

		-- Walk toward the target until about KeepDistance away; then just turn to face them.
		if diff.Magnitude <= keepDistance then
			place(root.Position, diff)
			enemy:SetAttribute("MotionSpeed", 0)
			progressPos, progressAt = root.Position, now
			return
		end
		local destination
		if now < stuckUntil then
			destination = nil
		elseif not sweep(unit(diff, direction), math.min(diff.Magnitude, 3)) then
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
			local reach = if destination == targetPos then math.max(0, d.Magnitude - keepDistance) else d.Magnitude
			moved = tryStep(unit(d, direction), math.min(reach, step))
			if not moved then
				nodes = nil
				requestPath(target)
			end
		end
		if not moved then
			local heading = roamHeading(targetPos)
			if heading then
				moved = tryStep(heading, step)
			end
		end
		enemy:SetAttribute("MotionSpeed", if moved then walkSpeed else 0)
		if now - progressAt > 1.5 then
			if flat(root.Position - progressPos).Magnitude < 1.5 then
				nodes = nil
				nextPath = 0
				detourHeading = nil
				stuckUntil = now + 1.2
			end
			progressPos, progressAt = root.Position, now
		end
	end)
	return { Stop = cleanup }
end

return Behavior
