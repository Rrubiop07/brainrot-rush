-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Lirili Larila: two cactus legs, two sandals, elephant head, orbiting alarm clock.
local Builder = {}
function Builder.Build()
	local model = Instance.new("Model")
	model.Name = "LiriliLarila"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local green = Color3.fromRGB(69, 105, 44)
	local rib = Color3.fromRGB(119, 147, 62)
	local skin = Color3.fromRGB(160, 143, 113)
	local lightSkin = Color3.fromRGB(183, 166, 132)
	local leather = Color3.fromRGB(133, 79, 37)
	local soleColor = Color3.fromRGB(63, 46, 31)
	local ivory = Color3.fromRGB(235, 219, 167)
	local gold = Color3.fromRGB(187, 130, 44)
	local joints = Instance.new("Folder")
	joints.Name = "LiriliJoints"
	joints.Parent = model
	local function part(name, size, cf, color, shape)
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
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	local function weld(a, p)
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = p
		w.Parent = p
		return p
	end
	local function detail(a, name, size, cf, color, shape)
		return weld(a, part(name, size, cf, color, shape))
	end
	local function motor(name, a, b, pivot)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = a
		m.Part1 = b
		m.C0 = a.CFrame:ToObjectSpace(pivot)
		m.C1 = b.CFrame:ToObjectSpace(pivot)
		m.Parent = joints
		return m
	end
	local function link(a, name, start, finish, width, color)
		local delta = finish - start
		return detail(
			a,
			name,
			Vector3.new(width, width, delta.Magnitude + 0.04),
			CFrame.lookAt((start + finish) / 2, finish),
			color
		)
	end
	local root = part("HumanoidRootPart", Vector3.new(4.8, 5, 7.3), CFrame.new(0, 5, 0), green)
	root.Transparency = 1
	root.CanQuery = false
	root.Anchored = true
	model.PrimaryPart = root
	local body = part("Torso", Vector3.new(5.7, 6.5, 8.5), CFrame.new(0, 6.5, 0.3), green, Enum.PartType.Ball)
	motor("Body", root, body, root.CFrame)
	-- Long arched elephant body, carried by one front leg and one rear leg.
	-- Segmented vertical cactus ribs follow the rounded silhouette.
	for i = 0, 17 do
		local a = i * math.pi * 2 / 18
		local previous
		for row = 0, 5 do
			local latitude = -0.72 + row * 0.43
			local radius = body.Size / 2 + Vector3.new(0.03, 0.03, 0.03)
			local point = body.Position
				+ Vector3.new(
					math.cos(a) * radius.X * math.cos(latitude),
					radius.Y * math.sin(latitude),
					math.sin(a) * radius.Z * math.cos(latitude)
				)
			if previous then
				link(body, "CactusRib", previous, point, 0.15, rib)
			end
			if i % 3 == 0 and row % 2 == 0 and row < 5 then
				local out = Vector3.new(math.cos(a), 0.2, math.sin(a))
				link(body, "Spine", point, point + out * 0.28 + Vector3.new(0, 0.10, 0), 0.05, ivory)
				link(body, "Spine", point, point + out * 0.23 - Vector3.new(0, 0.09, 0), 0.05, ivory)
			end
			previous = point
		end
	end
	for _, legData in { { "Front", -2.25 }, { "Back", 2.25 } } do
		local name, z0 = legData[1], legData[2]
		local x = 0
		local leg = part(name .. "Leg", Vector3.new(2.65, 4.65, 2.5), CFrame.new(x, 3.12, z0), green)
		motor(name .. "Hip", body, leg, CFrame.new(x, 5.18, z0))
		detail(leg, "HipJoin", Vector3.new(2.62, 2.30, 2.48), CFrame.new(x, 5.30, z0), green, Enum.PartType.Ball)
		for j = 0, 9 do
			local a = j * math.pi * 2 / 10
			detail(
				leg,
				"LegRib",
				Vector3.new(0.14, 4.35, 0.14),
				CFrame.new(x + math.cos(a) * 1.34, 3.15, z0 + math.sin(a) * 1.27),
				rib
			)
		end
		-- The forefoot overlaps the leg, the toes, and the top of the sandal.
		detail(
			leg,
			name .. "Foot",
			Vector3.new(2.95, 1.14, 3.62),
			CFrame.new(x, 0.91, z0 - 0.62),
			green,
			Enum.PartType.Ball
		)
		detail(
			leg,
			"Forefoot",
			Vector3.new(2.93, 0.64, 1.67),
			CFrame.new(x, 0.75, z0 - 1.66),
			green,
			Enum.PartType.Ball
		)
		detail(leg, name .. "SandalSole", Vector3.new(3.27, 0.42, 4.25), CFrame.new(x, 0.21, z0 - 0.59), soleColor)
		detail(leg, "SandalRim", Vector3.new(3.31, 0.14, 4.29), CFrame.new(x, 0.46, z0 - 0.59), leather)
		for toe = 1, 5 do
			local tx = x + (toe - 3) * 0.52
			local tz = z0 - 2.13 + math.abs(toe - 3) * 0.055
			detail(
				leg,
				"Toe",
				Vector3.new(0.59, 0.49, 0.76),
				CFrame.new(tx, 0.69, tz),
				Color3.fromRGB(97, 130, 53),
				Enum.PartType.Ball
			)
			detail(
				leg,
				"CreamToeTip",
				Vector3.new(0.35, 0.24, 0.28),
				CFrame.new(tx, 0.67, tz - 0.30),
				ivory,
				Enum.PartType.Ball
			)
		end
		-- Build continuous bands from one sole edge over the exposed foot to the other.
		for _, band in { { -1.53, 1.47 }, { -2.00, 1.35 } } do
			local z, top = band[1], band[2]
			local profile =
				{ { -1.51, 0.49 }, { -1.42, top * 0.79 }, { -0.88, top - 0.12 }, { 0, top }, { 0.88, top - 0.12 }, {
					1.42,
					top * 0.79,
				}, {
					1.51,
					0.49,
				} }
			for i = 1, #profile - 1 do
				local u, v = profile[i], profile[i + 1]
				local a, b = Vector3.new(x + u[1], u[2], z0 + z), Vector3.new(x + v[1], v[2], z0 + z)
				local delta = b - a
				detail(
					leg,
					"SandalStrap",
					Vector3.new(delta.Magnitude + 0.09, 0.19, 0.34),
					CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(delta.Y, delta.X)),
					leather
				)
			end
			detail(leg, "SandalBuckle", Vector3.new(0.36, 0.10, 0.26), CFrame.new(x, top + 0.10, z0 + z), gold)
		end
	end
	local head = part("Head", Vector3.new(2.6, 2.6, 2.2), CFrame.new(0, 8.65, -3.35), skin)
	motor("Neck", body, head, CFrame.new(0, 8.2, -2.50))
	detail(head, "Forehead", Vector3.new(2.75, 1.45, 2.15), CFrame.new(0, 9.35, -3.32), lightSkin, Enum.PartType.Ball)
	detail(head, "Cheeks", Vector3.new(2.65, 1.35, 1.6), CFrame.new(0, 7.9, -3.65), skin, Enum.PartType.Ball)
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local ear = part(
			name .. "Ear",
			Vector3.new(2.25, 3.05, 0.64),
			CFrame.new(side * 2.15, 8.65, -3.0) * CFrame.Angles(0, side * -0.18, side * -0.18),
			skin
		)
		motor(name .. "Ear", head, ear, CFrame.new(side * 1.1, 9, -3.0))
		detail(
			ear,
			"InnerEar",
			Vector3.new(1.7, 2.32, 0.12),
			ear.CFrame * CFrame.new(0, -0.1, -0.35),
			Color3.fromRGB(133, 113, 93)
		)
		local eye = CFrame.new(side * 0.85, 8.91, -4.49) * CFrame.Angles(0, side * 0.15, 0)
		detail(head, "Eye", Vector3.new(0.66, 0.64, 0.18), eye, ivory, Enum.PartType.Ball)
		detail(
			head,
			"Pupil",
			Vector3.new(0.34, 0.40, 0.11),
			eye * CFrame.new(-side * 0.055, -0.065, -0.12),
			Color3.fromRGB(24, 22, 18),
			Enum.PartType.Ball
		)
		detail(
			head,
			"EyeHighlight",
			Vector3.new(0.10, 0.10, 0.045),
			eye * CFrame.new(-0.075, 0.08, -0.185),
			Color3.new(1, 1, 1),
			Enum.PartType.Ball
		)
		detail(
			head,
			"Brow",
			Vector3.new(0.94, 0.24, 0.25),
			eye * CFrame.new(0, 0.28, -0.10) * CFrame.Angles(0, 0, side * 0.49),
			Color3.fromRGB(84, 65, 47)
		)
		for _, angle in { -0.7, 0.7 } do
			local cross = detail(
				head,
				"DeadEye",
				Vector3.new(0.62, 0.11, 0.10),
				eye * CFrame.new(0, 0, -0.18) * CFrame.Angles(0, 0, angle),
				Color3.fromRGB(30, 23, 18)
			)
			cross.Transparency = 1
		end
		local points = {
			Vector3.new(side * 0.92, 7.70, -4.3),
			Vector3.new(side * 1.24, 7.40, -4.95),
			Vector3.new(side * 1.43, 7.55, -5.5),
			Vector3.new(side * 1.52, 7.88, -5.90),
		}
		for i = 1, 3 do
			link(head, "Tusk", points[i], points[i + 1], 0.31 - i * 0.06, ivory)
		end
	end
	-- Three jointed sections form a hanging trunk with a small upturned tip.
	local points = {
		Vector3.new(0, 8.55, -4.48),
		Vector3.new(0, 7.2, -4.98),
		Vector3.new(0, 5.7, -5.28),
		Vector3.new(0, 4.95, -5.88),
		Vector3.new(0, 5.2, -6.52),
	}
	local previous = head
	for i = 1, 4 do
		local a, b = points[i], points[i + 1]
		local width = 1.04 - i * 0.15
		local section = part(
			"Trunk" .. i,
			Vector3.new(width, width, (b - a).Magnitude + 0.18),
			CFrame.lookAt((a + b) / 2, b),
			i == 1 and lightSkin or skin
		)
		motor("Trunk" .. i, previous, section, CFrame.new(a))
		previous = section
		for j = 1, 2 do
			detail(
				section,
				"TrunkFold",
				Vector3.new(width + 0.03, 0.055, 0.07),
				section.CFrame * CFrame.new(0, -width / 2 - 0.012, (j - 1.5) * 0.38),
				Color3.fromRGB(125, 110, 87)
			)
		end
	end
	for _, side in { -1, 1 } do
		detail(
			previous,
			"Nostril",
			Vector3.new(0.11, 0.13, 0.06),
			previous.CFrame * CFrame.new(side * 0.13, 0, -previous.Size.Z / 2 - 0.035),
			Color3.fromRGB(55, 46, 35),
			Enum.PartType.Ball
		)
	end
	-- Clock uses its own root motor; every clock detail moves as one unit.
	local clockCF = CFrame.new(6.2, 8.2, 0)
	local clock = part(
		"ClockCore",
		Vector3.new(0.48, 1.92, 1.92),
		clockCF * CFrame.Angles(0, math.pi / 2, 0),
		gold,
		Enum.PartType.Cylinder
	)
	local cm = motor("Clock", root, clock, root.CFrame)
	-- C0 at root, C1 at the clock centre; client supplies its complete orbital offset.
	cm.C0 = CFrame.identity
	cm.C1 = clock.CFrame:ToObjectSpace(clockCF)
	cm.Transform = CFrame.new(6.2, 3.2, 0)
	detail(
		clock,
		"ClockFace",
		Vector3.new(0.055, 1.62, 1.62),
		clockCF * CFrame.new(0, 0, -0.27) * CFrame.Angles(0, math.pi / 2, 0),
		ivory,
		Enum.PartType.Cylinder
	)
	for i = 1, 12 do
		local a = i * math.pi / 6
		detail(
			clock,
			"ClockTick",
			Vector3.new(0.055, 0.16, 0.035),
			clockCF * CFrame.new(math.sin(a) * 0.65, math.cos(a) * 0.65, -0.31) * CFrame.Angles(0, 0, -a),
			soleColor
		)
	end
	detail(
		clock,
		"HourHand",
		Vector3.new(0.07, 0.42, 0.04),
		clockCF * CFrame.new(-0.10, 0.12, -0.34) * CFrame.Angles(0, 0, 0.65),
		soleColor
	)
	detail(
		clock,
		"MinuteHand",
		Vector3.new(0.045, 0.65, 0.04),
		clockCF * CFrame.new(0.06, 0.28, -0.35) * CFrame.Angles(0, 0, -0.22),
		soleColor
	)
	detail(
		clock,
		"ClockPin",
		Vector3.new(0.14, 0.14, 0.05),
		clockCF * CFrame.new(0, 0, -0.37),
		gold,
		Enum.PartType.Ball
	)
	for _, side in { -1, 1 } do
		detail(
			clock,
			"ClockBell",
			Vector3.new(0.68, 0.43, 0.65),
			clockCF * CFrame.new(side * 0.64, 1.03, 0) * CFrame.Angles(0, 0, -side * 0.35),
			gold,
			Enum.PartType.Ball
		)
		detail(
			clock,
			"ClockFoot",
			Vector3.new(0.14, 0.32, 0.15),
			clockCF * CFrame.new(side * 0.58, -0.92, 0) * CFrame.Angles(0, 0, side * 0.3),
			soleColor
		)
	end
	detail(clock, "BellHammer", Vector3.new(0.12, 0.30, 0.14), clockCF * CFrame.new(0, 1.03, 0), soleColor)
	local sound = Instance.new("Sound")
	sound.Name = "Alarm"
	sound.SoundId = "rbxassetid://3270235822"
	sound.Volume = 0.45
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = 65
	sound.Parent = clock
	for _, p in model:GetChildren() do
		if
			p:IsA("BasePart")
			and (
				p == clock
				or p.Name:match("Clock")
				or p.Name == "HourHand"
				or p.Name == "MinuteHand"
				or p.Name == "BellHammer"
			)
		then
			p:SetAttribute("ClockPart", true)
			p.CanQuery = false
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 350
	humanoid.Health = 350
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	for name, value in
		{
			CharacterId = "LiriliLarila",
			CharacterName = "Lirili Larila",
			Behavior = "LiriliStomp",
			GroundOffset = 7,
			AgentRadius = 5.74,
			AgentHeight = 14.7,
			KillXP = 60,
			WalkSpeed = 6,
			AttackRange = 8,
			StompRadius = 7,
			StompDamage = 25,
			WindUp = 1.1,
			Recover = 1.5,
			FirstWave = 8,
			LiriliState = "Idle",
			StateStartedAt = 0,
			ClockOrbitRadius = 10.92,
		}
	do
		model:SetAttribute(name, value)
	end
	model:ScaleTo(1.4)
	game:GetService("CollectionService"):AddTag(model, "LiriliAnimated")
	return model
end
return Builder
