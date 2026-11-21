-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 5): stock the Classes & Upgrades shop behind its counter.
-- Studio location: ServerStorage.LobbyShop (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyShop).Build()
-- Everything here is decoration (the class menu itself opens from the HUD, so nothing needs to be reachable):
-- * behind each counter section, the gear of the class whose icon sits on that section:
--     Regular (blue)  - a display turret (the real level-1 turret model), a folded barricade, boxed explosives
--     Medic (green)   - medkits, bandage rolls, a small healing station
--     Trapper (gold)  - a folded spike trap and a Tesla coil
--   small items on a low front shelf just behind the counter, bigger pieces on plinths further back
-- * a gun rack on the back wall with the game's own weapon preview models, supply crates in the corners,
--   class name plates, and three warm pendant lamps over the counter
-- The gadget looks copy GearService's colours so they match what players place in a match.
-- New parts go in StationLobby.ClaudeLobbyFixes.Shop and are rebuilt on every run.
local Shop = {}

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")

local FLOOR = 7.678 -- the shop's floor top
-- the counter runs on a diagonal; local frame: a along the counter (toward the gold section), b into the shop
local ORIGIN = Vector3.new(-2658.4, FLOOR, 15.9) -- under the middle (green) counter section
local U = Vector3.new(0.7071, 0, -0.7071)
local N = Vector3.new(-0.7071, 0, -0.7071)
local SECTION = 7.8 -- spacing of the three counter sections

-- GearService's gadget palette
local SKY, LIME, CORAL, GOLD, SLATE, WOOD, STEEL, CREAM =
	Color3.fromRGB(70, 180, 255), Color3.fromRGB(120, 214, 60), Color3.fromRGB(255, 92, 92), Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(70, 78, 94), Color3.fromRGB(196, 132, 72), Color3.fromRGB(196, 206, 220), Color3.fromRGB(255, 244, 214)
local COL = {
	shelf = Color3.fromRGB(136, 81, 45),
	shelfTop = Color3.fromRGB(166, 105, 60),
	dark = Color3.fromRGB(101, 59, 41),
	crate = Color3.fromRGB(176, 124, 72),
	crateEdge = Color3.fromRGB(120, 80, 46),
	plate = Color3.fromRGB(32, 52, 48),
	regular = Color3.fromRGB(56, 120, 165),
	medic = Color3.fromRGB(66, 123, 57),
	trapper = Color3.fromRGB(229, 172, 84),
	lamp = Color3.fromRGB(255, 226, 170),
	black = Color3.fromRGB(34, 34, 38),
}

local function frame(a, b, y, turn)
	-- a CFrame at counter-frame (a, b), height y above the floor, facing the customers (toward -N) unless turned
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

local function label(p, face, text, color, font)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 50
	g.LightInfluence = 0.3
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -10, 1, -6)
	t.Position = UDim2.fromOffset(5, 3)
	t.Font = font or Enum.Font.FredokaOne
	t.Text = text
	t.TextColor3 = color or CREAM
	t.TextScaled = true
	t.Parent = g
	return g
end

-- furniture ------------------------------------------------------------------------------------------------
local function shelfUnit(parent, a, b, width, depth, height, color)
	local m = model(parent, "Display shelf")
	local top = part(m, "Shelf top", Vector3.new(width, 0.4, depth), frame(a, b, height - 0.2), COL.shelfTop, Enum.Material.Wood)
	part(m, "Shelf body", Vector3.new(width - 0.4, height - 0.4, depth - 0.4), frame(a, b, (height - 0.4) / 2), COL.shelf, Enum.Material.Wood).CanCollide = true
	part(m, "Shelf trim", Vector3.new(width, 0.35, 0.15), frame(a, b - depth / 2 - 0.05, height - 0.6), color)
	return top
end

local function plinth(parent, a, b, size, height)
	local m = model(parent, "Display plinth")
	part(m, "Plinth", Vector3.new(size, height, size), frame(a, b, height / 2), COL.dark, Enum.Material.Wood).CanCollide = true
	part(m, "Plinth top", Vector3.new(size + 0.4, 0.3, size + 0.4), frame(a, b, height + 0.15), COL.shelfTop, Enum.Material.Wood)
	return height + 0.3
end

local function crate(parent, cf, s)
	local m = model(parent, "Supply crate")
	part(m, "Crate", Vector3.new(s, s, s), cf, COL.crate, Enum.Material.Wood)
	for _, e in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		part(m, "Crate edge", Vector3.new(0.35, s + 0.05, 0.35), cf * CFrame.new(e[1] * (s / 2 - 0.1), 0, e[2] * (s / 2 - 0.1)), COL.crateEdge, Enum.Material.Wood)
	end
	part(m, "Crate band", Vector3.new(s + 0.06, 0.4, s + 0.06), cf * CFrame.new(0, s * 0.15, 0), COL.crateEdge, Enum.Material.Wood)
	return m
