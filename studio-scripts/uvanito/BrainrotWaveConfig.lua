-- Claude (Nov 18 2026, Ronaldo's wave plan): "more chaotic, have them pouring in". The old plan (slow Camello waves,
-- Crocodilo replacing Camello, Udin taking over, imported roster share, Giants, bosses at 5/10/15/25 and every 5
-- after 30) is kept in ServerStorage.BrainrotWaveConfig_BeforeChaos.
--
-- Every Brainrot type starts at its own wave and then gets 2 more every wave after that:
--   Frigo Camelo       waves 1-5: 4, 8, 12, 16, 20; then +2 a wave (30 at wave 10, 40 at 15, 90 at 40)
--   Uvanito            from wave 5: 5, then +2 a wave (15 at wave 10, 25 at 15)
--   Crocodilo          from wave 10: 2, then +2 a wave (12 at wave 15)
--   Udin Din Din Dun   from wave 15: 5, then +2 a wave (15 at wave 20)
--   Cappuccino         from wave 20: 1, +1 a wave, never more than 6 (he is overpowered)
-- Bosses: wave 20 Lirili Larila (his only appearance), wave 40 Brr Brr Patapim, wave 60 La Vaca Saturnita.
-- Wave 25 is the only air strike: 6 Bombardiro Crocodilo planes and nothing on the ground.
-- The run ends after wave 40 for now (more Brainrots are coming).
-- Enemies pour in faster as the waves go (SpawnInterval), with at most MaxAlive alive at once so servers keep up;
-- as players kill them, the rest keep coming.
-- Claude (Nov 21, Ronaldo: "why did the game stop at wave 40, it's supposed to continue to wave 60"): the run now goes on
-- to wave 60 and ends with La Vaca Saturnita (it used to stop after wave 40 "for now").
-- Claude (Nov 21, Ronaldo: "I'm gonna keep going with waves, that's not the end, it's basically how far can someone go"):
-- no last wave any more. The run goes on until the team wipes; the results screen always says RUN OVER and shows the
-- wave reached. (MaxWaves stays as a name because RoundManager and the Studio test panel read it.)
local Waves = { MaxWaves = math.huge }

-- { kind, first wave, count on its first wave, extra per wave, cap }
local SCHEDULE = {
	{ "FrigoCamello", 1, 4, 2, math.huge },
	{ "UvanitoPecorarito", 5, 5, 2, math.huge },
	{ "Crocodilo", 10, 2, 2, math.huge },
	{ "UdinDinDinDun", 15, 5, 2, math.huge },
	{ "CappuccinoAssassino", 20, 1, 1, 6 },
}

function Waves.CountOf(kind, wave)
	for _, s in SCHEDULE do
		if s[1] == kind then
			if wave < s[2] then
				return 0
			end
			if kind == "FrigoCamello" then
				return if wave <= 5 then 4 * wave else 20 + 2 * (wave - 5) -- 4, 8, 12, 16, 20, then 22, 24 ...
			end
			return math.min(s[5], s[3] + s[4] * (wave - s[2]))
		end
	end
	return 0
end

local bosses = {
	[20] = { Kind = "LiriliLarila", Health = 600, XP = 120 },
	[40] = { Kind = "BrrBrrPatapimBoss", Health = 1500, XP = 250 },
	[60] = { Kind = "LaVacaSaturnita", Health = 2500, XP = 400 },
}
function Waves.BossAt(wave)
	return bosses[wave]
end

-- The air strike (RoundManager and EnemyService read these instead of rolling a random raid).
local AIR_RAIDS = {
	[25] = { Count = 6, Kind = "BombardiroCrocodilo" },
}
function Waves.AirRaidAt(wave)
	return AIR_RAIDS[wave] ~= nil
end
function Waves.AirRaidCount(wave)
	return AIR_RAIDS[wave] and AIR_RAIDS[wave].Count or 0
end
function Waves.AirRaidKind(wave, _index)
	return AIR_RAIDS[wave] and AIR_RAIDS[wave].Kind or "BombardiroCrocodilo"
end

-- One wave's regular enemies, mixed so every type is spread through the wave (cached per wave).
local mixes = {}
local function mixFor(wave)
	if mixes[wave] then
		return mixes[wave]
	end
	local left, totals, total = {}, {}, 0
	for _, s in SCHEDULE do
		local n = Waves.CountOf(s[1], wave)
		if n > 0 then
			left[s[1]], totals[s[1]] = n, n
			total += n
		end
	end
	local list = {}
	for i = 1, total do
		-- next: the type furthest behind its fair share so far
		local best, bestScore = nil, -math.huge
		for _, s in SCHEDULE do
			local kind = s[1]
			if (left[kind] or 0) > 0 then
				local score = totals[kind] * i / total - (totals[kind] - left[kind])
				if score > bestScore then
					best, bestScore = kind, score
				end
			end
		end
		left[best] -= 1
		list[i] = best
	end
	mixes[wave] = list
	return list
end

function Waves.Count(wave)
	if Waves.AirRaidAt(wave) then
		return Waves.AirRaidCount(wave)
	end
	return #mixFor(wave) + (if Waves.BossAt(wave) then 1 else 0)
end

function Waves.EnemyAt(wave, index)
	local list = mixFor(wave)
	return list[index] or list[#list] or "FrigoCamello"
end

-- Spawning pace: the first few at once, then one every SpawnInterval seconds (2.4 s on wave 1, 1.5 s on wave 10,
-- 0.5 s from wave 20), never more than MaxAlive alive at the same time.
Waves.InitialEnemies = 5
Waves.MaxAlive = 40
function Waves.SpawnInterval(wave)
	return math.max(0.5, 2.5 - 0.1 * wave)
end

-- Giants are off in this plan (the numbers stay for later).
Waves.Giant = { Scale = 1.4, Health = 3, XP = 3, Damage = 1.5, Speed = 0.75 }
function Waves.GiantCount(_wave)
	return 0
end
function Waves.IsGiant(_wave, _index)
	return false
end

function Waves.RegularMultiplier(wave)
	-- Raise the regular enemies by 10% of their base stats per wave from 6 to 9.
	return 1 + 0.1 * math.clamp(wave - 5, 0, 4)
end

return Waves
