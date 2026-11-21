-- Claude (Nov 21 2026, Ronaldo's REGULAR / MEDIC / TRAPPER counter picture + shop-front brief): the Classes &
-- Upgrades hut reads like a shop you browse from the walkway.
-- Studio location: ServerStorage.LobbyShopFront (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyShopFront).Build()
-- * the three counters become display counters: a dark display plate with a blue / green / gold trim and bolts, and
--   on it the class's gear, modelled in Blender (studio-scripts/lobby/blender/shop_displays.py):
--     REGULAR - the game's own level-1 turret (ServerStorage.TurretL1Template, scaled) and a wooden barricade
--     MEDIC   - an open first-aid kit with bandage rolls and a pink and a blue vial
--     TRAPPER - two tesla coils with a spark between the balls, and a spike strip
--   and a dark green name plaque with the class colour on the front of each counter
-- * the counters are the shop's front: a short wooden railing closes the gap at the Trapper end, a closed STAFF ONLY
--   gate the gap at the Regular end, and an invisible wall runs along the counters from post to post, up into the roof
--   beam, so nobody can jump over the counter or slip round its ends
-- * a "Classes & Upgrades" prompt on each counter, used from the walkway, opens the HUD's Classes page
--   (StarterPlayerScripts.ShopCounterPrompts does the opening)
-- * the CLASSES & UPGRADES sign hung half inside the roof beam: it moves down below the beam and is a little narrower
--   so it clears the lanterns (old CFrame / Size kept in ClaudeOldCFrame / ClaudeOldSize)
-- Carlos's blocky class icons on the counters are moved to ServerStorage.ClaudeShopIconsRemoved (OldParent attribute).
-- New parts go in StationLobby.ClaudeLobbyFixes.ShopFront and are rebuilt on every run.
local Front = {}

local SS = game:GetService("ServerStorage")

local FLOOR = 7.678
local ORIGIN = Vector3.new(-2658.4, FLOOR, 15.9) -- under the middle (Medic) counter, as in LobbyShop
local U = Vector3.new(0.7071, 0, -0.7071) -- along the counters, toward the Trapper end
local N = Vector3.new(-0.7071, 0, -0.7071) -- into the shop; the walkway is on the -N side
local SECTION = 7.8
local TOP = 12.23 - FLOOR -- the counter tops
local POST_A = 13.8 -- the two front posts sit at a = +/-13.8, b = -3.24
local FRONT_B = -2.47 -- the counter tops' front edge

local rgb = Color3.fromRGB
local COL = {
	plate = rgb(52, 56, 64),
	bolt = rgb(196, 200, 206),
	plaque = rgb(26, 58, 40),
	plaqueEdge = rgb(16, 34, 24),
	wood = rgb(176, 112, 58),
	woodDark = rgb(124, 74, 40),
	spark = rgb(110, 230, 255),
	staff = rgb(220, 60, 50),
	cream = rgb(255, 244, 214),
}
local CLASSES = {
	{ name = "REGULAR", a = -SECTION, trim = rgb(56, 170, 235), text = rgb(70, 190, 255) },
	{ name = "MEDIC", a = 0, trim = rgb(72, 176, 52), text = rgb(110, 214, 60) },
	{ name = "TRAPPER", a = SECTION, trim = rgb(250, 196, 30), text = rgb(255, 204, 40) },
}

local function frame(a, b, y, turn)
	-- counter frame (a, b), y above the floor, facing the walkway (LookVector = -N), turned by `turn` radians
	local p = ORIGIN + U * a + N * b + Vector3.new(0, y, 0)
	return CFrame.lookAt(p, p - N) * CFrame.Angles(0, turn or 0, 0)
end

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
	p.CanTouch = false
	p.CanQuery = false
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

local function bolt(parent, cf)
	return part(parent, "Bolt", Vector3.new(0.09, 0.26, 0.26), cf * CFrame.Angles(0, 0, math.rad(90)), COL.bolt, Enum.Material.Metal, Enum.PartType.Cylinder)
end

-- places a clone of a ServerStorage template so its bounding box sits on `cf` (bottom centre), facing the walkway
-- (in their own axes the Blender models face -Z, like `cf`); `scale` shrinks it (the turret).
local function place(parent, templateName, cf, scale, name)
	local template = SS:FindFirstChild(templateName)
	if not template then
		warn("LobbyShopFront: missing ServerStorage." .. templateName)
		return nil
	end
	local m = template:Clone()
	m.Name = name or templateName:gsub("Template$", "")
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("WeldConstraint") or d:IsA("Weld") or d:IsA("PackageLink") then
			d:Destroy()
		end
	end
	scale = scale or 1
	-- the Blender pieces all share the model's own axes, whatever angle Studio inserted the template at: measure the
	-- box in those axes (the turret template is built square to the world, so it keeps the world's)
	local ref = if templateName == "TurretL1Template" then nil else m:FindFirstChildWhichIsA("BasePart", true)
	local axes = if ref then ref.CFrame - ref.Position else CFrame.new()
	m.WorldPivot = CFrame.new(m:GetPivot().Position) * axes
	local bb, size = m:GetBoundingBox()
	local origin = bb * CFrame.new(0, -size.Y / 2, 0)
	local target = cf
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = origin:ToObjectSpace(d.CFrame)
			d.CFrame = target * (CFrame.new(rel.Position * scale) * (rel - rel.Position))
			d.Size *= scale
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	m.Parent = parent
	return m
end

-- the dark display plate with its coloured trim and four bolts
local function displayPlate(parent, c)
	local m = model(parent, "Display plate")
	part(m, "Trim", Vector3.new(7.1, 0.18, 4.5), frame(c.a, 0.03, TOP + 0.09), c.trim)
	local top = part(m, "Plate", Vector3.new(6.7, 0.2, 4.1), frame(c.a, 0.03, TOP + 0.12), COL.plate)
	for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		bolt(m, top.CFrame * CFrame.new(s[1] * 3.05, 0.11, s[2] * 1.75))
	end
	return TOP + 0.22
end

-- the name plaque on the front of the counter
local function plaque(parent, c)
	local m = model(parent, "Name plaque")
	part(m, "Plaque edge", Vector3.new(5, 1.32, 0.1), frame(c.a, -2.37, 2.55), COL.plaqueEdge)
	local p = part(m, "Plaque", Vector3.new(4.8, 1.12, 0.12), frame(c.a, -2.43, 2.55), COL.plaque)
	for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local b = part(m, "Bolt", Vector3.new(0.08, 0.16, 0.16), p.CFrame * CFrame.new(s[1] * 2.22, s[2] * 0.4, -0.07) * CFrame.Angles(0, math.rad(90), 0), COL.bolt, Enum.Material.Metal, Enum.PartType.Cylinder)
		b.Name = "Bolt"
	end
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 0.15
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.52)
	t.Size = UDim2.new(1, -40, 1, -18)
	t.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
	t.Text = c.name
	t.TextColor3 = c.text
	t.TextScaled = true
	t.Parent = g
	local st = Instance.new("UIStroke")
	st.Color = rgb(10, 20, 14)
	st.Thickness = 2
	st.Parent = t
end

-- a zigzag spark between the two tesla balls
local function spark(parent, from, to)
	local m = model(parent, "Spark")
	local dir = to - from
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local up = side:Cross(dir).Unit
	local pts = { from }
	local n = 6
	for i = 1, n - 1 do
		local off = (if i % 2 == 1 then 1 else -1) * 0.28
		table.insert(pts, from + dir * (i / n) + up * off + side * off * 0.3)
	end
	table.insert(pts, to)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = part(m, "Bolt segment", Vector3.new(0.1, 0.1, (b - a).Magnitude + 0.05), CFrame.lookAt((a + b) / 2, b), COL.spark, Enum.Material.Neon)
		seg.CastShadow = false
	end
	local glow = Instance.new("PointLight")
	glow.Color = COL.spark
	glow.Range = 7
	glow.Brightness = 1.2
	glow.Parent = m:FindFirstChildWhichIsA("BasePart")
	return m
end

local function displays(root)
	for _, c in CLASSES do
		local zone = model(root, c.name:sub(1, 1) .. c.name:sub(2):lower() .. " counter")
		local y = displayPlate(zone, c)
		plaque(zone, c)
		if c.name == "REGULAR" then
			place(zone, "TurretL1Template", frame(c.a - 1.6, 0.35, y, math.rad(20)), 0.55, "Display turret")
			place(zone, "ShopBarricadeTemplate", frame(c.a + 1.85, 0.15, y, math.rad(-14)), 1.05, "Display barricade")
		elseif c.name == "MEDIC" then
			place(zone, "ShopMedkitTemplate", frame(c.a, 0.15, y), 1, "Display first aid kit")
		else
			local t = place(zone, "ShopTeslaTemplate", frame(c.a, 0.15, y), 1, "Display tesla coils")
			local balls = t and t:FindFirstChild("Chrome_Balls", true)
			if balls then
				-- the two ball centres inside the combined mesh (from the Blender layout)
				local b1 = balls.CFrame:PointToWorldSpace(Vector3.new(-1.033, 0.328, 0.183))
				local b2 = balls.CFrame:PointToWorldSpace(Vector3.new(1.117, -0.412, -0.267))
				local d = (b2 - b1).Unit
				spark(zone, b1 + d * 0.4, b2 - d * 0.32)
			end
		end
	end
end

-- the short railing (Trapper end) and the closed staff gate (Regular end) across the gaps by the posts
local function railing(root)
	local m = model(root, "Side railing")
	local a0, a1 = SECTION + 3.78, POST_A - 0.55
	local mid = (a0 + a1) / 2
	local w = a1 - a0
	for _, a in { a0 + 0.2, a1 - 0.05 } do
		part(m, "Rail post", Vector3.new(0.4, 4.2, 0.4), frame(a, -2.3, 2.1), COL.woodDark, Enum.Material.Wood)
	end
	for _, y in { 1.6, 3.3 } do
		part(m, "Rail", Vector3.new(w + 0.2, 0.32, 0.26), frame(mid, -2.32, y), COL.wood, Enum.Material.Wood)
	end
	part(m, "Rail cap", Vector3.new(w + 0.5, 0.2, 0.5), frame(mid, -2.3, 4.3), COL.wood, Enum.Material.Wood)
end

local function staffGate(root)
	local m = model(root, "Staff gate")
	local a0, a1 = -(SECTION + 3.78), -(POST_A - 0.55)
	local mid = (a0 + a1) / 2
	local w = math.abs(a1 - a0)
	part(m, "Gate post", Vector3.new(0.4, 4.4, 0.4), frame(a0 - 0.2, -2.3, 2.2), COL.woodDark, Enum.Material.Wood)
	part(m, "Gate post", Vector3.new(0.4, 4.4, 0.4), frame(a1 + 0.05, -2.3, 2.2), COL.woodDark, Enum.Material.Wood)
	local leaf = w - 0.55
	part(m, "Gate board", Vector3.new(leaf, 2.9, 0.18), frame(mid - 0.05, -2.32, 1.9), COL.wood, Enum.Material.Wood)
	for _, y in { 0.75, 3.0 } do
		part(m, "Gate rail", Vector3.new(leaf, 0.3, 0.24), frame(mid - 0.05, -2.36, y), COL.woodDark, Enum.Material.Wood)
	end
	local brace = part(m, "Gate brace", Vector3.new(0.22, 2.5, 0.2), frame(mid - 0.05, -2.43, 1.9), COL.woodDark, Enum.Material.Wood)
	brace.CFrame *= CFrame.Angles(0, 0, math.atan2(leaf - 0.3, 2.2))
	for _, y in { 0.75, 3.0 } do
		part(m, "Hinge", Vector3.new(0.18, 0.18, 0.3), frame(a0 - 0.45, -2.38, y), rgb(60, 60, 66), Enum.Material.Metal)
	end
	part(m, "Gate latch", Vector3.new(0.35, 0.2, 0.3), frame(a1 + 0.35, -2.44, 2.2), rgb(60, 60, 66), Enum.Material.Metal)
	local sign = part(m, "Staff sign", Vector3.new(leaf - 0.1, 0.55, 0.06), frame(mid - 0.05, -2.47, 2.15), COL.staff)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 80
	g.LightInfluence = 0.2
	g.Parent = sign
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -6, 1, -4)
	t.Position = UDim2.fromOffset(3, 2)
	t.Font = Enum.Font.FredokaOne
	t.Text = "STAFF ONLY"
	t.TextColor3 = COL.cream
	t.TextScaled = true
	t.Parent = g
	part(m, "Gate cap", Vector3.new(w + 0.4, 0.2, 0.5), frame(mid, -2.3, 4.45), COL.wood, Enum.Material.Wood)
