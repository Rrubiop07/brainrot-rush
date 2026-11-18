-- Claude (Nov 17 2026, user request with a reference picture): the Silenced Pistol, bought between the Dual Glocks
-- and the Shotgun Revolver, with a silencer sound when it shoots.
-- Builds ServerStorage.SilencedPistol (tool) and ReplicatedStorage.WeaponPreviews.SilencedPistol from parts, low-poly
-- like the reference: a dark slide and frame, a long dark suppressor that widens a little toward the front, and a
-- blue-grey grip with lighter side panels.
-- Studio location: ServerStorage.SilencedPistolBuilder (ModuleScript). Rebuild from the command bar:
--     require(game.ServerStorage.SilencedPistolBuilder).Build()
-- The tool copies the Golden Deagle's setup (hidden grip Handle, muzzle, SMGAction remote, the shared SMGService
-- server script) with the shotgun-style client (one shot per click). Its FireSound is a silenced pistol shot from the
-- Roblox library (Audioscape "AS_silenced_pistol_shot-01").
local Builder = {}

local rgb = Color3.fromRGB
local SLIDE = rgb(54, 56, 60)
local SLIDE_DARK = rgb(40, 42, 46)
local SUPPRESSOR = rgb(46, 48, 52)
local GRIP = rgb(92, 106, 114)
local GRIP_LIGHT = rgb(132, 144, 152)
local BLACK = rgb(14, 14, 16)
local SILENCED_SHOT = "rbxassetid://138728682241099"

-- Handle space: the hand holds the Handle at the origin, the barrel points to -Z, +Y is up.
local BORE_Y = 0.64
local MUZZLE_Z = -3.42

