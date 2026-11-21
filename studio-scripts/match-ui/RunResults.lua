--!strict
-- RunResults screen: shown to every participant when the team's run ends (also players who died early).
-- Claude (Nov 21 2026, Ronaldo: "make this the new summary"): the RUN OVER ticket from Ronaldo's picture. A cream
-- ticket with a teal frame and notched sides: RUN OVER between teal track marks, WAVE (flag) and KILLS (crosshair)
-- boxes, the XP GAINED ribbon with the star-on-rails badge, LEVEL n with xp / needed and the orange bar, a green
-- BACK TO LOBBY button with a train, "Returning automatically in Ns". Level-ups and new weapons show as one line
-- under the bar. The icons are cut from the picture (Image assets, Studio-scripts/match-ui/README).
-- Same wiring as before: the RunResults remote opens / closes it, Back to Lobby fires ReturnToLobby.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Theme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Theme"))
local TicketFrame = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("TicketFrame"))
local TextService = game:GetService("TextService")

type Unlock = { id: string, name: string, level: number }
type Summary = {
	runId: number,
	won: boolean,
	highestWave: number,
	kills: number,
	xp: number,
	levelStart: number,
	levelEnd: number,
	leveledUp: boolean,
	unlocks: { Unlock },
}
type Progress = { level: number, xp: number, xpRequired: number }

local rgb = Color3.fromRGB
local C = {
	Navy = rgb(20, 33, 61),
	Teal = rgb(30, 94, 102),
	TealLine = rgb(46, 125, 132),
	Cream = rgb(253, 243, 220),
	Tan = rgb(247, 222, 178),
	TanEdge = rgb(226, 183, 122),
	BoxEdge = rgb(143, 166, 163),
	Orange = rgb(255, 176, 32),
	Track = rgb(216, 213, 206),
	Green = rgb(107, 232, 142),
	GreenDark = rgb(30, 122, 62),
	GreenPressed = rgb(80, 196, 112),
}
local IMG = {
	flag = "rbxassetid://128301293425005",
	crosshair = "rbxassetid://78652615663431",
	star = "rbxassetid://91459948308002",
	train = "rbxassetid://89021147879518",
	hash = "rbxassetid://79992277991109",
}
local W, H = 620, 712
-- Claude (ticket fix brief): the header is one centred row, left track / title / right track, with a gap each side;
-- the title gets the width its text needs and the tracks take what is left (shorter on narrow screens, hidden if tiny)
local HEADER_W, HEADER_GAP, TRACK_MAX, TRACK_MAX_NARROW, TRACK_MIN = 620 - 22 - 40, 18, 92, 56, 24

local RunResults = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local dim: Frame
local panel: Frame
local scale: UIScale
local title: TextLabel
local trackL: ImageLabel
local trackR: ImageLabel
local narrowScreen = false
local waveValue: TextLabel
local killsValue: TextLabel
local xpValue: TextLabel
local tiles: { Frame } = {}
local levelText: TextLabel
local levelFill: Frame
local progressText: TextLabel
local newsText: TextLabel
local backButton: TextButton
local backLabel: TextLabel
local backScale: UIScale
local caption: TextLabel
local returnRemote: RemoteEvent

local isOpen = false
local openToken = 0
local fitScale = 1
local previousMouseIcon: boolean? = nil

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end

