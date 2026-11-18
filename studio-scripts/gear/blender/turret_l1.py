# Claude (Nov 18 2026): Brainrot Rush level-1 turret from Ronaldo's TURRET sheet, built in its own scene "TurretL1".
# Units: 1 Blender unit = 1 Roblox stud (GLB imports 1 m -> 1 stud). Z is up; the barrel points to -Y.
# One material (one colour) per object, so each object becomes one coloured MeshPart in Roblox.
# Objects whose names start with "Top_" turn with the head; "Base_" ones are the fixed tripod.
import bpy, bmesh, math
from mathutils import Vector, Matrix

scene = bpy.data.scenes.get("TurretL1") or bpy.data.scenes.new("TurretL1")
bpy.context.window.scene = scene
for o in list(scene.collection.all_objects):
    bpy.data.objects.remove(o, do_unlink=True)

def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def mat(name, rgb, rough=0.55, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    col = [srgb_to_lin(v / 255) for v in rgb] + [1]
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = col
    return m

M = {
    "blue": mat("TurretBlue", (74, 172, 240), 0.45),
    "seam": mat("TurretSeam", (40, 112, 182), 0.6),
    "dark": mat("TurretDark", (56, 60, 70), 0.6),
    "darker": mat("TurretDarker", (38, 41, 49), 0.65),
    "grey": mat("TurretGrey", (150, 156, 166), 0.35, 0.3),
    "light": mat("TurretLight", (220, 224, 230), 0.5),
    "yellow": mat("TurretYellow", (252, 182, 32), 0.45),
    "red": mat("TurretRed", (250, 72, 72), 0.25, 0, 0.6),
}

def new_obj(name, material, build):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = False
    return ob

def bevel(ob, width=0.05, segments=1):
    mod = ob.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(40)
    return ob

def box(bm, size, mtx):
    r = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.transform(bm, matrix=mtx @ Matrix.Diagonal(Vector((size[0], size[1], size[2], 1))), verts=r["verts"])

def cyl(bm, radius, depth, mtx, segs=8, r2=None):
    r = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=r2 if r2 else radius, depth=depth)
    bmesh.ops.transform(bm, matrix=mtx, verts=r["verts"])

def T(x, y, z):
    return Matrix.Translation((x, y, z))

ALONG_Y = Matrix.Rotation(math.radians(90), 4, "X")  # cone axis Z -> Y
ALONG_X = Matrix.Rotation(math.radians(90), 4, "Y")  # cone axis Z -> X
HEAD = Vector((0, 0, 3.9))

# --- fixed tripod -------------------------------------------------------------------------------------------
def legs(bm):
    for i in range(3):
        a = math.radians(90 + i * 120)
        d = Vector((math.cos(a), math.sin(a), 0))
        foot = d * 2.25
        yaw = Matrix.Rotation(a - math.radians(90), 4, "Z")
        box(bm, (1.45, 1.6, 0.46), T(foot.x, foot.y, 0.23) @ yaw)  # foot
        base = d * 2.2 + Vector((0, 0, 0.46))
        top = d * 0.75 + Vector((0, 0, 2.3))
        axis = (top - base).normalized()
        mid = (base + top) / 2
        length = (top - base).length
        side = d.cross(axis).normalized()
        fwd = side.cross(axis).normalized()
        rot = Matrix((side, fwd, axis)).transposed().to_4x4()
        box(bm, (1.1, 0.95, length), T(*mid) @ rot)  # leg
        box(bm, (1.3, 1.1, 0.55), T(*(base + axis * 0.3)) @ rot)  # ankle block
        box(bm, (1.2, 1.0, 0.45), T(*(top - axis * 0.2)) @ rot)  # hip block
legs_ob = bevel(new_obj("Base_Legs", M["dark"], legs), 0.07)

def post(bm):
    cyl(bm, 0.62, 1.4, T(0, 0, 1.65), 12)
    cyl(bm, 0.85, 0.3, T(0, 0, 0.95), 12)
post_ob = bevel(new_obj("Base_Post", M["darker"], post), 0.05)

def leg_rivets(bm):
    for i in range(3):
        a = math.radians(90 + i * 120)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        for s in (-1, 1):
            for h in (1.2,):  # Ronaldo: fewer bolts
                p = d * (2.2 - (h - 0.46) * 0.79) + Vector((0, 0, h)) + side * s * 0.57
                cyl(bm, 0.09, 0.08, T(*p) @ Matrix.Rotation(math.atan2(side.y, side.x), 4, "Z") @ ALONG_X, 8)
