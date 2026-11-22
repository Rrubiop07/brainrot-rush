--!strict
-- Claude (Nov 22 2026, train-station brief): is this server the lobby or a match?
-- A match server is a reserved server a departing train made (TeleportService:ReserveServer): it has a
-- PrivateServerId and no PrivateServerOwnerId. Every other server (public servers, Studio) is a lobby.
-- Studio: set the workspace attribute StudioServerRole = "Match" before Play to test a match server's start-up.
-- Studio location: ReplicatedStorage.Shared.Logic.ServerRole (ModuleScript), used by server and client scripts.
local RunService = game:GetService("RunService")

local ServerRole = {}

function ServerRole.get(): string
	-- a client can't read PrivateServerId: it reads what the server worked out (workspace attribute ServerRole)
	if not RunService:IsServer() then
		local role = workspace:GetAttribute("ServerRole")
		local t = os.clock()
		while role == nil and os.clock() - t < 5 do
			task.wait(0.1)
			role = workspace:GetAttribute("ServerRole")
		end
		return role or "Lobby"
	end
	local role = ServerRole.compute()
	workspace:SetAttribute("ServerRole", role)
	return role
end

function ServerRole.compute(): string
	if RunService:IsStudio() then
		local forced = workspace:GetAttribute("StudioServerRole")
		if forced == "Match" or forced == "Lobby" then
			return forced
		end
	end
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		return "Match"
	end
	return "Lobby"
end

function ServerRole.isMatch(): boolean
	return ServerRole.get() == "Match"
end

-- Studio can't teleport: a departing train plays its match right here (RoundManager's local match).
function ServerRole.localMatches(): boolean
	return RunService:IsStudio()
end

return ServerRole
