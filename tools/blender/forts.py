"""The fortresses of the houses, in pieces: python3 tools/blender/forts.py [name ...]
scripts/sim/forts.gd says where each goes. A piece looks to +y. Every piece is one MultiMesh and each material on it one more draw.
NAME_far is the same for the distance. What stands beyond 28 m goes 2.5 m into the ground, so walls and towers all do.
Gihon: two round walls, one within the other, eight slender towers with crescents and a needle. Plum and lilac stone, long blue cloths, lamps that are shuttered.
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
def blocks(M, m, P, s0, s1, rows, half, sd, long=1.7, seed=1, c=.07, deep=.09, lump=.035):
    """One face of a wall in blocks. rows: the joints between the courses. half(z): how far the face is from the line. sd: 1 the outer face, -1 the inner."""
    bm = bmesh.new(); g = random.Random(seed*13+sd)
    for i, (z0, z1) in enumerate(zip(rows, rows[1:])):
        n = max(1, round((s1-s0)/(long*g.uniform(.85,1.15)))); K = [s0]+[s0+(s1-s0)*(k+g.uniform(-.22,.22)+(.0 if i % 2 else .3))/n for k in range(1, n+(i % 2 == 0))]+[s1]; K = sorted(k for k in K if s0 <= k <= s1)
        for a, b in zip(K, K[1:]):
            if b-a < .12: continue
            j = g.uniform(-lump, lump); k = max(1, math.ceil((b-a)/1.1))
            def at(s, z, o): p, nn = P(s); return Z(p+nn*sd*(half(z)+o), z)
            B = [a+(b-a)*t/k for t in range(k+1)]; F = [a+c]+B[1:-1]+[b-c]; lo, hi = z0+c, z1-c
            for t in range(k):
                q = [at(B[t], z0, -deep), at(B[t+1], z0, -deep), at(F[t+1], lo, j), at(F[t], lo, j)]; quad(bm, *q[::-sd])
                q = [at(F[t], lo, j), at(F[t+1], lo, j), at(F[t+1], hi, j), at(F[t], hi, j)]; quad(bm, *q[::-sd])
                q = [at(F[t], hi, j), at(F[t+1], hi, j), at(B[t+1], z1, -deep), at(B[t], z1, -deep)]; quad(bm, *q[::-sd])
            quad(bm, *[at(a, z0, -deep), at(F[0], lo, j), at(F[0], hi, j), at(a, z1, -deep)][::-sd])
            quad(bm, *[at(F[-1], lo, j), at(b, z0, -deep), at(b, z1, -deep), at(F[-1], hi, j)][::-sd])
    finish(M, m, bm)
def band(M, m, P, s0, s1, prof, n=0, caps=True):
    """A moulding along the line: prof [(out from the line, z)], counterclockwise as seen from s1 (out to the right)."""
    n = n or max(1, math.ceil((s1-s0)/(2.0 if FAR() else 1.0))); bm = bmesh.new(); R = []
    for i in range(n+1): p, nn = P(s0+(s1-s0)*i/n); R.append([bm.verts.new(Z(p+nn*o, z)) for o, z in prof])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%len(prof)], b[(k+1)%len(prof)], b[k])) for k in range(len(prof))]
    if caps: bm.faces.new(R[0]); bm.faces.new(R[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def blade(M, m, P, s, o, w, h, t, lean=0., z=0.):
    """A merlon like the point of a lancet, standing on the wall."""
    p, n = P(s); p = p+V(0,0,z); x = V(n.y, -n.x, 0); K = ((-.5,0),(-.5,.45),(-.34,.74),(0,1),(.34,.74),(.5,.45),(.5,0)) if not FAR() else ((-.5,0),(0,1),(.5,0)); bm = bmesh.new()
    F = [bm.verts.new(p+n*(o+t/2+lean*v)+x*u*w+V(0,0,v*h)) for u, v in K]; B = [bm.verts.new(p+n*(o-t/2+lean*v)+x*u*w+V(0,0,v*h)) for u, v in K]; bm.faces.new(F); bm.faces.new(B[::-1])
    for i in range(len(K)): j = (i+1) % len(K); bm.faces.new((F[j], F[i], B[i], B[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def ends(M, m, P, s, half, z0, z1, sd):
    """Closes a wall that ends in the open."""
    p, n = P(s); zs = [z0, 0, 1.6, z1]; bm = bmesh.new()
    for a, b in zip(zs, zs[1:]): q = [Z(p+n*half(a), a), Z(p-n*half(a), a), Z(p-n*half(b), b), Z(p+n*half(b), b)]; quad(bm, *q[::sd])
    put(M, m, bm, False)

# ---------------------------------------------------------------- the outer wall
def half30(z): return .66+.52*max(0, 1-z/2.6)**1.6 if z > 0 else 1.18
def outer(M, P, s0, s1, seed, free=(False, False), half30=half30):
    """6.3 to the walk, lancets over it. Lilac grey, a plum foot and a plum crown that hangs over both sides."""
    top = 5.7
    if FAR():
        h = half30; Zs = (DEEP, 0, 2.4, top)
        for a, b in zip(Zs, Zs[1:]):
            m = 'dusk' if b <= 0 else 'ash'
            n = max(1, math.ceil((s1-s0)/4.5))
            for i in range(n):
                (p, np_), (q, nq) = P(s0+(s1-s0)*i/n), P(s0+(s1-s0)*(i+1)/n); bm = bmesh.new()
                for sd in (1,-1): f = [Z(p+np_*sd*h(a), a), Z(q+nq*sd*h(a), a), Z(q+nq*sd*h(b), b), Z(p+np_*sd*h(b), b)]; quad(bm, *f[::-sd])
                put(M, m, bm, False)
    else:
        blocks(M, 'dusk', P, s0, s1, (DEEP, 0, .75, 1.45), half30, 1, 1.35, seed, c=.14, deep=.18, lump=.09)
        blocks(M, 'ash', P, s0, s1, (1.45, 2.3, 3.2, 4.0, 4.9, top), half30, 1, 1.55, seed+1)
        blocks(M, 'dusk', P, s0, s1, (DEEP, 0, .75, 1.45), half30, -1, 1.35, seed+2, c=.14, deep=.18, lump=.09)
        blocks(M, 'ash', P, s0, s1, (1.45, 2.3, 3.2), half30, -1, 1.55, seed+3); blocks(M, 'dusk', P, s0, s1, (3.2, 3.75), half30, -1, .9, seed+4, c=.06); blocks(M, 'ash', P, s0, s1, (3.75, 4.75, top), half30, -1, 1.55, seed+5)
    band(M, 'dusk', P, s0, s1, [(-.62,top),(.62,top),(.94,top+.36),(.94,top+.72),(.72,top+.82),(-.72,top+.82),(-.94,top+.72),(-.94,top+.36)], caps=free[0] or free[1])
    n = max(1, round((s1-s0)/1.95))
    for i in range(n): blade(M, 'dusk', P, s0+(s1-s0)*(i+.5)/n, .58, 1.30, 1.45, .55, .06, top+.55)
    if not FAR():
        for i in range(n): p, nn = P(s0+(s1-s0)*(i+.5)/n); x = V(nn.y, -nn.x, 0); c = p+nn*.93+V(0,0,top+.55); bm = bmesh.new(); [quad(bm, c+x*dx+V(0,0,dz), c+x*(dx+.16)+V(0,0,dz), c+x*(dx+.08)+V(0,0,dz-.20)) for dx, dz in ((-.45,.08),(-.08,.08),(.29,.08))]; put(M, 'ash', bm, False)
    for i, e in enumerate(free):
        if e: ends(M, 'ash', P, (s0, s1)[i], half30, DEEP, top, -1 if i else 1)
@piece
def gihon_wall(M):
    M.fine = 99; M.floor = .5; P, a, b = arc(R30, A30); outer(M, P, a, b, 3)
@piece
def gihon_wall_b(M):
    """With a pier outside and a slit high up over it."""
    M.fine = 99; M.floor = .5; P, a, b = arc(R30, A30); outer(M, P, a, b, 11)
    hew(M, 'dusk', [(V(0,y,z),V(w,0,0),V(0,d,0)) for z, y, w, d in ((DEEP,.95,.66,.72),(0,.95,.64,.70),(2.6,.78,.45,.34),(5.0,.72,.34,.24),(5.9,.70,.30,.20))], 2, 0, .22)
    hew(M, 'dusk', [(V(1.25,y-.19,z),V(w,0,0),V(0,d,0)) for z, y, w, d in ((-.4,-1.30,.50,.52),(0,-1.30,.48,.50),(2.6,-1.00,.38,.38),(5.3,-.90,.30,.28),(5.9,-.80,.24,.18))], 6, 0, .16)
    if FAR(): return
    for x in (-1.15, 1.15): plane(M, 'dusk', [[V(x+.14,.80,3.45),V(x-.14,.80,3.45),V(x-.10,.80,4.45),V(x,.80,4.75),V(x+.10,.80,4.45)]])
    shutter(M, (-.45,-.73,2.9), (0,-1,0), .72, 1.35); M.box('ash', (-.45,-.86,2.66), (1.2,.34,.18), bevel=.04)
    for x in (-.80,-.30): M.lathe('russet', (x,-.90,2.84), [(.02,0),(.11,0),(.17,.12),(.13,.26),(.06,.31),(.08,.36),(.02,.36)], 8)

# ---------------------------------------------------------------- the inner wall
def half12(z): return .52+.23*max(0, 1-z/3.0)**1.4 if z > 0 else .75
ITOP = 12.6   # the walk of the inner wall
def inner(M, seed):
    P, a, b = arc(R12, A12); top = ITOP
    if FAR():
        for sd in (1,-1):
            for m, z0, z1 in (('pit',-.4,9.4),('ash',9.4,10.1),('pit',10.1,top)):
                for i in range(2): (p, np_), (q, nq) = P(a+(b-a)*i/2), P(a+(b-a)*(i+1)/2); f = [Z(p+np_*sd*half12(z0), z0), Z(q+nq*sd*half12(z0), z0), Z(q+nq*sd*half12(z1), z1), Z(p+np_*sd*half12(z1), z1)]; plane(M, m, [f[::-sd]])
    else:
        for sd in (1,-1):
            blocks(M, 'pit', P, a, b, (-.4, .8, 1.7, 2.65, 3.6, 4.6, 5.55, 6.5, 7.5, 8.5, 9.4), half12, sd, 1.5, seed+sd, lump=.03)
            blocks(M, 'ash', P, a, b, (9.4, 10.1), half12, sd, .8, seed+4+sd, c=.06)
            blocks(M, 'pit', P, a, b, (10.1, 11.1, top), half12, sd, 1.5, seed+2+sd, lump=.03)
    band(M, 'ash', P, a, b, [(-.5,top),(.5,top),(.70,top+.34),(.70,top+.62),(-.70,top+.62),(-.70,top+.34)], caps=False)
    for s in (a*.5, b*.5): blade(M, 'ash', P, s, .40, 1.10, 1.35, .55, .05, top+.45)
def blind(M):
    """A pointed arch that leads nowhere, on the face towards the yard."""
    if FAR(): return
    y = -.56
    for x in (-1.12, 1.12): hew(M, 'ash', [(V(x,y-d,z),V(w,0,0),V(0,d,0)) for z, w, d in ((-.3,.25,.30),(.5,.21,.22),(3.0,.17,.14),(3.2,.25,.22),(3.45,.20,.16))], int(x*3)+5, 0, .07, True)
    for s in (-1, 1):
        K = [V(s*1.12*(1-t**1.7), y-.08, 3.4+1.7*sin(t*pi/2)) for t in [i/6 for i in range(7)]]; beam(M, 'ash', K, .24, .30, (0,-1,0))
    plane(M, 'ash', [[V(.14,-.66,4.95),V(-.14,-.66,4.95),V(0,-.66,5.6)][::-1]])
@piece
def gihon_iwall(M):
    """13 high and 14 with its lancets, plum with a pale course and a pale crown: the darker ring that stands over the paler one. A blind arch in the yard."""
    M.fine = 99; M.floor = .5; inner(M, 5); blind(M)
def pier(M, x, sd, seed):
    K = ((-.4,.66,.62,.34),(0,.66,.62,.34),(3.2,.54,.48,.28),(3.5,.56,.54,.32),(3.8,.52,.40,.24),(ITOP-1.6,.50,.34,.20),(ITOP+.3,.60,.36,.26),(ITOP+.7,.60,.24,.16),(ITOP+1.9,.60,.03,.03))
    hew(M, 'pit' if sd > 0 else 'ash', [(V(x,y*sd,z),V(w,0,0),V(0,d,0)) for z, y, w, d in K], seed, 0, .14, True)
@piece
def gihon_iwall_b(M):
    """With a pier on both faces, and on the outer one a long cloth."""
    M.fine = 99; M.floor = .5; inner(M, 17); pier(M, 1.45, 1, 3)
    if FAR(): pier(M, 1.45, -1, 4); return plane(M, 'house', [[V(.3,.72,4.6),V(-1.0,.72,4.6),V(-1.0,.66,11.4),V(.3,.66,11.4)]])
    pier(M, 1.45, -1, 4); hanging(M, -.35, .76, 11.4, 1.35, 7.0, 21, wave=.04); hanging_at(M, V(-.1,-.66,9.0), V(0,-1,0), 1.3, 5.2, 3)
@piece
def gihon_iwall_t(M):
    """With a small turret that hangs on it and looks over the outer wall."""
    M.fine = 99; M.floor = .5; inner(M, 29); blind(M); y = .85
    turned(M, 'ash', (0,y,0), [(.05,8.8),(.45,9.4),(.55,10.2),(1.05,11.3),(1.12,11.5)], 8, 22.5)
    turned(M, 'pit', (0,y,0), [(1.0,11.45),(.95,14.4),(1.28,14.6),(1.25,14.8)], 8, 22.5)
    turned(M, 'ash', (0,y,0), [(1.20,14.75),(.62,15.8),(.30,16.9),(.04,17.6)], 8, 22.5)
    if not FAR(): shutter(M, (0,y+.93,12.3), (0,1,0), .40, 1.0); M.lathe('gild', (0,y,17.45), [(.02,0),(.17,.1),(.17,.22),(.02,.4)], 8)

# ---------------------------------------------------------------- towers
def crescent(M, m, c, r, t=.34, n=14, turn=0.):
    """Horns up. c: the lowest point of it."""
    n = n if not FAR() else 6; O = [V(r*sin(a), 0, -r*cos(a)) for a in [mix(-rad(148), rad(148), i/(2*n)) for i in range(2*n+1)]]
    tip = O[-1]; lift = r*.52; I = []
    for i in range(2*n+1):
        x = mix(-tip.x, tip.x, i/(2*n)); k = x/abs(tip.x); low = -r+lift; I.append(V(x, 0, low+(tip.z-low)*abs(k)**2.2))
    bm = bmesh.new(); Q = Matrix.Translation(V(*c)+V(0,0,r)) @ Matrix.Rotation(turn, 4, 'Z'); ring = lambda P_, y: [bm.verts.new(Q @ (p+V(0,y,0))) for p in P_]
    A, B, C, D = ring(O, t/2), ring(I, t/2), ring(O, -t/2), ring(I, -t/2)
    for i in range(2*n):
        for q in ((A[i],A[i+1],B[i+1],B[i]), (C[i+1],C[i],D[i],D[i+1]), (A[i+1],A[i],C[i],C[i+1]), (B[i],B[i+1],D[i+1],D[i])): bm.faces.new(q)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def turned(M, m, at, prof, seg=10, turn=0.):
    M.lathe(m, at, prof, seg if not FAR() else 6, rot=(0,0,turn))
def shutter(M, c, n, w, h):
    """A pointed window with its shutter closed: plum frame, wooden boards, a sliver of light."""
    c, n = V(*c), V(*n).normalized(); x = V(n.y, -n.x, 0); face = lambda m, k, o: plane(M, m, [[c+x*u*w*k+V(0,0,v*h*k-(k-1)*h*.5)+n*o for u, v in ((-.5,.72),(0,1),(.5,.72),(.5,0),(-.5,0))]])
    face('ash', 1.32, .02); face('leather', 1.0, .045); plane(M, 'glow', [[c+x*u+V(0,0,v)+n*.06 for u, v in ((-.025,.62*h),(.025,.62*h),(.025,.12*h),(-.025,.12*h))]])
@piece
def gihon_tower(M):
    """Slender, eight-sided, 12.5 to the point of its roof, and over it the crescent: 15 in all."""
    M.fine = 99; M.floor = .5
    if FAR():
        turned(M, 'dusk', (0,0,0), [(1.85,DEEP),(1.85,0),(1.25,3.0),(1.12,9.0)], turn=30); turned(M, 'ash', (0,0,0), [(1.12,9.0),(1.72,9.7),(1.72,10.3),(1.25,10.4)], turn=30); turned(M, 'pit', (0,0,0), [(1.12,10.4),(1.12,11.8),(1.55,11.9),(.6,13.4),(.2,14.4)], turn=30)
        crescent(M, 'gild', (0,0,14.2), 1.15, .42); return
    turned(M, 'dusk', (0,0,0), [(1.90,DEEP),(1.88,0),(1.82,.5),(1.60,1.2),(1.52,1.3),(1.36,2.6),(1.28,3.0),(1.22,5.6),(1.36,5.7),(1.36,6.05),(1.20,6.15),(1.12,9.0)], 8, 22.5)
    turned(M, 'ash', (0,0,0), [(1.12,8.9),(1.20,9.05),(1.30,9.35),(1.72,9.65),(1.74,10.25),(1.60,10.35),(1.20,10.40)], 16)
    for i in range(8): a = i/8*tau; p = V(cos(a)*1.66, sin(a)*1.66, 10.30); hew(M, 'ash', [(p,V(-sin(a)*.34,cos(a)*.34,0),V(cos(a)*.15,sin(a)*.15,0)),(p+V(0,0,.42),V(-sin(a)*.28,cos(a)*.28,0),V(cos(a)*.13,sin(a)*.13,0)),(p+V(0,0,.85),V(-sin(a)*.03,cos(a)*.03,0),V(cos(a)*.03,sin(a)*.03,0))], i, 0, .2, True)
    turned(M, 'pit', (0,0,0), [(1.12,10.38),(1.08,11.75),(1.22,11.85),(1.58,11.98),(1.55,12.10),(1.05,12.55),(.62,13.20),(.38,13.85),(.22,14.45),(.02,14.5)], 8, 22.5)
    for i in range(4): a = i*pi/2-pi/2; shutter(M, (cos(a)*1.11, sin(a)*1.11, 10.62), (cos(a), sin(a), 0), .46, .95); shutter(M, (cos(a)*1.24, sin(a)*1.24, 6.6), (cos(a), sin(a), 0), .34, .9)
    M.lathe('gild', (0,0,14.22), [(.02,0),(.30,.06),(.30,.18),(.12,.30),(.02,.30)], 8); crescent(M, 'gild', (0,0,14.45), 1.10, .34)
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
def gihon_pennon(M):
    """What hangs on the outside of a tower, from under its gallery. Its pole: at y 0."""
    M.fine = 99; M.floor = .6; hanging(M, 0, 1.55, 8.9, 1.25, 6.4, 4)

@piece
def gihon_banner(M):
    """On the face of the outer wall, from under its crown. It looks to +y, its pole at y 0."""
    M.fine = 99; M.floor = .6; hanging(M, 0, 0, 5.55, 1.7, 4.3, 8, wave=.05)

# ---------------------------------------------------------------- the needle
@piece
def gihon_needle(M):
    """26 high: what one knows the house by. Two galleries with cloths, and the largest crescent."""
    M.fine = 99; M.floor = .5
    if FAR():
        turned(M, 'pit', (0,0,0), [(2.35,-.4),(2.35,0),(1.55,4.0),(1.34,12.4)], turn=30); turned(M, 'ash', (0,0,0), [(1.34,12.4),(2.15,13.4),(2.15,14.2),(1.1,14.4)], turn=30); turned(M, 'pit', (0,0,0), [(1.08,14.4),(.90,18.8)], turn=30); turned(M, 'ash', (0,0,0), [(.90,18.8),(1.55,19.5),(1.55,20.1),(.8,20.3)], turn=30); turned(M, 'pit', (0,0,0), [(.78,20.3),(.62,22.0),(.95,22.3),(.16,24.0)], turn=30); crescent(M, 'gild', (0,0,23.6), 1.55, .5)
        for z, l, r in ((13.3,4.2,2.2),(19.4,2.8,1.6)): hanging(M, 0, r, z, 1.3, l, 3)
        return
    turned(M, 'pit', (0,0,0), [(2.45,-.4),(2.40,.5),(2.10,1.4),(1.98,1.5),(1.70,3.2),(1.55,4.0),(1.50,7.4),(1.68,7.5),(1.68,7.95),(1.46,8.05),(1.34,12.4)], 8, 22.5)
    for z, r in ((4.6,1.53),(10.6,1.40)): turned(M, 'ash', (0,0,z), [(r-.02,0),(r+.14,.08),(r+.14,.34),(r-.04,.44)], 8, 22.5)
    for z0, ri, ro, h in ((12.2,1.34,2.15,1.2),(18.5,.90,1.55,1.0)):
        turned(M, 'ash', (0,0,0), [(ri,z0),(ri+.10,z0+.2),(ri+.22,z0+h*.55),(ro,z0+h),(ro+.02,z0+h+.72),(ro-.18,z0+h+.82),(ri-.1,z0+h+.82)], 16)
        for i in range(8): a = i/8*tau+pi/8; p = V(cos(a)*(ro-.08), sin(a)*(ro-.08), z0+h+.76); T = V(-sin(a),cos(a),0); N = V(cos(a),sin(a),0); hew(M, 'ash', [(p,T*ro*.20,N*.14),(p+V(0,0,.5),T*ro*.16,N*.12),(p+V(0,0,1.0),T*.03,N*.03)], i, 0, .2, True)
    turned(M, 'pit', (0,0,0), [(1.08,14.2),(.96,16.2),(1.10,16.3),(1.10,16.55),(.94,16.65),(.90,18.7)], 8, 22.5)
    turned(M, 'pit', (0,0,0), [(.78,20.2),(.62,21.9),(.72,22.0),(1.02,22.25),(1.00,22.38),(.55,22.9),(.34,23.5),(.20,24.0),(.02,24.05)], 8, 22.5)
    for i in range(4):
        a = i*pi/2-pi/2; N = (cos(a), sin(a), 0)
        for z, r, w, h in ((2.6,1.79,.55,1.35),(8.7,1.45,.46,1.15),(14.9,1.05,.40,1.0),(20.55,.74,.30,.85)):
            if z > 3 or i: shutter(M, (cos(a)*r, sin(a)*r, z), N, w, h)
    M.lathe('gild', (0,0,23.6), [(.02,0),(.42,.08),(.42,.24),(.16,.40),(.02,.40)], 8); crescent(M, 'gild', (0,0,23.95), 1.40, .42)
    for turn in (0, pi/2, pi, -pi/2):   # cloths from both galleries, to the four winds
        for z, l, r, w in ((13.35,4.4,2.22,1.05),(19.45,2.9,1.62,.75)):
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
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m if i % 2 == 0 or FAR() else 'ash' if m == 'dusk' else 'dusk', bm, False)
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
    """The way in that is watched. 4.4 wide and 5.8 to the point of the arch. Over it a house of watchers with shutters, and the sign of the eye that is shut."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jamb(M, 'dusk', s, 2.2, 3.95, 1.25, 6.2, 3+s)
    lintel(M, 'ash', 2.2, 3.9, 5.8, 6.2, 1.12); arch(M, 'dusk', 2.2, 3.9, 5.8, .55, 1.32, 7)
    S = Stone(M, 'dusk', 8); S.box((0,0,6.2), 4.1, 1.45, .45, (4.3,1.62), cham=.08, under=True); S.done()
    S = Stone(M, 'ash', 9)
    if FAR(): S.box((0,0,6.65), 3.5, 1.45, 2.6, (3.3,1.35), cham=.05)
    else:
        for i, z in enumerate((6.65, 7.5, 8.35)):
            K = (-3.5,-2.1,-.7,.7,2.1,3.5) if i % 2 else (-3.5,-1.4,0,1.4,3.5)
            for a, b in zip(K, K[1:]): S.box(((a+b)/2,0,z), (b-a)/2-.005, 1.45-.04*i, .85, cham=.07, lump=.012)
    S.done(); S = Stone(M, 'dusk', 10); S.box((0,0,9.2), 3.7, 1.62, .5, (3.9,1.75), cham=.08, under=True); S.done()
    P, a, b = (lambda s: (V(s,0,0), V(0,1,0))), -3.6, 3.6
    for x in (-3.3,-1.65,0,1.65,3.3): blade(M, 'dusk', lambda s, x=x: (V(x,0,9.7), V(0,1,0)), 0, 1.40, 1.15, 1.4 if x else 1.9, .55, .06); blade(M, 'dusk', lambda s, x=x: (V(-x,0,9.7), V(0,-1,0)), 0, 1.40, 1.15, 1.4, .55, .06)
    for y in (-1, 1):
        S_ = lambda a_, b_, y=y: (V(-a_*y, y*1.46, 8.15+b_), V(0,y,0))
        if y > 0: shut(M, 'dusk', S_, 1.15, .16, .10, 10 if not FAR() else 4, 5 if not FAR() else 3)
    if FAR():
        for s in (-1,1): hanging(M, s*3.05, 1.75, 6.3, 1.2, 4.6, s)
        return
    for x in (-2.6, 2.6): shutter(M, (x, 1.45, 7.0), (0,1,0), .55, 1.25); shutter(M, (x, -1.45, 7.0), (0,-1,0), .55, 1.25)
    for x in (-1.2, 0, 1.2): shutter(M, (x, -1.45, 7.0), (0,-1,0), .5, 1.1)
    for s in (-1,1):
        hanging(M, s*3.05, 1.75, 6.3, 1.2, 4.6, s+5)
        M.box('leather', (s*2.08,.35,0), (.22,1.5,4.4), bevel=.04)   # the leaves of the gate, thrown back against the jambs
        for z in (.7,2.1,3.5): M.box('dark', (s*1.96,.35,z), (.06,1.52,.16), bevel=.01)
    for i in range(5): M.box('ash', (0,-1.2+i*.6,-.12), (4.3,.56,.15), bevel=.03)
