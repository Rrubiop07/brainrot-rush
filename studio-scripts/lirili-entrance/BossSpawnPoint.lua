-- Boss spawn point, added by Claude (Nov 2026).
-- Finds the most open spot in the current match map so the boss (Lirili Larila) and his storm entrance
-- have room. Scans the playable area (the map's spawn points plus a 40-stud margin) on a 4-stud grid:
-- a spot counts if it is ground at the map's floor height with clear sky above; its score is the distance
-- to the nearest obstacle, measured in 32 directions at three heights. The best spot is cached per map.
-- Get(arena) returns a CFrame on the ground facing the players' spawn, or nil (then the normal spawn is used).
local Players = game:GetService("Players")

local BossSpawnPoint = {}

local GRID = 4
local MARGIN = 40
local DIRECTIONS = 32
local HEIGHTS = { 1.5, 5, 10 }
local MAX_CHECK = 60 -- studs; anything clearer than this counts the same
local SKY_CLEARANCE = 25 -- the tornado needs open sky

local cache = {} -- map -> CFrame | false
local running = {} -- map -> true while scanning

local function currentMap(arena)
	local pointer = arena and arena:FindFirstChild("MapModel")
	return pointer and pointer.Value
end

local function rayParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local ignore = {}
	for _, name in { "ActiveEnemies", "EnemyCorpses", "BrainrotSpawnEffects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	p.FilterDescendantsInstances = ignore
	return p
end

local function scan(map)
	local enemySpawns = map:FindFirstChild("EnemySpawns")
	local playerSpawns = map:FindFirstChild("PlayerSpawns")
	if not enemySpawns or #enemySpawns:GetChildren() == 0 then
		return false
	end
	local params = rayParams()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	local heights = {}
	local playersAt, playerCount = Vector3.zero, 0
	for _, folder in { enemySpawns, playerSpawns } do
		if folder then
			for _, s in folder:GetChildren() do
				if s:IsA("BasePart") then
					local p = s.Position
					x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
					if folder == enemySpawns then
						local hit = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), params)
						if hit then
							table.insert(heights, hit.Position.Y)
						end
					else
						playersAt += p
						playerCount += 1
					end
				end
			end
		end
	end
	if #heights == 0 then
		return false
	end
	table.sort(heights)
	local floorY = heights[math.ceil(#heights / 2)]

	local bestScore, bestPoint = -1, nil
	local checked = 0
	for x = x0 - MARGIN, x1 + MARGIN, GRID do
		for z = z0 - MARGIN, z1 + MARGIN, GRID do
			local hit = workspace:Raycast(Vector3.new(x, floorY + 30, z), Vector3.new(0, -60, 0), params)
			if hit and math.abs(hit.Position.Y - floorY) < 3 and hit.Normal.Y > 0.9 then
				local ground = hit.Position
				if not workspace:Raycast(ground + Vector3.new(0, 0.5, 0), Vector3.new(0, SKY_CLEARANCE, 0), params) then
					local clear = MAX_CHECK
					for _, h in HEIGHTS do
						for i = 1, DIRECTIONS do
							local a = i / DIRECTIONS * math.pi * 2
							local r = workspace:Raycast(ground + Vector3.new(0, h, 0), Vector3.new(math.cos(a), 0, math.sin(a)) * clear, params)
							if r then
								clear = math.min(clear, r.Distance)
							end
						end
						if clear <= bestScore then
							break -- can't beat the best any more
						end
					end
					if clear > bestScore then
						bestScore, bestPoint = clear, ground
					end
				end
			end
			checked += 1
			if checked % 120 == 0 then
				task.wait() -- spread the scan over frames
			end
		end
	end
	if not bestPoint then
		return false
	end
	local face = if playerCount > 0 then playersAt / playerCount else bestPoint + Vector3.new(0, 0, 1)
	face = Vector3.new(face.X, bestPoint.Y, face.Z)
	if (face - bestPoint).Magnitude < 0.1 then
		face = bestPoint + Vector3.new(0, 0, 1)
	end
	print(string.format("[BossSpawnPoint] %s: most open spot (%.0f, %.1f, %.0f), %.0f studs clear", map.Name, bestPoint.X, bestPoint.Y, bestPoint.Z, bestScore))
	return CFrame.lookAt(bestPoint, face)
end

-- Starts the scan for the current map in the background (call early so the boss never waits).
function BossSpawnPoint.Warm(arena)
	local map = currentMap(arena)
	if not map or cache[map] ~= nil or running[map] then
		return
	end
	running[map] = true
	task.spawn(function()
		local ok, result = pcall(scan, map)
		cache[map] = ok and result or false
		running[map] = nil
	end)
end

-- Ground CFrame of the most open spot (yields briefly if the scan is still running), or nil.
function BossSpawnPoint.Get(arena)
	local map = currentMap(arena)
	if not map then
		return nil
	end
	BossSpawnPoint.Warm(arena)
	local deadline = os.clock() + 5
	while cache[map] == nil and os.clock() < deadline do
		task.wait(0.05)
	end
	return cache[map] or nil
end

return BossSpawnPoint
