-- Claude (Nov 19 2026, Ronaldo's lobby brief, item 3b): the small concourse behind the clock tower arch.
-- Studio location: ServerStorage.LobbyConcourse (ModuleScript). Run from the command bar:
--     require(game.ServerStorage.LobbyConcourse).Build()
-- Before: the arch passage came out the back of the station into the pine forest (a dead end).
-- Now: arch -> concourse (ticket window straight ahead, so you can see it through the arch, a timetable and benches)
--      -> turn right into a covered walkway -> the platform, which now runs on past the old north end under its own
--      canopy -> walk south along the train -> back out to the courtyard by the departure board. A loop.
-- Pines in the way are MOVED (not deleted) to ServerStorage.ClaudeConcourseRemoved.
-- Everything new goes into StationLobby.ClaudeLobbyFixes.Concourse and is rebuilt on every run.
local Concourse = {}

local SS = game:GetService("ServerStorage")

local FLOOR = 6.256 -- courtyard / station floor top
local DECK = 7.744 -- platform plank top
local SCENERY = { "07_ForestSurroundings", "14_ExtendedForestLandscape", "17_PineCrownedCliffs", "08_PlantersBushesAndRocks", "15_LobbyBoundary" }

-- footprints (x0, x1, z0, z1)
local CONCOURSE = { -2624, -2576, -97.5, -67.2 }
local WALKWAY = { -2576, -2553.6, -86, -67.5 }
local EXTENSION = { -2553.6, -2534.1, -86, -48 }

local COL = {
	wall = Color3.fromRGB(221, 189, 145),
	trim = Color3.fromRGB(228, 201, 160),
	roof = Color3.fromRGB(185, 88, 64),
	roofDark = Color3.fromRGB(168, 73, 54),
	wood = Color3.fromRGB(101, 59, 41),
	beam = Color3.fromRGB(136, 81, 45),
	plank = Color3.fromRGB(166, 105, 60),
	glass = Color3.fromRGB(134, 197, 220),
	lamp = Color3.fromRGB(255, 243, 208),
	board = Color3.fromRGB(32, 52, 48),
	stone = Color3.fromRGB(196, 186, 166),
	pave = Color3.fromRGB(153, 147, 152),
	yellow = Color3.fromRGB(240, 196, 60),
}

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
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

local function inRect(r, x, z, pad)
	return x > r[1] - pad and x < r[2] + pad and z > r[3] - pad and z < r[4] + pad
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

local function clearArea(lobby)
	local store = SS:FindFirstChild("ClaudeConcourseRemoved") or Instance.new("Folder")
	store.Name = "ClaudeConcourseRemoved"
	store:SetAttribute("Note", "Claude Nov 19: pines moved out of the new concourse behind the station. Each keeps its old parent's path in OldParent.")
	store.Parent = SS
	local seen = {}
	for _, name in SCENERY do
		local root = lobby:FindFirstChild(name)
		if root then
			for _, p in root:GetDescendants() do
				-- ground blocks stay; anything standing in (or leaning over) the new floor goes
				if p:IsA("BasePart") and not p.Name:find("Ground") and p.Position.Y < 90 and math.max(p.Size.X, p.Size.Z) < 40 then
					local pad = math.max(p.Size.X, p.Size.Z) / 2 + 1.5
					if inRect(CONCOURSE, p.Position.X, p.Position.Z, pad) or inRect(WALKWAY, p.Position.X, p.Position.Z, pad) or inRect(EXTENSION, p.Position.X, p.Position.Z, pad) then
						local item = sceneryItem(p, lobby)
						if item ~= root then
							seen[item] = true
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
	return n
end

local function lamp(parent, x, z, y0, h)
	local m = model(parent, "LampPost")
	part(m, "Lamp base", Vector3.new(1.6, 0.6, 1.6), CFrame.new(x, y0 + 0.3, z), COL.stone, Enum.Material.Concrete)
	part(m, "Lamp post", Vector3.new(0.5, h, 0.5), CFrame.new(x, y0 + h / 2, z), COL.wood)
	-- Claude (Nov 21, Ronaldo: "too bright glowy"): plain glass by day; LobbyNightLights makes NightGlow parts Neon after dark
	local head = part(m, "Lamp", Vector3.new(1.3, 1.5, 1.3), CFrame.new(x, y0 + h + 0.75, z), COL.lamp, Enum.Material.SmoothPlastic)
	head:SetAttribute("NightGlow", true)
	part(m, "Lamp cap", Vector3.new(1.8, 0.35, 1.8), CFrame.new(x, y0 + h + 1.65, z), COL.board)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 160)
	light.Range = 16
	light.Brightness = 0.8
	light:SetAttribute("NightOnly", true)
	light.Parent = head
	return m
