local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local configurations=ReplicatedStorage:WaitForChild("WeaponConfigs")
local configCache={}
local function configFor(tool)
 local id=tool:GetAttribute("WeaponId") or "StarterSMG"
 if not configCache[id] then configCache[id]=require(configurations:WaitForChild(id)) end
 return configCache[id]
end
local Service={}
local Debris=game:GetService("Debris")
local function weaponSound(tool,name)
 local handle=tool:FindFirstChild("Handle"); local template=handle and handle:FindFirstChild(name)
 if not template or not template:IsA("Sound") then return end
 if name=="FireSound" then
  local sound=template:Clone(); sound.Name="ShotPlayback"; sound.PlaybackSpeed=template.PlaybackSpeed*(.97+math.random()*.06); sound.Parent=handle; sound:Play(); Debris:AddItem(sound,3)
 else template.TimePosition=0; template:Play() end
end
local states=setmetatable({},{__mode="k"})
local function valid(tool,player)
 local c=player and player.Character; local h=c and c:FindFirstChildOfClass("Humanoid"); local root=c and c:FindFirstChild("HumanoidRootPart"); local head=c and c:FindFirstChild("Head")
 local status=ReplicatedStorage:FindFirstChild("MatchStatus")
 if player and player.Parent==Players and c and tool.Parent==c and h and h.Health>0 and root and head and c:GetAttribute("InMatch")==true and status and status:GetAttribute("Phase")=="Wave" then return c,head,root end
end
local function finite(v) return typeof(v)=="Vector3" and v.X==v.X and v.Y==v.Y and v.Z==v.Z and math.abs(v.X)<1e7 and math.abs(v.Y)<1e7 and math.abs(v.Z)<1e7 end
function Service.Reload(tool,player)
 local Config=configFor(tool)
 local s=states[tool]; if not s or not valid(tool,player) or s.reloading or s.ammo>=Config.MagazineSize then return false end
 s.reloading=true; s.token+=1; local token=s.token; tool:SetAttribute("Reloading",true); weaponSound(tool,"ReloadSound")
 task.delay(Config.ReloadTime,function()
  if states[tool]~=s or s.token~=token or not tool.Parent then return end
  s.reloading=false
  if valid(tool,player) then s.ammo=Config.MagazineSize; tool:SetAttribute("Ammo",s.ammo) end
  tool:SetAttribute("Reloading",false)
 end)
 return true
end
function Service.Fire(tool,player,aim)
 local Config=configFor(tool)
 local s=states[tool]; if not s or not finite(aim) then return false end
 local c,head,root=valid(tool,player); if not c or s.reloading then return false end
 local now=os.clock(); if now-s.lastShot<1/Config.FireRate-0.002 then return false end
 if s.ammo<=0 then Service.Reload(tool,player); return false end
 local handle=tool:FindFirstChild("Handle"); local muzzle=handle and handle:FindFirstChild("Muzzle"); if not muzzle then return false end
 local origin=muzzle.WorldPosition
 if (origin-head.Position).Magnitude>8 then return false end
 local delta=aim-origin; if delta.Magnitude<0.01 then return false end
 s.lastShot=now; s.ammo-=1; tool:SetAttribute("Ammo",s.ammo); weaponSound(tool,"FireSound")
 local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={c}; params.IgnoreWater=true
 local obstruction=workspace:Raycast(head.Position,origin-head.Position,params)
 local folder=workspace:FindFirstChild("ActiveEnemies")
 local hitEnemy=false
 local endpoints={}; local damageByEnemy={}
 local pellets=Config.Pellets or 1
 local aimFrame=CFrame.lookAt(Vector3.zero,delta.Unit)
 local rng=Random.new()
 for i=1,pellets do
  local direction=delta.Unit
  if pellets>1 then
   -- Uniform disk spread generated on the server; one shell pays for the entire shot.
   local radius=math.sqrt(rng:NextNumber())*math.tan(math.rad(Config.SpreadDegrees or 6))
   local angle=rng:NextNumber(0,math.pi*2)
   direction=aimFrame:VectorToWorldSpace(Vector3.new(math.cos(angle)*radius,math.sin(angle)*radius,-1)).Unit
  end
  local result=obstruction or workspace:Raycast(origin,direction*Config.Range,params)
  local endpoint=result and result.Position or origin+direction*Config.Range
  table.insert(endpoints,endpoint)
  if result and folder then
   local enemy=result.Instance
   while enemy and enemy.Parent~=folder do enemy=enemy.Parent end
   if enemy and enemy.Parent==folder and enemy:IsA("Model") and enemy:GetAttribute("RoundId")==c:GetAttribute("RoundId") then
    local humanoid=enemy:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health>0 then
     local multiplier=1
     if Config.FalloffStart then
      local t=math.clamp(((endpoint-origin).Magnitude-Config.FalloffStart)/(Config.Range-Config.FalloffStart),0,1)
      multiplier=1-t*(1-(Config.MinDamageMultiplier or .25))
     end
     damageByEnemy[enemy]=(damageByEnemy[enemy] or 0)+Config.Damage*multiplier
    end
   end
  end
 end
 for enemy,damage in damageByEnemy do
  local humanoid=enemy:FindFirstChildOfClass("Humanoid")
  if humanoid and humanoid.Health>0 then
   enemy:SetAttribute("LastDamagedBy",player.UserId);enemy:SetAttribute("LastDamageTime",workspace:GetServerTimeNow())
   humanoid:TakeDamage(damage);hitEnemy=true
  end
 end
 local remote=tool:FindFirstChild("SMGAction")
 if remote then remote:FireClient(player,"Shot",origin,endpoints[1],hitEnemy,pellets>1 and endpoints or nil) end
 return true,hitEnemy
end
function Service.Attach(tool)
 local Config=configFor(tool)
 if states[tool] then return end
 local s={ammo=Config.MagazineSize,lastShot=-math.huge,reloading=false,token=0}; states[tool]=s
 tool:SetAttribute("Ammo",s.ammo); tool:SetAttribute("Reloading",false)
 local remote=tool:WaitForChild("SMGAction")
 local connection=remote.OnServerEvent:Connect(function(player,action,aim)
  if action=="Fire" then Service.Fire(tool,player,aim) elseif action=="Reload" then Service.Reload(tool,player) end
 end)
 tool.Unequipped:Connect(function() local reload=tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("ReloadSound"); if reload then reload:Stop() end; s.token+=1; s.reloading=false; if tool.Parent then tool:SetAttribute("Reloading",false) end end)
 tool.Destroying:Connect(function() s.token+=1; connection:Disconnect(); states[tool]=nil end)
end
return Service