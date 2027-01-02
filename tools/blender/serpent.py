"""The crooked serpent (Isaiah 27:1, Job 41): python3 tools/blender/serpent.py [name ...]  ->  assets/models/serpent/
Units are those of the serpents of the grass, as big: native/src/crooked.rs draws it three times larger. +Y is ahead, Z up, a ring of the body lies round its
own middle, the head has its origin where the neck joins it. Every model has a NAME_far for the distance.
What tells it from the others at 200 m is the outline, so that comes first: a long wedge of a skull with jaws, a crown of crooked horns, a back of hooked plates
like a broken saw, and no wings at all."""
import sys, os, math, random, json, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, kit  # noqa: F401  (bpy first: bmesh exists only once it is loaded)
from kit import Model
from detail import Loft
from mathutils import Vector, noise
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; V = lambda *q: Vector(q)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/serpent'); REG = {}; FAR = False
# Pale: hoary, as Job 41:32 has it. The names are slots in mats.gd.
kit.COL.update(hoar=(.80,.72,.62), hoarunder=(.12,.07,.22), crownhorn=(.55,.22,.14), hoar2=(.62,.56,.68), hoarbelly=(.86,.62,.44), hoarcrest=(.50,.38,.66), bare=(.80,.24,.34), scar=(.62,.22,.30), tusk=(.90,.84,.66), maw=(.45,.07,.16), sloughed=(.74,.68,.55), eye=(.95,.55,.06), dawn=(1,.84,.50), fawn=(.42,.2,.09), feather=(.9,.88,.84), clod=(.3,.16,.08), clod2=(.18,.1,.06))
def model(f): REG[f.__name__] = (f, False); REG[f.__name__+'_far'] = (f, True); return f
def lod(near, far): return far if FAR else near

# ---------------------------------------------------------------- what everything is made of
def put(M, m, bm, smooth=True): M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=smooth)
def skin_(M, m, S, nu, nv, cap=True):
    """A closed skin over S(u, v), u along, v around."""
    bm = bmesh.new(); R = [[bm.verts.new(S(i/nu, j/nv)) for j in range(nv)] for i in range(nu+1)]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[j], a[(j+1)%nv], b[(j+1)%nv], b[j])) for j in range(nv)]
    if cap: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def shields(M, m, S, items, lift=0., under=None):
    """Scales over a surface S(u, v), each a shield: broad and tucked in at the front, a keel, a point that stands a little off behind.
    items: [(u front, u length, v middle, v half width, height)]. lift: they stand up about their front edge, and show what is under them."""
    bm = bmesh.new()
    def N(u, v): e = 1e-3; q = (S(min(1,u+e), v)-S(max(0,u-e), v)).cross(S(u, v+e)-S(u, v-e)); return q.normalized() if q.length > 1e-12 else V(0,0,1)
    for uf, ul, v, w, t in items:
        L = (S(min(1,uf), v)-S(max(0,uf-ul), v)).length
        def P(a, b, h):   # a: back from the front edge 0..1, b: across -1..1, h: off the skin
            u = uf-ul*a*(1-.22*lift); q = S(min(max(u,0),1), v+w*b); n = N(min(max(u,.001),.999), v+w*b); n = n if n.dot(q-V(0, q.y, 0)) > 0 else -n
            return q+n*(h+lift*L*a*.55)
        ring = [(0,-.72,.02), (0,.72,.02), (.50,1.0,t*.62), (1.0,0,t*1.05), (.50,-1.0,t*.62)]
        if FAR:
            q = [bm.verts.new(P(a, b, h+.04)) for a, b, h in ((0,0,.02), (.5,1,t*.6), (1,0,t), (.5,-1,t*.6))]; bm.faces.new(q[::-1]); continue
        top = [bm.verts.new(P(a, b, h+.05)) for a, b, h in ring]; k = bm.verts.new(P(.46, 0, t*1.45+.05))
        for i in range(5): bm.faces.new((top[(i+1)%5], top[i], k))
        if lift > 0:   # seen from below as well
            low = [bm.verts.new(P(a, b, h)) for a, b, h in ring]; bm.faces.new(low)
            for i in range(1,5): bm.faces.new((top[i], top[(i+1)%5], low[(i+1)%5], low[i]))
        else:
            low = [bm.verts.new(P(a, b, -.06)) for a, b, h in ring]
            for i in range(1,5): bm.faces.new((top[i], top[(i+1)%5], low[(i+1)%5], low[i]))
    put(M, m, bm)
