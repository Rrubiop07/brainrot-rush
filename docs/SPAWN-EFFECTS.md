# Spawn entrances (Frigo sand tornado, Uvanito bush)

Written by Claude (Nov 2026). ChatGPT built the first version; Claude verified it, fixed the bugs below, and redesigned the sand tornado.

## What players see

- **Frigo Camello** — a solid sand tornado: 7 stacked bands of blocky sand pieces (narrow at the bottom, wide at the top) spin fast around the spawn point for about 1 second, with a sand ring on the ground and a little particle grit. Frigo appears inside at 0.9 s, the funnel bursts upward and outward at 0.95 s, and he walks out at about 1.05 s.
- **Uvanito Pecorarito** — a bush grows over 1 second, Uvanito hops out with leaves flying (1.0–1.65 s), and the bush shrinks away.
- Both enemies are invisible and can't be shot or bumped until they appear (no visible teleport). Every spawn plays it, for every player.

## How it works

- `ServerScriptService.EnemySpawnPresentation` (server) hides and freezes the enemy **before** it is parented, and stamps timing attributes (`SpawnAt`, `SpawnKind`, `SpawnGround`, `SpawnRadius`, `SpawnHeight`, `Spawning`). `EnemyService.SpawnWave` calls `Prepare` before parenting and waits on `Presentation.Wait` before binding the normal AI.
- `StarterPlayerScripts.EnemySpawnEffects` (client) draws the tornado or bush from those attributes, so all players see the same entrance at the same time. Effects are local only, skipped beyond 350 studs, and removed after 2.3 s.
- The Uvanito hop pose is in `UvanitoAnimation` (the `Spawning` branch).

## Fixes made by Claude

1. **Frigo sank about 3 studs into the floor when released.** Anchoring a physics Humanoid puts it into `FallingDown`; on release he dropped into the ground. `EnemySpawnPresentation` now sets the Humanoid back to `Running` after unanchoring. Verified: height stays exact (0.00-stud change) through reveal and release.
2. **Frigo's built-in health bar floated over the invisible rig.** It is hidden during the entrance and restored at the reveal.
3. **Reveal can't undo a ragdoll** if an enemy somehow dies mid-entrance.
4. **Sand tornado redesign:** solid rotating geometry instead of a loose particle cloud (the user's feedback: "it looked more like particles instead of a tornado").
5. ChatGPT's two `SpawnEffectsTemporaryQA` scripts were still enabled (the server one switched off `RoundManager` in every Studio playtest). They were moved, disabled, to `ServerStorage.SpawnEffectsQA_Disabled`.

## Studio destinations

| Snapshot | Studio destination |
| --- | --- |
| `studio-scripts/spawn-effects/EnemySpawnPresentation.lua` | ServerScriptService.EnemySpawnPresentation (ModuleScript) |
| `studio-scripts/spawn-effects/EnemySpawnEffects.client.lua` | StarterPlayer.StarterPlayerScripts.EnemySpawnEffects (LocalScript) |
| `studio-scripts/uvanito/EnemyService.lua` | ServerScriptService.EnemyService (ModuleScript) |

## Validation (Studio playtests, Nov 10 2026)

- Real waves: 17/17 client spawns showed their effect, 0 frames of any rig part visible before reveal, no leftover effect parts, no client errors.
- Tornado shape measured on the client: about 1.2-stud radius at the bottom, 4.6 at the top, 12.4 studs tall, 49 blocks, burst finished by 1.45 s.
- AI handoff: Frigo pathfinds toward the player, Uvanito charges, Lirili and Rimbombo start seeking.
- Destroying an enemy mid-entrance is clean.
- Easiest way to watch it: **Test Brainrots** menu (see `studio-scripts/testing/README.md`).
