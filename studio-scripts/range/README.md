# Shooting range: PvP and Shift Lock

Added by Claude (Nov 2026).

| Snapshot | Studio destination |
| --- | --- |
| `RangePvP.server.lua` | ServerScriptService.RangePvP (Script), new |
| `Weapon.lua` | StarterPlayer.StarterPlayerScripts.Client.Controllers.Weapon (ModuleScript), Carlos's file, Claude's changes marked `-- Claude` |

Weapon access is unchanged and already matched the spec: WeaponService gives the range gun only inside `13_WoodlandRange.PracticeZone`, removes it within 0.2 s of leaving, and refuses shots in matches or elsewhere.

**PvP** — WeaponService only damages TargetRegistry targets ("Damageable"). RangePvP registers a player's character while they are inside the PracticeZone and not in a match, passes registry hits to the Humanoid, and kills the character on a registry kill (normal respawn in the lobby). It unregisters and clears TargetId/Health attributes when the player leaves. No change to WeaponService. No XP for PvP kills (kill credit only comes from the match SMGService).

**Shift Lock (updated Nov 16 2026)**: the range guns no longer change the camera. The earlier version locked the mouse to the centre; Carlos's controller also pushed the camera over the shoulder and turned the character to the camera every frame, which together felt like a forced Shift Lock. All three are gone: the mouse is free, the camera has no shoulder offset, the character turns normally, and it turns to face each shot as it fires. The system cursor is still hidden while a gun is out because the crosshair follows the mouse. Roblox's own Shift Lock setting is left to the player.

Verified (Studio solo playtest, Nov 11 2026): registration on entering the range, 25-damage hit 100 -> 75, unregister + gun removed on leaving, lethal hit -> respawn at LobbySpawn after 4 s, no Kills/XP; mouse locked to exact centre with the gun, firing from the centre crosshair, normal camera/mouse restored after leaving. Two-player PvP and Roblox's own Shift Lock toggle could not be exercised solo.
