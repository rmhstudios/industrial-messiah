"""The fortresses of the houses, in pieces: python3 tools/blender/forts.py [name ...]
scripts/sim/forts.gd says where each goes. A piece looks to +y. Every piece is one MultiMesh and each material on it one more draw.
NAME_far is the same for the distance. What stands beyond 28 m goes 2.5 m into the ground, so walls and towers all do.
Gihon: two round walls, one within the other, eight heavy towers of two heights and a needle. Old dark stone that the weather has stained, iron thorns, a few thin sickles, long blue cloths, lamps that are shuttered.
A ring piece stands on its circle (R30, R12): its middle is on the circle and +y looks out. The two walls of the hidden gate are built where they stand,
in the frame of the fortress, and are placed at its middle."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import camps
from camps import V, mix, ease, drape, hew, cobble, shut, line, report, Model, noise, Matrix, bmesh
from eden import put, ring_, beam, limb
from keeps import Stone, plane, fold
sin, cos, pi, tau, rad = math.sin, math.cos, math.pi, math.tau, math.radians
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models/forts'); REG = {}; DEEP = -2.5
R30, R12, A30, A12 = 30.0, 11.7, rad(7.5), rad(15.0)   # the circles of the walls and how much of them one piece takes
def piece(f): REG[f.__name__] = (f, False); REG[f.__name__+'_far'] = (f, True); return f
def FAR(): return camps.FAR

# ---------------------------------------------------------------- masonry that follows any line
def arc(R, a):
    """A piece of a circle whose middle lies at (0, -R): s in metres from -a/2 to a/2 -> (point, the way out)."""
    def P(s): t = s/R; return V(R*sin(t), R*cos(t)-R, 0), V(sin(t), cos(t), 0)
    return P, -R*a/2, R*a/2
def along(K, n=10):
    """A smooth way through [(angle from the field in degrees, how far from the middle)], in the frame of the fortress. Out is away from the middle."""
    Q = []
    for i in range(len(K)-1):
        a, b, c, d = K[max(i-1,0)], K[i], K[i+1], K[min(i+2,len(K)-1)]
        for j in range(n): t = j/n; t2, t3 = t*t, t*t*t; cr = lambda k: .5*((2*b[k])+(c[k]-a[k])*t+(2*a[k]-5*b[k]+4*c[k]-d[k])*t2+(3*b[k]-a[k]-3*c[k]+d[k])*t3); Q.append((cr(0), cr(1)))
    Q.append(K[-1]); Q = [V(r*sin(rad(t)), r*cos(rad(t)), 0) for t, r in Q]; L = [0.]
    for p, q in zip(Q, Q[1:]): L.append(L[-1]+(q-p).length)
    def P(s):
        i = 0
        while i < len(Q)-2 and L[i+1] < s: i += 1
        k = (s-L[i])/max(L[i+1]-L[i], 1e-6); p = Q[i].lerp(Q[i+1], k); d = (Q[i+1]-Q[i]).normalized(); n = V(-d.y, d.x, 0); return p, n if n.dot(p) > 0 else -n
    return P, 0., L[-1]
def Z(p, z): return V(p.x, p.y, z)
def quad(bm, *q): bm.faces.new([bm.verts.new(p) for p in q])
def finish(M, m, bm, out=None):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); put(M, m, bm, False)
def blocks(M, m, P, s0, s1, rows, half, sd, long=1.7, seed=1, c=.07, deep=.09, lump=.035, stain=None, much=.3):
    """One face of a wall in blocks. rows: the joints between the courses. half(z): how far the face is from the line. sd: 1 the outer face, -1 the inner.
    stain: what the blocks are made of that the weather has darkened, in patches."""
    B_ = {}; g = random.Random(seed*13+sd)
    for i, (z0, z1) in enumerate(zip(rows, rows[1:])):
        n = max(1, round((s1-s0)/(long*g.uniform(.85,1.15)))); K = [s0]+[s0+(s1-s0)*(k+g.uniform(-.22,.22)+(.0 if i % 2 else .3))/n for k in range(1, n+(i % 2 == 0))]+[s1]; K = sorted(k for k in K if s0 <= k <= s1)
        for a, b in zip(K, K[1:]):
            if b-a < .12: continue
            mm = stain if stain and noise.noise(V((a+b)*.21+seed*3.7, z0*.42+sd*9, .5))+g.uniform(-.12,.12) > much else m; bm = B_.setdefault(mm, bmesh.new())
            j = g.uniform(-lump, lump); k = max(1, math.ceil((b-a)/1.1))
            def at(s, z, o): p, nn = P(s); return Z(p+nn*sd*(half(z)+o), z)
            B = [a+(b-a)*t/k for t in range(k+1)]; F = [a+c]+B[1:-1]+[b-c]; lo, hi = z0+c, z1-c
            for t in range(k):
                q = [at(B[t], z0, -deep), at(B[t+1], z0, -deep), at(F[t+1], lo, j), at(F[t], lo, j)]; quad(bm, *q[::-sd])
                q = [at(F[t], lo, j), at(F[t+1], lo, j), at(F[t+1], hi, j), at(F[t], hi, j)]; quad(bm, *q[::-sd])
                q = [at(F[t], hi, j), at(F[t+1], hi, j), at(B[t+1], z1, -deep), at(B[t], z1, -deep)]; quad(bm, *q[::-sd])
            quad(bm, *[at(a, z0, -deep), at(F[0], lo, j), at(F[0], hi, j), at(a, z1, -deep)][::-sd])
            quad(bm, *[at(F[-1], lo, j), at(b, z0, -deep), at(b, z1, -deep), at(F[-1], hi, j)][::-sd])
    for mm, bm in B_.items(): finish(M, mm, bm)
def band(M, m, P, s0, s1, prof, n=0, caps=True):
    """A moulding along the line: prof [(out from the line, z)], counterclockwise as seen from s1 (out to the right)."""
    n = n or max(1, math.ceil((s1-s0)/(2.0 if FAR() else 1.0))); bm = bmesh.new(); R = []
    for i in range(n+1): p, nn = P(s0+(s1-s0)*i/n); R.append([bm.verts.new(Z(p+nn*o, z)) for o, z in prof])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%len(prof)], b[(k+1)%len(prof)], b[k])) for k in range(len(prof))]
    if caps: bm.faces.new(R[0]); bm.faces.new(R[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def streaks(M, P, s0, s1, z, half, sd, seed, n=3, long=2.6, m='pit', off=.11):
    """What the rain has washed down the face from the joint at z."""
    if FAR(): return
    g = random.Random(seed*7+sd); F = []
    for i in range(n):
        s = s0+(s1-s0)*(i+g.uniform(.15,.85))/n; w = g.uniform(.07,.17); l = long*g.uniform(.35,1.0)
        def at(ds, dz): p, nn = P(s+ds); return Z(p+nn*sd*(half(z-dz)+off), z-dz)
        for q in ([at(-w,0), at(w,0), at(w*.5,l*.55), at(-w*.5,l*.55)], [at(-w*.5,l*.55), at(w*.5,l*.55), at(w*.06,l), at(-w*.06,l)]): F.append(q[::sd])
    plane(M, m, F)
def corbels(M, m, P, s0, s1, z, half, sd, every=1.0, out=.34, h=.62):
    """Stone teeth under what hangs over."""
    if FAR(): return
    n = max(1, round((s1-s0)/every)); bm = bmesh.new()
    for i in range(n):
        s = s0+(s1-s0)*(i+.5)/n; p, nn = P(s); x = V(nn.y, -nn.x, 0)*.17; c = p+nn*sd*(half(z)-.02)+V(0,0,z); o = nn*sd*out
        A = [bm.verts.new(v) for v in (c-x+V(0,0,-h), c-x+o+V(0,0,-h*.25), c-x+o, c-x)]; B = [bm.verts.new(v.co+x*2) for v in A]
        bm.faces.new(A); bm.faces.new(B[::-1])
        for k in range(3): bm.faces.new((A[k+1], A[k], B[k], B[k+1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def spike(M, a, b, r=.07, m='pit'):
    """An iron thorn."""
    a, b = V(*a), V(*b); M.tube(m, [a, a.lerp(b,.55)+V(0,0,-(b-a).length*.04), b], r, 3 if r < .1 else 4, .004)
def sickle(M, c, r, w=.34, t=.12, turn=0., m='pit'):
    """A thin new moon of dark iron, horns up, sharp at both ends. c: its lowest point."""
    n = 18 if not FAR() else 6; bm = bmesh.new(); Q = Matrix.Translation(V(*c)+V(0,0,r)) @ Matrix.Rotation(turn, 4, 'Z'); R = []
    for i in range(n+1):
        u = i/n; a = mix(-rad(128), rad(128), u); d = V(sin(a), 0, -cos(a)); k = max(0, 1-(2*u-1)**2)**.85; wd = max(r*w*k, .015); th = max(t*k**.6, .012)
        o = d*r; mid = d*(r-wd*.55); R.append([bm.verts.new(Q @ p) for p in (o, mid+V(0,th/2,0), d*(r-wd), mid-V(0,th/2,0))])
    for p, q in zip(R, R[1:]): [bm.faces.new((p[k], p[(k+1)%4], q[(k+1)%4], q[k])) for k in range(4)]
    bm.faces.new(R[0]); bm.faces.new(R[-1][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def blade(M, m, P, s, o, w, h, t, lean=0., z=0.):
    """A merlon like the head of a lance, standing on the wall."""
    p, n = P(s); p = p+V(0,0,z); x = V(n.y, -n.x, 0); K = ((-.5,0),(-.5,.36),(-.24,.50),(-.20,.68),(0,1),(.20,.68),(.24,.50),(.5,.36),(.5,0)) if not FAR() else ((-.5,0),(0,1),(.5,0)); bm = bmesh.new()
    F = [bm.verts.new(p+n*(o+t/2+lean*v)+x*u*w+V(0,0,v*h)) for u, v in K]; B = [bm.verts.new(p+n*(o-t/2+lean*v)+x*u*w+V(0,0,v*h)) for u, v in K]; bm.faces.new(F); bm.faces.new(B[::-1])
    for i in range(len(K)): j = (i+1) % len(K); bm.faces.new((F[j], F[i], B[i], B[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def ends(M, m, P, s, half, z0, z1, sd):
    """Closes a wall that ends in the open."""
    p, n = P(s); zs = [z0, 0, 1.6, z1]; bm = bmesh.new()
    for a, b in zip(zs, zs[1:]): q = [Z(p+n*half(a), a), Z(p-n*half(a), a), Z(p-n*half(b), b), Z(p+n*half(b), b)]; quad(bm, *q[::sd])
    put(M, m, bm, False)

# ---------------------------------------------------------------- the outer wall
def half30(z): return .72+.58*max(0, 1-z/3.4)**1.5 if z > 0 else 1.30
OTOP = 6.7
def outer(M, P, s0, s1, seed, free=(False, False), half30=half30):
    """8.6 to the points of its lances. Old dark stone that the weather has stained, a foot that leans out, a crown that hangs over both sides on teeth of stone, iron thorns under it."""
    top = OTOP
    if FAR():
        h = half30; Zs = (DEEP, 0, 2.45, top)
        for a, b in zip(Zs, Zs[1:]):
            m = 'pit' if b <= 0 else 'dusk'
            n = max(1, math.ceil((s1-s0)/4.5))
            for i in range(n):
                (p, np_), (q, nq) = P(s0+(s1-s0)*i/n), P(s0+(s1-s0)*(i+1)/n); bm = bmesh.new()
                for sd in (1,-1): f = [Z(p+np_*sd*h(a), a), Z(q+nq*sd*h(a), a), Z(q+nq*sd*h(b), b), Z(p+np_*sd*h(b), b)]; quad(bm, *f[::-sd])
                put(M, m, bm, False)
    else:
        for sd in (1,-1):
            blocks(M, 'dusk', P, s0, s1, (DEEP, 0, .85, 1.65, 2.45), half30, sd, 1.25, seed+sd, c=.11, deep=.16, lump=.085, stain='pit', much=.62)
            blocks(M, 'dusk', P, s0, s1, (2.45, 3.25, 4.05, 4.95, 5.85, top), half30, sd, 1.3 if sd > 0 else 1.6, seed+2+sd, c=.08, deep=.12, lump=.055, stain='pit', much=.54)
            streaks(M, P, s0, s1, top, half30, sd, seed, 4, 3.0); streaks(M, P, s0, s1, 4.05, half30, sd, seed+1, 2, 1.6)
        h = half30(2.45); band(M, 'ash', P, s0, s1, [(h-.10,2.36),(h+.16,2.40),(h+.07,2.62),(h-.10,2.64)], caps=free[0] or free[1])
    band(M, 'rubber', P, s0, s1, [(-.66,top),(.66,top),(1.00,top+.30),(1.00,top+.74),(.74,top+.84),(-.74,top+.84),(-1.00,top+.74),(-1.00,top+.30)], caps=free[0] or free[1])
    corbels(M, 'rubber', P, s0, s1, top+.30, lambda z: .70, 1, .98, .34, .85); corbels(M, 'rubber', P, s0, s1, top+.30, lambda z: .70, -1, 1.3, .30, .7)
    n = max(1, round((s1-s0)/1.55)); g = random.Random(seed)
    for i in range(n): blade(M, 'pit', P, s0+(s1-s0)*(i+.5)/n, .70, 1.00, 1.38*g.uniform(.86,1.08), .46, .08, top+.60)
    if not FAR() and not (free[0] or free[1]):   # the fold stands too near the edge of the rock for thorns
        for i in range(n):
            p, nn = P(s0+(s1-s0)*(i+.5)/n); c = p+nn*.95+V(0,0,top+.38); spike(M, c, c+nn*.85+V(0,0,-.38), .075)
    for i, e in enumerate(free):
        if e: ends(M, 'dusk', P, (s0, s1)[i], half30, DEEP, top, -1 if i else 1)
@piece
def gihon_wall(M):
    M.fine = 99; M.floor = .5; P, a, b = arc(R30, A30); outer(M, P, a, b, 3)
@piece
def gihon_wall_b(M):
    """With a great pier outside that ends in a lance of its own, and slits high up beside it."""
    M.fine = 99; M.floor = .5; P, a, b = arc(R30, A30); outer(M, P, a, b, 11)
    hew(M, 'rubber', [(V(0,y,z),V(w,0,0),V(0,d,0)) for z, y, w, d in ((DEEP,1.20,.80,.82),(0,1.20,.76,.80),(2.4,1.05,.62,.55),(2.7,.95,.52,.45),(6.0,.90,.44,.36),(7.9,1.05,.40,.34),(8.3,1.05,.52,.44),(8.6,1.05,.40,.32),(10.3,1.10,.03,.03))], 2, 0, .2, True)
    hew(M, 'rubber', [(V(1.3,y-.19,z),V(w,0,0),V(0,d,0)) for z, y, w, d in ((-.4,-1.45,.58,.55),(0,-1.45,.54,.52),(3.0,-1.05,.42,.40),(6.6,-.92,.34,.28),(7.0,-.80,.24,.18))], 6, 0, .16)
    if FAR(): return
    for x in (-1.35, 1.35):
        y = half30(5.0)+.10; plane(M, 'ash', [[V(x+.24,y,4.45),V(x-.24,y,4.45),V(x-.20,y,5.6),V(x,y,6.05),V(x+.20,y,5.6)]]); plane(M, 'pit', [[V(x+.09,y+.03,4.6),V(x-.09,y+.03,4.6),V(x-.07,y+.03,5.55),V(x,y+.03,5.8),V(x+.07,y+.03,5.55)]])
    shutter(M, (-.55,-.86,3.0), (0,-1,0), .72, 1.35); M.box('ash', (-.55,-.99,2.76), (1.2,.34,.18), bevel=.04)
    for x in (-.90,-.40): M.lathe('russet', (x,-1.04,2.94), [(.02,0),(.11,0),(.17,.12),(.13,.26),(.06,.31),(.08,.36),(.02,.36)], 8)
# ---------------------------------------------------------------- the inner wall
def half12(z): return .52+.23*max(0, 1-z/3.0)**1.4 if z > 0 else .75
ITOP = 12.6   # the walk of the inner wall
def inner(M, seed):
    P, a, b = arc(R12, A12); top = ITOP
    if FAR():
        for sd in (1,-1):
            for m, z0, z1 in (('dusk',-.4,3.6),('dusk',3.6,9.4),('ash',9.4,9.9),('rubber',9.9,top)):
                for i in range(2): (p, np_), (q, nq) = P(a+(b-a)*i/2), P(a+(b-a)*(i+1)/2); f = [Z(p+np_*sd*half12(z0), z0), Z(q+nq*sd*half12(z0), z0), Z(q+nq*sd*half12(z1), z1), Z(p+np_*sd*half12(z1), z1)]; plane(M, m, [f[::-sd]])
    else:
        for sd in (1,-1):
            blocks(M, 'dusk', P, a, b, (-.4, .8, 1.7, 2.65, 3.6), half12, sd, 1.3, seed+sd, lump=.035, stain='pit', much=.6)
            blocks(M, 'dusk', P, a, b, (3.6, 4.6, 5.55, 6.5, 7.5, 8.5, 9.4), half12, sd, 1.4, seed+4+sd, lump=.035, stain='pit', much=.55)
            blocks(M, 'ash', P, a, b, (9.4, 9.85), half12, sd, .8, seed+5+sd, c=.06)
            blocks(M, 'rubber', P, a, b, (9.85, 10.9, 11.8, top), half12, sd, 1.4, seed+2+sd, lump=.03, stain='pit', much=.55)
            streaks(M, P, a, b, 9.4, half12, sd, seed, 3, 3.6, off=.07); corbels(M, 'rubber', P, a, b, top+.05, half12, sd, .95, .20, .7)
    band(M, 'rubber', P, a, b, [(-.55,top),(.55,top),(.74,top+.30),(.74,top+.62),(-.74,top+.62),(-.74,top+.30)], caps=False)
    n = 3; 
    for i in range(n): blade(M, 'pit', P, a+(b-a)*(i+.5)/n, .48, .80, 1.35, .42, .05, top+.45)
def blind(M, sd=-1, win=True):
    """A pointed arch that leads nowhere, two narrow shuttered windows in it and a slit high over it. sd: -1 on the face towards the yard, 1 outside."""
    if FAR(): return
    y = sd*(.60 if sd < 0 else .51)
    for x in (-1.02, 1.02): hew(M, 'ash', [(V(x,y+sd*d*0,z),V(w,0,0),V(0,d,0)) for z, w, d in ((-.3,.20,.22),(.5,.16,.16),(3.3,.13,.11),(3.45,.20,.17),(3.7,.16,.12))], int(x*3)+5, 0, .07, True)
    for s in (-1, 1):
        K = [V(s*1.02*(1-t**1.7), y, 3.65+1.55*sin(t*pi/2)) for t in [i/6 for i in range(7)]]; beam(M, 'ash', K, .18, .22, (0,sd,0))
    if not win: return
    for x in (-.42, .42): shutter(M, (x, sd*half12(2.0)+sd*.02, 1.9), (0,sd,0), .34, 1.15)
    for x, z in ((0, 6.6), (-1.35, 7.4), (1.35, 7.4)):
        yy = sd*(half12(z)+.07); plane(M, 'ash', [[V(x+u,yy,z+v) for u, v in ((-.22,0),(.22,0),(.20,1.0),(0,1.35),(-.20,1.0))][::-sd]]); yy += sd*.02; plane(M, 'pit', [[V(x+u,yy,z+v) for u, v in ((-.09,.12),(.09,.12),(.08,.95),(0,1.12),(-.08,.95))][::-sd]])
@piece
def gihon_iwall(M):
    """13 high and 14 with its lancets: the darker ring that stands over the paler one. Blind arches on both faces, narrow windows."""
    M.fine = 99; M.floor = .5; inner(M, 5); blind(M); blind(M, 1)
def pier(M, x, sd, seed, far=.0):
    """A buttress that steps back on its way up and ends in a point."""
    K = ((-.4,.72,.44,.46),(0,.72,.44,.46),(3.4,.64,.40,.38),(3.9,.60,.36,.30),(7.8,.58,.32,.26),(8.3,.56,.28,.20),(ITOP+.1,.56,.26,.18),(ITOP+.7,.66,.30,.26),(ITOP+2.3,.66,.03,.03))
    hew(M, 'rubber', [(V(x,y*sd,z),V(w,0,0),V(0,d+far,0)) for z, y, w, d in K], seed, 0, .12, True)
@piece
def gihon_iwall_b(M):
    """With buttresses on both faces and a long cloth between them on the outer one."""
    M.fine = 99; M.floor = .5; inner(M, 17); pier(M, 1.40, 1, 3); pier(M, -1.40, -1, 4)
    if FAR(): pier(M, -1.40, 1, 5); return plane(M, 'house', [[V(.65,.72,4.6),V(-.65,.72,4.6),V(-.65,.66,11.4),V(.65,.66,11.4)]])
    pier(M, -1.40, 1, 5); pier(M, 1.40, -1, 6); hanging(M, 0, .80, 11.4, 1.25, 7.4, 21, wave=.04); blind(M, -1)
@piece
def gihon_iwall_t(M):
    """With a turret that hangs on it and looks over the outer wall."""
    M.fine = 99; M.floor = .5; inner(M, 29); blind(M); blind(M, 1, False); y = .85
    turned(M, 'rubber', (0,y,0), [(.05,7.6),(.45,8.4),(.55,9.4),(1.10,10.8),(1.18,11.1)], 8, 22.5)
    turned(M, 'dusk', (0,y,0), [(1.05,11.05),(1.0,14.6),(1.32,14.9),(1.30,15.2)], 8, 22.5)
    turned(M, 'pit', (0,y,0), [(1.20,15.15),(.55,16.4),(.20,17.8),(.02,18.8)], 8, 22.5)
    for i in range(8): a = i/8*tau+pi/8; blade(M, 'pit', lambda s, a=a: (V(cos(a)*1.16, y+sin(a)*1.16, 0), V(cos(a),sin(a),0)), 0, 0, .55, 1.0, .16, .12, 15.0)
    if not FAR(): shutter(M, (0,y+.97,12.2), (0,1,0), .40, 1.3); spike(M, (0,y,18.5), (0,y,19.6), .06)
# ---------------------------------------------------------------- towers
def turned(M, m, at, prof, seg=10, turn=0.):
    M.lathe(m, at, prof, seg if not FAR() else 6, rot=(0,0,turn))
def shutter(M, c, n, w, h):
    """A pointed window with its shutter closed: plum frame, wooden boards, a sliver of light."""
    c, n = V(*c), V(*n).normalized(); x = V(n.y, -n.x, 0); face = lambda m, k, o: plane(M, m, [[c+x*u*w*k+V(0,0,v*h*k-(k-1)*h*.5)+n*o for u, v in ((-.5,.72),(0,1),(.5,.72),(.5,0),(-.5,0))]])
    face('ash', 1.32, .02); face('leather', 1.0, .045); plane(M, 'glow', [[c+x*u+V(0,0,v)+n*.06 for u, v in ((-.025,.62*h),(.025,.62*h),(.025,.12*h),(-.025,.12*h))]])
def shaft(M, H, seed):
    """Eight-sided, thick at the foot, its stone stained: up to H, where the head begins to flare."""
    turned(M, 'rubber', (0,0,0), [(2.50,DEEP),(2.45,0),(2.30,.8),(2.00,2.1),(1.88,2.6)], 8, 22.5)
    turned(M, 'ash', (0,0,0), [(1.86,2.55),(2.05,2.68),(2.02,2.9),(1.82,3.0)], 8, 22.5)
    turned(M, 'dusk', (0,0,0), [(1.84,2.95),(1.68,H-3.4),(1.66,H)], 8, 22.5)
    turned(M, 'rubber', (0,0,0), [(1.70,H-3.4),(1.86,H-3.25),(1.84,H-2.9),(1.70,H-2.8)], 8, 22.5)
    turned(M, 'rubber', (0,0,0), [(1.66,H-.1),(1.76,H+.25),(2.30,H+1.05),(2.34,H+1.35)], 8, 22.5)
    turned(M, 'dusk', (0,0,0), [(2.20,H+1.30),(2.16,H+2.25),(2.34,H+2.35),(2.34,H+2.6),(1.5,H+2.62)], 8, 22.5)
    if FAR(): return
    g = random.Random(seed)
    for i in range(8):
        a = i*pi/4; n = V(cos(a), sin(a), 0); P = lambda s, a=a: (V(cos(a)*1.0+(-sin(a))*s, sin(a)*1.0+cos(a)*s, 0), V(cos(a), sin(a), 0))
        corbels(M, 'rubber', lambda s, P=P: P(s), -.4, .4, H+1.05, lambda z: .76, 1, .8, .46, .9)
        if i % 3 != 1: streaks(M, P, -.45, .45, H-.1, lambda z: .52, 1, seed+i, 2, 3.5, off=.05)
    for i in range(4):
        a = i*pi/2+pi/2; n = V(cos(a),sin(a),0)
        for z, w, h, r in ((4.4,.26,1.2,1.70), (H-1.9,.40,1.25,1.64)): shutter(M, (cos(a)*r, sin(a)*r, z), (n.x,n.y,0), w, h)
def crown(M, z, r, h, n=8, w=1.05, turn=0.):
    for i in range(n):
        a = i/n*tau+turn; blade(M, 'pit', lambda s, a=a: (V(cos(a)*r, sin(a)*r, 0), V(cos(a),sin(a),0)), 0, 0, w, h*(1 if i % 2 == 0 else .72), .26, .16, z)
@piece
def gihon_tower(M):
    """The lower kind, 14 high: a head that hangs over, a ring of lances and a steep dark roof that ends in an iron thorn."""
    M.fine = 99; M.floor = .5; shaft(M, 8.4, 5); crown(M, 10.95, 2.12, 1.55, 8, 1.15)
    turned(M, 'pit', (0,0,0), [(1.75,10.95),(.95,12.3),(.45,13.4),(.04,14.6)], 8, 22.5)
    if FAR(): return
    spike(M, (0,0,14.2), (0,0,15.6), .09)
    for i in range(4): a = i*pi/2; spike(M, (cos(a)*1.0, sin(a)*1.0, 12.25), (cos(a)*1.75, sin(a)*1.75, 12.9), .07)
@piece
def gihon_tower_b(M):
    """The higher kind, 17 to the horns of its sickle: a second head on the first, a long cloth down its face to the field."""
    M.fine = 99; M.floor = .5; shaft(M, 9.6, 9); crown(M, 12.15, 2.14, 1.75, 6, 1.35, pi/6)
    turned(M, 'dusk', (0,0,0), [(1.20,12.2),(1.05,13.7),(1.42,14.0),(1.40,14.25)], 8, 22.5)
    turned(M, 'pit', (0,0,0), [(1.30,14.2),(.55,15.1),(.18,15.7),(.04,15.9)], 8, 22.5)
    crown(M, 14.1, 1.22, .95, 8, .55, pi/8); sickle(M, (0,0,15.75), 1.15, .36, .13)
    if not FAR():
        for i in range(4): a = i*pi/2+pi/4; shutter(M, (cos(a)*1.12, sin(a)*1.12, 12.6), (cos(a),sin(a),0), .28, .9)
        M.tube('pit', [V(0,0,15.6), V(0,0,15.85)], .09, 5)
    hanging(M, 0, 1.98, 8.9, 1.25, 6.2, 4, sign=True, wave=.05)
def corbels_round(M, z, r, out, n, h):
    for i in range(n):
        a = i/n*tau+pi/8; corbels(M, 'rubber', lambda s, a=a: (V(cos(a)*r*.8-sin(a)*s, sin(a)*r*.8+cos(a)*s, 0), V(cos(a),sin(a),0)), -.2, .2, z, lambda z, r=r: r*.2, 1, .5, out*.8, h)
def hanging(M, x, y, z, w, l, seed, out=1, sign=True, tail=True, m='house', wave=.09):
    """A long cloth from a pole, its foot in two tongues."""
    g = random.Random(seed); ph = g.uniform(0, 7)
    def f(u, v): return V(x+(u-.5)*w*(1-.08*sin(v*pi)), y+out*(wave*sin(u*7+ph+v*4)*(.2+v)+.04*v), z-v*l*(1-(.17*(1-abs(2*u-1))*ease(.72,1,v) if tail else 0)))
    nu, nv = (1, 2) if FAR() else (6, 10)
    if FAR(): return plane(M, m, [[f(0,0),f(1,0),f(1,1),f(.5,1),f(0,1)][::out], [f(0,0),f(1,0),f(1,1),f(.5,1),f(0,1)][::-out]])
    drape(M, f, [i/nu for i in range(nu+1)], [j/nv for j in range(nv+1)], m, m, (0,out,0), .02)
    if sign: s = w*.36; shut(M, 'band', lambda a, b: (f(.5-a*out/w, .28-b/l)+V(0,out*.02,0), V(0,out,0)), s, s*.11, .012, 9, 5)
    M.tube('leather', [V(x-w*.62, y, z+.04), V(x+w*.62, y, z+.04)], .075, 6)
@piece
def gihon_banner(M):
    """On the face of the outer wall, from under its crown. It looks to +y, its pole at y 0."""
    M.fine = 99; M.floor = .6; hanging(M, 0, 0, 6.35, 1.7, 5.0, 8, wave=.05)

# ---------------------------------------------------------------- the needle
@piece
def gihon_needle(M):
    """32 to the horns: what one knows the house by. Four fins at its foot, two galleries bristling with lances, cloths, and the one great sickle."""
    M.fine = 99; M.floor = .5; k = 1.21
    T = lambda m, prof, seg=8, turn=22.5: turned(M, m, (0,0,0), [(r, z*k if z > 0 else z) for r, z in prof], seg, turn)
    for i in range(4):
        a = i*pi/2+pi/4; n = V(cos(a), sin(a), 0); x = V(-n.y, n.x, 0)
        hew(M, 'rubber', [(n*o+V(0,0,z), n*d, x*w) for z, o, d, w in ((-.4,2.05,.95,.34),(0,2.05,.92,.32),(3.6,1.80,.62,.24),(8.0,1.60,.40,.18),(9.2,1.55,.30,.14),(12.0,1.45,.04,.04))], i, 0, .08, True)
    if FAR():
        T('rubber', [(2.35,-.4),(2.35,0),(1.6,4.0),(1.42,12.4)], 6, 30); T('dusk', [(1.42,12.4),(2.15,13.4),(2.15,14.2),(1.1,14.4)], 6, 30); T('pit', [(1.14,14.4),(.95,18.8)], 6, 30); T('dusk', [(.95,18.8),(1.55,19.5),(1.55,20.1),(.8,20.3)], 6, 30); T('pit', [(.82,20.3),(.62,22.0),(.95,22.3),(.16,24.0)], 6, 30); sickle(M, (0,0,23.7*k), 1.75, .30, .2)
        for z, l, r in ((13.3,4.2,2.2),(19.4,2.8,1.6)): hanging(M, 0, r, z*k, 1.3, l*k, 3)
        for z, r, h in ((14.2,2.05,1.5),(20.0,1.45,1.3)): crown(M, z*k, r, h, 8, .7)
        return
    T('pit', [(2.45,-.4),(2.40,.5),(2.12,1.4),(2.00,1.5),(1.75,3.2),(1.62,4.0),(1.54,7.4)])
    T('dusk', [(1.54,7.4),(1.76,7.55),(1.76,8.0),(1.50,8.1),(1.42,12.4)])
    for z, r in ((4.6,1.60),(10.6,1.46)): turned(M, 'ash', (0,0,z*k), [(r-.02,0),(r+.14,.08),(r+.14,.34),(r-.04,.44)], 8, 22.5)
    for z0, ri, ro, h in ((12.2,1.42,2.15,1.2),(18.5,.95,1.55,1.0)):
        T('rubber', [(ri,z0),(ri+.10,z0+.2),(ri+.22,z0+h*.55),(ro,z0+h),(ro+.02,z0+h+.72),(ro-.18,z0+h+.82),(ri-.1,z0+h+.82)], 16, 0)
        corbels_round(M, (z0+h)*k, ri+.1, ro-ri, 8, 1.0*k)
        crown(M, (z0+h+.75)*k, ro-.12, 1.45, 8, ro*.36, pi/8)
    T('pit', [(1.14,14.2),(1.02,16.2),(1.16,16.3),(1.16,16.55),(1.00,16.65),(.95,18.7)])
    T('pit', [(.82,20.2),(.64,21.9),(.74,22.0),(1.02,22.25),(1.00,22.38),(.55,22.9),(.34,23.5),(.20,24.0),(.02,24.05)])
    for i in range(4):
        a = i*pi/2-pi/2; N = (cos(a), sin(a), 0)
        for z, r, w, h in ((2.6,1.73,.50,1.35),(8.7,1.38,.46,1.4),(14.9,1.02,.40,1.3),(20.55,.72,.30,1.0)):
            if z > 3 or i: shutter(M, (cos(a)*r, sin(a)*r, z*k), N, w, h)
    for i in range(4):
        a = i*pi/2+pi/4; spike(M, (cos(a)*.8, sin(a)*.8, 22.15*k), (cos(a)*1.85, sin(a)*1.85, 23.0*k), .1)
    M.lathe('dark', (0,0,23.6*k), [(.02,0),(.34,.10),(.30,.30),(.10,.55),(.02,.55)], 8); sickle(M, (0,0,23.6*k+.5), 1.9, .34, .17)
    for turn in (0, pi/2, pi, -pi/2):   # cloths from both galleries, to the four winds
        for z, l, r, w in ((13.35*k,5.2,2.22,1.05),(19.45*k,3.6,1.62,.75)):
            q = Matrix.Rotation(turn, 4, 'Z'); f = lambda u, v, q=q, z=z, l=l, r=r, w=w: q @ V((u-.5)*w*(1+.1*v), r+.07*sin(u*7+v*5)*(.3+v)+.02, z-v*l*(1-.18*(1-abs(2*u-1))*ease(.7,1,v))); drape(M, f, [j/4 for j in range(5)], [j/7 for j in range(8)], 'house', 'house', tuple(q @ V(0,1,0)), .02)
# ---------------------------------------------------------------- gates
def jamb(M, m, s, x0, x1, y, z1, seed, rows=1.0):
    """One side of a gate in courses of blocks, from x0 (at the way) to x1, y thick at the top and more below."""
    if FAR(): S = Stone(M, m, seed); S.box((s*(x0+x1)/2, 0, -2.5), (x1-x0)/2, y+.35, z1+2.5, ((x1-x0)/2, y), cham=.03); S.done(); return
    S = Stone(M, m, seed); g = random.Random(seed); z = -2.5; S.box((s*(x0+x1)/2,0,z), (x1-x0)/2, y+.38, 2.5, cham=.08); z = 0; i = 0
    while z < z1-.2:
        h = min(rows*g.uniform(.85,1.15), z1-z); grow = .36*max(0, 1-z/3.0); cut = x0+(x1-x0)*(.45 if i % 2 else .62)
        for a, b in ((x0, cut), (cut, x1)): S.box((s*(a+b)/2, 0, z), (b-a)/2, y+grow+g.uniform(-.03,.03), h, ((b-a)/2, y+grow*.7), cham=.07, lump=.012)
        z += h; i += 1
    S.done()
def arch(M, m, w, spring, peak, thick, y, n=7, depth=.0):
    """The stones of a pointed arch over a way 2w wide: from spring to peak."""
    def K(t): return V(w*(1-t**1.7), 0, spring+(peak-spring)*sin(t*pi/2))
    for s in (-1, 1):
        for i in range(n):
            a, b = i/n, (i+1)/n; g = 0 if FAR() else .045; p, q = K(a+g*.3), K(b-g*.3); bm = bmesh.new()
            out = lambda v: V(v.x+thick*(1-ease(.2,1,v.z-spring if peak == spring else (v.z-spring)/(peak-spring)))*1.0, 0, v.z+thick*ease(0,.8,(v.z-spring)/(peak-spring)))
            F = [V(s*v.x, y, v.z) for v in (p, q, out(q), out(p))]; B = [V(v.x, -y, v.z) for v in F]; f = [bm.verts.new(v) for v in F]; bk = [bm.verts.new(v) for v in B]; bm.faces.new(f); bm.faces.new(bk[::-1])
            for k in range(4): bm.faces.new((f[(k+1)%4], f[k], bk[k], bk[(k+1)%4]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m if i % 2 == 0 or FAR() else 'ash' if m == 'rubber' else 'rubber', bm, False)
def lintel(M, m, w, spring, peak, top, y):
    """What fills between an arch and the head of the gate."""
    n = 10 if not FAR() else 3; K = lambda t: V(w*(1-t**1.7), 0, spring+(peak-spring)*sin(t*pi/2))
    for s in (-1, 1):
        bm = bmesh.new()
        for i in range(n):
            p, q = K(i/n), K((i+1)/n)
            for yy, sg in ((y,1),(-y,-1)): f = [V(s*p.x,yy,p.z), V(s*q.x,yy,q.z), V(s*q.x,yy,top), V(s*p.x,yy,top)]; quad(bm, *f[::-1 if s*sg < 0 else 1])
            quad(bm, *[V(s*p.x,-y,p.z), V(s*q.x,-y,q.z), V(s*q.x,y,q.z), V(s*p.x,y,p.z)][::s])
        put(M, m, bm, False)
    plane(M, m, [[V(-w,y,top),V(w,y,top),V(w,-y,top),V(-w,-y,top)][::-1]])
@piece
def gihon_gate(M):
    """The way in that is watched. 4.4 wide and 5.8 to the point of the arch. Over it a house of watchers with shutters, teeth of iron in the arch, the sign of the eye that is shut and a ring of lances."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jamb(M, 'rubber', s, 2.2, 3.95, 1.30, 6.2, 3+s)
    lintel(M, 'dusk', 2.2, 3.9, 5.8, 6.2, 1.16); arch(M, 'rubber', 2.2, 3.9, 5.8, .55, 1.38, 7)
    S = Stone(M, 'rubber', 8); S.box((0,0,6.2), 4.1, 1.50, .45, (4.3,1.68), cham=.08, under=True); S.done()
    S = Stone(M, 'dusk', 9)
    if FAR(): S.box((0,0,6.65), 3.6, 1.5, 3.9, (3.4,1.38), cham=.05)
    else:
        for i, z in enumerate((6.65, 7.6, 8.55, 9.5)):
            K = (-3.55,-2.2,-.75,.75,2.2,3.55) if i % 2 else (-3.55,-1.45,0,1.45,3.55)
            for a, b in zip(K, K[1:]): S.box(((a+b)/2,0,z), (b-a)/2-.005, 1.50-.035*i, .95 if i < 3 else 1.05, cham=.07, lump=.014)
    S.done(); S = Stone(M, 'rubber', 10); S.box((0,0,10.55), 3.7, 1.62, .55, (3.95,1.80), cham=.08, under=True); S.done()
    for y in (-1, 1):
        for x in (-3.3,-1.65,0,1.65,3.3): blade(M, 'pit', lambda s, x=x, y=y: (V(x,0,0), V(0,y,0)), 0, 1.45, 1.20, 2.4 if not x else 1.7, .45, .10, 11.05)
    if not FAR():
        for y in (-1, 1): corbels(M, 'rubber', lambda s, y=y: (V(s*y,0,0), V(0,y,0)), -3.7, 3.7, 10.55, lambda z: 1.42, 1, 1.05, .36, .9)
    S_ = lambda a_, b_: (V(-a_, 1.50, 8.6+b_), V(0,1,0)); shut(M, 'pit', S_, 1.55, .22, .10, 10 if not FAR() else 4, 5 if not FAR() else 3)
    if FAR():
        for s in (-1,1): hanging(M, s*3.05, 1.80, 6.3, 1.2, 4.6, s)
        return
    for x in (-2.65, 2.65):
        shutter(M, (x, 1.50, 7.0), (0,1,0), .55, 1.45); shutter(M, (x, -1.50, 7.0), (0,-1,0), .55, 1.45)
    for x in (-1.2, 0, 1.2): shutter(M, (x, -1.50, 7.0), (0,-1,0), .5, 1.3)
    for i in range(9):   # iron thorns hang in the mouth of the arch, high over whoever walks under them
        x = -1.9+i*.475; z = 3.9+1.9*sin(min(1, 1-(abs(x)/2.2))**.6*pi/2) if abs(x) < 2.2 else 3.9
        spike(M, (x, 1.0, z+.25), (x*.98, 1.0, max(3.45, z-.75)), .08)
    for s in (-1,1):
        hanging(M, s*3.05, 1.80, 6.3, 1.2, 4.6, s+5)
        M.box('leather', (s*2.08,.35,0), (.22,1.5,4.4), bevel=.04)   # the leaves of the gate, thrown back against the jambs
        for z in (.7,2.1,3.5): M.box('dark', (s*1.96,.35,z), (.06,1.52,.16), bevel=.01)
        streaks(M, lambda s_, s=s: (V(s*3.0+s_,0,0), V(0,1,0)), -.8, .8, 6.2, lambda z: 1.30+.36*max(0,1-z/3), 1, 4+s, 3, 3.6, off=.05)
    for i in range(5): M.box('ash', (0,-1.2+i*.6,-.12), (4.3,.56,.15), bevel=.03)
