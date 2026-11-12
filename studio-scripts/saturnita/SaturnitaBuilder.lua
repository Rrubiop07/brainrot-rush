-- La Vaca Saturno Saturnita builder, added by Claude (Nov 2026). Wave 25 boss.
-- A pale banded planet with a black-and-white cow face and horns, a wide flat Saturn ring round the middle
-- (with rocks riding on it, which she throws), and two thin sticks down to huge bare feet with grey ankle
-- cuffs. Blocky, built from parts; about 17 studs tall, ring 24 across. Ground is y = 0, she faces -Z.
-- Motor6Ds live in SaturnitaJoints so the client (SaturnitaClient) can walk her, spin the ring and pose her.
-- Run Builder.Build() to make a fresh model.
local Builder = {}

local rgb = Color3.fromRGB
local PLANET = rgb(226, 232, 214)
local BANDS = { rgb(188, 214, 194), rgb(234, 222, 188), rgb(184, 208, 216), rgb(214, 226, 200) }
local RING_LIGHT = rgb(214, 212, 204)
local RING_MID = rgb(180, 178, 172)
local RING_DARK = rgb(96, 96, 94)
local COW_WHITE = rgb(244, 242, 236)
local COW_BLACK = rgb(28, 26, 26)
local MUZZLE = rgb(214, 170, 160)
local HORN = rgb(206, 190, 158)
local SKIN = rgb(232, 182, 150)
local SKIN_DARK = rgb(212, 158, 126)
local NAIL = rgb(244, 214, 196)
local CUFF = rgb(120, 124, 124)
local STICK = rgb(150, 110, 72)
local ROCK = { rgb(110, 104, 98), rgb(132, 124, 116), rgb(92, 88, 84) }

local CENTER = Vector3.new(0, 11.5, 0) -- planet centre
local RADIUS = 5
local RING_Y = 9.0 -- below the muzzle, round the lower part of the planet
local RING_TILT = math.rad(8) -- front edge a little lower, like the pictures

