# Claude (Nov 19 2026): Brainrot Rush level-4 twin turret from Ronaldo's TURRET - LEVEL 4 "DUAL TURRET" sheet, built in its own scene "TurretL4".
# Level 3 plus a second, smaller blue turret head on the upper swivel: its own collar with a double arrow, red eye, cyan
# lights, barrel and yellow banded muzzle. "Top_" objects turn with the lower head, "Top2_" objects with the upper head.
# Units: 1 Blender unit = 1 Roblox stud (GLB imports 1 m -> 1 stud). Z is up; the barrel points to -Y.
# One material (one colour) per object, so each object becomes one coloured MeshPart in Roblox.
# Objects whose names start with "Top_" turn with the head; "Base_" ones are the fixed tripod.
import bpy, bmesh, math
from mathutils import Vector, Matrix

scene = bpy.data.scenes.get("TurretL4") or bpy.data.scenes.new("TurretL4")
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
    "gold": mat("TurretGold", (250, 176, 28), 0.4),
    "cyan": mat("TurretCyan", (60, 236, 255), 0.3, 0, 2.0),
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

# --- fixed tripod: reinforced legs with yellow stripes --------------------------------------------------------
def legs(bm):
    for i in range(3):
        a = math.radians(90 + i * 120)
        d = Vector((math.cos(a), math.sin(a), 0))
        foot = d * 2.35
        yaw = Matrix.Rotation(a - math.radians(90), 4, "Z")
        box(bm, (2.0, 2.1, 0.55), T(foot.x, foot.y, 0.27) @ yaw)  # extra-wide foot
        box(bm, (1.55, 1.6, 0.28), T(foot.x, foot.y, 0.66) @ yaw)  # foot step
        base = d * 2.25 + Vector((0, 0, 0.6))
        top = d * 0.8 + Vector((0, 0, 2.3))
        axis = (top - base).normalized()
        mid = (base + top) / 2
        length = (top - base).length
        side = d.cross(axis).normalized()
        fwd = side.cross(axis).normalized()
        rot = Matrix((side, fwd, axis)).transposed().to_4x4()
        box(bm, (1.3, 1.1, length), T(*mid) @ rot)  # thick leg
        box(bm, (1.45, 1.25, 0.55), T(*(top - axis * 0.25)) @ rot)  # hip armour
legs_ob = bevel(new_obj("Base_Legs", M["dark"], legs), 0.08)

def leg_stripes(bm):
    # reinforced joints: a gold bracket wrapped round the top of each leg and a gold plate at the knee
    for i in range(3):
        a = math.radians(90 + i * 120)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * 2.25 + Vector((0, 0, 0.6))
        top = d * 0.8 + Vector((0, 0, 2.3))
        axis = (top - base).normalized()
        side = d.cross(axis).normalized()
        fwd = side.cross(axis).normalized()
        rot = Matrix((side, fwd, axis)).transposed().to_4x4()
        length = (top - base).length
        box(bm, (1.42, 1.22, 0.24), T(*(base + axis * length * 0.72)) @ rot)  # bracket round the leg
        box(bm, (0.9, 0.08, 0.5), T(*(base + axis * length * 0.35 - fwd * 0.56)) @ rot)  # knee plate
new_obj("Base_Stripes", M["gold"], leg_stripes)

def post(bm):
    cyl(bm, 0.7, 1.5, T(0, 0, 1.6), 8)
    cyl(bm, 0.95, 0.3, T(0, 0, 0.85), 8)
bevel(new_obj("Base_Post", M["darker"], post), 0.05)

def post_band(bm):
    cyl(bm, 0.74, 0.16, T(0, 0, 1.05), 8)
new_obj("Base_PostBand", M["gold"], post_band)

def leg_rivets(bm):  # few bolts: one per leg side
    for i in range(3):
        a = math.radians(90 + i * 120)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        for s in (-1, 1):
            p = d * 1.85 + Vector((0, 0, 1.15)) + side * s * 0.67
            cyl(bm, 0.1, 0.08, T(*p) @ Matrix.Rotation(math.atan2(side.y, side.x), 4, "Z") @ ALONG_X, 8)
new_obj("Base_Rivets", M["grey"], leg_rivets)

# --- turning top ---------------------------------------------------------------------------------------------
def collar(bm):
    cyl(bm, 1.62, 0.66, T(0, 0, 2.66), 8)
bevel(new_obj("Top_Collar", M["dark"], collar), 0.06)

