-- Builds the grape sheep from ordinary Roblox parts. Coordinates are relative to the ground.
local Builder = {}
function Builder.Build()
 local model=Instance.new("Model"); model.Name="UvanitoPecorarito"
 local cream=Color3.fromRGB(230,218,181)
 local plum=Color3.fromRGB(70,34,76)
 local grapes={Color3.fromRGB(91,45,103),Color3.fromRGB(121,57,119),Color3.fromRGB(75,39,88),Color3.fromRGB(143,67,126),Color3.fromRGB(104,53,112)}
 local rng=Random.new(417)
 local function part(name,size,cf,color,shape)
  local p=Instance.new("Part"); p.Name=name; p.Size=size; p.CFrame=cf; p.Color=color
  p.Material=Enum.Material.SmoothPlastic; p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
  p.CanCollide=false; p.CanTouch=false; p.Massless=true
  if shape then p.Shape=shape end
  p.Parent=model; return p
 end
 local function ball(name,size,pos,color) return part(name,size,CFrame.new(pos),color,Enum.PartType.Ball) end
 local function weld(anchor,p)
  local w=Instance.new("WeldConstraint"); w.Part0=anchor; w.Part1=p; w.Parent=p
  return p
 end
 local joints=Instance.new("Folder"); joints.Name="UvanitoJoints"; joints.Parent=model
 local function motor(name,a,b,pivot)
  local m=Instance.new("Motor6D"); m.Name=name; m.Part0=a; m.Part1=b
  m.C0=a.CFrame:ToObjectSpace(pivot); m.C1=b.CFrame:ToObjectSpace(pivot); m.Parent=joints; return m
 end
 local root=part("HumanoidRootPart",Vector3.new(3.1,3.2,4.2),CFrame.new(0,3.2,0),plum)
 root.Transparency=1; root.Anchored=true; root.CanQuery=false; model.PrimaryPart=root
 local torso=ball("Torso",Vector3.new(3.5,3.8,4.5),Vector3.new(0,3.5,0),plum)
 motor("Body",root,torso,root.CFrame)
 -- Offset rings make the grape coat dense without hundreds of hidden parts.
 for row=0,7 do
  local latitude=-1.12+row*.31
  local n=math.max(7,math.floor(18*math.cos(latitude)))
  for col=1,n do
   local angle=(col/n+(row%2)*.035)*math.pi*2
   local p=Vector3.new(math.cos(angle)*1.67*math.cos(latitude),3.5+1.77*math.sin(latitude),math.sin(angle)*2.15*math.cos(latitude))
   local green=(row==3 and col>=5 and col<=6) or (row==5 and col==12) or (row==2 and col==10)
   local color=green and Color3.fromRGB(139+rng:NextInteger(-10,15),157+rng:NextInteger(-10,15),65) or grapes[rng:NextInteger(1,#grapes)]
   local d=rng:NextNumber(.61,.79)
   weld(torso,ball("Grape",Vector3.new(d,d*.96,d),p,color))
  end
 end
 for _,v in ipairs({{"FrontLeft",-1.05,-1.3},{"FrontRight",1.05,-1.3},{"BackLeft",-1.05,1.25},{"BackRight",1.05,1.25}}) do
  local name,x,z=v[1],v[2],v[3]
  local leg=part(name.."Leg",Vector3.new(.49,1.65,.54),CFrame.new(x,1.25,z)*CFrame.Angles(.05,0,0),cream)
  motor(name,torso,leg,CFrame.new(x,2.05,z))
  local hoof=weld(leg,part(name.."Hoof",Vector3.new(.66,.46,.86),CFrame.new(x,.25,z-.1),Color3.fromRGB(63,51,48)))
  weld(leg,part(name.."HoofSplit",Vector3.new(.045,.3,.025),CFrame.new(x,.25,z-.543),Color3.fromRGB(28,25,29)))
  hoof.TopSurface=Enum.SurfaceType.Studs
 end
 -- Block-built sheep face and muzzle match Camello; rounded eyes keep expression.
 local head=part("Head",Vector3.new(1.35,2.12,1.25),CFrame.new(0,5.05,-2.05),cream)
 motor("Neck",torso,head,CFrame.new(0,4.65,-1.65))
 weld(head,part("Muzzle",Vector3.new(1.05,.73,1.30),CFrame.new(0,4.29,-2.66),Color3.fromRGB(214,201,167)))
 for _,side in ipairs({-1,1}) do
  local ear=part("Ear",Vector3.new(1.23,.35,.57),CFrame.new(side*1.02,5.56,-1.97)*CFrame.Angles(0,0,side*.18),cream)
  weld(head,ear)
  weld(head,part("InnerEar",Vector3.new(.86,.19,.18),ear.CFrame*CFrame.new(0,.05,-.22),Color3.fromRGB(159,111,117)))
  local eyeCF=CFrame.new(side*.49,5.36,-2.72)*CFrame.Angles(0,side*.27,side*-.12)
  weld(head,part("EyeSocket",Vector3.new(.47,.48,.18),eyeCF,Color3.fromRGB(100,88,76),Enum.PartType.Ball))
  weld(head,part("Eye",Vector3.new(.33,.32,.15),eyeCF*CFrame.new(0,0,-.07),Color3.fromRGB(244,231,190),Enum.PartType.Ball))
  weld(head,part("Pupil",Vector3.new(.22,.13,.055),eyeCF*CFrame.new(0,0,-.151),Color3.fromRGB(24,20,29),Enum.PartType.Ball))
  weld(head,ball("EyeHighlight",Vector3.new(.065,.065,.045),(eyeCF*CFrame.new(-.045,.065,-.18)).Position,Color3.new(1,1,1)))
  weld(head,part("Nostril",Vector3.new(.16,.2,.08),CFrame.new(side*.23,4.36,-3.32)*CFrame.Angles(0,0,side*-.25),Color3.fromRGB(54,45,47),Enum.PartType.Ball))
 end
 weld(head,part("Mouth",Vector3.new(.38,.045,.035),CFrame.new(0,4.07,-3.33),Color3.fromRGB(96,75,73)))
 for row=0,2 do for col=-1,1 do
  local p=Vector3.new(col*.53+(row%2)*.10,6.02+row*.25,-2.1+row*.35)
  weld(head,ball("CrownGrape",Vector3.new(.65,.65,.65),p,grapes[(col+row+6)%#grapes+1]))
 end end
 for _,side in ipairs({-1,1}) do
  for n=0,3 do weld(head,ball("CheekGrape",Vector3.new(.55,.58,.55),Vector3.new(side*.73,5.85-n*.44,-1.67),grapes[(n+2)%#grapes+1])) end
 end
 local stem=weld(head,part("GrapeStem",Vector3.new(.18,.7,.18),CFrame.new(.42,6.72,-1.5)*CFrame.Angles(0,0,-.22),Color3.fromRGB(94,83,46)))
 for n=1,3 do
  local leaf=Instance.new("WedgePart"); leaf.Name="GrapeLeaf"; leaf.Size=Vector3.new(.7,.16,1.1)
  leaf.CFrame=CFrame.new(.55+(n-2)*.38,6.8,-1.5)*CFrame.Angles(-.25,(n-2)*.8,.3)
  leaf.Color=Color3.fromRGB(67+n*10,117+n*8,48); leaf.Material=Enum.Material.SmoothPlastic
  leaf.CanCollide=false; leaf.CanTouch=false; leaf.Massless=true; leaf.Parent=model; weld(head,leaf)
 end
 weld(torso,ball("GrapeTail",Vector3.new(.68,.83,.7),Vector3.new(0,3.48,2.42),grapes[2]))
 local h=Instance.new("Humanoid"); h.Name="Humanoid"; h.MaxHealth=150; h.Health=150
 h.WalkSpeed=0; h.AutoRotate=false; h.BreakJointsOnDeath=false; h.RequiresNeck=false
 h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None; h.Parent=model
 model:SetAttribute("FaceStyle","Blocky Camello-style sheep face"); model:SetAttribute("CharacterId","UvanitoPecorarito"); model:SetAttribute("CharacterName","Uvanito Pecorarito")
 model:SetAttribute("GroundOffset",3.2); model:SetAttribute("AgentRadius",2.3); model:SetAttribute("AgentHeight",7)
 model:SetAttribute("KillXP",30); model:SetAttribute("ChargeDamage",18); model:SetAttribute("ChargeSpeed",32)
 model:SetAttribute("WalkSpeed",9); model:SetAttribute("Behavior","UvanitoCharge"); model:SetAttribute("UvanitoState","Idle")
 model:SetAttribute("StateStartedAt",0); model:SetAttribute("FirstWave",4)
 game:GetService("CollectionService"):AddTag(model,"UvanitoAnimated")
 require(script.Parent:WaitForChild("UvanitoCoat")).Apply(model)
 return model
end
return Builder
