local Players=game:GetService("Players")
local SS=game:GetService("ServerStorage")
local RS=game:GetService("ReplicatedStorage")
local Loadout={}
local required={StarterSMG=1,CompactUzi=5,PumpShotgun=10}
local banks=SS:FindFirstChild("PlayerWeaponBanks") or Instance.new("Folder")
banks.Name="PlayerWeaponBanks"; banks.Parent=SS
function Loadout.Grant(player,equip)
 local character=player.Character; local humanoid=character and character:FindFirstChildOfClass("Humanoid")
 local backpack=player:FindFirstChildOfClass("Backpack")
 if not character or character:GetAttribute("InMatch")~=true or not humanoid or humanoid.Health<=0 or not backpack then return end
 local level=player:GetAttribute("Level") or 1
 local selected=player:GetAttribute("SelectedWeapon") or "StarterSMG"
 if not required[selected] or level<required[selected] then selected="StarterSMG"; player:SetAttribute("SelectedWeapon",selected) end
 local bank=banks:FindFirstChild(tostring(player.UserId)) or Instance.new("Folder")
 bank.Name=tostring(player.UserId); bank.Parent=banks
 local round=character:GetAttribute("RoundId")
 if bank:GetAttribute("RoundId")~=round then bank:ClearAllChildren(); bank:SetAttribute("RoundId",round) end
 for _,container in {character,backpack} do
  for _,tool in container:GetChildren() do
   if tool:IsA("Tool") and required[tool.Name] and tool.Name~=selected then tool.Parent=bank end
  end
 end
 local tool=character:FindFirstChild(selected) or backpack:FindFirstChild(selected) or bank:FindFirstChild(selected)
 if not tool then tool=SS:WaitForChild(selected):Clone() end
 if tool.Parent~=character then tool.Parent=backpack end
 if equip then humanoid:EquipTool(tool) end
end
function Loadout.Select(player,id)
 if type(id)~="string" or not required[id] or (player:GetAttribute("Level") or 1)<required[id] then return false end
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
return Loadout