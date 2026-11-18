# Turret gadget (Claude, Nov 18 2026)

- `TurretModel.lua` -> `ServerScriptService.TurretModel`. GearService's Turret branch calls `TurretModel.Build(m, up, part)`.
  It clones `ServerStorage.TurretL1Template` (the Blender model) under the gadget: `Top_` pieces are welded to the
  invisible `Head` (GearService turns Head to aim), `Base_` pieces stay anchored. A parts-built turret is the fallback.
- `blender/turret_l1.py`: builds the level-1 turret in Blender (scene "TurretL1", 1 unit = 1 stud, barrel -Y).
  `blender/bl.py exec <file>` sends a script to the MCP for Blender add-on (127.0.0.1:9876); `render.py` renders a preview,
  `export.py` writes `~/Documents/BrainrotRushModels/TurretL1.glb` (an approved Open Cloud upload folder).
- Roblox asset: Model 111258521964384 ("Brainrot Rush Turret L1", revision 2: no top plate, fewer bolts). The importer
  drops colours, so the template sets them by piece name.
