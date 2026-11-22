-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Claude (Nov 22 2026, Ronaldo's train-station brief): rounds are played by train groups now.
-- * A MATCH server (a reserved server a departing train made, see ReplicatedStorage.Shared.Logic.ServerRole) waits
--   for its train's passengers (the list in their teleport data), picks one of the two arenas at random for the
--   whole match, plays the waves with only those players, shows the results and sends everyone back to a lobby with
--   room (TeleportService public matchmaking).
-- * A LOBBY server plays no rounds, except in Studio, which can't teleport: there a departing train's passengers
--   play their match right here (ServerStorage.StartLocalMatch, fired by LobbyTrainService), one match at a time.
-- * Nobody standing (everyone down or out) ends the match at once: no Revive Team window any more. A player whose
--   30 s revive timer ran out spectates (DownedService) and comes back for the next wave.
-- * Best Wave is the highest wave CLEARED: recorded when a wave is cleared, not when it starts.
-- * No join-in-progress: only the train's passengers play (a passenger who arrives late joins at the next wave).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))
local EconomyService -- Claude (Nov 17): set below (Server/Services/EconomyService)
-- Claude (Nov 18): declared up here so bringBackFallen (above where they're set) sees them; the 2-player test
-- showed a rejoining player crashed the round loop ("attempt to index nil with 'lockForMatch'").
local DownedService, VoteService, ClassService

local ServerRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("ServerRole"))
local lobby = workspace:WaitForChild("Lobby Floor")
local arena = workspace:WaitForChild("ArenaFloor")
local status = ReplicatedStorage:WaitForChild("MatchStatus")
local ARENA_PREPARATION = 5
local WaveConfig = require(script.Parent:WaitForChild("BrainrotWaveConfig"))
-- End-of-run results screen (team wave, personal kills, XP awarded). See Server/Services/RunResults.
local RunResults = require(script.Parent:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("RunResults"))
local RESULTS_TIMEOUT = 25 -- players who don't press Back to Lobby are returned after this
local PASSENGER_WAIT = 25 -- a match server waits this long for its train's passengers to arrive
local waveStartedAudio = ReplicatedStorage:WaitForChild("WaveStartedAudio")
local roundId = 0
local IS_MATCH = ServerRole.isMatch()

local function alive(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return character and character.Parent and humanoid and humanoid.Health > 0 and root
end

local function survivorCount(participants)
	local count = 0
	for player, character in participants do
		-- Claude (Nov 17): a knocked-down player (DownedService) is not standing; nor is one spectating (Nov 22)
		if player.Parent == Players and player.Character == character and alive(character) and character:GetAttribute("Downed") ~= true then
			count += 1
		end
	end
	return count
end

-- Claude (Nov 22): the two arenas a train can go to; one is picked at random for the whole match
local function arenas()
	local list = {}
	local cappuccino = workspace:FindFirstChild("CappuccinoMoonlitTown")
	local maps = workspace:FindFirstChild("Maps")
	local tung = maps and maps:FindFirstChild("TungSahurVillage")
	for _, m in { cappuccino, tung } do
		if m and m:FindFirstChild("PlayerSpawns", true) then
			table.insert(list, m)
		end
	end
	return list
end
local function pickArena()
	local list = arenas()
	if #list == 0 then
		return
	end
	local map = list[math.random(1, #list)]
	arena:WaitForChild("MapModel").Value = map
	status:SetAttribute("MapName", map:GetAttribute("MapName") or map.Name)
	print("[Brainrot Rush] arena:", map:GetAttribute("MapName") or map.Name)
end

local function moveCharacter(character, floor, index)
	if not alive(character) then
		return
	end
	if floor == arena then
		local pointer = arena:FindFirstChild("MapModel")
		local map = pointer and pointer.Value
		local folder = map and map:FindFirstChild("PlayerSpawns", true)
		local points = folder and folder:GetChildren() or {}
		if #points > 0 then
			table.sort(points, function(a, b)
				return a.Name < b.Name
			end)
			character:PivotTo(points[(index - 1) % #points + 1].CFrame)
			local root = character:FindFirstChild("HumanoidRootPart")
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			return
		end
	end
	if floor == lobby then
		local spawn = workspace:WaitForChild("LobbySpawn")
		local column = (index - 1) % 5
		local row = math.floor((index - 1) / 5) % 5
		character:PivotTo(spawn.CFrame * CFrame.new((column - 2) * 5, 4, row * 5))
		local root = character:FindFirstChild("HumanoidRootPart")
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		return
	end
	local column = (index - 1) % 5
	local row = math.floor((index - 1) / 5) % 5
	local offset = CFrame.new((column - 2) * 6, floor.Size.Y / 2 + 6, (row - 2) * 6)
	character:PivotTo(floor.CFrame * offset)
	local root = character:FindFirstChild("HumanoidRootPart")
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- Claude (Nov 22): a match server sends players back to a lobby (any public server with room). Retries a few times.
local function sendToLobby(list)
	local still = {}
	for _, p in list do
		if p.Parent == Players then
			p:SetAttribute("ReturningToLobby", true)
			table.insert(still, p)
		end
	end
	if #still == 0 then
		return
	end
	task.spawn(function()
		for attempt = 1, 5 do
			local ok, err = pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, still)
			end)
			if ok then
				return
			end
			warn("[Brainrot Rush] back-to-lobby teleport failed", attempt, err)
			task.wait(2 * attempt)
		end
	end)
end

-- The lobby return used at the end of every run, and by the results screen's Back to Lobby button.
local returnIndex = 0
local function returnToLobby(player)
	if IS_MATCH then
		sendToLobby({ player })
		return true
	end
	player:SetAttribute("Departing", nil) -- Studio local match: free to board again
	player:SetAttribute("LeftMatch", nil)
	local character = player.Character
	if not alive(character) or character:GetAttribute("InMatch") ~= true then
		return false
	end
	returnIndex += 1
	moveCharacter(character, lobby, returnIndex)
	character:SetAttribute("InMatch", false)
	EconomyService.resetMatchHealth(player) -- Claude (Nov 17): bought match health ends with the match
	ClassService.unlock(player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	humanoid.Health = humanoid.MaxHealth
	return true
end
RunResults.setReturnHandler(returnToLobby)

local function removeTestWeapons(container)
	if not container then
		return
	end
	for _, item in container:GetChildren() do
		if item:IsA("Tool") and item:GetAttribute("PrototypeWeapon") then
			item:Destroy()
		end
	end
end

-- Claude (Nov 2026): Studio "Skip to Wave" button. ServerScriptService.StudioBrainrotTest sets the
-- StudioJumpToWave attribute on this script; the loop below jumps to that wave. Studio only.
local function jumpPending()
	return game:GetService("RunService"):IsStudio() and script:GetAttribute("StudioJumpToWave") ~= nil
end
local function takeJump()
	if not jumpPending() then
		return nil
	end
	local n = script:GetAttribute("StudioJumpToWave")
	script:SetAttribute("StudioJumpToWave", nil)
	return math.clamp(math.floor(tonumber(n) or 1), 1, WaveConfig.MaxWaves)
end

local function board(player, character, index, waveNumber)
	character:SetAttribute("InMatch", true)
	character:SetAttribute("RoundId", roundId)
	EconomyService.resetMatchHealth(player) -- Claude (Nov 17)
	ClassService.lockForMatch(player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	humanoid.Health = humanoid.MaxHealth
	moveCharacter(character, arena, index)
	removeTestWeapons(player:FindFirstChild("Backpack"))
	removeTestWeapons(character)
	require(script.Parent:WaitForChild("LoadoutService")).Grant(player, true)
	if waveNumber then
		player:SetAttribute("JoinedWave", waveNumber)
	end
end

-- Claude (Nov 17 / Nov 22): between waves, a participant whose character was replaced (a respawn) is put back in
-- the arena, and a passenger of this train who arrived late boards. Players who chose Back to Lobby (LeftMatch)
-- and anyone who isn't on this train stay out.
-- GUARD (Claude, Nov 22): every service this function uses must be declared ABOVE it (see the top of the file).
local function bringBackFallen(participants, waveNumber, allowed)
	if survivorCount(participants) == 0 then
		return
	end
	local index = 0
	for player, character in participants do
		local current = player.Character
		if
			player.Parent == Players
			and current ~= character
			and alive(current)
			and player:GetAttribute("LeftMatch") ~= true
			and current:GetAttribute("InMatch") ~= true
		then
			index += 1
			participants[player] = current
			board(player, current, index, nil)
			player:SetAttribute("RejoinedWave", waveNumber)
			print("[Brainrot Rush]", player.Name, "rejoins the run")
		end
	end
	if allowed then
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if allowed[player.UserId] and participants[player] == nil and alive(character) and character:GetAttribute("InMatch") ~= true then
				index += 1
				participants[player] = character
				board(player, character, index, waveNumber)
				RunResults.join(player)
				print("[Brainrot Rush]", player.Name, "arrives late and joins at wave", waveNumber)
			end
		end
	end
end

-- Claude (Nov 17, economy brief): Best Wave saved in the profile (data.stats.bestWave) and shown as the Best Wave
-- leaderstat. Claude (Nov 22, train station): it is the highest wave CLEARED now, recorded when the wave is cleared,
-- for everyone still in the run (also teammates who were down or spectating when the team cleared it).
EconomyService = require(script.Parent:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("EconomyService"))
-- Claude (Nov 17, economy brief): downed / revive, the auto-skip vote, classes locked per run
local ServicesFolder = script.Parent:WaitForChild("Server"):WaitForChild("Services")
DownedService = require(ServicesFolder:WaitForChild("DownedService"))
VoteService = require(ServicesFolder:WaitForChild("VoteService"))
ClassService = require(ServicesFolder:WaitForChild("ClassService"))
local function recordClearedWave(participants, waveNumber)
	for player in participants do
		if player.Parent == Players and player:GetAttribute("LeftMatch") ~= true then
			EconomyService.recordWave(player, waveNumber)
		end
	end
end

-- Claude (Nov 17, Carlos's request): AIR RAID waves (when and how many: Shared.Logic.AirRaid / the wave plan).
-- Studio only: set the attribute StudioForceAirRaid = true on this script to make the next wave a raid.
local AirRaidLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("AirRaid"))
local raidRandom = Random.new()
local function rollAirRaid(waveNumber, lastWasRaid)
	if game:GetService("RunService"):IsStudio() and script:GetAttribute("StudioForceAirRaid") then
		script:SetAttribute("StudioForceAirRaid", nil)
		return true
	end
	-- Claude (Nov 18, Ronaldo's wave plan): the wave plan says which waves are air strikes (wave 25 only); no random raids
	if WaveConfig.AirRaidAt then
		return WaveConfig.AirRaidAt(waveNumber)
	end
	return AirRaidLogic.roll(waveNumber, WaveConfig.BossAt(waveNumber) ~= nil, lastWasRaid, raidRandom:NextNumber())
end

local function prepareWave(participants, waveNumber, enemyCount, raid, allowed)
	bringBackFallen(participants, waveNumber, allowed)
	status:SetAttribute("WaveNumber", waveNumber)
	status:SetAttribute("WaveCount", WaveConfig.MaxWaves)
	status:SetAttribute("EnemiesTotal", enemyCount)
	status:SetAttribute("AirRaid", raid == true)
	status:SetAttribute("BossWave", not raid and WaveConfig.BossAt(waveNumber) ~= nil) -- Claude: the music gets heavier
	status:SetAttribute("Phase", waveNumber == 1 and "Preparation" or "WaveBreak")
	-- Claude (Nov 17, economy brief): AUTO-SKIP ON = no countdown between cleared waves. The air raid warning and
	-- boss waves keep their countdown (the intro / warning needs it).
	if waveNumber > 1 and not raid and WaveConfig.BossAt(waveNumber) == nil and VoteService.autoSkip() then
		status:SetAttribute("SecondsRemaining", 0)
		status.Value = "WAVE " .. (waveNumber - 1) .. " CLEARED — AUTO-SKIP"
		task.wait(0.6) -- the cleared wave's cleanup (bodies, drops) has finished by now
		return survivorCount(participants) > 0
	end
	for seconds = if raid then AirRaidLogic.Config.PrepareSeconds else ARENA_PREPARATION, 1, -1 do
		if jumpPending() then -- Claude: Studio Skip to Wave
			return true
		end
		if survivorCount(participants) == 0 then
			status:SetAttribute("SecondsRemaining", 0)
			return false
		end
		status:SetAttribute("SecondsRemaining", seconds)
		if raid then
			status.Value = "AIR ATTACK INBOUND — WAVE " .. waveNumber .. " IN " .. seconds
		elseif waveNumber > 1 and seconds > ARENA_PREPARATION - 2 then
			status.Value = "WAVE " .. (waveNumber - 1) .. " CLEARED — WAVE " .. waveNumber .. " IN " .. seconds
		else
			status.Value = "WAVE " .. waveNumber .. " STARTS IN " .. seconds
		end
		task.wait(1)
	end
	status:SetAttribute("SecondsRemaining", 0)
	return survivorCount(participants) > 0
end

-- One match for one train's passengers. `allowed` (userId set) lets late passengers join at the next wave.
local matchRunning = false
local function runMatch(passengers, allowed)
	matchRunning = true
	pickArena()
	local participants = {}
	roundId += 1
	for index, player in passengers do
		local character = player.Character
		if player.Parent == Players and alive(character) then
			participants[player] = character
			player:SetAttribute("LeftMatch", nil)
			board(player, character, index, nil)
		end
	end
	if next(participants) then
		RunResults.begin(roundId, participants)
	end
	VoteService.reset()

	if next(participants) then
		local roundWon = true
		-- Claude: was `for waveNumber = 1, MaxWaves`; a while loop so Studio Skip to Wave can jump.
		local waveNumber = takeJump() or 1
		local lastWasRaid = false -- Claude (Nov 17): never two air raids in a row
		while waveNumber <= WaveConfig.MaxWaves do
			local raid = rollAirRaid(waveNumber, lastWasRaid)
			local enemyCount = if raid
				then (if WaveConfig.AirRaidAt and WaveConfig.AirRaidAt(waveNumber) then WaveConfig.AirRaidCount(waveNumber) else AirRaidLogic.count(waveNumber, survivorCount(participants)))
				else WaveConfig.Count(waveNumber)
			local prepared = prepareWave(participants, waveNumber, enemyCount, raid, allowed)
			if jumpPending() then
				waveNumber = takeJump()
				continue
			end
			if not prepared then
				roundWon = false
				break
			end
			RunResults.setWave(waveNumber)
			lastWasRaid = raid
			local wave = EnemyService.SpawnWave(arena, participants, enemyCount, roundId, waveNumber, nil, raid)
			status.Value = "WAVE " .. waveNumber
			status:SetAttribute("Phase", "Wave")
			for player, character in pairs(participants) do
				if player.Parent == Players and player.Character == character and alive(character) then
					waveStartedAudio:FireClient(player, roundId, waveNumber)
				end
			end
			print("[Brainrot Rush] Wave", waveNumber, "started with", enemyCount, "total enemies")
			while wave.Remaining > 0 and not jumpPending() do
				-- Claude (Nov 22): nobody standing ends the match at once (no Revive Team window)
				if survivorCount(participants) == 0 then
					break
				end
				task.wait(0.2)
			end
			if jumpPending() then -- Claude: Studio Skip to Wave removes this wave's enemies and jumps
				wave:Destroy()
				waveNumber = takeJump()
				continue
			end
			local cleared = wave.Remaining == 0 and survivorCount(participants) > 0
			wave:Destroy()
			if not cleared then
				roundWon = false
				break
			end
			recordClearedWave(participants, waveNumber) -- Claude (Nov 22): Best Wave = highest wave cleared
			DownedService.reviveAll(participants) -- the downed get up, spectators come back for the next wave
			status.Value = "WAVE " .. waveNumber .. " CLEARED"
			status:SetAttribute("Phase", "WaveCleared")
			print("[Brainrot Rush] Wave", waveNumber, "cleared")
			-- Claude (Nov 21, Ronaldo: "150 coins rewards a wave"): everyone still in the run gets the wave reward
			local waveClear = require(ReplicatedStorage.Shared.Config.Economy).WaveClear
			local waveCoins = waveClear.coinsPerWave
			for _, tier in waveClear.CoinTiers do -- more every 10 waves (Economy.WaveClear.CoinTiers)
				if waveNumber >= tier[1] then
					waveCoins = tier[2]
				end
			end
			for player in pairs(participants) do
				local ch = player.Character
				if player.Parent == Players and ch and ch:GetAttribute("InMatch") == true then
					EconomyService.addCoins(player, waveCoins)
					EconomyService.notice(player, "WAVE " .. waveNumber .. " CLEARED  +" .. waveCoins .. " COINS", "good")
				end
			end
			waveNumber += 1
		end

		status.Value = roundWon and "ALL WAVES CLEARED" or "GAME OVER"
		status:SetAttribute("Phase", "Results")
		EconomyService.endAllRuns() -- Claude (Nov 21): everyone's backpack goes into their bank
		DownedService.clearAll()
		status:SetAttribute("SecondsRemaining", 0)
		print("[Brainrot Rush]", status.Value)
		for player, character in participants do
			if not alive(character) then
				character:SetAttribute("InMatch", false)
			end
			removeTestWeapons(character)
			removeTestWeapons(player:FindFirstChild("Backpack"))
		end
		-- Results screen for every participant (also those who died earlier). Each player returns with
		-- Back to Lobby; anyone left is returned the same way when the timer runs out.
		RunResults.finish(roundWon)
		returnIndex = 0
		local deadline = os.clock() + RESULTS_TIMEOUT
		while RunResults.pendingCount() > 0 and os.clock() < deadline do
			status:SetAttribute("SecondsRemaining", math.max(0, math.ceil(deadline - os.clock())))
			task.wait(0.25)
		end
		status:SetAttribute("SecondsRemaining", 0)
		for player, character in participants do
			if player.Parent == Players then
				if RunResults.isPending(player) then
					RunResults.returnPlayer(player)
				elseif not IS_MATCH and player.Character == character and alive(character) and character:GetAttribute("InMatch") == true then
					returnToLobby(player)
				end
				player:SetAttribute("Departing", nil)
				player:SetAttribute("LeftMatch", nil)
			end
		end
		if IS_MATCH then
			-- the whole group goes back to a lobby with room (also anyone who wasn't on the results screen)
			sendToLobby(Players:GetPlayers())
		end
	end
	status:SetAttribute("Phase", "Waiting")
	status:SetAttribute("WaveNumber", 0)
	status.Value = if IS_MATCH then "RETURNING TO THE STATION" else "Waiting for a train"
	matchRunning = false
end

if IS_MATCH then
	-- Claude (Nov 22): wait for this train's passengers (their teleport data lists them), then play.
	status.Value = "THE TRAIN IS ARRIVING"
	status:SetAttribute("Phase", "Waiting")
	local expected = nil
	local function readJoin(player)
		local data = player:GetJoinData().TeleportData
		if expected == nil and type(data) == "table" and data.kind == "BrainrotTrain" and type(data.passengers) == "table" then
			expected = {}
			for _, id in data.passengers do
				expected[tonumber(id) or 0] = true
			end
		end
	end
	Players.PlayerAdded:Connect(readJoin)
	for _, p in Players:GetPlayers() do
		readJoin(p)
	end
	local function ready(player)
		return alive(player.Character) and EconomyService ~= nil
	end
	local firstSeen = nil
	while true do
		task.wait(0.5)
		if #Players:GetPlayers() > 0 then
			firstSeen = firstSeen or os.clock()
			local all = expected ~= nil
			if expected then
				for id in expected do
					local p = Players:GetPlayerByUserId(id)
					if not p or not ready(p) then
						all = false
					end
				end
			end
			if all or os.clock() - firstSeen >= PASSENGER_WAIT then
				break
			end
		end
	end
	local passengers = {}
	for _, p in Players:GetPlayers() do
		if ready(p) and (expected == nil or expected[p.UserId]) then
			table.insert(passengers, p)
		end
	end
	runMatch(passengers, expected)
else
	-- lobby: Studio plays a departing train's match right here
	status.Value = "Waiting for a train"
	status:SetAttribute("Phase", "Waiting")
	status:SetAttribute("WaveNumber", 0)
	local localMatch = ServerStorage:WaitForChild("StartLocalMatch", 30)
	if localMatch and ServerRole.localMatches() then
		localMatch.Event:Connect(function(passengers, trainId)
			if matchRunning then
				for _, p in passengers do
					p:SetAttribute("Departing", nil)
					EconomyService.notice(p, "STUDIO: ONE MATCH AT A TIME — BOARD AGAIN WHEN IT ENDS", "bad")
				end
				return
			end
			local allowed = {}
			for _, p in passengers do
				allowed[p.UserId] = true
			end
			print("[Brainrot Rush] Studio local match for train", trainId)
			runMatch(passengers, allowed)
		end)
	end
end
