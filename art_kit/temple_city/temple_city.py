# blender -b -P temple_city.py -- outdir
# Temple city kit for the urban map (visual only): cast-concrete bastions, the sect's halls and
# sanctuaries, checkpoints, a burnt bus, and the precinct wall and temples round the edge. Each
# block fills its footprint, which must match its terrain boxes in data/maps/temple_city.json.
# Faces -Y (toward the camera in Godot), rests on Z=0, materials are named for CitySkin.
import bpy, sys, math, random
from mathutils import Matrix, Euler, Vector

out = sys.argv[sys.argv.index("--") + 1]


class Piece:
    """Collects boxes per material, so a building is one mesh with one surface per material."""

    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.verts, self.faces, self.mats = [], [], []
        self.names = []

    def _add(self, m, pts, faces):
        if m not in self.names:
            self.names.append(m)
        base = len(self.verts)
        self.verts += pts
        for f in faces:
            self.faces.append([base + i for i in f])
            self.mats.append(self.names.index(m))

    def box(self, m, c, s, rot=(0, 0, 0), chamfer=0.0):
        x, y, z = (v * 0.5 for v in s)
        r = Euler(rot).to_matrix()
        c = Vector(c)
        if chamfer <= 0.0:
            pts = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
            faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        else:
            # Vertical edges and the top rim are cut, which is where light catches.
            k = min(chamfer, x * 0.45, y * 0.45, z * 0.9)
            ring = lambda a, b, h: [(-a + k, -b, h), (a - k, -b, h), (a, -b + k, h), (a, b - k, h), (a - k, b, h), (-a + k, b, h), (-a, b - k, h), (-a, -b + k, h)]
            pts = ring(x, y, -z) + ring(x, y, z - k) + ring(x - k, y - k, z)
            faces = [tuple(range(16, 24))]
            for lv in (0, 8):
                faces += [(lv + i, lv + (i + 1) % 8, lv + 8 + (i + 1) % 8, lv + 8 + i) for i in range(8)]
        self._add(m, [tuple(c + r @ Vector(p)) for p in pts], faces)

    def prism(self, m, c, r1, r2, h, seg=8, rot=(0, 0, 0), turn=0.0):
        r = Euler(rot).to_matrix()
        c = Vector(c)
        pts = []
        for rad, z in ((r1, -h / 2), (max(r2, 0.001), h / 2)):
            pts += [(math.cos(turn + i * math.tau / seg) * rad, math.sin(turn + i * math.tau / seg) * rad, z) for i in range(seg)]
        faces = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)]
        faces += [tuple(reversed(range(seg))), tuple(range(seg, 2 * seg))]
        self._add(m, [tuple(c + r @ Vector(p)) for p in pts], faces)

    def rubble(self, x, y, z, spread, n, size=0.7, m="Concrete"):
        g = self.rng
        for _ in range(n):
            s = size * g.uniform(0.3, 1.2)
            # Piled: highest in the middle.
            dx, dy = g.gauss(0, 0.4) * spread[0], g.gauss(0, 0.4) * spread[1]
            dx, dy = max(-spread[0], min(spread[0], dx)), max(-spread[1], min(spread[1], dy))
            up = max(0.0, 1.0 - math.hypot(dx / spread[0], dy / spread[1])) * size * 1.3
            self.box(m if g.random() < 0.75 else "Rubble", (x + dx, y + dy, z + up * g.random() + s * 0.12),
                     (s, s * g.uniform(0.5, 1.0), s * g.uniform(0.2, 0.55)),
                     (g.uniform(-0.6, 0.6), g.uniform(-0.6, 0.6), g.uniform(0, 3)))

    def rebar(self, x, y, z, n, axis):
        g = self.rng
        for i in range(n):
            o = (i - (n - 1) / 2) * 0.22
            L = g.uniform(0.3, 0.9)
            rot = (g.uniform(-0.5, 0.5), g.uniform(-0.5, 0.5), 0)
            p = (x + (o if axis == 0 else 0), y + (o if axis == 1 else 0), z + L * 0.4)
            self.box("Steel", p, (0.035, 0.035, L), rot)

    def save(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        for n in self.names:
            me.materials.append(bpy.data.materials.new(n))
        me.polygons.foreach_set("material_index", self.mats)
        me.update()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format='GLB', use_selection=True,
                                  export_animations=False, export_texcoords=False)
        me.calc_loop_triangles()
        print("BUILT", name, len(me.loop_triangles))