def crown_(pts, k=1.12):
    r = V(*pts[0]); return [r+(V(*p)-r)*k for p in pts]
def crown(M, pts, r0, r1=.03, seg=10):
    """A horn of the crown: two bands of gold at its root, and its last kink plum, so that it stands off the sky."""
    P = [V(*p) for p in pts]; n = len(P)-1; at = lambda i: r1+(r0-r1)*(1-i/n)**.85
    horn(M, 'crownhorn', P[:n], r0, at(n-1), seg, .11); horn(M, 'hoarcrest', P[n-1:], at(n-1)*1.04, r1, seg)
    if not FAR:
        for t in (.45, .85): d = (P[1]-P[0]).normalized(); horn(M, 'gild', [P[0].lerp(P[1], t)-d*.09, P[0].lerp(P[1], t)+d*.09], r0*(1-t/n*.85)*1.18, r0*(1-t/n*.85)*1.16, seg)
def horn(M, m, pts, r0, r1=.02, seg=8, ridges=0., flat=1.):
    """A tapering horn through pts, straight from one to the next: its kinks are what makes it crooked. ridges: rings of growth."""
    P = [V(*p) for p in pts]; K = []
    for a, b in zip(P, P[1:]):
        n = lod(max(2, int((b-a).length/.55)), 1); K += [a.lerp(b, i/n) for i in range(n)]
    K.append(P[-1]); seg = lod(seg, 4); bm = bmesh.new(); R = []; n = len(K); x = (K[1]-K[0]).normalized().cross(V(1,0,.13)).normalized()
    for i, p in enumerate(K):
        d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); x = (x-d*x.dot(d)).normalized(); y = d.cross(x); r = r1+(r0-r1)*(1-i/(n-1))**.85; r *= 1+(ridges if i % 2 and not FAR else 0)
        R.append([bm.verts.new(p+x*cos(k/seg*tau)*r*flat+y*sin(k/seg*tau)*r) for k in range(seg)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k])) for k in range(seg)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def blade(M, m, pts, thick, x=0.):
    """A flat plate in the upright plane: outline [(y, z)], thick in the middle, sharp at the rim."""
    bm = bmesh.new(); O = [V(x, p[0], p[1]) for p in pts]; c = sum(O, V(0,0,0))/len(O); n = len(O)
    if FAR: bm.faces.new([bm.verts.new(p) for p in O]); bm.faces.new([bm.verts.new(p) for p in O][::-1]); put(M, m, bm, smooth=False); return
    R = [bm.verts.new(p) for p in O]
    for s in (-1, 1):
        k = bm.verts.new(c+V(s*thick, 0, 0))
        I = [bm.verts.new(c.lerp(p, .62)+V(s*thick*.8, 0, 0)) for p in O]
        for i in range(n):
            j = (i+1) % n; bm.faces.new((R[i], R[j], I[j], I[i])); bm.faces.new((I[i], I[j], k))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, smooth=False)

# ---------------------------------------------------------------- the body
def ell(w, h, y0, y1, zc=0., pinch=.06):
    """A ring of the body: S(u, v), u from y0 to y1, v from the top of the back round to the top again."""
    def S(u, v):
        a = v*tau; k = 1-pinch*(1-sin(min(max(u,0),1)*pi)); c, s = cos(a), sin(a); sq = lambda q: math.copysign(abs(q)**.88, q)
        return V(w*k*sq(s), y0+(y1-y0)*u, zc+h*k*sq(c))
    return S
