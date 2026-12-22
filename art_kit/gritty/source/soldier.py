# blender -b -P soldier.py -- out.glb
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.fps = 30

# --- armature (Y forward in Blender = -Z in Godot after export? glTF: Blender -Y forward -> we model facing -Y) ---
arm_data = bpy.data.armatures.new("Rig")
rig = bpy.data.objects.new("Soldier", arm_data)
scn.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
B = {}
def bone(name, head, tail, parent=None):
    b = arm_data.edit_bones.new(name); b.head = head; b.tail = tail
    if parent: b.parent = B[parent]
    B[name] = b
bone("hips",(0,0,0.98),(0,0,1.08))
bone("spine",(0,0,1.08),(0,0,1.32),"hips")
bone("chest",(0,0,1.32),(0,0,1.5),"spine")
bone("neck",(0,0,1.5),(0,0,1.58),"chest")
bone("head",(0,0,1.58),(0,0,1.8),"neck")
for s,x in (("L",0.19),("R",-0.19)):
    bone("upperarm."+s,(x,0,1.46),(x*1.05,0,1.18),"chest")
    bone("forearm."+s,(x*1.05,0,1.18),(x*1.05,-0.02,0.94),"upperarm."+s)
    bone("thigh."+s,(x*0.5,0,0.96),(x*0.52,0,0.52),"hips")
    bone("shin."+s,(x*0.52,0,0.52),(x*0.52,0.02,0.09),"thigh."+s)
    bone("foot."+s,(x*0.52,0.02,0.09),(x*0.52,-0.14,0.03),"shin."+s)
bpy.ops.object.mode_set(mode='OBJECT')

mats = {}
def mat(name, rgb, rough=0.85, metal=0.0):
    if name in mats: return mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb, 1); p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    mats[name] = m; return m

