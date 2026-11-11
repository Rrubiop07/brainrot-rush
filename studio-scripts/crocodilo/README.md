# Crocodilo (pineapple crocodile)

Added by Claude (Nov 2026).

| Snapshot | Studio destination |
| --- | --- |
| `CrocodiloBuilder.lua` | ServerStorage.CrocodiloBuilder (ModuleScript); `Build()` made `ServerStorage.EnemyTemplates.Crocodilo` and `Workspace.CrocodiloPreview` |
| `CrocodiloBehavior.lua` | ServerScriptService.CrocodiloBehavior (ModuleScript) |
| `CrocodiloDeath.lua` | ServerScriptService.CrocodiloDeath (ModuleScript) |
| `CrocodiloAnimation.client.lua` | StarterPlayer.StarterPlayerScripts.CrocodiloAnimation (LocalScript) |
| `../uvanito/EnemyService.lua` | dispatch for `Behavior = "CrocodiloDance"` (marked `-- Claude:`) |
| `../uvanito/BrainrotWaveConfig.lua` | Crocodilo wave table, Lirili boss at waves 5 and 15 |
| `../spawn-effects/*` | pot entrance (`SpawnKind = "Pot"`) |

**Model** — blocky upright crocodile (~10 studs incl. crown, 443 parts): pineapple body with golden diamond tiles, green leaf crown, croc head with teeth and white-framed sunglasses, clawed arms, legs, spiky tail. Motor6Ds in `CrocJoints`: Body, Neck, Jaw, Left/RightShoulder, Left/RightHip, Tail.

**Behaviour** — anchored, server-moved like Uvanito/Lirili. WalkSpeed 16 (Camello 8.8; raised from 14 for the longer dance), 90 HP, bite 10 (x wave multiplier), 20 XP, first wave 12. Every `DanceEvery` (5) seconds of chasing he dances for `DanceSeconds` (3.9 s, the full length of his dance sound): six side steps right/left, body sway, arms straight out like a DJ, then resumes. Death: falls on his back with the mouth open, fades after 5.5 s.

**Waves** (regular slots; Crocodilo takes Camello slots, totals unchanged):

| Wave | 12 | 13 | 14 | 15 (+Lirili boss) | 16 | 17 | 18 | 19 | 20 | 21 | 22+ |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Crocodilo | 2 | 3 | 4 | 6 | 8 | 10 | 12 | 14 | 16 | 18 | 20 |
| Camello | 13 | 13 | 13 | 12 | 11 | 10 | 8 | 6 | 4 | 2 | 0 |

Lirili Larila boss moved from waves 5/10 to waves 5/15 (wave 15 uses the stronger 500 HP / 100 XP boss). Wave 10 now has 26 enemies (no boss).

**Pot entrance** (~20 client parts, seconds after spawn): puddle spreads (0-0.35) -> terracotta pot rises out of it with ripples (0.35-1.0) -> spiky leaves grow (0.9-1.5) -> Crocodilo appears in the leaves (1.35), stands on top and DJ-dances (1.65-2.85), hops off (2.85-3.3) and chases -> leaves shrink and the pot sinks back into the puddle, puddle shrinks away (3.0-4.2). His real position never moves during the entrance (only Motor6D poses), so there is no teleport or ground dip.

Verified (Studio playtest via Test Brainrots, Nov 11 2026): listed in the menu; entrance timeline as above with 0 frames visible before the reveal; full cleanup by 4.6 s; chases, bites (player 100 -> 24 over repeated bites), dances; death falls 80 degrees onto his back; no client or server errors.

**Dance sound** — "Crocodilo Ananasino Dance" (rbxassetid://121130777944234): an original 3.9 s, 120 BPM beat (kick, hi-hat, two-note bass, made with ffmpeg) with macOS's Italian "Eddy" voice saying "Crocodilo!" (0 s) and "Ananasino!" (1.6 s). Source file: `assets/audio/Crocodilo Ananasino dance.mp3`. CrocodiloAnimation plays it from his torso (3D, fades out by 90 studs) while he dances: on top of the pot during his entrance and for the full 3.9 s dance stop; at most 3 at once per player. An earlier upload (78203370604172) was rejected by Roblox moderation and is no longer used.
