-- Claude (Nov 22 2026, Ronaldo's train-station brief): the lobby boards are live queue trackers now.
-- Studio location: ServerScriptService.QueueTrackers (Script). Lobby servers only.
-- Every SurfaceGui tagged "QueueTracker" (the courtyard MAP board, the departure board on the clock arch, the
-- NEXT MAP board behind the clock tower, the ticket office timetable and the sign over the platform) loses its map
-- artwork / names and shows the same boarding information, in big text, from ReplicatedStorage.TrainStatus:
--   empty:     WAITING FOR PLAYERS · 0/20     (and "STEP ONTO THE PLATFORM")
--   boarding:  BOARDING · 7/20                 DEPARTING IN 00:18
-- At a departure the status already holds the next queue, so the boards switch to it at once.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("ServerRole"))
if ServerRole.isMatch() then
	return
end

local status = ReplicatedStorage:WaitForChild("TrainStatus")
local rgb = Color3.fromRGB
local GOLD, CREAM, INK = rgb(250, 204, 60), rgb(255, 244, 214), rgb(16, 22, 26)

local faces = {}

local function label(parent, name, y, h, color)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = UDim2.fromScale(0.5, y)
	t.Size = UDim2.fromScale(0.94, h)
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = color
	t.TextScaled = true
	t.Text = ""
	t.Parent = parent
	return t
end

local function adopt(gui)
	if faces[gui] or not gui:IsA("SurfaceGui") then
		return
	end
	-- hide the old board content (map art, names, NEXT MAP ...); kept, just not shown
	for _, c in gui:GetChildren() do
		if c:IsA("GuiObject") and c.Name ~= "QueueTracker" then
			if c:GetAttribute("ClaudeWasVisible") == nil then
				c:SetAttribute("ClaudeWasVisible", c.Visible)
			end
			c.Visible = false
		end
	end
	local root = gui:FindFirstChild("QueueTracker") or Instance.new("Frame")
	root.Name = "QueueTracker"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = INK
	root.BorderSizePixel = 0
	root:ClearAllChildren()
	root.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = root
	faces[gui] = {
		heading = label(root, "Heading", 0.05, 0.18, GOLD),
		state = label(root, "State", 0.27, 0.36, CREAM),
		timer = label(root, "Timer", 0.67, 0.26, GOLD),
	}
end

local function refresh()
	local state = status:GetAttribute("State") or "WAITING"
	local count = status:GetAttribute("Count") or 0
	local capacity = status:GetAttribute("Capacity") or 20
	local departsAt = status:GetAttribute("DepartsAt")
	local train = status:GetAttribute("TrainId") or 1
	local heading = "PLATFORM 1 · TRAIN " .. train
	local line, timer
	if state == "BOARDING" and departsAt then
		local s = math.max(0, math.ceil(departsAt - workspace:GetServerTimeNow()))
		line = string.format("BOARDING · %d/%d", count, capacity)
		timer = string.format("DEPARTING IN %02d:%02d", s // 60, s % 60)
	else
		line = string.format("WAITING FOR PLAYERS · %d/%d", count, capacity)
		timer = "STEP ONTO THE PLATFORM"
	end
	for gui, f in faces do
		if gui.Parent then
			f.heading.Text = heading
			f.state.Text = line
			f.timer.Text = timer
		else
			faces[gui] = nil
		end
	end
end

for _, gui in CollectionService:GetTagged("QueueTracker") do
	adopt(gui)
end
CollectionService:GetInstanceAddedSignal("QueueTracker"):Connect(function(gui)
	adopt(gui)
	refresh()
end)
status.AttributeChanged:Connect(refresh)
refresh()
while true do
	task.wait(0.25)
	refresh()
end
