-- Claude (Nov 19 2026, Ronaldo: "fix the gate on the lobby, it's missing so much", then "edit the gate to look
-- exactly like this" with a FRONT / BACK reference picture). The front (spawn) gate.
-- Studio location: ServerStorage.LobbyGate (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyGate).Build()
-- FRONT in the picture is the canyon side (dirt road), BACK is the courtyard side (paving, the potted bushes).
-- What was there: two short stone pillars (up to y 13.7), the slatted double gate, a flat arch ring drawn on the
-- canyon face only, and the roof floating 12 studs above the pillars with nothing under it.
-- What this builds (StationLobby.ClaudeLobbyFixes.Gate, rebuilt on every run):
-- * cream stone gatehouse wall between and beside the pillars up to a timber tie beam, with the arch through it:
--   a stone underside, a ring of light voussoirs and a tall keystone up to the beam, on both faces
-- * grey stepped stone plinths at the foot of both piers
-- * timber gable on the roof's gable ends, both faces: tie beam, vertical plank boards, king post, two braces, gold
--   bolt plates, and wooden corbels reaching from the wall out to the beam
-- * emblems in the gable: a gold winged wheel on the canyon (FRONT) face, a round "1" medallion on the courtyard
--   (BACK) face
-- * iron wall lanterns either side of the arch on both faces (glow by day; their lights come on at night through
--   StarterPlayerScripts.LobbyNightLights)
-- * red roof tiles: tile courses on both slopes, a stepped tile edge along the gable rakes, a ridge cap and finials
-- * the gate: slats rise to follow the arch (each keeps ClaudeOldSize / ClaudeOldCFrame), rivets on the iron straps,
--   strap hinge ends, and a gold latch in the middle on both faces
local Gate = {}

local CX = -2600 -- middle of the gate
local Z_FRONT, Z_BACK = 71.85, 79.1 -- courtyard face and canyon face of the pillars
local SPRING = 13.7 -- top of the pillars, where the arch starts
local R_IN = 9.3 -- arch opening radius (the pillars' inner faces)
local R_RING = 11.6 -- outer edge of the voussoirs
local HALF_W = 13.2 -- half width of the gatehouse wall (the old pillars reach 12; piers widen it)
local WALL_TOP = 26.2 -- top of the stone wall / bottom of the tie beam
local BEAM_TOP = 26.9 -- the beam's ends tuck in under the roof
local ROOF_UNDER, ROOF_SLOPE = 32.9, 0.435 -- underside of the roof: y = ROOF_UNDER - ROOF_SLOPE * |x|
local ROOF_TOP, ROOF_TOP_SLOPE = 33.83, 0.5 -- top surface of the roof slopes
local ROOF_Z0, ROOF_Z1 = 69.25, 82.75 -- the roof's front and back edges
local FLOOR = 6.256

local STONE = Color3.fromRGB(226, 198, 156)
local STONE_LIGHT = Color3.fromRGB(238, 216, 178)
local SOFFIT = Color3.fromRGB(204, 174, 132)
local KEY = Color3.fromRGB(244, 226, 190)
local PLINTH = Color3.fromRGB(168, 166, 160)
local PLINTH_DARK = Color3.fromRGB(140, 138, 134)
local WOOD = Color3.fromRGB(122, 70, 38)
local WOOD_DARK = Color3.fromRGB(92, 52, 30)
local PLANK = Color3.fromRGB(140, 82, 44)
local PLANK_2 = Color3.fromRGB(126, 72, 40)
local GOLD = Color3.fromRGB(240, 178, 40)
local GOLD_DARK = Color3.fromRGB(196, 136, 30)
local IRON = Color3.fromRGB(46, 46, 50)
local GLASS = Color3.fromRGB(255, 196, 92)
local TILE = Color3.fromRGB(206, 78, 58)
local TILE_DARK = Color3.fromRGB(170, 58, 44)
local MEDAL = Color3.fromRGB(70, 44, 30)
local CREAM = Color3.fromRGB(250, 236, 206)

local function part(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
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

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function disc(parent, name, diameter, thick, pos, color, material)
	-- a disc facing along Z (cylinders run along X: turn the axis to Z)
	return part(parent, name, Vector3.new(thick, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0), color, material, Enum.PartType.Cylinder)
end

-- face helpers: s = -1 for the courtyard (BACK) face, +1 for the canyon (FRONT) face
local function faceZ(s, out)
	return (s < 0 and Z_FRONT or Z_BACK) + s * out
end

-- the roof's own gable ends (brown boards) stand at z 69.72 and 82.33, out past the wall faces; the timber gable,
-- the beam and the emblems go on those
local GABLE_FRONT, GABLE_BACK = 69.72, 82.33
local function gableZ(s, out)
	return (s < 0 and GABLE_FRONT or GABLE_BACK) + s * out
end

local function roofUnder(x)
	return ROOF_UNDER - ROOF_SLOPE * math.abs(x)
end

----------------------------------------------------------------------------------------------------------------------
-- stone: wall courses, piers, plinths, arch
local function wall(parent)
	local m = model(parent, "Gatehouse wall")
	local depth = Z_BACK - Z_FRONT
	local zc = (Z_FRONT + Z_BACK) / 2
	local cut = R_IN + 0.6 -- the soffit stones cover R_IN .. R_IN + 0.7
	local y = SPRING
	while y < WALL_TOP - 0.01 do
		local h = math.min(0.5, WALL_TOP - y)
		local d = y - SPRING
		local inner = d < cut and math.sqrt(cut * cut - d * d) or 0
		if inner <= 0.05 then
			part(m, "Gatehouse course", Vector3.new(HALF_W * 2, h, depth), CFrame.new(CX, y + h / 2, zc), STONE).CanCollide = true
		else
			for _, s in { -1, 1 } do
				local w = HALF_W - inner
				part(m, "Gatehouse course", Vector3.new(w, h, depth), CFrame.new(CX + s * (inner + w / 2), y + h / 2, zc), STONE).CanCollide = true
			end
		end
		y += h
	end
	-- piers: widen the old pillars (outer face at 12) out to the wall's edge, from the plinth up
	for _, s in { -1, 1 } do
		local w = HALF_W - 11.9
		part(m, "Pier", Vector3.new(w, SPRING - FLOOR, depth), CFrame.new(CX + s * (11.9 + w / 2), FLOOR + (SPRING - FLOOR) / 2, zc), STONE).CanCollide = true
		-- stepped grey plinth round the foot of each pier
		part(m, "Plinth", Vector3.new(HALF_W - 9.0 + 0.9, 1.0, depth + 1.4), CFrame.new(CX + s * ((9.0 + HALF_W + 0.9) / 2), FLOOR + 0.5, zc), PLINTH, Enum.Material.Slate).CanCollide = true
		part(m, "Plinth step", Vector3.new(HALF_W - 9.25 + 0.4, 0.7, depth + 0.6), CFrame.new(CX + s * ((9.25 + HALF_W + 0.4) / 2), FLOOR + 1.35, zc), PLINTH_DARK, Enum.Material.Slate)
	end
	return m
end

local function arch(parent)
	local m = model(parent, "Arch")
	local depth = Z_BACK - Z_FRONT
	local zc = (Z_FRONT + Z_BACK) / 2
	local n = 18
	for i = 0, n - 1 do
		local a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
		local am = (a0 + a1) / 2
		local r = R_IN + 0.35
		local chord = 2 * (R_IN + 0.7) * math.sin((a1 - a0) / 2) + 0.06
		local pos = Vector3.new(CX + math.cos(am) * r, SPRING + math.sin(am) * r, zc)
		part(m, "Arch soffit", Vector3.new(chord, 0.7, depth), CFrame.new(pos) * CFrame.Angles(0, 0, am - math.pi / 2), SOFFIT)
	end
	-- voussoirs on both faces, the middle one a tall keystone reaching the beam
	local ring = 11
	for _, s in { -1, 1 } do
		for i = 0, ring - 1 do
			local a0, a1 = math.pi * i / ring, math.pi * (i + 1) / ring
			local am = (a0 + a1) / 2
			local key = i == (ring - 1) / 2
			local r0 = R_IN - 0.05
			local r1 = key and (WALL_TOP - SPRING) or R_RING
			local r = (r0 + r1) / 2
			local chord = 2 * r1 * math.sin((a1 - a0) / 2) - 0.14
			local pos = Vector3.new(CX + math.cos(am) * r, SPRING + math.sin(am) * r, faceZ(s, 0.18))
			local cf = CFrame.new(pos) * CFrame.Angles(0, 0, am - math.pi / 2)
			if key then
				-- a keystone that widens upward, like the picture
				part(m, "Keystone", Vector3.new(2.3, r1 - r0, 0.5), cf, KEY)
				part(m, "Keystone top", Vector3.new(3.0, 1.2, 0.56), cf * CFrame.new(0, (r1 - r0) / 2 - 0.6, 0), KEY)
			else
				part(m, "Voussoir", Vector3.new(chord, r1 - r0, 0.36), cf, i % 2 == 0 and STONE_LIGHT or KEY)
			end
		end
	end
	-- impost stones where the arch springs
	for _, s in { -1, 1 } do
		part(m, "Pillar cap", Vector3.new(3.0, 0.5, depth + 0.6), CFrame.new(CX + s * 10.7, SPRING + 0.05, zc), STONE_LIGHT)
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- timber: tie beam, corbels, plank gable, king post, braces, bolts
local function timber(parent)
	local m = model(parent, "Timber gable")
	for _, s in { -1, 1 } do
		local zb = gableZ(s, 0.45)
		-- tie beam along the top of the wall, across the whole gable
		part(m, "Tie beam", Vector3.new(HALF_W * 2 + 0.8, BEAM_TOP - WALL_TOP, 0.9), CFrame.new(CX, (WALL_TOP + BEAM_TOP) / 2, zb), WOOD, Enum.Material.Wood)
		-- the corbels reach from the wall face out to the beam (the roof's gable end stands out past the wall)
		local z0, z1 = faceZ(s, 0), gableZ(s, 0.7)
		-- Claude (Nov 21, Ronaldo: "make these pieces a little bigger"): bigger corbels, each with a stepped lower block
		for _, x in { -11.4, -8.2, 8.2, 11.4 } do
			part(m, "Corbel", Vector3.new(1.7, 1.4, math.abs(z1 - z0)), CFrame.new(CX + x, WALL_TOP - 0.7, (z0 + z1) / 2), WOOD_DARK, Enum.Material.Wood)
			local zl0 = faceZ(s, 0)
			local zl1 = gableZ(s, 0.2)
			part(m, "Corbel step", Vector3.new(1.3, 0.6, math.abs(zl1 - zl0)), CFrame.new(CX + x, WALL_TOP - 1.7, (zl0 + zl1) / 2), WOOD, Enum.Material.Wood)
		end
		-- vertical plank boards filling the triangle under the roof
		local zp = gableZ(s, 0.15)
		local w = 1.0
		local x = -HALF_W - 0.8
		local k = 0
		while x < HALF_W + 0.8 - 0.01 do
			local mid = x + w / 2
			local top = roofUnder(math.max(math.abs(x), math.abs(x + w)) - 0.0)
			local h = top - BEAM_TOP
			if h > 0.25 then
				part(m, "Gable plank", Vector3.new(w - 0.06, h, 0.3), CFrame.new(CX + mid, BEAM_TOP + h / 2, zp), k % 2 == 0 and PLANK or PLANK_2, Enum.Material.Wood)
			end
			x += w
			k += 1
		end
		-- king post and the two braces
		local kpTop = roofUnder(0) + 0.2
		local zk = gableZ(s, 0.5)
		part(m, "King post", Vector3.new(1.1, kpTop - BEAM_TOP, 0.6), CFrame.new(CX, (BEAM_TOP + kpTop) / 2, zk), WOOD, Enum.Material.Wood)
		for _, sx in { -1, 1 } do
			local a = Vector3.new(CX + sx * 7.5, BEAM_TOP + 0.3, zk)
			local b = Vector3.new(CX + sx * 0.6, 31.2, zk)
			local len = (b - a).Magnitude
			part(m, "Brace", Vector3.new(0.8, len, 0.5), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), WOOD, Enum.Material.Wood)
		end
		-- gold bolt plates: square ones at the beam ends and up the king post, round bolts along the beam
		for _, x in { -HALF_W - 0.3, HALF_W + 0.3 } do
			part(m, "Bolt plate", Vector3.new(0.75, 0.55, 0.12), CFrame.new(CX + x, (WALL_TOP + BEAM_TOP) / 2, gableZ(s, 0.95)) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal)
		end
		part(m, "Bolt plate", Vector3.new(0.8, 0.8, 0.12), CFrame.new(CX, kpTop - 0.55, gableZ(s, 0.85)) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal)
		for _, x in { -5.2, 5.2 } do
			disc(m, "Bolt", 0.35, 0.12, Vector3.new(CX + x, (WALL_TOP + BEAM_TOP) / 2, gableZ(s, 0.95)), GOLD_DARK, Enum.Material.Metal)
		end
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- emblems: winged wheel on the canyon (FRONT) face, "1" medallion on the courtyard (BACK) face
local function wingedWheel(parent)
	local m = model(parent, "Winged wheel")
	local s = 1
	local c = Vector3.new(CX, 29.6, gableZ(s, 1.0))
	disc(m, "Wheel rim", 2.9, 0.3, c, GOLD, Enum.Material.Metal)
	disc(m, "Wheel back", 2.3, 0.32, c + Vector3.new(0, 0, 0.02), MEDAL)
	for i = 0, 3 do
		part(m, "Wheel spoke", Vector3.new(2.3, 0.22, 0.2), CFrame.new(c + Vector3.new(0, 0, 0.12)) * CFrame.Angles(0, 0, i * math.pi / 4), GOLD, Enum.Material.Metal)
	end
	disc(m, "Wheel hub", 0.7, 0.4, c + Vector3.new(0, 0, 0.14), GOLD_DARK, Enum.Material.Metal)
	-- wings: three tapering feathers a side, swept up
	for _, sx in { -1, 1 } do
		for k, f in { { 3.4, 0.7, 0.55, 18 }, { 2.9, 0.6, 0.0, 8 }, { 2.3, 0.5, -0.55, -2 } } do
			local len, thick, dy, ang = f[1], f[2], f[3], f[4]
			local pos = c + Vector3.new(sx * (1.45 + len / 2), dy + 0.15, 0.05)
			part(m, "Wing feather", Vector3.new(len, thick, 0.22), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(sx * ang)), k == 1 and GOLD or GOLD_DARK, Enum.Material.Metal)
		end
	end
	return m
end

local function medallion(parent)
	local m = model(parent, "Platform 1 medallion")
	local s = -1
	local c = Vector3.new(CX, 29.8, gableZ(s, 1.0))
	-- Claude (Nov 21, Ronaldo's close-up): a thick brass rim with eight rivets, a dark iron face with a thin inner
	-- ring, and a cream serif "1"
	local BRASS = Color3.fromRGB(222, 150, 58)
	disc(m, "Medallion rim", 3.9, 0.4, c, BRASS, Enum.Material.Metal)
	disc(m, "Medallion rim edge", 4.05, 0.3, c + Vector3.new(0, 0, 0.06), Color3.fromRGB(176, 108, 40), Enum.Material.Metal)
	disc(m, "Medallion inner ring", 2.95, 0.44, c + Vector3.new(0, 0, -0.01), Color3.fromRGB(38, 36, 36), Enum.Material.Metal)
	local face = disc(m, "Medallion face", 2.75, 0.46, c + Vector3.new(0, 0, -0.02), Color3.fromRGB(96, 90, 84), Enum.Material.Metal)
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		part(m, "Medallion rivet", Vector3.new(0.26, 0.26, 0.26), CFrame.new(c + Vector3.new(math.cos(a) * 1.68, math.sin(a) * 1.68, -0.21)), Color3.fromRGB(250, 196, 96), Enum.Material.Metal, Enum.PartType.Ball)
	end
	-- the number on a flat plate just in front (a SurfaceGui on a cylinder would wrap, so it goes on a thin square)
	local plate = part(m, "Medallion number", Vector3.new(2.6, 2.6, 0.05), CFrame.new(c + Vector3.new(0, 0.05, -0.27)), MEDAL) -- its Front face looks into the courtyard (-Z)
	plate.Transparency = 1
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 34 -- low enough that the scaled "1" fills the plate (scaled text tops out at 100 px)
	g.LightInfluence = 0.4
	g.Parent = plate
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
	t.Text = "1"
	t.TextColor3 = Color3.fromRGB(246, 232, 204)
	t.TextScaled = true
	t.Size = UDim2.fromScale(1, 1)
	t.Position = UDim2.fromScale(0, 0)
	t.Parent = g
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(28, 22, 18)
	stroke.Thickness = 2.5
	stroke.Parent = t
	local _ = face
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- iron wall lanterns either side of the arch, both faces
local function lanterns(parent)
	local m = model(parent, "Wall lanterns")
	for _, s in { -1, 1 } do
		for _, sx in { -1, 1 } do
			local x = CX + sx * 12.6
			local y = 19.6
			local wallZ = faceZ(s, 0)
			local l = model(m, "Wall lantern")
			part(l, "Wall plate", Vector3.new(0.6, 1.3, 0.15), CFrame.new(x, y + 1.8, faceZ(s, 0.07)), IRON, Enum.Material.Metal)
			part(l, "Bracket arm", Vector3.new(0.18, 0.18, 1.1), CFrame.new(x, y + 2.15, faceZ(s, 0.6)), IRON, Enum.Material.Metal)
			part(l, "Bracket curl", Vector3.new(0.16, 0.7, 0.16), CFrame.new(x, y + 1.85, faceZ(s, 1.1)), IRON, Enum.Material.Metal)
			local z = faceZ(s, 1.1)
			part(l, "Lantern cap", Vector3.new(1.35, 0.35, 1.35), CFrame.new(x, y + 1.15, z), IRON, Enum.Material.Metal)
			part(l, "Lantern roof", Vector3.new(0.9, 0.35, 0.9), CFrame.new(x, y + 1.45, z), IRON, Enum.Material.Metal)
			-- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
			local glass = part(l, "Lantern glass", Vector3.new(0.95, 1.5, 0.95), CFrame.new(x, y + 0.2, z), GLASS, Enum.Material.SmoothPlastic)
			glass:SetAttribute("NightGlow", true)
			for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
				part(l, "Lantern frame", Vector3.new(0.14, 1.55, 0.14), CFrame.new(x + c[1] * 0.5, y + 0.2, z + c[2] * 0.5), IRON, Enum.Material.Metal)
			end
			part(l, "Lantern base", Vector3.new(1.2, 0.3, 1.2), CFrame.new(x, y - 0.65, z), IRON, Enum.Material.Metal)
			part(l, "Lantern drop", Vector3.new(0.5, 0.3, 0.5), CFrame.new(x, y - 0.9, z), IRON, Enum.Material.Metal)
			local light = Instance.new("PointLight")
			light.Color = GLASS
			light.Brightness = 1.0
			light.Range = 14
			light:SetAttribute("NightOnly", true)
			light.Parent = glass
			local _ = wallZ
		end
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- red roof tiles on the existing roof
local function tiles(parent)
	local m = model(parent, "Roof tiles")
	local slopeAng = math.atan(ROOF_TOP_SLOPE)
	local alongSlope = 1.3
	for _, sx in { -1, 1 } do
		-- tile courses: ribs running front-to-back along the slope, one every 1.3 studs down the slope
		local d = 0.9
		while d * math.cos(slopeAng) < 16.4 do
			local x = d * math.cos(slopeAng)
			local y = ROOF_TOP - ROOF_TOP_SLOPE * x
			local cf = CFrame.new(CX + sx * x, y + 0.08, (ROOF_Z0 + ROOF_Z1) / 2) * CFrame.Angles(0, 0, -sx * slopeAng)
			part(m, "Tile course", Vector3.new(0.45, 0.22, ROOF_Z1 - ROOF_Z0 + 0.3), cf, TILE_DARK)
			d += alongSlope
		end
		-- a stepped edge of tiles along both rakes, like the picture
		for _, z in { ROOF_Z0 - 0.05, ROOF_Z1 + 0.05 } do
			local k = 0
			local dd = 0.6
			while dd * math.cos(slopeAng) < 16.6 do
				local x = dd * math.cos(slopeAng)
				local y = ROOF_TOP - ROOF_TOP_SLOPE * x
				part(m, "Rake tile", Vector3.new(1.15, 0.5, 0.9), CFrame.new(CX + sx * x, y + 0.12, z) * CFrame.Angles(0, 0, -sx * slopeAng), k % 2 == 0 and TILE or TILE_DARK)
				dd += 1.25
				k += 1
			end
		end
	end
	-- ridge cap and a finial at each gable peak
	part(m, "Ridge cap", Vector3.new(1.3, 0.55, ROOF_Z1 - ROOF_Z0 + 0.6), CFrame.new(CX, ROOF_TOP + 0.45, (ROOF_Z0 + ROOF_Z1) / 2), TILE)
	for _, z in { ROOF_Z0 - 0.1, ROOF_Z1 + 0.1 } do
		part(m, "Finial", Vector3.new(1.0, 1.0, 1.0), CFrame.new(CX, ROOF_TOP + 0.95, z) * CFrame.Angles(0, math.rad(45), 0), TILE)
		part(m, "Finial knob", Vector3.new(0.45, 0.45, 0.45), CFrame.new(CX, ROOF_TOP + 1.6, z), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- the gate leaves: slats up to the arch, rivets, hinge ends, gold latch
local function slats(lobby)
	local g = lobby:FindFirstChild("Spawn gate")
	local changed = 0
	if not g then
		return changed
	end
	for _, p in g:GetChildren() do
		if p:IsA("BasePart") and p.Size.X < 0.6 and p.Size.Z > 1 and (p.Size.Y > 6 or p:GetAttribute("ClaudeOldSize")) then
			if p:GetAttribute("ClaudeOldSize") == nil then
				p:SetAttribute("ClaudeOldSize", p.Size)
				p:SetAttribute("ClaudeOldCFrame", p.CFrame)
			end
			local oldSize = p:GetAttribute("ClaudeOldSize")
			local oldCf = p:GetAttribute("ClaudeOldCFrame")
			local bottom = oldCf.Position.Y - oldSize.Y / 2
			local dx = math.abs(oldCf.Position.X - CX)
			if dx < R_IN then
				local top = SPRING + math.sqrt(R_IN * R_IN - dx * dx) - 0.25
				local h = top - bottom
				p.Size = Vector3.new(oldSize.X, h, oldSize.Z)
				p.CFrame = CFrame.new(oldCf.Position.X, bottom + h / 2, oldCf.Position.Z)
				p:SetAttribute("ClaudeFixed", "Nov 19: slat reaches the arch")
				changed += 1
			end
		end
	end
	return changed
end

local function gateIron(parent)
	local m = model(parent, "Gate ironwork")
	-- the gate's two iron straps per leaf sit at y 9.8 and 14.6, on both faces (z 74.9 and 76.2)
	for _, z in { 74.9 - 0.2, 76.2 + 0.2 } do
		for _, y in { 9.8, 14.6 } do
			for _, sx in { -1, 1 } do
				for k = 0, 4 do
					local x = CX + sx * (1.3 + k * 1.75)
					disc(m, "Rivet", 0.3, 0.16, Vector3.new(x, y, z), Color3.fromRGB(96, 96, 104), Enum.Material.Metal)
				end
				-- pointed hinge end at the outer edge
				part(m, "Hinge end", Vector3.new(0.75, 0.75, 0.14), CFrame.new(CX + sx * 9.05, y, z) * CFrame.Angles(0, 0, math.rad(45)), IRON, Enum.Material.Metal)
			end
		end
		-- gold latch where the two leaves meet
		part(m, "Latch plate", Vector3.new(0.5, 1.4, 0.14), CFrame.new(CX - 0.45, 12.1, z), GOLD, Enum.Material.Metal)
		part(m, "Latch plate", Vector3.new(0.5, 1.4, 0.14), CFrame.new(CX + 0.45, 12.1, z), GOLD, Enum.Material.Metal)
		part(m, "Latch bar", Vector3.new(1.9, 0.3, 0.2), CFrame.new(CX, 12.1, z + (z > 75.5 and 0.1 or -0.1)), GOLD_DARK, Enum.Material.Metal)
	end
	return m
end

function Gate.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Gate")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Gate")
	wall(root)
	arch(root)
	timber(root)
	wingedWheel(root)
	medallion(root)
	lanterns(root)
	tiles(root)
	gateIron(root)
	local n = slats(lobby)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby gate, from Ronaldo's FRONT / BACK gate picture")
			d.CastShadow = d.Name ~= "Rivet" and d.Name ~= "Bolt"
		end
	end
	return string.format("gate built: %d parts; slats raised to the arch: %d", #root:GetDescendants(), n)
end

return Gate
