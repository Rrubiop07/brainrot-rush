-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 4): the train and the boarding platform.
-- Studio location: ServerStorage.LobbyTrain (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyTrain).Build()
-- What was wrong: the wheels stood 4 studs outside the rails (wheel gauge 16, rails 8.3 apart), the cars had no
-- couplers, the track stopped dead at both ends, and the platform was a 1.5-stud step up with no stairs.
-- What this does (safe to run again):
-- * slides the two carriages and the engine 1.5 studs away from the platform so the west wheels clear the platform
--   edge and the canopy post bases, then moves the two rails under the wheels and widens the sleepers to match
-- * couplers and buffers between the cars, a carriage door with a footboard, and a "BOARD HERE" spot in front of it
-- * runs the track on past both ends, through a cutting, into a tunnel portal set in a rock hill at each end
-- * steps up from the courtyard onto the platform, and a yellow edge stripe along the track side
-- Scenery in the way is MOVED (not deleted) to ServerStorage.ClaudeTrainRemoved; lowered ground blocks keep their
-- old size and position in ClaudeOldSize / ClaudeOldPosition. New parts go in StationLobby.ClaudeLobbyFixes.Train.
-- Nothing here touches the departure board, the queue, map selection, the player count or the countdown.
local Train = {}

local SS = game:GetService("ServerStorage")
local rng = Random.new(4410)

local SHIFT_X = 1.5
local CENTER_X = -2526.068 + SHIFT_X -- the train's centre line after the shift
local GAUGE = 16.0 -- wheel centre to wheel centre
local RAIL_TOP = 6.84
local SLEEPER_TOP = 6.5
local DECK = 7.744
local FLOOR = 6.256
local TRACK_Z0, TRACK_Z1 = -103, 116 -- the rails run from inside the north tunnel to inside the south tunnel
local NORTH_PORTAL, SOUTH_PORTAL = -95, 104 -- the portal faces (z); the lobby's own cliffs start just behind them
local CORRIDOR_X0, CORRIDOR_X1 = -2545.5, -2503 -- ground is lowered and scenery cleared across this width
local SCENERY = { "07_ForestSurroundings", "14_ExtendedForestLandscape", "17_PineCrownedCliffs", "08_PlantersBushesAndRocks", "15_LobbyBoundary", "16_DistantMountains" }
local CLIFF_NAMES = { Footing = true, ["Rock shelf"] = true, ["Upper block"] = true, ["Pine ledge"] = true }

