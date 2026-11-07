local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local CAS=game:GetService("ContextActionService")
local RunService=game:GetService("RunService")
local Debris=game:GetService("Debris")
local tool=script.Parent
local Config=require(game.ReplicatedStorage:WaitForChild("WeaponConfigs"):WaitForChild(tool:GetAttribute("WeaponId") or "StarterSMG"))
local player=Players.LocalPlayer
local remote=tool:WaitForChild("SMGAction")
local equipped,held,looping=false,false,false
local mouse,gui,crosshair,renderConnection
local previousCursor=true
local hitUntil=0
local actionName="Reload_"..tool.Name
local function cleanup()
 local wasEquipped=equipped; equipped=false; held=false; CAS:UnbindAction(actionName)
 if renderConnection then renderConnection:Disconnect(); renderConnection=nil end
 if gui then gui:Destroy(); gui=nil; crosshair=nil end
 if wasEquipped then UIS.MouseIconEnabled=previousCursor end
end
local function reloadAction(_,state)
 if state==Enum.UserInputState.Begin and equipped then remote:FireServer("Reload") end
 return Enum.ContextActionResult.Sink
end
local function startFire()
 if not equipped then return end
 held=true; if looping then return end; looping=true
 task.spawn(function()
  while held and equipped and tool.Parent==player.Character do
   if UIS:GetFocusedTextBox() then held=false; break end
   if not tool:GetAttribute("Reloading") then
    if (tool:GetAttribute("Ammo") or 0)>0 then
     local target=mouse and mouse.Hit.Position; if target then remote:FireServer("Fire",target) end
    else remote:FireServer("Reload") end
   end
   if Config.Automatic==false then break end
   task.wait(1/Config.FireRate)
  end
  looping=false
 end)
end
remote.OnClientEvent:Connect(function(action,origin,endpoint,hit,endpoints)
 if action~="Shot" or not equipped then return end
 for _,endpoint in ipairs(endpoints or {endpoint}) do
 local length=(endpoint-origin).Magnitude
 if length>.05 then
  local tracer=Instance.new("Part"); tracer.Name="SMGTracer"; tracer.Size=Vector3.new(.035,.035,length); tracer.CFrame=CFrame.lookAt((origin+endpoint)/2,endpoint); tracer.Color=Color3.fromRGB(248,211,112); tracer.Material=Enum.Material.Neon; tracer.Anchored=true; tracer.CanCollide=false; tracer.CanTouch=false; tracer.CanQuery=false; tracer.CastShadow=false; tracer.Parent=workspace; Debris:AddItem(tracer,.045)
 end
 end
 local pump=tool:FindFirstChild("PumpMotor",true)
 if pump then local original=pump.C0; task.delay(.16,function() if not pump.Parent then return end; local ts=game:GetService("TweenService");local pull=ts:Create(pump,TweenInfo.new(.12),{C0=original*CFrame.new(0,0,.32)});pull:Play();pull.Completed:Wait();if pump.Parent then ts:Create(pump,TweenInfo.new(.15),{C0=original}):Play() end end) end
 local flash=tool:FindFirstChild("MuzzleFlash"); if flash then flash.Transparency=.12; task.delay(.04,function() if flash.Parent then flash.Transparency=1 end end) end
 if hit then hitUntil=os.clock()+.12 end
end)
tool.Equipped:Connect(function(m)
 if equipped then cleanup() end
 equipped=true; mouse=m; previousCursor=UIS.MouseIconEnabled; UIS.MouseIconEnabled=false
 gui=Instance.new("ScreenGui"); gui.Name="WeaponCrosshair"; gui.ResetOnSpawn=false; gui.IgnoreGuiInset=true; gui.DisplayOrder=15; gui.Parent=player:WaitForChild("PlayerGui")
 crosshair=Instance.new("TextLabel"); crosshair.AnchorPoint=Vector2.new(.5,.5); crosshair.Size=UDim2.fromOffset(24,24); crosshair.BackgroundTransparency=1; crosshair.Text="+"; crosshair.Font=Enum.Font.GothamBold; crosshair.TextSize=24; crosshair.TextStrokeTransparency=.4; crosshair.Parent=gui
 renderConnection=RunService.RenderStepped:Connect(function() local p=UIS:GetMouseLocation(); crosshair.Position=UDim2.fromOffset(p.X,p.Y); crosshair.TextColor3=os.clock()<hitUntil and Color3.fromRGB(255,100,91) or Color3.new(1,1,1) end)
 CAS:BindAction(actionName,reloadAction,true,Enum.KeyCode.R,Enum.KeyCode.ButtonX); CAS:SetTitle(actionName,"Reload"); CAS:SetPosition(actionName,UDim2.new(1,-110,1,-230))
end)
tool.Activated:Connect(startFire)
tool.Deactivated:Connect(function() held=false end)
tool.Unequipped:Connect(cleanup)
tool.Destroying:Connect(cleanup)