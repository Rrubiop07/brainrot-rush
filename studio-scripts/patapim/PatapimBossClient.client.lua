-- Claude (Nov 17 2026): StarterPlayerScripts.PatapimBossClient. Everything players SEE and HEAR of
-- Brr Brr Patapim (the server brain is ServerScriptService.PatapimBossBehavior, numbers in
-- Shared.Logic.TreeBoss). Ronaldo's brief:
--   "hum at players before he jumps", "shake the ground slightly, you feel it more when you're closer",
--   "charges up a jump and there's dust/rock particles shaking around his feet", "the red circle indicator
--   when he lands", and the spawn: "a tree grows and shows all its phases, the trunk twists on itself like
--   multiple roots, leaves sprout, then he detaches himself, forcing himself out of the tree", "tear it apart
--   for him to fit", and a boss countdown the tree's growth matches.
-- Reads the boss's attributes (BossAction, ActionAt, ActionDur, ActionFrom/To/Apex, StrikeUser, StrikeAt,
-- StrikeRadius, Spawning, SpawnAt, SpawnDuration, SpawnGround, SpawnHeight) and the PatapimBossEffects
-- remote ("Land", "Enrage"), so every player sees the same thing at the same time.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("PatapimBossEffects")

local SOUND_HUM = "rbxassetid://9125459831" -- deep humming buzz (Pro Sound Effects, Roblox library)
local SOUND_RUMBLE = "rbxassetid://9125874392" -- large stone rattling in place
local SOUND_LAND = "rbxassetid://9125877018" -- deep rumbling rock clunk
local SOUND_GROW = "rbxassetid://9120251698" -- low rumble (the train rumble, already in the game)
local SOUND_ROAR = "rbxassetid://9113971531" -- deep creature growl
local SOUND_TEAR = "rbxassetid://9118577341" -- rock burst: sharp cracking, ripping through

local RED = Color3.fromRGB(255, 52, 40)
local DUST = Color3.fromRGB(150, 122, 92)
local BARK = Color3.fromRGB(150, 100, 62)
local ROOT = Color3.fromRGB(101, 67, 43)
local LEAF_L = Color3.fromRGB(124, 179, 66)
local LEAF_D = Color3.fromRGB(47, 93, 34)

local fx = Instance.new("Folder")
fx.Name = "PatapimBossFX"
fx.Parent = workspace

local bosses = {} -- model -> state
local rocks = {} -- flying pebbles: { part, from, vel, t0 }
local shakeNow = 0 -- strongest ground shake this frame (0..1)

local function now()
	return workspace:GetServerTimeNow()
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function smooth(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function newPart(name, shape, size, color, material, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end
-- a cylinder lying from a to b
local function rodCFrame(a, b)
	local mid = (a + b) / 2
	if (b - a).Magnitude < 0.001 then
		return CFrame.new(mid)
	end
	return CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
end
local function sound(id, parent, volume, speed, looped)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 1
	s.PlaybackSpeed = speed or 1
	s.Looped = looped or false
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 20
	s.RollOffMaxDistance = 160
	s.Parent = parent
	return s
end
local function oneShot(id, at, volume, speed)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local s = sound(id, a, volume, speed)
	s:Play()
	Debris:AddItem(a, 6)
end

-- the map below a point (not players, enemies or effects)
local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { fx }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _, f in workspace:GetChildren() do
		if f.Name == "ActiveEnemies" or f.Name == "EnemyCorpses" then
			table.insert(ignore, f)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else Vector3.new(pos.X, pos.Y, pos.Z)
end

-- ground shake felt by this player: stronger the closer they are to `at`
local function shakeFrom(at, strength, range)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local char = player.Character
	local from = if char and char:FindFirstChild("HumanoidRootPart") then char.HumanoidRootPart.Position else cam.CFrame.Position
	local d = (from - at).Magnitude
	local k = math.clamp(1 - d / range, 0, 1)
	shakeNow = math.max(shakeNow, strength * k * k)
end

-- pebbles hopping out of the ground (or, with `wood`, splinters of bark flying off the torn tree)
local function spawnRock(at, power, wood, floorY)
	local size = math.random() * 0.35 + 0.25
	local p = newPart("Pebble", Enum.PartType.Block, Vector3.new(size, size * 0.8, size), Color3.fromRGB(110 + math.random(-15, 15), 96, 82), Enum.Material.Slate)
	if wood then
		p.Size = Vector3.new(0.5 + math.random() * 0.6, 0.5 + math.random() * 0.6, 1.4 + math.random() * 2.2)
		p.Color = Color3.fromRGB(150, 100, 62):Lerp(Color3.fromRGB(101, 67, 43), math.random())
		p.Material = Enum.Material.Wood
	end
	p.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	p.Parent = fx
	local a = math.random() * math.pi * 2
	local vel = Vector3.new(math.cos(a) * (2 + math.random() * 4) * power, (5 + math.random() * 7) * power, math.sin(a) * (2 + math.random() * 4) * power)
	-- floorY: where it lands (splinters from up the tree fall all the way down instead of vanishing mid-air)
	table.insert(rocks, { part = p, from = at, vel = vel, t0 = os.clock(), spin = Vector3.new(math.random() * 8, math.random() * 8, 0), floor = floorY })
end

local function dustEmitter(parent, rate)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(DUST)
	e.LightEmission = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Rate = rate or 0
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rotation = NumberRange.new(0, 360)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end


------------------------------------------------------------------------------------------------------------
-- Ground cracks where he lands (user: "make them pretty big, bigger than Lirili's"): a dark crater, ten
-- jagged cracks running out ~15 studs with side branches, and broken slabs of floor tipped up round the
-- middle. They fade after a few seconds.
------------------------------------------------------------------------------------------------------------
local CRACK = Color3.fromRGB(36, 30, 24)
local function crackOnGround(p)
	local hit = groundAt(p)
	return Vector3.new(p.X, hit.Y + 0.04, p.Z), hit
end
local function makeCracks(at)
	local m = Instance.new("Model")
	m.Name = "PatapimCracks"
	local parts = {}
	local function seg(a, b, w)
		local pa, pb = crackOnGround(a), crackOnGround(b)
		if math.abs(pa.Y - pb.Y) > 1.2 then
			return
		end
		local len = (pb - pa).Magnitude
		if len < 0.05 then
			return
		end
		local c = newPart("Crack", Enum.PartType.Block, Vector3.new(w, 0.06, len + 0.15), CRACK, Enum.Material.Slate)
		c.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
		c.Parent = m
		table.insert(parts, c)
	end
	local rng = Random.new()
	local crater = newPart("Crater", Enum.PartType.Cylinder, Vector3.new(0.08, 7.5, 7.5), CRACK:Lerp(Color3.fromRGB(70, 55, 40), 0.3), Enum.Material.Slate)
	crater.CFrame = CFrame.new(crackOnGround(at) + Vector3.new(0, 0.01, 0)) * CFrame.Angles(0, 0, math.rad(90))
	crater.Parent = m
	table.insert(parts, crater)
	local spin = rng:NextNumber(0, math.pi * 2)
	for ray = 1, 10 do
		local angle = spin + ray * math.pi * 2 / 10 + rng:NextNumber(-0.12, 0.12)
		local prev = at
		local steps = rng:NextInteger(5, 7)
		for step = 1, steps do
			local heading = angle + rng:NextNumber(-0.3, 0.3)
			local point = prev + Vector3.new(math.cos(heading), 0, math.sin(heading)) * rng:NextNumber(1.9, 2.6)
			seg(prev, point, math.max(0.12, 0.75 - 0.1 * step))
			if step >= 2 and step <= 4 and rng:NextNumber() < 0.75 then
				local branch = heading + (if rng:NextNumber() < 0.5 then 0.9 else -0.9)
				seg(point, point + Vector3.new(math.cos(branch), 0, math.sin(branch)) * rng:NextNumber(1.6, 3), 0.22)
			end
			prev = point
		end
	end
	-- broken slabs tipped up round the crater
	for i = 1, 9 do
		local a = spin + i * math.pi * 2 / 9 + rng:NextNumber(-0.2, 0.2)
		local pos = crackOnGround(at + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(3.6, 5.2))
		local slab = newPart("Slab", Enum.PartType.Block, Vector3.new(rng:NextNumber(1.6, 2.6), 0.5, rng:NextNumber(1.2, 2)), Color3.fromRGB(120, 112, 100), Enum.Material.Slate)
		slab.CFrame = CFrame.lookAt(pos, pos + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.new(0, 0.15, 0) * CFrame.Angles(math.rad(rng:NextNumber(18, 34)), math.rad(rng:NextNumber(-15, 15)), 0)
		slab.Parent = m
		table.insert(parts, slab)
	end
	m.Parent = fx
	-- fade out after a while
	task.delay(6, function()
		local t0 = os.clock()
		while m.Parent and os.clock() - t0 < 1.5 do
			local k = (os.clock() - t0) / 1.5
			for _, p in parts do
				p.Transparency = k
			end
			task.wait()
		end
		m:Destroy()
	end)
end

------------------------------------------------------------------------------------------------------------
-- The red circle
------------------------------------------------------------------------------------------------------------
local SEGMENTS = 36
local function makeCircle(radius)
	local m = Instance.new("Model")
	m.Name = "PatapimStrikeCircle"
	local disc = newPart("Disc", Enum.PartType.Cylinder, Vector3.new(0.12, radius * 2, radius * 2), RED, Enum.Material.Neon, 0.78)
	disc.Parent = m
	local fill = newPart("Fill", Enum.PartType.Cylinder, Vector3.new(0.16, 0.1, 0.1), RED, Enum.Material.Neon, 0.45)
	fill.Parent = m
	local ring = {}
	for i = 1, SEGMENTS do
		local seg = newPart("Edge", Enum.PartType.Block, Vector3.new(0.35, 0.22, radius * 2 * math.pi / SEGMENTS + 0.1), RED, Enum.Material.Neon, 0.05)
		seg.Parent = m
		ring[i] = seg
	end
	m.Parent = fx
	return { model = m, disc = disc, fill = fill, ring = ring, radius = radius }
end
local function placeCircle(c, at, fillShare, locked, t)
	local flatUp = CFrame.Angles(0, 0, math.rad(90))
	local pulse = if locked then 0.5 + 0.5 * math.sin(t * 18) else 0
	c.disc.CFrame = CFrame.new(at + Vector3.new(0, 0.12, 0)) * flatUp
	c.disc.Transparency = 0.78 - pulse * 0.12
	local r = c.radius * math.clamp(fillShare, 0, 1)
	c.fill.Size = Vector3.new(0.16, math.max(0.1, r * 2), math.max(0.1, r * 2))
	c.fill.CFrame = CFrame.new(at + Vector3.new(0, 0.16, 0)) * flatUp
	for i, seg in c.ring do
		local a = (i / SEGMENTS) * math.pi * 2
		local p = at + Vector3.new(math.cos(a) * c.radius, 0.2, math.sin(a) * c.radius)
		seg.CFrame = CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a)))
		seg.Transparency = 0.05 + pulse * 0.25
	end
