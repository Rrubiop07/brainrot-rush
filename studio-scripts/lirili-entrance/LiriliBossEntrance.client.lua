-- Lirili Larila boss entrance, added by Claude (Nov 2026).
-- Cinematic intro for the boss: "BOSS — LIRILI LARILA" with a 10 second countdown, his clock ringing the
-- whole countdown, a storm that starts as just wind and builds until sand nearly fills the screen, spiralling
-- into his spawn point, then a tornado that hides him and breaks apart to reveal him. Everything runs from the server's SpawnAt timestamp
-- (EnemySpawnPresentation, kind "Storm"), so every player sees and hears it at the same moment.
-- The server keeps him hidden and frozen until 13.0 s and starts his normal AI at 13.7 s; nothing here
-- touches his stats, attacks or targeting ring. Wind and shake are visual only: movement is untouched.
-- If he is removed (round ends during the countdown) every effect and sound is cleared at once.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local TAG = "BrainrotSpawnPresentation"
local KIND = "Storm"

-- Timeline, seconds after SpawnAt.
-- (user: 10 second countdown, starting with just wind and building up gradually)
local COUNTDOWN = 10 -- 10 → 0
local STAGE_GUST = 0 -- 10 left: just wind, curving round the spawn point
local STAGE_STREAKS = 1 -- 9 left: stronger wind, more streaks
local STAGE_SAND = 2 -- 8 left: (user: shorter wind-only start) sand starts blowing in sideways and circling
local STAGE_HAZE = 6.5 -- sand begins to blow across the screen
local STAGE_RUSH = 8.5 -- 1.5 left: heavy rush, tight spiral, the screen nearly full of sand
local TORNADO_FULL = 10.6 -- 0: sand pulled in and up into a tornado that covers him
local REVEAL = 13.0 -- (user: tornado lasts longer) it spins ~2.5 s, then breaks apart and he is revealed
local BREAK_END = 13.7 -- server releases him here
local SHAKE_END = 15.2 -- shake fades out after the fight has started
local LIFETIME = 15.4

-- Sounds. The ring is Lirili's own clock alarm; the wind is a free Pro Sound Effects clip.
local RING_ID = "rbxassetid://3270235822"
local RING_FALLBACK = "rbxasset://sounds/volume_slider.ogg"
local RING_VOLUME = 0.65
local WIND_ID = "rbxassetid://9119462099" -- "Spiraling Wind Data Tunnel Travelling 1 (SFX)"
local WIND_VOLUME = 0.9

-- Storm look.
local GRAINS = 420 -- user: lots of sand in the air to form the tornado
local STREAKS = 34
local RINGS, RING_BLOCKS = 12, 12
local TORNADO_HEIGHT = 20 -- Lirili is about 14.5 tall
local TORNADO_BASE_RADIUS = 9 -- and about 15.7 wide
local SAND = { Color3.fromRGB(226, 194, 128), Color3.fromRGB(204, 166, 100), Color3.fromRGB(182, 142, 84) }
local WIND_COLOR = Color3.fromRGB(222, 232, 240)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local active = {} -- enemy -> storm state
local seen = setmetatable({}, { __mode = "k" })

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function ramp(t, from, length)
	return ease((t - from) / length)
end

