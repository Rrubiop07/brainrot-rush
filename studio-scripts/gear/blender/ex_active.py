import bpy, os
OUT = "__OUT__"
scene = bpy.context.window.scene
meshes = [o.name for o in scene.objects if o.type == "MESH"]
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_active_scene=True, export_apply=True,
    export_yup=True, export_cameras=False, export_lights=False)
print(scene.name, len(meshes), os.path.getsize(OUT))
