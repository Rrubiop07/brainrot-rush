-- Claude (Nov 22 2026, Ronaldo's train-station brief): a small gold trophy and "Best Wave 12" over every player's
-- head in the lobby (hidden while they're in a match). The number is the saved Best Wave (the highest wave
-- cleared), the same value as the leaderboard column, the BEST WAVE board and the results screen.
-- Studio location: ServerScriptService.BestWaveTags (Script).
local Players = game:GetService("Players")

local GOLD = Color3.fromRGB(255, 206, 60)

local function bestOf(player)
	local stats = player:FindFirstChild("leaderstats")
	local v = stats and stats:FindFirstChild("Best Wave")
	return if v then v.Value else (player:GetAttribute("BestWave") or 0)
end

local function tagFor(character)
	local head = character:WaitForChild("Head", 10)
	if not head then
		return nil
	end
	local bb = head:FindFirstChild("BestWaveTag")
	if bb then
		return bb
	end
	bb = Instance.new("BillboardGui")
	bb.Name = "BestWaveTag"
	bb.Size = UDim2.fromOffset(150, 30)
	bb.StudsOffset = Vector3.new(0, 2.7, 0)
	bb.MaxDistance = 70
	bb.LightInfluence = 0
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = GOLD
	t.TextStrokeColor3 = Color3.fromRGB(40, 26, 8)
	t.TextStrokeTransparency = 0.1
	t.Text = ""
	t.Parent = bb
	return bb
end

local function watch(player)
	local function onCharacter(character)
		local bb = tagFor(character)
		if not bb then
			return
		end
		local function refresh()
			bb.Label.Text = "🏆 Best Wave " .. bestOf(player)
			bb.Enabled = character:GetAttribute("InMatch") ~= true
		end
		character:GetAttributeChangedSignal("InMatch"):Connect(refresh)
		player:GetAttributeChangedSignal("BestWave"):Connect(refresh)
		task.spawn(function()
			local stats = player:WaitForChild("leaderstats", 20)
			local v = stats and stats:WaitForChild("Best Wave", 10)
			if v then
				v.Changed:Connect(refresh)
			end
			refresh()
		end)
		refresh()
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
