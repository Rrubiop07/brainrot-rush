# Claude (Nov 21 2026, Ronaldo's REGULAR / MEDIC / TRAPPER counter picture): the display pieces for the Classes &
# Upgrades counters, each in its own scene. 1 Blender unit = 1 stud, Z up, the customer side is -Y.
# One material per object; the object name's first word (before "_") is the colour key Studio paints it with
# (the importer drops colours): Wood, WoodDark, Bolt, Steel, Dark, Green, Cream, Red, Pink, Cyan, Cap, Yellow,
# Copper, Chrome, Grey.
#   ShopBarricade - the Regular counter's wooden barricade (the turret next to it is the game's own turret model)
#   ShopMedkit    - the Medic counter's open first-aid kit: bandage rolls, a pink and a blue vial, lid with the cross
#   ShopTesla     - the Trapper counter's two tesla coils on their yellow base and the spike strip
import bpy, bmesh, math
from mathutils import Vector, Matrix

def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

PALETTE = {
    "Wood": (214, 132, 58), "WoodDark": (150, 84, 40), "Bolt": (196, 200, 206), "Steel": (150, 156, 166),
    "Dark": (58, 62, 70), "Green": (72, 176, 52), "Cream": (246, 236, 208), "Red": (214, 56, 50),
    "Pink": (240, 70, 120), "Cyan": (70, 190, 240), "Cap": (40, 40, 44), "Yellow": (250, 196, 30),
    "Copper": (204, 110, 50), "Chrome": (214, 218, 226), "Grey": (150, 150, 140),
}
MATS = {}
def mat(key):
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.get("Shop" + key) or bpy.data.materials.new("Shop" + key)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    col = [srgb_to_lin(v / 255) for v in PALETTE[key]] + [1]
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = 0.3 if key in ("Chrome", "Copper") else 0.55
    b.inputs["Metallic"].default_value = 0.6 if key in ("Chrome", "Copper", "Steel", "Bolt") else 0.0
    m.diffuse_color = col
    MATS[key] = m
    return m

def scene_for(name):
    sc = bpy.data.scenes.get(name) or bpy.data.scenes.new(name)
    for o in list(sc.collection.all_objects):
        bpy.data.objects.remove(o, do_unlink=True)
    return sc

def T(x, y, z):
    return Matrix.Translation((x, y, z))
RX = lambda d: Matrix.Rotation(math.radians(d), 4, "X")
RY = lambda d: Matrix.Rotation(math.radians(d), 4, "Y")
RZ = lambda d: Matrix.Rotation(math.radians(d), 4, "Z")

def box(bm, size, mtx):
    r = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.transform(bm, matrix=mtx @ Matrix.Diagonal(Vector((size[0], size[1], size[2], 1))), verts=r["verts"])

def cyl(bm, radius, depth, mtx, segs=12, r2=None):
    r = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=r2 if r2 is not None else radius, depth=depth)
    bmesh.ops.transform(bm, matrix=mtx, verts=r["verts"])

def ball(bm, radius, mtx):
    r = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=radius)
    bmesh.ops.transform(bm, matrix=mtx, verts=r["verts"])

def obj(sc, name, build, bevel=0.0):
    key = name.split("_")[0]
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    me.materials.append(mat(key))
    if bevel > 0:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(40)
    return ob

ALONG_Y = RX(90)
ALONG_X = RY(90)

# --- REGULAR: wooden barricade ----------------------------------------------------------------------------------
sc = scene_for("ShopBarricade")
def posts(bm):
    for x in (-0.95, 0.95):
        box(bm, (0.5, 0.5, 2.5), T(x, 0.15, 1.25))
obj(sc, "WoodDark_Posts", posts, 0.06)
def feet(bm):
    for x in (-0.95, 0.95):
        box(bm, (0.75, 1.5, 0.3), T(x, 0.15, 0.15))
obj(sc, "WoodDark_Feet", feet, 0.05)
def planks(bm):
    box(bm, (2.9, 0.32, 0.72), T(0.05, -0.2, 1.75) @ RY(-4))
    box(bm, (2.9, 0.32, 0.72), T(0, -0.2, 0.9) @ RY(3))
obj(sc, "Wood_Planks", planks, 0.07)
def plank_bolts(bm):
    for z, tilt in ((1.75, -4), (0.9, 3)):
        for x in (-1.15, 1.15):
            zz = z + math.tan(math.radians(-tilt)) * x
            cyl(bm, 0.11, 0.1, T(x, -0.39, zz) @ ALONG_Y, 10)