end

------------------------------------------------------------------------------------------------------------
-- The entrance tree: grows from a sapling, the trunk is several roots twisting round each other, branches
-- reach out, leaves sprout, it shakes, then he tears himself out of the front and the tree sinks away.
------------------------------------------------------------------------------------------------------------
local STRANDS = 8
local TREE_BACK = 11.5 -- studs between the tree's middle and where he ends up standing
-- (user: "he's supposed to be merged with the tree and he rips himself out"): while the tree grows he is
-- part of its trunk, this far back from his final spot: only his face, beard, nose and toes stick out of the
-- bark. At 0 he rips himself free and steps forward this far.
local MERGE_BACK = 7.3
local STRAND_SEGS = 9
local LEAVES = 60 -- (user: "it looks like a big trunk with a little bit of hair"): a full, round crown

local function makeTree(center, height, facing)
	local m = Instance.new("Model")
	m.Name = "PatapimTree"
	local t = { model = m, center = center, height = height, facing = facing, strands = {}, roots = {}, branches = {}, leaves = {}, falling = {}, blown = {} }
	t.mound = newPart("Mound", Enum.PartType.Ball, Vector3.new(1, 1, 1), Color3.fromRGB(92, 68, 46), Enum.Material.Ground)
	t.mound.Parent = m
	t.crack = newPart("Crack", Enum.PartType.Cylinder, Vector3.new(0.1, 1, 1), Color3.fromRGB(40, 30, 22), Enum.Material.Slate)
	t.crack.Parent = m
	t.sapling = newPart("Sapling", Enum.PartType.Cylinder, Vector3.new(1, 0.5, 0.5), BARK, Enum.Material.Wood)
	t.sapling.Parent = m
	t.sprout = newPart("Sprout", Enum.PartType.Ball, Vector3.new(1, 1, 1), LEAF_L, Enum.Material.Grass)
	t.sprout.Parent = m
	-- a dark solid core, so the twisting roots read as one trunk rather than a cage
	t.core = newPart("Core", Enum.PartType.Cylinder, Vector3.new(1, 1, 1), ROOT, Enum.Material.Wood)
	t.core.Parent = m
	t.coreTop = newPart("Core", Enum.PartType.Cylinder, Vector3.new(1, 1, 1), ROOT:Lerp(BARK, 0.3), Enum.Material.Wood)
	t.coreTop.Parent = m
	-- the hollow he leaves in the front of the trunk when he rips himself out, with jagged torn bark round it
	t.tear = newPart("Hollow", Enum.PartType.Block, Vector3.new(1, 1, 0.3), Color3.fromRGB(24, 17, 12), Enum.Material.SmoothPlastic, 1)
	t.tear.Parent = m
	t.shards = {}
	local srng = Random.new(5)
	for i = 1, 18 do
		local shard = newPart("TornBark", Enum.PartType.Wedge, Vector3.new(srng:NextNumber(0.9, 1.6), srng:NextNumber(1.6, 3.2), 0.6), ROOT:Lerp(BARK, srng:NextNumber(0.2, 0.7)), Enum.Material.Wood, 1)
		shard.Parent = m
		t.shards[i] = { part = shard, u = (i - 1) / 18, tilt = srng:NextNumber(35, 70) }
	end
	for s = 1, STRANDS do
		local segs = {}
		for j = 1, STRAND_SEGS do
			local p = newPart("Strand", Enum.PartType.Cylinder, Vector3.new(1, 1, 1), if s % 2 == 0 then BARK else BARK:Lerp(ROOT, 0.45), Enum.Material.Wood)
			p.Parent = m
			segs[j] = p
		end
		t.strands[s] = { segs = segs, a0 = (s / STRANDS) * math.pi * 2 }
		local root = newPart("Root", Enum.PartType.Cylinder, Vector3.new(1, 1, 1), ROOT, Enum.Material.Wood)
		root.Parent = m
		t.roots[s] = root
	end
	for b = 1, 6 do
		local p = newPart("Branch", Enum.PartType.Cylinder, Vector3.new(1, 0.9, 0.9), BARK, Enum.Material.Wood)
		p.Parent = m
		t.branches[b] = { part = p, a = (b / 6) * math.pi * 2 + 0.3 }
	end
	local rng = Random.new(11)
	for l = 1, LEAVES do
		local a = rng:NextNumber(0, math.pi * 2)
		local up = rng:NextNumber(-0.55, 1)
		local p = newPart("Leaf", Enum.PartType.Ball, Vector3.new(1, 1, 1), if l % 3 == 0 then LEAF_D else LEAF_L, Enum.Material.Grass, 1)
		p.Parent = m
		-- a dome: clumps further out round the middle of the crown, closer in at the top and bottom
		local out = rng:NextNumber(0.35, 1.05) * (1 - 0.45 * math.abs(up - 0.2))
		t.leaves[l] = { part = p, a = a, up = up, out = out, size = rng:NextNumber(5.5, 8.5), popAt = rng:NextNumber(2.8, 4.4) }
	end
	t.dust = Instance.new("Attachment")
	t.dust.WorldPosition = center + Vector3.new(0, 0.5, 0)
	t.dust.Parent = workspace.Terrain
	t.emitter = dustEmitter(t.dust, 0)
	t.rumble = sound(SOUND_GROW, t.dust, 1.2, 0.55, true)
	t.rumble:Play()
	m.Parent = fx
	return t
