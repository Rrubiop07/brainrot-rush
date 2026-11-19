-- Claude (Nov 19 2026, Ronaldo: "fix the gate on the lobby, it's missing so much"): the front (spawn) gate.
-- Studio location: ServerStorage.LobbyGate (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyGate).Build()
-- What was there: two short stone pillars (up to y 13.7), the slatted double gate between them, a flat arch ring
-- drawn on the back face only, and the little roof floating 12 studs above the pillars with nothing under it.
-- What this adds (StationLobby.ClaudeLobbyFixes.Gate, rebuilt on every run):
-- * a stone gatehouse wall between and over the pillars, the full depth of the pillars, up to the underside of the
--   roof, so the roof sits on it
-- * a real arch through it: a curved stone underside (soffit) and a ring of light stone blocks with a keystone on
--   the courtyard face (the old flat ring still shows on the canyon face)
-- * cap stones on both pillars where the arch starts
-- * the gate's slats now rise to follow the curve of the arch instead of stopping short of it (each changed slat keeps
--   ClaudeOldSize / ClaudeOldCFrame)
local Gate = {}

local CX = -2600 -- middle of the gate
local Z_FRONT, Z_BACK = 71.85, 79.1 -- courtyard face and canyon face of the pillars
local SPRING = 13.7 -- top of the pillars, where the arch starts
local R_IN = 9.3 -- arch opening radius (the pillars' inner faces)
local R_OUT = 12.0 -- the pillars' outer faces
local ROOF_TOP, ROOF_SLOPE = 32.9, 0.435 -- underside of the roof: y = ROOF_TOP - ROOF_SLOPE * |x|

local STONE = Color3.fromRGB(221, 189, 145)
local STONE_LIGHT = Color3.fromRGB(232, 206, 166)
local SOFFIT = Color3.fromRGB(204, 174, 132)
local KEY = Color3.fromRGB(240, 220, 182)

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = true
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

local function roofEdge(y)
	-- how far out from the middle the wall can reach at height y without poking through the roof
	return math.min(R_OUT, (ROOF_TOP - 0.1 - y) / ROOF_SLOPE)
end

-- the wall: horizontal courses 0.5 tall, the full depth of the pillars, with the arch opening left clear
local function wall(parent)
	local m = model(parent, "Gatehouse wall")
	local depth = Z_BACK - Z_FRONT
	local zc = (Z_FRONT + Z_BACK) / 2
	local cut = R_IN + 0.6 -- the soffit stones cover R_IN .. R_IN + 0.7, so the course ends hide behind them
	local y = SPRING
	while y < ROOF_TOP - 0.15 do
		local h = math.min(0.5, ROOF_TOP - 0.1 - y)
		local top = y + h
		local reach = roofEdge(top)
		if reach <= 0.2 then
			break
		end
		local d = y - SPRING
		local inner = d < cut and math.sqrt(cut * cut - d * d) or 0
		if inner <= 0.05 then
			part(m, "Gatehouse course", Vector3.new(reach * 2, h, depth), CFrame.new(CX, y + h / 2, zc), STONE)
		elseif inner < reach then
			for _, s in { -1, 1 } do
				local w = reach - inner
				part(m, "Gatehouse course", Vector3.new(w, h, depth), CFrame.new(CX + s * (inner + w / 2), y + h / 2, zc), STONE)
			end
		end
		y = top
	end
	return m
end

-- the arch: soffit stones round the opening, a ring of voussoirs and a keystone on the courtyard face
local function arch(parent)
	local m = model(parent, "Arch")
	local depth = Z_BACK - Z_FRONT
	local zc = (Z_FRONT + Z_BACK) / 2
	local n = 18
	for i = 0, n - 1 do
		local a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
		local am = (a0 + a1) / 2
		-- soffit: a curved underside so the inside of the arch is smooth stone
		local r = R_IN + 0.35
		local chord = 2 * (R_IN + 0.7) * math.sin((a1 - a0) / 2) + 0.06
		local pos = Vector3.new(CX + math.cos(am) * r, SPRING + math.sin(am) * r, zc)
		part(m, "Arch soffit", Vector3.new(chord, 0.7, depth), CFrame.new(pos) * CFrame.Angles(0, 0, am - math.pi / 2), SOFFIT)
	end
	-- voussoirs on the courtyard face, alternating light and plain stone, the middle one a bigger keystone
	local ring = 13
	for i = 0, ring - 1 do
		local a0, a1 = math.pi * i / ring, math.pi * (i + 1) / ring
		local am = (a0 + a1) / 2
		local key = i == (ring - 1) / 2
		local r0, r1 = R_IN - 0.05, (key and R_OUT + 0.6 or R_OUT - 0.4)
		local r = (r0 + r1) / 2
		local chord = 2 * r1 * math.sin((a1 - a0) / 2) - 0.12
		local pos = Vector3.new(CX + math.cos(am) * r, SPRING + math.sin(am) * r, Z_FRONT - 0.18)
		part(m, key and "Keystone" or "Voussoir", Vector3.new(key and chord + 0.3 or chord, r1 - r0, key and 0.6 or 0.36),
			CFrame.new(pos) * CFrame.Angles(0, 0, am - math.pi / 2), key and KEY or (i % 2 == 0 and STONE_LIGHT or STONE))
	end
	-- cap stones on the pillars where the arch springs
	for _, s in { -1, 1 } do
		part(m, "Pillar cap", Vector3.new(3.4, 0.5, Z_BACK - Z_FRONT + 0.6), CFrame.new(CX + s * 10.5, SPRING + 0.05, zc), STONE_LIGHT)
	end
	-- a cornice under the roof on both faces
	for _, z in { Z_FRONT - 0.2, Z_BACK + 0.2 } do
		local y = ROOF_TOP - ROOF_SLOPE * R_OUT - 0.9
		part(m, "Cornice", Vector3.new(R_OUT * 2 + 0.4, 0.45, 0.5), CFrame.new(CX, y, z), STONE_LIGHT)
	end
	return m
end

-- the gate's slats: make each one reach up to the curve of the arch
local function slats(lobby)
	local g = lobby:FindFirstChild("Spawn gate")
	local changed = 0
	if not g then
		return changed
	end
	for _, p in g:GetChildren() do
		if p:IsA("BasePart") and p.Size.X < 0.6 and p.Size.Z > 1 and p.Size.Y > 6 then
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
	local n = slats(lobby)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby gate: gatehouse wall, arch, pillar caps")
		end
	end
	return string.format("gate built: %d parts; slats raised to the arch: %d", #root:GetDescendants(), n)
end

return Gate
