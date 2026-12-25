"""Construction detail on top of kit.Model: curved shells, overlapping plates, seams, hatches, vents, ladders, rails.
A surface here is a function P(u, v) -> point. Plates are cut from it, so they follow any curve."""
import bmesh, math, random
from mathutils import Vector, Matrix, Euler, noise
from kit import Model
tau = math.tau

def _n(P, u, v, e=1e-3): a = P(u+e, v) - P(u-e, v); b = P(u, v+e) - P(u, v-e); n = a.cross(b); return n.normalized() if n.length > 1e-12 else Vector((0,0,1))
class Loft:
    """Smooth body along Y. secs: [(y, half width, height above, depth below, centre z, squareness)], squareness 2 = round, 8 = box."""
    def __init__(s, secs, cx=0.): s.k = [tuple(q) + (3.,)*(6-len(q)) for q in secs]; s.cx = cx; s.n = len(secs) - 1
    def sec(s, u):
        u = min(max(u, 0), s.n); i = min(int(u), s.n-1); t = u-i; g = lambda j: s.k[min(max(j, 0), s.n)]; a, b, c, d = g(i-1), g(i), g(i+1), g(i+2)
        return [.5*(2*q1+(q2-q0)*t+(2*q0-5*q1+4*q2-q3)*t*t+(3*q1-q0-3*q2+q3)*t**3) for q0, q1, q2, q3 in zip(a, b, c, d)]
    def __call__(s, u, v):
        y, w, up, dn, z, e = s.sec(u); c, q = math.cos(v*tau), math.sin(v*tau); f = lambda x: math.copysign(abs(x)**(2/max(e, 1.2)), x)
        return Vector((s.cx + max(w, .001)*f(c), y, z + max(up if q > 0 else dn, .001)*f(q)))
class Quad:
    """Flat patch, corners counterclockwise seen from outside."""
    def __init__(s, a, b, c, d): s.c = [Vector(q) for q in (a, b, c, d)]
    def __call__(s, u, v): a, b, c, d = s.c; return a.lerp(b, u).lerp(d.lerp(c, u), v)
    def size(s): a, b, c, d = s.c; return ((b-a).length + (c-d).length)/2, ((d-a).length + (c-b).length)/2

def _put(M, bm, m, smooth=True): M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=smooth)
def plate(M, m, P, r, off=.0, thick=.05, cham=.015, nu=1, nv=1, out=None, warp=None, bm=None):
    """One plate over P(u0..u1, v0..v1), standing `thick` proud of the surface, with a chamfered rim."""
    own = bm is None; bm = bm or bmesh.new(); u0, u1, v0, v1 = r; um, vm = (u0+u1)/2, (v0+v1)/2; e = 1e-3
    lu = max((P(u1, vm)-P(u0, vm)).length, 1e-4); lv = max((P(um, v1)-P(um, v0)).length, 1e-4); cu, cv = min(cham/lu, .3)*(u1-u0), min(cham/lv, .3)*(v1-v0)
    sg = 1 if out is None else (1 if _n(P, um, vm).dot(out) > 0 else -1)
    def pt(u, v, h): n = _n(P, u, v)*sg; q = P(u, v) + n*h; return q + warp(q, n) if warp else q
    G = [[bm.verts.new(pt(u0+cu+(u1-u0-2*cu)*i/nu, v0+cv+(v1-v0-2*cv)*j/nv, off+thick)) for j in range(nv+1)] for i in range(nu+1)]; F = []
    for i in range(nu):
        for j in range(nv): F.append((G[i][j], G[i+1][j], G[i+1][j+1], G[i][j+1]))
    idx = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]; last = [G[i][j] for i, j in idx]
    for h in (off+thick-cham*.8, off-.01):
        ring = [bm.verts.new(pt(u0+(u1-u0)*i/nu, v0+(v1-v0)*j/nv, h)) for i, j in idx]
        for k in range(len(idx)): F.append((last[k], ring[k], ring[(k+1) % len(idx)], last[(k+1) % len(idx)]))
        last = ring
    fs = [bm.faces.new(f) for f in F]; fs[0].normal_update()
    if fs[0].normal.dot(_n(P, um, vm)*sg) < 0: bmesh.ops.reverse_faces(bm, faces=fs)
    if own: _put(M, bm, m)
