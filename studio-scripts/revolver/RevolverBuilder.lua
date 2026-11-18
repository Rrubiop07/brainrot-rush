-- Claude (Nov 17 2026, user request with a reference picture): "next weapon revolver, level 55".
-- Builds the Revolver tool (ServerStorage.Revolver) and its weapons-menu preview (ReplicatedStorage.WeaponPreviews.Revolver).
-- Studio location: ServerStorage.RevolverBuilder (ModuleScript). Rebuild from the command bar:
--     require(game.ServerStorage.RevolverBuilder).Build()
-- The tool is a copy of the Golden Deagle's setup (hidden grip Handle, sounds, muzzle, SMGAction remote, the shared
-- SMGService server script), with the gold mesh swapped for a low-poly revolver made of parts like the reference:
-- blue-silver frame, barrel and ejector rod, a fluted six-shot cylinder, hammer, front sight, side screws and a black
-- grip. Its client script is the shotgun-style one, which fires once per click for guns with Automatic = false.
local Builder = {}

local rgb = Color3.fromRGB
local SILVER = rgb(178, 186, 206)
local SILVER_DARK = rgb(132, 140, 162)
local STEEL = rgb(70, 74, 88)
local BLACK = rgb(24, 24, 28)
local SCREW = rgb(104, 112, 150)

-- Handle space: the hand holds the Handle at the origin, the barrel points to -Z, +Y is up.
local BORE_Y = 0.62
local MUZZLE_Z = -1.97