@piece
def gihon_igate(M):
    """The gate of the inner wall, at the back. 4 wide, 5.6 to the point, two stout little towers beside it."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jamb(M, 'rubber', s, 2.0, 3.15, .80, 12.6, 13+s, 1.0)
    lintel(M, 'dusk', 2.0, 4.2, 5.6, 12.6, .74); arch(M, 'rubber', 2.0, 4.2, 5.6, .5, .94, 6)
    S = Stone(M, 'rubber', 12); S.box((0,0,12.6), 3.2, .95, .55, (3.35,1.10), cham=.08, under=True); S.done()
    for x in (-1.05, 1.05):
        for y in (-1, 1): blade(M, 'pit', lambda s, x=x, y=y: (V(x*y,0,0), V(0,y,0)), 0, .72, 1.05, 1.55, .4, .08, 13.1)
    for s in (-1,1):
        turned(M, 'rubber', (s*2.75,.0,12.9), [(.75,0),(.80,.15),(.72,.3),(.66,2.0),(.98,2.3),(.96,2.7),(.7,2.75)], 8, 22.5)
        for i in range(8): a = i/8*tau+pi/8; blade(M, 'pit', lambda q, a=a, s=s: (V(s*2.75+cos(a)*.82, sin(a)*.82, 0), V(cos(a),sin(a),0)), 0, 0, .40, 1.0, .14, .14, 15.6)
        turned(M, 'pit', (s*2.75,0,15.6), [(.75,0),(.32,1.0),(.02,2.4)], 8, 22.5)
        hanging(M, s*2.45, 1.16, 10.6, .9, 6.6, 9+s, sign=not FAR())
    if FAR(): return
    for y in (-1, 1): shut(M, 'ash', lambda a, b, y=y: (V(-a*y, y*.76, 9.6+b), V(0,y,0)), .80, .11, .07, 9, 5)
    for i in range(7): x = -1.5+i*.5; spike(M, (x, .65, 5.2-abs(x)*.55), (x, .65, max(3.45, 4.35-abs(x)*.55)), .07)
    for i in range(4): M.box('ash', (0,-.75+i*.5,-.12), (3.9,.46,.15), bevel=.03)
# ---------------------------------------------------------------- the gate that has to be found
FOLD_OUT = ((97.5,30),(103,30.7),(110,31.75),(119,31.95),(128.5,31.8))
FOLD_IN = ((114,26.0),(125,26.0),(134,26.7),(143,28.5),(150,30))   # both run the same way round, or their faces are inside out
def half_fold(z): return .55+.2*max(0, 1-z/2.0) if z > 0 else .75
@piece
def gihon_fold_out(M):
    """The wall goes on past where the way is, so from the field there is no way. Built where it stands."""
    M.fine = 99; M.floor = .5; P, a, b = along(FOLD_OUT); outer(M, P, a, b, 21, (False, True), half_fold)
    p, n = P(b); hew(M, 'rubber', [(Z(p,z),V(n.x,n.y,0)*w,V(-n.y,n.x,0)*d) for z, w, d in ((DEEP,.64,.52),(0,.64,.52),(2.4,.56,.44),(6.4,.62,.42),(7.6,.55,.30),(8.6,.04,.04))], 3, 0, .25)
@piece
def gihon_fold_in(M):
    M.fine = 99; M.floor = .5; P, a, b = along(FOLD_IN); outer(M, P, a, b, 27, (True, False), half_fold)
    p, n = P(a); hew(M, 'rubber', [(Z(p,z),V(n.x,n.y,0)*w,V(-n.y,n.x,0)*d) for z, w, d in ((DEEP,.64,.52),(0,.64,.52),(2.4,.56,.44),(6.4,.62,.42),(7.6,.55,.30),(8.6,.04,.04))], 4, 0, .25)
    if FAR(): return
    for s in (a+1.6, a+5.2): p, n = P(s); hanging_at(M, Z(p+n*.70, 5.6), n, 1.3, 3.0, int(s))
def hanging_at(M, c, n, w, l, seed):
    """A cloth on a wall that looks to n."""
    x = V(n.y, -n.x, 0); f = lambda u, v: c+x*(u-.5)*w+n*(.05+.06*sin(u*8+v*4+seed)*(.2+v))+V(0,0,-v*l*(1-.16*(1-abs(2*u-1))*ease(.7,1,v)))
    drape(M, f, [i/5 for i in range(6)], [j/8 for j in range(9)], 'house', 'house', tuple(n), .02); M.tube('leather', [f(-.1,0)+V(0,0,.05), f(1.1,0)+V(0,0,.05)], .07, 6)

# ---------------------------------------------------------------- between the walls
def pointed_door(M, x, y, w, h):
    plane(M, 'rubber', [[V(x+u*w,y,v*h) for u, v in ((-.62,0),(-.62,.76),(0,1.16),(.62,.76),(.62,0))]])
def hut(M, seed, W, D, H, roof):
    """A low house against the outer wall: its back to -y (there stands the wall), its front to +y."""
    g = random.Random(seed); x0, x1 = -W/2, W/2; S = Stone(M, 'dusk', seed)
    if FAR(): S.box((0,0,-2.5), W/2, D/2, H+2.5, (W/2-.1,D/2-.1), cham=.05)
    else:
        S.box((0,0,-2.5), W/2+.05, D/2+.05, 2.5, cham=.06); z = 0
        for i, h in enumerate((.75,.68,.70,H-2.13)):
            K = [x0]+sorted(g.uniform(x0+.7, x1-.7) for _ in range(1))+[x1]
            for a, b in zip(K, K[1:]): S.box(((a+b)/2,0,z), (b-a)/2-.005, D/2-.03*i+g.uniform(-.02,.02), h, cham=.07, lump=.014)
            z += h
    S.done(); S = Stone(M, 'rubber', seed+1); S.box((0,0,H), W/2+.22, D/2+.20, .30, cham=.07, under=True)
    if roof == 'parapet':
        for x in (x0, x1): S.box((x*1.0,0,H+.30), .16, D/2+.18, .42, cham=.06)
        S.box((0,D/2+.04,H+.30), W/2+.2, .15, .30, cham=.06)
    S.done()
    if FAR():
        if roof == 'pent': plane(M, 'house', [[V(x0,D/2,H),V(x0,D/2+1.1,H-.55),V(x1,D/2+1.1,H-.55),V(x1,D/2,H)]])
        return
    dx = g.uniform(-W*.22, W*.22); pointed_door(M, dx, D/2+.015, .9, 1.9)
    hanging_at(M, V(dx-.22, D/2+.02, 1.95), V(0,1,0), .62, 1.85, seed)
    for x in (x0+.75, x1-.75):
        if abs(x-dx) > 1.0: shutter(M, (x, D/2, 1.35), (0,1,0), .46, .8); M.box('leather', (x, D/2+.08, 1.20), (.7,.18,.09), bevel=.02)
    if roof == 'pent':
        f = lambda u, v: V(x0-.1+u*(W+.2), D/2+.05+v*1.05, H+.02-v*.55-.09*sin(u*3*pi)**2*v+.03*sin(u*11+v*3)); drape(M, f, [i/9 for i in range(10)], [0,.5,1], lambda i, j: 'house' if (i//1) % 3 != 1 else 'ash', 'house', (0,0,1), .03)
        for x in (x0+.05, x1-.05): camps.pole(M, 'leather', (x, D/2+1.12, -.2), (x, D/2+1.04, H-.52), .06, .05, 6, .012, 3, x)
    else:
        for i in range(3): M.lathe(('russet','tawny','russet')[i], (x0+.6+i*.55, -.2+.25*(i % 2), H+.28), [(.02,0),(.16,0),(.26,.18),(.20,.42),(.09,.50),(.12,.58),(.02,.57)], 9)
        for i in range(3): beam(M, 'leather', [V(x1-1.7, -.7+i*.28, H+.38+.1*(i % 2)), V(x1-.2, -.5+i*.28, H+.40)], .14, .14)
    for k in range(3): x = g.uniform(x0+.3, x1-.3); M.tube('leather', [V(x,D/2-.1,H-.12), V(x,D/2+.34,H-.12)], .08, 6)   # beam ends
@piece
def gihon_hut(M): M.fine = 99; M.floor = .45; hut(M, 4, 4.8, 2.6, 2.75, 'parapet')
@piece
def gihon_hut_b(M): M.fine = 99; M.floor = .45; hut(M, 9, 4.0, 2.4, 3.05, 'pent')
@piece
def gihon_screen(M):
    """9 m of hangings on three posts, along x: nobody sees past. Their feet stop a hand over the ground."""
    M.fine = 99; M.floor = .55
    for i, x in enumerate((-4.4, 0, 4.4)):
        if FAR(): M.box('leather', (x,0,-.3), (.28,.28,5.3), bevel=0); continue
        camps.pole(M, 'leather', (x,0,-.3), (x+.03*(i-1),0,5.05+.25*(i == 1)), .17, .11, 8, .006, 5, i); cobble(M, 'rubber', (x,0,.12), .46, i+2, (1,1,.55))
        M.lathe('gild', (x+.03*(i-1),0,5.02+.25*(i == 1)), [(.02,0),(.16,.03),(.13,.20),(.02,.40)], 8)
    if FAR():
        for x in (-2.2, 2.2): plane(M, 'house', [[V(x-2,0,.5),V(x+2,0,.5),V(x+2,0,4.7),V(x-2,0,4.7)], [V(x+2,0,.5),V(x-2,0,.5),V(x-2,0,4.7),V(x+2,0,4.7)]])
        return
    M.tube('leather', [V(-4.45,0,4.85), V(0,0,5.0), V(4.45,0,4.85)], .09, 7)
    for k, (x, w, l) in enumerate(((-3.3,1.9,4.35),(-1.25,1.9,3.9),(1.1,2.0,4.55),(3.25,1.95,4.0))):
        f = lambda u, v, x=x, w=w, l=l, k=k: V(x+(u-.5)*w*(1-.14*sin(v*pi)), .17*sin(u*14+k*2+v*1.5)*(.35+.65*v)+.12*sin(v*3+k)*v+.07*(1 if k % 2 else -1), 4.90-.05*abs(x)/4-v*l*(1-.10*(1-abs(2*u-1))*ease(.75,1,v)))
        drape(M, f, [i/10 for i in range(11)], [j/9 for j in range(10)], lambda i, j: 'ash' if j == 7 else 'house', 'house', (0,1,0), .025)
        if k in (0, 2): shut(M, 'band', lambda a, b, f=f, w=w, l=l: (f(.5-a/w, .36-b/l)+V(0,.03,0), V(0,1,0)), .55, .06, .012, 9, 5)
@piece
def gihon_spur(M):
    """A wall of a man and a half, 7 m along x: what one has to walk round."""
    M.fine = 99; M.floor = .5; P = lambda s: (V(s,0,0), V(0,1,0)); half = lambda z: .40+.14*max(0, 1-z/1.6); a, b = -3.5, 3.5
    if FAR(): S = Stone(M, 'dusk', 3); S.box((0,0,-.4), 3.5, .50, 3.6, (3.5,.40), cham=.04); S.done(); S = Stone(M, 'rubber', 4); S.box((0,0,3.2), 3.6, .58, .4, cham=.05); S.done(); return
    for sd in (1,-1): blocks(M, 'dusk', P, a, b, (-.4,.7,1.55,2.4,3.2), half, sd, 1.3, 31+sd, stain='pit', much=.55, lump=.06)
    for s, sd in ((a, 1), (b, -1)): ends(M, 'dusk', P, s, half, -.4, 3.2, sd)
    band(M, 'rubber', P, a-.08, b+.08, [(-.46,3.2),(.46,3.2),(.62,3.42),(.45,3.66),(-.45,3.66),(-.62,3.42)])
    for x in (-2.3,-1.15,0,1.15,2.3): blade(M, 'pit', lambda s, x=x: (V(x,0,0), V(0,1,0)), 0, 0, .80, .85, .28, 0., 3.60)
    for x in (-3.5, 3.5): hew(M, 'rubber', [(V(x,0,z),V(w,0,0),V(0,w,0)) for z, w in ((-.4,.56),(1.0,.48),(3.7,.44),(4.1,.56),(4.3,.40),(4.9,.04))], int(x+9), 0, .2, True)
def lantern(M, c, s=1.):
    """A lamp whose light goes only where its shutters let it."""
    c = V(*c); S = [(c+V(0,0,z*s), V(w*s,0,0), V(0,w*s,0)) for z, w in ((0,.14),(.10,.24),(.55,.26),(.62,.24))]; hew(M, 'leather', S, 1, 0, .2, True)
    M.lathe('rubber', c+V(0,0,.60*s), [(.02,0),(.38*s,0),(.30*s,.10*s),(.10*s,.30*s),(.02,.36*s)], 8)
    for a in range(4):
        n = V(cos(a*pi/2), sin(a*pi/2), 0); x = V(-n.y, n.x, 0)
        for z in (.22,.36,.50): plane(M, 'glow', [[c+n*.262*s+x*u*s+V(0,0,v*s) for u, v in ((-.13,z-.035),(.13,z-.035),(.13,z+.02),(-.13,z+.02))]])
@piece
def gihon_lamp(M):
    M.fine = 99; M.floor = .5
    if FAR(): M.box('leather', (0,0,-.2), (.16,.16,2.5), bevel=0); M.box('glow', (0,0,2.35), (.36,.36,.42), bevel=0); return
    camps.pole(M, 'leather', (0,0,-.2), (0,0,2.3), .10, .075, 7, .008, 4, 2); cobble(M, 'rubber', (0,0,.10), .34, 5, (1,1,.6)); lantern(M, (0,0,2.25))
@piece
def gihon_lines(M):
    """Cloths from the dyer, on a rope high over the way from wall to wall: 15 m along x, the end at +x the higher one."""
    M.fine = 99; M.floor = .7; h = lambda u: mix(6.1, 7.9, u)-1.1*sin(u*pi); X = lambda u: -8.4+16.8*u; g = random.Random(5)
    if not FAR(): M.tube('leather', [V(X(i/14), 0, h(i/14)) for i in range(15)], .045, 5)
    for k, (u, w, l) in enumerate(((.14,1.5,3.0),(.29,1.2,3.4),(.47,1.7,2.5),(.63,1.1,3.8),(.80,1.5,3.4))):
        f = lambda a, b, u=u, w=w, l=l, k=k: V(X(u)+(a-.5)*w*(1-.12*sin(b*pi)), .28*sin(a*5+b*3+k)*b+.10*b, h(u+(a-.5)*w/16.8)-b*l*(1-(.22*(1-abs(2*a-1)) if k % 2 == 0 else .18*a)*ease(.6,1,b)))
        if FAR(): plane(M, 'house', [[f(0,0),f(1,0),f(1,1),f(0,1)], [f(1,0),f(0,0),f(0,1),f(1,1)]]); continue
        drape(M, f, [i/5 for i in range(6)], [j/6 for j in range(7)], lambda i, j: 'house' if k % 2 == 0 or j != 4 else 'ash', 'house', (0,1,0), .02)
def crate(M, c, w, d, h, turn, m='leather'):
    M.box(m, c, (w,d,h), rot=(0,0,turn), bevel=.03)
    for s in (-.34,.34): M.box('pit', (c[0]+cos(rad(turn))*s*w, c[1]+sin(rad(turn))*s*w, c[2]-.005), (.07,d+.02,h+.02), rot=(0,0,turn), bevel=0)
@piece
def gihon_wares(M):
    """What is stored for a long siege: chests one on another, bales, jars of water and oil."""
    M.fine = 99; M.floor = .45
    if FAR(): M.box('leather', (.45,0,0), (1.9,1.0,1.55), bevel=.1); M.box('russet', (-1.0,0,0), (1.0,.8,.9), bevel=.1); return
    jar = lambda x, y, r, h, m: M.lathe(m, (x,y,0), [(.02,0),(r*.5,0),(r*.96,h*.36),(r,h*.52),(r*.8,h*.74),(r*.4,h*.86),(r*.4,h*.94),(r*.58,h),(.02,h*.96)], 10)
    for x, y, r, h, m in ((-1.35,.05,.36,1.15,'russet'),(-.78,-.22,.30,.90,'russet'),(-.95,.42,.22,.62,'tawny'),(-1.7,-.35,.26,.75,'tawny')): jar(x,y,r,h,m)
    crate(M, (.05,-.05,0), 1.05, .85, .72, 4); crate(M, (1.15,.0,0), .95, .80, .80, -6, 'rubber'); crate(M, (.15,-.10,.72), .85, .70, .58, -9, 'rubber'); crate(M, (1.05,-.05,.80), .80, .66, .52, 8); crate(M, (.55,-.10,1.32), .70, .60, .46, -3)
    for x, y, z, r in ((.45,.55,.0,.34),(1.2,.55,.0,.30),(.80,.50,.42,.24),(1.85,-.1,.0,.38),(1.9,.35,.0,.28)): cobble(M, 'leather', (x,y,z+r*.6), r, int(x*40)+int(z*7), (1,.85,.8)); ring_(M, 'pit', (x,y,z+r*.75), (0,0,1), r*.82, .022, 8, 3)
    for i in range(7): beam(M, 'leather', [V(-2.15+.06*(i % 3), -.55+.02*i, .07+.11*(i//3)), V(-2.1+.05*(i % 2), .5-.03*i, .09+.11*(i//3))], .10, .10)
@piece
def gihon_dye(M):
    """A dyer's yard: two vats of woad, a stirring pole, and a high frame with what has come out of them."""
    M.fine = 99; M.floor = .5
    for x, y, r in ((-1.0,.25,.78),(.60,-.20,.64)):
        if FAR(): M.cyl('rubber', (x,y,0), r, .85, seg=6, bevel=0); continue
        M.lathe('rubber', (x,y,0), [(.02,0),(r*.90,0),(r*1.02,.18),(r*.94,.30),(r*.98,.75),(r*1.04,.86),(r*.80,.88),(r*.80,.70),(.02,.70)], 12); M.lathe('house', (x,y,.70), [(.02,.04),(r*.81,.02)], 12)
        for z in (.30,.74): ring_(M, 'pit', (x,y,z), (0,0,1), r*.99, .045, 12, 4)
    if not FAR():
        beam(M, 'leather', [V(-1.35,.05,.6), V(-.55,.55,1.85)], .08, .08)
        for x, y in ((-.35,-.75),(.0,-.85),(-1.8,-.3)): M.lathe('russet', (x,y,0), [(.02,0),(.17,0),(.24,.25),(.14,.42),(.17,.48),(.02,.46)], 9)
    for x in (1.45, 3.35): M.box('leather', (x,.1,0), (.18,.18,2.95), bevel=.02)
    M.box('leather', (2.4,.1,2.85), (2.2,.14,.14), bevel=.02)
    for k, (x, w, l) in enumerate(((1.85,.62,2.2),(2.55,.60,1.75),(3.0,.40,2.4))):
        f = lambda u, v, x=x, w=w, l=l, k=k: V(x+(u-.5)*w, .1+.06*sin(u*8+v*3+k)*(.3+v)+.08, 2.95-v*l)
        if FAR(): plane(M, 'house', [[f(0,0),f(1,0),f(1,1),f(0,1)]]); continue
        drape(M, f, [i/4 for i in range(5)], [j/6 for j in range(7)], 'house', 'house', (0,1,0), .025)
