"""The manna works of the houses: python3 tools/blender/diggings.py [name ...]
A great wheel of scoops that dips towards the field, two vats of manna, a press, jars and bales: `works`. What makes it that house's lies on the
same origin, `works_0` to `works_3` (Hiddekel, Gihon, Pison, Euphrates). `works_broken` is the body after somebody broke it. NAME_far is for the distance.
Goat hair, dark stone and hooked iron, as camps.py builds. Blender axes: +y to the field. The wheel is a part of its own and turns about x."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
import bmesh
from mathutils import Vector, Matrix, noise
from eden import put, side, ring_, beam, spline, limb
import camps
from camps import hew, cobble, rope, wound, hooked, shut, drape, V
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models/diggings'); sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
FAR = False
def model(far=False):
    def reg(f): REG[f.__name__] = (f, False); far and REG.__setitem__(f.__name__+'_far', (f, True)); return f
    return reg
def lod(near, far): return far if FAR else near

AXLE = V(0, 1.4, 3.75); R = 3.55                     # the wheel
VATS = (V(-4.3, .5, 0), V(4.3, .5, 0)); VR, VH = 1.30, 1.45   # the two vats: what one hits

# ---------------------------------------------------------------- what things are made of
def timber(M, a, b, w=.26, h=None, m='twig', up=(0,0,1)):
    a, b = Vector(a), Vector(b)
    if abs((b-a).normalized().dot(Vector(up).normalized())) > .97: up = (0,1,0)
    beam(M, m, [a, b], w, h or w, up)
def stone(M, c, sx, sy, h, seed=0, m='dusk', top=.86, turn=0.):
    Q = Matrix.Rotation(turn, 3, 'Z'); c = Vector(c)
    hew(M, m, [(c+V(0,0,z), Q @ V(sx/2*k,0,0), Q @ V(0,sy/2*k,0)) for z, k in ((0,1.0),(h*.75,(1+top)/2),(h,top))], seed, lod(.035, 0), .12)
def mound(M, m, c, rx, ry, h, seed=0, seg=20, rings=5, rough=.06):
    """A heap of manna."""
    bm = bmesh.new(); seg = lod(seg, 7); rings = lod(rings, 2); L = []; c = Vector(c)
    for j in range(rings+1):
        k = 1-j/(rings+.35); L.append([bm.verts.new(c+V(cos(i/seg*tau)*rx*k, sin(i/seg*tau)*ry*k, h*(1-k**1.7)+rough*noise.noise(V(i*1.7+seed, j*2.3, seed*.4))*(j > 0))) for i in range(seg)])
    for a, b in zip(L, L[1:]): [bm.faces.new((a[i], a[(i+1) % seg], b[(i+1) % seg], b[i])) for i in range(seg)]
    bm.faces.new(L[-1]); put(M, m, bm)
def beads(M, c, rx, ry, h, n, seed, r=.09):
    """The wafers that shine on top of a heap."""
    if FAR: return
    rng = random.Random(seed); c = Vector(c)
    for i in range(n):
        a = i*2.4+rng.random(); k = math.sqrt((i+.5)/n)*.82; cobble(M, 'dawn', c+V(cos(a)*rx*k, sin(a)*ry*k, h*(1-k**1.7)+.02), r*(.8+.5*rng.random()), i+seed, (1,1,.6), 1)
def spill(M, c, rx, ry, seed, h=.14):
    """Manna run out flat over the ground, with a ragged edge."""
    bm = bmesh.new(); seg = lod(26, 9); c = Vector(c)
    edge = [1+.42*noise.noise(V(cos(i/seg*tau)*1.8+seed, sin(i/seg*tau)*1.8, seed*.3))+.16*noise.noise(V(cos(i/seg*tau)*5+seed, sin(i/seg*tau)*5, 1)) for i in range(seg)]
    L = [[bm.verts.new(c+V(cos(i/seg*tau)*rx*edge[i]*k, sin(i/seg*tau)*ry*edge[i]*k, z)) for i in range(seg)] for k, z in ((1.0, .005), (.88, h*.55), (.5, h*.85))]
    for a, b in zip(L, L[1:]): [bm.faces.new((a[i], a[(i+1) % seg], b[(i+1) % seg], b[i])) for i in range(seg)]
    t = bm.verts.new(c+V(0,0,h)); [bm.faces.new((L[-1][i], L[-1][(i+1) % seg], t)) for i in range(seg)]; put(M, 'dawn', bm)
def jar(M, at, r, h, m='ash', fill=True, turn=(0,0,0)):
    x, y, z = at; seg = lod(12, 6); P = [(.02,0),(r*.55,0),(r*.96,h*.34),(r,h*.52),(r*.78,h*.76),(r*.44,h*.86),(r*.44,h*.92),(r*.62,h),(.02,h*.97)]
    M.lathe(m, at, P if not FAR else [P[i] for i in (0,1,3,7,8)], seg, rot=turn)
    if fill and not FAR: mound(M, 'spice', (x, y, z+h*.95), r*.55, r*.55, r*.35, 3, 9, 2, .02)
def sack(M, at, r, h, m='tawny', seed=0):
    x, y, z = at; P = [(.02,0),(r*.82,0),(r,h*.18),(r*.96,h*.48),(r*.66,h*.76),(r*.24,h*.88),(r*.36,h),(.02,h*.96)]
    M.lathe(m, at, P if not FAR else [P[i] for i in (0,1,3,5,7)], lod(11, 6), wild=lod(.05, 0), grain=3)
    if not FAR: ring_(M, 'leather', (x, y, z+h*.87), (0,0,1), r*.26, .032, 9, 5)
def bale(M, c, sx, sy, h, turn, m='leather'):
    M.box(m, c, (sx, sy, h), rot=(0,0,turn), bevel=lod(.09, 0))
    for s in (-.26, .26) if not FAR else ():
        Q = Matrix.Rotation(math.radians(turn), 3, 'Z'); p = Vector(c)+Q @ V(sx*s, 0, -.01); M.box('leather', p, (.08, sy+.04, h+.035), rot=(0,0,turn), bevel=0)
def plaque(M, c, out, r=.34):
    """The shut eye on a plate of iron. out: the way it looks, level."""
    c = Vector(c); o = Vector(out).normalized(); x = o.cross(V(0,0,1))*-1
    M.box('house', c-V(0,0,r*1.0), (r*2.8, .08, r*1.95) if abs(o.y) > .5 else (.08, r*2.8, r*1.95), bevel=lod(.03, 0)); M.box('dusk', c+o*.02-V(0,0,r*.82), (r*2.3, .08, r*1.55) if abs(o.y) > .5 else (.08, r*2.3, r*1.55), bevel=0)
    if not FAR: shut(M, 'band', lambda a, b: (c+x*a+V(0,0,b+r*.12)+o*.072, o), r, r*.13, .03, 10, 5)

# ---------------------------------------------------------------- the wheel
def radial(a): return V(0, cos(a), sin(a))
def scoop(M, Q, a, full=True):
    """A bucket on the rim at angle a, open the way the wheel turns. Q: from the wheel's own room (its middle at 0, axle along x) into the world."""
    n = radial(a); t = V(0, -sin(a), cos(a)); x = V(1,0,0); P = lambda u, v, w: Q @ (n*(R+v)+t*u+x*w)
    def slab(m, pts):
        bm = bmesh.new(); q = [bm.verts.new(P(*p)) for p in pts]
        for f in ((0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)): bm.faces.new([q[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
    def plank(m, u0, u1, v0, v1, w0, w1): slab(m, [(u0,v0,w0),(u1,v0,w0),(u1,v1,w0),(u0,v1,w0),(u0,v0,w1),(u1,v0,w1),(u1,v1,w1),(u0,v1,w1)])
    if FAR:
        plank('leather', -.54, .46, -.22, .28, -.66, .66)
        return
    slab('leather', [(-.52,.02,-.66),(.46,.30,-.66),(.46,.40,-.66),(-.52,.12,-.66),(-.52,.02,.66),(.46,.30,.66),(.46,.40,.66),(-.52,.12,.66)])   # the floor, slanting out to the lip
    plank('leather', -.54, -.42, -.32, .14, -.66, .66); plank('twig', -.50, .30, -.30, -.20, -.64, .64)
    for s in (-1, 1): slab('dusk', [(-.54,-.32,s*.58),(.30,-.30,s*.58),(.46,.38,s*.58),(-.54,.12,s*.58),(-.54,-.32,s*.70),(.30,-.30,s*.70),(.46,.38,s*.70),(-.54,.12,s*.70)])
    plank('strut', .38, .54, .28, .43, -.70, .70)
    for w in (-.45, 0, .45): slab('strut', [(.50,.32,w-.06),(.66,.56,w-.02),(.58,.58,w-.02),(.38,.40,w-.06),(.50,.32,w+.06),(.66,.56,w+.02),(.58,.58,w+.02),(.38,.40,w+.06)])   # hooked teeth
    if full:
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
        for v in bm.verts: q = v.co.copy(); v.co = P(-.02+q.x*.40+q.z*.04, -.06+q.z*.26+q.x*.08+.04*noise.noise(q*3), q.y*.55)
        put(M, 'spice', bm)
def rim(M, Q, a0, a1, r, x, w, h, m, n):
    P = [Q @ (radial(a0+(a1-a0)*i/n)*r+V(x,0,0)) for i in range(n+1)]; beam(M, m, P, w, h, [Q.to_3x3() @ radial(a0+(a1-a0)*i/n) for i in range(n+1)])
def wheel_piece(M, Q, a0, a1, scoops=12, spokes=8, first=0.):
    """The wheel or, between a0 and a1, a piece of it."""
    part = (a1-a0)/tau; n = max(3, int(lod(24, 11)*part+.5)); inside = lambda a: a0-1e-3 <= a < a1-1e-3
    for x in (-.78, .78):
        rim(M, Q, a0, a1, R-.26, x, .24, .46, 'dusk', n)
        if not FAR: rim(M, Q, a0, a1, R*.30, x*.86, .16, .18, 'dusk', max(3, int(12*part+.5)))
        for i in range(spokes):
            a = first+i/spokes*tau
            if inside(a): beam(M, 'twig', [Q @ (V(x*.90,0,0)+radial(a)*.25), Q @ (V(x,0,0)+radial(a)*(R-.3))], [.26,.18], [.30,.22], Q.to_3x3() @ V(1,0,0))
    for i in range(scoops):
        a = first+(i+.5)/scoops*tau
        if inside(a):
            scoop(M, Q, a)
            if not FAR: M.tube('strut', [Q @ (radial(a)*(R-.34)+V(-.9,0,0)), Q @ (radial(a)*(R-.34)+V(.9,0,0))], .065, 6)
def hub(M, Q):
    seg = lod(16, 8); e = Q.to_euler(); rot = lambda b: tuple(math.degrees(k) for k in (Q.to_3x3() @ Matrix.Rotation(b, 3, 'Y')).to_euler())
    if FAR: M.cyl('leather', Q @ V(-1.05,0,0), .50, 2.10, seg=7, rot=rot(pi/2), bevel=0); M.cyl('strut', Q @ V(-1.72,0,0), .26, 3.44, seg=5, rot=rot(pi/2), bevel=0); return
    M.cyl('leather', Q @ V(-1.05,0,0), .50, 2.10, seg=seg, rot=rot(pi/2), bevel=lod(.06, 0))
    M.cyl('strut', Q @ V(-1.72,0,0), .24, 3.44, seg=lod(10, 6), rot=rot(pi/2), bevel=0)
    for x in (-1.02, -.55, .45, .92): M.cyl('strut', Q @ V(x,0,0), .545, .12, seg=seg, rot=rot(pi/2), bevel=0)
    for s in (-1, 1): M.cyl('strut', Q @ V(s*1.72-(.0 if s < 0 else .14),0,0), .36, .14, seg=lod(8, 6), rot=rot(pi/2), bevel=0)

# ---------------------------------------------------------------- what stands still
LEG = 2.35   # how far the feet of the frame stand from under the axle
def frame(M):
    y, z = AXLE.y, AXLE.z
    for s in (-1, 1):
        x = s*1.45; top = V(x, y, z+.25)
        for d in (-1, 1):
            foot = V(x+s*.10, y+d*LEG, .45); timber(M, foot, top+V(0,d*.18,.18), .34, .34, up=(1,0,0)); stone(M, (x+s*.10, y+d*LEG, -.4), .80, .95, 1.0, s*3+d, turn=.04*d)
            if not FAR: M.box('strut', foot+V(0,0,.14), (.42,.46,.16), bevel=.02)
        for h, m in ((1.55, 'leather'), (2.75, 'twig')):
            k = 1-(h-.45)/(z+.25-.45); timber(M, (x+s*.06, y-LEG*k-.30, h), (x+s*.06, y+LEG*k+.30, h), .20, .26, m, (1,0,0))
        M.box('dusk', (x, y, z-.30), (.50, .86, .60), bevel=lod(.08, 0)); M.box('twig', (x, y, z+.30), (.42, 1.06, .24), bevel=lod(.04, 0))
        plaque(M, (s*1.76, y, 1.80), (s,0,0), .42)
def channel(M):
    """The stone bed under the wheel, out to the field, full of what the scoops will lift."""
    n = lod(9, 2); y0, y1 = -.7, 5.3
    for s in (-1, 1):
        for i in range(n):
            a, b = y0+(y1-y0)*i/n, y0+(y1-y0)*(i+1)/n; stone(M, (s*1.05, (a+b)/2, -.45), .42+.06*((i*7) % 3)/2, b-a-.05, .78+.08*((i*5) % 3)/2, i*2+s, 'ash' if (i+s) % 3 == 0 else 'dusk')
    stone(M, (0, y0, -.45), 2.4, .45, .85, 9)
    M.box('spice', (0, (y0+y1)/2+.05, -.35), (1.75, y1-y0-.25, .50), bevel=0)
    for i, (yy, rx, h) in enumerate(((.5,.8,.22),(2.3,.8,.34),(3.6,.82,.24),(4.7,.7,.16))): mound(M, 'spice', (0, yy, .12), rx, .85, h, i, 12, 3)
    beads(M, (0, 2.6, .14), .7, 1.9, .34, 16, 4)
def vat(M, c, seed, turn=0.):
    """What one hits: staves in iron hoops on a ring of stone, heaped with manna."""
    c = Vector(c); x, y, _ = c; n = lod(16, 8)
    ring = lod(10, 0)
    for i in range(ring): a = i/ring*tau; stone(M, (x+cos(a)*(VR+.02), y+sin(a)*(VR+.02), -.35), .80, .52, .60, i+seed, turn=a+pi/2)
    for i in range(n):
        a = i/n*tau+turn; o = V(cos(a), sin(a), 0); h = VH+(.10 if i % 2 else 0); w = tau*VR/n*.96
        if FAR: beam(M, 'twig' if i % 2 else 'leather', [c+o*(VR-.10)+V(0,0,.05), c+o*(VR-.02)+V(0,0,h)], w, .16, o); continue
        beam(M, 'twig' if i % 2 else 'leather', [c+o*(VR-.12)+V(0,0,.10), c+o*VR+V(0,0,.75), c+o*(VR-.04)+V(0,0,h)], w, .17, o)
    for z, r in ((.45, VR+.07), (1.22, VR+.07)): ring_(M, 'strut', c+V(0,0,z), (0,0,1), r, lod(.085, .11), lod(32, 10), lod(6, 3))
    M.cyl('spice', c+V(0,0,.20), VR-.12, VH-.45, seg=lod(20, 8), bevel=0)
    mound(M, 'dawn', c+V(0,0,VH-.27), VR-.10, VR-.10, .80, seed, 22, 6, .10); beads(M, c+V(0,0,VH-.27), VR-.10, VR-.10, .78, 24, seed, .10)
def trough(M, a, b, w=.66, m='leather', fill=True):
    """A wooden channel from a down to b, manna running in it."""
    a, b = Vector(a), Vector(b); d = (b-a).normalized(); x = d.cross(V(0,0,1)).normalized(); up = x.cross(d).normalized()
    beam(M, m, [a, b], w, .10, up)
    for s in (-1, 1): beam(M, 'twig', [a+x*s*w/2+up*.14, b+x*s*w/2+up*.14], .10, .34, up)
    if fill:
        beam(M, 'spice', [a+up*.10, b+up*.10], w-.14, .12, up)
        if not FAR:
            for i in range(9): cobble(M, 'dawn' if i % 2 else 'spice', a.lerp(b, (i+.5)/9)+up*.17+x*.13*sin(i*2.1), .09+.02*(i % 3), i, (1.1,1.1,.6), 1)
def pour(M, a, b, r=.17):
    """What falls from the end of a trough."""
    a, b = Vector(a), Vector(b); n = lod(6, 2); P = [a.lerp(b, i/n)+V(0,0,(b.z-a.z)*((i/n)**2-i/n)*.9) for i in range(n+1)]
    M.tube('dawn', P, r*.65, lod(9, 4), r*1.2)
def hopper(M):
    """It catches what the scoops let fall behind the wheel, and shares it between the vats."""
    y = -3.0
    M.box('leather', (0, y, 3.85), (1.55, .80, .80), taper=(1.35, 1.35), bevel=lod(.05, 0)); M.box('spice', (0, y, 4.62), (1.85, .92, .07), bevel=0)
    mound(M, 'spice', (0, y, 4.66), .85, .45, .34, 7, 14, 3)
    for z, w, d in ((3.92, 1.66, .90), (4.55, 2.08, 1.12)) if not FAR else (): M.box('strut', (0, y, z), (w, d, .11), bevel=0)
    for s in (-1, 1):
        for d in (-1, 1): timber(M, (s*1.05, y+d*.40-.10, -.2), (s*.82, y+d*.36, 4.35), .24, .24, 'twig', (1,0,0))
        timber(M, (s*1.02, y-.45, 1.5), (s*.90, y+.35, 3.0), .14, .14, 'leather', (1,0,0))
        v = VATS[(s+1)//2]; a = V(s*.72, y+.15, 3.90); b = V(v.x-s*.80, v.y-1.00, 2.50); trough(M, a, b); d = (b-a).normalized(); pour(M, b-d*.05+V(0,0,.10), V(v.x-s*.55, v.y-.55, VH+.20))
        k = a.lerp(b, .66); timber(M, (k.x, k.y, -.2), (k.x, k.y, k.z-.04), .20, .20); stone(M, (k.x, k.y, -.3), .5, .5, .55, s+4)
    timber(M, (-1.05, y-.45, 3.55), (1.05, y-.45, 3.55), .20, .22)
    plaque(M, (0, y+.50, 3.30), (0,1,0), .40)
def press(M, at=(0,-4.35,0)):
    x, y, _ = at
    stone(M, (x, y, -.35), 1.50, 1.20, .95, 12, 'ash'); M.lathe('leather', (x, y, .58), [(.56,0),(.60,.06),(.56,.52),(.50,.52),(.46,.16),(.02,.14)], lod(16, 8)); M.lathe('spice', (x, y, .70), [(.48,.0),(.48,.20),(.02,.30)], lod(14, 7))
    for s in (-1, 1): timber(M, (x+s*.90, y, -.3), (x+s*.90, y, 2.55), .26, .30)
    timber(M, (x-1.15, y, 2.40), (x+1.15, y, 2.40), .34, .36, 'leather'); M.cyl('strut', (x, y, 1.12), .11, 1.75, seg=lod(10, 5), bevel=0)
    M.cyl('dusk', (x, y, 1.12), .44, .24, seg=lod(14, 7), bevel=lod(.03, 0)); timber(M, (x-1.0, y+.0, 2.72), (x+1.0, y+.0, 2.72), .12, .12, 'twig')
    if FAR: return
    for i in range(7): ring_(M, 'strut', (x, y, 1.45+i*.13), (0,0,1), .125, .032, 12, 4)
def goods(M):
    """Jars and bales behind the right-hand vat: what waits to be carried off."""
    if FAR:
        jar(M, (2.4,-3.7,0), .55, 1.1, 'ash'); bale(M, (4.4,-3.75,0), 1.4, 1.1, 1.1, 8); bale(M, (5.7,-3.5,0), 1.3, 1.3, .8, -20, 'tawny'); jar(M, (-1.85,-4.6,0), .34, .95, 'tawny'); return
    for i, (x, y, r, h, m) in enumerate(((2.15,-3.55,.40,1.15,'ash'),(2.85,-4.30,.34,.95,'tawny'),(1.90,-4.55,.30,.80,'ash'),(3.05,-3.25,.28,.70,'tawny'))): jar(M, (x, y, 0), r, h, m, i % 3 == 0)
    bale(M, (4.35,-3.75,0), 1.25, .85, .70, 8); bale(M, (5.55,-3.20,0), 1.00, .80, .66, -20, 'tawny'); bale(M, (4.55,-3.70,.70), .95, .75, .55, -10, 'tawny'); bale(M, (4.25,-4.65,0), 1.0, .65, .55, 24)
    sack(M, (5.75,-4.25,0), .42, .90, 'tawny'); sack(M, (6.25,-3.60,0), .34, .72, 'leather'); sack(M, (5.05,-4.65,0), .36, .75, 'tawny'); sack(M, (-1.95,-3.85,0), .36, .80, 'tawny')
    jar(M, (-1.85,-4.60,0), .34, .95, 'tawny')
def rubble(M, L, seed=0):
    for i, (x, y, r) in enumerate(L): cobble(M, 'ash' if i % 3 == 0 else 'dusk', (x, y, r*.30), r, i+seed, sub=lod(2, 1))

@model(True)
def works(M):
    M.fine = 9; M.floor = .45; M.grime = .8
    frame(M); channel(M); [vat(M, v, i*11+1, .1*i) for i, v in enumerate(VATS)]; hopper(M); press(M); goods(M)
    if not FAR: rubble(M, ((-6.1,1.4,.30),(-5.8,-1.3,.22),(6.2,1.2,.34),(5.9,-1.4,.24),(-2.7,3.9,.22),(2.55,4.4,.28),(2.2,-1.2,.20),(-2.3,-1.0,.24))); jar(M, (2.35,-1.75,0), .26, .66, 'tawny'); sack(M, (-2.45,-1.75,0), .30, .62, 'leather')
    M.part('wheel', tuple(AXLE)); Q = Matrix.Translation(AXLE); wheel_piece(M, Q, 0, tau); hub(M, Q)

# ---------------------------------------------------------------- broken
def snapped(M, a, b, w, m='twig', seed=0):
    """A post from a to b, torn off at b."""
    a, b = Vector(a), Vector(b); timber(M, a, b, w, w, m, (1,0,0)); d = (b-a).normalized(); x = side(d); y = d.cross(x); rng = random.Random(seed)
    for i in range(lod(5, 2)):
        o = x*rng.uniform(-.3,.3)*w+y*rng.uniform(-.3,.3)*w; beam(M, 'tawny', [b+o-d*.10, b+o*1.3+d*rng.uniform(.25,.65)], [w*.46, .06], [w*.40, .06], x)
def burst(M, c, seed, open_at, turn=0.):
    """A vat that was beaten in: a jagged half of it stands, the rest lies about, and what was in it has run out."""
    c = Vector(c); rng = random.Random(seed); n = 16; w = tau*VR/n*.94
    for i in range(10): a = i/10*tau; stone(M, (c.x+cos(a)*(VR+.02), c.y+sin(a)*(VR+.02), -.35), .80, .52, .55, i+seed, turn=a+pi/2)
    for i in range(n):
        a = i/n*tau+turn; o = V(cos(a), sin(a), 0); m = 'twig' if i % 2 else 'leather'; gap = math.atan2(sin(a-open_at), cos(a-open_at))
        if abs(gap) > 1.45:
            h = rng.uniform(.9, 1.7)*min(1, .55+(abs(gap)-1.45)*.8)
            beam(M, m, [c+o*(VR-.10)+V(0,0,.1), c+o*(VR+rng.uniform(-.02,.2))+V(0,0,h)], w, .16, o)
            beam(M, 'tawny', [c+o*VR+V(0,0,h-.05), c+o*(VR+.1)+V(rng.uniform(-.15,.15), rng.uniform(-.15,.15), h+rng.uniform(.15,.4))], [w*.6, .04], [.1, .04], o)
        elif i % 4 != 2:
            p = c+o*(VR+rng.uniform(.1,.9))+V(0,0,rng.uniform(.18,.36)); a2 = a+rng.uniform(-1.0,1.0); q = p+V(cos(a2), sin(a2), 0)*rng.uniform(.9,1.4); q.z = rng.uniform(.12,.42); beam(M, m, [p, q], w, .14, (0,0,1))
    mound(M, 'dawn', c+V(0,0,.05), VR-.15, VR-.15, .75, seed, 20, 4, .12); beads(M, c+V(0,0,.05), VR-.2, VR-.2, .75, 14, seed, .12)
    ring_(M, 'strut', c+V(0,0,.62), V(-sin(open_at)*.28, cos(open_at)*.28, 1), VR+.10, .09, 32, 6)
    o = V(cos(open_at), sin(open_at), 0); ring_(M, 'strut', c+o*2.0+V(0,0,.20), (.1,.14,1), VR*.88, .09, 32, 6)
    spill(M, c+o*1.55, 2.0, 1.75, seed, .26); spill(M, c+o*2.3+V(o.y, -o.x, 0)*.5, 1.1, .9, seed+3, .16)
    mound(M, 'dawn', c+o*1.5, .9, .8, .42, seed+5, 16, 3, .1); beads(M, c+o*1.7, 1.4, 1.2, .3, 18, seed+1, .11)
@model()
def works_broken(M):
    M.fine = 9; M.floor = .45; M.grime = .8; y, z = AXLE.y, AXLE.z
    channel(M)
    for s in (-1, 1):
        x = s*1.45
        for d, h in ((-1, 1.3 if s < 0 else 1.9), (1, 1.75 if s < 0 else .9)):
            foot = V(x+s*.10, y+d*LEG, .45); top = V(x, y, z+.25); snapped(M, foot, foot.lerp(top, h/(z-.2)), .34, seed=s*5+d); stone(M, (x+s*.10, y+d*LEG, -.4), .80, .95, 1.0, s*3+d, turn=.04*d)
    snapped(M, (-3.4,-1.0,.22), (-1.5,2.4,.45), .32, 'twig', 3); snapped(M, (2.0,3.9,.20), (4.7,3.4,.24), .30, 'leather', 8); timber(M, (1.55,-.4,.2), (2.5,2.5,1.35), .30, .30)
    # the wheel: split in two, one half flat over the channel, the other leaning on the stumps
    A = Matrix.Translation((-.9, 3.4, .75)) @ Matrix.Rotation(-.55, 4, 'Z') @ Matrix.Rotation(math.radians(84), 4, 'Y'); wheel_piece(M, A, pi*.05, pi*.98, 11, 7, .12)
    B = Matrix.Translation((1.0, -.9, .25)) @ Matrix.Rotation(-.22, 4, 'Z') @ Matrix.Rotation(math.radians(60), 4, 'X') @ Matrix.Rotation(pi/2, 4, 'Z'); wheel_piece(M, B, pi*.06, pi*.96, 11, 7, .3)
    hub(M, Matrix.Translation((.15, -.75, .55)) @ Matrix.Rotation(.9, 4, 'Z') @ Matrix.Rotation(.10, 4, 'Y'))
    for i, (p, q) in enumerate((((1.2,4.6,.2),(3.0,5.0,.14)), ((-4.6,3.4,.14),(-3.2,4.4,.16)))): snapped(M, p, q, .22, 'twig', i+20)
    burst(M, VATS[0], 1, math.radians(150)); burst(M, VATS[1], 12, math.radians(25), .1)
    # the hopper came down, its troughs with it
    M.box('leather', (-.3,-2.35,.0), (1.55,1.25,.80), taper=(1.35,1.35), rot=(0,-24,18), bevel=lod(.05, 0)); spill(M, (-.2,-1.2,0), 1.5, 1.1, 31, .16)
    trough(M, (-1.0,-2.3,.9), (-3.4,-1.8,.18), fill=False); trough(M, (1.1,-2.1,.16), (3.6,-1.5,.6), fill=False)
    for s in (-1, 1): snapped(M, (s*1.05,-3.45,-.2), (s*.98,-3.35,1.1+.5*(s > 0)), .24, seed=40+s); snapped(M, (s*1.05,-2.6,-.2), (s*1.0,-2.62,.7), .24, seed=50+s)
    # the press lies over, the jars are shards
    stone(M, (0,-4.35,-.35), 1.50, 1.20, .95, 12, 'ash'); timber(M, (-.9,-4.3,-.3), (-1.0,-4.25,1.6), .26, .30); timber(M, (-1.4,-3.55,.2), (1.5,-4.4,1.25), .34, .36, 'leather'); M.cyl('dusk', (1.5,-3.45,.05), .44, .24, seg=lod(14, 7), rot=(14,8,0)); M.cyl('strut', (.3,-3.4,.16), .11, 1.75, seg=lod(10, 5), rot=(0,88,40), bevel=0)
    for i, (x, yy, r) in enumerate(((2.15,-3.55,.40),(2.85,-4.30,.34),(3.05,-3.25,.28),(-1.85,-4.60,.34))):
        M.lathe('ash' if i % 2 == 0 else 'tawny', (x, yy, 0), [(.02,0),(r*.55,0),(r*.96,r*.75),(r*.99,r*1.0),(r*.90,r*.98),(r*.86,r*.75),(.02,.08)], lod(11, 6)); spill(M, (x+.3, yy+.3, 0), r*1.5, r*1.2, i+50, .08)
        for k in range(lod(3, 0)): M.box('ash' if i % 2 == 0 else 'tawny', (x+cos(k*2.1+i)*r*2.2, yy+sin(k*2.1+i)*r*2.2, .0), (r*.8, r*.5, .09), rot=(12*k, 10, k*70+i*30), bevel=0)
    bale(M, (4.35,-3.75,0), 1.25, .85, .70, 34); bale(M, (5.65,-2.90,0), 1.00, .80, .40, -55, 'tawny'); sack(M, (5.75,-4.25,0), .42, .55, 'tawny'); spill(M, (5.6,-3.8,0), 1.1, .9, 66, .16)
    rubble(M, ((-6.1,1.4,.30),(-5.8,-1.3,.22),(6.2,1.2,.34),(5.9,-1.4,.24),(-2.7,3.9,.22),(2.55,4.4,.28),(2.2,-1.2,.30),(-2.3,-1.0,.34),(.9,-1.9,.26),(-4.4,-3.0,.3),(3.5,-2.2,.22),(-.9,3.2,.2)))

# ---------------------------------------------------------------- the four houses
def cloth_down(M, top, w, l, way=(0,1,0), seed=0, tail=.35, sway=.10, sign=False, m='house'):
    """A long cloth hung from a line at top, looking `way`."""
    top = Vector(top); o = Vector(way).normalized(); x = V(o.y, -o.x, 0)
    f = lambda u, v: top+x*(u-.5)*w*(1+.10*v)+o*(sway*sin(v*4.2+seed)*v+.05*sin(u*11+seed)*v)+V(0,0,-v*(l-tail*(1-abs(1-2*u))))
    n, k = lod((6, 10), (2, 3)); drape(M, f, [i/n for i in range(n+1)], [j/k for j in range(k+1)], m, m, o, .03)
    if sign and not FAR:
        r = w*.32; S = lambda a, b: (f(min(max(.5-a/w if o.y > 0 else .5+a/w, 0), 1), min(max(.34-b/l, 0), 1))+o*.02, o); shut(M, 'band', S, r, r*.13, .02, 9, 5)
def pyramid(M, m, c, a, b, h, over=0.):
    """A hipped roof: half sizes a, b at the foot, h high, a ridge of length over."""
    bm = bmesh.new(); c = Vector(c); q = [bm.verts.new(c+V(i*a, j*b, 0)) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    if over: t = [bm.verts.new(c+V(s*over/2, 0, h)) for s in (-1, 1)]; [bm.faces.new(f) for f in ((q[0],q[1],t[1],t[0]),(q[1],q[2],t[1]),(q[2],q[3],t[0],t[1]),(q[3],q[0],t[0]),(q[3],q[2],q[1],q[0]))]
    else: t = bm.verts.new(c+V(0,0,h)); [bm.faces.new((q[i], q[(i+1) % 4], t)) for i in range(4)]; bm.faces.new(q[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)

TOWER = V(-5.35, -3.45, 0)   # behind the left-hand vat: where each house puts what is tallest

@model(True)
def works_0(M):
    """Hiddekel: heavy beams, a square tower, and on it a balance. Thou art weighed."""
    M.fine = 9; M.floor = .45; M.grime = .8; x, y = TOWER.x, TOWER.y
    for i, (z, w, h) in enumerate(((-.4, 2.9, 1.3), (.9, 2.65, 1.0), (1.9, 2.4, .9))):
        if FAR: stone(M, (x, y, z), w, w*.92, h, i*3+2, 'dusk', .93); continue
        for a in (0,1):
            for b in (0,1): stone(M, (x+(a-.5)*w/2+(.14 if i % 2 else -.14)*(.5-b), y+(b-.5)*w*.92/2, z), w/2-.02, w*.92/2-.02, h-.02, i*9+a*2+b, 'ash' if (a+b+i) % 3 == 0 else 'dusk', .95)
    for sx in (-1, 1):
        for sy in (-1, 1): timber(M, (x+sx*1.08, y+sy*.98, 2.6), (x+sx*.90, y+sy*.82, 6.2), .38, .38, 'leather', (1,0,0))
    M.box('twig', (x, y, 2.8), (1.9, 1.75, 2.9), taper=(.88,.88), bevel=lod(.04, 0))
    for z, w in ((3.35, 2.55), (5.45, 2.45)):
        for s in (-1, 1): timber(M, (x-w/2-.22, y+s*w*.42, z), (x+w/2+.22, y+s*w*.42, z), .30, .30, 'leather'); timber(M, (x+s*w*.42, y-w/2-.22, z+.30), (x+s*w*.42, y+w/2+.22, z+.30), .30, .30, 'leather')
    if not FAR:
        for s in (-1, 1): timber(M, (x-.85, y+.93, 3.6 if s < 0 else 5.3), (x+.85, y+.93, 5.3 if s < 0 else 3.6), .16, .10, 'leather', (0,1,0))
    M.box('leather', (x, y, 6.05), (2.75, 2.55, .32), bevel=lod(.05, 0))
    for sx in (-1, 0, 1):
        for sy in (-1, 0, 1):
            if sx or sy: M.box('house', (x+sx*1.10, y+sy*1.02, 6.37), (.55, .50, .62), bevel=lod(.05, 0))
    cloth_down(M, (x, y+1.34, 6.05), 1.45, 3.7, (0,1,0), 2, .5, .06, True)
    cloth_down(M, (x-1.46, y, 6.05), 1.15, 3.0, (-1,0,0), 5, .45, .06)
    # the balance: one pan low and heaped, the other high and empty
    T = V(x+.15, y, 8.75); timber(M, (x+.15, y, 6.3), (x+.15, y, 9.3), .30, .30, 'leather', (1,0,0))
    for s in (-1, 1): timber(M, (x+.15+s*.8, y, 6.35), (x+.15+s*.12, y, 7.6), .18, .18, 'leather', (0,1,0))
    hooked(M, 'strut', (x+.15, y, 9.2), 1.0, 1, .10)
    a, b = T+V(-1.80,0,-.46), T+V(1.80,0,.46); beam(M, 'strut', [a, T+V(0,0,.05), b], [.14,.24,.14], [.16,.34,.16], (0,0,1))
    if not FAR: M.cyl('gild', T+V(0,-.22,0), .24, .44, seg=10, rot=(-90,0,0), bevel=0)
    for e, drop, full in ((a, 1.75, True), (b, 1.45, False)):
        c = e+V(0,0,-drop)
        for k in range(3): q = k/3*tau+.5; M.tube('strut', [e, c+V(cos(q)*.72, sin(q)*.72, .06)], .040, lod(5, 3))
        M.lathe('house', c, [(.02,-.22),(.45,-.18),(.78,0),(.86,.12),(.76,.12),(.45,-.06),(.02,-.10)], lod(16, 8)); ring_(M, 'strut', c+V(0,0,.12), (0,0,1), .82, .045, lod(20, 8), lod(5, 3))
        if full: mound(M, 'spice', c+V(0,0,-.02), .70, .70, .55, 8, 14, 3); beads(M, c+V(0,0,-.02), .7, .7, .55, 8, 8)
    # a wall of heavy beams behind the goods, as before a siege: pointed, bound, propped
    for i in range(6):
        bx = 2.0+i*.92; h = 3.5+.55*((i*5) % 3)/2; timber(M, (bx, -5.15, -.4), (bx, -5.05, h), .62, .34, 'twig' if i % 2 else 'leather', (0,1,0))
        pyramid(M, 'strut', (bx, -5.05, h), .31, .17, .55)
    for z in (1.5, 2.9): timber(M, (1.55, -4.85, z), (7.05, -4.85, z), .22, .30, 'leather', (0,1,0))
    for bx in (1.75, 6.85): timber(M, (bx, -3.6 if bx > 3 else -4.0, -.2), (bx, -4.95, 2.8), .30, .30, 'leather', (1,0,0))
    for bx in (3.0, 5.6): cloth_down(M, (bx, -4.70, 3.0), 1.15, 2.1, (0,1,0), bx, .4, .05, True)
    for s in (-1, 1):   # the frame of the wheel wears a yoke of squared trunks
        timber(M, (s*1.95, AXLE.y-.75, .0), (s*1.95, AXLE.y-.75, 5.35), .40, .40, 'leather', (1,0,0)); stone(M, (s*1.95, AXLE.y-.75, -.4), .75, .75, .9, s+8)
        if not FAR: M.box('house', (s*1.95, AXLE.y-.75, 4.35), (.46,.46,.5), bevel=.03)
        hooked(M, 'strut', (s*1.95, AXLE.y-.75, 5.30), .85, -s, .09)

def crescent(M, c, r, m='white', thick=.26):
    """A young moon, its horns upward and to the right, seen from the field."""
    bm = bmesh.new(); n = lod(20, 7); c = Vector(c); R2 = []
    for i in range(n+1):
        t = i/n; a = math.radians(95+t*255); w = r*.52*sin(pi*t)**.8+.04; o = V(-cos(a), 0, sin(a)); p = c+o*(r-w/2)
        R2.append([bm.verts.new(p+o*w/2), bm.verts.new(p+V(0,thick/2,0)), bm.verts.new(p-o*w/2), bm.verts.new(p-V(0,thick/2,0))])
    for a, b in zip(R2, R2[1:]): [bm.faces.new((a[k], a[(k+1) % 4], b[(k+1) % 4], b[k])) for k in range(4)]
    bm.faces.new(R2[0]); bm.faces.new(R2[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def lantern(M, p, k=1.):
    """A lamp with its shutter half down: a slit of light under a hood."""
    p = Vector(p)
    M.box('pit', p, (.40*k,.40*k,.52*k), bevel=lod(.03, 0)); M.box('glowblue', p+V(0,0,.07*k), (.44*k,.22*k,.13*k), bevel=0); M.box('glowblue', p+V(0,0,.07*k), (.22*k,.44*k,.13*k), bevel=0)
    pyramid(M, 'house', p+V(0,0,.50*k), .34*k, .34*k, .34*k)
    if not FAR: M.box('strut', p+V(0,0,-.04), (.46*k,.46*k,.07), bevel=0); M.box('house', p+V(0,.215*k,.24*k), (.34*k,.04,.22*k), bevel=0)

@model(True)
def works_1(M):
    """Gihon: a slender round tower with a crescent, long cloths, lamps that are shut. A time to keep silence."""
    M.fine = 9; M.floor = .45; M.grime = .8; x, y = TOWER.x, TOWER.y; seg = lod(18, 8)
    M.lathe('dusk', (x,y,-.4), [(1.30,0),(1.25,1.0),(1.05,1.15),(.86,2.0),(.66,8.2),(.64,8.5),(.02,8.5)], seg)
    M.lathe('ash', (x,y,8.0), [(.66,0),(1.08,.28),(1.12,.52),(.95,.56),(.02,.56)], seg)
    for i in range(6): a = i/6*tau; M.cyl('ash', (x+cos(a)*.90, y+sin(a)*.90, 8.5), .09, .85, seg=lod(8, 4), bevel=0)
    M.lathe('house', (x,y,9.3), [(.02,0),(1.20,0),(1.15,.14),(.62,.85),(.20,1.75),(.05,2.35),(.02,2.35)], seg)
    M.tube('gild', [(x,y,11.5),(x,y,12.3)], .06, lod(6, 4)); crescent(M, (x, y, 13.05), .95)
    if not FAR:
        for z, r in ((2.1,.88),(5.0,.77),(7.6,.70)): ring_(M, 'house', (x,y,z-.4), (0,0,1), r+.02, .075, 18, 5)
        for z, a in ((3.4, pi/2), (6.2, pi/2+.5)): M.box('glowblue', (x+cos(a)*.80, y+sin(a)*.80, z), (.09,.10,.62), rot=(0,0,math.degrees(a)-90), bevel=0)
    lantern(M, (x, y, 8.56), .9)
    for i in range(lod(8, 0)):
        a = i/8*tau+.39
        stone(M, (x+cos(a)*1.20, y+sin(a)*1.20, -.4), .62, .50, 1.25+.2*(i % 2), i+70, 'ash' if i % 2 else 'dusk', turn=a+pi/2)
        beam(M, 'ash', [V(x+cos(a)*.88, y+sin(a)*.88, 1.8), V(x+cos(a)*.67, y+sin(a)*.67, 8.1)], .14, .12, V(cos(a), sin(a), 0))
    # long cloths: from arms on the tower and from a line between two high masts behind the goods
    for s in (-1, 1): timber(M, (x, y, 7.55), (x+s*1.75, y+.35, 7.65), .13, .13, 'twig'); cloth_down(M, (x+s*1.45, y+.34, 7.55), .70, 5.0+.6*s, (0,1,0), s*2, .7, .28, s > 0)
    for mx in (1.75, 6.75):
        timber(M, (mx, -5.1, -.4), (mx, -5.1, 7.2 if mx > 3 else 6.4), .24, .24, 'twig'); stone(M, (mx, -5.1, -.4), .7, .7, .9, int(mx)); lantern(M, (mx, -5.1, 7.25 if mx > 3 else 6.45), .75)
    H = lambda t: V(1.75+5.0*t, -5.1, 6.1+.8*t-.55*sin(pi*t)); M.tube('leather', [H(i/8) for i in range(9)], .035, lod(5, 3))
    for i, (t, l) in enumerate(((.17, 4.6), (.50, 5.0), (.83, 4.4))): cloth_down(M, H(t)-V(0,0,.02), 1.05, l, (0,1,0), i*1.7, .65, .25, i == 1)
    for s in (-1, 1):   # lamps on the frame and at the front corners
        px = s*2.15; timber(M, (px, 4.55, -.3), (px, 4.55, 2.15), .18, .18, 'twig'); lantern(M, (px, 4.55, 2.1), 1.0); stone(M, (px, 4.55, -.35), .55, .55, .65, s+3)
        timber(M, (s*1.45, AXLE.y, 4.1), (s*1.60, AXLE.y, 6.9), .20, .20, 'twig', (1,0,0)); crescent(M, (s*1.60, AXLE.y, 7.25), .42, 'white', .12)
        cloth_down(M, (s*1.66, AXLE.y, 6.6), .55, 3.1, (s,0,0), s*3, .5, .16)

def column(M, x, y, z, h, r=.16):
    M.lathe('white', (x,y,z), [(r*1.6,0),(r*1.6,.12),(r*1.1,.18),(r*.85,h-.25),(r*1.2,h-.16),(r*1.6,h-.08),(r*1.6,h),(.02,h)], lod(12, 6))
def stripes(M, f, n, m=('house', 'band')):
    k, j = lod((14, 6), (6, 2)); drape(M, f, [i/k for i in range(k+1)], [i/j for i in range(j+1)], lambda i, q: m[int(i*n/k) % 2], 'house', (0,.3,1), .03)

@model(True)
def works_2(M):
    """Pison: a counting house on columns under a gilt roof, an awning, the toll bar. The gold of that land is good."""
    M.fine = 9; M.floor = .5; M.grime = .7; x, y = -4.85, -3.55; W, D = 2.05, 1.30
    M.box('white', (x, y, -.3), (W*2+.45, D*2+.40, .72), bevel=lod(.06, 0))
    M.box('tawny', (x, y-.45, .40), (W*2-.55, D*2-1.10, 3.05), bevel=lod(.04, 0))
    for z in (.95, 2.75): M.box('gild', (x, y-.45, z), (W*2-.50, D*2-1.05, .14), bevel=0)
    for dx in (-1.0, 0, 1.0): M.box('pit', (x+dx, y-D+.09, 1.45), (.42,.06,.90), bevel=0); pyramid(M, 'white', (x+dx, y-D+.09, 2.35), .30, .07, .30)
    for cx in (-W+.12, -W/3, W/3, W-.12): column(M, x+cx, y+D-.10, .42, 3.05, .18)
    for s in (-1, 1): column(M, x+s*(W-.12), y-D+.10, .42, 3.05, .18); column(M, x+s*(W-.12), y, .42, 3.05, .15)
    M.box('white', (x, y, 3.45), (W*2+.35, D*2+.30, .38), bevel=lod(.05, 0)); M.box('house', (x, y, 3.83), (W*2+.55, D*2+.50, .16), bevel=0)
    pyramid(M, 'gild', (x, y, 3.99), W+.55, D+.50, 1.75, 2.3)
    M.box('white', (x, y, 4.85), (1.75, 1.45, 1.25), bevel=lod(.05, 0))
    for s in (-1, 1): M.box('pit', (x+s*.40, y+.73, 5.25), (.42,.06,.62), bevel=0)
    M.box('house', (x, y, 6.08), (2.0, 1.70, .14), bevel=0); pyramid(M, 'gild', (x, y, 6.20), 1.30, 1.15, 1.85)
    if not FAR:
        for a, b, z, h, ov in ((W+.55, D+.50, 3.99, 1.75, 2.3), (1.30, 1.15, 6.20, 1.85, 0)):
            for i in (-1, 1):
                for j in (-1, 1): M.tube('tawny', [(x+i*a, y+j*b, z+.02), (x+i*ov/2, y, z+h+.02)], .085, 6, .06)
    M.tube('gild', [(x,y,7.9),(x,y,8.45)], .07, lod(6, 4)); M.ball('gild', (x, y, 8.62), .27, seg=lod(14, 6))
    if not FAR:
        for s in (-1, 1):
            for t in (-1, 1): M.ball('gild', (x+s*(W+.45), y+t*(D+.40), 4.10), .15, seg=10)
        M.box('pit', (x-.55, y+D-1.00+.02, .42), (.75,.06,1.9), bevel=0); M.box('gild', (x+.75, y+D-.98, 1.55), (.85,.05,.60), bevel=.02); shut(M, 'pit', lambda a, b: (V(x+.75-a, y+D-.95, 1.95+b), V(0,1,0)), .32, .045, .02, 9, 5)
    # the counting table with what was paid on it
    M.box('leather', (x-.2, y+D+.30, .0), (1.9,.60,.95), bevel=lod(.05, 0)); M.box('house', (x-.2, y+D+.30, .95), (2.05,.72,.08), bevel=0)
    for i, (dx, n) in enumerate(((-.75,5),(-.45,8),(-.15,3),(.55,6))):
        M.cyl('gild', (x-.2+dx, y+D+.30, 1.03), .11, .055*n, seg=lod(10, 5), bevel=0)
    f = lambda u, v: V(x-W-.1+u*(W*2+.2), y+D+.05+v*1.05, 3.40-v*.70-.10*abs(sin(u*pi*6))*v**3); stripes(M, f, 7)
    for s in (-1, 1): M.tube('gild', [(x+s*(W+.05), y+D+1.05, -.1), (x+s*(W+.05), y+D+1.08, 2.72)], .065, lod(7, 4)); M.ball('gild', (x+s*(W+.05), y+D+1.08, 2.85), .13, seg=lod(10, 5))
    # an archers' stand under a second gilt roof, behind the goods
    ax, ay = 5.0, -5.0
    for s in (-1, 1):
        for t in (-1, 1): timber(M, (ax+s*1.25, ay+t*.55, -.4), (ax+s*1.0, ay+t*.45, 4.3), .22, .22, 'twig', (1,0,0))
    M.box('leather', (ax, ay, 3.35), (2.45,1.30,.20), bevel=lod(.03, 0))
    for t in (-1, 1): M.box('house', (ax, ay+t*.62, 3.55), (2.5,.10,.62), bevel=0); M.box('gild', (ax, ay+t*.62, 4.17), (2.55,.14,.10), bevel=0)
    M.box('gild', (ax, ay, 5.55), (2.75,1.65,.14), bevel=0); pyramid(M, 'gild', (ax, ay, 5.69), 1.55, 1.00, 1.35)
    for s in (-1, 1):
        for t in (-1, 1): timber(M, (ax+s*1.05, ay+t*.48, 4.2), (ax+s*1.20, ay+t*.62, 5.6), .14, .14, 'twig', (1,0,0))
    for s in (-1, 1):   # great bows hung on it
        P = [V(ax+s*.62+.0*i, ay+.72, 2.05+1.0*cos(i/8*pi)) for i in range(9)]; P = [p+V(s*.42*sin(i/8*pi), 0, 0) for i, p in enumerate(P)]; M.tube('tawny', P, .065, lod(7, 4)); M.tube('leather', [P[0], P[-1]], .032, lod(4, 3))
    for s in (-1, 1):   # the frame of the wheel is tipped with gold
        timber(M, (s*1.70, AXLE.y, 4.0), (s*1.70, AXLE.y, 5.6), .18, .18, 'twig', (1,0,0)); pyramid(M, 'gild', (s*1.70, AXLE.y, 5.55), .34, .34, .75)
        f = lambda u, v, s=s: V(s*(1.80+v*.75), AXLE.y-1.0+u*2.0, 5.25-v*.50-.08*abs(sin(u*pi*3))*v**3)
        k, j = lod((9, 3), (3, 1)); drape(M, f, [i/k for i in range(k+1)], [i/j for i in range(j+1)], lambda i, q: 'house' if int(i*3/k) != 1 else 'band', 'house', (0,0,1), .03)
    # the toll bar beside the way in, striped
    px, py = 6.1, 3.3; M.box('white', (px, py, -.3), (.45,.45,1.45), bevel=lod(.05, 0)); M.ball('gild', (px, py, 1.30), .18, seg=lod(10, 5))
    a, b = V(px, py+.1, 1.0), V(px-.55, py+2.0, 2.9)
    for i in range(5): timber(M, a.lerp(b, i/5), a.lerp(b, (i+1)/5), .16, .16, 'house' if i % 2 else 'band', (1,0,0))

def reeds(M, at, h, r, lean=(0,0), n=13, seed=0, tie=True):
    """A bundle of reeds bound tight, their heads spreading like a fan of green with brown cattails."""
    rng = random.Random(seed); at = Vector(at); top = at+V(lean[0], lean[1], h)
    limb(M, 'laurel', [at+V(0,0,-.3), at.lerp(top,.30), at.lerp(top,.58)], r, r*.80, lod(8, 4), lod(.22, 0), seed)
    for i in range(lod(n-3, 4)):
        a = i*2.4; k = (.30+.70*rng.random()); o = V(cos(a), sin(a), 0); p = at.lerp(top, .54)+o*r*.55; q = top+o*r*(.6+2.2*k)+V(0,0,rng.uniform(-.2,.5)-h*.16*k*k)
        M.tube('laurel2' if i % 2 else 'stem', [p, p.lerp(q,.55)+o*.02+V(0,0,.35), q] if not FAR else [p, q], lod(.075, .15), lod(5, 3), .032)
        if i % 3 == 0 and not FAR: d = (q-p.lerp(q,.55)-V(0,0,.35)).normalized(); M.tube('russet', [q-d*.10, q+d*.36], .10, 6, .07)
    if tie:
        for z in (.20, .46) if not FAR else (.46,): ring_(M, 'house', at.lerp(top, z), (0,0,1), r*1.02, lod(.09, .12), lod(12, 5), lod(5, 3))
def root(M, pts, r0, r1, seed=0):
    limb(M, 'bark', spline(pts, lod(3, 1)), r0, r1, lod(8, 4), lod(.22, 0), seed)
def leaf(bm, p, d, l, w):
    """A pointed leaf with a little body, so that it is seen from both sides."""
    d = d.normalized(); x = side(d); n = x.cross(d); q = [bm.verts.new(v) for v in (p, p+d*l*.45+x*w, p+d*l, p+d*l*.45-x*w, p+d*l*.45+n*w*.45, p+d*l*.45-n*w*.2)]
    for f in ((0,1,4),(1,2,4),(2,3,4),(3,0,4),(1,0,5),(2,1,5),(3,2,5),(0,3,5)): bm.faces.new([q[i] for i in f])
def foliage(M, c, r, seed, m='stem'):
    """A clump of big leaves: a small heart and points all round it, drooping."""
    cobble(M, m, c, r*(.62 if not FAR else .95), seed, (1.15,1.15,.8), 1)
    rng = random.Random(seed); c = Vector(c); out = {m: bmesh.new(), 'laurel2': bmesh.new()}; n = lod(int(7+r*10), 4)
    for i in range(n):
        z = 1-1.55*(i+.5)/n; a = i*2.4; o = V(cos(a)*math.sqrt(1-z*z), sin(a)*math.sqrt(1-z*z), z); d = o+V(0,0,-.45)+V(rng.uniform(-.3,.3), rng.uniform(-.3,.3), 0); leaf(out['laurel2' if i % 3 == 0 and z > 0 else m], c+o*r*.45, d, r*lod(.95, 1.2), r*lod(.26, .42))
    for k, bm in out.items(): put(M, k, bm, False)

@model(True)
def works_3(M):
    """Euphrates: bundles of reeds, a round roof of reeds, roots as thick as a man over the frame. The roots break the stone."""
    M.fine = 9; M.floor = .45; M.grime = .8; x, y = -5.0, -3.45
    # the reed house: ribs of bound reeds bent together into one round roof
    seg = lod(20, 9)
    M.lathe('tawny', (x,y,-.3), [(1.85,0),(1.90,1.2),(1.80,2.3),(.02,2.3)], seg)
    M.lathe('laurel', (x,y,1.85), [(1.85,0),(2.40,.02),(2.38,.30),(2.12,1.25),(1.62,2.30),(.92,3.20),(.35,3.85),(.22,4.20),(.02,4.22)], lod(36, 9), lobes=0 if FAR else 18, depth=lod(.06, 0))
    n = lod(10, 5)
    for i in range(n if not FAR else 0):
        a = i/n*tau+.2; o = V(cos(a), sin(a), 0); base = V(x,y,0)
        limb(M, 'laurel2', [base+o*r+V(0,0,z) for r, z in ((2.02,-.2),(2.06,1.6),(2.44,2.1),(2.20,3.1),(1.68,4.2),(.96,5.1),(.36,5.8),(.26,6.3))], .17, .09, lod(7, 4), .0, i)
    for z, r in ((1.0, 1.95), (3.45, 2.13), (4.95, 1.14)) if not FAR else ((3.45, 2.13),): ring_(M, 'house', (x,y,z), (0,0,1), r+.07, .11, lod(18, 9), lod(5, 3))
    reeds(M, (x,y,5.9), 1.7, .26, n=15, seed=3, tie=False)
    M.box('pit', (x+.45, y+1.78, -.05), (.95,.20,1.75), bevel=lod(.06, 0)); cloth_down(M, (x+.45, y+1.98, 1.95), 1.15, 1.15, (0,1,0), 1, .3, .05)
    # tall bundles round the yard
    for i, (bx, by, h, r, lx, ly) in enumerate(((2.5,-5.0,5.6,.36,-.3,-.2),(3.8,-5.2,6.8,.42,.1,-.3),(5.2,-5.0,5.0,.34,.4,.0),(6.3,-4.6,5.9,.36,.2,.1),(-6.5,-1.35,4.4,.30,-.2,.1),(6.55,-2.2,4.8,.32,.2,.2))): reeds(M, (bx, by, 0), h, r, (lx, ly), 10, i+5)
    # roots: they come out of the rock and take the frame of the wheel
    Y, Z = AXLE.y, AXLE.z
    for s in (-1, 1):
        root(M, [(s*3.3, Y+2.9, -.45), (s*2.35, Y+2.55, .30), (s*1.78, Y+2.0, .80), (s*1.90, Y+1.25, 2.2), (s*1.62, Y+.55, 3.3), (s*1.72, Y-.10, 4.7), (s*1.55, Y-.70, 5.2), (s*1.35, Y-1.05, 4.7)], .36, .09, s+2)
        FAR or root(M, [(s*2.9, Y-3.2, -.45), (s*1.95, Y-2.6, .45), (s*1.62, Y-1.75, 1.5), (s*1.88, Y-.95, 2.3), (s*1.70, Y-.35, 3.6), (s*1.75, Y+.60, 4.35), (s*1.50, Y+1.05, 3.9)], .32, .08, s+7)
        FAR or root(M, [(s*2.2, Y+2.45, .2), (s*2.5, Y+3.3, .30), (s*2.0, Y+3.9, .05), (s*2.3, Y+4.5, -.3)], .20, .07, s+11)
        FAR or root(M, [(s*1.95, Y+1.2, 2.1), (s*2.45, Y+.6, 1.3), (s*2.25, Y-.4, .5), (s*2.7, Y-1.4, -.3)], .18, .08, s+13)
        for p, r in (((s*1.85, Y-.45, 5.25), .55), ((s*1.95, Y+.55, 4.55), .40), ((s*1.85, Y+1.55, 2.15), .34), ((s*1.95, Y-1.2, 2.45), .30)) if not FAR else (((s*1.85, Y-.45, 5.25), .7),): foliage(M, p, r, int(p[2]*7)+s+9)
    root(M, [(-6.9,-1.6,-.4), (-6.5,-2.2,.7), (-6.95,-3.0,2.2), (-6.6,-3.7,3.2), (-6.0,-4.3,3.0)], .30, .08, 21)
    root(M, [(1.6,-3.3,-.3), (1.35,-4.0,.9), (2.0,-4.7,1.7), (2.9,-4.9,1.4), (3.6,-4.6,-.2)], .24, .12, 23)
    for p, r in (((-6.75,-3.1,2.6), .50), ((-6.2,-4.2,3.2), .40), ((1.9,-4.65,1.95), .45), ((-3.3,-4.9,3.0), .55)) if not FAR else (): foliage(M, p, r, int(abs(p[0])*9))
    A = [(-3.6,-3.0,-.5), (-3.0,-3.35,2.6), (-2.3,-3.3,5.4), (-.9,-3.45,7.9), (.9,-3.6,8.55), (2.5,-3.75,7.4), (3.6,-3.9,5.0), (3.5,-4.2,2.3), (4.4,-4.4,-.4)]
    root(M, A, .58, .34, 31); FAR or root(M, [(x_+.25*sin(i*2.0), y_-.45*cos(i*1.9), z_+.42*sin(i*1.4+1)) for i, (x_, y_, z_) in enumerate(A)], .26, .14, 37)
    for p, r_ in (((-2.4,-3.3,5.9), .75), ((-1.0,-3.45,8.4), 1.0), ((1.1,-3.6,9.0), .85), ((3.0,-3.8,6.7), .80), ((3.75,-4.0,4.2), .55)): foliage(M, p, r_, int(p[2]*11))
    for i, (p, l) in enumerate(() if FAR else (((-1.6,-3.2,7.0), 2.0), ((1.9,-3.45,7.7), 2.6), ((3.4,-3.55,5.2), 1.7))): M.tube('stem', [V(*p), V(*p)+V(.12,.15,-l*.5), V(*p)+V(-.05,.2,-l)], lod(.06, .10), lod(5, 3), .032); foliage(M, V(*p)+V(-.05,.2,-l), .24, i+60, 'laurel2')
    for p in ((-2.45, Y+2.9, .0), (2.55, Y-2.9, .0), (-2.2, Y-2.6, .0)): stone(M, p, .8, .7, .55, int(p[0]*3), 'ash', .7, p[1])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): f, FAR = REG[n]; camps.FAR = FAR; M = Model(n); f(M); camps.report(M, OUT)