local function build(model, handle)
	local parts = {}
	local function add(name, size, cf, color, shape, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = handle.CFrame * cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = p
		w.Part1 = handle
		w.Parent = p
		table.insert(parts, p)
		return p
	end
	local along = CFrame.Angles(0, math.pi / 2, 0) -- a Cylinder (axis X) turned to lie along the barrel (Z)
	local CYL = Enum.PartType.Cylinder

	-- grip: blue-grey, raked back, lighter side panels, rounded bottom
	local grip = CFrame.new(0, 0.0, 0.16) * CFrame.Angles(math.rad(-12), 0, 0) -- bottom leans back
	add("Grip", Vector3.new(0.34, 0.95, 0.5), grip, GRIP)
	add("GripButt", Vector3.new(0.34, 0.46, 0.46), grip * CFrame.new(0, -0.48, 0), GRIP, CYL)
	add("GripPanel", Vector3.new(0.38, 0.66, 0.36), grip * CFrame.new(0, -0.05, 0.02), GRIP_LIGHT)
	-- frame and slide: one simple dark block with a slightly narrower top and a rounded back
	add("Frame", Vector3.new(0.34, 0.24, 1.25), CFrame.new(0, 0.42, -0.42), SLIDE_DARK)
	add("Slide", Vector3.new(0.36, 0.32, 1.6), CFrame.new(0, 0.7, -0.38), SLIDE)
	add("SlideTop", Vector3.new(0.3, 0.08, 1.56), CFrame.new(0, 0.89, -0.38), SLIDE)
	add("SlideBack", Vector3.new(0.36, 0.32, 0.32), CFrame.new(0, 0.7, 0.42), SLIDE, CYL)
	add("RearSight", Vector3.new(0.3, 0.08, 0.1), CFrame.new(0, 0.95, 0.3), SLIDE_DARK)
	for i = 0, 3 do -- grip serrations at the back of the slide
		add("Serration", Vector3.new(0.37, 0.24, 0.03), CFrame.new(0, 0.72, 0.28 - i * 0.09), SLIDE_DARK)
	end
	-- trigger and guard
	add("Trigger", Vector3.new(0.07, 0.26, 0.07), CFrame.new(0, 0.2, -0.24) * CFrame.Angles(math.rad(15), 0, 0), BLACK)
	add("GuardBottom", Vector3.new(0.1, 0.07, 0.44), CFrame.new(0, 0.04, -0.34), SLIDE_DARK)
	add("GuardFront", Vector3.new(0.1, 0.32, 0.07), CFrame.new(0, 0.18, -0.56) * CFrame.Angles(math.rad(-10), 0, 0), SLIDE_DARK)
	-- the suppressor: a collar where it screws on, then a long tube that widens a little toward the front
	add("SuppressorCollar", Vector3.new(0.14, 0.4, 0.4), CFrame.new(0, BORE_Y, -1.23) * along, SLIDE_DARK, CYL)
	add("SuppressorRear", Vector3.new(1.0, 0.44, 0.44), CFrame.new(0, BORE_Y, -1.8) * along, SUPPRESSOR, CYL)
	add("SuppressorFront", Vector3.new(1.15, 0.5, 0.5), CFrame.new(0, BORE_Y, -2.83) * along, SUPPRESSOR, CYL)
	add("SuppressorStep", Vector3.new(0.06, 0.5, 0.5), CFrame.new(0, BORE_Y, -2.28) * along, SLIDE_DARK, CYL)
	add("SuppressorCap", Vector3.new(0.05, 0.46, 0.46), CFrame.new(0, BORE_Y, MUZZLE_Z + 0.02) * along, SLIDE_DARK, CYL)
	add("Bore", Vector3.new(0.04, 0.14, 0.14), CFrame.new(0, BORE_Y, MUZZLE_Z) * along, BLACK, CYL)
	return parts
end

function Builder.Build()
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local template = SS:FindFirstChild("GoldenDeagle")
	assert(template, "ServerStorage.GoldenDeagle is needed as the template")

	local old = SS:FindFirstChild("SilencedPistol")
	if old then
		old:Destroy()
	end
	local tool = template:Clone()
	tool.Name = "SilencedPistol"
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "Handle" and child.Name ~= "MuzzleFlash" then
			child:Destroy() -- the gold mesh
		end
	end
	for name in tool:GetAttributes() do
		if name ~= "PrototypeWeapon" then
			tool:SetAttribute(name, nil)
		end
	end
	tool:SetAttribute("WeaponId", "SilencedPistol")
	tool:SetAttribute("DisplayName", "Silenced Pistol")
	tool:SetAttribute("UnlockLevel", 32)
	tool:SetAttribute("Damage", 40)
	tool:SetAttribute("MagazineSize", 15)
	tool:SetAttribute("Ammo", 15)
	tool:SetAttribute("Reloading", false)
	tool.ToolTip = "Silenced Pistol"

	local handle = tool.Handle
	handle.Muzzle.Position = Vector3.new(0, BORE_Y, MUZZLE_Z - 0.02)
	local flash = tool:FindFirstChild("MuzzleFlash")
	if flash then
		local w = flash:FindFirstChildOfClass("WeldConstraint")
		if w then
			w:Destroy()
		end
		flash.CFrame = handle.CFrame * CFrame.new(0, BORE_Y, MUZZLE_Z - 0.05)
		local nw = Instance.new("WeldConstraint")
		nw.Part0 = handle
		nw.Part1 = flash
		nw.Parent = flash
	end
	if flash then
		flash:Destroy() -- silenced: no bright muzzle flash
	end
	local fire = handle:FindFirstChild("FireSound")
	if fire then
		-- the silencer "pfft" instead of the Deagle's bang
		fire.SoundId = SILENCED_SHOT
		fire.PlaybackSpeed = 1
		fire.Volume = 0.9
		for _, effect in fire:GetChildren() do
			effect:Destroy()
		end
	end
	-- one shot per click (the shotgun-style client honours Automatic = false)
	local pump = SS:FindFirstChild("PumpShotgun")
	if pump and pump:FindFirstChild("Client") then
		tool.Client.Source = pump.Client.Source
	end

	local visual = Instance.new("Model")
	visual.Name = "SilencedPistolBody"
	visual.Parent = tool
	build(visual, handle)
	tool.Parent = SS

	-- weapons-menu preview: the same parts, anchored, without the grip handle
	local previews = RS:WaitForChild("WeaponPreviews")
	local oldPreview = previews:FindFirstChild("SilencedPistol")
	if oldPreview then
		oldPreview:Destroy()
	end
	local preview = Instance.new("Model")
	preview.Name = "SilencedPistol"
	for _, p in visual:GetChildren() do
		local c = p:Clone()
		c:ClearAllChildren()
		c.Anchored = true
		c.Parent = preview
	end
	preview.Parent = previews
	return tool, preview
end

return Builder
