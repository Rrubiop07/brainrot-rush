local Players=game:GetService("Players")
local SS=game:GetService("ServerStorage")
local RS=game:GetService("ReplicatedStorage")
local Loadout={}
-- Claude (Nov 17, economy brief): guns are owned (bought with Coins, in order), not unlocked by level.
-- `required` is kept only as the list of known guns (and for the player tracker).
local function owns(player,id)
 local ok,Economy=pcall(require,script.Parent:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("EconomyService"))
 return id=="StarterSMG" or (ok and Economy.owns(player,id))
end
local required={StarterSMG=1,CompactUzi=5,PumpShotgun=10,HarpoonGun=15,Musket=20,Crossbow=25,DualGlocks=30,SilencedPistol=32,ShotgunRevolver=35,AssaultRifle=40,SniperRifle=45,TommyGun=48,PaintballMarker=50,Revolver=55,Minigun=60,AutoShotgun=70,GoldenDeagle=80,Zapotron=100}
Loadout.Required=required -- Claude (Nov 17): read by the player tracker to note gun unlocks; don't change it from outside
-- Claude (Nov 17): gun colours were brightened (Carlos chose the colour pass); the old tools and HUD previews are in ServerStorage.BeforeGunAccent
local banks=SS:FindFirstChild("PlayerWeaponBanks") or Instance.new("Folder")
banks.Name="PlayerWeaponBanks"; banks.Parent=SS
function Loadout.Grant(player,equip)
 local character=player.Character; local humanoid=character and character:FindFirstChildOfClass("Humanoid")
 local backpack=player:FindFirstChildOfClass("Backpack")
 if not character or character:GetAttribute("InMatch")~=true or not humanoid or humanoid.Health<=0 or not backpack then return end
 local selected=player:GetAttribute("SelectedWeapon") or "StarterSMG"
 if not required[selected] or not owns(player,selected) then selected="StarterSMG"; player:SetAttribute("SelectedWeapon",selected) end
 local bank=banks:FindFirstChild(tostring(player.UserId)) or Instance.new("Folder")
 bank.Name=tostring(player.UserId); bank.Parent=banks
 local round=character:GetAttribute("RoundId")
 if bank:GetAttribute("RoundId")~=round then bank:ClearAllChildren(); bank:SetAttribute("RoundId",round) end
 for _,container in {character,backpack} do
  for _,tool in container:GetChildren() do
   if tool:IsA("Tool") and required[tool.Name] and tool.Name~=selected then
    if tool.Name=="DualGlocks" or tool.Name=="ShotgunRevolver" then require(script.Parent.SidearmRig).Detach(tool) end
    tool.Parent=bank
   end
  end
 end
 local tool=character:FindFirstChild(selected) or backpack:FindFirstChild(selected) or bank:FindFirstChild(selected)
 if not tool then tool=SS:WaitForChild(selected):Clone() end
 if tool.Parent~=character then tool.Parent=backpack end
 if equip then
  humanoid:EquipTool(tool)
  if tool.Name=="DualGlocks" or tool.Name=="ShotgunRevolver" then require(script.Parent.SidearmRig).Equip(tool) end
 end
end
function Loadout.Select(player,id)
 if type(id)~="string" or not required[id] or not owns(player,id) then return false end
 if player:GetAttribute("Downed")==true then return false end -- Claude: no gun swaps while knocked down
 player:SetAttribute("SelectedWeapon",id); Loadout.Grant(player,true); return true
end
local remote=RS:FindFirstChild("SelectWeapon") or Instance.new("RemoteEvent")
remote.Name="SelectWeapon"; remote.Parent=RS
local last=setmetatable({},{__mode="k"})
remote.OnServerEvent:Connect(function(player,id)
 local now=os.clock(); if last[player] and now-last[player]<.15 then return end
 last[player]=now; Loadout.Select(player,id)
end)
Players.PlayerRemoving:Connect(function(player) local bank=banks:FindFirstChild(tostring(player.UserId)); if bank then bank:Destroy() end end)
-- Claude (Nov 29, Ronaldo: "ammo is still showing in the lobby and the UI still has the gun"): leaving a match (the
-- character's InMatch goes off) takes the match guns away again, so the lobby has no gun, ammo or weapon slot. The
-- range hands out its own practice gun while you stand in it (WeaponService); that one isn't touched here.
local function stripMatchGuns(player, character)
 local humanoid=character:FindFirstChildOfClass("Humanoid")
 if humanoid then humanoid:UnequipTools() end
 for _,container in {character,player:FindFirstChildOfClass("Backpack")} do
  if container then
   for _,tool in container:GetChildren() do
    if tool:IsA("Tool") and required[tool.Name] then
     if tool.Name=="DualGlocks" or tool.Name=="ShotgunRevolver" then pcall(function() require(script.Parent.SidearmRig).Detach(tool) end) end
     tool:Destroy()
    end
   end
  end
 end
end
local function watchCharacter(player, character)
 local was=character:GetAttribute("InMatch")==true
 character:GetAttributeChangedSignal("InMatch"):Connect(function()
  local now=character:GetAttribute("InMatch")==true
  if was and not now then stripMatchGuns(player, character) end
  was=now
 end)
end
local function watchPlayer(player)
 player.CharacterAdded:Connect(function(c) watchCharacter(player,c) end)
 if player.Character then watchCharacter(player,player.Character) end
end
Players.PlayerAdded:Connect(watchPlayer)
for _,p in Players:GetPlayers() do watchPlayer(p) end
return Loadout
