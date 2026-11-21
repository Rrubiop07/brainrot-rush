-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 6 and part of 7): the way into the shooting range.
-- Studio location: ServerStorage.LobbyRange (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyRange).Build()
-- The range gate already stands between the station's west corner (its east post is against the station wall) and
-- the fence that runs back to the shop, and it has no door. What was missing:
-- * a path: a paved walk (stone with kerbs) from the courtyard, through the gap between the shop corner and the end
--   of the curved seats, up to the gate
-- * the gate sill sits 1.1 studs above the courtyard: a ramp up to it
-- * the sign said just "RANGE": now "SHOOTING RANGE", widened to fill the gate's header beam
-- * a tool bench and spare target boards inside the range, by the west fence, clear of all 5 lanes
-- Build() also reports any collidable invisible part on the way in (there were none when this was written).
-- New parts go in StationLobby.ClaudeLobbyFixes.Range and are rebuilt on every run.
local Range = {}

local FLOOR = 6.256
local DECK = 7.35 -- the range deck top
local PATH = { Vector3.new(-2628, 0, -2), Vector3.new(-2644, 0, -11), Vector3.new(-2652, 0, -22), Vector3.new(-2651.3, 0, -36.2) }
local WIDTH = 5.6

local COL = {
	path = Color3.fromRGB(184, 172, 150),
	kerb = Color3.fromRGB(150, 140, 122),
	wood = Color3.fromRGB(136, 81, 45),
	woodDark = Color3.fromRGB(101, 59, 41),
	top = Color3.fromRGB(166, 105, 60),
	steel = Color3.fromRGB(150, 156, 166),
	red = Color3.fromRGB(226, 72, 60),
	white = Color3.fromRGB(240, 236, 226),
	plate = Color3.fromRGB(32, 52, 48),
	gold = Color3.fromRGB(240, 196, 60),
}

