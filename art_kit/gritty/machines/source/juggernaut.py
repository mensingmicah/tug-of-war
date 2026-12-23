"""The Juggernaut: an enclosed walking war machine from before the sect, about 10 m wide and 9.5 m tall.
Body, head, flaps and legs are separate parts posed by juggernaut_visual.gd. The body's origin sits
6 m above the ground; legs are built pointing forward (+Y) from their upper joint."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
from machine_kit import _parts
rng.seed(21)
start()

part("Body")
# One long enclosed hull with a ship's prow, and a carapace over it.
keel = Shell([(-3.38, 1.35, -0.75, 0.6, 5, 0.95), (-2.7, 1.95, -1.1, 0.9, 6, 0.95), (2.2, 2.0, -1.08, 0.88, 6, 0.95), (3.1, 1.5, -1.0, 0.86, 5, 0.94), (4.05, 0.55, -0.62, 0.62, 3.5, 0.95)], nose=0.15, tail=0.1).body(tone=0.4, seg=36)
deck = Shell([(-3.2, 1.25, 0.5, 1.0, 4, 0.85), (-2.4, 1.85, 0.5, 1.3, 5, 0.85), (1.9, 1.85, 0.5, 1.3, 5, 0.85), (3.0, 1.45, 0.5, 1.12, 5, 0.85), (3.9, 0.7, 0.45, 0.78, 4, 0.9)], nose=0.12, tail=0.15).body(tone=0.6, seg=32)
for y in (2.45, 0.1, -2.35):
    deck.seam(y, 0.035)
keel.seam(2.5, 0.035, 0.5, 1.0)
deck.patch(0.16, 0.34, 2.95, 3.25, GLASS, 0.02)
deck.patch(0.245, 0.255, 3.35, 3.85, MARK, 0.015)
# Chin plate, still scarred from pushing through walls.
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.5, 4.12, -0.5), (0.4, 4.0, -1.5), (1.75, 3.05, -0.5), (1.6, 2.95, -1.5), (0.4, 3.85, -0.5), (0.4, 3.75, -1.5), (1.6, 2.85, -0.5), (1.5, 2.75, -1.5))], SIDE, 0.06, tone=0.4)
for s in (-1, 1):
    d = Vector((s * 1.35, -1.12, 0)).normalized()
    box(Vector((s * 1.05, 3.62, -0.78)), (1.15, 0.05, 0.05), STRIP, (0, 0, math.atan2(-s * 1.07, 1.25)), 0)
# Fairings above and below the vents, end caps, and the vents themselves.
for s in (-1, 1):
    brow = Shell([(-3.0, 0.08, 0.72, 0.98, 4, 0.8), (-2.2, 0.15, 0.7, 1.16, 5, 0.75), (2.2, 0.15, 0.7, 1.16, 5, 0.75), (3.0, 0.08, 0.72, 0.98, 4, 0.8)], x=s * 2.1, nose=0.06, tail=0.06).body(tone=0.55, seg=20)
    sill = Shell([(-3.0, 0.1, -0.95, -0.55, 4, 0.9), (-2.2, 0.18, -1.12, -0.5, 5, 0.9), (2.2, 0.18, -1.12, -0.5, 5, 0.9), (3.0, 0.1, -0.95, -0.55, 4, 0.9)], x=s * 2.1, nose=0.06, tail=0.06).body(SIDE, 20, tone=0.4)
    for y in (0.7, -0.7):
        brow.seam(y, 0.03, 0, 1)
        sill.seam(y, 0.03, 0, 1)
    for y, l in ((2.32, 0.6), (-2.45, 0.7)):
        box((s * 2.18, y, 0.1), (0.14, l, 1.2), PAINT, bevel=0.05, tone=0.5)
    for y in (1.4, 0.0, -1.4):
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
spine = Shell([(-3.35, 0.5, 1.0, 1.75, 4, 0.8), (-2.6, 0.72, 1.0, 2.3, 5, 0.72), (-0.6, 0.72, 1.0, 2.25, 5, 0.72), (0.15, 0.55, 1.0, 1.6, 4, 0.8)], nose=0.1, tail=0.15).body(tone=0.35, seg=26)
for y in (-0.5, -2.35):
    spine.seam(y, 0.035)
for i in range(6):
    spine.patch(0.17, 0.33, -2.1 + i * 0.26, -1.98 + i * 0.26, VENT, 0.01)
for x in (-0.36, 0.36):
    hull([(x + dx, y, z) for dx in (-0.12, 0.12) for y, z in ((-2.5, 2.0), (-3.2, 1.6), (-3.05, 3.0), (-3.4, 3.0))], SIDE, 0.05, tone=0.4)
    box((x, -3.22, 3.0), (0.14, 0.24, 0.03), RUBBER, bevel=0)
for s in (-1, 1):
    # Shell racks: six tubes each in a smooth casing, tipped back over the deck edge.
    rot = (0.35, 0, 0)
    R = Euler(rot).to_matrix()
    c = Vector((s * 1.42, -1.75, 2.0))
    before = len(_parts["Body"])
    pod = Shell([(-1.05, 0.4, -0.36, 0.36, 5, 0.9), (-0.6, 0.57, -0.5, 0.5, 6, 0.9), (0.95, 0.57, -0.5, 0.5, 6, 0.9)], nose=0.05, tail=0.12).body(tone=0.55, seg=26)
    pod.seam(0.45, 0.03, 0, 1)
    pod.patch(0.247, 0.253, -0.5, 0.4, MARK, 0.012)
    for o in _parts["Body"][before:]:
        o.data.transform(Matrix.Translation(c) @ R.to_4x4())
    for i in range(3):
        for j in range(2):
            p = c + R @ Vector(((i - 1) * 0.35, 0.93, (j - 0.5) * 0.44))
            lathe([(0.13, 0), (0.165, 0.0), (0.165, 0.06), (0.13, 0.06), (0.12, 0.02)], STEEL, 14, p, "Y", rot)
            cyl(p + R @ Vector((0, 0.02, 0)), 0.125, 0.03, RUBBER, "Y", 14, rot)
    box((s * 1.42, -1.5, 1.4), (0.5, 0.9, 0.4), STEEL, bevel=0.04)
box((0.95, 0.75, 1.3), (0.7, 0.6, 0.05), RUST, (0, 0, 0.12), 0.01)
box((-0.95, 0.6, 1.3), (0.6, 0.6, 0.07), SIDE, bevel=0.03)
tube([(-1.45, -2.6, 1.0), (-1.47, -2.65, 3.0), (-1.55, -2.8, 4.1)], 0.025, STEEL, 5, 3)
# Faded fleet number.
text("IV", (2.26, -2.45, 0.12), 0.7, (math.pi / 2, 0, math.pi / 2), MARK, 0.01)
text("IV", (-2.26, -2.45, 0.12), 0.7, (math.pi / 2, 0, -math.pi / 2), MARK, 0.01)

# Vent flaps, hinged at the top edge; two mirrored shapes used three times each.
for n, s in (("FlapR", 1), ("FlapL", -1)):
    part(n, (s * 2.3, 0, 0.66), None, (0, 0, 9))
    box((s * 2.32, 0, 0.1), (0.07, 1.08, 1.1), PAINT, bevel=0.025, tone=0.45)
    box((s * 2.36, 0, 0.1), (0.04, 0.9, 0.86), PAINT, bevel=0.018, tone=0.5)
    for y in (-0.4, 0.4):
        cyl((s * 2.33, y, 0.66), 0.05, 0.2, STEEL, "Y", 8)
part("FlapB", (0, -3.5, 0.62), None, (0, 0, 9))
box((0, -3.53, 0.08), (2.3, 0.07, 1.06), PAINT, bevel=0.025)
for x in (-0.75, 0, 0.75):
    box((x, -3.59, 0.08), (0.6, 0.05, 0.86), PAINT, bevel=0.02)

part("Head", (0, 1.5, 1.3), "Body", (0, 0, 14))
def h(pts, *a, **k):
    return hull([(x, y + 1.5, z + 1.3) for x, y, z in pts], *a, **k)
cyl((0, 1.5, 1.42), 1.05, 0.24, STEEL, "Z", 28)
head = Shell([(0.1, 0.7, 1.5, 2.2, 5, 0.8), (0.8, 1.15, 1.48, 2.46, 5, 0.76), (1.9, 1.2, 1.48, 2.5, 5, 0.74), (2.7, 0.95, 1.46, 2.2, 5, 0.8), (3.2, 0.62, 1.5, 1.9, 4, 0.86)], nose=0.12, tail=0.15).body(tone=0.6, seg=30)
for y in (2.3, 1.0):
    head.seam(y, 0.03)
# A dark band of glass and no lights: nothing on it should read as eyes.
head.patch(0.14, 0.36, 2.52, 2.78, GLASS, 0.018)
head.patch(0.247, 0.253, 1.05, 2.25, MARK, 0.014)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.5, 3.24, 1.42), (0.5, 3.24, 1.62), (1.05, 2.45, 1.42), (1.1, 2.4, 1.66), (0.5, 2.9, 1.4))], SIDE, 0.04)
lathe([(0.32, 0), (0.32, 0.05), (0.0, 0.08)], SIDE, 20, (0.4, 1.4, 2.47))
tube([(0.75, 0.6, 2.3), (0.76, 0.55, 3.1), (0.8, 0.4, 3.7)], 0.02, STEEL, 5, 3)
for s in (-1, 1):
    # Gun arms: trunnion, receiver box, shield, ammunition chute from the turret's back.
    cyl((s * 1.3, 1.45, 1.6), 0.3, 0.45, STEEL, "X", 18)
    arm = Shell([(0.4, 0.2, 1.3, 1.72, 4, 0.85), (0.9, 0.31, 1.2, 1.86, 5, 0.8), (1.7, 0.31, 1.2, 1.84, 5, 0.8), (2.12, 0.24, 1.28, 1.74, 4, 0.9)], x=s * 1.72, nose=0.05, tail=0.08).body(tone=0.5, seg=22)
    arm.seam(1.5, 0.025, 0, 1)
    box((s * 1.72, 2.12, 1.52), (0.44, 0.2, 0.46), STEEL, bevel=0.04)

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
up = Shell([(0.42, 0.44, -0.1, 0.62, 4, 0.8), (1.1, 0.56, -0.28, 0.8, 5, 0.78), (2.1, 0.52, -0.22, 0.72, 5, 0.78), (3.0, 0.4, 0.05, 0.56, 4, 0.8)], nose=0.08, tail=0.1).body(tone=0.55, seg=26)
up.seam(0.95, 0.03, 0, 1)
up.seam(2.35, 0.03, 0, 1)
up.patch(0.2475, 0.2525, 1.1, 2.2, MARK, 0.012)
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
shin = Shell([(-0.55, 0.3, 0.3, 0.6, 4, 0.8), (0.5, 0.52, -0.3, 0.76, 5, 0.75), (1.5, 0.5, -0.32, 0.72, 5, 0.75), (2.6, 0.42, -0.2, 0.6, 5, 0.78)], nose=0.06, tail=0.1).body(tone=0.55, seg=26)
shin.seam(1.9, 0.03, 0, 1)
low = Shell([(2.75, 0.4, -0.22, 0.52, 5, 0.8), (4.0, 0.36, -0.2, 0.46, 5, 0.8), (4.8, 0.28, -0.1, 0.36, 4, 0.85)], nose=0.06, tail=0.04).body(SIDE, 24, tone=0.4)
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
