# blender -b -P compound.py -- outdir
# Compound kit for terrain ruins: T-wall, HESCO bastion, watchtower. Faces -Y, rests on Z=0.
import bpy, sys, math, os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'buildings.py')).read().split('# ---------------- Barracks')[0])
# T-wall: 1.2 wide, 2.6 tall blast wall on an inverted-T footing.
reset()
box("Concrete", (0, 0, 0.2), (1.2, 1.1, 0.4), bevel=0.03)
box("Concrete", (0, 0, 1.45), (1.18, 0.28, 2.1), bevel=0.03)
box("Concrete", (0, 0, 2.55), (1.18, 0.22, 0.1), bevel=0.02)
cyl("Steel", (0, 0, 2.62), 0.05, 0.12, seg=6)
t = export("TWall"); save(out + "/t_wall.glb", [t])
# HESCO: 1 m wire-mesh sand bastion.
reset()
box("Sandbag", (0, 0, 0.5), (1.0, 1.0, 1.0), bevel=0.04)
for z in (0.02, 0.98):
    for (x, y, sx, sy) in ((0, -0.51, 1.02, 0.02), (0, 0.51, 1.02, 0.02), (-0.51, 0, 0.02, 1.02), (0.51, 0, 0.02, 1.02)):
        box("Steel", (x, y, z), (sx, sy, 0.03), bevel=0.0)
for (x, y) in ((-0.51, -0.51), (0.51, -0.51), (-0.51, 0.51), (0.51, 0.51)):
    box("Steel", (x, y, 0.5), (0.03, 0.03, 1.0), bevel=0.0)
h = export("Hesco"); save(out + "/hesco.glb", [h])
# Watchtower: 2 m square, platform at 3 m, sandbag parapet, tin roof.
reset()
for (x, y) in ((-0.85, -0.85), (0.85, -0.85), (-0.85, 0.85), (0.85, 0.85)):
    box("Steel", (x, y, 1.5), (0.14, 0.14, 3.0), bevel=0.0)
    box("Steel", (x, y, 3.9), (0.08, 0.08, 1.4), bevel=0.0)
for z in (1.0, 2.0):
    box("Steel", (0, -0.85, z), (1.7, 0.05, 0.08), rot=(0, 0.5, 0), bevel=0.0)
    box("Steel", (-0.85, 0, z), (0.05, 1.7, 0.08), rot=(0.5, 0, 0), bevel=0.0)
box("Steel", (0, 0, 3.05), (2.0, 2.0, 0.12), bevel=0.0)
for (a, b) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
    sandbags((a[0]*0.95, a[1]*0.95), (b[0]*0.95, b[1]*0.95), 3, z0=3.1)
box("Corrugated", (0, 0.1, 4.65), (2.4, 2.4, 0.06), rot=(-0.12, 0, 0))
box("Steel", (0.6, -1.1, 3.75), (0.35, 0.25, 0.25), rot=(0.4, 0, 0), bevel=0.02)   # searchlight
w = export("Watchtower"); save(out + "/watchtower.glb", [w])
