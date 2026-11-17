-- Brainrot Rush HUD, redesigned by Claude (Nov 2026, user request) in the arcade style of Client/UI/Theme:
-- chunky FredokaOne lettering, rounded panels with ink outlines, lime = health, gold = XP, coral/orange =
-- danger, always with an icon or words as well as the colour.
-- Rebuilt from Carlos's MatchHUD with the same live values and behaviour: weapon select (one-weapon
-- loadout), reload, audio toggles, key 1 to equip, Esc to close, level-up / unlock messages.
--   Lobby: BOARD TRAIN (the existing AFK switch, on board by default) with the departure countdown;
--          Map / Weapons / Progress / Audio with bold icons; level + XP in one compact panel; top centre
--          left clear.
--   Match: countdown near the top; a big WAVE N pops in with a bounce and shrinks into a small label;
--          brainrots left per kind (top-left, pictures + numbers, no box); health bar with number; big
--          ammo numbers with a RELOADING bar; one equipped-weapon slot.
--   Phone: its own layout that keeps clear of the thumbstick (bottom-left) and jump / fire buttons
--          (bottom-right).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")

local SharedNet = require(RS:WaitForChild("Shared"):WaitForChild("Net"))
local sharedWeapons = require(RS.Shared.Config.Weapons)
local UI = script.Parent:WaitForChild("Client"):WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Layout = require(UI:WaitForChild("Layout"))
local P = Theme.Palette

local player = Players.LocalPlayer
local status = RS:WaitForChild("MatchStatus")
local selectWeapon = RS:WaitForChild("SelectWeapon")
local previews = RS:WaitForChild("WeaponPreviews")
local configurations = RS:WaitForChild("WeaponConfigs")
local lobbyRemote = RS:WaitForChild("LobbyControls", 10)

local ids = { "StarterSMG", "CompactUzi", "PumpShotgun", "HarpoonGun", "Musket", "Crossbow", "DualGlocks", "ShotgunRevolver", "PaintballMarker" }
local configs = {}
for _, id in ids do
	configs[id] = require(configurations:WaitForChild(id))
end
local sharedAmmo = {}
SharedNet.get("AmmoSync").OnClientEvent:Connect(function(id, amount, reloading)
	sharedAmmo[id] = { ammo = amount, reloading = reloading }
end)

local REDUCED = function()
	return GuiService.ReducedMotionEnabled
end

---------------------------------------------------------------------------------------------------
-- Canvas: a design-sized frame scaled to the screen (bigger design units on phones so text stays big)

local gui = Instance.new("ScreenGui")
gui.Name = "BrainrotRushHUD"
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Layout.applySafeInsets(gui)
gui.Parent = player:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Name = "Canvas"
root.BackgroundTransparency = 1
root.Parent = gui
local canvasScale = Instance.new("UIScale")
canvasScale.Parent = root
local phone = false

---------------------------------------------------------------------------------------------------
-- Building blocks

local function corner(object, radius)
	Theme.corner(object, radius)
end
local function text(parent, name, value, role, color, align)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Text = value
	Theme.styleText(t, role, false, color)
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Parent = parent
	return t
end
local function frame(parent, name, size, color, transparency)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.BackgroundColor3 = color or P.HudShade
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
local function panel(parent, name, size, light)
	local f = frame(parent, name, size, if light then P.Cream else P.HudShade, if light then 0 else Theme.HudShadeTransparency)
	corner(f, Theme.CornerHud)
	Theme.inkBorder(f)
	return f
end
-- A quick bounce in (scale 0 -> 1.15 -> 1). Skipped when the player prefers reduced motion.
local function pop(object, from)
	local s = object:FindFirstChild("PopScale") or Instance.new("UIScale")
	s.Name = "PopScale"
	s.Parent = object
	if REDUCED() then
		s.Scale = 1
		return
	end
	s.Scale = from or 0.4
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
-- Chunky arcade button: coloured face, ink outline, squashes when pressed.
-- Claude: no darker lip along the bottom any more (user: "buttons that have a line at the bottom").
local function chunky(parent, name, size, color, callback)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.Size = size
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Parent = parent
	corner(b, Theme.CornerButton)
	Theme.inkBorder(b)
	local s = Instance.new("UIScale")
	s.Name = "PressScale"
	s.Parent = b
	-- Claude (Nov 2026 polish): eased press / hover instead of a snap.
	local function ease(to, t)
		TweenService:Create(s, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = to }):Play()
	end
	b.MouseButton1Down:Connect(function()
		ease(0.93, 0.06)
	end)
	b.MouseButton1Up:Connect(function()
		ease(1.04, 0.1)
	end)
	b.MouseEnter:Connect(function()
		if not UIS.TouchEnabled or UIS.MouseEnabled then
			ease(1.04, 0.1)
		end
	end)
	b.MouseLeave:Connect(function()
		ease(1, 0.12)
	end)
	if callback then
		b.Activated:Connect(callback)
	end
	return b
end
local function setButtonColor(b, color)
	b.BackgroundColor3 = color
	local lip = b:FindFirstChild("Lip")
	if lip then
		lip.BackgroundColor3 = color:Lerp(P.Ink, 0.3)
	end
end

-- Simple drawn icons (no image assets): built from rounded bars in a 36x36 box.
local function icon(parent, kind, color, size)
	local box = frame(parent, "Icon", UDim2.fromOffset(36, 36), Color3.new(), 1)
	local s = Instance.new("UIScale")
	s.Scale = (size or 36) / 36
	s.Parent = box
	local function shape(x, y, w, h, rotation, c, round)
		local f = frame(box, "Bit", UDim2.fromOffset(w, h), c or color)
		f.Position = UDim2.fromOffset(x, y)
		f.Rotation = rotation or 0
		corner(f, round or 2)
		return f
	end
	local function line(x1, y1, x2, y2, width, c)
		local d = Vector2.new(x2 - x1, y2 - y1)
		local f = shape((x1 + x2) / 2, (y1 + y2) / 2, d.Magnitude, width or 3, math.deg(math.atan2(d.Y, d.X)), c)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	if kind == "MAP" then
		line(3, 8, 12, 4)
		line(12, 4, 24, 9)
		line(24, 9, 33, 5)
		line(3, 8, 3, 30)
		line(3, 30, 12, 26)
		line(12, 26, 24, 31)
		line(24, 31, 33, 27)
		line(33, 5, 33, 27)
		line(12, 4, 12, 26)
		line(24, 9, 24, 31)
	elseif kind == "WEAPONS" then
		shape(3, 9, 29, 9, -8)
		shape(12, 16, 8, 16, 15)
		shape(26, 7, 8, 5, -8)
	elseif kind == "PROGRESS" then
		shape(4, 22, 7, 11)
		shape(14, 15, 7, 18)
		shape(24, 7, 7, 26)
	elseif kind == "AUDIO" then
		shape(3, 12, 8, 12)
		shape(10, 7, 7, 22)
		line(21, 12, 25, 15)
		line(25, 15, 25, 22)
		line(25, 22, 21, 25)
		line(27, 6, 33, 12)
		line(33, 12, 33, 25)
		line(33, 25, 27, 31)
	elseif kind == "HEART" then
		local a = shape(4, 6, 15, 15, 0, nil, 8)
		local b = shape(17, 6, 15, 15, 0, nil, 8)
		local c = shape(9, 11, 18, 18, 45, nil, 3)
		a.ZIndex, b.ZIndex, c.ZIndex = 2, 2, 2
	elseif kind == "STAR" then
		shape(8, 8, 20, 20, 0, nil, 3)
		shape(8, 8, 20, 20, 45, nil, 3)
	elseif kind == "TRAIN" then
		shape(2, 12, 22, 15, 0, nil, 3)
		shape(22, 6, 12, 21, 0, nil, 3)
		shape(6, 6, 5, 7)
		shape(25, 9, 6, 6, 0, P.Cream)
		shape(4, 25, 9, 9, 0, P.Ink, 5)
		shape(20, 25, 9, 9, 0, P.Ink, 5)
	elseif kind == "CHECK" then
		line(6, 19, 14, 27, 5)
		line(14, 27, 30, 9, 5)
	elseif kind == "LOCK" then
		shape(7, 16, 22, 17, 0, nil, 4)
		local hoop = shape(11, 4, 14, 16, 0, nil, 7)
		hoop.BackgroundTransparency = 1
		local st = Instance.new("UIStroke")
		st.Thickness = 3.5
		st.Color = color
		st.Parent = hoop
	elseif kind == "AMMO" then
		for i = 0, 2 do
			shape(5 + i * 10, 10, 7, 20, 0, nil, 3)
			shape(5 + i * 10, 6, 7, 7, 0, nil, 4)
		end
	elseif kind == "CLOSE" then
		line(9, 9, 27, 27, 5)
		line(27, 9, 9, 27, 5)
	end
	box.Parent = parent
	return box
