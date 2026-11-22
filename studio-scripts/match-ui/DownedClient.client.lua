-- Claude (Nov 17, Carlos's economy brief): the client side of knocked down / revive / team wipe (DownedService).
--   * keeps the Dead state off while in a match, so 0 health means DOWN, not dead (the server decides the rest)
--   * the Revive prompt: hidden on your own body, faster for a Medic (Quick Hands)
-- Claude (Nov 21 2026, Ronaldo's YOU'RE DOWN / TEAM WIPED pictures):
--   * a countdown ring over every downed player's head until they're out (green while a teammate revives them)
--   * KNOCKED (a teammate still standing): you sit up on the ground with your gun (the Roblox sit animation and a
--     lower hip height) and can keep shooting; the YOU'RE DOWN ticket: the seconds left between rail tracks,
--     "A teammate can revive you", REVIVE ME · 25 ROBUX and BACK TO LOBBY NOW
--   * RAGDOLL (the last one standing went down): your humanoid goes limp (Physics state) on the ragdoll joints the
--     server made, and a second later the TEAM WIPED ticket: the three friends, REVIVE TEAM · 100 ROBUX,
--     JUST ME · 25 ROBUX and BACK TO LOBBY NOW
--   The icons and the friends picture are cut from Ronaldo's pictures (Image assets; studio-scripts/match-ui/README).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Economy = require(Shared.Config.Economy)
local Products = require(Shared.Config.Products)
local Classes = require(Shared.Config.Classes)
local ClassGear = require(Shared.Logic.ClassGear)
local UI = script.Parent:WaitForChild("Client"):WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Ring = require(UI:WaitForChild("Ring"))
local TicketFrame = require(UI:WaitForChild("TicketFrame"))
local shop = Net.get("Shop")
local status = RS:WaitForChild("MatchStatus")

local rgb = Color3.fromRGB
local C = {
	Navy = rgb(20, 33, 61),
	Teal = rgb(30, 94, 102),
	TealLine = rgb(46, 125, 132),
	Cream = rgb(253, 243, 220),
	Orange = rgb(201, 112, 20),
	Green = rgb(44, 168, 74),
	GreenDark = rgb(22, 110, 46),
	White = rgb(255, 255, 255),
	Coral = rgb(235, 90, 70),
	Lime = rgb(46, 190, 90),
}
local IMG = {
	train = "rbxassetid://114343157096536",
	track = "rbxassetid://90218870231966",
	team = "rbxassetid://103765349117294",
}
local SIT_R15 = "rbxassetid://2506281703" -- Roblox's own sit animations (free for every game)
local SIT_R6 = "rbxassetid://178130996"

local function now()
	return workspace:GetServerTimeNow()
end
local function ask(action, arg)
	local ok, r = pcall(function()
		return shop:InvokeServer(action, arg)
	end)
	return if ok and type(r) == "table" then r else { ok = false, reason = "error" }
end
local function notice(message, kind)
	local h = player.PlayerGui:FindFirstChild("EconomyHUD")
	local fn = h and h:FindFirstChild("ShowNotice")
	if fn then
		task.spawn(function()
			pcall(function()
				fn:Invoke(message, kind)
			end)
		end)
	end
end
local REASONS = { notSetUp = "ROBUX ITEMS AREN'T SET UP YET", notNow = "TOO LATE FOR THAT ONE", none = "NO SAVED REVIVE LEFT" }

---------------------------------------------------------------------------------------------------
-- Dead state off while in a match

local function guard(character)
	local h = character:WaitForChild("Humanoid", 10)
	if not h then
		return
	end
	local function apply()
		h:SetStateEnabled(Enum.HumanoidStateType.Dead, character:GetAttribute("InMatch") ~= true)
	end
	character:GetAttributeChangedSignal("InMatch"):Connect(apply)
	apply()
end
player.CharacterAdded:Connect(guard)
if player.Character then
	task.spawn(guard, player.Character)
end

---------------------------------------------------------------------------------------------------
-- Revive prompts: not on your own body, not while you're down, shorter hold for a Medic

local function mySpeed()
	if player:GetAttribute("MatchClass") ~= "Medic" then
		return 1
	end
	local item = Classes.Items.QuickRevive
	local stats = ClassGear.stats(item, player:GetAttribute("Gear_QuickRevive") or 1)
	return math.max(1, stats.ReviveSpeed or 1)
end
local function tunePrompt(prompt)
	if prompt.Name ~= "RevivePrompt" then
		return
	end
	local owner = prompt:FindFirstAncestorOfClass("Model")
	local mine = owner ~= nil and owner == player.Character
	local meDown = player.Character ~= nil and player.Character:GetAttribute("Downed") == true
	prompt.Enabled = not mine and not meDown
	prompt.HoldDuration = Economy.Downed.ReviveHold / mySpeed()
	prompt.ActionText = if mySpeed() > 1 then "Revive (Medic)" else "Revive"
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("ProximityPrompt") then
		task.defer(tunePrompt, d)
	end
end)
ProximityPromptService.PromptShown:Connect(function(prompt)
	tunePrompt(prompt)
end)