def plates(M, m, P, us, vs, gap=.02, off=0., thick=.05, cham=.015, nu=1, nv=1, stagger=0., skip=None, jitter=0., out=None, warp=None, rng=None, tilt=0.):
    """Rows of plates on a grid of u and v borders. stagger shifts every second row, skip(i, j) leaves gaps."""
    rng = rng or random.Random(3); bm = bmesh.new()
    for i in range(len(us)-1):
        for j in range(len(vs)-1):
            if skip and skip(i, j): continue
            s = stagger*(vs[1]-vs[0]) if i % 2 else 0; um, vm = (us[i]+us[i+1])/2, (vs[j]+vs[j+1])/2; lu = max((P(us[i+1], vm)-P(us[i], vm)).length, .01); lv = max((P(um, vs[j+1])-P(um, vs[j])).length, .01); gu, gv = gap/lu/2*(us[i+1]-us[i]), gap/lv/2*(vs[j+1]-vs[j])
            plate(M, m, P, (us[i]+gu, us[i+1]-gu, vs[j]+s+gv, vs[j+1]+s-gv), off + jitter*rng.random(), thick, cham, nu, nv, out, warp, bm)
    _put(M, bm, m)
def hull(M, m, L, nu, nv, u0=0., u1=None, warp=None):
    """The closed body under the plates."""
    u1 = L.n if u1 is None else u1; bm = bmesh.new(); R = []
    for i in range(nu+1):
        u = u0+(u1-u0)*i/nu; R.append([bm.verts.new(L(u, j/nv)) for j in range(nv)])
        if warp:
            for j, v in enumerate(R[-1]): v.co += warp(v.co, _n(L, u, j/nv))
    for a, b in zip(R, R[1:]):
        for j in range(nv): bm.faces.new((a[j], a[(j+1) % nv], b[(j+1) % nv], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); _put(M, bm, m)

def _cut(rng, w, h, big):
    """Split a rectangle at random until no piece is longer than `big`. -> [(u0, u1, v0, v1)] in 0..1"""
    out = []; todo = [(0., 1., 0., 1.)]
    while todo:
        a, b, c, d = todo.pop(); lw, lh = (b-a)*w, (d-c)*h; lim = big*(.6+.8*rng.random())
        if max(lw, lh) <= lim or max(lw, lh) < .5: out.append((a, b, c, d)); continue
        t = rng.choice((.5, .5, .38, .62, .33)); t = t if max(lw, lh) > .9 else .5
        if lw > lh: k = a+(b-a)*t; todo += [(a, k, c, d), (k, b, c, d)]
        else: k = c+(d-c)*t; todo += [(a, b, c, k), (a, b, k, d)]
    return out
def clad(M, Q, m, big=1.5, thick=.045, gap=.03, rng=None, busy=.16, m2='dark', bolts=True):
    """Plates, vents and hatches over a flat patch."""
    rng = rng or random.Random(7); w, h = Q.size(); bm = bmesh.new(); bd = bmesh.new(); bs = bmesh.new()
    if min(w, h) < .5: return
    pad = min(.05, .1*min(w, h)); fu, fv = pad/w, pad/h
    for a, b, c, d in _cut(rng, w, h, big):
        a, b, c, d = fu+a*(1-2*fu), fu+b*(1-2*fu), fv+c*(1-2*fv), fv+d*(1-2*fv); gu, gv = gap/w/2, gap/h/2; lw, lh = (b-a)*w, (d-c)*h; k = rng.random()
        if k < busy*.55 and lw > .4 and lh > .35:   # louvres
            n = max(3, int(lh/.13)); plate(M, m, Q, (a+gu, b-gu, c+gv, c+gv+.05/h), 0, thick*1.4, .012, bm=bm); plate(M, m, Q, (a+gu, b-gu, d-gv-.05/h, d-gv), 0, thick*1.4, .012, bm=bm)
            for i in range(n): t = c+.07/h+(d-c-.14/h)*(i+.5)/n; plate(M, m2, Q, (a+gu*2, b-gu*2, t-.032/h, t+.022/h), 0, .05, .02, bm=bd)
            continue
        if k < busy*.8: continue   # bare, shows the frame
        t = thick*rng.choice((.7, 1, 1, 1.35)); plate(M, m, Q, (a+gu, b-gu, c+gv, d-gv), 0, t, min(.014, thick*.4), bm=bm)
        if k > 1-busy*.6 and lw > .7 and lh > .7:   # hatch
            x, y = (a+b)/2, (c+d)/2; r = min(lw, lh)*.30; plate(M, m, Q, (x-r/w, x+r/w, y-r/h, y+r/h), t, .03, .012, bm=bm); plate(M, m2, Q, (x+r*.5/w, x+r*.72/w, y-r*.3/h, y+r*.3/h), t+.03, .03, .01, bm=bd)
        elif bolts and k > .55 and min(lw, lh) > .55:
            for x, y in ((a+gu+.07/w, c+gv+.07/h), (b-gu-.07/w, c+gv+.07/h), (b-gu-.07/w, d-gv-.07/h), (a+gu+.07/w, d-gv-.07/h)): plate(M, m2, Q, (x-.018/w, x+.018/w, y-.018/h, y+.018/h), t, .016, .008, bm=bs)
    for q, s in ((bm, m), (bd, m2), (bs, m2)):
        if len(q.faces): _put(M, q, s)
        else: q.free()
def faces(at, size, taper=(1,1), rot=(0,0,0), shift=(0,0)):
    """The visible faces of a kit box as patches."""
    R = Euler([math.radians(a) for a in rot]).to_matrix(); x, y = size[0]/2, size[1]/2; X, Y = x*taper[0], y*taper[1]; sx, sy = shift; z = size[2]; p = lambda *q: R @ Vector(q) + Vector(at)
    b = [p(-x,-y,0), p(x,-y,0), p(x,y,0), p(-x,y,0)]; t = [p(-X+sx,-Y+sy,z), p(X+sx,-Y+sy,z), p(X+sx,Y+sy,z), p(-X+sx,Y+sy,z)]
    return dict(back=Quad(b[0], b[1], t[1], t[0]), right=Quad(b[1], b[2], t[2], t[1]), front=Quad(b[2], b[3], t[3], t[2]), left=Quad(b[3], b[0], t[0], t[3]), top=Quad(*t))

class Drum:
    """A turned body as a surface: u 0..1 round it, v along the profile [(radius, z)]."""
    def __init__(s, at, prof): s.at, s.p, s.n = Vector(at), prof, len(prof)-1
    def __call__(s, u, v): v = min(max(v, 0), s.n); i = min(int(v), s.n-1); (r0, z0), (r1, z1) = s.p[i], s.p[i+1]; t = v-i; r = r0+(r1-r0)*t; return s.at + Vector((r*math.cos(u*tau), r*math.sin(u*tau), z0+(z1-z0)*t))
def frustum(M, m, c, a, b, z0, z1, bevel=0., shift=(0,0)):
    """Upright block at c = (x, y), half sizes a below and b above."""
    bm = bmesh.new(); f = lambda q, z, s: [bm.verts.new((c[0]+x*q[0]+s[0], c[1]+y*q[1]+s[1], z)) for x, y in ((-1,-1),(1,-1),(1,1),(-1,1))]; lo, hi = f(a, z0, (0,0)), f(b, z1, shift); bm.faces.new(lo[::-1]); bm.faces.new(hi)
    for i in range(4): bm.faces.new((lo[i], lo[(i+1) % 4], hi[(i+1) % 4], hi[i]))
    M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)
