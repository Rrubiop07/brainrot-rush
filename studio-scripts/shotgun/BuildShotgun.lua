-- Run in edit mode after installing config/client source. No downloaded models.
local SS=game:GetService("ServerStorage")
local RS=game:GetService("ReplicatedStorage")
local t=Instance.new("Tool");t.Name="PumpShotgun";t.RequiresHandle=true;t.CanBeDropped=false
for name,value in {WeaponId="PumpShotgun",DisplayName="Pump Shotgun",UnlockLevel=10,PrototypeWeapon=true,MagazineSize=6,Ammo=6,Damage=8,Reloading=false} do t:SetAttribute(name,value) end
local metal=Color3.fromRGB(42,46,49);local wood=Color3.fromRGB(112,66,39);local black=Color3.fromRGB(22,24,26)
local function part(name,size,pos,color)
 local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=CFrame.new(pos);p.Color=color;p.Material=Enum.Material.SmoothPlastic
 p.TopSurface=Enum.SurfaceType.Smooth;p.BottomSurface=Enum.SurfaceType.Smooth
 p.CanCollide=false;p.CanTouch=false;p.Massless=true;p.Parent=t;return p
end
local handle=part("Handle",Vector3.new(.38,.85,.5),Vector3.zero,wood)
local function weld(p,anchor)
 local w=Instance.new("WeldConstraint");w.Part0=anchor or handle;w.Part1=p;w.Parent=p;return p
end
weld(part("Receiver",Vector3.new(.48,.52,1.25),Vector3.new(0,.62,-.30),metal))
weld(part("EjectionPort",Vector3.new(.012,.20,.45),Vector3.new(.247,.67,-.32),black))
weld(part("Bolt",Vector3.new(.035,.12,.26),Vector3.new(.26,.67,-.22),Color3.fromRGB(108,111,113)))
weld(part("StockNeck",Vector3.new(.34,.37,.60),Vector3.new(0,.38,.55),wood))
weld(part("Stock",Vector3.new(.43,.72,1.0),Vector3.new(0,.28,1.27),wood))
weld(part("ButtPad",Vector3.new(.47,.79,.13),Vector3.new(0,.28,1.83),black))
local function cylinder(name,r,length,pos,color)
 local p=part(name,Vector3.new(length,r,r),pos,color);p.Shape=Enum.PartType.Cylinder;p.CFrame*=CFrame.Angles(0,math.pi/2,0);return weld(p)
end
cylinder("Barrel",.25,2.7,Vector3.new(0,.73,-2.05),metal)
cylinder("MagazineTube",.23,2.1,Vector3.new(0,.40,-1.80),black)
cylinder("MuzzleRing",.31,.12,Vector3.new(0,.73,-3.41),metal)
cylinder("Bore",.18,.015,Vector3.new(0,.73,-3.48),Color3.fromRGB(6,7,8))
local pump=part("Pump",Vector3.new(.53,.40,.95),Vector3.new(0,.38,-1.75),wood)
local motor=Instance.new("Motor6D");motor.Name="PumpMotor";motor.Part0=handle;motor.Part1=pump;motor.C0=handle.CFrame:ToObjectSpace(pump.CFrame);motor.Parent=handle
for i=1,7 do weld(part("PumpGripRidge",Vector3.new(.56,.43,.035),Vector3.new(0,.38,-2.16+(i-1)*.13),Color3.fromRGB(72,43,28)),pump) end
weld(part("FrontSight",Vector3.new(.09,.12,.12),Vector3.new(0,.91,-3.20),Color3.fromRGB(185,170,125)))
weld(part("RearSight",Vector3.new(.32,.1,.12),Vector3.new(0,.94,.04),black))
weld(part("TriggerGuardBottom",Vector3.new(.13,.10,.5),Vector3.new(0,-.01,-.55),black))
weld(part("TriggerGuardFront",Vector3.new(.13,.36,.1),Vector3.new(0,.14,-.79),black))
weld(part("Trigger",Vector3.new(.10,.27,.08),Vector3.new(0,.22,-.47),black))
local muzzle=Instance.new("Attachment");muzzle.Name="Muzzle";muzzle.CFrame=CFrame.new(0,.73,-3.52);muzzle.Parent=handle
local flash=weld(part("MuzzleFlash",Vector3.new(.45,.45,.22),Vector3.new(0,.73,-3.57),Color3.fromRGB(255,201,92)));flash.Material=Enum.Material.Neon;flash.Transparency=1
for _,name in {"FireSound","ReloadSound"} do
 local sound=SS.StarterSMG.Handle[name]:Clone();sound.Parent=handle
 if name=="FireSound" then sound.PlaybackSpeed=.75;sound.Volume=.50 else sound.PlaybackSpeed=.8 end
end
t.Grip=SS.StarterSMG.Grip
SS.StarterSMG.Server:Clone().Parent=t
local client=SS.StarterSMG.Client:Clone();client.Source=SS.ShotgunClientSource.Value;client.Parent=t
local remote=Instance.new("RemoteEvent");remote.Name="SMGAction";remote.Parent=t
t.Parent=SS
local preview=Instance.new("Model");preview.Name="PumpShotgun"
for _,p in t:GetChildren() do if p:IsA("BasePart") then
 local copy=p:Clone();for _,c in copy:GetDescendants() do if c:IsA("JointInstance") or c:IsA("WeldConstraint") or c:IsA("Sound") then c:Destroy() end end
 copy.Anchored=true;copy.Parent=preview
end end
preview.Parent=RS.WeaponPreviews
print("SHOTGUN_MODEL_READY",#t:GetDescendants())