end

-- `T` = seconds since the entrance started, `reveal` = when he becomes visible, `total` = entrance length
local function updateTree(t, T, reveal, total)
	local c, H = t.center, t.height
	local grow = smooth((T - 0.7) / 2.5) -- the trunk
	local sink = smooth((T - (reveal + 2.3)) / (total - reveal - 2.3)) -- the torn tree sinking away at the very end
	local crack = smooth((T - (reveal - 0.45)) / 0.45) -- a crack runs down the front just before 0
	local split = smooth((T - reveal) / 1.2) -- the tear opening as he forces through
	local shiver = if T > 4.3 and T < reveal + 0.8 then (math.noise(T * 9, 1) * (if T > reveal - 0.5 then 1.4 else 0.5)) else 0
	local down = Vector3.new(0, -H * 0.9 * sink, 0)
	local front = Vector3.new(t.facing.X, 0, t.facing.Z)
	-- 1) the ground cracks and a mound of dirt pushes up, a sapling pokes out
	local mound = smooth(T / 0.6) * (1 - sink)
	t.mound.Size = Vector3.new(12, 4, 12) * math.max(0.05, mound)
	t.mound.CFrame = CFrame.new(c + Vector3.new(0, -0.6, 0))
	t.crack.Size = Vector3.new(0.1, 17 * mound + 0.1, 17 * mound + 0.1)
	t.crack.CFrame = CFrame.new(c + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local sap = smooth(T / 0.8) * (1 - grow)
	t.sapling.Size = Vector3.new(math.max(0.1, 4 * sap), 0.6, 0.6)
	t.sapling.CFrame = CFrame.new(c + Vector3.new(0, 2 * sap, 0)) * CFrame.Angles(0, 0, math.rad(90))
	t.sapling.Transparency = if sap < 0.03 then 1 else 0
	t.sprout.Size = Vector3.new(1, 1, 1) * math.max(0.1, 1.4 * sap)
	t.sprout.CFrame = CFrame.new(c + Vector3.new(0, 4 * sap, 0))
	t.sprout.Transparency = if sap < 0.03 then 1 else 0
	-- 2) the trunk: roots twisting round each other as they climb; the twist tightens as it grows
	local twist = 0.4 + 2.4 * grow
	local top = H * 0.78 * grow
	-- the core: thick at the bottom, narrower above; it splits apart with the front roots
	local coreH = math.max(0.1, top * 0.55)
	local coreD = 14.5 * (0.4 + 0.6 * grow) -- wide enough to hide him completely inside
	t.core.Size = Vector3.new(coreH, coreD, coreD)
	t.core.CFrame = CFrame.new(c + Vector3.new(0, coreH / 2, 0) + down) * CFrame.Angles(0, 0, math.rad(90))
	t.core.Transparency = if grow < 0.02 then 1 else 0
	local topH = math.max(0.1, top * 0.5)
	-- (user: "I still see his hair phasing through the trunk"): the upper trunk is as wide as the lower one,
	-- so his leaf cap stays inside it
	t.coreTop.Size = Vector3.new(topH, coreD * 0.96, coreD * 0.96)
	t.coreTop.CFrame = CFrame.new(c + Vector3.new(0, coreH + topH / 2 - 0.5, 0) + down) * CFrame.Angles(0, 0, math.rad(90))
	t.coreTop.Transparency = if grow < 0.02 then 1 else 0
	-- the hollow: where he was, in the front of the trunk; it opens as he tears himself away, the torn bark
	-- round its rim bending outwards after him
	local hollowW = 0.1 + 8 * split
	local hollowH = 0.1 + 20 * split
	local rim = c + front * (coreD / 2 + 0.05) + Vector3.new(0, 10.5, 0) + down
	local facing = CFrame.lookAt(rim, rim + front)
	t.tear.Size = Vector3.new(hollowW, hollowH, 0.3)
	t.tear.CFrame = facing
	t.tear.Transparency = if split > 0.02 and sink < 1 then 0 else 1
	for _, sh in t.shards do
		-- walk round the rim of the hollow
		local a = sh.u * math.pi * 2
		local ex, ey = math.cos(a) * hollowW / 2, math.sin(a) * hollowH / 2
		local edge = facing * CFrame.new(ex, ey, -0.15)
		sh.part.CFrame = edge * CFrame.Angles(0, 0, a - math.pi / 2) * CFrame.Angles(math.rad(-sh.tilt) * split, 0, 0) * CFrame.new(0, sh.part.Size.Y / 2 - 0.2, 0)
		sh.part.Transparency = if split > 0.05 and sink < 1 then 0 else 1
	end
	for s, strand in t.strands do
		local a0 = strand.a0
		-- strands at the front are pushed apart when he breaks out
		local dir0 = Vector3.new(math.cos(a0), 0, math.sin(a0))
		local frontness = math.max(0, dir0:Dot(front))
		local prev
		for j = 0, STRAND_SEGS do
			local u = j / STRAND_SEGS
			local y = top * u
			local r = (8.3 - 2.9 * u) * (1 + 0.1 * math.sin(u * 7 + s))
			local a = a0 + twist * u + shiver * 0.06
			local p = c + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
			-- the roots in front bend aside round the hole he forces through (only round his body, the rest of
			-- the tree stays standing)
			if split > 0 and frontness > 0.3 then
				local right = Vector3.new(-front.Z, 0, front.X)
				local side = right * (if dir0:Dot(right) >= 0 then 1 else -1)
				local band = math.clamp(1 - math.abs(u - 0.3) / 0.38, 0, 1)
				p += (side * 3.2 + front * 0.9) * split * frontness * band
			end
			p += down
			if prev then
				local seg = strand.segs[j]
				local d = (3.2 - 1.5 * u) * (0.35 + 0.65 * grow)
				seg.Size = Vector3.new((p - prev).Magnitude + 0.5, d, d)
				seg.CFrame = rodCFrame(prev, p)
				-- (user: "he walks through a root, make it blow off"): any piece of root across the front of the
				-- tear, in his way, snaps and is blown off as he bursts out
				local mid = (prev + p) / 2 - (c + down)
				local inPath = split > 0.03 and mid:Dot(front) > 0.5 and math.abs(mid:Dot(Vector3.new(-front.Z, 0, front.X))) < 6.2 and mid.Y < 22
				seg.Transparency = if grow < 0.02 or inPath then 1 else 0
				if inPath and not t.blown[seg] then
					t.blown[seg] = true
					local at = (prev + p) / 2
					for _ = 1, 2 do
						spawnRock(at + Vector3.new(math.random(-8, 8) / 10, math.random(-8, 8) / 10, math.random(-8, 8) / 10), 2.2, true, c.Y + 0.3)
					end
				end
			end
			prev = p
		end
		-- a root flaring out over the ground at the base of each strand
		local root = t.roots[s]
		local rlen = 6 * grow
		local from = c + Vector3.new(math.cos(a0) * 5.5, 0.6, math.sin(a0) * 5.5) + down
		local to = c + Vector3.new(math.cos(a0 - 0.25) * (5.5 + rlen), 0.3, math.sin(a0 - 0.25) * (5.5 + rlen)) + down
		root.Size = Vector3.new(math.max(0.1, rlen + 0.4), 1.4 * grow + 0.05, 1.4 * grow + 0.05)
		root.CFrame = rodCFrame(from, to)
		root.Transparency = if grow < 0.02 then 1 else 0
	end
	-- 3) branches reach out of the top
	local reach = smooth((T - 2.4) / 1.4)
	local crown = c + Vector3.new(0, top, 0) + down
	for _, b in t.branches do
		local tip = crown + Vector3.new(math.cos(b.a) * 9 * reach, 4 * reach, math.sin(b.a) * 9 * reach)
		b.part.Size = Vector3.new(math.max(0.1, (tip - crown).Magnitude), 1.2, 1.2)
		b.part.CFrame = rodCFrame(crown, tip)
		b.part.Transparency = if reach < 0.03 then 1 else 0
	end
	-- 4) leaves sprout one by one (pop with a little overshoot); they drop off when he breaks out
	for _, l in t.leaves do
		local k = math.clamp((T - l.popAt) / 0.35, 0, 1)
		local pop = if k < 1 then math.sin(k * math.pi * 0.5) * (1 + 0.25 * math.sin(k * math.pi)) else 1
		local pos = crown + Vector3.new(math.cos(l.a) * 13 * l.out, 3 + l.up * 9, math.sin(l.a) * 13 * l.out)
		if split > 0 and l.out > 0.95 then
			-- a few leaves are shaken loose and fall (the rest stay on: the tree isn't shredded)
			local fall = math.clamp(T - reveal - l.out * 0.4, 0, 3)
			pos += Vector3.new(math.cos(l.a) * fall * 2, -fall * fall * 6, math.sin(l.a) * fall * 2)
			pos = Vector3.new(pos.X, math.max(pos.Y, c.Y + l.size * 0.3), pos.Z)
		end
		l.part.Size = Vector3.new(1, 1, 1) * math.max(0.1, l.size * pop * (1 - sink * 0.7))
		l.part.CFrame = CFrame.new(pos + Vector3.new(shiver * 0.3, 0, 0))
		l.part.Transparency = if pop < 0.02 then 1 else sink
	end
	-- the rip: a loud crack, dust and a few splinters from the tear
	if T >= reveal and not t.tore then
		t.tore = true
		oneShot(SOUND_TEAR, c + Vector3.new(0, 6, 0), 3, 1.1)
		t.emitter:Emit(50)
		local holeAt = c + front * 8 + Vector3.new(0, 10, 0)
		for _ = 1, 10 do
			spawnRock(holeAt + Vector3.new(math.random(-20, 20) / 10, math.random(-25, 25) / 10, math.random(-20, 20) / 10), 1.3, true, c.Y + 0.3)
		end
	end
	-- dust while it grows and while he tears free
	t.emitter.Rate = if T < 3.2 then 25 * grow + 10 elseif T > reveal - 0.3 and T < reveal + 1.2 then 60 else 4
	t.rumble.Volume = 1.2 * (1 - sink)
end

local function removeTree(t)
	if t.model then
		t.model:Destroy()
	end
	if t.dust then
		t.dust:Destroy()
	end
	t.model = nil
end


------------------------------------------------------------------------------------------------------------
-- Boss countdown banner (user: "add the boss countdown, the growth of the tree has to match the countdown"):
-- the same arcade banner as Lirili and Saturnita, in leaf green. 10 -> 0 while the tree grows; at 0 he
-- tears out of it.
------------------------------------------------------------------------------------------------------------
local COUNTDOWN = 10
local TREE_SCRIPT = 5 -- the tree's own timeline is drawn over 5 "tree seconds", stretched to fit the countdown
local BANNER_INK = Color3.fromRGB(34, 24, 44)
local BANNER_CREAM = Color3.fromRGB(255, 248, 228)
local BANNER_ORANGE = Color3.fromRGB(255, 150, 40)
local BANNER_RED = Color3.fromRGB(240, 70, 60)
local BANNER_ACCENT = Color3.fromRGB(96, 160, 58) -- leaf green

local function ramp(t, start, length)
	return math.clamp((t - start) / length, 0, 1)
end
local function ease(u)
	u = math.clamp(u, 0, 1)
	return 1 - (1 - u) ^ 3
end
local function bannerStroke(obj, thickness)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = BANNER_INK
	st.LineJoinMode = Enum.LineJoinMode.Round
	if obj:IsA("Frame") then
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	st.Parent = obj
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
local function corner(obj, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = obj
end

local function buildBanner()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PatapimBossIntro"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	local holder = Instance.new("CanvasGroup")
	holder.Name = "Banner"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0.13, 0)
	holder.Size = UDim2.fromOffset(600, 330)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.fromOffset(300, 34)
	ribbon.Size = UDim2.fromOffset(520, 100)
	ribbon.Rotation = -2
	ribbon.BackgroundColor3 = BANNER_ACCENT
	ribbon.Parent = holder
	corner(ribbon, UDim.new(0, 24))
	bannerStroke(ribbon, 6)
	local shine = Instance.new("Frame")
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.8
	shine.Position = UDim2.new(0, 14, 0, 8)
	shine.Size = UDim2.new(1, -28, 0, 14)
	shine.Parent = ribbon
	corner(shine, UDim.new(1, 0))
	local title = bannerText(ribbon, "BRR BRR PATAPIM", Color3.new(1, 1, 1), 4, 62)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, 6)
	title.Size = UDim2.new(1, -44, 1, -30)
	local tag = Instance.new("Frame")
	tag.Name = "BossTag"
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromOffset(300, 34)
	tag.Size = UDim2.fromOffset(178, 52)
	tag.Rotation = -4
	tag.BackgroundColor3 = Color3.fromRGB(255, 206, 50)
	tag.Parent = holder
	corner(tag, UDim.new(1, 0))
	bannerStroke(tag, 5)
	local tagText = bannerText(tag, "! BOSS !", BANNER_INK, 0, 40)
	tagText.Size = UDim2.new(1, -20, 1, -10)
	tagText.Position = UDim2.fromOffset(10, 4)
	local badge = Instance.new("Frame")
	badge.Name = "CountBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromOffset(300, 216)
	badge.Size = UDim2.fromOffset(128, 128)
	badge.BackgroundColor3 = BANNER_CREAM
	badge.Parent = holder
	corner(badge, UDim.new(1, 0))
	bannerStroke(badge, 7)
	local countScale = Instance.new("UIScale")
	countScale.Parent = badge
	local count = bannerText(badge, tostring(COUNTDOWN), BANNER_INK, 0, 92)
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.new(0.5, 0, 0.5, 4)
	count.Size = UDim2.fromScale(0.78, 0.7)
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, holder = holder, scale = scale, badge = badge, count = count, countScale = countScale, shown = -1 }
end