SIDES = ('back', 'right', 'front', 'left')
def mass(M, c, a, b, h, cols=3, rows=3, fill=None, thick=.22, m='stone', core='concrete2', seed=1, post=.30, crown=.16, gap=.022, bare=()):
    """A battered block of masonry at c = (x, y, z): a dark core behind thick slabs, leaning corner posts, a coping.
    a, b: half sizes at foot and top. fill {(side, column, row): kind} leaves a slab out, so the opening is as deep as the slab:
    vent (louvres), slit (a lit slot), dark, door. cols, rows: a number, or borders 0..1. -> the four faces, for things that hang on them"""
    rng = random.Random(seed); fill = fill or {}; M.floor = .34; x, y, z = c; q = lambda t: (t[0]-thick, t[1]-thick); frustum(M, core, (x, y), q(a), q(b), z, z+h); F = {}
    bd = lambda n, wob: list(n) if not isinstance(n, int) else [0]+[(i+rng.uniform(-wob, wob))/n for i in range(1, n)]+[1]
    vs = bd(rows, .10); cn = lambda t, z_: [Vector((x+i*t[0], y+j*t[1], z_)) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))]; lo, hi = cn(q(a), z), cn(q(b), z+h)
    for k, side in enumerate(SIDES):
        F[side] = Q = Quad(lo[k], lo[(k+1) % 4], hi[(k+1) % 4], hi[k]); w, hh = Q.size(); us = bd(cols[side] if isinstance(cols, dict) else cols, .12)
        if side in bare: continue
        mine = {(i, j): f for (sd, i, j), f in fill.items() if sd == side}
        for j in range(len(vs)-1):   # courses, joints broken from row to row
            row = us if j % 2 == 0 or any(jj == j for _, jj in mine) else [0]+[min(max(u+rng.uniform(-.09, .09), .1), .9) for u in us[1:-1]]+[1]
            plates(M, m, Q, row, [vs[j], vs[j+1]], gap, 0, thick, .022, skip=lambda i, _, j=j: (i, j) in mine, jitter=.05, rng=rng)
        for (i, j), kind in mine.items():
            j2 = j; u0, u1, v0, v1 = us[i], us[i+1], vs[j], vs[j2+1]; W, H = (u1-u0)*w, (v1-v0)*hh; e, f = .05/w, .05/hh
            if kind == 'vent':
                n = max(3, round(H/.17)); plate(M, 'dark', Q, (u0+e, u1-e, v0+f, v1-f), 0, .02, .005)
                for t in range(n): vv = v0+f+(v1-v0-2*f)*(t+.5)/n; plate(M, 'hull2', Q, (u0+e, u1-e, vv-.055/hh, vv+.030/hh), .02, .10, .03)
            elif kind == 'slit': vm = (v0+v1)/2; plate(M, 'dark', Q, (u0+e, u1-e, v0+f, v1-f), 0, .04, .01); plate(M, 'glow', Q, (u0+(u1-u0)*.14, u1-(u1-u0)*.14, vm-.035/hh, vm+.035/hh), .04, .02, .005)
            elif kind == 'door':
                um = (u0+u1)/2; hw = min(.52, W*.36)/w; top = min(v1-.12/hh, v0+2.1/hh); plate(M, 'concrete2', Q, (u0, u1, v0, v1), 0, .03, .01); plate(M, 'dark', Q, (um-hw, um+hw, v0, top), .03, .03, .01); plate(M, 'hull', Q, (um-hw*.92, um-.01/w, v0+.02/hh, top-.03/hh), .05, .05, .02); plate(M, 'hull', Q, (um+.01/w, um+hw*.92, v0+.02/hh, top-.03/hh), .05, .05, .02)
                plate(M, 'steel', Q, (um+.05/w, um+.09/w, v0+.85/hh, v0+1.15/hh), .10, .04, .01); plate(M, 'glow', Q, (um-.16/w, um+.16/w, top+.03/hh, top+.08/hh), .03, .05, .01)
            else: plate(M, 'dark', Q, (u0+e, u1-e, v0+f, v1-f), 0, .03, .01)
    if post:
        for i, j in ((-1,-1),(1,-1),(1,1),(-1,1)): p, r_ = post/2, post/2*.82; frustum(M, m, (x+i*(a[0]-p+.03), y+j*(a[1]-p+.03)), (p, p), (r_, r_), z, z+h, .03, (i*(b[0]-a[0]+p-r_), j*(b[1]-a[1]+p-r_)))
    if crown: frustum(M, 'concrete2', (x, y), (b[0]-.06, b[1]-.06), (b[0]-.06, b[1]-.06), z+h-.02, z+h+.07); frustum(M, m, (x, y), (b[0]+.07, b[1]+.07), (b[0]+.02, b[1]+.02), z+h+.06, z+h+.06+crown, .03)
    return F
