-- Udin Din Din Dun poses, added by Claude (Nov 2026). Shared by UdinAnimation (client).
-- Every pose is a table of Motor6D transforms keyed by joint name. Joint frames line up with the model:
-- X = his right, Y = up, -Z = his front. Shoulder +X rotation swings an arm forward; Z rotation by
-- side * angle swings it out sideways (side = -1 left, 1 right).
local Poses = {}

local rad = math.rad
local A = CFrame.Angles
local I = CFrame.identity

Poses.JOINTS = { "Body", "LeftHip", "RightHip", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow" }

local function blank()
	local p = {}
	for _, name in Poses.JOINTS do
		p[name] = I
	end
	return p
end
Poses.blank = blank

local function sideName(side, part)
	return (side < 0 and "Left" or "Right") .. part
end

-- Heavy, buff walk: arms swing wide from the shoulders, short legs stomp, body rocks side to side.
function Poses.walk(phase, blend, time)
	local p = blank()
	local s = math.sin(phase)
	local b = blend
	p.Body = CFrame.new(0, math.abs(s) * 0.22 * b + math.sin(time * 1.6) * 0.04 * (1 - b), 0)
		* A(-0.08 * b, s * 0.12 * b, -s * 0.07 * b)
	p.LeftHip = A(s * 0.6 * b, 0, 0)
	p.RightHip = A(-s * 0.6 * b, 0, 0)
	for _, side in { -1, 1 } do
		local swing = -side * s * 0.45 * b
		p[sideName(side, "Shoulder")] = A(swing, 0, side * rad(12))
		p[sideName(side, "Elbow")] = A(rad(20) + 0.2 * b, 0, 0)
	end
	return p
end

-- One punch with the given fist. t = seconds since the punch started (0.5 s total).
function Poses.punch(side, t)
	local p = blank()
	local wind = math.clamp(t / 0.14, 0, 1)
	local out = math.clamp((t - 0.14) / 0.1, 0, 1)
	local back = math.clamp((t - 0.3) / 0.2, 0, 1)
	local extend = out * (1 - back)
	local cock = wind * (1 - out)
	-- body twists into the punch and leans forward
	p.Body = A(-0.12 * extend, side * (0.15 * cock - 0.35 * extend), 0)
	-- punching arm: pulled back and bent, then driven straight forward
	p[sideName(side, "Shoulder")] = A(-0.35 * cock + rad(88) * extend + rad(25) * (1 - extend - cock), 0, side * rad(6) * (1 - extend))
	p[sideName(side, "Elbow")] = A(rad(95) * cock + rad(5) * extend + rad(45) * (1 - extend - cock), 0, 0)
	-- other arm stays up in a guard
	local other = -side
	p[sideName(other, "Shoulder")] = A(rad(35), 0, other * rad(8))
	p[sideName(other, "Elbow")] = A(rad(80), 0, 0)
	p.LeftHip = A(side * -0.15 * extend, 0, 0)
	p.RightHip = A(side * 0.15 * extend, 0, 0)
	return p
end

-- Lying on the bench. press = 0 (bar at chest) .. 1 (arms locked out at the sky).
Poses.BENCH_PAD_TOP = 1.2 -- the client builds the pad at this height
function Poses.bench(press)
	local p = blank()
	p.Body = A(rad(90), 0, 0)
	p.LeftHip = A(rad(-82), 0, rad(-6))
	p.RightHip = A(rad(-82), 0, rad(6))
	local down = 1 - press
	for _, side in { -1, 1 } do
		-- arms point at the sky; at the bottom the elbows flare out and bend so the bar sits on the chest
		p[sideName(side, "Shoulder")] = A(rad(90), 0, 0) * A(0, 0, side * rad(62) * down)
		p[sideName(side, "Elbow")] = A(0, 0, -side * rad(100) * down)
	end
	return p
end

-- Front double biceps, roaring at the sky. shake adds a little tremble.
function Poses.roar(shake)
	local p = blank()
	local tremble = shake or 0
	p.Body = CFrame.new(0, 0.15, 0) * A(rad(18) + tremble * 0.03, tremble * 0.02, 0) -- leans back, face to the sky
	p.LeftHip = A(rad(-18), 0, rad(-10))
	p.RightHip = A(rad(-18), 0, rad(10))
	for _, side in { -1, 1 } do
		p[sideName(side, "Shoulder")] = A(0, 0, side * rad(88))
		p[sideName(side, "Elbow")] = A(rad(-15), 0, side * rad(105))
	end
	return p
end

-- The statue pose he dies in: right arm flexing, left arm reaching up and out, looking at the raised hand.
function Poses.statue()
	local p = blank()
	-- face turned toward the raised (left) arm and tilted up at it (user request); the raised arm and the
	-- legs are turned back by the same amount so they stay where they were
	local turn = rad(38)
	p.Body = A(rad(18), turn, rad(-6))
	p.LeftHip = A(0, -turn, 0) * A(rad(-14), 0, rad(-9))
	p.RightHip = A(0, -turn, 0) * A(rad(-14), 0, rad(9))
	-- flexing arm: fist curled in toward his face (user request)
	p.RightShoulder = A(rad(28), 0, rad(82))
	p.RightElbow = A(0, 0, rad(145))
	p.LeftShoulder = A(0, -turn, 0) * A(rad(-10), 0, rad(-140))
	p.LeftElbow = A(0, 0, rad(-8))
	return p
end

-- Blend two poses: a -> b by t (0..1).
function Poses.mix(a, b, t)
	local p = {}
	for _, name in Poses.JOINTS do
		p[name] = a[name]:Lerp(b[name], t)
	end
	return p
end

return Poses
