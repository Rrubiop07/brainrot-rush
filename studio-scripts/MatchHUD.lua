local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local StarterGui=game:GetService("StarterGui")
local TweenService=game:GetService("TweenService")
local SharedNet=require(RS:WaitForChild("Shared"):WaitForChild("Net"))
local sharedWeapons=require(RS.Shared.Config.Weapons)
local sharedAmmo={}
SharedNet.get("AmmoSync").OnClientEvent:Connect(function(id,amount,reloading) sharedAmmo[id]={ammo=amount,reloading=reloading} end)
local player=Players.LocalPlayer
local status=RS:WaitForChild("MatchStatus")
local selectWeapon=RS:WaitForChild("SelectWeapon")
local previews=RS:WaitForChild("WeaponPreviews")
local configurations=RS:WaitForChild("WeaponConfigs")
local ids={"StarterSMG","CompactUzi","PumpShotgun"}
local configs={}
for _,id in ids do configs[id]=require(configurations:WaitForChild(id)) end
local gui=Instance.new("ScreenGui"); gui.Name="BrainrotRushHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=10; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets; gui.Parent=player:WaitForChild("PlayerGui")
local root=Instance.new("Frame"); root.Name="Canvas"; root.AnchorPoint=Vector2.new(.5,.5); root.Position=UDim2.fromScale(.5,.5); root.Size=UDim2.fromOffset(1280,720); root.BackgroundTransparency=1; root.Parent=gui
local scale=Instance.new("UIScale"); scale.Parent=root
local white=Color3.fromRGB(246,244,231)
local gold=Color3.fromRGB(239,184,65)
local dark=Color3.fromRGB(21,27,32)
local green=Color3.fromRGB(113,217,121)
local function round(object,radius) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,radius or 10); c.Parent=object end
local function stroke(object,color,thickness) local s=Instance.new("UIStroke"); s.Color=color or Color3.fromRGB(102,107,109); s.Thickness=thickness or 1.5; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; s.Parent=object; return s end
local function box(parent,name,x,y,w,h,color)
 local f=Instance.new("Frame"); f.Name=name; f.Position=UDim2.fromOffset(x,y); f.Size=UDim2.fromOffset(w,h); f.BackgroundColor3=color or dark; f.BackgroundTransparency=.07; f.BorderSizePixel=0; f.Parent=parent; round(f); stroke(f); return f
end
local function text(parent,name,value,x,y,w,h,size,color)
 local t=Instance.new("TextLabel"); t.Name=name; t.Text=value; t.Position=UDim2.fromOffset(x,y); t.Size=UDim2.fromOffset(w,h); t.BackgroundTransparency=1; t.TextColor3=color or white; t.Font=Enum.Font.GothamBold; t.TextSize=size or 20; t.TextWrapped=true; t.Parent=parent; return t
end
local function button(parent,name,value,x,y,w,h,color,callback)
 local b=Instance.new("TextButton"); b.Name=name; b.Text=value; b.Position=UDim2.fromOffset(x,y); b.Size=UDim2.fromOffset(w,h); b.BackgroundColor3=color or Color3.fromRGB(35,41,46); b.BorderSizePixel=0; b.Font=Enum.Font.GothamBold; b.TextColor3=white; b.TextSize=18; b.AutoButtonColor=true; b.Parent=parent; round(b,10); stroke(b,color or Color3.fromRGB(102,107,109)); b.Activated:Connect(callback); return b
end
local function gunPreview(parent,id,x,y,w,h)
 local viewport=Instance.new("ViewportFrame"); viewport.Name=id.."Preview"; viewport.Position=UDim2.fromOffset(x,y); viewport.Size=UDim2.fromOffset(w,h); viewport.BackgroundTransparency=1; viewport.Ambient=Color3.fromRGB(200,204,211); viewport.LightColor=Color3.new(1,1,1); viewport.LightDirection=Vector3.new(-1,-1,-2); viewport.Parent=parent
 local world=Instance.new("WorldModel"); world.Parent=viewport
 local model=previews:WaitForChild(id):Clone(); model.Parent=world
 local cf,size=model:GetBoundingBox(); local camera=Instance.new("Camera"); camera.FieldOfView=32; local view=CFrame.lookAt(cf.Position+Vector3.new(1,.22,.28),cf.Position)
 local function extent(axis) return (math.abs(axis:Dot(cf.RightVector))*size.X+math.abs(axis:Dot(cf.UpVector))*size.Y+math.abs(axis:Dot(cf.LookVector))*size.Z)*.5 end
 local tangent=math.tan(math.rad(camera.FieldOfView*.5))
 local distance=(math.max(extent(view.RightVector)/(tangent*w/h),extent(view.UpVector)/tangent)+extent(view.LookVector))*1.12
 camera.CFrame=CFrame.lookAt(cf.Position-view.LookVector*distance,cf.Position); camera.Parent=viewport; viewport.CurrentCamera=camera
 return viewport
