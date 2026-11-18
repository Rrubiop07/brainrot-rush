-- Claude (Nov 17 2026, user request with two reference pictures): the Tommy Gun, bought after the Sniper Rifle.
-- Builds ServerStorage.TommyGun (tool) and ReplicatedStorage.WeaponPreviews.TommyGun from parts, blocky low-poly:
-- charcoal receiver, long slim barrel with cooling ribs, front sight and a wider muzzle tip, a big round drum
-- magazine, a raked wooden pistol grip behind the drum, a vertical wooden front grip ahead of it, and a broad
-- walnut stock that widens toward a dark buttplate.
-- Studio location: ServerStorage.TommyGunBuilder (ModuleScript). Rebuild from the command bar:
--     require(game.ServerStorage.TommyGunBuilder).Build()
-- The tool copies the Assault Rifle's setup (hidden grip Handle, sounds, muzzle, SMGAction remote, the shared
-- SMGService server script and the automatic gun client).
local Builder = {}

local rgb = Color3.fromRGB
local METAL = rgb(58, 60, 64)
local METAL_DARK = rgb(36, 38, 42)
local WOOD = rgb(114, 68, 38)
local WOOD_DARK = rgb(88, 52, 30)

-- Handle space: the right hand holds the Handle (the pistol grip) at the origin, the barrel points to -Z, +Y is up.
local BORE_Y = 0.62
local MUZZLE_Z = -4.12

