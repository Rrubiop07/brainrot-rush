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

-- Claude: only real, still building pieces get holes: never brainrots (alive, dead or nested inside a
-- sub-model), players, ragdoll bits or anything that moves, and never round / mesh shapes.
local function isCreature(part)
 local node = part.Parent
 while node and node ~= workspace do
  if node.Name == "ActiveEnemies" or node:FindFirstChildOfClass("Humanoid")
   or node:GetAttribute("CharacterId") ~= nil or node:GetAttribute("CharacterName") ~= nil then
   return true
  end
  node = node.Parent
 end
 return false
end

-- Claude: snap a hole flat onto the face it hit and size it so it never hangs off the edge
local function holeOn(part, position, normal)
 if part:IsA("Terrain") then return nil end -- bumpy ground / hills tilt the hole, so buildings only
 if not part:IsA("BasePart") or not part.Anchored or part.Transparency >= 1 or isCreature(part) then return nil end
 local size = part.Size
 local maxDiameter
 if part:IsA("Part") and part.Shape == Enum.PartType.Block then
  local cf = part.CFrame
  local n = cf:VectorToObjectSpace(normal)
  local ax, ay, az = math.abs(n.X), math.abs(n.Y), math.abs(n.Z)
  local localNormal, faceA, faceB
  if ax >= ay and ax >= az then localNormal, faceA, faceB = Vector3.new(math.sign(n.X), 0, 0), size.Y, size.Z
  elseif ay >= az then localNormal, faceA, faceB = Vector3.new(0, math.sign(n.Y), 0), size.X, size.Z
  else localNormal, faceA, faceB = Vector3.new(0, 0, math.sign(n.Z)), size.X, size.Y end
  -- Claude fix (user: holes past a corner were floating): nudge the hole in from the edges so all of it,
  -- scorch ring included, stays on the face
  maxDiameter = math.min(3.6, math.min(faceA, faceB) * 0.9)
  local room = size * 0.5 - Vector3.one * (maxDiameter * 0.5)
  local p = cf:PointToObjectSpace(position)
  p = Vector3.new(math.clamp(p.X, -math.max(room.X, 0), math.max(room.X, 0)), math.clamp(p.Y, -math.max(room.Y, 0), math.max(room.Y, 0)), math.clamp(p.Z, -math.max(room.Z, 0), math.max(room.Z, 0)))
  p = p * (Vector3.one - localNormal:Abs()) + localNormal * (size * 0.5)
  position, normal = cf:PointToWorldSpace(p), cf:VectorToWorldSpace(localNormal)
 else
  return nil -- slopes, round pieces and meshes: no hole (it could not sit flat)
 end
 if maxDiameter < 0.6 then return nil end
 return {position, normal, part.Color, maxDiameter}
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
  -- Claude (user request): unlimited ammo, no reloading; the magazine stays full
  ammo = Config.MagazineSize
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
    if part.Parent and #holes < 24 then
     local entryHole = holeOn(part, result.Position, result.Normal)
     if entryHole then
      table.insert(holes, entryHole)
      local out = exitPoint(part, result.Position, direction)
      local exitHole = out and holeOn(part, out.Position, out.Normal)
      if exitHole then table.insert(holes, exitHole) end
     end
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
  -- Claude: no reload (unlimited ammo)
 end

 table.insert(connections, remote.OnServerEvent:Connect(function(player, action, aim)
  if action == "BeginCharge" then
   if chargingAt or reloading or not valid(tool, player) or os.clock() - lastShot < 1 / Config.FireRate then return end
   chargeOwner = player
   chargingAt = workspace:GetServerTimeNow()
   tool:SetAttribute("ChargeStartedAt", chargingAt)
   tool:SetAttribute("Charging", true)
  elseif action == "Fire" then fire(player, aim)
  elseif action == "CancelCharge" and player == chargeOwner then cancel()
  elseif action == "Reload" then return end -- Claude: unlimited ammo, nothing to reload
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