@piece
def gihon_awning(M):
    """A blue roof on two poles against a wall behind it (-y): under it a low table, mats, a jug."""
    M.fine = 99; M.floor = .5
    f = lambda u, v: V((u-.5)*3.6, -.95+v*2.0+.03*sin(u*9), 3.0-v*.55-.14*sin(u*2*pi)**2*(.3+v))
    for x in (-1.7, 1.7):
        if FAR(): M.box('leather', (x,1.02,-.2), (.14,.14,2.65), bevel=0)
        else: camps.pole(M, 'leather', (x,1.05,-.2), (x,1.02,2.5), .08, .06, 7, .01, 3, x)
    if FAR(): return plane(M, 'house', [[f(0,0),f(0,1),f(1,1),f(1,0)], [f(1,0),f(1,1),f(0,1),f(0,0)]])
    drape(M, f, [i/8 for i in range(9)], [0,.33,.66,1], lambda i, j: 'house' if i % 3 != 1 else 'ash', 'house', (0,0,1), .03)
    M.box('house', (0,0,0), (3.0,1.7,.05), bevel=.02); M.box('ash', (0,0,.0), (2.6,1.35,.065), bevel=0)
    M.box('leather', (0,0,.38), (1.4,.7,.09), bevel=.02); [M.box('leather', (x,0,0), (.12,.6,.40), bevel=.02) for x in (-.55,.55)]
    M.lathe('russet', (.3,.05,.47), [(.02,0),(.10,0),(.17,.14),(.07,.30),(.10,.40),(.02,.40)], 9)
    for x, y in ((-1.05,.35),(1.05,-.3),(-.9,-.45)): cobble(M, 'tawny' if x < 0 else 'house', (x,y,.16), .30, int(x*9)+20, (1.1,1,.55))
