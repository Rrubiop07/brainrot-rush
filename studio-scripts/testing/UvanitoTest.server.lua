-- Studio-only quick encounter. No remotes or controls are created in live servers.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local remote = Instance.new("RemoteEvent")
remote.Name = "StudioUvanitoTest"
remote.Parent = RS
local behavior = require(script.Parent:WaitForChild("UvanitoBehavior"))
local loadout = require(script.Parent:WaitForChild("LoadoutService"))
local manager = script.Parent:WaitForChild("RoundManager")
local status = RS:WaitForChild("MatchStatus")
local session, cooldown = nil, {}
local function clearEnemy()
 if session and session.wave then session.wave.Active = false end
 if session and session.controller then session.controller.Stop() end
 for _, item in workspace:GetChildren() do
  if item.Name == "ActiveEnemies" then item:Destroy() end
 end
end
local function part(parent, name, size, position, color)
 local p = Instance.new("Part")
 p.Name, p.Size, p.Position = name, size, position
 p.Anchored = true; p.Color = color; p.TopSurface = Enum.SurfaceType.Studs
 p.Parent = parent
 return p
end
local function endTest()
 if not session then return end
 clearEnemy()
 session.area:Destroy()
 for _, player in Players:GetPlayers() do
  local char = player.Character
  if char then
   char:SetAttribute("InMatch", false)
   for _, container in {char, player:FindFirstChild("Backpack")} do
    if container then for _, tool in container:GetChildren() do
     if tool:IsA("Tool") and tool:GetAttribute("PrototypeWeapon") then tool:Destroy() end
    end end
   end
   local spawn = workspace:FindFirstChild("LobbySpawn")
   if spawn then char:PivotTo(spawn.CFrame * CFrame.new(0,4,0)) end
  end
 end
 session = nil; RS:SetAttribute("StudioUvanitoTesting", false)
 manager.Enabled = true
end
remote.OnServerEvent:Connect(function(player, action)
 if action ~= "Spawn" and action ~= "End" then return end
 local now = os.clock()
 if now - (cooldown[player] or -10) < 1 then return end
 cooldown[player] = now
 if action == "End" then endTest(); return end
 local char = player.Character
 local h = char and char:FindFirstChildOfClass("Humanoid")
 if not h or h.Health <= 0 then return end
 if not session then
  manager.Enabled = false
  local area = Instance.new("Folder"); area.Name = "StudioUvanitoTestArea"; area.Parent = workspace
  part(area,"TestFloor",Vector3.new(100,2,100),Vector3.new(620,399,0),Color3.fromRGB(100,110,95))
  for _, v in {Vector3.new(0,5,-50),Vector3.new(0,5,50),Vector3.new(-50,5,0),Vector3.new(50,5,0)} do
   part(area,"BounceTestWall",v.X == 0 and Vector3.new(100,10,2) or Vector3.new(2,10,100),Vector3.new(620,400,0)+v,Color3.fromRGB(125,100,75))
  end
  local lamp = part(area,"TestLight",Vector3.one,Vector3.new(620,425,0),Color3.new(1,1,1))
  lamp.Transparency = 1; lamp.CanCollide = false; lamp.CanQuery = false
  local light = Instance.new("PointLight"); light.Range = 60; light.Brightness = 4; light.Parent = lamp
  session = {area = area, roundId = -math.floor(os.clock()*1000)}
 end
 clearEnemy()
 local participants = {}
 for i, p in Players:GetPlayers() do
  local c = p.Character; local hum = c and c:FindFirstChildOfClass("Humanoid")
  if hum and hum.Health > 0 then
   participants[p] = c
   c:SetAttribute("InMatch",true); c:SetAttribute("RoundId",session.roundId)
   c:PivotTo(CFrame.new(620+(i-1)*6,404,15))
   c.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
   hum.Health = hum.MaxHealth
   loadout.Grant(p,true)
  end
 end
 status:SetAttribute("Phase","Wave"); status:SetAttribute("WaveNumber",4)
 status:SetAttribute("SecondsRemaining",0); status:SetAttribute("EnemiesTotal",1)
 status.Value = "UVANITO TEST"
 local folder = Instance.new("Folder"); folder.Name = "ActiveEnemies"; folder.Parent = workspace
 local enemy = SS.EnemyTemplates.UvanitoPecorarito:Clone()
 enemy:SetAttribute("RoundId",session.roundId); enemy:SetAttribute("WaveNumber",4)
 enemy:PivotTo(CFrame.new(620,400+(enemy:GetAttribute("GroundOffset") or 3.2),-15))
 enemy.Parent = folder
 session.wave = {Active = true, Folder = folder, Remaining = 1}
 session.controller = behavior.Bind(enemy,participants,session.wave)
 RS:SetAttribute("StudioUvanitoTesting", true)
 print("[Uvanito Test] Ready: one Uvanito, weapons granted, normal waves paused")
end)
Players.PlayerRemoving:Connect(function(player) cooldown[player] = nil end)