-- returns true when a new second has just been shown (for the thump)
local function updateBanner(ui, t, reveal)
	local vp = workspace.CurrentCamera.ViewportSize
	-- Claude (user: "why do the countdowns and titles take the entire screen"): about a third of the old size
	local fit = math.clamp(math.min(vp.X / 1300, vp.Y / 1150), 0.32, 0.6)
	ui.scale.Scale = fit * (1 + 0.6 * (1 - ramp(t, 0, 0.22)))
	local left = math.max(0, math.ceil(reveal - t - 1e-6))
	ui.count.Text = tostring(left)
	local intoSecond = if left > 0 then ((t - (reveal - COUNTDOWN)) % 1) else t - reveal
	ui.countScale.Scale = 1 + 0.3 * (1 - ease(intoSecond / 0.25))
	ui.badge.BackgroundColor3 = if left <= 1 then BANNER_RED elseif left <= 3 then BANNER_ORANGE else BANNER_CREAM
	ui.count.TextColor3 = if left <= 3 then Color3.new(1, 1, 1) else BANNER_INK
	ui.holder.GroupTransparency = ramp(t, reveal + 0.3, 0.6)
	local changed = left ~= ui.shown
	ui.shown = left
	return changed, left
end

------------------------------------------------------------------------------------------------------------
-- One boss
------------------------------------------------------------------------------------------------------------
local function findPart(visual, name, side)
	local best
	for _, p in visual:GetDescendants() do
		if p:IsA("BasePart") and p.Name == name then
			local x = visual.Parent.Pivot.CFrame:PointToObjectSpace(p.Position).X
			if (side < 0 and x < 0) or (side > 0 and x > 0) then
				best = p
			end
		end
	end
	return best
