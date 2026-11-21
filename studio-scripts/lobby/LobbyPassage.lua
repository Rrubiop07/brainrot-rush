-- Claude (Nov 21 2026, Ronaldo's two-view concept: "finish the passage under the lobby clock tower").
-- Studio location: ServerStorage.LobbyPassage (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyPassage).Build()
-- The passage runs through the station from the clock arch (courtyard, z -33) to the back wall (z -61.1), between
-- walls 9.76 studs either side of the middle. Before: no ceiling (you looked straight up into the red roof
-- underside), bare walls, and at the back a plain rectangular hole in a blank wall under a raw roof edge.
-- What this builds (StationLobby.ClaudeLobbyFixes.Passage, rebuilt on every run):
-- * Tunnel: a warm timber-plank ceiling from one entrance to the other, above the arch crowns (roof tiles that
--   hung below it are moved to ServerStorage.ClaudePassageRemoved); three chunky
--   crossbeams seated on posts and corbels against the walls; a low cream stone band along both walls; four wall
--   lanterns; a narrow paving border on each side that runs on across the concourse to the Tickets window
-- * Back of the tower: a cream stone arch with a raised keystone round the exit (wall filled round it, gap above it
--   closed), a timber-gabled porch over it on two posts (plank gable, king post, braces, red tiles), and a finished
--   plank soffit with rafter tails and a fascia under the whole back eave
-- * Waiting area: a dark-green timber-framed NEXT MAP board on the wall left of the arch (seen from the benches),
--   filled live by ServerScriptService.LobbyNextMapBoard from the same map selection as the other lobby boards,
--   and a TO TRAIN sign right of the arch whose arrow points along the real route (east, to the walkway and
--   platform)
local Passage = {}

local CX = -2600
local FLOOR = 6.256
local WALL_X = 9.76 -- inner faces of the passage walls
local Z_IN = -33.55 -- back face of the courtyard arch wall
local Z_OUT = -61.1 -- the station's back wall
local CEIL_Y = 25.15 -- underside of the plank ceiling (above both arch crowns, level with the wall tops)
local BACK_SPRING, BACK_R = 13, WALL_X -- the new back arch: its keystone tucks under the porch beam (y 25)

local WOOD = Color3.fromRGB(122, 70, 38)
local WOOD_DARK = Color3.fromRGB(92, 52, 30)
local CEIL_A = Color3.fromRGB(204, 146, 84)
local CEIL_B = Color3.fromRGB(190, 132, 74)
local PLANK = Color3.fromRGB(140, 82, 44)
local PLANK_2 = Color3.fromRGB(126, 72, 40)
local STONE = Color3.fromRGB(221, 189, 145)
local STONE_LIGHT = Color3.fromRGB(238, 216, 178)
local KEY = Color3.fromRGB(244, 226, 190)
local SOFFIT = Color3.fromRGB(204, 174, 132)
local BORDER = Color3.fromRGB(214, 186, 120)
local IRON = Color3.fromRGB(46, 46, 50)
local GLASS = Color3.fromRGB(255, 196, 92)
local TILE = Color3.fromRGB(206, 78, 58)
local TILE_DARK = Color3.fromRGB(170, 58, 44)
local GOLD = Color3.fromRGB(240, 178, 40)
local GREEN = Color3.fromRGB(30, 64, 48)
local CREAM = Color3.fromRGB(246, 232, 204)
local PLINTH = Color3.fromRGB(168, 166, 160)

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

local function between(parent, name, a, b, w, d, color, material)
	-- a beam from point a to point b (w across, d deep), for braces and rake boards
	local len = (b - a).Magnitude
	return part(parent, name, Vector3.new(w, len, d), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), color, material)
end

