"""The Called's cannon: cannon.py's size, turntable and muzzle, faired in on a clean stepped plinth."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
rng.seed(3)
start()
part("Bed")
lathe([(1.95, 0.0), (1.95, 0.2), (1.9, 0.25), (1.62, 0.25)], SIDE, 8, rot=(0, 0, math.pi / 8), tone=0.3)
lathe([(1.6, 0.24), (1.6, 0.38), (1.54, 0.43), (1.2, 0.43)], PAINT, 8, rot=(0, 0, math.pi / 8), tone=0.5)
for k in range(8):
    a = math.tau * k / 8
    if k == 6:
        continue
    box((math.cos(a) * 1.7, math.sin(a) * 1.7, 0.33), (0.05, 0.62, 0.045), STRIP if k in (1, 3) else MARK, (0, 0, a), 0)
    # Low raked breastworks on the front and sides.
    if k in (0, 1, 2, 3, 4):
        hull([Matrix.Rotation(a, 3, "Z") @ Vector((x, y, z)) for s in (-1, 1) for x, y, z in ((1.94, s * 0.68, 0.2), (1.74, s * 0.66, 0.2), (1.86, s * 0.6, 0.74), (1.78, s * 0.6, 0.74))], PAINT, 0.03, tone=0.6)
for s in (-1, 1):
    b = Shell([(-1.6, 0.2, 0.25, 0.56, 6, 0.9), (-0.95, 0.2, 0.25, 0.6, 6, 0.9)], x=s * 1.05, nose=0.05, tail=0.05).body(SIDE, 20)
    b.seam(-1.28, 0.014)
cyl((0, 0, 0.44), 1.16, 0.05, RUBBER, "Z", 32)

part("Turret", (0, 0, 0.46), "Bed")
lathe([(1.08, 0.46), (1.08, 0.55), (1.0, 0.6)], SIDE, 32, tone=0.5)
for s in (-1, 1):
    # Smooth cowls either side of the gun, swept forward into a shield.
    c = Shell([(-1.0, 0.13, 0.6, 1.2, 4, 0.8), (-0.4, 0.2, 0.56, 1.62, 5, 0.75), (0.35, 0.24, 0.56, 1.72, 5, 0.72), (0.85, 0.2, 0.58, 1.3, 4, 0.8), (1.08, 0.12, 0.6, 0.95, 3, 0.9)], x=s * 0.62, nose=0.05, tail=0.07).body(tone=0.55, seg=26)
    c.seam(0.5, 0.014, -0.2, 0.7)
    c.seam(-0.5, 0.014, -0.2, 0.7)
    if s > 0:
        c.patch(-0.012, 0.012, -0.45, 0.45, MARK, 0.01)
        c.patch(0.17, 0.33, 0.56, 0.68, GLASS, 0.012)
    else:
        c.patch(0.488, 0.512, -0.45, 0.45, MARK, 0.01)
    hull([(s * x, y, z) for x, y, z in ((0.8, 0.8, 0.62), (0.8, 0.72, 0.62), (1.36, 0.42, 0.66), (1.36, 0.34, 0.66), (0.8, 0.55, 1.6), (0.8, 0.47, 1.6), (1.22, 0.24, 1.45), (1.22, 0.16, 1.45))], PAINT, 0.025, tone=0.45)
box((0, -0.85, 0.72), (0.62, 0.3, 0.26), SIDE, bevel=0.04)
box((0, -1.01, 0.74), (0.44, 0.03, 0.035), STRIP, bevel=0)

part("Gun", (0, 0, 1.32), "Turret")
e = (0.09, 0, 0)
c = (0, 0, 1.32)
R = Euler(e).to_matrix()
n0 = len(__import__("machine_kit")._parts["Gun"])
sl = Shell([(-1.0, 0.2, -0.2, 0.2, 4, 0.9), (-0.5, 0.29, -0.26, 0.28, 5, 0.85), (0.6, 0.27, -0.23, 0.3, 5, 0.8), (1.6, 0.2, -0.17, 0.24, 4, 0.8), (2.1, 0.15, -0.14, 0.17, 3, 0.9)], nose=0.04, tail=0.06).body(tone=0.5, seg=24)
sl.seam(0.75, 0.014, 0, 1)
sl.seam(-0.3, 0.014, 0, 1)
sl.patch(0.2, 0.3, -0.25, 0.7, SIDE, 0.012)
for i in range(4):
    sl.patch(0.21, 0.29, 0.86 + i * 0.12, 0.92 + i * 0.12, RUBBER, 0.008)
lathe([(0.14, 1.9), (0.125, 3.5)], PAINT, 20, (0, 0, 0), "Y", tone=0.4)
lathe([(0.15, 2.5), (0.155, 2.53), (0.155, 2.85), (0.15, 2.88)], MARK, 20, (0, 0, 0), "Y")
Shell([(3.42, 0.15, -0.15, 0.15, 3, 0.95), (3.65, 0.22, -0.18, 0.18, 4, 0.95), (4.2, 0.19, -0.16, 0.16, 4, 0.95)], nose=0.04, tail=0.04).body(STEEL, 18)
cyl((0, 4.205, 0), 0.095, 0.02, RUBBER, "Y", 14)
for o in __import__("machine_kit")._parts["Gun"][n0:]:
    o.data.transform(Matrix.Translation(Vector(c)) @ R.to_4x4())
part("MarkEnemy", (0, 0, 0.46), "Turret")
text("12", (1.085, 0.56, 1.02), 0.3, (math.pi / 2 - 0.22, 0, math.pi - 0.56), WHITE, 0.01)
finish("enemy_cannon", 1024, ao=1.0)