end

local function bench(parent, cf)
	local m = model(parent, "Bench")
	part(m, "Seat", Vector3.new(7, 0.4, 2), cf * CFrame.new(0, 1.9, 0), COL.plank, Enum.Material.Wood)
	part(m, "Back", Vector3.new(7, 1.6, 0.35), cf * CFrame.new(0, 2.95, 0.9) * CFrame.Angles(math.rad(-10), 0, 0), COL.plank, Enum.Material.Wood) -- sits on the seat
	for _, s in { -1, 1 } do
		part(m, "Leg", Vector3.new(0.4, 1.7, 1.8), cf * CFrame.new(s * 3, 0.85, 0), COL.board)
		part(m, "Arm", Vector3.new(0.4, 0.3, 1.9), cf * CFrame.new(s * 3.3, 2.7, 0.1), COL.board)
	end
	return m
end

local function signText(p, face, lines)
	local g = Instance.new("SurfaceGui")
	g.Name = "SignText"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.4
	g.Parent = p
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = g
	for i, l in lines do
		local t = Instance.new("TextLabel")
		t.LayoutOrder = i
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -24, l.h or 0.3, 0)
		t.Font = l.font or Enum.Font.FredokaOne
		t.Text = l.text
		t.TextColor3 = l.color or Color3.fromRGB(255, 244, 214)
		t.TextScaled = true
		t.TextXAlignment = l.align or Enum.TextXAlignment.Center
		t.Parent = g
	end
	return g
end

