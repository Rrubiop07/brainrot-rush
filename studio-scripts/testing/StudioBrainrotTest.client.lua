-- Studio test menu rebuilt by Claude (Nov 2026): "Test Brainrots" opens a list of every enemy.
-- Studio-only. Pairs with ServerScriptService.StudioBrainrotTest.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local RS = game:GetService("ReplicatedStorage")
local remote = RS:WaitForChild("StudioBrainrotTest")

local gui = Instance.new("ScreenGui")
gui.Name = "StudioBrainrotTestUI"
gui.ResetOnSpawn = false

local function style(b, color)
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = b
end

local function button(text, y, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(155, 34)
	b.Position = UDim2.new(1, -167, 0, y)
	b.Text = text
	style(b, color)
	b.Parent = gui
	return b
end

local open = button("Test Brainrots", 115, Color3.fromRGB(100, 45, 130))
local respawn = button("Respawn", 153, Color3.fromRGB(73, 104, 43))
local stop = button("End Test", 191, Color3.fromRGB(65, 65, 70))

-- Folder-style list that drops down to the left of the button.
local menu = Instance.new("Frame")
menu.Name = "BrainrotMenu"
menu.AnchorPoint = Vector2.new(1, 0)
menu.Position = UDim2.new(1, -175, 0, 115)
menu.Size = UDim2.fromOffset(190, 0)
menu.AutomaticSize = Enum.AutomaticSize.Y
menu.BackgroundColor3 = Color3.fromRGB(30, 26, 38)
menu.BackgroundTransparency = 0.1
menu.Visible = false
menu.Parent = gui
local menuCorner = Instance.new("UICorner")
menuCorner.CornerRadius = UDim.new(0, 8)
menuCorner.Parent = menu
local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 6)
padding.PaddingBottom = UDim.new(0, 6)
padding.PaddingLeft = UDim.new(0, 6)
padding.PaddingRight = UDim.new(0, 6)
padding.Parent = menu
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = menu

local function rebuildMenu()
	for _, child in menu:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local list = RS:GetAttribute("StudioBrainrotKinds") or ""
	local order = 0
	for entry in string.gmatch(list, "[^|]+") do
		local kind, display = string.match(entry, "^(.-)=(.*)$")
		if kind then
			order += 1
			local b = Instance.new("TextButton")
			b.Name = kind
			b.LayoutOrder = order
			b.Size = UDim2.new(1, 0, 0, 30)
			b.Text = "📁 " .. display
			b.TextXAlignment = Enum.TextXAlignment.Left
			style(b, Color3.fromRGB(70, 60, 90))
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.Parent = b
			b.Activated:Connect(function()
				menu.Visible = false
				remote:FireServer("Spawn", kind)
			end)
			b.Parent = menu
		end
	end
end

local function refresh()
	local active = RS:GetAttribute("StudioBrainrotTesting") == true
	local kind = RS:GetAttribute("StudioEnemyTestKind")
	respawn.Visible = active and kind ~= nil
	stop.Visible = active
end

open.Activated:Connect(function()
	menu.Visible = not menu.Visible
end)
respawn.Activated:Connect(function()
	local kind = RS:GetAttribute("StudioEnemyTestKind")
	if kind then
		remote:FireServer("Spawn", kind)
	end
end)
stop.Activated:Connect(function()
	menu.Visible = false
	remote:FireServer("End")
end)

RS:GetAttributeChangedSignal("StudioBrainrotKinds"):Connect(function()
	rebuildMenu()
	refresh()
end)
RS:GetAttributeChangedSignal("StudioBrainrotTesting"):Connect(refresh)
RS:GetAttributeChangedSignal("StudioEnemyTestKind"):Connect(refresh)
rebuildMenu()
refresh()
gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
