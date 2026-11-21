-- Claude (Nov 21 2026): saves the Settings page choices (MatchHUD) with the player's profile and hands them back
-- when they join. Today: the graphics / performance mode (1 ULTRA .. 4 PERFORMANCE), read by GraphicsSettings.
-- Studio location: ServerScriptService.SettingsService (Script)
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))
local EconomyService = require(Services:WaitForChild("EconomyService"))

local function apply(player, data)
	local s = data and data.settings
	player:SetAttribute("GraphicsMode", s and tonumber(s.graphicsMode) or 1)
end
DataService.ProfileLoaded:Connect(apply)
for _, p in Players:GetPlayers() do
	local d = DataService.GetData(p)
	if d then
		apply(p, d)
	end
end

EconomyService.handle("SaveGraphics", function(player, mode)
	mode = tonumber(mode)
	if not mode or mode % 1 ~= 0 or mode < 1 or mode > 4 then
		return { ok = false, reason = "bad" }
	end
	local d = DataService.GetData(player)
	if not d then
		return { ok = false, reason = "notLoaded" }
	end
	d.settings = d.settings or {}
	d.settings.graphicsMode = mode
	player:SetAttribute("GraphicsMode", mode)
	return { ok = true }
end)
