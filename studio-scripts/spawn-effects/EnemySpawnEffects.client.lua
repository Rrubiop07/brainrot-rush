-- Spawn effects added/edited by Claude (Nov 2026).
-- Client-side spawn entrances (sand tornado for Frigo, bush for Uvanito).
-- Only the effects are local. The server stamps replicated timestamps (see EnemySpawnPresentation),
-- so every viewer plays the same entrance at the same moment.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "BrainrotSpawnPresentation"
local EFFECT_LIFETIME = 2.3 -- seconds after SpawnAt before an effect is removed
local POT_LIFETIME = 4.4 -- Claude: Crocodilo's pot entrance runs longer
local MAX_VIEW_DISTANCE = 350 -- skip effects that are too far away to see

-- Claude: the sand entrance is now a solid funnel of spinning blocky sand bands
-- (narrow at the bottom, wide at the top) instead of a loose particle cloud.
local TORNADO_RINGS = 7 -- stacked bands, bottom to top
local TORNADO_BLOCKS = 7 -- blocks per band
local TORNADO_SPIN = 13 -- radians per second at the bottom band
local BREAK_AT = 0.95 -- seconds: the funnel bursts upward and outward (Frigo is revealed at 0.9)
local BREAK_TIME = 0.4
local SAND_COLORS = {
	Color3.fromRGB(222, 189, 122),
	Color3.fromRGB(201, 163, 98),
	Color3.fromRGB(181, 141, 82),
}

local active = {} -- enemy -> effect state
local seen = setmetatable({}, { __mode = "k" })