end

-- the invisible wall: post to post along the counters, floor to the roof beam
local function barrier(root)
	local p = part(root, "Shop front barrier", Vector3.new(POST_A * 2, 16.2, 0.5), frame(0, -2.8, 8.1), COL.cream)
	p.Transparency = 1
	p.CanCollide = true
	p.CastShadow = false
	p:SetAttribute("Claude", "invisible wall: no jumping over the counter or slipping round its ends")
end

-- the prompts, on the walkway side of the wall
local function prompts(root)
	for _, c in CLASSES do
		local holder = part(root, c.name:sub(1, 1) .. c.name:sub(2):lower() .. " prompt", Vector3.new(1, 1, 1), frame(c.a, -3.3, TOP + 0.6), COL.cream)
		holder.Transparency = 1
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "ClassesPrompt"
		pp.ActionText = "Classes & Upgrades"
		pp.ObjectText = c.name
		pp.HoldDuration = 0
		pp.MaxActivationDistance = 9
		pp.RequiresLineOfSight = false
		pp.KeyboardKeyCode = Enum.KeyCode.E
		pp:SetAttribute("OpenHUDPage", "CLASSES")
		pp.Parent = holder
	end
end

-- Carlos's blocky icons on the counter tops go to storage (the displays replace them)
local function hideIcons(hut)
	local store = SS:FindFirstChild("ClaudeShopIconsRemoved") or Instance.new("Folder")
	store.Name = "ClaudeShopIconsRemoved"
	store.Parent = SS
	for _, p in hut:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Detail" then
			local d = p.Position - ORIGIN
			local a, b, y = d:Dot(U), d:Dot(N), p.Position.Y - FLOOR
			local nearCounter = math.abs(a + SECTION) < 2.6 or math.abs(a) < 2.6 or math.abs(a - SECTION) < 2.6
			if nearCounter and math.abs(b) < 1.6 and y > TOP + 0.05 and y < TOP + 4.5 then
				p:SetAttribute("OldParent", p.Parent:GetFullName())
				p.Parent = store
			end
		end
	end
	return #store:GetChildren()
