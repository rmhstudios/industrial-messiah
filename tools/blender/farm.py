"""Milk and honey: what a crew sows, keeps and eats at the end. Same use as eden.py: python tools/blender/farm.py [name ...]
The parts `crop`, `bees` and `dishes` are moved by the game, so nothing in them may be made of what mats.gd calls LEAF."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import kit, bmesh  # noqa: F401  (kit first: bmesh exists only once bpy is loaded)
from kit import Model
from mathutils import Vector, Matrix, noise
from models import plinth
from eden import OUT, put, side, leaves, limb, grow, petal, tongues, ring_, column, sheet, arch, shape, bloom, moved, beast_lamb
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f

# ---- what several of them need
def stone(M, g, m, c, turn, half, cuts=2):
    """A loose stone: a box that rain has rounded. 108 triangles, since a wall has a hundred of them. cuts=1: 48, for those that are half in the ground."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True); R = Matrix.Rotation(turn, 3, 'Z'); o = Vector((g.random()*90, g.random()*90, 0))
    for v in bm.verts: q = v.co.normalized(); q = Vector([math.copysign(abs(a)**.50, a) for a in q])*(1+.13*noise.noise(q*1.4+o)); v.co = Vector(c)+R @ Vector([a*b for a, b in zip(q, half)])
    put(M, m, bm)
