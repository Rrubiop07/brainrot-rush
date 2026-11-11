--!strict
-- Weapon controller: gun feel on the client (Jumpstart Guide, sections 4 and 10).
-- Muzzle flash, tracer, sound and hit marker happen on the same frame as the input; the server
-- is told what happened and decides damage. Ammo is predicted locally and corrected by AmmoSync.
-- Desktop aims at the mouse; touch and gamepad aim at the screen centre.
-- Only tools whose WeaponId is in Shared/Config/Weapons are handled here.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared:WaitForChild("Config"):WaitForChild("Weapons"))
local Combat = require(Shared.Config:WaitForChild("Combat"))
local Net = require(Shared:WaitForChild("Net"))

local Client = script.Parent.Parent
local Sound = require(Client:WaitForChild("Fx"):WaitForChild("Sound"))
local Tracer = require(Client.Fx:WaitForChild("Tracer"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))

type WeaponConfig = Weapons.WeaponConfig
type InputMode = "Mouse" | "Touch" | "Gamepad"

local SHOULDER_OFFSET = Vector3.new(1.6, 0.6, 0)
local ASSIST_RANGE = 80
local RECOIL_RECOVER_SECONDS = 0.12
local TOUCH_AIM_SENSITIVITY = 0.0065 -- radians per pixel of FIRE drag
local MAX_PITCH = math.rad(80)

local player = Players.LocalPlayer
local rng = Random.new()
local IS_STUDIO = RunService:IsStudio()

local Weapon = {}

local fireRemote: RemoteEvent
local reloadRemote: RemoteEvent

local equipped: { tool: Tool, config: WeaponConfig, muzzle: Attachment?, flash: ParticleEmitter? }? = nil
local ammo = 0
local reloadingUntil = 0
local nextShot = 0
local triggerHeld = false
local inputMode: InputMode = "Mouse"
local recoilPending = 0 -- radians of pitch still to recover
local recoilRate = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function detectInputMode(lastType: Enum.UserInputType?): InputMode
	local t = lastType or UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(t.Name, "Gamepad") then
		return "Gamepad"
	elseif t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse") then
		return "Mouse"
	end
	return if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Touch" else "Mouse"
end

local function character(): Model?
	return player.Character
end

local function humanoid(): Humanoid?
	local c = character()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function isReloading(): boolean
	return os.clock() < reloadingUntil
end

local reloadStarted = 0

local function refreshAmmo()
	if equipped then
		local reloading = isReloading()
		local progress = if reloading then (os.clock() - reloadStarted) / equipped.config.reloadTime else 0
		CombatHud.setAmmo(ammo, equipped.config.magazine, reloading, progress)
	end
end

local function aimRay(): Ray
	local camera = Workspace.CurrentCamera
	if inputMode == "Mouse" then
		local m = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(m.X, m.Y)
	end
	local vp = camera.ViewportSize
	return camera:ViewportPointToRay(vp.X / 2, vp.Y / 2)
end

