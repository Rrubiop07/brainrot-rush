-- Crocodilo poses on each client, added by Claude (Nov 2026). Driven by the server's attributes
-- (CrocState, StateStartedAt, MotionSpeed, Spawning/SpawnAt) so every player sees the same walk, bite,
-- DJ dance and pot entrance. Only Motor6D transforms change; the server-side position never moves here.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "CrocodiloAnimated"
local NAMES = { "Body", "Neck", "Jaw", "LeftShoulder", "RightShoulder", "LeftHip", "RightHip", "Tail" }

-- Pot entrance timing (seconds after SpawnAt); must match EnemySpawnPresentation / EnemySpawnEffects.
local POT_REVEAL = 1.35 -- he becomes visible inside the leaves
local POT_RISE_END = 1.65 -- standing on top of the plant
local POT_DANCE_END = 2.85 -- hops off
local POT_JUMP_END = 3.3 -- lands and the server lets him chase
local POT_TOP = 4.5 -- how high the plant top is above the ground

-- Claude: dance music, the user's own Crocodilo dance clip with the two flagged words replaced by the clip's
-- own beat (uploaded to their account as "Dance Beat 3", approved Nov 2026). Earlier sounds: 101979028392523
-- (same clip, words silenced) and 121130777944234 (Ananasino TTS beat).
-- Plays from Crocodilo while he dances (normal dance stops and the dance on top of the pot), 3D so it fades
-- with distance. At most MAX_DANCE_SOUNDS play at once per player so a big wave doesn't get noisy.
local DANCE_SOUND_ID = "rbxassetid://94259079021761"
local DANCE_SOUND_START = 0 -- seconds into the sound to start from
local DANCE_SOUND_VOLUME = 0.6
local DANCE_HEAR_DISTANCE = 90
local MAX_DANCE_SOUNDS = 3
local playingSounds = 0

local function stopMusic(r)
	if r.sound and r.musicOn then
		r.sound:Stop()
		playingSounds = math.max(0, playingSounds - 1)
	end
	r.musicOn = false
end

local rigs, pending = {}, {}