local function tween(object: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function corner(object: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = object
end

local function stroke(object: GuiObject, color: Color3, thickness: number, mode: Enum.ApplyStrokeMode?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = object
	return s
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, h)
	t.FontFace = Theme.Font
	t.TextSize = size
	t.TextColor3 = color
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Text = ""
	t.Parent = parent
	return t
end

local function image(parent: Instance, name: string, id: string, x: number, y: number, w: number, h: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = id
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = UDim2.fromOffset(x, y)
	i.Size = UDim2.fromOffset(w, h)
	i.Parent = parent
	return i
end

local function dashes(parent: Instance, y: number)
	local n = 34
	local span = W - 120
	for i = 0, n - 1 do
		local d = box(parent, "Dash", 60 + i * span / n, y, span / n * 0.55, 3, C.TealLine)
		corner(d, 2)
	end
end

local function statBox(parent: Instance, x: number, labelText: string, icon: string): TextLabel
	local f = box(parent, labelText, x, 128, 262, 124, C.Cream, 1)
	corner(f, 18)
	stroke(f, C.BoxEdge, 2.5)
	local s = Instance.new("UIScale")
	s.Parent = f
	image(f, "Icon", icon, 18, 22, 84, 80)
	box(f, "Divider", 116, 20, 2.5, 84, C.BoxEdge)
	label(f, "Label", 124, 14, 132, 36, 32, C.Navy).Text = labelText
	local v = label(f, "Value", 124, 50, 132, 64, 62, C.Navy)
	v.Text = "0"
	table.insert(tiles, f)
	return v
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "RunResults"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.Active = true -- blocks clicks to the world behind
	dim.Parent = gui

	-- the ticket: teal frame, cream face, a thin teal line inside, notches on both sides
	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(W, H)
	panel.BackgroundTransparency = 1
	panel.Parent = gui
	scale = Instance.new("UIScale")
	scale.Parent = panel
	-- Claude (ticket fix brief): the shared ticket frame (TicketFrame): the scene shows through its side notches
	TicketFrame.new(panel, W, H)
	local face = box(panel, "Face", 11, 11, W - 22, H - 22, C.Cream, 1)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromOffset(20, 24)
	header.Size = UDim2.fromOffset(HEADER_W, 96)
	header.Parent = face
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, HEADER_GAP)
	row.Parent = header
	trackL = image(header, "TrackLeft", IMG.hash, 0, 0, TRACK_MAX, 50)
	trackL.ScaleType = Enum.ScaleType.Crop
	trackL.LayoutOrder = 1
	title = label(header, "Title", 0, 0, 340, 96, 74, C.Navy)
	title.LayoutOrder = 2
	title.Text = "SUMMARY"
	trackR = image(header, "TrackRight", IMG.hash, 0, 0, TRACK_MAX, 50)
	trackR.ScaleType = Enum.ScaleType.Crop
	trackR.LayoutOrder = 3

	waveValue = statBox(face, 34, "WAVE", IMG.flag)
	killsValue = statBox(face, W - 22 - 34 - 262, "KILLS", IMG.crosshair)

	dashes(face, 270)
	local ribbon = box(face, "XPRibbon", 52, 286, W - 22 - 104, 132, C.Tan) -- clear of the side notches
	corner(ribbon, 22)
	stroke(ribbon, C.TanEdge, 2.5)
	image(ribbon, "Badge", IMG.star, 22, 10, 118, 112)
	box(ribbon, "Divider", 156, 18, 2.5, 96, C.TanEdge)
	label(ribbon, "Label", 170, 10, W - 22 - 104 - 190, 38, 34, C.Navy).Text = "XP GAINED"
	xpValue = label(ribbon, "Value", 170, 46, W - 22 - 104 - 190, 78, 74, C.Orange)
	stroke(xpValue, C.Navy, 5, Enum.ApplyStrokeMode.Contextual)
	xpValue.Text = "+0 XP"

	dashes(face, 432)
	levelText = label(face, "Level", 44, 444, 260, 40, 34, C.Navy, Enum.TextXAlignment.Left)
	progressText = label(face, "Progress", W - 22 - 44 - 280, 444, 280, 40, 32, C.Navy, Enum.TextXAlignment.Right)
	local track = box(face, "Track", 44, 488, W - 22 - 88, 30, C.Track)
	corner(track, 15)
	stroke(track, C.Navy, 3.5)
	track.ClipsDescendants = true
	levelFill = box(track, "Fill", 0, 0, 0, 30, C.Orange)
	levelFill.Size = UDim2.fromScale(0, 1)
	corner(levelFill, 15)
	newsText = label(face, "News", 30, 522, W - 22 - 60, 24, 20, C.Navy)

	dashes(face, 550)
	backButton = Instance.new("TextButton")
	backButton.Name = "BackToLobby"
	backButton.Position = UDim2.fromOffset(40, 562)
	backButton.Size = UDim2.fromOffset(W - 22 - 80, 66)
	backButton.BackgroundColor3 = C.Green
	backButton.AutoButtonColor = false
	backButton.Text = ""
	backButton.Modal = true -- frees the mouse even in first person / shift-lock
	backButton.Selectable = true
	corner(backButton, 20)
	stroke(backButton, C.GreenDark, 4)
	backButton.Parent = face
	backScale = Instance.new("UIScale")
	backScale.Parent = backButton
	image(backButton, "Train", IMG.train, 36, 6, 96, 54)
	backLabel = label(backButton, "Label", 140, 0, W - 22 - 80 - 170, 66, 44, C.Navy)
	backLabel.Text = "BACK TO LOBBY"

	-- its own row: 14 below the button, 20+ above the inner border line
	caption = label(face, "Caption", 20, 642, W - 22 - 40, 26, 22, C.Navy)
end

local widths: { [string]: number } = {}
local function textWidth(text: string): number
	if widths[text] then
		return widths[text]
	end
	local ok, size = pcall(function()
		local p = Instance.new("GetTextBoundsParams")
		p.Text = text
		p.Font = Theme.Font
		p.Size = 74
		p.Width = 10000
		return TextService:GetTextBoundsAsync(p)
	end)
	local w = if ok and size then (size :: Vector2).X else #text * 46
	widths[text] = w
	return w
end

local function layoutHeader()
	local tw = math.ceil(textWidth(title.Text)) + 8
	title.Size = UDim2.fromOffset(tw, 96)
	local room = math.floor((HEADER_W - tw) / 2 - HEADER_GAP)
	local tr = math.min(room, if narrowScreen then TRACK_MAX_NARROW else TRACK_MAX)
	for _, t in { trackL, trackR } do
		t.Visible = tr >= TRACK_MIN
		t.Size = UDim2.fromOffset(math.max(tr, 0), 50)
	end
end

-- Fit the ticket inside the viewport (phones get a smaller UIScale; desktop stays at 1).
local function computeFit(): number
	local camera = Workspace.CurrentCamera
	local vp = if camera then camera.ViewportSize else Vector2.new(1366, 768)
	local override = gui and gui:GetAttribute("TestViewport") -- Studio QA: pretend to be a phone screen
	if typeof(override) == "Vector2" then
		vp = override
	end
	local inset = GuiService:GetGuiInset()
	local availableY = vp.Y - inset.Y - 24
	local availableX = vp.X - 40
	narrowScreen = vp.X < 760 or availableX < W * math.min(1, availableY / H)
	return math.clamp(math.min(availableY / H, availableX / W), 0.4, 1)
end

local function countUp(target: TextLabel, value: number, prefix: string, suffix: string, seconds: number, delay: number)
	if reduced() then
		target.Text = prefix .. tostring(value) .. suffix
		return
	end
	local n = Instance.new("NumberValue")
	n.Value = 0
	target.Text = prefix .. "0" .. suffix
	n.Changed:Connect(function(v)
		target.Text = prefix .. tostring(math.floor(v + 0.5)) .. suffix
	end)
	task.delay(delay, function()
		local t = tween(n, seconds, { Value = value }, Enum.EasingStyle.Quart)
		t.Completed:Once(function()
			target.Text = prefix .. tostring(value) .. suffix
			n:Destroy()
		end)
	end)
end

local function setBack(active: boolean, text: string)
	backButton.Active = active
	backLabel.Text = text
	backButton.BackgroundColor3 = if active then C.Green else C.GreenPressed
end

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	openToken += 1
	local token = openToken
	if GuiService.SelectedObject == backButton then
		GuiService.SelectedObject = nil
	end
	if previousMouseIcon ~= nil then
		UserInputService.MouseIconEnabled = previousMouseIcon
		previousMouseIcon = nil
	end
	if reduced() then
		gui.Enabled = false
		return
	end
	tween(dim, 0.2, { BackgroundTransparency = 1 })
	tween(scale, 0.18, { Scale = fitScale * 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if openToken == token then
			gui.Enabled = false
		end
	end)
end

local function open(summary: Summary, progress: Progress)
	openToken += 1
	isOpen = true
	setBack(true, "BACK TO LOBBY")

	title.Text = "SUMMARY" -- Claude (Nov 21, Ronaldo): waves are endless, so it is a summary of how far you got
	levelText.Text = "LEVEL " .. tostring(progress.level)
	local frac = if progress.xpRequired > 0 then math.clamp(progress.xp / progress.xpRequired, 0, 1) else 1
	progressText.Text = if progress.xpRequired > 0 then `{progress.xp} / {progress.xpRequired} XP` else "MAX LEVEL"
	levelFill.Size = UDim2.fromScale(if summary.leveledUp then 0 else math.max(0, frac - 0.0001), 1)

	local news = {}
	if summary.leveledUp then
		table.insert(news, `LEVEL UP!  {summary.levelStart} → {summary.levelEnd}`)
	end
	if #summary.unlocks > 0 then
		local names = {}
		for _, u in summary.unlocks do
			table.insert(names, u.name)
		end
		table.insert(news, (if #names > 1 then "NEW WEAPONS: " else "NEW WEAPON: ") .. table.concat(names, ", "))
	end
	newsText.Text = table.concat(news, "   •   ")
	caption.Text = ""

	gui.Enabled = true
	fitScale = computeFit()
	layoutHeader()

	if UserInputService.MouseIconEnabled == false then
		previousMouseIcon = false
		UserInputService.MouseIconEnabled = true
	end
	-- only when a gamepad is actually in use: a plugged-in pad shouldn't draw the selection box for mouse players
	local lastInput = UserInputService:GetLastInputType()
	if UserInputService.GamepadEnabled and lastInput.Name:sub(1, 7) == "Gamepad" then
		GuiService.SelectedObject = backButton
	end

	if reduced() then
		dim.BackgroundTransparency = 0.45
		scale.Scale = fitScale
		levelFill.Size = UDim2.fromScale(frac, 1)
	else
		dim.BackgroundTransparency = 1
		tween(dim, 0.25, { BackgroundTransparency = 0.45 })
		scale.Scale = fitScale * 0.82
		tween(scale, 0.38, { Scale = fitScale }, Enum.EasingStyle.Back)
		for i, t in tiles do
			local s = t:FindFirstChildOfClass("UIScale") :: UIScale
			s.Scale = 0.6
			task.delay(0.12 + 0.08 * i, function()
				tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
		task.delay(0.6, function()
			tween(levelFill, 0.9, { Size = UDim2.fromScale(frac, 1) }, Enum.EasingStyle.Quart)
		end)
	end
	countUp(waveValue, summary.highestWave, "", "", 0.7, 0.2)
	countUp(killsValue, summary.kills, "", "", 0.8, 0.28)
	countUp(xpValue, summary.xp, "+", " XP", 0.9, 0.36)
end

function RunResults.Init()
	build()
	returnRemote = Net.get("ReturnToLobby") :: RemoteEvent
	local resultsRemote = Net.get("RunResults") :: RemoteEvent
	resultsRemote.OnClientEvent:Connect(function(kind: string, summary: Summary?, progress: Progress?)
		if kind == "Results" and type(summary) == "table" then
			open(summary, progress or { level = summary.levelEnd, xp = 0, xpRequired = 0 })
		elseif kind == "Returned" or kind == "Started" then
			close()
		end
	end)

	backButton.MouseEnter:Connect(function()
		if isOpen and backButton.Active then
			tween(backScale, 0.12, { Scale = 1.03 })
		end
	end)
	backButton.MouseLeave:Connect(function()
		tween(backScale, 0.12, { Scale = 1 })
	end)
	backButton.Activated:Connect(function()
		if not isOpen or not backButton.Active then
			return
		end
		setBack(false, "RETURNING…")
		if not reduced() then
			backScale.Scale = 0.95
			tween(backScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		returnRemote:FireServer()
		local token = openToken
		task.delay(3, function() -- server didn't answer: let the player try again
			if isOpen and openToken == token then
				setBack(true, "BACK TO LOBBY")
			end
		end)
	end)

	-- Auto-return countdown from the round state, and re-fit when the window changes size.
	local status = ReplicatedStorage:WaitForChild("MatchStatus", 30)
	if status then
		status:GetAttributeChangedSignal("SecondsRemaining"):Connect(function()
			if isOpen and status:GetAttribute("Phase") == "Results" then
				local s = status:GetAttribute("SecondsRemaining")
				caption.Text = if type(s) == "number" and s > 0 then `Returning automatically in {s}s` else ""
			end
		end)
	end
	local function refit()
		if isOpen then
			fitScale = computeFit()
			scale.Scale = fitScale
			task.spawn(layoutHeader)
		end
	end
	local function watchCamera()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
		end
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

function RunResults.Start() end

-- Studio QA hook: preview the screen with fake numbers (no server involved).
function RunResults.preview(summary: Summary, progress: Progress)
	open(summary, progress)
end

return RunResults
