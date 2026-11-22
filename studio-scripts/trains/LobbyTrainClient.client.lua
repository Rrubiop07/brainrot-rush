-- Claude (Nov 22 2026, Ronaldo's train-station brief): what a departure looks like in the lobby.
-- Studio location: StarterPlayer.StarterPlayerScripts.LobbyTrainClient (LocalScript). Lobby servers only.
-- * On ReplicatedStorage.TrainDeparture every client builds its own copy of the train (locomotive, carriages,
--   couplers), hides the real one, and pulls the copy out along the track into the tunnel: speeding up, driving
--   wheels turning, smoke puffing from the chimney. The copy can't be touched, so it never blocks anyone; after a
--   few seconds the station's train fades back in as the next one, ready for the next group.
-- * A passenger of the departing train (player attribute Departing) sees an ALL ABOARD screen until they are
--   moved to their match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ServerRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("ServerRole"))
if ServerRole.isMatch() then
	return
end

local player = Players.LocalPlayer
local station = workspace:WaitForChild("StationLobby")
local covered = station:WaitForChild("03_CoveredBoardingPlatform")
local fixes = station:WaitForChild("ClaudeLobbyFixes")

local DIRECTION = Vector3.new(0, 0, 1) -- the locomotive leads toward +Z, into the tunnel
local DURATION = 10
local ACCEL = 2.8 -- studs/s²: 140 studs in 10 s
local WHEEL_RADIUS = 3

local function trainPieces()
	local list = {}
	for _, d in covered:GetChildren() do
		if d.Name == "StationLocomotive" or d.Name == "PassengerCarriage" then
			table.insert(list, d)
		end
	end
	local train = fixes:FindFirstChild("Train")
	local couplers = train and train:FindFirstChild("Couplers")
	if couplers then
		table.insert(list, couplers)
	end
	return list
end

local function setHidden(pieces, amount)
	for _, m in pieces do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = amount
			end
		end
	end
end

local function smokeAt(part, offset)
	local a = Instance.new("Attachment")
	a.Position = offset
	a.Parent = part
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 232, 226), Color3.fromRGB(150, 146, 140))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.8, 2.6)
	e.Rate = 0
	e.Speed = NumberRange.new(7, 10)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0, 2, 0) - DIRECTION * 6 -- the smoke trails behind the moving train
	e.RotSpeed = NumberRange.new(-40, 40)
	e.LightInfluence = 0.6
	e.Parent = a
	return e
end

local busy = 0
local function depart()
	local pieces = trainPieces()
	if #pieces == 0 then
		return
	end
	busy += 1
	local copy = Instance.new("Model")
	copy.Name = "DepartingTrain"
	local moving = {} -- { part, base CFrame, isWheel }
	for _, m in pieces do
		local c = m:Clone()
		for _, d in c:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.LocalTransparencyModifier = 0
				table.insert(moving, { d, d.CFrame, d.Name == "DrivingWheel" or d.Name == "WheelHub" })
			end
		end
		c.Parent = copy
	end
	copy.Parent = workspace
	setHidden(pieces, 1)
	-- smoke from the chimney: a puff on every turn of the wheels
	local chimney = copy:FindFirstChild("ChimneyRim", true) or copy:FindFirstChild("Chimney", true)
	local smoke = chimney and smokeAt(chimney, Vector3.new(0, 0, 0))
	local start = os.clock()
	local lastPuff = 0
	local restored = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local d = 0.5 * ACCEL * t * t
		local angle = d / WHEEL_RADIUS
		local offset = DIRECTION * d
		for _, entry in moving do
			local part, base, wheel = entry[1], entry[2], entry[3]
			if wheel then
				part.CFrame = (base + offset) * CFrame.Angles(angle, 0, 0) -- cylinders turn about their X axis
			else
				part.CFrame = base + offset
			end
		end
		if smoke then
			local interval = math.clamp(0.9 - t * 0.08, 0.18, 0.9) -- chuffs faster as it speeds up
			if t - lastPuff >= interval then
				lastPuff = t
				smoke:Emit(3)
			end
		end
		-- the next train fades in at the station once the copy is well on its way
		if not restored and t > 4 then
			restored = true
			task.spawn(function()
				for i = 1, 20 do
					setHidden(pieces, 1 - i / 20)
					task.wait(0.06)
				end
				busy -= 1
				if busy == 0 then
					setHidden(pieces, 0)
				end
			end)
		end
		if t >= DURATION then
			conn:Disconnect()
			copy:Destroy()
		end
	end)
end

ReplicatedStorage:WaitForChild("TrainDeparture").OnClientEvent:Connect(function()
	depart()
end)

-- ALL ABOARD screen for this train's passengers
local gui = Instance.new("ScreenGui")
gui.Name = "AllAboard"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local shade = Instance.new("Frame")
shade.Size = UDim2.fromScale(1, 1)
shade.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
shade.BackgroundTransparency = 1
shade.Parent = gui
local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.45)
title.Size = UDim2.fromScale(0.8, 0.12)
title.BackgroundTransparency = 1
title.Font = Enum.Font.FredokaOne
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(250, 204, 60)
title.Text = "ALL ABOARD!"
title.TextTransparency = 1
title.Parent = shade
local sub = title:Clone()
sub.Position = UDim2.fromScale(0.5, 0.56)
sub.Size = UDim2.fromScale(0.7, 0.05)
sub.TextColor3 = Color3.fromRGB(255, 244, 214)
sub.Text = "Your train is leaving for the arena..."
sub.Parent = shade

local function refresh()
	local leaving = player:GetAttribute("Departing") ~= nil
	local character = player.Character
	local arrived = character ~= nil and character:GetAttribute("InMatch") == true
	local show = leaving and not arrived
	if show and not gui.Enabled then
		gui.Enabled = true
		local info = TweenInfo.new(0.8)
		TweenService:Create(shade, info, { BackgroundTransparency = 0.1 }):Play()
		TweenService:Create(title, info, { TextTransparency = 0 }):Play()
		TweenService:Create(sub, info, { TextTransparency = 0 }):Play()
	elseif not show and gui.Enabled then
		gui.Enabled = false
		shade.BackgroundTransparency = 1
		title.TextTransparency = 1
		sub.TextTransparency = 1
	end
end
player:GetAttributeChangedSignal("Departing"):Connect(refresh)
RunService.Heartbeat:Connect(function()
	if gui.Enabled then
		refresh()
	end
end)
