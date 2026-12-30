"""The fortress of Euphrates, in pieces: python3 tools/blender/forts_euphrates.py [name ...]
"The roots break the stone": an old ruin of mud brick that a garden has broken and a house has made its own. Walls that lean and crack, held by roots as
thick as a man, one great tree half dead half living grown up through the back of it, halls of bundled reeds with round roofs, a channel through the yard,
a gate between two broken towers and two gaps in the wall. Same rules as forts.py. Where a piece is built where it stands (walls, tree, channel) it is in the
frame of the fortress, x to the right and y towards the field's far side, and is placed at its middle."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import camps
from camps import V, mix, ease, drape, hew, cobble, report, Model, noise, Matrix, bmesh
from eden import put, ring_, beam, limb, leaves, grow, crown, spline, lump as blob
from keeps import plane, fold
from forts import hanging_at, hanging, quad
sin, cos, pi, tau, rad = math.sin, math.cos, math.pi, math.tau, math.radians
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models/forts'); REG = {}; DEEP = -2.5
def piece(f): REG[f.__name__] = (f, False); REG[f.__name__+'_far'] = (f, True); return f
def FAR(): return camps.FAR
def at(deg, r, z=0.): return V(r*sin(rad(deg)), r*cos(rad(deg)), z)   # the fortress's own angles: from the field, to the right
def held(p, R=32.6):
    """Nothing reaches farther from the middle than this."""
    d = math.hypot(p.x, p.y); return p if d <= R else V(p.x*R/d, p.y*R/d, p.z)

# ---------------------------------------------------------------- things that grow
def root(M, P, r0, r1, seed=0, m='iris', n=4, seg=8, knot=.22):
    """A root that goes its own way through the points."""
    if FAR():
        K = [V(*p) for p in P]; limb(M, m, K if len(K) < 5 else K[::2]+([K[-1]] if len(K) % 2 == 0 else []), r0, r1, 4, 0, seed); return
    g = random.Random(int(seed*97)+7); K = [held(p, 32.4) for p in spline(P, n)]; Q = [K[0]]+[p+V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(-1,1))*r0*.22 for p in K[1:-1]]+[K[-1]]
    limb(M, m, Q, r0, r1, seg, knot, seed*3.7)
def mossy(M, p, r, seed, sq=(1,1,.32), m='laurel'):
    cobble(M, m, p, r, seed, sq, 1)
def vine(M, p, l, seed, out, m='stem'):
    """A strand that hangs from p, away from the wall by `out`, with leaves along it."""
    if FAR(): return
    g = random.Random(seed); p = V(*p); out = V(*out); P = [p]; s = V(-out.y, out.x, 0); ph = g.uniform(0, 6)
    for i in range(1, 7): P.append(p+out*(.08+.05*sin(i*1.3+ph))+s*.18*sin(i*.9+ph)+V(0,0,-l*i/6))
    M.tube(m, P, .035, 4, .012); L = []
    for i in range(int(l*7)):
        q = P[0].lerp(P[-1], g.random()); k = min(int((p.z-q.z)/l*6), 5); q = P[k].lerp(P[k+1], g.random()); d = out*.6+s*g.uniform(-1,1)+V(0,0,g.uniform(-1,-.2)); L.append((q, d, g.uniform(.20,.34), g.uniform(.11,.17), g.uniform(0, tau)))
    leaves(M, 'bough', L)
def thornbush(M, c, r, seed):
    """A tangle of dead branches full of spikes."""
    g = random.Random(seed); c = V(*c)
    for i in range(7 if not FAR() else 4):
        a = i*tau/9+g.random(); e = V(cos(a), sin(a), 0); P = [c+V(0,0,-.35), c+e*r*.45+V(0,0,r*g.uniform(.6,1.0)), c+e*r*g.uniform(.8,1.1)+V(0,0,r*g.uniform(.3,.9))]
        if FAR(): M.tube('iris', P, .09, 3, .02); continue
        K = spline(P, 3); limb(M, 'iris', K, .07, .015, 4, .2, i)
        for j in range(1, len(K)-1, 2): d = V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(-.2,1)).normalized(); M.tube('quilt', [K[j], K[j]+d*.24], .03, 3, .004)
def stake(M, a, b, r=.11, m='fawn', tip='quilt'):
    a, b = V(*a), V(*b); d = (b-a).normalized(); M.tube(m, [a, b-d*.42], r, 3 if FAR() else 6, r*.85); M.tube(tip, [b-d*.44, b], r*.85, 3 if FAR() else 6, .006)

# ---------------------------------------------------------------- old masonry
def brick(M, m, at_, s0, s1, z0, z1, c=.055, j=0., wob=0.):
    """One brick through the whole wall. at_(s, z, sd, o) -> a point, sd 1 the outer face, -1 the inner."""
    bm = bmesh.new(); v = bm.verts.new
    if FAR():
        R = [[v(at_(s, z, sd, j*sd)) for s, z in ((s0,z0),(s1,z0),(s1,z1),(s0,z1))] for sd in (1,-1)]
        bm.faces.new(R[0]); bm.faces.new(R[1][::-1])
        for i in range(4): k = (i+1) % 4; bm.faces.new((R[0][k], R[0][i], R[1][i], R[1][k]))
    else:
        F = []
        for sd in (1,-1):
            if sd < 0: rim = [v(at_(s, z, sd, (j-c*.6)*sd)) for s, z in ((s0,z0),(s1,z0),(s1,z1),(s0,z1))]; bm.faces.new(rim[::-1]); F.append(rim); continue
            inner = [v(at_(s, z, sd, (j+wob*(k % 2))*sd)) for k, (s, z) in enumerate(((s0+c,z0+c),(s1-c,z0+c),(s1-c,z1-c),(s0+c,z1-c)))]; rim = [v(at_(s, z, sd, (j-c*1.3)*sd)) for s, z in ((s0,z0),(s1,z0),(s1,z1),(s0,z1))]
            bm.faces.new(inner[::sd])
            for i in range(4): k = (i+1) % 4; bm.faces.new((rim[i], rim[k], inner[k], inner[i])[::sd])
            F.append(rim)
        for i in range(4): k = (i+1) % 4; bm.faces.new((F[0][k], F[0][i], F[1][i], F[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)

class Line:
    """A way through points, in metres s, and which way is out of it."""
    def __init__(s, K, out=V(0,0,0), n=10):
        s.Q = spline(K, n); s.c = V(*out); s.L = [0.]
        for a, b in zip(s.Q, s.Q[1:]): s.L.append(s.L[-1]+(b-a).length)
        s.len = s.L[-1]
    def __call__(s, x):
        i = 0
        while i < len(s.Q)-2 and s.L[i+1] < x: i += 1
        k = (x-s.L[i])/max(s.L[i+1]-s.L[i], 1e-6); p = s.Q[i].lerp(s.Q[i+1], k); d = (s.Q[min(i+2,len(s.Q)-1)]-s.Q[max(i-1,0)]).normalized(); n = V(-d.y, d.x, 0).normalized()
        return p, n if n.dot(p-s.c) > 0 else -n

def half(z): return .56+.34*max(0, 1-z/2.6)**1.4 if z > 0 else .92
def slab(M, P, a, b, H, lean, seed, low=(None, None), gap=(.0, .0), mats=('fawn', 'ash'), moss=True, hz=None):
    """One piece of wall between two cracks, from a to b metres of the way. low: the height it crumbles down to at that end. gap: how wide the crack at that
    end gets on top. -> at(s, z, sd, o)."""
    hz = hz or half; g = random.Random(seed)
    def at_(s, z, sd, o=0.):
        p, n = P(s); off = lean*(max(z, 0)/8.0)**2; return held(p+n*(off+sd*(hz(z)+o))+V(0,0,z), 32.75)
    def top(s):
        h = H+.7*sin(s*1.1+seed)+.45*sin(s*2.9+seed*2)+1.7*max(0, sin(s*.62+seed*3))**8-1.5*max(0, sin(s*.47+seed*5))**6
        h = max(h, 6.1)
        for end, x in ((0, s-a), (1, b-s)):
            if low[end] is not None: h = min(h, mix(low[end], h, ease(0, 4.2, x)))
        return h
    if FAR():
        n = max(2, round((b-a)/2.4))
        for i in range(n):
            x0, x1 = mix(a, b, i/n), mix(a, b, (i+1)/n); h = top((x0+x1)/2)
            brick(M, mats[0], at_, x0+gap[0]*(i == 0)*.6, x1-gap[1]*(i == n-1)*.6, DEEP, h)
        return at_
    z = 0.; rows = [(DEEP, 0.)]
    while z < 12.6: h = g.uniform(.56, .74); rows.append((z, z+h)); z += h
    for i, (z0, z1) in enumerate(rows):
        x0 = a+gap[0]*max(0, z0/H)**1.3+g.uniform(0, .22)*(gap[0] > 0); x1 = b-gap[1]*max(0, z0/H)**1.3-g.uniform(0, .22)*(gap[1] > 0)
        x = x0
        while x < x1-.25:
            w = g.uniform(.9, 1.9)*(1 if i else 2.0)*(1.0 if i % 2 else 1.1)
            if i and x == x0 and i % 2: w *= .55
            e = min(x+w, x1)
            if x1-e < .5: e = x1
            mid = (x+e)/2
            if z0+.25 < top(mid):
                foot = z1 < 1.6+.8*sin(mid*.7+seed) or g.random() < .10
                if not (i > 2 and g.random() < .018):   # a few have fallen out
                    brick(M, mats[1] if foot else 'ash' if g.random() < .08 else mats[0], at_, x, e, z0, z1, .06 if i else .12, g.uniform(-.06, .06)+(g.random() < .06)*.09, g.uniform(-.025, .025))
                if moss and i and z1+.05 >= top(mid) and g.random() < .55:
                    c = at_(mid, z1, 0); mossy(M, c, min(e-x, 1.5)*.52, int(mid*31)+i, (1, 1, .28), 'sepal')
            x = e
    return at_

def over(M, at_, s, z_top, seed, r=.42, drift=1.6, reach=(1.9, 1.7), m='iris'):
    """A root that comes over the wall: out of the ground inside, up, across the top and down into the ground outside, and there it forks."""
    g = random.Random(seed); d = g.uniform(-drift, drift)
    P = [at_(s-d*.9, -.3, -1, reach[0]), at_(s-d*.6, 1.2, -1, r*1.5), at_(s-d*.25, z_top*.55, -1, r*.75), at_(s, z_top+r*.35, -1, -.1),
         at_(s+d*.12, z_top+r*.8, 0), at_(s+d*.3, z_top+r*.2, 1, 0), at_(s+d*.55, z_top*.62, 1, r*.8), at_(s+d*.95, 2.4, 1, r*.6), at_(s+d*1.05, .7, 1, r*1.6), at_(s+d*1.2, -1.2, 1, reach[1])]
    root(M, P, r, r*.72, seed, m, 3)
    for k in (-1, 1):
        root(M, [P[6], at_(s+d*.55+k*.9, z_top*.36, 1, r*.5), at_(s+d*.6+k*1.6, 1.3, 1, r*.7), at_(s+d*.65+k*2.0, -1.4, 1, reach[1]*.7)], r*.55, r*.14, seed+k+2, m, 3, 6)
        if not FAR(): root(M, [P[2], at_(s-d*.25+k*1.3, z_top*.42, -1, r*.4), at_(s-d*.4+k*2.1, .9, -1, r*.6), at_(s-d*.4+k*2.4, -.5, -1, reach[0]*.7)], r*.42, r*.1, seed+k+9, m, 3, 5)
def crackroot(M, at_, s, z_top, seed, r=.55, m='iris'):
    """A root that sits in a crack and pries it open, its toes spread on both faces."""
    g = random.Random(seed); d = lambda k: g.uniform(-k, k)
    P = [at_(s+d(.3), -.9, 1, .9), at_(s+d(.15), 1.0, 1, r*.5), at_(s+d(.25), 3.0, 1, -.2), at_(s+d(.3), 5.0, 0), at_(s+d(.3), z_top-1.0, 1, -.1), at_(s+d(.5), z_top+.7, 0), at_(s+d(1.2), z_top+1.9, -1, -.2)]
    root(M, P, r, r*.3, seed, m, 3)
    for k in (-1, 1):
        root(M, [P[2], at_(s+k*g.uniform(.7,1.2), 3.6+d(.5), 1, .12), at_(s+k*g.uniform(1.6,2.4), 4.6+d(.9), 1, .06), at_(s+k*g.uniform(2.3,3.0), 4.2+d(1.4), 1, -.1)], r*.5, r*.08, seed+k+4, m, 3, 6)
        root(M, [P[3], at_(s+k*g.uniform(.6,1.0), 4.0+d(.6), -1, .1), at_(s+k*g.uniform(1.2,2.0), 2.0+d(.6), -1, .12), at_(s+k*g.uniform(1.4,2.6), -.4, -1, .5)], r*.55, r*.12, seed+k+11, m, 3, 5)

def sign(M, c, n, r):
    """The sign of the house on its cloth: a wreath of thorns round a root that forks."""
    if FAR(): return
    x = V(n.y, -n.x, 0); z = V(0,0,1); P = [c+x*cos(i/12*tau)*r+z*sin(i/12*tau)*r for i in range(13)]
    M.tube('iris', P, r*.13, 4)
    for i in range(9): a = i/9*tau; e = x*cos(a)+z*sin(a); M.tube('iris', [c+e*r, c+e*r*1.55+x*.1*r*sin(a*3)], r*.11, 3, .008)
    M.tube('iris', [c-z*r*.9, c-z*r*.1, c+x*r*.45+z*r*.7], r*.14, 4, .02); M.tube('iris', [c-z*r*.1, c-x*r*.55+z*r*.55], r*.11, 4, .02)
def run(M, K, slabs, seed, ends=(2.2, 2.2)):
    """A stretch of the outer wall along K [(angle, radius)]: pieces between cracks, each leaning its own way. slabs: [(share of the length, height, lean)].
    ends: how low it has crumbled where it begins and where it ends, None: it stands (at the gate)."""
    P = Line([at(a, r) for a, r in K]); g = random.Random(seed); total = sum(q[0] for q in slabs); x = 0.; spots = []
    for i, (share, H, lean) in enumerate(slabs):
        a, b = x, x+P.len*share/total; x = b; first, last = i == 0, i == len(slabs)-1
        at_ = slab(M, P, a, b, H, lean, seed*31+i, (ends[0] if first else None, ends[1] if last else None), (0 if first else g.uniform(.25, .65), 0 if last else g.uniform(.25, .65)))
        spots.append((at_, a, b, H))
    for i, (at_, a, b, H) in enumerate(spots):
        if i < len(spots)-1: crackroot(M, at_, b, min(H, slabs[i+1][1]), seed*7+i, g.uniform(.55, .74))
        s = mix(a, b, g.uniform(.3, .7)); over(M, at_, s, H-.2+.55*sin(s*1.3+seed*31+i), seed*11+i, g.uniform(.38, .6), 1.8)
        s = mix(a, b, g.uniform(.2,.8)); n = P(s)[1]
        for k in range(5 if not FAR() else 0):   # sharpened boughs wedged in the crown of the wall, looking out
            q = s+(k-2)*.55; h = H+.7*sin(q*1.1+seed*31+i)-1.0; stake(M, at_(q, h-.3, 1, -.8), held(at_(q, h, 1, g.uniform(.8,1.5))+V(0,0,g.uniform(1.2,2.6)), 32.6), .15, 'iris')
        if not FAR():
            for k in range(5):
                s = mix(a+.4, b-.4, g.random()); sd = 1 if k % 3 else -1; p = at_(s, g.uniform(H-2.2, H-.7), sd, .06); n = P(s)[1]*sd; vine(M, p, g.uniform(1.8, 4.2), seed*100+i*10+k, n)
            for k in range(6): s = mix(a, b, g.random()); sd = 1 if k % 2 else -1; mossy(M, at_(s, g.uniform(.2, 1.4), sd, .0), g.uniform(.3, .7), i*9+k, (1, 1, .8), 'sepal')
    return P, spots

def cloths(M, at_, P, s, sd, z, w, l, seed):
    n = P(s)[1]*sd; c = at_(s, z, sd, .28)
    if FAR():
        x = V(n.y, -n.x, 0); plane(M, 'house', [[c+x*u*w+n*.06+V(0,0,-v*l) for u, v in ((-.5,0),(-.5,1),(.5,1),(.5,0))]]); return
    hanging_at(M, c, n, w, l, seed)
    if sd > 0: sign(M, c+n*.2+V(0,0,-l*.36), n, w*.25)

# ---------------------------------------------------------------- the outer wall, three stretches and the gaps between them
@piece
def euphrates_wall_east(M):
    """From the gate round to the first gap."""
    M.fine = 99; M.floor = .5
    P, S = run(M, ((12.4,29.6),(27,26.6),(45,30.8),(58,26.8),(74,30.0),(90,30.3),(104.5,29.6)), [(1.1,9.4,.45), (.9,6.6,-.35), (1.2,9.8,.55), (.9,6.4,-.2), (1.0,8.6,.5)], 3, (None, 1.6))
    for i, k, z in ((0,.62,7.2),(2,.4,7.6)): at_, a, b, H = S[i]; cloths(M, at_, P, mix(a,b,k), 1, z, 1.7, 4.6, i+2)
    at_, a, b, H = S[3]; cloths(M, at_, P, mix(a,b,.5), -1, 6.0, 1.4, 3.4, 9)
@piece
def euphrates_wall_back(M):
    """The long back of it."""
    M.fine = 99; M.floor = .5
    P, S = run(M, ((123.5,29.6),(136,25.6),(151,30.4),(170,27.0),(188,30.8),(212,25.8),(232,29.6)), [(1.0,7.2,.3), (1.1,9.8,-.4), (.8,6.2,.5), (1.3,10.0,.5), (1.0,6.8,-.45), (1.1,8.8,.35), (.9,7.0,-.2)], 5, (1.6, 1.8))
    for i, k in ((1,.5),(3,.35),(5,.55)): at_, a, b, H = S[i]; cloths(M, at_, P, mix(a,b,k), -1, 6.8, 1.6, 4.2, i)
    at_, a, b, H = S[3]; cloths(M, at_, P, mix(a,b,.65), 1, 7.8, 1.9, 5.2, 4)
@piece
def euphrates_wall_west(M):
    """From the second gap round to the gate."""
    M.fine = 99; M.floor = .5
    P, S = run(M, ((251.5,29.8),(270,30.3),(289,29.6),(303,25.8),(321,30.8),(334,26.8),(347.6,29.6)), [(1.0,7.4,.4), (1.1,9.9,.6), (.8,6.3,-.45), (1.2,9.3,.3), (.9,7.0,-.3)], 9, (1.8, None))
    for i, k, z in ((1,.45,7.8),(3,.55,7.3),(4,.6,6.6)): at_, a, b, H = S[i]; cloths(M, at_, P, mix(a,b,k), 1, z, 1.7, 4.4, i+6)
    at_, a, b, H = S[1]; cloths(M, at_, P, mix(a,b,.7), -1, 6.4, 1.3, 3.6, 2)

# ---------------------------------------------------------------- the gate
def tower(M, cx, w, d, H, lean, seed):
    """A broken square tower: its walls crumble to different heights."""
    g = random.Random(seed); c = V(cx, 0, 0); hz = lambda z: .42+.26*max(0, 1-z/2.6) if z > 0 else .68
    K = [(V(cx-w,-d,0), V(cx+w,-d,0), H-g.uniform(1.5,3.0)), (V(cx+w,-d,0), V(cx+w,d,0), H-g.uniform(0,.8)), (V(cx+w,d,0), V(cx-w,d,0), H), (V(cx-w,d,0), V(cx-w,-d,0), H-g.uniform(.3,1.4))]
    for i, (p, q, h) in enumerate(K):
        e = (q-p).normalized(); L = (q-p).length; n = ((p+q)/2-c).normalized()
        P = lambda s, p=p, e=e, n=n: (p+e*s, n)
        slab(M, P, -.3, L+.3, h, lean*(1 if i in (1,2) else -.3), seed*7+i, (None, None), (0, 0), hz=hz)
@piece
def euphrates_gate(M):
    """4.6 wide. Two broken towers, one taller, and no lintel any more: roots as thick as a man have grown across and hold what is left of it up."""
    M.fine = 99; M.floor = .5
    tower(M, -4.3, 1.7, 1.55, 12.2, .35, 4); tower(M, 4.3, 1.65, 1.5, 8.4, -.4, 11)
    R = [((-4.6,1.2,-1.5),(-3.3,1.9,1.8),(-2.9,1.7,5.0),(-1.0,1.2,6.7),(1.2,1.0,6.0),(2.9,.6,6.8),(4.2,-.4,8.8),(5.4,-1.2,9.3)),
         ((5.2,1.5,-1.8),(3.2,2.0,1.4),(2.7,1.6,4.4),(1.4,.4,6.9),(-.8,-.2,7.6),(-2.8,-.6,6.8),(-4.4,-1.2,8.0),(-5.8,-.8,10.8)),
         ((-5.6,-1.8,-1.8),(-3.4,-2.2,1.2),(-2.8,-1.7,3.8),(-2.0,-1.2,5.7),(.2,-1.1,6.6),(2.3,-1.4,5.9),(3.4,-1.9,3.0),(5.0,-2.2,-1.5)),
         ((-4.0,0,9.6),(-2.0,.5,8.4),(0,.4,8.9),(2.0,.0,7.7),(4.0,.4,8.6))]
    for i, (P, r) in enumerate(zip(R, (.62, .66, .52, .34))): root(M, [V(*p) for p in P], r, r*.55, i+2, 'iris', 4, 10, .25)
    for i, (P, r) in enumerate((
            (((-3.3,1.9,1.8),(-5.0,2.1,3.6),(-6.2,1.9,6.2),(-5.4,1.7,8.6),(-3.8,1.6,9.6)), .3), (((3.2,2.0,1.4),(4.9,2.0,2.6),(5.7,1.9,4.8),(4.4,1.8,6.4),(5.2,1.0,8.5)), .3),
            (((-2.9,1.7,5.0),(-3.6,2.2,2.6),(-5.6,2.2,.8),(-6.2,2.4,-1.5)), .26), (((2.9,.6,6.8),(2.6,1.8,7.4),(3.6,2.1,5.2),(4.0,2.3,2.4),(3.4,2.7,-1.6)), .24),
            (((-1.0,1.2,6.7),(-.6,1.5,5.6),(-1.1,1.4,4.9),(-.9,1.6,4.3)), .14), (((1.2,1.0,6.0),(1.5,1.2,5.0),(1.0,1.1,4.5)), .12), (((.2,-1.1,6.6),(.0,-.8,5.4),(.5,-.9,4.6),(.2,-.7,4.0)), .14))):
        root(M, [V(*p) for p in P], r, r*.2, i+20, 'iris', 3, 6)
    # what was the lintel hangs in them, and spikes point down from it
    for i, (x, z, a) in enumerate(((-1.75,5.55,-24),(1.5,6.9,16))):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); Q = Matrix.Translation((x,0,z)) @ Matrix.Rotation(rad(a), 4, 'Y')
        for v in bm.verts: v.co = Q @ V(v.co.x*1.9, v.co.y*2.0, v.co.z*.75)
        put(M, 'fawn', bm, False)
    for i in range(9):
        x = -2.0+i*.5; z = 5.0+1.1*(1-(x/2.3)**2)+.15*sin(i*2.2); stake(M, (x, 1.35, z+.9), (x+.08*sin(i), 1.62, z-.65-.25*(i % 2)), .10, 'twig')
    g = random.Random(5); sign(M, V(-4.3,2.7,5.6), V(0,1,0), .55); sign(M, V(4.3,2.7,4.7), V(0,1,0), .48)
    for s in (-1, 1):   # pales at the feet of the towers, leaning out at whoever comes
        for i in range(6):
            x = s*(2.55+i*.62); stake(M, (x, 1.7, -2.5 if i > 3 else -.4), (x+s*g.uniform(0,.3), 2.85+g.uniform(-.2,.15), g.uniform(1.7,2.8)), .18)
        if not FAR():
            for k in range(3): stake(M, (s*(3+k*1.1), 1.6, .8), (s*(2.9+k*1.1), 2.9, 1.0+.2*k), .07, 'twig')
    for x, z, l, w, s in ((-4.3, 8.0, 5.6, 2.0, 1), (4.3, 6.4, 4.2, 1.8, 2)):
        if FAR(): plane(M, 'house', [[V(x-w/2,2.45,z),V(x+w/2,2.45,z),V(x+w/2,2.45,z-l),V(x-w/2,2.45,z-l)][::-1]])
        else: hanging(M, x, 2.45, z, w, l, s, wave=.07, sign=False)
    for x, y, z, l in ((-2.55,1.9,7.4,3.0),(2.5,1.75,6.2,2.4),(-5.6,1.9,8.8,4.0),(5.7,1.7,7.6,3.6),(-.2,.9,6.6,1.5),(-3,-1.9,6.4,3.0),(3.2,-1.9,6.6,3.4)): vine(M, (x,y,z), l, int(x*9+40), (0, 1 if y > 0 else -1, 0))
    for x, y, z, r in ((-4.3,0,9.0,1.2),(4.0,.6,7.4,1.1),(-5.6,1.6,.2,.9),(5.4,-1.6,.2,.8),(3.0,1.8,.1,.6)): mossy(M, (x,y,z), r, int(z*7+x), (1,1,.5))
    for i in range(3 if not FAR() else 1):   # one more dead bough high out of the taller tower, the shape one knows the gate by
        K = [V(-5.0,0,9.0), V(-5.8+i*.3,.3,11.2+i*.4), V(-4.6+i*1.1,.2+i*.3,12.8-i*.5)]; root(M, K, .22, .03, 60+i, 'dusk', 3, 5)

# ---------------------------------------------------------------- the tree
T0 = V(6.0, -14.5, 0)   # where it stands, behind the banner
def clump(M, c, r, seed, n, m='leafdark'):
    g = random.Random(seed); c = V(*c)
    if FAR(): blob(M, 'sepal', [((c.x, c.y, c.z), (r*.95, r*.95, r*.55))], seed, 1, .4); return
    blob(M, 'sepal', [((c.x, c.y, c.z), (r*.74, r*.74, r*.34))], seed, 2, .8)
    L = []
    for i in range(n):
        while True:
            e = V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(-1,1))
            if e.length <= 1: break
        e = V(e.x*r*1.2, e.y*r*1.2, e.z*r*.55); L.append((c+e, e.normalized()+V(g.gauss(0,.6), g.gauss(0,.6), g.gauss(-.25,.5)), g.uniform(.45,.75), g.uniform(.24,.38), g.uniform(0, tau)))
    leaves(M, m, L)
    for i in range(int(r*1.1)): a = g.uniform(0, tau); vine(M, c+V(cos(a)*r*.7, sin(a)*r*.7, -r*.35), g.uniform(1.0, 3.6), seed*50+i, (cos(a)*.3, sin(a)*.3, 0))
@piece
def euphrates_tree(M):
    """27 high and 30 across: stems wound round one another out of roots that fill the back of the yard. To the right it is dead and bare, to the left
    it still bears a dark crown. Built where it stands."""
    M.fine = 99; M.floor = .45; g = random.Random(12); o = T0
    def Q(x, y, z): k = 1+.18*ease(9, 16, z); return o+V(x*k, -y*k, z)
    # the stems
    ST = [(0, 3.2, 1.15, -1), (1.1, 2.9, .95, 1), (2.15, 3.5, 1.05, -1), (3.2, 3.0, .90, 1), (4.2, 3.4, 1.20, 1), (5.25, 2.8, .85, -1)]
    for i, (a0, R, r, k) in enumerate(ST):
        P = []
        for j in range(8):
            t = j/7; z = -1.2+13.2*t; a = a0+k*t*2.3; rr = R*(1-.72*ease(0,.75,t))+.5*ease(.8,1,t)*3+.3*sin(t*9+i); P.append(Q(cos(a)*rr+.6*t*t, sin(a)*rr-.4*t*t, z))
        root(M, P, r, r*.6, i+1, 'iris', 2 if FAR() else 4, 10, .22)
    if not FAR(): limb(M, 'iris', [Q(0,0,-1.0), Q(.2,0,3.0), Q(-.1,.1,8.0), Q(.6,-.3,13.0)], 1.5, .9, 12, .25, 8)
    else: limb(M, 'iris', [Q(0,0,-1.0), Q(.6,-.3,13.0)], 1.9, 1.2, 6)
    # roots along the ground: low enough to step over after the first few metres
    for i, (a, l, r) in enumerate(((.3,8.5,.55),(1.25,7.0,.45),(2.0,10.5,.6),(2.9,7.5,.4),(3.5,9.5,.55),(4.5,7.0,.5),(5.0,8.0,.42),(5.8,10.0,.6))):
        e = V(cos(a), sin(a), 0); x = V(-e.y, e.x, 0); w = g.uniform(-1.4, 1.4)
        root(M, [Q(*(e*1.6+V(0,0,2.6))), Q(*(e*3.4+x*w*.3+V(0,0,.8))), Q(*(e*l*.62+x*w+V(0,0,.0))), Q(*(e*l*.82+x*w*.4+V(0,0,-.02))), Q(*(e*l+x*w*.9+V(0,0,-.55)))], r, r*.3, i+31, 'iris', 3, 8, .28)
        if not FAR(): root(M, [Q(*(e*3.6+x*w*.3+V(0,0,.5))), Q(*(e*l*.6-x*1.3+V(0,0,-.02))), Q(*(e*l*.75-x*2.2+V(0,0,-.4)))], r*.45, r*.1, i+51, 'iris', 3, 5)
    # the living limbs, to the left and behind
    B = [((-1.0,0,9.5), [(-4.5,.5,13.5),(-8.0,1.5,15.0),(-12.0,1.0,17.2),(-15.0,-.5,16.4)], .80, [(-9,1.6,17.6,3.2),(-13,.8,19.2,3.6),(-15.8,-.8,17.4,2.8),(-11,-1.6,16.2,2.4)]),
         ((-.3,.5,11.0), [(-2.5,2.5,16.0),(-4.0,4.5,19.5),(-7.0,5.5,22.5),(-8.5,5.0,24.5)], .75, [(-5,5.4,22.8,3.4),(-9,5,25.6,3.6),(-2.6,4,21.0,2.8),(-7.6,7.4,21.0,2.6)]),
         ((0,-.3,12.0), [(-1.5,-2.0,16.5),(-4.5,-3.0,19.0),(-6.5,-5.0,22.0),(-6.0,-6.5,23.2)], .70, [(-4.8,-3.4,21.0,3.2),(-6.8,-6.0,23.8,3.2),(-9.0,-3.2,20.0,2.6)]),
         ((.3,.2,12.5), [(.8,.8,17.0),(-.8,1.5,21.0),(.5,.5,24.5),(-.6,.8,26.6)], .72, [(-1.8,1.8,24.0,3.0),(-.4,.6,27.4,3.4),(2.0,1.2,22.6,2.4)])]
    for i, (s, K, r, C) in enumerate(B):
        P = [Q(*s)]+[Q(*p) for p in K]; root(M, P, r, r*.2, i+61, 'iris', 2 if FAR() else 3, 9, .2)
        for j, (x, y, z, cr) in enumerate(C):
            near = min(P[1:], key=lambda p: (p-Q(x,y,z)).length)
            root(M, [near, near.lerp(Q(x,y,z), .5)+V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(.2,1.0)), Q(x,y,z-.3)], r*.32, r*.08, i*9+j, 'iris', 3, 5)
            clump(M, Q(x,y,z), cr*1.24, i*17+j, int(cr*cr*36))
            if not FAR() and j % 2 == 0:
                p = Q(x,y,z); d = (p-near).normalized()
                for k in range(3): a = p+d*g.uniform(2.0,4.0)+V(g.uniform(-2.5,2.5), g.uniform(-2.5,2.5), g.uniform(-.5,2.2)); root(M, [near.lerp(p,.6), p.lerp(a,.6)+V(0,0,.6), a], .1, .015, i*29+j+k, 'iris', 2, 4)
    # the dead half, to the right: bare, pale and clawed
    D = [((1.0,0,9.0), [(4.5,-.8,12.0),(8.5,-.5,12.6),(11.5,-2.0,15.5),(15.0,-2.5,15.0)], .85), ((1.0,.4,11.5), [(3.5,1.5,16.0),(7.5,2.0,18.0),(9.0,3.5,22.0),(12.5,3.0,23.5)], .72),
         ((.6,-.2,12.5), [(2.8,-1.8,17.0),(3.0,-3.5,21.5),(5.5,-4.5,23.0),(5.0,-6.0,26.0)], .55), ((.9,.3,8.0), [(3.0,4.0,10.5),(6.0,6.5,11.0),(8.0,8.5,14.0)], .5)]
    for i, (s, K, r) in enumerate(D):
        P = [Q(*s)]+[Q(*p) for p in K]; root(M, P, r, r*.12, i+71, 'dusk', 2 if FAR() else 3, 8, .24)
        for j in range(1, len(P)-1):
            p = P[j]; d = (P[j+1]-P[j-1]).normalized(); side_ = V(-d.y, d.x, 0).normalized()*(1 if (i+j) % 2 else -1)
            a = p+side_*g.uniform(1.0,2.2)+d*.8+V(0,0,g.uniform(.6,2.2)); b = a+side_*g.uniform(.4,1.6)+d*g.uniform(.6,2.0)+V(0,0,g.uniform(-.6,2.0))
            root(M, [p, a, b], r*.34*(1-j*.14), .03, i*11+j, 'dusk', 3, 5)
            if not FAR():
                c = a.lerp(b, .3)+V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(.5,2.0)); root(M, [a, a.lerp(c,.5)+V(0,0,.5), c], r*.14, .02, i*13+j, 'dusk', 2, 4)
                if (i+j) % 2: vine(M, a, g.uniform(2.0, 4.5), i*7+j, (0,0,0))
        if not FAR():
            e = P[-1]
            for k in range(3): a = e+V(g.uniform(-.2,1.8), g.uniform(-1.6,1.6), g.uniform(-1.0,1.8)); root(M, [P[-2].lerp(e,.7), e.lerp(a,.5)+V(0,0,.4), a], .09, .015, i*19+k, 'dusk', 2, 4)
    # one great root leaps the yard to the wall on the right and one to the left: both over the head of a giant
    for i, (deg, r_) in enumerate(((132, 29.0), (222, 29.0))):
        e = at(deg, r_); a = Q(0,0,8.5); m = a.lerp(e, .5); s = 1 if i == 0 else -1
        root(M, [a, a.lerp(e,.25)+V(0,s*1.0,2.6), m+V(s*.6,0,3.4), a.lerp(e,.8)+V(-s*.5,0,4.6), e+V(0,0,6.4)-e.normalized()*.6, e+V(0,0,3.0), e-e.normalized()*1.6+V(0,0,-.8)], .7 if i == 0 else .55, .3, i+81, 'iris', 2 if FAR() else 4, 9, .24)
        for k in (.45, .65): p = a.lerp(e, k)+V(0,0,3.6 if k < .6 else 4.2); vine(M, p, g.uniform(2.0, 3.4), int(k*100)+i, (.1,.1,0))
    for i in range(8): a = i*tau/8+.3; mossy(M, Q(cos(a)*3.3, sin(a)*3.3, .15), g.uniform(.7,1.3), i+3, (1,1,.45))

# ---------------------------------------------------------------- halls of reeds
def arc_(w, h, t): return V(w*cos(t), 0, h*max(0, sin(t))**.78)
def bundle(M, P, r0, r1, seed, ties=True, m='fawn'):
    """Reeds tied into one: a ribbed staff with bands round it."""
    if FAR(): M.tube(m, P[::2] if len(P) % 2 else P, r0*1.1, 4, r1*1.1); return
    bm = bmesh.new(); R = []; n = len(P); x = V(0,1,0)
    for i, p in enumerate(P):
        d = (P[min(i+1,n-1)]-P[max(i-1,0)]).normalized(); x = (x-d*x.dot(d)).normalized(); y = d.cross(x); r = mix(r0, r1, i/(n-1)); R.append([bm.verts.new(p+(x*cos(k/10*tau)+y*sin(k/10*tau))*r*(1 if k % 2 else .72)) for k in range(10)])
    for a, b in zip(R, R[1:]):
        for k in range(10): bm.faces.new((a[k], a[(k+1)%10], b[(k+1)%10], b[k]))
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
    if ties:
        for i in range(1, n-1, 2): d = (P[i+1]-P[i-1]).normalized(); ring_(M, 'twig', P[i], d, mix(r0, r1, i/(n-1))*1.05, .05, 8, 4)
def mudhif(M, seed, L, w, h, pylons):
    """A hall along y, open at both ends: hoops of bundled reeds, a round roof of mats between them, torn here and there, and at each end tall bundles
    that stand over it like horns."""
    g = random.Random(seed); n = max(3, round(L/1.7))
    ys = [-L/2+L*i/n for i in range(n+1)]; T = [pi*i/14 for i in range(15)]
    for y in ys:
        P = [V(0,y,0)+arc_(w+.02, h+.02, t) for t in T]; P = [V(P[0].x, y, -.5)]+P+[V(P[-1].x, y, -.5)]
        bundle(M, P, .21, .21, seed+int(y*3))
    f = lambda u, v: V(0, mix(ys[0], ys[-1], u), 0)+arc_(w-.06, h-.08, pi*v)+V(0, 0, -.06*abs(sin(u*n*pi)))
    if FAR():
        V_ = [0, .12, .3, .5, .7, .88, 1]; drape(M, f, [i/n for i in range(n+1)], V_, 'twig', 'twig', (0,0,1), .05)
    else:
        holes = {(g.randrange(n), g.randrange(2, 9)) for _ in range(4)}
        for i in range(n):
            for j in range(11):
                if (i, j) in holes: continue
                m = 'iris' if j in (0, 3, 7, 10) else 'tawny' if (i+j) % 5 == 0 else 'twig'
                drape(M, f, [i/n, (i+.5)/n, (i+1)/n], [j/11, (j+.5)/11, (j+1)/11], m, 'twig', (0,0,1), .05)
        for v in (.17,.33,.5,.67,.83): M.tube('fawn', [V(0,y,0)+arc_(w+.14, h+.14, pi*v) for y in ys], .10, 6)
    for end in (-1, 1):
        y = end*(L/2+.28)
        for k, s in enumerate((-1, 1)):
            x = s*(w-.05); bundle(M, [V(x,y,-.5), V(x*.99,y,1.6), V(x*.98,y+end*.03,3.2), V(x*1.0,y+end*.1,h*.95), V(x*1.08,y+end*.2,h+pylons)], .40, .16, seed+k+end*3)
            stake(M, (x*1.08, y+end*.2, h+pylons-.2), (x*1.12, y+end*.24, h+pylons+.8), .16, 'fawn')
        # a lattice over the door, closed above the height of a head
        for k in range(-3, 4):
            x = k*w/4.2; top = arc_(w, h, math.acos(max(-1, min(1, x/w)))).z
            if top > 3.5: M.tube('fawn', [V(x, y-end*.2, 3.4), V(x, y-end*.2, top)], .07, 4)
        M.tube('fawn', [V(-w*.86, y-end*.2, 3.4), V(w*.86, y-end*.2, 3.4)], .12, 6)
        if FAR(): plane(M, 'house', [[V(-1.0,y,4.2),V(1.0,y,4.2),V(1.0,y,3.0),V(-1.0,y,3.0)], [V(1.0,y,4.2),V(-1.0,y,4.2),V(-1.0,y,3.0),V(1.0,y,3.0)]])
        else:
            a = lambda u, v, y=y, end=end: V((u-.5)*2.6, y+end*(.06+.06*sin(u*9)*v), 4.3-v*(1.15-.35*sin(u*pi*3)**2))
            drape(M, a, [i/9 for i in range(10)], [0,.5,1], 'house', 'house', (0,end,0), .025)
    if FAR(): return
    for i in range(9):   # spikes along the ridge
        y = -L/2+L*(i+.5)/9; stake(M, (0,y,h), (g.uniform(-.5,.5), y+g.uniform(-.2,.2), h+g.uniform(.6,1.1)), .06, 'fawn')
    M.box('leather', (w-.8, 0, .0), (.7, 2.2, .45), bevel=.04); M.box('house', (-w+.95, .9, 0), (1.0, 1.9, .08), bevel=.02)
    for x, y, r in ((-w+.6,-L*.3,.26),(-w+.75,-L*.3+.55,.2),(w-.65,L*.28,.3)): M.lathe('russet', (x,y,0), [(.02,0),(r*.6,0),(r,r*1.2),(r*.8,r*2.0),(r*.35,r*2.4),(r*.55,r*2.8),(.02,r*2.75)], 9)
@piece
def euphrates_hall(M): M.fine = 99; M.floor = .5; mudhif(M, 3, 10.0, 2.55, 4.9, 2.0)
@piece
def euphrates_hall_small(M): M.fine = 99; M.floor = .5; mudhif(M, 8, 7.0, 2.3, 4.3, 1.4)

# ---------------------------------------------------------------- water
CHANNEL = ((-8.6,-18.5),(-10.5,-13),(-8.0,-7),(-7.6,-1),(-8.8,5),(-6.0,11),(-5.4,18),(-4.6,24),(-4.9,28.4))
BRIDGES = (.26, .50, .70)
def poly(M, m, at_, r, h, n=10):
    cm = [at_+V(r*cos(i/n*tau), r*sin(i/n*tau), h) for i in range(n)]; plane(M, m, [cm])
@piece
def euphrates_channel(M):
    """The water that comes out from under the tree, in a low trough of stone through the yard and out under the wall. Built where it stands. Nobody has to
    climb: its lips are a hand high and flat stones lie across it."""
    M.fine = 99; M.floor = .6; P = Line([V(x,y,0) for x, y in CHANNEL], V(-40, 0, 0)); g = random.Random(4); W = .85
    n = int(P.len/(2.4 if FAR() else 1.0))
    for sd in (-1, 1):
        x = 0.
        while x < P.len-.2:
            l = g.uniform(.8, 1.7) if not FAR() else 4.0; e = min(x+l, P.len); h = .26+g.uniform(-.04,.02)
            def at_(s, z, side_, o=0., sd=sd): p, nn = P(s); return p+nn*(sd*(W+.17)+side_*(.17+o))+V(0,0,z)
            brick(M, 'ash', at_, x+.02, e-.02, -.3, h, .04)
            x = e
    bm = bmesh.new(); R = []
    for i in range(n+1): p, nn = P(P.len*i/n); R.append([bm.verts.new(p+nn*s*(W+.05)+V(0,0,.17)) for s in (1,-1)])
    for a, b in zip(R, R[1:]): f = bm.faces.new((a[0], b[0], b[1], a[1])); f.normal_update(); f.normal.z < 0 and f.normal_flip()
    put(M, 'water', bm, False)
    for t in BRIDGES:
        p, nn = P(P.len*t); d = V(-nn.y, nn.x, 0)
        for k in (-1, 0, 1):
            c = p+d*k*.72; hew(M, 'ash', [(c-nn*1.5+V(0,0,.25), d*.34, V(0,0,.04)), (c+V(0,0,.28), d*.33, V(0,0,.04)), (c+nn*1.5+V(0,0,.24), d*.35, V(0,0,.04))], k+int(t*9), .0, .08, True)
    # the spring: a round basin, and the rim of it broken
    s = P(0)[0]
    for i in range(11):
        a = i/11*tau; c = s+V(cos(a)*2.3, sin(a)*2.3, 0); t_ = V(-sin(a), cos(a), 0)
        hew(M, 'ash', [(c+V(0,0,-.3), t_*.66, V(cos(a),sin(a),0)*.28), (c+V(0,0,.27+.03*sin(i*3)), t_*.62, V(cos(a),sin(a),0)*.25)], i, .02, .2, True)
    poly(M, 'water', s, 2.2, .19, 14)
    if FAR(): return
    for i in range(16):
        t = g.random()*P.len; p, nn = P(t); sd = g.choice((-1,1)); mossy(M, p+nn*sd*(W+.35)+V(0,0,.05), g.uniform(.2,.45), i, (1,1,.45), g.choice(('laurel','stem')))
    for i in range(14):
        t = g.random()*P.len; p, nn = P(t); c = p+nn*g.uniform(-.6,.6)+V(0,0,.19); poly(M, 'laurel', c, g.uniform(.1,.22), .0, 7)
@piece
def euphrates_reeds(M):
    """A stand of reeds with their brown heads."""
    M.fine = 99; M.floor = .7; g = random.Random(6); bm = bmesh.new()
    for i in range(10 if FAR() else 56):
        a = g.uniform(0, tau); r = .7*math.sqrt(g.random()); h = g.uniform(1.0, 2.5); p = V(cos(a)*r, sin(a)*r*.7, -.1); o = V(cos(a), sin(a), 0)*g.uniform(.05,.35); x = V(-sin(a), cos(a), 0)*(.05 if FAR() else .025)
        q = [bm.verts.new(v) for v in (p-x, p+x, p+o*.35+V(0,0,h*.62)+x*.7, p+o*.35+V(0,0,h*.62)-x*.7, p+o+V(0,0,h))]; bm.faces.new(q[:4]); bm.faces.new((q[3], q[2], q[4]))
        if i % 6 == 0 and not FAR(): M.tube('fawn', [p+o*.35+V(0,0,h*.62), p+o*.9+V(0,0,h*.98)], .012, 3); M.tube('russet', [p+o*.75+V(0,0,h*.90), p+o*.92+V(0,0,h*1.12)], .05, 6, .035)
    put(M, 'laurel', bm, False)

# ---------------------------------------------------------------- fallen things
def drum_(M, m, c, d, r, l, seed, flute=True):
    """A drum of a pillar, lying or standing: a fluted roll from c along d."""
    c, d = V(*c), V(*d).normalized(); x = d.cross(V(0,0,1)); x = x.normalized() if x.length > 1e-3 else V(1,0,0); y = d.cross(x); seg = 7 if FAR() else 24; g = random.Random(seed); bm = bmesh.new(); R = []
    for t, k in ((0,.9),(.04,1),(.96,1),(1,.9)):
        R.append([bm.verts.new(c+d*l*t+(x*cos(i/seg*tau)+y*sin(i/seg*tau))*r*k*(1-.07*(i % 2)*(not FAR()))*(1+(g.uniform(-.05,.02) if t in (0,1) else 0))) for i in range(seg)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i])) for i in range(seg)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def capital(M, c, s, seed, turn=0.):
    c = V(*c); e = Matrix.Rotation(turn, 3, 'Z'); hew(M, 'ash', [(c+V(0,0,z), e @ V(w*s,0,0), e @ V(0,w*s,0)) for z, w in ((0,.55),(.25,.62),(.45,.85),(.75,.85))], seed, .02, .1, True)
@piece
def euphrates_pillar_fallen(M):
    """8 m of pillar that came down, along x: its drums lie a little apart, the head at the far end, roots over it."""
    M.fine = 99; M.floor = .5
    for i, (x, l, dy, dz, a) in enumerate(((-4.0,2.1,.0,.62,.02),(-1.75,1.8,.18,.55,-.07),(.25,1.9,-.1,.58,.09),(2.4,1.2,.35,.48,-.25))):
        drum_(M, 'ash', (x, dy, dz), (1, a, -.02 if i < 3 else -.1), .66, l, i+1)
    capital(M, (4.3,.4,-.15), 1.15, 3, .5)
    root(M, [V(-2.6,-1.6,-.6), V(-2.3,-.8,.9), V(-2.0,.1,1.45), V(-1.6,.9,.8), V(-1.2,1.6,-.5)], .26, .16, 4, 'iris', 3, 7)
    root(M, [V(1.5,1.5,-.5), V(1.2,.6,1.0), V(1.0,-.1,1.35), V(.4,-.9,.6), V(-.3,-1.3,-.4)], .2, .1, 9, 'iris', 3, 6)
    if FAR(): return
    for x, y, r in ((-3,.3,.6),(.9,-.3,.55),(3.0,.6,.45),(-1,.9,.35)): mossy(M, (x,y,1.05 if y < .5 else .2), r, int(x*7)+30, (1,1,.35))
    for i in range(10): g = random.Random(i); cobble(M, 'ash', (g.uniform(-4,4), g.choice((-1,1))*g.uniform(.8,1.5), .06), g.uniform(.1,.24), i, sub=1)
@piece
def euphrates_pillar(M):
    """One that still stands, broken off, a root wound round it."""
    M.fine = 99; M.floor = .5
    hew(M, 'ash', [(V(0,0,z), V(w,0,0), V(0,w,0)) for z, w in ((-.4,1.05),(.45,1.02),(.55,.85))], 1, .03, .2, True)
    for i, (z, h) in enumerate(((.55,1.7),(2.27,1.6),(3.9,1.75),(5.67,1.0))): drum_(M, 'ash', (.03*i*(-1)**i, .02*i, z), (.015*i, -.01*i, 1), .66-.02*i, h, i+11)
    cobble(M, 'ash', (.2,.05,6.75), .55, 8, (1,1,.8), 1)
    P = [V(cos(i*.95)*(1.6 if i == 0 else .80), sin(i*.95)*(1.6 if i == 0 else .80), -.5+i*.62) for i in range(13)]; root(M, P, .27, .07, 3, 'iris', 3, 7)
    root(M, [V(-1.7,.6,-.4), V(-.8,.3,.7), V(-.7,-.2,2.2), V(-.2,-.75,3.6)], .2, .06, 7, 'iris', 3, 6)
    for i, a in enumerate((.6, 2.9, 4.7)): vine(M, (cos(a)*.75, sin(a)*.75, 6.3-i*.5), 2.4+i*.5, i+3, (cos(a), sin(a), 0))
@piece
def euphrates_rubble(M):
    """What lies where a wall was: blocks tumbled, none of them higher than a step."""
    M.fine = 99; M.floor = .5; g = random.Random(17)
    for i in range(7 if FAR() else 22):
        x, y = g.uniform(-1.6,1.6), g.uniform(-1.0,1.0); a = g.uniform(0,tau); s = g.uniform(.3,.75)*(1.4 if FAR() else 1); e = V(cos(a), sin(a), g.uniform(-.25,.25)); n = V(-sin(a), cos(a), g.uniform(-.2,.2))
        hew(M, 'fawn' if i % 3 else 'ash', [(V(x,y,-.25), e*s*.6, n*s*.36), (V(x+g.uniform(-.1,.1),y,g.uniform(.05,.18)), e*s*.55, n*s*.33)], i, .025, .12, True)
    for i in range(0 if FAR() else 26): cobble(M, 'ash', (g.uniform(-2.8,2.8), g.uniform(-1.4,1.4), .03), g.uniform(.07,.18), i+50, sub=1)
    for i in range(3 if FAR() else 7): mossy(M, (g.uniform(-2,2), g.uniform(-1,1), 0), g.uniform(.3,.6), i+9, (1,1,.2), 'sepal')

# ---------------------------------------------------------------- what the house has put there
@piece
def euphrates_perch(M):
    """A sentry's nest of reeds on four leaning staves, its floor 7 high: taller than the wall."""
    M.fine = 99; M.floor = .5; H = 7.2
    for i, (x, y) in enumerate(((-1,-1),(1,-1),(1,1),(-1,1))):
        bundle(M, [V(x*1.45,y*1.45,-.5), V(x*1.28,y*1.28,1.8), V(x*1.12,y*1.12,4.0), V(x*1.0,y*1.0,H), V(x*.98,y*.98,H+2.0)], .22, .14, i)
    for z, w in ((3.6,1.16),(H,1.0)):
        for a, b in (((-1,-1),(1,-1)),((1,-1),(1,1)),((1,1),(-1,1)),((-1,1),(-1,-1))): M.tube('fawn', [V(a[0]*w*1.15,a[1]*w*1.15,z), V(b[0]*w*1.15,b[1]*w*1.15,z)], .1, 4 if FAR() else 6)
    if not FAR():
        for a, b in (((-1,-1),(1,-1)),((1,-1),(1,1)),((-1,1),(-1,-1))): M.tube('fawn', [V(a[0]*1.35,a[1]*1.35,.6), V(b[0]*1.2,b[1]*1.2,3.5)], .08, 5); M.tube('fawn', [V(b[0]*1.35,b[1]*1.35,.6), V(a[0]*1.2,a[1]*1.2,3.5)], .08, 5)
    M.box('fawn', (0,0,H), (2.8,2.8,.16), bevel=.02)
    for s in range(4):
        R = Matrix.Rotation(s*pi/2, 3, 'Z')
        for i in range(4 if FAR() else 9):
            u = -1.3+2.6*(i+.5)/(4 if FAR() else 9); stake(M, R @ V(u, 1.3, H+.1), R @ V(u*1.1, 1.75, H+1.25+.15*(i % 2)), .08)
        M.tube('fawn', [R @ V(-1.4,1.5,H+.65), R @ V(1.4,1.5,H+.65)], .08, 4)
    top = V(0,0,H+3.4); seg = 6 if FAR() else 16; bm = bmesh.new(); t = bm.verts.new(top); q = [bm.verts.new((cos(i/seg*tau)*1.9*(1+.08*(i % 2)), sin(i/seg*tau)*1.9*(1+.08*(i % 2)), H+1.95-.2*(i % 2))) for i in range(seg)]; c = bm.verts.new((0,0,H+2.5))
    for i in range(seg): bm.faces.new((q[i], q[(i+1)%seg], t)); bm.faces.new((q[(i+1)%seg], q[i], c))
    put(M, 'twig', bm, False); M.tube('fawn', [top+V(0,0,-.3), top+V(0,0,1.6)], .07, 5, .02)
    f = lambda u, v: top+V(.1+u*2.0, .12*sin(u*6)*u, 1.45-u*.2-v*(.75-.6*u))
    if FAR(): return plane(M, 'house', [[f(0,0),f(1,0),f(1,1),f(0,1)], [f(1,0),f(0,0),f(0,1),f(1,1)]])
    drape(M, f, [i/6 for i in range(7)], [0,.5,1], 'house', 'house', (0,1,0), .02)
    hanging_at(M, V(0,1.55,H+.1), V(0,1,0), 1.7, 3.0, 5)
