--!strict
-- CombatHud: crosshair, hit markers, ammo chip and (on touch) FIRE / RELOAD buttons.
-- Spec: Visual Reference pages 6-9 (project doc claude/visual-spec.md, "HUD").
--   Phone: FIRE 104 coral (target icon, drag = camera), RELOAD 56 gold with a reload fill,
--          ammo chip 122x44 on HUD shade above FIRE. FIRE sits up-left of the Roblox jump, 8 pt+ clear.
--   PC:    no touch buttons; ammo chip 250x64 bottom-right with an "R reload" hint.
--   Crosshair 80 box: idle ticks + dot; hit = white X 0.12 s; head = red X; kill = bigger red X.
-- Pure presentation: it emits input signals and the Weapon controller decides what happens.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Layout = require(UI:WaitForChild("Layout"))

export type MarkerKind = "body" | "head" | "kill"

local P = Theme.Palette

local CombatHud = {}

local firePressed = Instance.new("BindableEvent")
local fireReleased = Instance.new("BindableEvent")
local reloadPressed = Instance.new("BindableEvent")
local fireDrag = Instance.new("BindableEvent")
CombatHud.FirePressed = firePressed.Event
CombatHud.FireReleased = fireReleased.Event
CombatHud.ReloadPressed = reloadPressed.Event
CombatHud.FireDrag = fireDrag.Event -- (delta: Vector2) while FIRE is held on touch

local player = Players.LocalPlayer
local centerGui: ScreenGui -- crosshair layer: no insets, so its centre is the viewport centre
local hudGui: ScreenGui -- controls layer: inside the core UI safe area
local crosshair: Frame
local ticks: { Frame } = {}
local marker: Frame
local markerBars: { Frame } = {}

local chip: Frame
local chipName: TextLabel
local chipCount: TextLabel
local chipHint: TextLabel

local fireButton: TextButton
local fireLabel: TextLabel
local reloadButton: TextButton
local reloadLabel: TextLabel
local reloadFill: Frame

local visible = false
local touchMode = false
local isPhone = true
local lowTween: Tween? = nil
local weaponName = ""

-- Phone offsets from the bottom-right of the safe area (pt).
local FIRE_SIZE, SMALL_SIZE = 104, 56
local FIRE_RIGHT, FIRE_BOTTOM = 108, 96
local GAP = 8

------------------------------------------------------------------------------------------------

