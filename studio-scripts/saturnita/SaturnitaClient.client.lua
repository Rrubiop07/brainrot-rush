-- La Vaca Saturno Saturnita on each client, added by Claude (Nov 2026).
-- Poses her from the server's attributes (SaturnState, StateStartedAt, MotionSpeed): stomping walk on her
-- big feet, the ring always turning (fast while she throws), a throw heave, and a backwards topple on death.
-- Also draws her rock volleys from the SaturnitaRocks remote: a red circle on the ground where each rock
-- will land (it fills up as the rock gets close), the rock arcing off her ring with a fiery dust trail,
-- and a crash of debris on impact. Timing comes from server time, so everyone sees the same thing.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TAG = "SaturnitaAnimated"
local JOINTS = { "Body", "LeftHip", "RightHip", "Ring", "Neck" }
local IMPACT_SOUND = "rbxassetid://9119042093" -- "Shale Break 12 (SFX)", Pro Sound Effects (free)
local ROCK_COLORS = { Color3.fromRGB(110, 104, 98), Color3.fromRGB(132, 124, 116), Color3.fromRGB(92, 88, 84) }
local WARN_RED = Color3.fromRGB(255, 40, 40)

local rigs, pending = {}, {}

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function attach(model)
	if rigs[model] or pending[model] or not model:IsDescendantOf(workspace) then
		return
	end
	pending[model] = true
	task.spawn(function()
		local joints = model:WaitForChild("SaturnitaJoints", 10)
		local motors, ok = {}, joints ~= nil
		if joints then
			for _, name in JOINTS do
				motors[name] = joints:WaitForChild(name, 10)
				ok = ok and motors[name] ~= nil
			end
		end
		pending[model] = nil
		if not ok or not model:IsDescendantOf(workspace) then
			return
		end
		local ringRocks = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("RingRock") then
				table.insert(ringRocks, p)
			end
		end
		rigs[model] = { m = motors, phase = 0, blend = 0, time = 0, spin = 0, ringRocks = ringRocks }
	end)
end

Tags:GetInstanceAddedSignal(TAG):Connect(function(m)
	task.defer(attach, m)
end)
workspace.DescendantAdded:Connect(function(m)
	if m:IsA("Model") and Tags:HasTag(m, TAG) then
		task.defer(attach, m)
	end
end)
for _, m in Tags:GetTagged(TAG) do
	attach(m)
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = workspace:GetServerTimeNow()
	for model, r in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
			continue
		end
		local m = r.m
		r.time += dt
		local state = model:GetAttribute("SaturnState") or "Idle"
		local age = math.max(0, now - (model:GetAttribute("StateStartedAt") or 0))
		local speed = model:GetAttribute("MotionSpeed") or 0
		local moving = state == "Seeking" and speed > 0.1
		r.blend += ((moving and 1 or 0) - r.blend) * math.min(1, dt * 8)
		r.phase += dt * speed * 0.6

		local body, left, right = CFrame.identity, CFrame.identity, CFrame.identity
		-- Claude: her head sits on a short neck; it nods with each step, idles, and moves with her throws
		local neck = CFrame.Angles(math.sin(r.time * 1.4) * 0.05, math.sin(r.time * 0.7) * 0.12, 0)
		local spinRate = 0.7
		if state == "Dead" then
			-- topples over backwards, the ring tipping the other way
			local k = ease(age / 0.8)
			body = CFrame.new(0, -1.5 * k, 2 * k) * CFrame.Angles(math.rad(70) * k, 0, math.rad(8) * k)
			left = CFrame.Angles(math.rad(-40) * k, 0, 0)
			right = CFrame.Angles(math.rad(-25) * k, 0, 0)
			spinRate = 0.7 * (1 - k)
			neck = CFrame.Angles(math.rad(-35) * k, 0, math.rad(15) * k) -- head flops
		elseif state == "Throwing" then
			-- leans back as the ring whips round, then heaves forward as the rocks fly
			local back = ease(age / 0.3) * (1 - ease((age - 0.3) / 0.25))
			local forward = ease((age - 0.3) / 0.2) * (1 - ease((age - 0.65) / 0.35))
			body = CFrame.new(0, 0.3 * back, 0) * CFrame.Angles(math.rad(12) * back - math.rad(14) * forward, 0, 0)
			spinRate = 0.7 + 7 * (1 - ease((age - 0.6) / 0.4))
			neck = CFrame.Angles(math.rad(20) * back - math.rad(25) * forward, 0, 0) -- head back, then thrust out
		else
			-- big flat-footed steps; the planet bobs and rocks side to side
			local b = r.blend
			local s = math.sin(r.phase)
			left = CFrame.new(0, math.max(0, s) * 1.1 * b, -s * 1.0 * b)
			right = CFrame.new(0, math.max(0, -s) * 1.1 * b, s * 1.0 * b)
			body = CFrame.new(0, math.abs(math.cos(r.phase)) * 0.35 * b + math.sin(r.time * 1.3) * 0.12, 0)
				* CFrame.Angles(0, 0, s * 0.06 * b)
			neck *= CFrame.Angles(math.abs(math.cos(r.phase)) * -0.12 * b, s * 0.08 * b, 0)
		end
		r.spin += spinRate * dt
		m.Body.Transform = body
		m.LeftHip.Transform = left
		m.RightHip.Transform = right
		m.Ring.Transform = CFrame.Angles(0, r.spin, 0)
		m.Neck.Transform = neck
	end
