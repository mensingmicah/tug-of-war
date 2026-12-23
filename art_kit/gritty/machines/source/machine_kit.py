"""Shared Blender helpers for the machine models (tank, armored vehicles, cannon, Juggernaut).

Machines are built facing +Y with Z up, in metres, which glTF turns into Godot's -Z forward, Y up.
Every face carries a material id in a color attribute, so a whole part draws with one material
(machine.gdshader looks the id up), and all parts of a machine share one baked mask texture:
red = broad ambient occlusion, green = worn edges, blue = tight crevices.

Run a machine with:  blender -b --factory-startup -P tank.py -- <out folder>
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, Euler

PAINT, SIDE, STEEL, RUBBER, GLASS, LAMP, MARK, VENT, CLOTH, RUST, SAND, STRIP, WHITE = range(13)
IDS = 16.0

rng = random.Random(7)
OUT = sys.argv[sys.argv.index("--") + 1]
_parts = {}       # part name -> list of objects
_info = {}        # part name -> dict(pivot, parent, bake_offset)
_current = [None]


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def part(name, pivot=(0, 0, 0), parent=None, bake_offset=(0, 0, 0)):
    """Following shapes go into this separately moving part, which turns about `pivot`."""
    _current[0] = name
    if name not in _parts:
        _parts[name] = []
        _info[name] = dict(pivot=Vector(pivot), parent=parent, off=Vector(bake_offset))


def _finish(me, name, mat, bevel, rot, loc, segments=1, tone=None):
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.transform(Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4())
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = segments
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(28)
        b.use_clamp_overlap = True
        dg = bpy.context.evaluated_depsgraph_get()
        me2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        o.modifiers.clear()
        o.data = me2
        me = me2
    t = rng.random() if tone is None else tone
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for d in ca.data:
        d.color = (mat / IDS, t, 0.0, 1.0)
    for p in me.polygons:
        p.use_smooth = True
    _parts[_current[0]].append(o)
    return o


def _mesh(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return me


def hull(points, mat=PAINT, bevel=0.03, loc=(0, 0, 0), rot=(0, 0, 0), mirror=False, tone=None):
    """Convex solid round `points`: the basic armor shape. mirror adds its copy across X."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in points]
    r = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=[g for g in set(r["geom_interior"] + r["geom_unused"]) if isinstance(g, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
    o = _finish(_mesh(bm, "hull"), "hull", mat, bevel, rot, loc, tone=tone)
    if mirror:
        hull([(-x, y, z) for x, y, z in points], mat, bevel, (-loc[0], loc[1], loc[2]), (rot[0], -rot[1], -rot[2]), tone=tone)
    return o


def box(loc, size, mat=PAINT, rot=(0, 0, 0), bevel=0.02, mirror=False, tone=None, taper=(1, 1)):
    """Box centred on loc. taper scales the top face in x and y."""
    x, y, z = [s / 2 for s in size]
    tx, ty = taper
    pts = [(sx * x * (tx if sz > 0 else 1), sy * y * (ty if sz > 0 else 1), sz * z)
           for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    o = hull(pts, mat, bevel, loc, rot, tone=tone)
    if mirror:
        hull(pts, mat, bevel, (-loc[0], loc[1], loc[2]), (rot[0], -rot[1], -rot[2]), tone=tone)
    return o


class Shell:
    """Smooth enclosed bodywork: rounded-box rings lofted along `axis`.

    Each section is (y, half width, bottom, top, squareness, top width factor). `at` gives a point on
    the skin, so `patch` can lay panels, seams, trim and light strips exactly on the surface.
    u runs round the ring: 0 = right side, 0.25 = top, 0.5 = left side, 0.75 = belly."""

    def __init__(self, sections, x=0.0, nose=0.0, tail=0.0):
        self.x = x
        s = [tuple(map(float, r)) for r in sorted(sections)]
        self.keys = s
        self.y0, self.y1 = s[0][0], s[-1][0]
        self.nose, self.tail = nose, tail

    def _ring(self, y):
        k = self.keys
        i = 0
        while i < len(k) - 2 and y > k[i + 1][0]:
            i += 1
        h = k[i + 1][0] - k[i][0]
        t = min(1.0, max(0.0, (y - k[i][0]) / h))
        out = []
        for c in range(1, len(k[0])):
            def slope(j):
                return (k[j + 1][c] - k[j][c]) / (k[j + 1][0] - k[j][0])
            def tangent(j):
                if j == 0 or j == len(k) - 1:
                    return slope(min(j, len(k) - 2))
                a, b = slope(j - 1), slope(j)
                return 0.0 if a * b <= 0 else 2 * a * b / (a + b)
            a, b, m0, m1 = k[i][c], k[i + 1][c], tangent(i) * h, tangent(i + 1) * h
            out.append(a + m0 * t + (3 * (b - a) - 2 * m0 - m1) * t * t + (2 * (a - b) + m0 + m1) * t ** 3)
        # Rounded ends.
        for r, d in ((self.nose, self.y1 - y), (self.tail, y - self.y0)):
            if r > 0 and d < r:
                cut = r * (1 - math.sqrt(max(0.0, 1 - (1 - d / r) ** 2)))
                out[0] -= cut
                out[1] += cut
                out[2] -= cut
        return out

    def at(self, u, y, grow=0.0):
        hw, z0, z1, n, top = self._ring(y)
        a = math.tau * u
        c, s = math.cos(a), math.sin(a)
        px = math.copysign(abs(c) ** (2 / n), c)
        pz = math.copysign(abs(s) ** (2 / n), s)
        hw *= 1 + (top - 1) * (pz + 1) / 2
        p = Vector((px * hw, 0, pz * (z1 - z0) / 2))
        if grow:
            d = Vector((px * abs(px) ** (n - 2), 0, pz * abs(pz) ** (n - 2)))
            p += d.normalized() * grow
        return Vector((self.x + p.x, y, p.z + (z0 + z1) / 2))

    def _stations(self, a, b, step):
        ys = [a + (b - a) * i / max(1, math.ceil((b - a) / step)) for i in range(max(1, math.ceil((b - a) / step)) + 1)]
        ys += [k[0] for k in self.keys if a < k[0] < b]
        for r, e, d in ((self.nose, self.y1, -1), (self.tail, self.y0, 1)):
            if r:
                ys += [y for y in (e + d * r * f for f in (0.08, 0.3, 0.62, 1.0)) if a < y < b]
        out = []
        for y in sorted(ys):
            if not out or y - out[-1] > 0.012:
                out.append(y)
        out[-1] = b
        return out

    def body(self, mat=PAINT, seg=28, step=0.3, tone=0.5, mirror=False):
        bm = bmesh.new()
        rings = [[bm.verts.new(self.at((i + 0.5) / seg, y)) for i in range(seg)] for y in self._stations(self.y0, self.y1, step)]
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        _finish(_mesh(bm, "shell"), "shell", mat, 0, (0, 0, 0), (0, 0, 0), tone=tone)
        if mirror:
            self.other().body(mat, seg, step, tone)
        return self

    def other(self):
        o = Shell(self.keys, -self.x, self.nose, self.tail)
        return o

    def patch(self, u0, u1, y0, y1, mat=PAINT, grow=0.012, tone=0.5, slant=0.0, n=None, step=0.3, both=False, mirror=False):
        """A thin plate on the skin. slant shifts its far edge along y. both: also at the mirrored u."""
        n = n or max(1, math.ceil((u1 - u0) * 28))
        ys = self._stations(y0, y1, step)
        bm = bmesh.new()
        def grid(g):
            return [[bm.verts.new(self.at(u0 + (u1 - u0) * i / n, min(self.y1, max(self.y0, y + slant * i / n)), g)) for i in range(n + 1)] for y in ys]
        a, b = grid(grow), grid(-0.02)
        m, w = len(ys) - 1, n
        for j in range(m):
            for i in range(w):
                bm.faces.new((a[j][i], a[j][i + 1], a[j + 1][i + 1], a[j + 1][i]))
            for i in (0, w):
                bm.faces.new((a[j][i], a[j + 1][i], b[j + 1][i], b[j][i]))
        for i in range(w):
            for j in (0, m):
                bm.faces.new((a[j][i], a[j][i + 1], b[j][i + 1], b[j][i]))
        _finish(_mesh(bm, "patch"), "patch", mat, 0, (0, 0, 0), (0, 0, 0), tone=tone)
        if both:
            self.patch(0.5 - u1, 0.5 - u0, y0, y1, mat, grow, tone, -slant, n, step)
            # (the slant runs the other way round the ring, so shift it back)
        if mirror:
            self.other().patch(0.5 - u1, 0.5 - u0, y0, y1, mat, grow, tone, -slant, n, step)

    def seam(self, y, w=0.018, u0=0.0, u1=0.5, mirror=False):
        """A dark panel gap across the skin."""
        self.patch(u0, u1, y - w / 2, y + w / 2, RUBBER, 0.004, mirror=mirror)


def lathe(profile, mat=STEEL, seg=20, loc=(0, 0, 0), axis="Z", rot=(0, 0, 0), mirror=False, tone=None, bevel=0.0):
    """Solid of revolution. profile: (radius, height) pairs up the axis; ends are capped."""
    bm = bmesh.new()
    rings = []
    for r, h in profile:
        ring = []
        for i in range(seg):
            a = math.tau * i / seg
            c, s = math.cos(a) * r, math.sin(a) * r
            ring.append(bm.verts.new({"Z": (c, s, h), "Y": (c, h, s), "X": (h, c, s)}[axis]))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    o = _finish(_mesh(bm, "lathe"), "lathe", mat, bevel, rot, loc, tone=tone)
    if mirror:
        p = [(r, -h) for r, h in profile] if axis == "X" else profile
        lathe(p, mat, seg, (-loc[0], loc[1], loc[2]), axis, (rot[0], -rot[1], -rot[2]), tone=tone, bevel=bevel)
    return o


def cyl(loc, r, depth, mat=STEEL, axis="Z", seg=16, rot=(0, 0, 0), mirror=False, chamfer=None, tone=None):
    c = min(r, depth) * 0.12 if chamfer is None else chamfer
    d = depth / 2
    prof = [(r - c, -d), (r, -d + c), (r, d - c), (r - c, d)] if c > 0 else [(r, -d), (r, d)]
    return lathe(prof, mat, seg, loc, axis, rot, mirror, tone)


def tube(points, r, mat=STEEL, seg=6, smooth=3, mirror=False):
    """Pipe, hose or cable through `points`."""
    pts = [Vector(p) for p in points]
    if smooth > 1 and len(pts) > 2:
        out = []
        for i in range(len(pts) - 1):
            p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
            for k in range(smooth):
                t = k / smooth
                out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        pts = out + [pts[-1]]
    bm = bmesh.new()
    rings = []
    up = Vector((0.13, 0.21, 1)).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(up)
        a = a.normalized() if a.length > 0.05 else d.cross(Vector((1, 0, 0))).normalized()
        b = a.cross(d)
        up = b
        rings.append([bm.verts.new(p + (a * math.cos(math.tau * k / seg) + b * math.sin(math.tau * k / seg)) * r) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    o = _finish(_mesh(bm, "tube"), "tube", mat, 0, (0, 0, 0), (0, 0, 0))
    if mirror:
        tube([(-p[0], p[1], p[2]) for p in points], r, mat, seg, smooth)
    return o


def bolts(a, b, n, r=0.03, normal=(0, 0, 1), mat=STEEL, h=0.025, mirror=False):
    """A row of hex bolt heads from a to b, standing out along `normal`."""
    a, b, nrm = Vector(a), Vector(b), Vector(normal).normalized()
    q = nrm.to_track_quat("Z", "Y").to_euler()
    for i in range(n):
        p = a.lerp(b, i / max(1, n - 1))
        lathe([(r, -h), (r, h * 0.6), (r * 0.7, h)], mat, 6, p, "Z", q, tone=0.5)
    if mirror:
        bolts((-a.x, a.y, a.z), (-b.x, b.y, b.z), n, r, (-nrm.x, nrm.y, nrm.z), mat, h)


def grille(loc, size, slats, mat=STEEL, frame=PAINT, rot=(0, 0, 0), back=RUBBER, mirror=False, tilt=0.6):
    """Louvred vent lying flat (slats run along x). `back` is the material behind the slats."""
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    x, y, z = size
    def put(c, s, mt, r=(0, 0, 0), bev=0.006):
        e = (Euler(rot).to_matrix() @ Euler(r).to_matrix()).to_euler()
        box(m @ Vector(c), s, mt, e, bev)
    put((0, 0, -z * 0.4), (x * 0.96, y * 0.96, z * 0.1), back, bev=0)
    f = min(x, y) * 0.07
    for s in (-1, 1):
        put((s * (x / 2 - f / 2), 0, 0), (f, y, z), frame, bev=0.01)
        put((0, s * (y / 2 - f / 2), 0), (x, f, z), frame, bev=0.01)
    for i in range(slats):
        yy = -y / 2 + f + (y - 2 * f) * (i + 0.5) / slats
        put((0, yy, 0), (x - 2 * f, (y - 2 * f) / slats * 0.85, z * 0.14), mat, (tilt, 0, 0), 0)
    if mirror:
        grille((-loc[0], loc[1], loc[2]), size, slats, mat, frame, (rot[0], -rot[1], -rot[2]), back, tilt=tilt)


def roll(loc, r, length, axis="X", mat=CLOTH, straps=2, mirror=False):
    """A rolled tarp with straps, slightly lumpy."""
    n = 9
    prof = [(r * 0.55, -length / 2)] + [(r * rng.uniform(0.9, 1.06), -length / 2 + length * i / (n - 1)) for i in range(n)] + [(r * 0.55, length / 2)]
    lathe(prof, mat, 10, loc, axis)
    for i in range(straps):
        h = length * ((i + 1) / (straps + 1) - 0.5)
        lathe([(r * 1.1, h - 0.03), (r * 1.1, h + 0.03)], RUBBER, 10, loc, axis)
    if mirror:
        roll((-loc[0], loc[1], loc[2]), r, length, axis, mat, straps)


def crumple(o, amount=0.03):
    """Roughens a shape's vertices: cloth, sandbags, battered plate."""
    for v in o.data.vertices:
        v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * amount
    return o


def text(s, loc, size, rot, mat=MARK, depth=0.008):
    """Stencil lettering standing just proud of a surface."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s
    cu.size = size
    cu.extrude = depth
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.resolution_u = 2
    o = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    return _finish(me, "text", mat, 0, rot, loc, tone=0.5)


def _select(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def finish(name, size=1024, samples=32, ao=1.2):
    """Joins each part, unwraps all of them into one sheet, bakes the masks and exports."""
    if os.environ.get("DRAFT"):
        size, samples = size // 2, 8
    joined = {}
    for n, objs in _parts.items():
        _select(objs)
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.object
        o.name = n
        o.data.name = n
        o.data.use_auto_smooth = True
        o.data.auto_smooth_angle = math.radians(38)
        w = o.modifiers.new("w", "WEIGHTED_NORMAL")
        w.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier="w")
        o.data.uv_layers.new(name="UVMap")
        joined[n] = o
        o.data.calc_loop_triangles()
        print("TRIS", n, len(o.data.loop_triangles))
    print("TRIS total", sum(len(o.data.loop_triangles) for o in joined.values()))
    everything = list(joined.values())
    _select(everything)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, area_weight=0.3)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.0015, rotate=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    # Bake on a joined copy, with moving parts pulled apart where they would shade each other.
    copies = []
    for n, o in joined.items():
        c = o.copy()
        c.data = o.data.copy()
        c.location = _info[n]["off"]
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
        o.hide_render = True
    _select(copies)
    bpy.ops.object.join()
    target = bpy.context.object
    _bake(target, os.path.join(OUT, name + "_mask.png"), size, samples, ao)
    bpy.data.objects.remove(target)
    for n, o in joined.items():
        pivot = _info[n]["pivot"]
        o.data.transform(Matrix.Translation(-pivot))
        o.location = pivot
    for n, o in joined.items():
        p = _info[n]["parent"]
        if p:
            o.parent = joined[p]
            o.location = _info[n]["pivot"] - _info[p]["pivot"]
    for o in everything:
        o.data.materials.clear()
    _select(everything)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_materials="NONE", export_animations=False, export_apply=False)


def _bake(o, path, size, samples, ao):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    img = bpy.data.images.new("mask", size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("bake")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out, em, rgb, tex = N("ShaderNodeOutputMaterial"), N("ShaderNodeEmission"), N("ShaderNodeCombineColor"), N("ShaderNodeTexImage")
    tex.image = img
    wide, tight = N("ShaderNodeAmbientOcclusion"), N("ShaderNodeAmbientOcclusion")
    wide.inputs["Distance"].default_value = ao
    tight.inputs["Distance"].default_value = 0.12
    wide.samples = tight.samples = 1
    bev, geo, dot, ramp = N("ShaderNodeBevel"), N("ShaderNodeNewGeometry"), N("ShaderNodeVectorMath"), N("ShaderNodeMapRange")
    bev.samples = 2
    bev.inputs["Radius"].default_value = 0.035
    dot.operation = "DOT_PRODUCT"
    ramp.inputs["From Min"].default_value = 0.995
    ramp.inputs["From Max"].default_value = 0.80
    L = nt.links.new
    L(bev.outputs[0], dot.inputs[0])
    L(geo.outputs["True Normal"], dot.inputs[1])
    L(dot.outputs["Value"], ramp.inputs["Value"])
    L(wide.outputs["AO"], rgb.inputs[0])
    L(ramp.outputs[0], rgb.inputs[1])
    L(tight.outputs["AO"], rgb.inputs[2])
    L(rgb.outputs[0], em.inputs[0])
    L(em.outputs[0], out.inputs[0])
    nt.nodes.active = tex
    o.data.materials.clear()
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.material_index = 0
    _select([o])
    bpy.ops.object.bake(type="EMIT", margin=3)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