end

-- the sign: below the roof beam, a little narrower so it clears the lanterns
local function fixSign(hut)
	local moved = 0
	for _, p in hut:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Detail" then
			local cf = p:GetAttribute("ClaudeOldCFrame") or p.CFrame
			local size = p:GetAttribute("ClaudeOldSize") or p.Size
			local d = cf.Position - ORIGIN
			local b, y = d:Dot(N), cf.Position.Y
			if math.abs(b + 3.5) < 0.6 and y > 21.5 and y < 23 and size.X > 19 and size.Y < 3 then
				p:SetAttribute("ClaudeOldCFrame", cf)
				p:SetAttribute("ClaudeOldSize", size)
				p.Size = Vector3.new(size.X - 0.7, size.Y, size.Z)
				p.CFrame = cf - Vector3.new(0, 1.15, 0) -- top at 22.3, under the beam (bottom 22.45)
				moved += 1
			end
		end
	end
	return moved
end

function Front.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes")
	local hut = lobby:FindFirstChild("Classes and upgrades")
	assert(fixes and hut, "lobby pieces missing")
	local old = fixes:FindFirstChild("ShopFront")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "ShopFront")
	-- the old plain class plates (LobbyShop no longer makes them)
	local shop = fixes:FindFirstChild("Shop")
	if shop then
		for _, d in shop:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Class plate" then
				d:Destroy()
			end
		end
	end
	local icons = hideIcons(hut)
	local signs = fixSign(hut)
	displays(root)
	railing(root)
	staffGate(root)
	barrier(root)
	prompts(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Claude") == nil then
			d:SetAttribute("Claude", "Nov 21 shop front: display counters, railing, staff gate")
		end
	end
	return string.format("shop front: %d parts, %d icons stored, %d sign parts moved", #root:GetDescendants(), icons, signs)
end

return Front
