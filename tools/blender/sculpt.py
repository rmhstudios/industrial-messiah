"""Sculpted stone: a body described as distances, melted together, then turned into one skin and thinned where it is flat.
Only numpy, no extra package. `shepherd_*` is the figure of the statue, 3 to 25 m high, front +Y."""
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

tau_ = 2*np.pi
def tube(P, rows):
    """An upright body of elliptic sections: [(z, half width, half depth)]"""
    X, Y, Z = P; q = np.sqrt((X/table(Z, rows, 1))**2+(Y/table(Z, rows, 2))**2)+1e-4; return (np.sqrt(X*X+Y*Y)+1e-4)*(1-1/q)
def shepherd_robe(P):
    X, Y, Z = P; th = np.arctan2(X, Y); low = np.clip((15.5-Z)/12.5, 0, 1); knee = curve(P, [(.75,.45,13.6),(1.0,1.75,8.7),(1.05,1.1,3.0)], [.95,.98,.85]); taut = 1-.8*np.exp(-np.clip(knee, 0, 9)**2*1.4)*step(3.5, 6.5, Z)
    d = tube(P, [(2.5,2.9,2.45),(3.2,2.85,2.4),(5,2.5,2.05),(9,2.15,1.75),(13,1.95,1.5),(15.4,1.75,1.35),(17.5,2.05,1.5),(19.2,2.15,1.35),(20.2,1.35,1.05),(21.2,.72,.72),(24,.66,.66)]); d = smin(d, knee, 1.0) - (pleat(16*th+1.4*np.sin(2*th+.7)+.9*np.sin(3*th+Z*.22))-.6)*(.05+.36*low**.8)*taut
    d = smax(d, Z-21.6, .3)
    for s in (-1, 1):   # sleeves to the elbow, then bare arms that come together before the chest
        a, b, c = (s*1.95,0,18.7), (s*2.55,.75,15.4), (s*.95,2.75,15.75); d = smin(d, rod(P, a, b, .78, .98), .35); d = np.minimum(d, rod(P, b, c, .50, .30))
        h = ball(P, (s*.66,3.05,15.85), (.60,.62,.24)); h = smin(h, rod(P, c, (s*.72,2.95,15.8), .29, .30), .2)
        for k in range(4): x = s*(1.02-.17*k); h = smin(h, curve(P, [(x*.95,3.15+.10*k,15.85),(x*.95,3.62+.10*k,16.02),(x*.86,3.80+.08*k,16.42),(x*.74,3.70+.06*k,16.72)], [.16,.15,.13,.10]), .06)
        h = smin(h, curve(P, [(s*1.10,2.95,15.95),(s*1.22,3.10,16.35),(s*1.02,3.22,16.72)], [.17,.14,.11]), .08); d = np.minimum(d, h)
    for x, y in ((-.95,2.35),(1.05,2.75)): d = np.minimum(d, ball(P, (x,y,3.05), (.48,1.0,.36)))
    n = rod(P, (0,-.05,20.0), (0,.18,22.3), .62, .56); f = ball(P, (0,.42,23.15), (.92,1.02,1.40)); f = f*1.
    for s in (-1, 1): f = smax(f, -ball(P, (s*.37,1.55,23.34), (.27,.34,.19)), .16); f = smin(f, curve(P, [(s*.10,1.40,23.62),(s*.36,1.33,23.72),(s*.66,1.05,23.60)], [.07,.08,.05]), .10); f = smin(f, ball(P, (s*.37,1.13,23.32), (.24,.20,.15)), .04); f = smin(f, ball(P, (s*.48,1.05,22.90), (.26,.24,.24)), .25)
    f = smin(f, curve(P, [(0,1.38,23.62),(0,1.49,23.25),(0,1.60,22.93)], [.085,.10,.125]), .12); f = smin(f, curve(P, [(-.15,1.46,22.88),(.15,1.46,22.88)], .075), .08); f = smin(f, ball(P, (0,1.27,22.43), (.19,.12,.055)), .04); return np.minimum(smin(d, n, .3), f)
