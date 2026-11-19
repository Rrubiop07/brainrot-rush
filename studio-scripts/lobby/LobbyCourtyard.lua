-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 2): make the courtyard feel built in.
-- Studio location: ServerStorage.LobbyCourtyard (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyCourtyard).Build()
-- * The old square paving slab (StationLobby.Courtyard, the 144 x 146 "Detail") stuck out past the round fence and the
--   front gate. It is MOVED to ServerStorage.ClaudeCourtyardRemoved (not deleted) and replaced by:
--     - a round paving disc that follows the fence ring, same colour as before
--     - a paved block under the station (its floor used the old slab) and paved thresholds at each entrance
--     - a low stone curb round the outside of the fence, then lawn, gravel edging and planting beds in the corners
-- * Everything new sits at or below the old slab's top (6.256), so nothing standing on the courtyard floats or sinks.
-- Everything new goes into StationLobby.ClaudeLobbyFixes.Courtyard and is rebuilt on every run.
local Courtyard = {}

local SS = game:GetService("ServerStorage")
local rng = Random.new(707)

local CENTER = Vector3.new(-2600, 0, 6)
local TOP = 6.256 -- top of the old paving slab
local PAVE_R = 72.6 -- paving radius: the fence ring stands at r 70.8 and is about 2.6 deep
local CURB_R = 73.3
-- the old slab's footprint plus the plain "Lobby Floor" under it (everything outside the paving in here becomes lawn)
local X0, X1, Z0, Z1 = -2690.2, -2509.8, -67.2, 84.2

