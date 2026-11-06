local Players=game:GetService("Players")
local Loadout=require(script.Parent:WaitForChild("LoadoutService"))
local DataService=require(script.Parent.Server.Services.DataService)
local function requirement(level)
 if level<10 then return 50+(level-1)*5 end
 local base=50*2^math.floor(level/10)
 return math.floor(base*(1+(level%10)/10)+.5)
end
local DEVELOPER_USER_ID = 72856054
local MAX_LEVEL = 1000
local function update(player,level,xp,kills)
 if player.UserId == DEVELOPER_USER_ID then level=MAX_LEVEL; xp=0 end
 local data=DataService.GetData(player); if not data then return end
 data.level=level; data.xp=xp; data.stats.kills=kills
 DataService.RefreshSummary(player)
 player:SetAttribute("XPRequired",(level>=MAX_LEVEL and 0 or requirement(level))); player:SetAttribute("Kills",kills)
 local stats=player:FindFirstChild("leaderstats")
 if stats then stats.Level.Value=level; stats.Kills.Value=kills end
end
local function setup(player,data)
 local stats=Instance.new("Folder"); stats.Name="leaderstats"
 for _,name in {"Level","Kills"} do local value=Instance.new("IntValue"); value.Name=name; value.Parent=stats end
 stats.Parent=player; update(player,data.level,data.xp,data.stats.kills); player:SetAttribute("SelectedWeapon",player:GetAttribute("SelectedWeapon") or "StarterSMG")
end
DataService.ProfileLoaded:Connect(setup)
for _,player in Players:GetPlayers() do local data=DataService.GetData(player); if data then setup(player,data) end end
local watched=setmetatable({},{__mode="k"})
local function watch(humanoid)
 if not humanoid:IsA("Humanoid") or watched[humanoid] then return end
 local model=humanoid.Parent; if not model or not model:IsA("Model") then return end
 watched[humanoid]=true
 humanoid.Died:Connect(function()
  if model:GetAttribute("XPGranted") then return end
  model:SetAttribute("XPGranted",true)
  local userId=model:GetAttribute("LastDamagedBy"); if type(userId)~="number" then return end
  local lastDamage=model:GetAttribute("LastDamageTime")
  if type(lastDamage)~="number" or workspace:GetServerTimeNow()-lastDamage>30 then return end
  local player=Players:GetPlayerByUserId(userId); if not player or not DataService.IsLoaded(player) then return end
  local level=player:GetAttribute("Level") or 1
  local xp=(player:GetAttribute("XP") or 0)+math.clamp(tonumber(model:GetAttribute("KillXP")) or 10,1,1000)
  while level<1000 and xp>=requirement(level) do xp-=requirement(level); level+=1 end
  update(player,level,xp,(player:GetAttribute("Kills") or 0)+1); Loadout.Grant(player,false)
 end)
end
local function folderAdded(folder)
 if folder.Name~="ActiveEnemies" then return end
 folder.DescendantAdded:Connect(watch)
 for _,child in folder:GetDescendants() do watch(child) end
end
workspace.ChildAdded:Connect(folderAdded)
local enemies=workspace:FindFirstChild("ActiveEnemies"); if enemies then folderAdded(enemies) end