-- Claude (Nov 22 2026, Ronaldo's train-station brief): the boarding platform's look.
-- Studio location: ServerStorage.LobbyBoarding (ModuleScript). Run: require(game.ServerStorage.LobbyBoarding).Build()
-- * a painted boarding line across the platform's entrance (the courtyard side of the wooden deck), with a floor
--   label "STEP ONTO THE PLATFORM TO BOARD"
-- * warm hanging lanterns down the middle of the deck under the canopy (always on), so the line, the carriage doors
--   and the departure timer read at night
-- * a queue tracker hung from the canopy over the entrance (filled in by QueueTrackers)
-- Builds StationLobby.ClaudeLobbyFixes.Boarding (rebuilt on every run).
local Boarding = {}

local CollectionService = game:GetService("CollectionService")

local DECK_TOP = 7.8
local EDGE_X = -2553.65 -- the deck's courtyard edge
local ENTRY_Z0, ENTRY_Z1 = -14, 26 -- the stepped entrance along that edge
local MID_X = -2544
local LAMP_Z = { -40, -25, -10, 5, 20 }
local rgb = Color3.fromRGB

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function line(root)
	local m = Instance.new("Model")
	m.Name = "Boarding line"
	m.Parent = root
	local len = ENTRY_Z1 - ENTRY_Z0
	local midZ = (ENTRY_Z0 + ENTRY_Z1) / 2
	part(m, "Line", Vector3.new(0.6, 0.06, len), CFrame.new(EDGE_X + 0.9, DECK_TOP + 0.03, midZ), rgb(250, 204, 40), Enum.Material.SmoothPlastic)
	-- white dashes just inside the yellow line
	local n = math.floor(len / 2)
	for i = 0, n - 1 do
		part(m, "Dash", Vector3.new(0.25, 0.06, 1.1), CFrame.new(EDGE_X + 1.55, DECK_TOP + 0.03, ENTRY_Z0 + 0.5 + i * 2 + 0.55), rgb(250, 246, 232))
	end
	-- floor label, read by someone walking in from the courtyard
	local label = part(m, "Line label", Vector3.new(18, 0.05, 2.2), CFrame.new(EDGE_X + 3.4, DECK_TOP + 0.03, midZ) * CFrame.Angles(0, math.rad(-90), 0), rgb(40, 30, 22)) -- text reads from the courtyard
	label.Transparency = 1
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.4
	g.Parent = label
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.Text = "STEP ONTO THE PLATFORM TO BOARD"
	t.TextColor3 = rgb(250, 214, 80)
	t.TextScaled = true
	t.Parent = g
	return label
end

local function lantern(root, z)
	local m = Instance.new("Model")
	m.Name = "Platform lantern"
	m.Parent = root
	local top = 21.5
	part(m, "Chain", Vector3.new(0.15, 3, 0.15), CFrame.new(MID_X, top - 1.5, z), rgb(40, 36, 32), Enum.Material.Metal)
	part(m, "Cap", Vector3.new(1.5, 0.35, 1.5), CFrame.new(MID_X, top - 3.15, z), rgb(44, 40, 36), Enum.Material.Metal)
	local glass = part(m, "Glass", Vector3.new(1.1, 1.5, 1.1), CFrame.new(MID_X, top - 4.1, z), rgb(255, 214, 140), Enum.Material.Neon)
	glass.Transparency = 0.15
	part(m, "Base", Vector3.new(1.3, 0.25, 1.3), CFrame.new(MID_X, top - 4.95, z), rgb(44, 40, 36), Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 196, 130)
	light.Range = 18
	light.Brightness = 1.3
	light.Shadows = false
	light.Parent = glass
end

local function trackerSign(root)
	local m = Instance.new("Model")
	m.Name = "Platform tracker"
	m.Parent = root
	local z = (ENTRY_Z0 + ENTRY_Z1) / 2
	local x = EDGE_X + 1.2
	local y = 17
	for _, dz in { -4.2, 4.2 } do
		part(m, "Hanger", Vector3.new(0.15, 4.5, 0.15), CFrame.new(x, y + 4.2, z + dz), rgb(40, 36, 32), Enum.Material.Metal)
	end
	part(m, "Frame", Vector3.new(0.35, 3.6, 10), CFrame.new(x + 0.05, y, z), rgb(70, 44, 28), Enum.Material.Wood)
	local face = part(m, "Tracker face", Vector3.new(9.4, 3.1, 0.1), CFrame.new(x - 0.15, y, z) * CFrame.Angles(0, math.rad(90), 0), rgb(18, 24, 28)) -- faces the courtyard
	local g = Instance.new("SurfaceGui")
	g.Name = "TrackerFace"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 0
	g.Parent = face
	CollectionService:AddTag(g, "QueueTracker")
	-- also readable from the deck side
	local back = part(m, "Tracker back", Vector3.new(9.4, 3.1, 0.1), CFrame.new(x + 0.25, y, z) * CFrame.Angles(0, math.rad(-90), 0), rgb(18, 24, 28)) -- faces the deck
	local g2 = g:Clone()
	g2.Parent = back
	CollectionService:AddTag(g2, "QueueTracker")
end

function Boarding.Build()
	local fixes = workspace:WaitForChild("StationLobby"):WaitForChild("ClaudeLobbyFixes")
	local old = fixes:FindFirstChild("Boarding")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "Boarding"
	root.Parent = fixes
	line(root)
	for _, z in LAMP_Z do
		lantern(root, z)
	end
	trackerSign(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 22 train station: boarding line, platform lanterns, tracker")
		end
	end
	return "boarding: " .. #root:GetDescendants() .. " parts"
end

return Boarding