def collar_trim(bm):  # gold bands above and below the collar
    cyl(bm, 1.68, 0.12, T(0, 0, 3.0), 8)
    cyl(bm, 1.66, 0.12, T(0, 0, 2.32), 8)
new_obj("Top_CollarTrim", M["gold"], collar_trim)

def collar_bolts(bm):  # four bolts
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        p = Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, 2.66))
        cyl(bm, 0.12, 0.1, T(*p) @ Matrix.Rotation(a, 4, "Z") @ ALONG_X, 8)
new_obj("Top_Bolts", M["grey"], collar_bolts)

def arrow(bm):
    base = T(1.6, 0, 2.66)
    box(bm, (0.06, 0.9, 0.1), base)
    for s in (-1, 1):
        box(bm, (0.06, 0.26, 0.08), base @ T(0, s * 0.4, 0.07) @ Matrix.Rotation(math.radians(-35 * s), 4, "X"))
        box(bm, (0.06, 0.26, 0.08), base @ T(0, s * 0.4, -0.07) @ Matrix.Rotation(math.radians(35 * s), 4, "X"))
new_obj("Top_Arrow", M["light"], arrow)

def dome(bm):
    # reinforced armour: bigger, thicker plates with deeper grooves than level 1
    r = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.42)
    bmesh.ops.transform(bm, matrix=T(*HEAD) @ Matrix.Diagonal((1, 1, 0.95, 1)), verts=r["verts"])
    faces = list(bm.faces)
    bmesh.ops.inset_individual(bm, faces=faces, thickness=0.06, depth=0.0)
    for f in faces:
        n = (f.calc_center_median() - HEAD).normalized()
        bmesh.ops.translate(bm, vec=n * 0.12, verts=list(f.verts))
new_obj("Top_Dome", M["blue"], dome)

def dome_rivets(bm):  # a few bolts only
    for deg in (70, 130, 200, 290):
        a = math.radians(deg)
        n = Vector((math.cos(a), math.sin(a), 0.2)).normalized()
        cyl(bm, 0.09, 0.07, T(*(HEAD + n * 1.55)) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4(), 8)
new_obj("Top_Rivets", M["grey"], dome_rivets)

def lights(bm):  # two cyan lights above the sensor
    for s in (-1, 1):
        n = Vector((0.82, s * 0.3, 0.5)).normalized()
        pos = HEAD + n * 1.5
        rot = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
        box(bm, (0.36, 0.2, 0.12), T(*pos) @ rot)
bevel(new_obj("Top_Lights", M["cyan"], lights), 0.04)

def light_frames(bm):
    for s in (-1, 1):
        n = Vector((0.82, s * 0.3, 0.5)).normalized()
        pos = HEAD + n * 1.46
        rot = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
        box(bm, (0.46, 0.3, 0.12), T(*pos) @ rot)
new_obj("Top_LightFrames", M["darker"], light_frames)