local function part(parent, name, size, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- How strong the storm is at time t (0 calm .. ~1.2 tornado).
local function intensity(t)
	-- starts as a breeze and keeps building the whole countdown
	local build = math.clamp(t / COUNTDOWN, 0, 1) ^ 1.5
	return (0.12 + 0.88 * build) * ramp(t, 0, 0.8) + 0.2 * ramp(t, COUNTDOWN, 0.3)
end
-- Camera shake strength in radians: light, rising with the storm, fading out after the reveal.
local function shakeAmount(t)
	local rise = 0.0012 + 0.0075 * math.clamp(t / COUNTDOWN, 0, 1) ^ 1.6 + 0.004 * ramp(t, COUNTDOWN, 0.3)
	return rise * (1 - ramp(t, BREAK_END, SHAKE_END - BREAK_END)) * ramp(t, 0, 0.3)
end

---------------------------------------------------------------------------------------------------
-- Countdown banner

-- Claude: arcade restyle (UI redesign): a chunky ribbon with a gold BOSS tag and the name in cartoon
-- lettering, and the countdown in a big round badge that pops each second and turns orange, then red.
local BANNER_INK = Color3.fromRGB(34, 24, 44)
local BANNER_CREAM = Color3.fromRGB(255, 248, 228)
local BANNER_ORANGE = Color3.fromRGB(255, 150, 40)
local BANNER_RED = Color3.fromRGB(240, 70, 60)
local BANNER_ACCENT = Color3.fromRGB(242, 108, 72) -- coral, sandy-storm warm

local function bannerStroke(obj, thickness, color)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or BANNER_INK
	s.LineJoinMode = Enum.LineJoinMode.Round
	if obj:IsA("GuiButton") or obj:IsA("Frame") or obj:IsA("CanvasGroup") then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = obj
	return s
end

local function bannerText(parent, text, color, strokeSize, maxSize)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = l
	if strokeSize > 0 then
		bannerStroke(l, strokeSize)
	end
	return l
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LiriliBossIntro"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	local haze = Instance.new("Frame")
	haze.Name = "SandHaze"
	haze.BorderSizePixel = 0
	haze.Size = UDim2.fromScale(1, 1)
	haze.BackgroundColor3 = Color3.fromRGB(196, 158, 96)
	haze.BackgroundTransparency = 1
	haze.ZIndex = 0
	haze.Parent = gui
	-- the whole banner fades as one piece
	local holder = Instance.new("CanvasGroup")
	holder.Name = "Banner"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0.13, 0)
	holder.Size = UDim2.fromOffset(600, 330) -- room for the badge pop
	holder.ZIndex = 2
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	-- ribbon with the name
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.fromOffset(300, 34)
	ribbon.Size = UDim2.fromOffset(500, 100)
	ribbon.Rotation = -2
	ribbon.BackgroundColor3 = BANNER_ACCENT
	ribbon.Parent = holder
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 24)
	rc.Parent = ribbon
	bannerStroke(ribbon, 6)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.8
	shine.Position = UDim2.new(0, 14, 0, 8)
	shine.Size = UDim2.new(1, -28, 0, 14)
	shine.Parent = ribbon
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = shine
	local title = bannerText(ribbon, "LIRILI LARILA", Color3.new(1, 1, 1), 4, 62)
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, 6)
	title.Size = UDim2.new(1, -44, 1, -30)
	-- gold BOSS tag sitting on the ribbon's top edge
	local tag = Instance.new("Frame")
	tag.Name = "BossTag"
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromOffset(300, 34)
	tag.Size = UDim2.fromOffset(178, 52)
	tag.Rotation = -4
	tag.BackgroundColor3 = Color3.fromRGB(255, 206, 50)
	tag.Parent = holder
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = tag
	bannerStroke(tag, 5)
	local tagText = bannerText(tag, "! BOSS !", BANNER_INK, 0, 40)
	tagText.Size = UDim2.new(1, -20, 1, -10)
	tagText.Position = UDim2.fromOffset(10, 4)
	-- countdown badge
	local badge = Instance.new("Frame")
	badge.Name = "CountBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromOffset(300, 216)
	badge.Size = UDim2.fromOffset(128, 128)
	badge.BackgroundColor3 = BANNER_CREAM
	badge.Parent = holder
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = badge
	bannerStroke(badge, 7)
	local countScale = Instance.new("UIScale")
	countScale.Parent = badge
	local count = bannerText(badge, "10", BANNER_INK, 0, 92)
	count.Name = "Countdown"
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.new(0.5, 0, 0.5, 4)
	count.Size = UDim2.fromScale(0.78, 0.7)
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, haze = haze, holder = holder, scale = scale, badge = badge, count = count, countScale = countScale }
end

