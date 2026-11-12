-- Crocodilo (pineapple crocodile) builder, added by Claude (Nov 2026).
-- Blocky upright crocodile: pineapple body with diamond skin, leaf crown, croc head with white-framed
-- sunglasses, arms, legs and a spiky tail. Ground is y = 0, he faces -Z. Motor6Ds live in CrocJoints so the
-- client (CrocodiloAnimation) can walk, bite and dance him. Run Builder.Build() to make a fresh model.
local Builder = {}

local rgb = Color3.fromRGB
local SKIN = rgb(96, 112, 52)
local SKIN_DARK = rgb(70, 84, 38)
local BELLY = rgb(160, 150, 84)
local PINE_BASE = rgb(118, 92, 34)
local PINE_TILE = rgb(226, 172, 62)
local PINE_TILE_2 = rgb(206, 150, 50)
local LEAF = { rgb(70, 140, 52), rgb(88, 160, 60), rgb(56, 118, 46) }
local WHITE = rgb(245, 245, 240)
local LENS = rgb(24, 26, 34)

function Builder.Build()
	local model = Instance.new("Model")
	model.Name = "Crocodilo"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local joints = Instance.new("Folder")
	joints.Name = "CrocJoints"
	joints.Parent = model

	local function part(name, size, cf, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = model
		return p
	end
	local function weld(anchor, p)
		local w = Instance.new("WeldConstraint")
		w.Part0 = anchor
		w.Part1 = p
		w.Parent = p
		return p
	end
	local function detail(anchor, name, size, cf, color, material)
		return weld(anchor, part(name, size, cf, color, material))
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

	-- Root (invisible, anchored; the server moves it).
	local root = part("HumanoidRootPart", Vector3.new(2.6, 5, 2.4), CFrame.new(0, 2.5, 0), SKIN)
	root.Transparency = 1
	root.CanQuery = false
	root.Anchored = true
	model.PrimaryPart = root

	-- Pineapple body: a rounded core with golden diamond tiles on all four sides.
	local body = part("Torso", Vector3.new(3, 3.6, 2.8), CFrame.new(0, 4.2, 0), PINE_BASE)
	body.CanCollide = true
	motor("Body", root, body, CFrame.new(0, 2.6, 0))
	detail(body, "BodyRound", Vector3.new(3.4, 2.8, 2.3), CFrame.new(0, 4.2, 0), PINE_BASE)
	detail(body, "BodyRound", Vector3.new(2.4, 2.8, 3.2), CFrame.new(0, 4.2, 0), PINE_BASE)
	detail(body, "BodyTop", Vector3.new(2.4, 0.4, 2.2), CFrame.new(0, 6.15, 0), PINE_BASE)
	detail(body, "BodyBottom", Vector3.new(2.4, 0.4, 2.2), CFrame.new(0, 2.25, 0), PINE_BASE)
	local function tiles(face)
		-- face: "front", "back", "left", "right"
		for row = 0, 4 do
			local y = 2.75 + row * 0.7
			local shift = (row % 2) * 0.35
			for col = -2, 1 do
				local u = col * 0.7 + 0.35 + shift - 0.35
				if math.abs(u) <= 1.25 then
					local cf
					if face == "front" then
						cf = CFrame.new(u, y, -1.62)
					elseif face == "back" then
						cf = CFrame.new(u, y, 1.62) * CFrame.Angles(0, math.pi, 0)
					elseif face == "left" then
						cf = CFrame.new(-1.72, y, u) * CFrame.Angles(0, math.pi / 2, 0)
					else
						cf = CFrame.new(1.72, y, u) * CFrame.Angles(0, -math.pi / 2, 0)
					end
					local tile = detail(body, "PineappleTile", Vector3.new(0.52, 0.52, 0.1), cf * CFrame.Angles(0, 0, math.rad(45)), (row + col) % 2 == 0 and PINE_TILE or PINE_TILE_2)
					detail(body, "TileSpike", Vector3.new(0.12, 0.12, 0.12), tile.CFrame * CFrame.new(0, 0, -0.08), SKIN_DARK)
				end
			end
		end
	end
	for _, face in { "front", "back", "left", "right" } do
		tiles(face)
	end

	-- Leaf crown on top of the pineapple, behind the head.
	local crownBase = detail(body, "CrownBase", Vector3.new(1.3, 0.5, 1.3), CFrame.new(0, 6.55, 0.5), LEAF[3])
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local tall = i % 2 == 0
		local len = tall and 3.2 or 2.4
		local tilt = math.rad(tall and 22 or 40)
		local base = CFrame.new(crownBase.Position) * CFrame.Angles(0, a, 0) * CFrame.Angles(tilt, 0, 0)
		detail(body, "CrownLeaf", Vector3.new(0.38, len, 0.12), base * CFrame.new(0, len / 2, 0), LEAF[i % 3 + 1])
	end
	detail(body, "CrownLeaf", Vector3.new(0.4, 3.6, 0.14), CFrame.new(crownBase.Position + Vector3.new(0, 1.8, 0)), LEAF[1])

	-- Crocodile head with long snout, teeth, eyes and white-framed sunglasses.
	local head = part("Head", Vector3.new(1.9, 1.1, 1.6), CFrame.new(0, 6.65, -0.55), SKIN)
	motor("Neck", body, head, CFrame.new(0, 6.1, -0.4))
	detail(head, "UpperSnout", Vector3.new(1.35, 0.55, 2.5), CFrame.new(0, 6.5, -2.4), SKIN)
	detail(head, "SnoutTip", Vector3.new(1.45, 0.6, 0.5), CFrame.new(0, 6.52, -3.6), SKIN_DARK)
	for _, side in { -1, 1 } do
		detail(head, "Nostril", Vector3.new(0.18, 0.12, 0.18), CFrame.new(side * 0.32, 6.85, -3.6), rgb(30, 34, 20))
	end
	local jaw = part("LowerJaw", Vector3.new(1.25, 0.32, 2.4), CFrame.new(0, 6.06, -2.35), BELLY)
	motor("Jaw", head, jaw, CFrame.new(0, 6.15, -1.1))
	for i = 0, 4 do
		for _, side in { -1, 1 } do
			detail(head, "Tooth", Vector3.new(0.12, 0.22, 0.14), CFrame.new(side * 0.6, 6.18, -1.6 - i * 0.48), WHITE)
		end
	end
	for _, side in { -1, 1 } do
		detail(head, "EyeBump", Vector3.new(0.55, 0.45, 0.6), CFrame.new(side * 0.5, 7.3, -0.75), SKIN_DARK)
		-- sunglasses
		detail(head, "SunglassLens", Vector3.new(0.62, 0.42, 0.08), CFrame.new(side * 0.48, 7.2, -1.12), LENS, Enum.Material.Glass)
		detail(head, "SunglassFrame", Vector3.new(0.78, 0.09, 0.1), CFrame.new(side * 0.48, 7.45, -1.13), WHITE)
		detail(head, "SunglassFrame", Vector3.new(0.78, 0.07, 0.1), CFrame.new(side * 0.48, 6.97, -1.13), WHITE)
		detail(head, "SunglassFrame", Vector3.new(0.08, 0.5, 0.1), CFrame.new(side * 0.88, 7.21, -1.13), WHITE)
		detail(head, "SunglassArm", Vector3.new(0.07, 0.08, 1.1), CFrame.new(side * 0.95, 7.38, -0.6), WHITE)
	end
	detail(head, "SunglassBridge", Vector3.new(0.22, 0.08, 0.1), CFrame.new(0, 7.38, -1.13), WHITE)

	-- Arms: shoulder motors, claws on the hands.
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local arm = part(name .. "Arm", Vector3.new(0.7, 2.2, 0.75), CFrame.new(side * 1.95, 4.45, -0.1), SKIN)
		motor(name .. "Shoulder", body, arm, CFrame.new(side * 1.8, 5.4, -0.1))
		detail(arm, name .. "Hand", Vector3.new(0.8, 0.4, 0.9), CFrame.new(side * 1.95, 3.2, -0.2), SKIN_DARK)
		for c = -1, 1 do
			detail(arm, "Claw", Vector3.new(0.12, 0.3, 0.12), CFrame.new(side * 1.95 + c * 0.25, 2.95, -0.55), WHITE)
		end
		detail(arm, "ArmScale", Vector3.new(0.74, 0.18, 0.79), CFrame.new(side * 1.95, 4.9, -0.1), SKIN_DARK)
	end

	-- Legs and feet.
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local leg = part(name .. "Leg", Vector3.new(0.95, 2.1, 1.05), CFrame.new(side * 0.85, 1.35, 0.1), SKIN)
		leg.CanCollide = true
		motor(name .. "Hip", body, leg, CFrame.new(side * 0.85, 2.4, 0.1))
		detail(leg, name .. "Foot", Vector3.new(1.15, 0.4, 1.7), CFrame.new(side * 0.85, 0.2, -0.25), SKIN_DARK)
		for c = -1, 1 do
			detail(leg, "ToeClaw", Vector3.new(0.14, 0.14, 0.3), CFrame.new(side * 0.85 + c * 0.35, 0.12, -1.2), WHITE)
		end
		detail(leg, "KneeScale", Vector3.new(0.99, 0.2, 1.09), CFrame.new(side * 0.85, 1.6, 0.1), SKIN_DARK)
	end

	-- Tail: base segment on a motor (it swishes), the rest welded, spikes along the top.
	local tail = part("Tail", Vector3.new(1.4, 1.0, 1.8), CFrame.new(0, 2.7, 2.1), SKIN)
	motor("Tail", body, tail, CFrame.new(0, 2.9, 1.3))
	local segments = {
		{ Vector3.new(1.15, 0.85, 1.7), Vector3.new(0, 2.1, 3.6) },
		{ Vector3.new(0.9, 0.7, 1.6), Vector3.new(0, 1.45, 5.0) },
		{ Vector3.new(0.65, 0.55, 1.5), Vector3.new(0, 0.9, 6.3) },
		{ Vector3.new(0.4, 0.4, 1.3), Vector3.new(0, 0.5, 7.5) },
	}
	for i, s in segments do
		local seg = detail(tail, "TailSegment", s[1], CFrame.new(s[2]) * CFrame.Angles(math.rad(-18), 0, 0), i % 2 == 0 and SKIN_DARK or SKIN)
		detail(tail, "TailSpike", Vector3.new(0.18, 0.32, 0.4), seg.CFrame * CFrame.new(0, s[1].Y / 2 + 0.12, 0), SKIN_DARK)
	end
	detail(tail, "TailSpike", Vector3.new(0.2, 0.35, 0.45), tail.CFrame * CFrame.new(0, 0.62, 0), SKIN_DARK)

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 90
	humanoid.Health = 90
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	for name, value in {
		CharacterId = "Crocodilo",
		CharacterName = "Crocodilo",
		Behavior = "CrocodiloDance",
		GroundOffset = 2.5,
		AgentRadius = 1.8,
		AgentHeight = 9,
		WalkSpeed = 18, -- Claude: faster to make up for the longer 3.9 s dance; 16 -> 18 (user asked for a bit faster)
		BiteDamage = 10,
		AttackRange = 4.5,
		KillXP = 20,
		FirstWave = 12,
		DanceEvery = 5,
		DanceSeconds = 3.9, -- Claude: the full length of his dance sound
		CrocState = "Idle",
		StateStartedAt = 0,
	} do
		model:SetAttribute(name, value)
	end
	game:GetService("CollectionService"):AddTag(model, "CrocodiloAnimated")
	return model
end

return Builder
