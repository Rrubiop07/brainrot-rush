-- Cappuccino Assassino's Moonlit Town builder, added by Claude (Nov 2026).
-- Rebuilds the arena at Workspace.CappuccinoMoonlitTown as plain parts (the old procedural version is kept in
-- ServerStorage.CappuccinoMoonlitTown_ClaudeBackup). Chunky Roblox style: wide plank street toward a huge moon,
-- timber/plaster houses with upturned eaves, balconies, stairs and lanterns.
-- Usage (command bar): require(game.ServerStorage.CappuccinoTownBuilder).Build()
-- Layout: entrance (south, z~180) -> main plank street -> courtyard -> street -> shrine plaza and moon (north),
-- with a side alley on each side looping from the entrance strip back to the shrine plaza.
-- Claude (Nov 17 2026, user request): "remove the big moon, make the streets between the homes wider and the
-- whole map bigger, surround it with mountains with abandoned homes on them and a mine shaft". The moon is gone;
-- the layout below is stretched by X()/Z() (wider street and alleys, ~35% longer town); buildMountains() adds the
-- mountain ring (terrain), abandoned hillside homes and a mine shaft, all outside the walls (scenery only).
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
-- Claude: layout warp. The original numbers below are kept and passed through X()/Z(), which spread them out:
-- the main street goes 22 -> 34 wide, the side alleys 12 -> 20 wide, and the town gets 35% longer.
local SZ = 1.35
local function Z(z)
	return z * SZ
end
local WARP = { { 0, 0 }, { 11, 17 }, { 45, 55 }, { 57, 75 }, { 86, 100 } } -- old / new distance from the centre line
local function X(x)
	local d = math.abs(x - CENTER_X)
	local side = if x < CENTER_X then -1 else 1
	local nd = d + 14
	for i = 1, #WARP - 1 do
		local a, b = WARP[i], WARP[i + 1]
		if d <= b[1] then
			nd = a[2] + (d - a[1]) / (b[1] - a[1]) * (b[2] - a[2])
			break
		end
	end
	return CENTER_X + side * nd
end
local function XD(d) -- a distance from the centre line
	return X(CENTER_X + d) - CENTER_X
end
local STREET_HALF = 17 -- street is 34 studs wide (was 22)
local STREET_Z_START = Z(182) -- entrance end
local FLOOR = 10 -- storey height

local model -- the town model being built
-- Claude: spots outside the walls that trees must leave clear (mine, hillside homes, roads): { position, radius }
local CLEAR_ZONES = {}
local function clearOf(pos)
	for _, zone in CLEAR_ZONES do
		if ((pos - zone[1]) * Vector3.new(1, 0, 1)).Magnitude < zone[2] then
			return false
		end
	end
	return true
end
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
	local z = Z(-132)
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

	-- Claude (user request): the huge distant moon and its craters are gone; mountains fill that skyline now.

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
local COURT = { x0 = X(2457), x1 = X(2543), z0 = Z(-50), z1 = Z(54) }
local ALLEY_X = { X(2449), X(2551) } -- alley centres (20 wide, was 12)
local ALLEY_HALF = 10
local ALLEY_Z = { Z(188), Z(-112) }
local BOUND = { x0 = X(2414), x1 = X(2586), z0 = Z(-153), z1 = Z(191) } -- playable area (walls)
local GROUND_Y = 0.725 -- top of the planks

local function slab(parent, name, x0, x1, z0, z1, top, color, material)
	return part(parent, name, Vector3.new(x1 - x0, 0.6, z1 - z0), CFrame.new((x0 + x1) / 2, top - 0.3, (z0 + z1) / 2), color, material)
end

local function buildWalkways(parent)
	local m = folder(parent, "Walkways")
	-- main street in two runs, broken by the courtyard
	plankRun(m, CENTER_X, STREET_HALF, STREET_Z_START, COURT.z1, C.plank, 31, true)
	plankRun(m, CENTER_X, STREET_HALF, COURT.z0, Z(-120), C.plank, 32, true)
	-- side alleys: lighter planks so the loop routes read clearly
	for i, x in ALLEY_X do
		plankRun(m, x, ALLEY_HALF, ALLEY_Z[1], ALLEY_Z[2], C.plankLight, 40 + i, false)
	end
	-- entrance strip and shrine plaza (stone under the plank ends)
	slab(m, "EntranceStrip", BOUND.x0, BOUND.x1, Z(173), BOUND.z1, 0.6, C.stone, Enum.Material.Cobblestone)
	slab(m, "ShrinePlaza", BOUND.x0, BOUND.x1, BOUND.z0, Z(-100), 0.6, C.stone, Enum.Material.Cobblestone)
end

local function buildCourtyard(parent)
	local m = folder(parent, "Courtyard")
	slab(m, "CourtBase", COURT.x0, COURT.x1, COURT.z0, COURT.z1, 0.6, C.plankGap, Enum.Material.Slate)
	local rng = Random.new(7)
	local cols, rows = 13, 15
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

