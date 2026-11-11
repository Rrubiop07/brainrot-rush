-- Lobby boundary safety net, added by Claude (Nov 2026).
-- The invisible walls in StationLobby.15_LobbyBoundary keep players inside the lobby. If anyone still ends up
-- outside them (flung, glitched through, or fell below the map) while in the lobby, they are put back at
-- LobbySpawn. Players in a match (InMatch) and anyone far from the lobby are never touched.
local Players = game:GetService("Players")

local CENTER = Vector3.new(-2600, 0, 0)
local MIN_X, MAX_X, MIN_Z, MAX_Z = -2790, -2410, -180, 180 -- same rectangle as the invisible walls
local MARGIN = 6
local LOBBY_RADIUS = 700 -- only check players actually around the lobby
local FLOOR_Y = -40

local function outside(position)
	return position.X < MIN_X - MARGIN or position.X > MAX_X + MARGIN
		or position.Z < MIN_Z - MARGIN or position.Z > MAX_Z + MARGIN
		or position.Y < FLOOR_Y
end

while true do
	task.wait(0.5)
	local spawn = workspace:FindFirstChild("LobbySpawn")
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and spawn and character:GetAttribute("InMatch") ~= true then
			local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
			if (flat - CENTER).Magnitude < LOBBY_RADIUS and outside(root.Position) then
				character:PivotTo(spawn.CFrame * CFrame.new(0, 4, 0))
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end
