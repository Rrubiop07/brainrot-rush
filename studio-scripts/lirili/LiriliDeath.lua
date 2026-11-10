-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- A controlled side fall keeps the large body and connected sandals in contact with the ground.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Death = {}
function Death.Play(enemy, direction, wave)
	if enemy:GetAttribute("Ragdolled") then
		return
	end
	enemy:SetAttribute("Ragdolled", true)
	local root = enemy.PrimaryPart
	local corpses = workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder")
	corpses.Name = "EnemyCorpses"
	corpses.Parent = workspace
	enemy.Parent = corpses
	for _, p in enemy:GetDescendants() do
		if p:IsA("Sound") then
			p:Stop()
		end
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			if p.Name == "Eye" or p.Name == "Pupil" or p.Name == "EyeHighlight" then
				p.Transparency = 1
			end
			if p.Name == "DeadEye" then
				p.Transparency = 0
			end
		end
	end
	local joints = enemy.LiriliJoints
	for _, m in joints:GetChildren() do
		if m:IsA("Motor6D") then
			m.Transform = CFrame.identity
		end
	end
	local clock = enemy:FindFirstChild("ClockCore")
	local joint = joints:FindFirstChild("Clock")
	if clock and joint then
		joint:Destroy()
		clock.CFrame = root.CFrame * CFrame.new(3.8 * enemy:GetScale(), 1.1 * enemy:GetScale(), 0.7 * enemy:GetScale())
		for _, p in enemy:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("ClockPart") then
				p.Anchored = false
				p.Massless = p ~= clock
			end
		end
		clock.CanCollide = true
		if clock:CanSetNetworkOwnership() then
			clock:SetNetworkOwner(nil)
		end
		clock.AssemblyLinearVelocity = root.CFrame.RightVector * 4 + Vector3.new(0, 2, 0)
		clock.AssemblyAngularVelocity = root.CFrame.LookVector * 5 + Vector3.new(0, 1.5, 0)
	end
	-- Release the welded clock completed.
	-- The trunk bends down as one connected chain, instead of detaching through the body.
	joints.Trunk1.C0 *= CFrame.Angles(0.20, 0, -0.18)
	joints.Trunk2.C0 *= CFrame.Angles(0.16, 0, 0.12)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { enemy, corpses }
	local active = workspace:FindFirstChild("ActiveEnemies")
	if active then
		table.insert(ignore, active)
	end
	for _, p in game.Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 3, 0), Vector3.new(0, -30, 0), params)
	local ground = hit and hit.Position.Y or root.Position.Y - (enemy:GetAttribute("GroundOffset") or 5)
	enemy:SetAttribute("DeathGroundY", ground)
	local start = root.CFrame
	local supports = {}
	local scale = enemy:GetScale()
	task.spawn(function()
		RunService.Heartbeat:Wait()
		if not enemy.Parent then
			return
		end
		for _, p in enemy:GetChildren() do
			if p:IsA("BasePart") and p.Transparency < 1 and not p:GetAttribute("ClockPart") then
				table.insert(
					supports,
					{
						offset = start:ToObjectSpace(p.CFrame),
						half = p.Size * 0.5,
						ball = p:IsA("Part") and p.Shape == Enum.PartType.Ball,
					}
				)
			end
		end
		local elapsed = 0
		local connection
		connection = RunService.Heartbeat:Connect(function(dt)
			if not enemy.Parent then
				connection:Disconnect()
				return
			end
			elapsed += dt
			local t = math.min(1, elapsed / 0.75)
			local ease = 1 - (1 - t) ^ 2
			local rotation = start.Rotation * CFrame.Angles(0, 0, -math.pi / 2 * ease)
			local minY = math.huge
			for _, part in supports do
				local cf = rotation * part.offset
				local dx, dy, dz =
					cf.RightVector.Y * part.half.X, cf.UpVector.Y * part.half.Y, cf.LookVector.Y * part.half.Z
				local extent = part.ball and math.sqrt(dx * dx + dy * dy + dz * dz)
					or math.abs(dx) + math.abs(dy) + math.abs(dz)
				minY = math.min(minY, cf.Position.Y - extent)
			end
			local position = start.Position + start.RightVector * (2.1 * scale * ease)
			local floor = workspace:Raycast(
				Vector3.new(position.X, start.Position.Y + 3, position.Z),
				Vector3.new(0, -35, 0),
				params
			)
			local surface = floor and floor.Position.Y or ground
			local contact = surface - minY + 0.025
			local y = math.max(contact, start.Position.Y + (contact - start.Position.Y) * ease)
			root.CFrame = CFrame.new(position.X, y, position.Z) * rotation
			if t >= 1 then
				connection:Disconnect()
				enemy:SetAttribute("LandedAt", workspace:GetServerTimeNow())
				require(script.Parent.LiriliImpact).Create(Vector3.new(position.X, surface, position.Z), scale, wave)
			end
		end)
	end)
	Debris:AddItem(enemy, 9)
end
return Death
