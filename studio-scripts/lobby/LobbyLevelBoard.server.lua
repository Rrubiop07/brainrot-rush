-- Claude (Nov 19 2026, Ronaldo's lobby follow-up): fills the TOP LEVELS board on the courtyard star.
-- Claude (Nov 22 2026, train station): it is the BEST WAVE ranking now: players by their highest wave CLEARED across
-- matches (the saved stats.bestWave, the same value as the Best Wave leaderstat and the results screen). Match
-- servers write it as waves are cleared; every lobby reads it. New store, so old level numbers don't mix in.
-- Studio location: ServerScriptService.LobbyLevelBoard (Script). The board itself is built by
-- ServerStorage.LobbyLevels (StationLobby.ClaudeLobbyFixes.Levels.LevelBoard).
-- * every player's level is written to an OrderedDataStore ("LobbyTopLevels_v1") when they join, when they level
--   up (at most once a minute per player) and when they leave, so the board keeps players who are offline
-- * every 60 seconds the top 10 is read back; the levels of the players in the server are merged in, and a level-up
--   redraws the board within a couple of seconds, before it is even saved
-- * the developer account is left off: PlayerProgression forces it to level 1000, which isn't a real level
-- * if DataStores can't be reached (for example in Studio with API access off) the board still shows the players in
--   the server, and says so in the subtitle
-- Reads and writes stay well inside the DataStore budget: one sorted read a minute per server, one write per player
-- a minute at most.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "LobbyBestWave_v1"
local ROWS = 10
local REFRESH = 60
local WRITE_GAP = 60
local DEVELOPER_USER_ID = -1 -- Claude (Nov 22): nobody is left off (the old exclusion was for the forced level 1000)

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	store = ok and result or nil
end

local lastWrite = {} -- userId -> os.clock() of the last write
local pending = {} -- userId -> level waiting to be written
local names = {} -- userId -> display name cache

local function levelOf(player)
	local stats = player:FindFirstChild("leaderstats")
	local v = stats and stats:FindFirstChild("Best Wave")
	return v and v.Value or 0
end

local function write(userId, level)
	if not store or userId <= 0 or userId == DEVELOPER_USER_ID or level <= 0 then
		return
	end
	lastWrite[userId] = os.clock()
	pending[userId] = nil
	task.spawn(function()
		pcall(function()
			store:UpdateAsync(tostring(userId), function(old)
				-- never lower a saved level
				if type(old) == "number" and old >= level then
					return nil
				end
				return level
			end)
		end)
	end)
end

local function queue(player)
	local level = levelOf(player)
	if level <= 0 then
		return
	end
	local id = player.UserId
	if not lastWrite[id] or os.clock() - lastWrite[id] >= WRITE_GAP then
		write(id, level)
	else
		pending[id] = level
	end
end

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and n then
		names[userId] = n
		return n
	end
	return "Player " .. userId
end

local function boardGuis()
	local lobby = workspace:FindFirstChild("StationLobby")
	local fixes = lobby and lobby:FindFirstChild("ClaudeLobbyFixes")
	local levels = fixes and fixes:FindFirstChild("Levels")
	local board = levels and levels:FindFirstChild("LevelBoard")
	local panel = board and board:FindFirstChild("Board panel")
	local list = {}
	if panel then
		for _, g in panel:GetChildren() do
			if g:IsA("SurfaceGui") and g:FindFirstChild("Root") then
				table.insert(list, g.Root)
			end
		end
	end
	return list
end

local savedBest = {} -- userId -> level, from the last sorted read
local saved = false

local function render()
	local best = table.clone(savedBest)
	for _, p in Players:GetPlayers() do
		local level = levelOf(p)
		if p.UserId ~= DEVELOPER_USER_ID and level > 0 and level > (best[p.UserId] or 0) then
			best[p.UserId] = level
		end
	end
	local list = {}
	for id, level in best do
		table.insert(list, { id = id, level = level })
	end
	table.sort(list, function(a, b)
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.id < b.id
	end)
	local rows = {}
	for i = 1, ROWS do
		local e = list[i]
		rows[i] = e and { name = nameOf(e.id), level = "Wave " .. e.level } or { name = "—", level = "" }
	end
	for _, root in boardGuis() do
		local sub = root:FindFirstChild("Subtitle")
		if sub then
			sub.Text = saved and "highest wave cleared, all players" or "highest wave cleared, this server"
			local title = root:FindFirstChild("Title")
			if title then
				title.Text = "BEST WAVE"
			end
		end
		local holder = root:FindFirstChild("Rows")
		for i = 1, ROWS do
			local r = holder and holder:FindFirstChild("Row" .. i)
			local n = r and r:FindFirstChild("PlayerName")
			local l = r and r:FindFirstChild("LevelText")
			if n and l then
				n.Text = rows[i].name
				l.Text = rows[i].level
			end
		end
	end
end

local function refresh()
	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, ROWS + 2)
		end)
		if ok and pages then
			saved = true
			savedBest = {}
			for _, entry in pages:GetCurrentPage() do
				local id = tonumber(entry.key)
				if id and id ~= DEVELOPER_USER_ID then
					savedBest[id] = entry.value
				end
			end
		end
	end
	render()
end

-- a level-up or a player joining/leaving redraws the board within a couple of seconds (no DataStore read)
local redrawQueued = false
local function redrawSoon()
	if redrawQueued then
		return
	end
	redrawQueued = true
	task.delay(2, function()
		redrawQueued = false
		render()
	end)
end

local function watch(player)
	local function hook()
		local stats = player:FindFirstChild("leaderstats")
		local v = stats and stats:FindFirstChild("Best Wave")
		if v then
			v.Changed:Connect(function()
				queue(player)
				redrawSoon()
			end)
			queue(player)
			redrawSoon()
			return true
		end
		return false
	end
	if not hook() then
		local conn
		conn = player.ChildAdded:Connect(function(c)
			if c.Name == "leaderstats" then
				c:WaitForChild("Best Wave", 10)
				if hook() then
					conn:Disconnect()
				end
			end
		end)
	end
end

Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(function(p)
	local level = levelOf(p)
	if level > 0 then
		write(p.UserId, level)
		-- keep them on the board after they leave (the next sorted read has them anyway)
		if store and p.UserId ~= DEVELOPER_USER_ID and level > (savedBest[p.UserId] or 0) then
			savedBest[p.UserId] = level
		end
	end
	lastWrite[p.UserId] = nil
	redrawSoon()
end)
game:BindToClose(function()
	for _, p in Players:GetPlayers() do
		local level = levelOf(p)
		if level > 0 then
			write(p.UserId, level)
		end
	end
	task.wait(2)
end)

task.spawn(function()
	task.wait(3)
	while true do
		for id, level in pending do
			if os.clock() - (lastWrite[id] or 0) >= WRITE_GAP then
				write(id, level)
			end
		end
		refresh()
		task.wait(REFRESH)
	end
end)