@piece
def euphrates_standard(M):
    """A long green cloth from a crooked pole with spikes."""
    M.fine = 99; M.floor = .6; P = [V(0,0,-.5), V(.05,0,2.2), V(-.03,.02,4.4), V(.02,0,6.4)]
    limb(M, 'twig', P, .13, .08, 4 if FAR() else 8, .08, 3); stake(M, (0,0,6.3), (.05,0,7.3), .09, 'twig', 'quilt')
    M.tube('twig', [V(-.85,.08,6.05), V(.85,.08,6.2)], .07, 4 if FAR() else 6)
    for s in (-1, 1): stake(M, (s*.8,.08,6.1), (s*1.25,.1,6.65), .06, 'twig', 'quilt')
    if FAR(): return plane(M, 'house', [[V(-.7,.12,6),V(.7,.12,6),V(.6,.12,2.8),V(-.6,.12,2.8)], [V(.7,.12,6),V(-.7,.12,6),V(-.6,.12,2.8),V(.6,.12,2.8)]])
    f = lambda u, v: V((u-.5)*1.4*(1-.12*sin(v*pi)), .14+.09*sin(u*8+v*4)*(.2+v), 6.05+.12*(u-.5)-v*(3.6-1.0*sin(u*pi*2)**2*ease(.6,1,v)))
    drape(M, f, [i/8 for i in range(9)], [j/9 for j in range(10)], lambda i, j: 'house', 'house', (0,1,0), .02)
    for i in range(4): cobble(M, 'ash', (cos(i*1.6)*.35, sin(i*1.6)*.35, .1), .24, i+2, (1,1,.8), 1)