@piece
def gihon_igate(M):
    """The gate of the inner wall, at the back. 4 wide, 5.6 to the point, two stout little towers beside it."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jamb(M, 'pit', s, 2.0, 3.15, .78, 12.6, 13+s, 1.0)
    lintel(M, 'pit', 2.0, 4.2, 5.6, 12.6, .72); arch(M, 'ash', 2.0, 4.2, 5.6, .5, .90, 6)
    S = Stone(M, 'ash', 12); S.box((0,0,12.6), 3.2, .92, .55, (3.35,1.05), cham=.08, under=True); S.done()
    for x in (-1.05, 1.05):
        for y in (-1, 1): blade(M, 'ash', lambda s, x=x, y=y: (V(x*y,0,13.15), V(0,y,0)), 0, .70, 1.05, 1.15, .5, .05)
    for s in (-1,1):
        turned(M, 'ash', (s*2.75,.0,13.1), [(.75,0),(.80,.15),(.72,.3),(.66,1.9),(.90,2.0),(.86,2.15),(.40,2.75),(.16,3.45),(.02,3.5)], 8, 22.5); crescent(M, 'gild', (s*2.75,0,16.45), .62, .24)
        hanging(M, s*2.45, 1.12, 10.6, .9, 6.6, 9+s, sign=not FAR())
    if FAR(): return
    for y in (-1, 1): shut(M, 'ash', lambda a, b, y=y: (V(-a*y, y*.74, 9.6+b), V(0,y,0)), .80, .11, .07, 9, 5)
    for i in range(4): M.box('ash', (0,-.75+i*.5,-.12), (3.9,.46,.15), bevel=.03)

# ---------------------------------------------------------------- the gate that has to be found
FOLD_OUT = ((97.5,30),(103,30.7),(110,31.8),(119,32.0),(128.5,31.85))
FOLD_IN = ((114,26.0),(125,26.0),(134,26.7),(143,28.5),(150,30))   # both run the same way round, or their faces are inside out
def half_fold(z): return .55+.2*max(0, 1-z/2.0) if z > 0 else .75
@piece
def gihon_fold_out(M):
    """The wall goes on past where the way is, so from the field there is no way. Built where it stands."""
    M.fine = 99; M.floor = .5; P, a, b = along(FOLD_OUT); outer(M, P, a, b, 21, (False, True), half_fold)
    p, n = P(b); hew(M, 'dusk', [(Z(p,z),V(n.x,n.y,0)*w,V(-n.y,n.x,0)*d) for z, w, d in ((DEEP,.64,.52),(0,.64,.52),(2.4,.56,.44),(6.4,.62,.42),(7.6,.55,.30),(8.6,.04,.04))], 3, 0, .25)
@piece
def gihon_fold_in(M):
    M.fine = 99; M.floor = .5; P, a, b = along(FOLD_IN); outer(M, P, a, b, 27, (True, False), half_fold)
    p, n = P(a); hew(M, 'dusk', [(Z(p,z),V(n.x,n.y,0)*w,V(-n.y,n.x,0)*d) for z, w, d in ((DEEP,.64,.52),(0,.64,.52),(2.4,.56,.44),(6.4,.62,.42),(7.6,.55,.30),(8.6,.04,.04))], 4, 0, .25)
    if FAR(): return
    for s in (a+1.6, a+5.2): p, n = P(s); hanging_at(M, Z(p+n*.70, 5.6), n, 1.3, 3.0, int(s))
def hanging_at(M, c, n, w, l, seed):
    """A cloth on a wall that looks to n."""
    x = V(n.y, -n.x, 0); f = lambda u, v: c+x*(u-.5)*w+n*(.05+.06*sin(u*8+v*4+seed)*(.2+v))+V(0,0,-v*l*(1-.16*(1-abs(2*u-1))*ease(.7,1,v)))
    drape(M, f, [i/5 for i in range(6)], [j/8 for j in range(9)], 'house', 'house', tuple(n), .02); M.tube('leather', [f(-.1,0)+V(0,0,.05), f(1.1,0)+V(0,0,.05)], .07, 6)

# ---------------------------------------------------------------- between the walls
def pointed_door(M, x, y, w, h):
    plane(M, 'dusk', [[V(x+u*w,y,v*h) for u, v in ((-.62,0),(-.62,.76),(0,1.16),(.62,.76),(.62,0))]])
def hut(M, seed, W, D, H, roof):
    """A low house against the outer wall: its back to -y (there stands the wall), its front to +y."""
    g = random.Random(seed); x0, x1 = -W/2, W/2; S = Stone(M, 'ash', seed)
    if FAR(): S.box((0,0,-2.5), W/2, D/2, H+2.5, (W/2-.1,D/2-.1), cham=.05)
    else:
        S.box((0,0,-2.5), W/2+.05, D/2+.05, 2.5, cham=.06); z = 0
        for i, h in enumerate((.75,.68,.70,H-2.13)):
            K = [x0]+sorted(g.uniform(x0+.7, x1-.7) for _ in range(1))+[x1]
            for a, b in zip(K, K[1:]): S.box(((a+b)/2,0,z), (b-a)/2-.005, D/2-.03*i+g.uniform(-.02,.02), h, cham=.07, lump=.014)
            z += h
    S.done(); S = Stone(M, 'dusk', seed+1); S.box((0,0,H), W/2+.22, D/2+.20, .30, cham=.07, under=True)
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
        camps.pole(M, 'leather', (x,0,-.3), (x+.03*(i-1),0,5.05+.25*(i == 1)), .17, .11, 8, .006, 5, i); cobble(M, 'dusk', (x,0,.12), .46, i+2, (1,1,.55))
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
    if FAR(): S = Stone(M, 'ash', 3); S.box((0,0,-.4), 3.5, .50, 3.6, (3.5,.40), cham=.04); S.done(); S = Stone(M, 'dusk', 4); S.box((0,0,3.2), 3.6, .58, .4, cham=.05); S.done(); return
    for sd in (1,-1): blocks(M, 'ash', P, a, b, (-.4,.7,1.55,2.4,3.2), half, sd, 1.3, 31+sd)
    for s, sd in ((a, 1), (b, -1)): ends(M, 'ash', P, s, half, -.4, 3.2, sd)
    band(M, 'dusk', P, a-.08, b+.08, [(-.46,3.2),(.46,3.2),(.62,3.42),(.45,3.66),(-.45,3.66),(-.62,3.42)])
    for x in (-3.5, 3.5): hew(M, 'dusk', [(V(x,0,z),V(w,0,0),V(0,w,0)) for z, w in ((-.4,.56),(1.0,.48),(3.7,.44),(4.1,.56),(4.3,.40),(4.9,.04))], int(x+9), 0, .2, True)
def lantern(M, c, s=1.):
    """A lamp whose light goes only where its shutters let it."""
    c = V(*c); S = [(c+V(0,0,z*s), V(w*s,0,0), V(0,w*s,0)) for z, w in ((0,.14),(.10,.24),(.55,.26),(.62,.24))]; hew(M, 'leather', S, 1, 0, .2, True)
    M.lathe('dusk', c+V(0,0,.60*s), [(.02,0),(.38*s,0),(.30*s,.10*s),(.10*s,.30*s),(.02,.36*s)], 8)
    for a in range(4):
        n = V(cos(a*pi/2), sin(a*pi/2), 0); x = V(-n.y, n.x, 0)
        for z in (.22,.36,.50): plane(M, 'glow', [[c+n*.262*s+x*u*s+V(0,0,v*s) for u, v in ((-.13,z-.035),(.13,z-.035),(.13,z+.02),(-.13,z+.02))]])
@piece
def gihon_lamp(M):
    M.fine = 99; M.floor = .5
    if FAR(): M.box('leather', (0,0,-.2), (.16,.16,2.5), bevel=0); M.box('glow', (0,0,2.35), (.36,.36,.42), bevel=0); return
    camps.pole(M, 'leather', (0,0,-.2), (0,0,2.3), .10, .075, 7, .008, 4, 2); cobble(M, 'dusk', (0,0,.10), .34, 5, (1,1,.6)); lantern(M, (0,0,2.25))
@piece
def gihon_lines(M):
    """Cloths from the dyer, on a rope high over the way from wall to wall: 15 m along x, the end at +x the higher one."""
    M.fine = 99; M.floor = .7; h = lambda u: mix(6.1, 7.9, u)-1.1*sin(u*pi); X = lambda u: -8.4+16.8*u; g = random.Random(5)
    if not FAR(): M.tube('leather', [V(X(i/14), 0, h(i/14)) for i in range(15)], .045, 5)
    for k, (u, w, l) in enumerate(((.14,1.5,3.0),(.29,1.2,3.4),(.47,1.7,2.5),(.63,1.1,3.8),(.80,1.5,3.4))):
        f = lambda a, b, u=u, w=w, l=l, k=k: V(X(u)+(a-.5)*w*(1-.12*sin(b*pi)), .28*sin(a*5+b*3+k)*b+.10*b, h(u+(a-.5)*w/16.8)-b*l*(1-(.22*(1-abs(2*a-1)) if k % 2 == 0 else .18*a)*ease(.6,1,b)))
        if FAR(): plane(M, 'house', [[f(0,0),f(1,0),f(1,1),f(0,1)], [f(1,0),f(0,0),f(0,1),f(1,1)]]); continue
        drape(M, f, [i/5 for i in range(6)], [j/6 for j in range(7)], lambda i, j: 'house' if k % 2 == 0 or j != 4 else 'ash', 'house', (0,1,0), .02)
@piece
def gihon_wares(M):
    """What one keeps by a door: jars of water, sacks, a bench, sticks for the fire."""
    M.fine = 99; M.floor = .45
    if FAR(): M.box('russet', (0,0,0), (2.2,.9,.8), bevel=.1); return
    jar = lambda x, y, r, h, m: M.lathe(m, (x,y,0), [(.02,0),(r*.5,0),(r*.96,h*.36),(r,h*.52),(r*.8,h*.74),(r*.4,h*.86),(r*.4,h*.94),(r*.58,h),(.02,h*.96)], 10)
    for x, y, r, h, m in ((-1.0,0,.34,1.05,'russet'),(-.42,-.18,.28,.82,'tawny'),(-.68,.42,.22,.62,'russet')): jar(x,y,r,h,m)
    for x, y, r, m in ((.35,-.15,.36,'fawn'),(.85,.05,.30,'tawny'),(.55,.35,.26,'fawn')): cobble(M, m, (x,y,r*.55), r, int(x*40), (1,.9,.75))
    M.box('leather', (1.75,0,.42), (.55,1.3,.12), bevel=.03); [M.box('leather', (1.75,s*.5,0), (.45,.14,.44), bevel=.02) for s in (-1,1)]
    for i in range(7): beam(M, 'leather', [V(-1.75+.06*(i % 3), -.55+.02*i, .07+.11*(i//3)+.0), V(-1.7+.05*(i % 2), .5-.03*i, .09+.11*(i//3))], .10, .10)
@piece
def gihon_dye(M):
    """A dyer's yard: two vats of woad and a frame with what has come out of them."""
    M.fine = 99; M.floor = .5
    for x, y, r in ((-1.0,.25,.72),(.55,-.20,.60)):
        if FAR(): M.cyl('dusk', (x,y,0), r, .8, seg=6, bevel=0); continue
        M.lathe('leather', (x,y,0), [(.02,0),(r*.86,0),(r,.35),(r*.94,.80),(r*.80,.82),(r*.80,.66),(.02,.66)], 12); M.lathe('sea', (x,y,.66), [(.02,.04),(r*.81,.02)], 12)
        for z in (.18,.62): ring_(M, 'dusk', (x,y,z), (0,0,1), r*(.95 if z < .3 else .98), .05, 12, 5)
    for x in (1.45, 3.05): M.box('leather', (x,.1,0), (.16,.16,2.35), bevel=.02)
    M.box('leather', (2.25,.1,2.25), (1.9,.14,.14), bevel=.02)
    for k, (x, w, l) in enumerate(((1.85,.62,1.55),(2.65,.66,1.25))):
        f = lambda u, v, x=x, w=w, l=l, k=k: V(x+(u-.5)*w, .1+.06*sin(u*8+v*3+k)*(.3+v)+.08, 2.36-v*l)
        if FAR(): plane(M, 'house', [[f(0,0),f(1,0),f(1,1),f(0,1)]]); continue
        drape(M, f, [i/4 for i in range(5)], [j/5 for j in range(6)], 'house', 'house', (0,1,0), .025)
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
def gihon_ladder(M):
    """Against a wall behind it, up to 5: somebody has to get to the walk."""
    M.fine = 99; M.floor = .55
    if FAR(): return M.box('leather', (0,.25,0), (.7,.08,4.8), rot=(8,0,0), bevel=0)
    for x in (-.34,.34): camps.pole(M, 'leather', (x,.85,-.1), (x*.9,0,5.2), .07, .055, 6, .008, 4, x*5)
    for i in range(10): v = .06+.092*i; M.tube('leather', [V(-.34,.85*(1-v),v*5.3), V(.34,.85*(1-v),v*5.3)], .045, 5)