local function applySpread(direction: Vector3, spreadDeg: number): Vector3
	if spreadDeg <= 0 then
		return direction
	end
	local angle = math.rad(spreadDeg) * math.sqrt(rng:NextNumber())
	local roll = rng:NextNumber() * math.pi * 2
	local basis = CFrame.lookAt(Vector3.zero, direction)
	return (basis * CFrame.Angles(0, 0, roll) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function aliveTarget(instance: Instance?): (Model?, number?)
	local node = instance
	while node ~= nil and node ~= Workspace do
		if node:IsA("Model") and node:GetAttribute("TargetId") ~= nil then
			local health = tonumber(node:GetAttribute("Health")) or 0
			if health <= 0 then
				return nil, nil
			end
			return node, tonumber(node:GetAttribute("TargetId"))
		end
		node = node.Parent
	end
	return nil, nil
end

-- Touch only: bend the shot up to 2.5 deg toward the nearest live head within 80 studs.
local function aimAssist(origin: Vector3, direction: Vector3): Vector3
	local best: Vector3? = nil
	local bestAngle = Combat.TouchAimAssistDeg
	for _, model in CollectionService:GetTagged("Damageable") do
		if model:IsA("Model") and (tonumber(model:GetAttribute("Health")) or 0) > 0 then
			local head = model:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				local toHead = head.Position - origin
				if toHead.Magnitude <= ASSIST_RANGE then
					local angle = math.deg(math.acos(math.clamp(direction:Dot(toHead.Unit), -1, 1)))
					if angle < bestAngle then
						best, bestAngle = toHead.Unit, angle
					end
				end
			end
		end
	end
	return best or direction
end

local function rotateCamera(yaw: number, pitch: number)
	local camera = Workspace.CurrentCamera
	local cf = camera.CFrame
	local currentPitch = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
	local targetPitch = math.clamp(currentPitch + pitch, -MAX_PITCH, MAX_PITCH)
	local rotated = CFrame.fromAxisAngle(Vector3.yAxis, yaw) * cf.Rotation
	rotated = CFrame.fromAxisAngle(rotated.RightVector, targetPitch - currentPitch) * rotated
	camera.CFrame = CFrame.new(cf.Position) * rotated
end

------------------------------------------------------------------------------------------------
-- Reload / fire
------------------------------------------------------------------------------------------------

local function startReload()
	local e = equipped
	if e == nil or isReloading() or ammo >= e.config.magazine then
		return
	end
	reloadStarted = os.clock()
	reloadingUntil = reloadStarted + e.config.reloadTime
	Sound.play(e.config.sounds.reload)
	reloadRemote:FireServer(e.config.id)
	refreshAmmo()
	local tool = e.tool
	task.delay(e.config.reloadTime, function()
		if equipped and equipped.tool == tool then
			ammo = equipped.config.magazine
			refreshAmmo()
		end
	end)
end

local function fireOnce()
	local e = equipped
	local c = character()
	local h = humanoid()
	if e == nil or c == nil or h == nil or h.Health <= 0 then
		return
	end
	local now = os.clock()
	if now < nextShot or isReloading() then
		return
	end
	local config = e.config
	if ammo <= 0 then
		Sound.play(config.sounds.empty)
		nextShot = now + 0.25
		startReload()
		return
	end
	nextShot = now + 60 / config.rpm
	ammo -= 1

	local muzzle = e.muzzle
	local origin = if muzzle then muzzle.WorldPosition else (c:GetPivot().Position + Vector3.new(0, 1.5, 0))
	rayParams.FilterDescendantsInstances = { c, Sound.fxFolder() }

	-- Where the player is aiming: the first thing under the crosshair.
	local ray = aimRay()
	local aimHit = Workspace:Raycast(ray.Origin, ray.Direction * (config.maxRange + 60), rayParams)
	local aimPoint = if aimHit then aimHit.Position else ray.Origin + ray.Direction * config.maxRange
	local direction = aimPoint - origin
	direction = if direction.Magnitude > 0.01 then direction.Unit else ray.Direction
	if inputMode == "Touch" then
		direction = aimAssist(origin, direction)
	end
	direction = applySpread(direction, config.spreadDeg)

	-- The actual bullet, from the muzzle.
	local result = Workspace:Raycast(origin, direction * config.maxRange, rayParams)
	local endPos = if result then result.Position else origin + direction * config.maxRange
	local _, targetId = aliveTarget(if result then result.Instance else nil)
	local isHead = targetId ~= nil and result ~= nil and result.Instance.Name == "Head"

	-- Feedback, same frame.
	if e.flash then
		e.flash:Emit(2)
	end
	Tracer.show(origin, endPos)
	Sound.play(config.sounds.fire, 0.95 + rng:NextNumber() * 0.1)
	if targetId ~= nil then
		CombatHud.hitMarker(if isHead then "head" else "body")
		Sound.play("HitMarker", if isHead then 1.45 else 1)
	end
	if not GuiService.ReducedMotionEnabled then
		local kick = math.rad(config.recoilDeg * (if inputMode == "Touch" then 0.5 else 1))
		rotateCamera(0, kick)
		recoilPending += kick
		recoilRate = recoilPending / RECOIL_RECOVER_SECONDS
	end

	if IS_STUDIO then
		player:SetAttribute("Dbg_LastShot", `mode={inputMode} aim={if aimHit then aimHit.Instance.Name else "nil"} hit={if result then result.Instance:GetFullName() else "nil"} target={targetId} head={isHead}`)
	end
	fireRemote:FireServer(config.id, origin, direction, targetId, if targetId then endPos else nil, if targetId then isHead else nil)

	refreshAmmo()
	if ammo <= 0 then
		task.delay(0.15, startReload)
	end
end

------------------------------------------------------------------------------------------------
-- Equip / camera
------------------------------------------------------------------------------------------------

-- Claude (Nov 2026): Shift Lock fix for the range guns. Roblox's Shift Lock adds its own sideways camera
-- offset, so on top of SHOULDER_OFFSET the camera ended up ~3.4 studs to the side. When Shift Lock is on we
-- leave the sideways part to Roblox. With a mouse, holding a range gun also locks the mouse to the centre
-- (like Shift Lock), so the camera follows the mouse and the crosshair stays centred.
local mouseLockController: any = nil
local mouseLockLookup = 0
local function robloxShiftLockOn(): boolean
	if mouseLockController == nil and os.clock() - mouseLockLookup > 1 then
		mouseLockLookup = os.clock()
		local ok, cameras = pcall(function()
			local module = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("PlayerModule")
			return module and (require(module :: any) :: any):GetCameras()
		end)
		mouseLockController = if ok and cameras then cameras.activeMouseLockController else nil
	end
	return mouseLockController ~= nil and mouseLockController:GetIsMouseLocked() == true
end

local function shoulderOffset(): Vector3
	return if robloxShiftLockOn() then Vector3.new(0, SHOULDER_OFFSET.Y, 0) else SHOULDER_OFFSET
end

local function setShoulderCamera(on: boolean)
	local h = humanoid()
	if h then
		h.CameraOffset = if on then shoulderOffset() else Vector3.zero
		h.AutoRotate = not on
	end
	UserInputService.MouseIconEnabled = not (on and inputMode == "Mouse")
	-- Claude: release our mouse lock when the gun is put away (Roblox's own Shift Lock keeps its lock).
	if not on and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter and not robloxShiftLockOn() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

local function onEquipped(tool: Tool)
	local id = tool:GetAttribute("WeaponId")
	local config = if type(id) == "string" then Weapons[id] else nil
	if config == nil then
		return -- not one of ours (e.g. the old round SMG)
	end
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	local flash = muzzle and muzzle:FindFirstChild("Flash")
	equipped = {
		tool = tool,
		config = config,
		muzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil,
		flash = if flash and flash:IsA("ParticleEmitter") then flash else nil,
	}
	ammo = config.magazine
	reloadingUntil = 0
	inputMode = detectInputMode(nil)
	setShoulderCamera(true)
	CombatHud.setWeapon(config.displayName)
	CombatHud.setVisible(true, inputMode == "Touch")
	refreshAmmo()
end

local function onUnequipped(tool: Tool)
	if equipped and equipped.tool == tool then
		equipped = nil
		triggerHeld = false
		setShoulderCamera(false)
		CombatHud.setVisible(false, inputMode == "Touch")
	end
end

local function watchCharacter(c: Model)
	c.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			onEquipped(child)
		end
	end)
	c.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			onUnequipped(child)
		end
	end)
	for _, child in c:GetChildren() do
		if child:IsA("Tool") then
			onEquipped(child)
		end
	end
