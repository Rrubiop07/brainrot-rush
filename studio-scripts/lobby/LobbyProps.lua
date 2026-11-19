-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 7): wayfinding and small props, blocky like the rest of the lobby.
-- Studio location: ServerStorage.LobbyProps (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyProps).Build()
-- * a luggage trolley with cases on the platform, and stacked travel trunks by the station wall
-- * a signpost just inside the front gate pointing to the platform, the classes shop, the shooting range and the
--   ticket office (through the clock tower arch)
-- * a barrel and a crate against the range fence, beside the range path
-- (the range's own tool bench and spare target boards are built by LobbyRange)
-- New parts go in StationLobby.ClaudeLobbyFixes.Props and are rebuilt on every run.
local Props = {}

local FLOOR = 6.256
local DECK = 7.744

local COL = {
	wood = Color3.fromRGB(136, 81, 45),
	woodDark = Color3.fromRGB(101, 59, 41),
	plank = Color3.fromRGB(166, 105, 60),
	steel = Color3.fromRGB(60, 62, 70),
	brass = Color3.fromRGB(214, 170, 80),
	trunk = Color3.fromRGB(122, 64, 44),
	trunk2 = Color3.fromRGB(58, 86, 110),
	case = Color3.fromRGB(176, 60, 52),
	case2 = Color3.fromRGB(70, 120, 90),
	strap = Color3.fromRGB(70, 46, 30),
	board = Color3.fromRGB(32, 52, 48),
	text = Color3.fromRGB(255, 244, 214),
	gold = Color3.fromRGB(240, 196, 60),
	barrel = Color3.fromRGB(150, 96, 56),
	crate = Color3.fromRGB(176, 124, 72),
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

local function text(p, face, s, color)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 45
	g.LightInfluence = 0.3
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -12, 1, -6)
	t.Position = UDim2.fromOffset(6, 3)
	t.Font = Enum.Font.FredokaOne
	t.Text = s
	t.TextColor3 = color or COL.text
	t.TextScaled = true
	t.Parent = g
end

-- a travel trunk: body, lid band, brass corners, two straps
local function trunk(parent, cf, size, color)
	local m = model(parent, "Trunk")
	part(m, "Trunk body", size, cf * CFrame.new(0, size.Y / 2, 0), color, Enum.Material.Wood)
	part(m, "Lid band", Vector3.new(size.X + 0.06, 0.25, size.Z + 0.06), cf * CFrame.new(0, size.Y * 0.72, 0), COL.strap)
	for _, sx in { -1, 1 } do
		part(m, "Strap", Vector3.new(0.35, size.Y + 0.08, size.Z + 0.08), cf * CFrame.new(sx * size.X * 0.28, size.Y / 2, 0), COL.strap)
		for _, sz in { -1, 1 } do
			part(m, "Brass corner", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(sx * (size.X / 2 - 0.15), size.Y - 0.15, sz * (size.Z / 2 - 0.15)), COL.brass, Enum.Material.Metal)
		end
	end
	part(m, "Handle", Vector3.new(0.9, 0.2, 0.25), cf * CFrame.new(0, size.Y + 0.1, 0), COL.strap)
	return m
end

local function suitcase(parent, cf, color)
	local m = model(parent, "Suitcase")
	part(m, "Case", Vector3.new(2.4, 0.9, 1.6), cf * CFrame.new(0, 0.45, 0), color)
	part(m, "Case rim", Vector3.new(2.45, 0.15, 1.65), cf * CFrame.new(0, 0.5, 0), COL.strap)
	part(m, "Case handle", Vector3.new(0.8, 0.25, 0.2), cf * CFrame.new(0, 0.45, -0.88), COL.strap)
	return m
end

local function trolley(parent, cf)
	-- a platform luggage trolley: deck on four small wheels, a push frame at one end, loaded with cases
	local m = model(parent, "Luggage trolley")
	part(m, "Trolley deck", Vector3.new(3, 0.3, 5.4), cf * CFrame.new(0, 1.15, 0), COL.plank, Enum.Material.Wood)
	part(m, "Trolley frame", Vector3.new(3.1, 0.25, 5.5), cf * CFrame.new(0, 0.9, 0), COL.steel, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "Trolley wheel", Vector3.new(0.3, 0.9, 0.9), cf * CFrame.new(sx * 1.25, 0.45, sz * 2.1), COL.steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		part(m, "Push bar upright", Vector3.new(0.2, 3.2, 0.2), cf * CFrame.new(sx * 1.35, 2.7, 2.6), COL.steel, Enum.Material.Metal)
	end
	part(m, "Push bar", Vector3.new(2.9, 0.22, 0.22), cf * CFrame.new(0, 4.2, 2.6), COL.steel, Enum.Material.Metal)
	suitcase(m, cf * CFrame.new(0, 1.3, -1.2), COL.case)
	suitcase(m, cf * CFrame.new(0.1, 2.2, -1.1) * CFrame.Angles(0, math.rad(8), 0), COL.case2)
	trunk(m, cf * CFrame.new(0, 1.3, 1.1), Vector3.new(2.6, 1.4, 1.7), COL.trunk2)
	return m
end

local function signpost(parent, base, arrows)
	-- base: ground point; arrows: { text, dir } where dir is the world direction the board points
	local m = model(parent, "Signpost")
	part(m, "Sign footing", Vector3.new(1.8, 0.5, 1.8), CFrame.new(base + Vector3.new(0, 0.25, 0)), Color3.fromRGB(196, 186, 166), Enum.Material.Concrete)
	part(m, "Sign post", Vector3.new(0.6, 10, 0.6), CFrame.new(base + Vector3.new(0, 5, 0)), COL.woodDark, Enum.Material.Wood)
	part(m, "Post cap", Vector3.new(0.9, 0.4, 0.9), CFrame.new(base + Vector3.new(0, 10.2, 0)), COL.gold)
	for i, a in arrows do
		local y = 9.2 - (i - 1) * 1.45
		local dir = Vector3.new(a.dir.X, 0, a.dir.Z).Unit
		-- each board hangs off the post toward where it points; it reads from the side facing the spawn
		local len = 6.2
		local centre = base + Vector3.new(0, y, 0) + dir * (len / 2 + 0.2)
		local cf = CFrame.lookAt(centre, centre + dir) * CFrame.Angles(0, math.rad(90), 0)
		local b = part(m, "Arrow board", Vector3.new(len, 1.15, 0.25), cf, COL.board)
		part(m, "Arrow tip", Vector3.new(0.85, 0.85, 0.25), CFrame.lookAt(centre + dir * (len / 2), centre + dir * (len / 2) + dir) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(45)), COL.board)
		text(b, Enum.NormalId.Front, a.text)
		text(b, Enum.NormalId.Back, a.text)
	end
	return m
end

local function barrel(parent, cf)
	local m = model(parent, "Barrel")
	part(m, "Barrel body", Vector3.new(3, 2.2, 2.2), cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), COL.barrel, Enum.Material.Wood, Enum.PartType.Cylinder)
	for _, y in { 0.5, 2.5 } do
		part(m, "Barrel hoop", Vector3.new(0.2, 2.3, 2.3), cf * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), COL.steel, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	return m
