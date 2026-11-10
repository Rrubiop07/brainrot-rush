# Studio "Test Brainrots" menu

Rebuilt by Claude (Nov 2026). Replaces the older single "Test Uvanito" button (`UvanitoTest.server.lua` / `UvanitoTest.client.lua`, removed from this folder; the old scripts are kept, disabled, in `ServerStorage.StudioUvanitoTest_Old` in the place).

| Snapshot | Studio destination |
| --- | --- |
| `StudioBrainrotTest.server.lua` | ServerScriptService.StudioBrainrotTest (Script) |
| `StudioBrainrotTest.client.lua` | StarterPlayer.StarterPlayerScripts.StudioBrainrotTest (LocalScript) |

Both scripts exit immediately outside Studio (`RunService:IsStudio()`), so nothing is created in live servers.

## Use

Press Play, then **Test Brainrots** on the right. A folder-style list shows every model in `ServerStorage.EnemyTemplates` (new enemies show up automatically). Pick one:

- Normal waves pause (`RoundManager` is disabled), a walled test court is built, living testers are moved there, healed, and given their unlocked match weapons.
- The enemy is spawned through the real `EnemyService.SpawnWave` (via its optional `forcedKind` argument), so it gets its real spawn entrance, wave stats (its `FirstWave`), AI and death handling.
- **Respawn** spawns the selected brainrot again. **End Test** removes the court, returns players to the lobby and restarts normal rounds. Stopping Play also resets everything.

## Verified in Studio (Nov 10 2026)

The menu lists Frigo Camello, Lirili Larila, Pentolone Rimbombo and Uvanito Pecorarito. Each spawns with its entrance and its AI takes over (Frigo pathfinding, Uvanito charging, Lirili and Rimbombo seeking). End Test clears the court and the match countdown restarts. No errors.
