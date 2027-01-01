"""Eden: what grows in the garden, what lives in it and what is built over it. Same use as models.py: python tools/blender/eden.py [name ...]
Silhouette first: every one of these has to read as a black shape on white paper before it gets any detail."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import kit, bmesh, models
from kit import Model
from detail import Loft, Quad, plate, plates, hull as skin
from models import armour, _norm, HIDE, ROCKY, foil, Facet, pane, crane_hook, plinth, flywheel
from detail import frustum, lamp, ladder, pipe, ladder as rungs
from mathutils import Vector, Matrix, noise, Quaternion
from numpy import abs as np_abs, sin as np_sin, minimum as np_min, clip as np_clip, arctan2 as np_atan2
kit.COL.update(clay=(.69,.19,.08), clayslip=(.90,.57,.32), claycrack=(.07,.018,.014), scarlet=(.84,.07,.035), fawn=(.58,.27,.11), russet=(.74,.18,.07), dusk=(.105,.06,.19), tawny=(.87,.51,.12), ash=(.26,.215,.37), husk=(.62,.52,.60), gut=(.20,.08,.32), gutrose=(.78,.27,.43), bloom=(.9,.4,.6), leaf=(.10,.17,.07), frond=(.10,.20,.07), sun=(1,.8,.2), seed=(.4,.2,.12), blossom=(.9,.5,.6), fruit=(.9,.3,.3), leafcrown=(.10,.17,.07), leafdark=(.04,.08,.04), leafgold=(.78,.52,.14), bough=(.10,.17,.07), boughrose=(.9,.5,.6), petal=(.62,.02,.03), rind=(.55,.01,.05), pulp=(1,.85,.68), sepal=(.03,.12,.09), petalwhite=(.92,.90,.85), bark=(.16,.13,.11), barkwhite=(.80,.77,.71), marble=(.86,.84,.80), gild=(.80,.55,.18), feather=(.90,.88,.84), featherdark=(.05,.05,.055), scale=(.05,.05,.06), blood=(.45,.01,.02), eye=(1,.75,.2), holy=(1,.85,.45), sea=(.45,.68,.9), paneblue=(.5,.6,1), panepink=(1,.5,.6), steed=(1,.52,.20), wick=(1,.62,.20), panegold=(1,.8,.4), stained=(.7,.05,.05))
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f
def put(M, m, bm, smooth=True): M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=smooth)
def side(d): x = d.cross(Vector((0,0,1))); return x.normalized() if x.length > 1e-3 else Vector((1,0,0))
def leaves(M, m, L):
    """L: [(where it grows, way it points, length, width, turn)]. Each leaf is four triangles, bent along the middle. The shader shows both sides."""
    bm = bmesh.new()
    for p, d, l, w, a in L:
        d = d.normalized(); x = Quaternion(d, a) @ side(d); n = x.cross(d); q = [bm.verts.new(v) for v in (p, p+d*l*.45+x*w*.5+n*w*.16, p+d*l*.5, p+d*l*.45-x*w*.5+n*w*.16, p+d*l-n*l*.12)]
        for f in ((0,1,2),(0,2,3),(1,4,2),(2,4,3)): bm.faces.new([q[i] for i in f])
    put(M, m, bm, smooth=False)
def limb(M, m, pts, r0, r1, seg=10, knot=.0, seed=0.):
    """A branch along pts, with knots and lengthwise folds in the bark."""
    bm = bmesh.new(); R = []; n = len(pts); x = side((pts[1]-pts[0]).normalized())
    for i, p in enumerate(pts):
        d = (pts[min(i+1,n-1)]-pts[max(i-1,0)]).normalized(); x = (x-d*x.dot(d)).normalized(); y = d.cross(x); r = r0+(r1-r0)*(i/(n-1))**.8; ring = []
        for k in range(seg): a = k/seg*tau; e = x*cos(a)+y*sin(a); q = e*1.7+Vector((seed, i*.16, seed*.7)); ring.append(bm.verts.new(p+e*r*(1+knot*noise.noise(q)+knot*.5*cos(a*5+i*.35))))
        R.append(ring)
    for a, b in zip(R, R[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k]))
    t = bm.verts.new(pts[-1]+(pts[-1]-pts[-2]).normalized()*r1)
    for k in range(seg): bm.faces.new((R[-1][k], R[-1][(k+1)%seg], t))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def grow(M, m, rng, p, d, l, r, depth, tips, wild=.35, lift=.15, fork=(2,3), shrink=.72, seg=10, steps=6, knot=.10):
    """Branches that wander, fork and thin out. The ends and the last limbs land in tips as (point, direction, size)."""
    pts = [p.copy()]; dd = d.normalized()
    for i in range(steps): j = Vector((rng.gauss(0,1), rng.gauss(0,1), rng.gauss(0,1)))*wild*.45; dd = (dd+j+Vector((0,0,lift*.5))).normalized(); pts.append(pts[-1]+dd*l/steps)
    limb(M, m, pts, r, r*shrink, seg, knot, rng.random()*50)
    if depth <= 1:
        for k in range(1, steps+1): tips.append((pts[k], (pts[k]-pts[k-1]).normalized(), l))
    if depth <= 0: return
    for k in range(rng.randint(*fork)):
        a = rng.random()*tau+k*tau/2.6; t = .55+.35*rng.random(); q = Quaternion(dd, a) @ side(dd); grow(M, m, rng, pts[-1], dd*(1-t*.55)+q*t, l*(.66+.2*rng.random()), r*shrink*(.62+.2*rng.random()), depth-1, tips, wild, lift, fork, shrink, max(4, seg-2), max(3, steps-1), knot)
def crown(rng, tips, n, size, width, spread, out=.8):
    L = []
    for _ in range(n):
        p, d, l = tips[int(rng.random()*len(tips))]; e = Vector((rng.gauss(0,1), rng.gauss(0,1), rng.gauss(0,.8))); s = size*(.6+.8*rng.random()); L.append((p+e*spread, e.normalized()*out+d+Vector((0,0,-.25)), s, s*width, rng.random()*tau))
    return L
def feathers(M, m, root, along, down, span, n, long, wide, rows=3, thick=0.):
    """A wing: rows of quills along a bent arm, longest at the tip."""
    bm = bmesh.new()
    for j in range(rows):
        c = n-j*3
        for i in range(c):
            t = (i+.5)/c; p = root+along(t); u = down(t); l = long*(.30+.70*sin(min(1, t*1.15)*pi*.55))*(1-.33*j); w = wide*(1-.12*j); x = (along(min(1, t+.02))-along(max(0, t-.02))).normalized(); n_ = x.cross(u).normalized()*(.05+.10*j)*wide*2
            K = [(0,.30),(.35,.50),(.75,.46),(.93,.24),(1,.02)]; L = [bm.verts.new(p+n_*(1-a*.6)+u*l*a+x*w*b) for a, b in K]; Q = [bm.verts.new(p+n_*(1-a*.6)+u*l*a-x*w*b) for a, b in K]; C = [bm.verts.new(p+n_*(1.0-a*.3)*1.5+u*l*a) for a, b in K]
            for q in range(4): bm.faces.new((L[q], L[q+1], C[q+1], C[q])); bm.faces.new((C[q], C[q+1], Q[q+1], Q[q]))
    put(M, m, bm, smooth=False)
def wing(M, m, root, out, up, back, span, n, long, wide, bone='gild', rows=3):
    """out, up, back: the wing's own axes."""
    A = lambda t: out*span*(t-.10*t*t)+up*span*(.62*sin(min(1, t*1.05)*pi*.62)-.24*t*t); D = lambda t: (back*(.55-.1*t)-up*(1-.45*t)+out*(.10+.75*t*t)).normalized()
    M.tube(bone, [root+A(i/14) for i in range(15)], span*.028, 8, span*.008); feathers(M, m, root, A, D, span, n, long, wide, rows)

def plume(bm, p, d, x, l, w, bend):
    """One broad feather with a round end: from p along d, x across it, bent towards the third side."""
    n = x.cross(d).normalized(); R = []
    for u in (0,.12,.25,.40,.56,.70,.80,.88,.94,.98,1.0):
        h = w*(.42+.58*sin(min(1, u/.62)*pi/2))*(1 if u < .70 else math.sqrt(max(.0, 1-((u-.70)/.30)**2))); c = p+d*l*u+n*bend*l*u*u; R.append([bm.verts.new(v) for v in (c-x*h, c+n*(w*.20*(1-u*.6)), c+x*h, c-n*w*.05)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[q], a[(q+1)%4], b[(q+1)%4], b[q])) for q in range(4)]
    bm.faces.new(R[0][::-1])
def tidy(bm): bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
ROWS = (('feather', 1.0, 9, .0), ('peach', .66, 8, .10), ('lilac', .38, 7, .20))
def pinion(M, root, s, th, span, L, sweep=0., rows=ROWS, eyes=1, front=1., iris='holy'):
    """A painter's wing: three rows of broad feathers, white, peach and lilac. th: which way it points, in degrees above level. sweep leans it back."""
    th = math.radians(th); Y = Vector((0,1,0)); e = Vector((s*cos(th), 0, sin(th))); f = Vector((s*sin(th), 0, -cos(th))); back = Vector((0,-sweep,0)); A = lambda q: root+(e*q-f*.20*sin(q*pi*.85)+back*q*q)*span
    for i, (m, k, n, lift) in enumerate(rows):
        bm = bmesh.new()
        for j in range(n):
            q = (j+.5)/n; d = (f*(1-q**1.5)+e*(.22+1.25*q**1.5)+back*q*.5).normalized(); x = d.cross(Y).normalized(); ln = L*k*(.70+.42*sin(q*pi*.80)); plume(bm, A(q*.97)+Y*front*span*(.022*lift*10+.004*(j % 2))-d*L*.04, d, x, ln, span*.62/n*(1.15+.25*q), .05*front)
        tidy(bm); put(M, m, bm)
    M.tube(rows[-1][0], [A(i/12)+Y*front*span*.03-f*span*.004 for i in range(13)], span*.050, 10, span*.016)
    for k in range(eyes): q = .30+.26*k; eye_(M, A(q)+f*span*.10+Y*front*span*.075, Y*front, span*(.050-.010*k), e, iris=iris)
def gleam(M, c, r, seg=18): M.ball('gleam', c, r, seg=max(10, min(seg, 20)))   # light that goes out from an eye
def eye_(M, c, n, r, along, lid='gild', iris='holy', seg=18):
    """An eye. A holy one is white all over and light goes out from it. With another iris: white almond, iris, a slit."""
    n = n.normalized(); X = (along-n*along.dot(n)).normalized(); Y = n.cross(X); Q = Matrix((X, Y, n)).transposed(); rot = [math.degrees(a) for a in Q.to_euler()]
    M.ball('holy' if iris == 'holy' else 'feather', c, r, (1.35,.86,.42), seg, rot); M.tube(lid, [c+X*cos(a)*r*1.38+Y*sin(a)*r*.90+n*r*.10 for a in [i*tau/(seg+seg//2) for i in range(seg+seg//2+1)]], r*.11, 6 if seg > 12 else 4)
    if iris == 'holy': gleam(M, c+n*r*.15, r*2.3, seg); return
    M.ball(iris, c+n*r*.20, r*.62, (1,1,.42), seg, rot); M.ball('dark', c+n*r*.34, r*.42, (.36,1,.36), max(6, seg*2//3), rot)
@model
def cypress(M):
    # a black flame, 13 m
    M.fine = 99; rng = random.Random(3); limb(M, 'bark', [Vector((0,0,-.6)), Vector((.03,0,.6)), Vector((0,.04,2))], .26, .18, 9, .15); P = lambda h: 1.35*math.sin(min(1, h*1.35+.05)*pi*.5)**.8*(1-h)**.72*1.25
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=26, radius=1)
    for v in bm.verts: h = (v.co.z+1)/2; a = Vector((v.co.x, v.co.y, 0)); a = a.normalized() if a.length > .001 else a; v.co = a*P(h)*.80*(1+.25*noise.noise(a*2.2+Vector((0,0,h*9))))+Vector((0,0,1.0+h*11.6))
    put(M, 'leafdark', bm); L = []
    for i in range(3600): h = rng.random()**1.25; a = rng.random()*tau; e = Vector((cos(a), sin(a), 0)); r = P(h)*(1+.25*noise.noise(e*2.2+Vector((0,0,h*9)))); L.append((e*r*(.70+.25*rng.random())+Vector((0,0,1.0+h*11.8)), e*.34+Vector((rng.gauss(0,.12), rng.gauss(0,.12), 1)), .55+.35*rng.random(), .13, rng.random()*tau))
    leaves(M, 'leafdark', L)
def olive_(M, seed, l, depth, n, crown_='leafcrown'):
    M.fine = 99; rng = random.Random(seed); T = []
    for k in range(3): a = k*tau/3+.4; grow(M, 'bark', rng, Vector((cos(a)*.22, sin(a)*.22, -.5)), Vector((cos(a+1.2)*.30, sin(a+1.2)*.30, 1)), l*(.9+.2*rng.random()), .30, depth, T, .40, .10, (2,3), .62, 10, 6, .30)
    for k in range(6): a = k*tau/6+rng.random()*.4; limb(M, 'bark', [Vector((cos(a)*r, sin(a)*r, z)) for r, z in ((.12,.55),(.42,.12),(.85,-.04),(1.4,-.22))], .20, .05, 7, .25, k)
    leaves(M, crown_, crown(rng, T, n, .46, .62, .46)); return rng, T
@model
def olive(M): olive_(M, 7, 2.5, 3, 7500)
@model
def pomegranate(M):
    rng, T = olive_(M, 15, 2.0, 3, 5600, 'blossom')
    for _ in range(46): p, d, l = T[int(rng.random()*len(T))]; q = p+Vector((rng.gauss(0,.35), rng.gauss(0,.35), -.35-.2*rng.random())); M.ball('fruit', q, .13, seg=10); M.lathe('fruit', q-Vector((0,0,.20)), [(.075,0),(.035,.05),(.04,.10)], 6)
@model
def deadtree(M):
    M.fine = 99; rng = random.Random(21); T = []
    for k in range(2): a = k*pi+.4; grow(M, 'bark', rng, Vector((cos(a)*.16, sin(a)*.16, -.5)), Vector((cos(a)*.22, sin(a)*.22, 1)), 3.2, .34, 5, T, .62, .02, (2,2), .60, 9, 6, .28)
    for k in range(5): a = k*tau/5; limb(M, 'bark', [Vector((cos(a)*r, sin(a)*r, z)) for r, z in ((.12,.6),(.5,.12),(1.1,-.05),(1.7,-.25))], .22, .04, 7, .25, k)
@model
def lifetree(M):
    # the great one, 85 m. Seven stems wound round each other, a crown of gold leaves with red fruit
    M.fine = 99; rng = random.Random(33); T = []; H = 34.
    for k in range(7):
        a0 = k*tau/7; P = []
        for i in range(40):
            t = i/39; r = 5.2*(1-.62*t**.6)*(1+.10*sin(t*9+k)); a = a0+t*2.6; flare = 9.5*(1-min(1, t/.16))**2.2; P.append(Vector((cos(a)*(r+flare), sin(a)*(r+flare), -2.5+H*t+2.5*min(1, t/.08))))
        limb(M, 'barkwhite', P, 2.5, 1.55, 16, .22, k*3.1); a = a0+2.6; d = (P[-1]-P[-3]).normalized(); grow(M, 'barkwhite', rng, P[-1], Vector((cos(a+.5)*1.0, sin(a+.5)*1.0, .72)), 17, 1.5, 4, T, .34, .12, (2,3), .62, 12, 8, .16)
        for j in range(3): b = a0+(j-1)*.32; limb(M, 'barkwhite', [Vector((cos(b+.05*sin(r+j))*r, sin(b+.05*sin(r+j))*r, z+.5*sin(r*.6+j))) for r, z in ((7,6),(11,2.4),(16,1.0),(22,.2),(29,-.6),(37,-2.4))], 1.15, .25, 10, .25, k+j*9.)
    M.lathe('barkwhite', (0,0,-3), [(6.5,0),(4.6,6),(3.0,16),(2.4,30),(1.2,36)], 24, lobes=7, depth=.12, wild=.5)
    leaves(M, 'leafgold', crown(rng, T, 30000, 1.5, .55, 2.0, .9))
    for _ in range(170): p, d, l = T[int(rng.random()*len(T))]; M.ball('fruit', p+Vector((rng.gauss(0,1.2), rng.gauss(0,1.2), -1.4-rng.random())), .62, seg=10)
def spline(P, n=5):
    """A smooth way through some points."""
    P = [Vector(p) for p in P]; K = []
    for a, b, c, d in zip([P[0]]+P[:-2], P[:-1], P[1:], P[2:]+[P[-1]]):
        for i in range(n): t = i/n; K.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t*t*t))
    return K+[P[-1]]
def furrowed(M, m, K, R, seed, seg=30, deep=.16):
    """An old stem: folds that run along it, close up and open again. R(t) is how thick it is there."""
    bm = bmesh.new(); L = []; x = side((K[1]-K[0]).normalized()); n = len(K)
    for i, p in enumerate(K):
        d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); x = (x-d*x.dot(d)).normalized(); y = d.cross(x); r = R(i/(n-1)); ring = []
        for k in range(seg):
            a = k/seg*tau; w = a+.35*noise.noise(Vector((cos(a), sin(a)*1.0, i*.13+seed))); f = abs(sin(w*4.5+i*.06+seed))**.55   # sharp furrows between round ridges
            ring.append(bm.verts.new(p+(x*cos(a)+y*sin(a))*r*(1-deep+deep*f+.16*noise.noise(Vector((cos(a)*1.6+seed, sin(a)*1.6, i*.22))))))
        L.append(ring)
    for a, b in zip(L, L[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k]))
    bm.faces.new(L[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
@model
def knowledge(M):
    # the tree of the knowledge of good and evil, 9 m: three stems grown into one, leaning away from whoever comes. Its low bough ends bare at
    # (2.4, 2.55, 2.6) of the game, see Fruit.BOUGH: that is where the fruit hangs, under a tuft of dark leaves that it stands out from
    M.fine = 99; rng = random.Random(44); T = []; E = Vector((2.4,-2.6,2.55)); o = Vector((-.68,.73,0)); C = spline([(0,0,-.7),(0,0,.4),o*.10+Vector((0,0,1.3)),o*.42+Vector((0,0,2.3)),o*.72+Vector((0,0,3.1)),o*.80+Vector((0,0,3.9))])
    for k in range(3):
        a0 = k*tau/3+.5; n = len(C); P = [c+Vector((cos(a0+i/n*2.1), sin(a0+i/n*2.1), 0))*(.21+.30*max(0, 1-i/n*3.2)**2+.26*max(0, i/n-.62)) for i, c in enumerate(C)]
        furrowed(M, 'bark', P, lambda t: .33-.09*t+.16*max(0, 1-t*3.4)**2, k*3.7+1); d = (P[-1]-P[-4]).normalized(); out = Vector((cos(a0+2.3), sin(a0+2.3), 0))
        for j, (b, l, r) in enumerate(((-.55,2.05,.17),(.65,1.9,.15))): grow(M, 'bark', rng, P[-1]-d*.10, d*.55+Quaternion((0,0,1), b) @ out*.95, l, r, 3, T, .42, .07, (2,3), .64, 9, 6, .28)
    furrowed(M, 'bark', C[:-2], lambda t: .30, 9, 12, .1)   # what fills the middle
    for k in range(10):   # roots that come up again
        a = k*tau/10+rng.random()*.35; l = 1.7+1.0*rng.random(); w = rng.random()*tau; limb(M, 'bark', spline([(cos(a+.22*sin(r*2.3+w))*r, sin(a+.22*sin(r*2.3+w))*r, z+.07*sin(r*4+w)*(r > .7)) for r, z in ((.28,.75),(.50,.34),(.80,.10),(.35+l*.42,.05),(.35+l*.60,.03),(.35+l*.80,-.05),(.35+l,-.45))], 3), .22, .05, 8, .30, k*2.)
    B = spline([o*.20+Vector((0,0,1.75)), (.45,-.48,2.16), (1.05,-1.10,2.78), (1.62,-1.84,3.14), (2.12,-2.36,3.02), E]); limb(M, 'bark', B, .17, .026, 10, .32, 5.); W = []
    for i, d in ((9,(.6,.5,.5)),(13,(-.4,-.8,.6)),(16,(.8,-.1,.5))): grow(M, 'bark', rng, B[i], Vector(d), .75, .045, 1, W, .45, .10, (2,2), .6, 6, 5, .2)
    T = [q for q in T if q[0].z > 3.4]
    flat = lambda L: [(Vector((p.x, p.y, 5.0+(p.z-5.0)*.80)), d, s, w, a) for p, d, s, w, a in L]   # broad rather than high
    leaves(M, 'leafcrown', flat(crown(rng, T, 6400, .50, .60, .50))+crown(rng, W, 170, .34, .6, .20)); leaves(M, 'blossom', flat(crown(rng, T, 620, .26, .80, .62))); L = []
    for _ in range(210): a = rng.random()*tau; r = .72*math.sqrt(rng.random()); L.append((E+Vector((cos(a)*r, sin(a)*r, .30-.42*r*r+.16*rng.random())), Vector((cos(a), sin(a), -.35-.5*r)), .30*(.7+.6*rng.random()), .15, rng.random()*tau))
    leaves(M, 'leafdark', L)
@model
def forbidden(M):
    # something between a fig and a pomegranate, split on one side. The top of its stem is the origin, 0.42 m to the lowest tooth of its crown
    M.fine = 99; O = Vector((0,0,-.235)); Z = Vector((0,0,1)); S = [(-.155,.005),(-.150,.050),(-.128,.098),(-.090,.137),(-.045,.158),(0,.164),(.045,.154),(.085,.128),(.118,.092),(.142,.058),(.160,.036),(.178,.026),(.190,.020)]; bm = bmesh.new(); rot = bmesh.new(); R = []; n = 56
    gap = lambda z, a: max(0, 1-(a/(.62*max(.05, 1-((z+.010)/.128)**2)))**2) if abs(z+.010) < .126 else 0   # -y, how far it stands open there
    def at(z, r, a, sink=1.): g = gap(z, a); return O+Vector((sin(a)*r*(1+.030*cos(6*a)*(1-abs(z)/.2)), -cos(a)*r*(1+.030*cos(6*a)*(1-abs(z)/.2)), z))*1.0-Vector((sin(a), -cos(a), 0))*.055*min(1, g*1.8)*sink
    F = []; 
    for (z0, r0), (z1, r1) in zip(S, S[1:]): F += [(z0+(z1-z0)*t/3, r0+(r1-r0)*t/3) for t in range(3)]
    F.append(S[-1]); A = [(-pi+k*tau/n) for k in range(n)]; A = sorted(a*(.38+.62*abs(a)/pi) for a in A)   # closer together at the split
    for z, r in F: R.append([bm.verts.new(at(z, r, a)) for a in A])
    for i, (a, b) in enumerate(zip(R, R[1:])): [bm.faces.new((a[k], a[(k+1)%n], b[(k+1)%n], b[k])) for k in range(n)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.verts.index_update(); inner = bm.copy()
    ripe = lambda f: len(f.verts) == 4 and all(gap(F[v.index//n][0], A[v.index%n]) > .16 for v in f.verts)   # where the rind ends and the flesh is seen
    for b, m, keep in ((bm,'rind',False),(inner,'pulp',True)): bmesh.ops.delete(b, geom=[f for f in b.faces if ripe(f) != keep], context='FACES'); put(M, m, b)
    rng = random.Random(8)
    for z, row in ((.078,(0,)),(.046,(-.20,.24)),(.010,(-.44,-.02,.42)),(-.028,(-.24,.22)),(-.066,(-.40,.03,.40)),(-.100,(.10,))):   # a few large seeds: small ones would be lost in the paint
        for a in row: a *= max(.0, 1-((z+.010)/.128)**2)**.5; a += rng.gauss(0,.02); r = next(r0+(r1-r0)*(z-z0)/(z1-z0) for (z0, r0), (z1, r1) in zip(S, S[1:]) if z0 <= z <= z1); M.ball('stained', O+Vector((sin(a)*(r-.046), -cos(a)*(r-.046), z)), .0205, (.85,1,1.2), 10, (rng.uniform(-20,20),0,rng.uniform(-20,20)))
    for a, z, l in ((1.15,.062,.050),(-1.40,.070,.044),(2.9,.066,.050)): r = next(r0+(r1-r0)*(z-z0)/(z1-z0) for (z0, r0), (z1, r1) in zip(S, S[1:]) if z0 <= z <= z1); M.ball('pulp', O+Vector((sin(a)*(r-.004), -cos(a)*(r-.004), z)), l*.5, (.75,.35,1.35), 12, (28,0,math.degrees(a)))   # where the light lies on it
    for k in range(6): a = k*tau/6+.2; e = Vector((cos(a), sin(a), 0)); x = Vector((-sin(a), cos(a), 0)); foil_ = [O+Z*-.150+e*.030+x*s*.020 for s in (-1,1)]; petal(M, 'gild', foil_[0].lerp(foil_[1], .5), (e*.42-Z).normalized(), e, .056, .040, .1, -.5, .2, 4, 2, .006)
    limb(M, 'bark', spline([(0,0,-.052),(.006,0,-.030),(-.004,.004,-.012),(0,0,.02)], 3), .017, .013, 8, .3, 2.)
    for a, l in ((.1,.19),(1.5,.16),(2.8,.20),(3.9,.15),(5.2,.17)): d = Vector((cos(a), sin(a), .12)); petal(M, 'sepal', Vector((0,0,-.022)), d, Vector((-d.x*.25,-d.y*.25,1)).normalized(), l, .095, .22, .60, .12, 7, 4, .004)
@model
def tuft(M):
    M.fine = 99; rng = random.Random(5); bm = bmesh.new()
    for i in range(46):
        a = rng.random()*tau; r = .42*math.sqrt(rng.random()); h = .34+.42*rng.random(); b = rng.random()*tau; lean = .10+.28*rng.random(); p = Vector((cos(a)*r, sin(a)*r, -.05)); x = Vector((-sin(b), cos(b), 0))*.017; o = Vector((cos(b), sin(b), 0)); q = []
        for t in (0,.4,.75): q.append([bm.verts.new(p+o*lean*t*t*1.4+Vector((0,0,h*t*(1-.12*t)))+x*s*(1-t*.7)) for s in (-1,1)])
        e = bm.verts.new(p+o*lean*1.4+Vector((0,0,h*.88)))
        for u, v in zip(q, q[1:]): bm.faces.new((u[0], u[1], v[1], v[0]))
        bm.faces.new((q[-1][0], q[-1][1], e))
    put(M, 'leaf', bm)
@model
def tuftfar(M):
    # the same clump from far off: a dozen broad blades
    M.fine = 99; rng = random.Random(6); bm = bmesh.new()
    for i in range(13):
        a = rng.random()*tau; r = .46*math.sqrt(rng.random()); b = rng.random()*tau; p = Vector((cos(a)*r, sin(a)*r, -.05)); x = Vector((-sin(b), cos(b), 0))*.045; bm.faces.new([bm.verts.new(q) for q in (p-x, p+x, p+Vector((cos(b)*.25, sin(b)*.25, .42+.30*rng.random())))])
    put(M, 'leaf', bm)
def lump(M, m, L, seed, sub=2, wild=.16):
    """Crowns seen from far away: a few soft balls melted into one shape. L: [(middle, half sizes)]."""
    for k, (c, r) in enumerate(L):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
        for v in bm.verts: d = v.co.copy(); f = 1+wild*noise.noise(d*1.9+Vector((seed*3.1+k, 0, 0)))*1.6; v.co = Vector((c[0]+d.x*r[0]*f, c[1]+d.y*r[1]*f, c[2]+d.z*r[2]*f))
        put(M, m, bm)
def trunk(M, h, r, lean=(0,0)): limb(M, 'bark', [Vector((0,0,-.5)), Vector((lean[0]*.4,lean[1]*.4,h*.5)), Vector((lean[0],lean[1],h))], r, r*.55, seg=6)
@model
def olivefar(M): M.fine = 99; trunk(M, 2.9, .34, (.3,.1)); lump(M, 'leafcrown', [((-1.5,.3,4.4),(2.7,2.5,1.7)),((1.6,-.6,4.9),(2.8,2.6,1.7)),((.1,.9,5.7),(2.3,2.2,1.4))], 3)
@model
def cypressfar(M): M.fine = 99; trunk(M, 1.6, .22); lump(M, 'leafdark', [((0,0,6.9),(1.05,1.05,6.4))], 5, 2, .12)
@model
def pomegranatefar(M): M.fine = 99; trunk(M, 2.5, .30, (-.2,.2)); lump(M, 'blossom', [((-1.4,-.5,3.7),(2.5,2.4,1.6)),((1.5,.5,4.0),(2.6,2.4,1.6)),((0,0,4.8),(2.0,2.0,1.2))], 8)
@model
def bloomfar(M):
    """A flower from far away: five petals on a stalk nobody sees."""
    bm = bmesh.new(); c = bm.verts.new((0,0,.60)); q = [bm.verts.new((.15*cos(i*tau/5), .15*sin(i*tau/5), .68+.03*(i % 2))) for i in range(5)]
    for i in range(5): bm.faces.new((c, q[i], q[(i+1) % 5]))
    b = [bm.verts.new((.022*cos(i*tau/3), .022*sin(i*tau/3), 0)) for i in range(3)]
    for i in range(3): bm.faces.new((b[i], b[(i+1) % 3], c))
    put(M, 'bloom', bm, smooth=False)
def bloom(M, rng, m, at, h, s):
    d = Vector((rng.gauss(0,.12), rng.gauss(0,.12), 1)); top = at+d*h; M.tube('leaf', [at-Vector((0,0,.08)), at+d*h*.5+Vector((rng.gauss(0,.02),0,0)), top], .010, 4, .006); bm = bmesh.new()
    for k in range(6):
        a = k*tau/6; o = Vector((cos(a), sin(a), 0)); x = Vector((-sin(a), cos(a), 0)); K = [(0,0,.10),(.45,.42,.34),(.95,.52,.26),(1.25,.20,.03)]; Q = [[bm.verts.new(top+(o*r+Vector((0,0,z))+x*w*q)*s) for q in (-1,0,1)] for r, z, w in K]
        for u, v in zip(Q, Q[1:]):
            for j in (0,1): bm.faces.new((u[j], u[j+1], v[j+1], v[j]))
    put(M, m, bm); [M.tube('gild', [top, top+Vector((cos(k)*.10, sin(k)*.10, .50))*s], .008, 3) for k in range(0,6,2)]; leaves(M, 'leaf', [(at+d*h*t, Vector((cos(b), sin(b), .9)), h*.55, .05, 0) for t, b in ((.05,rng.random()*6),(.12,rng.random()*6),(.25,rng.random()*6))])
@model
def lily(M):
    M.fine = 99; rng = random.Random(8)
    for i in range(7): a = i*2.4; bloom(M, rng, 'petal', Vector((cos(a)*.13*math.sqrt(i), sin(a)*.13*math.sqrt(i), 0)), .42+.30*rng.random(), .15)
@model
def lilywhite(M):
    M.fine = 99; rng = random.Random(9)
    for i in range(6): a = i*2.4; bloom(M, rng, 'petalwhite', Vector((cos(a)*.15*math.sqrt(i), sin(a)*.15*math.sqrt(i), 0)), .48+.34*rng.random(), .17)


# ---- the seat under the old tree: the emblem of the game
@model
def throne(M):
    # carved wood, tall fretted back, seat 0.46 m high, faces +Y
    import mathutils; M.fine = 99
    M.box('leather', (0,0,.38), (.74,.68,.09), bevel=.02); M.box('blossom', (0,.01,.46), (.62,.56,.07), bevel=.03, plain=True)
    for s in (-1,1):
        M.tube('leather', [(s*.33,.31,.40),(s*.37,.35,.22),(s*.33,.33,.10),(s*.40,.41,.02)], .045, 8, .035); M.ball('leather', (s*.41,.42,.045), .058, seg=10); M.tube('leather', [(s*.33,-.30,.42),(s*.34,-.34,.2),(s*.37,-.44,.0)], .045, 8, .035)
        M.tube('leather', [(s*.36,-.30,.42),(s*.385,-.33,.85),(s*.37,-.40,1.30),(s*.30,-.45,1.62),(s*.16,-.46,1.80),(0,-.46,1.86)], .050, 9, .042); M.tube('leather', [(s*.40,.30,.42),(s*.41,.30,.66)], .038, 8)
        M.tube('leather', [(s*.385,-.34,.74),(s*.42,-.05,.77),(s*.43,.22,.735),(s*.42,.36,.74),(s*.42,.415,.69),(s*.42,.385,.645),(s*.42,.35,.665)], .045, 9, .034)
        for k in range(3): z = .72+k*.32; M.tube('leather', [(s*(.31-.02*k)*c+0, -.355-.035*k, z+.15*q) for c, q in ((1,-1),(.55,-.55),(.30,.0),(.52,.42),(.86,.36),(.84,.02),(.66,.05))], .022, 6, .014)
    M.tube('leather', [(0,-.30,.44),(0,-.36,.9),(0,-.43,1.4),(0,-.46,1.84)], .030, 8); M.ball('gild', (0,-.455,1.42), .115, (1,.35,1), 20)
    for i in range(14): a = i*tau/14; o = Vector((cos(a),0,sin(a))); foil(M, 'gild', [(Vector((0,-.45,1.42))+o*.13+Vector((-sin(a),0,cos(a)))*.020, Vector((0,-.45,1.42))+o*.13-Vector((-sin(a),0,cos(a)))*.020, .02, Vector((0,1,0))), (Vector((0,-.45,1.42))+o*(.23 if i%2 else .19)+Vector((.002,0,0)), Vector((0,-.45,1.42))+o*(.23 if i%2 else .19)-Vector((.002,0,0)), .006, Vector((0,1,0)))])
    M.tube('leather', [(-.34,-.31,.60),(0,-.33,.64),(.34,-.31,.60)], .030, 7); M.ball('fruit', (0,-.46,1.95), .075, seg=12); leaves(M, 'leafcrown', [(Vector((0,-.46,2.02)), Vector((.5,0,.5)), .14, .07, .3)])
@model
def oldtree(M):
    # it leans out over the seat: trunk at the origin, reaching for -X. Half of it still blooms
    M.fine = 99; rng = random.Random(12); T = []; P = [Vector(p) for p in ((.4,0,-.8),(.35,.05,.3),(.75,.1,1.5),(1.05,0,2.9),(.85,-.1,4.2),(.15,-.1,5.3),(-1.0,0,6.0),(-2.2,.1,6.3))]
    K = []
    for a, b, c, d in zip([P[0]]+P[:-2], P[:-1], P[1:], P[2:]+[P[-1]]):
        for i in range(5): t = i/5; K.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t*t*t))
    limb(M, 'bark', K, .78, .26, 14, .42, 3.3)
    for k in range(9): a = k*tau/9+rng.random()*.3; l = 1.5+1.6*rng.random(); limb(M, 'bark', [Vector((.38+cos(a+.25*sin(r*2))*r, sin(a+.25*sin(r*2))*r, z+.10*sin(r*3+k))) for r, z in ((.35,.75),(.8,.22),(1.0+l*.35,.05),(1.0+l*.7,-.06),(1.0+l,-.4))], .30, .06, 8, .35, k*2.)
    for i, (at, d, l, r, dep) in enumerate(((16,(-.5,.9,.7),2.4,.24,4),(20,(.7,-.5,1.0),2.6,.26,4),(24,(-.2,-1.0,.6),2.4,.22,4),(28,(-.5,.6,.9),2.2,.20,4),(34,(-1.0,-.1,.15),2.3,.22,4),(34,(-.8,.5,-.10),1.9,.16,3),(31,(-.6,-.8,-.05),1.9,.15,3),(12,(1.0,.3,.7),1.7,.17,3))): grow(M, 'bark', rng, K[at], Vector(d), l, r, dep, T, .55, .02, (2,2), .62, 8, 6, .25)
    B = [q for q in T if q[0].x > -4.2 or rng.random() < .25]; leaves(M, 'blossom', crown(rng, B, 9500, .22, .72, .36))
@model
def sunflower(M):
    M.fine = 99; rng = random.Random(14); top = Vector((.04,.10,1.55)); M.tube('leaf', [(0,0,-.1),(.02,.0,.6),(.05,.0,1.2),(.04,.04,1.5),top], .028, 6, .020); n = Vector((0,.86,.50)).normalized(); x = side(n); y = n.cross(x)
    for ring, (c, l, w, b) in enumerate(((17,.34,.13,.06),(17,.29,.12,.12))): leaves(M, 'sun', [(top+(x*cos(a)+y*sin(a))*.13+n*.02*ring, (x*cos(a)+y*sin(a))+n*(b+.12*rng.random()), l*(.9+.2*rng.random()), w, 1.57) for a in [(i+.5*ring)*tau/c for i in range(c)]])
    M.lathe('seed', top, [(.02,-.06),(.12,-.05),(.175,.0),(.165,.045),(.09,.065),(.01,.055)], 20, rot=(-60,0,0)); leaves(M, 'leaf', [(Vector((.03,0,z)), Vector((cos(a),sin(a),.35)), .42, .26, .2) for z, a in ((.35,.4),(.6,2.6),(.85,4.6),(1.08,1.2))])

# ---- the Serpent. Head and rings go in for the worm: same size, same four jaw parts, same hinges
@model
def serpent_head(M):
    # one great eye and nothing else: it does not bite, it looks. Four lids close over it (jaw0 to jaw3)
    rng = random.Random(9); L = Loft([(-5.6,2.45,2.30,2.45,0,2),(-4.0,2.95,2.35,2.6,0,2.2),(-2.4,3.35,2.45,2.6,.1,2.3),(-.9,3.10,2.45,2.55,.1,2.2),(.25,2.62,2.30,2.35,.05,2.1)]); skin(M, 'scale', L, 50, 72, warp=lambda q, n: HIDE(q, n)*.5)
    armour(M, L, [(k*.40, k*.40+.62) for k in range(10)], 20, .02, .09, rng)
    bm = bmesh.new()   # a mane of short feathers round the eye, where a lion would have one
    for i in range(26): a = i*tau/26; o = Vector((cos(a), 0, sin(a))); plume(bm, Vector((o.x*2.35, -.55, o.z*2.10+.15)), (o+Vector((0,-.42,0))).normalized(), Vector((-sin(a), 0, cos(a))), 2.5+.5*(i % 2), .46, -.10)
    tidy(bm); put(M, 'peach', bm); bm = bmesh.new()
    for i in range(22): a = (i+.5)*tau/22; o = Vector((cos(a), 0, sin(a))); plume(bm, Vector((o.x*2.30, -.18, o.z*2.05+.15)), (o+Vector((0,-.55,0))).normalized(), Vector((-sin(a), 0, cos(a))), 1.45, .40, -.12)
    tidy(bm); put(M, 'lilac', bm)
    C = Vector((0,.35,.12)); R_ = 2.22; at = lambda r, a, lift=.0: C+Vector((r*cos(a), math.sqrt(max(0, R_*R_-r*r))+lift, r*sin(a))); face = (-90,0,0)
    M.ball('feather', C, R_, seg=56); dome = lambda m, r0, r1, lift, n=64: M.lathe(m, C, [(max(.004, r0+(r1-r0)*i/10), math.sqrt(R_*R_-(r0+(r1-r0)*i/10)**2)+lift) for i in range(10, -1, -1)], n, rot=face)
    dome('dark', 1.14, 1.28, .025); dome('eye', 0, 1.16, .035)   # plain: gold, and a slit in it
    for s in (-1,1):
        foil(M, 'dark', [(at(r, s*pi/2, .08)-Vector((w,0,0)), at(r, s*pi/2, .08)+Vector((w,0,0)), .07, Vector((0,1,0))) for r, w in ((0,.30),(.40,.21),(.88,.015))])
    M.ball('feather', at(.72, 2.25, .06), .20, (1,.35,1), 14)
    for i, s in enumerate((-1,1)):   # wing0 to wing2 on one side, wing3 to wing5 on the other: they lie along the neck under the ground and open above it
        for k, (th, z, span, ln, y, sw) in enumerate(((60,1.0,11.0,8.0,-2.9,.10),(12,.3,14.5,9.6,-2.4,.22),(-46,-.8,10.5,7.6,-2.0,.05))): r = Vector((s*1.2, y, z)); M.part('wing%d' % (i*3+k), r); pinion(M, r, s, th, span, ln, sw, rows=(('peach', 1.0, 9, .0), ('lilac', .66, 8, .10), ('scale', .38, 7, .20)), iris='eye')   # warm against the sky, where an angel is white
    for j in range(4):   # lids: above and below, left and right. Open they frame the eye like an almond
        up = j < 2; sd = 1 if j % 2 else -1; M.part('jaw%d' % j, C)
        def P(u, v, up=up, sd=sd, r=2.40):
            th = sd*v*math.radians(98); open_ = math.radians(47 if up else 38)*max(0, cos(th*.92))**.62; el = open_+u*(math.radians(118 if up else 112)-open_); el = el if up else -el; k = r+.10*sin(u*pi); return C+Vector((k*sin(th)*cos(el), k*cos(th)*cos(el), k*sin(el)))
        plate(M, 'scale', P, (0,1,-.02,1), .0, .13, .04, 14, 18, Vector((0,1,.3 if up else -.3)), lambda q, n: HIDE(q, n)*.35); M.tube('gild', [P(0, i/20)+Vector((0,.05,0)) for i in range(21)], .10, 8, .05)
        for i in range(5 if up else 3): v = .06+i*(.19 if up else .28); p = P(0, v); o = (p-C).normalized(); o = (o*.55+Vector((0,.25,1 if up else -1))*.8).normalized(); l = (.95 if up else .5)*(1-.45*v); foil(M, 'gild', [(p-Vector((.09,0,0)), p+Vector((.09,0,0)), .10, Vector((0,1,0))), (p+o*l-Vector((.01,0,0)), p+o*l+Vector((.01,0,0)), .02, Vector((0,1,0)))])
@model
def serpent_seg(M):
    rng = random.Random(4); L = Loft([(-1.95,2.66,2.40,2.40,0,2),(-1.2,2.86,2.50,2.55,0,2),(0,2.94,2.52,2.62,0,2),(1.2,2.84,2.48,2.55,0,2),(1.9,2.60,2.36,2.36,0,2)]); skin(M, 'scale', L, 20, 64, warp=lambda q, n: HIDE(q, n)*.5)
    armour(M, L, [(k*.62, k*.62+.95) for k in range(6)], 20, .02, .10, rng)
    for k in range(3): y = -1.3+k*1.15; plate(M, 'gild', lambda u, v, y=y: Vector((sin((v-.5)*1.5)*2.72, y+(u-.5)*1.15, -cos((v-.5)*1.5)*2.62)), (0,1,0,1), 0, .14, .04, 3, 12, Vector((0,0,-1)))
    for s in (-1,1):   # a crest of quills along the back
        for k in range(4): y = -1.4+k*.9; p = Vector((s*.45, y, 2.45)); foil(M, 'featherdark' if k % 2 else 'feather', [(p+Vector((0,.22,0)), p-Vector((0,.22,0)), .10, Vector((1,0,0))), (p+Vector((s*.35,-.55,.95)), p+Vector((s*.35,-1.0,.85)), .07, Vector((1,0,0))), (p+Vector((s*.55,-1.7,1.5)), p+Vector((s*.55,-1.74,1.48)), .02, Vector((1,0,0)))])

# ---- the craft: wheels within wheels
def _ophan(M, part):   # whole, or one ring at a time, so that they can turn against each other
    def wheel(m, r, w, rot, eyes):
        Q = Matrix.Rotation(math.radians(rot[2]), 3, 'Z') @ Matrix.Rotation(math.radians(rot[1]), 3, 'Y') @ Matrix.Rotation(math.radians(rot[0]), 3, 'X'); up = Q @ Vector((0,0,1)); n_ = 12
        bm = bmesh.new(); V = [[bm.verts.new(Q @ Vector((cos(a)*(r+w*.42*cos(b)), sin(a)*(r+w*.42*cos(b)), w*.60*sin(b)))) for b in [j*tau/n_ for j in range(n_)]] for a in [i*tau/72 for i in range(72)]]
        [bm.faces.new((V[i][j], V[(i+1)%72][j], V[(i+1)%72][(j+1)%n_], V[i][(j+1)%n_])) for i in range(72) for j in range(n_)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
        for i in range(eyes): a = i*tau/eyes; o = Q @ Vector((cos(a), sin(a), 0)); n = (o+up*(1.1 if i % 2 else -1.1)).normalized(); eye_(M, Q @ Vector((cos(a)*r, sin(a)*r, 0))+n*w*.42, n, w*.46, o.cross(up), 'gild' if m != 'gild' else 'peach')
    if part in ('', 'a'): wheel('peach', 3.20, .86, (74,0,0), 10)
    if part in ('', 'b'): wheel('lilac', 2.42, .74, (30,0,40), 8)
    if part in ('a', 'b'): return
    wheel('gild', 4.05, 1.08, (90,0,0), 12); C = Vector((0,0,0)); M.ball('feather', C, 1.55, seg=40)   # the great eye looks where it goes, and back
    for d in (1,-1): face = (-90*d,0,0); at = lambda r0, r1, lift: [(max(.004, r0+(r1-r0)*i/8), math.sqrt(1.55**2-(r0+(r1-r0)*i/8)**2)+lift) for i in range(8, -1, -1)]; M.lathe('gild', C, at(.90,1.04,.03), 48, rot=face); M.lathe('holy', C, at(0,.92,.02), 48, rot=face); gleam(M, (0,d*.75,0), 2.1, 20)
    for s in (-1,1):
        for th, z, span, ln, y, sw in ((56,2.1,9.6,6.6,-.75,.12),(10,.4,12.0,7.8,-.35,.20),(-44,-1.6,9.2,6.4,.0,.05)): pinion(M, Vector((s*math.sqrt(max(0, 3.95**2-z*z))*.90, y, z)), s, th, span, ln, sw)
for _n, _p in (('ophan', ''), ('ophan_a', 'a'), ('ophan_b', 'b'), ('ophan_w', 'w')): REG[_n] = lambda M, p=_p: _ophan(M, p)

@model
def thopter(M):
    # the wheel of eyes that somebody flies: a great eye you sit inside, wheels within wheels around it, six wings. y is ahead
    M.flies = True; M.fine = 4.; C = Vector((0,.9,3.5)); w, l = 1.42, 2.15; M.ball('feather', C, 1., (w,l,w), 40)
    at = lambda r0, r1, lift: [(max(.004, r0+(r1-r0)*i/8), l*math.sqrt(max(0, 1-((r0+(r1-r0)*i/8)/w)**2))+lift) for i in range(8, -1, -1)]; face = (-90,0,0)
    M.lathe('gild', C, at(1.02,1.16,.035), 44, rot=face); M.lathe('holy', C, at(0,1.04,.02), 44, rot=face); gleam(M, C+Vector((0,l*.55,0)), 2.3, 20)
    for i in range(16): a = i*tau/16; M.tube('gild', [C+Vector((cos(a)*r, l*math.sqrt(1-(r/w)**2)+.035, sin(a)*r)) for r in (.52,.70,.88,1.03)], .018, 5)   # the iris is the glass you look through
    for k in range(3):   # the back of the head wears feathers
        n = 16; y = -.15-.62*k; r = w*math.sqrt(1-(y/l)**2); bm = bmesh.new()
        for i in range(n): a = (i+.5*(k % 2))*tau/n; o = Vector((cos(a),0,sin(a))); plume(bm, C+o*r*.98+Vector((0,y,0)), (Vector((0,-1,0))-o*(.10+.24*k)).normalized(), Vector((-sin(a),0,cos(a))), 1.25, r*3.2/n, .04)
        tidy(bm); put(M, ('peach','feather','lilac')[k], bm)
    M.box('gild', (0,1.2,.92), (3.0,.50,.08), bevel=.02); M.box('sail', (0,1.2,.99), (2.5,.42,.09), bevel=.035); [M.tube('gild', [(s*.9,1.2,2.55),(s*1.40,1.2,.95)], .028, 6) for s in (-1,1)]; [M.ball('gild', (s*1.40,1.2,.90), .07, (1,1,1), 10) for s in (-1,1)]   # a bench on two cords under the eye, for whoever comes along
    H = Vector((0,0,C.z))   # the hinge of the wheels, where the pilot's head is
    for k, (m, r, d, eyes) in enumerate((('gild',3.02,.66,12),('peach',2.40,.50,10),('lilac',1.90,.36,8))): M.part('ring%d' % k, H); wheel_(M, m, H, (0,1,0), r, d, eyes, 'peach' if m == 'gild' else 'gild')
    for s, q in ((-1,'L'),(1,'R')):
        for k, (th, z, span, ln, y, sw) in enumerate(((58,1.35,6.8,3.9,-.50,.12),(14,.30,8.6,4.5,-.22,.20),(-36,-1.05,6.4,3.5,.05,.05))): r = H+Vector((s*math.sqrt(3.0**2-z*z)*.93, y, z)); M.part('wing%d%s' % (k, q), r); pinion(M, r, s, th, span, ln, sw)

# ---- the cherubim that carry: the parts and joints Lifter.KIT asks for, wearing feathers and wheels
def wheel_(M, m, c, n, r, w, eyes=0, lid='peach', fat=.62, a0=0.):
    """A ring around the axis n with eyes on its outer side, r to the middle of the band, w wide."""
    n = Vector(n).normalized(); X = side(n); Y = n.cross(X); c = Vector(c); seg = 56 if r > 2 else 36; bm = bmesh.new()
    V = [[bm.verts.new(c+(X*cos(a)+Y*sin(a))*(r+w*.5*cos(b))+n*w*fat*sin(b)) for b in [j*tau/8 for j in range(8)]] for a in [i*tau/seg for i in range(seg)]]
    [bm.faces.new((V[i][j], V[(i+1)%seg][j], V[(i+1)%seg][(j+1)%8], V[i][(j+1)%8])) for i in range(seg) for j in range(8)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
    for i in range(eyes): a = a0+i*tau/eyes; o = X*cos(a)+Y*sin(a); e = (o+n*(.9 if i % 2 else -.9)).normalized(); eye_(M, c+o*r+e*w*.45, e, w*.40, o.cross(n), lid, seg=8)
def coat(M, B, y0, y1, n, m, long, wide, mats, skip=lambda y, a: False):
    """Rows of feathers over a body, tail first, so that each row lies on the one behind it. B(y, a): point, a from 0 to 1 around."""
    G = {}
    for i in range(n):
        y = y0+(y1-y0)*(i+.5)/n
        for j in range(m):
            a = (j+.5*(i % 2))/m
            if skip(y, a): continue
            q = B(y, a); x = (B(y, a+.02)-B(y, a-.02)).normalized(); d = (B(y-.3*long, a)-q).normalized(); o = d.cross(x).normalized(); o = -o if o.dot(q-Vector((0,q.y,0))) < 0 else o; x = o.cross(d) if x.cross(d).dot(o) > 0 else x
            plume(G.setdefault(mats[i % len(mats)], bmesh.new()), q+o*.04*wide, (d+o*.10).normalized(), x, long, wide, .04)
    for k, bm in G.items(): tidy(bm); put(M, k, bm)
def vane(M, root, tip, s, L, lift=.10, n=9, rows=ROWS):
    """A wing held flat: feathers trail back along -Y from an arm that runs from root to tip."""
    root, tip = Vector(root), Vector(tip); sp = (tip-root).length; e = (tip-root).normalized(); up = Vector((0,0,1)); A = lambda q: root+(tip-root)*q+up*sp*lift*sin(q*pi)
    for i, (m, k, _, h) in enumerate(rows):
        bm = bmesh.new(); c = max(3, n-i)
        for j in range(c): q = (j+.5)/c; d = (Vector((0,-1,0))+e*(.10+.55*q*q)-up*.10).normalized(); x = d.cross(up).normalized()*s; plume(bm, A(q)+up*sp*(.02+h*.22+.006*(j % 2))+Vector((0,sp*.03,0)), d, x, L*k*(.80+.30*sin(q*pi)), sp*.66/c*1.5, -.05)
        tidy(bm); put(M, m, bm)
    M.tube('gild', [A(i/10) for i in range(11)], sp*.050, 10, sp*.034)
def reach(M, k, A, B):
    """Arm and hand: a rounded upper arm, a forearm in a feather cuff, gilded bands, two fingers and a thumb. Same joints as crane_arm in models.py."""
    def cuff(z, r, l, m, n=9):
        bm = bmesh.new()
        for i in range(n): a = i*tau/n; o = Vector((cos(a), sin(a), 0)); plume(bm, o*r+Vector((0,0,z)), (o*.26-Vector((0,0,1))).normalized(), Vector((-sin(a), cos(a), 0)), l, r*tau/n*1.5, -.06)
        tidy(bm); put(M, m, bm)
    def band(z, r, h): M.lathe('gild', (0,0,z), [(r*.9,-h),(r*1.10,-h*.8),(r*1.18,0),(r*1.10,h*.8),(r*.9,h)], 16)
    M.part('thigh', (0,0,0)); M.ball('gild', (0,0,0), 1.02*k, seg=18); M.lathe('peach', (0,0,0), [(.02,-A),(.62*k,-A+.1*k),(.72*k,-A*.86),(.98*k,-A*.55),(1.04*k,-A*.34),(.86*k,-A*.10),(.6*k,0),(.02,.1*k)], 16); cuff(-A*.06, .80*k, A*.52, 'lilac'); band(-A*.80, .72*k, .26*k)
    M.part('shin', (0,0,0)); M.ball('gild', (0,0,0), .86*k, seg=18); M.lathe('peach', (0,0,0), [(.02,-B),(.40*k,-B+.1*k),(.42*k,-B*.88),(.62*k,-B*.52),(.86*k,-B*.22),(.80*k,-B*.08),(.55*k,0),(.02,.1*k)], 16); cuff(-B*.05, .74*k, B*.40, 'lilac', 10); cuff(-B*.02, .80*k, B*.22, 'feather', 9); [band(-B*t, r*k, .22*k) for t, r in ((.62,.60),(.90,.44))]
    P = lambda y, Q: [Vector((x*k, y*k, h*k)) for x, h in Q]
    M.part('claw', (0,0,0)); M.ball('gild', (0,0,0), .72*k, (1,1.7,1), 18)
    for y in (-1.0, 1.0): M.tube('peach', P(y, [(0,0),(.12,-.8),(0,-1.6),(-.45,-2.35),(-1.1,-2.80),(-1.75,-2.92)]), .50*k, 10, .34*k); M.tube('gild', P(y, [(-1.6,-2.92),(-2.1,-2.86),(-2.75,-2.55)]), .36*k, 10, .06*k)
    M.part('thumb', (0,0,0)); M.tube('peach', P(0, [(0,0),(-.7,.25),(-1.45,.05),(-1.95,-.42)]), .52*k, 10, .34*k); M.tube('gild', P(0, [(-1.86,-.32),(-2.2,-.8),(-2.32,-1.35)]), .35*k, 10, .06*k)
def rim(M, k, R, C, eyes):
    """What lifts: two wheels full of eyes, a turning flower of feathers in each. Wheel axis is Z."""
    M.part('pod', (0,0,0))
    for c in C: wheel_(M, 'gild', (0,c,0), (0,0,1), R+.36*k, .66*k, eyes, 'peach', .85, .35)
    for x in (-1, 1): M.ball('peach', (x*1.0*k,0,0), .55*k, (1,1.2,1), 12)
    M.part('fan', (0,0,0))
    for i, (m, r, n, tw, w) in enumerate((('peach', 1., 8, 24, .80), ('lilac', .62, 8, 30, .62))):
        bm = bmesh.new()
        for j in range(n): a = (j+.5*i)*tau/n; o = Vector((cos(a), sin(a), 0)); t = Vector((-sin(a), cos(a), 0)); x = t*cos(math.radians(tw))-Vector((0,0,1))*sin(math.radians(tw)); plume(bm, o*.18*R+Vector((0,0,.10*k*i)), o, x, R*(r-.20), R*w*.62, .03)
        tidy(bm); put(M, m, bm)
    M.ball('feather', (0,0,.05*k), .20*R, (1,1,.75), 18); [eye_(M, Vector((0,0,s*.12*R)), Vector((0,0,s)), .13*R, Vector((0,1,0))) for s in (-1, 1)]
def tube_body(secs):
    """secs: (y, half width, half height, height of the middle), from tail to head."""
    def at(y):
        i = 0
        while i < len(secs)-2 and y > secs[i+1][0]: i += 1
        a, b = secs[i], secs[i+1]; t = min(max((y-a[0])/(b[0]-a[0]), 0), 1); t = t*t*(3-2*t); return [a[q]+(b[q]-a[q])*t for q in (1,2,3)]
    def B(y, a): w, h, z = at(y); return Vector((cos(a*tau)*w, y, z+sin(a*tau)*h))
    return B
def torso(M, B, y0, y1, n=22, m=20):
    bm = bmesh.new(); V = [[bm.verts.new(B(y0+(y1-y0)*i/n, j/m)) for j in range(m)] for i in range(n+1)]; [bm.faces.new((V[i][j], V[i+1][j], V[i+1][(j+1)%m], V[i][(j+1)%m])) for i in range(n) for j in range(m)]; bm.faces.new(V[0]); bm.faces.new(V[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'lilac', bm)
def train(M, y, z, r, L, n, w):
    """The tail: a fan of long feathers, an eye near the end of each second one."""
    for i in range(n):
        q = (i/(n-1)-.5)*2; d = Vector((q*.62, -1, .20+.16*cos(q*pi*.5))).normalized(); x = d.cross(Vector((0,0,1))).normalized(); bm = bmesh.new(); l = L*(1-.22*abs(q)); p = Vector((q*r, y, z+.03*L*(i % 2))); plume(bm, p, d, x, l, w, .10); tidy(bm); put(M, ('lilac', 'peach')[i % 2], bm)
        if i % 2: eye_(M, p+d*l*.84+Vector((0,0,1))*l*.10, Vector((0,.15,1)), w*.26, x)
def raise_(M, root, th, span, L, sw, eyes):   # the wings it lifts above itself, parts of their own so that they can beat
    for s, q in ((-1,'L'),(1,'R')): M.part('wing'+q, (s*root[0],root[1],root[2])); pinion(M, Vector((s*root[0],root[1],root[2])), s, th, span, L, sw, eyes=eyes)
@model
def airlifter(M):
    # the cherub: carries the giants, 55 m long. The head is a glass eye that somebody flies from, so its facets are those of cab_airlifter
    M.flies = True; M.fine = 7.; B = tube_body([(-17,.9,.9,1.2),(-13,2.6,2.3,.6),(-4,3.9,3.3,.4),(6,4.1,3.5,.4),(14,3.3,2.8,.2),(17.4,2.7,2.3,-.2)]); torso(M, B, -17, 17.4); coat(M, B, -14.5, 16.8, 9, 13, 5.6, 2.9, ('feather','feather','peach'), lambda y, a: .62 < a < .88)
    H = Facet([(17.4,(1.5,-2.9),(2.9,-2.0),(3.6,-.2),(2.8,1.6),(.9,2.3)),(21.0,(1.4,-3.1),(2.7,-2.2),(3.4,-.6),(2.5,1.0),(.7,1.6)),(24.2,(.9,-2.8),(1.8,-2.2),(2.3,-1.2),(1.6,-.1),(.45,.3)),(25.8,(.4,-2.4),(.8,-2.1),(1.0,-1.6),(.7,-1.1),(.2,-.9))])
    for i in range(3):
        for j in range(10): pane(M, 'glass' if i < 2 else 'holy', H.cell(i, j), (0,1,0,1), .06, 0, .05, .02)
        r = H.k[i]; [M.tube('gild', [r[j], r[(j+1)%10]], .22 if i == 0 else .10, 6) for j in range(10)]; [M.tube('gild', [r[j], H.k[i+1][j]], .08, 5) for j in range(10)]
    gleam(M, (0,24.9,-1.6), 3.6, 20); wheel_(M, 'gild', (0,17.0,-.3), (0,1,0), 3.75, .95, 10, 'lilac'); wheel_(M, 'gild', (0,1.0,.4), (0,1,.0), 7.0, 1.15, 14, 'peach'); wheel_(M, 'lilac', (0,1.0,.4), (.0,.86,.5), 5.75, .80, 0)
    train(M, -14.8, 1.0, 1.0, 14.5, 9, 2.5)
    for s in (-1, 1):
        for y in (-12., 12.): vane(M, (s*2.4,y+.6,1.0), (s*16.4,y+.4,.5), s, 9.6, .10, 9)
        for y in (-14.5, 15.0): M.ball('gild', (s*3.3,y,-1.1), 1.35, seg=18)
        for y in (-13.6, -1.4): M.lathe('gild', (s*3.1,y,-4.3), [(.02,0),(.75,0),(1.0,.3),(.92,1.4),(.6,2.0),(.02,2.0)], 16)
    raise_(M, (2.2,1.5,2.9), 52, 15.5, 9.5, .30, 2); rim(M, 1., 3.05, (-3.45,3.45), 8); reach(M, 1., 7.5, 15.5); crane_hook(GILD(M), 1.)
@model
def liftwing(M):
    # the small sister, for harvesters: one pair of double wheels, a plain eye for a head
    M.flies = True; M.fine = 2.5; B = tube_body([(-4.8,.25,.25,.2),(-3.4,.75,.66,.1),(0,1.08,.95,.08),(3,.95,.85,.05),(4.6,.6,.55,-.02)]); torso(M, B, -4.8, 4.6, 12, 16); coat(M, B, -4.0, 4.4, 6, 10, 2.1, 1.05, ('feather','peach'), lambda y, a: .62 < a < .88)
    M.ball('feather', (0,5.1,-.05), 1.0, seg=30); C = Vector((0,5.1,-.05)); at = lambda r0, r1, lift: [(max(.004, r0+(r1-r0)*i/6), math.sqrt(1-(r0+(r1-r0)*i/6)**2)+lift) for i in range(6, -1, -1)]; M.lathe('gild', C, at(.60,.72,.02), 32, rot=(-90,0,0)); M.lathe('holy', C, at(0,.62,.014), 32, rot=(-90,0,0)); gleam(M, C+Vector((0,.5,0)), 1.5, 20); wheel_(M, 'gild', (0,4.35,0), (0,1,0), 1.22, .30, 8, 'lilac'); wheel_(M, 'gild', (0,-.2,.1), (0,1,0), 2.05, .36, 10, 'peach')
    train(M, -4.2, .2, .3, 4.4, 7, .85)
    for s in (-1, 1): vane(M, (s*.7,.7,.3), (s*4.5,.5,.14), s, 3.3, .10, 7); [M.ball('gild', (s*.84,y,-.3), .42, seg=14) for y in (-3.0, 2.5)]
    raise_(M, (.62,.5,.8), 52, 4.7, 3.0, .30, 1); rim(M, .34, 1.05, (-1.25,1.25), 6); reach(M, .306, 2.6, 4.9)
def GILD(M):
    add = M._add; M._add = lambda bm, m, *a, **k: add(bm, dict(strut='gild', gold='gild', steel='feather').get(m, m), *a, **k); return M

# ---- built over the garden
def arch(M, m, at, w, h, d, t, rot=0, n=12):
    """A pointed arch standing on `at`, w wide inside, h to the point, d deep, t thick."""
    A = []; spring = h-w*.92
    for i in range(n+1): a = i/n*math.acos(.5/1.0); A.append((w*.5-w*(1-cos(a)), spring+w*sin(a)*1.06))
    I = [(w*.5,0)]+A; O = [(w*.5+t,0)]+[(x+t*(.55+.45*(1-k/n)), z+t*.9*(k/n)) for k, (x, z) in enumerate(A)]; bm = bmesh.new(); Q = Matrix.Rotation(math.radians(rot), 3, 'Z'); at = Vector(at)
    for s in (-1,1):
        F = [[bm.verts.new(at+Q @ Vector((s*x, y, z))) for x, z in P] for P, y in ((I,-d/2),(O,-d/2),(O,d/2),(I,d/2))]
        for a, b in ((0,1),(1,2),(2,3),(3,0)):
            for i in range(len(I)-1): bm.faces.new((F[a][i], F[b][i], F[b][i+1], F[a][i+1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, smooth=False)
def spire(M, m, at, r, h, crockets=5):
    x, y, z = at; M.lathe(m, at, [(r,0),(r*1.12,.02*h),(r*.92,.05*h),(r*.55,.45*h),(r*.10,.97*h),(.02,h)], 8); [M.ball(m, (x+cos(a)*r*(1-.80*t)*.98, y+sin(a)*r*(1-.80*t)*.98, z+h*(.08+.80*t)), r*.13, (1,1,1.4), 6) for t in [i/crockets for i in range(crockets)] for a in [k*tau/4+pi/8 for k in range(4)]]; M.ball('gild', (x,y,z+h), r*.16, seg=8)
@model
def organ(M):
    # the smelter: a chapel front with a furnace for a rose window, and organ pipes that smoke
    M.box('marble', (0,0,-.8), (7.8,7.4,1.5), taper=(.98,.98), bevel=.08); M.box('concrete2', (0,-.3,.6), (6.4,5.8,7.2), taper=(.94,.94), bevel=.10); M.poly('copper', [(-3.35,-.1),(3.35,-.1),(0,4.1)], 5.6, (0,2.45,7.7), (90,0,0), bevel=.05)
    for x in (-3.3,3.3):
        for y in (2.4,-.4,-2.9): M.box('marble', (x,y,.4), (.75,.85,6.6), taper=(.72,.72), bevel=.05); spire(M, 'marble', (x,y,6.9), .34, 3.0)
    arch(M, 'marble', (0,2.75,.6), 2.0, 3.9, .7, .42); arch(M, 'marble', (0,2.95,.6), 2.75, 4.7, .45, .34); M.box('dark', (0,2.55,.6), (2.0,.2,3.0), bevel=0); M.box('glow', (0,2.62,.7), (1.6,.1,1.3), bevel=0)
    c = Vector((0,2.72,6.7)); M.lathe('marble', c, [(1.55,-.25),(1.95,-.25),(1.95,.32),(1.72,.40),(1.55,.20),(1.55,-.25)], 40, rot=(-90,0,0)); M.lathe('stained', c, [(.01,.02),(1.6,.02),(1.6,.06),(.01,.06)], 40, rot=(-90,0,0))
    for i in range(12): a = i*tau/12; o = Vector((cos(a),0,sin(a))); M.tube('dark', [c+o*.42+Vector((0,.12,0)), c+o*1.6+Vector((0,.12,0))], .055, 6); M.tube('dark', [c+o*1.08+Vector((0,.12,0))+Vector((cos(b),0,sin(b)))*.27 for b in [k*tau/12 for k in range(13)]], .035, 5)
    M.tube('gild', [c+Vector((cos(b),.12/.42,sin(b)))*.42 for b in [k*tau/20 for k in range(21)]], .07, 6)
    H = [6.5,8.2,10.2,12.6,14.6,12.6,10.2,8.2,6.5]
    for i, h in enumerate(H): x = (i-4)*.66; y = -2.6-.30*(4-abs(i-4))*.4; M.lathe('gild' if i % 2 == 0 else 'copper', (x,y,3.0), [(.10,0),(.27,.9),(.29,1.0),(.29,h),(.34,h+.05),(.34,h+.22),(.27,h+.22),(.25,h-.4)], 18); M.box('dark', (x,y+.27,4.15), (.24,.06,.36), bevel=.0)
    for x in (-1.9,1.9): spire(M, 'marble', (x,2.75,7.0), .42, 4.6); M.box('marble', (x,2.75,.6), (.62,.6,6.6), bevel=.04)
    spire(M, 'gild', (0,2.4,11.3), .20, 2.6)
def petal(M, m, at, d, n, L, W, cup=.25, bend=.3, tip=.35, rows=7, cols=4, thick=.03):
    """One petal of a flower somebody built: from `at` along d, n is the side that looks up. cup: its edges rise, bend: its end falls back."""
    at, d, n = Vector(at), Vector(d).normalized(), Vector(n); n = (n-d*n.dot(d)).normalized(); x = d.cross(n); bm = bmesh.new(); T = []
    for off in (0., thick):
        g = []
        for j in range(rows+1):
            t = j/rows; w = W*.5*(sin(pi*min(1., (t*.86+.14))**(1.25-tip))**.75 if t < 1 else .0)+(.02 if t == 1 else 0); c = at+d*L*(t-.12*abs(bend)*t*t)+n*L*bend*(-t*t+.55*t)
            g.append([bm.verts.new(c+x*w*(2*i/cols-1)+n*(cup*w*(2*i/cols-1)**2-off*(1-.6*t))) for i in range(cols+1)])
        T.append(g)
    for k, g in enumerate(T):
        for j in range(rows):
            for i in range(cols): q = (g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i]); bm.faces.new(q if k == 0 else q[::-1])
    A, B = T; rim = [(j, 0) for j in range(rows+1)]+[(rows, i) for i in range(1, cols+1)]+[(j, cols) for j in range(rows-1, -1, -1)]+[(0, i) for i in range(cols-1, 0, -1)]
    for a, b in zip(rim, rim[1:]+rim[:1]): bm.faces.new((A[a[0]][a[1]], A[b[0]][b[1]], B[b[0]][b[1]], B[a[0]][a[1]]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def tongues(M, at, r, h, n, seed=1, fat=.75, code=9):
    """A fire: tongues that rise from where they stand while it burns and sink to embers when it does not."""
    rng = random.Random(seed); at = Vector(at)
    for i in range(n):
        a = i*2.4; q = r*math.sqrt((i+.3)/n); o = at+Vector((cos(a)*q, sin(a)*q, 0)); H = h*(1.05-.62*(q/r)**1.5)*rng.uniform(.75, 1.1); w = (.15+.09*rng.random())*(r**.5)*fat*(1.25 if q < r*.5 else 1); lean = Vector((-cos(a), -sin(a), 0))*q*.55; tw = rng.uniform(-1, 1)
        P = [o+lean*t+Vector((sin(t*5+tw*3)*w*.45, cos(t*4+tw*5)*w*.45, H*t)) for t in (0,.12,.28,.46,.64,.82,1)]; M.rig(code, tuple(o)); bm = bmesh.new(); R = []
        for p, k in zip(P, (.55,.95,1.0,.78,.50,.24,.02)): R.append([bm.verts.new(p+Vector((cos(b), sin(b), 0))*w*k) for b in [j*tau/6 for j in range(6)]])
        for u, v in zip(R, R[1:]):
            for j in range(6): bm.faces.new((u[j], u[(j+1)%6], v[(j+1)%6], v[j]))
        put(M, 'halo' if i < n*.30 else 'gild' if i % 3 == 0 else 'glow', bm); M.rig()
@model
def windtrap(M):
    # the dew lily: a white cup six metres tall that drinks the morning air. What it gathers falls from its lip into a basin
    M.fine = .8; rng = random.Random(4); plinth(M, 4, .28); M.lathe('marble', (0,.55,.20), [(1.05,0),(1.18,.08),(1.20,.62),(1.12,.70),(1.00,.66),(.96,.20),(.02,.20)], 36); M.lathe('water', (0,.55,.20), [(.98,.52),(.02,.52)], 32); M.lathe('gild', (0,.55,.20), [(1.17,.58),(1.23,.61),(1.23,.68),(1.15,.72),(1.17,.58)], 36)
    S = [Vector(q) for q in ((0,-1.15,.2),(.05,-1.25,1.2),(.02,-1.20,2.3),(-.02,-.92,3.3),(0,-.50,4.05))]; M.tube('stem', S, .24, 14, .17); [M.lathe('gild', tuple(S[k]), [(.20,-.05),(.29,-.03),(.29,.03),(.20,.05),(.20,-.05)], 18, rot=(-8*k,0,0)) for k in (1,3)]
    for a, l, w in ((-.5,1.9,.85),(1.1,1.5,.70),(3.5,1.8,.80),(2.5,1.3,.62),(4.7,1.4,.65)): petal(M, 'stem', S[0]+Vector((cos(a)*.15, sin(a)*.15, .06)), (cos(a)*.75, sin(a)*.55, 1.0), (-cos(a), -sin(a), .7), l, w, .35, .75, .2)
    ax = Vector((0,.56,1)).normalized(); c = S[-1]; e1 = Vector((1,0,0)); e2 = ax.cross(e1); ring_ = lambda a: e1*cos(a)+e2*sin(a)
    M.lathe('stem', c, [(.16,-.12),(.30,.02),(.40,.22),(.36,.34),(.02,.36)], 20, rot=(-29.2,0,0))
    for k, (m, L, W, up) in enumerate((('marble',2.35,1.38,1.05),('white',2.25,1.22,1.55))):
        for i in range(3 if k else 3): a = (i+.5*k)*tau/3+pi/2+(pi/3 if k else 0)*0; o = ring_(a); petal(M, m, c+ax*.18+o*.20, o*.80+ax*up, ax-o*.6, L, W, .55, .62, .42, 9, 6, .035)
    for i in range(6): a = i*tau/6+.3; o = ring_(a); p = c+ax*.25; q = [p+o*.05, p+ax*.7+o*.12, p+ax*1.25+o*.30, p+ax*1.60+o*.52]; M.tube('gild', q, .030, 7, .022); M.ball('gild', q[-1], .085, (1,1,.6), 10)
    M.tube('stem', [c+ax*.2, c+ax*1.2, c+ax*1.75], .06, 8, .045); M.ball('peach', c+ax*1.80, .12, (1,1,.8), 12)
    lip = Vector((0,.62,4.85))
    for i in range(4): M.rig(10, (0,.55+.12*((i*7)%3-1),4.70)); M.lathe('water', (.30*cos(i*2.1),.55+.30*sin(i*2.1),4.62), [(.002,-.10),(.055,-.05),(.065,0),(.040,.08),(.002,.20)], 10); M.rig()
    M.ball('glowblue', (1.55,1.55,.55), .07); M.cyl('marble', (1.55,1.55,.26), .09, .24, seg=12)
@model
def turbine(M):
    # the wind flower: petals on a tall stem. It is the first thing a crew builds, so it is seen from everywhere
    M.fine = .9; plinth(M, 4, .3); M.lathe('marble', (0,0,.22), [(.95,0),(.98,.10),(.80,.22),(.62,.52),(.50,.70),(.02,.72)], 28); M.lathe('gild', (0,0,.80), [(.50,0),(.58,.02),(.58,.10),(.48,.12),(.50,0)], 24)
    S = [Vector((.05*sin(t*5), 0-.10*sin(t*3), .85+6.0*t)) for t in [i/12 for i in range(13)]]; M.tube('stem', S, .34, 16, .17)
    for t, a, l in ((.02,.4,1.9),(.02,2.5,1.7),(.02,4.6,1.8),(.30,1.2,1.25),(.42,4.0,1.15),(.62,2.4,.80)): p = S[int(t*12)]; o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', p+o*.18, o*.95+Vector((0,0,.85)), Vector((0,0,1))-o*.6, l, l*.42, .35, .70, .25)
    M.lathe('stem', (0,-.42,7.25), [(.02,-.05),(.20,.0),(.40,.30),(.46,.75),(.36,1.05),(.02,1.08)], 22, rot=(-90,0,0))
    for i in range(7): a = i*tau/7; o = Vector((cos(a),0,sin(a))); petal(M, 'stem', Vector((0,.40,7.25))+o*.36, o*.9+Vector((0,.35,0)), Vector((0,1,0)), .62, .34, .2, .5, .1)
    M.tube('stem', [S[-1], S[-1]+Vector((0,-.05,.25)), Vector((0,-.1,7.25))], .19, 12)
    M.part('rotor', (0,.95,7.25)); C = Vector((0,.92,7.25)); M.lathe('gild', (0,.70,7.25), [(.02,-.05),(.42,0),(.50,.10),(.44,.26),(.24,.40),(.02,.44)], 28, rot=(-90,0,0))
    for i in range(16): a = i*2.4; q = .40*math.sqrt((i+.5)/16); M.ball('copper', (cos(a)*q, 1.12-.25*q*q*4*.4, 7.25+sin(a)*q), .045, seg=8)
    for i in range(6):   # each a little turned about its own length, or the wind would find no hold
        a = i*tau/6; o = Vector((sin(a),0,cos(a))); f = Vector((cos(a),0,-sin(a))); petal(M, ('sail','white')[i % 2], C+o*.34-Vector((0,.06,0)), o, Vector((0,1,0))+f*.55, 3.05, 1.42, .16, .16, .30, 9, 6, .05); M.tube('gild', [C+o*.30-Vector((0,.03,0)), C+o*1.0+Vector((0,.02,0)), C+o*1.7+Vector((0,.05,0))], .045, 7, .015)
@model
def solar(M):
    # the great sunflower: its face follows the sun
    M.fine = .8; plinth(M, 4, .25); M.lathe('concrete', (0,0,.18), [(.80,0),(.82,.10),(.55,.24),(.40,.40),(.02,.42)], 26); S = [Vector((.05*sin(t*4),-.10*sin(t*pi),.45+1.95*t)) for t in [i/8 for i in range(9)]]; M.tube('stem', S, .22, 14, .15)
    for a, l, z in ((.3,1.55,0),(2.2,1.45,1),(3.6,1.55,0),(5.2,1.40,1)): o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', S[z]+o*.12, o+Vector((0,0,.62)), Vector((0,0,1)), l, l*.52, .30, .72, .3)
    H = Vector((0,0,2.55)); Q = Matrix.Rotation(math.radians(24), 3, 'X'); u = lambda *q: H+Q @ Vector(q); up = Q @ Vector((0,0,1)); M.part('panel', tuple(H))
    M.lathe('stem', tuple(H), [(.10,-.26),(.45,-.20),(.95,-.06),(.98,.0),(.02,.0)], 28, rot=(24,0,0)); M.lathe('leather', tuple(H), [(.98,-.02),(1.02,.05),(.92,.13),(.55,.10),(.02,.06)], 32, rot=(24,0,0))
    for i in range(150):   # the seeds are what drinks the light: glass in the spiral every sunflower grows
        a = i*2.39996; r = .90*math.sqrt((i+.5)/150); M.ball('glass' if (i // 5) % 2 else 'copper', u(cos(a)*r, sin(a)*r, .075+.06*(r/.9)**2), .046, (1,1,.75), 6)
    for k, (n, L, W, m) in enumerate(((16,.98,.44,'duck'),(16,.84,.40,'gild'))):
        for i in range(n): a = (i+.5*k)*tau/n; o = Q @ Vector((cos(a), sin(a), 0)); petal(M, m, u(cos(a)*.90, sin(a)*.90, .03-.05*k), o+up*(.10+.18*k)*(1 if i % 2 else .4), up, L*(1+.08*sin(i*2.7)), W, .25, .22*(1 if i % 3 else -.2), .15, 6, 4, .025)
def fieldstone(M, m, c, r, scale, seed, turn=0., wild=.22, sub=2):
    """A stone as it lay in the field: nobody has lifted up a tool upon it."""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); o = Vector((seed*3.7, seed*1.3, seed*2.1)); Q = Matrix.Rotation(turn, 3, 'Z')
    for v in bm.verts:   # a few flat sides, as where it broke, and the rest worn round
        n = v.co.normalized(); k = 1+wild*noise.noise(n*1.3+o)+wild*.35*noise.noise(n*3.1+o)
        for i in range(5): d = Vector((sin(seed*9+i*2.4), cos(seed*5+i*2.4), sin(seed*7+i*1.7))).normalized(); a = n.dot(d); k = min(k, .82/a) if a > .5 else k
        v.co = Vector(c)+Q @ Vector((n.x*k*r*scale[0], n.y*k*r*scale[1], n.z*k*r*scale[2]))
    put(M, m, bm)
@model
def altar(M):
    # an altar of whole stones: "thou shalt not build it of hewn stone", and no steps go up to it (Exodus 20:25). What burns on it is the offering
    M.fine = .45; M.floor = .30; rng = random.Random(25); k = 0
    M.lathe('rock', (0,0,-.35), [(1.60,0),(1.52,.30),(1.40,.38),(.02,.38)], 40, wild=.10)
    for i in range(15): a = i*tau/15; fieldstone(M, ('stone','rock','stone')[i % 3], (cos(a)*1.58, sin(a)*1.58, .0), .36, (1.10,.80,.24), 110+i, a+pi/2, .14)   # flat stones trodden into the ground
    for z, w, n, r in ((.30,1.18,11,.40),(.74,1.06,10,.36),(1.10,.98,9,.34)):   # three courses, each on the gaps of the one below
        for i in range(n): a = (i+.5*(k % 2)+rng.uniform(-.12,.12))*tau/n; q = (abs(cos(a))**4+abs(sin(a))**4)**-.25; fieldstone(M, ('rock','stone','marble','rock')[rng.randrange(4)], (cos(a)*w*q*.86, sin(a)*w*q*.86, z), r*rng.uniform(.92,1.12), (1.12,.92,.74), k*1.7+i, a+pi/2); k += 1
        k += 1
    M.lathe('rock', (0,0,.1), [(.95,0),(.90,1.12),(.02,1.14)], 14)   # earth and small stones fill it
    for i in range(9): a = i*tau/9+.2; fieldstone(M, 'stone', (cos(a)*.62, sin(a)*.62, 1.34), .30, (1.15,1.0,.40), 40+i, a, .16)
    for i, (x, y) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))): fieldstone(M, 'marble', (x*.62, y*.62, 1.50), .20, (.78,.78,1.45), 60+i, i, .14)   # its four horns
    for i in range(5): a = .5+i*.2; [M.tube('bark', [Vector((-.62,(i-2)*.17,1.46+.02*(i%2))), Vector((0,(i-2)*.18,1.50)), Vector((.60,(i-2)*.16,1.46))], .070, 9, .055)]
    for i in range(4): M.tube('bark', [Vector(((i-1.5)*.26,-.55,1.60)), Vector(((i-1.5)*.24,.0,1.63)), Vector(((i-1.5)*.27,.52,1.60))], .065, 9, .050)
    M.ball('glow', (0,0,1.56), .34, (1.2,1.1,.30), 14); tongues(M, (0,0,1.55), .46, 1.25, 16, 7, .30)
    # what is brought: a sheaf, a jar and a basket of first fruits
    for i in range(26): a = rng.uniform(0,tau); q = rng.uniform(.02,.13); e = Vector((-1.12+cos(a)*q*1.9, 1.22+sin(a)*q*1.9, .98+rng.uniform(-.08,.08))); M.tube('sail' if i % 4 else 'hull', [Vector((-1.12+cos(a)*q*1.5, 1.22+sin(a)*q*1.5, .08)), Vector((-1.12+cos(a)*q*.7, 1.22+sin(a)*q*.7, .50)), e], .017, 5); M.ball('hull', e+Vector((0,0,.05)), .034, (1,1,2.3), 7)
    M.tube('leather', [Vector((-1.12+cos(t)*.115, 1.22+sin(t)*.115, .50)) for t in [j*tau/14 for j in range(15)]], .022, 6)
    M.lathe('copper', (1.18,1.18,.08), [(.14,0),(.24,.12),(.27,.30),(.20,.50),(.13,.60),(.16,.66),(.12,.66),(.02,.56)], 22); M.lathe('gild', (1.18,1.18,.36), [(.262,0),(.275,.02),(.262,.04)], 22)
    M.lathe('leather', (.30,1.55,.08), [(.20,0),(.30,.20),(.32,.24),(.29,.24),(.02,.18)], 20); [M.ball(('fruit','petal','fruit','leafdark','sun')[j % 5], (.30+cos(j*2.4)*.055*math.sqrt(j), 1.55+sin(j*2.4)*.055*math.sqrt(j), .38-.004*j), .085, seg=10) for j in range(11)]
@model
def horeb(M):
    # the rock that gave water (Exodus 17:6): cleft from the top to its foot, and a stream comes out into a basin it has worn for itself
    M.fine = .4; M.floor = .25; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1)
    for v in bm.verts:
        n = v.co.normalized(); k = 1+.26*noise.noise(n*1.1+Vector((3,1,7)))+.10*noise.noise(n*2.7)+.035*noise.noise(n*7.); k *= 1+.05*sin(n.z*13+noise.noise(n*2)*3)
        for i in range(7): d = Vector((sin(i*2.4+.4), cos(i*2.4+.4), .25+.3*sin(i*1.7))).normalized(); a = n.dot(d); k = min(k, .86/a) if a > .5 else k
        q = Vector((n.x*k*1.05, n.y*k*.92, n.z*k*1.55+.95)); w = .05+.16*max(0, 1-q.z/2.6); mid = .10*sin(q.z*2.3)+.04*sin(q.z*6)
        if q.y > -.10: t = max(0, 1-abs(q.x-mid)/w); q.y -= (q.y+.10)*min(1, t*1.8)*.80   # the cleft
        v.co = q+Vector((0,-.35,-.05))
    put(M, 'rock', bm)
    for i, (x, y, r) in enumerate(((-1.15,.25,.42),(1.12,-.05,.48),(.86,-.95,.40),(-.95,-.90,.46),(-1.42,.95,.22),(1.38,.85,.26))): fieldstone(M, ('rock','stone')[i % 2], (x,y,r*.32), r, (1.1,1,.80), 80+i, i)
    for i in range(13): a = -.35+i*(pi+.7)/12; fieldstone(M, ('stone','rock','marble')[i % 3], (cos(a)*.98, 1.02+sin(a)*.72, .05), .20+.05*sin(i*3.), (1.15,.95,.70), 90+i, a+pi/2)   # the rim of the basin
    M.part('water', (0,.6,0)); M.lathe('water', (0,.98,.05), [(.76,0),(.02,.012)], 30)
    sheet(M, 'water', lambda u, v: Vector((.10*sin((1.55*(1-v)+.10)*2.3)*(1-v)+(u-.5)*(.13+.26*v), .02+.50*v**.7+.04*sin(u*9+v*4), 1.62*(1-v)**1.25+.07)), 8, 22, .02)
    for i in range(16): a = rng_(i); leaves(M, 'frond', [(Vector((cos(a)*(1.12+.1*sin(i*5)), 1.02+sin(a)*.88, .02)), Vector((cos(a+j)*.5, sin(a+j)*.5, 1)), .30+.14*sin(i*3+j)**2, .06, j) for j in range(5)])
def rng_(i): return -.2+i*(pi+.4)/15
@model
def generator(M):
    # the burning bush: it stands on an altar, burns, and is not consumed
    M.fine = .8; rng = random.Random(21); plinth(M, 4, .3); frustum(M, 'marble', (0,0), (1.40,1.40), (1.30,1.30), .25, .62, .04); frustum(M, 'stone', (0,0), (1.12,1.12), (1.04,1.04), .60, 1.42, .04); frustum(M, 'marble', (0,0), (1.24,1.24), (1.26,1.26), 1.40, 1.62, .04)
    for i in range(4):   # horns at the corners, a coal grate in every side
        a = i*pi/2; Q = Matrix.Rotation(a, 3, 'Z'); q = lambda *v: tuple(Q @ Vector(v)); M.tube('gild', [q(1.12,1.12,1.58), q(1.20,1.20,1.80), q(1.12,1.12,2.02)], .11, 10, .02); arch(M, 'marble', q(0,1.10,.64), .74, .76, .16, .10, i*90, 8); M.box('dark', q(0,1.06,.64), (.74,.10,.55), rot=(0,0,i*90), bevel=0); M.box('glow', q(0,1.10,.66), (.60,.05,.24), rot=(0,0,i*90), bevel=0); [M.cyl('gild', q(x,1.15,.66), .018, .50, seg=6, bevel=0) for x in (-.2,0,.2)]
    M.lathe('dark', (0,0,1.56), [(.98,.06),(.90,.12),(.02,.10)], 24); [M.ball('rust', (cos(i*2.4)*.86*math.sqrt(i/26), sin(i*2.4)*.86*math.sqrt(i/26), 1.70), rng.uniform(.09,.15), (1,1,.7), 7) for i in range(26)]
    T = []; [grow(M, 'bark', rng, Vector((cos(a)*.16, sin(a)*.16, 1.62)), Vector((cos(a)*.45, sin(a)*.45, 1)), .60, .075, 3, T, .35, .30, (2,3), .74, 7, 4) for a in (.4,2.5,4.6)]
    leaves(M, 'leafcrown', [(p+Vector([rng.uniform(-.16,.16) for _ in range(3)]), Vector([rng.uniform(-1,1), rng.uniform(-1,1), rng.uniform(-.2,1)]), rng.uniform(.17,.28), .11, rng.uniform(0,6)) for p, *_ in [(t[0] if isinstance(t, (tuple, list)) else t,) for t in T] for _ in range(9)])
    tongues(M, (0,0,1.62), .92, 3.0, 34, 3, .50)
    for s in (-1,1): M.rig(1, (s*1.52,0,1.02)); flywheel(M, (s*1.52,0,1.02), .54, .12, 'gild'); M.rig(); M.box('marble', (s*1.36,0,.28), (.16,.40,.86), bevel=.02)
@model
def reactor(M):
    # the pillar of fire that went before them by night: eight columns, two rings of gold that turn about each other, and wings bowed over it
    M.fine = 1.2; rng = random.Random(6); plinth(M, 8, .35); M.lathe('marble', (0,0,.25), [(3.55,0),(3.55,.30),(3.15,.32),(3.15,.62),(2.75,.64),(2.75,.94),(1.55,.96),(1.45,.80),(.02,.80)], 48); M.lathe('gild', (0,0,1.18), [(1.42,0),(1.58,.02),(1.58,.12),(1.42,.14),(1.42,0)], 40)
    for i in range(8):
        a = (i+.5)*tau/8; o = Vector((cos(a), sin(a), 0)); p = o*2.98; M.lathe('marble', (p.x,p.y,.55), [(.34,0),(.36,.10),(.27,.18),(.25,.30),(.21,4.05),(.27,4.15),(.36,4.30),(.36,4.42),(.02,4.42)], 16, lobes=8, depth=.05) ; M.lathe('gild', (p.x,p.y,4.62), [(.25,0),(.30,.03),(.30,.09),(.25,.12),(.25,0)], 14)
        tongues(M, p+Vector((0,0,4.96)), .20, .95, 4, 40+i)
    M.lathe('marble', (0,0,4.92), [(2.70,0),(3.26,0),(3.30,.10),(3.24,.26),(2.72,.26),(2.70,0)], 56); M.lathe('gild', (0,0,5.02), [(3.27,0),(3.33,.02),(3.33,.08),(3.27,.10),(3.27,0)], 56)
    tongues(M, (0,0,1.05), 1.30, 6.6, 44, 9); tongues(M, (0,0,3.6), .95, 4.1, 20, 13)
    for code, r, tilt in ((8,2.10,16),(11,2.42,-20)):   # wheels within wheels
        M.rig(code, (0,0,3.55)); Q = Matrix.Rotation(math.radians(tilt), 3, 'X'); c = Vector((0,0,3.55)); M.tube('gild', [c+Q @ Vector((cos(k/64*tau)*r, sin(k/64*tau)*r, 0)) for k in range(65)], .085, 10)
        for k in range(12): a = k*tau/12; o = Q @ Vector((cos(a), sin(a), 0)); M.ball('white', c+o*r, .17, (1,1,1), 14); M.ball('eye', c+o*(r+.10), .095, (1,1,1), 12)
        M.rig()
    for s in (-1,1):   # two wings that meet over the fire's back
        root = Vector((s*1.0,-3.35,1.2)); wing(M, 'feather', root, Vector((s*.42,.10,1)).normalized(), Vector((-s*.75,.10,.45)).normalized(), Vector((s*.75,-.10,-.45)).normalized(), 5.6, 18, 1.9, .60, 'gild', 3); M.box('marble', (s*1.0,-3.35,.3), (.6,.6,1.1), taper=(.8,.8), bevel=.04)

def watcher(M, c, r, wings=1.0, tilt=0., n=3):
    """An eye that keeps watch, looking along +Y, with a collar of gold and wings of its own."""
    c = Vector(c); M.lathe('white', c, [(.01,-r)]+[(r*sin(k*pi/16), -r*cos(k*pi/16)) for k in range(1, 14)]+[(r*.50,r*.866),(.02,r*.84)], 26, rot=(-90,0,0)); M.lathe('holy', c, [(r*.70,r*.66),(r*.66,r*.82),(r*.40,r*1.00),(.02,r*1.07)], 24, rot=(-90,0,0)); ring_(M, 'gild', c+Vector((0,r*.69,0)), Vector((0,1,0)), r*.73, r*.065, 28, 6); gleam(M, c+Vector((0,r*.55,0)), r*1.75)
    ring_(M, 'gild', c+Vector((0,r*.12,0)), Vector((0,1,0)), r*1.06, r*.13)
    for s in (-1,1):
        for k in range(n): a = .15+k*.55+tilt; o = Vector((s*cos(a), -.12, sin(a))); petal(M, ('white','lilac','peach')[k % 3], c+o*r*.95-Vector((0,r*.25+k*.02,0)), o, Vector((0,1,0)), r*2.2*wings*(1-.12*k), r*.95*wings, .10, -.25, .45, 6, 4, .02)
def ring_(M, m, c, n, R, r, seg=40, k=8):
    c = Vector(c); n = Vector(n).normalized(); x = side(n) if abs(n.z) < .99 else Vector((1,0,0)); y = n.cross(x); M.tube(m, [c+(x*cos(i/seg*tau)+y*sin(i/seg*tau))*R for i in range(seg+1)], r, k)
def column(M, x, y, z, h, r=.18, m='marble'):
    M.lathe(m, (x,y,z), [(r*1.5,0),(r*1.55,.05),(r*1.2,.10),(r*1.05,.16),(r*.88,h-.24),(r*1.15,h-.18),(r*1.6,h-.08),(r*1.6,h),(.02,h)], 16); M.lathe('gild', (x,y,z+h-.26), [(r*.9,0),(r*1.12,.02),(r*1.12,.06),(r*.9,.08),(r*.9,0)], 14)
def sheet(M, m, f, u, v, thick=.025):
    """A cloth: f(u, v) with u and v from 0 to 1, seen from both sides."""
    bm = bmesh.new(); g = [[bm.verts.new(f(i/u, j/v)) for j in range(v+1)] for i in range(u+1)]
    for i in range(u):
        for j in range(v): bm.faces.new((g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick); put(M, m, bm)
@model
def turret(M):
    # a watching eye on a marble post, two golden darts under its lids
    M.fine = .5; M.lathe('marble', (0,0,-.5), [(.86,0),(.84,.62),(.70,.70),(.66,.78),(.44,.98),(.34,1.25),(.32,1.55),(.42,1.72),(.52,1.80),(.52,1.88),(.02,1.88)], 28); ring_(M, 'gild', (0,0,.20), (0,0,1), .70, .035); ring_(M, 'gild', (0,0,1.30), (0,0,1), .46, .04)
    for i in range(4): a = i*pi/2+pi/4; o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', o*.62+Vector((0,0,.24)), o*.45+Vector((0,0,1)), -o, .95, .40, .3, .5, .2)
    M.part('head', (0,0,1.6)); M.lathe('gild', (0,0,1.38), [(.02,0),(.34,0),(.36,.05),(.24,.12),(.02,.14)], 20); watcher(M, (0,.02,1.96), .40, .95, .10)
    for s in (-1,1): x = s*.19; M.lathe('gild', (x,.10,1.60), [(.02,-.05),(.085,-.03),(.095,.08),(.075,.14),(.060,.90),(.085,.93),(.085,1.02),(.02,1.02)], 12, rot=(-86,0,0)); M.lathe('white', (x,1.05,1.665), [(.020,0),(.020,.60),(.055,.64),(.004,.86)], 8, rot=(-86,0,0))
@model
def harpoon(M):
    # the great bow: a gold bow wider than a man is tall, a spear on its string, and an eye above that never blinks
    M.fine = .8; plinth(M, 4, .3); M.lathe('marble', (0,0,.2), [(1.45,0),(1.45,.16),(1.20,.22),(1.10,.50),(.92,1.02),(1.02,1.16),(1.02,1.26),(.02,1.26)], 40); ring_(M, 'gild', (0,0,.62), (0,0,1), 1.14, .05); ring_(M, 'gild', (0,0,1.40), (0,0,1), 1.03, .05)
    for i in range(8): a = (i+.5)*tau/8; o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', o*1.18+Vector((0,0,.34)), o*.35+Vector((0,0,1)), -o, .95, .46, .3, .45, .2)
    M.part('head', (0,0,1.6)); M.lathe('gild', (0,0,1.47), [(.02,0),(.80,0),(.84,.06),(.50,.18),(.02,.20)], 28); M.box('marble', (0,.30,1.62), (.46,2.5,.32), taper=(.8,.96), bevel=.05); M.tube('gild', [(0,-.90,1.96),(0,1.55,1.96)], .06, 8)
    for s in (-1,1):   # limbs of the bow, and its string
        B = [Vector(q) for q in ((0,1.45,1.98),(s*.35,1.58,2.00),(s*.85,1.55,2.04),(s*1.35,1.22,2.10),(s*1.70,.78,2.16),(s*1.92,.60,2.20),(s*2.06,.72,2.24))]; M.tube('gild', B, .13, 12, .045); [ring_(M, 'white', B[k], B[k+1]-B[k-1], .125-.012*k, .022, 18, 6) for k in (1,2,3)]; M.tube('white', [B[5], (0,-.42,2.05)], .018, 6); M.ball('gild', B[6], .075, seg=10)
        petal(M, 'white', (s*.30,.55,2.0), (s*.9,-.55,.42), (0,.3,1), 1.35, .52, .15, -.2, .45); petal(M, 'lilac', (s*.28,.40,1.94), (s*.9,-.85,.10), (0,.3,1), 1.10, .44, .15, -.2, .45)
    M.lathe('white', (0,-.42,2.05), [(.045,0),(.045,3.35)], 10, rot=(-90,0,0)); M.lathe('gild', (0,2.86,2.05), [(.05,0),(.14,.10),(.17,.26),(.004,.92)], 8, rot=(-90,0,0)); [petal(M, 'sail', (0,-.30,2.05), (sin(a)*.6,-.25,cos(a)*.6), (0,1,0), .42, .26, 0, 0, .2, 4, 2, .015) for a in (0,2.1,4.2)]
    M.tube('gild', [(0,-.75,1.9),(0,-.85,2.4),(0,-.70,2.62)], .05, 8); watcher(M, (0,-.62,2.92), .34, 1.15, .15, 2)
@model
def repair(M):
    # a balm tree: a jar of light hangs from the one bough that turns to whatever is hurt
    M.fine = .5; M.lathe('marble', (0,0,-.5), [(.84,0),(.82,.62),(.66,.72),(.60,.92),(.02,.92)], 26); ring_(M, 'gild', (0,0,.22), (0,0,1), .69, .035); rng = random.Random(14)
    limb(M, 'bark', [Vector(q) for q in ((0,0,.2),(.10,.03,.9),(-.06,.02,1.7),(.05,0,2.4),(0,0,2.95))], .30, .17, 12, .22, 3); T = []
    for a in (.6,2.6,4.4,5.6): grow(M, 'bark', rng, Vector((cos(a)*.04, sin(a)*.04, 2.75)), Vector((cos(a), sin(a), 1.35)), .55, .075, 1, T, .3, .2, (2,3), .7, 6, 3)
    leaves(M, 'leafcrown', [(t[0]+Vector([rng.uniform(-.20,.20) for _ in range(3)]), Vector([rng.uniform(-1,1), rng.uniform(-1,1), rng.uniform(-.2,1)]), rng.uniform(.17,.28), .11, rng.uniform(0,6)) for t in T for _ in range(9)]); [M.ball('fruit', T[(i*5) % len(T)][0]+Vector((0,0,-.14)), .06, seg=8) for i in range(7)]
    M.part('arm', (0,0,3.0)); ring_(M, 'gild', (0,0,2.80), (0,0,1), .20, .035); M.tube('leather', [(0,.12,2.80),(0,.55,2.92),(0,.98,3.02),(0,1.26,2.96),(0,1.36,2.84)], .062, 9, .025); [petal(M, 'stem', (0,.42+.13*i,2.95), (rng.uniform(-1,1), .4, rng.uniform(.1,1)), (0,.2,1), .26, .13, .2, .3, .2, 4, 2, .012) for i in range(7)]   # only what the surface shader paints can turn
    M.tube('gild', [(0,1.33,2.86),(0,1.33,2.62)], .012, 5); M.lathe('glow', (0,1.33,2.22), [(.02,.02),(.10,.05),(.145,.14),(.13,.24),(.07,.31),(.02,.32)], 16); [M.tube('gild', [(.15*cos(a),1.33+.15*sin(a),2.22),(.18*cos(a),1.33+.18*sin(a),2.38),(.10*cos(a),1.33+.10*sin(a),2.56),(0,1.33,2.63)], .013, 5) for a in (0,tau/4,tau/2,tau*.75)]; M.lathe('gild', (0,1.33,2.17), [(.02,0),(.16,.01),(.16,.05),(.02,.06)], 16)
@model
def catapult(M):
    # a palm bent back to the ground, and a basket in its crown
    M.fine = .7; plinth(M, 4, .3); M.lathe('marble', (0,-.2,.2), [(1.30,0),(1.28,.14),(1.05,.20),(.95,.42),(.02,.42)], 32); ring_(M, 'gild', (0,-.2,.36), (0,0,1), 1.10, .04)
    for s in (-1,1): arch(M, 'marble', (s*.62,-.2,.55), .62, 1.10, .34, .15, 90, 8); M.ball('gild', (s*.62,-.2,1.75), .20, seg=14)
    M.cyl('gild', (-.72,-.2,1.75), .09, 1.44, rot=(0,90,0), seg=14)
    for a, l in ((2.4,1.5),(3.9,1.35),(5.4,1.45)): o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', Vector((o.x*1.0, -.2+o.y*1.0, .50)), o*.8+Vector((0,0,.9)), -o+Vector((0,0,.7)), l, .52, .3, .7, .25)
    M.part('arm', (0,-.2,1.75)); P = [Vector(q) for q in ((0,-1.25,1.42),(0,-.7,1.62),(0,-.2,1.75),(0,.4,1.84),(0,1.0,1.86),(0,1.6,1.80))]; M.tube('barkwhite', P, .24, 14, .15); [ring_(M, 'leather', P[0].lerp(P[-1], t)+Vector((0,0,.23*sin(t*pi)+.05*(1-t))), Vector((0,1,.05)), .235-.085*t, .022, 18, 6) for t in [i/9 for i in range(10)]]
    M.ball('marble', (0,-1.40,1.36), .46, (1,1,1), 18); ring_(M, 'gild', (0,-1.40,1.36), (0,1,.3), .47, .045)
    c = Vector((0,2.0,1.92)); M.lathe('leather', c, [(.02,-.16),(.46,-.12),(.70,.06),(.80,.30),(.74,.30),(.62,.06),(.40,-.05),(.02,-.07)], 28); [ring_(M, 'quilt', c+Vector((0,0,z)), (0,0,1), r, .030, 30, 6) for z, r in ((-.04,.60),(.10,.73),(.28,.79))]; M.lathe('sail', c, [(.02,.02),(.44,.00),(.56,.08),(.02,.10)], 22)
    for i in range(9): a = i*tau/9+.2; o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', c+o*.55+Vector((0,0,-.10)), o+Vector((0,0,.28)), Vector((0,0,1)), 1.05, .30, .3, .9, .1, 7, 2)
@model
def miner(M):
    # four ribs that bow over a wound in the ground, a golden screw between them
    M.fine = .7; plinth(M, 4, .3); M.lathe('dark', (0,.75,.2), [(.95,0),(.95,.14),(.02,.14)], 28); ring_(M, 'gild', (0,.75,.34), (0,0,1), .96, .07)
    c = Vector((0,.75,0))
    for i in range(4):
        a = i*pi/2+pi/4; o = Vector((cos(a), sin(a), 0)); far = (1.02 if o.y > 0 else 1.85); P = [c+Vector((o.x*1.95*k if o.y > 0 else o.x*1.95*k, o.y*far*k*(1.0 if o.y > 0 else 1.35), z)) for k, z in ((1,.25),(1.0,.9),(.88,1.6),(.62,2.25),(.28,2.62),(0,2.72))]; M.tube('marble', P, .21, 12, .13); M.lathe('marble', P[0], [(.32,0),(.30,.12),(.02,.14)], 16); [ring_(M, 'gild', P[k], P[k+1]-P[k-1], .19-.02*k, .03, 18, 6) for k in (1,3)]
    M.lathe('marble', c+Vector((0,0,2.52)), [(.02,-.04),(.40,0),(.46,.10),(.40,.24),(.20,.32),(.02,.34)], 24); watcher(M, c+Vector((0,-.02,3.12)), .30, .95, .35, 2)
    for x in (-.55,.55): M.lathe('hull', (x,-1.15,.25), [(.02,0),(.30,.02),(.36,.24),(.33,.62),(.20,.84),(.17,1.0),(.22,1.06),(.02,1.06)], 20); ring_(M, 'gild', (x,-1.15,.72), (0,0,1), .35, .025); pipe(M, 'copper', [(x,-1.15,1.25),(x,-1.15,1.75),(x*.5,-.35,2.15)], .05, 8)
    M.part('drill', (0,.75,1.2)); M.cyl('gild', (0,.75,.6), .13, 2.0, seg=14); T = [(t, a) for t, a in [(i/60, i/60*tau*3.2) for i in range(61)]]; bm = bmesh.new(); S = []
    for t, a in T: r = .10+.56*(.15+.85*t)**.8; o = Vector((cos(a), sin(a), 0)); z = -.30+1.35*t; S.append([bm.verts.new(Vector((0,.75,z+dz))+o*q) for q, dz in ((.10,.10),(r,.03),(r,-.03),(.10,-.10))])
    for a, b in zip(S, S[1:]): [bm.faces.new((a[j], b[j], b[(j+1)%4], a[(j+1)%4])) for j in range(4)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'gild', bm); M.lathe('white', (0,.75,-.62), [(.004,0),(.12,.34),(.10,.42),(.02,.42)], 10)
@model
def derrick(M):
    # a crown of arches over the well: the screw that brings the manna up hangs from a golden sun
    M.fine = .8; plinth(M, 4, .3); M.lathe('marble', (0,0,.2), [(1.05,0),(1.05,.34),(.90,.40),(.78,.36),(.76,.10),(.02,.10)], 32); ring_(M, 'gild', (0,0,.60), (0,0,1), .97, .05); M.lathe('spice', (0,0,.2), [(.76,.26),(.02,.34)], 28)
    for i in range(6):
        a = (i+.5)*tau/6; o = Vector((cos(a), sin(a), 0)); P = [o*r+Vector((0,0,z)) for r, z in ((1.62,.25),(1.58,1.4),(1.44,2.6),(1.18,3.8),(.80,4.9),(.42,5.7),(.30,6.2))]; M.tube('marble', P, .16, 10, .08); M.lathe('marble', P[0], [(.26,0),(.24,.12),(.02,.14)], 14); ring_(M, 'gild', P[2], P[3]-P[1], .145, .026, 16, 6)
        b = a+tau/6; q = Vector((cos(b), sin(b), 0)); M.tube('gild', [o*1.18+Vector((0,0,3.8)), (o+q)*.60*1.0+Vector((0,0,4.15)), q*1.18+Vector((0,0,3.8))], .035, 6); petal(M, 'stem', P[0]+Vector((0,0,.05)), o*.25+Vector((0,0,1)), -o, 1.0, .36, .3, .3, .2)
    for z, r in ((2.0,1.535),(5.25,.66)): ring_(M, 'gild', (0,0,z), (0,0,1), r, .055)
    M.lathe('marble', (0,0,6.1), [(.02,0),(.44,0),(.48,.08),(.30,.24),(.20,.30),(.02,.30)], 22); s = Vector((0,0,7.0)); M.ball('gild', s, .30, seg=18); ring_(M, 'gild', s, (0,1,0), .44, .030)
    for i in range(16): a = i*tau/16; o = Vector((cos(a), 0, sin(a))); M.poly('hull', [(-.05,0),(.05,0),(0,.34 if i % 2 else .20)], .035, s+o*.47-Vector((0,-.018,0)), (90,90-math.degrees(a),0), .004)
    M.part('drill', (0,0,3.4)); M.cyl('gild', (0,0,.0), .10, 6.15, seg=14); bm = bmesh.new(); S = []
    for i in range(97): t = i/96; a = t*tau*6; r = .30+.05*sin(t*9); o = Vector((cos(a), sin(a), 0)); z = .05+3.5*t; S.append([bm.verts.new(Vector((0,0,z+dz))+o*q) for q, dz in ((.08,.07),(r,.025),(r,-.025),(.08,-.07))])
    for a, b in zip(S, S[1:]): [bm.faces.new((a[j], b[j], b[(j+1)%4], a[(j+1)%4])) for j in range(4)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'white', bm); M.lathe('gild', (0,0,3.75), [(.10,0),(.26,.08),(.30,.30),(.22,.48),(.10,.52)], 8)
@model
def sandpump(M):
    # a shell as tall as a man that draws the sand up through its whorls
    M.fine = .7; plinth(M, 4, .3); M.lathe('marble', (0,-.3,.2), [(1.30,0),(1.28,.12),(1.05,.20),(.02,.20)], 32); bm = bmesh.new(); R = []; n = 150; c = Vector((0,-.3,0))
    for i in range(n):   # a whelk: the tube winds down and outwards from the point
        t = i/(n-1); a = t*tau*3.6+.9; g = .10*math.exp(t*2.25); r = .82*g; d = 1.02*g; z = 2.52-1.92*(math.exp(t*1.75)-1)/(math.exp(1.75)-1); e = Vector((cos(a), sin(a), 0)); ring = []
        for k in range(14): b = k/14*tau; f = 1+.05*sin(a*7)*max(0, cos(b)); ring.append(bm.verts.new(c+e*(r*.80+d*.76*cos(b)*f)+Vector((0,0,z+d*.82*sin(b)*(1.15 if sin(b) > 0 else .62)))))
        R.append(ring)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%14], b[(k+1)%14], b[k])) for k in range(14)]
    m = sum((v.co for v in R[-1]), Vector())/14; a = .9+tau*3.6; t_ = Vector((-sin(a), cos(a), 0)); L = [R[-1]]   # the mouth flares, and is coral inside
    for f, o in ((1.16,.10),(1.42,.16),(1.40,.21),(1.12,.17)): L.append([bm.verts.new(m+(v.co-m)*f+t_*o) for v in R[-1]])
    for u, v in zip(L, L[1:]): [bm.faces.new((u[k], u[(k+1)%14], v[(k+1)%14], v[k])) for k in range(14)]
    b2 = bmesh.new(); V = [b2.verts.new(v.co) for v in L[-1]]; W = [b2.verts.new(m+(v.co-m)*.55-t_*.25) for v in L[-1]]; w = b2.verts.new(m-t_*.55); [(b2.faces.new((V[k], V[(k+1)%14], W[(k+1)%14], W[k])), b2.faces.new((W[k], W[(k+1)%14], w))) for k in range(14)]; put(M, 'copper', b2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'peach', bm)
    M.tube('gild', [(-1.3,1.2,.25),(-1.3,1.2,1.0),(-1.05,.95,1.45),(-.70,.45,1.60),(-.40,-.05,1.50)], .10, 10, .07); [ring_(M, 'white', q, d, .11, .03, 16, 6) for q, d in (((-1.3,1.2,.55),(0,0,1)),((-1.3,1.2,1.1),(0,0,1)))]
    M.part('fan', (0,-.3,1.95)); M.cyl('gild', (0,-.3,2.55), .05, .42, seg=10); M.ball('gild', (0,-.3,2.98), .09, seg=10)
    for i in range(6): a = i*tau/6; o = Vector((cos(a), sin(a), 0)); f = Vector((-sin(a), cos(a), 0)); petal(M, ('sail','white')[i % 2], Vector((0,-.3,2.94))+o*.06, o+Vector((0,0,.15)), Vector((0,0,1))+f*.6, .66, .36, .15, .1, .3, 5, 4, .02)
@model
def silo(M):
    # the granary: a pomegranate as big as a house, one side open on its seeds
    M.fine = 1.; plinth(M, 6, .3); M.lathe('marble', (0,0,.2), [(2.35,0),(2.33,.22),(1.95,.30),(1.70,.52),(.02,.52)], 44); ring_(M, 'gild', (0,0,.52), (0,0,1), 1.98, .06); rng = random.Random(8); C = Vector((0,0,3.05)); bm = bmesh.new(); W, H = 48, 26; R0 = 2.42
    shape = lambda a, b: R0*(1+.030*cos(a*6))*(1-.05*cos(b*2)); cut = lambda a, b: ((a-pi/2+pi) % tau-pi)**2/.20+(b+.02)**2/.36 < 1; V = {}
    for i in range(W):
        for j in range(H+1): a = i*tau/W; b = (j/H-.5)*pi; V[i,j] = bm.verts.new(C+Vector((cos(a)*cos(b), sin(a)*cos(b), sin(b)))*shape(a, b))
    for i in range(W):
        for j in range(H):
            a, b = (i+.5)*tau/W, ((j+.5)/H-.5)*pi
            if not cut(a, b): bm.faces.new((V[i,j], V[(i+1)%W,j], V[(i+1)%W,j+1], V[i,j+1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.001); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.12); put(M, 'armour', bm)
    M.ball('peach', C, R0*.86, (1,1,1), 28)
    for i in range(130):
        u = math.sqrt((i+.5)/130); k = i*2.39996; a, b = pi/2+u*cos(k)*.40, -.02+u*sin(k)*.54; o = Vector((cos(a)*cos(b), sin(a)*cos(b), sin(b))); M.ball('house' if rng.random() < .6 else 'blood', C+o*R0*rng.uniform(.88,.93), rng.uniform(.14,.18), (1,1,1), 8)
    M.lathe('armour', C+Vector((0,0,R0*.95)), [(.62,-.10),(.48,.12),(.44,.34),(.40,.36),(.36,.10),(.02,.06)], 24); [petal(M, 'armour', C+Vector((cos(i*tau/7)*.42, sin(i*tau/7)*.42, R0*.95+.28)), Vector((cos(i*tau/7)*.55, sin(i*tau/7)*.55, 1)), Vector((-cos(i*tau/7), -sin(i*tau/7), .5)), .85, .44, .2, .5, .1) for i in range(7)]; M.ball('gild', C+Vector((0,0,R0*.95+.42)), .20, seg=12)
    for i in range(6): a = i*tau/6+pi/6; o = Vector((cos(a), sin(a), 0)); petal(M, 'stem', o*1.72+Vector((0,0,.60)), o*.95+Vector((0,0,.55)), -o*.4+Vector((0,0,1)), 1.55, .74, .3, .45, .25)
    arch(M, 'marble', (0,-2.36,.30), .95, 1.35, .40, .16, 0, 8); M.box('dark', (0,-2.24,.30), (.95,.20,1.0), bevel=0)
@model
def refinery(M):
    # the six waterpots of stone, and the still that turns what is in them
    M.fine = 1.; plinth(M, 6, .3); M.lathe('marble', (0,0,.2), [(2.55,0),(2.52,.14),(2.20,.22),(.02,.22)], 40); ring_(M, 'gild', (0,0,.38), (0,0,1), 2.32, .05)
    pot = lambda r, h: [(r*.42,0),(r*.50,.04*h),(r*.86,.26*h),(r,.46*h),(r*.93,.64*h),(r*.62,.80*h),(r*.40,.86*h),(r*.40,.93*h),(r*.58,h),(r*.44,h),(r*.30,.92*h),(.02,.90*h)]
    for i in range(6):
        a = i*tau/6+pi/6; o = Vector((cos(a), sin(a), 0)); p = o*1.88+Vector((0,0,.42)); r, h = (.62,1.75) if i % 2 else (.56,1.50); m = ('concrete','sail','concrete2')[i % 3]; M.lathe(m, p, pot(r, h), 28); ring_(M, 'gild', p+Vector((0,0,h*.46)), (0,0,1), r*1.0, .035); ring_(M, 'gild', p+Vector((0,0,h*.70)), (0,0,1), r*.80, .025)
        t = Vector((-o.y, o.x, 0)); [M.tube(m, [p+t*s*r*.88+Vector((0,0,h*.60)), p+t*s*r*1.20+Vector((0,0,h*.74)), p+t*s*r*.95+Vector((0,0,h*.90)), p+t*s*r*.46+Vector((0,0,h*.93))], .055, 8) for s in (-1,1)]; M.tube('gild', [p+Vector((0,0,h*.96)), p+Vector((0,0,h+.55))-o*.10, o*.95+Vector((0,0,3.35)), o*.52+Vector((0,0,3.15))], .055, 8)
        M.rig(4, tuple(p+Vector((0,0,h)))); M.lathe('water' if i % 2 else 'fruit', p+Vector((0,0,h*.88)), [(.02,.06),(r*.30,.04),(r*.32,0),(.02,0)], 16); M.rig()
    M.lathe('hull', (0,0,.35), [(.62,0),(.70,.10),(.95,.60),(1.08,1.20),(1.00,1.80),(.72,2.30),(.42,2.62),(.36,2.80),(.46,2.92),(.60,3.30),(.62,3.75),(.46,4.20),(.20,4.55),(.13,4.95),(.02,4.95)], 36); [ring_(M, 'gild', (0,0,.35+z), (0,0,1), r, .06) for z, r in ((.60,.96),(1.80,1.01),(2.72,.40),(3.75,.63))]
    for i in range(3): a = i*tau/3+pi/2; o = Vector((cos(a), sin(a), 0)); arch(M, 'marble', o*.88+Vector((0,0,.42)), .56, .74, .34, .11, math.degrees(a)-90, 8); M.box('glow', o*.88+Vector((0,0,.44)), (.52,.24,.44), rot=(0,0,math.degrees(a)-90), bevel=0)
    N = [Vector(q) for q in ((0,0,5.25),(0,.05,5.75),(.35,.10,6.10),(1.0,.12,6.05),(1.55,.12,5.55),(1.78,.12,4.6))]; M.tube('hull', N, .15, 12, .08); C = [Vector((1.78+.22*cos(k*.6), .12+.22*sin(k*.6), 4.6-k*.040)) for k in range(38)]; M.tube('copper', C, .045, 7)
    for s, code in ((-1,2),(1,2)): M.rig(code, (0,s*1.12,2.30)); ring_(M, 'gild', (0,s*1.12,2.30), (0,1,0), .40, .045); [M.tube('gild', [(0,s*1.12,2.30),(cos(k*tau/6)*.38,s*1.12,2.30+sin(k*tau/6)*.38)], .022, 5) for k in range(6)]; M.ball('white', (0,s*1.12,2.30), .10, seg=10); M.rig()
@model
def assembler(M):
    # the workshop of Bezaleel: a hall of columns with a striped canopy, and an arm of gold over the bench
    M.fine = .9; plinth(M, 6, .3); frustum(M, 'marble', (0,-.1), (2.62,2.45), (2.56,2.39), .24, .46, .03)
    for x in (-2.25,2.25): [column(M, x, y, .46, 2.55, .17) for y in (-2.1,-.7,.7,2.0)]
    for x in (-.8,.8): column(M, x, -2.1, .46, 2.55, .17)
    for y in (-2.1,2.0): M.box('marble', (0,y,3.0), (4.95,.44,.26), bevel=.03)
    for x in (-2.25,2.25): M.box('marble', (x,-.05,3.0), (.44,4.5,.26), bevel=.03)
    n = 9
    for k in range(n):   # cloth over a ridge, in stripes, sagging between
        def f(u, v, k=k): x = -2.62+5.24*(k+u)/n; w = abs(x)/2.62; y = -2.55+4.98*v; return Vector((x, y, 4.42-1.10*w-.16*sin(pi*w)-.10*sin(pi*v)**.8*(1-w)-.05*abs(sin(u*pi))))
        sheet(M, 'sail' if k % 2 == 0 else 'white', f, 4, 12)
        for y, s in ((-2.55,-1),(2.43,1)):   # scallops along the edges
            x0 = -2.62+5.24*k/n; x1 = -2.62+5.24*(k+1)/n; q = [f(t, 0 if s < 0 else 1) for t in (0,.25,.5,.75,1)]; bm = bmesh.new(); A = [bm.verts.new(p) for p in q]; B = [bm.verts.new(p-Vector((0,-s*.02,.10+.26*sin(pi*t)))) for p, t in zip(q, (0,.25,.5,.75,1))]; [bm.faces.new((A[i], A[i+1], B[i+1], B[i])) for i in range(4)]; bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.02); put(M, 'gild' if k % 2 else 'cloth2', bm)
    M.tube('gild', [(0,-2.60,4.44),(0,2.50,4.44)], .07, 8); [M.ball('gild', (0,y,4.50), .13, seg=12) for y in (-2.62,2.52)]
    M.box('leather', (0,1.75,.46), (3.2,1.15,.10), bevel=.02); [M.box('marble', (x,1.75,.50), (.36,.95,.50), bevel=.03) for x in (-1.25,1.25)]; M.box('hull', (0,1.75,1.00), (3.3,1.20,.12), bevel=.03); M.box('sail', (0,1.75,1.11), (.9,1.24,.02), bevel=0); [M.lathe(m, (x,1.62,1.12), [(.02,0),(r,.02),(r*1.15,h*.5),(r*.7,h),(.02,h)], 14) for x, m, r, h in ((-1.25,'copper',.16,.34),(-.85,'glass',.10,.26),(1.2,'gild',.18,.22),(1.32,'white',.09,.40))]
    M.lathe('marble', (0,1.2,.46), [(.36,0),(.34,.10),(.20,.20),(.17,1.40),(.28,1.62),(.02,1.64)], 18); M.box('hull2', (-1.3,-1.1,.46), (1.1,1.4,.9), bevel=.05); M.box('gild', (-1.3,-1.1,1.34), (1.16,1.46,.08), bevel=.02); [M.lathe('concrete2', (1.35,y,.46), [(.16,0),(.34,.25),(.36,.45),(.22,.72),(.26,.80),(.02,.80)], 18) for y in (-1.6,-.8)]
    M.rig(2, (0,-1.55,1.45)); ring_(M, 'gild', (0,-1.55,1.45), (0,1,0), .62, .06); [M.tube('gild', [(0,-1.55,1.45),(cos(k*tau/8)*.60,-1.55,1.45+sin(k*tau/8)*.60)], .028, 5) for k in range(8)]; M.ball('white', (0,-1.55,1.45), .13, seg=12); M.rig(); [M.box('marble', (s*.72,-1.55,.46), (.16,.30,1.06), bevel=.02) for s in (-1,1)]; M.tube('gild', [(-.74,-1.55,1.45),(.74,-1.55,1.45)], .05, 8); lamp(M, (0,2.05,2.72), .10)
    M.part('arm', (0,1.2,2.35)); M.ball('gild', (0,1.2,2.30), .26, seg=18); M.tube('gild', [(0,1.2,2.35),(0,1.55,2.52),(0,1.95,2.56),(0,2.25,2.48),(0,2.40,2.32)], .10, 12, .07); [ring_(M, 'white', q, d, .105, .022, 18, 6) for q, d in (((0,1.62,2.53),(0,1,.2)),((0,2.05,2.54),(0,1,-.1)))]; M.ball('white', (0,2.40,2.26), .15, seg=14)
    for k in range(4): a = k*tau/4+.4; o = Vector((cos(a), sin(a), 0)); M.tube('gild', [Vector((0,2.40,2.20))+o*.08, Vector((0,2.40,2.02))+o*.17, Vector((0,2.40,1.84))+o*.13, Vector((0,2.40,1.72))+o*.05], .028, 7, .014)
    M.ball('glow', (0,2.40,2.08), .055, seg=10); wing(M, 'white', Vector((.10,1.30,2.42)), Vector((.35,-.9,.45)).normalized(), Vector((.2,.1,1)).normalized(), Vector((.2,-.5,-.8)).normalized(), .95, 9, .42, .16, 'gild', 2); wing(M, 'white', Vector((-.10,1.30,2.42)), Vector((-.35,-.9,.45)).normalized(), Vector((-.2,.1,1)).normalized(), Vector((-.2,-.5,-.8)).normalized(), .95, 9, .42, .16, 'gild', 2)
@model
def mast(M):
    # the star in the east: whoever trades steers by it
    M.fine = .5; M.lathe('marble', (0,0,-.4), [(.88,0),(.86,.55),(.62,.68),(.40,.92),(.26,1.3),(.02,1.32)], 26); ring_(M, 'gild', (0,0,.30), (0,0,1), .63, .035); M.tube('marble', [(0,0,.85),(0,0,5.9)], .13, 12, .06); [ring_(M, 'gild', (0,0,z), (0,0,1), .125-.010*z, .03, 18, 6) for z in (1.6,3.0,4.4,5.7)]
    c = Vector((0,0,6.55))
    for i in range(8):   # a star with one long ray that points to the ground
        a = i*tau/8; o = Vector((sin(a), 0, cos(a))); x = Vector((cos(a), 0, -sin(a))); l = (.95 if i == 4 else .72) if i % 2 == 0 else .40; w = .13 if i % 2 == 0 else .10; bm = bmesh.new(); v = [bm.verts.new(q) for q in (c, c+o*l*.22+x*w, c+o*l, c+o*l*.22-x*w, c+Vector((0,.11,0)), c-Vector((0,.11,0)))]; [bm.faces.new([v[j] for j in f]) for f in ((4,1,2),(4,2,3),(5,2,1),(5,3,2))]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'gild' if i % 2 else 'halo', bm, False)
    M.ball('glow', c, .10, (1,1.4,1), 12); ring_(M, 'gild', c, (0,1,0), .50, .018)
    for z, m, l, s in ((5.35,'sail',1.55,1),(4.55,'cloth2',1.25,-1),(3.85,'hull',1.0,1)):   # long pennants
        sheet(M, m, lambda u, v, z=z, l=l, s=s: Vector((s*(.10+l*u), .16*sin(u*6+z)*u, z-.42*v*(1-.55*u)-.22*u-.10*sin(u*5))), 12, 3, .015); M.ball('gild', (s*.12,0,z+.02), .05, seg=8)
def horn(pts, r0, r1, seg=28, turns=1.6, wall=.86):
    """A ram's horn along pts, hollow: ridges run round it and its fold winds along it."""
    bm = bmesh.new(); R = []; n = len(pts); x = side((pts[1]-pts[0]).normalized())
    def ring(p, d, r, u):
        nonlocal x; x = (x-d*x.dot(d)).normalized(); y = d.cross(x); f = 1+.045*sin(u*150)*min(1, u*4)*(u < .9)
        return [bm.verts.new(p+(x*cos(k/seg*tau)+y*sin(k/seg*tau)*.84)*r*f*(1+.16*max(0, cos(k/seg*tau-u*turns*tau))**6)) for k in range(seg)]
    for i, p in enumerate(pts): u = i/(n-1); R.append(ring(p, (pts[min(i+1,n-1)]-pts[max(i-1,0)]).normalized(), r0+(r1-r0)*(.42*u+.58*u**3.2), u))
    d = (pts[-1]-pts[-2]).normalized(); inner = [ring(pts[-1]-d*b, d, r1*k, 1) for b, k in ((0., wall), (r1*.7, wall*.72), (r1*1.7, wall*.36))]
    for a, b in zip(R+inner[:1], (R+inner[:1])[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k]))
    bm.faces.new(R[0][::-1]); dark = bmesh.new(); V = [[dark.verts.new(v.co) for v in q] for q in inner]
    for a, b in zip(V, V[1:]):
        for k in range(seg): dark.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k]))
    dark.faces.new(V[-1]); return bm, dark
def curl(n, u0=0., u1=1.):
    """The line of a great horn from its lips: low behind the stand, sweeping forward and up, with a turn to the side."""
    P = [Vector(q) for q in ((.10,-.92,1.02), (.06,-.62,.66), (0,-.12,.62), (-.10,.34,1.02), (-.10,.50,1.62), (.02,.62,2.16), (.16,.98,2.58))]; r = []
    for i in range(n):
        t = (u0+(u1-u0)*i/(n-1))*(len(P)-1); k = min(int(t), len(P)-2); f = t-k; a, b, c, d = P[max(k-1,0)], P[k], P[k+1], P[min(k+2,len(P)-1)]
        r.append(b*1. + (c-a)*.5*f + (a-b*2.5+c*2-d*.5)*f*f + (b*1.5-a*.5-c*1.5+d*.5)*f**3)
    return r
@model
def thumper(M):
    """A ram's horn taller than a man, on two forked posts. It rocks as it sounds, and rings of light leave it."""
    M.lathe('concrete', (0,0,0), [(.02,-.35),(.90,-.35),(.86,.05),(.80,.10),(.72,.12),(.02,.12)], 36); M.lathe('concrete2', (0,0,.12), [(.02,0),(.62,0),(.60,.09),(.54,.12),(.02,.12)], 32)
    for y, z, s in ((-.40,.50,.30), (.30,.80,.26)):   # what it lies in: an olive branch that forks
        limb(M, 'bark', [Vector((0,y*.8,.15)), Vector((.02,y*.9,z*.45)), Vector((0,y,z-.22))], .10, .075, 10, .12, y)
        for k in (-1,1): limb(M, 'bark', [Vector((0,y,z-.26)), Vector((k*s*.8,y,z-.10)), Vector((k*s,y+.02,z+.20)), Vector((k*s*.86,y+.03,z+.36))], .065, .035, 8, .10, y+k)
    rng = random.Random(9); leaves(M, 'leafcrown', [(Vector((k*(.28+rng.uniform(-.03,.05)), y+rng.uniform(-.05,.05), z+rng.uniform(-.12,.34))), Vector((k*rng.uniform(.2,1), rng.uniform(-.8,.8), rng.uniform(-.1,.9))), rng.uniform(.16,.26), .075, rng.uniform(0,6)) for y, z in ((-.40,.50),(.30,.80)) for k in (-1,1) for _ in range(9)])
    M.part('ram', (0,0,.62)); C = curl(150); out, dark = horn(C, .045, .50, 24); put(M, 'wool', out); put(M, 'dark', dark)
    M.tube('gild', [C[0]+(C[0]-C[1]).normalized()*.05, C[0], C[5]], .062, 18, .050)
    for u, r in ((.17,.092),(.44,.150),(.86,.365)):   # bands of gold
        i = int(u*149); d = (C[i+1]-C[i-1]).normalized(); x = side(d); y = d.cross(x); M.tube('gild', [C[i]+(x*cos(k/28*tau)+y*sin(k/28*tau)*.86)*r for k in range(29)], .026, 8)
    e = C[-1]; d = (C[-1]-C[-2]).normalized(); x = side(d); y = d.cross(x); M.tube('gild', [e+(x*cos(k/40*tau)+y*sin(k/40*tau)*.84)*.485 for k in range(41)], .034, 8)
    c = C[30]; M.tube('cloth2', [c+Vector((0,0,-.08)), c+Vector((.16,-.05,-.30)), c+Vector((.10,-.03,-.52))], .018, 8); M.lathe('cloth2', tuple(c+Vector((.10,-.03,-.80))), [(.01,0),(.060,.02),(.050,.18),(.022,.26),(.01,.28)], 14)
    M.part('call', tuple(e))   # rings of light. The shader sends them off
    for r, w in ((.40,.020),(.50,.013),(.60,.008)): M.tube('glow', [e+(x*cos(k/48*tau)+y*sin(k/48*tau))*r for k in range(49)], w, 6)

@model
def smelter(M):
    # the same as a machine you build: a chapel with a hearth behind its door, a rose window and organ pipes that smoke
    M.fine = .8; plinth(M, 4); frustum(M, 'stone', (0,-.10), (1.36,1.36), (1.28,1.28), .25, 2.62, .04); frustum(M, 'concrete2', (0,-.10), (1.46,1.46), (1.42,1.42), .25, .62, .04)
    for z in (1.15,1.72,2.25): frustum(M, 'concrete2', (0,-.10), (1.375-.026*(z-.3),)*2, (1.373-.026*(z-.3),)*2, z, z+.03)
    M.poly('copper', [(-1.52,-.06),(1.52,-.06),(0,1.62)], 2.62, (0,1.16,2.62), (90,0,0), .03); [M.tube('gild', [(s*1.53,1.18,2.56),(0,1.18,4.26)], .055, 6) for s in (-1,1)]; M.tube('gild', [(0,1.16,4.25),(0,-1.46,4.25)], .06, 6)
    for s in (-1,1):
        for q in range(1, 5): M.tube('concrete2', [(s*1.52*q/5,1.16,4.24-1.68*q/5),(s*1.52*q/5,-1.44,4.24-1.68*q/5)], .022, 4)
        for y in (1.18,-1.40): frustum(M, 'marble', (s*1.42,y), (.21,.21), (.15,.15), .25, 2.75, .03); spire(M, 'marble', (s*1.42,y,2.74), .19, 1.25, 4)
    arch(M, 'marble', (0,1.32,.30), 1.02, 1.72, .34, .17); arch(M, 'marble', (0,1.44,.30), 1.40, 2.08, .20, .13); M.box('dark', (0,1.20,.30), (1.05,.10,1.30), bevel=0); M.box('glow', (0,1.27,.36), (.88,.05,.66), bevel=0); M.box('dark', (0,1.52,.26), (1.30,.62,.10), bevel=.02)   # the hearth
    for i in range(5): M.cyl('hull2', (-.36+i*.18,1.33,.34), .022, .98, seg=6, bevel=0)
    M.box('hull2', (0,1.33,.80), (.98,.05,.05), bevel=.01); c = Vector((0,1.17,3.02)); M.lathe('marble', c, [(.50,-.05),(.66,-.05),(.66,.10),(.58,.14),(.50,.06),(.50,-.05)], 32, rot=(-90,0,0)); M.lathe('glow', c, [(.01,.02),(.52,.02),(.52,.04),(.01,.04)], 32, rot=(-90,0,0))   # the rose
    for i in range(8): a = i*tau/8; o = Vector((cos(a),0,sin(a))); M.tube('dark', [c+o*.13+Vector((0,.05,0)), c+o*.53+Vector((0,.05,0))], .024, 5); M.tube('dark', [c+o*.36+Vector((0,.05,0))+Vector((cos(b),0,sin(b)))*.12 for b in [k*tau/10 for k in range(11)]], .016, 4)
    M.tube('gild', [c+Vector((cos(b),.45,sin(b)))*.13 for b in [k*tau/16 for k in range(17)]], .028, 6); M.ball('gild', (0,1.20,4.40), .10, seg=12)
    for i, h in enumerate((2.5,3.2,4.1,5.2,4.4,3.5,2.7)):   # every pipe has a mouth, the longest smokes
        x = (i-3)*.35; r = .15+.018*(3-abs(i-3)); y = -1.60; M.lathe('gild' if i % 2 else 'copper', (x,y,.55), [(.05,0),(r*.94,.55),(r,.60),(r,h-.55),(r*1.18,h-.53),(r*1.18,h-.42),(r*.86,h-.42),(r*.80,h-.75)], 18); M.box('dark', (x,y-r*.93,1.22), (r*1.1,.05,.17), bevel=0)
    M.box('hull2', (0,-1.60,.30), (2.5,.42,.36), bevel=.04); M.box('marble', (0,-1.60,2.05), (2.36,.10,.12), bevel=.02)
    # the bellows: a flywheel on the right wall, a rod, and a leather box that breathes behind it
    M.box('hull2', (1.52,.42,.3), (.18,.50,1.05), taper=(1,.7), bevel=.02); M.rig(1, (1.70,.42,1.22)); flywheel(M, (1.70,.42,1.22), .50); M.rig(4, (1.70,-.62,1.1)); M.box('hull', (1.58,-.62,1.42), (.34,.62,.12), bevel=.02); M.box('leather', (1.58,-.62,1.02), (.26,.50,.42), bevel=.05); M.rig(); M.box('hull2', (1.56,-.62,.3), (.36,.66,.74), bevel=.03)
    lamp(M, (.98,1.36,2.30), .08)
@model
def seller(M):
    # the machine you build: eight metres wide, and its top reaches unto heaven (Genesis 11:4). Five steps of arches, on them a shaft of open floors, all of brick, one ramp from the
    # grass to the clouds. HEAVEN lies above the 260 m nobody flies over (native/src/ride.rs), so no one ever sees where it ends. What it sells rises through the middle
    M.fine = 1.1; M.lift = .010; rng = random.Random(5); plinth(M, 8, .28); z = .24; r = 3.42; T = []; HEAVEN = 288.
    for k, h in enumerate((1.62,1.48,1.36,1.24,1.12)):
        T.append((r, z)); r2 = r*.945; top = z+h; inn = 1.02; n = (12,11,10,9,8)[k]; M.lathe('stone' if k % 2 == 0 else 'marble', (0,0,z), [(r,0),(r*.985,.12),(r*.965,h-.16),(r*1.01,h-.12),(r*1.01,h),(inn if k == 4 else r2*.95,h)]+([(inn,h-1.6)] if k == 4 else []), 48); M.lathe('concrete2', (0,0,z), [(r*.98,h*.70),(r*1.0,h*.71),(r*1.0,h*.75),(r*.98,h*.76)], 48)
        for i in range(n):
            a = (i+.5)*tau/n+k*.4; o = Vector((cos(a), sin(a), 0)); w = r*tau/n; q = math.degrees(a)+90
            if k == 0 and min(a % (pi/2), pi/2-(a % (pi/2))) < .30: continue   # the gates stand here
            arch(M, 'concrete2', o*r*.975+Vector((0,0,z+.10)), w*.50, h*.60, .16, w*.11, q, 6); M.box('glow' if rng.random() < .30 else 'dark', o*r*.955+Vector((0,0,z+.10)), (w*.50,.12,h*.52), rot=(0,0,q), bevel=0, plain=True)
        z = top; r = r2
    for i in range(4): a = i*pi/2; o = Vector((cos(a), sin(a), 0)); q = math.degrees(a)+90; arch(M, 'marble', o*3.44+Vector((0,0,.24)), 1.24, 1.50, .62, .20, q, 8); M.box('dark', o*3.40+Vector((0,0,.24)), (1.24,.30,1.18), rot=(0,0,q), bevel=0, plain=True); M.ball('gild', o*3.62+Vector((0,0,1.98)), .09, seg=10)
    def at(t):   # radius and height of the ramp, which follows the steps of the tower
        zz = .24+t*(z-.24); k = max(i for i, (_, b) in enumerate(T) if zz >= b-1e-6); a, b = T[k]; c = T[k+1] if k < 4 else (r, z); u = (zz-b)/(c[1]-b); return a*.965+(c[0]*.98-a*.965)*max(0, u-.80)/.20, zz
    def ramp(P, m, hem):   # hem: how far it hangs down
        bm = bmesh.new(); S = [[bm.verts.new((cos(a)*q, sin(a)*q, h)) for q, h in ((R-.35,Z-hem),(R+.44,Z-hem),(R+.44,Z+.22),(R+.36,Z+.22),(R+.36,Z),(R-.35,Z))] for a, R, Z in P]
        for a, b in zip(S, S[1:]): [bm.faces.new((a[j], b[j], b[(j+1) % 6], a[(j+1) % 6])) for j in range(6)]
        bm.faces.new(S[0]); bm.faces.new(S[-1][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, smooth=False)
    P = [(-.55+t*tau*2.6, *at(t)) for t in [i/190 for i in range(191)]]; ramp(P, 'concrete2', .10)
    # the shaft. Every floor is a ring on seven arches, open between thick piers, so that the light in it shows. They grow longer and thinner upwards
    M.part('shaft', (0,0,0), fine=99); F = []; b = z; k = 0
    wide = lambda h: 2.55-.45*((h-z)/(HEAVEN-z))**.8
    while b < HEAVEN: h = 5.2+5.2*(b-z)/(HEAVEN-z); F.append((b, h)); b += h
    for k, (b, h) in enumerate(F):
        R = wide(b); m = 'concrete2' if k % 2 else 'brick'; n = 7; w = R*tau/n; gold = k % 6 == 5
        M.lathe('gild' if gold else m, (0,0,b+h-.62), [(R*.74,0),(R*1.0,0),(R*1.07,.14),(R*1.07,.44),(R*.74,.62),(R*.74,0)], 14)
        for i in range(n):
            a = (i+.5*(k % 2))*tau/n; o = Vector((cos(a), sin(a), 0)); q = math.degrees(a)+90; M.box(m, o*R*.90+Vector((0,0,b-.02)), (w*.66,R*.17,h-.60), taper=(.90,.94), rot=(0,0,q), bevel=0, plain=True)
            if k > 5: M.box(m, o*R*.90+Vector((0,0,b+h-1.32)), (w*.60,R*.16,.72), taper=(1.62,1.1), rot=(0,0,q), bevel=0, plain=True); continue   # up there a capital does for an arch
            a += .5*tau/n; o = Vector((cos(a), sin(a), 0)); q = math.degrees(a)+90; arch(M, m, o*R*.89+Vector((0,0,b+h-.62-w*.86)), w*.42, w*.62, R*.16, w*.18, q, 3)
    a0 = P[-1][0]; Q = [(a0, P[-1][1], z)]; turn = 12   # steeper as it goes on, one turn to a floor
    for b, h in F: a = Q[-1][0]; Q += [(a+(i+1)*tau/turn, wide(b+h*(i+1)/turn), b+h*(i+1)/turn) for i in range(turn)]
    ramp(Q, 'concrete2', 1.1); ring_(M, 'gild', (0,0,z+.05), (0,0,1), 2.62, .08, 28, 6)
    # golden baskets full of light, one every 25 m. All go up by one place, then it starts over (15 in clockwork): the lowest comes out of the steps, the highest goes into the cloud
    M.part('pod', (0,0,0), fine=99); STEP = 25.
    for j in range(12):
        z0 = 2.6+j*STEP; M.lathe('gild', (0,0,z0), [(.02,0),(.42,.02),(.62,.20),(.68,.46),(.62,.46),(.02,.10)], 12); M.lathe('glow', (0,0,z0), [(.60,.34),(.56,.46),(.02,.72)], 12)
        for i in range(4): a = i*tau/4+.4; M.tube('gild', [(cos(a)*.64,sin(a)*.64,z0+.44),(cos(a)*.52,sin(a)*.52,z0+1.15),(0,0,z0+1.58)], .035, 4)
        M.ball('gild', (0,0,z0+1.64), .11, seg=8)
    # heaven, from below: a bank of cloud in round heaps, and light around the place where the tower goes in
    M.part('cloud', (0,0,HEAVEN), fine=12.); rr = random.Random(11); C = [(0,0,17,21,'cloud')]
    for n, d, r0, up, m in ((6,11,8.5,1.5,'dawn'),(7,25,16.,9.,'cloud'),(10,41,13.,5.,'cloud'),(12,54,9.,2.5,'cloud')):
        for i in range(n): a = (i+rr.uniform(-.2,.2))*tau/n+d; e = d*rr.uniform(.92,1.06); q = r0*rr.uniform(.86,1.2); C.append((cos(a)*e, sin(a)*e*.78, up+q*.28+rr.uniform(-1,1.4), q, m))
    for x, y, h, q, m in C: M.ball(m, (x,y,HEAVEN+h), q, (1.12,1.12,.80), seg=14)
    for q, w, h in ((3.5,.40,-1.8),(5.0,.20,-1.0)): ring_(M, 'halo', (0,0,HEAVEN+h), (0,0,1), q, w, 28, 6)
@model
def babel(M):
    # the tower, 150 m and not finished. One ramp winds up through rings of arches; the top is bare ribs and cranes
    M.fine = 99; rng = random.Random(2); z = -6.; r = 44.; k = 0; floors = 11
    while k < floors:
        h = 13.5*(1-.030*k); n = max(10, int(r*tau/9.5)); r2 = r*.90; M.lathe('marble', (0,0,z), [(r,0),(r*.985,h*.10),(r*.965,h*.86),(r*1.012,h*.90),(r*1.012,h),(r2*.96,h)], n*3); done = k < floors-2
        for i in range(n):
            a = (i+.5)*tau/n; gone = not done and rng.random() < .35; o = Vector((cos(a), sin(a), 0)); w = r*tau/n
            if gone: continue
            arch(M, 'marble', o*(r*.985)+Vector((0,0,z+h*.10)), w*.56, h*.66, 2.4, w*.13, math.degrees(a)+90, 6); M.box('dark' if rng.random() < .72 else 'glow', o*(r*.955)+Vector((0,0,z+h*.10)), (w*.58,1.6,h*.60), rot=(0,0,math.degrees(a)+90), bevel=0, plain=True); b = i*tau/n; q = Vector((cos(b), sin(b), 0)); M.box('concrete2', q*(r*1.0)+Vector((0,0,z)), (1.3,1.7,h*.95), taper=(.7,.7), rot=(0,0,math.degrees(b)+90), bevel=0, plain=True)
        z += h; r = r2; k += 1
    P = []
    for i in range(420): t = i/419; a = t*tau*4.6; zz = -6+t*(z+4); rr = 44*(.90**(t*floors*.985))+1.6; P.append((a, rr, zz))
    bm = bmesh.new(); S = [[bm.verts.new((cos(a)*q, sin(a)*q, h)) for q, h in ((R_-3.4,Z),(R_+2.6,Z),(R_+2.6,Z+1.5),(R_+2.0,Z+1.5),(R_+2.0,Z+.5),(R_-3.4,Z+.5))] for a, R_, Z in P]
    for a, b in zip(S, S[1:]):
        for j in range(6): bm.faces.new((a[j], b[j], b[(j+1)%6], a[(j+1)%6]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'concrete', bm, smooth=False)
    for i in range(14): a = i*tau/14; o = Vector((cos(a), sin(a), 0)); M.tube('concrete2', [o*r*.95+Vector((0,0,z-1)), o*r*.98+Vector((0,0,z+9+4*rng.random())), o*r*.62+Vector((0,0,z+17+5*rng.random()))], .9, 6, .4)
    for a, l in ((.4,26),(2.4,22),(4.3,30)): o = Vector((cos(a), sin(a), 0)); b = o*r*.8+Vector((0,0,z)); M.tube('dark', [b, b+Vector((0,0,24))], .8, 6, .5); M.tube('dark', [b+Vector((0,0,22))-o*9, b+Vector((0,0,24)), b+Vector((0,0,29))+o*l], .6, 6, .3); M.tube('dark', [b+Vector((0,0,29))+o*l, b+Vector((0,0,8))+o*l], .12, 4); M.box('concrete2', b+Vector((0,0,4))+o*l, (3,3,3.4), bevel=0, plain=True)
    for i in range(9): a = i*2.4; q = 30-1.4*i; M.lathe('copper', (cos(a)*q, sin(a)*q, 13.5*(1+i)), [(1.7,0),(1.5,20),(1.9,20.5),(1.9,22),(1.4,22)], 12)
@model
def shack(M):
    # home: a clay cottage under a straw hat, with a striped awning, a jar of dew and a vine by the door
    M.fine = .42; rng = random.Random(3); M.lathe('concrete2', (0,0,-.6), [(2.85,0),(2.82,.62),(2.70,.70),(.02,.70)], 32)
    c = Vector((-.25,-.55,.08)); M.lathe('marble', c, [(1.98,0),(2.02,.10),(1.93,.55),(1.90,1.20),(1.80,1.85),(1.60,2.05),(.02,2.05)], 36, wild=.05, grain=.8); M.lathe('copper', c, [(2.02,0),(2.09,.05),(2.05,.30),(1.95,.34)], 36)
    for r0, r1, z0, z1 in ((2.42,1.62,1.72,2.34),(1.92,1.02,2.14,2.74),(1.34,.42,2.56,3.12)):   # straw in three skirts
        n = 44; bm = bmesh.new(); T = [[bm.verts.new(c+Vector((cos(k/n*tau)*r*(1+j*.030*(1 if k % 2 else -1)), sin(k/n*tau)*r*(1+j*.030*(1 if k % 2 else -1)), z-(.09 if k % 2 else 0)*j))) for k in range(n)] for r, z, j in ((r0*.90,z0+.02,0),(r0,z0,1),(r0*.99,z0+.13,.6),((r0+r1)/2+.06,(z0+z1)/2+.08,.3),(r1,z1,0))]
        for a, b in zip(T, T[1:]): [bm.faces.new((a[k], a[(k+1)%n], b[(k+1)%n], b[k])) for k in range(n)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'hull', bm, smooth=False)
    M.lathe('hull', c, [(.46,3.08),(.30,3.26),(.12,3.36),(.02,3.40)], 18); ring_(M, 'copper', c+Vector((0,0,3.16)), (0,0,1), .40, .06, 24, 6); M.ball('gild', c+Vector((0,0,3.48)), .11, seg=12)
    arch(M, 'marble', (-.25,1.36,.08), .98, 1.72, .46, .20); M.box('cloth2', (-.25,1.30,.08), (.98,.10,1.42), bevel=.02); [M.box('hull2', (-.25+x,1.37,.10), (.04,.03,1.36), bevel=0) for x in (-.24,0,.24)]; M.ball('gild', (.06,1.40,.80), .055, seg=8)
    for a in (.35, 2.95):   # round windows with light behind them
        o = Vector((cos(a), sin(a), 0)); p = c+o*1.88+Vector((0,0,1.12)); M.cyl('glow', p-o*.10, .30, .12, seg=18, rot=(90,0,math.degrees(a)+90)); ring_(M, 'gild', p+o*.03, o, .33, .055, 24, 6); M.tube('gild', [p+Vector((0,0,-.3))+o*.04, p+Vector((0,0,.3))+o*.04], .025, 5); t = Vector((-o.y,o.x,0)); M.tube('gild', [p-t*.3+o*.04, p+t*.3+o*.04], .025, 5)
        M.box('copper', p+Vector((0,0,-.52))+o*.10, (.74,.24,.20), rot=(0,0,math.degrees(a)+90), bevel=.03); [petal(M, 'petal' if k % 2 else 'sun', p+Vector((0,0,-.33))+o*.10+t*(k-3)*.10, (rng.uniform(-.5,.5), rng.uniform(-.5,.5), 1), o, .24, .15, .3, .5, .2, 3, 2, .012) for k in range(7)]
    n = 6
    for k in range(n): sheet(M, 'sail' if k % 2 == 0 else 'white', lambda u, v, k=k: Vector((-1.45+2.75*(k+u)/n, 1.28+1.42*v, 2.12-.48*v-.12*sin(pi*v)-.05*sin(u*pi))), 3, 7, .02)
    for x in (-1.40,1.25): M.tube('leather', [(x,2.62,.05),(x,2.62,1.70)], .055, 8); M.ball('gild', (x,2.62,1.74), .08, seg=10)
    M.lathe('concrete', (1.95,1.15,.08), [(.22,0),(.26,.04),(.44,.34),(.46,.60),(.36,.88),(.22,1.0),(.28,1.10),(.20,1.10),(.02,1.02)], 24); M.lathe('water', (1.95,1.15,1.08), [(.20,0),(.02,.01)], 14); ring_(M, 'gild', (1.95,1.15,.68), (0,0,1), .455, .03, 24, 6)
    M.box('leather', (-1.95,1.35,.42), (1.0,.36,.08), rot=(0,0,28), bevel=.02); [M.box('leather', (-1.95+s*.36,1.35+s*.19,.08), (.09,.28,.34), rot=(0,0,28), bevel=.015) for s in (-1,1)]
    for x, y, r in ((2.15,.15,.26),(1.75,-.05,.21)): M.lathe('hull', (x,y,.08), [(r*.8,0),(r,.10),(r*1.12,.30),(r*1.12,.36),(r*.96,.36),(.02,.28)], 18); [M.ball('fruit' if k % 2 else 'glow', (x+cos(k*1.6)*r*.5,y+sin(k*1.6)*r*.5,.42), .10, seg=8) for k in range(4)]
    V = [Vector(q) for q in ((1.05,1.42,.08),(1.12,1.40,.7),(.98,1.45,1.3),(.62,1.62,1.82),(.05,1.68,2.0),(-.55,1.66,1.92))]; M.tube('stem', V, .045, 7, .02)
    for i in range(22): t = i/21*4.99; p = V[int(t)].lerp(V[int(t)+1], t % 1); petal(M, 'stem' if i % 4 else 'petalwhite', p, (rng.uniform(-1,1), .8, rng.uniform(-.4,1)), (0,.4,1), .24, .17, .2, .4, .25, 3, 2, .012)
@model
def study(M):
    # where research happens: a scroll as tall as a house stands open behind the table of sand
    M.fine = .55; plinth(M, 4, .22); f = lambda u: Vector((-1.12+2.84*u, -1.12+.55*(2*u-1)**2, 0))
    for s in (-1,1):   # its two rollers
        x, y = s*1.56, -.80; M.lathe('white', (x,y,.42), [(.17,0),(.27,.02),(.28,1.20),(.27,2.44),(.17,2.46)], 24); M.lathe('leather', (x,y,.2), [(.20,0),(.24,.06),(.12,.16),(.10,.30),(.26,.24)], 18); M.lathe('gild', (x,y,2.86), [(.30,0),(.33,.05),(.30,.10),(.12,.14),(.10,.26),(.19,.36),(.19,.46),(.10,.56),(.02,.60)], 20); ring_(M, 'gild', (x,y,.44), (0,0,1), .28, .05, 24, 6)
    sheet(M, 'white', lambda u, v: f(u)+Vector((0,.02*sin(v*9),.50+2.34*v)), 18, 8, .05)
    P = lambda u, z: f(u)+Vector((0,.05,z)); rr = random.Random(2)
    for z in (.78,1.00,1.22,1.44): [M.tube('hull2', [P(a+(b-a)*i/5, z) for i in range(6)], .032, 5) for a, b in ((.10,.10+rr.uniform(.24,.34)),(.55,.55+rr.uniform(.24,.36)))]
    M.tube('leather', [P(.5,1.62),P(.505,1.90),P(.495,2.10)], .055, 7, .035); [M.ball(m, P(u,z), r, (1,.22,1), 14) for u, z, r, m in ((.5,2.34,.26,'stem'),(.42,2.22,.19,'stem'),(.58,2.22,.19,'stem'),(.45,2.36,.055,'fruit'),(.54,2.24,.055,'fruit'),(.57,2.38,.05,'fruit'))]; [M.ball('gild', P(u,2.36), .11, (1,.25,1), 12) for u in (.16,.84)]
    M.lathe('marble', (0,.52,.16), [(1.24,0),(1.22,.10),(1.10,.16),(.50,.18),(.36,.34),(.34,.52),(.60,.68),(1.00,.76),(1.04,.86),(.94,.88),(.90,.78),(.02,.76)], 36); ring_(M, 'gild', (0,.52,.98), (0,0,1), 1.02, .035); ring_(M, 'gild', (0,.52,.33), (0,0,1), 1.0, .03)
    for x, y, r, n in ((-1.52,1.30,.26,5),(1.55,-.05,.24,4)):   # jars full of scrolls
        M.lathe('concrete', (x,y,.2), [(r*.7,0),(r,.16),(r*1.1,.40),(r*.8,.66),(r*.95,.74),(r*.78,.74),(.02,.62)], 20)
        for k in range(n): a = k*tau/n; q = Vector((x+cos(a)*r*.4, y+sin(a)*r*.4, .70)); e = q+Vector((cos(a)*.10, sin(a)*.10, .46+.10*(k % 2))); M.tube('white' if k % 3 else 'sail', [q, e], .068, 9); M.ball('gild', e, .055, seg=8)
    M.lathe('marble', (1.48,1.24,.2), [(.26,0),(.24,.06),(.10,.14),(.08,.80),(.14,.90),(.02,.92)], 16); [M.box('white', (1.48+s*.16,1.24,1.12), (.33,.42,.05), rot=(-24,-s*12,0), bevel=.012) for s in (-1,1)]; M.box('copper', (1.48,1.22,1.07), (.72,.48,.04), rot=(-24,0,0), bevel=.012); M.tube('petal', [(1.48,1.44,1.05),(1.50,1.50,.86),(1.46,1.50,.70)], .02, 5)
    M.part('sand', (0,.52,.95)); N = 22; bm = bmesh.new(); V = {}
    for i in range(N+1):
        for j in range(N+1): x, y = -1+2*i/N, -1+2*j/N; k = max(abs(x),abs(y)); l = math.hypot(x,y); q_ = .89*(k/l if l > 1e-6 else 0); x, y = x*q_, y*q_; q = max(0, 1-(math.hypot(x,y)/.89)**4); V[i,j] = bm.verts.new((x, .52+y, .955+.055*q*(1+sin(x*7+sin(y*4)*1.3))+.05*q*max(0,cos(x*2.1-y*1.4))))
    for i in range(N):
        for j in range(N): bm.faces.new((V[i,j],V[i+1,j],V[i+1,j+1],V[i,j+1]))
    put(M, 'spice', bm)
    M.part('orrery', (0,.52,1.0)); M.lathe('gild', (0,.52,.98), [(.09,0),(.10,.04),(.035,.10),(.03,.86),(.07,.90),(.07,.98),(.01,1.0)], 14); M.ball('glow', (0,.52,2.04), .15, seg=18)
    for r, z, t, a, b, m in ((.40,1.55,14,.4,.075,'cloth2'),(.62,1.42,-9,2.6,.10,'sail'),(.82,1.66,6,4.4,.07,'lilac')):
        Q = Matrix.Rotation(a, 3, 'Z') @ Matrix.Rotation(math.radians(t), 3, 'X'); o = Vector((0,.52,z)); ring_(M, 'gild', o, Q @ Vector((0,0,1)), r, .022, 36, 6); [M.tube('gild', [o, o+Q @ Vector((r*q,0,0))], .014, 5) for q in (-1,1)]; M.ball(m, o+Q @ Vector((r,0,0)), b, seg=14); M.ball('white', o-Q @ Vector((r,0,0)), b*.6, seg=10)
@model
def law(M):
    """Both tables whole and as tall as a man, side by side (Exodus 31:18). The game writes on their fronts, so nothing lies there between .45 and 1.95. By them what the ark kept with them: the pot of manna and the rod that budded (Hebrews 9:4), and an olive."""
    M.fine = .42; plinth(M, 4, .16); M.floor = .5; rng = random.Random(10); F, B = .16, -.08; W, Z0, Z1 = .92, .40, 2.30
    def course(m, x, y0, y1, z, h, cuts, bevel): [M.box(m, ((a+b)/2,(y0+y1)/2,z), (b-a-.014,y1-y0,h), (1,1), bevel=bevel) for a, b in zip((-x,)+cuts, cuts+(x,))]
    course('marble', 1.46, -.62, .86, .12, .16, (-.52,.47), .025); course('marble', 1.20, -.36, .40, .26, .16, (0.,), .025)   # a step to kneel on, and the block they stand in
    for x in (-.6,.6): M.box('gild', (x,.396,.325), (1.06,.012,.030), bevel=.004)
    def table(cx):
        w = W/2; c = Z1-w; up, arc, cols = 5, 18, 5; bm = bmesh.new()
        def ring(i, y):   # up one side, over the head and down the other
            z0 = Z0+i; P = [(w-i, z0+(c-z0)*k/up) for k in range(up)]+[(cos(k*pi/arc)*(w-i), c+sin(k*pi/arc)*(w-i)) for k in range(arc+1)]+[(i-w, c+(z0-c)*(k+1)/up) for k in range(up)]; return [bm.verts.new((cx+x, y, z)) for x, z in P]
        def face(i, y, rim):   # in bands, so that the baked shade stays by the rim
            R = ring(i, y); n = len(R); [bm.faces.new((rim[k], rim[(k+1) % n], R[(k+1) % n], R[k])) for k in range(n)]; G = []
            for k in range(n//2): a, b = R[k], R[n-1-k]; G.append([a]+[bm.verts.new(a.co.lerp(b.co, q/cols)) for q in range(1, cols)]+[b])
            [bm.faces.new((p[q], p[q+1], r[q+1], r[q])) for p, r in zip(G, G[1:]) for q in range(cols)]; [bm.faces.new((G[-1][q], G[-1][q+1], R[n//2])) for q in range(cols)]
        L = [ring(i, y) for i, y in ((.042,B),(.034,B-.016),(.012,B-.016),(0,B-.004),(0,B+.036),(0,F-.036),(0,F+.004),(.012,F+.016),(.034,F+.016),(.042,F))]; n = len(L[0])
        for q, (a, b) in enumerate(zip(L, L[1:])):
            for k in range(n): bm.faces.new((a[k], a[(k+1) % n], b[(k+1) % n], b[k])).material_index = int(q != 4)
        face(.085, B, L[0]); face(.085, F, L[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); [put(M, m, b) for m, b in by_kind(bm)]; bm.free()
        for y, s in ((F,1),(B,-1)):   # a sapphire in a small sun, over the writing
            p = Vector((cx, y, 2.095)); M.ball('glowblue', p, .040, (1,.5,1.1), 12); ring_(M, 'gild', p+Vector((0,s*.004,0)), (0,1,0), .056, .012, 18, 5)
            for k in range(8): a = k*tau/8; o = Vector((cos(a), 0, sin(a))); M.tube('gild', [p+o*.078+Vector((0,s*.003,0)), p+o*(.108 if k % 2 else .125)+Vector((0,s*.003,0))], .008, 5, .003)
    table(-.52); table(.52)
    # the olive, old and small, that leans over the first of them from behind
    T = []; c = Vector((-1.50,-.72,0)); lean = Vector((.10,.26,0))
    for k in range(2): limb(M, 'bark', [c+lean*(i/8)**1.4+Vector((cos(k*pi+i*.62)*.075*(1.25-i/11), sin(k*pi+i*.62)*.075*(1.25-i/11), .08+i/8*1.12)) for i in range(9)], .100, .066, 7, .34, 4+k)
    for k in range(4): a = k*tau/4+.5; limb(M, 'bark', [c+Vector((cos(a)*r, sin(a)*r, z)) for r, z in ((.04,.42),(.15,.26),(.28,.19),(.40,.10))], .060, .018, 5, .25, k)
    for k in range(5): a = k*tau/5+.7; grow(M, 'bark', rng, c+lean+Vector((0,0,1.12)), Vector((cos(a)*.95, sin(a)*.95, .62)), .34, .045, 1, T, .30, .12, (2,2), .66, 5, 3, .2)
    L = []
    for _ in range(520):
        p, d, l = T[int(rng.random()*len(T))]; o = Vector((rng.gauss(0,1), rng.gauss(0,1), rng.gauss(0,.8))).normalized(); q = p+o*rng.uniform(.03,.24); q.x = max(q.x, -1.84); q.z = min(q.z, 1.98); d = o+d*.6+Vector((0,0,.10)); l = rng.uniform(.13,.20)
        if q.x > -1.12 and q.y > -.42: continue   # never before the writing
        L.append((q, d, l, .075, rng.random()*tau))
    leaves(M, 'leafcrown', L)
    for _ in range(9): p, d, l = T[int(rng.random()*len(T))]; M.ball('fruit', p+Vector((rng.gauss(0,.05), rng.gauss(0,.05), -.09)), .032, (1,1,1.25), 6)
    # the golden pot, and manna in it
    p = Vector((1.44,1.12,.15)); M.lathe('gild', p, [(.13,0),(.15,.02),(.10,.06),(.20,.16),(.245,.28),(.22,.40),(.14,.48),(.185,.55),(.155,.55),(.12,.47),(.02,.46)], 22); M.lathe('sail', p, [(.246,.25),(.258,.27),(.254,.32),(.235,.33)], 22); M.lathe('white', p, [(.135,.51),(.08,.58),(.02,.60)], 12)
    for s in (-1,1): M.tube('gild', [p+Vector((s*q, 0, z)) for q, z in ((.15,.51),(.27,.50),(.30,.40),(.23,.32))], .020, 6)
    for k in range(7): a = k*2.4; M.ball('white', p+Vector((cos(a)*.026*k**.6, sin(a)*.026*k**.6, .585)) if k < 4 else p+Vector((-.27-.09*(k-4), .06*(k % 2)-.02, .035)), .036, seg=8)
    # Aaron's rod, leaning on the second
    K = spline([(1.40,.20,.26),(1.33,.13,.75),(1.20,.05,1.25),(1.11,.0,1.62),(1.05,-.01,1.95),(1.04,.0,2.22)], 4); limb(M, 'bark', K, .036, .022, 7, .10, 2.)
    for i, (t, s) in enumerate(((7,1),(10,-1),(12,1),(14,1),(16,-1),(18,1),(19,-1),(20,1))):
        q = K[t]; o = Vector((.9 if s > 0 else .35, .25 if s > 0 else -.9, .55)).normalized(); e = q+o*.10; M.tube('stem', [q, e], .010, 5, .007); leaves(M, 'bough', [(q+o*.03, o+Vector((.2,-.3*s,.7)), .15, .06, 0.), (q+o*.04, o+Vector((.1,.4*s,-.4)), .13, .055, 1.)])
        x = side(o); y = o.cross(x); [petal(M, 'petalwhite', e, (x*cos(a)+y*sin(a))*.95+o*.45, o, .085, .070, .3, .3, .3, 3, 2, .004) for a in [k*tau/5+i for k in range(5)]]; M.ball('gild', e+o*.014, .015, seg=6)
    for x, y, n, sd in ((-1.62,1.10,7,1),(-1.72,.60,5,2),(1.72,-.35,6,3),(-1.10,-1.05,7,4),(.55,-1.0,5,5)):   # what comes up between the paving
        g = random.Random(sd); leaves(M, 'bough', [(Vector((x+g.uniform(-.09,.09), y+g.uniform(-.09,.09), .14)), Vector((g.uniform(-1,1), g.uniform(-1,1), 1.1)), g.uniform(.16,.26), .07, g.random()*tau) for _ in range(n*2)])
        for k in range(2 if sd != 4 else 3): q = Vector((x+g.uniform(-.12,.12), y+g.uniform(-.12,.12), .14)); h = g.uniform(.16,.26); M.tube('stem', [q, q+Vector((.02,0,h))], .010, 5); [petal(M, 'petalwhite' if sd % 2 else 'petal', q+Vector((.02,0,h)), (cos(a),sin(a),.7), (0,0,1), .085, .06, .3, .3, .3, 3, 2, .004) for a in [j*tau/5+k for j in range(5)]]; M.ball('gild', q+Vector((.02,0,h+.015)), .018, seg=6)
@model
def garage(M):
    # the ark, set down keel upward: a hall of planks on a marble arcade, and a veil for a gate
    M.fine = 1.2; plinth(M, 12, .16); M.box('marble', (0,-.1,.13), (7.6,11.2,.06), bevel=0, plain=True); H = 3.9
    for s in (-1,1):
        for y in (-5.0,-3.0,-1.0,1.0,3.0): arch(M, 'marble', (s*4.95,y,.14), 1.36, 3.0, .85, .30, 90, 10); M.box('concrete2', (s*4.72,y,.14), (.20,1.4,2.9), bevel=0); M.box('glow', (s*4.86,y,.9), (.10,.70,1.1), bevel=.03)
        M.box('marble', (s*4.92,-1.0,3.30), (1.12,10.2,.62), bevel=.05); M.box('gild', (s*5.44,-1.0,3.52), (.10,10.2,.16), bevel=.02); M.box('marble', (s*4.92,-1.0,.14), (1.16,10.2,.40), bevel=.05)
    K = lambda y: 9.0+.95*((y+.4)/5.2)**2   # the line of the keel, rising at both ends
    def S(t, y, o=0.): w = 1-.10*((y+.4)/5.2)**2; return Vector(((4.86*w+o)*cos(t*pi/2)**.80 if t < 1 else 0., y, H+(K(y)-H+o)*sin(t*pi/2)**.92))
    Y = [-5.75+10.6*i/10 for i in range(11)]; n = 9
    for s in (-1,1):
        for k in range(n):   # planks that lap like tiles
            t0, t1 = k/n, min(1., (k+1.18)/n); bm = bmesh.new(); G = []
            for y in Y: a, b = S(t0, y, .20), S(t1, y, .06); i0, i1 = S(t0, y, .04), S(t1, y, -.06); G.append([bm.verts.new((s*q.x, q.y, q.z)) for q in (a, b, i1, i0)])
            for a, b in zip(G, G[1:]): [bm.faces.new((a[q], a[(q+1)%4], b[(q+1)%4], b[q])) for q in range(4)]
            bm.faces.new(G[0]); bm.faces.new(G[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, ('leather','copper','leather','hull')[(k*3+(1 if s > 0 else 0)) % 4] if k not in (0,4) else 'hull', bm, smooth=False)
    for y in (-5.70,-2.2,1.4,4.75): M.tube('gild', [S(1-abs(t), y, .26)*1 if t >= 0 else Vector((-S(1-abs(t), y, .26).x, y, S(1-abs(t), y, .26).z)) for t in [-1+i/14 for i in range(29)]], .15, 8)
    M.tube('gild', [Vector((0,y,K(y)+.22)) for y in Y], .20, 10)
    for e, y0 in ((1,4.85),(-1,-5.75)):   # stem posts that curl over
        z = K(y0)+.22; M.tube('gild', [Vector((0,y0+e*q,z+h)) for q, h in ((0,0),(.35,.18),(.62,.60),(.66,1.10),(.42,1.48),(.05,1.50),(-.12,1.22),(.05,1.02))], .20, 10, .09)
    B = [S(i/12, -5.7) for i in range(13)]; M.poly('leather', [(-q.x, q.z) for q in B]+[(q.x, q.z) for q in B[::-1][1:]], .18, (0,-5.55,0), (90,0,0), 0); M.box('concrete2', (0,-5.55,.14), (9.4,.30,3.9), bevel=.03); [arch(M, 'marble', (x,-5.80,.5), 1.3, 2.7, .25, .22) for x in (-2.8,0,2.8)]; [M.box('cloth2', (x,-5.74,.5), (1.3,.10,2.2), bevel=0) for x in (-2.8,0,2.8)]
    F = [S(i/12, 4.75, .1) for i in range(13)]; M.poly('hull', [(-4.4,7.2),(4.4,7.2)]+[(q.x, q.z) for q in F if q.z > 7.25 and q.x < 4.4]+[(-q.x, q.z) for q in F[::-1][1:] if q.z > 7.25 and q.x < 4.4], .25, (0,4.98,0), (90,0,0), 0)
    for s in (-1,1): M.lathe('marble', (s*4.42,5.10,.14), [(.92,0),(.92,.35),(.74,.50),(.66,.60),(.60,6.1),(.72,6.3),(.92,6.6),(.92,7.0),(.02,7.0)], 24, lobes=12, depth=.03); [ring_(M, 'gild', (s*4.42,5.10,z), (0,0,1), .70, .07, 28, 6) for z in (.85,6.22)]; M.ball('glow', (s*4.42,5.10,8.35), .34, seg=14); M.lathe('gild', (s*4.42,5.10,7.85), [(.30,0),(.34,.06),(.16,.16),(.30,.30),(.26,.30),(.02,.20)], 18)
    M.box('marble', (0,5.10,7.08), (10.6,1.5,.72), bevel=.08); M.box('gild', (0,5.88,7.36), (10.4,.10,.18), bevel=.02)
    c = Vector((0,5.55,8.62)); ring_(M, 'gild', c, (0,1,0), .92, .10); M.cyl('cloth2', c-Vector((0,.42,0)), .90, .30, seg=30, rot=(-90,0,0)); M.ball('white', c+Vector((0,.10,-.05)), .28, (1.5,.8,.8), 14); M.ball('white', c+Vector((.40,.12,.16)), .17, seg=12)   # the dove with its olive branch
    [petal(M, 'white', c+Vector((-.05,.16,0)), (s_, .05, 1.0), (0,1,0), .85, .42, .1, -.1, .4, 6, 3, .03) for s_ in (-.75,.15)]; petal(M, 'white', c+Vector((-.35,.12,-.05)), (-1,0,-.15), (0,1,0), .55, .34, .1, 0, .4, 4, 3, .03); M.tube('stem', [c+Vector((.54,.16,.14)), c+Vector((.68,.18,-.05)), c+Vector((.62,.18,-.28))], .03, 6); [petal(M, 'stem', c+Vector((.64,.18,-.03-.09*k)), ((-1)**k, .1, -.5), (0,1,0), .24, .12, .1, 0, .3, 3, 2, .02) for k in range(4)]
    M.lathe('marble', (5.42,5.66,0), [(.34,0),(.30,.10),(.17,.20),(.15,1.0),(.26,1.12),(.02,1.14)], 16); M.ball('gild', (5.42,5.66,1.22), .14, seg=12); [M.lathe('concrete', (-5.35+.60*k,5.80,.02), [(.18,0),(.28,.25),(.30,.50),(.18,.76),(.24,.84),(.02,.80)], 18) for k in range(2)]
    M.part('gate', (0,5.10,7.0)); n = 9
    for k in range(n):   # the veil: broad stripes, folds all the way down
        x0 = -3.72+7.44*k/n; w = 7.44/n; sheet(M, ('sail','white','cloth2','white')[k % 4] if k != n//2 else 'sail', lambda u, v, x0=x0, w=w: Vector((x0+w*u, 5.10+.16*sin((x0+w*u)*3.4+.4)*(.35+.65*v), 7.0-6.82*v)), 6, 8, .04)
    M.tube('gild', [(-3.75,5.10,.26),(3.75,5.10,.26)], .09, 8); [M.ball('gild', (x,5.24,.22), .14, seg=10) for x in (-3,-1.5,0,1.5,3)]
@model
def workshop(M):
    # the carpenter's shop: a bench of olive wood under a vine, a press and a wheel to sharpen on
    M.fine = .55; plinth(M, 4, .22); rng = random.Random(8)
    M.box('marble', (0,-1.52,.2), (3.7,.36,1.05), bevel=.05); M.box('gild', (0,-1.33,1.12), (3.6,.05,.09), bevel=.01)
    for x, y in ((-1.70,-1.45),(1.70,-1.45),(-1.70,1.0),(1.70,1.0)): M.tube('leather', [(x,y,.1),(x*1.01,y,1.4),(x,y,2.86)], .11, 10, .085); M.lathe('marble', (x,y,.2), [(.20,0),(.19,.14),(.12,.20)], 14); M.tube('leather', [(x,y,2.25),(x*.74,y,2.82)], .05, 6)
    for y in (-1.45,1.0): M.box('leather', (0,y,2.80), (4.0,.16,.18), bevel=.03)
    for x in (-1.7,-.85,0,.85,1.7): M.box('leather', (x,-.22,2.96), (.13,3.1,.13), bevel=.025)
    n = 5   # half the roof is cloth, half is vine
    for k in range(n): sheet(M, 'sail' if k % 2 == 0 else 'white', lambda u, v, k=k: Vector((-1.90+2.0*(k+u)/n, -1.75+3.0*v, 3.14-.13*sin(pi*v*2)**2-.03*sin(u*pi))), 3, 10, .02)
    M.tube('stem', [(1.78,1.12,.2),(1.86,1.10,1.2),(1.74,1.08,2.4),(1.5,.8,3.06),(1.0,.2,3.10),(.8,-.6,3.10),(1.2,-1.4,3.08)], .055, 7, .03)
    for i in range(46): x, y = rng.uniform(.15,1.95), rng.uniform(-1.7,1.35); petal(M, 'stem', (x,y,3.06+rng.uniform(-.02,.10)), (rng.uniform(-1,1), rng.uniform(-1,1), rng.uniform(-.3,.35)), (0,0,1), .42, .34, .2, .45, .25, 3, 2, .012)
    for x, y in ((.55,.9),(1.15,1.12),(.9,.1),(1.5,.45)):   # grapes
        for k in range(11): h = k//4; a = k*2.4; M.ball('lilac', (x+cos(a)*.085*(1-h*.28), y+sin(a)*.085*(1-h*.28), 2.88-h*.11), .062, seg=7)
    [M.box('marble', (x,.38,.2), (.30,.90,.68), taper=(.85,.85), bevel=.04) for x in (-1.25,1.25)]; M.box('leather', (0,.38,.88), (3.35,1.24,.16), bevel=.04); M.box('hull', (0,1.00,.90), (3.2,.05,.11), bevel=.01)
    [M.box('gild', (-1.02+s*.42,.30,1.04), (.14,.28,1.46), bevel=.025) for s in (-1,1)]; M.box('gild', (-1.02,.30,2.42), (1.12,.42,.24), bevel=.06); M.box('marble', (-1.02,.32,1.04), (.62,.46,.16), bevel=.03); M.box('glow', (-1.02,.32,1.20), (.26,.14,.05), bevel=.01)
    M.box('hull', (.12,.50,1.04), (.90,.20,.09), rot=(0,0,8), bevel=.015); M.box('leather', (.10,.50,1.13), (.34,.15,.13), rot=(0,0,8), bevel=.04); M.ball('leather', (.24,.52,1.30), .06, seg=8); M.box('steel', (.06,.49,1.16), (.05,.12,.14), rot=(0,-30,8), bevel=.005)   # a plane, and what it takes off
    for k in range(7): x, y, r = rng.uniform(-.35,.7), rng.uniform(.65,.92), rng.uniform(.045,.08); M.tube('hull', [(x+cos(t*.9)*r, y+t*.012, 1.05+r+sin(t*.9)*r) for t in range(8)], .018, 4)
    M.box('leather', (.62,.10,1.10), (.34,.17,.17), bevel=.06); M.ball('leather', (.82,.10,1.28), .085, seg=9); [M.tube('leather', [(.62+a*.12,.10+b*.055,1.04),(.62+a*.12,.10+b*.055,1.12)], .024, 5) for a in (-1,1) for b in (-1,1)]   # a lamb for somebody's child
    M.tube('hull2', [(-1.5,-1.18,2.42),(1.5,-1.18,2.42)], .035, 6)
    for i, x in enumerate((-1.25,-.80,-.35,.10,.55,1.0,1.38)):
        z = 2.40; y = -1.12
        if i % 3 == 0: M.tube('leather', [(x,y,z),(x,y,z-.62)], .035, 6); M.box('steel', (x,y,z-.74), (.32,.12,.14), bevel=.02)
        elif i % 3 == 1: M.box('leather', (x,y,z-.24), (.16,.06,.22), bevel=.03); M.poly('steel', [(-.09,0),(.09,0),(.03,-.72),(-.09,-.72)], .02, (x,y,z-.22), (90,0,0), 0)
        else: M.tube('leather', [(x,y,z),(x,y,z-.30)], .045, 7); M.box('steel', (x,y,z-.68), (.09,.03,.40), taper=(.8,1), bevel=.006)
    for k, x in enumerate((-1.62,-1.44,-1.30)): M.box(('hull','leather','hull')[k], (x,-1.22-.02*k,.2), (.15,.07,2.0+.15*k), rot=(6,0,2*k), bevel=.015)
    lamp(M, (.35,-.30,2.72), .10, 'gild', (180,0,0)); M.lathe('concrete', (-1.62,1.42,.2), [(.18,0),(.27,.20),(.29,.40),(.18,.62),(.23,.70),(.02,.66)], 18); [M.box('gild', (1.30+s*.13,.70,1.04), (.05,.22,.28), bevel=.015) for s in (-1,1)]
    M.part('ram', (-1.02,.30,1.9)); M.cyl('gild', (-1.02,.30,1.72), .085, 1.25, seg=14); M.tube('steel', [(-1.02+.10*cos(k*.7),.30+.10*sin(k*.7),1.80+k*.022) for k in range(48)], .022, 5); M.box('marble', (-1.02,.30,1.58), (.40,.32,.18), bevel=.04); M.tube('gild', [(-1.55,.30,2.96),(-.49,.30,2.96)], .04, 7); [M.ball('gild', (x,.30,2.96), .09, seg=10) for x in (-1.55,-.49)]
    M.part('stone', (1.30,.70,1.36)); M.lathe('concrete', (1.30,.70,1.36), [(.05,-.06),(.25,-.06),(.26,-.05),(.26,.05),(.25,.06),(.05,.06)], 26, rot=(0,90,0)); M.tube('steel', [(1.05,.70,1.36),(1.62,.70,1.36)], .026, 8); M.tube('gild', [(1.62,.70,1.36),(1.62,.70,1.54)], .024, 6); M.tube('leather', [(1.60,.70,1.54),(1.74,.70,1.54)], .034, 7)
@model
def airfield(M):
    # a great flat flower to land on, with lilies for lamps
    M.fine = 1.3; plinth(M, 12, .28); M.lathe('marble', (0,0,.18), [(5.75,0),(5.75,.10),(5.60,.115),(.02,.115)], 56); ring_(M, 'gild', (0,0,.27), (0,0,1), 5.62, .07, 72, 6)
    for k in range(12):   # petals laid in the floor
        a = k*tau/12; m = ('sail','hull','cloth2')[k % 3]; Q = Matrix.Rotation(a, 3, 'Z'); L = 4.95 if k % 3 == 0 else 4.45; pts = [Q @ Vector((1.35+(L-1.35)*t, .98*sin(pi*t**.85)**.8*sgn, 0)) for sgn, T in ((-1, [i/9 for i in range(10)]),(1, [i/9 for i in range(8, 0, -1)])) for t in T]; M.poly(m, [(p.x, p.y) for p in pts], .025, (0,0,.285+.004*(k % 3)), bevel=0)
    M.lathe('copper', (0,0,.285), [(1.42,0),(1.40,.03),(.02,.035)], 36); [M.box('leather', (cos(i*2.4)*.115*math.sqrt(i+1)*2.1, sin(i*2.4)*.115*math.sqrt(i+1)*2.1, .315), (.13,.13,.015), rot=(0,0,i*137), bevel=0) for i in range(26)]
    rng = random.Random(5)
    for i in range(12):
        a = i*tau/12+tau/24; o = Vector((cos(a), sin(a), 0)); r = min(5.55, 5.70/max(abs(o.x), abs(o.y))) if i % 3 else 5.55; p = o*r+Vector((0,0,.24)); t = p+Vector((0,0,.62)); M.tube('stem', [p, p+Vector((0,0,.35))+o*.05, t], .045, 7, .035); M.ball('glow', t+Vector((0,0,.12)), .12, (1,1,1.2), 10)
        for k in range(6): b = k*tau/6; d = Vector((cos(b), sin(b), 1.1)); petal(M, 'white', t, d, Vector((-cos(b), -sin(b), .8)), .42, .20, .3, .7, .3, 4, 2, .015)
        [petal(M, 'stem', p, (cos(b), sin(b), .9), (0,0,1), .44, .16, .3, .6, .3, 4, 2, .015) for b in (a+1.2, a-1.4)]
    for x in (-3.6,-1.8,0,1.8,3.6): column(M, x, -5.62, .24, 1.0, .13)   # a balustrade at the back
    M.box('marble', (0,-5.62,1.24), (8.0,.42,.18), bevel=.04); M.box('marble', (0,-5.62,.24), (8.0,.42,.14), bevel=.04)
    x, y = -5.05, -5.05; M.lathe('marble', (x,y,.2), [(.85,0),(.82,.50),(.58,.70),(.36,1.0),(.24,1.6),(.17,7.9),(.24,8.0),(.24,8.2),(.02,8.2)], 22); [ring_(M, 'gild', (x,y,z), (0,0,1), r, .05, 24, 6) for z, r in ((.92,.60),(3.0,.24),(5.2,.21),(7.3,.19))]; M.ball('gild', (x,y,8.75), .22, seg=14); M.ball('glow', (x,y,9.35), .20, seg=14)
    for k in range(8): b = k*tau/8; petal(M, 'gild', (x,y,8.92), (cos(b), sin(b), .9), (-cos(b), -sin(b), .8), .75, .30, .3, .6, .3, 5, 3, .02)
    arch(M, 'marble', (4.95,-4.95,.24), 1.1, 2.7, .55, .26, 45); M.tube('gild', [(4.95,-4.95,2.55),(4.95,-4.95,2.2)], .04, 6); M.lathe('gild', (4.95,-4.95,1.55), [(.40,0),(.36,.08),(.25,.34),(.20,.56),(.08,.66),(.02,.67)], 22); M.ball('white', (4.95,-4.95,1.54), .10, seg=8)
    for k in range(3): M.lathe('concrete', (5.35,-3.5+.72*k,.24), [(.20,0),(.30,.25),(.32,.55),(.20,.85),(.26,.95),(.02,.90)], 18); ring_(M, 'gild', (5.35,-3.5+.72*k,.80), (0,0,1), .315, .03, 20, 6)
    M.part('sock', (-5.05,-5.05,8.4)); M.tube('gild', [(-5.05,-5.05,8.4),(-4.55,-5.05,8.46)], .045, 6); x0 = -4.55; ring_(M, 'gild', (x0,-5.05,8.46), (1,0,0), .37, .045, 24, 6); q = [(.355,.03),(.33,.55),(.30,1.05),(.26,1.55),(.21,2.05),(.17,2.5)]
    for i in range(5): M.lathe('sail' if i % 2 == 0 else 'white', (x0,-5.05,8.46), [q[i],q[i+1],(q[i+1][0]-.012,q[i+1][1]),(q[i][0]-.012,q[i][1]),q[i]], 18, rot=(0,90,0))
@model
def barracks(M):
    # "Watchman, what of the night?": a round tower that wears a crown, hung with golden shields
    M.fine = .9; plinth(M, 6); M.lathe('marble', (0,-.1,.2), [(2.62,0),(2.60,.30),(2.30,.42),(2.20,.60),(2.02,2.30),(1.98,3.10),(2.24,3.34),(2.34,3.52),(2.34,3.72),(.02,3.72)], 40); ring_(M, 'gild', (0,-.1,.62), (0,0,1), 2.26, .06, 48, 6); ring_(M, 'gild', (0,-.1,3.62), (0,0,1), 2.36, .07, 48, 6)
    for k in range(10): a = k*tau/10; M.box('marble', (cos(a)*2.10,-.1+sin(a)*2.10,3.88), (.34,.80,.66), rot=(0,0,math.degrees(a)), bevel=.05)
    arch(M, 'marble', (0,2.18,.2), 1.30, 2.35, .75, .30); M.box('cloth2', (0,2.06,.2), (1.30,.20,1.95), bevel=0); [M.box('gild', (0,2.19,z), (1.24,.05,.12), bevel=.01) for z in (.55,1.45)]; M.ball('gild', (.28,2.22,1.05), .08, seg=8); M.box('marble', (0,2.62,.16), (1.9,.60,.16), bevel=.03)
    for k, a in enumerate((.42, pi-.42, -.55, pi+.55, -pi/2)):   # shields between the windows
        o = Vector((cos(a), sin(a), 0)); p = Vector((0,-.1,2.25))+o*2.06; e = 90; M.lathe('gild', p, [(.60,0),(.62,.05),(.52,.10),(.02,.10)], 28, rot=(90,0,math.degrees(a)+90)); M.lathe('cloth2' if k % 2 else 'sail', p+o*.06, [(.44,0),(.42,.08),(.20,.13),(.02,.14)], 24, rot=(90,0,math.degrees(a)+90)); M.ball('gild', p+o*.20, .13, seg=12)
    M.lathe('marble', (0,-.1,3.9), [(1.22,0),(1.16,.20),(1.10,1.35),(1.30,1.55),(1.30,1.66),(.02,1.66)], 30)
    for k in range(6): a = k*tau/6+pi/6; o = Vector((cos(a), sin(a), 0)); M.box('glow', Vector((0,-.1,4.35))+o*1.08, (.14,.34,.70), rot=(0,0,math.degrees(a)), bevel=.03); arch(M, 'gild', Vector((0,-.1,4.28))+o*1.13, .40, .86, .10, .09, math.degrees(a)-90, 6)
    M.lathe('copper', (0,-.1,5.52), [(1.52,0),(1.54,.05),(1.10,.55),(.62,1.20),(.24,1.80),(.02,2.05)], 30); ring_(M, 'gild', (0,-.1,5.55), (0,0,1), 1.50, .06, 40, 6); M.ball('gild', (0,-.1,7.62), .15, seg=12); M.tube('gild', [(0,-.1,7.6),(0,-.1,8.5)], .035, 6); sheet(M, 'house', lambda u, v: Vector((.04+1.05*u, -.1+.12*sin(u*6)*u, 8.44-.46*v*(1-.7*u)-.18*u)), 10, 3, .02)
    out, inn = horn([Vector(q) for q in ((1.55,1.10,4.35),(1.75,1.35,4.55),(1.90,1.70,4.72),(1.98,2.10,4.95),(2.00,2.45,5.25))], .06, .30, 16, .6); put(M, 'gild', out); put(M, 'glow', inn); M.tube('marble', [(1.72,1.32,3.9),(1.72,1.32,4.50)], .07, 8)
    for s in (-1,1): M.tube('gild', [(s*1.40,2.62,.2),(s*1.40,2.62,3.0)], .045, 7); M.ball('gild', (s*1.40,2.62,3.05), .09, seg=8); M.tube('gild', [(s*1.40-.36,2.62,2.86),(s*1.40+.36,2.62,2.86)], .03, 6); sheet(M, 'house', lambda u, v, s=s: Vector((s*1.40-.32+.64*u, 2.66+.05*sin(v*6+u*3), 2.84-1.55*v-.24*(1-abs(2*u-1))*v)), 6, 9, .02)
@model
def worm_pen(M):
    # a basket big enough for a serpent, woven of rushes
    M.fine = 1.; n = 32; Rz = lambda z: 4.72+.62*sin(min(1.,z/2.5)*pi*.62)
    for k in range(n): a = k*tau/n; o = Vector((cos(a), sin(a), 0)); M.tube('leather', [o*Rz(z)+Vector((0,0,z)) for z in (-.7,.2,.9,1.6,2.25)], .13, 7, .10)
    for j in range(8):   # in front of one stake, behind the next
        z = .02+j*.30; q = (-1)**j; N = n*4; M.tube(('hull','hull','sail','hull','hull','sail','hull','hull')[j], [Vector((cos(i/N*tau), sin(i/N*tau), 0))*(Rz(z)+.17*q*cos(i/4*pi))+Vector((0,0,z)) for i in range(N+1)], .155, 6)
    N = 120   # the rim is a plait of two
    for q in (0, pi): M.tube('hull' if q == 0 else 'leather', [Vector((cos(i/N*tau), sin(i/N*tau), 0))*(Rz(2.4)+.15*cos(i/N*tau*20+q))+Vector((0,0,2.42+.15*sin(i/N*tau*20+q))) for i in range(N+1)], .17, 7)
    for a in (0, pi):   # handles
        o = Vector((cos(a), sin(a), 0)); t = Vector((-o.y, o.x, 0)); M.tube('hull', [o*5.25+t*x+Vector((0,0,2.3+h)) for x, h in ((-1.1,0),(-1.0,.65),(-.55,1.15),(0,1.32),(.55,1.15),(1.0,.65),(1.1,0))], .19, 9); M.tube('sail', [o*5.25+t*(.42*cos(i*.8)*0+.62*(i/40*2-1))+Vector((0,.0,3.58-.20*abs(i/40*2-1)))+(o*cos(i*1.1)+Vector((0,0,1))*sin(i*1.1))*.23 for i in range(41)], .05, 5)
    M.lathe('leather', (0,0,-.55), [(4.70,0),(4.70,.52),(4.45,.58),(4.40,.40),(4.40,0),(4.70,0)], 56)
    P = [Vector(q) for q in ((5.62,1.7,-.3),(5.66,1.7,2.6),(5.45,1.55,3.9),(4.85,1.3,4.65),(4.05,1.0,4.75),(3.45,.8,4.30),(3.40,.8,3.75))]; M.tube('gild', P, .15, 10, .09); M.lathe('gild', (3.40,.8,3.05), [(.52,0),(.46,.10),(.30,.42),(.24,.62),(.08,.74),(.02,.75)], 22); M.ball('white', (3.40,.8,3.02), .13, seg=10); M.lathe('marble', (5.62,1.7,-.5), [(.42,0),(.40,.72),(.24,.86)], 16)   # a crook with a bell, for feeding time
@model
def hub(M):
    # an old seat of the crew: a ring of columns, a dome like a pomegranate, wheels of eyes above it
    M.fine = 1.1; M.box('concrete2', (0,0,-1), (12,12,1.5), taper=(.98,.98), bevel=.1); [M.lathe('marble', (0,0,.45+.22*k), [(5.75-.42*k,0),(5.73-.42*k,.20),(5.60-.42*k,.22),(.02,.22)], 56) for k in range(3)]; z = 1.1
    M.lathe('concrete2', (0,0,z), [(3.35,0),(3.30,4.6),(.02,4.6)], 48); [column(M, 4.35*cos(a), 4.35*sin(a), z, 4.3, .30) for a in [k*tau/12+tau/24 for k in range(12)]]; M.lathe('marble', (0,0,z+4.3), [(4.95,0),(4.95,.34),(5.10,.44),(5.10,.66),(4.70,.78),(.02,.78)], 56); ring_(M, 'gild', (0,0,z+4.55), (0,0,1), 5.02, .10, 64, 6)
    for k in range(4):
        a = k*pi/2+pi/2; o = Vector((cos(a), sin(a), 0)); d = math.degrees(a)-90; arch(M, 'marble', o*3.36+Vector((0,0,z)), 1.9, 3.7, .5, .32, d); M.box('cloth2', o*3.30+Vector((0,0,z)), (1.9,.20,2.9), rot=(0,0,d), bevel=0); M.box('glow', o*3.36+Vector((0,0,z+.1)), (.34,.18,2.4), rot=(0,0,d), bevel=0)
    M.lathe('marble', (0,0,6.18), [(3.55,0),(3.50,.22),(3.30,.30),(3.24,1.90),(3.52,2.12),(3.52,2.34),(.02,2.34)], 48)
    for k in range(12): a = k*tau/12; o = Vector((cos(a), sin(a), 0)); arch(M, 'gild', o*3.30+Vector((0,0,6.62)), .72, 1.25, .16, .13, math.degrees(a)-90, 8); M.box('glow', o*3.25+Vector((0,0,6.64)), (.70,.14,.92), rot=(0,0,math.degrees(a)-90), bevel=0)
    D = [(3.36,0),(3.62,.50),(3.66,1.05),(3.40,1.85),(2.80,2.65),(1.95,3.30),(1.10,3.70),(.60,3.85),(.02,3.88)]; M.lathe('sail', (0,0,8.5), D, 48, lobes=12, depth=.025); [M.tube('gild', [Vector((cos(a)*r*1.02, sin(a)*r*1.02, 8.5+h+.02)) for r, h in D[:-1]], .085, 6) for a in [k*tau/12+tau/24 for k in range(12)]]
    M.lathe('marble', (0,0,12.3), [(.72,0),(.70,.16),(.50,.24),(.46,.70),(.66,.84),(.02,.86)], 24); [petal(M, 'gild', (cos(b)*.45,sin(b)*.45,13.1), (cos(b), sin(b), 1.0), (-cos(b), -sin(b), .8), .85, .42, .3, .6, .3, 5, 3, .03) for b in [k*tau/8 for k in range(8)]]
    M.part('dish', (0,0,14.6)); M.ball('glow', (0,0,14.6), .42, seg=18)
    for r, n_, m in ((1.05,(.25,.1,1),'gild'),(1.45,(1,.2,.35),'gild')):
        n_ = Vector(n_).normalized(); ring_(M, m, (0,0,14.6), n_, r, .10, 44, 8); x = side(n_); y = n_.cross(x)
        for k in range(8): o = x*cos(k*tau/8)+y*sin(k*tau/8); p = Vector((0,0,14.6))+o*r; M.ball('white', p, .17, seg=12); M.ball('cloth2', p+o*.11, .10, seg=9)
@model
def pad(M):
    # the threshing floor: harvesters empty themselves through a golden grate, under a great shell
    M.fine = 1.1; plinth(M, 8, .2); M.box('dark', (0,0,.14), (5.0,6.2,.08), bevel=0, plain=True); [M.box('gild', (0,-2.8+i*.62,.20), (4.7,.13,.08), bevel=0) for i in range(10)]; [M.box('gild', (x,0,.18), (.18,6.2,.08), bevel=.01) for x in (-2.45,-.8,.8,2.45)]; rng = random.Random(6)
    for s in (-1,1):
        M.box('marble', (s*3.40,.55,.16), (.86,5.5,.72), taper=(.88,.98), bevel=.07); M.box('gild', (s*3.40,.55,.80), (.88,5.52,.09), bevel=.02); M.box('leather', (s*3.40,.55,.86), (.60,5.2,.05), bevel=0)
        for i in range(24):   # wheat along both sides
            p = Vector((s*3.40+rng.uniform(-.18,.18), -1.95+i*.215, .88)); h = rng.uniform(.38,.62); e = p+Vector((rng.uniform(-.12,.12), rng.uniform(-.12,.12), h)); M.tube('hull', [p, (p+e)/2+Vector((.03,0,0)), e], .035, 5); M.lathe('hull', e, [(.03,-.12),(.13,-.02),(.10,.08),(.15,.14),(.11,.24),(.14,.30),(.09,.40),(.11,.46),(.05,.58),(.01,.74)], 7, rot=(rng.uniform(-14,14), rng.uniform(-14,14), 0))
        column(M, s*3.30, -3.15, .2, 4.0, .30); M.box('marble', (s*3.30,-3.15,.16), (1.1,1.1,.30), bevel=.04); M.ball('glow', (s*3.30,-3.15,5.42), .24, seg=12); [M.box('glow', (s*2.75,y,.21), (.12,.8,.05), bevel=0) for y in (3.0,-2.2)]
    M.box('marble', (0,-3.15,4.2), (7.7,.95,.50), bevel=.06); M.box('gild', (0,-2.66,4.50), (7.5,.07,.13), bevel=.01); M.box('marble', (0,-3.15,4.7), (7.2,.75,.16), bevel=.03)
    for s in (-1,1): M.lathe('gild', (s*3.30,-3.15,4.86), [(.30,0),(.34,.06),(.16,.18),(.30,.36),(.02,.40)], 16)
    c = Vector((0,-2.95,4.25)); M.tube('gild', [c, c-Vector((0,0,.45))], .20, 12); n = 11
    for k in range(n):   # the shell, ribs fanning out and down
        a = (k-(n-1)/2)/n*2.5; d = Vector((sin(a)*.95, .30, -cos(a)*.95)); petal(M, 'peach' if k % 2 else 'white', c-Vector((0,0,.30)), d, Vector((0,1,.25)), 1.35, .46, .5, .35, .75, 6, 4, .05)
    M.ball('gild', c+Vector((0,.12,-.35)), .22, seg=12)
@model
def dock(M):
    # a nest for a seraph, with a halo over it
    M.fine = 1.1; plinth(M, 8, .28); M.lathe('marble', (0,.3,.18), [(3.55,0),(3.52,.10),(3.30,.16),(.02,.16)], 48); rng = random.Random(9)
    for i in range(96):   # branches, laid round and round
        a = rng.random()*tau; r = 2.92+rng.gauss(0,.18); z = .38+rng.random()*.62; l = rng.uniform(.38,.72); t = rng.uniform(-.10,.10); q = [Vector((cos(a+u*l)*(r+t*u*3+.10*u*u), .3+sin(a+u*l)*(r+t*u*3+.10*u*u), z+rng.uniform(-.05,.05)+.10*u*rng.uniform(-1,1))) for u in (-1,-.5,0,.5,1)]; M.tube(('leather','hull','copper','leather')[i % 4], q, rng.uniform(.055,.095), 5, .04)
    for i in range(26): a = rng.random()*tau; r = rng.uniform(.5,2.5); p = Vector((cos(a)*r, .3+sin(a)*r, .36)); petal(M, ('white','peach','lilac')[i % 3], p, (rng.uniform(-1,1), rng.uniform(-1,1), .10), (0,0,1), rng.uniform(.6,.95), .30, .25, .2, .4, 4, 3, .02)
    for i in range(12): a = i*tau/12+.2; o = Vector((cos(a), sin(a), 0)); [petal(M, 'stem', o*3.1+Vector((0,.3,.75)), (o.x+rng.uniform(-.5,.5), o.y+rng.uniform(-.5,.5), rng.uniform(.2,.9)), (0,0,1), .55, .22, .2, .5, .3, 3, 2, .015) for _ in range(2)]
    for s in (-1,1): column(M, s*2.75, -3.2, .28, 5.9, .26); M.ball('gild', (s*2.75,-3.2,6.32), .22, seg=12); M.ball('glow', (s*3.35,3.35,1.05), .20, seg=12); M.lathe('marble', (s*3.35,3.35,.2), [(.34,0),(.32,.10),(.16,.20),(.13,.60),(.24,.70),(.02,.72)], 16)
    M.tube('gild', [Vector((2.75*cos(k*pi/14), -3.2, 6.2+1.55*sin(k*pi/14))) for k in range(15)], .13, 8); h = Vector((0,-3.15,6.35)); ring_(M, 'gild', h, (0,1,0), 1.05, .13, 48, 10); ring_(M, 'halo', h, (0,1,0), .76, .07, 40, 8); M.tube('gild', [h+Vector((0,-.05,1.05)), (0,-3.2,7.75)], .06, 6)
    for k in range(12): a = k*tau/12; o = Vector((cos(a), 0, sin(a))); M.tube('gild', [h+o*1.15, h+o*(1.62 if k % 2 == 0 else 1.40)], .07, 6, .02)
@model
def crate(M):
    # a chest with carrying poles and wings on its lid
    M.fine = .8; plinth(M, 4, .2); M.box('leather', (0,0,.42), (2.95,2.75,1.22), taper=(1.04,1.04), bevel=.05); M.box('gild', (0,0,.34), (3.12,2.92,.20), bevel=.05); M.box('gild', (0,0,1.52), (3.22,3.02,.18), bevel=.05); [M.lathe('gild', (sx*1.35,sy*1.25,.16), [(.10,0),(.17,.05),(.17,.14),(.10,.20),(.02,.20)], 12) for sx in (-1,1) for sy in (-1,1)]
    for sx in (-1,1):
        for sy in (-1,1): M.box('gild', (sx*1.47,sy*1.37,.42), (.20,.20,1.2), taper=(1.04,1.04), bevel=.03)
        M.tube('leather', [(sx*1.72,-1.98,1.12),(sx*1.72,1.98,1.12)], .085, 9); [M.ball('gild', (sx*1.72,y,1.12), .13, seg=10) for y in (-1.95,1.95)]; [ring_(M, 'gild', (sx*1.72,y,1.12), (0,1,0), .13, .045, 16, 6) for y in (-.9,.9)]
    B = [(-1.55,0)]+[(1.55*-cos(k*pi/10), .52*sin(k*pi/10)) for k in range(1,10)]+[(1.55,0)]; M.poly('hull', B, 2.86, (0,1.43,1.70), (90,0,0), .03); [M.poly('gild', [(x*1.03, z*1.06) for x, z in B], .20, (0,y,1.69), (90,0,0), .02) for y in (1.46,.10,-1.26)]
    for k in range(4): a = k*pi/2; o = Vector((sin(a), cos(a), 0)); p = o*(1.40 if k % 2 == 0 else 1.50)+Vector((0,0,1.0)); M.lathe('gild', p, [(.42,0),(.44,.05),(.34,.08),(.32,.03),(.02,.05)], 24, rot=(-90,0,-math.degrees(a))); M.ball('cloth2' if k % 2 else 'glow', p+o*.06, .17, (1,1,1), 12)
    [petal(M, 'white' if k else 'peach', (s*(.12+.05*k),-.04*k,2.20), (s*(.55+.38*k), 0, 1.0-.36*k), (0,1,.1), 1.25-.12*k, .50, .15, -.15, .45, 7, 4, .04) for s in (-1,1) for k in range(3)]
    M.ball('gild', (0,0,2.30), .16, seg=12)
@model
def port(M):
    # goods come out of the stores through a small doorway with a curtain
    M.fine = .6; frustum(M, 'marble', (0,0), (.96,.96), (.93,.93), -.5, .24, .02); M.box('belt', (0,.36,.24), (1.12,1.0,.07), bevel=0); [M.box('marble', (s*.72,.40,.22), (.24,1.02,.22), bevel=.03) for s in (-1,1)]
    M.box('marble', (0,-.50,.22), (1.72,.82,1.02), bevel=.06); M.lathe('copper', (0,-.50,1.22), [(1.02,0),(1.04,.05),(.72,.26),(.30,.42),(.02,.46)], 24); M.ball('gild', (0,-.50,1.74), .10, seg=10); ring_(M, 'gild', (0,-.50,1.25), (0,0,1), 1.01, .035, 28, 6)
    arch(M, 'marble', (0,-.08,.24), 1.10, 1.06, .22, .16); M.box('dark', (0,-.10,.28), (1.08,.06,.80), bevel=0); [sheet(M, 'sail' if k % 2 == 0 else 'white', lambda u, v, k=k: Vector((-.52+1.04*(k+u)/5, .02+.05*sin(u*pi)+.10*v*v, 1.10-.52*v)), 3, 4, .015) for k in range(5)]
@model
def splitter(M):
    # a sunflower that turns and hands out what comes to it
    M.box('marble', (0,0,-.35), (1.92,1.92,.72), bevel=.05, plain=True); ring_(M, 'gild', (0,0,.37), (0,0,1), .80, .05, 32, 6); M.rig(8, (0,0,.45)); [petal(M, 'hull', (cos(a)*.24,sin(a)*.24,.44), (cos(a), sin(a), .12), (0,0,1), .48, .22, .2, .2, .35, 4, 3, .03) for a in [k*tau/12 for k in range(12)]]; M.lathe('copper', (0,0,.42), [(.30,0),(.30,.07),(.20,.13),(.02,.15)], 22); [M.ball('leather', (.17*cos(a),.17*sin(a),.565), .035, seg=6) for a in [k*tau/7 for k in range(7)]]; M.rig(); [M.ball('glow', (.80*cos(a),.80*sin(a),.40), .075, (1,1,.6), 8) for a in [pi/4+k*pi/2 for k in range(4)]]
@model
def sorter(M):
    # an eye over the belt that knows one thing from another
    M.box('marble', (0,0,-.35), (1.92,1.92,.70), bevel=.05, plain=True); M.box('belt', (0,0,.36), (1.2,1.9,.06), bevel=0); [M.box('marble', (s*.78,0,.32), (.26,.90,.42), bevel=.04) for s in (-1,1)]; [M.tube('gild', [Vector((s_*.78*1, 0, .70)) for s_ in (s,)]+[Vector((s*.78*cos(k*pi/12), 0, .72+.58*sin(k*pi/12))) for k in range(1,7)], .075, 8) for s in (-1,1)]
    watcher(M, (0,.04,1.34), .27, .85, .1, 2)
@model
def tunnel(M):
    # a burrow under a mound of grass and flowers
    rng = random.Random(5); _water(M, lambda u, v: (-.73+1.46*u, v), 3); D = [(.71-1.42*(1-cos(k/8*pi/3)), -.286+1.505*sin(k/8*pi/3)) for k in range(9)]; D = [(x, max(z, 0)) for x, z in D]; M.poly('dark', [(-.71,-.3)]+[(-x, z) for x, z in D]+[(x, z) for x, z in D[::-1][1:]]+[(.71,-.3)], .10, (0,.39,.02), (90,0,0), 0); [M.box('marble', (s*.86,.5,-.4), (.14,1.0,.80), bevel=.02) for s in (-1,1)]; M.ball('stem', (0,-.32,-.30), 1.0, (.97,.66,1.52), 20, cut=-.4)
    arch(M, 'marble', (0,.28,.02), 1.42, 1.02, .26, .15)
    M.poly('marble', [(-.17,-.10),(.17,-.10),(.10,.16),(0,.24),(-.10,.16)], .30, (0,.43,1.00), (90,0,0), .02)
    for i in range(15):
        a = rng.uniform(.15, pi-.15); b = rng.uniform(-.9,.35); n = Vector((cos(a), b, sin(a))).normalized(); p = Vector((n.x*.95, -.32+n.y*.65, -.30+n.z*1.50)); x = side(n); y = n.cross(x)
        for k in range(5): q = k/5*tau+i; petal(M, ('sail','white','hull','lilac')[i % 4], p, x*cos(q)+y*sin(q)+n*.35, n, .17, .13, .15, .2, .3, 3, 2, .012)
        M.ball('sun', p+n*.03, .045, seg=6)
@model
def shaft(M):
    """The mouth of a shaft: kerb stones round a dark well, three posts with a wheel over it, and the head of the ladder."""
    M.fine = .5; M.floor = .4
    for k in range(12): a = k*tau/12; M.box('marble' if k % 3 else 'concrete2', (1.52*cos(a),1.52*sin(a),-.35), (.42,.80,.72+.05*(k % 2)), rot=(0,0,math.degrees(a)), bevel=.05)
    M.lathe('dark', (0,0,0), [(1.36,-.3),(1.36,.22),(1.30,.22),(1.26,-.28),(.02,-.29)], 28); rungs(M, (0,1.12,-.28), (0,1.36,1.25), .56, 'bark', (1,0,0))
    top = Vector((0,0,3.05))
    for k in range(3): a = k*tau/3+pi/6; f = Vector((1.62*cos(a),1.62*sin(a),-.4)); M.tube('barkwhite', [f, f.lerp(top, .5), top+(top-f)*.05], .085, 9, .065); M.lathe('gild', f+Vector((0,0,.45)), [(.02,0),(.14,.0),(.15,.06),(.11,.14)], 12)
    M.tube('cloth2', [(.12*cos(q*.9),.12*sin(q*.9),2.84+q*.012) for q in range(24)], .028, 6); M.ball('gild', (0,0,3.24), .11, seg=12)
    flywheel(M, (0,0,2.45), .26, .09, 'gild', 6); M.tube('cloth2', [(0,.26,2.45),(0,.26,-.25)], .022, 6); M.tube('cloth2', [(0,-.26,2.45),(0,-.26,.5)], .022, 6); M.lathe('leather', (0,-.26,.12), [(.02,0),(.17,.01),(.21,.34),(.18,.34),(.02,.06)], 16)
@model
def shaft_ladder(M):
    """What hangs down into the hall: the ladder, with daylight falling round it."""
    M.fine = .5; M.floor = .5; rungs(M, (0,.10,-.1), (0,-.34,4.6), .56, 'bark', (1,0,0)); [M.tube('cloth2', [(s*.28-.05,.10-.44*z/4.7,z),(s*.28+.05,.14-.44*z/4.7,z+.04)], .042, 6) for s in (-1,1) for z in (.6,1.5,2.4,3.3)]
    for k in range(7): a = k*tau/7+.2; M.box('concrete2', (.62*cos(a),.62*sin(a),-.12), (.34,.30,.20), rot=(0,0,math.degrees(a)+13*k), bevel=.05)
@model
def pillar(M):
    """1 Kings 7:15: a short pillar of brass on a stone, with lily work and a beam of cedar under the rock."""
    M.fine = .4; M.floor = .35; frustum(M, 'concrete2', (0,0), (.52,.52), (.46,.46), -.4, .16, .03)
    M.lathe('copper', (0,0,.14), [(.38,0),(.40,.06),(.31,.12),(.28,.20),(.255,1.95),(.30,2.0),(.30,2.05),(.24,2.10),(.02,2.10)], 24, lobes=12, depth=.05)
    for z in (.36,2.12): M.lathe('gild', (0,0,z), [(.27,-.04),(.32,-.02),(.32,.02),(.27,.04)], 24)
    [petal(M, 'gild', (.20*cos(k*tau/8),.20*sin(k*tau/8),2.16), (cos(k*tau/8),sin(k*tau/8),1.1), (-cos(k*tau/8),-sin(k*tau/8),1), .40, .22, .3, .45, .3, 5, 3, .02) for k in range(8)]
    M.box('bark', (0,0,2.42), (1.70,.34,.20), bevel=.03); M.box('bark', (0,0,2.60), (.34,1.50,.18), bevel=.03); [M.box('gild', (s*.70,0,2.41), (.07,.37,.23), bevel=.01) for s in (-1,1)]
@model
def hoist(M):
    """A bucket on a rope that runs through a ring of stone: the same at both ends."""
    M.fine = .3; M.floor = .35; frustum(M, 'marble', (0,0), (.94,.94), (.90,.90), -.5, .20, .02); M.lathe('dark', (0,0,.18), [(.62,0),(.62,.05),(.50,.05),(.46,.01),(.02,.0)], 24); ring_(M, 'gild', (0,0,.24), (0,0,1), .60, .05, 28, 7)
    for s in (-1,1): M.box('bark', (s*.78,0,.18), (.15,.24,1.10), taper=(1,.8), bevel=.02); M.lathe('gild', (s*.78,0,1.22), [(.13,-.06),(.14,.0),(.10,.08),(.02,.11)], 12)
    M.tube('bark', [(-.80,0,1.14),(.80,0,1.14)], .055, 9); flywheel(M, (0,0,1.14), .20, .10, 'gild', 5); [M.tube('cloth2', [(0,y,1.14),(0,y,.2)], .02, 5) for y in (-.20,.20)]
    M.lathe('leather', (0,-.20,.26), [(.02,0),(.14,.01),(.18,.28),(.15,.28),(.02,.05)], 14); ring_(M, 'gild', (0,-.20,.52), (0,0,1), .18, .018, 18, 5)
def _rail(s, z): return Vector((s*(1.20-.48*z/60), .55-1.45*z/60, z))   # where a rail of Jacob's ladder is at this height
def _lampwings(M, p, s, k=1.):
    """A small winged light: what one sees of the angels of God on it."""
    p = Vector(p); M.lathe('gild', p+Vector((0,0,-.20*k)), [(.02,0),(.12*k,.10*k),(.02,.10*k)], 8); M.ball('glow', p, .12*k, seg=8)
    for t in (-1,1): petal(M, 'white', p+Vector((t*.09*k,0,0)), (t,0,.55), (0,1,0), .55*k, .26*k, .1, -.45, .35, 3, 2, .015)
def _jacob(M, z0, z1, rng, lamps=True):
    """Rails, rungs and vines from z0 to z1. Above 40 m it is lighter work: rods of gold for slabs of marble, and the vines thin out."""
    for s in (-1,1):
        K = [_rail(s, z0+(z1-z0)*i/max(2, round((z1-z0)/4))) for i in range(max(2, round((z1-z0)/4))+1)]
        r = lambda p: .19 if p.z < 40 else .19-.08*(p.z-40)/20
        M.tube('barkwhite', K, r(K[0]), 9, r(K[-1]))
    z = 1.45; n = 0
    while z < 59.6:
        n += 1; a, b = _rail(-1, z), _rail(1, z); c = (a+b)/2; w = b.x-a.x
        if z0 <= z < z1:
            if z < 40: M.box('marble', c+Vector((0,0,-.07)), (w, .36, .14), bevel=.03 if z < 8 else 0); M.box('gild', c+Vector((0,.185,-.035)), (w-.36, .025, .07), bevel=0)
            else: M.tube('gild', [a, b], .065, 7)
            for s, q in ((-1,a),(1,b)):
                M.cyl('gild', q+Vector((0,0,-.10 if z < 40 else -.06)), .23 if z < 40 else .16, .20 if z < 40 else .11, seg=8, bevel=0)
                if lamps and n % 5 == 0: o = q+Vector((s*.34,0,.30)); M.tube('gild', [q, q+Vector((s*.28,0,.02)), o+Vector((0,0,-.18))], .03, 5); _lampwings(M, o, s, 1.15)
        z += .85 if z < 40 else 1.3
    for s in (-1,1):   # a vine winds about each rail, with white flowers
        top = min(z1, 48.); P = []; L = []; t = max(z0, .6)
        while t < top: a = t*2.1+s; P.append(_rail(s, t)+Vector((cos(a)*.23, sin(a)*.23, 0))); t += .42
        if len(P) > 2: M.tube('stem', P, .045, 4)
        for i, p in enumerate(P):
            thin = 1-max(0, p.z-22)/30; o = Vector((p.x-_rail(s, p.z).x, p.y-_rail(s, p.z).y, 0)).normalized()
            for _ in range(5):
                if rng.random() < thin: L.append((p, o+Vector((rng.gauss(0,.8), rng.gauss(0,.8), rng.gauss(0,.6))), .28+.18*rng.random(), .20, rng.random()*tau))
            if i % 5 == 1 and rng.random() < thin+.2:
                c = p+o*.11; x = side(o); y = o.cross(x)
                leaves(M, 'petalwhite', [(c, x*cos(a)+y*sin(a)+o*.35, .23, .18, 0) for a in [k*tau/5+i for k in range(5)]])
                M.ball('gild', c+o*.04, .048, seg=6)
        if L: leaves(M, 'bough', L)
@model
def jacob(M):
    """Genesis 28:12: a ladder set up on the earth, and the top of it reached to heaven. A dais of three steps, 60 m of pale wood, marble and gold. What is above 8 m is the part `rise`."""
    M.fine = 2.2; M.floor = .4; rng = random.Random(28)
    for r, z, h in ((2.95,-.5,.72),(2.50,.22,.22),(2.05,.44,.22)):
        M.lathe('marble', (0,0,z), [(r,0),(r,h-.05),(r-.05,h),(.02,h)], 40); ring_(M, 'gild', (0,0,z+h+.004), (0,0,1), r-.17, .032, 40, 5)
    for k in range(16): a = k*tau/16+pi/16; M.tube('gild', [(cos(a)*r, sin(a)*r, .665) for r in (1.62,1.82)], .03, 5)
    for s in (-1,1):   # the feet of the rails in cups of lilies, and a post of marble with a light on either side of the way up
        f = _rail(s, .66); M.lathe('gild', f+Vector((0,0,-.02)), [(.40,0),(.40,.08),(.26,.14),(.24,.34),(.19,.40)], 20)
        for k in range(8): a = k*tau/8; petal(M, 'white', f+Vector((cos(a)*.24, sin(a)*.24, .03)), (cos(a), sin(a), .75), (-cos(a), -sin(a), .8), .52, .24, .25, .5, .3, 4, 2, .02)
        column(M, s*1.72, .72, .64, 1.25, .12); _lampwings(M, (s*1.72,.72,2.20), s, 1.1)
    _jacob(M, .60, 8.0, rng); M.part('rise', (0,0,0)); _jacob(M, 8.0, 60.0, rng)
    for s in (-1,1): p = _rail(s, 60.0); M.ball('gild', p+Vector((0,0,.10)), .17, seg=12); _lampwings(M, p+Vector((0,0,.48)), s, 1.0)
@model
def ladder_head(M):
    """The top of it, which reached to heaven: the last rungs come up out of the cloud between two posts of marble under an arch of lilies. One steps off to the front."""
    M.fine = .7; M.floor = .45; rng = random.Random(12); y = -.62
    bm = bmesh.new(); A = [pi*i/20 for i in range(21)]; R = []
    for r, z in ((1.32,-.45),(1.32,-.02),(1.26,.04),(.02,.04)): R.append([bm.verts.new((r*cos(a), y+.20+r*sin(a)*.98, z)) for a in A])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(20)]
    bm.faces.new([q[0] for q in R]); bm.faces.new([q[-1] for q in R][::-1]); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.001); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'marble', bm, smooth=False)
    M.tube('gild', [(1.10*cos(a), y+.20+1.08*sin(a), .048) for a in A], .03, 6)
    for s in (-1,1):
        x = s*.66; M.tube('barkwhite', [(x*1.04, y+.04, -1.3), (x, y-.02, .6), (x*.96, y-.06, 2.0)], .11, 10, .085)
        C = [Vector((x*.96, y-.06, 2.0))]+[Vector((x*.96+s*(.17-.17*cos(a)), y-.06, 2.0+.17*sin(a))) for a in [pi*i/8 for i in range(1,11)]]; M.tube('gild', C, .07, 8, .035); M.ball('gild', C[-1], .065, seg=8)
        for z in (-.5,.45,1.55): M.lathe('gild', (x, y+.04-.04*z, z), [(.10,0),(.14,.03),(.14,.11),(.10,.14)], 10)
        column(M, s*1.38, y, -.45, 3.45, .11); _lampwings(M, (s*1.38, y+.30, 2.25), s, .85); M.tube('gild', [(s*1.38, y, 2.02), (s*1.38, y+.30, 2.05)], .025, 5)
    for z in (-.75,-.2,.35,.9,1.45): M.box('marble', (0, y+.02-.03*z, z), (1.32,.28,.11), bevel=.025); M.box('gild', (0, y+.165-.03*z, z+.025), (1.02,.02,.055), bevel=0)
    top = lambda a, r=1.38: Vector((r*cos(a), y, 3.0+r*sin(a)*.95))
    for r, t in ((1.38,.065),(1.16,.035)): M.tube('gild', [top(pi*i/24, r) for i in range(25)], t, 8)
    for i in range(9):   # lily work between and over the two bows
        a = pi*(i+.5)/9; o = Vector((cos(a), 0, sin(a))); c = top(a, 1.27); M.tube('gild', [top(a,1.16), top(a,1.38)], .025, 5)
        for t in (-1,0,1): d = Quaternion((0,1,0), -t*.55) @ o; petal(M, 'white', top(a, 1.40), d, (0,1,0), .40 if t == 0 else .32, .17, .2, .25 if t else 0, .45, 4, 2, .018)
        M.ball('sun', top(a, 1.50)+Vector((0,.04,0)), .045, seg=8)
    p = top(pi/2, 1.38)+Vector((0,0,.52)); M.tube('gild', [top(pi/2), p], .03, 6); _lampwings(M, p, 1, 1.0)
    L = []
    for s in (-1,1):   # the vine has come all the way up
        P = [Vector((s*1.38+cos(t*4.2)*.16, y+sin(t*4.2)*.16, t)) for t in [-.4+i*.17 for i in range(21)]]; M.tube('stem', P, .025, 4)
        for i, q in enumerate(P):
            for _ in range(2): L.append((q, Vector((rng.gauss(0,1), rng.gauss(0,1), rng.gauss(0,.7))), .15+.1*rng.random(), .11, rng.random()*tau))
            if i % 5 == 2:
                o = Vector((q.x-s*1.38, q.y-y, 0)).normalized(); c = q+o*.07; x = side(o); v = o.cross(x); leaves(M, 'petalwhite', [(c, x*cos(a)+v*sin(a)+o*.4, .12, .09, 0) for a in [k*tau/5 for k in range(5)]]); M.ball('gild', c+o*.03, .025, seg=6)
    leaves(M, 'bough', L)
@model
def pot(M):
    """Hebrews 9:4: the golden pot that had manna. Wide in the belly, handles like boughs of almond, and four petals of lily about its foot that gather from the cloud."""
    M.fine = .9; M.floor = .4; rng = random.Random(94)
    M.lathe('marble', (0,0,-.45), [(1.05,0),(1.05,.55),(.98,.60),(.66,.62),(.60,.72),(.46,.82),(.02,.82)], 40); ring_(M, 'gild', (0,0,.155), (0,0,1), .86, .035, 40, 6)
    M.lathe('gild', (0,0,.36), [(.50,0),(.54,.08),(.44,.16),(.56,.26),(.90,.44),(1.10,.70),(1.14,.96),(1.04,1.22),(.82,1.42),(.70,1.54),(.70,1.66),(.80,1.78)], 48)
    M.lathe('gild', (0,0,2.10), [(.78,0),(.92,.08),(.99,.16),(.94,.18),(.84,.10),(.72,.02),(.66,-.14),(.02,-.16)], 72, lobes=12, depth=.055)   # the open mouth, scalloped
    for z, r in ((1.06,1.135),(1.60,.77),(1.84,.66)): ring_(M, 'marble' if z < 1.2 else 'gild', (0,0,z), (0,0,1), r+.003, .032, 40, 6)
    for i in range(12): a = i*tau/12+pi/12; o = Vector((cos(a), sin(a), 0)); petal(M, 'marble', o*.62+Vector((0,0,.60)), o*.75+Vector((0,0,.55)), o-Vector((0,0,.7)), .62, .32, .22, -.35, .4, 5, 3, .025)
    for s in (-1,1):   # handles
        P = spline([(s*1.08,0,1.30),(s*1.40,0,1.45),(s*1.52,0,1.82),(s*1.32,0,2.12),(s*.92,0,2.20)], 5); limb(M, 'bark', P, .11, .065, 10, .22, s*3.)
        limb(M, 'bark', spline([P[10], P[10]+Vector((s*.14,.06,.20)), P[10]+Vector((s*.12,.10,.40))], 3), .055, .02, 6, .2, 1.)
        L = []
        for i, o in ((5,(s,.5,.2)),(9,(s,-.6,.3)),(12,(s*.6,.7,.6)),(15,(s*.3,-.6,1)),(10,(s*.5,.35,1.4)),(19,(0,.8,.7))):
            o = Vector(o).normalized(); c = P[min(i, len(P)-1)]+o*.12; x = side(o); v = o.cross(x)
            if i == 10: c = P[10]+Vector((s*.12,.10,.43))
            leaves(M, 'petalwhite' if i % 2 else 'blossom', [(c, x*cos(a)+v*sin(a)+o*.45, .18, .14, 0) for a in [k*tau/5+i for k in range(5)]])
            M.ball('sun', c+o*.05, .042, seg=6); L += [(c, x*cos(a)+v*sin(a), .28, .13, rng.random()*tau) for a in (1.0+i, 3.4+i)]
        leaves(M, 'bough', L)
    M.lathe('white', (0,0,1.96), [(.80,0),(.70,.14),(.50,.28),(.28,.38),(.02,.43)], 28, wild=.04, grain=5.)
    for i in range(96):   # small as the hoar frost
        a = i*2.39996; q = math.sqrt((i+.5)/96); M.ball('white', (cos(a)*q*.77, sin(a)*q*.77, 1.99+.45*(1-q**1.6)+rng.uniform(-.02,.03)), rng.uniform(.055,.092), (1,1,.6), 6, (rng.uniform(-30,30), rng.uniform(-30,30), 0))
    for k in range(4):
        a = k*pi/2+pi/4; o = Vector((cos(a), sin(a), 0)); x = side(o); at = o*.82+Vector((0,0,.10))
        petal(M, 'white', at, o+Vector((0,0,.06)), (0,0,1), .95, .86, .34, -.30, .5, 7, 4, .04)
        M.tube('gild', [at+Vector((0,0,.05)), at+o*.35+Vector((0,0,.06)), at+o*.70+Vector((0,0,.10))], .028, 6, .012); M.lathe('gild', at+Vector((0,0,-.14)), [(.13,0),(.08,.06),(.06,.14),(.10,.17),(.02,.19)], 10)
        for i in range(8): p = at+o*rng.uniform(.18,.62)+x*rng.uniform(-.17,.17); M.ball('white', p+Vector((0,0,.075)), rng.uniform(.045,.075), (1,1,.6), 6)
@model
def rod(M):
    """A brazen rod twisted like a rope, three horns curled about a crystal. Numbers 21:9. The light in the crystal is the part `lamp`: it shines when the rod is charged."""
    M.fine = .9; M.floor = .4
    for r, z, h in ((.84,-.45,.62),(.64,.17,.20),(.46,.37,.20)): M.lathe('marble', (0,0,z), [(r,0),(r,h-.04),(r-.04,h),(.02,h)], 20); ring_(M, 'gild', (0,0,z+h+.003), (0,0,1), r-.09, .022, 28, 5)
    M.lathe('copper', (0,0,.57), [(.30,0),(.31,.08),(.20,.18),(.17,.42),(.12,.50)], 24, lobes=8, depth=.08)
    for j in range(3): M.tube('copper', [(.072*cos(a), .072*sin(a), z) for z, a in [(.85+i*.115, i*.115*4.6+j*tau/3) for i in range(41)]], .078, 7)
    for z, k in ((1.02,1.2),(2.30,1.),(3.55,1.),(4.80,1.),(5.45,1.25)): M.lathe('gild', (0,0,z), [(.13*k,-.09),(.19*k,-.05),(.20*k,0),(.19*k,.05),(.13*k,.09)], 16)
    M.lathe('gild', (0,0,5.52), [(.12,0),(.17,.10),(.30,.18),(.27,.22),(.02,.20)], 24, lobes=9, depth=.07); c = Vector((0,0,6.02)); M.ball('glass', c, .27, seg=16)
    for j in range(3):
        a = j*tau/3+pi/2; o = Vector((cos(a), sin(a), 0))
        P = spline([o*r+Vector((0,0,z)) for r, z in ((.14,5.62),(.38,5.72),(.52,6.00),(.45,6.34),(.26,6.47),(.15,6.35),(.21,6.24),(.29,6.29))], 5); M.tube('copper', P, .10, 9, .022)
        M.ball('gild', P[-1], .040, seg=8); [ring_(M, 'gild', P[i], P[i+1]-P[i-1], .098-.07*i/len(P), .020, 12, 4) for i in (7,13)]
    M.part('lamp', tuple(c)); M.ball('glowblue', c, .29, seg=16); gleam(M, c, .55, 16)
@model
def wall(M):
    M.box('marble', (0,0,-.8), (1.98,1.98,3.3), taper=(1,.52), bevel=.06); M.box('copper', (0,0,2.46), (1.98,1.26,.20), bevel=.05); M.box('marble', (0,0,2.64), (1.98,.80,.24), taper=(1,.6), bevel=.05); G = [Vector((-.99+1.98*k/10, .74, 1.92-.42*sin(k/10*pi))) for k in range(11)]; M.tube('stem', G, .075, 6)   # a garland that goes on from one piece to the next
    for k in range(1,10): p = G[k]; petal(M, 'stem', p, ((-1)**k*.7, .5, -.5), (0,1,.2), .30, .17, .2, .3, .3, 3, 2, .015); (k % 3 == 0) and M.ball('sail' if k % 2 else 'hull', p+Vector((0,.08,0)), .10, seg=8)
    M.ball('sail', (-.99,.72,1.94), .13, seg=8); M.ball('sail', (.99,.72,1.94), .13, seg=8)
@model
def bed(M):
    M.box('leather', (0,0,.14), (1.0,1.94,.14), bevel=.04); [M.lathe('leather', (x,y,0), [(.05,0),(.07,.05),(.05,.12),(.06,.32)], 10) for x in (-.43,.43) for y in (-.86,.86)]; M.box('sail', (0,-.02,.26), (.92,1.76,.15), bevel=.065, taper=(.96,.98)); M.box('cloth', (0,.24,.37), (.99,1.18,.09), bevel=.04); [M.box('cloth2', (0,y,.375), (1.0,.13,.092), bevel=.03) for y in (.05,.62)]; M.box('white', (0,-.72,.39), (.64,.36,.14), bevel=.06)
    M.poly('leather', [(-.52,0),(.52,0),(.52,.42)]+[(.52*cos(k*pi/10), .42+.40*sin(k*pi/10)) for k in range(1,10)]+[(-.52,.42)], .07, (0,-.95,.08), (90,0,0), .02); M.lathe('gild', (0,-.93,.62), [(.15,0),(.15,.02),(.02,.03)], 18, rot=(-90,0,0)); [M.tube('gild', [(cos(a)*.18,-.92,.62+sin(a)*.18),(cos(a)*.27,-.92,.62+sin(a)*.27)], .017, 5) for a in [k*tau/10 for k in range(10)]]
    M.lathe('concrete', (.74,-.66,0), [(.15,0),(.20,.12),(.20,.28),(.14,.40),(.19,.45),(.02,.45)], 18); M.lathe('gild', (.74,-.66,.45), [(.09,0),(.10,.02),(.03,.05),(.07,.09),(.02,.09)], 12); M.ball('glow', (.74,-.66,.60), .07, (1,1,1.25), 10)
@model
def statue(M):
    # 25 m: somebody gentle with long hair, a young tree in his hands. Carved in sculpt.py
    from sculpt import carve, shepherd_robe, shepherd_wrap, shepherd_hair; M.fine = 1.2; rng = random.Random(7)
    for z, h, r, m in ((-.6,1.3,5.8,'marble'),(.7,.9,4.95,'hull'),(1.6,1.45,4.25,'marble')): M.lathe(m, (0,0,z), [(r+.16,0),(r+.16,h*.14),(r,h*.24),(r,h*.80),(r+.13,h*.88),(r+.13,h),(.02,h)], 40); M.lathe('gild', (0,0,z+h*.80), [(r-.02,0),(r+.09,.03),(r+.09,.09),(r-.02,.12),(r-.02,0)], 40)
    carve(M, 'marble', shepherd_robe, (-4.2,-3.6,2.9), (4.2,4.6,24.9), .085, 17000); carve(M, 'lilac', shepherd_wrap, (-4.4,-3.8,3.6), (4.4,4.6,21.6), .085, 11000); carve(M, 'gild', shepherd_hair, (-2.4,-2.4,17.6), (2.4,2.2,25.1), .06, 9000)
    for s in (-1,1): M.tube('dark', [(s*(.17+.40*t), 1.365-.17*t*t+.02*sin(pi*t), 23.29-.075*sin(pi*t)) for t in (0,.2,.4,.6,.8,1)], .022, 5)
    c = Vector((0,-.95,23.5)); ring_(M, 'gild', c, (0,1,0), 2.35, .10, 56, 8); ring_(M, 'gild', c, (0,1,0), 1.95, .045, 48, 6)
    for i in range(24): a = i/24*tau; d = Vector((cos(a),0,sin(a))); petal(M, 'gild' if i % 2 else 'white', c+d*2.42, d, (0,1,0), 1.15 if i % 2 else .75, .30, .1, 0, .3, 4, 2, .04)
    M.ball('seed', (0,3.55,16.08), .62, (1,1,.55), 14); tips = []; grow(M, 'bark', rng, Vector((0,3.55,16.1)), Vector((-.02,.02,1)), 1.25, .15, 3, tips, .22, .45, (3,3), .72, 8, 5, .06); L = []
    for p, d, r in tips:
        for _ in range(16): o = Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,1))).normalized(); L.append((p+o*rng.uniform(.05,.42), (o+Vector((0,0,.3))), rng.uniform(.34,.52), .24, rng.uniform(0,tau)))
    leaves(M, 'leaf', L); [M.ball('sail' if i % 2 else 'glow', p+Vector((0,.12,-.22)), .13, seg=8) for i, (p, d, r) in enumerate(tips[::3])]
    for i in range(22):   # flowers people have left at his feet
        a = i/22*tau+rng.uniform(-.08,.08); r = 5.35 if i % 2 else 4.6; o = Vector((sin(a)*r, cos(a)*r, .70 if i % 2 else 1.60)); m = ('sail','white','hull','lilac')[i % 4]
        for k in range(6): b = k/6*tau+i; petal(M, m, o+Vector((0,0,.16)), Vector((cos(b),sin(b),.55)), (0,0,1), .36, .24, .2, .25, .3, 3, 2, .02)
        M.ball('sun', o+Vector((0,0,.24)), .10, seg=8); M.tube('stem', [o-Vector((0,0,.05)), o+Vector((0,0,.18))], .035, 5)
def _posts(M):
    """What every wall shares: columns that hide the joints, a base, a cornice with a line of gold."""
    for x, r in ((-1,.255),(1,.245)):
        M.box('marble', (x,0,-.35), (r*2.5,r*2.5,.55), bevel=.03); M.lathe('marble', (x,0,.20), [(r*1.22,0),(r*1.26,.07),(r*1.02,.15),(r*.96,.24),(r*.86,3.18),(r*1.0,3.26),(r*1.22,3.44),(r*1.26,3.56),(.02,3.56)], 18); M.box('marble', (x,0,3.74), (r*2.5,r*2.5,.27), bevel=.02)
        M.lathe('gild', (x,0,3.36), [(r*.88,0),(r*1.04,.03),(r*1.04,.08),(r*.88,.11),(r*.88,0)], 18); M.lathe('gild', (x,0,.42), [(r*.95,0),(r*1.08,.025),(r*.95,.05),(r*.95,0)], 18)
    M.box('sail', (0,0,-.35), (1.6,.50,.60), bevel=.02); M.box('marble', (0,0,.25), (1.6,.46,.10), bevel=.02); M.box('marble', (0,0,3.66), (1.7,.46,.34), bevel=.03); M.box('gild', (0,0,3.60), (1.62,.50,.05), bevel=0)
def _garland(M, y, z, w=.72, seed=0):
    s = 1 if y > 0 else -1; G = [Vector((-w+2*w*k/12, y, z-.26*sin(k/12*pi))) for k in range(13)]; M.tube('stem', G, .028, 6)
    for k in range(1,12): petal(M, 'stem', G[k], ((-1)**k*.6,.35*s,-.6), (0,s,.2), .20, .12, .2, .3, .3, 3, 2, .012); (k % 2 == 0) and M.ball(('sail','white','hull')[(k//2+seed) % 3], G[k]+Vector((0,.05*s,0)), .062, seg=8)
def _arched(w, spring, n=8, top=1.0): return [(w,0),(w,spring)]+[(w*cos(k/n*pi/2), spring+w*top*sin(k/n*pi/2)) for k in range(1,n)]+[(0,spring+w*top)]
def _wall_round(M, m, w, spring, base, z1, t, top=1.0):
    """The wall round an arched opening that starts at `base`."""
    A = _arched(w, spring, top=top)
    for s in (-1,1): o = [(s*.80,0)]+[(s*x,z) for x, z in A]+[(0,z1-base),(s*.80,z1-base)]; o = o if s > 0 else o[::-1]; M.poly(m, o, t, (0,t/2,base), (90,0,0), 0)
    for y in (-1,1): P = [(-x, y*(t/2+.01), base+z) for x, z in A]+[(x, y*(t/2+.01), base+z) for x, z in A[::-1][1:]]; M.tube('marble', P, .062, 6)
@model
def panel(M):
    M.fine = .6; _posts(M); M.box('peach', (0,0,.35), (1.56,.30,3.3), bevel=0)
    for s in (-1,1):   # a painted niche: a lily under an arch
        A = _arched(.50, 1.55); P = [(-x, z) for x, z in A]+[(x, z) for x, z in A[::-1][1:]]; M.poly('lilac', P[::-1], .02, (0,.16 if s < 0 else .18,.72), (90,0,0), 0); M.tube('gild', [(x, s*.17, .72+z) for x, z in P]+[(P[0][0], s*.17, .72)], .035, 6); y = s*.19
        M.tube('stem', [(0,y,.80),(.03,y,1.3),(-.01,y,1.85)], .03, 6); [petal(M, 'stem', (0,y,.95+.24*k), ((-1)**k*.8,0,.75), (0,s,0), .46-.05*k, .13, .1, .25, .2, 5, 2, .012) for k in range(3)]
        for a, m in ((-62,'sail'),(62,'sail'),(-31,'white'),(31,'white'),(0,'sail')): q = math.radians(a); petal(M, m, (0,y+s*.01,1.84), (sin(q),0,cos(q)), (0,s,0), .46, .17, .1, .18, .3, 5, 2, .014)
        M.ball('gild', (0,y+s*.03,1.92), .06, seg=8); _garland(M, s*.20, 3.42, seed=s)
@model
def window(M):
    M.fine = .6; _posts(M); M.box('peach', (0,0,.35), (1.56,.30,.85), bevel=0); _wall_round(M, 'peach', .52, 1.15, 1.2, 3.65, .30); M.box('marble', (0,0,1.14), (1.30,.44,.10), bevel=.02); C = Vector((0,0,2.35))
    P = [Vector((0,0,1.25))]; ray = lambda a, r: Vector((sin(a)*r, 0, cos(a)*r))   # stained glass: a sun rising over petals, lit from inside at night
    for k in range(8):
        a, b = (-90+k*22.5), (-90+(k+1)*22.5); a, b = math.radians(a), math.radians(b); q = [C+ray(a,.17), C+ray(b,.17), C+ray(b,.52), C+ray(a,.52)]; M.poly(('paneblue','panepink','panegold')[k % 3], [(v.x, v.z) for v in q][::-1], .03, (0,.015,0), (90,0,0), 0); M.tube('gild', [C+ray(a,.16), C+ray(a,.53)], .016, 5)
    M.lathe('glow', (0,.025,2.35), [(.01,0),(.16,0),(.16,.05),(.01,.05)], 18, rot=(90,0,0)); ring_(M, 'gild', C, (0,1,0), .165, .022, 24, 6)
    for i in range(4):
        for j in range(3): M.box(('paneblue','panepink','panegold')[(i+j*2) % 3], (-.39+.26*i,0,1.24+.37*j), (.245,.03,.355), bevel=0)
    [M.box('gild', (x,0,1.22), (.028,.05,1.13), bevel=0) for x in (-.26,0,.26)]; [M.box('gild', (0,0,z), (1.04,.05,.028), bevel=0) for z in (1.60,1.97,2.33)]; [_garland(M, s*.24, 1.10, .60, s) for s in (-1,1)]
@model
def door(M):
    M.fine = .6; _posts(M); _wall_round(M, 'peach', .75, 1.92, .25, 3.65, .30, .66); M.box('marble', (0,0,-.3), (1.5,.62,.335), bevel=.03)
    for s in (-1,1): M.ball('glow', (0,s*.24,2.88), .07, seg=10); ring_(M, 'gild', (0,s*.22,2.88), (0,1,0), .12, .022, 20, 6); [petal(M, 'gild', (0,s*.22,2.88), (sin(a),0,cos(a)), (0,s,0), .34, .10, .1, 0, .3, 4, 2, .015) for a in (-1.35,-.9,-.45,0,.45,.9,1.35)]
    M.part('leaf', (0,0,0))   # a veil in twelve folds. The shader draws them up behind the arch, see case 19 of clockwork()
    for i in range(12): z = .06+i*.205; M.box(('sail','white')[i % 2] if i else 'gild', (0,.0,z), (1.50,.06+.05*(i % 2),.207), bevel=.02)
    for x in (-.45,0,.45): [M.ball('gild', (x,s*.05,.10), .05, seg=8) for s in (-1,1)]
@model
def floor(M):
    M.fine = .6; M.box('marble', (0,0,-1.0), (2.0,2.0,.96), bevel=0); M.box('peach', (0,0,-.09), (1.98,1.98,.07), bevel=0)
    for k in range(4): r = k*pi/2; c, s = cos(r), sin(r); t = lambda x, y: (x*c-y*s, x*s+y*c); M.poly('marble', [t(*p) for p in ((.06,.80),(.80,.06),(.99,.06),(.99,.99),(.06,.99))], .09, (0,0,-.09), bevel=.01); M.poly('sail' if k % 2 else 'lilac', [t(*p) for p in ((.05,.40),(.40,.05),(.71,.05),(.05,.71))], .088, (0,0,-.09), bevel=.01); M.poly('marble', [t(*p) for p in ((.04,.04),(.34,.04),(.04,.34))], .09, (0,0,-.09), bevel=.01)
    M.lathe('gild', (0,0,-.012), [(.01,0),(.13,0),(.13,.012),(.01,.012)], 16)
@model
def roof(M):
    M.fine = .6; rng = random.Random(4); M.box('hull2', (0,0,-.01), (2.0,2.0,.04), bevel=0); M.box('marble', (0,0,.03), (2.0,2.0,.15), bevel=0); M.box('stem', (0,0,.18), (1.99,1.99,.06), bevel=0)   # the ceiling is a painted sky, a garden lies on top
    for i in (-1,0,1): M.box('leather', (i*.66,0,-.15), (.10,2.0,.15), bevel=.015)
    for x in (-.33,.33):
        for y in (-.6,.05,.65): M.poly('gild', [((.10 if k % 2 == 0 else .042)*cos(k*pi/5+pi/2), (.10 if k % 2 == 0 else .042)*sin(k*pi/5+pi/2)) for k in range(10)], .012, (x+rng.uniform(-.08,.08),y,-.022), bevel=0)
    for i in range(9):
        p = Vector((rng.uniform(-.85,.85), rng.uniform(-.85,.85), .24)); m = ('sail','white','hull','lilac')[i % 4]
        for k in range(5): q = k/5*tau+i; petal(M, m, p+Vector((0,0,.05)), (cos(q),sin(q),.5), (0,0,1), .13, .09, .2, .2, .3, 3, 2, .01)
        M.ball('sun', p+Vector((0,0,.07)), .035, seg=6)
    for i in range(16): p = Vector((rng.uniform(-.92,.92), rng.uniform(-.92,.92), .22)); [petal(M, 'stem', p, (cos(q)*.6,sin(q)*.6,1), (cos(q),sin(q),0), .17, .05, .1, .3, .2, 3, 2, .008) for q in (i, i+2.1, i+4.2)]
@model
def bastion(M):
    # a slender tower with a lantern, for the corners
    M.fine = .7; M.lathe('hull', (0,0,-.4), [(1.12,0),(1.12,.34),(1.02,.44),(.02,.44)], 8, rot=(0,0,22.5)); M.lathe('marble', (0,0,.04), [(1.0,0),(.98,.14),(.86,.24),(.70,3.70),(.86,3.86),(.92,3.98),(.92,4.10),(.02,4.10)], 24); [M.lathe('gild', (0,0,z), [(r-.02,0),(r+.05,.035),(r+.05,.085),(r-.02,.12),(r-.02,0)], 24) for z, r in ((.34,.87),(3.66,.735),(2.0,.80))]
    for k in range(4):   # an arch painted on every side
        a = k*pi/2; u = Vector((cos(a+pi/2), sin(a+pi/2), 0)); o = Vector((cos(a), sin(a), 0)); f = lambda x, z: u*x+o*(math.sqrt(max((.86-.16*(z/3.7))**2-x*x, 0))+.02)+Vector((0,0,z)); A = [(-.24,2.35),(-.24,2.95),(-.20,3.14),(-.11,3.30),(0,3.40),(.11,3.30),(.20,3.14),(.24,2.95),(.24,2.35)]
        bm = bmesh.new(); bm.faces.new([bm.verts.new(f(x,z)) for x, z in A]); put(M, 'hull2', bm, smooth=False); M.tube('gild', [f(x,z)+o*.01 for x, z in A+A[:1]], .03, 6)
    for k in range(8): a = k*pi/4; M.lathe('marble', (.62*cos(a),.62*sin(a),4.14), [(.09,0),(.06,.06),(.055,.72),(.09,.80),(.02,.80)], 8)
    M.ball('glow', (0,0,4.50), .24, (1,1,1.25), 14); M.lathe('gild', (0,0,4.14), [(.22,0),(.24,.05),(.08,.10),(.08,.16),(.18,.22),(.02,.22)], 14); M.lathe('sail', (0,0,4.94), [(.80,0),(.80,.08),(.72,.18),(.50,.48),(.24,.68),(.05,.78),(.01,.78)], 20); M.ball('gild', (0,0,5.76), .09, seg=10)
    G = [Vector((.98*cos(a)*(1-.05*t), .98*sin(a)*(1-.05*t), .3+2.6*t)) for t, a in [(k/16, k/16*4.4) for k in range(17)]]; M.tube('stem', [Vector((g.x*(.93-.13*(g.z/3.7)), g.y*(.93-.13*(g.z/3.7)), g.z)) for g in G], .035, 6)
    for i, g in enumerate(G[1:]): g = Vector((g.x*(.95-.13*(g.z/3.7)), g.y*(.95-.13*(g.z/3.7)), g.z)); o = Vector((g.x,g.y,0)).normalized(); petal(M, 'stem', g, o*.5+Vector((0,0,(-1)**i*.8)), o, .30, .17, .2, .3, .3, 3, 2, .012); (i % 2 == 0) and M.ball(('sail','white','peach')[i//2 % 3], g+o*.06, .085, seg=8)
@model
def crest(M):
    # stands on the outer wall of a roofed room, facing -y: a balustrade with a trough of flowers that hang over it
    M.fine = .6; rng = random.Random(21); M.box('marble', (0,-.02,4.0), (2.0,.50,.12), bevel=.02); M.box('gild', (0,-.02,3.95), (2.0,.54,.05), bevel=0); M.box('marble', (0,-.02,4.62), (2.0,.36,.11), bevel=.03)
    for i in range(5): M.lathe('marble', (-.8+.4*i,-.02,4.12), [(.085,0),(.085,.05),(.05,.09),(.095,.22),(.045,.38),(.08,.45),(.08,.50)], 10)
    L = []
    for i in range(9):   # what grows on the garden above
        x = -.92+.23*i+rng.uniform(-.05,.05); l = rng.uniform(.30,.85); G = [Vector((x,.10,4.72)), Vector((x+.03,-.14,4.80)), Vector((x+.05,-.27,4.62)), Vector((x+rng.uniform(-.06,.1),-.31,4.62-l*.6)), Vector((x+rng.uniform(-.08,.12),-.30,4.62-l))]; M.tube('stem', G, .022, 5)
        for k in range(9): t = k/8*3.99; j = int(t); q = G[j].lerp(G[j+1], t-j); d = Vector(((-1)**k*.8, -.45, rng.uniform(-.5,.4))); petal(M, 'stem', q, d, (0,-1,.3), .19, .13, .15, .3, .3, 3, 2, .01)
        for k in range(2): q = G[2+k]+Vector((0,-.07,.05*k)); [petal(M, ('sail','white','lilac')[(i+k) % 3], q, (cos(b),-.45,sin(b)), (0,-1,0), .115, .085, .2, .2, .3, 3, 2, .01) for b in [n/5*tau+i for n in range(5)]]; M.ball('gild', q-Vector((0,.03,0)), .032, seg=6)
@model
def talus(M):
    # a bed of flowers at the foot of the same wall
    M.fine = .6; rng = random.Random(22); M.box('marble', (0,-.33,-.35), (1.92,.52,.55), bevel=.03); M.box('gild', (0,-.33,.13), (1.94,.55,.035), bevel=0); M.box('seed', (0,-.33,.16), (1.78,.40,.07), bevel=0)
    for i in range(7):
        x = -.78+.26*i; y = -.33+rng.uniform(-.09,.09); h = rng.uniform(.34,.74); t = Vector((x+rng.uniform(-.06,.06), y-.05, .2+h)); M.tube('stem', [(x,y,.2),(x+.02,y,.2+h*.5),tuple(t)], .018, 5)
        for k in range(5): a = k*2.4+i; petal(M, 'stem', (x,y,.2+.07*k), (cos(a)*.75,sin(a)*.6,.7), (0,0,1), .27, .10, .2, .4, .2, 4, 2, .01)
        m = ('sail','lilac','white','hull')[i % 4]
        for n in range(6): b = n/6*tau; petal(M, m, t, (cos(b),-.5+.6*sin(b)*0,sin(b)*.8+.25), (0,-1,.5), .17, .12, .2, .2, .3, 3, 2, .012)
        M.ball('sun', t+Vector((0,-.04,.02)), .05, seg=8)
def toward(n): Q = Vector((0,0,1)).rotation_difference(Vector(n).normalized()); return [math.degrees(a) for a in Q.to_euler()]
def dab(M, m, p, n, r, h=.05, seg=16): M.lathe(m, p, [(r,-h),(r*.97,h*.6),(r*.70,h),(.01,h*1.1)], seg, rot=toward(n))
def blades(M, A, half, r0, r1, rows, k, w, mats=('white','sail','gild'), twist=.28):
    """A reel of petals between two gold caps, turning about X."""
    M.lathe('gild', A, [(r0*.4,-half),(r0,-half+.03*r1),(r0*.92,-half+.12*r1),(r0*.92,half-.12*r1),(r0,half-.03*r1),(r0*.4,half)], 20, rot=(0,90,0)); A = Vector(A)
    for i in range(rows):
        x = -half+(i+.5)*2*half/rows
        for j in range(k): t = j/k*tau+abs(i-rows/2+.5)*twist; o = Vector((0,cos(t),sin(t))); petal(M, mats[(i+j) % len(mats)], A+Vector((x,0,0))+o*r0*.8, o, (0,-sin(t),cos(t)), r1-r0*.8, w, .25, .25, .1, 3, 2, .05*r1)
def lantern(M, p, r):
    """A lamp in the cup of a flower, looking ahead."""
    p = Vector(p); M.ball('glow', p, r*.8, seg=12); ring_(M, 'gild', p, (0,1,0), r*.95, r*.16, 20, 6)
    for k in range(7): a = k/7*tau; petal(M, 'white' if k % 2 else 'sail', p-Vector((0,r*.4,0))+Vector((cos(a),0,sin(a)))*r*.7, Vector((cos(a),.55,sin(a))), (0,1,0), r*1.5, r*.95, .2, .2, .3, 4, 2, .04*r)
def lily(M, p, h, r, m='white'):
    p = Vector(p); M.tube('stem', [p, p+Vector((0,-.04*h,h*.4)), p+Vector((0,-.1*h,h*.72))], r*.28, 8); q = p+Vector((0,-.1*h,h*.68)); M.lathe(m, q, [(r*.25,0),(r*.42,h*.10),(r*.62,h*.22),(r*.86,h*.30),(r*.74,h*.30),(r*.45,h*.16),(.01,h*.06)], 14, rot=(8,0,0))
    for k in range(6): a = k/6*tau; petal(M, m, q+Vector((cos(a)*r*.72, sin(a)*r*.72-.03*h, h*.27)), (cos(a),sin(a),.35), (0,0,1), r*.95, r*.75, .2, .35, .2, 4, 2, .03*r)
    ring_(M, 'gild', q+Vector((0,0,h*.02)), (0,0,1), r*.30, r*.07, 14, 5)
def tree(M, rng, p, h, m='leaf', n=20):
    tips = []; grow(M, 'bark', rng, Vector(p), Vector((0,0,1)), h*.52, h*.055, 3, tips, .28, .30, (3,3), .70, 7, 4, .06); L = []
    for q, d, r in tips:
        for _ in range(n): o = Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,.8))).normalized(); L.append((q+o*rng.uniform(.03,.17)*h, o+Vector((0,0,.3)), h*rng.uniform(.13,.19), h*.09, rng.uniform(0,tau)))
    leaves(M, m, L); return tips
def shape(M, m, f, u, v, smooth=True):
    bm = bmesh.new(); g = [[bm.verts.new(f(i/u, j/v)) for j in range(v+1)] for i in range(u+1)]; [bm.faces.new((g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1])) for i in range(u) for j in range(v)]; bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, smooth)

@model
def harvester(M):
    # 12 m: a ladybird that mows the manna. y is ahead. The cab, its lamps and the wheels stand where scripts/client expects them
    rng = random.Random(2); C = Vector((0,-1.25,2.35)); R = (2.85,3.95,2.95); L = Loft([(-4.6,.9,.3,.5,2.2,2.4),(-3.4,1.7,.7,.8,2.2,2.6),(-1,2.3,.9,1.0,2.2,2.8),(1.4,2.0,.9,1.0,2.3,2.8),(3.6,1.7,.55,.8,2.45,3)]); skin(M, 'hull2', L, 14, 28); M.box('dark', (0,-.6,1.35), (3.2,7.2,.6), bevel=.06)
    def E(s, t, p): return C+Vector((s*sin(p)*sin(t)*R[0], cos(t)*R[1], cos(p)*sin(t)*R[2]))
    for s in (-1,1):   # wing cases, a little open behind
        f = lambda u, v, s=s: E(s, .62+v*2.42, .03+.16*v*v+u*(1.66-.16*v*v)); sheet(M, 'sail', f, 12, 20, .11); M.tube('gild', [f(0,v/20)+Vector((0,0,.05)) for v in range(21)], .06, 6); M.tube('gild', [f(1,v/20) for v in range(21)], .075, 6); M.tube('gild', [f(u/12,0) for u in range(13)], .075, 6)
        for t, p, r in ((.95,.62,.42),(1.45,.98,.56),(1.55,.36,.36),(2.05,.62,.50),(2.25,1.22,.36),(1.0,1.28,.34)): q = E(s,t,p); n = Vector(((q-C).x/R[0]**2, (q-C).y/R[1]**2, (q-C).z/R[2]**2)).normalized(); dab(M, 'white', q+n*.05, n, r, .06, 18); ring_(M, 'gild', q+n*.07, n, r*1.02, .035, 22, 5)
        for k, m in enumerate(('lilac','white','lilac')): petal(M, m, (s*(.35+.28*k),-4.15,2.9-.32*k), (s*(.28+.22*k),-1,.12-.10*k), (0,0,1), 1.9-.2*k, .85, .15, .15, .3, 6, 3, .03)
        lantern(M, (s*1.8,4.02,3.05), .42); M.tube('gild', [(s*1.35,3.2,3.0),(s*1.7,3.7,3.05)], .11, 8)
        P = [Vector((s*.55,2.7,5.2)), Vector((s*.75,3.05,5.9)), Vector((s*1.05,3.35,6.4)), Vector((s*1.42,3.45,6.62)), Vector((s*1.66,3.35,6.45)), Vector((s*1.62,3.22,6.22))]; M.tube('gild', P, .055, 7); M.ball('sun', P[-1], .13, seg=10)
        for y in (2.35,-3.05): M.tube('gild', [(s*1.6,y,1.75),(s*2.75,y,1.05)], .26, 12)
        M.poly('gild', [(2.6,2.45),(4.2,2.2),(5.9,1.15),(6.15,.72),(5.9,.32),(5.3,.28),(4.7,.85),(2.6,1.65)], .16, (s*2.72-.08,0,0), (90,0,90), .03); dab(M, 'white', (s*2.82,5.4,.75), (s,0,0), .34, .06); ring_(M, 'gild', (s*2.86,5.4,.75), (1,0,0), .34, .05, 20, 6)
    H = Vector((0,2.4,4.25)); Hr = (1.52,1.55,1.28); on = lambda a, b, k=1.: H+Vector((sin(a)*cos(b)*Hr[0], cos(a)*cos(b)*Hr[1], sin(b)*Hr[2]))*k   # the head, with a crystal brow
    M.ball('hull2', H, 1., Hr, 28); sheet(M, 'glass', lambda u, v: on(-1.25+2.5*u, .02+.52*v, 1.02), 16, 5, .03); [M.tube('gild', [on(-1.25+2.5*k/6, .02+.52*j/5, 1.04) for j in range(6)], .035, 5) for k in range(7)]; [M.tube('gild', [on(-1.25+2.5*k/16, b, 1.04) for k in range(17)], .05, 6) for b in (.02,.54)]
    for k in range(9): a = -1.2+2.4*k/8; petal(M, 'sail' if k % 2 else 'white', on(a,.56,1.02), Vector((sin(a),cos(a),.35)), (0,0,1), .52, .44, .2, .3, .3, 4, 2, .03)
    F = Loft([(3.3,2.35,.30,.25,2.40,5),(4.5,2.6,.32,.22,2.15,5),(5.4,2.6,.26,.18,1.78,5),(6.05,2.5,.16,.12,1.42,5)]); skin(M, 'white', F, 8, 24)   # over the reel, with a hem of petals
    for k in range(11): x = -2.35+.47*k; petal(M, ('sail','white')[k % 2], (x,5.75,1.62), (0,1,-.62), (0,.5,1), .62, .50, .15, .2, .2, 4, 2, .03)
    M.tube('gild', [(-2.55,5.72,1.70),(2.55,5.72,1.70)], .06, 6); M.box('dark', (0,4.1,.55), (4.7,.5,1.5), taper=(1,.7), bevel=.04)
    for x, h in ((-1.0,1.9),(0,2.35),(1.0,1.9)): lily(M, (x,-3.55,4.0), h, .46)
    M.box('house', (0,-4.98,2.55), (1.8,.06,.42), bevel=.01)
    M.part('drum', (0,5.4,.75)); blades(M, (0,5.4,.75), 2.6, .26, .70, 12, 5, .42)
    # one track unit, drawn four times by scripts/client/ents.gd. The shader runs its plates round and turns its wheels: hl, rr and the wheels are known to tread() there
    M.part('tread', (0,0,.62)); M.rig(9); M.box('sail', (0,0,1.28), (1.22,3.0,.42), taper=(.82,.72), bevel=.06); M.box('gild', (0,0,.98), (1.02,2.5,.34), bevel=.03); M.rig(); n = 30; hl, rr = 1.45, .56; all_ = 4*hl+tau*rr
    for i in range(n):
        t = i/n*all_; q = 2*hl; a = 0
        if t < q: py, pz = -hl+t, .06
        elif t < q+pi*rr: a = (t-q)/rr; py, pz = hl+rr*sin(a), .06+rr-rr*cos(a)
        elif t < 2*q+pi*rr: a = pi; py, pz = hl-(t-q-pi*rr), .06+2*rr
        else: b = (t-2*q-pi*rr)/rr; a = pi+b; py, pz = -hl-rr*sin(b), .06+rr+rr*cos(b)
        M.box('leather', (0,py,pz), (.98,.235,.09), rot=(math.degrees(a),0,0), bevel=.012); M.box('dark', (0,py+.045*sin(a),pz-.045*cos(a)), (.86,.05,.05), rot=(math.degrees(a),0,0), bevel=0)
    for k in (-1.45,1.45):   # sprockets with bolts, so one sees them turn
        M.rig(11, (0,k,.62)); M.lathe('dark', (0,k,.62), [(.10,-.30),(.40,-.28),(.445,-.18),(.445,.18),(.40,.28),(.10,.30)], 20, rot=(0,90,0)); [(M.cyl('gild', (s*.27-(.03 if s < 0 else 0),k,.62), .13, .05, rot=(0,90,0), seg=12, bevel=0), M.bolts('gild', (s*.27-(.03 if s < 0 else 0),k,.62), .28, 5, .05, (0,90,0), .05)) for s in (-1,1)]
    for k in (-.77,-.257,.257,.77): M.rig(11, (0,k,.345)); M.lathe('dark', (0,k,.345), [(.06,-.32),(.21,-.30),(.235,-.20),(.235,.20),(.21,.30),(.06,.32)], 16, rot=(0,90,0)); [(M.cyl('gild', (s*.29-(.05 if s < 0 else 0),k,.345), .08, .05, rot=(0,90,0), seg=10, bevel=0), M.bolts('gild', (s*.29-(.05 if s < 0 else 0),k,.345), .14, 3, .035, (0,90,0), .05)) for s in (-1,1)]
    M.rig()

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
    for k in range(n+1): y = y0+k*L; w = half(y); M.box('gild', (0,y,z(y)-.12), (2*w,.42,.5), bevel=0, plain=True); [M.box('gild', (s*w*.5,y,z(y)-.40), (w*.7,.22,.10), bevel=0) for s in (-1, 1)]
    for s in (-1, 1):
        M.tube('gild', [(s*half(y)*.42,y,z(y)-.30) for y in (y0,(y0+y1)*.5,y1)], .34, 6); M.tube('gold', [(s*half(y)*.42+s*.7,y,z(y)-.22) for y in (y0+.4,(y0+y1)*.5,y1-.4)], .13, 6)
        for k in range(n):
            y = y0+(k+.5)*L; w = half(y); x = s*w*.72
            if k % 3 == 1: M.lathe('gild', (x,y,z(y)), [(.05,-.28),(.62,-.28),(.72,-.16),(.95,-.16),(.95,.1)], 14); lamp(M, (s*w*.2,y,z(y)-.25), .20)
            else: M.box('gild', (x,y,z(y)-.06), (w*.46,L-.55,.22), bevel=0, plain=True)
    for k in range(n):   # floor plates, no two bays alike
        y = y0+(k+.5)*L; w = half(y)*.74; q = (k*5+2) % 7
        if q in (0, 3): [M.box('gild', (s*w*.25,y,z(y)-.07), (w*.47,L-.55,.24), bevel=0, plain=True) for s in (-1, 1)]
        elif q == 5: M.box('dark', (0,y,z(y)-.10), (w*.9,L-.6,.3), bevel=0, plain=True); [M.box('gild', (0,y+d*(L-.8)/8,z(y)-.27), (w*.84,.14,.10), bevel=0) for d in range(-3, 4)]
        else: M.box('gild', (0,y,z(y)-.05), (w*.96,L-.55,.24), bevel=0, plain=True); M.box('sail', ((q-3)*w*.10,y,z(y)-.14), (w*.34,L*.42,.20), bevel=0, plain=True)
@model
def behemoth(M):
    # 74 m: the beast that eats grass as an ox and carries a garden. y is ahead. Bogies, reel, cab and lamps stand where scripts/client/ents.gd expects them
    M.fine = 4.; rng = random.Random(4); dome = lambda e, a, k=0.: Vector(((17.2+k)*cos(e)*cos(a), -2.6+(28.4+k)*cos(e)*sin(a), 5.4+(14.2+k)*sin(e))); TOP = .98; S = lambda u, v: dome(u*TOP, -v*tau)
    shape(M, 'gild', lambda u, v: dome(u*TOP, -v*tau, -.25), 12, 56); n, H_ = 15, .345
    for r, m in enumerate(('sail','stem','stem','peach')):   # hexagons, as on a real shell, a flower set into every green one
        for k in range(n):
            uc, vc = .10+r*H_*.76, (k+.5*(r % 2))/n; ring6 = [(uc+a*H_/2, vc+b/n/2) for a, b in ((-1,0),(-.5,1),(.5,1),(1,0),(.5,-1),(-.5,-1))]; p = S(uc,vc); d = (dome(uc*TOP,-vc*tau,1.)-p).normalized(); bm = bmesh.new(); R = []
            for f, h in ((.90,-.25),(.88,.30),(.74,.62),(.42,.80)): R.append([])
            for a, h, f in ((0,-.25,.91),(1,.32,.89),(2,.66,.74),(3,.84,.40)):
                for q in range(6):
                    for t in (0,.5): u0, v0 = ring6[q]; u1, v1 = ring6[(q+1) % 6]; u, v = u0+(u1-u0)*t, v0+(v1-v0)*t; u, v = min(max(uc+(u-uc)*f, 0), 1.), vc+(v-vc)*f; e = dome(u*TOP,-v*tau); R[a].append(bm.verts.new(e+(dome(u*TOP,-v*tau,1.)-e).normalized()*h))
            for a, b in zip(R, R[1:]): [bm.faces.new((a[q], a[(q+1) % 12], b[(q+1) % 12], b[q])) for q in range(12)]
            bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
            if r in (1,2): x = side(d); y = d.cross(x); [petal(M, 'white' if r == 1 else 'lilac', p+d*.80, x*cos(q)+y*sin(q)+d*.28, d, 1.2, .76, .2, .2, .3, 4, 2, .05) for q in [j/6*tau for j in range(6)]]; M.ball('gild', p+d*1.0, .30, seg=8)
    rim = lambda k, z, g, n=72: [Vector(((17.2+g)*cos(a), -2.6+(28.4+g)*sin(a), z)) for a in [i/n*tau for i in range(n+1)]]
    M.tube('marble', rim(0,5.3,.35), .62, 10); M.tube('gild', rim(0,5.95,.42), .20, 6); M.tube('gild', rim(0,4.66,.42), .20, 6)
    for i in range(40): a = i/40*tau; M.ball('glow', (17.95*cos(a), -2.6+29.1*sin(a), 5.3), .26, seg=8)
    shape(M, 'hull2', lambda u, v: Vector((17.0*(1-u)*cos(v*tau), -2.6+28.2*(1-u)*sin(v*tau), 5.0-2.2*min(1,u*3))), 6, 40)
    # The garden: a temple and trees around a deck of 7 by 10 tiles that the crew builds on. Walkable, so every number here is one of scripts/sim/deck.gd
    tx, ty, tz, Y = 17.2*cos(TOP), 28.4*cos(TOP), 5.4+14.2*sin(TOP), 17.75; brim = lambda a, z: Vector((tx*cos(a), -2.6+ty*sin(a), z)); shape(M, 'stem', lambda u, v: Vector((tx*.99*(1-u)*cos(v*tau), -2.6+ty*.99*(1-u)*sin(v*tau), Y-.04-.40*max(0,1-u*12)**2)), 14, 48)
    M.box('gild', (0,-3.4,Y-.064), (14.0,20.0,.12), bevel=0); [M.box('marble' if (x+y) % 2 else 'brick', (-6+2*x,5.6-2*y,Y-.06), (1.93,1.93,.12), bevel=0) for x in range(7) for y in range(10)]
    for s in (-1,1): M.box('lilac', (s*7.11,-3.4,Y-.07), (.22,20.44,.12), bevel=0); M.box('lilac', (0,-3.4+s*10.11,Y-.07), (14.0,.22,.12), bevel=0)
    a0, a1 = tau-math.acos(3.95/tx), 2*tau-math.acos(1.25/tx); G = [a0+(a1-a0)*i/46 for i in range(47)]; M.tube('marble', [brim(i/48*tau, Y-.24) for i in range(49)], .30, 8); M.tube('marble', [brim(a, Y+.90) for a in G], .13, 6)   # open where the stair arrives
    for i, a in enumerate(G): e = i in (0,46); M.lathe('marble', brim(a, Y), [(.16,0),(.10,.18),(.20,.42),(.10,.74),(.16,.92)] if not e else [(.26,0),(.26,.12),(.18,.18),(.18,.92),(.27,.98),(.27,1.08),(.02,1.08)], 8 if not e else 14); e and M.ball('gild', brim(a, Y+1.24), .20, seg=12)
    for i in range(1,45,2): p, q = brim(G[i],Y+.86), brim(G[i+2] if i < 44 else G[45],Y+.86); o = Vector((p.x,p.y+2.6,0)).normalized(); _swag(M, p+o*.17, q+o*.17, 1, .34, o, 4.2)   # green and flowers hang down on the outside, or from afar it is only a row of sticks
    k, h = .78, 2.9; c = Vector((0,9.7,Y-.02)); M.lathe('marble', c, [(3.3*k,0),(3.3*k,.18*k),(3.0*k,.18*k),(3.0*k,.36*k),(.02,.36*k)], 28); [column(M, 2.4*k*cos(a), c.y+2.4*k*sin(a), c.z+.36*k, h, .17*k) for a in [j*pi/4 for j in range(8)]]
    M.lathe('marble', c+Vector((0,0,.36*k+h)), [(2.75*k,0),(2.8*k,.16*k),(2.6*k,.30*k),(.02,.30*k)], 28); M.lathe('sail', c+Vector((0,0,.66*k+h)), [(2.4*k,0),(2.32*k,.4*k),(1.95*k,.9*k),(1.2*k,1.36*k),(.4*k,1.58*k),(.02,1.62*k)], 28); M.ball('gild', c+Vector((0,0,2.36*k+h)), .22*k, seg=10); M.ball('glow', c+Vector((0,0,1.7*k)), .42*k, seg=12)
    for i, (x, y) in enumerate(((-8.3,2.5),(8.3,2.5),(-8.3,-7.6),(8.3,-7.6))):   # their crowns begin above a head, so nobody walks through one
        limb(M, 'leather', [Vector((x,y,Y-.3)), Vector((x+.06,y-.05,Y+1.2)), Vector((x-.04,y+.03,Y+2.9))], .17, .09, 8, .1, i); T = []
        for _ in range(420): o = Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,1))).normalized(); q = Vector((x,y,Y+3.75))+Vector((o.x*1.05,o.y*1.05,o.z*.95))*rng.uniform(.72,1.); T.append((q, o+Vector((0,0,.4)), rng.uniform(.50,.68), .38, rng.uniform(0,tau)))
        leaves(M, 'bough' if i % 3 else 'boughrose', T); [M.ball('peach', (x+.98*cos(j*2.4+i),y+.98*sin(j*2.4+i),Y+3.35+j*.10), .17, seg=8) for j in range(9 if i % 3 else 0)]
    for x in (-4.6,4.6): M.tube('leather', [(x,9.6,Y-.2),(x,9.6,Y+.9)], .12, 8); lump(M, 'bough', [((x,9.6,Y+3.0),(.52,.52,2.5))], 40+int(x), 2, .10)   # a cypress on either side of the temple
    n = 0
    while n < 46:   # flowers wherever nobody builds
        a = rng.uniform(0,tau); r = math.sqrt(rng.uniform(.02,.86)); p = brim(a, Y); p = Vector((p.x*r, -2.6+(p.y+2.6)*r, Y+.02))
        if abs(p.x) < 7.6 and -13.9 < p.y < 7.1 or (p-Vector((0,9.7,p.z))).length < 3.1 or 1.0 < p.x < 4.2 and p.y < 0: continue
        n += 1; m = ('white','sail','lilac','hull')[n % 4]; [petal(M, m, p, (cos(q),sin(q),.6), (0,0,1), .42, .30, .2, .2, .3, 3, 2, .03) for q in [j/5*tau+n for j in range(5)]]; M.ball('gild', p+Vector((0,0,.09)), .10, seg=6)
    W = [(-38.2,.3),(-28.6,12.),(-26.4,14.3),(-24.2,15.9),(-21.8,17.),(-19.2,17.9),(-17.,18.05),(-16.4,Y)]; up = lambda y: next(h0+(h1-h0)*(y-y0)/(y1-y0) for (y0,h0), (y1,h1) in zip(W, W[1:]) if y <= y1+1e-6); at = [W[0][0]]   # the stair beside the tail, over the rim and down into the garden
    while at[-1] < -16.45: y = at[-1]; n = y; at.append(next((y+q*.02 for q in range(1, 60) if y+q*.02 >= -16.4 or abs(up(y+q*.02)-up(y)) >= .3), y+1.2))
    for y0, y1 in zip(at, at[1:]): y1 = min(y1,-16.4); h = up((y0+y1)/2) if up(y1)-up(y0) < .2 else up(y1)-.15; M.box('marble', (2.6,(y0+y1)/2,h-.07), (2.4,y1-y0+.10,.14), bevel=0); M.box('white', (2.6,y0-.02,h-.03), (2.4,.05,.12), bevel=0)
    for x in (1.33,3.87):
        F = [Vector((x,y,up(y)-.10)) for y in [-38.2+.545*i for i in range(41)] if y <= -16.4]; M.tube('gild', F, .11, 8); M.ball('gild', F[0], .19, seg=10); P = [Vector((x,y,up(min(y,-16.4)))) for y in at[::5] if y < -18.6]
        for q in P: M.lathe('marble', q-Vector((0,0,.12)), [(.12,0),(.07,.16),(.07,.92),(.13,1.0),(.13,1.08),(.02,1.08)], 8); M.ball('gild', q+Vector((0,0,1.06)), .11, seg=8)
        for q, r in zip(P, P[1:]+[brim(G[0] if x > 2 else G[-1], Y+.1)]): _swag(M, q+Vector((0,0,.90)), r+Vector((0,0,.90)), 1, .26, (1 if x > 2 else -1,0,0), 3.2)
    for a, w in ((2.75,1.5),(.40,1.5),(5.45,1.2)):   # little falls down the shell
        def fall(u, v, a=a, w=w): e = TOP*(1-v*.97); b = a+(u-.5)*w/12; return dome(e, b, 1.15+.15*sin(u*pi))
        sheet(M, 'water', fall, 4, 22, .06)
    for x, y in ((-8.2,-2.6),(8.2,-2.6),(-4.5,-13.9),(4.5,-13.9)): ring_(M, 'gild', (x,y,Y), (1,0,0), .50, .14, 18, 6)
    N = Loft([(17,4.0,2.4,2.4,5.0,2.3),(22,4.5,2.7,2.4,5.8,2.3),(26,4.9,3.4,2.6,6.3,2.4),(29,4.9,3.2,2.6,6.3,2.4),(30.9,4.6,1.7,2.4,6.1,2.6),(32.4,4.0,.6,1.6,5.8,2.8),(33.6,3.0,.2,.6,5.5,2.8)]); skin(M, 'peach', N, 30, 40)   # a kind old head. Its brow is the cab
    B = lambda a, b: N(3.18+.62*b, .165+.17*a)+_out(N,3.18+.62*b,.165+.17*a)*.07; sheet(M, 'glass', lambda u, v: B(u,v), 14, 6, .05); [M.tube('gild', [B(k/5,j/6) for j in range(7)], .075, 6) for k in range(6)]; [M.tube('gild', [B(k/14,b) for k in range(15)], .10, 6) for b in (0,1)]
    for k in range(9): v = .16+.18*k/8; petal(M, 'sail' if k % 2 else 'white', N(3.12,v), _out(N,3.12,v)*.5+Vector((0,1,.1)), (0,0,1), 1.0, .85, .2, .3, .3, 4, 2, .05)
    for s in (-1,1):
        eye_(M, Vector((s*4.55,28.9,7.7)), Vector((s,.42,.22)), 1.0, Vector((0,1,0)), iris='panegold', seg=22); [dab(M, 'sail', N(u, .5-s*(.5-v) if s < 0 else v)+Vector((s*.02,0,0)), (s,0,.25), r, .08, 14) for u, v, r in ((1.1,.06,.7),(1.8,.10,.5),(1.5,.0,.45))]
        lantern(M, (s*10.5,31.3,6.7), .72); M.tube('gild', [(s*10.3,30.2,5.4),(s*10.45,30.4,6.4),(s*10.5,31.0,6.7)], .15, 7)
        M.poly('gild', [(24.5,5.6),(28,5.9),(33,4.9),(35.4,3.4),(35.2,2.2),(32.6,.9),(29.6,.9),(28.4,2.8),(24.5,3.6)], .5, (s*10.2-.25,0,0), (90,0,90), .06); dab(M, 'white', (s*10.5,30.75,2.375), (s,0,0), 1.15, .15, 22); ring_(M, 'gild', (s*10.6,30.75,2.375), (1,0,0), 1.15, .14, 24, 6)
    K = Loft([(26.5,10.0,.6,.5,5.3,5),(30.2,10.2,.7,.4,5.2,5),(33.6,10.1,.5,.4,4.3,5),(35.6,9.7,.3,.3,3.3,5)]); skin(M, 'white', K, 10, 30); M.tube('gild', [(-10,34.7,4.15),(10,34.7,4.15)], .20, 6); [petal(M, ('sail','white')[k % 2], (-9.4+1.045*k,34.6,3.95), (0,1,-.75), (0,.6,1), 1.9, 1.15, .15, .2, .2, 5, 3, .08) for k in range(19)]
    M.box('dark', (0,27.0,1.9), (19.0,2.2,3.6), bevel=.1, plain=True); T = Loft([(-27,2.2,1.5,1.5,4.6,2.2),(-31,1.5,1.0,1.0,4.3,2.2),(-34.5,.8,.6,.6,4.4,2.2),(-37,.08,.1,.1,5.2,2.2)]); skin(M, 'peach', T, 12, 16)
    for si, s in enumerate((-1,1)):
        for j, y in enumerate((16.5,-3.25,-23.)):
            x = s*(13.875 if j else 11.375); M.part('bogie%d' % (si*3+j), (x,y,0)); M.box('gild', (x,y,1.6), (4.6,13.6,1.1), taper=(.92,.85), bevel=.12, plain=True); M.ball('peach', (x,y,2.95), 1., (3.15,8.5,2.75), 30, cut=0.)
            for q in (-7.125,7.125): M.lathe('marble', (x,y+q,1.875), [(.2,-2.4),(1.30,-2.35),(1.50,-1.9),(1.50,1.9),(1.30,2.35),(.2,2.4)], 18, rot=(0,90,0)); dab(M, 'gild', (x+s*2.45,y+q,1.875), (s,0,0), .95, .16)
            for q in range(6): M.lathe('marble', (x,y-4.9+q*1.95,.92), [(.1,-2.42),(.72,-2.38),(.72,2.38),(.1,2.42)], 12, rot=(0,90,0)); dab(M, 'gild', (x+s*2.48,y-4.9+q*1.95,.92), (s,0,0), .36, .10, 10)
            for k in range(3): dab(M, 'sail', (x+s*(2.35-.25*abs(k-1)),y-3.6+3.6*k,4.55), (s*.8,0,.75), .85, .12)
            for k in range(4): M.ball('white', (x-1.9+1.27*k,y+7.75,3.45), .55, (1,1,1.1), 10)
            M.lathe('hull2', (x-s*1.2,y,4.6), [(1.3,0),(1.3,1.6),(.02,1.6)], 14)
    M.part('pad', (0,0,0)); M.box('leather', (0,0,-.13), (5.6,.92,.25), taper=(1,.86), bevel=0, plain=True); M.box('gild', (0,0,.11), (5.3,.25,.21), taper=(.96,.5), bevel=0, plain=True)
    M.part('drum', (0,30.75,2.375)); blades(M, (0,30.75,2.375), 9.8, .95, 2.3, 17, 5, 1.35)
@model
def leviathan(M):
    # 52 m: a whale with the night sky on its back, drawn over the grass on two waves. y is ahead. Rollers, reels, cab and lamps stand where scripts/client/ents.gd expects them
    M.fine = 4.; rng = random.Random(9); L = Loft([(-26,.9,.7,.7,10.6,2.2),(-21.5,2.9,2.7,2.4,9.0,2.3),(-14.5,6.3,5.3,4.1,8.4,2.4),(-6.5,8.2,6.2,4.4,8.2,2.6),(1.5,8.6,5.4,4.5,8.0,2.7),(8,8.4,3.0,4.4,7.8,2.8),(13.5,8.0,1.7,4.0,7.4,2.9),(18.5,7.5,1.0,3.2,6.6,3.0),(23,7.1,.6,1.4,5.2,3.4),(25.7,6.6,.25,.5,3.9,3.6)]); skin(M, 'gild', L, 40, 56)
    cab = lambda p: abs(p.x) < 4.7 and 2.6 < p.y < 13.4 and p.z > 9.2
    us = [.15+.45*k for k in range(20)]; plates(M, 'sea', L, us, [.012+.0476*k for k in range(11)], .16, 0, .20, .13, 3, 3, .5, skip=lambda i, j: cab(L((us[i]+us[i+1])/2, .012+.0476*(j+.5))) or j == 10)
    plates(M, 'white', L, [.8+.95*k for k in range(9)], [.525+.0345*k for k in range(14)], .13, 0, .16, .10, 4, 2)   # the furrows of its belly
    Q = [(rng.uniform(.8,5.4), rng.uniform(.07,.43)) for _ in range(34)]; at = lambda u, v, h: L(u,v)+_out(L,u,v)*h
    for i, (u, v) in enumerate(Q): p, n = at(u,v,.24), _out(L,u,v); r = rng.uniform(.22,.52); M.poly('gild', [((r if k % 2 == 0 else r*.4)*cos(k*pi/5), (r if k % 2 == 0 else r*.4)*sin(k*pi/5)) for k in range(10)], .10, tuple(p), toward(n), 0)
    for i in range(0,30,3): a, b = Q[i], Q[i+1]; (abs(a[0]-b[0]) < 2.2) and M.tube('gild', [at(a[0]+(b[0]-a[0])*t/8, a[1]+(b[1]-a[1])*t/8, .24) for t in range(9)], .035, 4)
    for s in (-1,1):
        for k in range(13): u = 1.6+.42*k; p = L(u, .5 if s < 0 else 0.)+Vector((s*.18,0,0)); M.ball('glow', p, .30, (.5,1,1), 10); ring_(M, 'gild', p, (1,0,0), .38, .09, 16, 5)
        e = L(6.75, .455 if s < 0 else .045); eye_(M, e+Vector((s*.15,0,0)), Vector((s,.30,.28)), .85, Vector((0,1,0)), iris='panegold', seg=22)
        for k, m in enumerate(('sea','lilac','white')): petal(M, m, (s*(7.6-.2*k),5.5-.5*k,5.7-.22*k), (s*.80,-.62,.10-.08*k), (0,0,1), 6.6-1.1*k, 3.0-.4*k, .15, .18, .2, 9, 4, .22)
        for k, m in enumerate(('sea','lilac')): petal(M, m, (s*.3,-24.8,10.7+.1*k), (s*.82,-.32,.52+.06*k), (0,-.5,1), 8.2-1.6*k, 4.0-.7*k, .2, -.18, .3, 10, 4, .25)
        lantern(M, (s*6.6,21.7,5.9), .55); [ring_(M, 'gild', (s*4,y,z), (1,0,0), .5, .13, 18, 6) for y, z in ((-1.4,14.25),(-13.6,13.1))]
        M.poly('gild', [(18,5.2),(22,5.2),(25.4,3.6),(26,2.4),(25.2,1.0),(23,.7),(20,1.0),(18,2.6)], .4, (s*7.1-.2,0,0), (90,0,90), .05); dab(M, 'white', (s*7.36,23.7,1.72), (s,0,0), .9, .12, 20); ring_(M, 'gild', (s*7.42,23.7,1.72), (1,0,0), .9, .11, 22, 6)
    M.tube('gild', [(-7,25.5,4.05),(7,25.5,4.05)], .17, 6); [petal(M, ('white','sea')[k % 2], (-6.4+.8*k,25.4,3.9), (0,1,-1.3), (0,1,.6), 1.5, .85, .15, .2, .2, 5, 3, .06) for k in range(17)]
    for x in (-4.45,-1.5,1.5,4.45): M.box('gild', (x,13.0,10.65), (.17,.17,2.1), rot=(8,0,0), bevel=0)   # the crystal the helmsman sits in
    M.box('glass', (0,13.0,10.7), (8.9,.12,1.8), rot=(8,0,0), bevel=0, plain=True); [M.box('glass', (s*4.5,8.4,10.9), (.12,8.8,1.5), bevel=0, plain=True) for s in (-1,1)]; [M.box('gild', (s*4.52,y,10.9), (.17,.17,1.7), bevel=0) for s in (-1,1) for y in (4.2,7,10)]
    M.box('white', (0,8.4,9.45), (9.2,9.4,.9), bevel=.08, plain=True); O = Loft([(3.0,4.7,.4,.2,11.9,3),(7.5,5.0,1.0,.2,11.8,3),(12,4.9,.8,.2,11.7,3),(13.7,4.6,.25,.2,11.6,3)]); skin(M, 'sail', O, 12, 28); [petal(M, 'white' if k % 2 else 'sail', (-4.4+.8*k,13.4,11.65), (0,1,-.35), (0,.3,1), .95, .80, .15, .2, .2, 4, 2, .05) for k in range(12)]
    M.box('marble', (0,-5.2,14.71), (4.4,10.0,.24), bevel=.05); [M.lathe('marble', (x,y,13.2), [(.26,0),(.26,.14),(.17,.24),(.15,1.28),(.25,1.40),(.25,1.52)], 14) for x in (-1.9,1.9) for y in (-.75,-5.2,-9.65)]   # a gallery on its back for whoever comes along, open behind
    for x in (-2.12,2.12): M.tube('gild', [(x,-10.1,15.95),(x,-.3,15.95)], .055, 8); M.tube('gild', [(x,-10.1,15.45),(x,-.3,15.45)], .03, 6)
    for z, r in ((15.95,.055),(15.45,.03)): M.tube('gild', [(-2.12,-.3,z),(2.12,-.3,z)], r, 8)
    for x, y in [(x, -.3-1.96*k) for x in (-2.12,2.12) for k in range(6)]+[(x,-.3) for x in (-.7,.7)]: M.tube('gild', [(x,y,14.95),(x,y,15.95)], .04, 6); M.ball('gild', (x,y,16.0), .085, (1,1,1), 8)
    c = Vector((0,-13.2,13.2)); M.lathe('marble', c, [(2.4,0),(2.3,.5),(1.7,.8),(1.7,1.2),(1.9,1.35),(.02,1.35)], 24)   # it breathes through three golden horns
    for x, y, h in ((-.85,-.3,5.3),(.85,-.3,5.3),(0,.55,6.2)): M.lathe('gild', c+Vector((x,y,0)), [(.36,1.2),(.30,2.0),(.32,h-1.2),(.45,h-.6),(.72,h-.1),(.80,h),(.66,h),(.40,h-.5),(.24,h-1.2)], 16)
    M.box('dark', (0,-2,4.2), (10.5,34,1.6), bevel=.1, plain=True); M.box('house', (0,-21.0,6.35), (3.0,.10,.8), bevel=.02)
    for si, s in enumerate((-1,1)):
        x = s*8.6; y = -3.; h = 15.2; o = lambda d: x+s*d; M.part('bogie%d' % si, (x,y,0)); M.poly('gild', [(-h+.9,2.25),(-h+2.4,2.85),(h-2.4,2.85),(h-.9,2.25),(h-1.6,1.0),(h-3.0,.55),(-h+3.0,.55),(-h+1.6,1.0)], 2.1, (x-1.05,y,0), (90,0,90), .10)
        for q in (-11.4,-3.8,3.8,11.4): M.lathe('hull2', (o(-1.0),y+q,2.4), [(.1,0),(1.05,0),(1.05,1.9),(.85,2.1),(.85,3.6),(.1,3.6)], 16, rot=(0,-s*90,0))
        for k in range(14): q = -13+k*2.; M.lathe('marble', (x,y+q,.18), [(.74,-1.38),(.80,-1.25),(.80,1.25),(.74,1.38),(.2,1.42)], 12, rot=(0,90,0)); dab(M, 'gild', (o(1.40),y+q,.18), (s,0,0), .42, .10, 10)
        for d, m, H_, ph, foam in ((1.92,'sea',4.9,0.,True),(2.22,'water',3.9,.5,True)):   # a rolling wave hides the upper run
            n = 6; top = []; w = 2*(h-.3)/n
            for i in range(n*16+1): t = i/16+ph; top.append((-h+.3+i/16*w, H_-1.25+1.25*(.5+.5*cos(tau*(t+.13*sin(tau*t))))**1.4*(.8+.2*sin(t*2.1))))
            base = 1.55; bm = bmesh.new(); g = [[bm.verts.new((o(d)+e,y+a,z)) for a, z in (q, (q[0],base))] for q in top for e in (0,)]; [bm.faces.new((g[i][0],g[i+1][0],g[i+1][1],g[i][1])) for i in range(len(g)-1)]; bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.16); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False); M.tube('white', [(o(d),y+a,z) for a, z in top], .15, 6)
        M.box('sea', (o(.9),y,4.0), (2.1,2*h-1.6,.14), rot=(0,s*3,0), bevel=.04, plain=True)
        for e in (1,-1):
            A = Vector((x,y+e*h,2.0)); M.part('roll%d_%d' % (si, e > 0), A); M.lathe('marble', A, [(.3,-1.3),(1.35,-1.28),(1.50,-1.1),(1.50,1.1),(1.35,1.28),(.3,1.3)], 24, rot=(0,90,0)); dab(M, 'gild', A+Vector((s*1.3,0,0)), (s,0,0), .55, .14)
            for k in range(6): t = k/6*tau; petal(M, 'sail' if k % 2 else 'white', A+Vector((s*1.32,.45*cos(t),.45*sin(t))), (0,cos(t),sin(t)), (s,0,0), .85, .62, .1, .1, .3, 4, 2, .05)
    M.part('pad', (0,0,0)); M.box('leather', (0,0,-.10), (3.3,.84,.22), taper=(1,.9), bevel=0, plain=True); M.box('gild', (0,.10,.10), (3.4,.20,.26), taper=(.97,.45), bevel=0, plain=True)
    M.part('drum', (0,23.7,1.72)); blades(M, (0,23.7,1.72), 6.8, .75, 1.7, 17, 5, .95, ('white','sail','gild'))
    M.part('drum2', (0,20.9,1.75)); blades(M, (0,20.9,1.75), 6.0, .40, 1.1, 12, 3, .8, ('gild','white'), .5)
def _out(L, u, v): p = L(u,v); a = L(u+.02,v)-L(u-.02,v); b = L(u,v+.004)-L(u,v-.004); n = a.cross(b).normalized(); y, w, up, dn, z, e = L.sec(u); return n if n.dot(p-Vector((0,y,z))) > 0 else -n

def _swag(M, a, b, n, sag=.10, to=(0,1,0), s=1.):
    """Garlands of leaves and flowers from a to b in n bows. to: the way the room lies."""
    a, b, to = Vector(a), Vector(b), Vector(to).normalized(); d = (b-a)/n
    for i in range(n):
        G = [a+d*(i+k/10)+Vector((0,0,-sag*sin(k/10*pi)))+to*.02 for k in range(11)]; M.tube('stem', G, .010*s, 5)
        for k in range(1,10): petal(M, 'stem', G[k], d.normalized()*(-1)**k*.6+to*.35+Vector((0,0,-.6)), to, .085*s, .05*s, .2, .3, .3, 3, 2, .006); (k % 3 == 0) and M.ball(('sail','white','lilac')[(k//3+i) % 3], G[k]+to*.022*s, .026*s, seg=8)
        rose(M, a+d*i+to*.02, to, .085*s, ('white','sail','lilac')[i % 3])
    rose(M, b+to*.02, to, .085*s, 'white')
def rose(M, p, n, r, m='white'):
    p, n = Vector(p), Vector(n).normalized(); x = side(n) if abs(n.z) < .99 else Vector((1,0,0)); y = n.cross(x); [petal(M, m, p, x*cos(a)+y*sin(a)+n*.25, n, r, r*.68, .2, .2, .25, 4, 2, r*.05) for a in [k/7*tau for k in range(7)]]; M.ball('gild', p+n*r*.12, r*.20, seg=8)
def stars(M, z, box_, n, seed, r=.07, m='gild'):
    """Gold stars on a ceiling."""
    g = random.Random(seed); x0, y0, x1, y1 = box_
    for _ in range(n): q = r*g.uniform(.5,1); M.poly(m, [((q if k % 2 == 0 else q*.42)*sin(k*pi/5), (q if k % 2 == 0 else q*.42)*cos(k*pi/5)) for k in range(10)], .008, (g.uniform(x0,x1), g.uniform(y0,y1), z), (0,0,g.uniform(0,72)), 0)
def dressed(M, room, **to): was = M._mi; M._mi = lambda m: was(to.get(m, m)); room(M); M._mi = was
@model
def cab_harvester(M):
    dressed(M, models.cab_harvester, armour_b='sail', hull2='white', armour_c='lilac', armour_a='marble', hull='gild', steel='gild'); _swag(M, (-1.2,-1.09,1.42), (1.2,-1.09,1.42), 4, .10); [_swag(M, (s*1.25,-1.08,.70), (s*1.25,.36,.70), 3, .08, (-s,0,0), .8) for s in (-1,1)]
    for s in (-1,1): [rose(M, (s*x,-1.10,z), (0,1,0), r, m) for x, z, r, m in ((.72,.95,.15,'white'),(1.02,.62,.10,'lilac'),(.60,.52,.08,'peach'))]
@model
def cab_behemoth(M):
    dressed(M, models.cab_behemoth, armour_b='marble', hull2='stem', armour_c='sail', armour_a='peach', hull='gild', steel='gild', oxide='sail'); _swag(M, (-2.05,-2.55,1.98), (2.05,-2.55,1.98), 5, .16, s=1.5); [_swag(M, (s*2.15,-2.45,1.98), (s*2.15,.18,1.98), 4, .14, (-s,0,0), 1.4) for s in (-1,1)]
    for s in (-1,1):   # two painted trees beside the door
        T = [(s*1.25,-2.545,z) for z in (.05,.5,1.0)]; M.tube('bark', T, .05, 6, .025); [M.tube('bark', [T[-1], (s*1.25+x*.5,-2.54,1.0+z*.6), (s*1.25+x,-2.54,1.0+z)], .022, 5, .010) for x, z in ((-.36,.34),(.34,.38),(0,.5),(-.2,.5),(.2,.54))]
        for k in range(40): a = k*2.4; r = .47*math.sqrt(k/40); petal(M, 'stem' if k % 4 else 'sail', (s*1.25+r*cos(a)*1.1,-2.53,1.36+r*sin(a)*.9), (cos(a),0,sin(a)+.3), (0,1,0), .15, .09, .2, .1, .3, 3, 2, .008)
@model
def cab_leviathan(M):
    dressed(M, models.cab_leviathan, armour_b='sea', hull2='sea', armour_c='sail', armour_a='white', hull='white', steel='gild', copper='sail', oxide='lilac'); stars(M, 2.265, (-4.0,-3.0,4.0,.2), 46, 5, .12); _swag(M, (-4.1,-3.10,2.06), (4.1,-3.10,2.06), 8, .16, s=1.5)
    M.poly('gild', [(.42*cos(k/16*tau),.42*sin(k/16*tau)) for k in range(16)], .02, (0,-3.115,1.32), (90,0,0), 0); [petal(M, 'gild', (.44*cos(a),-3.10,1.32+.44*sin(a)), (cos(a),0,sin(a)), (0,1,0), .30 if k % 2 else .20, .12, .1, .1, .5, 3, 2, .012) for k, a in enumerate([k/16*tau for k in range(16)])]
@model
def cab_thopter(M): dressed(M, models.cab_thopter, armour='sail', armour2='white', strut='gild', blade='gild', dark='leather', armour_c='lilac', hull='white', hull2='marble', steel='gild', oxide='sail')
@model
def cab_airlifter(M): dressed(M, models.cab_airlifter, armour='sail', armour2='white', strut='gild', blade='gild', dark='leather', armour_c='lilac', hull='white', hull2='marble', steel='gild', oxide='sail')

# "And a river went out of Eden to water the garden" (Genesis 2:10): goods drift along little channels on arches. The slot `belt` is the water, the shader moves it
def _swept(M, m, path, prof):
    """A closed outline, (how far out, how high), drawn along a path of (point, way out)."""
    bm = bmesh.new(); g = [[bm.verts.new((p[0]+o[0]*d, p[1]+o[1]*d, z)) for d, z in prof] for p, o in path]; n = len(prof)
    [bm.faces.new((a[i], b[i], b[(i+1) % n], a[(i+1) % n])) for a, b in zip(g, g[1:]) for i in range(n)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
BANK = [(.72,.06),(.72,.31),(.765,.385),(.90,.385),(.95,.33),(.95,.25),(.90,.21),(.90,.06)]; LINE = [(.765,.380),(.775,.412),(.885,.412),(.895,.380)]
def _leafmark(M, p, d, m='stem'):
    p, d = Vector(p), Vector(d); x = Vector((d.y,-d.x,0)); [petal(M, m, p, d*.75+x*q, (0,0,1), .19, .095, .15, .1, .4, 2, 2, .008) for q in (-.62,.62)]; M.ball('gild', p+Vector((0,0,.012)), .028, seg=6)
def channel(M, line, light):
    M.fine = .7; _water(M, lambda u, v: (-.73+1.46*u, -1+2*v)); M.box('marble', (0,0,-.02), (1.80,2.0,.10), bevel=0)
    for s in (-1,1):
        P = [((0,y), (s,0)) for y in (-1.,1.)]; _swept(M, 'marble', P, BANK); _swept(M, line, P, LINE); _swept(M, line, P, [(.90,-.02),(.90,.07),(.94,.07),(.94,-.02)])
        M.poly('marble', [(-1,.0),(-1,-.5),(-.80,-.5)]+[(-.80*cos(k/10*pi), -.5+.40*sin(k/10*pi)) for k in range(1,10)]+[(.80,-.5),(1,-.5),(1,.0)], .12, (s*.84-.06,0,0), (90,0,90), 0)
        for y in (-.5,.5): _leafmark(M, (s*.83,y-.06,.415), (0,1,0))
        if light: [M.ball(light, (s*.945,y,.14), .050, (.5,1,1), 8) for y in (-.75,-.25,.25,.75)]
def _water(M, at, n=6):
    """The top of a stream, fine enough for its little waves. at(u, v): u from left to right, v downstream."""
    bm = bmesh.new(); g = [[bm.verts.new((*at(i/6, j/n), .2425)) for i in range(7)] for j in range(n+1)]; [bm.faces.new((g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i])) for j in range(n) for i in range(6)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); [f.normal_flip() for f in bm.faces if f.normal.z < 0]; put(M, 'belt', bm)
@model
def belt1(M): channel(M, 'peach', None)
@model
def belt2(M): channel(M, 'sail', 'glow')
@model
def belt3(M): channel(M, 'sea', 'glowblue')
def _bend(M, s):
    """Fed from the side: s=1 enters from the right (+X), leaves to the front (+Y)."""
    M.fine = .6; c = (s*1.,1.); q = pi/2; at = lambda a, r: (c[0]-s*r*sin(a), c[1]-r*cos(a)); n = 12
    ring = lambda r0, r1: [at(k/n*q, r1) for k in range(n+1)]+[at(k/n*q, r0) for k in range(n,-1,-1)]
    turn = lambda pts: pts if s < 0 else pts[::-1]
    _water(M, lambda u, v: at(v*q, .27+1.46*(u if s < 0 else 1-u)), 7); M.poly('marble', turn(ring(.10,1.90)), .10, (0,0,-.02), bevel=0)
    for w in (-1,1): P = [(at(k/n*q, 1.), (-s*sin(k/n*q)*w, -cos(k/n*q)*w)) for k in range(n+1)]; _swept(M, 'marble', P, BANK); _swept(M, 'peach', P, LINE); _swept(M, 'peach', P, [(.90,-.02),(.90,.07),(.94,.07),(.94,-.02)])
    for a in (.40,1.17): _leafmark(M, (*at(a,1.83),.415), (s*-cos(a),sin(a),0))
    M.box('marble', (-s*.62,-.62,-.5), (.34,.34,.52), rot=(0,0,45), taper=(.7,.7), bevel=0); M.box('marble', (s*.80,.80,-.5), (.26,.26,.52), taper=(.8,.8), bevel=0)
@model
def corner_l(M): _bend(M, -1)
@model
def corner_r(M): _bend(M, 1)
# goods. The game colours them, a darker slot stays a darker shade of it
def _boat(M, r=.50):
    """Goods travel on a leaf of a water lily, with a small bow wave before it."""
    bm = bmesh.new(); n = 22; C = bm.verts.new((0,0,-.047)); W = [(.62,-.050),(1.,-.040),(1.06,.004)]; R = []
    for i in range(n+1): a = -pi/2+.16+(tau-.32)*i/n; k = 1+.035*sin(a*7); R.append([bm.verts.new((cos(a)*r*q*k, sin(a)*r*q*k, z)) for q, z in W])
    for a, b in zip(R, R[1:]): bm.faces.new((C, a[0], b[0])); [bm.faces.new((a[j], a[j+1], b[j+1], b[j])) for j in range(2)]
    put(M, 'stem', bm); bm = bmesh.new(); Q = []
    for i in range(15): a = (i/14-.5)*2.5; w = .062*cos(a*1.22)+.004; o = Vector((sin(a), cos(a)*1.06, 0)); Q.append((bm.verts.new(o*(r+.10-w*.4)+Vector((0,0,-.040))), bm.verts.new(o*(r+.10+w)+Vector((0,0,-.046)))))
    for a, b in zip(Q, Q[1:]): bm.faces.new((a[0], b[0], b[1], a[1]))
    [f.normal_flip() for f in bm.faces if f.normal.z < 0]; put(M, 'marble', bm)
@model
def item(M):   # a gift, tied up
    _boat(M)
    M.box('white', (0,0,0), (.60,.60,.38), taper=(.92,.92), bevel=.07); M.box('dark', (0,0,.0), (.13,.625,.392), taper=(.95,.93), bevel=0); M.box('dark', (0,0,.0), (.625,.13,.392), taper=(.93,.95), bevel=0)
    for a in (.5,2.1,3.65,5.2): petal(M, 'dark', (0,0,.38), (cos(a),sin(a),.75), (0,0,1), .24, .17, .3, .5, .3, 3, 2, .02)
@model
def pile(M):   # small and round, "like coriander seed"
    _boat(M)
    M.lathe('dark', (0,0,0), [(.36,0),(.28,.10),(.12,.20),(.01,.22)], 9); [M.ball('white', (r*cos(k*2.4),r*sin(k*2.4),z), .082, seg=6) for k, (r, z) in enumerate([(.33,.05)]*9+[(.235,.135)]*7+[(.12,.215)]*4+[(0,.285)])]
@model
def ingot(M):
    _boat(M)
    for x, y, z in ((0,-.17,0),(0,.17,0),(0,0,.17)): M.box('white', (x,y,z), (.70,.29,.17), taper=(.86,.72), bevel=.04)
    [petal(M, 'dark', (.0,0,.343), (cos(a),sin(a),0), (0,0,1), .13, .07, .1, 0, .3, 2, 2, .008) for a in [k/5*tau for k in range(5)]]
@model
def can(M):   # jars with a stopper
    _boat(M)
    for x, y in ((-.17,-.13),(.17,-.05),(-.03,.20)): M.lathe('white', (x,y,0), [(.07,0),(.085,.02),(.155,.16),(.165,.25),(.125,.36),(.065,.41),(.065,.45),(.09,.48)], 12); M.lathe('dark', (x,y,.47), [(.09,0),(.085,.03),(.04,.055),(.01,.06)], 10); M.lathe('dark', (x,y,.22), [(.160,0),(.172,.02),(.160,.05)], 12)
@model
def scrub(M):   # lavender
    M.fine = 9; rng = random.Random(3); L = []
    for i in range(20):
        a = i*2.39996; r = .10+.34*math.sqrt(rng.random()); h = rng.uniform(.38,.72); q = Vector((cos(a)*.10,sin(a)*.10,-.05)); t = Vector((cos(a)*r*1.5,sin(a)*r*1.5,h)); M.tube('stem', [q, q.lerp(t,.5)+Vector((0,0,.06)), t], .011, 3, .006)
        for k in range(5): z = k/5; e = t+(t-q).normalized()*z*.22; [L.append((e, Vector((cos(b),sin(b),.8)), .085-.05*z, .05-.02*z, b)) for b in [j/3*tau+k for j in range(3)]]
        petal(M, 'stem', q, (cos(a+.7)*.8,sin(a+.7)*.8,1), (0,0,1), rng.uniform(.24,.36), .05, .2, .4, .2, 3, 2, .006)
    leaves(M, 'lilac', L)

# ---- what lies about in the garden
def boulder(M, seed, sx, sy, sz, sub=4, moss=.34, flat=.35):
    """A stone the weather has rounded, in soft steps, with moss where rain stays."""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); o = Vector((seed*7.1,0,0))
    for v in bm.verts:
        d = v.co.copy(); f = 1+.30*noise.noise(d*1.15+o)+.10*noise.noise(d*2.9+o); q = d*f; k = q.z*3.2; q.z = q.z*.55+.45*(math.floor(k)+min(1, max(0, (k-math.floor(k)-.3)/.5)))/3.2; w = 1+.05*sin(q.z*17); v.co = Vector((q.x*sx*w, q.y*sy*w, max(q.z,-flat)*sz))
    bm.normal_update(); top = bm.copy(); top.normal_update(); lim = lambda c, n: n.z+.55*noise.noise(Vector((c.x/sx, c.y/sy, c.z/sz))*2.1+o*2)-(1-moss)
    N = {v: (v.co.copy(), v.normal.copy()) for v in top.verts}
    for v, (c, n) in N.items(): v.co = c+(n+Vector((0,0,.4)))*(.05*min(sx,sz)*min(1, max(-.4, lim(c, n)*4)))
    bmesh.ops.delete(top, geom=[f for f in top.faces if lim(f.calc_center_median(), f.normal) < 0], context='FACES'); top.normal_update(); put(M, 'rock', bm); put(M, 'stem', top)
@model
def rock1(M): boulder(M, 1, 2.4, 1.7, 1.8)
@model
def rock2(M): boulder(M, 2, 1.3, 1.6, 1.0)
@model
def rock3(M): boulder(M, 5, 3.0, 2.3, 4.0, moss=.55)
@model
def stones(M):   # thousands of them: few triangles
    M.fine = 9; rng = random.Random(4); L = []; F = []
    for i in range(6):
        a = i*2.4; r = 0 if i == 0 else .40+.75*rng.random(); k = .30 if i == 0 else .09+.12*rng.random(); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
        for v in bm.verts: q = v.co*(1+.30*noise.noise(v.co*1.1+Vector((i*7.3,0,0)))); v.co = Vector((r*cos(a)+q.x*k*1.3, r*sin(a)+q.y*k, max(q.z,-.3)*k*.72+k*.05))
        put(M, 'rock', bm)
    for i in range(7):   # daisies in between
        a = i*2.4+1.1; r = .35+.5*rng.random(); q = Vector((cos(a)*r, sin(a)*r, 0)); h = rng.uniform(.14,.26); L += [(q, Vector((cos(b),sin(b),.9)), h*1.1, .05, 0) for b in (a, a+2.1, a+4.2)]; F += [(q+Vector((0,0,h)), Vector((cos(b),sin(b),.35)), .085, .05, 0) for b in [j/6*tau for j in range(6)]]
    leaves(M, 'stem', L); leaves(M, 'white', F)
@model
def ribs(M):
    # something large lay down here long ago, and roses have climbed it (Ezekiel 37:3)
    M.fine = 9; rng = random.Random(8); L = []; F = []
    for i in range(9):
        y = -3.4+i*.85; k = sin(pi*(i+1.3)/11)**.7; w, h = 1.35*k, 2.5*k
        for s in (-1,1):
            if (i, s) in ((2,1),(6,-1)): continue
            f = .55 if (i, s) in ((4,1),(7,1)) else 1.; P = [Vector((s*w*sin(t*2.35)*1.05, y+.25*t+.05*sin(i*3+s), -.35+h*(1-cos(t*2.35))*.60)) for t in [f*j/11 for j in range(12)]]; limb(M, 'tooth', P, .13*k+.03, .035, 7, .12, i)
            if (i+s) % 3 == 0: continue
            n = rng.randint(6, 10); V = [P[j]+Vector((cos(j*1.5), sin(j*1.5), 0))*(.16*k+.03) for j in range(1, n)]; M.tube('stem', V, .018, 4)
            for j, q in enumerate(V): L += [(q, Vector((rng.gauss(0,1), rng.gauss(0,1), .3)), .20, .13, 0) for _ in range(3)]; j % 3 == 1 and F.append(q)
    leaves(M, 'stem', L); leaves(M, 'sail', [(q, Vector((cos(b),sin(b),.45*c)), .17, .13, 0) for q in F for c in (1,2.6) for b in [j/5*tau+c for j in range(5)]])
@model
def veins(M):   # crystals in bunches like flowers, on mossy stones. The game gives `white` the colour of the ore
    rng = random.Random(12); M.fine = 9
    for i in range(12):
        a = i*2.39996; r = 6.0*math.sqrt((i+.35)/12); c = Vector((r*cos(a), r*sin(a), 0)); big = rng.uniform(.85, 1.25); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
        for v in bm.verts: q = v.co*(1+.5*noise.noise(v.co*1.5+Vector((i*5.,0,0)))); v.co = c+Vector((q.x*.85*big, q.y*.75*big, max(q.z,-.5)*.24*big))
        bm.normal_update(); put(M, 'stem' if i % 4 else 'rock', bm)
        for k in range(rng.randint(5, 8)):
            b = k*2.4; t = 0 if k == 0 else rng.uniform(.35,.75); d = Vector((cos(b)*t, sin(b)*t, 1)).normalized(); l = big*(1.0 if k == 0 else rng.uniform(.45,.80)); w = l*rng.uniform(.15,.20); M.lathe('white', c+Vector((cos(b),sin(b),0))*t*.45*big, [(w*.72,-.1),(w,l*.62),(w*.94,l*.70),(.004,l)], 6, rot=toward(d))
@model
def rubble(M):   # what is left where something stood, until it is raised again: a fallen column, and the garden already at work
    rng = random.Random(5); hgt = lambda x, y: .30*max(0, 1-(x*x+y*y)/1.05)**1.3; L = []
    def ground(u, v): r = v*1.03*(1+.10*noise.noise(Vector((cos(u*tau)*1.7, sin(u*tau)*1.7, 3)))); x, y = cos(u*tau)*r, sin(u*tau)*r; return Vector((x, y, hgt(x,y)+.05*noise.noise(Vector((x*3,y*3,1)))*(1-v)-.03))
    shape(M, 'stem', ground, 28, 9)
    def drum(p, d, r, h): M.lathe('marble', p, [(.02,0),(r*.96,0),(r,.025),(r,h-.025),(r*.96,h),(.02,h)], 18, rot=toward(d), lobes=9, depth=.05)
    drum((-.70,-.20,.30), (1,.35,-.04), .20, .52); drum((-.02,.10,.30), (.95,-.30,-.18), .20, .36); drum((-.28,.52,.10), (.15,.1,1), .21, .34); M.lathe('peach', (.56,-.32,.22), [(.17,0),(.19,.10),(.28,.20),(.30,.24),(.30,.30),(.02,.30)], 18, rot=(78,0,-35)); M.lathe('gild', (.56,-.32,.22), [(.175,.02),(.215,.05),(.21,.09),(.18,.09)], 18, rot=(78,0,-35))
    for i in range(15): a = i*2.4; r = rng.uniform(.35,.98); x, y = cos(a)*r, sin(a)*r; w = rng.uniform(.10,.22); M.box(('marble','hull','peach')[i % 3], (x,y,hgt(x,y)-.05), (w, w*rng.uniform(.6,1), rng.uniform(.07,.15)), rot=(rng.uniform(-24,24), rng.uniform(-24,24), rng.uniform(0,180)), bevel=.018)
    for k in range(40): a = rng.uniform(0,tau); r = rng.uniform(.1,1.0); x, y = cos(a)*r, sin(a)*r; L.append((Vector((x,y,hgt(x,y))), Vector((rng.gauss(0,.4),rng.gauss(0,.4),1)), rng.uniform(.14,.30), .06, a))
    leaves(M, 'stem', L); [rose(M, (cos(a)*r, sin(a)*r, hgt(cos(a)*r, sin(a)*r)+z), (cos(a)*.4, sin(a)*.4, 1), .12, m) for a, r, z, m in ((.6,.70,.08,'sail'),(1.5,.85,.07,'white'),(2.6,.72,.10,'lilac'),(3.9,.80,.07,'white'),(5.0,.86,.07,'sail'))]
@model
def shrine(M):   # four young trees grown together over a light: "the trees of the LORD" as a chapel
    rng = random.Random(9); L = []; B = []; M.fine = .9
    for z, r, h, m in ((-.6,2.96,.86,'marble'),(.26,2.60,.24,'hull'),(.50,2.24,.24,'marble')): M.lathe(m, (0,0,z), [(r-.04,0),(r-.04,h-.09),(r,h-.07),(r,h-.02),(r-.03,h),(.02,h)], 48); M.lathe('gild', (0,0,z+h-.105), [(r-.05,0),(r-.012,.008),(r-.012,.026),(r-.05,.034)], 48)
    M.lathe('stem', (0,0,.72), [(1.95,0),(1.92,.035),(1.42,.045),(1.40,0)], 40)
    for k in range(4):
        a = k*tau/4+tau/8; e = Vector((cos(a),sin(a),0)); x = Vector((-e.y,e.x,0)); P = [e*r+x*(.22*sin(z*1.5+k*.3))+Vector((0,0,z)) for r, z in ((1.78,.55),(1.72,1.3),(1.80,2.2),(1.70,3.1),(1.32,4.0),(.74,4.75),(.22,5.25),(-.10,5.55))]; limb(M, 'bark', P, .20, .07, 10, .22, k)
        for b in (-1,0,1): limb(M, 'bark', [e*1.78+Vector((0,0,.95)), e*(1.78+.18*(b == 0))+x*b*.22+Vector((0,0,.78)), e*(1.78+.32*(b == 0))+x*b*.42+Vector((0,0,.70))], .12, .03, 6, .2, k+b)
        for i, z in ((4,.6),(4,-.5),(5,.5),(5,-.6)): limb(M, 'bark', [P[i], P[i]+x*z*.6+e*.25+Vector((0,0,.22)), P[i]+x*z*1.25+e*.38+Vector((0,0,.36))], .065, .02, 6, .1, i); B.append(P[i]+x*z*1.2+e*.35+Vector((0,0,.36)))
        B += [P[i]+e*.1 for i in (4,5,6)]
        for i in range(9): t = i/9; q = P[1].lerp(P[3], t)+(x*cos(t*15)+e*sin(t*15))*.19; petal(M, 'stem', q, x*cos(t*15)+e*sin(t*15)+Vector((0,0,.5)), (0,0,1), .17, .11, .2, .3, .3, 3, 2, .01)
    for q in B:
        for _ in range(62): o = Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,.75))).normalized(); L.append((q+o*rng.uniform(.08,.50), o+Vector((0,0,.2)), rng.uniform(.28,.44), .23, rng.uniform(0,tau)))
    leaves(M, 'leafcrown', L); leaves(M, 'blossom', [(p+d.normalized()*.10, d, l*.8, w, a) for p, d, l, w, a in L[::4]])
    c = Vector((0,0,3.05)); M.tube('gild', [(0,0,5.3),(0,0,3.55)], .016, 6); M.ball('glow', c, .34, seg=18); ring_(M, 'gild', c, (0,1,0), .56, .026, 36, 6); ring_(M, 'gild', c, (1,.3,0), .66, .020, 36, 6)
    for k in range(8): a = k/8*tau; petal(M, 'white' if k % 2 else 'sail', c+Vector((cos(a)*.10, sin(a)*.10, -.36)), (cos(a),sin(a),.62), (0,0,1), .58, .34, .35, -.25, .25, 6, 3, .02)
    M.lathe('marble', (0,0,.74), [(.46,0),(.44,.08),(.20,.18),(.17,.52),(.30,.64),(.66,.74),(.70,.82),(.62,.83),(.50,.74),(.02,.72)], 28); M.lathe('belt', (0,0,1.50), [(.60,0),(.02,.004)], 28); M.lathe('gild', (0,0,1.545), [(.69,-.02),(.715,0),(.70,.025),(.66,.02)], 28); [rose(M, (cos(a)*.32, sin(a)*.32, 1.515), (0,0,1), .12, m) for a, m in ((.4,'white'),(2.4,'sail'),(4.5,'white'))]
    for k in range(8):   # cushions to kneel on, candles between
        a = k/8*tau; q = Vector((cos(a)*1.12, sin(a)*1.12, .74)); (M.box(('sail','lilac')[k//2 % 2], q, (.42,.52,.11), rot=(0,0,math.degrees(a)), bevel=.05) if k % 2 == 0 else [(M.cyl('white', q+Vector((dx,dy,0)), .05, h, seg=10), M.ball('glow', q+Vector((dx,dy,h+.06)), .04, (1,1,1.6), 8)) for dx, dy, h in ((0,0,.30),(.13,.05,.20),(-.06,.13,.16))])
    for k in range(20): a = k/20*tau+.1; r = 2.42 if k % 2 else 2.78; rose(M, (cos(a)*r, sin(a)*r, .53 if k % 2 else .29), (cos(a)*.5,sin(a)*.5,1), .13, ('white','sail','lilac')[k % 3])
@model
def grove(M):   # three young olives in a ring of loose stones, a jar to water them and the straw hive of the bees that make its gift
    M.fine = 99; rng = random.Random(12); gap = lambda a: abs((a-pi/2+pi) % tau-pi) < .52
    M.lathe('stem', (0,0,-.5), [(1.86,.2),(1.84,.50),(1.70,.56),(1.0,.61),(.02,.63)], 40, wild=.10, grain=.9)
    for z, r, n, k, turn in ((.10,1.74,15,1.,.0),(.36,1.71,14,.9,.17),(.58,1.70,12,.72,.05)):   # courses that do not quite meet
        for i in range(n):
            a = i/n*tau+turn; e = Vector((cos(a), sin(a), 0)); w = tau*r/n*.56*rng.uniform(.92,1.08)
            if gap(a) or z > .5 and rng.random() < .22: continue
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); R = Matrix.Rotation(a+pi/2+rng.uniform(-.12,.12), 3, 'Z'); o = Vector((i*3.1, z*9, 0))
            for v in bm.verts: q = v.co.normalized(); q = Vector([math.copysign(abs(c)**.62, c) for c in q])*(1+.12*noise.noise(q*1.3+o)); v.co = e*r+Vector((0,0,z))+R @ Vector((q.x*w, q.y*.23*k, q.z*.15*k))
            put(M, rng.choice(('marble','marble','white')), bm)
    for x, y, h, sd in ((-.78,-.62,3.60,5),(.84,-.50,3.05,8),(-.02,.38,2.55,3)):
        r_ = random.Random(sd); T = []; c = Vector((x,y,0)); lean = Vector((x*.22, y*.22, 0)); m = h*.40
        for k in range(2):   # an old trunk is two that wound round each other
            limb(M, 'bark', [c+lean*(i/8)+Vector((cos(k*pi+i*.62+sd)*.095*(1.25-i/11), sin(k*pi+i*.62+sd)*.095*(1.25-i/11), -.15+i/8*(m+.15))) for i in range(9)], .125, .085, 6, .34, sd+k)
        for k in range(4): a = k*tau/4+sd; limb(M, 'bark', [c+Vector((cos(a)*r, sin(a)*r, z)) for r, z in ((.05,.34),(.20,.14),(.40,.05),(.58,-.06))], .075, .022, 4, .25, k)
        for k in range(4): a = k*tau/4+sd*.7; grow(M, 'bark', r_, c+lean+Vector((0,0,m-.08)), Vector((cos(a)*.95, sin(a)*.95, .85)), h*.17, .060, 2, T, .34, .16, (2,2), .66, 4, 2, .2)
        L = []
        for _ in range(int(140*h)):
            p, d, l = T[int(r_.random()*len(T))]; o = Vector((r_.gauss(0,1), r_.gauss(0,1), r_.gauss(0,.72))).normalized(); q = p+o*r_.uniform(.06,.40); q.z = min(q.z, h-.10); L.append((q, o+d*.4+Vector((0,0,.15)), r_.uniform(.25,.38), .155, r_.random()*tau))
        leaves(M, 'leafcrown', L)
        for _ in range(5): p, d, l = T[int(r_.random()*len(T))]; M.ball('fruit', p+Vector((r_.gauss(0,.16), r_.gauss(0,.16), -.16)), .045, (1,1,1.25), 5)
    j = Vector((-1.02,1.10,.06)); M.lathe('copper', j, [(.17,0),(.20,.03),(.31,.26),(.33,.42),(.27,.60),(.17,.70),(.21,.78),(.155,.78),(.13,.66),(.02,.64)], 22); M.lathe('sea', j, [(.148,.71),(.02,.715)], 14); M.lathe('gild', j, [(.332,.40),(.345,.42),(.335,.45),(.32,.42)], 22)
    for s in (-1,1): M.tube('copper', [j+Vector((s*q, 0, z)) for q, z in ((.19,.73),(.33,.70),(.36,.58),(.29,.50))], .026, 6)
    h = Vector((1.02,1.02,.06)); M.box('marble', h, (.80,.74,.20), rot=(0,0,-38), bevel=.04)
    for i in range(8): t = i/7; r = .33*(1-t**2.4)**.5+.02; M.lathe('wool' if i % 2 else 'gild', h+Vector((0,0,.20+i*.076)), [(max(.01, r-.03),0),(r+.012,.012),(r+.026,.036),(r+.012,.060),(max(.01, r-.03),.080)], 11)
    e = Vector((-.45,1,0)).normalized(); M.ball('gild', h+Vector((0,0,.84)), .045, seg=8); M.cyl('dark', h+e*.27+Vector((0,0,.345)), .068, .085, seg=12, rot=(-90,0,math.degrees(math.atan2(-e.x, e.y))), bevel=0); ring_(M, 'gild', h+e*.352+Vector((0,0,.345)), e, .076, .017, 16, 5)
    for a, d, z in ((.4,.34,.72),(1.9,.40,.58),(3.4,.30,.95),(5.0,.42,.86)): M.ball('gild', h+Vector((cos(a)*d, sin(a)*d, z)), .024, (1.5,1,1), 6)
    M.lathe('marble', (0,1.62,-.10), [(.38,0),(.37,.16),(.02,.18)], 9, wild=.10)   # the step in the gap
@model
def thorn(M):   # "Thorns also and thistles": briars from bank to bank of a stream, which runs along y. The water shows between them
    M.fine = 99; rng = random.Random(31)
    for x, y0, y1, h, r in ((-1,-.90,-.22,.70,.064),(1,-.40,.50,.90,.074),(-1,.30,.92,.74,.060)):
        P = spline([(x*1.09,y0,-.12),(x*.96,y0+(y1-y0)*.10,.44),(x*.42,y0+(y1-y0)*.36,h),(-x*.30,y0+(y1-y0)*.68,h*.94),(-x*.90,y0+(y1-y0)*.93,.52),(-x*1.09,y1,-.12)], 4); M.tube('pit', P, r, 7, r*.5)
        for i in range(1, len(P)-1, 1):
            d = (P[i+1]-P[i-1]).normalized(); a = i*2.4+y0; e = (side(d)*cos(a)+d.cross(side(d))*sin(a)+d*.25).normalized(); bm = bmesh.new(); u = side(e); v = e.cross(u); q = [bm.verts.new(P[i]+(u*cos(k*tau/3)+v*sin(k*tau/3))*.040) for k in range(3)]; t = bm.verts.new(P[i]+e*(.185+.035*(i % 3)))
            for k in range(3): bm.faces.new((q[k], q[(k+1) % 3], t))
            put(M, 'sail', bm, smooth=False)
        leaves(M, 'stem', [(P[i], Vector((rng.gauss(0,1), rng.gauss(0,1), .6)), .25, .12, rng.random()*tau) for i in (3,4,6,7,8,10,11,13,15,16)])
    for x, y, z, s in ((-.88,.02,.80,1.),(.90,-.66,.68,.85)):   # thistles on the banks
        q = Vector((x,y,z)); M.tube('stem', [(x*1.04,y,.0),(x*1.02,y+.03,z*.5),q], .026, 5, .020); M.lathe('stem', q, [(.02,-.03),(.11*s,.02),(.13*s,.10),(.085*s,.16)], 9)
        leaves(M, 'petal', [(q+Vector((0,0,.12)), Vector((cos(a)*w, sin(a)*w, 1)), .29*s, .085, a) for w, n in ((.85,9),(.35,6)) for a in [k/n*tau+w for k in range(n)]]); leaves(M, 'stem', [(Vector((x*1.03,y,.12+.16*k)), Vector((cos(k*2.2), sin(k*2.2), .5)), .26-.03*k, .08, 0) for k in range(4)])
@model
def rack(M):   # a cupboard with two arches: oil and wine in jars, bread, fruit, scrolls, folded linen
    M.fine = .5; rng = random.Random(11)
    for x in (-.88,0,.88): M.box('leather', (x,0,0), (.075,.86,2.13 if x else 1.72), bevel=.012); M.box('gild', (x,-.435,.06), (.03,.012,1.60), bevel=0)
    for z in (.10,.66,1.20): M.box('leather', (0,0,z), (1.80,.88,.045), bevel=.01); M.box('gild', (0,-.443,z+.008), (1.76,.012,.028), bevel=0)
    for s in (-1,1): M.poly('leather', [(-.44,-.02),(-.40,-.02)]+[(-.40*cos(k/12*pi), .40*sin(k/12*pi)*.95) for k in range(1,12)]+[(.40,-.02),(.44,-.02),(.44,.52),(-.44,.52)], .06, (s*.44,-.37,1.62), (90,0,0), 0); [M.poly('gild', [(r*cos(k/12*pi), r*.95*sin(k/12*pi)) for k in range(13)]+[((r-.022)*cos(k/12*pi), (r-.022)*.95*sin(k/12*pi)) for k in range(12,-1,-1)], .012, (s*.44,-.43,1.62), (90,0,0), 0) for r in (.422,)]
    M.box('leather', (0,0,2.13), (1.90,.92,.05), bevel=.015); M.box('gild', (0,-.462,2.14), (1.88,.012,.03), bevel=0); _swag(M, (-.88,-.45,2.12), (.88,-.45,2.12), 2, .11, (0,-1,0), 1.2)
    def jar(x, y, z, r, h, m): M.lathe(m, (x,y,z), [(.02,0),(r*.50,0),(r*.55,.02),(r*.96,h*.36),(r,h*.52),(r*.80,h*.74),(r*.40,h*.86),(r*.40,h*.94),(r*.56,h),(.02,h)], 16); M.lathe('gild', (x,y,z+h*.50), [(r*.98,0),(r*1.03,.012),(r*.99,.03)], 16); [M.tube(m, [(x+s*r*.42,y,z+h*.90),(x+s*r*.92,y,z+h*.88),(x+s*r*.90,y,z+h*.66)], r*.09, 6) for s in (-1,1)]
    def loaf(x, y, z, r): M.ball('peach', (x,y,z+r*.42), r, (1,.85,.52), 14); [M.box('white', (x+k*r*.38,y,z+r*.86), (r*.10,r*.85,r*.05), rot=(0,k*18,24), bevel=0) for k in (-1,0,1)]
    def basket(x, y, z, r, m): M.lathe('copper', (x,y,z), [(.02,0),(r*.72,0),(r*.95,r*.5),(r,r*.62),(r*.90,r*.62),(r*.86,r*.45),(.02,r*.42)], 18, lobes=18, depth=.03); ring_(M, 'gild', (x,y,z+r*.62), (0,0,1), r*.96, r*.055, 20, 5); [M.ball(m, (x+cos(k*2.4)*r*q, y+sin(k*2.4)*r*q, z+r*(.66+.30*(q < .4))), r*.27, seg=10) for k, q in enumerate([.62]*6+[.25]*3)]
    for x, y, h, m in ((-.68,.16,.47,'sail'),(-.40,.20,.44,'white'),(-.16,.14,.48,'sea'),(-.55,-.16,.38,'lilac'),(-.24,-.18,.36,'peach')): jar(x, y, .145, .135, h, m)
    basket(.27,-.04,.145,.22,'fruit'); basket(.66,-.02,.145,.18,'gild')
    for i, (x, y) in enumerate(((-.66,-.18),(-.36,-.16),(-.52,.14),(-.20,.16))): loaf(x, y, .705, .15)
    loaf(-.51, -.04, .84, .15)
    for i in range(9): r = .058; x = .20+.13*(i % 4)+(.065 if 4 <= i < 7 else .13 if i > 6 else 0); z = .705+r+(0 if i < 4 else r*1.75 if i < 7 else r*3.5); M.lathe(('white','peach')[i % 2], (x,-.33,z), [(.01,0),(r,0),(r,.62),(.01,.62)], 10, rot=(-90,0,0)); M.lathe(('sail','sea','lilac')[i % 3], (x,-.12,z), [(r*1.0,0),(r*1.07,.01),(r*1.07,.05),(r*1.0,.06)], 10, rot=(-90,0,0))
    for i, m in enumerate(('sail','white','sea','lilac')): M.box(m, (-.47,-.02,1.245+i*.085), (.60-.03*i,.62-.03*i,.08), bevel=.035)
    jar(.24, .02, 1.245, .15, .56, 'white'); jar(.62, .06, 1.245, .16, .48, 'sail'); basket(.45,-.26,1.245,.12,'fruit')
    M.cur['bm'].transform(Matrix.Rotation(pi, 4, 'Z'))   # it opens to the front

@model
def horns(M):   # what the scapegoat wears: a ram's, one turn outwards, a little too large, tied on with a cord. The middle is the joint of the head, see Crowns
    P = [Vector((sin(a)*(.0965+.004*abs(sin(2*a))), .1262*cos(a), .1215+.0105*cos(a))) for a in (k/48*tau for k in range(49))]; limb(M, 'sail', P, .0055, .0055, 8)
    def way(s, u): a = 1.45 + u*tau*1.04; r = .088 - .036*u - .060*max(0, 1-u/.10)**2; return Vector((s*(.040 + .188*u - .035*u*u), .004 + r*cos(a), .143 + r*sin(a)))   # up from the brow, back, down behind the ear, forward and out
    def fat(u): return (.0360*(1-u)**.62 + .0035)*(1 - .20*min(1, max(0, (.86-u)/.10))*max(0, 1 - abs(u*11 % 1 - .5)*4.4))   # nine rings, the tip is smooth
    def horn(s, m, a, b, n):
        bm = bmesh.new(); R = []
        for i in range(n+1):
            u = a + (b-a)*i/n; d = (way(s, min(u+.01, 1.)) - way(s, max(u-.01, 0.))).normalized(); x = (Vector((1,0,0)) - d*d.x).normalized(); y = d.cross(x); w = fat(u); R.append([bm.verts.new(way(s, u) + (x*cos(k/14*tau)*.86 + y*sin(k/14*tau))*w) for k in range(14)])
        for p, q in zip(R, R[1:]): [bm.faces.new((p[k], p[(k+1)%14], q[(k+1)%14], q[k])) for k in range(14)]
        if b == 1.: bm.faces.new(R[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
    for s in (-1, 1):
        horn(s, 'twig', 0, .66, 80); c = way(s, .10); d = (way(s, .12)-way(s, .08)).normalized(); x = side(d); y = d.cross(x)
        limb(M, 'sail', [c+(x*cos(k/20*tau)*.98+y*sin(k/20*tau))*(fat(.10)+.001) for k in range(21)], .0050, .0050, 6)
    M.part('tips')   # of their own: that is all the wearer sees
    for s in (-1, 1): horn(s, 'wool', .66, .84, 22); horn(s, 'tooth', .84, 1., 12)
# ---------------------------------------------------------------- the tables of stone
SLAB = (.21, .32, .028)
def slab(left, seed):
    """One of two tables: round at the head, a gilt edge, eight lines of writing on either side and on the left one a sapphire. x across, y up from
    its foot, z towards whoever holds it. Gives [(material, mesh)], the stone itself first: closed, with the gilt faces as material 1."""
    W, H, T = SLAB; w = W/2; rng = random.Random(seed); bm = bmesh.new()
    def ring(i, z): return [bm.verts.new((x, y, z)) for x, y in [(-w+i, i), (0, i), (w-i, i)] + [(cos(a)*(w-i), H-w+sin(a)*(w-i)) for a in [k*pi/14 for k in range(15)]]]
    R = [ring(.010, -T/2+.0035), ring(.0085, -T/2), ring(.002, -T/2), ring(0, -T/2+.002), ring(0, T/2-.002), ring(.002, T/2), ring(.0085, T/2), ring(.010, T/2-.0035)]
    for q, (a, b) in enumerate(zip(R, R[1:])):
        for i in range(len(a)): bm.faces.new((a[i], a[(i+1) % len(a)], b[(i+1) % len(a)], b[i])).material_index = int(q != 3)
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); ink = bmesh.new(); gem = bmesh.new()
    for s in (-1, 1):
        for j in range(8):
            y = .030+.0255*j; x = -w+.024; end = w-.024-(.05*rng.random() if j in (0, 4) else 0)
            while x < end-.012:   # words
                l = min(end-x, .014+.030*rng.random()); q = bmesh.ops.create_cube(ink, size=1)['verts']; bmesh.ops.scale(ink, verts=q, vec=(l, .0085, .0016)); bmesh.ops.translate(ink, verts=q, vec=(x+l/2, y, s*(T/2-.0032))); x += l+.0075
        if left: q = bmesh.ops.create_uvsphere(gem, u_segments=14, v_segments=8, radius=.0165)['verts']; bmesh.ops.scale(gem, verts=q, vec=(1, 1.15, .5)); bmesh.ops.translate(gem, verts=q, vec=(0, H-.066, s*(T/2-.002)))
    return [('stone', bm), ('hull2', ink), ('glowblue', gem)]
def tables():
    """Both, side by side like an open book, in one hand's place: their middle at 0."""
    out = []
    for s in (-1, 1):
        X = Matrix.Translation((s*.109, -SLAB[1]/2, 0)) @ Matrix.Rotation(-s*math.radians(11), 4, 'Y')
        for m, bm in slab(s < 0, 3+s): bm.transform(X); out.append((s, m, bm))
    return out
def by_kind(bm, mats=('marble', 'gild', 'white')):
    """A mesh of several materials as one for each."""
    for i, m in enumerate(mats):
        b = bm.copy(); bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index != i], context='FACES'); bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context='VERTS')
        if b.faces: yield m, b
@model
def tablets(M):
    """The same two after a fall: five pieces s0 to s4, each about its own middle, white where they broke."""
    M.fine = .06; M.floor = .7; rng = random.Random(8); n = 0; up = Matrix.Rotation(pi/2, 4, 'X'); T = tables(); CUT = {-1: ((.03, .75, 1), (-.055, -.25, 1)), 1: ((.0, -.55, 1),)}   # height, lean and side of each crack
    for s in (-1, 1):
        rest = [(m, bm) for q, m, bm in T if q == s]; lines = [(Vector((0, h, 0)), Vector((-lean, 1, .12)).normalized()) for h, lean, _ in CUT[s]]; mid = Vector((s*.109, 0, 0))
        for k in range(len(lines)+1):
            sides = [(mid+c, d) for c, d in lines[:k]][-1:], [(mid+c, d) for c, d in lines[k:]][:1]; M.part('s%d' % n); n += 1; got = []   # under the cracks before it, over the next
            for m, bm in rest:
                b = bm.copy()
                if m == 'stone':
                    for planes, keep in zip(sides, (-1, 1)):
                        for c, d in planes:
                            r = bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=c, plane_no=d*-keep, clear_outer=True); es = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
                            f = bmesh.ops.edgeloop_fill(b, edges=es)['faces']
                            for x in f: x.material_index = 2
                            for v in bmesh.ops.poke(b, faces=f)['verts']: v.co += d*rng.uniform(-.008, .008)
                    bmesh.ops.recalc_face_normals(b, faces=b.faces); got += by_kind(b)
                else:   # a word or a stone stays with the piece its middle is on
                    for isle in islands(b):
                        c = sum((v.co for v in isle), Vector())/len(isle)
                        if any((c-p).dot(d) > 0 for p, d in sides[0]) or any((c-p).dot(d) < 0 for p, d in sides[1]): bmesh.ops.delete(b, geom=isle, context='VERTS')
                    if b.faces: got.append((m, b))
            [b.transform(up) for _, b in got]; V = [v.co for _, b in got for v in b.verts]; M.cur['at'] = sum(V, Vector())/len(V); [put(M, m, b, smooth=False) for m, b in got]
def islands(bm):
    seen = set(); out = []
    for v in bm.verts:
        if v in seen: continue
        q = [v]; seen.add(v)
        for x in q: q += [o for e in x.link_edges for o in [e.other_vert(x)] if o not in seen and not seen.add(o)]
        out.append(q)
    return out

# ---- golden tracks and the chariots of fire. `steed` is fire: rig codes 10 and up a tongue as long as code - 10 metres, 2 a sheath of flame, 3 a spoke, see steed.gdshader
def lick(M, at, d, l, w, bend=(0,0,0), m='steed', code=10, seg=5, flat=.55, tw=0.):
    """A tongue of fire from `at` along d, l metres long, that bends as it goes."""
    at, d, bend = Vector(at), Vector(d).normalized(), Vector(bend); x = side(d); x = Quaternion(d, tw) @ x; y = d.cross(x); M.rig(code+l if code == 10 else code, tuple(at)); bm = bmesh.new(); R = []
    for t, k in ((0,.45),(.10,.80),(.26,1.),(.46,.82),(.66,.52),(.85,.22),(1,.01)): c = at+d*l*t+bend*l*(t*t+.10*sin(t*7)); R.append([bm.verts.new(c+(x*cos(a)+y*sin(a)*flat)*w*k) for a in [j*tau/seg for j in range(seg)]])
    for u, v in zip(R, R[1:]):
        for j in range(seg): bm.faces.new((u[j], u[(j+1) % seg], v[(j+1) % seg], v[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm); M.rig()
def blaze(M, P, D, h, sway=.35, rows=4):
    """A curtain of fire that stands on the line P and burns towards D(t), h(t) metres high. The shader cuts its tongues: it hears metres along the line, how far up, how high."""
    bm = bmesh.new(); L = [bm.verts.layers.float.new(k) for k in ('rk','rx','ry','rz')]; G = []; run = 0.
    for i, p in enumerate(P):
        t = i/(len(P)-1); d = Vector(D(t)).normalized(); H = h(t); run += (p-P[i-1]).length if i else 0.; g = []
        for j in range(rows+1): v = j/rows; q = bm.verts.new(p+d*H*v+Vector((0,-1,.35))*H*sway*v*v); [q.__setitem__(l, x) for l, x in zip(L, (5., run, H, v))]; g.append(q)
        G.append(g)
    for a, b in zip(G, G[1:]):
        for j in range(rows): bm.faces.new((a[j], b[j], b[j+1], a[j+1]))
    put(M, 'steed', bm)
def spine(secs, seg=14):
    """A body along a line in the YZ plane. secs: [(y, z, half width, half depth)]. -> f(u, v) over it, v = .25 the crest."""
    P = [Vector((0, q[0], q[1])) for q in secs]; n = len(P); T = [(P[min(i+1, n-1)]-P[max(i-1, 0)]).normalized() for i in range(n)]
    def f(u, v):
        i = min(int(u*(n-1)), n-2); t = u*(n-1)-i; g = lambda j: min(max(j, 0), n-1); H = lambda a, b, c, d: .5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)
        c = H(P[g(i-1)], P[i], P[i+1], P[g(i+2)]); d = T[i].lerp(T[i+1], t).normalized(); w, h = [H(*[secs[g(k)][q] for k in (i-1, i, i+1, i+2)]) for q in (2, 3)]; up = Vector((1,0,0)).cross(d); return c+Vector((cos(v*tau)*w, 0, 0))+up*sin(v*tau)*h
    return f
def hide(M, m, f, u, v, out=0.):
    """A closed skin over f, or a sheath `out` metres off it."""
    bm = bmesh.new(); g = []
    for i in range(u+1):
        c = sum((f(i/u, k/8) for k in range(8)), Vector())/8; g.append([bm.verts.new(p+(p-c).normalized()*out) for p in [f(i/u, j/v) for j in range(v)]])
    for a, b in zip(g, g[1:]):
        for j in range(v): bm.faces.new((a[j], a[(j+1) % v], b[(j+1) % v], b[j]))
    bm.faces.new(g[0][::-1]); bm.faces.new(g[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
BODY = [(-1.03,1.24,.03,.04),(-.98,1.20,.13,.17),(-.84,1.17,.225,.27),(-.62,1.15,.255,.30),(-.32,1.12,.225,.25),(0,1.09,.235,.265),(.30,1.10,.240,.30),(.55,1.16,.235,.34),(.76,1.20,.200,.30),(.90,1.22,.130,.20),(.97,1.23,.03,.05)]
NECK = [(.42,1.24,.12,.22),(.62,1.38,.150,.285),(.82,1.58,.118,.225),(.96,1.78,.092,.175),(1.05,1.94,.080,.145),(1.13,2.04,.060,.09)]
HEAD = [(1.00,2.06,.03,.05),(1.07,2.01,.085,.105),(1.17,1.92,.098,.150),(1.28,1.81,.078,.125),(1.40,1.69,.058,.088),(1.51,1.59,.056,.078),(1.57,1.54,.040,.055),(1.59,1.52,.01,.02)]
@model
def steed(M):
    """A horse of gold in a sheath of fire. It gallops to the front, its legs are a part of their own and hang from the shoulder."""
    M.fine = .5; M.floor = .55; rng = random.Random(12)
    for secs, u, v in ((BODY,20,12),(NECK,10,10),(HEAD,12,10)): hide(M, 'gild', spine(secs), u, v); M.rig(2); hide(M, 'steed', spine(secs), u, v, .030 if secs is not HEAD else .014); M.rig()
    N = spine(NECK); H = spine(HEAD); B = spine(BODY)
    for s in (-1,1):
        lick(M, (s*.052,1.09,2.06), (s*.22,.10,1), .24, .036, (0,-.10,0), 'steed', 3, 5); c = H(.42, .115 if s > 0 else .385); M.ball('holy', c, .026, (.7,1.1,.9), 8); gleam(M, c, .085, 10)
        M.tube('gild', [H(.30, .02 if s > 0 else .48), H(.52, .0 if s > 0 else .5), H(.74, -.02 if s > 0 else .52)], .012, 5); M.ball('white', B(.66, .03 if s > 0 else .47), .055, (.5,1,1), 8)
    for f, u, r in ((H,.36,.016),(H,.75,.014),(B,.80,.030),(B,.53,.028)): M.tube('white', [f(u, k/14)+(f(u, k/14)-sum((f(u, j/8) for j in range(8)), Vector())/8).normalized()*.034 for k in range(15)], r, 5)
    for i in range(13):   # the mane: from between the ears down to the withers, blown back
        t = i/12; p = N(1-.86*t, .25)-Vector((0,0,.05)); lick(M, p+Vector((rng.uniform(-.03,.03),0,0)), (rng.uniform(-.22,.22), -1, .95-.55*t), (.42+.30*sin(t*pi))*rng.uniform(.85,1.12), .085, (0,-.10,.16), tw=rng.uniform(-.4,.4))
    lick(M, (0,1.12,2.05), (0,.25,1), .26, .05, (0,.35,0))
    for i in range(11):   # the tail
        t = i/10; lick(M, (rng.uniform(-.05,.05), -.94, 1.36-.16*t), (rng.uniform(-.24,.24), -1, .62-.75*t), .95-.25*abs(t-.4)+rng.uniform(-.06,.06), .115, (0,-.05,.20-.30*t), tw=rng.uniform(-.5,.5))
    for i in range(9): t = i/8; lick(M, B(.16+.55*t, .25+.09*((i % 3)-1))-Vector((0,0,.05)), (rng.uniform(-.3,.3), -1, .75), .26+.12*rng.random(), .07, (0,-.1,.2))   # along the back
    line = lambda f, a, b, v, n, k=.03: [f(a+(b-a)*i/n, v)-Vector((0,0,k)) for i in range(n+1)]; hump = lambda t: .55+.45*sin(min(1, t*1.15)*pi)   # sheets of fire that rise from it: along the crest, the back and three times down each side
    for x in (-.10,.10): blaze(M, line(N, 1, .05, .25+x*.5, 9), lambda t: (x*2.6, -.75, .75), lambda t: .50+.30*sin(t*pi))
    for v, h, out in ((.25,.62,0.),(.17,.50,.5),(.33,.50,-.5),(.06,.30,.62),(.44,.30,-.62),(-.05,.22,.55),(.55,.22,-.55)): blaze(M, line(B, .80 if abs(v-.25) > .1 else .66, .06, v, 13), lambda t: (out, -.55, .85), lambda t: h*hump(t))
    M.part('leg', (0,0,0)); L = spine([(-.02,.16,.05,.08),(-.02,.02,.105,.17),(0,-.18,.085,.13),(.02,-.38,.056,.082),(.02,-.50,.050,.066),(0,-.56,.040,.052),(-.01,-.76,.030,.038),(-.01,-.88,.040,.050),(.015,-.93,.034,.044)], 8)   # shoulder, knee, fetlock
    hide(M, 'gild', L, 16, 8); M.rig(2); hide(M, 'steed', L, 14, 8, .034); M.rig(); M.lathe('white', (0,.03,-1.05), [(.075,0),(.078,.02),(.048,.13),(.01,.14)], 9, rot=(-6,0,0))
    for v, h in ((.75,.19),(.0,.16),(.5,.16)): blaze(M, line(L, .16, .95, v, 9, 0.), lambda t: ({.0:.9,.5:-.9}.get(v, 0.), -.8, .8), lambda t: h, .25, 3)
    for k in range(3): lick(M, (rng.uniform(-.02,.02), -.03, -.86-.03*k), (rng.uniform(-.2,.2), -1, .30+.25*k), .30-.04*k, .052, (0,0,.3))
@model
def chariot_wheel(M):
    """Turns about its middle. Eight spokes of fire in a rim of gold that burns."""
    M.fine = .5; M.floor = .55; ring_(M, 'gild', (0,0,0), (1,0,0), .505, .042, 28, 7); M.rig(2); ring_(M, 'steed', (0,0,0), (1,0,0), .525, .058, 28, 7); M.rig()
    for s in (-1,1): M.lathe('gild', (0,0,0), [(.105,0),(.115,.05),(.075,.11),(.05,.14),(.01,.15)], 14, rot=(0,s*90,0))
    for i in range(8): a = i*tau/8; o = Vector((0, cos(a), sin(a))); lick(M, o*.06, o, .46, .060, (0,0,0), code=3, seg=6, flat=.8)
def _side(M, s, y0, z0, F):
    """The side of a chariot is a wing: F are its feathers from the front to the back, (length, height, material)."""
    for k, (l, up, m) in enumerate(F): petal(M, m, (s*(.66+.018*(k % 2)), y0-.10*k, z0+.03*k), (s*.10, -1, up), (s,0,.10), l, .34, .10, -.10, .40, 7, 4, .025)
@model
def chariot(M):
    """An open car of gold and white: a rounded breast with a sun on it, sides that are wings, fire from the axle and a train of fire behind."""
    M.fine = .7; M.floor = .45; q = lambda t: Vector((cos(t)*.64, .02+sin(t)*.74, 0)); A = [i/16*pi for i in range(17)]
    M.poly('white', [(-.64,-.62)]+[(q(t).x, q(t).y) for t in A[::-1]]+[(.64,-.62)], .07, (0,0,.60), bevel=.015); M.poly('gild', [(-.68,-.66)]+[(q(t).x*1.06, q(t).y*1.05) for t in A[::-1]]+[(.68,-.66)], .05, (0,0,.56), bevel=.015)
    rim = lambda t: 1.32+.20*sin(t)**2; sheet(M, 'white', lambda u, v: q(u*pi)*(1+.06*sin(v*pi))+Vector((0,0,.66+(rim(u*pi)-.66)*v)), 20, 5, .035); T = [q(t)+Vector((0,0,rim(t))) for t in A]
    B = [Vector((.64,-.44,1.16))]+T+[Vector((-.64,-.44,1.16))]; M.tube('gild', B, .042, 8); [M.tube('gleam', B[i:i+7], .13, 7) for i in (0,6,12)]; M.tube('gild', [q(t)*1.035+Vector((0,0,.70)) for t in A], .035, 7)
    c = q(pi/2)*1.05+Vector((0,.02,1.08)); M.ball('gild', c, .105, (1,.55,1), 14); [petal(M, 'gild', c+Vector((cos(a),0,sin(a)))*.10, (cos(a),.10,sin(a)), (0,1,0), .20 if i % 2 else .28, .085, .1, .1, .2, 4, 2, .015) for i, a in enumerate([k*tau/14 for k in range(14)])]
    for s in (-1,1):
        _side(M, s, .22, .80, ((1.10,.95,'white'),(1.12,.70,'peach'),(1.10,.46,'white'),(1.00,.24,'lilac'),(.86,.02,'white'))); _side(M, s*1.06, .30, .82, ((.62,.90,'gild'),(.60,.52,'gild'),(.54,.16,'gild'))); M.ball('gild', (s*.70,.32,.90), .10, (.6,1,1), 12)
        for k in range(4): a = k*tau/4+.4; lick(M, (s*1.03, 0, .55), (s*.35, cos(a)-.7, sin(a)+.55), .34, .06, (0,-.35,.2))
        lick(M, (s*.60,-.62,.62), (s*.10,-1,.10), 1.25, .13, (0,0,.12), tw=.5)
    M.tube('gild', [(-.93,0,.55),(.93,0,.55)], .055, 8); M.tube('gild', [(0,.60,.60),(0,.95,.60),(0,1.30,.72),(0,1.56,.98),(0,1.60,1.20),(0,1.48,1.30),(0,1.40,1.20)], .050, 8, .026); lick(M, (0,1.42,1.24), (0,.2,1), .34, .07, (0,-.5,0))
    for i in range(5): t = i/4-.5; lick(M, (t*.75,-.60,.56-.05*(i % 2)), (t*.10,-1,-.02), 1.95-.5*abs(t), .15, (0,0,.03+.05*(i % 2)), tw=pi/2)   # as far as the first cart
    M.tube('leather', [(-.285,.80,1.52),(-.28,.735,1.555),(-.275,.66,1.54),(-.27,.62,1.44),(-.24,.61,1.26),(-.13,.60,1.12),(0,.60,1.08),(.13,.60,1.12),(.24,.61,1.26),(.27,.62,1.44),(.275,.66,1.54),(.28,.735,1.555),(.285,.80,1.52)], .017, 6)   # the reins hang over the breast, where whoever drives takes them. From there `rein` goes to the horses
    [M.ball('gild', (s*.28,.735,1.56), .030, (.8,1.1,.7), 8) for s in (-1,1)]
@model
def rein(M):
    """From the breast of the chariot to the bit of a horse. A metre long, the game draws it out to where the horse has its head."""
    M.fine = 9; M.floor = .5; M.tube('leather', [(0, k/10, -.42*(k/10)*(1-k/10)) for k in range(11)], .017, 6)
@model
def cart(M):
    """A shallow boat of white wood, a bench on each side, the load lies between them."""
    M.fine = .7; M.floor = .4; W = lambda t: .80*(1-.55*abs(t)**3.2); Z = lambda t: .74+.46*abs(t)**2.6; L = 1.55
    X = lambda v: (-1 if v < .5 else 1)*abs(cos(v*pi))**.5; H = lambda t, v: Z(t)-(Z(t)-.20)*sin(v*pi)**.55   # full in the belly, so that the benches and the load have room in it
    sheet(M, 'barkwhite', lambda u, v: Vector((W(2*u-1)*X(v), (2*u-1)*L*(1-.06*sin(v*pi)), H(2*u-1,v))), 16, 18, .045)
    B = lambda e, v: Vector((W(1)*(2*v-1), e*(L+.12*sin(v*pi)), Z(1)))
    for e in (-1,1): sheet(M, 'barkwhite', lambda u, v: Vector((W(1)*X(v), e*L*(1-.06*sin(v*pi)), H(1,v))).lerp(B(e, v), u), 4, 18, .04); M.tube('gild', [B(e, k/8)+Vector((0,0,.01)) for k in range(9)], .040, 7)
    for s in (-1,1):
        R = [Vector((s*W(t), t*L, Z(t)+.01)) for t in [i/8-1 for i in range(17)]]; M.tube('gild', R, .040, 7); M.box('barkwhite', (s*.54,0,.60), (.33,1.60,.05), bevel=.012); M.box('sail', (s*.54,0,.645), (.31,1.54,.07), bevel=.025); [M.box('barkwhite', (s*.42,y,.26), (.05,.08,.35), bevel=.01) for y in (-.70,0,.70)]
        for y in (-.62,.62): petal(M, 'gild', (s*.83,y*.35,.52), (0, 1 if y > 0 else -1, .22), (s,0,0), .62, .20, .1, -.1, .4, 5, 2, .02)
        [lick(M, (s*1.0, 0, .44), (s*.3, cos(a)-.8, sin(a)+.4), .26, .05, (0,-.3,.2)) for a in (.3, 2.2, 4.0)]
    M.tube('gild', [(-.88,0,.44),(.88,0,.44)], .045, 8); M.tube('gild', [(0,1.42,.50),(0,1.75,.40),(0,2.32,.42)], .035, 7); ring_(M, 'gild', (0,2.40,.42), (0,0,1), .085, .028, 14, 5); M.tube('gild', [(0,-1.42,.52),(0,-1.62,.44)], .035, 7)
    for t in (-1,1): p = Vector((0, t*(L+.13), Z(1)+.10)); M.lathe('gild', p-Vector((0,0,.10)), [(.03,0),(.05,.05),(.10,.13),(.11,.16),(.02,.15)], 10); lick(M, p+Vector((0,0,.02)), (0,-.2,1), .30, .07, (0,-.3,0))
@model
def cart_load(M):
    """Gifts, tied up, as high as there is freight: the game squeezes the heap from above and puts it onto the floor of the cart."""
    M.fine = .8; M.floor = .5; rng = random.Random(5)
    def gift(x, y, z, a, b, h, m, r, tie): M.box(m, (x,y,z), (a,b,h), rot=(0,0,r), taper=(.94,.94), bevel=.045); M.box(tie, (x,y,z), (a*.16,b*1.03,h*1.03), rot=(0,0,r), bevel=0); M.box(tie, (x,y,z), (a*1.03,b*.16,h*1.03), rot=(0,0,r), bevel=0); [petal(M, tie, (x,y,z+h), (cos(q),sin(q),.8), (0,0,1), .15, .10, .3, .5, .3, 3, 2, .012) for q in (.5,2.1,3.65,5.2)]
    M.box('leather', (0,0,.0), (.66,2.3,.30), bevel=.03)
    for i, (x, y, z, k) in enumerate(((-.04,-.86,.28,.50),(.03,-.28,.28,.56),(-.03,.32,.28,.52),(.04,.88,.28,.46),(.02,-.56,.64,.42),(-.03,.04,.68,.44),(.03,.60,.64,.38),(0,-.24,.98,.32),(.02,.28,1.00,.26))): gift(x, y, z, k*1.15, k, k*.78, ('white','sail','lilac','peach')[i % 4], rng.uniform(-16,16), 'gild' if i % 2 else 'hull2')
    for y, m in ((-1.14,'sea'),(1.14,'white')): M.lathe(m, (0,y,.14), [(.10,0),(.13,.03),(.22,.22),(.23,.34),(.17,.48),(.09,.55),(.09,.60),(.13,.64),(.02,.64)], 14); M.lathe('gild', (0,y,.36), [(.225,0),(.24,.02),(.23,.05)], 14)

RAIL = [(-.030,.0),(-.030,.085),(-.018,.10),(.018,.10),(.030,.085),(.030,.0)]
def rail(M, P, lift=0.): _swept(M, 'gild', P, [(d, z+lift) for d, z in RAIL])
def sleeper(M, p, d, half=.97, w=.17):
    """A block of marble across the way, with a stud of gold at each rail."""
    a = math.degrees(math.atan2(d[1], d[0])); M.box('marble', (*p, -.10), (half*2, w, .165), taper=(.985,.86), rot=(0,0,a), bevel=0)
def sprig(M, p, n, seed):
    """Low leaves that grow between the stones."""
    g = random.Random(seed); bm = bmesh.new()
    for i in range(n):
        a = g.uniform(0, tau); l = g.uniform(.13,.21); q = Vector((p[0]+g.uniform(-.10,.10), p[1]+g.uniform(-.07,.07), .0)); d = Vector((cos(a), sin(a), g.uniform(.35,.7))).normalized(); x = Vector((-sin(a), cos(a), 0)); V = [bm.verts.new(v) for v in (q-x*.012, q+x*.012, q+d*l*.55+x*l*.20, q+d*l-Vector((0,0,l*.18)), q+d*l*.55-x*l*.20)]; bm.faces.new(V)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.006); put(M, 'stem', bm, False)
G = .45   # half of what lies between the rails
def way(M, y0, y1, seed=1, marks=(-.75,-.25,.25,.75)):
    for s in (-1,1): rail(M, [((s*G,y), (1,0)) for y in (y0, y1)])
    for k, y in enumerate(marks): sleeper(M, (0,y), (1,0)); sprig(M, ((-.72,0,.70,-.1)[k % 4], y+.25 if y < .7 else y-.25), 4, seed+k)
@model
def track(M): M.fine = 9; M.floor = .5; way(M, -1, 1)
@model
def track_end(M):   # it opens to the front, behind a lily closes it
    M.fine = 9; M.floor = .5; way(M, -.42, 1, 5, (-.25,.25,.75)); q = Vector((0,-.42,0)); rail(M, [((q.x+cos(a)*G, q.y+sin(a)*G), (cos(a), sin(a))) for a in [pi+k/8*pi for k in range(9)]]); M.lathe('marble', (0,-.42,-.10), [(.30,0),(.30,.16),(.25,.20),(.02,.20)], 14)
    [petal(M, 'white' if k % 2 else 'peach', (cos(a)*.07,-.42+sin(a)*.07,.10), (cos(a)*.75, sin(a)*.75, .85), (0,0,1), .40, .24, .25, .45, .35, 4, 2, .015) for k, a in enumerate([i*tau/6 for i in range(6)])]; M.ball('gild', (0,-.42,.22), .07, (1,1,1.2), 8)
def bow(M, sx, sy, n=9, lift=0., stones=3, seed=0):
    """A quarter round the corner (sx, sy) of the tile."""
    at = lambda a, r: ((sx-sx*cos(a)*r), (sy-sy*sin(a)*r))
    for r in (1-G, 1+G): rail(M, [(at(k/n*pi/2, r), (-sx*cos(k/n*pi/2), -sy*sin(k/n*pi/2))) for k in range(n+1)], lift)
    for k in range(stones): a = (k+.5)/stones*pi/2; p = at(a, 1.03); sleeper(M, p, (-sx*cos(a), -sy*sin(a)), .90, .17); b = a+pi/4/stones; k < stones-1 and sprig(M, at(b, 1.62), 4, seed+k); sprig(M, at(b, .98), 3, seed+9+k)
@model
def track_curve(M): M.fine = 9; M.floor = .5; bow(M, 1, 1, 10)   # from the front to the right
@model
def track_switch(M):   # none to the front
    M.fine = 9; M.floor = .5; [rail(M, [((x,s*G), (0,1)) for x in (-1,1)]) for s in (-1,1)]; [sleeper(M, (x,.0), (0,1)) for x in (-.75,-.25,.25,.75)]; sleeper(M, (0,-.86), (1,0), .60); [bow(M, s, -1, 9, .002*s+.003, 0) for s in (-1,1)]
    M.lathe('gild', (0,.80,-.02), [(.11,0),(.11,.09),(.07,.12),(.01,.13)], 10); [sprig(M, (x,.74), 4, 30+i) for i, x in enumerate((-.5,.5))]; [sprig(M, (s*.82,-.82), 5, 40+s) for s in (-1,1)]
@model
def track_cross(M):   # both go straight on
    M.fine = 9; M.floor = .5; [rail(M, [((x,s*G), (0,1)) for x in (-1,1)]) for s in (-1,1)]; [rail(M, [((s*G,y), (1,0)) for y in (-1,1)], .003) for s in (-1,1)]; [sleeper(M, (s*.75,0), (0,1), .62) for s in (-1,1)]; [sleeper(M, (0,s*.75), (1,0), .62) for s in (-1,1)]
    M.lathe('marble', (0,0,-.10), [(.36,0),(.36,.15),(.32,.17),(.02,.17)], 12); [petal(M, 'gild', (0,0,.08), (cos(a),sin(a),.02), (0,0,1), .28, .12, .1, .0, .3, 3, 2, .01) for a in [k*tau/8 for k in range(8)]]; [sprig(M, (sx*.80,sy*.80), 5, 50+sx+3*sy) for sx in (-1,1) for sy in (-1,1)]
@model
def beacon(M):   # its foot is where it stands, the game sets it beside the rail
    M.fine = .8; M.floor = .5; M.lathe('marble', (0,0,-.30), [(.17,0),(.17,.36),(.13,.40),(.075,.46),(.055,.60),(.045,1.60),(.07,1.66),(.10,1.70),(.02,1.71)], 12); ring_(M, 'gild', (0,0,.17), (0,0,1), .085, .022, 14, 5); ring_(M, 'gild', (0,0,1.02), (0,0,1), .058, .016, 12, 5)
    M.lathe('gild', (0,0,1.38), [(.05,0),(.10,.03),(.19,.12),(.215,.20),(.195,.205),(.16,.13),(.02,.10)], 16); M.ball('wick', (0,0,1.60), .115, (1,1,.8), 10); [lick(M, (cos(a)*.07,sin(a)*.07,1.52), (cos(a)*.10,sin(a)*.10,1), h, .085, (-cos(a)*.10,-sin(a)*.10,0), 'wick') for a, h in ((0,.36),(2.1,.42),(4.2,.34),(1.0,.52))]
@model
def stop(M):
    """Where chariots load and unload: a low open hall on a coral kerb, with an awning towards the track and an arch on either side for the streams."""
    M.fine = 3; M.floor = .35; rng = random.Random(9); frustum(M, 'sail', (0,0), (3.80,3.80), (3.72,3.72), -.60, .20, .05); frustum(M, 'marble', (0,0), (3.55,3.55), (3.50,3.50), .15, .34, .04); H = 3.0
    P = [(sx*x, sy*3.15) for sx in (-1,1) for x in (3.15,1.15) for sy in (-1,1)]+[(s*3.15,y) for s in (-1,1) for y in (1.25,-1.25)]
    [column(M, x, y, .34, H-.34, .20) for x, y in P]
    for s in (-1,1):
        M.box('marble', (0,s*3.15,H), (6.95,.62,.34), bevel=.04); M.box('marble', (s*3.15,0,H), (.62,5.70,.34), bevel=.04); M.box('gild', (0,s*3.15,H+.30), (7.06,.72,.09), bevel=.02); M.box('gild', (s*3.15,0,H+.30), (.72,5.64,.09), bevel=.02)
        arch(M, 'marble', (s*3.36,0,.30), 1.9, 2.25, .52, .20, 90); M.poly('belt', [(-.62,-.90),(.62,-.90),(.62,.90),(-.62,.90)], .05, (s*3.10,0,.33), bevel=0); [M.box('marble', (s*3.12,y,.32), (1.3,.18,.22), bevel=.03) for y in (-.98,.98)]; rose(M, (s*3.66,0,2.62), (s,0,0), .26, 'white')
        _swag(M, (s*3.48,-3.0,H), (s*3.48,-1.2,H), 2, .22, (s,0,0), 2.); _swag(M, (s*3.48,1.2,H), (s*3.48,3.0,H), 2, .22, (s,0,0), 2.)
        [M.lathe('gild', (s*3.15,y,H+.38), [(.12,0),(.20,.04),(.10,.12),(.14,.24),(.05,.44),(.01,.46)], 12) for y in (-3.15,3.15)]
    for k in range(6):   # the awning, in stripes, held out over the track by two poles
        a, b = -2.7+.9*k, -1.8+.9*k; sheet(M, 'sail' if k % 2 == 0 else 'lilac', lambda u, v, a=a, b=b: Vector((a+(b-a)*u, 3.30+1.05*v, H+.30-.62*v-.16*sin(v*pi)*(1-.3*sin((a+(b-a)*u)*1.16)**2))), 4, 6, .03); c = (a+b)/2; M.poly('sail' if k % 2 == 0 else 'lilac', [(-.45,0),(.45,0),(.38,-.16),(.20,-.27),(0,-.31),(-.20,-.27),(-.38,-.16)][::-1], .03, (c,4.37,H-.32), (90,0,0), 0)
    M.tube('gild', [(-2.72,4.35,H-.32),(2.72,4.35,H-.32)], .04, 7); [M.tube('gild', [(s*2.70,3.30,1.9),(s*2.70,4.35,H-.32)], .035, 6) for s in (-1,1)]; [M.lathe('barkwhite', (s*2.3,2.55,.34), [(.02,0),(.34,0),(.40,.40),(.36,.50),(.32,.46),(.02,.42)], 14) for s in (-1,1)]
    M.part('goods', (0,-.10,.34))   # its floor. The game lets it rise with the stock
    def jar(x, y, z, r, h, m): M.lathe(m, (x,y,z), [(.02,0),(r*.50,0),(r*.55,.04),(r*.96,h*.36),(r,h*.52),(r*.80,h*.74),(r*.40,h*.86),(r*.40,h*.94),(r*.56,h),(.02,h)], 14); M.lathe('gild', (x,y,z+h*.50), [(r*.98,0),(r*1.04,.03),(r*.99,.06)], 14)
    def basket(x, y, z, r, m): M.lathe('copper', (x,y,z), [(.02,0),(r*.72,0),(r*.95,r*.6),(r,r*.72),(r*.90,r*.72),(.02,r*.62)], 16, lobes=16, depth=.03); [M.ball(m, (x+cos(k*2.4)*r*q, y+sin(k*2.4)*r*q, z+r*(.76+.26*(q < .4))), r*.27, seg=8) for k, q in enumerate([.62]*6+[.25]*3)]
    def chest(x, y, z, a, b, h, m, r): M.box(m, (x,y,z), (a,b,h), rot=(0,0,r), taper=(.95,.95), bevel=.05); M.box('gild', (x,y,z), (a*.14,b*1.02,h*1.02), rot=(0,0,r), bevel=0); M.box('gild', (x,y,z), (a*1.02,b*.14,h*1.02), rot=(0,0,r), bevel=0)
    for i, x in enumerate((-1.45,-.50,.50,1.45)):
        for j, y in enumerate((-1.45,-.50,.45,1.40)):
            k = (i*3+j*5) % 4; [jar, basket, chest, jar][k](*((x, y, 0, .36, .95, ('sea','white','peach','lilac')[(i+j) % 4]) if k in (0,3) else (x, y, 0, .44, ('peach','gild')[i % 2]) if k == 1 else (x, y, 0, .84, .78, .72, ('white','sail','lilac')[(i+j) % 3], rng.uniform(-9,9))))
    for x, y in ((-.95,-.95),(0,0),(.95,.90),(-.90,.95),(.95,-.95),(0,-1.0)): chest(x, y, .86, .80, .74, .60, ('sail','white','peach')[int(x*2+y*3) % 3], rng.uniform(-14,14))
    jar(0,.95,.86,.32,.85,'white'); basket(0,-.45,1.46,.38,'peach')

def jingle(M, k=1.):
    """Exodus 28:34: "A golden bell and a pomegranate, a golden bell and a pomegranate", on one ring. Hangs from 0, k makes it bigger for its picture."""
    q = lambda *a: tuple(x*k for x in a); M.tube('gild', [q(.022*sin(a/24*tau), 0, -.022+.022*cos(a/24*tau)) for a in range(25)], .0042*k, 9)
    for x, z, h, lean in ((-.056,-.062,.060,-20), (0,-.066,.078,0), (.056,-.062,.060,20)):
        M.tube('cloth2', [q(x*.12, 0, -.042), q(x*.7, 0, -.047), q(x, 0, z)], .0035*k, 7); turn = Matrix.Rotation(math.radians(lean), 3, 'Y'); at = lambda *p: tuple(Vector(q(x, 0, z)) + turn @ Vector(p)*h*k)
        M.lathe('gild', q(x, 0, z), [(r*h*k, y*h*k) for r, y in ((.02,-.20),(.20,-.25),(.31,-.60),(.42,-.96),(.47,-1.),(.51,-.97),(.50,-.92),(.41,-.76),(.36,-.50),(.33,-.22),(.24,-.08),(.10,-.02),(.09,.04),(.02,.05))], 26, (0, lean, 0))
        M.tube('gild', [at(0,0,-.2), at(0,0,-.95)], .022*h*k, 6); M.ball('gild', at(0,0,-1.0), .105*h*k, seg=12); [M.box('hollow', at(0, s*.40, -.80), (.030*h*k, .10*h*k, .42*h*k), rot=(s*9, lean, 0), bevel=0) for s in (-1, 1)]
    for s in (-1, 1): M.tube('cloth2', [q(s*.003, 0, -.042), q(s*.026, .004*s, -.075), q(s*.043, 0, -.135)], .0025*k, 6); M.ball('cloth2', q(s*.043, 0, -.148), .0165*k, (1,1,.94), seg=16); M.lathe('cloth2', q(s*.043, 0, -.162), [(.004*k,-.010*k),(.0085*k,-.009*k),(.0055*k,-.002*k),(.007*k,.004*k)], 8)
@model
def bells(M):
    """What somebody finds on the back of their robe, but only once they come off."""
    M.fine = .05; M.floor = .5; jingle(M)

# ---- the day of rest: what the crew plays with, see scripts/client/features/games.gd
def _way(P, n):   # the smooth line through these points, in n steps
    P = [Vector(q) for q in P]; r = []
    for i in range(n+1): t = i/n*(len(P)-1); k = min(int(t), len(P)-2); f = t-k; a, b, c, d = P[max(k-1,0)], P[k], P[k+1], P[min(k+2,len(P)-1)]; r.append(b+(c-a)*.5*f+(a-b*2.5+c*2-d*.5)*f*f+(b*1.5-a*.5-c*1.5+d*.5)*f**3)
    return r
def _frond(M, bm, p, d, l, rng, n=11, sag=.42):
    """A palm leaf: a rib that falls over at its end, and long leaflets on both sides of it that hang."""
    d = d.normalized(); x = side(d); K = [p+d*l*t-Vector((0,0,1))*l*sag*t*t for t in [i/n for i in range(n+1)]]
    for i in range(n):
        t = (i+.5)/n; u = (K[i+1]-K[i]).normalized(); w = l*.34*(sin(pi*min(1., .16+t*.86))**.8+.05)
        for s in (-1, 1): e = (x*s+u*.55+Vector((0,0,-.30-.25*rng.random()))).normalized(); a, b = K[i], K[i+1]; tip = a.lerp(b, .5)+e*w*(.9+.2*rng.random()); q = [bm.verts.new(v) for v in (a, b+(b-a)*.25, tip)]; bm.faces.new(q if s > 0 else q[::-1])
@model
def gate(M):
    # two living palms 16 m apart bent towards each other, a garland of pomegranate and lily between them. One goes through along y. The light on it is a part of its own: only the next one of a race has it
    M.fine = 99; M.floor = .5; rng = random.Random(9); T = {}
    for s in (-1, 1):
        P = _way([(s*8.0,0,-.7),(s*8.35,.05,2.2),(s*7.75,0,5.2),(s*5.7,0,8.4),(s*2.9,0,10.5)], 13); T[s] = P; limb(M, 'barkwhite', P, .52, .27, 8, .10, s*3.)
        for i in range(1, 13): u = (P[i+1]-P[i-1]).normalized(); r = .53-.021*i; ring_(M, 'leather', P[i], u, r, .055, 6, 3)   # where its leaves used to be
        for a in range(4): e = a*tau/4+.5; o = Vector((cos(e), sin(e), 0)); limb(M, 'barkwhite', [Vector((s*8.0,0,.45))+o*.30, Vector((s*8.0,0,.02))+o*.75, Vector((s*8.0,0,-.40))+o*1.15], .20, .07, 5)
        c = P[-1]; u = (c-P[-2]).normalized(); bm = bmesh.new()
        for i in range(12): a = i*tau/12+.2*s; o = Vector((cos(a), sin(a), 0)); up = .30 if i % 2 else 1.0; _frond(M, bm, c+o*.15, o+Vector((0,0,up)), (3.7 if i % 2 else 3.2)*rng.uniform(.92,1.08), rng, 10, .55 if i % 2 else .50)
        put(M, 'frond', bm, smooth=False); [M.ball('fruit', c+Vector((cos(k*1.3)*.34, sin(k*1.3)*.34, -.30-.10*(k % 3))), .19, seg=6) for k in range(4)]
        for i, w in ((3,.62),(8,.50)):   # gilt knots with the ends of their ribbon
            u = (P[i+1]-P[i-1]).normalized(); [ring_(M, 'gild', P[i]+u*k, u, w-.02*abs(k)*4, .075, 9, 4) for k in (-.13,.13)]; f = Vector((0,1,0)); [M.ball('gild', P[i]+f*y*w, .15, seg=5) for y in (-1,1)]
            for y in (-1,1): [petal(M, 'sail', P[i]+f*y*(w+.04), Vector((s*-.25*k,y*.15,-1)), f*y, 1.5, .34, .1, .15, .1, 3, 1, .03) for k in (-1,1)]
    G = _way([T[-1][8],(-3.9,0,7.55),(-1.9,0,6.95),(0,0,7.25),(1.9,0,6.95),(3.9,0,7.55),T[1][8]], 28); M.tube('stem', G, .085, 4)
    for k in range(1, 28):
        if k % 2: [petal(M, 'stem', G[k], ((-1)**(k//2)*.5,.55*y,-.55), (0,y,.3), .74, .36, .2, .3, .3, 2, 1, .02) for y in (-1,1)]
        if k % 6 == 3: M.ball('fruit', G[k]-Vector((0,0,.42)), .30, seg=7); M.lathe('fruit', G[k]-Vector((0,0,.86)), [(.17,0),(.09,.18)], 5)
        elif k % 6 == 0 or k in (2, 26):
            for y in (-1,1): c = G[k]+Vector((0,.16*y,-.02)); [petal(M, 'petalwhite', c, Vector((cos(q),.75*y,sin(q))), (0,-y,0), .54, .32, .2, .4, .3, 2, 1, .02) for q in [j/5*tau+k for j in range(5)]]; M.ball('gild', c+Vector((0,.14*y,0)), .09, seg=4)
    M.part('light')
    for s in (-1, 1): L = [q+(Vector((0,0,5.0))-q).normalized()*(.80-.022*i) for i, q in enumerate(T[s][1:13])]; M.tube('glow', L, .18, 4)   # broad and red: gold is lost in the light of that day
    for k in (0,6,12,16,22,28): M.ball('glow', G[k]+Vector((0,0,-.30 if 0 < k < 28 else 0)), .26, seg=6) if k not in (12,16) else M.ball('glow', G[k]-Vector((0,0,.34)), .20, seg=6)
@model
def pennon(M):
    # a reed with one long cloth. 64 of them stand round a ring, and the cloth goes with the wind like the sock over the airfield
    M.fine = 99; M.floor = .7; M.tube('barkwhite', [(0,0,-.7),(.012,0,.6),(-.006,0,1.7),(0,0,2.55)], .042, 7, .026); [M.lathe('leather', (0,0,z), [(.040,-.02),(.052,0),(.040,.02)], 7) for z in (.55,1.25,1.95)]; M.ball('gild', (0,0,2.62), .075, seg=8); M.lathe('gild', (0,0,2.50), [(.036,0),(.058,.03),(.030,.07)], 8)
    M.part('cloth', (0,0,2.5)); f = lambda u, v: Vector((.02+2.15*u, .035*sin(u*7), 2.48-.62*v*(1-.62*u)-.10*u)); hem = lambda a, b: (lambda u, v: f(u, a+(b-a)*v))
    sheet(M, 'white', hem(0,.74), 10, 2, .012); sheet(M, 'sail', hem(.74,1.), 10, 1, .016)
@model
def wreath(M):
    # olive with small gilt fruit, open at the brow. It lies on the hair as the horns do, about the joint of the head, see Crowns
    M.fine = .05; M.floor = .6; rng = random.Random(12); q = lambda a, o=0.: Vector((sin(a)*(.1050+o), (.1330+o)*cos(a), .1400+.0260*cos(a)))   # a from the brow round to the back. Higher in front, clear of the eyes
    for s in (-1, 1):
        A = lambda i, n: s*(.23+(pi-.23)*(1-i/n)); limb(M, 'twig', [q(A(i,30)) for i in range(31)], .0044, .0022, 6); n = 17
        for i in range(n):
            a = A(i+.4, n); p = q(a, .002); t = (q(a-s*.06)-q(a+s*.06)).normalized(); o = Vector((p.x, p.y, 0)).normalized(); up = Vector((0,0,1))
            for k in (-1, 1):   # two rows
                d = (t*.74+up*k*(.50+.12*rng.random())+o*(.46+.18*rng.random())).normalized(); x = d.cross(o).normalized(); l = .056+.010*rng.random(); w = .0135; bm = bmesh.new()
                for e in (1, -1):   # both sides by hand: solidify leaves half of such slivers inside out
                    R = []
                    for j in range(5): u = j/4; c = p+d*l*u+o*(.18*l*sin(u*pi*.6)+.0006*e); h = w*sin(min(1., .10+u*.97)*pi)**.75*(1-.25*u); R.append([bm.verts.new(v) for v in (c-x*h+o*h*.35, c, c+x*h+o*h*.35)])
                    for g, h in zip(R, R[1:]): [bm.faces.new((g[j], g[j+1], h[j+1], h[j])[::e]) for j in (0,1)]
                bm.normal_update(); put(M, 'laurel' if rng.random() < .65 else 'laurel2', bm)
            if i % 3 == 1: M.ball('gild', p+o*.016+up*(.010 if i % 2 else -.009), .0105, seg=9)
BELLY = 11   # pairs of ribs
@model
def belly(M):
    """The belly of a serpent, seen from inside by whoever it swallowed (Jonah 1:17): a round room of ribs, a soft bench round a shallow pool, the throat shut ahead,
    and a lamp from a rib. The floor in the middle is at 0, places to sit at 1.35 m, see features/jonah.gd."""
    M.floor = .42; M.fine = .34; H, L, W, U = 1.36, 2.70, 2.30, 1.72; K = lambda y: max(0., 1-(y/L)**2)**.46; ys = [-2.02+4.04*i/(BELLY-1) for i in range(BELLY)]; step = ys[1]-ys[0]; lay = random.Random(7)
    def floor(x, y): r = math.hypot(x, y*.94)+.05*noise.noise(Vector((x*1.3, y*1.3, 4))); u = min(1, max(0, (r-1.02)/.26)); return .40*u*u*(3-2*u)
    def at(y, a, off=0.):   # a: from the bottom round to the top, off: metres inwards
        k = K(y); p = (y-ys[0])/step; out = .075*abs(sin(p*pi))**.8*(1 if 0 < p < BELLY-1 else 0)+.05*noise.noise(Vector((y*1.6, cos(a)*2.1, sin(a)*2.1+9))); x = sin(a)*(W*k+out-off); z = H-cos(a)*(U*k+out-off); f = floor(x, y)+.028*noise.noise(Vector((x*2.4, y*2.4, 1)))+off*.6; d = z-f
        return Vector((x, y, f+(d+math.sqrt(d*d+.02))*.5))
    def skin_(m, f, u, v):   # faces look inwards
        bm = bmesh.new(); g = [[bm.verts.new(f(i/u, j/v)) for j in range(v+1)] for i in range(u+1)]; [bm.faces.new((g[i][j], g[i][j+1], g[i+1][j+1], g[i+1][j])) for i in range(u) for j in range(v)]
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); mid = Vector((0,0,H)); sum((x.calc_center_median()-mid).dot(x.normal)*x.calc_area() for x in bm.faces) > 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, m, bm)
    skin_('gut', lambda u, v: at(L*.997*sin((u-.5)*pi), v*tau), 88, 84)
    for i, y in enumerate(ys):   # ribs: thick and rosy where they grow out of the flesh, pale and thin where they meet overhead
        for s in (-1, 1):
            way = lambda t: at(y-.10*sin(t*pi)+.06*t, s*(1.02+(pi-1.02)*t), .055+.015*sin(t*pi)); r = .5+.5*K(y); M.tube('tooth', [way(.10+.90*q/26) for q in range(27)], .080*r, 9, .050*r)
            out_ = lambda a, d: Vector((s*sin(a), 0, -cos(a)))*d   # their ends lie in the flesh, or they look sawn off
            M.tube('gutrose', [way(.02+.17*q/9)+out_(1.02+(pi-1.02)*(.02+.17*q/9), .30*(1-q/3)**2 if q < 3 else 0) for q in range(10)], .150*r, 10, .070*r)
    M.tube('gutrose', [at(y, pi, .05)+Vector((0,0,.02)) for y in [-2.25+4.5*q/40 for q in range(41)]], .115, 10)   # where they meet
    for i in range(BELLY-1):   # soft folds between them
        for s in (-1, 1):
            y = ys[i]+step*.5; a0 = 1.10+.10*lay.random(); n = 1.15+.75*lay.random(); M.tube('gutrose', [at(y+.035*sin(q*.9+i), s*(a0+n*q/16), .012)+Vector((s*sin(a0+n*q/16), 0, -cos(a0+n*q/16)))*(.16*(1-q/3)**2 if q < 3 else .05*max(0, q-13)/3) for q in range(17)], .070*(.4+.6*K(y)), 8, .012)
    for s in (-1, 1):   # and two along the bench, on which they sit
        for q, (r, w) in enumerate(((1.20, .085), (1.52, .10))):
            P = [Vector((s*sin(a)*r*(1+.03*sin(a*7+q)), -cos(a)*r*1.10, 0)) for a in [.10+(pi-.20)*k/40 for k in range(41)]]; M.tube('gutrose', [Vector((c.x, c.y, at(c.y, 0).z*0+floor(c.x, c.y)+w*.02-(.16*(1-min(k, 40-k)/3)**2 if min(k, 40-k) < 3 else 0))) for k, c in enumerate(P)], w, 9)
    bm = bmesh.new(); O = bm.verts.new((0,0,.075)); R = [[bm.verts.new((cos(a)*r*(1+.05*sin(a*3+1)), sin(a)*r*(1+.05*sin(a*3+1)), .075)) for a in [k/40*tau for k in range(40)]] for r in (.4, .8, 1.12)]   # what collects there
    for k in range(40): bm.faces.new((O, R[0][k], R[0][(k+1)%40])); [bm.faces.new((A[k], B[k], B[(k+1)%40], A[(k+1)%40])) for A, B in zip(R, R[1:])]
    put(M, 'water', bm)
    for e, s_, r0 in ((2.13, 1, .80), (-2.22, -1, .62)):   # the throat ahead, four folds shut like a bud, and a smaller way out behind
        c = Vector((0, e, H+.02)); ring_(M, 'gutrose', c+Vector((0,.05*s_,0)), (0,1,0), r0*1.02, .13*r0+.03, 40, 10)
        for q in range(4):
            def fold(u, v, q=q):
                w = 2*v-1; rr = r0*(1-u)**.9; a = q*pi/2+pi/4+w*(pi/4+.05)+.75*u*u; b = (1-w*w)**.55*(.10+.30*sin(pi*min(1, .12+.80*u))); return c+Vector((sin(a)*rr, -s_*(b+.20*u), cos(a)*rr))
            bm = bmesh.new(); g = [[bm.verts.new(fold(i/14, j/12)) for j in range(13)] for i in range(15)]; [bm.faces.new((g[i][j], g[i][j+1], g[i+1][j+1], g[i+1][j])) for i in range(14) for j in range(12)]
            bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4); bm.normal_update(); sum(x.normal.y*x.calc_area() for x in bm.faces)*s_ > 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, 'gut' if q % 2 else 'gutrose', bm)
    y = ys[5]; top = at(y, pi, .10); M.part('lamp', top); P = Vector((top.x, top.y, 2.12))   # hangs from the fifth rib, and swings
    M.tube('leather', [top+Vector((0,0,.03)), top.lerp(P, .5), P+Vector((0,0,.17))], .013, 6); ring_(M, 'gild', top+Vector((0,0,-.02)), (0,1,0), .055, .012, 16, 6); M.ball('glow', P, .070, seg=16); M.lathe('gild', P, [(.012,.19),(.030,.17),(.060,.13),(.092,.085),(.098,.070),(.088,.072),(.055,.112),(.012,.13)], 20)
    for k in range(7): a = k/7*tau; petal(M, 'white' if k % 2 else 'sail', P+Vector((cos(a)*.080, sin(a)*.080, .075)), (cos(a)*.75, sin(a)*.75, -.62), (cos(a), sin(a), .8), .15, .095, .2, .35, .3, 5, 3, .004)
# ---------------------------------------------------------------- the beasts of the field
# Calm toys, carved in one soft skin for every piece that moves. Pieces: see case 32 of clockwork() in surf.gdshaderinc. BUILD there and in native/src/herd.rs
# has the same legs. A neck always points UP_, so that the shader finds the head at its end. `low` is where the belly is: so far one sinks when it lies down.
UP_ = Vector((0,.5,.866))
class Beast:
    def __init__(s, M, hip, long, wide, low): M.fine = 9; M.floor = .74; M.grime = .25; s.M, s.hip, s.long, s.wide, s.low, s.fun = M, hip, long, wide, low, {}; s.trunk()
    def rig(s, code, at): s.M.rig(code+s.low, at)
    def trunk(s): s.rig(30, (0,0,s.hip))
    def neck(s, at, l): s.rig(35, (l,*at)); s.j = Vector((0,*at))+UP_*l; return s.j
    def head(s, at, l): s.rig(39, (l,*at)); return s.neck_end(at, l)
    def neck_end(s, at, l): return Vector((0,*at))+UP_*l
    def carve(s, m, fun, lo, hi, h, tris): import sculpt; sculpt.carve(s.M, m, fun, lo, hi, h, int(tris*getattr(s.M, 'less', 1)))
    def legs(s, m, r, foot, mfoot, thigh, hind=1.25, tris=300, codes=(31,32,33,34)):
        """r: radius at the knee and above the foot. foot: half wide, half long, high. thigh: a flat egg that lies in the flank, so that no hip shows a joint."""
        import sculpt as S; H = s.hip
        for code in codes:
            sx, sy = (-1 if code % 2 else 1), (1 if code < 33 else -1); x, y = sx*s.wide, sy*s.long*(len(codes) > 2); s.rig(code, (x, y, H)); q = hind if sy < 0 else 1.; fw, fl, fh = foot; b = -.035*H*sy; tx, ty, tz = [v*q for v in thigh]; top = H-tz*.30
            f = lambda P: S.smin(S.ball(P, (x*.86,y,top), (tx,ty,tz)), S.curve(P, [(x*.93,y,top-tz*.35),(x,y+b,H*.46),(x,y,fh*.9)], [min(tx, ty)*.72,r[0],r[1]]), r[0]*1.6)
            s.carve(m, f, (x-tx*1.3-.02,y-ty*1.1-.02,fh*.35), (x+tx*1.3+.02,y+ty*1.1+.02,top+tz+.02), max(r[1]*.42, .0032), tris)
            g = lambda P: S.smax(S.ball(P, (x,y+fl*.22,fh*.35), (fw,fl,fh)), -P[2], .004); s.carve(mfoot, g, (x-fw-.01,y-fl-.01,-.01), (x+fw+.01,y+fl*1.4+.01,fh*1.5+.01), max(fw*.16, .0025), 110)
        s.trunk()
def on_skin(fun, o, d):
    """Where a ray from o along d meets the skin `fun`, and which way the skin looks there."""
    import numpy as np; at = lambda p: float(fun([np.array([[[c]]], dtype=np.float32) for c in p])[0,0,0]); p, d = Vector(o), Vector(d).normalized()
    for _ in range(200):
        k = at(p)
        if k < .0004: break
        p += d*k*.8
    e = .002; return p, Vector([at(p+Vector(a)*e)-at(p-Vector(a)*e) for a in ((1,0,0),(0,1,0),(0,0,1))]).normalized()
def spot(M, m, p, n, r, h=.004, long=1., way=None):
    """A flat round patch on the skin."""
    x = (Vector(way)-n*n.dot(Vector(way))).normalized() if way else side(n); y = n.cross(x); bm = bmesh.new(); R = [[bm.verts.new(p+(x*cos(a)*long+y*sin(a))*r*k+n*z) for a in [q/10*tau for q in range(10)]] for k, z in ((1,-h*1.5),(.93,h*.5),(.6,h))]; c = bm.verts.new(p+n*h*1.1)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%10], b[(k+1)%10], b[k])) for k in range(10)]
    [bm.faces.new((R[2][k], R[2][(k+1)%10], c)) for k in range(10)]; put(M, m, bm)
def eyes_(M, fun, y, z, r, wide=1., x=.6):
    """Plain, dark and kind: two buttons with a point of light. y, z: where on the side of the head. x: how far they look forward."""
    for s in (-1, 1): p, n = on_skin(fun, (s*wide, y+wide*x, z), (-s, -x, 0)); M.ball('pit', p-n*r*.25, r, (1,1,1.12), 14); M.ball('pearl', p+n*r*.62+Vector((0,0,r*.42)), r*.26, seg=8)
def pad_(M, m, root, d, out, l, w, thick, point=0., bend=0., at=.42, n=9, k=8):
    """A soft flat leaf along d, its face to `out`: an ear, a feather, a petal of a mane. point: 0 round at the end, 1 to a tip. at: where it is widest. bend: how far the end leans to `out`."""
    d = Vector(d).normalized(); out = Vector(out); out = (out-d*out.dot(d)).normalized(); x = d.cross(out); bm = bmesh.new(); R = []; root = Vector(root)
    for i in range(1, n):
        u = i/n; u = u*u*(3-2*u)*.5+u*.5; g = math.sqrt(max(0, 1-(1-u/at)**2))*.8+.2 if u < at else (1-point)*math.sqrt(max(0, 1-((u-at)/(1-at))**2))+point*(1-((u-at)/(1-at))**1.5); c = root+d*l*u+out*bend*l*u*u
        R.append([bm.verts.new(c+x*cos(a)*w*.5*g+out*sin(a)*thick*.5*(g*.7+.3)) for a in [q/k*tau for q in range(k)]])
    a0, a1 = bm.verts.new(root), bm.verts.new(root+d*l+out*bend*l)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[q], a[(q+1)%k], b[(q+1)%k], b[q])) for q in range(k)]
    for q in range(k): bm.faces.new((a0, R[0][(q+1)%k], R[0][q])); bm.faces.new((R[-1][q], R[-1][(q+1)%k], a1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def hose(M, m, a, b, r0, r1, n=13, k=18):
    """A neck in even rings: it bends far, and a skin of loose triangles shows every one of them."""
    a, b = Vector(a), Vector(b); d = (b-a).normalized(); x = side(d); y = d.cross(x); bm = bmesh.new(); R = []
    for i in range(n): u = i/(n-1); r = r1+(r0-r1)*(1-u)**1.35; R.append([bm.verts.new(a.lerp(b, u)+(x*cos(q/k*tau)+y*sin(q/k*tau))*r) for q in range(k)])
    for p, q in zip(R, R[1:]): [bm.faces.new((p[i], p[(i+1)%k], q[(i+1)%k], q[i])) for i in range(k)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def ear(M, m, inner, root, d, l, w, out, point=.6, bend=.10):
    """An ear whose hollow looks to `out`."""
    dd = Vector(d).normalized(); o = Vector(out); o = (o-dd*o.dot(dd)).normalized(); pad_(M, m, root, d, out, l, w, w*.30, point, bend); pad_(M, inner, Vector(root)+dd*l*.10+o*w*.085, d, out, l*.78, w*.66, w*.17, point, bend*.9)
@model
def beast_lamb(M):
    """A cloud of curls on four thin legs."""
    import sculpt as S; B = Beast(M, .27, .17, .09, .20); g = random.Random(4); C = []
    for k in range(46): z = 1-2*(k+.5)/46; a = k*2.39996; q = math.sqrt(1-z*z); C.append((q*cos(a)*.132, q*sin(a)*.222, .388+z*.122, .056+.010*g.random()))
    def cloud(P):
        d = S.ball(P, (0,0,.385), (.125,.215,.115))
        for x, y, z, r in C: d = S.smin(d, S.ball(P, (x,y,z), (r,r,r)), .006)
        return d
    B.carve('band', cloud, (-.23,-.34,.17), (.23,.34,.60), .0075, 3600); at = (.20,.44); j = B.neck(at, .10); K = [(j+Vector(v), r) for v, r in (((0,-.055,-.045),.085),((.045,-.03,-.03),.055),((-.045,-.03,-.03),.055),((0,.01,-.085),.055))]
    B.carve('band', lambda P: [d := S.ball(P, K[0][0], (.085,)*3)] and [d := S.smin(d, S.ball(P, c, (r,)*3), .014) for c, r in K[1:]][-1], (-.12,.08,.33), (.12,.36,.62), .008, 420)
    B.head(at, .10); c = j+Vector((0,.045,.015)); face = lambda P: S.smin(S.ball(P, c, (.058,.070,.062)), S.ball(P, c+Vector((0,.060,-.030)), (.036,.046,.034)), .035); B.carve('fawn', face, (-.09,c.y-.10,c.z-.10), (.09,c.y+.14,c.z+.09), .0055, 620)
    H = [(0,-.018,.052,.046),(.036,-.022,.036,.036),(-.036,-.022,.036,.036),(0,.018,.060,.030),(.022,-.055,.040,.036),(-.022,-.055,.040,.036)]; B.carve('band', lambda P: [d := S.ball(P, c+Vector(H[0][:3]), (H[0][3],)*3)] and [d := S.smin(d, S.ball(P, c+Vector(q[:3]), (q[3],)*3), .010) for q in H[1:]][-1], (-.09,c.y-.11,c.z-.02), (.09,c.y+.07,c.z+.12), .006, 420)
    for s in (-1, 1): ear(M, 'fawn', 'sail', c+Vector((s*.045,-.020,.026)), (s*1,-.10,-.42), .100, .050, (0,1,-.1), .3); M.ball('leather', c+Vector((s*.012,.103,-.022)), .0055, seg=8)
    eyes_(M, face, c.y+.030, c.z+.012, .0112); B.rig(36, (0,-.215,.43)); B.carve('band', lambda P: S.smin(S.ball(P, (0,-.245,.41), (.038,.040,.045)), S.ball(P, (0,-.262,.37), (.030,.030,.036)), .012), (-.05,-.31,.31), (.05,-.19,.47), .006, 180)
    B.legs('fawn', (.0185,.0165), (.024,.030,.036), 'leather', (.040,.050,.060), 1.1)
@model
def beast_hart(M):
    """Long in the leg, and on its head two boughs of an olive in winter."""
    import sculpt as S; B = Beast(M, .72, .36, .12, .64); body = lambda P: S.smin(S.smin(S.ball(P, (0,.24,.865), (.150,.235,.205)), S.ball(P, (0,-.27,.870), (.150,.230,.190)), .10), S.rod(P, (0,.22,.870), (0,-.26,.880), .172, .170), .12)
    B.carve('fawn', body, (-.24,-.60,.58), (.24,.58,1.16), .013, 1100); under = lambda P: S.smax(body(P)-.005, P[2]-.728-.45*(P[1]-.02)**2, .01); B.carve('band', under, (-.24,-.44,.60), (.24,.52,.90), .012, 420)
    g = random.Random(9)
    for s in (-1, 1):
        for k in range(11): y = .27-.60*(k/10)+g.uniform(-.02,.02); z = (.985 if k % 2 else .915)+g.uniform(-.012,.012); p, n = on_skin(body, (s*.6, y, z+.18), (-s, 0, -.35)); spot(M, 'band', p, n, .021+.008*g.random(), .004, 1.25, (0,1,0))
    at = (.345,.955); l = .27; j = B.neck(at, l); a = Vector((0,.310,.905)); B.carve('fawn', lambda P: S.rod(P, a, j+Vector((0,-.01,.0)), .112, .066), (-.16,.12,.74), (.16,.62,1.30), .010, 460); B.carve('band', lambda P: S.smax(S.rod(P, a, j, .117, .072), .385+.60*(P[2]-.95)-P[1], .01), (-.16,.30,.74), (.16,.66,1.26), .010, 200)
    B.head(at, l); c = j+Vector((0,.045,.030)); face = lambda P: S.smin(S.ball(P, c, (.070,.095,.072)), S.rod(P, c+Vector((0,.05,-.012)), c+Vector((0,.165,-.052)), .050, .036), .05); B.carve('fawn', face, (-.10,c.y-.13,c.z-.13), (.10,c.y+.23,c.z+.10), .0075, 540)
    muzzle = lambda P: S.smax(face(P)-.003, c.y+.135-P[1], .004); B.carve('band', muzzle, (-.08,c.y+.11,c.z-.12), (.08,c.y+.23,c.z+.04), .006, 120); M.ball('leather', c+Vector((0,.200,-.036)), .017, (1.2,.8,.75), 12); eyes_(M, face, c.y+.045, c.z+.018, .0155)
    for s in (-1, 1):
        ear(M, 'fawn', 'sail', c+Vector((s*.050,-.045,.040)), (s*1,-.25,.30), .155, .070, (0,1,.1), .7); r = c+Vector((s*.030,-.015,.060)); W = lambda *q: [r+Vector((s*x,y,z)) for x, y, z in q]; g = random.Random(5)
        limb(M, 'gild', spline(W((0,0,-.02),(.045,-.045,.085),(.120,-.070,.170),(.165,-.035,.265),(.150,.010,.350)), 3), .0165, .007, 7, .10, 1)
        for P in (((.040,-.040,.075),(.055,.030,.115),(.050,.085,.175)), ((.118,-.069,.168),(.180,-.105,.205),(.235,-.105,.270)), ((.160,-.048,.240),(.215,-.020,.290),(.245,-.005,.350)), ((.085,-.060,.130),(.075,-.120,.185),(.080,-.140,.240))): limb(M, 'gild', spline(W(*P), 3), .0110, .0048, 6, .10, 2)
    B.rig(36, (0,-.475,.945)); B.carve('band', lambda P: S.curve(P, [(0,-.47,.95),(0,-.520,.90),(0,-.530,.83)], [.026,.034,.016]), (-.05,-.59,.78), (.05,-.42,1.0), .007, 160); B.legs('fawn', (.0265,.0205), (.028,.038,.055), 'leather', (.070,.105,.150), 1.25, 270)
@model
def beast_fox(M):
    """Half of it is tail."""
    import sculpt as S; B = Beast(M, .22, .17, .06, .195); body = lambda P: S.smin(S.smin(S.ball(P, (0,.125,.285), (.072,.115,.082)), S.ball(P, (0,-.125,.290), (.072,.110,.080)), .05), S.rod(P, (0,.12,.29), (0,-.12,.298), .066), .05); B.carve('russet', body, (-.11,-.27,.17), (.11,.28,.41), .0075, 900)
    B.carve('band', lambda P: S.smax(body(P)-.004, S.smax(S.smax(.100-P[1], P[2]-.330, .008), np_abs(P[0])-.012-.22*(P[2]-.200), .008), .008), (-.10,.06,.18), (.10,.27,.39), .0055, 260); at = (.175,.325); l = .085; j = B.neck(at, l); B.carve('russet', lambda P: S.rod(P, (0,.13,.295), j, .068, .050), (-.09,.04,.21), (.09,.30,.47), .0075, 260); B.carve('band', lambda P: S.smax(S.rod(P, (0,.135,.285), j+Vector((0,.004,-.01)), .071, .052), S.smax(.172+.40*(P[2]-.30)-P[1], np_abs(P[0])-.030-.16*(P[2]-.28), .008), .006), (-.09,.12,.19), (.09,.31,.46), .0060, 200)
    B.head(at, l); c = j+Vector((0,.030,.020)); face = lambda P: S.smin(S.smin(S.ball(P, c, (.072,.068,.058)), S.rod(P, c+Vector((0,.03,-.014)), c+Vector((0,.128,-.032)), .040, .013), .045), S.ball(P, (0,c.y+.005,c.z-.018), (.092,.045,.034)), .03); B.carve('russet', face, (-.12,c.y-.09,c.z-.08), (.12,c.y+.17,c.z+.08), .0055, 760)
    B.carve('band', lambda P: S.smax(face(P)-.0028, P[2]-(c.z-.014)-.24*(np_abs(P[0]))+.10*(P[1]-c.y), .003), (-.12,c.y-.05,c.z-.08), (.12,c.y+.16,c.z+.03), .0050, 360); M.ball('pit', c+Vector((0,.142,-.030)), .0125, (1.1,.9,.9), 12); eyes_(M, face, c.y+.045, c.z+.012, .0120, x=1.1)
    for s in (-1, 1): ear(M, 'russet', 'band', c+Vector((s*.043,-.010,.034)), (s*.30,-.08,1), .110, .070, (s*.15,1,0), .95, .04)
    B.rig(36, (0,-.215,.315)); K = [(0,-.20,.315),(0,-.28,.300),(0,-.38,.285),(0,-.48,.305),(0,-.57,.350),(0,-.625,.392)]; brush = lambda P: S.curve(P, spline([Vector(k) for k in K], 3), [.026+.052*sin(min(1, q/9.5)*pi/2)**1.5*(1 if q < 10 else 1-.80*((q-10)/5)**1.6) for q in range(16)])
    B.carve('russet', lambda P: S.smax(brush(P), -.515-P[1]+.010*np_sin(P[0]*150+P[2]*90), .003), (-.10,-.54,.18), (.10,-.16,.42), .0075, 560); B.carve('band', lambda P: S.smax(brush(P)+.001, P[1]+.500-.010*np_sin(P[0]*150+P[2]*90), .003), (-.10,-.68,.22), (.10,-.48,.46), .0070, 340); B.legs('russet', (.0185,.0150), (.0200,.029,.024), 'dusk', (.032,.045,.062), 1.3, 260)
    for code, sx, sy in ((31,-1,1),(32,1,1),(33,-1,-1),(34,1,-1)): x, y = sx*.06, sy*.17; B.rig(code, (x,y,.22)); B.carve('dusk', lambda P: S.curve(P, [(x,y-.0077*sy,.095),(x,y,.018)], [.0205,.0180]), (x-.03,y-.04,.004), (x+.03,y+.04,.13), .005, 110)
@model
def beast_hare(M):
    """Ears with something soft at the other end."""
    import sculpt as S; B = Beast(M, .13, .10, .05, .055); body = lambda P: S.smin(S.ball(P, (0,-.065,.150), (.082,.108,.092)), S.ball(P, (0,.070,.130), (.060,.080,.066)), .06)
    B.carve('wool', lambda P: S.smin(body(P), S.ball([np_abs(P[0]), P[1], P[2]], (.060,-.080,.108), (.034,.068,.060)), .018), (-.12,-.20,.03), (.12,.17,.27), .0060, 1100)
    at = (.105,.160); l = .055; j = B.neck(at, l); B.carve('wool', lambda P: S.rod(P, (0,.075,.140), j, .052, .040), (-.07,.0,.07), (.07,.20,.27), .0055, 200); B.head(at, l); c = j+Vector((0,.018,.014)); face = lambda P: S.smin(S.ball(P, c, (.045,.056,.046)), S.ball(P, c+Vector((0,.042,-.012)), (.030,.030,.027)), .02); B.carve('wool', face, (-.07,c.y-.07,c.z-.06), (.07,c.y+.09,c.z+.06), .0042, 560)
    for s in (-1, 1): M.ball('band', c+Vector((s*.012,.062,-.020)), .0150, seg=12)
    M.ball('sail', c+Vector((0,.075,-.008)), .0065, (1.3,.8,.8), 10); eyes_(M, face, c.y+.018, c.z+.010, .0115, x=.35)
    for s in (-1, 1): ear(M, 'wool', 'sail', c+Vector((s*.017,-.014,.032)), (s*.17,-.20 if s < 0 else -.32,1), .205, .050, (s*.35,1,0), .45, -.06)
    B.rig(36, (0,-.165,.165)); B.carve('band', lambda P: S.smin(S.ball(P, (0,-.180,.172), (.032,.030,.032)), S.ball(P, (0,-.190,.190), (.022,.022,.024)), .01), (-.05,-.23,.12), (.05,-.13,.23), .005, 200); B.legs('wool', (.0145,.0125), (.0165,.028,.0165), 'band', (.024,.030,.040), 1., 150)
    for code, x in ((33,-.05),(34,.05)): B.rig(code, (x,-.10,.13)); B.carve('wool', lambda P: S.smax(S.ball(P, (x*1.15,-.085,.013), (.0200,.058,.0165)), -P[2], .003), (x*1.15-.03,-.16,-.005), (x*1.15+.03,-.01,.04), .0045, 160)
def bird(M, B, m, quill, at, L, deep):
    """Folded wings: a smooth shoulder over three rows of round feathers. The shader spreads them."""
    import sculpt as S
    for code, s in ((37,-1),(38,1)):
        x, y, z = at; B.rig(code, (s*x,y,z)); o = Vector((s,.10,.22))
        for n, l0, w, up, q in ((5, 1., .26, .000, quill), (4, .74, .26, .012, m), (4, .48, .28, .022, quill)):
            for k in range(n): u = k/(n-1); pad_(M, q, (s*(x+L*(up-.012*u)), y-.02*L-.10*L*u, z+deep*(.42-.80*u)), (-s*.10,-1,-.20-.10*u), o, L*l0*(1-.30*u), L*w, L*.030, .25, 0, .60, 7, 6)
        B.carve(m, lambda P: S.ball(P, (s*(x+L*.012),y-L*.10,z-deep*.02), (L*.085,L*.24,deep*.62)), (s*x-L*.14,y-L*.40,z-deep*.8), (s*x+L*.16,y+L*.22,z+deep*.8), L*.034, 170)
@model
def beast_dove(M):
    """Round before and a fan behind."""
    import sculpt as S; B = Beast(M, .07, .04, .03, .045); body = lambda P: S.smin(S.ball(P, (0,.022,.105), (.052,.070,.057)), S.rod(P, (0,-.01,.108), (0,-.085,.112), .040, .018), .04); B.carve('band', body, (-.08,-.13,.03), (.08,.12,.19), .0042, 900)
    at = (.055,.135); l = .040; j = B.neck(at, l); B.carve('band', lambda P: S.rod(P, (0,.038,.115), j, .042, .026), (-.06,-.02,.05), (.06,.12,.22), .0040, 260); B.head(at, l); c = j+Vector((0,.010,.012)); face = lambda P: S.ball(P, c, (.029,.034,.029)); B.carve('band', face, (-.05,c.y-.05,c.z-.05), (.05,c.y+.05,c.z+.05), .0034, 340); M.lathe('sail', c+Vector((0,.028,-.004)), [(.0085,0),(.0075,.008),(.0035,.019),(.0006,.024)], 10, rot=(-98,0,0)); eyes_(M, face, c.y+.012, c.z+.005, .0062, x=.3)
    bird(M, B, 'band', 'pearl', (.040,.050,.116), .140, .056); B.rig(36, (0,-.080,.113))
    for n, l, m, q in ((9,.125,'band',.0),(7,.088,'pearl',.006)):
        for k in range(n): a = (k/(n-1)-.5)*2.1; pad_(M, m, (sin(a)*.012,-.080,.112+q+.0007*k), (sin(a)*.95,-cos(a)*.80,.46+.10*cos(a)), (0,.45,1), l*(1-.10*abs(a)), .042, .005, .10, .06, .68, 7, 6)
    B.legs('sail', (.0060,.0052), (.0135,.0200,.0075), 'sail', (.012,.016,.022), 1., 110, (31,32))
@model
def beast_raven(M):
    """The colour of the last of the evening, never black."""
    import sculpt as S; B = Beast(M, .10, .05, .04, .075); body = lambda P: S.smin(S.ball(P, (0,.030,.160), (.066,.095,.074)), S.rod(P, (0,-.03,.160), (0,-.135,.140), .050, .022), .05); B.carve('dusk', body, (-.10,-.19,.05), (.10,.16,.27), .0055, 900)
    at = (.075,.205); l = .070; j = B.neck(at, l); B.carve('dusk', lambda P: S.smin(S.rod(P, (0,.045,.175), j, .058, .040), S.ball(P, j+Vector((0,.018,-.045)), (.030,.030,.036)), .02), (-.08,-.03,.08), (.08,.19,.33), .0052, 320); B.head(at, l); c = j+Vector((0,.018,.014)); face = lambda P: S.ball(P, c, (.042,.052,.041)); B.carve('dusk', face, (-.06,c.y-.07,c.z-.06), (.06,c.y+.07,c.z+.06), .0045, 380)
    beak = lambda P: S.smin(S.curve(P, [c+Vector((0,.035,-.002)),c+Vector((0,.070,-.003)),c+Vector((0,.098,-.013))], [.0165,.0125,.0040]), S.rod(P, c+Vector((0,.035,-.012)), c+Vector((0,.082,-.015)), .0105, .005), .004); B.carve('dark', beak, (-.04,c.y+.01,c.z-.05), (.04,c.y+.14,c.z+.04), .0036, 260); eyes_(M, face, c.y+.020, c.z+.008, .0085, x=.35)
    bird(M, B, 'dusk', 'dark', (.050,.070,.172), .245, .076); B.rig(36, (0,-.125,.145))
    for k in range(7): a = (k/6-.5)*1.0; pad_(M, 'dark' if k % 2 else 'dusk', (sin(a)*.014,-.115,.148+.0015*k), (sin(a),-cos(a),-.12-.55*abs(a)), (sin(a)*1.1,-.1,1), .170*(1-.22*abs(a)), .050, .011, .2, -.05, .66, 7, 6)
    B.legs('dark', (.0085,.0075), (.0180,.0290,.0100), 'dark', (.020,.026,.034), 1., 130, (31,32))
@model
def beast_ass(M):
    """Patient, and it has carried a cross on its back for longer than anybody knows."""
    import sculpt as S; B = Beast(M, .62, .36, .13, .53); body = lambda P: S.smin(S.smin(S.ball(P, (0,.24,.780), (.175,.240,.215)), S.ball(P, (0,-.26,.790), (.180,.240,.205)), .10), S.rod(P, (0,.22,.755), (0,-.26,.765), .185, .190), .12); B.carve('ash', body, (-.26,-.62,.48), (.26,.58,1.08), .014, 1500)
    cross = lambda P: np_min(np_abs(P[0]) - .020, S.smax(np_abs(P[1]-.200-.10*np_abs(P[0])) - .024, .800-P[2], .01)); B.carve('band', lambda P: S.smax(S.smax(body(P)-.0045, cross(P), .003), .77-P[2], .01), (-.24,-.54,.76), (.24,.44,1.06), .0095, 700)
    at = (.350,.880); l = .24; j = B.neck(at, l); hose(M, 'ash', (0,.235,.745), j+UP_*.03, .150, .080); up = Vector((0,-.866,.5))
    crest_ = lambda P: S.smax(S.rod(P, Vector((0,.285,.900))+up*.045, j+up*.075+UP_*.05, .062, .050), np_abs(P[0])-.017-.004*np_sin(P[2]*120+P[1]*60), .008); B.carve('dusk', crest_, (-.05,.10,.86), (.05,.54,1.24), .0085, 420)
    B.head(at, l); c = j+Vector((0,.050,.025)); face = lambda P: S.smin(S.ball(P, c, (.085,.110,.088)), S.rod(P, c+Vector((0,.06,-.025)), c+Vector((0,.215,-.090)), .066, .058), .05); B.carve('ash', face, (-.13,c.y-.14,c.z-.19), (.13,c.y+.30,c.z+.12), .0095, 680); B.carve('band', lambda P: S.smax(face(P)-.004, .185-(P[1]-c.y)*.92+(P[2]-c.z)*.38, .004), (-.10,c.y+.11,c.z-.19), (.10,c.y+.31,c.z+.03), .0075, 260)
    for s in (-1, 1): p, n = on_skin(face, (s*.030,c.y+.6,c.z-.075), (0,-1,0)); M.ball('leather', p, .0085, (.8,.6,1.3), 8); ear(M, 'ash', 'sail', c+Vector((s*.045,-.040,.058)), (s*.32,-.10,1), .260, .088, (s*.45,1,0), .6, .05)
    eyes_(M, face, c.y+.050, c.z+.022, .0175); B.rig(36, (0,-.485,.850)); B.carve('ash', lambda P: S.curve(P, [(0,-.47,.86),(0,-.535,.80),(0,-.555,.62)], [.026,.022,.015]), (-.05,-.60,.56), (.05,-.42,.92), .008, 150); B.carve('dusk', lambda P: S.curve(P, [(0,-.555,.64),(0,-.560,.56),(0,-.555,.46)], [.020,.040,.010]), (-.06,-.62,.42), (.06,-.50,.68), .008, 170); B.legs('ash', (.0355,.0290), (.038,.048,.062), 'dusk', (.075,.110,.140), 1.25, 400)
def moved(M, at, turn, make, big=1., less=1.):
    """What `make` builds, somewhere else: turned by so many degrees and put on `at`. It stands still there, whatever moves in it elsewhere. less: the share of its triangles that a beast keeps."""
    had = M.fine if hasattr(M, 'fine') else None, M.floor, M.grime; k = len(M.cur['bm'].verts); M.rig = lambda *_: M; M._rig = None; M.less = less; make(M); del M.rig, M.less; M._rig = None; bm = M.cur['bm']; bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Scale(big, 4), verts=bm.verts[k:]); M.fine, M.floor, M.grime = had
def merchant(M, robe, over, cloth_, sits=False):
    """Somebody who has come a long way and has all day: a robe like a bell, a coat open in front, a cloth wound round the head, and no more face than a pilgrim has."""
    import sculpt as S; low = .40 if sits else 0.; Z = lambda z: z-low; O = lambda x, y, z: (x, y, Z(z))
    rows = [(.0,.40,.46),(.16,.40,.46),(.40,.30,.34),(.62,.215,.19),(.86,.20,.145),(1.02,.17,.115),(1.10,.075,.07)] if sits else [(.02,.30,.27),(.35,.255,.225),(.80,.205,.17),(1.10,.185,.135),(1.33,.205,.13),(1.43,.15,.10),(1.50,.07,.065)]
    pleats = lambda P: .010*np_sin(9*np_atan2(P[0], P[1]))*S.step(1.0-low, .3, P[2]); body = lambda P: S.smax(S.smin(S.tube(P, rows), S.ball(P, (0,.20,.16), (.38,.28,.15)), .10) if sits else S.tube(P, rows)-pleats(P), P[2]-Z(1.50), .01)
    L = [((.20,.0,1.37),(.33,.13,1.13),(.20,.40,1.14)), ((-.20,.0,1.37),(-.30,.05,1.10),(-.17,.27,1.02))] if not sits else [((.20,.0,1.37),(.33,.10,1.10),(.27,.36,.98)), ((-.20,.0,1.37),(-.32,.10,1.10),(-.25,.36,.98))]
    arms = lambda P: S.smin(*[S.smin(S.rod(P, O(*a), O(*b), .072, .080), S.rod(P, O(*b), O(*c), .080, .098), .03) for a, b, c in L], .02)
    S.carve(M, robe, lambda P: S.smax(body(P), -P[2], .01), (-.50,-.52,-.02), (.50,.56,1.56), .017, 950)
    front = lambda P: .085+.10*np_clip(1.35-low-P[2], 0, 1)-np_abs(P[0]); coat = lambda P: S.smin(S.smax(S.smax(body(P)-.022, np_min(front(P), P[1]), .012), (.10 if sits else .22)-P[2], .012), arms(P), .05)
    S.carve(M, over, coat, (-.52,-.54,.0), (.52,.58,1.56), .017, 1250)
    for a, b, c in L: d = (Vector(c)-Vector(b)).normalized(); M.ball('skin', Vector(O(*c))+d*.055, .052, (.85,1.25,.62), 12)
    c = Vector(O(0,.015,1.615)); face = lambda P: S.smin(S.ball(P, c, (.098,.108,.128)), S.rod(P, O(0,0,1.42), c, .056, .056), .03); S.carve(M, 'skin', face, tuple(c-Vector((.15,.15,.24))), tuple(c+Vector((.15,.15,.16))), .011, 320)
    S.carve(M, 'fawn' if not sits else 'white', lambda P: S.smax(S.smin(S.ball(P, c+Vector((0,.030,-.080)), (.082,.088,.075)), S.ball(P, c+Vector((0,.062,-.125)), (.052,.048,.070)), .04), P[2]-c.z+.040+.25*np_abs(P[0]), .01), tuple(c-Vector((.12,.10,.31))), tuple(c+Vector((.12,.17,.02))), .010, 200)
    for s in (-1, 1): M.ball('pit', c+Vector((s*.040,.100,.012)), .017, (1.1,.6,.95), 8)
    for k in range(3): r = .118-.010*k; M.tube(cloth_, [c+Vector((cos(a)*r, sin(a)*r*1.06-.012, .070+.040*k+.020*sin(a+k*2.1))) for a in [q/12*tau for q in range(13)]], .036, 6)
    M.ball(cloth_, c+Vector((0,-.012,.110)), .100, (1,1.05,.75), 14); M.ball('gild', c+Vector((0,.118,.112)), .020, seg=8)
    S.carve(M, cloth_, lambda P: S.smax(S.rod(P, c+Vector((0,-.095,.06)), c+Vector((.02,-.17,-.30)), .075, .095), np_abs(P[1]-(c.y-.115+(P[2]-c.z)*.20))-.018, .012), tuple(c-Vector((.17,.32,.42))), tuple(c+Vector((.19,.05,.18))), .014, 140)
def pack_ass(M, a, b):
    """Laden on both sides, with a rug under it and a bell at its neck."""
    beast_ass(M); M.fine = 2; n = 7
    sheet(M, a, lambda u, v: Vector((sin((u-.5)*2.5)*.245, -.30+.52*v, .800+cos((u-.5)*2.5)*.215)), 12, 3, .03)
    for y in (-.31,.23): M.tube('gild', [(sin((u/10-.5)*2.5)*.262, y, .800+cos((u/10-.5)*2.5)*.232) for u in range(11)], .014, 6)
    for s in (-1,1): M.ball(b, (s*.385,-.04,.735), .25, (.72,1.22,1.0), 18); M.box('leather', (s*.385,-.04,.50), (.33,.05,.48), bevel=.02); [M.tube('gild', [(s*.385+cos(q)*.183, y, .735+sin(q)*.252) for q in [k/12*tau for k in range(13)]], .013, 5) for y in (-.17,.09)]
    M.cyl(a, (-.30,-.04,1.09), .115, .60, rot=(0,90,0), seg=16); [M.lathe('gild', (x,-.04,1.09), [(.100,0),(.122,.01),(.122,.05),(.100,.06)], 16, rot=(0,90,0)) for x in (-.24,.18)]
    M.ball('gild', (0,.47,.80), .045, (1,1,1.1), 10)
@model
def merchants(M):
    """A company that came out of a far country (Genesis 37:25): a striped awning, a rug with what they have to show, scales that hang level, bales, jars, two who can wait, and two asses that would rather sit. In front, +Y, there is room for whoever brings something."""
    M.fine = .5; M.floor = .55; M.grime = .4
    # the awning: nine stripes, higher in front, its hem in tongues
    X, Y0, Y1 = 2.35, -2.75, .35; top = lambda u, v: Vector((-X+2*X*u, Y0+(Y1-Y0)*v, 2.02+.62*v-.30*sin(pi*v)*(.55+.45*sin(pi*u))-.10*sin(pi*u)+.10*(abs(2*u-1)**3))); n = 9
    for k in range(n): m = 'house' if k % 2 == 0 else 'quilt'; sheet(M, m, lambda u, v: top((k+u)/n, v), 1, 8, .035); sheet(M, m, lambda u, v: top((k+u)/n, 1)+Vector((0,.05*v+.02,-.30*v*(1-.55*abs(2*u-1)**2))), 5, 2, .025)
    for sx in (0,1): sheet(M, 'house', lambda u, v: top(sx, u)+Vector(((2*sx-1)*.03,0,-.26*v*(.55+.45*abs(cos(u*pi*4))))), 16, 1, .025)
    for sx, sy in ((0,0),(1,0),(0,1),(1,1)):
        p = top(sx, sy); f = Vector((p.x*1.02, p.y, 0)); M.tube('leather', [f-Vector((0,0,.2)), Vector((f.x,f.y,p.z*.5)), p+Vector((0,0,.10))], .050, 9); M.ball('gild', p+Vector((0,0,.20)), .085, (1,1,1.15), 12); M.tube('gild', [p+Vector((0,0,.03)), p+Vector((0,0,.10))], .066, 10)
        e = Vector((f.x+(2*sx-1)*.85, f.y+(2*sy-1)*.55, .02)); M.tube('fawn', [p+Vector((0,0,.05)), e], .016, 5); M.box('leather', e-Vector((0,0,.10)), (.09,.09,.30), rot=(12*(2*sy-1),-14*(2*sx-1),0), bevel=.02)
    sheet(M, 'quilt', lambda u, v: Vector((-X+2*X*u, Y0-.05*sin(u*pi*9)-.10*(1-v), .03+v*(top(u, 0).z-.03))), 20, 3, .03)   # the wall behind them
    # the rug, and what lies on it
    M.box('lilac', (0,-.10,-.10), (3.3,2.9,.135), bevel=.02); M.box('gild', (0,-.10,-.10), (3.06,2.66,.142), bevel=.0); M.box('sail', (0,-.10,-.10), (2.92,2.52,.149), bevel=.0); [M.poly('quilt' if k != 1 else 'sea', [(-.26,0),(0,-.36),(.26,0),(0,.36)], .012, (-.92+.92*k,.62,.047), bevel=0) for k in range(3)]
    for y in (-1.55,1.35): [M.box('gild', (-1.58+.158*k,y+(.07 if y > 0 else -.07),-.02), (.05,.17,.045), bevel=0) for k in range(21)]
    M.box('leather', (0,-.55,.04), (1.55,.62,.36), taper=(.96,.94), bevel=.03); M.box('sea', (0,-.55,.40), (1.66,.72,.05), bevel=.02); [sheet(M, 'sea', lambda u, v: Vector((-.83+1.66*u, -.55+e*(.36+.03*v+.012*sin(u*24)), .44-.20*v*(1-.45*abs(cos(u*pi*5))))), 30, 2, .02) for e in (1,-1)]
    # scales: a post, a beam, two bowls that hang level
    c = Vector((-.28,-.55,.45)); M.lathe('gild', c, [(.15,0),(.15,.025),(.05,.06),(.026,.10),(.026,.66),(.045,.69),(.02,.74),(.001,.78)], 16); M.tube('gild', [c+Vector((x,0,.66+.05*(1-(x/.36)**2))) for x in (-.36,-.24,-.12,0,.12,.24,.36)], .018, 8)
    for s in (-1,1): p = c+Vector((s*.36,0,.66)); [M.tube('gild', [p, p+Vector((cos(q)*.13,sin(q)*.13,-.36))], .007, 4) for q in (.5,2.6,4.7)]; M.lathe('gild', p+Vector((0,0,-.41)), [(.001,0),(.08,.008),(.135,.05),(.145,.055),(.125,.05),(.07,.02),(.001,.015)], 18)
    M.ball('sun', c+Vector((.36,0,.28)), .065, (1,1,.7), 10); [M.ball('gild', c+Vector((-.36+x,y,.275)), .036, seg=8) for x, y in ((-.04,.0),(.04,.03),(.02,-.04))]
    for x, y, m, r in ((.30,-.50,'peach',.10),(.50,-.62,'lilac',.085),(.62,-.42,'quilt',.075)): M.lathe('leather', (x,y,.45), [(r*.8,0),(r*1.05,r*.55),(r*1.15,r*.62),(r*1.0,r*.62)], 14); M.ball(m, (x,y,.45+r*.55), r*.98, (1,1,.8), 14)
    # bales, jars and baskets
    def bale(at, size, m, r, tie='gild'): M.box(m, at, size, rot=(0,0,r), taper=(.95,.95), bevel=min(size)*.16); [M.box(tie, (at[0]+x*size[0]*cos(math.radians(r)),at[1]+x*size[0]*sin(math.radians(r)),at[2]-.004), (.055,size[1]*1.03,size[2]*1.012), rot=(0,0,r), taper=(1,.95), bevel=.01) for x in (-.27,.27)]
    bale((-1.62,-2.05,.0), (1.0,.72,.56), 'lilac', 6); bale((-1.55,-2.02,.55), (.82,.60,.44), 'sail', -9); bale((-1.78,-1.22,.0), (.66,.70,.46), 'quilt', 88, 'house'); bale((1.70,-2.10,.0), (.92,.70,.60), 'sea', -5); bale((1.75,-2.08,.59), (.70,.54,.36), 'peach', 12, 'house')
    jar = lambda at, r, m, b='gild': (M.lathe(m, at, [(r*.42,0),(r*.52,r*.10),(r*.95,r*.85),(r,r*1.25),(r*.80,r*1.80),(r*.40,r*2.10),(r*.38,r*2.30),(r*.55,r*2.42),(r*.50,r*2.46),(r*.30,r*2.40)], 14), M.lathe(b, (at[0],at[1],at[2]+r*1.18), [(r*.985,0),(r*1.03,r*.04),(r*1.03,r*.16),(r*.975,r*.20)], 14))
    jar((1.80,-1.25,0), .27, 'sail'); jar((1.42,-1.45,0), .20, 'white'); jar((2.12,-.72,0), .21, 'sea'); jar((-2.10,-.55,0), .23, 'sea'); jar((-1.95,-.10,0), .16, 'white')
    for x, y, m in ((1.72,.62,'tawny'),(1.32,.92,'peach')): M.lathe('leather', (x,y,0), [(.17,0),(.21,.08),(.24,.25),(.27,.27),(.25,.30),(.21,.27)], 18); M.ball(m, (x,y,.25), .215, (1,1,.55), 16); [M.ball(m, (x+cos(a)*.10,y+sin(a)*.10,.335), .062, seg=10) for a in (.3,1.8,3.0,4.6)]
    lamp_ = top(.5, .96); M.tube('gild', [lamp_-Vector((0,0,.02)), lamp_-Vector((0,0,.34))], .010, 5); M.lathe('gild', lamp_-Vector((0,0,.60)), [(.02,-.04),(.07,0),(.10,.04),(.10,.06),(.02,.06)], 12); M.lathe('gild', lamp_-Vector((0,0,.60)), [(.02,.20),(.10,.20),(.10,.23),(.02,.30)], 12); M.lathe('glow', lamp_-Vector((0,0,.60)), [(.06,.055),(.082,.09),(.082,.17),(.06,.205)], 12); [M.tube('gild', [lamp_+Vector((cos(q)*.090,sin(q)*.090,z)) for z in (-.55,-.39)], .008, 4) for q in [k/6*tau for k in range(6)]]
    # who is there
    moved(M, (.98,.10,.05), 8, lambda M: merchant(M, 'quilt', 'sea', 'white')); moved(M, (.10,-1.30,.16), 0, lambda M: merchant(M, 'peach', 'lilac', 'house', True)); M.box('house', (.10,-1.32,.02), (.84,.76,.16), bevel=.06)
    moved(M, (3.35,-.35,0), -28, lambda M: pack_ass(M, 'house', 'quilt'), 1.12, .55); moved(M, (-3.30,-.95,0), 38, lambda M: pack_ass(M, 'sea', 'sail'), 1.12, .55)
@model
def beast_lion(M):
    """A face in the middle of a sunflower, and the mane behind it as thick as the neck is long."""
    import sculpt as S; B = Beast(M, .46, .38, .14, .40); body = lambda P: S.smin(S.smin(S.ball(P, (0,.26,.625), (.190,.250,.220)), S.ball(P, (0,-.29,.615), (.165,.230,.185)), .12), S.rod(P, (0,.22,.610), (0,-.28,.615), .175, .150), .12); B.carve('tawny', body, (-.26,-.62,.34), (.26,.62,.92), .014, 600)
    at = (.400,.745); l = .17; j = B.neck(at, l); c = j+Vector((0,.065,.030)); N = Vector((0,.985,.17)).normalized()
    a, z = c+Vector((0,-.045,-.015)), Vector((0,.225,.680)); back = (z-a).normalized(); X = Vector((1,0,0)); Y = back.cross(X); B.carve('russet', lambda P: S.rod(P, c+Vector((0,-.03,-.01)), z, .150, .195), (-.24,.00,.42), (.24,.72,1.14), .014, 160)
    def ring(m, u, n, r, l, w, tilt, turn):   # like shingles: every row lies on the one behind it
        for k in range(n): q = (k+turn)/n*tau; e = X*cos(q)+Y*sin(q); t = tilt*tau/360; pad_(M, m, a.lerp(z, u)+e*r, back*cos(t)+e*sin(t), e, l, w, .034, .6, -.10, .45, 5, 5)
    ring('russet', .84, 13, .155, .215, .135, 30, 0); ring('russet', .56, 13, .150, .215, .135, 38, .5); ring('russet', .29, 13, .135, .210, .130, 47, 0)
    B.head(at, l); ring('russet', .10, 13, .115, .200, .120, 62, .5); ring('tawny', -.02, 14, .095, .165, .095, 82, 0)
    face = lambda P: S.smin(S.smin(S.ball(P, c, (.128,.118,.120)), S.ball(P, c+Vector((0,.095,-.042)), (.066,.062,.050)), .045), S.rod(P, c+Vector((0,.06,.03)), c+Vector((0,.125,-.010)), .036, .030), .03); B.carve('tawny', face, (-.17,c.y-.15,c.z-.16), (.17,c.y+.20,c.z+.15), .0095, 660)
    for s in (-1, 1): M.ball('band', c+Vector((s*.030,.128,-.058)), .040, (1,.95,.82), 16); q = c+Vector((s*.100,.0,.105)); M.ball('tawny', q, .046, (1,.55,1), 16); M.ball('sail', q+Vector((0,.016,.0)), .031, (1,.45,1), 14)
    M.ball('band', c+Vector((0,.108,-.088)), .034, (1,.8,.8), 14); M.ball('leather', c+Vector((0,.162,-.022)), .0235, (1.35,.75,.80), 14); eyes_(M, face, c.y+.070, c.z+.022, .0165, x=1.6)
    B.rig(36, (0,-.500,.680)); T = spline([Vector(v) for v in ((0,-.48,.68),(0,-.58,.62),(0,-.66,.50),(0,-.76,.44),(0,-.86,.50))], 4); B.carve('tawny', lambda P: S.curve(P, T, [.030-.012*q/16 for q in range(17)]), (-.05,-.92,.38), (.05,-.42,.74), .009, 260); B.carve('russet', lambda P: S.curve(P, [(0,-.840,.485),(0,-.900,.535),(0,-.955,.625)], [.022,.052,.010]), (-.08,-1.03,.42), (.08,-.78,.68), .010, 220); B.legs('tawny', (.0440,.0420), (.060,.080,.052), 'tawny', (.082,.115,.150), 1.15, 260)

@model
def frog(M):
    """Exodus 8. It has to be told from a tuft of grass at 15 m: a round back that sits up, two eyes of gold on top of it. No mouth, and at home on a head."""
    M.fine = .5; M.floor = .45; q = 12
    M.ball('stem', (0,-.030,.142), .150, (1.0,1.20,.86), q, (16,0,0)); M.ball('peach', (0,.030,.118), .137, (.95,1.10,.80), 10, (24,0,0)); M.ball('stem', (0,.095,.225), .122, (1.12,.92,.66), q, (6,0,0))
    for s in (-1,1):
        M.ball('gild', (s*.087,.118,.296), .046, seg=10); M.ball('stem', (s*.087,.114,.296), .052, (1,1,1), 10, (36,0,-s*20), cut=.010); M.ball('pit', (s*.097,.155,.297), .020, (1.3,.5,.72), 6, (8,0,-s*26))
        M.ball('stem', (s*.150,-.075,.085), .080, (.62,1.32,.98), 8, (-22,0,s*16)); M.tube('stem', [(s*.165,-.150,.050),(s*.175,-.06,.022),(s*.180,.020,.016)], .026, 5, .018)
        M.tube('stem', [(s*.095,.105,.135),(s*.138,.130,.075),(s*.128,.165,.012)], .027, 5, .017)
        for x, y, a, k in ((.180,.020,-14,1.),(.128,.160,-6,.72)):   # webbed: three toes and what is between them
            bm = bmesh.new(); t = math.radians(a)*-s; P = [(-.030,-.01),(-.070,.085),(-.028,.075),(0,.115),(.028,.075),(.070,.085),(.030,-.01)]; v = [bm.verts.new((s*x+(u*cos(t)-w*sin(t))*k, y+(u*sin(t)+w*cos(t))*k, .004)) for u, w in P]; c = bm.verts.new((s*x, y+.02*k, .030)); [bm.faces.new((c, v[(i+1) % 7], v[i])) for i in range(7)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
            if sum(f.normal.z for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
            put(M, 'stem', bm)
@model
def locust(M):
    """One of nine hundred, so next to nothing: a body of four sides and two pairs of wings that shaders/locusts.gdshader beats. Everything further than 2.5 cm from its middle is wing."""
    M.fine = 9; M.floor = .7; bm = bmesh.new(); R = [[bm.verts.new((x*r, y, .02+z*r*1.15)) for x, z in ((1,0),(0,1),(-1,0),(0,-1))] for y, r in ((-.02,.020),(.055,.024))]; tail = bm.verts.new((0,-.110,.012))
    for i in range(4): j = (i+1) % 4; bm.faces.new((tail, R[0][j], R[0][i])); bm.faces.new((R[0][i], R[0][j], R[1][j], R[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'gild', bm, smooth=False)
    bm = bmesh.new(); r = [bm.verts.new((x*.024, .055, .02+z*.028)) for x, z in ((1,0),(0,1),(-1,0),(0,-1))]; n = bm.verts.new((0,.110,.010)); [bm.faces.new((r[i], r[(i+1) % 4], n)) for i in range(4)]
    for s in (-1,1): a, b, c, d = (bm.verts.new(v) for v in ((s*.018,.02,.02),(s*.024,-.045,.075),(s*.024,-.095,-.015),(s*.021,-.045,.055))); bm.faces.new((a, b, d)); bm.faces.new((d, b, c))   # the legs it leaps with
    put(M, 'husk', bm, smooth=False); bm = bmesh.new()
    for s in (-1,1):
        for y, l, w, z in ((.045,.185,.050,.046),(.005,.150,.085,.040)): bm.faces.new([bm.verts.new(v) for v in ((s*.006,y,z),(s*l,y+.012,z),(s*l*.92,y-w,z),(s*.006,y-w*.6,z))])
    put(M, 'sail', bm, smooth=False)
ALMOND = [(s*x, 1.46) for x in (.235,.47,.705) for s in (-1,1)]+[(0,1.46)]
@model
def lampstand(M):
    """Exodus 25:31-37: a shaft and six branches out of its sides, on each "three bowls made like unto almonds, with a knop and a flower", and seven lamps at one height. The fire is a model of its own, see lampfire."""
    M.fine = .35; M.floor = .3; Z = 1.46
    M.lathe('concrete2', (0,0,-.30), [(.40,0),(.40,.36),(.365,.40),(.02,.40)], 24); M.lathe('marble', (0,0,.09), [(.31,0),(.315,.05),(.27,.08),(.02,.08)], 24); [M.ball('gild', (.355*cos(a),.355*sin(a),.10), .028, seg=6) for a in [k*tau/12 for k in range(12)]]
    M.lathe('gild', (0,0,.165), [(.215,0),(.225,.03),(.15,.085),(.085,.17),(.050,.30),(.042,.40),(.036,1.10),(.036,1.24),(.02,1.24)], 16)
    for i, (z, r) in enumerate(((.52,.070),(.76,.066),(1.0,.062),(1.24,.054))): M.ball('gild', (0,0,z), r, (1,1,.72), 12); [petal(M, 'gild', (0,0,z+.02), (cos(a)*.9,sin(a)*.9,.75), (-cos(a),-sin(a),1), .115, .062, .3, .5, .3, 3, 2, .006) for a in [k*tau/6+i*.5 for k in range(6)]]   # a knop and a flower where a pair goes out, and one under the lamp
    for i, R in enumerate((.235,.47,.705)):
        c = .52+.24*(2-i)+.02; H = Z-c   # each pair rises out of its knop, the widest from the lowest
        for s in (-1,1):
            K = [Vector((s*R*sin(t*pi/2), 0, c+H*(1-cos(t*pi/2))**1.0)) for t in [k/15 for k in range(16)]]; M.tube('gild', K, .026, 8, .022)
            for t in ((.40,.72) if i else (.60,)):
                p = K[int(t*15)]; d = (K[int(t*15)+1]-p).normalized(); M.ball('gild', p, .040, (1,1,.8), 8); x = d.cross(Vector((0,1,0))).normalized()
                for k in range(5): a = k*tau/5+.3; o = x*cos(a)+Vector((0,1,0))*sin(a); petal(M, ('white','sail')[i % 2], p+d*.012+o*.018, o*.95+d*.55, d-o*.5, .082, .062, .25, .3, .3, 3, 2, .005)
    for n, (x, z) in enumerate(ALMOND):   # the bowls, open almond blossom round the oil
        k = 1.12 if x == 0 else 1.; M.lathe('gild', (x,0,z-.05), [(.022,0),(.040*k,.012),(.030,.030),(.052*k,.062),(.070*k,.105),(.064*k,.108),(.040*k,.075),(.01,.070)], 10)
        for j in range(5): a = j*tau/5+n*.7; o = Vector((cos(a),sin(a),0)); petal(M, 'white' if n in (2,3) else 'sail', Vector((x,0,z+.005))+o*.036, o*.85+Vector((0,0,.80)), Vector((0,0,1))-o*.6, .135*k, .108*k, .30, .55, .22, 4, 3, .006)
        M.ball('stem', (x,0,z-.030), .036*k, (1,1,.6), 8)
@model
def cord(M):
    """Joshua 2:18, "this line of scarlet thread": a white bough set in stones, wound about with the cord, and at its head a golden ring in a crook. The cords hang from the ring, so its middle is at Data.CORD.hook."""
    M.fine = .5; M.floor = .35; Z = 4.35
    for i in range(7): a = i*tau/7+.2; r = .30+.05*(i % 2); M.ball('concrete2', (cos(a)*r,sin(a)*r,-.02), .16+.03*(i % 3), (1,.86,.72), 12, rot=(0,0,a))
    M.lathe('marble', (0,0,-.30), [(.24,0),(.24,.42),(.20,.50),(.15,.53),(.02,.53)], 14)
    P = [Vector((.035*sin(z*1.7),.03*cos(z*2.1)-.03,z)) for z in [k*.25-.10 for k in range(15)]]; P[-1] = Vector((0,0,3.40)); limb(M, 'barkwhite', P, .150, .092, 12, .05, 3.)
    for s in (-1,1):   # two arms bend out and up and hold the ring between them
        K = [Vector((s*.30*sin(t*pi)**.8, 0, 3.36+1.34*t)) for t in [k/12 for k in range(13)]]; M.tube('barkwhite', K[:12], .062, 8, .030); M.ball('gild', K[11], .042, (1,1,1), 8)
    ring_(M, 'gild', (0,0,Z), (0,1,0), .150, .030, 22, 7); M.lathe('gild', (0,0,3.24), [(.10,0),(.135,.03),(.145,.09),(.12,.15),(.09,.17)], 14)
    ring_(M, 'gild', (0,0,.24), (0,0,1), .165, .026, 16, 6); ring_(M, 'gild', (0,0,1.22), (0,0,1), .135, .018, 16, 6)
    turns = 15; H = [Vector((cos(a)*(.165-.050*t),sin(a)*(.165-.050*t),1.30+1.86*t))+Vector((.035*sin((1.30+1.86*t)*1.7),.03*cos((1.30+1.86*t)*2.1)-.03,0)) for t, a in [(k/(turns*10), k/10*tau) for k in range(turns*10+1)]]; M.tube('scarlet', H, .040, 7)
    M.ball('scarlet', H[0]+Vector((.03,.02,0)), .070, (1,1,.8), 8)   # the knot, and its two ends
    for s, l in ((-1,.62),(1,.46)): Q = [H[0]+Vector((.05+.10*t, s*(.03+.10*t), -l*t-.03*sin(t*9))) for t in [k/8 for k in range(9)]]; M.tube('scarlet', Q, .026, 6, .022); M.lathe('scarlet', Q[-1]-Vector((0,0,.13)), [(.012,0),(.050,.02),(.034,.10),(.018,.14)], 8)
    [sprig(M, (.42*cos(a),.42*sin(a)), 5, k+4) for k, a in enumerate((.7,2.9,4.9))]
@model
def lampfire(M):   # stands where the lampstand stands, while it has power. In `wick`, which no fog hides: the way home in the darkness
    M.fine = 9
    for n, (x, z) in enumerate(ALMOND): k = 1.2 if x == 0 else 1.; M.ball('wick', (x,0,z+.075), .040*k, (1,1,1.15), 7); lick(M, (x,0,z+.045), (.04*sin(n*2.),.05*cos(n*3.),1), .31*k, .052*k, (.05*sin(n*1.7),0,0), 'wick'); lick(M, (x+.012*(-1)**n,0,z+.05), (.10*(-1)**n,-.06,1), .21*k, .045*k, (0,0,0), 'wick', tw=1.2)
@model
def bitterwood(M):   # Exodus 15:25. A crooked bough with the stumps of its twigs
    M.fine = .4; M.floor = .4; K = spline([(-.03,-.45,.03),(.035,-.24,.075),(-.045,-.02,.045),(.055,.20,.10),(.0,.42,.065)], 5); K = [Vector(k) for k in K]; limb(M, 'bark', K, .047, .024, 8, .35, 3.)
    limb(M, 'bark', [K[7], K[7]+Vector((-.07,.05,.05)), K[7]+Vector((-.115,.13,.075))], .024, .010, 6, .3, 9.); limb(M, 'bark', [K[13], K[13]+Vector((.06,.03,.06)), K[13]+Vector((.09,.10,.13)), K[13]+Vector((.10,.15,.15))], .021, .007, 6, .3, 4.)
    M.ball('peach', K[0]+Vector((0,-.002,0)), .040, (1,.22,1), 8); leaves(M, 'laurel', [(p, Vector(d), .10, .045, a) for p, d, a in ((K[7]+Vector((-.112,.125,.072)),(-.6,.9,.2),0), (K[7]+Vector((-.085,.08,.06)),(-.9,-.1,.6),1.), (K[13]+Vector((.10,.15,.148)),(.3,.8,.6),2.), (K[13]+Vector((.095,.12,.135)),(.9,.2,.5),.5), (K[13]+Vector((.065,.04,.07)),(.8,-.5,.5),1.5))])

@model
def ladder(M):
    # one rung of the ladder on the tail of the behemoth, of marble like its steps, and .4 m of the two twisted vines it is tied between. It hangs from the origin
    M.fine = .05; M.floor = .5; rng = random.Random(12)
    for s in (-1, 1):
        for k in (0, 1): M.tube('bough' if k else 'stem', [(s*.36+.030*cos(a), .030*sin(a), .02-.44*i/5) for i in range(6) for a in [k*pi+i/5*tau*1.1]], .030, 4)
        ring_(M, 'gild', (s*.36,0,-.04), (0,0,1), .066, .018, 8, 4)
        for z in (-.14,-.24,-.34): d = Vector((s*rng.uniform(.2,.9), rng.uniform(-.8,.8), rng.uniform(-.5,.2))).normalized(); petal(M, 'bough', (s*.38,0,z), d, (0,0,1), .17, .10, .2, .35, .3, 3, 2, .006)
    M.tube('marble', [(-.46,0,-.04),(-.15,.010,-.046),(.15,-.006,-.048),(.46,0,-.04)], .042, 6); petal(M, 'white', (-.38,-.05,-.03), (-.4,-.8,.3), (0,-.3,1), .09, .08, .2, .3, .3, 3, 2, .004)
# ---------------------------------------------------------------- the flood
# The gopher ark (Genesis 6:14): 40 m from post to post and 14 m wide, the bow ahead along y. Its keel stands on the ground at 0, and it swims 1.6 m deep. Four models of one ship in the
# making, so all of them share their lines: `Ship` knows every point of the hull. Places the game has to find in it (seats, the ramp's ends) are empties, see `point`.
def point(n, at, to=(0,1,0)):
    """A named place without a body: in the game a Node3D there that looks along `to`."""
    import bpy; o = bpy.data.objects.new(n, None); bpy.context.collection.objects.link(o); o.location = at; o.rotation_euler = (0, 0, math.atan2(-to[0], to[1]))
def beam(M, m, P, w, h, up=(0,0,1)):
    """A squared timber along P, w wide and h high. up: which way its top looks, for all of it or for every point. w and h may be lists, too."""
    P = [Vector(p) for p in P]; bm = bmesh.new(); R = []; n = len(P); each = lambda q, i: q[i] if isinstance(q, list) else q
    for i, p in enumerate(P): d = (P[min(i+1,n-1)]-P[max(i-1,0)]).normalized(); u = Vector(each(up, i)); u = (u-d*u.dot(d)).normalized(); x = d.cross(u); a, b = each(w, i)/2, each(h, i)/2; R.append([bm.verts.new(p+x*sx*a+u*sz*b) for sx, sz in ((-1,-1),(1,-1),(1,1),(-1,1))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%4], b[(k+1)%4], b[k])) for k in range(4)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def flat(M, m, quads):
    """Single faces, each written counterclockwise as seen from where one looks at it."""
    bm = bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in q]) for q in quads]; put(M, m, bm, False)
HONEY = ('tawny','fawn','tawny','wool','tawny','fawn','wool')
class Ship:
    ROWS = 12; PITCH = 4; CUT = (5, 10); SILL, DECK = 2.60, 5.05   # rows of planks, how many of them are under pitch, which are cut away for the door, and the two floors
    Y = [-17.4,-17.1,-16.6,-15.9,-15.0,-14.0,-12.7,-11.3,-9.9,-8.5,-7.0,-5.5,-4.2,-2.8,-1.4,0,1.4,2.8,4.2,5.6,7.0,8.4,9.8,11.2,12.5,13.7,14.8,15.7,16.4,17.0,17.4]   # where planks have corners. The door is between -8.5 and -5.5
    def __init__(s, M): s.M = M; s.at = [y/17.4 for y in s.Y]; s.gate = (s.Y.index(-8.5), s.Y.index(-5.5))
    def low(s, u): return .10+2.6*max(0, (u-.60)/.40)**2+1.7*max(0, (-u-.64)/.36)**2   # the keel, and over it the rail: both sweep up at the ends, highest ahead
    def top(s, u): return 6.10+3.9*max(0, (u-.08)/.92)**3.2+2.7*max(0, (-u-.25)/.75)**3
    def reach(s, u, z): return u*17.4+(2.9 if u > 0 else -2.1)*(1-(1-min(z/11, 1.15))**2)*u**4   # the posts lean out
    def half(s, u, z):   # half its width at that height
        a = abs(u); B = 6.9*((1-a**2.3)**.86 if u > 0 else (1-a**3.4)**.62); h = min(1, max(0, (z-s.low(u))/(2.7+1.6*a**3))); return B*(1-(1-h)**2.4)**(.32+(.75 if u > 0 else .45)*a**3)*(1-.035*max(0, z-3.4)*(1-a*a))
    def __call__(s, u, v, side=1, out=0.):
        """v from the keel to the rail, out: metres off the skin."""
        z = s.low(u)+(s.top(u)-s.low(u))*v; p = Vector((side*s.half(u, z), s.reach(u, z), z)); return p+s.way(u, v, side)*out if out else p
    def way(s, u, v, side=1):
        a, b = min(max(u, -.985), .985), min(max(v, .02), .98); n = (s(a+.012, b)-s(a-.012, b)).cross(s(a, b+.015)-s(a, b-.015)).normalized(); return Vector((side*n.x, n.y, n.z))
    def deck(s, u, z=0.): return (z or s.DECK)+.90*(s.top(u)-6.10)*(1 if not z or z == s.DECK else .4)
    def planks(s, rows, gone=lambda k, i, side: False, seed=5):
        """The skin, each row lapped over the one below it. gone: what is still missing."""
        g = random.Random(seed); B = {}; n = len(s.at)-1; hole = lambda k, i, side: i < 0 or i >= n or side > 0 and s.gate[0] <= i < s.gate[1] and s.CUT[0] <= k < s.CUT[1] or gone(k, i, side)
        for side in (-1, 1):
            for k in range(rows):
                cut = [0]+[q for q in range((k*3) % 5+2, n-1, 5)]; wood = [('dusk','dusk','drupe')[(k*2+j) % 3] if k < s.PITCH else HONEY[(k*3+j*2+(side > 0)) % 7] for j in range(len(cut))]; v0, v1 = k/s.ROWS, (k+1)/s.ROWS; e = min(1, v1+.012)
                for i in range(n):
                    if hole(k, i, side): continue
                    bm = B.setdefault(wood[sum(q <= i for q in cut)-1], bmesh.new()); a, b = s.at[i], s.at[i+1]; V = [bm.verts.new(s(u, v, side, o)) for u, v, o in ((a,v0,.14),(b,v0,.14),(b,e,.03),(a,e,.03))]; W = [bm.verts.new(s(u, v, side, -.05)) for u, v in ((a,v0),(b,v0),(b,e),(a,e))]
                    F = [V, (V[0],W[0],W[1],V[1])]+([W[::-1], (V[3],V[2],W[2],W[3])] if k > 4 else [])
                    if i in cut or hole(k, i-1, side): F.append((V[0],V[3],W[3],W[0]))
                    if i+1 in cut or hole(k, i+1, side): F.append((V[1],W[1],W[2],V[2]))
                    [bm.faces.new(f if side > 0 else f[::-1]) for f in F]
        for m, bm in B.items(): put(s.M, m, bm, False)
    def line(s, m, v, w, h, out=.10, u=(-1,1), skip=False):
        """A long timber that runs round the hull at the height v."""
        for side in (-1, 1):
            for lo, hi in ([(0, s.gate[0]), (s.gate[1], len(s.at)-1)] if skip and side > 0 else [(0, len(s.at)-1)]): A = [a for a in s.at[lo:hi+1] if u[0] <= a <= u[1]]; beam(s.M, m, [s(a, v, side, out) for a in A], h, w, [s.way(a, v, side) for a in A])
    def ribs(s, v0, v1, m='leather', n=9):
        for u in s.at[3:-3]:
            for side in (-1, 1): V = [v0+(v1-v0)*k/n for k in range(n+1)]; s.gated(u, side, V) or beam(s.M, m, [s(u, v, side, -.17) for v in V], .24, .26, [s.way(u, v, side) for v in V])
    def gated(s, u, side, V): return side > 0 and s.at[s.gate[0]] < u < s.at[s.gate[1]] and V[0] > .3
    def posts(s):
        """Keel, stem and stern: what makes it a ship before it has a single plank."""
        M = s.M; beam(M, 'dusk', [(0, s.reach(u, s.low(u)), s.low(u)-.12) for u in s.at], .52, .62); F = [(0, s.reach(1, z)+.10, z) for z in (2.5,3.4,4.6,6.0,7.4,8.8,10.0)]+[(0,20.72,11.0),(0,21.15,11.9),(0,21.75,12.5),(0,22.4,12.55),(0,22.85,12.1)]; n = len(F)
        beam(M, 'leather', F, [.50-.24*i/(n-1) for i in range(n)], [.95-.62*(i/(n-1))**1.2 for i in range(n)], (0,1,0)); A = [(0, s.reach(-1, z)-.10, z) for z in (1.6,2.6,4.0,5.6,7.2,8.7)]; beam(M, 'leather', A, .50, .90, (0,-1,0))
        for k, y, z in ((0,20.36,10.35),(1,18.92,3.0)): M.box('gild', (0,y,z-.10), (.60,1.02,.20), rot=(-12,0,0), bevel=.03)
        c = Vector((0,22.85,11.1)); M.tube('gild', [(0,22.85,12.1),c+Vector((0,0,.45))], .05, 6); M.ball('glow', c, .30, (1,1,1.15), 12); M.lathe('gild', c, [(.03,.62),(.12,.50),(.36,.30),(.42,.20),(.34,.22),(.05,.40)], 14); [petal(M, 'white' if k % 2 else 'sail', c+Vector((cos(a)*.30,sin(a)*.30,.26)), (cos(a)*.7,sin(a)*.7,-.8), (cos(a),sin(a),.7), .62, .42, .2, .35, .3, 4, 2, .02) for k, a in enumerate([k/7*tau for k in range(7)])]
        for k in (-2,2,-1,1,0):   # the stern spreads into a fan of boards that bends back over the deck
            T = [t/9 for t in range(10)]; L = 5.2-.40*abs(k); P = [(k*(.12+.78*t**1.3), -19.42-1.15*sin(t*pi*.62)+(4.6+.9*k)*max(0, t-.36)**1.5, 8.35+(L+.45*k)*sin(t*pi*.56)) for t in T]; beam(M, ('tawny','sail','tawny')[abs(k)], P, [.40+.30*sin(t*pi*.85) for t in T], [.18-.08*t for t in T], [Vector((0,-1,.35-1.9*t)) for t in T]); M.ball('gild', P[-1], .20, seg=8)
        M.box('gild', (0,-19.52,8.25), (1.05,1.0,.34), bevel=.05)
    def oars(s):   # two to steer with, one at either quarter
        for side in (-1, 1): a, b = Vector((side*4.75,-12.7,8.6)), Vector((side*6.15,-17.6,.75)); d = (b-a).normalized(); c = a.lerp(b, .60); beam(s.M, 'leather', [a, c, b], .20, .20); n = Vector((1,0,0)); beam(s.M, 'tawny', [c, c+d*.5, c.lerp(b, .55), b], [.12]*4, [.22,.95,1.20,1.05], d.cross(n)); beam(s.M, 'leather', [a+Vector((-side*.9,.1,0)), a+Vector((side*.12,0,0))], .13, .13); [ring_(s.M, 'gild', a.lerp(b, t), d, .19, .06, 14, 5) for t in (.24,.60)]
    def floor(s, z, u0, u1, gone=lambda j, i: False, mats=('wool','tawny','wool','tawny','fawn')):
        """Boards that run lengthwise, cut to the shape of the hull."""
        Q = {}; w = .62; I = [i for i in range(len(s.at)-1) if u0 <= s.at[i] and s.at[i+1] <= u1]; x_ = lambda u: s.half(u, s.deck(u, z))-.02
        for j in range(-11, 11):
            for i in I:
                a, b = s.at[i], s.at[i+1]; c = lambda u, x: Vector((max(-x_(u), min(x_(u), x)), s.reach(u, s.deck(u, z)), s.deck(u, z)+.012*(j % 3))); q = (c(a, j*w), c(a, j*w+w), c(b, j*w+w), c(b, j*w))
                if not gone(j, i) and (q[1]-q[0]).length+(q[2]-q[3]).length > .03: Q.setdefault(mats[(j*3+(i+j*3)//6) % len(mats)], []).append(q)
        for m, q in Q.items(): flat(s.M, m, q)
    def benches(s, z, Y, floor=None, inset=.62):
        """Eight places along the rail, 1 3 5 7 to starboard from the bow aft, 2 4 6 8 to port."""
        for k, y in enumerate(Y):
            for side in (1, -1): u = y/17.4; h = floor or s.deck(u, z); x = side*((s.half(u, h+.4) if floor is None else 4.75)-inset); d = Vector((-side,.30,0)); bench(s.M, (x,s.reach(u, h),h), side*(math.degrees(math.atan2(s.half(u-.05, h+.4)-s.half(u+.05, h+.4), 1.74)) if floor is None else 0)); point('seat%d' % (2*k+(1 if side > 0 else 2)), (x,s.reach(u, h),h), d)
    def ramp(s, door=True):
        """Its head lies in the door, its foot on the grass. The door is hinged at its sill and lies open on the ramp."""
        M = s.M; H, F = Vector((6.95,-7.0,s.SILL-.04)), Vector((12.75,-7.0,0)); d = (F-H).normalized(); n = Vector((-d.z,0,d.x)); n = n if n.z > 0 else -n; M.part('ramp', H); y = Vector((0,1,0))
        for e in (-1.25,1.25): beam(M, 'leather', [H+y*e-n*.16, F+d*.75+y*e-n*.16], .20, .24, n)
        for k in range(17): p = H+(F-H)*((k+.5)/17)+d*.02; beam(M, HONEY[k*3 % 7], [p-y*1.42, p+y*1.42], .33, .09, n); (k % 3 == 1) and beam(M, 'leather', [p+n*.07-y*1.2, p+n*.07+y*1.2], .08, .07, n)
        for e in (-1.36,1.36):
            T = [H+(F-H)*t+y*e for t in (.06,.36,.66,.96)]; [M.box('leather', p-Vector((0,0,.1)), (.12,.12,1.12), bevel=0) for p in T]; [M.ball('gild', p+Vector((0,0,1.06)), .09, seg=6) for p in T]; M.tube('wool', [T[0]+Vector((0,0,.95))]+[a.lerp(b, t)+Vector((0,0,.95-.16*sin(t*pi))) for a, b in zip(T, T[1:]) for t in (.25,.5,.75,1)], .035, 5)
        point('ramp_foot', F, -d); point('ramp_head', H, -d)
        if door:
            h = H+Vector((.10,0,.06)); M.part('door', h); L = 2.50
            for k in range(6): e = -1.18+.472*k; beam(M, ('tawny','fawn','wool')[k % 3], [h+y*e+n*.07, h+y*e+n*.07+d*L], .455, .10, n)
            for t in (.42,1.25,2.08): beam(M, 'gild', [h+d*t+n*.14-y*1.38, h+d*t+n*.14+y*1.38], .16, .05, n)
        M.cur = M.parts['body']
    def door(s, upper=True):
        """The way in: a frame of gold, and dark behind it."""
        M = s.M; x = 6.92; z0 = s.SILL-.05; z1 = 5.10; y0, y1 = -8.5, -5.5; i = 5.0; o = 6.85; b = lambda *q: [Vector(p) for p in q]
        flat(M, 'fawn', [b((i,y0,z0),(o,y0,z0),(o,y1,z0),(i,y1,z0))])
        if upper: flat(M, 'pit', [b((i,y0,z0),(i,y1,z0),(i,y1,z1),(i,y0,z1)), b((i,y0,z0),(i,y0,z1),(o,y0,z1),(o,y0,z0)), b((i,y1,z0),(o,y1,z0),(o,y1,z1),(i,y1,z1)), b((i,y0,z1),(i,y1,z1),(o,y1,z1),(o,y0,z1))]); beam(M, 'gild', [(x+.06,y0-.25,z1),(x+.06,y1+.25,z1)], .26, .30); M.tube('gild', [(x+.05,-7,z1+.55),(x+.55,-7,z1+.72),(x+.62,-7,z1+.42)], .035, 6); lamp_(M, (x+.62,-7,z1+.05), .17)
        for y in (y0-.02,y1+.02): beam(M, 'gild', [(x+.04,y,z0-.05),(x-.02,y,z1 if upper else 3.62)], .24, .24, (1,0,0))
        beam(M, 'leather', [(x+.05,y0-.2,z0-.04),(x+.05,y1+.2,z0-.04)], .34, .16)
def lamp_(M, p, r):
    """A lamp in a flower that hangs head down. p: its flame."""
    p = Vector(p); M.ball('glow', p, r, (1,1,1.15), 10); M.lathe('gild', p, [(r*.1,r*2.1),(r*.5,r*1.6),(r*1.25,r*.9),(r*1.4,r*.6),(r*1.1,r*.7),(r*.2,r*1.3)], 12); [petal(M, 'white' if k % 2 else 'sail', p+Vector((cos(a)*r,sin(a)*r,r*.8)), (cos(a)*.7,sin(a)*.7,-.8), (cos(a),sin(a),.7), r*2.0, r*1.4, .2, .35, .3, 3, 2, r*.06) for k, a in enumerate([k/6*tau for k in range(6)])]
def bench(M, p, turn=0.):
    p = Vector(p); Q = Matrix.Rotation(math.radians(turn), 3, 'Z'); M.box('wool', p+Vector((0,0,.36)), (.44,1.40,.07), rot=(0,0,turn), bevel=.015); [M.box('leather', p+Q @ Vector((0,y,0)), (.36,.10,.36), rot=(0,0,turn), bevel=0) for y in (-.52,.52)]
def coil(M, p, r): [ring_(M, 'wool', Vector(p)+Vector((0,0,.09+.15*k)), (0,0,1), r-.03*(k % 2), .085, 18, 5) for k in range(3)]; ring_(M, 'wool', Vector(p)+Vector((0,0,.09)), (0,0,1), r*.62, .085, 14, 5)
def begin(M): M.fine = 2.4; M.floor = .38; M.grime = .7; S = Ship(M); S.posts(); return S
FORE = (11.4,9.5,7.6,5.7)   # where the benches on the foredeck are
@model
def ark0(M):
    """Laid down: posts, ribs and a raft lashed on them. It carries eight people and swims."""
    S = begin(M); S.ribs(.03, .72); S.line('fawn', .70, .20, .13, -.32); S.line('fawn', .40, .20, .13, -.32); rng = random.Random(4); top = 2.34
    for y in (-9.6,-6.4,-3.1,3.1,6.4,9.6): u = y/17.4; w = S.half(u, 1.5)-.25; beam(M, 'leather', [(-w,y,1.60),(w,y,1.60)], .34, .30)
    for k in range(15):
        x = -4.55+.65*k; r = .315+rng.uniform(-.02,.02); a, b = -10.6+rng.uniform(-.5,.5), 10.4+rng.uniform(-.6,.6); a, b = (a, b-1.8*max(0, abs(x)/4.55-.45)); m = ('leather','twig','fawn')[k*2 % 3]; M.tube(m, [(x,a,2.03),(x+.03,(a+b)/2,2.03),(x,b,2.03)], r, 8); [M.cyl('wool', (x,y-(.02 if y < 0 else 0),2.03), r*.86, .02, seg=8, rot=(-90,0,0), bevel=0) for y in (a,b)]
    for y in (-9.6,-6.4,-3.1,3.1,6.4,9.0):
        w = 14 if abs(y) < 7 else 13
        for o in (-.10,.10): M.tube('wool', [(-4.55+.65*(k/4)+0, y+o, 2.03+.36*abs(cos(k/4*pi))**.6-.05) for k in range(-1, w*4+2)], .045, 5)
    for x, y in ((-1.9,-4.9),(1.9,-4.9),(-1.9,-.9),(1.9,-.9)): M.tube('leather', [(x,y,2.1),(x*.98,y,4.55)], .075, 7, .06); M.ball('gild', (x*.98,y,4.62), .10, seg=8)
    for k in range(5): sheet(M, 'sail' if k % 2 == 0 else 'white', lambda u, v, k=k: Vector((-2.15+4.3*(k+u)/5, -5.25+4.7*v, 4.52-.30*sin(pi*(k+u)/5)-.10*sin(v*pi)**2+.05*cos(v*9))), 3, 8, .025)
    M.box('leather', (-.7,-3.6,top), (1.1,.8,.62), bevel=.03); M.box('gild', (-.7,-3.6,top+.62), (1.16,.86,.09), bevel=.02); [M.lathe('concrete', (.5+.55*k,-3.9,top-.05), [(.16,0),(.25,.22),(.27,.42),(.16,.66),(.21,.74),(.02,.70)], 14) for k in range(2)]; coil(M, (1.2,-2.0,top-.05), .46)
    S.benches(0, (8.0,5.6,3.2,.8), top-.02); S.ramp(False)
@model
def ark1(M):
    """The first storey: planks up to the breast, and over them the bare ribs."""
    S = begin(M); g = random.Random(11); holes = {(5,i,sd) for sd, i in ((1,3),(1,4),(-1,8),(-1,9),(-1,10),(1,19),(-1,21),(-1,22))}|{(6,i,sd) for sd, r in ((1,(2,3,4,5,17,18,19,20,25)),(-1,(5,6,7,8,9,10,11,20,21,22,23))) for i in r}|{(4,i,-1) for i in (9,10)}
    S.planks(7, lambda k, i, sd: (k,i,sd) in holes); S.ribs(.28, .97); S.line('fawn', .97, .20, .13, -.32); S.line('fawn', .78, .20, .13, -.32); S.line('leather', S.PITCH/12, .26, .20, .16); S.floor(S.SILL, -.93, .95); S.door(False); S.oars()
    [beam(M, ('wool','tawny','fawn')[k % 3], [(-1.9+.42*(k % 4),-14.0+.2*(k % 3),2.72+.13*(k//4)),(-1.9+.42*(k % 4),-7.5-.3*(k % 2),2.72+.13*(k//4))], .38, .11) for k in range(11)]; coil(M, (1.6,-3.0,2.62), .5); [M.lathe('concrete', (-.6+.6*k,1.0+.2*k,2.6), [(.18,0),(.28,.25),(.30,.50),(.18,.76),(.24,.84),(.02,.80)], 14) for k in range(3)]
    S.benches(S.SILL, FORE); S.ramp(False)
def frame_(S):
    """The lines of the house on the deck: [(y, half its width, its floor, its eaves, its ridge)]."""
    out = []
    for y in (-14.0,-12.7,-11.3,-9.9,-8.5,-7.0,-5.5,-4.2,-2.8,-1.4,0,1.4,2.8): u = y/17.4; z = S.deck(u); w = min(4.05, S.half(u, z)-2.0); out.append((y, w, z-.05, z+2.15+.5*max(0,-u-.4), z+4.05+.9*max(0,-u-.35)))
    return out
@model
def ark2(M):
    """The second storey: the hull is almost shut, and the house on it stands in its frame."""
    S = begin(M); holes = {(11,i,sd) for sd, r in ((1,(3,4,5,6,7,8,15,16,17,24,25)),(-1,(6,7,8,9,18,19,20,21,22))) for i in r}|{(10,i,sd) for sd, r in ((1,(4,5,6,16)),(-1,(7,8,19,20,21))) for i in r}|{(9,i,sd) for sd, r in ((1,(4,5)),(-1,(19,20))) for i in r}|{(8,20,-1),(7,13,1),(7,14,1)}
    S.planks(12, lambda k, i, sd: (k,i,sd) in holes); S.ribs(.55, .985, n=4); S.line('leather', S.PITCH/12, .26, .20, .16); S.line('leather', 10/12, .24, .18, .14); S.line('fawn', .985, .18, .12, -.32)
    S.floor(S.DECK, -.95, .97, lambda j, i: (j, i//2) in ((3,5),(4,5),(-6,7),(-5,7),(-5,6),(1,3))); S.door(); S.oars(); H = frame_(S)
    dark = [[Vector((sx*(S.half(u, 4.3)-.6), u*17.4, z)) for u, z in ((a,4.35),(b,4.35),(b,2.2),(a,2.2))][::(-1 if sx > 0 else 1)] for sx in (-1,1) for a, b in zip(S.at[4:24], S.at[5:25])]; flat(M, 'pit', dark)
    for k, (y, w, z, e, r) in enumerate(H[::2]):
        for sx in (-1,1): beam(M, 'fawn', [(sx*w,y,z),(sx*w,y,e)], .20, .20, (0,1,0)); (k > 1) and beam(M, 'tawny', [(sx*(w+.5),y,e-.28),(0,y,r)], .15, .20)
        beam(M, 'leather', [(-w,y,e),(w,y,e)], .16, .18)
    for sx in (-1,1): beam(M, 'leather', [(sx*w,y,e+.08) for y, w, z, e, r in H], .18, .18)
    beam(M, 'leather', [(0,y,r) for y, w, z, e, r in H[4:]], .18, .24); z = S.DECK; [beam(M, ('wool','tawny','fawn')[k % 3], [(-1.2+.42*(k % 4),-6.4+.2*(k % 3),z+.1+.13*(k//4)),(-1.2+.42*(k % 4),-.4-.3*(k % 2),z+.1+.13*(k//4))], .38, .11) for k in range(9)]; coil(M, (0,8.2,z+.12), .6)
    S.benches(S.DECK, FORE); S.ramp()
@model
def ark3(M):
    """Finished: under a long roof, and all along its ridge the window (Genesis 6:16)."""
    S = begin(M); S.planks(12); S.line('leather', S.PITCH/12, .26, .20, .16); S.line('leather', 10/12, .24, .18, .14); S.line('gild', 1., .34, .16, 0.); S.floor(S.DECK, -.96, .98); S.door(); S.oars(); H = frame_(S); n = len(H)
    for i, u in enumerate(S.at[3:-3]): [beam(M, 'fawn', [S(u, .845, sx, -.16), S(u, .985, sx, -.16)], .18, .18, S.way(u, .9, sx)) for sx in (-1,1)] if i % 2 else None
    for sx in (-1,1):
        for i, ((y0,w0,z0,e0,r0),(y1,w1,z1,e1,r1)) in enumerate(zip(H, H[1:])):
            q = [Vector(p) for p in ((sx*w0,y0,z0),(sx*w1,y1,z1),(sx*w1,y1,e1),(sx*w0,y0,e0))]; flat(M, ('fawn','tawny')[i % 2], [q if sx > 0 else q[::-1]]); c = (q[0]+q[1]+q[2]+q[3])/4+Vector((sx*.02,0,.10))
            if i % 2: M.box('panegold', c-Vector((0,0,.38)), (.06,.52,.62), bevel=.02); ring_(M, 'gild', c+Vector((sx*.03,0,.24)), (1,0,0), .27, .045, 12, 5); beam(M, 'gild', [c+Vector((sx*.04,-.36,-.42)), c+Vector((sx*.04,.36,-.42))], .12, .08)
        for y, w, z, e, r in H: beam(M, 'leather', [(sx*(w+.03),y,z),(sx*(w+.03),y,e)], .20, .22, (0,1,0))
        beam(M, 'gild', [(sx*(w+.03),y,e-.05) for y, w, z, e, r in H], .16, .16)
        for k in range(6):   # the roof, laid like the hull
            t0, t1 = k/6, min(1, (k+1.2)/6); X = [(H[0][0]-.75,)+H[0][1:]]+H[1:-1]+[(H[-1][0]+.85,)+H[-1][1:]]; P = lambda q, t, o: Vector((sx*(q[1]+.85)*(1-t), q[0], (q[3]-.42)+(q[4]-q[3]+.42)*(t+.10*sin(t*pi))+o)); Q = []
            for a, b in zip(X, X[1:]): v = [P(a, t0, .20), P(b, t0, .20), P(b, t1, .06), P(a, t1, .06)]; w = [P(a, t0, .02), P(b, t0, .02)]; Q += [f if sx > 0 else f[::-1] for f in (v, [v[0], w[0], w[1], v[1]])]
            for a, o in ((X[0],0),(X[-1],1)): v = [P(a, t0, .20), P(a, t1, .06), P(a, t1, -.12), P(a, t0, .02)]; Q.append(v if (sx > 0) != bool(o) else v[::-1])
            flat(M, ('house','sail')[k % 2], Q)
        Q = [Vector((sx*(q[1]+.85), q[0]+o, q[3]-.42+.02)) for q, o in zip(H, [-.75]+[0]*(n-2)+[.85])]; W = [Vector((0, q.y, H[i][4]+.02)) for i, q in enumerate(Q)]; flat(M, 'fawn', [([a,c,d,b] if sx > 0 else [b,d,c,a]) for a, b, c, d in zip(Q, Q[1:], W, W[1:])])
    for i, o in ((0,-1),(-1,1)):   # its two ends
        y, w, z, e, r = H[i]; q = [Vector(p) for p in ((-w,y,z),(w,y,z),(w,y,e),(0,y,r-.05),(-w,y,e))]; flat(M, 'tawny', [q if o < 0 else q[::-1]])
        for x in [-w+w*k/4 for k in range(9)]: (o < 0 or abs(x) > 1.2) and beam(M, 'fawn', [(x,y+o*.05,z),(x,y+o*.05,e-.05+(r-e)*(1-abs(x)/w))], .15, .10, (0,1,0))
        beam(M, 'leather', [(-w,y+o*.07,e+.02),(w,y+o*.07,e+.02)], .14, .16)
        for sx in (-1,1): beam(M, 'gild', [(sx*(w+.90),y+o*.82,e-.36),(sx*(w+.90)*.5,y+o*.82,(e-.42+r)/2+.32),(0,y+o*.82,r+.16)], .10, .30, (0,0,1))
        c = Vector((0,y+o*.05,e+.55)); M.cyl('panegold', c-Vector((0,.03,0)), .42, .06, seg=16, rot=(-90,0,0), bevel=0); ring_(M, 'gild', c, (0,1,0), .46, .07, 18, 5)
    y, w, z, e, r = H[-1]; M.box('pit', (0,y+.04,z), (1.7,.06,1.95), bevel=0); [sheet(M, 'sail' if k % 2 == 0 else 'white', lambda u, v, k=k: Vector(((-.85+1.7*(k+u)/5), y+.10+.05*sin((k+u)*4), z+1.95-1.75*v)), 3, 4, .02) for k in (0,1,3,4)]; [beam(M, 'gild', [(sx*.95,y+.08,z),(sx*.95,y+.08,z+2.05)], .16, .16, (0,1,0)) for sx in (-1,1)]; beam(M, 'gild', [(-1.1,y+.08,z+2.05),(1.1,y+.08,z+2.05)], .18, .18)
    R = H[2:-2]   # "A window shalt thou make to the ark, and in a cubit shalt thou finish it above"
    for sx in (-1,1):
        beam(M, 'fawn', [(sx*.72,y,r+.02) for y, w, z, e, r in R], .16, .36); flat(M, 'panegold', [([a,b,c,d] if sx > 0 else [d,c,b,a]) for a, b, c, d in [(Vector((sx*.70,p[0],p[4]+.15)), Vector((sx*.70,q[0],q[4]+.15)), Vector((sx*.70,q[0],q[4]+.80)), Vector((sx*.70,p[0],p[4]+.80))) for p, q in zip(R, R[1:])]])
        for i, (y, w, z, e, r) in enumerate(R):
            beam(M, 'gild', [(sx*.74,y,r+.1),(sx*.74,y,r+.86)], .13, .13, (1,0,0))
            if i: q = R[i-1]; m = Vector((sx*.74,(y+q[0])/2,(r+q[4])/2)); beam(M, 'gild', [m+Vector((0,0,.1)), m+Vector((0,0,.86))], .09, .09, (1,0,0))
        A = [(y+(-.55 if i == 0 else .55 if i == len(R)-1 else 0), r+.80) for i, (y, w, z, e, r) in enumerate(R)]; flat(M, 'house', [([a,b,c,d] if sx > 0 else [d,c,b,a]) for p, q in zip(A, A[1:]) for a, b, c, d in [(Vector((sx*1.15,p[0],p[1]-.06)), Vector((sx*1.15,q[0],q[1]-.06)), Vector((0,q[0],q[1]+.52)), Vector((0,p[0],p[1]+.52)))]]); beam(M, 'gild', [(sx*1.12,y,z-.06) for y, z in A], .10, .14)
        flat(M, 'fawn', [([d,c,b,a] if sx > 0 else [a,b,c,d]) for p, q in zip(A, A[1:]) for a, b, c, d in [(Vector((sx*1.13,p[0],p[1]-.10)), Vector((sx*1.13,q[0],q[1]-.10)), Vector((0,q[0],q[1]+.46)), Vector((0,p[0],p[1]+.46)))]])
    for (y, z), o in ((A[0],-1),(A[-1],1)): y -= o*.55; q = [Vector(p) for p in ((-.70,y,z-.7),(.70,y,z-.7),(.70,y,z+.1),(0,y,z+.46),(-.70,y,z+.1))]; flat(M, 'tawny', [q if o < 0 else q[::-1]])
    beam(M, 'gild', [(0,A[0][0]-.35,A[0][1]+.95)]+[(0,y,z+.56) for y, z in A]+[(0,A[-1][0]+.35,A[-1][1]+.95)], .20, .18); beam(M, 'gild', [(0,H[-1][0]+1.05,H[-1][4]+.42)]+[(0,y,r+.16) for y, r in ((H[-1][0]+.6,H[-1][4]),(H[-2][0],H[-2][4]),(H[-3][0],H[-3][4]))], .22, .20); beam(M, 'gild', [(0,H[0][0]-.95,H[0][4]+.42)]+[(0,y,r+.16) for y, r in ((H[0][0]-.5,H[0][4]),(H[1][0],H[1][4]),(H[2][0],H[2][4]))], .22, .20)
    z = S.DECK; coil(M, (0,9.2,S.deck(.53)+.02), .62); M.box('leather', (0,13.2,S.deck(.76)), (1.3,.8,.62), bevel=.04); M.box('gild', (0,13.2,S.deck(.76)+.62), (1.38,.88,.10), bevel=.02); [M.lathe('concrete', (sx*2.3,4.0,z), [(.18,0),(.28,.25),(.30,.50),(.18,.76),(.24,.84),(.02,.80)], 14) for sx in (-1,1)]
    point('ridge', (0,R[len(R)//2][0],R[len(R)//2][4]+1.4)); S.benches(S.DECK, FORE); S.ramp()
HOLD = (7.5, 4.9, 6.2)   # half as long, half as wide, high
@model
def ark_hold(M):
    """The hold, seen from inside while the door is shut: a ship's ribs meeting overhead, eight stalls with straw, eight places in two rows, two lanterns. The door is ahead (+y), over it the window."""
    M.fine = 1.3; M.floor = .34; M.grime = .8; L, W, H = HOLD; rng = random.Random(21)
    def at(y, t, off=0.):   # t: 0 at the floor, 1 at the ridge. off: metres inwards
        k = 1-.10*max(0, abs(y)/L-.55)**2/.2; a = -.42+(pi/2+.42)*t; c, q = cos(a), sin(a); return Vector((max(0, (W*k-off)*max(0, c)**.80), y, 1.35+(H-1.35-off)*(q if q > 0 else 0)+(1.35*q/sin(.42) if q < 0 else 0)))
    ys = [-L+1.5*i for i in range(11)]; n = 12; wood = ('fawn','leather','tawny','fawn','twig','fawn','tawny')
    for s in (-1,1):   # planks from end to end, each lapped over the next one down
        for k in range(n):
            for j, (a, b) in enumerate(((0,3),(3,6),(6,10)) if k % 2 else ((0,2),(2,7),(7,10))):
                Q = []
                for i in range(a, b): p0, p1, q0, q1 = at(ys[i],k/n,.09), at(ys[i+1],k/n,.09), at(ys[i],min(1,(k+1.1)/n),.01), at(ys[i+1],min(1,(k+1.1)/n),.01); r0, r1 = at(ys[i],k/n), at(ys[i+1],k/n); Q += [[p1,p0,q0,q1], [r1,r0,p0,p1]]
                flat(M, wood[(k*3+j*2+(s > 0)) % 7], [[Vector((s*p.x,p.y,p.z)) for p in (q if s > 0 else q[::-1])] for q in Q])
        for y in ys: P = [at(min(max(y, -L+.12), L-.12), t, .20) for t in [i/10 for i in range(11)]]; beam(M, 'leather', [(s*p.x,p.y,p.z) for p in P], .30, .30, [(s*cos(-.42+1.99*i/10), 0, sin(-.42+1.99*i/10)) for i in range(11)])
        beam(M, 'twig', [(s*at(y,.42,.36).x,y,at(y,.42,.36).z) for y in ys], .16, .26)
    beam(M, 'leather', [(0,-L,H-.32),(0,L,H-.32)], .42, .44)
    x = lambda j: -4.6+.575*j   # the floor
    for j in range(16): flat(M, ('fawn','leather','twig','fawn','tawny')[(j*3) % 5], [[Vector(p) for p in ((x(j),a,.0),(x(j+1)-.02,a,.0),(x(j+1)-.02,b,.0),(x(j),b,.0))] for a, b in zip(ys, ys[1:])])
    for e in (-1,1):   # the two ends of the room. Ahead there is a hole for the door and one for the window
        y = e*L; Q = {}; DW, DH, WW, W0, W1 = 1.7, 3.70, .62, 4.35, 5.25
        for j in range(-8, 8):
            x0, x1 = j*.62, j*.62+.60; zz = lambda q: max([at(y, t).z for t in [i/80 for i in range(81)] if at(y, t).x >= abs(q)] or [0]); cuts = [(0, None)]
            holes = [(-DW,DW,0,DH), (-WW,WW,W0,W1)] if e > 0 else []; X = sorted({x0,x1}|{h for q in holes for h in q[:2] if x0 < h < x1})
            for a, b in zip(X, X[1:]):
                z = 0.; m = (a+b)/2
                for q in [q for q in holes if q[0] < m < q[1]]+[(0,0,9,9)]:
                    if q[2] > z: v = [Vector((a,y,z)), Vector((b,y,z)), Vector((b,y,min(q[2], zz(b)))), Vector((a,y,min(q[2], zz(a))))]; Q.setdefault(('fawn','tawny','leather','fawn','twig')[j*3 % 5], []).append(v if e > 0 else v[::-1])
                    z = q[3]
        for m, l in Q.items(): flat(M, m, l)
    for z in (1.3,3.0): beam(M, 'leather', [(-4.2+.35*(z > 2),-L+.12,z),(4.2-.35*(z > 2),-L+.12,z)], .20, .26)
    for sx in (-1,1): beam(M, 'leather', [(sx*1.86,L-.14,0),(sx*1.86,L-.14,3.95)], .30, .34, (0,1,0)); beam(M, 'gild', [(sx*1.70,L-.33,0),(sx*1.70,L-.33,3.72)], .07, .07, (0,1,0)); M.box('gild', (sx*1.55,L-.40,1.55), (.26,.24,.10), bevel=.02); M.box('gild', (sx*1.55,L-.54,1.55), (.26,.07,.34), bevel=.02)
    beam(M, 'leather', [(-2.2,L-.14,3.88),(2.2,L-.14,3.88)], .34, .36)
    for sx in (-1,1): beam(M, 'gild', [(sx*.68,L-.08,4.28),(sx*.68,L-.08,5.32)], .14, .14, (0,1,0))
    for z in (4.30,5.30): beam(M, 'gild', [(-.75,L-.08,z),(.75,L-.08,z)], .16, .14)
    for y in (-4.5,-1.5,1.5,4.5): beam(M, 'leather', [(-at(y,.62,.2).x,y,at(y,.62,.2).z),(at(y,.62,.2).x,y,at(y,.62,.2).z)], .22, .26)   # tie beams. The dove sits on the one before the window
    Y = (4.55,1.95,-.65,-3.25)   # stalls, from the door aft: odd to starboard, even to port
    for sx in (-1,1):
        for k in range(5):
            y = Y[0]+1.3-2.6*k; beam(M, 'leather', [(sx*2.45,y,0),(sx*2.45,y,1.75)], .20, .20, (0,1,0)); M.ball('gild', (sx*2.45,y,1.84), .13, seg=8); [beam(M, ('tawny','fawn','tawny')[q], [(sx*2.5,y,.28+.36*q),(sx*4.55,y,.28+.36*q)], .08, .31) for q in range(3)]
        for k, y in enumerate(Y):
            beam(M, 'fawn', [(sx*2.45,y-1.2,.13),(sx*2.45,y+1.2,.13)], .12, .26); M.lathe('tawny', (sx*3.45,y,-.02), [(1.12,0),(1.0,.10),(.72,.17),(.35,.20),(.02,.21)], 14, wild=.10, grain=2.); point('stall%d' % (2*k+(1 if sx > 0 else 2)), (sx*3.45,y,.16), (-sx,0,0))
            for q in range(15): a = rng.uniform(0, tau); r = rng.uniform(.3,1.12); p = Vector((sx*3.45+r*cos(a)*.85, y+r*sin(a), .20-.12*r)); d = Vector((rng.uniform(-1,1),rng.uniform(-1,1),rng.uniform(-.05,.35))).normalized(); M.tube('wool' if q % 3 else 'tawny', [p, p+d*.17+Vector((0,0,.04)), p+d*.34], .014, 3)
    for sx in (1,-1):
        for k, y in enumerate((3.25,.65,-1.95,-4.55)): p = (sx*1.90,y,0); bench(M, p); point('seat%d' % (2*k+(1 if sx > 0 else 2)), p, (-sx,.45,0))
    for q in range(46): p = Vector((rng.uniform(-1.6,1.6), rng.uniform(-6.5,6.8), .012)); a = rng.uniform(0, tau); d = Vector((cos(a), sin(a), 0)); M.tube('wool' if q % 3 else 'tawny', [p, p+d*.15+Vector((0,0,.02)), p+d*.30], .012, 3)
    [M.lathe('concrete', (sx*(4.0-.1*k),-6.2-.5*(k % 2),0), [(.18,0),(.28,.25),(.30,.50),(.18,.76),(.24,.84),(.02,.80)], 14) for sx, k in ((-1,0),(-1,1),(1,0))]; coil(M, (3.4,-6.4,0), .5)
    for i, y in enumerate((3.0,-3.0)):   # they hang from the ridge and sway about it
        h = Vector((0,y,H-.54)); M.part('lantern%d' % (i+1), h); f = Vector((0,y,3.15)); M.tube('leather', [h, h.lerp(f, .5), f+Vector((0,0,.40))], .022, 6); ring_(M, 'gild', h+Vector((0,0,-.05)), (1,0,0), .08, .02, 12, 5); lamp_(M, f, .15); point('flame%d' % (i+1), f)
    M.part('door', (0,L+.05,.02))   # hinged at the sill, it falls outward
    for k in range(6): x0 = -1.12+.568*k; beam(M, ('tawny','fawn','tawny','leather','tawny','fawn')[k], [(x0,L+.06,.02),(x0,L+.06,3.70)], .555, .12, (0,-1,0))
    for z in (.55,2.85): beam(M, 'leather', [(-1.62,L-.05,z),(1.62,L-.05,z)], .30, .12, (0,-1,0)); [M.ball('gild', (-1.12+.568*k,L-.12,z), .06, (1,.6,1), 6) for k in range(6)]
    beam(M, 'leather', [(-1.45,L-.05,.72),(1.45,L-.05,2.68)], .26, .11, (0,-1,0))
    M.part('bar', (0,L-.42,1.74)); beam(M, 'twig', [(-2.05,L-.42,1.76),(2.05,L-.42,1.76)], .20, .22); [M.box('gild', (sx*1.98,L-.42,1.62), (.16,.26,.28), bevel=.02) for sx in (-1,1)]
    for i, sx in enumerate((1,-1)): M.part('shutter%d' % (i+1), (sx*.62,L+.03,4.8)); [beam(M, ('fawn','tawny')[k], [(sx*(.155+.31*k),L+.04,4.36),(sx*(.155+.31*k),L+.04,5.24)], .30, .06, (0,-1,0)) for k in (0,1)]; [beam(M, 'gild', [(sx*.62,L-.01,z),(sx*.08,L-.01,z)], .07, .04, (0,-1,0)) for z in (4.55,5.05)]
    M.part('light', (0,0,H-.4))   # not there until the rain ends: the line of day under the ridge
    for sx in (-1,1): beam(M, 'holy', [(sx*.40,-L+.2,H-.42),(sx*.40,L-.2,H-.42)], .16, .05)
    M.part('day', (0,L+.6,3.0)); flat(M, 'holy', [[Vector(p) for p in ((-6,L+.9,-1),(6,L+.9,-1),(6,L+.9,7.5),(-6,L+.9,7.5))]])   # nor this: what lies behind the window and the door
    point('window', (0,L,4.8), (0,-1,0)); t = at(4.5,.62,.2); point('perch', (.55,4.5,t.z+.13), (-.3,-1,0))
@model
def flood_table(M):
    """It stands by the tree when all is done: a worn slab on two stones, some lines nobody can read, and a groove in which the water stands."""
    M.fine = .22; M.floor = .5; g = random.Random(3); X, Y, Z = 1.25, .68, .56
    for s in (-1,1): bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1); [setattr(v, 'co', Vector((s*.72+v.co.x*.33*(1+.22*noise.noise(v.co*1.7+Vector((s,3,1)))), v.co.y*.50*(1+.22*noise.noise(v.co*1.5+Vector((2,s,1)))), max(-.25, min(Z-.12, .14+v.co.z*.52))))) for v in bm.verts]; put(M, 'rock', bm)
    R = lambda i: [(sx*(X-i)+(-sx*c if q else 0), sy*(Y-i)+(0 if q else -sy*c)) for c in [.16*(1-i*1.6)] for sx, sy, o in ((1,1,0),(-1,1,1),(-1,-1,0),(1,-1,1)) for q in ((o, 1-o))]; w = lambda k, i: .018*noise.noise(Vector((k*1.7, i*3., 5.)))
    P = [(.05,Z-.20),(0,Z-.17),(0,Z-.02),(.02,Z),(.115,Z),(.125,Z-.055),(.185,Z-.055),(.195,Z)]; bm = bmesh.new(); V = [[bm.verts.new((x+w(k, 1)*(i < .1), y+w(k, 2)*(i < .1), z+.4*w(k, 3)*(i < .1))) for k, (x, y) in enumerate(R(i))] for i, z in P]
    for a, b in zip(V, V[1:]): [bm.faces.new((a[k], a[(k+1) % 8], b[(k+1) % 8], b[k])) for k in range(8)]
    bm.faces.new(V[-1]); bm.faces.new(V[0][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'stone', bm, False)
    M.part('water', (0,0,Z)); bm = bmesh.new(); A, B = ([bm.verts.new((x, y, Z-.018)) for x, y in R(i)] for i in (.117,.193)); [bm.faces.new((A[k], A[(k+1) % 8], B[(k+1) % 8], B[k])) for k in range(8)]; bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.z < 0]; put(M, 'water', bm); M.cur = M.parts['body']
    for j in range(5):   # writing that rain has worn: short strokes, no letters
        y = .28-.14*j; x = -.88+g.uniform(0,.05); end = .88-(g.uniform(.3,.7) if j in (2,4) else 0)
        while x < end:
            if g.random() < .80: k = g.randrange(4); h = .032*g.uniform(.7,1.1); T = [[(-.026,0),(-.012,h*.45),(0,0),(.012,-h*.45),(.026,0)], [(.020*cos(q),h*.55*sin(q)) for q in (.6,1.5,2.4,3.3,4.2,5.1)], [(-.024,h*.5),(-.010,-h*.4),(.010,-h*.4),(.024,h*.5)], [(-.024,-h*.35),(0,h*.35),(.024,-h*.35)]][k]; beam(M, 'hull2', [(x+a, y+b, Z+.001) for a, b in T], .011, .005); k == 2 and M.ball('hull2', (x,y+h*.35,Z), .008, (1,1,.4), 6)
            x += g.uniform(.055,.085)
    for x, y, r in ((-1.02,.62,.10),(.95,-.58,.09),(-.5,-.66,.07)): M.ball('stem', (x,y,Z-.10), r, (1.3,.8,.7), 10)   # moss
@model
def hatch(M):
    """Where streams run into the ark, one at the middle of each long side, half under the turn of the hull. The game never turns it, so all four sides are the same."""
    M.fine = .9; M.floor = .4; M.box('dusk', (0,0,-.3), (3.86,3.86,.52), bevel=.03); M.box('leather', (0,0,.18), (3.5,3.5,1.24), bevel=0); w = 3.92/6
    for k in range(6): M.box(HONEY[k], (-1.96+w*(k+.5),0,1.42), (w-.03,3.92,.10), bevel=.015)
    for a in range(4):
        Q = Matrix.Rotation(a*pi/2, 3, 'Z'); r = a*90; q = lambda *p: Q @ Vector(p); M.box('leather', q(1.80,1.80,.1), (.34,.34,1.34), rot=(0,0,r), bevel=.03); M.ball('gild', q(1.80,1.80,1.56), .15, seg=10); beam(M, 'gild', [q(-1.97,1.97,1.42), q(1.97,1.97,1.42)], .08, .22); arch(M, 'gild', q(0,1.84,.16), 1.5, 1.14, .22, .13, r, 8); M.box('pit', q(0,1.78,.18), (1.46,.05,1.0), rot=(0,0,r), bevel=0)
        for s in (-1,1): [beam(M, HONEY[k], [q(s*.92,1.80,.36+.36*k), q(s*1.70,1.80,.36+.36*k)], .10, .33) for k in range(3)]
        for k in range(5): f = lambda u, v, k=k: q(-.72+1.44*(k+u)/5, 1.86+.04*sin(u*pi)+.05*v, 1.16-.12*abs(k+u-2.5)/2.5-.48*v); sheet(M, 'sail' if k % 2 == 0 else 'white', f, 2, 2, .015)
@model
def dove_leaf(M):
    """The dove that came back in the evening (Genesis 8:11). `wing_l` and `wing_r` are for flying, `rest` has both folded and takes their place when it sits."""
    import sculpt as S; M.fine = 9; M.floor = .72; M.grime = .2; k = 1.35; V = lambda x, y, z: (x*k, y*k, z*k); c = Vector(V(0,.108,.176))
    body = lambda P: S.smin(S.smin(S.ball(P, V(0,.022,.105), V(.050,.074,.054)), S.rod(P, V(0,-.01,.108), V(0,-.092,.116), .040*k, .016*k), .04*k), S.rod(P, V(0,.045,.120), V(0,.098,.168), .040*k, .025*k), .025*k)
    S.carve(M, 'band', body, V(-.08,-.14,.03), V(.08,.16,.21), .0056, 1300); face = lambda P: S.ball(P, c, V(.028,.034,.028)); S.carve(M, 'band', face, tuple(c-Vector((.06,.06,.06))), tuple(c+Vector((.06,.06,.06))), .0045, 380)
    M.lathe('sail', c+Vector(V(0,.028,-.004)), [(.0085*k,0),(.0075*k,.009*k),(.0035*k,.020*k),(.0006*k,.026*k)], 10, rot=(-98,0,0)); eyes_(M, face, c.y+.012*k, c.z+.005*k, .0062*k, x=.3)
    for n, l, m, q in ((9,.135,'band',.0),(7,.095,'pearl',.006)):
        for j in range(n): a = (j/(n-1)-.5)*1.7; pad_(M, m, V(sin(a)*.012,-.082,.114+q+.0007*j), (sin(a)*.95,-cos(a),.06), (0,.1,1), l*k*(1-.08*abs(a)), .042*k, .005*k, .10, .06, .68, 7, 6)
    for s in (-1,1): [M.tube('sail', [V(s*.018,-.030,.060), V(s*.020,-.055,.052), V(s*.021+x*.010,-.080,.050+x*.002)], .0038*k, 5, .0024*k) for x in (-1,0,1)]   # its feet lie back
    t = c+Vector(V(0,.052,-.010)); K = [t+Vector(V(-.030,.004,.004)), t, t+Vector(V(.030,.010,-.004)), t+Vector(V(.062,.016,-.016)), t+Vector(V(.090,.018,-.034))]; M.tube('twig', K, .0030*k, 5, .0018*k)
    for p, d, l in ((K[4],(.8,.1,-.6),.062),(K[3],(.4,.3,.85),.058),(K[3],(.3,-.3,-.95),.056),(K[2],(.5,.5,.7),.050),(K[2],(.2,-.2,-1),.046)): pad_(M, 'stem', p, d, (0,1,.2), l*k, .021*k, .004*k, .75, .1, .5, 7, 6)
    M.ball('gild', K[2]+Vector(V(-.004,.004,-.014)), .0075*k, (1,1,1.25), 8)
    for name, s in (('wing_r',1),('wing_l',-1)):
        r = Vector(V(s*.034,.052,.128)); M.part(name, r); span = .300*k; arm = lambda q: r+Vector((s*span*.62*q, .055*k*sin(min(1, q*1.15)*pi*.8), .030*k*sin(q*pi*.7)))
        for n, l0, q0, up, m in ((10,.150,.02,.0,'band'),(8,.095,.02,.0055,'pearl'),(7,.055,.02,.0105,'band')):
            for j in range(n): u = j/(n-1); a = .10+1.28*u**1.7; pad_(M, m, arm(q0+u*.98)+Vector((0,0,(up+.0008*j)*k)), (s*sin(a),-cos(a),-.03), (0,.05,1), l0*k*(1+.42*sin(u*pi*.62)), (.050-.014*u)*k, .005*k, .12, .05, .62, 7, 6)
        limb(M, 'band', [arm(q/8) for q in range(9)], .0135*k, .0055*k, 8)
    M.part('rest', V(0,.05,.128))   # both wings folded, in place of the two when it sits
    for s in (-1,1):
        x, y, z = V(.040,.052,.116); L = .140*k; h = .056*k; o = Vector((s,.10,.22))
        for n, l0, w, up, m in ((5,1.,.26,.0,'pearl'),(4,.74,.26,.012,'band'),(4,.48,.28,.022,'pearl')):
            for j in range(n): u = j/(n-1); pad_(M, m, (s*(x+L*(up-.012*u)), y-.02*L-.10*L*u, z+h*(.42-.80*u)), (-s*.10,-1,-.20-.10*u), o, L*l0*(1-.30*u), L*w, L*.030, .25, 0, .60, 7, 6)
        S.carve(M, 'band', lambda P: S.ball(P, (s*(x+L*.012),y-L*.10,z-h*.02), (L*.085,L*.24,h*.62)), (s*x-L*.14,y-L*.40,z-h*.8), (s*x+L*.16,y+L*.22,z+h*.8), L*.034, 170)
def _jar(M, x, y, z, r, h, m, lean=(0,0,0)):
    M.lathe(m, (x,y,z), [(.02,0),(r*.42,0),(r*.52,.04),(r*.98,h*.40),(r,h*.52),(r*.78,h*.72),(r*.36,h*.84),(r*.36,h*.94),(r*.52,h),(.02,h)], 16, rot=lean)
@model
def harbour(M):
    """A quay of marble with its feet in the water, in front, +Y. "With silver, iron, tin, and lead, they traded in thy fairs" (Ezekiel 27:12): a light for those at sea, a crane,
    and an awning of blue and purple over what waits. The ship lies along it, 4.4 m before the front, see Factory.berth."""
    M.fine = 1.; M.floor = .4; rng = random.Random(11); plinth(M, 8, .42); Y = 6.75
    M.box('stone', (0,0,-3.6), (7.7,7.7,3.65), taper=(1.04,1.04), bevel=.10); [M.box('marble', (x,y,-3.6), (.5,.5,3.7), bevel=.05) for x in (-3.75,3.75) for y in (-3.75,-1.25,1.25,3.75)]   # it goes down to wherever the bank is
    # the pier: slabs on round piles, a coping of gold, steps down on one side
    M.box('marble', (0,5.35,.14), (7.6,2.9,.26), bevel=.05); M.box('sail', (0,5.35,-.02), (7.3,2.6,.18), bevel=.03); [M.box('gild', (0,y,.33), (7.62,.10,.10), bevel=.02) for y in (Y,)]; [M.box('stone', (-3.2+.92*k,5.30,.40), (.88,2.6,.03), bevel=.01) for k in range(8)]
    for x in (-3.3,-1.1,1.1,3.3):
        M.lathe('marble', (x,6.35,-4.2), [(.46,0),(.42,3.6),(.52,4.0),(.60,4.22),(.02,4.22)], 18); ring_(M, 'gild', (x,6.35,-.45), (0,0,1), .49, .04, 24, 6)
    for x in (-3.35,3.35): M.lathe('gild', (x,6.45,.40), [(.17,0),(.13,.10),(.11,.34),(.20,.44),(.20,.52),(.02,.58)], 14); M.tube('barkwhite', [(x+cos(a*.8)*.17,6.45+sin(a*.8)*.17,.52+a*.007) for a in range(24)], .035, 6)
    # the light: a slender tower whose fire stands in a lily
    x, y = -2.75, -2.65; M.lathe('marble', (x,y,.36), [(1.06,0),(1.04,.30),(.86,.42),(.74,.60),(.52,4.3),(.66,4.55),(.88,4.78),(.88,4.94),(.02,4.94)], 32); [ring_(M, 'gild', (x,y,z), (0,0,1), r, .04, 32, 6) for z, r in ((.80,.80),(4.86,.90))]
    for k in range(5): a = k*1.05+.5; z = 1.35+k*.62; r = .74-.055*(z-.96); M.box('glow', (x+cos(a)*r*.97,y+sin(a)*r*.97,z), (.10,.20,.42), rot=(0,0,math.degrees(a)), bevel=.03)
    for k in range(8): b = k*tau/8; petal(M, 'white' if k % 2 else 'sail', (x+cos(b)*.34,y+sin(b)*.34,5.28), (cos(b)*.7, sin(b)*.7, 1.1), (-cos(b), -sin(b), .8), 1.05, .56, .3, .8, .3, 6, 4, .02)
    M.lathe('gild', (x,y,5.24), [(.30,0),(.42,.10),(.46,.24),(.38,.26),(.02,.16)], 20); M.lathe('flame', (x,y,5.46), [(.02,0),(.22,.12),(.27,.32),(.17,.66),(.06,.95),(.01,1.12)], 14, lobes=5, depth=.12)
    # the crane: a leaning mast on a turning stone, a wheel, and a basket over the water
    c = Vector((2.55,3.05,.40)); M.lathe('marble', c, [(.62,0),(.60,.24),(.46,.32),(.02,.32)], 24); M.tube('leather', [c+Vector((0,0,.2)), c+Vector((0,.05,2.6)), c+Vector((0,.12,4.15))], .15, 10, .11); t = c+Vector((-.75,2.15,4.75)); M.tube('leather', [c+Vector((0,.05,2.35)), (c+Vector((0,.05,2.35))).lerp(t,.5)+Vector((0,0,.12)), t], .11, 9, .08)
    M.tube('barkwhite', [c+Vector((0,.12,4.10)), t], .025, 5); M.tube('barkwhite', [t, t+Vector((0,0,-2.55))], .025, 5); ring_(M, 'gild', t, (.94,.33,0), .20, .05, 20, 6); ring_(M, 'gild', c+Vector((.24,0,1.35)), (1,0,0), .42, .045, 26, 6); [M.tube('gild', [c+Vector((.24,0,1.35)), c+Vector((.24,cos(a)*.40,1.35+sin(a)*.40))], .02, 5) for a in (k*tau/6 for k in range(6))]
    b = t+Vector((0,0,-3.05)); M.lathe('copper', b, [(.02,0),(.30,0),(.42,.26),(.46,.40),(.40,.40),(.02,.34)], 18, lobes=18, depth=.03); [M.tube('barkwhite', [t+Vector((0,0,-2.5)), b+Vector((cos(a)*.42,sin(a)*.42,.38))], .015, 4) for a in (.4,2.5,4.6)]; [M.ball('rind' if k % 2 else 'gild', b+Vector((cos(k*2.4)*.2,sin(k*2.4)*.2,.40)), .12, seg=9) for k in range(5)]
    # the awning, striped blue and purple, higher towards the water
    X0, X1, Y0, Y1 = -1.35, 3.35, -3.35, .55; H = lambda u, v: Vector((X0+(X1-X0)*u, Y0+(Y1-Y0)*v, 2.55+.75*v-.26*sin(pi*v)*(.5+.5*sin(pi*u))-.08*sin(pi*u))); n = 9
    for k in range(n): m = ('cloth2','lilac')[k % 2]; sheet(M, m, lambda u, v: H((k+u)/n, v), 1, 8, .03); sheet(M, m, lambda u, v: H((k+u)/n, 1)+Vector((0,.03,-.34*v*(1-.5*abs(2*u-1)**2))), 5, 2, .025)
    for u, v in ((0,0),(1,0),(0,1),(1,1)): p = H(u, v); M.tube('gild', [(p.x,p.y,.34), p+Vector((0,0,.12))], .055, 9); M.ball('gild', p+Vector((0,0,.20)), .10, seg=10); M.lathe('marble', (p.x,p.y,.34), [(.20,0),(.18,.10),(.08,.16),(.02,.16)], 14)
    # what waits: jars, bales and chests
    for k in range(9): _jar(M, -.75+.46*(k % 5)+.23*(k // 5), -2.75+.44*(k // 5), .36, .20, .86+rng.uniform(-.05,.05), ('concrete','copper','sail')[k % 3])
    for q in ((2.35,-2.35,.36,.95,.70,.62,12,'quilt'),(2.45,-1.45,.36,.85,.75,.60,-7,'house'),(2.38,-1.95,.96,.80,.62,.52,30,'fawn')): M.box(q[7], q[:3], q[3:6], rot=(0,0,q[6]), taper=(.94,.94), bevel=.10); [M.box('leather', (q[0],q[1],q[2]-.005), (.07,q[4]*1.03,q[5]*1.02), rot=(0,0,q[6]), bevel=.01)]
    for x, y, r in ((-.55,-1.1,18),(.65,-.75,-12)): M.box('leather', (x,y,.36), (.95,.62,.46), rot=(0,0,r), bevel=.04); M.box('gild', (x,y,.36), (.12,.64,.48), rot=(0,0,r), bevel=.01); M.lathe('leather', (x,y,.82), [(.02,0)], 3) if 0 else None; M.box('leather', (x,y,.82), (.97,.64,.14), rot=(0,0,r), taper=(.94,.7), bevel=.05)
    # a balance to weigh by, on the way to the ship
    o = Vector((-1.55,3.0,.40)); M.lathe('marble', o, [(.36,0),(.33,.12),(.14,.20),(.11,.95),(.02,.95)], 18); M.tube('gild', [o+Vector((0,0,.9)), o+Vector((0,0,1.75))], .04, 8); M.tube('gild', [o+Vector((.72*k/4,0,1.66+.07*(1-(k/4)**2))) for k in range(-4,5)], .028, 7)
    for s in (-1,1): M.lathe('gild', o+Vector((s*.72,0,.98)), [(.02,0),(.20,.04),(.29,.12),(.27,.13),(.02,.05)], 18); [M.tube('gild', [o+Vector((s*.72,0,1.66)), o+Vector((s*.72+cos(a)*.27,sin(a)*.27,1.10))], .010, 4) for a in (0,2.1,4.2)]
@model
def tarshish(M):
    """A ship of Tarshish, its bow to -X, afloat with its waterline at 0. Round in the belly, a horse's head before and a tail of gold behind, one striped sail."""
    M.fine = .8; M.floor = .45; L = 4.6
    B = lambda t: 1.42*(1-abs(t)**2.8)+.05; K = lambda t: -.62+.95*abs(t)**3.2; G = lambda t: .78+1.25*abs(t)**2.7
    def S(t, u, o=0.): a = u*pi/2; return Vector((t*L, (B(t)+o)*sin(a)**.62, K(t)+(G(t)-K(t))*(1-cos(a))**1.05))
    N = 7
    for s in (-1,1):
        for k in range(N):
            a, b = k/N, (k+1.12)/N; m = ('leather','copper')[k % 2] if k < 5 else ('cloth2' if k == 5 else 'gild')
            sheet(M, m, lambda u, v: Vector((1,s,1))*0+Vector((S(2*u-1, min(1, a+(b-a)*v), .015*k).x, s*S(2*u-1, min(1, a+(b-a)*v), .05*(1-v)+.01*k).y, S(2*u-1, min(1, a+(b-a)*v)).z)), 26, 2, .05)
        M.tube('gild', [Vector((p.x, s*p.y, p.z+.03)) for p in (S(-1+i/13, 1, .03) for i in range(27))], .065, 8)
        for k in range(7): t = -.62+.2*k; p = S(t, .80, .10); M.lathe('gild' if k % 2 else 'white', (p.x, s*p.y, p.z+.02), [(.25,0),(.23,.03),(.09,.05),(.07,.10),(.01,.11)], 18, rot=(-s*82,0,0))   # shields along the side
        for k in range(5): p = S(-.5+.22*k, .66, .02); M.tube('barkwhite', [(p.x, s*p.y*.8, p.z+.12), (p.x+.35, s*(p.y+1.15), .02)], .035, 6); M.box('barkwhite', (p.x+.44, s*(p.y+1.42), -.12), (.10,.60,.03), rot=(s*14,0,-s*18), bevel=.01)
    n = 22; bm = bmesh.new(); g = [[bm.verts.new((t*L*.97, s*(B(t)-.03)*.99, .42+.55*abs(t)**2.7)) for s in (-1,0,1)] for t in (-1+2*i/n for i in range(n+1))]   # the deck
    for i in range(n): [bm.faces.new((g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1])) for j in (0,1)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'fawn', bm)
    # the bow: neck and head of a horse
    P = [Vector((-L*1.0,0,1.6)), Vector((-L-.30,0,2.25)), Vector((-L-.42,0,2.85)), Vector((-L-.30,0,3.35))]; M.tube('gild', [Vector((-L*.93,0,.55))]+P, .24, 12, .17); h = P[-1]; M.ball('gild', h+Vector((-.10,0,.05)), .25, (1.05,.8,.95), 16); M.tube('gild', [h+Vector((-.12,0,.05)), h+Vector((-.42,0,-.16)), h+Vector((-.66,0,-.36))], .19, 11, .11); M.ball('gild', h+Vector((-.68,0,-.38)), .125, seg=12)
    for s in (-1,1): M.tube('gild', [h+Vector((.02,s*.11,.22)), h+Vector((.03,s*.15,.50))], .055, 7, .01); M.ball('pupil', h+Vector((-.24,s*.17,.06)), .045, seg=8)
    for k in range(8): q = k/7; p = Vector((-L+.02+.10*sin(q*3),0,3.55-1.75*q)); M.box('sail', p, (.30,.09,.26), rot=(0,38,0), bevel=.03)
    # the stern: a tail that curls over whoever steers
    M.tube('gild', [Vector((L*.93,0,.6)), Vector((L*1.02,0,1.7)), Vector((L*1.06,0,2.5)), Vector((L*1.0,0,3.15)), Vector((L*.88,0,3.40)), Vector((L*.79,0,3.20)), Vector((L*.80,0,2.98))], .22, 12, .08); [petal(M, 'sail', (L*1.02,0,3.0), (.6+.2*k,0,.9-.5*k), (-.5,0,.8), .75, .30, .3, .5, .3, 5, 3, .03) for k in (0,1)]
    M.box('cloth2', (L*.72,0,.72), (1.25,1.15,.10), bevel=.02); [M.tube('gild', [(L*.72+x,y,.7),(L*.72+x,y,2.15)], .035, 6) for x in (-.55,.45) for y in (-.52,.52)]; sheet(M, 'lilac', lambda u, v: Vector((L*.72-.68+1.26*u, -.64+1.28*v, 2.16+.30*sin(pi*v))), 6, 10, .03)
    for s in (-1,1): M.tube('barkwhite', [(L*.80,s*.72,1.75),(L*.98,s*1.0,.3),(L*1.06,s*1.12,-.55)], .05, 7); M.box('barkwhite', (L*1.05,s*1.10,-.70), (.34,.05,.62), rot=(0,-12,0), bevel=.02)
    # mast, yard and a striped sail full of wind
    m = Vector((-.35,0,.4)); M.tube('leather', [m, m+Vector((0,0,5.3))], .12, 10, .08); M.ball('gild', m+Vector((0,0,5.42)), .15, seg=12); M.tube('leather', [m+Vector((-.05,-2.35,4.75)), m+Vector((-.12,0,4.95)), m+Vector((-.05,2.35,4.75))], .075, 8); n = 8
    for k in range(n): sheet(M, 'sail' if k % 2 else 'white', lambda u, v: m+Vector((-.16-.95*sin(pi*min(1,v*1.02))**.8*(.45+.55*sin(pi*(k+u)/n)), (-2.25+4.5*(k+u)/n)*(1-.08*v), 4.72+.18*sin(pi*(k+u)/n)-3.05*v)), 3, 12, .03)
    ring_(M, 'gild', m+Vector((-1.10,0,3.28)), (1,0,.05), .52, .05, 28, 6); [M.tube('gild', [m+Vector((-1.10,cos(a)*.56,3.28+sin(a)*.56)), m+Vector((-1.04,cos(a)*.80,3.28+sin(a)*.80))], .03, 5) for a in (k*tau/10 for k in range(10))]
    for s in (-1,1): [M.tube('barkwhite', [m+Vector((0,0,5.0)), (x,s*(B(x/L)-.02),G(x/L))], .018, 4) for x in (-1.6,.9)]; M.tube('barkwhite', [m+Vector((-.2,s*2.05,1.70)), (.9,s*1.25,1.0)], .016, 4)
    M.tube('barkwhite', [m+Vector((0,0,5.2)), (-L+.1,0,1.9)], .02, 4); M.tube('barkwhite', [m+Vector((0,0,5.2)), (L*.95,0,1.6)], .02, 4)
    M.part('goods', (0,0,.42))   # only there while it carries something
    for k in range(8): _jar(M, .35+.42*(k % 4), -.55+.45*(k // 4)+.1*(k % 2), .44, .19, .80, ('concrete','copper')[k % 2])
    for q in ((-1.55,-.35,.44,.8,.62,.5,10,'quilt'),(-1.50,.42,.44,.78,.6,.5,-8,'house'),(2.05,.45,.46,.5,.6,.44,5,'leather')): M.box(q[7], q[:3], q[3:6], rot=(0,0,q[6]), taper=(.94,.94), bevel=.08); M.box('leather' if q[7] != 'leather' else 'gild', (q[0],q[1],q[2]-.005), (.07,q[4]*1.03,q[5]*1.02), rot=(0,0,q[6]), bevel=.01)
# ---------------------------------------------------------------- the made birds, flown by beating their wings
# Ribs of gopher wood, linen, silver and gold. Front +Y, soles at 0. Each wing is two stiff parts, `arm` and `hand`, whose hinges are the shoulder and the wrist. In the
# plane of the wing they swing back (stoop, folded), about the length of the bird they beat, and folded they hang down along the flank, so every feather always points aft.
def through(K):
    """A curve through [(y, a, b, ...)] without overshoot. -> f(y) = [a, b, ...]"""
    n = len(K); D = [[(b[c]-a[c])/(b[0]-a[0]) for c in range(1, len(a))] for a, b in zip(K, K[1:])]; T = [[(D[max(i-1,0)][c]+D[min(i,n-2)][c])/2 if D[max(i-1,0)][c]*D[min(i,n-2)][c] > 0 else 0. for c in range(len(D[0]))] for i in range(n)]
    def f(y):
        i = 0; y = min(max(y, K[0][0]), K[-1][0])
        while i < n-2 and y > K[i+1][0]: i += 1
        a, b = K[i], K[i+1]; h = b[0]-a[0]; t = (y-a[0])/h; return [(1+2*t)*(1-t)**2*a[c+1]+t*(1-t)**2*h*T[i][c]+t*t*(3-2*t)*b[c+1]+t*t*(t-1)*h*T[i+1][c] for c in range(len(D[0]))]
    return f
def barrel(K):
    """A body: K = [(y, half width, up, down, middle)]. -> B(y, a) with a from 0 to 1 round it, 0 to the right, .25 on top"""
    f = through(K)
    def B(y, a): w, u, d, z = f(y); return Vector((cos(a*tau)*w, y, z+sin(a*tau)*(u if a % 1 < .5 else d)))
    return B
def shell(M, m, B, Y, n=26):
    """The skin of a barrel between the heights in Y."""
    bm = bmesh.new(); V = [[bm.verts.new(B(y, j/n)) for j in range(n)] for y in Y]; [bm.faces.new((V[i][j], V[i][(j+1)%n], V[i+1][(j+1)%n], V[i+1][j])) for i in range(len(Y)-1) for j in range(n)]; bm.faces.new(V[0]); bm.faces.new(V[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
def around(B, y, a, e=.012): t = B(y, a+e)-B(y, a-e); l = B(y+e*3, a)-B(y-e*3, a); n = t.cross(l).normalized(); return -n   # the way the skin looks there
def rib(M, m, B, y, a0, a1, w, h, n=18, lean=0.):
    """A rib of wood or gold bent round the skin."""
    A = [a0+(a1-a0)*i/n for i in range(n+1)]; at = lambda a: y+lean*(1-abs(2*(a-a0)/(a1-a0)-1)); beam(M, m, [B(at(a), a)+around(B, at(a), a)*h*.22 for a in A], w, h, [around(B, at(a), a) for a in A])
def quill(G, m, edge, p, d, up, l, w, bend=0., slim=1., roll=0., thick=.10, rim=.17, seg=4, start=.34):
    """One feather, closed all round, into the meshes G. edge: the material of its rim, None: of one piece. slim: how wide it is left beyond the notch, as the fingers of an eagle. bend: how far
    its end leans to `up`, for its length. roll: which of its edges lies on top of its neighbour."""
    d = Vector(d).normalized(); up = Vector(up); up = (up-d*up.dot(d)).normalized(); x = d.cross(up); r = math.radians(roll); x, up = x*cos(r)+up*sin(r), up*cos(r)-x*sin(r); p = Vector(p); t = w*thick; R = []; U = [q/seg for q in range(seg)]+[1-.40/seg, 1.]
    for u in U:
        g = start+(1-start)*sin(min(1, u/.42)*pi/2); g *= 1-(1-slim)*ease(.42, .72, u); end = 1.35*w/l*(slim if slim < 1 else 1); g *= math.sqrt(max(.05, 1-max(0, (u-1+end)/end)**2.2)); c = p+d*l*u+up*bend*l*u*u; k = 1-rim/max(slim, .5) if edge else 0; h = t*(1-.82*u**1.6)
        ring_ = [(-1,0)]+([(-k,.62)] if edge else [])+[(0,1)]+([(k,.62)] if edge else [])+[(1,0)]+([(k,-.40)] if edge else [])+[(0,-.62)]+([(-k,-.40)] if edge else []); R.append((c, [c+x*a*w*.5*g+up*b*h for a, b in ring_]))
    n = len(R[0][1]); A = G.setdefault(m, bmesh.new()); E = G.setdefault(edge, bmesh.new()) if edge else A; keep = {}
    def v(bm, i, j): q = (id(bm), i, j); keep[q] = keep.get(q) or bm.verts.new(R[i][1][j]); return keep[q]
    last = len(R)-1
    for i in range(last):
        for j in range(n): gold = edge and (j in (0,3,4,7) or i >= last-1); bm = E if gold else A; bm.faces.new([v(bm, *q) for q in ((i,j),(i,(j+1)%n),(i+1,(j+1)%n),(i+1,j))])
    A.faces.new([A.verts.new(q) for q in R[0][1][::-1]]) if edge else A.faces.new([v(A, 0, j) for j in range(n)][::-1]); E.faces.new([v(E, last, j) for j in range(n)])
def ease(a, b, x): t = min(max((x-a)/(b-a), 0), 1); return t*t*(3-2*t)
def shed(M, G):
    for m, bm in G.items(): put(M, m, bm)
def fan(t, a, b): return a+(b-a)*t
def arm_(M, s, R, W, n, chord, turn, main, rows, wood, r, under='band', bow=.10, arch=.06, edge='gild'):
    """The inner half of a wing, from the shoulder R to the wrist W: a spar with feathers behind it. chord, turn: length of the feathers and how far they point outwards, at the shoulder and at the wrist.
    rows: (material, share of the length, how many, lift, rim) that cover the quills."""
    M.part('arm'+('R' if s > 0 else 'L'), R); R, W = Vector(R), Vector(W); L = (W-R).length; Z = Vector((0,0,1)); A = lambda t: R.lerp(W, t)+Vector((0,bow*sin(t*pi),arch*sin(t*pi)))*L*.5; D = lambda t, k=1.: Vector((s*sin(math.radians(fan(t, *turn))),-cos(math.radians(fan(t, *turn))),-.05*k)); G = {}
    for j in range(n): t = (j+.55)/n; quill(G, main, edge, A(t)-Z*r*.2, D(t), Z, fan(t, *chord), L/n*1.75, -.055, roll=-s*6, thick=.075)
    for m, k, c, up, e in rows:
        for j in range(c): t = (j+.5)/c; quill(G, m, e, A(t)+Z*r*up, D(t), Z, fan(t, *chord)*k, L/c*1.70, -.10, roll=-s*7, thick=.09, seg=3)
    for j in range(n//2): t = (j+.5)/(n//2); quill(G, under, None, A(t)-Z*r*.75, D(t), -Z, fan(t, *chord)*.46, L/(n//2)*1.5, .02, roll=s*5, thick=.06, seg=3)
    shed(M, G); M.tube(wood, [A(q/8) for q in range(9)], r, 10, r*.80)
    for t in (.10,.36,.64,.90): d = (A(t+.02)-A(t-.02)).normalized(); M.tube('gild', [A(t)-d*r*.30, A(t)+d*r*.30], r*1.18, 10)
    for t in (.20,.45,.70,.93): l = fan(t, *chord); p = A(t)-Z*r*.9; M.tube(wood, [p, p+D(t)*l*.30-Z*r*.35, p+D(t)*l*.66-Z*r*.15], r*.34, 6, r*.16)
def hand_(M, s, W, reach, n, long, turn, w, main, rows, wood, r, slim=1., lift=0., under='band', edge='gild'):
    """The outer half, from the wrist on: quills that open like fingers. long: length at the wrist and at the tip."""
    M.part('hand'+('R' if s > 0 else 'L'), W); W = Vector(W); Z = Vector((0,0,1)); a = math.radians(turn[1]-6); H = lambda t: W+Vector((s*sin(a),-cos(a),.02))*reach*t; G = {}; T = lambda u: math.radians(fan(u**.82, *turn)); D = lambda u: Vector((s*sin(T(u)),-cos(T(u)),-.05*(1-u)))
    for j in range(n): u = j/(n-1); l = fan(ease(-.1, .95, u), *long)*(1-.10*max(0, (u-.88)/.12)); quill(G, main, edge, H(u)-Z*r*(.55-.25*u), D(u), Z, l, w*(1.15-.35*u), lift*u*u-.045*(1-u), fan(ease(.15, .55, u), 1., slim), roll=-s*(6-2*u), thick=.075, seg=6 if slim < 1 else 5)
    for m, k, c, up, e in rows:
        for j in range(c): u = (j+.3)/c; quill(G, m, e, H(u)+Z*r*(up*(.45+.55*u)-.45), D(u), Z, fan(ease(0, .9, u), *long)*k, w*(1.15-.30*u)*n/c*.92, -.08, roll=-s*6, thick=.09, seg=3)
    for j in range(n//2): u = (j+.5)/(n//2); quill(G, under, None, H(u)-Z*r*.95, D(u), -Z, fan(ease(0, .8, u), *long)*.40, w*1.5, .02, roll=s*5, thick=.06, seg=3)
    shed(M, G); M.ball(wood, W, r*1.12, seg=12); M.tube(wood, [H(q/5) for q in range(6)], r*.82, 10, r*.42); M.tube('gild', [H(.30), H(.38)], r*.90, 10); M.tube('gild', [H(.80), H(.88)], r*.66, 10)
    for u in (.28,.55,.80): p = H(u)-Z*r*.7; M.tube(wood, [p, p+D(u)*long[0]*.55-Z*r*.2], r*.30, 6, r*.14)
def tail_(M, at, n, long, w, spread, up, mats, edge, wood, r, cover, notch=.10):
    """A fan. The feather in the middle lies on top."""
    M.part('tail', at); at = Vector(at); G = {}; Z = Vector((0,0,1))
    for j in range(n): q = 2*j/(n-1)-1; a = math.radians(spread)*q; quill(G, mats[j % len(mats)], edge, at+Vector((q*r*1.3,-.02,-abs(q)*r*.9)), (sin(a),-cos(a),up), Z, long*(1-notch*abs(q)**1.5), w, -.04, roll=(7 if q > .01 else -7 if q < -.01 else 0), thick=.075)
    for m, k, c, h, e in cover:
        for j in range(c): q = 2*(j+.5)/c-1; a = math.radians(spread)*q*.86; quill(G, m, e, at+Vector((q*r*1.2,.02,h*r-abs(q)*r*.7)), (sin(a),-cos(a),up), Z, long*k, w*1.12, -.05, roll=(7 if q > 0 else -7), thick=.09, seg=3)
    for j in range(5): q = (j-2)/2.; a = math.radians(spread)*q*.8; M.tube(wood, [at+Vector((q*r,0,-r*.9)), at+Vector((q*r+sin(a)*long*.55,-cos(a)*long*.55,up*long*.55-r*.55))], r*.20, 6, r*.10)
    shed(M, G)
def plumage(M, B, rows, skip, thick=.07):
    """Feathers over a barrel, tail first. rows: (y, how many round it, length, width, material, rim)"""
    G = {}
    for i, (y, m, l, w, mat, e) in enumerate(rows):
        for j in range(m):
            a = ((j+.5*(i % 2))/m+.25) % 1
            if skip(y, a): continue
            n = around(B, y, a); d = (B(y-.35*l, a)-B(y, a)).normalized(); quill(G, mat, e, B(y, a)+n*w*.02, d+n*.035, n, l, w, -.075, thick=thick, seg=3)
    shed(M, G)
def toe(M, m, P, r, claw, r1, seg=6):
    """A toe through P, its claw through the points of claw."""
    P = spline([Vector(p) for p in P], 3); M.tube(m, P, r, seg, r*.80); C = spline([P[-1]]+[Vector(p) for p in claw], 2); M.tube('gild', C, r1, seg, r1*.10); M.ball(m, P[-1], r*.86, seg=8)
def saddle(M, B, y, z, w, l, cloth, rear=True):
    """A seat for one on a barrel, y, z: middle of the cushion's top. cloth: how far the blanket under it reaches: (from y, to y, how far down on both sides)"""
    y0, y1, a0 = cloth; n = 12; k = 4
    for m, o, e in (('gild',.030,.035),('sail',.052,0.)):   # a gold hem looks out under it
        bm = bmesh.new(); at = lambda i, j: (lambda y_, a: B(y_, a)+around(B, y_, a)*o)(y0-e+(y1-y0+2*e)*j/k, .25-a0-e*.25+(2*a0+e*.5)*i/n); V = [[bm.verts.new(at(i, j)) for j in range(k+1)] for i in range(n+1)]; [bm.faces.new((V[i][j], V[i][j+1], V[i+1][j+1], V[i+1][j])) for i in range(n) for j in range(k)]; put(M, m, bm)
    b = B(y, .25).z-.04; h = z-.14-b; f = lambda u, v: [Vector((sx*w*.5*q, y+sy*l*.5*q, b+h*v)) for sx, sy, q in ((x, y_, 1.42-.80*v+.42*v*v) for x, y_ in ((cos(a)*(abs(cos(a))+abs(sin(a)))**.55, sin(a)*(abs(cos(a))+abs(sin(a)))**.55) for a in [k_*tau/20 for k_ in range(20)]))]   # a soft foot, square and round at once
    bm = bmesh.new(); V = [[bm.verts.new(p) for p in f(0, v)] for v in (0,.12,.35,.62,.85,1)]; [bm.faces.new((a_[i], a_[(i+1)%20], b_[(i+1)%20], b_[i])) for a_, b_ in zip(V, V[1:]) for i in range(20)]; bm.faces.new(V[0][::-1]); bm.faces.new(V[-1]); put(M, 'wool', bm); [M.tube('gild', f(0, v)+f(0, v)[:1], r, 5) for v, r in ((.10,.022),(.97,.030))]
    M.box('sail', (0,y,z-.14), (w,l,.14), taper=(.84,.86), bevel=.055)
    if rear: G = {}; [quill(G, 'white', 'gild', (q*w*.20,y-l*.46-.02*(1-abs(q)),z-.14), (q*.24,-.30,1), (0,1,.30), .60-.10*abs(q), w*.40, -.04, roll=-q*6, thick=.12, seg=4) for q in (-2,2,-1,1,0)]; shed(M, G)   # and feathers to lean on
def yoke(M, y, z, foot, w, cord):
    """What the pilot holds: a small yoke of wood on a post, cords of gold from its ends to the neck."""
    M.tube('wool', [foot, (0,y+.03,z-.16), (0,y,z)], .038, 8, .030); K = spline([Vector((q*w,y-.02*(1-abs(q)),z+h)) for q, h in ((-1,.03),(-.72,.05),(-.36,-.01),(0,.03),(.36,-.01),(.72,.05),(1,.03))], 3); M.tube('wool', K, .030, 8); M.ball('gild', (0,y,z+.02), .05, seg=10)
    for s in (-1,1): M.ball('gild', (s*w,y,z+.03), .042, seg=8); M.tube('gild', [(s*w*.72,y,z+.05), (s*w*.90,(y+cord[1])*.5,(z+cord[2])*.5-.10), (s*cord[0],cord[1],cord[2])], .016, 5)
def eyes2(M, fun, y, z, r, x=.3):
    """Eyes of gold in a thin ring, with a point of light."""
    for s in (-1, 1): p, n = on_skin(fun, (s*2,y+x,z), (-s,-x*.5,0)); M.ball('eye', p-n*r*.45, r, seg=14); rot = toward(n); M.lathe('gild', p, [(r*.86,-r*.25),(r*1.12,-r*.1),(r*1.16,r*.12),(r*.98,r*.20),(r*.86,-r*.25)], 14, rot=rot); M.ball('pit', p+n*r*.30, r*.42, (1,1,.55), 10, rot); M.ball('pearl', p+n*r*.50+Vector((0,.12*r,r*.36)), r*.17, seg=6)
WOOD = 'wool'
@model
def dove(M):
    """"The wings of a dove covered with silver, and her feathers with yellow gold" (Psalm 68:13)."""
    import sculpt as S; M.fine = 9; M.floor = .56; M.grime = .4; B = barrel([(-1.80,.10,.08,.08,2.02),(-1.40,.34,.26,.26,1.97),(-.75,.62,.52,.54,1.86),(0,.77,.66,.78,1.79),(.60,.77,.61,.86,1.78),(1.10,.64,.55,.76,1.84),(1.45,.42,.42,.50,1.95),(1.64,.12,.12,.14,2.02)])
    shell(M, 'band', B, [-1.80,-1.6,-1.4,-1.1,-.8,-.5,-.2,.1,.4,.7,.95,1.15,1.32,1.46,1.56,1.64]); M.cur = M.parts['body']
    for y in (-.95,-.45,.05,.55,1.02): rib(M, WOOD, B, y, .53, .97, .075, .05)
    rib(M, 'gild', B, 1.30, 0, 1, .06, .05, 28)
    low = lambda y, a: .56 < a < .94 or -.34 < y < 1.0 and abs(a-.25) < .155
    plumage(M, B, [(-1.42,10,.62,.33,'white',None),(-1.10,13,.62,.36,'steel',None),(-.78,15,.62,.38,'white',None),(-.45,17,.62,.38,'steel',None),(-.10,18,.62,.38,'white',None),(.25,18,.62,.38,'steel',None),(.60,18,.60,.38,'white',None),(.92,16,.56,.35,'steel',None),(1.20,14,.48,.30,'white','gild')], low)
    saddle(M, B, .12, 2.88, .44, .50, (-.20,.92,.15)); M.box(WOOD, (0,.60,2.36), (.46,.36,.05), bevel=.015); [M.box('gild', (x,.60,2.405), (.05,.30,.02), bevel=.006) for x in (-.15,0,.15)]
    yoke(M, .72, 3.24, (0,.98,2.36), .27, (.30,1.42,2.50))
    G = {}; [quill(G, m, e, (s*x,y,z), (s*q,-1,-.16), (s*.45,0,1), l, .30, -.10, roll=-s*8, seg=5) for s in (-1,1) for x, y, z, q, l, m, e in ((.56,.40,2.31,.55,1.06,'white','gild'),(.60,.52,2.30,.36,.74,'steel',None),(.50,.62,2.36,.26,.58,'white',None))]; shed(M, G)   # they hide the root of the wing
    N = Vector((0,1.18,2.12)); M.part('head', N); c = Vector((0,2.10,2.64)); neck = lambda P: S.smin(S.curve(P, [(0,1.10,2.06),(0,1.55,2.34),(0,2.0,2.62)], [.52,.38,.32]), S.ball(P, c, (.36,.42,.355)), .22); S.carve(M, 'pearl', neck, (-.7,.4,1.4), (.7,2.8,3.2), .035, 1500)
    G = {}   # a ruff of silver over the joint, its hem of gold
    for i, (y, m, l) in enumerate(((1.42,15,.44),(1.62,14,.40),(1.80,12,.34))):
        for j in range(m): a = (j+.5*(i % 2))/m*tau; ax = Vector((0,.62,.42)).normalized(); u = Vector((0,-ax.z,ax.y)); o = Vector((1,0,0))*cos(a)+u*sin(a); q = Vector((0,y,2.06+(y-1.10)*.62)); p, n = on_skin(neck, q+o*1.2, -o); quill(G, ('steel','white','lilac')[i], 'gild' if i == 0 else None, p, -ax+n*.10, n, l, .27, -.06, thick=.07, seg=3)
    shed(M, G); eyes2(M, neck, 2.30, 2.74, .088); M.tube('sail', [(0,2.48,2.62),(0,2.66,2.59),(0,2.80,2.53),(0,2.88,2.46)], .115, 10, .030); M.ball('white', (0,2.53,2.68), .085, (1,1.1,.7), 10)
    M.tube('twig', [(-.34,2.70,2.50),(-.10,2.74,2.53),(.12,2.74,2.52),(.52,2.66,2.42)], .022, 6, .012)   # a leaf of olive, plucked off (Genesis 8:11)
    for p, d in (((-.30,2.70,2.50),(-1,.15,.25)),((-.20,2.72,2.52),(-.5,.7,-.5)),((.20,2.73,2.51),(.4,.8,.5)),((.30,2.71,2.48),(.5,.3,-.8)),((.42,2.69,2.45),(.8,.6,.35)),((.50,2.66,2.42),(1,-.2,-.35))): pad_(M, 'stem', p, d, (0,.4,1), .34, .125, .022, .55, .05, n=7, k=6)
    tail_(M, (0,-1.52,2.02), 11, 1.62, .50, 46, .10, ('pearl',), 'gild', WOOD, .16, (('steel',.62,8,.35,None),('white',.36,7,.62,None)))
    for s in (-1,1):
        R, W = (s*.60,.62,2.30), (s*1.98,1.10,2.36)
        arm_(M, s, R, W, 8, (1.46,1.16), (24,11), 'pearl', (('steel',.62,8,.55,None),('white',.38,7,.95,None),('steel',.20,7,1.25,None)), WOOD, .085)
        hand_(M, s, W, .66, 10, (1.16,2.16), (14,74), .33, 'pearl', (('steel',.52,8,.80,None),('white',.29,7,1.15,None)), WOOD, .080, lift=.03)
    M.part('legs', (0,-.10,1.25))
    for s in (-1,1):
        x = s*.34; M.lathe('band', (x,-.10,.66), [(.02,.0),(.10,.02),(.17,.14),(.26,.36),(.28,.56),(.20,.74),(.02,.80)], 14); M.tube('sail', [(x,-.10,.78),(x,-.13,.42),(x,-.08,.09)], .062, 9, .052); M.tube('gild', [(x,-.12,.60),(x,-.125,.54)], .078, 10)
        for a, l in ((-32,.36),(0,.42),(32,.36),(180,.26)): d = Vector((sin(math.radians(a))*1.,cos(math.radians(a)),0)); o = Vector((x,-.08,.085)); toe(M, 'sail', [o, o+d*l*.5+Vector((0,0,.02)), o+d*l-Vector((0,0,.035))], .048, [o+d*(l+.07)-Vector((0,0,.035)), o+d*(l+.12)-Vector((0,0,.075))], .034)
@model
def eagle(M):
    """"A great eagle with great wings, longwinged, full of feathers, which had divers colours" (Ezekiel 17:3)."""
    import sculpt as S; M.fine = 9; M.floor = .56; M.grime = .4; B = barrel([(-2.95,.14,.12,.12,3.02),(-2.40,.42,.34,.34,2.98),(-1.40,.86,.72,.74,2.88),(-.20,1.12,.92,1.06,2.82),(.90,1.14,.86,1.16,2.82),(1.70,.98,.74,1.06,2.90),(2.30,.68,.58,.74,3.04),(2.62,.16,.16,.18,3.12)])
    shell(M, 'peach', B, [-2.95,-2.7,-2.4,-2.0,-1.5,-1.0,-.5,0,.5,1.0,1.4,1.75,2.05,2.3,2.48,2.62]); M.cur = M.parts['body']
    for y in (-1.70,-1.0,-.25,.55,1.30): rib(M, 'gild', B, y, .54, .96, .10, .07)
    blanket = lambda y, a: -1.05 < y < 2.05 and abs(a-.25) < .125
    plumage(M, B, [(-2.45,10,1.05,.54,'sail','gild'),(-2.0,12,1.0,.60,'peach',None),(-1.55,14,1.0,.62,'lilac',None),(-1.10,16,1.0,.64,'sea',None),(-.62,16,1.0,.69,'lilac',None),(-.12,17,1.0,.69,'peach',None),(.38,17,1.0,.69,'white',None),(.86,17,.98,.69,'peach',None),(1.32,17,.92,.62,'lilac',None),(1.76,15,.82,.57,'white','gild')], lambda y, a: .57 < a < .93 or blanket(y, a))
    G = {}; [quill(G, m, e, (s*x,y,z), (s*q,-1,-.16), (s*.60,0,1), l, .52, -.14, roll=-s*8) for s in (-1,1) for x, y, z, q, l, m, e in ((.86,.98,3.44,.30,1.75,'peach','gild'),(.90,1.14,3.49,.26,1.25,'lilac',None),(.88,1.30,3.53,.20,.85,'sea',None))]; shed(M, G)
    saddle(M, B, 1.05, 4.06, .50, .56, (.55,1.95,.12)); M.box('wool', (0,1.56,3.55), (.56,.40,.05), bevel=.015); [M.box('gild', (x,1.56,3.595), (.06,.34,.02), bevel=.006) for x in (-.18,0,.18)]
    saddle(M, B, -.45, 4.10, .50, .56, (-.95,.30,.12), False); M.box('wool', (0,.05,3.58), (.56,.40,.05), bevel=.015); yoke(M, 1.66, 4.44, (0,1.94,3.55), .30, (.42,2.45,3.60)); M.tube('gild', [(-.24,.34,3.74),(-.24,.32,4.42),(.24,.32,4.42),(.24,.34,3.74)], .032, 8); M.ball('gild', (0,.32,4.42), .05, seg=8)
    N = Vector((0,2.02,3.16)); M.part('head', N); c = Vector((0,3.46,3.80)); neck = lambda P: S.smin(S.smin(S.curve(P, [(0,1.95,3.10),(0,2.6,3.40),(0,3.20,3.72)], [.76,.54,.40]), S.ball(P, c, (.47,.60,.42)), .18), S.ball(P, (0,3.88,3.82), (.30,.32,.24)), .18)
    S.carve(M, 'white', neck, (-1.0,1.0,2.1), (1.0,4.8,4.5), .05, 860); hook = lambda P: S.smin(S.curve(P, [(0,3.90,3.76),(0,4.24,3.82),(0,4.54,3.73),(0,4.69,3.51),(0,4.68,3.32)], [.225,.19,.135,.080,.018]), S.rod(P, (0,3.90,3.64), (0,4.48,3.60), .15, .06), .05); S.carve(M, 'gild', hook, (-.4,3.6,3.1), (.4,5.0,4.2), .032, 600)
    G = {}; ax = Vector((0,.90,.44)).normalized(); u = Vector((0,-ax.z,ax.y))   # hackles, longest at the joint
    for i, (t, m, l, w, k) in enumerate(((.42,13,.98,.50,'white'),(.78,12,.84,.47,'lilac'),(1.08,12,.70,.38,'white'),(1.32,10,.56,.34,'white'))):
        for j in range(m): a = (j+.5*(i % 2))/m*tau; o = Vector((1,0,0))*cos(a)+u*sin(a); p, n = on_skin(neck, Vector((0,1.95,3.12))+ax*t+o*1.6, -o); quill(G, k, 'gild' if i == 0 else None, p, -ax+n*.09, n, l, w, -.06, thick=.07, seg=3)
    shed(M, G); eyes2(M, neck, 3.74, 3.88, .112, .35)
    for s in (-1,1): M.tube('gild', [(s*.29,4.02,3.93),(s*.38,3.80,4.04),(s*.44,3.56,4.06),(s*.43,3.32,4.00)], .052, 8, .022)   # a brow that looks far
    tail_(M, (0,-2.62,3.02), 11, 2.55, .86, 40, .04, ('sail','peach'), 'gild', 'gild', .24, (('lilac',.60,7,.35,None),('sea',.36,6,.62,None)), notch=.16)
    for s in (-1,1):
        R, W = (s*.96,1.30,3.42), (s*4.02,1.98,3.56)
        arm_(M, s, R, W, 11, (2.85,2.55), (25,9), 'peach', (('lilac',.66,9,.55,None),('sea',.45,9,.90,None),('white',.27,9,1.20,None),('sail',.14,8,1.45,None)), 'gild', .14, 'band')
        hand_(M, s, W, 1.30, 10, (2.55,3.62), (11,80), .70, 'cloth2', (('lilac',.50,9,.80,None),('sea',.32,8,1.10,None),('white',.18,7,1.35,None)), 'gild', .135, slim=.60, lift=.10)
    M.part('legs', (0,-.35,2.25))
    for s in (-1,1):
        x = s*.44; T = barrel([(0,.10,.10,.10,0),(.3,.24,.24,.24,0),(.8,.37,.42,.42,0),(1.25,.36,.42,.42,0),(1.55,.10,.1,.1,0)]); Q = lambda p: Vector((x+p.x,-.35+p.z,.62+p.y)); bm = bmesh.new(); V = [[bm.verts.new(Q(T(y, j/14))) for j in range(14)] for y in (0,.15,.35,.6,.85,1.1,1.3,1.45,1.55)]; [bm.faces.new((V[i][j], V[i][(j+1)%14], V[i+1][(j+1)%14], V[i+1][j])) for i in range(8) for j in range(14)]; bm.faces.new(V[0]); bm.faces.new(V[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'white', bm); G = {}
        for i, (y, m, l, w, k) in enumerate(((.42,7,.52,.36,'lilac'),(.72,8,.56,.42,'peach'),(1.02,8,.56,.42,'white'))):
            for j in range(m): a = (j+.5*(i % 2))/m; p = Q(T(y, a)); n = Vector((cos(a*tau),sin(a*tau),0)); quill(G, k, None, p, Vector((0,0,-1))+n*.03, n, l, w, -.06, thick=.07, seg=3)
        shed(M, G); M.tube('gild', [(x,-.35,.95),(x,-.40,.55),(x,-.33,.20)], .125, 12, .105); [M.tube('sail', [(x,-.40+dy,z-.03),(x,-.40+dy,z+.03)], .145, 12) for z, dy in ((.62,.01),(.46,.015))]
        for a, l in ((-34,.60),(0,.70),(34,.60),(180,.42)):   # talons
            a *= s; d = Vector((sin(math.radians(a)),cos(math.radians(a)),0)); o = Vector((x,-.32,.18)); toe(M, 'gild', [o, o+d*l*.45+Vector((0,0,.10)), o+d*l+Vector((0,0,.02))], .088, [o+d*(l+.17)+Vector((0,0,.03)), o+d*(l+.29)-Vector((0,0,.06)), o+d*(l+.31)-Vector((0,0,.17))], .078)
def perch(M, at, cords, twig, bob):
    """What is before the pilot's eyes on a made bird: a yoke, three dials on a carved wing of wood, a glass for the breath, and the sky. at: the pilot's feet. cords: where the reins end on the neck.
    In the bird's own space, so that it lies in the place of the yoke seen from outside."""
    V = Vector; o = V(at); C = models.Cab(M, o+V((0,.08,1.38))); M.fine = .8; M.floor = .55
    M.tube('strut', [o+V(q) for q in ((0,.86,-.06),(0,.84,.40),(0,.76,.80),(0,.80,.96))], .034, 10, .026); [M.tube('gold', [o+V((0,.845,z)), o+V((0,.84,z+.04))], .040, 10) for z in (.10,.36)]
    G = {}; [quill(G, 'white', 'gold', o+V((s*.02,.835,.985-.012*k)), (s,.06,.34-.30*k), (0,-.80,.60), .40-.05*k, .105, .06, thick=.12, roll=0, seg=4) for s in (-1,1) for k in (2,1,0)]; shed(M, G); M.ball('strut', o+V((0,.82,.985)), .055, (1.1,.8,.9), 12)   # two small wings carry the dials
    C.dial('climb', o+V((0,.775,1.035)), .046, 9, red=None); C.dial('speed', o+V((-.150,.785,1.005)), .054, 9, red=(.88,1)); C.dial('alt', o+V((.150,.785,1.005)), .054, 11, red=(0,.10))
    P = o+V((.345,.80,.86)); M.tube('gold', [o+V((.05,.83,.93)), o+V((.20,.84,.84)), P+V((0,.01,-.035))], .010, 7); C.glass('breath', P, .24, .022)
    H = [o+V(q) for q in ((-.05,.83,.93),(-.24,.85,.92),(-.345,.84,1.04),(-.36,.82,1.20),(-.32,.80,1.27),(-.27,.79,1.25))]; M.tube('strut', spline(H, 3), .013, 8, .008); C.bob(o+V((-.27,.79,1.25)), .11, 1)
    if twig: [pad_(M, 'stem', H[3]+V((0,0,z)), d, (0,-1,.4), .085, .034, .006, .55, .1, n=5, k=6) for z, d in ((.0,(-1,0,.5)),(-.05,(-1,0,-.1)),(.04,(-.4,0,1)),(-.10,(1,0,.2)))]
    for s in (-1,1): R = [o+V((s*.10,.80,.80)), o+V((s*.26,.86,.78)), o+V((s*.30,.86,.72))]; M.tube('gold', spline(R[:2]+[(R[2]+V(cords)*V((s,1,1)))*.5-V((0,0,.05)) if 0 else R[2].lerp(V((s*cords[0],cords[1],cords[2])), .5)-V((0,0,.05)), V((s*cords[0],cords[1],cords[2]))], 4), .011, 6); M.lathe('gold', o+V((s*.26,.86,.78)), [(.022,-.006),(.030,0),(.022,.006),(.014,0),(.022,-.006)], 12, rot=(70,0,0))
    Y = o+V((0,.70,.80)); C.on('w_yoke', Y); K = spline([Y+V(q) for q in ((-.27,-.01,.055),(-.235,0,.025),(-.15,.005,.045),(-.06,.005,-.005),(0,.005,.012),(.06,.005,-.005),(.15,.005,.045),(.235,0,.025),(.27,-.01,.055))], 4); M.tube('strut', K, .019, 10)
    for s in (-1,1): M.ball('gold', Y+V((s*.272,-.01,.058)), .027, seg=12); M.tube('leather', [Y+V(q) for q in ((s*.245,-.001,.030),(s*.20,.004,.030),(s*.135,.005,.044))], .025, 10); [M.tube('gold', [Y+V((s*x,.005,z)), Y+V((s*(x+.006),.005,z+.002))], .0275, 10) for x, z in ((.112,.036),(.098,.028),(.084,.018))]
    M.lathe('gold', Y+V((0,-.022,.008)), [(.0001,-.012),(.030,-.010),(.042,.004),(.036,.020),(.0001,.030)], 16, rot=(90,0,0)); C.body(); M.tube('strut', [Y+V((0,.01,0)), o+V((0,.765,.80))], .018, 8)
@model
def cab_dove(M): dressed(M, lambda M: perch(M, (0,.12,2.41), (.30,1.42,2.50), True, 0), strut='wool', gold='gild', hull2='white', spice='sea', steel='gild')
@model
def cab_eagle(M): dressed(M, lambda M: perch(M, (0,1.03,3.60), (.42,2.45,3.60), False, 1), strut='lilac', gold='gild', hull2='white', spice='sea', steel='gild')
def sitter(M, p, a, k=1.):
    """A white dove at its window, a hand long. a: which way it looks, in degrees from +X."""
    p = Vector(p); d = Vector((cos(math.radians(a)), sin(math.radians(a)), 0)); u = Vector((0,0,1)); rot = (0,0,a-90); M.ball('white', p+u*.13*k, .12*k, (.85,1.35,.95), 12, rot); M.ball('white', p+d*.13*k+u*.29*k, .075*k, seg=10); M.lathe('sail', p+d*.19*k+u*.285*k, [(.022*k,0),(.002,.06*k)], 6, rot=toward(d)); x = d.cross(u)
    pad_(M, 'steel', p-d*.08*k+u*.13*k, -d, u, .26*k, .13*k, .03*k, .1, n=5, k=6); [pad_(M, 'steel', p+d*.06*k+u*.17*k+x*s*.09*k, -d-u*.15, x*s, .24*k, .14*k, .03*k, .4, n=5, k=6) for s in (-1,1)]; [M.ball('pit', p+d*.165*k+u*.31*k+x*s*.055*k, .014*k, seg=6) for s in (-1,1)]
@model
def nest(M):
    """"Who are these that fly as a cloud, and as the doves to their windows?" (Isaiah 60:8) A bowl of woven boughs in a ring of marble, .9 m up."""
    M.fine = 1.3; plinth(M, 10, .28); M.floor = .5; rng = random.Random(60); N = 26; gap = 3; R0, R1, top = 4.10, 4.72, 1.42; Z = Vector((0,0,1)); at = lambda a, r_, z: Vector((cos(a)*r_, sin(a)*r_, z)); A0 = pi/2+gap*tau/N/2; step = (tau-gap*tau/N)/(N-gap)
    P = [(R1+.10,.22),(R1+.10,.40),(R1,.46),(R1,top-.20),(R1+.07,top-.16),(R1+.09,top-.02),(R1+.03,top+.04),(R0-.02,top+.04),(R0,.22)]; bm = bmesh.new(); W = [[bm.verts.new(at(A0+step*i/2, *q)) for q in P] for i in range((N-gap)*2+1)]
    [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for a, b in zip(W, W[1:]) for j in range(len(P)-1)]; bm.faces.new(W[0]); bm.faces.new(W[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'marble', bm); M.tube('gild', [at(A0+step*i/2, R1+.10, top-.09) for i in range((N-gap)*2+1)], .045, 6)
    def window(c, o, w, h, glow=False):   # a round arch, dark within, a rim of gold and a sill to land on
        x = Z.cross(o).normalized(); O = [(-w,0)]+[(w*cos(q), h+w*sin(q)) for q in [pi-pi*k/8 for k in range(9)]]+[(w,0)]; bm = bmesh.new(); f = bm.faces.new([bm.verts.new(c+x*a+Z*b+o*.012) for a, b in O]); f.normal_update(); f.normal.dot(o) < 0 and f.normal_flip(); put(M, 'pit', bm, False)
        M.tube('gild', [c+x*a+Z*b+o*.02 for a, b in O], .038, 6); beam(M, 'marble', [c-x*(w+.10)-Z*.05+o*.09, c+x*(w+.10)-Z*.05+o*.09], .20, .08)
    for i in range(N-gap): a = A0+step*(i+.5); o = at(a, 1, 0); window(at(a, R1, .64), o, .19, .24); i in (3,8,9,15,20) and sitter(M, at(a, R1+.13, .63), math.degrees(a)+(25 if i % 2 else -30), .95)
    for s, a in ((-1,A0),(1,A0+step*(N-gap))):   # the way in, between two posts
        q = at(a, (R0+R1)/2, .2); column(M, q.x, q.y, .2, 1.45, .30); M.lathe('gild', (q.x,q.y,1.65), [(.14,0),(.32,.08),(.40,.22),(.35,.27),(.05,.18)], 16); M.ball('glow', (q.x,q.y,1.90), .17, (1,1,1.2), 10)
    for k in range(3): M.box('marble', (0,4.62-.36*k,.2), (2.15,.42 if k < 2 else .9,.20+.20*k), bevel=.035, plain=True)
    # the bowl: a smooth one under the boughs, of one colour with them, so that no twig sparkles from afar
    prof = [(3.0,.84),(3.35,.92),(3.70,1.14),(3.98,1.44),(4.14,1.56),(4.28,1.48),(4.30,1.30)]; lip = lambda a: 1-ease(.62, .34, abs(((a-pi/2+pi) % tau)-pi))   # it dips where one comes in
    B = lambda a, t: (lambda i, u: at(a, prof[i][0]+(prof[i+1][0]-prof[i][0])*u, max(.84, .90+((prof[i][1]+(prof[i+1][1]-prof[i][1])*u)-.90)*lip(a))))(min(int(t), 5), t-min(int(t), 5)); bm = bmesh.new(); W = [[bm.verts.new(B(j/72*tau, i*.5)) for j in range(72)] for i in range(13)]; [bm.faces.new((a[j], a[(j+1)%72], b[(j+1)%72], b[j])) for a, b in zip(W, W[1:]) for j in range(72)]; bm.normal_update(); sum(f.normal.z for f in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, 'fawn', bm)
    for k in range(42):   # boughs laid round and round, each over one and under the next
        a0 = k*2.39996; l = rng.uniform(.75, 1.35); t0 = .75+4.6*((k*.618) % 1); w = rng.uniform(.5, .9); r_ = rng.uniform(.075, .115); f = rng.random()*tau; q = []
        for i in range(11): u = i/10; t = min(5.6, max(.45, t0+w*sin(u*7+f))); p = B(a0+l*u, t); q.append(p+(Z*.8-at(a0+l*u, .55, 0)*(1 if t < 4 else -.3))*(.07+.05*sin(u*9+f*2))*(1 if lip(a0+l*u) > .5 else .3)-Z*(.16 if i in (0,10) else 0))
        M.tube(('leather','tawny','fawn','wool')[k % 4], q, r_, 6, r_*.55)
    for k in range(36):   # and leaves that still are on them
        a = k*2.39996+.3; t = 1.6+3.6*((k*.381) % 1); p = B(a, t)+Z*.13-at(a, .05, 0); o = at(a, 1, 0); lip(a) > .6 and pad_(M, ('stem','laurel','stem')[k % 3], p, at(a+rng.choice((-1,1))*rng.uniform(1.2,2.0), 1, 0)+Z*rng.uniform(.0,.22), Z-o*.35, rng.uniform(.42,.66), .24, .03, .55, .08, n=5, k=6)
    M.lathe('wool', (0,0,.80), [(3.25,0),(3.20,.07),(2.9,.10),(.02,.10)], 48)   # a floor of straw, and leaves laid out like a flower on it
    for m, n, r0, l, w, h in (('stem',18,1.65,1.50,.62,.905),('laurel2',14,.95,1.35,.60,.915),('stem',9,.42,1.0,.54,.925)):
        for j in range(n): a = (j+.5*(n == 14))*tau/n; pad_(M, m, at(a, r0, h-.02), at(a, 1, .0), Z, l, w, .05, .5, n=6, k=6)
    M.lathe('gild', (0,0,.90), [(.46,0),(.44,.045),(.36,.05),(.02,.06)], 24); [pad_(M, 'white', at(a, r_, .97), at(b, 1, .04), Z, .55, .17, .03, .2, .10, n=6, k=6) for a, r_, b in ((.8,2.3,2.0),(2.9,1.9,.4),(4.4,2.45,5.6),(5.5,1.5,3.5))]
    x, y = -4.02, -4.02; T = [(.86,0),(.84,.16),(.72,.24),(.66,.36),(.60,3.05),(.72,3.12),(.80,3.22),(.80,3.34),(.02,3.36)]; M.lathe('marble', (x,y,.2), T, 24); [ring_(M, 'gild', (x,y,z), (0,0,1), q, .045, 26, 6) for z, q in ((.53,.70),(3.48,.80))]   # a tower for the small ones, seen from afar
    M.lathe('sail', (x,y,3.54), [(.88,0),(.84,.10),(.70,.42),(.44,.78),(.16,1.02),(.05,1.10),(.02,1.12)], 24, lobes=8, depth=.035); M.ball('gild', (x,y,4.74), .13, seg=12); M.tube('gild', [(x,y,4.8),(x,y,5.15)], .03, 6)
    for z, o_ in ((1.05,0.),(1.85,.5),(2.65,0.)):
        for j in range(6): a = (j+o_)*tau/6+.26; o = at(a, 1, 0); q = Vector((x,y,z))+o*(.665-.025*(z-.5)); window(q, o, .15, .20)
    sitter(M, (x+.52,y+.62,2.62), 50, .95); sitter(M, (x+.30,y-.2,4.33), 10, .85); M.ball('gild', (x,y+.0,5.2), .07, seg=8)
    M.lathe('marble', (4.10,-4.10,.24), [(.42,0),(.40,.08),(.16,.18),(.13,.55),(.30,.68),(.66,.80),(.70,.92),(.62,.93),(.52,.84),(.02,.80)], 24); M.lathe('water', (4.10,-4.10,.24), [(.60,.87),(.02,.875)], 24); ring_(M, 'gild', (4.10,-4.10,1.16), (0,0,1), .68, .035, 26, 6); sitter(M, (4.10,-4.62,1.16), 90, .8)   # to drink from
# ---------------------------------------------------------------- servants of clay
def clay_figure(M, at=(0,0,0), k=1., rig=True, raw=False):
    """One servant of clay, 1.2 m tall, y is ahead: a jar that got up and walked. Its pieces: see servant() in surf.gdshaderinc. raw: only pressed into shape yet, without eyes."""
    import sculpt as S; o = Vector(at); P_ = lambda *q: o+Vector(q)*k; R = (lambda code, q: M.rig(code, q)) if rig else (lambda code, q: None); h = lambda v: v*k
    def carve(m, f, lo, hi, d, tris): S.carve(M, m, lambda P: f([(P[i]-o[i])/k for i in range(3)])*k, P_(*lo), P_(*hi), d*k, tris)
    body = lambda P: S.smin(S.smin(S.ball(P, (0,0,.56), (.205,.175,.185)), S.ball(P, (0,.005,.76), (.165,.135,.140)), .09), S.ball(P, (0,0,.885), (.075,.070,.060)), .05)
    R(1, (0,0,.62)); carve('clay', body, (-.27,-.24,.32), (.27,.24,1.0), .012, 1000)
    def girt(z, w):   # a band of pale slip, laid on with a finger
        f = lambda P: S.smax(body(P)-.006, np_abs(P[2]-z-.012*np_sin(np_atan2(P[1], P[0])*5))-w, .006); return f
    carve('clayslip', girt(.63, .020), (-.27,-.24,.55), (.27,.24,.72), .009, 420)
    R(6, (0,0,.90)); skull = lambda P: S.smax(S.smin(S.ball(P, (0,.005,1.055), (.150,.140,.150)), S.ball(P, (0,.035,.985), (.110,.100,.080)), .05), -S.smin(S.ball(P, (.055,.150,1.065), (.030,.045,.036)), S.ball(P, (-.055,.150,1.065), (.030,.045,.036)), .002), .012)   # the eyes are two holes made with a thumb
    carve('clay', skull, (-.20,-.19,.87), (.20,.22,1.24), .0095, 1000)
    if not raw:
        [M.ball('glow', P_(s*.055,.112,1.065), h(.016), seg=8) for s in (-1,1)]; M.tube('stem', [P_(0,0,1.19), P_(.008,-.005,1.25), P_(.0,-.02,1.30)], h(.010), 6)
        for d, l in (((.75,.2,.55),.15),((-.7,-.1,.65),.12)): pad_(M, 'laurel', P_(0,-.02,1.295), d, (0,0,1), h(l), h(l*.5), h(.012), .8, -.25, n=6, k=6)
    for s in (-1, 1):
        R(2 if s > 0 else 3, P_(s*.175,0,.815)); carve('clay', lambda P, s=s: S.smin(S.curve(P, [(s*.170,0,.815),(s*.225,.005,.68),(s*.225,.025,.535)], [.055,.046,.042]), S.ball(P, (s*.225,.035,.485), (.050,.056,.060)), .03), (min(s*.09,s*.30),-.09,.40), (max(s*.09,s*.30),.12,.90), .0095, 330)
        R(4 if s > 0 else 5, P_(s*.095,0,.42)); carve('clay', lambda P, s=s: S.smax(S.smin(S.rod(P, (s*.095,0,.44), (s*.10,0,.10), .078, .066), S.ball(P, (s*.10,.030,.045), (.078,.105,.060)), .04), -P[2], .01), (s*.10-.12,-.11,-.01), (s*.10+.12,.17,.54), .0105, 330)
    if rig:   # what the sun does to it
        R(7, (0,0,.62)); g = random.Random(3)
        for a, z, n in ((.9,.86,8),(2.4,.80,8),(3.3,.84,7),(3.9,.52,8),(5.2,.50,8),(1.7,.52,6),(6.1,.82,8)):
            q = []; b, y = a, z
            for i in range(n): p, u = on_skin(body, (cos(b)*.6, sin(b)*.6, y), (-cos(b), -sin(b), 0)); q.append(p+u*.003); b += g.uniform(-.22,.22); y += g.uniform(-.075,-.01) if z > .7 else g.uniform(.0,.07)
            M.tube('claycrack', q, .013, 5, .004)
        M.rig()
@model
def servant(M): M.fine = 9; M.floor = .55; M.grime = .4; clay_figure(M)
@model
def potter(M):
    """The potter's house: a kiln like a beehive, a wheel under a cloth, and on the shelf those who are not woken yet. y is ahead."""
    M.fine = .6; plinth(M, 6, .3); K = Vector((-1.15,-1.05,.2)); prof = [(1.62,0),(1.66,.16),(1.50,.24),(1.52,.60),(1.47,1.10),(1.30,1.62),(1.0,2.05),(.62,2.36),(.42,2.55),(.36,2.95),(.44,3.10),(.44,3.22),(.30,3.22),(.26,2.9),(.02,2.8)]; M.lathe('clay', K, prof, 44, wild=.02, grain=1.4)
    for z, r in ((.62,1.54),(1.64,1.315),(2.40,.60)): M.lathe('clayslip', K+Vector((0,0,z-.06)), [(r-.06,0),(r+.035,.02),(r+.035,.09),(r-.06,.12)], 44)
    ring_(M, 'gild', K+Vector((0,0,3.16)), (0,0,1), .46, .045, 28, 8); d = Vector((.38,1,0)).normalized(); x = d.cross(Vector((0,0,1)))
    def arch(m, w, h, off, thick):   # its mouth
        O = [(-w,0),(w,0)]+[(w*cos(a), h+w*sin(a)) for a in [pi*i/10 for i in range(11)]]; ang = math.degrees(math.atan2(d.y, d.x))-90; M.poly(m, O, thick, K+d*(off+thick)+Vector((0,0,.24)), (90,0,ang), .02)
    arch('clayslip', .66, .62, 1.18, .46); arch('pit', .46, .60, 1.40, .26); arch('glow', .36, .50, 1.50, .175)
    for i in range(5): a = i*1.3; M.cyl('twig', K+d*(1.95+.05*(i%2))+x*(-.34+.17*i)+Vector((0,0,.06+.06*(i%2))), .055, .62, seg=8, rot=(90,0,math.degrees(math.atan2(d.y,d.x))-90+12*sin(a)))
    # a cloth on four staves, and under it the wheel
    C = Vector((1.45,1.05,0)); W, D = 1.30, 1.45; top = lambda u, v: C+Vector(((u-.5)*2*W*1.06, (v-.5)*2*D*1.06, 2.92-.30*(v-.5)-.16*sin(pi*u)*sin(pi*v)+.03*sin(u*19)*(1-sin(pi*v))))
    for sx in (-1,1):
        for sy in (-1,1): z = 2.92-.15*sy; M.tube('leather', [C+Vector((sx*W,sy*D,.2)), C+Vector((sx*W*1.0,sy*D,z+.10))], .065, 9); M.ball('gild', C+Vector((sx*W,sy*D,z+.15)), .095, seg=12)
    for i in range(7): sheet(M, ('sail','clay')[i % 2], lambda u, v, i=i: top((i+u)/7, v), 4, 14, .03)
    for i in range(14): u = (i+.5)/14; M.poly(('sail','clay')[(i//2) % 2], [(-.085,0),(.085,0),(.085,-.20),(0,-.32),(-.085,-.20)], .025, top(u, 1)+Vector((0,.0,.02)), (90,0,0), 0)
    M.part('wheel', C+Vector((-.10,.10,.2))); w = C+Vector((-.10,.10,.2)); M.lathe('marble', w, [(.62,.06),(.62,.18),(.10,.20),(.09,.72),(.50,.74),(.54,.78),(.54,.86),(.02,.86)], 36); M.lathe('clay', w+Vector((0,0,.86)), [(.20,0),(.30,.10),(.33,.26),(.26,.42),(.15,.52),(.19,.62),(.16,.62),(.12,.50),(.02,.46)], 28)
    for i in range(6): a = i*tau/6; M.ball('gild', w+Vector((cos(a)*.52,sin(a)*.52,.19)), .045, seg=8)   # seen to turn
    M.lathe('clayslip', w+Vector((0,0,1.09)), [(.325,0),(.345,.015),(.335,.05),(.31,.06)], 28); M.cur = M.parts['body']
    M.box('leather', C+Vector((-.10,-.78,.2)), (.80,.36,.46), bevel=.04)
    # a jar as tall as a man for the water, and lumps of clay
    J = Vector((-2.15,1.75,.2)); M.lathe('clayslip', J, [(.30,0),(.52,.22),(.62,.62),(.52,1.02),(.32,1.22),(.38,1.36),(.34,1.38),(.28,1.24),(.28,1.18),(.02,1.18)], 32); M.lathe('water', J, [(.28,1.24),(.02,1.245)], 24); ring_(M, 'gild', J+Vector((0,0,.62)), (0,0,1), .625, .03, 36, 6); [ring_(M, 'clay', J+Vector((s*.52,0,1.0)), (0,1,0), .16, .045, 18, 7) for s in (-1,1)]
    for q, r in (((-1.25,2.25,.2),.34),((-.80,2.45,.2),.24),((-1.35,2.62,.2),.20)): M.ball('clay', Vector(q)+Vector((0,0,r*.55)), r, (1.1,1,.75), 14)
    # the shelf behind, with two who are still soft
    M.box('leather', (1.55,-2.10,.2), (2.35,.85,.62), bevel=.04); M.box('clayslip', (1.55,-2.10,.82), (2.50,.98,.08), bevel=.02)
    for i, px in enumerate((.85,1.62,2.35)): clay_figure(M, (px,-2.10,.90), (.92,.98,.80)[i], False, True)
@model
def tent(M):
    """A light linen tent for one or two, pitched in the field: two short poles, a ridge that sags, one flap tied back. Bone linen with one
    blue hem, so that nobody takes it for the goat hair of the houses' camps. 4 by 4 m, the way in looks to +y."""
    from camps import drape, pole, rope, peg
    M.fine = 9; M.floor = .5; W, Y0, Y1 = 1.42, -1.25, 1.20
    top = lambda u: 1.72+.28*u-.13*sin(u*pi)                      # the ridge, higher at the way in, hanging between the poles
    def skin(u, v):   # u from the back to the front, v from the ground on the left over the ridge to that on the right
        t = 2*v-1; a = abs(t); h = top(u); w = W*(.94+.10*u)*(1+.05*sin(u*pi)*(a > .99))
        return Vector((math.copysign(w*a, t), Y0+(Y1-Y0)*u+.06*sin(a*pi)*(2*u-1), h*(1-a)**1.0-.17*sin(a*pi)*(.7+.5*sin(u*pi))-.07*a**6*sin(u*pi*6)**2+.02*sin(u*17)*sin(a*pi)-.04*(a > .99)))
    n, m = 12, 20
    drape(M, skin, [i/n for i in range(n+1)], [j/m for j in range(m+1)], lambda i, j: 'cloth2' if j in (1, m-2) else 'quilt', 'clayslip', (0,0,1), .03, 'cloth2')
    def back(u, v):   # u across, v from the ground up to the roof
        e = skin(0, u); return Vector((e.x, e.y-.07*sin(v*pi)*sin(u*pi), -.1+(e.z+.1)*v))
    drape(M, back, [i/m for i in range(m+1)], [0,.25,.5,.75,1], lambda i, j: 'cloth2' if i in (1, m-2) else 'quilt', 'clayslip', (0,-1,0), .03, 'quilt')
    def edge(s, v): return W*1.04*s*(1-v), -.1+(top(1)+.08)*v    # the roof's edge at the way in, at the height v of the way to the apex
    keys = {-1: ((0,.10),(.25,.20),(.5,.42),(.75,.68),(1,1.)), 1: ((0,.42),(.22,.34),(.44,.17),(.70,.44),(1,1.))}   # how much of the half each flap covers: one hangs, one is tied
    def cover(s, v):
        K = keys[s]
        for (a, p), (b, q) in zip(K, K[1:]):
            if v <= b: t = (v-a)/(b-a); return p+(q-p)*t*t*(3-2*t)
        return 1.
    for s in (-1, 1):
        def flap(u, v, s=s):   # u from the roof's edge to the free one
            x, z = edge(s, v); k = cover(s, v); xx = x*(1-u*k); return Vector((xx, Y1+.03+(.10 if s < 0 else .20)*u*(1-v)+.05*sin(u*k*14+v*3)*(1-v)*u, z-.04*sin(u*pi)*(1-v)*(v > 0)))
        drape(M, flap, [0,.2,.4,.6,.8,.9,1], [j/12 for j in range(13)], lambda i, j: 'cloth2' if i == 5 else 'quilt', 'clayslip', (0,1,0), .025, 'cloth2')
    x, z = edge(1, .44); y = Y1+.20*.56+.02; k = cover(1, .44)
    M.tube('cloth2', [Vector((x*(1+.04), y-.09, z+.02)), Vector((x*(1-k*.5), y+.07, z-.02)), Vector((x*(1-k)-.05, y+.02, z-.01))], .035, 6)   # the band that holds it
    for y, u in ((Y0-.05, 0), (Y1+.10, 1)):
        h = top(u); pole(M, 'twig', (0, y, -.3), (0, y, h+.20), .062, .048, 8, .008, 4, u); M.ball('gild' if u else 'twig', (0, y, h+.23), .065, seg=12)
    M.tube('wool', [skin(i/16, .5)+Vector((0,0,.035)) for i in range(17)], .022, 6)
    for a, p in (((0,Y0-.05,top(0)+.08),(0,-1.98,0)), ((0,Y1+.10,top(1)+.08),(-.95,1.92,0)), ((0,Y1+.10,top(1)+.08),(.95,1.92,0))): rope(M, a, Vector(p)+Vector((0,0,.10)), .06); peg(M, p, a)
    for s in (-1, 1):   # the sides are drawn out, so that the roof does not flap
        for u in (.10, .90): a = skin(u, .5+s*.27); p = Vector((s*1.93, a.y+(u-.5)*.55, 0)); rope(M, a, p+Vector((0,0,.10)), .03); peg(M, p, a); M.ball('cloth2', a, .05, seg=10)
    M.box('fawn', (0,-.05,-.03), (1.70,2.15,.07), bevel=.025); M.box('russet', (0,-.05,-.02), (1.36,1.82,.075), bevel=.015); M.box('quilt', (0,-.05,-.01), (1.08,1.52,.078), bevel=.01)   # the mat
    M.lathe('sail', (-.68,-.72,.21), [(.02,0),(.14,0),(.17,.04),(.17,.86),(.14,.90),(.02,.90)], 16, rot=(0,90,0))   # the blanket, rolled up
    for q in (-.44, .0): M.lathe('wool', (q,-.72,.21), [(.172,0),(.185,.02),(.172,.05)], 16, rot=(0,90,0))
    M.ball('cloth', (.28,-.80,.12), .24, (1.35,.85,.42), 16)   # and a pillow
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
