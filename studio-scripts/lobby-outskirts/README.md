# Lobby boundary, outskirts mountains and object fixes

Added by Claude (Nov 2026). The built scenery lives in the place (StationLobby models); only the safety script is a script.

| Snapshot / object | Studio destination |
| --- | --- |
| `LobbyBounds.server.lua` | ServerScriptService.LobbyBounds (Script) |
| (model) | Workspace.StationLobby.15_LobbyBoundary |
| (model) | Workspace.StationLobby.16_DistantMountains (ModelStreamingMode Persistent) |

**Boundary** — invisible collision walls (160 studs tall, CanQuery off) on the rectangle x -2790..-2410, z -180..180 around the station (well inside the forest; no path crosses it), dressed with 136 clones of the lobby's AngularForestRock and 70 BlockyPineTree clones on the wall line. LobbyBounds returns any lobby player outside that rectangle (or below y -40) to LobbySpawn; players in a match or far from the lobby are never touched.

**Outskirts** — blocky, decoration-only (no collision, shadows, query or touch), 4,078 parts:
1. `1_NearHills`: 26 green stepped hills at 430-560 studs with simple 3-layer pines.
2. `2_Mountains`: 20 mountains at 720-920 studs, 260-380 tall, green low / rock high, smaller 1-2 layer pines on the lower slopes, snow on the top tiers.
3. `3_FarPeaks`: 16 bluish peaks at 1,200-1,450 studs, 500-700 tall, snow caps.
Snow caps are matte Snow material, colour (196,206,222) (an earlier Neon version glowed too much). `OutskirtsGround` (3600x3600) closes the void below the horizon. Lobby fog was moved out to LobbyFogStart 300 / LobbyFogEnd 3200 so the far peaks fade instead of vanishing.

**Detached-object sweep** — all 12,190 visible lobby parts checked for touching nothing; 6 found and fixed (originals kept in `ClaudeOrigPosition` attributes): LaneNumber1-3 raised 0.3 to hang from the canopy beam, two `RangeRulesPost` supports added under the floating RangeRules board, the locomotive Headlight moved back onto the boiler, two floating bush leaf clumps nudged onto their bushes. No unanchored parts in the lobby.

Verified (Studio playtest, Nov 11 2026): walking into the wall is blocked; placed outside or below the map -> back at LobbySpawn; mountains present on the client; no errors; frame rate identical with and without the new scenery.