local function updateGui(ui, t)
	-- fit small screens, slam in big and settle
	local vp = workspace.CurrentCamera.ViewportSize
	-- Claude (user: "why do the countdowns and titles take the entire screen"): about a third of the old size
	local fit = math.clamp(math.min(vp.X / 1300, vp.Y / 1150), 0.32, 0.6)
	ui.scale.Scale = fit * (1 + 0.6 * (1 - ramp(t, 0, 0.22)))
	local left = math.max(0, math.ceil(COUNTDOWN - t - 1e-6))
	ui.count.Text = tostring(left)
	local intoSecond = if left > 0 then (t % 1) else t - COUNTDOWN
	ui.countScale.Scale = 1 + 0.3 * (1 - ease(intoSecond / 0.25))
	-- danger colors, always with the number on them
	ui.badge.BackgroundColor3 = if left <= 1 then BANNER_RED elseif left <= 3 then BANNER_ORANGE else BANNER_CREAM
	ui.count.TextColor3 = if left <= 3 then Color3.new(1, 1, 1) else BANNER_INK
	-- sandy haze: creeps in, nearly fills the view at 0, clears as the tornado breaks
	local hazeAmount = 0.62 * ramp(t, STAGE_HAZE, STAGE_RUSH - STAGE_HAZE + 1.2) * (1 - ramp(t, REVEAL, 0.8))
	ui.haze.BackgroundTransparency = 1 - hazeAmount
	ui.holder.GroupTransparency = ramp(t, REVEAL + 0.2, 0.6)
end

---------------------------------------------------------------------------------------------------
-- Storm parts

local function newGrain(rng, c, g, startT)
	-- Grains blow in from the upwind side, far out, then spiral into the spawn point.
	g.theta0 = c.windAngle + rng:NextNumber(-0.7, 0.7)
	g.r0 = rng:NextNumber(26, 55)
	g.h0 = rng:NextNumber(0.25, 1.4)
	g.air = rng:NextNumber(0, 1) -- how high the wind lifts this grain once the rush starts
	g.s = 0
	g.born = startT
end

local function spiralPoint(c, theta0, r0, s, k, w)
	local r = r0 * math.exp(-k * s)
	local theta = theta0 + w * s
	return Vector3.new(math.cos(theta) * r, 0, math.sin(theta) * r), r, theta
end

local function tornadoPoint(c, level, angle, t)
	local radius = TORNADO_BASE_RADIUS + 4.5 * level
	local wobble = Vector3.new(math.sin(t * 6), 0, math.cos(t * 5)) * 0.6 * level
	return c.origin + Vector3.new(math.cos(angle) * radius, level * TORNADO_HEIGHT, math.sin(angle) * radius) + wobble, radius
end

