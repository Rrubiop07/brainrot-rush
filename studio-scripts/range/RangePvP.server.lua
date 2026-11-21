-- Shooting-range PvP, added by Claude (Nov 2026).
-- The range guns (Carlos's WeaponService) can only damage models in TargetRegistry ("Damageable" tag).
-- While a player stands inside the range's PracticeZone (and is not in a match), their character is
-- registered as a target, so other range players can shoot them. Hits are passed on to the Humanoid,
-- and a registry kill kills the character, who then respawns normally in the lobby.
-- Nothing here touches WeaponService, the match guns or match enemies; no XP is given for PvP kills.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local TargetRegistry = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("TargetRegistry"))

local TAG = "Damageable"
local PVP_ATTRIBUTE = "RangePvP" -- marks characters this script registered (so we never touch real targets)

local function practiceZone()
	local lobby = workspace:FindFirstChild("StationLobby")
	local range = lobby and lobby:FindFirstChild("13_WoodlandRange")
	local zone = range and range:FindFirstChild("PracticeZone")
	return zone and zone:IsA("BasePart") and zone or nil
end

-- Same test WeaponService uses to hand out the range gun.
local function inZone(character, zone)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not zone then
		return false
	end
	-- Claude (Nov 21, range expansion): every PracticeZone... box of the range counts (same as WeaponService)
	for _, box in zone.Parent:GetChildren() do
		if box:IsA("BasePart") and string.sub(box.Name, 1, 12) == "PracticeZone" then
			local p = box.CFrame:PointToObjectSpace(root.Position)
			local half = box.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

local function playerCharacter(model)
	local player = Players:GetPlayerFromCharacter(model)
	return player ~= nil and model:GetAttribute(PVP_ATTRIBUTE) == true
end

local function join(character, humanoid)
	character:SetAttribute(PVP_ATTRIBUTE, true)
	character:SetAttribute("MaxHealth", humanoid.MaxHealth)
	CollectionService:AddTag(character, TAG)
	local target = TargetRegistry.ensure(character)
	if target then
		target.health = humanoid.Health
		character:SetAttribute("Health", humanoid.Health)
	end
end

local function leave(character)
	if character:GetAttribute(PVP_ATTRIBUTE) ~= true then
		return
	end
	CollectionService:RemoveTag(character, TAG)
	-- Clear the client-visible target markers so nobody gets hit markers on a player outside the range.
	character:SetAttribute("TargetId", nil)
	character:SetAttribute("Health", nil)
	character:SetAttribute("MaxHealth", nil)
	character:SetAttribute(PVP_ATTRIBUTE, nil)
end

-- Range hits become real Humanoid damage.
TargetRegistry.Damaged:Connect(function(target, amount)
	local model = target.model
	if not playerCharacter(model) then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(amount)
		target.health = math.min(target.health, humanoid.Health)
	end
end)
TargetRegistry.Died:Connect(function(target)
	local model = target.model
	if playerCharacter(model) then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0
		end
	end
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.2 then
		return
	end
	elapsed = 0
	local zone = practiceZone()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid then
			local eligible = humanoid.Health > 0 and character:GetAttribute("InMatch") ~= true and inZone(character, zone)
			local registered = character:GetAttribute(PVP_ATTRIBUTE) == true
			if eligible and not registered then
				join(character, humanoid)
			elseif not eligible and registered then
				leave(character)
			elseif registered then
				-- Keep the registry in step with regeneration / other healing.
				local target = TargetRegistry.ensure(character)
				if target and target.health > 0 and math.abs(target.health - humanoid.Health) > 0.5 then
					target.health = humanoid.Health
					character:SetAttribute("Health", humanoid.Health)
				end
			end
		end
	end
end)
