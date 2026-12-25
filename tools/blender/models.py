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
def ribbing(M, m, x, y, z, w, n, h, t=.06, step=.25, axis='x'):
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

def flywheel(M, at, r, w=.10, m='hull', spokes=5):
    """A wheel that turns about X, with spokes, a crank pin and one painted mark, so its turning shows."""
    M.lathe(m, at, [(r-.09,-w/2),(r,-w/2),(r,w/2),(r-.09,w/2),(r-.09,-w/2)], 28, rot=(0,90,0)); M.lathe('steel', at, [(.02,-w*.8),(.10,-w*.8),(.10,w*.8),(.02,w*.8)], 14, rot=(0,90,0))
    for i in range(spokes): a = i*tau/spokes; M.tube('hull2', [(at[0],at[1]+.06*cos(a),at[2]+.06*sin(a)),(at[0],at[1]+(r-.05)*cos(a),at[2]+(r-.05)*sin(a))], .035, 6)
    M.cyl('gold', (at[0]+w*.3,at[1]+r*.6,at[2]), .045, .10, rot=(0,90,0), seg=10, bevel=0); M.box('gold', (at[0],at[1]+(r+.004),at[2]-.06), (w*.9,.012,.12), bevel=0)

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
    # the bellows: a flywheel on the right wall, a rod, and a leather box that breathes behind it
    M.box('hull2', (1.70,.62,.3), (.16,.50,1.05), taper=(1,.7), bevel=.02); M.rig(1, (1.84,.62,1.22)); flywheel(M, (1.84,.62,1.22), .50); M.rig(4, (1.84,-.42,1.1)); M.box('hull', (1.72,-.42,1.42), (.34,.62,.12), bevel=.02); M.box('leather', (1.72,-.42,1.02), (.26,.50,.42), bevel=.05); M.tube('steel', [(1.86,-.42,1.48),(1.86,-.42,1.86)], .035, 8); M.rig(); M.box('hull2', (1.70,-.42,.3), (.42,.74,.72), bevel=.03)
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
    [slab(M, 'hull2', -.52+s*.16, .06, [(.05,3.92),(.75,3.92),(.46,4.72),(.34,4.72)], .01) for s in (-1,1)]; M.rig(6, (-.52,.40,4.66)); M.box('hull', (-.52,.40,4.58), (.16,1.75,.20), taper=(1,.86), bevel=.025); M.lathe('steel', (-.52,.40,4.66), [(.02,-.24),(.08,-.24),(.08,.24),(.02,.24)], 12, rot=(0,90,0)); M.ball('hull2', (-.52,1.27,4.64), .16, (.6,1,1), 14); M.box('dark', (-.52,-.44,4.40), (.24,.26,.38), bevel=.03)
    M.rig(4, (-.52,1.27,4.2)); M.tube('steel', [(-.52,1.27,4.02),(-.52,1.27,4.58)], .035, 8); M.rig(); M.lathe('copper', (-.52,1.27,3.55), [(.17,0),(.19,.03),(.19,.52),(.10,.60),(.05,.60)], 16); M.rig(1, (.38,-.44,3.98)); flywheel(M, (.38,-.44,3.98), .42); M.rig(); M.tube('dark', [(-.4,-.44,3.98),(.36,-.44,3.98)], .05, 8)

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
    for i in range(17): z = 1.42+i*.295; y = np_(z, front); M.rig(7, (0,y-.30,z)); M.box('hull2' if i % 4 else 'copper', (0,y-.30,z), (2.22,.62,.045), rot=(-32,0,0), bevel=.012); M.rig()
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
    M.lathe('hull2', (1.62,A[1],A[2]), [(.28,-.06),(.28,.06),(.20,.12),(.02,.12)], 18, rot=(0,90,0)); M.rig(1, (1.76,A[1],A[2])); flywheel(M, (1.76,A[1],A[2]), .56, .12); M.rig(); M.rig(1, (-1.52,A[1],A[2])); [M.box('steel', (-1.52,A[1]+.36*cos(a),A[2]+.36*sin(a)-.0), (.03,.20,.46), rot=(math.degrees(a)-90,0,0), bevel=0) for a in [i*tau/6 for i in range(6)]]; M.lathe('steel', (-1.52,A[1],A[2]), [(.02,-.08),(.13,-.08),(.13,.06),(.02,.06)], 14, rot=(0,90,0)); M.rig()
    pipe(M, 'hull2', [(.85,-.70,2.55),(.85,-1.18,2.75),(.85,-1.18,4.15)], .19, 14); M.lathe('hull2', (.85,-1.18,4.05), [(.22,0),(.28,.05),(.28,.30),(.18,.30),(.17,.05)], 18); M.lathe('steel', (.85,-1.18,4.50), [(.32,0),(.30,.04),(.02,.14)], 18); [M.tube('steel', [(.85+.2*cos(a),-1.18+.2*sin(a),4.3),(.85+.2*cos(a),-1.18+.2*sin(a),4.52)], .014, 5) for a in (0,2.1,4.2)]; M.tube('steel', [(.85,-1.18,3.6),(.2,-.6,2.75)], .025, 6)
    M.lathe('hull', (-.95,-1.45,.95), [(.02,-.62),(.24,-.58),(.32,-.44),(.32,.44),(.24,.58),(.02,.62)], 20, rot=(0,90,0)); [M.box('hull2', (-.95+s*.38,-1.45,.25), (.08,.50,.62), bevel=.01) for s in (-1,1)]; pipe(M, 'copper', [(-.95,-1.45,1.25),(-.95,-1.45,1.55),(-.95,-.95,1.75)], .05, 10)
    M.box('hull', (1.38,1.38,.25), (.52,.42,1.15), taper=(.92,.80), bevel=.03); M.box('dark', (1.38,1.56,.85), (.38,.06,.30), rot=(-8,0,0), bevel=.01); [M.lathe('copper', (1.28+.2*k,1.60,1.02), [(.055,-.02),(.065,.02),(.02,.02)], 12, rot=(-90,0,0)) for k in range(2)]; M.box('glow', (1.38,1.61,.80), (.26,.03,.03), bevel=0); hose(M, (1.38,1.2,1.3), (1.2,.5,1.7), .10, .03)

@model
def reactor(M):
    # a cooling tower of cast staves held by ribs, a burning eye inside, four coolers at its foot
    M.fine = 1.2; rr = random.Random(5); plinth(M, 8, .35); L = [(3.20,0),(2.92,1.2),(2.66,2.5),(2.50,3.9),(2.44,5.1),(2.52,6.1),(2.70,6.75)]; D = Drum((0,0,.35), L); M.lathe('concrete2', (0,0,.35), [(r-.16,z) for r, z in L]+[(2.40,6.75),(2.18,6.2),(2.08,5.0),(2.02,4.0)], 48)
    for k in range(6): plates(M, 'stone', D, [(j+.5*(k % 2))/16 for j in range(17)], [k,k+1], .025, -.16, .16, .02, 2, 1, jitter=.03, rng=rr)
    for i in range(8): a = (i+.5)*tau/8; M.tube('stone', [((r+.05)*cos(a),(r+.05)*sin(a),.3+z) for r, z in L], .17, 6)
    M.lathe('stone', (0,0,7.05), [(2.36,0),(2.92,.0),(2.98,.12),(2.92,.34),(2.42,.34),(2.36,0)], 48); M.lathe('hull2', (0,0,4.1), [(2.52,0),(2.74,.02),(2.74,.16),(2.52,.18)], 48); rail(M, ring((0,0,7.39), 2.68, 32), .8, step=1.1); M.ball('glow', (0,0,5.2), 1.5, (1,1,.5)); M.rig(8, (0,0,6.0)); [M.box('dark', (1.12*cos(a),1.12*sin(a),5.95), (1.95,.42,.05), taper=(1,.9), rot=(16,0,math.degrees(a)), bevel=0) for a in [i*tau/6 for i in range(6)]]; M.lathe('hull2', (0,0,5.88), [(.02,0),(.34,0),(.34,.20),(.18,.34),(.02,.36)], 18); M.rig()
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
    M.box('glowblue', (0,.085,1.30), (.62,.03,.045), rot=(0,0,0), bevel=0); M.box('hull2', (0,-.33,1.50), (.66,.40,.10), taper=(.9,.8), bevel=.02); ribbing(M, 'dark', 0, -.33, 1.59, .30, 6, .03, .03, .09); M.box('hull2', (.0,-.90,.55), (.52,.10,.60), bevel=.02); lamp(M, (.42,.10,1.44), .05)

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
def splitter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05, plain=True); M.box('dark', (0,0,.4), (1.3,1.3,.12), bevel=.03); M.rig(8, (0,0,.5)); M.lathe('steel', (0,0,.5), [(.5,0),(.45,.12),(.01,.16)], 24); [M.box('dark', (.25*cos(a),.25*sin(a),.605), (.34,.05,.03), rot=(0,16,math.degrees(a)), bevel=0) for a in (0,tau/3,-tau/3)]; M.rig(); [M.box('glow', (.75*cos(a),.75*sin(a),.41), (.08,.3,.04), rot=(0,0,math.degrees(a)), bevel=0) for a in (0,pi/2,pi,-pi/2)]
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
    M.box('hull2', (0,-1.6,5.25), (1.15,5.2,.42), taper=(.78,.94), bevel=.05); ribbing(M, 'dark', 0, -1.6, 5.62, .72, 14, .10, .10, .33, 'y')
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
            M.tube('dark', [(s*1.6,y,1.75),(s*2.75,y,1.05)], .34, 14)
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
    # one track unit, drawn four times by scripts/client/ents.gd. The shader runs its plates round and turns its wheels: hl, rr and the wheels are known to tread() there
    M.part('tread', (0,0,.62)); M.rig(9); M.box('hull', (0,0,1.28), (1.22,3.0,.42), taper=(.82,.72), bevel=.06); M.box('hull2', (0,0,.98), (1.02,2.5,.34), bevel=.03); M.rig(); n = 30; hl, rr = 1.45, .56; all_ = 4*hl+tau*rr
    for i in range(n):
        t = i/n*all_; q = 2*hl; a = 0
        if t < q: py, pz = -hl+t, .06
        elif t < q+pi*rr: a = (t-q)/rr; py, pz = hl+rr*sin(a), .06+rr-rr*cos(a)
        elif t < 2*q+pi*rr: a = pi; py, pz = hl-(t-q-pi*rr), .06+2*rr
        else: b = (t-2*q-pi*rr)/rr; a = pi+b; py, pz = -hl-rr*sin(b), .06+rr+rr*cos(b)
        M.box('rubber', (0,py,pz), (.98,.235,.09), rot=(math.degrees(a),0,0), bevel=.012); M.box('dark', (0,py+.045*sin(a),pz-.045*cos(a)), (.86,.05,.05), rot=(math.degrees(a),0,0), bevel=0)
    for k in (-1.45,1.45):   # sprockets with bolts, so one sees them turn
        M.rig(11, (0,k,.62)); M.lathe('dark', (0,k,.62), [(.10,-.30),(.40,-.28),(.445,-.18),(.445,.18),(.40,.28),(.10,.30)], 20, rot=(0,90,0)); [(M.cyl('steel', (s*.27-(.03 if s < 0 else 0),k,.62), .13, .05, rot=(0,90,0), seg=12, bevel=0), M.bolts('steel', (s*.27-(.03 if s < 0 else 0),k,.62), .28, 5, .05, (0,90,0), .05)) for s in (-1,1)]
    for k in (-.77,-.257,.257,.77): M.rig(11, (0,k,.345)); M.lathe('dark', (0,k,.345), [(.06,-.32),(.21,-.30),(.235,-.20),(.235,.20),(.21,.30),(.06,.32)], 16, rot=(0,90,0)); [(M.cyl('steel', (s*.29-(.05 if s < 0 else 0),k,.345), .08, .05, rot=(0,90,0), seg=10, bevel=0), M.bolts('steel', (s*.29-(.05 if s < 0 else 0),k,.345), .14, 3, .035, (0,90,0), .05)) for s in (-1,1)]
    M.rig()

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
def underside(M, y0, y1, half, z, n):
    """What hangs over your head when a giant is carried: ribs, two keel beams, hatches, pipes and work lamps. half, z: width and height of the belly at y."""
    L = (y1-y0)/n
    for k in range(n+1): y = y0+k*L; w = half(y); M.box('hull2', (0,y,z(y)-.12), (2*w,.42,.5), bevel=0, plain=True); [M.box('steel', (s*w*.5,y,z(y)-.40), (w*.7,.22,.10), bevel=0) for s in (-1, 1)]
    for s in (-1, 1):
        M.tube('hull2', [(s*half(y)*.42,y,z(y)-.30) for y in (y0,(y0+y1)*.5,y1)], .34, 6); M.tube('gold', [(s*half(y)*.42+s*.7,y,z(y)-.22) for y in (y0+.4,(y0+y1)*.5,y1-.4)], .13, 6)
        for k in range(n):
            y = y0+(k+.5)*L; w = half(y); x = s*w*.72
            if k % 3 == 1: M.lathe('steel', (x,y,z(y)), [(.05,-.28),(.62,-.28),(.72,-.16),(.95,-.16),(.95,.1)], 14); lamp(M, (s*w*.2,y,z(y)-.25), .20)
            else: M.box('hull2', (x,y,z(y)-.06), (w*.46,L-.55,.22), bevel=0, plain=True)
    for k in range(n):   # floor plates, no two bays alike
        y = y0+(k+.5)*L; w = half(y)*.74; q = (k*5+2) % 7
        if q in (0, 3): [M.box('hull2', (s*w*.25,y,z(y)-.07), (w*.47,L-.55,.24), bevel=0, plain=True) for s in (-1, 1)]
        elif q == 5: M.box('dark', (0,y,z(y)-.10), (w*.9,L-.6,.3), bevel=0, plain=True); [M.box('steel', (0,y+d*(L-.8)/8,z(y)-.27), (w*.84,.14,.10), bevel=0) for d in range(-3, 4)]
        else: M.box('hull2', (0,y,z(y)-.05), (w*.96,L-.55,.24), bevel=0, plain=True); M.box('hull', ((q-3)*w*.10,y,z(y)-.14), (w*.34,L*.42,.20), bevel=0, plain=True)
