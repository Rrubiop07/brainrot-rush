-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 3): the canyon pass behind the closed front gate.
-- Studio location: ServerStorage.LobbyCanyon (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyCanyon).Build()
-- * Clears a corridor through the cliff wall south of the gate: the scenery pieces in the way are MOVED (not deleted) to
--   ServerStorage.ClaudeCanyonRemoved, so they can be put back.
-- * Lays a canyon floor and a winding dirt road whose first stretch lines up with the gate opening, then bends right
--   behind a rock outcrop so it feels like it goes somewhere.
-- * Lines the road with tall, staggered rectangular cliff stacks in the lobby's own style (Footing / Rock shelf /
--   Upper block / Pine ledge, slate with a grass top) and clones the lobby's BlockyPineTree pines along the rims.
-- Everything new goes into StationLobby.ClaudeLobbyFixes.Canyon and is rebuilt on every run. Players can't get there:
-- the gate is closed and ClaudeLobbyFixes.GateBlockers walls the south edge off.
local Canyon = {}

local SS = game:GetService("ServerStorage")
local rng = Random.new(1904)

local GROUND_Y = 5.0 -- the meadow in front of the gate
-- the road's centre line (x, z): straight out of the gate, then bending right behind the outcrop
local PATH = {
	Vector3.new(-2600, 0, 79), Vector3.new(-2600, 0, 112), Vector3.new(-2598, 0, 132), Vector3.new(-2586, 0, 152),
	Vector3.new(-2566, 0, 172), Vector3.new(-2556, 0, 200), Vector3.new(-2562, 0, 232), Vector3.new(-2580, 0, 262),
	Vector3.new(-2600, 0, 292),
}
local CLEAR_HALF = 24 -- half width of the corridor cleared through the old cliffs
local SCENERY = { "17_PineCrownedCliffs", "15_LobbyBoundary", "07_ForestSurroundings", "14_ExtendedForestLandscape", "08_PlantersBushesAndRocks", "16_DistantMountains" }

local COL = {
	footing = Color3.fromRGB(91, 91, 86), shelf = Color3.fromRGB(110, 109, 100), upper = Color3.fromRGB(126, 124, 113),
	ledge = Color3.fromRGB(80, 108, 65), road = Color3.fromRGB(132, 100, 66), roadEdge = Color3.fromRGB(110, 82, 54),
	floor = Color3.fromRGB(86, 120, 64), gravel = Color3.fromRGB(150, 140, 122),
}