def slab(M, m, x, w, pts, bevel=.03):
    """An upright slab, outline pts [(y, z)], from x-w/2 to x+w/2."""
    M.poly(m, pts, w, (x-w/2, 0, 0), (90,0,90), bevel)
def pipe(M, m, pts, r, seg=12, flange='steel', bend=2.4):
    """Round pipe with real bends and a bolted flange at each end of a straight."""
    pts = [Vector(p) for p in pts]; out = [pts[0]]; ends = []
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        k = min(r*bend, (a-b).length*.45, (c-b).length*.45); p, q = b+(a-b).normalized()*k, b+(c-b).normalized()*k; out += [p.lerp(b, t).lerp(b.lerp(q, t), t) for t in (0, .25, .5, .75, 1)]; ends += [(p, (a-b).normalized()), (q, (c-b).normalized())]
    out.append(pts[-1]); M.tube(m, out, r, seg); ends += [(pts[0]+(pts[1]-pts[0]).normalized()*.03, (pts[1]-pts[0]).normalized()), (pts[-1]+(pts[-2]-pts[-1]).normalized()*.03, (pts[-2]-pts[-1]).normalized())]
    if flange:
        for p, d in ends: M.tube(flange, [p-d*.028, p+d*.028], r*1.32, seg)
def ring(c, r, n=20, a=0., b=1.): return [(c[0]+r*math.cos((a+(b-a)*i/n)*tau), c[1]+r*math.sin((a+(b-a)*i/n)*tau), c[2]) for i in range(n+1)]
def walk(M, c, r0, r1, a=0., b=1., rails=True, n=20):
    """A round gallery with a railing and brackets."""
    f = lambda u, v: Vector((c[0]+(r0+(r1-r0)*v)*math.cos((a+(b-a)*u)*tau), c[1]+(r0+(r1-r0)*v)*math.sin((a+(b-a)*u)*tau), c[2])); plates(M, 'hull2', f, [i/6 for i in range(7)], [0, 1], .015, -.03, .06, .01, 3, 1, out=Vector((0,0,1)))
    if rails: rail(M, ring(c, r1-.04, n, a, b), .95, step=2*math.pi*r1*(b-a)/n*2)
    for i in range(6): t = (a+(b-a)*(i+.5)/6)*tau; M.tube('hull2', [(c[0]+r0*math.cos(t), c[1]+r0*math.sin(t), c[2]-(r1-r0)*.8), (c[0]+(r1-.06)*math.cos(t), c[1]+(r1-.06)*math.sin(t), c[2]-.04)], .03, 6)
