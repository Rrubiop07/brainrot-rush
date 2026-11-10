-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
local Impact = {}
function Impact.Create(position, scale, wave)
	if not wave or not wave.Active or not wave.Folder or not wave.Folder.Parent then
		return
	end
	local folder = wave.Folder:FindFirstChild("LiriliCracks") or Instance.new("Folder")
	folder.Name = "LiriliCracks"
	folder.Parent = wave.Folder
	local cracks = Instance.new("Model")
	cracks.Name = "LiriliFallCracks"
	cracks:SetAttribute("ImpactPosition", position)
	cracks:SetAttribute("ImpactAt", workspace:GetServerTimeNow())
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore = { wave.Folder }
	local corpses = workspace:FindFirstChild("EnemyCorpses")
	if corpses then
		table.insert(ignore, corpses)
	end
	for _, p in game.Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local function project(p)
		local h = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), params)
		if h and h.Normal.Y > 0.8 then
			return h.Position + h.Normal * 0.035
		end
	end
	local function segment(a, b, w)
		local pa, pb = project(a), project(b)
		if not pa or not pb or math.abs(pa.Y - pb.Y) > 0.6 then
			return
		end
		local length = (pb - pa).Magnitude
		if length < 0.05 then
			return
		end
		local p = Instance.new("Part")
		p.Name = "Crack"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(38, 32, 25)
		p.Size = Vector3.new(w, 0.025, length + 0.05)
		p.CFrame = CFrame.lookAt((pa + pb) * 0.5, pb)
		p.Parent = cracks
	end
	local r = Random.new()
	local rotation = r:NextNumber(0, math.pi * 2)
	for ray = 1, 7 do
		local angle = rotation + ray * math.pi * 2 / 7
		local previous = position
		for step = 1, 4 do
			local heading = angle + r:NextNumber(-0.23, 0.23)
			local point = position + Vector3.new(math.cos(heading), 0, math.sin(heading)) * step * 1.3 * scale
			segment(previous, point, (0.19 - 0.032 * step) * scale)
			if step == 2 or step == 3 then
				local branch = heading + (ray % 2 == 0 and 0.8 or -0.8)
				segment(point, point + Vector3.new(math.cos(branch), 0, math.sin(branch)) * 1.1 * scale, 0.065 * scale)
			end
			previous = point
		end
	end
	if #cracks:GetChildren() == 0 then
		cracks:Destroy()
		return
	end
	game:GetService("CollectionService"):AddTag(cracks, "LiriliGroundImpact")
	cracks.Parent = folder
	return cracks
end
return Impact