---------------------------------------------------------------------------------------------------
-- Your own body: the knocked sitting pose, or the ragdoll

local pose = { track = nil, hip = nil, mode = nil }
local function setPose(mode)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or pose.mode == mode then
		return
	end
	-- undo the old one
	if pose.track then
		pose.track:Stop(0.2)
		pose.track = nil
	end
	if pose.hip then
		h.HipHeight = pose.hip
		pose.hip = nil
	end
	if pose.mode == "Ragdoll" then
		h:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	pose.mode = mode
	if mode == "Knocked" then
		local animator = h:FindFirstChildOfClass("Animator") or h:WaitForChild("Animator", 2)
		if animator then
			local anim = Instance.new("Animation")
			anim.AnimationId = if h.RigType == Enum.HumanoidRigType.R15 then SIT_R15 else SIT_R6
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				track.Priority = Enum.AnimationPriority.Action
				track.Looped = true
				track:Play(0.25)
				pose.track = track
			end
		end
		if h.RigType == Enum.HumanoidRigType.R15 then
			pose.hip = h.HipHeight
			h.HipHeight = math.max(0.2, h.HipHeight * 0.18) -- sit on the ground, not on an invisible chair
		end
	elseif mode == "Ragdoll" then
		h:ChangeState(Enum.HumanoidStateType.Physics)
	end
end

---------------------------------------------------------------------------------------------------
-- The screens: a ScreenGui of their own, scaled to fit like the results ticket

local gui = Instance.new("ScreenGui")
gui.Name = "DownedScreens"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 25
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the wipe shade stays behind the whole ticket
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end
local function stroke(o, color, t, mode)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = o
	return s
end
local function box(parent, name, x, y, w, h, color, transparency)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
local function label(parent, name, x, y, w, h, size, color, align)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(w, h)
	t.FontFace = Theme.Font
	t.TextSize = size
	t.TextColor3 = color
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Text = ""
	t.Parent = parent
	return t
end
local function image(parent, name, id, x, y, w, h)
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = id
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = UDim2.fromOffset(x, y)
	i.Size = UDim2.fromOffset(w, h)
	i.Parent = parent
	return i
end
local function button(parent, name, x, y, w, h, fill, edge, callback)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = fill
	b.BorderSizePixel = 0
	b.Parent = parent
	corner(b, 16)
	stroke(b, edge, 3.5)
	b.Activated:Connect(callback)
	return b
end

-- a ticket: teal frame, cream face, a thin teal line inside, notched sides, the train between two orange lines on top
local function ticket(name, w, h)
	local card = box(gui, name, 0, 0, w, h, C.Teal, 1)
	card.ZIndex = 5 -- above the wipe shade
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Visible = false
	local sc = Instance.new("UIScale")
	sc.Parent = card
	TicketFrame.new(card, w, h) -- Claude (ticket fix brief): see-through side notches, double border
	local face = box(card, "Face", 9, 9, w - 18, h - 18, C.Cream, 1)
	local fw = w - 18
	image(face, "Train", IMG.train, fw / 2 - 52, 20, 104, 78)
	box(face, "LineL", 52, 62, fw / 2 - 52 - 66, 6, C.Orange)
	box(face, "LineR", fw / 2 + 66, 62, fw / 2 - 52 - 66, 6, C.Orange)
	return card, face, sc, fw
end

local function giveUp()
	local r = ask("GiveUpDowned")
	if not r.ok then
		notice(REASONS[r.reason] or "COULDN'T DO THAT", "bad")
	end
end
local function lobbyButton(face, y, fw)
	local b = button(face, "BackToLobby", 30, y, fw - 60, 64, C.White, C.Navy, giveUp)
	image(b, "Train", IMG.train, 22, 6, 72, 52)
	local t = label(b, "Label", 96, 0, fw - 60 - 110, 64, 34, C.Navy)
	t.Text = "BACK TO LOBBY NOW"
	return b
end
local function selfRevive()
	if (player:GetAttribute("SelfReviveTokens") or 0) > 0 then
		local r = ask("UseSavedRevive", "self")
		if not r.ok then
			notice(REASONS[r.reason] or "COULDN'T DO THAT", "bad")
		end
	else
		local r = ask("Prompt", { key = "SelfRevive" })
		if not r.ok then
			notice(REASONS[r.reason] or "COULDN'T DO THAT", "bad")
		end
	end