local COL = {
	lawn = Color3.fromRGB(92, 128, 66),
	soil = Color3.fromRGB(94, 66, 44),
	bedEdge = Color3.fromRGB(120, 84, 56),
	curb = Color3.fromRGB(176, 170, 156),
	gravel = Color3.fromRGB(160, 150, 132),
	ballast = Color3.fromRGB(118, 112, 104),
	threshold = Color3.fromRGB(184, 172, 150),
	thresholdEdge = Color3.fromRGB(150, 140, 122),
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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function findSlab(lobby)
	local c = lobby:FindFirstChild("Courtyard")
	if c then
		for _, d in c:GetChildren() do
			if d:IsA("BasePart") and d.Size.X > 100 and d.Size.Z > 100 then
				return d
			end
		end
	end
	local store = SS:FindFirstChild("ClaudeCourtyardRemoved")
	return store and store:FindFirstChild("Detail")
end

-- angle (degrees, 0 = +X, 90 = +Z toward the gate) of a point round the courtyard centre
local function inArc(deg, a, b)
	deg = deg % 360
	return deg >= a and deg <= b
end

-- arcs of the ring that are covered by buildings or are entrances: no curb there
local NO_CURB = {
	{ 81, 99 }, -- front spawn gate
	{ 158, 360 }, -- shop, range, station
	{ 0, 22 }, -- boarding platform
}

local function curbAllowed(deg)
	for _, arc in NO_CURB do
		if inArc(deg, arc[1], arc[2]) then
			return false
		end
	end
	return true
end

local function plantBed(parent, centre, w, d, yaw, bushes)
	local m = Instance.new("Model")
	m.Name = "PlantingBed"
	m.Parent = parent
	local cf = CFrame.new(centre.X, TOP - 0.1, centre.Z) * CFrame.Angles(0, yaw, 0)
	part(m, "Soil", Vector3.new(w, 0.6, d), cf * CFrame.new(0, 0.2, 0), COL.soil, Enum.Material.Ground)
	for _, s in { -1, 1 } do
		part(m, "Bed edge", Vector3.new(w + 1, 0.9, 0.5), cf * CFrame.new(0, 0.35, s * (d / 2 + 0.25)), COL.bedEdge, Enum.Material.Wood)
		part(m, "Bed edge", Vector3.new(0.5, 0.9, d), cf * CFrame.new(s * (w / 2 + 0.25), 0.35, 0), COL.bedEdge, Enum.Material.Wood)
	end
	local n = math.max(2, math.floor(w * d / 30))
	for _ = 1, n do
		local b = bushes[rng:NextInteger(1, #bushes)]:Clone()
		b:ScaleTo(b:GetScale() * rng:NextNumber(0.7, 1.05))
		local bcf, bsize = b:GetBoundingBox()
		local spot = cf * Vector3.new(rng:NextNumber(-0.38, 0.38) * w, 0.5, rng:NextNumber(-0.32, 0.32) * d)
		local bottomOffset = bcf.Position.Y - bsize.Y / 2 - b:GetPivot().Position.Y
		b:PivotTo(CFrame.new(spot.X, spot.Y - bottomOffset, spot.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		b.Parent = m
	end
	return m
end

function Courtyard.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Courtyard")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "Courtyard"
	root.Parent = fixes

	-- 1. put the square slab away (once)
	local slab = findSlab(lobby)
	assert(slab, "courtyard slab not found")
	local paveColor, paveMat = slab.Color, slab.Material
	if slab.Parent ~= SS:FindFirstChild("ClaudeCourtyardRemoved") then
		local store = SS:FindFirstChild("ClaudeCourtyardRemoved") or Instance.new("Folder")
		store.Name = "ClaudeCourtyardRemoved"
		store:SetAttribute("Note", "Claude Nov 19: the old square courtyard slab. Put it back in StationLobby.Courtyard to undo.")
		store.Parent = SS
		slab:SetAttribute("OldParent", slab.Parent:GetFullName())
		slab.Parent = store
	end

	-- 2. lawn over the old slab footprint, just under the paving
	local ground = Instance.new("Model")
	ground.Name = "Ground"
	ground.Parent = root
	part(ground, "Lawn", Vector3.new(X1 - X0, 1, Z1 - Z0), CFrame.new((X0 + X1) / 2, TOP - 0.14 - 0.5, (Z0 + Z1) / 2), COL.lawn, Enum.Material.Grass)

	-- 3. the round paving, the station's floor block, and gravel ballast where the track runs over the old slab
	local paving = Instance.new("Model")
	paving.Name = "Paving"
	paving.Parent = root
	part(paving, "Round paving", Vector3.new(1, PAVE_R * 2, PAVE_R * 2), CFrame.new(CENTER.X, TOP - 0.5, CENTER.Z) * CFrame.Angles(0, 0, math.rad(90)), paveColor, paveMat, Enum.PartType.Cylinder)
	part(paving, "Station floor", Vector3.new(102, 1, 41.2), CFrame.new(-2599.5, TOP - 0.5, -46.6), paveColor, paveMat)
	part(ground, "Track ballast", Vector3.new(23, 1, Z1 - Z0), CFrame.new(-2524.57, TOP - 0.436, (Z0 + Z1) / 2), COL.ballast, Enum.Material.Pebble)

	-- 4. thresholds: a slightly darker stone mat, edged, at each way in or out
	local th = Instance.new("Model")
	th.Name = "Thresholds"
	th.Parent = root
	local function threshold(name, centre, w, d, yaw)
		local cf = CFrame.new(centre.X, TOP + 0.04, centre.Z) * CFrame.Angles(0, yaw or 0, 0)
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = th
		part(m, "Threshold stone", Vector3.new(w, 0.08, d), cf, COL.threshold, Enum.Material.Slate)
		for _, s in { -1, 1 } do
			part(m, "Threshold edge", Vector3.new(w, 0.1, 0.5), cf * CFrame.new(0, 0, s * (d / 2 - 0.25)), COL.thresholdEdge, Enum.Material.Slate)
		end
		return m
	end
	-- front spawn gate: the paving runs out to (and under) the gate, then the meadow starts
	threshold("Gate threshold", Vector3.new(-2600, 0, 74.2), 22, 6)
	part(th, "Gate apron", Vector3.new(22, 1, 6.4), CFrame.new(-2600, TOP - 0.5, 79.6), paveColor, paveMat)
	threshold("Clock arch threshold", Vector3.new(-2600, 0, -24), 20, 4)
	threshold("Platform threshold", Vector3.new(-2559.5, 0, 6), 32, 5, math.rad(90))
	threshold("Shop threshold", Vector3.new(-2654.9, 0, 19.4), 26, 4.5, math.rad(45)) -- along the diagonal counter
	-- (the way to the range is a paved path of its own: LobbyRange)

	-- 5. a low stone curb round the outside of the fence where the lawn meets the paving
	local curb = Instance.new("Model")
	curb.Name = "Curb"
	curb.Parent = root
	local SEG = 3
	for deg = 0, 360 - SEG, SEG do
		local mid = deg + SEG / 2
		if curbAllowed(deg) and curbAllowed(deg + SEG) then
			local a = math.rad(mid)
			local pos = CENTER + Vector3.new(math.cos(a), 0, math.sin(a)) * CURB_R
			local len = 2 * math.pi * CURB_R * SEG / 360 + 0.12
			part(curb, "Curb stone", Vector3.new(1.2, 0.7, len), CFrame.lookAt(Vector3.new(pos.X, TOP - 0.1 + 0.35, pos.Z), Vector3.new(CENTER.X, TOP + 0.25, CENTER.Z)) * CFrame.Angles(0, math.rad(90), 0), COL.curb, Enum.Material.Slate)
		end
	end

	-- 6. gravel edging and planting beds in the two front corners (either side of the spawn gate)
	local beds = Instance.new("Model")
	beds.Name = "Beds"
	beds.Parent = root
	local bushes = {}
	local p08 = lobby:FindFirstChild("08_PlantersBushesAndRocks")
	if p08 then
		for _, d in p08:GetChildren() do
			if d:IsA("Model") and (d.Name == "BoxwoodBush" or d.Name == "LayeredShrub" or d.Name == "WildLeafBush") then
				table.insert(bushes, d)
			end
		end
	end
	for _, s in { -1, 1 } do
		-- gravel strip just outside the curb, following the ring from the gate out to the corner
		for deg = 24, 78, 6 do
			local d = if s > 0 then deg else 180 - deg
			if curbAllowed(d) then
				local a = math.rad(d + (s > 0 and 3 or -3))
				local pos = CENTER + Vector3.new(math.cos(a), 0, math.sin(a)) * (CURB_R + 1.6)
				local len = 2 * math.pi * (CURB_R + 1.6) * 6 / 360 + 0.2
				part(beds, "Gravel edging", Vector3.new(2, 0.2, len), CFrame.lookAt(Vector3.new(pos.X, TOP - 0.08, pos.Z), Vector3.new(CENTER.X, TOP - 0.08, CENTER.Z)) * CFrame.Angles(0, math.rad(90), 0), COL.gravel, Enum.Material.Pebble)
			end
		end
		if #bushes > 0 then
			-- the corner beds sit in the triangle between the ring and the old slab corner
			local cx = CENTER.X + s * 57
			plantBed(beds, Vector3.new(cx, 0, 70), 14, 7, math.rad(s * -28), bushes)
			plantBed(beds, Vector3.new(CENTER.X + s * 64, 0, 54), 5, 12, math.rad(s * -12), bushes)
		end
	end

	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 2: courtyard")
		end
	end
	return string.format("courtyard rebuilt: %d parts", #root:GetDescendants())
end

return Courtyard
