import bpy, bmesh, sys, math
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
mats={}
def mat(name, rgb, rough=0.7, metal=0.3):
    if name in mats: return mats[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; p=m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value=(*rgb,1); p.inputs["Roughness"].default_value=rough; p.inputs["Metallic"].default_value=metal
    mats[name]=m; return m
paint=mat("Paint",(0.34,0.31,0.24)); dark=mat("Dark",(0.08,0.08,0.075),0.8,0.4); tire=mat("Tire",(0.04,0.04,0.04),0.95,0)
glass=mat("Glass",(0.02,0.03,0.035),0.1,0.5); lamp=mat("Lamp",(1,0.95,0.85),0.3,0); acc=mat("Accent",(1,0.55,0.1),0.5,0)
objs=[]
def from_profile(name, prof_yz, half_w, m, bevel=0.04):
    # prof: list of (y,z) around the side silhouette; extrude in x
    me=bpy.data.meshes.new(name); bm=bmesh.new()
    L=[bm.verts.new((-half_w,y,z)) for y,z in prof_yz]; R=[bm.verts.new((half_w,y,z)) for y,z in prof_yz]
    n=len(prof_yz)
    bm.faces.new(L[::-1]); bm.faces.new(R)
    for i in range(n):
        j=(i+1)%n; bm.faces.new((L[i],L[j],R[j],R[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); scn.collection.objects.link(o); o.data.materials.append(m)
    b=o.modifiers.new("b","BEVEL"); b.width=bevel; b.segments=2; b.limit_method='ANGLE'
    objs.append(o); return o
def box(loc,size,m,rot=(0,0,0),bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=size
    bpy.ops.object.transform_apply(scale=True,rotation=True,location=False)
    if bevel: b=o.modifiers.new("b","BEVEL"); b.width=bevel; b.segments=1
    o.data.materials.append(m); objs.append(o); return o
def cyl(loc,r,depth,m,rot=(0,math.pi/2,0),seg=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg,radius=r,depth=depth,location=loc,rotation=rot); o=bpy.context.object
    o.data.materials.append(m); objs.append(o); return o
# Hull side profile (y forward is -y), length ~6.6 m
prof=[(-3.3,0.75),(-3.05,1.55),(-2.0,2.05),(2.9,2.15),(3.3,1.9),(3.3,0.8),(2.6,0.55),(-2.6,0.55)]
from_profile("Hull",prof,1.2,paint,0.06)
# Upper side slopes / sponsons
for s in (-1,1):
    box((s*1.3,0.1,1.35),(0.18,5.4,0.75),paint,bevel=0.04)
    for k,y in enumerate((-2.3,-0.9,0.9,2.3)):
        cyl((s*1.32,y,0.55),0.55,0.42,tire,seg=18)
        cyl((s*1.55,y,0.55),0.3,0.04,dark,seg=12)
    box((s*1.45,-1.5,1.75),(0.12,0.9,0.4),dark)  # stowage bins
    box((s*1.45,1.4,1.75),(0.12,1.2,0.4),dark)
    box((s*1.0,-3.2,1.1),(0.18,0.06,0.1),lamp,bevel=0)  # headlights
# Roof gear
box((0,0.6,2.25),(1.6,2.0,0.12),dark)
cyl((0.55,1.7,2.25),0.32,0.12,dark,rot=(0,0,0))  # hatch
cyl((-0.6,-1.5,2.2),0.28,0.1,dark,rot=(0,0,0))
# Turret (remote weapon station) as separate object so Godot can rotate it
turret=[]
def tbox(*a,**k): o=box(*a,**k); objs.remove(o); turret.append(o); return o
def tcyl(*a,**k): o=cyl(*a,**k); objs.remove(o); turret.append(o); return o
tcyl((0,0,2.35),0.55,0.2,dark,rot=(0,0,0),seg=20)
tbox((0,0.05,2.65),(0.9,1.1,0.45),paint,bevel=0.05)
tbox((0,-0.55,2.72),(0.5,0.3,0.28),dark)
tcyl((0,-1.6,2.72),0.06,1.9,dark,rot=(math.pi/2,0,0),seg=10)
tcyl((0,-2.55,2.72),0.1,0.25,dark,rot=(math.pi/2,0,0),seg=10)
tbox((0.42,-0.3,2.95),(0.18,0.22,0.16),glass)
tbox((-0.3,0.5,2.92),(0.25,0.05,0.04),acc,bevel=0)
tcyl((-0.4,0.55,3.6),0.012,1.3,dark,rot=(0,0,0),seg=5)  # antenna
def join(lst,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in lst:
        bpy.context.view_layer.objects.active=o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    for o in lst: o.select_set(True)
    bpy.context.view_layer.objects.active=lst[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=name
    for p in o.data.polygons: p.use_smooth=False
    return o
hull=join(objs,"Hull"); tur=join(turret,"Turret")
# pivot turret at its ring
bpy.context.scene.cursor.location=(0,0,2.35); bpy.context.view_layer.objects.active=tur
bpy.ops.object.select_all(action='DESELECT'); tur.select_set(True); bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
tur.parent=hull; tur.location=(0,0,2.35)
for o in (hull,tur):
    o.data.calc_loop_triangles(); print("TRIS",o.name,len(o.data.loop_triangles))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