def rows(S, lift, far_rows=1):
    """The scales of one ring: shut up one over the next, no space between (Job 41:16). Those of the back and sides are pale, two tones; the belly has broad cream plates."""
    A, B, C = [], [], []
    n = lod(11, 5); rr = lod(3, far_rows)
    for i in range(rr):
        uf = lod((.99, .68, .37)[i], .97); ul = lod(.47, .9)
        for k in range(n):
            v = (k+.5*(i % 2))/n; d = min(v, 1-v)   # 0 top of the back, .5 belly
            if d > .36: continue
            (B if d < .11 else A).append((uf, ul, v, lod(.69, .6)/n, lod(.22, .3)))
        for v in lod((.445, .555), (.5,)): C.append((uf-.03, ul*.92, v, lod(.066, .13), .09))
    return A, B, C
def ring(M, S, lift):
    skin_(M, 'bare' if lift else 'hoarunder', S, lod(4, 2), lod(22, 8))
    A, B, C = rows(S, lift); shields(M, 'hoar', S, A, lift); shields(M, 'hoar2', S, B, lift); shields(M, 'hoarbelly', S, C, lift*.3)
def saw(M, y, z, h, lean=1.):
    """One plate of the back: tall, hooked, with a second tooth behind. Its foot sits in the hide."""
    blade(M, 'hoarcrest', [(y+1.25,z-.3), (y+.55,z+h*.45), (y-.15,z+h*.72), (y-1.35*lean,z+h*1.0), (y-.75,z+h*.55), (y-.95,z+h*.40), (y-1.75*lean,z+h*.46), (y-1.15,z+h*.12), (y-1.3,z-.3)], .24)
    if not FAR: horn(M, 'tusk', [(0,y+.55,z+h*.45), (0,y-.15,z+h*.76), (0,y-1.45*lean,z+h*1.04)], .13, .02, 6)
def seg_(M, lift):
    S = ell(2.55, 2.40, -2.1, 1.9); ring(M, S, lift); saw(M, .25, 2.25, 3.1)
    for s in (-1, 1):   # a row of short hooks either side of the saw
        for y in lod((.9, -.9), ()): horn(M, 'hoarcrest', [(s*1.45,y+.3,1.9), (s*2.05,y-.2,2.65), (s*2.2,y-1.05,2.75)], .24, .02, 5)
@model
def seg(M): seg_(M, 0.)
@model
def seg_open(M): seg_(M, .55)   # its guard broken: every scale stands off, and the soft rose hide lies bare

def neck_(M, lift):
    S = ell(2.40, 2.30, -2.2, 2.0, pinch=.03); ring(M, S, lift); saw(M, .1, 2.15, 4.0, 1.15)
    for s in (-1, 1):   # a ruff of hooked quills, laid back: the neck is not a tube
        for k, (z, l) in enumerate(((1.35, 3.6), (.2, 3.0), (-.9, 2.2))):
            horn(M, 'hoarcrest' if k != 1 else 'hoar', [(s*2.0,.9,z), (s*(2.9+.2*(k == 0)),-.6,z+.45), (s*3.0,-1.2-l*.35,z+.3), (s*(3.5),-l*.95,z+.85)], .34, .02, 5, flat=.55)
@model
def neck(M): neck_(M, 0.)
@model
def neck_open(M): neck_(M, .55)

@model
def tail(M):
    """From the last ring to a crooked fork of blades. Its front is at y=+1.6, its tip at y=-13."""
    def S(u, v):
        a = v*tau; y = -12.0+13.6*u; k = .06+.94*u**1.15; kink = sin(u*9.0)*.55*(1-u)
        return V(2.4*k*sin(a)+kink, y, 2.25*k*cos(a)-.4*(1-u))
    skin_(M, 'hoar2', S, lod(14, 5), lod(16, 6))
    items = []; A = []; C = []
    for i in range(lod(9, 0)):
        u = 1-i*.105; n = max(5, 10-i)
        for k in range(n):
            v = (k+.5*(i % 2))/n
            (C if abs(v-.5) < .14 else (items if min(v, 1-v) < .12 else A)).append((u, .15, v, .69/n, .13*(1-i*.07)))
    shields(M, 'hoar', S, A); shields(M, 'hoar2', S, items); shields(M, 'hoarbelly', S, C)
    for i in range(lod(5, 3)):
        u = .9-i*lod(.17, .3); y = -12+13.6*u; k = .06+.94*u**1.15; saw(M, y, 2.0*k-.25, 2.0*k+.25)
    blade(M, 'hoarcrest', [(-10.6,0), (-11.8,1.3), (-12.4,2.9), (-14.4,3.6), (-13.3,1.6), (-13.9,.5), (-12.6,.0)], .2)
    blade(M, 'hoarcrest', [(-10.8,-.4), (-12.6,-.8), (-13.9,-1.5), (-12.0,-1.6), (-11.0,-1.1)], .18)
    horn(M, 'tusk', [(0,-11.0,.2), (0,-12.8,.1), (0,-13.6,.9), (0,-15.2,1.0)], .34, .02)

