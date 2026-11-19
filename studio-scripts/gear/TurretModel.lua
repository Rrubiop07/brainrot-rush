-- Claude (Nov 18 2026, Ronaldo's TURRET reference sheet: "redesign the turret to look like this when placed").
-- Studio location: ServerScriptService.TurretModel (ModuleScript). GearService's Turret branch calls
-- TurretModel.Build(model, up, part) instead of building its old ball-on-legs turret.
--   * Stable tripod: three dark legs with feet, side rivets and a short centre post.
--   * Rotating collar: a dark ring with bolts and a light double arrow on the front.
--   * Blue dome: faceted (a ball with flat panels, darker seams and grey rivets) and a plate on top.
--   * Red sensor on the dome's side, a grey barrel and a yellow octagonal tip.
-- GearService aims the turret by setting the anchored "Head" part's CFrame (at 3.9 studs, facing the target, the
-- shot leaves from 3.4 studs in front of it). Everything that turns is welded to Head, so the dome, sensor,
-- barrel, tip and collar all follow it; the tripod stays put.
local TurretModel = {}

local rgb = Color3.fromRGB
local BLUE = rgb(74, 172, 240)
local BLUE_DARK = rgb(46, 128, 196)
local DARK = rgb(56, 60, 70)
local DARKER = rgb(40, 43, 51)
local GREY = rgb(150, 156, 166)
local LIGHT = rgb(214, 218, 224)
local YELLOW = rgb(252, 182, 32)
local RED = rgb(250, 72, 72)

local HEAD_Y = 3.9

-- Claude (Nov 18, Ronaldo: "use Blender from now on to design"): the level-1 turret is now the Blender model
-- (asset 111258521964384), kept as ServerStorage.TurretL1Template around the origin (0,0,0 = the ground under the
-- dome, -Z = the barrel). Top_ parts are welded to the turning Head, Base_ parts stay anchored. The parts-built
-- turret below is only a fallback if the template is missing.
local ServerStorage = game:GetService("ServerStorage")
-- Claude (Nov 18): one Blender model per upgrade look. The turret's level (from its stats) picks the highest
-- template at or below it: TurretL1Template for level 1, TurretL2Template from level 2 (TurretL3Template from level 3
-- once it exists, and so on).
local function levelOf(stats)
	local ok, Classes = pcall(function()
		return require(game:GetService("ReplicatedStorage").Shared.Config.Classes)
	end)
	local levels = ok and Classes.Items and Classes.Items.Turret and Classes.Items.Turret.Levels
	if type(stats) ~= "table" or not levels then
		return 1
	end
	for i, l in levels do
		if l.Damage == stats.Damage and l.FireRate == stats.FireRate then
			return i
		end
	end
	return 1
end
local function templateFor(level)
	for l = level, 1, -1 do
		local t = ServerStorage:FindFirstChild("TurretL" .. l .. "Template")
		if t then
			return t
		end
	end
	return nil
end
local function fromTemplate(m, up, part, stats)
	local template = templateFor(levelOf(stats))
	if not template then
		return nil
	end
	m:SetAttribute("TurretLook", template.Name)
	local head = part(m, "Head", Vector3.new(0.4, 0.4, 0.4), up(3.9), Color3.new(1, 1, 1))
	head.Transparency = 1
	-- Claude (Nov 19, TURRET - LEVEL 4 sheet): the twin turret's upper head turns on its own pivot, "Head2", at the
	-- height the template records (Head2Y); its pieces are named Top2_. GearService aims Head2 at its own target.
	local head2
	if template:GetAttribute("Head2Y") then
		head2 = part(m, "Head2", Vector3.new(0.4, 0.4, 0.4), up(template:GetAttribute("Head2Y")), Color3.new(1, 1, 1))
		head2.Transparency = 1
	end
	local ground = up(0)
	for _, src in template:GetChildren() do
		if src:IsA("BasePart") then
			local p = src:Clone()
			p.CFrame = ground * src.CFrame
			p.Anchored = true
			p.Parent = m
			local pivot = if string.sub(src.Name, 1, 5) == "Top2_" and head2 then head2 elseif string.sub(src.Name, 1, 4) == "Top_" then head else nil
			if pivot then
				p.Anchored = false
				p.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = p
				w.Parent = p
			end
		end
	end
	return head