end
 local location=text(root,"Location","L O B B Y",480,54,320,24,19)
local statusBox=box(root,"RoundStatus",420,88,440,36)
local statusText=text(statusBox,"Status","WAITING FOR PLAYERS",10,2,420,32,17)
local xpBox=box(root,"Experience",985,7,280,67)
local levelLabel=text(xpBox,"Level","LV. 1",8,3,264,29,24)
local xpTrack=box(xpBox,"XPTrack",10,37,260,22,Color3.fromRGB(45,49,46)); xpTrack:FindFirstChildOfClass("UIStroke"):Destroy(); round(xpTrack,6)
local xpFill=Instance.new("Frame"); xpFill.Name="Fill"; xpFill.BackgroundColor3=gold; xpFill.Size=UDim2.fromScale(0,1); xpFill.BorderSizePixel=0; xpFill.Parent=xpTrack; round(xpFill,6)
local xpLabel=text(xpTrack,"Value","0 / 50 XP",0,0,260,22,14); xpLabel.ZIndex=2; xpLabel.TextStrokeTransparency=.7
local hp=box(root,"Health",14,646,268,61)
text(hp,"Plus","+",8,3,43,50,44)
local hpLabel=text(hp,"Value","100",48,9,62,40,28)
local hpTrack=Instance.new("Frame"); hpTrack.Name="Track"; hpTrack.Position=UDim2.fromOffset(119,18); hpTrack.Size=UDim2.fromOffset(135,26); hpTrack.BackgroundColor3=Color3.fromRGB(46,51,48); hpTrack.BorderSizePixel=0; hpTrack.Parent=hp; round(hpTrack,7)
local hpFill=Instance.new("Frame"); hpFill.Name="Fill"; hpFill.Size=UDim2.fromScale(1,1); hpFill.BackgroundColor3=green; hpFill.BorderSizePixel=0; hpFill.Parent=hpTrack; round(hpFill,7)
local ammo=box(root,"Ammo",980,628,286,79)
local ammoName=text(ammo,"Name","STARTER SMG",12,5,262,19,14)
local ammoLabel=text(ammo,"Count","30 / 30",20,23,246,33,32)
local reloadButton=button(ammo,"Reload","R  RELOAD",69,58,148,18,Color3.fromRGB(40,43,45),function()
 local character=player.Character; local tool=character and character:FindFirstChildOfClass("Tool"); local remote=tool and tool:FindFirstChild("SMGAction"); if remote then remote:FireServer("Reload") elseif tool and sharedWeapons[tool:GetAttribute("WeaponId")] then SharedNet.get("Reload"):FireServer(tool:GetAttribute("WeaponId")) end
end); reloadButton.TextSize=11
local hotbar={}
for index,id in {"StarterSMG"} do
 local card=button(root,id.."Slot","",560,628,160,86,Color3.fromRGB(24,28,31),function() selectWeapon:FireServer(player:GetAttribute("SelectedWeapon") or "StarterSMG") end)
 text(card,"Number",tostring(index),7,2,19,21,16)
 gunPreview(card,id,29,8,119,48); gunPreview(card,"CompactUzi",29,8,119,48); gunPreview(card,"PumpShotgun",29,8,119,48)
 local name=text(card,"WeaponName",index==1 and "STARTER SMG" or "UZI • LV. 5",5,61,150,20,14)
 hotbar[id]={button=card,label=name,outline=card:FindFirstChildOfClass("UIStroke")}