end

local function setup(model)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	local visual = model:WaitForChild("Visual", 5)
	local pivot = model:WaitForChild("Pivot", 5)
	local body = visual and visual:WaitForChild("Body", 5)
	if not (root and visual and pivot and body) then
		return nil
	end
	local s = {
		model = model,
		root = root,
		pivot = pivot,
		body = body,
		move = root:FindFirstChild("MoveJoint"),
		waist = body:FindFirstChild("Waist"),
		hipL = body:FindFirstChild("HipL"),
		hipR = body:FindFirstChild("HipR"),
		shL = body:FindFirstChild("ShoulderL"),
		shR = body:FindFirstChild("ShoulderR"),
		phase = 0,
		lastStep = 0,
		lastAction = nil,
		lastActionAt = 0,
		nextRock = 0,
	}
	-- dust at each foot
	s.feet = {}
	for _, side in { -1, 1 } do
		local foot = findPart(visual, "Foot", side)
		if foot then
			local a = Instance.new("Attachment")
			a.Name = "PatapimDust"
			a.Position = Vector3.new(0, -0.6, 0)
			a.Parent = foot
			table.insert(s.feet, { part = foot, att = a, emitter = dustEmitter(a, 0) })
		end
	end
	-- a wide ring of dust rolling out over the floor from under him while he charges
	s.ringAtt = Instance.new("Attachment")
	s.ringAtt.Parent = workspace.Terrain
	s.ring = dustEmitter(s.ringAtt, 0)
	s.ring.Speed = NumberRange.new(6, 12)
	s.ring.SpreadAngle = Vector2.new(88, 88) -- out flat in every direction along the floor
	s.ring.Acceleration = Vector3.new(0, 0.5, 0)
	s.ring.Drag = 2.5
	s.ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
	s.hum = sound(SOUND_HUM, body, 2.2, 0.85, false)
	s.rattle = sound(SOUND_RUMBLE, body, 1.4, 0.7, true)
	s.irises = {}
	for _, p in visual:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "EyeIris" then
			table.insert(s.irises, p)
		end
	end
	return s
end