-- Claude (Nov 17 2026, user: "the gates are there but the fence is literally in front, make a hole in the fence and
-- add gates"): the south wall used to run straight through the entrance gate. It now stops at the gate posts and a
-- pair of big shut wooden doors fills the opening. The invisible barrier still spans the whole side, so nobody
-- leaves the arena through the gate.
local GATE_HALF = STREET_HALF + 3 -- the entrance gate posts (same as gx in buildWalls)
function Builder.BuildSouthEntrance(m)
	local x0, x1, z1 = BOUND.x0, BOUND.x1, BOUND.z1
	wall(m, Vector3.new(x0, 0, z1), Vector3.new(CENTER_X - GATE_HALF, 0, z1), 9, true)
	wall(m, Vector3.new(CENTER_X + GATE_HALF, 0, z1), Vector3.new(x1, 0, z1), 9, true)
	-- invisible barrier across the opening (the doors are solid too, this is just a backstop)
	local gap = part(m, "Barrier", Vector3.new(GATE_HALF * 2, 60, 1), CFrame.new(CENTER_X, 30, z1), C.stone)
	gap.Transparency = 1
	gap.CanQuery = false
	gap.CastShadow = false
	-- the doors: two leaves of vertical planks with iron bands, studs, ring handles and a heavy bar across
	local doors = folder(m, "EntranceDoors")
	local inner = GATE_HALF - 0.8 -- inside faces of the gate posts
	local h = 11
	part(doors, "Threshold", Vector3.new(inner * 2, 0.5, 2.6), CFrame.new(CENTER_X, 0.6, z1), C.stoneDark, Enum.Material.Slate)
	local iron = rgb(44, 44, 48)
	for _, sx in { -1, 1 } do
		local leafW = inner - 0.15
		local cx = CENTER_X + sx * (leafW / 2 + 0.15)
		local n = 7
		for i = 0, n - 1 do
			local px = cx - leafW / 2 + leafW * (i + 0.5) / n
			local shade = C.plank[(i + (sx > 0 and 2 or 0)) % #C.plank + 1]
			part(doors, "DoorPlank", Vector3.new(leafW / n - 0.12, h, 0.8), CFrame.new(px, 0.85 + h / 2, z1), shade, Enum.Material.Wood)
		end
		-- a dark backing so the plank seams read as gaps, not holes
		part(doors, "DoorBack", Vector3.new(leafW, h, 0.4), CFrame.new(cx, 0.85 + h / 2, z1 + 0.1), C.plankGap, Enum.Material.Wood)
		for _, y in { 2.2, h - 1.4 } do
			for _, face in { -1, 1 } do
				deco(part(doors, "IronBand", Vector3.new(leafW - 0.4, 0.7, 0.15), CFrame.new(cx, 0.85 + y, z1 + face * 0.47), iron, Enum.Material.Metal))
				for k = 0, 5 do
					deco(part(doors, "Stud", Vector3.new(0.35, 0.35, 0.35), CFrame.new(cx - leafW / 2 + 0.8 + (leafW - 1.6) * k / 5, 0.85 + y, z1 + face * 0.6), rgb(120, 112, 96), Enum.Material.Metal, Enum.PartType.Ball))
				end
			end
		end
		-- ring handle on the town side, near the middle
		local hx = CENTER_X + sx * 1.6
		deco(part(doors, "HandlePlate", Vector3.new(0.9, 0.9, 0.15), CFrame.new(hx, 0.85 + h * 0.48, z1 - 0.47), iron, Enum.Material.Metal))
		deco(part(doors, "HandleRing", Vector3.new(0.2, 1.4, 1.4), CFrame.new(hx, 0.85 + h * 0.48 - 0.7, z1 - 0.62) * CFrame.Angles(0, math.pi / 2, 0), rgb(150, 120, 60), Enum.Material.Metal, Enum.PartType.Cylinder))
	end
	-- the bar across both doors, in brackets
	part(doors, "DoorBar", Vector3.new(inner * 1.3, 0.8, 0.7), CFrame.new(CENTER_X, 0.85 + h * 0.58, z1 - 0.85), C.timber, Enum.Material.Wood)
	for _, bx in { -inner * 0.55, -1.2, 1.2, inner * 0.55 } do
		deco(part(doors, "BarBracket", Vector3.new(0.4, 1.2, 1), CFrame.new(CENTER_X + bx, 0.85 + h * 0.58, z1 - 0.75), iron, Enum.Material.Metal))
	end
	return doors
end

local function buildWalls(parent)
	local m = folder(parent, "Walls")
	local x0, x1, z0, z1 = BOUND.x0, BOUND.x1, BOUND.z0, BOUND.z1
	wall(m, Vector3.new(x0, 0, z0), Vector3.new(x0, 0, z1), 9, true)
	wall(m, Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1), 9, true)
	Builder.BuildSouthEntrance(m) -- Claude: south wall with a hole and gate doors under the entrance gate
	-- the north side stays open to the moon: a low stone wall and the white railing are all you see
	wall(m, Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0), 0, false)
	part(m, "NorthLowWall", Vector3.new(x1 - x0, 1.4, 1.6), CFrame.new(CENTER_X, 0.7, z0 + 0.6), C.stoneDark, Enum.Material.Slate)

	-- entrance gate over the south end of the main street
	local gz = z1 - 1.2 -- Claude: close to the wall so Lirili fits along the entrance strip
	local gx = STREET_HALF + 3 -- Claude: posts outside the wider street
	for _, sx in { -1, 1 } do
		part(m, "GatePost", Vector3.new(1.6, 17, 1.6), CFrame.new(CENTER_X + sx * gx, 8.5, gz), C.timber)
		part(m, "GatePostBase", Vector3.new(2.6, 1.4, 2.6), CFrame.new(CENTER_X + sx * gx, 0.7, gz), C.stoneDark, Enum.Material.Slate)
	end
	part(m, "GateBeam", Vector3.new(gx * 2 + 4, 1.2, 1.4), CFrame.new(CENTER_X, 14, gz), C.timber)
	part(m, "GateBeamTop", Vector3.new(gx * 2 + 6, 1, 1.8), CFrame.new(CENTER_X, 17.4, gz), C.timber)
	deco(part(m, "GateRoof", Vector3.new(gx * 2 + 10, 0.8, 6), CFrame.new(CENTER_X, 18.4, gz), C.tile, Enum.Material.Slate))
	deco(part(m, "GateRoofTop", Vector3.new(gx * 2 + 6, 1, 3.4), CFrame.new(CENTER_X, 19.2, gz), C.tile2, Enum.Material.Slate))
	for _, sx in { -1, 1 } do
		deco(part(m, "GateUpturn", Vector3.new(3, 0.6, 6.2), CFrame.new(CENTER_X + sx * (gx + 5.5), 19.1, gz) * CFrame.Angles(0, 0, sx * math.rad(-28)), C.tileEdge))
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
		sakura(m, v(X(g[1]), Z(g[2])), 1, rng, Vector3.new(g[3], 0, 0), g[2] > 100)
	end
	-- strips behind the street houses: canopies arch over the side alleys
	for _, g in { { 2460, 160, -1 }, { 2460, 84, -1 }, { 2461, -86, -1 }, { 2540, 104, 1 }, { 2540, 64, 1 }, { 2539, -64, 1 } } do
		sakura(m, v(X(g[1]), Z(g[2])), 1.1, rng, Vector3.new(g[3], 0, 0), true)
	end
	-- gaps between the outer houses
	for _, g in { { 2433, 150 }, { 2433, 101 }, { 2433, 44.5 }, { 2433, -38.5 }, { 2567, 125 }, { 2567, 49.5 }, { 2567, -2.5 }, { 2567, -55.5 } } do
		sakura(m, v(X(g[1]), Z(g[2])), 0.9, rng, Vector3.new(g[1] < CENTER_X and 1 or -1, 0, 0), false)
	end
	-- shrine plaza corners
	sakura(m, v(X(2432), Z(-140)), 1.3, rng, Vector3.new(1, 0, 0), true)
	sakura(m, v(X(2568), Z(-140)), 1.3, rng, Vector3.new(-1, 0, 0), true)
	task.wait()

	-- outskirts: a row of cherry trees just outside the walls, then layered pines up the hills
	local back = folder(m, "Backdrop")
	-- Claude: outside trees keep clear of the mine, the hillside homes and the roads
	local realSakura, realPine = sakura, pine
	local function sakura(p, base, ...)
		if clearOf(base) then
			return realSakura(p, base, ...)
		end
	end
	local function pine(p, base, ...)
		if clearOf(base) then
			return realPine(p, base, ...)
		end
	end
	for z = Z(-170), Z(205), 19 do
		for _, side in { -1, 1 } do
			local x = CENTER_X + side * XD(98) + rng:NextNumber(-2, 2)
			sakura(back, Vector3.new(x, groundAt(x, z), z + rng:NextNumber(-4, 4)), rng:NextNumber(1, 1.3), rng, nil, false)
			for row, dist in { 118, 138, 160 } do
				local px = CENTER_X + side * (XD(dist) + rng:NextNumber(-4, 4))
				local pz = z + rng:NextNumber(-7, 7) + row * 5
				pine(back, Vector3.new(px, groundAt(px, pz) - 0.5, pz), rng:NextNumber(1.1, 1.7) + row * 0.15)
			end
		end
		task.wait()
	end
	for x = BOUND.x0 + 6, BOUND.x1 - 6, 16 do
		for row, dz in { Z(-168), Z(-186) } do
			local pz = dz + rng:NextNumber(-4, 4)
			local px = x + rng:NextNumber(-5, 5) + row * 7
			if row == 1 and (px < X(2445) or px > X(2555)) then
				sakura(back, Vector3.new(px, groundAt(px, pz), pz), 1.2, rng, nil, false)
			else
				pine(back, Vector3.new(px, groundAt(px, pz) - 0.5, pz), rng:NextNumber(1.2, 1.6))
			end
		end
		local sz = Z(200) + rng:NextNumber(-3, 3)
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
	local a, b = Vector3.new(CENTER_X - STREET_HALF - 2, y, z), Vector3.new(CENTER_X + STREET_HALF + 2, y, z)
	local n = 8
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * 1.8, 0)
		deco(limb(m, prev, p, 0.15, C.timber))
		if i < n then
			local body = deco(part(m, "Lantern", Vector3.new(1.1, 1.4, 1.1), CFrame.new(p - Vector3.new(0, 1, 0)), i % 2 == 0 and C.lantern or rgb(214, 70, 52), Enum.Material.Neon))
			if i == 4 then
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
	crateStack(m, v(X(2461), Z(28)), rng)
	crateStack(m, v(X(2534.5), Z(-39)), rng) -- Claude: moved off the east exit (Lirili got caught on it)
	crateStack(m, v(X(2461.5), Z(-39.1)), rng) -- Claude: moved off the west exit (Lirili got caught on it)
	crateStack(m, v(X(2532), Z(16)), rng)
	for _, sx in { -1, 1 } do
		bench(m, v(CENTER_X + sx * XD(17), COURT.z1 - 2.5), 0)
		bench(m, v(CENTER_X + sx * XD(17), COURT.z0 + 2.5), 180)
		planter(m, v(CENTER_X + sx * XD(31), COURT.z1 - 2.5), 9, 2.6, rng)
		planter(m, v(CENTER_X + sx * XD(31), COURT.z0 + 2.5), 9, 2.6, rng)
	end
	-- entrance strip
	for _, sx in { -1, 1 } do
		planter(m, v(CENTER_X + sx * XD(19), Z(186)), 6, 2.6, rng)
		bench(m, v(CENTER_X + sx * XD(36), Z(187)), 180)
		crateStack(m, v(CENTER_X + sx * XD(58), Z(185)), rng)
	end
	-- strips between the street houses and the side alleys
	for _, p in { { 2462, 132 }, { 2461, 108 }, { 2462, -70 } } do
		planter(m, v(X(p[1]), Z(p[2])), 2.6, 7, rng)
	end
	for _, p in { { 2538, 150 }, { 2538, 84 }, { 2538, -90 } } do
		planter(m, v(X(p[1]), Z(p[2])), 2.6, 7, rng)
	end
	crateStack(m, v(X(2458.5), Z(146)), rng)
	crateStack(m, v(X(2538), Z(120)), rng)
	crateStack(m, v(X(2538), Z(-82)), rng)
	-- lantern posts lighting the side alleys
	for _, z in { 168, 118, 72, -60, -95 } do
		lanternPost(m, v(X(2458.5), Z(z)))
	end
	for _, z in { 180, 130, 84, -58, -100 } do
		lanternPost(m, v(X(2541.5), Z(z)))
	end
	-- Claude: no posts at the courtyard/alley openings; they blocked Lirili Larila (about 11.5 studs wide)
	-- lantern strings across the main street
	for _, z in { 152, 124, 100, 76, -58, -84 } do
		lanternString(m, Z(z), 17)
	end
	-- shrine plaza benches
	bench(m, v(X(2468), Z(-112)), 0)
	bench(m, v(X(2532), Z(-112)), 0)
