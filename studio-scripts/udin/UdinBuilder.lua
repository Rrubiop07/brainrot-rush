-- Udin Din Din Dun builder, added by Claude (Nov 2026).
-- A grumpy orange with a bodybuilder's arms and legs, purple briefs and red/white/black high-tops.
-- About Uvanito's height (~7.9 studs with the leaf). Ground is y = 0, he faces -Z. Motor6Ds live in
-- UdinJoints so the client (UdinAnimation) can walk, punch, bench press, roar and strike his poses.
-- Run Builder.Build() to make a fresh model.
local Builder = {}

local rgb = Color3.fromRGB
local PEEL = rgb(255, 112, 0) -- Claude: deeper orange (user: "too light")
local MUSCLE = rgb(246, 118, 12)
local MUSCLE_DARK = rgb(198, 82, 6)
local MUSCLE_LINE = rgb(170, 66, 4)
local BRIEFS = rgb(74, 42, 72)
local SHOE_WHITE = rgb(240, 238, 232)
local SHOE_RED = rgb(196, 36, 40)
local SHOE_BLACK = rgb(28, 28, 30)
local LEAF = rgb(58, 128, 52)
local STEM = rgb(92, 84, 40)
local FACE_DARK = rgb(120, 52, 22)

local ORANGE_CENTER = Vector3.new(0, 5.3, 0)
local ORANGE_RADIUS = 2.1