def dry(M, g, w, d, r, courses, long, thick, gap, y0=0.):
    """A dry stone wall round a yard with round corners, open in front. courses: [(height of its middle, half a stone's height, share of stones that are there)]."""
    P = [Vector((sx*(w-r)+r*cos(a), sy*(d-r)+r*sin(a)+y0, 0)) for sx, sy, q in ((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for a in [(q+k/8)*pi/2 for k in range(9)]]; P.append(P[0]); S = [0]
    for a, b in zip(P, P[1:]): S.append(S[-1]+(b-a).length)
    for j, (z, h, full) in enumerate(courses):
        n = round(S[-1]/long)
        for i in range(n):
            s = ((i+.5*(j % 2)+.25)/n*S[-1]) % S[-1]; k = next(k for k in range(len(S)-1) if S[k+1] >= s); e = P[k+1]-P[k]; p = P[k]+e*((s-S[k])/(S[k+1]-S[k]))
            if p.y > 0 and abs(p.x) < gap+long*.3 or g.random() > full: continue
            stone(M, g, g.choice(('marble','marble','white','stone')), p+Vector((0,0,z)), math.atan2(e.y, e.x)+g.uniform(-.1,.1), (long*.55*g.uniform(.88,1.06), thick*g.uniform(.88,1.08), h*g.uniform(.92,1.12)), 1 if z < .06 else 2)
def stalks(M, g, L, m='tawny', ear='tawny'):
    """Corn: [(foot, tip, length of the ear, half its width)]. A stalk is a thin three-sided rod with a bend in it, an ear a long drop."""
    a, b = bmesh.new(), bmesh.new()
    for p, t, l, w in L:
        p, t = Vector(p), Vector(t); d = (t-p).normalized(); x = side(d); y = d.cross(x); mid = p.lerp(t, .55)-Vector((d.x, d.y, 0))*.10*(t-p).length; e = (t-mid).normalized(); q = g.random()*tau; R = [[a.verts.new(c+(x*cos(q+k*tau/3)+y*sin(q+k*tau/3))*r) for k in range(3)] for c, r in ((p,.014),(mid,.013),(t,.011))]
        for u, v in zip(R, R[1:]): [a.faces.new((u[k], u[(k+1)%3], v[(k+1)%3], v[k])) for k in range(3)]
        x = side(e); y = e.cross(x); E = [[b.verts.new(t+e*l*f+(x*cos(q+k*tau/4)+y*sin(q+k*tau/4))*w*r) for k in range(4)] for f, r in ((.28,1),(.66,.78))]; lo, hi = b.verts.new(t-e*.02), b.verts.new(t+e*l)
        for k in range(4): n = (k+1) % 4; b.faces.new((lo, E[0][n], E[0][k])); b.faces.new((E[0][k], E[0][n], E[1][n], E[1][k])); b.faces.new((E[1][k], E[1][n], hi))
    put(M, m, a); put(M, ear, b)
def sheaf(M, g, p, h, lean=(0,0,0), n=26):
    """Corn that is cut and tied."""
    p = Vector(p); up = (Vector((0,0,1))+Vector(lean)).normalized(); x = side(up) if abs(up.z) < .999 else Vector((1,0,0)); y = up.cross(x); K = ((0,.17),(.16,.13),(.40,.085),(.58,.13),(.74,.20)); bm = bmesh.new()
    R = [[bm.verts.new(p+up*h*f+(x*cos(k/14*tau)+y*sin(k/14*tau))*h*r*(1+.09*(k % 2))) for k in range(14)] for f, r in K]
    for u, v in zip(R, R[1:]): [bm.faces.new((u[k], u[(k+1)%14], v[(k+1)%14], v[k])) for k in range(14)]
    bm.faces.new(R[-1]); put(M, 'tawny', bm); ring_(M, 'sail', p+up*h*.40, up, h*.095, h*.030, 14, 6)
    stalks(M, g, [(p+up*h*.60+o*h*.08*r, p+up*h*(.92-.13*r)+o*h*.27*r, h*.24, h*.040) for i in range(n) for r in [math.sqrt((i+.5)/n)] for o in [x*cos(i*2.4)+y*sin(i*2.4)]])
def jar(M, p, r, h, m='copper', full=None, ears=True):
    p = Vector(p); M.lathe(m, p, [(r*.52,0),(r*.60,.04*h),(r*.95,.34*h),(r,.54*h),(r*.80,.76*h),(r*.48,.88*h),(r*.62,h),(r*.46,h),(r*.38,.88*h),(.02,.86*h)], 20); M.lathe('gild', p, [(r*.985,.50*h),(r*1.05,.53*h),(r*1.02,.58*h),(r*.95,.55*h),(r*.985,.50*h)], 20)
    if full: M.lathe(full, p, [(r*.47,.94*h),(.02,.955*h)], 14)
    if ears: [M.tube(m, [p+Vector((s*q*r, 0, z*h)) for q, z in ((.50,.94),(.98,.97),(1.10,.80),(.84,.70))], r*.10, 6) for s in (-1,1)]
def grapes(M, g, p, l, r, n=13):
    """A bunch that hangs from p, plum with a paler bloom on some."""
    a, b = bmesh.new(), bmesh.new()
    for i in range(n):
        t = i/(n-1); q = r*(1.0-.80*t)**.8; o = Vector((cos(i*2.4)*q, sin(i*2.4)*q, -l*t)); bmesh.ops.create_icosphere(b if i % 4 == 1 else a, subdivisions=1, radius=r*.56*(1.05-.25*t), matrix=Matrix.Translation(Vector(p)+o) @ Matrix.Rotation(i*1.3, 4, 'X'))
    put(M, 'gut', a); put(M, 'hull2', b)
def basket(M, p, r, m='copper'):
    M.lathe(m, p, [(.02,0),(r*.70,0),(r*.92,r*.50),(r,r*.72),(r*.88,r*.72),(r*.84,r*.55),(.02,r*.52)], 18, lobes=9, depth=.035); ring_(M, 'gild', Vector(p)+Vector((0,0,r*.72)), (0,0,1), r*.95, r*.075, 18, 5)
def loaf(M, p, r, turn=0., m='fawn', long=1.35):
    p = Vector(p); M.ball(m, p+Vector((0,0,r*.36)), r, (long,.90,.58), 14, rot=(0,0,turn)); Q = Matrix.Rotation(math.radians(turn), 3, 'Z'); [M.ball('bloom2', p+Q @ Vector((k*r*long*.42, 0, r*(.88-.13*abs(k)))), r*.34, (.24,1.25,.24), 8, rot=(0,k*16,turn+18)) for k in (-1,0,1)]
def lavender(M, g, p, r, h, n=16):
    L = []; p = Vector(p)
    for i in range(n):
        a = i*2.39996; q = r*math.sqrt((i+.5)/n); b = p+Vector((cos(a)*q*.4, sin(a)*q*.4, -.05)); t = p+Vector((cos(a)*q, sin(a)*q, h*g.uniform(.62,1.))); M.tube('stem', [b, t], .013, 3, .009); d = (t-b).normalized()
        M.lathe('hull2' if i % 3 else 'lilac', t-d*.03, [(.006,0),(.034,.05),(.036,.11),(.022,.18),(.004,.23)], 5, rot=[math.degrees(k) for k in Vector((0,0,1)).rotation_difference(d).to_euler()])
        if i % 2: L.append((b, d+Vector((cos(a), sin(a), 0))*.5, h*.62, .06, a))
    leaves(M, 'frond', L)
def bed(M, w, d, m='leather', z=.06, y0=0.):   # earth that goes down far enough to stand on a slope
    M.box(m, (0,y0,-.46), (w*2,d*2,.46+z), bevel=.03)
def daisies(M, g, P, m='petal', s=.10):
    for p in P: h = g.uniform(.26,.46); bloom(M, g, m, Vector(p), h, s)

# ---- the six
@model
def field(M):
    """Six ridges of wheat in a frame of loose stones, a runnel of water in front of them."""
    M.fine = 99; M.floor = .74; M.grime = .4; g = random.Random(7); bed(M, 2.74, 2.74); N, W, Y0, Y1 = 6, 2.52, -2.52, 1.92; step = 2*W/N
    shape(M, 'leather', lambda u, v: Vector((-W+2*W*u, Y0+(Y1-Y0)*v, .055+.10*(.5-.5*cos(u*N*tau))**.7+.02*noise.noise(Vector((u*9, v*7, 2))))), N*6, 10)
    dry(M, g, 2.74, 2.74, .55, [(.08,.17,1.),(.30,.11,.42)], .56, .17, .62)
    M.box('marble', (0,2.24,-.1), (4.7,.44,.20), bevel=.03); M.box('water', (0,2.24,.0), (4.5,.27,.112), bevel=0); [stone(M, g, 'marble', (x,2.24,.10), .1, (.17,.30,.09)) for x in (-.02,)]; stone(M, g, 'marble', (.05,2.74,-.02), .1, (.42,.22,.13))
    jar(M, (2.10,2.26,.09), .22, .60, 'copper', 'water'); daisies(M, g, [(-2.35,2.28,.08),(-2.12,2.42,.06),(-1.95,2.18,.08),(1.52,2.46,.06),(-2.50,-.6,.08),(2.52,.7,.08),(2.50,.45,.08)], 'petal', .11)
    M.part('crop', (0,0,.10)); L = []
    for i in range(N):
        x0 = -W+(i+.5)*step; o = i*3.7; top = lambda y: .60+.10*noise.noise(Vector((x0*.7, y*.9, 4)))+.07*noise.noise(Vector((o, y*3.1, 0))); end = lambda y: min(1, min(y-Y0, Y1-y)/.75)
        shape(M, 'tawny', lambda u, v: Vector((x0+(2*u-1)*(.33-.13*sin(u*pi))*(.55+.45*end(Y0+.06+(Y1-Y0-.12)*v)), Y0+.06+(Y1-Y0-.12)*v, .10+(top(Y0+(Y1-Y0)*v)*(.12+.78*end(Y0+.06+(Y1-Y0-.12)*v))*(1-.28*abs(2*u-1))*(1+.16*(-1)**round(v*26+u*4)) if .01 < u < .99 and 0 < v < 1 else 0))), 4, 26)   # the thick of it, so that no ground shows through
        n = 124
        for k in range(n):
            y = Y0+.05+(Y1-Y0-.10)*(k+g.random())/n if k % 9 else g.choice((Y0+.06, Y1-.06)); s = g.uniform(-1, 1); x = x0+s*.27; h = top(y)+g.uniform(.10,.27)-.10*abs(s); L.append(((x,y,.10), (x+s*.10+g.gauss(0,.035)+.05, y+g.gauss(0,.05), .10+h), g.uniform(.19,.25), .046))
    k = len(L); g.shuffle(L); [stalks(M, g, L[i::3], ear=m) for i, m in enumerate(('tawny','duck','eye'))]; M.cur = M.parts['body']
@model
def vineyard(M):
    """Three rows of vines on wires between posts of marble."""
    M.fine = 99; M.floor = .45; g = random.Random(5); bed(M, 2.74, 2.74); Y = (-1.85,-.10,1.65); L = []
    dry(M, g, 2.74, 2.74, .55, [(.08,.17,1.),(.30,.11,.55)], .56, .17, .62); stone(M, g, 'marble', (.05,2.72,-.02), .1, (.42,.24,.13))
    for y in Y:
        shape(M, 'leather', lambda u, v, y=y: Vector((-2.48+4.96*u, y-.42+.84*v, .04+.13*sin(v*pi)**.8*(min(1, 12*u*(1-u)))+.02*noise.noise(Vector((u*14, v*3, y))))), 20, 6)
        for x in (-2.36,0,2.36): column(M, x, y, .02, 1.72, .075); M.ball('gild', (x,y,1.80), .085, seg=10)
        for z in (.98,1.50): M.tube('leather', [(x,y,z-.03*sin(x*2)**2) for x in (-2.36,-1.18,0,1.18,2.36)], .030, 5)
        for j, x in enumerate((-1.75,-.62,.62,1.75)):
            P = [Vector((x+.07*sin(z*6+x*5), y+.05*cos(z*5+j), z)) for z in (.0,.28,.56,.84,1.05)]; limb(M, 'bark', P, .085, .050, 7, .35, x+y)
            for s in (-1,1): limb(M, 'bark', [P[-1], P[-1]+Vector((s*.25,.02,.10)), P[-1]+Vector((s*.52,0,.42))], .042, .02, 5, .2, s)
        for i in range(470):
            x = g.uniform(-2.46,2.46); a = g.choice((g.random()*tau, g.uniform(-.5,.8), pi-g.uniform(-.5,.8))); f = .78+.22*sin(x*5.4+y*3); q = Vector((x, y+cos(a)*.29*f, 1.34+sin(a)*.42*f+.05*sin(x*3))); L.append((q, Vector((g.gauss(0,.5), cos(a)+g.gauss(0,.3), sin(a)*.7+.1)), g.uniform(.24,.36), .28, g.uniform(-.7,.7)))
    leaves(M, 'frond', L); daisies(M, g, [(-2.3,2.45,.05),(-2.05,2.38,.05),(2.40,.75,.05)], 'petalwhite', .10); jar(M, (-1.45,2.38,.05), .20, .52, 'sail')
    M.part('crop', (0,0,.08))   # they hang low, so that they are on the vine at half their height too
    for y in Y:
        for i in range(8): x = -2.05+i*.586+g.uniform(-.09,.09); s = 1 if (i+int(y)) % 3 else -1; grapes(M, g, (x, y+s*.33, 1.22+g.uniform(-.10,.08)), .42, .125, 12)
        for x, r in ((1.16,.25),) if y > 1 else ((-1.16,.25),(2.02,.21)) if y < -1 else ((1.98,.25),):
            p = Vector((x, y+.44, .08)); basket(M, p, r); [grapes(M, g, p+Vector((cos(k*2.4)*r*.46*(k > 0), sin(k*2.4)*r*.46*(k > 0), r*(.98+.35*(k == 0)))), r*.5, r*.40, 8) for k in range(4)]
    M.cur = M.parts['body']
def skep(M, p, r, h, n=9, face=(0,1,0)):
    """A hive of coiled straw."""
    p = Vector(p); e = Vector(face).normalized(); s = h/n
    for i in range(n): q = r*(1-(i/(n-.4))**2.5)**.5+.02; M.lathe('tawny' if i % 2 else 'gild', p+Vector((0,0,i*s)), [(max(.01, q-.05),0),(q+.010,s*.14),(q+.030,s*.48),(q+.010,s*.86),(max(.01, q-.05),s*1.04)], 20)
    M.ball('gild', p+Vector((0,0,h+.02)), .065, seg=10); z = Vector((0,0,s*1.55)); t = (-90,0,math.degrees(math.atan2(-e.x, e.y))); M.cyl('pit', p+e*(r-.04)+z, .085, .085, seg=12, rot=t, bevel=0); ring_(M, 'sail', p+e*(r+.045)+z, e, .095, .026, 16, 5)
@model
def hive(M):
    """Three hives of straw on a bench of marble, and honey that runs from the comb into a jar."""
    M.fine = .9; M.floor = .42; g = random.Random(9); M.lathe('stem', (0,0,-.46), [(1.90,0),(1.88,.44),(1.74,.52),(1.0,.57),(.02,.58)], 36, wild=.04, grain=.9); M.fine = 99
    for i in range(15):
        a = i/15*tau+.1; (abs(a-pi/2) < .42) or stone(M, g, g.choice(('marble','white','stone')), (cos(a)*1.72, sin(a)*1.72, .06), a+pi/2, (.31,.15,.17))
    for x in (-1.0,0,1.0): M.box('marble', (x,-.55+.12*abs(x),.0), (.26,.62,.52), taper=(.85,.95), rot=(0,0,x*14), bevel=.04)
    M.poly('marble', [(-1.50,-.52),(-1.36,-.86),(0,-1.02),(1.36,-.86),(1.50,-.52),(1.40,.14),(0,-.08),(-1.40,.14)], .13, (0,0,.52), bevel=.035); M.tube('gild', [(-1.41,.15,.585),(0,-.075,.585),(1.41,.15,.585)], .028, 6)
    skep(M, (0,-.56,.65), .43, .98, 11, (0,1,0)); skep(M, (-.96,-.36,.65), .36, .74, 9, (.35,1,0)); skep(M, (.96,-.36,.65), .36, .78, 9, (-.35,1,0))
    M.poly('gild', [(-.13,0),(.13,0),(.09,.34),(-.09,.34)], .035, (0,-.16,.66), (-8,0,0), .01); H = [(0,.0,.72),(0,.12,.70),(0,.20,.63),(.01,.22,.48),(0,.22,.30)]; M.tube('eye', H, .045, 8, .032); M.ball('eye', (0,.02,.71), .085, (1,1.5,.5), 12)   # it runs over a lip of gold
    M.lathe('marble', (0,.24,.08), [(.17,0),(.20,.03),(.30,.14),(.31,.24),(.24,.33),(.28,.38),(.21,.38),(.19,.31),(.02,.30)], 22); M.lathe('eye', (0,.24,.08), [(.215,.335),(.10,.350),(.02,.36)], 18); ring_(M, 'gild', (0,.24,.28), (0,0,1), .315, .022, 22, 5); [M.tube('eye', [(cos(a)*.27,.24+sin(a)*.27,.455),(cos(a)*.305,.24+sin(a)*.305,.42),(cos(a)*.315,.24+sin(a)*.315,.42-l)], .030, 6, .036) for a, l in ((1.1,.13),(2.3,.07))]
    for x, y, r, h in ((-1.22,.72,.34,.62),(1.26,.66,.34,.66),(-.72,1.22,.27,.50),(1.50,-.92,.22,.60),(-1.52,-.80,.22,.55)): lavender(M, g, (x,y,.08), r, h, 18)
    daisies(M, g, [(cos(a)*r, sin(a)*r, .08) for a, r in ((.95,1.36),(.70,1.05),(1.18,1.05),(-.75,1.45),(3.9,1.5))], 'petal', .12); daisies(M, g, [(cos(a)*r, sin(a)*r, .08) for a, r in ((2.35,.95),(2.55,1.42),(.32,.98),(5.0,1.52),(2.02,1.45))], 'petalwhite', .12)
    M.part('bees', (0,0,1.2))
    for i in range(14):   # they fly the way the part turns, against the clock seen from above
        a = i*2.39996; r = .85+.85*((i*5) % 14)/13; p = Vector((cos(a)*r, sin(a)*r, 1.02+1.02*((i*3) % 14)/13)); r > 1.3 or p.z > 1.3 or setattr(p, 'z', p.z+.6); d = Vector((-sin(a), cos(a), 0)); x = Vector((cos(a), sin(a), 0)); R = [(.02,-.115),(.055,-.092),(.078,-.050),(.082,0),(.074,.045),(.05,.085),(.02,.10)]
        for (m, k0, k1) in (('duck',0,2),('leather',2,3),('duck',3,4),('leather',4,5),('duck',5,6)): bm = bmesh.new(); V = [[bm.verts.new(p+d*z+(x*cos(b)+Vector((0,0,1))*sin(b))*q) for b in [k/10*tau for k in range(10)]] for q, z in R[k0:k1+1]]; [bm.faces.new((u[k], u[(k+1)%10], v[(k+1)%10], v[k])) for u, v in zip(V, V[1:]) for k in range(10)]; k0 == 0 and bm.faces.new(V[0][::-1]); k1 == 6 and bm.faces.new(V[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
        for s in (-1,1): petal(M, 'white', p+d*.02+Vector((0,0,.07)), x*s-d*.45+Vector((0,0,.75)), d, .19, .125, .1, .1, .1, 4, 2, .012); M.ball('pit', p+d*.082+x*s*.036+Vector((0,0,.022)), .016, seg=6)
    M.cur = M.parts['body']
def lies(M):   # a lamb with its legs under it
    beast_lamb(M); bm = M.cur['bm']; bm.verts.ensure_lookup_table()
    for v in bm.verts[M.k0:]: z = v.co.z; v.co.z = z*.20 if z < .25 else z-.20
def flock(M, p, turn, big, less, lying=False, coat=None):
    was = M._mi; coat and setattr(M, '_mi', lambda m: was(coat.get(m, m))); M.k0 = len(M.cur['bm'].verts); moved(M, p, turn, lies if lying else beast_lamb, big, less); M._mi = was
@model
def fold(M):
    """A yard of loose stone, a gate of wood that stands ajar, a roof of straw and those that live there."""
    M.fine = 99; M.floor = .45; M.grime = .8; g = random.Random(3)
    M.poly('stem', [(sx*2.55+1.18*cos(a), sy*2.55+1.18*sin(a)) for sx, sy, q in ((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for a in [(q+k/6)*pi/2 for k in range(7)]], .50, (0,0,-.46), bevel=0)
    dry(M, g, 3.62, 3.62, 1.25, [(.05,.24,1.),(.42,.19,1.),(.74,.16,1.),(.98,.12,.62)], .96, .24, .92)
    for x, y, r in ((-.6,-1.9,1.5),(1.3,-2.1,1.3),(.4,.6,.9)): shape(M, 'tawny', lambda u, v: Vector((x+cos(u*tau)*r*v*(1+.16*sin(u*tau*5)+.1*sin(u*tau*3)), y+sin(u*tau)*r*.72*v*(1+.16*sin(u*tau*5)), .06+.035*(1-v**2)-.05*(v == 1))), 30, 3)
    # the gate
    for s in (-1,1): M.box('marble', (s*1.02,3.62,-.4), (.36,.42,1.52), bevel=.05); M.box('marble', (s*1.02,3.62,1.10), (.46,.52,.09), bevel=.025); M.ball('gild', (s*1.02,3.62,1.19), .10, seg=12)
    a = math.radians(-56); H = Vector((-.80,3.56,0)); q = lambda u, z, o=0: H+Vector((cos(a)*u-sin(a)*o, sin(a)*u+cos(a)*o, z)); B = lambda p0, p1, r=.045: M.tube('leather', [p0, p1], r, 6)
    for u in (.04,.40,.78,1.16,1.52): B(q(u,.12), q(u,1.02+.10*sin(u/1.56*pi)), .055)
    for z in (.30,.62,.92): B(q(0,z,.05), q(1.56,z,.05), .050)
    B(q(.05,.30,.09), q(1.5,.92,.09), .042); [M.ball('gild', q(0.02,z,.05), .07, seg=8) for z in (.30,.92)]
    # the shelter: posts, beams, straw in four courses
    X, Yb, Yf = 1.75, -3.10, -1.45
    for x in (-X,0,X): column(M, x, Yf, 0, 1.72, .095); M.box('leather', (x,Yb,0), (.15,.15,1.42), bevel=.02)
    M.box('leather', (0,Yf,1.70), (2*X+.5,.17,.16), bevel=.03); M.box('leather', (0,Yb,1.38), (2*X+.4,.15,.15), bevel=.03); M.box('leather', (0,Yb+.06,.1), (2*X,.06,1.32), bevel=.01)
    ridge = Vector((0,-2.45,2.50))
    for s, (y1, z1) in ((1,(-1.08,1.72)),(-1,(-3.44,1.36))):
        for k in range(4):
            u0, u1 = k/4*.94, min(1, (k+1)/4+.05); at = lambda u, lift: (ridge.y+(y1-ridge.y)*u, ridge.z+(z1-ridge.z)*u+.05*sin(u*pi)+lift); hw = lambda u: X+.10+.32*u
            f = lambda i, j, u0=u0, u1=u1, k=k: Vector((-hw(u0+(u1-u0)*j)+2*hw(u0+(u1-u0)*j)*i, *[a+b for a, b in zip(at(u0+(u1-u0)*j+(.025*(-1)**round(i*30) if j == 1 else 0), .03+.075*j+.012*(-1)**round(i*30)), (0,0))]))
            sheet(M, ('tawny','gild')[k % 2], f, 30, 2, .06)
    M.tube('tawny', [(-X-.16,ridge.y,ridge.z+.02),(0,ridge.y,ridge.z-.01),(X+.16,ridge.y,ridge.z+.02)], .12, 10); [ring_(M, 'sail', (x,ridge.y,ridge.z), (1,0,0), .135, .028, 12, 5) for x in (-X*.9,-X*.3,X*.3,X*.9)]
    # to drink and to carry
    p = Vector((2.62,.55,.02)); M.box('marble', p, (.62,1.50,.42), taper=(1.10,1.05), bevel=.05); M.box('water', p+Vector((0,0,.33)), (.50,1.36,.105), bevel=0); [M.tube('gild', [p+Vector((s*.335,t*.76,.43)) for t in (-1,1)], .03, 6) for s in (-1,1)]
    for x, y, r in ((-2.42,1.50,.21),(-2.70,1.02,.19),(-2.18,1.00,.17)):
        c = Vector((x,y,.05)); M.lathe('white', c, [(r*.80,0),(r*1.04,r*1.75),(r*.90,r*1.75),(r*.86,r*1.45),(.02,r*1.45)], 18); [ring_(M, 'gild', c+Vector((0,0,z*r)), (0,0,1), r*(.82+.14*z), .022, 18, 5) for z in (.35,1.30)]; M.lathe('pearl', c, [(r*.89,r*1.52),(.02,r*1.58)], 18); M.tube('leather', [c+Vector((cos(k/8*pi)*r*1.0, .3*r*sin(k/8*pi), r*1.70+sin(k/8*pi)*r*.95)) for k in range(9)], .024, 6)
    t = .22
    flock(M, (.95,1.35,.06), 28, 1.75, t); flock(M, (-1.05,.25,.06), -68, 1.65, t); flock(M, (-.42,-.72,.09), 205, 1.0, t*.9); flock(M, (1.15,-.75,.08), 62, 1.70, t, True); flock(M, (-1.25,-2.0,.09), 20, 1.60, t, True, dict(band='tawny', fawn='russet'))
    daisies(M, g, [(2.75,1.9,.03),(2.55,2.15,.03),(-2.75,-.6,.03),(2.9,-1.2,.03)], 'petalwhite', .11)
@model
def bakehouse(M):
    """The house of bread: a white room under a dome of coral, its oven, and the vat where the grapes are trodden."""
    M.fine = .9; g = random.Random(6); plinth(M, 6, .22, 'concrete2'); M.floor = .45; c = Vector((-.62,-.95,.18)); R = 1.42
    M.lathe('white', c, [(R+.10,0),(R+.10,.16),(R,.22),(R-.02,1.40),(R+.05,1.50),(R+.12,1.56),(R+.12,1.66),(R-.05,1.70),(.02,1.70)], 40); ring_(M, 'gild', c+Vector((0,0,1.60)), (0,0,1), R+.13, .035, 40, 6); M.lathe('concrete2', c, [(R+.115,-.02),(R+.13,.02),(R+.13,.13),(R+.10,.17)], 40)
    M.lathe('sail', c+Vector((0,0,1.66)), [(R*.97*cos(k/12*pi/2)+.01, R*.90*sin(k/12*pi/2)) for k in range(13)], 40); [M.tube('gild', [c+Vector((cos(a)*(R*.98*cos(t)), sin(a)*(R*.98*cos(t)), 1.66+R*.91*sin(t))) for t in [k/10*pi/2 for k in range(11)]], .024, 5) for a in [k/8*tau+.2 for k in range(8)]]; M.ball('gild', c+Vector((0,0,2.98)), .13, seg=14); M.lathe('gild', c+Vector((0,0,3.05)), [(.05,0),(.02,.12),(.004,.17)], 8)
    # door and window look to the front
    d = c+Vector((-.42,R-.12,.0)); M.box('pit', d+Vector((0,.05,.04)), (.66,.20,.92), rot=(0,0,17), bevel=0); arch(M, 'marble', d+Vector((-.04,.20,.0)), .70, 1.26, .34, .13, 17, 8); M.poly('leather', [(-.33,0),(.33,0),(.33,.72),(.22,.94),(0,1.10),(-.22,.94),(-.33,.72)], .05, d+Vector((-.09,.27,.05)), (90,0,17), .01); M.ball('gild', d+Vector((.12,.35,.58)), .05, seg=8)
    a = 1.02; e = Vector((cos(a), sin(a), 0)); w = c+e*(R-.02); y = math.degrees(a)-90; M.box('panegold', w+Vector((0,0,.86)), (.52,.08,.44), rot=(0,0,y), bevel=0); arch(M, 'marble', w+Vector((0,0,.84)), .50, .68, .20, .09, y, 7); s = Vector((-e.y,e.x,0)); M.box('marble', w+e*.16+Vector((0,0,.72)), (.98,.46,.10), rot=(0,0,y), bevel=.025); [loaf(M, w+e*.20+s*k*.29+Vector((0,0,.82)), .125, y+70, long=1.2) for k in (-1,0,1)]
    # the oven, whose fire sinks when there is no work
    o = Vector((1.72,-.55,.18)); r = 1.02; M.lathe('concrete2', o, [(r+.08,0),(r+.08,.44),(r+.02,.50),(.02,.50)], 32); M.lathe('white', o+Vector((0,0,.48)), [(r*(1-(k/10)**2.6)**.5+.01, 1.20*k/10) for k in range(11)], 32); [ring_(M, 'copper', o+Vector((0,0,.48+1.20*t)), (0,0,1), r*(1-t**2.6)**.5+.012, .030, 32, 5) for t in (.28,.62)]
    M.lathe('copper', o+Vector((0,-.30,1.42)), [(.20,0),(.17,.40),(.25,.44),(.25,.56),(.15,.56),(.12,.42),(.02,.40)], 16)
    m = o+Vector((0,r-.10,.50)); M.box('concrete2', m+Vector((0,.10,-.50)), (1.0,.62,.50), bevel=.03); M.box('marble', m+Vector((0,.22,-.02)), (1.10,.80,.07), bevel=.02); arch(M, 'marble', m+Vector((0,.16,.05)), .66, .76, .40, .15, 0, 9); M.box('pit', m+Vector((0,.06,.05)), (.66,.16,.68), taper=(.35,1), bevel=0); M.box('glow', m+Vector((0,.13,.05)), (.62,.05,.26), bevel=0); tongues(M, m+Vector((0,.24,.05)), .19, .46, 9, 4, .62)
    loaf(M, m+Vector((-.38,.46,.05)), .13, 90, long=1.2); loaf(M, m+Vector((.38,.48,.05)), .13, 70, long=1.2)
    # the press: a beam that goes round over the grapes
    v = Vector((-1.92,1.62,.16)); r = .84; M.lathe('marble', v, [(r-.06,0),(r+.02,.06),(r-.02,.12),(r-.02,.46),(r+.05,.52),(r+.05,.60),(r-.12,.60),(r-.14,.36),(.02,.36)], 32); M.lathe('gut', v, [(r-.13,.50),(.02,.515)], 28); ring_(M, 'gild', v+Vector((0,0,.32)), (0,0,1), r-.01, .030, 32, 6); M.tube('gut', [v+Vector((.62,.60,.30)), v+Vector((.76,.74,.29)), v+Vector((.80,.78,.12))], .05, 7, .04); M.lathe('copper', v+Vector((.86,.84,.06)), [(.13,0),(.21,.16),(.17,.16),(.02,.12)], 16); M.lathe('gut', v+Vector((.86,.84,.06)), [(.18,.135),(.02,.14)], 14)
    M.lathe('gild', v, [(.075,.3),(.075,1.32),(.13,1.36),(.10,1.44),(.02,1.48)], 14); M.rig(8, tuple(v)); M.tube('leather', [v+Vector((-.98,0,1.20)), v+Vector((.98,0,1.20))], .055, 8); [M.ball('gild', v+Vector((k*.98,0,1.20)), .085, seg=10) for k in (-1,1)]; [M.tube('leather', [v+Vector((k*.42,0,1.18)), v+Vector((k*.42,0,.70))], .045, 6) or M.ball('leather', v+Vector((k*.42,0,.62)), .20, (1,1,.62), 14) for k in (-1,1)]; M.rig()
    [grapes(M, g, v+Vector((cos(k*2.1)*.52, sin(k*2.1)*.52, .64)), .14, .12, 8) for k in range(3)]
    # what comes in and what is kept
    sheaf(M, g, (-.42,1.42,.18), .98, (-.10,-.06,0)); sheaf(M, g, (-.12,1.80,.18), .88, (.12,.05,0)); jar(M, (2.42,1.62,.18), .25, .86, 'sail'); jar(M, (2.02,2.12,.18), .22, .70, 'copper'); jar(M, (2.52,2.24,.18), .18, .56, 'sea')
    basket(M, (1.42,2.28,.18), .27); [loaf(M, (1.42+x,2.28+q,.18+z), .13, t) for x, q, z, t in ((-.09,.03,.14,20),(.10,-.02,.15,80),(0,.0,.26,-30))]
@model
def table(M):
    """A table for eight (Psalm 23:5): linen on marble, cushions, light at the corners and a fig tree at each end. All that is eaten is the part `dishes`."""
    M.fine = 99; M.floor = .45; g = random.Random(8); X, Y, Z = 1.95, .56, .90
    for x in (-1.35,1.35): M.box('marble', (x,0,-.42), (.42,.78,1.22), taper=(.72,.86), bevel=.05); M.box('marble', (x,0,-.42), (.60,.96,.56), bevel=.04); ring_(M, 'gild', (x,0,.62), (1,0,0), .16, .030, 20, 6)
    M.tube('gild', [(-1.3,0,.34),(1.3,0,.34)], .05, 8); M.box('marble', (0,0,Z-.12), (2*X,2*Y,.12), bevel=.03); M.box('gild', (0,0,Z-.10), (2*X+.05,2*Y+.05,.045), bevel=.015)
    hang = lambda u: .24+.10*abs(sin(u*pi*6)); fall = lambda s: lambda u, v: Vector((-X*.93+2*X*.93*u, s*(Y+.045+.10*v*(.5+.5*sin(u*tau*11+.7))), Z+.028-hang(u)*v)); sheet(M, 'band', lambda u, v: Vector((-X*.93+2*X*.93*u, (2*v-1)*(Y+.045), Z+.012)), 24, 2, .018)
    for s in (-1,1): sheet(M, 'band', fall(s), 66, 2, .018); M.tube('sail', [fall(s)(k/66, 1.) for k in range(67)], .028, 4); [M.ball('gild', fall(s)((k+.5)/6, 1.)+Vector((0,0,-.045)), .040, (1,1,1.4), 8) for k in range(6)]
    sheet(M, 'sail', lambda u, v: Vector((-X-.02+(2*X+.04)*u, (2*v-1)*.21, Z+.032)), 8, 1, .014); [sheet(M, 'sail', lambda u, v, s=s: Vector((s*(X+.035+.03*v), (2*u-1)*.21, Z+.034-.44*v)), 4, 3, .016) for s in (-1,1)]; [M.tube('gild', [(s*(X+.075),(2*k/4-1)*.21,Z-.40),(s*(X+.075),(2*k/4-1)*.21,Z-.50)], .022, 5) for s in (-1,1) for k in range(5)]
    for s in (-1,1):   # benches, four cushions on each
        y = s*1.18; M.box('marble', (0,y,.30), (3.7,.46,.10), bevel=.03); M.box('gild', (0,y,.33), (3.74,.50,.035), bevel=.01); [M.box('marble', (x,y,-.42), (.26,.36,.74), taper=(.85,.95), bevel=.03) for x in (-1.5,0,1.5)]
        for k in range(4): x = -1.38+.92*k; M.box(('sail','lilac','peach','sea')[(k+(s > 0)*2) % 4], (x,y,.395), (.66,.46,.13), bevel=.06); [M.ball('gild', (x+a*.33,y+b*.22,.45), .035, seg=8) for a in (-1,1) for b in (-1,1)]
    for sx in (-1,1):
        p = Vector((sx*2.58,0,0)); M.lathe('concrete2' if sx < 0 else 'copper', p, [(.20,-.35),(.20,.04),(.31,.34),(.33,.46),(.30,.50),(.36,.54),(.36,.62),(.29,.62),(.27,.54),(.02,.54)], 24); ring_(M, 'gild', p+Vector((0,0,.40)), (0,0,1), .325, .024, 24, 6); M.lathe('leather', p, [(.28,.57),(.02,.60)], 16)
        T = []; r_ = random.Random(4+sx); limb(M, 'bark', [p+Vector((.05*sin(z*5+sx), .04*cos(z*4), z)) for z in (.5,.72,.95,1.16)], .062, .046, 7, .25, sx); [grow(M, 'bark', r_, p+Vector((.0,0,1.12)), Vector((cos(k*tau/3+sx)*.8, sin(k*tau/3+sx)*.8, .7)), .27, .034, 1, T, .3, .2, (2,2), .66, 4, 3, .1) for k in range(3)]; L = []
        for _ in range(330): o = Vector((r_.gauss(0,1), r_.gauss(0,1), r_.gauss(0,1))).normalized(); q = p+Vector((0,0,1.60))+Vector((o.x*.33, o.y*.42, o.z*.36))*r_.uniform(.65,1.05); q.x = sx*min(sx*q.x, 2.74); q.z = min(q.z, 1.99); L.append((q, o+Vector((-sx*.25,0,.25)), .20, .15, r_.random()*tau))
        leaves(M, 'frond', L); [M.ball('gut', p+Vector((cos(k*2.4+1)*.34, sin(k*2.4+1)*.42, 1.42+.09*k)), .062, (1,1,1.25), 8) for k in range(6)]
        for sy in (-1,1):   # a stand with three candles
            p = Vector((sx*2.42,sy*2.42,0)); M.lathe('marble', p, [(.27,-.40),(.27,.05),(.20,.10),(.20,.15),(.10,.20),(.02,.21)], 20); M.lathe('gild', p, [(.06,.18),(.085,.24),(.045,.30),(.04,.78),(.085,.84),(.045,.90),(.04,1.30),(.10,1.38),(.02,1.40)], 14); H = [(0,0,1.40,.34)]
            for s in (-1,1): M.tube('gild', [p+Vector((s*q*.7, -s*q*.7*sx*sy, z)) for q, z in ((.03,1.02),(.17,.98),(.29,1.08),(.32,1.26))], .034, 7); H.append((s*.224, -s*.224*sx*sy, 1.27, .24))
            for x, y, z, h in H: q = p+Vector((x,y,z)); M.lathe('gild', q, [(.03,-.03),(.105,.03),(.10,.05),(.02,.04)], 12); M.cyl('pearl', q+Vector((0,0,.03)), .048, h, seg=10, bevel=.008); M.lathe('halo', q+Vector((0,0,h+.04)), [(.004,0),(.034,.035),(.030,.075),(.004,.16)], 8)
    M.part('dishes', (0,0,Z+.03)); z = Z+.045
    for k in range(4):
        for s in (-1,1): x = -1.38+.92*k; M.lathe('white', (x,s*.38,z), [(.02,.0),(.09,.0),(.155,.030),(.145,.036),(.08,.014),(.02,.014)], 18); (loaf(M, (x,s*.38,z+.012), .072, 30*k, long=1.25) if (k+(s > 0)) % 2 else [M.ball(m, (x+cos(q)*.048, s*.38+sin(q)*.048, z+.055), .043, seg=8) for q, m in ((0,'scarlet'),(2.1,'duck'),(4.2,'bloom1'))]); q = (x+.24, s*.33, z); M.lathe('gild', q, [(.055,0),(.045,.014),(.016,.03),(.016,.08),(.052,.11),(.064,.17),(.052,.17),(.045,.14),(.02,.14)], 12); M.lathe('gut', q, [(.053,.155),(.01,.158)], 12)
    M.lathe('copper', (-.98,0,z), [(.24,0),(.31,.05),(.33,.10),(.29,.10),(.26,.05),(.02,.05)], 22); [loaf(M, (-.98+x,y,z+h), .115, t) for x, y, h, t in ((-.12,-.07,.05,15),(.10,-.08,.05,70),(.0,.10,.05,-20),(0,0,.16,40))]   # bread
    p = Vector((-.40,.02,z)); M.lathe('sea', p, [(.09,0),(.11,.02),(.165,.15),(.15,.26),(.07,.37),(.065,.42),(.10,.48),(.075,.48),(.045,.42),(.02,.42)], 20); ring_(M, 'gild', p+Vector((0,0,.17)), (0,0,1), .167, .016, 20, 5); M.tube('sea', [p+Vector((-q,0,h)) for q, h in ((.08,.45),(.20,.44),(.23,.32),(.15,.22))], .024, 7)   # wine
    p = Vector((.12,0,z)); M.lathe('white', p, [(.17,0),(.21,.02),(.24,.035),(.02,.03)], 22); [M.cyl('eye' if (i+j) % 3 else 'duck', p+Vector(((i+.5*(j % 2)-1.25)*.090, (j-1.5)*.078, .03)), .050, .075+.018*((i*2+j) % 3), seg=6, rot=(0,0,30), bevel=0) for j in range(4) for i in range(4-(j % 2))]   # a comb of honey
    p = Vector((.66,0,z)); M.lathe('marble', p, [(.08,0),(.10,.02),(.06,.05),(.17,.12),(.215,.19),(.195,.19),(.15,.13),(.02,.13)], 22); ring_(M, 'gild', p+Vector((0,0,.19)), (0,0,1), .205, .016, 22, 5); M.lathe('pearl', p, [(.19,.175),(.02,.18)], 20)   # milk
    p = Vector((1.18,0,z)); M.lathe('gild', p, [(.11,0),(.04,.03),(.04,.12),(.20,.15),(.25,.19),(.22,.19),(.02,.16)], 22); [grapes(M, g, p+Vector((cos(k*2.1)*.11, sin(k*2.1)*.11, .36)), .17, .085, 9) for k in range(3)]; [M.ball('duck', p+Vector((cos(k*2.1+1)*.15, sin(k*2.1+1)*.15, .23)), .058, seg=8) for k in range(3)]
    M.cur = M.parts['body']
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