local function circle(parent: Instance, size: number, color: Color3, stroke: number?, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Circle"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	Theme.corner(f, UDim.new(0.5, 0))
	if stroke then
		Theme.inkBorder(f, stroke)
	end
	f.Parent = parent
	return f
end

local function bar(parent: Instance, size: UDim2, position: UDim2, rotation: number?, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = position
	f.Rotation = rotation or 0
	f.BackgroundColor3 = color or P.White
	f.BorderSizePixel = 0
	Theme.inkBorder(f, 1.5)
	Theme.corner(f, UDim.new(0.5, 0))
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, role: Theme.TextRole, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	Theme.styleText(t, role, true, color)
	t.Parent = parent
	return t
end

local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(80, 80)
	crosshair.BackgroundTransparency = 1
	crosshair.Parent = centerGui
	bar(crosshair, UDim2.fromOffset(5, 5), UDim2.fromScale(0.5, 0.5))
	for _, spec in { { 0.5, 0.33, 3, 9 }, { 0.5, 0.67, 3, 9 }, { 0.33, 0.5, 9, 3 }, { 0.67, 0.5, 9, 3 } } do
		table.insert(ticks, bar(crosshair, UDim2.fromOffset(spec[3], spec[4]), UDim2.fromScale(spec[1], spec[2])))
	end

	marker = Instance.new("Frame")
	marker.Name = "HitMarker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(44, 44)
	marker.BackgroundTransparency = 1
	marker.Visible = false
	marker.Parent = crosshair
	for _, spec in { { 0.2, 0.2, 45 }, { 0.8, 0.2, -45 }, { 0.2, 0.8, -45 }, { 0.8, 0.8, 45 } } do
		table.insert(markerBars, bar(marker, UDim2.fromOffset(14, 4), UDim2.fromScale(spec[1], spec[2]), spec[3]))
	end
end

local function roundButton(name: string, size: number, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Active = true
	Theme.corner(b, UDim.new(0.5, 0))
	Theme.inkBorder(b, Theme.InkStroke)
	b.Parent = hudGui
	return b
end

local function buildControls()
	-- Ammo chip: HUD shade, ink border, weapon name (micro, gold) over the count.
	chip = Instance.new("Frame")
	chip.Name = "AmmoChip"
	chip.AnchorPoint = Vector2.new(1, 1)
	chip.BackgroundColor3 = P.HudShade
	chip.BackgroundTransparency = Theme.HudShadeTransparency
	chip.BorderSizePixel = 0
	Theme.corner(chip, Theme.CornerHud)
	Theme.inkBorder(chip, 2)
	chip.Parent = hudGui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = chip
	chipName = label(chip, "Weapon", "Micro", P.Gold)
	chipName.TextXAlignment = Enum.TextXAlignment.Left
	chipName.Size = UDim2.new(1, 0, 0, 14)
	chipName.Position = UDim2.fromOffset(0, 4)
	chipCount = label(chip, "Count", "HudNumber")
	chipCount.TextXAlignment = Enum.TextXAlignment.Left
	chipCount.RichText = true
	chipCount.AnchorPoint = Vector2.new(0, 1)
	chipCount.Position = UDim2.new(0, 0, 1, -2)
	chipCount.Size = UDim2.new(1, 0, 0, 28)
	chipHint = label(chip, "Hint", "Micro", P.Cream)
	chipHint.TextXAlignment = Enum.TextXAlignment.Right
	chipHint.AnchorPoint = Vector2.new(1, 0)
	chipHint.Position = UDim2.new(1, 0, 0, 4)
	chipHint.Size = UDim2.new(0.6, 0, 0, 14)

	-- FIRE: coral, target icon + label.
	fireButton = roundButton("Fire", FIRE_SIZE, P.Coral)
	local icon = circle(fireButton, 34, P.White, 2, "TargetIcon")
	icon.Position = UDim2.new(0.5, 0, 0.42, 0)
	circle(icon, 20, P.Coral, 2).Position = UDim2.fromScale(0.5, 0.5)
	circle(icon, 7, P.White).Position = UDim2.fromScale(0.5, 0.5)
	fireLabel = label(fireButton, "Label", "Small")
	fireLabel.Text = "FIRE"
	fireLabel.AnchorPoint = Vector2.new(0.5, 0)
	fireLabel.Position = UDim2.new(0.5, 0, 0.66, 0)
	fireLabel.Size = UDim2.fromOffset(80, 18)

	-- RELOAD: gold, fill rises over the reload time (CanvasGroup clips it to the circle).
	reloadButton = roundButton("Reload", SMALL_SIZE, P.Gold)
	local clip = Instance.new("CanvasGroup")
	clip.Name = "FillClip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	Theme.corner(clip, UDim.new(0.5, 0))
	clip.Parent = reloadButton
	reloadFill = Instance.new("Frame")
	reloadFill.Name = "Fill"
	reloadFill.AnchorPoint = Vector2.new(0, 1)
	reloadFill.Position = UDim2.fromScale(0, 1)
	reloadFill.Size = UDim2.fromScale(1, 0)
	reloadFill.BackgroundColor3 = P.GoldDark
	reloadFill.BorderSizePixel = 0
	reloadFill.Parent = clip
	reloadLabel = label(reloadButton, "Label", "Micro")
	reloadLabel.Text = "RELOAD"
	reloadLabel.Size = UDim2.fromScale(1, 1)
	reloadLabel.ZIndex = 2

	-- FIRE input: press, drag to aim, release. Pressed = 2 pt down, 90% brightness.
	local dragInput: InputObject? = nil
	local lastPos: Vector3? = nil
	local function setPressed(pressed: boolean)
		fireButton.BackgroundColor3 = if pressed then P.CoralDark else P.Coral
		fireButton.Position = UDim2.new(1, -FIRE_RIGHT, 1, -FIRE_BOTTOM + (if pressed then 2 else 0))
	end
	fireButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragInput = input
			lastPos = input.Position
			setPressed(true)
			firePressed:Fire()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragInput ~= nil and input == dragInput and lastPos ~= nil then
			local delta = input.Position - lastPos
			lastPos = input.Position
			fireDrag:Fire(Vector2.new(delta.X, delta.Y))
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragInput ~= nil and input == dragInput then
			dragInput = nil
			lastPos = nil
			setPressed(false)
			fireReleased:Fire()
		end
	end)
	reloadButton.Activated:Connect(function()
		reloadPressed:Fire()
	end)
end

local function relayout()
	local snap = Layout.get()
	isPhone = snap.IsPhone
	local phoneish = touchMode
	-- Buttons never shrink (small-phone rule). RELOAD sits left of FIRE, lower in the thumb arc.
	fireButton.Position = UDim2.new(1, -FIRE_RIGHT, 1, -FIRE_BOTTOM)
	reloadButton.Position = UDim2.new(1, -(FIRE_RIGHT + FIRE_SIZE + GAP), 1, -(FIRE_BOTTOM - 8))
	reloadLabel.Text = if snap.Viewport.X < 700 then "RLD" else "RELOAD"
	if phoneish then
		chip.Size = UDim2.fromOffset(122, 44)
		chip.Position = UDim2.new(1, -(FIRE_RIGHT - 8), 1, -(FIRE_BOTTOM + FIRE_SIZE + GAP))
		chipHint.Text = ""
	else
		chip.Size = UDim2.fromOffset(250, 64)
		chip.Position = UDim2.new(1, -Theme.Space.PcMargin, 1, -Theme.Space.PcMargin)
		chipHint.Text = "R  reload"
	end
	chipCount.TextSize = Theme.textSize("HudNumber", phoneish)
	chipCount.Size = UDim2.new(1, 0, 0, chipCount.TextSize + 4)
	fireButton.Visible = visible and touchMode
	reloadButton.Visible = visible and touchMode
	chip.Visible = visible and player:GetAttribute("UnifiedHUD") ~= true
	crosshair.Visible = visible
	crosshair.Size = if isPhone then UDim2.fromOffset(80, 80) else UDim2.fromOffset(100, 100)
end

function CombatHud.Init()
	local playerGui = player:WaitForChild("PlayerGui")

	centerGui = Instance.new("ScreenGui")
	centerGui.Name = "CombatCrosshair"
	centerGui.IgnoreGuiInset = true
	centerGui.ScreenInsets = Enum.ScreenInsets.None
	centerGui.ResetOnSpawn = false
	centerGui.DisplayOrder = 4
	centerGui.Parent = playerGui

	hudGui = Instance.new("ScreenGui")
	hudGui.Name = "CombatHud"
	Layout.applySafeInsets(hudGui)
	hudGui.DisplayOrder = 5
	hudGui.Parent = playerGui

	buildCrosshair()
	buildControls()
	Layout.Changed:Connect(relayout)
	relayout()
end

function CombatHud.Start() end

function CombatHud.setVisible(isVisible: boolean, isTouch: boolean)
	visible = isVisible
	touchMode = isTouch
	relayout()
end

function CombatHud.setWeapon(displayName: string)
	weaponName = string.upper(displayName)
	chipName.Text = weaponName
end

-- Desktop aims at the mouse: the crosshair follows it. Touch/gamepad keep it centred.
function CombatHud.setCrosshairPosition(screenPos: Vector2?)
	if screenPos then
		crosshair.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
	else
		crosshair.Position = UDim2.fromScale(0.5, 0.5)
	end
end

-- progress in [0, 1] while reloading (drives the RELOAD fill).
function CombatHud.setAmmo(ammo: number, magazine: number, reloading: boolean, progress: number?)
	local small = Theme.textSize(if touchMode then "Caption" else "Small", touchMode)
	chipCount.Text = `{ammo}<font size="{small}"> / {magazine}</font>`
	chipName.Text = if reloading then "RELOADING" else weaponName
	reloadFill.Size = UDim2.fromScale(1, if reloading then math.clamp(progress or 0, 0, 1) else 0)

	local low = not reloading and ammo <= math.max(1, math.floor(magazine * 0.2))
	if low and lowTween == nil and not GuiService.ReducedMotionEnabled then
		chipCount.TextColor3 = P.White
		lowTween = TweenService:Create(chipCount, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextColor3 = P.Coral })
		;(lowTween :: Tween):Play()
	elseif low and GuiService.ReducedMotionEnabled then
		chipCount.TextColor3 = P.Coral
	elseif not low then
		if lowTween ~= nil then
			lowTween:Cancel()
			lowTween = nil
		end
		chipCount.TextColor3 = P.White
	end
end

local markerToken = 0
function CombatHud.hitMarker(kind: MarkerKind)
	markerToken += 1
	local token = markerToken
	local color = if kind == "body" then P.White else P.Coral
	local scale = if kind == "kill" then 1.5 else 1
	for _, b in markerBars do
		b.BackgroundColor3 = color
	end
	for _, t in ticks do
		t.Visible = false
	end
	marker.Size = UDim2.fromOffset(44 * scale, 44 * scale)
	marker.Visible = true
	task.delay(if kind == "kill" then 0.3 else 0.12, function()
		if markerToken == token then
			marker.Visible = false
			for _, t in ticks do
				t.Visible = true
			end
		end
	end)
end

return CombatHud
