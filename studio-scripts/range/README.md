# Shooting range: PvP and Shift Lock

Added by Claude (Nov 2026).

| Snapshot | Studio destination |
| --- | --- |
| `RangePvP.server.lua` | ServerScriptService.RangePvP (Script), new |
| `Weapon.lua` | StarterPlayer.StarterPlayerScripts.Client.Controllers.Weapon (ModuleScript), Carlos's file, Claude's changes marked `-- Claude` |

Weapon access is unchanged and already matched the spec: WeaponService gives the range gun only inside `13_WoodlandRange.PracticeZone`, removes it within 0.2 s of leaving, and refuses shots in matches or elsewhere.

**PvP** — WeaponService only damages TargetRegistry targets ("Damageable"). RangePvP registers a player's character while they are inside the PracticeZone and not in a match, passes registry hits to the Humanoid, and kills the character on a registry kill (normal respawn in the lobby). It unregisters and clears TargetId/Health attributes when the player leaves. No change to WeaponService. No XP for PvP kills (kill credit only comes from the match SMGService).

**Shift Lock** — holding a range gun with a mouse now locks the mouse to the centre each frame (camera follows the mouse, crosshair centred, like Shift Lock) and releases it when the gun is put away. If Roblox's own Shift Lock is on, the gun drops its sideways shoulder offset so the two offsets don't stack (previously ~3.4 studs to the side). Touch/gamepad unchanged.

Verified (Studio solo playtest, Nov 11 2026): registration on entering the range, 25-damage hit 100 -> 75, unregister + gun removed on leaving, lethal hit -> respawn at LobbySpawn after 4 s, no Kills/XP; mouse locked to exact centre with the gun, firing from the centre crosshair, normal camera/mouse restored after leaving. Two-player PvP and Roblox's own Shift Lock toggle could not be exercised solo.
