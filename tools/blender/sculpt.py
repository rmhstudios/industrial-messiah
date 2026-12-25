"""Sculpted stone: a body described as distances, melted together, then turned into one skin and thinned where it is flat.
Only numpy, no extra package. `colossus()` is the robed figure of the statue, 3 to 26 m high, front +Y."""
import bpy, bmesh, numpy as np
F = np.float32

def smin(a, b, k): h = np.maximum(k - np.abs(a-b), 0)/k; return np.minimum(a, b) - h*h*k*.25
def smax(a, b, k): return -smin(-a, -b, k)
def step(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def ball(P, c, r): q = [(p-o)/s for p, o, s in zip(P, c, r)]; k = np.sqrt(sum(v*v for v in q)); return (k-1)*k/np.maximum(np.sqrt(sum((v/s)**2 for v, s in zip(q, r))), 1e-4)
def rod(P, a, b, ra, rb=None):
    d = [j-i for i, j in zip(a, b)]; t = np.clip(sum((p-i)*v for p, i, v in zip(P, a, d))/sum(v*v for v in d), 0, 1); return np.sqrt(sum((p-i-v*t)**2 for p, i, v in zip(P, a, d))) - (ra + ((ra if rb is None else rb)-ra)*t)
def curve(P, pts, r): d = None; n = len(pts)-1; r = r if isinstance(r, (list, tuple)) else [r]*(n+1); [d := (q if d is None else np.minimum(d, q)) for q in (rod(P, pts[i], pts[i+1], r[i], r[i+1]) for i in range(n))]; return d
def pleat(f, soft=.05): return np.sqrt(np.sin(f*.5)**2 + soft)   # round on the ridge, sharp in the valley, as heavy cloth falls
def table(z, rows, k): return np.interp(z, [r[0] for r in rows], [r[k] for r in rows]).astype(F)

def skin(fun, lo, hi, h, block=48):
    """Surface nets over the box lo..hi with cells of h. -> vertices, quads"""
    n = [int(np.ceil((b-a)/h))+1 for a, b in zip(lo, hi)]; ax = [np.arange(k, dtype=F)*h + a for k, a in zip(n, lo)]
    D = np.concatenate([fun(np.meshgrid(ax[0], ax[1], ax[2][i:i+block], indexing='ij')).astype(F) for i in range(0, n[2], block)], 2); c = [m-1 for m in n]
    acc = np.zeros((*c, 3), F); cnt = np.zeros(c, F); s = D < 0
    for a in range(3):   # where edges cross the surface
        b, e = [q for q in range(3) if q != a]; lo_ = np.moveaxis(D, a, 0)[:-1]; hi_ = np.moveaxis(D, a, 0)[1:]; x = (lo_ < 0) != (hi_ < 0); t = np.where(x, lo_/np.where(x, lo_-hi_, 1), 0)
        for i in (0, 1):
            for j in (0, 1):
                sl = (slice(None), slice(i, i+c[b]), slice(j, j+c[e])); X, T = x[sl], t[sl]; X, T = np.moveaxis(X, 0, a), np.moveaxis(T, 0, a); cnt += X; acc[..., a] += T; acc[..., b] += X*i; acc[..., e] += X*j
    on = cnt > 0; idx = np.full(c, -1, np.int64); idx[on] = np.arange(on.sum()); V = (np.argwhere(on) + acc[on]/cnt[on][:, None])*h + np.array(lo); Q = []
    for a in range(3):
        b, e = [(1, 2), (2, 0), (0, 1)][a]; x = np.moveaxis(s, a, 0); x0, x1 = x[:-1], x[1:]; w = np.argwhere(x0 != x1); inside = x0[tuple(w.T)]; r = [q for q in range(3) if q != a]; p = np.zeros((len(w), 3), np.int64); p[:, a] = w[:, 0]; p[:, r[0]] = w[:, 1]; p[:, r[1]] = w[:, 2]
        ok = (p[:, b] > 0) & (p[:, e] > 0) & (p[:, b] < c[b]) & (p[:, e] < c[e]); p, inside = p[ok], inside[ok]; g = []
        for i, j in ((1, 1), (0, 1), (0, 0), (1, 0)): q = p.copy(); q[:, b] -= i; q[:, e] -= j; g.append(idx[tuple(q.T)])
        g = np.stack(g, 1); g[~inside] = g[~inside][:, ::-1]; Q.append(g)
    return V, np.concatenate(Q)
def carve(M, m, fun, lo, hi, h, tris):
    """One skin of `tris` triangles into the model."""
    V, Q = skin(fun, lo, hi, h); me = bpy.data.meshes.new('s'); me.from_pydata(V.tolist(), [], Q.tolist()); o = bpy.data.objects.new('s', me); bpy.context.collection.objects.link(o)
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = min(1., tris/(2*len(Q))); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); bm = bmesh.new(); bm.from_mesh(e.to_mesh())
    bpy.data.objects.remove(o); M._add(bm, m, (0,0,0), (0,0,0), 0)