def sensor_armour(bm):  # octagonal armoured frame round the sensor
    cyl(bm, 0.8, 0.36, T(1.38, 0, HEAD.z) @ ALONG_X @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
bevel(new_obj("Top_SensorRing", M["dark"], sensor_armour), 0.06)

def sensor_rim(bm):
    cyl(bm, 0.64, 0.38, T(1.42, 0, HEAD.z) @ ALONG_X @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
new_obj("Top_SensorRim", M["darker"], sensor_rim)

def sensor(bm):
    r = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.52)
    bmesh.ops.transform(bm, matrix=T(1.52, 0, HEAD.z), verts=r["verts"])
sensor_ob = new_obj("Top_Sensor", M["red"], sensor)
for p in sensor_ob.data.polygons:
    p.use_smooth = True

# upgraded barrel: grey barrel, dark armoured sleeve with two gold bands, hollow gold muzzle
def barrel_base(bm):
    cyl(bm, 0.62, 0.45, T(0, -1.35, HEAD.z) @ ALONG_Y, 8)
bevel(new_obj("Top_BarrelBase", M["dark"], barrel_base), 0.05)

def barrel(bm):
    cyl(bm, 0.42, 0.8, T(0, -1.9, HEAD.z) @ ALONG_Y, 8)
new_obj("Top_Barrel", M["grey"], barrel)

def sleeve(bm):
    cyl(bm, 0.58, 1.3, T(0, -2.9, HEAD.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
bevel(new_obj("Top_Sleeve", M["dark"], sleeve), 0.05)

def bands(bm):
    for y in (-2.55, -3.0):
        cyl(bm, 0.63, 0.16, T(0, y, HEAD.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
new_obj("Top_Bands", M["gold"], bands)

def tip(bm):
    # a hollow octagonal muzzle: an octagon ring (outer 0.66, inner 0.4), 0.4 long
    r = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.66, radius2=0.66, depth=0.42)
    inner = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.4, radius2=0.4, depth=0.42)
    verts = r["verts"] + inner["verts"]
    # close the front and back with rings between the outer and inner octagons
    def ring(z):
        o = sorted([v for v in r["verts"] if abs(v.co.z - z) < 1e-4], key=lambda v: math.atan2(v.co.y, v.co.x))
        i = sorted([v for v in inner["verts"] if abs(v.co.z - z) < 1e-4], key=lambda v: math.atan2(v.co.y, v.co.x))
        for k in range(8):
            bm.faces.new((o[k], o[(k + 1) % 8], i[(k + 1) % 8], i[k]))
    ring(0.21)
    ring(-0.21)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=T(0, -3.74, HEAD.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), verts=verts)
bevel(new_obj("Top_Tip", M["gold"], tip), 0.04)

def bore(bm):
    cyl(bm, 0.42, 0.1, T(0, -3.6, HEAD.z) @ ALONG_Y, 8)
new_obj("Top_Bore", M["darker"], bore)

# --- upper swivel and the second turret head --------------------------------------------------------------------
MOUNT_Z = HEAD.z + 1.45
def mount(bm):  # the lower head's top plate the swivel sits on (turns with the lower head)
    cyl(bm, 0.98, 0.42, T(0, 0, MOUNT_Z), 8)
bevel(new_obj("Top_Mount", M["dark"], mount), 0.05)

def mount_band(bm):
    cyl(bm, 1.03, 0.13, T(0, 0, MOUNT_Z - 0.05), 8)
    for k in range(4):  # gold brackets down onto the dome
        a = k * math.pi / 2 + math.pi / 4
        p = Vector((math.cos(a) * 0.95, math.sin(a) * 0.95, MOUNT_Z - 0.32))
        box(bm, (0.2, 0.3, 0.32), T(*p) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(-25), 4, "Y"))
new_obj("Top_MountBand", M["gold"], mount_band)

S = 0.68  # the upper head is a smaller copy of the lower one
SW_Z = MOUNT_Z + 0.5  # upper swivel collar centre
HEAD2 = Vector((0, 0, SW_Z + 0.3 + 1.42 * S * 0.95))

def collar2(bm):
    cyl(bm, 1.12, 0.48, T(0, 0, SW_Z), 8)
bevel(new_obj("Top2_Collar", M["dark"], collar2), 0.05)

def collar2_trim(bm):
    cyl(bm, 1.17, 0.1, T(0, 0, SW_Z + 0.25), 8)
    cyl(bm, 1.15, 0.1, T(0, 0, SW_Z - 0.25), 8)
new_obj("Top2_CollarTrim", M["gold"], collar2_trim)

def collar2_bolts(bm):
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        p = Vector((math.cos(a) * 1.11, math.sin(a) * 1.11, SW_Z))
        cyl(bm, 0.09, 0.08, T(*p) @ Matrix.Rotation(a, 4, "Z") @ ALONG_X, 8)
new_obj("Top2_Bolts", M["grey"], collar2_bolts)

def arrow2(bm):
    base = T(1.12, 0, SW_Z)
    box(bm, (0.06, 0.66, 0.08), base)
    for s in (-1, 1):
        box(bm, (0.06, 0.2, 0.06), base @ T(0, s * 0.29, 0.05) @ Matrix.Rotation(math.radians(-35 * s), 4, "X"))
        box(bm, (0.06, 0.2, 0.06), base @ T(0, s * 0.29, -0.05) @ Matrix.Rotation(math.radians(35 * s), 4, "X"))
new_obj("Top2_Arrow", M["light"], arrow2)

def dome2(bm):
    r = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.42 * S)
    bmesh.ops.transform(bm, matrix=T(*HEAD2) @ Matrix.Diagonal((1, 1, 0.95, 1)), verts=r["verts"])
    faces = list(bm.faces)
    bmesh.ops.inset_individual(bm, faces=faces, thickness=0.05, depth=0.0)
    for f in faces:
        n = (f.calc_center_median() - HEAD2).normalized()
        bmesh.ops.translate(bm, vec=n * 0.09, verts=list(f.verts))
new_obj("Top2_Dome", M["blue"], dome2)