# ---------------------------------------------------------------- the head
UPPER = Loft([(-1.2,2.30,2.20,1.20,0,2.2), (.4,2.75,2.35,1.00,0,2.3), (2.0,2.70,2.20,.62,.05,2.4), (3.4,2.00,1.55,.48,.0,2.4), (5.2,1.36,1.02,.42,-.02,2.6), (6.9,1.20,.92,.40,-.04,2.6), (8.2,1.22,1.08,.42,-.04,2.3), (9.1,.70,.62,.34,-.08,2.1), (9.45,.12,.14,.10,-.1,2)])
LOWER = Loft([(.0,2.20,.30,1.60,-.95,2.2), (1.6,2.45,.30,1.35,-.95,2.3), (3.4,1.75,.28,1.00,-.90,2.4), (5.4,1.18,.24,.78,-.82,2.5), (7.2,1.00,.22,.66,-.78,2.4), (8.3,.72,.22,.50,-.74,2.2), (8.85,.10,.08,.10,-.66,2)])
def lof(L): return lambda u, v: L(u*L.n, .25-v)   # v = 0 on top, as on the body
def half(M, m, L, part, keep):
    """Half of a loft's round: the palate of the upper jaw or the floor of the lower."""
    S = lof(L); nv = lod(12, 6); bm = bmesh.new(); nu = lod(14, 6); R = []
    for i in range(nu+1):
        u = i/nu; q = [S(u, v/48) for v in range(48)]; q = [p for p in q if keep(p, L.sec(u*L.n)[4])]; q.sort(key=lambda p: p.x)
        if len(q) < 2: q = [S(u, .0), S(u, .5)]
        R.append([bm.verts.new(q[round(j/nv*(len(q)-1))]) for j in range(nv+1)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[j], a[j+1], b[j+1], b[j])) for j in range(nv) if len({a[j], a[j+1], b[j+1], b[j]}) == 4]
    put(M, m, bm)
def tusks(M, L, z, way, sizes):
    """Teeth round about (Job 41:14): curved ivory along the rim of a jaw, the long ones at the front and the corner."""
    for y, l in sizes:
        u = next((i/200*L.n for i in range(201) if L.sec(i/200*L.n)[0] >= y), L.n); w = L.sec(u)[1]*.93
        for s in (-1, 1): horn(M, 'tusk', [(s*w, y, z), (s*(w+.16), y-.05, z+way*l*.6), (s*(w+.06), y-.28, z+way*l)], .11+l*.09, .015, 6)
