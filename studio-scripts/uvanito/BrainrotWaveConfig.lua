-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Claude (Nov 2026): Crocodilo joins at wave 12 and gradually replaces Frigo Camello (approved table below);
-- the Lirili Larila boss moved from waves 5 and 10 to waves 5 and 15.
local Waves = { MaxWaves = 1000 }

local bosses = {
	[5] = { Kind = "LiriliLarila", Health = 350, XP = 60 },
	[15] = { Kind = "LiriliLarila", Health = 500, XP = 100 },
	-- Claude (Nov 2026): La Vaca Saturno Saturnita, the wave 25 boss (health is a first guess, easy to change).
	[25] = { Kind = "LaVacaSaturnita", Health = 1000, XP = 150 },
}

function Waves.BossAt(wave)
	return bosses[wave]
end

function Waves.Count(wave)
	local regular = ({ 6, 8, 12 })[wave] or math.min(40, 14 + 2 * (wave - 4))
	return regular + (bosses[wave] and 1 or 0)
end

local function uvanitoInterval(wave)
	return wave >= 8 and 2 or wave >= 5 and 3 or 4
end

-- Claude: how many of a wave's Camello slots go to Crocodilo.
-- Waves 12-14: 2, 3, 4. From 15: 6, 8, 10 ... (+2 per wave) until every Camello slot is Crocodilo.
--   wave:      12 13 14 15 16 17 18 19 20 21 22+
--   Crocodilo:  2  3  4  6  8 10 12 14 16 18 20
--   Camello:   13 13 13 12 11 10  8  6  4  2  0
function Waves.CrocodiloCount(wave, camelloSlots)
	local wanted = if wave < 12 then 0 elseif wave < 15 then wave - 10 else 6 + 2 * (wave - 15)
	return math.min(wanted, camelloSlots)
end

-- Claude (Nov 2026): Udin Din Din Dun joins at wave 17 and takes some of the non-Uvanito slots first
-- (the rest split between Crocodilo and Camello as above).
--   wave: 17 18 19 20 21 22 23 24 25 26+
--   Udin:  1  2  2  3  3  4  4  5  5  6
function Waves.UdinCount(wave, slots)
	local wanted = if wave < 17 then 0 else math.min(6, 1 + math.ceil((wave - 17) / 2))
	return math.min(wanted, slots)
end

-- true for the slots (1..total) that get one of `count` picks, spread evenly
local function spreadPick(slot, count, total)
	return count > 0 and math.floor(slot * count / total) > math.floor((slot - 1) * count / total)
end

function Waves.EnemyAt(wave, index)
	if wave < 4 then
		return "FrigoCamello"
	end
	local interval = uvanitoInterval(wave)
	if (index - 1) % interval == 0 then
		return "UvanitoPecorarito"
	end
	-- Claude: spread the Crocodilo slots evenly among the remaining (Camello) slots.
	local regular = Waves.Count(wave) - (bosses[wave] and 1 or 0)
	local uvanitoTotal = math.ceil(regular / interval)
	local otherSlots = regular - uvanitoTotal
	local slot = index - math.ceil(index / interval) -- this index's position among the non-Uvanito slots (1-based)
	-- Claude: Udin Din Din Dun first
	local udin = Waves.UdinCount(wave, otherSlots)
	if spreadPick(slot, udin, otherSlots) then
		return "UdinDinDinDun"
	end
	slot -= math.floor(slot * udin / otherSlots)
	local camelloSlots = otherSlots - udin
	local croc = Waves.CrocodiloCount(wave, camelloSlots)
	if spreadPick(slot, croc, camelloSlots) then
		return "Crocodilo"
	end
	return "FrigoCamello"
end

function Waves.RegularMultiplier(wave)
	-- Raise the regular enemies by 10% of their base stats per wave from 6 to 9.
	return 1 + 0.1 * math.clamp(wave - 5, 0, 4)
end

return Waves