local function ticketOffice(parent)
	local m = model(parent, "TicketOffice")
	local x0, x1, zf, zb = -2615, -2585, -89.2, -97
	local top = FLOOR + 12
	-- walls (a hollow shell so the window shows a little room inside)
	box(m, "Plinth", x0 - 0.3, x1 + 0.3, FLOOR, FLOOR + 1.2, zf - 0.3, zb, COL.trim)
	box(m, "Back wall", x0, x1, FLOOR, top, zb, zb + 1, COL.wall)
	for _, s in { 0, 1 } do
		local xa = s == 0 and x0 or x1 - 1
		box(m, "Side wall", xa, xa + 1, FLOOR, top, zb, zf, COL.wall)
	end
	-- front wall with the ticket window (x -2605..-2595, y 9.6..14.6) and a door at the left
	local wx0, wx1, wy0, wy1 = -2605, -2595, FLOOR + 3.4, FLOOR + 8.4
	box(m, "Front wall", x0, wx0, FLOOR, top, zf - 1, zf, COL.wall)
	box(m, "Front wall", wx1, x1, FLOOR, top, zf - 1, zf, COL.wall)
	box(m, "Front wall", wx0, wx1, FLOOR, wy0, zf - 1, zf, COL.wall)
	box(m, "Front wall", wx0, wx1, wy1, top, zf - 1, zf, COL.wall)
	box(m, "Window frame", wx0 - 0.6, wx1 + 0.6, wy1, wy1 + 0.6, zf - 0.2, zf + 0.25, COL.wood)
	for _, xx in { wx0 - 0.3, wx1 + 0.3, (wx0 + wx1) / 2 } do
		box(m, "Window frame", xx - 0.3, xx + 0.3, wy0, wy1, zf - 0.2, zf + 0.2, COL.wood)
	end
	local glass = box(m, "Ticket glass", wx0, wx1, wy0 + 2, wy1, zf - 0.7, zf - 0.6, COL.glass, Enum.Material.Glass)
	glass.Transparency = 0.55
	box(m, "Ticket counter", wx0 - 0.8, wx1 + 0.8, wy0 - 0.1, wy0 + 0.35, zf - 1.2, zf + 1.4, COL.plank, Enum.Material.Wood)
	box(m, "Counter bracket", wx0, wx0 + 0.4, wy0 - 1.4, wy0 - 0.1, zf, zf + 1.1, COL.wood)
	box(m, "Counter bracket", wx1 - 0.4, wx1, wy0 - 1.4, wy0 - 0.1, zf, zf + 1.1, COL.wood)
	box(m, "Back room", x0 + 1, x1 - 1, FLOOR, FLOOR + 0.2, zb + 1, zf - 1, COL.plank, Enum.Material.Wood)
	box(m, "Clerk desk", wx0, wx1, FLOOR, wy0 - 0.2, zf - 3.2, zf - 1.6, COL.wood, Enum.Material.Wood)
	box(m, "Ticket rack", wx0 + 1, wx1 - 1, wy0 + 1, wy1 - 0.5, zb + 1, zb + 1.5, COL.beam, Enum.Material.Wood)
	local inside = Instance.new("PointLight")
	inside.Color = Color3.fromRGB(255, 205, 140)
	inside.Range = 12
	inside.Brightness = 1
	inside.Parent = box(m, "Office lamp", -2601, -2599, top - 1.6, top - 1, zf - 4, zf - 2, COL.lamp, Enum.Material.SmoothPlastic)
	inside.Parent:SetAttribute("NightGlow", true)
	box(m, "Office lamp cord", -2600.1, -2599.9, top - 1, top + 2.6, zf - 3.1, zf - 2.9, COL.wood)
	-- "TICKETS" sign over the window
	local sign = box(m, "Tickets sign", wx0 - 1, wx1 + 1, wy1 + 1, wy1 + 3.2, zf + 0.05, zf + 0.45, COL.board)
	signText(sign, Enum.NormalId.Back, { { text = "TICKETS", h = 0.8 } })
	-- door on the left
	box(m, "Door", -2613.2, -2609.2, FLOOR, FLOOR + 8, zf + 0.02, zf + 0.25, COL.wood, Enum.Material.Wood)
	box(m, "Door frame", -2613.8, -2608.6, FLOOR + 8, FLOOR + 8.6, zf, zf + 0.35, COL.trim)
	box(m, "Door knob", -2610, -2609.6, FLOOR + 3.8, FLOOR + 4.2, zf + 0.25, zf + 0.5, COL.yellow, Enum.Material.Metal)
	-- timetable on the right of the window
	local tt = box(m, "Timetable", -2593.5, -2586.5, FLOOR + 3.2, FLOOR + 9.8, zf + 0.05, zf + 0.4, COL.board)
	box(m, "Timetable frame", -2594, -2586, FLOOR + 9.8, FLOOR + 10.3, zf, zf + 0.5, COL.wood)
	signText(tt, Enum.NormalId.Back, {
		{ text = "TIMETABLE", h = 0.2, color = COL.yellow },
		{ text = "PLATFORM 1", h = 0.1, font = Enum.Font.GothamBold },
		{ text = "Tung Tung Sahur's Deserted Town", h = 0.12, font = Enum.Font.GothamBold, color = Color3.fromRGB(255, 255, 255) },
		{ text = "Boards when the countdown ends", h = 0.09, font = Enum.Font.Gotham },
		{ text = "More destinations coming soon", h = 0.09, font = Enum.Font.Gotham, color = Color3.fromRGB(190, 200, 190) },
	})
	-- roof: a small gable along X with an overhang
	local roofY = top
	box(m, "Eave beam", x0 - 1.5, x1 + 1.5, roofY, roofY + 0.8, zf - 1.5, zf + 1.6, COL.beam)
	local span = (zf + 1.6) - (zb - 1)
	for _, s in { -1, 1 } do
		local cz = (zf + 1.6 + zb - 1) / 2 + s * span / 4
		part(m, "Roof", Vector3.new(x1 - x0 + 3, 0.7, span / 2 / math.cos(math.rad(24)) + 0.4), CFrame.new((x0 + x1) / 2, roofY + 0.8 + span / 4 * math.tan(math.rad(24)), cz) * CFrame.Angles(math.rad(24) * s, 0, 0), s > 0 and COL.roof or COL.roofDark)
	end
	part(m, "Ridge", Vector3.new(x1 - x0 + 3.2, 0.6, 1), CFrame.new((x0 + x1) / 2, roofY + 0.8 + span / 2 * math.tan(math.rad(24)) + 0.2, (zf + 1.6 + zb - 1) / 2), COL.roofDark)
	-- gable ends filled
	for _, xx in { x0, x1 - 1 } do
		local h = span / 2 * math.tan(math.rad(24))
		for k = 0, 3 do
			local w = span * (1 - k / 4)
			box(m, "Gable", xx, xx + 1, roofY + 0.8 + h * k / 4, roofY + 0.8 + h * (k + 1) / 4, (zf + 1.6 + zb - 1) / 2 - w / 2 + 0.5, (zf + 1.6 + zb - 1) / 2 + w / 2 - 0.5, COL.wall)
		end
	end
	return m
