-- Claude (Nov 21 2026, Ronaldo's range concept: "make the shooting range twice as long and about 50% wider").
-- Studio location: ServerStorage.LobbyRangeExpand (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyRangeExpand).Build()
-- Before: a 68 x 61 stud yard (x -2711..-2643, z -100..-39.5) with 47-stud lanes, a timber backstop at z -98 and the
-- cliffs right behind it. The station is the east edge and the entrance gate stays where it is (x -2652, z -40).
-- What this does (new parts in StationLobby.ClaudeLobbyFixes.RangeExpansion, rebuilt on every run):
-- * Clears the ground: west to x -2746.5 (cliff step, trees and bushes) and a cave into the mountain to z -147
--   (y 5..36). Cliff and stepped-ground blocks are cut, not deleted: each one that crossed the new space is replaced
--   by the pieces of it that lie outside, so the rock left above the cave is its roof and the cut faces are the west
--   wall. Every original block, tree and bush that was cut or moved is in ServerStorage.ClaudeRangeRemoved
--   (OldParent attribute).
-- * The floodlight tower that stood in the new lanes moves north of the range (x -2703, z -12); LobbyLevels re-aims it.
-- * Floor: the deck runs 103.5 studs wide; the five lanes are 16 studs wide on a 20.4-stud pitch (Carlos's lane and
--   firing-line parts are resized and moved, keeping ClaudeOld* attributes), 94 studs long from the firing line at
--   z -52 into the cave; grey dividers between lanes; 28 studs of floor behind the firing line.
-- * Targets: the five PracticeTarget models move onto the new lanes, staggered, the middle one deepest in the cave.
-- * The old west fence, back fence and timber backstop go to ServerStorage.ClaudeRangeRemoved; the north fence runs
--   on west to the cliff.
-- * Cave: one broad opening across all five lanes with a jagged lip, an uneven rock ceiling that rises from ~22 studs
--   on the west side to ~34 on the station side, rock walls and a back wall that stops the shots, stalactites along
--   the edges, warm wall lanterns and lamps hanging over the lanes (always lit: it's dark in there).
-- * Entrance: a display rack of blasters, two crates and a bench along the station wall just inside the gate.
-- * PracticeZone (the box WeaponService and RangePvP use) grows to cover the new floor and the cave.
local Expand = {}

local FLOOR = 6.256
local DECK = 7.35
local X_W, X_E = -2746.5, -2642.5 -- new west edge / east edge of the cave
local X_OLD_E = -2643
local Z_FRONT = -23.6 -- north fence
local Z_FIRE = -52
local Z_MOUTH = -100.5
local Z_BACK = -147
local CUT_TOP = 36
local LANE_PITCH = 20.4
local LANE_W = 16
local LANE_X = { -2735.8, -2715.4, -2695.0, -2674.6, -2654.2 }
local LANE_Z0, LANE_Z1 = -49.5, -143.5
local TARGET_Z = { -84, -108, -138, -120, -76 }

local ROCK = {
	Color3.fromRGB(87, 87, 82),
	Color3.fromRGB(93, 93, 88),
	Color3.fromRGB(108, 107, 98),
	Color3.fromRGB(114, 113, 104),
	Color3.fromRGB(122, 120, 109),
}
local COL = {
	deck = Color3.fromRGB(138, 128, 110),
	lane = Color3.fromRGB(187, 157, 110),
	divider = Color3.fromRGB(96, 98, 104),
	fence = Color3.fromRGB(100, 70, 43),
	stal = Color3.fromRGB(204, 196, 176),
	iron = Color3.fromRGB(46, 46, 50),
	glass = Color3.fromRGB(214, 140, 60),
	wood = Color3.fromRGB(136, 81, 45),
	woodDark = Color3.fromRGB(101, 59, 41),
	crate = Color3.fromRGB(176, 124, 72),
}

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function box(parent, name, x0, x1, y0, y1, z0, z1, color, material)
	return part(parent, name, Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, material)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function removedStore()
	local s = game.ServerStorage:FindFirstChild("ClaudeRangeRemoved") or Instance.new("Folder")
	s.Name = "ClaudeRangeRemoved"
	s.Parent = game.ServerStorage
	return s
end

local function stash(inst, why)
	inst:SetAttribute("OldParent", inst.Parent and inst.Parent:GetFullName() or "")
	inst:SetAttribute("ClaudeRemoved", why)
	inst.Parent = removedStore()
end

----------------------------------------------------------------------------------------------------------------------
-- 1. clearing the ground
local SCENERY = { ["17_PineCrownedCliffs"] = true, ["07_ForestSurroundings"] = true, ["14_ExtendedForestLandscape"] = true, ["08_PlantersBushesAndRocks"] = true }
local SOLID_UNITS = { BlockCliffs = true, SteppedForestGround = true }
local LEAVE_UNITS = { GroundAndHills = true } -- the base ground, all of it below the deck

local function topModel(p, lobby)
	local a = p
	while a.Parent and a.Parent ~= lobby and a.Parent ~= workspace do
		a = a.Parent
	end
	return a
end

local function unitOf(p, top)
	local u = p
	while u.Parent and u.Parent ~= top do
		u = u.Parent
	end
	return u
end

local function upright(p)
	local rx, ry, rz = p.CFrame:ToOrientation()
	return math.abs(rx) < 0.01 and math.abs(ry) < 0.01 and math.abs(rz) < 0.01
end

-- cut an axis-aligned block by an axis-aligned box: the pieces of it outside the box replace it
local function cut(p, cmin, cmax)
	local h = p.Size / 2
	local pmin, pmax = p.Position - h, p.Position + h
	local imin = Vector3.new(math.max(pmin.X, cmin.X), math.max(pmin.Y, cmin.Y), math.max(pmin.Z, cmin.Z))
	local imax = Vector3.new(math.min(pmax.X, cmax.X), math.min(pmax.Y, cmax.Y), math.min(pmax.Z, cmax.Z))
	if imin.X >= imax.X - 0.05 or imin.Y >= imax.Y - 0.05 or imin.Z >= imax.Z - 0.05 then -- only touching: leave it
		return 0
	end
	local pieces = {}
	local function add(a, b)
		if b.X - a.X > 0.05 and b.Y - a.Y > 0.05 and b.Z - a.Z > 0.05 then
			table.insert(pieces, { a, b })
		end
	end
	add(pmin, Vector3.new(pmax.X, imin.Y, pmax.Z)) -- below
	add(Vector3.new(pmin.X, imax.Y, pmin.Z), pmax) -- above
	add(Vector3.new(pmin.X, imin.Y, pmin.Z), Vector3.new(imin.X, imax.Y, pmax.Z)) -- west
	add(Vector3.new(imax.X, imin.Y, pmin.Z), Vector3.new(pmax.X, imax.Y, pmax.Z)) -- east
	add(Vector3.new(imin.X, imin.Y, pmin.Z), Vector3.new(imax.X, imax.Y, imin.Z)) -- south
	add(Vector3.new(imin.X, imin.Y, imax.Z), Vector3.new(imax.X, imax.Y, pmax.Z)) -- north
	local parent = p.Parent
	for i, pc in pieces do
		local k = p:Clone()
		for _, child in k:GetChildren() do
			if not child:IsA("SurfaceAppearance") and not child:IsA("Texture") and not child:IsA("Decal") then
				child:Destroy()
			end
		end
		k.Size = pc[2] - pc[1]
		k.CFrame = CFrame.new((pc[1] + pc[2]) / 2)
		k:SetAttribute("ClaudeCutFrom", p:GetFullName() .. " #" .. i)
		k.Parent = parent
	end
	stash(p, "Nov 21 range expansion: cut (its pieces outside the range stay in place)")
	return #pieces
end

local function clear(lobby, cmin, cmax)
	local stats = { cut = 0, moved = 0 }
	local centre = (cmin + cmax) / 2
	local size = cmax - cmin
	local seen = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(centre), size) do
		if p.Parent and not seen[p] then
			local top = topModel(p, lobby)
			if SCENERY[top.Name] then
				local unit = unitOf(p, top)
				local solid = SOLID_UNITS[unit.Name] and upright(p)
				if LEAVE_UNITS[unit.Name] then
					seen[p] = true
				elseif solid then
					seen[p] = true
					if cut(p, cmin, cmax) > 0 then
						stats.cut += 1
					end
				else
					-- trees, bushes, grass: anything reaching into the new space goes, a whole tree model at a time;
					-- the loose parts of the PineForest one by one
					local thing = (unit:IsA("Model") and unit.Name ~= "PineForest" and unit ~= top) and unit or p
					if not seen[thing] then
						seen[thing] = true
						stash(thing, "Nov 21 range expansion: stood where the range now is")
						stats.moved += 1
					end
				end
			end
		end
	end
	return stats
end

----------------------------------------------------------------------------------------------------------------------
-- 2. the floodlight tower that stood in the new lanes
local TOWER_SHIFT = Vector3.new(5, 0, 60) -- from (-2708, -72) to (-2703, -12), north of the range

local function moveTower(lobby)
	local towers = lobby:FindFirstChild("09_FloodlightTowers")
	if not towers then
		return 0
	end
	local n = 0
	for _, c in towers:GetChildren() do
		if c:IsA("BasePart") and c.Position.X < -2650 and c.Position.Z < -40 and not c:GetAttribute("ClaudeRangeMoved") then
			c.CFrame = c.CFrame + TOWER_SHIFT
			local old = c:GetAttribute("ClaudeOldCFrame")
			if old then
				c:SetAttribute("ClaudeOldCFrame", old + TOWER_SHIFT)
			end
			c:SetAttribute("ClaudeRangeMoved", "Nov 21: moved 60 studs north (and 5 east) out of the expanded range")
			n += 1
		end
	end
	return n
end

----------------------------------------------------------------------------------------------------------------------
-- 3. the floor, lanes, targets, fences and practice zone
local function remember(p)
	if p:GetAttribute("ClaudeOldSize") == nil then
		p:SetAttribute("ClaudeOldSize", p.Size)
		p:SetAttribute("ClaudeOldCFrame", p.CFrame)
	end
end

local function floor(root, range)
	local m = model(root, "Floor")
	box(m, "Range deck (west)", X_W, -2711, FLOOR - 1.55, DECK, Z_MOUTH, Z_FRONT, COL.deck).CanCollide = true
	box(m, "Range deck (cave)", X_W, X_E, FLOOR - 1.55, DECK, Z_BACK, Z_MOUTH + 0.05, COL.deck).CanCollide = true
	local yard = range:FindFirstChild("ExpandedPracticeYard")
	-- lanes and firing lines: Carlos's parts, resized and moved
	for i = 1, 5 do
		local lane = yard and yard:FindFirstChild("Practice lane " .. i)
		if lane then
			remember(lane)
			lane.Size = Vector3.new(LANE_W, 0.2, LANE_Z0 - LANE_Z1)
			lane.CFrame = CFrame.new(LANE_X[i], DECK + 0.05, (LANE_Z0 + LANE_Z1) / 2)
			lane:SetAttribute("ClaudeFixed", "Nov 21: lane widened and run into the cave")
		end
	end
	local lines = {}
	if yard then
		for _, c in yard:GetChildren() do
			if c.Name == "Firing line" and c:IsA("BasePart") then
				table.insert(lines, c)
			end
		end
	end
	table.sort(lines, function(a, b)
		return (a:GetAttribute("ClaudeOldCFrame") or a.CFrame).Position.X < (b:GetAttribute("ClaudeOldCFrame") or b.CFrame).Position.X
	end)
	for i, c in lines do
		remember(c)
		c.Size = Vector3.new(LANE_PITCH + 0.05, 0.1, 0.7)
		c.CFrame = CFrame.new(LANE_X[i] or LANE_X[5], DECK + 0.25, Z_FIRE)
		c:SetAttribute("ClaudeFixed", "Nov 21: firing line spans the wider range")
	end
	-- grey dividers between the lanes
	for k = 1, 4 do
		local x = (LANE_X[k] + LANE_X[k + 1]) / 2
		box(m, "Lane divider", x - 0.35, x + 0.35, DECK + 0.1, DECK + 0.2, LANE_Z1, Z_FIRE - 0.4, COL.divider)
	end
	return m
end

local function targets(range)
	local folder = range:FindFirstChild("PracticeTargets")
	local n = 0
	for i = 1, 5 do
		local t = folder and folder:FindFirstChild("PracticeTarget" .. i)
		if t then
			if t:GetAttribute("ClaudeOldPivot") == nil then
				t:SetAttribute("ClaudeOldPivot", t:GetPivot())
			end
			local old = t:GetAttribute("ClaudeOldPivot")
			-- same height and facing, on its new lane at its staggered distance
			local d = Vector3.new(LANE_X[i] - old.Position.X, 0, TARGET_Z[i] - old.Position.Z)
			t:PivotTo(old + d)
			t:SetAttribute("ClaudeFixed", string.format("Nov 21: lane %d target at z %d", i, TARGET_Z[i]))
			n += 1
		end
	end
	return n
end

local function fences(root, range)
	local yard = range:FindFirstChild("ExpandedPracticeYard")
	local moved = 0
	if yard then
		for _, c in yard:GetChildren() do
			if c:IsA("BasePart") then
				local p = (c:GetAttribute("ClaudeOldCFrame") or c.CFrame).Position
				local westFence = (c.Name == "Fence post" or c.Name == "Fence rail") and math.abs(p.X + 2711) < 0.6 and p.Z < -24
				local backFence = (c.Name == "Fence post" and math.abs(p.Z + 100) < 0.6 and p.X < -2643.5) or (c.Name == "Fence rail" and math.abs(p.Z + 100) < 0.6)
				if westFence or backFence or c.Name == "Timber backstop" then
					stash(c, "Nov 21 range expansion: old fence / backstop where the range now carries on")
					moved += 1
				end
			end
		end
	end
	-- the north fence carries on west to the cliff
	local m = model(root, "North fence")
	local x = -2711
	while x > X_W + 0.5 do
		x -= 7.5
		local px = math.max(x, X_W + 0.6)
		box(m, "Fence post", px - 0.5, px + 0.5, DECK, DECK + 5, Z_FRONT - 0.5, Z_FRONT + 0.5, COL.fence).CanCollide = true
	end
	for _, y in { 9.0, 11.4 } do
		box(m, "Fence rail", X_W + 0.3, -2711, y - 0.3, y + 0.3, Z_FRONT - 0.3, Z_FRONT + 0.3, COL.fence).CanCollide = true
	end
	return moved
end

local function zone(range)
	local z = range:FindFirstChild("PracticeZone")
	if not z then
		return false
	end
	remember(z)
	local top = 54.8
	local bottom = 6.0
	z.Size = Vector3.new(X_E - X_W, top - bottom, -39.5 - Z_BACK)
	z.CFrame = CFrame.new((X_W + X_E) / 2, (top + bottom) / 2, (-39.5 + Z_BACK) / 2)
	z:SetAttribute("ClaudeFixed", "Nov 21: covers the expanded range and the cave")
	-- a second box over the floor behind the firing line west of the gate (the walk-behind area and the old apron);
	-- it stops short of the gate so the path outside doesn't count. WeaponService and RangePvP accept every
	-- PracticeZone... part.
	local z2 = range:FindFirstChild("PracticeZone2") or z:Clone()
	z2.Name = "PracticeZone2"
	z2:SetAttribute("ClaudeOldSize", nil)
	z2:SetAttribute("ClaudeOldCFrame", nil)
	z2.Size = Vector3.new(-2663 - X_W, top - bottom, Z_FRONT - -39.5)
	z2.CFrame = CFrame.new((X_W + -2663) / 2, (top + bottom) / 2, (Z_FRONT + -39.5) / 2)
	z2:SetAttribute("ClaudeFixed", "Nov 21: walk-behind area of the expanded range")
	z2.Parent = range
	return true
end

----------------------------------------------------------------------------------------------------------------------
-- 4. the cave
local rng
local function rand(a, b)
	return a + (b - a) * rng:NextNumber()
end

local function ceilingAt(x)
	-- rises from the west wall (low) to the station side (high)
	local t = math.clamp((x - X_W) / (X_E - X_W), 0, 1)
	return 22 + 12 * t
end

local function rockColor()
	return ROCK[rng:NextInteger(1, #ROCK)]
end

local function lantern(parent, wallPoint, out)
	local base = CFrame.lookAt(wallPoint, wallPoint + out)
	local function at(dx, dy, dz)
		return base * CFrame.new(dx, dy, -dz)
	end
	local l = model(parent, "Cave lantern")
	part(l, "Bracket", Vector3.new(0.5, 1.2, 0.2), at(0, 1.6, 0.1), COL.iron, Enum.Material.Metal)
	part(l, "Bracket arm", Vector3.new(0.18, 0.18, 1.0), at(0, 2.0, 0.55), COL.iron, Enum.Material.Metal)
	part(l, "Lantern cap", Vector3.new(1.2, 0.3, 1.2), at(0, 1.1, 1.0), COL.iron, Enum.Material.Metal)
	local glass = part(l, "Lantern glass", Vector3.new(0.85, 1.3, 0.85), at(0, 0.25, 1.0), COL.glass, Enum.Material.Neon)
	part(l, "Lantern base", Vector3.new(1.05, 0.25, 1.05), at(0, -0.5, 1.0), COL.iron, Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 120)
	light.Brightness = 1.1
	light.Range = 20
	light.Shadows = true
	light.Parent = glass
	return l
end

local function hangingLamp(parent, x, z)
	local top = ceilingAt(x) + 0.5
	local y = ceilingAt(x) - 4
	local l = model(parent, "Hanging lamp")
	part(l, "Chain", Vector3.new(0.15, top - y, 0.15), CFrame.new(x, (top + y) / 2, z), COL.iron, Enum.Material.Metal)
	part(l, "Lamp hood", Vector3.new(1.8, 0.4, 1.8), CFrame.new(x, y + 0.2, z), COL.iron, Enum.Material.Metal)
	local glass = part(l, "Lamp glass", Vector3.new(1.0, 0.9, 1.0), CFrame.new(x, y - 0.4, z), COL.glass, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 120)
	light.Brightness = 1.0
	light.Range = 22
	light.Parent = glass
	return l
end

local function stalactite(parent, x, z, len)
	local m = model(parent, "Stalactite")
	local top = ceilingAt(x) + 1.6
	local y = top
	for i, s in { { 2.6, len * 0.4 }, { 1.7, len * 0.33 }, { 0.9, len * 0.27 } } do
		local w, h = s[1], s[2]
		part(m, "Stalactite " .. i, Vector3.new(w, h, w), CFrame.new(x, y - h / 2, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 89)), 0), COL.stal, Enum.Material.Slate)
		y -= h
	end
	return m
end

local function cave(root)
	rng = Random.new(1121)
	local m = model(root, "Cave")
	-- roof slab: closes the cave everywhere, whatever rock is left above it
	box(m, "Cave roof", X_W - 2, X_E + 2, CUT_TOP - 0.5, CUT_TOP + 2.5, Z_BACK - 2, Z_MOUTH - 0.5, ROCK[3], Enum.Material.Slate).CanCollide = true
	-- uneven ceiling: rock slabs hanging from the roof, lower in the west, higher on the station side
	local ceil = model(m, "Ceiling rock")
	local xs = 8
	local zs = 6.5
	local z = Z_MOUTH
	local row = 0
	while z > Z_BACK + 0.01 do
		local z1 = math.max(z - zs, Z_BACK)
		local x = X_W
		while x < X_E - 0.01 do
			local x1 = math.min(x + xs, X_E)
			local bottom = ceilingAt((x + x1) / 2) + rand(-2.2, 1.2)
			if row == 0 then
				bottom -= rand(0.8, 2.2) -- the jagged lip of the opening
			end
			box(ceil, "Ceiling rock", x - 0.3, x1 + 0.3, bottom, CUT_TOP, z1 - 0.2, z + 0.2, rockColor(), Enum.Material.Slate)
			x = x1
		end
		z = z1
		row += 1
	end
	-- the lip of the opening: a few rocks hanging a little lower at the front edge
	for _ = 1, 7 do
		local x = rand(X_W + 3, X_E - 3)
		local w = rand(3, 7)
		local bottom = ceilingAt(x) - rand(2.5, 4)
		box(ceil, "Lip rock", x - w / 2, x + w / 2, bottom, CUT_TOP, Z_MOUTH - rand(1.5, 3), Z_MOUTH + 0.6, rockColor(), Enum.Material.Slate)
	end
	-- walls: rough rock faces on the west, east and back, a little proud of the cut cliff
	local walls = model(m, "Cave walls")
	local zz = Z_MOUTH
	while zz > Z_BACK + 0.01 do
		local z1 = math.max(zz - 5, Z_BACK)
		for _, side in { { X_W, 1 }, { X_E, -1 } } do
			local x0 = side[1]
			local jut = rand(0.2, 1.6)
			local top = ceilingAt(x0) + 1
			local a, b = x0 - side[2] * 1.5, x0 + side[2] * jut
			box(walls, "Cave wall", math.min(a, b), math.max(a, b), FLOOR, top, z1, zz, rockColor(), Enum.Material.Slate).CanCollide = true
		end
		zz = z1
	end
	local xx = X_W - 1.5
	while xx < X_E + 1.5 - 0.01 do
		local x1 = math.min(xx + 6, X_E + 1.5)
		local jut = rand(0.2, 1.4)
		box(walls, "Back wall", xx, x1, FLOOR, ceilingAt((xx + x1) / 2) + 1, Z_BACK - 1.5, Z_BACK + jut, rockColor(), Enum.Material.Slate).CanCollide = true
		xx = x1
	end
	-- stalactites along the edges and at the lip, clear of the lanes' line of fire
	local stal = model(m, "Stalactites")
	for _, s in {
		{ X_W + 3.2, -106 }, { X_W + 4.5, -118 }, { X_W + 2.8, -131 }, { X_W + 3.6, -141 },
		{ X_E - 3.0, -104 }, { X_E - 4.2, -115 }, { X_E - 2.8, -127 }, { X_E - 3.8, -139 },
		{ -2731.5, Z_MOUTH - 1.2 }, { -2706, Z_MOUTH - 1.6 }, { -2684, Z_MOUTH - 1.0 }, { -2664.5, Z_MOUTH - 1.4 },
	} do
		stalactite(stal, s[1], s[2], rand(5.5, 8.5))
	end
	-- lamps: lanterns on both walls, lamps hanging over the middle lanes so the far targets can be seen
	local lamps = model(m, "Cave lamps")
	for _, zl in { -105, -115, -125, -135, -143 } do
		lantern(lamps, Vector3.new(X_W + 1.7, 14.5, zl), Vector3.new(1, 0, 0))
		lantern(lamps, Vector3.new(X_E - 1.7, 14.5, zl), Vector3.new(-1, 0, 0))
	end
	for _, zl in { -110, -124, -137 } do
		for _, k in { 2, 3, 4 } do
			hangingLamp(lamps, LANE_X[k], zl) -- high above the lane, well over the line of fire
		end
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- 5. at the entrance: a blaster rack, two crates and a bench along the station wall, just inside the gate
local function blaster(parent, cf, body, tank)
	local m = model(parent, "Blaster")
	part(m, "Blaster body", Vector3.new(2.2, 0.55, 0.45), cf, body)
	part(m, "Blaster barrel", Vector3.new(0.9, 0.3, 0.3), cf * CFrame.new(1.45, 0.05, 0), Color3.fromRGB(240, 240, 240))
	part(m, "Blaster grip", Vector3.new(0.4, 0.75, 0.35), cf * CFrame.new(-0.4, -0.55, 0) * CFrame.Angles(0, 0, math.rad(-12)), Color3.fromRGB(60, 60, 66))
	part(m, "Blaster tank", Vector3.new(0.9, 0.55, 0.5), cf * CFrame.new(-0.2, 0.5, 0), tank)
	return m
end

local function entrance(root)
	local m = model(root, "Entrance props")
	local wallX = -2646.4
	-- display rack against the station wall, three blasters on it
	local rx, rz = wallX - 0.5, -41.8
	box(m, "Rack back", rx - 0.25, rx + 0.25, DECK, DECK + 5.2, rz - 1.6, rz + 1.6, COL.woodDark, Enum.Material.Wood)
	for _, dz in { -1.5, 1.5 } do
		box(m, "Rack upright", rx - 1.2, rx + 0.25, DECK, DECK + 5.4, rz + dz - 0.18, rz + dz + 0.18, COL.wood, Enum.Material.Wood)
	end
	local colours = {
		{ Color3.fromRGB(250, 160, 40), Color3.fromRGB(250, 220, 60) },
		{ Color3.fromRGB(50, 120, 230), Color3.fromRGB(120, 200, 255) },
		{ Color3.fromRGB(230, 70, 170), Color3.fromRGB(250, 160, 220) },
	}
	for i, y in { DECK + 4.3, DECK + 2.9, DECK + 1.5 } do
		box(m, "Rack shelf", rx - 1.3, rx + 0.25, y - 0.55, y - 0.4, rz - 1.5, rz + 1.5, COL.wood, Enum.Material.Wood)
		-- each blaster lies along the rack, muzzle toward the range
		blaster(m, CFrame.new(rx - 0.75, y - 0.05, rz) * CFrame.Angles(0, math.rad(90), 0), colours[i][1], colours[i][2])
	end
	-- two crates, the small one on top
	local cx, cz = wallX - 1.4, -45.0
	local function crate(x, y, zc, s)
		box(m, "Crate", x - s / 2, x + s / 2, y, y + s, zc - s / 2, zc + s / 2, COL.crate, Enum.Material.Wood).CanCollide = true
		for _, e in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			part(m, "Crate edge", Vector3.new(0.3, s + 0.04, 0.3), CFrame.new(x + e[1] * (s / 2 - 0.1), y + s / 2, zc + e[2] * (s / 2 - 0.1)), COL.woodDark, Enum.Material.Wood)
		end
	end
	crate(cx, DECK, cz, 2.4)
	crate(cx + 0.1, DECK + 2.4, cz + 0.15, 1.7)
	-- bench along the wall
	local bx, bz = wallX - 1.2, -48.4
	box(m, "Bench seat", bx - 0.8, bx + 0.8, DECK + 1.4, DECK + 1.75, bz - 1.8, bz + 1.8, COL.wood, Enum.Material.Wood).CanCollide = true
	for _, dz in { -1.4, 1.4 } do
		box(m, "Bench leg", bx - 0.7, bx + 0.7, DECK, DECK + 1.4, bz + dz - 0.2, bz + dz + 0.2, COL.woodDark, Enum.Material.Wood)
	end
	return m
end

function Expand.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local range = lobby:WaitForChild("13_WoodlandRange")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("RangeExpansion")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "RangeExpansion")
	-- clear the west strip (full height: the cliff gets a clean face) and the cave (the rock above it stays)
	local a = clear(lobby, Vector3.new(X_W, DECK - 2.4, Z_MOUTH), Vector3.new(-2710.5, 400, Z_FRONT - 0.05))
	local b = clear(lobby, Vector3.new(X_W - 0.01, DECK - 2.4, Z_BACK), Vector3.new(X_E + 0.01, CUT_TOP, Z_MOUTH + 1))
	local t = clear(lobby, Vector3.new(-2708.5, DECK - 2.4, -17.5), Vector3.new(-2697.5, 400, -6.5)) -- the tower's new spot
	local towerParts = moveTower(lobby)
	floor(root, range)
	local nTargets = targets(range)
	local fenceMoved = fences(root, range)
	local zoned = zone(range)
	cave(root)
	entrance(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 21 range expansion (Ronaldo's range concept)")
		end
	end
	return string.format(
		"range expanded: blocks cut %d, trees/bushes moved %d; tower parts moved %d; targets moved %d; old fence parts stashed %d; zone %s; %d new parts",
		a.cut + b.cut + t.cut, a.moved + b.moved + t.moved, towerParts, nTargets, fenceMoved, tostring(zoned), #root:GetDescendants())
end

return Expand
