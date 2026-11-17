-- Studio test menu rebuilt by Claude (Nov 2026): "Test Brainrots" opens a list of every enemy.
-- Studio-only. Pairs with ServerScriptService.StudioBrainrotTest.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local RS = game:GetService("ReplicatedStorage")
local remote = RS:WaitForChild("StudioBrainrotTest")

local gui = Instance.new("ScreenGui")
gui.Name = "StudioBrainrotTestUI"
gui.ResetOnSpawn = false

local function style(b, color)
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = b
end

local function button(text, y, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(155, 34)
	b.Position = UDim2.new(1, -167, 0, y)
	b.Text = text
	style(b, color)
	b.Parent = gui
	return b
end

local open = button("Test Brainrots", 115, Color3.fromRGB(100, 45, 130))
-- Claude (Nov 2026): Skip to Wave and Immunity buttons, under Test Brainrots.
local waveButton = button("Skip to Wave", 153, Color3.fromRGB(45, 80, 140))
local immuneButton = button("Immunity: OFF", 191, Color3.fromRGB(65, 65, 70))
-- Claude (Nov 2026): Insta Kill buttons for the owner (hidden for anyone else; the server checks too).
local killAllButton = button("Insta Kill All", 229, Color3.fromRGB(170, 34, 34))
local tapKillButton = button("Tap Kill: OFF", 267, Color3.fromRGB(65, 65, 70))
local respawn = button("Respawn", 305, Color3.fromRGB(73, 104, 43))
local stop = button("End Test", 343, Color3.fromRGB(65, 65, 70))

-- Claude (Nov 2026, user request: "a thousand new brainrots, make it so I can scroll through it"): the list
-- used to grow straight down off the screen. It is now a panel that always fits the screen, with a search
-- box on top (type part of a name) and a scrolling list underneath (mouse wheel, drag or swipe).
local menu = Instance.new("Frame")
menu.Name = "BrainrotMenu"
menu.AnchorPoint = Vector2.new(1, 0)
menu.Position = UDim2.new(1, -175, 0, 115)
menu.Size = UDim2.new(0, 240, 1, -135)
menu.BackgroundColor3 = Color3.fromRGB(30, 26, 38)
menu.BackgroundTransparency = 0.1
menu.Visible = false
menu.Parent = gui
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(240, 560)
sizeLimit.Parent = menu
local menuCorner = Instance.new("UICorner")
menuCorner.CornerRadius = UDim.new(0, 8)
menuCorner.Parent = menu
local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 6)
padding.PaddingBottom = UDim.new(0, 6)
padding.PaddingLeft = UDim.new(0, 6)
padding.PaddingRight = UDim.new(0, 6)
padding.Parent = menu

local search = Instance.new("TextBox")
search.Name = "Search"
search.Size = UDim2.new(1, 0, 0, 30)
search.PlaceholderText = "Search brainrots..."
search.Text = ""
search.ClearTextOnFocus = false
style(search, Color3.fromRGB(52, 46, 66))
search.TextXAlignment = Enum.TextXAlignment.Left
local searchPad = Instance.new("UIPadding")
searchPad.PaddingLeft = UDim.new(0, 8)
searchPad.Parent = search
search.Parent = menu

local countLabel = Instance.new("TextLabel")
countLabel.Name = "Count"
countLabel.BackgroundTransparency = 1
countLabel.Position = UDim2.fromOffset(2, 33)
countLabel.Size = UDim2.new(1, -4, 0, 16)
countLabel.Font = Enum.Font.GothamBold
countLabel.TextSize = 11
countLabel.TextColor3 = Color3.fromRGB(190, 180, 210)
countLabel.TextXAlignment = Enum.TextXAlignment.Left
countLabel.Text = ""
countLabel.Parent = menu

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "List"
scroll.Position = UDim2.fromOffset(0, 52)
scroll.Size = UDim2.new(1, 0, 1, -52)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.ScrollBarImageColor3 = Color3.fromRGB(160, 140, 200)
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = menu
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = scroll
local listPad = Instance.new("UIPadding")
listPad.PaddingRight = UDim.new(0, 10) -- room for the scroll bar
listPad.Parent = scroll