local function clearCircle(s)
	if s.circle then
		s.circle.model:Destroy()
		s.circle = nil
	end
end

local function teardown(s)
	clearCircle(s)
	if s.tendrils then
		for _, td in s.tendrils do
			td.rod:Destroy()
		end
		s.tendrils = nil
	end
	if s.ui then
		s.ui.gui:Destroy()
		s.ui = nil
	end
	if s.tree then
		removeTree(s.tree)
		s.tree = nil
	end
	for _, f in s.feet do
		if f.att.Parent then
			f.att:Destroy()
		end
	end
	if s.hum then
		s.hum:Destroy()
	end
	if s.stones then
		for _, st in s.stones do
			st.part:Destroy()
		end
		s.stones = nil
	end
	if s.ringAtt then
		s.ringAtt:Destroy()
	end
	if s.rattle then
		s.rattle:Destroy()
	end
end

local function charOf(userId)
	local p = userId and Players:GetPlayerByUserId(userId)
	local c = p and p.Character
	return c and c:FindFirstChild("HumanoidRootPart") and c
end

local function animate(s, dt)
	local m = s.model
	local t = now()
	local waist, hipL, hipR, shL, shR = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
	local move = CFrame.identity
	local dustRate = 0
	local dead = m:GetAttribute("Ragdolled") or m:GetAttribute("BossAction") == "Dead"

	-- the entrance
	local spawning = m:GetAttribute("Spawning") and m:GetAttribute("SpawnKind") == "Tree"
	if spawning then
		local at = m:GetAttribute("SpawnAt") or t
		local total = m:GetAttribute("SpawnDuration") or 13
		local reveal = COUNTDOWN -- he tears out at 0 on the countdown
		local T = t - at
		local ground = m:GetAttribute("SpawnGround")
		if not s.tree and typeof(ground) == "Vector3" and T < total then
			local h = m:GetAttribute("SpawnHeight") or 18
			local facing = flat(s.root.CFrame.LookVector).Unit
			-- the tree grows just behind his spot; he starts inside it and pulls himself out to the front
			s.tree = makeTree(ground - facing * TREE_BACK, h * 1.9, facing) -- (user: "make the tree bigger, he's too big")
		end
		if s.tree then
			-- the tree's growth is stretched over the countdown: a sapling at 10, fully grown and shaking at 0
			local G = if T < reveal then T * TREE_SCRIPT / reveal else TREE_SCRIPT + (T - reveal)
			updateTree(s.tree, G, TREE_SCRIPT, TREE_SCRIPT + (total - reveal))
			if T < reveal + 2.0 then
				shakeFrom(ground, if G > 4.3 then 0.55 else 0.12 + 0.18 * G / 4.3, 110)
			end
			if not s.ui and T < reveal + 1 then
				s.ui = buildBanner()
			end
			if s.ui then
				local changed, left = updateBanner(s.ui, T, reveal)
				-- each second the ground thumps (louder near the end)
				if changed and T < reveal then
					oneShot(SOUND_LAND, ground, 0.8 + 1.6 * (1 - left / COUNTDOWN), 0.55)
				end
			end
			-- merged with the tree: once the trunk starts rising he is visible, rising with it from under the
			-- ground inside the trunk; near 0 he strains against it
			if G >= 1.0 and not s.merged then
				s.merged = true
				for _, p in m.Visual:GetDescendants() do
					if p:IsA("BasePart") then
						p.Transparency = 0
					end
				end
			end
			if T < reveal then
				local rise = -(1 - smooth((G - 1.0) / 2.3)) * 24
				local strain = smooth((G - 4.2) / 0.6)
				move = CFrame.new(math.noise(T * 13, 2) * 0.25 * strain, rise, MERGE_BACK + math.noise(T * 11, 3) * 0.35 * strain)
				shL = CFrame.Angles(math.noise(T * 9, 6) * 0.15 * strain, 0, -0.3)
				shR = CFrame.Angles(math.noise(T * 9, 7) * 0.15 * strain, 0, 0.3)
			end
			if T >= reveal then
				-- ripping himself out: two heavy steps (left leg, then right; user: "he takes one step out, then
				-- the other"), arms tearing free of the bark; strands of bark stuck to him stretch and snap
				local u = math.clamp((T - reveal) / 2.1, 0, 1)
				local k1 = math.clamp(u / 0.5, 0, 1)
				local k2 = math.clamp((u - 0.5) / 0.5, 0, 1)
				local e = 0.5 * smooth(k1) + 0.5 * smooth(k2)
				local back = MERGE_BACK * (1 - e)
				local squeeze = 1 - smooth((u - 0.75) / 0.25)
				local liftL = math.sin(math.pi * k1)
				local liftR = math.sin(math.pi * k2)
				hipL = CFrame.Angles(0.6 * liftL, 0, 0)
				hipR = CFrame.Angles(0.6 * liftR, 0, 0)
				move = CFrame.new(math.noise(T * 11, 2) * 0.2 * squeeze, 0.5 * (liftL + liftR), back)
					* CFrame.Angles(0, (liftL - liftR) * 0.18, (liftR - liftL) * 0.08 + math.noise(T * 9, 4) * 0.06 * squeeze)
				if not s.tendrils then
					s.tendrils = {}
					local anchors = {}
					for _, name in { "LegL", "LegR", "ArmL", "ArmR", "Body", "Forearm", "Heel" } do
						for _, p in m.Visual:GetDescendants() do
							if p:IsA("BasePart") and p.Name == name then
								table.insert(anchors, p)
							end
						end
					end
					local leaves = {}
					for _, p in m.Visual:GetDescendants() do
						if p:IsA("BasePart") and p.Name == "Leaf" then
							table.insert(leaves, p)
						end
					end
					table.sort(leaves, function(x, y)
						return s.root.CFrame:PointToObjectSpace(x.Position).Z > s.root.CFrame:PointToObjectSpace(y.Position).Z
					end)
					for i = 1, math.min(5, #leaves) do
						table.insert(anchors, leaves[i])
					end
					for i, p in anchors do
						local rod = newPart("BarkStrand", Enum.PartType.Cylinder, Vector3.new(1, 0.55, 0.55), ROOT:Lerp(BARK, 0.4), Enum.Material.Wood)
						rod.Parent = fx
						table.insert(s.tendrils, { rod = rod, part = p, anchor = p.Position - flat(s.root.CFrame.LookVector) * 0.4, limit = 1.0 + i * 0.45 })
					end
				end
				for _, td in s.tendrils do
					if td.rod.Parent then
						local here = td.part.Position
						local len = (here - td.anchor).Magnitude
						if len > td.limit then
							-- snap: a chunk flies off
							spawnRock(here, 1.6, true, ground.Y + 0.3)
							td.rod:Destroy()
						else
							local thick = 0.55 * (1 - 0.5 * len / td.limit)
							td.rod.Size = Vector3.new(math.max(0.1, len), thick, thick)
							td.rod.CFrame = rodCFrame(td.anchor, here)
						end
					end
				end
				-- arms tearing free of the bark, pulling forward and out
				local grip = squeeze * smooth((T - reveal) / 0.25)
				local strain = math.noise(T * 14, 5) * 0.15 * grip
				local roar = smooth((T - (reveal + 2.2)) / 0.35) * (1 - smooth((T - (total - 0.25)) / 0.3))
				shL = CFrame.Angles(-0.8 * grip, 0, -0.55 * grip - 1.3 * roar + strain)
				shR = CFrame.Angles(-0.8 * grip, 0, 0.55 * grip + 1.3 * roar - strain)
				waist = CFrame.Angles(0.25 * roar - 0.3 * squeeze, 0, 0)
				if roar > 0.05 and not s.roared then
					s.roared = true
					oneShot(SOUND_ROAR, s.body.Position, 3, 0.65)
				end
				if roar > 0 then
					shakeFrom(s.root.Position, 0.45 * roar, 90)
				end
			end
		end
	elseif s.tree then
		removeTree(s.tree)
		s.tree = nil
	end
	if s.ui and not spawning then
		s.ui.gui:Destroy()
		s.ui = nil
	end
	if s.tendrils and not spawning then
		for _, td in s.tendrils do
			td.rod:Destroy()
		end
		s.tendrils = nil
	end

	local action = m:GetAttribute("BossAction")
	local actionAt = m:GetAttribute("ActionAt") or 0
	local dur = math.max(0.05, m:GetAttribute("ActionDur") or 1)
	local u = math.clamp((t - actionAt) / dur, 0, 1)
	if action ~= s.lastAction or actionAt ~= s.lastActionAt then
		-- a new move started
		if action == "Charge" then
			s.hum.TimePosition = 0
			s.hum.PlaybackSpeed = 0.75
			s.hum:Play()
			s.rattle:Play()
		elseif action ~= "Charge" then
			s.rattle:Stop()
		end
		if action == "Walk" or action == "Dead" then
			clearCircle(s)
		end
		s.lastAction, s.lastActionAt = action, actionAt
	end

	if action ~= "Charge" or dead then
		if s.stones then
			for _, st in s.stones do
				st.part:Destroy()
			end
			s.stones = nil
		end
		s.ring.Rate = 0
	end
	if dead then
		clearCircle(s)
		s.rattle:Stop()
	elseif spawning then
		-- the entrance above sets his pose
	elseif action == "Charge" then
		-- crouch, lean in, hum (the body buzzes), arms spread; dust and pebbles shake around the feet
		local e = smooth(u * 1.4)
		local oc = os.clock() -- small numbers for the wobble (the server clock is too big for math.noise)
		local buzz = 0.05 + 0.12 * u
		waist = CFrame.new(math.noise(oc * 40, 5) * buzz, -1.1 * e + math.noise(oc * 40, 6) * buzz, 0.4 * e) * CFrame.Angles(-0.16 * e, 0, 0)
		shL = CFrame.Angles(-0.25 * e, 0, -0.75 * e)
		shR = CFrame.Angles(-0.25 * e, 0, 0.75 * e)
		hipL = CFrame.Angles(0, 0, -0.05 * e)
		hipR = CFrame.Angles(0, 0, 0.05 * e)
		s.hum.PlaybackSpeed = 0.75 + 0.3 * u
		dustRate = 25 + 55 * u
		shakeFrom(s.root.Position, 0.15 + 0.35 * u, 80)
		-- stones lying on the floor round him rattle harder and harder, pebbles hop, dust rolls out from under him
		local floor = groundAt(s.root.Position)
		if not s.stones then
			s.stones = {}
			for i = 1, 16 do
				local a = (i / 16) * math.pi * 2 + math.random() * 0.4
				local d = 3.5 + math.random() * 5
				local size = 0.35 + math.random() * 0.55
				local stone = newPart("Stone", Enum.PartType.Block, Vector3.new(size, size * 0.7, size * 1.1), Color3.fromRGB(105 + math.random(-15, 15), 95, 82), Enum.Material.Slate)
				stone.Parent = fx
				local pos = groundAt(floor + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
				table.insert(s.stones, { part = stone, pos = pos + Vector3.new(0, size * 0.35, 0), seed = math.random() * 100, yaw = math.random() * 6 })
			end
		end
		for _, st in s.stones do
			local k = 0.2 + 0.8 * u
			local hop = math.max(0, math.noise(oc * 30, st.seed)) * 0.5 * k
			st.part.CFrame = CFrame.new(st.pos + Vector3.new(math.noise(oc * 25, st.seed, 1) * 0.15 * k, hop, math.noise(oc * 25, st.seed, 2) * 0.15 * k))
				* CFrame.Angles(math.noise(oc * 20, st.seed, 3) * 0.5 * k, st.yaw, math.noise(oc * 20, st.seed, 4) * 0.5 * k)
		end
		s.ringAtt.WorldPosition = floor + Vector3.new(0, 0.4, 0)
		s.ring.Rate = 20 + 70 * u
		if os.clock() >= s.nextRock then
			s.nextRock = os.clock() + 0.07 - 0.045 * u
			for _ = 1, 2 do
				local a = math.random() * math.pi * 2
				local d = 2.5 + math.random() * 6
				spawnRock(floor + Vector3.new(math.cos(a) * d, 0.2, math.sin(a) * d), 0.45 + 0.55 * u)
			end
		end
	elseif action == "Jump" then
		-- draw the body on the server's arc every frame (the server only moves the root 30 times a second)
		local from, to, apex = m:GetAttribute("ActionFrom"), m:GetAttribute("ActionTo"), m:GetAttribute("ActionApex") or 0
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
			local p = from:Lerp(to, u) + Vector3.new(0, apex * 4 * u * (1 - u), 0)
			move = CFrame.new(s.root.CFrame:VectorToObjectSpace(p - s.root.Position))
		end
		local tuck = math.sin(u * math.pi)
		hipL = CFrame.Angles(-0.35 * tuck, 0, -0.12 * tuck)
		hipR = CFrame.Angles(0.25 * tuck, 0, 0.12 * tuck)
		shL = CFrame.Angles(0, 0, -1.6 * tuck)
		shR = CFrame.Angles(0, 0, 1.6 * tuck)
		waist = CFrame.Angles(0.15 * tuck, 0, 0)
		if u < 0.15 then
			dustRate = 60
		end
	elseif action == "Land" then
		local k = math.clamp((t - actionAt) / 0.45, 0, 1)
		local squash = (1 - k) ^ 2
		waist = CFrame.new(0, -1.4 * squash, 0) * CFrame.Angles(-0.2 * squash, 0, 0)
		shL = CFrame.Angles(0, 0, -0.5 * squash)
		shR = CFrame.Angles(0, 0, 0.5 * squash)
	else
		-- walking: heavy stomps; each footfall thumps the ground a little
		local speed = m:GetAttribute("MotionSpeed") or 0
		local k = math.clamp(speed / 9, 0, 1)
		s.phase += dt * (2.2 + speed * 0.25) * (if k > 0 then 1 else 0)
		local sw = math.sin(s.phase) * 0.3 * k
		hipL = CFrame.Angles(sw, 0, 0)
		hipR = CFrame.Angles(-sw, 0, 0)
		shL = CFrame.Angles(-sw * 0.9, 0, -0.05)
		shR = CFrame.Angles(sw * 0.9, 0, 0.05)
		waist = CFrame.new(0, -math.abs(math.cos(s.phase)) * 0.3 * k, 0) * CFrame.Angles(0, 0, math.sin(s.phase) * 0.05 * k)
		local step = math.floor(s.phase / math.pi)
		if k > 0.2 and step ~= s.lastStep then
			s.lastStep = step
			local f = s.feet[(step % 2) + 1]
			if f then
				f.emitter:Emit(6)
				shakeFrom(f.part.Position, 0.18, 55)
			end
		end
	end

	-- the red circle: follows the target while he charges, stops (and pulses) when he commits, fills up
	-- until he lands
	local strikeUser = m:GetAttribute("StrikeUser")
	if not dead and strikeUser and (action == "Charge" or action == "Jump") then
		local radius = m:GetAttribute("StrikeRadius") or 11
		if not s.circle then
			s.circle = makeCircle(radius)
		end
		local strikeAt = m:GetAttribute("StrikeAt")
		local at
		if typeof(strikeAt) == "Vector3" then
			at = strikeAt
		else
			local c = charOf(strikeUser)
			at = if c then groundAt(c.HumanoidRootPart.Position) else nil
		end
		if at then
			local share = if action == "Charge" then u * 0.45 else 0.45 + 0.55 * u
			placeCircle(s.circle, at, share, typeof(strikeAt) == "Vector3", t)
		end
	elseif action ~= "Charge" and action ~= "Jump" then
		clearCircle(s)
	end

	for _, f in s.feet do
		f.emitter.Rate = dustRate
	end
	-- enraged: the eyes turn red
	if m:GetAttribute("Enraged") and not s.enragedLook then
		s.enragedLook = true
		for _, p in s.irises do
			p.Color = RED
			p.Material = Enum.Material.Neon
		end
	end

	if s.move then
		s.move.Transform = move
	end
	if s.waist then
		s.waist.Transform = waist
	end
	if s.hipL then
		s.hipL.Transform = hipL
	end
	if s.hipR then
		s.hipR.Transform = hipR
	end
	if s.shL then
		s.shL.Transform = shL
	end
	if s.shR then
		s.shR.Transform = shR
	end
end

------------------------------------------------------------------------------------------------------------
-- Landing: shockwave ring, a burst of dust and rocks, a thud, and the strongest shake near him
------------------------------------------------------------------------------------------------------------
remote.OnClientEvent:Connect(function(kind, a, b)
	if kind == "Land" and typeof(a) == "Vector3" then
		local at, radius = a, b or 11
		oneShot(SOUND_LAND, at, 3, 0.75)
		shakeFrom(at, 1, 120)
		local ring = newPart("Shockwave", Enum.PartType.Cylinder, Vector3.new(0.3, 1, 1), Color3.fromRGB(240, 220, 190), Enum.Material.Neon, 0.3)
		ring.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = fx
		local started = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = (os.clock() - started) / 0.55
			if k >= 1 or not ring.Parent then
				conn:Disconnect()
				ring:Destroy()
				return
			end
			local d = radius * 2.4 * (1 - (1 - k) ^ 3)
			ring.Size = Vector3.new(0.3, d, d)
			ring.Transparency = 0.3 + 0.7 * k
		end)
		local att = Instance.new("Attachment")
		att.WorldPosition = at + Vector3.new(0, 0.5, 0)
		att.Parent = workspace.Terrain
		local burst = dustEmitter(att, 0)
		burst.Speed = NumberRange.new(8, 16)
		burst.SpreadAngle = Vector2.new(85, 85)
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) })
		burst:Emit(45)
		Debris:AddItem(att, 2)
		for _ = 1, 16 do
			spawnRock(at + Vector3.new(math.random(-40, 40) / 10, 0.2, math.random(-40, 40) / 10), 1.3)
		end
		makeCracks(at)
	end
