local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local map = workspace:WaitForChild("Maps"):WaitForChild("TungSahurVillage")
local properties = {"ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation", "FogColor", "FogStart", "FogEnd", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness"}
local atmosphereProperties = {"Density", "Offset", "Color", "Decay", "Glare", "Haze"}
local connection

local function apply(character)
	local inMap = character and character:GetAttribute("InMatch") == true
	local prefix = inMap and "Village" or "Lobby"
	for _, property in properties do
		local value = map:GetAttribute(prefix .. property)
		if value ~= nil then Lighting[property] = value end
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		for _, property in atmosphereProperties do
			local value = map:GetAttribute(prefix .. "Atmosphere" .. property)
			if value ~= nil then atmosphere[property] = value end
		end
	end
	-- Claude: per-area moon size (big moon over the night lobby), from <prefix>SkyMoonAngularSize.
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local moonSize = map:GetAttribute(prefix .. "SkyMoonAngularSize")
	if sky and moonSize then sky.MoonAngularSize = moonSize end
	local tint = Lighting:FindFirstChild("VillageTint")
	if tint then tint.Enabled = inMap == true end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = map:GetAttribute(prefix .. "BloomIntensity") or bloom.Intensity
		bloom.Threshold = map:GetAttribute(prefix .. "BloomThreshold") or bloom.Threshold
	end
end

local function watch(character)
	if connection then connection:Disconnect() end
	connection = character:GetAttributeChangedSignal("InMatch"):Connect(function() apply(character) end)
	apply(character)
end
player.CharacterAdded:Connect(watch)
if player.Character then watch(player.Character) else apply(nil) end