local function buildStorm(enemy, stamp, origin)
	local rng = Random.new(math.floor(stamp * 1000) % 2147483647)
	local c = { enemy = enemy, stamp = stamp, origin = origin, rng = rng }
	c.windAngle = rng:NextNumber(0, math.pi * 2)
	c.model = Instance.new("Model")
	c.model.Name = "LiriliStorm"
	c.model.Parent = workspace

	c.grains = {}
	for i = 1, GRAINS do
		local size = rng:NextNumber(0.35, 0.85)
		local g = { part = part(c.model, "SandGrain", Vector3.one * size, SAND[i % 3 + 1], Enum.Material.Sand) }
		g.spin = rng:NextNumber(-8, 8)
		g.level = rng:NextNumber(0, 1)
		g.angle = rng:NextNumber(0, math.pi * 2)
		g.order = i
		newGrain(rng, c, g, -rng:NextNumber(0, 3)) -- staggered so they don't all arrive together
		g.s = rng:NextNumber(0, 2.5)
		table.insert(c.grains, g)
	end
	c.streaks = {}
	for i = 1, STREAKS do
		local len = rng:NextNumber(2.5, 6)
		local s = { part = part(c.model, "WindStreak", Vector3.new(0.12, 0.12, len), WIND_COLOR, Enum.Material.Neon) }
		s.order = i
		s.theta0 = rng:NextNumber(0, math.pi * 2)
		s.r0 = rng:NextNumber(14, 40)
		s.h = rng:NextNumber(1.2, 9)
		s.s = rng:NextNumber(0, 3)
		s.life = rng:NextNumber(1.4, 2.4)
		s.level = rng:NextNumber(0.05, 0.95)
		table.insert(c.streaks, s)
	end
	c.bands = {}
	for ring = 1, RINGS do
		local level = (ring - 1) / (RINGS - 1)
		local radius = TORNADO_BASE_RADIUS + 4.5 * level
		local arc = 2 * math.pi * radius / RING_BLOCKS
		local band = { level = level, radius = radius, offset = ring * 0.6, speed = 9 * (1 + 0.15 * level), blocks = {} }
		for i = 1, RING_BLOCKS do
			local size = Vector3.new(arc * 0.95, TORNADO_HEIGHT / RINGS * 1.3, 1.3)
			local p = part(c.model, "TornadoBand", size, SAND[(ring + i) % 3 + 1], Enum.Material.Sand)
			table.insert(band.blocks, { part = p, size = size, angle = i * 2 * math.pi / RING_BLOCKS })
		end
		table.insert(c.bands, band)
	end
	-- A cloud of blowing sand riding the tornado so the funnel looks full.
	c.dust = {}
	local anchor = part(c.model, "SandCloudAnchor", Vector3.one, SAND[1])
	anchor.CFrame = CFrame.new(origin)
	for i = 1, 8 do
		local a = Instance.new("Attachment")
		a.Parent = anchor
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(SAND[1], SAND[3])
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(3, 6)
		e.SpreadAngle = Vector2.new(30, 30)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-120, 120)
		e.LightInfluence = 0.4
		e.Rate = 0
		e.Parent = a
		table.insert(c.dust, { attachment = a, emitter = e, level = (i - 0.5) / 8, phase = i * 0.785 })
	end
	-- Sand across the screen: a sandy haze over the view and clouds and grains blowing past the camera.
	c.screenSand = part(workspace, "LiriliScreenSand", Vector3.new(46, 26, 8), SAND[1])
	c.screenSand.Parent = c.model
	c.screenEmitters = {}
	for i, spec in {
		{ "rbxasset://textures/particles/smoke_main.dds", NumberRange.new(2.5, 6), NumberRange.new(28, 40), 0.25 },
		{ "rbxasset://textures/particles/sparkles_main.dds", NumberRange.new(0.25, 0.6), NumberRange.new(40, 60), 0.05 },
	} do
		local e = Instance.new("ParticleEmitter")
		e.Texture = spec[1]
		e.Color = ColorSequence.new(SAND[1], SAND[2])
		e.Size = NumberSequence.new(spec[2].Min, spec[2].Max)
		e.Speed = spec[3]
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec[4]), NumberSequenceKeypoint.new(0.8, spec[4] + 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.8, 1.3)
		e.EmissionDirection = Enum.NormalId.Right
		e.SpreadAngle = Vector2.new(8, 15)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.LightInfluence = 0.5
		e.Rate = 0
		e.Parent = c.screenSand
		c.screenEmitters[i] = e
	end
	c.ui = buildGui()

	-- Sounds play in 2D so everybody hears them the same, wherever they stand.
	local ring = Instance.new("Sound")
	ring.Name = "LiriliIntroRing"
	ring.SoundId = RING_ID
	ring.Looped = true
	ring.Volume = RING_VOLUME
	ring.Parent = SoundService
	c.ring = ring
	local wind = Instance.new("Sound")
	wind.Name = "LiriliIntroWind"
	wind.SoundId = WIND_ID
	wind.Looped = true
	wind.Volume = 0
	wind.Parent = SoundService
	c.wind = wind
	return c
end

local function destroyStorm(c)
	if c.model then
		c.model:Destroy()
	end
	if c.ui then
		c.ui.gui:Destroy()
	end
	for _, s in { c.ring, c.wind } do
		if s then
			s:Stop()
			s:Destroy()
		end
	end
end

