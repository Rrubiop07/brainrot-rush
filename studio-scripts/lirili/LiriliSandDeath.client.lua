-- Lirili Larila turns to sand when he dies, added by Claude (Nov 2026, user request: "like Infinity War
-- after Thanos snapped his fingers, and the sand goes upwards").
-- Runs on each client next to Carlos's death (LiriliDeath, the side fall, untouched). From the moment he
-- dies, his body crumbles piece by piece, sweeping from his head back across his body; every piece that
-- crumbles disappears and lets go a puff of sand plus a few blocky grains that drift up and away on the wind
-- and fade. Timed from the server's StateStartedAt, so everyone sees the same crumble. Visual only.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "LiriliAnimated"
local START = 0.35 -- seconds after death the first piece crumbles
local SWEEP = 2.4 -- seconds for the crumble to cross his whole body
local GRAINS_MAX = 160 -- blocky grains in flight at once (the puffs are particles and much cheaper)
local WIND = Vector3.new(3, 9, 1.5) -- the sand drifts up and a little sideways
local SAND = { Color3.fromRGB(214, 182, 126), Color3.fromRGB(196, 160, 104), Color3.fromRGB(176, 140, 90) }
local WHOOSH_ID = "rbxassetid://9119462099" -- "Spiraling Wind Data Tunnel Travelling 1 (SFX)", Pro Sound Effects

local folder = Instance.new("Folder")
folder.Name = "LiriliSandDeath"
folder.Parent = workspace

-- One invisible emitter part; each crumbling piece moves the attachment to itself and emits a puff.
local emitterPart = Instance.new("Part")
emitterPart.Name = "SandEmitter"
emitterPart.Anchored = true
emitterPart.CanCollide = false
emitterPart.CanQuery = false
emitterPart.CanTouch = false
emitterPart.Transparency = 1
emitterPart.Size = Vector3.one * 0.2
emitterPart.CFrame = CFrame.new(0, -500, 0)
emitterPart.Parent = folder
local emitAt = Instance.new("Attachment")
emitAt.Parent = emitterPart
local function emitter(texture, size, life, speed, transparency)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(SAND[1], SAND[3])
	e.Size = size
	e.Lifetime = life
	e.Speed = speed
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = WIND
	e.Drag = 0.8
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Transparency = transparency
	e.LightInfluence = 0.6
	e.Rate = 0
	e.Parent = emitAt
	return e
end
local dust = emitter(
	"rbxasset://textures/particles/smoke_main.dds",
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 2.4) }),
	NumberRange.new(1.4, 2.4),
	NumberRange.new(0.5, 2),
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
)
local flakes = emitter(
	"rbxasset://textures/particles/sparkles_main.dds",
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) }),
	NumberRange.new(1.6, 2.8),
	NumberRange.new(0.5, 2.5),
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
)

local dying = {} -- model -> state
local grains = {}
local rng = Random.new()

local function grainPart(color)
	local p = Instance.new("Part")
	p.Name = "SandGrain"
	p.Size = Vector3.one * rng:NextNumber(0.2, 0.45)
	p.Color = color
	p.Material = Enum.Material.Sand
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function start(model)
	if dying[model] or not model:IsDescendantOf(workspace) then
		return
	end
	local root = model.PrimaryPart
	if not root then
		return
	end
	-- The crumble sweeps from his head (front, top) toward his back end.
	local sweep = (root.CFrame:VectorToWorldSpace(Vector3.new(0, 0.55, -0.85))).Unit
	local pieces, lo, hi = {}, math.huge, -math.huge
	for _, p in model:GetDescendants() do
		-- every piece, even ones hidden right now (his dead eyes appear a moment after he dies)
		if p:IsA("BasePart") and p ~= root then
			local d = p.Position:Dot(sweep)
			lo, hi = math.min(lo, d), math.max(hi, d)
			table.insert(pieces, { part = p, d = d })
		end
	end
	local range = math.max(hi - lo, 0.1)
	for _, piece in pieces do
		-- first to go: furthest along the sweep (head); a little noise so it looks like crumbling
		piece.at = START + SWEEP * math.clamp((hi - piece.d) / range + rng:NextNumber(-0.08, 0.08), 0, 1)
	end
	table.sort(pieces, function(a, b)
		return a.at < b.at
	end)
	local whoosh = Instance.new("Sound")
	whoosh.SoundId = WHOOSH_ID
	whoosh.Volume = 0.5
	whoosh.PlaybackSpeed = 1.3
	whoosh.RollOffMode = Enum.RollOffMode.InverseTapered
	whoosh.RollOffMinDistance = 20
	whoosh.RollOffMaxDistance = 160
	whoosh.Parent = root
	dying[model] = { pieces = pieces, next = 1, startedAt = model:GetAttribute("StateStartedAt") or workspace:GetServerTimeNow(), whoosh = whoosh }
