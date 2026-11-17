local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Config = require(RS.WeaponConfigs.Zapotron)
local Service = {}
local attached = setmetatable({}, {__mode = "k"})

-- Claude (Nov 2026, user request): the claws at the front spin. Their WeldConstraints become Welds tagged
-- ZapClaw so ZapotronPresentation can turn them around the barrel on every client.
local CLAW_PARTS = { Mount = true, Arm1 = true, Arm2 = true, Joint = true, GlowPad = true }
function Service.PrepareClaws(tool)
 local handle = tool:FindFirstChild("Handle")
 if not handle then return end
 for _, part in tool:GetDescendants() do
  if part:IsA("BasePart") and CLAW_PARTS[part.Name] then
   local constraint = part:FindFirstChildOfClass("WeldConstraint")
   if constraint and constraint.Part0 == handle then
    local weld = Instance.new("Weld")
    weld.Name = "ClawWeld"
    weld.Part0 = handle
    weld.Part1 = part
    weld.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
    weld:SetAttribute("ZapClaw", true)
    weld:SetAttribute("BaseC0", weld.C0)
    weld.Parent = part
    constraint:Destroy()
   end
  end
 end
end

local function valid(tool, player)
 local character = player and player.Character
 local humanoid = character and character:FindFirstChildOfClass("Humanoid")
 local status = RS:FindFirstChild("MatchStatus")
 if player and player.Parent == Players and tool.Parent == character
  and humanoid and humanoid.Health > 0 and character:GetAttribute("InMatch") == true
  and status and status:GetAttribute("Phase") == "Wave" then
  return character, character:FindFirstChild("Head")
 end
end

local function finite(value)
 return typeof(value) == "Vector3" and value.X == value.X and value.Y == value.Y and value.Z == value.Z
  and math.abs(value.X) < 1e7 and math.abs(value.Y) < 1e7 and math.abs(value.Z) < 1e7
end

local function enemyAt(part)
 local folder = workspace:FindFirstChild("ActiveEnemies")
 local node = part
 while node and node.Parent ~= folder do node = node.Parent end
 return node and node:IsA("Model") and node or nil
end

local function structureAt(part)
 local node = part
 while node and node ~= workspace do
  if node:GetAttribute("Destructible") == true and typeof(node:GetAttribute("StructureHealth")) == "number" then return node end
  node = node.Parent
 end
end

-- Claude: where the beam comes out of the far side of a wall part
local function exitPoint(part, entry, direction)
 if not part:IsA("BasePart") or part:IsA("Terrain") then return nil end
 local reach = part.Size.Magnitude + 1
 local params = RaycastParams.new()
 params.FilterType = Enum.RaycastFilterType.Include
 params.FilterDescendantsInstances = {part}
 return workspace:Raycast(entry + direction * reach, -direction * reach, params)
end