@piece
def gihon_shrine(M):
    """A small house for a lamp that burns for the house's dead: a niche under a steep roof, a sickle on it, cloth strips."""
    M.fine = 99; M.floor = .45
    if FAR():
        S = Stone(M, 'dusk', 3); S.box((0,0,-.3), .75, .55, 2.5, (.65,.5), cham=.04); S.done(); turned(M, 'pit', (0,0,2.2), [(.85,0),(.02,1.4)], 4, 45); return
    S = Stone(M, 'rubber', 4); S.box((0,0,-.3), .95, .75, .62, cham=.07); S.done()
    S = Stone(M, 'dusk', 3); S.box((0,-.38,.3), .72, .18, 1.9, cham=.05)
    for x in (-.55,.55): S.box((x,.08,.3), .18, .34, 1.45, cham=.05, lump=.012)
    S.box((0,.05,1.75), .80, .55, .35, cham=.06); S.done()
    plane(M, 'pit', [[V(x,-.19,z) for x, z in ((-.37,.3),(.37,.3),(.37,1.75),(-.37,1.75))][::-1]])
    turned(M, 'pit', (0,.0,2.1), [(1.05,0),(.95,.10),(.34,.85),(.04,1.55)], 4, 45); sickle(M, (0,0,3.55), .36, .3, .07)
    M.box('rubber', (0,.05,.32), (.5,.4,.3), bevel=.04); M.lathe('russet', (0,.08,.62), [(.02,0),(.09,0),(.15,.08),(.12,.18),(.02,.19)], 8); M.lathe('glow', (0,.08,.80), [(.02,0),(.055,.04),(.02,.17)], 6)
    for k, x in enumerate((-.78,.78)): hanging_at(M, V(x, .47, 1.95), V(0,1,0), .24, 1.35, 3+k)
    for x, y in ((-.55,.55),(.6,.5),(.3,.62)): M.lathe('tawny', (x,y,.32), [(.02,0),(.10,0),(.12,.10),(.06,.17),(.08,.22),(.02,.2)], 7)
