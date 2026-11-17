-- Claude (Nov 17 2026): ServerStorage.PatapimBuilder. Builds Brr Brr Patapim's body from Ronaldo's blueprint
-- ("BRR BRR PATAPIM" sheet): broccoli canopy, monkey face with a huge nose and a cream beard, very thin arms,
-- legs that widen downwards like triangles, huge bare feet with toes, roots running down the arms and legs,
-- moss balls dotted on the legs.
--
-- Build(model) replaces model.Visual. The rest of the boss (HumanoidRootPart, Hitbox, Pivot, attributes) is
-- kept. Everything is placed relative to Pivot (on the ground, facing -Z). Joints, all in Visual.Body:
--   Waist     Pivot -> Body   (the whole upper body: canopy, face, beard; crouches and shakes)
--   HipL/HipR Pivot -> LegL/LegR   (each leg carries its foot, toes, roots and moss)
--   ShoulderL/ShoulderR Body -> ArmL/ArmR
-- Character's left is -X. StarterPlayerScripts.PatapimBossClient animates the joints.
local Builder = {}

local LEAF_L = Color3.fromRGB(124, 179, 66)
local LEAF_D = Color3.fromRGB(47, 93, 34)
local ROOT = Color3.fromRGB(101, 67, 43)
local BARK = Color3.fromRGB(196, 138, 92)
local SKIN = Color3.fromRGB(226, 160, 110)
local FUR = Color3.fromRGB(240, 230, 200)
local BROW = Color3.fromRGB(110, 70, 40)
local NAIL = Color3.fromRGB(246, 222, 206)

local base -- Pivot.CFrame while building
local visual

