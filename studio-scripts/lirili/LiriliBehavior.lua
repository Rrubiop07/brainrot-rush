-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Lirili Larila (wave 8 heavy stomper): server-authoritative movement, lock-on, stomp and death.
-- Same contract as UvanitoBehavior: Bind(enemy, participants, wave) from the wave EnemyService.
-- Visual poses, the clock orbit/ring and the stomp dust run on clients (LiriliAnimation), driven
-- by attributes: LiriliState + StateStartedAt, MotionSpeed, LockAt + LockTargetId, StompCenter.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Behavior = {}
local TICK = 1 / 20
local STEP_HEIGHT = 2.5
local CORAL = Color3.fromHex("FF5C5C")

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

local function telegraphFolder()
	local f = workspace:FindFirstChild("EnemyTelegraphs")
	if not f then
		f = Instance.new("Folder")
		f.Name = "EnemyTelegraphs"
		f.Parent = workspace
	end
	return f
end

function Behavior.Bind(enemy, participants, wave)
	local root = enemy:FindFirstChild("HumanoidRootPart")
	local h = enemy:FindFirstChildOfClass("Humanoid")
	assert(root and h, "Lirili needs a root and humanoid")
	local groundOffset = enemy:GetAttribute("GroundOffset") or 4.7
	local walkSpeed = enemy:GetAttribute("WalkSpeed") or 6
	local attackRange = enemy:GetAttribute("AttackRange") or 9
	local radius = enemy:GetAttribute("StompRadius") or 9
	local stompDamage = enemy:GetAttribute("StompDamage") or 28
	local windUp = enemy:GetAttribute("WindUp") or 1.1
	local recover = enemy:GetAttribute("Recover") or 1.4
	for _, name in { "FrontLeg", "BackLeg" } do
		local leg = enemy:FindFirstChild(name)
		if leg and leg:IsA("BasePart") then
			leg.CanCollide = true
		end
	end

	local direction = unit(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local state, age = "Seeking", 0
	local lockPlayer = nil
	local nodes, nodeIndex, nextPath, pathPending = nil, 2, 0, false
	local telegraph = nil
	local connection, deadConnection, healthConnection, destroyConnection
	local deadHandled = false

	local function setState(value)
		state = value
		age = 0
		enemy:SetAttribute("LiriliState", value)
		enemy:SetAttribute("StateStartedAt", workspace:GetServerTimeNow())
		if value ~= "Seeking" then
			enemy:SetAttribute("MotionSpeed", 0)
		end
	end

	local function ignoreList()
		local list = { wave.Folder, telegraphFolder() }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		local corpses = workspace:FindFirstChild("EnemyCorpses")
		if corpses then
			table.insert(list, corpses)
		end
		return list
	end
	local function params()
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.RespectCanCollide = true
		p.FilterDescendantsInstances = ignoreList()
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
		return Vector3.new(pos.X, y, pos.Z), hit.Position
	end
	local function place(pos, heading)
		direction = unit(flat(heading), direction)
		root.CFrame = CFrame.lookAt(pos, pos + direction)
	end
	local function blocked(delta)
		if delta.Magnitude < 0.001 then
			return false
		end
		-- Body-sized sweep at knee-to-shoulder height (soles clear kerbs and path edges).
		local hit =
			workspace:Blockcast(root.CFrame * CFrame.new(0, 1.1, -0.3), Vector3.new(4.9, 6.8, 8.0), delta, params())
		return hit ~= nil
	end
	local function clearSight(char)
		local target = char.HumanoidRootPart.Position
		return workspace:Raycast(
			root.Position + Vector3.new(0, 2, 0),
			target - root.Position - Vector3.new(0, 2, 0),
			params()
		) == nil
	end
	local function nearest()
		local best, bestPlayer, dist
		for p, c in pairs(participants) do
			if eligible(p, c) then
				local d = (c.HumanoidRootPart.Position - root.Position).Magnitude
				if not dist or d < dist then
					best, bestPlayer, dist = c, p, d
				end
			end
		end
		return best, bestPlayer, dist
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
				AgentRadius = enemy:GetAttribute("AgentRadius") or 3.2,
				AgentHeight = enemy:GetAttribute("AgentHeight") or 10.4,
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

	-- Existing enemy health bar (same look as Uvanito's). Only ever one per enemy.
	for _, old in enemy:GetChildren() do
		if old:IsA("BillboardGui") and old.Name == "EnemyHealth" then
			old:Destroy()
		end
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHealth"
	gui.Adornee = enemy:FindFirstChild("Head") or root
	gui.Size = UDim2.fromOffset(180, 48)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 85
	gui.AlwaysOnTop = false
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
	title.Text = (enemy:GetAttribute("IsBoss") and "BOSS: " or "")
		.. string.upper(enemy:GetAttribute("CharacterName") or "Lirili Larila")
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
	fill.BackgroundColor3 = Color3.fromRGB(142, 177, 76)
	fill.Parent = panel
	gui.Parent = enemy
	local function updateHealth()
		fill.Size = UDim2.fromScale(math.clamp(h.Health / h.MaxHealth, 0, 1), 0.2)
		amount.Text = string.format("%d / %d", math.ceil(h.Health), h.MaxHealth)
	end
	updateHealth()

	local function clearTelegraph()
		if telegraph then
			telegraph:Destroy()
			telegraph = nil
		end
	end
	local function cleanup()
		for _, c in { connection, deadConnection, healthConnection, destroyConnection } do
			if c then
				c:Disconnect()
			end
		end
		connection, deadConnection, healthConnection, destroyConnection = nil, nil, nil, nil
		clearTelegraph()
	end

	local function onDeath()
		if deadHandled then
			return
		end
		deadHandled = true
		cleanup()
		setState("Dead")
		gui.Enabled = false
		require(script.Parent:WaitForChild("LiriliDeath")).Play(enemy, direction)
	end

	deadConnection = h.Died:Connect(onDeath)
	healthConnection = h.HealthChanged:Connect(function()
		updateHealth()
		if h.Health <= 0 then
			onDeath()
		end
	end)
	destroyConnection = enemy.Destroying:Connect(cleanup)

	local function lockOnto(player)
		if player == lockPlayer then
			return
		end
		lockPlayer = player
		if player then
			-- One lock-on = one LockAt change = one ring on every client.
			enemy:SetAttribute("LockTargetId", player.UserId)
			enemy:SetAttribute("LockAt", workspace:GetServerTimeNow())
			enemy:SetAttribute("LockCount", (enemy:GetAttribute("LockCount") or 0) + 1)
		end
	end

	local function startWindUp(targetChar)
		local now = workspace:GetServerTimeNow()
		if now - (enemy:GetAttribute("LockAt") or 0) > 1.1 then
			enemy:SetAttribute("LockAt", now)
		end
		local look = unit(flat(targetChar.HumanoidRootPart.Position - root.Position), direction)
		place(root.Position, look)
		local centre = root.Position + look * 3.5
		local _, ground = groundBelow(centre, nil)
		local groundPos = ground or (centre - Vector3.new(0, groundOffset, 0))
		enemy:SetAttribute("StompCenter", groundPos)
		clearTelegraph()
		-- Ground ring telegraph: outline at full size + a fill that grows until the stomp lands.
		local ringModel = Instance.new("Model")
		ringModel.Name = "StompTelegraph"
		local function disc(name, diameter, transparency)
			local p = Instance.new("Part")
			p.Name = name
			p.Shape = Enum.PartType.Cylinder
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = CORAL
			p.Transparency = transparency
			p.Size = Vector3.new(0.12, diameter, diameter)
			p.CFrame = CFrame.new(groundPos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
			p.Parent = ringModel
			return p
		end
		for i = 1, 32 do
			local a = i * math.pi * 2 / 32
			local segment = Instance.new("Part")
			segment.Name = "Outline"
			segment.Anchored = true
			segment.CanCollide = false
			segment.CanTouch = false
			segment.CanQuery = false
			segment.Material = Enum.Material.Neon
			segment.Color = CORAL
			segment.Transparency = 0.25
			segment.Size = Vector3.new(0.18, 0.09, radius * math.pi * 2 / 32 * 0.86)
			segment.CFrame = CFrame.new(groundPos + Vector3.new(math.cos(a) * radius, 0.09, math.sin(a) * radius))
				* CFrame.Angles(0, -a, 0)
			segment.Parent = ringModel
		end
		local fillDisc = disc("Fill", 0.5, 0.65)
		ringModel.Parent = telegraphFolder()
		telegraph = ringModel
		TweenService:Create(
			fillDisc,
			TweenInfo.new(windUp, Enum.EasingStyle.Linear),
			{ Size = Vector3.new(0.12, radius * 2, radius * 2) }
		):Play()
		setState("WindUp")
	end

	local function stomp()
		local centre = enemy:GetAttribute("StompCenter")
		setState("Stomp")
		if typeof(centre) == "Vector3" then
			require(script.Parent.LiriliImpact).Create(centre, radius / 5.2, wave, "Stomp")
			for p, c in pairs(participants) do
				if eligible(p, c) then
					local d = c.HumanoidRootPart.Position - centre
					if flat(d).Magnitude <= radius and math.abs(d.Y) < 7 and clearSight(c) then
						c:FindFirstChildOfClass("Humanoid"):TakeDamage(stompDamage)
					end
				end
			end
		end
		local t = telegraph
		if t then
			for _, part in t:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "Hole" then
					TweenService:Create(part, TweenInfo.new(0.35), { Transparency = 1 }):Play()
				end
			end
			Debris:AddItem(t, 0.4)
			telegraph = nil
		end
	end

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
		age = math.max(
			0,
			workspace:GetServerTimeNow() - (enemy:GetAttribute("StateStartedAt") or workspace:GetServerTimeNow())
		)

		if state == "Seeking" then
			local target, player = nearest()
			lockOnto(player)
			if not target then
				enemy:SetAttribute("MotionSpeed", 0)
				return
			end
			local targetPos = target.HumanoidRootPart.Position
			local diff = flat(targetPos - root.Position)
			local visible = clearSight(target)
			if visible and diff.Magnitude <= attackRange and math.abs(targetPos.Y - root.Position.Y) < 7 then
				startWindUp(target)
				return
			end
			local destination
			if visible and not blocked(unit(diff, direction) * math.min(diff.Magnitude, 3)) then
				destination = targetPos
				nodes = nil
			else
				requestPath(target)
				if nodes then
					while nodes[nodeIndex] and flat(nodes[nodeIndex].Position - root.Position).Magnitude < 2.5 do
						nodeIndex += 1
					end
					destination = nodes[nodeIndex] and nodes[nodeIndex].Position
				end
			end
			if destination then
				local d = flat(destination - root.Position)
				local v = unit(d, direction)
				local delta = v * math.min(d.Magnitude, walkSpeed * dt)
				if blocked(delta) then
					requestPath(target)
					enemy:SetAttribute("MotionSpeed", 0)
				else
					local grounded = groundBelow(root.Position + delta, STEP_HEIGHT)
					if grounded then
						place(grounded, v)
						enemy:SetAttribute("MotionSpeed", walkSpeed)
					else
						enemy:SetAttribute("MotionSpeed", 0)
					end
				end
			else
				enemy:SetAttribute("MotionSpeed", 0)
			end
		elseif state == "WindUp" then
			if age >= windUp then
				stomp()
			end
		elseif state == "Stomp" then
			if age >= 0.25 then
				setState("Recover")
			end
		elseif state == "Recover" then
			if age >= recover then
				nextPath = 0
				setState("Seeking")
			end
		end
	end)
	return { Stop = cleanup }
end

return Behavior