end

--------------------------------------------------------------------------------------------------
-- Spawns (same format as Maps.TungSahurVillage: invisible 1-stud markers, sorted by name)
--------------------------------------------------------------------------------------------------
local PLAYER_SPAWNS = {}
for r = 0, 2 do
	for c = -1, 1 do
		table.insert(PLAYER_SPAWNS, Vector3.new(CENTER_X + c * 7, GROUND_Y + 5.5, Z(178) - r * 7))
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
for _, p in ENEMY_SPAWNS do -- Claude: onto the bigger layout
	p[1], p[2] = X(p[1]), Z(p[2])
end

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
-- Claude: spread the houses along the longer town (their size stays the same, so the gaps get wider)
for _, h in STREET_HOUSES do
	h[3] = Z(h[3])
end
for _, list in { OUTER_WEST, OUTER_EAST } do
	for _, h in list do
		h[2] = Z(h[2])
	end
end

-- Claude: terrain from the old map poked through the shrine square floor as a dirt mound (enemies
-- spawned into it and Lirili got stuck on it). Clear terrain inside the walls; the hills outside stay.
local function clearTerrainInside()
	local terrain = workspace.Terrain
	-- Claude: from y -4, so the terrain surface sits hidden under TownGround instead of at exactly
	-- its height (two surfaces at the same height flicker while the camera moves).
	terrain:FillRegion(Region3.new(Vector3.new(BOUND.x0 - 2, -4, BOUND.z0 + 1), Vector3.new(BOUND.x1 + 2, 64, BOUND.z1 + 1)):ExpandToGrid(4), 4, Enum.Material.Air)