local function part(name, shape, size, cf, color, material, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = base * cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.Parent = parent or visual
	return p
end
local function ball(name, d, pos, color, material, parent)
	return part(name, Enum.PartType.Ball, Vector3.new(d, d, d), CFrame.new(pos), color, material, parent)
end
-- a cylinder (or rod) from a to b, `d` thick
local function rod(name, a, b, d, color, material, parent)
	local len = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	return part(name, Enum.PartType.Cylinder, Vector3.new(len, d, d), cf, color, material, parent)
end
-- an upright cylinder (disc) of diameter d and height h centred at pos
local function column(name, pos, d, h, color, material, parent)
	return part(name, Enum.PartType.Cylinder, Vector3.new(h, d, d), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, parent)
end
local function weldAll(group, main)
	for _, p in group do
		if p ~= main then
			local w = Instance.new("WeldConstraint")
			w.Part0 = main
			w.Part1 = p
			w.Parent = p
		end
	end
end
local function motor(name, part0, part1, at, holder)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	local world = base * CFrame.new(at)
	m.C0 = part0.CFrame:ToObjectSpace(world)
	m.C1 = part1.CFrame:ToObjectSpace(world)
	m.Parent = holder
	return m
end

-- one leg: tapered trunk from the hip down to a huge bare foot, with roots and moss. side = -1 (left) / 1 (right)
local function buildLeg(side, rng)
	local g = {}
	local function add(p)
		table.insert(g, p)
		return p
	end
	local footX = side * 2.35
	local hipX = side * 1.35
	-- the trunk: discs that get wider towards the ground (a triangle from the front)
	local stack = { { 2.4, 4.3, 1.8 }, { 4.1, 3.6, 1.8 }, { 5.8, 3.0, 1.8 }, { 7.4, 2.45, 1.7 }, { 8.9, 2.0, 1.6 }, { 10.1, 1.7, 1.2 } }
	local main
	for i, s in stack do
		local y, d, h = s[1], s[2], s[3]
		local k = (y - 2.4) / (10.1 - 2.4)
		local x = footX + (hipX - footX) * k
		local p = add(column(if i == 3 then (side < 0 and "LegL" or "LegR") else "Trunk", Vector3.new(x, y, 0.15), d, h, BARK, Enum.Material.Wood))
		if i == 3 then
			main = p
		end
	end
	-- foot: a long flat slab, rounded at the front and the heel, with a sloping instep up to the leg
	local fz = -0.7
	local sideways = CFrame.identity -- cylinders lie along X (across the foot)
	add(part("Foot", Enum.PartType.Block, Vector3.new(4.7, 1.6, 5.4), CFrame.new(footX, 0.8, fz - 0.6), SKIN))
	add(part("FootFront", Enum.PartType.Cylinder, Vector3.new(4.7, 1.6, 1.6), CFrame.new(footX, 0.8, fz - 3.3) * sideways, SKIN))
	add(part("Heel", Enum.PartType.Cylinder, Vector3.new(4.5, 2.6, 2.6), CFrame.new(footX, 1.3, fz + 2.0) * sideways, SKIN))
	add(part("Instep", Enum.PartType.Wedge, Vector3.new(4.3, 2.2, 3.8), CFrame.new(footX, 2.7, fz - 1.0), SKIN))
	-- toes: big toe on the inside (towards the middle), getting smaller outwards, with pale nails
	local sizes = { 1.75, 1.35, 1.25, 1.1, 1.0 }
	local x0 = footX - side * 1.62
	for i, d in sizes do
		local x = x0 + side * ((i - 1) * 0.86 + (if i > 1 then 0.18 else 0))
		local z = fz - 4.05 + (i - 1) * 0.12
		local y = d / 2
		add(ball("Toe", d, Vector3.new(x, y, z), SKIN))
		add(part("Nail", Enum.PartType.Cylinder, Vector3.new(0.1, d * 0.6, d * 0.6),
			CFrame.new(x, y + d * 0.2, z - d * 0.36) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-30)), NAIL))
	end
	-- roots: raised strands winding down the leg and spreading over the top of the foot
	for r = 1, 7 do
		local a = (r / 7) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local pts = {}
		for j = 0, 5 do
			local y = 10.0 - j * 1.65
			local k = (y - 2.4) / (10.1 - 2.4)
			local x = footX + (hipX - footX) * math.clamp(k, 0, 1)
			local d = 1.7 + (4.3 - 1.7) * (1 - math.clamp(k, 0, 1))
			local ang = a + j * 0.22 * (if r % 2 == 0 then 1 else -1)
			table.insert(pts, Vector3.new(x + math.cos(ang) * d / 2, y, 0.15 + math.sin(ang) * d / 2))
		end
		-- last point: out onto the foot / ground, splitting into a small fork
		local last = pts[#pts]
		local out = Vector3.new(last.X - footX, 0, last.Z - 0.15)
		out = if out.Magnitude > 0.01 then out.Unit else Vector3.new(0, 0, -1)
		-- the end of each root spreads onto the top of the foot (never out past it)
		local tip = last + out * rng:NextNumber(0.4, 0.9) + Vector3.new(0, -0.9, 0)
		tip = Vector3.new(tip.X, math.max(tip.Y, 1.75), tip.Z)
		table.insert(pts, tip)
		for j = 1, #pts - 1 do
			add(rod("Root", pts[j], pts[j + 1], 0.42 - j * 0.03, ROOT, Enum.Material.Wood))
		end
	end
	-- moss balls dotted on the leg (light and dark green)
	for m = 1, 7 do
		local y = rng:NextNumber(3.4, 9.6)
		local k = (y - 2.4) / (10.1 - 2.4)
		local x = footX + (hipX - footX) * k
		local d = 1.7 + (4.3 - 1.7) * (1 - k)
		local ang = rng:NextNumber(0, math.pi * 2)
		local size = rng:NextNumber(0.75, 1.25)
		add(ball("Moss", size, Vector3.new(x + math.cos(ang) * d / 2, y, 0.15 + math.sin(ang) * d / 2),
			if m % 2 == 0 then LEAF_D else LEAF_L, Enum.Material.Grass))
	end
	weldAll(g, main)
	return main, Vector3.new(hipX, 10.2, 0.15)
end

-- one arm: very thin, hanging from under the canopy, roots along it, tan hand with thin fingers
local function buildArm(side, rng)
	local g = {}
	local function add(p)
		table.insert(g, p)
		return p
	end
	local shoulder = Vector3.new(side * 3.1, 11.5, -0.4)
	local elbow = Vector3.new(side * 4.35, 8.4, -0.6)
	local wrist = Vector3.new(side * 4.75, 5.5, -0.9)
	local main = add(rod(side < 0 and "ArmL" or "ArmR", shoulder, elbow, 0.62, BARK, Enum.Material.Wood))
	add(ball("Elbow", 0.66, elbow, BARK, Enum.Material.Wood))
	add(rod("Forearm", elbow, wrist, 0.56, BARK, Enum.Material.Wood))
	-- two thin roots twisting along the arm
	for r = 0, 1 do
		local pts = {}
		for j = 0, 6 do
			local u = j / 6
			local p = if u < 0.5 then shoulder:Lerp(elbow, u * 2) else elbow:Lerp(wrist, (u - 0.5) * 2)
			local ang = r * math.pi + u * 4
			table.insert(pts, p + Vector3.new(math.cos(ang) * 0.3, 0, math.sin(ang) * 0.3))
		end
		for j = 1, #pts - 1 do
			add(rod("Root", pts[j], pts[j + 1], 0.2, ROOT, Enum.Material.Wood))
		end
	end
	add(rod("Shoulder", shoulder + Vector3.new(-side * 1.2, 0.3, 0), shoulder, 0.7, BARK, Enum.Material.Wood))
	add(ball("Moss", 0.75, shoulder + Vector3.new(side * 0.25, -0.6, 0.1), LEAF_L, Enum.Material.Grass))
	add(ball("Moss", 0.6, elbow + Vector3.new(side * 0.25, 0.6, 0.2), LEAF_D, Enum.Material.Grass))
	-- hand: palm facing the leg, long thin fingers pointing down
	local palm = wrist + Vector3.new(0, -0.65, 0)
	add(part("Hand", Enum.PartType.Block, Vector3.new(0.38, 1.1, 0.95), CFrame.new(palm), SKIN))
	for f = 1, 4 do
		local z = -0.33 + (f - 1) * 0.22
		local top = palm + Vector3.new(0, -0.5, z)
		add(rod("Finger", top, top + Vector3.new(side * 0.06, -0.95 + math.abs(f - 2.5) * 0.12, 0), 0.17, SKIN))
	end
	add(rod("Thumb", palm + Vector3.new(-side * 0.1, -0.1, -0.45), palm + Vector3.new(-side * 0.25, -0.75, -0.62), 0.19, SKIN))
	weldAll(g, main)
	return main, shoulder
end

-- the upper body: canopy of broccoli leaves, monkey face, big nose, cream beard, a short mossy trunk under it
local function buildBody(rng)
	local g = {}
	local function add(p)
		table.insert(g, p)
		return p
	end
	local body = add(part("Body", Enum.PartType.Block, Vector3.new(3.6, 3.0, 2.6), CFrame.new(0, 11.4, 0.1), BARK, Enum.Material.Wood))
	-- canopy: a short, tight cap of broccoli clumps hugging the head (user: "a little shorter, it looks like an
	-- afro"), light clumps with darker ones between
	local c = Vector3.new(0, 15.1, 0.5)
	local clumps = 0
	-- rings of clumps, evenly spaced and mirrored left/right: { height, radius, count, clump size }
	for _, ring in { { -1.8, 3.6, 10, 2.6 }, { -0.3, 3.75, 10, 2.6 }, { 1.2, 3.2, 8, 2.5 }, { 2.4, 2.0, 6, 2.3 } } do
		local y, r, count, size = ring[1], ring[2], ring[3], ring[4]
		for i = 0, count - 1 do
			local a = math.pi / 2 + (i / count) * math.pi * 2 -- starts at the back, symmetric about the middle
			local pos = c + Vector3.new(math.cos(a) * r, y, math.sin(a) * r * 0.85)
			-- leave the face clear (front, below the top ring)
			local front = math.sin(a) < -0.45 and y < 2.0
			if not front then
				clumps += 1
				add(ball("Leaf", size, pos, if clumps % 3 == 0 then LEAF_D else LEAF_L, Enum.Material.Grass))
			end
		end
	end
	add(ball("Leaf", 4.6, c + Vector3.new(0, 0.4, 0.8), LEAF_D, Enum.Material.Grass))
	add(ball("Leaf", 2.4, c + Vector3.new(0, 3.1, 0.3), LEAF_L, Enum.Material.Grass))
	-- hanging clumps on the shoulders, down the body
	for _, p in { Vector3.new(-2.4, 11.6, -0.2), Vector3.new(2.4, 11.6, -0.2), Vector3.new(-1.6, 10.3, 0.6), Vector3.new(1.6, 10.3, 0.6), Vector3.new(0, 10.0, 1.2) } do
		add(ball("Moss", 1.6, p, LEAF_D, Enum.Material.Grass))
	end
	-- face: tan, framed by cream fur
	local fz = -3.1
	add(ball("FaceFur", 4.4, Vector3.new(0, 14.1, fz + 1.5), FUR))
	add(ball("FurCheek", 2.6, Vector3.new(-1.95, 13.5, fz + 0.55), FUR))
	add(ball("FurCheek", 2.6, Vector3.new(1.95, 13.5, fz + 0.55), FUR))
	add(ball("FurCheek", 1.9, Vector3.new(-2.2, 14.8, fz + 0.9), FUR))
	add(ball("FurCheek", 1.9, Vector3.new(2.2, 14.8, fz + 0.9), FUR))
	-- beard: cream fur tapering to a point under the chin
	add(ball("Beard", 2.7, Vector3.new(0, 12.5, fz + 0.45), FUR))
	add(ball("Beard", 2.0, Vector3.new(0, 11.4, fz + 0.5), FUR))
	add(ball("Beard", 1.3, Vector3.new(0, 10.5, fz + 0.55), FUR))
	add(ball("Beard", 0.7, Vector3.new(0, 9.9, fz + 0.6), FUR))
	-- the face: a rounded tan disc with a domed forehead
	add(part("Face", Enum.PartType.Cylinder, Vector3.new(0.9, 3.3, 3.3), CFrame.new(0, 14.6, fz - 0.05) * CFrame.Angles(0, math.rad(90), 0), SKIN))
	add(ball("Forehead", 2.7, Vector3.new(0, 15.4, fz + 0.4), SKIN))
	-- heavy brows
	add(part("BrowL", Enum.PartType.Block, Vector3.new(1.5, 0.45, 0.5), CFrame.new(-0.8, 15.75, fz - 0.6) * CFrame.Angles(0, 0, math.rad(-12)), BROW))
	add(part("BrowR", Enum.PartType.Block, Vector3.new(1.5, 0.45, 0.5), CFrame.new(0.8, 15.75, fz - 0.6) * CFrame.Angles(0, 0, math.rad(12)), BROW))
	-- eyes: white, orange-brown iris, black pupil (EyeIris is tinted red when he is enraged)
	for _, s in { -1, 1 } do
		add(ball("EyeWhite", 0.85, Vector3.new(s * 0.78, 15.15, fz - 0.42), Color3.fromRGB(250, 246, 236)))
		add(ball("EyeIris", 0.52, Vector3.new(s * 0.75, 15.12, fz - 0.7), Color3.fromRGB(196, 120, 40)))
		add(ball("EyePupil", 0.26, Vector3.new(s * 0.74, 15.12, fz - 0.9), Color3.fromRGB(20, 14, 10)))
	end
	-- the nose: a long tan droop from between the eyes down past the chin, ending in a bulb
	local top = Vector3.new(0, 14.75, fz - 0.55)
	-- Claude (user: "make his nose a bit longer"): reaches further down and out than before
	local mid = Vector3.new(0, 13.2, fz - 1.55)
	local tip = Vector3.new(0, 11.3, fz - 2.15)
	add(rod("Nose", top, mid, 1.0, SKIN))
	add(rod("Nose", mid, tip, 1.4, SKIN))
	add(ball("NoseBulb", 1.9, tip + Vector3.new(0, -0.2, -0.05), SKIN))
	add(ball("NoseBridge", 1.05, top, SKIN))
	-- a small smirk beside the nose
	add(part("Mouth", Enum.PartType.Block, Vector3.new(1.0, 0.16, 0.2), CFrame.new(0.95, 13.25, fz - 0.55) * CFrame.Angles(0, 0, math.rad(14)), BROW))
	add(part("Mouth", Enum.PartType.Block, Vector3.new(0.7, 0.16, 0.2), CFrame.new(-0.85, 13.3, fz - 0.55) * CFrame.Angles(0, 0, math.rad(-10)), BROW))
	weldAll(g, body)
	return body
end

function Builder.Build(model)
	local pivot = model:FindFirstChild("Pivot")
	assert(pivot, "the boss needs a Pivot part on the ground")
	base = pivot.CFrame
	local old = model:FindFirstChild("Visual")
	if old then
		old:Destroy()
	end
	visual = Instance.new("Model")
	visual.Name = "Visual"
	visual.Parent = model
	local rng = Random.new(7)
	local body = buildBody(rng)
	local legL, hipL = buildLeg(-1, rng)
	local legR, hipR = buildLeg(1, rng)
	local armL, shoulderL = buildArm(-1, rng)
	local armR, shoulderR = buildArm(1, rng)
	motor("Waist", pivot, body, Vector3.new(0, 10.2, 0.1), body)
	motor("HipL", pivot, legL, hipL, body)
	motor("HipR", pivot, legR, hipR, body)
	motor("ShoulderL", body, armL, shoulderL, body)
	motor("ShoulderR", body, armR, shoulderR, body)
	-- the old Body was welded to the Pivot; the Waist motor replaces that
	-- hitbox: around the new body
	local hitbox = model:FindFirstChild("Hitbox")
	if hitbox then
		local cf, size = visual:GetBoundingBox()
		local weld = hitbox:FindFirstChildOfClass("WeldConstraint")
		local p0 = weld and weld.Part0
		if weld then
			weld.Enabled = false
		end
		hitbox.Size = size
		hitbox.CFrame = cf
		if weld then
			weld.Enabled = true
		end
	end
	local n = 0
	for _, p in visual:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return Builder
