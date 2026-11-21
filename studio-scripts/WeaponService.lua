--!strict
-- WeaponService: server truth for every gun (Jumpstart Guide, section 10).
-- The client shows hits instantly; this service decides ammo, fire rate, whether the shot was
-- possible, and damage. Checks run cheapest first and reject silently. Only values no honest
-- client can produce add a strike; repeated strikes kick.
--
-- Day 2 scope: the pistol is handed out in the lobby shooting yard only. While a character has
-- InMatch = true the old round flow (RoundManager + SMGService) still owns weapons, until cutover.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared.Config.Weapons)
local Combat = require(Shared.Config.Combat)
local Damage = require(Shared.Logic.Damage)
local ShotCheck = require(Shared.Logic.ShotCheck)
local TokenBucket = require(Shared.Logic.TokenBucket)
local Net = require(Shared.Net)

local TargetRegistry = require(script.Parent.TargetRegistry)

type WeaponConfig = Weapons.WeaponConfig

type PlayerState = {
	weaponId: string?,
	tool: Tool?,
	ammo: number,
	reloadingUntil: number,
	reloadToken: number,
	fireBucket: TokenBucket.Bucket?,
	reloadBucket: TokenBucket.Bucket,
	strikes: { number },
	rateRejects: { number },
}

local LOBBY_WEAPON = "pistol"
local IS_STUDIO = RunService:IsStudio()

local WeaponService = {}

local states: { [Player]: PlayerState } = {}
local fireRemote: RemoteEvent
local reloadRemote: RemoteEvent
local hitConfirmRemote: RemoteEvent
local ammoSyncRemote: RemoteEvent
local shotFxRemote: UnreliableRemoteEvent

------------------------------------------------------------------------------------------------
-- Strikes and Studio debug counters
------------------------------------------------------------------------------------------------

local function debugCount(player: Player, accepted: boolean, reason: string?)
	if not IS_STUDIO then
		return
	end
	local key = if accepted then "Dbg_ShotsAccepted" else "Dbg_ShotsRejected"
	player:SetAttribute(key, ((player:GetAttribute(key) :: number?) or 0) + 1)
	if reason then
		player:SetAttribute("Dbg_LastReject", reason)
	end
end

