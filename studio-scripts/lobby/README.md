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