end
local function teamRevive()
	if (player:GetAttribute("TeamReviveTokens") or 0) > 0 then
		local r = ask("UseSavedRevive", "team")
		if not r.ok then
			notice(REASONS[r.reason] or "COULDN'T DO THAT", "bad")
		end
	else
		local r = ask("Prompt", { key = "TeamRevive" })
		if not r.ok then
			notice(REASONS[r.reason] or "COULDN'T DO THAT", "bad")
		end
	end
end

-- YOU'RE DOWN (bottom middle, so a knocked player can still see to shoot)
local DW, DH = 560, 500
local downCard, downFace, downScale, dfw = ticket("YoureDown", DW, DH)
local downTitle = label(downFace, "Title", 10, 96, dfw - 20, 80, 76, C.Navy)
downTitle.Text = "YOU'RE DOWN"
image(downFace, "TrackL", IMG.track, 50, 196, 128, 56)
local trackR = image(downFace, "TrackR", IMG.track, dfw - 50 - 128, 196, 128, 56)
trackR.Rotation = 180
local timerBox = box(downFace, "Timer", dfw / 2 - 84, 184, 168, 80, C.Cream)
corner(timerBox, 20)
stroke(timerBox, C.Orange, 5)
local downCount = label(timerBox, "Seconds", 0, 0, 168, 80, 64, C.Navy)
local downSub = label(downFace, "Sub", 10, 272, dfw - 20, 40, 34, C.Navy)
local reviveMe = button(downFace, "ReviveMe", 30, 318, dfw - 60, 64, C.Green, C.GreenDark, selfRevive)
local reviveMeText = label(reviveMe, "Label", 0, 0, dfw - 60, 64, 38, C.White)
lobbyButton(downFace, 392, dfw)

-- TEAM WIPED (middle of the screen)
local WW, WH = 620, 700
local wipeShade = box(gui, "WipeShade", 0, 0, 0, 0, rgb(40, 10, 16), 1)
wipeShade.Size = UDim2.fromScale(1, 1)
wipeShade.Active = true
wipeShade.Visible = false
local wipeCard, wipeFace, wipeScale, wfw = ticket("TeamWiped", WW, WH)
local wipeTitle = label(wipeFace, "Title", 10, 96, wfw - 20, 86, 84, C.Navy)
wipeTitle.Text = "TEAM WIPED"
image(wipeFace, "Team", IMG.team, wfw / 2 - 220, 188, 440, 196)
local reviveTeam = button(wipeFace, "ReviveTeam", 30, 400, wfw - 60, 66, C.Green, C.GreenDark, teamRevive)
local reviveTeamText = label(reviveTeam, "Label", 0, 0, wfw - 60, 66, 40, C.White)
local justMe = button(wipeFace, "JustMe", 30, 478, wfw - 60, 62, C.White, C.Navy, selfRevive)
local justMeText = label(justMe, "Label", 0, 0, wfw - 60, 62, 38, C.Navy)
lobbyButton(wipeFace, 552, wfw)
local wipeCount = label(wipeFace, "Countdown", 10, 630, wfw - 20, 26, 22, C.Navy) -- its own row under the button

local function fit(card, w, h, bottom)
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1366, 768)
	local override = gui:GetAttribute("TestViewport") -- Studio QA: pretend to be a phone screen
	if typeof(override) == "Vector2" then
		vp = override
	end
	local inset = GuiService:GetGuiInset()
	local maxShare = if bottom then 0.62 else 0.92
	local s = math.clamp(math.min((vp.Y - inset.Y) * maxShare / h, (vp.X - 40) / w), 0.35, 1)
	return s
end

---------------------------------------------------------------------------------------------------
-- Countdown rings over downed players

local markers = {}
local function marker(character)
	local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	if not head then
		return nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "DownedRing"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(64, 64)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 250
	bb.LightInfluence = 0
	bb.Adornee = head
	bb.Parent = player.PlayerGui
	return { gui = bb, ring = Ring.new(bb, 64) }
end

---------------------------------------------------------------------------------------------------
-- Update loop

local function inMatch()
	local c = player.Character
	return c ~= nil and c:GetAttribute("InMatch") == true
end
local shownDown, shownWipe = false, false
local downSince, wipeSince = 0, 0
local function pop(card, sc, target)
	sc.Scale = target * 0.6
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
end