def apron(p, w, d, wide=2.0):
    """Pavement round a block, flush enough to walk on, with a paler kerb."""
    p.box("Paving", (0, 0, 0.03), (w + wide * 2, d + wide * 2, 0.06))
    for s in (-1, 1):
        p.box("Kerb", (0, s * (d / 2 + wide), 0.04), (w + wide * 2 + 0.3, 0.3, 0.09))
        p.box("Kerb", (s * (w / 2 + wide), 0, 0.04), (0.3, d + wide * 2, 0.09))


def battered(p, m, w, d, h, lean, z=0.0):
    """A solid mass whose four walls lean inward by `lean` metres over its height."""
    x, y = w / 2, d / 2
    a, b = x - lean, y - lean
    pts = [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z), (-a, -b, z + h), (a, -b, z + h), (a, b, z + h), (-a, b, z + h)]
    p._add(m, pts, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


def wall_run(p, L, h, at, facing, bay=3.2, thick=0.5, joint=2.2, m="Concrete"):
    """Cast-in-place wall detail on one face: pour joints, tie holes, pilasters with caps.
    `at` is the face's distance from the middle; `facing` is 0 (-Y), 1 (+X), 2 (+Y), 3 (-X)."""
    turn = facing * math.pi / 2

    def put(mat, x, z, sx, sy, sz, proud, chamfer=0.0):
        c = Matrix.Rotation(turn, 3, 'Z') @ Vector((x, -at - proud + sy / 2, z))
        p.box(mat, c, (sx, sy, sz), (0, 0, turn), chamfer)
    n = max(1, round(L / bay))
    b = L / n
    k = 1
    while k * joint < h - 0.4:
        put("Dark", 0, k * joint, L, 0.1, 0.035, 0.012)
        k += 1
    for i in range(n):
        x = -L / 2 + (i + 0.5) * b
        put("Dark", x, h / 2, 0.035, 0.1, h, 0.012)
        for kk in range(k):
            for s in (-0.28, 0.28):
                if (kk + 0.5) * joint > h - 0.3:
                    continue
                put("Dark", x + s * b, (kk + 0.5) * joint, 0.07, 0.1, 0.07, 0.014)
    for i in range(n + 1):
        x = max(-L / 2 + 0.55, min(L / 2 - 0.55, -L / 2 + i * b))
        if i % 2 == 0:
            put(m, x, h / 2 + 0.15, 1.1, thick, h + 0.3, thick * 0.8, 0.08)
            put(m, x, h + 0.35, 1.35, thick + 0.25, 0.4, thick, 0.06)


def deck(p, w, d, h, seed):
    """A bastion's roof: coping, recessed deck with joints, vents and a stair hatch."""
    g = random.Random(seed)
    for s in (-1, 1):
        p.box("Kerb", (0, s * (d / 2 - 0.35), h + 0.2), (w, 0.7, 0.55), chamfer=0.07)
        p.box("Kerb", (s * (w / 2 - 0.35), 0, h + 0.2), (0.7, d - 1.2, 0.55), chamfer=0.07)
    p.box("Paving", (0, 0, h + 0.02), (w - 1.2, d - 1.2, 0.08))
    p.box("ConcreteDark", (w * 0.25, d * 0.12, h + 0.45), (1.7, 1.3, 0.9), chamfer=0.08)
    p.box("Dark", (w * 0.25, d * 0.12 - 0.66, h + 0.42), (0.8, 0.04, 0.7))
    for i in range(3):
        p.box("Steel", (-w * 0.3 + i * 0.95, -d * 0.12, h + 0.2), (0.7, 1.4, 0.35), chamfer=0.05)


def bastion(name, w, d, h, seed, banner=False):
    """A sheer cast-concrete mass, like a cut from the precinct wall."""
    p = Piece(seed)
    apron(p, w, d)
    p.box("Concrete", (0, 0, h / 2), (w - 0.72, d - 0.72, h))
    p.box("ConcreteDark", (0, 0, 0.3), (w, d, 0.6), chamfer=0.1)
    for f, L, at in ((0, w - 0.6, d / 2 - 0.36), (2, w - 0.6, d / 2 - 0.36), (1, d - 0.6, w / 2 - 0.36), (3, d - 0.6, w / 2 - 0.36)):
        wall_run(p, L, h, at, f, thick=0.4)
    deck(p, w - 0.3, d - 0.3, h, seed)
    if banner:
        p.box("Banner", (0, -d / 2 - 0.12, h * 0.52), (1.9, 0.05, h * 0.86))
        p.box("Steel", (0, -d / 2 - 0.12, h * 0.96), (2.2, 0.1, 0.1))
        # The Twin Bars in crimson neon beside it.
        for s in (-1, 1):
            p.box("Neon", (s * 1.35, -d / 2 - 0.1, h * 0.5), (0.1, 0.1, h * 0.7))
    p.save(name)


def colonnade(name, w, d, h):
    """A pale gallery on a concrete base: the Called's terraces seen from below."""
    p = Piece(6)
    apron(p, w, d)
    base = h * 0.5
    p.box("Concrete", (0, 0, base / 2), (w - 0.6, d - 0.6, base))
    for f, L, at in ((0, w - 0.6, d / 2 - 0.3), (2, w - 0.6, d / 2 - 0.3), (1, d - 0.6, w / 2 - 0.3), (3, d - 0.6, w / 2 - 0.3)):
        wall_run(p, L, base, at, f, thick=0.3, joint=1.5)
    p.box("Stone", (0, 0, base + 0.15), (w, d, 0.4), chamfer=0.08)
    p.box("Dark", (0, 0, base + 1.3), (w - 2.4, d - 2.4, 2.0))
    n = int(w / 1.05)
    for s in (-1, 1):
        # Warm light behind the columns.
        p.box("Lit", (0, s * (d / 2 - 1.17), base + 2.0), (w - 3.0, 0.05, 0.12))
        for i in range(n):
            p.box("Stone", ((i - (n - 1) / 2) * (w - 0.8) / (n - 1), s * (d / 2 - 0.5), base + 1.25), (0.42, 0.42, 2.0), chamfer=0.09)
        for j in range(1, int(d / 1.05)):
            p.box("Stone", (s * (w / 2 - 0.4), -d / 2 + 0.5 + j * 1.0, base + 1.25), (0.42, 0.42, 2.0), chamfer=0.09)
    p.box("Stone", (0, 0, base + 2.45), (w - 0.1, d - 0.1, 0.5), chamfer=0.1)
    p.box("StoneDark", (0, 0, base + 2.76), (w - 1.6, d - 1.6, 0.16))
    p.save(name)


def ziggurat(name, w, d, h, steps, side=False, paved=True):
    """A stepped pale sanctuary with a stair up the front and a pillared house on top."""
    p = Piece(17)
    if paved:
        apron(p, w, d)
    k = h / (steps + 0.9)
    shrink = min(w, d) * 0.36 / steps
    for i in range(steps):
        ww, dd = w - 2 * shrink * i, d - 2 * shrink * i
        battered(p, "Stone", ww, dd, k, k * 0.14, i * k)
        p.box("StoneDark", (0, 0, (i + 1) * k - k * 0.05), (ww - k * 0.2, dd - k * 0.2, k * 0.12), chamfer=k * 0.03)
        n = max(3, int(ww / (k * 1.1)))
        for j in range(n):
            x = (j - (n - 1) / 2) * (ww - k) / (n - 1)
            p.box("StoneDark", (x, -dd / 2 + k * 0.09, (i + 0.5) * k), (k * 0.09, k * 0.1, k * 0.8))
    run = shrink * steps
    for i in range(steps * 5):
        t = i / (steps * 5)
        p.box("Stone", (0, -d / 2 + run * t + run / (steps * 10), steps * k * t / 2 + k * 0.1), (w * 0.2, run / (steps * 5) + 0.01, steps * k * t + k * 0.2))
    for s in (-1, 1):
        for i in range(steps):
            p.box("Stone", (s * w * 0.125, -d / 2 + shrink * (i + 0.5), (i + 1) * k * 0.5 + k * 0.1), (w * 0.05, shrink, (i + 1) * k + k * 0.2), chamfer=k * 0.04)
    tw, td = w - 2 * run - shrink * 0.4, d - 2 * run - shrink * 0.4
    z = steps * k
    p.box("Dark", (0, 0, z + k * 0.35), (tw * 0.8, td * 0.8, k * 0.7))
    for i in range(6):
        for s in (-1, 1):
            p.box("Stone", ((i - 2.5) * tw / 6.2, s * td * 0.44, z + k * 0.35), (tw * 0.07, tw * 0.07, k * 0.7))
            p.box("Stone", (s * tw * 0.44, (i - 2.5) * td / 6.2, z + k * 0.35), (tw * 0.07, tw * 0.07, k * 0.7))
    p.box("Stone", (0, 0, z + k * 0.78), (tw, td, k * 0.2), chamfer=k * 0.04)
    p.save(name)


def jersey(p, x, y, L, yaw=0.0, h=1.0):
    """A concrete road barrier."""
    r = Matrix.Rotation(yaw, 3, 'Z')
    prof = [(-0.36, 0), (0.36, 0), (0.36, 0.14), (0.16, 0.42), (0.1, h), (-0.1, h), (-0.16, 0.42), (-0.36, 0.14)]
    pts = []
    for e in (-L / 2 + 0.04, L / 2 - 0.04):
        pts += [tuple(Vector((x, y, 0)) + r @ Vector((e, a, z))) for a, z in prof]
    faces = [tuple(reversed(range(8))), tuple(range(8, 16))] + [(i, (i + 1) % 8, (i + 1) % 8 + 8, i + 8) for i in range(8)]
    p._add("Concrete", pts, faces)


def digits(p, text, x, y, z, h):
    """Stencilled numerals on a -Y face, seven-segment style, centred on x."""
    segs = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg"}
    w, t = h * 0.55, h * 0.17
    place = {"a": (0, h / 2 - t / 2, w, t), "d": (0, -h / 2 + t / 2, w, t), "g": (0, 0, w, t),
             "b": (w / 2 - t / 2, h / 4, t, h / 2), "c": (w / 2 - t / 2, -h / 4, t, h / 2),
             "f": (-w / 2 + t / 2, h / 4, t, h / 2), "e": (-w / 2 + t / 2, -h / 4, t, h / 2)}
    for i, ch in enumerate(text):
        cx = x + (i - (len(text) - 1) / 2) * w * 1.35
        for k in segs[ch]:
            dx, dz, sx, sz = place[k]
            p.box("Paint", (cx + dx, y, z + dz), (sx, 0.05, sz))


def cloth(p, x, y, w, top, bottom, segs=8):
    """A hanging banner facing -Y with a slow ripple, so it reads as cloth."""
    wave = lambda i: y + 0.1 * math.sin(i * 1.35) + 0.05 * math.sin(i * 2.9)
    for i in range(segs):
        x0, x1 = x - w / 2 + i * w / segs, x - w / 2 + (i + 1) * w / segs
        p._add("Banner", [(x0, wave(i), bottom), (x1, wave(i + 1), bottom), (x1, y - 0.1, top), (x0, y - 0.1, top)], [(0, 1, 2, 3)])
    p.box("Steel", (x, y - 0.1, top), (w + 0.4, 0.14, 0.14))


def booth(p, x, y):
    """A guard booth on a plinth: slab roof, dark band window, one cold tube lamp under the roof
    and a red beacon on top."""
    p.box("Tube", (x, y - 1.2, 2.4), (1.9, 0.09, 0.06))
    p.box("Beacon", (x + 1.1, y - 1.1, 2.86), (0.2, 0.2, 0.2), chamfer=0.05)
    p.box("Concrete", (x, y, 0.8), (2.2, 2.2, 1.6), chamfer=0.08)
    p.box("Glass", (x, y, 2.0), (1.9, 1.9, 0.9))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box("Concrete", (x + sx * 0.95, y + sy * 0.95, 2.0), (0.24, 0.24, 0.9))
    p.box("Concrete", (x, y, 2.6), (2.9, 2.9, 0.32), chamfer=0.08)


def checkpoint(name, w, d):
    """Where the Vigil checks papers: ranked barriers closed all round, booths and a low blockhouse.
    Low, so the avenue stays open to the eye."""
    p = Piece(12)
    p.box("Paving", (0, 0, 0.03), (w + 2, d + 2, 0.06))
    for s in (-1, 1):
        for i in range(6):
            jersey(p, (i - 2.5) * w / 6, s * (d / 2 - 0.4), w / 6, h=1.15)
        for i in range(4):
            jersey(p, s * (w / 2 - 0.4), (i - 1.5) * (d - 1.4) / 4, (d - 1.4) / 4, math.pi / 2, h=1.15)
        booth(p, s * (w / 2 - 2.2), -0.2)
    p.box("Concrete", (0, 1.0, 0.7), (w * 0.4, 2.6, 1.4), chamfer=0.12)
    p.box("Concrete", (0, 1.0, 1.5), (w * 0.44, 3.0, 0.24), chamfer=0.08)
    p.box("Dark", (0, -0.32, 0.95), (w * 0.3, 0.06, 0.25))
    for i in range(3):
        jersey(p, -3 + i * 3, -d / 2 + 1.6, 2.4)
    # Red lamps and red-and-white boards along the front barriers.
    for i in range(3):
        p.box("Beacon", ((i - 1) * w / 3, -d / 2 + 0.4, 1.24), (0.2, 0.2, 0.2), chamfer=0.05)
        for s in (-1, 1):
            p.box("RedPaint", ((i - 1) * w / 3 + s * 1.1, -d / 2 + 0.24, 0.86), (1.0, 0.06, 0.2))
    p.save(name)


def precinct_wall(name, L=16.0, h=16.0, gate=False, banner=False):
    """One bay of the wall round the holy precinct: sheer stained concrete, towering pilasters."""
    p = Piece(50)
    if gate:
        for s in (-1, 1):
            p.box("Concrete", (s * (L / 4 + 3.0), 2, h / 2), (L / 2 - 6.0 + 4.0 - 4.0 + 4.0, 4, h))
        p.box("Concrete", (0, 2, h / 2 + 6), (L, 4, h - 12))
        p.box("Dark", (0, 3.6, 6), (L, 0.3, 12))
        p.box("Concrete", (0, -0.35, 12.4), (15.0, 0.9, 1.2), chamfer=0.1)
        # The Twin Bars in crimson neon, either side of the way in.
        for s in (-1, 1):
            for k in (-0.35, 0.35):
                p.box("Neon", (s * 6.9 + k, -0.4, 6.0), (0.14, 0.14, 9.0))
    else:
        p.box("Concrete", (0, 2, h / 2), (L, 4, h))
    for k in range(1, int(h / 3.2) + 1):
        if not gate or k * 3.2 > 12.5:
            p.box("Dark", (0, 0.03, k * 3.2), (L, 0.1, 0.06))
    for i in range(5):
        x = (i - 2) * L / 5
        lo = 12.8 if gate and abs(x) < 6 else 0
        p.box("Dark", (x, 0.03, (h + lo) / 2), (0.06, 0.1, h - lo))
        for k in range(int(h / 3.2)):
            if k * 3.2 + 1.6 > lo:
                for s in (-0.9, 0.9):
                    p.box("Dark", (x + s, 0.03, k * 3.2 + 1.6), (0.12, 0.1, 0.12))
    # Deep top recess, then a heavy coping.
    p.box("Dark", (0, 0.02, h - 1.5), (L, 0.12, 0.7))
    p.box("Concrete", (0, 1.6, h + 0.4), (L, 5.0, 1.4), chamfer=0.15)
    for s in (-1, 1):
        p.box("Concrete", (s * L / 2, 0.6, h / 2 + 0.6), (3.0, 4.0, h + 1.2), chamfer=0.25)
        p.box("Concrete", (s * L / 2, 0.4, h + 1.6), (3.6, 5.0, 1.2), chamfer=0.2)
        p.box("ConcreteDark", (s * L / 2, 0.2, 0.8), (3.6, 4.8, 1.6), chamfer=0.2)
    p.box("ConcreteDark", (0, -0.2, 0.5 if not gate else 0.02), (L, 1.0, 1.0 if not gate else 0.04))
    if banner:
        cloth(p, 0, -0.55, 8.0, h - 0.6, 3.6, 14)
        p.box("Concrete", (0, -0.4, h - 0.4), (9.2, 0.9, 0.7), chamfer=0.08)
        p.box("Dark", (0, -0.02, 1.9), (4.0, 0.12, 3.8))
    p.save(name)


def pylon(name, number):
    """A colossal numbered pier carrying the elevated freeway: its head stands above the deck, with a
    long banner on the front. Deck runs along Y at 10.5 m, clear of the camera."""
    p = Piece(20)
    p.box("ConcreteDark", (0, 0, 0.8), (6.4, 5.4, 1.6), chamfer=0.25)
    p.box("Concrete", (0, 0, 9.5), (5.2, 4.2, 19), chamfer=0.3)
    for s in (-1, 1):
        p.box("Concrete", (s * 2.2, 0, 9.5), (1.1, 4.8, 19), chamfer=0.15)
    for k in range(1, 7):
        p.box("Dark", (0, 0, k * 2.7), (5.24, 4.24, 0.05))
    p.box("Concrete", (0, 0, 19.6), (7.2, 6.2, 1.5), chamfer=0.25)
    p.box("ConcreteDark", (0, 0, 20.7), (5.0, 4.0, 0.9), chamfer=0.15)
    digits(p, number, 0, -2.13, 16.9, 2.2)
    cloth(p, 0, -2.5, 2.6, 14.6, 4.0)
    p.box("Tube", (0, -2.55, 15.2), (2.4, 0.1, 0.08))
    p.save(name)


def freeway(name, L=32.0):
    """One span of elevated freeway along Y: box girders, a deck, parapets, and dripping stains."""
    p = Piece(21)
    for s in (-1, 1):
        p.box("ConcreteDark", (s * 1.9, 0, 11.4), (1.3, L, 1.7))
        p.box("Concrete", (s * 4.4, 0, 13.0), (0.3, L, 1.1), chamfer=0.08)
        p.box("Steel", (s * 4.4, 0, 13.95), (0.08, L, 0.08))
        for i in range(12):
            p.box("Steel", (s * 4.4, (i - 5.5) * L / 12, 13.7), (0.07, 0.07, 0.5))
    p.box("Concrete", (0, 0, 12.35), (9.0, L, 0.4))
    for i in range(5):
        p.box("ConcreteDark", (0, (i - 2) * L / 5, 11.5), (3.8, 0.5, 1.4))
    p.save(name)


def civic(name, w, d, h, seed, number_side=True):
    """The Called's precinct hall: battered pale walls, close vertical fins, a deep slot door
    and Twin Bars banners. Whole and clean where the old city is broken."""
    p = Piece(seed)
    apron(p, w, d)
    p.box("Stone", (0, 0, 0.35), (w, d, 0.7), chamfer=0.12)
    p.box("Stone", (0, 0, h * 0.5 + 0.3), (w - 1.2, d - 1.2, h - 0.6), chamfer=0.15)
    p.box("StoneDark", (0, 0, h - 0.5), (w - 0.3, d - 0.3, 0.7), chamfer=0.12)
    p.box("Stone", (0, 0, h + 0.15), (w - 1.6, d - 1.6, 0.6), chamfer=0.1)
    p.box("Roof", (0, 0, h + 0.47), (w - 2.4, d - 2.4, 0.06))
    for s in (-1, 1):
        n = int((w - 1.4) / 0.8)
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.8
            if s < 0 and abs(x) < 1.3:
                continue
            p.box("Stone", (x, s * (d / 2 - 0.42), h * 0.46 + 0.3), (0.26, 0.5, h * 0.78), chamfer=0.05)
            p.box("Glass", (x + 0.4, s * (d / 2 - 0.585), h * 0.46 + 0.3), (0.42, 0.04, h * 0.7))
        n = int((d - 1.4) / 0.8)
        for i in range(n):
            y = (i - (n - 1) / 2) * 0.8
            p.box("Stone", (s * (w / 2 - 0.42), y, h * 0.46 + 0.3), (0.5, 0.26, h * 0.78), chamfer=0.05)
    p.box("Stone", (0, -d / 2 + 0.35, h * 0.5), (3.0, 0.7, h), chamfer=0.1)
    p.box("Dark", (0, -d / 2 + 0.02, 1.5), (1.3, 0.06, 2.2))
    p.box("Lit", (0, -d / 2 + 0.0, 2.75), (1.3, 0.05, 0.12))
    for s in (-1, 1):
        p.box("Banner", (s * 1.12, -d / 2 - 0.02, h * 0.55), (0.42, 0.04, h * 0.7))
        p.box("Steel", (s * (w / 2 - 2.6), 0, h + 0.8), (1.4, 1.1, 0.7), chamfer=0.05)
    # Plumb Needle on the roof.
    p.box("Stone", (0, 0, h + 0.9), (0.9, 0.9, 1.0), chamfer=0.08)
    p.prism("Stone", (0, 0, h + 2.1), 0.22, 0.05, 1.8, 4, turn=math.pi / 4)
    p.prism("Banner", (0, 0, h + 1.65), 0.05, 0.36, 0.3, 4)
    p.prism("Banner", (0, 0, h + 1.95), 0.36, 0.05, 0.3, 4)
    p.save(name)


def monument(name):
    """Plumb Needle on a stepped plinth, 3 x 3."""
    p = Piece(3)
    for i, s in enumerate((3.0, 2.4, 1.8)):
        p.box("Stone" if i % 2 == 0 else "StoneDark", (0, 0, 0.2 + i * 0.4), (s, s, 0.4), chamfer=0.06)
    p.box("Stone", (0, 0, 1.9), (1.1, 1.1, 1.4), chamfer=0.1)
    p.prism("Stone", (0, 0, 4.6), 0.55, 0.12, 4.2, 4, turn=math.pi / 4)
    p.prism("Banner", (0, 0, 3.95), 0.2, 0.75, 0.7, 4, turn=math.pi / 4)
    p.prism("Banner", (0, 0, 4.65), 0.75, 0.2, 0.7, 4, turn=math.pi / 4)
    for a in range(4):
        x, y = math.cos(a * math.pi / 2) * 0.57, math.sin(a * math.pi / 2) * 0.57
        p.box("StoneDark", (x, y, 1.9), (0.06 if a % 2 == 0 else 0.7, 0.7 if a % 2 == 0 else 0.06, 1.0))
    p.save(name)


def bus(name):
    """A burnt city bus, 11 x 3."""
    p = Piece(9)
    g = p.rng
    p.box("Bus", (0, 0, 0.85), (10.6, 2.5, 0.9), chamfer=0.1)
    p.box("Bus", (0, 0, 2.62), (10.5, 2.45, 0.22), chamfer=0.1)
    p.box("Dark", (0, 0, 1.4), (10.2, 2.2, 0.1))
    for s in (-1, 1):
        for i in range(9):
            x = -5.1 + i * 1.27
            p.box("Bus", (x, s * 1.2, 1.9), (0.12, 0.08, 1.3), (0, g.uniform(-.06, .06), 0))
            if i < 8 and g.random() < 0.35:
                p.box("Glass", (x + 0.63, s * 1.2, 1.9), (1.1, 0.03, 1.1))
        for x in (-3.4, 3.2):
            p.prism("Dark", (x, s * 1.12, 0.45), 0.5, 0.5, 0.32, 14, rot=(math.pi / 2, 0, 0))
            p.prism("Steel", (x, s * 1.29, 0.45), 0.24, 0.24, 0.05, 10, rot=(math.pi / 2, 0, 0))
        p.box("Bus", (s * 5.2, 0, 1.6), (0.12, 2.4, 1.8 if s < 0 else 0.6))
    for i in range(7):
        p.box("Steel", (-4.2 + i * 1.2, 0.55, 1.75), (0.1, 0.8, 0.7), (0, g.uniform(-.3, .3), 0))
    p.box("Steel", (1.5, 0, 2.82), (2.0, 1.3, 0.2), chamfer=0.05)
    p.rubble(4.6, 0, 0.0, (0.6, 1.0), 8, 0.4)
    p.save(name)


def temple(name):
    """The great temple beyond the enemy base: a wide stair between colonnaded wings, up to a sheer
    front with two great banners and a needle spire."""
    p = Piece(33)
    steps = 22
    for i in range(steps):
        z = i * 0.42
        y = i * 0.9
        p.box("Stone", (0, 10 + y, z / 2 + 0.2), (26, 0.92, z + 0.42))
    top = steps * 0.42
    back = 10 + steps * 0.9
    for s in (-1, 1):
        # Cheek walls stepping down beside the stair, with lamp plinths.
        for k in range(5):
            p.box("Stone", (s * 15, 9.5 + k * 4.2, (k + 1) * 1.05), (4, 4.3, (k + 1) * 2.1), chamfer=0.15)
            p.box("StoneDark", (s * 15, 9.5 + k * 4.2, (k + 1) * 2.1 + 0.1), (4.4, 4.5, 0.3), chamfer=0.08)
        p.box("Stone", (s * 15, 8.2, 2.9), (1.6, 1.6, 1.7), chamfer=0.1)
        p.box("Lit", (s * 15, 8.2, 4.0), (0.9, 0.9, 0.6), chamfer=0.1)
        # Wings: plinth, colonnade, dark wall behind, heavy cornice.
        p.box("Stone", (s * 39, 18, 1.0), (44, 14, 2.0), chamfer=0.15)
        p.box("Dark", (s * 39, 19, 6.5), (42, 8, 9.0))
        p.box("Stone", (s * 39, 18, 12.0), (45, 13, 2.0), chamfer=0.2)
        p.box("Stone", (s * 39, 20, 15.0), (40, 9, 4.0), chamfer=0.3)
        for i in range(15):
            x = s * (18.6 + i * 2.9)
            p.box("Stone", (x, 12.4, 6.5), (1.1, 1.1, 9.0), chamfer=0.22)
            p.box("StoneDark", (x, 12.4, 2.3), (1.6, 1.6, 0.6), chamfer=0.08)
            if i % 3 == 1:
                p.box("Banner", (x + s * 1.45, 12.2, 7.4), (1.5, 0.08, 7.0))
            elif i % 3 == 2:
                p.box("Lit", (x + s * 1.45, 14.9, 6.0), (0.5, 0.05, 6.0))
    # Sanctuary and the flared needle.
    p.box("Stone", (0, back + 14, top + 6), (40, 28, 12), chamfer=0.4)
    p.box("Dark", (0, back - 0.05, top + 4.5), (6, 0.2, 9))
    for s in (-1, 1):
        p.box("Lit", (s * 3.2, back - 0.2, top + 4.5), (0.12, 0.1, 9))
        cloth(p, s * 9.0, back - 1.6, 6.0, top + 11.5, top + 0.8, 12)
    for i in range(13):
        x = (i - 6) * 3.1
        if abs(x) > 3.2:
            p.box("Stone", (x, back - 0.6, top + 6), (1.0, 1.4, 12), chamfer=0.2)
    prev = 15.0
    z = top + 12
    for k in range(9):
        r = 15.0 * (1 - (k + 1) / 9.5) ** 2.2 + 0.7
        h = 4.0 + k * 1.6
        p.prism("Stone", (0, back + 14, z + h / 2), prev, r, h, 16)
        z += h
        prev = r
    p.prism("Stone", (0, back + 14, z + 14), prev, 0.05, 28, 8)
    p.save(name)


def frame_tower(name):
    """A colossal twin-shaft tower with a sky-bridge crown, dark, for the city edge."""
    p = Piece(41)
    for s in (-1, 1):
        p.box("ConcreteDark", (s * 9, 0, 30), (8, 12, 60), chamfer=0.4)
        for i in range(4):
            p.box("Concrete", (s * 9 + (i - 1.5) * 2.1, -6.1, 30), (0.6, 0.5, 60))
        for f in range(16):
            for i in range(3):
                if p.rng.random() < 0.3:
                    p.box("Lit", (s * 9 + (i - 1) * 2.1, -6.05, 3 + f * 3.4), (1.0, 0.06, 0.5))
    p.box("ConcreteDark", (0, 0, 56), (30, 13, 9), chamfer=0.4)
    p.box("Stone", (0, 0, 2.5), (30, 15, 5), chamfer=0.4)
    for s in (-1, 1):
        p.box("Banner", (s * 9, -6.6, 38), (4.2, 0.1, 20))
    p.save(name)


# Every block here is used at exactly this size.
bastion("bastion_long", 14, 6, 5.0, 11, banner=True)
colonnade("colonnade", 12, 6, 5.0)
bastion("bastion", 10, 8, 4.6, 8)
ziggurat("ziggurat", 10, 16, 5.6, 4)
bastion("bastion_deep", 10, 12, 5.0, 23)
checkpoint("checkpoint", 14, 7)
civic("civic_hall", 12, 10, 4.6, 2)
monument("plumb_needle")
bus("bus")
# Round the edge, out of play.
precinct_wall("precinct_wall")
precinct_wall("precinct_banner", banner=True)
precinct_wall("precinct_gate", gate=True)
pylon("pylon", "20")
freeway("freeway")
ziggurat("great_ziggurat", 60, 50, 44, 5, paved=False)
temple("great_temple")
frame_tower("frame_tower")