local function attach(model)
	if rigs[model] or pending[model] or not model:IsDescendantOf(workspace) then
		return
	end
	pending[model] = true
	task.spawn(function()
		local joints = model:WaitForChild("CrocJoints", 10)
		local ok = joints ~= nil
		local motors = {}
		if joints then
			for _, name in NAMES do
				motors[name] = joints:WaitForChild(name, 10)
				if not motors[name] then
					ok = false
				end
			end
		end
		pending[model] = nil
		if ok and model:IsDescendantOf(workspace) then
			local sound = Instance.new("Sound")
			sound.Name = "CrocodiloDanceMusic"
			sound.SoundId = DANCE_SOUND_ID
			sound.Volume = DANCE_SOUND_VOLUME
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 12
			sound.RollOffMaxDistance = DANCE_HEAR_DISTANCE
			sound.Parent = model:FindFirstChild("Torso") or model.PrimaryPart
			rigs[model] = { m = motors, phase = 0, blend = 0, time = 0, sound = sound, musicOn = false }
		end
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
Tags:GetInstanceRemovedSignal(TAG):Connect(function(model)
	local r = rigs[model]
	if r then
		stopMusic(r)
		for _, motor in r.m do
			if motor.Parent then
				motor.Transform = CFrame.identity
			end
		end
	end
	rigs[model] = nil
end)

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The DJ dance: 6 steps right, left, right, left, right, left; body sways, arms straight out.
local function dancePose(pose, age, seconds, time)
	local stepTime = seconds / 6
	local step = math.min(5, math.floor(age / stepTime))
	local within = math.clamp((age - step * stepTime) / stepTime, 0, 1)
	local side = if step % 2 == 0 then 1 else -1
	local bounce = math.sin(within * math.pi)
	local inArms = ease(age / 0.15) * (1 - ease((age - seconds + 0.15) / 0.15))
	pose.body = CFrame.new(0, bounce * 0.25, 0) * CFrame.Angles(0, side * 0.12 * bounce, -side * 0.22 * bounce)
	pose.neck = CFrame.Angles(0.12 * bounce, 0, side * 0.15 * bounce)
	-- arms forward and level (+X rotation points them toward -Z, his front), little scratch wiggle
	local scratch = math.sin(time * 18) * 0.12
	pose.lArm = CFrame.Angles(math.rad(85) * inArms, 0, (0.15 + scratch) * inArms)
	pose.rArm = CFrame.Angles(math.rad(85) * inArms, 0, (-0.15 - scratch) * inArms)
	local lift = bounce * 0.55
	if side > 0 then
		pose.rHip = CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, -0.25 * bounce)
	else
		pose.lHip = CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, 0.25 * bounce)
	end
	pose.tail = CFrame.Angles(0, -side * 0.5 * bounce, 0)
	pose.jaw = CFrame.Angles(-0.12 * bounce, 0, 0)
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = workspace:GetServerTimeNow()
	for model, r in rigs do
		if not model:IsDescendantOf(workspace) or model:GetAttribute("Ragdolled") then
			stopMusic(r)
			rigs[model] = nil
			continue
		end
		local m = r.m
		r.time += dt
		local pose = {
			body = CFrame.identity,
			neck = CFrame.identity,
			jaw = CFrame.identity,
			tail = CFrame.identity,
			lArm = CFrame.identity,
			rArm = CFrame.identity,
			lHip = CFrame.identity,
			rHip = CFrame.identity,
		}
		local lift = 0

		if model:GetAttribute("Spawning") and model:GetAttribute("SpawnKind") == "Pot" then
			-- Pot entrance: rise out of the leaves, DJ dance on top of the plant, hop down.
			local t = now - (model:GetAttribute("SpawnAt") or now)
			if t < POT_RISE_END then
				lift = 1.5 + (POT_TOP - 1.5) * ease((t - POT_REVEAL) / (POT_RISE_END - POT_REVEAL))
			elseif t < POT_DANCE_END then
				lift = POT_TOP
				dancePose(pose, t - POT_RISE_END, POT_DANCE_END - POT_RISE_END, r.time)
			else
				local j = math.clamp((t - POT_DANCE_END) / (POT_JUMP_END - POT_DANCE_END), 0, 1)
				lift = POT_TOP * (1 - j) + math.sin(j * math.pi) * 1.6
				pose.lArm = CFrame.Angles(math.rad(40), 0, 0.5)
				pose.rArm = CFrame.Angles(math.rad(40), 0, -0.5)
				pose.lHip = CFrame.Angles(0.5 * math.sin(j * math.pi), 0, 0)
				pose.rHip = CFrame.Angles(0.5 * math.sin(j * math.pi), 0, 0)
			end
		else
			local state = model:GetAttribute("CrocState") or "Idle"
			local age = math.max(0, now - (model:GetAttribute("StateStartedAt") or 0))
			local speed = model:GetAttribute("MotionSpeed") or 0
			local moving = state == "Seeking" and speed > 0.1
			r.blend += ((moving and 1 or 0) - r.blend) * math.min(1, dt * 10)
			r.phase += dt * math.max(speed, 0) * 0.9
			if state == "Dancing" then
				dancePose(pose, age, model:GetAttribute("DanceSeconds") or 2.4, r.time)
			elseif state == "Biting" then
				local t = age / 0.55
				local open = if t < 0.35 then ease(t / 0.35) else 1 - ease((t - 0.35) / 0.3)
				pose.jaw = CFrame.Angles(-0.55 * open, 0, 0)
				pose.neck = CFrame.Angles(-0.25 * open, 0, 0)
				pose.body = CFrame.Angles(-0.12 * open, 0, 0)
				pose.lArm = CFrame.Angles(0.6 * open, 0, 0)
				pose.rArm = CFrame.Angles(0.6 * open, 0, 0)
			else
				-- Walk / run cycle, plus a lazy idle sway.
				local b = r.blend
				local swing = math.sin(r.phase) * 0.7 * b
				pose.lHip = CFrame.new(0, math.max(0, math.cos(r.phase)) * 0.35 * b, 0) * CFrame.Angles(swing, 0, 0)
				pose.rHip = CFrame.new(0, math.max(0, -math.cos(r.phase)) * 0.35 * b, 0) * CFrame.Angles(-swing, 0, 0)
				pose.lArm = CFrame.Angles(-swing * 0.8, 0, 0)
				pose.rArm = CFrame.Angles(swing * 0.8, 0, 0)
				pose.body = CFrame.new(0, math.abs(math.sin(r.phase)) * 0.18 * b, 0)
					* CFrame.Angles(-0.12 * b, math.sin(r.phase) * 0.08 * b, 0)
				pose.neck = CFrame.Angles(0.1 * b, math.sin(r.time * 1.3) * 0.08 * (1 - b), 0)
				pose.tail = CFrame.Angles(0, math.sin(r.phase * 0.5 + r.time) * 0.35, 0)
			end
		end

		-- Claude: dance music on while dancing (on the pot, or a normal dance stop), off otherwise.
		local dancing
		if model:GetAttribute("Spawning") and model:GetAttribute("SpawnKind") == "Pot" then
			local t = now - (model:GetAttribute("SpawnAt") or now)
			dancing = t >= POT_RISE_END and t < POT_JUMP_END
		else
			dancing = model:GetAttribute("CrocState") == "Dancing"
		end
		if dancing and not r.musicOn and r.sound then
			local camera = workspace.CurrentCamera
			local near = camera and r.sound.Parent
				and (camera.CFrame.Position - r.sound.Parent.Position).Magnitude < DANCE_HEAR_DISTANCE
			if near and playingSounds < MAX_DANCE_SOUNDS then
				r.sound.TimePosition = DANCE_SOUND_START
				r.sound:Play()
				r.musicOn = true
				playingSounds += 1
			end
		elseif not dancing and r.musicOn then
			stopMusic(r)
		end

		m.Body.Transform = CFrame.new(0, lift, 0) * pose.body
		m.Neck.Transform = pose.neck
		m.Jaw.Transform = pose.jaw
		m.Tail.Transform = pose.tail
		m.LeftShoulder.Transform = pose.lArm
		m.RightShoulder.Transform = pose.rArm
		m.LeftHip.Transform = pose.lHip
		m.RightHip.Transform = pose.rHip
	end
end)
