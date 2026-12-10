# Lobby Spectate & AFK

Added by Claude (Nov 2026).

| Snapshot | Studio destination |
| --- | --- |
| `LobbyPresence.server.lua` | ServerScriptService.LobbyPresence (Script) |
| `LobbyControls.client.lua` | StarterPlayer.StarterPlayerScripts.LobbyControls (LocalScript) |
| `../uvanito/RoundManager.lua` | ServerScriptService.RoundManager (Script), one line marked `-- Claude:` |

- **Buttons**: Spectate (eye icon) and AFK (Zz) sit under MatchHUD's Map/Weapons/Progress/Audio column, in their own ScreenGui with the same style and scaling. Hidden while you are in a match.
- **AFK**: sets the player attribute `AFK`; `RoundManager.readyPlayers()` skips AFK players, so they stay in the lobby. The button turns gold ("AFK ON"). Toggle any time.
- **Spectate**: lists players whose `MatchAlive` attribute is true (set by `LobbyPresence`, because far-away characters are not streamed to lobby clients). The bar at the bottom centre reads ◀ Username ▶; arrows (or Left/Right, Q/E on PC) switch players; Exit Spectate returns the camera. The server sets the spectator's `ReplicationFocus` to the watched player so the arena streams in. If the watched player dies it moves to the next one, and it exits when nobody is left.
- **Death**: already respawned players at `LobbySpawn` after 3 s. The new character is not in the match, so the player cannot rejoin it, and the next round picks them up automatically (unless AFK).

## Verified (Studio solo playtest, Nov 10 2026)

No overlap with existing HUD at phone-sized viewport; AFK keeps the player out of a starting match and turning it off joins the next one; dying returns to the lobby in about 3.5 s with no rejoin; Spectate with no match shows "NO MATCH"; no errors. Watching another player needs two players (Studio Test → Clients and Servers, 2 players).

## Station lobby rebuild (Claude, Nov 19 2026)

Builder modules for Ronaldo's lobby brief. Each lives in ServerStorage under the same name, is safe to run again,
and puts its new parts in `Workspace.StationLobby.ClaudeLobbyFixes.<Section>`. Run any of them from the command bar,
e.g. `require(game.ServerStorage.LobbyTrain).Build()`. A full copy of the lobby from before is in
`ServerStorage.StationLobby_BeforeClaudeFixes`. Anything moved out of the way sits in a `ServerStorage.Claude*Removed`
folder with its old parent in the `OldParent` attribute. Lowered or moved original parts keep `ClaudeOld*` attributes.

| Module | What it builds |
| --- | --- |
| LobbyCanyon | canyon pass beyond the closed front gate: winding road, staggered cliffs, rim pines |
| LobbyCourtyard | round paving that follows the fence (replaces the square slab), stone curb, lawn, planting beds, entrance thresholds, track ballast |
| LobbyConcourse | ticket office (seen through the clock arch), timetable, benches, covered walkway to the platform, platform extension, retaining wall |
| LobbyTrain | train moved onto rails under its wheels, couplers, carriage door and BOARD HERE spot, platform steps and edge stripe, track into tunnels at both ends |
| LobbyShop | decorative class gear behind the counter (Regular / Medic / Trapper), gun rack, crates, warm counter lamps |
| LobbyRange | paved path to the range gate, ramp, SHOOTING RANGE sign, tool bench, spare targets |
| LobbyProps | luggage trolley and trunks on the platform, signpost at spawn, edge props |
| LobbyLevels | (follow-up) potted royal bushes where the BEST WAVE boards stood, two-sided TOP LEVELS board on the courtyard star, lit lanterns, floodlights aimed at the middle plus two front towers, lamp posts round the star, the gap beside the clock arch filled and the departure board hung on the arch gable |
| LobbyGate | (follow-up) the front gate, built from Ronaldo's FRONT / BACK picture: stone gatehouse with piers and grey plinths, arch with voussoirs and a tall keystone on both faces, timber gable on the roof's gable ends (beam, planks, king post, braces, corbels, gold bolts), winged wheel on the canyon face and a "1" medallion on the courtyard face, iron wall lanterns, red roof tiles with ridge finials, gate slats up to the arch, rivets, hinge ends and a gold latch |
| LobbyPassage | (follow-up) the passage under the clock tower, from Ronaldo's two-view concept: timber-plank ceiling with three crossbeams on posts, cream stone band, wall lanterns (lit all day inside), paving border leading to the Tickets window; at the back a stone arch with a raised keystone, a timber-gabled porch with a plank ceiling, a finished eave soffit; a live NEXT MAP board and a TO TRAIN sign by the benches. Roof tiles that hung into the passage are in `ServerStorage.ClaudePassageRemoved`. Runtime: `ServerScriptService.LobbyNextMapBoard` (LobbyNextMapBoard.server.lua) fills the board from `ArenaFloor.MapModel`, like the other lobby boards |
| LobbyRangeExpand | (follow-up) the shooting range, from Ronaldo's range concept: about 50% wider (west to the cliff) and twice as long (lanes run 94 studs into a cave in the mountain); 16-stud lanes on a 20.4 pitch with dividers, staggered targets (middle one deepest), uneven rock ceiling rising toward the station side, stalactites, wall lanterns and hanging lamps, blaster rack, two crates and a bench at the gate. Cliff/ground blocks are cut (pieces outside kept), trees moved, the floodlight tower moved north; originals in `ServerStorage.ClaudeRangeRemoved`. PracticeZone grows over the new floor and cave, plus `PracticeZone2` over the walk-behind area; WeaponService and RangePvP accept every `PracticeZone...` box |