end

function TurretModel.Build(m, up, part, stats)
	local fromBlender = fromTemplate(m, up, part, stats)
	if fromBlender then
		return fromBlender
	end
	-- the invisible pivot GearService turns
	local head = part(m, "Head", Vector3.new(0.4, 0.4, 0.4), up(HEAD_Y), BLUE)
	head.Transparency = 1
	local function turning(p)
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		return p
	end
	local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
	local along = CFrame.Angles(0, math.pi / 2, 0) -- cylinder axis (X) -> Z
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis (X) -> Y
	local function rivet(cf, size)
		return part(m, "Rivet", Vector3.new(0.08, size or 0.18, size or 0.18), cf, GREY, CYL)
	end

	-- stable tripod
	for i = 0, 2 do
		local a = math.rad(90 + i * 120) -- one leg at the back, two at the front corners
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local yaw = CFrame.lookAt(Vector3.zero, dir)
		local footAt = dir * 2.2
		local foot = up(0.22, footAt.X, footAt.Z) * yaw
		part(m, "Foot", Vector3.new(1.3, 0.44, 1.5), foot, DARKER)
		part(m, "FootTop", Vector3.new(1.0, 0.2, 1.1), foot * CFrame.new(0, 0.3, 0.05), DARK)
		-- the leg leans in from the foot to the collar
		local legBase = up(0.55, footAt.X * 0.92, footAt.Z * 0.92)
		local legTop = up(2.35, dir.X * 0.9, dir.Z * 0.9)
		local mid = legBase.Position:Lerp(legTop.Position, 0.5)
		local len = (legTop.Position - legBase.Position).Magnitude
		-- the leg's long (Y) axis runs from the foot to the collar; its X axis is sideways to the leg's lean
		local axis = (legTop.Position - legBase.Position).Unit
		local outWorld = up(0):VectorToWorldSpace(dir)
		local side = outWorld:Cross(axis).Unit
		local legCf = CFrame.fromMatrix(mid, side, axis)
		local leg = part(m, "Leg", Vector3.new(0.85, len, 0.7), legCf, DARK)
		rivet(leg.CFrame * CFrame.new(0.43, len * 0.18, 0), 0.2)
		rivet(leg.CFrame * CFrame.new(0.43, len * 0.18 - 0.35, 0), 0.2)
		rivet(leg.CFrame * CFrame.new(-0.43, len * 0.18, 0), 0.2)
		rivet(leg.CFrame * CFrame.new(-0.43, len * 0.18 - 0.35, 0), 0.2)
	end
	-- short centre post under the collar
	part(m, "Post", Vector3.new(1.4, 1.1, 1.1), up(1.75) * upright, DARKER, CYL)
	part(m, "PostFoot", Vector3.new(0.3, 1.5, 1.5), up(1.15) * upright, DARK, CYL)

	-- rotating collar (turns with the head)
	turning(part(m, "Collar", Vector3.new(0.62, 3.0, 3.0), up(2.62) * upright, DARK, CYL))
	turning(part(m, "CollarLip", Vector3.new(0.14, 3.15, 3.15), up(2.95) * upright, DARKER, CYL))
	for k = 0, 7 do
		local a = k * math.pi / 4
		turning(part(m, "CollarBolt", Vector3.new(0.08, 0.2, 0.2), up(2.62, math.cos(a) * 1.5, math.sin(a) * 1.5) * CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(a), 0, math.sin(a))) * along, GREY, CYL))
	end
	-- light double arrow on the front of the collar (the side away from the barrel's left, as on the sheet)
	local arrowAt = up(2.62, 0, 0) * CFrame.new(1.52, 0, 0) -- right side, facing out
	turning(part(m, "Arrow", Vector3.new(0.05, 0.08, 0.9), arrowAt, LIGHT))
	for _, s in { -1, 1 } do
		turning(part(m, "ArrowTip", Vector3.new(0.05, 0.22, 0.22), arrowAt * CFrame.new(0, 0, s * 0.45) * CFrame.Angles(math.rad(45), 0, 0), LIGHT))
	end

	-- blue faceted dome
	turning(part(m, "Dome", Vector3.new(2.8, 2.8, 2.8), up(HEAD_Y), BLUE, BALL))
	-- flat panels around the dome so it reads faceted, with darker seams between them
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local cf = CFrame.lookAt(up(HEAD_Y).Position + out * 1.22, up(HEAD_Y).Position + out * 3)
		turning(part(m, "Panel", Vector3.new(1.05, 1.5, 0.3), cf, BLUE))
		turning(part(m, "Seam", Vector3.new(0.07, 1.6, 0.34), cf * CFrame.new(0.55, 0, 0), BLUE_DARK))
		turning(part(m, "Rivet", Vector3.new(0.06, 0.14, 0.14), cf * CFrame.new(-0.35, 0.55, -0.17) * along, GREY, CYL))
		turning(part(m, "Rivet", Vector3.new(0.06, 0.14, 0.14), cf * CFrame.new(-0.35, -0.55, -0.17) * along, GREY, CYL))
	end
	turning(part(m, "Belt", Vector3.new(0.12, 2.86, 2.86), up(HEAD_Y - 0.55) * upright, BLUE_DARK, CYL))
	turning(part(m, "TopPlate", Vector3.new(1.3, 0.2, 1.3), up(HEAD_Y + 1.33), BLUE))
	turning(part(m, "TopPlateRim", Vector3.new(1.42, 0.12, 1.42), up(HEAD_Y + 1.25), BLUE_DARK))
	for _, c in { { 0.5, 0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { -0.5, -0.5 } } do
		turning(part(m, "Rivet", Vector3.new(0.06, 0.14, 0.14), up(HEAD_Y + 1.45, c[1], c[2]) * upright, GREY, CYL))
	end

	-- red sensor on the dome's side (the barrel points forward, -Z; the sensor looks out to the right, +X)
	turning(part(m, "SensorRing", Vector3.new(0.2, 1.2, 1.2), up(HEAD_Y, 1.38, 0), DARK, CYL))
	local sensor = turning(part(m, "Sensor", Vector3.new(0.95, 0.95, 0.95), up(HEAD_Y, 1.42, 0), RED, BALL))
	sensor.Material = Enum.Material.Neon
	sensor.Transparency = 0.1
	turning(part(m, "SensorShine", Vector3.new(0.2, 0.2, 0.2), up(HEAD_Y + 0.22, 1.78, 0.18), rgb(255, 210, 210), BALL))

	-- barrel and yellow octagonal tip (the shot leaves 3.4 studs in front of the head)
	turning(part(m, "BarrelBase", Vector3.new(0.35, 1.05, 1.05), up(HEAD_Y, 0, -1.25) * along, DARK, CYL))
	turning(part(m, "Barrel", Vector3.new(1.75, 0.8, 0.8), up(HEAD_Y, 0, -2.2) * along, GREY, CYL))
	for k = 0, 3 do -- an octagon from four rotated blocks
		turning(part(m, "Tip", Vector3.new(0.92, 0.92, 0.55), up(HEAD_Y, 0, -3.1) * CFrame.Angles(0, 0, k * math.pi / 8), YELLOW))
	end
	turning(part(m, "Bore", Vector3.new(0.04, 0.42, 0.42), up(HEAD_Y, 0, -3.38) * along, DARKER, CYL))
	return head
end

return TurretModel