end)

---------------------------------------------------------------------------------------------------
-- Rock volleys

local folder = Instance.new("Folder")
folder.Name = "SaturnitaRockEffects"
folder.Parent = workspace
local flying = {}

local function part(name, size, color, shape, material)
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
	if shape then
		p.Shape = shape
	end
	p.Parent = folder
	return p
end

local UP_DISC = CFrame.Angles(0, 0, math.pi / 2)

local function newRock(rng)
	local holder = part("SaturnitaRock", Vector3.one * 2.4, ROCK_COLORS[1], nil, Enum.Material.Slate)
	local extras = {}
	for i = 1, 3 do
		local chunk = part("RockChunk", Vector3.new(rng:NextNumber(1, 1.6), rng:NextNumber(0.9, 1.4), rng:NextNumber(1, 1.6)), ROCK_COLORS[i % 3 + 1], nil, Enum.Material.Slate)
		table.insert(extras, { part = chunk, offset = CFrame.new(rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.6, 0.8), rng:NextNumber(-0.8, 0.8)) * CFrame.Angles(i, i * 2, i * 3) })
	end
	-- fiery dust trail, like a little meteor
	local a = Instance.new("Attachment")
	a.Parent = holder
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 80, 30))
	fire.LightEmission = 0.8
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	fire.Lifetime = NumberRange.new(0.25, 0.4)
	fire.Speed = NumberRange.new(0.5, 1.5)
	fire.Rate = 60
	fire.Parent = a
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 140, 130))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.6) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.4, 0.7)
	dust.Rate = 40
	dust.Parent = a
	return holder, extras
end

local function crash(position, rng)
	-- dust burst, flying debris and the impact sound
	local holder = part("RockImpact", Vector3.one * 0.1, ROCK_COLORS[1])
	holder.Transparency = 1
	holder.Position = position + Vector3.new(0, 0.4, 0)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(170, 158, 140))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Drag = 4
	e.Rate = 0
	e.Parent = holder
	e:Emit(30)
	local sound = Instance.new("Sound")
	sound.SoundId = IMPACT_SOUND
	sound.Volume = 0.9
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = 160
	sound.Parent = holder
	sound:Play()
	local debris = {}
	for i = 1, 7 do
		local p = part("RockDebris", Vector3.one * rng:NextNumber(0.4, 0.9), ROCK_COLORS[i % 3 + 1], nil, Enum.Material.Slate)
		local a = rng:NextNumber(0, math.pi * 2)
		table.insert(debris, { part = p, v = Vector3.new(math.cos(a) * rng:NextNumber(8, 16), rng:NextNumber(12, 20), math.sin(a) * rng:NextNumber(8, 16)), spin = rng:NextNumber(-10, 10) })
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		for _, d in debris do
			local pos = position + d.v * t - Vector3.new(0, 45 * t * t, 0)
			if pos.Y < position.Y then
				pos = Vector3.new(pos.X, position.Y, pos.Z)
			end
			d.part.CFrame = CFrame.new(pos) * CFrame.Angles(t * d.spin, t * d.spin, 0)
			d.part.Transparency = math.clamp((t - 0.6) / 0.4, 0, 1)
		end
		if t > 1.05 then
			conn:Disconnect()
			for _, d in debris do
				d.part:Destroy()
			end
		end
	end)
	task.delay(3, function()
		holder:Destroy()
	end)
