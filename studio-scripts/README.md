# Studio source snapshots

These are reviewable copies of selected scripts from the saved place, not an automatic Studio sync or a complete Rojo project. The .rbxl file contains all models, assets, and scripts, including Carlos's current services.

| File | Studio location |
| --- | --- |
| CombatHud.lua | StarterPlayer.StarterPlayerScripts.Client.Controllers.CombatHud (ModuleScript) |
| MapAtmosphere.lua | StarterPlayer.StarterPlayerScripts.MapAtmosphere (LocalScript) |
| MatchHUD.lua | StarterPlayer.StarterPlayerScripts.MatchHUD (LocalScript) |
| LoadoutService.lua | ServerScriptService.LoadoutService (ModuleScript) |
| PlayerProgression.lua | ServerScriptService.PlayerProgression (Script) |
| WeaponService.lua | ServerScriptService.Server.Services.WeaponService (ModuleScript) |
| RangeTargetDisplay.lua | ServerScriptService.RangeTargetDisplay (Script) |
| LobbyWoodlandExpansionBuilder.lua | ServerStorage.LobbyWoodlandExpansionBuilder (ModuleScript) |

The builder records the initial construction pass. Final lantern placement and gate clearance adjustments are saved in the place snapshot. Do not run the builder on the completed map; it intentionally refuses to create a duplicate range.

The `uvanito/` snapshots add the grape sheep enemy and active wave integration. See [Uvanito handoff](../docs/UVANITO.md) for destinations, tuning, tests, and the binary backup limitation.

The `shotgun/` snapshots add the level-10 Pump Shotgun to the active match loadout. See [shotgun handoff](shotgun/README.md) for destinations, tuning, and validation.

## Added by Claude (Nov 2026)

All files below are copies of the current Studio versions. Scripts Claude only reformatted start with `-- Formatted by Claude (Nov 2026): layout only, no behavior changes.` (one statement per line, tab indents; checked token-for-token against the originals). Real changes are marked with `-- Claude:` comments.

The `spawn-effects/` snapshots are the Frigo sand-tornado and Uvanito bush spawn entrances. See [spawn effects handoff](../docs/SPAWN-EFFECTS.md).

The `testing/` snapshots are the Studio-only **Test Brainrots** menu. See [testing/README.md](testing/README.md).

| File | Studio location |
| --- | --- |
| spawn-effects/EnemySpawnPresentation.lua | ServerScriptService.EnemySpawnPresentation (ModuleScript) |
| spawn-effects/EnemySpawnEffects.client.lua | StarterPlayer.StarterPlayerScripts.EnemySpawnEffects (LocalScript) |
| testing/StudioBrainrotTest.server.lua | ServerScriptService.StudioBrainrotTest (Script) |
| testing/StudioBrainrotTest.client.lua | StarterPlayer.StarterPlayerScripts.StudioBrainrotTest (LocalScript) |
| frigo/FrigoDeathService.lua | ServerScriptService.FrigoDeathService (ModuleScript) |
| frigo/FrigoMovementAnimation.client.lua | StarterPlayer.StarterPlayerScripts.FrigoMovementAnimation (LocalScript) |
| lirili/LiriliBehavior.lua | ServerScriptService.LiriliBehavior (ModuleScript) |
| lirili/LiriliDeath.lua | ServerScriptService.LiriliDeath (ModuleScript) |
| lirili/LiriliImpact.lua | ServerScriptService.LiriliImpact (ModuleScript) |
| lirili/LiriliTemporaryQA.server.lua | ServerScriptService.LiriliTemporaryQA (Script, disabled) |
| lirili/LiriliAnimation.client.lua | StarterPlayer.StarterPlayerScripts.LiriliAnimation (LocalScript) |
| lirili/LiriliImpactEffects.client.lua | StarterPlayer.StarterPlayerScripts.LiriliImpactEffects (LocalScript) |
| lirili/LiriliBuilder.lua | ServerStorage.LiriliBuilder (ModuleScript) |

The `uvanito/` RoundManager, EnemyService, BrainrotWaveConfig, UvanitoBehavior, UvanitoAnimation and UvanitoDeath snapshots were also updated to the current, formatted Studio versions.

The `lobby/` snapshots are the lobby Spectate and AFK buttons. See [lobby/README.md](lobby/README.md).

