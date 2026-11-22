# Train station: lobby queue and match servers (Claude, Nov 22 2026)

Ronaldo's brief: the lobby is a persistent 50-player station; each departing train takes its passengers to their own
match server.

## Servers
- `ServerRole.lua` (ReplicatedStorage.Shared.Logic.ServerRole): a reserved server with no private-server owner is a
  **match**; everything else (public servers, Studio) is a **lobby**. The server publishes the answer as the workspace
  attribute `ServerRole` (clients can't read PrivateServerId). Studio: workspace attribute `StudioServerRole = "Match"`.
- Max players per server: 50 (already set on the place).

## Lobby
- `TrainQueue.lua` (Shared.Logic.TrainQueue): the queue rules as plain logic. 20 seats, a 30 s countdown from the
  first passenger, everyone off resets it, full = leave now, timer out = whoever is aboard leaves, `depart()` locks the
  list and opens the next queue. Tested with made-up players (15 checks).
- `LobbyTrainService.server.lua`: standing on the wooden deck (x -2554..-2534, z -48..27) = in the queue. Publishes
  `ReplicatedStorage.TrainStatus` (State, Count, Capacity, DepartsAt, TrainId) and the player attribute `OnTrain`.
  At departure: `Departing` on each passenger, `TrainDeparture` to every client, then `TeleportService:ReserveServer`
  + `TeleportAsync` with teleport data `{ kind = "BrainrotTrain", trainId, passengers = { userIds } }`. A failed
  transfer (or one that never happens within 45 s) releases the player back into the lobby.
  Studio can't teleport: the train's passengers play their match in the same server (`ServerStorage.StartLocalMatch`).
- `LobbyTrainClient.client.lua`: each client pulls a copy of the train out into the tunnel (accelerating, driving
  wheels turning, chimney smoke), hides the real one, and fades it back in as the next train. Passengers see an
  ALL ABOARD screen.
- `LobbyBoarding.lua` (ServerStorage.LobbyBoarding, `.Build()`): the yellow boarding line with white dashes across the
  platform entrance, a floor label, five warm hanging lanterns and a two-sided tracker over the entrance.
- `QueueTrackers.server.lua`: every SurfaceGui tagged `QueueTracker` hides its old map art / names and shows
  `PLATFORM 1 · TRAIN n`, `WAITING FOR PLAYERS · 0/20` or `BOARDING · 7/20`, and `DEPARTING IN 00:18`. Tagged: the
  courtyard MAP board, the clock-arch departure board, the NEXT MAP board, the ticket office timetable, the platform
  tracker. `StationLobbyDisplay` and `LobbyNextMapBoard` are disabled (attribute ClaudeDisabled).
- `BestWaveTags.server.lua`: "🏆 Best Wave n" over heads in the lobby.

## Match
- `RoundManager.server.lua` (full copy; the old one is ServerStorage.RoundManager_BeforeTrains): a match server waits
  up to 25 s for its train's passengers, picks Cappuccino's Moonlit Town or Tung Tung Sahur's Deserted Town at random
  for the whole match (ArenaFloor.MapModel), plays with only those players (a late passenger joins at the next wave),
  ends at once when nobody is standing (no Revive Team window), records Best Wave when a wave is CLEARED, shows the
  results and teleports everyone back to a public lobby (Roblox matchmaking picks one with room).
- DownedService (`../match-ui/DownedService.lua`): revive timer 30 s (Economy.Downed.BleedOut). When it runs out while a
  teammate stands, the player spectates (body hidden, character/player attribute `Out`) and returns at the next wave's
  spawns (`reviveAll`). BACK TO LOBBY NOW works while down or spectating (match server: teleport to a lobby).
- DownedClient: no ring / card / pose for spectators. LobbyPresence + LobbyControls (Studio only): spectating starts by
  itself when `Out`, shows "SPECTATING · YOU'RE BACK NEXT WAVE" and a BACK TO LOBBY NOW button; no lobby Spectate button.

## HUD and classes (Studio-only edits, no full repo copy)
- MatchHUD: lobby menu = Weapons, Classes, Index, Settings (no Map / Progress); match = Weapons, the red Classes button
  (under the health heart) and Settings. The BOARD TRAIN card shows the queue (ON BOARD · 7/20 · leaves in 18).
- EconomyHUD: in a match the Classes page opens on the class you boarded with (MatchClass) and shows only its gear
  (level, next improvement, coin cost; Regular = Turret, Fence, Bomb). ClassService refuses SelectClass in a match.
- RunResults: the news line starts with BEST WAVE n.
- LobbyLevelBoard (`../lobby/`): the TOP LEVELS board is the BEST WAVE ranking (OrderedDataStore LobbyBestWave_v1).

## Tested
- Studio: boarding, stepping off (reset), re-boarding, departure on the timer, next queue opening at once, the local
  match on a random arena, the in-match class panel, a solo team wipe ending the match at once and the return to the
  lobby, the pulling-away animation (positions, wheels, smoke).
- Not yet: real transfers (published game only), and anything needing two players (spectating after a 30 s timeout and
  coming back next wave, a teammate's revive).