RunService.RenderStepped:Connect(function()
	local t = now()
	-- rings for every downed player (yours too)
	local seen = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and c:GetAttribute("Downed") == true and c:GetAttribute("Out") ~= true then -- (Nov 22: not spectators)
			seen[c] = true
			local mk = markers[c]
			if not mk then
				mk = marker(c)
				markers[c] = mk
			end
			if mk then
				local paused = c:GetAttribute("BleedPaused")
				local left = if paused then paused else math.max(0, (c:GetAttribute("BleedEndsAt") or t) - t)
				local start, dur = c:GetAttribute("ReviveStart"), c:GetAttribute("ReviveDuration")
				if start and dur then
					mk.ring:set(math.clamp((t - start) / dur, 0, 1), C.Lime, "+")
				else
					local frac = left / math.max(1, Economy.Downed.BleedOut)
					mk.ring:set(frac, if left <= 3 then C.Coral else rgb(255, 160, 40), tostring(math.ceil(left)))
				end
			end
		end
	end
	for c, mk in markers do
		if not seen[c] then
			mk.gui:Destroy()
			markers[c] = nil
		end
	end

	-- your own body
	local me = player.Character
	local downNow = me ~= nil and me:GetAttribute("Downed") == true and me:GetAttribute("Out") ~= true -- spectating: LobbyControls
	setPose(if downNow then me:GetAttribute("DownMode") else nil)

	-- YOU'RE DOWN: a second after you go down, while there's no team wipe
	local wipeOn = status:GetAttribute("TeamWipe") == true and inMatch()
	if downNow and not shownDown and downSince == 0 then
		downSince = os.clock()
	elseif not downNow then
		downSince = 0
	end
	local showDown = downNow and not wipeOn and downSince > 0 and os.clock() - downSince >= 1
	if showDown then
		local paused = me:GetAttribute("BleedPaused")
		local left = if paused then paused else math.max(0, (me:GetAttribute("BleedEndsAt") or t) - t)
		downCount.Text = tostring(math.ceil(left)) .. "s"
		local reviver = me:GetAttribute("ReviveBy")
		local who = reviver and Players:GetPlayerByUserId(reviver)
		downSub.Text = if reviver then (if who then who.DisplayName else "A teammate") .. " is reviving you!" else "A teammate can revive you"
		reviveMeText.Text = if (player:GetAttribute("SelfReviveTokens") or 0) > 0 then "REVIVE ME · SAVED REVIVE" else "REVIVE ME · " .. Products.SelfRevive.Robux .. " ROBUX"
		local s = fit(downCard, DW, DH, true)
		downCard.Position = UDim2.new(0.5, 0, 1, -(DH * s) / 2 - 16)
		if not shownDown then
			downCard.Visible = true
			pop(downCard, downScale, s)
		else
			downScale.Scale = s
		end
	elseif shownDown then
		downCard.Visible = false
	end
	shownDown = showDown

	-- TEAM WIPED: a second after the wipe starts (your ragdoll has fallen by then)
	if wipeOn and wipeSince == 0 then
		wipeSince = os.clock()
	elseif not wipeOn then
		wipeSince = 0
	end
	local showWipe = wipeOn and wipeSince > 0 and os.clock() - wipeSince >= 1
	if showWipe then
		local left = math.max(0, (status:GetAttribute("WipeEndsAt") or t) - t)
		wipeCount.Text = "The run ends in " .. math.ceil(left) .. "s unless someone revives"
		reviveTeamText.Text = if (player:GetAttribute("TeamReviveTokens") or 0) > 0 then "REVIVE TEAM · SAVED REVIVE" else "REVIVE TEAM · " .. Products.TeamRevive.Robux .. " ROBUX"
		justMeText.Text = if (player:GetAttribute("SelfReviveTokens") or 0) > 0 then "JUST ME · SAVED REVIVE" else "JUST ME · " .. Products.SelfRevive.Robux .. " ROBUX"
		justMe.Visible = downNow
		local s = fit(wipeCard, WW, WH, false)
		wipeCard.Position = UDim2.fromScale(0.5, 0.5)
		if not shownWipe then
			wipeShade.Visible = true
			wipeShade.BackgroundTransparency = 1
			TweenService:Create(wipeShade, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
			wipeCard.Visible = true
			pop(wipeCard, wipeScale, s)
		else
			wipeScale.Scale = s
		end
	elseif shownWipe then
		wipeCard.Visible = false
		wipeShade.Visible = false
	end
	shownWipe = showWipe
end)

player:GetAttributeChangedSignal("Downed"):Connect(function()
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "RevivePrompt" then
			tunePrompt(d)
		end
	end
end)
player.CharacterAdded:Connect(function()
	pose.track, pose.hip, pose.mode = nil, nil, nil
end)
