-- Claude (Nov 21 2026, Ronaldo: "the game gets a bit glitchy ... add 4 different types of FPS for people with weaker
-- devices"): the GRAPHICS tab of Settings (MatchHUD) picks one of four performance modes. Roblox doesn't let a game cap
-- or force a frame rate, so each mode turns off what costs the most frames:
--   1 ULTRA        everything on (how the game is built)
--   2 HIGH         no shadows from lamps and lanterns
--   3 BALANCED     + no sun shadows, no bloom / sun rays / blur / depth of field, half the particles
--   4 PERFORMANCE  + a fifth of the particles, no fire / smoke / sparkles / trails / beams, lamps reach 60% as far
-- The mode is the player attribute GraphicsMode: the server sets it from the saved profile (SettingsService) and the
-- Settings page sets it here and asks the server to save it. Everything changed is put back exactly when you go up a
-- mode (original values are kept in attributes on each instance).
-- Studio location: StarterPlayer.StarterPlayerScripts.GraphicsSettings (LocalScript)
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local mode = 1
local PARTICLE_SCALE = { 1, 1, 0.5, 0.2 }

local function keep(inst, attr, value)
	if inst:GetAttribute(attr) == nil then
		inst:SetAttribute(attr, value)
	end
	return inst:GetAttribute(attr)
end

local function applyTo(d)
	if d:IsA("Light") then
		local shadows = keep(d, "PerfShadows", d.Shadows)
		d.Shadows = shadows and mode < 2
		local range = keep(d, "PerfRange", d.Range)
		d.Range = if mode >= 4 then range * 0.6 else range
	elseif d:IsA("ParticleEmitter") then
		local rate = keep(d, "PerfRate", d.Rate)
		d.Rate = rate * PARTICLE_SCALE[mode]
	elseif d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Trail") or d:IsA("Beam") then
		local on = keep(d, "PerfEnabled", d.Enabled)
		d.Enabled = on and mode < 4
	end
end

local function applyLighting()
	local shadows = keep(Lighting, "PerfGlobalShadows", Lighting.GlobalShadows)
	Lighting.GlobalShadows = shadows and mode < 3
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect") then
			local on = keep(e, "PerfEnabled", e.Enabled)
			e.Enabled = on and mode < 3
		end
	end
end

local running = 0
local function applyAll()
	running += 1
	local token = running
	applyLighting()
	local list = workspace:GetDescendants()
	for i, d in list do
		applyTo(d)
		if i % 4000 == 0 then
			task.wait()
			if token ~= running then
				return
			end
		end
	end
end

local function setMode(m)
	m = math.clamp(math.floor(tonumber(m) or 1), 1, 4)
	if m == mode then
		return
	end
	mode = m
	task.spawn(applyAll)
end

workspace.DescendantAdded:Connect(function(d)
	if mode > 1 and (d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Trail") or d:IsA("Beam")) then
		task.defer(applyTo, d)
	end
end)
Lighting.ChildAdded:Connect(function()
	if mode > 1 then
		task.defer(applyLighting)
	end
end)
player:GetAttributeChangedSignal("GraphicsMode"):Connect(function()
	setMode(player:GetAttribute("GraphicsMode"))
end)
setMode(player:GetAttribute("GraphicsMode") or 1)

-- the Settings page reads FPS from here
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local t = os.clock()
	if t - since >= 0.5 then
		player:SetAttribute("ClientFPS", math.floor(frames / (t - since) + 0.5))
		frames, since = 0, t
	end
end)
