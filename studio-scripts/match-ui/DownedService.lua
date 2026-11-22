--!strict
-- Claude (Nov 17, Carlos's economy brief): knocked down instead of dead, teammate revives, the team wipe screen.
--   * In a match a player whose health reaches 0 goes DOWN: lies on the ground, can't shoot, use gadgets or walk,
--     and can't be hurt. A 10 s bleed-out timer shows above them (StarterPlayerScripts.DownedClient draws it).
--   * A teammate holds the Revive prompt for 3 s (a Medic is faster). Progress shows to both. The hold breaks if
--     the reviver walks away, goes down or leaves. Only one reviver at a time; the first to start wins.
--   * Revived: back up with half health and a short shield. Timer runs out: eliminated (respawn in the lobby,
--     spectate, back in at the next wave like any fallen player).
--   * Everyone in the run down at once = TEAM WIPED: timers and enemies pause for a short decision window where
--     anyone can buy Revive Team (Robux) or use a saved one. Otherwise the run ends as before.
--   * Self revive (Robux, while down) gets that player up on the spot.
-- The client keeps the Dead state off while in a match (DownedClient), so a 0-health player stays alive here.
-- Studio location: ServerScriptService.Server.Services.DownedService (ModuleScript). Repo mirror, Nov 21 2026.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Classes = require(Shared.Config.Classes)
local ClassGear = require(Shared.Logic.ClassGear)
local EconomyService = require(script.Parent.EconomyService)
local PurchaseService = require(script.Parent.PurchaseService)
local ClassService = require(script.Parent.ClassService)

local ServerRole = require(Shared.Logic.ServerRole) -- Claude (Nov 22): lobby or match server
local TeleportService = game:GetService("TeleportService")

local CFG = Economy.Downed
local WIPE = Economy.TeamWipe
local status = ReplicatedStorage:WaitForChild("MatchStatus")

local DownedService = {}

type State = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	endsAt: number, -- server time the bleed-out ends
	paused: number?, -- seconds left while the timer is paused
	reviver: Player?,
	holdStart: number,
	required: number,
	prompt: ProximityPrompt,
	stash: Folder,
}
local downed: { [Player]: State } = {}
-- Claude (Nov 22, train station): players whose 30 s revive timer ran out while a teammate was still standing.
-- They spectate (body hidden where it fell, still marked Downed so enemies ignore it and it doesn't count as
-- standing) and come back for the next wave (reviveAll).
local out: { [Player]: any } = {}
local wipe = { active = false, revived = false, endsAt = 0 }

local function now(): number
	return workspace:GetServerTimeNow()
end

local function inMatch(character: Model?): boolean
	return character ~= nil and character:GetAttribute("InMatch") == true
end

function DownedService.isDowned(player: Player): boolean
	return downed[player] ~= nil
end

local function standing(player: Player): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return c ~= nil and h ~= nil and h.Health > 0 and inMatch(c) and downed[player] == nil and out[player] == nil
end

local function reviveSpeed(player: Player): number
	if ClassService.classOf(player) ~= "Medic" then
		return 1
	end
	local stats = ClassService.statsOf(player, "QuickRevive")
	return math.max(1, stats.ReviveSpeed or 1)
end

local function setTimerAttrs(s: State)
	s.character:SetAttribute("BleedEndsAt", s.endsAt)
	s.character:SetAttribute("BleedPaused", s.paused)
end

local function clearRevive(s: State)
	s.reviver = nil
	s.character:SetAttribute("ReviveBy", nil)
	s.character:SetAttribute("ReviveStart", nil)
	s.character:SetAttribute("ReviveDuration", nil)
	-- the bleed timer was paused while someone was reviving: it runs again from where it stopped
	if s.paused and not wipe.active then
		s.endsAt = now() + s.paused
		s.paused = nil
		setTimerAttrs(s)
	end
end

local function shield(character: Model, seconds: number)
	local ff = Instance.new("ForceField")
	ff.Name = "ReviveShield"
	ff.Visible = true
	ff.Parent = character
	task.delay(seconds, function()
		if ff.Parent then
			ff:Destroy()
		end
	end)
end