end

local function watch(model)
	if model:GetAttribute("Ragdolled") or model:GetAttribute("LiriliState") == "Dead" then
		start(model)
		return
	end
	local c1, c2
	local function check()
		if model:GetAttribute("Ragdolled") or model:GetAttribute("LiriliState") == "Dead" then
			c1:Disconnect()
			c2:Disconnect()
			start(model)
		end
	end
	c1 = model:GetAttributeChangedSignal("Ragdolled"):Connect(check)
	c2 = model:GetAttributeChangedSignal("LiriliState"):Connect(check)
end

Tags:GetInstanceAddedSignal(TAG):Connect(function(m)
	task.defer(watch, m)
end)
for _, m in Tags:GetTagged(TAG) do
	watch(m)
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = workspace:GetServerTimeNow()
	for model, s in dying do
		if not model.Parent then
			dying[model] = nil
			continue
		end
		local t = now - s.startedAt
		if t >= START and not s.whooshed then
			s.whooshed = true
			s.whoosh:Play()
		end
		-- crumble every piece whose time has come
		while s.pieces[s.next] and s.pieces[s.next].at <= t do
			local piece = s.pieces[s.next]
			s.next += 1
			local p = piece.part
			if p.Parent and p.Transparency < 1 then
				local volume = p.Size.X * p.Size.Y * p.Size.Z
				emitAt.WorldPosition = p.Position
				dust:Emit(math.clamp(math.floor(volume * 0.6), 1, 12))
				flakes:Emit(math.clamp(math.floor(volume * 1.5), 2, 30))
				if #grains < GRAINS_MAX then
					for _ = 1, math.clamp(math.floor(volume * 0.25), 1, 4) do
						local color = p.Color:Lerp(SAND[rng:NextInteger(1, #SAND)], 0.55)
						local g = grainPart(color)
						local offset = Vector3.new(rng:NextNumber(-0.5, 0.5) * p.Size.X, rng:NextNumber(-0.5, 0.5) * p.Size.Y, rng:NextNumber(-0.5, 0.5) * p.Size.Z)
						table.insert(grains, {
							part = g,
							pos = p.CFrame:PointToWorldSpace(offset),
							v = Vector3.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(0.5, 2.5), rng:NextNumber(-1.5, 1.5)),
							life = rng:NextNumber(1.6, 2.8),
							age = 0,
							spin = rng:NextNumber(-4, 4),
							phase = rng:NextNumber(0, 6.28),
						})
					end
				end
			end
			if p.Parent then
				p.LocalTransparencyModifier = 1
				for _, d in p:GetChildren() do
					if d:IsA("Decal") or d:IsA("Texture") then
						d.Transparency = 1
					end
				end
			end
		end
		if not s.pieces[s.next] then
			dying[model] = nil
		end
	end
	-- blocky grains drift up on the wind, swirl a little and fade out
	for i = #grains, 1, -1 do
		local g = grains[i]
		g.age += dt
		g.v += (WIND * 0.6 + Vector3.new(math.sin(g.age * 3 + g.phase), 0, math.cos(g.age * 2.5 + g.phase)) * 2) * dt
		g.pos += g.v * dt
		g.part.CFrame = CFrame.new(g.pos) * CFrame.Angles(g.age * g.spin, g.age * g.spin * 0.7, 0)
		g.part.Transparency = math.clamp((g.age / g.life - 0.4) / 0.6, 0, 1)
		if g.age >= g.life then
			g.part:Destroy()
			table.remove(grains, i)
		end
	end
end)