local function part(parent, name, size, cf, color, material, class)
	local p = Instance.new(class or "Part")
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

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function lay(parent)
	local m = model(parent, "Range path")
	for i = 1, #PATH - 1 do
		local a, b = PATH[i], PATH[i + 1]
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(Vector3.new(mid.X, FLOOR + 0.03, mid.Z), Vector3.new(b.X, FLOOR + 0.03, b.Z))
		part(m, "Path stone", Vector3.new(WIDTH, 0.08, len + (i < #PATH - 1 and WIDTH * 0.5 or 0)), cf, COL.path, Enum.Material.Slate)
		for _, s in { -1, 1 } do
			part(m, "Path kerb", Vector3.new(0.5, 0.25, len), cf * CFrame.new(s * (WIDTH / 2 + 0.2), 0.08, 0), COL.kerb, Enum.Material.Slate)
		end
		-- round off the bends with a disc of the same stone
		if i > 1 then
			part(m, "Path bend", Vector3.new(0.08, WIDTH + 0.8, WIDTH + 0.8), CFrame.new(a.X, FLOOR + 0.035, a.Z) * CFrame.Angles(0, 0, math.rad(90)), COL.path, Enum.Material.Slate).Shape = Enum.PartType.Cylinder
		end
	end
	-- the ramp up to the gate sill (z -38 is the sill's front edge)
	local rise = DECK + 0.05 - FLOOR
	local wedge = part(m, "Gate ramp", Vector3.new(15, rise, 3), CFrame.new(-2652, FLOOR + rise / 2, -36.5) * CFrame.Angles(0, math.rad(180), 0), COL.path, Enum.Material.Slate, "WedgePart")
	wedge.CanCollide = true
	return m
end

local function sign(lobby)
	local per = lobby:FindFirstChild("Perimeter")
	if not per then
		return false
	end
	for _, d in per:GetDescendants() do
		if d:IsA("TextLabel") and (d.Text == "RANGE" or d.Text == "SHOOTING RANGE") then
			local p = d:FindFirstAncestorWhichIsA("BasePart")
			if p and p:GetAttribute("ClaudeOldSize") == nil then
				p:SetAttribute("ClaudeOldSize", p.Size)
			end
			if p then
				p.Size = Vector3.new(12.6, p.Size.Y, p.Size.Z)
				p:SetAttribute("ClaudeFixed", "Nov 19: sign reads SHOOTING RANGE (was RANGE), widened to the header beam")
			end
			d.Text = "SHOOTING RANGE"
			return true
		end
	end
	return false
end

local function toolBench(parent)
	local m = model(parent, "Tool bench")
	local x, z = -2742.6, -32.5 -- Claude (Nov 21, range expansion): against the west rock wall, behind the firing line
	part(m, "Bench top", Vector3.new(3, 0.4, 7), CFrame.new(x, DECK + 3.1, z), COL.top, Enum.Material.Wood).CanCollide = true
	for _, dx in { -1.2, 1.2 } do
		for _, dz in { -3.1, 3.1 } do
			part(m, "Bench leg", Vector3.new(0.4, 2.9, 0.4), CFrame.new(x + dx, DECK + 1.45, z + dz), COL.woodDark, Enum.Material.Wood)
		end
	end
	part(m, "Bench shelf", Vector3.new(2.8, 0.25, 6.6), CFrame.new(x, DECK + 0.9, z), COL.wood, Enum.Material.Wood)
	part(m, "Pegboard", Vector3.new(0.3, 3.4, 7), CFrame.new(x - 1.6, DECK + 5, z), COL.woodDark, Enum.Material.Wood)
	-- tools: a hammer, a wrench, a box of ammo, a can of oil
	part(m, "Hammer head", Vector3.new(0.5, 0.5, 1.2), CFrame.new(x - 1.2, DECK + 5.6, z - 2), COL.steel, Enum.Material.Metal)
	part(m, "Hammer handle", Vector3.new(0.25, 1.8, 0.25), CFrame.new(x - 1.2, DECK + 4.6, z - 2), COL.wood, Enum.Material.Wood)
	part(m, "Wrench", Vector3.new(0.2, 2, 0.4), CFrame.new(x - 1.25, DECK + 5, z - 0.4) * CFrame.Angles(math.rad(20), 0, 0), COL.steel, Enum.Material.Metal)
	part(m, "Ammo box", Vector3.new(1.4, 0.9, 1.8), CFrame.new(x, DECK + 3.75, z + 1.6), Color3.fromRGB(86, 104, 62), Enum.Material.Metal)
	part(m, "Ammo stripe", Vector3.new(1.42, 0.2, 1.82), CFrame.new(x, DECK + 3.9, z + 1.6), COL.gold)
	part(m, "Oil can", Vector3.new(0.9, 0.7, 0.7), CFrame.new(x + 0.4, DECK + 3.65, z - 1.6) * CFrame.Angles(0, 0, math.rad(90)), COL.red, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	part(m, "Rag", Vector3.new(1, 0.1, 0.8), CFrame.new(x + 0.3, DECK + 3.35, z - 0.2) * CFrame.Angles(0, math.rad(20), 0), COL.white, Enum.Material.Fabric)
	return m
end

local function spareTargets(parent)
	-- three target boards leaning on the west fence, and one lying flat
	local m = model(parent, "Spare targets")
	for i, z in { -38.5, -41, -43.5 } do
		local cf = CFrame.new(-2745.6, DECK + 1.9, z) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-14), 0, 0)
		part(m, "Target board", Vector3.new(2.6, 3.6, 0.25), cf, COL.top, Enum.Material.Wood)
		for k, r in { 1.1, 0.75, 0.4 } do
			local ring = part(m, "Target ring", Vector3.new(0.06, r * 2, r * 2), cf * CFrame.new(0, 0.3, -0.13 - k * 0.01) * CFrame.Angles(0, math.rad(90), 0), k % 2 == 1 and COL.red or COL.white)
			ring.Shape = Enum.PartType.Cylinder
		end
		if i == 2 then
			part(m, "Target stake", Vector3.new(0.3, 2.6, 0.3), cf * CFrame.new(0, -2.6, 0), COL.woodDark, Enum.Material.Wood)
		end
	end
	return m
end

local function reportBlockers(lobby)
	-- anything that would stop a player on the way in but can't be seen
	local found = {}
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes")
	for i = 1, #PATH - 1 do
		local a, b = PATH[i], PATH[i + 1]
		for t = 0, 1, 0.1 do
			local p = a:Lerp(b, t)
			for _, hit in workspace:GetPartBoundsInBox(CFrame.new(p.X, FLOOR + 3, p.Z), Vector3.new(WIDTH, 5, 2)) do
				if hit.CanCollide and hit.Transparency > 0.5 and not (fixes and hit:IsDescendantOf(fixes)) then
					found[hit:GetFullName()] = true
				end
			end
		end
	end
	local list = {}
	for name in found do
		table.insert(list, name)
	end
	return list
end

function Range.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Range")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Range")
	lay(root)
	local signed = sign(lobby)
	toolBench(root)
	spareTargets(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 6: range entrance")
		end
	end
	local blockers = reportBlockers(lobby)
	return string.format("range entrance built (sign %s); invisible blockers on the way in: %s", signed and "updated" or "NOT FOUND", #blockers == 0 and "none" or table.concat(blockers, ", "))
end

return Range
