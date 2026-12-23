"""The Called's armored vehicle: a tall tracked crawler with a ram prow, 3.5 m long and 2.2 m wide."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
rng.seed(9)
start()
part("Hull")
# Track housings along both sides, like old rhomboid tanks.
for s in (-1, 1):
    hull([(s * x, y, z) for x in (0.62, 1.06) for y, z in ((1.72, 0.92), (1.45, 1.16), (-1.4, 1.02), (-1.7, 0.8), (-1.62, 0.7), (1.62, 0.8))], PAINT, 0.03, tone=0.5)
    hull([(s * x, y, z) for x in (1.05, 1.11) for y, z in ((1.5, 0.98), (1.25, 1.1), (-1.3, 0.98), (-1.5, 0.82), (-1.35, 0.52), (1.3, 0.52))], PAINT, 0.02, tone=0.7)
    box((s * 1.12, 0.05, 0.78), (0.03, 0.62, 0.4), SIDE, bevel=0.012)
    bolts((s * 1.12, 1.2, 0.98), (s * 1.12, -1.2, 0.9), 8, 0.017, (s, 0, 0))
    for i in range(5):
        y = 1.1 - i * 0.55
        lathe([(0.12, -0.14), (0.2, -0.14), (0.21, 0.1), (0.12, 0.13), (0.05, 0.16)], STEEL, 14, (s * 0.84, y, 0.27), "X", (0, 0, 0 if s > 0 else math.pi))
    for y, z, r in ((1.45, 0.72, 0.26), (-1.45, 0.6, 0.24)):
        lathe([(r * 0.8, -0.16), (r, -0.14), (r, 0.14), (0.08, 0.16)], STEEL, 12, (s * 0.84, y, z), "X", (0, 0, 0 if s > 0 else math.pi))
# Hull between them, prow like a ploughshare, casemate with a pale steep front.
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.6, 1.3, 0.35), (0.6, -1.6, 0.4), (0.6, 1.3, 0.9), (0.6, -1.7, 0.95))], STEEL, 0.03)
for s in (-1, 1):
    hull([(s * x, y, z) for x, y, z in ((0.0, 2.02, 0.28), (0.0, 1.86, 1.0), (0.0, 1.7, 0.3), (0.0, 1.6, 1.0), (0.62, 1.5, 0.34), (0.62, 1.42, 0.95), (0.6, 1.35, 0.34))], PAINT if s < 0 else SIDE, 0.02)
box((0, 1.94, 0.66), (0.05, 0.06, 0.8), STEEL, (0.2, 0, 0), 0.015)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.62, 1.25, 0.92), (0.72, 0.6, 1.0), (0.72, -1.0, 1.0), (0.6, -1.5, 0.95), (0.42, 0.78, 1.52), (0.5, 0.45, 1.58), (0.5, -0.85, 1.58), (0.42, -1.2, 1.4))], PAINT, 0.035, tone=0.65)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.4, 1.22, 1.06), (0.34, 0.95, 1.44), (0.4, 1.27, 1.06), (0.34, 1.0, 1.45))], PAINT, 0.012, tone=0.95)
box((0, 1.1, 1.33), (0.44, 0.05, 0.06), GLASS, (0.58, 0, 0), 0)
bolts((-0.33, 1.24, 1.1), (0.33, 1.24, 1.1), 4, 0.016, (0, 0.8, 0.55))
for s in (-1, 1):
    box((s * 0.66, 0.0, 1.27), (0.04, 0.6, 0.36), PAINT, (0, s * -0.36, 0), 0.015, tone=0.3)
    box((s * 0.68, 0.0, 1.33), (0.04, 0.3, 0.05), GLASS, (0, s * -0.36, 0), 0)
    cyl((s * 0.84, 1.42, 1.18), 0.08, 0.13, STEEL, "Y", 14)
    cyl((s * 0.84, 1.49, 1.18), 0.065, 0.02, LAMP, "Y", 14)
    tube([(s * 0.96, 0.9, 1.12), (s * 0.96, 0.9, 1.24), (s * 0.96, -0.9, 1.18), (s * 0.96, -0.9, 1.06)], 0.014, STEEL, 5, 1)
# Engine louvres, twin upright exhausts, slung kit.
grille((0, -1.42, 1.26), (0.66, 0.42, 0.08), 5, rot=(-0.55, 0, 0))
for x in (-0.55, 0.55):
    lathe([(0.075, 0), (0.075, 0.3), (0.05, 0.34), (0.05, 0.85), (0.065, 0.86), (0.065, 0.95), (0.045, 0.95), (0.045, 0.8)], RUST, 10, (x, -1.38, 1.0), "Z", (0.12, 0, 0))
roll((0.84, -0.55, 1.13), 0.1, 0.75, "Y")
box((-0.84, -0.5, 1.13), (0.3, 0.5, 0.18), RUST, bevel=0.015)
box((-0.84, 0.35, 1.18), (0.26, 0.4, 0.16), PAINT, bevel=0.015)
for i in range(4):
    box((0.84, 0.15 + i * 0.17, 1.13), (0.32, 0.14, 0.05), STEEL, bevel=0.01)
tube([(-0.5, -1.75, 0.9), (-0.2, -1.84, 0.72), (0.2, -1.84, 0.72), (0.5, -1.75, 0.9)], 0.025, STEEL, 6, 4)
# A pole with a torn dark red pennant.
tube([(-0.42, -1.05, 1.4), (-0.43, -1.12, 2.75)], 0.016, STEEL, 6, 1)
bm = bmesh.new()
g = [[bm.verts.new((-0.43 + 0.05 * math.sin(i * 1.1) * i / 6, -1.13 - i * 0.1, 2.7 - j * 0.14 - 0.012 * i * i * 0.4 + (0.05 * (j - 1.5) * i / 6))) for j in range(4)] for i in range(7)]
for i in range(6):
    for j in range(3):
        bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
r = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.012)
from machine_kit import _finish, _mesh
_finish(_mesh(bm, "flag"), "flag", CLOTH, 0, (0, 0, 0), (0, 0, 0))
part("Link", (0, 0, 0), None, (0, 0, 5))
box((0, 0, 0), (0.36, 0.11, 0.035), STEEL, bevel=0.01, tone=0.4)
box((0, 0, -0.028), (0.36, 0.028, 0.035), STEEL, bevel=0, tone=0.6)

part("Turret", (0, -0.1, 1.58), "Hull")
lathe([(0.44, 1.56), (0.44, 1.64), (0.47, 1.66), (0.45, 1.9), (0.36, 2.0), (0.12, 2.04)], PAINT, 10, (0, -0.1, 0), tone=0.75)
hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.24, 0.42, 1.65), (0.24, 0.42, 1.92), (0.34, 0.1, 1.65), (0.3, 0.1, 1.98), (0.24, 0.0, 1.98))], SIDE, 0.02)
lathe([(0.17, 0), (0.17, 0.1), (0.13, 0.13)], STEEL, 14, (0.1, -0.25, 1.99))
for k in range(5):
    a = math.tau * k / 5 + 0.3
    box((0.1 + math.cos(a) * 0.17, -0.25 + math.sin(a) * 0.17, 2.05), (0.03, 0.07, 0.05), GLASS, (0, 0, a), 0)
box((0, -0.62, 1.78), (0.5, 0.2, 0.24), STEEL, bevel=0.025)
bolts((-0.3, 0.02, 1.99), (0.0, 0.14, 1.99), 3, 0.016)
part("Gun", (0, 0.35, 1.8), "Turret")
box((0, 0.46, 1.8), (0.4, 0.14, 0.24), STEEL, bevel=0.03)
for x in (-0.1, 0.1):
    lathe([(0.055, 0.5), (0.055, 0.8), (0.036, 0.83), (0.034, 1.42), (0.052, 1.43), (0.052, 1.58), (0.028, 1.58), (0.026, 1.45)], STEEL, 10, (x, 0, 1.8), "Y")
part("MarkEnemy", (0, 0, 0), "Hull")
for s in (-1, 1):
    for y in (-0.62, -0.8):
        box((s * 1.115, y, 0.76), (0.012, 0.09, 0.32), MARK, bevel=0)
finish("crawler", 1024, ao=0.8)