end

--------------------------------------------------------------------------------------------------
-- Claude (Nov 17 2026, user request): mountains all around the town, abandoned homes up on them and a
-- mine shaft in one of them. All of it is outside the walls: scenery only, nobody can reach it.
-- Mountains are stepped terrain (wide flat terraces, chunky like the rest of the map); the homes are the
-- town's own house designs, weathered: grey walls, dark boarded windows, missing and slipped roof tiles,
-- no lights, a slight lean.
--------------------------------------------------------------------------------------------------
local MOUNTAIN_RING = { rx = 320, rz = 430 }

local function terrace(peak, radius, height, layers, rng, snowy)
	local terrain = workspace.Terrain
	local dh = height / layers
	local drift = Vector3.zero
	for i = 0, layers - 1 do
		local r = radius * (1 - i / layers) ^ 1.15
		local material = if snowy and i >= layers - 2 then Enum.Material.Snow
			elseif i % 3 == 2 then Enum.Material.Slate
			else Enum.Material.Rock
		drift += Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		terrain:FillCylinder(CFrame.new(peak + drift + Vector3.new(0, i * dh + dh / 2 - 2, 0)), dh + 4, math.max(r, 6), material)
		if i % 3 == 2 then
			task.wait()
		end
	end
end

-- Flat pad cut into a mountain side at height y, with the slope above it cleared, so a house can stand there.
local function cutLedge(site, y, facing, width, depth)
	local terrain = workspace.Terrain
	local cf = CFrame.lookAt(Vector3.new(site.X, y, site.Z), Vector3.new(site.X, y, site.Z) + facing)
	-- solid rock all the way down, so the ledge never floats over the terrace below
	terrain:FillBlock(cf * CFrame.new(0, -(y + 8) / 2, 0), Vector3.new(width, y + 8, depth), Enum.Material.Rock)
	terrain:FillBlock(cf * CFrame.new(0, 22, 0), Vector3.new(width - 2, 44, depth - 2), Enum.Material.Air)
	-- the same cut a little further up the slope, so the back of the notch is not a sheer wall right behind
	terrain:FillBlock(cf * CFrame.new(0, 30, depth * 0.45), Vector3.new(width - 6, 44, depth * 0.6), Enum.Material.Air)
end

