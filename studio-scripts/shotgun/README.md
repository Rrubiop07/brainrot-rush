# Pump Shotgun

Saved to the Roblox cloud place November 7, 2026. Unlocks at level 10 after the level-5 Uzi. The existing one-equipped-gun loadout rule remains in effect.

Eight pellets deal 8 damage each at close range (64 maximum); server-generated spread is 6 degrees. Damage falls off from 25 to 100 studs, reaching 25% at maximum range. Six shells, one shot per second, 2.8-second full-magazine reload, and one shot per click. Switching weapons preserves remaining ammunition within the round.

The blocky model has a wooden stock and moving pump, metal barrel, trigger guard, and brass front sight. It reuses the existing firing/reload audio assets at lower playback pitches. Reload uses the existing magazine refill timing, not individual shell loading.

| File | Studio destination |
| --- | --- |
| SMGService.lua | ServerScriptService.SMGService (ModuleScript) |
| PumpShotgun.config.lua | ReplicatedStorage.WeaponConfigs.PumpShotgun (ModuleScript) |
| ShotgunClient.client.lua | ServerStorage.PumpShotgun.Client (LocalScript) |
| BuildShotgun.lua | One-time edit-mode construction command |
| ../LoadoutService.lua | ServerScriptService.LoadoutService (ModuleScript) |
| ../MatchHUD.lua | StarterPlayer.StarterPlayerScripts.MatchHUD (LocalScript) |

The builder reads ServerStorage.ShotgunClientSource and clones StarterSMG.Server. It creates the tool and ReplicatedStorage.WeaponPreviews.PumpShotgun. Do not rerun it on the completed place without reviewing its replacement behavior. Before-change copies are in ServerStorage.BeforeShotgunAndFilledCoat.

This extends the active legacy match weapon service; Carlos's newer weapon/input/trace modules were not modified. The HUD includes three weapon cards and fits each preview camera to the model bounds.

## Validation

Studio tests passed November 7: level-9 unlock rejection; eight-pellet 64 damage; one shell consumed per shot; cooldown; reload blocking and refill; wall obstruction; unchanged 2-damage SMG; ammunition preserved on switching; and one carried prototype weapon. A fresh playtest through the actual client remote reduced Uvanito from 150 to 86 health and ammunition from 6 to 5. The weapon cards and complete preview models were visually checked.

These files are source snapshots, not automatic Studio synchronization. The repository's November 1 .rbxl is older than this update; the current complete place is saved to Roblox, not published by this task.