local function build(model, handle)
	local parts = {}
	local function add(name, size, cf, color, shape, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = handle.CFrame * cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Reflectance = color == SILVER and 0.04 or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = p
		w.Part1 = handle
		w.Parent = p
		table.insert(parts, p)
		return p
	end
	local along = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder (axis X) to lie along Z
	local CYL = Enum.PartType.Cylinder

	-- grip: one straight black piece, raked back a little, with a rounded butt that follows the same line
	-- (Claude, user: "the handle is crooked": the butt used to sit off the grip's line)
	local grip = CFrame.new(0, 0.02, 0.24) * CFrame.Angles(math.rad(-12), 0, 0) -- bottom leans back, like a real revolver
	add("Grip", Vector3.new(0.36, 1.1, 0.48), grip, BLACK)
	add("GripButt", Vector3.new(0.36, 0.48, 0.48), grip * CFrame.new(0, -0.55, 0), BLACK, CYL) -- side-to-side axis: a rounded bottom
	add("GripScrew", Vector3.new(0.06, 0.13, 0.13), grip * CFrame.new(0.19, -0.1, 0), SCREW, CYL)
	-- frame around the cylinder (top strap, bottom, recoil shield at the back, front post)
	add("FrameBack", Vector3.new(0.34, 0.78, 0.26), CFrame.new(0, 0.55, 0.3), SILVER)
	add("FrameTop", Vector3.new(0.3, 0.16, 0.92), CFrame.new(0, 0.9, -0.15), SILVER)
	add("FrameBottom", Vector3.new(0.32, 0.22, 0.92), CFrame.new(0, 0.2, -0.15), SILVER)
	add("FrameFront", Vector3.new(0.32, 0.62, 0.2), CFrame.new(0, 0.55, -0.56), SILVER)
	add("TangUp", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 0.35, 0.42) * CFrame.Angles(math.rad(-25), 0, 0), SILVER)
	-- the cylinder: octagonal drum with six dark flutes and a centre pin
	add("Cylinder", Vector3.new(0.62, 0.62, 0.62), CFrame.new(0, 0.55, -0.15) * along, SILVER_DARK, CYL)
	for k = 0, 5 do
		local a = k * math.pi / 3 + math.pi / 6
		add("Flute", Vector3.new(0.5, 0.07, 0.07), CFrame.new(0, 0.55 + math.sin(a) * 0.29, -0.15) * CFrame.new(math.cos(a) * 0.29, 0, 0) * along, STEEL)
	end
	add("CylinderPin", Vector3.new(0.66, 0.12, 0.12), CFrame.new(0, 0.55, -0.15) * along, STEEL, CYL)
	-- barrel, top rib, front sight, muzzle bore
	add("Barrel", Vector3.new(1.36, 0.38, 0.38), CFrame.new(0, BORE_Y, -1.27) * along, SILVER, CYL)
	add("BarrelRib", Vector3.new(0.14, 0.12, 1.36), CFrame.new(0, BORE_Y + 0.21, -1.27), SILVER)
	add("FrontSight", Vector3.new(0.08, 0.16, 0.2), CFrame.new(0, BORE_Y + 0.33, -1.82), SILVER_DARK)
	add("MuzzleRing", Vector3.new(0.06, 0.4, 0.4), CFrame.new(0, BORE_Y, MUZZLE_Z + 0.03) * along, SILVER_DARK, CYL)
	add("Bore", Vector3.new(0.04, 0.2, 0.2), CFrame.new(0, BORE_Y, MUZZLE_Z) * along, BLACK, CYL)
	-- ejector rod housing under the barrel
	add("EjectorHousing", Vector3.new(0.8, 0.24, 0.24), CFrame.new(0, 0.33, -1.0) * along, SILVER, CYL)
	add("EjectorLug", Vector3.new(0.22, 0.2, 0.2), CFrame.new(0, 0.38, -1.42), SILVER)
	add("EjectorTip", Vector3.new(0.05, 0.18, 0.18), CFrame.new(0, 0.33, -1.41) * along, STEEL, CYL)
	-- hammer and trigger
	add("Hammer", Vector3.new(0.12, 0.28, 0.16), CFrame.new(0, 0.98, 0.43) * CFrame.Angles(math.rad(-30), 0, 0), STEEL)
	add("HammerSpur", Vector3.new(0.14, 0.06, 0.18), CFrame.new(0, 1.11, 0.52) * CFrame.Angles(math.rad(-15), 0, 0), STEEL)
	add("Trigger", Vector3.new(0.08, 0.3, 0.08), CFrame.new(0, -0.03, -0.16) * CFrame.Angles(math.rad(18), 0, 0), STEEL)
	add("GuardBottom", Vector3.new(0.1, 0.07, 0.48), CFrame.new(0, -0.22, -0.2), SILVER)
	add("GuardFront", Vector3.new(0.1, 0.36, 0.07), CFrame.new(0, -0.05, -0.43) * CFrame.Angles(math.rad(-12), 0, 0), SILVER)
	-- the round side screws from the reference
	for _, s in { { 0.2, 0.3, -0.5 }, { 0.2, 0.62, 0.32 }, { -0.2, 0.3, -0.5 }, { -0.2, 0.62, 0.32 } } do
		add("SideScrew", Vector3.new(0.05, 0.13, 0.13), CFrame.new(s[1], s[2], s[3]), SCREW, CYL)
	end
	return parts
end

function Builder.Build()
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local template = SS:FindFirstChild("GoldenDeagle")
	assert(template, "ServerStorage.GoldenDeagle is needed as the template")

	local old = SS:FindFirstChild("Revolver")
	if old then
		old:Destroy()
	end
	local tool = template:Clone()
	tool.Name = "Revolver"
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
	tool:SetAttribute("WeaponId", "Revolver")
	tool:SetAttribute("DisplayName", "Revolver")
	tool:SetAttribute("UnlockLevel", 55)
	tool:SetAttribute("Damage", 120)
	tool:SetAttribute("MagazineSize", 6)
	tool:SetAttribute("Ammo", 6)
	tool:SetAttribute("Reloading", false)
	tool.ToolTip = "Revolver"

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
	local fire = handle:FindFirstChild("FireSound")
	if fire then
		fire.PlaybackSpeed = 0.88 -- a little deeper than the Deagle
	end
	-- one shot per click (the shotgun-style client honours Automatic = false)
	local pump = SS:FindFirstChild("PumpShotgun")
	if pump and pump:FindFirstChild("Client") then
		tool.Client.Source = pump.Client.Source
	end

	local visual = Instance.new("Model")
	visual.Name = "RevolverBody"
	visual.Parent = tool
	build(visual, handle)
	tool.Parent = SS

	-- weapons-menu preview: the same parts, anchored, without the grip handle
	local previews = RS:WaitForChild("WeaponPreviews")
	local oldPreview = previews:FindFirstChild("Revolver")
	if oldPreview then
		oldPreview:Destroy()
	end
	local preview = Instance.new("Model")
	preview.Name = "Revolver"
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
