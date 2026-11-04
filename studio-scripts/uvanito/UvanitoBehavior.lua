-- Server-authoritative movement, charge collision, and damage. Visual poses live on clients.
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local PathfindingService=game:GetService("PathfindingService")
local Debris=game:GetService("Debris")
local TweenService=game:GetService("TweenService")
local Behavior={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function unit(v,fallback) return v.Magnitude>.001 and v.Unit or fallback end
local function eligible(player,char)
 local h=char and char:FindFirstChildOfClass("Humanoid")
 return player.Parent==Players and player.Character==char and char:IsDescendantOf(workspace) and h and h.Health>0 and char:FindFirstChild("HumanoidRootPart")
end
function Behavior.Bind(enemy,participants,wave)
 local root=enemy:FindFirstChild("HumanoidRootPart"); local h=enemy:FindFirstChildOfClass("Humanoid")
 assert(root and h,"Uvanito needs a root and humanoid")
 local rng=Random.new(); local direction=unit(flat(root.CFrame.LookVector),Vector3.new(0,0,-1))
 local state,age,nextPath,clock="Seeking",0,0,0
 local chargeDirection=direction; local target; local nodes,nodeIndex; local pathPending=false
 local speed=0; local chargeTime=1.5; local reboundDirection=-direction
 local connection,deadConnection,destroyConnection
 local groundOffset=enemy:GetAttribute("GroundOffset") or 3.2
 local function setState(value)
  state=value; age=0
  enemy:SetAttribute("UvanitoState",value)
  enemy:SetAttribute("StateStartedAt",workspace:GetServerTimeNow())
  enemy:SetAttribute("MotionSpeed",0)
 end
 local function allCharacters()
  local chars={}
  for _,p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(chars,p.Character) end end
  return chars
 end
 local function environmentParams()
  local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.RespectCanCollide=true
  local ignore=allCharacters(); table.insert(ignore,wave.Folder)
  local corpses=workspace:FindFirstChild("EnemyCorpses"); if corpses then table.insert(ignore,corpses) end
  params.FilterDescendantsInstances=ignore; return params
 end
 local function validTarget(char)
  for p,c in pairs(participants) do if c==char and eligible(p,c) then return true end end
  return false
 end
 local function nearest()
  local best,dist
  for p,c in pairs(participants) do
   if eligible(p,c) then
    local d=(c.HumanoidRootPart.Position-root.Position).Magnitude
    if not dist or d<dist then best,dist=c,d end
   end
  end
  return best,dist
 end
 local function clearSight(char)
  return workspace:Raycast(root.Position,char.HumanoidRootPart.Position-root.Position,environmentParams())==nil
 end
 local function place(pos,heading)
  direction=unit(flat(heading),direction)
  root.CFrame=CFrame.lookAt(pos,pos+direction)
 end
 local function groundAt(pos)
  local hit=workspace:Raycast(pos+Vector3.new(0,3,0),Vector3.new(0,-12,0),environmentParams())
  if not hit or hit.Normal.Y<.55 then return nil end
  local y=hit.Position.Y+groundOffset
  if math.abs(y-root.Position.Y)>2.5 then return nil end
  return Vector3.new(pos.X,y,pos.Z)
 end
 local function obstruction(delta)
  if delta.Magnitude<.001 then return nil end
  -- Swept body catches walls/props between updates; the bottom clears studs and gravel.
  return workspace:Blockcast(root.CFrame*CFrame.new(0,-.35,-.25),Vector3.new(3.45,4.3,4.8),delta,environmentParams())
 end
 local function move(delta,heading)
  local hit=obstruction(delta)
  local allowed=hit and math.max(0,hit.Distance-.08) or delta.Magnitude
  local candidate=root.Position+unit(delta,Vector3.zero)*allowed
  local grounded=groundAt(candidate)
  if grounded then place(grounded,heading) end
  return hit,grounded~=nil
 end
 local function updateHealth()
  local gui=enemy:FindFirstChild("EnemyHealth")
  if not gui then return end
  gui.Panel.Fill.Size=UDim2.fromScale(math.clamp(h.Health/h.MaxHealth,0,1),.2)
  gui.Panel.Amount.Text=string.format("%d / %d",math.ceil(h.Health),h.MaxHealth)
 end
 local gui=Instance.new("BillboardGui"); gui.Name="EnemyHealth"; gui.Adornee=enemy.Head
 gui.Size=UDim2.fromOffset(180,48); gui.StudsOffsetWorldSpace=Vector3.new(0,2.5,0); gui.MaxDistance=85; gui.AlwaysOnTop=false
 local panel=Instance.new("Frame"); panel.Name="Panel"; panel.Size=UDim2.fromScale(1,1); panel.BackgroundColor3=Color3.fromRGB(24,20,30); panel.BackgroundTransparency=.16; panel.BorderSizePixel=0; panel.Parent=gui
 local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,6);corner.Parent=panel
 local title=Instance.new("TextLabel"); title.Size=UDim2.fromScale(1,.48);title.BackgroundTransparency=1;title.Font=Enum.Font.GothamBold;title.TextSize=13;title.TextColor3=Color3.fromRGB(235,222,248);title.Text="UVANITO PECORARITO";title.Parent=panel
 local amount=Instance.new("TextLabel");amount.Name="Amount";amount.Position=UDim2.fromScale(0,.44);amount.Size=UDim2.fromScale(1,.34);amount.BackgroundTransparency=1;amount.Font=Enum.Font.GothamMedium;amount.TextSize=12;amount.TextColor3=Color3.new(1,1,1);amount.Parent=panel
 local fill=Instance.new("Frame");fill.Name="Fill";fill.Position=UDim2.fromScale(0,.8);fill.Size=UDim2.fromScale(1,.2);fill.BorderSizePixel=0;fill.BackgroundColor3=Color3.fromRGB(172,91,207);fill.Parent=panel;gui.Parent=enemy
 updateHealth()
 local healthConnection
 local deadHandled=false
 local function cleanup()
  if connection then connection:Disconnect();connection=nil end
  if deadConnection then deadConnection:Disconnect();deadConnection=nil end
  if destroyConnection then destroyConnection:Disconnect();destroyConnection=nil end
  if healthConnection then healthConnection:Disconnect();healthConnection=nil end
 end
 local function onDeath()
  if deadHandled then return end;deadHandled=true
  cleanup(); setState("Dead"); gui.Enabled=false
  -- Leave a short defeated pose; active wave accounting is owned by EnemyService.
  local corpses=workspace:FindFirstChild("EnemyCorpses") or Instance.new("Folder",workspace);corpses.Name="EnemyCorpses";enemy.Parent=corpses
  task.delay(3,function()
   if enemy.Parent then for _,p in ipairs(enemy:GetDescendants()) do if p:IsA("BasePart") then TweenService:Create(p,TweenInfo.new(.65),{Transparency=1}):Play() end end end
  end)
  Debris:AddItem(enemy,3.8)
 end
 deadConnection=h.Died:Connect(onDeath)
 healthConnection=h.HealthChanged:Connect(function() updateHealth();if h.Health<=0 then onDeath() end end)
 destroyConnection=enemy.Destroying:Connect(cleanup)
 local function requestPath(char)
  if pathPending or clock<nextPath then return end
  nextPath=clock+1.2;pathPending=true
  local start,finish=root.Position,char.HumanoidRootPart.Position
  task.spawn(function()
   local path=PathfindingService:CreatePath({AgentRadius=2.3,AgentHeight=7,AgentCanJump=false,WaypointSpacing=4})
   local ok=pcall(function() path:ComputeAsync(start,finish) end)
   pathPending=false
   if enemy.Parent and h.Health>0 and state=="Seeking" then
    if ok and path.Status==Enum.PathStatus.Success then nodes=path:GetWaypoints();nodeIndex=2 else nodes=nil end
   end
  end)
 end
 local function hitPlayer(delta,wall)
  local chars={}
  for p,c in pairs(participants) do if eligible(p,c) then table.insert(chars,c) end end
  if #chars==0 then return nil end
  local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances=chars
  local result=workspace:Spherecast(root.Position+chargeDirection*1.2,1.6,delta,params)
  local victim
  if result and (not wall or result.Distance<=wall.Distance+.05) then
   for _,c in ipairs(chars) do if result.Instance:IsDescendantOf(c) then victim=c;break end end
  end
  -- Shapecasts do not report an initial overlap: check the ram's nose as well.
  if not victim then for _,c in ipairs(chars) do
   local v=c.HumanoidRootPart.Position-(root.Position+chargeDirection*2)
   if flat(v).Magnitude<2.1 and math.abs(v.Y)<3 and clearSight(c) then victim=c;break end
  end end
  if victim and validTarget(victim) and clearSight(victim) then return victim end
  return nil
 end
 setState("Seeking")
 local accumulated=0
 connection=RunService.Heartbeat:Connect(function(dt)
  if h.Health<=0 then onDeath();return end
  if not wave.Active or not enemy:IsDescendantOf(workspace) then cleanup();return end
  accumulated+=dt;if accumulated<1/30 then return end
  dt=math.min(accumulated,.1);accumulated=0
  age=workspace:GetServerTimeNow()-(enemy:GetAttribute("StateStartedAt") or workspace:GetServerTimeNow());clock=os.clock()
  if state=="Seeking" then
   target=nearest()
   if not target then enemy:SetAttribute("MotionSpeed",0);return end
   local targetPos=target.HumanoidRootPart.Position
   local diff=flat(targetPos-root.Position);local visible=clearSight(target)
   if visible and diff.Magnitude<=65 and math.abs(targetPos.Y-root.Position.Y)<6 then
    place(root.Position,diff);nodes=nil;setState("Alert");return
   end
   local destination
   if visible then destination=targetPos;nodes=nil else
    requestPath(target)
    if nodes then
     while nodes[nodeIndex] and flat(nodes[nodeIndex].Position-root.Position).Magnitude<2 do nodeIndex+=1 end
     destination=nodes[nodeIndex] and nodes[nodeIndex].Position
    end
   end
   if destination then
    local d=flat(destination-root.Position);local v=unit(d,direction)
    move(v*math.min(d.Magnitude,(enemy:GetAttribute("WalkSpeed") or 9)*dt),v)
    enemy:SetAttribute("MotionSpeed",9)
   else enemy:SetAttribute("MotionSpeed",0) end
  elseif state=="Alert" then
   if not target or not validTarget(target) then setState("Seeking");return end
   local diff=flat(target.HumanoidRootPart.Position-root.Position)
   place(root.Position,diff)
   if age>=.68 then
    if not clearSight(target) then setState("Seeking");return end
    local lead=flat(target.HumanoidRootPart.AssemblyLinearVelocity)*.12
    if lead.Magnitude>2 then lead=lead.Unit*2 end
    local aim=unit(diff+lead,direction)
    chargeDirection=(CFrame.Angles(0,math.rad(rng:NextNumber(-4,4)),0)*aim).Unit
    chargeTime=math.clamp((diff.Magnitude+12)/(enemy:GetAttribute("ChargeSpeed") or 32),.7,1.75)
    place(root.Position,chargeDirection);setState("Charging")
   end
  elseif state=="Charging" then
   -- Aim is locked after the hop. Moving sideways can make this charge miss.
   speed=enemy:GetAttribute("ChargeSpeed") or 32
   local delta=chargeDirection*speed*dt
   local wall=obstruction(delta);local victim=hitPlayer(delta,wall)
   if victim then
    victim:FindFirstChildOfClass("Humanoid"):TakeDamage(enemy:GetAttribute("ChargeDamage") or 18)
    enemy:SetAttribute("LastChargeOutcome","PlayerHit")
    reboundDirection=-chargeDirection;setState("Recovering")
   elseif wall then
    move(delta,chargeDirection)
    reboundDirection=unit(flat(wall.Normal)-chargeDirection*.3,-chargeDirection)
    enemy:SetAttribute("LastChargeOutcome","WallHit");setState("Stunned")
   else
    local _,grounded=move(delta,chargeDirection)
    enemy:SetAttribute("MotionSpeed",speed)
    if not grounded or age>=chargeTime then
     enemy:SetAttribute("LastChargeOutcome","Missed");setState("Recovering")
    end
   end
  elseif state=="Stunned" then
   if age<.22 then move(reboundDirection*9*(1-age/.22)*dt,direction) end
   if age>=1 then nextPath=0;setState("Seeking") end
  elseif state=="Recovering" then
   if age<.15 and enemy:GetAttribute("LastChargeOutcome")=="PlayerHit" then move(reboundDirection*5*dt,direction) end
   if age>=.65 then nextPath=0;setState("Seeking") end
  end
 end)
 return {Stop=cleanup}
end
return Behavior