function Builder.Build()
	local model = Instance.new("Model")
	model.Name = "LaVacaSaturnita"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local joints = Instance.new("Folder")
	joints.Name = "SaturnitaJoints"
	joints.Parent = model

	local function part(name, size, cf, color, shape, material)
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
		if shape then
			p.Shape = shape
		end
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
	local function detail(anchor, name, size, cf, color, shape, material)
		return weld(anchor, part(name, size, cf, color, shape, material))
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
	local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- cylinders lie along X; this stands them up

	-- Root (invisible, anchored; the server moves it).
	local root = part("HumanoidRootPart", Vector3.new(5, 6, 5), CFrame.new(0, 3, 0), PLANET)
	root.Transparency = 1
	root.CanQuery = false
	root.Anchored = true
	model.PrimaryPart = root

	-- Planet body with soft coloured bands (thin discs just wider than the ball at each height).
	local body = part("Torso", Vector3.one * RADIUS * 2, CFrame.new(CENTER), PLANET, Enum.PartType.Ball)
	body.CanCollide = true
	motor("Body", root, body, CFrame.new(0, CENTER.Y - RADIUS, 0))
	for i, dy in { -3.6, -2.3, 1.7, 3.1, 4.1 } do
		local d = 2 * math.sqrt(RADIUS * RADIUS - dy * dy) + 0.12
		detail(body, "PlanetBand", Vector3.new(0.55, d, d), CFrame.new(CENTER + Vector3.new(0, dy, 0)) * UPRIGHT, BANDS[(i - 1) % #BANDS + 1], Enum.PartType.Cylinder)
	end

	-- Cow head on a short neck, sticking out from the upper front of the planet (Claude, user requests: it
	-- looked glued on, then raised so the face never touches the ring). The head has its own Neck motor so
	-- the client can nod it.
	detail(body, "CowNeck", Vector3.new(2.6, 2.6, 2.8), CFrame.new(0, 12.8, -5.3), COW_WHITE)
	detail(body, "NeckPatch", Vector3.new(2.66, 1.0, 1.6), CFrame.new(0, 13.75, -5.2), COW_BLACK)
	local F = -8.6 -- front of the face
	local head = part("CowHead", Vector3.new(3.8, 3.8, 3.2), CFrame.new(0, 13.7, -7.0), COW_WHITE)
	motor("Neck", body, head, CFrame.new(0, 13.0, -5.2))
	detail(head, "CowForehead", Vector3.new(3.2, 1.0, 2.6), CFrame.new(0, 15.55, -6.8), COW_WHITE)
	for _, side in { -1, 1 } do
		-- black patches round the eyes, white blaze down the middle
		detail(head, "CowPatch", Vector3.new(1.35, 2.2, 0.2), CFrame.new(side * 1.25, 14.2, F - 0.05), COW_BLACK)
		detail(head, "CowPatchSide", Vector3.new(0.2, 2.0, 1.8), CFrame.new(side * 1.95, 14.1, -7.4), COW_BLACK)
		detail(head, "CowEye", Vector3.new(0.6, 0.6, 0.12), CFrame.new(side * 1.05, 14.25, F - 0.17), rgb(250, 248, 240))
		detail(head, "CowPupil", Vector3.new(0.34, 0.4, 0.1), CFrame.new(side * 1.0, 14.2, F - 0.25), rgb(30, 22, 18))
		-- ears: black, with pink inside, sticking out to the sides
		local ear = detail(head, "CowEar", Vector3.new(2.0, 1.0, 0.35), CFrame.new(side * 2.75, 14.7, -6.4) * CFrame.Angles(0, side * math.rad(-20), side * math.rad(-15)), COW_BLACK)
		detail(head, "CowEarInner", Vector3.new(1.4, 0.6, 0.1), ear.CFrame * CFrame.new(side * 0.1, 0, -0.2), rgb(214, 140, 132))
		-- horns: two curving segments up and out
		local base = CFrame.new(side * 1.45, 15.9, -6.4)
		local h1 = detail(head, "Horn", Vector3.new(0.6, 1.4, 0.6), base * CFrame.Angles(0, 0, side * math.rad(-35)) * CFrame.new(0, 0.6, 0), HORN)
		detail(head, "HornTip", Vector3.new(0.42, 1.2, 0.42), h1.CFrame * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, side * math.rad(45)) * CFrame.new(0, 0.5, 0), rgb(186, 170, 138))
	end
	detail(head, "CowMuzzle", Vector3.new(3.0, 1.6, 1.4), CFrame.new(0, 12.4, F - 0.6), MUZZLE)
	for _, side in { -1, 1 } do
		detail(head, "CowNostril", Vector3.new(0.45, 0.4, 0.1), CFrame.new(side * 0.6, 12.6, F - 1.32), rgb(70, 46, 44))
	end
	detail(head, "CowMouth", Vector3.new(1.6, 0.1, 0.1), CFrame.new(0, 11.85, F - 1.32), rgb(110, 70, 66))

	-- The ring: a wide flat disc with darker and lighter stripes and rocks riding on it. It has its own
	-- motor so the client can spin it.
	local ringFrame = CFrame.new(0, RING_Y, 0) * CFrame.Angles(RING_TILT, 0, 0)
	local ring = part("Ring", Vector3.new(0.35, 24, 24), ringFrame * UPRIGHT, RING_LIGHT, Enum.PartType.Cylinder)
	motor("Ring", body, ring, ringFrame)
	for _, s in { { 21.2, RING_DARK, 0.4 }, { 19.6, RING_MID, 0.45 }, { 16.4, RING_DARK, 0.5 }, { 14.6, RING_MID, 0.55 } } do
		detail(ring, "RingStripe", Vector3.new(s[3], s[1], s[1]), ringFrame * UPRIGHT, s[2], Enum.PartType.Cylinder)
	end
	local rocks = 10
	for i = 1, rocks do
		local a = i / rocks * math.pi * 2
		local r = 10.2 + (i % 2) * 0.9
		local size = 0.9 + (i % 3) * 0.3
		local rock = detail(ring, "RingRock", Vector3.new(size, size * 0.8, size * 1.1), ringFrame * CFrame.new(math.cos(a) * r, 0.35 + size * 0.35, math.sin(a) * r) * CFrame.Angles(i, i * 0.7, i * 1.3), ROCK[i % 3 + 1], nil, Enum.Material.Slate)
		rock:SetAttribute("RingRock", i)
	end

	-- Legs: thin stick, grey cuff, huge bare foot with five toes.
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local x = side * 2.6
		local stick = part(name .. "Leg", Vector3.new(0.6, 5.2, 0.6), CFrame.new(side * 2.2, 4.4, 0.6) * CFrame.Angles(0, 0, side * math.rad(-5)), STICK)
		stick.CanCollide = true
		motor(name .. "Hip", body, stick, CFrame.new(side * 2.0, 7.0, 0.6))
		detail(stick, "AnkleCuff", Vector3.new(0.9, 2.5, 2.5), CFrame.new(x, 2.25, 0.6) * UPRIGHT, CUFF, Enum.PartType.Cylinder)
		detail(stick, "CuffRim", Vector3.new(0.2, 2.7, 2.7), CFrame.new(x, 2.72, 0.6) * UPRIGHT, rgb(150, 154, 154), Enum.PartType.Cylinder)
		detail(stick, "Ankle", Vector3.new(2.1, 1.0, 2.1), CFrame.new(x, 1.6, 0.6), SKIN)
		detail(stick, "Foot", Vector3.new(3.2, 1.4, 4.6), CFrame.new(x, 0.75, -0.5), SKIN)
		detail(stick, "Heel", Vector3.new(2.6, 1.2, 1.2), CFrame.new(x, 0.65, 1.7), SKIN_DARK)
		detail(stick, "FootArch", Vector3.new(2.8, 0.5, 3.0), CFrame.new(x, 1.55, -0.6), SKIN)
		for t = 1, 5 do
			-- big toe on the inside (towards the middle), little toe outside
			local tx = x - side * (1.15 - (t - 1) * 0.58)
			local size = ({ 0.95, 0.72, 0.66, 0.6, 0.52 })[t]
			local tz = -2.95 - (t == 1 and 0.15 or 0) + (t - 1) * 0.08
			local toe = detail(stick, "Toe", Vector3.new(size * 0.9, size, size * 1.1), CFrame.new(tx, size / 2, tz), SKIN)
			detail(stick, "Toenail", Vector3.new(size * 0.6, 0.08, size * 0.5), toe.CFrame * CFrame.new(0, size / 2, -size * 0.15), NAIL)
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 1000
	humanoid.Health = 1000
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	for name, value in {
		CharacterId = "LaVacaSaturnita",
		CharacterName = "La Vaca Saturno Saturnita",
		Behavior = "SaturnitaRocks",
		GroundOffset = 3,
		AgentRadius = 4.5,
		AgentHeight = 17,
		WalkSpeed = 7,
		KeepDistance = 22, -- she hangs back and throws rather than walking right up
		RockDamage = 22,
		RockRadius = 6,
		RocksPerVolley = 3,
		ThrowEvery = 3.2,
		ThrowRange = 80,
		KillXP = 150,
		FirstWave = 25,
		SaturnState = "Idle",
		StateStartedAt = 0,
	} do
		model:SetAttribute(name, value)
	end
	game:GetService("CollectionService"):AddTag(model, "SaturnitaAnimated")
	return model
end

return Builder