@piece
def euphrates_fire(M):
    """A bowl of embers on three crossed staves, at the height of a face."""
    M.fine = 99; M.floor = .5
    for i in range(3): a = i/3*tau; e = V(cos(a), sin(a), 0); M.tube('twig', [e*.62+V(0,0,-.2), e*-.30+V(0,0,1.75)], .07, 4 if FAR() else 6)
    M.lathe('dark', (0,0,1.35), [(.02,0),(.34,.05),(.58,.28),(.62,.42),(.54,.42),(.48,.32),(.02,.30)], 7 if FAR() else 14)
    for i in range(3 if FAR() else 9): a = i*2.4; r = .28*math.sqrt(i/9); cobble(M, 'glow', (cos(a)*r, sin(a)*r, 1.70), .15 if i else .22, i, (1,1,.9), 1)
    if not FAR():
        for i in range(5): a = i*1.26; h = .45+.25*(i % 2); M.tube('glow', [V(cos(a)*.18, sin(a)*.18, 1.7), V(cos(a)*.10+.06*sin(i), sin(a)*.10, 1.7+h)], .10, 5, .004)
@piece
def euphrates_stakes(M):
    """4 m of pales along x, their points to +y: that way out."""
    M.fine = 99; M.floor = .5; g = random.Random(9); n = 6 if FAR() else 11
    for i in range(n):
        x = -2+4*(i+.5)/n+g.uniform(-.1,.1); stake(M, (x, -.35, -2.5), (x+g.uniform(-.25,.25), g.uniform(.5,.85), g.uniform(1.2,2.1)), .12 if FAR() else g.uniform(.09,.13))
    M.tube('twig', [V(-2.1,-.02,.55), V(0,.0,.62), V(2.1,-.02,.5)], .09, 4 if FAR() else 6)
