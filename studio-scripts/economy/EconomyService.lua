--!strict
-- Claude (Nov 17, Carlos's economy brief): EconomyService. Owns Coins, gun ownership, match health upgrades and
-- Best Wave. Every change goes through the player's profile (DataService) and is published as attributes.
-- The one client entry point is the Shop RemoteFunction; other services add their own actions with
-- EconomyService.handle(action, fn) (ClassService, PurchaseService).
-- Studio location: ServerScriptService.Server.Services.EconomyService (ModuleScript). Repo mirror, Nov 21 2026.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Economy = require(Shared.Config.Economy)
local Shop = require(Shared.Logic.Shop)
local TokenBucket = require(Shared.Logic.TokenBucket)
local DataService = require(script.Parent.DataService)

local EconomyService = {}

type Result = { ok: boolean, reason: string?, [string]: any }
type Handler = (player: Player, arg: any) -> Result

local handlers: { [string]: Handler } = {}
local buckets: { [Player]: any } = {}
local matchHealth: { [Player]: { bought: number, added: number } } = {}
local event: RemoteEvent

-- Claude (Nov 21, Ronaldo: "every time a game starts they start with 0 coins, it's like a backpack they collect during
-- the game, but when they come back they have a bank account"): two pots. The BANK is the saved data.coins. The
-- BACKPACK starts at 0 when a player enters a run and counts the Coins earned in it; during the run the HUD's Coins
-- show the backpack and buying in the match spends from it. Every Coin earned also goes straight into the bank
-- (bank = what you had + the backpack), so nothing is lost if someone leaves mid-run; when the run ends the backpack
-- is emptied ("+N COINS SAVED TO YOUR BANK") and the lobby shows the bank again. Robux Coin packs go to the bank only.
-- Attributes: Coins (what the HUD shows), BankCoins (the bank), RunCoins (the backpack, nil outside a run).
local backpack: { [Player]: number } = {}
local function showBackpack(player: Player)
	player:SetAttribute("RunCoins", backpack[player])
	DataService.RefreshSummary(player)
end

function EconomyService.handle(action: string, fn: Handler)
	handlers[action] = fn
end

function EconomyService.notice(player: Player, text: string, kind: string?)
	event:FireClient(player, "Notice", text, kind or "info")
end

local function publishOwned(player: Player, data: any)
	local owned = {}
	for id, yes in data.weapons.owned do
		if yes then
			table.insert(owned, id)
		end
	end
	table.sort(owned)
	player:SetAttribute("OwnedWeapons", table.concat(owned, ","))
end

-- Coins -----------------------------------------------------------------------------------------

function EconomyService.addCoins(player: Player, amount: number, at: Vector3?, toBank: boolean?): boolean
	local data = DataService.GetData(player)
	if not data or amount <= 0 or amount ~= amount then
		return false
	end
	data.coins = math.floor(data.coins + amount)
	if backpack[player] and not toBank then
		backpack[player] = math.floor(backpack[player] + amount)
	end
	showBackpack(player)
	event:FireClient(player, "Coins", math.floor(amount), at)
	return true
end

-- Takes `amount` Coins if the player has them. Never goes below zero.
function EconomyService.spend(player: Player, amount: number): boolean
	local data = DataService.GetData(player)
	local wallet = if data then (backpack[player] or data.coins) else 0 -- in a run you spend from the backpack
	if not data or amount < 0 or amount ~= amount or wallet < amount or data.coins < amount then
		return false
	end
	data.coins -= amount
	if backpack[player] then
		backpack[player] -= amount
	end
	showBackpack(player)
	return true
end

-- The kill reward, called once per kill by PlayerProgression (its XPGranted flag already makes it once).
function EconomyService.awardKill(player: Player, enemy: Model)
	local boss = enemy:GetAttribute("IsBoss") == true
	local coins = Shop.coinsForKill(enemy:GetAttribute("KillXP"), boss, Economy.KillCoins, enemy.Name, enemy:GetAttribute("WaveNumber"))
	local root = enemy:FindFirstChild("HumanoidRootPart")
	EconomyService.addCoins(player, coins, if root and root:IsA("BasePart") then root.Position else nil)
end

-- Guns -------------------------------------------------------------------------------------------

function EconomyService.owns(player: Player, id: string): boolean
	local data = DataService.GetData(player)
	return data ~= nil and data.weapons.owned[id] == true
end

-- Gives the next gun in the ladder for free (Robux purchase). Returns its id, or nil when all are owned.
function EconomyService.grantNextWeapon(player: Player): string?
	local data = DataService.GetData(player)
	if not data then
		return nil
	end
	local id = Shop.nextToBuy(Economy.WeaponOrder, data.weapons.owned)
	if id then
		data.weapons.owned[id] = true
		publishOwned(player, data)
	end
	return id
end

local function selectWeapon(player: Player, id: string)
	local data = DataService.GetData(player)
	if data then
		data.weapons.selected = id
	end
	local Loadout = require(ServerScriptService:WaitForChild("LoadoutService")) :: any
	Loadout.Select(player, id)
end

handlers.BuyWeapon = function(player, id)
	local data = DataService.GetData(player)
	if not data or type(id) ~= "string" then
		return { ok = false, reason = "unknown" }
	end
	local ok, reason, price = Shop.canBuy(Economy.WeaponOrder, Economy.WeaponPrices, data.weapons.owned, backpack[player] or data.coins, id)
	if not ok then
		return { ok = false, reason = reason, price = price, coins = data.coins }
	end
	if not EconomyService.spend(player, price :: number) then
		return { ok = false, reason = "funds", price = price, coins = data.coins }
	end
	data.weapons.owned[id] = true
	publishOwned(player, data)
	selectWeapon(player, id)
	return { ok = true, id = id, price = price }
end

handlers.Equip = function(player, id)
	if type(id) ~= "string" or not EconomyService.owns(player, id) then
		return { ok = false, reason = "notOwned" }
	end
	selectWeapon(player, id)
	return { ok = true, id = id }
end

-- Match health -----------------------------------------------------------------------------------

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return if h and h.Health > 0 then h else nil
end

handlers.BuyHealth = function(player)
	local c = player.Character
	local h = humanoidOf(player)
	if not c or not h or c:GetAttribute("InMatch") ~= true then
		return { ok = false, reason = "notInMatch" }
	end
	if player:GetAttribute("Downed") == true then
		return { ok = false, reason = "downed" }
	end
	local cfg = Economy.MatchHealth
	local state = matchHealth[player] or { bought = 0, added = 0 }
	local price = Shop.healthPrice(state.bought, cfg)
	if not price then
		return { ok = false, reason = "max" }
	end
	if not EconomyService.spend(player, price) then
		return { ok = false, reason = "funds", price = price }
	end
	state.bought += 1
	state.added += cfg.Amount
	matchHealth[player] = state
	h.MaxHealth += cfg.Amount
	h.Health = math.min(h.MaxHealth, h.Health + cfg.Amount)
	player:SetAttribute("HealthUpgrades", state.bought)
	return { ok = true, bought = state.bought, max = h.MaxHealth }
end

-- Back to normal health when the match ends (RoundManager) or the character is gone.
function EconomyService.resetMatchHealth(player: Player)
	local state = matchHealth[player]
	matchHealth[player] = nil
	player:SetAttribute("HealthUpgrades", 0)
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if h and state and state.added > 0 then
		h.MaxHealth = math.max(1, h.MaxHealth - state.added)
		h.Health = math.min(h.Health, h.MaxHealth)
	end
end

-- Best Wave --------------------------------------------------------------------------------------

-- Called when a wave begins, for each player in it. Saves a new record and updates the leaderboard.
function EconomyService.recordWave(player: Player, wave: number)
	local data = DataService.GetData(player)
	if not data or wave <= (data.stats.bestWave or 0) then
		return
	end
	data.stats.bestWave = wave
	player:SetAttribute("BestWave", wave)
	local stats = player:FindFirstChild("leaderstats")
	local best = stats and stats:FindFirstChild("Best Wave")
	if best and best:IsA("IntValue") then
		best.Value = wave
	end
end

-- Studio only: test helpers (the Studio test menu and QA). Never active in a live server.
if game:GetService("RunService"):IsStudio() then
	handlers.StudioCoins = function(player, amount)
		EconomyService.addCoins(player, math.clamp(tonumber(amount) or 1000, 1, 1e7))
		return { ok = true }
	end
	handlers.StudioReset = function(player)
		local data = DataService.GetData(player)
		if data then
			data.coins = 0
			data.weapons = { owned = { StarterSMG = true }, selected = "StarterSMG" }
			data.class = { selected = "Regular", upgrades = {} }
			for _, name in player:GetAttributes() do
				if string.sub(name, 1, 5) == "Gear_" then
					player:SetAttribute(name, nil)
				end
			end
			publishOwned(player, data)
			DataService.RefreshSummary(player)
		end
		return { ok = true }
	end
end

-------------------------------------------------------------------------------------------------

-- Claude (Nov 21): the backpack. startRun when a player's character enters a match (watched in Start), endRun for
-- everyone when the run ends (RoundManager, at the results).
function EconomyService.startRun(player: Player)
	if backpack[player] == nil and DataService.GetData(player) then
		backpack[player] = 0
		showBackpack(player)
		EconomyService.notice(player, "NEW GAME: YOUR BACKPACK STARTS AT 0 COINS", "info")
	end
end

function EconomyService.endRun(player: Player)
	local n = backpack[player]
	if n == nil then
		return
	end
	backpack[player] = nil
	if player.Parent == Players then
		showBackpack(player)
		if n > 0 then
			EconomyService.notice(player, `+{n} COINS SAVED TO YOUR BANK`, "good")
		end
	end
end

function EconomyService.endAllRuns()
	for player in backpack do
		EconomyService.endRun(player)
	end
end

function EconomyService.Init()
	event = Net.get("EconomyEvent") :: RemoteEvent
end

function EconomyService.Start()
	local shop = Net.get("Shop") :: RemoteFunction
	shop.OnServerInvoke = function(player: Player, action: any, arg: any): Result
		if type(action) ~= "string" then
			return { ok = false, reason = "bad" }
		end
		local bucket = buckets[player]
		if not bucket then
			bucket = TokenBucket.new(6, 4, os.clock())
			buckets[player] = bucket
		end
		if not TokenBucket.take(bucket, os.clock()) then
			return { ok = false, reason = "slow" }
		end
		local fn = handlers[action]
		if not fn or not DataService.IsLoaded(player) then
			return { ok = false, reason = "bad" }
		end
		local ok, result = pcall(fn, player, arg)
		if not ok then
			warn(`[EconomyService] {action} failed for {player.UserId}: {result}`)
			return { ok = false, reason = "error" }
		end
		return result
	end
	DataService.ProfileLoaded:Connect(function(player: Player, data: any)
		player:SetAttribute("SelectedWeapon", data.weapons.selected or "StarterSMG")
	end)
	for _, player in Players:GetPlayers() do
		local data = DataService.GetData(player)
		if data then
			player:SetAttribute("SelectedWeapon", data.weapons.selected or "StarterSMG")
		end
	end
	-- Claude (Nov 21): a character entering a match starts that player's backpack (once per run)
	local function watch(player: Player)
		local function onCharacter(c: Model)
			local function check()
				if c:GetAttribute("InMatch") == true then
					EconomyService.startRun(player)
				end
			end
			c:GetAttributeChangedSignal("InMatch"):Connect(check)
			check()
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		backpack[player] = nil
		buckets[player] = nil
		matchHealth[player] = nil
	end)
end

return EconomyService
