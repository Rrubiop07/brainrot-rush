-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
local Death = {}
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
function Death.Ragdoll(enemy, direction)
	if enemy:GetAttribute("Ragdolled") then
		return
	end
	enemy:SetAttribute("Ragdolled", true)
	local corpses = workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder", workspace)
	corpses.Name = "EnemyCorpses"
	enemy.Parent = corpses
	game:GetService("CollectionService"):RemoveTag(enemy, "UvanitoAnimated")
	local root, head, torso = enemy.HumanoidRootPart, enemy.Head, enemy.Torso
	direction = Vector3.new(direction.X, 0, direction.Z)
	direction = direction.Magnitude > 0.01 and direction.Unit or root.CFrame.LookVector
	enemy:SetAttribute("DeathDirection", direction)
	local h = enemy:FindFirstChildOfClass("Humanoid")
	h.AutoRotate = false
	h.PlatformStand = true
	h.WalkSpeed = 0
	h.EvaluateStateMachine = false
	-- Brief forward collapse establishes the fall before releasing the loose limbs.
	for _, m in enemy.UvanitoJoints:GetChildren() do
		if m:IsA("Motor6D") then
			m.Transform = CFrame.identity
		end
	end
	local cf = root.CFrame
	root.Anchored = true
	local tip = TweenService:Create(
		root,
		TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{
			CFrame = CFrame.new(cf.Position + Vector3.new(0, 1.4, 0))
				* CFrame.fromAxisAngle(Vector3.yAxis:Cross(direction), math.rad(75))
				* cf.Rotation,
		}
	)
	tip:Play()
	tip.Completed:Wait()
	if not enemy.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DeathDetails"
	folder.Parent = enemy
	local function detail(name, size, cf, color, anchor)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.Parent = folder
		local w = Instance.new("WeldConstraint")
		w.Part0 = anchor
		w.Part1 = p
		w.Parent = p
		return p
	end
	for _, p in enemy:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			if p.Name == "Eye" then
				for _, angle in { -45, 45 } do
					detail(
						"DeathEyeX",
						Vector3.new(0.40, 0.085, 0.07),
						p.CFrame * CFrame.new(0, 0, -0.10) * CFrame.Angles(0, 0, math.rad(angle)),
						Color3.fromRGB(30, 20, 30),
						head
					)
				end
			end
			if p.Name == "Eye" or p.Name == "EyeHighlight" or p.Name == "Pupil" or p.Name == "EyeSocket" then
				p.Transparency = 1
			end
		end
	end
	local mouth = enemy:FindFirstChild("Mouth")
	local cf = mouth.CFrame
	detail(
		"TongueOut",
		Vector3.new(0.30, 0.10, 0.42),
		cf * CFrame.new(0, -0.04, -0.19),
		Color3.fromRGB(229, 101, 139),
		head
	)
	detail(
		"TongueDroop",
		Vector3.new(0.30, 0.44, 0.12),
		cf * CFrame.new(0, -0.26, -0.37) * CFrame.Angles(-0.15, 0, 0),
		Color3.fromRGB(229, 101, 139),
		head
	)
	local constraints = Instance.new("Folder")
	constraints.Name = "RagdollConstraints"
	constraints.Parent = enemy
	local solids = {}
	local function collider(anchor, size, offset)
		local p = detail("RagdollCollider", size, anchor.CFrame * (offset or CFrame.identity), Color3.new(), anchor)
		p.Transparency = 1
		p.CanCollide = true
		p.Massless = false
		p.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.65, 0, 100, 100)
		table.insert(solids, p)
	end
	collider(torso, Vector3.new(3.8, 3.9, 4.7))
	collider(head, Vector3.new(1.4, 2.2, 1.8), CFrame.new(0, -0.1, -0.2))
	for _, name in { "FrontLeft", "FrontRight", "BackLeft", "BackRight" } do
		collider(enemy[name .. "Leg"], Vector3.new(0.65, 2.15, 0.85), CFrame.new(0, -0.25, -0.05))
	end
	-- Joint limits keep limbs attached; proxies collide with scenery without self-snags.
	for i = 1, #solids do
		for k = i + 1, #solids do
			local nc = Instance.new("NoCollisionConstraint")
			nc.Part0 = solids[i]
			nc.Part1 = solids[k]
			nc.Parent = constraints
		end
	end
	for _, j in enemy.UvanitoJoints:GetChildren() do
		if j:IsA("Motor6D") then
			j.Transform = CFrame.identity
			if j.Name ~= "Body" then
				local world = j.Part0.CFrame * j.C0
				local a = Instance.new("Attachment")
				a.CFrame = j.Part0.CFrame:ToObjectSpace(world)
				a.Parent = j.Part0
				local b = Instance.new("Attachment")
				b.CFrame = j.Part1.CFrame:ToObjectSpace(world)
				b.Parent = j.Part1
				local socket = Instance.new("BallSocketConstraint")
				socket.Name = j.Name
				socket.Attachment0 = a
				socket.Attachment1 = b
				socket.LimitsEnabled = true
				socket.UpperAngle = j.Name == "Neck" and 25 or 45
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle = -20
				socket.TwistUpperAngle = 20
				socket.MaxFrictionTorque = 2
				socket.Restitution = 0
				socket.Parent = constraints
				j.Enabled = false
			end
		end
	end
	for _, p in solids do
		if p:CanSetNetworkOwnership() then
			p:SetNetworkOwner(nil)
		end
	end
	local mass = root.AssemblyMass
	root:ApplyImpulseAtPosition(
		direction * mass * 3.5,
		root.AssemblyCenterOfMass + Vector3.new(0, torso.Size.Y * 0.45, 0)
	)
	root.AssemblyAngularVelocity = Vector3.yAxis:Cross(direction) * 5
	root.AssemblyLinearVelocity = direction * 3.5 + Vector3.new(0, 1, 0)
	task.delay(7, function()
		if enemy.Parent then
			for _, p in enemy:GetDescendants() do
				if p:IsA("BasePart") and p.Transparency < 1 then
					TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play()
				end
			end
		end
	end)
	Debris:AddItem(enemy, 8.2)
end
return Death