@model
def behemoth(M):
    # 58 m ore barge as drawn here, 72 m in the game (M.size: TRACKS, GIANTS.half and Lifter.HOLD follow it). A faceted shell shaped like a boat, widest behind the middle, over six wide track units. Two rows of open holds beside a pipe spine, a low tower on the starboard quarter, splayed plough jaws ahead of the drum.
    import bmesh, bpy; from mathutils import Euler; M.fine = 5.25; M.size = 1.25; rng = random.Random(21); V = Vector; add = M._add; M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m, at, rot, bevel, 1, smooth)
    # stations from stern to bow: y, deck half width and height, shoulder, hem, keel height
    T = [(-28.6,5.6,6.7,8.8,5.3,8.6,3.7,3.6),(-23.5,8.8,9.5,12.9,6.7,13.2,3.4,3.2),(-9,9.4,10.2,14.0,7.0,14.4,3.3,3.1),(6,8.7,9.6,13.2,6.6,13.6,3.3,3.1),(16.5,7.6,8.2,11.6,5.9,11.9,3.3,3.2),(23.4,6.6,6.0,9.6,4.7,9.6,3.5,3.4)]
    def patch(s, a, b, part):
        P = lambda q, k: V((s*q[1+2*k],q[0],q[2+2*k])); i, j = part; q = (P(a,i), P(b,i), P(b,j), P(a,j)); return Quad(*(q if s < 0 else q[::-1]))
    def at_y(y, k): return next(a[k]+(b[k]-a[k])*(y-a[0])/(b[0]-a[0]) for a, b in zip(T, T[1:]) if a[0] <= y <= b[0])
    deck = lambda x, y: at_y(y, 2)
    bm = bmesh.new(); R = []
    for y, xd, zd, xs, zs, xh, zh, zk in T: R.append([bm.verts.new(q) for q in ((xd,y,zd),(xs,y,zs),(xh,y,zh),(xh-2.2,y,zk),(-xh+2.2,y,zk),(-xh,y,zh),(-xs,y,zs),(-xd,y,zd))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1) % 8], b[(k+1) % 8], b[k])) for k in range(8)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'dark', (0,0,0), (0,0,0), 0, smooth=False)
    for s in (-1, 1):
        for i, (a, b) in enumerate(zip(T, T[1:])):
            clad(M, patch(s, a, b, (1, 2)), 'armour_c' if i not in (0, 4) else 'armour_a', big=3.6, thick=.14, gap=.08, rng=rng, busy=.26, bolts=False)
            for k, m, r in ((0, 'hull', .20), (1, 'armour_c', .15)): M.tube(m, [(s*a[1+2*k],a[0],a[2+2*k]+.05),(s*b[1+2*k],b[0],b[2+2*k]+.05)], r, 6)
    # the slopes: four courses of armour, each tucked under the one above so that it throws a shadow, over ribs, with a pipe run and tie-downs
    def slab(m, q, n, lift, t):   # q: four corners from the upper edge round, lift: how far each stands off
        bm = bmesh.new(); lo = [bm.verts.new(p+n*l) for p, l in zip(q, lift)]; hi = [bm.verts.new(p+n*(l+t)) for p, l in zip(q, lift)]; bm.faces.new(hi); bm.faces.new(lo); [bm.faces.new((lo[k], lo[(k+1) % 4], hi[(k+1) % 4], hi[k])) for k in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), .03, smooth=False)
    for s in (-1, 1):
        S = lambda y, t: V((s*(at_y(y,1)+(at_y(y,3)-at_y(y,1))*t), y, at_y(y,2)+(at_y(y,4)-at_y(y,2))*t)); nrm = lambda y: ((S(y+.05,.5)-S(y-.05,.5)).cross(S(y,.6)-S(y,.4))*-s).normalized()
        for c in range(4):
            y = -28.0; k = 0
            while y < 22.9:
                L = rng.choice((1.9,2.8,3.4,4.6)); e = min(y+L, 23.3); e = next((q[0] for q in T[1:-1] if y+.4 < q[0] < e), e); m = (y+e)/2; n = nrm(m); z = rng.random(); t0, t1 = c*.25-.02*(c > 0), (c+1)*.25+.035+.03*(rng.random() < .3); g = .05; k += 1
                if z > .07 and e-y > .5:
                    dent = .05 if rng.random() < .15 else 0; slab('armour_b' if z < .20 else ('armour_c' if .20 < z < .235 else 'armour_a'), [S(y+g,t0),S(e-g,t0),S(e-g,min(t1,1.03)),S(y+g,min(t1,1.03))], n, [.05,.05+dent,.36-dent,.36], .13)
                    if z > .80 and e-y > 1.7: [slab('dark', [S(m-.6,t0+.09+q*.028),S(m+.6,t0+.09+q*.028),S(m+.6,t0+.105+q*.028),S(m-.6,t0+.105+q*.028)], n, [.34]*4, .05) for q in range(4)]
                    elif z > .66 and e-y > 1.7: slab('hull2', [S(m-.55,t0+.07),S(m+.55,t0+.07),S(m+.55,t0+.19),S(m-.55,t0+.19)], n, [.24,.24,.36,.36], .09); M.box('steel', S(m,t0+.13)+n*.42, (.34,.10,.10), bevel=0)
                    elif z > .46 and e-y > 1.2:   # what a crew needs: a hatch to crawl through, rungs, a warning plate, a filler cap
                        O = lambda dy, t, o: S(m+dy,t0+t)+n*(.46+o); kind = rng.randrange(4)
                        if kind == 0: slab('armour_b', [S(m-.34,t0+.06),S(m+.34,t0+.06),S(m+.34,t0+.155),S(m-.34,t0+.155)], n, [.20,.20,.33,.33], .10); [M.tube('steel', [O(-.12,.09+q*.035,.0),O(-.12,.09+q*.035,.07),O(.12,.09+q*.035,.07),O(.12,.09+q*.035,.0)], .018, 5) for q in range(2)]
                        elif kind == 1: [M.tube('steel', [O(-.20,.045+q*.034,-.14+q*.02),O(-.20,.045+q*.034,.0+q*.02),O(.20,.045+q*.034,.0+q*.02),O(.20,.045+q*.034,-.14+q*.02)], .02, 5) for q in range(5)]
                        elif kind == 2: slab('gold', [S(m-.26,t0+.09),S(m+.26,t0+.09),S(m+.26,t0+.135),S(m-.26,t0+.135)], n, [.24,.24,.30,.30], .03); slab('dark', [S(m-.20,t0+.10),S(m+.20,t0+.10),S(m+.20,t0+.112),S(m-.20,t0+.112)], n, [.275,.275,.29,.29], .02)
                        else: M.cyl('hull2', O(0,.10,-.12), .20, .16, rot=(0,s*50,0), seg=14, bevel=0); M.cyl('copper', O(0,.10,.0), .09, .08, rot=(0,s*50,0), seg=8, bevel=0)
                else: [M.tube('copper' if q else 'steel', [S(y,t0+.07+q*.07)+n*.16, S(e,t0+.07+q*.07)+n*.16], .09, 6) for q in range(3)]
                if k % 3 == 0 and c in (1, 3): p = S(y,t1-.08)+n*.5; M.tube('steel', [p-V((0,.22,.12)), p-V((0,.2,0))+n*.16, p+V((0,.2,0))+n*.16, p+V((0,.22,-.12))], .05, 5)
                y = e
        for y in (-23.5,-19,-13.6,-9,-3.8,1.2,6,11.2,16.5): n = nrm(y+.1); slab('hull', [S(y-.22,-.02),S(y+.22,-.02),S(y+.22,1.03),S(y-.22,1.03)], n, [.30,.30,.52,.52], .30); [M.cyl('steel', S(y,t)+n*.80, .11, .10, rot=(0,s*50,0), seg=6, bevel=0) for t in (.12,.37,.62,.87)]
        for t, q, m in ((.535,.20,'copper'),(.585,.11,'steel')): M.tube(m, [S(y,t)+nrm(y+.1)*.95 for y in (-22.5,-16,-9.1,-1,5.9,12,16)], q, 8)
        for y in range(-20, 16, 5): M.box('hull2', S(y,.56)+nrm(y+.1)*.72, (.5,.24,.62), rot=(0,s*38,0), bevel=0, plain=True)
    # her number, as high as a house, and hazard bars by the jaws: flat sheets just over the armour
    for s in (-1, 1):
        n = nrm(8.6); o = S(8.6,.27)+n*.58; up = (S(8.6,.2)-S(8.6,.4)).normalized(); fw = up.cross(n)*1.0; cu = bpy.data.curves.new('no','FONT'); cu.font = bpy.data.fonts.load(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/fonts/Jost.ttf')); cu.body = '07'; cu.size = 3.7; cu.offset = .085; cu.space_character = 1.12; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.resolution_u = 3
        ob = bpy.data.objects.new('no', cu); bpy.context.collection.objects.link(ob); me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); bm = bmesh.new(); bm.from_mesh(me); bpy.data.objects.remove(ob)
        for v in bm.verts: v.co = o+fw*v.co.x+up*v.co.y
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for q in bm.faces:
            if q.normal.dot(n) < 0: q.normal_flip()
        M._add(bm, 'armour_c', (0,0,0), (0,0,0), 0, smooth=False)
    # deck: six holds with ore showing through their gratings, coamings and hinged lids, and plating between them
    for j, y in enumerate((11.2, 2.4, -6.6)):
        for s in (-1, 1):
            z = deck(0, y); pitch = math.degrees(math.atan2(deck(0, y+3)-deck(0, y-3), 6)); x = s*5.0; R3 = Euler((math.radians(pitch),0,0)).to_matrix(); at = lambda q, x=x, y=y, z=z, R3=R3: R3 @ V(q) + V((x,y,z))
            for q, w in (((0,3.55,0),(5.6,.42,.85)),((0,-3.55,0),(5.6,.42,.85)),((2.6,0,0),(.42,7.5,.85)),((-2.6,0,0),(.42,7.5,.85))): M.box('armour_a', at(q), w, taper=(.96,.96), rot=(pitch,0,0), bevel=.05, plain=True)
            M.box('dark', at((0,0,-.05)), (5.0,6.9,.12), rot=(pitch,0,0), bevel=0, plain=True); hb = bmesh.new(); G = [[hb.verts.new(at((-2.3+4.6*a/7,-3.2+6.4*b/9,.10+.62*math.sin(pi*a/7)*math.sin(pi*b/9)*(.7+.5*rng.random())))) for b in range(10)] for a in range(8)]
            for a in range(7): [hb.faces.new((G[a][b], G[a+1][b], G[a+1][b+1], G[a][b+1])) for b in range(9)]
            M._add(hb, 'spice', (0,0,0), (0,0,0), 0)
            for a in range(6): M.box('steel', at((-2.1+a*.84,0,.80)), (.10,6.9,.10), rot=(pitch,0,0), bevel=0)
            for b in range(3): M.box('hull2', at((0,-1.8+b*1.8,.76)), (5.0,.16,.14), rot=(pitch,0,0), bevel=0, plain=True)
            if (j+(s > 0)) % 3 != 1: M.box('armour_c' if j == 1 else 'armour_a', at((s*2.75,0,.85)), (.18,6.6,2.7), taper=(1,.9), rot=(pitch,s*34,0), bevel=.04, plain=True); [M.box('hull2', at((s*3.05,-2.3+k*2.3,.9)), (.34,.22,2.3), taper=(.8,1), rot=(pitch,s*34,0), bevel=0, plain=True) for k in range(3)]; [M.tube('steel', [at((s*2.8,q,.2)), at((s*3.75,q,2.0))], .07, 6) for q in (-2.9,2.9)]
    Q = lambda x0, x1, y0, y1: Quad((x0,y0,deck(0,y0)),(x1,y0,deck(0,y0)),(x1,y1,deck(0,y1)),(x0,y1,deck(0,y1)))
    for y0, y1 in ((-2.55,-1.75),(6.55,7.05),(-11.6,-10.6)): clad(M, Q(-8,8,y0,y1), 'hull', big=2.6, thick=.08, gap=.06, rng=rng, busy=.1, bolts=False)
    for y0, y1 in ((-23.4,-17.4),(-17.3,-11.7)):
        for s in (-1, 1): clad(M, Q(min(s*8.2,s*1.9),max(s*8.2,s*1.9),y0,y1), 'armour_a', big=3.3, thick=.13, gap=.08, rng=rng, busy=.25, bolts=False)
    clad(M, Quad((-5.4,-28.1,6.95),(5.4,-28.1,6.95),(8.2,-23.6,9.38),(-8.2,-23.6,9.38)), 'armour_a', big=2.8, thick=.14, gap=.08, rng=rng, busy=.35, bolts=False)
    clad(M, Q(-6.4,6.4,16.6,23.3), 'armour_a', big=3.4, thick=.14, gap=.08, rng=rng, busy=.26, bolts=False)
    # the spine: a raised walk with pipes on both sides
    for a, b in zip(T[1:], T[2:5]):
        L = math.hypot(b[0]-a[0], b[2]-a[2]); pt = math.degrees(math.atan2(b[2]-a[2], b[0]-a[0])); M.box('hull', (0,(a[0]+b[0])/2,(a[2]+b[2])/2), (2.5,L,.95), taper=(.8,1), rot=(pt,0,0), bevel=.06, plain=True); n = int(L/1.5)
        for k in range(n): y = a[0]+(b[0]-a[0])*(k+.5)/n; M.box('dark', (0,y,deck(0,y)+.96), (1.7,1.2,.05), rot=(pt,0,0), bevel=0, plain=True)
    for s in (-1, 1):
        for x, z, r, m in ((1.55,.32,.24,'copper'),(1.52,.80,.13,'steel')): M.tube(m, [(s*x,q[0],q[2]+z) for q in T[1:5]], r, 8)
        rail(M, [(s*.98,q[0],q[2]+.98) for q in T[1:5]], 1.05, step=2.1); rail(M, [(s*(q[1]-.1),q[0],q[2]+.1) for q in T[1:6]], 1.05, step=2.1)
    # flanks: hanging shingles over the tracks, ports and doors above them
    for s in (-1, 1):
        for k in range(17):
            y = -23.0+k*2.72; x = at_y(y, 5); w = at_y(min(y+.2, 23), 5)-at_y(max(y-.2, -28), 5); yaw = math.degrees(math.atan2(-s*w, .4)); drop = 1.45 if k % 6 in (2, 3) else 1.05
            M.box('armour_a' if k % 5 else 'hull', (s*(x-.05),y,at_y(y, 6)-drop+.35), (.24,2.5,drop+.25), rot=(0,s*7,yaw), bevel=.05, plain=True); M.box('hull2', (s*(x+.12),y,at_y(y, 6)+.10), (.22,1.9,.26), rot=(0,0,yaw), bevel=.03, plain=True)
        for y in (-20,-17.6,-4.6,-2.2,.2,9.4): x = (at_y(y, 3)+at_y(y, 5))/2; z = (at_y(y, 4)+at_y(y, 6))/2+.35; M.box('hull2', (s*(x+.10),y,z-.42), (.30,1.5,.84), bevel=.05, plain=True); [M.box('glow', (s*(x+.27),y-.42+k*.42,z-.14), (.05,.26,.30), bevel=0) for k in range(3)]
        for y in (-13.2,4.6):
            x = (at_y(y, 3)+at_y(y, 5))/2; z = at_y(y, 6); M.box('hull', (s*(x+.08),y,z+.15), (.34,1.5,2.4), taper=(.9,.9), bevel=.05, plain=True); M.box('dark', (s*(x+.25),y,z+.25), (.08,1.0,2.0), bevel=.02, plain=True); M.box('glow', (s*(x+.30),y,z+2.35), (.08,.4,.07), bevel=0)
            M.box('hull2', (s*(x+.7),y,z-.05), (1.4,2.4,.14), bevel=.02, plain=True); rail(M, [(s*(x+1.35),y-1.2,z+.09),(s*(x+1.35),y+1.2,z+.09)], 1.05, step=1.2); ladder(M, (s*(x+1.4),y,.7), (s*(x+1.4),y,z+.1), .5, side=(0,1,0))
    for s in (-1, 1):
        for k in range(13): y = -21.5+k*3.1; M.box('armour_b' if k % 4 else 'hull2', (s*(at_y(y,1)-.55),y,deck(0,y)-.05), (.5,.9+.5*(k % 3),.42), taper=(.8,.9), bevel=.03, plain=True)
    M.box('hull2', (-5.2,-18.5,deck(0,-18.5)+.02), (3.4,9.8,.10), rot=(math.degrees(math.atan2(deck(0,-15)-deck(0,-22),7)),0,0), bevel=0, plain=True)
    for s in (-1, 1):   # lugs for the cables of the airlifter, see Lifter.HOLD
        for y in (-2.1,-11.1): z = deck(0, y); M.box('hull2', (s*3.6,y,z), (1.3,1.1,.45), taper=(.8,.8), bevel=.05, plain=True); M.poly('gold', [(-.5,0),(.5,0),(.3,.75),(.12,.95),(-.12,.95),(-.3,.75)], .26, (s*3.6-.13,y,z+.35), (90,0,90), .04); M.cyl('dark', (s*3.6-.2,y,z+.95), .17, .4, rot=(0,90,0), seg=12, bevel=0)
    underside(M, -27.0, 22.0, lambda y: min(8.4, at_y(y, 5)-2.4), lambda y: at_y(y, 7), 12)
    # tower on the starboard quarter: two offset storeys, a slit of windows, a mast
    X, Y = 5.2, -15.2; z = deck(0, Y); M.box('armour_a', (X,Y,z-.2), (5.2,7.4,1.9), taper=(.90,.90), bevel=.10); M.box('hull', (X,Y+.4,z+1.65), (4.2,5.6,.35), bevel=.05, plain=True); M.box('armour_a', (X-.2,Y+.6,z+1.95), (3.7,4.8,1.45), taper=(.86,.84), shift=(0,-.15), bevel=.08, plain=True)
    for k in range(6): M.box('glow' if k != 4 else 'glass', (X-1.75+k*.62,Y+2.86,z+2.45), (.46,.05,.48), rot=(12,0,0), bevel=0); M.box('glow' if k not in (0, 3) else 'glass', (X-2.0,Y-1.0+k*.62,z+2.45), (.05,.46,.48), rot=(0,9,0), bevel=0)
    M.box('armour_c', (X-.2,Y+.75,z+3.38), (4.1,5.3,.22), bevel=.05, plain=True); rail(M, [(X-2.4,Y+3.4,z+2.0),(X+2.0,Y+3.4,z+2.0)], 1.0, step=1.2)
    M.tube('dark', [(X+1.0,Y-1.0,z+3.5),(X+1.0,Y-1.2,z+7.4)], .09, 7, .03); M.ball('glow', (X+1.0,Y-1.2,z+7.5), .13, seg=8); [M.tube('steel', [(X+1.0-w,Y-1.1,z+q),(X+1.0+w,Y-1.1,z+q)], .03, 5) for w, q in ((.8,5.2),(.5,6.2))]; M.lathe('hull2', (X-1.0,Y-.6,z+3.55), [(.55,0),(.55,.3),(.42,.62),(.05,.7)], 14)
    # port quarter: a bank of coolers, and the stern fan that throws the dust
    for k in range(3): y = -21.6+k*3.1; z = deck(0, y); M.lathe('hull2', (-5.2,y,z+.05), [(1.32,0),(1.32,.55),(1.18,.66),(1.02,.62),(1.02,.2)], 20); [M.box('steel', (-5.2,y,z+.42), (2.1,.09,.05), rot=(0,0,a), bevel=0) for a in (0,45,90,135)]; M.lathe('dark', (-5.2,y,z+.2), [(.28,0),(.28,.26),(.05,.3)], 10)
    for k in range(5):
        x = -5.4+k*2.7; a = x*2.2; M.box('hull', (x,-27.4,3.9), (2.2,2.2,2.0), taper=(.9,.8), rot=(28,0,-a), bevel=.07, plain=True); M.box('dark', (x*1.03,-28.45,4.15), (1.7,.3,1.4), rot=(28,0,-a), bevel=0, plain=True); [M.box('hull2', (x*1.03,-28.62,4.32+q*.34), (1.7,.22,.07), rot=(50,0,-a), bevel=0) for q in range(4)]
    for s in (-1, 1): lamp(M, (s*8.0,-27.0,5.2), .22, rot=(90,0,0))
    # bow: a brow over the drum and two splayed jaws that herd the sand together
    M.poly('armour_a', [(-9.6,0),(9.6,0),(7.9,3.0),(-7.9,3.0)], .5, (0,23.2,4.6), (-9,0,0), .08); clad(M, Quad((-9.0,23.5,5.14),(9.0,23.5,5.14),(7.6,25.9,4.76),(-7.6,25.9,4.76)), 'armour_c', big=3.0, thick=.10, gap=.08, rng=rng, busy=.12, bolts=False); [M.box('steel', (-7.2+k*.96,26.1,3.95), (.40,.8,.24), rot=(-24,0,0), taper=(.6,.5), bevel=0) for k in range(16)]
    for k in range(6): M.box('glow' if k != 2 else 'glass', (-3.3+k*1.32,23.72,5.42), (.7,.14,.20), rot=(-9,0,0), bevel=0)
    for s in (-1, 1):
        # a mouldboard hollow like a plough, ribbed behind, with a cutting edge in worn pieces
        A, B = V((s*8.3,23.3,0)), V((s*13.3,29.8,0)); D = (B-A).normalized(); N = V((D.y*s,-D.x*s,0)); L = (B-A).length; W = [(.0,-.05),(.34,.55),(.50,1.15),(.44,1.8),(.14,2.45),(-.18,2.85)]; at = lambda u, k, o=0: A+D*u+N*(W[k][0]+o)+V((0,0,W[k][1]))
        for k in range(5):
            for q in range(4): u0, u1 = L*q/4+.03, L*(q+1)/4-.03; slab('steel' if k < 2 else ('armour_c' if k == 4 else ('armour_b' if (q+k) % 3 == 0 else 'armour_a')), [at(u0,k+1),at(u1,k+1),at(u1,k),at(u0,k)], N, [0,0,0,0], .16)
        for q in range(6): u = .25+(L-.5)*q/5; M.poly('hull', [(.18,0),(1.75,0),(1.65,.7),(1.0,2.0),(.72,2.8),(.05,2.8),(.34,2.4),(.62,1.8),(.68,1.15),(.54,.55)], .20, A+D*(u-.1), (90,0,math.degrees(math.atan2(N.y,N.x))), .03)
        for z, o, w in ((.35,1.35,.26),(1.45,1.05,.20),(2.6,.55,.24)): M.tube('hull2', [A+N*(o+.1)+V((0,0,z)), B+N*(o+.1)+V((0,0,z))], w, 8)
        for q in range(8): u = L*(q+.5)/8; M.box('steel', A+D*u-N*.10+V((0,0,-.32+.05*(q*5 % 3))), (.95,.24,.62), taper=(.94,.35), rot=(0,0,math.degrees(math.atan2(D.y,D.x))), bevel=0); [M.cyl('dark', A+D*(u+w)+N*-.02+V((0,0,.18)), .07, .10, rot=(90,0,math.degrees(math.atan2(D.y,D.x))), seg=6, bevel=0) for w in (-.28,.28)]
        for q in range(3): p = B-D*.1; M.box('steel', p+D*.45+V((0,0,-.2+q*.55)), (1.1,.34,.42), taper=(.4,.5), rot=(0,-14,math.degrees(math.atan2(D.y,D.x))), bevel=0)   # tip teeth
        M.box('hull2', (s*9.0,21.6,.9), (1.7,3.6,1.5), taper=(.8,.8), bevel=.10, plain=True); M.tube('copper', [(s*9.2,20.6,4.0),(s*10.2,22.6,3.7),(s*10.7,25.0,2.9)], .07, 6)
        ram(M, (s*9.3,19.6,4.4), (s*11.7,25.6,2.9), .24); ram(M, (s*8.3,20.4,4.6), (s*10.1,25.2,2.95), .18); lamp(M, (s*8.4,25.0,5.4), .26); lamp(M, (s*13.2,28.6,3.2), .18); M.lathe('steel', (s*8.0,24.6,1.9), [(1.25,0),(1.3,.05),(1.3,.3),(.7,.42),(.05,.44)], 18, rot=(0,s*90,0))
    M.box('dark', (0,21.6,1.4), (15.0,2.0,3.4), bevel=.08, plain=True)
    # track units: frame, wheels and covers. The plates themselves run round in the game, see EntView
    for si, s in enumerate((-1, 1)):
        for j, y in enumerate((13.2,-2.6,-18.4)):
            x = s*(11.1 if j else 9.1); M.part('bogie%d' % (si*3+j), (x,y,0)); M.box('hull2', (x,y,1.15), (3.9,12.0,1.3), taper=(.92,.80), bevel=.10, plain=True); M.box('hull', (x-s*.5,y,2.45), (2.4,3.4,1.7), taper=(.8,.8), bevel=.10, plain=True)
            for q in (-5.7, 5.7): M.lathe('dark', (x,y+q,1.5), [(.2,-1.95),(1.05,-1.9),(1.22,-1.5),(1.22,1.5),(1.05,1.9),(.2,1.95)], 16, rot=(0,90,0)); M.lathe('steel', (x+s*1.9,y+q,1.5), [(.75,0),(.75,.12),(.3,.28),(.02,.3)], 12, rot=(0,s*90,0))
            for q in range(6): M.lathe('dark', (x,y-3.9+q*1.56,.74), [(.1,-1.98),(.58,-1.94),(.58,1.94),(.1,1.98)], 12, rot=(0,90,0)); M.cyl('steel', (x+s*1.95-(.1 if s < 0 else 0),y-3.9+q*1.56,.74), .22, .1, rot=(0,90,0), seg=8, bevel=0)
            for q in (-1, 1): ram(M, (x+s*.5,y+q*2.6,2.3), (x-s*.6,y+q*1.3,4.1), .16)
    # one track plate, laid round the units by the game
    M.part('pad', (0,0,0)); M.box('hull2', (0,0,-.11), (4.5,.74,.20), taper=(1,.86), bevel=0, plain=True); M.box('steel', (0,0,.09), (4.3,.20,.17), taper=(.96,.5), bevel=0, plain=True); [M.box('steel', (q,-.02,.08), (.5,.62,.12), taper=(.8,.7), bevel=0, plain=True) for q in (-1.5,1.5)]
    # drum with paddles in a zigzag
    A = (0,24.6,1.9); M.part('drum', A); M.lathe('dark', A, [(.4,-7.85),(1.15,-7.8),(1.15,7.8),(.4,7.85)], 18, rot=(0,90,0))
    for r in range(17):
        for k in range(5): t = k/5*tau+(r % 2)*.63+r*.09; x = -7.4+r*.925; M.box('armour_c' if r % 4 == 0 else 'hull2', (x,A[1]+1.1*cos(t),A[2]+1.1*sin(t)), (.80,.16,.62), rot=(math.degrees(t)-90,0,0), bevel=0); M.box('steel', (x,A[1]+1.62*cos(t),A[2]+1.62*sin(t)), (.74,.10,.22), taper=(.8,.3), rot=(math.degrees(t)-90,0,0), bevel=0)

