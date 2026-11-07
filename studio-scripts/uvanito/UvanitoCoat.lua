local Coat={}
function Coat.Apply(model)
 Coat.Forelock(model)
 if model:GetAttribute("FilledGrapeCoat") then return end
 local colors={Color3.fromRGB(91,45,103),Color3.fromRGB(121,57,119),Color3.fromRGB(75,39,88),Color3.fromRGB(143,67,126)}
 local n=0
 local function grape(anchor,name,pos,size)
  n+=1
  local p=Instance.new("Part");p.Name=name;p.Shape=Enum.PartType.Ball;p.Size=Vector3.one*size
  p.CFrame=anchor.CFrame*CFrame.new(pos);p.Color=colors[(n-1)%#colors+1];p.Material=Enum.Material.SmoothPlastic
  p.TopSurface=Enum.SurfaceType.Smooth;p.BottomSurface=Enum.SurfaceType.Smooth
  p.CanCollide=false;p.CanTouch=false;p.Massless=true;p.Parent=model
  local w=Instance.new("WeldConstraint");w.Part0=anchor;w.Part1=p;w.Parent=p
 end
 for row=-2,2 do for col=-1,1 do
  local x=col*.64+(row%2)*.12;local z=row*.63
  local y=1.91-.18*(x*x+z*z*.45)
  grape(model.Torso,"UpperCoatGrape",Vector3.new(x,y,z),.73)
 end end
 for row=0,3 do for col=-1,1 do
  grape(model.Head,"RearHeadGrape",Vector3.new(col*.52+(row%2)*.07,-.45+row*.48,.62),.64)
 end end
 for _,side in {-1,1} do for row=0,2 do
  grape(model.Head,"RearHeadGrape",Vector3.new(side*.67,-.25+row*.50,.30),.60)
 end end
 model:SetAttribute("FilledGrapeCoat",true)
end
function Coat.Forelock(model)
 if model:GetAttribute("GrapeForelock") then return end
 local colors={Color3.fromRGB(91,45,103),Color3.fromRGB(121,57,119),Color3.fromRGB(143,67,126)}
 local points={Vector3.new(-.55,1.35,-.55),Vector3.new(0,1.52,-.58),Vector3.new(.55,1.36,-.55),Vector3.new(-.53,.94,-.78),Vector3.new(0,1.02,-.86),Vector3.new(.53,.94,-.78),Vector3.new(0,.72,-.87),Vector3.new(-.28,1.8,-.22),Vector3.new(.32,1.77,-.2)}
 for i,pos in points do
  local p=Instance.new("Part");p.Name="ForeheadGrape";p.Shape=Enum.PartType.Ball;p.Size=Vector3.one*(i==7 and .48 or .64)
  p.CFrame=model.Head.CFrame*CFrame.new(pos);p.Color=colors[(i-1)%#colors+1];p.Material=Enum.Material.SmoothPlastic
  p.TopSurface=Enum.SurfaceType.Smooth;p.BottomSurface=Enum.SurfaceType.Smooth;p.CanCollide=false;p.CanTouch=false;p.Massless=true;p.Parent=model
  local w=Instance.new("WeldConstraint");w.Part0=model.Head;w.Part1=p;w.Parent=p
 end
 model:SetAttribute("GrapeForelock",true)
end
return Coat