@piece
def euphrates_thorns(M):
    M.fine = 99; M.floor = .5
    for x, y, r, s in ((-1.3,0,1.2,1),(.3,.2,1.5,2),(1.7,-.1,1.0,3)): thornbush(M, (x,y,0), r, s)
@piece
def euphrates_boat(M):
    """A black reed boat drawn up, its ends high and sharp. Along x, 6 m."""
    M.fine = 99; M.floor = .5; n = 6 if FAR() else 14
    def f(u, v):
        x = (u-.5)*6.0; k = max(0, 1-abs(2*u-1)**2.2); a = pi*v; return V(x, -cos(a)*.85*k, .62+1.3*abs(2*u-1)**4-sin(a)*.62*k)
    drape(M, f, [i/n for i in range(n+1)], [j/6 for j in range(7)] if not FAR() else [0,.5,1], 'iris', 'fawn', (0,0,-1), .07)
    for v in (0, 1): M.tube('tawny', [f(i/n, v) for i in range(n+1)], .1, 4 if FAR() else 6)
    for s, u in ((-1,0),(1,1)): p = f(u, .5); stake(M, p-V(0,0,.1), p+V(s*.45,0,.85), .10, 'tawny')
    if FAR(): return
    for x in (-1.2, .2, 1.4): M.box('fawn', (x,0,.45), (.18,1.4,.07), bevel=.01)
    for k in range(2): M.tube('fawn', [V(-2.2,-.3+k*.35,.75), V(1.8,.2+k*.3,.62)], .045, 5)