obj(sc, "Bolt_Planks", plank_bolts)
def post_caps(bm):
    for x in (-0.95, 0.95):
        box(bm, (0.56, 0.56, 0.12), T(x, 0.15, 2.52))
obj(sc, "Wood_PostCaps", post_caps, 0.03)

# --- MEDIC: open first-aid kit ------------------------------------------------------------------------------------
sc = scene_for("ShopMedkit")
W, D, H = 4.0, 2.5, 1.35  # case outside
Z0 = 0.45  # on its feet
def case_shell(bm):
    box(bm, (W, D, 0.22), T(0, 0, Z0 + 0.11))  # floor
    box(bm, (W, 0.25, H), T(0, -D / 2 + 0.125, Z0 + H / 2))  # front wall
    box(bm, (W, 0.25, H), T(0, D / 2 - 0.125, Z0 + H / 2))  # back wall
    for x in (-W / 2 + 0.125, W / 2 - 0.125):
        box(bm, (0.25, D, H), T(x, 0, Z0 + H / 2))
obj(sc, "Cream_Case", case_shell, 0.08)
def case_rim(bm):
    box(bm, (W + 0.12, 0.3, 0.2), T(0, -D / 2 + 0.1, Z0 + H))
    box(bm, (W + 0.12, 0.3, 0.2), T(0, D / 2 - 0.1, Z0 + H))
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        box(bm, (0.3, D, 0.2), T(x, 0, Z0 + H))
    box(bm, (W + 0.12, D + 0.12, 0.22), T(0, 0, Z0 + 0.12))  # green base band
obj(sc, "Green_Rim", case_rim, 0.05)
def divider(bm):
    box(bm, (0.14, D - 0.4, H * 0.8), T(0.55, 0, Z0 + H * 0.45))
obj(sc, "Green_Divider", divider, 0.03)
def latch(bm):
    box(bm, (0.9, 0.18, 0.7), T(0, -D / 2 - 0.04, Z0 + H * 0.55))
    box(bm, (0.5, 0.2, 0.3), T(0, -D / 2 - 0.1, Z0 + H * 0.55))
obj(sc, "Green_Latch", latch, 0.04)
def kit_feet(bm):
    for x in (-W / 2 + 0.5, W / 2 - 0.5):
        box(bm, (0.5, D * 0.75, 0.45), T(x, 0, Z0 / 2))
obj(sc, "Grey_Feet", kit_feet, 0.05)
# lid: hinged at the back top edge, standing up and leaning back a little
HINGE = T(0, D / 2 - 0.05, Z0 + H) @ RX(-100)
LW, LD, LT = W, D * 1.05, 0.3
def lid_outer(bm):
    box(bm, (LW, LD, LT), HINGE @ T(0, -LD / 2, LT / 2))
obj(sc, "Cream_Lid", lid_outer, 0.1)
def lid_panel(bm):
    box(bm, (LW - 0.5, LD - 0.5, 0.08), HINGE @ T(0, -LD / 2, -0.03))
obj(sc, "Green_LidPanel", lid_panel, 0.05)
def lid_cross(bm):
    box(bm, (1.1, 0.34, 0.06), HINGE @ T(0, -LD / 2, -0.09))
    box(bm, (0.34, 1.1, 0.06), HINGE @ T(0, -LD / 2, -0.09))
obj(sc, "Cream_Cross", lid_cross, 0.02)
def handle(bm):
    top = HINGE @ T(0, -LD, LT / 2)
    box(bm, (1.5, 0.22, 0.22), top @ T(0, -0.42, 0))
    for x in (-0.7, 0.7):
        box(bm, (0.2, 0.45, 0.2), top @ T(x, -0.2, 0))
obj(sc, "Cream_Handle", handle, 0.05)
def handle_clips(bm):
    top = HINGE @ T(0, -LD, LT / 2)
    for x in (-0.7, 0.7):
        box(bm, (0.42, 0.18, 0.4), top @ T(x, -0.02, 0))
obj(sc, "Green_Clips", handle_clips, 0.03)
# contents
def bandages(bm):
    for x in (-1.25, -0.4):
        cyl(bm, 0.55, 1.6, T(x, 0, Z0 + 1.0) @ ALONG_Y, 16)
