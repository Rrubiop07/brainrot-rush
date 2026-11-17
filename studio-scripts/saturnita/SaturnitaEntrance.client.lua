-- La Vaca Saturno Saturnita boss entrance, added by Claude (Nov 2026).
-- "BOSS — LA VACA SATURNO SATURNITA" with a 10 s countdown. Glowing particles stream in from all around and
-- spiral into one point that grows brighter; it explodes in a supernova (flash, fireball, shockwave rings,
-- boom); the blast collapses into a black hole with a spinning accretion disk that drags particles back in;
-- at 0 the hole swells over her spawn spot, she is revealed inside it, and it shrinks away to leave her
-- standing there. Runs from the server's SpawnAt (EnemySpawnPresentation, kind "Cosmos"), so every player
-- sees and hears it together. Camera shake and darkening are visual only. Everything is cleared at once if
-- she is removed (round ends during the countdown).
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local TAG = "BrainrotSpawnPresentation"
local KIND = "Cosmos"

-- Timeline, seconds after SpawnAt.
local COUNTDOWN = 10
local CONVERGE_END = 6.5 -- particles have all reached the point
local NOVA_END = 7.4 -- supernova flash and shockwave
local HOLE_FULL = 7.9 -- black hole has formed
local SWALLOW = 9.4 -- hole swells to cover her spawn spot
local REVEAL = 10.0 -- she is revealed inside the hole (server reveal is at the same time)
local EMERGE_END = 10.8 -- hole gone; server releases her at 10.9
local SHAKE_END = 12.2
local LIFETIME = 12.5

local HUM_ID = "rbxassetid://9119409838" -- "Space Ship Constant Airy Rattling Presence 2 (SFX)", Pro Sound Effects
local BOOM_ID = "rbxassetid://9125484511" -- "Deep Hits Big Reverberant Booms Rumbling Tail (SFX)", Pro Sound Effects

local STARS = 180
local CORE_HEIGHT = 9 -- the point everything gathers into, above her spawn spot (she is ~17 tall)
local STAR_COLORS = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 200, 255), Color3.fromRGB(210, 160, 255), Color3.fromRGB(255, 220, 150) }
local DISK_COLORS = { Color3.fromRGB(255, 150, 60), Color3.fromRGB(255, 90, 140), Color3.fromRGB(170, 90, 255) }

local player = Players.LocalPlayer
local active = {}
local seen = setmetatable({}, { __mode = "k" })

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function ramp(t, from, length)
	return ease((t - from) / length)
end

local function part(parent, name, size, color, shape, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end
local UP_DISC = CFrame.Angles(0, 0, math.pi / 2)

local function shakeAmount(t)
	local build = 0.001 + 0.004 * math.clamp(t / CONVERGE_END, 0, 1) ^ 2
	local nova = 0.022 * (1 - ramp(t, CONVERGE_END, 1.2)) * ramp(t, CONVERGE_END - 0.05, 0.1)
	local hole = 0.006 * ramp(t, NOVA_END, 0.4) * (1 - ramp(t, REVEAL, 0.6))
	local emerge = 0.012 * ramp(t, REVEAL - 0.1, 0.2) * (1 - ramp(t, REVEAL + 0.2, SHAKE_END - REVEAL - 0.2))
	return math.max(build, nova, hole, emerge)
end

-- Claude: arcade restyle (UI redesign): a chunky ribbon with a gold BOSS tag and the name in cartoon
-- lettering, and the countdown in a big round badge that pops each second and turns orange, then red.
local BANNER_INK = Color3.fromRGB(34, 24, 44)
local BANNER_CREAM = Color3.fromRGB(255, 248, 228)
local BANNER_ORANGE = Color3.fromRGB(255, 150, 40)
local BANNER_RED = Color3.fromRGB(240, 70, 60)
local BANNER_ACCENT = Color3.fromRGB(84, 120, 255) -- cosmic blue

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
	gui.Name = "SaturnitaBossIntro"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 246, 230)
	flash.BackgroundTransparency = 1
	flash.Parent = gui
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
	ribbon.Size = UDim2.fromOffset(580, 100)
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
	local title = bannerText(ribbon, "LA VACA SATURNO SATURNITA", Color3.new(1, 1, 1), 4, 62)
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
	return { gui = gui, flash = flash, holder = holder, scale = scale, badge = badge, count = count, countScale = countScale }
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
	-- supernova flash, and a softer one as she comes out
	local nova = ramp(t, CONVERGE_END - 0.05, 0.08) * (1 - ramp(t, CONVERGE_END + 0.05, 0.7))
	local out = 0.5 * ramp(t, REVEAL - 0.05, 0.08) * (1 - ramp(t, REVEAL + 0.05, 0.5))
	ui.flash.BackgroundTransparency = 1 - math.max(nova * 0.9, out)
	ui.holder.GroupTransparency = ramp(t, REVEAL + 0.4, 0.6)