end

-- the gear -------------------------------------------------------------------------------------------------
local function displayTurret(parent, cf)
	local template = SS:FindFirstChild("TurretL1Template")
	if not template then
		return
	end
	local m = template:Clone()
	m.Name = "Display turret"
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("WeldConstraint") or d:IsA("Weld") then
			d:Destroy()
		end
	end
	local scale = 0.85
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = d.CFrame -- the template is built round the world origin (ground under the dome)
			d.CFrame = CFrame.new(cf:PointToWorldSpace(rel.Position * scale)) * (cf - cf.Position) * (rel - rel.Position)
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

local function foldedBarricade(parent, cf)
	local m = model(parent, "Folded barricade")
	-- two barricade sections folded flat on each other, strapped, leaning on a little stand
	for i = 0, 1 do
		local c = cf * CFrame.new(0, 0.35 + i * 0.75, 0)
		for x = -2.4, 2.4, 1.6 do
			part(m, "Post", Vector3.new(0.9, 0.6, 4.6), c * CFrame.new(x, 0, 0), WOOD, Enum.Material.Wood)
			part(m, "Tip", Vector3.new(0.65, 0.6, 0.65), c * CFrame.new(x, 0, -2.5) * CFrame.Angles(0, math.rad(45), 0), WOOD, Enum.Material.Wood)
		end
		part(m, "Rail", Vector3.new(6.2, 0.62, 0.55), c * CFrame.new(0, 0.02, 1), WOOD:Lerp(Color3.new(), 0.2), Enum.Material.Wood)
		part(m, "Stripe", Vector3.new(6.25, 0.64, 0.2), c * CFrame.new(0, 0.03, 1.2), GOLD)
	end
	for _, x in { -1.6, 1.6 } do
		part(m, "Strap", Vector3.new(0.35, 1.7, 4.8), cf * CFrame.new(x, 0.75, 0), COL.black)
	end
	return m
end

local function explosivesBox(parent, cf)
	local m = model(parent, "Boxed explosives")
	part(m, "Box", Vector3.new(2.2, 1.3, 1.6), cf * CFrame.new(0, 0.65, 0), COL.crate, Enum.Material.Wood)
	part(m, "Hazard band", Vector3.new(2.25, 0.35, 1.65), cf * CFrame.new(0, 0.85, 0), CORAL)
	for i = -1, 1 do
		local bomb = part(m, "Bomb", Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(i * 0.65, 1.62, 0), COL.black, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		part(m, "Fuse", Vector3.new(0.12, 0.35, 0.12), bomb.CFrame * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(20)), GOLD)
	end
	return m
end

local function medkit(parent, cf)
	local m = model(parent, "Medkit")
	part(m, "Kit", Vector3.new(1.6, 1.1, 0.9), cf * CFrame.new(0, 0.55, 0), CREAM)
	part(m, "Cross A", Vector3.new(0.9, 0.28, 0.06), cf * CFrame.new(0, 0.6, -0.47), LIME)
	part(m, "Cross B", Vector3.new(0.28, 0.9, 0.06), cf * CFrame.new(0, 0.6, -0.47), LIME)
	part(m, "Handle", Vector3.new(0.8, 0.18, 0.22), cf * CFrame.new(0, 1.2, 0), SLATE)
	return m
end

local function bandages(parent, cf)
	local m = model(parent, "Bandages")
	part(m, "Tray", Vector3.new(2.2, 0.2, 1.4), cf * CFrame.new(0, 0.1, 0), COL.shelf, Enum.Material.Wood)
	local spots = { { -0.6, 0.4, 0 }, { 0.1, 0.4, -0.2 }, { 0.7, 0.4, 0.25 }, { -0.25, 0.9, 0.05 } }
	for _, s in spots do
		part(m, "Bandage roll", Vector3.new(0.5, 0.6, 0.6), cf * CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, math.rad(90), 0), CREAM, Enum.Material.Fabric, Enum.PartType.Cylinder)
	end
	return m
end

local function healStation(parent, cf)
	local m = model(parent, "Healing station")
	local pad = part(m, "Pad", Vector3.new(0.4, 3.6, 3.6), cf * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), LIME, nil, Enum.PartType.Cylinder)
	part(m, "Cross A", Vector3.new(2.2, 0.25, 0.7), cf * CFrame.new(0, 0.45, 0), CREAM)
	part(m, "Cross B", Vector3.new(0.7, 0.25, 2.2), cf * CFrame.new(0, 0.45, 0), CREAM)
	local ring = part(m, "Glow ring", Vector3.new(0.15, 4.4, 4.4), cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), LIME, Enum.Material.Neon, Enum.PartType.Cylinder)
	ring.Transparency = 0.6
	local light = Instance.new("PointLight")
	light.Color = LIME
	light.Range = 6
	light.Brightness = 0.8
	light.Parent = pad
	return m