local function updateSounds(c, t)
	-- Ring: continuous from 5 to 0, then stops. Started late? Join it where it is.
	if t < COUNTDOWN then
		if not c.ringStarted then
			c.ringStarted = true
			if not c.ring.IsLoaded then
				-- if the alarm can't load quickly, the built-in tick keeps the countdown audible
				task.delay(0.6, function()
					if c.ring.Parent and not c.ring.IsLoaded then
						c.ring.SoundId = RING_FALLBACK
						c.ring:Play()
					end
				end)
			end
			c.ring.TimePosition = math.max(0, t)
			c.ring:Play()
		end
	elseif c.ring.IsPlaying then
		c.ring:Stop()
	end
	-- Wind swells with the storm and dies away after the reveal.
	if not c.windStarted and t < REVEAL then
		c.windStarted = true
		c.wind:Play()
	end
	c.wind.Volume = WIND_VOLUME * math.min(1, intensity(t)) * (1 - ramp(t, REVEAL, 1.6))
end

local function updateStorm(c, t, dt)
	local I = intensity(t)
	local cframes, parts = {}, {}
	local function put(p, cf)
		table.insert(parts, p)
		table.insert(cframes, cf)
	end

	-- Sand grains --------------------------------------------------------------
	-- none while it's just wind, then more and more sand until every grain is flying
	local grainCount = math.floor(GRAINS * math.clamp((t - STAGE_SAND) / (STAGE_RUSH - STAGE_SAND + 0.5), 0, 1) ^ 1.1)
	local rush = ramp(t, STAGE_RUSH, 0.3)
	-- Claude (user): each grain blows in sideways from the windy side, then keeps circling the spawn point
	-- (never vanishing into the middle) on a ring that tightens and speeds up smoothly until it becomes the
	-- tornado at 0. Grains step along every frame, so speed changes never make them jump.
	local build = math.clamp((t - STAGE_SAND) / (COUNTDOWN - STAGE_SAND), 0, 1)
	local ringRadius = 30 + (TORNADO_BASE_RADIUS + 3 - 30) * build -- where the sand circles
	local swirl = 10 + 14 * build -- studs per second around the circle (user: a bit faster, smoother)
	local settle = 0.6 + 0.6 * build -- how quickly a grain closes in on its circle
	for _, g in c.grains do
		local p = g.part
		if t < COUNTDOWN then
			if g.order > grainCount then
				p.Transparency = 1
				continue
			end
			if not g.r then
				-- first time it shows: far out on the windy side
				g.r, g.theta, g.s = g.r0, g.theta0, 0
				g.band = c.rng:NextNumber(0.65, 1.35)
			end
			g.s += dt
			local goal = ringRadius * g.band
			g.r += (goal - g.r) * (1 - math.exp(-settle * dt))
			g.theta += swirl / math.max(g.r, 4) * dt
			local r = g.r
			local offset = Vector3.new(math.cos(g.theta) * r, 0, math.sin(g.theta) * r)
			-- sand gets swept up into the air as it nears the spawn point, more and higher as the storm builds
			local near = math.clamp(1 - r / g.r0, 0, 1)
			local lift = near * (1.2 + 2.5 * build) + g.air * (0.8 + 7 * build) * near
			local pos = c.origin + offset + Vector3.new(0, g.h0 + lift + math.sin(t * 2.2 + g.order) * 0.2, 0)
			g.last = pos
			p.Transparency = 0.05 + 0.95 * (1 - ramp(g.s, 0, 0.6)) -- fades in, so a recycled grain never pops
			put(p, CFrame.new(pos) * CFrame.Angles(t * g.spin * 0.35, t * g.spin * 0.25, 0))
		else
			-- 0: everything airborne is pulled in and up into the tornado, then scatters when it breaks.
			if not g.pullFrom then
				g.pullFrom = g.last or (c.origin + Vector3.new(math.cos(g.angle) * 30, 0.5, math.sin(g.angle) * 30))
			end
			local spinAngle = g.angle + (t - COUNTDOWN) * 9
			local target, radius = tornadoPoint(c, g.level, spinAngle, t)
			local pull = ramp(t, COUNTDOWN, 0.45)
			local pos = g.pullFrom:Lerp(target, pull)
			if t >= REVEAL then
				local since = t - REVEAL
				if not g.burstFrom then
					g.burstFrom = target
					local out = (target - c.origin) * Vector3.new(1, 0, 1)
					out = if out.Magnitude > 0.01 then out.Unit else Vector3.xAxis
					g.velocity = out * c.rng:NextNumber(10, 20) + Vector3.new(0, c.rng:NextNumber(3, 10), 0)
				end
				pos = g.burstFrom + g.velocity * since - Vector3.new(0, 15 * since * since, 0)
				p.Transparency = 0.05 + 0.95 * ramp(since, 0.15, 0.5)
			else
				p.Transparency = 0.05
			end
			put(p, CFrame.new(pos) * CFrame.Angles(t * g.spin, t * g.spin * 0.7, 0))
		end
	end

	-- Wind streaks -------------------------------------------------------------
	local streakCount = math.floor(6 * ramp(t, STAGE_GUST, 0.8) + 12 * ramp(t, STAGE_STREAKS, 1) + 16 * ramp(t, STAGE_SAND, 2.5))
	for _, s in c.streaks do
		local p = s.part
		if s.order > streakCount or t >= REVEAL + 0.4 then
			p.Transparency = 1
			continue
		end
		local alpha
		local pos, ahead
		if t < COUNTDOWN then
			s.s += dt
			if s.s > s.life then
				s.s = 0
				s.theta0 = c.windAngle + c.rng:NextNumber(-2.2, 2.2)
				s.r0 = c.rng:NextNumber(14, 40) * (1 - 0.3 * rush)
				s.h = c.rng:NextNumber(1.2, 9)
			end
			local kk, ww = 0.18 + 0.25 * rush, 0.9 + 0.5 * rush
			local o1 = spiralPoint(c, s.theta0, s.r0, s.s, kk, ww)
			local o2 = spiralPoint(c, s.theta0, s.r0, s.s + 0.06, kk, ww)
			pos = c.origin + o1 + Vector3.new(0, s.h, 0)
			ahead = c.origin + o2 + Vector3.new(0, s.h, 0)
			alpha = math.sin(math.clamp(s.s / s.life, 0, 1) * math.pi)
		else
			-- wrapping tight around the tornado
			local a = s.theta0 + (t - COUNTDOWN) * 11
			pos = tornadoPoint(c, s.level, a, t) + Vector3.new(0, 0, 0)
			ahead = tornadoPoint(c, s.level, a + 0.15, t)
			local dir = (pos - c.origin) * Vector3.new(1, 0, 1)
			pos += (if dir.Magnitude > 0 then dir.Unit else Vector3.xAxis) * 1.6
			ahead += (if dir.Magnitude > 0 then dir.Unit else Vector3.xAxis) * 1.6
			alpha = 1 - ramp(t, REVEAL, 0.35)
		end
		p.Transparency = 1 - (0.35 + 0.3 * math.min(1, I)) * alpha
		if (ahead - pos).Magnitude > 0.001 then
			put(p, CFrame.lookAt(pos, ahead))
		end
	end

	-- Tornado bands ------------------------------------------------------------
	local grow = ramp(t, COUNTDOWN, TORNADO_FULL - COUNTDOWN)
	local burst = ramp(t, REVEAL, BREAK_END - REVEAL)
	for _, band in c.bands do
		local rise = ease((grow - band.level * 0.45) / 0.55)
		for _, block in band.blocks do
			local p = block.part
			if t < COUNTDOWN or rise <= 0.01 or burst >= 0.999 then
				p.Transparency = 1
				continue
			end
			local angle = block.angle + band.offset + (t - COUNTDOWN) * band.speed
			local radius = band.radius * (0.55 + 0.45 * rise) * (1 + 1.5 * burst)
			local height = band.level * TORNADO_HEIGHT * rise + TORNADO_HEIGHT * 0.5 * burst * (0.4 + band.level)
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local tangent = Vector3.new(-radial.Z, 0, radial.X)
			local center = c.origin + Vector3.new(0, height + 0.6, 0) + radial * radius
			p.Size = block.size * math.max(0.05, rise * (1 - 0.6 * burst))
			p.Transparency = 0.12 + 0.88 * math.max(1 - rise, burst)
			put(p, CFrame.fromMatrix(center, tangent, Vector3.yAxis) * CFrame.Angles(0, 0, -0.35))
		end
	end

	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- Sand blowing past the camera, across the wind direction on screen.
	local cam = workspace.CurrentCamera
	if cam and c.screenSand then
		c.screenSand.CFrame = cam.CFrame * CFrame.new(0, 0, -9)
		local fill = ramp(t, STAGE_HAZE, STAGE_RUSH - STAGE_HAZE + 1) * (1 - ramp(t, REVEAL, 0.3))
		c.screenEmitters[1].Rate = 120 * fill
		c.screenEmitters[2].Rate = 400 * fill
	end

	-- Sand cloud: blows round the spiral during the rush, rides the tornado walls, bursts out at the reveal.
	for _, d in c.dust do
		local angle = d.phase + t * 9
		local level = d.level
		local radius = if t < COUNTDOWN then 6 + 10 * (1 - rush) else TORNADO_BASE_RADIUS + 4.5 * level
		local pos = Vector3.new(math.cos(angle) * radius, 0.8 + level * (if t < COUNTDOWN then 6 else TORNADO_HEIGHT), math.sin(angle) * radius)
		local tangent = Vector3.new(-math.sin(angle), 0.35, math.cos(angle))
		d.attachment.CFrame = CFrame.lookAt(pos, pos + tangent)
		d.emitter.Rate = if t < STAGE_HAZE then 0 elseif t < REVEAL then (if t < COUNTDOWN then 10 + 20 * rush else 70) else 0
		if t >= REVEAL and not d.burst then
			d.burst = true
			d.emitter.Speed = NumberRange.new(12, 20)
			d.attachment.CFrame = CFrame.lookAt(pos, pos + Vector3.new(math.cos(angle), 0.6, math.sin(angle)))
			d.emitter:Emit(25)
		end
	end