@piece
def euphrates_wares(M):
    """Jars, sheaves of cut reeds and fishing spears."""
    M.fine = 99; M.floor = .45
    if FAR(): M.box('russet', (-.6,0,0), (1.2,.8,.8), bevel=.1); bundle(M, [V(1.0,0,-.1), V(1.0,0,1.0), V(1.0,.2,2.0)], .3, .18, 1); return
    for x, y, r, h in ((-1.0,0,.34,1.1),(-.42,-.2,.28,.85),(-.66,.4,.22,.66)): M.lathe('russet', (x,y,0), [(.02,0),(r*.5,0),(r*.96,h*.36),(r,h*.52),(r*.8,h*.74),(r*.4,h*.86),(r*.4,h*.94),(r*.58,h),(.02,h*.96)], 10)
    for i, (x, y) in enumerate(((.7,0),(1.3,.15),(1.0,-.4))): bundle(M, [V(x,y,-.1), V(x+.02,y,.7), V(x+.1,y+.05,1.4), V(x+.22,y+.1,2.0)], .24, .2, i)
    for i in range(4): x = .1+i*.14; M.tube('twig', [V(x,.5,0), V(x+.3,.05,2.7)], .03, 4); stake(M, (x+.3,.05,2.6), (x+.34,0,3.05), .05, 'dark', 'quilt')