end

local function onVolley(enemy, rocks, volley)
	if typeof(rocks) ~= "table" then
		return
	end
	local rng = Random.new((volley or 1) * 7919)
	local rig = enemy and rigs[enemy]
	for i, info in rocks do
		if workspace:GetServerTimeNow() > info.landAt then
			continue
		end
		-- warning circle: a faint red disc the size of the hit area with a brighter disc filling it up
		local outline = part("RockWarning", Vector3.new(0.12, info.radius * 2, info.radius * 2), WARN_RED, Enum.PartType.Cylinder, Enum.Material.Neon)
		outline.CFrame = CFrame.new(info.to + Vector3.new(0, 0.12, 0)) * UP_DISC
		outline.Transparency = 0.7
		local fill = part("RockWarningFill", Vector3.new(0.14, 0.1, 0.1), WARN_RED, Enum.PartType.Cylinder, Enum.Material.Neon)
		fill.CFrame = CFrame.new(info.to + Vector3.new(0, 0.14, 0)) * UP_DISC
		fill.Transparency = 0.45
		local edge = part("RockWarningEdge", Vector3.new(0.16, info.radius * 2 + 0.6, info.radius * 2 + 0.6), WARN_RED, Enum.PartType.Cylinder, Enum.Material.Neon)
		edge.CFrame = CFrame.new(info.to + Vector3.new(0, 0.1, 0)) * UP_DISC
		edge.Transparency = 0.4
		local shownAt = workspace:GetServerTimeNow()
		-- hide the ring rock nearest the launch point for a moment, so it looks like that one was thrown
		local hidden
		if rig then
			local best
			for _, rr in rig.ringRocks do
				if rr.LocalTransparencyModifier < 1 and (not best or (rr.Position - info.from).Magnitude < (best.Position - info.from).Magnitude) then
					best = rr
				end
			end
			hidden = best
		end
		table.insert(flying, {
			info = info,
			shownAt = shownAt,
			outline = outline,
			fill = fill,
			edge = edge,
			hidden = hidden,
			rng = Random.new((volley or 1) * 101 + i),
			arc = 9 + (info.to - info.from).Magnitude * 0.18,
		})
	end
end

-- The server makes the SaturnitaRocks remote the first time she spawns, so hook it up whenever it appears.
local function hook(child)
	if child.Name == "SaturnitaRocks" and child:IsA("RemoteEvent") then
		child.OnClientEvent:Connect(onVolley)
	end
end
ReplicatedStorage.ChildAdded:Connect(hook)
local existing = ReplicatedStorage:FindFirstChild("SaturnitaRocks")
if existing then
	hook(existing)
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for index = #flying, 1, -1 do
		local f = flying[index]
		local info = f.info
		-- warning fills up and pulses faster as the rock gets close
		local k = math.clamp((now - f.shownAt) / math.max(0.05, info.landAt - f.shownAt), 0, 1)
		local size = math.max(0.1, info.radius * 2 * k)
		f.fill.Size = Vector3.new(0.14, size, size)
		f.edge.Transparency = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(now * (8 + 16 * k)))
		-- the rock: leaves the ring at launchAt and arcs down onto the circle
		if now >= info.launchAt and not f.rock then
			f.rock, f.extras = newRock(f.rng)
			if f.hidden then
				f.hidden.LocalTransparencyModifier = 1
			end
		end
		if f.rock then
			local s = math.clamp((now - info.launchAt) / math.max(0.05, info.landAt - info.launchAt), 0, 1)
			local pos = info.from:Lerp(info.to, s) + Vector3.new(0, 4 * f.arc * s * (1 - s) + 1.2 * (1 - s), 0)
			local frame = CFrame.new(pos) * CFrame.Angles(now * 5, now * 3.3, now * 4.1)
			f.rock.CFrame = frame
			for _, e in f.extras do
				e.part.CFrame = frame * e.offset
			end
		end
		if now >= info.landAt then
			crash(info.to, f.rng)
			for _, p in { f.outline, f.fill, f.edge, f.rock } do
				if p then
					p:Destroy()
				end
			end
			for _, e in f.extras or {} do
				e.part:Destroy()
			end
			local hidden = f.hidden
			if hidden then
				task.delay(1.2, function()
					hidden.LocalTransparencyModifier = 0
				end)
			end
			table.remove(flying, index)
		end
	end
end)
