"""The stealable cannon: a heavy field gun on a turntable in a ring of sandbags, 3.6 m across."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
rng.seed(3)
start()
part("Bed")
lathe([(1.72, 0.0), (1.72, 0.2), (1.62, 0.28)], STEEL, 16, tone=0.3)
for k in range(16):
    a = math.tau * (k + 0.5) / 16
    lathe([(0.05, 0), (0.05, 0.05), (0.03, 0.07)], STEEL, 6, (math.cos(a) * 1.5, math.sin(a) * 1.5, 0.28))
lathe([(1.2, 0.26), (1.2, 0.42), (1.12, 0.46)], RUST, 28)
for k in range(28):
    a = math.tau * k / 28
    box((math.cos(a) * 1.23, math.sin(a) * 1.23, 0.34), (0.09, 0.07, 0.12), STEEL, (0, 0, a), 0.008)
# Sandbags, two courses, open at the back.
def bag(x, y, z, yaw, big=1.0):
    o = box((0, 0, 0), (0.56 * big, 0.3, 0.2), SAND, bevel=0.08)
    crumple(o, 0.012)
    o.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Z"))
n = 19
for course in range(3):
    for k in range(n):
        a = math.tau * (k + 0.5 * (course % 2)) / n
        d = (a + math.pi / 2) % math.tau
        gap = 0.42 + 0.22 * course
        if d < gap or d > math.tau - gap:
            continue
        r = 1.92 - course * 0.05 + rng.uniform(-0.03, 0.03)
        bag(math.cos(a) * r, math.sin(a) * r, 0.1 + course * 0.17, a + math.pi / 2 + rng.uniform(-0.08, 0.08))
# Ammunition by the gap.
box((1.25, -1.45, 0.42), (0.7, 0.42, 0.28), RUST, (0, 0, 0.5), 0.015)
box((1.22, -1.43, 0.7), (0.66, 0.4, 0.26), PAINT, (0, 0, 0.62), 0.015)
for i in range(5):
    p = (-1.2 + (i % 3) * 0.17, -1.42 - (i // 3) * 0.17, 0.28)
    lathe([(0.07, 0), (0.07, 0.36), (0.075, 0.37), (0.07, 0.4), (0.05, 0.52), (0.0, 0.62)], [RUST, STEEL][i % 2], 10, p)

part("Turret", (0, 0, 0.46), "Bed")
lathe([(1.05, 0.46), (1.05, 0.54), (0.98, 0.56)], STEEL, 28, tone=0.5)
for s in (-1, 1):
    # Cheek plates carrying the gun, elevating wheel, gunner's seat.
    hull([(s * x, y, z) for x in (0.42, 0.56) for y, z in ((0.75, 0.55), (-0.85, 0.55), (0.3, 1.5), (-0.25, 1.55), (0.55, 1.2))], PAINT, 0.025, tone=0.45)
    cyl((s * 0.55, 0.05, 1.32), 0.17, 0.12, STEEL, "X", 16)
    bolts((s * 0.57, 0.55, 0.65), (s * 0.57, -0.65, 0.65), 5, 0.022, (s, 0, 0))
    # Shield in two swept halves with a gap for the barrel, dented and patched.
    hull([(s * x, y, z) for x, y, z in ((0.3, 0.98, 0.62), (1.3, 0.55, 0.66), (0.3, 0.93, 0.62), (1.3, 0.5, 0.66), (0.3, 0.62, 1.95), (0.95, 0.42, 1.88), (0.3, 0.57, 1.95), (0.95, 0.37, 1.88), (1.28, 0.38, 1.45), (1.28, 0.33, 1.45))], PAINT, 0.012, tone=0.6)
    hull([(s * x, y, z) for x, y, z in ((0.42, 0.98, 0.72), (1.0, 0.73, 0.74), (0.42, 0.93, 0.72), (1.0, 0.68, 0.74), (0.42, 0.85, 1.22), (1.0, 0.6, 1.2), (0.42, 0.8, 1.22), (1.0, 0.55, 1.2))], SIDE, 0.012)
    bolts((s * 0.48, 0.965, 0.8), (s * 0.94, 0.765, 0.8), 3, 0.022, (s * 0.35, 0.9, 0.2))
    bolts((s * 0.48, 0.9, 1.14), (s * 0.94, 0.7, 1.14), 3, 0.022, (s * 0.35, 0.9, 0.2))
    tube([(s * 0.9, 0.42, 0.8), (s * 0.5, -0.3, 0.75)], 0.035, STEEL, 6, 1)
box((0.74, 0.62, 1.5), (0.3, 0.05, 0.12), GLASS, (0.25, 0, -0.35), 0)
lathe([(0.2, -0.015), (0.225, 0), (0.2, 0.015)], STEEL, 18, (-0.72, -0.15, 1.15), "X")
for k in range(3):
    box((-0.72, -0.15, 1.15), (0.025, 0.4, 0.025), STEEL, (k * math.pi / 3, 0, 0), 0)
cyl((-0.64, -0.15, 1.15), 0.03, 0.2, STEEL, "X", 8)
box((-0.78, -0.75, 0.9), (0.34, 0.3, 0.06), CLOTH, bevel=0.02)
tube([(-0.78, -0.75, 0.55), (-0.78, -0.75, 0.88)], 0.035, STEEL, 6, 1)
tube([(-0.78, -0.92, 0.9), (-0.78, -0.98, 1.2)], 0.025, STEEL, 6, 1)
box((-0.78, -0.98, 1.2), (0.32, 0.05, 0.16), CLOTH, bevel=0.02)
box((0.75, -0.55, 0.72), (0.36, 0.5, 0.32), STEEL, bevel=0.02)

part("Gun", (0, 0, 1.32), "Turret", (0, 0, 0))
e = (0.09, 0, 0)
c = (0, 0, 1.32)
R = Euler(e).to_matrix()
def g(x, y, z): return Vector(c) + R @ Vector((x, y, z))
box(g(0, -0.55, 0), (0.5, 0.62, 0.46), STEEL, e, 0.04)
box(g(0.0, -0.9, 0.02), (0.36, 0.14, 0.34), RUST, e, 0.03)
tube([g(0.25, -0.75, 0.1), g(0.4, -0.85, 0.2), g(0.42, -1.0, 0.24)], 0.025, STEEL, 6, 2)
hull([g(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.23, -0.3, -0.2), (0.23, -0.3, 0.2), (0.19, 1.5, -0.12), (0.19, 1.5, 0.1), (0.21, 0.6, 0.21))], PAINT, 0.03, tone=0.4)
lathe([(0.19, -0.3), (0.19, 1.5), (0.155, 1.55), (0.14, 3.55), (0.2, 3.58), (0.21, 3.72), (0.165, 3.74), (0.165, 3.82), (0.21, 3.84), (0.21, 3.98), (0.165, 4.0), (0.165, 4.06), (0.2, 4.08), (0.2, 4.2), (0.1, 4.21), (0.09, 3.9)], PAINT, 20, c, "Y", e, tone=0.55)
for y in (1.75, 2.4, 3.0):
    lathe([(0.17, y - 0.03), (0.175, y), (0.17, y + 0.03)], STEEL, 20, c, "Y", e)
for x in (-0.12, 0.12):
    lathe([(0.075, -0.2), (0.075, 1.75), (0.045, 1.78), (0.045, 2.1), (0.06, 2.1), (0.06, 2.16)], STEEL, 12, g(x, 0, 0.26), "Y", e)
part("MarkPlayer", (0, 0, 0.46), "Turret")
text("12", (0.72, 0.69, 1.42), 0.26, (math.pi / 2 - 0.3, 0, math.pi - 0.38))
part("MarkEnemy", (0, 0, 0.46), "Turret")
for x in (0.62, 0.8):
    box((x, 0.76 - x * 0.12, 1.42), (0.1, 0.015, 0.36), MARK, (0.26, 0, -0.4), 0)
finish("cannon", 1024, ao=1.0)