local function addStrike(player: Player, state: PlayerState, reason: string)
	local now = os.clock()
	local strikes = state.strikes
	while strikes[1] ~= nil and now - strikes[1] > Combat.StrikeWindowSeconds do
		table.remove(strikes, 1)
	end
	table.insert(strikes, now)
	if IS_STUDIO then
		player:SetAttribute("Dbg_Strikes", #strikes)
	end
	if #strikes == 1 or #strikes % 5 == 0 then
		warn(`[WeaponService] strike {#strikes} for {player.Name} ({player.UserId}): {reason}`)
	end
	if #strikes >= Combat.StrikeKickThreshold then
		warn(`[WeaponService] kicking {player.Name} ({player.UserId}) after {#strikes} strikes`)
		player:Kick("Disconnected: unusual weapon activity.")
	end
end

local function reject(player: Player, state: PlayerState?, reason: string, strike: boolean)
	debugCount(player, false, reason)
	if strike and state then
		addStrike(player, state, reason)
	end
end

------------------------------------------------------------------------------------------------
-- Equip / state
------------------------------------------------------------------------------------------------

local function newState(): PlayerState
	return {
		weaponId = nil,
		tool = nil,
		ammo = 0,
		reloadingUntil = 0,
		reloadToken = 0,
		fireBucket = nil,
		reloadBucket = TokenBucket.new(2, 1, os.clock()),
		strikes = {},
		rateRejects = {},
	}
end

local function syncAmmo(player: Player, state: PlayerState)
	if state.weaponId then
		ammoSyncRemote:FireClient(player, state.weaponId, state.ammo, os.clock() < state.reloadingUntil)
	end
end

local function clearWeapon(state: PlayerState)
	state.reloadToken += 1
	state.reloadingUntil = 0
	if state.tool then
		state.tool:Destroy()
	end
	state.tool = nil
	state.weaponId = nil
end

local function giveWeapon(player: Player, weaponId: string)
	local state = states[player]
	local config = Weapons[weaponId]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if state == nil or config == nil or character == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	if state.weaponId == weaponId and state.tool and state.tool.Parent ~= nil then
		return
	end
	clearWeapon(state)

	local template = ServerStorage:FindFirstChild("Weapons") and (ServerStorage :: any).Weapons:FindFirstChild(weaponId)
	if template == nil or not template:IsA("Tool") then
		warn(`[WeaponService] no Tool template at ServerStorage.Weapons.{weaponId}`)
		return
	end
	local tool = template:Clone() :: Tool
	tool:SetAttribute("WeaponId", weaponId)
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true

	state.weaponId = weaponId
	state.tool = tool
	state.ammo = config.magazine
	state.fireBucket = TokenBucket.new(Combat.BucketCapacity, config.rpm / 60 * Combat.RateAllowance, os.clock())

	local backpack = player:FindFirstChildOfClass("Backpack")
	tool.Parent = backpack or character
	humanoid:EquipTool(tool)
	syncAmmo(player, state)
end

local function isInMatch(character: Model?): boolean
	return character ~= nil and character:GetAttribute("InMatch") == true
end

local function isInPracticeCourtyard(character: Model?, padding: number?): boolean
 if character == nil then return false end
 local root = character:FindFirstChild("HumanoidRootPart")
 local humanoid = character:FindFirstChildOfClass("Humanoid")
 local lobby = Workspace:FindFirstChild("StationLobby")
 local courtyard = lobby and lobby:FindFirstChild("13_WoodlandRange")
 local zone = courtyard and courtyard:FindFirstChild("PracticeZone")
 if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not zone or not zone:IsA("BasePart") then return false end
 local edge = padding or 0
 -- Claude (Nov 21, range expansion): the range is L-shaped now, so it has more than one zone box; any part of the
 -- range named PracticeZone... (PracticeZone, PracticeZone2) counts
 for _, box in courtyard:GetChildren() do
  if box:IsA("BasePart") and string.sub(box.Name, 1, 12) == "PracticeZone" then
   local p = box.CFrame:PointToObjectSpace(root.Position)
   local half = box.Size / 2
   if math.abs(p.X) <= half.X + edge and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z + edge then return true end
  end
 end
 return false
end

local function refreshLoadout(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	if isInMatch(player.Character) or not isInPracticeCourtyard(player.Character, if state.weaponId then 1.5 else 0) then
  if state.weaponId or state.tool then clearWeapon(state) end
 else
  giveWeapon(player, LOBBY_WEAPON)
 end
end

local function onCharacterAdded(player: Player, character: Model)
	local state = states[player]
	if state then
		clearWeapon(state)
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or player.Character ~= character then
		return
	end
	character:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player.Character == character then
			refreshLoadout(player)
		end
	end)
	;(humanoid :: Humanoid).Died:Connect(function()
		local s = states[player]
		if s and player.Character == character then
			clearWeapon(s)
		end
	end)
	task.defer(refreshLoadout, player)
end

local function onPlayerAdded(player: Player)
	states[player] = newState()
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

------------------------------------------------------------------------------------------------
-- Fire
------------------------------------------------------------------------------------------------

local staticParams = RaycastParams.new()
staticParams.FilterType = Enum.RaycastFilterType.Exclude
staticParams.IgnoreWater = true

local function refreshStaticFilter()
	-- Line of sight is tested against static geometry only: never players, targets or enemies.
	local exclude: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	for _, model in game:GetService("CollectionService"):GetTagged("Damageable") do
		table.insert(exclude, model)
	end
	local enemies = Workspace:FindFirstChild("ActiveEnemies")
	if enemies then
		table.insert(exclude, enemies)
	end
	staticParams.FilterDescendantsInstances = exclude
end

local function blockedBetween(from: Vector3, to: Vector3): boolean
	local delta = to - from
	if delta.Magnitude < 0.5 then
		return false
	end
	local result = Workspace:Raycast(from, delta, staticParams)
	return result ~= nil and (result.Position - from).Magnitude < delta.Magnitude - 0.5
end

local function rateLimited(player: Player, state: PlayerState)
	-- An honest client never exceeds its gun's fire rate (it limits itself), so a burst of
	-- rate rejects inside one second is spam. Strike once per burst.
	local now = os.clock()
	local list = state.rateRejects
	while list[1] ~= nil and now - list[1] > 1 do
		table.remove(list, 1)
	end
	table.insert(list, now)
	reject(player, state, "rate", #list == 6)
end

local function broadcastShot(shooter: Player, weaponId: string, origin: Vector3, endPos: Vector3)
	for _, other in Players:GetPlayers() do
		if other ~= shooter then
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - origin).Magnitude <= Combat.ShotFxRadius then
				shotFxRemote:FireClient(other, shooter.UserId, weaponId, origin, endPos)
			end
		end
	end
end

local function onFire(player: Player, weaponId: any, origin: any, direction: any, targetId: any, hitPos: any, claimHead: any)
	local state = states[player] if isInMatch(player.Character) or not isInPracticeCourtyard(player.Character, 1.5) then
  refreshLoadout(player)
  return
 end
	if state == nil then
		return
	end
	-- 1. Types (cheapest). Malformed input from a real client is impossible.
	if type(weaponId) ~= "string" or (targetId ~= nil and type(targetId) ~= "number") or (claimHead ~= nil and type(claimHead) ~= "boolean") then
		reject(player, state, "malformed", true)
		return
	end
	local config: WeaponConfig? = Weapons[weaponId]
	if config == nil then
		reject(player, state, "unknown_weapon", true)
		return
	end

	-- 2. Equipped, alive, the tool is in hand. The client's claim is ignored.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if state.weaponId ~= weaponId or state.tool == nil or state.tool.Parent ~= character or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		reject(player, state, "not_equipped", false)
		return
	end

	-- 3. Reload timed on the server (small grace for latency).
	local now = os.clock()
	if now < state.reloadingUntil - Combat.ReloadGraceSeconds then
		reject(player, state, "reloading", false)
		return
	end

	-- 4. Fire rate.
	local bucket = state.fireBucket
	if bucket == nil or not TokenBucket.take(bucket, now) then
		rateLimited(player, state)
		return
	end

	-- 5. Ammo. The shot is spent from here on, even if the claim is rejected below,
	--    so the server's magazine stays in step with the client's.
	if state.ammo <= 0 then
		reject(player, state, "empty", false)
		syncAmmo(player, state)
		return
	end
	state.ammo -= 1

	-- 6. Geometry: origin, direction, range, angle, target position (pure checks).
	local ping = ShotCheck.clampPing(player:GetNetworkPing(), Combat)
	local target = if type(targetId) == "number" then TargetRegistry.get(targetId) else nil
	if hitPos ~= nil and (target == nil or not TargetRegistry.isAlive(target)) then
		reject(player, state, "no_target", false)
		return
	end
	local targetPos, headPos = nil, nil
	if target then
		targetPos, headPos = TargetRegistry.positionAt(target, now - ping)
	end
	local ok, reason, strike, isHead = ShotCheck.validate({
		origin = origin,
		direction = direction,
		hitPos = hitPos,
		claimHead = claimHead == true,
	}, {
		rootPos = (root :: BasePart).Position,
		pingSeconds = ping,
		maxRange = config.maxRange,
		spreadDeg = config.spreadDeg,
		tolerances = Combat,
		targetPos = targetPos,
		targetSpeed = if target then TargetRegistry.speed(target) else nil,
		headPos = headPos,
		headRadius = if target then TargetRegistry.headRadius(target) else nil,
	})
	if not ok then
		reject(player, state, reason or "invalid", strike)
		return
	end

	-- 7. Line of sight against static map geometry only.
	local shotOrigin: Vector3 = origin
	local shotDirection: Vector3 = direction
	if hitPos ~= nil and blockedBetween(shotOrigin, hitPos) then
		reject(player, state, "no_los", false)
		return
	end

	-- 8. Apply. Damage comes from config only; the client never sends a number.
	local endPos: Vector3
	if target ~= nil and hitPos ~= nil then
		local distance = (hitPos - shotOrigin).Magnitude
		local amount = Damage.perBullet(config, distance, isHead, 0)
		local dealt, killed = TargetRegistry.applyDamage(target, amount, player, isHead)
		hitConfirmRemote:FireClient(player, target.id, dealt, isHead, killed)
		endPos = hitPos
	else
		local result = Workspace:Raycast(shotOrigin, shotDirection * config.maxRange, staticParams)
		endPos = if result then result.Position else shotOrigin + shotDirection * config.maxRange
	end
	debugCount(player, true, nil)
	broadcastShot(player, config.id, shotOrigin, endPos)
end

------------------------------------------------------------------------------------------------
-- Reload
------------------------------------------------------------------------------------------------

local function onReload(player: Player, weaponId: any)
	local state = states[player] if isInMatch(player.Character) or not isInPracticeCourtyard(player.Character, 1.5) then
  refreshLoadout(player)
  return
 end
	if state == nil then
		return
	end
	if type(weaponId) ~= "string" then
		reject(player, state, "malformed", true)
		return
	end
	local now = os.clock()
	if not TokenBucket.take(state.reloadBucket, now) then
		return
	end
	local config = Weapons[weaponId]
	if config == nil or state.weaponId ~= weaponId or now < state.reloadingUntil or state.ammo >= config.magazine then
		syncAmmo(player, state)
		return
	end
	state.reloadingUntil = now + config.reloadTime
	state.reloadToken += 1
	local token = state.reloadToken
	task.delay(config.reloadTime, function()
		if states[player] == state and state.reloadToken == token and state.weaponId == weaponId then
			state.ammo = config.magazine -- reserve ammo is infinite
			syncAmmo(player, state)
		end
	end)
end

------------------------------------------------------------------------------------------------

function WeaponService.Init()
	fireRemote = Net.get("Fire") :: RemoteEvent
	reloadRemote = Net.get("Reload") :: RemoteEvent
	hitConfirmRemote = Net.get("HitConfirm") :: RemoteEvent
	ammoSyncRemote = Net.get("AmmoSync") :: RemoteEvent
	shotFxRemote = Net.get("ShotFx") :: UnreliableRemoteEvent
end

function WeaponService.Start()
	fireRemote.OnServerEvent:Connect(onFire)
	reloadRemote.OnServerEvent:Connect(onReload)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		if state then
			clearWeapon(state)
		end
		states[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	refreshStaticFilter()
	local accumulator = 0
 local courtyardAccumulator = 0
 RunService.Heartbeat:Connect(function(dt)
  courtyardAccumulator += dt
  if courtyardAccumulator >= 0.2 then
   courtyardAccumulator = 0
   for _, player in Players:GetPlayers() do refreshLoadout(player) end
  end
  accumulator += dt
		if accumulator >= 1 then
			accumulator = 0
			refreshStaticFilter()
		end
	end)
end

return WeaponService
