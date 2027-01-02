"""What tells one tier of a building from another, as a model of its own laid over the unchanged building (assets/models/buildings/trims/trim_<type>_<tier>.glb),
so that its body, its room and the shape one walks against stay as they are: python tools/blender/trims.py [type ...]
II: bands of polished bronze and a small white lamp. III: gold at the edges and blossoms. IV: the same with more of both and a light that swells
slowly. The third tier of watching eye and great bow is a choice: 3 far-seeing (a long tube, pale plumes, a blue lamp), 4 fierce (thorns, embers).
Parts: `body` moves as the body of the building does, `head`, `rotor` and `panel` with the part of that name, `lamp` burns steadily, `light` swells
(anim 34 and 35 in Mats.ANIM). Sizes and places are read off the building's own model, or follow the code that made it in eden.py."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import bpy, bmesh, kit
from kit import Model
import places
from mathutils import Vector, Matrix
kit.COL.update(bronze=(.42,.19,.05), ember=(1,.18,.03), bloom1=(.95,.55,.55), bloom2=(.95,.86,.70), bloom3=(.70,.60,.92), sea=(.45,.68,.9), russet=(.74,.18,.07), gilt=(.95,.55,.05), rose=(.85,.04,.18), thorn=(.20,.02,.015))
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau
V = Vector

# -- what the building is like ------------------------------------------------------------------------------------------
_base = {}
def base(kind):
    """Edges of the body of a building, in the coordinates of eden.py."""
    if kind not in _base:
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=places.file(OUT, kind)); E = []
        for o in bpy.context.scene.objects:
            if o.type != 'MESH' or o.name != 'body': continue
            P = [o.matrix_world @ v.co for v in o.data.vertices]; E += [(P[a], P[b]) for a, b in (e.vertices for e in o.data.edges)]
        _base[kind] = E
    return _base[kind]
def hull(pts):
    pts = sorted(set((round(x, 3), round(y, 3)) for x, y in pts))
    def half(q):
        r = []
        for p in q:
            while len(r) > 1 and (r[-1][0]-r[-2][0])*(p[1]-r[-2][1])-(r[-1][1]-r[-2][1])*(p[0]-r[-2][0]) <= 0: r.pop()
            r.append(p)
        return r[:-1]
    return half(pts)+half(pts[::-1])
def section(kind, z, mid=(0,0), within=99., n=24):
    """The outline of the building at height z, round about, as n points evenly spread. Only what is within `within` of mid."""
    cut = []
    for a, b in base(kind):
        if (a.z-z)*(b.z-z) <= 0 and abs(a.z-b.z) > 1e-6:
            p = a.lerp(b, (z-a.z)/(b.z-a.z))
            if math.hypot(p.x-mid[0], p.y-mid[1]) <= within: cut.append((p.x, p.y))
    H = hull(cut); r = []
    for i in range(n):   # where a ray from the middle leaves the outline
        d = (cos(i*tau/n), sin(i*tau/n)); far = 0.
        for (ax, ay), (bx, by) in zip(H, H[1:]+H[:1]):
            ex, ey = bx-ax, by-ay; q = d[0]*ey-d[1]*ex
            if abs(q) < 1e-9: continue
            t = ((ax-mid[0])*ey-(ay-mid[1])*ex)/q; u = ((ax-mid[0])*d[1]-(ay-mid[1])*d[0])/q
            if t > 0 and -1e-4 <= u <= 1+1e-4: far = max(far, t)
        r.append(V((mid[0]+d[0]*far, mid[1]+d[1]*far, z)))
    return r

# -- what it is made of -------------------------------------------------------------------------------------------------
def few(n): return n if n <= 8 else max(8, round(n*.6))   # the corners of a ring: enough to be round from where one sees it
def circle(c, r, n=20, axis=(0,0,1)):
    n = few(n)
    c, a = V(c), V(axis).normalized(); x = a.orthogonal().normalized(); y = a.cross(x); return [c+(x*cos(i*tau/n)+y*sin(i*tau/n))*r for i in range(n)]
def rect(x, y, z, mid=(0,0)): return [V((mid[0]+sx*x, mid[1]+sy*y, z)) for sx, sy in ((1,1),(-1,1),(-1,-1),(1,-1))]
def put(M, m, bm, smooth=False): bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=smooth)
def band(M, m, loop, out=.07, h=.15, closed=True, axis=(0,0,1)):
    """A strip of metal along a loop: it stands `out` from it and `h` high along the axis."""
    h *= 1.35; out *= 1.3; n = len(loop); up = V(axis).normalized(); mid = sum(loop, V())/n; bm = bmesh.new(); R = []
    for i, p in enumerate(loop):
        a, b = loop[i-1] if i or closed else p, loop[(i+1) % n] if i < n-1 or closed else p
        na = V();
        for u, v in ((a, p), (p, b)):
            if (v-u).length > 1e-5:
                q = (v-u).cross(up).normalized()
                if q.dot((u+v)/2-mid) < 0: q = -q
                na += q
        na.normalize(); e = [(b-p).normalized() if (b-p).length > 1e-5 else (p-a).normalized(), (p-a).normalized() if (p-a).length > 1e-5 else (b-p).normalized()]
        k = 1/max(.5, math.sqrt(max(0, (1+e[0].dot(e[1]))/2)))   # a corner reaches further, so the strip stays as thick along both sides
        R.append([bm.verts.new(p+na*o*k+up*z) for o, z in ((-.02,-h/2),(out,0),(-.02,h/2))])
    for i in range(n if closed else n-1):
        a, b = R[i], R[(i+1) % n]
        for j in range(2): bm.faces.new((a[j], a[j+1], b[j+1], b[j]))
    put(M, m, bm)
def hoop(M, m, c, axis, r, t=.05, n=9, seg=3):
    """A ring round a rib or a stem."""
    n = min(n, 8); P = circle(c, r, n, axis); a = V(axis).normalized(); bm = bmesh.new(); R = []
    for p in P:
        o = (p-V(c)).normalized(); R.append([bm.verts.new(p+(o*cos(k*tau/seg)+a*sin(k*tau/seg)*1.5)*t) for k in range(seg)])
    for i in range(n):
        for k in range(seg): bm.faces.new((R[i][k], R[(i+1) % n][k], R[(i+1) % n][(k+1) % seg], R[i][(k+1) % seg]))
    put(M, m, bm, True)
def gem(M, m, c, r, sz=1.):
    """A ball of few faces: 12 triangles."""
    bm = bmesh.new(); c = V(c); top = bm.verts.new(c+V((0,0,r*sz*1.1))); bot = bm.verts.new(c-V((0,0,r*sz*1.1)))
    R = [bm.verts.new(c+V((cos(i*tau/6)*r, sin(i*tau/6)*r, 0))) for i in range(6)]
    for i in range(6): j = (i+1) % 6; bm.faces.new((top, R[i], R[j])); bm.faces.new((bot, R[j], R[i]))
    put(M, m, bm, True)
def spike(M, m, at, way, long, wide):
    """A thorn, open where it grows: three triangles."""
    at, d = V(at), V(way).normalized(); x = d.orthogonal().normalized(); y = d.cross(x); bm = bmesh.new(); tip = bm.verts.new(at+d*long)
    q = [bm.verts.new(at+(x*cos(i*tau/3)+y*sin(i*tau/3))*wide) for i in range(3)]
    for i in range(3): bm.faces.new((q[i], q[(i+1) % 3], tip))
    put(M, m, bm)
def blade(M, m, root, way, side, long, wide):
    """A leaf, a petal or a plume: four triangles, bent along the middle."""
    p, d = V(root), V(way).normalized(); x = V(side); x = (x-d*x.dot(d)).normalized(); n = x.cross(d); bm = bmesh.new()
    q = [bm.verts.new(v) for v in (p, p+d*long*.55+x*wide/2+n*wide*.18, p+d*long*.55-n*wide*.05, p+d*long*.55-x*wide/2+n*wide*.18, p+d*long+n*wide*.1)]
    for f in ((0,1,2),(0,2,3),(1,4,2),(2,4,3)): bm.faces.new([q[i] for i in f])
    M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=False)
def bloom(M, at, face, r, m='rose', turn=0.):
    """A blossom that looks the way of `face`: five broad petals, a gold heart, two leaves under it. About 18 triangles."""
    r *= 1.2; at, f = V(at), V(face).normalized(); x = f.orthogonal().normalized(); y = f.cross(x)
    for i in range(5):
        a = i*tau/5+turn; o = x*cos(a)+y*sin(a); s = o.cross(f); bm = bmesh.new()
        q = [bm.verts.new(v) for v in (at, at+o*r*.62+s*r*.52+f*r*.30, at+o*r+f*r*.34, at+o*r*.62-s*r*.52+f*r*.30)]
        bm.faces.new(q); M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=False)
    spike(M, 'gilt', at+f*r*.02, f, r*.5, r*.30)
    k = 1 if turn % 2 < 1 else -1; bm = bmesh.new(); d = (x*k+y*.3*k).normalized(); w = f.cross(d); b = at-f*r*.05; bm.faces.new([bm.verts.new(v) for v in (b, b+d*r*.9+w*r*.4, b+d*r*1.6-f*r*.2, b+d*r*.9-w*r*.4)]); M._add(bm, 'stem', (0,0,0), (0,0,0), 0, smooth=False)
def garland(M, loop, count, r, lift=0., out=.6, start=0, closed=True, seed=3):
    """Blossoms strung along a loop, in turns of rose and white, looking out from its middle."""
    rng = random.Random(seed); count = max(4, round(count*.62)); r *= 1.15; L = loop+loop[:1] if closed else loop; mid = sum(loop, V())/len(loop); step = [(b-a).length for a, b in zip(L, L[1:])]; all_ = sum(step)
    for k in range(count):
        s = (k+.5)/count*all_
        for i, d in enumerate(step):
            if s <= d: break
            s -= d
        p = L[i].lerp(L[i+1], min(1, s/max(step[i], 1e-5))); o = p-mid; o.z = 0; o.normalize(); f = o*out+V((0,0,1))
        bloom(M, p+o*.04+V((0,0,lift+rng.uniform(-.03,.03))), f, r*rng.uniform(.85,1.15), ('rose','bloom2','rose','bloom3')[(k+start) % 4], rng.uniform(0,tau))

class Trim:
    def __init__(s, M, kind, tier):
        s.M, s.kind, s.tier = M, kind, tier; s.metal = 'bronze' if tier == 2 else 'gilt'; s.rich = tier >= 3
    def on(s, name, at=(0,0,0)):
        """What follows belongs to this part."""
        M = s.M
        if name in M.parts: M.cur = M.parts[name]; M._rig = None
        else: M.part(name, at)
    def lamp(s, at, r=.17, m='holy', post=0., part='body'):
        """A small lamp: a ball of light in a cup, on a post if it has to stand up."""
        M = s.M; x, y, z = at; r *= 1.2
        s.on(part, M.parts[part]['at'] if part in M.parts else (0,0,0))
        if post: spike(M, s.metal, (x, y, z-post), (0,0,1), post*1.6, .09)
        M.cyl(s.metal, (x, y, z-r*1.15), r*.45, r*.55, r2=r*.95, seg=5, bevel=0); spike(M, s.metal, (x, y, z+r*.75), (0,0,1), r*1.2, r*.55)
        if part == 'body': s.on('lamp')
        gem(M, m, at, r); s.on('body')
    def rim(s, half, z, out=.0, lamps=True, w=.17):
        """A frame of metal on the kerb of the footing with a knob on each corner, and lamps on posts in front."""
        M = s.M; a = half-.19
        band(M, s.metal, rect(a, a, z+.05), .15, .13)
        for sx in (-1,1):
            for sy in (-1,1): M.box(s.metal, (sx*a, sy*a, z-.02), (w*2.0, w*2.0, .20), bevel=0); spike(M, s.metal, (sx*a, sy*a, z+.16), (0,0,1), .24, .15)
        if not lamps: return
        spots = [(a, a)] if s.tier == 2 else [(a, a), (-a, a)] if s.tier == 3 else [(a, a), (-a, a), (a, -a), (-a, -a)]
        for x, y in spots: s.lamp((x, y, z+.95), .17, post=.85)
        if s.rich:
            for x, y in ((a, a), (-a, a), (a, -a), (-a, -a)):   # blossoms lie in the corners
                o = V((x, y, 0)).normalized()
                for k, (dx, dy, m) in enumerate(((0, 0, 'rose'), (-.34, .02, 'bloom2'))[:2 if y > 0 else 1]): bloom(M, (x+dx*math.copysign(1, x)-o.x*.14, y+dy*math.copysign(1, y)-o.y*.14, z+.20), o*.4+V((0,0,1)), .19 if k == 0 else .15, m, k*1.3+x)
    def halo(s, at, r):
        """Tier IV: a ring of light over it, that swells and fades."""
        r *= 1.25; s.on('light'); band(s.M, 'halo', circle(at, r, 20), .14, .16)
        for i in range(5): a = i*tau/5; gem(s.M, 'holy', (at[0]+cos(a)*r, at[1]+sin(a)*r, at[2]), .16)
        s.on('body')

# -- one building after the other --------------------------------------------------------------------------------------
REG = {}
def trim(*tiers):
    def f(fn): REG[fn.__name__] = (fn, tiers or (2, 3)); return fn
    return f

@trim()
def miner(T):
    M = T.M; T.rim(2, .30); c = V((0,.75,0))
    for i in range(4):
        a = i*pi/2+pi/4; o = V((cos(a), sin(a), 0)); far = 1.02 if o.y > 0 else 1.85
        P = [c+V((o.x*1.95*k, o.y*far*k*(1.0 if o.y > 0 else 1.35), z)) for k, z in ((1,.25),(1.0,.9),(.88,1.6),(.62,2.25),(.28,2.62),(0,2.72))]
        for k in (1, 2): hoop(M, T.metal, P[k], P[k+1]-P[k-1], .235-.016*k, .085, 10)
        if T.rich: bloom(M, P[3]+o*.2+V((0,0,.08)), o+V((0,0,1)), .24, 'rose' if i % 2 else 'bloom2')
    band(M, T.metal, circle(c+V((0,0,2.60)), .44, 14), .07, .16)
    if T.rich: garland(M, circle(c+V((0,0,.36)), 1.04, 14), 9, .19, .06)

@trim()
def sandpump(T):
    M = T.M; T.rim(2, .30)
    for z, w in ((.95, .2), (1.62, .16)): L = section('sandpump', z, (0,-.3), 1.6, 18); band(M, T.metal, L, .09, w)
    for z in (.75, 1.35): hoop(M, T.metal, (-1.3, 1.2, z), (0,0,1), .14, .05, 8)
    if T.rich:
        garland(M, section('sandpump', 1.02, (0,-.3), 1.6, 26), 11, .19, .1, 1.4)
        garland(M, circle((0,-.3,.42), 1.22, 14), 6, .17, 0, .4, 1)

@trim()
def windtrap(T):
    M = T.M; T.rim(2, .28)
    S = [V(q) for q in ((0,-1.15,.2),(.05,-1.25,1.2),(.02,-1.20,2.3),(-.02,-.92,3.3),(0,-.50,4.05))]
    for k, r in ((1,.27),(2,.25),(3,.23)): hoop(M, T.metal, S[k]+V((0,0,.12 if k == 1 else 0)), S[min(k+1,4)]-S[k-1], r, .09, 12)
    band(M, T.metal, circle((0,.55,.46), 1.19, 24), .07, .22)
    if T.rich:
        garland(M, circle((0,.55,.92), 1.18, 16), 13, .19, 0, .9)
        for k in (1,2,3): bloom(M, S[k]+V((0,.28,.1)), (0,1,.4), .22, 'bloom2' if k == 2 else 'rose')

@trim()
def turbine(T):
    M = T.M; T.rim(2, .30)
    S = lambda t: V((.05*sin(t*5), -.10*sin(t*3), .85+6.0*t))
    for t in (.14, .42, .70): r = .34-.17*t; d = S(t+.02)-S(t-.02); hoop(M, T.metal, S(t), d, r+.045, .11, 12)
    band(M, T.metal, circle((0,0,.82), .56, 16), .09, .2)
    if T.rich:
        for t, a in ((.14,.5),(.14,3.6),(.42,2.2),(.42,5.2),(.70,1.0),(.70,4.0)): o = V((cos(a), sin(a), 0)); bloom(M, S(t)+o*(.42-.17*t)+V((0,0,.06)), o+V((0,0,.6)), .24, 'rose' if a < 3 else 'bloom2')
    T.on('rotor', (0,.95,7.25)); hoop(M, T.metal, (0,1.02,7.25), (0,1,0), .62, .08, 18)
    for i in range(6):
        a = i*tau/6; o = V((sin(a), 0, cos(a)))
        blade(M, T.metal, V((0,1.10,7.25))+o*.6, o, (cos(a),0,-sin(a)), .75, .34)
        if T.rich: bloom(M, V((0,1.16,7.25))+o*.66, (0,1,0), .25, 'rose' if i % 2 else 'bloom2', a)
    T.on('body')

@trim()
def solar(T):
    M = T.M; T.rim(2, .25)
    S = lambda t: V((.05*sin(t*4), -.10*sin(t*pi), .45+1.95*t))
    for t in (.12, .55): hoop(M, T.metal, S(t), S(t+.03)-S(t-.03), .245-.07*t, .08, 12)
    band(M, T.metal, circle((0,0,.40), .62, 16), .09, .18)
    if T.rich:
        for i in range(5): a = i*tau/5+.8; o = V((cos(a), sin(a), 0)); bloom(M, o*.95+V((0,0,.38)), o*.4+V((0,0,1)), .2, 'rose' if i % 2 else 'bloom2')
    H = V((0,0,2.55)); Q = Matrix.Rotation(math.radians(24), 3, 'X'); u = lambda x, y, z: H+Q @ V((x, y, z)); up = Q @ V((0,0,1))
    T.on('panel', tuple(H)); ring = [u(cos(i*tau/22)*1.0, sin(i*tau/22)*1.0, .14) for i in range(22)]
    band(M, T.metal, ring, .14, .11, axis=up)
    for i in range(16):   # points of metal between the petals
        a = (i+.25)*tau/16; o = Q @ V((cos(a), sin(a), 0)); blade(M, T.metal, u(cos(a)*1.05, sin(a)*1.05, .10), o+up*.3, o.cross(up), .62 if T.rich else .5, .2)
    if T.rich:
        for i in range(9): a = i*tau/9; o = Q @ V((cos(a), sin(a), 0)); bloom(M, u(cos(a)*1.06, sin(a)*1.06, .24), up+o*.35, .22, 'rose' if i % 3 else 'bloom2', a)
    T.on('body')

@trim(2, 3, 4)
def smelter(T):
    M = T.M; T.rim(2, .30); mid = (0,-.10)
    band(M, T.metal, rect(1.36, 1.36, 2.48, mid), .10, .2)
    band(M, T.metal, rect(1.40, 1.40, .78, mid), .10, .2)
    for s in (-1,1):
        for y in (1.18, -1.40): band(M, T.metal, circle((s*1.42, y, 2.72), .17, 8), .06, .17); gem(M, T.metal, (s*1.42, y, 4.05), .13)
        band(M, T.metal, [V((s*1.54, 1.22, 2.60)), V((0, 1.22, 4.30))], .09, .1, False, (0,1,0))
    if T.rich:
        for s in (-1,1):
            garland(M, [V((s*1.53, 1.0, 2.66)), V((s*1.53, -1.3, 2.66))], 6 if T.tier == 3 else 7, .2, 0, .9, s, False)
            for k in range(1, 3): p = V((s*1.52*k/3.4, 1.30, 4.24-1.68*k/3.4)); bloom(M, p, (s*.5, 1, .5), .2, 'bloom2' if k == 2 else 'rose')
        bloom(M, (0, 1.32, 4.32), (0,1,.3), .26)
    if T.tier == 4: T.halo((0, -.1, 5.95), .9)

@trim(2, 3, 4)
def assembler(T):
    M = T.M; T.rim(3, .30); mid = (0,-.05)
    band(M, T.metal, rect(2.47, 2.30, 3.02, mid), .09, .22)
    for x in (-2.25, 2.25):
        for y in (-2.1, 2.0):
            for z in (.95, 2.55): band(M, T.metal, circle((x, y, z), .18, 6), .07, .18)
    for y in (-2.62, 2.52) if T.tier < 4 else (2.52,): T.lamp((0, y, 4.90), .2, post=.4)
    band(M, T.metal, [V((0,-2.60,4.50)), V((0,2.50,4.50))], .09, .09, False)
    if T.rich:
        for y in (-2.32, 2.24): garland(M, [V((-2.2, y, 2.95)), V((-1.1, y, 2.72)), V((0, y, 2.90)), V((1.1, y, 2.72)), V((2.2, y, 2.95))], 8 if T.tier == 3 else 6, .2, 0, 1.4, 0, False)
        for s in (-1,1): garland(M, [V((s*2.50, -2.0, 3.1)), V((s*2.50, 1.9, 3.1))], 6 if T.tier == 3 else 3, .19, 0, 1.2, 1, False)
    if T.tier == 4: T.halo((0, 0, 5.6), 1.2)

@trim(2, 3, 4)
def refinery(T):
    M = T.M; T.rim(3, .30)
    band(M, T.metal, circle((0,0,.36), 2.52, 22), .08, .2)
    for z, r, h in ((1.55, 1.09, .24), (2.95, .50, .18), (4.10, .65, .18)): band(M, T.metal, circle((0,0,z), r, 20), .08, h)
    gem(M, T.metal, (0,0,5.45), .2)
    if T.rich:
        garland(M, circle((0,0,.52), 2.55, 24), 14 if T.tier == 3 else 15, .2, 0, .6)
        garland(M, circle((0,0,1.75), 1.12, 14), 8 if T.tier == 3 else 7, .18, 0, 1.2, 1)
    if T.tier == 4:
        garland(M, circle((0,0,4.3), .68, 10), 4, .16, 0, 1.2, 2); T.halo((0,0,6.55), 1.0)

@trim()
def worm_pen(T):
    M = T.M; Rz = lambda z: 4.72+.62*sin(min(1., z/2.5)*pi*.62)
    for z, h in ((.42, .3), (1.62, .3)): band(M, T.metal, circle((0,0,z), Rz(z)+.27, 19), .11, h)
    spots = (pi/4, 3*pi/4) if T.tier == 2 else (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)
    for a in spots:
        p = (cos(a)*(Rz(2.4)+.05), sin(a)*(Rz(2.4)+.05), 3.55); T.lamp(p, .28, post=1.0)
    if T.rich: garland(M, circle((0,0,2.62), Rz(2.4)+.1, 40), 26, .27, 0, .7)

@trim()
def crate(T):
    M = T.M; T.rim(2, .20, lamps=False)
    B = [(-1.57,1.70)]+[(1.57*-cos(k*pi/8), 1.70+.55*sin(k*pi/8)) for k in range(1,8)]+[(1.57,1.70)]
    for y in (-.78, .78): band(M, T.metal, [V((x, y, z)) for x, z in B], .09, .2, False, (0,1,0))
    band(M, T.metal, rect(1.60, 1.50, .46), .09, .2)
    for sx in (-1,1):
        for sy in (-1,1): M.box(T.metal, (sx*1.58, sy*1.48, .38), (.22,.22,1.28), bevel=0)
    for x, y in [(1.55, 1.62)] if T.tier == 2 else [(1.55, 1.62), (-1.55, 1.62)]: T.lamp((x, y, 2.05), .17, post=1.8)
    if T.rich:
        garland(M, rect(1.56, 1.46, 1.74), 16, .2, 0, .9)
        for y in (-.78, .78):
            for x in (-.85, 0, .85): bloom(M, (x, y, 1.70+.55*math.sqrt(max(0, 1-(x/1.57)**2))+.12), (x*.5, 0, 1), .2, 'bloom2' if x == 0 else 'rose')

@trim()
def rack(T):
    M = T.M; band(M, T.metal, rect(.90, .42, 2.20), .08, .16); band(M, T.metal, rect(.90, .42, .10), .08, .16)
    for s in (-1,1):
        M.box(T.metal, (s*.93, .46, .10), (.11,.11,2.1), bevel=0)
        if T.rich or s > 0: T.lamp((s*.72, .20, 2.72), .14, post=.45)
    if T.rich:
        garland(M, [V((-.85,.48,2.34)), V((0,.50,2.48)), V((.85,.48,2.34))], 6, .17, 0, 1.0, 0, False)
        garland(M, [V((-.85,-.46,2.34)), V((.85,-.46,2.34))], 4, .15, 0, 1.0, 1, False)

@trim(2, 3, 4)
def silo(T):
    M = T.M; T.rim(3, .30)
    for z, h in ((1.55, .28), (4.55, .26)): band(M, T.metal, section('silo', z, (0,0), 3.0, 22), .10, h)
    band(M, T.metal, circle((0,0,5.42), .66, 14), .07, .2)
    if T.rich:
        garland(M, section('silo', 4.70, (0,0), 3.0, 28), 14 if T.tier == 3 else 15, .24, .06, 1.1)
        garland(M, section('silo', 1.72, (0,0), 3.0, 28), 10 if T.tier == 3 else 11, .22, .04, 1.3, 1)
    if T.tier == 4: T.halo((0,0,7.1), 1.15)

@trim()
def pad(T):
    M = T.M; T.rim(4, .20, w=.22)
    for s in (-1,1):
        for z, h in ((1.0,.26),(2.6,.2),(3.95,.26)): band(M, T.metal, circle((s*3.30, -3.15, z), .31-.012*z, 12), .09, h)
        gem(M, T.metal, (s*3.30, -3.15, 5.75), .2)
    band(M, T.metal, rect(3.86, .50, 4.34, (0,-3.15)), .08, .16)
    if T.rich:
        garland(M, [V((-3.0,-2.62,4.3)), V((-1.5,-2.62,3.75)), V((0,-2.62,4.25)), V((1.5,-2.62,3.75)), V((3.0,-2.62,4.3))], 15, .25, 0, 2.0, 0, False)
        for s in (-1,1):
            for z in (1.3, 2.9): bloom(M, (s*3.30, -2.78, z), (0,1,.3), .26, 'bloom2' if z > 2 else 'rose')

@trim()
def stop(T):
    M = T.M; band(M, T.metal, rect(3.46, 3.46, 3.08), .12, .26); band(M, T.metal, rect(3.66, 3.66, .16), .09, .15)
    for sx in (-1,1):
        for sy in (-1,1):
            for z in (.95, 2.55): band(M, T.metal, circle((sx*3.15, sy*3.15, z), .22, 10), .07, .2)
            if sy > 0 or T.rich: T.lamp((sx*3.15, sy*3.15, 4.15), .22, post=.6)
    if T.rich:
        garland(M, rect(3.55, 3.55, 3.36), 30, .24, 0, .8)

@trim()
def generator(T):
    M = T.M; T.rim(2, .30)
    band(M, T.metal, rect(1.33, 1.33, .64), .09, .18); band(M, T.metal, rect(1.27, 1.27, 1.50), .09, .2)
    for i in range(4): a = i*pi/2+pi/4; o = V((cos(a), sin(a), 0)); gem(M, T.metal, o*1.585+V((0,0,2.10)), .15)
    for sx in (-1,1):
        for sy in (-1,1): M.box(T.metal, (sx*1.14, sy*1.14, .62), (.20,.20,.86), bevel=0)
    if T.rich: garland(M, rect(1.28, 1.28, 1.72), 18, .2, 0, .9)

@trim()
def reactor(T):
    M = T.M; T.rim(4, .35, w=.24)
    band(M, T.metal, circle((0,0,5.05), 3.33, 22), .12, .34)
    band(M, T.metal, circle((0,0,.42), 3.55, 22), .10, .24)
    for i in range(8):
        a = (i+.5)*tau/8; o = V((cos(a), sin(a), 0))
        band(M, T.metal, circle(o*2.98+V((0,0,2.2)), .25, 6), .07, .24)
        gem(M, T.metal, o*3.30+V((0,0,5.40)), .17)
    if T.rich:
        garland(M, circle((0,0,5.30), 3.30, 19), 13, .28, 0, .6)
        for i in range(8): a = (i+.5)*tau/8; o = V((cos(a), sin(a), 0)); bloom(M, o*3.32+V((0,0,2.3)), o+V((0,0,.3)), .25, 'bloom2' if i % 2 else 'rose')

@trim()
def wall(T):
    M = T.M
    for z, y, h in ((.70, .79, .24), (2.25, .575, .18)):
        for s in (-1,1): band(M, T.metal, [V((s*.98, s*(y-.02), z)), V((-s*.98, s*(y-.02), z))], .08, h, False)   # the way it runs says which side is out
    T.lamp((0, 0, 3.22), .15, post=.3)
    if T.rich:
        for i, x in enumerate((-.72, -.34, .34, .72)): bloom(M, (x, (-1)**i*.22, 2.98), (0, (-1)**i*.5, 1), .2, 'rose' if i % 2 else 'bloom2', i)
        for s in (-1,1): garland(M, [V((-.9, s*.80, 1.34)), V((0, s*.82, 1.16)), V((.9, s*.80, 1.34))], 4, .15, 0, .5, 0, False)

@trim()
def tunnel(T):
    M = T.M
    arc = [V((.86*cos(a), .46, .02+1.17*sin(a))) for a in [k*pi/12 for k in range(13)]]
    band(M, T.metal, arc, .11, .13, False, (0,1,0))
    for s in (-1,1): M.box(T.metal, (s*.86, .5, .36), (.26,.9,.09), bevel=0)
    T.lamp((0, -.32, 1.55), .14, post=.3)
    if T.rich:
        garland(M, [V((-.82,.56,.55)), V((-.55,.56,1.02)), V((0,.56,1.26)), V((.55,.56,1.02)), V((.82,.56,.55))], 5, .17, 0, 1.4, 0, False)

@trim()
def repair(T):
    M = T.M; band(M, T.metal, circle((0,0,.34), .80, 18), .07, .2)
    P = [V(q) for q in ((0,0,.2),(.10,.03,.9),(-.06,.02,1.7),(.05,0,2.4),(0,0,2.95))]
    for k, r in ((1,.30),(2,.26),(3,.22)): hoop(M, T.metal, P[k], P[k+1]-P[k-1], r, .065, 12)
    T.lamp((.55, .45, 1.15), .15, post=.9)
    if T.rich:
        T.lamp((-.55, .45, 1.15), .15, post=.9)
        garland(M, circle((0,0,.52), .66, 12), 9, .17, 0, .8)
        for k in (1,2,3): bloom(M, P[k]+V((0,.30-.02*k,.16)), (0,1,.5), .2, 'bloom2' if k == 2 else 'rose')

@trim()
def barracks(T):
    M = T.M; T.rim(3, .30)
    band(M, T.metal, circle((0,-.1,1.15), 2.12, 19), .10, .28)
    band(M, T.metal, circle((0,-.1,3.12), 2.01, 19), .10, .22)
    band(M, T.metal, circle((0,-.1,6.05), 1.12, 20), .09, .2)
    for k in range(10): a = k*tau/10; M.box(T.metal, (cos(a)*2.10, -.1+sin(a)*2.10, 4.53), (.42,.88,.10), rot=(0,0,math.degrees(a)), bevel=0)
    if T.rich:
        garland(M, circle((0,-.1,3.55), 2.40, 24), 20, .25, 0, .9)
        garland(M, circle((0,-.1,5.65), 1.55, 16), 10, .2, 0, .9, 1)

@trim(2)
def dock(T):
    M = T.M; T.rim(4, .28, w=.22)
    for s in (-1,1):
        for z in (1.3, 3.2, 5.1): band(M, T.metal, circle((s*2.75, -3.2, z), .27, 12), .09, .3)
        T.lamp((s*2.75, -3.2, 6.85), .26, post=.5)
    band(M, T.metal, [V((2.75*cos(k*pi/14), -3.2, 6.2+1.55*sin(k*pi/14))) for k in range(15)], .13, .24, False, (0,1,0))
    band(M, T.metal, circle((0,.3,.30), 3.50, 22), .09, .18)

def thorns(M, m, c, r, n, long, wide, tip=.35, turn=0.):
    for i in range(n):
        a = i*tau/n+turn; o = V((cos(a), sin(a), 0)); spike(M, m, V(c)+o*r, o+V((0,0,tip*(1 if i % 2 else -.3))), long*(1 if i % 2 else .72), wide)

@trim(2, 3, 4)
def turret(T):
    M = T.M
    band(M, T.metal, circle((0,0,.42), .76, 16), .08, .2); band(M, T.metal, circle((0,0,1.72), .50, 14), .08, .18)
    if T.tier == 2:
        T.lamp((0, .72, .95), .14, post=.35)
        T.on('head', (0,0,1.6)); hoop(M, T.metal, (0,.06,1.96), (0,1,0), .50, .07, 16)
        for s in (-1,1): hoop(M, T.metal, (s*.19, .55, 1.63), (0,1,0), .11, .05, 8)
        T.lamp((0, -.12, 2.78), .14, post=.2, part='head')
        return
    if T.tier == 3:   # far-seeing: tall and slender, a long tube to look through, plumes, pale blue light
        T.lamp((0, .72, .95), .14, 'glowblue', post=.35)
        T.on('head', (0,0,1.6)); hoop(M, 'gilt', (0,.06,1.96), (0,1,0), .50, .06, 16)
        M.cyl('white', (0,-.25,2.66), .13, 1.75, r2=.17, seg=10, rot=(-90,0,0), bevel=0)
        for y, r in ((-.25,.16), (.42,.18), (1.40,.22)): hoop(M, 'gilt', (0,y,2.66), (0,1,0), r, .05, 10)
        gem(M, 'glowblue', (0,1.52,2.66), .15)
        M.cyl('gilt', (0,.05,2.35), .05, .3, seg=6, bevel=0)
        for i, (x, l, m) in enumerate(((0,1.75,'sea'), (-.2,1.4,'white'), (.2,1.4,'white'), (-.36,1.0,'sea'), (.36,1.0,'sea'))):
            blade(M, m, (x*.5, -.30, 2.45), (x, -.45, 1.0), (1,0,0), l, .30)
        T.on('body'); garland(M, circle((0,0,.24), .78, 12), 8, .15, 0, .6)
    else:   # fierce: squat and bristling, thorns all round, embers
        T.lamp((0, .72, .95), .16, 'ember', post=.35)
        thorns(M, 'gilt', (0,0,1.74), .50, 12, .55, .09, .5); thorns(M, 'thorn', (0,0,.44), .76, 14, .45, .10, .7)
        T.on('head', (0,0,1.6)); hoop(M, 'gilt', (0,.06,1.96), (0,1,0), .50, .08, 16)
        for i in range(9):
            a = pi*(i/8.0); o = V((cos(a), -.25, sin(a))).normalized(); spike(M, 'thorn' if i % 2 else 'gilt', V((0,-.02,1.96))+o*.50, o, .80 if i % 2 else .55, .12)
        for s in (-1,1):
            gem(M, 'ember', (s*.66, .15, 1.80), .19); hoop(M, 'gilt', (s*.66, .15, 1.80), (0,0,1), .19, .04, 10)
            spike(M, 'thorn', (s*.19, .95, 1.62), (s*.25, 1, .15), .75, .08); spike(M, 'thorn', (s*.19, .55, 1.70), (s*.6, .4, .8), .5, .08)
        T.on('body'); garland(M, circle((0,0,.24), .78, 12), 5, .15, 0, .6)

@trim(2, 3, 4)
def harpoon(T):
    M = T.M; T.rim(2, .30, lamps=False)
    band(M, T.metal, circle((0,0,.40), 1.46, 24), .08, .24); band(M, T.metal, circle((0,0,1.26), 1.06, 20), .09, .2)
    lamps = 'holy' if T.tier == 2 else 'glowblue' if T.tier == 3 else 'ember'
    for s in ((1,) if T.tier == 2 else (-1,1)): T.lamp((s*1.66, 1.66, 1.30), .2, lamps, post=.95)
    B = lambda s: [V((s*x, y, z)) for x, y, z in ((0,1.45,1.98),(.35,1.58,2.00),(.85,1.55,2.04),(1.35,1.22,2.10),(1.70,.78,2.16),(1.92,.60,2.20),(2.06,.72,2.24))]
    T.on('head', (0,0,1.6))
    for s in (-1,1):
        P = B(s)
        for k in (2,4,5): hoop(M, T.metal, P[k], P[k+1]-P[k-1], .14-.014*k, .055, 8)
    if T.tier == 2:
        T.lamp((0, -.95, 3.38), .15, post=.1, part='head')
    elif T.tier == 3:   # far-seeing
        M.cyl('white', (0,-.5,3.50), .15, 2.6, r2=.20, seg=10, rot=(-90,0,0), bevel=0)
        for y, r in ((-.5,.18), (.6,.21), (2.05,.26)): hoop(M, 'gilt', (0,y,3.50), (0,1,0), r, .055, 10)
        gem(M, 'glowblue', (0,2.16,3.50), .18); M.cyl('gilt', (0,-.45,2.9), .06, .55, seg=6, bevel=0)
        for x, l, m in ((0,2.4,'sea'), (-.3,1.9,'white'), (.3,1.9,'white'), (-.55,1.35,'sea'), (.55,1.35,'sea')):
            blade(M, m, (x*.6, -.8, 2.8), (x, -.5, 1.0), (1,0,0), l, .40)
        for s in (-1,1): blade(M, 'sea', B(s)[6], (s*.5, -.2, 1), (0,1,0), 1.1, .34)
        T.on('body'); garland(M, circle((0,0,.66), 1.38, 16), 10, .2, 0, .8)
    else:   # fierce
        for s in (-1,1):
            P = B(s)
            for k in range(1,7):
                d = (P[k]-P[k-1]).normalized(); o = V((s*d.y, -s*d.x, 0)) if True else V()
                if o.y < 0 and k < 4: o = -o
                spike(M, 'thorn' if k % 2 else 'gilt', P[k], o.normalized()+V((0,0,.5)), .55, .09); spike(M, 'gilt', P[k], (o*.6+V((0,0,1))), .36, .07)
            gem(M, 'ember', P[6]+V((0,0,.22)), .17)
        spike(M, 'thorn', (0,2.95,2.05), (.35,1,0), .55, .1); spike(M, 'thorn', (0,2.95,2.05), (-.35,1,0), .55, .1)
        for i in range(7):
            a = pi*(i/6.0); o = V((cos(a), -.2, sin(a))).normalized(); spike(M, 'thorn' if i % 2 else 'gilt', V((0,-.66,2.92))+o*.42, o, .6, .09)
        T.on('body'); thorns(M, 'thorn', (0,0,.44), 1.45, 18, .42, .12, .9); thorns(M, 'gilt', (0,0,1.28), 1.06, 14, .5, .09, .6)

if __name__ == '__main__':
    names = sys.argv[1:] or list(REG)
    for n in names: base(n)
    total = []
    for n in names:
        fn, tiers = REG[n]
        for tier in tiers:
            M = Model('trim_%s_%d' % (n, tier)); M.fine = 99; M.floor = .5; T = Trim(M, n, tier); fn(T)
            for k in [k for k, p in M.parts.items() if k != 'body' and not p['bm'].faces]: del M.parts[k]
            t = M.export(OUT); total.append((M.name, t)); print('TRIM %-18s %5d tris  %s' % (M.name, t, ' '.join(M.parts)), flush=True)
    print('TRIMS %d models, %d tris, most %s' % (len(total), sum(t for _, t in total), max(total, key=lambda q: q[1])))
