-- Claude (Nov 18 2026, Ronaldo: "make the cross cursor slightly better, I feel like it's hard to aim with it").
-- Studio location: StarterPlayer.StarterPlayerScripts.CrosshairStyle (LocalScript).
-- Every gun's Client script draws its crosshair as a bold "+" TextLabel inside a ScreenGui called WeaponCrosshair,
-- moves it to the mouse (the screen middle in shift lock) and turns it red on a hit. This script leaves all of that
-- alone and only redraws the look: four thin lines with a small gap and a centre dot, each with a dark outline so it
-- reads on bright and dark backgrounds. The lines follow the label's colour (red on a hit) and spread a little on
-- a hit, so a hit is easy to see. The Zapotron's charge label under it is not touched.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local LENGTH = 9 -- each line
local THICK = 2
local GAP = 5 -- from the centre to the start of a line
local HIT_GAP = 8

local styled = setmetatable({}, { __mode = "k" }) -- label -> { lines, dot }

local function bar(parent, size)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.ZIndex = 5
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1
	stroke.Transparency = 0.25
	stroke.Parent = f
	f.Parent = parent
	return f
end

local function style(label)
	if styled[label] then
		return
	end
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Size = UDim2.fromOffset(44, 44)
	local lines = {
		{ bar(label, UDim2.fromOffset(THICK, LENGTH)), Vector2.new(0, -1) }, -- top
		{ bar(label, UDim2.fromOffset(THICK, LENGTH)), Vector2.new(0, 1) }, -- bottom
		{ bar(label, UDim2.fromOffset(LENGTH, THICK)), Vector2.new(-1, 0) }, -- left
		{ bar(label, UDim2.fromOffset(LENGTH, THICK)), Vector2.new(1, 0) }, -- right
	}
	local dot = bar(label, UDim2.fromOffset(2, 2))
	dot.Position = UDim2.fromScale(0.5, 0.5)
	styled[label] = { lines = lines, dot = dot, gap = GAP }
end

local function crosshairOf(gui)
	-- the crosshair is the first unnamed "+" label (the Zapotron's charge label is a renamed copy, "Charge")
	for _, child in gui:GetChildren() do
		if child:IsA("TextLabel") and child.Name == "TextLabel" then
			return child
		end
	end
	return nil
end

local function watch(gui)
	if not gui:IsA("ScreenGui") or gui.Name ~= "WeaponCrosshair" then
		return
	end
	local label = crosshairOf(gui) or gui:WaitForChild("TextLabel", 2)
	if label then
		style(label)
	end
end
playerGui.ChildAdded:Connect(watch)
for _, gui in playerGui:GetChildren() do
	watch(gui)
end

RunService.RenderStepped:Connect(function(dt)
	for label, s in styled do
		if not label.Parent then
			styled[label] = nil
			continue
		end
		local color = label.TextColor3
		local hit = color.R > 0.9 and color.G < 0.6 -- the gun scripts tint it red (255, 100, 91) on a hit
		s.gap += ((if hit then HIT_GAP else GAP) - s.gap) * math.min(1, dt * 18)
		for _, line in s.lines do
			local f, dir = line[1], line[2]
			f.BackgroundColor3 = color
			local along = s.gap + LENGTH / 2
			f.Position = UDim2.new(0.5, dir.X * along, 0.5, dir.Y * along)
		end
		s.dot.BackgroundColor3 = color
	end
end)
