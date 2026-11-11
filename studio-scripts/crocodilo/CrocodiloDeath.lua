-- Crocodilo death, added by Claude (Nov 2026): tips over onto his back, mouth open, then fades.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")

local Death = {}

function Death.Play(enemy, direction)
	if enemy:GetAttribute("Ragdolled") then
		return
	end
	enemy:SetAttribute("Ragdolled", true)
	local root = enemy.PrimaryPart
	local corpses = workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder")
	corpses.Name = "EnemyCorpses"
	corpses.Parent = workspace
	enemy.Parent = corpses
	CollectionService:RemoveTag(enemy, "CrocodiloAnimated")
	for _, p in enemy:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		elseif p:IsA("Motor6D") then
			p.Transform = CFrame.identity
		end
	end
	local joints = enemy:FindFirstChild("CrocJoints")
	local jaw = joints and joints:FindFirstChild("Jaw")
	if jaw then
		jaw.C0 *= CFrame.Angles(math.rad(-28), 0, 0) -- mouth falls open
	end
	-- Fall backwards: rotate around his right axis and drop so the back of the pineapple rests on the ground.
	local start = root.CFrame
	local fallen = CFrame.new(start.Position - Vector3.new(0, 1.2, 0) + start.LookVector * -1.5)
		* start.Rotation
		* CFrame.Angles(math.rad(80), 0, 0)
	TweenService:Create(root, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = fallen }):Play()
	task.delay(5.5, function()
		if not enemy.Parent then
			return
		end
		for _, p in enemy:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(enemy, 7)
end

return Death
