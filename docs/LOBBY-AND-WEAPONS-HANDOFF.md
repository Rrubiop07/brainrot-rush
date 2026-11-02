# November 1 lobby and HUD update

The station remains at its existing player scale. A continuous 640 by 560 stud land mass now supports the forest, with stepped outer ground and 214 additional matching pine trees. The west/left gate beside the station opens into a fenced practice courtyard with a covered firing line, three target lanes, warm lanterns, shrubs, and rocks.

The new models live under Workspace.StationLobby as 13_WoodlandRange and 14_ExtendedForestLandscape. Pieces displaced by the courtyard or gate are retained in ServerStorage.BeforeLobbyLandscapeExpansion with ExpansionOriginalParent attributes. The existing arena and boarding logic were retained.

## Carlos integration

Each new practice target is a Model with a PrimaryPart and Head, tagged Damageable. MaxHealth is 100 and RespawnSeconds is 3. Carlos's TargetRegistry registers and resets these targets; RangeTargetDisplay only presents their health attributes. Practice targets do not award kill XP.

Carlos's Server.Services and Client/Shared weapon, input, and trace architecture was not replaced. It currently grants a lobby pistol and yields match weapons to the existing round flow. The match prototype continues to use SMGService. Its earlier generic configuration/audio additions and the prototype tool clients are included in the place backup for review before the eventual weapon-system cutover.

Starter SMG unlocks at level 1; Compact Uzi unlocks at level 5. The player chooses a gun through WEAPONS and carries one match gun. Inactive tools are retained server-side for the round so swapping does not refill their magazines. The HUD has a single gun slot and no large title banner.

PlayerProgression now reads/writes the loaded profile through DataService.GetData and RefreshSummary rather than resetting Level/XP independently. Studio is still configured to use mock profiles. Live persistence was not tested here.

Cricket volume is 0.09. Prototype gun sounds use existing Roblox audio assets; asset preloading succeeded. End-to-end firing/reload audio has not been independently verified with Carlos's new weapon pipeline.

## Verification

A focused Studio playtest passed:
- Locked Uzi rejected below level 5.
- Selecting either unlocked match gun leaves exactly one carried match gun.
- An enemy kill updates XP and kills in the shared profile.
- All three practice targets register, take damage, and reset to 100 health.
- The HUD has one gun slot, no large title banner, and displays current Humanoid health.

A separate collision query confirmed the gate approach is clear. Temporary verification scripts were removed before the place export. The final snapshot includes the post-build target lanterns and cleared gate walkway.

## Courtyard gun boundary

WeaponService now grants the lobby practice pistol only inside StationLobby.13_WoodlandRange.PracticeZone. The server checks position every 0.2 seconds, removes the practice gun on exit, and rejects practice fire/reload outside the zone. A 1.5 stud exit margin prevents flicker at the boundary; entering requires being inside the zone. Match weapons remain owned by the existing match flow.

The boundary playtest passed outside/no gun, entry/grant, moving inside/same tool, exit/removal, re-entry/grant, and match transition/removal while preserving an unrelated match tool. Temporary checks were removed before saving to Roblox. The full .rbxl snapshot predates this boundary change because the Studio export dialog remained disabled; the current WeaponService.lua source snapshot contains the change.

## Daytime lobby and HUD refresh

Lobby lighting now uses 14:12 afternoon sun, neutral ambient light, and light blue atmospheric haze. The existing MapAtmosphere controller still switches to the unchanged Village profile during matches. The artificial lobby moon backdrop is hidden. Attribute presets are captured in lobby-arena-lighting.json; these model attributes are saved in Roblox.

MatchHUD now anchors health, XP, and ammo to the screen edges instead of centering them inside a fixed aspect-ratio canvas. Navigation has larger labels and geometric icons, and open menus have a dimmed backdrop. One selected match gun remains in the hotbar, and the large title banner remains removed. Shared weapon ammo comes from the existing AmmoSync remote. CombatHud retains crosshair, hit markers, and touch controls; only its duplicate ammo chip is suppressed while UnifiedHUD is active.

The focused Studio check passed HUD startup, navigation icons, live health, edge anchoring, title removal, lobby daylight, and switching back to the arena night preset. Temporary check scripts were removed before Save to Roblox. This source backup is current; the binary place backup remains the older snapshot noted above.
