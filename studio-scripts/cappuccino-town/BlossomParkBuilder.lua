-- Claude (Nov 17 2026, user request): "make it like a park of blossoms, make the floor obvious grass and blossom
-- leaves scattered on it and have a couple dirt paths and a lot of the trees". Turns the Moonlit Town's shrine
-- plaza (the open concrete square at the north end, with the little torii shrine) into a cherry blossom park.
-- Studio location: ServerStorage.BlossomParkBuilder (ModuleScript). Run after CappuccinoTownBuilder.Build():
--     require(game.ServerStorage.BlossomParkBuilder).Build()
-- Also puts a tall fence along the park's open north edge (buildFence).
-- Safe to run again: it removes its own BlossomPark model first. The shrine, torii, benches, lanterns and the
-- spawn points are left exactly where they are; trees keep clear of them, the paths and the street ends.
local Park = {}

local rgb = Color3.fromRGB
local C = {
	grass = rgb(92, 146, 66),
	dirt = rgb(128, 94, 62),
	dirtEdge = rgb(104, 76, 52),
	bark = rgb(46, 32, 34),
	sakura = { rgb(255, 210, 226), rgb(248, 172, 202), rgb(232, 128, 170), rgb(252, 190, 212) },
	petal = { rgb(255, 214, 228), rgb(250, 182, 208), rgb(240, 150, 186), rgb(255, 232, 240) },
}

-- the plaza slab: x 2400..2600, z -206.55..-135, top at y 0.6
local PLAZA = { x0 = 2400, x1 = 2600, z0 = -206.55, z1 = -135, top = 0.6 }
local PATH_TOP = 0.64
local PATH_W = 7.5

-- Paths (control points, smoothed into curves): main street end -> through the torii -> shrine steps,
-- and one from each side alley curving in to meet it.
local PATHS = {
	{ Vector3.new(2500, 0, -161), Vector3.new(2500, 0, -172), Vector3.new(2500, 0, -182.5) },
	{ Vector3.new(2435, 0, -151), Vector3.new(2436, 0, -160), Vector3.new(2447, 0, -168), Vector3.new(2467, 0, -171), Vector3.new(2486, 0, -169.5), Vector3.new(2499, 0, -168) },
	{ Vector3.new(2565, 0, -151), Vector3.new(2564, 0, -160), Vector3.new(2553, 0, -168), Vector3.new(2533, 0, -171), Vector3.new(2514, 0, -169.5), Vector3.new(2501, 0, -168) },
}

-- places trees must leave clear: { x, z, radius }
local KEEP_CLEAR = {
	{ 2500, -151, 7 }, { 2456, -159, 7 }, { 2544, -159, 7 }, { 2565, -122, 7 }, -- enemy spawns
	{ 2460, -151, 6 }, { 2540, -151, 6 }, -- benches
	{ 2449, -128, 4 }, { 2551, -135, 4 }, -- lantern posts
	{ 2420, -190, 11 }, { 2581, -193, 11 }, -- the two cherry trees already on the plaza
}
local function clearOfBoxes(x, z)
	if x > 2477 and x < 2523 and z < -164 then -- shrine, torii, stone lanterns and the mist behind them
		return false
	end
	if x > 2479 and x < 2521 and z > -166 then -- main street end
		return false
	end
	if (x > 2422 and x < 2448 or x > 2552 and x < 2578) and z > -155 then -- side alley ends
		return false
	end
	return true
end

