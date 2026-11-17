-- Brainrot health bars, added by Claude (Nov 2026, UI redesign brief).
-- Every brainrot in a wave gets an arcade health bar floating just above its head: its name in bold
-- white cartoon letters with a dark outline, and under it a thick rounded bar with a dark outline whose
-- fill shrinks as it takes damage (white when healthy, yellow around half, red near death).
-- The height is measured once per kind from the brainrot's own model (ReplicatedStorage.EnemyIcons),
-- so tall ones like Frigo Camello, Lirili and Saturnita never have the bar sink into them. Bars always
-- face the camera, stay hidden during spawn entrances, and disappear the moment a brainrot dies.
-- (user follow-up) A bar only shows once that brainrot has been hit, the bars are a size smaller, and
-- Roblox's own grey humanoid health bar / name tag is switched off.
-- Purely visual and client side: the old server bars (EnemyHealth) are just switched off locally.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local INK = Color3.fromRGB(34, 24, 44)
local WHITE = Color3.fromRGB(255, 255, 255)
local YELLOW = Color3.fromRGB(255, 208, 48)
local RED = Color3.fromRGB(240, 64, 56)
local CLEARANCE = 1.6 -- studs between the top of the brainrot and the bottom of its bar
local MAX_DISTANCE = 90

-- a plain folder: billboards nested inside a ScreenGui are not drawn
local gui = Instance.new("Folder")
gui.Name = "BrainrotHealthBars"
gui.Parent = player:WaitForChild("PlayerGui")

local heightCache = {} -- kind -> studs from the root up to the top of the model
local bars = {} -- enemy -> bar state

