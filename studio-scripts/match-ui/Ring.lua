-- Claude (Nov 21 2026): a countdown ring for billboards: segments round a circle that go dark as time runs out,
-- with a number in the middle. Used over downed players (DownedClient) and placed turrets (GadgetTimers).
--   local r = Ring.new(parent, size)   r:set(fraction 0..1, color, text)   r.frame
-- Studio location: StarterPlayer.StarterPlayerScripts.Client.UI.Ring (ModuleScript)
local Ring = {}
Ring.__index = Ring

local SEGMENTS = 30
local INK = Color3.fromRGB(20, 33, 61)
local CREAM = Color3.fromRGB(253, 243, 220)
local DIM = Color3.fromRGB(70, 70, 80)

function Ring.new(parent: Instance, size: number)
	local self = setmetatable({}, Ring)
	local f = Instance.new("Frame")
	f.Name = "CountdownRing"
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundTransparency = 1
	f.Parent = parent
	-- a cream disc with an ink rim behind the segments
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(1, 1)
	disc.BackgroundColor3 = CREAM
	disc.Parent = f
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = disc
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = math.max(2, size / 22)
	s.Parent = disc
	self.segments = {}
	local r = size * 0.38
	local segW, segH = math.max(3, size * 0.075), math.max(5, size * 0.15)
	for i = 1, SEGMENTS do
		local a = (i - 0.5) / SEGMENTS * math.pi * 2 -- clockwise from the top
		local seg = Instance.new("Frame")
		seg.Name = "Seg" .. i
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r)
		seg.Size = UDim2.fromOffset(segW, segH)
		seg.Rotation = math.deg(a)
		seg.BorderSizePixel = 0
		seg.BackgroundColor3 = DIM
		seg.Parent = f
		local sc = Instance.new("UICorner")
		sc.CornerRadius = UDim.new(0.5, 0)
		sc.Parent = seg
		self.segments[i] = seg
	end
	local t = Instance.new("TextLabel")
	t.Name = "Seconds"
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.52)
	t.Size = UDim2.fromScale(0.52, 0.42)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = INK
	t.Text = ""
	t.Parent = f
	self.frame = f
	self.label = t
	return self
end

function Ring:set(fraction: number, color: Color3, text: string?)
	local lit = math.ceil(math.clamp(fraction, 0, 1) * SEGMENTS - 1e-6)
	for i, seg in self.segments do
		seg.BackgroundColor3 = if i <= lit then color else DIM
		seg.BackgroundTransparency = if i <= lit then 0 else 0.55
	end
	if text then
		self.label.Text = text
	end
end

return Ring
