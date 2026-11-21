-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))

local lobby = workspace:WaitForChild("Lobby Floor")
local arena = workspace:WaitForChild("ArenaFloor")
local status = ReplicatedStorage:WaitForChild("MatchStatus")
local INTERMISSION = 20
local ARENA_PREPARATION = 5
local WaveConfig = require(script.Parent:WaitForChild("BrainrotWaveConfig"))
-- End-of-run results screen (team wave, personal kills, XP awarded). See Server/Services/RunResults.
local RunResults = require(script.Parent:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("RunResults"))
local RESULTS_TIMEOUT = 25 -- players who don't press Back to Lobby are returned after this
local waveStartedAudio = ReplicatedStorage:WaitForChild("WaveStartedAudio")
local roundId = 0

local function alive(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return character and character.Parent and humanoid and humanoid.Health > 0 and root
end

local function readyPlayers()
	local ready = {}
	for _, player in Players:GetPlayers() do
		-- Claude: AFK players (lobby AFK button) stay in the lobby and are not pulled into matches.
		if alive(player.Character) and player:GetAttribute("AFK") ~= true then
			table.insert(ready, player)
		end
	end
	return ready
end

local function survivorCount(participants)
	local count = 0
	for player, character in participants do
		if player.Parent == Players and player.Character == character and alive(character) then
			count += 1
		end
	end
	return count
end

local function moveCharacter(character, floor, index)
	if not alive(character) then
		return
	end
	if floor == arena then
		local pointer = arena:FindFirstChild("MapModel")
		local map = pointer and pointer.Value
		local folder = map and map:FindFirstChild("PlayerSpawns")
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

-- The lobby return used at the end of every run, and by the results screen's Back to Lobby button.
local returnIndex = 0
local function returnToLobby(player)
	local character = player.Character
	if not alive(character) or character:GetAttribute("InMatch") ~= true then
		return false
	end
	returnIndex += 1
	moveCharacter(character, lobby, returnIndex)
	character:SetAttribute("InMatch", false)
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

local function prepareWave(participants, waveNumber, enemyCount)
	status:SetAttribute("WaveNumber", waveNumber)
	status:SetAttribute("WaveCount", WaveConfig.MaxWaves)
	status:SetAttribute("EnemiesTotal", enemyCount)
	status:SetAttribute("Phase", waveNumber == 1 and "Preparation" or "WaveBreak")
	for seconds = ARENA_PREPARATION, 1, -1 do
		if jumpPending() then -- Claude: Studio Skip to Wave
			return true
		end
		if survivorCount(participants) == 0 then
			status:SetAttribute("SecondsRemaining", 0)
			return false
		end
		status:SetAttribute("SecondsRemaining", seconds)
		if waveNumber > 1 and seconds > ARENA_PREPARATION - 2 then
			status.Value = "WAVE " .. (waveNumber - 1) .. " CLEARED — WAVE " .. waveNumber .. " IN " .. seconds
		else
			status.Value = "WAVE " .. waveNumber .. " STARTS IN " .. seconds
		end
		task.wait(1)
	end
	status:SetAttribute("SecondsRemaining", 0)
	return survivorCount(participants) > 0
end

while true do
	status.Value = "Waiting for players..."
	status:SetAttribute("Phase", "Waiting")
	status:SetAttribute("WaveNumber", 0)
	status:SetAttribute("SecondsRemaining", 0)
	repeat
		task.wait(1)
	until #readyPlayers() > 0
	status:SetAttribute("Phase", "Intermission")
	for seconds = INTERMISSION, 1, -1 do
		if jumpPending() then -- Claude: Studio Skip to Wave starts the match right away
			break
		end
		status.Value = "Match starts in " .. seconds .. " seconds"
		status:SetAttribute("SecondsRemaining", seconds)
		task.wait(1)
	end

	local participants = {}
	roundId += 1
	for index, player in readyPlayers() do
		local character = player.Character
		participants[player] = character
		character:SetAttribute("InMatch", true)
		character:SetAttribute("RoundId", roundId)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		humanoid.Health = humanoid.MaxHealth
		moveCharacter(character, arena, index)
		removeTestWeapons(player:FindFirstChild("Backpack"))
		removeTestWeapons(character)
		require(script.Parent:WaitForChild("LoadoutService")).Grant(player, true)
	end
	if next(participants) then
		RunResults.begin(roundId, participants)
	end

	if next(participants) then
		local roundWon = true
		-- Claude: was `for waveNumber = 1, MaxWaves`; a while loop so Studio Skip to Wave can jump.
		local waveNumber = takeJump() or 1
		while waveNumber <= WaveConfig.MaxWaves do
			local enemyCount = WaveConfig.Count(waveNumber)
			local prepared = prepareWave(participants, waveNumber, enemyCount)
			if jumpPending() then
				waveNumber = takeJump()
				continue
			end
			if not prepared then
				roundWon = false
				break
			end
			RunResults.setWave(waveNumber)
			local wave = EnemyService.SpawnWave(arena, participants, enemyCount, roundId, waveNumber)
			status.Value = "WAVE " .. waveNumber
			status:SetAttribute("Phase", "Wave")
			for player, character in pairs(participants) do
				if player.Parent == Players and player.Character == character and alive(character) then
					waveStartedAudio:FireClient(player, roundId, waveNumber)
				end
			end
			print("[Brainrot Rush] Wave", waveNumber, "started with", enemyCount, "total enemies")
			while wave.Remaining > 0 and survivorCount(participants) > 0 and not jumpPending() do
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
				elseif
					player.Character == character
					and alive(character)
					and character:GetAttribute("InMatch") == true
				then
					returnToLobby(player)
				end
			end
		end
	end
end