-- Highest visible point of a model, measured from its HumanoidRootPart.
local function measure(model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local top = -math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and p.Transparency < 1 then
			-- the top of a rotated part: its three half-sizes projected on world up
			local cf = p.CFrame
			local reach = math.abs(cf.RightVector.Y) * p.Size.X / 2 + math.abs(cf.UpVector.Y) * p.Size.Y / 2 + math.abs(cf.LookVector.Y) * p.Size.Z / 2
			top = math.max(top, p.Position.Y + reach)
		end
	end
	if top == -math.huge then
		return nil
	end
	return top - root.Position.Y
end

local function heightFor(enemy)
	local kind = enemy.Name
	if heightCache[kind] then
		return heightCache[kind]
	end
	-- the clean copy in EnemyIcons is in its rest pose, so the number is the same every wave
	local icons = ReplicatedStorage:FindFirstChild("EnemyIcons")
	local copy = icons and icons:FindFirstChild(kind)
	local h = (copy and measure(copy)) or measure(enemy) or 6
	heightCache[kind] = h
	return h
end

local function stroke(obj, thickness)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = INK
	s.LineJoinMode = Enum.LineJoinMode.Round
	if not obj:IsA("TextLabel") then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = obj
	return s
end

local function round(obj)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = obj
end

-- white (healthy) -> yellow (about half) -> red (nearly dead)
local function fillColor(f)
	if f >= 0.7 then
		return WHITE
	elseif f >= 0.45 then
		return YELLOW:Lerp(WHITE, (f - 0.45) / 0.25)
	elseif f >= 0.2 then
		return RED:Lerp(YELLOW, (f - 0.2) / 0.25)
	end
	return RED
end

local function hideServerBar(enemy)
	local old = enemy:FindFirstChild("EnemyHealth")
	if old and old:IsA("BillboardGui") then
		old.Enabled = false
	end
end

local function build(enemy)
	local root = enemy:FindFirstChild("HumanoidRootPart")
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local boss = enemy:GetAttribute("IsBoss") == true
	local width = if boss then 180 else 112
	local barHeight = if boss then 20 else 16 -- Claude: a little taller so the HP number fits inside
	local nameSize = if boss then 21 else 16

	local board = Instance.new("BillboardGui")
	board.Name = enemy.Name
	board.Adornee = root
	board.Size = UDim2.fromOffset(width + 12, nameSize + barHeight + 14)
	board.SizeOffset = Vector2.new(0, 0.5) -- grow upward from the anchor point, so the bar's bottom sits at the offset
	board.StudsOffsetWorldSpace = Vector3.new(0, heightFor(enemy) + CLEARANCE, 0)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = MAX_DISTANCE
	board.Enabled = false

	local name = Instance.new("TextLabel")
	name.Name = "BrainrotName"
	name.BackgroundTransparency = 1
	name.AnchorPoint = Vector2.new(0.5, 0)
	name.Position = UDim2.new(0.5, 0, 0, 0)
	name.Size = UDim2.new(1, 40, 0, nameSize + 4)
	name.Font = Enum.Font.FredokaOne
	name.TextSize = nameSize
	name.TextColor3 = WHITE
	name.Text = enemy:GetAttribute("CharacterName") or enemy.Name
	name.Parent = board
	stroke(name, if boss then 2.5 else 2)

	local track = Instance.new("Frame")
	track.Name = "Bar"
	track.AnchorPoint = Vector2.new(0.5, 1)
	track.Position = UDim2.new(0.5, 0, 1, -4)
	track.Size = UDim2.fromOffset(width, barHeight)
	track.BackgroundColor3 = Color3.fromRGB(58, 44, 70)
	track.ClipsDescendants = false
	track.Parent = board
	round(track)
	local trackStroke = stroke(track, if boss then 3 else 2.5)
	local hitScale = Instance.new("UIScale")
	hitScale.Parent = track

	-- pale trail that slides down after a hit, so you can see how much the shot took
	local trail = Instance.new("Frame")
	trail.Name = "Trail"
	trail.BorderSizePixel = 0
	trail.Position = UDim2.fromOffset(3, 3)
	trail.Size = UDim2.new(1, -6, 1, -6)
	trail.BackgroundColor3 = Color3.fromRGB(255, 140, 120)
	trail.Parent = track
	round(trail)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Position = UDim2.fromOffset(3, 3)
	fill.Size = UDim2.new(1, -6, 1, -6)
	fill.BackgroundColor3 = WHITE
	fill.Parent = track
	round(fill)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	shine.Parent = fill

	-- Claude (Nov 2026, user request): exact hit points inside the bar, e.g. "45 / 60"
	local hpText = Instance.new("TextLabel")
	hpText.Name = "HP"
	hpText.BackgroundTransparency = 1
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.Font = Enum.Font.FredokaOne
	hpText.TextSize = if boss then 14 else 12
	hpText.TextColor3 = WHITE
	hpText.ZIndex = 3
	hpText.Text = ""
	hpText.Parent = track
	stroke(hpText, 2)

	board.Parent = gui
	local state = {
		hpText = hpText,
		hpShownText = -1,
		trackStroke = trackStroke,
		hitScale = hitScale,
		flash = 0,
		lastHealth = humanoid.Health,
		enemy = enemy,
		humanoid = humanoid,
		board = board,
		fill = fill,
		trail = trail,
		shown = 1, -- what the fill shows now (eases toward the real health)
		trailShown = 1,
		trailHold = 0,
		hit = humanoid.Health < humanoid.MaxHealth, -- only show once it has taken damage
	}
	bars[enemy] = state
	-- Roblox's built-in overhead health bar and name
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hideServerBar(enemy)
	enemy.ChildAdded:Connect(function(c)
		if c.Name == "EnemyHealth" then
			task.defer(hideServerBar, enemy)
		end
	end)
end

-- Damage numbers (Claude, Nov 2026, user request): every hit throws a number off the brainrot in that
-- brainrot's own colour. They scatter: random spot, tilt, size and drift, so a spray of bullets looks like
-- a burst of confetti numbers. Big hits are larger; the killing hit is a big gold number with a "!".
local TweenService = game:GetService("TweenService")
local GOLD = Color3.fromRGB(255, 194, 56)
local MAX_NUMBERS = 45
local liveNumbers = 0
local rng = Random.new()
local kindColor = {} -- kind -> bright version of the brainrot's main colour
local function colorFor(enemy)
	local kind = enemy.Name
	if kindColor[kind] then
		return kindColor[kind]
	end
	local icons = ReplicatedStorage:FindFirstChild("EnemyIcons")
	local model = (icons and icons:FindFirstChild(kind)) or enemy
	local tally = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.5 then
			local hue, sat, val = p.Color:ToHSV()
			if sat > 0.3 and val > 0.3 then
				local key = math.floor(hue * 24)
				tally[key] = (tally[key] or 0) + p.Size.X * p.Size.Y * p.Size.Z
			end
		end
	end
	local best, bestVolume
	for key, volume in tally do
		if not bestVolume or volume > bestVolume then
			best, bestVolume = key, volume
		end
	end
	local c = if best then Color3.fromHSV((best + 0.5) / 24, 0.72, 1) else WHITE
	kindColor[kind] = c
	return c
end
local function damageNumber(enemy, s, amount, killed)
	local root = enemy:FindFirstChild("HumanoidRootPart")
	if not root or amount < 0.5 or liveNumbers >= MAX_NUMBERS then
		return
	end
	liveNumbers += 1
	local height = heightFor(enemy)
	local share = math.clamp(amount / math.max(s.humanoid.MaxHealth, 1), 0, 1)
	local big = killed or share >= 0.25
	local base = Vector3.new(rng:NextNumber(-1.8, 1.8), height * rng:NextNumber(0.45, 0.9), rng:NextNumber(-1.8, 1.8))
	local drift = Vector3.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(2, 3.4), rng:NextNumber(-1.6, 1.6))
	local board = Instance.new("BillboardGui")
	board.Name = "DamageNumber"
	board.Adornee = root
	board.Size = UDim2.fromOffset(190, 60)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = 140
	board.StudsOffsetWorldSpace = base
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = tostring(math.max(1, math.round(amount))) .. (if killed then "!" else "")
	label.TextSize = if killed then 40 elseif big then 34 else rng:NextInteger(22, 29)
	-- the brainrot's colour, each number a slightly different tint
	label.TextColor3 = if killed then GOLD else colorFor(enemy):Lerp(WHITE, rng:NextNumber(0, 0.4))
	local tilt = rng:NextNumber(-18, 18)
	label.Rotation = tilt
	label.Parent = board
	local outline = stroke(label, if big then 3 else 2.5)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = label
	board.Parent = gui
	local life = if big then 0.95 else 0.7
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if big then 1.15 else 1 }):Play()
	TweenService:Create(board, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = base + drift }):Play()
	TweenService:Create(label, TweenInfo.new(life, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Rotation = -tilt * 0.4 }):Play()
	local fade = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life - 0.22)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	task.delay(life + 0.02, function()
		liveNumbers -= 1
		board:Destroy()
	end)