@piece
def gihon_shrub(M):
    """A thorn that has had no water."""
    M.fine = 99; M.floor = .7
    g = random.Random(12)
    def branch(p, d, l, r, depth):
        d = d.normalized(); q = p+d*l*.55+V(g.uniform(-.1,.1), g.uniform(-.1,.1), g.uniform(-.05,.08)); e = q+(d+V(g.uniform(-.6,.6), g.uniform(-.6,.6), g.uniform(-.2,.5))).normalized()*l*.55
        M.tube('leather', [p, q, e], r, 3 if depth < 2 else 5, r*.45)
        if depth <= 0: return
        for k in range(3 if depth == 2 else 2): branch(p.lerp(q, g.uniform(.6,1.0)), d+V(g.uniform(-.9,.9), g.uniform(-.9,.9), g.uniform(-.3,.6)), l*.68, r*.6, depth-1)
    for i in range(3 if FAR() else 6):
        a = i*2.4; branch(V(cos(a)*.1, sin(a)*.1, -.05), V(cos(a)*.8, sin(a)*.8, .8+g.uniform(-.2,.3)), .75, .05 if not FAR() else .07, 0 if FAR() else 2)
    if not FAR():
        for i in range(5): a = i*1.7; cobble(M, 'rubber' if i % 2 else 'ash', (cos(a)*.55, sin(a)*.55, .05), .12+.04*(i % 3), i+40, (1,1,.6), 1)
