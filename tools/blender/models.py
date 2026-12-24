"""All game models. Style: monolithic, brutalist, matte, few big shapes with small detail for scale.
Usage: python tools/blender/models.py [name ...]   (needs `pip install bpy`)"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
from detail import Loft, Quad, Drum, plate, plates, hull as skin, clad, ladder, rail, ram, hose, lamp, frustum, mass, slab, pipe, ring, walk, cage, wheel, _n
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); R = random.Random(4)
from mathutils import Vector, Matrix, Euler, noise
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau
REG = {}
def model(f): REG[f.__name__] = f; return f

def plinth(M, w, h=.35, m='concrete2', d=None):
    """The footing: fitted kerb stones that lean in, paving a hand lower inside."""
    M.floor = .34; a, b = (w-.08)/2, ((d or w)-.08)/2; k = .30; rr = random.Random(int(w*10)); frustum(M, m, (0,0), (a-.12,b-.12), (a-.14,b-.14), -.6, h-.06)
    for i, (l, o) in enumerate(((a,b),(b,a),(a,b),(b,a))):
        r = Matrix.Rotation(i*pi/2, 3, 'Z'); n = max(2, round(l*2/1.5)); us = [0]+[(j+rr.uniform(-.14,.14))/n for j in range(1, n)]+[1]; q = Quad((-l,-o,-.6),(l,-o,-.6),(l-.05,-o+.05,h),(-l+.05,-o+.05,h)); t = Quad((-l+.05,-o+.05,h),(l-.05,-o+.05,h),(l-k,-o+k,h),(-l+k,-o+k,h))
        plates(M, m, lambda u, v, q=q, r=r: r @ q(u, v), us, [0,1], .025, -.12, .12, .03, out=r @ Vector((0,-1,0)), jitter=.02, rng=rr); plates(M, m, lambda u, v, t=t, r=r: r @ t(u, v), us, [0,1], .025, -.05, .05, .02, out=Vector((0,0,1)), jitter=.012, rng=rr)
    n = max(2, round(a*2/1.3)); f = Quad((-a+k,-b+k,h-.06),(a-k,-b+k,h-.06),(a-k,b-k,h-.06),(-a+k,b-k,h-.06)); plates(M, 'stone', f, [i/n for i in range(n+1)], [i/n for i in range(n+1)], .022, -.01, .04, .012, jitter=.012, rng=rr)
def ribs(M, m, x, y, z, w, n, h, t=.06, step=.25, axis='x'):
    for i in range(n):
        o = (i-(n-1)/2)*step; M.box(m, (x+(o if axis=='x' else 0), y+(o if axis=='y' else 0), z), (t if axis=='x' else w, w if axis=='x' else t, h), bevel=.012)
def np_(z, rows):
    """y at height z along an outline [(y, z)] that rises or falls."""
    q = sorted(((b, a) for a, b in rows)); 
    if z <= q[0][0]: return q[0][1]
    for (z0, y0), (z1, y1) in zip(q, q[1:]):
        if z <= z1: return y0+(y1-y0)*(z-z0)/max(z1-z0, 1e-6)
    return q[-1][1]
def curve(q, n):
    """More points along an open outline, so it bends."""
    q = [Vector(p) for p in q]; r = []
    for i in range(len(q)-1):
        a, b, c, d = q[max(i-1, 0)], q[i], q[i+1], q[min(i+2, len(q)-1)]
        for k in range(n): t = k/n; p = .5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3); r.append((p.x, p.y))
    return r+[tuple(q[-1])]
def vent(M, at, w, h, n=6, rot=0, m='dark'):
    a = math.radians(rot)
    for i in range(n): M.box(m, (at[0], at[1], at[2]+i*h/n), (w, .10, h/n*.55), rot=(28,0,rot), bevel=.008)

@model
def hub(M):
    # a stepped ziggurat fortress, 12 x 12 m, 15 m tall
    M.box('concrete2', (0,0,-1), (12,12,1.6), taper=(.98,.98), bevel=.1)
    for s in (0,90,180,270):   # four battered buttress walls with a doorway on each side
        a = math.radians(s); f = lambda x,y: (x*cos(a)-y*sin(a), x*sin(a)+y*cos(a))
        for sx in (-1,1): x,y = f(sx*3.55,4.75); M.box('concrete', (x,y,.55), (3.6,2.3,5.2), taper=(.82,.55), rot=(0,0,s), shift=(-sx*.1,-.5), bevel=.10)
        x,y = f(0,5.15); M.box('dark', (x,y,.55), (3.0,.7,2.6), rot=(0,0,s), bevel=.03); x,y = f(0,5.55); M.box('glow', (x,y,3.12), (2.6,.10,.07), rot=(0,0,s), bevel=.01)
        x,y = f(0,4.9); M.box('concrete', (x,y,3.2), (4.2,1.6,1.5), taper=(.95,.6), rot=(0,0,s), shift=(0,-.3), bevel=.08)
    M.box('concrete', (0,0,.5), (9.2,9.2,6.6), taper=(.80,.80), bevel=.14); M.box('concrete2', (0,0,7.05), (7.5,7.5,.35), bevel=.05)
    M.box('concrete', (0,0,7.4), (6.4,6.4,3.6), taper=(.74,.74), bevel=.12); M.box('dark', (0,0,10.95), (4.9,4.9,.4), bevel=.04); M.box('concrete', (0,0,11.3), (3.9,3.9,3.0), taper=(.55,.8), bevel=.1)
    for s in (-1,1): M.box('concrete2', (s*2.9,0,7.4), (.5,3.2,2.6), taper=(.6,.8), bevel=.05); vent(M, (0,s*3.0,8.0), 2.4, 1.4, 7, 0 if s<0 else 180)
    M.cyl('dark', (0,0,14.2), .10, 5.5, .03); M.cyl('steel', (.9,.3,14.1), .05, 3.2, .02); M.ball('glow', (0,0,19.6), .13)
    M.part('dish', (-1.0,-.4,14.2)); M.cyl('dark', (-1.0,-.4,14.2), .12, .8); M.lathe('hull', (-1.0,-.4,15.0), [(.05,0),(.6,.08),(1.1,.30),(1.25,.45),(1.2,.45),(.6,.16),(.02,.1)], rot=(-55,0,0))

@model
def smelter(M):
    # a furnace: buttressed block, a hearth sunk deep into its front, two banded stacks
    M.fine = .8; plinth(M, 4); mass(M, (0,-.35,.3), (1.66,1.42), (1.22,.98), 2.45, dict(front=[0,.24,.76,1],back=3,left=3,right=3), [0,.36,.68,1], {('front',1,0):'dark',('left',1,1):'vent',('right',1,1):'vent',('back',1,1):'vent',('front',1,2):'slit'}, thick=.24, seed=8)
    for s in (-1,1):   # cheeks and lintel of the hearth
        slab(M, 'stone', s*.88, .34, [(.55,.25),(1.78,.25),(1.72,.75),(1.45,1.55),(.55,1.75)], .04); slab(M, 'hull2', s*.68, .08, [(.6,.3),(1.62,.3),(1.40,1.38),(.6,1.38)], .015); frustum(M, 'stone', (s*1.66,-.95), (.26,.30), (.10,.18), .25, 2.1, .03, (-s*.24,0))
    slab(M, 'stone', 0, 2.1, [(.70,1.35),(1.58,1.35),(1.42,1.78),(.70,1.92)], .04); M.box('hull', (0,1.55,1.24), (1.42,.10,.16), bevel=.02); M.box('dark', (0,1.0,.28), (1.36,.9,.10), bevel=0); M.box('glow', (0,.98,.40), (1.2,.62,.10), taper=(.8,.8), bevel=.02); M.box('glow', (0,.74,.42), (1.24,.06,.55), bevel=.01)
    for i in range(7): M.cyl('hull2', (-.54+i*.18,1.46,.34), .024, .92, seg=6, bevel=0)
    M.box('hull2', (0,1.52,.30), (1.38,.16,.10), bevel=.02); M.box('hull2', (0,1.46,.80), (1.30,.05,.05), bevel=.01)
    for x, y, r, h in ((-.58,-.75,.56,2.15),(.62,-.65,.42,1.35)):
        z = 2.95; L = [(r*1.12,0),(r*1.12,.16),(r,.26),(r*.80,h-.35),(r*.86,h-.22),(r*.96,h-.10),(r*.96,h)]; plates(M, 'stone', Drum((x,y,z), L), [i/7 for i in range(8)], [0,2,2.5,3], .02, -.06, .07, .015, 4, 1, jitter=.012); M.lathe('concrete2', (x,y,z), [(q-.05,a) for q, a in L]+[(r*.66,h),(r*.60,h-.55)], 24); M.ball('glow', (x,y,z+h-.42), r*.60, (1,1,.2), 16)
        for k in (.35,.62): M.lathe('hull2', (x,y,z+h*k), [(r*(1-.2*k)+.015,-.05),(r*(1-.2*k)+.05,-.04),(r*(1-.2*k)+.05,.04),(r*(1-.2*k)+.015,.05)], 24)
        M.lathe('hull2', (x,y,z+h-.10), [(r*.97,0),(r*1.04,.02),(r*1.04,.12),(r*.70,.12),(r*.66,0),(r*.97,0)], 24)
    ladder(M, (-.95,-1.93,.3), (-.72,-1.36,4.85)); pipe(M, 'copper', [(1.10,.10,2.6),(1.10,.10,3.05),(1.10,-.25,3.35),(.95,-.45,3.4)], .085); pipe(M, 'hull2', [(-1.55,.7,.3),(-1.55,.7,1.2),(-1.3,.45,1.4)], .07); lamp(M, (.98,.86,2.35), .08)

@model
def assembler(M):
    # a workshop hall between two buttressed walls, saw-tooth roof lights, an arm that reaches over the bench
    M.fine = .9; plinth(M, 6); mass(M, (0,-.62,.3), (1.95,2.02), (1.88,1.90), 1.95, dict(front=3,back=4,left=1,right=1), [0,.5,1], {('front',1,1):'dark',('back',1,1):'vent',('back',2,1):'vent'}, thick=.16, m='hull', core='dark', seed=3, post=0, crown=0, bare=('left','right'))
    for s in (-1,1):
        mass(M, (s*2.34,-.42,.3), (.56,2.42), (.36,2.12), 2.55, dict(front=1,back=1,left=4,right=4), [0,.32,.66,1], {('right' if s > 0 else 'left',1,1):'vent',('right' if s > 0 else 'left',2,1):'vent',('front',0,1):'slit'}, thick=.14, seed=4+s, post=.22)
        for y in (-2.25,-.42,1.4): frustum(M, 'stone', (s*2.72,y), (.22,.22), (.08,.15), .25, 2.2, .03, (-s*.14,0))
    for i in range(4):   # roof lights
        y = -2.45+i*.82; slab(M, 'hull', 0, 3.62, [(y,2.2),(y+.80,2.2),(y+.80,2.36),(y+.10,2.98),(y,2.98)], .02); plates(M, 'hull2', Quad((1.75,y+.81,2.38),(-1.75,y+.81,2.38),(-1.75,y+.13,2.985),(1.75,y+.13,2.985)), [j/5 for j in range(6)], [0,1], .03, 0, .03, .01, out=Vector((0,.6,.8))); [M.box('glass', (-1.3+.65*j,y-.012,2.40), (.55,.03,.48), bevel=0, plain=True) for j in range(5)]
    frustum(M, 'hull2', (0,1.82), (1.80,.62), (1.72,.54), .28, 1.02, .04); M.box('dark', (0,1.82,1.02), (3.3,1.0,.05), bevel=.01, plain=True); [M.box('steel', (x,1.82,1.06), (.05,.98,.03), bevel=0) for x in (-1.1,-.55,.55,1.1)]
    for x in (-1.15,0,1.15): M.box('dark', (x,2.41,.42), (.92,.06,.42), rot=(6,0,0), bevel=.01); M.box('glow', (x,2.435,.62), (.66,.03,.05), rot=(6,0,0), bevel=0)
    for s in (-1,1): M.lathe('copper', (s*1.45,1.55,1.05), [(.16,0),(.17,.02),(.17,.34),(.12,.42),(.02,.43)], 14); pipe(M, 'copper', [(s*1.72,.95,.4),(s*1.72,.95,1.7),(s*1.72,.55,2.05)], .06, 8)
    ladder(M, (-1.2,-2.78,.3), (-1.2,-2.70,2.5)); lamp(M, (2.32,1.92,2.45), .08); lamp(M, (-2.32,1.92,2.45), .08); M.lathe('hull2', (1.25,-1.9,2.9), [(.18,0),(.18,.75),(.24,.77),(.24,.92),(.14,.92)], 16)
    M.lathe('hull2', (0,1.2,1.02), [(.42,0),(.42,.08),(.30,.16),(.26,1.05),(.32,1.12)], 20)
    M.part('arm', (0,1.2,2.35)); M.lathe('hull2', (0,1.2,2.35), [(.30,-.20),(.34,-.18),(.34,.18),(.30,.20)], 20, rot=(0,90,0)); M.box('hull', (0,1.78,2.33), (.24,1.15,.26), taper=(.8,.92), bevel=.035)
    for s in (-1,1): M.box('hull2', (s*.15,1.70,2.30), (.05,.95,.18), bevel=.015); M.tube('steel', [(s*.09,1.10,2.66),(s*.09,2.1,2.56)], .022, 6); hose(M, (s*.12,1.15,2.55), (s*.10,2.35,2.45), -.10, .02)
    ram(M, (0,1.05,2.62), (0,2.0,2.62), .055); M.ball('dark', (0,2.40,2.42), .20, seg=16); M.lathe('hull', (0,2.4,1.80), [(.10,.62),(.17,.52),(.17,.25),(.11,.18),(.09,0)], 16); [M.box('steel', (.11*cos(a),2.4+.11*sin(a),1.62), (.07,.035,.24), rot=(0,0,math.degrees(a)), bevel=.008) for a in (0,2.1,4.2)]; M.cyl('glow', (0,2.4,1.72), .05, .07, seg=10, bevel=0)

@model
def refinery(M):
    # a masonry still house, two plated columns with galleries, and the pipework between them
    M.fine = .9; plinth(M, 6); rr = random.Random(3)
    mass(M, (-1.05,-.35,.3), (1.80,2.40), (1.42,1.92), 3.0, dict(front=3,back=3,left=4,right=3), [0,.30,.62,1], {('front',1,1):'vent',('front',0,1):'vent',('front',2,1):'vent',('front',1,0):'slit',('left',0,1):'slit',('left',2,1):'slit',('left',1,0):'dark',('back',1,1):'vent'}, seed=5)
    for y in (-1.75,-.35,1.05): frustum(M, 'stone', (-2.72,y), (.24,.26), (.10,.16), .25, 2.65, .04, (.17,0))
    frustum(M, 'concrete2', (-1.05,-.1), (.95,1.05), (.80,.90), 3.5, 3.95, .04); rail(M, [(-.0,1.35,3.52),(-2.2,1.35,3.52),(-2.2,-2.05,3.52),(-.0,-2.05,3.52)], .85); cage(M, (-1.9,-2.80,.3), (-1.9,-2.36,4.2), out=(0,-1,0), deep=.42)
    M.lathe('hull2', (-1.45,-1.15,3.5), [(.62,0),(.62,.12),(.50,.20),(.46,1.55),(.52,1.62),(.52,1.72),(.45,1.78),(.45,2.05),(.38,2.05),(.36,1.2)], 24); [M.lathe('steel', (-1.45,-1.15,3.5+z), [(.47,0),(.51,.02),(.51,.07),(.47,.09)], 24) for z in (.6,1.1)]
    for i, (x, y, r, h, n) in enumerate(((1.72,1.30,.93,5.1,4),(1.72,-1.05,.84,6.6,5))):
        L = [(r*1.12,0),(r*1.12,.30),(r,.52)]+[(r*(1-.02*k), .52+(h-1.35)*k/n) for k in range(1, n+1)]+[(r*.80,h-.42),(r*.48,h-.14),(.24,h-.04)]; D = Drum((x,y,.3), L); M.lathe('dark', (x,y,.3), [(q-.03,z) for q, z in L]+[(.2,h),(.2,h+.18),(.30,h+.18),(.30,h+.26),(.01,h+.26)], 28)
        for k in range(n): plates(M, 'hull', D, [(j+.5*(k % 2))/6 for j in range(7)], [2+k, 3+k], .025, 0, .05, .014, 4, 1, jitter=.012, rng=rr); M.lathe('hull2' if k else 'steel', (x,y,.3+L[2+k][1]), [(L[2+k][0]+.02,-.05),(L[2+k][0]+.10,-.04),(L[2+k][0]+.10,.04),(L[2+k][0]+.02,.05)], 28)
        plates(M, 'hull', D, [j/6 for j in range(7)], [n+2,n+3,n+4], .025, 0, .04, .012, 4, 1, rng=rr); M.bolts('steel', (x,y,.60), r*1.06, 12, .035, h=.05); hw = .52+(h-1.35)*(2 if i else 2)/n+.36
        walk(M, (x,y,hw+(h-1.35)/n*(1 if i else 0)), r*.98, r+.36 if i == 0 else r+.38, .02 if i else .55, .60 if i else 1.12)
    cage(M, (1.0,-2.05,.3), (1.0,-1.72,4.7), side=(.8,-.6,0), out=(-.6,-.8,0))
    pipe(M, 'copper', [(1.72,1.30,5.55),(1.72,1.30,6.15),(.35,.55,6.15),(-.55,.05,6.0),(-.75,.05,3.6)], .14); pipe(M, 'steel', [(1.72,-1.05,7.05),(1.72,-1.05,7.42),(.30,-1.35,7.42),(-.30,-1.45,7.2),(-.30,-1.45,3.6)], .16); pipe(M, 'copper', [(1.72,.45,1.35),(1.72,-.25,1.35)], .13); pipe(M, 'hull2', [(.72,1.3,2.2),(.35,1.3,2.2),(.35,.7,2.2),(.1,.7,2.2)], .10); wheel(M, (.35,1.02,2.34), .14, (0,0,0))
    frustum(M, 'concrete2', (0,2.58), (2.45,.30), (2.40,.24), .25, .62, .03); [pipe(M, 'copper' if k == 1 else 'hull2', [(-2.2,2.45+.13*k,.72),(.55,2.45+.13*k,.72),(.95+.3*k,2.45+.13*k,.72),(.95+.3*k,2.1,.72)], .055, 8) for k in range(3)]; [M.box('steel', (x,2.58,.60), (.07,.52,.22), bevel=.01) for x in (-1.9,-.8,.3)]; wheel(M, (-1.35,2.71,.86), .10, (0,0,0))
    lamp(M, (-2.15,1.80,2.75), .10); lamp(M, (.05,1.80,2.75), .10)

@model
def silo(M):
    # a granary tower: a ribbed drum, twelve buttresses that lean on it, a plated cone
    M.fine = 1.1; plinth(M, 6); rr = random.Random(2); L = [(2.40,0),(2.34,1.15),(2.27,2.35),(2.20,3.5),(2.14,4.55)]; M.lathe('concrete2', (0,0,.3), [(r-.14,z) for r, z in L]+[(.1,4.6)], 48); D = Drum((0,0,.3), L)
    for k in range(4): plates(M, 'stone', D, [(j+.5*(k % 2))/12 for j in range(13)], [k,k+1], .025, -.15, .15, .02, 3, 1, jitter=.03, rng=rr)
    for i in range(12):
        a = (i+.5)*tau/12; c, q = cos(a), sin(a)
        if abs(a-pi/2) < .3: continue
        M.box('stone', (2.50*c,2.50*q,.25), (.62,.30,4.35), taper=(.42,.72), shift=(-.24,0), rot=(0,0,math.degrees(a)), bevel=.035)
    M.lathe('concrete2', (0,0,4.72), [(2.12,0),(2.42,.10),(2.42,.42),(2.30,.50),(2.0,.50)], 48); C = [(2.10,0),(1.62,.62),(1.02,1.12),(.46,1.36)]; M.lathe('dark', (0,0,5.20), [(r-.04,z) for r, z in C], 36); E = Drum((0,0,5.20), C)
    for k in range(3): plates(M, 'hull', E, [j/(12 if k < 2 else 6) for j in range((12 if k < 2 else 6)+1)], [k,k+1], .03, 0, .045, .012, 2, 1, rng=rr)
    M.lathe('hull2', (0,0,6.50), [(.46,0),(.46,.28),(.60,.30),(.60,.40),(.30,.52),(.02,.52)], 24); rail(M, ring((0,0,5.22), 2.22, 28), .8, step=1.1); cage(M, (-2.60,.35,.3), (-2.50,.35,6.0), side=(0,1,0), out=(-1,0,0), deep=.42)
    slab(M, 'stone', -.80, .30, [(1.9,.25),(2.92,.25),(2.80,2.0),(2.55,2.62),(1.9,2.62)], .04); slab(M, 'stone', .80, .30, [(1.9,.25),(2.92,.25),(2.80,2.0),(2.55,2.62),(1.9,2.62)], .04); slab(M, 'stone', 0, 1.96, [(1.9,2.40),(2.70,2.40),(2.60,2.78),(1.9,2.92)], .04); M.box('dark', (0,2.25,.3), (1.34,.5,2.1), bevel=0)
    for s in (-1,1): M.box('hull', (s*.33,2.55,.32), (.62,.07,1.98), bevel=.02); M.box('hull2', (s*.33,2.59,.75), (.46,.05,.10), bevel=.01); M.box('hull2', (s*.33,2.59,1.65), (.46,.05,.10), bevel=.01)
    M.box('glow', (0,2.66,2.32), (.5,.05,.05), bevel=0); pipe(M, 'copper', [(1.9,1.9,.3),(1.9,1.9,1.1),(1.55,1.55,1.5)], .12); pipe(M, 'steel', [(0,-.2,6.9),(0,-.2,7.25),(0,-1.4,7.0),(0,-2.62,5.6),(0,-2.75,.3)], .10)

def girder(M, a, b, y, z, w=.9, h=.85, bay=1.0):
    """A box truss along x with a walkway on top."""
    n = round((b-a)/bay); X = [a+(b-a)*i/n for i in range(n+1)]
    for dy in (-w/2,w/2):
        for dz in (0,h): M.box('hull', ((a+b)/2,y+dy,z+dz-.06), (b-a,.12,.12), bevel=.015, plain=True)
        for i, x in enumerate(X): M.box('hull2', (x,y+dy,z), (.08,.07,h), bevel=0); (M.tube('hull2', [(x,y+dy,z+(0 if i % 2 else h)),(X[i+1],y+dy,z+(h if i % 2 else 0))], .035, 6) if i < n else None)
    for i, x in enumerate(X): M.box('hull2', (x,y,z-.03), (.07,w,.06), bevel=0); M.box('hull2', (x,y,z+h-.03), (.07,w,.06), bevel=0)
    plates(M, 'hull2', Quad((a,y-w/2,z+h),(b,y-w/2,z+h),(b,y+w/2,z+h),(a,y+w/2,z+h)), [i/(n//2) for i in range(n//2+1)], [0,1], .02, .03, .04, .01); [rail(M, [(a,y+d,z+h+.07),(b,y+d,z+h+.07)], .85, step=1.2) for d in (-w/2,w/2)]
@model
def pad(M):
    # an unloading bay: a grated pit between low walls, a gantry with a suction head over it
    M.fine = 1.1; plinth(M, 8, .2); M.box('dark', (0,0,.14), (5.0,6.2,.08), bevel=0, plain=True); [M.box('steel', (0,-2.8+i*.35,.20), (4.7,.07,.07), bevel=0) for i in range(17)]; [M.box('hull2', (x,0,.18), (.14,6.2,.07), bevel=.01) for x in (-2.45,-.8,.8,2.45)]
    for s in (-1,1):
        mass(M, (s*3.38,.55,.2), (.46,2.75), (.26,2.62), 1.35, dict(front=1,back=1,left=6,right=6), [0,.5,1], {('left' if s > 0 else 'right',1,0):'slit',('left' if s > 0 else 'right',4,0):'slit'}, thick=.13, seed=4+s, post=.20, crown=.12); [frustum(M, 'stone', (s*3.74,y), (.18,.20), (.05,.14), .15, 1.2, .03, (-s*.16,0)) for y in (-1.4,.55,2.5)]
        mass(M, (s*3.30,-3.15,.2), (.60,.72), (.36,.42), 4.0, 2, [0,.25,.5,.75,1], {('front',0,3):'dark'}, thick=.14, seed=7+s, post=.22); M.box('hull2', (s*3.2,-3.15,4.3), (.62,1.05,.30), bevel=.04)
        [M.box('glow', (s*2.75,y,.21), (.10,.8,.04), bevel=0) for y in (3.0,-2.2)]; lamp(M, (s*2.6,-2.62,4.25), .11); [M.box('gold' if j % 2 else 'dark', (s*2.72,-1.6+j*.5,.20), (.16,.42,.02), bevel=0) for j in range(9)]
    girder(M, -3.1, 3.1, -3.15, 4.55, .9, .75); ladder(M, (3.90,-3.15,.2), (3.72,-3.15,4.6), side=(0,1,0)); M.box('hull', (0,-3.1,3.98), (1.5,1.15,.55), taper=(.85,.85), bevel=.05); M.lathe('hull2', (0,-2.95,2.95), [(.62,0),(.66,.05),(.42,.55),(.30,.75),(.30,1.1)], 20); [M.lathe('rubber', (0,-2.95,3.70+k*.09), [(.30,0),(.35,.045),(.30,.09)], 18) for k in range(4)]; hose(M, (.5,-3.1,4.3), (2.9,-3.0,4.1), .5, .07); hose(M, (.5,-3.2,4.3), (2.9,-3.2,4.2), .35, .05)

@model
def derrick(M):
    M.fine = .8; frustum(M, 'concrete2', (0,0), (1.80,1.80), (1.62,1.62), -1.2, .22); q = (1.62,1.62)
    for k in range(4): r = Matrix.Rotation(k*pi/2, 3, 'Z'); f = Quad((-1.90,-1.90,-1.2),(1.90,-1.90,-1.2),(1.72,-1.72,.3),(-1.72,-1.72,.3)); t = Quad((-1.72,-1.72,.3),(1.72,-1.72,.3),(.75,-.75,.3),(-.75,-.75,.3)); plates(M, 'stone', lambda u, v, f=f, r=r: r @ f(u, v), [0,.36,.7,1], [0,1], .025, -.14, .14, .03, out=r @ Vector((0,-1,0)), jitter=.03); plates(M, 'concrete2', lambda u, v, t=t, r=r: r @ t(u, v), [0,.3,.68,1], [0,1], .02, -.08, .08, .02, out=Vector((0,0,1)))
    leg = lambda x, y, z: (x*(1.42-1.02*(z-.25)/6.0), y*(1.42-1.02*(z-.25)/6.0), z); C = ((-1,-1),(1,-1),(1,1),(-1,1)); Z = (.28,1.75,3.1,4.35,5.45,6.3)
    for x, y in C: M.tube('hull2', [leg(x,y,.28), leg(x,y,6.35)], .105, 8, .075); p = leg(x,y,.3); M.box('hull2', (p[0],p[1],.28), (.46,.46,.14), bevel=.02); M.bolts('steel', (p[0],p[1],.42), .17, 4, .028, h=.04)
    for i, (z0, z1) in enumerate(zip(Z, Z[1:])):
        for (a, b), (c, d) in zip(C, C[1:]+C[:1]): M.tube('hull2', [leg(a,b,z1), leg(c,d,z1)], .05, 6); (M.tube('steel', [leg(a,b,z0), leg(c,d,z1)], .026, 5), M.tube('steel', [leg(c,d,z0), leg(a,b,z1)], .026, 5)) if i or b+d != 2 else None
    w = 1.05; plates(M, 'hull2', Quad((-w,-w,3.12),(w,-w,3.12),(w,w,3.12),(-w,w,3.12)), [0,.33,.67,1], [0,.3,.7,1], .02, 0, .05, .01, skip=lambda i, j: i == 1 and j == 1); rail(M, [(-w,-w,3.17),(w,-w,3.17),(w,w,3.17),(-w,w,3.17),(-w,-w,3.17)], .85); cage(M, (-1.55,.0,.3), (-.82,.0,6.1), side=(0,1,0), out=(-1,0,0), deep=.46)
    frustum(M, 'hull', (0,0), (.66,.66), (.60,.60), 6.25, 6.55, .03); [slab(M, 'hull', s*.42, .12, [(-.52,6.5),(.52,6.5),(.30,7.15),(-.30,7.15)], .02) for s in (-1,1)]; M.lathe('steel', (0,0,6.88), [(.28,-.24),(.32,-.24),(.24,-.18),(.24,.18),(.32,.24),(.28,.24)], 20, rot=(0,90,0)); M.tube('hull2', [(-.5,0,6.88),(.5,0,6.88)], .05, 8); M.ball('glow', (0,0,7.28), .09); M.tube('steel', [(0,0,7.0),(0,0,7.25)], .03, 6)
    M.lathe('hull', (0,-1.15,.75), [(.02,-.62),(.36,-.58),(.42,-.44),(.42,.44),(.36,.58),(.02,.62)], 22, rot=(0,90,0)); [M.box('hull2', (s*.4,-1.15,.28), (.10,.7,.45), bevel=.015) for s in (-1,1)]; pipe(M, 'copper', [(.75,-1.15,.75),(1.15,-1.15,.75),(1.15,.75,.75),(1.15,.75,.3)], .08, 10); wheel(M, (1.26,-.2,.75), .13, (0,90,0)); M.lathe('hull2', (0,0,.3), [(.52,0),(.52,.20),(.40,.28),(.40,.52),(.48,.55),(.48,.66),(.32,.66)], 22)
    M.part('drill', (0,0,3.4)); M.cyl('steel', (0,0,.0), .16, 6.5, seg=16)
    for i in range(22): t = i*.62; M.box('copper' if i % 11 == 10 else 'hull2', (.24*cos(t),.24*sin(t),.1+i*.13), (.32,.20,.045), rot=(14,0,math.degrees(t)), bevel=.008)
    M.lathe('hull', (0,0,3.75), [(.24,0),(.40,.08),(.40,.62),(.30,.80),(.18,.86)], 6); M.lathe('hull2', (0,0,4.7), [(.18,0),(.26,.05),(.26,.30),(.18,.35)], 16)

@model
def miner(M):
    M.fine = .7; plinth(M, 4, .3); mass(M, (0,-1.02,.25), (1.55,.82), (1.36,.60), 1.6, dict(front=3,back=3,left=2,right=2), [0,.5,1], {('back',1,0):'slit',('back',0,1):'vent',('back',2,1):'vent',('left',0,1):'vent',('right',1,1):'vent'}, thick=.11, m='hull', core='dark', seed=5, post=.20, crown=.10)
    for s in (-1,1): slab(M, 'stone', s*1.42, .40, [(-1.55,.2),(1.70,.2),(1.60,.7),(1.05,1.45),(.30,1.72),(-.40,1.72),(-1.2,1.2)], .05); slab(M, 'concrete2', s*1.66, .10, [(-1.1,.35),(1.35,.35),(1.28,.68),(.88,1.25),(.24,1.48),(-.32,1.48),(-.95,1.05)], .02)
    B = Loft([(-1.55,.50,.26,.22,2.02,5),(-.9,.62,.36,.26,2.08,5),(.2,.62,.34,.26,2.0,5),(1.2,.52,.24,.24,1.85,5),(1.6,.42,.14,.18,1.78,5)]); skin(M, 'dark', B, 12, 24); plates(M, 'hull', B, [.05,1,2,3,3.95], [.02,.13,.25,.37,.48], .025, 0, .045, .012, 2, 2, jitter=.01); [ram(M, (s*.95,-.75,1.5), (s*.58,.55,1.95), .07) for s in (-1,1)]
    M.lathe('hull2', (0,.75,1.18), [(.46,0),(.54,.04),(.54,.22),(.40,.34),(.34,.62)], 22); M.bolts('steel', (0,.75,1.42), .48, 10, .025, h=.03); M.lathe('hull2', (.75,-1.1,1.95), [(.14,0),(.14,.72),(.19,.74),(.19,.88),(.10,.88)], 14); pipe(M, 'copper', [(-.7,-1.1,1.9),(-.7,-1.1,2.3),(-.45,-.6,2.35)], .05, 8); M.box('glow', (0,1.68,1.80), (.42,.04,.05), bevel=0); lamp(M, (.62,1.05,2.05), .07); lamp(M, (-.62,1.05,2.05), .07); ladder(M, (-1.0,-1.95,.3), (-1.0,-1.72,2.0))
    M.part('drill', (0,.75,1.2)); M.cyl('steel', (0,.75,.5), .20, 1.1, seg=16); M.lathe('dark', (0,.75,-.2), [(.02,0),(.35,.35),(.62,.85),(.62,1.0),(.3,1.1)], 24, lobes=6, depth=.09)
    for k in range(18): a = k*.85; t = k/18; r = .12+.50*t; M.box('steel', (r*cos(a),.75+r*sin(a),-.12+t*.86), (.16,.08,.10), taper=(.5,.6), rot=(0,30,math.degrees(a)), bevel=.01)

@model
def sandpump(M):
    M.fine = .7; plinth(M, 4, .3); L = [(1.36,0),(1.36,.22),(1.24,.42),(1.18,1.40),(.98,1.74),(.55,1.96),(.42,1.98)]; M.lathe('dark', (0,-.3,.25), [(r-.03,z) for r, z in L]+[(.02,1.98)], 32); D = Drum((0,-.3,.25), L)
    for k, n in ((2,8),(3,8),(4,8)): plates(M, 'hull', D, [(j+.5*(k % 2))/n for j in range(n+1)], [k,k+1], .025, 0, .045, .012, 3, 1, jitter=.01)
    [M.lathe('hull2', (0,-.3,.25+z), [(r,-.05),(r+.09,-.04),(r+.09,.04),(r,.05)], 32) for r, z in ((1.24,.42),(1.18,1.40))]; M.bolts('steel', (0,-.3,.47), 1.30, 16, .03, h=.04); [M.box('stone', (1.36*cos(a),-.3+1.36*sin(a),.25), (.55,.30,1.15), taper=(.45,.75), shift=(-.12,0), rot=(0,0,math.degrees(a)), bevel=.03) for a in (.5,2.64,3.78,5.64)]
    pipe(M, 'hull2', [(.55,-.3,2.0),(.55,-.3,2.75),(.55,1.42,2.75),(.55,1.42,.35)], .20, 14); wheel(M, (.55,1.68,1.7), .17); frustum(M, 'stone', (0,1.50), (.92,.40), (.78,.30), .2, .62, .04); M.box('dark', (-.25,1.50,.60), (.75,.44,.04), bevel=0); M.box('glow', (-.3,1.865,.42), (.4,.03,.04), bevel=0); pipe(M, 'copper', [(-1.55,.9,.3),(-1.55,.9,1.0),(-1.05,.35,1.25)], .07, 8); ladder(M, (-.5,-1.85,.3), (-.45,-1.36,1.75)); rail(M, ring((0,-.3,1.92), 1.02, 12, .62, .95), .75)
    M.lathe('hull2', (0,-.3,2.18), [(.50,-.02),(.55,0),(.55,.22),(.50,.24),(.50,-.02)], 24); M.part('fan', (0,-.3,1.95)); [M.box('steel', (.27*cos(i*pi/3),-.3+.27*sin(i*pi/3),2.26), (.40,.15,.02), rot=(24,0,i*60), bevel=0) for i in range(6)]; M.cyl('dark', (0,-.3,2.18), .09, .16, seg=12)

@model
def windtrap(M):
    # two tall blades of stone that open into a hood, louvres between them that comb water out of the wind
    M.fine = .9; plinth(M, 4, .3); fin = [(-1.72,.2),(1.62,.2),(1.50,.75),(1.02,1.9),(.62,3.3),(.50,4.6),(.72,5.6),(1.22,6.45),(1.30,6.75),(.30,6.95),(-.75,6.75),(-1.05,5.4),(-1.22,3.4),(-1.45,1.5)]
    grow = lambda k, dy=0, dz=0: [((y+.1)*k-.1+dy, (z-3.4)*k+3.4+dz) for y, z in fin]
    for s in (-1,1):
        slab(M, 'stone', s*1.26, .30, fin, .05); slab(M, 'concrete2', s*1.45, .10, grow(.88), .03)
        for z0, z1 in ((.75,2.2),(2.28,3.7),(3.78,5.1),(5.18,6.3)):   # raised slabs on the outer side
            f = lambda z: (np_(z, fin[8:]+[fin[0]])+.26, np_(z, fin[1:9])-.26); a0, b0 = f(z0); a1, b1 = f(z1); slab(M, 'stone', s*1.52, .10, [(a0,z0),(b0,z0),(b1,z1),(a1,z1)], .025)
        for y in (-1.2,.45): frustum(M, 'concrete2', (s*1.72,y), (.22,.20), (.06,.12), .2, 1.9, .03, (-s*.15,0))
    back = [(-1.55,.2),(-1.20,1.6),(-1.0,3.4),(-.82,5.4),(-.52,6.62)]; bk = Quad; 
    for (y0,z0),(y1,z1) in zip(back, back[1:]): plates(M, 'stone', Quad((1.12,y0,z0),(-1.12,y0,z0),(-1.12,y1,z1),(1.12,y1,z1)), [0,.5,1], [0,1], .025, -.10, .24, .03, out=Vector((0,-1,.2))); plates(M, 'dark', Quad((1.12,y0+.2,z0),(-1.12,y0+.2,z0),(-1.12,y1+.2,z1),(1.12,y1+.2,z1)), [0,1], [0,1], 0, -.05, .05, .01, out=Vector((0,1,0)))
    slab(M, 'stone', 0, 2.3, [(-.55,6.45),(1.08,6.38),(1.16,6.62),(.25,6.80),(-.62,6.66)], .04); front = [(1.20,1.35),(.85,2.2),(.50,3.3),(.38,4.6),(.58,5.6),(.95,6.25)]
    for i in range(17): z = 1.42+i*.295; y = np_(z, front); M.box('hull2' if i % 4 else 'copper', (0,y-.30,z), (2.22,.62,.045), rot=(-32,0,0), bevel=.012)
    for x in (-.55,.55): M.tube('steel', [(x,np_(z, front)-.10,z) for z in (1.3,2.2,3.3,4.6,5.6,6.2)], .035, 8)
    frustum(M, 'concrete2', (0,1.25), (.98,.42), (.92,.36), .25, .82, .04); M.box('dark', (0,1.25,.80), (1.55,.50,.05), bevel=.01); M.box('water', (0,1.25,.835), (1.45,.42,.02), bevel=0); pipe(M, 'copper', [(0,.75,1.15),(0,1.20,1.15),(0,1.20,.95)], .055, 10); M.ball('glowblue', (0,1.70,.60), .07)
    M.lathe('hull', (.55,-1.55,.25), [(.34,0),(.38,.05),(.38,1.35),(.30,1.52),(.02,1.58)], 20); pipe(M, 'copper', [(.55,-1.55,1.8),(.55,-1.55,2.05),(.55,-1.05,2.05)], .06, 10); ladder(M, (-.5,-1.92,.3), (-.5,-1.02,6.7)); rail(M, [(-.95,-.45,6.72),(.95,-.45,6.72)], .7)

@model
def seller(M):
    # orbital lift: three blades of stone carry a ring. A pod climbs the rails between them
    M.fine = 1.1; rr = random.Random(7); frustum(M, 'concrete2', (0,0), (3.93,3.93), (3.88,3.88), -.8, .20); plinth(M, 8, .28)
    B = [(1.55,.2),(3.62,.2),(3.50,1.2),(3.05,3.2),(2.62,5.4),(2.42,7.2),(2.30,7.75),(1.62,7.75),(1.58,6.6),(1.78,4.6),(1.92,2.6),(1.72,1.1)]
    def turn(f, t):   # everything of one blade is made facing +Y, then swung round
        import bmesh; keep = M.cur['bm']; M.cur['bm'] = bmesh.new(); f(); b = M.cur['bm']; b.transform(Matrix.Rotation(t, 4, 'Z')); import bpy; me = bpy.data.meshes.new('t'); b.to_mesh(me); b.free(); keep.from_mesh(me); bpy.data.meshes.remove(me); M.cur['bm'] = keep
    def blade():
        slab(M, 'stone', 0, .86, B, .07); [slab(M, 'concrete2', s*.46, .10, [(y*.985+.03,z*.95+.2) for y, z in ((1.95,.3),(3.32,.3),(3.22,1.2),(2.80,3.2),(2.42,5.2),(2.26,6.8),(1.82,6.8),(2.02,4.6),(2.14,2.6))], .03) for s in (-1,1)]
        for s in (-1,1):
            for z0, z1 in ((.55,1.75),(1.85,3.05),(3.15,4.35),(4.45,5.7),(5.8,6.9)): a = lambda z: (np_(z, B[7:]+[B[0]][::-1])+.20, np_(z, B[1:7])-.20); (a0, b0), (a1, b1) = a(z0), a(z1); slab(M, 'stone', s*.54, .10, [(a0,z0),(b0,z0),(b1,z1),(a1,z1)], .025)
        for z in (1.1,2.3,3.6,4.9): y = np_(z, B[1:7]); M.box('dark', (0,y-.02,z), (.40,.16,.62), rot=(11,0,0), bevel=.01); M.box('hull2', (0,y+.02,z+.10), (.44,.14,.05), rot=(11,0,0), bevel=.01); M.box('hull2', (0,y+.0,z+.35), (.44,.14,.05), rot=(11,0,0), bevel=.01)
        frustum(M, 'concrete2', (0,2.75), (.72,1.10), (.58,.96), .2, .85, .05); M.tube('steel', [(0,1.12,.9),(0,1.12,7.3)], .06, 10); [M.box('hull2', (0,1.42,z), (.14,.62,.12), bevel=.02) for z in (1.6,3.2,4.75,6.4)]; pipe(M, 'copper', [(.30,3.55,.3),(.30,3.42,1.3),(.30,2.98,3.3),(.30,2.56,5.4),(.30,2.36,7.1)], .055, 8)
    for a in range(3): turn(blade, a*tau/3)
    Rg = [(1.52,0),(1.98,.0),(2.22,.22),(2.22,.72),(2.02,.98),(1.52,.98)]; M.lathe('hull2', (0,0,7.55), Rg+[(1.40,.80),(1.40,.18),(1.52,0)], 44); D = Drum((0,0,7.55), Rg); plates(M, 'hull', D, [i/15 for i in range(16)], [1.05,2,3,3.95], .03, 0, .05, .015, 3, 1, jitter=.012, rng=rr); [M.box('glow', (1.38*cos(a),1.38*sin(a),7.95), (.05,.42,.08), rot=(0,0,math.degrees(a)), bevel=0) for a in [i*tau/9 for i in range(9)]]
    rail(M, ring((0,0,8.53), 1.94, 24), .85, step=1.1); cage(M, (.62,3.35,.85), (.62,2.36,8.4), out=(0,1,0))
    M.lathe('hull2', (0,0,4.62), [(1.16,0),(1.36,0),(1.46,.10),(1.46,.28),(1.36,.38),(1.16,.38),(1.16,0)], 40); M.bolts('steel', (0,0,5.0), 1.30, 18, .035)
    M.lathe('dark', (0,0,.24), [(1.62,0),(1.62,.22),(1.50,.34),(1.30,.40),(1.22,.64),(1.12,.66),(1.02,.30),(.02,.26)], 40); M.lathe('glow', (0,0,.92), [(1.13,0),(1.19,.02),(1.13,.04)], 40); [M.box('hull2', (1.42*cos(a),1.42*sin(a),.25), (.52,.16,.62), taper=(.45,.8), rot=(0,0,math.degrees(a)), shift=(-.12,0), bevel=.02) for a in [i*tau/12 for i in range(12)]]
    mass(M, (-2.75,-2.75,.24), (.95,.95), (.82,.82), 2.45, 2, [0,.88,1], {('right',1,0):'door',('front',0,0):'vent'}, thick=.14, seed=9, post=.20, crown=.12); rail(M, [(-3.45,-3.45,2.95),(-2.05,-3.45,2.95),(-2.05,-2.05,2.95),(-3.45,-2.05,2.95),(-3.45,-3.45,2.95)], .7); M.tube('steel', [(-3.2,-3.2,2.9),(-3.2,-3.2,5.4)], .025, 6); hose(M, (-2.2,-2.2,2.6), (-1.1,-1.1,1.0), .35, .06)
    M.part('pod', (0,0,1.0)); L = [(.46,0),(.62,.14),(.80,.42),(.85,1.0),(.84,1.6),(.72,2.25),(.48,2.72),(.22,2.95),(.02,3.05)]; M.lathe('dark', (0,0,1.0), [(q-.02,z) for q, z in L], 28); D = Drum((0,0,1.0), L)
    for i in range(1, 7): plates(M, 'hull' if i % 3 else 'white', D, [(j+.5*(i % 2))/6 for j in range(7)], [i, i+1], .02, 0, .03, .01, 3, 1, rng=rr)
    for i in range(3): a = i*tau/3+pi/2; c, q = cos(a), sin(a); M.box('hull2', (.93*c,.93*q,1.35), (.26,.34,.5), rot=(0,0,math.degrees(a)), bevel=.03); M.box('hull2', (.93*c,.93*q,2.35), (.26,.34,.3), rot=(0,0,math.degrees(a)), bevel=.03); b = a+tau/6; M.box('dark', (.84*cos(b),.84*sin(b),1.05), (.42,.07,.85), taper=(.4,1), rot=(0,0,math.degrees(b)), bevel=.01)
    M.lathe('glow', (0,0,1.0), [(.34,-.02),(.40,0),(.34,.02)], 20)

@model
def turbine(M):
    M.fine = .9; plinth(M, 4, .3); mass(M, (0,0,.25), (1.02,1.02), (.78,.78), .82, 2, [0,1], {('front',0,0):'vent'}, thick=.12, seed=3, post=.2, crown=.10); L = [(.60,0),(.52,1.4),(.45,2.8),(.39,4.2),(.34,5.55)]; M.lathe('dark', (0,0,1.25), [(r-.03,z) for r, z in L], 20); D = Drum((0,0,1.25), L); [plates(M, 'stone', D, [(j+.5*(k % 2))/4 for j in range(5)], [k,k+1], .018, 0, .04, .01, 3, 1, jitter=.008) for k in range(4)]; [M.lathe('hull2', (0,0,1.25+z), [(r,-.05),(r+.09,-.04),(r+.09,.04),(r,.05)], 20) for r, z in L[1:4]]; ladder(M, (0,-.80,1.2), (0,-.46,6.7), .36)
    N = Loft([(-1.0,.24,.24,.20,7.25,4),(-.7,.38,.36,.30,7.25,4),(0,.42,.38,.36,7.25,4),(.6,.36,.34,.34,7.25,3)]); skin(M, 'dark', N, 8, 20); plates(M, 'hull', N, [.05,1,2,2.95], [.0,.125,.25,.375,.5], .02, 0, .035, .01, 2, 2); plates(M, 'hull2', N, [.05,1.5,2.95], [.52,.66,.84,.98], .02, 0, .03, .01, 2, 2); M.tube('steel', [(0,-.7,7.6),(0,-.7,8.2)], .02, 6); M.tube('steel', [(-.16,-.7,8.1),(.16,-.7,8.1)], .012, 5)
    M.part('rotor', (0,.95,7.25)); M.lathe('hull2', (0,.62,7.25), [(.30,0),(.34,.06),(.34,.40),(.24,.62),(.02,.78)], 20, rot=(-90,0,0))
    for i in range(3):
        a = 120*i; M.poly('wing', [(-.16,.25),(-.30,1.0),(-.22,2.4),(-.12,3.7),(.0,3.95),(.07,3.7),(.12,2.0),(.15,.9),(.12,.25)], .06, (0,.98,7.25), rot=(90,a,0), bevel=.02); r = Euler((0, math.radians(a), 0)).to_matrix(); p = r @ Vector((0,0,.16)); q = r @ Vector((0,0,.58)); M.tube('steel', [p+Vector((0,.95,7.25)), q+Vector((0,.95,7.25))], .085, 10)

@model
def solar(M):
    plinth(M, 4, .25); M.cyl('concrete', (0,0,.2), .4, 1.3, .25); M.part('panel', (0,0,1.5)); M.box('dark', (0,0,1.5), (3.7,3.3,.12), rot=(24,0,0), bevel=.02)
    for x in (-1.2,0,1.2):
        for y in (-.8,.8): M.box('glass', (x,y*cos(math.radians(24)),1.62+y*sin(math.radians(24))), (1.12,1.5,.04), rot=(24,0,0), bevel=.005)

@model
def generator(M):
    # a pressure drum in a stone cradle, finned, with its stack, tank and gauges
    M.fine = .7; plinth(M, 4, .3); mass(M, (0,-.15,.25), (1.72,1.36), (1.52,1.12), 1.05, dict(front=[0,.2,.8,1],back=3,left=2,right=2), [0,.42,1], {('front',1,1):'vent',('front',1,0):'slit',('back',1,1):'vent'}, thick=.18, seed=4, post=.24, crown=.12)
    A = (0,-.15,1.98); L = [(.02,-1.62),(.40,-1.58),(.70,-1.42),(.80,-1.22),(.80,1.22),(.70,1.42),(.40,1.58),(.02,1.62)]; M.lathe('hull', A, [(r,z) for r, z in L], 32, rot=(0,90,0))
    for i in range(13): M.lathe('hull2' if i % 6 else 'steel', (A[0]-1.08+i*.18,A[1],A[2]), [(.79,-.02),(.92 if i % 6 else .96,-.018),(.92 if i % 6 else .96,.018),(.79,.02)], 32, rot=(0,90,0))
    for s in (-1,1): M.lathe('hull2', (s*1.40,A[1],A[2]), [(.60,-.05),(.86,-.05),(.86,.05),(.60,.05)], 28, rot=(0,90,0)); M.bolts('steel', (s*1.45-(.05 if s > 0 else 0),A[1],A[2]), .78, 14, .028, rot=(0,90,0), h=.05); slab(M, 'stone', s*1.12, .26, [(-1.12,1.3),(.82,1.3),(.80,1.75),(.55,1.62),(.15,1.30),(-.45,1.30),(-.85,1.62),(-1.10,1.75)], .03)
    M.lathe('hull2', (1.62,A[1],A[2]), [(.28,-.06),(.28,.06),(.20,.12),(.02,.12)], 18, rot=(0,90,0)); wheel(M, (1.78,A[1],A[2]), .17, (0,90,0))
    pipe(M, 'hull2', [(.85,-.70,2.55),(.85,-1.18,2.75),(.85,-1.18,4.15)], .19, 14); M.lathe('hull2', (.85,-1.18,4.05), [(.22,0),(.28,.05),(.28,.30),(.18,.30),(.17,.05)], 18); M.lathe('steel', (.85,-1.18,4.50), [(.32,0),(.30,.04),(.02,.14)], 18); [M.tube('steel', [(.85+.2*cos(a),-1.18+.2*sin(a),4.3),(.85+.2*cos(a),-1.18+.2*sin(a),4.52)], .014, 5) for a in (0,2.1,4.2)]; M.tube('steel', [(.85,-1.18,3.6),(.2,-.6,2.75)], .025, 6)
    M.lathe('hull', (-.95,-1.45,.95), [(.02,-.62),(.24,-.58),(.32,-.44),(.32,.44),(.24,.58),(.02,.62)], 20, rot=(0,90,0)); [M.box('hull2', (-.95+s*.38,-1.45,.25), (.08,.50,.62), bevel=.01) for s in (-1,1)]; pipe(M, 'copper', [(-.95,-1.45,1.25),(-.95,-1.45,1.55),(-.95,-.95,1.75)], .05, 10)
    M.box('hull', (1.38,1.38,.25), (.52,.42,1.15), taper=(.92,.80), bevel=.03); M.box('dark', (1.38,1.56,.85), (.38,.06,.30), rot=(-8,0,0), bevel=.01); [M.lathe('copper', (1.28+.2*k,1.60,1.02), [(.055,-.02),(.065,.02),(.02,.02)], 12, rot=(-90,0,0)) for k in range(2)]; M.box('glow', (1.38,1.61,.80), (.26,.03,.03), bevel=0); hose(M, (1.38,1.2,1.3), (1.2,.5,1.7), .10, .03)

@model
def reactor(M):
    # a cooling tower of cast staves held by ribs, a burning eye inside, four coolers at its foot
    M.fine = 1.2; rr = random.Random(5); plinth(M, 8, .35); L = [(3.20,0),(2.92,1.2),(2.66,2.5),(2.50,3.9),(2.44,5.1),(2.52,6.1),(2.70,6.75)]; D = Drum((0,0,.35), L); M.lathe('concrete2', (0,0,.35), [(r-.16,z) for r, z in L]+[(2.40,6.75),(2.18,6.2),(2.08,5.0),(2.02,4.0)], 48)
    for k in range(6): plates(M, 'stone', D, [(j+.5*(k % 2))/16 for j in range(17)], [k,k+1], .025, -.16, .16, .02, 2, 1, jitter=.03, rng=rr)
    for i in range(8): a = (i+.5)*tau/8; M.tube('stone', [((r+.05)*cos(a),(r+.05)*sin(a),.3+z) for r, z in L], .17, 6)
    M.lathe('stone', (0,0,7.05), [(2.36,0),(2.92,.0),(2.98,.12),(2.92,.34),(2.42,.34),(2.36,0)], 48); M.lathe('hull2', (0,0,4.1), [(2.52,0),(2.74,.02),(2.74,.16),(2.52,.18)], 48); rail(M, ring((0,0,7.39), 2.68, 32), .8, step=1.1); M.ball('glow', (0,0,5.2), 1.5, (1,1,.5)); [M.box('dark', (0,0,5.95), (4.5,.16,.14), rot=(0,0,a), bevel=0) for a in (0,60,120)]
    for i in range(4):
        a = i*pi/2+pi/4; c, q = cos(a), sin(a); x, y = 3.0*c*1.05, 3.0*q*1.05; mass(M, (x,y,.35), (.80,.80), (.56,.56), 2.5, 2, [0,.5,1], {(('right' if c > 0 else 'left'),0,1):'vent',(('front' if q > 0 else 'back'),1,1):'vent',(('front' if q > 0 else 'back'),0,0):'slit'}, thick=.12, m='hull', core='dark', seed=i, post=.18, crown=.10)
        for d in (-.22,.22): b = a+d*.55; pipe(M, 'copper', [(3.2*cos(b),3.2*sin(b),2.9),(3.2*cos(b),3.2*sin(b),3.5),(2.6*cos(b),2.6*sin(b),3.75)], .13)
    for a in (0,pi): c, q = cos(a), sin(a); M.box('stone', (3.12*c,3.12*q,.3), (.9,1.3,2.5), taper=(.6,.8), shift=(-.12,0), rot=(0,0,math.degrees(a)), bevel=.05, plain=True); M.box('hull', (3.50*c,3.50*q,.35), (.10,.95,2.0), rot=(0,-5,math.degrees(a)), bevel=.02); M.box('glow', (3.47*c,3.47*q,2.44), (.06,.4,.05), rot=(0,0,math.degrees(a)), bevel=0)
    cage(M, (0,3.40,.4), (0,2.78,7.6), out=(0,1,0)); pipe(M, 'steel', [(-1.2,-3.55,.35),(-1.2,-3.55,1.2),(1.2,-3.55,1.2),(1.2,-3.55,.35)], .16); wheel(M, (0,-3.76,1.2), .20)

@model
def worm_pen(M):
    # a sunken ring of leaning monoliths
    n = 14
    for i in range(n):
        t = i/n*tau; h = 2.6+.7*(i%2); M.box('concrete', (5.15*cos(t),5.15*sin(t),-.8), (1.0,2.05,h+.8), taper=(.55,.75), rot=(0,0,math.degrees(t)), shift=(-.35,0), bevel=.07)
        if i%2: M.box('glowblue', (4.62*cos(t),4.62*sin(t),1.5), (.05,.5,.05), rot=(0,0,math.degrees(t)), bevel=.01)
    M.lathe('hull2', (0,0,-.5), [(4.9,0),(4.9,.62),(4.6,.72),(4.5,.5)], 56); M.tube('steel', [(5.6,0,.0),(5.6,0,3.8),(4.6,0,4.4),(3.4,0,3.7)], .14); M.lathe('dark', (3.4,0,3.1), [(.55,0),(.3,.5),(.14,.7)], 20)

@model
def thumper(M):
    # the drumstake: a stake screwed into the sand, a skin drum hung round it, and a stone collar that climbs and drops
    M.cyl('steel', (0,0,-.7), .055, 3.05, .04, 16)
    for k in range(22): a = k*.75; M.box('copper', (.085*cos(a), .085*sin(a), -.55+k*.036), (.11,.05,.018), rot=(0,14,math.degrees(a)), bevel=.004)
    M.lathe('horn', (0,0,.30), [(.10,-.12),(.30,-.08),(.48,.03),(.57,.17),(.585,.27),(.55,.27),(.50,.16),(.30,.06),(.06,.02)], 40); M.lathe('quilt', (0,0,.54), [(.60,-.05),(.605,0),(.57,.035),(.30,.018),(.06,.012)], 40); M.lathe('copper', (0,0,.47), [(.597,-.02),(.62,0),(.597,.02)], 40)
    for k in range(20):   # lacing between hoop and bowl
        a, b = k*tau/20, (k+.5)*tau/20; M.tube('cloth2', [(.612*cos(a),.612*sin(a),.47), (.56*cos(b),.56*sin(b),.38), (.33*cos(b),.33*sin(b),.225)], .009, 6)
    for k in range(3):   # splayed feet
        a = k*tau/3+.5; c, d = cos(a), sin(a); M.tube('hull2', [(.10*c,.10*d,.20),(.42*c,.42*d,.13),(.70*c,.70*d,-.02),(.78*c,.78*d,-.35)], .036, 10, .018); M.lathe('leather', (.42*c,.42*d,.13), [(.036,-.03),(.052,0),(.036,.03)], 14, rot=(90,0,math.degrees(a)+90))
    M.lathe('hull', (0,0,2.05), [(.06,-.14),(.15,-.10),(.19,0),(.17,.12),(.10,.20),(.05,.22)], 28); M.lathe('copper', (0,0,2.07), [(.188,-.012),(.205,0),(.188,.012)], 28); M.ball('glow', (0,.185,2.12), .028)
    M.tube('steel', [(.12,0,2.09),(.34,0,2.09)], .016, 8); M.tube('steel', [(.34,0,2.09),(.34,0,2.27)], .016, 8); M.tube('leather', [(.34,0,2.27),(.46,0,2.27)], .026, 10)   # the crank that winds it
    for k in range(3): a = k*tau/3; M.tube('steel', [(.13*cos(a),.13*sin(a),1.95),(.13*cos(a),.13*sin(a),.60)], .010, 6)
    M.part('ram', (0,0,.9)); M.lathe('concrete', (0,0,.60), [(.07,0),(.27,.015),(.315,.07),(.32,.20),(.285,.30),(.17,.345),(.07,.35)], 36); M.lathe('copper', (0,0,.71), [(.316,-.03),(.336,-.02),(.336,.02),(.316,.03)], 36); M.lathe('leather', (0,0,.58), [(.07,0),(.22,0),(.25,.02),(.22,.035)], 28)
    for k in range(3): a = k*tau/3; M.lathe('steel', (.13*cos(a),.13*sin(a),.94), [(.028,-.03),(.034,0),(.028,.05),(.012,.05)], 14)

@model
def wall(M): M.box('concrete', (0,0,-.8), (1.98,1.98,3.4), taper=(1,.5), bevel=.06); M.box('concrete2', (0,0,2.55), (1.98,1.2,.35), bevel=.04); M.box('dark', (0,.86,1.5), (1.2,.06,.10), rot=(-10,0,0), bevel=.01)

@model
def turret(M):
    # a stone pillbox. The head is a low wedge of plate behind a mantlet, with two long darts
    M.fine = .55; mass(M, (0,0,-.5), (.86,.86), (.56,.56), 1.72, 2, [0,.42,.72,1], {}, thick=.12, seed=6, post=.20, crown=.10, gap=.014); M.lathe('hull2', (0,0,1.32), [(.50,0),(.52,.03),(.52,.10),(.44,.13)], 28); M.bolts('steel', (0,0,1.42), .47, 14, .018, h=.03); M.box('hull', (0,.80,.35), (.44,.06,.60), rot=(9.5,0,0), bevel=.015); M.box('glow', (0,.79,1.0), (.18,.05,.03), rot=(9.5,0,0), bevel=0)
    M.part('head', (0,0,1.6)); L = Loft([(-.72,.24,.13,.12,1.72,4),(-.50,.40,.24,.20,1.72,4),(-.05,.48,.30,.24,1.72,4),(.38,.42,.24,.22,1.70,4),(.66,.27,.13,.15,1.69,4)]); skin(M, 'dark', L, 12, 24)
    plates(M, 'hull', L, [.15,1.0,2.0,3.0,3.8], [.02,.13,.25,.37,.48], .022, 0, .035, .012, 3, 2, jitter=.008); plates(M, 'hull2', L, [.3,1.4,2.6,3.7], [.54,.66,.84,.96], .02, 0, .03, .01, 2, 2); M.cyl('dark', (0,0,1.42), .40, .10)
    for s in (-1,1):
        x = s*.19; M.lathe('hull2', (x,.58,1.72), [(.10,-.1),(.115,0),(.115,.20),(.085,.24),(.075,.52),(.058,.56)], 14, rot=(-90,0,0)); M.lathe('steel', (x,1.05,1.72), [(.042,0),(.040,.62),(.065,.64),(.065,.82),(.05,.84),(.028,.84),(.026,.70)], 12, rot=(-90,0,0)); [M.box('dark', (x,1.74+.07*k,1.72-.012), (.15,.025,.024), bevel=0) for k in range(2)]
        M.box('hull', (s*.52,-.10,1.58), (.13,.62,.26), taper=(.8,.8), bevel=.025); M.tube('steel', [(s*.36,-.30,2.0),(s*.36,-.42,2.45)], .008, 5) if s > 0 else None
    M.box('hull2', (0,.60,1.60), (.62,.12,.26), taper=(.94,.7), bevel=.025); M.lathe('hull2', (-.18,-.12,1.98), [(.14,0),(.15,.03),(.12,.07),(.02,.08)], 16); M.box('hull2', (.14,.18,1.96), (.14,.20,.10), bevel=.015); M.ball('glow', (.14,.285,2.015), .038, (1,.5,1), 10)

@model
def harpoon(M):
    M.fine = .8; plinth(M, 4, .3); L = [(1.62,0),(1.46,.45),(1.18,1.0),(1.10,1.22)]; M.lathe('concrete2', (0,0,.25), [(r-.12,z) for r, z in L]+[(.02,1.22)], 32); D = Drum((0,0,.25), L); [plates(M, 'stone', D, [(j+.5*(k % 2))/9 for j in range(10)], [k,k+1], .02, -.12, .12, .02, 3, 1, jitter=.03) for k in range(2)]; M.lathe('hull2', (0,0,1.42), [(1.12,0),(1.18,.03),(1.18,.12),(1.0,.14),(.02,.14)], 36); M.bolts('steel', (0,0,1.55), 1.08, 18, .03, h=.04); ladder(M, (-.6,-1.72,.3), (-.6,-1.18,1.6)); M.box('hull', (1.45,1.45,.25), (.62,.42,.5), rot=(0,0,-45), bevel=.03)
    M.part('head', (0,0,1.6)); B = Loft([(-1.55,.42,.36,.30,2.05,4),(-1.15,.62,.55,.45,2.05,4),(-.3,.68,.58,.50,2.02,4),(.55,.55,.42,.42,2.0,4),(1.05,.34,.24,.26,2.02,4)]); skin(M, 'dark', B, 14, 28); plates(M, 'hull', B, [.1,1,2,3,3.85], [.02,.13,.25,.37,.48], .025, 0, .05, .014, 3, 2, jitter=.01); plates(M, 'hull2', B, [.2,1.3,2.6,3.8], [.54,.66,.84,.96], .025, 0, .04, .012, 2, 2)
    for s in (-1,1): slab(M, 'hull', s*.92, .20, [(-.95,1.58),(.55,1.58),(.62,1.9),(.25,2.55),(-.55,2.62),(-1.0,2.2)], .03); slab(M, 'hull2', s*1.04, .07, [(-.70,1.72),(.35,1.72),(.40,1.95),(.12,2.35),(-.45,2.42),(-.72,2.12)], .015); M.lathe('steel', (s*1.08,-.15,2.05), [(.16,-.04),(.16,.04),(.06,.06)], 14, rot=(0,90,0)); ram(M, (s*.45,-.2,1.62), (s*.26,1.5,1.92), .05); M.tube('hull2', [(s*.13,.9,2.18),(s*.13,2.7,2.12)], .035, 8)
    M.lathe('hull2', (0,.95,2.05), [(.20,0),(.24,.04),(.24,.34),(.17,.42),(.15,1.75),(.19,1.79),(.19,1.90),(.11,1.90)], 18, rot=(-90,0,0)); [M.box('hull2', (0,y,1.98), (.34,.07,.20), bevel=.015) for y in (1.7,2.3)]; M.lathe('steel', (0,1.6,2.05), [(.055,0),(.055,2.05)], 10, rot=(-90,0,0)); M.lathe('steel', (0,3.55,2.05), [(.06,0),(.13,.10),(.10,.35),(.015,.95)], 6, rot=(-90,0,0)); [M.poly('steel', [(.04,0),(.30,-.28),(.26,-.05),(.05,.30)], .03, (0,3.75,2.05), rot=(0,a,0), bevel=0) for a in (0,120,240)]
    M.lathe('hull2', (0,-.75,2.72), [(.42,-.32),(.42,-.27),(.20,-.25),(.20,.25),(.42,.27),(.42,.32)], 26, rot=(0,90,0)); [M.lathe('copper', (-.22+.055*i,-.75,2.72), [(.30,-.03),(.335,0),(.30,.03)], 22, rot=(0,90,0)) for i in range(9)]; [slab(M, 'hull', s*.38, .06, [(-1.02,2.45),(-.48,2.45),(-.66,2.80),(-.84,2.80)], .01) for s in (-1,1)]; M.tube('steel', [(0,-.45,2.86),(0,.9,2.42),(0,1.75,2.16)], .018, 6); M.box('hull2', (-.42,.35,2.50), (.20,.30,.16), bevel=.02); M.ball('glow', (-.42,.51,2.58), .05, (1,.5,1), 10)

@model
def repair(M):
    M.fine = .6; mass(M, (0,0,-.5), (.86,.86), (.60,.60), 1.28, 2, [0,.55,1], {('front',0,1):'dark'}, thick=.12, seed=4, post=.20, crown=.09); L = [(.40,0),(.30,.35),(.22,1.2),(.18,2.2),(.17,2.95)]; M.lathe('dark', (0,0,.88), [(r-.02,z) for r, z in L], 18); D = Drum((0,0,.88), L); [plates(M, 'hull', D, [(j+.5*(k % 2))/4 for j in range(5)], [k,k+1], .015, 0, .025, .008, 3, 1) for k in range(4)]
    [M.lathe('hull2', (0,0,.88+z), [(r,-.03),(r+.05,-.02),(r+.05,.02),(r,.03)], 18) for r, z in ((.30,.35),(.22,1.2),(.18,2.2))]; ladder(M, (0,-.52,.85), (0,-.26,3.7), .30); M.lathe('hull', (0,0,3.80), [(.18,0),(.32,.08),(.32,.14),(.24,.16),(.24,.30),(.34,.32),(.30,.42),(.05,.58),(.02,.85)], 22); M.lathe('glowblue', (0,0,3.96), [(.25,0),(.27,.06),(.25,.12)], 20)
    M.part('arm', (0,0,3.0)); M.lathe('hull2', (0,0,2.86), [(.22,0),(.27,.04),(.27,.24),(.22,.28)], 18); [M.tube('hull2', [(s*.10,.18,2.92),(s*.05,1.2,2.98)], .022, 6) for s in (-1,1)]; M.tube('hull2', [(0,.18,3.14),(0,1.2,3.06)], .022, 6); [M.tube('steel', [(k*.08,.25+.2*i,2.94),(0,.35+.2*i,3.11)], .011, 5) for i in range(5) for k in (-1,1)]; ram(M, (0,.2,2.8), (0,.95,2.93), .03)
    M.ball('hull', (0,1.2,3.0), .10, seg=12); M.lathe('hull2', (0,1.2,2.55), [(.02,0),(.05,.04),(.05,.30),(.07,.32),(.07,.42)], 12); M.ball('glow', (0,1.2,2.54), .03, seg=8); hose(M, (0,.25,3.2), (0,1.18,3.1), .10, .016)

@model
def barracks(M):
    # a small fort: thick leaning walls with firing slots, a watch storey, banners by the gate
    M.fine = 1.0; plinth(M, 6); mass(M, (0,-.15,.3), (2.72,2.58), (2.12,1.98), 2.75, dict(front=[0,.33,.67,1],back=4,left=4,right=4), [0,.32,.66,1], {('left',1,1):'slit',('left',2,1):'slit',('right',1,1):'slit',('right',2,1):'slit',('back',1,1):'slit',('back',2,1):'slit',('front',1,2):'vent'}, thick=.26, seed=12, post=.42, crown=.22)
    mass(M, (0,-.25,3.3), (1.42,1.30), (1.18,1.06), 1.15, 3, [0,.35,.72,1], {(q,1,1):'slit' for q in ('front','left','right','back')}, thick=.18, seed=13, post=.24, crown=.16)
    for s in (-1,1):
        slab(M, 'stone', s*.92, .34, [(1.6,.25),(2.92,.25),(2.84,1.4),(2.45,2.55),(1.6,2.8)], .05); M.poly('house', [(-.27,0),(.27,0),(.27,-1.75),(0,-2.0),(-.27,-1.75)], .02, (s*1.62,2.44,2.75), rot=(77,0,0), bevel=0); M.tube('hull2', [(s*1.62-.36,2.02,2.86),(s*1.62+.36,2.02,2.86)], .025, 6)
        [frustum(M, 'stone', (s*2.74,y), (.20,.26), (.08,.16), .25, 2.5, .03, (-s*.36,0)) for y in (-1.95,-.15,1.65)]
        for x, y in ((s*1.9,-1.9),(s*1.9,1.55)): M.box('stone', (x,y,3.25), (.62,.42,.52), taper=(.85,.8), bevel=.04)
    slab(M, 'stone', 0, 2.2, [(1.6,2.35),(2.62,2.35),(2.50,2.72),(1.6,2.92)], .05); M.box('dark', (0,2.0,.3), (1.52,.6,2.1), bevel=0); [M.box('hull', (s*.37,2.34,.32), (.70,.08,2.0), bevel=.02) for s in (-1,1)]; [M.box('hull2', (s*.37,2.39,z), (.58,.05,.11), bevel=.01) for s in (-1,1) for z in (.65,1.75)]; M.box('glow', (0,2.56,2.28), (.6,.05,.05), bevel=0)
    rail(M, [(-.95,.85,4.65),(.95,.85,4.65),(.95,-1.15,4.65),(-.95,-1.15,4.65),(-.95,.85,4.65)], .7); ladder(M, (0,-1.92,3.3), (0,-1.40,4.75)); M.tube('steel', [(.7,-.9,4.6),(.7,-.9,7.0)], .025, 6); M.ball('glow', (.7,-.9,7.0), .05, seg=8); lamp(M, (-.6,.95,4.95), .12); [M.box('cloth', (-2.0+.42*i,2.62-.02*i,.27), (.46,.30,.20), bevel=.07) for i in range(2)]; M.box('cloth', (-1.8,2.6,.45), (.46,.30,.20), bevel=.07)

@model
def catapult(M):
    M.fine = .7; plinth(M, 4, .3); mass(M, (0,-1.05,.25), (1.02,.72), (.92,.58), .72, 2, [0,1], {('back',0,0):'vent'}, thick=.10, m='hull', core='dark', seed=2, post=.16, crown=.08)
    for s in (-1,1): slab(M, 'stone', s*1.35, .38, [(-1.55,.2),(1.35,.2),(1.22,.62),(.42,1.65),(.12,2.15),(-.52,2.15),(-.80,1.65),(-1.42,.62)], .05); slab(M, 'concrete2', s*1.57, .10, [(-1.2,.35),(1.02,.35),(.90,.62),(.26,1.50),(.02,1.85),(-.42,1.85),(-.62,1.50),(-1.10,.62)], .02); M.lathe('hull2', (s*1.60,-.2,1.75), [(.24,-.06),(.24,.05),(.12,.09),(.02,.09)], 18, rot=(0,90,0)); ram(M, (s*.85,1.25,.45), (s*.85,.10,1.45), .07)
    M.cyl('steel', (-1.5,-.2,1.75), .12, 3.0, rot=(0,90,0), seg=16); M.lathe('hull2', (0,-1.05,1.22), [(.24,-.60),(.24,-.54),(.14,-.52),(.14,.52),(.24,.54),(.24,.60)], 18, rot=(0,90,0)); wheel(M, (.75,-1.05,1.22), .22, (0,90,0)); M.box('hull2', (0,1.55,.25), (1.1,.34,.42), taper=(.9,.7), bevel=.03)
    M.part('arm', (0,-.2,1.75)); M.lathe('hull', (0,-.2,1.75), [(.28,-.34),(.32,-.30),(.32,.30),(.28,.34)], 20, rot=(0,90,0)); [M.box('hull', (s*.20,.62,1.68), (.10,3.0,.24), taper=(1,.96), bevel=.02) for s in (-1,1)]; [M.box('hull2', (0,-.7+.42*i,1.72), (.34,.08,.14), bevel=.01) for i in range(7)]; [M.tube('steel', [(s*.2,-.2,2.22),(s*.2,1.9,1.96)], .022, 6) for s in (-1,1)]; M.box('hull2', (0,-.2,2.0), (.52,.14,.26), bevel=.02)
    M.lathe('hull2', (0,2.0,1.9), [(.02,-.02),(.60,.04),(.86,.26),(.86,.32),(.80,.32),(.58,.12),(.02,.06)], 28); [M.box('hull', (.62*cos(a),2.0+.62*sin(a),1.88), (.46,.07,.16), rot=(0,-20,math.degrees(a)), bevel=.01) for a in [i*tau/6 for i in range(6)]]; M.lathe('leather', (0,2.0,1.95), [(.50,.0),(.50,.05),(.02,.03)], 20); M.box('stone', (0,-1.35,1.12), (1.02,.72,.98), taper=(.88,.84), bevel=.06, plain=True); [M.box('hull2', (x,-1.35,1.10), (.09,.78,1.02), taper=(1,.85), bevel=.015) for x in (-.3,.3)]

@model
def shrine(M):
    # two horns of stone close round a hanging light
    M.fine = .9; plinth(M, 6, .3); rr = random.Random(6)
    for i in range(3):
        w = 2.62-i*.48; z = .3+i*.28; frustum(M, 'concrete2', (0,0), (w-.12,w-.12), (w-.12,w-.12), z, z+.26); n = 4-i//2
        for k in range(4): r = Matrix.Rotation(k*pi/2, 3, 'Z'); q = Quad((-w,-w,z),(w,-w,z),(w,-w,z+.28),(-w,-w,z+.28)); t = Quad((-w,-w,z+.28),(w,-w,z+.28),(w-.6,-w+.6,z+.28),(-w+.6,-w+.6,z+.28)); us = [0]+[(j+rr.uniform(-.1,.1))/n for j in range(1, n)]+[1]; plates(M, 'stone', lambda u, v, q=q, r=r: r @ q(u, v), us, [0,1], .02, -.12, .12, .025, out=r @ Vector((0,-1,0)), rng=rr); plates(M, 'stone', lambda u, v, t=t, r=r: r @ t(u, v), us, [0,1], .02, -.05, .05, .015, out=Vector((0,0,1)), jitter=.01, rng=rr)
    M.box('stone', (0,0,1.1), (2.6,2.6,.06), bevel=.02, plain=True); H = [curve(q, 4) for q in (((2.05,1.1),(2.30,2.0),(2.28,3.2),(1.98,4.5),(1.40,5.6),(.55,6.4),(.10,6.62)),((.20,6.36),(.62,5.75),(1.05,4.9),(1.32,3.9),(1.36,2.9),(1.24,1.95),(1.05,1.1)),((1.90,1.4),(2.12,2.1),(2.10,3.2),(1.83,4.4),(1.35,5.35)),((1.12,5.25),(1.46,4.1),(1.52,3.0),(1.42,2.1),(1.30,1.4)))]
    for s in (-1,1):
        o = [(s*x, z) for x, z in H[0]+H[1]]; o = o if s > 0 else o[::-1]; M.poly('stone', o, 1.3, (0,.65,0), rot=(90,0,0), bevel=.06); i_ = [(s*x, z) for x, z in H[2]+H[3]]; i_ = i_ if s > 0 else i_[::-1]; M.poly('concrete2', i_, 1.46, (0,.73,0), rot=(90,0,0), bevel=.03)
        for z, x in ((1.7,2.24),(2.5,2.34),(3.3,2.30),(4.1,2.12)): M.box('dark', (s*x,0,z), (.12,.62,.34), bevel=.015)
    M.ball('glow', (0,0,3.7), .42); M.lathe('gold', (0,0,3.7), [(.70,-.03),(.76,0),(.70,.03),(.66,0),(.70,-.03)], 40, rot=(90,0,0)); M.lathe('copper', (0,0,3.7), [(.90,-.02),(.93,0),(.90,.02),(.88,0),(.90,-.02)], 40, rot=(90,0,40)); M.tube('steel', [(0,0,6.35),(0,0,4.62)], .014, 6)
    M.lathe('stone', (0,0,1.15), [(.52,0),(.50,.12),(.36,.22),(.40,.62),(.56,.74),(.56,.82),(.42,.82),(.34,.72),(.02,.70)], 24); [M.cyl('white', (2.05*cos(a),2.05*sin(a),.58), .06, .22+.2*rr.random(), seg=8) for a in [i*.7 for i in range(9)] if abs(cos(a)) < .95]; [M.ball('glow', (1.0*cos(a),1.0*sin(a),1.24), .045, seg=6) for a in [i*tau/7+.4 for i in range(7)]]

@model
def dock(M):
    # the carryall's roost: a marked landing stone under a high gantry with a fuelling boom
    M.fine = 1.1; plinth(M, 8, .28); M.lathe('dark', (0,.3,.20), [(3.0,0),(3.0,.12),(2.75,.12),(2.75,0),(3.0,0)], 48); M.lathe('glow', (0,.3,.20), [(2.3,0),(2.3,.11),(2.22,.11),(2.22,0),(2.3,0)], 48); M.lathe('hull2', (0,.3,.24), [(1.2,.08),(1.0,.10),(.02,.10)], 32); [M.box('dark', (1.72*cos(a),.3+1.72*sin(a),.28), (.75,.16,.03), rot=(0,0,math.degrees(a)), bevel=0) for a in [i*pi/2 for i in range(4)]]; [M.ball('glow', (3.3*cos(a),.3+3.2*sin(a),.32), .07, (1,1,.6), 8) for a in [i*tau/8+.2 for i in range(8)] if .3+3.2*sin(a) > -2]
    for s in (-1,1):
        mass(M, (s*3.18,-2.80,.28), (.68,1.02), (.36,.50), 5.7, 2, [0,.2,.4,.6,.8,1], {('front',1,4):'dark',('front',0,2):'dark'}, thick=.16, seed=5+s, post=.26); [frustum(M, 'stone', (s*3.18,-2.80+d*1.0), (.20,.26), (.12,.06), .25, 3.0, .03, (0,-d*.36)) for d in (-1,1)]; M.box('hull2', (s*3.1,-2.8,6.1), (.70,1.2,.24), bevel=.04)
    girder(M, -3.05, 3.05, -2.8, 6.38, 1.0, .85); ladder(M, (-3.90,-2.8,.3), (-3.60,-2.8,6.4), side=(0,1,0)); M.box('hull', (0,-2.7,5.85), (1.3,1.3,.50), taper=(1.1,1), bevel=.05)
    M.box('hull2', (0,-1.75,5.95), (.34,1.9,.30), taper=(.8,.95), bevel=.03); ram(M, (0,-2.3,5.6), (0,-1.0,5.95), .07); pipe(M, 'copper', [(.26,-2.6,6.2),(.26,-.95,6.2),(0,-.80,5.6),(0,-.80,4.5)], .085); M.lathe('hull2', (0,-.80,4.05), [(.20,0),(.24,.04),(.24,.18),(.13,.34),(.10,.50)], 18); hose(M, (-.2,-2.5,5.9), (-.05,-.80,4.6), .55, .05)
    mass(M, (2.95,2.95,.28), (.66,.66), (.56,.56), 1.7, 2, [0,.5,1], {('left',0,1):'slit',('back',1,1):'slit'}, thick=.12, seed=2, post=.18, crown=.10); M.tube('steel', [(3.2,3.2,2.1),(3.2,3.2,4.6)], .025, 6); [M.lathe('hull', (-3.2+.72*k,3.2,.28), [(.30,0),(.33,.05),(.33,.9),(.24,1.06),(.02,1.10)], 18) for k in range(2)]; pipe(M, 'copper', [(-3.2,3.2,1.4),(-3.2,3.2,1.62),(-2.48,3.2,1.62),(-2.48,3.2,1.4)], .05, 8)

@model
def statue(M):
    # robed colossus, 27 m, both hands on the hilt of a sword that stands before it. Carved in sculpt.py
    from sculpt import colossus, carve, GRIP; M.fine = 1.3; rr = random.Random(12)
    for z0, z1, w0, w1, n in ((-.6,1.0,5.88,5.70,4),(1.0,2.05,5.05,4.94,4),(2.05,3.2,4.72,4.58,3)):   # stepped base of fitted blocks
        M.box('concrete2', (0,0,z0), (w0*2-.3,w0*2-.3,z1-z0-.03), bevel=0, plain=True)
        for k in range(4):
            r = Matrix.Rotation(k*pi/2, 3, 'Z'); q = Quad((-w0,-w0,z0),(w0,-w0,z0),(w1,-w1,z1),(-w1,-w1,z1)); us = [0]+[(i+rr.uniform(-.16,.16))/n for i in range(1, n)]+[1]
            plates(M, 'stone', lambda u, v, q=q, r=r: r @ q(u, v), us, [0,1], .05, -.32, .32, .05, out=r @ Vector((0,-1,0)), jitter=.05, rng=rr)
        plates(M, 'stone', Quad((-w1,-w1,z1),(w1,-w1,z1),(w1,w1,z1),(-w1,w1,z1)), [i/4 for i in range(5)], [i/4 for i in range(5)], .04, -.10, .10, .04, jitter=.02, rng=rr)
    carve(M, 'stone', colossus, (-5.6,-4.9,2.95), (5.6,5.4,26.4), .085, 29000)
    y = GRIP; M.poly('steel', [(-.36,0),(-.30,.10),(-.10,.13),(-.07,.08),(.07,.08),(.10,.13),(.30,.10),(.36,0),(.30,-.10),(.10,-.13),(.07,-.08),(-.07,-.08),(-.10,-.13),(-.30,-.10)], 8.7, (0,y,3.75), bevel=0); M.poly('steel', [(-.36,0),(0,.13),(.36,0),(0,-.13)], .75, (0,y,3.0), bevel=0)
    M.lathe('hull2', (0,y,12.40), [(.40,0),(.42,.10),(.30,.24),(.23,.36)], 16); M.tube('hull2', [(-1.75,y,12.26),(-1.45,y,12.42),(-.5,y,12.50),(.5,y,12.50),(1.45,y,12.42),(1.75,y,12.26)], .15, 10)
    for s in (-1,1): M.lathe('gold', (s*1.72,y,12.28), [(.15,-.02),(.20,.03),(.20,.10),(.12,.20),(.01,.26)], 12, rot=(0,s*118,0))
    M.lathe('leather', (0,y,12.7), [(.22,0),(.245,.1),(.235,2.6),(.22,2.75)], 14); M.lathe('gold', (0,y,15.36), [(.24,0),(.28,.06),(.25,.12)], 16); M.lathe('hull2', (0,y,15.46), [(.25,0),(.36,.14),(.38,.34),(.27,.50),(.10,.58),(.01,.59)], 8)
    for s in (-1,1): M.ball('glowblue', (s*.37,1.36,22.43), .075, (1.5,.5,.55), 10)
    [M.box('stone', (sx*5.15,sy*5.15,.9), (1.25,1.25,1.35), taper=(.78,.78), bevel=.06, plain=True) for sx in (-1,1) for sy in (-1,1)]

@model
def crate(M):
    # a strongbox of plate held by heavy frames, filled through a hatch in the lid
    M.fine = .8; plinth(M, 4, .2); mass(M, (0,0,.18), (1.66,1.66), (1.54,1.54), 1.92, dict(front=[0,.34,.66,1],back=[0,.34,.66,1],left=[0,.34,.66,1],right=[0,.34,.66,1]), [0,.5,1], {('front',1,0):'dark'}, thick=.12, m='hull', core='dark', seed=3, post=.24, crown=0)
    for k in range(4):   # frames, pressed ribs, feet
        r = Matrix.Rotation(k*pi/2, 3, 'Z'); d = k*90
        for x in (-.55,.55): p = r @ Vector((x,1.62,0)); M.box('hull2', (p.x,p.y,.16), (.20,.20,2.02), rot=(3.6 if k % 2 == 0 else 0, 0, d), taper=(.9,.8), bevel=.025)
        for x in (-1.05,1.05):
            for j in range(4): p = r @ Vector((x-.27+.18*j,1.645,1.24)); M.box('hull', (p.x,p.y,1.22), (.07,.06,.70), rot=(0,0,d), bevel=.02)
        p = r @ Vector((0,1.68,0)); M.box('hull2', (p.x,p.y,.92), (3.2,.10,.14), rot=(0,0,d), bevel=.02)
    M.box('hull', (0,0,2.08), (3.10,3.10,.12), bevel=.03, plain=True); plates(M, 'hull', Quad((-1.5,-1.5,2.2),(1.5,-1.5,2.2),(1.5,1.5,2.2),(-1.5,1.5,2.2)), [0,.33,.67,1], [0,.33,.67,1], .03, 0, .04, .012, skip=lambda i, j: i == 1 and j == 1); M.lathe('hull2', (0,0,2.2), [(.52,0),(.54,.10),(.44,.12),(.42,.04),(.02,.10)], 28); wheel(M, (0,0,2.34), .20, (0,0,0))
    for s in (-1,1): M.tube('steel', [(s*1.2,-1.0,2.24),(s*1.2,-1.0,2.42),(s*1.2,1.0,2.42),(s*1.2,1.0,2.24)], .03, 8)
    M.box('dark', (0,1.70,.45), (.62,.06,.42), bevel=.01); M.box('glow', (0,1.74,.80), (.30,.02,.035), bevel=0); ladder(M, (1.05,-1.72,.2), (1.05,-1.66,2.3))

@model
def port(M):
    # goods come up from the stores through a throat of stone and roll out onto the belt
    M.fine = .6; frustum(M, 'concrete2', (0,0), (.95,.95), (.93,.93), -.5, .26); q = Quad((-.93,-.93,.26),(.93,-.93,.26),(.93,.93,.26),(-.93,.93,.26)); plates(M, 'concrete2', q, [0,.33,.67,1], [0,.5,1], .015, -.01, .05, .012)
    for s in (-1,1): slab(M, 'stone', s*.72, .26, [(-.88,.2),(.66,.2),(.60,.62),(.20,1.18),(-.10,1.50),(-.70,1.50)], .035); slab(M, 'concrete2', s*.87, .07, [(-.70,.3),(.30,.3),(.02,1.02),(-.18,1.24),(-.58,1.24)], .015)
    slab(M, 'stone', 0, 1.24, [(-.84,.2),(-.48,.2),(-.42,1.44),(-.72,1.44)], .03); slab(M, 'hull', 0, 1.20, [(-.50,1.18),(.02,1.18),(.10,1.26),(-.16,1.50),(-.50,1.50)], .025); M.box('dark', (0,-.10,.28), (1.18,.75,.92), bevel=0); M.box('belt', (0,.36,.27), (1.12,.84,.06), bevel=0); [M.cyl('steel', (-.56,.02+.2*k,.31), .035, 1.12, rot=(0,90,0), seg=10, bevel=0) for k in range(4)]
    for i in range(6): M.poly('rubber', [(-.085,0),(.085,0),(.08,-.42),(-.08,-.42)], .012, (-.47+.188*i,.30,1.16), rot=(84,0,0), bevel=0)
    M.box('glowblue', (0,.085,1.30), (.62,.03,.045), rot=(0,0,0), bevel=0); M.box('hull2', (0,-.33,1.50), (.66,.40,.10), taper=(.9,.8), bevel=.02); ribs(M, 'dark', 0, -.33, 1.59, .30, 6, .03, .03, .09); M.box('hull2', (.0,-.90,.55), (.52,.10,.60), bevel=.02); lamp(M, (.42,.10,1.44), .05)

def arc(r, a, b, n, c, s): return [(c[0]-s*r*sin(a+(b-a)*i/n), c[1]-r*cos(a+(b-a)*i/n)) for i in range(n+1)]
def beltlegs(M):
    for y in (-.62,.62): [M.box('concrete2', (s*.80,y,-.5), (.24,.26,.52), taper=(.7,.7), bevel=.02) for s in (-1,1)]; M.box('dark', (0,y,-.06), (1.5,.07,.10), bevel=.01)
def beltbase(M, m, light):
    """A rubber belt on rollers between two steel channels. The shader moves the slot `belt` and its chevrons."""
    M.fine = .7; beltlegs(M); M.box('belt', (0,0,.205), (1.46,2.0,.075), bevel=0)
    for y in (-.75,-.25,.25,.75): M.cyl('steel', (-.76,y,.125), .07, 1.52, rot=(0,90,0), seg=10, bevel=0)
    for s in (-1,1):
        M.box(m, (s*.86,0,.02), (.07,2.0,.36), bevel=0); M.box(m, (s*.82,0,.375), (.17,2.0,.035), bevel=.008); M.box(m, (s*.90,0,.02), (.12,2.0,.035), bevel=0)
        for y in (-.75,-.25,.25,.75): M.cyl('dark', (s*.895-.02,y,.125), .05, .04, rot=(0,90,0), seg=8, bevel=0)
        for y in (-.5,.5): M.poly('gold', [(-.045,-.10),(0,-.05),(.045,-.10),(.045,.03),(0,.10),(-.045,.03)], .008, (s*.82,y,.41), bevel=0)
        if light: M.box(light, (s*.925,0,.23), (.03,1.7,.05), bevel=0)
@model
def belt1(M): beltbase(M, 'hull', None)
@model
def belt2(M): beltbase(M, 'hull2', 'glow')
@model
def belt3(M): beltbase(M, 'dark', 'glowblue')
def corner(M, s):
    """Belt fed from the side: s=1 enters from the right (+X), leaves to the front (+Y)."""
    M.fine = .6; c = (s*1.,1.); q = pi/2; ring = lambda r0, r1, n=12: arc(r1, 0, q, n, c, s) + arc(r0, q, 0, n, c, s); M.box('concrete2', (-s*.62,-.62,-.5), (.3,.3,.52), rot=(0,0,45), taper=(.7,.7), bevel=.02); M.box('concrete2', (s*.72,.72,-.5), (.3,.3,.52), taper=(.7,.7), bevel=.02)
    M.poly('belt', ring(.27,1.73), .075, (0,0,.205), bevel=0)
    for r in (.14,1.86): M.poly('hull', ring(r-.035,r+.035), .36, (0,0,.02), bevel=0); M.poly('hull', ring(max(r-.085,.02),r+.085) if r > 1 else ring(r-.05,r+.12), .035, (0,0,.375), bevel=.008)
    for i in range(4): a = (i+.5)*q/4; x, y = c[0]-s*sin(a), c[1]-cos(a); M.tube('steel', [(c[0]-s*.2*sin(a),c[1]-.2*cos(a),.125),(c[0]-s*1.8*sin(a),c[1]-1.8*cos(a),.125)], .065, 8)
    for a in (.4,1.17): x, y = c[0]-s*1.86*sin(a), c[1]-1.86*cos(a); M.poly('gold', [(-.045,-.10),(0,-.05),(.045,-.10),(.045,.03),(0,.10),(-.045,.03)], .008, (x,y,.41), rot=(0,0,s*(90-math.degrees(a))), bevel=0)
@model
def corner_l(M): corner(M, -1)
@model
def corner_r(M): corner(M, 1)
@model
def arrow(M): M.poly('glow', [(-.5,-.55),(0,-.15),(.5,-.55),(.5,.05),(0,.55),(-.5,.05)], .10, (0,0,0), bevel=.02)
@model
def splitter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05, plain=True); M.box('dark', (0,0,.4), (1.3,1.3,.12), bevel=.03); M.lathe('steel', (0,0,.5), [(.5,0),(.45,.12),(.01,.16)], 24); [M.box('glow', (.75*cos(a),.75*sin(a),.41), (.08,.3,.04), rot=(0,0,math.degrees(a)), bevel=0) for a in (0,pi/2,pi,-pi/2)]
@model
def sorter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05, plain=True); [M.box('hull2', (s*.8,0,.3), (.25,1.4,.9), bevel=.04) for s in (-1,1)]; M.box('hull2', (0,0,1.1), (1.9,1.0,.28), bevel=.05); M.box('glowblue', (0,.52,1.18), (.9,.03,.08), bevel=0); M.box('belt', (0,0,.38), (1.2,1.9,.06), bevel=0)
@model
def tunnel(M): M.box('concrete', (0,-.35,-.6), (1.96,1.25,1.75), taper=(.9,.6), bevel=.06); M.box('dark', (0,.28,.05), (1.4,.7,.7), bevel=.03); [M.box('hull', (s*.86,.5,-.4), (.12,1.0,.81), bevel=.02) for s in (-1,1)]; M.box('belt', (0,.5,.205), (1.46,1.0,.075), bevel=0)

@model
def harvester(M):
    # 12 m crawler. A beetle: overlapping shell plates over an open engine bay, four track units on arms, a wide intake in front.
    L = Loft([(-5.1,1.7,.7,.5,3.3,3.2),(-4.4,2.45,1.7,.9,3.1,3.4),(-2.6,2.75,2.35,1.1,3.0,3.6),(-.4,2.75,2.5,1.1,2.95,3.6),(1.6,2.6,2.05,1.1,2.9,3.6),(3.0,2.35,1.35,1.0,2.8,3.8),(3.9,2.05,.75,.8,2.7,4.0)])
    skin(M, 'dark', L, 26, 40); rng = random.Random(2)
    for i in range(6):   # the back shell: six bands, each lying over the one behind it
        u0 = .35+i*.92; plates(M, 'hull', L, [u0, u0+1.02], [.035+k*.0775 for k in range(13)], gap=.035, off=.03+.02*(i % 2), thick=.10, cham=.03, nu=4, nv=3, jitter=.015, skip=lambda _, j, i=i: (i in (1, 2, 3) and j in (0, 11)) or (i == 4 and j in (5, 6)), rng=rng)
    plates(M, 'hull2', L, [.5, 1.5, 2.5, 3.5, 4.5, 5.4], [.54, .60, .66], gap=.05, off=.02, thick=.06, nu=3, nv=2, rng=rng); plates(M, 'hull2', L, [.5, 1.5, 2.5, 3.5, 4.5, 5.4], [.84, .90, .96], gap=.05, off=.02, thick=.06, nu=3, nv=2, rng=rng)
    M.box('dark', (0,-.6,1.35), (3.4,7.6,.7), bevel=.06)
    # spine: conveyor housing with louvres
    M.box('hull2', (0,-1.6,5.25), (1.15,5.2,.42), taper=(.78,.94), bevel=.05); ribs(M, 'dark', 0, -1.6, 5.62, .72, 14, .10, .10, .33, 'y')
    # bridge
    B = Loft([(1.0,.9,.7,.4,4.75,3.4),(1.6,1.35,.85,.6,4.75,3.6),(2.6,1.45,.80,.7,4.65,3.8),(3.25,1.30,.55,.6,4.55,4.0)]); skin(M, 'hull2', B, 10, 32); plates(M, 'hull', B, [.1, 1.0, 1.9, 2.75], [.03, .12, .20, .30, .38, .47], gap=.03, off=.0, thick=.05, nu=3, nv=2, rng=rng)
    for i in range(5): x = -.98+i*.49; M.box('glass', (x,3.22+.05*(2-abs(i-2)),4.34), (.44,.10,.52), rot=(-14,0,-(i-2)*7), bevel=.02, plain=True); M.box('hull2', (x-.245,3.27+.03*(2-abs(i-2.5)),4.30), (.05,.12,.60), rot=(-14,0,0), bevel=.01)
    M.box('hull', (0,3.42,4.92), (2.85,.62,.10), rot=(-8,0,0), bevel=.03); M.box('hull2', (0,3.38,4.18), (2.8,.35,.12), bevel=.03)
    for s in (-1, 1):
        M.tube('dark', [(s*1.2,1.4,5.5),(s*1.2,1.2,6.4)], .03, 6); lamp(M, (s*1.05,3.72,5.06), .10); lamp(M, (s*1.8,3.98,3.12), .19); lamp(M, (s*1.32,4.05,3.02), .12)
        # engine bay: pipes, tanks, tie rods seen under the lifted shell
        for z, r in ((2.35,.13),(2.72,.09),(2.05,.07)): M.tube('copper' if z == 2.35 else 'steel', [(s*2.05,-3.9,z+.3),(s*2.62,-3.3,z),(s*2.70,-.2,z),(s*2.62,2.2,z),(s*2.1,3.0,z+.1)], r, 10)
        for y in (-2.6,-1.2,.2): M.lathe('hull2', (s*2.62,y,3.30), [(.02,-.60),(.24,-.56),(.30,-.44),(.30,.44),(.24,.56),(.02,.60)], 18, rot=(-90,0,0)); M.box('steel', (s*2.62,y-.3,2.98), (.66,.06,.64), bevel=.01); M.box('steel', (s*2.62,y+.3,2.98), (.66,.06,.64), bevel=.01)
        rail(M, [(s*1.5,1.0,5.05),(s*1.95,.2,5.0),(s*2.0,-2.6,5.0),(s*1.5,-3.7,4.95)], .8); ladder(M, (s*2.95,1.45,1.75), (s*2.35,1.05,4.65), side=(0,1,0)); hose(M, (s*2.5,2.5,3.3), (s*2.15,4.6,2.0), .25, .05); hose(M, (s*2.35,2.5,3.1), (s*2.0,4.6,1.8), .30, .04)
        # track units
        for y in (2.35,-3.05):
            M.tube('dark', [(s*1.6,y,1.75),(s*2.75,y,1.05)], .34, 14); M.box('hull', (s*2.75,y,1.28), (1.22,3.0,.42), taper=(.82,.72), bevel=.06); M.box('hull2', (s*2.75,y,.98), (1.02,2.5,.34), bevel=.03)
            path = []; n = 30; hl, rr = 1.45, .56
            for i in range(240):
                t = i/240*(4*hl+tau*rr); q = 2*hl
                if t < q: path.append((-hl+t, .06, 0))
                elif t < q+pi*rr: a = (t-q)/rr; path.append((hl+rr*sin(a), .06+rr-rr*cos(a), a))
                elif t < 2*q+pi*rr: path.append((hl-(t-q-pi*rr), .06+2*rr, pi))
                else: a = (t-2*q-pi*rr)/rr; path.append((-hl-rr*sin(a), .06+rr+rr*cos(a), pi+a))
            for i in range(n):
                py, pz, a = path[int(i*240/n)]; M.box('rubber', (s*2.75,y+py+sin(a)*.0,pz), (.98,.235,.09), rot=(math.degrees(a),0,0), bevel=.012); M.box('dark', (s*2.75,y+py+.045*sin(a),pz-.045*cos(a)), (.86,.05,.05), rot=(math.degrees(a),0,0), bevel=0)
            for k in (-1.45,1.45): M.lathe('dark', (s*2.75,y+k,.62), [(.10,-.30),(.42,-.28),(.47,-.18),(.47,.18),(.42,.28),(.10,.30)], 20, rot=(0,90,0)); M.bolts('steel', (s*3.05,y+k,.62), .28, 8, .03, (0,90,0), .03)
            for k in (-.88,-.30,.30,.88): M.lathe('dark', (s*2.75,y+k,.40), [(.06,-.32),(.25,-.30),(.28,-.20),(.28,.20),(.25,.30),(.06,.32)], 16, rot=(0,90,0)); M.cyl('steel', (s*3.04,y+k,.40), .09, .06, rot=(0,90,0), seg=10, bevel=0)
        ram(M, (s*2.1,.7,2.1), (s*2.7,1.7,1.45), .11); ram(M, (s*2.1,-1.3,2.1), (s*2.7,-2.3,1.45), .11)
        # intake arms
        M.poly('hull', [(2.6,2.55),(4.2,2.25),(5.9,1.15),(6.15,.72),(5.9,.32),(5.3,.28),(4.7,.85),(2.6,1.55)], .16, (s*2.72-.08,0,0), (90,0,90), .03); M.poly('hull2', [(3.0,2.25),(4.2,1.95),(5.5,1.05),(4.9,1.0),(3.0,1.75)], .22, (s*2.72-.11,0,0), (90,0,90), .02); M.lathe('steel', (s*2.84,5.4,.75), [(.02,-.05),(.30,-.03),(.30,.03),(.02,.05)], 20, rot=(0,90,0)); M.bolts('dark', (s*2.86,5.4,.75), .20, 6, .035, (0,90,0), .05); ram(M, (s*1.95,3.5,2.9), (s*2.35,5.1,1.75), .12)
    # intake hood: a curved lip over the drum
    H = Loft([(3.6,2.45,.30,.25,2.35,5),(4.5,2.6,.32,.22,2.15,5),(5.4,2.6,.26,.18,1.78,5),(6.05,2.5,.16,.12,1.42,5)]); skin(M, 'dark', H, 8, 24); plates(M, 'hull', H, [.05, 1.0, 2.0, 2.95], [.06, .155, .25, .345, .44], gap=.03, off=0, thick=.05, nu=3, nv=2, rng=rng)
    M.box('dark', (0,4.1,.55), (4.7,.5,1.5), taper=(1,.7), bevel=.04); [M.box('steel', (-2.2+i*.4,5.98,1.28), (.10,.34,.10), rot=(-38,0,0), bevel=.012) for i in range(12)]
    # stacks, mast, house plate
    for x, h in ((-1.1,2.0),(0,2.35),(1.1,2.0)):
        M.lathe('dark', (x,-4.05,4.35), [(.40,0),(.42,.25),(.31,.35),(.30,h-.35),(.39,h-.25),(.40,h),(.30,h),(.26,h-.5)], 20, rot=(9,0,0)); [M.lathe('steel', (x,-4.05-.16*(.55+k*.4),4.35+.55+k*.4), [(.31,0),(.345,.02),(.345,.07),(.31,.09)], 20, rot=(9,0,0)) for k in range(3)]
    M.box('dark', (0,-4.72,3.0), (2.6,.5,1.25), taper=(.9,.6), bevel=.05); vent(M, (0,-5.02,3.05), 2.3, 1.05, 8, 180, 'steel'); M.box('house', (0,-5.16,2.45), (2.0,.05,.42), bevel=.01)
    M.tube('dark', [(1.0,-.2,5.4),(1.0,-.25,8.0)], .045, 8, .018); M.ball('glow', (1.0,-.25,8.03), .07, seg=10); M.tube('steel', [(.7,-.24,7.2),(1.3,-.24,7.2)], .015, 5); M.lathe('hull2', (-.95,-.1,5.35), [(.30,0),(.30,.12),(.12,.18),(.12,.5)], 16); M.box('hull', (-.95,-.1,5.85), (1.2,.12,.18), rot=(0,0,20), bevel=.02)
    M.part('drum', (0,5.4,.75)); M.lathe('dark', (0,5.4,.75), [(.18,-2.6),(.44,-2.58),(.46,-2.4),(.40,-2.35),(.40,2.35),(.46,2.4),(.44,2.58),(.18,2.6)], 24, rot=(0,90,0))
    for r in range(15):   # picks wound in two spirals from the middle outward
        for k in range(3): t = k/3*tau+abs(r-7)*.38; x = -2.24+r*.32; M.box('hull2', (x,5.4+.38*cos(t),.75+.38*sin(t)), (.13,.13,.12), rot=(math.degrees(t)-90,0,0), bevel=.01); M.box('steel', (x,5.4+.48*cos(t),.75+.48*sin(t)), (.07,.10,.22), taper=(.5,.15), rot=(math.degrees(t)-64,0,0), bevel=0)

def tri(M, m, p, thick):
    """Flat three sided pane, p counterclockwise seen from outside."""
    import bmesh; bm = bmesh.new(); n = (p[1]-p[0]).cross(p[2]-p[0]).normalized(); g = (p[0]+p[1]+p[2])/3; a = [bm.verts.new(q) for q in p]; b = [bm.verts.new(q-n*thick) for q in p]; bm.faces.new(a)
    for i in range(3): bm.faces.new((a[i], b[i], b[(i+1) % 3], a[(i+1) % 3]))
    M._add(bm, m, (0,0,0), (0,0,0), 0)
def film(M, rows):
    """Skin between two edges: one sheet, seen from both sides."""
    import bmesh; bm = bmesh.new(); R = [[bm.verts.new(a), bm.verts.new(b)] for a, b in rows]
    for a, b in zip(R, R[1:]): bm.faces.new((a[0], b[0], b[1], a[1]))
    M._add(bm, 'film', (0,0,0), (0,0,0), 0)
THOPTER_WINGS = ((1.30,2.66),(.36,2.74),(-.58,2.70)); THOPTER_SPAN = (8.2,8.8,7.8)   # hinge (y, z) of the three blades on a side, their length
THOPTER_LEGS = (('A',(.58,1.95,1.52),(1.50,2.45,1.98),(1.95,3.05,.05)),('B',(.56,-.95,1.72),(1.52,-1.60,2.02),(2.05,-2.35,.05)))   # hip, knee, foot
class Facet:
    """Body of flat faces along Y. secs from back to front: (y, keel, low, chine, shoulder, ridge), each (half width, z). Face 0 lies right over the chine, 2 on top, 7 is the belly."""
    def __init__(s, secs, cx=0.):
        s.k = []
        for y, k, l, c, h, r in secs: R = [c, h, r]; s.k.append([Vector((cx+x, y, z)) for x, z in R + [(-x, z) for x, z in R[::-1]] + [(-l[0], l[1]), (-k[0], k[1]), k, l]])
        s.n = len(secs)-1; s.m = 10
    def __call__(s, u, v): u = min(max(u, 0), s.n); i = min(int(u), s.n-1); v = v % 1*s.m; j = int(v); a, b = (s.k[q][j].lerp(s.k[q][(j+1) % s.m], v-j) for q in (i, i+1)); return a.lerp(b, u-i)
    def cell(s, i, j): a, b = s.k[i], s.k[i+1]; q = (j+1) % s.m; return Quad(a[j], b[j], b[q], a[q])
    def core(s, M, m, sink=.02):   # the closed body under the plates
        import bmesh; bm = bmesh.new(); R = []
        for ring in s.k: c = sum(ring, Vector())/s.m; R.append([bm.verts.new(p-(p-c).normalized()*sink) for p in ring])
        for a, b in zip(R, R[1:]):
            for j in range(s.m): q = (j+1) % s.m; bm.faces.new((a[j], b[j], b[q], a[q]))
        bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0)
def pane(M, m, Q, r=(0,1,0,1), gap=.02, off=0., thick=.03, cham=.012):
    """One flat plate on part r of a patch, gap in metres."""
    w, h = Q.size(); a, b, c, d = r; plate(M, m, Q, (a+gap/w/2, b-gap/w/2, c+gap/h/2, d-gap/h/2), off, thick, cham)
def foil(M, m, secs, bevel=0.):
    """Solid blade with a diamond section. secs: [(leading point, trailing point, thickness, up)]"""
    import bmesh; bm = bmesh.new(); R = []
    for a, b, t, up in secs: a, b, up = Vector(a), Vector(b), Vector(up); c = a.lerp(b, .38); R.append([bm.verts.new(q) for q in (a, c+up*t/2, b, c-up*t/2)])
    for a, b in zip(R, R[1:]):
        for j in range(4): q = (j+1) % 4; bm.faces.new((a[j], b[j], b[q], a[q]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)

@model
def thopter(M):
    # a dragonfly in armour: flat faceted plates, a glass head, a thin tail, six rigid blades on two gearboxes, four folding legs
    # Hinges here are read back by scripts/client/flyer.gd. Wings are built straight out to the side, legs standing.
    rng = random.Random(5); up = Vector((0,0,1))
    B = Facet([(-2.1,(.13,1.86),(.27,1.93),(.37,2.16),(.30,2.40),(.13,2.52)),(-1.1,(.26,1.54),(.54,1.68),(.74,2.10),(.60,2.60),(.24,2.84)),(.4,(.32,1.34),(.68,1.54),(.90,2.06),(.72,2.70),(.28,2.98)),(1.6,(.30,1.27),(.64,1.46),(.86,2.00),(.70,2.64),(.26,2.94)),
        (2.15,(.28,1.25),(.62,1.42),(.90,1.94),(.73,2.55),(.23,2.84)),(3.05,(.25,1.21),(.58,1.36),(.89,1.80),(.69,2.37),(.18,2.65)),(3.95,(.19,1.23),(.46,1.33),(.71,1.66),(.53,2.06),(.13,2.26)),(4.65,(.13,1.30),(.31,1.37),(.48,1.57),(.35,1.82),(.09,1.93)),(5.0,(.06,1.40),(.13,1.43),(.20,1.52),(.14,1.62),(.04,1.66))])
    B.core(M, 'inner')
    for i in range(B.n):
        for j in range(10):
            Q = B.cell(i, j); w, h = Q.size()
            if 4 <= i <= 6 and j in (0,1,3,4,5,9): continue   # glass
            m = 'armour' if j in (0,1,2,3,4) else 'armour2'
            if w > 1.1 and h > .25:
                t = rng.choice((.36,.62)); [pane(M, m if rng.random() > .3 else 'armour2', Q, r, .014, 0, .024+.012*rng.random()) for r in ((0,t,0,1),(t,1,0,1))]
                x = (t+1)/2 if t < .5 else t/2; pane(M, 'armour2', Q, (x-.13/w*1.4, x+.13/w*1.4, .5-.10/h, .5+.10/h), 0, .035, .012, .008); [pane(M, 'steel', Q, (x+k*.15/w-.012/w, x+k*.15/w+.012/w, .5+q*.075/h-.012/h, .5+q*.075/h+.012/h), 0, .035, .010, .004) for k in (-1,1) for q in (-1,1)]
            else: pane(M, m, Q, gap=.016, thick=.026+.010*rng.random())
    # head: every pane is broken over a point in its middle, like the eye of an insect
    for i in (4, 5, 6):
        for j in (0,1,3,4,5,9):
            Q = B.cell(i, j); low = j in (5, 9); c = Q.c; mid = Q(.5, .5) + (c[1]-c[0]).cross(c[3]-c[0]).normalized()*(.030 if low else .065)
            for a, b in ((0,1),(1,2),(2,3),(3,0)):
                T = [c[a], c[b], mid]; g = sum(T, Vector())/3; n = (T[1]-T[0]).cross(T[2]-T[0]).normalized(); T = [p+(g-p).normalized()*.022 for p in T]; tri(M, 'glass', [p+n*.012 for p in T], .03)
        for j in (0,1,3,4,5,9): a, b = B.k[i][j], B.k[i+1][j]; M.tube('blade', [a, b], .021, 5)
        ring = B.k[i]; [M.tube('blade', [ring[j], ring[(j+1) % 10]], .030 if i > 4 else .045, 5) for j in (0,1,3,4,5,9)]
    ring = B.k[7]; [M.tube('blade', [ring[j], ring[(j+1) % 10]], .028, 5) for j in range(10)]
    # tail: long armoured segments, each a little wider at its end than the start of the next
    n = 6; ys = [-1.85-6.35*(k/n)**.94 for k in range(n+1)]; rad = lambda y: .345-.255*((-1.85-y)/6.35)**.8; zc = lambda y: 2.18+.0062*(y+1.85)**2
    def sec(y, r): z = zc(y); return (y, (r*.34,z-r*.92), (r*.78,z-r*.60), (r*1.02,z+r*.05), (r*.70,z+r*.66), (r*.24,z+r*1.0))
    M.tube('inner', [(0,y,zc(y)) for y in ys], .27, 10, .06)
    for a, b in zip(ys, ys[1:]):
        r0, r1 = rad(a), rad(b); S = Facet([sec(b+.05, r1*1.09), sec((a+b)/2, (r0+r1)*.51), sec(a-.035, r0*.97)]); S.core(M, 'inner', .012); [pane(M, 'armour' if q < 5 else 'armour2', S.cell(k, q), gap=.010, thick=.016, cham=.007) for q in range(10) for k in (0, 1)]
        foil(M, 'blade', [((0,a-.12,zc(a)+r0*.92),(0,b+.10,zc(b)+r1*1.0),.05,(1,0,0)),((0,a-.45,zc(a)+r0*1.0+.07),(0,b+.12,zc(b)+r1*1.0+.05),.012,(1,0,0))])
    e = zc(-8.2)
    for s in (-1, 1): foil(M, 'blade', [((s*.05,-7.35,e+.03),(s*.05,-8.15,e+.03),.07,(0,0,1)),((s*.98,-8.25,e+.46),(s*.98,-8.60,e+.46),.03,(0,0,1)),((s*1.20,-8.62,e+.55),(s*1.20,-8.76,e+.55),.010,(0,0,1))]); foil(M, 'blade', [((s*.04,-7.6,e-.02),(s*.04,-8.15,e-.02),.05,(0,0,1)),((s*.44,-8.25,e-.40),(s*.44,-8.5,e-.40),.015,(0,0,1))])
    M.lathe('armour2', (0,-8.2,e), [(.10,0),(.10,.12),(.05,.34),(.012,.62)], 8, rot=(90,0,0)); M.ball('glow', (0,-8.28,e+.10), .035, (1,1.6,.6), 8)
    # spine: gearbox cooler between the wings
    M.box('dark', (0,.35,2.98), (.50,2.0,.16), taper=(.7,.86), bevel=.03, plain=True); [M.box('steel', (0,-.45+k*.16,3.10), (.30,.045,.07), rot=(28,0,0), bevel=.006) for k in range(11)]; foil(M, 'blade', [((0,1.30,2.95),(0,-1.0,2.86),.12,(1,0,0)),((0,.55,3.30),(0,-1.05,3.02),.04,(1,0,0))])
    M.tube('dark', [(.13,-.9,2.95),(.13,-1.25,3.75)], .014, 5, .005)
    # chin: sensor ball, two probes like jaws
    M.lathe('armour2', (0,3.75,1.24), [(.19,0),(.21,-.05),(.17,-.12)], 10); M.ball('dark', (0,3.77,1.10), .145, seg=14); M.ball('glass', (0,3.86,1.06), .085, seg=10)
    for s in (-1, 1):
        M.cur = M.parts['body']; M.tube('dark', [(s*.17,4.55,1.38),(s*.20,5.0,1.30)], .040, 7, .032); M.tube('dark', [(s*.20,4.95,1.31),(s*.19,5.75,1.24)], .024, 6, .010)
        M.box('dark', (s*.335,4.20,1.24), (.17,.16,.12), bevel=.02); lamp(M, (s*.335,4.29,1.30), .055)
        # shoulder gearbox: one long faceted housing, the wings come out of three collars
        G = Facet([(-1.75,(.07,2.38),(.12,2.42),(.14,2.52),(.11,2.62),(.05,2.66)),(-1.05,(.14,2.30),(.26,2.40),(.30,2.64),(.22,2.88),(.10,2.96)),(.4,(.17,2.26),(.31,2.38),(.36,2.68),(.26,2.98),(.11,3.08)),(1.55,(.14,2.28),(.27,2.38),(.31,2.62),(.22,2.86),(.09,2.94)),(2.25,(.05,2.38),(.10,2.41),(.12,2.48),(.09,2.55),(.04,2.58))], s*.80)
        G.core(M, 'inner')
        for i in range(G.n):
            for j in range(10):
                Q = G.cell(i, j); side = j in ((0, 9) if s > 0 else (4, 5)); hid = j in ((4, 5) if s > 0 else (0, 9))
                if hid: continue
                if i in (1, 2) and not side and Q.size()[1] > .15: [pane(M, 'armour', Q, r, .014, 0, .022+.012*rng.random()) for r in ((0,.5,0,1),(.5,1,0,1))]
                else: pane(M, 'armour' if not side else 'armour2', Q, gap=.014, thick=.024)
        for k, (y, z) in enumerate(THOPTER_WINGS):
            M.lathe('blade', (s*1.02,y,z), [(.27,0),(.27,.09),(.22,.16),(.19,.16),(.17,.05)], 12, rot=(0,s*90,0)); M.ball('dark', (s*1.10,y,z), .155, seg=14); M.bolts('steel', (s*1.125,y,z), .235, 6, .015, (0,s*90,0), .015)
            hose(M, (s*.82,y+.32,z+.12), (s*1.08,y+.18,z+.08), -.04, .014, n=5)
        # intake: a wedge that grows out of the flank and opens forward, exhaust slots behind it
        W = [(-.35,.80,.84,1.80,1.98),(.7,.80,1.05,1.64,2.10),(1.62,.78,1.16,1.60,2.16)]; ring = lambda q, g=0.: [Vector(p) for p in ((s*q[1],q[0],q[3]+g),(s*(q[2]-.10),q[0],q[3]+g),(s*(q[2]-g),q[0],q[3]+.12+g),(s*(q[2]-g),q[0],q[4]-.10-g),(s*(q[2]-.14),q[0],q[4]-g),(s*q[1],q[0],q[4]-g))]
        for a, b in zip(W, W[1:]):
            A, D = ring(a), ring(b)
            for k in range(5): Q = Quad(A[k], D[k], D[k+1], A[k+1]) if s > 0 else Quad(D[k], A[k], A[k+1], D[k+1]); pane(M, 'armour2' if k in (0, 4) else 'armour', Q, gap=.006, thick=.03, cham=.010)
        A = ring(W[2]); M.box('inner', (s*.90,1.12,1.70), (.36,.78,.36), bevel=.01, plain=True); [M.tube('blade', [A[k], A[k+1]], .024, 5) for k in range(5)]; [M.box('dark', (s*(.86+.085*q),1.50,1.64), (.014,.14,.48), rot=(0,0,s*10), bevel=0) for q in range(4)]
        for q in range(4): M.box('dark', (s*(.80-.035*q),-.50-.17*q,1.94+.01*q), (.10,.09,.30), rot=(0,0,-s*20), bevel=.012, taper=(1,.7))
        M.lathe('dark', (s*.36,-1.72,2.38), [(.13,-.4),(.15,0),(.145,.30),(.115,.30),(.10,.05)], 8, rot=(90,0,0)); M.lathe('glow', (s*.36,-1.81,2.38), [(.02,0),(.095,.0),(.095,.01),(.02,.01)], 8, rot=(90,0,0))
        # legs: thigh and shin are parts of their own, hip sockets stay on the body
        for n, H, K, F in THOPTER_LEGS:
            H, K, F = (Vector((s*q[0], q[1], q[2])) for q in (H, K, F)); side = 'L' if s < 0 else 'R'; M.cur = M.parts['body']; M.ball('dark', H, .17, seg=14); M.lathe('armour2', H-Vector((s*.10,0,0)), [(.24,-.10),(.24,.06),(.18,.12)], 10, rot=(0,s*90,0))
            d = (K-H).normalized(); o = d.cross(up).normalized(); q = o.cross(d).normalized(); q = q if q.z > 0 else -q
            M.part('thigh'+n+side, H); foil(M, 'blade', [(H+d*.08+q*.09, H+d*.08-q*.11, .11, o),(H+d*.55+q*.15, H+d*.55-q*.13, .15, o),(K-d*.10+q*.09, K-d*.10-q*.08, .11, o)], .008); ram(M, H-q*.12+d*.12, K-q*.10-d*.12, .032); M.lathe('blade', K-o*.09, [(.02,0),(.08,0),(.095,.02),(.095,.16),(.08,.18),(.02,.18)], 10, rot=[math.degrees(a) for a in o.to_track_quat('Z','Y').to_euler()])
            d = (F-K).normalized(); o = d.cross(Vector((0,1,0))).normalized(); q = o.cross(d).normalized(); L = (F-K).length
            M.part('shin'+n+side, K); foil(M, 'blade', [(K-d*.10+q*.02, K-d*.10-q*.05, .05, o),(K+d*.10+q*.12, K+d*.10-q*.07, .10, o),(K+d*L*.40+q*.085, K+d*L*.40-q*.05, .09, o),(F-d*.42+q*.04, F-d*.42-q*.035, .05, o)], .006); M.tube('steel', [F-d*.50, F-d*.06], .030, 8); hose(M, K+q*.10, F-d*.45+q*.05, .02, .011, n=5); M.ball('dark', F-d*.07, .055, seg=10)
            f = 1 if K.y > 0 else -1
            for a, l in ((-22,.42),(22,.42),(180,.26)): a = math.radians(a); t = Vector((sin(a), cos(a)*f, 0)); c = Vector((F.x, F.y, .07)); x = Vector((t.y,-t.x,0)); foil(M, 'blade', [(c+x*.055+up*.02, c-x*.055+up*.02, .07, up),(c+t*l*.6+x*.05-up*.03, c+t*l*.6-x*.05-up*.03, .05, up),(c+t*l-up*.062, c+t*l+x*.01-up*.062, .008, up)])
        # wings: a solid forward spar, a dark film behind it in a thin frame. Straight edges, square cut tip.
        for k, (y, z) in enumerate(THOPTER_WINGS):
            J = Vector((s*1.10, y, z)); L = THOPTER_SPAN[k]; M.part('wing%d%s' % (k, 'L' if s < 0 else 'R'), J); X = Vector((s,0,0)); Y = Vector((0,1,0))
            E = [(.0,.09,.09),(.05,.10,.10),(.17,.25,.44),(.55,.22,.41),(.90,.13,.26),(1.0,-.06,.17)]   # share of the length, reach forward, reach back
            def edge(t, i): 
                for a, b in zip(E, E[1:]):
                    if t <= b[0]: return a[i]+(b[i]-a[i])*(t-a[0])/(b[0]-a[0])
                return E[-1][i]
            at = lambda t, v, h=0.: J + X*(t*L) + Y*(edge(t, 1)*(1-v)-edge(t, 2)*v) + up*(h+.10*sin(t*pi*.5))   # v 0 leading edge, 1 trailing edge
            T = [0,.05,.17,.36,.55,.73,.90,1.0]; foil(M, 'blade', [(at(t,0), at(t,.42 if t > .06 else 1), .13*(1-t)**.8+.014, up) for t in T]); foil(M, 'blade', [(at(t,-.03), at(t,.06), .030*(1-t)+.012, up) for t in T[2:]])
            M.lathe('blade', J, [(.075,.0),(.075,.24),(.10,.27),(.10,.36),(.06,.40)], 8, rot=(0,s*90,0))
            foil(M, 'blade', [(at(t,.95), at(t,1.02), .026*(1-t)+.010, up) for t in [.10]+T[2:]]); R = [.13+.0775*q for q in range(12)]
            for t in R: M.tube('dark', [at(t,.36,.004), at(min(t+.028,1),.98)], .013*(1-t*.5), 4)
            film(M, [(at(t,.38), at(t,1.0)) for t in [.10]+T[2:]])

@model
def carryall(M):
    # flying crane: broad shouldered lifting body with four ducted engines
    M.box('hull', (0,0,0), (4.2,11,1.7), taper=(.8,.9), bevel=.25); M.box('hull', (0,3.8,.5), (3.0,4.6,1.6), taper=(.7,.65), bevel=.22); M.box('glass', (0,5.7,1.0), (1.9,.6,.5), rot=(-24,0,0), bevel=.05); M.box('hull2', (0,-4.2,1.4), (2.6,3.4,1.4), taper=(.4,.7), shift=(0,-.6), bevel=.12)
    for s in (-1,1):
        M.box('hull', (s*4.4,.2,.75), (5.2,6.8,.55), taper=(.95,.75), rot=(0,s*7,0), bevel=.12)
        for y in (2.2,-2.4): M.lathe('hull2', (s*6.4,y,-.3), [(1.45,0),(1.7,.25),(1.72,1.3),(1.5,1.6),(1.3,1.5),(1.25,.1)], 36); M.lathe('dark', (s*6.4,y,.4), [(1.3,0),(1.3,.1),(.3,.35),(.02,.45)], 36); M.lathe('glow', (s*6.4,y,-.28), [(1.28,0),(1.34,.04),(1.28,.08)], 36)
        for y in (2.8,-2.8): M.tube('dark', [(s*1.6,y,.1),(s*2.6,y,-.9),(s*2.7,y,-2.6),(s*2.2,y,-3.2)], .2, 8)

HIDE = lambda q, n: n*(noise.fractal(q*.9, 1., 2., 4)*.10 + noise.noise(q*.35)*.16)
ROCKY = lambda q, n: n*(noise.fractal(q*1.7, 1., 2.1, 5)*.13)
def armour(M, L, us, n, off, thick, rng, lap=.35, keep=1.):
    """Overlapping horn plates around the body, every ring turned half a plate against the last."""
    for i, (a, b) in enumerate(us):
        for k in range(n):
            if rng.random() > keep: continue
            w = 1/n*(1.02+.12*rng.random()); v = (k+.5*(i % 2))/n + (rng.random()-.5)*.012; lift = thick*(.8+.6*rng.random())
            def P(u, q, a=a, b=b, v=v):   # a scale: broad where it grows, narrow and lifted at the free end
                t = min(max((u-a)/(b-a), 0), 1); q = v+(q-v)*(.30+.70*min(1, t*1.9)**.7); return L(u, q) + _norm(L, u, q)*(off + (1-t)*.16)
            plate(M, 'horn', P, (a, b, v-w/2, v+w/2), 0, lift, thick*.6, 6, 5, None, ROCKY)
def _norm(L, u, v): p = L(u, v); q = Vector((p.x, 0, p.z)); return q.normalized() if q.length > 1e-6 else Vector((0,0,1))
@model
def worm_head(M):
    # faces +Y. Horn plates lie over each other like slates, and the mouth is a beak of four parts that folds open.
    rng = random.Random(9); L = Loft([(-5.6,2.45,2.45,2.45,0,2),(-4.2,2.75,2.75,2.75,0,2),(-2.6,2.85,2.85,2.85,0,2),(-1.0,2.72,2.72,2.72,0,2),(.4,2.45,2.45,2.45,0,2),(1.3,2.15,2.15,2.15,0,2)]); skin(M, 'worm', L, 60, 96, warp=lambda q, n: HIDE(q, n) + n*.07*sin(q.y*9))
    armour(M, L, [(.0,1.5),(.75,2.3),(1.5,3.1),(2.3,3.9),(3.1,4.7),(3.9,4.98)], 12, .02, .17, rng); armour(M, L, [(4.45,5.0)], 16, .10, .10, rng)
    T = [(2.0,1.35),(1.85,.4),(1.55,-.9),(1.05,-2.4),(.5,-3.8),(.02,-4.6)]; M.lathe('wormin', (0,0,0), T, 72, rot=(-90,0,0), lobes=16, depth=.04, wild=.12, grain=2)
    for r_, (r, y, n) in enumerate([(1.86,.9,26),(1.72,.2,22),(1.55,-.6,18),(1.34,-1.4,14)]):   # hooks that point down the throat
        for i in range(n): t = (i+.5*(r_ % 2))/n*tau; c, q = cos(t), sin(t); M.tube('tooth', [(r*c,y,r*q),((r-.26)*c,y+.06,(r-.26)*q),((r-.40)*c,y-.22,(r-.40)*q),((r-.42)*c,y-.46,(r-.42)*q)], .085, 6, .008)
    for j in range(4):   # beak
        t = j*tau/4+tau/8; c, q = cos(t), sin(t); X, Z, Y = Vector((-q,0,c)), Vector((c,0,q)), Vector((0,1,0)); hinge = Z*2.12+Y*1.15; M.part('jaw%d' % j, hinge)
        def P(u, v, X=X, Z=Z, Y=Y):   # u 0..1 along the beak, v -1..1 across
            u = min(max(u, 0.), .9995); w = (1-u**5)**.5; a = v*w*tau/8*1.03; r = 2.20*(1-u**2.3)**.55+.02; return (X*sin(a)+Z*cos(a))*r + Y*(1.10+u*2.55)
        plate(M, 'horn', P, (0, .985, -1, 1), .0, .14, .05, 14, 12, Z, ROCKY); plate(M, 'wormin', P, (.0, .97, -.97, .97), .02, .05, .02, 12, 10, -Z)
        for k, (a, b) in enumerate(((.02,.42),(.30,.68),(.58,.90))): [plate(M, 'horn', P, (a, b, v-.36+.05*k, v+.36-.05*k), .13+.05*k, .13, .06, 6, 5, Z, ROCKY) for v in ((-.5,.5) if k == 0 else (0,))]
        for side in (-1, 1):
            for k in range(9): u = .08+k*.098; p = P(u, side*.93); d = (X*-side*.55-Z*.75).normalized(); l = .34*(1-.45*u); M.tube('tooth', [p-Z*.02, p+d*l*.6, p+d*l+Y*.10], .062*(1-.4*u), 6, .008)
        for k in range(5): u = .15+k*.15; [M.ball('wormin', P(u, v)-Z*.10, .10, (1,1.6,1), 8) for v in (-.3,.3)]
@model
def worm_seg(M):
    # one body ring, 3.4 m long, front +Y. Slates of horn over folded hide
    rng = random.Random(4); L = Loft([(-1.95,2.70,2.70,2.70,0,2),(-1.2,2.88,2.88,2.88,0,2),(0,2.94,2.94,2.94,0,2),(1.2,2.86,2.86,2.86,0,2),(1.9,2.62,2.62,2.62,0,2)]); skin(M, 'worm', L, 24, 72, warp=lambda q, n: HIDE(q, n)*.6 + n*.07*sin(q.y*8))
    armour(M, L, [(.05,2.0),(1.05,3.0),(2.0,3.95)], 12, .04, .17, rng)

@model
def shield(M): M.ball('glowblue', (0,0,0), 1, seg=24)
@model
def item(M): M.box('white', (0,0,0), (.62,.62,.42), taper=(.9,.9), bevel=.05); M.box('dark', (0,0,.12), (.65,.65,.05), bevel=.01)
@model
def pile(M): M.lathe('spice', (0,0,0), [(.36,0),(.30,.10),(.17,.24),(.05,.32),(.01,.33)], 14, lobes=3, depth=.07)
@model
def ingot(M): M.box('white', (0,-.16,0), (.7,.26,.16), taper=(.85,.7), bevel=.03); M.box('white', (0,.16,0), (.7,.26,.16), taper=(.85,.7), bevel=.03); M.box('white', (0,0,.16), (.7,.26,.16), taper=(.85,.7), bevel=.03)
@model
def can(M): [M.lathe('white', (x,y,0), [(.15,0),(.17,.03),(.17,.42),(.15,.46),(.05,.47)], 16) for x,y in ((-.18,-.18),(.18,-.18),(-.18,.18),(.18,.18))]
@model
def veins(M):
    for i in range(26):
        a = R.random()*tau; r = 6.3*math.sqrt(R.random()); h = .3+R.random()*.9; M.box('white' if i%3 else 'rock', (r*cos(a),r*sin(a),-.3), (.5+R.random(),.4+R.random()*.7,h), taper=(.3,.4), rot=(R.uniform(-25,25),R.uniform(-25,25),R.random()*180), bevel=.05)
def boulder(M, seed, sx, sy, sz):
    import bmesh; from mathutils import noise, Vector
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    for v in bm.verts:
        n = noise.fractal(v.co*1.3+Vector((seed*7,0,0)), 1.0, 2.0, 4); q = v.co*(1+.32*n); q.z = round(q.z*4)/4*.45+q.z*.55; v.co = Vector((q.x*sx, q.y*sy, max(q.z,-.35)*sz))
    M._add(bm, 'rock', (0,0,0), (0,0,0), 0)
@model
def rock1(M): boulder(M, 1, 2.4, 1.7, 1.8)
@model
def rock2(M): boulder(M, 2, 1.3, 1.6, 1.0)
@model
def rock3(M): boulder(M, 3, 3.4, 2.2, 4.2)
# ---- small things that lie about in the desert, set out by NativeTerrain.scatter. Thousands of them: few triangles
@model
def stones(M):
    import bmesh; from mathutils import noise, Vector
    M.fine = 9
    for i in range(8):
        a = R.random()*tau; r = (0 if i == 0 else .35+.95*R.random()); k = .30 if i == 0 else .07+.13*R.random()**2; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3 if i == 0 else 2, radius=1)
        for v in bm.verts: q = v.co*(1+.42*noise.noise(v.co*1.1+Vector((i*7.3,0,0)))); v.co = Vector((q.x*k*1.35, q.y*k, max(q.z, -.3)*k*.72))
        M._add(bm, 'rock', (r*cos(a), r*sin(a), k*.05), (0,0,R.random()*360), 0)
@model
def scrub(M):
    M.fine = 9
    for i in range(15):   # dead, brushed over by the wind
        a = i*2.39996; t = .35+.75*R.random(); h = .35+.55*R.random(); x, y = cos(a)*.03, sin(a)*.03; p = [(x,y,-.1)]
        for j in (1,2,3): u = j/3; p.append((cos(a)*t*u**1.3*.62+R.uniform(-.05,.05)+.16*u*u, sin(a)*t*u**1.3*.62+R.uniform(-.05,.05), h*u-.18*u**3*t))
        M.tube('leather', p, .013, 3, .004)
        for j in (2,3):
            q = p[j]; b = a+R.uniform(-1.3,1.3); l = .14+.16*R.random(); M.tube('leather', [p[j-1], ((p[j-1][0]+q[0])/2+cos(b)*l*.5, (p[j-1][1]+q[1])/2+sin(b)*l*.5, (p[j-1][2]+q[2])/2+l*.45), ((p[j-1][0]+q[0])/2+cos(b)*l, (p[j-1][1]+q[1])/2+sin(b)*l, (p[j-1][2]+q[2])/2+l*.6)], .006, 3, .002)
@model
def ribs(M):
    # something large died here long ago. Its back lies in the sand
    import bmesh; from mathutils import Vector
    M.fine = 9
    for i in range(9):
        y = -3.4+i*.85; k = sin(pi*(i+1.3)/11)**.7; w, h = 1.35*k, 2.5*k
        for s in (-1,1):
            if (i, s) in ((2,1),(6,-1)): continue
            f = .55 if (i, s) in ((4,1),(7,1)) else 1.; pts = [(s*w*sin(t*2.35)*1.05, y+.25*t+.05*sin(i*3+s), -.35+h*(1-cos(t*2.35))*.60) for t in [f*j/13 for j in range(14)]]
            bm = bmesh.new(); rings = []
            for j, p in enumerate(pts):   # flat like a rib, not round like a pipe
                d = (Vector(pts[min(j+1,13)])-Vector(pts[max(j-1,0)])).normalized(); u = Vector((0,1,0)).cross(d).normalized(); v = d.cross(u); r = (.13*k+.03)*(1-(j/13)**2*(.75 if f == 1 else .1)); rings.append([bm.verts.new(Vector(p)+u*cos(a*tau/8)*r*.55+v*sin(a*tau/8)*r) for a in range(8)])
            for a, b in zip(rings, rings[1:]):
                for j in range(8): bm.faces.new((a[j], a[(j+1)%8], b[(j+1)%8], b[j]))
            bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'tooth', (0,0,0), (0,0,0), 0)
@model
def duck(M):
    M.box('concrete2', (0,0,-.5), (1.4,1.4,1.4), taper=(.8,.8), bevel=.05); M.ball('duck', (0,-.05,1.2), .38, (.85,1.15,.8)); M.ball('duck', (0,.22,1.68), .25); M.ball('glow', (0,.47,1.65), .10, (1.1,1.2,.45), 12); [M.ball('dark', (s*.10,.42,1.75), .03, seg=8) for s in (-1,1)]; M.lathe('gold', (0,.2,1.9), [(.12,0),(.13,.05),(.15,.16),(.11,.10),(.11,0)], 10, lobes=5, depth=.12)
@model
def pyramid(M):
    for i in range(13): w = 2.6-i*.2; M.box('brick', (0,0,i*.125-.1), (w,w,.125), bevel=.012)
@model
def box(M): M.box('concrete2', (0,0,-.4), (.9,.9,1.2), taper=(.85,.85), bevel=.04); M.box('dark', (0,0,.85), (.5,.5,.45), bevel=.02); M.box('glow', (0,.255,.95), (.24,.01,.22), bevel=0); M.box('gold', (0,0,1.29), (.52,.52,.03), bevel=.005)
@model
def monkey(M):
    import bpy, bmesh
    M.box('concrete2', (0,0,-.5), (2.2,2.2,1.3), taper=(.85,.85), bevel=.06); bm = bmesh.new(); bmesh.ops.create_monkey(bm); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, smooth=1.0, use_grid_fill=True); M._add(bm, 'gold', (0,0,1.75), (0,0,180), 0)
    for a in range(5): M.cyl('white', (1.5*cos(a*1.2),1.5*sin(a*1.2),0), .06, .3+.1*a, seg=8)

# ---------------------------------------------------------------- the base: pieces of 2 m, walls 4 m high, centred on their edge
def _holes(M, y, zs, xs=(-.45,.45), s=1):
    for z in zs:
        for x in xs: M.cyl('dark', (x, y, z), .035, .03, seg=8, rot=(-90*s,0,0), bevel=0)
def _cast(M, x0, x1, z0, z1, t=.36, rng=None):
    """One lift of poured concrete, both faces cut into slabs that never quite line up."""
    rng = rng or R; w = x1-x0; h = z1-z0; bat = lambda z: t/2 + (4-z)*.028
    for s in (-1, 1):
        q = Quad((x0,s*bat(z0),z0),(x1,s*bat(z0),z0),(x1,s*bat(z1),z1),(x0,s*bat(z1),z1)); c = .42+.16*rng.random()
        plates(M, 'concrete', q, [0, c, 1], [0, 1], .008, 0, .035+.02*rng.random(), .014, out=Vector((0,s,0)), jitter=.018, rng=rng)
    bm = bmesh_box(x0, x1, bat(z0), bat(z1), z0, z1); M._add(bm, 'concrete2', (0,0,0), (0,0,0), 0)
def bmesh_box(x0, x1, a, b, z0, z1):
    import bmesh; bm = bmesh.new(); v = [bm.verts.new(p) for p in ((x0,-a,z0),(x1,-a,z0),(x1,a,z0),(x0,a,z0),(x0,-b,z1),(x1,-b,z1),(x1,b,z1),(x0,b,z1))]
    for f in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([v[i] for i in f])
    return bm
def bmesh_wedge(x0, x1, y0, y1, w0, w1, z0, z1):
    """A block whose front runs from y0 below to y1 above, its back from w0 to w1."""
    import bmesh; bm = bmesh.new(); v = [bm.verts.new(p) for p in ((x0,y0,z0),(x1,y0,z0),(x1,w0,z0),(x0,w0,z0),(x0,y1,z1),(x1,y1,z1),(x1,w1,z1),(x0,w1,z1))]
    for f in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([v[i] for i in f])
    return bm
def _frame(M):
    """What every wall shares: posts that hide the joints, a footing of field stone, a dark coping."""
    for x, w in ((-1,.66),(1,.62)): M.box('concrete', (x,0,-.35), (w,w,4.36), taper=(.80,.80), bevel=.035); M.box('concrete', (x,0,1.32), (w*.99,w*.99,.09), bevel=.02); M.box('hull2', (x,0,3.62), (w*.90,w*.90,.10), bevel=.015)
    rr = random.Random(11)
    for s in (-1, 1):
        for i in range(4): M.box('rock', (-.62+i*.41,s*.27,-.3), (.40*rr.uniform(.85,1.05),.24,.46+.2*rr.random()), taper=(.86,.7), rot=(0,0,rr.uniform(-7,7)), bevel=.05)
@model
def panel(M):
    M.fine = .5; _frame(M); rr = random.Random(5)
    for a, b in ((0,1.36),(1.36,2.74),(2.74,4.0)): _cast(M, -.75, .75, a, b, rng=rr)
    for s in (-1, 1): _holes(M, s*.25, (1.0,1.75), s=s); _holes(M, s*.215, (2.35,3.1), s=s)
    M.box('dark', (0,.27,3.28), (.62,.05,.20), bevel=.01); vent(M, (0,.30,3.28), .58, .20, 3)
@model
def window(M):
    M.fine = .5; _frame(M); rr = random.Random(8); _cast(M, -.75, .75, 0, 1.36, rng=rr); _cast(M, -.75, .75, 2.74, 4.0, rng=rr)
    for a, b in ((-.75,-.42),(-.10,.10),(.42,.75)): _cast(M, a, b, 1.36, 2.74, rng=rr)
    for x in (-.26,.26): M.box('dark', (x,0,1.36), (.32,.06,1.38), bevel=0); M.box('glow', (x,-.03,1.42), (.24,.02,1.22), bevel=0); [M.box('copper', (x,s*.20,1.36), (.34,.10,.07), bevel=.015) for s in (-1,1)]
    for s in (-1, 1): M.box('concrete2', (0,s*.30,2.72), (1.5,.36,.16), taper=(1,.7), bevel=.03); _holes(M, s*.25, (.95,), s=s)
@model
def door(M):
    M.fine = .5; _frame(M); rr = random.Random(9); _cast(M, -.75, .75, 2.78, 4.0, rng=rr)
    for s in (-1, 1):
        M.box('concrete2', (s*.79,0,0), (.16,.60,2.62), taper=(.8,.86), bevel=.02); M.box('concrete2', (0,s*.34,2.56), (1.72,.42,.26), taper=(.96,.7), bevel=.035); M.box('copper', (0,s*.50,2.60), (1.2,.05,.07), bevel=.01); M.box('glow', (0,s*.47,2.50), (.30,.08,.05), bevel=0)
    M.box('rock', (0,0,-.3), (1.5,.7,.335), bevel=.03)
    M.box('hull', (-.66,.05,.04), (.10,.52,2.5), bevel=.02); [M.cyl('steel', (-.60,-.12,z), .03, .34, seg=8, rot=(-90,0,0)) for z in (.9,1.5)]   # the leaf, slid into its pocket
@model
def floor(M):
    M.fine = .55; rr = random.Random(3); M.box('concrete2', (0,0,-1.0), (2.0,2.0,.955), bevel=0)
    for i in range(2):
        for j in range(3):
            w = 1.0; d = 2/3; M.box('rock' if rr.random() < .2 else 'concrete', (-.5+i, -1+d*(j+.5), -.09), (w-.022, d-.022, .088+.002*rr.random()), bevel=.014)
@model
def roof(M):
    M.fine = .55; M.box('concrete2', (0,0,.03), (2.0,2.0,.19), bevel=0)
    for i in range(2):
        for j in range(2): M.box('concrete', (-.5+i,-.5+j,.20), (.975,.975,.05), bevel=.014)
    for i in (-1,0,1): M.box('hull2', (i*.66,0,-.16), (.16,2.0,.20), taper=(1.2,1), bevel=.02)
    M.box('hull2', (0,0,-.05), (2.0,.12,.10), bevel=.015)
@model
def crest(M):
    # stands on the outer wall of a roofed room, facing -y: a heavy parapet that leans in
    M.fine = .5; rr = random.Random(21)
    for a, b, h in ((-1,-.36,.98),(-.36,.36,.70),(.36,1,.98)):
        w = b-a; q = Quad((a,-.46,0),(b,-.46,0),(b,-.24,h),(a,-.24,h)); M._add(bmesh_wedge(a, b, -.42, -.20, .20, .10, 0, h), 'concrete2', (0,0,4.0), (0,0,0), 0)
        plates(M, 'concrete', lambda u, v, q=q: q(u, v)+Vector((0,0,4.0)), [0,1], [0,.52,1], .012, 0, .05, .016, out=Vector((0,-1,0)), jitter=.012, rng=rr)
        M.box('concrete', ((a+b)/2,-.05,4.0+h), (w-.015,.52,.12), bevel=.025)
    M.box('hull2', (0,-.46,3.94), (2.0,.12,.12), bevel=.02); M.box('dark', (0,-.42,4.30), (.34,.10,.09), bevel=.01)
    for x in (-.68,.68): M.box('concrete2', (x,-.52,3.62), (.24,.30,.40), taper=(1,1.5), bevel=.03)
@model
def talus(M):
    # the splayed foot of the same wall
    M.fine = .5; rr = random.Random(22)
    for k, (x, w) in enumerate(((-.67,.62),(0,.64),(.68,.60))): M._add(bmesh_wedge(x-w/2, x+w/2, -.58-.03*rr.random(), -.30, 0, 0, -.35, .82+.16*rr.random()), 'concrete' if k != 1 else 'concrete2', (0,0,0), (0,0,0), .02)
@model
def bastion(M):
    # a tapering buttress, leaning into the corner it holds. -y -x is outside
    M.fine = .5; rr = random.Random(33); H = 5.35; at = lambda z: (1.02-.46*z/H)
    for z0, z1 in ((-.4,1.25),(1.25,2.55),(2.55,3.8),(3.8,H)):
        a, b = at(z0), at(z1); M._add(bmesh_box(-a+.05, a-.05, a-.05, b-.05, z0, z1), 'concrete2', (0,0,0), (0,0,0), 0)
        for k in range(4):
            r = Matrix.Rotation(k*pi/2, 3, 'Z'); q = Quad((-a,-a,z0+.012),(a,-a,z0+.012),(b,-b,z1-.012),(-b,-b,z1-.012)); c = .36+.28*rr.random()
            plates(M, 'concrete', lambda u, v, q=q, r=r: r @ q(u, v), [0,c,1], [0,1], .012, -.05, .06+.02*rr.random(), .02, out=r @ Vector((0,-1,0)), jitter=.02, rng=rr)
    M.box('hull2', (0,0,3.66), (1.50,1.50,.13), bevel=.02); M.box('concrete', (0,0,H-.02), (1.36,1.36,.20), taper=(.94,.94), bevel=.04); M.box('concrete2', (0,0,H+.18), (.92,.92,.34), taper=(.72,.72), bevel=.04)
    for k in range(4): r = k*90; c, s = cos(r*pi/180), sin(r*pi/180); M.box('dark', (.70*s,-.70*c,4.18), (.16,.12,.72), rot=(0,0,r), bevel=.01); M.box('glow', (.685*s,-.685*c,4.26), (.05,.12,.56), rot=(0,0,r), bevel=0)
    for i in range(9): a = i/9*tau; M.box('rock', (1.02*cos(a),1.02*sin(a),-.3), (.42*rr.uniform(.8,1.1),.40,.40+.28*rr.random()), taper=(.8,.7), rot=(0,0,a*57.3+rr.uniform(-12,12)), bevel=.05)
@model
def bed(M):
    M.box('hull', (0,0,.12), (1.0,1.94,.16), bevel=.03); [M.box('hull2', (x,y,0), (.08,.08,.3), bevel=.01) for x in (-.44,.44) for y in (-.86,.86)]
    M.box('sail', (0,-.05,.26), (.92,1.7,.14), bevel=.06, taper=(.96,.98)); M.box('cloth', (0,.22,.36), (.98,1.1,.09), bevel=.04); M.box('cloth', (0,-.72,.38), (.62,.34,.13), bevel=.055); M.box('hull', (0,-.99,.1), (1.0,.06,.62), bevel=.02)
    M.box('dark', (.72,-.66,0), (.34,.40,.46), bevel=.03); M.ball('glow', (.72,-.66,.55), .07); M.cyl('copper', (.72,-.66,.45), .09, .03, seg=14)
@model
def rack(M):
    # sealed canisters with clamped lids, tied grain sacks that sag, latched crates, a coil and a folded blanket
    rr = random.Random(11); [M.box('hull2', (x,y,0), (.06,.06,2.3), bevel=.01) for x in (-.88,.88) for y in (-.42,.42)]
    for z in (.12,.82,1.52,2.2): M.box('hull', (0,0,z), (1.84,.92,.035), bevel=.008); [M.box('hull2', (0,y,z-.05), (1.76,.03,.07), bevel=.006) for y in (-.43,.43)]
    for y in (-.42,.42): M.box('hull2', (0,y,1.15), (1.9,.012,.05), rot=(0,50 if y < 0 else -50,0), bevel=0) if y < 0 else None
    def can(x, y, z, r, h, m):
        M.lathe(m, (x,y,z), [(0,0),(r*.94,0),(r,.02),(r,h*.30),(r*1.035,h*.32),(r*1.035,h*.37),(r,h*.39),(r,h*.74),(r*.90,h*.84),(r*.90,h*.87)], seg=18)
        M.lathe('steel', (x,y,z+h*.87), [(r*.95,0),(r*.97,.012),(r*.97,.04),(r*.80,.055),(r*.3,.06),(0,.06)], seg=18); M.box('dark', (x+r*.95,y,z+h*.76), (.03,.05,.12), bevel=.006)
    def sack(x, y, z, r, h):
        q = rr.uniform(0,360); M.lathe('cloth', (x,y,z), [(0,0),(r*.80,.0),(r*1.03,h*.13),(r*1.05,h*.32),(r*.93,h*.55),(r*.62,h*.74),(r*.26,h*.84),(r*.17,h*.87),(r*.24,h*.93),(r*.36,h),(r*.2,h*.985),(0,h*.95)], seg=26, rot=(rr.uniform(-5,5),rr.uniform(-5,5),q), lobes=9, depth=.035, wild=.02, grain=6.)
        M.lathe('belt', (x,y,z+h*.855), [(r*.20,-.012),(r*.23,0),(r*.20,.014)], seg=12)
    def box(x, z, w, h):
        M.box('hull2' if rr.random() < .6 else 'rust', (x,.0,z), (w,.62,h), bevel=.012, taper=(.985,.985)); M.box('hull', (x,0,z+h-.05), (w+.02,.64,.05), bevel=.01)
        for y in (-.315,.315): M.box('dark', (x,y,z+h*.62), (.05,.03,.10), bevel=.006); [M.box('steel', (x+k*(w*.5-.03),y,z+.0), (.035,.012,h), bevel=0) for k in (-1,1)]
    can(-.66,.20,.155,.15,.46,'copper'); can(-.64,-.20,.155,.16,.40,'hull2'); sack(-.22,.10,.155,.23,.50); sack(.10,-.18,.155,.19,.42); box(.54,.155,.56,.34)
    box(-.55,.855,.54,.38); can(-.08,.18,.855,.13,.44,'copper'); can(-.10,-.16,.855,.13,.38,'copper'); sack(.30,.06,.855,.22,.46); can(.68,.18,.855,.12,.50,'hull2'); can(.68,-.16,.855,.13,.34,'rust')
    sack(-.60,.02,1.555,.24,.48); sack(-.16,.14,1.555,.19,.40); can(.20,.10,1.555,.15,.42,'rust')
    for i in range(3): M.box('sail' if i % 2 else 'cloth2', (.62,0,1.555+i*.075), (.46-.02*i,.60-.03*i,.07), bevel=.032)
@model
def mast(M):
    plinth(M, 1.9, .28); M.box('concrete', (0,0,.2), (1.1,1.1,.9), taper=(.72,.72), bevel=.05); M.box('dark', (0,.44,.5), (.5,.14,.34), bevel=.02); M.box('glow', (0,.52,.6), (.34,.02,.10), bevel=0)
    legs = [(cos(a)*.42, sin(a)*.42) for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)]
    for i, (x, y) in enumerate(legs):
        M.tube('hull2', [(x,y,.9),(x*.30,y*.30,6.4)], .045, 8)
        for j in range(6): t, u = j/6, (j+1)/6; q = legs[(i+1) % 4]; k = lambda f: 1-.7*f; M.tube('steel', [(x*k(t),y*k(t),.9+5.5*t),(q[0]*k(u),q[1]*k(u),.9+5.5*u)], .016, 5)
    M.lathe('copper', (0,.34,5.0), [(.05,0),(.34,.07),(.55,.20),(.60,.26),(.55,.24),(.30,.10),(0,.05)], 24, rot=(-62,0,0)); M.tube('steel', [(0,.34,5.0),(0,.78,5.24)], .02, 6)
    M.tube('hull2', [(0,0,6.2),(0,0,7.3)], .022, 6); M.ball('glow', (0,0,7.3), .07); [M.box('steel', (0,0,6.5+i*.22), (.9-i*.2,.03,.03), bevel=0) for i in range(3)]
    M.poly('cloth', [(0,0),(1.25,-.14),(1.1,-.42),(1.3,-.70),(0,-.62)], .015, (.05,0,6.1), (90,0,0), bevel=0)
@model
def rubble(M):
    # what is left of a cast wall: a low heap of grit, slabs snapped along ragged edges, shards sunk in it, thin torn rods
    import bmesh; from mathutils import noise as N; rr = random.Random(5); M.fine = .5
    bm = bmesh.new(); n = 26; R = []; hgt = lambda x, y: max(0, 1-(x*x+y*y)/1.02)**1.4*.34*(1+.7*N.noise(Vector((x*2.3,y*2.3,1)))) + .05*N.noise(Vector((x*9,y*9,4)))*max(0, 1-(x*x+y*y))
    for i in range(1, 9): q = i/8*1.02; R.append([bm.verts.new((q*math.cos(j/n*tau)*(1+.12*N.noise(Vector((j*.9,i*.2,2)))), q*math.sin(j/n*tau)*(1+.12*N.noise(Vector((j*.9,i*.2,7)))), 0)) for j in range(n)])
    top = bm.verts.new((0,0,0)); [bm.faces.new((top,R[0][j],R[0][(j+1)%n])) for j in range(n)]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[j],b[j],b[(j+1)%n],a[(j+1)%n])) for j in range(n)]
    for v in bm.verts: v.co.z = hgt(v.co.x, v.co.y)-.03
    M._add(bm, 'concrete2', (0,0,0), (0,0,0), 0)
    def slab(x, y, r, th, rot, m='concrete'):
        k = rr.randint(6,9); M.poly(m, [(r*rr.uniform(.62,1.08)*math.cos((i+rr.uniform(-.25,.25))/k*tau), r*rr.uniform(.5,.95)*math.sin((i+rr.uniform(-.25,.25))/k*tau)) for i in range(k)], th, (x,y,hgt(x,y)-th*.35+rr.uniform(0,.05)), rot, bevel=.012)
    slab(-.18,.10,.52,.15,(24,-10,20)); slab(.42,-.22,.40,.14,(-18,22,75)); slab(-.42,-.46,.34,.13,(12,30,140), 'concrete2'); slab(.20,.52,.30,.12,(-34,8,200))
    for i in range(30):
        a = rr.uniform(0,tau); q = rr.uniform(.15,1.05); x, y = q*math.cos(a), q*math.sin(a); slab(x, y, rr.uniform(.05,.17)*(1.2-q*.5), rr.uniform(.04,.10), (rr.uniform(-50,50),rr.uniform(-50,50),rr.uniform(0,360)), rr.choice(['concrete','concrete2','concrete2']))
    for x, y, a, h in ((-.30,.22,.6,.42),(-.12,.30,1.1,.34),(.02,.26,1.5,.46),(.55,-.10,-.5,.30),(.62,-.24,-.2,.24)):
        z = hgt(x,y); M.tube('rust', [(x,y,z-.1),(x+.03*math.cos(a),y+.03*math.sin(a),z+h*.5),(x+.12*math.cos(a),y+.12*math.sin(a),z+h*.85),(x+.27*math.cos(a),y+.27*math.sin(a),z+h*.92)], .011, 6)
@model
def shack(M):
    """Field stone, the bent shell of a dead crawler for a roof, canvas for shade, a barrel for dew."""
    from mathutils import noise as N; rr = random.Random(4); M.fine = .42
    M.box('rock', (0,-.5,-.6), (5.2,4.4,.64), taper=(.97,.97), bevel=.06)
    def course(x0, y0, x1, y1, h, t=.62):
        L = math.hypot(x1-x0, y1-y0); a = math.degrees(math.atan2(y1-y0, x1-x0)); z = 0; row = 0
        M.box('concrete', ((x0+x1)/2,(y0+y1)/2,-.1), (L,t*.80,h+.06), rot=(0,0,a), taper=(.99,.86), bevel=.05)   # mud core, the stones stand a little proud of it
        while z < h-.05:
            c = min(rr.uniform(.20,.36), h-z+.04); x = -.16 if row % 2 else -.04
            while x < L-.10:
                w = min(rr.uniform(.26,.66), L-x+.12); k = (x+w/2)/L; q = rr.uniform(-.02,.02); lean = 1-.10*z/h
                M.box('concrete2', (x0+(x1-x0)*k+q,y0+(y1-y0)*k+q,z), (w*.95,t*lean*rr.uniform(.93,1.10),c*.94), taper=(rr.uniform(.86,.97),rr.uniform(.86,.97)), rot=(rr.uniform(-3,3),rr.uniform(-3,3),a+rr.uniform(-3,3)), bevel=min(.055,c*.24)); x += w
            z += c; row += 1
    course(-2.2,-2.35, 2.2,-2.35, 1.9); course(-2.2,-2.2,-2.2,1.2, 1.7); course(2.2,-2.2,2.2,1.2, 1.7); course(-2.2,1.25,-.75,1.25, 1.9); course(.75,1.25,2.2,1.25, 1.9)
    L = Loft([(-2.9,2.45,1.05,.25,1.75,2.6),(-1.6,2.62,1.22,.25,1.72,2.6),(0,2.66,1.26,.25,1.72,2.6),(1.75,2.52,1.12,.25,1.78,2.6)]); wob = lambda q, n: n*.05*N.noise(q*1.3)
    skin(M, 'dark', L, 10, 26, warp=wob)
    # sheets of every wreck around, in courses like tiles: each row laps over the one below
    us = [0,.34,.72,1.08,1.46,1.84,2.22,2.60,3.0]; vs = [v/26 for v in range(14)]; pick = [[rr.choice(['rust','rust','hull2','concrete2','hull2','rust','stone']) for _ in range(13)] for _ in range(8)]
    for m in ('rust','hull2','concrete2','stone'): plates(M, m, L, us, vs, .012, .012, .028, .008, 2, 1, jitter=.045, warp=lambda q, n: n*.05*N.noise(q*1.3) + n*.022*N.noise(q*5.1), rng=rr, stagger=.45, skip=lambda i, j: pick[i][j] != m)
    for u, v, w, h, m in ((.5,.16,.42,.09,'hull2'),(1.62,.24,.5,.11,'rust'),(2.3,.10,.36,.08,'hull2'),(1.1,.36,.44,.09,'rust'),(2.5,.33,.3,.08,'rust')):   # patches, bolted over the leaks
        plate(M, m, L, (u-w/2,u+w/2,v-h/2,v+h/2), .085, .03, .01, 3, 2, warp=wob)
        for a in (-.43,.43):
            for b in (-.40,.40): M.ball('steel', L(u+w*a, v+h*b)*1 + _n(L, u+w*a, v+h*b)*.12, .028, seg=6)
    for u in (.02,.95,2.0,2.98): M.tube('dark', [L(u, v/28) + _n(L, u, v/28)*.10 for v in range(0,15)], .055, 7)
    # both ends: planks and scrap up to the curve of the roof, a dark slit with louvres, a sill
    for u, y, f in ((0,-2.93,-1),(3,1.78,1)):
        ring = [L(u, q/240) for q in range(240)]; X = max(q.x for q in ring); lo = min(q.z for q in ring)
        def top(x, r=ring): return max((q.z for q in r if abs(q.x-x) < .06), default=lo+.05)
        x = -X+.03; n = 0
        while x < X-.10:
            w = min(rr.uniform(.20,.46), X-.03-x); a, b = x+.008, x+w-.008; vent = abs((a+b)/2) < .62; d = rr.uniform(.02,.07); z1, z2 = top(a)-.03, top(b)-.03; foot = lo+rr.uniform(-.10,.03)
            for z0, h1, h2 in (((foot, lo+.32, lo+.32),(lo+.66, z1, z2)) if vent else ((foot, z1, z2),)):
                if min(h1, h2) > z0+.05: M.poly(rr.choice(['hull2','rust','hull','hull2','concrete2']), [(a,z0),(b,z0),(b,h2),(a,h1)], .05, (0,y+f*d,0), (90,0,rr.uniform(-.4,.4)), bevel=.008); [M.ball('steel', ((a+b)/2, y+f*(d+.03), z), .022, seg=6) for z in (z0+.07, min(h1, h2)-.07)]
            x += w; n += 1
        for z in range(4): M.box('hull2', (0,y+f*.05,lo+.345+z*.078), (1.30,.10,.016), rot=(f*32,0,0), bevel=.004)
        M.box('hull2', (0,y+f*.08,lo+.27), (1.46,.14,.06), bevel=.015); M.box('hull2', (0,y+f*.08,lo+.67), (1.46,.12,.06), bevel=.015); M.box('dark', (0,y+f*.09,lo-.10), (X*1.9,.13,.13), bevel=.02)
    # what the wind may not have: sandbags along the eaves, stones on the ropes
    for u, v, r in ((.30,.13,4),(.50,.125,-7),(.71,.135,3),(2.70,.13,-4),(2.88,.14,6),(.62,.385,5),(.84,.375,-5),(1.95,.38,3),(2.16,.37,-6)):
        n = _n(L, u, v); at = L(u, v) + n*.10; M.box('sail', at, (.31,.50,.17), taper=(.80,.86), rot=(0,math.degrees(math.atan2(n.x, n.z)),r), bevel=.065)
    for u in (.55,1.45,2.42):
        M.tube('leather', [L(u, v/28) + _n(L, u, v/28)*.115 for v in range(-1,16)], .016, 5)
        for v in (.13,.37): at = L(u, v) + _n(L, u, v)*.16; M.ball('concrete2', at, .11, (1.2,.9,.7), 7, (rr.uniform(0,40),rr.uniform(0,40),0))
    M.box('dark', (0,1.0,0), (1.5,.12,2.0), bevel=0); M.box('hull2', (0,1.36,1.92), (1.9,.34,.16), bevel=.03); M.poly('cloth', [(-.62,0),(-.02,.04),(-.08,-1.78),(-.5,-1.84),(-.66,-1.7)], .02, (0,1.46,1.92), (90,0,0), bevel=0)
    # the awning, slack between four poles
    import bmesh; bm = bmesh.new(); n = 18; V = {}
    for i in range(n+1):
        for j in range(n+1): u, v = i/n, j/n; x = -2.3+4.6*u; y = 1.3+1.65*v; V[i,j] = bm.verts.new((x, y, 2.42-.42*v-.30*sin(pi*u)*sin(pi*v)-.12*sin(pi*u)*v+.025*sin(u*34+v*3)*v+.03*N.noise(Vector((x*2,y*2,0)))))
    for i in range(n):
        for j in range(n): bm.faces.new((V[i,j],V[i+1,j],V[i+1,j+1],V[i,j+1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.02); M._add(bm, 'sail', (0,0,0), (0,0,0), 0)
    for x in (-2.25,2.25): M.tube('hull2', [(x,2.86,-.3),(x*1.01,2.93,2.12)], .05, 8); M.tube('rubber', [(x,2.92,2.05),(x*1.28,3.0,-.1)], .012, 5)
    M.box('hull2', (1.45,2.2,.74), (1.3,.62,.07), bevel=.02); [M.box('hull2', (1.45+s*.55,2.2,0), (.08,.5,.74), bevel=.01) for s in (-1,1)]; M.box('copper', (1.15,2.2,.81), (.30,.22,.18), rot=(0,0,18), bevel=.03); lamp(M, (1.75,2.15,.95), .10)
    for x, y, z, r in ((-1.75,2.25,0,12),(-1.1,2.4,0,-8),(-1.5,2.3,.52,28)): M.box('hull', (x,y,z), (.62,.52,.52), rot=(0,0,r), bevel=.04); M.box('dark', (x,y,z+.20), (.64,.54,.05), rot=(0,0,r), bevel=.01)
    M.lathe('copper', (-2.72,.2,-.05), [(.34,0),(.38,.08),(.36,.32),(.39,.36),(.36,.40),(.38,.74),(.30,.92),(.10,.97)], 24); M.tube('hull2', [(-2.72,-.05,-.1),(-2.72,-.05,3.3)], .04, 8)
    for i in range(6): a = -.95+i*.38; b = a+.38; M.poly('cloth', [(0,0),(1.25*sin(a),1.25*cos(a)),(1.18*sin((a+b)/2),1.18*cos((a+b)/2)),(1.25*sin(b),1.25*cos(b))], .012, (-2.72,0,2.0), (90,0,0), bevel=0)
    M.tube('hull2', [(1.9,-1.9,2.2),(1.95,-1.95,4.4)], .035, 8); M.ball('glow', (1.95,-1.95,4.42), .06)

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): R.seed(4); M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)))