@piece
def euphrates_creeper(M):
    """Roots that run along the ground under the paving and come up again, with moss and grass between. Lower than a step."""
    M.fine = 99; M.floor = .7; g = random.Random(23)
    for k, (a, l) in enumerate(((.2,4.2),(1.5,3.0),(2.9,4.6),(4.1,2.6),(5.2,3.6))):
        e = V(cos(a), sin(a), 0); x = V(-e.y, e.x, 0); P = [V(0,0,.02)]+[e*l*t+x*g.uniform(-.7,.7)+V(0,0,g.uniform(-.02,.1)) for t in (.35,.65)]+[e*l+x*g.uniform(-.8,.8)+V(0,0,-.15)]
        if FAR(): continue
        root(M, P, .14, .04, k+90, 'iris', 3, 4, .2)
        if not FAR(): root(M, [P[1], P[1]+x*g.uniform(.6,1.4)*(1 if k % 2 else -1)+e*.5+V(0,0,.02), P[1]+x*g.uniform(1.4,2.2)*(1 if k % 2 else -1)+e*1.1+V(0,0,-.1)], .06, .015, k+95, 'iris', 2, 4)
    for i in range(2 if FAR() else 8): mossy(M, (g.uniform(-2.6,2.6), g.uniform(-2.6,2.6), .02), g.uniform(.35,.9), i+61, (1,.8,.12), 'laurel' if i % 3 == 0 else 'sepal')
    if FAR(): return
    bm = bmesh.new()
    for c in range(6):
        o = V(g.uniform(-2.6,2.6), g.uniform(-2.6,2.6), 0)
        for i in range(7):
            p = o+V(g.uniform(-.25,.25), g.uniform(-.25,.25), 0); x = V(g.uniform(-1,1), g.uniform(-1,1), 0).normalized()*.03; bm.faces.new([bm.verts.new(q) for q in (p-x, p+x, p+V(g.uniform(-.15,.15), g.uniform(-.15,.15), g.uniform(.15,.27)))])
    put(M, 'laurel', bm, False)