end

local function remove(enemy)
	local state = bars[enemy]
	if state then
		state.board:Destroy()
		bars[enemy] = nil
	end
end

local function watchFolder(folder)
	for _, e in folder:GetChildren() do
		if e:IsA("Model") then
			task.defer(build, e)
		end
	end
	folder.ChildAdded:Connect(function(e)
		if e:IsA("Model") then
			-- parts and the humanoid can stream in a moment after the model
			e:WaitForChild("HumanoidRootPart", 10)
			e:WaitForChild("Humanoid", 10)
			if e.Parent == folder and not bars[e] then
				build(e)
			end
		end
	end)
	folder.ChildRemoved:Connect(remove)
end

for _, c in workspace:GetChildren() do
	if c.Name == "ActiveEnemies" and c:IsA("Folder") then
		watchFolder(c)
	end
end
workspace.ChildAdded:Connect(function(c)
	if c.Name == "ActiveEnemies" and c:IsA("Folder") then
		watchFolder(c)
	end
end)

-- Claude fix: a brainrot that appears at an awkward moment (wave skips, test spawns, a folder swapped
-- mid-wave) could miss the events above and keep the old dark bar. A quick sweep a few times a second
-- gives every brainrot in a wave the new bar and switches the old one off, whatever happened.
local sweepClock = 0
local function sweep()
	for _, folder in workspace:GetChildren() do
		if folder.Name == "ActiveEnemies" and folder:IsA("Folder") then
			for _, e in folder:GetChildren() do
				if e:IsA("Model") then
					hideServerBar(e)
					if not bars[e] and e:FindFirstChild("HumanoidRootPart") and e:FindFirstChildOfClass("Humanoid") then
						build(e)
					end
				end
			end
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	sweepClock += dt
	if sweepClock >= 0.25 then
		sweepClock = 0
		sweep()
	end
	for enemy, s in bars do
		if not enemy.Parent then
			remove(enemy)
			continue
		end
		local h = s.humanoid
		local f = if h.MaxHealth > 0 then math.clamp(h.Health / h.MaxHealth, 0, 1) else 0
		-- hidden while the spawn entrance plays and the moment it dies
		-- Claude: damage number + white flash on every drop in health (also the killing hit)
		local hpNow = h.Health
		if hpNow < s.lastHealth and enemy:GetAttribute("Spawning") ~= true then
			damageNumber(enemy, s, s.lastHealth - hpNow, hpNow <= 0)
			s.flash = 1
		end
		s.lastHealth = hpNow
		local alive = h.Health > 0 and enemy:GetAttribute("Ragdolled") ~= true and enemy:GetAttribute("LiriliState") ~= "Dead"
		if not s.hit and h.Health < h.MaxHealth then
			s.hit = true
			s.shown, s.trailShown = 1, 1 -- start full so the first hit is visible
		end
		s.board.Enabled = alive and s.hit and enemy:GetAttribute("Spawning") ~= true
		if not alive or not s.hit then
			continue
		end
		-- fill snaps quickly, trail waits a beat then slides down
		s.shown += (f - s.shown) * math.min(1, dt * 18)
		if f < s.trailShown then
			s.trailHold += dt
			if s.trailHold > 0.35 then
				s.trailShown += (f - s.trailShown) * math.min(1, dt * 6)
			end
		else
			s.trailShown = f
			s.trailHold = 0
		end
		if math.abs(s.trailShown - f) < 0.002 then
			s.trailHold = 0
		end
		s.fill.Size = UDim2.new(s.shown, -6 * s.shown, 1, -6)
		s.fill.Visible = s.shown > 0.003
		s.trail.Size = UDim2.new(s.trailShown, -6 * s.trailShown, 1, -6)
		s.trail.Visible = s.trailShown > s.shown + 0.003
		s.fill.BackgroundColor3 = fillColor(f)
		if s.flash > 0 then
			s.flash = math.max(0, s.flash - dt * 6)
			s.trackStroke.Color = INK:Lerp(WHITE, s.flash)
			s.hitScale.Scale = 1 + 0.14 * s.flash
		end
		local whole = math.ceil(hpNow)
		if whole ~= s.hpShownText then
			s.hpShownText = whole
			s.hpText.Text = string.format("%d / %d", whole, h.MaxHealth)
		end
	end
end)