def dome2_top(bm):  # a small dark cap with two bolts on top of the upper dome
    cyl(bm, 0.5, 0.16, T(0, 0, HEAD2.z + 1.42 * S * 0.95 + 0.02), 8)
bevel(new_obj("Top2_Cap", M["darker"], dome2_top), 0.03)

def dome2_rivets(bm):
    for x in (-0.28, 0.28):
        cyl(bm, 0.08, 0.07, T(x, 0, HEAD2.z + 1.42 * S * 0.95 + 0.12), 8)
    for deg in (110, 250):
        a = math.radians(deg)
        n = Vector((math.cos(a), math.sin(a), 0.2)).normalized()
        cyl(bm, 0.07, 0.06, T(*(HEAD2 + n * 1.55 * S)) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4(), 8)
new_obj("Top2_Rivets", M["grey"], dome2_rivets)

def lights2(bm):
    for s in (-1, 1):
        n = Vector((0.82, s * 0.3, 0.5)).normalized()
        box(bm, (0.28, 0.15, 0.1), T(*(HEAD2 + n * 1.5 * S)) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4())
bevel(new_obj("Top2_Lights", M["cyan"], lights2), 0.03)

def light2_frames(bm):
    for s in (-1, 1):
        n = Vector((0.82, s * 0.3, 0.5)).normalized()
        box(bm, (0.36, 0.23, 0.1), T(*(HEAD2 + n * 1.46 * S)) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4())
new_obj("Top2_LightFrames", M["darker"], light2_frames)

def sensor2_ring(bm):
    cyl(bm, 0.8 * S, 0.3, T(1.38 * S, 0, HEAD2.z) @ ALONG_X @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
bevel(new_obj("Top2_SensorRing", M["dark"], sensor2_ring), 0.05)

def sensor2_rim(bm):
    cyl(bm, 0.64 * S, 0.32, T(1.42 * S, 0, HEAD2.z) @ ALONG_X @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
new_obj("Top2_SensorRim", M["darker"], sensor2_rim)

def sensor2(bm):
    r = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.52 * S)
    bmesh.ops.transform(bm, matrix=T(1.52 * S, 0, HEAD2.z), verts=r["verts"])
s2 = new_obj("Top2_Sensor", M["red"], sensor2)
for p in s2.data.polygons:
    p.use_smooth = True

def barrel2_base(bm):
    cyl(bm, 0.46, 0.36, T(0, -1.0, HEAD2.z) @ ALONG_Y, 8)
bevel(new_obj("Top2_BarrelBase", M["dark"], barrel2_base), 0.04)

def barrel2(bm):
    cyl(bm, 0.3, 0.7, T(0, -1.45, HEAD2.z) @ ALONG_Y, 8)
new_obj("Top2_Barrel", M["grey"], barrel2)

def sleeve2(bm):
    cyl(bm, 0.42, 0.95, T(0, -2.22, HEAD2.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
bevel(new_obj("Top2_Sleeve", M["dark"], sleeve2), 0.04)

def bands2(bm):
    for y in (-1.98, -2.32):
        cyl(bm, 0.46, 0.12, T(0, y, HEAD2.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), 8)
new_obj("Top2_Bands", M["gold"], bands2)

def tip2(bm):
    r = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.48, radius2=0.48, depth=0.32)
    inner = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.29, radius2=0.29, depth=0.32)
    verts = r["verts"] + inner["verts"]
    def ring(z):
        o = sorted([v for v in r["verts"] if abs(v.co.z - z) < 1e-4], key=lambda v: math.atan2(v.co.y, v.co.x))
        i = sorted([v for v in inner["verts"] if abs(v.co.z - z) < 1e-4], key=lambda v: math.atan2(v.co.y, v.co.x))
        for k in range(8):
            bm.faces.new((o[k], o[(k + 1) % 8], i[(k + 1) % 8], i[k]))
    ring(0.16)
    ring(-0.16)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=T(0, -2.86, HEAD2.z) @ ALONG_Y @ Matrix.Rotation(math.radians(22.5), 4, "Z"), verts=verts)
bevel(new_obj("Top2_Tip", M["gold"], tip2), 0.03)

def bore2(bm):
    cyl(bm, 0.3, 0.08, T(0, -2.76, HEAD2.z) @ ALONG_Y, 8)
new_obj("Top2_Bore", M["darker"], bore2)

print("HEAD2_Z", round(HEAD2.z, 3), "TIP2_Y", -2.86)
result = {o.name: len(o.data.polygons) for o in scene.collection.all_objects if o.type == "MESH"}
print(result)
