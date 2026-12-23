# blender -b -P buildings.py -- outdir
# Gritty building models for tug-of-war (visual only). Each model faces -Y (front), rests on Z=0,
# and uses named materials that GrittySkin re-skins in Godot.
import bpy, bmesh, sys, math, random
out = sys.argv[sys.argv.index("--") + 1]
random.seed(7)
mats = {}
def mat(name):
    if name not in mats:
        m = bpy.data.materials.new(name); m.use_nodes = True
        mats[name] = m
    return mats[name]

parts = []
def _fin(o, m, bevel):
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 1; b.limit_method = 'ANGLE'
    o.data.materials.append(mat(m))
    parts.append(o); return o
def box(m, c, s, rot=(0,0,0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
    o = bpy.context.object; o.scale = s; return _fin(o, m, bevel)
def cyl(m, c, r, h, rot=(0,0,0), seg=12, bevel=0.0, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=h, location=c, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r2, depth=h, location=c, rotation=rot)
    return _fin(bpy.context.object, m, bevel)
def sandbags(a, b, layers=3, z0=0.0):
    ax, ay = a; bx, by = b
    L = math.hypot(bx-ax, by-ay); ang = math.atan2(by-ay, bx-ax)
    n = max(1, int(L / 0.5))
    for k in range(layers):
        off = 0.25 if k % 2 else 0.0
        for i in range(n):
            t = (i * 0.5 + off + 0.25) / L
            if t > 1.0: continue
            x = ax + (bx-ax) * t; y = ay + (by-ay) * t
            box("Sandbag", (x, y, z0 + 0.08 + k * 0.15), (0.5, 0.3, 0.16), rot=(0, 0, ang + random.uniform(-0.08, 0.08)), bevel=0.05)
def crate(c, s=0.6, tarp=False):
    box("Canvas" if tarp else "Steel", (c[0], c[1], s/2), (s*1.3, s, s), rot=(0,0,random.uniform(-0.3,0.3)), bevel=0.03)
def drum(c):
    cyl("Container", (c[0], c[1], 0.45), 0.3, 0.9, seg=12)
def export(name, objs=None):
    bpy.ops.object.select_all(action='DESELECT')
    objs = objs if objs is not None else parts
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.object; j.name = name
    for p in j.data.polygons: p.use_smooth = False
    return j
def save(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_animations=False)
    tris = 0
    for o in objs:
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
    print("BUILT", path, tris)
def reset():
    global parts
    bpy.ops.wm.read_factory_settings(use_empty=True); mats.clear(); parts = []

# ---------------- Barracks: prefab concrete bunker (4.8 x 4.4 x 3.2) ----------------
reset()
box("Concrete", (0, 0, 0.12), (4.8, 4.4, 0.24), bevel=0.05)
box("Concrete", (0, 0.25, 1.4), (4.1, 3.4, 2.3), bevel=0.08)
for x in (-2.0, 2.0):  # buttresses
    box("Concrete", (x, -0.9, 1.0), (0.35, 0.9, 1.75), rot=(0.25, 0, 0), bevel=0.04)
box("Corrugated", (0, 0.2, 2.62), (4.5, 3.9, 0.07), rot=(0.06, 0, 0))
for x in (-2.15, 2.15):
    box("Steel", (x, 0.2, 2.6), (0.1, 3.9, 0.12))
box("Dark", (0, -1.47, 1.1), (1.1, 0.08, 1.8), bevel=0.0)
box("Steel", (0, -1.5, 2.05), (1.4, 0.12, 0.14))
for x in (-1.35, 1.35):
    box("Dark", (x, -1.47, 1.8), (0.8, 0.08, 0.16), bevel=0.0)
    box("Concrete", (x, -1.55, 1.68), (1.0, 0.18, 0.08))
box("Steel", (1.2, 1.2, 2.95), (0.8, 0.6, 0.5), bevel=0.03)          # AC unit
cyl("Dark", (1.2, 0.89, 2.95), 0.18, 0.04, rot=(math.pi/2, 0, 0), seg=10)
cyl("Steel", (-1.7, 1.5, 3.9), 0.03, 2.4, seg=6)                       # antenna
cyl("Steel", (-1.7, 1.5, 2.9), 0.12, 0.3, seg=8)
box("Steel", (-0.6, 1.2, 2.85), (0.9, 0.5, 0.3), bevel=0.02)            # generator box
sandbags((-2.3, -2.0), (-0.75, -2.0), 3)
sandbags((0.75, -2.0), (2.3, -2.0), 3)
sandbags((-2.35, -2.0), (-2.35, -1.0), 3)
crate((2.0, -1.0), 0.55, tarp=True); crate((2.05, -0.3), 0.45)
drum((-1.9, 1.95)); drum((-1.3, 2.05))
b = export("Barracks"); save(out + "/barracks.glb", [b])

# ---------------- Motor pool: open steel shed (5.2 x 4.6 x 3.0) ----------------
reset()
box("Concrete", (0, 0, 0.1), (5.2, 4.6, 0.2), bevel=0.04)
box("Concrete", (0, 1.95, 1.3), (5.0, 0.4, 2.2), bevel=0.05)
for x in (-2.4, 0.0, 2.4):
    for y in (-1.9, 1.7):
        box("Steel", (x, y, 1.35), (0.16, 0.16, 2.5), bevel=0.0)
    box("Steel", (x, -0.1, 2.6), (0.12, 3.9, 0.16), bevel=0.0)
box("Steel", (0, -1.9, 2.55), (5.0, 0.14, 0.16), bevel=0.0)
box("Corrugated", (0, -0.1, 2.75), (5.4, 4.4, 0.07), rot=(-0.07, 0, 0))
box("Canvas", (-2.5, 0.0, 1.35), (0.04, 3.4, 2.1), rot=(0, 0.04, 0), bevel=0.0)
box("Steel", (1.4, 1.5, 0.55), (1.8, 0.6, 0.9), bevel=0.02)            # workbench
box("Steel", (1.4, 1.6, 1.4), (1.6, 0.06, 0.8), bevel=0.0)              # tool board
for i, (x, y) in enumerate([(-1.8, 1.4), (-1.2, 1.5), (-1.5, 0.9)]):
    drum((x, y))
for k in range(4):
    cyl("Dark", (2.2, -1.4, 0.15 + k * 0.28), 0.42, 0.26, seg=14)      # tyre stack
    cyl("Steel", (2.2, -1.4, 0.15 + k * 0.28), 0.22, 0.27, seg=10)
box("Dark", (-0.3, -0.4, 0.205), (2.0, 2.6, 0.01), bevel=0.0)           # oil-stained bay
box("Steel", (-0.3, -0.4, 0.35), (0.25, 2.4, 0.3), bevel=0.0)           # ramp rails
box("Steel", (0.5, -0.4, 0.35), (0.25, 2.4, 0.3), bevel=0.0)
m = export("MotorPool"); save(out + "/motor_pool.glb", [m])

# ---------------- Turret: plinth and sandbags; head exported separately ----------------
reset()
cyl("Concrete", (0, 0, 0.55), 0.78, 1.1, seg=8, bevel=0.03)
cyl("Concrete", (0, 0, 1.2), 0.62, 0.2, seg=8)
cyl("Steel", (0, 0, 1.45), 0.35, 0.3, seg=12)
for i in range(10):
    a = i / 10 * math.tau
    for k in range(2):
        box("Sandbag", (math.cos(a + k*0.3) * 1.0, math.sin(a + k*0.3) * 1.0, 0.08 + k * 0.15), (0.5, 0.3, 0.16), rot=(0, 0, a + math.pi/2 + k*0.3), bevel=0.05)
base = export("TurretBase"); save(out + "/turret_base.glb", [base])
reset()
# Head origin = pivot (1.8 m up in the scene); barrels toward -Y.
box("Container", (0, 0.1, 0.1), (0.95, 1.1, 0.55), bevel=0.05)
box("Steel", (0, 0.1, 0.42), (0.7, 0.8, 0.1), bevel=0.02)
box("Container", (0, -0.5, 0.05), (1.05, 0.15, 0.6), rot=(-0.3, 0, 0), bevel=0.03)  # mantlet
for x in (-0.18, 0.18):
    cyl("Steel", (x, -1.05, 0.08), 0.055, 1.1, rot=(math.pi/2, 0, 0), seg=8)
    cyl("Dark", (x, -1.62, 0.08), 0.07, 0.12, rot=(math.pi/2, 0, 0), seg=8)
box("Steel", (0.62, 0.2, 0.05), (0.25, 0.5, 0.35), bevel=0.02)          # ammo can
box("Dark", (0, -0.3, 0.3), (0.4, 0.04, 0.08), bevel=0.0)                # vision slit
head = export("TurretHead"); save(out + "/turret_head.glb", [head])

# ---------------- Supply post: container and pallets (4.4 x 4.0 x 2.6) ----------------
reset()
box("Concrete", (0, 0, 0.08), (4.4, 4.0, 0.16), bevel=0.03)
box("Container", (-0.4, 0.8, 1.25), (3.4, 2.0, 2.2), bevel=0.04)
box("Dark", (-2.11, 0.8, 1.25), (0.02, 1.8, 2.0), bevel=0.0)
for y in (0.35, 1.25):
    box("Steel", (-2.13, y, 1.25), (0.04, 0.06, 2.0), bevel=0.0)
for k in range(4):  # pallets of crates
    x = 0.9 + (k % 2) * 0.9; y = -1.1 - (k // 2) * 0.0
    box("Canvas", (x, -1.2, 0.12), (0.8, 0.9, 0.1), bevel=0.0)
for (x, y, s) in [(0.9, -1.2, 0.6), (1.8, -1.2, 0.6), (0.9, -1.25, 0.5), (1.75, -1.15, 0.45)]:
    box("Steel" if s > 0.55 else "Canvas", (x, y, 0.2 + s/2 + (0.6 if s < 0.55 else 0)), (s*1.2, s, s), rot=(0,0,random.uniform(-0.2,0.2)), bevel=0.03)
cyl("Canvas", (-1.2, -1.3, 0.35), 0.55, 1.6, rot=(0, math.pi/2, 0), seg=12)   # fuel bladder
for x in (1.9, 1.3): drum((x, 0.2))
box("Steel", (0.6, -0.15, 1.2), (0.06, 0.06, 2.0), bevel=0.0)          # lamp pole
supply = export("Supply"); save(out + "/supply.glb", [supply])

# ---------------- Shield generator (3.5 x 3.1 x 3.5) ----------------
reset()
cyl("Concrete", (0, 0, 0.12), 1.7, 0.24, seg=8, bevel=0.03)
cyl("Steel", (0, 0, 0.9), 0.75, 1.3, seg=16)
for i in range(8):
    a = i / 8 * math.tau
    box("Container", (math.cos(a) * 0.78, math.sin(a) * 0.78, 0.9), (0.14, 0.3, 1.4), rot=(0, 0, a), bevel=0.02)
cyl("Container", (0, 0, 1.7), 0.9, 0.3, seg=16)
cyl("Steel", (0, 0, 2.2), 0.25, 0.8, seg=10)
cyl("Steel", (0, 0, 2.75), 0.65, 0.2, seg=16, r2=0.2)
for i in range(3):
    a = i / 3 * math.tau + 0.4
    box("Steel", (math.cos(a) * 1.2, math.sin(a) * 1.2, 0.45), (0.5, 0.35, 0.5), rot=(0,0,a), bevel=0.02)
    cyl("Dark", (math.cos(a) * 0.95, math.sin(a) * 0.95, 0.3), 0.06, 0.6, rot=(0, math.pi/2, a), seg=6)
shield = export("Shield"); save(out + "/shield.glb", [shield])

# ---------------- Player base: command blockhouse (11 x 9.4 x 6.8) ----------------
reset()
box("Concrete", (0, 0, 0.15), (11, 9.4, 0.3), bevel=0.06)
box("Concrete", (0, 0.6, 2.2), (8.6, 6.4, 3.8), bevel=0.12)
box("Concrete", (0, 0.9, 4.6), (6.2, 4.6, 1.2), bevel=0.1)
for x in (-4.4, 4.4):
    box("Concrete", (x, -1.6, 1.4), (0.6, 2.2, 2.6), rot=(0.3, 0, 0), bevel=0.05)
box("Dark", (0, -2.62, 1.3), (2.2, 0.1, 2.3), bevel=0.0)
box("Steel", (0, -2.7, 2.6), (2.8, 0.2, 0.25))
for x in (-2.8, 2.8):
    box("Dark", (x, -2.62, 2.9), (1.6, 0.1, 0.22), bevel=0.0)
    box("Concrete", (x, -2.75, 2.76), (1.9, 0.3, 0.1))
box("Corrugated", (2.5, 1.4, 5.3), (2.6, 2.6, 0.07))
cyl("Steel", (-2.0, 1.6, 7.2), 0.06, 4.6, seg=6)                     # mast
for z in (5.8, 6.8, 7.8):
    box("Steel", (-2.0, 1.6, z), (0.9, 0.04, 0.04), bevel=0.0)
cyl("Steel", (1.2, 0.6, 5.6), 0.7, 0.12, rot=(0.8, 0, 0.5), seg=16)   # dish
cyl("Steel", (1.2, 0.6, 5.3), 0.06, 0.5, seg=6)
box("Container", (-4.2, 3.6, 1.35), (2.4, 1.6, 2.4), bevel=0.04)      # containers
box("Container", (4.1, 3.7, 1.35), (2.5, 1.5, 2.4), rot=(0,0,0.06), bevel=0.04)
sandbags((-5.3, -4.4), (-1.6, -4.4), 3)
sandbags((1.6, -4.4), (5.3, -4.4), 3)
sandbags((-5.3, -4.4), (-5.3, -1.0), 3)
sandbags((5.3, -4.4), (5.3, -1.0), 3)
for (x, y) in [(-4.6, -2.6), (4.5, -2.4), (3.8, -3.2)]: crate((x, y), 0.6, tarp=(x > 0))
for (x, y) in [(-3.8, -3.3), (-3.2, -3.5)]: drum((x, y))
box("Banner", (2.9, -2.68, 4.0), (0.9, 0.04, 1.3), bevel=0.0)
bp = export("BasePlayer"); save(out + "/base_player.glb", [bp])

# ---------------- Enemy base: the Called's stepped keep with a needle spire (11 x 8 x 17.6) ----------------
reset()
box("Stone", (0, 0, 0.2), (11, 8, 0.4), bevel=0.05)
box("Stone", (0, 0.3, 1.6), (9.4, 6.6, 2.6), bevel=0.08)
box("Stone", (0, 0.5, 3.8), (7.2, 5.0, 2.0), bevel=0.08)
box("Stone", (0, 0.7, 5.6), (4.8, 3.4, 1.8), bevel=0.06)
for x in (-4.0, 4.0):
    box("Stone", (x, -2.2, 2.0), (1.4, 1.6, 4.0), bevel=0.06)          # front towers
    box("Stone", (x, -2.2, 4.2), (1.0, 1.2, 0.5), bevel=0.04)
    box("Dark", (x, -3.02, 2.6), (0.18, 0.04, 1.2), bevel=0.0)
cyl("Stone", (0, 0.7, 9.0), 0.9, 5.0, seg=4, r2=0.4, rot=(0, 0, math.pi/4))   # spire base
cyl("Stone", (0, 0.7, 14.3), 0.38, 5.6, seg=4, r2=0.02, rot=(0, 0, math.pi/4)) # needle
box("Dark", (0, -2.82, 1.4), (2.0, 0.1, 2.4), bevel=0.0)
box("Steel", (0, -2.9, 2.75), (2.6, 0.14, 0.2))
for x in (-1.6, 1.6):
    box("Banner", (x, -2.9, 3.1), (0.8, 0.04, 2.6), bevel=0.0)          # dark red banners
box("Banner", (0, -1.95, 5.0), (1.4, 0.04, 1.8), bevel=0.0)
for x in (-2.5, -1.5, 1.5, 2.5):
    box("Stone", (x, -3.6, 0.6), (0.6, 0.6, 0.8), bevel=0.04)           # bollards
be = export("BaseEnemy"); save(out + "/base_enemy.glb", [be])