obj(sc, "Cream_Bandages", bandages, 0.04)
def bandage_bands(bm):
    for x in (-1.25, -0.4):
        cyl(bm, 0.57, 0.32, T(x, -0.15, Z0 + 1.0) @ ALONG_Y, 16)
obj(sc, "Red_Bands", bandage_bands)
def vial(bm, x):
    box(bm, (0.55, 0.55, 1.2), T(x, 0.05, Z0 + 0.82))
obj(sc, "Pink_Vial", lambda bm: vial(bm, 1.0), 0.08)
obj(sc, "Cyan_Vial", lambda bm: vial(bm, 1.6), 0.08)
def vial_caps(bm):
    for x in (1.0, 1.6):
        cyl(bm, 0.22, 0.32, T(x, 0.05, Z0 + 1.58), 12)
obj(sc, "Cap_Caps", vial_caps, 0.03)

# --- TRAPPER: tesla coils + spike strip -------------------------------------------------------------------------------
sc = scene_for("ShopTesla")
def coil(prefix_x, scale, sc):
    x, s = prefix_x, scale
    return x, s
COILS = ((-1.6, 0.0, 1.0), (0.55, 0.45, 0.8))  # x, y, scale
def coil_blocks(bm):
    for x, y, s in COILS:
        box(bm, (1.9 * s, 1.7 * s, 0.7 * s), T(x, y, 0.35 * s))  # dark block
obj(sc, "Dark_Blocks", coil_blocks, 0.06)
def coil_yellow(bm):
    for x, y, s in COILS:
        box(bm, (2.3 * s, 1.5 * s, 0.6 * s), T(x, y, 0.9 * s))  # yellow base
        cyl(bm, 0.75 * s, 0.35 * s, T(x, y, 1.38 * s), 8)  # lower collar
        cyl(bm, 0.62 * s, 0.32 * s, T(x, y, 2.95 * s), 8)  # top collar
obj(sc, "Yellow_Bases", coil_yellow, 0.05)
def coil_plate(bm):
    x, y, s = COILS[0]
    box(bm, (1.0, 0.12, 0.5), T(x, y - 0.8, 0.9))
obj(sc, "Dark_Plate", coil_plate, 0.03)
def bolt_sign(bm):
    x, y, s = COILS[0]
    base = T(x, y - 0.88, 0.9)
    box(bm, (0.16, 0.05, 0.3), base @ T(0.05, 0, 0.1) @ RY(-25))
    box(bm, (0.16, 0.05, 0.3), base @ T(-0.05, 0, -0.1) @ RY(-25))
    box(bm, (0.22, 0.05, 0.08), base)
obj(sc, "Yellow_Bolt", bolt_sign)
def copper(bm):
    for x, y, s in COILS:
        n = 6
        for i in range(n):
            z = (1.62 + i * 0.2) * s
            cyl(bm, 0.5 * s, 0.13 * s, T(x, y, z), 16)
obj(sc, "Copper_Rings", copper, 0.03)
def core(bm):
    for x, y, s in COILS:
        cyl(bm, 0.36 * s, 1.5 * s, T(x, y, 2.15 * s), 12)
obj(sc, "Dark_Cores", core)
def rods(bm):
    for x, y, s in COILS:
        cyl(bm, 0.1 * s, 0.45 * s, T(x, y, 3.3 * s), 8)
obj(sc, "Steel_Rods", rods)
def balls(bm):
    for x, y, s in COILS:
        ball(bm, 0.42 * s, T(x, y, 3.7 * s))
obj(sc, "Chrome_Balls", balls)
def strip(bm):
    box(bm, (2.1, 1.0, 0.32), T(2.45, -0.8, 0.16))
obj(sc, "Dark_Strip", strip, 0.05)
def strip_rails(bm):
    for y in (-0.92, -0.08):
        box(bm, (2.2, 0.14, 0.2), T(2.45, y - 0.3, 0.24))
obj(sc, "Steel_StripRails", strip_rails, 0.02)
def spikes(bm):
    for i in range(3):
        cyl(bm, 0.36, 0.9, T(1.8 + i * 0.65, -0.8, 0.77), 4, 0.0)
obj(sc, "Yellow_Spikes", spikes)

for name in ("ShopBarricade", "ShopMedkit", "ShopTesla"):
    s = bpy.data.scenes[name]
    print(name, len([o for o in s.objects if o.type == "MESH"]))
