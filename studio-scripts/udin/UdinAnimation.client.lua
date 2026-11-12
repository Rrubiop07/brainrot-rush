-- Udin Din Din Dun on each client, added by Claude (Nov 2026). Driven by the server's attributes
-- (UdinState, StateStartedAt, MotionSpeed, PunchSide, Spawning/SpawnAt) so every player sees the same
-- walk, punches, bench-press entrance, roar and statue death. Only Motor6D transforms and local props
-- (bench, barbell) change here; the server-side position never moves.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Poses = require(game:GetService("ReplicatedStorage"):WaitForChild("UdinPoses"))

local TAG = "UdinAnimated"

-- The roar: a free "RAHHHHHHHHH" clip from the Roblox Creator Store (placeholder until the user picks the
-- gym-lifting grunt they want). Swap the id here to change it.
local ROAR_SOUND_ID = "rbxassetid://120898948780322"
local ROAR_VOLUME = 1
local ROAR_HEAR_DISTANCE = 120

-- Entrance timeline, seconds after SpawnAt. Must match EnemySpawnPresentation ("Bench", 4.6 s).
local BENCH_UP = 0.35 -- bench rises out of the floor
local PRESS_START, PRESS_REP = 0.35, 0.9 -- two reps
local THROW_START, THROW_RELEASE, THROW_END = 2.15, 2.4, 2.55
local HOP_END = 3.05
local ROAR_AT, ROAR_MOUTH_END = 3.1, 4.4
local ENTRANCE_END = 4.6
local PROPS_GONE = 5.5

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
		local joints = model:WaitForChild("UdinJoints", 10)
		local motors, ok = {}, joints ~= nil
		if joints then
			for _, name in Poses.JOINTS do
				motors[name] = joints:WaitForChild(name, 10)
				ok = ok and motors[name] ~= nil
			end
		end
		pending[model] = nil
		if not ok or not model:IsDescendantOf(workspace) then
			return
		end
		local fists, closed, open = {}, {}, {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				if p:GetAttribute("Fist") then
					fists[p:GetAttribute("Fist")] = p
				elseif p:GetAttribute("RoarMouth") then
					table.insert(open, p)
				elseif p.Name == "Mouth" or p.Name == "MouthCorner" then
					table.insert(closed, p)
				end
			end
		end
		rigs[model] = { m = motors, phase = 0, blend = 0, time = 0, pose = Poses.blank(), fists = fists, closed = closed, open = open }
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

local function clearProps(r)
	if r.props then
		r.props.model:Destroy()
		r.props = nil
	end
end

local function setMouth(r, roaring)
	if r.roaring == roaring then
		return
	end
	r.roaring = roaring
	for _, p in r.open do
		p.LocalTransparencyModifier = 0
		p.Transparency = roaring and 0 or 1
	end
	for _, p in r.closed do
		p.Transparency = roaring and 1 or 0
	end
end

local function propPart(parent, name, size, color, shape, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Gym bench (pad on two stands, rack uprights at the head end) and a loaded barbell, built on this client.
local function buildProps(model, origin, frame)
	local props = { model = Instance.new("Model"), parts = {} }
	props.model.Name = "UdinBenchProps"
	props.model.Parent = workspace
	local black, metal = Color3.fromRGB(28, 28, 32), Color3.fromRGB(170, 172, 178)
	local function benchPiece(name, size, localCf, color, shape, material)
		local p = propPart(props.model, name, size, color, shape, material)
		table.insert(props.parts, { part = p, cf = localCf })
		return p
	end
	local top = Poses.BENCH_PAD_TOP
	-- model space: +Z is behind him, which is where the pad runs (he lies with his head there)
	benchPiece("BenchPad", Vector3.new(1.8, 0.45, 4.6), CFrame.new(0, top - 0.225, 2.6), Color3.fromRGB(150, 30, 34), nil, Enum.Material.Fabric)
	benchPiece("BenchFrame", Vector3.new(0.5, 0.2, 4.4), CFrame.new(0, top - 0.55, 2.6), black)
	for _, z in { 0.8, 4.4 } do
		benchPiece("BenchStand", Vector3.new(0.35, top - 0.55, 0.35), CFrame.new(0, (top - 0.55) / 2, z), black)
		benchPiece("BenchFoot", Vector3.new(1.7, 0.2, 0.45), CFrame.new(0, 0.1, z), black)
	end
	for _, side in { -1, 1 } do
		benchPiece("RackUpright", Vector3.new(0.3, 4.6, 0.3), CFrame.new(side * 2.4, 2.3, 4.0), black)
		benchPiece("RackHook", Vector3.new(0.3, 0.3, 0.6), CFrame.new(side * 2.4, 4.4, 3.75), metal)
	end
	-- barbell: bar along his left-right axis, two plates and a collar on each end
	local bar = Instance.new("Model")
	bar.Name = "Barbell"
	bar.Parent = props.model
	props.bar = {}
	local function barPiece(name, size, offsetX, color, material)
		local p = propPart(bar, name, size, color, Enum.PartType.Cylinder, material)
		table.insert(props.bar, { part = p, x = offsetX })
	end
	barPiece("Bar", Vector3.new(8.4, 0.24, 0.24), 0, metal, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		barPiece("Plate", Vector3.new(0.32, 2.3, 2.3), side * 3.35, black)
		barPiece("Plate", Vector3.new(0.28, 1.8, 1.8), side * 3.68, Color3.fromRGB(40, 40, 46))
		barPiece("Collar", Vector3.new(0.18, 0.5, 0.5), side * 3.1, metal, Enum.Material.Metal)
	end
	props.origin = origin
	props.frame = frame
	return props
end

local function placeBar(props, center, spin)
	local right = props.frame.RightVector
	local base = CFrame.fromMatrix(center, right, Vector3.yAxis) * CFrame.Angles(spin or 0, 0, 0)
	for _, item in props.bar do
		item.part.CFrame = base * CFrame.new(item.x, 0, 0)
	end
end

local function setPropsTransparency(props, t)
	for _, p in props.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = t
		end
	end
end

-- Entrance pose and props at time t after SpawnAt.
local function entrance(model, r, t)
	local root = model.PrimaryPart
	local origin = model:GetAttribute("SpawnGround")
	if not root or typeof(origin) ~= "Vector3" then
		return Poses.blank()
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local frame = CFrame.lookAt(origin, origin + look)
	if not r.props and t < PROPS_GONE then
		r.props = buildProps(model, origin, frame)
	end
	local props = r.props

	-- bench rises out of the floor, sinks back once he is up and roaring
	if props then
		local rise = ease(t / BENCH_UP) - ease((t - ENTRANCE_END) / 0.6)
		for _, item in props.parts do
			item.part.CFrame = frame * CFrame.new(0, -5 * (1 - rise), 0) * item.cf
		end
		if t >= ENTRANCE_END then
			setPropsTransparency(props, ease((t - ENTRANCE_END) / 0.8))
		end
	end

	local pose
	if t < THROW_START then
		local press = if t < PRESS_START then 1 else 0.5 + 0.5 * math.cos(2 * math.pi * (t - PRESS_START) / PRESS_REP)
		pose = Poses.bench(press)
	elseif t < THROW_END then
		-- sits up and heaves the bar forward over his feet
		local k = ease((t - THROW_START) / (THROW_END - THROW_START))
		pose = Poses.bench(1)
		pose.Body = CFrame.Angles(math.rad(90 - 50 * k), 0, 0)
		local swing = math.rad(90 - 75 * k)
		pose.LeftShoulder = CFrame.Angles(swing, 0, 0)
		pose.RightShoulder = CFrame.Angles(swing, 0, 0)
	elseif t < HOP_END then
		-- hops forward off the bench and lands standing
		local k = ease((t - THROW_END) / (HOP_END - THROW_END))
		local arc = math.sin(k * math.pi) * 1.3
		pose = Poses.mix(Poses.bench(1), Poses.blank(), k)
		pose.Body = CFrame.new(0, arc, 0.9 * (1 - k)) * CFrame.Angles(math.rad(40 * (1 - k)), 0, 0)
		pose.LeftShoulder = CFrame.Angles(math.rad(15 * (1 - k)), 0, math.rad(-35) * math.sin(k * math.pi))
		pose.RightShoulder = CFrame.Angles(math.rad(15 * (1 - k)), 0, math.rad(35) * math.sin(k * math.pi))
	else
		-- ROAR: front double biceps, face to the sky, trembling
		local k = ease((t - HOP_END) / 0.2)
		local shake = if t >= ROAR_AT and t < ROAR_MOUTH_END then math.sin(t * 70) else 0
		pose = Poses.mix(Poses.blank(), Poses.roar(shake), k)
	end

	-- barbell: in his fists until the throw, then flies forward, lands and rolls a little
	if props then
		local f1, f2 = r.fists[-1], r.fists[1]
		if t < THROW_RELEASE and f1 and f2 then
			local mid = (f1.Position + f2.Position) / 2
			placeBar(props, mid)
			props.releasePos = mid
		elseif props.releasePos then
			local dt = t - THROW_RELEASE
			local v0 = look * 15 + Vector3.yAxis * 9
			local g = 45
			local restY = origin.Y + 1.15
			local pos = props.releasePos + v0 * dt - Vector3.yAxis * 0.5 * g * dt * dt
			local spin = -dt * 9
			if pos.Y <= restY or props.landed then
				if not props.landed then
					props.landed = { pos = Vector3.new(pos.X, restY, pos.Z), at = t, spin = spin }
				end
				local since = t - props.landed.at
				local roll = (1 - math.exp(-3 * since)) * 2.2
				pos = props.landed.pos + look * roll + Vector3.yAxis * math.abs(math.sin(since * 9)) * 0.5 * math.exp(-5 * since)
				spin = props.landed.spin - roll / 1.15
			end
			placeBar(props, pos, spin)
		end
	end

	-- roar sound and open mouth
	if t >= ROAR_AT and not r.roared and t < ROAR_AT + 1 then
		r.roared = true
		local s = Instance.new("Sound")
		s.Name = "UdinRoar"
		s.SoundId = ROAR_SOUND_ID
		s.Volume = ROAR_VOLUME
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = ROAR_HEAR_DISTANCE
		s.Parent = root
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		task.delay(6, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
	setMouth(r, t >= ROAR_AT and t < ROAR_MOUTH_END)
	return pose
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = workspace:GetServerTimeNow()
	for model, r in rigs do
		if not model:IsDescendantOf(workspace) then
			clearProps(r)
			rigs[model] = nil
			continue
		end
		r.time += dt
		local target, snap, rate = nil, false, 16
		local state = model:GetAttribute("UdinState") or "Idle"
		if model:GetAttribute("Spawning") and model:GetAttribute("SpawnKind") == "Bench" then
			target = entrance(model, r, now - (model:GetAttribute("SpawnAt") or now))
			snap = true
		else
			if r.props then
				-- entrance over: let the bench and bar finish sinking/fading, then remove them
				local t = now - (model:GetAttribute("SpawnAt") or now)
				if t >= PROPS_GONE then
					clearProps(r)
				else
					entrance(model, r, t)
				end
			end
			setMouth(r, false)
			local age = math.max(0, now - (model:GetAttribute("StateStartedAt") or 0))
			if state == "Dead" then
				target, rate = Poses.statue(), 12
			elseif state == "Punching" then
				target, snap = Poses.punch(model:GetAttribute("PunchSide") or 1, age), age > 0.05
			else
				local speed = model:GetAttribute("MotionSpeed") or 0
				local moving = state == "Seeking" and speed > 0.1
				r.blend += ((moving and 1 or 0) - r.blend) * math.min(1, dt * 10)
				r.phase += dt * math.max(speed, 0) * 0.75
				target = Poses.walk(r.phase, r.blend, r.time)
			end
		end
		r.pose = if snap then target else Poses.mix(r.pose, target, 1 - math.exp(-rate * dt))
		for name, motor in r.m do
			motor.Transform = r.pose[name]
		end
	end
end)