def cage(M, a, b, side=(1,0,0), out=(0,1,0), deep=.62):
    """A ladder with hoops round the climber's back."""
    ladder(M, a, b, side=side); a, b, s, o = Vector(a), Vector(b), Vector(side), Vector(out); H = (b-a).length; n = max(1, int((H-2)/.8)); P = lambda t, k: a.lerp(b, t) + s*math.cos(k)*.32 + o*math.sin(k)*deep
    for i in range(n+1): t = (2+i*(H-2)/max(n, 1))/H; M.tube('steel', [P(t, math.pi*j/6) for j in range(7)], .022, 5)
    for j in (1, 3, 5): M.tube('steel', [P(2/H, math.pi*j/6), P(1, math.pi*j/6)], .018, 5)
def wheel(M, at, r=.13, rot=(90,0,0), m='copper'): M.lathe(m, at, [(r-.02,-.015),(r+.012,0),(r-.02,.015),(r-.035,0),(r-.02,-.015)], 14, rot=rot); M.cyl('steel', at, .022, .05, seg=8, rot=rot, bevel=0)
def ladder(M, a, b, w=.42, m='steel', side=(1,0,0)):
    a, b, s = Vector(a), Vector(b), Vector(side)*w/2; n = int((b-a).length/.30)
    for k in (-1, 1): M.tube(m, [a+s*k, b+s*k], .030, 6)
    for i in range(1, n): p = a.lerp(b, i/n); M.tube(m, [p-s, p+s], .021, 5)
