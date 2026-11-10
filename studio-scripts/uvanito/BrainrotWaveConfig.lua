-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
local Waves = { MaxWaves = 1000 }

local bosses = {
	[5] = { Kind = "LiriliLarila", Health = 350, XP = 60 },
	[10] = { Kind = "LiriliLarila", Health = 500, XP = 100 },
}

function Waves.BossAt(wave)
	return bosses[wave]
end

function Waves.Count(wave)
	local regular = ({ 6, 8, 12 })[wave] or math.min(40, 14 + 2 * (wave - 4))
	return regular + (bosses[wave] and 1 or 0)
end

function Waves.EnemyAt(wave, index)
	if wave < 4 then
		return "FrigoCamello"
	end
	local interval = wave >= 8 and 2 or wave >= 5 and 3 or 4
	return (index - 1) % interval == 0 and "UvanitoPecorarito" or "FrigoCamello"
end

function Waves.RegularMultiplier(wave)
	-- Raise the regular enemies by 10% of their base stats per wave from 6 to 9.
	return 1 + 0.1 * math.clamp(wave - 5, 0, 4)
end

return Waves