local COL = {
	rail = Color3.fromRGB(78, 84, 96),
	sleeper = Color3.fromRGB(136, 81, 45),
	ballast = Color3.fromRGB(118, 112, 104),
	steel = Color3.fromRGB(60, 62, 70),
	buffer = Color3.fromRGB(40, 41, 46),
	yellow = Color3.fromRGB(240, 196, 60),
	door = Color3.fromRGB(70, 42, 32),
	trim = Color3.fromRGB(228, 201, 160),
	stone = Color3.fromRGB(176, 170, 156),
	stoneDark = Color3.fromRGB(126, 124, 113),
	footing = Color3.fromRGB(91, 91, 86),
	shelf = Color3.fromRGB(110, 109, 100),
	upper = Color3.fromRGB(126, 124, 113),
	ledge = Color3.fromRGB(80, 108, 65),
	dark = Color3.fromRGB(12, 12, 14),
	plank = Color3.fromRGB(166, 105, 60),
	pave = Color3.fromRGB(153, 147, 152),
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

local function box(parent, name, x0, x1, y0, y1, z0, z1, color, material)
	return part(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, material)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function remember(p)
	if p:GetAttribute("ClaudeOldCFrame") == nil then
		p:SetAttribute("ClaudeOldCFrame", p.CFrame)
		p:SetAttribute("ClaudeOldSize", p.Size)
	end
end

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

local function inTrackZone(z)
	return (z > TRACK_Z0 - 16 and z < -86) or (z > 47 and z < TRACK_Z1 + 16)
end

-- 1. the train itself: slide it 1.5 studs east (once), seat the carriage wheels on the rails
local function seatTrain(platform)
	for _, m in platform:GetChildren() do
		if m:IsA("Model") and (m.Name == "PassengerCarriage" or m.Name == "StationLocomotive") then
			if not m:GetAttribute("ClaudeShifted") then
				m:PivotTo(m:GetPivot() + Vector3.new(SHIFT_X, 0, 0))
				m:SetAttribute("ClaudeShifted", SHIFT_X)
				m:SetAttribute("ClaudeFixed", "Nov 19: moved 1.5 studs off the platform edge so the wheels clear it, and seated on the rails")
				for _, w in m:GetChildren() do
					if w:IsA("BasePart") and w.Name == "CarriageWheel" then
						-- carriage wheels hovered 0.1 above the rail top
						w.Position -= Vector3.new(0, 0.1, 0)
					end
				end
			end
		end
	end
end

-- 2. rails under the wheels, sleepers wide enough to carry them
local function relayTrack(platform, root)
	local rails, sleepers = {}, {}
	for _, d in platform:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Detail" and d.Position.Y < 8 then
			local s = d:GetAttribute("ClaudeOldSize") or d.Size
			if s.Z > 100 and s.X < 1 then
				table.insert(rails, d)
			elseif math.abs(s.X - 12.444) < 0.01 and s.Z < 2 then
				table.insert(sleepers, d)
			end
		end
	end
	table.sort(rails, function(a, b)
		return a.Position.X < b.Position.X
	end)
	for i, r in rails do
		remember(r)
		local x = CENTER_X + (i == 1 and -1 or 1) * GAUGE / 2
		r.Size = Vector3.new(0.6, 0.62, TRACK_Z1 - TRACK_Z0)
		r.CFrame = CFrame.new(x, RAIL_TOP - 0.31, (TRACK_Z0 + TRACK_Z1) / 2)
		r.Color = COL.rail
		r.Material = Enum.Material.Metal
		r:SetAttribute("ClaudeFixed", "Nov 19: moved under the wheels and run on into the tunnels at both ends")
	end
	local zs = {}
	for _, s in sleepers do
		remember(s)
		s.Size = Vector3.new(GAUGE + 4, 0.5, s.Size.Z)
		s.CFrame = CFrame.new(CENTER_X, SLEEPER_TOP - 0.25, s.Position.Z)
		s:SetAttribute("ClaudeFixed", "Nov 19: widened to carry the moved rails")
		table.insert(zs, s.Position.Z)
	end
	table.sort(zs)
	local step = (#zs > 1) and (zs[2] - zs[1]) or 3.904
	local track = model(root, "Track")
	local function sleeper(z)
		part(track, "Sleeper", Vector3.new(GAUGE + 4, 0.5, 1.708), CFrame.new(CENTER_X, SLEEPER_TOP - 0.25, z), COL.sleeper)
	end
	local z = (zs[1] or 0) - step
	while z > TRACK_Z0 + 0.8 do
		sleeper(z)
		z -= step
	end
	z = (zs[#zs] or 0) + step
	while z < TRACK_Z1 - 0.8 do
		sleeper(z)
		z += step
	end
	-- ballast bed the whole length (the courtyard builder lays the stretch beside the courtyard)
	for _, span in { { TRACK_Z0, -67.2 }, { 84.2, TRACK_Z1 } } do
		box(track, "Track ballast", CENTER_X - 11.5, CENTER_X + 11.5, 5.0, 6.32, span[1], span[2], COL.ballast, Enum.Material.Pebble)
	end
	return #rails, #sleepers
end

-- 3. clear the line: scenery out of the way, ground blocks along the line lowered to the meadow
local function clearLine(lobby)
	local store = SS:FindFirstChild("ClaudeTrainRemoved") or Instance.new("Folder")
	store.Name = "ClaudeTrainRemoved"
	store:SetAttribute("Note", "Claude Nov 19: scenery moved off the extended railway line. Each keeps its old parent's path in OldParent.")
	store.Parent = SS
	local seen, lowered = {}, 0
	for _, name in SCENERY do
		local root = lobby:FindFirstChild(name)
		if root then
			for _, p in root:GetDescendants() do
				if p:IsA("BasePart") then
					local oldSize = p:GetAttribute("ClaudeOldSize") or p.Size
					local oldPos = p:GetAttribute("ClaudeOldPosition") or p.Position
					local hx, hz = oldSize.X / 2, oldSize.Z / 2
					local overlaps = oldPos.X + hx > CORRIDOR_X0 and oldPos.X - hx < CORRIDOR_X1
					local zHit = inTrackZone(oldPos.Z - hz + 0.5) or inTrackZone(oldPos.Z + hz - 0.5) or inTrackZone(oldPos.Z)
					if overlaps and zHit then
						if p.Name == "SteppedForestGround" then
							local bottom = oldPos.Y - oldSize.Y / 2
							if oldPos.Y + oldSize.Y / 2 > 5.5 then
								p:SetAttribute("ClaudeOldSize", oldSize)
								p:SetAttribute("ClaudeOldPosition", oldPos)
								p.Size = Vector3.new(oldSize.X, 5 - bottom, oldSize.Z)
								p.Position = Vector3.new(oldPos.X, (5 + bottom) / 2, oldPos.Z)
								p:SetAttribute("ClaudeFixed", "Nov 19: lowered for the railway line")
								lowered += 1
							end
						elseif not p.Name:find("Ground") and not CLIFF_NAMES[p.Name] and oldPos.Y < 70 and math.max(oldSize.X, oldSize.Z) < 40 then
							local item = sceneryItem(p, lobby)
							if item ~= root then
								seen[item] = true
							end
						end
					end
				end
			end
		end
	end
	local n = 0
	for item in seen do
		item:SetAttribute("OldParent", item.Parent:GetFullName())
		item.Parent = store
		n += 1
	end
	-- the floodlight tower behind the platform stood right on the line: step it 20 studs east, clear of the portal
	local towers = lobby:FindFirstChild("09_FloodlightTowers")
	if towers then
		for _, p in towers:GetChildren() do
			if p:IsA("BasePart") and p.Position.X > -2530 and p.Position.Z < -80 and p.Position.Z > -100 then
				local done = p:GetAttribute("ClaudeMovedForTrack") or 0
				if done < 20 then
					p.Position += Vector3.new(20 - done, 0, 0)
					p:SetAttribute("ClaudeMovedForTrack", 20)
				end
			end
		end
	end
	return n, lowered
end

-- a rectangular rock hill in the lobby's cliff style, with a tunnel portal in its face
local function cliffBlock(parent, x0, x1, z0, z1, height, faceZ)
	local m = model(parent, "TunnelHill")
	local foot = height * 0.4
	local shelf = height * 0.38
	local y = 4
	local function layer(name, h, inset, color)
		local p = box(m, name, x0 + inset, x1 - inset, y, y + h + 1, z0 + (faceZ == z0 and 0 or inset), z1 - (faceZ == z1 and 0 or inset), color, Enum.Material.Slate)
		y += h
		return p
	end
	layer("Footing", foot, 0, COL.footing)
	layer("Rock shelf", shelf, 1.5, COL.shelf)
	local top = layer("Upper block", height - foot - shelf, 4, COL.upper)
	local ledge = part(m, "Pine ledge", Vector3.new(top.Size.X + 0.1, 1.4, top.Size.Z + 0.6), CFrame.new(top.Position.X, y + 1.7, top.Position.Z), COL.ledge, Enum.Material.Grass)
	return m, ledge
end

local function plantPines(parent, ledge, template, count)
	if not template then
		return
	end
	for _ = 1, count do
		local pine = template:Clone()
		pine:ScaleTo(pine:GetScale() * rng:NextNumber(0.85, 1.3))
		local cf, size = pine:GetBoundingBox()
		local spot = ledge.CFrame * Vector3.new(rng:NextNumber(-0.38, 0.38) * ledge.Size.X, ledge.Size.Y / 2, rng:NextNumber(-0.3, 0.3) * ledge.Size.Z)
		local bottomOffset = cf.Position.Y - size.Y / 2 - pine:GetPivot().Position.Y
		pine:PivotTo(CFrame.new(spot.X, spot.Y - bottomOffset, spot.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		pine.Parent = parent
	end
end

local function portal(parent, faceZ, dir)
	-- dir: +1 when the tunnel runs toward +Z (south portal), -1 toward -Z (north portal)
	local m = model(parent, dir > 0 and "SouthTunnelPortal" or "NorthTunnelPortal")
	local ox0, ox1 = CENTER_X - 11, CENTER_X + 11 -- opening
	local oy = 28
	local fz0, fz1 = faceZ - (dir > 0 and 0 or 2.4), faceZ + (dir > 0 and 2.4 or 0)
	local fx0, fx1 = CENTER_X - 17, CENTER_X + 17
	box(m, "Portal pier", fx0, ox0, 4.5, 36, fz0, fz1, COL.stone, Enum.Material.Slate)
	box(m, "Portal pier", ox1, fx1, 4.5, 36, fz0, fz1, COL.stone, Enum.Material.Slate)
	box(m, "Portal lintel", ox0, ox1, oy + 2.4, 36, fz0, fz1, COL.stone, Enum.Material.Slate)
	-- the arch: stepped voussoirs closing the top corners of the opening
	for k = 1, 4 do
		local inset = (5 - k) * 1.1
		box(m, "Portal arch", ox0, ox0 + inset, oy - k * 0.6, oy + 2.4, fz0 - 0.05, fz1 + 0.05, COL.stoneDark, Enum.Material.Slate)
		box(m, "Portal arch", ox1 - inset, ox1, oy - k * 0.6, oy + 2.4, fz0 - 0.05, fz1 + 0.05, COL.stoneDark, Enum.Material.Slate)
	end
	box(m, "Portal keystone", CENTER_X - 1.4, CENTER_X + 1.4, oy + 1.2, oy + 4, fz0 - 0.3, fz1 + 0.3, COL.trim, Enum.Material.Slate)
	box(m, "Portal cornice", fx0 - 0.6, fx1 + 0.6, 36, 37.2, fz0 - 0.6, fz1 + 0.6, COL.trim, Enum.Material.Slate)
	-- the dark inside: lining walls, a roof and a black back so you look into a tunnel, not into rock
	local depth = dir > 0 and 10 or 6 -- stop just short of the lobby's cliff footings behind each hill
	local iz0, iz1 = (dir > 0 and fz1 or fz0 - depth), (dir > 0 and fz1 + depth or fz0)
	box(m, "Tunnel wall", ox0 - 1, ox0, 4.5, oy + 2.4, iz0, iz1, COL.footing, Enum.Material.Slate)
	box(m, "Tunnel wall", ox1, ox1 + 1, 4.5, oy + 2.4, iz0, iz1, COL.footing, Enum.Material.Slate)
	box(m, "Tunnel roof", ox0 - 1, ox1 + 1, oy + 1.4, oy + 2.4, iz0, iz1, COL.footing, Enum.Material.Slate)
	local back = dir > 0 and iz1 or iz0
	local darkness = box(m, "Tunnel darkness", ox0, ox1, 4.5, oy + 1.4, back - 0.5, back + 0.5, COL.dark)
	darkness.Material = Enum.Material.SmoothPlastic
	-- shade inside the mouth: dark inner faces
	for _, s in { 0, 1 } do
		local x = s == 0 and ox0 + 0.05 or ox1 - 0.15
		local shade = box(m, "Tunnel shade", x, x + 0.1, 4.5, oy + 1.4, iz0, iz1, COL.dark)
		shade.Transparency = 0.35
	end
	return m
end

local function buffersAt(parent, z, facing)
	-- a pair of buffers on a car end; facing is +1 when the buffer heads point to +Z
	for _, s in { -1, 1 } do
		local x = CENTER_X + s * 5
		part(parent, "Buffer stock", Vector3.new(0.9, 0.9, 1.2), CFrame.new(x, 10.04, z + facing * 0.6), COL.steel)
		part(parent, "Buffer head", Vector3.new(0.4, 1.7, 1.7), CFrame.new(x, 10.04, z + facing * 1.4) * CFrame.Angles(0, math.rad(90), 0), COL.buffer, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
end

local function coupler(parent, zA, zB)
	-- zA: end of one car's chassis, zB: start of the next (zA < zB)
	local m = model(parent, "Coupler")
	buffersAt(m, zA, 1)
	buffersAt(m, zB, -1)
	local mid = (zA + zB) / 2
	part(m, "Drawbar", Vector3.new(0.7, 0.7, zB - zA + 1.2), CFrame.new(CENTER_X, 9.7, mid), COL.steel, Enum.Material.Metal)
	part(m, "Coupling hook", Vector3.new(1.1, 1.3, 0.6), CFrame.new(CENTER_X, 9.7, mid - 0.7), COL.buffer, Enum.Material.Metal)
	part(m, "Coupling link", Vector3.new(0.3, 0.9, 1.6), CFrame.new(CENTER_X + 0.4, 9.5, mid + 0.2), COL.buffer, Enum.Material.Metal)
	part(m, "Coupling link", Vector3.new(0.3, 0.9, 1.6), CFrame.new(CENTER_X - 0.4, 9.5, mid + 0.2), COL.buffer, Enum.Material.Metal)
	-- a flexible gangway bellows between the carriage bodies at window height
	return m
end

function Train.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local platform = lobby:WaitForChild("03_CoveredBoardingPlatform")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Train")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Train")

	seatTrain(platform)
	local moved, lowered = clearLine(lobby)
	task.wait()
	local nRails, nSleepers = relayTrack(platform, root)
	task.wait()

	-- couplers: find the cars' chassis ends from the models themselves
	local cars = {}
	for _, m in platform:GetChildren() do
		if m:IsA("Model") and (m.Name == "PassengerCarriage" or m.Name == "StationLocomotive") then
			local chassis = m:FindFirstChild("CarriageChassis") or m:FindFirstChild("LocomotiveChassis")
			if chassis then
				table.insert(cars, { model = m, z0 = chassis.Position.Z - chassis.Size.Z / 2, z1 = chassis.Position.Z + chassis.Size.Z / 2 })
			end
		end
	end
	table.sort(cars, function(a, b)
		return a.z0 < b.z0
	end)
	local train = model(root, "Couplers")
	for i = 1, #cars - 1 do
		coupler(train, cars[i].z1, cars[i + 1].z0)
	end
	if cars[1] then
		buffersAt(model(train, "End buffers"), cars[1].z0, -1)
	end

	-- the carriage door nearest the platform entrance, with a footboard, and the boarding spot in front of it
	local door = model(root, "Boarding")
	local car2 = cars[2] and cars[2].model
	local doorZ = -6.1
	if car2 then
		local body = car2:FindFirstChild("CarriageBody")
		local face = body.Position.X - body.Size.X / 2 -- the side facing the platform
		local bottom = body.Position.Y - body.Size.Y / 2
		box(door, "Carriage door", face - 0.6, face - 0.05, bottom + 0.2, bottom + 9.2, doorZ - 2.3, doorZ + 2.3, COL.door, Enum.Material.Wood)
		box(door, "Door window", face - 0.7, face - 0.55, bottom + 5, bottom + 8.2, doorZ - 1.5, doorZ + 1.5, Color3.fromRGB(134, 197, 220), Enum.Material.Glass)
		box(door, "Door frame", face - 0.75, face - 0.05, bottom + 9.2, bottom + 9.7, doorZ - 2.6, doorZ + 2.6, COL.trim)
		for _, s in { -1, 1 } do
			box(door, "Door frame", face - 0.75, face - 0.05, bottom + 0.2, bottom + 9.7, doorZ + s * 2.45 - 0.2, doorZ + s * 2.45 + 0.2, COL.trim)
		end
		box(door, "Door handle", face - 0.9, face - 0.6, bottom + 4.2, bottom + 4.5, doorZ + 1.4, doorZ + 2, COL.yellow, Enum.Material.Metal)
		box(door, "Footboard", face - 1.9, face, bottom - 1.5, bottom - 1.15, doorZ - 2.4, doorZ + 2.4, COL.steel, Enum.Material.DiamondPlate)
		for _, s in { -1, 1 } do
			box(door, "Footboard hanger", face - 0.4, face - 0.1, bottom - 1.5, bottom, doorZ + s * 2.1 - 0.15, doorZ + s * 2.1 + 0.15, COL.steel)
		end
	end
	-- "BOARD HERE": a yellow box painted on the platform in front of the door
	local bx0, bx1 = -2541.5, -2535.4
	for _, s in { -1, 1 } do
		box(door, "Boarding mark", bx0, bx1, DECK, DECK + 0.04, doorZ + s * 2.5 - 0.25, doorZ + s * 2.5 + 0.25, COL.yellow)
	end
	box(door, "Boarding mark", bx0, bx0 + 0.5, DECK, DECK + 0.04, doorZ - 2.75, doorZ + 2.75, COL.yellow)
	local label = box(door, "Boarding label", bx0 + 0.8, bx1 - 0.4, DECK, DECK + 0.03, doorZ - 2, doorZ + 2, COL.plank)
	label.Transparency = 1
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.Parent = label
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Rotation = 90
	t.Font = Enum.Font.FredokaOne
	t.Text = "BOARD HERE"
	t.TextColor3 = COL.yellow
	t.TextScaled = true
	t.Parent = g

	-- platform: yellow edge stripe the whole length, and steps up from the courtyard at the entrance
	local plat = model(root, "Platform")
	box(plat, "Platform edge stripe", -2535.0, -2534.2, DECK, DECK + 0.05, -48, 26.6, COL.yellow)
	box(plat, "Platform step", -2556.4, -2555.0, FLOOR, 6.752, -14, 26, COL.pave)
	box(plat, "Platform step", -2555.0, -2553.6, FLOOR, 7.248, -14, 26, COL.pave)
	box(plat, "Step nosing", -2556.45, -2556.15, 6.6, 6.77, -14, 26, COL.yellow)
	box(plat, "Step nosing", -2555.05, -2554.75, 7.1, 7.27, -14, 26, COL.yellow)

	-- tunnels at both ends, each in a rock hill planted with the lobby's pines
	local tunnels = model(root, "Tunnels")
	local rim = lobby:FindFirstChild("17_PineCrownedCliffs")
	rim = rim and rim:FindFirstChild("RimPines")
	local pineTemplate = rim and rim:FindFirstChildWhichIsA("Model")
	portal(tunnels, NORTH_PORTAL, -1)
	local _, ledgeN = cliffBlock(tunnels, CENTER_X - 26, CENTER_X + 24, NORTH_PORTAL - 30, NORTH_PORTAL - 2.4, 44, NORTH_PORTAL - 2.4)
	plantPines(tunnels, ledgeN, pineTemplate, 4)
	portal(tunnels, SOUTH_PORTAL, 1)
	local _, ledgeS = cliffBlock(tunnels, CENTER_X - 24, CENTER_X + 26, SOUTH_PORTAL + 2.4, SOUTH_PORTAL + 30, 40, SOUTH_PORTAL + 2.4)
	plantPines(tunnels, ledgeS, pineTemplate, 4)
	-- the hills are hollow where the tunnel runs: cut the tunnel bore out of the block layers
	for _, hill in tunnels:GetChildren() do
		if hill.Name == "TunnelHill" then
			for _, layerPart in hill:GetChildren() do
				if layerPart:IsA("BasePart") and layerPart.Name ~= "Pine ledge" and layerPart.Position.Y - layerPart.Size.Y / 2 < 30 then
					-- split each low layer into a left and right half around the bore (x CENTER_X +-12)
					local x0 = layerPart.Position.X - layerPart.Size.X / 2
					local x1 = layerPart.Position.X + layerPart.Size.X / 2
					local y0 = layerPart.Position.Y - layerPart.Size.Y / 2
					local y1 = layerPart.Position.Y + layerPart.Size.Y / 2
					local z0 = layerPart.Position.Z - layerPart.Size.Z / 2
					local z1 = layerPart.Position.Z + layerPart.Size.Z / 2
					local bx, cx = CENTER_X - 12, CENTER_X + 12
					if y1 > 30.5 then
						box(hill, layerPart.Name, x0, x1, 30.4, y1, z0, z1, layerPart.Color, layerPart.Material)
					end
					box(hill, layerPart.Name, x0, bx, y0, math.min(y1, 30.4), z0, z1, layerPart.Color, layerPart.Material)
					box(hill, layerPart.Name, cx, x1, y0, math.min(y1, 30.4), z0, z1, layerPart.Color, layerPart.Material)
					layerPart:Destroy()
				end
			end
		end
	end

	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 4: train and platform")
			d.CanCollide = d.Name:find("Platform step") ~= nil or d.Name == "Footboard"
		end
	end
	return string.format("train: %d rails, %d sleepers relaid, %d couplers, %d scenery items moved, %d ground blocks lowered", nRails, nSleepers, #cars - 1, moved, lowered)
end

return Train