end
local shade=Instance.new("Frame"); shade.Name="MenuShade"; shade.Size=UDim2.fromScale(1,1); shade.BackgroundColor3=Color3.new(0,0,0); shade.BackgroundTransparency=.5; shade.BorderSizePixel=0; shade.Visible=false; shade.Parent=root
local panel=box(root,"Menu",360,167,650,404); panel.Visible=false; panel.BackgroundTransparency=0
local rule=Instance.new("Frame"); rule.Name="HeaderRule"; rule.Position=UDim2.fromOffset(20,55); rule.Size=UDim2.fromOffset(610,2); rule.BackgroundColor3=gold; rule.BorderSizePixel=0; rule.Parent=panel
local panelTitle=text(panel,"Title","WEAPONS",20,13,550,34,26); panelTitle.TextXAlignment=Enum.TextXAlignment.Left
button(panel,"Close","X",594,12,40,36,Color3.fromRGB(56,35,34),function() panel.Visible=false end)
local pages={}
for _,name in {"MAP","WEAPONS","PROGRESS","AUDIO"} do local page=Instance.new("Frame"); page.Name=name; page.Position=UDim2.fromOffset(14,61); page.Size=UDim2.fromOffset(622,330); page.BackgroundTransparency=1; page.Visible=false; page.Parent=panel; pages[name]=page end
local navigation={}
local selectedPage
local function openPage(name)
 if selectedPage==name and panel.Visible then panel.Visible=false; return end
 selectedPage=name; panelTitle.Text=name; panel.Visible=true
 for key,page in pages do page.Visible=key==name end
 for key,entry in navigation do entry.outline.Color=key==name and entry.color or Color3.fromRGB(72,83,89); entry.button.BackgroundColor3=key==name and entry.color:Lerp(dark,.82) or dark end
end
local function icon(parent,kind,color)
 local frame=Instance.new("Frame"); frame.Name="Icon"; frame.Size=UDim2.fromOffset(34,34); frame.Position=UDim2.fromOffset(12,13); frame.BackgroundTransparency=1; frame.Parent=parent
 local function shape(x,y,w,h,rotation)
  local f=Instance.new("Frame"); f.Position=UDim2.fromOffset(x,y); f.Size=UDim2.fromOffset(w,h); f.BackgroundColor3=color; f.BorderSizePixel=0; f.Rotation=rotation or 0; f.Parent=frame; round(f,2); return f
 end
 local function line(x1,y1,x2,y2,width)
  local d=Vector2.new(x2-x1,y2-y1); local f=shape((x1+x2)/2,(y1+y2)/2,d.Magnitude,width or 2,math.deg(math.atan2(d.Y,d.X))); f.AnchorPoint=Vector2.new(.5,.5)
 end
 if kind=="MAP" then
  line(2,7,11,3); line(11,3,23,8); line(23,8,32,4); line(2,7,2,29); line(2,29,11,25); line(11,25,23,30); line(23,30,32,26); line(32,4,32,26); line(11,3,11,25); line(23,8,23,30)
 elseif kind=="WEAPONS" then
  shape(2,7,28,8,-8); shape(11,14,8,17,15); shape(25,6,8,4,-8); line(20,16,22,23,2); line(22,23,16,23,2)
 elseif kind=="PROGRESS" then
  shape(3,22,6,9); shape(13,15,6,16); shape(23,6,6,25); line(4,15,24,1,2); line(24,1,24,8,2); line(24,1,17,2,2)
 else
  shape(2,12,7,11); shape(9,7,6,21); line(20,11,24,14,2); line(24,14,24,21,2); line(24,21,20,25,2); line(25,5,31,11,2); line(31,11,31,24,2); line(31,24,25,30,2)
 end
end
local sideColors={gold,green,Color3.fromRGB(176,148,233),Color3.fromRGB(106,186,219)}
local sideNames={MAP="Map",WEAPONS="Weapons",PROGRESS="Progress",AUDIO="Audio"}
for i,name in {"MAP","WEAPONS","PROGRESS","AUDIO"} do
 local b=button(root,"Open"..name,"",20,217+(i-1)*76,146,62,dark,function() openPage(name) end)
 local outline=b:FindFirstChildOfClass("UIStroke"); outline.Color=Color3.fromRGB(72,83,89)
 icon(b,name,sideColors[i]); local label=text(b,"Label",sideNames[name],54,16,84,29,18); label.TextXAlignment=Enum.TextXAlignment.Left
 navigation[name]={button=b,color=sideColors[i],outline=outline}
 b.MouseEnter:Connect(function() TweenService:Create(b,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(38,46,51)}):Play() end)
 b.MouseLeave:Connect(function() TweenService:Create(b,TweenInfo.new(.12),{BackgroundColor3=selectedPage==name and panel.Visible and sideColors[i]:Lerp(dark,.82) or dark}):Play() end)
