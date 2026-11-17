-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- State-synchronised visual poses. Damage and navigation stay on the server.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
-- Claude (Nov 2026): the clock's centre never goes below this height above his root (his legs end ~0.6 above it).
local CLOCK_MIN_HEIGHT = 3.4
local rigs, pending = {}, {}
local names =
	{ "Body", "Neck", "BackHip", "FrontHip", "LeftEar", "RightEar", "Trunk1", "Trunk2", "Trunk3", "Trunk4", "Clock" }
local function attach(model)
	if rigs[model] or pending[model] or not model:IsDescendantOf(workspace) then
		return
	end
	pending[model] = true
	task.spawn(function()
		local j = model:WaitForChild("LiriliJoints", 10)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		local ready = j and root
		if j then
			for _, name in names do
				if not j:WaitForChild(name, 10) then
					ready = false
					break
				end
			end
		end
		pending[model] = nil
		if not ready or not model:IsDescendantOf(workspace) then
			return
		end
		local core = model:FindFirstChild("ClockCore")
		local lock = model:GetAttribute("LockAt") or 0
		local fallback
		if core then
			fallback = Instance.new("Sound")
			fallback.Name = "LocalAlarmFallback"
			fallback.SoundId = "rbxasset://sounds/volume_slider.ogg"
			fallback.Volume = 0.7
			fallback.RollOffMinDistance = 12
			fallback.RollOffMaxDistance = 100
			fallback.Parent = core
		end
		rigs[model] = {
			j = j,
			root = root,
			phase = 0,
			blend = 0,
			time = 0,
			lastLock = lock > 0 and -1 or 0,
			lastStomp = 0,
			alarm = core and core:FindFirstChild("Alarm"),
			fallback = fallback,
			ringAt = -10,
		}
	end)
end
local function dust(position)
	local holder = Instance.new("Part")
	holder.Name = "LiriliDust"
	holder.Size = Vector3.one * 0.1
	holder.Anchored = true
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Position = position + Vector3.new(0, 0.2, 0)
	holder.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(187, 157, 107))
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(8, 13)
	emitter.SpreadAngle = Vector2.new(85, 85)
	emitter.Drag = 5
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = holder
	emitter:Emit(25)
	Debris:AddItem(holder, 1.2)
end
Tags:GetInstanceAddedSignal("LiriliAnimated"):Connect(function(m)
	task.defer(attach, m)
end)
workspace.DescendantAdded:Connect(function(m)
	if m:IsA("Model") and Tags:HasTag(m, "LiriliAnimated") then
		task.defer(attach, m)
	end
end)
for _, m in Tags:GetTagged("LiriliAnimated") do
	attach(m)