local function groundBelow(character: Model, from: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local active = workspace:FindFirstChild("ActiveEnemies")
	params.FilterDescendantsInstances = { character, active or character }
	local hit = workspace:Raycast(from + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else from - Vector3.new(0, 3, 0)
end

-- Claude (Nov 21, Ronaldo: "when you die ... the player's body falls like a ragdoll if he's the last player"):
-- the last player standing to go down falls as a ragdoll: every Motor6D is swapped for a ball-socket joint (the client
-- puts its own humanoid in the Physics state, DownedClient). standUp puts the joints back.
local function ragdoll(c: Model, h: Humanoid)
	for _, m in c:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Enabled and m.Part0.Name ~= "HumanoidRootPart" then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollA0"
			a0.CFrame = m.C0
			a0.Parent = m.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollA1"
			a1.CFrame = m.C1
			a1.Parent = m.Part1
			local b = Instance.new("BallSocketConstraint")
			b.Name = "RagdollJoint"
			b.Attachment0 = a0
			b.Attachment1 = a1
			b.LimitsEnabled = true
			b.UpperAngle = 50
			b.TwistLimitsEnabled = true
			b.TwistLowerAngle = -35
			b.TwistUpperAngle = 35
			b.Parent = m.Part0
			m.Enabled = false
			m:SetAttribute("RagdollOff", true)
		elseif m:IsA("AnimationConstraint") and m.Enabled and not (m.Attachment0 and m.Attachment0.Parent and m.Attachment0.Parent.Name == "HumanoidRootPart") then
			-- (the root joint stays: the invisible root part rides along with the body instead of falling through the floor)
			-- Claude: the place uses Roblox's newer avatar joints; each joint already has a BallSocket under it, so
			-- turning the AnimationConstraint off lets the body go limp on those sockets
			m.Enabled = false
			m:SetAttribute("RagdollOff", true)
		end
	end
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Parent == c then
			if p:GetAttribute("RagdollCollide") == nil then
				p:SetAttribute("RagdollCollide", p.CanCollide)
			end
			p.CanCollide = true
		end
	end
	local root = c:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.CanCollide = false
	end
	h.PlatformStand = true
	h.AutoRotate = false
	c:SetAttribute("DownMode", "Ragdoll")
end

local function unragdoll(c: Model, h: Humanoid)
	for _, d in c:GetDescendants() do
		if d.Name == "RagdollJoint" or d.Name == "RagdollA0" or d.Name == "RagdollA1" then
			d:Destroy()
		elseif (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d:GetAttribute("RagdollOff") then
			d.Enabled = true
			d:SetAttribute("RagdollOff", nil)
		elseif d:IsA("BasePart") and d:GetAttribute("RagdollCollide") ~= nil then
			d.CanCollide = d:GetAttribute("RagdollCollide")
			d:SetAttribute("RagdollCollide", nil)
		end
	end
	h.PlatformStand = false
end

-- Gets a downed player back up. `at` (optional) moves them there first (team revive: safe spawn points).
local function standUp(player: Player, health: number, protection: number, at: CFrame?)
	local s = downed[player]
	if not s then
		return
	end
	downed[player] = nil
	local c, h, root = s.character, s.humanoid, s.root
	s.prompt:Destroy()
	if c:GetAttribute("DownMode") == "Ragdoll" then
		unragdoll(c, h)
	end
	for _, attr in { "Downed", "BleedEndsAt", "BleedPaused", "ReviveBy", "ReviveStart", "ReviveDuration", "DownMode" } do
		c:SetAttribute(attr, nil)
	end
	player:SetAttribute("Downed", nil)
	local downShield = c:FindFirstChild("DownedShield")
	if downShield then
		downShield:Destroy()
	end
	local regen = c:FindFirstChild("Health")
	if regen and regen:IsA("Script") then
		regen.Enabled = true
	end
	if c.Parent then
		-- knocked players sit upright (face where they look); a ragdoll lies down (face where its head points)
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local look = if flat.Magnitude > 0.5 then -flat else root.CFrame.UpVector * Vector3.new(1, 0, 1)
		local pos = if at then at.Position else root.Position + Vector3.new(0, 2.5, 0)
		local facing = if at then at.LookVector elseif look.Magnitude > 0.1 then -look.Unit else Vector3.new(0, 0, -1)
		root.Anchored = false
		root.CFrame = CFrame.lookAt(pos, pos + facing)
		h.AutoRotate = true
		h.WalkSpeed = 16
		h.JumpPower = 50
		h.Health = math.max(1, h.MaxHealth * health)
		if protection > 0 then
			shield(c, protection)
		end
		for _, tool in s.stash:GetChildren() do
			tool.Parent = player:FindFirstChildOfClass("Backpack") or player
		end
		-- equip the gun again
		task.defer(function()
			local Loadout = require(ServerScriptService:WaitForChild("LoadoutService")) :: any
			pcall(Loadout.Grant, player, true)
		end)
	end
	s.stash:Destroy()
end

function DownedService.revive(player: Player, protection: number?): boolean
	if not downed[player] then
		return false
	end
	standUp(player, CFG.ReviveHealth, protection or CFG.Protection)
	return true
end

-- Timer ran out: out of this run (respawns in the lobby; RoundManager brings them back next wave).
local function eliminate(player: Player)
	local s = downed[player]
	if not s then
		return
	end
	downed[player] = nil
	s.prompt:Destroy()
	s.stash:Destroy()
	player:SetAttribute("Downed", nil)
	player:SetAttribute("Eliminated", true)
	task.delay(3, function()
		player:SetAttribute("Eliminated", nil)
	end)
	if player.Parent == Players then
		player:LoadCharacter()
	end
end

-- Claude (Nov 22): spectating after the revive timer ran out ---------------------------------------------------
local function hideBody(c: Model, hide: boolean)
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			if hide then
				if d:GetAttribute("OutTransparency") == nil then
					d:SetAttribute("OutTransparency", d.Transparency)
					d:SetAttribute("OutCollide", d.CanCollide)
				end
				d.Transparency = 1
				d.CanCollide = false
				d.CanQuery = false
			elseif d:GetAttribute("OutTransparency") ~= nil then
				d.Transparency = d:GetAttribute("OutTransparency")
				d.CanCollide = d:GetAttribute("OutCollide")
				d.CanQuery = true
				d:SetAttribute("OutTransparency", nil)
				d:SetAttribute("OutCollide", nil)
			end
		elseif d:IsA("Decal") then
			if hide then
				if d:GetAttribute("OutTransparency") == nil then
					d:SetAttribute("OutTransparency", d.Transparency)
				end
				d.Transparency = 1
			elseif d:GetAttribute("OutTransparency") ~= nil then
				d.Transparency = d:GetAttribute("OutTransparency")
				d:SetAttribute("OutTransparency", nil)
			end
		end
	end
end

local function goOut(player: Player)
	local s = downed[player]
	if not s then
		return
	end
	downed[player] = nil
	s.prompt:Destroy()
	local c, h, root = s.character, s.humanoid, s.root
	if c:GetAttribute("DownMode") == "Ragdoll" then
		unragdoll(c, h)
	end
	for _, attr in { "BleedEndsAt", "BleedPaused", "ReviveBy", "ReviveStart", "ReviveDuration", "DownMode" } do
		c:SetAttribute(attr, nil)
	end
	h:UnequipTools()
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, holder in { c, backpack } do
		if holder then
			for _, tool in holder:GetChildren() do
				if tool:IsA("Tool") then
					tool.Parent = s.stash
				end
			end
		end
	end
	root.Anchored = true
	hideBody(c, true)
	c:SetAttribute("Out", true) -- Downed stays true
	player:SetAttribute("Out", true)
	out[player] = { character = c, humanoid = h, root = root, stash = s.stash }
	EconomyService.notice(player, "OUT FOR THIS WAVE — SPECTATING. YOU'RE BACK NEXT WAVE", "info")
end

local function returnOut(player: Player, at: CFrame?)
	local o = out[player]
	if not o then
		return
	end
	out[player] = nil
	local c, h, root = o.character, o.humanoid, o.root
	player:SetAttribute("Out", nil)
	player:SetAttribute("Downed", nil)
	if c.Parent then
		hideBody(c, false)
		c:SetAttribute("Out", nil)
		c:SetAttribute("Downed", nil)
		local shieldPart = c:FindFirstChild("DownedShield")
		if shieldPart then
			shieldPart:Destroy()
		end
		local regen = c:FindFirstChild("Health")
		if regen and regen:IsA("Script") then
			regen.Enabled = true
		end
		root.Anchored = false
		if at then
			root.CFrame = at
		end
		h.AutoRotate = true
		h.WalkSpeed = 16
		h.JumpPower = 50
		h.Health = h.MaxHealth
		for _, tool in o.stash:GetChildren() do
			tool.Parent = player:FindFirstChildOfClass("Backpack") or player
		end
		task.defer(function()
			local Loadout = require(ServerScriptService:WaitForChild("LoadoutService")) :: any
			pcall(Loadout.Grant, player, true)
		end)
	end
	o.stash:Destroy()
end

-- The revive timer ran out: spectate while a teammate is still standing (with nobody standing the match is over).
local function timeOut(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player and standing(other) then
			goOut(player)
			return
		end
	end
	eliminate(player)
end

local function goDown(player: Player, c: Model, h: Humanoid)
	local root = c:FindFirstChild("HumanoidRootPart")
	if downed[player] or not root or not root:IsA("BasePart") then
		return
	end
	-- can't be hurt while down
	local ff = Instance.new("ForceField")
	ff.Name = "DownedShield"
	ff.Visible = false
	ff.Parent = c
	local regen = c:FindFirstChild("Health")
	if regen and regen:IsA("Script") then
		regen.Enabled = false
	end
	h.Health = 1
	-- Claude (Nov 21, Ronaldo): with a teammate still standing you're KNOCKED: you sit up on the ground (DownedClient
	-- plays the pose), keep your gun and can keep shooting while you wait for a revive. The last one standing to go
	-- down falls as a ragdoll instead, and the team wipe screen follows a second later.
	local alone = true
	for _, other in Players:GetPlayers() do
		if other ~= player and standing(other) then
			alone = false
		end
	end
	local stash = Instance.new("Folder")
	stash.Name = "DownedTools_" .. player.UserId
	stash.Parent = ServerStorage
	h.WalkSpeed = 0
	h.JumpPower = 0
	if alone then
		h:UnequipTools()
		local backpack = player:FindFirstChildOfClass("Backpack")
		for _, holder in { c, backpack } do
			if holder then
				for _, tool in holder:GetChildren() do
					if tool:IsA("Tool") then
						tool.Parent = stash
					end
				end
			end
		end
		ragdoll(c, h)
	else
		h.AutoRotate = true
		c:SetAttribute("DownMode", "Knocked")
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RevivePrompt"
	prompt.ActionText = "Revive"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = CFG.ReviveHold -- each client shortens it for itself if it's a Medic (DownedClient)
	prompt.MaxActivationDistance = CFG.ReviveRange
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = root

	local s: State = {
		character = c,
		humanoid = h,
		root = root,
		endsAt = now() + CFG.BleedOut,
		paused = nil,
		reviver = nil,
		holdStart = 0,
		required = CFG.ReviveHold,
		prompt = prompt,
		stash = stash,
	}
	downed[player] = s
	if wipe.active then
		s.paused = CFG.BleedOut
	end
	c:SetAttribute("Downed", true)
	player:SetAttribute("Downed", true)
	setTimerAttrs(s)

	prompt.PromptButtonHoldBegan:Connect(function(reviver: Player)
		if downed[player] ~= s or reviver == player or not standing(reviver) then
			return
		end
		if s.reviver and s.reviver ~= reviver then
			return -- someone else is already reviving: first one wins
		end
		local rr = reviver.Character and reviver.Character:FindFirstChild("HumanoidRootPart")
		if not rr or ((rr :: BasePart).Position - root.Position).Magnitude > CFG.ReviveRange + 3 then
			return
		end
		s.reviver = reviver
		s.holdStart = os.clock()
		s.required = CFG.ReviveHold / reviveSpeed(reviver)
		-- the bleed timer waits while a revive is in progress
		if not s.paused then
			s.paused = math.max(0.5, s.endsAt - now())
			setTimerAttrs(s)
		end
		c:SetAttribute("ReviveBy", reviver.UserId)
		c:SetAttribute("ReviveStart", now())
		c:SetAttribute("ReviveDuration", s.required)
	end)
	prompt.PromptButtonHoldEnded:Connect(function(reviver: Player)
		if downed[player] == s and s.reviver == reviver then
			-- Roblox fires "hold ended" together with "triggered" when a hold completes, sometimes first: a hold
			-- that lasted the revive time counts as done (2-player test, Nov 18), a shorter one is a let-go.
			if standing(reviver) and os.clock() - s.holdStart >= s.required - 0.35 then
				standUp(player, CFG.ReviveHealth, CFG.Protection)
				EconomyService.notice(reviver, "YOU REVIVED " .. string.upper(player.DisplayName) .. "!", "good")
			else
				clearRevive(s)
			end
		end
	end)
	prompt.Triggered:Connect(function(reviver: Player)
		if downed[player] ~= s or s.reviver ~= reviver or not standing(reviver) then
			return
		end
		if os.clock() - s.holdStart < s.required - 0.35 then
			return -- held for less than the server's revive time
		end
		standUp(player, CFG.ReviveHealth, CFG.Protection)
		EconomyService.notice(reviver, "YOU REVIVED " .. string.upper(player.DisplayName) .. "!", "good")
	end)
end

local function watchCharacter(player: Player, c: Model)
	local h = c:WaitForChild("Humanoid", 10)
	if not h or not h:IsA("Humanoid") then
		return
	end
	h:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	h.BreakJointsOnDeath = false
	h.HealthChanged:Connect(function(health)
		if health <= 0.01 and inMatch(c) and player.Character == c and not downed[player] then
			goDown(player, c, h)
		end
	end)
	-- a death the client didn't stop (e.g. before the client turned the Dead state off): normal death flow
	h.Died:Connect(function()
		local s = downed[player]
		if s and s.character == c then
			downed[player] = nil
			s.prompt:Destroy()
			s.stash:Destroy()
			player:SetAttribute("Downed", nil)
		end
	end)
	c:GetAttributeChangedSignal("InMatch"):Connect(function()
		if not inMatch(c) and downed[player] then
			standUp(player, 1, 0) -- match over while down: just stand up
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- Team wipe

local function pauseEnemies(on: boolean)
	for _, folder in workspace:GetChildren() do
		if folder.Name == "ActiveEnemies" then
			for _, enemy in folder:GetChildren() do
				local root = enemy:IsA("Model") and enemy:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					if on then
						if not root.Anchored then
							root:SetAttribute("WipePaused", true)
							root.Anchored = true
						end
					elseif root:GetAttribute("WipePaused") then
						root:SetAttribute("WipePaused", nil)
						root.Anchored = false
					end
				end
			end
		end
	end
end

local function spawnPoints(): { CFrame }
	local arena = workspace:FindFirstChild("ArenaFloor")
	local pointer = arena and arena:FindFirstChild("MapModel")
	local map = pointer and (pointer :: ObjectValue).Value
	local folder = map and map:FindFirstChild("PlayerSpawns")
	local list = {}
	if folder then
		local points = folder:GetChildren()
		table.sort(points, function(a, b)
			return a.Name < b.Name
		end)
		for _, p in points do
			if p:IsA("BasePart") then
				table.insert(list, p.CFrame + Vector3.new(0, 3, 0))
			end
		end
	end
	return list
end

-- RoundManager calls this when nobody in the run is standing. Returns true if the run goes on.
function DownedService.resolveWipe(participants: { [Player]: Model }): boolean
	local anyDowned = false
	for player in participants do
		if downed[player] then
			anyDowned = true
		end
	end
	if not anyDowned then
		return false
	end
	wipe.active, wipe.revived = true, false
	wipe.endsAt = now() + WIPE.DecisionSeconds
	for _, s in downed do
		if not s.paused then
			s.paused = math.max(1, s.endsAt - now())
			setTimerAttrs(s)
		end
	end
	pauseEnemies(true)
	status:SetAttribute("WipeEndsAt", wipe.endsAt)
	status:SetAttribute("TeamWipe", true)
	local someoneUp = false
	while now() < wipe.endsAt and not wipe.revived do
		local stillDown = false
		for player in participants do
			if standing(player) then
				someoneUp = true -- a self revive got someone up: the run simply goes on
			end
			if downed[player] then
				stillDown = true
			end
		end
		if someoneUp or not stillDown then
			break -- someone's up, or everyone chose BACK TO LOBBY NOW
		end
		task.wait(0.1)
	end
	local revived = wipe.revived
	wipe.active = false
	status:SetAttribute("TeamWipe", false)
	status:SetAttribute("WipeEndsAt", nil)
	if revived then
		local points = spawnPoints()
		local i = 0
		for player in participants do
			if downed[player] then
				i += 1
				standUp(player, 1, WIPE.Protection, points[(i - 1) % math.max(1, #points) + 1])
			end
		end
	end
	-- timers run again for anyone still down
	for _, s in downed do
		if s.paused and not s.reviver then
			s.endsAt = now() + s.paused
			s.paused = nil
			setTimerAttrs(s)
		end
	end
	pauseEnemies(false)
	if revived or someoneUp then
		return true
	end
	for player in participants do
		if downed[player] then
			eliminate(player)
		end
	end
	return false
end

-- End of a cleared wave: everyone still down gets back up (no shield needed, the wave is over).
function DownedService.reviveAll(participants: { [Player]: Model })
	for player in participants do
		if downed[player] then
			standUp(player, CFG.ReviveHealth, 0)
		end
	end
	-- Claude (Nov 22): spectators come back for the next wave, at the arena's player spawns
	local points = spawnPoints()
	local i = 0
	for player in participants do
		if out[player] then
			i += 1
			returnOut(player, points[(i - 1) % math.max(1, #points) + 1])
		end
	end
end

-- Run over: nobody stays down.
function DownedService.clearAll()
	for player in downed do
		standUp(player, 1, 0)
	end
	for player in out do
		returnOut(player, nil)
	end
end

---------------------------------------------------------------------------------------------------

function DownedService.Init() end

function DownedService.Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(c)
			watchCharacter(player, c)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local s = downed[player]
		if s then
			downed[player] = nil
			s.prompt:Destroy()
			s.stash:Destroy()
		end
		local o = out[player]
		if o then
			out[player] = nil
			o.stash:Destroy()
		end
		-- a reviver leaving breaks their revive
		for _, other in downed do
			if other.reviver == player then
				clearRevive(other)
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		local t = now()
		for player, s in downed do
			if s.reviver then
				local r = s.reviver
				local rr = r.Character and r.Character:FindFirstChild("HumanoidRootPart")
				if not standing(r) or not rr or ((rr :: BasePart).Position - s.root.Position).Magnitude > CFG.ReviveRange + 3 then
					clearRevive(s) -- walked away, went down or left
				elseif os.clock() - s.holdStart >= s.required then
					-- held long enough: the server finishes the revive (doesn't wait on the prompt's Triggered)
					standUp(player, CFG.ReviveHealth, CFG.Protection)
					EconomyService.notice(r, "YOU REVIVED " .. string.upper(player.DisplayName) .. "!", "good")
				end
			elseif not s.paused and t >= s.endsAt then
				timeOut(player) -- Claude (Nov 22): spectate until the next wave
			end
		end
	end)

	-- Robux: self revive (only while down) and team revive (only during the wipe window)
	PurchaseService.setCanPrompt("SelfRevive", function(player)
		return downed[player] ~= nil, "notNow"
	end)
	PurchaseService.setCanPrompt("TeamRevive", function(player)
		return wipe.active and inMatch(player.Character), "notNow"
	end)
	PurchaseService.setUseNow("SelfRevive", function(player)
		if not downed[player] then
			return false
		end
		standUp(player, CFG.ReviveHealth, WIPE.Protection)
		return true
	end)
	PurchaseService.setUseNow("TeamRevive", function(player)
		if not wipe.active or wipe.revived or not inMatch(player.Character) then
			return false -- window over or someone else already paid: the purchase is kept as a token
		end
		wipe.revived = true
		for _, p in Players:GetPlayers() do
			if inMatch(p.Character) then
				EconomyService.notice(p, string.upper(player.DisplayName) .. " REVIVED THE TEAM!", "good")
			end
		end
		return true
	end)
	-- Claude (Nov 21): BACK TO LOBBY NOW on the YOU'RE DOWN / TEAM WIPED cards: give up and go back to the lobby
	-- Claude (Nov 22): also while spectating. A match server sends the player to a lobby with room; Studio (local
	-- matches) respawns them in the lobby. LeftMatch keeps RoundManager from bringing them back.
	EconomyService.handle("GiveUpDowned", function(player)
		if not downed[player] and not out[player] then
			return { ok = false, reason = "notNow" }
		end
		player:SetAttribute("LeftMatch", true)
		if ServerRole.isMatch() then
			local ok = pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, { player })
			end)
			if ok then
				return { ok = true }
			end
		end
		if out[player] then
			returnOut(player, nil)
			if player.Parent == Players then
				player:LoadCharacter()
			end
		else
			eliminate(player)
		end
		return { ok = true }
	end)
	-- saved tokens (bought earlier, the moment had passed) are used for free
	EconomyService.handle("UseSavedRevive", function(player, kind)
		if kind == "self" then
			if not downed[player] then
				return { ok = false, reason = "notNow" }
			end
			if not PurchaseService.takeToken(player, "selfRevives") then
				return { ok = false, reason = "none" }
			end
			standUp(player, CFG.ReviveHealth, WIPE.Protection)
			return { ok = true }
		elseif kind == "team" then
			if not wipe.active or wipe.revived or not inMatch(player.Character) then
				return { ok = false, reason = "notNow" }
			end
			if not PurchaseService.takeToken(player, "teamRevives") then
				return { ok = false, reason = "none" }
			end
			wipe.revived = true
			return { ok = true }
		end
		return { ok = false, reason = "bad" }
	end)
end

-- (Classes / ClassGear kept for the Medic revive speed above)
local _ = Classes and ClassGear

return DownedService