@piece
def gihon_flags(M):
    """Worn stones where many feet go."""
    M.fine = 99; M.floor = .8
    if FAR(): return plane(M, 'ash', [[V(-.2,-.2,.0),V(.2,-.2,.0),V(.2,.2,.0),V(-.2,.2,.0)]])
    S = Stone(M, 'ash', 5); S.flags(((-1.05,.12,-.95,-.05,.045),(.18,.98,-.80,.20,.04),(-.80,-.05,.02,.95,.04),(.02,.80,.28,1.05,.045)), -.05, .09, .04); S.done()

# what is only a detail takes the material of what it is on: every material is a draw
FOLD = dict(gihon_tower={'leather':'pit'}, gihon_needle={'leather':'pit'}, gihon_banner={'leather':'band'}, gihon_pennon={'leather':'band'}, gihon_gate={'dark':'dusk','band':'ash'}, gihon_igate={'band':'ash'},
    gihon_iwall_b={'leather':'pit','band':'ash'}, gihon_fold_in={'leather':'dusk'}, gihon_hut={'tawny':'russet'}, gihon_screen={'gild':'leather','band':'ash'}, gihon_lamp={'dusk':'leather'},
    gihon_lines={'ash':'house'}, gihon_dye={'sea':'house','dusk':'leather'}, gihon_wares={'fawn':'tawny'}, gihon_awning={'tawny':'russet'})

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ([k for k in REG if k in sys.argv[1:] or k.removesuffix('_far') in sys.argv[1:]] or REG):
        f, camps.FAR = REG[n]; M = Model(n); f(M); fold(M, FOLD.get(n.removesuffix('_far'), {})); report(M, OUT)
