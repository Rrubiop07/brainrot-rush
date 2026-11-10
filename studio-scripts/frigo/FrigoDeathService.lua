-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Death = {}
local bound = setmetatable({}, { __mode = "k" })
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
function Death.Ragdoll(enemy, direction)
	if enemy:GetAttribute("Ragdolled") or not enemy:IsDescendantOf(workspace) then
		return
	end
	local root = enemy:FindFirstChild("HumanoidRootPart")
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	direction = flat(direction or root.CFrame.LookVector)
	if direction.Magnitude < 0.01 then
		direction = Vector3.new(0, 0, -1)
	end
	direction = direction.Unit
	enemy:SetAttribute("Ragdolled", true)
	enemy:SetAttribute("DeathDirection", direction)
	enemy:SetAttribute("WalkPreview", false)
	enemy:SetAttribute("AttackStartedAt", 0)
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid.WalkSpeed = 0
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	CollectionService:RemoveTag(enemy, "FrigoAnimated")
	local corpses = workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder", workspace)
	corpses.Name = "EnemyCorpses"
	enemy.Parent = corpses
	local details = enemy:FindFirstChild("DeathDetails")
	local colliders = {}
	local solidNames = {
		Torso = true,
		Head = true,
		NeckMount = true,
		LowerNeck = true,
		NeckBend = true,
		MiddleNeck = true,
		UpperNeck = true,
		Muzzle = true,
		LowerJaw = true,
		ForeheadSlope = true,
		Ear = true,
		TopCap = true,
		LowerDoor = true,
		FreezerDoor = true,
		BottomTrim = true,
		RearPanel = true,
		MainHandle = true,
		FreezerHandle = true,
		BootSole = true,
		BootWelt = true,
		BootToe = true,
		ToeSlope = true,
		BootAnkle = true,
		BootCollar = true,
		UnderChinHair = true,
		NeckHair1 = true,
		NeckHair2 = true,
		TaperedEnd = true,
		TongueOut = true,
		TongueDroop = true,
		TongueTip = true,
	}
	local function segment(part)
		if part.Name == "Torso" then
			return enemy.Torso
		end
		if part.Name == "Head" or part.Name == "LowerJaw" then
			return enemy.Head
		end
		local weld = part:FindFirstChildOfClass("WeldConstraint")
		local anchor = weld and weld.Part0 or part
		if anchor.Name == "LowerJaw" then
			return enemy.Head
		end
		return anchor
	end
	for _, part in enemy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanTouch = false
			part.CanCollide = false
			part.CanQuery = false
			if part.Name == "Eye" or part.Name == "EyeHighlight" or part.Name == "EyeSocket" then
				part.Transparency = 1
			end
			if solidNames[part.Name] then
				part.CanCollide = true
				if
					part.Name == "Torso"
					or part.Name == "Head"
					or part.Name == "BootSole"
					or part.Name == "BootAnkle"
					or part.Name == "NeckBend"
					or part.Name == "MiddleNeck"
					or part.Name == "UpperNeck"
				then
					part.Massless = false
				end
				part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.65, 0, 100, 100)
				table.insert(colliders, part)
			end
		end
	end
	if details then
		for _, p in details:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = 0
			end
		end
	end
	local constraints = Instance.new("Folder")
	constraints.Name = "RagdollConstraints"
	constraints.Parent = enemy
	for i = 1, #colliders do
		for j = i + 1, #colliders do
			local first, second = segment(colliders[i]), segment(colliders[j])
			local bodyPair = first == enemy.Torso or second == enemy.Torso
			if first ~= second and not bodyPair then
				local nc = Instance.new("NoCollisionConstraint")
				nc.Part0 = colliders[i]
				nc.Part1 = colliders[j]
				nc.Parent = constraints
			end
		end
	end
	for _, joint in enemy.FrigoJoints:GetChildren() do
		if joint:IsA("Motor6D") then
			joint.Transform = CFrame.identity
			if joint.Name == "Jaw" then
				joint.C0 = joint.C0 * CFrame.Angles(math.rad(-24), 0, 0)
			elseif joint.Name ~= "RootJoint" then
				local world = joint.Part0.CFrame * joint.C0
				local a0 = Instance.new("Attachment")
				a0.Name = "Ragdoll_" .. joint.Name
				a0.CFrame = joint.Part0.CFrame:ToObjectSpace(world)
				a0.Parent = joint.Part0
				local a1 = Instance.new("Attachment")
				a1.Name = "Ragdoll_" .. joint.Name
				a1.CFrame = joint.Part1.CFrame:ToObjectSpace(world)
				a1.Parent = joint.Part1
				local socket = Instance.new("BallSocketConstraint")
				socket.Name = joint.Name
				socket.Attachment0 = a0
				socket.Attachment1 = a1
				local ankle = joint.Name:find("Ankle") ~= nil
				socket.LimitsEnabled = true
				socket.UpperAngle = ankle and 25
					or joint.Name == "NeckSway" and 55
					or joint.Name == "HeadJoint" and 35
					or 55
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle = ankle and -15 or -35
				socket.TwistUpperAngle = ankle and 15 or 35
				socket.MaxFrictionTorque = 2
				socket.Restitution = 0
				socket.Parent = constraints
				joint.Enabled = false
			end
		end
	end
	for _, p in colliders do
		local ok = p:CanSetNetworkOwnership()
		if ok then
			p:SetNetworkOwner(nil)
		end
	end
	local ok = root:CanSetNetworkOwnership()
	if ok then
		root:SetNetworkOwner(nil)
	end
	-- A small shove above the centre of mass makes him topple along his last walk direction.
	local mass = root.AssemblyMass
	root:ApplyImpulseAtPosition(
		direction * mass * 3.5,
		root.AssemblyCenterOfMass + Vector3.new(0, enemy.Torso.Size.Y * 0.45, 0)
	)
	root:ApplyAngularImpulse(Vector3.yAxis:Cross(direction) * mass * 5 * enemy:GetScale())
	task.delay(7, function()
		if not enemy.Parent then
			return
		end
		for _, p in enemy:GetDescendants() do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(enemy, 8.2)
end
function Death.Bind(enemy)
	if bound[enemy] then
		return
	end
	bound[enemy] = true
	local root = enemy:WaitForChild("HumanoidRootPart")
	local h = enemy:FindFirstChildOfClass("Humanoid")
	h.BreakJointsOnDeath = false
	local lastDirection = flat(root.CFrame.LookVector).Unit
	local elapsed = 0
	local heartbeat, death, removing
	local function cleanup()
		if heartbeat then
			heartbeat:Disconnect()
		end
		if death then
			death:Disconnect()
		end
		if removing then
			removing:Disconnect()
		end
		bound[enemy] = nil
	end
	heartbeat = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		if not root.Parent or not enemy:IsDescendantOf(workspace) then
			cleanup()
			return
		end
		local velocity = flat(root.AssemblyLinearVelocity)
		if velocity.Magnitude > 0.7 then
			lastDirection = velocity.Unit
		end
	end)
	death = h.Died:Connect(function()
		cleanup()
		Death.Ragdoll(enemy, lastDirection)
	end)
	removing = enemy.Destroying:Connect(cleanup)
end
return Death
