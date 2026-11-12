local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local remote=ReplicatedStorage:WaitForChild("HarpoonEffects")
local template=ReplicatedStorage:WaitForChild("HarpoonBoltVisual")
local active={}
local UP=Vector3.yAxis
local CLEARANCE=.24
local function flat(v) return Vector3.new(v.X,0,v.Z) end

local function setCurve(shot, sag)
 local a,b=shot.cableStart,shot.cableEnd
 local delta=b.WorldPosition-a.WorldPosition
 if delta.Magnitude<.01 then
  shot.line.CurveSize0,shot.line.CurveSize1=0,0
  return
 end
 -- Gravity bows the cable downward, while tension keeps its shape bounded.
 local mid=a.WorldPosition+delta*.5
 local floor=workspace:Raycast(mid,-UP*1.4,shot.params)
 if floor then sag=math.min(sag,math.max(0,(floor.Distance-.08)/.75)) end
 local tangent0=delta/3-UP*sag
 local tangent1=delta/3+UP*sag
 local function orient(attachment,tangent)
  if tangent.Magnitude<.001 then return end
  local axis=tangent.Unit
  local right=math.abs(axis.Y)<.97 and UP or Vector3.zAxis
  attachment.WorldCFrame=CFrame.fromMatrix(attachment.WorldPosition,axis,(right-axis*axis:Dot(right)).Unit)
 end
 orient(a,tangent0)
 orient(b,tangent1)
 shot.line.CurveSize0,shot.line.CurveSize1=tangent0.Magnitude,tangent1.Magnitude
end

remote.OnClientEvent:Connect(function(muzzle,origin,endpoint,startAt,endAt,hitPart,localPoint,hitNormal)
 if not muzzle or not muzzle:IsDescendantOf(workspace) then return end
 local offset=endpoint-origin
 if offset.Magnitude<.01 then return end
 local bolt=template:Clone()
 local cableStart=Instance.new("Attachment")
 cableStart.Name="HarpoonCableStart"
 cableStart.Position=muzzle.Position
 cableStart.Parent=muzzle.Parent
 local cableEnd=Instance.new("Attachment")
 cableEnd.Position=Vector3.new(0,0,.26)
 cableEnd.Parent=bolt.PrimaryPart
 local line=Instance.new("Beam")
 line.Name="HarpoonTether"
 line.Attachment0,line.Attachment1=cableStart,cableEnd
 line.Width0,line.Width1=.055,.055
 line.Segments=16
 line.FaceCamera=true
 line.Color=ColorSequence.new(Color3.fromRGB(136,234,240))
 line.LightEmission=.55
 line.Parent=bolt
 local pose=CFrame.lookAt(origin,endpoint)
 bolt:PivotTo(pose)
 bolt.Parent=workspace
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={bolt,muzzle:FindFirstAncestorOfClass("Model") or muzzle.Parent}
 params.RespectCanCollide=true
 params.IgnoreWater=true
 active[bolt]={
  muzzle=muzzle,origin=origin,endpoint=endpoint,direction=offset.Unit,
  startAt=startAt,endAt=endAt,outbound=math.clamp(offset.Magnitude/600,.045,.18),
  cableStart=cableStart,cableEnd=cableEnd,line=line,params=params,
  hitPart=hitPart,localPoint=localPoint,hitNormal=hitNormal,
  pose=pose,position=origin,fallSpeed=0,sag=0,
 }
end)

local function impactPosition(shot)
 if shot.hitPart and shot.localPoint and shot.hitPart:IsDescendantOf(workspace) then
  return shot.hitPart.CFrame:PointToWorldSpace(shot.localPoint)
 end
 return shot.endpoint
end