-- an iron wall lantern; `out` is the wall's outward direction (unit, horizontal). Outdoor ones are NightOnly (lit by
-- LobbyNightLights after dark); the tunnel's stay lit all day, the passage being dim inside.
local function lantern(parent, wallPoint, out, nightOnly)
	local l = model(parent, "Wall lantern")
	local base = CFrame.lookAt(wallPoint, wallPoint + out)
	local function at(dx, dy, dz)
		-- dz: distance out from the wall
		return base * CFrame.new(dx, dy, -dz)
	end
	part(l, "Wall plate", Vector3.new(0.6, 1.3, 0.15), at(0, 1.8, 0.07), IRON, Enum.Material.Metal)
	part(l, "Bracket arm", Vector3.new(0.18, 0.18, 1.1), at(0, 2.15, 0.6), IRON, Enum.Material.Metal)
	part(l, "Bracket curl", Vector3.new(0.16, 0.7, 0.16), at(0, 1.85, 1.1), IRON, Enum.Material.Metal)
	part(l, "Lantern cap", Vector3.new(1.35, 0.35, 1.35), at(0, 1.15, 1.1), IRON, Enum.Material.Metal)
	part(l, "Lantern roof", Vector3.new(0.9, 0.35, 0.9), at(0, 1.45, 1.1), IRON, Enum.Material.Metal)
	-- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
	local glass = part(l, "Lantern glass", Vector3.new(0.95, 1.5, 0.95), at(0, 0.2, 1.1), GLASS, Enum.Material.SmoothPlastic)
	glass:SetAttribute("NightGlow", true)
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		part(l, "Lantern frame", Vector3.new(0.14, 1.55, 0.14), at(c[1] * 0.5, 0.2, 1.1 + c[2] * 0.5), IRON, Enum.Material.Metal)
	end
	part(l, "Lantern base", Vector3.new(1.2, 0.3, 1.2), at(0, -0.65, 1.1), IRON, Enum.Material.Metal)
	part(l, "Lantern drop", Vector3.new(0.5, 0.3, 0.5), at(0, -0.9, 1.1), IRON, Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = GLASS
	light.Brightness = nightOnly and 1.0 or 0.55 -- the tunnel's daytime lanterns: a soft warm fill, not a wash
	light.Range = nightOnly and 14 or 11
	if nightOnly then
		light:SetAttribute("NightOnly", true)
	end
	light.Parent = glass
	return l
end

----------------------------------------------------------------------------------------------------------------------
-- the tunnel
local function tunnel(parent)
	local m = model(parent, "Tunnel")
	local len = Z_IN - Z_OUT
	local zc = (Z_IN + Z_OUT) / 2
	-- plank ceiling, boards running the length of the tunnel
	local n = 20
	local w = WALL_X * 2 / n
	for i = 0, n - 1 do
		local x = -WALL_X + w * (i + 0.5)
		local p = part(m, "Ceiling plank", Vector3.new(w - 0.05, 0.35, len + 0.2), CFrame.new(CX + x, CEIL_Y + 0.175, zc), i % 2 == 0 and CEIL_A or CEIL_B, Enum.Material.Wood)
		p.CanCollide = true
	end
	-- a backing board over the planks so no light leaks through the seams
	part(m, "Ceiling backing", Vector3.new(WALL_X * 2 + 0.6, 0.2, len + 0.2), CFrame.new(CX, CEIL_Y + 0.45, zc), WOOD_DARK).CanCollide = true
	-- three crossbeams, each seated on a post and a corbel at both walls
	for _, z in { -40.0, -47.3, -54.6 } do
		part(m, "Crossbeam", Vector3.new(WALL_X * 2, 1.3, 1.4), CFrame.new(CX, CEIL_Y - 0.65, z), WOOD_DARK, Enum.Material.Wood).CanCollide = true
		for _, s in { -1, 1 } do
			local bottom = 12.6
			local top = CEIL_Y - 1.3
			part(m, "Beam post", Vector3.new(0.9, top - bottom, 1.1), CFrame.new(CX + s * (WALL_X - 0.45), (top + bottom) / 2, z), WOOD, Enum.Material.Wood).CanCollide = true
			part(m, "Beam corbel", Vector3.new(1.7, 0.8, 1.3), CFrame.new(CX + s * (WALL_X - 0.85), top - 0.4, z), WOOD_DARK, Enum.Material.Wood)
			part(m, "Post foot", Vector3.new(1.1, 0.5, 1.3), CFrame.new(CX + s * (WALL_X - 0.55), bottom + 0.25, z), WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- low cream stone band along both walls, with a capping course
	for _, s in { -1, 1 } do
		part(m, "Stone band", Vector3.new(0.3, 2.4, len - 0.2), CFrame.new(CX + s * (WALL_X - 0.15), FLOOR + 1.2, zc), STONE_LIGHT).CanCollide = true
		part(m, "Band cap", Vector3.new(0.45, 0.3, len - 0.2), CFrame.new(CX + s * (WALL_X - 0.22), FLOOR + 2.5, zc), KEY)
	end
	-- four wall lanterns, between the beams
	for _, z in { -43.65, -50.95 } do
		for _, s in { -1, 1 } do
			lantern(m, Vector3.new(CX + s * WALL_X, 16.4, z), Vector3.new(-s, 0, 0), false)
		end
	end
	-- the paving border: a narrow strip each side, straight through the tunnel, then in toward the Tickets window
	local border = model(m, "Paving border")
	local function strip(a, b)
		local mid = (a + b) / 2
		local l = (b - a).Magnitude
		part(border, "Border strip", Vector3.new(0.8, 0.08, l + 0.4), CFrame.lookAt(Vector3.new(mid.X, FLOOR + 0.04, mid.Z), Vector3.new(b.X, FLOOR + 0.04, b.Z)), BORDER, Enum.Material.Slate)
	end
	for _, s in { -1, 1 } do
		local a = Vector3.new(CX + s * 7.6, 0, Z_IN + 1.2)
		local b = Vector3.new(CX + s * 7.6, 0, Z_OUT - 1.5)
		local c = Vector3.new(CX + s * 5.9, 0, -87.9)
		strip(a, b)
		strip(b, c)
	end
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- the back of the tower
local function backArch(parent)
	local m = model(parent, "Back arch")
	local face = Z_OUT -- the wall face; the passage is at higher z
	local zc = face + 0.3
	local cut = BACK_R + 0.6
	-- wall filled round the arch: courses from the spring line to above the old opening's top
	local y = BACK_SPRING
	local topY = 25.2
	while y < topY - 0.01 do
		local h = math.min(0.5, topY - y)
		local d = y - BACK_SPRING
		local inner = d < cut and math.sqrt(cut * cut - d * d) or 0
		local reach = WALL_X + 0.4
		if inner <= 0.05 then
			part(m, "Arch wall", Vector3.new(reach * 2, h, 0.6), CFrame.new(CX, y + h / 2, zc), STONE).CanCollide = true
		elseif inner < reach then
			for _, s in { -1, 1 } do
				local w = reach - inner
				part(m, "Arch wall", Vector3.new(w, h, 0.6), CFrame.new(CX + s * (inner + w / 2), y + h / 2, zc), STONE).CanCollide = true
			end
		end
		y += h
	end
	-- the arch's underside
	for i = 0, 17 do
		local a0, a1 = math.pi * i / 18, math.pi * (i + 1) / 18
		local am = (a0 + a1) / 2
		local r = BACK_R + 0.35
		local chord = 2 * (BACK_R + 0.7) * math.sin((a1 - a0) / 2) + 0.06
		part(m, "Arch soffit", Vector3.new(chord, 0.7, 1.4), CFrame.new(CX + math.cos(am) * r, BACK_SPRING + math.sin(am) * r, face + 0.7) * CFrame.Angles(0, 0, am - math.pi / 2), SOFFIT)
	end
	-- voussoirs and a raised keystone on the face, like the courtyard side
	local ring = 11
	local rOut = BACK_R + 2.0
	for i = 0, ring - 1 do
		local a0, a1 = math.pi * i / ring, math.pi * (i + 1) / ring
		local am = (a0 + a1) / 2
		local key = i == (ring - 1) / 2
		local r0 = BACK_R - 0.05
		local r1 = key and (25.0 - BACK_SPRING) or rOut
		local r = (r0 + r1) / 2
		local chord = 2 * r1 * math.sin((a1 - a0) / 2) - 0.14
		local cf = CFrame.new(CX + math.cos(am) * r, BACK_SPRING + math.sin(am) * r, face - (key and 0.3 or 0.18)) * CFrame.Angles(0, 0, am - math.pi / 2)
		if key then
			part(m, "Keystone", Vector3.new(2.2, r1 - r0, 0.6), cf, KEY)
			part(m, "Keystone top", Vector3.new(2.9, 1.1, 0.66), cf * CFrame.new(0, (r1 - r0) / 2 - 0.55, 0), KEY)
		else
			part(m, "Voussoir", Vector3.new(chord, r1 - r0, 0.36), cf, i % 2 == 0 and STONE_LIGHT or KEY)
		end
	end
	-- impost stones and the jambs below the spring line
	for _, s in { -1, 1 } do
		part(m, "Impost", Vector3.new(2.6, 0.5, 1.0), CFrame.new(CX + s * (BACK_R + 1.1), BACK_SPRING + 0.05, face - 0.2), STONE_LIGHT)
		part(m, "Jamb", Vector3.new(2.3, BACK_SPRING - FLOOR, 0.36), CFrame.new(CX + s * (BACK_R + 1.15), (BACK_SPRING + FLOOR) / 2, face - 0.18), STONE_LIGHT)
		part(m, "Jamb base", Vector3.new(2.7, 1.0, 0.7), CFrame.new(CX + s * (BACK_R + 1.15), FLOOR + 0.5, face - 0.35), PLINTH, Enum.Material.Slate)
	end
	return m
end

local PORCH = { halfW = 13.9, beamZ = -64.6, beamY0 = 25.0, beamY1 = 25.9, ridgeY = 31.2, front = -66.0, back = -57.8, postX = 12.3 }

local function porch(parent)
	local m = model(parent, "Porch gable")
	local P = PORCH
	local slope = (P.ridgeY - P.beamY1) / P.halfW
	local ang = math.atan(slope)
	-- posts on stone feet, tie beam
	for _, s in { -1, 1 } do
		part(m, "Porch post foot", Vector3.new(1.8, 0.9, 1.8), CFrame.new(CX + s * P.postX, FLOOR + 0.45, P.beamZ), PLINTH, Enum.Material.Slate).CanCollide = true
		part(m, "Porch post", Vector3.new(1.1, P.beamY0 - FLOOR - 0.9, 1.1), CFrame.new(CX + s * P.postX, (P.beamY0 + FLOOR + 0.9) / 2, P.beamZ), WOOD, Enum.Material.Wood).CanCollide = true
		between(m, "Porch knee brace", Vector3.new(CX + s * P.postX, P.beamY0 - 2.6, P.beamZ), Vector3.new(CX + s * (P.postX - 2.4), P.beamY0 - 0.1, P.beamZ), 0.5, 0.5, WOOD, Enum.Material.Wood)
	end
	part(m, "Porch tie beam", Vector3.new(P.halfW * 2 + 0.6, P.beamY1 - P.beamY0, 1.1), CFrame.new(CX, (P.beamY0 + P.beamY1) / 2, P.beamZ), WOOD_DARK, Enum.Material.Wood)
	-- the finished underside of the porch roof: a flat plank ceiling from the gable back to the wall, level with the
	-- bottom of the tie beam so the old roof edge above it stays hidden
	local depth = Z_OUT - P.beamZ
	local half = P.halfW + 1.1 -- out to the porch roof's overhang, so its tiles' underside never shows
	for i = 0, 15 do
		local x = -half + 0.3 + (half * 2 - 0.6) * (i + 0.5) / 16
		part(m, "Porch ceiling plank", Vector3.new((half * 2 - 0.6) / 16 - 0.05, 0.25, math.abs(depth) + 1.4), CFrame.new(CX + x, P.beamY0 + 0.125, (Z_OUT + P.front) / 2 + 0.2), i % 2 == 0 and CEIL_A or CEIL_B, Enum.Material.Wood)
	end
	part(m, "Porch ceiling backing", Vector3.new(half * 2 - 0.4, 0.15, math.abs(depth) + 1.4), CFrame.new(CX, P.beamY0 + 0.33, (Z_OUT + P.front) / 2 + 0.2), WOOD_DARK)
	-- gable triangle: timber boards, king post, diagonal braces, all on the front face of the porch
	local zg = P.front + 0.35
	local roofUnder = function(x)
		return P.ridgeY - slope * math.abs(x) - 0.35
	end
	local x = -P.halfW
	local k = 0
	while x < P.halfW - 0.01 do
		local top = roofUnder(math.max(math.abs(x), math.abs(x + 1)))
		local h = top - P.beamY1
		if h > 0.2 then
			part(m, "Gable board", Vector3.new(0.94, h, 0.3), CFrame.new(CX + x + 0.5, P.beamY1 + h / 2, zg), k % 2 == 0 and PLANK or PLANK_2, Enum.Material.Wood)
		end
		x += 1
		k += 1
	end
	part(m, "Gable tie", Vector3.new(P.halfW * 2 + 0.6, 0.8, 0.6), CFrame.new(CX, P.beamY1 + 0.4, zg - 0.3), WOOD_DARK, Enum.Material.Wood)
	local kpTop = roofUnder(0) + 0.3
	part(m, "Gable king post", Vector3.new(1.0, kpTop - P.beamY1, 0.6), CFrame.new(CX, (kpTop + P.beamY1) / 2, zg - 0.35), WOOD, Enum.Material.Wood)
	for _, s in { -1, 1 } do
		between(m, "Gable brace", Vector3.new(CX + s * 6.8, P.beamY1 + 0.6, zg - 0.35), Vector3.new(CX + s * 0.5, P.beamY1 + 3.9, zg - 0.35), 0.7, 0.5, WOOD, Enum.Material.Wood)
		between(m, "Gable strut", Vector3.new(CX + s * 3.4, P.beamY1 + 0.6, zg - 0.35), Vector3.new(CX + s * 0.5, P.beamY1 + 2.2, zg - 0.35), 0.55, 0.45, WOOD, Enum.Material.Wood)
		-- rake board along the roof edge
		between(m, "Rake board", Vector3.new(CX + s * (P.halfW + 0.6), P.beamY1 - 0.15, P.front - 0.05), Vector3.new(CX, P.ridgeY + 0.2, P.front - 0.05), 0.9, 0.6, WOOD_DARK, Enum.Material.Wood)
	end
	part(m, "Gable bolt", Vector3.new(0.6, 0.6, 0.12), CFrame.new(CX, kpTop - 0.9, zg - 0.7) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal)
	-- roof slopes with red tile courses, a stepped tile edge, ridge cap and finial
	for _, s in { -1, 1 } do
		-- slope s: local X runs from the ridge (local -s*w/2) down to the eave (local +s*w/2)
		local w = P.halfW / math.cos(ang) + 1.0
		local depth = P.back - P.front + 0.6
		local cf = CFrame.new(CX + s * (P.halfW / 2 + 0.3), (P.ridgeY + P.beamY1) / 2 + 0.3, (P.front + P.back) / 2) * CFrame.Angles(0, 0, -s * ang)
		part(m, "Porch roof", Vector3.new(w, 0.5, depth), cf, TILE).CanCollide = true
		local d = 0.6
		while d < w - 0.5 do
			part(m, "Tile course", Vector3.new(0.4, 0.2, depth), cf * CFrame.new(-s * w / 2 + s * d, 0.3, 0), TILE_DARK)
			d += 1.25
		end
		local dd = 0.5
		local k = 0
		while dd < w - 0.3 do
			part(m, "Rake tile", Vector3.new(1.1, 0.5, 0.9), cf * CFrame.new(-s * w / 2 + s * dd, 0.4, -depth / 2 - 0.2), k % 2 == 0 and TILE or TILE_DARK)
			dd += 1.2
			k += 1
		end
	end
	part(m, "Porch ridge", Vector3.new(1.2, 0.55, P.back - P.front + 0.8), CFrame.new(CX, P.ridgeY + 0.7, (P.front + P.back) / 2), TILE)
	part(m, "Porch finial", Vector3.new(0.9, 0.9, 0.9), CFrame.new(CX, P.ridgeY + 1.2, P.front - 0.1) * CFrame.Angles(0, math.rad(45), 0), TILE)
	part(m, "Finial knob", Vector3.new(0.4, 0.4, 0.4), CFrame.new(CX, P.ridgeY + 1.8, P.front - 0.1), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
	return m
end

-- the back eave: a plank soffit from the wall to the roof edge, rafter tails and a fascia, either side of the porch
local function eave(parent)
	local m = model(parent, "Back eave")
	local z0, z1 = Z_OUT, -64.95
	for _, span in { { -2646.4, CX - PORCH.halfW - 0.3 }, { CX + PORCH.halfW + 0.3, -2553.6 } } do
		local a, b = span[1], span[2]
		local mid = (a + b) / 2
		part(m, "Eave soffit", Vector3.new(b - a, 0.25, z0 - z1), CFrame.new(mid, 24.88, (z0 + z1) / 2), CEIL_B, Enum.Material.Wood)
		part(m, "Eave fascia", Vector3.new(b - a, 0.7, 0.3), CFrame.new(mid, 24.95, z1 - 0.12), WOOD_DARK, Enum.Material.Wood)
		local x = a + 1.2
		while x < b - 0.6 do
			part(m, "Rafter tail", Vector3.new(0.45, 0.45, z0 - z1), CFrame.new(x, 24.55, (z0 + z1) / 2), WOOD, Enum.Material.Wood)
			x += 2.6
		end
	end
	-- the gap between the old opening's top and the roof, behind the porch ceiling
	part(m, "Opening head", Vector3.new(WALL_X * 2 + 0.8, 3.2, 0.6), CFrame.new(CX, 27.9, Z_OUT + 0.3), STONE).CanCollide = true
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- the waiting area: NEXT MAP board (left of the arch from the benches) and TO TRAIN sign (right)
local function label(parent, name, text, size, pos, color, font, scaled)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = scaled ~= false
	if typeof(font) == "Font" then
		t.FontFace = font
	else
		t.Font = font or Enum.Font.FredokaOne
	end
	t.Parent = parent
	return t
end

local function nextMapBoard(parent)
	local m = model(parent, "NextMapBoard")
	local W, H = 8.6, 7.0
	local x, y = CX + 20.4, 15.9
	local z = Z_OUT - 0.25
	local panel = part(m, "Board panel", Vector3.new(W, H, 0.3), CFrame.new(x, y, z), GREEN)
	panel:SetAttribute("NextMapBoard", true)
	-- chunky timber frame with gold corner plates
	for _, s in { -1, 1 } do
		part(m, "Board frame", Vector3.new(W + 1.3, 0.65, 0.55), CFrame.new(x, y + s * (H / 2 + 0.32), z - 0.12), WOOD, Enum.Material.Wood)
		part(m, "Board frame", Vector3.new(0.65, H + 1.3, 0.55), CFrame.new(x + s * (W / 2 + 0.32), y, z - 0.12), WOOD, Enum.Material.Wood)
		for _, t in { -1, 1 } do
			part(m, "Frame plate", Vector3.new(0.4, 0.4, 0.1), CFrame.new(x + s * (W / 2 + 0.32), y + t * (H / 2 + 0.32), z - 0.43), GOLD, Enum.Material.Metal)
		end
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "NextMapFace"
	g.Face = Enum.NormalId.Front -- looks out to the benches (-Z)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.2
	g.Parent = panel
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = g
	label(root, "Title", "═ NEXT MAP ═", UDim2.fromScale(0.9, 0.15), UDim2.fromScale(0.05, 0.035), CREAM, Enum.Font.FredokaOne)
	local art = Instance.new("ImageLabel")
	art.Name = "Artwork"
	art.BackgroundColor3 = Color3.fromRGB(20, 40, 30)
	art.BorderSizePixel = 0
	art.Size = UDim2.fromScale(0.82, 0.46)
	art.Position = UDim2.fromScale(0.09, 0.21)
	art.ScaleType = Enum.ScaleType.Crop
	art.Image = ""
	art.Parent = root
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(150, 110, 60)
	stroke.Thickness = 3
	stroke.Parent = art
	local fallback = label(art, "Fallback", "MAP PREVIEW\nCOMING SOON", UDim2.fromScale(0.8, 0.5), UDim2.fromScale(0.1, 0.25), CREAM, Enum.Font.FredokaOne)
	fallback.TextTransparency = 0.2
	label(root, "MapName", "SELECTING MAP", UDim2.fromScale(0.86, 0.22), UDim2.fromScale(0.07, 0.72), CREAM, Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy))
	return m
end

local function toTrainSign(parent)
	local m = model(parent, "ToTrainSign")
	local W, H = 6.6, 1.9
	local x, y = CX - 19.2, 17.0
	local z = Z_OUT - 0.22
	local panel = part(m, "Sign panel", Vector3.new(W, H, 0.25), CFrame.new(x, y, z), GREEN)
	for _, s in { -1, 1 } do
		part(m, "Sign frame", Vector3.new(W + 0.7, 0.35, 0.4), CFrame.new(x, y + s * (H / 2 + 0.17), z - 0.08), WOOD, Enum.Material.Wood)
		part(m, "Sign frame", Vector3.new(0.35, H + 0.7, 0.4), CFrame.new(x + s * (W / 2 + 0.17), y, z - 0.08), WOOD, Enum.Material.Wood)
	end
	-- the arrow points east (+X): the way to the walkway and Platform 1. Seen from the benches that is to the left.
	local ax = x + W / 2 - 0.9
	part(m, "Arrow shaft", Vector3.new(1.3, 0.28, 0.08), CFrame.new(ax - 0.2, y, z - 0.17), CREAM)
	for _, s in { -1, 1 } do
		part(m, "Arrow head", Vector3.new(0.75, 0.26, 0.08), CFrame.new(ax + 0.3, y + s * 0.2, z - 0.17) * CFrame.Angles(0, 0, math.rad(-s * 40)), CREAM)
	end
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.2
	g.Parent = panel
	-- the panel's Front faces the benches, so the GUI's left edge is the +X (arrow) end: the words go on the right
	label(g, "Text", "TO TRAIN", UDim2.fromScale(0.53, 0.7), UDim2.fromScale(0.44, 0.15), CREAM, Enum.Font.FredokaOne)
	-- a tiny train: body, cab and two wheels, between the arrow and the words
	local tx = x + W / 2 - 2.1
	part(m, "Train icon body", Vector3.new(0.75, 0.5, 0.08), CFrame.new(tx, y - 0.05, z - 0.17), CREAM)
	part(m, "Train icon cab", Vector3.new(0.35, 0.35, 0.08), CFrame.new(tx - 0.2, y + 0.35, z - 0.17), CREAM)
	for _, dx in { -0.22, 0.22 } do
		part(m, "Train icon wheel", Vector3.new(0.08, 0.26, 0.26), CFrame.new(tx + dx, y - 0.4, z - 0.17) * CFrame.Angles(0, math.rad(90), 0), CREAM, nil, Enum.PartType.Cylinder)
	end
	return m
end

-- the station's front roof slope runs on under the clock tower and dipped into the passage just below the new
-- ceiling (red tiles seen from inside only; the tower hides them from outside). They go to
-- ServerStorage.ClaudePassageRemoved, each with its OldParent.
local function clearIntrusions(lobby, fixes)
	local store = game.ServerStorage:FindFirstChild("ClaudePassageRemoved") or Instance.new("Folder")
	store.Name = "ClaudePassageRemoved"
	store.Parent = game.ServerStorage
	local moved = 0
	local box = CFrame.new(CX, (CEIL_Y + 22.5) / 2 + 0.4, (Z_IN + Z_OUT) / 2)
	-- and the old roof's lowest edge under the new porch, which dipped below the porch's tie beam and ceiling
	local porchBox = CFrame.new(CX, 24.6, (Z_OUT + PORCH.front) / 2 - 0.3)
	local found = {}
	for _, p in workspace:GetPartBoundsInBox(box, Vector3.new(WALL_X * 2 - 0.1, CEIL_Y + 0.8 - 22.5, Z_IN - Z_OUT)) do
		table.insert(found, p)
	end
	for _, p in workspace:GetPartBoundsInBox(porchBox, Vector3.new(PORCH.halfW * 2, 1.4, math.abs(PORCH.front - Z_OUT) + 0.6)) do
		table.insert(found, p)
	end
	for _, p in found do
		if p.Parent ~= store and p.Name == "Facet" and p:IsDescendantOf(lobby) and not p:IsDescendantOf(fixes) then
			p:SetAttribute("OldParent", p.Parent:GetFullName())
			p:SetAttribute("ClaudeRemoved", "Nov 21: roof tile hanging below the new passage ceiling / porch")
			p.Parent = store
			moved += 1
		end
	end
	return moved
end

function Passage.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Passage")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Passage")
	local cleared = clearIntrusions(lobby, fixes)
	tunnel(root)
	backArch(root)
	porch(root)
	eave(root)
	nextMapBoard(root)
	toTrainSign(root)
	-- two lanterns flanking the back arch, like the courtyard side
	for _, s in { -1, 1 } do
		lantern(root, Vector3.new(CX + s * 14.8, 16.6, Z_OUT), Vector3.new(0, 0, -1), true)
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 21 clock tower passage (Ronaldo's two-view concept)")
		end
	end
	return string.format("passage built: %d parts; roof tiles moved out of the passage: %d", #root:GetDescendants(), cleared)
end

return Passage
