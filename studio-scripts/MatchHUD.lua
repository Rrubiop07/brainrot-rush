local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local StarterGui=game:GetService("StarterGui")
local player=Players.LocalPlayer
local status=RS:WaitForChild("MatchStatus")
local selectWeapon=RS:WaitForChild("SelectWeapon")
local previews=RS:WaitForChild("WeaponPreviews")
local configurations=RS:WaitForChild("WeaponConfigs")
local ids={"StarterSMG","CompactUzi"}
local configs={}
for _,id in ids do configs[id]=require(configurations:WaitForChild(id)) end
local gui=Instance.new("ScreenGui"); gui.Name="BrainrotRushHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=10; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets; gui.Parent=player:WaitForChild("PlayerGui")
local root=Instance.new("Frame"); root.Name="Canvas"; root.AnchorPoint=Vector2.new(.5,.5); root.Position=UDim2.fromScale(.5,.5); root.Size=UDim2.fromOffset(1280,720); root.BackgroundTransparency=1; root.Parent=gui
local scale=Instance.new("UIScale"); scale.Parent=root
local white=Color3.fromRGB(246,244,231)
local gold=Color3.fromRGB(255,195,50)
local dark=Color3.fromRGB(16,19,24)
local green=Color3.fromRGB(81,230,47)
local function round(object,radius) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,radius or 14); c.Parent=object end
local function stroke(object,color,thickness) local s=Instance.new("UIStroke"); s.Color=color or Color3.fromRGB(102,107,109); s.Thickness=thickness or 2; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; s.Parent=object; return s end
local function box(parent,name,x,y,w,h,color)
 local f=Instance.new("Frame"); f.Name=name; f.Position=UDim2.fromOffset(x,y); f.Size=UDim2.fromOffset(w,h); f.BackgroundColor3=color or dark; f.BackgroundTransparency=.13; f.BorderSizePixel=0; f.Parent=parent; round(f); stroke(f); return f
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
 local cf,size=model:GetBoundingBox(); local camera=Instance.new("Camera"); camera.FieldOfView=32; camera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(size.Magnitude*.82,size.Magnitude*.18,size.Magnitude*.23),cf.Position); camera.Parent=viewport; viewport.CurrentCamera=camera
 return viewport
