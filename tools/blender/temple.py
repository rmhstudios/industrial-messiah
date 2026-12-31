"""The temple of Solomon (1 Kings 6 and 7), 32 x 32 m, in seven stages, and what stands around while each of them rises. Same use as eden.py: python tools/blender/temple.py [name ...]
All share one origin: the middle of the site on the ground. `temple1` to `temple7` hold only what a stage adds, the game draws them together."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from kit import Model
from detail import Quad, plates, frustum
from eden import OUT, put, petal, ring_, arch, beam, flat, sheet, pinion, bench
from mathutils import Vector, Matrix
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f

# ---- where things are
EDGE = 15.9; IN = 15.1                       # the outer face of the great wall and its inner one
COURT, HOUSE = .90, 1.80                     # floors
NICHE, STAIR = (6.9, 13.7), (4.0, 13.7)      # the front steps back there, half as wide as that, so that stair and desk stand before the gate
GATE = 2.0                                   # half a side gate, in the middle of each side
POD = (7.2, -14.1, 7.4)                      # the raised floor of the house: half its width, its back, its front
RISE, TREAD = .225, .45
SEA, ALTAR = (8.9, 10.4), (-9.6, 9.9)       # with 0.7 m and more to walk round each
PORCH = (6.0, 1.0, 5.5)                      # half its width, back, front
HALL = (4.5, 5.3, -7.0, 12.8)                # half inside, half outside, its back, the top of its walls
INNER = (3.8, 5.3, -7.6, -13.3, -13.9, 10.4) # half inside, half outside, front, back inside, back outside, top
PILLAR = (3.7, 6.7)

# ---- tools
def blk(M, m, x0, x1, y0, y1, z0, z1, b=.05, t=0.):
    """A stone from corner to corner. t: how far its top leans in."""
    a = (abs(x1-x0)/2, abs(y1-y0)/2); frustum(M, m, ((x0+x1)/2, (y0+y1)/2), a, (a[0]-t, a[1]-t), z0, z1, b)
def cuts(rng, L, w, wob=.16):
    n = max(1, round(L/w)); return [0.]+[(i+rng.uniform(-wob, wob))*L/n for i in range(1, n)]+[L]
def course(M, m, a, b, th, z0, z1, w=2., rng=None, c=.09, jut=.07):
    """One row of hewn stones from a to b, th thick. Every joint is a groove."""
    a, b = Vector(a), Vector(b); L = (b-a).length; d = (b-a)/L; rng = rng or random.Random(1); q = cuts(rng, L, w)
    for i, (s, e) in enumerate(zip(q, q[1:])):
        o = rng.uniform(0, jut); p, r = a+d*s, a+d*e; h = (th-o)/2; k = m if isinstance(m, str) else rng.choice(m)
        if abs(d.x) > .5: blk(M, k, min(p.x, r.x), max(p.x, r.x), p.y-h, p.y+h, z0, z1, c)
        else: blk(M, k, p.x-h, p.x+h, min(p.y, r.y), max(p.y, r.y), z0, z1, c)
def paving(M, x0, x1, y0, y1, z, w=1.6, mats=('stone','marble','stone'), seed=1, gap=.035, stagger=False):
    """Flags whose tops lie at z, on a bed."""
    rng = random.Random(seed); nx, ny = max(1, round((x1-x0)/w)), max(1, round((y1-y0)/w)); lots = {}
    flat(M, 'concrete2', [[(x0,y0,z-.03),(x1,y0,z-.03),(x1,y1,z-.03),(x0,y1,z-.03)]])
    for i in range(nx):
        for j in range(ny): lots.setdefault(mats[(i+j) % 2] if len(mats) == 2 else rng.choice(mats), []).append((i, j))
    for m, L in lots.items(): plates(M, m, Quad((x0,y0,z-.05),(x1,y0,z-.05),(x1,y1,z-.05),(x0,y1,z-.05)), [i/nx for i in range(nx+1)], [j/ny for j in range(ny+1)], gap, 0, .05, .02, skip=lambda i, j, L=set(L): (i, j) not in L, out=Vector((0,0,1)))
def copies(M, make, places):
    """What `make` builds round 0,0,0, at every place: (x, y, z, turn, size)."""
    bm0 = M.cur['bm']; M.cur['bm'] = bmesh.new(); make(); me = bpy.data.meshes.new('c'); M.cur['bm'].to_mesh(me); M.cur['bm'].free(); M.cur['bm'] = bm0
    for p in places:
        x, y, z, a, k = (*p, 0, 1)[:5] if len(p) < 5 else p; c = me.copy(); c.transform(Matrix.Translation((x,y,z)) @ Matrix.Rotation(math.radians(a), 4, 'Z') @ Matrix.Scale(k, 4)); bm0.from_mesh(c); bpy.data.meshes.remove(c)
    bpy.data.meshes.remove(me)
def face(o, d):   # a frame for what hangs on a wall: at(right, up, out)
    o, d = Vector(o), Vector(d); r = Vector((0,0,1)).cross(d); return lambda x, z, y=0.: o+r*x+Vector((0,0,z))+d*y
def panel(M, m, at, x0, x1, z0, z1, t, y=0., b=.03):
    """A slab on a wall, t thick."""
    P = [at(x, z, h) for x, z in ((x0,z0),(x1,z0),(x1,z1),(x0,z1)) for h in (y, y+t)]; lo, hi = [min(p[i] for p in P) for i in range(3)], [max(p[i] for p in P) for i in range(3)]; blk(M, m, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2], min(b, t*.45))
def rosette(M, at, x, z, r, y=0., m='gild'):
    """An open flower (1 Kings 6:18)."""
    c = at(x, z, y); n = at(x, z, y+1)-c; u = at(x+1, z, y)-c; v = Vector((0,0,1))
    for k in range(6): a = k*tau/6; o = u*cos(a)+v*sin(a); petal(M, m, c+o*r*.18+n*.03, o+n*.25, n-o*.2, r*.95, r*.80, .15, .1, .2, 2, 2, .02)
    M.ball(m, c+n*.06, r*.24, seg=6)
def palm(M, at, x, z0, z1, y=0., m='gild', w=None):
    """A palm tree of gold on a wall (1 Kings 6:29)."""
    H = z1-z0; n = at(0, 0, 1)-at(0, 0, 0); q = w or H*.30; top = z0+H*.66
    P = [at(x, z0, y+.04), at(x, z0+H*.35, y+.06), at(x, top, y+.06)]; M.tube(m, P, H*.030, 6, H*.020); panel(M, m, at, x-H*.09, x+H*.09, z0-.02, z0+H*.05, .08, y)
    for a in (90, 52, 128, 18, 162, -22, 202):
        r = math.radians(a); o = at(x+cos(r), sin(r), 0)-at(x, 0, 0); down = Vector((0,0,-1)); L = q*(1.12 if a in (90, 52, 128) else 1.0); petal(M, m, at(x, top, y+.05), o, n, L, L*.36, .10, .05, .35, 3, 2, .02)
    for s in (-1, 1): M.ball(m, at(x+s*q*.16, top-q*.20, y+.08), q*.11, (1,1,1.25), 6)
def window(M, at, x, z0, z1, w, y=0., m='marble', pane='panegold', t=.14):
    """Narrow, with a round head and light behind it."""
    r = w/2; zc = z1-r; n = 6; I = [(x-r,z0)]+[(x-r*cos(pi*k/n), zc+r*sin(pi*k/n)) for k in range(n+1)]+[(x+r,z0)]; O = [(x-r-t,z0)]+[(x-(r+t)*cos(pi*k/n), zc+(r+t)*sin(pi*k/n)) for k in range(n+1)]+[(x+r+t,z0)]
    bm = bmesh.new(); f = bm.faces.new([bm.verts.new(at(*p, y+.03)) for p in I]); f.normal_update()
    if f.normal.dot(at(0,0,1)-at(0,0,0)) < 0: f.normal_flip()
    put(M, pane, bm, False); bm = bmesh.new(); R = [[bm.verts.new(at(*p, y+h)) for p in Q] for Q, h in ((I,0),(I,.13),(O,.13),(O,0))]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[k+1], b[k+1], b[k])) for k in range(len(I)-1)]
    [bm.faces.new([q[k] for q in R]) for k in (0, len(I)-1)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False); panel(M, m, at, x-r-t*1.6, x+r+t*1.6, z0-.14, z0, .12, y)
def ledge(M, m, x0, x1, y0, y1, z0, z1, out=.12, b=.04):
    """A band all round a block."""
    blk(M, m, x0-out, x1+out, y0-out, y1+out, z0, z1, b)
def merlons(M, m, x0, x1, y0, y1, z, w=.62, h=.62, th=.34, gap=.55, sides='nsew', cap=None):
    """Battlements with a step on each shoulder, round the top of a block."""
    def run(a, b, f):
        L = b-a; n = max(2, round((L+gap)/(w+gap))); p = (L-w)/(n-1)
        for i in range(n): f(a+w/2+p*i)
    def one(x, y, q):
        for k, (u, z0, z1) in enumerate(((w,z,z+h*.55),(w*.55,z+h*.5,z+h))): a, b = (u/2, th/2) if q else (th/2, u/2); blk(M, m, x-a, x+a, y-b, y+b, z0, z1, .035)
        if cap: M.lathe(cap, (x,y,z+h-.02), [(.10,0),(.15,.10),(.10,.22),(.01,.38)], 8)
    if 'n' in sides: run(x0, x1, lambda x: one(x, y1-th/2, 1))
    if 's' in sides: run(x0, x1, lambda x: one(x, y0+th/2, 1))
    if 'e' in sides: run(y0+w+gap*.6, y1-w-gap*.6, lambda y: one(x1-th/2, y, 0))
    if 'w' in sides: run(y0+w+gap*.6, y1-w-gap*.6, lambda y: one(x0+th/2, y, 0))
def bowl(M, x, y, z, r=.42):
    """A dish of gold with a fire in it."""
    M.lathe('gild', (x,y,z), [(r*.75,0),(r*.7,.08),(r*.26,.16),(r*.22,.34),(r*.62,.50),(r*1.05,.70),(r*1.12,.84),(r*.98,.84),(r*.6,.62),(.02,.60)], 14); fire(M, (x,y,z+.62), r*.85, r*2.6, 5)
def fire(M, at, r, h, n):
    """Tongues that bend towards each other."""
    at = Vector(at); M.ball('glow', at+Vector((0,0,r*.10)), r, (1,1,.42), 10)
    for i in range(n):
        a = i*2.4; q = r*.62*math.sqrt(i/n); o = at+Vector((cos(a)*q, sin(a)*q, 0)); H = h*(1-.5*q/r); w = r*(.42-.03*i); P = [o+Vector((cos(a+2.0*u+1.2)*w*.55*sin(u*4), sin(a+2.0*u+1.2)*w*.55*sin(u*4), H*u))-Vector((cos(a),sin(a),0))*q*.5*u for u in (0,.18,.38,.60,.80,1)]; bm = bmesh.new(); R = [[bm.verts.new(p+Vector((cos(b),sin(b),0))*w*g) for b in [t*tau/6 for t in range(6)]] for p, g in zip(P, (.55,1.,.92,.58,.28,.02))]
        for u, v in zip(R, R[1:]): [bm.faces.new((u[t], u[(t+1)%6], v[(t+1)%6], v[t])) for t in range(6)]
        put(M, 'halo' if i % 2 == 0 else 'glow', bm)
def pillar(M, h, r=.17, m='marble', cap='gild', seg=12):
    """A column with a lily for its head."""
    M.box(m, (0,0,0), (r*3.0,r*3.0,.12), bevel=.02); M.lathe(m, (0,0,.10), [(r*1.4,0),(r*1.45,.05),(r*1.05,.14),(r*1.0,.20),(r*.84,h-.62)], seg); M.lathe(cap, (0,0,h-.55), [(r*.86,0),(r*1.10,.02),(r*1.10,.07),(r*.86,.09)], seg); M.lathe(m, (0,0,h-.47), [(r*.84,0),(r*1.0,.10),(r*1.65,.28),(r*1.9,.33),(r*1.9,.35)], seg); M.box(m, (0,0,h-.13), (r*4.0,r*4.0,.13), bevel=.02)
def lily(M, x, y, z, k, m='gild'):
    """A finial: a bud among open petals."""
    M.lathe(m, (x,y,z), [(k*.30,0),(k*.34,.06*k),(k*.14,.16*k),(k*.12,.34*k),(k*.30,.52*k),(k*.34,.70*k),(k*.20,1.0*k),(k*.05,1.32*k),(.01,1.5*k)], 10)
    for i in range(6): a = i*tau/6; o = Vector((cos(a), sin(a), 0)); petal(M, m, Vector((x,y,z+.36*k))+o*k*.10, o*.55+Vector((0,0,1.0)), Vector((0,0,.5))-o, k*1.05, k*.50, .25, .75, .35, 4, 2, .03*k)
def rimmon(M, x, y, z, k, m='gild', seg=9):
    """A finial: a pomegranate on its stalk, with its little crown."""
    M.lathe(m, (x,y,z), [(k*.30,0),(k*.32,.08*k),(k*.12,.16*k),(k*.11,.30*k),(k*.34,.46*k),(k*.44,.70*k),(k*.38,.94*k),(k*.16,1.10*k),(k*.12,1.18*k),(k*.24,1.42*k),(k*.05,1.26*k)], seg)

# ---- the site
@model
def temple(M):
    """What is staked out: corner stones, pegs and lines, a few stones, and the desk with the plans, which stays."""
    M.fine = 3.; M.floor = .38; M.grime = .7; rng = random.Random(3); g = .20
    def line(P, z=g):
        for a, b in zip(P, P[1:]):
            a, b = Vector((*a, 0)), Vector((*b, 0)); n = max(1, round((b-a).length/3.2)); M.tube('wool', [a.lerp(b, i/(n*2))+Vector((0,0,z-(.05 if i % 2 else 0))) for i in range(n*2+1)], .060, 5)
            for i in range(n+1): p = a.lerp(b, i/n); M.cyl('leather', p-Vector((0,0,.5)), .075, .5+z+.06, .06, 6, bevel=0)
    e, q = 15.6, 7.3; [line([(s*q,e),(s*e,e),(s*e,GATE+.4)]) for s in (-1,1)]; [line([(s*e,-GATE-.4),(s*e,-e),(0,-e)]) for s in (-1,1)]; line([(-POD[0],POD[1]),(-POD[0],POD[2]),(-2.4,POD[2])]); line([(2.4,POD[2]),(POD[0],POD[2]),(POD[0],POD[1]),(-POD[0],POD[1])])
    [line([(-4.9,y),(4.9,y)], .17) for y in (PORCH[1],HALL[2])]
    for x in (-1,1):
        for y in (-1,1): blk(M, 'marble', x*15.0-.85, x*15.0+.85, y*15.0-.85, y*15.0+.85, -1.5, .25, .07); blk(M, 'gild', x*15.0-.38, x*15.0+.38, y*15.0-.38, y*15.0+.38, .2, .285, .03)
    for x, y, w, d, m in ((-9.4,8.6,2.4,1.1,'marble'),(-10.2,6.6,1.6,1.2,'stone'),(9.6,-9.4,2.2,1.2,'stone'),(11.0,-7.4,1.4,1.3,'marble'),(-11.3,-9.8,2.0,1.1,'concrete2'),(0,-10.6,2.6,1.4,'marble')): blk(M, m, x-w/2, x+w/2, y-d/2, y+d/2, -.6, .27, .06)
    for x, y in ((SEA[0],SEA[1]),ALTAR): ring_(M, 'sail', (x,y,.05), (0,0,1), 2.3, .07, 28, 5)
    # the desk: it looks out over the front edge, whoever reads it stands outside. Its scroll shows the plan of the house
    x, y = 5.0, 14.6; M.lathe('concrete2', (x,y,-.6), [(.62,0),(.62,.66),(.56,.72),(.02,.72)], 16); M.lathe('marble', (x,y,.10), [(.46,0),(.46,.07),(.26,.16),(.20,.30),(.19,.56),(.30,.70),(.34,.76),(.02,.76)], 16); ring_(M, 'gild', (x,y,.42), (0,0,1), .20, .045, 14, 5)
    T = Matrix.Translation((x,y,.98)) @ Matrix.Rotation(math.radians(-24), 4, 'X'); R = [-24,0,0]; at = lambda a, b, c: T @ Vector((a,b,c)); M.box('marble', at(0,0,-.10), (1.36,.94,.12), rot=R, bevel=.03); M.box('leather', at(0,0,.02), (1.24,.82,.03), rot=R, bevel=.01)
    sheet(M, 'white', lambda u, v: at(-.50+1.0*u, -.34+.68*v, .055+.05*(2*u-1)**4), 10, 2, .02)
    for s in (-1,1): M.tube('leather', [at(s*.53,-.40,.13), at(s*.53,.40,.13)], .068, 8); [M.ball('gild', at(s*.53,t,.13), .070, seg=8) for t in (-.44,.44)]
    def ink(m, a0, a1, b0, b1): M.box(m, at((a0+a1)/2,(b0+b1)/2,.074), (a1-a0,b1-b0,.014), rot=R, bevel=0)
    for m, a0, a1, b0, b1 in (('hull2',-.36,-.33,-.28,.28),('hull2',.33,.36,-.28,.28),('hull2',-.36,.36,-.28,-.25),('hull2',-.36,-.10,.25,.28),('hull2',.10,.36,.25,.28),('gild',-.15,.15,-.21,-.06),('copper',-.15,.15,-.05,.08),('copper',-.17,.17,.09,.13),('gild',.20,.28,.13,.21),('gild',-.28,-.20,.13,.21)): ink(m, a0, a1, b0, b1)

# ---- 1. "great stones, costly stones, and hewed stones, to lay the foundation of the house" (1 Kings 5:17)
@model
def temple1(M):
    M.fine = 3.; M.floor = .42; M.grime = .7; rng = random.Random(11); nx, ny = NICHE; t = .8; o = EDGE-t/2
    def edge(a, b):   # two rows: the lower goes down into the rock
        course(M, ('concrete2','concrete2','stone'), a, b, t+.06, -1.6, -.20, 2.6, rng, .08, .05); course(M, ('stone','marble','stone'), a, b, t, -.24, COURT, 2.1, rng, .07, .04)
    for s in (-1,1):
        edge((s*EDGE,o), (s*nx,o)); edge((s*o,o-t/2), (s*o,GATE)); edge((s*o,-GATE), (s*o,-o+t/2)); edge((s*(nx+t/2),o-t/2), (s*(nx+t/2),ny-t)); edge((s*nx,ny-t/2), (s*STAIR[0],ny-t/2))
        for y in (-1,1): blk(M, 'stone', *sorted((s*(IN-.62),s*(IN+.05))), *sorted((y*GATE,y*(GATE+.9))), -1.5, COURT, .05)
        for k in range(3): x = 14.50+.42*k; z = COURT-RISE*(k+1); blk(M, ('marble','concrete2')[k % 2], *sorted((s*x, s*(x+.46))), -GATE, GATE, -1.6+.02*k, z, .03)   # down to the ground through the wall
    edge((-o+t/2,-o), (o-t/2,-o))
    for k in range(3): y = ny+TREAD*k; blk(M, ('marble','concrete2')[k % 2], -STAIR[0], STAIR[0], y-.06, y+TREAD, -1.6+.02*k, COURT-RISE*(k+1), .035)
    # the court
    X, (y0, y1) = POD[0], POD[1:]; f = ny-t; w = IN+.03
    for s in (-1,1):
        for a, b, x0, x1 in ((GATE,f,X,w),(-GATE,GATE,X,14.52),(-w,-GATE,X,w),(f,w,nx+t,w)): paving(M, *sorted((s*x0, s*x1)), a, b, COURT, seed=int(a*3+s*7+50))
        paving(M, *sorted((s*2.4, s*X)), y1+1.2, f, COURT, seed=9+s); paving(M, *sorted((s*5.45, s*X)), y1, y1+1.2, COURT, seed=12+s)
    blk(M, 'concrete2', -14.45, 14.45, -15.0, f-.02, -.5, COURT-.06, 0); paving(M, -X, X, -w, y0, COURT, seed=4); paving(M, -2.4, 2.4, y1+1.2, f+.02, COURT, .96, ('marble','concrete2'), 5); blk(M, 'marble', -STAIR[0], STAIR[0], f, ny, -1.5, COURT, .035)
    [blk(M, 'gild', *sorted((s*2.32,s*2.46)), y1+1.24, f-.02, .8, COURT+.012, .01) for s in (-1,1)]
    # the raised floor of the house
    for a, b in (((-X+.4,y0+.4),(-X+.4,y1)),((X-.4,y0+.4),(X-.4,y1)),((-X,y0+.4),(X,y0+.4)),((-X+.8,y1-.4),(-4.6,y1-.4)),((4.6,y1-.4),(X-.8,y1-.4))): course(M, ('stone','marble','concrete2','stone'), a, b, .74, COURT-.1, HOUSE-.16, 1.7, rng, .06, .03)
    for a in ((-X-.03,-X+.75,y0-.03,y1+.03),(X-.75,X+.03,y0-.03,y1+.03),(-X+.75,X-.75,y0-.03,y0+.75),(-X+.75,X-.75,y1-.75,y1+.03)): blk(M, 'marble', *a, HOUSE-.17, HOUSE, .045)
    paving(M, -X+.75, X-.75, y0+.75, y1-.75, HOUSE, 1.05, ('marble','stone'), 6)
    blk(M, 'marble', -4.65, 4.65, y1-.80, y1-.03, COURT-.1, HOUSE-.05, 0)
    for k in range(3): y = y1+.40*k; blk(M, ('concrete2','marble')[k % 2], -4.6, 4.6, y-.06, y+.40, COURT-.1, HOUSE-RISE*(k+1), .035)
    for s in (-1,1): blk(M, 'marble', *sorted((s*4.6,s*5.5)), y1-.02, y1+1.25, COURT-.1, HOUSE, .06); blk(M, 'stone', *sorted((s*4.68,s*5.42)), y1+.10, y1+1.17, HOUSE-.05, HOUSE+.34, .05); ring_(M, 'gild', (s*5.05,y1+.63,HOUSE+.36), (0,0,1), .30, .05, 16, 5)

# ---- 2. "And the great court round about was with three rows of hewed stones, and a row of cedar beams" (1 Kings 7:12)
TOP = 3.95   # of the great wall
def tower(M, x, y, w, h, seed, arches=True):
    """A stout square tower on the wall."""
    rng = random.Random(seed); a = w/2; X = (x-a, x+a, y-a, y+a); blk(M, 'concrete2', *X, COURT-.02, COURT+.55, .07); core = (x-a+.08, x+a-.08, y-a+.08, y+a-.08); blk(M, 'marble', *core, COURT+.4, h, .03)
    zs = [COURT+.55+(h-.9-COURT-.55)*k/5 for k in range(6)]
    for i, (z0, z1) in enumerate(zip(zs, zs[1:])):   # corner stones, long and short by turns
        for sx in (-1,1):
            for sy in (-1,1): l, s = (.95,.55) if i % 2 else (.55,.95); blk(M, 'stone' if i % 2 else 'marble', *sorted((x+sx*a,x+sx*(a-l))), *sorted((y+sy*a,y+sy*(a-s))), z0, z1, .05)
    blk(M, 'leather', *X, h-.92, h-.62, .04); ledge(M, 'marble', *X, h-.62, h-.20, .0, .05); blk(M, 'gild', x-a-.03, x+a+.03, y-a-.03, y+a+.03, h-.24, h-.10, .03); blk(M, 'marble', *X, h-.12, h, .04)
    for d in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0)):
        at = face(Vector((x,y,0))+Vector(d)*(a-.08), d); window(M, at, 0, h-2.75, h-1.15, .46, 0, 'stone')
    merlons(M, 'marble', *X, h-.02, .58, .60, .34, .48)
def run(M, a, b, seed, top=True):
    """The great wall from a to b: three rows of stone, one of cedar, a coping."""
    rng = random.Random(seed); t = EDGE-IN; course(M, ('concrete2','concrete2','stone'), a, b, t, COURT-.02, COURT+.85, 1.9, rng, .06); course(M, ('marble','marble','stone'), a, b, t-.06, COURT+.85, COURT+1.70, 2.1, rng, .06); course(M, ('marble','stone'), a, b, t-.06, COURT+1.70, COURT+2.50, 1.7, rng, .06)
    course(M, 'leather', a, b, t-.02, COURT+2.50, COURT+2.80, 4.2, rng, .04); d = (Vector(b)-Vector(a)).normalized()
    for i in range(int((Vector(b)-Vector(a)).length/1.05)):   # ends of the beams that lie across the wall
        p = Vector(a)+d*(.5+1.05*i); q = Vector((abs(d.x)*.11+abs(d.y)*(t/2+.03), abs(d.y)*.11+abs(d.x)*(t/2+.03))); blk(M, 'tawny', p.x-q.x, p.x+q.x, p.y-q.y, p.y+q.y, COURT+2.55, COURT+2.77, .02)
    course(M, 'marble', a, b, t, COURT+2.80, TOP, 2.4, rng, .05)
    if top: x0, x1 = sorted((a[0], b[0])); y0, y1 = sorted((a[1], b[1])); h = t/2; merlons(M, 'marble', x0 if x1 > x0 else x0-h, x1 if x1 > x0 else x1+h, y0-h if x1 > x0 else y0, y1+h if x1 > x0 else y1, TOP-.02, .60, .58, .34, .52, 'n' if x1 > x0 else 'w')
COL = 12.1   # the row of columns
@model
def temple2(M):
    M.fine = 3.4; M.floor = .42; M.grime = .7; o = (EDGE+IN)/2; nx, ny = NICHE; T = 3.0; tx = EDGE-T
    for i, (x, y) in enumerate(((-1,1),(1,1),(1,-1),(-1,-1))): tower(M, x*(EDGE-T/2), y*(EDGE-T/2), T, 7.3, i)
    for s in (-1,1):
        w = 2.2; tower(M, s*(nx+w/2), EDGE-w/2, w, 5.9, 7+s); run(M, (s*(nx+w),o), (s*tx,o), 20+s); y = ny-.4
        # the front gate: two piers with fire on them, a short wall to the tower beside them
        run(M, (s*5.6,y), (s*nx,y), 30+s, False); blk(M, 'concrete2', *sorted((s*4.1,s*5.7)), 12.5, 13.7, COURT-.02, COURT+.6, .06); blk(M, 'marble', *sorted((s*4.22,s*5.58)), 12.62, 13.58, COURT+.5, 5.2, .05)
        for d, h in (((0,1,0),.48),((0,-1,0),.48)): at = face((s*4.9,13.1+d[1]*h,0), d); panel(M, 'concrete2', at, -.46, .46, 1.75, 4.45, .05); palm(M, at, 0, 1.9, 4.3, .05, w=.60)
        for z, q in ((4.62,.02),(5.2,.12)): blk(M, 'gild', *sorted((s*(4.22-q),s*(5.58+q))), 12.62-q, 13.58+q, z, z+.14, .03)
        blk(M, 'marble', *sorted((s*4.05,s*5.75)), 12.45, 13.75, 5.34, 5.62, .06); bowl(M, s*4.9, 13.1, 5.6, .46)
        # sides: wall, gate, cloister
        for e in (-1,1): run(M, (s*o,e*(GATE+.9)), (s*o,e*tx), 40+s+3*e, False); blk(M, 'marble', *sorted((s*(IN-.06),s*(EDGE+.02))), *sorted((e*GATE,e*(GATE+.95))), COURT-.02, 4.6, .06); blk(M, 'gild', *sorted((s*(IN-.08),s*(EDGE+.04))), *sorted((e*(GATE-.02),e*(GATE+.97))), 3.72, 3.86, .03)
        blk(M, 'leather', *sorted((s*(IN+.04),s*(EDGE-.06))), -GATE-.2, GATE+.2, 3.98, 4.42, .04); blk(M, 'gild', *sorted((s*(IN+.02),s*(EDGE-.03))), -GATE-.2, GATE+.2, 4.40, 4.54, .03); M.poly('marble', [(-GATE-1.0,0),(GATE+1.0,0),(0,1.25)], .62, (s*o-.31,0,4.54), (90,0,90), .05); at = face((s*(o+.31),0,0), (s,0,0)); rosette(M, at, 0, 5.02, .36, .0)
        ys = [2.55+1.95*k for k in range(6)]; ys = [-y for y in ys[::-1]]+ys; copies(M, lambda: pillar(M, 2.72), [(s*COL,y,COURT) for y in ys]); e = 12.88
        blk(M, 'leather', *sorted((s*(COL-.20),s*(COL+.20))), -e, e, 3.62, 3.92, .03); blk(M, 'gild', *sorted((s*(COL-.23),s*(COL-.15))), -e, e, 3.90, 4.02, .02)
        for y in ys+[0]: beam(M, 'tawny', [(s*(COL-.35),y,4.03),(s*(IN+.05),y,4.03)], .16, .20)
        blk(M, 'leather', *sorted((s*(IN+.02),s*(IN+.42))), -e, e, TOP-.04, 4.22, .03)
        ridge, za, zb = 13.62, 4.10, 5.05   # cedar roof, laid in laps
        for k in range(4):
            u0, u1 = k/4, (k+1.15)/4
            for a in (COL-.55, IN+.12): f = lambda u, h: Vector((s*(a+(ridge-a)*u), 0, za+(zb-za)*u+h)); q0, q1 = f(u0, .13), f(min(u1, 1), .05); r0, r1 = f(u0, .0), f(min(u1, 1), -.06); n = 5; g = (r1, r0, q0, q1); beam_(M, ('house','copper','house','sail')[k], g, -e, e, n)
        M.tube('gild', [(s*ridge,-e,zb+.10),(s*ridge,0,zb+.10),(s*ridge,e,zb+.10)], .11, 6)
    run(M, (-tx,-o), (tx,-o), 60)
def beam_(M, m, g, y0, y1, n):
    """A board with the section g (four points), cut into n lengths along y."""
    bm = bmesh.new(); S = [[bm.verts.new((p.x, y0+(y1-y0)*i/n, p.z)) for p in g] for i in range(n+1)]
    for a, b in zip(S, S[1:]): [bm.faces.new((a[k], a[(k+1)%4], b[(k+1)%4], b[k])) for k in range(4)]
    bm.faces.new(S[0]); bm.faces.new(S[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)

# ---- 3. "And he made a molten sea" (1 Kings 7:23)
def ox(M):
    """Round and patient. Looks along +Y, 1.3 m high at the back."""
    import sculpt as S; from eden import pad_
    body = lambda P: S.smin(S.smin(S.smin(S.ball(P, (0,-.42,.80), (.33,.46,.34)), S.ball(P, (0,.10,.84), (.36,.42,.40)), .16), S.rod(P, (0,.25,.98), (0,.62,1.10), .26, .20), .16), S.smin(S.ball(P, (0,.80,1.10), (.205,.24,.20)), S.ball(P, (0,1.02,1.00), (.155,.15,.13)), .10), .08)
    legs = lambda P: S.np.minimum.reduce([S.rod(P, (x,y,.70), (x,y+.02,.02), .155, .105) for x in (-.20,.20) for y in (.18,-.58)]); S.carve(M, 'copper', lambda P: S.smax(S.smin(body(P), legs(P), .10), -P[2], .01), (-.5,-1.,-.03), (.5,1.3,1.5), .038, 620)
    for s in (-1,1):
        M.tube('gild', [(s*.10,.76,1.26),(s*.24,.78,1.33),(s*.31,.84,1.46),(s*.27,.90,1.60)], .055, 6, .015); pad_(M, 'copper', (s*.17,.72,1.20), (s,-.15,-.12), (0,1,.3), .26, .15, .05, .4, 0, .5, 6, 6); M.ball('pit', (s*.165,.945,1.13), .034, seg=6); M.ball('gild', (s*.20,.18,.06), .12, (1,1,.6), 6)
def sea(M):
    x = y = z = 0; seg = 36
    M.lathe('marble', (x,y,z-.05), [(3.05,0),(3.05,.13),(2.95,.17),(.02,.17)], 40); Z = z+.12; R = 2.12
    copies(M, lambda: ox(M), [(x+cos(a)*1.72+cos(b)*k*.66, y+sin(a)*1.72+sin(b)*k*.66, Z, q*90-90, 1) for q in range(4) for k in (-1,0,1) for a in [q*pi/2] for b in [a+pi/2]])
    M.lathe('gild', (x,y,Z), [(1.0,0),(.9,.10),(.62,.35),(.66,.9),(1.1,1.22)], 20); b = Z+1.22
    M.lathe('copper', (x,y,b), [(.02,0),(1.15,.02),(1.62,.16),(1.92,.46),(2.06,.86),(2.09,1.20),(2.20,1.46),(2.46,1.66),(2.50,1.72),(2.42,1.76),(2.16,1.60),(1.98,1.34),(.02,1.30)], seg)   # its brim like the flowers of lilies
    M.lathe('water', (x,y,b), [(2.07,1.44),(1.0,1.45),(.02,1.45)], seg); ring_(M, 'gild', (x,y,b+1.71), (0,0,1), 2.47, .055, seg, 5); [ring_(M, 'gild', (x,y,b+h), (0,0,1), r, .05, seg, 5) for h, r in ((.90,2.09),(1.16,2.11))]
    for k in range(24): a = k*tau/24; [M.ball('gild', (x+cos(a+q)*2.10, y+sin(a+q)*2.10, b+h), .085, seg=6) for q, h in ((0,1.03),)]   # two rows of knops
    for k in range(24): a = k*tau/24; M.tube('gild', [(x+cos(a)*r_, y+sin(a)*r_, b+h) for r_, h in ((1.20,.02),(1.64,.15),(1.94,.45),(2.07,.80))], .062, 5)   # ribs, like the calyx under a flower
    for k in range(12): a = (k+.5)*tau/12; o = Vector((cos(a), sin(a), 0)); petal(M, 'copper', Vector((x,y,b+1.70))+o*2.40, o*.8+Vector((0,0,.75)), Vector((0,0,1))-o, .62, 1.02, .12, .75, .25, 4, 2, .04)
def altar(M):
    """Four steps in, horns on its corners, a ramp from the front."""
    x = y = z = 0; w = 1.95; blk(M, 'concrete2', x-w-.25, x+w+.25, y-w-.25, y+w+.25, z-.05, z+.24, .06); blk(M, 'copper', x-w, x+w, y-w, y+w, z+.2, z+1.12, .05); blk(M, 'gild', x-w-.06, x+w+.06, y-w-.06, y+w+.06, z+1.08, z+1.24, .04); q = 1.62; blk(M, 'copper', x-q, x+q, y-q, y+q, z+1.2, z+1.96, .05); blk(M, 'gild', x-q-.08, x+q+.08, y-q-.08, y+q+.08, z+1.92, z+2.12, .05)
    for i, d in enumerate(((1,0,0),(-1,0,0),(0,-1,0))):
        at = face(Vector((x,y,0))+Vector(d)*w, d); [panel(M, 'gild', at, u-.42, u+.42, z+.36, z+.98, .05) for u in (-1.35,-.45,.45,1.35)]; [rosette(M, at, u, z+.67, .24, .05, 'copper') for u in (-1.35,-.45,.45,1.35)]
    for sx in (-1,1):
        for sy in (-1,1): M.tube('gild', [(x+sx*1.45,y+sy*1.45,z+2.05),(x+sx*1.50,y+sy*1.50,z+2.40),(x+sx*1.68,y+sy*1.68,z+2.68)], .17, 7, .03)
    for k in range(5): M.tube('leather', [(x-.95,y-.72+.36*k,z+2.22),(x+.95,y-.72+.36*k,z+2.22)], .12, 7)
    for k in range(4): M.tube('leather', [(x-.72+.48*k,y-.95,z+2.42),(x-.72+.48*k,y+.95,z+2.42)], .11, 7)
    fire(M, (x,y,z+2.48), .72, 1.9, 9); r0, r1 = y+w+2.4, y+w
    M.poly('marble', [(r1-.05,0),(r0,0),(r0,.04),(r1,1.24),(r1-.36,1.24),(r1-.36,0)][::-1], 1.9, (x-.95,0,z), (90,0,90), 0); [M.poly('gild', [(r1-.02,1.10),(r0,-.06),(r0+.0,.14),(r1-.02,1.40)], .14, (x+s*1.02-.07,0,z), (90,0,90), .02) for s in (-1,1)]
@model
def temple3(M):
    """The sea on its oxen to the right of the gate, the altar of brass to the left."""
    M.fine = 2.; M.floor = .42; M.grime = .6; copies(M, lambda: sea(M), [(*SEA,COURT,0,.82)]); copies(M, lambda: altar(M), [(*ALTAR,COURT,0,.85)])

# ---- 4. "And he set up the pillars in the porch of the temple" (1 Kings 7:21)
def storey(M, X, Y, z0, z1, n, side, seed, panel_='lilac', palms=True, front=None, bands=('gild','marble'), solid=True, proud=.24):
    """One floor of the porch: a block with strips of marble, coral fields between them, and a cornice. X half its width, Y its back and front. n, side: fields on the front and on a side."""
    if solid: blk(M, 'marble', -X+proud, X-proud, Y[0]+proud, Y[1]-proud, z0, z1, 0)
    c = (Y[0]+Y[1])/2; d_ = (Y[1]-Y[0])/2; hi = z1-.95
    for d, half, depth, k in (((0,1,0),X,d_,n),((0,-1,0),X,d_,n),((1,0,0),d_,X,side),((-1,0,0),d_,X,side)):
        at = face(Vector((0,c,0))+Vector(d)*(depth-proud), d); w = .62; p = 2*half/k
        for i in range(k+1):
            u = -half+p*i; a, b = max(-half, u-w/2) if i else -half, min(half, u+w/2) if i < k else half
            if front and d[1] and a < front and b > -front: continue
            if i in (0, k): a, b = (-half, -half+w) if i == 0 else (half-w, half)
            panel(M, 'marble', at, a, b, z0, hi, proud, 0, .05); panel(M, 'gild', at, a-.03, b+.03, hi-.42, hi-.24, proud+.05, 0, .03); panel(M, 'stone', at, a-.04, b+.04, z0, z0+.42, proud+.05, 0, .04)
        for i in range(k):
            u = -half+p*(i+.5); g = p/2-w/2+(.0 if 0 < i < k-1 else -.05)
            if front and d[1] and abs(u) < front: continue
            panel(M, panel_, at, u-g+.04, u+g-.04, z0+.3, hi-.1, .05, 0, .02)
            if palms and hi-z0 > 3: palm(M, at, u, z0+.75, min(hi-.7, z0+.75+p*2.4), .05, w=min(.95, p*.42))
    ledge(M, bands[1], -X, X, *Y, hi, hi+.30, .06); ledge(M, bands[0], -X, X, *Y, hi+.28, hi+.44, .12); ledge(M, bands[1], -X, X, *Y, hi+.42, z1, .24, .06)
    for d, half, depth in (((0,1,0),X,d_),((0,-1,0),X,d_),((1,0,0),d_,X),((-1,0,0),d_,X)):   # a chain of pomegranates under the cornice
        at = face(Vector((0,c,0))+Vector(d)*(depth+.06), d); q = max(2, round(half*2/.72)); [M.ball('gild', at(-half+.2+(2*half-.4)*i/(q-1), hi+.13, .04), .095, seg=6) for i in range(q)]
@model
def temple4(M):
    M.fine = 3.; M.floor = .42; M.grime = .7; X, a, b = PORCH; c = (a+b)/2; P = 2.0; H = HOUSE+6.0; z1 = 11.4
    # first floor, with the way through: 4 m wide, 6 m high
    for s in (-1,1): blk(M, 'marble', *sorted((s*P,s*(X-.24))), a+.24, b-.24, HOUSE-.02, H+.6, 0); blk(M, 'concrete2', *sorted((s*(P+.35),s*(X+.12))), a, b+.12, HOUSE-.02, HOUSE+.75, .07)
    blk(M, 'marble', -X+.24, X-.24, a+.24, b-.24, H, z1, 0); storey(M, X, (a, b), HOUSE+.7, z1, 5, 2, 1, front=2.6, solid=False)
    for d in (1,-1):   # five beams over the door, each longer than the one below it
        at = face((0, b-.24 if d > 0 else a+.24, 0), (0,d,0))
        for k in range(5): panel(M, ('gild','leather','marble','leather','gild')[k], at, -2.15-.13*k, 2.15+.13*k, H+.28*k, H+.28*(k+1)+.01, .34+.05*k, 0, .03)
        for s in (-1,1): panel(M, 'gild', at, *sorted((s*P,s*(P+.30))), HOUSE, H, .40, 0, .04); panel(M, 'marble', at, *sorted((s*(P+.30),s*(P+.62))), HOUSE, H, .28, 0, .04)
    rosette(M, face((0,b-.24,0),(0,1,0)), 0, 9.78, .46, .02); [rosette(M, face((0,b-.24,0),(0,1,0)), s*1.3, 9.78, .34, .02) for s in (-1,1)]
    for s in (-1,1):   # inside the way: cedar, and palms of gold
        at = face((s*P,c,0), (-s,0,0)); panel(M, 'leather', at, -1.95, 1.95, HOUSE, HOUSE+4.7, .06); [palm(M, at, u, HOUSE+.5, HOUSE+4.3, .06, w=.78) for u in (-1.05,1.05)]; panel(M, 'gild', at, -1.98, 1.98, HOUSE+4.7, HOUSE+4.95, .12); panel(M, 'gild', at, -1.98, 1.98, HOUSE, HOUSE+.22, .10)
    # the upper floors step back
    storey(M, 4.7, (a+.35, b-.45), z1-.02, 17.0, 3, 1, 2, palms=False); storey(M, 3.35, (a+.75, b-.95), 16.98, 21.6, 1, 1, 3, 'marble', palms=False)
    for d, y in ((1,b-.45-.24),(-1,a+.35+.24)): at = face((0,y,0), (0,d,0)); [window(M, at, u, 12.35, 15.5, .95, .05, 'gild') for u in (-3.13,0,3.13)]
    for s in (-1,1): at = face((s*(4.7-.24),c-.05,0), (s,0,0)); window(M, at, 0, 12.35, 15.5, .95, .05, 'gild'); at = face((s*(3.35-.24),c-.1,0), (s,0,0)); window(M, at, 0, 17.8, 20.2, .80, .05, 'gild')
    for d, y in ((1,b-.95-.24),(-1,a+.75+.24)): at = face((0,y,0), (0,d,0)); [window(M, at, u, 17.8, 20.2, .72, .05, 'gild') for u in (-1.75,0,1.75)]; [panel(M, 'marble', at, u-.16, u+.16, 17.0, 20.6, .16) for u in (-.88,.88)]
    for s in (-1,1):   # corners of the set-backs carry small towers
        for y, z, x, k in ((b-.55,z1,X-.62,.62),(a+.55,z1,X-.62,.62)): blk(M, 'marble', *sorted((s*(x-.42),s*(x+.42))), y-.42, y+.42, z-.02, z+1.5, .05); blk(M, 'gild', *sorted((s*(x-.48),s*(x+.48))), y-.48, y+.48, z+1.46, z+1.62, .03); M.lathe('marble', (s*x,y,z+1.6), [(.42,0),(.34,.35),(.10,1.05),(.02,1.1)], 8)
    [bowl(M, s*5.05, POD[2]+.63, HOUSE+.34, .40) for s in (-1,1)]
    # Jachin and Boaz: nets of checker work, wreaths of chain work, two rows of pomegranates, and lily work on top
    def jb():
        M.box('marble', (0,0,0), (1.28,1.28,.34), bevel=.05); M.lathe('gild', (0,0,.32), [(.60,0),(.62,.10),(.52,.22),(.56,.30),(.48,.40)], 20); M.lathe('copper', (0,0,.70), [(.47,0),(.46,.4),(.41,5.55)], 24, lobes=12, depth=.045); M.lathe('gild', (0,0,6.18), [(.42,0),(.52,.05),(.52,.16),(.42,.22)], 20); M.lathe('copper', (0,0,6.36), [(.42,0),(.60,.18),(.74,.50),(.72,.90),(.56,1.16),(.50,1.24)], 20)
        g = lambda t: (.44+.33*sin(min(1, t*1.05)*pi*.62), 6.42+1.10*t)
        for k in range(8):
            for q in (-1,1): M.tube('gild', [(cos(k*tau/8+q*t*1.35)*(g(t)[0]+.02), sin(k*tau/8+q*t*1.35)*(g(t)[0]+.02), g(t)[1]) for t in (0,.25,.5,.75,1)], .040, 4)
        for h, r, o in ((6.30,.60,0),(7.62,.60,.5)):
            for k in range(12): t = (k+o)*tau/12; M.ball('sail', (cos(t)*r,sin(t)*r,h), .100, seg=7)
        M.lathe('gild', (0,0,7.56), [(.50,0),(.56,.05),(.52,.14),(.34,.20),(.30,.34),(.02,.34)], 18)
        for k in range(8): t = k*tau/8; o = Vector((cos(t), sin(t), 0)); petal(M, 'gild' if k % 2 else 'white', o*.24+Vector((0,0,7.72)), o*.55+Vector((0,0,1)), Vector((0,0,.8))-o, 1.42, .72, .22, .85, .30, 6, 4, .04)
        M.ball('sail', (0,0,8.35), .30, (1,1,1.2), 10); M.lathe('gild', (0,0,8.62), [(.16,0),(.20,.10),(.12,.20),(.01,.40)], 8)
    copies(M, jb, [(s*PILLAR[0],PILLAR[1],HOUSE) for s in (-1,1)])

# ---- 5. "And the greater house he cieled with fir tree, which he overlaid with fine gold, and set thereon palm trees and chains" (2 Chronicles 3:5)
def chambers(M, s, y0, y1, seed):
    """Three floors of rooms against the wall, each a little narrower than the one below it (1 Kings 6:5)."""
    rng = random.Random(seed); n = max(2, round((y1-y0)/1.5)); w = HALL[1]-.05
    for k, (x, z0, z1) in enumerate(((7.0,HOUSE-.02,3.9),(6.72,3.9,6.0),(6.44,6.0,8.0))):
        blk(M, 'marble' if k % 2 else 'stone', *sorted((s*w,s*(x-.10))), y0, y1, z0, z1-.2, 0); at = face((s*(x-.10),(y0+y1)/2,0), (s,0,0)); h = (y1-y0)/2; p = 2*h/n
        for i in range(n+1): u = -h+p*i; panel(M, 'marble', at, max(-h, u-.17), min(h, u+.17), z0, z1-.2, .10, 0, .03)
        for i in range(n): window(M, at, -h+p*(i+.5), z0+.62, z1-.52, .44, 0, 'gild' if k == 2 else 'concrete2', 'panegold')
        blk(M, 'leather', *sorted((s*w,s*(x+.08))), y0, y1, z1-.30, z1-.12, .03); blk(M, 'marble', *sorted((s*w,s*(x+.03))), y0, y1, z1-.14, z1, .03)
    g = [Vector((s*q, 0, z)) for q, z in ((HALL[1]-.02,8.0),(6.62,8.0),(6.62,8.12),(HALL[1]-.02,8.75))]; beam_(M, 'house', g, y0, y1, 3); M.tube('gild', [(s*6.62,y0,8.08),(s*6.62,y1,8.08)], .075, 6)
def menorah(M):
    """Seven lamps on six branches, 1.9 m high."""
    M.lathe('gild', (0,0,0), [(.30,0),(.30,.06),(.20,.12),(.07,.24),(.05,.45),(.045,1.72)], 8)
    for i, r in enumerate((.20,.40,.60)):
        c = 1.72-r*1.05-.10; [M.tube('gild', [(s*r*sin(t*pi/2), 0, c+(1.72-c)*(1-cos(t*pi/2))) for t in (0,.25,.5,.75,1)], .042, 4) for s in (-1,1)]; M.ball('gild', (0,0,c), .075, seg=6)
    for k in range(-3,4): M.lathe('gild', (k*.20,0,1.68), [(.03,0),(.085,.08),(.085,.12),(.01,.10)], 6); M.lathe('halo', (k*.20,0,1.80), [(.02,0),(.052,.08),(.035,.16),(.005,.28)], 5)
@model
def temple5(M):
    M.fine = 3.; M.floor = .42; M.grime = .6; i, o, y0, T = HALL; y1 = PORCH[1]; L = (y1-y0)/2; c = (y0+y1)/2; F = HOUSE
    for s in (-1,1):
        blk(M, 'marble', *sorted((s*i,s*o)), y0-.6, y1+.02, F-.02, T, 0); chambers(M, s, y0, y1-.02, 5+s)
        at = face((s*o,c,0), (s,0,0)); n = 5; p = 2*L/n
        for k in range(n+1): u = -L+p*k; panel(M, 'marble', at, max(-L, u-.26), min(L, u+.26), 8.3, T-.5, .20, 0, .05); panel(M, 'gild', at, max(-L, u-.30), min(L, u+.30), T-1.02, T-.86, .24, 0, .03)
        for k in range(n): u = -L+p*(k+.5); panel(M, 'concrete2', at, u-.54, u+.54, 8.4, T-.6, .05); window(M, at, u, 9.45, T-1.15, .52, .05, 'gild')
        blk(M, 'gild', *sorted((s*i,s*(o+.30))), y0-.6, y1, T-.52, T-.36, .03); blk(M, 'marble', *sorted((s*(i-.02),s*(o+.42))), y0-.6, y1, T-.38, T, .05)
        # inside: cedar below with palms and open flowers, gold above, light through narrow windows
        at = face((s*i,c,0), (-s,0,0)); panel(M, 'gild', at, -L, L, F+5.3, T-.5, .05); panel(M, 'leather', at, -L, L, F+.3, F+5.0, .06); panel(M, 'gild', at, -L, L, F, F+.32, .14); panel(M, 'gild', at, -L, L, F+4.95, F+5.35, .16); panel(M, 'gild', at, -L, L, T-1.0, T-.70, .14)
        for k in range(n): u = -L+p*(k+.5); palm(M, at, u, F+.75, F+4.5, .06, w=.72); window(M, at, u, 8.7, T-1.35, .52, .05, 'gild')
        for k in range(n+1): u = -L+p*k; panel(M, 'tawny', at, max(-L, u-.13), min(L, u+.13), F+.3, F+5.0, .13); 0 < k < n and rosette(M, at, u, F+6.05, .30, .05)
    # the wall towards the inner house, with a tall opening
    W = 1.8; h = F+5.0
    for s in (-1,1): blk(M, 'marble', *sorted((s*W,s*(i+.02))), y0-.6, y0, F-.02, h, 0); at = face((s*(W+i)/2,y0,0), (0,1,0)); g = (i-W)/2; panel(M, 'leather', at, -g, g, F+.3, F+5.0, .06); panel(M, 'gild', at, -g, g, F, F+.32, .14); palm(M, at, 0, F+.75, F+4.5, .06, w=.95)
    blk(M, 'marble', -i-.02, i+.02, y0-.6, y0, h-.02, T, 0); at = face((0,y0,0), (0,1,0)); panel(M, 'gild', at, -i, i, h-.05, h+.35, .18); panel(M, 'gild', at, -i, i, h+.35, T-.5, .05); panel(M, 'gild', at, -i, i, T-1.0, T-.70, .14); blk(M, 'gild', -i, i, y0-.62, y0+.06, T-.52, T-.36, .03); blk(M, 'marble', -i, i, y0-.62, y0+.08, T-.38, T, .05)
    [rosette(M, at, u, h+1.7, r, .05) for u, r in ((0,.85),(-2.3,.55),(2.3,.55))]
    [panel(M, 'gild', at, *sorted((s*(W-.02),s*(W+.26))), F, h, .16) for s in (-1,1)]
    # the floor: cedar boards, a way of gold down the middle
    blk(M, 'gild', -1.25, 1.25, y0-.58, y1+.2, F-.02, F+.035, .01); [blk(M, 'gild', *sorted((s*1.16,s*1.27)), y0-.58, y1+.2, F-.02, F+.045, .01) for s in (-1,1)]; [plates(M, m, Quad((s*1.27 if s > 0 else -i,y0,F-.01),(i if s > 0 else -1.27,y0,F-.01),(i if s > 0 else -1.27,y1,F-.01),(s*1.27 if s > 0 else -i,y1,F-.01)), [k/5 for k in range(6)], [0,.5,1], .02, 0, .045, .01, skip=lambda a, b, q=q: a % 2 != q, out=Vector((0,0,1))) for s in (-1,1) for q, m in enumerate(('tawny','fawn'))]
    copies(M, lambda: menorah(M), [(s*3.85,y,F+.03,90,1) for s in (-1,1) for y in (.05,-1.25,-2.55,-3.85,-5.15)])
    x, y = 3.1, -6.25   # the table, twelve loaves on it
    blk(M, 'gild', x-.85, x+.85, y-.42, y+.42, F+.86, F+.98, .03); [blk(M, 'gild', *sorted((x+a*.80,x+a*.64)), *sorted((y+b*.38,y+b*.24)), F, F+.9, .02) for a in (-1,1) for b in (-1,1)]; beam(M, 'gild', [(x-.7,y,F+.32),(x+.7,y,F+.32)], .10, .08)
    [M.ball('tawny', (x+a*.40,y+b*.02,F+1.02+.085*k), .17, (1.05,1.35,.42), 8) for a in (-1,1) for b in (0,) for k in range(6)]; M.lathe('gild', (x,y,F+.97), [(.07,0),(.09,.05),(.05,.12),(.13,.22),(.12,.24),(.01,.20)], 8)
    x = -3.1; blk(M, 'gild', x-.42, x+.42, y-.42, y+.42, F, F+.14, .03); blk(M, 'gild', x-.32, x+.32, y-.32, y+.32, F+.12, F+1.12, .03); blk(M, 'gild', x-.42, x+.42, y-.42, y+.42, F+1.08, F+1.22, .03); [M.tube('gild', [(x+a*.34,y+b*.34,F+1.2),(x+a*.40,y+b*.40,F+1.42)], .065, 5, .02) for a in (-1,1) for b in (-1,1)]; fire(M, (x,y,F+1.22), .20, .42, 3)   # the altar of incense

# ---- 6. "And within the oracle he made two cherubims of olive tree, each ten cubits high" (1 Kings 6:23)
def cherub(M):
    """Stands 4.7 m high and looks along +Y. Its wings reach 1.9 m to either side."""
    M.lathe('gild', (0,0,0), [(.62,0),(.62,.12),(.50,.20),(.02,.20)], 16); M.lathe('panegold', (0,0,.18), [(.46,0),(.44,.25),(.33,1.3),(.30,1.95),(.36,2.45),(.40,2.85),(.30,3.12),(.14,3.24),(.12,3.36)], 24, lobes=12, depth=.07)
    M.ball('panegold', (0,.02,3.72), .27, (.88,.95,1.12), 14); M.ball('gild', (0,-.055,3.765), .295, (.95,.98,1.10), 14); ring_(M, 'halo', (0,-.10,3.74), (0,1,-.12), .47, .035, 24, 5); M.lathe('gild', (0,0,.18+2.42), [(.36,0),(.40,.04),(.40,.12),(.37,.16)], 14)
    for s in (-1,1): M.ball('holy', (s*.095,.255,3.72), .040, (1.25,.5,.75), 8); M.tube('gild', [(s*.36,.02,2.95),(s*.44,.22,2.45),(s*.10,.42,2.55)], .105, 7, .070)   # hands together
    for s in (-1,1): pinion(M, Vector((s*.22,-.14,3.02)), s, 13, 1.78, 1.75, .02, (('panegold',1.0,9,.0),('gild',.66,7,.10),('panegold',.38,6,.20)), 0)
    for s in (-1,1): pinion(M, Vector((s*.16,-.18,2.85)), s, -62, .95, 1.35, .02, (('gild',1.0,5,.0),('panegold',.6,4,.10)), 0)
@model
def temple6(M):
    M.fine = 3.; M.floor = .46; M.grime = .55; i, o, yf, yb, ye, T = INNER; F = HOUSE; C = (yf+ye)/2; L = (yf-ye)/2
    for s in (-1,1):
        blk(M, 'marble', *sorted((s*i,s*o)), ye, yf, F-.02, T, 0); chambers(M, s, ye+.02, yf+.58, 15+s)
        at = face((s*o,C,0), (s,0,0)); n = 4; p = 2*L/n
        for k in range(n+1): u = -L+p*k; panel(M, 'marble', at, max(-L, u-.26), min(L, u+.26), 8.3, T-.5, .20, 0, .05)
        for k in range(n): panel(M, 'concrete2', at, -L+p*(k+.5)-.52, -L+p*(k+.5)+.52, 8.4, T-.6, .05); rosette(M, at, -L+p*(k+.5), 9.25, .42, .05)
        blk(M, 'gild', *sorted((s*i,s*(o+.30))), ye-.2, yf, T-.52, T-.36, .03); blk(M, 'marble', *sorted((s*i,s*(o+.42))), ye-.2, yf, T-.38, T, .05)
    blk(M, 'marble', -i, i, ye, yb, F-.02, T, 0); blk(M, 'gild', -i, i, ye-.16, yb, T-.52, T-.36, .03); blk(M, 'marble', -i, i, ye-.2, yb, T-.38, T, .05)
    at = face((0,ye,0), (0,-1,0)); n = 7; p = 2*o/n; panel(M, 'stone', at, -o, o, F, 8.0, .04, 0, 0); panel(M, 'gild', at, -o, o, 8.0, 8.2, .16); [(panel(M, 'leather', at, -o, o, z-.30, z-.12, .18), panel(M, 'marble', at, -o, o, z-.14, z, .13)) for z in (3.9,6.0,8.0)]; [panel(M, 'marble', at, max(-o, -o+p*k-.2), min(o, -o+p*k+.2), z0, z1-.28, .14, 0, .03) for k in range(n+1) for z0, z1 in ((F,3.9),(3.9,6.0),(6.0,8.0))]; [window(M, at, -o+p*(k+.5), z0+.62, z0+1.58, .44, .04, m) for k in range(n) for z0, m in ((3.9,'concrete2'),(6.0,'gild'))]; [panel(M, 'marble', at, max(-o, -o+2*o*k/n-.24), min(o, -o+2*o*k/n+.24), 8.25, T-.5, .16, 0, .05) for k in range(n+1)]; [panel(M, 'concrete2', at, -o+2*o*(k+.5)/n-.50, -o+2*o*(k+.5)/n+.50, 8.3, T-.6, .05) for k in range(n)]
    # all gold within: walls, floor, flowers and palms (1 Kings 6:20-30)
    hi = T-.52
    for org, d, half in (((-i,(yf+yb)/2,0),(1,0,0),(yf-yb)/2),((i,(yf+yb)/2,0),(-1,0,0),(yf-yb)/2),((0,yb,0),(0,1,0),i)):
        at = face(org, d); panel(M, 'gild' if d[0] else 'lilac', at, -half, half, F, hi, .06, 0, .01); panel(M, 'gild', at, -half, half, F, F+.55, .14); panel(M, 'gild', at, -half, half, hi-.6, hi, .16); panel(M, 'gild', at, -half, half, F+5.55, F+5.8, .12)
        n = 3 if d[0] else 5
        for k in range(n): u = -half+2*half*(k+.5)/n; d[0] and palm(M, at, u, F+.85, F+5.2, .06, w=.78); rosette(M, at, u, F+6.75, .36, .06)
    blk(M, 'gild', -i, i, yb, yf+.02, F-.02, F+.20, .02); [blk(M, 'gild', -i+.3, i-.3, y-.06, y+.06, F+.1, F+.215, .005) for y in (-8.9,-10.2)]; blk(M, 'gild', -1.5, 1.5, yf-.02, yf+.6, F, F+.12, .02)
    # the door of olive wood: posts and lintel, and two leaves that stand open against the wall
    for s in (-1,1):
        blk(M, 'tawny', *sorted((s*1.5,s*1.82)), yf-.06, yf+.68, F, F+4.3, .04); blk(M, 'fawn', *sorted((s*1.56,s*3.02)), yf-.14, yf-.01, F+.24, F+4.2, .03); at = face((s*2.29,yf-.14,0), (0,-1,0)); panel(M, 'gild', at, -.70, .70, F+.32, F+.50, .04); panel(M, 'gild', at, -.70, .70, F+3.95, F+4.12, .04); palm(M, at, 0, F+.7, F+3.7, .0, w=.62)
    blk(M, 'gild', -1.82, 1.82, yf+.10, yf+.56, F+4.25, F+5.06, 0); M.poly('tawny', [(-1.9,0),(1.9,0),(1.9,.30),(0,.86),(-1.9,.30)], .72, (0,yf+.67,F+4.2), (90,0,0), .03); at = face((0,yf+.67,0), (0,1,0)); rosette(M, at, 0, F+4.62, .28, .02)
    copies(M, lambda: cherub(M), [(s*1.9,-11.9,F+.20,0,1) for s in (-1,1)])
    c = Vector((0,-11.6,F+4.35)); M.ball('gleam', c, 1.35, seg=14); M.ball('halo', c, .20, seg=12); [M.lathe('halo', c, [(.045,.22),(.03,.5),(.004,l)], 5, rot=(0,a,0)) for a, l in [(k*30, 1.05 if k % 3 == 0 else .72) for k in range(12)]]

# ---- 7. "So Solomon overlaid the house within with pure gold" (1 Kings 6:21)
def tiles(M, a, b, c, d, nu, nv, mats=('gild','panegold')):
    """Plates of gold over a slope, corners counterclockwise from outside, a b at the eaves. The rows lap."""
    a, b, c, d = map(Vector, (a, b, c, d)); n = (b-a).cross(d-a).normalized(); flat(M, 'gild', [[a,b,c,d]]) if (c-d).length > .02 else flat(M, 'gild', [[a,b,c]])
    for j in range(nv):
        t0, t1 = j/nv, min(1, (j+1.12)/nv); A, B, C, D = a.lerp(d, t0)+n*.13, b.lerp(c, t0)+n*.13, b.lerp(c, t1)+n*.05, a.lerp(d, t1)+n*.05; k = max(1, round(nu*((B-A).length/(b-a).length)))
        for q, m in enumerate(mats): plates(M, m, Quad(A, B, C, D), [i/k for i in range(k+1)], [0,1], .03, -.10, .10, .025, skip=lambda i, _, q=q, j=j: (i+j) % len(mats) != q, out=n)
def crown_(M, x, y, r, z, h, n=8):
    M.lathe('gild', (x,y,z), [(r*1.02,0),(r*1.10,.08),(r*1.10,.30),(r,.38),(r,.62),(r*.90,.62),(r*.90,0)], 32); ring_(M, 'halo', (x,y,z+.19), (0,0,1), r*1.12, .05, 32, 5)
    for k in range(n): a = (k+.5)*tau/n; o = Vector((cos(a), sin(a), 0)); petal(M, 'gild' if k % 2 else 'panegold', Vector((x,y,z+.5))+o*r*.94, o*.34+Vector((0,0,1)), Vector((0,0,.4))-o, h*(1. if k % 2 else .78), r*tau/n*1.02, .14, .42, .45, 6, 4, .06); M.ball('halo', Vector((x,y,z+.55+h*(1. if k % 2 else .78)*.97))+o*(r*.94+h*.44*(1 if k % 2 else .8)), .10, seg=8); M.ball('sail', Vector((x,y,z+.50))+o*r*1.03, .13, seg=8)
@model
def temple7(M):
    M.fine = 3.; M.floor = .50; M.grime = .4; X, a, b = PORCH; ho, y0, T = HALL[1], HALL[2]-.6, HALL[3]
    # the hall: a gable of gold plates, cedar coffers under it
    e, r, y1 = ho+.55, T+2.9, a+.02; [tiles(M, *P, 9, 4) for P in (((e,y0-.35,T-.05),(e,y1,T-.05),(0,y1,r),(0,y0-.35,r)),((-e,y1,T-.05),(-e,y0-.35,T-.05),(0,y0-.35,r),(0,y1,r)))]
    M.poly('marble', [(-ho,0),(ho,0),(0,2.62)], .5, (0,y0+.45,T-.02), (90,0,0), .02); at = face((0,y0-.05,0), (0,-1,0)); rosette(M, at, 0, T+1.05, .72, .0); [beam(M, 'gild', [(s*(e+.05),y0-.32,T-.05),(0,y0-.32,r+.06)], .34, .30) for s in (-1,1)]
    M.tube('gild', [(0,y0-.4,r+.12),(0,(y0+y1)/2,r+.12),(0,y1,r+.12)], .20, 8)
    for k in range(5): rimmon(M, 0, y0-.1+(y1-y0-.5)*k/4.0, r+.18, .55 if k else .95)
    for s in (-1,1): blk(M, 'gild', *sorted((s*(e-.12),s*(e+.10))), y0-.35, y1, T-.20, T+.06, .03); [M.lathe('gild', (s*e,y0+.2+1.38*k,T+.0), [(.10,0),(.14,.12),(.08,.30),(.005,.62)], 7) for k in range(7)]
    i = HALL[0]; blk(M, 'leather', -i, i, HALL[2], a, T-.34, T-.16, 0)
    for k in range(6): y = HALL[2]+.12+k*(a-HALL[2]-.24)/5; blk(M, 'tawny', -i, i, y-.15, y+.15, T-.62, T-.30, .03)
    for k in range(5): x = -i+.2+k*(2*i-.4)/4; blk(M, 'tawny', x-.13, x+.13, HALL[2], a, T-.56, T-.30, .03)
    for p in range(5):
        for q in range(4): c = Vector((-i+.2+(q+.5)*(2*i-.4)/4, HALL[2]+.12+(p+.5)*(a-HALL[2]-.24)/5, T-.35)); [petal(M, 'gild', c+Vector((cos(k*tau/6), sin(k*tau/6), 0))*.08, (cos(k*tau/6), sin(k*tau/6), -.25), (0,0,-1), .42, .34, .15, .1, .2, 2, 2, .02) for k in range(6)]; M.ball('halo', c-Vector((0,0,.06)), .10, seg=8)
    # the inner house: four slopes that meet under a lily
    i, o, yf, yb, ye, t = INNER; e = o+.55; f0, f1 = y0-.02, ye-.50; c = ((f0+f1)/2, t+3.3); k = .9; tz = t-.05
    P = [(e,f1,tz),(e,f0,tz),(-e,f0,tz),(-e,f1,tz)]; Q = [(k,c[0]-k*.6,c[1]),(k,c[0]+k*.6,c[1]),(-k,c[0]+k*.6,c[1]),(-k,c[0]-k*.6,c[1])]
    for j in range(4): tiles(M, P[j], P[(j+1) % 4], Q[(j+1) % 4], Q[j], 8 if j % 2 == 0 else 11, 4); beam(M, 'gild', [Vector(P[j])+Vector((0,0,.10)), Vector(Q[j])+Vector((0,0,.12))], .26, .26)
    blk(M, 'gild', -k-.1, k+.1, c[0]-k*.6-.1, c[0]+k*.6+.1, c[1]-.05, c[1]+.28, .05); lily(M, 0, c[0], c[1]+.25, 1.5); [blk(M, 'gild', *q, t-.20, t+.08, .03) for q in ((-e-.05,e+.05,f1-.05,f1+.15),(-e-.05,-e+.15,f1+.15,f0),(e-.15,e+.05,f1+.15,f0))]
    blk(M, 'gild', -i, i, yb, yf, t-.42, t-.20, 0); blk(M, 'gild', -i, i, yb, yf, t-.24, t-.1, 0); [blk(M, 'gild', -i+2*i*q/5-.10, -i+2*i*q/5+.10, yb, yf, t-.62, t-.40, .03) for q in range(1, 5)]
    for x in (-e+.2,e-.2): rimmon(M, x, f1+.25, t+.02, .85)
    # the porch: battlements on every ledge, and the crown
    for (hw, p, q, z, w) in ((X,a,b,11.4,'nsew'),(4.7,a+.35,b-.45,17.0,'nsew')): merlons(M, 'gild', -hw-.1, hw+.1, p, q+.1, z-.02, .56, .66, .22, .50, w)
    hw, p, q, z = 3.35, a+.75, b-.95, 21.6; merlons(M, 'gild', -hw-.2, hw+.2, p-.2, q+.2, z-.02, .58, .80, .26, .46, 'nsew', 'gild'); m = (p+q)/2
    for sx in (-1,1):
        for y in (p+.12,q-.12): blk(M, 'gild', *sorted((sx*(hw-.42),sx*(hw+.22))), y-.32, y+.32, z-.02, z+1.15, .05); rimmon(M, sx*(hw-.10), y, z+1.12, .95)
    blk(M, 'gild', -2.2, 2.2, m-1.25, m+1.25, z-.02, z+.34, .06); M.lathe('marble', (0,m,z+.3), [(1.36,0),(1.36,.16),(1.22,.24),(1.16,.95),(1.30,1.05),(1.30,1.16),(.02,1.16)], 24); crown_(M, 0, m, 1.22, z+1.42, 1.65, 10); M.lathe('gild', (0,m,z+1.4), [(1.05,0),(1.0,.45),(.70,.95),(.30,1.25),(.12,1.35),(.10,2.0),(.02,2.0)], 16); lily(M, 0, m, z+3.2, 1.15); M.ball('halo', (0,m,z+5.15), .24, seg=10)
    # caps on the towers of the court
    w = 3.0
    for sx in (-1,1):
        for sy in (-1,1): x, y = sx*(EDGE-w/2), sy*(EDGE-w/2); M.lathe('gild', (x,y,7.26), [(1.12,0),(1.12,.16),(1.0,.22),(1.04,.40),(.98,.85),(.66,1.45),(.30,1.85),(.16,2.1),(.02,2.1)], 16, lobes=8, depth=.05); rimmon(M, x, y, 9.25, .85)
        x, y = sx*(NICHE[0]+1.1), EDGE-1.1; M.lathe('gild', (x,y,5.86), [(.74,0),(.74,.12),(.66,.16),(.68,.32),(.62,.62),(.40,1.02),(.16,1.3),(.10,1.45),(.02,1.45)], 14, lobes=7, depth=.05); rimmon(M, x, y, 7.2, .62)

# ---- what stands around while a stage rises
POLE = .065
def pole(M, a, b, r=POLE, m='tawny'): M.tube(m, [a, b], r, 6)
def rungs(M, a, b, side, w=.46):
    a, b, s = Vector(a), Vector(b), Vector(side).normalized()*w/2; [pole(M, a+s*k, b+s*k+(b-a).normalized()*.7, .055*1.02, 'fawn') for k in (-1,1)]; n = int((b-a).length/.44); [M.tube('fawn', [a.lerp(b, i/n)-s*1.1, a.lerp(b, i/n)+s*1.1], .056, 4) for i in range(1, n+1)]
def scaffold(M, a, b, out, z0, z1, deep=1.05, step=2.1, bay=2.5, stair=0, first=None):
    """Poles, ledgers and planks along the line a b, `deep` wide towards `out`, from z0 up to z1. stair: the bay with the ladders."""
    a, b, o = Vector((*a, 0)), Vector((*b, 0)), Vector((*out, 0)); L = (b-a).length; d = (b-a)/L; n = max(1, round(L/bay)); Z = Vector((0,0,1)); lv = []; z = z0+(first or step)
    while z < z1-.3: lv.append(z); z += step
    for i in range(n+1):
        for k in (0,1): p = a+d*L*i/n+o*deep*k; pole(M, p+Z*(z0-.05), p+Z*(z1+(.55 if k else .15)+.18*((i*7) % 3)))
    for z in lv:
        for k in (0,1): p = a+o*deep*k; pole(M, p-d*.28+Z*(z-.14), b+o*deep*k+d*.28+Z*(z-.14), .058)
        if z < z1-.9: pole(M, a+o*deep+Z*(z+.95), b+o*deep+Z*(z+.95), .056)
        for i in range(n+1): p = a+d*L*i/n+Z*(z-.05); pole(M, p-o*.18, p+o*(deep+.18), .056)
        for q, m in ((.27,'wool'),(.73,'tawny')): beam(M, m, [a+o*deep*q-d*.22+Z*(z+.03), b+o*deep*q+d*.22+Z*(z+.03)], deep*.42, .07)
    for i in range(0, n, 2): t = lv[0] if lv else z1; pole(M, a+d*L*i/n+o*(deep+.09)+Z*(z0+.1), a+d*L*(i+1)/n+o*(deep+.09)+Z*min(z1, z0+(z1-z0)*.6), .056)
    p = a+d*L*(stair+.5)/n; prev = z0
    for i, z in enumerate(lv): q = p+o*(deep+.16); rungs(M, q+Vector((0,0,prev))+o*(.42 if i == 0 else .0), q+Vector((0,0,z+.25)), d); prev = z
def stack(M, x, y, z, n=3, m=('marble','stone','marble','concrete2'), turn=0, seed=1, w=1.15):
    """Dressed stones, one row on the other."""
    rng = random.Random(seed);
    def make():
        for r in range(n):
            for i in range(n-r): u = (i-(n-r-1)/2)*(w+.06)+rng.uniform(-.03,.03); blk(M, rng.choice(m), u-w/2, u+w/2, -.36, .36, .52*r, .52*r+.50, .04)
    copies(M, make, [(x,y,z,turn,1)])
def lumber(M, x, y, z, L=4.2, n=4, turn=0, m=('leather','tawny','fawn')):
    def make():
        for q in (-1,1): blk(M, 'fawn', q*L*.33-.08, q*L*.33+.08, -.75, .75, 0, .12, .02)
        for r in range(2):
            for i in range(n-r): u = (i-(n-r-1)/2)*.40; blk(M, m[(i+r) % 3], -L/2+.15*(i % 2), L/2-.12*((i+r) % 3), u-.17, u+.17, .12+.31*r, .12+.31*r+.29, .025)
    copies(M, make, [(x,y,z,turn,1)])
def basket(M, x, y, z, m=None): M.lathe('hull', (x,y,z), [(.24,0),(.34,.20),(.37,.42),(.31,.42),(.28,.24),(.02,.22)], 12); m and M.ball(m, (x,y,z+.36), .29, (1,1,.55), 8)
def coil(M, x, y, z, r=.42): [ring_(M, 'wool', (x,y,z+.08+.14*k), (0,0,1), r-.03*k, .075, 14, 5) for k in range(3)]
def crane(M, x, y, z, turn, H=7., reach=4., load='marble', drop=.55):
    """A mast on a cross of beams, a boom, a wheel that people walk round, and what hangs from the rope."""
    def make():
        for a in (0,90): M.box('leather', (0,0,0), (2.5,.26,.22), rot=(0,0,a), bevel=.02)
        [pole(M, (cos(a)*1.1,sin(a)*1.1,.2), (0,0,2.2), .075, 'leather') for a in (0,pi/2,pi,-pi/2)]; M.box('leather', (0,0,.1), (.30,.30,H), taper=(.8,.8), bevel=.03)
        t = Vector((0,reach,H+1.6)); f = Vector((0,.10,H*.52)); M.tube('tawny', [f, f.lerp(t, .5), t], .12, 7, .08); top = Vector((0,0,H)); pole(M, top, t-Vector((0,.1,-.05)), .056, 'wool'); [pole(M, top, (s*.95,-1.0,.3), .056, 'wool') for s in (-1,1)]
        ring_(M, 'gild', t, (1,0,0), .20, .06, 12, 5); c = Vector((.38,-.02,1.75)); [ring_(M, 'tawny', c+Vector((q,0,0)), (1,0,0), .82, .06, 16, 5) for q in (0,.34)]; [pole(M, c+Vector((.17,-sin(a)*.8,-cos(a)*.8)), c+Vector((.17,sin(a)*.8,cos(a)*.8)), .056) for a in (0,pi/3,2*pi/3)]; [pole(M, c+Vector((-.02,sin(a)*.82,cos(a)*.82)), c+Vector((.36,sin(a)*.82,cos(a)*.82)), .056) for a in [k*tau/8 for k in range(8)]]
        pole(M, (.3,.0,1.8), top+Vector((.05,.1,-.2)), .056, 'wool'); h = H*drop+1.0; pole(M, t, (0,reach,h+.95), .056, 'wool'); [pole(M, (0,reach,h+.95), (s*.5,reach,h+.35), .056, 'wool') for s in (-1,1)]
        if load == 'leather': M.box('leather', (.25,reach,h-.55), (2.5,.32,.34), rot=(0,32,20), bevel=.02)
        elif load == 'gild': M.box('fawn', (0,reach,h-.10), (1.3,.9,.12), bevel=.02); [M.box('gild', (0,reach,h+.02+.09*k), (1.0,.62,.08), rot=(0,0,7*k), bevel=.015) for k in range(3)]
        else: M.box(load, (0,reach,h-.35), (1.15,.72,.68), bevel=.05); [M.box('wool', (s*.33,reach,h-.37), (.10,.78,.73), bevel=.01) for s in (-1,1)]
    copies(M, make, [(x,y,z,turn,1)])
def yard(M): M.fine = 99.; M.floor = .45; M.grime = .6
@model
def temple_works1(M):
    yard(M); crane(M, -9.6, 6.0, 0, -70, 6., 3.4, 'marble', .40); crane(M, 10.2, -7.0, 0, 40, 6., 3.4, 'stone', .45)
    for x, y, n, a, s in ((-12.4,10.6,3,0,1),(-12.2,-6.2,3,90,2),(11.9,6.0,3,90,3),(9.6,11.4,3,0,4),(-9.4,-12.2,2,0,5),(4.2,-11.2,2,20,6)): stack(M, x, y, 0, n, turn=a, seed=s)
    lumber(M, 11.9, -12.0, 0, 4.4, 4, 0); lumber(M, -11.6, 1.0, 0, 4.0, 3, 90)
    for x, y in ((-5.6,14.5),(-6.2,14.9),(-5.9,14.1)): basket(M, x, y, 0, 'stone')
    coil(M, -7.6, 9.4, 0); coil(M, 8.0, 3.4, 0)
    for y in (-1.2,-.4,.4,1.2,2.0): M.tube('fawn', [(8.6,y,.14),(10.4,y,.14)], .13, 7)   # a great stone on rollers
    blk(M, 'marble', 8.9, 10.1, -.9, 1.7, .27, 1.25, .06); [M.tube('wool', [(9.5+s*.45,1.7,.6),(9.5+s*.5,3.0,.35),(9.5+s*.4,4.4,.10)], .058, 5) for s in (-1,1)]
@model
def temple_works2(M):
    yard(M); z = COURT
    for s in (-1,1):
        for a, b in ((3.0,9.0),(-12.0,-3.0)): scaffold(M, (s*11.35,a), (s*11.35,b), (-s,0), z, z+3.4, .95, 1.75, 2.9, 1)
        scaffold(M, (s*12.6,12.35), (s*9.6,12.35), (0,-1), z, 7.6, .95, 2.05, 1.5, 0) if s < 0 else scaffold(M, (9.6,12.35), (12.6,12.35), (0,-1), z, 7.6, .95, 2.05, 1.5, 0)
    crane(M, -9.4, 5.2, z, -70, 6.4, 3.0, 'marble', .62); crane(M, 9.2, -9.8, z, 215, 6.4, 3.0, 'leather', .62)
    for x, y, n, a, s in ((-9.0,9.2,3,0,1),(9.0,6.4,3,90,2),(-9.2,-8.6,3,90,4)): stack(M, x, y, z, n, turn=a, seed=s)
    lumber(M, 9.0, -4.6, z, 4.0, 4, 90); lumber(M, -9.0, -3.6, z, 4.0, 4, 90); coil(M, 8.8, 9.4, z); [basket(M, -8.2+.8*k, 10.7, z, 'stone') for k in range(3)]
@model
def temple_works3(M):
    yard(M); z = COURT; x, y = SEA; scaffold(M, (x-1.1,y-2.75), (x+2.3,y-2.75), (0,-1), z, z+3.9, .95, 1.8, 1.7, 0); scaffold(M, (x+.6,y+2.75), (x+2.5,y+2.75), (0,1), z, z+3.9, .95, 1.8, 1.9, 0)
    X, Y = ALTAR; scaffold(M, (X-1.9,Y-2.1), (X+1.9,Y-2.1), (0,-1), z, z+2.6, .95, 1.7, 1.9, 0); crane(M, 9.2, 3.9, z, 0, 6.4, 4.4, 'copper', .72)
    # the furnace: they cast it in clay ground (1 Kings 7:46)
    q, w = -9.0, 2.9; M.lathe('concrete2', (q,w,z), [(1.25,0),(1.30,.3),(1.15,1.1),(.72,1.8),(.50,2.5),(.56,2.6),(.40,2.6),(.36,2.3),(.02,2.2)], 18); ring_(M, 'copper', (q,w,z+.42), (0,0,1), 1.29, .09, 20, 5); arch(M, 'marble', (q+1.12,w,z), .72, 1.15, .50, .18, 90, 6); M.box('glow', (q+1.08,w,z+.05), (.30,.62,.62), bevel=.03); fire(M, (q,w,z+2.45), .34, .9, 4)
    M.lathe('dark', (q+2.4,w+.2,z), [(.20,0),(.42,.12),(.48,.55),(.40,.55),(.36,.40),(.02,.38)], 12); M.ball('glow', (q+2.4,w+.2,z+.42), .36, (1,1,.25), 10)
    stack(M, -9.0, -.6, z, 3, ('copper','gild','copper'), 0, 3, .8); lumber(M, 9.4, -3.4, z, 3.6, 4, 90); coil(M, 9.0, .8, z); [basket(M, -11.0, 5.0-.85*k, z, 'dark') for k in range(2)]
@model
def temple_works4(M):
    yard(M); X, a, b = PORCH; f = HOUSE
    for s in (-1,1):   # up the sides, round the front corners, and across before the upper floors
        scaffold(M, (s*(X+.30),a+.1), (s*(X+.30),b+.1), (s,0), f, 21.4, .78, 3.0, 2.25, 1); scaffold(M, (s*4.75,b+.42), (s*(X+.55),b+.42), (0,1), f, 21.4, 1.1, 3.0, 1.8, 0)
    scaffold(M, (-4.6,b+.40), (4.6,b+.40), (0,1), 11.7, 21.8, 1.05, 2.9, 3.0, 1); [beam(M, 'leather', [(-6.7,y,11.6),(6.7,y,11.6)], .20, .24) for y in (b+.40,b+1.45)]
    z = COURT; crane(M, -9.4, 5.4, z, -75, 9.5, 2.4, 'marble', .7); crane(M, 9.5, 4.2, z, 70, 9.5, 2.2, 'copper', .7); stack(M, -9.2, 1.8, z, 3, turn=90, seed=2); lumber(M, 9.2, .2, z, 4., 4, 90); coil(M, 8.8, -3.0, z); basket(M, -9.6, -1.0, z, 'gild')
@model
def temple_works5(M):
    yard(M); z = COURT; [scaffold(M, (s*7.62,.7), (s*7.62,-7.0), (s,0), z, 13.2, 1.0, 2.25, 2.6, 1) for s in (-1,1)]
    crane(M, -10.2, -9.6, z, -40, 10.5, 2.6, 'leather', .75); crane(M, 10.2, 3.2, z, 150, 10.5, 2.4, 'marble', .75)
    lumber(M, -9.4, 3.8, z, 4.2, 5, 90); lumber(M, 9.6, -10.6, z, 4.2, 5, 90); stack(M, -10.2, -13.2, z, 3, turn=0, seed=4); coil(M, 10.4, -8.0, z); basket(M, 10.3, 6.2, z, 'gild')
@model
def temple_works6(M):
    yard(M); z = COURT; [scaffold(M, (s*7.62,-7.2), (s*7.62,-14.6), (s,0), z, 11.0, 1.0, 2.25, 2.5, 1) for s in (-1,1)]
    crane(M, 10.2, -3.6, z, 145, 9.4, 3.2, 'gild', .82); stack(M, -9.8, -3.0, z, 3, turn=90, seed=8); lumber(M, -9.6, 1.6, z, 3.8, 4, 90, ('fawn','tawny','fawn')); coil(M, 9.6, .4, z)
    for k in range(4): M.box('gild', (9.5,3.2,z+.10+.09*k), (1.2,.8,.08), rot=(0,0,6*k-8), bevel=.015)   # gold beaten thin
    M.box('fawn', (9.5,3.2,z), (1.5,1.0,.11), bevel=.02); [basket(M, -9.6, 4.8+.85*k, z, 'gild') for k in range(2)]
@model
def temple_works7(M):
    yard(M); z = COURT; [scaffold(M, (s*7.62,.5), (s*7.62,-14.6), (s,0), z, 13.0, 1.0, 2.85, 3.8, 1) for s in (-1,1)]
    X, a, b = PORCH; [scaffold(M, (s*(X+.30),a+.1), (s*(X+.30),b+.1), (s,0), HOUSE, 21.6, .78, 3.2, 4.4, 0) for s in (-1,1)]
    crane(M, 10.3, 4.6, z, 125, 10.5, 2.6, 'gild', .85); [M.box('gild', (-9.5,3.2,z+.10+.09*k), (1.2,.8,.08), rot=(0,0,6*k-8), bevel=.015) for k in range(5)]; M.box('fawn', (-9.5,3.2,z), (1.5,1.0,.11), bevel=.02); [basket(M, -9.6, 5.0+.85*k, z, 'gild') for k in range(3)]; coil(M, 9.6, .8, z); lumber(M, -9.8, -.2, z, 3.2, 3, 90)

if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(os.environ.get('INTO', OUT)); print('MODEL %-14s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