function Service.Attach(tool)
 if attached[tool] then return end
 attached[tool] = true
 Service.PrepareClaws(tool)
 local remote = tool:WaitForChild("SMGAction")
 local muzzle = tool.Handle:WaitForChild("Muzzle")
 local ammo, chargingAt, chargeOwner = Config.MagazineSize, nil, nil
 local reloading, lastShot, generation = false, -math.huge, 0
 local connections = {}
 tool:SetAttribute("Ammo", ammo)
 tool:SetAttribute("Reloading", false)

 local function cancel()
  chargingAt, chargeOwner = nil, nil
  tool:SetAttribute("Charging", false)
  tool:SetAttribute("ChargeStartedAt", nil)
 end

 local function reload(player)
  if not valid(tool, player) or reloading or ammo == Config.MagazineSize then return end
  cancel()
  reloading = true
  generation += 1
  local token = generation
  tool:SetAttribute("Reloading", true)
  local sound = tool.Handle:FindFirstChild("ReloadSound")
  if sound then sound:Play() end
  task.delay(Config.ReloadTime, function()
   if token ~= generation or not tool.Parent then return end
   reloading = false
   if valid(tool, player) then ammo = Config.MagazineSize end
   tool:SetAttribute("Ammo", ammo)
   tool:SetAttribute("Reloading", false)
  end)
 end

 local function fire(player, aim)
  local started = chargingAt
  if not started or chargeOwner ~= player then return end
  local ratio = math.clamp((workspace:GetServerTimeNow() - started) / Config.ChargeTime, 0, 1)
  cancel()
  local character, head = valid(tool, player)
  if not character or not head or reloading or ammo <= 0 or not finite(aim) then return end
  if os.clock() - lastShot < 1 / Config.FireRate then return end
  local origin = muzzle.WorldPosition
  if (origin - head.Position).Magnitude > 8 or (aim - origin).Magnitude < .01 then return end
  lastShot = os.clock()
  ammo -= 1
  tool:SetAttribute("Ammo", ammo)
  local direction = (aim - origin).Unit
  local excluded = {character}
  local params = RaycastParams.new()
  params.FilterDescendantsInstances = excluded
  params.IgnoreWater = true
  local result = workspace:Raycast(head.Position, origin - head.Position, params)
  local endpoint = origin + direction * Config.Range
  local hitEnemy = false
  local damage = Config.Damage + (Config.MaxDamage - Config.Damage) * ratio
  if ratio < .075 then damage = Config.Damage end
  local pierces = true -- Claude (user request): the beam always goes through every enemy and through buildings
  local holes, walls = {}, 0
  for _ = 1, 64 do
   result = result or workspace:Raycast(origin, direction * Config.Range, params)
   if not result then break end
   endpoint = result.Position
   local enemy = enemyAt(result.Instance)
   local humanoid = enemy and enemy:FindFirstChildOfClass("Humanoid")
   if enemy and humanoid and enemy:GetAttribute("RoundId") == character:GetAttribute("RoundId")
    and enemy:GetAttribute("Spawning") ~= true then
    if humanoid.Health > 0 then
     local name = result.Instance.Name:lower()
     local headshot = result.Instance:GetAttribute("Headshot") == true or name == "head" or name == "cowhead"
     enemy:SetAttribute("LastDamagedBy", player.UserId)
     enemy:SetAttribute("LastDamageTime", workspace:GetServerTimeNow())
     humanoid:TakeDamage(damage * (headshot and Config.HeadshotMultiplier or 1))
     hitEnemy = true
    end
    if not pierces then break end
    table.insert(excluded, enemy)
    params.FilterDescendantsInstances = excluded
    endpoint = origin + direction * Config.Range
    result = nil
   else
    local part = result.Instance
    local structure = structureAt(part)
    if structure then
     local health = math.max(0, structure:GetAttribute("StructureHealth") - Config.StructureDamage)
     structure:SetAttribute("StructureHealth", health)
     if health == 0 then structure:Destroy() end
    end
    -- Claude: keep going through the wall, marking a hole where the beam goes in and where it comes out
    -- (visual only, drawn by ZapotronPresentation; the map is not changed)
    walls += 1
    local model = part:FindFirstAncestorOfClass("Model")
    local isCharacter = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
    if part.Parent and not isCharacter and (part:IsA("Terrain") or part.Transparency < 1) and #holes < 24 then
     table.insert(holes, {result.Position, result.Normal, part.Color})
     local out = exitPoint(part, result.Position, direction)
     if out then table.insert(holes, {out.Position, out.Normal, part.Color}) end
    end
    if walls >= 40 then break end
    table.insert(excluded, part)
    params.FilterDescendantsInstances = excluded
    endpoint = origin + direction * Config.Range
    result = nil
   end
  end
  RS.ZapotronEffects:FireAllClients(tool, origin, endpoint, ratio, holes)
  remote:FireClient(player, "Shot", origin, endpoint, hitEnemy)
  local sound = tool.Handle.FireSound:Clone()
  sound.Name = "ShotPlayback"
  sound.Parent = tool.Handle
  sound:Play()
  Debris:AddItem(sound, 5)
  if ammo == 0 then reload(player) end
 end

 table.insert(connections, remote.OnServerEvent:Connect(function(player, action, aim)
  if action == "BeginCharge" then
   if chargingAt or reloading or not valid(tool, player) or os.clock() - lastShot < 1 / Config.FireRate then return end
   if ammo <= 0 then reload(player); return end
   chargeOwner = player
   chargingAt = workspace:GetServerTimeNow()
   tool:SetAttribute("ChargeStartedAt", chargingAt)
   tool:SetAttribute("Charging", true)
  elseif action == "Fire" then fire(player, aim)
  elseif action == "CancelCharge" and player == chargeOwner then cancel()
  elseif action == "Reload" then reload(player) end
 end))
 local function reset()
  cancel()
  generation += 1
  reloading = false
  tool:SetAttribute("Reloading", false)
  local sound = tool.Handle:FindFirstChild("ReloadSound")
  if sound then sound:Stop() end
 end
 table.insert(connections, tool.Unequipped:Connect(reset))
 table.insert(connections, tool.AncestryChanged:Connect(function()
  if chargeOwner and tool.Parent ~= chargeOwner.Character then reset() end
 end))
 table.insert(connections, game:GetService("RunService").Heartbeat:Connect(function()
  if chargeOwner and not valid(tool, chargeOwner) then cancel() end
 end))
 tool.Destroying:Connect(function()
  for _, connection in connections do connection:Disconnect() end
  attached[tool] = nil
 end)
end
return Service