parts = []
def part(kind, bone_name, loc, size, material, rot=(0,0,0), bevel=0.02, subdiv=0, seg=10):
    if kind == "box":
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
        o = bpy.context.object; o.scale = size
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=1, depth=1, location=loc, rotation=rot)
        o = bpy.context.object; o.scale = size
    elif kind == "sph":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(4,seg//2), radius=1, location=loc, rotation=rot)
        o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0 and kind != "sph":
        m = o.modifiers.new("b","BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = 'ANGLE'
    if subdiv:
        m = o.modifiers.new("s","SUBSURF"); m.levels = subdiv; m.render_levels = subdiv
    o.data.materials.append(material)
    vg = o.vertex_groups.new(name=bone_name); vg.add(range(len(o.data.vertices)), 1.0, 'REPLACE')
    parts.append(o); return o

# Palette (player fatigues; Godot swaps for the sect).
fab = mat("Fabric", (0.33,0.31,0.25)); fab2 = mat("FabricDark",(0.2,0.2,0.17))
gear = mat("Gear", (0.16,0.16,0.14)); skin = mat("Skin",(0.42,0.3,0.24),0.7)
boot = mat("Boots",(0.09,0.08,0.07)); helm = mat("Helmet",(0.27,0.27,0.22),0.7)
gun = mat("Gunmetal",(0.06,0.06,0.065),0.45,0.6); acc = mat("Accent",(1,0.55,0.1),0.5)

# Continuous body from a skin-modifier skeleton (no floating segments).
sk_v = [(0,0,0.98),(0,0,1.15),(0,0,1.33),(0,0,1.45),(0,0,1.56),            # 0-4 pelvis..neck
        (0.19,0,1.44),(0.21,0,1.18),(0.21,-0.02,0.95),                       # 5-7 arm L
        (-0.19,0,1.44),(-0.21,0,1.18),(-0.21,-0.02,0.95),                    # 8-10 arm R
        (0.095,0,0.92),(0.1,-0.01,0.52),(0.1,0.01,0.12),                     # 11-13 leg L
        (-0.095,0,0.92),(-0.1,-0.01,0.52),(-0.1,0.01,0.12)]                  # 14-16 leg R
sk_e = [(0,1),(1,2),(2,3),(3,4),(3,5),(5,6),(6,7),(3,8),(8,9),(9,10),(0,11),(11,12),(12,13),(0,14),(14,15),(15,16)]
sk_r = [(0.15,0.1),(0.135,0.09),(0.165,0.105),(0.14,0.09),(0.05,0.05),
        (0.06,0.06),(0.047,0.047),(0.037,0.037),(0.06,0.06),(0.047,0.047),(0.037,0.037),
        (0.08,0.085),(0.058,0.06),(0.045,0.048),(0.08,0.085),(0.058,0.06),(0.045,0.048)]
me = bpy.data.meshes.new("SkinBody"); me.from_pydata(sk_v, sk_e, [])
body = bpy.data.objects.new("Body", me); scn.collection.objects.link(body)
body.modifiers.new("skin","SKIN")
for i,r in enumerate(sk_r): me.skin_vertices[0].data[i].radius = r
me.skin_vertices[0].data[0].use_root = True
ss = body.modifiers.new("ss","SUBSURF"); ss.levels = 1; ss.render_levels = 1
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = body; body.select_set(True)
for m in list(body.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
body.data.materials.append(fab)
# Darker trousers below the belt.
fi = len(body.data.materials); body.data.materials.append(fab2)
for p in body.data.polygons:
    if p.center.z < 1.0: p.material_index = 1
body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')

# Gear on top (rigid to one bone each). Sizes are half-extents.
def P(kind, bn, loc, half, m, **kw):
    if kind == "cyl": half = (half[0], half[1], half[2]*2)
    elif kind == "box": half = tuple(h*2 for h in half)
    return part(kind, bn, loc, half, m, **kw)
for s,x in (("L",0.1),("R",-0.1)):
    P("box","thigh."+s,(x+(0.07 if s=="L" else -0.07),-0.01,0.72),(0.025,0.055,0.07),gear)   # cargo pocket
    P("box","shin."+s,(x,-0.06,0.52),(0.045,0.025,0.05),gear)                              # knee pad
    P("box","foot."+s,(x,-0.04,0.06),(0.055,0.12,0.055),boot,bevel=0.02)                   # boot
    P("cyl","shin."+s,(x,0.005,0.15),(0.055,0.058,0.05),boot)                              # boot cuff
P("box","hips",(0,0,1.02),(0.165,0.11,0.025),gear)                                          # belt
P("box","chest",(0,-0.02,1.3),(0.17,0.12,0.13),gear,bevel=0.025)                            # plate carrier
for x in (-0.08,0,0.08): P("box","chest",(x,-0.15,1.24),(0.032,0.025,0.055),fab2)          # mag pouches
P("box","chest",(0,0.15,1.28),(0.14,0.07,0.17),fab2,bevel=0.03)                             # pack
P("box","chest",(0,0.15,1.47),(0.12,0.06,0.035),gear)
P("box","chest",(0,0.225,1.3),(0.08,0.006,0.008),acc)                                       # faction strobe
P("sph","head",(0,-0.01,1.66),(0.09,0.105,0.105),skin,seg=12)
P("sph","head",(0,0.005,1.705),(0.12,0.135,0.095),helm,seg=14)
P("cyl","head",(0,0.005,1.665),(0.125,0.14,0.008),helm,seg=16)
P("box","head",(0,-0.112,1.68),(0.07,0.012,0.016),acc)                                      # visor strip
P("box","head",(0,-0.09,1.75),(0.02,0.025,0.02),gear)
for s,x in (("L",0.2),("R",-0.2)):
    P("sph","upperarm."+s,(x,0,1.43),(0.07,0.07,0.065),fab2,seg=10)                         # shoulder pad
    P("sph","forearm."+s,(x*1.05,-0.025,0.92),(0.04,0.045,0.045),gear,seg=8)                # glove
P("box","chest",(-0.09,-0.36,1.2),(0.018,0.25,0.032),gun,bevel=0.006)                    # rifle body
P("box","chest",(-0.09,-0.26,1.13),(0.014,0.02,0.045),gun)                               # magazine
P("box","chest",(-0.09,-0.06,1.19),(0.016,0.07,0.035),gun)                                 # stock
P("cyl","chest",(-0.09,-0.68,1.205),(0.009,0.009,0.08),gun,rot=(math.pi/2,0,0),seg=8)   # barrel
P("box","chest",(-0.09,-0.36,1.245),(0.012,0.05,0.015),gun)                              # optic

bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    o.select_set(True)
body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
for p in body.data.polygons: p.use_smooth = True

# --- Animations ---
def act(name, frames, keys):
    a = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = a
    for pb in rig.pose.bones: pb.rotation_mode = 'XYZ'
    for f, pose in keys:
        for pb in rig.pose.bones:
            pb.rotation_euler = pose.get(pb.name,(0,0,0)); pb.location = (0,0,0)
            pb.keyframe_insert("rotation_euler", frame=f)
        rig.pose.bones["hips"].location = pose.get("_hips_loc",(0,0,0))
        rig.pose.bones["hips"].keyframe_insert("location", frame=f)
    a.use_fake_user = True
    trk = rig.animation_data.nla_tracks.new(); trk.name = name
    trk.strips.new(name, 1, a)
    rig.animation_data.action = None
    return a

d = math.radians
# Rifle-ready arms (aim forward-low): upperarm pitched forward, forearm bent.
armsR = {"upperarm.R":(d(-22),0,d(-8)),"forearm.R":(d(-78),0,d(-10)),"upperarm.L":(d(-48),0,d(18)),"forearm.L":(d(-50),0,d(40))}
def pose(phase):
    s = math.sin(phase); c = math.cos(phase)
    p = dict(armsR)
    p["thigh.L"]=(d(32*s),0,0); p["thigh.R"]=(d(-32*s),0,0)
    p["shin.L"]=(d(max(0,-40*math.sin(phase+0.9))),0,0); p["shin.R"]=(d(max(0,40*math.sin(phase+0.9))),0,0)
    p["spine"]=(d(-8),0,d(3*s)); p["chest"]=(0,0,d(-4*s))
    p["_hips_loc"]=(0,0,0.03*abs(c))
    return p
walk = [(1+i*4, pose(i*math.pi/4*1.0)) for i in range(9)]  # 32 frames ~1.07 s per cycle
act("Walk", 32, walk)
idle = [(1, dict(armsR, spine=(d(-3),0,0))), (30, dict(armsR, spine=(d(-5),0,0), chest=(d(-2),0,0))), (60, dict(armsR, spine=(d(-3),0,0)))]
act("Idle", 60, idle)
fire = [(1, dict(armsR, spine=(d(-6),0,0))), (3, dict(armsR, spine=(d(-2),0,0), chest=(d(4),0,0))), (8, dict(armsR, spine=(d(-6),0,0)))]
act("Fire", 8, fire)

bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_nla_strips=True, export_force_sampling=True, export_animation_mode='NLA_TRACKS')
tri = 0; body.data.calc_loop_triangles(); print("SOLDIER TRIS", len(body.data.loop_triangles))
