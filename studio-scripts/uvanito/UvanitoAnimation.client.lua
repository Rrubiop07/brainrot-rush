-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Procedural client poses, synchronized by the server's state timestamp.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local rigs, pending = {}, {}
local function attach(model)
	if rigs[model] or pending[model] or not model:IsDescendantOf(workspace) then
		return
	end
	pending[model] = true
	task.spawn(function()
		local joints = model:WaitForChild("UvanitoJoints", 10)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		local ready = joints and root
		if joints then
			for _, name in ipairs({ "Body", "Neck", "FrontLeft", "FrontRight", "BackLeft", "BackRight" }) do
				if not joints:WaitForChild(name, 10) then
					ready = false
					break
				end
			end
		end
		pending[model] = nil
		if ready and model:IsDescendantOf(workspace) then
			rigs[model] = { joints = joints, root = root, phase = 0, blend = 0 }
		end
	end)
end
Tags:GetInstanceAddedSignal("UvanitoAnimated"):Connect(function(model)
	task.defer(attach, model)
end)
workspace.DescendantAdded:Connect(function(inst)
	if inst:IsA("Model") and Tags:HasTag(inst, "UvanitoAnimated") then
		task.defer(attach, inst)
	end
end)
for _, model in ipairs(Tags:GetTagged("UvanitoAnimated")) do
	attach(model)
end
Tags:GetInstanceRemovedSignal("UvanitoAnimated"):Connect(function(model)
	local c = rigs[model]
	if c then
		for _, m in c.joints:GetChildren() do
			if m:IsA("Motor6D") then
				m.Transform = CFrame.identity
			end
		end
	end
	rigs[model] = nil
end)
RunService.PreSimulation:Connect(function(dt)
	for model, c in pairs(rigs) do
		if not model:IsDescendantOf(workspace) or not c.root.Parent then
			rigs[model] = nil
			continue
		end
		if model:GetAttribute("Ragdolled") then
			for _, motor in c.joints:GetChildren() do
				if motor:IsA("Motor6D") then
					motor.Transform = CFrame.identity
				end
			end
			rigs[model] = nil
			continue
		end
		if model:GetAttribute("Spawning") then
			local t = math.clamp((workspace:GetServerTimeNow() - (model:GetAttribute("SpawnAt") or 0) - 1) / 0.65, 0, 1)
			local hop = math.sin(t * math.pi)
			c.joints.Body.Transform = CFrame.new(0, hop * 2.3, 0) * CFrame.Angles(-0.09 * hop, 0, 0)
			c.joints.Neck.Transform = CFrame.Angles(0.13 * hop, 0, 0)
			for _, name in { "FrontLeft", "FrontRight", "BackLeft", "BackRight" } do
				c.joints[name].Transform = CFrame.Angles((name:sub(1, 5) == "Front" and -0.45 or 0.35) * hop, 0, 0)
			end
			continue
		end
		local j = c.joints
		local state = model:GetAttribute("UvanitoState") or "Idle"
		local age = math.max(0, workspace:GetServerTimeNow() - (model:GetAttribute("StateStartedAt") or 0))
		local moving = state == "Charging" or state == "Seeking" and (model:GetAttribute("MotionSpeed") or 0) > 0
		c.blend += ((moving and 1 or 0) - c.blend) * math.min(1, dt * 14)
		c.phase += dt * (state == "Charging" and 20 or 10)
		for i, name in ipairs({ "FrontLeft", "FrontRight", "BackLeft", "BackRight" }) do
			local motor = j:FindFirstChild(name)
			if motor then
				local phase = c.phase + ((i == 1 or i == 4) and 0 or math.pi)
				local swing = math.sin(phase) * (state == "Charging" and 0.8 or 0.46) * c.blend
				motor.Transform = CFrame.new(0, math.max(0, math.cos(phase)) * 0.22 * c.blend, 0)
					* CFrame.Angles(swing, 0, 0)
			end
		end
		local body, neck = CFrame.identity, CFrame.identity
		if state == "Alert" then
			-- Small crouch, delighted hop, then lower the head before launch.
			if age < 0.12 then
				body = CFrame.new(0, -0.18 * math.sin(age / 0.12 * math.pi / 2), 0)
			elseif age < 0.53 then
				local t = (age - 0.12) / 0.41
				body = CFrame.new(0, math.sin(t * math.pi) * 1.05, 0)
				neck = CFrame.Angles(0.16 * math.sin(t * math.pi), 0, 0)
				for _, name in ipairs({ "FrontLeft", "FrontRight", "BackLeft", "BackRight" }) do
					j[name].Transform = CFrame.Angles(-0.24 * math.sin(t * math.pi), 0, 0)
				end
			else
				neck = CFrame.Angles(-0.38 * math.clamp((age - 0.53) / 0.15, 0, 1), 0, 0)
			end
		elseif state == "Vaulting" then
			local t = math.clamp(age / (model:GetAttribute("VaultSeconds") or 1), 0, 1)
			local tuck = math.sin(t * math.pi)
			neck = CFrame.Angles(-0.16 * tuck, 0, 0)
			for _, name in { "FrontLeft", "FrontRight", "BackLeft", "BackRight" } do
				local front = name:sub(1, 5) == "Front"
				j[name].Transform = CFrame.new(0, 0.36 * tuck, 0) * CFrame.Angles(
					(front and -0.55 or 0.45) * tuck,
					0,
					0
				)
			end
		elseif state == "Charging" then
			body = CFrame.new(0, math.abs(math.sin(c.phase)) * 0.1, 0) * CFrame.Angles(-0.045, 0, 0)
			neck = CFrame.Angles(-0.38, 0, 0)
		elseif state == "Stunned" then
			local envelope = math.clamp(1 - age, 0, 1)
			body = CFrame.Angles(math.sin(math.min(age / 0.22, 1) * math.pi) * 0.1, 0, 0)
			neck = CFrame.Angles(0.13, math.sin(age * 34) * 0.38 * envelope, math.sin(age * 24) * 0.1 * envelope)
		elseif state == "Recovering" then
			neck = CFrame.Angles(-0.18 * (1 - math.min(age / 0.65, 1)), 0, 0)
		elseif state == "Dead" then
			body = CFrame.new(0, -0.85 * math.min(age / 0.3, 1), 0) * CFrame.Angles(0, 0, math.min(age / 0.3, 1) * 1.2)
			neck = CFrame.Angles(-0.25, 0, 0.1)
		else
			neck = CFrame.Angles(math.sin(c.phase * 0.5) * 0.035 * c.blend, math.sin(c.phase * 0.5) * 0.06 * c.blend, 0)
		end
		j.Body.Transform = body
		j.Neck.Transform = neck
	end
end)
