# blender -b -P soldier.py -- out.glb
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix
out = sys.argv[sys.argv.index("--")+1]
# VARIANT=sect: the sect's Linekeeper. Clean and uniform: full white helmet with a dark visor, white
# chest and shoulder plates, crimson collar, cuffs and armband, no pack, no wraps or respirator.
# White marks rank: troops wear charcoal helmets and plates (HelmetDark); VARIANT=officer wears a white
# coat, helmet and plates; VARIANT=commander (the Proctor) is an officer with a white cloak and a crest.
import os
variant = os.environ.get("VARIANT", "")
commander = variant == "commander"
officer = variant in ("officer", "commander")
sect = variant in ("sect", "officer", "commander")
# VARIANT=hero: the player's hero at normal soldier size, told apart by outline and one color:
# bareheaded, a long brown leather coat worn open, an amber scarf with a tail down the back, a light radio pack.
hero = variant == "hero"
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
wrap = mat("Wrap",(0.4,0.36,0.28),0.95); lens = mat("Lens",(0.05,0.05,0.05),0.2,0.3)
gun = mat("Gunmetal",(0.06,0.06,0.065),0.45,0.6); acc = mat("Accent",(1,0.55,0.1),0.5)
scarf_m = wrap
if hero:
    fab = mat("Duster",(0.24,0.15,0.08),0.7); scarf_m = mat("Scarf",(0.75,0.45,0.1),0.9)
    hair = mat("Hair",(0.05,0.04,0.035),0.75)
if officer:
    fab = mat("FabricWhite",(0.85,0.85,0.83))
elif sect:
    helm = mat("HelmetDark",(0.2,0.2,0.22),0.4)

# Continuous body from a skin-modifier skeleton (no floating segments), filled out.
sk_v = [(0,0,0.98),(0,0,1.15),(0,0,1.33),(0,0,1.45),(0,0,1.56),
        (0.2,0,1.43),(0.22,0,1.18),(0.22,-0.02,0.95),
        (-0.2,0,1.43),(-0.22,0,1.18),(-0.22,-0.02,0.95),
        (0.1,0,0.92),(0.105,-0.01,0.52),(0.105,0.01,0.12),
        (-0.1,0,0.92),(-0.105,-0.01,0.52),(-0.105,0.01,0.12)]
sk_e = [(0,1),(1,2),(2,3),(3,4),(3,5),(5,6),(6,7),(3,8),(8,9),(9,10),(0,11),(11,12),(12,13),(0,14),(14,15),(15,16)]
sk_r = [(0.16,0.11),(0.15,0.105),(0.18,0.12),(0.16,0.11),(0.055,0.055),
        (0.075,0.075),(0.066,0.066),(0.05,0.05),(0.075,0.075),(0.066,0.066),(0.05,0.05),
        (0.09,0.095),(0.07,0.072),(0.055,0.058),(0.09,0.095),(0.07,0.072),(0.055,0.058)]