end

local function gunPreview(parent, id, size)
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = id .. "Preview"
	viewport.Size = size
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(200, 204, 211)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.LightDirection = Vector3.new(-1, -1, -2)
	viewport.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local model = previews:WaitForChild(id):Clone()
	model.Parent = world
	local cf, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	local view = CFrame.lookAt(cf.Position + (if id == "Crossbow" then Vector3.new(1, 0.85, 0.7) else Vector3.new(1, 0.22, 0.28)), cf.Position)
	local function extent(axis)
		return (math.abs(axis:Dot(cf.RightVector)) * extents.X + math.abs(axis:Dot(cf.UpVector)) * extents.Y + math.abs(axis:Dot(cf.LookVector)) * extents.Z) * 0.5
	end
	local tangent = math.tan(math.rad(camera.FieldOfView * 0.5))
	local aspect = size.X.Offset / math.max(size.Y.Offset, 1)
	local distance = (math.max(extent(view.RightVector) / (tangent * aspect), extent(view.UpVector) / tangent) + extent(view.LookVector)) * 1.12
	camera.CFrame = CFrame.lookAt(cf.Position - view.LookVector * distance, cf.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

---------------------------------------------------------------------------------------------------
-- LOBBY: menu column, level + XP, BOARD TRAIN

local menuColors = { MAP = P.Sky, WEAPONS = P.Orange, PROGRESS = P.Gold, AUDIO = P.SkyDark }
local menuNames = { MAP = "Map", WEAPONS = "Weapons", PROGRESS = "Progress", AUDIO = "Audio" }
local menuOrder = { "MAP", "WEAPONS", "PROGRESS", "AUDIO" }
local menuButtons = {}
local openPage -- defined with the menu panel below
local showDetails -- defined with the weapons page below

-- Claude: icon-only buttons in their colours; hovering (or touching, on phones) shows the name beside them.
local tooltip = panel(root, "Tooltip", UDim2.fromOffset(130, 40))
tooltip.ZIndex = 20
tooltip.Visible = false
local tooltipText = text(tooltip, "Label", "Weapons", "Small", P.White)
tooltipText.Size = UDim2.fromScale(1, 1)
local tipToken = 0
local function showTip(b, label, seconds)
	tipToken += 1
	local token = tipToken
	local s = math.max(canvasScale.Scale, 0.01)
	local at = (b.AbsolutePosition - root.AbsolutePosition) / s
	tooltipText.Text = label
	tooltip.Position = UDim2.fromOffset(at.X + b.Size.X.Offset + 10, at.Y + (b.Size.Y.Offset - 40) / 2)
	tooltip.Visible = true
	if seconds then
		task.delay(seconds, function()
			if tipToken == token then
				tooltip.Visible = false
			end
		end)
	end
end
local function hideTip()
	tipToken += 1
	tooltip.Visible = false
end

for _, name in menuOrder do
	local b = chunky(root, "Open" .. name, UDim2.fromOffset(78, 78), menuColors[name], function()
		hideTip()
		openPage(name)
	end)
	local ic = icon(b, name, P.White, 50)
	ic.Position = UDim2.fromOffset(14, 14)
	b.MouseEnter:Connect(function()
		showTip(b, menuNames[name])
	end)
	b.MouseLeave:Connect(hideTip)
	b.SelectionGained:Connect(function()
		showTip(b, menuNames[name])
	end)
	b.SelectionLost:Connect(hideTip)
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			showTip(b, menuNames[name], 1.2)
		end
	end)
	menuButtons[name] = b
end

-- Level + XP: gold star badge with the level, gold XP bar and numbers.
local xpPanel = panel(root, "Experience", UDim2.fromOffset(260, 66))
local badge = frame(xpPanel, "LevelBadge", UDim2.fromOffset(56, 56), P.Gold)
badge.Position = UDim2.fromOffset(5, 5)
corner(badge, 28)
Theme.inkBorder(badge, 3)
local badgeLv = text(badge, "LV", "LV", "Micro", P.Ink)
badgeLv.Size = UDim2.fromOffset(56, 14)
badgeLv.Position = UDim2.fromOffset(0, 6)
badgeLv:FindFirstChild("TextStroke").Thickness = 0
local levelLabel = text(badge, "Level", "1", "HudNumber")
levelLabel.Size = UDim2.fromOffset(56, 30)
levelLabel.Position = UDim2.fromOffset(0, 19)
local xpCaption = text(xpPanel, "Caption", "XP", "Caption", P.Gold, Enum.TextXAlignment.Left)
xpCaption.Position = UDim2.fromOffset(70, 6)
xpCaption.Size = UDim2.fromOffset(180, 18)
local xpTrack = frame(xpPanel, "XPTrack", UDim2.fromOffset(180, 22), P.Ink)
xpTrack.Position = UDim2.fromOffset(70, 30)
corner(xpTrack, 11)
Theme.inkBorder(xpTrack, 2)
local xpFill = frame(xpTrack, "Fill", UDim2.fromScale(0, 1), P.Gold)
corner(xpFill, 11)
local xpLabel = text(xpTrack, "Value", "0 / 50", "Micro")
xpLabel.Size = UDim2.fromScale(1, 1)
xpLabel.ZIndex = 2

-- BOARD TRAIN: green and ticked when on board (the default), orange when stepped off.
local afk = player:GetAttribute("AFK") == true
local board = chunky(root, "BoardTrain", UDim2.fromOffset(320, 92), P.Lime, function()
	if lobbyRemote then
		lobbyRemote:FireServer("SetAFK", not afk)
	end
end)
local trainIcon = icon(board, "TRAIN", P.White, 50)
trainIcon.Position = UDim2.fromOffset(14, 18)
local boardTitle = text(board, "Title", "ON BOARD", "CardTitle", P.White, Enum.TextXAlignment.Left)
boardTitle.Position = UDim2.fromOffset(78, 8)
boardTitle.Size = UDim2.fromOffset(200, 42)
local boardCheck = icon(board, "CHECK", P.White, 34)
boardCheck.Position = UDim2.fromOffset(270, 12)
local boardSub = text(board, "Subtitle", "Train leaves in 20", "Small", P.White, Enum.TextXAlignment.Left)
boardSub.Position = UDim2.fromOffset(78, 50)
boardSub.Size = UDim2.fromOffset(230, 24)
local function refreshBoard()
	afk = player:GetAttribute("AFK") == true
	setButtonColor(board, if afk then P.Orange else P.Lime)
	boardTitle.Text = if afk then "BOARD TRAIN" else "ON BOARD"
	boardCheck.Visible = not afk
	pop(board, 0.85)
end
player:GetAttributeChangedSignal("AFK"):Connect(refreshBoard)
refreshBoard()

---------------------------------------------------------------------------------------------------
-- MATCH: top countdown / wave label, WAVE pop, brainrots left, health, ammo, weapon slot

local topPill = panel(root, "WaveStatus", UDim2.fromOffset(300, 54))
topPill.AnchorPoint = Vector2.new(0.5, 0)
local topCaption = text(topPill, "Caption", "WAVE 1 STARTS IN", "Small", P.Cream)
topCaption.Size = UDim2.new(1, -60, 1, 0)
topCaption.Position = UDim2.fromOffset(10, 0)
local countBadge = frame(topPill, "Count", UDim2.fromOffset(46, 46), P.Gold)
countBadge.AnchorPoint = Vector2.new(1, 0.5)
countBadge.Position = UDim2.new(1, -5, 0.5, 0)
corner(countBadge, 23)
Theme.inkBorder(countBadge, 3)
local countText = text(countBadge, "Number", "5", "HudNumber")
countText.Size = UDim2.fromScale(1, 1)

local wavePop = text(root, "WavePop", "WAVE 1", "Headline", P.Gold)
wavePop.AnchorPoint = Vector2.new(0.5, 0.5)
wavePop.Size = UDim2.fromOffset(600, 90)
wavePop.TextSize = 84
wavePop:FindFirstChild("TextStroke").Thickness = 5
wavePop.Visible = false
local wavePopScale = Instance.new("UIScale")
wavePopScale.Parent = wavePop

