-- Claude (Nov 21 2026, Ronaldo: "for the turret add a countdown too until it goes away"): a countdown ring over
-- every placed turret, from the ExpiresAt / Lifetime attributes GearService sets on it (45 s at level 1, 90, 140,
-- 200, 260 at level 5). Turns orange in the last third and red in the last 10 seconds.
-- Studio location: StarterPlayer.StarterPlayerScripts.GadgetTimers (LocalScript)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Ring = require(script.Parent:WaitForChild("Client"):WaitForChild("UI"):WaitForChild("Ring"))

local GREEN = Color3.fromRGB(46, 190, 90)
local ORANGE = Color3.fromRGB(255, 160, 40)
local RED = Color3.fromRGB(235, 70, 60)

local timers = {}

local function track(model)
	if timers[model] or not model:IsA("Model") or model:GetAttribute("Item") ~= "Turret" then
		return
	end
	if model:GetAttribute("ExpiresAt") == nil then
		return
	end
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "TurretTimer"
	bb.Size = UDim2.fromOffset(58, 58)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.8, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Adornee = anchor
	bb.Parent = player:WaitForChild("PlayerGui")
	timers[model] = { gui = bb, ring = Ring.new(bb, 58) }
end

local function untrack(model)
	local t = timers[model]
	if t then
		t.gui:Destroy()
		timers[model] = nil
	end
end

workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") then
		task.defer(track, d)
	end
end)
for _, d in workspace:GetDescendants() do
	if d:IsA("Model") and d:GetAttribute("Item") == "Turret" then
		track(d)
	end
end

RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	for model, t in timers do
		if not model.Parent then
			untrack(model)
		else
			local ends = model:GetAttribute("ExpiresAt") or now
			local life = math.max(1, model:GetAttribute("Lifetime") or 60)
			local left = math.max(0, ends - now)
			local frac = left / life
			local color = if left <= 10 then RED elseif frac <= 1 / 3 then ORANGE else GREEN
			t.ring:set(frac, color, tostring(math.ceil(left)))
		end
	end
end)