def rail(M, pts, h=.95, m='steel', step=1.1):
    pts = [Vector(p) for p in pts]; up = Vector((0,0,h))
    for k in (1, .5): M.tube(m, [p+up*k for p in pts], .032, 6)
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b-a).length/step))
        for i in range(n+1): p = a.lerp(b, i/n); M.tube(m, [p, p+up], .028, 5)
def ram(M, a, b, r=.10, m='dark'):
    """Hydraulic cylinder: thick sleeve, bright rod, eyes at both ends."""
    a, b = Vector(a), Vector(b); M.tube(m, [a, a.lerp(b, .58)], r, 14); M.tube('steel', [a.lerp(b, .55), b], r*.55, 12)
    for p in (a, b): M.ball(m, p, r*1.35, seg=12)
    M.tube(m, [a.lerp(b, .54), a.lerp(b, .60)], r*1.22, 14)
def hose(M, a, b, sag=.3, r=.035, m='rubber', n=9):
    a, b = Vector(a), Vector(b); M.tube(m, [a.lerp(b, i/n) - Vector((0,0,sag*4*(i/n)*(1-i/n))) for i in range(n+1)], r, 7)
def lamp(M, at, r=.13, m='dark', rot=(-90,0,0)):
    M.lathe(m, at, [(r*.7,-.12),(r*1.15,-.06),(r*1.25,.06),(r*1.1,.06),(r*1.0,.0)], 14, rot=rot); M.ball('glow', at, r*.92, (1,.4,1), 12)

# Large plain boxes get their construction by themselves: joints, plates, louvres, hatches.
_box = Model.box
CLAD = dict(concrete=dict(big=2.3, thick=.035, gap=.028, busy=.05, m2='concrete2', bolts=False), concrete2=dict(big=2.6, thick=.03, gap=.028, busy=.0, m2='dark', bolts=False), hull=dict(big=1.35, thick=.04, gap=.026, busy=.20), hull2=dict(big=1.1, thick=.035, gap=.024, busy=.24), dark=dict(big=.9, thick=.03, gap=.03, busy=.3, m2='steel'))
def box(s, m, at, size, taper=(1,1), rot=(0,0,0), bevel=.04, shift=(0,0), plain=False):
    _box(s, m, at, size, taper, rot, bevel, shift)
    if plain or m not in CLAD or sorted(size)[1] < 1.0: return s
    rng = random.Random(hash((round(at[0]*7), round(at[1]*7), round(at[2]*7), round(size[0]*9))) & 0xffff); lift = max(0., .02-at[2])
    for n, q in faces(at, size, taper, rot, shift).items():
        if at[2] < -.3 and n != 'top': a, b, c, d = q.c; t = min(-at[2]/size[2], .9); q = Quad(a.lerp(d, t), b.lerp(c, t), c, d)
        w, h = q.size()
        if w*h > 1.1 and min(w, h) > .55: clad(s, q, m, rng=rng, **CLAD[m])
    return s
Model.box = box