end
local title=text(root,"BrainrotTitle","BRAINROT",418,3,280,48,42); title.Font=Enum.Font.GothamBlack; title.TextStrokeTransparency=.1
local rush=text(root,"RushTitle","RUSH",694,3,160,48,42,Color3.fromRGB(230,41,32)); rush.Font=Enum.Font.GothamBlack; rush.TextStrokeTransparency=.1
local location=text(root,"Location","L O B B Y",480,54,320,24,19)
local statusBox=box(root,"RoundStatus",420,88,440,36)
local statusText=text(statusBox,"Status","WAITING FOR PLAYERS",10,2,420,32,17)
local xpBox=box(root,"Experience",985,7,280,67)
local levelLabel=text(xpBox,"Level","LV. 1",8,3,264,29,24)
local xpTrack=box(xpBox,"XPTrack",10,37,260,22,Color3.fromRGB(45,49,46)); xpTrack:FindFirstChildOfClass("UIStroke"):Destroy(); round(xpTrack,6)
local xpFill=Instance.new("Frame"); xpFill.Name="Fill"; xpFill.BackgroundColor3=gold; xpFill.Size=UDim2.fromScale(0,1); xpFill.BorderSizePixel=0; xpFill.Parent=xpTrack; round(xpFill,6)
local xpLabel=text(xpTrack,"Value","0 / 50 XP",0,0,260,22,14); xpLabel.ZIndex=2; xpLabel.TextStrokeTransparency=.2
local hp=box(root,"Health",14,646,268,61)
text(hp,"Plus","+",8,3,43,50,44)
local hpLabel=text(hp,"Value","100",48,9,62,40,28)
local hpTrack=Instance.new("Frame"); hpTrack.Name="Track"; hpTrack.Position=UDim2.fromOffset(119,18); hpTrack.Size=UDim2.fromOffset(135,26); hpTrack.BackgroundColor3=Color3.fromRGB(46,51,48); hpTrack.BorderSizePixel=0; hpTrack.Parent=hp; round(hpTrack,7)
local hpFill=Instance.new("Frame"); hpFill.Name="Fill"; hpFill.Size=UDim2.fromScale(1,1); hpFill.BackgroundColor3=green; hpFill.BorderSizePixel=0; hpFill.Parent=hpTrack; round(hpFill,7)
local ammo=box(root,"Ammo",980,628,286,79)
local ammoName=text(ammo,"Name","STARTER SMG",12,5,262,19,14)
local ammoLabel=text(ammo,"Count","30 / 30",20,23,246,33,32)
local reloadButton=button(ammo,"Reload","R  RELOAD",69,58,148,18,Color3.fromRGB(40,43,45),function()
 local character=player.Character; local tool=character and character:FindFirstChildOfClass("Tool"); local remote=tool and tool:FindFirstChild("SMGAction"); if remote then remote:FireServer("Reload") end
end); reloadButton.TextSize=11
local hotbar={}
for index,id in {"StarterSMG"} do
 local card=button(root,id.."Slot","",582,628,108,79,Color3.fromRGB(24,28,31),function() selectWeapon:FireServer(player:GetAttribute("SelectedWeapon") or "StarterSMG") end)
 text(card,"Number",tostring(index),7,2,19,21,16)
 gunPreview(card,id,15,10,83,45); gunPreview(card,"CompactUzi",15,10,83,45)
 local name=text(card,"WeaponName",index==1 and "STARTER SMG" or "UZI • LV. 5",3,57,102,17,11)
 hotbar[id]={button=card,label=name,outline=card:FindFirstChildOfClass("UIStroke")}
end
local panel=box(root,"Menu",360,167,650,404); panel.Visible=false
local panelTitle=text(panel,"Title","WEAPONS",20,13,550,34,26); panelTitle.TextXAlignment=Enum.TextXAlignment.Left
button(panel,"Close","X",594,12,40,36,Color3.fromRGB(56,35,34),function() panel.Visible=false end)
local pages={}
for _,name in {"MAP","WEAPONS","PROGRESS","AUDIO"} do local page=Instance.new("Frame"); page.Name=name; page.Position=UDim2.fromOffset(14,61); page.Size=UDim2.fromOffset(622,330); page.BackgroundTransparency=1; page.Visible=false; page.Parent=panel; pages[name]=page end
local selectedPage
local function openPage(name)
 if selectedPage==name and panel.Visible then panel.Visible=false; return end
 selectedPage=name; panelTitle.Text=name; panel.Visible=true
 for key,page in pages do page.Visible=key==name end
end
local sideColors={Color3.fromRGB(231,170,22),Color3.fromRGB(43,195,47),Color3.fromRGB(175,55,230),Color3.fromRGB(23,165,230)}
for i,name in {"MAP","WEAPONS","PROGRESS","AUDIO"} do
 local b=button(root,"Open"..name,name,14,217+(i-1)*86,82,72,sideColors[i],function() openPage(name) end); b.TextSize=12; b.BackgroundColor3=sideColors[i]:Lerp(dark,.83); b:FindFirstChildOfClass("UIStroke").Thickness=3
 local g=Instance.new("UIGradient"); g.Color=ColorSequence.new(Color3.fromRGB(220,220,220),Color3.fromRGB(95,95,95)); g.Rotation=90; g.Parent=b
