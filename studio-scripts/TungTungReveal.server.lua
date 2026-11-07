local Players = game:GetService("Players")

local village = workspace:WaitForChild("Maps"):WaitForChild("TungSahurVillage")
local reveal = village:WaitForChild("TungTungReveal")
local trigger = reveal:WaitForChild("StepBlock")
local marker = reveal:WaitForChild("CylinderMarker")
local anchor = reveal:WaitForChild("SpriteAnchor")
local sprite = anchor:WaitForChild("Sprite")
local sound = anchor:WaitForChild("SahurCall")

local revealed = false
trigger.Touched:Connect(function(hit)
	if revealed then
		return
	end

	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not player or not humanoid or humanoid.Health <= 0 then
		return
	end

	revealed = true
	trigger:Destroy()
	marker:Destroy()
	sprite.Enabled = true
	sound:Play()
end)
