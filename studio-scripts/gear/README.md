# Turret gadget (Claude, Nov 18 2026)

- `TurretModel.lua` -> `ServerScriptService.TurretModel`. GearService's Turret branch calls `TurretModel.Build(m, up, part)`.
  It clones `ServerStorage.TurretL1Template` (the Blender model) under the gadget: `Top_` pieces are welded to the
  invisible `Head` (GearService turns Head to aim), `Base_` pieces stay anchored. A parts-built turret is the fallback.
- `blender/turret_l1.py`: builds the level-1 turret in Blender (scene "TurretL1", 1 unit = 1 stud, barrel -Y).
  `blender/bl.py exec <file>` sends a script to the MCP for Blender add-on (127.0.0.1:9876); `render.py` renders a preview,
  `export.py` writes `~/Documents/BrainrotRushModels/TurretL1.glb` (an approved Open Cloud upload folder).
- Roblox asset: Model 111258521964384 ("Brainrot Rush Turret L1", revision 2: no top plate, fewer bolts). The importer
  drops colours, so the template sets them by piece name.
- Level 2 (upgraded turret, levels 2+): `blender/turret_l2.py` (scene "TurretL2"), exported with `blender/ex_active.py`
  (exports the window's active scene; run it in a separate call after building, so the scene switch has applied).
  Roblox asset: Model 89485745595476 revision 2 -> `ServerStorage.TurretL2Template`. `TurretModel.Build` now takes the
  gadget's stats; their level picks the highest `TurretL<n>Template` at or below it (GearService passes `stats`).
- Level 3 (levels 3+ until later looks exist): `blender/turret_l3.py` (scene "TurretL3"): level 2 plus a capped upper
  rotator on the dome (future second turret mount), gold leg brackets and knee plates, wider feet. Roblox asset: Model
  99776994011056 -> `ServerStorage.TurretL3Template`.