EYE = V(1.82, 2.55, .98); EYE_R = .82
def eye(M, s):
    c = V(s*EYE.x, EYE.y, EYE.z); n = V(s*.90, .40, .16).normalized(); x = V(0,0,1).cross(n).normalized(); y = n.cross(x)
    M.ball('eye', c, EYE_R, seg=lod(28, 8))
    def lens(m, w, h, lift):   # a shape lying on the ball, so that the slit sits on it and never sinks in
        bm = bmesh.new(); k = lod(16, 6); at = lambda a, r: c+(n*1.0+x*cos(a)*w*r+y*sin(a)*h*r).normalized()*(EYE_R+lift); mid = bm.verts.new(c+n*(EYE_R+lift)); R = [[bm.verts.new(at(i/k*tau, r)) for i in range(k)] for r in (.55, 1.0)]
        for i in range(k): j = (i+1) % k; bm.faces.new((mid, R[0][i], R[0][j])); bm.faces.new((R[0][i], R[1][i], R[1][j], R[0][j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
    lens('dark', .15, .70, .02)
    if not FAR: M.ball('feather', c+(n+y*.34+x*s*.30).normalized()*(EYE_R+.03), .11, seg=8)
    # the brow over it: a heavy ridge that runs back into the crown, and a rim below
    horn(M, 'hoar', [(s*1.25,4.1,1.35), (s*2.35,3.0,2.0), (s*2.75,1.6,2.25), (s*3.0,.2,2.95), (s*3.45,-1.6,3.0)], .46, .05, 8, .10)
    horn(M, 'hoarcrest', [(s*1.6,3.55,.35), (s*2.55,2.6,.0), (s*2.75,1.4,.25), (s*2.9,.6,.9)], .24, .08, 6)
def lid(M, s, name, up):
    """A lid: a shell round the ball, open as built. Turned about the x axis of its own origin it shuts (crooked.rs)."""
    c = V(s*EYE.x, EYE.y, EYE.z); M.part(name, c); n = V(s*.90, .40, .16).normalized(); fw = V(0,0,1).cross(n).normalized(); zz = n.cross(fw)
    bm = bmesh.new(); k = lod(12, 6); R = []
    for i in range(4):
        el = math.radians((30 if up else -36)+(i/3)*(104 if up else -66)); row = []
        for j in range(k+1):
            th = (j/k-.5)*math.radians(160); e = el*cos(th*.75)**.4 if i == 0 else el; d = n*cos(th)*cos(e)+fw*sin(th)*cos(e)+zz*sin(e); row.append(bm.verts.new(c+d*(EYE_R+.19-.012*i)))
        R.append(row)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[j], a[j+1], b[j+1], b[j]) if up else (a[j], b[j], b[j+1], a[j+1])) for j in range(k)]
    put(M, 'hoar2', bm)
    if not FAR: M.tube('gild', [R_ for R_ in [c+(n*cos(t)*cos(math.radians(30 if up else -36)*cos(t*.75)**.4)+fw*sin(t)*cos(math.radians(30 if up else -36)*cos(t*.75)**.4)+zz*sin(math.radians(30 if up else -36)*cos(t*.75)**.4))*(EYE_R+.21) for t in [(j/10-.5)*math.radians(160) for j in range(11)]]], .075, 6)