local function part(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- decoration that players never stand on or shoot at
local function deco(p)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function folder(parent, name)
	local f = Instance.new("Model")
	f.Name = name
	f.Parent = parent
	return f
end

-- Catmull-Rom: a smooth curve through the control points, sampled every ~2.5 studs
local function smoothPath(pts)
	local out = {}
	for i = 1, #pts - 1 do
		local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, #pts)]
		local steps = math.max(1, math.ceil((p2 - p1).Magnitude / 2.5))
		for s = 0, steps - 1 do
			local t = s / steps
			local t2, t3 = t * t, t * t * t
			table.insert(out, 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
		end
	end
	table.insert(out, pts[#pts])
	return out
end

local pathPoints = {} -- every sampled point of every path, for keeping trees off them

local function buildPath(parent, ctrl, rng)
	local m = folder(parent, "DirtPath")
	local pts = smoothPath(ctrl)
	for i, p in pts do
		table.insert(pathPoints, p)
		local w = PATH_W + rng:NextNumber(-0.4, 0.4)
		-- round joint (a flat disc) so the bends have soft edges; a hair higher than the strips to avoid flicker
		deco(part(m, "Dirt", Vector3.new(0.12, w, w), CFrame.new(p.X, PATH_TOP - 0.055, p.Z) * CFrame.Angles(0, 0, math.pi / 2), C.dirt, Enum.Material.Ground, Enum.PartType.Cylinder))
		local q = pts[i + 1]
		if q then
			local len = (q - p).Magnitude
			local mid = (p + q) / 2
			deco(part(m, "Dirt", Vector3.new(w, 0.12, len), CFrame.lookAt(Vector3.new(mid.X, PATH_TOP - 0.06, mid.Z), Vector3.new(q.X, PATH_TOP - 0.06, q.Z)), C.dirt, Enum.Material.Ground))
		end
		-- a few loose stones along the edges
		if rng:NextNumber() < 0.35 then
			local side = rng:NextNumber() < 0.5 and -1 or 1
			local dir = q and (q - p).Unit or Vector3.zAxis
			local edge = p + Vector3.new(-dir.Z, 0, dir.X) * side * (w / 2 + rng:NextNumber(-0.3, 0.4))
			local s = rng:NextNumber(0.5, 1)
			deco(part(m, "Pebble", Vector3.new(s, s * 0.45, s * 0.8), CFrame.new(edge.X, PATH_TOP + s * 0.1, edge.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), C.dirtEdge, Enum.Material.Slate))
		end
	end
end

local function nearPath(x, z, dist)
	for _, p in pathPoints do
		if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < dist * dist then
			return true
		end
	end
	return false
end

-- Cherry tree in the same style as the rest of the town (CappuccinoTownBuilder's sakura).
local function limb(parent, a, b, thick)
	local len = (b - a).Magnitude
	return part(parent, "Branch", Vector3.new(thick, thick, len + thick * 0.5), CFrame.lookAt((a + b) / 2, b), C.bark, Enum.Material.Wood)
end

local function sakura(parent, base, s, rng, petals)
	local m = folder(parent, "SakuraTree")
	local top = base + Vector3.new(rng:NextNumber(-0.8, 0.8), 8 * s, rng:NextNumber(-0.8, 0.8))
	limb(m, base - Vector3.new(0, 0.5, 0), top, 1.5 * s) -- trunk: solid, like the town's other trees
	local tips = { top + Vector3.new(0, 3.5 * s, 0) }
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local tip = top + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(4, 6.5) * s + Vector3.new(0, rng:NextNumber(2, 4.5) * s, 0)
		deco(limb(m, top, tip, 0.8 * s))
		table.insert(tips, tip)
	end
	local centre = Vector3.zero
	for _, tip in tips do
		centre += tip / #tips
		for _ = 1, rng:NextInteger(2, 3) do
			local size = rng:NextNumber(4.5, 8) * s
			local p = tip + Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(-1, 1.5), rng:NextNumber(-2.5, 2.5)) * s
			deco(part(m, "Blossom", Vector3.new(size, size, size), CFrame.new(p), C.sakura[rng:NextInteger(1, #C.sakura)], Enum.Material.SmoothPlastic, Enum.PartType.Ball))
		end
	end
	if petals then
		local src = deco(part(m, "PetalSource", Vector3.new(12 * s, 2, 12 * s), CFrame.new(centre), C.sakura[1]))
		src.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(rgb(255, 196, 216), rgb(240, 150, 186))
		e.Size = NumberSequence.new(0.45)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(6, 9)
		e.Rate = 1.6
		e.Speed = NumberRange.new(0.3, 1)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0.9, -1.3, 0.4)
		e.Drag = 0.6
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.LightInfluence = 0.7
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Parent = src
	end
	return m
end

-- Claude (Nov 17 2026, user: "add a fence where the park is, there's no fence, and make sure players can't phase"):
-- the park's north edge only had a knee-high stone wall. A tall dark-timber fence with slats now stands on it, and an
-- invisible solid panel runs along it so nobody squeezes between the slats (the town's 60-stud barrier is behind it).
local function buildFence(parent)
	local m = folder(parent, "ParkFence")
	local z = PLAZA.z0 + 0.65 -- on top of the town's NorthLowWall
	local base = 1.4 -- top of the low wall
	local h = 6
	local timber, slat, cap = rgb(58, 40, 30), rgb(92, 64, 44), rgb(52, 56, 70)
	local x0, x1 = PLAZA.x0 + 1, PLAZA.x1 - 1
	local n = math.floor((x1 - x0) / 6)
	for i = 0, n do
		local x = x0 + (x1 - x0) * i / n
		part(m, "FencePost", Vector3.new(0.9, h + 0.6, 0.9), CFrame.new(x, base + (h + 0.6) / 2, z), timber, Enum.Material.Wood)
		deco(part(m, "PostCap", Vector3.new(1.3, 0.4, 1.3), CFrame.new(x, base + h + 0.8, z), cap, Enum.Material.Slate))
	end
	for _, y in { 0.6, h * 0.5, h - 0.3 } do
		part(m, "FenceRail", Vector3.new(x1 - x0, 0.5, 0.5), CFrame.new((x0 + x1) / 2, base + y, z), timber, Enum.Material.Wood)
	end
	deco(part(m, "FenceCap", Vector3.new(x1 - x0 + 1, 0.35, 1.4), CFrame.new((x0 + x1) / 2, base + h + 0.05, z), cap, Enum.Material.Slate))
	-- vertical slats, close together
	local x = x0 + 0.5
	while x < x1 - 0.4 do
		deco(part(m, "Slat", Vector3.new(0.5, h - 0.6, 0.25), CFrame.new(x, base + (h - 0.6) / 2 + 0.3, z + 0.1), slat, Enum.Material.Wood))
		x += 0.85
	end
	-- the invisible solid panel: ground to well above head height, so nobody slips through or jumps over
	local panel = part(m, "FenceBlocker", Vector3.new(PLAZA.x1 - PLAZA.x0, 14, 1), CFrame.new((PLAZA.x0 + PLAZA.x1) / 2, 7, z), Color3.new())
	panel.Transparency = 1
	panel.CanQuery = false
	panel.CanTouch = false
	panel.CastShadow = false
	return m
end

function Park.Build()
	local town = workspace:FindFirstChild("CappuccinoMoonlitTown")
	town = town and town:FindFirstChild("ClaudeTown")
	assert(town, "Run CappuccinoTownBuilder.Build() first")
	local old = town:FindFirstChild("BlossomPark")
	if old then
		old:Destroy()
	end
	table.clear(pathPoints)
	local park = folder(town, "BlossomPark")
	local rng = Random.new(2611)

	-- 1) the concrete becomes grass (same slab, so players still walk and fight on it exactly as before)
	local plaza = town:FindFirstChild("ShrinePlaza", true)
	if plaza then
		if not plaza:GetAttribute("ClaudeOriginalMaterial") then
			plaza:SetAttribute("ClaudeOriginalMaterial", plaza.Material.Name)
			plaza:SetAttribute("ClaudeOriginalColor", plaza.Color)
		end
		plaza.Material = Enum.Material.Grass
		plaza.Color = C.grass
	end

	buildFence(park)

	-- 2) dirt paths
	for _, ctrl in PATHS do
		buildPath(park, ctrl, rng)
	end
	task.wait()

	-- 3) a lot of cherry trees, spread out with room to walk between them
	local trees = folder(park, "Trees")
	local placed = {}
	local tries = 0
	while #placed < 26 and tries < 4000 do
		tries += 1
		local x = rng:NextNumber(PLAZA.x0 + 5, PLAZA.x1 - 5)
		local z = rng:NextNumber(PLAZA.z0 + 5, PLAZA.z1 - 4)
		local ok = clearOfBoxes(x, z) and not nearPath(x, z, PATH_W / 2 + 3.5)
		if ok then
			for _, k in KEEP_CLEAR do
				if (k[1] - x) ^ 2 + (k[2] - z) ^ 2 < k[3] * k[3] then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, p in placed do
				if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < 12.5 * 12.5 then
					ok = false
					break
				end
			end
		end
		if ok then
			local base = Vector3.new(x, PLAZA.top, z)
			table.insert(placed, base)
			sakura(trees, base, rng:NextNumber(0.95, 1.3), rng, #placed % 3 == 0)
		end
	end
	task.wait()

	-- 4) fallen petals scattered over the grass and paths, thicker under the trees
	local petals = folder(park, "FallenPetals")
	local function petalAt(x, z)
		if x < PLAZA.x0 + 0.5 or x > PLAZA.x1 - 0.5 or z < PLAZA.z0 + 0.5 or z > PLAZA.z1 - 0.5 then
			return
		end
		local onPath = nearPath(x, z, PATH_W / 2 + 0.3)
		-- the shrine/torii footprint and the street ends are covered by other parts; only the path shows there
		if not clearOfBoxes(x, z) and not onPath then
			return
		end
		local y = onPath and PATH_TOP + 0.04 or PLAZA.top + 0.03
		local d = rng:NextNumber(0.45, 0.85)
		deco(part(petals, "Petal", Vector3.new(0.04, d, d * rng:NextNumber(0.6, 0.9)), CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), math.pi / 2), C.petal[rng:NextInteger(1, #C.petal)], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	end
	local n = 0
	for _, base in placed do
		for _ = 1, 26 do
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, 8) * rng:NextNumber(0.4, 1)
			petalAt(base.X + math.cos(a) * r, base.Z + math.sin(a) * r)
			n += 1
		end
		if n % 200 < 26 then
			task.wait()
		end
	end
	for _ = 1, 650 do
		petalAt(rng:NextNumber(PLAZA.x0 + 1, PLAZA.x1 - 1), rng:NextNumber(PLAZA.z0 + 1, PLAZA.z1 - 1))
	end
	return #placed .. " trees, " .. #petals:GetChildren() .. " petals"
end

return Park
