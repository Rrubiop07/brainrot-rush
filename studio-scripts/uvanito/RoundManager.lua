local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))

local lobby = workspace:WaitForChild("Lobby Floor")
local arena = workspace:WaitForChild("ArenaFloor")
local status = ReplicatedStorage:WaitForChild("MatchStatus")
local INTERMISSION = 20
local ARENA_PREPARATION = 20
local WaveConfig = require(script.Parent:WaitForChild("BrainrotWaveConfig"))
local roundId = 0

local function alive(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return character and character.Parent and humanoid and humanoid.Health > 0 and root
end

local function readyPlayers()
	local ready = {}
	for _, player in Players:GetPlayers() do
		if alive(player.Character) then table.insert(ready, player) end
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
	if not alive(character) then return end
	if floor == arena then
		local pointer = arena:FindFirstChild("MapModel")
		local map = pointer and pointer.Value
		local folder = map and map:FindFirstChild("PlayerSpawns")
		local points = folder and folder:GetChildren() or {}
		if #points > 0 then
			table.sort(points,function(a,b) return a.Name < b.Name end)
			character:PivotTo(points[(index-1)%#points+1].CFrame)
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
  character:PivotTo(spawn.CFrame * CFrame.new((column-2)*5,4,row*5))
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

local function removeTestWeapons(container)
	if not container then return end
	for _, item in container:GetChildren() do
		if item:IsA("Tool") and item:GetAttribute("PrototypeWeapon") then item:Destroy() end
	end
end

local function prepareWave(participants, waveNumber, enemyCount)
 status:SetAttribute("WaveNumber", waveNumber)
 status:SetAttribute("WaveCount", WaveConfig.MaxWaves)
 status:SetAttribute("EnemiesTotal", enemyCount)
 status:SetAttribute("Phase", waveNumber == 1 and "Preparation" or "WaveBreak")
 for seconds = ARENA_PREPARATION, 1, -1 do
  if survivorCount(participants) == 0 then
   status:SetAttribute("SecondsRemaining", 0)
   return false
  end
  status:SetAttribute("SecondsRemaining", seconds)
  if waveNumber > 1 and seconds > ARENA_PREPARATION - 2 then
   status.Value = "WAVE " .. (waveNumber-1) .. " CLEARED — WAVE " .. waveNumber .. " IN " .. seconds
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
 repeat task.wait(1) until #readyPlayers() > 0
 status:SetAttribute("Phase", "Intermission")
 for seconds = INTERMISSION, 1, -1 do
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
  require(script.Parent:WaitForChild("LoadoutService")).Grant(player,true)
 end

 if next(participants) then
  local roundWon = true
  for waveNumber = 1, WaveConfig.MaxWaves do
   local enemyCount = WaveConfig.Count(waveNumber)
   if not prepareWave(participants, waveNumber, enemyCount) then
    roundWon = false
    break
   end
   local wave = EnemyService.SpawnWave(arena, participants, enemyCount, roundId, waveNumber)
   status.Value = "WAVE " .. waveNumber
   status:SetAttribute("Phase", "Wave")
   print("[Brainrot Rush] Wave", waveNumber, "started with", enemyCount, "total enemies")
   while wave.Remaining > 0 and survivorCount(participants) > 0 do task.wait(0.2) end
   local cleared = wave.Remaining == 0 and survivorCount(participants) > 0
   wave:Destroy()
   if not cleared then
    roundWon = false
    break
   end
   status.Value = "WAVE " .. waveNumber .. " CLEARED"
   status:SetAttribute("Phase", "WaveCleared")
   print("[Brainrot Rush] Wave", waveNumber, "cleared")
  end

  status.Value = roundWon and "ALL WAVES CLEARED" or "GAME OVER"
  status:SetAttribute("Phase", "Results")
  status:SetAttribute("SecondsRemaining", 0)
  print("[Brainrot Rush]", status.Value)
  for player, character in participants do
   if not alive(character) then character:SetAttribute("InMatch", false) end
   removeTestWeapons(character)
   removeTestWeapons(player:FindFirstChild("Backpack"))
  end
  task.wait(3)

  local index = 0
  for player, character in participants do
   if player.Parent == Players and player.Character == character and alive(character) then
    index += 1
    moveCharacter(character, lobby, index)
    character:SetAttribute("InMatch", false)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    humanoid.Health = humanoid.MaxHealth
   end
  end
 end
end
