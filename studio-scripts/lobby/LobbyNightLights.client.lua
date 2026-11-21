-- Claude (Nov 19 2026, Ronaldo's lobby follow-up): floodlights on at night only.
-- Studio location: StarterPlayer.StarterPlayerScripts.LobbyNightLights (LocalScript).
-- Every light the LobbyLevels builder tagged NightOnly (the floodlight lenses and their beam lights) is switched on
-- when the sky is dark and off in daylight. Lighting is set on each player's own screen (MapAtmosphere and the map
-- lighting scripts), so the check runs here too.
-- Claude (Nov 21, Ronaldo: "too bright glowy"): lamp and lantern glass tagged NightGlow is plain glass by day and
-- turns Neon (glowing) only at night.
local Lighting = game:GetService("Lighting")

local function isNight()
	local t = Lighting.ClockTime
	return t < 6.4 or t > 17.6
end

local lights = {}
local glows = {}
local function scan()
	lights = {}
	glows = {}
	local lobby = workspace:FindFirstChild("StationLobby")
	if not lobby then
		return
	end
	for _, d in lobby:GetDescendants() do
		if d:IsA("Light") and d:GetAttribute("NightOnly") then
			table.insert(lights, d)
		elseif d:IsA("BasePart") and d:GetAttribute("NightGlow") then
			table.insert(glows, d)
		end
	end
end

local last
local scanned = 0
while true do
	if os.clock() - scanned > 10 or #lights == 0 then
		scan()
		scanned = os.clock()
		last = nil
	end
	local night = isNight()
	if night ~= last then
		for _, l in lights do
			l.Enabled = night
		end
		for _, g in glows do
			-- Neon washes pale colours out to white: while glowing, the glass is a deeper amber
			if g:GetAttribute("DayColor") == nil then
				g:SetAttribute("DayColor", g.Color)
			end
			local day = g:GetAttribute("DayColor")
			g.Material = night and Enum.Material.Neon or Enum.Material.SmoothPlastic
			g.Color = night and day:Lerp(Color3.fromRGB(205, 112, 38), 0.5) or day
		end
		last = night
	end
	task.wait(0.5)
end
