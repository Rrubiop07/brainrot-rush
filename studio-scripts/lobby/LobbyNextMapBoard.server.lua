-- Claude (Nov 21 2026, clock tower passage brief): fills the NEXT MAP board on the back of the clock tower.
-- Studio location: ServerScriptService.LobbyNextMapBoard (Script). The board is built by ServerStorage.LobbyPassage
-- (StationLobby.ClaudeLobbyFixes.Passage.NextMapBoard).
-- It follows the same live selection as the other lobby boards (ReplicatedStorage.LobbyBoardController):
-- workspace.ArenaFloor.MapModel. The name is the map's MapName attribute (or its name); the picture is its
-- LobbyDepartureImage (the departure board's artwork), falling back to LobbyMapImage, then to "MAP PREVIEW COMING SOON".
local selection = workspace:WaitForChild("ArenaFloor"):WaitForChild("MapModel")

local function content(value)
	if type(value) == "number" and value > 0 then
		return "rbxassetid://" .. string.format("%.0f", value)
	end
	if type(value) ~= "string" then
		return ""
	end
	if value:match("^%d+$") and tonumber(value) > 0 then
		return "rbxassetid://" .. value
	end
	if value:match("^rbxassetid://%d+$") then
		return value
	end
	return ""
end

local function face()
	local lobby = workspace:FindFirstChild("StationLobby")
	local fixes = lobby and lobby:FindFirstChild("ClaudeLobbyFixes")
	local passage = fixes and fixes:FindFirstChild("Passage")
	local board = passage and passage:FindFirstChild("NextMapBoard")
	local panel = board and board:FindFirstChild("Board panel")
	local gui = panel and panel:FindFirstChild("NextMapFace")
	return gui and gui:FindFirstChild("Root")
end

local function refresh()
	local root = face()
	if not root then
		return
	end
	local map = selection.Value
	local name = map and (map:GetAttribute("MapName") or map.Name) or "SELECTING MAP"
	local image = ""
	if map then
		image = content(map:GetAttribute("LobbyDepartureImage"))
		if image == "" then
			image = content(map:GetAttribute("LobbyMapImage"))
		end
	end
	root.MapName.Text = name
	root.Artwork.Image = image
	root.Artwork.Fallback.Visible = image == ""
	root:SetAttribute("SelectedMap", map and map.Name or "")
end

local watching = {}
local function selected()
	for _, c in watching do
		c:Disconnect()
	end
	table.clear(watching)
	local map = selection.Value
	if map then
		for _, attribute in { "MapName", "LobbyMapImage", "LobbyDepartureImage" } do
			table.insert(watching, map:GetAttributeChangedSignal(attribute):Connect(refresh))
		end
		table.insert(watching, map:GetPropertyChangedSignal("Name"):Connect(refresh))
	end
	refresh()
end

selection.Changed:Connect(selected)
selected()
-- the board may be rebuilt while the game runs (Studio): pick it up again
while task.wait(5) do
	local root = face()
	if root and root:GetAttribute("SelectedMap") ~= (selection.Value and selection.Value.Name or "") then
		refresh()
	end
end