function Builder.Build()
	local model = Instance.new("Model")
	model.Name = "UdinDinDinDun"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local joints = Instance.new("Folder")
	joints.Name = "UdinJoints"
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
	local function weld(anchor, p)
		local w = Instance.new("WeldConstraint")
		w.Part0 = anchor
		w.Part1 = p
		w.Parent = p
		return p
	end
	local function detail(anchor, name, size, cf, color, shape)
		return weld(anchor, part(name, size, cf, color, shape))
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
	-- A face feature sitting on the orange's surface, (dx, dy) from the orange's centre, facing outward.
	local function onFace(dx, dy, out)
		local dz = math.sqrt(ORANGE_RADIUS ^ 2 - dx * dx - dy * dy)
		local point = ORANGE_CENTER + Vector3.new(dx, dy, -dz)
		local normal = (point - ORANGE_CENTER).Unit
		return CFrame.lookAt(point + normal * (out or 0), point + normal * ((out or 0) + 1))
	end

	-- Root (invisible, anchored; the server moves it).
	local root = part("HumanoidRootPart", Vector3.new(2.8, 5, 2.4), CFrame.new(0, 2.5, 0), PEEL)
	root.Transparency = 1
	root.CanQuery = false
	root.Anchored = true
	model.PrimaryPart = root

	-- The orange: body and head in one.
	local body = part("Torso", Vector3.one * ORANGE_RADIUS * 2, CFrame.new(ORANGE_CENTER), PEEL, Enum.PartType.Ball)
	body.CanCollide = true
	motor("Body", root, body, CFrame.new(0, 3.3, 0))
	detail(body, "Stem", Vector3.new(0.3, 0.6, 0.3), CFrame.new(0, 7.6, 0.05) * CFrame.Angles(0, 0, math.rad(-12)), STEM)
	detail(body, "Leaf", Vector3.new(1.7, 0.1, 0.8), CFrame.new(0.95, 7.8, 0.05) * CFrame.Angles(0, math.rad(-10), math.rad(18)), LEAF)
	detail(body, "LeafVein", Vector3.new(1.5, 0.12, 0.08), CFrame.new(0.95, 7.8, 0.05) * CFrame.Angles(0, math.rad(-10), math.rad(18)), rgb(88, 156, 70))
	detail(body, "Briefs", Vector3.new(2.9, 0.75, 2.0), CFrame.new(0, 3.3, 0), BRIEFS)
	detail(body, "BriefsFront", Vector3.new(1.6, 0.6, 0.3), CFrame.new(0, 3.15, -0.95), BRIEFS)

	-- Grumpy face.
	for _, side in { -1, 1 } do
		detail(body, "EyeWhite", Vector3.new(0.62, 0.34, 0.1), onFace(side * 0.62, 0.35, 0.02), rgb(240, 236, 226))
		detail(body, "Pupil", Vector3.new(0.24, 0.24, 0.06), onFace(side * 0.55, 0.33, 0.07), rgb(86, 108, 128))
		detail(body, "Brow", Vector3.new(0.82, 0.2, 0.14), onFace(side * 0.62, 0.72, 0.05) * CFrame.Angles(0, 0, side * math.rad(22)), FACE_DARK)
		detail(body, "MouthCorner", Vector3.new(0.3, 0.1, 0.08), onFace(side * 0.52, -0.8, 0.03) * CFrame.Angles(0, 0, side * math.rad(-35)), FACE_DARK)
	end
	detail(body, "Nose", Vector3.new(0.48, 0.55, 0.38), onFace(0, 0.0, 0.12), rgb(240, 100, 0))
	detail(body, "Nostrils", Vector3.new(0.4, 0.08, 0.06), onFace(0, -0.24, 0.3), FACE_DARK)
	local mouth = detail(body, "Mouth", Vector3.new(0.85, 0.12, 0.08), onFace(0, -0.7, 0.03), FACE_DARK)
	mouth:SetAttribute("ClosedMouth", true)
	-- Roaring mouth, hidden until the roar (the client shows it).
	local roar = detail(body, "RoarMouth", Vector3.new(1.05, 0.75, 0.1), onFace(0, -0.78, 0.04), rgb(70, 16, 16))
	roar.Transparency = 1
	roar:SetAttribute("RoarMouth", true)
	local teeth = detail(body, "RoarTeeth", Vector3.new(0.95, 0.14, 0.12), onFace(0, -0.48, 0.06), rgb(240, 236, 226))
	teeth.Transparency = 1
	teeth:SetAttribute("RoarMouth", true)

	-- Arms (Claude: slimmer and more defined, user request): round deltoid cap, a peaked bicep split
	-- from the tricep, elbow joint, a forearm that tapers to the wrist, and a fist.
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local x = side * 2.45
		local upper = part(name .. "UpperArm", Vector3.new(0.95, 1.8, 1.0), CFrame.new(x, 4.65, 0), MUSCLE)
		motor(name .. "Shoulder", body, upper, CFrame.new(side * 2.25, 5.6, 0))
		detail(upper, "Deltoid", Vector3.one * 1.35, CFrame.new(side * 2.4, 5.55, 0), MUSCLE, Enum.PartType.Ball)
		detail(upper, "DeltoidLine", Vector3.new(0.98, 0.08, 1.03), CFrame.new(x, 4.95, 0), MUSCLE_LINE)
		detail(upper, "Bicep", Vector3.new(0.8, 0.85, 0.42), CFrame.new(x, 4.45, -0.55), MUSCLE, Enum.PartType.Ball)
		detail(upper, "BicepPeak", Vector3.new(0.6, 0.5, 0.25), CFrame.new(x, 4.5, -0.75), MUSCLE_DARK)
		detail(upper, "Tricep", Vector3.new(0.78, 1.05, 0.34), CFrame.new(x, 4.6, 0.6), MUSCLE_DARK)
		detail(upper, "ArmSplit", Vector3.new(0.08, 1.2, 0.06), CFrame.new(side * 2.94, 4.55, 0.05), MUSCLE_LINE)
		local fore = part(name .. "Forearm", Vector3.new(0.95, 1.55, 0.95), CFrame.new(side * 2.5, 2.95, 0), MUSCLE)
		motor(name .. "Elbow", upper, fore, CFrame.new(side * 2.45, 3.75, 0))
		detail(fore, "ForearmBulge", Vector3.new(0.85, 0.75, 0.3), CFrame.new(side * 2.55, 3.3, -0.5), MUSCLE_DARK)
		detail(fore, "ForearmOuter", Vector3.new(0.3, 0.9, 0.7), CFrame.new(side * 2.98, 3.25, -0.05), MUSCLE_DARK)
		detail(fore, "Wrist", Vector3.new(0.8, 0.3, 0.8), CFrame.new(side * 2.5, 2.25, 0), MUSCLE_LINE)
		local fist = detail(fore, name .. "Fist", Vector3.new(1.0, 0.9, 1.0), CFrame.new(side * 2.5, 1.7, -0.05), MUSCLE)
		fist:SetAttribute("Fist", side)
		for k = -1, 1 do
			detail(fore, "Knuckle", Vector3.new(0.26, 0.22, 0.22), CFrame.new(side * 2.5 + k * 0.29, 1.4, -0.48), MUSCLE_DARK)
		end
	end

	-- Legs: thigh, calf and a high-top sneaker.
	for _, side in { -1, 1 } do
		local name = side < 0 and "Left" or "Right"
		local leg = part(name .. "Leg", Vector3.new(1.35, 2.3, 1.4), CFrame.new(side * 0.95, 2.2, 0), MUSCLE)
		leg.CanCollide = true
		motor(name .. "Hip", body, leg, CFrame.new(side * 0.95, 3.1, 0))
		detail(leg, "Quad", Vector3.new(1.15, 0.9, 0.35), CFrame.new(side * 0.95, 2.75, -0.78), MUSCLE_DARK)
		detail(leg, "Calf", Vector3.new(1.0, 0.8, 0.4), CFrame.new(side * 0.95, 1.7, 0.78), MUSCLE_DARK)
		local x = side * 0.95
		detail(leg, "Sole", Vector3.new(1.3, 0.32, 2.15), CFrame.new(x, 0.16, -0.15), SHOE_WHITE)
		detail(leg, "ShoeUpper", Vector3.new(1.2, 0.75, 1.75), CFrame.new(x, 0.68, -0.05), SHOE_WHITE)
		detail(leg, "ToeCap", Vector3.new(1.22, 0.48, 0.62), CFrame.new(x, 0.56, -0.95), SHOE_RED)
		detail(leg, "HeelCap", Vector3.new(1.22, 0.85, 0.55), CFrame.new(x, 0.75, 0.62), SHOE_RED)
		detail(leg, "SidePanel", Vector3.new(1.24, 0.28, 0.95), CFrame.new(x, 0.72, -0.15), SHOE_BLACK)
		detail(leg, "Collar", Vector3.new(1.25, 0.32, 1.25), CFrame.new(x, 1.15, 0.15), SHOE_BLACK)
		detail(leg, "Laces", Vector3.new(0.6, 0.12, 0.9), CFrame.new(x, 1.1, -0.45), SHOE_BLACK)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 220 -- Claude: tougher, he arrives late (wave 17)
	humanoid.Health = 220
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	for name, value in {
		CharacterId = "UdinDinDinDun",
		CharacterName = "Udin Din Din Dun",
		Behavior = "UdinPunch",
		GroundOffset = 2.5,
		AgentRadius = 2.8,
		AgentHeight = 8,
		WalkSpeed = 14, -- players walk at 16
		BiteDamage = 9, -- damage per punch (EnemyService scales "BiteDamage" with the wave)
		AttackRange = 5,
		KillXP = 40,
		FirstWave = 17,
		UdinState = "Idle",
		StateStartedAt = 0,
	} do
		model:SetAttribute(name, value)
	end
	game:GetService("CollectionService"):AddTag(model, "UdinAnimated")
	return model
end

return Builder