def shepherd_wrap(P):
    """A long cloth: over his right shoulder, round the back, across the hips. Its folds run the way it is pulled."""
    X, Y, Z = P; th = np.arctan2(X, Y); front = step(-.6, .6, Y); body = tube(P, [(4,3.10,2.70),(6,2.85,2.45),(9,2.55,2.20),(13,2.35,1.95),(15.4,2.10,1.75),(17.5,2.32,1.85),(19.0,2.42,1.70),(20.0,1.75,1.40),(21.2,1.0,1.0)])
    body = smin(body, curve(P, [(.75,.6,13.6),(1.0,1.95,8.7),(1.05,1.3,4.0)], [1.1,1.15,1.05]), .9); top = np.where(X < 0, 14.6-X*3.6, 14.6-X*1.0)*front + (20.4-np.clip(X+.6, 0, 9)*2.2)*(1-front); pull = Z*1.25 + X*2.1*front - X*1.2*(1-front)
    d = body - (pleat(pull*1.35+1.1*np.sin(th*2.5)+.5*np.sin(Z*.5))-.6)*(.34+.16*step(15, 9, Z)) - (pleat(pull*3.1+1.5*np.sin(th*2))-.6)*.10 - .12*np.exp(-((Z-top+.35)/.35)**2); d = smax(smax(d, -(d+.5), .1), Z-top, .22); d = smax(d, 5.2+X*.55+.12*np.sin(th*6)-Z, .16)
    d = smin(d, smax(rod(P, (-1.95,.0,18.9), (-2.62,.72,15.3), 1.02, 1.22) - (pleat(pull*2.1)-.6)*.30, 14.2-Z+.2*np.sin(Y*3), .15), .3)
    t = [(-2.75,.55,15.0),(-2.95,.75,12.0),(-2.85,.9,8.2)]; fall = curve(P, t, [.62,.72,.80]) - (pleat(np.arctan2(X+2.9, Y-.7)*8+Z*.3)-.6)*.42; return smin(d, smax(fall, 7.9+.35*np.sin(X*5)-Z, .12), .25)
def lock(P, a, b, r0, r1, w, ph, n=12):
    k = [i/(n-1) for i in range(n)]; f = lambda t: tuple(p+(q-p)*t for p, q in zip(a, b)); g = [(f(t)[0]+w*t**.6*np.sin(ph+t*9.5), f(t)[1]+w*.7*t**.6*np.cos(ph+t*9.5), f(t)[2]) for t in k]; return curve(P, g, [(r0+(r1-r0)*t)*(1.1 if t < .85 else .7) for t in k])
def shepherd_hair(P):
    """Parted in the middle, waves down to the shoulders, a beard to the collar."""
    X, Y, Z = P; d = smax(ball(P, (0,.10,23.45), (1.12,1.20,1.36)), Y-.62-.55*step(23.9, 24.5, Z)+np.abs(X)*-.10, .15); d = d + .05*np.exp(-(X/.05)**2)*step(23.8, 24.2, Z) - (pleat(np.arctan2(Y-.2, np.abs(X)+.15)*17+Z*1.2)-.6)*.07
    for s in (-1, 1):
        for a in ((s*.30,1.02,24.33), ): d = smin(d, curve(P, [a,(s*.80,.95,23.95),(s*1.04,.62,23.3)], [.15,.22,.26]), .15)
        for i, (x, y, z, x2, y2, z2, r) in enumerate(((.88,.58,23.55,1.25,.95,20.1,.17),(.96,.38,23.6,1.55,.62,19.6,.20),(.98,.08,23.6,1.66,.15,19.2,.23),(.92,-.25,23.6,1.50,-.42,18.9,.25),(.78,-.55,23.6,1.12,-1.02,18.6,.27),(.50,-.82,23.6,.66,-1.42,18.4,.28),(.16,-.95,23.6,.20,-1.60,18.2,.28))): d = smin(d, lock(P, (s*x,y,z), (s*x2,y2,z2), r, r*1.25, .20, i*1.3+s), .09)
    d = np.minimum(d, smax(ball(P, (0,.55,22.55), (.94,.86,.95)), -smin(ball(P, (0,1.20,23.10), (.66,.9,.62)), ball(P, (0,1.5,22.45), (.21,.5,.065)), .06), .06) - (pleat(X*21+1.2*np.sin(Z*2.6))-.6)*.055); d = np.minimum(d, curve(P, [(-.42,1.18,22.36),(-.2,1.38,22.60),(0,1.44,22.62),(.2,1.38,22.60),(.42,1.18,22.36)], [.07,.11,.09,.11,.07]))
    for i, x in enumerate((-.55,-.28,0,.28,.55)): d = smin(d, lock(P, (x*1.1,1.02-abs(x)*.35,22.15), (x*.55,1.45-abs(x)*.3,20.75+abs(x)*.8), .27, .10, .07, i*1.9), .09)
    return d
