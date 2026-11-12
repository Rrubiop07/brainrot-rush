-- Cappuccino Assassino's Moonlit Town builder, added by Claude (Nov 2026).
-- Rebuilds the arena at Workspace.CappuccinoMoonlitTown as plain parts (the old procedural version is kept in
-- ServerStorage.CappuccinoMoonlitTown_ClaudeBackup). Chunky Roblox style: wide plank street toward a huge moon,
-- timber/plaster houses with upturned eaves, balconies, stairs and lanterns.
-- Usage (command bar): require(game.ServerStorage.CappuccinoTownBuilder).Build()
-- Layout: entrance (south, z~180) -> main plank street -> courtyard -> street -> shrine plaza and moon (north),
-- with a side alley on each side looping from the entrance strip back to the shrine plaza.
local Builder = {}

local rgb = Color3.fromRGB
local C = {
	timber = rgb(58, 40, 30),
	timberLight = rgb(92, 64, 44),
	plaster = rgb(222, 208, 180),
	plasterGrey = rgb(176, 170, 162),
	plasterWarm = rgb(206, 176, 140),
	window = rgb(214, 118, 44),
	windowDim = rgb(190, 100, 38),
	tile = rgb(52, 56, 70),
	tile2 = rgb(66, 70, 86),
	tileEdge = rgb(214, 214, 206),
	rail = rgb(232, 228, 216),
	plank = { rgb(124, 82, 52), rgb(112, 72, 46), rgb(136, 92, 58), rgb(104, 68, 44) },
	plankGap = rgb(40, 28, 20),
	stone = rgb(120, 118, 112),
	stoneDark = rgb(92, 90, 86),
	lantern = rgb(232, 132, 58),
	moon = rgb(232, 236, 230),
	plankLight = { rgb(156, 110, 72), rgb(146, 100, 66), rgb(166, 118, 78), rgb(138, 96, 62) },
	sakura = { rgb(255, 210, 226), rgb(248, 172, 202), rgb(232, 128, 170), rgb(252, 190, 212) },
	bark = rgb(46, 32, 34),
	pine = rgb(30, 52, 50),
	pine2 = rgb(38, 62, 58),
	crate = rgb(150, 108, 66),
	shrub = rgb(52, 92, 60),
}

local CENTER_X = 2500
local STREET_HALF = 11 -- street is 22 studs wide
local STREET_Z_START = 182 -- entrance end
local FLOOR = 10 -- storey height

local model -- the town model being built
local partCount = 0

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
	partCount += 1
	return p
end

-- Decoration that players never stand on or shoot at.
local function deco(p)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Claude (Nov 2026): an invisible, flat walking surface laid over planks or flagstones so feet don't
-- dip into the gaps between them while running. The visible pieces are unchanged.
local function smoothFloor(parent, name, x0, x1, z0, z1, top)
	local p = part(parent, name, Vector3.new(x1 - x0, 0.4, z1 - z0), CFrame.new((x0 + x1) / 2, top - 0.2, (z0 + z1) / 2), Color3.new())
	p.Transparency = 1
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