end

local function crate(parent, cf, s)
	local m = model(parent, "Crate")
	part(m, "Crate", Vector3.new(s, s, s), cf * CFrame.new(0, s / 2, 0), COL.crate, Enum.Material.Wood)
	for _, e in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		part(m, "Crate edge", Vector3.new(0.35, s + 0.05, 0.35), cf * CFrame.new(e[1] * (s / 2 - 0.1), s / 2, e[2] * (s / 2 - 0.1)), COL.woodDark, Enum.Material.Wood)
	end
	return m
end

function Props.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Props")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Props")

	-- the platform: trolley near the entrance (clear of the steps and the boarding spot), trunks by the station wall
	local platform = model(root, "Platform luggage")
	trolley(platform, CFrame.new(-2548.5, DECK, 19.5) * CFrame.Angles(0, math.rad(-8), 0))
	trunk(platform, CFrame.new(-2550.2, DECK, -38.5) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(3.4, 1.9, 2.1), COL.trunk)
	trunk(platform, CFrame.new(-2550.1, DECK + 1.9, -38.4) * CFrame.Angles(0, math.rad(84), 0), Vector3.new(2.8, 1.5, 1.8), COL.trunk2)
	trunk(platform, CFrame.new(-2550.3, DECK, -42.4) * CFrame.Angles(0, math.rad(95), 0), Vector3.new(2.6, 1.3, 1.7), COL.case)
	suitcase(platform, CFrame.new(-2548, DECK, -40.8) * CFrame.Angles(0, math.rad(20), 0), COL.case2)

	-- the signpost inside the front gate, read from the spawn (the spawn faces north, so east is to the right)
	signpost(root, Vector3.new(-2589.5, FLOOR, 51), {
		{ text = "TICKETS & CLOCK TOWER", dir = Vector3.new(0, 0, -1) },
		{ text = "PLATFORM 1", dir = Vector3.new(1, 0, -0.35) },
		{ text = "CLASSES & UPGRADES", dir = Vector3.new(-1, 0, -0.25) },
		{ text = "SHOOTING RANGE", dir = Vector3.new(-0.8, 0, -1) },
	})

	-- edge props by the range path
	local edge = model(root, "Range path props")
	barrel(edge, CFrame.new(-2659.6, FLOOR, -28.6))
	crate(edge, CFrame.new(-2659.4, FLOOR, -32.4) * CFrame.Angles(0, math.rad(10), 0), 2.6)
	crate(edge, CFrame.new(-2659.6, FLOOR + 2.6, -32.2) * CFrame.Angles(0, math.rad(-6), 0), 1.8)

	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 7: wayfinding props")
		end
	end
	return string.format("props placed: %d parts", #root:GetDescendants())
end

return Props
