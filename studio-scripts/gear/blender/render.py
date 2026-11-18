import bpy, math
from mathutils import Vector
scene = bpy.data.scenes["TurretL1"]
bpy.context.window.scene = scene
for n in ("PreviewCam", "PreviewSun", "PreviewFill"):
    o = bpy.data.objects.get(n)
    if o:
        bpy.data.objects.remove(o, do_unlink=True)
cam_data = bpy.data.cameras.new("PreviewCam")
cam_data.lens = 50
cam = bpy.data.objects.new("PreviewCam", cam_data)
scene.collection.objects.link(cam)
target = Vector((0, 0, 2.6))
VIEW = __VIEW__
cam.location = target + Vector(VIEW)
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
sun_data = bpy.data.lights.new("PreviewSun", "SUN")
sun_data.energy = 3.5
sun = bpy.data.objects.new("PreviewSun", sun_data)
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(40))
scene.collection.objects.link(sun)
fill_data = bpy.data.lights.new("PreviewFill", "SUN")
fill_data.energy = 1.2
fill = bpy.data.objects.new("PreviewFill", fill_data)
fill.rotation_euler = (math.radians(60), 0, math.radians(-140))
scene.collection.objects.link(fill)
if scene.world is None:
    scene.world = bpy.data.worlds.new("PreviewWorld")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background")
bg.inputs[0].default_value = (0.93, 0.89, 0.8, 1)
bg.inputs[1].default_value = 0.9
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.render.filepath = "__OUT__"
scene.view_settings.view_transform = "Standard"
bpy.ops.render.render(write_still=True, scene=scene.name)
for o in (cam, sun, fill):
    bpy.data.objects.remove(o, do_unlink=True)
print("rendered")