GRIP = 3.75   # where the sword stands
def colossus(P):
    X, Y, Z = P; th = np.arctan2(X, Y); ab = np.abs(X); side = np.sign(X); R = np.sqrt(X*X+Y*Y)+1e-4; low = np.clip((15.5-Z)/12.5, 0, 1)
    def tube(rows):   # an upright body of elliptic sections
        a, b = table(Z, rows, 1), table(Z, rows, 2); q = np.sqrt((X/a)**2+(Y/b)**2)+1e-4; return R*(1-1/q)
    # gown: long pleats from the belt, pulled flat over the leg that carries no weight
    knee = curve(P, [(-.85,.5,13.8),(-1.15,1.75,8.9),(-1.25,1.25,3.0)], [1.0,1.02,.9]); taut = 1-.75*np.exp(-np.clip(knee, 0, 9)**2*1.6)*step(3.5, 6.5, Z)
    f = 22*th + 1.6*np.sin(2*th+.7) + 1.1*np.sin(3*th+Z*.22) + .5*np.sin(5*th-Z*.31); gown = tube([(2.5,3.35,2.75),(3.2,3.3,2.7),(5,2.95,2.4),(9,2.55,2.05),(13,2.3,1.8),(15.6,2.15,1.65),(17.5,2.4,1.8),(19.4,2.35,1.55),(20.6,1.5,1.2),(24,1.2,1.1)])
    gown = smin(gown, knee, 1.1) - (pleat(f)-.62)*(.07+.36*low**.8)*taut - (pleat(11*th+2.1*np.sin(th*2+Z*.12))-.6)*.22*low*taut
    gown = smax(gown, Z-20.9, .5); lap = (Z-17.6)*.42 - X; gown = gown - .13*step(-.05, .05, lap)*step(.0, .9, Y)*step(14, 15.5, Z) - (pleat(17*th+1.5*np.sin(Z*.5+th*2))-.6)*.20*step(20.5, 17.5, Z)*step(12, 15, Z)
    # mantle: a heavy sheet over shoulders and upper arms, open in front, its edge doubled over
    m = [(2.5,4.35,3.75),(3.4,4.3,3.7),(6,4.05,3.35),(10,3.80,2.95),(13,3.78,2.65),(15.0,3.88,2.45),(17.0,3.55,2.20),(18.8,3.12,1.95),(19.8,2.62,1.75),(20.6,1.85,1.60),(21.4,1.45,1.5),(26,1.3,1.4)]
    k = np.clip((19.8-Z)/16.5, 0, 1); g = 13*th + 1.0*np.sin(2*th+1.3) + .8*np.sin(3*th+.6+Z*.10) + .45*np.sin(th*5+Z*.17); g2 = 26*th + 1.7*np.sin(3*th+Z*.21) + 2.0*np.sin(2*th); out = smax(tube(m), Z-20.9, .6)
    out = out - (pleat(g, .03)-.60)*(.16+.66*k**.8)*step(20.6, 18.6, Z) - (pleat(g2)-.6)*(.07+.17*step(.25, .9, k))*step(20.4, 18.8, Z); wd = table(Z, [(2.5,2.35),(6,2.05),(11,1.75),(14,2.1),(16,1.75),(18.5,1.15),(20.5,.55),(26,.4)], 1) + .16*np.sin(Z*1.1+side*.8) + .07*np.sin(Z*2.7+side)
    gap = np.where(Y > 0, wd-ab, -9.); hem = np.exp(-((ab-wd-.22)/.22)**2)*(Y > 0)*.17; mantle = smax(smax(out-hem, -(out+.62), .12), gap, .22); mantle = smax(mantle, 3.25+.10*np.sin(th*7+1)-Z, .1)
    d = smin(gown, mantle, .10); d = np.minimum(d, ball(P, (-1.35,2.75,3.05), (.62,1.25,.50))); d = np.minimum(d, ball(P, (1.15,2.35,3.05), (.60,1.15,.46)))   # toes under the hem
    # hood with a serene face deep inside
    q = np.sqrt((X/1.15)**2+((Z-22.35)/1.62)**2)+1e-4; hood = smin(ball(P, (0,-.12,22.55), (1.78,1.95,2.45)), rod(P, (0,-.55,23.6), (0,-1.0,24.75), 1.05, .42), 1.4); hood = smin(hood, rod(P, (0,-.35,21.5), (0,-.25,20.0), 1.62, 2.15), 1.2)
    hood = hood - (pleat((q*2.3 + .35*np.sin(np.arctan2(X, Z-22.3)*3+.8))*tau_/1.5)-.6)*.17*step(1.05, 1.35, q)*step(-1.9, .2, Y); hood = hood - .16*np.exp(-((q-1.13)/.13)**2)*step(.2, .8, Y)
    hole = smax(ball(P, (0,1.9,22.25), (1.13,2.3,1.62)), -Y-.05, .1); hood = smax(hood, -hole, .10); d = smin(d, hood, .35)
    face = ball(P, (0,.42,22.15), (.93,.98,1.42)); face = smin(face, ball(P, (0,1.12,21.05), (.34,.30,.26)), .35); face = smin(face, ball(P, (0,1.18,22.78), (.72,.24,.13)), .20)
    face = smin(face, rod(P, (0,1.30,22.70), (0,1.63,22.02), .10, .17), .12); face = smin(face, ball(P, (0,1.42,21.96), (.26,.17,.10)), .10); face = smax(face, -ball(P, (.37,1.62,22.45), (.27,.34,.20)), .14); face = smax(face, -ball(P, (-.37,1.62,22.45), (.27,.34,.20)), .14)
    for s in (-1, 1): face = np.minimum(face, ball(P, (s*.37,1.19,22.44), (.21,.20,.13))); face = smin(face, ball(P, (s*.52,1.02,21.98), (.27,.27,.24)), .25)
    face = smin(face, ball(P, (0,1.36,21.60), (.30,.15,.075)), .05); face = smin(face, ball(P, (0,1.32,21.44), (.25,.15,.085)), .05); d = smin(d, face, .12)
    # arms: wide sleeves that hang from the forearm, open at the wrist
    for s, zw in ((1, 14.75), (-1, 13.62)):
        a, b = np.array((s*3.05,.75,15.15)), np.array((s*.80,GRIP-.12,zw)); v = b-a; L = np.sqrt((v*v).sum()); v = v/L; u = np.cross(v, (0,0,1)); u /= np.sqrt((u*u).sum()); w = np.cross(u, v); p = [X-a[0], Y-a[1], Z-a[2]]
        t = p[0]*v[0]+p[1]*v[1]+p[2]*v[2]; e = p[0]*u[0]+p[1]*u[1]+p[2]*u[2]; h = p[0]*w[0]+p[1]*w[1]+p[2]*w[2]; k = np.clip(t/L, -.2, 1); drop = .20+1.25*np.clip(k, 0, 1)**1.4; rv, rh = .72+drop*.62, .74+.06*k
        c = np.sqrt((e/rh)**2+((h+drop*.62)/rv)**2)+1e-4; q = np.sqrt(e*e+(h+drop*.62)**2); sl = q*(1-1/c); fold = (pleat((t*1.0+.55*(h+drop)+.12*np.sin(e*4+s))*tau_/.62)-.6)*.17*step(-.35, .5, h*-1+.55)
        sl = smax(sl-fold, t-L*.76-.10*np.sin(h*2.2), .10); sl = smax(sl, -1.0-t, .3); sl = smax(sl, -smax(q*(1-1/c)+.17, L*.50-t, .1), .06); d = smin(d, sl, .28)
        d = np.minimum(d, rod(P, a+v*L*.35, b-v*.22, .50, .30))   # forearm and wrist
        gx = np.array((0,GRIP,0)); hand = ball(P, (s*.50,GRIP-.06,zw), (.27,.36,.58)); hand = smin(hand, rod(P, b-v*.35, (s*.52,GRIP-.02,zw), .30, .32), .25)
        for i in range(4):   # fingers close round the grip
            z = zw+.42-.275*i; ln = (2.75, 2.95, 2.85, 2.5)[i]; r = .40; arc = [(s*r*np.cos(q_), GRIP+r*np.sin(q_), z-.05*np.sin(q_)) for q_ in np.linspace(.05, ln, 7)]; hand = smin(hand, curve(P, arc, [.155,.165,.150,.155,.140,.135,.115]), .07)
        r = .42; hand = smin(hand, curve(P, [(s*.42,GRIP-.22,zw+.30),(s*.20,GRIP-.42,zw+.50),(-s*.12,GRIP-.42,zw+.62),(-s*.36,GRIP-.16,zw+.62)], [.19,.17,.15,.12]), .10); d = np.minimum(d, hand)
    return d
tau_ = 2*np.pi
