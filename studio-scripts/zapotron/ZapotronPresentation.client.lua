-- Zapotron presentation (charge sound / glow and the beam), with additions by Claude (Nov 2026, user request):
--   * the two claws at the front spin around the barrel: slowly while held, faster and faster as it charges,
--     with a kick after each shot
--   * a blue energy orb grows between the claws while charging and bursts when it fires
--   * the beam leaves glowing scorched holes where it goes in and out of walls (sent by ZapotronService);
--     they are visual only and fade after a few seconds, so the map itself is never broken
-- Runs on every client for every Zapotron, so everyone sees the same thing. Nothing here touches damage.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local active = {}

local BLUE = Color3.fromRGB(65, 190, 255)
local GLOW = Color3.fromRGB(90, 210, 255)
local IDLE_SPIN = 1.4 -- radians per second while held
local CHARGE_SPIN = 20 -- extra radians per second as it charges
local FULL_SPIN = 22 -- Claude (user request): a big extra jump once it is fully charged
local FIRE_KICK = 30

-- Claude: claws are joined to the Handle with Welds tagged ZapClaw (see ZapotronService.PrepareClaws);
-- spinning them is just turning each weld around the barrel axis.
local function findClaws(tool, handle)
	local claws, sumZ, n = {}, 0, 0
	for _, weld in tool:GetDescendants() do
		if weld:IsA("Weld") and weld:GetAttribute("ZapClaw") and weld.Part0 == handle then
			table.insert(claws, { weld = weld, base = weld:GetAttribute("BaseC0") or weld.C0 })
			sumZ += weld.C0.Position.Z
			n += 1
		end
	end
	local tip = tool:FindFirstChild("DomeTip")
	local axis = if tip then handle.CFrame:PointToObjectSpace(tip.Position) else Vector3.new(0, 0.432, 0)
	local pivot = CFrame.new(axis.X, axis.Y, if n > 0 then sumZ / n else -3.9)
	return claws, pivot
end

local function watch(tool)
	if not tool:IsA("Tool") or tool:GetAttribute("WeaponId") ~= "Zapotron" or active[tool] then
		return
	end
	active[tool] = { angle = 0, speed = 0 }
end
workspace.DescendantAdded:Connect(watch)
for _, object in workspace:GetDescendants() do
	watch(object)
end

local function effectPart(name, shape, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = material or Enum.Material.Neon
	p.Color = color
	return p
end

local function clearOrb(state)
	if state.orb then
		state.orb:Destroy()
		state.core:Destroy()
		state.orb, state.core = nil, nil
	end
end
local function clear(state)
	if state.sound then
		state.sound:Destroy()
		state.sound = nil
	end
	if state.glow then
		state.glow:Destroy()
		state.glow = nil
	end
	clearOrb(state)
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for tool, state in active do
		if not tool:IsDescendantOf(workspace) then
			clear(state)
			active[tool] = nil
			continue
		end
		local humanoid = tool.Parent:FindFirstChildOfClass("Humanoid")
		local handle = tool:FindFirstChild("Handle")
		local muzzle = handle and handle:FindFirstChild("Muzzle")
		local charging = tool:GetAttribute("Charging") and humanoid and humanoid.Health > 0 and muzzle
		local ratio = 0
		if charging then
			ratio = math.clamp((workspace:GetServerTimeNow() - (tool:GetAttribute("ChargeStartedAt") or workspace:GetServerTimeNow())) / 2, 0, 1)
			if not state.sound then
				state.sound = handle.ChargeSound:Clone()
				state.sound.Name = "ZapotronChargePlayback"
				state.sound.Looped = true
				state.sound.Parent = handle
				state.sound:Play()
				state.glow = Instance.new("PointLight")
				state.glow.Color = GLOW
				state.glow.Range = 7
				state.glow.Parent = muzzle
			end
			state.sound.PlaybackSpeed = 0.7 + ratio * 0.65
			state.glow.Brightness = 0.3 + ratio * 2.7
		else
			if state.sound then
				state.sound:Destroy()
				state.sound = nil
			end
			if state.glow then
				state.glow:Destroy()
				state.glow = nil
			end
		end

		if not handle then
			continue
		end
		-- Claude: spinning claws
		if not state.claws then
			state.claws, state.pivot = findClaws(tool, handle)
		end
		local held = humanoid ~= nil and humanoid.Health > 0
		local target = if charging then IDLE_SPIN + CHARGE_SPIN * ratio + (if ratio >= 1 then FULL_SPIN else 0) elseif held then IDLE_SPIN else 0
		state.speed += (target - state.speed) * math.min(1, dt * 4)
		state.angle = (state.angle + state.speed * dt) % (math.pi * 2)
		local turn = state.pivot * CFrame.Angles(0, 0, state.angle) * state.pivot:Inverse()
		for _, claw in state.claws do
			if claw.weld.Parent then
				claw.weld.C0 = turn * claw.base
			end
		end

		-- Claude: blue energy orb between the claws, growing with the charge
		if charging then
			if not state.orb then
				state.orb = effectPart("ZapotronOrb", Enum.PartType.Ball, BLUE)
				state.orb.Transparency = 0.35
				state.orb.Parent = workspace
				state.core = effectPart("ZapotronOrbCore", Enum.PartType.Ball, Color3.new(1, 1, 1))
				state.core.Parent = workspace
			end
			local pulse = 1 + 0.08 * math.sin(os.clock() * (10 + ratio * 25))
			local size = (0.14 + 0.5 * ratio) * pulse
			local at = handle.CFrame * state.pivot
			state.orb.Size = Vector3.one * size
			state.orb.CFrame = at
			state.core.Size = Vector3.one * size * 0.5
			state.core.CFrame = at
		else
			clearOrb(state)
		end
	end
end)