end
local mapImage=Instance.new("ImageLabel"); mapImage.Name="MapArtwork"; mapImage.Position=UDim2.fromOffset(7,0); mapImage.Size=UDim2.fromOffset(608,280); mapImage.ScaleType=Enum.ScaleType.Fit; mapImage.BackgroundColor3=Color3.fromRGB(20,28,21); mapImage.BorderSizePixel=0; mapImage.Parent=pages.MAP; round(mapImage,9)
local mapTitle=text(pages.MAP,"MapName","SELECTING MAP",8,286,606,36,20)
local equipmentCards={}
for i,id in ids do
 local config=configs[id]; local card=box(pages.WEAPONS,id,5+(i-1)*206,2,200,320,Color3.fromRGB(26,31,34))
 text(card,"Name",config.DisplayName,8,7,184,28,18)
 gunPreview(card,id,10,38,180,145)
 text(card,"Stats",(config.Pellets and string.format("%d × %d PELLETS\n%d SHELLS • PUMP ACTION",config.Damage,config.Pellets,config.MagazineSize) or string.format("%d DAMAGE • %d ROUNDS\n%d SHOTS / SEC",config.Damage,config.MagazineSize,config.FireRate)),10,190,180,47,14)
 local b=button(card,"Select","SELECT",10,254,180,44,Color3.fromRGB(42,121,47),function() selectWeapon:FireServer(id) end)
 equipmentCards[id]=b
end
local progressText=text(pages.PROGRESS,"Details","",24,8,574,210,25)
local unlockText=text(pages.PROGRESS,"Unlock","",24,232,574,70,21,gold)
text(pages.AUDIO,"AmbienceLabel","Village ambience",20,22,370,34,23).TextXAlignment=Enum.TextXAlignment.Left
text(pages.AUDIO,"EffectsLabel","Weapon sounds",20,111,370,34,23).TextXAlignment=Enum.TextXAlignment.Left
local ambienceOn,effectsOn=true,true
local ambienceButton,effectsButton
ambienceButton=button(pages.AUDIO,"AmbienceToggle","ON",430,20,158,44,Color3.fromRGB(42,121,47),function() ambienceOn=not ambienceOn; ambienceButton.Text=ambienceOn and "ON" or "OFF" end)
effectsButton=button(pages.AUDIO,"EffectsToggle","ON",430,109,158,44,Color3.fromRGB(42,121,47),function() effectsOn=not effectsOn; effectsButton.Text=effectsOn and "ON" or "OFF" end)
text(pages.AUDIO,"Hint","R to reload  •  1 to equip  •  Choose your gun in WEAPONS",20,221,580,55,17)
local toast=box(root,"LevelToast",420,145,440,48); toast.Visible=false
local toastText=text(toast,"Message","LEVEL UP",8,4,424,40,22,gold)
local lastLevel=player:GetAttribute("Level") or 1
local toastUntil=0
local originalVolumes=setmetatable({},{__mode="k"})
local sounds={}
local function watchSound(object)
 if object:IsA("Sound") and (object.Name=="NightInsects" or object.Name=="ShotPlayback" or object.Name=="ReloadSound") then sounds[object]=true; originalVolumes[object]=object.Volume end
