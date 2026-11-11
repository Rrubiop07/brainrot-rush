-- Lobby AFK + Spectate server side, added by Claude (Nov 2026).
-- AFK: a player attribute that RoundManager's readyPlayers() skips, so AFK players stay in the lobby.
-- Spectate: the camera itself is client-side; the server only moves the spectator's streaming focus
-- to the watched player, because the arena is far from the lobby and would not be loaded otherwise.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = Instance.new("RemoteEvent")
remote.Name = "LobbyControls"
remote.Parent = ReplicatedStorage

local cooldown = {}

local function inMatch(character)
	return character and character:GetAttribute("InMatch") == true
end

-- A watchable target: someone alive and currently taking part in a match.
local function watchable(target)
	local character = target and target.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil and inMatch(character) and humanoid ~= nil and humanoid.Health > 0
end

local function stopSpectating(player)
	player.ReplicationFocus = nil
	player:SetAttribute("Spectating", nil)
end

remote.OnServerEvent:Connect(function(player, action, value)
	-- Light spam guard.
	local now = os.clock()
	if now - (cooldown[player] or 0) < 0.05 then
		return
	end
	cooldown[player] = now

	if action == "SetAFK" then
		player:SetAttribute("AFK", value == true)
	elseif action == "Spectate" then
		-- Only lobby players spectate; a target must be a different, alive match player.
		if inMatch(player.Character) or typeof(value) ~= "number" then
			stopSpectating(player)
			return
		end
		local target = Players:GetPlayerByUserId(value)
		if not target or target == player or not watchable(target) then
			stopSpectating(player)
			return
		end
		local root = target.Character:FindFirstChild("HumanoidRootPart")
		player.ReplicationFocus = root
		player:SetAttribute("Spectating", target.UserId)
		pcall(function()
			player:RequestStreamAroundAsync(root.Position, 5)
		end)
	elseif action == "StopSpectate" then
		stopSpectating(player)
	end
end)

-- Never leave a player streaming around someone else once they themselves join a match or respawn.
-- MatchAlive on the Player (Players always replicate, unlike far-away characters under streaming)
-- tells every client who can be spectated.
local function onCharacter(player, character)
	stopSpectating(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local function refresh()
		if player.Character ~= character then
			return
		end
		player:SetAttribute("MatchAlive", inMatch(character) and humanoid ~= nil and humanoid.Health > 0)
	end
	character:GetAttributeChangedSignal("InMatch"):Connect(function()
		if inMatch(character) then
			stopSpectating(player)
		end
		refresh()
	end)
	if humanoid then
		humanoid.HealthChanged:Connect(refresh)
		humanoid.Died:Connect(refresh)
	end
	refresh()
end
local function onPlayer(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end

Players.PlayerRemoving:Connect(function(player)
	cooldown[player] = nil
	-- Anyone watching the leaver goes back to their own streaming focus.
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Spectating") == player.UserId then
			stopSpectating(other)
		end
	end
end)