local function abandon(house, rng, baseY)
	local weathered = rgb(118, 110, 100)
	for _, d in house:GetDescendants() do
		if d:IsA("Light") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon then
				-- dark empty windows with a board nailed across
				d.Material = Enum.Material.SmoothPlastic
				d.Color = rgb(22, 20, 22)
				if d.Size.X > 1.4 and d.Size.Y > 1.4 and rng:NextNumber() < 0.7 then
					for k = 1, rng:NextInteger(1, 2) do
						local board = deco(part(house, "Board", Vector3.new(d.Size.X * 1.15, 0.45, 0.25), d.CFrame * CFrame.new(0, (k - 1.5) * d.Size.Y * 0.35, -0.25) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-25, 25))), rgb(96, 74, 54), Enum.Material.Wood))
						board.Name = "Board"
					end
				end
			elseif d.Material == Enum.Material.Slate and d.Position.Y > baseY + 9 then
				-- roof tiles: some gone, some slipped
				local roll = rng:NextNumber()
				if roll < 0.22 then
					d:Destroy()
				elseif roll < 0.38 then
					d.CFrame = d.CFrame * CFrame.new(0, -0.6, rng:NextNumber(-0.8, 0.8)) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, math.rad(rng:NextNumber(-10, 10)))
				end
			elseif d.Color.R > 0.6 then
				-- faded plaster and paint
				d.Color = d.Color:Lerp(weathered, 0.55)
			else
				d.Color = d.Color:Lerp(rgb(40, 36, 34), 0.25)
			end
		end
	end
	-- a slight lean, as if the ground has settled
	local pivot = house:GetPivot()
	house:PivotTo(pivot * CFrame.Angles(math.rad(rng:NextNumber(-1.2, 1.2)), 0, math.rad(rng:NextNumber(-1.5, 1.5))))
end

local function hillHouse(parent, design, site, y, facing, width, rng)
	table.insert(CLEAR_ZONES, { site + facing * 14, 24 })
	cutLedge(site, y, facing, width + 10, 30)
	local front = Vector3.new(site.X, y, site.Z) + facing * 9
	local house = buildHouse(parent, design, front, front + facing * 10, width, 18, rng:NextNumber() < 0.5 and C.plasterGrey or C.plasterWarm)
	house.Name = "Abandoned" .. design .. "House"
	abandon(house, rng, y)
	-- a broken fence along the ledge edge
	local fence = folder(house, "BrokenFence")
	local edge = front + facing * 4
	local side = facing:Cross(Vector3.yAxis).Unit
	for k = -3, 3 do
		if rng:NextNumber() < 0.7 then
			local post = edge + side * k * 2.6
			deco(part(fence, "FencePost", Vector3.new(0.5, rng:NextNumber(1.6, 3), 0.5), CFrame.new(post + Vector3.new(0, 1.2, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), 0, math.rad(rng:NextNumber(-15, 15))), rgb(84, 66, 50), Enum.Material.Wood))
		end
	end
	return house
end

