#!/usr/bin/env python3
"""The twelve pictures of the imbuements, assets/icons/imbue_*.png: the same shapes as their motes, shaders/imbue.gdshader, painted larger."""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
S, OUT = 768, os.path.dirname(os.path.abspath(__file__)) + '/../../assets/icons/'
PLUM, WHITE, GOLD = (58, 20, 66), (255, 250, 236), (255, 204, 40)

def pt(x, y): return (S / 2 + x * S / 2, S / 2 - y * S / 2)
def star(r, ri, n, a0=math.pi / 2, at=(0, 0)):
    return [pt(at[0] + math.cos(a0 + i * math.pi / n) * (r if i % 2 == 0 else ri), at[1] + math.sin(a0 + i * math.pi / n) * (r if i % 2 == 0 else ri)) for i in range(n * 2)]
def oval(d, at, rx, ry, fill): d.ellipse([*pt(at[0] - rx, at[1] + ry), *pt(at[0] + rx, at[1] - ry)], fill=fill)
def poly(d, pts, fill): d.polygon([pt(*p) for p in pts], fill=fill)
def line(d, pts, w, fill):
    q = [pt(*p) for p in pts]; d.line(q, fill=fill, width=int(w * S / 2), joint='curve')
    for x, y in (q[0], q[-1]): r = w * S / 4; d.ellipse([x - r, y - r, x + r, y + r], fill=fill)
def drop(d, at, k, fill):
    x, y = at; oval(d, (x, y - 0.18 * k), 0.34 * k, 0.34 * k, fill); poly(d, [(x - 0.31 * k, y - 0.05 * k), (x, y + 0.62 * k), (x + 0.31 * k, y - 0.05 * k)], fill)
def flame(d, at, k, fill):
    x, y = at; oval(d, (x, y - 0.22 * k), 0.38 * k, 0.38 * k, fill)
    poly(d, [(x - 0.37 * k, y - 0.16 * k), (x - 0.18 * k, y + 0.25 * k), (x - 0.2 * k, y + 0.5 * k), (x + 0.02 * k, y + 0.3 * k), (x + 0.18 * k, y + 0.78 * k), (x + 0.3 * k, y + 0.2 * k), (x + 0.37 * k, y - 0.16 * k)], fill)

def coal(d):
    for at, r in (((-0.12, -0.3), 0.46), ((0.36, 0.2), 0.26), ((-0.26, 0.45), 0.2)):
        poly(d, [(at[0], at[1] + r), (at[0] + r * 0.8, at[1]), (at[0], at[1] - r), (at[0] - r * 0.8, at[1])], (255, 96, 20))
        poly(d, [(at[0], at[1] + r * 0.5), (at[0] + r * 0.4, at[1]), (at[0], at[1] - r * 0.5), (at[0] - r * 0.4, at[1])], (255, 214, 90))
def frost(d):
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 2; c, s = math.cos(a), math.sin(a)
        line(d, [(0, 0), (c * 0.72, s * 0.72)], 0.16, (116, 214, 236))
        for b in (-0.7, 0.7): line(d, [(c * 0.42, s * 0.42), (c * 0.42 + math.cos(a + b) * 0.24, s * 0.42 + math.sin(a + b) * 0.24)], 0.11, (170, 236, 248))
    oval(d, (0, 0), 0.17, 0.17, WHITE)
def lightning(d):
    poly(d, [(0.12, 0.8), (-0.42, -0.06), (-0.06, -0.02), (-0.22, -0.8), (0.46, 0.18), (0.08, 0.14), (0.42, 0.8)], GOLD)
    poly(d, [(0.18, 0.66), (-0.22, 0.05), (0.08, 0.07), (-0.04, -0.4), (0.26, 0.09), (-0.01, 0.11), (0.3, 0.66)], WHITE)