-- Brainrots left: one picture + number per kind, no background box.
local tally = frame(root, "BrainrotsLeft", UDim2.fromOffset(420, 60), Color3.new(), 1)
local tallyLayout = Instance.new("UIListLayout")
tallyLayout.FillDirection = Enum.FillDirection.Horizontal
tallyLayout.Padding = UDim.new(0, 6)
tallyLayout.SortOrder = Enum.SortOrder.LayoutOrder
tallyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tallyLayout.Parent = tally
local tallyEntries = {} -- kind -> { holder, count }
local KIND_ORDER = { FrigoCamello = 1, UvanitoPecorarito = 2, Crocodilo = 3, UdinDinDinDun = 4, PentoloneRimbombo = 5, LiriliLarila = 6, LaVacaSaturnita = 7 }

local function enemyPicture(kind, parent)
	local icons = RS:FindFirstChild("EnemyIcons")
	local source = icons and icons:FindFirstChild(kind)
	if not source then
		return nil
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Picture"
	viewport.Size = UDim2.fromOffset(52, 52)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 190, 190)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.LightDirection = Vector3.new(-0.6, -1, -0.8)
	viewport.Parent = parent
	local model = source:Clone()
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag)
	end
	model.Parent = viewport
	local cf, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local look = model.PrimaryPart and model.PrimaryPart.CFrame.LookVector or Vector3.new(0, 0, -1)
	local dir = (look + Vector3.new(0, 0.25, 0) + model:GetPivot().RightVector * 0.45).Unit
	local radius = size.Magnitude * 0.5
	camera.CFrame = CFrame.lookAt(cf.Position + dir * radius / math.tan(math.rad(15)) * 0.95, cf.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

local function tallyEntry(kind)
	local entry = tallyEntries[kind]
	if entry then
		return entry
	end
	local holder = frame(tally, kind, UDim2.fromOffset(96, 56), Color3.new(), 1)
	holder.LayoutOrder = KIND_ORDER[kind] or 10
	local picture = enemyPicture(kind, holder)
	if picture then
		picture.Position = UDim2.fromOffset(0, 2)
	end
	local count = text(holder, "Count", "0", "HudNumber", P.White, Enum.TextXAlignment.Left)
	count.Position = UDim2.fromOffset(52, 10)
	count.Size = UDim2.fromOffset(44, 36)
	entry = { holder = holder, count = count, last = -1 }
	tallyEntries[kind] = entry
	return entry
end

-- Health + XP (Claude, Nov 2026 polish): heart + number + lime bar with a white "damage ghost" that drains
-- after a hit.
local function gloss(fill)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	g.Parent = fill
end
local function barTo(fill, ratio, duration)
	TweenService:Create(fill, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(ratio, 1) }):Play()
end
local hp = panel(root, "Health", UDim2.fromOffset(420, 56))
local heart = icon(hp, "HEART", P.Lime, 40)
heart.Position = UDim2.fromOffset(10, 8)
local hpLabel = text(hp, "Value", "100", "HudNumber", P.White, Enum.TextXAlignment.Left)
hpLabel.Position = UDim2.fromOffset(58, 9)
hpLabel.Size = UDim2.fromOffset(64, 38)
local hpTrack = frame(hp, "Track", UDim2.fromOffset(284, 26), P.Ink)
hpTrack.Position = UDim2.fromOffset(124, 15)
corner(hpTrack, 13)
Theme.inkBorder(hpTrack, 2)
local hpGhost = frame(hpTrack, "Ghost", UDim2.fromScale(1, 1), P.White)
corner(hpGhost, 13)
local hpFill = frame(hpTrack, "Fill", UDim2.fromScale(1, 1), P.Lime)
hpFill.ZIndex = 2
corner(hpFill, 13)
gloss(hpFill)
local hpLow = text(hpTrack, "Low", "LOW!", "Micro", P.White)
hpLow.Size = UDim2.fromScale(1, 1)
hpLow.ZIndex = 3
hpLow.Visible = false
local function layoutVitals(width)
	hp.Size = UDim2.fromOffset(width, 56)
	hpTrack.Size = UDim2.fromOffset(width - 136, 26)
end

-- Damage vignette: four soft red edges that flash on a hit and breathe while health is low.
local vignetteGui = Instance.new("ScreenGui")
vignetteGui.Name = "DamageVignette"
vignetteGui.IgnoreGuiInset = true
vignetteGui.ScreenInsets = Enum.ScreenInsets.None
vignetteGui.DisplayOrder = 5
vignetteGui.ResetOnSpawn = false
vignetteGui.Parent = player.PlayerGui
local vignetteEdges = {}
for _, e in { { 0, 0, 1, 0.24, 90 }, { 0, 0.76, 1, 0.24, 270 }, { 0, 0, 0.15, 1, 0 }, { 0.85, 0, 0.15, 1, 180 } } do
	local f = frame(vignetteGui, "Edge", UDim2.fromScale(e[3], e[4]), P.LowHpVignette, 1)
	f.Position = UDim2.fromScale(e[1], e[2])
	local g = Instance.new("UIGradient")
	g.Rotation = e[5]
	g.Transparency = NumberSequence.new(0, 1)
	g.Parent = f
	table.insert(vignetteEdges, f)
end
local function setVignette(target, duration, style)
	for _, f in vignetteEdges do
		TweenService:Create(f, TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = target }):Play()
	end
