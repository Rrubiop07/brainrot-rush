-- Claude (Nov 21 2026, shop-front brief): the "Classes & Upgrades" prompts on the lobby shop counters
-- (ServerStorage.LobbyShopFront) open the HUD's Classes page, where players pick a class and buy upgrades.
-- Studio location: StarterPlayer.StarterPlayerScripts.ShopCounterPrompts (LocalScript)
-- MatchHUD opens a page when the player attribute HUDOpenPage changes; opening a page that is already open would close
-- it, so nothing happens if the Classes page is already showing.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer

local function pageShowing(page)
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:GetAttribute("OpenPage") == page then
			return true
		end
	end
	return false
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local page = prompt:GetAttribute("OpenHUDPage")
	if type(page) ~= "string" or pageShowing(page) then
		return
	end
	player:SetAttribute("HUDOpenPage", nil)
	task.wait()
	player:SetAttribute("HUDOpenPage", page)
end)
