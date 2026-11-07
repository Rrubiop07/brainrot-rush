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
