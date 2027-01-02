"""The scrolls in jars and what they lead to, see the part `scrolls`: python3 tools/blender/scrolls.py [name ...]
`scroll_jar` and `scroll_jar_open` stand in a heap of stones that reaches 0.4 m into the ground. `treasury` looks to +y and reaches 2.5 m down: its round
door is the part `stone`, which rolls to +x. `trophy_manna` is what comes home from it."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh  # noqa: F401  (bpy first: bmesh exists only once it is loaded)
import kit
from kit import Model
from camps import report
from eden import OUT, put, petal, ring_, sheet, leaves, fieldstone, spline
from temple import copies, face, rosette, lily
from mathutils import Vector, Matrix, noise
kit.COL.update(gilt=(.95,.55,.05), clod=(.3,.16,.08))
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f

# ---- the jar
SIDE = [(.17,0),(.215,.03),(.27,.15),(.305,.32),(.315,.47),(.305,.62),(.27,.74),(.195,.82),(.165,.85),(.17,.88),(.215,.905),(.20,.925)]
def radius(z):
    for (a, p), (b, q) in zip(SIDE, SIDE[1:]):
        if p <= z <= q: return a+(b-a)*(z-p)/max(q-p, 1e-6)
    return SIDE[-1][0]
def band(M, m, z0, z1, out=.006, seg=40):
    n = max(2, round((z1-z0)/.04)); M.lathe(m, (0,0,0), [(radius(z0)-.01,z0)]+[(radius(z0+(z1-z0)*i/n)+out, z0+(z1-z0)*i/n) for i in range(n+1)]+[(radius(z1)-.01,z1)], seg)
def uncap(M):
    """A lathe closes its ends. Inside a jar one must be able to look."""
    bm = M.cur['bm']; bmesh.ops.delete(bm, geom=[f for f in bm.faces if len(f.verts) == 40], context='FACES_ONLY')
def jar(M):
    """The jar alone, upright about 0: clay, a broad band of gold between two of scarlet, three lugs."""
    M.lathe('clay', (0,0,0), SIDE, 40, wild=.004, grain=7)
    band(M, 'gilt', .43, .59, .010); [band(M, 'scarlet', a, b, .008) for a, b in ((.355,.43),(.59,.665))]; [band(M, 'clayslip', a, b, .012) for a, b in ((.34,.355),(.665,.68),(.20,.23))]
    for k in range(14):   # points of scarlet that hang from the lower band
        a = k*tau/14; P = [Vector((cos(a+d)*(radius(z)+.008), sin(a+d)*(radius(z)+.008), z)) for d, z in ((-.13,.338),(.13,.338),(0,.25))]; bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in P]); bm.normal_update()
        if bm.faces[:][0].normal.dot(P[0]) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        put(M, 'scarlet', bm, False)
    for k in range(14): a = (k+.5)*tau/14; M.ball('scarlet', (cos(a)*(radius(.51)+.012), sin(a)*(radius(.51)+.012), .51), .030, (1,1,1.1), 8)
    for k in range(3):
        a = k*tau/3+.5; o = Vector((cos(a), sin(a), 0)); M.tube('clayslip', [o*(radius(z)+q)+Vector((0,0,z)) for q, z in ((-.01,.69),(.055,.71),(.065,.755),(.04,.79),(-.01,.80))], .024, 8)
    uncap(M)
LID = [(.232,0),(.236,.028),(.205,.082),(.145,.128),(.090,.148),(.088,.180),(.074,.190),(.060,.178),(.002,.176)]
def lid(M, at=(0,0,0), rot=(0,0,0)):
    """A bowl upside down: its foot is the knob. It has an inside, for it is seen when it leans."""
    M.lathe('clay', at, LID+[], 32, rot=rot); M.lathe('claycrack', at, [(.002,.132),(.085,.125),(.150,.092),(.205,.030),(.215,-.002),(.232,0)], 32, rot=rot)
    for z, m in ((.050,'gilt'),(.090,'scarlet')): r = .225 if z < .06 else .198; M.lathe(m, at, [(r-.01,z-.014),(r+.006,z-.012),(r-.012,z+.014),(r-.03,z+.012)], 32, rot=rot)
def turn(M, T):
    """Moves all that the part holds by now."""
    M.cur['bm'].transform(T)
def heap(M, seed, stones):
    """Dust drifted against the foot, and stones that hold it. It goes 0.4 down, so that it stands on any ground."""
    bm = bmesh.new(); n = 36; R = []
    for r, z in ((.66,-.40),(.64,-.10),(.54,-.012),(.42,.040),(.31,.090),(.20,.115),(.02,.12)):
        ring = []
        for i in range(n): a = i/n*tau; k = 1+.20*noise.noise(Vector((cos(a)*1.7+seed, sin(a)*1.7, z*2))); ring.append(bm.verts.new((cos(a)*r*k, sin(a)*r*k, z+.018*noise.noise(Vector((cos(a)*r*7, sin(a)*r*7, seed))))))
        R.append(ring)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i])) for i in range(n)]
    bm.faces.new(R[-1]); put(M, 'clod', bm)
    for i, (x, y, z, r, m) in enumerate(stones): fieldstone(M, m, (x,y,z), r, (1.15,1,.82), seed*7+i, i*1.7)
    g = random.Random(seed); L = []
    for _ in range(46):
        a = g.choice((2.4, 3.9, 5.6))+g.uniform(-.35,.35); r = g.uniform(.38,.52); p = Vector((cos(a)*r, sin(a)*r, .02)); L.append((p, Vector((cos(a)*.3+g.uniform(-.4,.4), sin(a)*.3+g.uniform(-.4,.4), 1)), g.uniform(.12,.24), .028, g.random()*tau))
    leaves(M, 'bough', L)
STONES = [(.40,.16,.02,.17,'stone'),(.22,-.36,.06,.19,'rock'),(-.38,-.20,.03,.20,'stone'),(-.34,.27,-.01,.14,'rock'),(.02,.43,-.02,.10,'stone'),(.50,-.18,-.04,.10,'rock'),(-.54,.04,-.04,.09,'stone')]
TILT = Matrix.Translation((0,0,.06)) @ Matrix.Rotation(math.radians(7), 4, 'Y') @ Matrix.Rotation(math.radians(4), 4, 'X')

@model
def scroll_jar(M):
    """About 1.1 m: sealed with pitch and tied with a cord, a signet of gold on the knot."""
    M.fine = 9; M.floor = .55; M.grime = .8
    jar(M); lid(M, (0,0,.915))
    ring_(M, 'claycrack', (0,0,.915), (0,0,1), .220, .022, 36, 7)   # the pitch, which has run a little
    for a, l in ((.6,.055),(1.9,.035),(2.9,.07),(4.4,.045),(5.5,.03)): M.tube('claycrack', [(cos(a)*.222, sin(a)*.222, .915), (cos(a)*(radius(.89)+.012), sin(a)*(radius(.89)+.012), .915-l)], .020, 7, .010)
    ring_(M, 'wool', (0,0,.845), (0,0,1), .180, .014, 36, 6)
    Q = ((.182,.845),(.240,.910),(.232,.950),(.208,1.000),(.150,1.050),(.094,1.080),(.066,1.103),(0,1.106))
    for a in (pi*.5+.15, pi*.5+.15+pi/2):
        d = Vector((cos(a), sin(a), 0)); M.tube('wool', spline([d*q+Vector((0,0,z)) for q, z in Q]+[-d*q+Vector((0,0,z)) for q, z in Q[-2::-1]], 3), .012, 6)
    M.ball('claycrack', (0,0,1.098), .050, (1,1,.55), 14); M.lathe('gild', (0,0,1.117), [(.030,0),(.027,.010),(.002,.012)], 14)
    for s in (-1,1): M.tube('wool', [(s*.02,.18,.845),(s*.05,.265,.77),(s*.07,.320,.68)], .010, 6); M.ball('scarlet', (s*.072,.325,.665), .022, (1,1,1.4), 8)
    turn(M, TILT); heap(M, 3, STONES)

@model
def scroll_jar_open(M):
    """The same, broken open: the lid leans against it, the mouth is dark, linen hangs out."""
    M.fine = 9; M.floor = .5; M.grime = .8
    jar(M)
    M.lathe('claycrack', (0,0,0), [(.20,.925),(.170,.922),(.150,.88),(.145,.84),(.200,.76),(.230,.66)], 40); uncap(M); M.lathe('hollow', (0,0,0), [(.232,.665),(.002,.66)], 40)
    ring_(M, 'wool', (0,0,.845), (0,0,1), .180, .014, 36, 6)
    for a in (0.3, 1.0, 2.2, 3.4, 5.1): M.ball('claycrack', (cos(a)*.205, sin(a)*.205, .918), .022, (1.3,1.3,.6), 8)   # what is left of the pitch
    for a, b in ((-.6,.62),(3.4,.55)): M.tube('wool', [(cos(a)*.185, sin(a)*.185, .845),(cos(a)*.27, sin(a)*.27, .77),(cos(a+.1)*.33, sin(a+.1)*.33, b)], .011, 6, .008)
    # the linen: out of the dark, over the lip and down the front, with stripes of blue
    P = spline([(0,.02,.78),(0,.10,.90),(0,.19,.955),(0,.262,.90),(0,.268,.80),(0,.338,.66),(0,.368,.52),(0,.378,.38)], 6)
    def cloth(u, v):
        k = v*(len(P)-1); i = min(int(k), len(P)-2); p = P[i].lerp(P[i+1], k-i); w = .045+.070*v; return p+Vector(((u-.5)*2*w+.025*sin(v*5), .018*sin(u*15+v*3)*v-((u-.5)*2)**2*w*w*1.4, .012*sin(u*9)*v))
    sheet(M, 'white', cloth, 12, 40, .012)
    for a, b in ((.80,.835),(.885,.905)): sheet(M, 'sea', lambda u, v, a=a, b=b: cloth(u, a+(b-a)*v)+Vector((0,.010,0)), 12, 2, .004)
    for i in range(12): u = (i+.5)/12; p = cloth(u, 1); M.tube('white', [p, p+Vector((.008*sin(i*2.2),.006,-.06-.02*(i%3)))], .006, 4)
    turn(M, TILT)
    lid(M, (.475,.13,.20), (0,-62,12))
    heap(M, 3, STONES)

# ---- the treasury
F, CY, RX, RY, ZL, H = 1.0, -.55, 3.55, 2.45, -2.5, 6.7     # the face of the rock, and the mound behind it: middle, half sizes, foot and height
DOOR, SILL, TOP = .85, .12, 2.12   # half the way in, and its height
R, ZC, AT, ROLL = 1.42, 1.22, F+.20, 2.3   # the millstone: radius, height of its middle, its plane, how far it rolls
def sq(v, e=.55): return math.copysign(abs(v)**e, v)
def thick(z): h = min(max((z-ZL)/H, 0), 1); return max(1-h**4.5, 0)**(1/2.6)
def half(z):
    """How wide the rock is where it was cut back to its face."""
    f = max(thick(z), .02); s = min((F-CY)/(RY*f), 1)**(1/.55); return RX*f*math.sqrt(max(1-s*s, 0))**.55
def rough(p, k, s=1.6): return k*(noise.noise(p*s)+.5*noise.noise(p*s*2.7+Vector((3,1,2))))
def mound(M):
    bm = bmesh.new(); n, m = 44, 22; L = []
    for j in range(m+1):
        z = ZL+H*(j/m); f = max(thick(z), .10); ring = []
        for i in range(n):
            a = i/n*tau; p = Vector((RX*f*sq(cos(a)), CY+RY*f*sq(sin(a)), z)); d = Vector((p.x/RX, (p.y-CY)/RY, .15)).normalized(); q = p+d*(rough(p, .26, 1.1)+.10*noise.cell(p*1.9)); q.z += rough(p+Vector((9,9,9)), .12)
            ring.append(bm.verts.new(q))
        L.append(ring)
    for a, b in zip(L, L[1:]): [bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i])) for i in range(n)]
    bm.faces.new(L[-1])
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(0,F-.06,0), plane_no=(0,1,0), clear_outer=True); put(M, 'rock', bm, False)
def rockface(M):
    """The face, hewn flat but not smooth, with the way in left open."""
    bm = bmesh.new(); zs = [-.6, SILL, .5, .9, 1.3, 1.7, TOP, 2.45, 2.75, 3.05, 3.4, 3.65, 3.9]; G = []
    for z in zs:
        w = half(z)+.22; X = [-w+(w-DOOR-.25)*i/7 for i in range(7)]+[-DOOR-.25+i*(DOOR+.25)*2/8 for i in range(9)]+[DOOR+.25+(w-DOOR-.25)*i/7 for i in range(1, 8)]; X[11], X[11+4], X[11-4] = 0, DOOR, -DOOR; X[7], X[15] = -DOOR-.25, DOOR+.25
        X = [-w+(w-DOOR)*i/8 for i in range(8)]+[-DOOR+2*DOOR*i/6 for i in range(7)]+[DOOR+(w-DOOR)*i/8 for i in range(1, 9)]
        G.append([bm.verts.new((x, F-.05-abs(rough(Vector((x, 0, z)), .13, 1.4)) if abs(x) > DOOR+.1 or z > TOP+.1 else F-.05, z+(rough(Vector((x,5,z)), .05) if z not in (SILL, TOP) else 0))) for x in X])
    for j, (a, b) in enumerate(zip(G, G[1:])):
        for i in range(len(a)-1):
            if 8 <= i < 14 and SILL <= zs[j] < TOP: continue
            bm.faces.new((a[i+1], a[i], b[i], b[i+1]))
    bm.normal_update(); put(M, 'stone', bm, False)
def doorway(M):
    for s in (-1,1):
        for k, (z0, z1) in enumerate(((SILL,.80),(.81,1.46),(1.47,TOP))): M.box('concrete2', (s*(DOOR+.14),F-.18,z0), (.30,.44,z1-z0), bevel=.035)
    M.box('concrete2', (0,F-.18,TOP), (2*DOOR+.66,.44,.30), bevel=.04); M.box('stone', (0,F-.14,-.5), (2*DOOR+.66,.36,.5+SILL), bevel=.03)
    rosette(M, face((0,F+.04,0), (0,1,0)), 0, TOP+.15, .13)
def niche(M):
    """What one sees when the stone has rolled: a small lit room with vessels, coins and a chest."""
    y0, y1, w, h = F-1.65, F-.38, 1.18, 2.36
    def quad(m, P, towards):
        bm = bmesh.new(); f = bm.faces.new([bm.verts.new(p) for p in P]); f.normal_update()
        if f.normal.dot(towards) < 0: f.normal_flip()
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True); put(M, m, bm, False)
    quad('dawn', [(-w,y0,0),(w,y0,0),(w,y0,h),(-w,y0,h)], Vector((0,1,0)))
    for s in (-1,1): quad('dawn', [(s*w,y0,0),(s*w,y1,0),(s*w,y1,h),(s*w,y0,h)], Vector((-s,0,0))); quad('stone', [(s*w,y1,0),(s*DOOR,y1,0),(s*DOOR,y1,h),(s*w,y1,h)], Vector((0,-1,0)))
    quad('concrete2', [(-w,y0,h),(w,y0,h),(w,y1,h),(-w,y1,h)], Vector((0,0,-1))); quad('concrete2', [(-w,y0,SILL),(w,y0,SILL),(w,F-.3,SILL),(-w,F-.3,SILL)], Vector((0,0,1)))
    for s in (-1,1): M.box('marble', (s*(w-.09),y0+.09,SILL), (.18,.18,h-SILL-.14), bevel=.02); M.box('gild', (s*(w-.09),y0+.11,h-.26), (.24,.24,.10), bevel=.02)
    M.box('gild', (0,y0+.05,h-.13), (2*w,.10,.09), bevel=.01)
    # a shelf of stone at the back, with the vessels
    M.box('marble', (0,y0+.20,.95), (2*w-.04,.40,.09), bevel=.02); [M.box('marble', (s*.80,y0+.16,SILL), (.14,.28,.85), bevel=.02) for s in (-1,1)]
    def vessel(x, y, z, k, kind, m='gilt'):
        P = [[(.15,0),(.16,.03),(.05,.07),(.04,.19),(.14,.28),(.17,.44),(.145,.44),(.12,.32),(.002,.28)],   # a cup
             [(.09,0),(.11,.03),(.08,.06),(.19,.17),(.20,.28),(.13,.40),(.055,.47),(.05,.57),(.09,.62),(.06,.62),(.002,.60)],   # a jug
             [(.10,0),(.12,.02),(.09,.05),(.26,.14),(.29,.22),(.26,.22),(.22,.17),(.002,.15)]][kind]   # a bowl
        M.lathe(m, (x,y,z), [(r*k, q*k) for r, q in P], 12)
        if kind == 1: M.tube(m, [(x+dx*k, y, z+q*k) for dx, q in ((.06,.56),(.17,.55),(.21,.42),(.18,.28))], .022*k, 6)
    for x, k, kind in ((-.82,.80,1),(-.48,.72,0),(-.12,.95,1),(.26,.60,2),(.60,.82,0),(.90,.68,1)): vessel(x, y0+.22, 1.04, k, kind)
    M.lathe('gild', (0,y0+.03,1.72), [(.34,0),(.36,.015),(.31,.03),(.26,.02),(.10,.045),(.002,.05)], 28, rot=(-90,0,0))   # a shield on the wall (1 Kings 10:17)
    for s in (-1,1): M.tube('gild', [(s*.70,y0+.03,1.45),(s*.70,y0+.14,1.55),(s*.70,y0+.14,1.70)], .020, 6); M.lathe('gild', (s*.70,y0+.14,1.68), [(.02,0),(.10,.05),(.11,.08),(.002,.07)], 12); M.lathe('glow', (s*.70,y0+.14,1.75), [(.025,0),(.055,.06),(.035,.14),(.004,.24)], 8)
    g = random.Random(8)
    def heap_(x, y, z, r, q):
        M.lathe('gilt', (x,y,z), [(r,0),(r*.82,q*.34),(r*.45,q*.76),(r*.12,q*.96),(.002,q)], 12, wild=r*.07, grain=14)
        for _ in range(int(r*70)):
            a = g.random()*tau; u = g.random()**.6; rr = r*u*1.05; zz = z+q*(1-u)*.98+.012; M.cyl('gild' if g.random() < .6 else 'gold', (x+cos(a)*rr, y+sin(a)*rr, zz), .050, .014, seg=5, rot=(g.uniform(-28,28), g.uniform(-28,28), 0), bevel=0)
    heap_(-.62, F-.95, SILL, .46, .42); heap_(.02, F-1.12, SILL, .30, .26); heap_(-.20, F-.62, SILL, .20, .14)
    # the chest, its lid thrown back
    x, y = .55, F-.90
    M.box('leather', (x,y,SILL), (.72,.46,.40), bevel=.04); [M.box('gild', (x+s*.25,y,SILL), (.07,.49,.42), bevel=.008) for s in (-1,1)]; M.box('gild', (x,y+.232,SILL+.20), (.12,.03,.14), bevel=.008)
    M.box('leather', (x,y-.33,SILL+.38), (.72,.10,.42), rot=(14,0,0), bevel=.04); [M.box('gild', (x+s*.25,y-.33,SILL+.38), (.07,.13,.43), rot=(14,0,0), bevel=.008) for s in (-1,1)]
    heap_(x, y, SILL+.38, .24, .17); [M.ball(m, (x+dx, y+dy, SILL+q), .045, seg=10) for m, dx, dy, q in (('glowblue',-.10,.06,.55),('scarlet',.11,.02,.54),('stem',.02,-.07,.57))]
    vessel(.90, F-.62, SILL, .80, 1); vessel(-.95, F-.55, SILL, .62, 0)
    for i in range(14): M.cyl('gold', (g.uniform(-.8,.95), F-g.uniform(.45,.75), SILL+.005), .048, .016, seg=5, bevel=0)
def column(M):
    """A pillar of the porch: flutes, a net of gold, two rows of pomegranates and lily work (1 Kings 7:18-22). 3 m."""
    M.box('marble', (0,0,0), (.66,.66,.16), bevel=.03); M.lathe('gild', (0,0,.14), [(.29,0),(.30,.05),(.24,.11),(.26,.14),(.22,.20)], 18)
    M.lathe('marble', (0,0,.32), [(.215,0),(.212,.3),(.185,1.95)], 20, lobes=10, depth=.07)
    M.lathe('gild', (0,0,2.25), [(.19,0),(.235,.03),(.235,.09),(.19,.11)], 18); M.lathe('gild', (0,0,2.36), [(.19,0),(.235,.10),(.25,.22),(.23,.34),(.27,.44),(.31,.50)], 18)
    for h, r, o in ((2.34,.245,0),(2.82,.29,.5)):
        for k in range(8): a = (k+o)*tau/8; M.ball('scarlet', (cos(a)*r, sin(a)*r, h), .064, seg=6)
    for k in range(6): a = k*tau/6; o = Vector((cos(a), sin(a), 0)); petal(M, 'gild' if k % 2 else 'white', o*.22+Vector((0,0,2.66)), o*.55+Vector((0,0,1)), Vector((0,0,.7))-o, .48, .30, .25, .75, .35, 3, 2, .022)
    M.box('marble', (0,0,2.90), (.70,.70,.12), bevel=.03)
def porch(M):
    y = F+.73; copies(M, lambda: column(M), [(s*1.50,y,0) for s in (-1,1)])
    M.box('marble', (0,F+.45,3.02), (4.0,1.04,.40), bevel=.05); M.box('gild', (0,F+.45,3.42), (4.1,1.14,.08), bevel=.02); M.box('stone', (0,F+.40,3.50), (3.8,.96,.22), bevel=.07)
    for i in range(13):   # pomegranates hang under the edge, but not where the pillars are
        x = -1.80+.30*i
        if .95 < abs(x) < 1.95: continue
        M.tube('gild', [(x,F+.90,3.02),(x,F+.90,2.96)], .014, 5); M.ball('scarlet', (x,F+.90,2.88), .085, (1,1,1.05), 8); M.lathe('gild', (x,F+.90,2.755), [(.045,0),(.025,.02),(.030,.05)], 6)
    at = face((0,F+.97,0), (0,1,0))
    for i in range(7):
        x = -1.53+.51*i; rosette(M, at, x, 3.22, .15, 0, 'gild' if i % 2 else 'white')
        if i < 6: panel_lily(M, x+.255, F+.99, 3.07)
    for s in (-1,1): lily(M, s*1.78, F+.78, 3.70, .24)
def panel_lily(M, x, y, z):
    """A lily in low relief on the frieze: a stalk and three petals."""
    M.tube('gild', [(x,y,z),(x,y,z+.17)], .012, 5)
    for a in (-48,0,48): d = Vector((sin(math.radians(a)), 0, cos(math.radians(a)))); petal(M, 'gild', Vector((x,y,z+.15)), d, Vector((0,1,0)), .15 if a else .18, .055, .2, .3 if a else 0, .3, 3, 2, .012)
def groove(M):
    """The channel the stone rolls in: a kerb behind and one before."""
    for x0, x1 in ((-1.50,-.20),(-.19,1.20),(1.21,2.50),(2.51,3.72)): M.box('stone', ((x0+x1)/2,AT+.245,-.5), (x1-x0,.15,.58), bevel=.03)
    M.box('concrete2', (1.11,AT,-.6), (5.22,.36,.40), bevel=0); M.box('stone', (3.80,AT+.02,-.5), (.20,.62,.72), bevel=.05)
    fieldstone(M, 'stone', (-1.66,AT+.04,.10), .24, (1,1,.8), 4, .5)
def around(M):
    """Boulders, moss and grass, so that the hewn part comes out of the hill."""
    rocks = ((-3.05,.55,.10,.80),(-2.45,1.15,-.20,.55),(-1.95,1.55,-.14,.30),(-3.30,-.70,.60,.85),(-2.95,-1.90,-.30,.80),(3.55,.15,.05,.72),(3.40,-1.30,.50,.90),(2.40,-2.50,-.20,.85),(-.90,-2.75,.30,.95),(.80,-2.70,-.60,.90),
        (-2.55,.40,2.55,.66),(2.90,.10,2.85,.60),(-1.70,.35,3.75,.60),(-.45,.20,4.00,.52),(.80,.30,3.95,.58),(1.95,.20,3.70,.55),(-1.00,-1.00,4.00,.70),(1.30,-.90,3.95,.75),(3.90,.90,-.35,.45),(-3.75,.95,-.30,.42))
    for i, (x, y, z, r) in enumerate(rocks): fieldstone(M, 'rock' if i % 4 else 'stone', (x,y,z), r, (1.15,1.0 if y < .5 else .8,.80), 11+i, i*.9, .25, 3 if i == 0 else 2)
    g = random.Random(5); L = []; G = []
    for x, y, z, rx, ry, n in ((-2.55,.55,3.05,.5,.35,90),(2.85,.25,3.35,.45,.3,80),(-.45,.15,4.38,.6,.45,100),(1.45,-.45,4.45,.6,.5,90),(-3.1,.45,.82,.45,.35,60),(3.55,.05,.68,.4,.35,60),(-1.9,.1,4.2,.4,.4,60)):
        for _ in range(n*9//20): p = Vector((x+g.gauss(0,rx*.45), y+g.gauss(0,ry*.45), z+g.gauss(0,.05))); L.append((p, Vector((g.uniform(-1,1), g.uniform(-1,1), g.uniform(.1,.7))), g.uniform(.12,.20), .09, g.random()*tau))
    leaves(M, 'bough', L)
    for x, y in ((-1.62,F+.50),(-3.35,1.25),(-2.0,1.85),(3.95,F+.55),(3.3,1.55),(-3.6,.2),(1.95,F+.75)):
        for _ in range(7): G.append((Vector((x+g.gauss(0,.10), y+g.gauss(0,.08), 0)), Vector((g.gauss(0,.35), g.gauss(0,.35), 1)), g.uniform(.20,.42), .040, g.random()*tau))
    leaves(M, 'bough', G)
    for x, z, n in ((-1.95,3.55,7),(1.6,3.62,5),(2.35,2.95,8)):   # what hangs down over the edge
        P = [Vector((x,F+.02,z))]
        for k in range(n): P.append(Vector((x+.08*sin(k*1.9), F+.05+.03*sin(k), z-.16*(k+1))))
        M.tube('twig', P, .014, 5, .006); leaves(M, 'bough', [(p, Vector((g.uniform(-1,1), .8, g.uniform(-.6,.2))), .13, .085, g.random()*tau) for p in P for _ in range(2)])
def millstone(M):
    M.part('stone', (0,AT,ZC), fine=9)
    M.lathe('stone', (0,AT-.14,ZC), [(.13,0),(1.34,0),(R,.07),(R,.21),(1.34,.28),(1.17,.28),(1.13,.235),(1.02,.235),(.98,.265),(.34,.265),(.30,.32),(.17,.32),(.13,.27),(.13,0)], 40, rot=(-90,0,0))
    M.lathe('scarlet', (0,AT-.14,ZC), [(.002,.20),(.17,.20),(.19,.335),(.10,.36),(.002,.37)], 20, rot=(-90,0,0))
    for r, k, m in ((1.245,.030,'gilt'),(1.10,.018,'scarlet'),(.32,.026,'gilt')): ring_(M, m, (0,AT+(.14 if r > .5 else .18),ZC), (0,1,0), r, k, 28, 4)
    at = face((0,AT+.12,0), (0,1,0))
    for k in range(8):
        a = k*tau/8+.2; o = Vector((cos(a), 0, sin(a))); M.tube('concrete2', [(o.x*.42, AT+.125, ZC+o.z*.42), (o.x*.90, AT+.125, ZC+o.z*.90)], .022, 6); rosette(M, at, cos(a+tau/16)*.68, ZC+sin(a+tau/16)*.68, .11, 0, 'gild')

@model
def treasury(M):
    """7.5 wide, 5 deep, 4.5 high."""
    M.fine = 9; M.floor = .45; M.grime = .8
    mound(M); rockface(M); doorway(M); niche(M); porch(M); groove(M); around(M); millstone(M)

# ---- what comes home
@model
def trophy_manna(M):
    """The golden pot of manna (Exodus 16:33) on its stand of acacia wood, with the rings and staves to carry it. 1.9 m."""
    M.fine = 9; M.floor = .55; M.grime = .7
    M.box('marble', (0,0,0), (1.56,1.56,.12), bevel=.035); M.box('stone', (0,0,.11), (1.30,1.30,.09), bevel=.03)
    for sx in (-1,1):
        for sy in (-1,1):
            x, y = sx*.46, sy*.46; M.lathe('gild', (x,y,.19), [(.10,0),(.11,.04),(.07,.09),(.075,.11)], 12); M.tube('leather', spline([(x,y,.27),(x*1.04,y*1.04,.42),(x*.90,y*.90,.62),(x,y,.82)], 4), .062, 10)
            M.ball('gild', (x*.99,y*.99,.52), .078, (1,1,.6), 10)
    for s in (-1,1):
        for x, y, w, d in ((0,s*.45,.86,.07),(s*.45,0,.07,.86)): M.box('leather', (x,y,.34), (w,d,.08), bevel=.015)
        ring_(M, 'gild', (s*.56,.38,.76), (0,1,0), .065, .018, 16, 6); ring_(M, 'gild', (s*.56,-.38,.76), (0,1,0), .065, .018, 16, 6); M.tube('leather', [(s*.56,-.86,.76),(s*.56,.86,.76)], .035, 10); [M.ball('gild', (s*.56,t,.76), .055, seg=10) for t in (-.87,.87)]
    M.box('leather', (0,0,.80), (1.10,1.10,.11), bevel=.02); M.box('gild', (0,0,.875), (1.18,1.18,.05), bevel=.012); M.box('sail', (0,0,.915), (.98,.98,.02), bevel=.006)
    for i in range(7):   # a fringe of scarlet and gold bells of pomegranate
        t = -.45+.15*i
        for x, y in ((t,.57),(t,-.57),(.57,t),(-.57,t)): M.ball('scarlet', (x,y,.785), .038, (1,1,1.15), 8); M.tube('gild', [(x,y,.85),(x,y,.81)], .010, 4)
    z = .93
    M.lathe('gold', (0,0,z), [(.20,0),(.23,.03),(.13,.07),(.12,.10),(.24,.14),(.38,.24),(.445,.37),(.43,.47),(.36,.56),(.265,.62),(.25,.66),(.31,.72),(.33,.74),(.28,.74),(.22,.68),(.002,.66)], 40)
    for q, r, k in ((.37,.446,.022),(.56,.362,.018),(.10,.125,.020)): ring_(M, 'gild', (0,0,z+q), (0,0,1), r, k, 40, 6)
    for k in range(12): a = k*tau/12; M.ball(('white','glowblue','white','scarlet')[k % 4], (cos(a)*.428, sin(a)*.428, z+.455), .030, seg=8)
    for k in range(24): a = k*tau/24; o = Vector((cos(a), sin(a), 0)); petal(M, 'gild', o*.325+Vector((0,0,z+.19)), o*.55+Vector((0,0,.8)), o, .17, .085, .2, .25, .4, 3, 2, .008)
    for s in (-1,1): M.tube('gild', spline([(s*q, 0, z+h) for q, h in ((.27,.66),(.43,.72),(.60,.62),(.585,.44),(.42,.34))], 5), .038, 10); M.ball('gild', (s*.45,0,z+.345), .058, seg=10)
    # the manna: like coriander seed, white, heaped over the rim
    M.lathe('dawn', (0,0,z+.66), [(.285,0),(.27,.085),(.20,.155),(.10,.195),(.002,.205)], 24)
    g = random.Random(3)
    for _ in range(170):
        a = g.random()*tau; u = math.sqrt(g.random()); r = .30*u; M.ball('white' if g.random() < .7 else 'dawn', (cos(a)*r, sin(a)*r, z+.73+.15*(1-u*u)+g.uniform(-.005,.012)), g.uniform(.022,.034), seg=6)
    for i in range(34): a = g.uniform(.6,2.6); r = g.uniform(.20,.52); M.ball('white', (cos(a)*r*1.1, sin(a)*r, .937), g.uniform(.018,.028), (1,1,.7), 6)
    # the lid, raised and a little to one side, on the heap
    T = Matrix.Translation((0,-.05,z+.925)) @ Matrix.Rotation(math.radians(17), 4, 'X'); R = (17,0,0); at = tuple(T.translation)
    M.lathe('gold', at, [(.002,-.012),(.30,-.012),(.345,0),(.34,.03),(.29,.045),(.24,.10),(.13,.14),(.05,.15),(.045,.165),(.002,.166)], 36, rot=R)
    ring_(M, 'gild', T @ Vector((0,0,.015)), T.to_3x3() @ Vector((0,0,1)), .345, .020, 36, 6)
    k = T @ Vector((0,0,.165)); M.lathe('gild', tuple(k), [(.035,0),(.075,.045),(.070,.085),(.030,.105),(.040,.13),(.015,.115)], 12, rot=R)

if __name__ == '__main__':
    for n in ([k for k in REG if k in sys.argv[1:]] or REG):
        random.seed(4); M = Model(n); REG[n](M); report(M, OUT)
