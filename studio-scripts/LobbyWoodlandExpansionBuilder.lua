local B={}
function B.Build()
 assert(not game:GetService("RunService"):IsRunning(),"Stop testing before building")
 local lobby=workspace:WaitForChild("StationLobby")
 assert(not lobby:FindFirstChild("13_WoodlandRange"),"Range already exists")
 game:GetService("ChangeHistoryService"):SetWaypoint("Before woodland lobby expansion")
 local SS=game:GetService("ServerStorage")
 local backup=Instance.new("Folder"); backup.Name="BeforeLobbyLandscapeExpansion"; backup.Parent=SS
 local forest=lobby:WaitForChild("07_ForestSurroundings")
 local shrubs=lobby:WaitForChild("08_PlantersBushesAndRocks")
 local fence=lobby:WaitForChild("06_PerimeterFence")
 local trees={}; local bushes={}; local lantern
 for _,v in forest:GetChildren() do if v:IsA("Model") and v.Name=="BlockyPineTree" then table.insert(trees,v) end end
 for _,v in shrubs:GetChildren() do if v:IsA("Model") then table.insert(bushes,v) end end
 for _,v in fence:GetChildren() do if v:IsA("Model") and v.Name=="WarmLantern" then lantern=v; break end end
 assert(#trees>0 and #bushes>0 and lantern,"Missing station prefabs")
 local landscape=Instance.new("Model"); landscape.Name="14_ExtendedForestLandscape"; landscape.Parent=lobby
 local range=Instance.new("Model"); range.Name="13_WoodlandRange"; range.Parent=lobby
 local ground=Instance.new("Model"); ground.Name="GroundAndHills"; ground.Parent=landscape
 local newTrees=Instance.new("Model"); newTrees.Name="PineForest"; newTrees.Parent=landscape
 local rng=Random.new(91101)
 local C=Color3.fromRGB
 local wood=C(77,49,31); local stone=C(105,96,77); local iron=C(39,46,43)
 local function part(parent,name,size,pos,color,studs)
  local p=Instance.new("Part"); p.Name=name; p.Size=size; p.CFrame=typeof(pos)=="CFrame" and pos or CFrame.new(pos); p.Color=color; p.Material=Enum.Material.SmoothPlastic; p.Anchored=true; p.TopSurface=studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth; p.Parent=parent; return p
 end
 local function rod(parent,name,a,b,width,color)
  return part(parent,name,Vector3.new(width,width,(b-a).Magnitude),CFrame.lookAt((a+b)/2,b),color,false)
 end
 local function sign(parent,name,pos,size,value,normal)
  local p=part(parent,name,Vector3.new(size.X,size.Y,.35),CFrame.lookAt(pos,pos+normal),wood,false)
  local ui=Instance.new("SurfaceGui"); ui.Face=Enum.NormalId.Front; ui.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud; ui.PixelsPerStud=50; ui.Parent=p
  local t=Instance.new("TextLabel"); t.Size=UDim2.fromScale(.94,.86); t.Position=UDim2.fromScale(.03,.07); t.BackgroundTransparency=1; t.Font=Enum.Font.GothamBold; t.TextColor3=C(249,222,163); t.Text=value; t.TextScaled=true; t.TextWrapped=true; t.Parent=ui
  return p
 end
 local function placeModel(template,parent,x,z,y,scale,angle)
  local m=template:Clone(); m.Parent=parent; if scale then m:ScaleTo(template:GetScale()*scale) end
  local cf,sz=m:GetBoundingBox(); local delta=CFrame.new(x,y+sz.Y/2,z)*CFrame.Angles(0,angle or 0,0)*cf:Inverse(); m:PivotTo(delta*m:GetPivot()); return m
 end
 local function save(v)
  v:SetAttribute("ExpansionOriginalParent",v.Parent:GetFullName()); v.Parent=backup
 end
 -- Clear only the new range and gate opening; keep the old pieces for recovery.
 for _,group in {forest,shrubs} do
  for _,v in group:GetChildren() do
   local cf,sz
   if v:IsA("Model") then cf,sz=v:GetBoundingBox() elseif v:IsA("BasePart") then cf,sz=v.CFrame,v.Size end
   if cf then
    local p=cf.Position
    if p.X+sz.X/2>-2729 and p.X-sz.X/2<-2645 and p.Z+sz.Z/2>-33 and p.Z-sz.Z/2<45 then save(v) end
   end
  end
 end
 for _,v in fence:GetChildren() do
  local cf,sz
  if v:IsA("Model") then cf,sz=v:GetBoundingBox() elseif v:IsA("BasePart") then cf,sz=v.CFrame,v.Size end
  if cf and math.abs(cf.X+2644)<1.3 and cf.Z+sz.Z/2>1 and cf.Z-sz.Z/2<15 then save(v) end
 end
 -- Deep, continuous land replaces the visible floating edge under every forest tile.
 part(ground,"ContinuousForestLand",Vector3.new(640,36,560),Vector3.new(-2600,-14,0),C(42,65,34),true)
 part(ground,"RangeEarthFoundation",Vector3.new(88,12,78),Vector3.new(-2684,-.05,6),C(52,73,39),true)
 for x=-2888,-2312,32 do for z=-248,248,32 do
  local dx=x+2600; local dist=Vector2.new(dx,z).Magnitude
  if dist>175 then
   local h=5+math.max(0,dist-170)*.09+math.noise(x/100,z/100)*6
   part(ground,"LowPolyForestRise",Vector3.new(32.1,h+24,32.1),Vector3.new(x,(h-24)/2,z),C(39+rng:NextInteger(0,9),58+rng:NextInteger(0,10),31+rng:NextInteger(0,7)),rng:NextNumber()<.25)
  end
 end end
 for i=1,180 do
  local a=rng:NextNumber(0,math.pi*2); local r=rng:NextNumber(155,267); local x=-2600+math.cos(a)*r; local z=math.sin(a)*r*.85
  local h=4; if Vector2.new(x+2600,z).Magnitude>175 then h=5+math.max(0,Vector2.new(x+2600,z).Magnitude-170)*.09+math.noise(x/100,z/100)*6 end
  placeModel(trees[rng:NextInteger(1,#trees)],newTrees,x,z,h,rng:NextNumber(.7,1.25),rng:NextNumber(0,6.28))
 end
 -- A belt of matching pines wraps the courtyard without blocking its entrance.
 for i=1,34 do
  local side=i%3; local x,z
  if side==0 then x=rng:NextNumber(-2739,-2728); z=rng:NextNumber(-44,57)
  elseif side==1 then x=rng:NextNumber(-2729,-2655); z=rng:NextNumber(-45,-34)
  else x=rng:NextNumber(-2729,-2655); z=rng:NextNumber(46,61) end
  placeModel(trees[rng:NextInteger(1,#trees)],newTrees,x,z,4,rng:NextNumber(.62,.9),rng:NextNumber(0,6.28))
 end
 -- Walkable courtyard with a connected stone entrance path.
 part(range,"CourtyardStone",Vector3.new(76,.35,62),Vector3.new(-2682,6.1,7),C(102,101,83),true)
 part(range,"GateApproach",Vector3.new(17,.3,12),Vector3.new(-2645,6.22,8),C(144,131,100),true)
 part(range,"EntryWalk",Vector3.new(21,.12,12),Vector3.new(-2655,6.34,8),C(146,133,104),true)
 part(range,"RangeTurf",Vector3.new(41,.16,54),Vector3.new(-2692,6.36,7),C(65,79,43),true)
 local function fenceSection(a,b)
  local d=(b-a).Magnitude; local n=math.ceil(d/8)
  for i=0,n do local p=a:Lerp(b,i/n)
   part(range,"StoneFenceFoot",Vector3.new(1.7,2,1.7),p+Vector3.new(0,1,0),stone,true)
   part(range,"RangeFencePost",Vector3.new(.6,8,.6),p+Vector3.new(0,5,0),wood,true)
   part(range,"FenceCap",Vector3.new(.95,.3,.95),p+Vector3.new(0,9.1,0),C(126,103,69),false)
  end
  for i=0,n-1 do local p=a:Lerp(b,i/n); local q=a:Lerp(b,(i+1)/n)
   rod(range,"UpperFenceRail",p+Vector3.new(0,8.3,0),q+Vector3.new(0,8.3,0),.3,wood)
   rod(range,"LowerFenceRail",p+Vector3.new(0,2.3,0),q+Vector3.new(0,2.3,0),.3,wood)
   for k=1,5 do local t=p:Lerp(q,k/6); part(range,"VerticalFenceSlat",Vector3.new(.2,5.8,.2),t+Vector3.new(0,5.2,0),iron,false) end
   rod(range,"FenceDiagonal",p+Vector3.new(0,2.6,0),q+Vector3.new(0,8,0),.16,iron)
   local wall=rod(range,"FenceCollision",p+Vector3.new(0,5,0),q+Vector3.new(0,5,0),.3,iron); wall.Size=Vector3.new(.3,9,(q-p).Magnitude); wall.Transparency=1
  end
 end
 fenceSection(Vector3.new(-2720,6,-25),Vector3.new(-2644,6,-25))
 fenceSection(Vector3.new(-2720,6,39),Vector3.new(-2644,6,39))
 fenceSection(Vector3.new(-2720,6,-25),Vector3.new(-2720,6,39))
 fenceSection(Vector3.new(-2644,6,-25),Vector3.new(-2644,6,0))
 fenceSection(Vector3.new(-2644,6,16),Vector3.new(-2644,6,39))
 -- Open double gate beside the left wing of the station.
 for _,z in {0,16} do
  part(range,"GateStonePillar",Vector3.new(2.1,10.8,2.1),Vector3.new(-2644,11.4,z),stone,true)
  part(range,"GatePillarCap",Vector3.new(2.5,.4,2.5),Vector3.new(-2644,17,z),C(141,122,90),true)
  placeModel(lantern,range,-2644,z,17.2,.45,0)
  local p=Vector3.new(-2645,9,z); local q=Vector3.new(-2651,9,z+(z==0 and 1 or -1))
  rod(range,"OpenGateBottom",p,q,.3,iron); rod(range,"OpenGateTop",p+Vector3.new(0,5,0),q+Vector3.new(0,5,0),.3,iron)
  for j=0,6 do local c=p:Lerp(q,j/6); part(range,"OpenGateIronwork",Vector3.new(.2,5.3,.2),c+Vector3.new(0,2.5,0),iron,false) end
 end
 sign(range,"ShootingRangeGateSign",Vector3.new(-2643.7,18.6,8),Vector2.new(13.7,2.8),"SHOOTING RANGE",Vector3.new(1,0,0))
 -- Covered firing line: open west toward the targets; low brick-red modular roof.
 for _,x in {-2659,-2671} do for _,z in {-19,7,33} do
  part(range,"CanopyPost",Vector3.new(.8,10,.8),Vector3.new(x,11.45,z),wood,true)
  part(range,"PostConcreteFoot",Vector3.new(1.4,.8,1.4),Vector3.new(x,6.7,z),stone,true)
 end end
 for _,x in {-2659,-2671} do part(range,"CanopyLongBeam",Vector3.new(.9,.8,54),Vector3.new(x,16.4,7),wood,false) end
 for z=-20,34,3 do
  local r=part(range,"BrickRedRoofPanel",Vector3.new(15,.45,2.95),CFrame.new(-2665,17.5, z)*CFrame.Angles(0,0,math.rad(7)),C(111+rng:NextInteger(-7,7),49+rng:NextInteger(-4,4),32),false)
 end
 for _,z in {-12,7,26} do
  part(range,"FiringCounter",Vector3.new(2.5,.5,10),Vector3.new(-2669,9.4,z),C(109,70,39),true)
  for _,dz in {-3.8,3.8} do part(range,"CounterLeg",Vector3.new(.5,3,.5),Vector3.new(-2669,7.8,z+dz),wood,false) end
  part(range,"FiringLine",Vector3.new(.35,.05,12),Vector3.new(-2672,6.48,z),C(207,162,57),false)
  placeModel(lantern,range,-2662,z,6.3,.75,0)
 end
 -- Target silhouettes register with Carlos's existing Damageable target system.
 local targets=Instance.new("Model"); targets.Name="PracticeTargets"; targets.Parent=range
 for i,z in {-12,7,26} do
  local x=-2700-(i-1)*3
  local m=Instance.new("Model"); m.Name="PracticeTarget"..i; m:SetAttribute("MaxHealth",100); m:SetAttribute("RespawnSeconds",3); m:SetAttribute("PracticeTarget",true); m.Parent=targets
  local body=part(m,"Torso",Vector3.new(.55,3.3,2.4),Vector3.new(x,9.55,z),C(160,119,63),false); m.PrimaryPart=body
  local head=part(m,"Head",Vector3.new(.65,1.5,1.5),Vector3.new(x,12,z),C(188,146,84),false)
  part(m,"TargetStand",Vector3.new(.45,2,.45),Vector3.new(x,7.2,z),wood,false)
  part(m,"Base",Vector3.new(3,.3,4),Vector3.new(x,6.6,z),stone,true)
  sign(m,"Bullseye",Vector3.new(x+.36,9.6,z),Vector2.new(1.8,2.2),"◎",Vector3.new(1,0,0)).Color=C(97,42,30)
  game:GetService("CollectionService"):AddTag(m,"Damageable")
  sign(range,"LaneNumber"..i,Vector3.new(-2671.2,15,z),Vector2.new(3,1.4),"LANE "..i,Vector3.new(1,0,0))
  for j=0,3 do part(range,"EarthBackstop",Vector3.new(5-j,.95,12-j*.5),Vector3.new(-2717+j*.2,6.9+j*.95,z),C(82,76,48),true) end
 end
 sign(range,"RangeRules",Vector3.new(-2656,11.6,29),Vector2.new(6.5,3.8),"PRACTICE COURTYARD\nFIRE TOWARD TARGETS",Vector3.new(1,0,0))
 -- Mixed low shrubs and rocks around both sides of the new boundary.
 for i=1,72 do
  local x,z
  if i%3==0 then x=rng:NextNumber(-2726,-2722); z=rng:NextNumber(-28,43)
  elseif i%3==1 then x=rng:NextNumber(-2724,-2650); z=rng:NextNumber(-31,-27)
  else x=rng:NextNumber(-2724,-2650); z=rng:NextNumber(41,45) end
  placeModel(bushes[rng:NextInteger(1,#bushes)],landscape,x,z,4,rng:NextNumber(.8,1.35),rng:NextNumber(0,6.28))
 end
 for i=1,28 do
  local x=rng:NextNumber(-2725,-2652); local z=i%2==0 and rng:NextNumber(-23,-21) or rng:NextNumber(35,37)
  local rock=part(range,"AngularWoodlandRock",Vector3.new(rng:NextNumber(1,2.4),rng:NextNumber(.6,1.4),rng:NextNumber(1,2)),CFrame.new(x,6.6,z)*CFrame.Angles(.1,rng:NextNumber(0,6),.1),C(89,92,76),true)
 end
 game:GetService("ChangeHistoryService"):SetWaypoint("Woodland lobby and shooting courtyard")
 print("WOODLAND_BUILD_COMPLETE",#backup:GetChildren(),#newTrees:GetChildren(),#range:GetDescendants())
end
return B