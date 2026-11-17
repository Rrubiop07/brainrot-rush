-- Studio test tool rebuilt by Claude (Nov 2026): one "Test Brainrots" menu for every enemy template.
-- Studio-only quick encounter. No remotes or controls are created in live servers.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local remote = Instance.new("RemoteEvent")
remote.Name = "StudioBrainrotTest"
remote.Parent = RS

local EnemyService = require(script.Parent:WaitForChild("EnemyService"))
local loadout = require(script.Parent:WaitForChild("LoadoutService"))
local manager = script.Parent:WaitForChild("RoundManager")
local status = RS:WaitForChild("MatchStatus")
local templates = SS:WaitForChild("EnemyTemplates")

local TEST_CENTER = Vector3.new(620, 400, 0)

-- Wave number used for each brainrot, so it gets the same stats it has when it first shows up.
-- Regular enemies use their FirstWave attribute (wave 1 if they have none).
local function testWaveFor(template)
	return template:GetAttribute("FirstWave") or 1
end

-- Publish the menu entries for the client: "TemplateName=Display Name" separated by "|".
local function publishKinds()
	local entries = {}
	for _, template in templates:GetChildren() do
		if template:IsA("Model") then
			local display = template:GetAttribute("CharacterName") or template.Name
			table.insert(entries, template.Name .. "=" .. display)
		end
	end
	table.sort(entries)
	RS:SetAttribute("StudioBrainrotKinds", table.concat(entries, "|"))
end
publishKinds()
templates.ChildAdded:Connect(publishKinds)
templates.ChildRemoved:Connect(publishKinds)

local session, cooldown = nil, {}

local function clearEnemy()
	if session and session.wave then
		session.wave:Destroy()
		session.wave = nil
	end
	for _, item in workspace:GetChildren() do
		if item.Name == "ActiveEnemies" then
			item:Destroy()
		end
	end
end