@piece
def gihon_flags(M):
    """Worn stones where many feet go."""
    M.fine = 99; M.floor = .8
    if FAR(): return plane(M, 'ash', [[V(-.2,-.2,.0),V(.2,-.2,.0),V(.2,.2,.0),V(-.2,.2,.0)]])
    S = Stone(M, 'ash', 5); S.flags(((-1.05,.12,-.95,-.05,.045),(.18,.98,-.80,.20,.04),(-.80,-.05,.02,.95,.04),(.02,.80,.28,1.05,.045)), -.05, .09, .04); S.done()

# what is only a detail takes the material of what it is on: every material is a draw
FOLD = dict(gihon_tower={'leather':'pit','dark':'pit'}, gihon_tower_b={'leather':'pit','band':'house'}, gihon_needle={'leather':'pit'}, gihon_banner={'leather':'band'},
    gihon_gate={'band':'ash'}, gihon_igate={'band':'ash'}, gihon_iwall={'leather':'pit'}, gihon_iwall_b={'leather':'pit','band':'ash'}, gihon_fold_in={'leather':'dusk'},
    gihon_wall_b={'russet':'dusk','leather':'dusk'}, gihon_hut={'tawny':'russet'}, gihon_screen={'gild':'leather','band':'ash'}, gihon_lamp={'dusk':'leather'},
    gihon_lines={'ash':'house'}, gihon_dye={'pit':'dusk'}, gihon_wares={'pit':'rubber','tawny':'russet'}, gihon_shrine={'tawny':'russet','dark':'pit','leather':'russet'}, gihon_shrub={'dusk':'leather','ash':'leather'})

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ([k for k in REG if k in sys.argv[1:] or k.removesuffix('_far') in sys.argv[1:]] or REG):
        f, camps.FAR = REG[n]; M = Model(n); f(M); fold(M, FOLD.get(n.removesuffix('_far'), {})); report(M, OUT)