local function mineShaft(parent, site, y, facing, rng)
	table.insert(CLEAR_ZONES, { site + facing * 20, 40 })
	local terrain = workspace.Terrain
	local m = folder(parent, "MineShaft")
	local base = CFrame.lookAt(Vector3.new(site.X, y, site.Z), Vector3.new(site.X, y, site.Z) + facing)
	-- pad in front, and the tunnel bored into the mountain (back = -facing = +Z of base)
	terrain:FillBlock(base * CFrame.new(0, -(y + 8) / 2, -6), Vector3.new(34, y + 8, 30), Enum.Material.Rock)
	terrain:FillBlock(base * CFrame.new(0, 22, -6), Vector3.new(32, 44, 28), Enum.Material.Air)
	terrain:FillBlock(base * CFrame.new(0, 6.5, 22), Vector3.new(11, 13, 36), Enum.Material.Air)
	base += Vector3.new(0, 1.4, 0) -- Claude: the terrain surface settles ~1.4 above the fill height
	local wood, dark = rgb(92, 66, 44), rgb(58, 42, 30)
	local function beam(name, size, cf)
		return part(m, name, size, base * cf, wood, Enum.Material.Wood)
	end
	-- timber frames along the tunnel mouth, getting darker inside
	for i, z in { 6, 12, 18 } do
		local shade = wood:Lerp(rgb(20, 16, 14), (i - 1) * 0.35)
		for _, sx in { -1, 1 } do
			part(m, "MinePost", Vector3.new(1.4, 12, 1.4), base * CFrame.new(sx * 4.6, 6, z), shade, Enum.Material.Wood)
		end
		part(m, "MineHeader", Vector3.new(12, 1.6, 1.8), base * CFrame.new(0, 12.6, z), shade, Enum.Material.Wood)
	end
	for _, sx in { -1, 1 } do
		deco(beam("MineBrace", Vector3.new(0.9, 0.9, 5), CFrame.new(sx * 3.6, 10.8, 6) * CFrame.Angles(math.rad(-45), 0, 0)))
	end
	-- black depth at the back of the tunnel
	part(m, "MineDark", Vector3.new(11, 13, 1), base * CFrame.new(0, 6.5, 30), rgb(6, 6, 8))
	-- sign over the mouth
	beam("MineSignBoard", Vector3.new(9, 2.4, 0.5), CFrame.new(0, 15, 5.2) * CFrame.Angles(0, 0, math.rad(-4)))
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Front
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.PixelsPerStud = 30
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.Fondamento
	text.Text = "OLD MINE"
	text.TextScaled = true
	text.TextColor3 = rgb(220, 196, 150)
	text.Parent = sign
	sign.Parent = m:FindFirstChild("MineSignBoard")
	-- Claude: a trodden dirt patch in front of the mouth, with the rails on top of it
	deco(part(m, "MineDirt", Vector3.new(16, 0.3, 16), base * CFrame.new(0, 0.15, -3), rgb(112, 86, 60), Enum.Material.Ground))
	-- rails running out of the tunnel onto the pad
	for _, sx in { -1, 1 } do
		part(m, "Rail", Vector3.new(0.35, 0.35, 40), base * CFrame.new(sx * 1.6, 0.85, 8), rgb(70, 64, 60), Enum.Material.Metal)
	end
	for z = -11, 27, 3 do
		deco(beam("Sleeper", Vector3.new(5, 0.4, 0.9), CFrame.new(0, 0.5, z)))
	end
	-- a minecart left on the rails, half full of ore
	local cart = base * CFrame.new(0, 0, -6) * CFrame.Angles(0, math.rad(4), 0)
	part(m, "CartBody", Vector3.new(4.4, 2.6, 5.2), cart * CFrame.new(0, 2.6, 0), rgb(86, 70, 56), Enum.Material.Metal)
	part(m, "CartRim", Vector3.new(4.8, 0.4, 5.6), cart * CFrame.new(0, 4, 0), rgb(60, 50, 44), Enum.Material.Metal)
	for k = 1, 5 do
		deco(part(m, "Ore", Vector3.one * rng:NextNumber(1, 1.6), cart * CFrame.new(rng:NextNumber(-1.4, 1.4), 4.1, rng:NextNumber(-1.8, 1.8)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), rgb(76, 78, 84), Enum.Material.Slate))
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1.6, 1.6 } do
			part(m, "CartWheel", Vector3.new(0.6, 1.4, 1.4), cart * CFrame.new(sx * 1.6, 0.9, sz), rgb(40, 38, 38), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- crates, a pick leaning on them and a lantern still glowing faintly
	crate(m, (base * CFrame.new(-9, 0, -4)).Position, 3, 12)
	crate(m, (base * CFrame.new(-11.5, 0, -1)).Position, 2.6, -8)
	crate(m, (base * CFrame.new(-9.6, 3, -4)).Position, 2.2, 20)
	deco(beam("PickHandle", Vector3.new(0.35, 4.2, 0.35), CFrame.new(-7.2, 2, -6.2) * CFrame.Angles(0, 0, math.rad(18))))
	deco(part(m, "PickHead", Vector3.new(2.8, 0.4, 0.4), base * CFrame.new(-6.6, 3.9, -6.2) * CFrame.Angles(0, 0, math.rad(18)), rgb(90, 90, 96), Enum.Material.Metal))
	local hook = beam("LanternHook", Vector3.new(0.4, 0.4, 2), CFrame.new(5.6, 10.5, 5))
	local lamp = deco(part(m, "MineLantern", Vector3.new(1.1, 1.4, 1.1), base * CFrame.new(5.6, 9.3, 4.2), C.lantern, Enum.Material.Neon))
	local light = Instance.new("PointLight")
	light.Color = C.lantern
	light.Range = 16
	light.Brightness = 0.9
	light.Parent = lamp
	-- rubble at the mouth
	for _ = 1, 7 do
		deco(part(m, "Rubble", Vector3.one * rng:NextNumber(0.8, 2), base * CFrame.new(rng:NextNumber(-6, 6), 0.5, rng:NextNumber(-2, 5)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), rgb(96, 92, 88), Enum.Material.Slate))
	end
	return m
end

-- Claude (user request: "fences, gates that are closed, dirt path roads, a road going along a mountain, trees
-- covering the mountains, more blossoms"). Everything here is outside the walls.
local DIRT = rgb(112, 86, 60)
local FENCE = rgb(104, 80, 58)

local function fenceRun(parent, a, b, rng, broken)
	local m = folder(parent, "Fence")
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 6))
	local prev
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		local missing = broken and rng:NextNumber() < 0.15
		if not missing then
			deco(part(m, "FencePost", Vector3.new(0.6, 3.6, 0.6), CFrame.new(p + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))), FENCE, Enum.Material.Wood))
			if prev then
				for _, h in { 1.4, 2.8 } do
					if not (broken and rng:NextNumber() < 0.2) then
						local q1, q2 = prev + Vector3.new(0, h, 0), p + Vector3.new(0, h, 0)
						deco(part(m, "FenceRail", Vector3.new(0.3, 0.4, (q2 - q1).Magnitude), CFrame.lookAt((q1 + q2) / 2, q2), FENCE, Enum.Material.Wood))
					end
				end
			end
			prev = p
		else
			prev = nil
		end
	end
	return m
end

-- A shut wooden gate across a path: two posts, two closed doors, a bar and a padlock.
local function closedGate(parent, centre, along, width)
	local m = folder(parent, "ClosedGate")
	local cf = CFrame.lookAt(centre, centre + along)
	local side = width / 2
	for _, sx in { -1, 1 } do
		part(m, "GatePost", Vector3.new(1.2, 7, 1.2), cf * CFrame.new(sx * (side + 0.6), 3.5, 0), C.timber, Enum.Material.Wood)
		deco(part(m, "GatePostCap", Vector3.new(1.6, 0.5, 1.6), cf * CFrame.new(sx * (side + 0.6), 7.2, 0), C.tile, Enum.Material.Slate))
		local door = cf * CFrame.new(sx * side / 2, 2.8, 0)
		part(m, "GateDoor", Vector3.new(side - 0.2, 4.4, 0.35), door, FENCE, Enum.Material.Wood)
		for _, y in { -1.4, 1.4 } do
			deco(part(m, "GateBrace", Vector3.new(side - 0.4, 0.4, 0.45), door * CFrame.new(0, y, 0), C.timber, Enum.Material.Wood))
		end
		deco(part(m, "GateDiagonal", Vector3.new(0.35, 0.35, math.sqrt((side - 0.6) ^ 2 + 2.8 ^ 2)), door * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.atan2(2.8, side - 0.6) * sx, 0, 0), C.timber, Enum.Material.Wood))
	end
	part(m, "GateBar", Vector3.new(width * 0.5, 0.45, 0.5), cf * CFrame.new(0, 3.2, -0.45), C.timber, Enum.Material.Wood)
	deco(part(m, "Chain", Vector3.new(0.3, 1.6, 0.3), cf * CFrame.new(0, 2.6, -0.55), rgb(80, 80, 86), Enum.Material.Metal))
	deco(part(m, "Padlock", Vector3.new(0.8, 0.9, 0.4), cf * CFrame.new(0, 1.7, -0.6), rgb(150, 120, 60), Enum.Material.Metal))
	return m