local function build(model, handle)
	local function add(name, size, cf, color, shape, material, class)
		local p = Instance.new(class or "Part")
		p.Name = name
		p.Size = size
		p.CFrame = handle.CFrame * cf
		p.Color = color
		p.Material = material or (color == WOOD or color == WOOD_DARK) and Enum.Material.Wood or Enum.Material.SmoothPlastic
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
		return p
	end
	local along = CFrame.Angles(0, math.pi / 2, 0) -- a Cylinder (axis X) turned to lie along the barrel (Z)
	local CYL = Enum.PartType.Cylinder

	-- receiver: a simple charcoal box with a rear sight block and the cocking knob on top
	add("Receiver", Vector3.new(0.42, 0.5, 2.0), CFrame.new(0, 0.6, -0.55), METAL)
	add("ReceiverTop", Vector3.new(0.34, 0.08, 1.7), CFrame.new(0, 0.88, -0.6), METAL_DARK)
	add("RearSight", Vector3.new(0.36, 0.22, 0.3), CFrame.new(0, 0.97, 0.28), METAL)
	add("RearSightNotch", Vector3.new(0.12, 0.1, 0.32), CFrame.new(0, 1.05, 0.28), METAL_DARK)
	add("CockingKnob", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0.98, -0.75), METAL_DARK, Enum.PartType.Ball)
	-- barrel: cooling ribs near the body, then the long slim barrel, front sight and a wider muzzle tip
	add("Barrel", Vector3.new(2.6, 0.2, 0.2), CFrame.new(0, BORE_Y, -2.85) * along, METAL_DARK, CYL)
	add("RibCore", Vector3.new(0.95, 0.3, 0.3), CFrame.new(0, BORE_Y, -2.03) * along, METAL, CYL)
	for i = 0, 8 do
		add("CoolingRib", Vector3.new(0.05, 0.36, 0.36), CFrame.new(0, BORE_Y, -1.62 - i * 0.1) * along, METAL_DARK, CYL)
	end
	add("Muzzle", Vector3.new(0.38, 0.29, 0.29), CFrame.new(0, BORE_Y, MUZZLE_Z + 0.19) * along, METAL, CYL)
	add("FrontSight", Vector3.new(0.07, 0.2, 0.12), CFrame.new(0, BORE_Y + 0.2, MUZZLE_Z + 0.42), METAL_DARK)
	add("Bore", Vector3.new(0.04, 0.14, 0.14), CFrame.new(0, BORE_Y, MUZZLE_Z) * along, rgb(10, 10, 12), CYL)
	-- drum magazine under the body, with a hub and a neck into the receiver. Claude (user: "it's supposed to show
	-- side and side from the gunner's perspective"): the drum faces backward, so the gunner sees its round face
	-- and from the side it shows its edge.
	add("DrumNeck", Vector3.new(0.3, 0.3, 0.42), CFrame.new(0, 0.3, -0.78), METAL)
	add("Drum", Vector3.new(0.42, 1.12, 1.12), CFrame.new(0, -0.08, -0.78) * along, METAL, CYL)
	add("DrumRim", Vector3.new(0.46, 1.02, 1.02), CFrame.new(0, -0.08, -0.78) * along, METAL_DARK, CYL)
	add("DrumHub", Vector3.new(0.52, 0.34, 0.34), CFrame.new(0, -0.08, -0.78) * along, METAL_DARK, CYL)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		for _, side in { -1, 1 } do
			add("DrumRivet", Vector3.new(0.08, 0.08, 0.08), CFrame.new(math.cos(a) * 0.36, -0.08 + math.sin(a) * 0.36, -0.78 + side * 0.22), METAL_DARK, Enum.PartType.Ball)
		end
	end
	-- trigger and guard just behind the drum
	add("Trigger", Vector3.new(0.07, 0.24, 0.07), CFrame.new(0, 0.24, -0.12) * CFrame.Angles(math.rad(15), 0, 0), METAL_DARK)
	add("GuardBottom", Vector3.new(0.09, 0.06, 0.34), CFrame.new(0, 0.1, -0.14), METAL)
	-- wooden pistol grip behind the drum, raked back
	local grip = CFrame.new(0, -0.02, 0.14) * CFrame.Angles(math.rad(-16), 0, 0) -- bottom leans back
	add("PistolGrip", Vector3.new(0.32, 0.88, 0.4), grip, WOOD)
	add("GripButt", Vector3.new(0.32, 0.4, 0.4), grip * CFrame.new(0, -0.44, 0), WOOD, CYL)
	for i = 0, 2 do -- finger grooves on the front of the grip
		add("FingerGroove", Vector3.new(0.34, 0.06, 0.06), grip * CFrame.new(0, 0.12 - i * 0.2, -0.2), WOOD_DARK)
	end
	-- vertical wooden front grip ahead of the drum, on a short metal mount under the barrel
	add("FrontGripMount", Vector3.new(0.3, 0.22, 0.5), CFrame.new(0, 0.42, -1.72), METAL)
	local fore = CFrame.new(0, -0.02, -1.78) * CFrame.Angles(math.rad(8), 0, 0) -- bottom leans slightly forward
	add("FrontGrip", Vector3.new(0.3, 0.8, 0.38), fore, WOOD)
	add("FrontGripButt", Vector3.new(0.3, 0.38, 0.38), fore * CFrame.new(0, -0.4, 0), WOOD, CYL)
	for i = 0, 2 do
		add("FingerGroove", Vector3.new(0.32, 0.06, 0.06), fore * CFrame.new(0, 0.12 - i * 0.18, -0.19), WOOD_DARK)
	end
	-- broad walnut stock: a straight top line, a sloping underside that widens toward the dark buttplate
	add("StockNeck", Vector3.new(0.34, 0.42, 0.4), CFrame.new(0, 0.55, 0.62), WOOD)
	add("StockTop", Vector3.new(0.36, 0.42, 1.9), CFrame.new(0, 0.52, 1.5), WOOD)
	add("StockBelly", Vector3.new(0.36, 0.6, 1.7), CFrame.new(0, 0.01, 1.6) * CFrame.Angles(0, 0, math.pi), WOOD, nil, nil, "WedgePart")
	add("Buttplate", Vector3.new(0.4, 1.05, 0.1), CFrame.new(0, 0.26, 2.48), METAL_DARK)
	add("StockGrain", Vector3.new(0.37, 0.05, 1.5), CFrame.new(0, 0.4, 1.55) * CFrame.Angles(math.rad(-6), 0, 0), WOOD_DARK)
end

function Builder.Build()
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local template = SS:FindFirstChild("AssaultRifle")
	assert(template, "ServerStorage.AssaultRifle is needed as the template")

	local old = SS:FindFirstChild("TommyGun")
	if old then
		old:Destroy()
	end
	local tool = template:Clone()
	tool.Name = "TommyGun"
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "Handle" and child.Name ~= "MuzzleFlash" then
			child:Destroy() -- the rifle's mesh
		end
	end
	for name in tool:GetAttributes() do
		if name ~= "PrototypeWeapon" then
			tool:SetAttribute(name, nil)
		end
	end
	tool:SetAttribute("WeaponId", "TommyGun")
	tool:SetAttribute("DisplayName", "Tommy Gun")
	tool:SetAttribute("UnlockLevel", 48)
	tool:SetAttribute("Damage", 24)
	tool:SetAttribute("MagazineSize", 50)
	tool:SetAttribute("Ammo", 50)
	tool:SetAttribute("Reloading", false)
	tool.ToolTip = "Tommy Gun"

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
		fire.PlaybackSpeed = 0.92 -- a touch heavier than the rifle
	end

	local visual = Instance.new("Model")
	visual.Name = "TommyGunBody"
	visual.Parent = tool
	build(visual, handle)
	tool.Parent = SS

	local previews = RS:WaitForChild("WeaponPreviews")
	local oldPreview = previews:FindFirstChild("TommyGun")
	if oldPreview then
		oldPreview:Destroy()
	end
	local preview = Instance.new("Model")
	preview.Name = "TommyGun"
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
