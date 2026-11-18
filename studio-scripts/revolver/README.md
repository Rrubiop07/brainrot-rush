# Revolver (Claude, Nov 17 2026)

- `RevolverBuilder.lua` -> `ServerStorage.RevolverBuilder`. Builds `ServerStorage.Revolver` (tool) and
  `ReplicatedStorage.WeaponPreviews.Revolver` from parts, using the Golden Deagle as the template.
  Rebuild: `require(game.ServerStorage.RevolverBuilder).Build()`
- `Revolver.config.lua` -> `ReplicatedStorage.WeaponConfigs.Revolver` (120 damage, 6 rounds, one shot per click).

Edits made only in Studio (those files' repo copies are far behind Studio):
- `Shared.Config.Economy`: purchase order is now ... PaintballMarker, **Revolver**, AutoShotgun, **Minigun**,
  **GoldenDeagle**, Zapotron. Slot prices unchanged; the Revolver's slot is 9,500.
- `ServerScriptService.LoadoutService`: `Revolver=55` added to the known-guns list.
- `StarterPlayerScripts.MatchHUD`: Revolver added to the gun list (purchase order) with a description.
- `ServerStorage.AutoShotgun.Client`: now the shotgun client (same as the Pump Shotgun's) so all 8 pellets draw.
