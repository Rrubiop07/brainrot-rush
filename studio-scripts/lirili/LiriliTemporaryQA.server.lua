-- Formatted by Claude (Nov 2026): layout only, no behavior changes.
-- Temporary Studio-only smoke test. Install for validation, then remove before saving.
if not game:GetService("RunService"):IsStudio() then
	return
end
local SSS = game.ServerScriptService
SSS.RoundManager.Enabled = false
local function check(value, message)
	assert(value, message)
	print("LR_QA_PASS", message)
end
local function untilTrue(fn, seconds)
	local start = os.clock()
	repeat
		if fn() then
			return true
		end
		task.wait(0.05)
	until os.clock() - start > seconds
	return false
end
local p = game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
local c = p.Character or p.CharacterAdded:Wait()
local root = c:WaitForChild("HumanoidRootPart")
local h = c:WaitForChild("Humanoid")
task.wait(2)
local regen = c:FindFirstChild("Health")
if regen and regen:IsA("Script") then
	regen.Enabled = false
end
root.Anchored = true
h.MaxHealth = 10000
h.Health = 10000
for _, f in c:GetChildren() do
	if f:IsA("ForceField") then
		f:Destroy()
	end
end
-- Reveal enters, leaves, and can enter again. All changes are runtime-only.
local reveal = workspace.Maps.TungSahurVillage.TungTungReveal
local frame = reveal.StepBlock.CFrame * CFrame.new(0, 3, 0)
root.CFrame = frame
task.wait(0.35)
check(reveal.SpriteAnchor.Sprite.Enabled, "Tung visible on pad")
root.CFrame = frame * CFrame.new(8, 0, 0)
task.wait(0.35)
check(
	not reveal.SpriteAnchor.Sprite.Enabled and not reveal.SpriteAnchor.SahurCall.IsPlaying,
	"Tung hides and sound stops off pad"
)
root.CFrame = frame
task.wait(0.35)
check(reveal.SpriteAnchor.Sprite.Enabled, "Tung re-entry works")
local area = Instance.new("Folder")
area.Name = "LiriliQAArea"
area.Parent = workspace
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Size = Vector3.new(110, 2, 110)
floor.CFrame = CFrame.new(620, 399, 0)
floor.Anchored = true
floor.Parent = area
root.CFrame = CFrame.new(620, 403, 20)
local folder = Instance.new("Folder")
folder.Name = "ActiveEnemies"
folder.Parent = workspace
local wave = { Active = true, Folder = folder }
local e = game.ServerStorage.EnemyTemplates.LiriliLarila:Clone()
e.Name = "LiriliQA"
e:SetAttribute("RoundId", -989)
e:PivotTo(CFrame.new(620, 405, -15))
e.Parent = folder
local controller = require(SSS.LiriliBehavior).Bind(e, { [p] = c }, wave)
local start = e.PrimaryPart.Position
check(
	untilTrue(function()
		return (e.PrimaryPart.Position - start).Magnitude > 3
	end, 12),
	"elephant walks toward target"
)
check(e:GetAttribute("LockCount") == 1, "one alarm lock while pursuing same player")
check(
	e.FrontLeg.Position.Z ~= e.BackLeg.Position.Z and math.abs(e.FrontLeg.Position.X - e.BackLeg.Position.X) < 0.05,
	"one front leg and one back leg"
)
local before = h.Health
root.CFrame = CFrame.new(e.PrimaryPart.Position + e.PrimaryPart.CFrame.LookVector * 6 + Vector3.new(0, -2, 0))
check(
	untilTrue(function()
		return e:GetAttribute("LiriliState") == "WindUp"
	end, 12),
	"stomp telegraph starts"
)
check(workspace.EnemyTelegraphs:FindFirstChild("StompTelegraph") ~= nil, "ground warning visible")
check(
	untilTrue(function()
		return h.Health < before
	end, 10),
	"stomp deals damage"
)
check(math.abs(before - h.Health - 25) < 1, "stomp damage is 25")
check(
	untilTrue(function()
		return e:GetAttribute("LiriliState") == "WindUp"
	end, 12),
	"next stomp has wind-up"
)
root.CFrame = CFrame.new(655, 403, 28)
local safe = h.Health
untilTrue(function()
	return e:GetAttribute("LiriliState") == "Recover"
end, 10)
check(h.Health >= safe, "leaving warning radius dodges stomp")
-- Eliminate with credit to validate existing XP/kill integration.
e:SetAttribute("LastDamagedBy", p.UserId)
e:SetAttribute("LastDamageTime", workspace:GetServerTimeNow())
local kills = p:GetAttribute("Kills") or 0
local xp = p:GetAttribute("XP") or 0
e.Humanoid.Health = 0
task.wait(1.1)
check(
	e.Parent.Name == "EnemyCorpses" and e:GetAttribute("LiriliState") == "Dead",
	"death leaves active wave and falls on side"
)
local bottom = math.huge
local crosses = 0
for _, part in e:GetChildren() do
	if part:IsA("BasePart") and part.Transparency < 1 and not part:GetAttribute("ClockPart") then
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					bottom = math.min(bottom, part.CFrame:PointToWorldSpace(part.Size * Vector3.new(x, y, z) * 0.5).Y)
				end
			end
		end
		if part.Name == "DeadEye" then
			crosses += 1
		end
	end
end
check(bottom >= 399.95, "death stays above the floor")
check(crosses == 4, "death shows two X eyes")
check((p:GetAttribute("Kills") or 0) == kills + 1, "kill credit awarded once")
print("LR_QA_XP", xp, p:GetAttribute("XP"), e:GetAttribute("KillXP"))
wave.Active = false
controller.Stop()
folder:Destroy()
local waves = require(SSS.BrainrotWaveConfig)
check(waves.Count(1) == 6 and waves.Count(2) == 8 and waves.Count(3) == 12, "early waves unchanged")
check(
	waves.EnemyAt(8, 1) == "PentoloneRimbombo"
		and waves.EnemyAt(8, 4) == "LiriliLarila"
		and waves.EnemyAt(9, 4) == "LiriliLarila",
	"wave 8 keeps existing stomper and adds elephant"
)
local spawned = require(SSS.EnemyService).SpawnWave(workspace.ArenaFloor, {}, 5, -990, 8)
check(spawned.Folder:FindFirstChild("LiriliLarila") ~= nil, "wave spawner binds elephant")
local target = spawned.Folder.LiriliLarila
target.Humanoid.Health = 0
task.wait(0.2)
check(spawned.Remaining == 4, "elephant death decrements wave once")
spawned:Destroy()
-- Leave a fresh, non-lethal encounter for visual inspection.
folder = Instance.new("Folder")
folder.Name = "ActiveEnemies"
folder.Parent = workspace
local show = game.ServerStorage.EnemyTemplates.LiriliLarila:Clone()
show.Name = "LiriliQA"
show:SetAttribute("StompDamage", 0)
show:PivotTo(CFrame.new(620, 405, -10))
show.Parent = folder
root.CFrame = CFrame.new(620, 403, 15)
require(SSS.LiriliBehavior).Bind(show, { [p] = c }, { Active = true, Folder = folder })
print("LR_QA_COMPLETE")
