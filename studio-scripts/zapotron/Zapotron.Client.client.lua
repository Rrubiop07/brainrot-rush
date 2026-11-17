local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local tool = script.Parent
local Config = require(game.ReplicatedStorage.WeaponConfigs.Zapotron)
local player = Players.LocalPlayer
local remote = tool:WaitForChild("SMGAction")
local equipped, held = false, false
local mouse, gui, crosshair, chargeLabel, renderConnection
local previousCursor = true
local hitUntil, chargeStart, nextShot = 0, 0, 0
local actionName = "Reload_Zapotron"

local function centerAim()
 return (UIS.TouchEnabled and not UIS.KeyboardEnabled)
  or string.find(UIS:GetLastInputType().Name, "Gamepad") ~= nil
end

local function cleanup()
 if equipped then remote:FireServer("CancelCharge") end
 local wasEquipped = equipped
 equipped, held = false, false
 CAS:UnbindAction(actionName)
 if renderConnection then renderConnection:Disconnect(); renderConnection = nil end
 if gui then gui:Destroy(); gui, crosshair, chargeLabel = nil, nil, nil end
 if wasEquipped then UIS.MouseIconEnabled = previousCursor end
end

local function cancelCharge()
 held = false
 remote:FireServer("CancelCharge")
end

local function reloadAction(_, state)
 if state == Enum.UserInputState.Begin and equipped then
  cancelCharge()
  remote:FireServer("Reload")
 end
 return Enum.ContextActionResult.Sink
end

local function startFire()
 if not equipped or held or UIS:GetFocusedTextBox()
  or tool:GetAttribute("Reloading") or os.clock() < nextShot then return end
 if (tool:GetAttribute("Ammo") or 0) <= 0 then remote:FireServer("Reload"); return end
 held = true
 chargeStart = os.clock()
 remote:FireServer("BeginCharge")
end

local function releaseFire()
 if not held then return end
 held = false
 if not equipped then return end
 local camera = workspace.CurrentCamera
 local target
 if centerAim() then
  local ray = camera:ViewportPointToRay(camera.ViewportSize.X/2, camera.ViewportSize.Y/2)
  target = ray.Origin + ray.Direction * Config.Range
 else
  -- Claude fix (user: the beam went sideways when a brainrot was close): aim along the cursor's ray, far
  -- away, instead of at the exact point under the cursor. A brainrot right next to you put that point
  -- beside or behind the gun's tip and bent the beam; the beam pierces, so close brainrots still get hit.
  local ray = mouse and mouse.UnitRay
  target = ray and (ray.Origin + ray.Direction * Config.Range)
 end
 if target then
  nextShot = os.clock() + 1/Config.FireRate
  remote:FireServer("Fire", target)
 else
  remote:FireServer("CancelCharge")
 end
end

local focusConnection = UIS.WindowFocusReleased:Connect(function()
 if equipped then cancelCharge() end
end)
remote.OnClientEvent:Connect(function(action, _, _, hit)
 if action == "Shot" and equipped and hit then hitUntil = os.clock() + .15 end
end)

tool.Equipped:Connect(function(toolMouse)
 if equipped then cleanup() end
 equipped, mouse = true, toolMouse
 previousCursor = UIS.MouseIconEnabled
 UIS.MouseIconEnabled = false
 gui = Instance.new("ScreenGui")
 gui.Name = "WeaponCrosshair"
 gui.ResetOnSpawn = false
 gui.IgnoreGuiInset = true
 gui.DisplayOrder = 15
 gui.Parent = player:WaitForChild("PlayerGui")
 crosshair = Instance.new("TextLabel")
 crosshair.AnchorPoint = Vector2.new(.5,.5)
 crosshair.Size = UDim2.fromOffset(24,24)
 crosshair.BackgroundTransparency = 1
 crosshair.Text = "+"
 crosshair.Font = Enum.Font.GothamBold
 crosshair.TextSize = 24
 crosshair.TextStrokeTransparency = .3
 crosshair.Parent = gui
 chargeLabel = crosshair:Clone()
 chargeLabel.Name = "Charge"
 chargeLabel.Size = UDim2.fromOffset(110,28)
 chargeLabel.TextSize = 18
 chargeLabel.TextColor3 = Color3.fromRGB(110,225,255)
 chargeLabel.Parent = gui
 renderConnection = RunService.RenderStepped:Connect(function()
  local position = centerAim() and workspace.CurrentCamera.ViewportSize/2 or UIS:GetMouseLocation()
  crosshair.Position = UDim2.fromOffset(position.X,position.Y)
  crosshair.TextColor3 = os.clock() < hitUntil and Color3.fromRGB(255,100,91) or Color3.new(1,1,1)
  chargeLabel.Position = UDim2.fromOffset(position.X,position.Y+30)
  chargeLabel.Visible = held
  local ratio = math.clamp((os.clock()-chargeStart)/Config.ChargeTime,0,1)
  chargeLabel.Text = ratio == 1 and "FULL CHARGE" or string.format("%d%%",math.floor(ratio*100))
 end)
 CAS:BindAction(actionName,reloadAction,true,Enum.KeyCode.R,Enum.KeyCode.ButtonX)
 CAS:SetTitle(actionName,"Reload")
 CAS:SetPosition(actionName,UDim2.new(1,-110,1,-230))
end)
tool.Activated:Connect(startFire)
tool.Deactivated:Connect(releaseFire)
tool.Unequipped:Connect(cleanup)
tool.Destroying:Connect(function()
 cleanup()
 focusConnection:Disconnect()
end)
