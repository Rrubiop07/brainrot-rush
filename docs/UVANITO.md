# Uvanito Pecorarito

Implemented in the Roblox cloud place November 3, 2026; blocky face revision November 4.

Uvanito is a grape-covered sheep with four animated legs, a rectangular cream face, square muzzle and ears, round expressive eyes, and green leaves. The model is stored in `ServerStorage.EnemyTemplates.UvanitoPecorarito`; `Workspace.UvanitoPreview` is the static development preview beside Camello. The builder recreates the model with ordinary Parts and WedgeParts.

## Gameplay

- 150 HP and 30 kill XP, compared with the existing Camello's 60 HP and default 10 XP.
- A 0.68-second spotting animation includes a small hop and lowering the head.
- A 32-stud/second charge commits to its direction, with a small aim error and limited prediction before launch. Players can sidestep it.
- A hit deals 18 damage once, then enters recovery.
- A solid obstacle stops the swept body, causes a small rebound, and triggers a one-second head shake before seeking the player again.
- Obstructed targets use pathfinding; edges or steep height changes end the charge.
- Health bars update from the Humanoid. Death stops the behavior, leaves a brief defeated pose, and fades the corpse. The existing progression service awards XP and the spawner counts the kill.

## Integration

The active match still uses `ServerScriptService.RoundManager` and `ServerScriptService.EnemyService`. Carlos's newer `Server.Services.EnemyService`, `EnemyAI`, and `WaveDirector` were not changed. A future migration to that pipeline needs an explicit Uvanito adapter.

`BrainrotWaveConfig` preserves 6, 8, and 12 Camellos for waves 1–3. Wave 4 has 14 enemies, including Uvanito at indices 1, 5, 9, and 13. Later totals increase by two per wave up to 40. Uvanito appears every third enemy in waves 5–7, then every second enemy from wave 8. The previous three-wave cap is extended to the planned maximum of 1,000; later boss/tier balancing is not implemented. The initial five enemies, five-second stagger, and twenty-second preparation remain in the existing flow.

| Snapshot | Studio destination |
| --- | --- |
| `studio-scripts/uvanito/UvanitoBuilder.lua` | ServerStorage.UvanitoBuilder (ModuleScript) |
| `studio-scripts/uvanito/UvanitoBehavior.lua` | ServerScriptService.UvanitoBehavior (ModuleScript) |
| `studio-scripts/uvanito/UvanitoAnimation.client.lua` | StarterPlayer.StarterPlayerScripts.UvanitoAnimation (LocalScript) |
| `studio-scripts/uvanito/BrainrotWaveConfig.lua` | ServerScriptService.BrainrotWaveConfig (ModuleScript) |
| `studio-scripts/uvanito/EnemyService.lua` | ServerScriptService.EnemyService (ModuleScript) |
| `studio-scripts/uvanito/RoundManager.lua` | ServerScriptService.RoundManager (Script) |

Movement and damage are server-controlled; Motor6D visual transforms run on clients. Collision uses Roblox [Blockcast and Spherecast](https://create.roblox.com/docs/reference/engine/classes/WorldRoot) plus an initial-overlap check for the ram's nose. Solid-world checks ignore players, active enemies, and corpses; damage checks use the current match participants and line of sight.

## Validation

Studio integration tests passed on November 3:

- Spotting hop, charging legs, and stun head-shake transforms observed on the client.
- Stationary player hit: exactly 18 damage; no repeated damage during recovery.
- Side-step after the charge begins: zero damage and a missed charge.
- Wall inserted ahead of the charge: stopped, moved backward, no damage through the wall, reacquired after 1.028 seconds.
- Death: one 30-XP award through PlayerProgression, including level rollover; corpse cleanup.
- Real SpawnWave call: initial five, sixth queued until five seconds later, correct mixed enemy types, and remaining count reached zero after all deaths.

The November 4 face revision was visually checked in Studio; the neck joint and detail welds were verified intact. Gameplay sources match the tested versions. Temporary test scripts were removed and RoundManager was re-enabled before saving.

Backups inside ServerStorage: `BeforeUvanitoNov3` and `BeforeUvanitoBlockFace`.

The repository's `places/BrainrotRush.rbxl` remains the older November 1 binary. These source snapshots and the builder capture Uvanito; the complete current place is saved to Roblox. Do not overwrite current Studio scripts blindly from older snapshots.


## November 6 death update
Uvanito now has a short forward collapse followed by a constrained physics ragdoll, X eyes, and a hanging pink tongue. Six invisible collision proxies keep the body, head, and legs on the floor. The corpse leaves ActiveEnemies immediately so clearing the last enemy cannot delete the collapse mid-animation. Client poses stop on death; corpse fades after seven seconds, matching Camello. Studio verified physical joints, face details, floor contact, forward tipping, and kill credit.

PlayerProgression now pins owner rrubiop07 (72856054) to the current level cap of 1000 on profile load and progression updates. Published servers use ProfileStore; Studio retains temporary mock profiles. Live rejoin persistence was reviewed in source, not tested against production saves.

## November 7 grape coat update

`studio-scripts/uvanito/UvanitoCoat.lua` maps to ServerStorage.UvanitoCoat (ModuleScript). UvanitoBuilder now calls its Apply function. Fifteen grapes fill the upper body, eighteen cover the back/sides of the head, and nine form a crown hanging over the forehead while keeping both eyes visible. All added grapes are massless, non-colliding parts welded to the existing body or head, preserving the animated rig and ragdoll.

Applied to the enemy template and Workspace.UvanitoPreview and visually checked in Studio. FilledGrapeCoat and GrapeForelock attributes prevent repeated application from duplicating the details. Current complete place saved to Roblox; the older repository binary is unchanged.
