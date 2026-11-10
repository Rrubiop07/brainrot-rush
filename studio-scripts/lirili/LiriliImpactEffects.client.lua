-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- A small, distance-faded camera bump when the elephant lands.
local RunService = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local pulses = {}
local seen = setmetatable({}, { __mode = "k" })
local previous = CFrame.identity
local previousCamera
local function impact(model)
	if seen[model] or not model:IsDescendantOf(workspace) then
		return
	end
	seen[model] = true
	local function pulse()
		local position = model:GetAttribute("ImpactPosition")
		local stamp = model:GetAttribute("ImpactAt")
		if typeof(position) ~= "Vector3" or typeof(stamp) ~= "number" then
			return
		end
		if workspace:GetServerTimeNow() - stamp > 0.7 then
			return
		end
		table.insert(pulses, { position = position, started = os.clock() })
	end
	model:GetAttributeChangedSignal("ImpactAt"):Connect(pulse)
	pulse()
end
Tags:GetInstanceAddedSignal("LiriliGroundImpact"):Connect(impact)
workspace.DescendantAdded:Connect(function(model)
	if model:IsA("Model") and Tags:HasTag(model, "LiriliGroundImpact") then
		task.defer(impact, model)
	end
end)
for _, m in Tags:GetTagged("LiriliGroundImpact") do
	impact(m)
end
RunService:BindToRenderStep("LiriliShakeReset", Enum.RenderPriority.Camera.Value - 1, function()
	if previousCamera and previousCamera == workspace.CurrentCamera then
		previousCamera.CFrame = previousCamera.CFrame * previous:Inverse()
	end
	previous = CFrame.identity
	previousCamera = nil
end)
RunService:BindToRenderStep("LiriliGroundShake", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local strength = 0
	for i = #pulses, 1, -1 do
		local p = pulses[i]
		local age = now - p.started
		if age >= 0.55 then
			table.remove(pulses, i)
		else
			local distance = (camera.CFrame.Position - p.position).Magnitude
			strength += math.clamp(1 - distance / 70, 0, 1) * (1 - age / 0.55) ^ 2
		end
	end
	strength = math.min(strength, 1)
	if strength <= 0 then
		return
	end
	previous = CFrame.new(math.sin(now * 53) * 0.075 * strength, math.sin(now * 67) * 0.11 * strength, 0)
		* CFrame.Angles(0, 0, math.sin(now * 47) * math.rad(0.3) * strength)
	camera.CFrame *= previous
	previousCamera = camera
end)