end

-- a canopy: posts along the given edges, beams, and a shallow roof sloping toward `slopeDir` (+1/-1 on the cross axis)
local function canopy(parent, name, x0, x1, z0, z1, alongX, floorY, eave, postsAt, slopeDir)
	local m = model(parent, name)
	local len = alongX and (x1 - x0) or (z1 - z0)
	local width = alongX and (z1 - z0) or (x1 - x0)
	local function at(a, c, y)
		if alongX then
			return Vector3.new(x0 + a, y, z0 + c)
		end
		return Vector3.new(x0 + c, y, z0 + a)
	end
	for _, c in postsAt do
		local n = math.max(1, math.ceil(len / 13))
		for i = 0, n do
			local a = math.clamp(i * len / n, 0.8, len - 0.8)
			local p = at(a, c, 0)
			part(m, "Canopy footing", Vector3.new(1.8, 0.4, 1.8), CFrame.new(p.X, floorY + 0.2, p.Z), COL.stone, Enum.Material.Concrete)
			part(m, "Canopy post", Vector3.new(1, eave - floorY, 1), CFrame.new(p.X, (floorY + eave) / 2, p.Z), COL.wood)
			-- knee braces along the run
			for _, s in { -1, 1 } do
				if (s < 0 and a > 2) or (s > 0 and a < len - 2) then
					local b = at(a + s * 1.3, c, eave - 1.3)
					local cf = CFrame.new(b.X, b.Y, b.Z) * (alongX and CFrame.Angles(0, 0, math.rad(45) * s) or CFrame.Angles(math.rad(-45) * s, 0, 0))
					part(m, "Canopy brace", Vector3.new(0.45, 3.2, 0.45), cf, COL.beam)
				end
			end
		end
		local mid = at(len / 2, c, eave + 0.4)
		part(m, "Canopy beam", alongX and Vector3.new(len, 0.8, 1.2) or Vector3.new(1.2, 0.8, len), CFrame.new(mid.X, mid.Y, mid.Z), COL.beam)
	end
	-- cross beams
	local n = math.max(1, math.ceil(len / 6.5))
	for i = 0, n do
		local a = math.clamp(i * len / n, 0.4, len - 0.4)
		local p = at(a, width / 2, eave + 1.05)
		part(m, "Canopy rafter", alongX and Vector3.new(0.6, 0.5, width + 1) or Vector3.new(width + 1, 0.5, 0.6), CFrame.new(p.X, p.Y, p.Z), COL.beam)
	end
	local tilt = math.rad(6) * slopeDir
	local c = at(len / 2, width / 2, eave + 1.75)
	local roofCf = CFrame.new(c.X, c.Y, c.Z) * (alongX and CFrame.Angles(tilt, 0, 0) or CFrame.Angles(0, 0, -tilt))
	part(m, "Canopy roof", alongX and Vector3.new(len + 1.6, 0.6, width + 0.8) or Vector3.new(width + 0.8, 0.6, len + 1.6), roofCf, COL.roof)
	part(m, "Canopy fascia", alongX and Vector3.new(len + 1.6, 0.9, 0.3) or Vector3.new(0.3, 0.9, len + 1.6), roofCf * (alongX and CFrame.new(0, -0.4, (width + 0.8) / 2) or CFrame.new((width + 0.8) / 2, -0.4, 0)), COL.roofDark)
	part(m, "Canopy fascia", alongX and Vector3.new(len + 1.6, 0.9, 0.3) or Vector3.new(0.3, 0.9, len + 1.6), roofCf * (alongX and CFrame.new(0, -0.4, -(width + 0.8) / 2) or CFrame.new(-(width + 0.8) / 2, -0.4, 0)), COL.roofDark)
	return m
end