bevel(new_obj("Base_Rivets", M["grey"], leg_rivets), 0.02)

# --- turning top ---------------------------------------------------------------------------------------------
def collar(bm):
    cyl(bm, 1.5, 0.62, T(0, 0, 2.62), 16)
collar_ob = bevel(new_obj("Top_Collar", M["dark"], collar), 0.06)

def collar_lip(bm):
    cyl(bm, 1.58, 0.14, T(0, 0, 2.95), 16)
    cyl(bm, 1.55, 0.12, T(0, 0, 2.3), 16)
new_obj("Top_CollarLip", M["darker"], collar_lip)

def collar_bolts(bm):
    for k in range(4):  # Ronaldo: fewer bolts
        a = k * math.pi / 2 + math.pi / 4
        p = Vector((math.cos(a) * 1.52, math.sin(a) * 1.52, 2.62))
        cyl(bm, 0.11, 0.1, T(*p) @ Matrix.Rotation(a, 4, "Z") @ ALONG_X, 8)
new_obj("Top_Bolts", M["grey"], collar_bolts)

def arrow(bm):
    # a light double arrow on the collar's +X face (under the sensor, as on the sheet)
    base = T(1.53, 0, 2.62)
    box(bm, (0.06, 0.85, 0.09), base)
    for s in (-1, 1):
        box(bm, (0.06, 0.24, 0.07), base @ T(0, s * 0.37, 0.06) @ Matrix.Rotation(math.radians(-35 * s), 4, "X"))
        box(bm, (0.06, 0.24, 0.07), base @ T(0, s * 0.37, -0.06) @ Matrix.Rotation(math.radians(35 * s), 4, "X"))
new_obj("Top_Arrow", M["light"], arrow)

def dome(bm):
    # faceted armour: every facet is a plate, inset so a groove runs between neighbouring plates
    r = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.36)
    bmesh.ops.transform(bm, matrix=T(*HEAD) @ Matrix.Diagonal((1, 1, 0.97, 1)), verts=r["verts"])
    faces = list(bm.faces)
    res = bmesh.ops.inset_individual(bm, faces=faces, thickness=0.045, depth=0.0)
    for f in faces:  # the plates themselves stand out from the grooves
        c = f.calc_center_median()
        n = (c - HEAD).normalized()
        bmesh.ops.translate(bm, vec=n * 0.07, verts=list(f.verts))
dome_ob = new_obj("Top_Dome", M["blue"], dome)

def dome_rivets(bm):
    # Ronaldo: fewer bolts - five rivets round the dome's middle, away from the sensor (+X) and the barrel (-Y)
    for deg in (60, 120, 160, 200, 300):
        a = math.radians(deg)
        n = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        pos = HEAD + n * 1.44
        rot = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
        cyl(bm, 0.08, 0.06, T(*pos) @ rot, 8)
new_obj("Top_Rivets", M["grey"], dome_rivets)

# (no top plate: Ronaldo wants the top to be just the round dome)

def sensor_ring(bm):
    cyl(bm, 0.62, 0.22, T(1.33, 0, HEAD.z) @ ALONG_X, 12)
bevel(new_obj("Top_SensorRing", M["dark"], sensor_ring), 0.04)

def sensor(bm):
    r = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.5)
    bmesh.ops.transform(bm, matrix=T(1.43, 0, HEAD.z), verts=r["verts"])
sensor_ob = new_obj("Top_Sensor", M["red"], sensor)
for p in sensor_ob.data.polygons:
    p.use_smooth = True

def barrel(bm):
    cyl(bm, 0.42, 1.8, T(0, -2.2, HEAD.z) @ ALONG_Y, 8)
bevel(new_obj("Top_Barrel", M["grey"], barrel), 0.03)

def barrel_base(bm):
    cyl(bm, 0.56, 0.4, T(0, -1.25, HEAD.z) @ ALONG_Y, 8)
bevel(new_obj("Top_BarrelBase", M["dark"], barrel_base), 0.04)

def tip(bm):
    cyl(bm, 0.56, 0.6, T(0, -3.12, HEAD.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
bevel(new_obj("Top_Tip", M["yellow"], tip), 0.06, 2)

def bore(bm):
    cyl(bm, 0.24, 0.1, T(0, -3.4, HEAD.z) @ ALONG_Y, 8)
new_obj("Top_Bore", M["darker"], bore)

# a camera-friendly view for checking
scene.render.resolution_x, scene.render.resolution_y = 900, 900
result = {o.name: len(o.data.polygons) for o in scene.collection.all_objects if o.type == "MESH"}
print(result)