local function drag(shot, muzzle, progress, dt)
 local current=shot.position
 local target=shot.releasePoint:Lerp(muzzle,progress)
 local step=flat(target-current)*(1-math.exp(-22*dt))
 local wall
 if step.Magnitude>.001 then
  wall=workspace:Raycast(current,step,shot.params)
 end
 if wall and wall.Normal.Y<.55 then
  local toWall=step.Unit*math.max(0,wall.Distance-.13)
  local rest=step-toWall
  local slide=flat(rest-wall.Normal*math.min(0,rest:Dot(wall.Normal)))
  if slide.Magnitude>.001 then
   local nextWall=workspace:Raycast(current+toWall,slide,shot.params)
   if nextWall then slide=slide.Unit*math.max(0,nextWall.Distance-.13) end
  end
  step=toWall+slide
 end
 local nextXZ=current+step
 shot.fallSpeed=math.min(shot.fallSpeed+70*dt,65)
 local nextY=current.Y-shot.fallSpeed*dt
 -- The line supports the bolt over holes so it can land when it reaches ground again.
 local hangingY=math.min(shot.releasePoint.Y,muzzle.Y)-2.5
 local probe=Vector3.new(nextXZ.X,current.Y+.60,nextXZ.Z)
 local floor=workspace:Raycast(probe,-UP*(probe.Y-nextY+CLEARANCE),shot.params)
 local grounded=floor and floor.Normal.Y>=.55
 if not grounded then
  local support=workspace:Raycast(probe,-UP*12,shot.params)
  if (not support or support.Normal.Y<.55) and nextY<hangingY then
   nextY=math.min(current.Y,hangingY)
   shot.fallSpeed=0
  end
  if not support and current.Y < muzzle.Y-.5 then
   local recoveryProbe=Vector3.new(nextXZ.X,muzzle.Y+.6,nextXZ.Z)
   local surface=workspace:Raycast(recoveryProbe,-UP*(recoveryProbe.Y-current.Y+.35),shot.params)
   if surface and surface.Normal.Y>=.55 and surface.Position.Y<=muzzle.Y then
    floor=surface
    grounded=true
   end
  end
 end
 if grounded then
  nextY=floor.Position.Y+CLEARANCE
  shot.fallSpeed=0
 end
 local position=Vector3.new(nextXZ.X,nextY,nextXZ.Z)
 -- The last part of the pull lifts the bolt into the reel instead of through the floor.
 local lift=math.clamp((progress-.88)/.12,0,1)
 if lift>0 then
  shot.liftStart=shot.liftStart or position
  position=shot.liftStart:Lerp(muzzle,lift)
  grounded=false
 end
 return position,grounded
end

RunService.RenderStepped:Connect(function(deltaTime)
 local now=workspace:GetServerTimeNow()
 local dt=math.min(deltaTime,.10)
 for bolt,shot in active do
  if now>=shot.endAt or not shot.muzzle:IsDescendantOf(workspace) then
   active[bolt]=nil
   shot.cableStart:Destroy()
   bolt:Destroy()
   continue
  end
  local muzzle=shot.muzzle.WorldPosition
  local age=math.max(now-shot.startAt,0)
  local release=shot.outbound+(shot.hitNormal and .12 or 0)
  local position,heading,grounded
  if age<shot.outbound then
   position=shot.origin:Lerp(shot.endpoint,age/shot.outbound)
   heading=shot.direction
  elseif age<release then
   position=impactPosition(shot)-shot.direction*.72
   heading=shot.direction
  else
   if not shot.releasePoint then
    local impact=impactPosition(shot)
    shot.releasePoint=impact-(shot.hitNormal and shot.direction*.85 or Vector3.zero)
    shot.position=shot.releasePoint
   end
   local progress=math.clamp((age-release)/(shot.endAt-shot.startAt-release),0,1)
   position,grounded=drag(shot,muzzle,progress,dt)
   -- Claude (Nov 2026): while reeled in, the tip points back the way it came (away from the gun),
   -- following the path traveled by the bolt, including sideways motion along walls.
   heading=shot.position-position
   if grounded then heading=flat(heading) end
  end
  local rotation=shot.pose.Rotation
  if heading.Magnitude>.01 then
   local direction=heading.Unit
   local up=math.abs(direction.Y)>.97 and Vector3.zAxis or UP
   local desired=CFrame.lookAt(Vector3.zero,direction,up)
   rotation=rotation:Lerp(desired,1-math.exp(-16*dt))
  end
  shot.pose=CFrame.new(position)*rotation
  shot.position=position
  bolt:PivotTo(shot.pose)
  local length=(position-muzzle).Magnitude
  local sag=age>=release and math.min(length*.055,.9) or 0
  shot.sag+=(sag-shot.sag)*(1-math.exp(-12*dt))
  setCurve(shot,shot.sag)
 end
end)
