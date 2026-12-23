"""The Juggernaut: a walking war machine from before the sect, about 10 m wide and 9.5 m tall.
Body, head, flaps and legs are separate parts posed by juggernaut_visual.gd. The body's origin sits
6 m above the ground; legs are built pointing forward (+Y) from their upper joint."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
rng.seed(21)
start()

part("Body")
# Keel: a long riveted hull with a ship's prow.
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in (
    (0.7, 3.9, 0.15), (0.5, 3.5, -0.9), (1.9, 2.5, 0.75), (2.0, 2.4, -0.1), (1.5, 2.3, -1.05),
    (2.1, -2.8, 0.85), (2.1, -2.9, -0.1), (1.5, -2.7, -1.1), (1.5, -3.4, 0.5), (1.4, -3.3, -0.6), (0.7, 3.4, 0.85))], PAINT, 0.06, tone=0.4)
# Upper works, stepped back.
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.75, 2.35, 0.8), (1.6, 2.1, 1.12), (1.85, -2.9, 0.8), (1.7, -2.75, 1.25))], PAINT, 0.05, tone=0.3)
# Prow: brow plates, bridge windows, and a dozer ram on arms.
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.85, 3.72, 0.62), (0.75, 3.35, 1.15), (1.7, 2.7, 1.0), (1.85, 2.75, 0.7), (1.55, 2.0, 1.2))], PAINT, 0.05, tone=0.7)
for x, y, a in ((-1.12, 3.33, 0.88), (-0.45, 3.72, 0.0), (0.0, 3.72, 0), (0.45, 3.72, 0.0), (1.12, 3.33, -0.88)):
    box((x, y - 0.03, 0.72), (0.4, 0.1, 0.2), STEEL, (-0.2, 0, a), 0.02)
    box((x + math.sin(-a) * 0.05, y + 0.03 * math.cos(a), 0.72), (0.3, 0.03, 0.11), GLASS, (-0.2, 0, a), 0)
for s in (-1, 1):
    hull([(s * x, y, z) for x, y, z in ((0.05, 4.75, -1.75), (0.05, 4.45, -0.55), (0.05, 4.3, -0.55), (0.05, 4.4, -1.75), (2.1, 3.45, -1.6), (2.0, 3.35, -0.5), (1.95, 3.2, -0.5), (2.0, 3.15, -1.6))], RUST if s > 0 else SIDE, 0.04)
    for i in range(4):
        x = 0.35 + i * 0.5
        hull([(s * (x + dx), 4.68 - x * 0.62 + dy, z) for dx, dy, z in ((-0.13, 0, -1.5), (0.13, 0, -1.5), (-0.13, -0.18, -1.5), (0.13, -0.18, -1.5), (0, 0.2, -2.15), (0.05, 0.1, -2.15))], STEEL, 0.02)
    tube([(s * 1.1, 3.9, -1.1), (s * 1.25, 2.4, -0.75)], 0.13, STEEL, 10, 1)
    tube([(s * 0.5, 4.2, -0.9), (s * 0.5, 3.2, -0.5)], 0.09, STEEL, 10, 1)
# Side armor: overlapping hung slabs above and below the vents, one replaced, one missing.
for s in (-1, 1):
    for i, (y, l) in enumerate(((2.05, 0.95), (-2.35, 0.85))):
        box((s * 2.22, y, 0.1), (0.16, l, 1.55), PAINT if (s, i) != (1, 1) else RUST, (0, s * 0.05, 0), 0.03)
        for z in (-0.5, 0.7):
            bolts((s * 2.32, y - l * 0.38, z), (s * 2.32, y + l * 0.38, z), 3, 0.04, (s, 0, 0), h=0.035)
    for i, y in enumerate((1.4, 0.0, -1.4)):
        y -= 0.0
        if (s, i) == (-1, 1):
            box((s * 2.2, y, 0.93), (0.1, 1.1, 0.12), RUST)
        else:
            box((s * 2.27, y, 0.93), (0.2, rng.uniform(1.22, 1.32), 0.5), [PAINT, SIDE, PAINT][i], (0, s * -0.3, rng.uniform(-0.03, 0.03)), 0.03)
        box((s * 2.2, y, -0.78), (0.2, 1.25, 0.42), PAINT, (0, s * 0.3, 0), 0.03)
        bolts((s * 2.33, y - 0.5, -0.72), (s * 2.33, y + 0.5, -0.72), 4, 0.035, (s, 0, -0.3), h=0.03)
        # The vent: a hot core behind bars, covered by a flap (separate part).
        box((s * 2.1, y, 0.1), (0.06, 1.02, 0.98), VENT, bevel=0)
        for k in range(5):
            box((s * 2.16, y - 0.42 + k * 0.21, 0.1), (0.07, 0.05, 1.0), STEEL, bevel=0)
        for dy in (-0.57, 0.57):
            box((s * 2.17, y + dy, 0.1), (0.2, 0.1, 1.16), STEEL, bevel=0.02)
# Stern vent, wide.
box((0, -3.42, 0.05), (2.2, 0.06, 0.8), VENT, (0.12, 0, 0), 0)
for k in range(10):
    box((-0.99 + k * 0.22, -3.47, 0.05), (0.05, 0.08, 0.86), STEEL, (0.12, 0, 0), 0)
for x in (-1.2, 1.2):
    box((x, -3.42, 0.05), (0.14, 0.2, 1.05), STEEL, (0.12, 0, 0), 0.02)
# Belly machinery: gear housings, tanks, pipework, and the ground lamp.
box((0, 0.2, -1.25), (1.9, 3.8, 0.5), STEEL, bevel=0.08)
cyl((0, 1.1, -1.55), 0.62, 0.5, STEEL, "Z", 24)
cyl((0, -1.0, -1.55), 0.5, 0.45, RUST, "Z", 24)
for s in (-1, 1):
    cyl((s * 0.95, -0.2, -1.45), 0.26, 2.6, RUST if s < 0 else STEEL, "Y", 14)
    for y in (-0.9, 0.0, 0.9):
        lathe([(0.29, y - 0.05), (0.29, y + 0.05)], STEEL, 14, (s * 0.95, -0.2, -1.45), "Y")
    tube([(s * 0.5, 2.6, -1.0), (s * 0.7, 2.2, -1.5), (s * 0.65, 1.6, -1.75), (s * 0.5, 0.6, -1.7), (s * 0.6, -0.6, -1.85), (s * 0.4, -2.0, -1.5), (s * 0.5, -2.6, -1.0)], 0.07, STEEL, 8, 4)
    tube([(s * 1.4, 2.0, -0.9), (s * 1.45, 1.4, -1.6), (s * 1.4, 0.5, -1.35), (s * 1.42, -0.5, -1.7), (s * 1.4, -1.6, -1.0)], 0.045, RUBBER, 6, 4)
lathe([(0.26, 0), (0.3, 0.1), (0.3, 0.3), (0.18, 0.36)], STEEL, 16, (0, 2.6, -1.42), "Z")
cyl((0, 2.6, -1.43), 0.24, 0.03, LAMP, "Z", 16)
# Hip housings: the legs turn in these.
for s in (-1, 1):
    for y in (1.9, -1.9):
        cyl((s * 1.75, y, 0.0), 0.95, 0.7, STEEL, "X", 22)
        cyl((s * 2.05, y, 0.0), 0.72, 0.5, STEEL, "X", 20)
        for k in range(10):
            a = math.tau * k / 10
            lathe([(0.05, 0), (0.05, 0.05), (0.03, 0.06)], STEEL, 6, (s * 2.1, y + math.cos(a) * 0.84, math.sin(a) * 0.84), "X")
# Deck: turret ring, reactor boiler between the shell racks, stacks at the stern.
cyl((0, 1.5, 1.2), 1.25, 0.24, STEEL, "Z", 32)
bolts((-1.5, 2.05, 1.14), (-1.6, -0.4, 1.19), 7, 0.035, mirror=True)
lathe([(0.5, -1.35), (0.72, -1.25), (0.8, -1.0), (0.8, 1.0), (0.72, 1.25), (0.5, 1.35)], RUST, 24, (0, -1.35, 1.62), "Y")
for y in (-0.95, -0.35, 0.35, 0.95):
    lathe([(0.8, y - 0.07), (0.86, y - 0.06), (0.86, y + 0.06), (0.8, y + 0.07)], STEEL, 24, (0, -1.35, 1.62), "Y")
grille((0, -1.35, 2.46), (0.7, 0.46, 0.12), 5, back=VENT)
for x, y, h, r in ((-0.42, -3.0, 2.0, 0.2), (0.1, -3.08, 2.35, 0.24), (0.62, -2.98, 1.5, 0.18)):
    lathe([(r * 1.25, 0), (r * 1.25, 0.25), (r, 0.3), (r, h - 0.3), (r * 1.18, h - 0.28), (r * 1.18, h), (r * 0.85, h), (r * 0.85, h - 0.4)], RUST, 16, (x, y, 1.15), "Z", (rng.uniform(0.05, 0.12), rng.uniform(-0.05, 0.05), 0))
    lathe([(r * 1.1, h * 0.55), (r * 1.1, h * 0.55 + 0.08)], STEEL, 16, (x, y, 1.15), "Z", (0.08, 0, 0))
tube([(-0.6, -2.95, 1.9), (0.8, -2.95, 1.95)], 0.05, STEEL, 6, 1)
for s in (-1, 1):
    tube([(s * 0.7, -0.3, 1.5), (s * 0.95, 0.1, 1.45), (s * 1.0, 0.4, 1.3), (s * 0.95, 0.7, 1.15)], 0.09, STEEL, 8, 4)
    tube([(s * 0.75, -2.3, 1.9), (s * 0.85, -2.75, 1.8), (s * 0.7, -3.1, 1.4), (s * 0.7, -3.3, 0.7)], 0.08, RUST, 8, 4)
    # Shell racks: six tubes each, tipped back over the deck edge.
    rot = (0.35, 0, 0)
    R = Euler(rot).to_matrix()
    c = Vector((s * 1.42, -1.75, 2.0))
    box(c, (1.12, 1.9, 0.98), PAINT if s < 0 else SIDE, rot, 0.05)
    box(c + R @ Vector((0, -0.2, 0)), (1.22, 0.16, 1.08), STEEL, rot, 0.02)
    box(c + R @ Vector((0, 0.62, 0)), (1.22, 0.16, 1.08), STEEL, rot, 0.02)
    for i in range(3):
        for j in range(2):
            p = c + R @ Vector(((i - 1) * 0.35, 0.93, (j - 0.5) * 0.44))
            lathe([(0.13, 0), (0.165, 0.0), (0.165, 0.1), (0.13, 0.1), (0.12, 0.02)], STEEL, 14, p, "Y", rot)
            cyl(p + R @ Vector((0, 0.02, 0)), 0.125, 0.03, RUST if (i + j) % 3 else RUBBER, "Y", 14, rot)
    box((s * 1.42, -1.5, 1.35), (0.5, 0.9, 0.4), STEEL, bevel=0.04)
    # Handrails, ladder rungs: somebody used to crew this thing.
    rail = [(s * 1.62, 2.0, 1.55), (s * 1.72, 0.6, 1.62), (s * 1.75, -0.5, 1.64)]
    tube(rail, 0.022, STEEL, 5, 1)
    tube([(p[0], p[1], p[2] - 0.22) for p in rail], 0.016, STEEL, 5, 1)
    for x, y, z in ((1.62, 2.0, 1.55), (1.67, 1.3, 1.58), (1.72, 0.6, 1.62), (1.75, -0.5, 1.64)):
        box((s * x, y, z - 0.24), (0.035, 0.035, 0.5), STEEL, bevel=0)
for i in range(7):
    box((2.36, 2.05, -0.62 + i * 0.24), (0.09, 0.4, 0.03), STEEL, bevel=0)
# Patches, hatches, junk tied to the deck, chains and cut cables under the hull.
box((0.95, 0.35, 1.22), (0.75, 0.62, 0.05), RUST, (0.02, 0.03, 0.2), 0.01)
box((-1.1, 0.1, 1.22), (0.6, 0.6, 0.09), STEEL, bevel=0.03)
crumple(box((1.25, -0.35, 1.38), (0.7, 0.55, 0.34), CLOTH, (0, 0, 0.2), 0.1), 0.03)
roll((-1.2, 0.95, 1.33), 0.17, 0.9, "Y")
for x, y, z, n in ((1.5, 2.6, -1.0, 7), (-1.7, 0.4, -1.0, 9), (-1.2, -2.8, -1.0, 6), (0.9, -3.0, -0.9, 10), (1.75, -0.7, -1.0, 6)):
    for i in range(n):
        lathe([(0.05, -0.02), (0.075, 0), (0.05, 0.02)], STEEL, 6, (x, y, z - i * 0.11), "X" if i % 2 else "Y")
for pts in (((-0.9, -2.6, -1.0), (-0.95, -2.7, -1.7), (-0.8, -2.65, -2.3)), ((1.1, 1.9, -1.0), (1.2, 2.0, -1.6), (1.35, 1.95, -2.1)), ((-1.2, 1.8, -1.0), (-1.15, 1.6, -1.8), (-1.3, 1.65, -2.0))):
    tube(pts, 0.03, RUBBER, 5, 4)
# Rag of an old banner on the flank, radio masts.
o = box((-2.36, 2.05, -0.55), (0.03, 0.8, 1.5), CLOTH, (0, -0.06, 0), 0)
bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=5, use_grid_fill=True); bm.to_mesh(o.data); bm.free()
for v in o.data.vertices:
    t = max(0.0, 0.2 - v.co.z)
    v.co.x -= 0.08 * math.sin(v.co.y * 11) * t + 0.03 * t
    if v.co.z < -1.0:
        v.co.z += 0.28 * abs(math.sin(v.co.y * 17 + 1))
tube([(-1.45, -2.6, 1.2), (-1.47, -2.65, 3.0), (-1.55, -2.8, 4.1)], 0.025, STEEL, 5, 3)
tube([(1.45, -2.65, 1.2), (1.45, -2.7, 2.9)], 0.03, STEEL, 5, 1)
for z in (2.2, 2.5, 2.8):
    box((1.45, -2.69, z), (0.7, 0.025, 0.025), STEEL, bevel=0)
# Faded fleet number.
text("IV", (2.41, -2.35, 0.3), 0.85, (math.pi / 2, 0, math.pi / 2), MARK, 0.01)
text("IV", (-2.41, -2.35, 0.3), 0.85, (math.pi / 2, 0, -math.pi / 2), MARK, 0.01)

# Vent flaps, hinged at the top edge; two mirrored shapes used three times each.
for n, s in (("FlapR", 1), ("FlapL", -1)):
    part(n, (s * 2.3, 0, 0.66), None, (0, 0, 9))
    box((s * 2.32, 0, 0.1), (0.07, 1.08, 1.1), PAINT, bevel=0.025, tone=0.45)
    for z in (-0.25, 0.1, 0.45):
        box((s * 2.37, 0, z), (0.05, 0.94, 0.09), PAINT, (0, s * 0.35, 0), 0.015, tone=0.3)
    for y in (-0.4, 0.4):
        cyl((s * 2.33, y, 0.66), 0.05, 0.2, STEEL, "Y", 8)
        box((s * 2.37, y, 0.1), (0.05, 0.07, 1.0), STEEL, bevel=0.01)
part("FlapB", (0, -3.5, 0.62), None, (0, 0, 9))
box((0, -3.53, 0.08), (2.3, 0.07, 1.06), PAINT, bevel=0.025)
for x in (-0.75, 0, 0.75):
    box((x, -3.59, 0.08), (0.6, 0.05, 0.86), PAINT, bevel=0.02)

part("Head", (0, 1.5, 1.3), "Body", (0, 0, 14))
def h(pts, *a, **k):
    return hull([(x, y + 1.5, z + 1.3) for x, y, z in pts], *a, **k)
cyl((0, 1.5, 1.42), 1.05, 0.24, STEEL, "Z", 28)
h([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.75, 1.45, 0.2), (1.2, 0.7, 0.2), (1.2, -0.9, 0.2), (0.8, -1.35, 0.25), (0.62, 1.15, 0.98), (0.95, 0.5, 1.12), (0.95, -0.8, 1.12), (0.7, -1.15, 1.0))], PAINT, 0.05, tone=0.55)
# Brow and cheeks round a slit; one big searchlight set off-centre, a dead one beside it.
h([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.95, 1.52, 0.78), (0.8, 1.3, 1.12), (1.15, 0.6, 1.22), (1.3, 0.72, 0.85), (0.9, 1.35, 0.78))], PAINT, 0.04, tone=0.75)
box((0, 2.9, 1.95), (1.35, 0.08, 0.12), GLASS, (0.28, 0, 0), 0)
h([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.85, 1.62, 0.12), (0.8, 1.62, 0.5), (1.3, 0.85, 0.12), (1.25, 0.8, 0.55), (0.8, 1.3, 0.12), (1.0, 0.8, 0.1))], SIDE, 0.04)
def lamp(x, y, z, r, lit):
    lathe([(r * 0.6, -r * 1.1), (r, -r * 0.5), (r * 1.08, 0), (r * 1.08, r * 0.35), (r * 0.94, r * 0.35), (r * 0.9, r * 0.1)], STEEL, 20, (x, y, z), "Y")
    cyl((x, y + r * 0.13, z), r * 0.92, 0.03, LAMP if lit else GLASS, "Y", 20)
    for k in (-1, 0, 1):
        box((x + k * r * 0.5, y + r * 0.42, z), (0.02, 0.02, r * 1.9), STEEL, bevel=0)
lamp(-0.42, 3.12, 1.72, 0.27, True)
lamp(0.2, 3.14, 1.66, 0.17, False)
lamp(0.55, 3.12, 1.66, 0.13, True)
box((0.45, 1.0, 2.5), (0.7, 0.6, 0.18), STEEL, bevel=0.04)
lathe([(0.32, 0), (0.32, 0.14), (0.24, 0.2)], STEEL, 18, (-0.4, 1.1, 2.4))
box((-0.45, 1.85, 2.5), (0.3, 0.4, 0.26), PAINT, bevel=0.03)
box((-0.45, 2.06, 2.52), (0.2, 0.02, 0.13), GLASS, bevel=0)
bolts((-0.85, 1.9, 2.43), (-0.85, 0.75, 2.43), 5, 0.035, mirror=True)
tube([(0.75, 0.6, 2.4), (0.76, 0.55, 3.1), (0.8, 0.4, 3.7)], 0.02, STEEL, 5, 3)
for s in (-1, 1):
    # Gun arms: trunnion, receiver box, shield, ammunition chute from the turret's back.
    cyl((s * 1.3, 1.45, 1.6), 0.3, 0.45, STEEL, "X", 18)
    box((s * 1.72, 1.35, 1.52), (0.52, 1.5, 0.56), PAINT, bevel=0.04)
    box((s * 1.72, 1.0, 1.82), (0.4, 0.7, 0.16), STEEL, bevel=0.03)
    box((s * 1.72, 2.12, 1.52), (0.44, 0.2, 0.46), STEEL, bevel=0.04)
    hull([(s * 2.0, 2.0, 1.15), (s * 2.0, 2.0, 1.95), (s * 2.08, 2.0, 1.2), (s * 2.08, 2.0, 1.9), (s * 2.0, 0.8, 1.1), (s * 2.0, 0.8, 2.0), (s * 2.08, 0.8, 1.15), (s * 2.08, 0.8, 1.95)], SIDE if s > 0 else PAINT, 0.02)
    for i in range(9):
        t = i / 8
        box((s * (0.85 + 0.75 * t), 0.35 + 0.3 * math.sin(t * 3.1) - 0.0, 1.85 + 0.28 * math.sin(t * 3.14) - 0.1 * t), (0.13, 0.3, 0.2), RUST, (0, s * (t - 0.5) * 1.8, 0), 0.015)

for n, s in (("BarrelsR", 1), ("BarrelsL", -1)):
    part(n, (s * 1.72, 2.2, 1.5), "Head", (0, 0, 18))
    c = Vector((s * 1.72, 0, 1.5))
    for k in range(6):
        a = math.tau * k / 6
        lathe([(0.05, 2.15), (0.05, 4.35), (0.062, 4.36), (0.062, 4.52), (0.03, 4.52), (0.03, 4.4)], STEEL, 8, c + Vector((math.cos(a) * 0.12, 0, math.sin(a) * 0.12)), "Y")
    for y, r in ((2.35, 0.2), (3.2, 0.19), (4.15, 0.19)):
        cyl(c + Vector((0, y, 0)), r, 0.1, STEEL, "Y", 16)

# Thigh, 3.4 m from hip to knee, broad and armored on top.
part("Upper", (0, 0, 0), None, (12, 0, 0))
cyl((0, 0, 0), 0.62, 0.9, STEEL, "X", 22)
cyl((0, 0, 0), 0.3, 1.16, STEEL, "X", 14)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.34, 0.2, 0.45), (0.34, 0.2, -0.45), (0.26, 3.1, 0.3), (0.26, 3.1, -0.32), (0.4, 1.3, 0.48), (0.4, 1.3, -0.42))], STEEL, 0.05)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.55, 0.55, 0.52), (0.42, 0.45, 0.74), (0.46, 2.9, 0.4), (0.34, 2.85, 0.6), (0.6, 1.5, 0.55), (0.46, 1.5, 0.82))], PAINT, 0.05)
hull([(s, y, z) for s in (0.42, 0.52) for y, z in ((0.7, 0.45), (2.6, 0.36), (2.45, -0.2), (0.95, -0.25))], PAINT, 0.03, mirror=True)
bolts((0.53, 0.95, 0.3), (0.53, 2.4, 0.25), 4, 0.04, (1, 0, 0), h=0.035, mirror=True)
box((0.05, 1.05, 0.8), (0.55, 0.5, 0.06), RUST, (-0.05, 0, 0.12), 0.01)
for s in (-1, 1):
    cyl((s * 0.2, 1.3, -0.56), 0.13, 1.7, STEEL, "Y", 12)
    cyl((s * 0.2, 2.5, -0.5), 0.07, 1.1, LAMP if False else STEEL, "Y", 10)
    cyl((s * 0.36, 3.4, 0), 0.5, 0.18, STEEL, "X", 20)
tube([(0.4, 0.2, 0.5), (0.62, 0.9, 0.2), (0.6, 2.0, 0.1), (0.5, 3.0, 0.35), (0.35, 3.4, 0.55)], 0.05, RUBBER, 6, 4, mirror=True)

# Shin, 5.9 m from knee to ankle; +Z is the side facing away from the body.
part("Lower", (0, 0, 0), None, (16, 0, 0))
cyl((0, 0, 0), 0.52, 0.52, STEEL, "X", 22)
cyl((0, 0, 0), 0.26, 1.05, STEEL, "X", 14)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.24, -0.35, 0.35), (0.24, -0.3, -0.2), (0.36, 0.9, 0.42), (0.36, 0.9, -0.36), (0.2, 5.3, 0.2), (0.2, 5.3, -0.2))], STEEL, 0.05)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.3, -0.55, 0.42), (0.22, -0.62, 0.62), (0.56, 0.7, 0.42), (0.4, 0.7, 0.78), (0.46, 2.6, 0.36), (0.32, 2.5, 0.62))], PAINT, 0.05)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.44, 2.75, 0.3), (0.3, 2.7, 0.56), (0.36, 4.7, 0.22), (0.24, 4.6, 0.44))], SIDE, 0.04)
hull([(s, y, z) for s in (0.38, 0.47) for y, z in ((0.5, 0.35), (2.3, 0.28), (2.1, -0.25), (0.8, -0.35))], PAINT, 0.03, mirror=True)
bolts((0.0, 0.2, 0.74), (0.0, 2.2, 0.68), 4, 0.045, (0, 0, 1), h=0.04)
bolts((0.0, 3.0, 0.55), (0.0, 4.4, 0.46), 3, 0.045, (0, 0, 1), h=0.04)
for s in (-1, 1):
    cyl((s * 0.17, 2.4, -0.42), 0.12, 2.0, STEEL, "Y", 12)
    cyl((s * 0.17, 4.2, -0.34), 0.065, 1.9, STEEL, "Y", 10)
    box((s * 0.17, 1.35, -0.36), (0.16, 0.2, 0.3), STEEL)
    box((s * 0.17, 5.1, -0.28), (0.14, 0.2, 0.25), STEEL)
tube([(0.3, 0.2, -0.3), (0.5, 1.2, -0.42), (0.42, 3.0, -0.2), (0.32, 4.6, -0.3), (0.2, 5.5, -0.3)], 0.045, RUBBER, 6, 4, mirror=True)
for y in (2.68, 4.85):
    box((0, y, 0), (0.74 if y < 3 else 0.56, 0.12, 0.72 if y < 3 else 0.56), STEEL, bevel=0.02)
cyl((0, 5.75, 0), 0.34, 0.7, STEEL, "X", 18)

# Foot: a splayed pad with four claws, ankle 0.9 m up.
part("Foot", (0, 0, 0), None, (22, 0, 0))
lathe([(0.98, 0.06), (1.0, 0.2), (0.86, 0.34), (0.5, 0.52), (0.42, 0.7), (0.3, 0.78)], STEEL, 20, tone=0.4)
for s in (-1, 1):
    box((s * 0.42, 0, 0.72), (0.14, 0.5, 0.62), STEEL, bevel=0.05)
for k in range(4):
    a = math.tau * (k + 0.5) / 4
    R = Matrix.Rotation(a, 3, "Z")
    hull([R @ Vector(p) for p in ((-0.34, 0.45, 0.0), (0.34, 0.45, 0.0), (-0.3, 0.45, 0.5), (0.3, 0.45, 0.5), (-0.26, 1.2, 0.0), (0.26, 1.2, 0.0), (-0.2, 1.1, 0.36), (0.2, 1.1, 0.36), (-0.1, 1.62, 0.0), (0.1, 1.62, 0.0))], PAINT if k % 2 else STEEL, 0.04)
    p = R @ Vector((0, 0.8, 0.46))
    cyl(R @ Vector((0, 0.72, 0.52)), 0.09, 0.62, STEEL, "Y", 10, (-0.45, 0, a))
finish("juggernaut", 2048, ao=1.6)