@model
def head(M):
    """A wedge of a skull with long jaws, two eyes like the eyelids of the morning, and a crown of crooked horns. No face of a man anywhere on it."""
    S = lof(UPPER); skin_(M, 'hoar2', S, lod(30, 10), lod(28, 10))
    half(M, 'maw', UPPER, 'body', lambda p, z: p.z < z-.3)
    # scales over the skull, small on the snout, broad at the back
    A, B = [], []
    if not FAR:
        for i, (uf, ul, n) in enumerate(((.93,.11,8), (.85,.11,9), (.77,.11,9), (.69,.12,10), (.60,.13,11), (.50,.14,12), (.39,.15,13), (.27,.16,14), (.15,.15,14))):
            for k in range(n):
                v = (k+.5*(i % 2))/n; d = min(v, 1-v)
                if d > .27: continue
                (B if d < .08 else A).append((uf, ul, v, .68/n, .10))
    else:
        for uf in (.75, .4): A += [(uf, .35, v, .09, .12) for v in (0, .16, .84)]
    shields(M, 'hoar', S, A); shields(M, 'hoar2', S, B)
    # nostrils, on a knob at the end of the snout: smoke goes out of them (Job 41:20)
    for s in (-1, 1):
        M.ball('hoar', (s*.62,8.35,.78), .50, (1,1.25,.85), lod(14, 6))
        M.ball('maw', (s*.78,8.80,.92), .16, (1,.6,1.2), lod(10, 4))
        if not FAR: horn(M, 'hoarcrest', [(s*1.0,8.15,.95), (s*1.28,7.4,1.5), (s*1.2,6.6,1.55)], .2, .02, 6)
    for s in (-1, 1): eye(M, s)
    tusks(M, UPPER, -.30, -1, lod([(8.55,1.25), (7.75,.55), (6.8,.45), (5.8,.6), (4.7,.5), (3.6,.95), (2.6,.55)], [(8.4,1.2), (3.6,.9)]))
    # the crown: seven long horns and their like, every one bent twice, swept back and up. One was broken long ago
    for s in (-1, 1):
        if s < 0: crown(M, crown_([(s*1.5,.9,1.85), (s*2.3,-1.2,3.9), (s*2.2,-3.6,4.2), (s*3.2,-5.6,6.9), (s*3.0,-8.6,7.4)]), .82)
        else:
            horn(M, 'crownhorn', crown_([(s*1.5,.9,1.85), (s*2.3,-1.2,3.9), (s*2.2,-3.6,4.2), (s*2.65,-4.5,5.35)]), .82, .40, 10, .11)
            end = crown_([(s*1.5,.9,1.85), (s*2.65,-4.5,5.35)])[1]
            for d, l in (((.15,-.25,.55), .9), ((-.2,-.5,.25), .55), ((.3,-.45,.1), .5)): horn(M, 'tusk', [end+V(*d)*.25, end+V(*d)*l*1.3], .2, .02, 5)   # what is left of it: splinters
        horn(M, 'crownhorn', crown_([(s*2.2,.1,1.0), (s*3.5,-1.8,1.9), (s*3.5,-3.9,1.5), (s*4.5,-6.2,2.9)]), .60, .03, 8, .11)
        horn(M, 'hoarcrest', [(s*2.35,-.2,.0), (s*3.4,-1.8,-.1), (s*3.3,-3.2,-.8), (s*4.0,-4.8,-.5)], .40, .02, 7, .08)
        horn(M, 'crownhorn', crown_([(s*.65,1.7,2.1), (s*.95,.2,3.9), (s*.8,-1.7,4.3), (s*1.15,-3.0,6.0)]), .40, .02, 8, .11)
        M.ball('gild', (s*1.66,.55,2.22), .72, (1,.8,1), lod(12, 5))
    # the ridge down the middle: a comb of hooked blades from the snout to the nape, rising
    for y, h, z in ((6.1,.8,.8), (4.7,1.0,1.0), (3.2,1.45,1.55), (1.45,2.2,2.1), (-.35,3.3,1.95)):
        blade(M, 'hoarcrest', [(y+.7,z-.25), (y+.05,z+h*.55), (y-1.45,z+h), (y-.8,z+h*.45), (y-1.25,z+h*.28), (y-.85,z-.25)], .17)
    # an old welt across the snout and down one cheek
    horn(M, 'scar', [(-1.05,6.3,.55), (-.3,6.0,.98), (.6,5.55,.98), (1.35,4.9,.35), (1.6,4.4,-.15)], .14, .04, 6)
    if not FAR: horn(M, 'scar', [(-.75,7.0,.55), (.05,6.75,.93), (.85,6.3,.62)], .11, .03, 5)
    for s in (-1, 1): lid(M, s, 'lid%d' % (0 if s < 0 else 1), True)
    for s in (-1, 1): lid(M, s, 'lid%d' % (2 if s < 0 else 3), False)
    # the lower jaw, hinged far back
    H = V(0, .3, -.55); M.part('jaw', H); Q = lof(LOWER); skin_(M, 'hoar2', Q, lod(24, 8), lod(24, 8))
    half(M, 'maw', LOWER, 'jaw', lambda p, z: p.z > z+.1)
    J, K = [], []
    if not FAR:
        for i, (uf, ul, n) in enumerate(((.9,.13,8), (.79,.14,9), (.67,.14,10), (.55,.15,11), (.42,.16,12), (.29,.17,13), (.16,.15,13))):
            for k in range(n):
                v = (k+.5*(i % 2))/n
                if min(v, 1-v) < .27: continue
                (K if abs(v-.5) < .12 else J).append((uf, ul, v, .68/n, .09))
    else: J = [(.6, .5, v, .1, .1) for v in (.3, .7)]
    shields(M, 'hoar', Q, J); shields(M, 'hoarbelly', Q, K)
    tusks(M, LOWER, -.72, 1, lod([(8.1,.95), (7.0,.45), (5.9,.4), (4.9,.7), (3.8,.4), (2.8,.45)], [(7.9,.9)]))
    for y, l in ((6.6,1.3), (5.2,1.0), (3.9,.8)):   # a beard of spines under the chin, hooked back like the crown
        horn(M, 'hoarcrest', [(0,y,-1.45-(5.4-y)*.1), (0,y-.55,-1.9-l*.6-(5.4-y)*.1), (0,y-1.5,-2.0-l-(5.4-y)*.1)], .26, .02, 5, flat=.5)
    for s in (-1, 1): horn(M, 'tusk', [(s*2.1,1.0,-1.5), (s*3.0,-.7,-2.2), (s*2.9,-2.2,-2.0), (s*3.6,-3.6,-2.7)], .38, .02, 7, .1)

