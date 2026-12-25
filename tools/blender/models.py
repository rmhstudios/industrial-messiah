"""All game models. Style: monolithic, brutalist, matte, few big shapes with small detail for scale.
Usage: python tools/blender/models.py [name ...]   (needs `pip install bpy`)"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
from detail import Loft, Quad, Drum, plate, plates, hull as skin, clad, ladder, rail, ram, hose, lamp, frustum, mass, slab, pipe, ring, walk, cage, wheel, _n
import kit
kit.COL.update(gild=(.80,.55,.18),marble=(.86,.84,.80))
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

def flywheel(M, at, r, w=.10, m='hull', spokes=5):
    """A wheel that turns about X, with spokes, a crank pin and one painted mark, so its turning shows."""
    M.lathe(m, at, [(r-.09,-w/2),(r,-w/2),(r,w/2),(r-.09,w/2),(r-.09,-w/2)], 28, rot=(0,90,0)); M.lathe('steel', at, [(.02,-w*.8),(.10,-w*.8),(.10,w*.8),(.02,w*.8)], 14, rot=(0,90,0))
    for i in range(spokes): a = i*tau/spokes; M.tube('hull2', [(at[0],at[1]+.06*cos(a),at[2]+.06*sin(a)),(at[0],at[1]+(r-.05)*cos(a),at[2]+(r-.05)*sin(a))], .035, 6)
    M.cyl('gold', (at[0]+w*.3,at[1]+r*.6,at[2]), .045, .10, rot=(0,90,0), seg=10, bevel=0); M.box('gold', (at[0],at[1]+(r+.004),at[2]-.06), (w*.9,.012,.12), bevel=0)

def girder(M, a, b, y, z, w=.9, h=.85, bay=1.0):
    """A box truss along x with a walkway on top."""
    n = round((b-a)/bay); X = [a+(b-a)*i/n for i in range(n+1)]
    for dy in (-w/2,w/2):
        for dz in (0,h): M.box('hull', ((a+b)/2,y+dy,z+dz-.06), (b-a,.12,.12), bevel=.015, plain=True)
        for i, x in enumerate(X): M.box('hull2', (x,y+dy,z), (.08,.07,h), bevel=0); (M.tube('hull2', [(x,y+dy,z+(0 if i % 2 else h)),(X[i+1],y+dy,z+(h if i % 2 else 0))], .035, 6) if i < n else None)
    for i, x in enumerate(X): M.box('hull2', (x,y,z-.03), (.07,w,.06), bevel=0); M.box('hull2', (x,y,z+h-.03), (.07,w,.06), bevel=0)
    plates(M, 'hull2', Quad((a,y-w/2,z+h),(b,y-w/2,z+h),(b,y+w/2,z+h),(a,y+w/2,z+h)), [i/(n//2) for i in range(n//2+1)], [0,1], .02, .03, .04, .01); [rail(M, [(a,y+d,z+h+.07),(b,y+d,z+h+.07)], .85, step=1.2) for d in (-w/2,w/2)]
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
        for z, x in ((1.7,2.24),(2.5,2.34),(3.3,2.30),(4.1,2.12)): M.box('gild', (s*x,0,z), (.12,.62,.34), bevel=.015)
    M.ball('glow', (0,0,3.7), .42); M.lathe('gold', (0,0,3.7), [(.70,-.03),(.76,0),(.70,.03),(.66,0),(.70,-.03)], 40, rot=(90,0,0)); M.lathe('copper', (0,0,3.7), [(.90,-.02),(.93,0),(.90,.02),(.88,0),(.90,-.02)], 40, rot=(90,0,40)); M.tube('steel', [(0,0,6.35),(0,0,4.62)], .014, 6)
    M.lathe('stone', (0,0,1.15), [(.52,0),(.50,.12),(.36,.22),(.40,.62),(.56,.74),(.56,.82),(.42,.82),(.34,.72),(.02,.70)], 24); [M.cyl('white', (2.05*cos(a),2.05*sin(a),.58), .06, .22+.2*rr.random(), seg=8) for a in [i*.7 for i in range(9)] if abs(cos(a)) < .95]; [M.ball('glow', (1.0*cos(a),1.0*sin(a),1.24), .045, seg=6) for a in [i*tau/7+.4 for i in range(7)]]

def arc(r, a, b, n, c, s): return [(c[0]-s*r*sin(a+(b-a)*i/n), c[1]-r*cos(a+(b-a)*i/n)) for i in range(n+1)]
@model
def arrow(M): M.poly('glow', [(-.5,-.55),(0,-.15),(.5,-.55),(.5,.05),(0,.55),(-.5,.05)], .10, (0,0,0), bevel=.02)

def tri(M, m, p, thick):
    """Flat three sided pane, p counterclockwise seen from outside."""
    import bmesh; bm = bmesh.new(); n = (p[1]-p[0]).cross(p[2]-p[0]).normalized(); g = (p[0]+p[1]+p[2])/3; a = [bm.verts.new(q) for q in p]; b = [bm.verts.new(q-n*thick) for q in p]; bm.faces.new(a)
    for i in range(3): bm.faces.new((a[i], b[i], b[(i+1) % 3], a[(i+1) % 3]))
    M._add(bm, m, (0,0,0), (0,0,0), 0)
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
def shield(M): M.ball('glowblue', (0,0,0), 1, seg=24)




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
def rack(M):
    # sealed canisters with clamped lids, tied grain sacks that sag, latched crates, a coil and a folded blanket
    rr = random.Random(11); [M.box('leather', (x,y,0), (.09,.09,2.3), bevel=.01) for x in (-.88,.88) for y in (-.42,.42)]
    for z in (.12,.82,1.52,2.2): M.box('leather', (0,0,z), (1.84,.92,.045), bevel=.008); [M.box('gild', (0,y,z-.05), (1.76,.03,.07), bevel=.006) for y in (-.43,.43)]
    for y in (-.42,.42): M.box('leather', (0,y,1.15), (1.9,.012,.05), rot=(0,50 if y < 0 else -50,0), bevel=0) if y < 0 else None
    def can(x, y, z, r, h, m):
        M.lathe(m, (x,y,z), [(0,0),(r*.94,0),(r,.02),(r,h*.30),(r*1.035,h*.32),(r*1.035,h*.37),(r,h*.39),(r,h*.74),(r*.90,h*.84),(r*.90,h*.87)], seg=18)
        M.lathe('gild', (x,y,z+h*.87), [(r*.95,0),(r*.97,.012),(r*.97,.04),(r*.80,.055),(r*.3,.06),(0,.06)], seg=18); M.box('gild', (x+r*.95,y,z+h*.76), (.03,.05,.12), bevel=.006)
    def sack(x, y, z, r, h):
        q = rr.uniform(0,360); M.lathe('cloth', (x,y,z), [(0,0),(r*.80,.0),(r*1.03,h*.13),(r*1.05,h*.32),(r*.93,h*.55),(r*.62,h*.74),(r*.26,h*.84),(r*.17,h*.87),(r*.24,h*.93),(r*.36,h),(r*.2,h*.985),(0,h*.95)], seg=26, rot=(rr.uniform(-5,5),rr.uniform(-5,5),q), lobes=9, depth=.035, wild=.02, grain=6.)
        M.lathe('belt', (x,y,z+h*.855), [(r*.20,-.012),(r*.23,0),(r*.20,.014)], seg=12)
    def box(x, z, w, h):
        M.box('hull' if rr.random() < .6 else 'sail', (x,.0,z), (w,.62,h), bevel=.012, taper=(.985,.985)); M.box('leather', (x,0,z+h-.05), (w+.02,.64,.05), bevel=.01)
        for y in (-.315,.315): M.box('gild', (x,y,z+h*.62), (.05,.03,.10), bevel=.006); [M.box('leather', (x+k*(w*.5-.03),y,z+.0), (.035,.012,h), bevel=0) for k in (-1,1)]
    can(-.66,.20,.155,.15,.46,'copper'); can(-.64,-.20,.155,.16,.40,'concrete'); sack(-.22,.10,.155,.23,.50); sack(.10,-.18,.155,.19,.42); box(.54,.155,.56,.34)
    box(-.55,.855,.54,.38); can(-.08,.18,.855,.13,.44,'copper'); can(-.10,-.16,.855,.13,.38,'copper'); sack(.30,.06,.855,.22,.46); can(.68,.18,.855,.12,.50,'concrete'); can(.68,-.16,.855,.13,.34,'cloth2')
    sack(-.60,.02,1.555,.24,.48); sack(-.16,.14,1.555,.19,.40); can(.20,.10,1.555,.15,.42,'cloth2')
    for i in range(3): M.box('sail' if i % 2 else 'cloth2', (.62,0,1.555+i*.075), (.46-.02*i,.60-.03*i,.07), bevel=.032)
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

def cab_harvester(M):
    # the ladybird's head: big round glasses, two long track levers, everything within reach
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

def cab_behemoth(M):
    # the tortoise's brow, right over the reel: walls as thick as a hand, wide windows, a ship's wheel, columns of spice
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

def cab_leviathan(M):
    # the whale's crystal gallery: a wide curved window, copper kettles, glasses, a tram driver's wheel on a column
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
    # the driver's own hands, bound in linen. A hand holds a bar along x that runs through the origin, the wrist comes in from behind
    M.fine = .06; M.floor = .25; V = Vector
    def band(x, y, z, r, w, tip, flat=1., m='cloth'):   # one turn of the strip, each lying over the one before
        n = 22; bm = bmesh.new(); R = [[bm.verts.new((x+cos(a)*(r+q), y+u*w+sin(a)*tip, z+sin(a)*(r+q)*flat)) for u, q in ((-.5,-.003),(-.46,.0042),(.44,.0058),(.5,.0046),(.5,-.004))] for a in [k*tau/n for k in range(n)]]
        [bm.faces.new((R[k][c], R[(k+1)%n][c], R[(k+1)%n][c+1], R[k][c+1])) for k in range(n) for c in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=False)
    for s, k in ((-1,'l'),(1,'r')):
        M.part('glove_'+k, (0,0,0))
        for f in range(4):   # over the bar and round it
            x = s*(-.034+f*.0232); l = (.92,1.0,.96,.82)[f]; q = [V((x*.95,-.066,.022)), V((x,-.028,.037)), V((x,.008,.035*l+.001)), V((x,.030,.012)), V((x,.025,-.015)), V((x*.98,.004,-.029*l))]; M.tube('skin', q, .0112*(.90 if f == 3 else 1), 10, .0088); M.ball('skin', q[-1], .0091, seg=10)
        M.ball('skin', (0,-.082,.008), .05, (.92,1.0,.46), 20); M.tube('skin', [V((-s*.032,-.098,.004)), V((-s*.052,-.052,-.004)), V((-s*.047,-.014,-.023)), V((-s*.026,.010,-.033))], .0140, 10, .0098); M.ball('skin', (-s*.026,.010,-.033), .0100, seg=10)
        [band(0, -.066-.017*i, .008, .0455-.0014*i, .022, s*(.010 if i % 2 else -.006), .54+.03*i) for i in range(4)]   # across the palm
        M.part('sleeve_'+k, (0,0,0)); M.lathe('skin', (0,0,0), [(.0001,-.012),(.026,-.010),(.027,.03),(.036,.14),(.043,.24),(.045,.42),(.0001,.44)], 18, rot=(90,0,0)); n = 19
        for i in range(n): y = .004+i*.0225; r = .0255+.016*min(1, y/.24)+(0,.0030,.0012)[i % 3]; band(0, -y, 0, r, .029, s*(.012,-.009,.015,.005)[i % 4], 1., ('cloth','quilt','cloth','cloth','quilt')[i % 5])

# ---------------------------------------------------------------- stations: where people work with their hands. One family: battered stone, a brass instrument, an amber lamp
import bmesh
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): R.seed(4); M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts%s' % (n, t, len(M.parts), ', thin tubes' if getattr(M, 'thin', 0) else ''))
