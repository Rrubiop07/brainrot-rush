import bpy
scene = bpy.data.scenes["TurretL1"]
bpy.context.window.scene = scene
for o in scene.objects:
    o.select_set(o.type == "MESH")
bpy.ops.export_scene.gltf(filepath="/Users/ronaldo/Documents/BrainrotRushModels/TurretL1.glb", export_format="GLB",
    use_selection=True, export_apply=True, export_yup=True, export_cameras=False, export_lights=False)
import os
print(os.path.getsize("/Users/ronaldo/Documents/BrainrotRushModels/TurretL1.glb"))