end

-- Flat dirt path laid on the ground outside the walls (a strip of parts following the points).
local function dirtPath(parent, points, width, rng)
	local m = folder(parent, "DirtPath")
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b)
		local shade = DIRT:Lerp(rgb(86, 66, 48), rng:NextNumber(0, 0.4))
		deco(part(m, "Dirt", Vector3.new(width, 0.2, len + width * 0.4), cf * CFrame.new(0, 0.1, 0), shade, Enum.Material.Ground))
		table.insert(CLEAR_ZONES, { (a + b) / 2, len / 2 + width })
	end
	return m
end

-- A dirt road cut into a mountain side, climbing around it, with a fence along the drop.
local function mountainRoad(parent, peak, startAngle, sweep, r0, r1, y1, rng)
	local terrain = workspace.Terrain
	local m = folder(parent, "MountainRoad")
	local steps = 40
	local outer = {}
	local function at(i)
		local t = i / steps
		local a = startAngle + sweep * t
		local r = r0 + (r1 - r0) * t
		return peak.pos + Vector3.new(math.cos(a) * r, 2 + (y1 - 2) * t, math.sin(a) * r), a
	end
	for i = 0, steps - 1 do
		local p, a = at(i)
		local q = at(i + 1)
		local cf = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
		local len = ((q - p) * Vector3.new(1, 0, 1)).Magnitude + 3
		terrain:FillBlock(cf * CFrame.new(0, 13, 0), Vector3.new(12, 26, len), Enum.Material.Air)
		terrain:FillBlock(cf * CFrame.new(0, -(p.Y + 6) / 2, 0), Vector3.new(12, p.Y + 6, len), Enum.Material.Ground)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(outer, p + out * 5.4)
		table.insert(CLEAR_ZONES, { p, 15 })
		-- Claude: brown dirt on the road surface so it reads as a road from the town
		local dirtLen = (q - p).Magnitude + 1.5
		deco(part(m, "RoadDirt", Vector3.new(10, 0.3, dirtLen), CFrame.lookAt(p, q) * CFrame.new(0, 1.55, -dirtLen / 2 + 0.75), DIRT:Lerp(rgb(86, 66, 48), rng:NextNumber(0, 0.4)), Enum.Material.Ground))
		if i % 5 == 4 then
			task.wait()
		end
	end
	for i = 1, #outer - 1, 3 do
		fenceRun(m, outer[i], outer[math.min(i + 3, #outer)], rng, true)
	end
	-- shut gate at the bottom of the road
	local p0, a0 = at(0)
	local p1 = at(1)
	closedGate(m, p0 + Vector3.new(0, 0, 0), (p1 - p0) * Vector3.new(1, 0, 1), 10)
	return m
end

-- Trees on the mountain terraces: dark pines with plenty of cherry blossoms in between.
local function slopeTrees(parent, peaks, rng)
	local m = folder(parent, "MountainTrees")
	for _, p in peaks do
		local dh = p.height / 10
		for layer = 1, 6 do
			local r0 = p.radius * (1 - layer / 10) ^ 1.15
			local r1 = p.radius * (1 - (layer + 1) / 10) ^ 1.15
			for _ = 1, 3 do
				local a = rng:NextNumber(0, math.pi * 2)
				local r = rng:NextNumber(r1 + 2, r0 - 2)
				local x, z = p.pos.X + math.cos(a) * r, p.pos.Z + math.sin(a) * r
				local base = Vector3.new(x, groundAt(x, z), z)
				if clearOf(base) and base.Y > 4 then
					if rng:NextNumber() < 0.4 then
						sakura(m, base, rng:NextNumber(1, 1.4), rng, nil, false)
					else
						pine(m, base - Vector3.new(0, 0.5, 0), rng:NextNumber(1.2, 1.9))
					end
				end
			end
		end
		task.wait()
	end
end

local function buildSurroundings(parent, peaks)
	local m = folder(parent, "Surroundings")
	local rng = Random.new(1717)
	-- dirt paths round the outside of the walls and out of the back of the town
	local w, e, n, so = BOUND.x0 - 14, BOUND.x1 + 14, BOUND.z0 - 16, BOUND.z1 + 16
	local function wobble(points)
		for i = 2, #points - 1 do
			points[i] += Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
		end
		return points
	end
	local west, east = {}, {}
	for z = so, n, -24 do
		table.insert(west, Vector3.new(w, 0, z))
		table.insert(east, Vector3.new(e, 0, z))
	end
	dirtPath(m, wobble(west), 7, rng)
	dirtPath(m, wobble(east), 7, rng)
	dirtPath(m, wobble({ Vector3.new(w, 0, so), Vector3.new(CENTER_X - 30, 0, so + 4), Vector3.new(CENTER_X, 0, so + 2), Vector3.new(CENTER_X + 30, 0, so + 4), Vector3.new(e, 0, so) }), 7, rng)
	dirtPath(m, wobble({ Vector3.new(CENTER_X, 0, BOUND.z1 + 1), Vector3.new(CENTER_X + 2, 0, so + 2), Vector3.new(CENTER_X - 4, 0, so + 30), Vector3.new(CENTER_X + 6, 0, so + 58) }), 8, rng)
	-- fences along the outer side of the side paths, with the odd broken rail
	fenceRun(m, Vector3.new(w - 6, 0, so), Vector3.new(w - 6, 0, n), rng, true)
	fenceRun(m, Vector3.new(e + 6, 0, so), Vector3.new(e + 6, 0, n), rng, true)
	-- Claude: the small padlocked gate that used to stand behind the south wall is gone; the wall now has real
	-- gate doors under the entrance gate (Builder.BuildSouthEntrance).
	-- a shut gate across the path going out to the south mountains
	closedGate(m, Vector3.new(CENTER_X + 4, 0, so + 34), Vector3.new(0, 0, 1), 9)
	-- cherry trees along the paths
	for z = so - 10, n + 10, -38 do
		for _, x in { w - 12, e + 12 } do
			local base = Vector3.new(x + rng:NextNumber(-2, 2), 0, z + rng:NextNumber(-6, 6))
			sakura(m, Vector3.new(base.X, groundAt(base.X, base.Z), base.Z), rng:NextNumber(1, 1.3), rng, nil, false)
		end
	end
	-- the road climbing round one of the mountains (east side), starting on the side that faces the town
	local best, bestDot = peaks[1], -2
	for _, p in peaks do
		local d = (p.pos - Vector3.new(CENTER_X, 0, (BOUND.z0 + BOUND.z1) / 2)).Unit:Dot(Vector3.new(1, 0, 0.35).Unit)
		if d > bestDot then
			best, bestDot = p, d
		end
	end
	local towardTown = Vector3.new(CENTER_X, 0, (BOUND.z0 + BOUND.z1) / 2) - best.pos
	local a0 = math.atan2(towardTown.Z, towardTown.X)
	mountainRoad(m, best, a0 - 0.5, 2.6, best.radius * 0.92, best.radius * 0.62, best.height * 0.42, rng)
	return m
end

local function buildMountains(parent)
	local m = folder(parent, "Mountains")
	local rng = Random.new(2026)
	local centre = Vector3.new(CENTER_X, 0, (BOUND.z0 + BOUND.z1) / 2)
	local peaks = {}
	local count = 18
	for i = 1, count do
		local t = (i - 1) / count * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local reach = rng:NextNumber(0.95, 1.08)
		local peak = centre + Vector3.new(math.cos(t) * MOUNTAIN_RING.rx * reach, 0, math.sin(t) * MOUNTAIN_RING.rz * reach)
		local radius = rng:NextNumber(115, 150)
		local height = rng:NextNumber(120, 205)
		terrace(peak, radius, height, 10, rng, height > 175)
		table.insert(peaks, { pos = peak, radius = radius, height = height })
	end
	-- low ridges between neighbouring peaks so the ring has no gaps
	for i, p in peaks do
		local q = peaks[i % #peaks + 1]
		local mid = (p.pos + q.pos) / 2
		terrace(mid, 80, 70, 5, rng, false)
	end
	task.wait()
	-- abandoned homes on ledges of some of the peaks, facing the town
	local homes = folder(m, "AbandonedHomes")
	local designs = { "Balcony", "Stair", "Porch", "Shop", "Stair", "Porch", "Balcony" }
	local mineAt = 12 -- this peak gets the mine shaft instead of a house
	local placed = 0
	for i, p in peaks do
		local facing = ((centre - p.pos) * Vector3.new(1, 0, 1)).Unit
		local layer = if i % 2 == 0 then 2 else 3
		local dh = p.height / 10
		local r0 = p.radius * (1 - layer / 10) ^ 1.15
		local r1 = p.radius * (1 - (layer + 1) / 10) ^ 1.15
		local site = p.pos + facing * ((r0 + r1) / 2)
		local y = (layer + 1) * dh
		if i == mineAt then
			mineShaft(m, site, y, facing, rng)
		elseif i % 2 == 1 or i % 5 == 0 then
			placed += 1
			hillHouse(homes, designs[(placed - 1) % #designs + 1], site, y, facing, rng:NextInteger(14, 18), rng)
			task.wait()
		end
	end
	buildSurroundings(m, peaks)
	slopeTrees(m, peaks, rng)
	return m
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
		part(f, "TownGround", Vector3.new(440, 2, BOUND.z1 - BOUND.z0 + 150), CFrame.new(CENTER_X, -1, (BOUND.z0 + BOUND.z1) / 2 + 10), rgb(58, 50, 44), Enum.Material.Ground)
		buildWalkways(f)
		buildCourtyard(f)
		-- Claude: level with the flagstone tops; 2 studs wider each side so it also bridges the
		-- dip between the courtyard and the side plank runs.
		smoothFloor(f, "CourtSmoothFloor", COURT.x0 - 2, COURT.x1 + 2, COURT.z0, COURT.z1, 0.85)
	end)
	section("Walls", buildWalls)
	section("ShrineAndMoon", buildShrineAndMoon)
	buildMountains(model) -- Claude: before the trees, so the outer pines settle onto the mountain feet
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
