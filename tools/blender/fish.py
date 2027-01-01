"""What swims in the rivers and lakes, and what one catches it with. Same use as eden.py: python tools/blender/fish.py [name ...]
A fish looks along x. shaders/fish.gdshader bends it by its place along x, so `fish` is one part, 0.7 m long, its middle at 0."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import kit, bmesh
from kit import Model
from mathutils import Vector, Matrix
from eden import OUT, put, sheet, _boat
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f

BODY = [(.300,.012,.012,.010),(.275,.040,.034,.030),(.225,.075,.060,.046),(.150,.112,.088,.058),(.060,.128,.104,.060),(-.040,.112,.094,.052),(-.130,.078,.066,.036),(-.200,.044,.040,.020),(-.235,.036,.034,.012)]   # x, how high and how deep it is there, half as wide
def _fish(M, X=Matrix.Identity(4), back='sea', belly='pearl', fin='sea', eye='pupil', seg=14):
    """A tilapia out of the sea of Galilee: high, flat, with one long fin along its back."""
    for m, a0, a1 in ((back, -.12, pi+.12), (belly, pi+.12, tau-.12)):
        bm = bmesh.new(); n = seg//2; R = []
        for x, up, low, w in BODY:
            R.append([bm.verts.new(X @ Vector((x, w*cos(a), (up if sin(a) > 0 else low)*sin(a)))) for a in [a0+(a1-a0)*i/n for i in range(n+1)]])
        for p, q in zip(R, R[1:]): [bm.faces.new((p[i], p[i+1], q[i+1], q[i])) for i in range(n)]
        put(M, m, bm)
    P = lambda *q: X @ Vector(q); z = lambda x: next(a[1]+(b[1]-a[1])*(a[0]-x)/(a[0]-b[0]) for a, b in zip(BODY, BODY[1:]) if a[0] >= x >= b[0])
    sheet(M, fin, lambda u, v: P(.17-.35*u-.06*v*u, 0, z(.17-.35*u)-.012+v*(.016+.062*sin(pi*u**.8)*(1-.25*u))), 16, 2, .007)            # along the back
    sheet(M, fin, lambda u, v: P(-.10-.09*u-.05*v, 0, -.070+.028*u-v*.055*sin(pi*(.15+.75*u))), 5, 2, .008)                                             # below
    sheet(M, fin, lambda u, v: P(-.225-.135*u*(1-.30*(1-abs(2*v-1)**2)), 0, (2*v-1)*(.036+.088*u)), 5, 8, .008)                                         # tail
    for s in (-1, 1):
        sheet(M, fin, lambda u, v, s=s: P(.13-.11*u, s*(.052+.040*u), -.018-.045*u+(v-.5)*(.022+.050*u)), 4, 3, .006); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=.013)
        bmesh.ops.transform(bm, matrix=X @ Matrix.Translation((.232, s*.040, .022)) @ Matrix.Diagonal((1, .5, 1, 1)), verts=bm.verts); put(M, eye, bm)
@model
def fish(M): _fish(M)
@model
def draught(M):   # two of them, laid head to tail on the leaf, as they go down a stream
    _boat(M)
    for y, turn, up in ((-.13, 8, .02), (.14, 187, .03)):
        _fish(M, Matrix.Translation((0, y, .055+up)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Rotation(math.radians(78), 4, 'X') @ Matrix.Diagonal((1.15, 1.15, 1.15, 1)), 'white', 'white', 'dark', 'dark', 12)
@model
def seine(M):
    """A landing of planks before the water, front +y: a windlass that hauls the net in, the net hung up to dry behind it, and a basket for the catch."""
    M.fine = .8; M.floor = .34; g = random.Random(5)
    for i in range(9): y = -1.72+i*.43; M.box('bark', (g.uniform(-.03,.03), y, .16), (3.62+g.uniform(-.08,.06), .39, .10), bevel=.025, rot=(0,0,g.uniform(-.8,.8)))
    for x in (-1.45, 0, 1.45): M.box('twig', (x, 0, -.30), (.20, 3.7, .47), bevel=.03)
    for x, y in ((-1.7,1.72),(1.7,1.72),(-1.7,-1.72),(1.7,-1.72)): M.cyl('twig', (x,y,-.9), .115, 1.75, seg=10, bevel=.02); M.lathe('gild', (x,y,.80), [(.125,0),(.135,.05),(.05,.12),(.01,.13)], 12)
    # the windlass
    for s in (-1,1):
        M.box('twig', (s*.78,1.18,.24), (.13,.42,.10), bevel=.02); [M.tube('twig', [(s*.78,1.18+k*.17,.28),(s*.78,1.18,.92)], .050, 7) for k in (-1,1)]
        for a in range(4): q = a*pi/2+.4; M.tube('bark', [(s*.92,1.18,.92),(s*.92,1.18+cos(q)*.36,.92+sin(q)*.36)], .026, 6)
    M.tube('bark', [(-.98,1.18,.92),(.98,1.18,.92)], .075, 10); M.lathe('wool', (-.46,1.18,.92), [(.08,0),(.17,.06),(.19,.30),(.18,.62),(.17,.86),(.08,.92)], 16, rot=(0,90,0)); M.tube('wool', [(.10,1.30,.98),(.05,1.75,.86),(0,2.02,.70)], .022, 6)
    # the net that dries: a rod on two poles, folds of cloth that are thin as a net
    for s in (-1,1): M.tube('twig', [(s*1.35,-1.35,.2),(s*1.32,-1.35,1.95)], .050, 8, .038)
    M.tube('bark', [(-1.5,-1.35,1.90),(1.5,-1.35,1.90)], .036, 8)
    for k in range(11): x = -1.20+k*.24; d = .95+.22*sin(k*1.9); M.tube('wool', [(x,-1.31,1.93),(x+.10,-1.27,1.93-d*.5),(x+.24,-1.31,1.93)], .013, 5); M.tube('wool', [(x,-1.38,1.93),(x+.05,-1.42,1.93-d),(x+.24,-1.38,1.93)], .013, 5); M.ball('sail' if k % 2 else 'white', (x+.05,-1.42,1.93-d), .050, seg=8)
    for z in (.35,.62,.88): M.tube('wool', [(-1.20+j*.12,-1.40+.03*sin(j*2.1),1.93-z-.10*sin(j*1.3)) for j in range(21)], .010, 4)
    # a tall basket, and a jar beside it
    P = Vector((-.85,-.25,.26)); M.lathe('tawny', P, [(.50,0),(.60,.10),(.68,.34),(.70,.50),(.74,.55),(.68,.58),(.63,.50),(.56,.12),(.02,.08)], 26)
    for z, r in ((.12,.615),(.26,.665),(.40,.700)): M.tube('gild', [P+Vector((cos(a)*r,sin(a)*r,z)) for a in [k/26*tau for k in range(27)]], .020, 5)
    M.lathe('copper', (1.10,-.30,.26), [(.13,0),(.16,.03),(.25,.22),(.27,.36),(.21,.52),(.13,.60),(.17,.67),(.12,.67),(.10,.56),(.02,.55)], 20)
    _fish(M, Matrix.Translation((.45,.10,.36)) @ Matrix.Rotation(.6, 4, 'Z') @ Matrix.Rotation(math.radians(84), 4, 'X'))
    M.part('crop', (0,0,.34))
    for k in range(9): a = k*2.4; r = .30*(k/9)**.5; _fish(M, Matrix.Translation(P-Vector((0,0,.34))+Vector((cos(a)*r,sin(a)*r,.30+.055*k))) @ Matrix.Rotation(a*1.7, 4, 'Z') @ Matrix.Rotation(math.radians(80 if k % 2 else 96), 4, 'X') @ Matrix.Diagonal((1.15,1.15,1.15,1)), seg=10)
    M.cur = M.parts['body']
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