me = bpy.data.meshes.new("SkinBody"); me.from_pydata(sk_v, sk_e, [])
body = bpy.data.objects.new("Body", me); scn.collection.objects.link(body)
body.modifiers.new("skin","SKIN")
for i,r in enumerate(sk_r): me.skin_vertices[0].data[i].radius = r
me.skin_vertices[0].data[0].use_root = True
ss = body.modifiers.new("ss","SUBSURF"); ss.levels = 1; ss.render_levels = 1
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = body; body.select_set(True)
for m in list(body.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
body.data.materials.append(fab); body.data.materials.append(fab2)
for p in body.data.polygons:
    if p.center.z < 1.0: p.material_index = 1

# Long field coat: tapered tube from the shoulders to below the knee, split at the back hem.
import bmesh as _bm
cm = bpy.data.meshes.new("Coat"); bm = _bm.new()
rings = [(1.47,0.19),(1.36,0.215),(1.16,0.19),(1.0,0.195),(0.82,0.215),(0.62,0.235),(0.48,0.25)]
if hero:  # longer and flared, so it swings
    rings = rings[:-1] + [(0.48,0.26),(0.32,0.29)]
N = 14; rows = []
for z,r in rings:
    row = []
    for k in range(N):
        t = 2*math.pi*k/N
        row.append(bm.verts.new((r*math.sin(t), -r*0.74*math.cos(t), z)))
    rows.append(row)
for j in range(len(rows)-1):
    for k in range(N):
        # leave a front slit below the waist so the stride reads
        if (j >= 3 or hero) and k == 0: continue  # the hero wears it open
        bm.faces.new((rows[j][k], rows[j][(k+1)%N], rows[j+1][(k+1)%N], rows[j+1][k]))
bm.to_mesh(cm); bm.free()
coat = bpy.data.objects.new("CoatObj", cm); scn.collection.objects.link(coat)
sol = coat.modifiers.new("sol","SOLIDIFY"); sol.thickness = 0.018; sol.offset = 1
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = coat; coat.select_set(True)
bpy.ops.object.modifier_apply(modifier="sol")
coat.data.materials.append(fab)
for p in coat.data.polygons: p.use_smooth = True
# Hood bunched behind the neck and a scarf wrap.
bpy.ops.mesh.primitive_torus_add(major_radius=0.08, minor_radius=0.045, major_segments=12, minor_segments=6, location=(0,0.0,1.53))
scarf = bpy.context.object; scarf.data.materials.append(scarf_m)
if hero:
    scarf.scale = (1.45, 1.35, 1.2); bpy.ops.object.transform_apply(scale=True)
    hood = None
elif sect:
    # A tight crimson collar instead of the bunched hood and scarf.
    scarf.scale = (1.0, 0.95, 0.55); bpy.ops.object.transform_apply(scale=True)
    hood = None
else:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1, location=(0,0.11,1.52))
    hood = bpy.context.object; hood.scale = (0.13,0.07,0.07); bpy.ops.object.transform_apply(scale=True); hood.data.materials.append(wrap)
for o in (body, coat):
    pass
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True); coat.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
# Coat follows the torso and only half follows the legs; never the arms.
def _fix_coat():
    gi = {g.index: g.name for g in coat.vertex_groups}
    for g in ("spine","hips","chest"):
        if g not in [v.name for v in coat.vertex_groups]: coat.vertex_groups.new(name=g)
    names = {g.name: g for g in coat.vertex_groups}
    for v in coat.data.vertices:
        w = {coat.vertex_groups[e.group].name: e.weight for e in v.groups}
        nw = {}
        for n, x in w.items():
            if n.startswith(("upperarm","forearm","neck","head")): continue
            if n.startswith(("shin","foot")): n = "thigh" + n[n.index("."):]
            if n.startswith("thigh"): x *= 0.55 if v.co.z < 0.9 else 0.2
            nw[n] = nw.get(n, 0) + x
        tot = sum(nw.values())
        body_w = 1.0 - min(tot, 1.0) if any(k.startswith("thigh") for k in nw) else 0
        if tot < 1e-4: nw = {"spine" if v.co.z > 1.05 else "hips": 1.0}
        elif body_w > 0: nw["hips"] = nw.get("hips",0) + body_w
        tot = sum(nw.values())
        for g in coat.vertex_groups: g.remove([v.index])
        for n, x in nw.items(): names[n].add([v.index], x/tot, 'REPLACE')
_fix_coat()
if commander:
    # Cloak: the back two thirds of a wide tube from the shoulders almost to the ground, open at
    # the front, hung from the chest above the waist and the hips below it.
    km = bpy.data.meshes.new("Cloak"); bm = _bm.new()
    crings = [(1.5,0.22),(1.42,0.27),(1.2,0.29),(0.9,0.32),(0.6,0.36),(0.2,0.41)]
    M = 12; crow = []
    for z, r in crings:
        row = []
        for k in range(M + 1):
            t = math.pi * 0.28 + (2 * math.pi - 0.56 * math.pi) * k / M
            row.append(bm.verts.new((r * math.sin(t), -r * 0.8 * math.cos(t) + 0.03, z)))
        crow.append(row)
    for j in range(len(crow) - 1):
        for k in range(M):
            bm.faces.new((crow[j][k], crow[j][k+1], crow[j+1][k+1], crow[j+1][k]))
    bm.to_mesh(km); bm.free()
    cloak = bpy.data.objects.new("CloakObj", km); scn.collection.objects.link(cloak)
    cs = cloak.modifiers.new("sol","SOLIDIFY"); cs.thickness = 0.02; cs.offset = 1
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = cloak; cloak.select_set(True)
    bpy.ops.object.modifier_apply(modifier="sol")
    cloak.data.materials.append(fab)
    for p in cloak.data.polygons: p.use_smooth = True
    am = cloak.modifiers.new("arm","ARMATURE"); am.object = rig; cloak.parent = rig
    gc = cloak.vertex_groups.new(name="chest"); gh = cloak.vertex_groups.new(name="hips")
    for v in cloak.data.vertices:
        u = max(0.0, min(1.0, (v.co.z - 0.9) / 0.4))
        gc.add([v.index], u, 'REPLACE'); gh.add([v.index], 1.0 - u, 'REPLACE')
    parts.append(cloak)
