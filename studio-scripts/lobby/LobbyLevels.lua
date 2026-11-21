-- Claude (Nov 19 2026, Ronaldo's follow-up to the lobby brief): records board, bushes and lighting.
-- Studio location: ServerStorage.LobbyLevels (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyLevels).Build()
-- * the two BEST WAVE boards by the front gate are taken away (kept in ServerStorage.ClaudeBoardsRemoved) and a big
--   potted royal topiary stands in each spot
-- * a two-sided TOP LEVELS board stands on the compass star in the middle of the courtyard; the
--   ServerScriptService.LobbyLevelBoard script fills it with the highest-level players, online or offline
-- * the lantern glass that never lit up (seat lanterns, the lanterns by the clock arch, the shop lanterns) now glows
--   and gives off light
-- * the two floodlight towers are aimed at the middle of the courtyard, and two more stand at the front corners. A
--   SpotLight reaches 60 studs at most and the towers stand 120-145 studs from the middle, so each tower also gets a
--   hidden light on its beam line, 50 studs out from the middle, so the beam really lands on the courtyard
-- * four lamp posts around the star
-- * every light added here is tagged NightOnly: StarterPlayerScripts.LobbyNightLights turns them on only when the sky
--   is dark (the lobby shows the night sky between rounds), so they don't bleach the courtyard in daylight; the
--   lantern glass still glows by day
-- * the clock arch: the wall beside the arch ring was missing (you could see the roof behind it), so plaster fills
--   it; the departure board (map + WAITING) hangs on the gable above the arch on a plaster mount, and the empty
--   gantry over the platform entrance goes to ServerStorage.ClaudeBoardsRemoved
-- New parts go in StationLobby.ClaudeLobbyFixes.Levels and are rebuilt on every run. Original parts that change keep
-- ClaudeOldCFrame / ClaudeOldMaterial attributes so they can be put back.
local Levels = {}

local FLOOR = 6.256
local STAR = Vector3.new(-2600, 6.8, 6) -- top of the compass star in the middle of the courtyard
local AIM = Vector3.new(-2600, 7, 6)
local BOARD_ROWS = 10

local COL = {
	stone = Color3.fromRGB(196, 186, 166),
	stoneDark = Color3.fromRGB(150, 140, 122),
	wood = Color3.fromRGB(101, 59, 41),
	board = Color3.fromRGB(32, 52, 48),
	gold = Color3.fromRGB(240, 196, 60),
	cream = Color3.fromRGB(255, 244, 214),
	pot = Color3.fromRGB(176, 92, 58),
	potDark = Color3.fromRGB(130, 66, 44),
	leaf = Color3.fromRGB(64, 140, 62),
	leafLight = Color3.fromRGB(92, 168, 78),
	steel = Color3.fromRGB(60, 62, 70),
	lamp = Color3.fromRGB(255, 221, 140),
}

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

local function cyl(parent, name, height, diameter, pos, color, material)
	-- an upright cylinder (Roblox cylinders run along X, so turn it on end)
	return part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

local function label(parent, name, size, pos, text, color, font, xAlign)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = font or Enum.Font.FredokaOne
	t.Text = text
	t.TextColor3 = color or COL.cream
	t.TextScaled = true
	t.TextXAlignment = xAlign or Enum.TextXAlignment.Center
	t.Parent = parent
	return t
end

----------------------------------------------------------------------------------------------------------------------
-- 1. take away the BEST WAVE boards
local function removeOldBoards(lobby)
	local store = game.ServerStorage:FindFirstChild("ClaudeBoardsRemoved") or Instance.new("Folder")
	store.Name = "ClaudeBoardsRemoved"
	store.Parent = game.ServerStorage
	local g = lobby:FindFirstChild("Spawn gate and records")
	local moved = 0
	if not g then
		return moved
	end
	for _, cx in { -2622.04, -2577.96 } do
		for _, d in g:GetChildren() do
			if d:IsA("BasePart") and d.Name == "Detail" and math.abs(d.Position.X - cx) < 7.5 and d.Position.Z > 63 and d.Position.Z < 72 and d.Position.Y < 21 then
				d:SetAttribute("OldParent", d.Parent:GetFullName())
				d:SetAttribute("ClaudeRemoved", "Nov 19: BEST WAVE board, replaced by a potted royal bush")
				d.Parent = store
				moved += 1
			end
		end
	end
	return moved
end

-- 2. a big potted royal topiary: stone plinth, terracotta urn with a gold band, a clipped ball and a crown ball
local function royalBush(parent, base)
	local m = model(parent, "Royal bush")
	local y = base.Y
	local plinth = part(m, "Bush plinth", Vector3.new(6, 1.2, 6), CFrame.new(base + Vector3.new(0, 0.6, 0)), COL.stone, Enum.Material.Concrete)
	plinth.CanCollide = true
	part(m, "Plinth trim", Vector3.new(6.3, 0.3, 6.3), CFrame.new(base + Vector3.new(0, 1.2, 0)), COL.stoneDark, Enum.Material.Concrete)
	cyl(m, "Urn foot", 0.9, 3.4, Vector3.new(base.X, y + 1.8, base.Z), COL.potDark, Enum.Material.Slate)
	cyl(m, "Urn body", 3.4, 5, Vector3.new(base.X, y + 3.9, base.Z), COL.pot, Enum.Material.Slate).CanCollide = true
	cyl(m, "Urn band", 0.4, 5.15, Vector3.new(base.X, y + 3.6, base.Z), COL.gold, Enum.Material.Metal)
	cyl(m, "Urn rim", 0.7, 5.8, Vector3.new(base.X, y + 5.85, base.Z), COL.potDark, Enum.Material.Slate)
	cyl(m, "Soil", 0.2, 5.2, Vector3.new(base.X, y + 6.15, base.Z), Color3.fromRGB(70, 48, 32), Enum.Material.Ground)
	part(m, "Bush stem", Vector3.new(0.7, 2.2, 0.7), CFrame.new(base + Vector3.new(0, 7.2, 0)), COL.wood, Enum.Material.Wood)
	part(m, "Bush ball", Vector3.new(7.4, 7.4, 7.4), CFrame.new(base + Vector3.new(0, 11.3, 0)), COL.leaf, Enum.Material.Grass, Enum.PartType.Ball)
	-- a few bumps so it reads as a clipped bush, not a plain ball
	for i = 0, 5 do
		local a = math.rad(i * 60 + 15)
		part(m, "Bush tuft", Vector3.new(2.6, 2.6, 2.6), CFrame.new(base + Vector3.new(math.cos(a) * 3, 11.3 + (i % 2 == 0 and 1 or -1.2), math.sin(a) * 3)), COL.leafLight, Enum.Material.Grass, Enum.PartType.Ball)
	end
	part(m, "Bush neck", Vector3.new(0.5, 1.6, 0.5), CFrame.new(base + Vector3.new(0, 15.4, 0)), COL.wood, Enum.Material.Wood)
	part(m, "Bush crown", Vector3.new(3.8, 3.8, 3.8), CFrame.new(base + Vector3.new(0, 17.6, 0)), COL.leaf, Enum.Material.Grass, Enum.PartType.Ball)
	part(m, "Crown finial", Vector3.new(0.6, 0.6, 0.6), CFrame.new(base + Vector3.new(0, 19.7, 0)), COL.gold, Enum.Material.Metal, Enum.PartType.Ball)
	return m
end

-- 3. the two-sided TOP LEVELS board on the star
local function boardFace(panel, face)
	local g = Instance.new("SurfaceGui")
	g.Name = "LevelBoard_" .. face.Name
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.15
	g.Brightness = 1.3
	g.Parent = panel
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = g
	label(root, "Title", UDim2.new(0.9, 0, 0.11, 0), UDim2.fromScale(0.05, 0.03), "TOP LEVELS", COL.gold)
	label(root, "Subtitle", UDim2.new(0.9, 0, 0.05, 0), UDim2.fromScale(0.05, 0.145), "highest-level players of all time", COL.cream, Enum.Font.GothamMedium)
	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Size = UDim2.fromScale(0.88, 0.74)
	rows.Position = UDim2.fromScale(0.06, 0.22)
	rows.Parent = root
	for i = 1, BOARD_ROWS do
		local r = Instance.new("Frame")
		r.Name = "Row" .. i
		r.BackgroundColor3 = Color3.new(1, 1, 1)
		r.BackgroundTransparency = i % 2 == 1 and 0.93 or 1
		r.BorderSizePixel = 0
		r.Size = UDim2.new(1, 0, 1 / BOARD_ROWS, -2)
		r.Position = UDim2.fromScale(0, (i - 1) / BOARD_ROWS)
		r.Parent = rows
		local top = i <= 3
		local rankColor = i == 1 and COL.gold or i == 2 and Color3.fromRGB(214, 220, 228) or i == 3 and Color3.fromRGB(214, 146, 92) or COL.cream
		label(r, "Rank", UDim2.fromScale(0.1, 0.86), UDim2.fromScale(0, 0.07), "#" .. i, rankColor)
		label(r, "PlayerName", UDim2.fromScale(0.62, 0.8), UDim2.fromScale(0.13, 0.1), "—", top and rankColor or COL.cream, Enum.Font.FredokaOne, Enum.TextXAlignment.Left)
		label(r, "LevelText", UDim2.fromScale(0.24, 0.8), UDim2.fromScale(0.76, 0.1), "", COL.gold, Enum.Font.FredokaOne, Enum.TextXAlignment.Right)
	end
	return g
end

local function levelBoard(parent)
	local m = model(parent, "LevelBoard")
	local c = STAR
	local W, H = 20, 11.5
	-- kept low: from the spawn you look over it at the departure board on the clock arch
	local bottom = c.Y + 1.4
	local mid = bottom + H / 2
	-- stone base on the star: a low plinth, two posts, the board between them
	part(m, "Board plinth", Vector3.new(W + 3, 1, 3.6), CFrame.new(c + Vector3.new(0, 0.5, 0)), COL.stone, Enum.Material.Concrete).CanCollide = true
	part(m, "Plinth trim", Vector3.new(W + 3.3, 0.3, 3.9), CFrame.new(c + Vector3.new(0, 1, 0)), COL.stoneDark, Enum.Material.Concrete)
	for _, sx in { -1, 1 } do
		local post = part(m, "Board post", Vector3.new(1.3, H + 1.4, 1.3), CFrame.new(c.X + sx * (W / 2 + 0.65), c.Y + 1 + (H + 1.4) / 2, c.Z), COL.wood, Enum.Material.Wood)
		post.CanCollide = true
		part(m, "Post cap", Vector3.new(1.7, 0.5, 1.7), CFrame.new(c.X + sx * (W / 2 + 0.65), c.Y + 1 + H + 1.65, c.Z), COL.gold, Enum.Material.Metal)
		part(m, "Post ball", Vector3.new(0.9, 0.9, 0.9), CFrame.new(c.X + sx * (W / 2 + 0.65), c.Y + 1 + H + 2.3, c.Z), COL.gold, Enum.Material.Metal, Enum.PartType.Ball)
	end
	local panel = part(m, "Board panel", Vector3.new(W, H, 0.6), CFrame.new(c.X, mid, c.Z), COL.board)
	panel.CanCollide = true
	for _, s in { -1, 1 } do
		part(m, "Gold rim", Vector3.new(W, 0.35, 0.8), CFrame.new(c.X, mid + s * (H / 2 + 0.1), c.Z), COL.gold, Enum.Material.Metal)
	end
	-- a low wooden crest on top
	part(m, "Crest", Vector3.new(6, 0.8, 0.7), CFrame.new(c.X, bottom + H + 0.5, c.Z), COL.wood, Enum.Material.Wood)
	boardFace(panel, Enum.NormalId.Front)
	boardFace(panel, Enum.NormalId.Back)
	panel:SetAttribute("LevelBoard", true)
	-- a soft light so the board reads at night
	for _, dz in { -3, 3 } do
		local glow = part(m, "Board light", Vector3.new(0.6, 0.3, 0.6), CFrame.new(c.X, bottom + H + 0.2, c.Z + dz), COL.steel, Enum.Material.Metal)
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = 100
		l.Brightness = 1.4
		l.Range = 16
		l.Color = COL.lamp
		l:SetAttribute("NightOnly", true)
		l.Parent = glow
		part(m, "Lamp arm", Vector3.new(0.25, 0.25, math.abs(dz)), CFrame.new(c.X, bottom + H + 0.4, c.Z + dz / 2), COL.steel, Enum.Material.Metal)
	end
	return m
end

-- 4. lanterns that never lit up
local function lightLanterns(lobby)
	local n = 0
	for _, d in lobby:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(lobby.ClaudeLobbyFixes) then
			local c = d.Color
			local isGlass = math.abs(c.R * 255 - 255) < 1.5 and math.abs(c.G * 255 - 221) < 1.5 and math.abs(c.B * 255 - 120) < 1.5
				and math.abs(d.Size.X - 1.6) < 0.1 and math.abs(d.Size.Y - 2.6) < 0.1
			if isGlass or d:GetAttribute("ClaudeOldMaterial") ~= nil then
				if d:GetAttribute("ClaudeOldMaterial") == nil then
					d:SetAttribute("ClaudeOldMaterial", d.Material.Name)
				end
				-- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
				d.Material = Enum.Material.SmoothPlastic
				d:SetAttribute("NightGlow", true)
				d.Color = Color3.fromRGB(255, 206, 120)
				local l = d:FindFirstChild("ClaudeLanternLight") or Instance.new("PointLight")
				l.Name = "ClaudeLanternLight"
				l.Brightness = 1.0
				l.Range = 18
				l.Color = COL.lamp
				l.Shadows = false
				l:SetAttribute("NightOnly", true)
				l.Parent = d
				d:SetAttribute("ClaudeFixed", "Nov 19: lantern lit (Neon + PointLight)")
				n += 1
			end
		end
	end
	return n
end

-- 5. floodlights: aim every head at the middle, brighter lenses, a hidden light on each beam line
local function aim(p, target)
	if p:GetAttribute("ClaudeOldCFrame") == nil then
		p:SetAttribute("ClaudeOldCFrame", p.CFrame)
	end
	-- the lens is a flat face; its Front face (look vector) points where the light goes
	p.CFrame = CFrame.lookAt(p.Position, target)
end

local function beamRig(parent, from)
	local dir = (from - AIM).Unit
	local at = AIM + dir * 50
	local rig = part(parent, "Floodlight beam (hidden)", Vector3.new(1, 1, 1), CFrame.lookAt(at, AIM), COL.steel)
	rig.Transparency = 1
	rig.CastShadow = false
	rig.CanQuery = false
	rig.CanTouch = false
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Front
	l.Angle = 75
	l.Brightness = 1.0
	l.Range = 60
	l.Color = Color3.fromRGB(255, 246, 228)
	l.Shadows = true
	l:SetAttribute("NightOnly", true) -- LobbyNightLights switches these on only when the sky is dark
	l.Parent = rig
	return rig
end

local function newTower(parent, towers, base)
	-- copy the west tower (the one standing at x -2708) and stand it on the ground at `base`
	local src = {}
	for _, c in towers:GetChildren() do
		if c:IsA("BasePart") and c.Position.X < -2650 and c:GetAttribute("ClaudeTowerCopy") == nil then
			table.insert(src, c)
		end
	end
	local m = model(parent, "Front floodlight tower")
	-- Claude (Nov 21): the source tower's centre is the middle of its legs (LobbyRangeExpand moved it north)
	local ax, az, nl = 0, 0, 0
	for _, c in src do
		if c.Name == "SteelTowerLeg" then
			local p = (c:GetAttribute("ClaudeOldCFrame") or c.CFrame).Position
			ax += p.X
			az += p.Z
			nl += 1
		end
	end
	local anchor = nl > 0 and Vector3.new(ax / nl, 6.7, az / nl) or Vector3.new(-2708, 6.7, -72)
	local offset = Vector3.new(base.X - anchor.X, base.Y - anchor.Y, base.Z - anchor.Z)
	for _, c in src do
		local k = c:Clone()
		k:SetAttribute("ClaudeOldCFrame", nil)
		k.CFrame = (c:GetAttribute("ClaudeOldCFrame") or c.CFrame) + offset
		k.Parent = m
	end
	part(m, "Tower footing", Vector3.new(7, 0.6, 7), CFrame.new(base.X, base.Y + 0.3, base.Z), COL.stone, Enum.Material.Concrete)
	return m
end

local function lighting(root, lobby)
	local towers = lobby:FindFirstChild("09_FloodlightTowers")
	local out = { aimed = 0, rigs = 0 }
	local rigs = model(root, "Floodlight beams")
	local heads = {}
	if towers then
		for _, c in towers:GetChildren() do
			if c:IsA("BasePart") and (c.Name == "FloodlightLens" or c.Name == "FloodlightHousing") then
				table.insert(heads, c)
			end
		end
	end
	-- two new towers at the front corners, on the lawn outside the curb, clear of the track
	local extra = model(root, "Front towers")
	for _, xz in { Vector2.new(-2676, 76), Vector2.new(-2550, 77) } do
		local hit = workspace:Raycast(Vector3.new(xz.X, 80, xz.Y), Vector3.new(0, -100, 0))
		local y = hit and hit.Position.Y or FLOOR
		local t = newTower(extra, towers, Vector3.new(xz.X, y, xz.Y))
		for _, c in t:GetChildren() do
			if c.Name == "FloodlightLens" or c.Name == "FloodlightHousing" then
				table.insert(heads, c)
			end
		end
	end
	local towerTops = {}
	for _, h in heads do
		-- housings sit just behind their lens; aim both at the middle so they stay together
		aim(h, AIM)
		out.aimed += 1
		local s = h:FindFirstChildOfClass("SpotLight")
		if s then
			s.Brightness = 1.2
			s.Angle = 70
			s.Range = 60
			s.Color = Color3.fromRGB(255, 246, 228)
			s:SetAttribute("NightOnly", true)
		end
		if h.Name == "FloodlightLens" then
			local near = false
			for _, p in towerTops do
				if (p - h.Position).Magnitude < 15 then
					near = true
				end
			end
			if not near then
				table.insert(towerTops, h.Position)
			end
		end
	end
	-- Claude (Nov 21, Ronaldo: "the tower lights aren't facing the lobby"): each housing was turned in place, which left
	-- its lens poking out of the housing's side; seat every lens square on the front face of its own housing
	for _, lens in heads do
		if lens.Name == "FloodlightLens" then
			local best, bd = nil, 2.5
			local lo = lens:GetAttribute("ClaudeOldCFrame")
			for _, h in heads do
				if h.Name == "FloodlightHousing" then
					local ho = h:GetAttribute("ClaudeOldCFrame")
					local d = ((ho and ho.Position or h.Position) - (lo and lo.Position or lens.Position)).Magnitude
					if d < bd then
						best, bd = h, d
					end
				end
			end
			if best then
				lens.CFrame = best.CFrame * CFrame.new(0, 0, -(best.Size.Z + lens.Size.Z) / 2 + 0.02)
			end
		end
	end
	for _, p in towerTops do
		beamRig(rigs, p)
		out.rigs += 1
	end
	-- four lamp posts round the star
	local posts = model(root, "Star lamps")
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local p = Vector3.new(AIM.X + math.cos(a) * 27, FLOOR, AIM.Z + math.sin(a) * 27)
		local lp = model(posts, "LampPost")
		part(lp, "Lamp footing", Vector3.new(1.6, 0.5, 1.6), CFrame.new(p + Vector3.new(0, 0.25, 0)), COL.stone, Enum.Material.Concrete)
		local pole = part(lp, "Lamp pole", Vector3.new(0.5, 10, 0.5), CFrame.new(p + Vector3.new(0, 5.4, 0)), COL.steel, Enum.Material.Metal)
		pole.CanCollide = true
		part(lp, "Lamp cage", Vector3.new(1.6, 0.4, 1.6), CFrame.new(p + Vector3.new(0, 10.6, 0)), COL.steel, Enum.Material.Metal)
		local glass = part(lp, "Lamp", Vector3.new(1.2, 1.8, 1.2), CFrame.new(p + Vector3.new(0, 11.7, 0)), Color3.fromRGB(255, 206, 120), Enum.Material.SmoothPlastic)
		glass:SetAttribute("NightGlow", true) -- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
		part(lp, "Lamp hood", Vector3.new(1.9, 0.5, 1.9), CFrame.new(p + Vector3.new(0, 12.85, 0)), COL.steel, Enum.Material.Metal)
		local l = Instance.new("PointLight")
		l.Brightness = 1.1
		l.Range = 20
		l.Color = COL.lamp
		l:SetAttribute("NightOnly", true)
		l.Parent = glass
	end
	return out
end

-- 6. the clock arch: close the open gaps beside the arch and hang the departure board on the gable above it
local ARCH = { x = -2600, z = -33.3, pillarIn = 11.8, spring = 15, radius = 10, side = 9.75, top = 27.15 }

local function archInfill(parent)
	-- the pillars' inner faces are 11.8 studs either side of the middle; between them and the arch ring the wall was
	-- missing, so you could see the roof behind. Plaster strips fill that, stopping just inside the arch ring so the
	-- opening stays clear (the ring hides the strip ends)
	local m = model(parent, "Arch infill")
	local color = Color3.fromRGB(221, 189, 145)
	local y = 6.3
	while y < ARCH.top - 0.01 do
		local h = math.min(0.5, ARCH.top - y)
		local cut
		if y <= ARCH.spring then
			cut = ARCH.side
		else
			local d = y - ARCH.spring
			cut = d < ARCH.radius and math.sqrt(ARCH.radius ^ 2 - d ^ 2) or 0
		end
		if cut <= 0.05 then
			part(m, "Arch infill", Vector3.new(ARCH.pillarIn * 2, h, 0.5), CFrame.new(ARCH.x, y + h / 2, ARCH.z), color)
		else
			for _, s in { -1, 1 } do
				local w = ARCH.pillarIn - cut
				part(m, "Arch infill", Vector3.new(w, h, 0.5), CFrame.new(ARCH.x + s * (cut + w / 2), y + h / 2, ARCH.z), color)
			end
		end
		y += h
	end
	return m
end

local function departureBoard(parent, lobby)
	local db = lobby:FindFirstChild("DepartureBoard", true)
	if not db or not db:IsA("BasePart") then
		return false
	end
	local gui = db:FindFirstChild("SignFace")
	if db:GetAttribute("ClaudeOldSize") == nil then
		db:SetAttribute("ClaudeOldSize", db.Size)
	end
	if gui and db:GetAttribute("ClaudeOldPixelsPerStud") == nil then
		db:SetAttribute("ClaudeOldPixelsPerStud", gui.PixelsPerStud)
	end
	local oldW = db:GetAttribute("ClaudeOldSize").X
	local W = 15.6
	local H = W * db:GetAttribute("ClaudeOldSize").Y / oldW
	local bottom = 26.2
	local zFront = -28.0
	db.Size = Vector3.new(W, H, 0.6)
	-- yaw 180: the sign face (Front) looks out at the courtyard
	db.CFrame = CFrame.new(ARCH.x, bottom + H / 2, zFront) * CFrame.Angles(0, math.pi, 0)
	if gui then
		-- same pixel canvas as before, so the live text and the map picture lay out exactly as they did
		gui.PixelsPerStud = db:GetAttribute("ClaudeOldPixelsPerStud") * W / oldW
	end
	db:SetAttribute("ClaudeFixed", "Nov 19: hung on the clock arch gable, facing the courtyard")
	local m = model(parent, "Arch departure board")
	local wood = COL.wood
	-- a wooden frame round the board, and a plaster mount behind its lower half (the header is set back 5 studs)
	for _, s in { -1, 1 } do
		part(m, "Board frame", Vector3.new(W + 1, 0.5, 0.8), CFrame.new(ARCH.x, bottom + H / 2 + s * (H / 2 + 0.25), zFront - 0.05), wood, Enum.Material.Wood)
		part(m, "Board frame", Vector3.new(0.5, H + 1, 0.8), CFrame.new(ARCH.x + s * (W / 2 + 0.25), bottom + H / 2, zFront - 0.05), wood, Enum.Material.Wood)
	end
	local mountTop = 29.85
	local mountBack = -33.04
	local mountFront = zFront - 0.3
	part(m, "Board mount", Vector3.new(W + 1, mountTop - (bottom - 0.5), mountFront - mountBack), CFrame.new(ARCH.x, (mountTop + bottom - 0.5) / 2, (mountFront + mountBack) / 2), Color3.fromRGB(221, 189, 145))
	part(m, "Mount ledge", Vector3.new(W + 1.6, 0.4, mountFront - mountBack + 0.6), CFrame.new(ARCH.x, bottom - 0.7, (mountFront + mountBack) / 2 + 0.3), COL.stoneDark, Enum.Material.Concrete)
	-- two small lamps over the board for the night
	for _, s in { -1, 1 } do
		local x = ARCH.x + s * (W / 2 - 1.5)
		part(m, "Board lamp arm", Vector3.new(0.25, 0.25, 1.6), CFrame.new(x, bottom + H + 0.9, zFront + 0.6), COL.steel, Enum.Material.Metal)
		local head = part(m, "Board lamp", Vector3.new(0.9, 0.4, 0.6), CFrame.new(x, bottom + H + 0.9, zFront + 1.4), COL.steel, Enum.Material.Metal)
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = 90
		l.Brightness = 1.2
		l.Range = 14
		l.Color = COL.lamp
		l:SetAttribute("NightOnly", true)
		l.Parent = head
	end
	-- the gantry that held the board over the platform entrance is empty now: put it away
	local store = game.ServerStorage:FindFirstChild("ClaudeBoardsRemoved")
	local boards = lobby.ClaudeLobbyFixes:FindFirstChild("Boards")
	if boards then
		for _, c in boards:GetChildren() do
			if c.Name:find("^Gantry") then
				c:SetAttribute("OldParent", c.Parent:GetFullName())
				c.Parent = store
			end
		end
	end
	local stand = lobby:FindFirstChild("Board stand")
	if stand then
		stand:SetAttribute("OldParent", stand.Parent:GetFullName())
		stand:SetAttribute("ClaudeRemoved", "Nov 19: the departure board moved to the clock arch; these posts held it")
		stand.Parent = store
	end
	return true
end

function Levels.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Levels")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Levels")
	local removed = removeOldBoards(lobby)
	local bushes = model(root, "Royal bushes")
	for _, x in { -2622.04, -2577.96 } do
		royalBush(bushes, Vector3.new(x, FLOOR, 68.3))
	end
	levelBoard(root)
	local lit = lightLanterns(lobby)
	local l = lighting(root, lobby)
	archInfill(root)
	local moved = departureBoard(root, lobby)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby follow-up: level board, royal bushes, lighting")
		end
	end
	return string.format("board parts moved: %d; lanterns lit: %d; floodlight heads aimed: %d; beam lights: %d; departure board on the arch: %s", removed, lit, l.aimed, l.rigs, tostring(moved))
end

return Levels