Edits made directly in the lobby (not by a module): the departure board sits on a gantry over the platform entrance and
the map board on its own stand, both facing the courtyard; the BEST WAVE boards were turned to face the courtyard; the
spawn gate planks were narrowed to slats; invisible `ClaudeLobbyFixes.GateBlockers` stop anyone leaving through the gate.
Follow-up: the departure board now hangs on the clock arch (LobbyLevels); its gantry and the old BEST WAVE boards are in
`ServerStorage.ClaudeBoardsRemoved`. Runtime scripts that go with it: `ServerScriptService.LobbyLevelBoard`
(LobbyLevelBoard.server.lua: saves each player's level to the OrderedDataStore `LobbyTopLevels_v1` and fills the board,
offline players included; the developer account is left off) and `StarterPlayerScripts.LobbyNightLights`
(LobbyNightLights.client.lua: the new lights tagged NightOnly come on only when the sky is dark).
Names scripts rely on (DepartureBoard / CourtyardMap SignFace, PracticeTargets, PracticeZone, ClockFace, LobbySpawn) are unchanged.

## Shop front (Nov 21 2026, Ronaldo's REGULAR / MEDIC / TRAPPER counter picture)
- `LobbyShopFront.lua` -> `ServerStorage.LobbyShopFront` (`require(game.ServerStorage.LobbyShopFront).Build()`), builds
  `StationLobby.ClaudeLobbyFixes.ShopFront`: display plates with blue / green / gold trim, the class gear on each counter,
  dark green name plaques, a short railing (Trapper end), a closed STAFF ONLY gate (Regular end), an invisible wall along
  the counters from post to post up into the roof beam, and a "Classes & Upgrades" prompt per counter.
- The gear is modelled in Blender: `blender/shop_displays.py` (scenes ShopBarricade, ShopMedkit, ShopTesla) ->
  Roblox Models 112863777272731 / 112457013869459 / 124535695567538 -> `ServerStorage.ShopBarricadeTemplate`,
  `ShopMedkitTemplate`, `ShopTeslaTemplate` (colours set by the first word of each piece's name). The Regular turret is
  the game's own `TurretL1Template`, scaled.
- `ShopCounterPrompts.client.lua` -> `StarterPlayerScripts.ShopCounterPrompts`: the prompts open the HUD's Classes page.
- Carlos's blocky counter icons are in `ServerStorage.ClaudeShopIconsRemoved` (OldParent attribute). The CLASSES &
  UPGRADES sign moved 1.15 studs down (it hung half inside the roof beam) and is 0.7 narrower to clear the lanterns
  (old values in ClaudeOldCFrame / ClaudeOldSize). LobbyShop no longer makes the plain class plates.

## Courtyard tidy-up (Claude, Dec 10 2026)
- The TRAIN 1 board in front of the platform (Carlos's old courtyard MAP board, a queue tracker since Nov 22) is gone:
  `StationLobby.03_CoveredBoardingPlatform.CourtyardMap` moved to `ServerStorage.ClaudeRemovedLobbyBoards`
  (attribute OldParent). The clock-arch board, the NEXT MAP board, the ticket office and the platform sign still track.
- The signpost (LobbyProps) had been moved 8.8 studs east after it was built, behind the right-hand planter. It is back
  at its built spot, x -2589.5, z 51: in the open just right of the walkway, about 10 studs in front of the spawn.