--------------------------------------------------------------------------------------------------
-- Street
--------------------------------------------------------------------------------------------------
-- Planks running lengthwise (along Z) from zA down to zB, centred on cx, over a dark base that shows as gaps.
local function plankRun(parent, cx, half, zA, zB, colors, seed, kerbs)
	local m = folder(parent, "PlankRun")
	local length = zA - zB
	part(m, "PlankBase", Vector3.new(half * 2, 0.4, length), CFrame.new(cx, 0.2, (zA + zB) / 2), C.plankGap, Enum.Material.Wood)
	smoothFloor(m, "SmoothFloor", cx - half, cx + half, zB, zA, 0.725) -- level with the plank tops
	local rng = Random.new(seed)
	local plankWidth = 1.85
	local i = 0
	for x = cx - half + plankWidth / 2 + 0.05, cx + half - plankWidth / 2, plankWidth + 0.12 do
		i += 1
		-- staggered joints
		local z = zA
		local len = 24 - (i % 3) * 6
		while z > zB do
			len = math.min(len, z - zB)
			local plank = part(m, "Plank", Vector3.new(plankWidth, 0.35, len - 0.15), CFrame.new(x, 0.55, z - len / 2), colors[rng:NextInteger(1, #colors)], Enum.Material.Wood)
			plank.Reflectance = 0.04
			z -= len
			len = rng:NextNumber(18, 26)
		end
	end
	if kerbs then
		for _, side in { -1, 1 } do
			part(m, "Kerb", Vector3.new(1.2, 0.8, length), CFrame.new(cx + side * (half + 0.6), 0.4, (zA + zB) / 2), C.stoneDark, Enum.Material.Slate)
		end
	end
	return m
end

--------------------------------------------------------------------------------------------------
-- House parts (all in the house's local frame: X along the street, +Z away from the street, Y up;
-- the facade is at z = 0 and the street side is -Z)
--------------------------------------------------------------------------------------------------
local function at(house, x, y, z)
	return house.cf * CFrame.new(x, y, z)
end

local function blk(house, name, size, x, y, z, color, material, rot)
	local cf = at(house, x, y, z)
	if rot then
		cf *= rot
	end
	return part(house.model, name, size, cf, color, material)
end

-- Window: amber pane recessed into the wall, timber frame and a square grid.
local function window(house, x, y, w, h, cols, rows)
	blk(house, "WindowGlow", Vector3.new(w, h, 0.2), x, y, 0.35, C.window, Enum.Material.Neon)
	blk(house, "WindowFrame", Vector3.new(w + 0.6, 0.35, 0.5), x, y + h / 2 + 0.15, -0.05, C.timber)
	blk(house, "WindowFrame", Vector3.new(w + 0.6, 0.35, 0.5), x, y - h / 2 - 0.15, -0.1, C.timber)
	blk(house, "WindowFrame", Vector3.new(0.35, h, 0.5), x - w / 2 - 0.15, y, -0.05, C.timber)
	blk(house, "WindowFrame", Vector3.new(0.35, h, 0.5), x + w / 2 + 0.15, y, -0.05, C.timber)
	for c = 1, cols - 1 do
		deco(blk(house, "WindowGrid", Vector3.new(0.16, h, 0.2), x - w / 2 + w * c / cols, y, 0.15, C.timber))
	end
	for r = 1, rows - 1 do
		deco(blk(house, "WindowGrid", Vector3.new(w, 0.16, 0.2), x, y - h / 2 + h * r / rows, 0.15, C.timber))
	end
end

-- Recessed door with a warm glow and a step.
local function door(house, x, w, h, arched)
	blk(house, "DoorGlow", Vector3.new(w, h, 0.2), x, 1 + h / 2, 0.2, C.windowDim, Enum.Material.Neon)
	blk(house, "DoorJamb", Vector3.new(0.6, h + 0.6, 1.4), x - w / 2 - 0.3, 1 + h / 2, 0.5, C.timber)
	blk(house, "DoorJamb", Vector3.new(0.6, h + 0.6, 1.4), x + w / 2 + 0.3, 1 + h / 2, 0.5, C.timber)
	blk(house, "DoorLintel", Vector3.new(w + 1.8, 0.7, 1.4), x, 1 + h + 0.35, 0.5, C.timber)
	if arched then
		for i = 1, 3 do
			local t = i / 4
			local yy = 1 + h + 0.2 + math.sin(t * math.pi) * 1.4
			blk(house, "DoorArch", Vector3.new(w * 0.34, 0.5, 1.2), x - w / 2 + w * t, yy, 0.5, C.timber)
		end
	end
	blk(house, "Step", Vector3.new(w + 2, 0.5, 1.6), x, 0.75, -0.8, C.stone, Enum.Material.Slate)
end

-- Plaster wall panel with a timber frame (beams at the edges and between floors).
local function facade(house, w, floors)
	local H = floors * FLOOR
	house.H = H
	-- Main body (depth) and front plaster
	blk(house, "Body", Vector3.new(w, H, house.depth), 0, 1 + H / 2, house.depth / 2 + 0.3, house.wall)
	blk(house, "Plinth", Vector3.new(w + 0.4, 1, house.depth + 0.4), 0, 0.5, house.depth / 2 + 0.3, C.stoneDark, Enum.Material.Slate)
	-- corner posts and floor beams
	for _, sx in { -1, 1 } do
		blk(house, "CornerPost", Vector3.new(0.9, H, 0.9), sx * (w / 2 - 0.2), 1 + H / 2, 0, C.timber)
	end
	for f = 1, floors do
		blk(house, "FloorBeam", Vector3.new(w + 0.4, 0.7, 0.7), 0, 1 + f * FLOOR - 0.3, -0.05, C.timber)
	end
	-- vertical studs between panels
	local studs = math.max(1, math.floor(w / 7))
	for i = 1, studs do
		local x = -w / 2 + w * i / (studs + 1)
		deco(blk(house, "Stud", Vector3.new(0.45, H, 0.3), x, 1 + H / 2, 0.05, C.timberLight))
	end
end

-- Gable roof with the eave toward the street, layered tile bands, a white tile edge, upturned corners,
-- and closed (stepped) gables at both ends.
local function roof(house, w, baseY, rise, overhang)
	local d = house.depth
	local run = d / 2 + overhang
	local slope = math.atan2(rise, run)
	local len = math.sqrt(run * run + rise * rise)
	local m = house.model
	for _, front in { true, false } do
		local cf = at(house, 0, baseY + rise / 2, front and (d / 2 + 0.3 - run / 2) or (d / 2 + 0.3 + run / 2))
			* CFrame.Angles(front and -slope or slope, 0, 0)
		part(m, "Roof", Vector3.new(w + 4, 0.8, len), cf, C.tile, Enum.Material.Slate)
		-- tile bands (alternating shades) on top of the slope
		local bands = 5
		for b = 1, bands do
			local along = -len / 2 + len * (b - 0.5) / bands
			deco(part(m, "TileBand", Vector3.new(w + 4.2, 0.35, len / bands * 0.55), cf * CFrame.new(0, 0.55, along), b % 2 == 0 and C.tile2 or C.tile, Enum.Material.Slate))
		end
		-- white tile edge along the eave
		local eaveEdge = cf * CFrame.new(0, 0.1, front and -len / 2 or len / 2)
		deco(part(m, "TileEdge", Vector3.new(w + 4.4, 0.45, 0.7), eaveEdge, C.tileEdge))
		-- upturned corners
		for _, sx in { -1, 1 } do
			local corner = eaveEdge * CFrame.new(sx * (w / 2 + 2.2), 0, 0)
			local curl = corner * CFrame.Angles(front and math.rad(32) or -math.rad(32), 0, sx * math.rad(-28)) * CFrame.new(sx * 0.9, 0.7, 0)
			deco(part(m, "UpturnedCorner", Vector3.new(2.2, 0.5, 0.9), curl, C.tileEdge))
			deco(part(m, "UpturnedCornerTip", Vector3.new(0.9, 0.5, 0.7), curl * CFrame.new(sx * 1.3, 0.35, 0) * CFrame.Angles(0, 0, sx * math.rad(-25)), C.tileEdge))
		end
	end
	-- ridge cap
	deco(part(m, "Ridge", Vector3.new(w + 4.6, 0.9, 1.2), at(house, 0, baseY + rise + 0.3, d / 2 + 0.3), C.tileEdge))
	-- closed gables: stepped plaster triangles with a timber edge on both ends
	local steps = 5
	for _, sx in { -1, 1 } do
		for s = 0, steps - 1 do
			local h = rise / steps
			local width = d * (1 - s / steps)
			blk(house, "Gable", Vector3.new(0.6, h, width), sx * (w / 2 - 0.3), baseY + h * (s + 0.5), d / 2 + 0.3, house.wall)
		end
		blk(house, "GableBeam", Vector3.new(0.7, 0.6, d), sx * (w / 2 - 0.25), baseY + 0.3, d / 2 + 0.3, C.timber)
	end
end

-- Hanging paper lantern under the eave.
local function lantern(house, x, y)
	local m = house.model
	deco(blk(house, "LanternCord", Vector3.new(0.15, 1.4, 0.15), x, y + 1.6, -1.6, C.timber))
	local body = deco(blk(house, "Lantern", Vector3.new(1.3, 1.7, 1.3), x, y, -1.6, C.lantern, Enum.Material.Neon))
	deco(blk(house, "LanternCap", Vector3.new(1.5, 0.25, 1.5), x, y + 0.95, -1.6, C.timber))
	deco(blk(house, "LanternCap", Vector3.new(1.5, 0.25, 1.5), x, y - 0.95, -1.6, C.timber))
	local light = Instance.new("PointLight")
	light.Color = C.lantern
	light.Range = 16
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = body
	return m
end

-- Balcony across the front of an upper floor, with a white railing and brackets.
local function balcony(house, w, floorY, depth)
	blk(house, "BalconyFloor", Vector3.new(w - 1, 0.6, depth), 0, floorY, -depth / 2, C.timberLight, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		deco(blk(house, "BalconyBracket", Vector3.new(0.5, 1.6, depth * 0.8), sx * (w / 2 - 1.5), floorY - 1, -depth / 2 + 0.3, C.timber))
	end
	local railY = floorY + 1.6
	blk(house, "Rail", Vector3.new(w - 1, 0.3, 0.3), 0, railY, -depth + 0.2, C.rail)
	blk(house, "Rail", Vector3.new(w - 1, 0.2, 0.2), 0, floorY + 0.5, -depth + 0.2, C.rail)
	for _, sx in { -1, 1 } do
		blk(house, "Rail", Vector3.new(0.3, 0.3, depth), sx * (w / 2 - 0.65), railY, -depth / 2, C.rail)
	end
	local count = math.floor((w - 1) / 1.1)
	for i = 0, count do
		deco(blk(house, "Baluster", Vector3.new(0.18, 1.3, 0.18), -(w - 1) / 2 + (w - 1) * i / count, floorY + 1, -depth + 0.2, C.rail))
	end
end

-- Exterior stair climbing along the facade to an upper landing.
local function stair(house, xStart, dirX, topY, landingW)
	local steps = math.floor(topY / 0.9)
	local run = 1.1
	for i = 1, steps do
		blk(house, "StairStep", Vector3.new(run + 0.1, 0.5, 2.6), xStart + dirX * (i - 0.5) * run, i * (topY / steps) - 0.25, -1.4, C.timberLight, Enum.Material.Wood)
	end
	local xEnd = xStart + dirX * steps * run
	blk(house, "StairLanding", Vector3.new(landingW, 0.5, 2.8), xEnd + dirX * landingW / 2, topY - 0.25, -1.4, C.timberLight, Enum.Material.Wood)
	-- white rail along the stair
	local midX = xStart + dirX * steps * run / 2
	local railLen = math.sqrt((steps * run) ^ 2 + topY ^ 2)
	-- Claude: decoration only, so wide enemies (Lirili) don't catch on rails sticking into the alleys
	deco(blk(house, "StairRail", Vector3.new(railLen, 0.25, 0.25), midX, topY / 2 + 1.6, -2.7, C.rail, nil, CFrame.Angles(0, 0, dirX * math.atan2(topY, steps * run))))
	for i = 0, steps, 3 do
		deco(blk(house, "StairPost", Vector3.new(0.2, 1.6, 0.2), xStart + dirX * i * run, i * (topY / steps) + 0.8, -2.7, C.rail))
	end
end

--------------------------------------------------------------------------------------------------
-- House designs
--------------------------------------------------------------------------------------------------
local Designs = {}

-- A: two storeys, full-width balcony upstairs.
function Designs.Balcony(house)
	local w = house.width
	facade(house, w, 2)
	door(house, -w / 4, 3.2, 6.5, false)
	window(house, w / 5, 5, w * 0.32, 4.2, 3, 2)
	balcony(house, w, 1 + FLOOR, 3.2)
	window(house, -w / 4, 15.5, w * 0.3, 4.6, 3, 2)
	window(house, w / 4, 15.5, w * 0.3, 4.6, 3, 2)
	roof(house, w, 1 + 2 * FLOOR, 6.5, 3.8)
	lantern(house, -w / 2 + 1.5, 2 * FLOOR - 1.4)
end

-- B: tall three storeys with an outside stair to the second floor.
function Designs.Stair(house)
	local w = house.width
	facade(house, w, 3)
	door(house, w / 4, 3, 6.5, false)
	window(house, -w / 4, 5, w * 0.3, 3.8, 2, 2)
	window(house, w / 4, 15, w * 0.32, 4.4, 3, 2)
	window(house, -w / 4, 25, w * 0.3, 4.4, 2, 2)
	window(house, w / 4, 25, w * 0.3, 4.4, 2, 2)
	stair(house, -w / 2 + 1, 1, 1 + FLOOR, 3)
	roof(house, w, 1 + 3 * FLOOR, 7, 3.5)
	lantern(house, w / 2 - 1.5, 3 * FLOOR - 1.4)
	lantern(house, -w / 2 + 2, FLOOR - 0.5)
end

-- C: two storeys over a deep porch with an arched, glowing door.
function Designs.Porch(house)
	local w = house.width
	facade(house, w, 2)
	-- upper floor overhangs the porch on posts
	blk(house, "PorchRoof", Vector3.new(w, 1, 3.5), 0, 1 + FLOOR - 0.5, -1.75, C.timber)
	for _, sx in { -1, 1 } do
		blk(house, "PorchPost", Vector3.new(0.8, FLOOR - 1, 0.8), sx * (w / 2 - 0.6), 1 + (FLOOR - 1) / 2, -3.2, C.timber)
	end
	blk(house, "PorchDeck", Vector3.new(w, 0.6, 3.5), 0, 1.3, -1.75, C.timberLight, Enum.Material.Wood)
	door(house, 0, 3.6, 6.5, true)
	window(house, -w / 2 + 2.6, 5.5, 2.8, 3.6, 2, 2)
	window(house, 0, 15.5, w * 0.55, 4.6, 4, 2)
	roof(house, w, 1 + 2 * FLOOR, 6, 3.8)
	lantern(house, 0, FLOOR - 1.2)
end

-- D: wide single-storey-and-a-half shop with a big grid window front.
function Designs.Shop(house)
	local w = house.width
	local H = FLOOR * 1.4
	house.H = H
	-- body
	blk(house, "Body", Vector3.new(w, H, house.depth), 0, 1 + H / 2, house.depth / 2 + 0.3, house.wall)
	blk(house, "Plinth", Vector3.new(w + 0.4, 1, house.depth + 0.4), 0, 0.5, house.depth / 2 + 0.3, C.stoneDark, Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		blk(house, "CornerPost", Vector3.new(0.9, H, 0.9), sx * (w / 2 - 0.2), 1 + H / 2, 0, C.timber)
	end
	window(house, -w / 6, 5.2, w * 0.55, 6, 6, 3)
	door(house, w / 2 - 3.5, 3.2, 6.5, false)
	-- sign board under the eave
	blk(house, "SignBoard", Vector3.new(w * 0.5, 1.6, 0.4), -w / 8, H - 0.6, -0.4, C.timber)
	deco(blk(house, "SignText", Vector3.new(w * 0.42, 0.8, 0.1), -w / 8, H - 0.6, -0.65, C.lantern, Enum.Material.Neon))
	roof(house, w, 1 + H, 5, 4.5)
	lantern(house, -w / 2 + 1.6, H - 2)
	lantern(house, w / 2 - 1.6, H - 2)
end

-- A few windows on the back wall too, since the backs face the side alleys.
local function backWindows(house)
	local back = { cf = house.cf * CFrame.new(0, 0, house.depth + 0.6) * CFrame.Angles(0, math.pi, 0), model = house.model }
	local w = house.width
	for _, y in (house.H or 0) >= 18 and { 5.5, 15.5 } or { 5.5 } do
		window(back, -w / 4, y, w * 0.24, 3.4, 2, 2)
		window(back, w / 4, y, w * 0.24, 3.4, 2, 2)
	end
end

-- front: point on the ground at the middle of the facade; faceToward: a point the facade looks at.
local function buildHouse(parent, design, front, faceToward, width, depth, wall)
	local m = folder(parent, design .. "House")
	local house = { cf = CFrame.lookAt(front, faceToward), model = m, width = width, depth = depth, wall = wall }
	Designs[design](house)
	backWindows(house)
	return m
end

-- Street houses: side -1 west / 1 east of the main street.
local function placeHouse(parent, design, side, z, width, depth, setback, wall)
	local front = Vector3.new(CENTER_X + side * (STREET_HALF + 1.4 + setback), 0, z)
	return buildHouse(parent, design, front, Vector3.new(CENTER_X, 0, z), width, depth, wall)
end

--------------------------------------------------------------------------------------------------
-- Shrine, moon, mist
--------------------------------------------------------------------------------------------------
local function buildShrineAndMoon(parent)
	local m = folder(parent, "ShrineAndMoon")
	local z = -132
	-- low railing across the far side, like the reference
	for i = -9, 9 do
		deco(part(m, "RailPost", Vector3.new(0.3, 2.4, 0.3), CFrame.new(CENTER_X + i * 2.2, 1.8, z - 18), C.rail))
	end
	part(m, "RailTop", Vector3.new(42, 0.35, 0.35), CFrame.new(CENTER_X, 3, z - 18), C.rail)
	-- shrine: stone base, posts, small hall, sweeping roof
	part(m, "ShrineBase", Vector3.new(14, 1.6, 10), CFrame.new(CENTER_X, 1.4, z - 10), C.stoneDark, Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "ShrinePost", Vector3.new(0.9, 7, 0.9), CFrame.new(CENTER_X + sx * 5.5, 5.7, z - 10 + sz * 3.5), rgb(150, 44, 38))
		end
	end
	part(m, "ShrineHall", Vector3.new(9, 5.5, 5), CFrame.new(CENTER_X, 5, z - 11), C.plaster)
	deco(part(m, "ShrineGlow", Vector3.new(3, 3.5, 0.2), CFrame.new(CENTER_X, 4.5, z - 8.4), C.window, Enum.Material.Neon))
	local roofCf = CFrame.new(CENTER_X, 10.2, z - 10)
	part(m, "ShrineRoof", Vector3.new(17, 0.8, 13), roofCf, C.tile, Enum.Material.Slate)
	part(m, "ShrineRoofTop", Vector3.new(11, 1.4, 7), roofCf * CFrame.new(0, 1, 0), C.tile2, Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			deco(part(m, "ShrineUpturn", Vector3.new(2.4, 0.5, 0.9), roofCf * CFrame.new(sx * 8.4, 0.5, sz * 6.2) * CFrame.Angles(0, 0, sx * math.rad(-30)), C.tileEdge))
		end
	end
	-- torii gate in front of the shrine
	for _, sx in { -1, 1 } do
		part(m, "ToriiPillar", Vector3.new(1.1, 11, 1.1), CFrame.new(CENTER_X + sx * 6, 6, z + 4), rgb(170, 44, 36))
	end
	part(m, "ToriiTop", Vector3.new(17, 1.1, 1.6), CFrame.new(CENTER_X, 11.8, z + 4), rgb(170, 44, 36))
	part(m, "ToriiTopCap", Vector3.new(18.5, 0.6, 1.9), CFrame.new(CENTER_X, 12.6, z + 4), C.timber)
	part(m, "ToriiBeam", Vector3.new(14, 0.7, 0.9), CFrame.new(CENTER_X, 9.6, z + 4), rgb(170, 44, 36))
	-- stone lanterns
	for _, sx in { -1, 1 } do
		part(m, "StoneLanternBase", Vector3.new(1.6, 3, 1.6), CFrame.new(CENTER_X + sx * 9, 2.1, z + 1), C.stone, Enum.Material.Slate)
		local glow = deco(part(m, "StoneLanternLight", Vector3.new(1.4, 1.2, 1.4), CFrame.new(CENTER_X + sx * 9, 4.2, z + 1), C.lantern, Enum.Material.Neon))
		part(m, "StoneLanternCap", Vector3.new(2.4, 0.6, 2.4), CFrame.new(CENTER_X + sx * 9, 5.1, z + 1), C.stoneDark, Enum.Material.Slate)
		local l = Instance.new("PointLight")
		l.Color = C.lantern
		l.Range = 14
		l.Brightness = 1.4
		l.Parent = glow
	end

	-- Huge distant moon: a big disc with a moon texture and a cool light.
	local moonCenter = Vector3.new(CENTER_X, 104, -205)
	local moon = deco(part(m, "Moon", Vector3.new(1, 230, 230), CFrame.new(moonCenter) * CFrame.Angles(0, math.rad(90), 0), C.moon, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	moon.Material = Enum.Material.Neon
	moon.Color = rgb(148, 158, 176)
	-- Chunky crater "texture": darker discs just in front of the face (offset along the disc axis, -X local).
	local craters = {
		{ -30, 40, 34 }, { 28, 52, 22 }, { 46, 8, 30 }, { -48, -14, 26 }, { -8, -46, 38 },
		{ 34, -50, 18 }, { 8, 18, 16 }, { -24, 4, 12 }, { 62, -22, 14 }, { -62, 30, 12 }, { 14, 78, 14 },
	}
	for i, c in craters do
		local shade = (i % 3 == 0) and rgb(120, 130, 150) or rgb(108, 118, 140)
		deco(part(m, "MoonCrater", Vector3.new(0.4, c[3], c[3]), moon.CFrame * CFrame.new(-0.6, c[2], c[1]), shade, Enum.Material.Neon, Enum.PartType.Cylinder))
	end
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Left
	glow.Color = rgb(170, 190, 225)
	glow.Brightness = 1.2
	glow.Range = 60
	glow.Angle = 120
	glow.Parent = moon

	-- A little mist behind the shrine.
	local mist = deco(part(m, "MistSource", Vector3.new(44, 1, 20), CFrame.new(CENTER_X, 3, z - 22), C.moon))
	mist.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(rgb(150, 168, 198))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 24) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(9, 13)
	emitter.Rate = 2.5
	emitter.Speed = NumberRange.new(0.4, 1)
	emitter.SpreadAngle = Vector2.new(60, 10)
	emitter.LightInfluence = 0.6
	emitter.Parent = mist
end

--------------------------------------------------------------------------------------------------
-- Layout (studs). Main street x 2489..2511; courtyard in the middle; side alleys behind the street
-- houses loop from the entrance strip (south) past the courtyard to the shrine plaza (north).
--------------------------------------------------------------------------------------------------
local COURT = { x0 = 2457, x1 = 2543, z0 = -50, z1 = 54 }
local ALLEY_X = { 2449, 2551 } -- alley centres (12 wide)
local ALLEY_HALF = 6
local ALLEY_Z = { 188, -112 }
local BOUND = { x0 = 2414, x1 = 2586, z0 = -153, z1 = 191 } -- playable area (walls)
local GROUND_Y = 0.725 -- top of the planks

local function slab(parent, name, x0, x1, z0, z1, top, color, material)
	return part(parent, name, Vector3.new(x1 - x0, 0.6, z1 - z0), CFrame.new((x0 + x1) / 2, top - 0.3, (z0 + z1) / 2), color, material)
end

local function buildWalkways(parent)
	local m = folder(parent, "Walkways")
	-- main street in two runs, broken by the courtyard
	plankRun(m, CENTER_X, STREET_HALF, STREET_Z_START, COURT.z1, C.plank, 31, true)
	plankRun(m, CENTER_X, STREET_HALF, COURT.z0, -120, C.plank, 32, true)
	-- side alleys: lighter planks so the loop routes read clearly
	for i, x in ALLEY_X do
		plankRun(m, x, ALLEY_HALF, ALLEY_Z[1], ALLEY_Z[2], C.plankLight, 40 + i, false)
	end
	-- entrance strip and shrine plaza (stone under the plank ends)
	slab(m, "EntranceStrip", BOUND.x0, BOUND.x1, 173, BOUND.z1, 0.6, C.stone, Enum.Material.Cobblestone)
	slab(m, "ShrinePlaza", BOUND.x0, BOUND.x1, BOUND.z0, -100, 0.6, C.stone, Enum.Material.Cobblestone)
end

local function buildCourtyard(parent)
	local m = folder(parent, "Courtyard")
	slab(m, "CourtBase", COURT.x0, COURT.x1, COURT.z0, COURT.z1, 0.6, C.plankGap, Enum.Material.Slate)
	local rng = Random.new(7)
	local cols, rows = 9, 11
	local sx, sz = (COURT.x1 - COURT.x0) / cols, (COURT.z1 - COURT.z0) / rows
	local shades = { rgb(150, 144, 134), rgb(140, 134, 126), rgb(158, 152, 142), rgb(132, 128, 122) }
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			local x = COURT.x0 + sx * (c + 0.5)
			local z = COURT.z0 + sz * (r + 0.5)
			part(m, "Flagstone", Vector3.new(sx - 0.45, 0.3, sz - 0.45), CFrame.new(x, 0.7, z), shades[rng:NextInteger(1, #shades)], Enum.Material.Slate)
		end
	end
	-- round stone emblem in the middle (flush, nothing to trip on)
	local mid = CFrame.new((COURT.x0 + COURT.x1) / 2, 0.86, (COURT.z0 + COURT.z1) / 2) * CFrame.Angles(0, 0, math.pi / 2)
	deco(part(m, "Emblem", Vector3.new(0.05, 22, 22), mid, rgb(150, 146, 136), Enum.Material.Slate, Enum.PartType.Cylinder))
	deco(part(m, "EmblemInner", Vector3.new(0.07, 14, 14), mid, rgb(104, 100, 96), Enum.Material.Slate, Enum.PartType.Cylinder))
end

--------------------------------------------------------------------------------------------------
-- Walls and entrance gate
--------------------------------------------------------------------------------------------------
local function wall(parent, a, b, height, visible)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(mid, b)
	-- invisible barrier so nobody leaves the arena
	local barrier = part(parent, "Barrier", Vector3.new(1, 60, len), cf * CFrame.new(0, 30, 0), C.stone)
	barrier.Transparency = 1
	barrier.CanQuery = false
	barrier.CastShadow = false
	if visible then
		part(parent, "WallBase", Vector3.new(2.4, 1.6, len), cf * CFrame.new(0, 0.8, 0), C.stoneDark, Enum.Material.Slate)
		part(parent, "Wall", Vector3.new(1.8, height, len), cf * CFrame.new(0, height / 2, 0), C.plaster)
		part(parent, "WallBeam", Vector3.new(2, 0.6, len), cf * CFrame.new(0, height * 0.55, 0), C.timber)
		deco(part(parent, "WallCap", Vector3.new(3.4, 0.7, len + 1), cf * CFrame.new(0, height + 0.35, 0), C.tile, Enum.Material.Slate))
		deco(part(parent, "WallCapEdge", Vector3.new(3.6, 0.3, len + 1.2), cf * CFrame.new(0, height + 0.85, 0), C.tileEdge))
		-- posts every ~14 studs
		local n = math.max(1, math.floor(len / 14))
		for i = 0, n do
			part(parent, "WallPost", Vector3.new(2.2, height + 0.2, 1), cf * CFrame.new(0, height / 2, -len / 2 + len * i / n), C.timber)
		end
	end
end

local function buildWalls(parent)
	local m = folder(parent, "Walls")
	local x0, x1, z0, z1 = BOUND.x0, BOUND.x1, BOUND.z0, BOUND.z1
	wall(m, Vector3.new(x0, 0, z0), Vector3.new(x0, 0, z1), 9, true)
	wall(m, Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1), 9, true)
	wall(m, Vector3.new(x0, 0, z1), Vector3.new(x1, 0, z1), 9, true)
	-- the north side stays open to the moon: a low stone wall and the white railing are all you see
	wall(m, Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0), 0, false)
	part(m, "NorthLowWall", Vector3.new(x1 - x0, 1.4, 1.6), CFrame.new(CENTER_X, 0.7, z0 + 0.6), C.stoneDark, Enum.Material.Slate)

	-- entrance gate over the south end of the main street
	local gz = z1 - 1.2 -- Claude: close to the wall so Lirili fits along the entrance strip
	for _, sx in { -1, 1 } do
		part(m, "GatePost", Vector3.new(1.6, 17, 1.6), CFrame.new(CENTER_X + sx * 14, 8.5, gz), C.timber)
		part(m, "GatePostBase", Vector3.new(2.6, 1.4, 2.6), CFrame.new(CENTER_X + sx * 14, 0.7, gz), C.stoneDark, Enum.Material.Slate)
	end
	part(m, "GateBeam", Vector3.new(32, 1.2, 1.4), CFrame.new(CENTER_X, 14, gz), C.timber)
	part(m, "GateBeamTop", Vector3.new(34, 1, 1.8), CFrame.new(CENTER_X, 17.4, gz), C.timber)
	deco(part(m, "GateRoof", Vector3.new(38, 0.8, 6), CFrame.new(CENTER_X, 18.4, gz), C.tile, Enum.Material.Slate))
	deco(part(m, "GateRoofTop", Vector3.new(34, 1, 3.4), CFrame.new(CENTER_X, 19.2, gz), C.tile2, Enum.Material.Slate))
	for _, sx in { -1, 1 } do
		deco(part(m, "GateUpturn", Vector3.new(3, 0.6, 6.2), CFrame.new(CENTER_X + sx * 19.5, 19.1, gz) * CFrame.Angles(0, 0, sx * math.rad(-28)), C.tileEdge))
	end
	part(m, "GateSign", Vector3.new(10, 2.6, 0.5), CFrame.new(CENTER_X, 15.9, gz - 0.9), C.timberLight)
	deco(part(m, "GateSignGlow", Vector3.new(8.6, 1.2, 0.1), CFrame.new(CENTER_X, 15.9, gz - 1.2), C.lantern, Enum.Material.Neon))
end

--------------------------------------------------------------------------------------------------
-- Trees
--------------------------------------------------------------------------------------------------
local function limb(parent, a, b, thick, color)
	local len = (b - a).Magnitude
	return part(parent, "Branch", Vector3.new(thick, thick, len + thick * 0.5), CFrame.lookAt((a + b) / 2, b), color or C.bark, Enum.Material.Wood)
end

-- Cherry tree: dark branching trunk, uneven pale/deep pink clusters, drifting petals.
-- lean: horizontal direction the canopy reaches toward (e.g. over a walkway), or nil.
local function sakura(parent, base, s, rng, lean, petals)
	local m = folder(parent, "SakuraTree")
	lean = lean or Vector3.zero
	-- trees that lean over a walkway get a taller trunk so the blossoms stay well above heads
	local trunk = lean.Magnitude > 0 and 11 or 8
	local top = base + Vector3.new(0, trunk * s, 0) + lean * 2.5 * s
	limb(m, base - Vector3.new(0, 0.5, 0), top, 1.5 * s)
	local tips = { top + Vector3.new(0, 3.5 * s, 0) }
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local dir = (Vector3.new(math.cos(a), 0, math.sin(a)) + lean * 0.9).Unit
		local tip = top + dir * rng:NextNumber(4, 6.5) * s + Vector3.new(0, rng:NextNumber(2, 4.5) * s, 0)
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

-- Dark layered pine for the hills beyond the walls (decoration only).
local function pine(parent, base, s)
	local m = folder(parent, "Pine")
	deco(part(m, "Trunk", Vector3.new(1.2 * s, 4 * s, 1.2 * s), CFrame.new(base + Vector3.new(0, 2 * s, 0)), C.bark, Enum.Material.Wood))
	local y = 3.4 * s
	for i, w in { 9, 6.8, 4.4 } do
		local h = 3.4 * s
		deco(part(m, "Needles", Vector3.new(w * s, h, w * s), CFrame.new(base + Vector3.new(0, y + h / 2, 0)) * CFrame.Angles(0, math.rad(45 * i), 0), i % 2 == 0 and C.pine2 or C.pine, Enum.Material.SmoothPlastic))
		y += h * 0.82
	end
	return m
end

local function groundAt(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), params)
	return math.max(hit and hit.Position.Y or 0, 0)
end

local function buildTrees(parent)
	local m = folder(parent, "Trees")
	local rng = Random.new(77)
	local function v(x, z)
		return Vector3.new(x, GROUND_Y, z)
	end
	-- courtyard corners, canopies reaching in over the edge but never down into the routes
	sakura(m, v(COURT.x0 + 3, COURT.z0 + 3), 1.25, rng, Vector3.new(0.6, 0, 0.6).Unit, true)
	sakura(m, v(COURT.x1 - 3, COURT.z0 + 3), 1.25, rng, Vector3.new(-0.6, 0, 0.6).Unit, true)
	sakura(m, v(COURT.x0 + 3, COURT.z1 - 3), 1.25, rng, Vector3.new(0.6, 0, -0.6).Unit, true)
	sakura(m, v(COURT.x1 - 3, COURT.z1 - 3), 1.25, rng, Vector3.new(-0.6, 0, -0.6).Unit, true)
	-- gaps between the street houses (canopy leans over the main street)
	for _, g in { { 2474, 122.5, 1 }, { 2474, 99.5, 1 }, { 2526, 150.5, -1 }, { 2526, 127.5, -1 }, { 2474, -74.5, 1 }, { 2526, -77.5, -1 } } do
		sakura(m, v(g[1], g[2]), 1, rng, Vector3.new(g[3], 0, 0), g[2] > 100)
	end
	-- strips behind the street houses: canopies arch over the side alleys
	for _, g in { { 2460, 160, -1 }, { 2460, 84, -1 }, { 2461, -86, -1 }, { 2540, 104, 1 }, { 2540, 64, 1 }, { 2539, -64, 1 } } do
		sakura(m, v(g[1], g[2]), 1.1, rng, Vector3.new(g[3], 0, 0), true)
	end
	-- gaps between the outer houses
	for _, g in { { 2433, 150 }, { 2433, 101 }, { 2433, 44.5 }, { 2433, -38.5 }, { 2567, 125 }, { 2567, 49.5 }, { 2567, -2.5 }, { 2567, -55.5 } } do
		sakura(m, v(g[1], g[2]), 0.9, rng, Vector3.new(g[1] < CENTER_X and 1 or -1, 0, 0), false)
	end
	-- shrine plaza corners
	sakura(m, v(2432, -140), 1.3, rng, Vector3.new(1, 0, 0), true)
	sakura(m, v(2568, -140), 1.3, rng, Vector3.new(-1, 0, 0), true)
	task.wait()

	-- outskirts: a row of cherry trees just outside the walls, then layered pines up the hills
	local back = folder(m, "Backdrop")
	for z = -170, 205, 19 do
		for _, side in { -1, 1 } do
			local x = CENTER_X + side * 98 + rng:NextNumber(-2, 2)
			sakura(back, Vector3.new(x, groundAt(x, z), z + rng:NextNumber(-4, 4)), rng:NextNumber(1, 1.3), rng, nil, false)
			for row, dist in { 118, 138, 160 } do
				local px = CENTER_X + side * (dist + rng:NextNumber(-4, 4))
				local pz = z + rng:NextNumber(-7, 7) + row * 5
				pine(back, Vector3.new(px, groundAt(px, pz) - 0.5, pz), rng:NextNumber(1.1, 1.7) + row * 0.15)
			end
		end
		task.wait()
	end
	for x = BOUND.x0 + 6, BOUND.x1 - 6, 16 do
		for row, dz in { -168, -186 } do
			local pz = dz + rng:NextNumber(-4, 4)
			local px = x + rng:NextNumber(-5, 5) + row * 7
			if row == 1 and (px < 2445 or px > 2555) then
				sakura(back, Vector3.new(px, groundAt(px, pz), pz), 1.2, rng, nil, false)
			else
				pine(back, Vector3.new(px, groundAt(px, pz) - 0.5, pz), rng:NextNumber(1.2, 1.6))
			end
		end
		local sz = 200 + rng:NextNumber(-3, 3)
		pine(back, Vector3.new(x, groundAt(x, sz) - 0.5, sz), rng:NextNumber(1.2, 1.6))
	end
end

--------------------------------------------------------------------------------------------------
-- Props
--------------------------------------------------------------------------------------------------
local function crate(parent, pos, size, yaw)
	local cf = CFrame.new(pos + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	part(parent, "Crate", Vector3.new(size, size, size), cf, C.crate, Enum.Material.Wood)
	for _, y in { -size / 2 + 0.25, size / 2 - 0.25 } do
		deco(part(parent, "CrateBand", Vector3.new(size + 0.1, 0.4, size + 0.1), cf * CFrame.new(0, y, 0), C.timber, Enum.Material.Wood))
	end
	deco(part(parent, "CrateCross", Vector3.new(size + 0.12, 0.35, size * 1.3), cf * CFrame.Angles(math.rad(45), 0, 0), C.timber, Enum.Material.Wood))
end

local function crateStack(parent, pos, rng)
	local m = folder(parent, "Crates")
	crate(m, pos, 3, rng:NextNumber(-10, 10))
	crate(m, pos + Vector3.new(3.2, 0, 0.4), 2.6, rng:NextNumber(-15, 15))
	crate(m, pos + Vector3.new(0.6, 3, 0.2), 2.4, rng:NextNumber(-20, 20))
end

local function bench(parent, pos, yaw)
	local m = folder(parent, "Bench")
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw), 0)
	part(m, "Seat", Vector3.new(7, 0.5, 2), cf * CFrame.new(0, 1.9, 0), C.timberLight, Enum.Material.Wood)
	part(m, "Back", Vector3.new(7, 1.6, 0.4), cf * CFrame.new(0, 3.2, 0.9), C.timberLight, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		part(m, "Leg", Vector3.new(0.5, 1.7, 1.8), cf * CFrame.new(sx * 2.8, 0.85, 0), C.timber, Enum.Material.Wood)
	end
end

local function planter(parent, pos, w, d, rng)
	local m = folder(parent, "Planter")
	part(m, "PlanterStone", Vector3.new(w, 1.6, d), CFrame.new(pos + Vector3.new(0, 0.8, 0)), C.stone, Enum.Material.Slate)
	deco(part(m, "PlanterRim", Vector3.new(w + 0.4, 0.3, d + 0.4), CFrame.new(pos + Vector3.new(0, 1.65, 0)), C.stoneDark, Enum.Material.Slate))
	deco(part(m, "Soil", Vector3.new(w - 0.6, 0.2, d - 0.6), CFrame.new(pos + Vector3.new(0, 1.75, 0)), rgb(52, 38, 30), Enum.Material.Ground))
	local n = math.max(2, math.floor(math.max(w, d) / 2.4))
	for i = 1, n do
		local t = (i - 0.5) / n - 0.5
		local off = w > d and Vector3.new(t * (w - 1.4), 0, 0) or Vector3.new(0, 0, t * (d - 1.4))
		local size = rng:NextNumber(1.6, 2.3)
		local pink = rng:NextNumber() < 0.35
		deco(part(m, pink and "Flowers" or "Shrub", Vector3.new(size, size, size), CFrame.new(pos + off + Vector3.new(0, 1.8 + size * 0.3, 0)), pink and C.sakura[rng:NextInteger(2, 3)] or C.shrub, Enum.Material.SmoothPlastic, Enum.PartType.Ball))
	end
end

local function lanternPost(parent, pos)
	local m = folder(parent, "LanternPost")
	part(m, "Post", Vector3.new(0.8, 9, 0.8), CFrame.new(pos + Vector3.new(0, 4.5, 0)), C.timber)
	part(m, "PostBase", Vector3.new(1.6, 0.8, 1.6), CFrame.new(pos + Vector3.new(0, 0.4, 0)), C.stoneDark, Enum.Material.Slate)
	deco(part(m, "Arm", Vector3.new(0.4, 0.4, 2.4), CFrame.new(pos + Vector3.new(0, 8.6, 0)), C.timber))
	for _, dz in { -1, 1 } do
		local body = deco(part(m, "Lantern", Vector3.new(1.2, 1.6, 1.2), CFrame.new(pos + Vector3.new(0, 7.4, dz * 1.1)), C.lantern, Enum.Material.Neon))
		if dz == 1 then
			local light = Instance.new("PointLight")
			light.Color = C.lantern
			light.Range = 18
			light.Brightness = 1.4
			light.Parent = body
		end
	end
end

-- Rope of paper lanterns strung across the main street.
local function lanternString(parent, z, y)
	local m = folder(parent, "LanternString")
	local a, b = Vector3.new(CENTER_X - 13, y, z), Vector3.new(CENTER_X + 13, y, z)
	local n = 6
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * 1.8, 0)
		deco(limb(m, prev, p, 0.15, C.timber))
		if i < n then
			local body = deco(part(m, "Lantern", Vector3.new(1.1, 1.4, 1.1), CFrame.new(p - Vector3.new(0, 1, 0)), i % 2 == 0 and C.lantern or rgb(214, 70, 52), Enum.Material.Neon))
			if i == 3 then
				local light = Instance.new("PointLight")
				light.Color = C.lantern
				light.Range = 20
				light.Brightness = 1.2
				light.Parent = body
			end
		end
		prev = p
	end
end

local function buildProps(parent)
	local m = folder(parent, "Props")
	local rng = Random.new(5)
	local function v(x, z)
		return Vector3.new(x, GROUND_Y, z)
	end
	-- courtyard: cover along the edges, centre and street openings stay clear
	crateStack(m, v(2461, 28), rng)
	crateStack(m, v(2534.5, -39), rng) -- Claude: moved off the east exit (Lirili got caught on it)
	crateStack(m, v(2461.5, -39.1), rng) -- Claude: moved off the west exit (Lirili got caught on it)
	crateStack(m, v(2532, 16), rng)
	for _, sx in { -1, 1 } do
		bench(m, v(CENTER_X + sx * 17, COURT.z1 - 2.5), 0)
		bench(m, v(CENTER_X + sx * 17, COURT.z0 + 2.5), 180)
		planter(m, v(CENTER_X + sx * 31, COURT.z1 - 2.5), 9, 2.6, rng)
		planter(m, v(CENTER_X + sx * 31, COURT.z0 + 2.5), 9, 2.6, rng)
	end
	-- entrance strip
	for _, sx in { -1, 1 } do
		planter(m, v(CENTER_X + sx * 19, 186), 6, 2.6, rng)
		bench(m, v(CENTER_X + sx * 36, 187), 180)
		crateStack(m, v(CENTER_X + sx * 58, 185), rng)
	end
	-- strips between the street houses and the side alleys
	for _, p in { { 2462, 132 }, { 2461, 108 }, { 2462, -70 } } do
		planter(m, v(p[1], p[2]), 2.6, 7, rng)
	end
	for _, p in { { 2538, 150 }, { 2538, 84 }, { 2538, -90 } } do
		planter(m, v(p[1], p[2]), 2.6, 7, rng)
	end
	crateStack(m, v(2458.5, 146), rng)
	crateStack(m, v(2538, 120), rng)
	crateStack(m, v(2538, -82), rng)
	-- lantern posts lighting the side alleys
	for _, z in { 168, 118, 72, -60, -95 } do
		lanternPost(m, v(2458.5, z))
	end
	for _, z in { 180, 130, 84, -58, -100 } do
		lanternPost(m, v(2541.5, z))
	end
	-- Claude: no posts at the courtyard/alley openings; they blocked Lirili Larila (about 11.5 studs wide)
	-- lantern strings across the main street
	for _, z in { 152, 124, 100, 76, -58, -84 } do
		lanternString(m, z, 17)
	end
	-- shrine plaza benches
	bench(m, v(2468, -112), 0)
	bench(m, v(2532, -112), 0)
end

--------------------------------------------------------------------------------------------------
-- Spawns (same format as Maps.TungSahurVillage: invisible 1-stud markers, sorted by name)
--------------------------------------------------------------------------------------------------
local PLAYER_SPAWNS = {}
for r = 0, 2 do
	for c = -1, 1 do
		table.insert(PLAYER_SPAWNS, Vector3.new(CENTER_X + c * 7, GROUND_Y + 5.5, 178 - r * 7))
	end
end
local ENEMY_SPAWNS = {
	-- courtyard
	{ 2475, -30 }, { 2525, -30 }, { 2475, 35 }, { 2525, 35 }, { 2500, -38 }, { 2500, 42 }, { 2468, 2 }, { 2532, 2 },
	-- side alleys
	{ 2449, 140 }, { 2449, 90 }, { 2449, -30 }, { 2449, -80 }, { 2551, 130 }, { 2551, 70 }, { 2551, -10 }, { 2551, -90 },
	-- shrine plaza and the street before it
	{ 2465, -118 }, { 2535, -118 }, { 2500, -112 }, { 2500, -75 },
}

local function buildSpawns(town)
	for _, name in { "PlayerSpawns", "EnemySpawns" } do
		local old = town:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local function marker(folderInst, name, pos, size)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(size, size, size)
		p.CFrame = CFrame.new(pos) -- faces north, toward the moon
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p:SetAttribute("MapId", "CappuccinoMoonlitTown")
		p.Parent = folderInst
	end
	local players = Instance.new("Folder")
	players.Name = "PlayerSpawns"
	players:SetAttribute("ClaudeAdded", "Player start points at the entrance (Claude, Nov 2026)")
	for i, pos in PLAYER_SPAWNS do
		marker(players, string.format("%02d", i), pos, 0.5)
	end
	local enemies = Instance.new("Folder")
	enemies.Name = "EnemySpawns"
	enemies:SetAttribute("ClaudeAdded", "Enemy spawn points in the courtyard, alleys and shrine plaza (Claude, Nov 2026)")
	for i, p in ENEMY_SPAWNS do
		marker(enemies, string.format("%02d", i), Vector3.new(p[1], GROUND_Y + 4, p[2]), 1)
	end
	players.Parent = town
	enemies.Parent = town
end

--------------------------------------------------------------------------------------------------
-- Build stages
--------------------------------------------------------------------------------------------------
-- Houses lining the main street: { design, side (-1 west / 1 east), z centre, width, depth, setback, wall }
local STREET_HOUSES = {
	-- entrance stretch (south)
	{ "Shop", -1, 160, 24, 22, 0.5, C.plaster },
	{ "Balcony", -1, 135, 18, 22, 0, C.plasterGrey },
	{ "Stair", -1, 111, 16, 20, 1.5, C.plaster },
	{ "Porch", -1, 89, 14, 20, 0.5, C.plasterWarm },
	{ "Balcony", -1, 66, 20, 22, 0, C.plaster },
	{ "Porch", 1, 162, 16, 20, 0.5, C.plasterWarm },
	{ "Stair", 1, 139, 16, 20, 0, C.plaster },
	{ "Balcony", 1, 115, 18, 22, 1, C.plasterGrey },
	{ "Shop", 1, 90, 22, 22, 0.5, C.plaster },
	{ "Stair", 1, 66, 16, 20, 0, C.plasterWarm },
	-- shrine stretch (north)
	{ "Balcony", -1, -62, 18, 22, 0.5, C.plasterWarm },
	{ "Porch", -1, -86, 16, 20, 0, C.plaster },
	{ "Shop", 1, -64, 22, 22, 0, C.plasterGrey },
	{ "Stair", 1, -88, 16, 20, 1, C.plaster },
}

-- Houses facing the side alleys from the outside: { design, z centre, width, wall }
local OUTER_WEST = {
	{ "Stair", 162, 16, C.plasterWarm }, { "Balcony", 138, 18, C.plaster }, { "Porch", 113, 14, C.plasterGrey },
	{ "Shop", 86, 22, C.plaster }, { "Stair", 58, 16, C.plasterGrey }, { "Balcony", 30, 20, C.plasterWarm },
	{ "Porch", 4, 16, C.plaster }, { "Shop", -24, 22, C.plasterWarm }, { "Balcony", -52, 18, C.plaster },
	{ "Stair", -77, 16, C.plasterGrey },
}
local OUTER_EAST = {
	{ "Porch", 164, 14, C.plaster }, { "Shop", 140, 22, C.plasterWarm }, { "Balcony", 112, 18, C.plaster },
	{ "Stair", 87, 16, C.plasterGrey }, { "Porch", 63, 16, C.plasterWarm }, { "Balcony", 36, 18, C.plasterGrey },
	{ "Stair", 10, 16, C.plaster }, { "Porch", -14, 14, C.plasterGrey }, { "Shop", -40, 22, C.plaster },
	{ "Balcony", -70, 20, C.plasterWarm },
}

-- Claude: terrain from the old map poked through the shrine square floor as a dirt mound (enemies
-- spawned into it and Lirili got stuck on it). Clear terrain inside the walls; the hills outside stay.
local function clearTerrainInside()
	local terrain = workspace.Terrain
	-- Claude: from y -4, so the terrain surface sits hidden under TownGround instead of at exactly
	-- its height (two surfaces at the same height flicker while the camera moves).
	terrain:FillRegion(Region3.new(Vector3.new(2412, -4, -152), Vector3.new(2588, 64, 192)):ExpandToGrid(4), 4, Enum.Material.Air)
end

function Builder.Build()
	clearTerrainInside()
	local town = workspace:FindFirstChild("CappuccinoMoonlitTown")
	assert(town, "Workspace.CappuccinoMoonlitTown not found")
	local old = town:FindFirstChild("ClaudeTown")
	if old then
		old:Destroy()
	end
	partCount = 0
	model = Instance.new("Model")
	model.Name = "ClaudeTown"
	model:SetAttribute("ClaudeAdded", "Cappuccino Assassino's Moonlit Town (Nov 2026), built by ServerStorage.CappuccinoTownBuilder")
	model.Parent = town
	-- Each section is built off-world and parented in one go, with a yield between sections.
	local function section(name, build)
		local f = Instance.new("Model")
		f.Name = name
		build(f)
		f.Parent = model
		task.wait()
	end
	section("Ground", function(f)
		-- ground for the whole town (the terrain hills outside stay as backdrop)
		part(f, "TownGround", Vector3.new(380, 2, 440), CFrame.new(CENTER_X, -1, 10), rgb(58, 50, 44), Enum.Material.Ground)
		buildWalkways(f)
		buildCourtyard(f)
		-- Claude: level with the flagstone tops; 2 studs wider each side so it also bridges the
		-- dip between the courtyard and the side plank runs.
		smoothFloor(f, "CourtSmoothFloor", COURT.x0 - 2, COURT.x1 + 2, COURT.z0, COURT.z1, 0.85)
	end)
	section("Walls", buildWalls)
	section("ShrineAndMoon", buildShrineAndMoon)
	local houses = folder(model, "Houses")
	for i, h in STREET_HOUSES do
		placeHouse(houses, h[1], h[2], h[3], h[4], h[5], h[6], h[7])
		if i % 2 == 0 then
			task.wait()
		end
	end
	local rng = Random.new(11)
	for i, h in OUTER_WEST do
		local x = ALLEY_X[1] - ALLEY_HALF - 2 - rng:NextNumber(0, 1.5)
		buildHouse(houses, h[1], Vector3.new(x, 0, h[2]), Vector3.new(x + 10, 0, h[2]), h[3], 18, h[4])
		if i % 2 == 0 then
			task.wait()
		end
	end
	for i, h in OUTER_EAST do
		local x = ALLEY_X[2] + ALLEY_HALF + 2 + rng:NextNumber(0, 1.5)
		buildHouse(houses, h[1], Vector3.new(x, 0, h[2]), Vector3.new(x - 10, 0, h[2]), h[3], 18, h[4])
		if i % 2 == 0 then
			task.wait()
		end
	end
	section("Props", buildProps)
	buildTrees(model)
	buildSpawns(town)
	return partCount
end

return Builder
