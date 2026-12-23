"""The Called's command tank: the same size, tracks and gun as tank.py, in smooth enclosed bodywork."""
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from machine_kit import *
rng.seed(4)
start()
part("Hull")
hull([(s * 1.0, y, z) for s in (-1, 1) for y, z in ((2.3, 0.75), (1.9, 0.42), (-2.3, 0.45), (-2.5, 0.9), (2.0, 1.0), (-2.5, 1.1))], STEEL, 0.04)
# One smooth hull between two long fairings that cover all but the bottom run of the tracks.
body = Shell([(-2.62, 1.08, 0.85, 1.38, 5, 0.94), (-1.5, 1.12, 0.7, 1.5, 6, 0.9), (0.6, 1.12, 0.62, 1.47, 6, 0.9), (1.7, 1.1, 0.6, 1.2, 5, 0.9), (2.72, 1.0, 0.66, 0.86, 4, 0.92)], nose=0.09, tail=0.12).body(seg=32)
pod = Shell([(-2.78, 0.33, 0.72, 1.12, 4, 0.86), (-2.1, 0.38, 0.56, 1.42, 5, 0.8), (-0.4, 0.4, 0.54, 1.5, 5, 0.78), (1.3, 0.39, 0.54, 1.36, 5, 0.78), (2.3, 0.36, 0.6, 1.1, 4, 0.8), (2.86, 0.27, 0.72, 0.9, 3, 0.86)], x=1.36, nose=0.07, tail=0.1).body(tone=0.55, mirror=True)
for y in (1.62, 0.55, -0.55, -1.65):
    pod.seam(y, u0=-0.2, u1=0.42, mirror=True)
pod.patch(-0.085, -0.045, -2.3, 2.1, SIDE, 0.012, tone=0.4, mirror=True)
pod.patch(-0.2, -0.11, -2.2, 1.9, SIDE, 0.014, tone=0.3, mirror=True)
pod.patch(0.045, 0.06, -1.5, 0.4, MARK, 0.008, mirror=True)
pod.patch(0.14, 0.36, -1.45, -0.75, SIDE, 0.012, tone=0.6, mirror=True)
for i in range(6):
    pod.patch(0.17, 0.33, -1.4 + i * 0.1, -1.36 + i * 0.1, RUBBER, 0.016, mirror=True)
# Panels, driver's glass, headlamp blades, deck slots.
for y in (1.45, 0.7, -1.02):
    body.seam(y, u0=0.02, u1=0.48)
body.patch(0.17, 0.33, 1.0, 1.36, GLASS, 0.014)
body.patch(0.13, 0.155, 1.5, 2.5, SIDE, 0.012, both=True)
body.patch(0.2475, 0.2525, 1.46, 2.6, MARK, 0.01)
pod.patch(0.12, 0.38, 2.42, 2.5, LAMP, 0.012, mirror=True)
for x in (-0.5, 0.5):
    box((x, -1.72, 1.475), (0.84, 1.2, 0.06), SIDE, (0.03, 0, 0), 0.025)
    for i in range(7):
        box((x, -1.24 - i * 0.16, 1.515 - i * 0.004), (0.7, 0.07, 0.03), RUBBER, (0.35, 0, 0), 0)
box((0, -2.66, 1.17), (1.7, 0.05, 0.05), STRIP, bevel=0)
box((0, -2.64, 1.17), (1.84, 0.06, 0.12), RUBBER, bevel=0.01)
for s in (-1, 1):
    box((s * 0.7, -2.62, 0.96), (0.42, 0.12, 0.12), STEEL, bevel=0.03)
    box((s * 0.7, 2.62, 0.62), (0.1, 0.2, 0.16), STEEL, bevel=0.03)
for s in (-1, 1):
    for i in range(6):
        lathe([(0.2, -0.2), (0.3, -0.2), (0.32, -0.16), (0.32, 0.12), (0.28, 0.16), (0.08, 0.17)], STEEL, 14, (s * 1.36, 1.55 - i * 0.62, 0.42), "X", (0, 0, 0 if s > 0 else math.pi))
    for y, z, r in ((2.12, 0.62, 0.3), (-2.15, 0.62, 0.32)):
        lathe([(r * 0.8, -0.2), (r, -0.18), (r, 0.18), (0.1, 0.19)], STEEL, 12, (s * 1.36, y, z), "X", (0, 0, 0 if s > 0 else math.pi))