The `lobby-night/` snapshots are the lobby night lighting, moon and working clock tower. See [lobby-night/README.md](lobby-night/README.md).

The `range/` snapshots are the shooting-range PvP and Shift Lock fix. See [range/README.md](range/README.md).

The `lobby-outskirts/` notes cover the lobby boundary, distant mountains and detached-object fixes. See [lobby-outskirts/README.md](lobby-outskirts/README.md).

The `crocodilo/` snapshots are the Crocodilo brainrot (model, behaviour, animation, death, pot entrance, waves). See [crocodilo/README.md](crocodilo/README.md).

## Wave plan (Claude, Nov 18 2026)
`studio-scripts/uvanito/BrainrotWaveConfig.lua` -> `ServerScriptService.BrainrotWaveConfig` is Ronaldo's "pouring in"
plan: every Brainrot type starts at its wave and gains 2 a wave (Frigo 4/8/12/16/20 then +2; Uvanito from 5; Crocodilo
from 10; Udin from 15; Cappuccino from 20, max 6), Lirili boss at 20, the only air strike at 25 (6 Bombardiro
Crocodilo), Patapim boss at 40 (Saturnita at 60 for later). The run ends after wave 40. The old plan is kept in
`ServerStorage.BrainrotWaveConfig_BeforeChaos`.
Studio-only edits that go with it (the repo copies of these files are old snapshots):
- `EnemyService.SpawnWave`: pace from `WaveConfig.SpawnInterval(wave)` and at most `WaveConfig.MaxAlive` alive.
- `RoundManager`: air strikes come from `WaveConfig.AirRaidAt` / `AirRaidCount` (no random raids); EnemyService uses
  `WaveConfig.AirRaidKind` for the planes.
- `StarterPlayerScripts.GearClient` (Studio only, not in this repo): the gadget bar (barricade / bomb / turret) hides
  while the menu (MatchHUD's MenuShade) or a shop card (EconomyHUD's EconomyShade) is open, and a half-placed gadget
  is cancelled (Claude, Nov 18).
  The bar now watches the menu panel itself, so it hides the moment the menu opens (no lag behind the backdrop).
- `StarterPlayerScripts.MatchHUD` (Studio only): the bottom-right gun slot and key 1 now toggle the gun (put it away /
  take it out) instead of opening the WEAPONS page; switching guns is the menu's WEAPONS button (Claude, Nov 18).
- HUD layout (Studio only, Claude Nov 18): XP bar in the top-right corner (MatchHUD relayout), Coin pill left of it
  (EconomyHUD layout; on a narrow canvas where it would hit the skip button it sits under the XP bar), VOTE AUTO-SKIP
  attached under the wave bubble, and the health upgrade is a square heart button with its price under the WEAPONS
  button (MatchActions). Health upgrades still reset every match (EconomyService.resetMatchHealth).
- Bottom row on desktop (Studio only, Claude Nov 18): health bar | gun slot | gadget bar in one row (slides left on
  narrow canvases), and the ammo is just the bullet icon + "30 | 30" above the health bar's left end with no panel
  (MatchHUD setMinimalAmmo; shows RELOADING... while reloading). Phones keep the boxed ammo panel and their layout.
- Later the same day: desktop gun slot + gadget bar sit in the bottom-right corner (health bar centred unless it would
  touch them), VOTE AUTO-SKIP is 150 x 40, and the XP bar + Coin pill sit up in the top bar (desktop y -48).
- Studio test menu (`StarterPlayerScripts.StudioBrainrotTest`, Studio only): a "Gameplay Test: ON/OFF" toggle above
  Test Brainrots hides the whole test menu and the DATA button and turns Tap Kill and Immunity off (Claude, Nov 18).
- `GearClient` (Studio only): on a keyboard, keys 2 / 3 / 4 place the gadget at once where you aim; the green marker
  flashes there and fades (red + reason, nothing placed, when the spot is not allowed). Clicking a gadget button and
  phones keep aim-then-confirm (Claude, Nov 18).
- `studio-scripts/hud/CrosshairStyle.client.lua` -> `StarterPlayerScripts.CrosshairStyle`: redraws every gun's "+" crosshair
  as four thin outlined lines and a centre dot (red and a little wider on a hit). `ShiftLockClient` (Studio only):
  shoulder offset 4, 0.6, 0 (was 1.75, 0.3, 0) so the character sits further left in shift lock (Claude, Nov 18).
