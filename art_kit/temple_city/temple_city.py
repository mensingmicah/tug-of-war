# blender -b -P temple_city.py -- outdir
# Temple city kit for the urban map (visual only): shelled city blocks, the sect's civic halls,
# monuments, a wrecked bus, freeway spans and the great temple. Each block fills the footprint
# named in BLOCKS, which must match its terrain boxes in data/maps/temple_city.json.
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


def panel(p, along, at, fixed, sgn, z, bw, fh, kind):
    """One facade bay: a frame round a deep window, or a blank or shot-through wall."""
    def b(m, off, zz, L, H, T=0.3, inset=0.0):
        c = at + off
        f = fixed - sgn * (T / 2 + inset)
        p.box(m, (c, f, z + zz) if along == 0 else (f, c, z + zz), (L, T, H) if along == 0 else (T, L, H))
    if kind == "blank":
        b("Concrete", 0, fh / 2, bw, fh)
        b("ConcreteDark", 0, fh * 0.5, bw * 0.92, 0.08, 0.34)
        return
    sill = 0.55 if kind != "shop" else 0.25
    top = 0.32
    b("Concrete", 0, sill / 2, bw, sill)
    b("Concrete", 0, fh - top / 2, bw, top)
    for s in (-1, 1):
        b("Concrete", s * (bw / 2 - 0.2), fh / 2, 0.4, fh)
    b("Concrete", 0, sill + 0.05, bw - 0.5, 0.1, 0.48)
    if kind in ("window", "lit", "shop"):
        b("Lit" if kind == "lit" else "Glass", 0, (sill + fh - top) / 2, bw - 0.8, fh - top - sill, 0.05, 0.2)
        b("Steel", 0, (sill + fh - top) / 2, 0.07, fh - top - sill, 0.1, 0.16)
    elif kind == "burnt":
        b("Dark", 0, (sill + fh - top) / 2, bw - 0.8, fh - top - sill, 0.05, 0.26)


def shell(name, w, d, floors, seed, fh=2.1, bay=2.4, hole=0.5, lit=0.12):
    """A shelled mid-century block: concrete frame, facade torn open toward one corner, top floors
    gone, floors hanging on rebar and rubble spilling inside the footprint."""
    p = Piece(seed)
    g = p.rng
    apron(p, w, d)
    nx, ny = max(2, round(w / bay)), max(2, round(d / bay))
    bx, by = w / nx, d / ny
    hx, hy = g.choice((-1, 1)), g.choice((-1, 1))

    def height(ix, iy):
        """Floors still standing over this bay: the corner (hx, hy) took the hit."""
        u = (ix + 0.5) / nx * 2 - 1
        v = (iy + 0.5) / ny * 2 - 1
        hit = max(0.0, (u * hx + v * hy * 0.6) - (1.0 - hole * 1.6)) * 1.6
        return max(0, min(floors, round(floors - hit * floors + g.uniform(-0.35, 0.35))))
    H = [[height(i, j) for j in range(ny)] for i in range(nx)]
    p.box("ConcreteDark", (0, 0, 0.1), (w, d, 0.2))
    for i in range(nx):
        for j in range(ny):
            x, y = -w / 2 + (i + 0.5) * bx, -d / 2 + (j + 0.5) * by
            h = H[i][j]
            for f in range(h):
                roof = f == h - 1
                z = (f + 1) * fh
                broken = roof and h < floors
                p.box("Roof" if roof and not broken else "Concrete", (x, y, z - 0.12), (bx, by, 0.24))
                if broken:
                    p.box("ConcreteDark", (x + g.uniform(-.3, .3), y + g.uniform(-.2, .2), z + 0.1), (bx * g.uniform(.4, .8), by * g.uniform(.4, .8), 0.2), (g.uniform(-.15, .15), g.uniform(-.15, .15), g.uniform(0, 1)))
                    if g.random() < 0.7:
                        p.rubble(x, y, z, (bx * .4, by * .4), 5, 0.45)
                    p.rebar(x + hx * bx * 0.45, y, z - 0.1, 5, 1)
            if h == 0:
                p.rubble(x, y, 0.2, (bx * 0.42, by * 0.42), 16, 0.95)
            elif h < floors and g.random() < 0.6:
                p.box("Concrete", (x + hx * bx * 0.2, y, h * fh - 0.7), (bx * 0.8, by * 0.8, 0.2), (hy * -0.3 * 0, hx * 0.75, 0))
            for f in range(h):
                z = f * fh + (0.2 if f == 0 else 0)
                for (cond, along, at, fixed, sgn, bw) in ((j == 0, 0, x, -d / 2, -1, bx), (j == ny - 1, 0, x, d / 2, 1, bx),
                                                          (i == 0, 1, y, -w / 2, -1, by), (i == nx - 1, 1, y, w / 2, 1, by)):
                    if not cond:
                        continue
                    r = g.random()
                    near = h < floors
                    if r < (0.45 if near else 0.06):
                        continue
                    kind = "burnt" if r < (0.75 if near else 0.3) else ("lit" if r > 1.0 - lit else ("shop" if f == 0 and along == 0 else ("blank" if r < 0.42 else "window")))
                    panel(p, along, at, fixed, sgn, z, bw, fh - (0.2 if f == 0 else 0) - 0.24, kind)
    # Columns stand a little proud of the slabs, some snapped off.
    for i in range(nx + 1):
        for j in range(ny + 1):
            if 0 < i < nx and 0 < j < ny:
                continue
            near = [H[a][b] for a in (i - 1, i) for b in (j - 1, j) if 0 <= a < nx and 0 <= b < ny]
            top = max(near) * fh + (g.uniform(0.2, 1.1) if min(near) < floors else 0.45)
            x = max(-w / 2 + 0.22, min(w / 2 - 0.22, -w / 2 + i * bx))
            y = max(-d / 2 + 0.22, min(d / 2 - 0.22, -d / 2 + j * by))
            p.box("Concrete", (x, y, top / 2), (0.44, 0.44, top), chamfer=0.05)
            if min(near) < floors:
                p.rebar(x, y, top, 3, 0)
    # Parapet and plant on what is left of the roof.
    for i in range(nx):
        for j in range(ny):
            if H[i][j] < floors:
                continue
            x, y, z = -w / 2 + (i + 0.5) * bx, -d / 2 + (j + 0.5) * by, floors * fh
            for (cond, c, s) in ((j == 0, (x, -d / 2 + 0.12, z + 0.25), (bx, 0.24, 0.5)), (j == ny - 1, (x, d / 2 - 0.12, z + 0.25), (bx, 0.24, 0.5)),
                                 (i == 0, (-w / 2 + 0.12, y, z + 0.25), (0.24, by, 0.5)), (i == nx - 1, (w / 2 - 0.12, y, z + 0.25), (0.24, by, 0.5))):
                if cond:
                    p.box("Kerb", c, s)
            r = g.random()
            if r < 0.3:
                p.box("Steel", (x, y, z + 0.4), (1.3, 0.9, 0.7), (0, 0, g.uniform(-.1, .1)), 0.05)
                p.prism("Dark", (x, y, z + 0.76), 0.32, 0.32, 0.06, 12)
            elif r < 0.5:
                p.rubble(x, y, z, (bx * .4, by * .4), 4, 0.35)
            elif r < 0.6:
                p.box("Steel", (x, y, z + 0.9), (0.06, 0.06, 1.8))
                p.box("Steel", (x, y, z + 1.4), (0.9, 0.04, 0.04))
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


