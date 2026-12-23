"""Packs three CC0 Poly Haven scans into machine_grunge.png, each spread over the full 0..1 range:
red = rust patches with drips (rusty_metal_03), green = scratched plate (metal_plate_02), blue = long
rain streaks (rusty_painted_metal). Usage: python3 grunge.py <folder with the 1k jpgs> <out.png>"""
import sys
from PIL import Image, ImageOps
src, out = sys.argv[1:]
names = ("rusty_metal_03", "metal_plate_02", "rusty_painted_metal")
Image.merge("RGB", [ImageOps.equalize(Image.open(f"{src}/{n}.jpg").convert("L").resize((1024, 1024))) for n in names]).save(out)