part("Link", (0, 0, 0), None, (0, 0, 6))
box((0, 0, 0), (0.5, 0.15, 0.045), STEEL, bevel=0.012, tone=0.4)
box((0, 0, -0.035), (0.5, 0.035, 0.04), STEEL, bevel=0, tone=0.6)
box((0, 0, 0.05), (0.08, 0.08, 0.08), STEEL, bevel=0.02, tone=0.5)

part("Turret", (0, 0.1, 1.46), "Hull")
cyl((0, 0.1, 1.5), 1.0, 0.1, RUBBER, seg=28)
tur = Shell([(-1.75, 0.62, 1.72, 2.0, 4, 0.8), (-1.1, 0.95, 1.6, 2.14, 5, 0.76), (-0.2, 1.18, 1.56, 2.22, 5, 0.72), (0.6, 1.06, 1.56, 2.18, 5, 0.72), (1.45, 0.62, 1.6, 1.98, 4, 0.78)], nose=0.1, tail=0.12).body(seg=32, tone=0.6)
for y in (0.72, -0.85):
    tur.seam(y, u0=-0.02, u1=0.52)
tur.patch(-0.02, 0.03, -0.75, 0.62, SIDE, 0.014, tone=0.4, both=True)
tur.patch(0.045, 0.06, -0.75, 0.62, MARK, 0.01, both=True)
tur.patch(0.2, 0.3, -1.6, -0.95, SIDE, 0.012, tone=0.4)
# Flush hatch, low sight pod with a dark band of glass, faired gun mount on the roof.
lathe([(0.36, 0), (0.36, 0.05), (0.32, 0.075), (0.0, 0.085)], SIDE, 24, (-0.36, -0.3, 2.2), tone=0.5)
sight = Shell([(-0.3, 0.17, 2.18, 2.36, 4, 0.8), (0.1, 0.24, 2.16, 2.46, 4, 0.8), (0.34, 0.2, 2.18, 2.42, 4, 0.8)], x=0.42, nose=0.05, tail=0.05).body(seg=18, tone=0.5)
box((0.42, 0.335, 2.31), (0.3, 0.03, 0.09), GLASS, bevel=0)
mount = Shell([(-0.75, 0.1, 2.16, 2.3, 3, 0.9), (-0.45, 0.16, 2.14, 2.42, 4, 0.8), (-0.05, 0.1, 2.2, 2.36, 4, 0.9)], x=0.42, nose=0.04, tail=0.04).body(SIDE, 16)
for s in (-1, 1):
    tube([(s * 0.45, -1.45, 2.05), (s * 0.45, -1.5, 3.1)], 0.012, STEEL, 5, 1)
box((0, -1.76, 1.88), (0.7, 0.04, 0.035), STRIP, bevel=0)

part("Gun", (0, 1.2, 1.86), "Turret")
Shell([(0.9, 0.34, 1.64, 2.08, 5, 0.85), (1.5, 0.27, 1.68, 2.04, 4, 0.85), (1.95, 0.17, 1.72, 2.0, 3, 0.9)], nose=0.05).body(SIDE, 20)
lathe([(0.13, 1.7), (0.13, 3.0), (0.115, 3.05), (0.11, 4.05)], PAINT, 20, (0, 0, 1.86), "Y", tone=0.45)
lathe([(0.15, 2.5), (0.155, 2.54), (0.155, 3.0), (0.14, 3.04)], SIDE, 20, (0, 0, 1.86), "Y")
Shell([(4.0, 0.13, 1.74, 1.98, 3, 0.9), (4.2, 0.18, 1.72, 2.0, 4, 0.9), (4.58, 0.16, 1.74, 1.98, 4, 0.9)], nose=0.03, tail=0.03).body(STEEL, 16)
cyl((0, 4.585, 1.86), 0.075, 0.02, RUBBER, "Y", 14)
part("MarkEnemy", (0, 0.1, 1.46), "Turret")
text("20", (0.0, -0.62, 2.222), 0.42, (0, 0, math.pi), STEEL, 0.006)
finish("enemy_tank", 2048)