end
local flashUntil = 0
local function hitFlash(strength)
	if REDUCED() then
		return
	end
	flashUntil = os.clock() + 0.45
	for _, f in vignetteEdges do
		f.BackgroundTransparency = 1 - strength
	end
	setVignette(1, 0.45)
	hp.Rotation = -2.5
	TweenService:Create(hp, TweenInfo.new(0.4, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
end

-- "+30 XP" floaters that appear under the level / XP panel and fly up into it.
local function floatText(message, color)
	local t = text(xpPanel, "Floater", message, "Body", color, Enum.TextXAlignment.Right)
	t.AnchorPoint = Vector2.new(1, 0)
	t.Size = UDim2.fromOffset(220, 28)
	t.Position = UDim2.new(1, -10, 1, 40)
	t.ZIndex = 5
	pop(t, 0.5)
	if REDUCED() then
		t.Position = UDim2.new(1, -10, 1, 8)
		task.delay(0.9, function()
			t:Destroy()
		end)
		return
	end
	TweenService:Create(t, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(1, -10, 1, 4) }):Play()
	local fade = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6)
	TweenService:Create(t, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(t:FindFirstChild("TextStroke"), fade, { Transparency = 1 }):Play()
	task.delay(1.05, function()
		t:Destroy()
	end)
end

-- Boss bar: name + big coral bar under the wave label while a boss is alive.
local BOSS_KINDS = { LiriliLarila = true, LaVacaSaturnita = true }
local bossBar = panel(root, "BossBar", UDim2.fromOffset(480, 60))
bossBar.AnchorPoint = Vector2.new(0.5, 0)
bossBar.Visible = false
local bossName = text(bossBar, "Name", "BOSS", "Small", P.Coral)
bossName.Position = UDim2.fromOffset(0, 4)
bossName.Size = UDim2.new(1, 0, 0, 22)
local bossTrack = frame(bossBar, "Track", UDim2.new(1, -24, 0, 22), P.Ink)
bossTrack.Position = UDim2.fromOffset(12, 30)
corner(bossTrack, 11)
Theme.inkBorder(bossTrack, 2)
local bossGhost = frame(bossTrack, "Ghost", UDim2.fromScale(1, 1), P.White)
corner(bossGhost, 11)
local bossFill = frame(bossTrack, "Fill", UDim2.fromScale(1, 1), P.Coral)
bossFill.ZIndex = 2
corner(bossFill, 11)
gloss(bossFill)
local bossValue = text(bossTrack, "Value", "", "Micro", P.White)
bossValue.Size = UDim2.fromScale(1, 1)
bossValue.ZIndex = 3

-- Wave progress: a thin gold bar inside the wave label that fills as the wave is cleared.
local waveTrack = frame(topPill, "Progress", UDim2.new(1, -28, 0, 8), P.Ink)
waveTrack.AnchorPoint = Vector2.new(0.5, 1)
waveTrack.Position = UDim2.new(0.5, 0, 1, -7)
corner(waveTrack, 4)
local waveFill = frame(waveTrack, "Fill", UDim2.fromScale(0, 1), P.Gold)
corner(waveFill, 4)
gloss(waveFill)

-- Ammo: weapon name, big numbers, RELOADING bar.
local ammo = panel(root, "Ammo", UDim2.fromOffset(280, 104))
local ammoIcon = icon(ammo, "AMMO", P.Gold, 32)
ammoIcon.Position = UDim2.fromOffset(12, 34)
local ammoName = text(ammo, "Name", "STARTER SMG", "Caption", P.Gold, Enum.TextXAlignment.Left)
ammoName.Position = UDim2.fromOffset(12, 6)
ammoName.Size = UDim2.fromOffset(256, 20)
local ammoCount = text(ammo, "Count", "30", "Headline", P.White, Enum.TextXAlignment.Left)
ammoCount.RichText = true
ammoCount.Position = UDim2.fromOffset(52, 22)
ammoCount.Size = UDim2.fromOffset(216, 50)
ammoCount.TextSize = 46
local reloadBar = frame(ammo, "Reload", UDim2.new(1, -24, 0, 22), P.Ink)
reloadBar.Position = UDim2.fromOffset(12, 74)
corner(reloadBar, 11)
local reloadFill = frame(reloadBar, "Fill", UDim2.fromScale(0, 1), P.Orange)
corner(reloadFill, 11)
local reloadText = text(reloadBar, "Label", "R  RELOAD", "Micro", P.Cream)
reloadText.Size = UDim2.fromScale(1, 1)
reloadText.ZIndex = 2
local reloadButton = Instance.new("TextButton")
reloadButton.Name = "ReloadHit"
reloadButton.Text = ""
reloadButton.BackgroundTransparency = 1
reloadButton.Size = UDim2.fromScale(1, 1)
reloadButton.ZIndex = 3
reloadButton.Parent = reloadBar
reloadButton.Activated:Connect(function()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local remote = tool and tool:FindFirstChild("SMGAction")
	if remote then
		remote:FireServer("Reload")
	elseif tool and sharedWeapons[tool:GetAttribute("WeaponId")] then
		SharedNet.get("Reload"):FireServer(tool:GetAttribute("WeaponId"))
	end
end)

-- One equipped-weapon slot.
local slot = chunky(root, "WeaponSlot", UDim2.fromOffset(176, 104), P.HudShade, function()
	openPage("WEAPONS") -- Claude: tap the gun to switch weapons mid-match (key 1 still equips)
end)
slot.BackgroundTransparency = 0.15
local slotKey = frame(slot, "Key", UDim2.fromOffset(26, 26), P.Gold)
slotKey.Position = UDim2.fromOffset(6, 6)
corner(slotKey, 8)
Theme.inkBorder(slotKey, 2)
text(slotKey, "One", "1", "Small", P.Ink).Size = UDim2.fromScale(1, 1)
local slotPreviews = {}
for _, id in ids do
	slotPreviews[id] = gunPreview(slot, id, UDim2.fromOffset(150, 56))
	slotPreviews[id].Position = UDim2.fromOffset(13, 14)
end
local slotName = text(slot, "WeaponName", "STARTER SMG", "Caption", P.White)
slotName.Position = UDim2.fromOffset(4, 70)
slotName.Size = UDim2.fromOffset(168, 22)

---------------------------------------------------------------------------------------------------
-- MENU PANEL: Map / Weapons / Progress / Audio

local shade = frame(root, "MenuShade", UDim2.fromScale(1, 1), Color3.new(), 0.5)
shade.Visible = false
local menu = panel(root, "Menu", UDim2.fromOffset(720, 460), true)
menu.AnchorPoint = Vector2.new(0.5, 0.5)
local menuScale = Instance.new("UIScale") -- Claude: menu a size up from the rest of the HUD
menuScale.Scale = 1.08
menuScale.Parent = menu
menu.Visible = false
local header = frame(menu, "Header", UDim2.new(1, 0, 0, 62), P.Sky)
corner(header, Theme.CornerHud)
local headerSquare = frame(header, "Square", UDim2.new(1, 0, 0, 14), P.Sky)
headerSquare.Position = UDim2.new(0, 0, 1, -14)
local headerIconHolder = frame(header, "IconHolder", UDim2.fromOffset(44, 44), Color3.new(), 1)
headerIconHolder.Position = UDim2.fromOffset(14, 9)
local menuTitle = text(header, "Title", "WEAPONS", "CardTitle", P.White, Enum.TextXAlignment.Left)
menuTitle.Position = UDim2.fromOffset(66, 8)
menuTitle.Size = UDim2.fromOffset(400, 46)
local closeMenu -- defined with openPage below
local close = chunky(header, "Close", UDim2.fromOffset(46, 46), P.Coral, function()
	closeMenu()
end)
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -10, 0, 8)
icon(close, "CLOSE", P.White, 30).Position = UDim2.fromOffset(8, 6)

local pages = {}
for _, name in menuOrder do
	local page = frame(menu, name, UDim2.new(1, -28, 1, -84), Color3.new(), 1)
	page.Position = UDim2.fromOffset(14, 74)
	page.Visible = false
	pages[name] = page
end
local selectedPage
local menuToken = 0
-- Claude (Nov 2026 polish): the menu eases shut instead of vanishing.
closeMenu = function()
	if not menu.Visible then
		return
	end
	menuToken += 1
	local token = menuToken
	local sc = menu:FindFirstChild("PopScale")
	if REDUCED() or not sc then
		menu.Visible = false
		return
	end
	TweenService:Create(shade, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.86 }):Play()
	task.delay(0.12, function()
		if menuToken == token then
			menu.Visible = false
		end
	end)