local function applySearch()
	local query = string.lower(search.Text)
	local shown, total = 0, 0
	for _, b in scroll:GetChildren() do
		if b:IsA("TextButton") then
			total += 1
			local match = query == ""
				or string.find(string.lower(b:GetAttribute("Display") or ""), query, 1, true) ~= nil
				or string.find(string.lower(b.Name), query, 1, true) ~= nil
			b.Visible = match
			if match then
				shown += 1
			end
		end
	end
	countLabel.Text = if query == "" then total .. " brainrots" else shown .. " of " .. total .. " match"
end
search:GetPropertyChangedSignal("Text"):Connect(function()
	applySearch()
	scroll.CanvasPosition = Vector2.zero
end)

local function rebuildMenu()
	for _, child in scroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local list = RS:GetAttribute("StudioBrainrotKinds") or ""
	local order = 0
	for entry in string.gmatch(list, "[^|]+") do
		local kind, display = string.match(entry, "^(.-)=(.*)$")
		if kind then
			order += 1
			local b = Instance.new("TextButton")
			b.Name = kind
			b.LayoutOrder = order
			b.Size = UDim2.new(1, 0, 0, 30)
			b.Text = "📁 " .. display
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.TextTruncate = Enum.TextTruncate.AtEnd
			b:SetAttribute("Display", display)
			style(b, Color3.fromRGB(70, 60, 90))
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.PaddingRight = UDim.new(0, 6)
			pad.Parent = b
			b.Activated:Connect(function()
				menu.Visible = false
				remote:FireServer("Spawn", kind)
			end)
			b.Parent = scroll
		end
	end
	applySearch()
end

-- Claude: the wave picker drops down to the left of Skip to Wave: type a number or tap a quick pick.
local waveMenu = Instance.new("Frame")
waveMenu.Name = "WaveMenu"
waveMenu.AnchorPoint = Vector2.new(1, 0)
waveMenu.Position = UDim2.new(1, -175, 0, 153)
waveMenu.Size = UDim2.fromOffset(190, 0)
waveMenu.AutomaticSize = Enum.AutomaticSize.Y
waveMenu.BackgroundColor3 = Color3.fromRGB(26, 32, 44)
waveMenu.BackgroundTransparency = 0.1
waveMenu.Visible = false
waveMenu.Parent = gui
Instance.new("UICorner", waveMenu).CornerRadius = UDim.new(0, 8)
local wavePad = padding:Clone()
wavePad.Parent = waveMenu
local waveLayout = layout:Clone()
waveLayout.Parent = waveMenu

local row = Instance.new("Frame")
row.LayoutOrder = 1
row.Size = UDim2.new(1, 0, 0, 30)
row.BackgroundTransparency = 1
row.Parent = waveMenu
local waveBox = Instance.new("TextBox")
waveBox.Name = "WaveNumber"
waveBox.Size = UDim2.new(1, -64, 1, 0)
waveBox.PlaceholderText = "Wave #"
waveBox.Text = ""
waveBox.ClearTextOnFocus = false
style(waveBox, Color3.fromRGB(50, 58, 75))
waveBox.Parent = row
local go = Instance.new("TextButton")
go.Name = "Go"
go.AnchorPoint = Vector2.new(1, 0)
go.Position = UDim2.fromScale(1, 0)
go.Size = UDim2.new(0, 58, 1, 0)
go.Text = "Go"
style(go, Color3.fromRGB(45, 120, 70))
go.Parent = row

local function goToWave(n)
	n = tonumber(n)
	if not n then
		waveBox.Text = ""
		waveBox.PlaceholderText = "Type a number"
		return
	end
	local max = RS:GetAttribute("StudioWaveCount") or 1000
	n = math.clamp(math.floor(n), 1, max)
	waveMenu.Visible = false
	remote:FireServer("Wave", n)
