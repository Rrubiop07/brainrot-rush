-- Lobby Spectate + AFK buttons, added by Claude (Nov 2026).
-- Its own ScreenGui, styled and scaled like MatchHUD's left menu, so the existing HUD is untouched.
-- Pairs with ServerScriptService.LobbyPresence.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("LobbyControls")

-- Same palette and helpers as MatchHUD.
local white = Color3.fromRGB(246, 244, 231)
local gold = Color3.fromRGB(239, 184, 65)
local dark = Color3.fromRGB(21, 27, 32)
local eyeBlue = Color3.fromRGB(120, 200, 255)
local afkOrange = Color3.fromRGB(245, 150, 70)
local outlineGrey = Color3.fromRGB(72, 83, 89)

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyControlsUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

local root = Instance.new("Frame")
root.Name = "Canvas"
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromOffset(1280, 720)
root.BackgroundTransparency = 1
root.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = root

local function round(object, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = object
	return c
end
local function stroke(object, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or outlineGrey
	s.Thickness = thickness or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = object
	return s
end
local function label(parent, name, value, size)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Text = value
	t.BackgroundTransparency = 1
	t.TextColor3 = white
	t.Font = Enum.Font.GothamBold
	t.TextSize = size or 18
	t.Parent = parent
	return t
end
local function button(parent, name, value, w, h, color, callback)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = value
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = color or dark
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = white
	b.TextSize = 18
	b.AutoButtonColor = true
	b.Parent = parent
	round(b, 10)
	stroke(b, outlineGrey)
	b.Activated:Connect(callback)
	return b
end

-- Two half-width buttons that sit right under MatchHUD's Map/Weapons/Progress/Audio column.
local function sideButton(name, text, callback)
	local b = button(root, name, "", 70, 62, dark, callback)
	local caption = label(b, "Label", text, 12)
	caption.Position = UDim2.fromOffset(0, 40)
	caption.Size = UDim2.fromOffset(70, 18)
	return b, caption
end

local spectating = false
local afk = false
local targetIndex = 1
local target = nil

local spectateButton, spectateCaption
local afkButton, afkCaption

-- Eye icon: a lens outline with a pupil.
local function eyeIcon(parent, color)
	local lens = Instance.new("Frame")
	lens.Name = "EyeIcon"
	lens.AnchorPoint = Vector2.new(0.5, 0)
	lens.Position = UDim2.new(0.5, 0, 0, 10)
	lens.Size = UDim2.fromOffset(32, 20)
	lens.BackgroundTransparency = 1
	lens.Parent = parent
	round(lens, 10).CornerRadius = UDim.new(1, 0)
	stroke(lens, color, 2.5)
	local pupil = Instance.new("Frame")
	pupil.Name = "Pupil"
	pupil.AnchorPoint = Vector2.new(0.5, 0.5)
	pupil.Position = UDim2.fromScale(0.5, 0.5)
	pupil.Size = UDim2.fromOffset(10, 10)
	pupil.BackgroundColor3 = color
	pupil.BorderSizePixel = 0
	pupil.Parent = lens
	round(pupil).CornerRadius = UDim.new(1, 0)
end

-- Spectate bar near the bottom centre: ◀ Username ▶ plus Exit Spectate.
local bar = Instance.new("Frame")
bar.Name = "SpectateBar"
bar.Size = UDim2.fromOffset(440, 56)
bar.BackgroundColor3 = dark
bar.BackgroundTransparency = 0.07
bar.BorderSizePixel = 0
bar.Visible = false
bar.Parent = root
round(bar)
stroke(bar, eyeBlue)
local watchingLabel = label(bar, "Watching", "SPECTATING", 11)
watchingLabel.TextColor3 = eyeBlue
watchingLabel.Position = UDim2.fromOffset(64, 4)
watchingLabel.Size = UDim2.fromOffset(312, 14)
local nameLabel = label(bar, "Username", "", 22)
nameLabel.Position = UDim2.fromOffset(64, 18)
nameLabel.Size = UDim2.fromOffset(312, 32)
nameLabel.TextTruncate = Enum.TextTruncate.AtEnd

local exitButton

local function aliveTargets()
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("MatchAlive") == true then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

local function ownHumanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function stopSpectating()
	if not spectating then
		return
	end
	spectating = false
	target = nil
	bar.Visible = false
	exitButton.Visible = false
	remote:FireServer("StopSpectate")
	local camera = workspace.CurrentCamera
	local humanoid = ownHumanoid()
	if camera and humanoid then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
end

local lastSubject = nil
local function watch(index)
	local list = aliveTargets()
	if #list == 0 then
		stopSpectating()
		return
	end
	targetIndex = (index - 1) % #list + 1
	target = list[targetIndex]
	nameLabel.Text = target.Name
	lastSubject = nil
	remote:FireServer("Spectate", target.UserId)
end

local function startSpectating()
	local list = aliveTargets()
	if #list == 0 then
		spectateCaption.Text = "NO MATCH"
		task.delay(1.5, function()
			if not spectating then
				spectateCaption.Text = "SPECTATE"
			end
		end)
		return
	end
	spectating = true
	bar.Visible = true
	exitButton.Visible = true
	watch(1)
end

local function step(delta)
	if spectating then
		watch(targetIndex + delta)
	end
end

spectateButton, spectateCaption = sideButton("Spectate", "SPECTATE", function()
	if spectating then
		stopSpectating()
	else
		startSpectating()
	end
end)
eyeIcon(spectateButton, eyeBlue)

afkButton, afkCaption = sideButton("AFK", "AFK", function()
	afk = not afk
	remote:FireServer("SetAFK", afk)
end)
local zz = label(afkButton, "Icon", "Zz", 22)
zz.TextColor3 = afkOrange
zz.Position = UDim2.fromOffset(0, 6)
zz.Size = UDim2.fromOffset(70, 32)

local left = button(bar, "Previous", "◀", 52, 52, Color3.fromRGB(35, 41, 46), function()
	step(-1)
end)
left.Position = UDim2.fromOffset(2, 2)
left.TextSize = 24
local right = button(bar, "Next", "▶", 52, 52, Color3.fromRGB(35, 41, 46), function()
	step(1)
end)
right.Position = UDim2.fromOffset(386, 2)
right.TextSize = 24

exitButton = button(root, "ExitSpectate", "EXIT SPECTATE", 180, 36, Color3.fromRGB(56, 35, 34), stopSpectating)
exitButton.TextSize = 15
exitButton.Visible = false

-- Arrow keys / Q E also switch on PC.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not spectating then
		return
	end
	if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Q then
		step(-1)
	elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.E then
		step(1)
	end
end)

-- The server is the authority for AFK; mirror it so the button always shows the real state.
local function refreshAFK()
	afk = player:GetAttribute("AFK") == true
	afkCaption.Text = afk and "AFK ON" or "AFK"
	afkButton.BackgroundColor3 = afk and gold:Lerp(dark, 0.55) or dark
	afkButton:FindFirstChildOfClass("UIStroke").Color = afk and gold or outlineGrey
	afkCaption.TextColor3 = afk and gold or white
end
player:GetAttributeChangedSignal("AFK"):Connect(refreshAFK)
refreshAFK()

local clock = 0
RunService.Heartbeat:Connect(function(dt)
	-- Same layout scaling as MatchHUD so the buttons line up with its left column.
	-- Claude (Nov 2026 arcade HUD): phones use the HUD's bigger phone scale, and Spectate sits beside the
	-- menu column at the top so it stays clear of the thumbstick.
	local camera = workspace.CurrentCamera
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if camera then
		local vp = camera.ViewportSize
		scale.Scale = math.max(0.35, math.min(vp.X / (if phone then 900 else 1280), math.max(1, vp.Y - 40) / (if phone then 500 else 720)))
		root.Size = UDim2.fromOffset(vp.X / scale.Scale, math.max(1, vp.Y - 40) / scale.Scale)
	end
	spectateButton.Position = if phone then UDim2.fromOffset(192, 76) else UDim2.new(0, 24, 0.5, 158)
	afkButton.Position = UDim2.new(0, 96, 0.5, 158)
	bar.Position = UDim2.new(0.5, -220, 1, -170)
	exitButton.Position = UDim2.new(0.5, -90, 1, -210)

	local inMatch = player.Character and player.Character:GetAttribute("InMatch") == true
	spectateButton.Visible = not inMatch
	afkButton.Visible = false -- Claude: the HUD's BOARD TRAIN button does this now (same SetAFK switch)
	if inMatch and spectating then
		stopSpectating()
	end

	spectateButton:FindFirstChildOfClass("UIStroke").Color = spectating and eyeBlue or outlineGrey
	spectateButton.BackgroundColor3 = spectating and eyeBlue:Lerp(dark, 0.75) or dark
	if spectateCaption.Text ~= "NO MATCH" then
		spectateCaption.Text = spectating and "WATCHING" or "SPECTATE"
	end

	if not spectating then
		return
	end
	clock += dt
	if clock < 0.1 then
		return
	end
	clock = 0
	-- The watched player died or left: move on to the next one (or exit when nobody is left).
	if not target or target.Parent ~= Players or target:GetAttribute("MatchAlive") ~= true then
		watch(targetIndex)
		return
	end
	-- Their character may still be streaming in; follow it as soon as it exists.
	local character = target.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera and humanoid and lastSubject ~= humanoid then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
		lastSubject = humanoid
	end
end)

-- Respawning (for example after dying in a match) always puts the camera back on yourself.
player.CharacterAdded:Connect(function()
	spectating = true
	stopSpectating()
end)

gui.Parent = player:WaitForChild("PlayerGui")
