-- Working station clock, added by Claude (Nov 2026).
-- Turns the existing clock face's hands and plays a 3D tick-tock from the tower. The clock's parts, colours
-- and SurfaceGui stay exactly as built: at runtime each hand is placed in an invisible, centred pivot frame
-- (GUI frames rotate around their middle, so the pivot is what lets a hand turn around the clock centre).
-- Time comes from the server clock, so every player sees the same time and hears the ticks together.
-- Settings live as attributes on the ClockFace part: TickSoundId, TickVolume, UtcOffsetHours.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local DEFAULT_TICK_SOUND = "rbxassetid://8140501675" -- "Clock Ticking [2 Ticks]": one tick-tock pair
local DEFAULT_UTC_OFFSET = -5 -- US Eastern standard time
local HEAR_DISTANCE = 140 -- skip the sound entirely when far away

local face, minutePivot, hourPivot, tick
local lastPair = -1

local function findFace()
	local lobby = workspace:FindFirstChild("StationLobby")
	local building = lobby and lobby:FindFirstChild("02_StationBuilding")
	local tower = building and building:FindFirstChild("ClockTower")
	return tower and tower:FindFirstChild("ClockFace")
end

-- Re-parent one hand into a centred square pivot without changing how it looks.
local function pivotFor(gui, hand)
	local length = hand.Size.Y.Scale
	local pivot = Instance.new("Frame")
	pivot.Name = hand.Name .. "Pivot"
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.Size = UDim2.fromScale(length * 2, length * 2)
	pivot.BackgroundTransparency = 1
	pivot.ZIndex = hand.ZIndex
	pivot.Parent = gui
	hand.AnchorPoint = Vector2.new(0.5, 1)
	hand.Position = UDim2.fromScale(0.5, 0.5)
	hand.Size = UDim2.fromScale(hand.Size.X.Scale / (length * 2), 0.5)
	hand.Rotation = 0
	hand.Parent = pivot
	return pivot
end

local function attach(newFace)
	face = newFace
	minutePivot, hourPivot, tick = nil, nil, nil
	if not face then
		return
	end
	local gui = face:FindFirstChildOfClass("SurfaceGui")
	local minute = gui and (gui:FindFirstChild("MinuteHand") or gui:FindFirstChild("MinuteHand", true))
	local hour = gui and (gui:FindFirstChild("HourHand") or gui:FindFirstChild("HourHand", true))
	if not minute or not hour then
		return
	end
	minutePivot = minute.Parent:IsA("SurfaceGui") and pivotFor(gui, minute) or minute.Parent
	hourPivot = hour.Parent:IsA("SurfaceGui") and pivotFor(gui, hour) or hour.Parent
	-- 3D sound from the clock face: clear up close, fading out with distance.
	-- Reuse it if this face was streamed out and back in (same instance), so it never doubles up.
	tick = face:FindFirstChild("ClockTickTock") or Instance.new("Sound")
	tick.Name = "ClockTickTock"
	tick.SoundId = face:GetAttribute("TickSoundId") or DEFAULT_TICK_SOUND
	tick.Volume = face:GetAttribute("TickVolume") or 0.6
	tick.RollOffMode = Enum.RollOffMode.InverseTapered
	tick.RollOffMinDistance = 10
	tick.RollOffMaxDistance = 110
	tick.Parent = face
end

local scan = 0
RunService.Heartbeat:Connect(function(dt)
	-- The lobby can stream out during matches; pick the face up again when it comes back.
	scan += dt
	if scan > 1 or (face and not face.Parent) then
		scan = 0
		local current = findFace()
		if current ~= face then
			attach(current)
		end
	end
	if not face or not minutePivot or not hourPivot then
		return
	end

	local offset = face:GetAttribute("UtcOffsetHours") or DEFAULT_UTC_OFFSET
	local now = workspace:GetServerTimeNow() + offset * 3600
	local second = math.floor(now)
	-- The minute hand steps once per second with the tick; the hour hand moves smoothly.
	minutePivot.Rotation = (second % 3600) / 3600 * 360
	hourPivot.Rotation = (now % 43200) / 43200 * 360

	-- One tick-tock clip every two seconds, started on the same server second for everyone.
	local pair = math.floor(second / 2)
	if pair ~= lastPair then
		lastPair = pair
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = root and (root.Position - face.Position).Magnitude < HEAR_DISTANCE
		if tick and near and tick.IsLoaded then
			tick.TimePosition = 0
			tick:Play()
		end
	end
end)