end)

------------------------------------------------------------------------------------------------------------
-- Main loops
------------------------------------------------------------------------------------------------------------
local nextScan = 0
RunService.PreSimulation:Connect(function(dt)
	if os.clock() >= nextScan then
		nextScan = os.clock() + 0.25
		for _, folder in workspace:GetChildren() do
			if folder.Name == "ActiveEnemies" or folder.Name == "EnemyCorpses" then
				for _, e in folder:GetChildren() do
					if e:IsA("Model") and e:GetAttribute("Behavior") == "PatapimBoss" and bosses[e] == nil then
						bosses[e] = false -- being set up
						task.spawn(function()
							local s = setup(e)
							if s and e.Parent then
								bosses[e] = s
							else
								bosses[e] = nil
							end
						end)
					end
				end
			end
		end
	end
	for model, s in bosses do
		if s then
			if not model.Parent or not model:IsDescendantOf(workspace) then
				teardown(s)
				bosses[model] = nil
			else
				local ok, err = pcall(animate, s, dt)
				if not ok then
					warn("PatapimBossClient:", err)
				end
			end
		end
	end
	-- pebbles
	local t = os.clock()
	for i = #rocks, 1, -1 do
		local r = rocks[i]
		local age = t - r.t0
		local p = r.from + r.vel * age + Vector3.new(0, -40 * age * age / 2, 0)
		if age > (if r.floor then 3 else 1.6) or (age > 0.1 and p.Y < (r.floor or r.from.Y)) then
			r.part:Destroy()
			table.remove(rocks, i)
		else
			r.part.CFrame = CFrame.new(p) * CFrame.Angles(r.spin.X * age, r.spin.Y * age, 0)
		end
	end
end)

-- the camera shake goes on top of the normal camera
RunService:BindToRenderStep("PatapimGroundShake", Enum.RenderPriority.Camera.Value + 1, function()
	local cam = workspace.CurrentCamera
	if cam and shakeNow > 0.001 then
		local t = os.clock()
		local a = shakeNow
		cam.CFrame = cam.CFrame
			* CFrame.new(math.noise(t * 22, 7) * 0.35 * a, math.noise(t * 22, 8) * 0.35 * a, 0)
			* CFrame.Angles(math.noise(t * 25, 9) * 0.02 * a, math.noise(t * 25, 10) * 0.02 * a, 0)
	end
	shakeNow = math.max(0, shakeNow * 0.86 - 0.004) -- a single thump fades out in about half a second
end)