def water(d):
    drop(d, (-0.14, -0.08), 1.15, (20, 164, 176)); drop(d, (0.44, 0.34), 0.55, (60, 196, 204)); oval(d, (-0.3, -0.22), 0.08, 0.13, WHITE)
def bees(d):
    for x in (-0.14, 0.2): oval(d, (x, 0.34), 0.2, 0.3, (226, 236, 248))
    oval(d, (0, -0.14), 0.58, 0.38, (255, 168, 14))
    for x in (-0.2, 0.14): line(d, [(x, 0.18), (x - 0.03, -0.47)], 0.12, PLUM)
    oval(d, (0.34, -0.06), 0.07, 0.07, PLUM)
def blossom(d):
    for i in range(5):
        a = i * math.tau / 5 + math.pi / 2; oval(d, (math.cos(a) * 0.4, math.sin(a) * 0.4), 0.31, 0.31, (255, 150, 160))
    oval(d, (0, 0), 0.34, 0.34, (255, 190, 196)); oval(d, (0, 0), 0.16, 0.16, GOLD)
def gall(d):
    drop(d, (-0.16, -0.1), 1.1, (126, 50, 200)); oval(d, (0.42, 0.36), 0.2, 0.2, (168, 96, 232)); oval(d, (0.3, -0.52), 0.12, 0.12, (168, 96, 232)); oval(d, (-0.3, -0.2), 0.08, 0.08, (214, 180, 255))
def stars(d):
    d.polygon(star(0.72, 0.17, 4, at=(-0.1, -0.08)), fill=(255, 232, 140)); d.polygon(star(0.36, 0.09, 4, at=(0.46, 0.44)), fill=WHITE); d.polygon(star(0.22, 0.06, 4, at=(-0.48, 0.5)), fill=WHITE); d.polygon(star(0.24, 0.1, 4, at=(-0.1, -0.08)), fill=WHITE)
def bed(d):
    for x in (-0.55, 0.55): line(d, [(x, 0.62), (x, -0.62)], 0.19, (84, 88, 152))
    for y in (0.3, 0.0, -0.3): line(d, [(-0.55, y), (0.55, y)], 0.15, (110, 116, 186))
    for x in (-0.55, 0.55): oval(d, (x, 0.66), 0.13, 0.13, GOLD)
def step(d):
    for x, k in ((-0.34, 0.8), (0.22, 1.0)):
        line(d, [(x - 0.22 * k, 0.5 * k), (x + 0.24 * k, 0), (x - 0.22 * k, -0.5 * k)], 0.2 * k, (255, 82, 92))
def eye(d):
    top = [(x / 20, 0.44 * (1 - (x / 20 / 0.76) ** 2)) for x in range(-15, 16)]
    poly(d, top + [(x, -y) for x, y in reversed(top)], (255, 194, 26)); oval(d, (0, 0), 0.27, 0.27, PLUM); oval(d, (0.08, 0.09), 0.08, 0.08, WHITE)
    for x in (-0.4, 0, 0.4): line(d, [(x, 0.56), (x * 1.3, 0.74)], 0.09, (255, 194, 26))
def furnace(d):
    flame(d, (0, -0.1), 1.05, (236, 40, 20)); flame(d, (-0.02, -0.26), 0.66, (255, 150, 20)); flame(d, (-0.02, -0.38), 0.34, (255, 236, 130))

for f in (coal, frost, lightning, water, bees, blossom, gall, stars, bed, step, eye, furnace):
    art = Image.new('RGBA', (S, S)); f(ImageDraw.Draw(art))
    art = art.resize((S, S)); a = art.getchannel('A'); rim = a.filter(ImageFilter.MaxFilter(45))
    out = Image.new('RGBA', (S, S)); out.paste(Image.new('RGBA', (S, S), PLUM + (255,)), mask=rim); out.alpha_composite(art)
    out.resize((192, 192), Image.LANCZOS).save(OUT + 'imbue_%s.png' % f.__name__)