end

local function foldedSpikeTrap(parent, cf)
	-- the spike board standing up on edge in a little wooden stand, spikes folded flat
	local m = model(parent, "Folded spike trap")
	local c = cf * CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(-75), 0, 0)
	part(m, "Board", Vector3.new(3.6, 0.3, 3.6), c, WOOD, Enum.Material.Wood)
	part(m, "Rim", Vector3.new(3.9, 0.2, 3.9), c * CFrame.new(0, -0.2, 0), CORAL)
	for x = -1.1, 1.1, 1.1 do
		for z = -1.1, 1.1, 1.1 do
			part(m, "Spike", Vector3.new(0.45, 0.35, 0.9), c * CFrame.new(x, 0.3, z), STEEL, Enum.Material.Metal)
		end
	end
	part(m, "Stand", Vector3.new(4, 0.5, 1.2), cf * CFrame.new(0, 0.25, 0.6), COL.dark, Enum.Material.Wood)
	return m
end

local function teslaCoil(parent, cf)
	local m = model(parent, "Tesla coil")
	part(m, "Base", Vector3.new(3, 0.6, 3), cf * CFrame.new(0, 0.3, 0), SLATE)
	part(m, "Post", Vector3.new(0.9, 4, 0.9), cf * CFrame.new(0, 2.6, 0), SLATE, Enum.Material.Metal)
	for i, y in { 1.6, 2.4, 3.2 } do
		part(m, "Coil" .. i, Vector3.new(0.4, 2.2, 2.2), cf * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	local ball = part(m, "Ball", Vector3.new(1.8, 1.8, 1.8), cf * CFrame.new(0, 5.1, 0), SKY, Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Color = SKY
	light.Range = 8
	light.Brightness = 0.9
	light.Parent = ball
	return m
end

local function gunRack(parent)
	local m = model(parent, "Gun rack")
	local wallZ = -4.72 -- the shop's back wall, inside face
	local x0, x1 = -2674, -2654
	part(m, "Rack board", Vector3.new(x1 - x0, 7.4, 0.4), CFrame.new((x0 + x1) / 2, FLOOR + 7.2, wallZ + 0.2), COL.dark, Enum.Material.Wood)
	part(m, "Rack header", Vector3.new(x1 - x0 + 0.6, 0.6, 0.7), CFrame.new((x0 + x1) / 2, FLOOR + 11.2, wallZ + 0.35), COL.shelfTop, Enum.Material.Wood)
	local header = part(m, "Rack sign", Vector3.new(8, 1.4, 0.15), CFrame.new((x0 + x1) / 2, FLOOR + 12.3, wallZ + 0.45), COL.plate)
	label(header, Enum.NormalId.Back, "ARMOURY", GOLD)
	local previews = RS:FindFirstChild("WeaponPreviews")
	local picks = { "AssaultRifle", "PumpShotgun", "SniperRifle", "TommyGun", "Musket", "AutoShotgun" }
	local i = 0
	for _, name in picks do
		local src = previews and previews:FindFirstChild(name)
		if src then
			local row = i % 2
			local col = math.floor(i / 2)
			local x = x0 + 3.6 + col * 6.4
			local y = FLOOR + 5 + row * 3.4
			local gun = src:Clone()
			for _, d in gun:GetDescendants() do
				if d:IsA("BaseScript") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
				end
			end
			-- previews point their barrel along -Z: lay each gun flat against the wall, barrel to the right
			local _, size = gun:GetBoundingBox()
			local s = math.min(1, 5.4 / math.max(size.X, size.Y, size.Z))
			if s < 1 then
				gun:ScaleTo(gun:GetScale() * s)
			end
			gun:PivotTo(CFrame.new(x, y, wallZ + 1.1) * CFrame.Angles(0, math.rad(-90), 0))
			local cf, sz = gun:GetBoundingBox()
			gun:PivotTo(gun:GetPivot() + Vector3.new(x - cf.Position.X, y - cf.Position.Y, (wallZ + 0.45 + sz.Z / 2) - cf.Position.Z))
			gun.Parent = m
			for _, px in { -1.3, 1.3 } do
				part(m, "Rack peg", Vector3.new(0.3, 0.3, 1.1), CFrame.new(x + px, y - 0.9, wallZ + 0.9), STEEL, Enum.Material.Metal)
			end
			i += 1
		end
	end
	return m
end

local function pendant(parent, a)
	local m = model(parent, "Counter lamp")
	local cf = frame(a, 0.6, 0)
	local base = cf.Position
	part(m, "Lamp cord", Vector3.new(0.12, 7.1, 0.12), CFrame.new(base.X, FLOOR + 16.6, base.Z), COL.black) -- up to the shop ceiling (y 27.6)
	part(m, "Lamp shade", Vector3.new(1.8, 0.9, 1.8), CFrame.new(base.X, FLOOR + 12.6, base.Z), COL.plate, Enum.Material.Metal)
	-- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
	local bulb = part(m, "Lamp bulb", Vector3.new(0.8, 0.8, 0.8), CFrame.new(base.X, FLOOR + 12, base.Z), COL.lamp, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	bulb:SetAttribute("NightGlow", true)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 130)
	light.Range = 14
	light.Brightness = 0.9
	light.Shadows = true
	light.Parent = bulb
	return m
end

function Shop.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Shop")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Shop")

	local classes = {
		{ name = "REGULAR", a = -SECTION, color = COL.regular },
		{ name = "MEDIC", a = 0, color = COL.medic },
		{ name = "TRAPPER", a = SECTION, color = COL.trapper },
	}
	for _, c in classes do
		local zone = model(root, c.name:sub(1, 1) .. c.name:sub(2):lower() .. " display")
		-- front shelf with the small items (its top sits just above the counter so the items show over it)
		local shelfH = 4.9
		shelfUnit(zone, c.a, 4.6, 6.4, 2.4, shelfH, c.color)
		local top = shelfH
		-- the class name plate on the customer side of its counter section
		local plate = part(zone, "Class plate", Vector3.new(4.2, 1, 0.12), frame(c.a, -2.36, 2.6), COL.plate)
		label(plate, Enum.NormalId.Front, c.name, c.color)
		-- back plinths with the big pieces, tall enough to show over the class icons on the counter
		if c.name == "REGULAR" then
			explosivesBox(zone, frame(c.a - 1.6, 4.6, top))
			explosivesBox(zone, frame(c.a + 1.7, 4.6, top, math.rad(12)))
			local h = plinth(zone, c.a - 1.8, 10, 4.6, 5.6)
			displayTurret(zone, frame(c.a - 1.8, 10, h))
			local h2 = plinth(zone, c.a + 2.6, 13, 4, 6.4)
			foldedBarricade(zone, frame(c.a + 2.6, 13, h2, math.rad(-20)))
		elseif c.name == "MEDIC" then
			medkit(zone, frame(c.a - 2, 4.6, top, math.rad(-8)))
			medkit(zone, frame(c.a - 0.3, 4.6, top, math.rad(6)))
			bandages(zone, frame(c.a + 1.9, 4.6, top))
			local h = plinth(zone, c.a, 10.5, 4.6, 6.2)
			healStation(zone, frame(c.a, 10.5, h))
			medkit(zone, frame(c.a - 3.4, 13.5, 0))
			medkit(zone, frame(c.a - 3.4, 13.5, 1.1, math.rad(20)))
		else
			local h = plinth(zone, c.a + 1.8, 10, 4.2, 4.8)
			teslaCoil(zone, frame(c.a + 1.8, 10, h))
			local h2 = plinth(zone, c.a - 2.2, 9.5, 4.2, 5.2)
			foldedSpikeTrap(zone, frame(c.a - 2.2, 9.5, h2))
			-- small spare spike boards on the front shelf
			for k = 0, 2 do
				part(zone, "Spare spike board", Vector3.new(2.2, 0.25, 2.2), frame(c.a, 4.6, top + 0.13 + k * 0.27, math.rad(k * 9)), WOOD, Enum.Material.Wood)
			end
		end
		pendant(root, c.a)
	end

	-- the back wall: gun rack, and supply crates in the corners
	gunRack(root)
	local crates = model(root, "Supply crates")
	crate(crates, CFrame.new(-2676.6, FLOOR + 1.5, 22.8) * CFrame.Angles(0, math.rad(8), 0), 3)
	crate(crates, CFrame.new(-2676.4, FLOOR + 1.25, 18.8) * CFrame.Angles(0, math.rad(-5), 0), 2.5)
	crate(crates, CFrame.new(-2676.2, FLOOR + 4.0, 22.6) * CFrame.Angles(0, math.rad(-12), 0), 2)
	crate(crates, CFrame.new(-2676.4, FLOOR + 1.5, -1.8) * CFrame.Angles(0, math.rad(4), 0), 3)
	crate(crates, CFrame.new(-2672.6, FLOOR + 1.25, -1.9) * CFrame.Angles(0, math.rad(-9), 0), 2.5)
	crate(crates, CFrame.new(-2651, FLOOR + 1.5, -1.6) * CFrame.Angles(0, math.rad(6), 0), 3)

	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 5: shop displays (decorative)")
		end
	end
	return string.format("shop stocked: %d parts", #root:GetDescendants())
end

return Shop