# ---------------------------------------------------------------- what lies about
@model
def scar(M):
    """An old wound healed: three welts across a flank, to lay on any ring."""
    S = ell(2.55, 2.40, -2.1, 1.9)
    for k, (v0, v1, u, r) in enumerate(((.13, .30, .80, .12), (.16, .33, .60, .14), (.20, .31, .44, .10))):
        P = [S(u-.35*t+.04*sin(t*7+k), v0+(v1-v0)*t) for t in [i/6 for i in range(7)]]; P = [p+V(p.x, 0, p.z).normalized()*.40 for p in P]; horn(M, 'scar', P[:4], r*.4, r, 6); horn(M, 'scar', P[3:], r, r*.3, 6)
@model
def mound(M):
    """Earth heaved up where the body goes through the ground, or swims under it. 5 across, lies along Y, to be scaled with the body."""
    rng = random.Random(5)
    for k in range(lod(16, 5)):
        x = rng.uniform(-1, 1); x = math.copysign(abs(x)**.7, x)*1.6; y = rng.uniform(-2.2, 2.2); r = rng.uniform(.35, 1.2)*lod(1, 1.4); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=lod(2, 1), radius=r)
        for v in bm.verts: v.co *= 1+.35*noise.noise(v.co*2.1+V(k,0,0)); v.co.z *= .55; v.co += V(x, y, .15*r)
        put(M, ('clod', 'clod2', 'clod', 'clod2')[k % 4], bm, smooth=False)
@model
def coal(M):
    """A heap of coals its breath has kindled (Job 41:21), a metre across."""
    rng = random.Random(8)
    for k in range(lod(11, 4)):
        a = rng.random()*tau; d = rng.random()**.6*.55; r = rng.uniform(.12, .26); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        for v in bm.verts: v.co *= 1+.4*noise.noise(v.co*5+V(k,0,0)); v.co.z *= .7; v.co += V(cos(a)*d, sin(a)*d, r*.4)
        put(M, ('glow', 'glow', 'maw')[k % 3], bm, smooth=False)
    for k in range(lod(5, 2)):
        a = rng.random()*tau; d = rng.random()*.35; h = rng.uniform(.6, 1.2); horn(M, 'glow', [(cos(a)*d, sin(a)*d, .1), (cos(a)*d*1.3+.1, sin(a)*d*1.3, h*.6), (cos(a)*d-.05, sin(a)*d, h)], .14, .01, 5)
@model
def breath(M):
    """Burning lamps and sparks of fire out of its mouth (Job 41:19): a sheaf of tongues from the origin along +Y, 10 long."""
    rng = random.Random(19)
    for k in range(lod(17, 6)):
        a = k*2.39996; d = math.sqrt((k+.5)/17); w = V(cos(a)*d, 0, sin(a)*d*.7); l = 10*(1-.45*d)*(.8+.2*rng.random()); P = [(0,.0,0)]
        for i in range(1, 6):
            t = i/5; P.append((w.x*2.4*t+.3*sin(t*9+k)*t, l*t, w.z*2.4*t+.3*cos(t*11+k)*t))
        horn(M, ('glow', 'halo', 'glow', 'dawn')[k % 4], P[:3], .06, .34*(1-d*.4), 5); horn(M, ('glow', 'halo', 'glow', 'dawn')[k % 4], P[2:], .34*(1-d*.4), .01, 5)
    for k in range(lod(22, 6)):
        y = rng.uniform(3, 11.5); r = y*.3; M.ball('halo' if k % 2 else 'glow', (rng.uniform(-r, r), y, rng.uniform(-r*.7, r)), rng.uniform(.06, .17), seg=6)