def freeway(name, L=16.0, broken=False):
    """One span of elevated freeway, running along Y (the map's long side), deck at 5.6 m."""
    p = Piece(21 if broken else 20)
    g = p.rng
    half = 5.0
    n = 8
    for i in range(n):
        y = -L / 2 + (i + 0.5) * L / n
        drop = 0.0
        if broken and i >= 5:
            drop = (i - 4) * 0.9
            if i == 7:
                continue
        p.box("Concrete", (0, y, 5.2 - drop), (half * 2, L / n - (0.02 if not drop else 0.15), 0.6), (-0.35 if drop else 0, g.uniform(-.05, .05) if drop else 0, 0))
        if not drop:
            p.box("Asphalt", (0, y, 5.52), (half * 2 - 1.0, L / n, 0.05))
            for s in (-1, 1):
                p.box("Kerb", (s * (half - 0.2), y, 5.95), (0.35, L / n - 0.06, 0.9), chamfer=0.05)
            if i % 2:
                p.box("Paint", (0, y, 5.56), (0.15, 1.2, 0.02))
    if broken:
        p.rebar(0, L * 0.12, 5.3, 20, 0)
        p.rubble(0, L * 0.42, 0, (4.5, 2.2), 60, 1.6)
    for s in (-1, 1):
        p.box("ConcreteDark", (s * 2.6, 0, 4.7), (1.0, L if not broken else L * 0.6, 0.6))
    p.box("Concrete", (0, 0, 4.2), (8.6, 1.5, 0.9), chamfer=0.12)
    for s in (-1, 1):
        p.box("Concrete", (s * 2.8, 0, 2.0), (1.3, 1.3, 4.0), chamfer=0.18)
        p.box("ConcreteDark", (s * 2.8, 0, 0.25), (2.0, 2.0, 0.5), chamfer=0.1)
    p.save(name)


def temple(name):
    """The great temple beyond the enemy base: a red-carpeted stair between colonnaded wings, up to
    a needle spire. The camera mostly sees the stair and columns, so the detail is there."""
    p = Piece(33)
    steps = 22
    for i in range(steps):
        z = i * 0.42
        y = i * 0.9
        p.box("Stone", (0, 10 + y, z / 2 + 0.2), (26, 0.92, z + 0.42))
        p.box("Banner", (0, 10 + y - 0.01, z / 2 + 0.23), (7, 0.94, z + 0.44))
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
    p.box("Dark", (0, back - 0.05, top + 4), (6, 0.2, 8))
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
    p.save(name)


# name: (along, across). Every block here is used at exactly this size.
shell("block_office", 14, 6, 3, 11, hole=0.62)
shell("block_shop", 12, 6, 3, 5, hole=0.55, lit=0.2)
shell("block_corner", 10, 8, 3, 8, hole=0.75)
shell("block_flats", 10, 16, 3, 14, hole=0.45, lit=0.2)
shell("block_store", 10, 12, 3, 23, hole=0.6)
shell("block_low", 12, 10, 2, 31, hole=0.55, fh=2.4)
civic("civic_hall", 14, 7, 5.2, 2)
monument("plumb_needle")
bus("bus")
freeway("freeway")
freeway("freeway_broken", broken=True)
temple("great_temple")
frame_tower("frame_tower")