end

---------------------------------------------------------------------------------------------------

local function attach(enemy)
	if seen[enemy] or not enemy:IsDescendantOf(workspace) then
		return
	end
	if enemy:GetAttribute("SpawnKind") ~= KIND then
		return
	end
	local stamp = enemy:GetAttribute("SpawnAt")
	local origin = enemy:GetAttribute("SpawnGround")
	if not stamp or typeof(origin) ~= "Vector3" then
		return
	end
	seen[enemy] = true
	if workspace:GetServerTimeNow() - stamp > LIFETIME then
		return
	end
	active[enemy] = buildStorm(enemy, stamp, origin)
end

Tags:GetInstanceAddedSignal(TAG):Connect(function(e)
	task.defer(attach, e)
end)
workspace.DescendantAdded:Connect(function(e)
	if e:IsA("Model") and Tags:HasTag(e, TAG) then
		task.defer(attach, e)
	end
end)
for _, e in Tags:GetTagged(TAG) do
	task.defer(attach, e)
end

local shake = 0
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = workspace:GetServerTimeNow()
	shake = 0
	for enemy, c in active do
		local t = now - c.stamp
		-- Gone (round ended / wave cleared) or finished: clear everything, sounds included.
		if not enemy:IsDescendantOf(workspace) or t > LIFETIME then
			destroyStorm(c)
			active[enemy] = nil
			continue
		end
		if t < 0 then
			continue
		end
		updateSounds(c, t)
		updateGui(c.ui, t)
		updateStorm(c, t, dt)
		shake = math.max(shake, shakeAmount(t))
	end
end)

-- Light camera shake after the camera has updated, so players can still move and aim normally.
RunService:BindToRenderStep("LiriliStormShake", Enum.RenderPriority.Camera.Value + 1, function()
	if shake <= 0 then
		return
	end
	camera = workspace.CurrentCamera
	local t = os.clock()
	local x = (math.sin(t * 23) + math.sin(t * 37.3) * 0.6) * shake
	local y = (math.sin(t * 29.1 + 1.3) + math.sin(t * 41.7) * 0.5) * shake
	local z = math.sin(t * 17.7 + 2.1) * shake * 0.6
	camera.CFrame = camera.CFrame * CFrame.Angles(x, y, z)
end)