end
local mapImage=Instance.new("ImageLabel"); mapImage.Name="MapArtwork"; mapImage.Position=UDim2.fromOffset(7,0); mapImage.Size=UDim2.fromOffset(608,280); mapImage.ScaleType=Enum.ScaleType.Fit; mapImage.BackgroundColor3=Color3.fromRGB(20,28,21); mapImage.BorderSizePixel=0; mapImage.Parent=pages.MAP; round(mapImage,9)
local mapTitle=text(pages.MAP,"MapName","SELECTING MAP",8,286,606,36,20)
local equipmentCards={}
for i,id in ids do
 local config=configs[id]; local card=box(pages.WEAPONS,id,5+(i-1)*309,2,301,320,Color3.fromRGB(26,31,34))
 text(card,"Name",config.DisplayName,8,7,285,28,21)
 gunPreview(card,id,26,38,249,145)
 text(card,"Stats",string.format("%d DAMAGE   •   %d ROUNDS\n%d SHOTS / SEC",config.Damage,config.MagazineSize,config.FireRate),15,190,271,47,15)
 local b=button(card,"Select","SELECT",26,254,249,44,Color3.fromRGB(42,121,47),function() selectWeapon:FireServer(id) end)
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
 if camera then scale.Scale=math.min(camera.ViewportSize.X/1280,math.max(1,camera.ViewportSize.Y-48)/720) end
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
 ammo.Visible=weaponId~=nil and configs[weaponId]~=nil
 if ammo.Visible then local config=configs[weaponId]; ammoName.Text=string.upper(config.DisplayName).."  •  MAGAZINE"; ammoLabel.Text=string.format("%d / %d",tool:GetAttribute("Ammo") or config.MagazineSize,config.MagazineSize); reloadButton.Text=tool:GetAttribute("Reloading") and "RELOADING..." or "R  RELOAD" end
 for _,entry in hotbar do
  local active=configs[weaponId or selected] and (weaponId or selected) or "StarterSMG"
  entry.label.Text=string.upper(configs[active].DisplayName)
  entry.outline.Color=white; entry.outline.Thickness=3
  for _,child in entry.button:GetChildren() do if child:IsA("ViewportFrame") then child.Visible=child.Name==active.."Preview" end end
 end
 for _,id in ids do
  local unlocked=level>=configs[id].UnlockLevel
  equipmentCards[id].Text=not unlocked and "LOCKED — LEVEL "..configs[id].UnlockLevel or selected==id and "SELECTED" or "SELECT"
  equipmentCards[id].BackgroundColor3=unlocked and Color3.fromRGB(42,121,47) or Color3.fromRGB(69,63,47)
 end
 progressText.Text=string.format("LEVEL %d\n\n%d / %d XP\n\n%d BRAINROTS DEFEATED",level,xp,required,kills)
 unlockText.Text=level<5 and "NEXT UNLOCK: COMPACT UZI AT LEVEL 5" or "COMPACT UZI UNLOCKED"
 local pointer=workspace:FindFirstChild("ArenaFloor") and workspace.ArenaFloor:FindFirstChild("MapModel"); local map=pointer and pointer.Value
 mapTitle.Text=map and (map:GetAttribute("MapName") or map.Name) or "SELECTING MAP"; mapImage.Image=map and (map:GetAttribute("LobbyMapImage") or "") or ""
 if level>lastLevel then toastText.Text=level>=5 and lastLevel<5 and "LEVEL 5 • COMPACT UZI UNLOCKED" or "LEVEL UP • "..level; toastUntil=os.clock()+4 end
 lastLevel=level; toast.Visible=os.clock()<toastUntil
 for sound in sounds do if not sound.Parent then sounds[sound]=nil; originalVolumes[sound]=nil else local enabled=sound.Name=="NightInsects" and ambienceOn or sound.Name~="NightInsects" and effectsOn; sound.Volume=enabled and originalVolumes[sound] or 0 end end
end)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,false) end)for _,name in {"BrainrotTitle","RushTitle"} do local title=root:FindFirstChild(name); if title then title:Destroy() end end
location.Position=UDim2.fromOffset(480,7)
statusBox.Position=UDim2.fromOffset(420,39)
