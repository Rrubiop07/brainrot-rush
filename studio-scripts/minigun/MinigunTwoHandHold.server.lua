-- Claude (Nov 17, user: "make it look like the player is actually holding the minigun, 2 hands on it").
-- ServerScriptService.MinigunTwoHandHold. While the Minigun is equipped the gun is welded level at the right
-- hip (the normal hand grip is switched off, since an arm can't twist the hand far enough to keep it level),
-- and two IKControls reach the right hand onto the rear grip and the left hand onto its left side. Made on the server
-- so everyone sees it. Doesn't touch the gun's own scripts (SMGService); everything is removed on unequip, death or respawn.
local Players = game:GetService("Players")

-- Heavy-gun hold (user's reference picture): arms down, gun at the right hip pointing forward, right hand on
-- the rear grip, left hand on the side of the gun. GUN_AT is where the gun's Handle (rear grip) is welded, in
-- UpperTorso space (+X right, +Y up, -Z forward).
local GUN_AT = CFrame.new(0.75, -1.05, -0.75)
-- Where the left hand holds the gun, in Handle space (barrels run along -Z, the top of the gun is +Y).
-- Claude fix (user: "the left arm is glitching"): the hand used to go on top of the gun, which on the bigger gun
-- is up at shoulder height and needed a wrist twist the arm can't make, so the IK kept fighting itself. It now
-- holds the left side of the gun, within easy reach, and only its position is steered (the hand keeps its
-- natural angle).
local LEFT_ON_GUN = Vector3.new(-1.55, 0.6, -1.0)

local NAMES = {
	MinigunRightHandIK = true,
	MinigunLeftHandIK = true,
	MinigunRightHandTarget = true,
	MinigunLeftHandTarget = true,
	MinigunCarryWeld = true,
}

local function isMinigun(tool)
	return tool:IsA("Tool") and (tool:GetAttribute("WeaponId") == "Minigun" or tool.Name == "Minigun")
end

local function clear(character)
	for _, v in character:GetDescendants() do
		if NAMES[v.Name] then
			v:Destroy()
		end
	end
end

local function addIK(humanoid, name, root, effector, target, kind)
	local ik = Instance.new("IKControl")
	ik.Name = name
	ik.Type = kind
	ik.ChainRoot = root
	ik.EndEffector = effector
	ik.Target = target
	ik.Weight = 1
	ik.Priority = 10
	ik.SmoothTime = 0.06
	ik.Parent = humanoid
end

local function hold(character, tool)
	clear(character)
	if tool.Parent ~= character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("UpperTorso")
	local rightHand = character:FindFirstChild("RightHand")
	local leftHand = character:FindFirstChild("LeftHand")
	if not (humanoid and torso and rightHand and leftHand and character:FindFirstChild("RightUpperArm") and character:FindFirstChild("LeftUpperArm")) then
		return -- R6 or a broken rig: keep the normal one-hand hold
	end
	local handle = tool:FindFirstChild("Handle")
	local rightGrip = rightHand:WaitForChild("RightGrip", 2)
	if not handle or tool.Parent ~= character then
		return
	end
	-- Carry the gun from the chest instead of the hand.
	if rightGrip then
		rightGrip.Enabled = false
	end
	local weld = Instance.new("Weld")
	weld.Name = "MinigunCarryWeld"
	weld.Part0 = torso
	weld.Part1 = handle
	weld.C0 = GUN_AT
	weld.Parent = torso
	-- Right hand where it would be if it were gripping the Handle (hand * C0 == handle * tool.Grip).
	local gripAttachment = rightHand:FindFirstChild("RightGripAttachment")
	local c0 = gripAttachment and gripAttachment.CFrame or CFrame.new(0, -0.15, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	local rightTarget = Instance.new("Attachment")
	rightTarget.Name = "MinigunRightHandTarget"
	rightTarget.CFrame = tool.Grip * c0:Inverse()
	rightTarget.Parent = handle
	local leftTarget = Instance.new("Attachment")
	leftTarget.Name = "MinigunLeftHandTarget"
	leftTarget.CFrame = CFrame.new(LEFT_ON_GUN)
	leftTarget.Parent = handle
	addIK(humanoid, "MinigunRightHandIK", character.RightUpperArm, rightHand, rightTarget, Enum.IKControlType.Transform)
	addIK(humanoid, "MinigunLeftHandIK", character.LeftUpperArm, leftHand, leftTarget, Enum.IKControlType.Position)
end

local function watch(character)
	character.ChildAdded:Connect(function(child)
		if isMinigun(child) then
			task.defer(hold, character, child)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if isMinigun(child) then
			clear(character)
			for _, name in { "MinigunRightHandTarget", "MinigunLeftHandTarget" } do
				local handle = child:FindFirstChild("Handle")
				local t = handle and handle:FindFirstChild(name)
				if t then
					t:Destroy()
				end
			end
		end
	end)
	for _, child in character:GetChildren() do
		if isMinigun(child) then
			task.defer(hold, character, child)
		end
	end
end

local function onPlayer(player)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