end
RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for model, r in pairs(rigs) do
		if not model:IsDescendantOf(workspace) or not r.root.Parent then
			rigs[model] = nil
			continue
		end
		local j = r.j
		local state = model:GetAttribute("LiriliState") or "Idle"
		local now = workspace:GetServerTimeNow()
		local age = math.max(0, now - (model:GetAttribute("StateStartedAt") or 0))
		r.time += dt
		if state == "Dead" or model:GetAttribute("Ragdolled") then
			for _, m in j:GetChildren() do
				if m:IsA("Motor6D") then
					m.Transform = CFrame.identity
				end
			end
			if r.alarm then
				r.alarm:Stop()
			end
			if r.fallback then
				r.fallback:Stop()
			end
			-- Keep the clock beside the corpse, upright and just above the ground.
			local groundY = model:GetAttribute("DeathGroundY") or r.root.Position.Y - 2.6
			local point = Vector3.new(r.root.Position.X + 5, groundY + 1.15, r.root.Position.Z)
			-- Claude: LiriliDeath removes the Clock joint (the clock falls loose), so only pose it if it's still there
			local clockJoint = j:FindFirstChild("Clock")
			if clockJoint then
				clockJoint.Transform = r.root.CFrame:ToObjectSpace(CFrame.new(point))
			end
			continue
		end
		local lock = model:GetAttribute("LockAt") or 0
		if lock ~= r.lastLock and lock > 0 then
			r.lastLock = lock
			if now - lock < 2.5 then
				r.ringAt = r.time
				local sound = (r.alarm and r.alarm.IsLoaded) and r.alarm or r.fallback
				if sound then
					local function pulse()
						if r.lastLock ~= lock or not sound.Parent or model:GetAttribute("Ragdolled") then
							return
						end
						sound.TimePosition = 0
						sound:Play()
					end
					pulse()
					task.delay(0.30, pulse)
					task.delay(0.60, pulse)
					task.delay(1.05, function()
						if r.lastLock == lock and sound.Parent then
							sound:Stop()
						end
					end)
				end
				model:SetAttribute("ClientAlarmCount", (model:GetAttribute("ClientAlarmCount") or 0) + 1)
			end
		end
		local moving = state == "Seeking" and (model:GetAttribute("MotionSpeed") or 0) > 0.1
		r.blend += ((moving and 1 or 0) - r.blend) * math.min(1, dt * 9)
		r.phase += dt * (model:GetAttribute("MotionSpeed") or 0) * 0.85
		j.Body.Transform = CFrame.identity
		for i, name in { "BackHip", "FrontHip" } do
			local phase = r.phase + (i == 2 and math.pi or 0)
			-- Translating the thick leg lifts the sandal as a unit and keeps the sole level.
			j[name].Transform =
				CFrame.new(0, math.max(0, math.sin(phase)) * 0.70 * r.blend, math.cos(phase) * 0.65 * r.blend)
		end
		local wind = state == "WindUp" and math.clamp(age / 0.40, 0, 1)
			or state == "Stomp" and math.max(0, 1 - age / 0.10)
			or 0
		if wind > 0 then
			j.BackHip.Transform = CFrame.identity
			j.FrontHip.Transform = CFrame.new(0, 2.1 * wind, -1.2 * wind)
		end
		j.Neck.Transform = CFrame.Angles(math.sin(r.phase) * 0.035 * r.blend, math.sin(r.time * 1.1) * 0.035, 0)
		local flop = math.sin(r.phase) * 0.12 * r.blend + math.sin(r.time * 1.7) * 0.025
		if state == "Stomp" then
			flop += math.max(0, 1 - age / 0.3) * 0.25
		end
		j.LeftEar.Transform = CFrame.Angles(0, -flop, -flop * 0.3)
		j.RightEar.Transform = CFrame.Angles(0, flop, flop * 0.3)
		for i = 1, 4 do
			j["Trunk" .. i].Transform = CFrame.Angles(
				math.sin(r.time * 1.4 + i * 0.45) * 0.035,
				0,
				math.sin(r.time * 1.1 + i * 0.5) * 0.055 + wind * 0.035
			)
		end
		-- Claude (Nov 2026, user request): the clock circles him both ways (it slows, turns round and speeds up
		-- again) on a slowly tilting path that dips and rises, but never down by his legs, and its face always
		-- turns toward the player he is targeting (LockTargetId; the nearest player until he has locked on).
		r.theta = (r.theta or 0) + dt * (0.85 * math.cos(r.time * 0.45) + 0.35 * math.sin(r.time * 1.1))
		local theta = r.theta
		local radius = model:GetAttribute("ClockOrbitRadius") or 7.8
		local lockAge = r.time - r.ringAt
		local shake = math.clamp(1 - lockAge / 1.10, 0, 1)
		local wobble = math.sin(lockAge * 52) * shake
		local tiltAxis = Vector3.new(math.cos(r.time * 0.31), 0, math.sin(r.time * 0.31))
		local orbit = CFrame.fromAxisAngle(tiltAxis, 0.55 * math.sin(r.time * 0.37))
			* Vector3.new(math.cos(theta) * radius, 0, math.sin(theta) * radius)
		local height = 3.2 * model:GetScale() + 2.6 + orbit.Y + 1.4 * math.sin(2 * theta + r.time * 0.4) + math.sin(r.time * 2) * 0.25
		height = CLOCK_MIN_HEIGHT + math.log(1 + math.exp(1.5 * (height - CLOCK_MIN_HEIGHT))) / 1.5 -- soft floor
		local clockAt = r.root.CFrame * Vector3.new(orbit.X + wobble * 0.30, height, orbit.Z)
		local targetAt
		local lockedId = model:GetAttribute("LockTargetId")
		local locked = lockedId and lockedId ~= 0 and Players:GetPlayerByUserId(lockedId)
		local lockedRoot = locked and locked.Character and locked.Character:FindFirstChild("HumanoidRootPart")
		if lockedRoot then
			targetAt = lockedRoot.Position
		else
			local best
			for _, p in Players:GetPlayers() do
				local pr = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if pr and (not best or (pr.Position - r.root.Position).Magnitude < (best - r.root.Position).Magnitude) then
					best = pr.Position
				end
			end
			targetAt = best or (clockAt + r.root.CFrame.LookVector)
		end
		local facing = targetAt - clockAt
		if facing.Magnitude < 0.1 then
			facing = r.root.CFrame.LookVector
		end
		-- the clock face points along ClockCore's +X, hence the quarter turn
		local clockFrame = CFrame.lookAt(clockAt, clockAt + facing) * CFrame.Angles(0, math.pi / 2, 0)
			* CFrame.Angles(math.sin(lockAge * 64) * 0.4 * shake, 0, wobble * 0.2)
		j.Clock.Transform = (r.root.CFrame * j.Clock.C0):Inverse() * clockFrame * j.Clock.C1
		if state == "Stomp" then
			local started = model:GetAttribute("StateStartedAt")
			if started ~= r.lastStomp then
				r.lastStomp = started
				local centre = model:GetAttribute("StompCenter")
				if centre then
					dust(centre)
				end
			end
		end
	end
end)