@model
def leviathan(M):
    # 52 m factory on one giant track a side. A carapace of seven overlapping bands over a refinery, a lit bridge above a mouth as wide as the machine, bins and stacks astern.
    import bmesh; M.fine = 3.4; rng = random.Random(8); V = Vector; add = M._add; M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m, at, rot, bevel, 1, smooth)   # one cut per edge is enough at this size
    S = Loft([(-20.6,3.4,3.0,1.0,7.6,3.0),(-18.6,5.3,5.2,1.6,7.4,3.0),(-14,6.35,6.9,1.8,7.2,2.9),(-8,6.6,7.5,1.8,7.2,2.9),(-2,6.35,7.0,1.8,7.2,2.9),(3.2,5.9,5.7,1.8,7.1,3.1),(7.6,5.4,4.2,1.6,6.9,3.6)])
    C = Loft([(-21.5,3.9,1.2,1.3,4.9,6),(-12,4.7,1.5,1.7,4.9,6),(6,4.7,1.5,1.7,4.9,6),(14,4.5,1.4,1.5,4.9,6),(17.2,4.0,1.0,1.0,4.8,6)])
    skin(M, 'dark', C, 12, 24); plates(M, 'hull2', C, [.04+k*.36 for k in range(12)], [-.085, .0, .085], gap=.06, off=0, thick=.07, nu=2, nv=2, jitter=.03, rng=rng); plates(M, 'hull2', C, [.04+k*.36 for k in range(12)], [.415, .5, .585], gap=.06, off=0, thick=.07, nu=2, nv=2, jitter=.03, rng=rng)
    skin(M, 'dark', S, 24, 36); underside(M, -19.5, 14.0, lambda y: 3.3, lambda y: 3.3, 9)
    # carapace: every band starts tucked under the one ahead of it and flares toward the tail
    U = [.10, .95, 1.80, 2.62, 3.44, 4.26, 5.08, 5.92]
    for i in range(7):
        a, b = U[i], U[i+1]+.10; F = lambda u, v, a=a, b=b: S(u, v) + (S(u, v)-V((0, S(u, v).y, 7.2))).normalized()*(.62*(1-(u-a)/(b-a))); vs = [.015+k*.0588 for k in range(9)]; vs = vs[:-1] + [.5-q for q in reversed(vs[:-1])]
        low = lambda j: j in (0, 1, 14, 15) or i % 3 == 1 and 4 < j < 11; [plates(M, m, F, [a, a+(b-a)*.5, b], vs, gap=.05, off=.03, thick=.13, cham=.035, nu=1, nv=2, jitter=.03, skip=lambda r, j, i=i, t=t: low(j) != t or i in (2, 4) and j in (0, 1, 14, 15) and r == 0, rng=rng) for m, t in (('hull', False), ('dark', True))]
        rim = [F(a-.02, .012+.976*.5*k/18) for k in range(19)]; M.tube('gold' if i % 2 else 'copper', rim, .10, 6); M.tube('dark', [F(a+.03, .012+.976*.5*k/14) - V((0,0,.12)) for k in range(15)], .20, 5)
        for _ in range(9):   # hatches, louvres and patches, so that no two plates are alike
            k = rng.random(); u = a+.25+(b-a-.5)*rng.random(); v = .03+.43*rng.random(); v = v if rng.random() < .5 else .5-v; w, h = (.10,.014) if k < .4 else ((.07,.026) if k < .7 else (.16,.020))
            if k < .4: [plate(M, 'hull2', F, (u-w, u+w, v+(q-2)*.0065-.0022, v+(q-2)*.0065+.0022), .15, .10, .03) for q in range(5)]
            else: plate(M, 'hull2' if k < .55 else 'hull', F, (u-w, u+w, v-h, v+h), .13, .10, .03); k > .7 or plate(M, 'dark', F, (u-w*.25, u+w*.25, v-h*.2, v+h*.2), .22, .06, .02)
    for s in (-1, 1):
        for y in (-13.6,-1.4): p = S({-13.6:2.07, -1.4:4.11}[y], .165 if s > 0 else .335); M.box('hull2', (p.x,y,p.z-.3), (1.5,2.2,1.0), taper=(.7,.7), bevel=.10, plain=True); M.poly('gold', [(-.8,0),(.8,0),(.55,1.1),(.25,1.45),(-.25,1.45),(-.55,1.1)], .34, (p.x-.17,y,p.z+.55), (90,0,90), .05); M.cyl('dark', (p.x-.24,y,p.z+1.42), .27, .48, rot=(0,90,0), seg=16, bevel=0)   # hoist lugs
    # spine walk with rails, exhaust stacks in two rows leaning astern, a heat exchanger between them
    M.box('hull2', (0,-7.4,14.45), (2.3,17.5,.34), bevel=.05, plain=True); [M.box('dark', (0,-15.4+i*.98,14.79), (1.9,.62,.05), bevel=0) for i in range(17)]; ribbing(M, 'steel', 0, -10.4, 14.8, .9, 12, .10, .42, 1.0, 'y')
    for s in (-1, 1): rail(M, [(s*1.1,-16,14.79),(s*1.1,1.1,14.79)], 1.05, step=1.7)
    for j, y in enumerate((-15.6,-11.9,-8.2)):
        for s in (-1, 1):
            h = 7.4-.7*j; q = (s*(2.7+.25*(j % 2)),y,12.9-.1*(j == 0)); M.lathe('hull2', q, [(.95,0),(.95,1.25),(.70,1.45),(.62,1.5),(.58,h-.8),(.70,h-.7),(.70,h),(.56,h),(.50,h-1.4)], 18, rot=(11,0,0)); D = V((0,-.191,.982))
            for t in (.36, .50, .64): M.lathe('steel', V(q)+D*h*t, [(.58,-.05),(.68,-.03),(.68,.09),(.58,.11)], 16, rot=(11,0,0))
            M.lathe('copper', V(q)+D*(h-.62), [(.68,0),(.76,.03),(.76,.16),(.68,.19)], 16, rot=(11,0,0)); M.tube('steel', [V(q)+D*h*.7+V((0,.8,0)), V((s*1.6,y+3.0,14.3))], .05, 5)
    # head and mouth
    H = Loft([(5.2,5.0,3.6,2.0,7.0,3.8),(9,5.2,3.3,2.5,6.9,4.4),(13,5.0,2.4,2.5,6.5,4.6),(16.6,4.6,1.0,2.0,5.9,5)]); skin(M, 'dark', H, 12, 28); vh = [.0, .06, .125, .20, .30, .375, .44, .50]
    plates(M, 'hull', H, [.05, .55, 1.05, 1.5, 2.0, 2.5, 2.95], vh, gap=.05, off=0, thick=.12, cham=.03, nu=2, nv=2, jitter=.04, rng=rng); plates(M, 'hull2', H, [.05, .7, 1.4, 2.1, 2.95], [.90, .95, 1.0], gap=.05, off=0, thick=.08, nu=2, nv=1, rng=rng); plates(M, 'hull2', H, [.05, .7, 1.4, 2.1, 2.95], [.5, .55, .60], gap=.05, off=0, thick=.08, nu=2, nv=1, rng=rng)
    K = Loft([(12.5,5.2,.6,.5,6.3,5),(16,6.5,.7,.5,6.0,5),(20,7.0,.7,.45,5.1,5),(23.4,7.0,.5,.35,4.0,5),(25.3,6.9,.25,.2,3.0,5)]); skin(M, 'dark', K, 10, 24); M.tube('copper', [K(3.93, .03+.047*k)+V((0,0,.05)) for k in range(11)], .12, 6); plates(M, 'hull', K, [.05, .8, 1.6, 2.4, 3.2, 3.95], [.05+.0445*k for k in range(10)], gap=.05, off=0, thick=.11, cham=.03, nu=2, nv=1, jitter=.03, rng=rng)
    for _ in range(16): u = .4+3.1*rng.random(); v = .08+.34*rng.random(); k = rng.random(); [plate(M, 'dark', K, (u-.11, u+.11, v+(q-2)*.009-.003, v+(q-2)*.009+.003), .11, .09, .03) for q in range(5)] if k < .5 else plate(M, 'hull2' if k < .8 else 'dark', K, (u-.13, u+.13, v-.02, v+.02), .10, .10, .03)
    for v in (.06, .185, .315, .44): M.tube('dark', [K(.3+k*.4, v)+V((0,0,.22)) for k in range(10)], .13, 6)
    for k in range(24): M.box('steel', (-6.55+k*.57,25.45,2.72), (.26,.95,.24), rot=(-34,0,0), taper=(.7,.5), bevel=0)
    M.box('dark', (0,18.4,1.6), (11.6,3.6,3.6), taper=(1,.5), shift=(0,-1.2), bevel=.08, plain=True); [M.box('hull2', (-5+k*2,20.1,1.1), (.24,1.4,3.4), rot=(18,0,0), bevel=.02) for k in range(6)]
    for s in (-1, 1):   # arms that carry the drums
        M.poly('hull2', [(10.5,7.4),(15,7.2),(20,5.2),(24.6,2.6),(25.0,1.7),(24.4,.8),(23.0,.75),(20.6,2.4),(15.5,4.5),(10.5,5.2)], .55, (s*7.15-.275,0,0), (90,0,90), .07); M.poly('dark', [(12,6.7),(15,6.5),(19.4,4.8),(22.6,2.9),(20.4,3.2),(15.6,5.2),(12,5.8)], .72, (s*7.15-.36,0,0), (90,0,90), .04)
        M.lathe('steel', (s*7.42,23.7,1.72), [(.02,-.02),(.95,0),(.95,.16),(.6,.22),(.55,.34),(.02,.36)], 24, rot=(0,s*90,0)); M.bolts('dark', (s*7.58,23.7,1.72), .78, 10, .07, (0,s*90,0), .06); M.lathe('steel', (s*7.35,12.2,6.3), [(.02,0),(1.05,0),(1.05,.25),(.7,.32),(.62,.5),(.02,.52)], 24, rot=(0,s*90,0)); M.lathe('gold', (s*7.86,12.2,6.3), [(.02,0),(.42,0),(.42,.08),(.02,.09)], 18, rot=(0,s*90,0)); M.box('hull2', (s*5.9,12.2,5.4), (2.6,1.9,1.8), bevel=.12, plain=True)
        for d in (0, .55): ram(M, (s*(6.2+d),12.9,8.3), (s*(6.7+d*.6),19.4,5.7), .20)
        for z, r in ((5.55,.16),(5.15,.11)): M.tube('copper', [(s*4.9,10,z),(s*6.2,14.6,z+.1),(s*6.6,18,z-.6),(s*6.65,21.4,z-2.0)], r, 8)
        lamp(M, (s*6.9,21.4,5.35), .30); lamp(M, (s*6.2,21.6,5.42), .22)
    # bridge: a low armoured head, one slit of windows under a heavy brow
    B = Loft([(3.4,2.6,2.0,.8,10.2,3.6),(5.4,3.9,2.9,1.0,10.3,4.2),(9.4,4.5,2.9,1.0,10.2,4.8),(12.2,4.4,2.1,1.0,9.9,5.2)]); skin(M, 'hull2', B, 10, 32); plates(M, 'hull', B, [.05, .7, 1.3, 1.95, 2.55], [.0, .07, .14, .20, .30, .36, .43, .50], gap=.05, off=0, thick=.10, cham=.03, nu=2, nv=2, jitter=.04, rng=rng); W = lambda t, r=0: V(((14+r)*sin(t), 12.55-14+(14+r)*cos(t), 0))
    M.box('hull2', (0,11.6,9.0), (8.9,2.1,1.35), taper=(.98,.9), bevel=.08, plain=True)
    for k in range(11):
        t = (k-5)*.0605; M.box('glow' if k not in (3, 8) else 'glass', W(t, -.05)+V((0,0,10.42)), (.80,.05,.86), rot=(-13,0,-math.degrees(t)), bevel=0); t += .03025; [M.box('hull2', W(t+(-.0605 if q else 0), .02)+V((0,0,10.30)), (.13,.30,1.12), rot=(-13,0,-math.degrees(t)), bevel=0) for q in ((0, 1) if k == 0 else (0,))]
    for k in range(6): t = (k-2.5)*.112; M.box('hull', W(t, -.55)+V((0,0,11.36)), (1.60,2.1,.26), taper=(.97,.93), rot=(-7,0,-math.degrees(t)), bevel=.05, plain=True); M.box('gold', W(t, .53)+V((0,0,11.26)), (1.58,.10,.20), rot=(-7,0,-math.degrees(t)), bevel=.02); M.box('hull', W(t, .02)+V((0,0,9.72)), (1.56,.75,.55), taper=(.97,.6), rot=(0,0,-math.degrees(t)), bevel=.05, plain=True)
    rail(M, [(-4.3,13.4,9.05),(4.3,13.4,9.05)], 1.0, step=1.5); [rail(M, [(q*4.9,4.4,10.0),(q*5.1,11.6,9.6)], 1.05, step=1.6) for q in (-1, 1)]; [M.box('hull2', (q*4.75,8,9.55), (1.3,7.6,.22), rot=(-3,0,0), bevel=.03, plain=True) for q in (-1, 1)]
    M.box('hull2', (-1.9,7.2,12.9), (1.9,2.8,.9), taper=(.8,.8), bevel=.08); M.box('hull', (1.7,5.8,12.9), (1.3,1.6,.7), taper=(.8,.8), bevel=.06, plain=True)
    M.tube('dark', [(1.5,8.2,12.9),(1.5,8.0,20.2)], .13, 8, .04); M.ball('glow', (1.5,8.0,20.3), .16, seg=10); [M.tube('steel', [(1.5-w,8.05,z),(1.5+w,8.05,z)], .035, 5) for w, z in ((1.0,16.2),(.7,17.6),(.45,18.8))]; M.tube('steel', [(1.5,8.05,17.8),(0,2.8,14.8)], .02, 4)
    M.lathe('hull2', (-1.7,7.4,13.7), [(.5,0),(.5,.25),(.2,.35),(.2,1.1)], 14); M.lathe('white', (-1.7,7.4,14.9), [(.05,-.22),(.55,-.05),(.9,.28),(.86,.29),(.5,.05),(.03,-.1)], 18, rot=(-62,0,-24))
    for s in (-1, 1): M.lathe('hull2', (s*3.6,11.6,11.6), [(.26,0),(.26,.5),(.14,.55)], 10); lamp(M, (s*3.6,11.9,12.35), .34)
    # galleries along both flanks: the yardstick on the machine itself
    for s in (-1, 1):
        G = 5.95; M.box('hull2', (s*7.45,-5.4,G-.26), (2.1,28.6,.26), bevel=.04, plain=True); [M.box('dark', (s*7.5,-19.1+i*1.62,G), (1.7,1.45,.035), bevel=0, plain=True) for i in range(17)]; M.box('hull', (s*8.46,-5.4,G-.34), (.14,28.7,.42), bevel=.03, plain=True); rail(M, [(s*8.42,-19.6,G),(s*8.42,8.8,G)], 1.1, step=2.0); rail(M, [(s*6.6,-19.6,G),(s*8.42,-19.6,G)], 1.1)
        for i in range(8): y = -18.6+i*3.8; M.poly('hull2', [(0,0),(2.0,0),(2.0,-.25),(.4,-1.5),(0,-1.5)], .22, (s*6.45,y+(.11 if s < 0 else -.11),G-.26), (90,0,0) if s > 0 else (90,0,180), .02)
        for i, y in enumerate((-15.9,-11.0,-6.1,-1.1,3.4)):   # doors with a lamp over them, lit ports between
            x = abs(S({0:1.62, 1:2.5, 2:3.3, 3:4.17, 4:5.05}[i], .0).x)+.34; M.box('hull', (s*x,y,G), (.5,1.5,2.5), taper=(.6,.9), bevel=.06, plain=True); M.box('dark', (s*(x+.22),y,G+.08), (.08,1.0,2.05), rot=(0,-s*2.3,0), bevel=.02, plain=True); M.box('steel', (s*(x+.28),y+.34,G+1.0), (.05,.06,.26), bevel=0); M.box('glow', (s*(x+.25),y,G+2.30), (.12,.4,.07), bevel=0)
            for d in (1.75, 2.75): z = G+1.55; M.lathe('steel', (s*(x-.12),y+d,z), [(.36,0),(.36,.14),(.26,.18)], 14, rot=(0,s*88,0)); M.ball('glow', (s*(x+.02),y+d,z), .25, (.25,1,1), 10)
        for z, r, m in ((5.05,.24,'copper'),(4.55,.15,'steel'),(4.2,.15,'copper'),(3.75,.10,'steel')): M.tube(m, [(s*4.2,-20.6,z+.2),(s*5.35,-18.8,z),(s*5.45,8.0,z),(s*4.7,11.2,z+.2)], r, 9); [M.box('dark', (s*5.4,-16+i*4.7,z-r-.03), (.3,.16,2*r+.06), bevel=0) for i in range(6)]
        for y in (-11.4,-.6): M.lathe('hull2', (s*5.7,y,3.7), [(.02,-1.7),(.55,-1.6),(.75,-1.2),(.75,1.2),(.55,1.6),(.02,1.7)], 18, rot=(-90,0,0)); [M.lathe('steel', (s*5.7,y+q,3.7), [(.75,-.07),(.81,-.06),(.81,.06),(.75,.07)], 18, rot=(-90,0,0)) for q in (-.9,0,.9)]
        ladder(M, (s*8.75,7.9,4.0), (s*8.75,7.9,7.0), .5, side=(0,1,0)); M.box('hull2', (s*7.4,9.6,G-.26), (2.0,2.0,.26), bevel=.03, plain=True)
        for i in range(14): M.box('steel', (s*6.35,3.9+i*.30,G+.12+i*.29), (1.0,.30,.05), bevel=0)   # stair from the gallery to the bridge deck
        for x in (5.85, 6.85): M.tube('hull2', [(s*x,3.7,G),(s*x,8.1,G+4.05)], .07, 6); M.tube('steel', [(s*x,3.7,G+1.05),(s*x,8.1,G+5.1)], .03, 5); [M.tube('steel', [(s*x,3.7+t*4.4,G+t*4.05),(s*x,3.7+t*4.4,G+1.05+t*4.05)], .025, 5) for t in (0,.33,.66,1)]
    for s in (-1, 1):
        for u in (2.18, 3.82):
            for q in range(5): p = S(u-.32+q*.16, .05 if s > 0 else .45); M.tube('copper' if q % 2 else 'steel', [S(u-.32+q*.16, (lambda t: t if s > 0 else .5-t)(t))+V((s*.12,0,0)) for t in (.01,.04,.07,.10,.13)], .12, 7)
    # stern: sorting bins under a conveyor that climbs out of the shell, chutes for the tailings
    M.box('hull2', (0,-22.6,4.7), (13.4,5.4,.45), bevel=.06, plain=True); M.box('dark', (0,-22,3.3), (8.5,4.6,1.4), taper=(1.1,1.05), bevel=.08, plain=True)
    for i, x in enumerate((-4.7,-1.57,1.57,4.7)):
        M.box('hull', (x,-23.1,5.15), (2.2,2.9,3.1), taper=(1.30,1.25), bevel=.06, plain=True); [M.box('hull2', (x,-23.1,5.15+z), (2.2*(1+.30*z/3.1)+.22,2.9*(1+.25*z/3.1)+.22,.22), bevel=.03, plain=True) for z in (.5,1.7,2.85)]; M.box('dark', (x,-23.1,8.24), (2.5,3.2,.04), bevel=0, plain=True); M.lathe('spice', (x,-23.0,8.05), [(1.25,0),(1.0,.35),(.5,.8),(.05,1.0+.12*i)], 14, lobes=3, depth=.05); M.box('house' if i in (0, 3) else 'gold', (x,-24.93,6.9), (1.3,.05,.55), rot=(6.7,0,0), bevel=.01)
        M.lathe('dark', (x,-23.2,3.2), [(.35,0),(.45,.1),(.8,1.5)], 14)
    rail(M, [(-6.6,-20.2,5.15),(-6.6,-25.2,5.15),(6.6,-25.2,5.15),(6.6,-20.2,5.15)], 1.1, step=1.9)
    M.box('hull2', (0,-20.4,9.9), (10.6,1.6,.5), bevel=.06, plain=True); M.box('belt', (0,-20.4,10.4), (10.0,1.1,.08), bevel=0); [M.cyl('steel', (-4.8+i*1.2,-21.05,10.5), .11, 1.3, rot=(-90,0,0), seg=8, bevel=0) for i in range(9)]; [M.box('hull2', (x,-21.4,9.2), (1.0,1.6,.8), rot=(28,0,0), bevel=.04, plain=True) for x in (-4.7,-1.57,1.57,4.7)]
    for s in (-1, 1): M.tube('hull2', [(s*3.4,-21.0,4.4),(s*3.7,-24.6,3.9),(s*3.8,-26.2,2.4)], .62, 14, .50); [M.lathe('steel', (s*(3.4+.1*k),-21.8-1.3*k,4.3-.12*k), [(.62,-.08),(.74,-.06),(.74,.06),(.62,.08)], 16, rot=(82,0,0)) for k in range(3)]; lamp(M, (s*6.4,-25.3,6.6), .22, rot=(90,0,0)); M.tube('hull2', [(s*4.9,-20.4,5.1),(s*4.9,-20.4,9.9)], .16, 8)
    # track units ride up and down on their own. The plates are laid round them by the game: EntView.TRACKS holds the same loop
    for si, s in enumerate((-1, 1)):
        n = si; y = -3.0; x = s*8.6; h = 15.2; Y = lambda q: y+q; o = lambda d: x+s*d; M.part('bogie%d' % n, (x,y,0))
        # long walking beam, cross axles into the hull and the rams that hold it
        M.poly('hull2', [(-h+.9,2.25),(-h+2.4,2.85),(h-2.4,2.85),(h-.9,2.25),(h-1.6,1.0),(h-3.0,.55),(-h+3.0,.55),(-h+1.6,1.0)], 2.1, (x-1.05,y,0), (90,0,90), .10)
        for q in (-11.4,-3.8,3.8,11.4):
            M.lathe('dark', (o(-1.0),Y(q),2.0), [(.1,0),(1.05,0),(1.05,1.9),(.85,2.1),(.85,3.6),(.1,3.6)], 18, rot=(0,-s*90,0)); M.box('hull2', (o(-2.6),Y(q),1.2), (1.5,2.6,2.2), taper=(.8,.7), bevel=.14, plain=True)
            for d in (-1, 1): M.tube('dark', [(o(-3.0),Y(q+d*.6),5.3),(o(-2.0),Y(q+d*1.45),3.9)], .30, 10); M.tube('steel', [(o(-2.0),Y(q+d*1.45),3.9),(o(-1.3),Y(q+d*1.9),2.7)], .19, 9)
        # road wheels in pairs on rocker arms, seen under the skirt
        W = [-13.0+k*2.0 for k in range(14)]
        for q in W: M.lathe('dark', (x,Y(q),.18), [(.74,-1.38),(.80,-1.25),(.80,1.25),(.74,1.38),(.2,1.42)], 14, rot=(0,90,0)); M.lathe('steel', (o(1.36),Y(q),.18), [(.62,0),(.60,.06),(.28,.16),(.02,.32)], 10, rot=(0,s*90,0))
        for q in W[::2]: M.poly('hull2', [(-1.15,-.22),(1.15,-.22),(1.15,.22),(.35,1.15),(-.35,1.15),(-1.15,.22)], .22, (o(1.48)-.11,Y(q+1.0),.22), (90,0,90), .05); M.lathe('gold', (o(1.60),Y(q+1.0),1.05), [(.26,0),(.26,.10),(.02,.12)], 10, rot=(0,s*90,0))
        # armoured skirt over the upper run: thick plates with gaps, a kick rail, brackets
        N = 13; L = 2*(h-1.0)/N
        for k in range(N):
            q = -h+1.0+(k+.5)*L; low = .55 if k % 3 == 1 else 0; M.box('hull' if k % 4 != 2 else 'hull2', (o(1.86),Y(q),1.62-low), (.26,L-.12,2.35+low), taper=(.85,.985), rot=(0,-s*3,0), bevel=.05, plain=True); M.box('hull2', (o(2.02),Y(q),2.55), (.10,L-.7,.75), bevel=.03, plain=True); M.box('steel', (o(2.06),Y(q),1.95), (.08,L-.5,.10), bevel=0); [M.cyl('steel', (o(1.98)-(.12 if s < 0 else 0),Y(q+d*(L*.5-.35)),3.62), .10, .12, rot=(0,90,0), seg=8, bevel=0) for d in (-1, 1)]
        M.box('hull', (o(1.0),Y(0),3.98), (2.0,2*h-1.6,.14), rot=(0,s*3,0), bevel=.04, plain=True); [M.box('hull2', (o(1.0),Y(-h+1.6+k*(2*h-3.2)/(N-1)),4.10), (1.8,.24,.12), rot=(0,s*3,0), bevel=0, plain=True) for k in range(N)]; M.tube('gold', [(o(2.0),Y(-h+.9),3.96),(o(2.0),Y(h-.9),3.96)], .07, 6); rail(M, [(o(1.9),Y(-h+1.2),4.05),(o(1.9),Y(h-1.2),4.05)], 1.0, step=2.2)
        ladder(M, (o(2.15),Y(h-1.9),.3), (o(2.15),Y(h-1.9),4.1), .5, side=(0,1,0)); lamp(M, (o(1.6),Y(h-.7),4.25), .20)
        # idler ahead, toothed drive wheel astern. Both turn
        for e in (1, -1):
            A = (x,Y(e*h),2.0); M.part('roll%d_%d' % (n, e > 0), A)
            for d in (-1, 1):
                M.lathe('dark', (x+d*.95,A[1],2.0), [(1.15,-.32),(1.50,-.30),(1.50,.30),(1.15,.32)], 20, rot=(0,90,0)); M.lathe('hull2', (x+d*.95,A[1],2.0), [(.2,-.30),(.55,-.30),(.55,.36),(.2,.36)], 14, rot=(0,90,0))
                for k in range(6): t = k/6*tau; M.box('hull2', (x+d*.95,A[1]+.85*cos(t),2.0+.85*sin(t)), (.34,.34,.85), taper=(1,.8), rot=(math.degrees(t)-90,0,0), bevel=0, plain=True); M.box('dark', (x+d*.95,A[1]+.85*cos(t),2.0+.85*sin(t)), (.12,.5,.5), rot=(math.degrees(t)-90,0,0), bevel=0, plain=True)
                if e < 0: [M.box('steel', (x+d*.95,A[1]+1.47*cos(k/14*tau),2.0+1.47*sin(k/14*tau)), (.40,.30,.26), taper=(.9,.5), rot=(math.degrees(k/14*tau)-90,0,0), bevel=0) for k in range(14)]
            M.lathe('dark', A, [(.45,-.7),(.45,.7)], 10, rot=(0,90,0)); M.lathe('steel', (o(1.28),A[1],2.0), [(.62,0),(.62,.12),(.36,.28),(.02,.54)], 12, rot=(0,s*90,0)); M.bolts('dark', (o(1.42),A[1],2.0), .5, 8, .06, (0,s*90,0), .05)
    M.part('pad', (0,0,0)); M.box('dark', (0,0,-.10), (3.3,.84,.22), taper=(1,.9), bevel=0, plain=True); M.box('hull2', (0,.10,.10), (3.4,.20,.26), taper=(.97,.45), bevel=0, plain=True); [M.box('hull2', (q,-.12,.09), (.62,.50,.13), taper=(.8,.8), bevel=0, plain=True) for q in (-1.25,0,1.25)]; [M.box('steel', (q,0,-.30), (.16,.40,.22), taper=(.7,.6), bevel=0, plain=True) for q in (-.35,.35)]
    # drums: picks wound in two spirals from the middle outward, an auger behind
    A = (0,23.7,1.72); M.part('drum', A); M.lathe('dark', A, [(.4,-6.75),(1.12,-6.72),(1.18,-6.4),(1.05,-6.3),(1.05,6.3),(1.18,6.4),(1.12,6.72),(.4,6.75)], 24, rot=(0,90,0))
    for r in range(31):
        for k in range(4): t = k/4*tau+abs(r-15)*.27; x = -6.1+r*.407; M.box('hull2', (x,A[1]+1.0*cos(t),A[2]+1.0*sin(t)), (.26,.34,.30), rot=(math.degrees(t)-90,0,0), bevel=0); M.box('steel', (x,A[1]+1.24*cos(t),A[2]+1.24*sin(t)), (.15,.24,.52), taper=(.5,.12), rot=(math.degrees(t)-62,0,0), bevel=0)
    A = (0,20.9,1.75); M.part('drum2', A); M.lathe('hull2', A, [(.2,-6.0),(.45,-6.0),(.45,6.0),(.2,6.0)], 14, rot=(0,90,0)); bm = bmesh.new(); W = []
    for k in range(97): x = -5.9+k*11.8/96; t = abs(x)*2.0; W.append([bm.verts.new((x+d, A[1]+r*cos(t), A[2]+r*sin(t))) for d, r in ((-.04,.40),(-.02,1.12),(.02,1.12),(.04,.40))])
    for a, b in zip(W, W[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(3)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'steel', (0,0,0), (0,0,0), 0)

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

def limb(M, m, secs, bevel=.0):
    """Eight sided strut hanging down from the origin. secs: [(z, half width x, half width y, shift x)]"""
    import bmesh; bm = bmesh.new(); R = []; q = .42
    for z, x, y, o in secs: R.append([bm.verts.new((o+a*x, b*y, z)) for a, b in ((1,-q),(1,q),(q,1),(-q,1),(-1,q),(-1,-q),(-q,-1),(q,-1))])
    for a, b in zip(R, R[1:]):
        for j in range(8): bm.faces.new((a[j], a[(j+1) % 8], b[(j+1) % 8], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)
def hoop(M, m, at, prof, seg=40, rot=(0,0,0)):
    """A ring: a closed outline [(radius, z)] turned round the axis."""
    import bmesh; bm = bmesh.new(); R = [[bm.verts.new((r*cos(i/seg*tau), r*sin(i/seg*tau), z)) for r, z in prof] for i in range(seg)]; n = len(prof)
    for i in range(seg):
        a, b = R[i], R[(i+1) % seg]
        for j in range(n): bm.faces.new((a[j], b[j], b[(j+1) % n], a[(j+1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, at, rot, 0)
def deck(M, m, line, z, holes, up, seg=40):
    """Flat sheet inside an outline, with round holes (y, radius)."""
    import bmesh; bm = bmesh.new(); E = []
    for L in [[(x, y) for x, y in line]] + [[(r*cos(i/seg*tau), c+r*sin(i/seg*tau)) for i in range(seg)] for c, r in holes]: V = [bm.verts.new((x, y, z)) for x, y in L]; E += [bm.edges.new((V[i], V[(i+1) % len(V)])) for i in range(len(V))]
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=E, normal=(0,0,up)); bm.normal_update()
    for f in bm.faces:
        if f.normal.z*up < 0: f.normal_flip()
    M._add(bm, m, (0,0,0), (0,0,0), 0)
def split(M, m, m2, Q, rng, size, thick, gap):
    """Armour over one flat patch: cut into plates about `size` long, some darker, some with a hatch or louvres."""
    w, h = Q.size(); a, b = max(1, round(w/size)), max(1, round(h/size)); s = thick/.10
    for i in range(a):
        for j in range(b):
            r = (i/a, (i+1)/a, j/b, (j+1)/b); k = rng.random(); pane(M, m2 if k < .18 else m, Q, r, gap, 0, thick*(.75+.5*rng.random()), thick*.35); u, v = (r[0]+r[1])/2, (r[2]+r[3])/2; W, H = w/a, h/b
            if min(W, H) < size*.45: continue
            if .30 < k < .42: [plate(M, m2, Q, (u-.30*W/w, u+.30*W/w, v+(q*.16-.03)*H/h, v+(q*.16+.03)*H/h), thick, thick*.9, thick*.3) for q in (-1.5,-.5,.5,1.5)]
            elif .42 < k < .52: x, y = min(W, .9*s)*.5, min(H, .9*s)*.4; plate(M, m, Q, (u-x/w, u+x/w, v-y/h, v+y/h), thick, thick*.5, thick*.2); plate(M, 'strut', Q, (u-x*.4/w, u+x*.4/w, v-y*.12/h, v+y*.12/h), thick*1.5, thick*.4, thick*.1)

Euler_z = lambda s: Vector((0,-sin(math.radians(38)),cos(math.radians(38))))
# The two flying cranes come from one yard and share their construction. k is the size next to the big one. Arms, claws, hooks, pods and
# fans are built once at the origin; scripts/client/lifter.gd hangs copies of them on the machine and bends the arms to whatever they hold.
def lean(M, f, bevels=0.):
    """Fewer sides on everything round, one cut or none per edge, and small parts share the paint of large ones: a crane is drawn in many pieces."""
    same = dict(steel='strut', dark='strut', copper='gold', pit='strut'); add, lathe, ball, tube, box = M._add, M.lathe, M.ball, M.tube, M.box
    M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m if M.cur['name'] == 'body' else same.get(m, m), at, rot, bevel if bevel >= bevels else 0, 1, smooth)
    M.lathe = lambda m, at, prof, seg=32, **k: lathe(m, at, prof, max(6, round(seg*f)), **k); M.ball = lambda m, at, r, scale=(1,1,1), seg=24, **k: ball(m, at, r, scale, max(6, round(seg*f)), **k); M.tube = lambda m, pts, r, seg=10, r2=None: tube(m, pts, r, max(3, round(seg*f)), r2)
def crane_pod(M, k, L, W, R, C, n):
    """Lift housing: two fans in a row inside one faceted cowl. Nose to +Y."""
    import bmesh; rng = random.Random(3); at = [(-1.45,.84),(-.75,1.),(.65,.98),(1.75,.82)]; out = [(1,-.32),(1,.32),(.68,.70),(.13,1.),(-.13,1.),(-.68,.70),(-1,.32),(-1,-.32),(-.68,-.70),(-.13,-1.),(.13,-1.),(.68,-.70)]; M.part('pod', (0,0,0))
    P = [[Vector((x*W*f, y*L*(f**.35 if abs(y) < .9 else f**.12), (z*(1 if abs(y) < .9 else .36)-(.5 if abs(y) > .9 else 0))*k)) for x, y in out] for z, f in at]; far = [j for j in range(12) if abs(out[j][1]) < .9]
    for i in range(3):
        for j in range(12): split(M, 'armour2' if i == 0 else 'armour', 'armour2', Quad(P[i][j], P[i][(j+1) % 12], P[i+1][(j+1) % 12], P[i+1][j]), rng, 4.6*k**.45, .11*k**.7, .05*k**.7)
    for i, up in ((0, -1), (3, 1)):
        deck(M, 'armour2' if i == 0 else 'armour', [(P[i][j].x, P[i][j].y) for j in far], at[i][0]*k, [(c, R+.24*k) for c in C], up, n)
        for q in ((2,3,4,5), (8,9,10,11)): c = [P[i][j] for j in q]; Q = Quad(*(c if up > 0 else c[::-1])); split(M, 'armour2' if i == 0 else 'armour', 'armour2', Q, rng, 4.2*k**.45, .11*k**.7, .05*k**.7)
        for j in range(12): M.tube('gold' if i == 0 and out[j][1]*out[(j+1) % 12][1] > .2 else 'strut', [P[i][j], P[i][(j+1) % 12]], .10*k**.8, 5)
    bm = bmesh.new(); V = [[bm.verts.new(q*.985) for q in A] for A in P]   # wall behind the plates
    for a, b in zip(V, V[1:]): [bm.faces.new((a[j], a[(j+1) % 12], b[(j+1) % 12], b[j])) for j in range(12)]
    for A in (V[0], V[3]): [bm.faces.new([A[j] for j in q]) for q in ((2,3,4,5), (8,9,10,11))]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'strut', (0,0,0), (0,0,0), 0)
    for y in (-1, 1): foil(M, 'armour2', [((0,y*L*.70,1.75*k),(0,y*L*.96,.45*k),.34*k,(1,0,0)),((0,y*L*.78,2.55*k),(0,y*L*1.02,1.9*k),.08*k,(1,0,0))])   # keel fins
    for c in C:
        hoop(M, 'strut', (0,c,0), [(R+.05*k,-1.5*k),(R+.05*k,1.8*k),(R+.32*k,0)], n); hoop(M, 'gold', (0,c,1.8*k), [(R,-.05*k),(R+.20*k,.22*k),(R+.55*k,-.05*k)], n); hoop(M, 'armour', (0,c,-1.5*k), [(R-.02*k,.05*k),(R+.18*k,-.32*k),(R+.58*k,.05*k)], n)
        hoop(M, 'glow', (0,c,-1.05*k), [(R-.03*k,0),(R+.06*k,.08*k),(R-.03*k,.16*k)], n)
        for q in range(5): a = q/5*tau+.3; d = Vector((cos(a), sin(a), 0)); t = Vector((-sin(a), cos(a), 0)); o = Vector((0,c,-.95*k)); foil(M, 'armour2', [(o+d*.5*k-Vector((0,0,.55*k)), o+d*.5*k+Vector((0,0,.45*k)), .30*k, t), (o+d*(R+.1*k)-Vector((0,0,.30*k)), o+d*(R+.1*k)+Vector((0,0,.40*k)), .16*k, t)])
        M.lathe('armour', (0,c,-.95*k), [(.02,-.95*k),(.42*k,-.80*k),(.72*k,-.35*k),(.78*k,.20*k),(.60*k,.55*k)], 16); M.lathe('gold', (0,c,-.95*k), [(.735*k,-.20*k),(.80*k,-.18*k),(.80*k,-.06*k),(.75*k,-.04*k)], 16)
    # intake ridge between the fans, lamps under nose and tail, collar for the pylon on either side
    M.box('armour2', (0,0,1.75*k), (1.1*k,1.7*k,.5*k), taper=(.6,.7), bevel=.05*k, plain=True)
    for s in (-1, 1): M.lathe('strut', (s*W*.95,0,.05*k), [(1.05*k,0),(1.05*k,.45*k),(.80*k,.62*k),(.3*k,.62*k)], 16, rot=(0,s*90,0)); M.lathe('gold', (s*W*.95,0,.05*k), [(.82*k,.44*k),(.90*k,.46*k),(.90*k,.60*k),(.78*k,.64*k)], 16, rot=(0,s*90,0)); lamp(M, (s*W*.13,L*.93,-1.08*k), max(.10, .24*k)); M.ball('glow', (s*W*.93,-L*.33,-.95*k), max(.06,.10*k), seg=8)
    M.part('fan', (0,0,0)); M.lathe('strut', (0,0,-.18*k), [(.62*k,0),(.66*k,.1*k),(.60*k,.7*k),(.30*k,1.05*k),(.02,1.12*k)], 18); M.lathe('gold', (0,0,.12*k), [(.64*k,0),(.70*k,.03*k),(.70*k,.13*k),(.63*k,.16*k)], 18)
    for q in range(9):   # broad scimitars, twisted, tips swept back
        a = q/9*tau; E = []
        for r, w, sw, tw in ((.55*k,.95*k,0,52),(R*.35,1.15*k,.05,40),(R*.7,1.25*k,.16,27),(R*.985,.80*k,.34,18)):
            b = a-sw; d = Vector((cos(b), sin(b), 0)); t = Vector((-sin(b), cos(b), 0)); h = t*cos(math.radians(tw))*w/2-Vector((0,0,1))*sin(math.radians(tw))*w/2; o = d*r+Vector((0,0,.15*k)); E.append((o-h, o+h, .10*k*(1.2-r/R), t.cross(d)))
        foil(M, 'armour', E)
def crane_arm(M, k, A, B, rungs):
    """Thigh of length A, shin of length B, a claw of two talons and a thumb. All hang down from their joint, outside is +X."""
    z = lambda t, L: -t*L; T = math.degrees
    M.part('thigh', (0,0,0)); M.ball('strut', (0,0,0), .95*k, seg=16); limb(M, 'armour', [(-.4*k,.55*k,.70*k,0),(z(.22,A),.85*k,1.0*k,.08*k),(z(.70,A),.80*k,.92*k,.06*k),(-A+.5*k,.52*k,.66*k,0)], .05*k); limb(M, 'armour2', [(z(.28,A),.30*k,.70*k,.72*k),(z(.38,A),.34*k,.74*k,.80*k),(z(.66,A),.32*k,.66*k,.76*k),(z(.74,A),.26*k,.6*k,.66*k)], .03*k)
    for y in (-1, 1): ram(M, (-.35*k,y*.92*k,-.5*k), (-.40*k,y*.80*k,-A+.9*k), .17*k)
    M.lathe('strut', (0,-1.0*k,-A), [(.02,0),(.78*k,0),(.90*k,.12*k),(.90*k,1.88*k),(.78*k,2.0*k),(.02,2.0*k)], 18, rot=(-90,0,0)); [M.lathe('gold', (0,y*1.0*k,-A), [(.02,.02*k),(.50*k,.02*k),(.50*k,.10*k),(.30*k,.16*k),(.02,.16*k)], 14, rot=(-90*y,0,0)) for y in (-1, 1)]
    M.part('shin', (0,0,0)); limb(M, 'armour', [(.55*k,.30*k,.50*k,.10*k),(-.3*k,.72*k,.62*k,.12*k),(z(.16,B),.86*k,.84*k,.10*k),(z(.55,B),.58*k,.62*k,.02*k),(-B+1.0*k,.40*k,.46*k,0),(-B+.3*k,.34*k,.42*k,0)], .04*k)
    limb(M, 'armour2', [(z(.10,B),.22*k,.52*k,.88*k),(z(.18,B),.28*k,.60*k,.92*k),(z(.40,B),.24*k,.46*k,.72*k),(z(.47,B),.16*k,.36*k,.60*k)], .03*k); [M.tube('copper', [(-.62*k,y*.30*k,z(.07,B)),(-.92*k,y*.34*k,z(.17,B)),(-.62*k,y*.30*k,z(.55,B)),(-.42*k,y*.24*k,-B+.8*k)], .085*k, 6) for y in (-1, 1)]
    for t in (.52, .72): limb(M, 'gold', [(z(t,B)+.10*k,.66*k-.24*k*(t > .6),.70*k-.24*k*(t > .6),.02*k),(z(t,B)-.10*k,.66*k-.25*k*(t > .6),.70*k-.25*k*(t > .6),.02*k)])
    if rungs: ladder(M, (.78,0,z(.52,B)), (.56,0,-B+1.4), .42, side=(0,1,0)); lamp(M, (.75*k,-.72*k,z(.17,B)), .16, rot=(180,0,0)); M.ball('glow', (.62*k,.60*k,z(.30,B)), .09, seg=8)
    M.part('claw', (0,0,0)); M.lathe('strut', (0,-1.35*k,0), [(.02,0),(.50*k,0),(.60*k,.10*k),(.60*k,2.6*k),(.50*k,2.7*k),(.02,2.7*k)], 16, rot=(-90,0,0)); [M.lathe('gold', (0,y*1.35*k,0), [(.02,.01),(.34*k,.01),(.34*k,.10*k),(.02,.12*k)], 12, rot=(-90*y,0,0)) for y in (-1, 1)]
    def hook(m, y, pts, w):   # flat steel, cut to a curve, thick at the root
        n = len(pts); I, O = [], []
        for i, (x, h) in enumerate(pts): a, b = pts[max(i-1, 0)], pts[min(i+1, n-1)]; d = Vector((b[0]-a[0], 0, b[1]-a[1])).normalized(); q = Vector((-d.z, 0, d.x))*(.52-.42*i/(n-1))*k; p = Vector((x*k, y*k, h*k)); I.append(p+q); O.append(p-q)
        foil(M, m, [(a, b, w*k*(1-.55*i/(n-1)), Vector((0,1,0))) for i, (a, b) in enumerate(zip(I, O))])
    for y in (-1, 1): hook('armour', y*1.0, [(0,0),(.05,-.9),(-.15,-1.9),(-.75,-2.65),(-1.6,-2.95),(-2.5,-2.70)], .62); hook('gold', y*1.0, [(-1.55,-2.93),(-2.1,-2.88),(-2.75,-2.55)], .40)
    M.part('thumb', (0,0,0)); hook('armour2', 0, [(0,0),(-.7,.25),(-1.45,.05),(-2.0,-.45),(-2.25,-1.05)], .85); M.ball('strut', (0,0,0), .62*k, (1,.8,1), 14); hook('gold', 0, [(-1.95,-.38),(-2.2,-.8),(-2.32,-1.35)], .55)
def crane_hook(M, k):
    """Sheave block that closes on a hoist lug, and one metre of its rope."""
    M.part('hook', (0,0,0))
    for s in (-1, 1): M.poly('gold', [(-.62*k,-.45*k),(.62*k,-.45*k),(.85*k,.5*k),(.62*k,1.5*k),(-.62*k,1.5*k),(-.85*k,.5*k)], .14*k, (s*.38*k-.07*k,0,0), (90,0,90), .03*k); M.lathe('strut', (s*.45*k,0,0), [(.02,0),(.30*k,0),(.30*k,.12*k),(.02,.14*k)], 12, rot=(0,s*90,0))
    M.lathe('steel', (-.26*k,0,1.0*k), [(.02,0),(.62*k,0),(.62*k,.10*k),(.50*k,.16*k),(.50*k,.36*k),(.62*k,.42*k),(.62*k,.52*k),(.02,.52*k)], 18, rot=(0,90,0)); M.part('rope', (0,0,0)); [M.tube('strut', [(0,y*.5*k,0),(0,y*.5*k,-1)], .055*k**.5, 6) for y in (-1, 1)]
def crane_back(M, B, rng, size, thick, gap, skip=lambda i, j: False):
    B.core(M, 'pit', thick*.6)
    for i in range(B.n):
        for j in range(10):
            if not skip(i, j): split(M, 'armour' if j in (0,1,2,3,4) else 'armour2', 'hull2', B.cell(i, j), rng, size, thick, gap)
def crane_eye(M, B, cells, pane_, k, lit, rng):
    """Bug eyed glasshouse: flat facets cut into panes, a few of them lit from inside."""
    for i, js in cells:
        for j in js:
            Q = B.cell(i, j); w, h = Q.size(); a, b = max(1, round(w/pane_)), max(1, round(h/pane_))
            for p in range(a):
                for q in range(b): pane(M, 'glow' if rng.random() < lit else 'glass', Q, (p/a,(p+1)/a,q/b,(q+1)/b), .10*k**.4, 0, .05*k**.5, .02*k**.5)
            c = Q.c; [M.tube('armour', [c[u], c[v]], .11*k**.7, 5) for u, v in ((0,1),(1,2),(2,3),(3,0))]
@model
def airlifter(M):
    # carries the giants, 55 m from feelers to tail. An armoured spine with a wasp's tail and a glass head, four lift housings of two fans each, four arms
    M.flies = True; M.fine = 7.; lean(M, .6, .1); rng = random.Random(12); up = Vector((0,0,1)); 
    B = Facet([(-15.5,(1.0,-1.5),(2.0,-.9),(2.5,.6),(1.9,1.9),(.7,2.5)),(-12,(1.8,-2.5),(3.3,-1.6),(3.9,.5),(2.9,2.6),(1.1,3.5)),(-4,(1.9,-2.8),(3.5,-1.9),(4.2,.5),(3.2,2.9),(1.2,3.9)),(5,(1.9,-2.8),(3.5,-1.9),(4.2,.5),(3.2,2.9),(1.2,3.9)),(13.5,(1.7,-2.6),(3.2,-1.7),(3.9,.3),(2.9,2.4),(1.0,3.2)),(16.6,(1.2,-2.1),(2.3,-1.4),(2.8,.0),(2.1,1.6),(.7,2.2)),
        (17.6,(1.5,-2.9),(2.9,-2.0),(3.6,-.2),(2.8,1.6),(.9,2.3)),(21.0,(1.4,-3.1),(2.7,-2.2),(3.4,-.6),(2.5,1.0),(.7,1.6)),(24.2,(.9,-2.8),(1.8,-2.2),(2.3,-1.2),(1.6,-.1),(.45,.3)),(25.8,(.4,-2.4),(.8,-2.1),(1.0,-1.6),(.7,-1.1),(.2,-.9))])
    crane_back(M, B, rng, 3.7, .12, .06, lambda i, j: i in (6, 7) and j in (0,1,3,4,5,9)); crane_eye(M, B, [(6,(0,1,3,4,5,9)),(7,(0,1,3,4,5,9))], 1.15, 1, .13, rng)
    for i in (1, 2, 3, 4, 6): ring = [p+(p-Vector((0,p.y,.4))).normalized()*.10 for p in B.k[i]]; [M.tube('gold' if i in (1, 4) else 'strut', [ring[j], ring[(j+1) % 10]], .17, 6) for j in range(10)]
    # tail: armoured segments that climb a little, a fork of fins, a lamp
    n = 6; ys = [-15.2-14.5*(q/n)**.93 for q in range(n+1)]; rad = lambda y: 1.95-1.45*((-15.2-y)/14.5)**.85; zc = lambda y: .55+.0095*(y+15.2)**2
    def sec(y, r): z = zc(y); return (y, (r*.36,z-r*.92), (r*.80,z-r*.60), (r*1.04,z+r*.05), (r*.72,z+r*.66), (r*.26,z+r*1.0))
    M.tube('pit', [(0,y,zc(y)) for y in ys], 1.4, 10, .35)
    for a, b in zip(ys, ys[1:]):
        r0, r1 = rad(a), rad(b); T = Facet([sec(b+.2, r1*1.12), sec(a-.18, r0*.96)]); T.core(M, 'pit', .06); [pane(M, 'armour' if q < 5 else 'armour2', T.cell(0, q), (0,1,0,1), .05, 0, .08, .03) for q in range(10)]; foil(M, 'strut', [((0,a-.5,zc(a)+r0*.9),(0,b+.5,zc(b)+r1),.22,(1,0,0)),((0,a-1.4,zc(a)+r0+.40),(0,b+.55,zc(b)+r1+.25),.05,(1,0,0))]); ring = T.k[0]; [M.tube('gold', [ring[j], ring[(j+1) % 10]], .07, 5) for j in range(10)]
    e = zc(-29.7)
    for s in (-1, 1): foil(M, 'armour', [((s*.2,-26.0,e-.2),(s*.2,-29.6,e+.1),.34,up),((s*4.6,-29.2,e+2.0),(s*4.6,-31.2,e+2.1),.14,up),((s*5.7,-31.4,e+2.5),(s*5.7,-32.1,e+2.5),.04,up)]); foil(M, 'armour2', [((s*.15,-27.0,e-.3),(s*.15,-29.4,e-.1),.24,up),((s*2.2,-29.4,e-1.9),(s*2.2,-30.6,e-1.9),.05,up)])
    M.lathe('armour2', (0,-29.4,e), [(.52,0),(.50,.6),(.22,1.7),(.04,2.9)], 8, rot=(90,0,0)); M.ball('glow', (0,-29.9,e+.5), .13, (1,1.6,.6), 8)
    # back: walkway with rails, cooler, twin exhausts, mast. A person's size can be read from every rail
    M.box('strut', (0,1.2,3.86), (2.0,17.0,.22), bevel=.04, plain=True); [rail(M, [(s*.95,-7.2,4.08),(s*.95,9.6,4.08)], 1.05, step=3.4) for s in (-1, 1)]; [M.box('strut', (0,-6.6+i*1.55,4.08), (1.7,1.35,.03), bevel=0) for i in range(11)]
    for s in (-1, 1):
        for q in range(2): M.lathe('strut', (s*(1.35+.1*q),-8.2-2.1*q,2.9), [(.52,0),(.52,1.0),(.40,1.15),(.38,2.0),(.50,2.05),(.50,2.6),(.38,2.6),(.34,1.8)], 14, rot=(38,0,s*-8)); M.lathe('gold', Vector((s*(1.35+.1*q),-8.2-2.1*q,2.9))+Euler_z(s)*2.2, [(.50,0),(.56,.03),(.56,.16),(.50,.19)], 14, rot=(38,0,s*-8))
        for q in range(9): M.box('steel', (s*3.35,-1.9+q*.62,2.0), (1.15,.12,.9), rot=(0,s*-52,0), bevel=0)
        ladder(M, (s*4.42,3.4,-1.0), (s*3.0,3.4,3.7), .5, side=(0,1,0)); [M.tube('copper', [(s*(3.4+.0),-11.5,z),(s*(4.05),-9.5,z),(s*4.38,-4,z),(s*4.38,4.6,z),(s*4.1,12,z-.1)], .14, 7) for z in (-.35,-.72)]
        # neck gallery beside the head, feelers, landing lamps, chin winches
        [M.tube('strut', [(s*.75,24.9,-2.3),(s*.95,27.0,-2.9),(s*.7,30.2,-2.7)], .16, 7, .035)]; lamp(M, (s*1.25,24.9,-2.05), .30); lamp(M, (s*2.75,17.9,-2.35), .26); lamp(M, (s*3.0,13.0,3.0), .22)
        M.box('strut', (s*3.35,15.1,-1.95), (1.5,2.6,.16), bevel=.03, plain=True); rail(M, [(s*4.05,13.9,-1.79),(s*4.05,16.3,-1.79)], 1.05, step=1.2)
        # pylons: broad armoured roots that taper into the collar of the housing
        for y in (-12., 12.):
            foil(M, 'armour', [((s*3.2,y+3.4,.7),(s*3.2,y-3.4,.7),2.5,up),((s*7.4,y+2.3,.75),(s*7.4,y-2.3,.75),1.75,up),((s*12.3,y+1.25,.35),(s*12.3,y-1.25,.35),1.5,up)], .06)
            for sg in (-1, 1):   # plates on both slopes, top and bottom
                for y0, y1, z0, z1 in ((3.4,.8,0.,1.), (.8,-3.4,1.,0.)):
                    c = [Vector((s*x, y+yy*f, z+sg*(h*t+.02))) for x, f, z, h in ((3.9,.96,.7,1.2),(12.0,.40,.38,.74)) for yy, t in ((y0,z0),(y1,z1))]; Q = Quad(c[0], c[2], c[3], c[1]) if s*sg < 0 else Quad(c[2], c[0], c[1], c[3]); split(M, 'armour' if sg > 0 else 'armour2', 'hull2', Q, rng, 3.6, .09, .05)
            M.lathe('gold', (s*11.9,y,.35), [(.95,0),(1.08,.04),(1.08,.34),(.95,.38)], 18, rot=(0,s*90,0))
            for q in (-1, 1): ram(M, (s*3.9,y+q*2.4,-1.0), (s*11.2,y+q*1.0,-.45), .20)
            M.tube('strut', [(s*4.6,y,2.6),(s*11.5,y,1.75)], .04, 5); M.ball('glow', (s*8.2,y+1.6,1.05), .10, seg=8)
        for y in (-14.5, 15.0): M.lathe('armour2', (s*2.6,y,-1.1), [(1.5,0),(1.5,.9),(1.15,1.3),(.9,1.3)], 16, rot=(0,s*90,0)); M.lathe('gold', (s*3.45,y,-1.1), [(1.42,0),(1.56,.05),(1.56,.25),(1.42,.3)], 16, rot=(0,s*90,0))
        for y in (-13.6, -1.4): M.box('armour2', (s*3.1,y,-3.6), (1.7,2.3,1.9), taper=(1.1,1.1), bevel=.08, plain=True); M.lathe('steel', (s*3.1,y-1.0,-3.55), [(.02,0),(.95,0),(.95,.14),(.62,.2),(.62,1.8),(.95,1.86),(.95,2.0),(.02,2.0)], 18, rot=(-90,0,0)); M.lathe('gold', (s*3.1,y-1.02,-3.55), [(.02,-.12),(.42,-.12),(.42,0),(.02,0)], 14, rot=(-90,0,0))
    # belly: gangway hung between the winches with lamps under it
    M.box('strut', (0,.5,-4.05), (1.7,24.0,.16), bevel=.03, plain=True); [rail(M, [(s*.82,-11.2,-3.89),(s*.82,12.2,-3.89)], 1.0, step=3.4) for s in (-1, 1)]; [M.ball('glow', (0,-10.5+q*3.7,-4.10), .15, (1,1,.5), 8) for q in range(7)]
    M.tube('strut', [(0,-6.4,4.0),(0,-7.0,9.6)], .11, 7, .03); M.ball('glow', (0,-7.0,9.7), .13, seg=8); [M.tube('steel', [(-w,-6.7,z),(w,-6.7,z)], .03, 4) for w, z in ((.8,6.8),(.5,7.9))]
    M.lathe('hull2', (0,11.6,3.2), [(.55,0),(.55,.5),(.25,.6),(.25,1.0)], 14); M.ball('strut', (0,11.6,4.45), .55, seg=14); M.ball('glass', (0,11.9,4.5), .38, seg=12)
    M.lathe('strut', (0,25.7,-1.6), [(.85,0),(.62,.35),(.36,.8),(.05,1.0)], 14, rot=(-96,0,0)); M.lathe('gold', (0,25.75,-1.6), [(.80,.0),(.88,.05),(.86,.16),(.74,.2)], 14, rot=(-96,0,0)); crane_pod(M, 1., 11.3, 4.5, 3.05, (-3.45,3.45), 28); crane_arm(M, 1., 7.5, 15.5, True); crane_hook(M, 1.)

@model
def liftwing(M):
    # the small sister: one lift housing on each side, four arms that take a harvester by the edge of its shell
    M.flies = True; M.fine = 2.5; lean(M, .5, 1.); rng = random.Random(21); up = Vector((0,0,1)); k = .34
    B = Facet([(-4.4,(.26,-.42),(.52,-.26),(.66,.12),(.50,.48),(.18,.64)),(-3.2,(.48,-.68),(.86,-.44),(1.02,.10),(.78,.66),(.28,.90)),(1.6,(.50,-.72),(.90,-.46),(1.08,.10),(.82,.72),(.30,.98)),(3.6,(.42,-.66),(.76,-.42),(.92,.04),(.70,.58),(.24,.80)),
        (4.0,(.46,-.86),(.86,-.60),(1.08,-.04),(.84,.54),(.24,.76)),(5.1,(.42,-.90),(.80,-.64),(1.02,-.16),(.76,.34),(.18,.52)),(6.1,(.26,-.80),(.52,-.62),(.68,-.32),(.48,.02),(.12,.14)),(6.6,(.12,-.66),(.22,-.58),(.30,-.44),(.20,-.28),(.06,-.22))])
    crane_back(M, B, rng, 2.3, .04, .022, lambda i, j: i in (4, 5) and j in (0,1,3,4,5,9)); crane_eye(M, B, [(4,(0,1,3,4,5,9)),(5,(0,1,3,4,5,9))], .62, .3, .10, rng)
    for i in (1, 2, 3): ring = [p+(p-Vector((0,p.y,.1))).normalized()*.03 for p in B.k[i]]; [M.tube('gold' if i != 2 else 'strut', [ring[j], ring[(j+1) % 10]], .045, 5) for j in range(10)]
    n = 5; ys = [-4.3-3.9*(q/n)**.93 for q in range(n+1)]; rad = lambda y: .50-.36*((-4.3-y)/3.9)**.85; zc = lambda y: .12+.03*(y+4.3)**2
    def sec(y, r): z = zc(y); return (y, (r*.36,z-r*.92), (r*.80,z-r*.60), (r*1.04,z+r*.05), (r*.72,z+r*.66), (r*.26,z+r*1.0))
    M.tube('pit', [(0,y,zc(y)) for y in ys], .36, 8, .10)
    for a, b in zip(ys, ys[1:]): T = Facet([sec(b+.05, rad(b)*1.12), sec(a-.05, rad(a)*.96)]); T.core(M, 'pit', .015); [pane(M, 'armour' if q < 5 else 'armour2', T.cell(0, q), gap=.018, thick=.025, cham=.01) for q in range(10)]
    e = zc(-8.2)
    for s in (-1, 1):
        foil(M, 'armour', [((s*.06,-7.2,e-.05),(s*.06,-8.15,e),.10,up),((s*1.35,-8.1,e+.60),(s*1.35,-8.65,e+.62),.04,up),((s*1.65,-8.7,e+.74),(s*1.65,-8.9,e+.74),.012,up)])
        M.tube('strut', [(s*.20,6.4,-.62),(s*.26,7.0,-.78),(s*.18,7.9,-.72)], .04, 6, .012); lamp(M, (s*.36,6.35,-.58), .09); lamp(M, (s*.80,4.05,-.70), .08)
        foil(M, 'armour', [((s*.85,1.55,.16),(s*.85,-1.35,.16),.72,up),((s*2.0,1.0,.17),(s*2.0,-.8,.17),.52,up),((s*3.15,.52,.10),(s*3.15,-.32,.10),.44,up)], .02); M.lathe('gold', (s*3.02,.1,.10), [(.32,0),(.37,.02),(.37,.13),(.32,.15)], 14, rot=(0,s*90,0)); [ram(M, (s*.95,.1+q*.95,-.30), (s*2.9,.1+q*.36,-.12), .06) for q in (-1, 1)]
        for y in (-3.0, 2.5): M.lathe('armour2', (s*.62,y,-.30), [(.46,0),(.46,.26),(.36,.38),(.28,.38)], 14, rot=(0,s*90,0)); M.lathe('gold', (s*.86,y,-.30), [(.43,0),(.48,.02),(.48,.09),(.43,.11)], 14, rot=(0,s*90,0))
        for q in range(2): M.lathe('strut', (s*.42,-2.1-.65*q,.72), [(.17,0),(.17,.35),(.13,.40),(.12,.75),(.16,.78),(.16,.95),(.12,.95),(.11,.7)], 10, rot=(38,0,s*-8))
        M.tube('copper', [(s*.90,-3.0,-.16),(s*1.09,-1.6,-.16),(s*1.11,1.4,-.16),(s*.98,3.3,-.18)], .045, 6); rail(M, [(s*.27,-1.2,.98),(s*.27,2.9,.94)], .8, step=1.4)
    ladder(M, (1.14,2.05,-.30), (.62,2.05,.95), .40, side=(0,1,0)); M.tube('strut', [(0,-1.5,.95),(0,-1.65,2.5)], .025, 6, .01); M.ball('glow', (0,-1.65,2.52), .05, seg=8)
    [M.box('strut', (0,-2.3+q*1.5,-.86), (.7,.22,.20), bevel=.02) for q in range(4)]; [M.ball('glow', (0,-1.6+q*1.6,-.80), .07, (1,1,.5), 8) for q in range(3)]
    M.lathe('strut', (0,6.55,-.46), [(.25,0),(.18,.10),(.03,.26)], 14, rot=(-96,0,0)); crane_pod(M, k, 4.1, 1.55, 1.05, (-1.25,1.25), 15); crane_arm(M, k*.9, 2.6, 4.9, False)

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
    M.part('leaf', (0,0,0))   # a shutter. The shader pushes its slats up behind the lintel, see case 19 of clockwork()
    for i in range(12): z = .06+i*.205; M.box('hull' if i % 6 else 'copper', (0,.02,z), (1.50,.07,.185), bevel=.012); M.box('hull2', (0,.02,z+.185), (1.50,.045,.022), bevel=0)
    M.box('dark', (0,.02,.035), (1.50,.13,.07), bevel=.012); [M.box('hull2', (x,.02+s*.05,.72), (.05,.03,1.30), bevel=0) for x in (-.5,.5) for s in (-1,1)]; [M.box('glow', (0,.02+s*.045,1.50), (.34,.02,.035), bevel=0) for s in (-1,1)]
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

# ---------------------------------------------------------------- cockpits
# What a driver sees around him, in metres, floor at z = 0. scripts/client/cockpit.gd holds the eye and what every part does.
# Parts: n_ needle, l_ lever that tips forward and back, w_ wheel, p_ pedal, f_ column that fills, card compass, ball horizon, bob hangs. Dials look at `eye`.
import kit as _kit; _kit.COL.update(pane=(.7,.75,.75), tube=(.7,.8,.75), paper=(.8,.72,.55), enamel=(.9,.86,.75))
class Cab:
    def __init__(s, M, eye): s.M = M; s.eye = Vector(eye); s.focus = s.eye - Vector((0,1.1,0)); M.fine = .8; M.floor = .42; M.grime = .45
    def look(s, at): n = (s.focus-Vector(at)).normalized(); r = n.to_track_quat('Z','Y'); return n, r @ Vector((1,0,0)), r @ Vector((0,1,0)), tuple(math.degrees(a) for a in r.to_euler())
    def on(s, part, at=(0,0,0)): s.M.part(part, at) if part not in s.M.parts else setattr(s.M, 'cur', s.M.parts[part]); return s.M
    def body(s): s.M.cur = s.M.parts['body']; return s.M
    def flat(s, m, pts, to):
        """One sheet, seen from the side of `to`."""
        import bmesh; bm = bmesh.new(); pts = [Vector(p) for p in pts]; f = bm.faces.new([bm.verts.new(p) for p in pts]); f.normal_update()
        if f.normal.dot(Vector(to)-pts[0]) < 0: f.normal_flip()
        s.M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=False)
    def bar(s, m, a, b, w, h, up=(0,0,1), bevel=.006):
        """Beam from a to b, w across and h along `up`."""
        import bmesh; a, b, up = Vector(a), Vector(b), Vector(up); d = (b-a).normalized(); x = d.cross(up).normalized(); u = x.cross(d); bm = bmesh.new()
        R = [[bm.verts.new(p+x*w/2*i+u*h/2*j) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))] for p in (a, b)]
        for k in range(4): q = (k+1) % 4; bm.faces.new((R[0][k], R[0][q], R[1][q], R[1][k]))
        bm.faces.new(R[0][::-1]); bm.faces.new(R[1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); s.M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)
    def slab(s, m, pts, thick, to, bevel=.004):
        """Sheet with a body behind it, away from `to`."""
        import bmesh; pts = [Vector(p) for p in pts]; n = (pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized(); n = n if n.dot(Vector(to)-pts[0]) > 0 else -n; bm = bmesh.new(); A = [bm.verts.new(p) for p in pts]; B = [bm.verts.new(p-n*thick) for p in pts]; k = len(pts)
        bm.faces.new(A); bm.faces.new(B); [bm.faces.new((A[i], A[(i+1) % k], B[(i+1) % k], B[i])) for i in range(k)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); s.M._add(bm, m, (0,0,0), (0,0,0), bevel, 1, smooth=False)
    def rivets(s, a, b, n, to, r=.007, m='steel'):
        a, b = Vector(a), Vector(b); q = tuple(math.degrees(k) for k in Vector(to).to_track_quat('Z','Y').to_euler())
        for i in range(n): s.M.lathe(m, a.lerp(b, (i+.5)/n), [(r,0),(r*.7,r*.5),(.0001,r*.6)], 5, rot=q)
    SIGN = dict(   # what a dial tells, cut into a brass tag
        speed=[[(-.9,-.5),(-.2,0),(-.9,.5),(-.5,0)],[(-.1,-.5),(.6,0),(-.1,.5),(.3,0)]], hull=[[(-.8,-.5),(.8,-.5),(.8,.1),(.3,.1),(.3,.6),(-.3,.6),(-.3,.1),(-.8,.1)]], water=[[(0,.9),(.45,.0),(.45,-.35),(.2,-.7),(-.2,-.7),(-.45,-.35),(-.45,.0)]],
        spice=[[(-.9,-.5),(.9,-.5),(.35,.2),(.0,.6),(-.4,.1)]], power=[[(.25,.9),(-.5,-.1),(-.05,-.1),(-.3,-.9),(.5,.1),(.05,.1)]], alt=[[(-.8,-.7),(.8,-.7),(.8,-.5),(-.8,-.5)],[(0,.9),(.4,.2),(.12,.2),(.12,-.3),(-.12,-.3),(-.12,.2),(-.4,.2)]],
        climb=[[(0,.9),(.45,.25),(-.45,.25)],[(0,-.9),(.45,-.25),(-.45,-.25)]], load=[[(-.7,-.7),(.7,-.7),(.45,.2),(-.45,.2)],[(-.15,.3),(.15,.3),(.15,.8),(-.15,.8)]], worm=[[(-.9,-.6),(-.9,-.2),(-.4,.7),(.1,.7),(.5,-.1),(.9,-.1),(.9,-.5),(.3,-.5),(-.15,.3),(-.3,.3),(-.5,-.6)]])
    def dial(s, key, at, r, n=11, red=None, green=None, rim='gold', sign=True, sweep=135):
        """Enamel face, brass rim, needle as a part of its own. red, green: shares of the way round that are marked."""
        M = s.body(); at = Vector(at); f, x, y, rot = s.look(at); at = at+f*r*.42; f, x, y, rot = s.look(at); P = lambda a, q, h=.0025: at + (x*sin(a)+y*cos(a))*q*r + f*h; an = lambda t: math.radians(-sweep+2*sweep*t)
        M.lathe('hull2', at-f*.05, [(r*1.0,0),(r*1.06,.05)], 20, rot=rot); M.lathe(rim, at, [(r*1.06,-.012),(r*1.16,-.004),(r*1.16,.012),(r*1.06,.020),(r*.97,.016),(r*.95,.0),(r*1.06,-.012)], 22, rot=rot)
        s.flat('enamel', [P(k/24*tau, .97, .001) for k in range(24)], s.focus)
        for k in range(n):
            a = an(k/(n-1)); big = k % 2 == 0; w = (.030 if big else .015); d = .013*(1 if big else .6); q0, q1 = (.66 if big else .76), .88; s.flat('pit', [P(a-w/q0*.5, q0), P(a+w/q0*.5, q0), P(a+w/q1*.5, q1), P(a-w/q1*.5, q1)], s.focus)
        for span, m in ((red, 'oxide'), (green, 'brick')):
            if span:
                for k in range(5): a, b = an(span[0]+(span[1]-span[0])*k/5), an(span[0]+(span[1]-span[0])*(k+1)/5); s.flat(m, [P(a,.90,.002),P(b,.90,.002),P(b,.97,.002),P(a,.97,.002)], s.focus)
        if sign:
            for q in s.SIGN.get(key.split('_')[0], []): s.flat('pit', [at+x*p[0]*r*.20+y*(p[1]*r*.20-r*.46)+f*.0028 for p in q], s.focus)
        M = s.on('n_'+key, at+f*.008); s.flat('pit' if rim != 'steel' else 'oxide', [at+f*.008+x*q[0]*r+y*q[1]*r for q in ((-.055,-.24),(.055,-.24),(.030,.30),(.008,.84),(-.008,.84),(-.030,.30))], s.focus); M.lathe('gold', at+f*.007, [(r*.10,0),(r*.10,.005),(r*.04,.009),(.0001,.0095)], 10, rot=rot); s.body()
    def glass(s, key, a, h, r, rim='gold'):
        """Sight glass: a column rises in it."""
        M = s.body(); a = Vector(a); s.M.lathe(rim, a-Vector((0,0,.05)), [(r*1.5,0),(r*1.5,.03),(r*1.2,.04),(r*1.2,.06)], 14); s.M.lathe(rim, a+Vector((0,0,h-.01)), [(r*1.2,0),(r*1.2,.02),(r*1.5,.03),(r*1.5,.06),(.0001,.07)], 14)
        for k in range(3): t = k/3*tau+.55; s.M.tube('gold', [a+Vector((r*1.32*cos(t),r*1.32*sin(t),0)), a+Vector((r*1.32*cos(t),r*1.32*sin(t),h))], r*.11, 5)
        for k in range(1, 6): s.M.lathe('gold', a+Vector((0,0,h*k/6)), [(r*1.02,-.0015),(r*1.05,0),(r*1.02,.0015),(r*1.02,-.0015)], 12)
        s.on('f_'+key, a); s.M.lathe('spice', a, [(.0001,0),(r*.86,0),(r*.86,h),(.0001,h)], 12); s.on('tubes'); s.M.lathe('tube', a, [(r,0),(r,h)], 16); s.body()
    def seismo(s, at, w=.20, r=.055):
        """Paper on a drum and a pen that never lies still when something moves below."""
        M = s.body(); at = Vector(at); x = Vector((1,0,0)); s.M.box('hull2', at-Vector((0,0,r+.045)), (w+.10,.17,.03), bevel=.008)
        for q in (-1, 1): s.M.box('gold', at+x*q*(w/2+.022)-Vector((0,0,r+.02)), (.016,.10,r*2+.03), taper=(1,.5), bevel=.004); s.M.lathe('gold', at+x*q*(w/2+.03), [(.0001,-.012),(.020,-.012),(.020,.012),(.0001,.012)], 12, rot=(0,90,0))
        s.on('paper', at); s.M.lathe('paper', at, [(r,-w/2),(r,w/2)], 28, rot=(0,90,0)); s.on('pen', at+Vector((0,0,r+.045))); p = at+Vector((0,-r*.27,r*.97)); s.M.tube('steel', [p, p+Vector((0,-.006,.022)), at+Vector((0,0,r+.045))], .0028, 5); s.M.ball('pit', p, .005, seg=8); s.body(); s.M.tube('gold', [at+Vector((-w/2-.02,.0,r+.045)), at+Vector((w/2+.02,.0,r+.045))], .005, 6)
    def grip(s, a, b, r=.017, m='leather'): s.M.tube(m, [a, Vector(a).lerp(Vector(b), .5), b], r, 10)
    def horizon(s, at, r):
        """A weighted ball behind a ring. The ring turns with the machine, the ball does not."""
        M = s.body(); at = Vector(at); f, x, y, rot = s.look(at); s.M.lathe('gold', at+f*r*.35, [(r*1.0,-.02),(r*1.2,-.012),(r*1.2,.014),(r*1.08,.022),(r*.95,.012),(r*1.0,-.02)], 28, rot=rot); s.M.lathe('hull2', at-f*r*1.1, [(r*.5,0),(r*1.05,r*.6),(r*1.1,r*1.5)], 20, rot=rot)
        for q in (-1, 1): s.flat('oxide', [at+f*(r*1.03)+x*q*r*a+y*b*r for a, b in ((.25,-.035),(.86,-.035),(.86,.035),(.25,.035))], s.focus)
        s.flat('oxide', [at+f*(r*1.03)+(x*cos(k/8*tau)+y*sin(k/8*tau))*r*.06 for k in range(8)], s.focus)
        s.on('ball', at); s.M.ball('white', at, r, seg=24, cut=0); s.M.ball('copper', at, r, seg=24, rot=(180,0,0), cut=0); s.M.lathe('pit', at, [(r*1.004,-.0022),(r*1.012,0),(r*1.004,.0022)], 28)
        for t, w in ((.35,.5),(.7,.3),(-.35,.5),(-.7,.3)):
            for k in range(8): a = k/8*tau; q = lambda d, e: at+Vector((cos(a+d)*cos(e), sin(a+d)*cos(e), sin(e)))*r*1.006; s.flat('pit', [q(-w*.28,t-.012),q(w*.28,t-.012),q(w*.28,t+.012),q(-w*.28,t+.012)], at+(q(0,t)-at)*3)
        s.body()
    def compass(s, at, r):
        """A card that floats in a bowl and always points the same way."""
        M = s.body(); at = Vector(at); s.M.lathe('gold', at, [(r*.4,-r*1.0),(r*.95,-r*.55),(r*1.12,0),(r*1.18,.010),(r*1.06,.014),(r*1.03,-.004),(r*.9,-r*.5),(r*.4,-r*1.0)], 24); s.flat('pit', [at+Vector((cos(k/20*tau)*r,sin(k/20*tau)*r,-r*.30)) for k in range(20)], at+Vector((0,0,1))); s.M.box('oxide', at+Vector((0,r*1.03,-.006)), (.006,.016,.022), bevel=0)
        s.on('card', at); s.flat('enamel', [at+Vector((cos(k/24*tau)*r*.93,sin(k/24*tau)*r*.93,-r*.08)) for k in range(24)], at+Vector((0,0,1)))
        for k in range(16): a = k/16*tau; d = Vector((sin(a),cos(a),0)); o = Vector((cos(a),-sin(a),0)); l = .52 if k % 4 == 0 else (.66 if k % 2 == 0 else .78); h = Vector((0,0,-r*.08+.0015)); w = r*(.055 if k % 4 == 0 else .02); s.flat('oxide' if k == 0 else 'pit', [at+d*r*.88+o*w*(.2 if k % 4 == 0 else 1)+h, at+d*r*.88-o*w*(.2 if k % 4 == 0 else 1)+h, at+d*r*l-o*w+h, at+d*r*l+o*w+h], at+Vector((0,0,1)))
        s.body()
    def bob(s, at, l, kind=0):
        """Something small that hangs from the roof and swings."""
        s.on('bob', at); at = Vector(at); s.M.tube('leather', [at, at-Vector((0,0,l*.5)), at-Vector((0,0,l))], .0022, 5); e = at-Vector((0,0,l))
        if kind == 0: s.M.lathe('tooth', e, [(.0001,-.075),(.006,-.055),(.011,-.025),(.012,-.004),(.0001,.0)], 9, lobes=3, depth=.10); s.M.lathe('gold', e, [(.0125,-.012),(.015,-.008),(.0125,-.004)], 10)
        elif kind == 1: s.M.lathe('gold', e, [(.0001,-.07),(.010,-.045),(.018,-.018),(.016,-.006),(.006,.0),(.004,.012)], 14)
        else: [s.M.lathe('copper' if k % 2 else 'gold', e-Vector((0,0,.0045*k)), [(.004,0),(.020-.0015*k,0),(.020-.0015*k,.002),(.004,.002)], 14) for k in range(5)]
        s.body()
    def lamp(s, at, aim, r=.030):
        """A hooded dash lamp: warm wire in a brass shade."""
        d = Vector(aim).normalized(); rot = tuple(math.degrees(k) for k in d.to_track_quat('Z','Y').to_euler()); s.M.lathe('gold', at, [(r*.35,-r*.9),(r*.55,-r*.7),(r*1.15,r*.5),(r*1.08,r*.5),(r*.45,-r*.6)], 14, rot=rot); s.M.ball('glow', Vector(at)+d*r*.05, r*.34, seg=8)
    def caged(s, at, n, r=.045):
        """Bulkhead lamp behind wire."""
        n = Vector(n).normalized(); rot = tuple(math.degrees(k) for k in n.to_track_quat('Z','Y').to_euler()); at = Vector(at); s.M.lathe('hull2', at, [(r*1.5,0),(r*1.5,.012),(r*1.1,.022)], 16, rot=rot); s.M.ball('glow', at+n*.03, r*.72, (1,1,1), 10); s.M.lathe('gold', at+n*.04, [(r*1.06,-.004),(r*1.14,0),(r*1.06,.004)], 16, rot=rot); x = n.orthogonal().normalized(); y = n.cross(x)
        for k in range(3): t = k/3*pi; e = x*cos(t)+y*sin(t); s.M.tube('gold', [at+e*r*1.05+n*.015, at+e*r*.95+n*.055, at+n*.088, at-e*r*.95+n*.055, at-e*r*1.05+n*.015], .0035, 5)
    def valve(s, at, n, r=.07, m='oxide', part=None):
        n = Vector(n).normalized(); rot = tuple(math.degrees(k) for k in n.to_track_quat('Z','Y').to_euler()); at = Vector(at); s.M.tube('steel', [at-n*.10, at], .010, 7); x = n.orthogonal().normalized(); y = n.cross(x); R = [at+(x*cos(k/16*tau)*(1+.06*cos(5*k/16*tau))+y*sin(k/16*tau)*(1+.06*cos(5*k/16*tau)))*r for k in range(17)]; s.M.tube(m, R, r*.13, 7); [s.M.tube(m, [at-n*.004, at+(x*cos(k/5*tau)+y*sin(k/5*tau))*r], r*.10, 6) for k in range(5)]; s.M.lathe('steel', at, [(r*.2,-.01),(r*.2,.012),(.0001,.016)], 8, rot=rot)
    def pedals(s, x, y, z, d=.13):
        for q, k in ((-1,'l'),(1,'r')): at = Vector((x+q*d,y,z)); s.on('p_'+k, at); s.M.tube('steel', [at, at+Vector((0,-.05,.16))], .011, 6); s.bar('hull2', at+Vector((-.05,-.055,.17)), at+Vector((.05,-.055,.17)), .10, .014, (0,-.5,1)); [s.bar('rubber', at+Vector((-.045,-.055+o,.180+o*.4)), at+Vector((.045,-.055+o,.180+o*.4)), .010, .008, (0,-.5,1), .002) for o in (-.032,0,.032)]
        s.body(); s.M.tube('steel', [(x-d-.09,y,z),(x+d+.09,y,z)], .012, 7)
    def seat(s, y, z, w=.50, m='leather'):
        M = s.body(); s.M.box('hull2', (0,y,0), (.16,.20,z-.10), bevel=.01, plain=True); s.M.box('hull2', (0,y,z-.12), (w,.46,.04), bevel=.01, plain=True); [s.M.box(m, (0,y-.17+k*.113,z-.08), (w-.03,.106,.085), bevel=.03) for k in range(4)]; [s.M.box(m, (0,y-.30-.05*k,z+.04+k*.13), (w-.05,.085,.125), rot=(12,0,0), bevel=.03) for k in range(4)]; [s.M.tube('gold', [(q*w*.5,y-.24,z-.10),(q*w*.5,y-.34,z+.10),(q*w*.44,y-.50,z+.60)], .012, 7) for q in (-1,1)]
def cab_plate(C, m, x0, x1, z0, z1, y, to, thick=.03, axis='y'):
    f = (lambda a, z: (a,y,z)) if axis == 'y' else (lambda a, z: (y,a,z)); C.slab(m, [f(x0,z0),f(x1,z0),f(x1,z1),f(x0,z1)], thick, to)

@model
def cab_harvester(M):
    # a tight iron box on the back of a beetle: big round glasses, two long track levers, everything within reach
    C = Cab(M, (0,0,1.18)); E = C.eye; V = Vector; H = 1.58
    # shell: floor, roof, back wall with a hatch, low side walls
    C.slab('hull2', [(-1.28,-1.15,0),(1.28,-1.15,0),(1.28,1.0,0),(-1.28,1.0,0)], .05, E); [C.bar('steel', (-1.2,y*.13-.98,.012), (1.2,y*.13-.98,.012), .03, .02) for y in range(13)]
    C.slab('hull', [(-1.28,-1.15,H),(1.28,-1.15,H),(1.10,.66,H-.02),(-1.10,.66,H-.02)], .06, E); [C.bar('hull2', (x,-1.1,H-.03), (x*.92,.66,H-.045), .06, .05) for x in (-.62,.62)]; [C.bar('hull2', (-1.26,y,H-.03), (1.26,y,H-.03), .07, .05) for y in (-.55,.05)]
    cab_plate(C, 'armour_b', -1.28, 1.28, 0, H, -1.12, E); [C.bar('hull2', (s*1.27,-1.12,0), (s*1.27,-1.12,H), .10, .10, (0,1,0), .01) for s in (-1,1)]; C.slab('armour_c', [(-.36,-1.10,.12),(.36,-1.10,.12),(.36,-1.10,1.42),(-.36,-1.10,1.42)], .03, E); C.valve((0,-1.02,.85), (0,1,0), .11, 'gold'); [C.bar('steel', (-.42,-1.08,z), (-.28,-1.08,z), .05, .05) for z in (.4,1.15)]
    for s in (-1, 1):
        cab_plate(C, 'armour_b', -1.12, .50, 0, .74, s*1.28, E, axis='x'); cab_plate(C, 'armour_b', -1.12, -.42, .74, H, s*1.28, E, axis='x'); C.bar('hull2', (s*1.25,-1.1,.75), (s*1.25,.50,.75), .09, .05)
        # posts: rear of the side window, corner, front
        for a, b, w in (((s*1.26,-.42,.74),(s*1.22,-.42,H),.09), ((s*1.24,.44,.02),(s*1.08,.36,H),.085), ((s*.60,.84,.30),(s*.56,.64,H),.060)): C.bar('hull', a, b, w, w*.9, (0,1,0), .010)
        C.on('panes'); C.flat('pane', [(s*1.25,-.40,.77),(s*1.24,.44,.77),(s*1.10,.36,H-.05),(s*1.23,-.40,H-.05)], E); C.flat('pane', [(s*1.24,.46,.30),(s*.62,.84,.30),(s*.57,.65,H-.05),(s*1.09,.38,H-.05)], E); C.body()
        C.bar('hull', (s*1.25,.45,.28), (s*.55,.87,.28), .08, .09, (0,0,1), .01); C.slab('hull2', [(s*1.26,.46,0),(s*.55,.88,0),(s*.55,.88,.26),(s*1.26,.46,.26)], .03, E); C.bar('hull', (s*1.14,.36,H-.045), (s*.50,.66,H-.045), .07, .07); C.rivets((s*1.24,.40,.10), (s*1.10,.33,H-.1), 9, (-s*.6,-.8,0), .008)
        M.tube('copper', [(s*1.20,-1.08,H-.10),(s*1.20,-.45,H-.10),(s*1.17,.20,H-.10),(s*1.02,.36,H-.14),(s*1.07,.40,.60),(s*1.05,.46,.05)], .017, 8); M.tube('steel', [(s*1.21,-1.08,H-.15),(s*1.21,-.45,H-.15),(s*1.17,-.40,H-.25),(s*1.18,-.40,.80)], .010, 6)
        M.tube('leather', [(s*1.17,-.30,1.42),(s*1.12,-.20,1.34),(s*1.12,.02,1.34),(s*1.17,.12,1.42)], .013, 8)
    C.bar('hull', (-.60,.655,H-.04), (.60,.655,H-.04), .09, .075); C.on('panes'); C.flat('pane', [(-.58,.845,.70),(.58,.845,.70),(.54,.655,H-.06),(-.54,.655,H-.06)], E); C.body()
    C.slab('hull2', [(-.60,.88,0),(.60,.88,0),(.60,.88,.74),(-.60,.88,.74)], .04, E)
    # dash: a sloping iron face with a lip above it that keeps the sun off the glasses
    A = [(-.60,.40,.50),(.60,.40,.50),(.60,.70,.80),(-.60,.70,.80)]; C.slab('armour_a', A, .05, E); C.slab('hull2', [(-.60,.42,.10),(.60,.42,.10),(.60,.40,.50),(-.60,.40,.50)], .03, E); [C.slab('hull2', [(s*.60,.42,.10),(s*.60,.86,.10),(s*.60,.86,.80),(s*.60,.70,.80),(s*.60,.40,.50)], .012, (s*3,.5,.5)) for s in (-1,1)]
    C.bar('hull', (-.61,.735,.815), (.61,.735,.815), .12, .020, (0,.25,1), .006); C.bar('gold', (-.61,.670,.812), (.61,.670,.812), .010, .012); C.rivets((-.57,.415,.52), (.57,.415,.52), 14, (0,-.7,.7), .007); C.rivets((-.585,.42,.54), (-.585,.68,.79), 6, (0,-.7,.7), .007); C.rivets((.585,.42,.54), (.585,.68,.79), 6, (0,-.7,.7), .007)
    d = lambda x, t, o=.012: (x, .40+.30*t-o*.7, .50+.30*t+o*.7)
    C.dial('speed', d(-.115,.62), .088, 13, red=(.85,1)); C.dial('power', d(.115,.62), .088, 11, red=(.8,1)); C.dial('spice', d(-.30,.66), .058, 9); C.dial('hull', d(.30,.66), .058, 9, red=(0,.25)); C.dial('water', d(.42,.60), .036, 7, red=(0,.25), rim='steel')
    C.lamp((0,.655,.835), (0,-.5,-.75), .026); C.seismo((-.455,.735,.900), .17, .048); C.compass((.42,.735,.868), .046)
    # the hold, seen through glass on the right post
    C.glass('hold', (.640,.60,.80), .52, .033); M.tube('copper', [(.640,.60,.76),(.66,.66,.55),(.66,.80,.30)], .018, 8); M.tube('copper', [(.640,.60,1.38),(.640,.62,1.50),(.9,.56,1.53)], .014, 8)
    for s, k in ((-1,'left'),(1,'right')):   # one lever for each track
        P = V((s*.43,.34,.06)); C.on('l_'+k, P); M.tube('steel', [P, P+V((0,.02,.45)), P+V((0,.0,.70))], .013, 8); M.lathe('gold', P+V((0,.013,.52)), [(.017,0),(.021,.006),(.017,.012)], 10); C.grip(P+V((-.062,0,.725)), P+V((.062,0,.725)), .0175); M.lathe('gold', P+V((s*-.066,0,.725)), [(.0001,-.006),(.020,-.004),(.020,.004),(.0001,.006)], 10, rot=(0,90,0)); M.lathe('gold', P+V((s*.066,0,.725)), [(.0001,-.006),(.020,-.004),(.020,.004),(.0001,.006)], 10, rot=(0,90,0)); M.tube('gold', [P+V((s*.03,-.028,.70)), P+V((s*.02,-.028,.60)), P+V((0,-.012,.50))], .005, 5); C.body(); M.box('hull2', P-V((0,0,.06)), (.10,.24,.05), bevel=.01); M.tube('steel', [P+V((-.05,0,0)), P+V((.05,0,0))], .016, 8)
    P = V((.60,.14,.30)); C.body(); M.box('armour_c', (.66,.14,0), (.20,.30,.30), bevel=.02, plain=True); C.bar('pit', P+V((.03,-.10,.004)), P+V((.03,.10,.004)), .02, .006); C.on('l_dig', P+V((.03,0,0))); M.tube('steel', [P+V((.03,0,-.02)), P+V((.03,0,.30))], .012, 7); M.ball('oxide', P+V((.03,0,.33)), .034, seg=14); C.body(); C.valve((-.70,.30,.62), (.35,-.6,.6), .06); C.valve((-.86,.24,.55), (.35,-.6,.6), .045, 'gold'); M.tube('copper', [(-.72,.34,.55),(-.80,.42,.35),(-.80,.45,0)], .016, 7); M.tube('copper', [(-.88,.28,.49),(-.95,.36,.30),(-.95,.4,0)], .012, 7)
    C.pedals(0, .58, .05); C.seat(-.16, .42); C.caged((0,-.40,H-.055), (0,0,-1), .05); C.bob((-.40,.56,H-.08), .13); C.lamp((.50,.60,1.48), (.15,-.1,-.9), .02)
    for x in (-.9,.9): M.box('hull', (x,-.95,0), (.5,.28,.45), bevel=.02, plain=True); M.box('leather', (x,-.95,.45), (.44,.24,.12), bevel=.04)

@model
def cab_behemoth(M):
    # a bunker in the brow, right over the drum: armour as thick as a hand, slits instead of windows, a ship's wheel, columns of spice
    C = Cab(M, (0,0,1.62)); E = C.eye; V = Vector; H = 2.18; F = 1.02; Z0, Z1 = 1.24, 2.02
    C.slab('hull2', [(-2.3,-2.7,0),(2.3,-2.7,0),(2.3,1.3,0),(-2.3,1.3,0)], .06, E); [C.bar('steel', (-2.1,-2.45+k*.24,.014), (2.1,-2.45+k*.24,.014), .035, .02) for k in range(15)]; C.slab('armour_b', [(-2.4,-2.8,H),(2.4,-2.8,H),(2.4,1.3,H),(-2.4,1.3,H)], .10, E); [C.bar('hull2', (-2.18,y,H-.06), (2.18,y,H-.06), .12, .12) for y in (-1.9,-1.0,-.1)]; [C.bar('hull2', (x,-2.5,H-.05), (x,.95,H-.05), .10, .09) for x in (-1.25,1.25)]
    # front: three slits in a wall of .26, the sill and the brow slope away outside so that you can look down
    def wall(p, q, slits, zs=(Z0,Z1), t=.24):   # p, q: ends at the inner side. slits: shares along it
        p, q = V(p), V(q); d = (q-p).normalized(); L = (q-p).length; o = V((d.y,-d.x,0)); o = o if (E-p).dot(o) < 0 else -o; at = lambda u, z, k=0: p+d*u+V((0,0,z))+o*k; z0, z1 = zs; edges = [0]+[v for a, b in slits for v in (a, b)]+[L]
        C.slab('armour_b', [at(0,0),at(L,0),at(L,z0),at(0,z0)], .05, E); C.slab('armour_b', [at(0,z1),at(L,z1),at(L,H),at(0,H)], .05, E); C.slab('armour_a', [at(0,z0),at(L,z0),at(L,z0-.10,t),at(0,z0-.10,t)], .03, at(L/2,(z0+z1)/2,t/2)); C.slab('armour_a', [at(0,z1),at(L,z1),at(L,z1+.05,t),at(0,z1+.05,t)], .03, at(L/2,(z0+z1)/2,t/2))
        for a, b in zip(edges[::2], edges[1::2]):
            C.slab('armour_b', [at(a,z0-.01),at(b,z0-.01),at(b,z1+.01),at(a,z1+.01)], .05, E)
            for u, e in ((a, -1), (b, 1)):
                if .001 < u < L-.001: C.slab('armour_a', [at(u,z0),at(u,z1),at(u-e*.03,z1+.05,t),at(u-e*.03,z0-.10,t)], .02, at(u+e*.5,(z0+z1)/2,t/2))
        for a, b in slits:
            C.on('panes'); C.flat('pane', [at(a+.03,z0-.04,t*.6),at(b-.03,z0-.04,t*.6),at(b-.03,z1+.03,t*.6),at(a+.03,z1+.03,t*.6)], E); C.body(); [C.bar('gold', at(a,z,-.008), at(b,z,-.008), .014, .022, (0,0,1), .003) for z in (z0-.012,z1+.012)]; n = max(3, int((b-a)/.22)); C.rivets(at(a,z0-.055,-.002), at(b,z0-.055,-.002), n, -o, .011); C.rivets(at(a,z1+.055,-.002), at(b,z1+.055,-.002), n, -o, .011)
        return at
    wall((-1.05,F,0), (1.05,F,0), [(.10,2.0)]); wall((-2.2,.32,0), (-1.05,F,0), [(.14,1.24)]); wall((1.05,F,0), (2.2,.32,0), [(.106,1.206)]); wall((-2.2,-2.6,0), (-2.2,.32,0), []); wall((2.2,.32,0), (2.2,-2.6,0), []); wall((2.2,-2.6,0), (-2.2,-2.6,0), [])
    [C.bar('hull', (s*2.17,-2.57,0), (s*2.17,-2.57,H), .16, .16, (0,1,0), .015) for s in (-1,1)]; [C.bar('hull2', (s*2.13,-1.15,0), (s*2.13,-1.15,H), .16, .10, (0,1,0), .015) for s in (-1,1)]
    [C.bar('hull', (s*1.05,F-.01,0), (s*1.05,F-.01,H), .13, .10, (0,1,0), .015) for s in (-1,1)]; [C.bar('hull', (s*2.17,.31,0), (s*2.17,.31,H), .12, .12, (0,1,0), .015) for s in (-1,1)]
    C.slab('armour_c', [(-.40,-2.56,.10),(.40,-2.56,.10),(.40,-2.56,1.95),(-.40,-2.56,1.95)], .05, E); C.valve((0,-2.46,1.05), (0,1,0), .17, 'gold')
    # desk under the sill
    C.slab('armour_a', [(-1.02,.60,.90),(1.02,.60,.90),(1.02,.99,1.17),(-1.02,.99,1.17)], .05, E); C.slab('hull2', [(-1.02,.62,.0),(1.02,.62,.0),(1.02,.60,.90),(-1.02,.60,.90)], .04, E); C.bar('gold', (-1.03,.592,.905), (1.03,.592,.905), .022, .03); [C.slab('hull2', [(s*1.02,.62,0),(s*1.02,1.0,0),(s*1.02,.99,1.17),(s*1.02,.60,.90)], .02, (s*3,.7,.7)) for s in (-1,1)]; C.rivets((-1.0,.98,1.165), (1.0,.98,1.165), 22, (0,-.5,.8), .009)
    d = lambda x, t: (x, .60+.39*t-.008, .90+.27*t+.013)
    C.dial('speed', d(-.40,.55), .100, 11, red=(.85,1)); C.dial('power', d(.40,.55), .100, 11, red=(.82,1)); C.dial('hull', d(-.65,.55), .080, 9, red=(0,.25)); C.dial('spice', d(.65,.55), .080, 9); C.dial('water', d(.86,.55), .052, 7, red=(0,.25), rim='steel'); C.compass((0,.90,1.205), .075); C.seismo((-.83,.86,1.225), .24, .062)
    C.lamp((-.49,.93,1.24), (0,-.55,-.7), .032); C.lamp((.49,.93,1.24), (0,-.55,-.7), .032)
    # the wheel on its stand
    W = V((0,.44,.965)); n = V((0,-.88,.47)).normalized(); x = V((1,0,0)); y = n.cross(x); M.box('hull2', (0,.57,0), (.22,.20,.86), taper=(.7,.7), bevel=.02, plain=True); M.lathe('gold', W-n*.02, [(.05,-.16),(.06,-.10),(.045,-.02)], 16, rot=(62,0,0)); C.on('w_steer', W); R = lambda a, r, h=0: W+(x*sin(a)+y*cos(a))*r+n*h
    M.tube('leather', [R(k/32*tau,.30) for k in range(33)], .019, 9); M.tube('gold', [R(k/28*tau,.245) for k in range(29)], .007, 6); M.lathe('gold', W, [(.0001,-.03),(.055,-.03),(.055,.02),(.03,.035),(.0001,.04)], 16, rot=(62,0,0))
    for k in range(8): a = k/8*tau; M.tube('steel', [R(a,.05),R(a,.30)], .010, 7); M.tube('leather' if k else 'oxide', [R(a,.31),R(a,.35),R(a,.385)], .012, 8, .015)
    C.body()
    # telegraph for the engines: a drum on a pillar, the handle runs over its face
    P = V((.66,.30,.98)); M.lathe('gold', P*V((1,1,0)), [(.13,0),(.13,.03),(.055,.06),(.050,.80),(.08,.84)], 18); M.lathe('gold', P-V((.055,0,0)), [(.0001,0),(.155,0),(.155,.11),(.0001,.11)], 28, rot=(0,90,0)); C.flat('enamel', [P+V((-.057,.14*cos(k/24*tau),.14*sin(k/24*tau))) for k in range(24)], P+V((-1,0,0)))
    for k in range(7): a = (k-3)*.42; q = lambda r, e: P+V((-.0585,sin(a+e)*r,cos(a+e)*r)); C.flat('oxide' if k == 6 else 'pit', [q(.085,-.03),q(.085,.03),q(.128,.03),q(.128,-.03)], P+V((-1,0,0)))
    C.on('l_throttle', P); M.tube('gold', [P+V((-.075,0,0)), P+V((-.075,0,.20))], .012, 7); C.grip(P+V((-.13,0,.215)), P+V((-.01,0,.215)), .017); M.lathe('gold', P+V((-.08,0,0)), [(.0001,-.015),(.030,-.012),(.030,.012),(.0001,.015)], 12, rot=(0,90,0)); C.body()
    P = V((.92,.28,.62)); M.box('armour_c', P-V((0,0,.62)), (.24,.44,.62), bevel=.025, plain=True); C.on('l_dig', P); M.tube('steel', [P-V((0,0,.02)), P+V((0,0,.40))], .018, 8); M.ball('oxide', P+V((0,0,.44)), .048, seg=14); C.body()
    # the hold in two columns, fed from the roof
    for k, xx in enumerate((-1.36,-1.14)): C.glass('hold' if k == 0 else 'hold2', (xx,.34+.12*k,.70), .95, .060); M.tube('copper', [(xx,.34+.12*k,1.72),(xx,.34+.12*k,2.1)], .035, 10); M.tube('copper', [(xx,.34+.12*k,.66),(xx,.34+.12*k,.0)], .040, 10)
    # speaking tubes, pipes, a table with a chart, lamps
    for s, xx in ((-1,-.72),(1,.80)): M.tube('gold', [(xx,.93,H-.05),(xx,.90,1.98),(xx,.84,1.93)], .016, 8); M.lathe('gold', (xx,.845,1.935), [(.016,0),(.022,.02),(.050,.055),(.055,.058),(.018,.012),(.016,0)], 14, rot=(62,0,0))
    for s in (-1, 1): M.tube('copper', [(s*1.9,-2.5,H-.16),(s*1.9,.18,H-.16),(s*1.02,.86,H-.13),(0,.88,H-.13)], .032, 9); M.tube('steel', [(s*1.78,-2.5,H-.15),(s*1.78,.12,H-.15),(s*1.0,.76,H-.13)], .018, 7)
    M.box('hull2', (-1.5,-1.5,0), (1.0,1.2,.88), bevel=.03, plain=True); M.box('leather', (-1.5,-1.5,.88), (1.06,1.26,.03), bevel=.01); C.flat('enamel', [(-1.9,-2.0,.915),(-1.12,-1.94,.915),(-1.10,-1.05,.915),(-1.88,-1.0,.915)], E); M.lathe('gold', (-1.3,-1.2,.915), [(.0001,0),(.06,0),(.06,.03),(.05,.035),(.0001,.035)], 18)
    C.seat(-.62, .80, .56); C.caged((-1.0,-.55,H-.02), (0,0,-1), .06); C.caged((1.0,-.55,H-.02), (0,0,-1), .06); C.bob((.52,.66,H-.06), .17, 1); C.valve((1.62,.52,1.02), (-.6,-.7,.3), .10); C.valve((-1.72,.44,1.06), (.6,-.7,.3), .08, 'gold'); C.pedals(0, .54, .06, .16)

@model
def cab_leviathan(M):
    # the gallery of a moving refinery: a wide curved window, copper everywhere, boiler glasses, a tram driver's wheel on a column
    C = Cab(M, (0,0,1.62)); M.fine = 1.7; E = C.eye; V = Vector; H = 2.32; W = 4.3; Z0, Z1 = .96, 2.10; f = lambda x: 1.20-(14-math.sqrt(196-x*x))*1.0
    xs = [-W,-3.4,-2.5,-1.62,-.76,.76,1.62,2.5,3.4,W]; P = lambda x, z, k=0: V((x, f(x)+k-(z-Z0)*.16, z))
    C.slab('hull2', [(-W,-3.2,0),(W,-3.2,0),(W,1.25,0),(-W,1.25,0)], .06, E); [C.bar('steel', (-W,-3.05+k*.30,.014), (W,-3.05+k*.30,.014), .04, .02) for k in range(14)]
    for a, b in zip(xs, xs[1:]):
        C.slab('hull2', [P(a,0),P(b,0),P(b,Z0),P(a,Z0)], .06, E); C.slab('hull', [P(a,Z1),P(b,Z1),P(b,H),P(a,H)], .05, E); C.bar('copper', P(a,Z0,-.01), P(b,Z0,-.01), .07, .045, (0,0,1), .012); C.bar('copper', P(a,Z1,-.01), P(b,Z1,-.01), .06, .05, (0,0,1), .012); C.on('panes'); C.flat('pane', [P(a+.02,Z0+.02,.02),P(b-.02,Z0+.02,.02),P(b-.02,Z1-.02,.02),P(a+.02,Z1-.02,.02)], E); C.body(); n = max(2, int((b-a)/.24)); C.rivets(P(a,Z0-.07,-.004), P(b,Z0-.07,-.004), n, (0,-1,0), .011)
    for x in xs[1:-1]:
        big = abs(x) < 1; C.bar('hull' if big else 'hull2', P(x,Z0-.02,-.01), P(x,Z1+.02,-.01), .065 if big else .05, .075, (0,1,0), .012); C.bar('gold', P(x,Z0,-.052), P(x,Z1,-.052), .016, .010, (0,1,0))
        # ribs of the roof spring from the posts and arch back
        M.tube('hull', [P(x,Z1,-.03), P(x,H-.10,-.12), V((x*.99,f(x)-.62,H-.03)), V((x*.98,-1.2,H-.02)), V((x*.98,-3.1,H-.02))], .040, 8)
    C.slab('hull2', [(-W,-3.2,H),(W,-3.2,H),(W,1.25,H),(-W,1.25,H)], .08, E); cab_plate(C, 'armour_b', -W, W, 0, H, -3.15, E); [C.bar('hull2', (s*(W-.02),-3.15,0), (s*(W-.02),-3.15,H), .14, .14, (0,1,0), .01) for s in (-1,1)]; [C.bar('hull2', (s*(W-.02),f(W)-.02,0), (s*(W-.02),f(W)-.02,H), .16, .14, (0,1,0), .01) for s in (-1,1)]
    for s in (-1, 1):
        cab_plate(C, 'hull2', -3.2, f(W)+.22, 0, .9, s*W, E, axis='x'); C.bar('hull2', (s*(W-.02),-3.2,.03), (s*(W-.02),f(W)+.2,.03), .14, .12, (0,0,1), .01); C.bar('hull2', (s*(W-.02),-3.2,.90), (s*(W-.02),f(W),.90), .10, .10, (0,0,1), .01); C.bar('hull2', (s*(W-.02),-3.2,H-.04), (s*(W-.02),f(W)+.1,H-.04), .12, .10, (0,0,1), .01); cab_plate(C, 'hull2', -3.2, f(W)+.05, 2.0, H, s*W, E, axis='x')
        for y0, y1 in ((-3.2,-2.7),(-1.7,-1.5),(-.5,f(W)+.05)): cab_plate(C, 'hull2', y0, y1, .9, 2.0, s*W, E, axis='x')
        C.on('panes'); [C.flat('pane', [(s*(W+.02),y,.9),(s*(W+.02),y+1.0,.9),(s*(W+.02),y+1.0,2.0),(s*(W+.02),y,2.0)], E) for y in (-2.7,-1.5)]; C.body()
        # boilers against the back wall, with a peephole into the fire
        for k, x in enumerate((1.5,2.6)): M.lathe('copper' if k == 0 else 'hull2', (s*x,-2.55,.12), [(.0001,-.1),(.44,-.1),(.46,0),(.46,1.35),(.40,1.62),(.20,1.78),(.0001,1.80)], 18); [M.lathe('gold', (s*x,-2.55,z), [(.46,0),(.485,.01),(.485,.05),(.46,.06)], 18) for z in (.35,.95,1.42)]; M.lathe('hull2', (s*x,-2.10,.72), [(.0001,0),(.11,0),(.13,.02),(.13,.05),(.08,.055),(.08,.03)], 18, rot=(-90,0,0)); M.lathe('glow', (s*x,-2.075,.72), [(.0001,.0),(.078,.0)], 14, rot=(-90,0,0)) if k else None; M.tube('copper', [(s*x,-2.55,1.88),(s*x,-2.5,H-.12),(s*(x+.1),-1.6,H-.12),(s*(x+.1),.55,H-.12)], .045, 9)
        for q, r, m in ((.95,.028,'steel'),(1.10,.036,'copper'),(1.25,.022,'copper')): M.tube(m, [(s*q,-3.1,H-.13),(s*q,.30,H-.13),(s*q,.74,H-.22),(s*q,.80+f(q)-1.20,H-.46-.02) if q > 1 else (s*q,.92,H-.20)], r, 8)
        C.caged((s*.9,-.7,H-.03), (0,0,-1), .06)
    # the instrument stand: a curved copper hood on two legs, kept low
    D = lambda x, t, o=.0: V((x, .52+.30*t-(x*x)*.16, .95+.21*t)) + V((0,-.59,.81))*o
    q = [-.92,-.46,0,.46,.92]; [C.slab('copper', [D(a,0),D(b,0),D(b,1),D(a,1)], .05, E) for a, b in zip(q, q[1:])]; [C.slab('hull2', [D(a,0)-V((0,0,.95)),D(b,0)-V((0,0,.95)),D(b,0),D(a,0)], .03, E) for a, b in zip(q, q[1:])]; [C.bar('gold', D(a,1), D(b,1), .03, .03) for a, b in zip(q, q[1:])]; [C.bar('gold', D(a,0), D(b,0), .02, .03) for a, b in zip(q, q[1:])]; [C.slab('hull2', [D(s*.92,0)-V((0,0,.95)),D(s*.92,1)-V((0,0,1.16)),D(s*.92,1),D(s*.92,0)], .02, (s*3,.5,.7)) for s in (-1,1)]
    d = lambda x, t: tuple(D(x, t, .016))
    C.dial('speed', d(-.26,.55), .095, 13, red=(.85,1)); C.dial('power', d(.26,.55), .095, 11, red=(.8,1), green=(.35,.6)); C.dial('spice', d(-.50,.55), .070, 9); C.dial('hull', d(.50,.55), .070, 9, red=(0,.25)); C.dial('load', d(-.70,.5), .052, 7, red=(.85,1)); C.dial('water', d(.70,.5), .052, 7, red=(0,.25), rim='steel'); C.seismo((0,.80,1.225), .26, .050)
    [C.lamp((s*.40,.80,1.21), (-s*.3,-.6,-.7), .030) for s in (-1,1)]
    # steering column with a flat wheel, like on a tram
    S = V((0,.40,.95)); n = V((0,-.42,.91)).normalized(); x = V((1,0,0)); y = n.cross(x); rot = (24.8,0,0); M.lathe('gold', S, [(.10,-.95),(.10,-.90),(.040,-.86),(.036,-.10),(.055,-.06),(.055,-.02)], 16, rot=rot); C.on('w_steer', S); R = lambda a, r, h=0: S+(x*sin(a)+y*cos(a))*r+n*h
    M.tube('gold', [R(k/32*tau,.21) for k in range(33)], .015, 9); M.lathe('gold', S, [(.0001,-.015),(.045,-.015),(.05,.01),(.02,.03),(.0001,.034)], 16, rot=rot); [M.tube('steel', [R(k/3*tau+pi/3,.04),R(k/3*tau+pi/3,.21)], .010, 7) for k in range(3)]; [M.lathe('leather', R(-s*pi/2,.21), [(.0001,-.03),(.017,-.03),(.020,.0),(.021,.06),(.013,.085),(.0001,.088)], 12, rot=rot) for s in (-1,1)]; C.body()
    # regulator: a long lever over a toothed arc
    A = V((.46,.26,.70)); [C.bar('gold', A+V((.03,sin(a)*.17,cos(a)*.17)), A+V((.03,sin(a+.2)*.17,cos(a+.2)*.17)), .012, .03, (0,0,1), .002) for a in (-.8,-.6,-.4,-.2,0,.2,.4,.6)]; C.bar('hull2', A-V((0,0,.70)), A-V((0,0,.02)), .10, .14, (0,1,0), .012); C.on('l_throttle', A); M.tube('steel', [A, A+V((0,0,.40))], .014, 8); C.grip(A+V((0,0,.38)), A+V((0,0,.52)), .020); M.ball('gold', A+V((0,0,.535)), .024, seg=12); C.body()
    B = V((-.60,.22,.62)); M.box('hull2', B-V((0,0,.62)), (.20,.34,.60), bevel=.02, plain=True); C.on('l_dig', B); M.tube('steel', [B, B+V((0,0,.38))], .016, 8); M.ball('oxide', B+V((0,0,.42)), .042, seg=14); C.body()
    # what the refinery on board does: three glasses and the wheels that feed them
    for k, (key, xx) in enumerate((('hold',1.12),('hold2',1.29),('hold3',1.46))): yy = .72-.05*k; C.glass(key, (xx,yy,.98), .74, .050); M.tube('copper', [(xx,yy,1.78),(xx,yy-.02,H-.12)], .020, 8); M.tube('copper', [(xx,yy,.94),(xx,yy,.0)], .026, 8); C.valve((xx,yy-.11,.74), (0,-1,.25), .055, 'oxide' if k != 1 else 'gold')
    C.bar('hull2', (1.02,.72,.90), (1.56,.58,.90), .12, .05); C.valve((-1.25,.72,1.18), (.4,-.9,.2), .12); C.valve((-1.55,.60,1.02), (.4,-.9,.2), .085, 'gold'); M.tube('copper', [(-1.27,.80,1.17),(-1.35,.98,.8),(-1.35,.95,0)], .03, 9)
    M.tube('gold', [(-1.0,.95,H-.12),(-1.0,.90,1.95),(-1.0,.84,1.90)], .014, 8); M.lathe('gold', (-1.0,.845,1.905), [(.014,0),(.02,.02),(.045,.05),(.05,.053),(.016,.01),(.014,0)], 14, rot=(62,0,0))
    C.seat(-.52, .82, .54); C.bob((-.62,.74,H-.10), .20, 2); C.pedals(0, .56, .06, .15)

@model
def cab_thopter(M):
    # the head of a dragonfly: thin ribs, glass all round and under the feet, one stick, hardly anything in the way
    C = Cab(M, (0,2.34,2.20)); E = C.eye; V = Vector; M.fine = .45   # in the machine's own coordinates, on its own facets
    K = [(1.55,(.30,1.27),(.64,1.46),(.86,2.00),(.70,2.64),(.26,2.94)),(2.15,(.28,1.25),(.62,1.42),(.90,1.94),(.73,2.55),(.23,2.84)),(3.05,(.25,1.21),(.58,1.36),(.89,1.80),(.69,2.37),(.18,2.65)),(3.95,(.19,1.23),(.46,1.33),(.71,1.66),(.53,2.06),(.13,2.26)),(4.65,(.13,1.30),(.31,1.37),(.48,1.57),(.35,1.82),(.09,1.93)),(5.0,(.06,1.40),(.13,1.43),(.20,1.52),(.14,1.62),(.04,1.66))]
    B = Facet(K); glass = lambda i, j: i in (1,2,3) and (j not in (6,7,8) or i in (2,3))
    for i in range(5):
        for j in range(10):
            q = B.cell(i, j).c
            if glass(i, j): C.on('panes'); C.flat('pane', q, E); C.body()
            else:   # skin with a quilted lining
                c = sum(q, V())/4; C.slab('armour2' if i == 4 or j > 5 else 'quilt', q, .02, E); C.flat('armour', [p+(p-V((0,c.y,2)))*.03 for p in q], c+(c-V((0,c.y,2)))*3)
    C.slab('armour2', [p*1.0 for p in B.k[5]], .02, E); [M.tube('blade', [B.k[4][j], B.k[5][j]], .020, 6, .014) for j in range(10)]; [M.tube('blade', [B.k[5][j], B.k[5][(j+1) % 10]], .016, 6) for j in range(10)]
    # ribs: the strong ones follow the facets, fine veins branch between them
    for i in (1,2,3,4): r = B.k[i]; [M.tube('blade', [r[j], r[(j+1) % 10]], .017 if i > 1 else .030, 6) for j in range(10)]; [M.ball('blade', p, .024 if i > 1 else .036, seg=8) for p in r]
    for i in (1,2,3):
        a, b = B.k[i], B.k[i+1]; [M.tube('blade', [a[j], b[j]], .015, 6, .012) for j in range(10)]
        for j in (0,1,3,4,5,9):
            m0, m1 = a[j].lerp(a[(j+1) % 10], .5), b[j].lerp(b[(j+1) % 10], .5); e0, e1 = a[j].lerp(b[j], .5), a[(j+1) % 10].lerp(b[(j+1) % 10], .5); c = (m0+m1)/2
            if i < 3: M.tube('dark', [e0, c, e1], .0055, 5)
            M.tube('dark', [m0, c], .0055, 5) if i == 1 and j in (0,4) else (M.tube('dark', [c, m1], .0055, 5) if i > 1 else None)
    # floor of slats over the belly, a frame behind the seat
    for k in range(7): y = 1.65+k*.14; C.bar('hull2', (-.52,y,1.42), (.52,y,1.42), .09, .02)
    for s in (-1,1): C.bar('strut', (s*.24,1.6,1.405), (s*.24,3.95,1.36), .035, .035); C.bar('strut', (s*.50,1.6,1.45), (s*.44,3.05,1.42), .03, .05); M.tube('strut', [(s*.62,1.62,1.5),(s*.80,1.62,2.0),(s*.66,1.62,2.56),(s*.24,1.62,2.86)], .032, 8)
    C.slab('armour2', [(-.84,1.60,1.98),(-.60,1.60,1.44),(.60,1.60,1.44),(.84,1.60,1.98),(.68,1.60,2.62),(.25,1.60,2.92),(-.25,1.60,2.92),(-.68,1.60,2.62)], .03, E); [C.bar('strut', (-.7,1.61,z), (.7,1.61,z), .03, .04) for z in (1.8,2.4)]
    # one slim stem with the instruments of the air
    T = V((0,3.02,1.83)); M.tube('strut', [(0,3.30,1.36),(0,3.26,1.60),(0,3.12,1.80)], .030, 8, .022); C.slab('hull2', [(-.21,2.985,1.735),(.21,2.985,1.735),(.17,3.07,1.885),(-.17,3.07,1.885)], .045, E, .015); M.tube('gold', [(-.215,2.98,1.732),(.215,2.98,1.732),(.172,3.068,1.892),(-.172,3.068,1.892),(-.215,2.98,1.732)], .006, 6)
    C.horizon((0,3.015,1.835), .062); C.dial('speed', (-.125,3.005,1.822), .043, 9, red=(.88,1)); C.dial('alt', (.125,3.005,1.822), .043, 11, red=(0,.12)); C.compass((0,3.09,1.945), .036)
    for s, k in ((-1,'climb'),(1,'hull')): C.dial(k, (s*.255,2.99,1.775), .031, 7, red=(0,.25) if k == 'hull' else None, rim='steel')
    C.lamp((.0,3.075,1.905), (0,-.75,-.6), .014)
    # stick, lift lever, pedals on the frame over the glass
    P = V((0,2.80,1.44)); M.lathe('rubber', P, [(.055,-.02),(.050,.0),(.036,.02),(.040,.035),(.026,.05),(.014,.06)], 12); C.on('l_stick', P); M.tube('steel', [P, P+V((0,-.03,.17)), P+V((0,-.01,.28))], .011, 7); C.grip(P+V((0,-.012,.25)), P+V((0,.004,.40)), .019); M.ball('oxide', P+V((0,.010,.402)), .010, seg=8); C.body()
    P = V((-.42,2.42,1.52)); M.box('hull2', P-V((0,0,.08)), (.07,.20,.09), bevel=.01); C.on('l_lift', P); M.tube('steel', [P, P+V((.0,.26,.10))], .012, 7); C.grip(P+V((0,.22,.085)), P+V((0,.40,.155)), .019); M.lathe('gold', P+V((0,.205,.079)), [(.0001,-.006),(.024,-.004),(.024,.004),(.0001,.006)], 10, rot=(-68,0,0)); C.body()
    C.pedals(0, 3.35, 1.40, .13); C.seat(2.10, 1.66, .46); C.bob((.0,2.62,2.70), .10); C.glass('water', (.52,2.62,1.62), .26, .018)
    [M.tube('leather', [(s*.60,2.05,2.60),(s*.55,2.18,2.50),(s*.55,2.36,2.48),(s*.60,2.50,2.54)], .010, 7) for s in (-1,1)]; hose(M, (.46,1.65,2.3), (.55,2.45,1.60), .05, .012); hose(M, (-.46,1.65,2.2), (-.46,2.3,1.55), .05, .010)

@model
def cab_airlifter(M):
    # a glass hall as wide as a house. The pilot hangs in the middle of it on a gangway, with nothing below but the load
    s0 = 1.25; Z = 5.0; C = Cab(M, (0,25.0,Z-.30)); E = C.eye; V = Vector; M.fine = 1.4   # the machine's own coordinates, 1.25 times, 5 m up
    K = [(17.6,(1.5,-2.9),(2.9,-2.0),(3.6,-.2),(2.8,1.6),(.9,2.3)),(21.0,(1.4,-3.1),(2.7,-2.2),(3.4,-.6),(2.5,1.0),(.7,1.6)),(24.2,(.9,-2.8),(1.8,-2.2),(2.3,-1.2),(1.6,-.1),(.45,.3)),(25.8,(.4,-2.4),(.8,-2.1),(1.0,-1.6),(.7,-1.1),(.2,-.9))]
    B = Facet([(y*s0,)+tuple((x*s0, z*s0+Z) for x, z in r) for y, *r in K])
    for i in range(3):
        for j in range(10): C.on('panes'); C.flat('pane', B.cell(i, j).c, E); C.body()
    c = V((0,25.8*s0,Z-1.75*s0)); C.slab('armour', B.k[3], .05, E)
    for i in range(4): r = B.k[i]; [C.bar('strut', r[j], r[(j+1) % 10], .16 if i else .30, .20 if i else .34, r[j]-V((0,r[j].y,Z-.4)), .02) for j in range(10)]; [C.bar('gold', r[j]*.985+V((0,r[j].y*.015,Z*.015)), r[(j+1) % 10]*.985+V((0,r[j].y*.015,Z*.015)), .05, .03, r[j]-V((0,r[j].y,Z-.4)), .004) for j in range(10)] if i == 1 else None
    for i in range(3):
        a, b = B.k[i], B.k[i+1]; n = (3,3,2)[i]
        for j in range(10):
            k = (j+1) % 10; C.bar('strut', a[j], b[j], .11, .15, a[j]-V((0,a[j].y,Z-.4)), .015)
            for q in range(1, n): C.bar('dark', a[j].lerp(b[j], q/n), a[k].lerp(b[k], q/n), .045, .07, a[j]-V((0,a[j].y,Z-.4)), .006)
            if (a[k]-a[j]).length > 1.9: C.bar('dark', a[j].lerp(a[k], .5), b[j].lerp(b[k], .5), .045, .07, a[j]-V((0,a[j].y,Z-.4)), .006)
    # the back wall: a round door and the frames of the neck
    r = B.k[0]; C.slab('hull2', r, .10, E); [C.bar('hull', V((-3.9,22.06,Z+z)), V((3.9,22.06,Z+z)), .10, .16) for z in (-1.7,.9)]; M.lathe('hull', (0,22.05,Z-.55), [(.0001,.0),(.86,.0),(.98,.04),(1.02,.10),(.90,.14),(.86,.05)], 28, rot=(-90,0,0)); C.valve((0,22.35,Z-.55), (0,1,0), .30, 'gold'); [C.caged((s*1.35,22.1,Z+.15), (0,1,0), .09) for s in (-1,1)]
    # gangway of grating up to the seat, two arms carry the pedals beyond it
    F = Z-1.62
    for s in (-1, 1):
        C.bar('strut', (s*.62,22.0,F-.06), (s*.62,25.12,F-.06), .07, .16); rail(M, [(s*.62,22.1,F),(s*.62,24.35,F)], .95, step=1.1); C.bar('strut', (s*.30,25.0,F-.05), (s*.24,25.95,F+.12), .05, .07); M.tube('steel', [(s*.62,25.1,F-.05),(s*2.6,26.2,F-.7)], .022, 7); M.tube('steel', [(s*.62,24.2,F),(s*1.9,24.0,Z+2.0)], .022, 7)
    [C.bar('hull2', (-.60,22.05+k*.115,F), (.60,22.05+k*.115,F), .05, .018) for k in range(27)]
    # seat with side desks: engines on the right, hooks on the left
    M.box('hull2', (0,24.80,F), (.20,.26,.62), bevel=.02, plain=True); M.cur = M.parts['body']; o = F; [M.box('leather', (0,24.63+k*.118,o+.62), (.50,.110,.09), bevel=.03) for k in range(4)]; [M.box('leather', (0,24.50-.05*k,o+.76+k*.14), (.48,.09,.135), rot=(12,0,0), bevel=.03) for k in range(5)]
    for s in (-1, 1): M.box('armour_c' if s < 0 else 'hull', (s*.48,25.02,F+.02), (.24,.70,.76), taper=(1,1), bevel=.025, plain=True); C.bar('gold', (s*.36,24.68,F+.79), (s*.36,25.37,F+.79), .012, .02); C.rivets((s*.355,24.70,F+.70), (s*.355,25.35,F+.70), 10, (-s,0,0), .007)
    for k in range(4): P = V((.415+.044*k,25.16,F+.78)); C.on('l_engine%d' % k, P); C.bar('steel', P-V((0,0,.02)), P+V((0,0,.13)), .010, .022, (0,1,0), .002); M.lathe('leather' if k % 3 else 'oxide', P+V((-.018,0,.145)), [(.0001,0),(.017,0),(.017,.036),(.0001,.036)], 10, rot=(0,90,0)); C.body(); C.bar('pit', P+V((0,-.10,.003)), P+V((0,.10,.003)), .014, .004)
    P = V((-.48,25.12,F+.78)); C.on('l_hook', P); M.tube('steel', [P-V((0,0,.02)), P+V((0,0,.20))], .014, 7); C.grip(P+V((-.065,0,.215)), P+V((.065,0,.215)), .018, 'oxide'); C.body(); C.valve((-.50,24.80,F+.86), (0,0,1), .075, 'gold')
    # a bow of brass in front carries the glasses and the wheel, thin, so that the floor stays open
    q = [V((-.62,25.10,Z-.86)), V((-.50,25.62,Z-.74)), V((-.25,25.82,Z-.70)), V((.25,25.82,Z-.70)), V((.50,25.62,Z-.74)), V((.62,25.10,Z-.86))]; M.tube('gold', q, .020, 9); M.tube('strut', [(0,25.95,F+.12),(0,25.98,Z-1.1),(0,25.84,Z-.72)], .026, 8)
    C.horizon((0,25.80,Z-.66), .105); C.dial('alt', (-.235,25.79,Z-.655), .078, 11, red=(0,.10)); C.dial('speed', (.235,25.79,Z-.655), .078, 9, red=(.88,1)); C.dial('climb', (-.405,25.72,Z-.68), .058, 9); C.dial('load', (.405,25.72,Z-.68), .058, 7, red=(.85,1)); C.dial('hull', (.545,25.60,Z-.71), .044, 7, red=(0,.25), rim='steel'); C.dial('water', (-.545,25.60,Z-.71), .044, 7, red=(0,.25), rim='steel'); C.compass((0,25.84,Z-.500), .060); [C.lamp((s*.32,25.86,Z-.545), (0,-.7,-.7), .024) for s in (-1,1)]
    S = V((0,25.60,Z-.83)); n = V((0,-.90,.43)).normalized(); x = V((1,0,0)); y = n.cross(x); M.tube('steel', [S-n*.02, V((0,25.86,Z-.98))], .018, 8); C.on('w_steer', S); R = lambda a, r: S+(x*sin(a)+y*cos(a))*r
    M.tube('leather', [R(math.radians(a), .20) for a in range(-160,-34,14)], .018, 9); M.tube('leather', [R(math.radians(a), .20) for a in range(160,34,-14)], .018, 9); M.tube('gold', [R(math.radians(-160),.20), S+y*-.10, R(math.radians(160),.20)], .012, 8); M.tube('gold', [R(math.radians(-90),.20), S, R(math.radians(90),.20)], .013, 8); M.lathe('gold', S, [(.0001,-.02),(.04,-.02),(.04,.02),(.0001,.028)], 14, rot=(64,0,0)); C.body()
    C.pedals(0, 25.90, F+.12, .17); C.bob((.40,25.62,Z+.55), .28, 1); M.tube('steel', [(.40,25.62,Z+.55),(.40,25.62,Z+1.45)], .006, 5); C.glass('hold', (-.80,24.98,F+.40), .70, .045)

@model
def cab_hand(M):
    # the driver's own gloves and sleeves. A glove holds a bar along x that runs through the origin, the wrist comes in from behind
    M.fine = .06; M.floor = .25; V = Vector
    for s, k in ((-1,'l'),(1,'r')):
        M.part('glove_'+k, (0,0,0)); r = .030
        for f in range(4):   # over the bar and round it
            x = s*(-.036+f*.0245); l = (.92,1.0,.96,.82)[f]; q = [V((x*.95,-.062,.030)), V((x,-.026,.040)), V((x,.008,.036*l+.002)), V((x,.031,.012)), V((x,.026,-.016)), V((x*.98,.004,-.030*l))]; M.tube('leather', q, .0125*(.95 if f == 3 else 1), 9, .0105); M.ball('leather', q[1], .0145, seg=9); M.ball('leather', q[-1], .0108, seg=8)
        M.box('leather', (0,-.080,.008), (.094,.075,.040), taper=(.94,.92), bevel=.016); M.tube('leather', [V((-s*.040,-.085,.010)), V((-s*.056,-.045,.000)), V((-s*.050,-.012,-.022)), V((-s*.028,.012,-.034))], .0150, 9, .0115); M.ball('leather', (-s*.028,.012,-.034), .0118, seg=8)
        M.box('armour2', (0,-.074,.046), (.066,.040,.008), taper=(.9,.85), rot=(4,0,0), bevel=.003); [M.lathe('gold', (s*(-.024+.048*q),-.074,.054), [(.004,0),(.003,.003),(.0001,.004)], 8) for q in (0,1)]
        M.lathe('leather', (0,-.105,.020), [(.040,-.010),(.034,.012),(.043,.050),(.050,.085),(.047,.090),(.040,.08)], 16, rot=(90,0,0)); M.lathe('gold', (0,-.128,.020), [(.0365,0),(.0385,.002),(.0385,.010),(.0365,.012)], 16, rot=(90,0,0))
        M.part('sleeve_'+k, (0,0,0)); M.lathe('cloth2', (0,0,0), [(.036,.0),(.041,.03),(.043,.10),(.052,.24),(.058,.40),(.0001,.44)], 16, rot=(90,0,0), wild=.007, grain=9); [M.lathe('leather', (0,-y,0), [(a,0),(a+.003,.004),(a+.003,.018),(a,.022)], 16, rot=(90,0,0)) for y, a in ((.05,.044),(.19,.050))]

# ---------------------------------------------------------------- stations: where people work with their hands. One family: battered stone, a brass instrument, an amber lamp
import bmesh
def basin(M, c, r, h, m='stone'):
    """A round stone table with a rim, open on top."""
    x, y, z = c; M.lathe('concrete2', (x,y,z), [(r*.62,0),(r*.50,h*.30),(r*.52,h*.62),(r*.90,h*.86),(r*.90,h-.10),(.01,h-.10)], 28)
    plates(M, m, Drum((x,y,z), [(r*.98,h*.70),(r*1.04,h*.80),(r*1.04,h),(r*.88,h),(r*.86,h-.09)]), [i/10 for i in range(11)], [0,2,4], .012, -.05, .06, .012, 2, 1, jitter=.008); M.lathe('copper', (x,y,z), [(r*1.045,h*.86),(r*1.065,h*.87),(r*1.065,h*.92),(r*1.045,h*.93)], 40)
def slates(M, x, y, z, n, w=.30, seed=1, m='hull'):
    """A row of tablets and rolls on a shelf."""
    rr = random.Random(seed); u = 0.
    for i in range(n):
        t = rr.uniform(.05,.10); h = rr.uniform(.24,.38)
        if rr.random() < .3: M.cyl('copper', (x+u+.05,y-w*.4,z+.05), .05, w*.9, seg=10, rot=(-90,0,0), bevel=.01); u += .13; continue
        M.box(m if rr.random() < .6 else 'hull2', (x+u+t/2,y,z), (t,w,h), rot=(0,rr.uniform(-3,7),0), bevel=.012); u += t+.03
@model
def study(M):
    # the research station: a leaning wall of slates round a table on which sand draws what the crew does not know yet
    M.fine = .55; plinth(M, 4, .22); M.box('concrete2', (0,0,-1.4), (3.6,3.6,1.0), bevel=0, plain=True)
    mass(M, (0,-1.30,.2), (1.80,.46), (1.52,.30), 2.55, dict(front=[0,.2,.8,1],back=4,left=1,right=1), [0,.30,.92,1], {('front',1,1):'dark',('back',1,1):'vent',('back',2,1):'vent'}, thick=.24, seed=21, post=.30, crown=.16)
    for z in (.98,1.46,1.94): M.box('hull2', (0,-1.02,z), (2.12,.34,.045), bevel=.01, plain=True)
    slates(M, -.98, -1.02, 1.025, 9, .26, 3); slates(M, .15, -1.02, 1.025, 7, .26, 5); slates(M, -.98, -1.02, 1.505, 12, .26, 7); slates(M, .55, -1.02, 1.505, 4, .26, 9); M.box('glow', (0,-.90,2.52), (1.9,.05,.045), bevel=0)
    for s in (-1,1):   # wings that lean in and carry the lintel
        slab(M, 'stone', s*1.56, .42, [(-1.5,.2),(.30,.2),(.12,1.0),(-.42,2.2),(-.62,2.72),(-1.5,2.72)], .045); slab(M, 'concrete2', s*1.56, .50, [(-1.4,.12),(.42,.12),(.36,.42),(-1.4,.42)], .03); M.box('glow', (s*1.34,-.10,.98), (.02,.24,.05), bevel=0)
    slab(M, 'stone', 0, 3.5, [(-1.5,2.70),(-.40,2.70),(-.30,2.92),(-.62,3.10),(-1.5,3.10)], .05); [M.box('dark', (x,-.33,2.76), (.36,.05,.12), bevel=.01) for x in (-1.1,0,1.1)]
    basin(M, (0,.52,.2), 1.02, .82); M.lathe('concrete2', (0,.52,.16), [(1.30,0),(1.30,.08),(1.16,.14),(.4,.14)], 28)
    # the reading desk on the right, a lens on an arm on the left
    frustum(M, 'stone', (1.42,1.22), (.24,.22), (.16,.15), .2, 1.05, .03); M.box('hull', (1.42,1.24,1.05), (.62,.50,.05), rot=(-20,0,-14), bevel=.015); M.box('white', (1.42,1.25,1.105), (.42,.34,.02), rot=(-20,0,-14), bevel=.004); M.box('copper', (1.40,1.47,1.01), (.60,.04,.06), rot=(-20,0,-14), bevel=.01); wheel(M, (1.62,1.02,.72), .11, (90,0,-14))
    M.lathe('copper', (-1.44,1.18,.2), [(.20,0),(.21,.05),(.09,.12),(.06,.95),(.10,1.0),(.10,1.08),(.02,1.10)], 18); M.tube('copper', [(-1.44,1.18,1.25),(-1.40,1.12,1.62),(-1.05,.92,1.86),(-.72,.76,1.80)], .032, 9); M.lathe('copper', (-.66,.72,1.74), [(.20,-.03),(.23,0),(.20,.03),(.17,.0),(.20,-.03)], 24, rot=(0,18,0)); M.lathe('glass', (-.66,.72,1.74), [(.01,-.02),(.17,-.005),(.17,.005),(.01,.02)], 20, rot=(0,18,0)); lamp(M, (-1.38,1.12,1.40), .075, 'copper')
    pipe(M, 'copper', [(-1.05,-.8,.35),(-1.05,.1,.35),(-.62,.34,.55)], .045, 8); pipe(M, 'copper', [(1.05,-.8,.35),(1.05,.1,.35),(.62,.34,.55)], .045, 8); M.tube('steel', [(1.2,-1.4,3.1),(1.2,-1.4,4.7)], .02, 6); M.ball('glow', (1.2,-1.4,4.72), .045, seg=8); M.lathe('copper', (-.9,-1.2,3.1), [(.26,0),(.28,.05),(.10,.12),(.05,.34)], 18)
    M.part('sand', (0,.52,.95)); N = 22; bm = bmesh.new(); V = {}
    for i in range(N+1):
        for j in range(N+1):
            x, y = -1+2*i/N, -1+2*j/N; k = max(abs(x),abs(y)); l = math.hypot(x,y); f = .89*(k/l if l > 1e-6 else 0); x, y = x*f, y*f; q = max(0, 1-(math.hypot(x,y)/.89)**4); V[i,j] = bm.verts.new((x, .52+y, .955+.055*q*(1+sin(x*7+sin(y*4)*1.3))+.05*q*max(0,cos(x*2.1-y*1.4))))
    for i in range(N):
        for j in range(N): bm.faces.new((V[i,j],V[i+1,j],V[i+1,j+1],V[i,j+1]))
    M._add(bm, 'spice', (0,0,0), (0,0,0), 0)
    M.part('orrery', (0,.52,1.0)); M.lathe('copper', (0,.52,.98), [(.09,0),(.10,.04),(.035,.10),(.03,.86),(.07,.90),(.07,.98),(.01,1.0)], 14); M.ball('gold', (0,.52,2.04), .105, seg=18)
    for r, z, t, a, b in ((.40,1.55,14,.4,.055),(.62,1.42,-9,2.6,.075),(.82,1.66,6,4.4,.045)):
        rot = Euler((math.radians(t),0,a)).to_matrix(); c = Vector((0,.52,z)); M.tube('copper', [c+rot @ Vector((r*cos(tau*i/36),r*sin(tau*i/36),0)) for i in range(37)], .012, 5); [M.tube('copper', [c, c+rot @ Vector((r*q,0,0))], .010, 5) for q in (-1,1)]; M.ball('gold', c+rot @ Vector((r,0,0)), b, seg=14); M.ball('hull2', c+rot @ Vector((0,r,0)), b*.6, seg=10)
@model
def garage(M):
    # a vault long enough for a whole harvester, between buttressed walls, with a gate of slats that folds up under the lintel
    M.fine = 1.25; plinth(M, 12, .16); M.box('concrete2', (0,0,-1.9), (11.4,11.4,1.4), bevel=0, plain=True); M.box('dark', (0,-.1,.13), (7.5,11.2,.06), bevel=0, plain=True); [M.box('hull2', (x,-.1,.17), (.75,11.0,.05), bevel=.01, plain=True) for x in (-2.3,2.3)]
    H = 4.25; A, B = 4.35, 4.05
    for s in (-1,1):
        side = 'right' if s > 0 else 'left'
        mass(M, (s*4.78,-.55,.14), (1.06,5.05), (.72,4.95), H, dict(front=1,back=1,left=7,right=7), [0,.34,.70,1], {(side,2,1):'slit',(side,4,1):'slit',(side,1,2):'vent',(side,5,2):'vent',(side,6,0):'door'}, thick=.22, seed=31+s, post=.30, crown=.14)
        for y in (-4.6,-2.2,.2,2.6): frustum(M, 'stone', (s*5.70,y), (.24,.34), (.12,.22), .12, 3.7, .04, (-s*.34,0)); M.box('concrete2', (s*5.32,y,3.75), (.52,.60,.34), taper=(.7,.8), bevel=.03)
        # the portal: a leaning jamb on each side
        mass(M, (s*4.74,5.30,.14), (1.12,.56), (.74,.42), 8.2, 1, [0,.22,.44,.64,.84,1], {('front',0,3):'dark',(side,0,2):'slit'}, thick=.20, seed=36+s, post=.30, crown=0)
        [M.box('gold' if j % 2 else 'dark', (s*3.68,5.80,.30+j*.34), (.10,.06,.30), rot=(0,s*2.2,0), bevel=0) for j in range(8)]; lamp(M, (s*4.30,5.92,6.55), .20); M.box('hull2', (s*3.72,5.05,.14), (.16,.5,7.1), bevel=.02, plain=True); M.box('glow', (s*3.46,-.4,.62), (.05,9.4,.07), bevel=0); M.box('hull2', (s*3.56,-.4,3.5), (.22,10.2,.34), bevel=.02, plain=True)
    # the vault: rows of slabs between five ribs
    P = lambda u, v, o=0.: Vector(((A+.35+o)*cos(pi*u), -5.65+v*10.7, .14+H+(B+.35+o)*sin(pi*u))); us = [.035,.13,.24,.355,.47,.53,.645,.76,.87,.965]
    bm = bmesh.new(); W = []; K = 28
    for r, z0 in ((A,B),(A+.36,B+.36)): W.append([[bm.verts.new((r*cos(pi*i/K), y, .14+H+z0*sin(pi*i/K))) for i in range(K+1)] for y in (-5.7,5.0)])
    for i in range(K):
        a, b = W; bm.faces.new((a[0][i],a[0][i+1],a[1][i+1],a[1][i])); bm.faces.new((b[0][i],b[1][i],b[1][i+1],b[0][i+1])); [bm.faces.new((a[e][i],b[e][i],b[e][i+1],a[e][i+1])) for e in (0,1)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'concrete2', (0,0,0), (0,0,0), 0)
    for k in range(4): plates(M, 'hull', lambda u, v, k=k: P(u, (k+v)/4), us, [.09,.5,.91], .02, .0, .10, .03, 3, 1, out=Vector((0,0,1)), jitter=.004, stagger=0, skip=lambda i, j, k=k: k in (1,2) and i == 4)
    for k in (1,2): plates(M, 'glass', lambda u, v, k=k: P(u, (k+v)/4), [.475,.525], [.09,.5,.91], .03, -.02, .05, .02, out=Vector((0,0,1)))
    for y in (-5.65,-2.97,-.30,2.38):   # ribs
        bm = bmesh.new(); O = [[bm.verts.new((r*cos(pi*i/K), yy, .14+H+z*sin(pi*i/K))) for i in range(K+1)] for r, z, yy in ((A+.30,B+.30,y-.24),(A+.30,B+.30,y+.24),(A+.62,B+.62,y+.17),(A+.62,B+.62,y-.17))]
        for i in range(K): [bm.faces.new((O[q][i],O[q][i+1],O[(q+1) % 4][i+1],O[(q+1) % 4][i])) for q in range(4)]
        [bm.faces.new([O[q][e] for q in range(4)]) for e in (0,K)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'stone', (0,0,0), (0,0,0), .03, 1)
    # the back wall under the vault, the lintel over the gate
    M.poly('concrete2', [(-A,-4.2),(A,-4.2)]+[(A*cos(pi*i/20), B*sin(pi*i/20)) for i in range(21)], .22, (0,-5.55,.14+H), (90,0,0), .02); [M.box('dark', (x,-5.80,z), (1.5,.10,1.0), bevel=.02) for x in (-1.9,1.9) for z in (5.4,)]; [M.box('hull2', (x,-5.86,5.5+.16*i), (1.4,.12,.08), rot=(-24,0,0), bevel=0) for x in (-1.9,1.9) for i in range(5)]
    [M.box('glow', (x,-5.52,2.2), (.07,.05,2.4), bevel=0) for x in (-2.6,2.6)]; [M.box('glow', (0,y,7.9), (.10,1.1,.05), bevel=0) for y in (-3.6,-1.0,1.6)]
    slab(M, 'stone', 0, 9.6, [(4.86,7.25),(5.84,7.25),(5.66,8.55),(5.30,9.05),(4.86,9.05)], .07); M.box('hull2', (0,5.60,7.02), (7.6,.55,.26), bevel=.04); M.box('dark', (0,5.80,7.75), (3.6,.10,.62), rot=(-7,0,0), bevel=.02); M.box('glow', (0,5.845,7.98), (3.0,.05,.10), rot=(-7,0,0), bevel=0)
    for x in (-3.9,-2.6,2.6,3.9): slab(M, 'concrete2', x, .34, [(5.4,7.3),(6.02,7.55),(5.80,8.5),(5.4,8.5)], .03)
    frustum(M, 'stone', (0,5.2), (3.0,.55), (2.7,.42), 9.0, 9.45, .05); rail(M, [(-2.6,4.85,9.45),(2.6,4.85,9.45),(2.6,5.55,9.45),(-2.6,5.55,9.45),(-2.6,4.85,9.45)], .8, step=1.3); ladder(M, (-5.98,5.3,.2), (-5.52,5.3,8.3), side=(0,1,0)); M.tube('steel', [(2.2,5.2,9.4),(2.2,5.2,11.4)], .025, 6); M.ball('glow', (2.2,5.2,11.42), .06, seg=8)
    # at the gate, where people stand: a lever post with a brass wheel, oil and spare teeth
    frustum(M, 'stone', (5.42,5.66), (.26,.22), (.18,.15), .1, 1.12, .03); wheel(M, (5.42,5.90,.92), .17, (100,0,0)); M.box('dark', (5.42,5.83,1.12), (.40,.22,.10), rot=(-18,0,0), bevel=.02); M.box('glow', (5.42,5.88,1.20), (.24,.05,.02), rot=(-18,0,0), bevel=0)
    [M.lathe('hull', (-5.30+.62*k,5.86-.05*k,.02), [(.24,0),(.26,.04),(.26,.72),(.19,.84),(.02,.86)], 16) for k in range(2)]; pipe(M, 'copper', [(4.0,-5.9,.3),(4.0,-5.9,3.2),(3.4,-5.9,4.6),(3.4,-5.75,6.3)], .10, 10)
    M.part('gate', (0,5.10,7.0)); n = 14; hh = 6.82/n
    for i in range(n): M.box('hull' if i % 3 else 'hull2', (0,5.10,.17+i*hh), (7.36,.16,hh-.03), bevel=.025, plain=True); M.box('dark', (0,5.20,.17+i*hh+hh*.36), (7.0,.05,.09), bevel=0)
    [M.box('hull2', (x,5.24,.2), (.18,.08,6.7), bevel=.015, plain=True) for x in (-2.4,0,2.4)]; [M.box('gold' if j % 2 else 'dark', (-3.3+j*.6,5.24,.24), (.58,.03,.22), bevel=0) for j in range(12)]
@model
def workshop(M):
    # a heavy bench under a beam with hanging tools: a screw press on the left, a vice, a grinding wheel
    M.fine = .55; plinth(M, 4, .22); M.box('concrete2', (0,0,-1.4), (3.6,3.6,1.0), bevel=0, plain=True)
    mass(M, (0,-1.38,.2), (1.82,.38), (1.60,.26), 1.95, dict(front=[0,.33,.67,1],back=3,left=1,right=1), [0,.45,1], {('back',1,1):'vent'}, thick=.18, seed=41, post=.28, crown=.12); M.box('glow', (.35,-.98,1.86), (1.5,.05,.04), bevel=0)
    for s in (-1,1): mass(M, (s*1.60,-.92,.2), (.32,.62), (.22,.42), 2.75, 1, [0,.3,.62,1], {('front',0,2):'dark'}, thick=.12, seed=44+s, post=.18, crown=.10)
    M.box('hull2', (0,-.72,2.78), (3.5,.30,.26), bevel=.03); M.box('concrete2', (0,-1.0,3.02), (3.9,1.15,.14), rot=(5,0,0), bevel=.03); plates(M, 'hull', Quad((-1.95,-1.60,3.19),(1.95,-1.60,3.19),(1.95,-.40,3.09),(-1.95,-.40,3.09)), [i/6 for i in range(7)], [0,1], .02, .0, .04, .012, out=Vector((0,0,1)))
    # the bench: a slab of steel on stone feet
    [frustum(M, 'stone', (x,.38), (.30,.52), (.24,.46), .2, .88, .03) for x in (-1.25,1.25)]; M.box('concrete2', (0,.38,.88), (3.3,1.24,.10), bevel=.02); M.box('steel', (0,.38,.98), (3.4,1.30,.07), bevel=.012, plain=True); M.box('hull2', (0,.98,.70), (1.9,.10,.22), bevel=.02); [M.box('copper', (x,1.04,.80), (.20,.04,.03), bevel=0) for x in (-.6,0,.6)]
    # press frame
    [M.box('hull2', (-1.02+s*.42,.30,1.05), (.16,.34,1.45), bevel=.025) for s in (-1,1)]; M.box('hull', (-1.02,.30,2.42), (1.12,.46,.28), bevel=.04); M.box('dark', (-1.02,.32,1.05), (.62,.46,.16), bevel=.02); M.box('glow', (-1.02,.32,1.21), (.26,.14,.05), bevel=.01); M.lathe('copper', (-1.02,.30,2.70), [(.13,0),(.14,.05),(.08,.10),(.08,.16)], 14); M.bolts('steel', (-1.02,.545,2.56), .001, 1, .05, (90,0,0))
    # vice, blade on the stone, rolls
    M.box('hull2', (.10,.72,1.05), (.26,.30,.16), bevel=.03); M.box('hull2', (.10,.88,1.19), (.34,.09,.16), bevel=.02); M.box('hull2', (.10,.62,1.19), (.34,.09,.16), bevel=.02); M.tube('steel', [(.10,.62,1.22),(.10,1.12,1.22)], .028, 8); M.tube('steel', [(-.06,1.12,1.22),(.26,1.12,1.22)], .014, 6); M.box('blade', (.10,.75,1.22), (.72,.018,.09), rot=(0,-6,0), bevel=.006)
    M.box('leather', (.66,.10,1.05), (.52,.40,.03), rot=(0,0,12), bevel=.01); [M.cyl('copper', (.60+.09*i,.02,1.08), .032, .16, seg=8, bevel=.005) for i in range(3)]; M.box('hull', (1.30,.05,1.05), (.42,.34,.22), rot=(0,0,-8), bevel=.02); [M.box('hull2', (1.05+.5*(i % 2),.38,.24+.17*i), (.62,.5,.14), rot=(0,0,3*i-4), bevel=.02) for i in range(3)]
    [M.box('hull2', (1.30+s*.13,.70,1.05), (.05,.22,.28), bevel=.015) for s in (-1,1)]
    # tools on the beam
    for i, x in enumerate((-.35,-.12,.14,.40,.66,.92,1.18)):
        z = 2.62; L = (.62,.78,.55,.85,.70,.60,.74)[i]; M.tube('steel', [(x,-.52,2.80),(x,-.52,z)], .010, 5); M.tube('leather' if i % 2 else 'hull2', [(x,-.52,z),(x,-.52,z-L*.55)], .020, 7)
        if i % 3 == 0: M.box('steel', (x,-.52,z-L*.55-.12), (.22,.08,.12), bevel=.015)
        elif i % 3 == 1: M.box('steel', (x,-.52,z-L), (.07,.02,L*.45), taper=(1.2,1), bevel=.006)
        else: M.lathe('steel', (x,-.52,z-L*.55-.10), [(.05,0),(.10,.02),(.10,.05),(.05,.07),(.05,0)], 14, rot=(90,0,0))
    lamp(M, (.35,-.40,2.62), .10, 'copper', (180,0,0)); M.lathe('copper', (-1.62,.95,.2), [(.26,0),(.28,.05),(.28,.62),(.22,.72),(.02,.74)], 18); pipe(M, 'copper', [(-1.62,.95,.9),(-1.62,.95,1.55),(-1.50,.50,2.40),(-1.45,.30,2.55)], .035, 8)
    M.part('ram', (-1.02,.30,1.9)); M.cyl('steel', (-1.02,.30,1.72), .075, 1.25, seg=14); M.box('hull2', (-1.02,.30,1.58), (.40,.32,.18), bevel=.03); M.tube('copper', [(-1.55,.30,2.96),(-.49,.30,2.96)], .024, 7); [M.ball('copper', (x,.30,2.96), .06, seg=10) for x in (-1.55,-.49)]
    M.part('stone', (1.30,.70,1.36)); M.lathe('concrete', (1.30,.70,1.36), [(.05,-.06),(.25,-.06),(.26,-.05),(.26,.05),(.25,.06),(.05,.06)], 26, rot=(0,90,0)); M.tube('steel', [(1.05,.70,1.36),(1.62,.70,1.36)], .022, 8); M.tube('steel', [(1.62,.70,1.36),(1.62,.70,1.54)], .016, 6); M.tube('leather', [(1.60,.70,1.54),(1.72,.70,1.54)], .026, 7)
@model
def airfield(M):
    # a landing deck with a ring of lamps, a parapet on two sides, a mast with a windsock and a signal post
    M.fine = 1.3; plinth(M, 12, .28); M.box('concrete2', (0,0,-1.7), (11.4,11.4,1.2), bevel=0, plain=True)
    M.lathe('dark', (0,.3,.20), [(4.9,0),(4.9,.115),(4.55,.115),(4.55,0),(4.9,0)], 64); M.lathe('glow', (0,.3,.20), [(4.0,0),(4.0,.105),(3.93,.105),(3.93,0),(4.0,0)], 64); [M.poly('dark', [(-1.9,y-.75),(0,y+.35),(1.9,y-.75),(1.9,y-.15),(0,y+.95),(-1.9,y-.15)], .022, (0,0,.285), bevel=0) for y in (-1.1,.4,1.9)]
    [M.box('gold' if i % 2 else 'dark', (4.72*cos(a),.3+4.72*sin(a),.30), (.55,.16,.025), rot=(0,0,math.degrees(a)+90), bevel=0) for i, a in enumerate([k*tau/16 for k in range(16)])]
    for i in range(14):   # lamps in low copper cups
        a = i*tau/14+.11; x, y = 5.35*cos(a), .1+5.35*sin(a); M.lathe('copper', (x,y,.26), [(.19,0),(.20,.05),(.12,.09),(.11,.16),(.05,.18)], 14); M.ball('glow', (x,y,.42), .10, (1,1,.7), 10)
    mass(M, (0,-5.45,.28), (4.0,.34), (3.7,.18), 1.05, dict(front=6,back=6,left=1,right=1), [0,.5,1], {('front',2,0):'slit',('front',4,0):'slit'}, thick=.12, seed=51, post=.24, crown=.12); [frustum(M, 'stone', (x,-5.86), (.26,.12), (.18,.05), -.2, 1.2, .03, (0,.10)) for x in (-3,-1,1,3)]
    # the mast in the corner, on a stone foot
    mass(M, (-5.05,-5.05,.28), (.78,.78), (.46,.46), 2.3, 1, [0,.5,1], {('front',0,1):'slit',('right',0,0):'door'} if 0 else {('front',0,1):'slit'}, thick=.16, seed=52, post=.24, crown=.12)
    L = [(-1,-1),(1,-1),(1,1),(-1,1)]; f = lambda z: .30-.20*(z-2.6)/6.4
    for i, (x, y) in enumerate(L):
        M.tube('hull2', [(-5.05+x*f(2.6),-5.05+y*f(2.6),2.6),(-5.05+x*f(9),-5.05+y*f(9),9.0)], .045, 6); x2, y2 = L[(i+1) % 4]
        for k in range(8): z0, z1 = 2.6+k*.8, 3.4+k*.8; M.tube('hull2', [(-5.05+x*f(z0),-5.05+y*f(z0),z0),(-5.05+x2*f(z1),-5.05+y2*f(z1),z1)], .022, 5)
    walk(M, (-5.05,-5.05,6.4), .28, .85, n=16); ladder(M, (-4.55,-5.05,2.7), (-4.80,-5.05,6.4), side=(0,1,0)); M.lathe('copper', (-5.05,-5.05,9.0), [(.16,0),(.18,.05),(.18,.18),(.08,.24)], 16); M.ball('glow', (-5.05,-5.05,9.38), .15, seg=14); M.tube('steel', [(-5.05,-5.05,9.2),(-5.05,-5.05,10.6)], .022, 6); lamp(M, (-4.75,-4.45,6.2), .16)
    # signal post, fuel, steps
    mass(M, (4.95,-4.95,.28), (.72,.72), (.58,.58), 1.9, 2, [0,.5,1], {('front',0,1):'dark',('left',1,1):'slit'}, thick=.14, seed=53, post=.20, crown=.12); [M.lathe('copper', (4.6+.36*k,-4.25,1.72), [(.10,-.05),(.12,0),(.10,.05),(.02,.04)], 14, rot=(-90,0,0)) for k in range(3)]; M.tube('steel', [(5.3,-5.3,2.3),(5.3,-5.3,5.2)], .025, 6); M.lathe('copper', (5.3,-5.3,4.6), [(.02,0),(.30,.10),(.34,.18)], 18, rot=(-60,0,20)); M.ball('glow', (5.3,-5.3,5.22), .06, seg=8)
    [M.lathe('hull', (5.35,-3.6+.72*k,.28), [(.30,0),(.33,.05),(.33,.9),(.24,1.06),(.02,1.10)], 18) for k in range(3)]; pipe(M, 'copper', [(5.35,-3.6,1.4),(5.35,-3.6,1.62),(5.35,-2.16,1.62),(5.35,-2.16,1.4)], .05, 8); hose(M, (5.2,-2.1,1.5), (4.3,-.6,.36), .1, .05)
    M.part('sock', (-5.05,-5.05,8.4)); M.tube('steel', [(-5.05,-5.05,8.4),(-4.55,-5.05,8.46)], .03, 6); x0 = -4.55
    M.lathe('copper', (x0,-5.05,8.46), [(.36,0),(.38,.03),(.36,.06),(.33,.03),(.36,0)], 20, rot=(0,90,0)); q = [(.355,.03),(.33,.55),(.30,1.05),(.26,1.55),(.21,2.05),(.17,2.5)]
    for i in range(5): M.lathe('house' if i == 1 else 'sail', (x0,-5.05,8.46), [q[i],q[i+1],(q[i+1][0]-.012,q[i+1][1]),(q[i][0]-.012,q[i][1]),q[i]], 18, rot=(0,90,0))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): R.seed(4); M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts%s' % (n, t, len(M.parts), ', thin tubes' if getattr(M, 'thin', 0) else ''))