for o in (o for o in (scarf, hood) if o is not None):
    vg = o.vertex_groups.new(name="chest"); vg.add(range(len(o.data.vertices)), 1.0, 'REPLACE'); parts.append(o)

def P(kind, bn, loc, half, m, **kw):
    if kind == "cyl": half = (half[0], half[1], half[2]*2)
    elif kind == "box": half = tuple(h*2 for h in half)
    return part(kind, bn, loc, half, m, **kw)
for s,x in (("L",0.105),("R",-0.105)):
    P("box","shin."+s,(x,-0.065,0.52),(0.05,0.028,0.055),gear,bevel=0.006)                  # knee pad
    P("box","foot."+s,(x,-0.045,0.065),(0.06,0.13,0.06),boot,bevel=0.025)                  # boot
    P("cyl","shin."+s,(x,0.005,0.16),(0.062,0.065,0.06),boot)                              # boot cuff
    if not sect:
        P("cyl","shin."+s,(x,0.0,0.3),(0.074,0.076,0.035),wrap)                            # puttee wrap
P("box","hips",(0,-0.02,1.03),(0.2,0.14,0.03),gear)                                         # belt over coat
for x in (-0.13,0.13): P("box","hips",(x,-0.1,1.0),(0.04,0.03,0.05),fab2)                  # belt pouches
if sect:
    P("box","chest",(0,-0.045,1.31),(0.205,0.155,0.16),helm,bevel=0.04)                     # white chest plate
    P("box","chest",(0,-0.2,1.43),(0.15,0.012,0.02),wrap)                                    # crimson trim
else:
    P("box","chest",(0,-0.04,1.3),(0.2,0.15,0.14),gear,bevel=0.03)                          # plate carrier
for x in (-0.09,0,0.09): P("box","chest",(x,-0.2,1.24),(0.037,0.03,0.06),fab2,bevel=0.01)  # mag pouches
if hero:
    P("box","chest",(0.075,-0.17,1.33),(0.05,0.015,0.15),scarf_m,rot=(-0.15,0,0.12),bevel=0.01) # scarf tail
    P("box","chest",(0,0.2,1.24),(0.12,0.06,0.12),fab2,bevel=0.03)                          # radio pack
    P("cyl","chest",(0.09,0.24,1.55),(0.006,0.006,0.3),gun,seg=5)                           # antenna
    P("box","chest",(0,0.265,1.24),(0.07,0.006,0.01),acc)                                   # faction strobe
elif not sect:
    P("box","chest",(0,0.19,1.27),(0.16,0.09,0.19),fab2,bevel=0.04)                         # pack
    P("cyl","chest",(0,0.19,1.5),(0.06,0.06,0.15),wrap,rot=(0,math.pi/2,0),seg=10)          # bedroll
    P("cyl","chest",(0.11,0.24,1.62),(0.006,0.006,0.25),gun,seg=5)                          # antenna
    P("box","chest",(0,0.285,1.3),(0.09,0.006,0.01),acc)                                    # faction strobe
elif commander:
    for s_,x in (("L",0.2),("R",-0.2)):
        P("box","upperarm."+s_,(x*1.08,0.0,1.47),(0.11,0.12,0.035),helm,bevel=0.02)       # pauldron
    P("box","head",(0,0.0,1.79),(0.016,0.15,0.04),helm,bevel=0.008)                       # crest
    P("box","head",(0,0.0,1.825),(0.02,0.13,0.012),wrap)                                  # crest stripe
    P("box","chest",(0,0.13,1.46),(0.23,0.05,0.04),wrap,bevel=0.02)                       # cloak clasp roll
