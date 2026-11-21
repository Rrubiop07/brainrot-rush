-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Server-authoritative movement, charge collision, and damage. Visual poses live on clients.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local Behavior = {}
-- Claude (Nov 17, user: "Uvanito got stuck, couldn't get on the wooden walking way"): the body check used to
-- start 0.7 studs off the ground, so the 0.73-stud Moonlit Town boardwalks and 0.8 kerbs counted as walls
-- (too low to vault, too high to walk). It now starts 1.2 studs up, so she steps onto them; the top is unchanged.
local WALK_BOX = Vector3.new(3.45, 3.8, 4.8)
local VAULT_BOX = Vector3.new(3.7, 6.7, 5.2)
local MAX_FENCE_HEIGHT = 6.5
local VAULT_SECONDS = 1
local UP = Vector3.yAxis

local function vaultPosition(plan, t)
	local travel = math.clamp((t - 0.18) / 0.64, 0, 1)
	travel = travel * travel * (3 - 2 * travel)
	local climb = math.min(t / 0.30, (1 - t) / 0.30, 1)
	climb = climb * climb * (3 - 2 * climb)
	return plan.start:Lerp(plan.finish, travel) + UP * (plan.lift * climb)
end

local function obstacleHeight(part, groundY)
	if not part:IsA("BasePart") or part == workspace.Terrain then
		return math.huge
	end
	local frame, size = part.CFrame, part.Size
	return part.Position.Y
		+ 0.5 * (math.abs(frame.RightVector.Y) * size.X + math.abs(frame.UpVector.Y) * size.Y + math.abs(
			frame.LookVector.Y
		) * size.Z)
		- groundY
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function unit(v, fallback)
	return v.Magnitude > 0.001 and v.Unit or fallback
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
	assert(root and h, "Uvanito needs a root and humanoid")
	local rng = Random.new()
	local direction = unit(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local state, age, nextPath, clock = "Seeking", 0, 0, 0
	local chargeDirection = direction
	local target
	local nodes, nodeIndex
	local pathPending = false
	local vault, vaultRetryAt = nil, 0
	local pathGoal
	local detourHeading, detourUntil = nil, 0
	local speed = 0
	local chargeTime = 1.5
	local reboundDirection = -direction
	local connection, deadConnection, destroyConnection
	local groundOffset = enemy:GetAttribute("GroundOffset") or 3.2
	local function setState(value)
		state = value
		age = 0
		enemy:SetAttribute("UvanitoState", value)
		enemy:SetAttribute("StateStartedAt", workspace:GetServerTimeNow())
		enemy:SetAttribute("MotionSpeed", 0)
	end
	local function allCharacters()
		local chars = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then
				table.insert(chars, p.Character)
			end
		end
		return chars
	end
	local function environmentParams()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		local ignore = allCharacters()
		table.insert(ignore, wave.Folder)
		local corpses = workspace:FindFirstChild("EnemyCorpses")
		if corpses then
			table.insert(ignore, corpses)
		end
		params.FilterDescendantsInstances = ignore
		return params
	end
	local function validTarget(char)
		for p, c in pairs(participants) do
			if c == char and eligible(p, c) then
				return true
			end
		end
		return false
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
	local function clearSight(char)
		return workspace:Raycast(root.Position, char.HumanoidRootPart.Position - root.Position, environmentParams())
			== nil
	end
	local function place(pos, heading)
		direction = unit(flat(heading), direction)
		root.CFrame = CFrame.lookAt(pos, pos + direction)
	end
	local function groundAt(pos)
		local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), environmentParams())
		if not hit or hit.Normal.Y < 0.55 then
			return nil
		end
		local y = hit.Position.Y + groundOffset
		if math.abs(y - root.Position.Y) > 2.5 then
			return nil
		end
		return Vector3.new(pos.X, y, pos.Z)
	end
	local function obstruction(delta, heading, params)
		if delta.Magnitude < 0.001 then
			return nil
		end
		-- Swept body catches walls/props between updates; the bottom clears studs and gravel.
		local position = root.Position
		local frame = heading and CFrame.lookAt(position, position + heading) or root.CFrame
		return workspace:Blockcast(frame * CFrame.new(0, -0.1, -0.25), WALK_BOX, delta, params or environmentParams())
	end
	local function move(delta, heading)
		local hit = obstruction(delta, heading)
		local allowed = hit and math.max(0, hit.Distance - 0.08) or delta.Magnitude
		local candidate = root.Position + unit(delta, Vector3.zero) * allowed
		local grounded = groundAt(candidate)
		if grounded then
			place(grounded, heading)
		end
		return hit, grounded ~= nil
	end
	-- Keep searching when the navigation mesh cannot provide a route (fences/props).
	-- Hold a chosen direction briefly so equally good routes do not cause jitter.
	local function fallbackDestination(goal, params)
		local origin = root.Position
		if
			detourHeading
			and clock < detourUntil
			and not obstruction(detourHeading * 3, detourHeading, params)
			and groundAt(origin + detourHeading * 3)
		then
			return origin + detourHeading * 5
		end
		local towards = unit(flat(goal - origin), direction)
		local best, bestScore
		for _, degrees in ipairs({ 0, 35, -35, 70, -70, 100, -100, 135, -135, 180 }) do
			local heading = CFrame.Angles(0, math.rad(degrees), 0) * towards
			local hit = obstruction(heading * 5, heading, params)
			local travel = hit and math.max(0, hit.Distance - 0.2) or 5
			if travel >= 1 and groundAt(origin + heading * travel) then
				local score = heading:Dot(towards) * 2 + travel * 0.3 + heading:Dot(detourHeading or direction) * 0.8
				if not bestScore or score > bestScore then
					best, bestScore = heading, score
				end
			end
		end
		detourHeading = best
		detourUntil = clock + 0.8
		return best and origin + best * 5 or nil
	end
	local function vaultBlocked(from, to, heading, params)
		local delta = to - from
		if delta.Magnitude < 0.001 then
			return false
		end
		local center = from + UP * (VAULT_BOX.Y / 2 - groundOffset + 0.22)
		local frame = CFrame.lookAt(center, center + heading)
		return workspace:Blockcast(frame, VAULT_BOX, delta, params) ~= nil
	end
	local function startVault(hit, heading, params)
		local start = root.Position
		local height = obstacleHeight(hit.Instance, start.Y - groundOffset)
		if height < 0.8 or height > MAX_FENCE_HEIGHT or clock < vaultRetryAt then
			return false
		end
		vaultRetryAt = clock + 0.7
		local landingXZ = start + heading * (hit.Distance + 6)
		local groundY = start.Y - groundOffset
		local probe = Vector3.new(landingXZ.X, groundY + 1.2, landingXZ.Z)
		local floor = workspace:Raycast(probe, -UP * 4, params)
		if not floor or floor.Normal.Y < 0.55 then
			return false
		end
		local plan =
			{ start = start, finish = floor.Position + UP * groundOffset, lift = height + 1.35, heading = heading }
		-- Sweep the complete jump before committing, including headroom and the descent.
		local last = start
		for sample = 1, 16 do
			local point = vaultPosition(plan, sample / 16)
			if vaultBlocked(last, point, heading, params) then
				return false
			end
			last = point
		end
		vault = plan
		nodes = nil
		enemy:SetAttribute("VaultSeconds", VAULT_SECONDS)
		setState("Vaulting")
		return true
	end
	local function updateHealth()
		local gui = enemy:FindFirstChild("EnemyHealth")
		if not gui then
			return
		end
		gui.Panel.Fill.Size = UDim2.fromScale(math.clamp(h.Health / h.MaxHealth, 0, 1), 0.2)
		gui.Panel.Amount.Text = string.format("%d / %d", math.ceil(h.Health), h.MaxHealth)
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHealth"
	gui.Adornee = enemy.Head
	gui.Size = UDim2.fromOffset(180, 48)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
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
	title.Text = "UVANITO PECORARITO"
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
	fill.BackgroundColor3 = Color3.fromRGB(172, 91, 207)
	fill.Parent = panel
	gui.Parent = enemy
	updateHealth()
	local healthConnection
	local deadHandled = false
	local function cleanup()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		if deadConnection then
			deadConnection:Disconnect()
			deadConnection = nil
		end
		if destroyConnection then
			destroyConnection:Disconnect()
			destroyConnection = nil
		end
		if healthConnection then
			healthConnection:Disconnect()
			healthConnection = nil
		end
	end
	local function onDeath()
		if deadHandled then
			return
		end
		deadHandled = true
		cleanup()
		setState("Dead")
		gui.Enabled = false
		require(script.Parent:WaitForChild("UvanitoDeath")).Ragdoll(enemy, direction)
	end
	deadConnection = h.Died:Connect(onDeath)
	healthConnection = h.HealthChanged:Connect(function()
		updateHealth()
		if h.Health <= 0 then
			onDeath()
		end
	end)
	destroyConnection = enemy.Destroying:Connect(cleanup)
	local function requestPath(char)
		if not char or not validTarget(char) or pathPending or clock < nextPath then
			return
		end
		nextPath = clock + 1
		pathPending = true
		local start, finish = root.Position, char.HumanoidRootPart.Position
		pathGoal = finish
		task.spawn(function()
			local path = PathfindingService:CreatePath({
				AgentRadius = 3,
				AgentHeight = 7,
				AgentCanJump = false,
				WaypointSpacing = 4,
			})
			local ok = pcall(function()
				path:ComputeAsync(start, finish)
			end)
			pathPending = false
			if wave.Active and enemy.Parent and h.Health > 0 and state == "Seeking" and target == char then
				if ok and path.Status == Enum.PathStatus.Success then
					nodes = path:GetWaypoints()
					nodeIndex = 2
				else
					nodes = nil
				end
			end
		end)
	end
	local function hitPlayer(delta, wall)
		local chars = {}
		for p, c in pairs(participants) do
			if eligible(p, c) then
				table.insert(chars, c)
			end
		end
		if #chars == 0 then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = chars
		local result = workspace:Spherecast(root.Position + chargeDirection * 1.2, 1.6, delta, params)
		local victim
		if result and (not wall or result.Distance <= wall.Distance + 0.05) then
			for _, c in ipairs(chars) do
				if result.Instance:IsDescendantOf(c) then
					victim = c
					break
				end
			end
		end
		-- Shapecasts do not report an initial overlap: check the ram's nose as well.
		if not victim then
			for _, c in ipairs(chars) do
				local v = c.HumanoidRootPart.Position - (root.Position + chargeDirection * 2)
				if flat(v).Magnitude < 2.1 and math.abs(v.Y) < 3 and clearSight(c) then
					victim = c
					break
				end
			end
		end
		if victim and validTarget(victim) and clearSight(victim) then
			return victim
		end
		return nil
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
		if accumulated < 1 / 30 then
			return
		end
		dt = math.min(accumulated, 0.1)
		accumulated = 0
		age = workspace:GetServerTimeNow() - (enemy:GetAttribute("StateStartedAt") or workspace:GetServerTimeNow())
		clock = os.clock()
		if state == "Seeking" then
			local previousTarget = target
			target = nearest()
			if previousTarget ~= target then
				nodes = nil
				nextPath = 0
				detourHeading = nil
				detourUntil = 0
			end
			if not target then
				enemy:SetAttribute("MotionSpeed", 0)
				return
			end
			local targetPos = target.HumanoidRootPart.Position
			local diff = flat(targetPos - root.Position)
			local distance = diff.Magnitude
			local heading = unit(diff, direction)
			local params = environmentParams()
			local directHit = obstruction(heading * math.min(distance, 65), heading, params)
			local visible = clearSight(target)
			if directHit and directHit.Distance <= 3.5 and startVault(directHit, heading, params) then
				return
			end
			if visible and not directHit and distance <= 65 and math.abs(targetPos.Y - root.Position.Y) < 6 then
				place(root.Position, diff)
				nodes = nil
				setState("Alert")
				return
			end
			local destination
			local fenceAhead = directHit
				and directHit.Distance <= 10
				and obstacleHeight(directHit.Instance, root.Position.Y - groundOffset) <= MAX_FENCE_HEIGHT
			if visible and not directHit or fenceAhead and directHit.Distance > 3.5 then
				destination = targetPos
				nodes = nil
			else
				if nodes then
					while nodes[nodeIndex] and flat(nodes[nodeIndex].Position - root.Position).Magnitude < 1 do
						nodeIndex += 1
					end
					destination = nodes[nodeIndex] and nodes[nodeIndex].Position
				end
				requestPath(target)
				if not destination then
					destination = fallbackDestination(targetPos, params)
				end
			end
			local actualSpeed = 0
			if destination then
				local d = flat(destination - root.Position)
				local stepHeading = unit(d, direction)
				local before = root.Position
				local hit, grounded =
					move(stepHeading * math.min(d.Magnitude, (enemy:GetAttribute("WalkSpeed") or 9) * dt), stepHeading)
				actualSpeed = flat(root.Position - before).Magnitude / dt
				if hit or not grounded then
					if hit and startVault(hit, stepHeading, params) then
						return
					end
					nodes = nil
					requestPath(target)
					local fallback = fallbackDestination(targetPos, params)
					if fallback then
						local alternate = unit(flat(fallback - root.Position), direction)
						move(alternate * (enemy:GetAttribute("WalkSpeed") or 9) * dt, alternate)
						actualSpeed = flat(root.Position - before).Magnitude / dt
					end
				end
			end
			enemy:SetAttribute("MotionSpeed", actualSpeed)
		elseif state == "Vaulting" then
			local t = math.clamp(age / VAULT_SECONDS, 0, 1)
			local point = vaultPosition(vault, t)
			if vaultBlocked(root.Position, point, vault.heading, environmentParams()) then
				place(vault.start, vault.heading)
				vaultRetryAt = clock + 1
				vault = nil
				setState("Seeking")
				requestPath(target)
			else
				place(point, vault.heading)
				if t >= 1 then
					vault = nil
					nextPath = 0
					setState("Seeking")
				end
			end
		elseif state == "Alert" then
			if not target or not validTarget(target) then
				setState("Seeking")
				return
			end
			local diff = flat(target.HumanoidRootPart.Position - root.Position)
			place(root.Position, diff)
			if age >= 0.68 then
				if not clearSight(target) or obstruction(diff, unit(diff, direction)) then
					setState("Seeking")
					return
				end
				local lead = flat(target.HumanoidRootPart.AssemblyLinearVelocity) * 0.12
				if lead.Magnitude > 2 then
					lead = lead.Unit * 2
				end
				local aim = unit(diff + lead, direction)
				local offsetAim = (CFrame.Angles(0, math.rad(rng:NextNumber(-4, 4)), 0) * aim).Unit
				chargeDirection = obstruction(offsetAim * diff.Magnitude, offsetAim) and unit(diff, direction)
					or offsetAim
				chargeTime = math.clamp((diff.Magnitude + 12) / (enemy:GetAttribute("ChargeSpeed") or 32), 0.7, 1.75)
				place(root.Position, chargeDirection)
				setState("Charging")
			end
		elseif state == "Charging" then
			-- Aim is locked after the hop. Moving sideways can make this charge miss.
			speed = enemy:GetAttribute("ChargeSpeed") or 32
			local delta = chargeDirection * speed * dt
			local wall = obstruction(delta)
			local victim = hitPlayer(delta, wall)
			if victim then
				victim:FindFirstChildOfClass("Humanoid"):TakeDamage(enemy:GetAttribute("ChargeDamage") or 18)
				enemy:SetAttribute("LastChargeOutcome", "PlayerHit")
				reboundDirection = -chargeDirection
				setState("Recovering")
			elseif wall then
				move(delta, chargeDirection)
				reboundDirection = unit(flat(wall.Normal) - chargeDirection * 0.3, -chargeDirection)
				enemy:SetAttribute("LastChargeOutcome", "WallHit")
				setState("Stunned")
			else
				local _, grounded = move(delta, chargeDirection)
				enemy:SetAttribute("MotionSpeed", speed)
				if not grounded or age >= chargeTime then
					enemy:SetAttribute("LastChargeOutcome", "Missed")
					setState("Recovering")
				end
			end
		elseif state == "Stunned" then
			if age < 0.22 then
				move(reboundDirection * 9 * (1 - age / 0.22) * dt, direction)
			end
			if age >= 1 then
				nextPath = 0
				setState("Seeking")
			end
		elseif state == "Recovering" then
			if age < 0.15 and enemy:GetAttribute("LastChargeOutcome") == "PlayerHit" then
				move(reboundDirection * 5 * dt, direction)
			end
			if age >= 0.65 then
				nextPath = 0
				setState("Seeking")
			end
		end
	end)
	return { Stop = cleanup }
end
return Behavior