local function part(parent, name, size, position, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position = name, size, position
	p.Anchored = true
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Studs
	p.Parent = parent
	return p
end

local function endTest()
	if not session then
		return
	end
	clearEnemy()
	session.area:Destroy()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if char then
			char:SetAttribute("InMatch", false)
			for _, container in { char, player:FindFirstChild("Backpack") } do
				if container then
					for _, tool in container:GetChildren() do
						if tool:IsA("Tool") and tool:GetAttribute("PrototypeWeapon") then
							tool:Destroy()
						end
					end
				end
			end
			local spawn = workspace:FindFirstChild("LobbySpawn")
			if spawn then
				char:PivotTo(spawn.CFrame * CFrame.new(0, 4, 0))
			end
		end
	end
	session = nil
	RS:SetAttribute("StudioBrainrotTesting", false)
	RS:SetAttribute("StudioEnemyTestKind", nil)
	-- Normal waves resume.
	manager.Enabled = true
end

local function buildArea()
	local area = Instance.new("Folder")
	area.Name = "StudioBrainrotTestArea"
	area.Parent = workspace
	part(area, "TestFloor", Vector3.new(100, 2, 100), TEST_CENTER - Vector3.new(0, 1, 0), Color3.fromRGB(100, 110, 95))
	for _, v in { Vector3.new(0, 5, -50), Vector3.new(0, 5, 50), Vector3.new(-50, 5, 0), Vector3.new(50, 5, 0) } do
		local size = v.X == 0 and Vector3.new(100, 10, 2) or Vector3.new(2, 10, 100)
		part(area, "BounceTestWall", size, TEST_CENTER + v, Color3.fromRGB(125, 100, 75))
	end
	local lamp = part(area, "TestLight", Vector3.one, TEST_CENTER + Vector3.new(0, 25, 0), Color3.new(1, 1, 1))
	lamp.Transparency = 1
	lamp.CanCollide = false
	lamp.CanQuery = false
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 4
	light.Parent = lamp
	-- Invisible pad the real spawner uses to place the enemy 15 studs in front of the players.
	local pad = part(area, "SpawnPad", Vector3.new(50, 1, 50), TEST_CENTER + Vector3.new(0, 0.5, 0), Color3.new())
	pad.Transparency = 1
	pad.CanCollide = false
	pad.CanQuery = false
	return area, pad
end

-- Claude (Nov 2026): "Immunity" button. A hidden ForceField blocks TakeDamage hits, and a health
-- guard puts health straight back for damage that sets Health directly. Re-applied after respawn.
local function applyImmunity(player)
	local char = player.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if not h then
		return
	end
	local on = player:GetAttribute("StudioImmune") == true
	local field = char:FindFirstChild("StudioImmunity")
	if on and not field then
		field = Instance.new("ForceField")
		field.Name = "StudioImmunity"
		field.Visible = false
		field.Parent = char
		h.Health = h.MaxHealth
	elseif not on and field then
		field:Destroy()
	end
end

local function watchCharacter(player, char)
	local h = char:WaitForChild("Humanoid", 10)
	if not h then
		return
	end
	applyImmunity(player)
	h.HealthChanged:Connect(function(health)
		if player:GetAttribute("StudioImmune") == true and health > 0 and health < h.MaxHealth then
			h.Health = h.MaxHealth
		end
	end)
end

local function watchPlayer(player)
	player.CharacterAdded:Connect(function(char)
		watchCharacter(player, char)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(watchPlayer)
for _, player in Players:GetPlayers() do
	watchPlayer(player)
end

-- Claude (Nov 2026): "Skip to Wave" button. Hands the wave number to RoundManager, which starts
-- the match right away (or ends the current wave) and jumps to it.
local MAX_WAVES = require(script.Parent:WaitForChild("BrainrotWaveConfig")).MaxWaves
RS:SetAttribute("StudioWaveCount", MAX_WAVES)

local function skipToWave(player, wave)
	local n = tonumber(wave)
	if not n or n ~= n then
		return
	end
	n = math.clamp(math.floor(n), 1, MAX_WAVES)
	if session then
		endTest() -- the brainrot test pauses the round loop; turn it back on first
	end
	if player:GetAttribute("AFK") == true then
		player:SetAttribute("AFK", false)
	end
	manager:SetAttribute("StudioJumpToWave", n)
	print("[Studio] Skipping to wave", n)
end

-- Claude (Nov 2026): "Insta Kill" for the owner's testing. Kills every live brainrot ("All") or the one the
-- owner clicked/tapped ("One"). Studio only (this whole script stops outside Studio) and only for the owner's
-- account: the server checks every request. Kills go through the Humanoid like a normal kill, so the wave
-- counts them and each brainrot plays its own death.
local OWNER_USER_ID = 72856054

local function killEnemy(enemy)
	local h = enemy:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return false
	end
	local spawning = enemy:GetAttribute("Spawning") == true
	h.Health = 0
	if spawning then
		-- still in its entrance: its AI and death animation never started, so just remove it
		task.defer(function()
			if enemy.Parent then
				enemy:Destroy()
			end
		end)
	end
	return true
end

-- The brainrot model (directly inside an ActiveEnemies folder) that a clicked part belongs to.
local function liveEnemy(instance)
	local node = instance
	while node and node.Parent do
		if node.Parent.Name == "ActiveEnemies" and node.Parent.Parent == workspace and node:IsA("Model") then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function instaKill(player, mode, target)
	if player.UserId ~= OWNER_USER_ID then
		return
	end
	if mode == "All" then
		local count = 0
		for _, folder in workspace:GetChildren() do
			if folder.Name == "ActiveEnemies" then
				for _, enemy in folder:GetChildren() do
					if enemy:IsA("Model") and killEnemy(enemy) then
						count += 1
					end
				end
			end
		end
		print("[Studio] Insta Kill: killed", count)
	elseif mode == "One" and typeof(target) == "Instance" then
		local enemy = liveEnemy(target)
		if enemy and killEnemy(enemy) then
			print("[Studio] Insta Kill:", enemy.Name)
		end
	end
end

remote.OnServerEvent:Connect(function(player, action, kind, target)
	if action == "Kill" then
		instaKill(player, kind, target)
		return
	end
	if action == "Immune" then
		player:SetAttribute("StudioImmune", not (player:GetAttribute("StudioImmune") == true))
		applyImmunity(player)
		return
	end
	if action ~= "Spawn" and action ~= "End" and action ~= "Wave" then
		return
	end
	local now = os.clock()
	if now - (cooldown[player] or -10) < 1 then
		return
	end
	cooldown[player] = now
	if action == "End" then
		endTest()
		return
	end
	if action == "Wave" then
		skipToWave(player, kind)
		return
	end

	local template = typeof(kind) == "string" and templates:FindFirstChild(kind)
	if not template or not template:IsA("Model") then
		return
	end
	local char = player.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return
	end

	local firstSpawn = not session
	if not session then
		-- Pause the normal round loop while testing.
		manager.Enabled = false
		local area, pad = buildArea()
		session = { area = area, pad = pad, roundId = -math.floor(os.clock() * 1000) }
	end
	clearEnemy()

	local testWave = testWaveFor(template)
	local participants = {}
	for i, p in Players:GetPlayers() do
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			participants[p] = c
			c:SetAttribute("InMatch", true)
			c:SetAttribute("RoundId", session.roundId)
			c:PivotTo(CFrame.new(TEST_CENTER + Vector3.new((i - 1) * 6, 4, 15)))
			c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
			hum.Health = hum.MaxHealth
			loadout.Grant(p, true)
		end
	end

	status:SetAttribute("Phase", "Wave")
	status:SetAttribute("WaveNumber", testWave)
	status:SetAttribute("SecondsRemaining", 0)
	status:SetAttribute("EnemiesTotal", 1)
	status.Value = string.upper(template:GetAttribute("CharacterName") or kind) .. " TEST"

	-- With streaming on, the client needs a moment to load the test court after the teleport,
	-- otherwise the start of the first entrance is missed.
	if firstSpawn then
		for p in participants do
			pcall(function()
				p:RequestStreamAroundAsync(TEST_CENTER)
			end)
		end
		task.wait(0.6)
		if not session then
			return
		end
	end

	-- The real wave spawner: same spawn animation, stats, AI and death handling as in a match.
	session.wave = EnemyService.SpawnWave(session.pad, participants, 1, session.roundId, testWave, kind)

	RS:SetAttribute("StudioEnemyTestKind", kind)
	RS:SetAttribute("StudioBrainrotTesting", true)
	print("[Brainrot Test] Ready:", kind, "weapons granted, normal waves paused")
end)

Players.PlayerRemoving:Connect(function(player)
	cooldown[player] = nil
end)