P("sph","head",(0,-0.01,1.655),(0.08,0.095,0.097),skin,seg=12)
if sect:
    P("sph","head",(0,0.0,1.675),(0.118,0.13,0.125),helm,seg=16)                            # full helmet
    P("box","head",(0,-0.112,1.675),(0.085,0.02,0.022),lens,bevel=0.008)                    # visor band
    P("box","head",(0,-0.1,1.595),(0.06,0.03,0.03),helm,bevel=0.01)                         # jaw guard
    P("box","head",(0,-0.125,1.59),(0.03,0.006,0.012),gear)                                 # vent
elif hero:
    P("sph","head",(0,0.005,1.69),(0.088,0.102,0.08),hair,seg=14)                           # cropped hair
    P("box","head",(0,-0.085,1.725),(0.07,0.012,0.014),gear)                                # goggles pushed up
    for x in (-0.035,0.035):
        P("cyl","head",(x,-0.095,1.725),(0.022,0.022,0.012),lens,rot=(math.pi/2,0,0),seg=10)
    P("box","head",(0.088,-0.01,1.65),(0.012,0.025,0.03),gear)                              # headset
else:
    P("sph","head",(0,0.005,1.705),(0.115,0.13,0.09),helm,seg=16)                            # helmet
    P("cyl","head",(0,0.005,1.668),(0.12,0.135,0.008),helm,seg=16)                           # brim
    P("box","head",(0,-0.095,1.605),(0.06,0.04,0.045),gear,bevel=0.006)                     # respirator
    for x in (-0.065,0.065):
        P("cyl","head",(x,-0.1,1.585),(0.025,0.025,0.03),gear,rot=(math.pi/2,0,x*6),seg=8)  # filters
        P("cyl","head",(x*0.62,-0.098,1.68),(0.027,0.027,0.018),lens,rot=(math.pi/2,0,0),seg=10) # goggles
    P("box","head",(0,-0.105,1.68),(0.075,0.01,0.012),gear)                                 # goggle strap front
for s,x in (("L",0.215),("R",-0.215)):
    P("box","upperarm."+s,(x*1.03,0,1.42),(0.075,0.085,0.05),helm if sect else fab,bevel=0.03) # shoulder flap / plate
    P("cyl","forearm."+s,(x*1.03,-0.015,1.0),(0.065,0.065,0.03),wrap,seg=10)               # cuff wrap
    P("box","forearm."+s,(x*1.03,-0.03,0.92),(0.04,0.045,0.05),gear,bevel=0.006)           # glove
if sect:
    P("cyl","upperarm.L",(0.222,0,1.3),(0.062,0.062,0.025),wrap,seg=10)                      # crimson armband
for sx in (1,-1):
    P("box","chest",(0.07*sx,-0.13,1.38),(0.022,0.008,0.16),gear,rot=(0,0.0,0.35*sx))   # harness straps
P("box","chest",(0.0,-0.2,1.33),(0.06,0.02,0.035),fab2,bevel=0.005)                       # radio pouch
P("box","chest",(0.12,0.0,1.25),(0.006,0.2,0.012),gear,rot=(0.9,0,0))                      # rifle sling
P("box","chest",(-0.09,-0.36,1.2),(0.024,0.25,0.04),gun,bevel=0.008)                        # rifle body
P("box","chest",(-0.09,-0.25,1.12),(0.018,0.025,0.055),gun)                                 # magazine
P("box","chest",(-0.09,-0.04,1.18),(0.02,0.08,0.045),gun,bevel=0.01)                        # stock
P("cyl","chest",(-0.09,-0.7,1.21),(0.012,0.012,0.1),gun,rot=(math.pi/2,0,0),seg=8)          # barrel
P("box","chest",(-0.09,-0.36,1.255),(0.016,0.06,0.02),gun)                                  # optic
P("box","chest",(-0.09,-0.52,1.2),(0.03,0.08,0.035),wrap)                                   # wrapped handguard

bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    o.select_set(True)
coat.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body
for o in [coat] + parts:
    for m in list(o.modifiers):
        if m.type == 'ARMATURE': o.modifiers.remove(m)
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
tri = 0; body.data.calc_loop_triangles(); print((variant or "soldier").upper() + " TRIS", len(body.data.loop_triangles))
