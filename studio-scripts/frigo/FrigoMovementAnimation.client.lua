-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Visual poses run on each client. Navigation and bite damage run on the server.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local controllers, pending = {}, {}
local TAG = "FrigoAnimated"
local names = { "LeftHip", "RightHip", "LeftAnkle", "RightAnkle", "NeckSway", "HeadJoint", "Jaw" }
local function attach(model)
	if controllers[model] or pending[model] or not model:IsDescendantOf(workspace) then
		return
	end
	pending[model] = true
	task.spawn(function()
		local root = model:WaitForChild("HumanoidRootPart", 10)
		local joints = model:WaitForChild("FrigoJoints", 10)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local motors = {}
		if joints then
			for _, name in names do
				motors[name] = joints:WaitForChild(name, 5)
			end
		end
		pending[model] = nil
		if not root or not humanoid or not joints or not model:IsDescendantOf(workspace) then
			return
		end
		for _, name in names do
			if not motors[name] then
				return
			end
		end
		controllers[model] = {
			root = root,
			humanoid = humanoid,
			motors = motors,
			phase = 0,
			blend = 0,
			time = 0,
			state = "",
			scale = model:GetScale(),
		}
	end)
end
for _, model in CollectionService:GetTagged(TAG) do
	attach(model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
	local c = controllers[model]
	if c then
		for _, motor in c.motors do
			if motor.Parent then
				motor.Transform = CFrame.identity
			end
		end
	end
	controllers[model] = nil
	pending[model] = nil
end)
local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for model, c in controllers do
		if not model:IsDescendantOf(workspace) or not c.root.Parent then
			controllers[model] = nil
			continue
		end
		if c.humanoid.Health <= 0 or model:GetAttribute("Ragdolled") then
			for _, motor in c.motors do
				motor.Transform = CFrame.identity
			end
			model:SetAttribute("MotionState", "Dead")
			controllers[model] = nil
			continue
		end
		local velocity = c.root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if model:GetAttribute("WalkPreview") == true then
			speed = 6 * c.scale
		end
		local attackAge = workspace:GetServerTimeNow() - (model:GetAttribute("AttackStartedAt") or 0)
		local attacking = attackAge >= 0 and attackAge < 0.6
		local moving = speed > 0.25 and not attacking
		local target = moving and math.clamp(speed / (6 * c.scale), 0, 1) or 0
		c.blend += (target - c.blend) * (1 - math.exp(-12 * dt))
		if moving then
			c.phase = (c.phase + math.min(speed, 16) * dt * 2 * math.pi / (5.2 * c.scale)) % (2 * math.pi)
		end
		c.time += dt
		local function leg(phase, hip, ankle)
			local angle = math.sin(phase) * 0.55 * c.blend
			local lift = math.max(0, math.cos(phase)) * 0.60 * c.scale * c.blend
			hip.Transform = CFrame.new(0, lift, 0) * CFrame.Angles(angle, 0, 0)
			ankle.Transform = CFrame.Angles(-angle, 0, 0)
		end
		leg(c.phase, c.motors.LeftHip, c.motors.LeftAnkle)
		leg(c.phase + math.pi, c.motors.RightHip, c.motors.RightAnkle)
		-- The root/body joint stays fixed; only the legs, neck, head, and jaw animate.
		local yaw = math.sin(c.phase) * math.rad(7) * c.blend + math.sin(c.time * 1.1) * math.rad(0.5) * (1 - c.blend)
		local pitch = math.cos(c.phase) * math.rad(3) * c.blend
		local roll = math.cos(c.phase) * math.rad(3.5) * c.blend
		local biteNeck, biteHead, jaw, weight = 0, 0, 0, 0
		local bitePitch = model:GetAttribute("BitePitch") or -0.50
		if attacking then
			if attackAge < 0.12 then
				local t = ease(attackAge / 0.12)
				biteNeck = 0.15 * t
				biteHead = 0.08 * t
				jaw = -0.55 * t
				weight = t
			elseif attackAge < 0.26 then
				local t = ease((attackAge - 0.12) / 0.14)
				biteNeck = lerp(0.15, bitePitch, t)
				biteHead = lerp(0.08, -0.12, t)
				jaw = lerp(-0.55, -0.06, t)
				weight = 1
			else
				local t = ease((attackAge - 0.26) / 0.34)
				biteNeck = bitePitch * (1 - t)
				biteHead = -0.12 * (1 - t)
				jaw = -0.06 * (1 - t)
				weight = 1 - t
			end
		end
		c.motors.NeckSway.Transform =
			CFrame.Angles(pitch * (1 - weight) + biteNeck, yaw * (1 - weight), roll * (1 - weight))
		c.motors.HeadJoint.Transform = CFrame.Angles(biteHead, 0, 0)
		c.motors.Jaw.Transform = CFrame.Angles(jaw, 0, 0)
		local state = attacking and "Biting" or moving and "Walking" or "Idle"
		if c.state ~= state then
			c.state = state
			model:SetAttribute("MotionState", state)
		end
	end
end)