end

------------------------------------------------------------------------------------------------

function Weapon.Init()
	fireRemote = Net.get("Fire") :: RemoteEvent
	reloadRemote = Net.get("Reload") :: RemoteEvent
end

function Weapon.Start()
	local hitConfirm = Net.get("HitConfirm") :: RemoteEvent
	local ammoSync = Net.get("AmmoSync") :: RemoteEvent
	local shotFx = Net.get("ShotFx") :: UnreliableRemoteEvent

	hitConfirm.OnClientEvent:Connect(function(_targetId: number, _damage: number, _isHead: boolean, killed: boolean)
		if killed then
			CombatHud.hitMarker("kill")
			Sound.play("KillPop")
		end
	end)

	ammoSync.OnClientEvent:Connect(function(weaponId: string, serverAmmo: number, reloading: boolean)
		if equipped and equipped.config.id == weaponId then
			ammo = serverAmmo
			if not reloading and isReloading() then
				reloadingUntil = 0
			end
			refreshAmmo()
		end
	end)

	shotFx.OnClientEvent:Connect(function(_shooter: number, weaponId: string, origin: Vector3, endPos: Vector3)
		if typeof(origin) ~= "Vector3" or typeof(endPos) ~= "Vector3" then
			return
		end
		Tracer.show(origin, endPos, Color3.fromRGB(255, 240, 200), 0.05)
		local config = Weapons[weaponId]
		if config then
			Sound.playAt(config.sounds.fire, origin, 0.5)
		end
	end)

	UserInputService.LastInputTypeChanged:Connect(function(t)
		local mode = detectInputMode(t)
		if mode ~= inputMode then
			inputMode = mode
			if equipped then
				setShoulderCamera(true)
				CombatHud.setVisible(true, inputMode == "Touch")
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or equipped == nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			triggerHeld = true
			fireOnce()
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
			startReload()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			triggerHeld = false
		end
	end)

	CombatHud.FirePressed:Connect(function()
		triggerHeld = true
		fireOnce()
	end)
	CombatHud.FireReleased:Connect(function()
		triggerHeld = false
	end)
	CombatHud.ReloadPressed:Connect(startReload)
	CombatHud.FireDrag:Connect(function(delta: Vector2)
		rotateCamera(-delta.X * TOUCH_AIM_SENSITIVITY, -delta.Y * TOUCH_AIM_SENSITIVITY)
	end)

	RunService:BindToRenderStep("BR_Weapon", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local e = equipped
		if e == nil then
			return
		end
		-- Full-auto guns keep firing while the trigger is held; semi-auto needs a new press.
		if triggerHeld and e.config.automatic then
			fireOnce()
		end
		-- Recoil recovers over ~0.12 s.
		if recoilPending > 0 then
			local step = math.min(recoilPending, recoilRate * dt)
			recoilPending -= step
			rotateCamera(0, -step)
		end
		-- Claude: shift-lock style aiming with a mouse, and no doubled offset if Roblox Shift Lock is also on.
		if inputMode == "Mouse" then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
		local h = humanoid()
		if h then
			local wanted = shoulderOffset()
			if h.CameraOffset ~= wanted then
				h.CameraOffset = wanted
			end
		end
		-- Face where the camera looks so shots leave toward the crosshair.
		local c = character()
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local look = Workspace.CurrentCamera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.01 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
		end
		CombatHud.setCrosshairPosition(if inputMode == "Mouse" then UserInputService:GetMouseLocation() else nil)
		if isReloading() then
			refreshAmmo()
		end
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return Weapon