@model
def sloughed(M):
    """The skin it shed, forty metres of it, in metres: a pale empty husk that lies where it was drawn out, crooked, fallen in, open at the mouth end."""
    rng = random.Random(40)
    def mid(u): return V(3.6*sin(u*7.3)+1.3*sin(u*17.0), 20-40*u, 0)
    def wide(u): return (2.0*min(1, .55+u*3.0)*(1-.86*max(0, (u-.45)/.55)**1.4))
    def S(u, v):
        a = v*tau; d = (mid(min(1, u+.01))-mid(max(0, u-.01))).normalized(); x = V(-d.y, d.x, 0); w = wide(u); fold = 1+.22*noise.noise(V(u*31, cos(a)*2.0, sin(a)*2.0))
        h = max(cos(a), 0)*w*(.30+.55*max(0, noise.noise(V(u*9.0, 3, 0))+.3)+.8*max(0, 1-u*9)) + .05
        return mid(u)+x*sin(a)*w*1.12*fold+V(0, 0, h*fold if cos(a) > 0 else .04+.03*cos(a))
    skin_(M, 'sloughed', S, lod(110, 24), lod(24, 8), cap=False)
    A = []
    for i in range(lod(64, 0)):
        u = .985-i*.0153; n = 7
        for k in range(n):
            v = ((k+.5*(i % 2))/n)*.56-.28
            if rng.random() < .86: A.append((u, .019, v % 1.0, .032, .06))
    shields(M, 'sloughed', S, A)
    for i in range(lod(30, 10)):   # the plates of its back came off with it, lying over
        u = .05+i*(.9/lod(29, 9)); p = S(u, 0); w = wide(u); d = (mid(u)-mid(min(1, u+.02))).normalized(); x = V(-d.y, d.x, 0); bm = bmesh.new()
        f = [bm.verts.new(q) for q in (p+d*w*.35, p-d*w*.2+x*w*.45+V(0,0,w*.5), p-d*w*.75+x*w*.7+V(0,0,w*.3), p-d*w*.35)]; bm.faces.new(f); bm.faces.new([bm.verts.new(q.co) for q in f][::-1]); put(M, 'sloughed', bm, smooth=False)
    if not FAR:   # the empty sockets of its eyes, and the lip of the open end
        M.tube('sloughed', [S(0.004, j/20) for j in range(21)], .16, 6)
        for s in (-1, 1): q = S(.035, s*.09 % 1.0); M.tube('sloughed', [q+V(cos(a)*.45, sin(a)*.45, .1) for a in [i*tau/10 for i in range(11)]], .09, 5)

def measure(path):
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20+n]); A = j['accessors']
    return sum(A[p['attributes']['POSITION']]['count'] for m in j['meshes'] for p in m['primitives'])
def build(name):
    global FAR
    f, FAR = REG[name]; M = Model(name); M.fine = 99; f(M); M.floor = .25
    os.makedirs(OUT, exist_ok=True); tris = M.export(OUT, far=2.2); c = measure(os.path.join(OUT, name+'.glb')); print('SERPENT %-12s %6d corners %6d triangles' % (name, c, tris), flush=True); return c
def tally():
    """The whole body as crooked.rs lays it: head, neck, 25 rings, tail, two scars."""
    for tail_, far, most in (('', 'near', 60000), ('_far', 'far', 6000)):
        p = lambda n: os.path.join(OUT, n+tail_+'.glb')
        if all(os.path.exists(p(n)) for n in ('head','neck','seg','tail','scar')):
            c = {n: measure(p(n)) for n in ('head','neck','seg','tail','scar')}; all_ = c['head']+c['neck']+25*c['seg']+c['tail']+2*c['scar']
            print('WHOLE %-4s %6d corners, at most %d %s' % (far, all_, most, '' if all_ <= most else 'OVER'))
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): build(n)
    tally()