-- the stepped forest ground behind the station: the first row (z -90..-78) is lowered to ground level, and the
-- second row (z -102..-90) is cut back behind the concourse so it reads as a bank with a stone retaining wall.
-- The old size/position are kept in ClaudeOldSize / ClaudeOldPosition attributes.
local function shapeBank(lobby, root)
	local forest = lobby:FindFirstChild("07_ForestSurroundings")
	if not forest then
		return
	end
	local walls = model(root, "Retaining wall")
	for _, d in forest:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "SteppedForestGround" and d.Position.X > -2642 and d.Position.X < -2522 then
			local oldSize = d:GetAttribute("ClaudeOldSize") or d.Size
			local oldPos = d:GetAttribute("ClaudeOldPosition") or d.Position
			local bottom = oldPos.Y - oldSize.Y / 2
			local top = oldPos.Y + oldSize.Y / 2
			if math.abs(oldPos.Z + 84) < 1 and d.Position.X < -2534 and top > 6 then
				d:SetAttribute("ClaudeOldSize", oldSize)
				d:SetAttribute("ClaudeOldPosition", oldPos)
				d.Size = Vector3.new(oldSize.X, 5 - bottom, oldSize.Z)
				d.Position = Vector3.new(oldPos.X, (5 + bottom) / 2, oldPos.Z)
				d:SetAttribute("ClaudeFixed", "Nov 19: lowered to ground level for the concourse behind the station")
			elseif math.abs(oldPos.Z + 96) < 1 and top > 8 and oldPos.X < -2546 then -- east of here the railway (LobbyTrain) takes over
				local face = -90
				if oldPos.X > -2630 and oldPos.X < -2582 then
					-- cut back behind the concourse and the ticket office
					d:SetAttribute("ClaudeOldSize", oldSize)
					d:SetAttribute("ClaudeOldPosition", oldPos)
					local z0, z1 = oldPos.Z - oldSize.Z / 2, -97.6
					d.Size = Vector3.new(oldSize.X, oldSize.Y, z1 - z0)
					d.Position = Vector3.new(oldPos.X, oldPos.Y, (z0 + z1) / 2)
					d:SetAttribute("ClaudeFixed", "Nov 19: cut back for the concourse behind the station")
					face = -97.6
				end
				local x0, x1 = oldPos.X - oldSize.X / 2, oldPos.X + oldSize.X / 2
				box(walls, "Retaining wall", x0, x1, 4.6, top - 0.35, face, face + 0.9, COL.stone, Enum.Material.Slate)
				box(walls, "Wall coping", x0, x1, top - 0.35, top + 0.25, face - 0.1, face + 1.1, COL.trim, Enum.Material.Slate)
			end
		end
	end
	-- the step between the cut-back bank and the untouched one
	box(walls, "Retaining wall", -2582.9, -2582, 4.6, 28, -97.6, -90, COL.stone, Enum.Material.Slate)
end

