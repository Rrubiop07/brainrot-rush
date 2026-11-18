-- Claude (Nov 17 2026, user: "give me access to all guns, I'm the founder").
-- Studio location: ServerScriptService.FounderUnlocks (Script).
-- When the founder's profile loads, every gun in the purchase order (Shared.Config.Economy.WeaponOrder) is marked
-- owned in their save, and the OwnedWeapons attribute the weapons menu reads is refreshed in the same format
-- EconomyService uses (sorted ids, comma separated). It runs on every join, so guns added later are included too.
-- Nobody else is affected.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("DataService"))
local Economy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Economy"))

local FOUNDERS = {
	[72856054] = true, -- rrubiop07 (same id as PlayerProgression's DEVELOPER_USER_ID)
}

local function unlockAll(player, data)
	if not FOUNDERS[player.UserId] or type(data) ~= "table" then
		return
	end
	data.weapons = data.weapons or { owned = {}, selected = "StarterSMG" }
	data.weapons.owned = data.weapons.owned or {}
	for _, id in Economy.WeaponOrder do
		data.weapons.owned[id] = true
	end
	local owned = {}
	for id, yes in data.weapons.owned do
		if yes then
			table.insert(owned, id)
		end
	end
	table.sort(owned)
	player:SetAttribute("OwnedWeapons", table.concat(owned, ","))
end

DataService.ProfileLoaded:Connect(function(player, data)
	unlockAll(player, data)
	-- EconomyService may publish OwnedWeapons right after; it reads the same (now full) list, so redo it once later
	task.delay(1, function()
		if player.Parent then
			unlockAll(player, DataService.GetData(player))
		end
	end)
end)
for _, player in Players:GetPlayers() do
	local data = DataService.GetData(player)
	if data then
		unlockAll(player, data)
	end
end