-- Claude: glowing scorched holes where the beam went through a wall
local holesFolder = Instance.new("Folder")
holesFolder.Name = "ZapotronHoles"
holesFolder.Parent = workspace
local MAX_HOLES = 40
local holes = {}
local function disc(name, diameter, colour, material, transparency)
	local p = effectPart(name, Enum.PartType.Cylinder, colour, material)
	p.Size = Vector3.new(0.05, diameter, diameter)
	p.Transparency = transparency
	return p
end
local function makeHole(position, normal, ratio, wallColor, maxDiameter)
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" or normal.Magnitude < 0.5 then
		return
	end
	local n = normal.Unit
	local up = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local side = n:Cross(up).Unit
	local face = CFrame.fromMatrix(position, n, side) -- cylinder axis (X) along the wall's normal
	-- Claude: sized to fit the face it is on (the server sends how big that face is)
	local room = if type(maxDiameter) == "number" then maxDiameter else 4
	local d = math.min(1.5 + ratio * 1.5, room * 0.6)
	local group = Instance.new("Model")
	group.Name = "Hole"
	local scorch = disc("Scorch", math.min(d * 1.7, room), (typeof(wallColor) == "Color3" and wallColor or Color3.new(0.3, 0.3, 0.3)):Lerp(Color3.new(0.05, 0.04, 0.04), 0.8), Enum.Material.SmoothPlastic, 0.15)
	scorch.CFrame = face + n * 0.02
	scorch.Parent = group
	local glow = disc("Glow", d * 1.25, GLOW, Enum.Material.Neon, 0)
	glow.CFrame = face + n * 0.03
	glow.Parent = group
	local hole = disc("Hole", d, Color3.fromRGB(6, 6, 10), Enum.Material.SmoothPlastic, 0)
	hole.CFrame = face + n * 0.04
	hole.Parent = group
	group.Parent = holesFolder
	table.insert(holes, group)
	if #holes > MAX_HOLES then
		table.remove(holes, 1):Destroy()
	end
	-- the hot blue rim cools to an ember orange, then everything fades away
	TweenService:Create(glow, TweenInfo.new(1.4), { Color = Color3.fromRGB(255, 120, 40), Transparency = 0.35 }):Play()
	task.delay(7, function()
		local fade = TweenInfo.new(1.5)
		for _, p in group:GetChildren() do
			TweenService:Create(p, fade, { Transparency = 1 }):Play()
		end
		task.delay(1.6, function()
			local i = table.find(holes, group)
			if i then
				table.remove(holes, i)
			end
			group:Destroy()
		end)
	end)
end

RS:WaitForChild("ZapotronEffects").OnClientEvent:Connect(function(tool, origin, endpoint, ratio, wallHoles)
	local state = active[tool]
	if state then
		-- Claude: orb bursts outward and the claws kick
		if state.orb then
			local burst = state.orb
			state.orb = nil
			state.core:Destroy()
			state.core = nil
			TweenService:Create(burst, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = burst.Size * 3, Transparency = 1 }):Play()
			Debris:AddItem(burst, 0.2)
		end
		state.speed = math.max(state.speed, FIRE_KICK)
		if state.sound then
			state.sound:Destroy()
			state.sound = nil
		end
		if state.glow then
			state.glow:Destroy()
			state.glow = nil
		end
	end
	local distance = (endpoint - origin).Magnitude
	if distance < 0.01 then
		return
	end
	-- Claude (Nov 17, user: "make it a little bigger"): beam about 50% thicker (was 0.08+0.12r core, 0.2+0.5r glow)
	for _, layer in { { 0.12 + ratio * 0.18, Color3.new(1, 1, 1), 0 }, { 0.3 + ratio * 0.75, BLUE, 0.45 } } do
		local beam = effectPart("ZapotronBeam", Enum.PartType.Block, layer[2])
		beam.Transparency = layer[3]
		beam.Size = Vector3.new(layer[1], layer[1], distance)
		beam.CFrame = CFrame.lookAt((origin + endpoint) / 2, endpoint)
		beam.Parent = workspace
		TweenService:Create(beam, TweenInfo.new(0.18 + ratio * 0.12), { Transparency = 1 }):Play()
		Debris:AddItem(beam, 0.35)
	end
	if type(wallHoles) == "table" then
		for _, h in wallHoles do
			if type(h) == "table" then
				makeHole(h[1], h[2], ratio, h[3], h[4])
			end
		end
	end
end)