function Concourse.Build()
	local lobby = workspace:WaitForChild("StationLobby")
	local fixes = lobby:FindFirstChild("ClaudeLobbyFixes") or Instance.new("Model")
	fixes.Name = "ClaudeLobbyFixes"
	fixes.Parent = lobby
	local old = fixes:FindFirstChild("Concourse")
	if old then
		old:Destroy()
	end
	local root = model(fixes, "Concourse")
	local moved = clearArea(lobby)
	shapeBank(lobby, root)
	task.wait()

	-- floors
	local floors = model(root, "Floors")
	local c = CONCOURSE
	box(floors, "Concourse floor", c[1], c[2], FLOOR - 1.5, FLOOR, c[3], c[4], COL.pave)
	box(floors, "Concourse border", c[1] - 1, c[1], FLOOR - 1.5, FLOOR + 0.3, c[3] - 1, c[4], COL.stone, Enum.Material.Slate)
		-- walkway: a gentle ramp from the concourse up to the platform planks
	local w = WALKWAY
	local wlen = w[2] - w[1]
	local rise = DECK - FLOOR
	local ang = math.atan2(rise, wlen)
	part(floors, "Walkway ramp", Vector3.new(wlen / math.cos(ang) + 0.2, 1, w[4] - w[3]), CFrame.new((w[1] + w[2]) / 2, (FLOOR + DECK) / 2 - 0.5, (w[3] + w[4]) / 2) * CFrame.Angles(0, 0, ang), COL.pave)
	box(floors, "Walkway kerb", w[1], w[2], FLOOR - 1.5, DECK + 0.3, w[3] - 1, w[3], COL.stone, Enum.Material.Slate)
	-- the platform runs on north: planks like the old ones, on a stone base
	local e = EXTENSION
	box(floors, "Platform base", e[1], e[2], FLOOR - 1.5, DECK - 1.17, e[3], e[4], COL.stone, Enum.Material.Concrete)
	local pz = e[4]
	while pz > e[3] do
		local z0 = math.max(e[3], pz - 2.196)
		box(floors, "Platform plank", e[1], e[2], DECK - 1.17, DECK, z0 + 0.05, pz - 0.05, COL.plank)
		pz = z0
	end
	box(floors, "Platform end kerb", e[1], e[2] + 0.4, FLOOR - 1.5, DECK + 0.3, e[3] - 1, e[3], COL.stone, Enum.Material.Slate)
	-- yellow safety stripe along the track edge of the new stretch
	box(floors, "Platform edge stripe", e[2] - 0.9, e[2] - 0.1, DECK, DECK + 0.05, e[3], e[4], COL.yellow)

	-- covered walkway + platform canopy (one L of roof)
	canopy(root, "Walkway canopy", w[1], w[2] - 1, w[3], w[4], true, FLOOR, FLOOR + 12, { 1, w[4] - w[3] - 1 }, -1)
	canopy(root, "Platform canopy", e[1], e[2], e[3], e[4] - 2, false, DECK, DECK + 10.5, { e[2] - e[1] - 1.2 }, 1) -- the west side rests on the station wall and the walkway canopy

	-- the concourse itself
	local cc = model(root, "Concourse")
	ticketOffice(cc)
	bench(cc, CFrame.new(-2620.5, FLOOR, -75) * CFrame.Angles(0, math.rad(-90), 0))
	bench(cc, CFrame.new(-2620.5, FLOOR, -83) * CFrame.Angles(0, math.rad(-90), 0))
	bench(cc, CFrame.new(-2617, FLOOR, -69.6))
	lamp(cc, -2622.5, -69.5, FLOOR, 9)
	lamp(cc, -2621, -88, FLOOR, 9)
	lamp(cc, -2579, -88, FLOOR, 9)
	-- a low rail along the forest edge
	for _, z in { -70, -77, -84, -91, -96.6 } do
		box(cc, "Rail post", c[1] - 0.8, c[1] + 0.2, FLOOR, FLOOR + 3.4, z - 0.4, z + 0.4, COL.wood)
	end
	box(cc, "Rail", c[1] - 0.7, c[1] + 0.1, FLOOR + 2.8, FLOOR + 3.3, -97, -68, COL.beam)
	-- "PLATFORM 1" sign hanging at the walkway entrance, pointing right (east)
	local sign = box(cc, "Platform sign", -2575.8, -2575.4, FLOOR + 8.4, FLOOR + 10.6, -82, -71.5, COL.board)
	signText(sign, Enum.NormalId.Left, { { text = "PLATFORM 1  \u{2192}", h = 0.8 } })
	for _, z in { -80.5, -73 } do
		box(cc, "Sign hanger", -2575.75, -2575.45, FLOOR + 10.6, FLOOR + 12.8, z - 0.15, z + 0.15, COL.board)
	end
	-- a second "PLATFORM 1" sign on the platform canopy so the end of the platform reads as a platform
	local ps = box(cc, "Platform end sign", -2551.5, -2536.5, DECK + 8.2, DECK + 10.2, -80.3, -79.9, COL.board)
	for _, x in { -2549, -2539 } do
		box(cc, "Sign hanger", x - 0.15, x + 0.15, DECK + 10.2, DECK + 11.6, -80.25, -79.95, COL.board)
	end
	signText(ps, Enum.NormalId.Back, { { text = "PLATFORM 1", h = 0.8 } })
	signText(ps, Enum.NormalId.Front, { { text = "PLATFORM 1", h = 0.8 } })

	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Claude", "Nov 19 lobby brief item 3b: concourse")
		end
	end
	return string.format("concourse built (%d pines moved aside, %d parts)", moved, #root:GetDescendants())
end

return Concourse