end
go.Activated:Connect(function()
	goToWave(waveBox.Text)
end)
waveBox.FocusLost:Connect(function(enter)
	if enter then
		goToWave(waveBox.Text)
	end
end)

local picks = Instance.new("Frame")
picks.LayoutOrder = 2
picks.Size = UDim2.new(1, 0, 0, 0)
picks.AutomaticSize = Enum.AutomaticSize.Y
picks.BackgroundTransparency = 1
picks.Parent = waveMenu
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(41, 28)
grid.CellPadding = UDim2.fromOffset(4, 4)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = picks
for i, n in { 1, 2, 3, 5, 10, 15, 20, 25, 30, 50, 75, 100 } do
	local b = Instance.new("TextButton")
	b.LayoutOrder = i
	b.Text = tostring(n)
	style(b, Color3.fromRGB(55, 70, 105))
	b.Activated:Connect(function()
		goToWave(n)
	end)
	b.Parent = picks
end

waveButton.Activated:Connect(function()
	menu.Visible = false
	waveMenu.Visible = not waveMenu.Visible
end)

local player = game:GetService("Players").LocalPlayer
local function refreshImmune()
	local on = player:GetAttribute("StudioImmune") == true
	immuneButton.Text = on and "Immunity: ON" or "Immunity: OFF"
	immuneButton.BackgroundColor3 = on and Color3.fromRGB(200, 150, 30) or Color3.fromRGB(65, 65, 70)
end
immuneButton.Activated:Connect(function()
	remote:FireServer("Immune")
end)
player:GetAttributeChangedSignal("StudioImmune"):Connect(refreshImmune)
refreshImmune()

-- Claude: Insta Kill. "Insta Kill All" kills every live brainrot; with "Tap Kill" on, clicking or tapping a
-- brainrot kills just that one. Only shown to the owner's account (the server only obeys that account).
local OWNER_USER_ID = 72856054
local isOwner = player.UserId == OWNER_USER_ID
killAllButton.Visible = isOwner
tapKillButton.Visible = isOwner
local tapKill = false
local function refreshTapKill()
	tapKillButton.Text = if tapKill then "Tap Kill: ON" else "Tap Kill: OFF"
	tapKillButton.BackgroundColor3 = if tapKill then Color3.fromRGB(190, 40, 40) else Color3.fromRGB(65, 65, 70)
end
killAllButton.Activated:Connect(function()
	remote:FireServer("Kill", "All")
end)
tapKillButton.Activated:Connect(function()
	tapKill = not tapKill
	refreshTapKill()
end)
refreshTapKill()
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if not tapKill or processed then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local folders = {}
	for _, f in workspace:GetChildren() do
		if f.Name == "ActiveEnemies" then
			table.insert(folders, f)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = folders
	local ray = workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	if hit then
		remote:FireServer("Kill", "One", hit.Instance)
	end
end)

local function refresh()
	local active = RS:GetAttribute("StudioBrainrotTesting") == true
	local kind = RS:GetAttribute("StudioEnemyTestKind")
	respawn.Visible = active and kind ~= nil
	stop.Visible = active
end

open.Activated:Connect(function()
	waveMenu.Visible = false
	menu.Visible = not menu.Visible
end)
respawn.Activated:Connect(function()
	local kind = RS:GetAttribute("StudioEnemyTestKind")
	if kind then
		remote:FireServer("Spawn", kind)
	end
end)
stop.Activated:Connect(function()
	menu.Visible = false
	remote:FireServer("End")
end)

RS:GetAttributeChangedSignal("StudioBrainrotKinds"):Connect(function()
	rebuildMenu()
	refresh()
end)
RS:GetAttributeChangedSignal("StudioBrainrotTesting"):Connect(refresh)
RS:GetAttributeChangedSignal("StudioEnemyTestKind"):Connect(refresh)
rebuildMenu()
refresh()
gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