@piece
def euphrates_flags(M):
    """Old paving with the grass coming through."""
    M.fine = 99; M.floor = .8
    if FAR(): return plane(M, 'ash', [[V(-.4,-.4,.02),V(.4,-.4,.02),V(.4,.4,.02),V(-.4,.4,.02)]])
    g = random.Random(2)
    for i, (x, y, a, b) in enumerate(((-.6,-.5,.5,.42),(.55,-.55,.45,.36),(-.45,.45,.55,.40),(.6,.4,.40,.46),(1.35,-.05,.28,.3))):
        hew(M, 'ash', [(V(x,y,-.1), V(a,.04*sin(i*3),0), V(0,b,0)), (V(x,y,.045), V(a*.93,.04*sin(i*3),0), V(0,b*.93,0))], i+1, .03, .12, True)

# what is only a detail takes the material of what it is on: every material is a draw
FOLD = dict(euphrates_gate={'quilt':'fawn','stem':'laurel','leather':'iris','twig':'iris'}, euphrates_wall_east={'stem':'sepal','leather':'iris'}, euphrates_wall_back={'stem':'sepal','leather':'iris'}, euphrates_wall_west={'stem':'sepal','leather':'iris'}, euphrates_tree={'stem':'bough','laurel':'bough'}, euphrates_hall={'russet':'fawn','leather':'twig'}, euphrates_hall_small={'russet':'fawn','leather':'twig'},
    euphrates_pillar_fallen={'stem':'laurel'}, euphrates_perch={'leather':'fawn'}, euphrates_standard={'quilt':'twig','ash':'twig'}, euphrates_boat={'tawny':'fawn'}, euphrates_wares={'dark':'twig','quilt':'twig','tawny':'russet'},
    euphrates_creeper={}, euphrates_channel={'stem':'laurel'}, euphrates_stakes={'quilt':'fawn'}, euphrates_thorns={})

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ([k for k in REG if k in sys.argv[1:] or k.removesuffix('_far') in sys.argv[1:]] or REG):
        f, camps.FAR = REG[n]; M = Model(n); f(M); fold(M, FOLD.get(n.removesuffix('_far'), {})); report(M, OUT)