local function smooth(pts, step)
	local out = {}
	for i = 1, #pts - 1 do
		local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, #pts)]
		local n = math.max(1, math.ceil((p2 - p1).Magnitude / step))
		for s = 0, n - 1 do
			local t = s / n
			local t2, t3 = t * t, t * t * t
			table.insert(out, 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
		end
	end
	table.insert(out, pts[#pts])
	return out
end

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function distToPath(pts, x, z)
	local best = math.huge
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ap = Vector3.new(x - a.X, 0, z - a.Z)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (ap - ab * t).Magnitude
		if d < best then
			best = d
		end
	end
	return best
end

-- the scenery item (a whole pine / rock model, or one loose cliff block) that `p` belongs to: the highest ancestor
-- that sits directly in a container (a folder, a lobby section, or a big grouping model like BlockCliffs)
local function sceneryItem(p, lobby)
	local node = p
	while node.Parent do
		local parent = node.Parent
		if parent:IsA("Folder") or parent.Parent == lobby or #parent:GetChildren() > 40 then
			return node
		end
		node = parent
	end
	return node
end

local function clearCorridor(lobby, pts)
	local store = SS:FindFirstChild("ClaudeCanyonRemoved") or Instance.new("Folder")
	store.Name = "ClaudeCanyonRemoved"
	store:SetAttribute("Note", "Claude Nov 19: scenery moved out of the canyon corridor south of the lobby gate. Each item keeps its old parent's path in the OldParent attribute.")
	store.Parent = SS
	local roots = {}
	for _, name in SCENERY do
		local m = lobby:FindFirstChild(name)
		if m then
			table.insert(roots, m)
		end
	end
	local moved = 0
	local seen = {}
	for _, root in roots do
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") and p.Position.Z > 88 and p.Position.Y < 140 and p.Name ~= "OutskirtsGround" then
				-- does the part's footprint reach into the corridor?
				local half = math.max(p.Size.X, p.Size.Z) / 2
				if distToPath(pts, p.Position.X, p.Position.Z) < CLEAR_HALF + half * 0.8 then
					local item = sceneryItem(p, lobby)
					if not seen[item] and item ~= root then
						seen[item] = true
					end
				end
			end
		end
	end
	for item in seen do
		item:SetAttribute("OldParent", item.Parent:GetFullName())
		item.Parent = store
		moved += 1
	end
	return moved
end

local function cliffStack(parent, base, along, out, width, depth, height)
	-- base: ground point at the stack's road-side face centre; along: unit tangent; out: unit normal away from the road
	local m = Instance.new("Model")
	m.Name = "CanyonCliff"
	m.Parent = parent
	local yaw = CFrame.lookAt(Vector3.zero, along)
	local centre = base + out * (depth / 2)
	local foot = height * rng:NextNumber(0.3, 0.42)
	local shelf = height * rng:NextNumber(0.36, 0.46)
	local upper = height - foot - shelf
	local y = GROUND_Y - 2
	local function layer(name, h, inset, color)
		local p = part(m, name, Vector3.new(width - inset, h + 2, depth - inset), CFrame.new(centre.X, y + h / 2 + 1, centre.Z) * yaw, color, Enum.Material.Slate)
		p.CanCollide = true
		y += h
		return p
	end
	layer("Footing", foot + 2, 0, COL.footing)
	layer("Rock shelf", shelf, rng:NextNumber(0.5, 2.5), COL.shelf)
	local top = layer("Upper block", upper, rng:NextNumber(2.5, 6), COL.upper)
	local ledge = part(m, "Pine ledge", Vector3.new(top.Size.X + 0.1, 1.4, top.Size.Z + 0.6), CFrame.new(centre.X, y + 1.7, centre.Z) * yaw, COL.ledge, Enum.Material.Grass)
	return m, ledge
end

local function plantPines(parent, ledge, template, count)
	if not template then
		return
	end
	for _ = 1, count do
		local pine = template:Clone()
		local s = rng:NextNumber(0.85, 1.35)
		pine:ScaleTo(s * (pine:GetScale()))
		local cf, size = pine:GetBoundingBox()
		local lx = rng:NextNumber(-0.35, 0.35) * ledge.Size.X
		local lz = rng:NextNumber(-0.35, 0.35) * ledge.Size.Z
		local spot = ledge.CFrame * Vector3.new(lx, ledge.Size.Y / 2, lz)
		local bottomOffset = cf.Position.Y - size.Y / 2 - pine:GetPivot().Position.Y
		pine:PivotTo(CFrame.new(spot.X, spot.Y - bottomOffset, spot.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		pine.Parent = parent
	end
end

function Canyon.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Canyon")
	if old then
		old:Destroy()
	end
	local canyon = Instance.new("Model")
	canyon.Name = "Canyon"
	canyon.Parent = fixes
	local pts = smooth(PATH, 4)
	local moved = clearCorridor(lobby, pts)
	task.wait()

	-- canyon floor: a wide grass band under the whole corridor, and the dirt road on it
	local floorM = Instance.new("Model")
	floorM.Name = "Floor"
	floorM.Parent = canyon
	local road = Instance.new("Model")
	road.Name = "Road"
	road.Parent = canyon
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude + 0.6
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(b.X, 0, b.Z))
		part(floorM, "CanyonFloor", Vector3.new(CLEAR_HALF * 2 + 16, 2, len + 4), cf + Vector3.new(0, GROUND_Y - 1, 0), COL.floor, Enum.Material.Grass)
		part(road, "Dirt", Vector3.new(9, 0.3, len), cf + Vector3.new(0, GROUND_Y + 0.15, 0), COL.road, Enum.Material.Ground)
		for _, s in { -1, 1 } do
			part(road, "Verge", Vector3.new(1.4, 0.24, len), cf * CFrame.new(s * 5.1, GROUND_Y + 0.1, 0), COL.gravel, Enum.Material.Pebble)
		end
	end
	task.wait()

	-- cliffs on both sides, staggered heights and set-backs
	local cliffs = Instance.new("Model")
	cliffs.Name = "Cliffs"
	cliffs.Parent = canyon
	-- the normal-size pines that already stand on the lobby's cliff ledges (some pines elsewhere are scaled up a lot)
	local rim = lobby:FindFirstChild("17_PineCrownedCliffs")
	rim = rim and rim:FindFirstChild("RimPines")
	local pineTemplate = rim and rim:FindFirstChildWhichIsA("Model")
	local stride = 0
	local i = 3
	while i < #pts do
		local p, q = pts[i], pts[math.min(i + 1, #pts)]
		local along = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Unit
		local normal = Vector3.new(-along.Z, 0, along.X)
		for _, side in (if p.Z < 104 then {} else { -1, 1 }) do -- the meadow right outside the gate stays open
			local width = rng:NextNumber(15, 24)
			local depth = rng:NextNumber(20, 32)
			local height = rng:NextNumber(42, 88) * (if p.Z < 100 then 0.55 else 1)
			local setback = 10 + rng:NextNumber(0, 9)
			local base = Vector3.new(p.X, 0, p.Z) + normal * side * setback
			local _, ledge = cliffStack(cliffs, base, along, normal * side, width, depth, height)
			plantPines(cliffs, ledge, pineTemplate, rng:NextInteger(1, 3))
		end
		stride += 1
		i += 4
		if stride % 4 == 0 then
			task.wait()
		end
	end

	-- the outcrop at the bend that hides where the road goes
	-- (straight ahead of the gate, where the road would go if it didn't bend right)
	local _, ledge = cliffStack(cliffs, Vector3.new(-2590, 0, 168), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), 30, 26, 62)
	plantPines(cliffs, ledge, pineTemplate, 3)
	return string.format("moved %d scenery items aside, %d road points", moved, #pts)
end

return Canyon
