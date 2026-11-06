local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local remote = RS:WaitForChild("StudioUvanitoTest")
local gui = Instance.new("ScreenGui")
gui.Name = "StudioUvanitoTestUI"; gui.ResetOnSpawn = false
local function button(text,y,color)
 local b = Instance.new("TextButton")
 b.Size = UDim2.fromOffset(155,34); b.Position = UDim2.new(1,-167,0,y)
 b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1,1,1)
 b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.Text = text
 local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0,7); corner.Parent = b
 b.Parent = gui; return b
end
local spawn = button("Test Uvanito",115,Color3.fromRGB(100,45,130))
local stop = button("End Test",153,Color3.fromRGB(65,65,70))
local function refresh()
 local active = RS:GetAttribute("StudioUvanitoTesting") == true
 spawn.Text = active and "Respawn Uvanito" or "Test Uvanito"
 stop.Visible = active
end
spawn.Activated:Connect(function() remote:FireServer("Spawn") end)
stop.Activated:Connect(function() remote:FireServer("End") end)
RS:GetAttributeChangedSignal("StudioUvanitoTesting"):Connect(refresh)
refresh(); gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