end
openPage = function(name)
	if selectedPage == name and menu.Visible then
		closeMenu()
		return
	end
	selectedPage = name
	menuTitle.Text = string.upper(menuNames[name])
	header.BackgroundColor3 = menuColors[name]
	headerSquare.BackgroundColor3 = menuColors[name]
	headerIconHolder:ClearAllChildren()
	icon(headerIconHolder, name, P.White, 40)
	for key, page in pages do
		page.Visible = key == name
	end
	if name == "WEAPONS" then
		showDetails(player:GetAttribute("SelectedWeapon") or "StarterSMG")
	end
	local wasOpen = menu.Visible
	menuToken += 1
	menu.Visible = true
	if not wasOpen then
		pop(menu, 0.85)
		shade.BackgroundTransparency = 1
		TweenService:Create(shade, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
	else
		pop(pages[name], 0.96)
	end
end

-- Map page
local mapImage = Instance.new("ImageLabel")
mapImage.Name = "MapArtwork"
mapImage.Size = UDim2.new(1, 0, 1, -46)
mapImage.ScaleType = Enum.ScaleType.Fit
mapImage.BackgroundColor3 = P.HudShade
mapImage.BorderSizePixel = 0
mapImage.Parent = pages.MAP
corner(mapImage, Theme.CornerHud)
Theme.inkBorder(mapImage, 2)
local mapTitle = text(pages.MAP, "MapName", "SELECTING MAP", "Body", P.Ink)
mapTitle.Position = UDim2.new(0, 0, 1, -40)
mapTitle.Size = UDim2.new(1, 0, 0, 36)
mapTitle:FindFirstChild("TextStroke").Thickness = 0

-- Weapons page (Claude, user request): cards with each gun's name and level; tapping one opens its details
-- on the right (picture, description, stats) with EQUIP / EQUIPPED / UNLOCKS AT LV. N at the bottom.
local descriptions = {
	StarterSMG = "Your trusty first gun. Fast fire and a quick reload for any wave.",
	CompactUzi = "Tiny and furious. Sprays bullets super fast up close.",
	PumpShotgun = "Blasts a cloud of pellets. Get close and pump away!",
	HarpoonGun = "Spears a brainrot with a big bolt, then reels it back in.",
	Musket = "One huge old-school shot. Slow to load, but it hits hard.",
	Crossbow = "Quiet bolts with long range. Line up the shot and let it fly.",
	DualGlocks = "A pistol in each hand. Twice the shots, twice the fun.",
	ShotgunRevolver = "A revolver loaded with shotgun shells. Big punch, small gun.",
	PaintballMarker = "The ultimate splat. Paint the arena with rapid colourful shots.",
}
local list = Instance.new("ScrollingFrame")
list.Name = "WeaponList"
list.Size = UDim2.new(1, -286, 1, 0)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 8
list.ScrollBarImageColor3 = P.Ink
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = pages.WEAPONS
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(158, 170)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = list
local gridPad = Instance.new("UIPadding")
gridPad.PaddingTop = UDim.new(0, 4)
gridPad.PaddingLeft = UDim.new(0, 4)
gridPad.PaddingBottom = UDim.new(0, 6)
gridPad.Parent = list
local cards = {}
local viewing -- weapon shown in the details panel
local function statsLine(config)
	return if config.ReelsBolt then string.format("%d DAMAGE  •  REELS IN", config.Damage)
		elseif config.MagazineSize == 1 then string.format("%d DAMAGE  •  1 SHOT", config.Damage)
		elseif config.Pellets then string.format("%d × %d PELLETS", config.Damage, config.Pellets)
		else string.format("%d DAMAGE  •  %d ROUNDS", config.Damage, config.MagazineSize)
end
local function fitText(label, maxSize)
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
end
for i, id in ids do
	local config = configs[id]
	local card = chunky(list, id, UDim2.fromOffset(158, 170), P.White, function()
		showDetails(id)
	end)
	card.LayoutOrder = i
	local window = frame(card, "Window", UDim2.fromOffset(138, 80), P.HudShade)
	window.Position = UDim2.fromOffset(10, 10)
	corner(window, 12)
	local preview = gunPreview(window, id, UDim2.fromOffset(138, 80))
	preview.Size = UDim2.fromScale(1, 1)
	local lockShade = frame(window, "Locked", UDim2.fromScale(1, 1), P.Ink, 0.35)
	corner(lockShade, 12)
	icon(lockShade, "LOCK", P.White, 30).Position = UDim2.fromOffset(54, 25)
	local check = frame(card, "Equipped", UDim2.fromOffset(30, 30), P.Gold)
	check.Position = UDim2.fromOffset(122, 4)
	corner(check, 15)
	Theme.inkBorder(check, 2)
	icon(check, "CHECK", P.Ink, 22).Position = UDim2.fromOffset(4, 4)
	local name = text(card, "Name", config.DisplayName, "Small", P.Ink)
	name.Position = UDim2.fromOffset(8, 94)
	name.Size = UDim2.new(1, -16, 0, 26)
	name:FindFirstChild("TextStroke").Thickness = 0
	fitText(name, 20)
	local levelPill = frame(card, "Level", UDim2.fromOffset(110, 30), P.Lime)
	levelPill.AnchorPoint = Vector2.new(0.5, 0)
	levelPill.Position = UDim2.new(0.5, 0, 0, 126)
	corner(levelPill, 15)
	Theme.inkBorder(levelPill, 2)
	local levelText = text(levelPill, "Label", "LV " .. config.UnlockLevel, "Small", P.White)
	levelText.Size = UDim2.fromScale(1, 1)
	cards[id] = { card = card, lock = lockShade, check = check, pill = levelPill, levelText = levelText, state = nil }
end

-- details panel on the right
local details = frame(pages.WEAPONS, "Details", UDim2.new(0, 276, 1, 0), P.White)
details.Position = UDim2.new(1, -276, 0, 0)
corner(details, Theme.CornerCard)
Theme.inkBorder(details)
local detailWindow = frame(details, "Window", UDim2.new(1, -24, 0, 104), P.HudShade)
detailWindow.Position = UDim2.fromOffset(12, 12)
corner(detailWindow, 12)
local detailPreviews = {}
for _, id in ids do
	detailPreviews[id] = gunPreview(detailWindow, id, UDim2.fromOffset(252, 104))
	detailPreviews[id].Size = UDim2.fromScale(1, 1)
end
local detailName = text(details, "Name", "STARTER SMG", "CardTitle", P.Ink, Enum.TextXAlignment.Left)
detailName.Position = UDim2.fromOffset(14, 122)
detailName.Size = UDim2.new(1, -28, 0, 34)
detailName:FindFirstChild("TextStroke").Thickness = 0
fitText(detailName, 30)
local detailLevel = text(details, "Level", "LEVEL 1 WEAPON", "Caption", P.Orange, Enum.TextXAlignment.Left)
detailLevel.Position = UDim2.fromOffset(14, 156)
detailLevel.Size = UDim2.new(1, -28, 0, 22)
detailLevel:FindFirstChild("TextStroke").Thickness = 0
local detailText = text(details, "Description", "", "Small", P.Ink, Enum.TextXAlignment.Left)
detailText.Position = UDim2.fromOffset(14, 182)
detailText.Size = UDim2.new(1, -28, 1, -276)
detailText.TextWrapped = true
detailText.TextYAlignment = Enum.TextYAlignment.Top
detailText:FindFirstChild("TextStroke").Thickness = 0
local detailStats = text(details, "Stats", "", "Caption", P.Ink, Enum.TextXAlignment.Left)
detailStats.Position = UDim2.new(0, 14, 1, -90)
detailStats.Size = UDim2.new(1, -28, 0, 20)
detailStats:FindFirstChild("TextStroke").Thickness = 0
local action = chunky(details, "Action", UDim2.new(1, -24, 0, 52), P.Lime, function()
	if viewing and (player:GetAttribute("Level") or 1) >= configs[viewing].UnlockLevel then
		selectWeapon:FireServer(viewing)
	end
end)
action.Position = UDim2.new(0, 12, 1, -64)
local actionIcon = frame(action, "IconHolder", UDim2.fromOffset(30, 30), Color3.new(), 1)
actionIcon.Position = UDim2.fromOffset(10, 11)
local actionText = text(action, "Label", "EQUIP", "Body", P.White)
actionText.Position = UDim2.fromOffset(36, 0)
actionText.Size = UDim2.new(1, -44, 1, 0)
local actionState

showDetails = function(id)
	viewing = id
	local config = configs[id]
	for key, view in detailPreviews do
		view.Visible = key == id
	end
	detailName.Text = string.upper(config.DisplayName)
	detailLevel.Text = if config.UnlockLevel <= 1 then "STARTER WEAPON" else "LEVEL " .. config.UnlockLevel .. " WEAPON"
	detailText.Text = descriptions[id] or ""
	detailStats.Text = statsLine(config)
	for key, c in cards do
		local stroke = c.card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if key == id then P.Orange else P.Ink
			stroke.Thickness = if key == id then 5 else 3
		end
	end
	actionState = nil
	pop(details, 0.92)
end

local function setCardState(id, state)
	local c = cards[id]
	if c.state ~= state then
		c.state = state
		c.lock.Visible = state == "locked"
		c.check.Visible = state == "equipped"
		c.pill.BackgroundColor3 = if state == "locked" then P.Disabled elseif state == "equipped" then P.Gold else P.Lime
		c.levelText.TextColor3 = if state == "locked" or state == "equipped" then P.Ink else P.White
		c.levelText:FindFirstChild("TextStroke").Thickness = if state == "equip" then 2 else 0
	end
	if id ~= viewing or actionState == state then
		return
	end
	actionState = state
	actionIcon:ClearAllChildren()
	if state == "equip" then
		setButtonColor(action, P.Lime)
		actionText.Text = "EQUIP"
		actionText.TextColor3 = P.White
		actionText.TextSize = Theme.textSize("Body", false)
	elseif state == "equipped" then
		setButtonColor(action, P.Gold)
		actionText.Text = "EQUIPPED"
		actionText.TextColor3 = P.Ink
		actionText.TextSize = Theme.textSize("Body", false)
		icon(actionIcon, "CHECK", P.Ink, 28)
	else
		setButtonColor(action, P.Disabled)
		actionText.Text = "UNLOCKS AT LV. " .. configs[id].UnlockLevel
		actionText.TextColor3 = P.Ink
		actionText.TextSize = 16
		icon(actionIcon, "LOCK", P.Ink, 26)
	end
	actionText:FindFirstChild("TextStroke").Thickness = if state == "equip" then 2 else 0
end

-- Progress page
local progressBadge = frame(pages.PROGRESS, "Badge", UDim2.fromOffset(120, 120), P.Gold)
progressBadge.Position = UDim2.fromOffset(20, 20)
corner(progressBadge, 60)
Theme.inkBorder(progressBadge)
local progressLv = text(progressBadge, "Level", "LV 1", "CardTitle", P.White)
progressLv.Size = UDim2.fromScale(1, 1)
local progressTrack = frame(pages.PROGRESS, "XPTrack", UDim2.new(1, -190, 0, 36), P.Ink)
progressTrack.Position = UDim2.fromOffset(170, 40)
corner(progressTrack, 18)
Theme.inkBorder(progressTrack, 2)
local progressFill = frame(progressTrack, "Fill", UDim2.fromScale(0, 1), P.Gold)
corner(progressFill, 18)
local progressXP = text(progressTrack, "Value", "0 / 50 XP", "Body", P.White)
progressXP.Size = UDim2.fromScale(1, 1)
progressXP.ZIndex = 2
local progressKills = text(pages.PROGRESS, "Kills", "0 BRAINROTS DEFEATED", "Body", P.Ink, Enum.TextXAlignment.Left)
progressKills.Position = UDim2.fromOffset(170, 90)
progressKills.Size = UDim2.new(1, -190, 0, 30)
progressKills:FindFirstChild("TextStroke").Thickness = 0
local nextCard = frame(pages.PROGRESS, "NextUnlock", UDim2.new(1, -40, 0, 150), P.White)
nextCard.Position = UDim2.fromOffset(20, 170)
corner(nextCard, Theme.CornerCard)
Theme.inkBorder(nextCard)
local nextWindow = frame(nextCard, "Window", UDim2.fromOffset(220, 126), P.HudShade)
nextWindow.Position = UDim2.fromOffset(12, 12)
corner(nextWindow, 12)
local nextPreviews = {}
for _, id in ids do
	nextPreviews[id] = gunPreview(nextWindow, id, UDim2.fromOffset(220, 126))
end
local nextTitle = text(nextCard, "Title", "NEXT UNLOCK", "Caption", P.Orange, Enum.TextXAlignment.Left)
nextTitle.Position = UDim2.fromOffset(250, 20)
nextTitle.Size = UDim2.fromOffset(380, 22)
nextTitle:FindFirstChild("TextStroke").Thickness = 0
local nextName = text(nextCard, "Name", "COMPACT UZI", "CardTitle", P.Ink, Enum.TextXAlignment.Left)
nextName.Position = UDim2.fromOffset(250, 46)
nextName.Size = UDim2.fromOffset(380, 44)
nextName:FindFirstChild("TextStroke").Thickness = 0
local nextLevel = text(nextCard, "Level", "UNLOCKS AT LV. 5", "Body", P.Ink, Enum.TextXAlignment.Left)
nextLevel.Position = UDim2.fromOffset(250, 96)
nextLevel.Size = UDim2.fromOffset(380, 30)
nextLevel:FindFirstChild("TextStroke").Thickness = 0

-- Audio page: two big ON/OFF switches (same behaviour as before).
local ambienceOn, effectsOn = true, true
local function audioRow(y, title, get, set)
	local label = text(pages.AUDIO, title, title, "Body", P.Ink, Enum.TextXAlignment.Left)
	label.Position = UDim2.fromOffset(30, y)
	label.Size = UDim2.fromOffset(360, 56)
	label:FindFirstChild("TextStroke").Thickness = 0
	local toggle
	toggle = chunky(pages.AUDIO, title .. "Toggle", UDim2.fromOffset(170, 56), P.Lime, function()
		set(not get())
		setButtonColor(toggle, if get() then P.Lime else P.Disabled)
		toggle:FindFirstChild("Label").Text = if get() then "ON" else "OFF"
	end)
	toggle.Position = UDim2.fromOffset(470, y)
	text(toggle, "Label", "ON", "Body", P.White).Size = UDim2.new(1, 0, 1, -6)
end
audioRow(30, "Village ambience", function()
	return ambienceOn
end, function(v)
	ambienceOn = v
end)
audioRow(110, "Weapon sounds", function()
	return effectsOn
end, function(v)
	effectsOn = v
end)
local hint = text(pages.AUDIO, "Hint", "R to reload  •  1 to equip  •  pick your gun in WEAPONS", "Caption", P.Ink)
hint.Position = UDim2.fromOffset(0, 230)
hint.Size = UDim2.new(1, 0, 0, 40)
hint:FindFirstChild("TextStroke").Thickness = 0

---------------------------------------------------------------------------------------------------
-- Celebrations: level-up toast and the weapon-unlock popup

local toast = panel(root, "LevelToast", UDim2.fromOffset(300, 54))
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Visible = false
local toastStar = icon(toast, "STAR", P.Gold, 34)
toastStar.Position = UDim2.fromOffset(12, 10)
local toastText = text(toast, "Message", "LEVEL UP!", "Body", P.Gold, Enum.TextXAlignment.Left)
toastText.Position = UDim2.fromOffset(56, 0)
toastText.Size = UDim2.new(1, -64, 1, 0)
local toastToken = 0

local unlockPopup = panel(root, "UnlockPopup", UDim2.fromOffset(440, 300), true)
unlockPopup.AnchorPoint = Vector2.new(0.5, 0.5)
unlockPopup.Visible = false
local unlockTitle = text(unlockPopup, "Title", "NEW WEAPON!", "Headline", P.Gold)
unlockTitle.Position = UDim2.fromOffset(0, 10)
unlockTitle.Size = UDim2.new(1, 0, 0, 60)
local unlockWindow = frame(unlockPopup, "Window", UDim2.fromOffset(300, 130), P.HudShade)
unlockWindow.Position = UDim2.fromOffset(70, 76)
corner(unlockWindow, 14)
Theme.inkBorder(unlockWindow, 2)
local unlockPreviews = {}
for _, id in ids do
	unlockPreviews[id] = gunPreview(unlockWindow, id, UDim2.fromOffset(300, 130))
end
local unlockName = text(unlockPopup, "Name", "COMPACT UZI", "CardTitle", P.Ink)
unlockName.Position = UDim2.fromOffset(0, 212)
unlockName.Size = UDim2.new(1, 0, 0, 40)
unlockName:FindFirstChild("TextStroke").Thickness = 0
local unlockHint = text(unlockPopup, "Hint", "Equip it in WEAPONS", "Caption", P.Ink)
unlockHint.Position = UDim2.fromOffset(0, 254)
unlockHint.Size = UDim2.new(1, 0, 0, 24)
unlockHint:FindFirstChild("TextStroke").Thickness = 0
local unlockToken = 0

local function showToast(message)
	toastToken += 1
	local token = toastToken
	toastText.Text = message
	toast.Visible = true
	pop(toast, 0.6)
	task.delay(3, function()
		if toastToken == token then
			toast.Visible = false
		end
	end)
end
local function celebrateUnlock(id)
	unlockToken += 1
	local token = unlockToken
	for key, view in unlockPreviews do
		view.Visible = key == id
	end
	unlockName.Text = string.upper(configs[id].DisplayName)
	unlockPopup.Visible = true
	pop(unlockPopup, 0.3)
	task.delay(3.5, function()
		if unlockToken == token then
			unlockPopup.Visible = false
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- Layout (desktop vs phone) and the live update loop

local function relayout()
	local abs = gui.AbsoluteSize
	if abs.X < 2 or abs.Y < 2 then
		return
	end
	-- (Studio testing: set the player attribute HUDLayout to "phone" or "desktop" to force a layout)
	local forced = player:GetAttribute("HUDLayout")
	phone = if forced == "phone" then true
		elseif forced == "desktop" then false
		else (UIS.TouchEnabled and not UIS.KeyboardEnabled) -- Claude: a short Studio / PC window keeps the desktop layout
	-- Claude: smaller design size on desktop = bigger HUD (user: "make the UI bigger")
	local s = math.clamp(math.min(abs.X / (if phone then 860 else 1000), abs.Y / (if phone then 480 else 560)), 0.45, 1.7)
	canvasScale.Scale = s
	root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
	if phone then
		-- thumbstick bottom-left and jump / FIRE bottom-right stay clear
		for i, name in menuOrder do
			menuButtons[name].Position = UDim2.fromOffset(12, 132 + (i - 1) * 86)
		end
		xpPanel.Position = UDim2.new(1, -272, 0, 8)
		board.AnchorPoint = Vector2.new(0.5, 1)
		board.Position = UDim2.new(0.5, 0, 1, -14)
		tally.Position = UDim2.fromOffset(10, 4)
		layoutVitals(270)
		hp.AnchorPoint = Vector2.new(0, 0)
		hp.Position = UDim2.fromOffset(10, 66)
		ammo.Position = UDim2.new(1, -292, 0, 82)
	else
		for i, name in menuOrder do
			menuButtons[name].Position = UDim2.new(0, 20, 0.5, -272 + (i - 1) * 86) -- above the Spectate button
		end
		xpPanel.Position = UDim2.new(1, -284, 0, 18)
		board.AnchorPoint = Vector2.new(0.5, 1)
		board.Position = UDim2.new(0.5, 0, 1, -30)
		tally.Position = UDim2.fromOffset(18, 10)
		-- Claude: vitals bottom-centre (visual reference); the weapon slot sits beside the ammo panel
		layoutVitals(420)
		hp.AnchorPoint = Vector2.new(0.5, 1)
		hp.Position = UDim2.new(0.5, 0, 1, -24)
		ammo.Position = UDim2.new(1, -304, 1, -128)
	end
	topPill.Position = UDim2.new(0.5, 0, 0, -36) -- Claude: one step higher, up in the empty middle of the top bar
	wavePop.Position = UDim2.new(0.5, 0, 0.32, 0)
	slot.Position = if phone then UDim2.new(0.5, -88, 1, -128) else UDim2.new(1, -492, 1, -128)
	bossBar.Position = UDim2.new(0.5, 0, 0, 26)
	bossBar.Size = UDim2.fromOffset(if phone then 380 else 480, 60)
	menu.Position = UDim2.fromScale(0.5, 0.52)
	menu.Size = if phone then UDim2.fromOffset(820, 430) else UDim2.fromOffset(820, 470)
	menuScale.Scale = if phone then 1 else 1.08
	toast.Position = UDim2.new(0.5, 0, 0, 30)
	unlockPopup.Position = UDim2.fromScale(0.5, 0.48)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
player:GetAttributeChangedSignal("HUDLayout"):Connect(relayout)
-- (Studio testing: set the player attribute HUDOpenPage to MAP / WEAPONS / PROGRESS / AUDIO to open a page)
player:GetAttributeChangedSignal("HUDOpenPage"):Connect(function()
	local page = player:GetAttribute("HUDOpenPage")
	if menuNames[page] then
		openPage(page)
	end
end)
Layout.Changed:Connect(relayout)
relayout()

-- WAVE N pop: bounces in big, holds, then shrinks into the top label.
local lastPhase, lastWave = status:GetAttribute("Phase"), status:GetAttribute("WaveNumber")
local popToken = 0
local function waveBounce(n)
	popToken += 1
	local token = popToken
	wavePop.Text = "WAVE " .. n
	wavePop.Position = UDim2.new(0.5, 0, 0.32, 0)
	wavePop.TextTransparency = 0
	wavePop:FindFirstChild("TextStroke").Transparency = 0
	wavePop.Visible = true
	if REDUCED() then
		wavePopScale.Scale = 1
		task.delay(1.2, function()
			if popToken == token then
				wavePop.Visible = false
			end
		end)
		return
	end
	wavePopScale.Scale = 0.2
	TweenService:Create(wavePopScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	task.delay(0.4, function()
		if popToken ~= token then
			return
		end
		TweenService:Create(wavePopScale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		task.delay(0.75, function()
			if popToken ~= token then
				return
			end
			local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(wavePopScale, info, { Scale = 0.3 }):Play()
			TweenService:Create(wavePop, info, { Position = UDim2.new(0.5, 0, 0, -10), TextTransparency = 1 }):Play()
			TweenService:Create(wavePop:FindFirstChild("TextStroke"), info, { Transparency = 1 }):Play()
			task.delay(0.42, function()
				if popToken == token then
					wavePop.Visible = false
				end
			end)
		end)
	end)
end

local function inMatchNow()
	local character = player.Character
	return character ~= nil and character:GetAttribute("InMatch") == true
end
local function onStatus()
	local phase, wave = status:GetAttribute("Phase"), status:GetAttribute("WaveNumber")
	if phase == "Wave" and (lastPhase ~= "Wave" or wave ~= lastWave) and inMatchNow() and not status.Value:find("TEST") then
		waveBounce(wave or 1)
		pop(topPill, 0.8)
	end
	lastPhase, lastWave = phase, wave
end
status:GetAttributeChangedSignal("Phase"):Connect(onStatus)
status:GetAttributeChangedSignal("WaveNumber"):Connect(onStatus)

-- Sound volume toggles (same set of sounds as before).
local originalVolumes = setmetatable({}, { __mode = "k" })
local sounds = {}
local function watchSound(object)
	if object:IsA("Sound") and (object.Name == "NightInsects" or object.Name == "ShotPlayback" or object.Name == "ReloadSound") then
		sounds[object] = true
		originalVolumes[object] = object.Volume
	end
end
workspace.DescendantAdded:Connect(watchSound)
for _, object in workspace:GetDescendants() do
	watchSound(object)
end

UIS.InputBegan:Connect(function(input, processed)
	if processed or UIS:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.One then
		selectWeapon:FireServer(player:GetAttribute("SelectedWeapon") or "StarterSMG")
	elseif input.KeyCode == Enum.KeyCode.Escape then
		closeMenu()
	end
end)

local lastLevel = player:GetAttribute("Level") or 1
local wasInMatch = false
local reloadStarted, wasReloading = 0, false
local clock = 0
-- Claude (Nov 2026 polish): last shown values, so bars ease and numbers pop only when something changes
local hpShown, xpShown, xpLast, levelLast = 1, -1, nil, nil
local bossShown, bossModel, waveShown, countShown, ammoShown = 1, nil, -1, nil, nil
local pulseAt, pulseHigh, lowOn = 0, false, false
RunService.Heartbeat:Connect(function(dt)
	clock += dt
	if clock < 0.1 then
		return
	end
	clock = 0
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	local weaponId = tool and tool:GetAttribute("WeaponId")
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("XP") or 0
	local required = player:GetAttribute("XPRequired") or 50
	local kills = player:GetAttribute("Kills") or 0
	local selected = player:GetAttribute("SelectedWeapon") or "StarterSMG"
	local inMatch = inMatchNow()
	local phase = status:GetAttribute("Phase")
	local seconds = status:GetAttribute("SecondsRemaining") or 0
	local wave = status:GetAttribute("WaveNumber") or 0

	-- what is on screen where
	shade.Visible = menu.Visible
	for _, name in menuOrder do
		menuButtons[name].Visible = not inMatch or name == "WEAPONS" -- Claude: switch guns mid-match
	end
	board.Visible = not inMatch
	if inMatch ~= wasInMatch then
		wasInMatch = inMatch
		if inMatch or selectedPage ~= "WEAPONS" then
			menu.Visible = false
		end
		hideTip()
	end

	-- level + XP
	local maxed = required <= 0
	levelLabel.Text = tostring(level)
	levelLabel.TextSize = if level >= 1000 then 17 elseif level >= 100 then 21 else Theme.textSize("HudNumber", false)
	xpLabel.Text = if maxed then "MAX LEVEL" else string.format("%d / %d", xp, required)
	local xpRatio = if maxed then 1 else math.clamp(xp / math.max(required, 1), 0, 1)
	if xpRatio ~= xpShown then
		xpShown = xpRatio
		barTo(xpFill, xpRatio, 0.35)
	end
	if xpLast ~= nil and inMatch and not maxed then
		if level == levelLast and xp > xpLast then
			floatText(string.format("+%d XP", xp - xpLast), P.Gold)
			pop(badge, 1.18)
		elseif level > levelLast then
			pop(badge, 1.4)
		end
	end
	xpLast, levelLast = xp, level

	-- Board Train subtitle from the live round state
	boardSub.Text = if afk then "Tap to get on the next train"
		elseif phase == "Intermission" then string.format("Train leaves in %d", seconds)
		elseif phase == "Waiting" or phase == nil then "Waiting for players..."
		else "Next train after this match"

	-- top label: countdown before a wave, small wave label during it
	local countingDown = phase == "Preparation" or phase == "WaveBreak"
	topPill.Visible = inMatch and (countingDown or phase == "Wave" or phase == "WaveCleared")
	countBadge.Visible = countingDown
	if countingDown then
		topCaption.Text = string.format("WAVE %d STARTS IN", wave)
		topCaption.TextColor3 = P.Cream
		countText.Text = tostring(seconds)
		if countShown ~= seconds then
			countShown = seconds
			pop(countBadge, 1.3)
		end
		topPill.Size = UDim2.fromOffset(300, 54)
	elseif phase == "WaveCleared" then
		topCaption.Text = string.format("WAVE %d CLEARED!", wave)
		topCaption.TextColor3 = P.Lime
		topPill.Size = UDim2.fromOffset(250, 44)
	else
		topCaption.Text = string.format("WAVE %d", wave)
		topCaption.TextColor3 = P.Gold
		topPill.Size = UDim2.fromOffset(190, 54)
	end
	local inWave = phase == "Wave"
	topCaption.Size = if countingDown then UDim2.new(1, -60, 1, 0) elseif inWave then UDim2.new(1, -20, 1, -12) else UDim2.new(1, -20, 1, 0)
	waveTrack.Visible = inWave
	local enemyFolder = workspace:FindFirstChild("ActiveEnemies")
	if inWave and enemyFolder then
		local total = enemyFolder:GetAttribute("TotalEnemies") or 0
		local left = enemyFolder:GetAttribute("RemainingEnemies") or total
		local done = if total > 0 then math.clamp(1 - left / total, 0, 1) else 0
		if done ~= waveShown then
			if done < waveShown then
				waveFill.Size = UDim2.fromScale(done, 1)
			else
				barTo(waveFill, done, 0.25)
			end
			waveShown = done
		end
	end

	-- brainrots left per kind (from the server's wave counts)
	local folder = workspace:FindFirstChild("ActiveEnemies")
	local showTally = inMatch and phase == "Wave" and folder ~= nil
	tally.Visible = showTally
	if showTally then
		for kind, entry in tallyEntries do
			entry.seen = false
		end
		for name, value in folder:GetAttributes() do
			local kind = string.match(name, "^Left_(.+)$")
			if kind and type(value) == "number" and value > 0 then
				local entry = tallyEntry(kind)
				entry.seen = true
				entry.holder.Visible = true
				if entry.last ~= value then
					entry.count.Text = tostring(value)
					if entry.last > value then
						pop(entry.count, 1.35)
					end
					entry.last = value
				end
			end
		end
		for _, entry in tallyEntries do
			if not entry.seen then
				entry.holder.Visible = false
			end
		end
	end

	-- health
	local health = humanoid and humanoid.Health or 0
	local maxHealth = humanoid and humanoid.MaxHealth or 100
	local low = health > 0 and health / maxHealth < 0.3
	hp.Visible = inMatch
	hpLabel.Text = tostring(math.ceil(health))
	local hpRatio = math.clamp(health / math.max(maxHealth, 1), 0, 1)
	if hpRatio ~= hpShown then
		local dropped = hpRatio < hpShown and inMatch
		local lost = hpShown - hpRatio
		hpShown = hpRatio
		barTo(hpFill, hpRatio, 0.15)
		if dropped then
			hitFlash(math.clamp(0.4 + lost * 2, 0.4, 0.8))
			pop(hpLabel, 1.25)
			task.delay(0.35, function()
				barTo(hpGhost, hpShown, 0.4)
			end)
		else
			barTo(hpGhost, hpRatio, 0.15)
		end
	end
	-- low health: the red edges breathe (off with reduced motion)
	local lowNow = low and inMatch and not REDUCED()
	if lowNow and os.clock() >= math.max(pulseAt, flashUntil) then
		pulseHigh = not pulseHigh
		pulseAt = os.clock() + 0.55
		lowOn = true
		setVignette(if pulseHigh then 0.45 else 0.75, 0.55, Enum.EasingStyle.Sine)
	elseif not lowNow and lowOn then
		lowOn = false
		setVignette(1, 0.3)
	end

	-- boss bar
	local boss, bossHumanoid
	if inMatch and folder then
		for kind in BOSS_KINDS do
			if (folder:GetAttribute("Left_" .. kind) or 0) > 0 then
				local model = folder:FindFirstChild(kind)
				local h = model and model:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 and model:GetAttribute("Spawning") ~= true then
					boss, bossHumanoid = model, h
				end
			end
		end
	end
	if boss then
		local ratio = math.clamp(bossHumanoid.Health / math.max(bossHumanoid.MaxHealth, 1), 0, 1)
		if boss ~= bossModel then
			bossModel = boss
			bossShown = ratio
			bossName.Text = string.upper(boss:GetAttribute("CharacterName") or boss.Name)
			bossFill.Size = UDim2.fromScale(ratio, 1)
			bossGhost.Size = UDim2.fromScale(ratio, 1)
			bossBar.Visible = true
			pop(bossBar, 0.5)
		elseif ratio ~= bossShown then
			bossShown = ratio
			barTo(bossFill, ratio, 0.12)
			task.delay(0.3, function()
				barTo(bossGhost, bossShown, 0.4)
			end)
		end
		bossValue.Text = string.format("%d / %d", math.ceil(bossHumanoid.Health), bossHumanoid.MaxHealth)
	elseif bossModel then
		bossModel = nil
		bossBar.Visible = false
	end
	toast.Position = UDim2.new(0.5, 0, 0, if bossBar.Visible then 94 else 30)
	hpFill.BackgroundColor3 = if low then P.Coral else P.Lime
	hpLabel.TextColor3 = if low then P.Coral else P.White
	hpLow.Visible = low
	for _, bit in heart:GetChildren() do
		if bit:IsA("Frame") then
			bit.BackgroundColor3 = if low then P.Coral else P.Lime
		end
	end

	-- ammo + reload (the old CombatHud chip stays hidden: this panel replaces it)
	local combatGui = player.PlayerGui:FindFirstChild("CombatHud")
	local combatChip = combatGui and combatGui:FindFirstChild("AmmoChip")
	if combatChip then
		combatChip.Visible = false
	end
	local shared = weaponId and sharedWeapons[weaponId]
	ammo.Visible = weaponId ~= nil and (configs[weaponId] ~= nil or shared ~= nil)
	if ammo.Visible then
		local config = configs[weaponId]
		local cached = sharedAmmo[weaponId]
		local maximum = if config then config.MagazineSize else shared.magazine
		local amount = if config then tool:GetAttribute("Ammo") else cached and cached.ammo
		local reloading = if config then tool:GetAttribute("Reloading") == true else (cached and cached.reloading) == true
		amount = amount or maximum
		ammoName.Text = string.upper(if config then config.DisplayName else shared.displayName)
		local lowAmmo = amount <= maximum * 0.2
		ammoCount.Text = string.format('<font color="#%s">%d</font><font size="26"> / %d</font>', if lowAmmo then P.Coral:ToHex() else "FFFFFF", amount, maximum)
		if ammoShown ~= nil and amount < ammoShown and not REDUCED() then
			pop(ammoCount, 1.1)
		end
		ammoShown = amount
		if reloading and not wasReloading then
			reloadStarted = os.clock()
		end
		wasReloading = reloading
		if reloading then
			local duration = (config and config.ReloadTime) or (shared and tonumber(shared.reloadTime)) or 1.5
			reloadFill.Size = UDim2.fromScale(math.clamp((os.clock() - reloadStarted) / duration, 0, 1), 1)
			reloadText.Text = if config and config.ReelsBolt then "REELING IN..." else "RELOADING..."
			reloadText.TextColor3 = P.White
		else
			reloadFill.Size = UDim2.fromScale(0, 1)
			local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
			reloadText.Text = if lowAmmo then (if touch then "LOW AMMO  •  TAP TO RELOAD" else "LOW AMMO  •  R TO RELOAD")
				else (if touch then "TAP TO RELOAD" else "R  RELOAD")
			reloadText.TextColor3 = if lowAmmo then P.Orange else P.Cream
		end
	end

	-- the one equipped-weapon slot
	local active = if configs[weaponId or selected] then (weaponId or selected) else "StarterSMG"
	slot.Visible = inMatch and not shared
	slotName.Text = string.upper(if shared then shared.displayName else configs[active].DisplayName)
	for id, view in slotPreviews do
		view.Visible = id == active
	end

	-- weapon cards
	for _, id in ids do
		local unlocked = level >= configs[id].UnlockLevel
		setCardState(id, if not unlocked then "locked" elseif selected == id then "equipped" else "equip")
	end

	-- progress page
	progressLv.Text = "LV " .. level
	progressFill.Size = UDim2.fromScale(if maxed then 1 else math.clamp(xp / math.max(required, 1), 0, 1), 1)
	progressXP.Text = if maxed then "MAX LEVEL" else string.format("%d / %d XP", xp, required)
	progressKills.Text = string.format("%d BRAINROTS DEFEATED", kills)
	local nextId
	for _, id in ids do
		if configs[id].UnlockLevel > level and (not nextId or configs[id].UnlockLevel < configs[nextId].UnlockLevel) then
			nextId = id
		end
	end
	nextCard.Visible = true
	for id, view in nextPreviews do
		view.Visible = id == nextId
	end
	if nextId then
		nextTitle.Text = "NEXT UNLOCK"
		nextName.Text = string.upper(configs[nextId].DisplayName)
		nextLevel.Text = "UNLOCKS AT LV. " .. configs[nextId].UnlockLevel
	else
		nextTitle.Text = "ALL WEAPONS UNLOCKED"
		nextName.Text = "YOU HAVE THEM ALL!"
		nextLevel.Text = ""
	end

	-- map page
	local pointer = workspace:FindFirstChild("ArenaFloor") and workspace.ArenaFloor:FindFirstChild("MapModel")
	local map = pointer and pointer.Value
	mapTitle.Text = if map then (map:GetAttribute("MapName") or map.Name) else "SELECTING MAP"
	mapImage.Image = if map then (map:GetAttribute("LobbyMapImage") or "") else ""

	-- level up / unlock celebrations
	if level > lastLevel then
		local unlockedId
		for _, id in ids do
			if configs[id].UnlockLevel > lastLevel and configs[id].UnlockLevel <= level then
				if not unlockedId or configs[id].UnlockLevel > configs[unlockedId].UnlockLevel then
					unlockedId = id
				end
			end
		end
		if unlockedId then
			celebrateUnlock(unlockedId)
		end
		showToast("LEVEL UP!  LV " .. level)
	end
	lastLevel = level

	-- sound toggles
	for sound in sounds do
		if not sound.Parent then
			sounds[sound] = nil
			originalVolumes[sound] = nil
		else
			local enabled = if sound.Name == "NightInsects" then ambienceOn else effectsOn
			sound.Volume = if enabled then originalVolumes[sound] else 0
		end
	end
end)

player:SetAttribute("UnifiedHUD", true)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
