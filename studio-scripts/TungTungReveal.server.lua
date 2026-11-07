local Players = game:GetService("Players")

local village = workspace:WaitForChild("Maps"):WaitForChild("TungSahurVillage")
local reveal = village:WaitForChild("TungTungReveal")
local trigger = reveal:WaitForChild("StepBlock")
local marker = reveal:WaitForChild("CylinderMarker")
local anchor = reveal:WaitForChild("SpriteAnchor")
local sprite = anchor:WaitForChild("Sprite")
local sound = anchor:WaitForChild("SahurCall")

local halfSize = trigger.Size / 2

local function isOnTrigger(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end

	-- Check the avatar above the pad so an invisible, non-solid block works reliably.
	local position = trigger.CFrame:PointToObjectSpace(root.Position)
	return math.abs(position.X) <= halfSize.X
		and math.abs(position.Z) <= halfSize.Z
		and position.Y >= -halfSize.Y
		and position.Y <= halfSize.Y + 4
end

while trigger.Parent do
	for _, player in Players:GetPlayers() do
		if isOnTrigger(player.Character) then
			trigger:Destroy()
			marker:Destroy()
			sprite.Enabled = true
			sound:Play()
			return
		end
	end
	task.wait(0.1)
end