end

local function build(enemy, stamp, ground)
	local rng = Random.new(math.floor(stamp * 1000) % 2147483647)
	local c = { enemy = enemy, stamp = stamp, rng = rng }
	c.core = ground + Vector3.new(0, CORE_HEIGHT, 0)
	c.model = Instance.new("Model")
	c.model.Name = "SaturnitaCosmos"
	c.model.Parent = workspace

	-- stars that stream in (and later get pulled into the black hole)
	c.stars = {}
	for i = 1, STARS do
		local dir = rng:NextUnitVector()
		dir = Vector3.new(dir.X, math.abs(dir.Y) * 0.7 + 0.05, dir.Z).Unit
		local s = {
			part = part(c.model, "Star", Vector3.new(0.35, 0.35, 1), STAR_COLORS[i % #STAR_COLORS + 1]),
			dir = dir,
			r0 = rng:NextNumber(28, 60),
			delay = rng:NextNumber(0, 3.6),
			swirl = rng:NextNumber(2, 4) * (if i % 2 == 0 then 1 else -1),
			size = rng:NextNumber(0.25, 0.55),
			outSpeed = rng:NextNumber(35, 70),
			holeDelay = rng:NextNumber(0, 1.6),
		}
		table.insert(c.stars, s)
	end
	-- the bright point everything gathers into
	c.coreBall = part(c.model, "Core", Vector3.one, Color3.fromRGB(255, 250, 230), Enum.PartType.Ball)
	c.light = Instance.new("PointLight")
	c.light.Color = Color3.fromRGB(255, 230, 200)
	c.light.Range = 40
	c.light.Brightness = 0
	c.light.Parent = c.coreBall
	-- supernova: fireball and two shockwave rings
	c.nova = part(c.model, "Supernova", Vector3.one, Color3.fromRGB(255, 240, 200), Enum.PartType.Ball)
	c.wave1 = part(c.model, "Shockwave", Vector3.one, Color3.fromRGB(255, 200, 140), Enum.PartType.Cylinder)
	c.wave2 = part(c.model, "Shockwave", Vector3.one, Color3.fromRGB(200, 170, 255), Enum.PartType.Cylinder)
	-- black hole: dark sphere, glowing halo facing the camera, spinning accretion disk
	c.hole = part(c.model, "BlackHole", Vector3.one, Color3.new(0, 0, 0), Enum.PartType.Ball, Enum.Material.SmoothPlastic)
	c.halo = part(c.model, "Halo", Vector3.one, Color3.fromRGB(220, 170, 255), Enum.PartType.Cylinder)
	c.disk = {}
	for ring = 1, 3 do
		for i = 1, 16 do
			local p = part(c.model, "AccretionDisk", Vector3.new(1.6, 0.35, 0.9), DISK_COLORS[ring])
			table.insert(c.disk, { part = p, ring = ring, angle = i / 16 * math.pi * 2 + ring * 0.4 })
		end
	end
	c.ui = buildGui()
	c.cc = Instance.new("ColorCorrectionEffect")
	c.cc.Name = "SaturnitaCosmosTint"
	c.cc.Parent = Lighting

	c.hum = Instance.new("Sound")
	c.hum.Name = "SaturnitaIntroHum"
	c.hum.SoundId = HUM_ID
	c.hum.Looped = true
	c.hum.Volume = 0
	c.hum.Parent = SoundService
	c.boom = Instance.new("Sound")
	c.boom.Name = "SaturnitaIntroBoom"
	c.boom.SoundId = BOOM_ID
	c.boom.Volume = 1
	c.boom.Parent = SoundService
	return c
end

local function destroy(c)
	c.model:Destroy()
	c.ui.gui:Destroy()
	c.cc:Destroy()
	for _, s in { c.hum, c.boom } do
		s:Stop()
		s:Destroy()
	end
end

local function update(c, t)
	local cam = workspace.CurrentCamera
	local P = c.core
	local frames, parts = {}, {}
	local function put(p, cf)
		table.insert(parts, p)
		table.insert(frames, cf)
	end

	-- sounds: rising hum while the particles gather, boom at the supernova, low hum under the black hole
	if not c.humStarted and t < REVEAL then
		c.humStarted = true
		c.hum.TimePosition = math.max(0, t)
		c.hum:Play()
	end
	if t < CONVERGE_END then
		c.hum.Volume = 0.25 + 0.6 * (t / CONVERGE_END)
		c.hum.PlaybackSpeed = 0.8 + 0.5 * (t / CONVERGE_END)
	else
		c.hum.Volume = 0.7 * ramp(t, NOVA_END - 0.3, 0.5) * (1 - ramp(t, REVEAL, 0.8))
		c.hum.PlaybackSpeed = 0.55
	end
	if t >= CONVERGE_END - 0.05 and not c.boomed and t < CONVERGE_END + 1 then
		c.boomed = true
		c.boom:Play()
	end

	-- sky darkens as the cosmos gathers, flares at the nova, eases back after she appears
	local dark = ramp(t, 0, 2) * (1 - ramp(t, REVEAL + 0.3, 1.2))
	c.cc.Brightness = -0.12 * dark + 0.35 * ramp(t, CONVERGE_END - 0.05, 0.08) * (1 - ramp(t, CONVERGE_END + 0.05, 0.6))
	c.cc.Saturation = -0.25 * dark
	c.cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(214, 200, 255), dark)

	-- stars
	for _, s in c.stars do
		local p = s.part
		local pos, ahead, alpha
		if t < CONVERGE_END then
			local u = math.clamp((t - s.delay) / (CONVERGE_END - s.delay), 0, 1)
			if u <= 0 then
				p.Transparency = 1
				continue
			end
			local k = u * u -- slow at first, rushing in at the end
			local a = s.swirl * k
			local d = CFrame.Angles(0, a, 0) * s.dir
			local d2 = CFrame.Angles(0, s.swirl * math.min(1, k + 0.05), 0) * s.dir
			pos = P + d * s.r0 * (1 - k)
			ahead = P + d2 * s.r0 * (1 - math.min(1, k + 0.05))
			alpha = math.min(1, u * 4)
		elseif t < NOVA_END + 0.2 then
			-- blown outward by the supernova
			local since = t - CONVERGE_END
			pos = P + s.dir * s.outSpeed * since
			ahead = pos + s.dir
			alpha = 1 - ramp(t, CONVERGE_END + 0.3, 0.6)
		elseif t < REVEAL then
			-- dragged back in, spiralling into the black hole
			local u = math.clamp((t - NOVA_END - 0.2 - s.holeDelay) / 1.3, 0, 1)
			if u <= 0 then
				p.Transparency = 1
				continue
			end
			local spin = 6 * u + s.swirl
			local d = CFrame.Angles(0, spin, 0) * Vector3.new(s.dir.X, s.dir.Y * 0.3, s.dir.Z).Unit
			local r = (s.r0 * 0.7) * (1 - u * u) + 3
			pos = P + d * r
			ahead = P + (CFrame.Angles(0, spin + 0.2, 0) * Vector3.new(s.dir.X, s.dir.Y * 0.3, s.dir.Z).Unit) * (r - 0.6)
			alpha = math.min(1, u * 3) * (1 - ramp(u, 0.85, 0.15))
		else
			p.Transparency = 1
			continue
		end
		local len = math.clamp((ahead - pos).Magnitude * 3, 0.4, 4)
		p.Size = Vector3.new(s.size, s.size, len)
		p.Transparency = 1 - alpha
		if (ahead - pos).Magnitude > 0.001 then
			put(p, CFrame.lookAt(pos, ahead))
		end
	end

	-- the bright core grows and pulses until it blows
	local coreSize = if t < CONVERGE_END then 0.4 + 3.2 * ramp(t, 0.5, CONVERGE_END - 0.5) else 0
	c.coreBall.Size = Vector3.one * math.max(0.05, coreSize * (1 + 0.12 * math.sin(t * 18)))
	c.coreBall.Transparency = if t < CONVERGE_END and t > 0.3 then 0 else 1
	put(c.coreBall, CFrame.new(P))
	c.light.Brightness = if t < CONVERGE_END then 4 * (t / CONVERGE_END) else 0

	-- supernova fireball and shockwaves
	local nova = math.clamp((t - CONVERGE_END) / (NOVA_END - CONVERGE_END), 0, 1)
	if t >= CONVERGE_END and nova < 1 then
		local blast = 3 + 55 * (1 - (1 - nova) ^ 3)
		c.nova.Size = Vector3.one * blast
		c.nova.Color = Color3.fromRGB(255, 250, 230):Lerp(Color3.fromRGB(255, 140, 60), nova)
		c.nova.Transparency = 0.05 + 0.95 * nova
		put(c.nova, CFrame.new(P))
		local w = 4 + 120 * (1 - (1 - nova) ^ 2)
		c.wave1.Size = Vector3.new(0.6, w, w)
		c.wave1.Transparency = 0.2 + 0.8 * nova
		put(c.wave1, CFrame.new(Vector3.new(P.X, P.Y - CORE_HEIGHT + 0.4, P.Z)) * UP_DISC)
		c.wave2.Size = Vector3.new(0.5, w * 0.7, w * 0.7)
		c.wave2.Transparency = 0.3 + 0.7 * nova
		put(c.wave2, CFrame.new(P) * CFrame.Angles(math.rad(70), 0, 0) * UP_DISC)
	else
		c.nova.Transparency, c.wave1.Transparency, c.wave2.Transparency = 1, 1, 1
	end

	-- black hole: forms from the blast, churns, swells over her spot, then shrinks away as she appears
	local holeRadius = 0
	if t >= NOVA_END - 0.3 and t < EMERGE_END then
		holeRadius = 5 * ramp(t, NOVA_END - 0.3, HOLE_FULL - NOVA_END + 0.3)
			+ 8 * ramp(t, SWALLOW, REVEAL - SWALLOW)
		holeRadius *= 1 - ramp(t, REVEAL, EMERGE_END - REVEAL)
		holeRadius *= 1 + 0.04 * math.sin(t * 9)
	end
	if holeRadius > 0.05 then
		c.hole.Size = Vector3.one * holeRadius * 2
		c.hole.Transparency = 0
		put(c.hole, CFrame.new(P))
		-- glowing halo just behind the hole, always turned to face this player's camera
		local haloSize = holeRadius * 2.5
		c.halo.Size = Vector3.new(0.1, haloSize, haloSize)
		c.halo.Transparency = 0.35 + 0.1 * math.sin(t * 7)
		if cam then
			local toCam = (cam.CFrame.Position - P)
			local facing = if toCam.Magnitude > 0.1 then toCam.Unit else Vector3.zAxis
			put(c.halo, CFrame.lookAt(P - facing * 0.3, P - facing) * CFrame.Angles(0, math.pi / 2, 0))
		end
	else
		c.hole.Transparency, c.halo.Transparency = 1, 1
	end
	local spread = ramp(t, REVEAL, EMERGE_END - REVEAL) -- the disk flies apart as she comes out
	for _, d in c.disk do
		local p = d.part
		if holeRadius <= 0.05 and spread <= 0 then
			p.Transparency = 1
			continue
		end
		local base = math.max(holeRadius, 5 * (1 - spread))
		local r = base * (1.3 + 0.35 * d.ring) + 18 * spread
		local a = d.angle + t * (7 - d.ring * 1.5)
		local tilt = CFrame.Angles(math.rad(14), 0, math.rad(6))
		local pos = P + tilt * Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local tangent = tilt * Vector3.new(-math.sin(a), 0, math.cos(a))
		p.Transparency = if t < NOVA_END - 0.2 then 1 else 0.15 + 0.85 * spread
		p.Size = Vector3.new(1.6 + base * 0.2, 0.35, 0.9)
		put(p, CFrame.lookAt(pos, pos + tangent))
	end

	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	updateGui(c.ui, t)
end

local function attach(enemy)
	if seen[enemy] or not enemy:IsDescendantOf(workspace) or enemy:GetAttribute("SpawnKind") ~= KIND then
		return
	end
	local stamp = enemy:GetAttribute("SpawnAt")
	local ground = enemy:GetAttribute("SpawnGround")
	if not stamp or typeof(ground) ~= "Vector3" then
		return
	end
	seen[enemy] = true
	if workspace:GetServerTimeNow() - stamp > LIFETIME then
		return
	end
	active[enemy] = build(enemy, stamp, ground)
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
RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	shake = 0
	for enemy, c in active do
		local t = now - c.stamp
		if not enemy:IsDescendantOf(workspace) or t > LIFETIME then
			destroy(c)
			active[enemy] = nil
			continue
		end
		if t >= 0 then
			update(c, t)
			shake = math.max(shake, shakeAmount(t))
		end
	end
end)

RunService:BindToRenderStep("SaturnitaCosmosShake", Enum.RenderPriority.Camera.Value + 1, function()
	if shake <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local t = os.clock()
	local x = (math.sin(t * 23) + math.sin(t * 37.3) * 0.6) * shake
	local y = (math.sin(t * 29.1 + 1.3) + math.sin(t * 41.7) * 0.5) * shake
	local z = math.sin(t * 17.7 + 2.1) * shake * 0.6
	camera.CFrame = camera.CFrame * CFrame.Angles(x, y, z)
end)
