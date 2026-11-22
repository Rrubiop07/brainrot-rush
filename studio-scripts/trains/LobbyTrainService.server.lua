-- Claude (Nov 22 2026, Ronaldo's train-station brief): the lobby's boarding platform and departures.
-- Studio location: ServerScriptService.LobbyTrainService (Script). Lobby servers only.
-- * Standing on the wooden platform deck = in the queue (TrainQueue); stepping off = out. Checked 5 times a second.
-- * ReplicatedStorage.TrainStatus (attributes) tells every tracker and HUD: State WAITING / BOARDING, Count,
--   Capacity, DepartsAt (server time), TrainId. Each boarded player has the player attribute OnTrain = train id.
-- * Departure (full, or the timer ran out with someone aboard): the passenger list is locked, the next queue opens
--   at once, every client plays the pulling-away animation (TrainDeparture remote, LobbyTrainClient), and the
--   passengers go to a fresh reserved match server with their list as teleport data. A failed transfer releases
--   the player back into the lobby to board again.
-- * Studio can't teleport: there the train's passengers play their match in this server (RoundManager local match).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerRole = require(Shared.Logic.ServerRole)
local TrainQueue = require(Shared.Logic.TrainQueue)

if ServerRole.isMatch() then
	return -- match servers have no queue
end

-- the wooden deck under the canopy (Carlos's planks): x -2553.7 .. -2534.4, z -48 .. 26.6, top at y 7.8
local DECK_MIN = Vector3.new(-2554.2, 6.5, -48.5)
local DECK_MAX = Vector3.new(-2534.4, 22, 27)

local status = ReplicatedStorage:FindFirstChild("TrainStatus") or Instance.new("Folder")
status.Name = "TrainStatus"
status.Parent = ReplicatedStorage
local departureRemote = ReplicatedStorage:FindFirstChild("TrainDeparture") or Instance.new("RemoteEvent")
departureRemote.Name = "TrainDeparture"
departureRemote.Parent = ReplicatedStorage
local localMatch = ServerStorage:FindFirstChild("StartLocalMatch") or Instance.new("BindableEvent")
localMatch.Name = "StartLocalMatch"
localMatch.Parent = ServerStorage

local queue = TrainQueue.new()

local function notice(player, text, kind)
	local ok, Economy = pcall(function()
		return require(game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("EconomyService"))
	end)
	if ok and Economy and Economy.notice then
		pcall(Economy.notice, player, text, kind)
	end
end

local function onDeck(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local p = root.Position
	return p.X >= DECK_MIN.X and p.X <= DECK_MAX.X and p.Y >= DECK_MIN.Y and p.Y <= DECK_MAX.Y and p.Z >= DECK_MIN.Z and p.Z <= DECK_MAX.Z
end

local function publish()
	local state, count, capacity, seconds = TrainQueue.view(queue, workspace:GetServerTimeNow())
	status:SetAttribute("State", state)
	status:SetAttribute("Count", count)
	status:SetAttribute("Capacity", capacity)
	status:SetAttribute("DepartsAt", queue.departsAt)
	status:SetAttribute("Seconds", seconds)
	status:SetAttribute("TrainId", queue.trainId)
end

-- A player whose transfer failed (or who is back from the station animation in Studio) can board again.
local function release(player, why)
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute("Departing", nil)
	player:SetAttribute("OnTrain", nil)
	if why then
		notice(player, why, "bad")
	end
end

TeleportService.TeleportInitFailed:Connect(function(player, result, message)
	warn("[LobbyTrainService] transfer failed for", player.Name, result, message)
	release(player, "THE TRAIN COULDN'T LEAVE — STEP ON THE PLATFORM TO BOARD AGAIN")
end)

local function sendToMatch(passengers, trainId)
	local ids = {}
	for _, p in passengers do
		table.insert(ids, p.UserId)
	end
	if ServerRole.localMatches() then
		localMatch:Fire(passengers, trainId)
		return
	end
	local code
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return TeleportService:ReserveServer(game.PlaceId)
		end)
		if ok then
			code = result
			break
		end
		warn("[LobbyTrainService] ReserveServer failed", attempt, result)
		task.wait(attempt)
	end
	if not code then
		for _, p in passengers do
			release(p, "THE TRAIN COULDN'T LEAVE — STEP ON THE PLATFORM TO BOARD AGAIN")
		end
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	options:SetTeleportData({ kind = "BrainrotTrain", trainId = trainId, passengers = ids, from = game.JobId })
	local still = {}
	for _, p in passengers do
		if p.Parent == Players then
			table.insert(still, p)
		end
	end
	if #still == 0 then
		return
	end
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, still, options)
	end)
	if not ok then
		warn("[LobbyTrainService] TeleportAsync failed", err)
		for _, p in still do
			release(p, "THE TRAIN COULDN'T LEAVE — STEP ON THE PLATFORM TO BOARD AGAIN")
		end
		return
	end
	-- a transfer that silently never happens (rare): release after a while so the player isn't stuck
	task.delay(45, function()
		for _, p in still do
			if p.Parent == Players and p:GetAttribute("Departing") == trainId then
				release(p, "THE TRAIN COULDN'T LEAVE — STEP ON THE PLATFORM TO BOARD AGAIN")
			end
		end
	end)
end

local function depart()
	local passengers, trainId = TrainQueue.depart(queue)
	for _, p in passengers do
		p:SetAttribute("Departing", trainId)
		p:SetAttribute("OnTrain", nil)
	end
	publish() -- the next queue shows at once
	departureRemote:FireAllClients(trainId, #passengers)
	print(string.format("[Brainrot Rush] train %d departs with %d passengers", trainId, #passengers))
	task.spawn(sendToMatch, passengers, trainId)
end

Players.PlayerRemoving:Connect(function(player)
	TrainQueue.leave(queue, player)
end)

publish()
while true do
	task.wait(0.2)
	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local eligible = character ~= nil
			and character:GetAttribute("InMatch") ~= true
			and player:GetAttribute("Departing") == nil
			and onDeck(character)
		if eligible then
			if not queue.aboard[player] and TrainQueue.board(queue, player, now) then
				player:SetAttribute("OnTrain", queue.trainId)
			end
		elseif queue.aboard[player] then
			TrainQueue.leave(queue, player)
			player:SetAttribute("OnTrain", nil)
		end
	end
	if TrainQueue.due(queue, now) then
		depart()
	end
	publish()
end