local folder = Instance.new("Folder")
folder.Name = "BrainrotSpawnEffects"
folder.Parent = workspace

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function part(parent, name, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildTornado(c, model)
	-- Funnel bands: each band is a ring of tilted sand blocks.
	c.bands = {}
	c.parts = {}
	c.frames = {}
	for ring = 1, TORNADO_RINGS do
		local level = (ring - 1) / (TORNADO_RINGS - 1) -- 0 bottom, 1 top
		local radius = c.radius * (0.3 + 0.95 * level)
		local band = {
			level = level,
			radius = radius,
			height = c.height * (0.06 + 1.04 * level),
			-- Upper bands turn a little faster and start offset, so the funnel reads as one twisting column.
			speed = TORNADO_SPIN * (1 + 0.12 * level),
			offset = ring * 0.55,
			blocks = {},
		}
		local arc = 2 * math.pi * radius / TORNADO_BLOCKS
		for i = 1, TORNADO_BLOCKS do
			local size = Vector3.new(arc * 0.8, c.height * 0.11, math.max(0.3, radius * 0.16))
			local p = part(model, "SandBand", size, SAND_COLORS[(ring + i) % 3 + 1])
			p.Material = Enum.Material.Sand
			p.Transparency = 1
			table.insert(band.blocks, { part = p, size = size, angle = i * 2 * math.pi / TORNADO_BLOCKS })
			table.insert(c.parts, p)
		end
		table.insert(c.bands, band)
	end

	-- A flat sand ring on the ground where the funnel touches down.
	c.base = part(model, "SandBase", Vector3.new(0.4, 1, 1), SAND_COLORS[2])
	c.base.Shape = Enum.PartType.Cylinder
	c.base.Material = Enum.Material.Sand
	c.base.Transparency = 1

	-- A few emitters riding the bands for grainy texture, and for the upward burst at the end.
	local anchor = part(model, "SandOrigin", Vector3.one, Color3.new())
	anchor.Transparency = 1
	anchor.Position = c.origin
	c.emitters = {}
	for i = 1, 6 do
		local a = Instance.new("Attachment")
		a.Parent = anchor
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(SAND_COLORS[1], SAND_COLORS[3])
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(0.25, 0.45)
		emitter.Speed = NumberRange.new(2, 4)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.Rate = 0
		emitter.Drag = 2
		emitter.LightInfluence = 0.3
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Parent = a
		table.insert(c.emitters, { attachment = a, emitter = emitter, phase = i * 1.047, level = (i - 0.5) / 6 })
	end
end

local function updateTornado(c, age)
	-- 0 → 0.18s: bands rise from the ground one by one. 0.95s → 1.35s: they fly up and out and fade.
	local burst = ease((age - BREAK_AT) / BREAK_TIME)
	local wobble = Vector3.new(math.sin(age * 9), 0, math.cos(age * 7)) * c.radius * 0.06
	local index = 0
	for _, band in c.bands do
		local grow = ease((age - band.level * 0.12) / 0.12)
		local radius = band.radius * (0.4 + 0.6 * grow) * (1 + 1.4 * burst)
		local height = band.height * grow + c.height * 0.7 * burst * (0.5 + band.level)
		local spin = band.offset + age * band.speed
		local transparency = age < 0 and 1 or (0.15 + 0.85 * math.max(1 - grow, burst))
		local center = c.origin + Vector3.yAxis * height + wobble * band.level
		for _, block in band.blocks do
			local angle = block.angle + spin
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local tangent = Vector3.new(-radial.Z, 0, radial.X)
			-- Blocks lean along the spin direction, which gives the bands their swirl.
			local frame = CFrame.fromMatrix(center + radial * radius, tangent, Vector3.yAxis)
				* CFrame.Angles(0, 0, -0.35)
			index += 1
			c.frames[index] = frame
			block.part.Size = block.size * math.max(0.05, grow * (1 - 0.5 * burst))
			block.part.Transparency = transparency
		end
	end
	workspace:BulkMoveTo(c.parts, c.frames, Enum.BulkMoveMode.FireCFrameChanged)

	-- Ground ring spreads out as the funnel breaks.
	local baseSize = c.radius * 2.2 * (0.5 + 0.5 * ease(age / 0.15)) * (1 + 0.8 * burst)
	c.base.Size = Vector3.new(0.2, baseSize, baseSize)
	c.base.CFrame = CFrame.new(c.origin + Vector3.yAxis * 0.1) * CFrame.Angles(0, age * 4, math.pi / 2)
	c.base.Transparency = age < 0 and 1 or (0.35 + 0.65 * burst)

	-- Texture particles travel along the bands while spinning; one upward burst when it breaks.
	for _, item in c.emitters do
		local angle = item.phase + age * TORNADO_SPIN * 1.1
		local h = ((item.level + math.max(age, 0) * 0.8) % 1)
		local radius = c.radius * (0.3 + 0.95 * h)
		local pos = Vector3.new(math.cos(angle) * radius, h * c.height * 1.1, math.sin(angle) * radius)
		local tangent = Vector3.new(-math.sin(angle), 0.3, math.cos(angle))
		item.attachment.CFrame = CFrame.lookAt(pos, pos + tangent)
		item.emitter.Rate = age >= 0.05 and age < BREAK_AT and 30 or 0
		if age >= BREAK_AT and not c.burst then
			item.emitter.Lifetime = NumberRange.new(0.4, 0.7)
			item.emitter.Speed = NumberRange.new(6, 10)
			item.emitter.Acceleration = Vector3.new(0, 10, 0)
			item.emitter.SpreadAngle = Vector2.new(40, 40)
			item.attachment.CFrame = CFrame.lookAt(pos, pos + Vector3.new(math.cos(angle), 1.8, math.sin(angle)))
			item.emitter:Emit(10)
		end
	end
	if age >= BREAK_AT then
		c.burst = true
	end
end

-- Claude: Crocodilo's pot entrance (~20 parts). Timeline in seconds after SpawnAt:
-- 0-0.35 puddle spreads, 0.35-1.0 terracotta pot rises out of it with 3 ripple rings, 0.9-1.5 pineapple
-- leaves grow, (1.35 Crocodilo appears on top and dances, 2.85 hops off; see CrocodiloAnimation),
-- 3.0-3.7 leaves shrink and the pot sinks back into the puddle, 3.6-4.2 the puddle shrinks away.
local POT_COLOR = Color3.fromRGB(196, 98, 58)
local POT_DARK = Color3.fromRGB(176, 84, 48)
local POT_LEAVES = { Color3.fromRGB(46, 104, 52), Color3.fromRGB(60, 122, 60), Color3.fromRGB(36, 88, 46) }
local POT_DEPTH = 3.6 -- how far below the floor the pot starts and ends

local function disc(model, name, color, material)
	local p = part(model, name, Vector3.new(0.1, 0.1, 0.1), color)
	p.Shape = Enum.PartType.Cylinder
	if material then
		p.Material = material
	end
	p.Transparency = 1
	return p
end

local function buildPot(c, model)
	c.puddle = disc(model, "Puddle", Color3.fromRGB(70, 120, 170), Enum.Material.Glass)
	c.ripples = {}
	for i = 1, 3 do
		c.ripples[i] = disc(model, "Ripple", Color3.fromRGB(160, 205, 235))
	end
	-- Pot: saucer, three tapering bands, rim, soil. Each entry: height, radius, centre height above the floor.
	c.potParts = {}
	for _, spec in {
		{ "Saucer", 0.25, 2.0, 0.13, POT_DARK },
		{ "PotBase", 1.0, 1.3, 0.75, POT_COLOR },
		{ "PotMiddle", 1.0, 1.5, 1.75, POT_COLOR },
		{ "PotUpper", 0.8, 1.65, 2.65, POT_COLOR },
		{ "PotRim", 0.35, 1.85, 3.12, POT_DARK },
		{ "Soil", 0.12, 1.6, 3.28, Color3.fromRGB(58, 40, 28) },
	} do
		local p = disc(model, spec[1], spec[5])
		p.Size = Vector3.new(spec[2], spec[3] * 2, spec[3] * 2)
		table.insert(c.potParts, { part = p, y = spec[4] })
	end
	-- Long spiky leaves fanning out of the soil, two rings.
	c.potLeaves = {}
	for i = 1, 12 do
		local outer = i % 2 == 0
		local a = i / 12 * math.pi * 2 + (outer and 0.26 or 0)
		local p = part(model, "PotLeaf", Vector3.new(0.34, 0.1, 0.08), POT_LEAVES[i % 3 + 1])
		p.Transparency = 1
		table.insert(c.potLeaves, {
			part = p,
			angle = a,
			tilt = math.rad(outer and 58 or 28),
			length = outer and 3.4 or 2.7,
		})
	end
end

local function updatePot(c, age)
	local up = CFrame.Angles(0, 0, math.pi / 2) -- cylinders stand upright
	-- Puddle
	local puddleSize = 6.4 * ease(age / 0.35) * (1 - ease((age - 3.6) / 0.6))
	c.puddle.Size = Vector3.new(0.06, math.max(0.05, puddleSize), math.max(0.05, puddleSize))
	c.puddle.CFrame = CFrame.new(c.origin + Vector3.new(0, 0.04, 0)) * up
	c.puddle.Transparency = if age < 0 then 1 else 0.3 + 0.7 * ease((age - 3.6) / 0.6)
	-- Ripples spread from the pot as it comes up.
	for i, ring in c.ripples do
		local t = (age - (0.35 + (i - 1) * 0.25)) / 0.7
		if t < 0 or t > 1 then
			ring.Transparency = 1
		else
			local size = 3.4 + 4.6 * t
			ring.Size = Vector3.new(0.03, size, size)
			ring.CFrame = CFrame.new(c.origin + Vector3.new(0, 0.09 + i * 0.01, 0)) * up
			ring.Transparency = 0.45 + 0.55 * t
		end
	end
	-- Pot rises, then sinks back into the puddle.
	local rise = ease((age - 0.35) / 0.65) - ease((age - 3.0) / 0.7)
	local potY = -POT_DEPTH * (1 - rise)
	for _, item in c.potParts do
		item.part.CFrame = CFrame.new(c.origin + Vector3.new(0, potY + item.y, 0)) * up
		item.part.Transparency = if age < 0.3 or rise <= 0.001 then 1 else 0
	end
	-- Leaves grow out of the soil, then shrink before the pot sinks.
	local grow = ease((age - 0.9) / 0.6) * (1 - ease((age - 3.0) / 0.45))
	local soil = c.origin + Vector3.new(0, potY + 3.3, 0)
	for _, leaf in c.potLeaves do
		local length = math.max(0.1, leaf.length * grow)
		leaf.part.Size = Vector3.new(0.34, length, 0.08)
		leaf.part.CFrame = CFrame.new(soil) * CFrame.Angles(0, leaf.angle, 0) * CFrame.Angles(leaf.tilt, 0, 0)
			* CFrame.new(0, length / 2, 0)
		leaf.part.Transparency = if grow <= 0.02 then 1 else 0
	end
end

local function attach(enemy)
	if seen[enemy] or not enemy:IsDescendantOf(workspace) then
		return
	end
	local stamp = enemy:GetAttribute("SpawnAt")
	local origin = enemy:GetAttribute("SpawnGround")
	local kind = enemy:GetAttribute("SpawnKind")
	if not stamp or typeof(origin) ~= "Vector3" then
		return
	end
	if kind == "Bench" or kind == "Storm" or kind == "Cosmos" then
		return -- Claude: drawn by UdinAnimation (bench), LiriliBossEntrance (storm), SaturnitaEntrance (cosmos)
	end
	seen[enemy] = true

	-- Late joiners / late replication: don't start an entrance that is already over.
	local age = workspace:GetServerTimeNow() - stamp
	local lifetime = kind == "Pot" and POT_LIFETIME or EFFECT_LIFETIME
	if age > lifetime then
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - origin).Magnitude > MAX_VIEW_DISTANCE then
		return
	end

	local model = Instance.new("Model")
	model.Name = kind .. "Spawn"
	model.Parent = folder
	local c = {
		model = model,
		enemy = enemy,
		stamp = stamp,
		origin = origin,
		kind = kind,
		radius = enemy:GetAttribute("SpawnRadius") or 3,
		height = enemy:GetAttribute("SpawnHeight") or 8,
		items = {},
	}
	local rng = Random.new(math.floor(stamp * 1000) % 2147483647)
	c.lifetime = lifetime

	if kind == "Sand" then
		buildTornado(c, model)
	elseif kind == "Pot" then
		buildPot(c, model)
	else
		-- 12 leafy blocks in three layers that grow into a bush.
		for i = 1, 12 do
			local angle = i * 2.399
			local level = (i - 1) % 3 / 2
			local spread = c.radius * 0.58 * (1 - level * 0.4)
			local offset = Vector3.new(math.cos(angle) * spread, c.height * (0.2 + level * 0.22), math.sin(angle) * spread)
			local size = Vector3.new(c.radius * 1.05, c.height * 0.43, c.radius * 0.95)
			local colors = { Color3.fromRGB(44, 96, 38), Color3.fromRGB(67, 123, 43), Color3.fromRGB(88, 139, 49) }
			local p = part(model, "BushCluster", size, colors[i % 3 + 1])
			p.Transparency = 1
			table.insert(c.items, { part = p, offset = offset, size = size, rotation = CFrame.Angles(0, angle, 0) })
		end
		-- 12 leaves that burst outward when Uvanito jumps out.
		c.leaves = {}
		for i = 1, 12 do
			local a = i * math.pi * 2 / 12
			local p = part(model, "Leaf", Vector3.new(0.18, 0.08, 0.5), Color3.fromRGB(100, 151, 53))
			p.Transparency = 1
			table.insert(c.leaves, {
				part = p,
				velocity = Vector3.new(math.cos(a) * rng:NextNumber(4, 8), rng:NextNumber(5, 9), math.sin(a) * rng:NextNumber(4, 8)),
				spin = rng:NextNumber(-6, 6),
			})
		end
	end
	active[enemy] = c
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

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for enemy, c in active do
		local age = now - c.stamp
		if not enemy:IsDescendantOf(workspace) or age > (c.lifetime or EFFECT_LIFETIME) then
			c.model:Destroy()
			active[enemy] = nil
			continue
		end

		if c.kind == "Sand" then
			updateTornado(c, age)
		elseif c.kind == "Pot" then
			updatePot(c, age)
		else
			-- Bush grows over 1s, holds, then shrinks and fades from 1.05s.
			local growth = ease(age / 1) * (1 - ease((age - 1.05) / 0.55))
			for _, item in c.items do
				item.part.Size = item.size * math.max(0.01, growth)
				item.part.CFrame = CFrame.new(c.origin + item.offset * growth) * item.rotation
				item.part.Transparency = age < 0 and 1 or ease((age - 1.2) / 0.4)
			end
			-- Leaves fly out from 1s (when Uvanito jumps) and fade.
			local t = age - 1
			for _, leaf in c.leaves do
				leaf.part.Transparency = t < 0 and 1 or math.clamp((t - 0.45) / 0.65, 0, 1)
				local tt = math.max(t, 0)
				local position = c.origin + Vector3.yAxis * c.height * 0.5 + leaf.velocity * tt - Vector3.yAxis * 9 * tt ^ 2
				leaf.part.CFrame = CFrame.new(position) * CFrame.Angles(t * leaf.spin, t * 4, 0)
			end
		end
	end
end)