end
workspace.DescendantAdded:Connect(watchSound)
for _,object in workspace:GetDescendants() do watchSound(object) end
UIS.InputBegan:Connect(function(input,processed)
 if processed or UIS:GetFocusedTextBox() then return end
 if input.KeyCode==Enum.KeyCode.One then selectWeapon:FireServer(player:GetAttribute("SelectedWeapon") or "StarterSMG") elseif input.KeyCode==Enum.KeyCode.Escape then panel.Visible=false end
end)
local clock=0
RunService.Heartbeat:Connect(function(dt)
 clock+=dt; if clock<.1 then return end; clock=0
 local camera=workspace.CurrentCamera
 if camera then
  local vp=camera.ViewportSize; scale.Scale=math.max(.35,math.min(vp.X/1280,math.max(1,vp.Y-40)/720))
  root.Size=UDim2.fromOffset(vp.X/scale.Scale,math.max(1,vp.Y-40)/scale.Scale)
 end
 xpBox.Position=UDim2.new(1,-300,0,18)
 hp.Position=UDim2.new(0,20,1,-84)
 ammo.Position=UDim2.new(1,-306,1,-102)
 location.Position=UDim2.new(.5,-160,0,9)
 statusBox.Position=UDim2.new(.5,-220,0,39)
 panel.Position=UDim2.new(.5,-325,.5,-202)
 toast.Position=UDim2.new(.5,-220,0,92)
 for _,entry in hotbar do entry.button.Position=UDim2.new(.5,-80,1,-102) end
 for i,name in {"MAP","WEAPONS","PROGRESS","AUDIO"} do navigation[name].button.Position=UDim2.new(0,20,.5,-146+(i-1)*76) end
 shade.Visible=panel.Visible
 local character=player.Character; local humanoid=character and character:FindFirstChildOfClass("Humanoid")
 local tool=character and character:FindFirstChildOfClass("Tool")
 local weaponId=tool and tool:GetAttribute("WeaponId")
 local level=player:GetAttribute("Level") or 1
 local xp=player:GetAttribute("XP") or 0
 local required=player:GetAttribute("XPRequired") or 50
 local kills=player:GetAttribute("Kills") or 0
 local selected=player:GetAttribute("SelectedWeapon") or "StarterSMG"
 levelLabel.Text="LV. "..level; xpLabel.Text=string.format("%d / %d XP",xp,required); xpFill.Size=UDim2.fromScale(math.clamp(xp/math.max(required,1),0,1),1)
 local health=humanoid and humanoid.Health or 0; hpLabel.Text=tostring(math.ceil(health)); hpFill.Size=UDim2.fromScale(math.clamp(health/(humanoid and humanoid.MaxHealth or 100),0,1),1); hpFill.BackgroundColor3=health<30 and Color3.fromRGB(239,65,45) or green
 local inMatch=character and character:GetAttribute("InMatch")==true
 location.Text=inMatch and "S U R V I V A L" or "L O B B Y"; statusText.Text=status.Value
 local shared=weaponId and sharedWeapons[weaponId]
 local combatGui=player.PlayerGui:FindFirstChild("CombatHud")
 local combatChip=combatGui and combatGui:FindFirstChild("AmmoChip")
 if combatChip then combatChip.Visible=false end
 ammo.Visible=weaponId~=nil and (configs[weaponId]~=nil or shared~=nil)
 if ammo.Visible then
  local config=configs[weaponId]
  local cached=sharedAmmo[weaponId]
  local maximum=config and config.MagazineSize or shared.magazine
  local amount=config and tool:GetAttribute("Ammo") or cached and cached.ammo
  local reloading=config and tool:GetAttribute("Reloading") or cached and cached.reloading
  ammoName.Text=string.upper(config and config.DisplayName or shared.displayName)
  ammoLabel.Text=string.format("%d / %d",amount or maximum,maximum)
  ammoLabel.TextColor3=(amount or maximum)<=maximum*.2 and Color3.fromRGB(245,133,104) or white
  reloadButton.Text=reloading and "RELOADING..." or "R  RELOAD"
 end
 for _,entry in hotbar do
  local active=configs[weaponId or selected] and (weaponId or selected) or "StarterSMG"
  entry.label.Text=string.upper(shared and shared.displayName or configs[active].DisplayName)
  entry.button.Visible=not shared
  entry.outline.Color=white; entry.outline.Thickness=3
  for _,child in entry.button:GetChildren() do if child:IsA("ViewportFrame") then child.Visible=child.Name==active.."Preview" end end
 end
 for _,id in ids do
  local unlocked=level>=configs[id].UnlockLevel
  equipmentCards[id].Text=not unlocked and "LOCKED — LEVEL "..configs[id].UnlockLevel or selected==id and "SELECTED" or "SELECT"
  equipmentCards[id].BackgroundColor3=unlocked and Color3.fromRGB(42,121,47) or Color3.fromRGB(69,63,47)
 end
 progressText.Text=string.format("LEVEL %d\n\n%d / %d XP\n\n%d BRAINROTS DEFEATED",level,xp,required,kills)
 unlockText.Text=level<5 and "NEXT UNLOCK: COMPACT UZI AT LEVEL 5" or level<10 and "NEXT UNLOCK: PUMP SHOTGUN AT LEVEL 10" or "UZI + PUMP SHOTGUN UNLOCKED"
 local pointer=workspace:FindFirstChild("ArenaFloor") and workspace.ArenaFloor:FindFirstChild("MapModel"); local map=pointer and pointer.Value
 mapTitle.Text=map and (map:GetAttribute("MapName") or map.Name) or "SELECTING MAP"; mapImage.Image=map and (map:GetAttribute("LobbyMapImage") or "") or ""
 if level>lastLevel then toastText.Text=level>=10 and lastLevel<10 and "LEVEL 10 • PUMP SHOTGUN UNLOCKED" or level>=5 and lastLevel<5 and "LEVEL 5 • COMPACT UZI UNLOCKED" or "LEVEL UP • "..level; toastUntil=os.clock()+4 end
 lastLevel=level; toast.Visible=os.clock()<toastUntil
 for sound in sounds do if not sound.Parent then sounds[sound]=nil; originalVolumes[sound]=nil else local enabled=sound.Name=="NightInsects" and ambienceOn or sound.Name~="NightInsects" and effectsOn; sound.Volume=enabled and originalVolumes[sound] or 0 end end
end)
player:SetAttribute("UnifiedHUD",true)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,false) end)for _,name in {"BrainrotTitle","RushTitle"} do local title=root:FindFirstChild(name); if title then title:Destroy() end end
location.Position=UDim2.fromOffset(480,7)
statusBox.Position=UDim2.fromOffset(420,39)
