"""What a pilgrim can put on: hair, beards, raiment, crowns, lights and the cloak, one GLB each in assets/models/wear.
All of it is made on the same body as people.py and carries the same joints, so any part goes with any other. See docs/ART_GUIDE.md, "Your likeness".
Usage: python tools/blender/wear.py [hair_long beard_full ..]"""
import random
from people import *
from people import _st, _bt
OUTDIR = os.path.join(OUT, 'wear'); os.makedirs(OUTDIR, exist_ok=True)
del Person.sheet   # the net of the multitude: `save` takes anything of that name for a cape. Nothing here is made with it
import kit; kit.COL.update(scarlet=(.84,.07,.035), sea=(.45,.68,.9))   # the stones of the crown of pure gold

# ---------------------------------------------------------------- hair
def line(a): return 41 + 8*math.exp(-((a-PART)/13)**2) - 44*smooth(48,78,abs(a)) - 22*smooth(80,120,abs(a))   # where the hair begins, seen from the middle of the head
def scalp(P, off=.001, thick=.006, full=.007, m='hair', low=0.): P.dome(m, (-180,180), (41+low,89), lambda a, b: off + full*smooth(41,74,b), thick, (44,14), soft=9, edge=lambda a, b, x, y: (a, b + (1-y)*(line(a)-41)))
def free(v, off, z=1.56):
    """Pushes a point that hangs below the chin away from the shoulders and what lies on them."""
    v = Vector(v)
    if v.z > z: return v
    for _ in range(3):
        h = _st.find_nearest(v)
        if h[0]: v += h[1]*max(off*smooth(z, z-.05, v.z) - (v-h[0]).dot(h[1]), 0)
    return v
def lane(x, z, side, off, least=.075):
    """Where hair lies that hangs down the breast (side 1) or the back (-1)."""
    h = _st.ray_cast(Vector((x, side*.6, z)), Vector((0,-side,0)), .6) if z < 1.52 else (None,); return Vector((x, side*max(h[0].y*side + off if h[0] else 0, least), z))
def trail(c): return ('head', 'torso', smooth(1.545, 1.40, c.z)*.999)   # what lies on the shoulders stays there when the head turns
def roots(n, low=0., high=89, seed=3):
    """Spread evenly over the scalp."""
    g = random.Random(seed); out = []
    for i in range(n*3):
        z = 1-(i+.5)/(n*3)*1.55; a = ((i*137.508 + 180) % 360) - 180; b = math.degrees(math.asin(max(-1, min(1, z)))); a += g.uniform(-4,4); b += g.uniform(-3,3)
        if line(a)+low < b < high: out.append((a, b))
    return out
def swirl(a, b):
    """Which way short hair lies: out from the crown of the head, forward over the brow."""
    q = lambda a, b: Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b)))); p, c = q(a, b), q(170, 66); d = p - c; d = d - p*d.dot(p); d = d + Vector((0,.25,-.35)); d = d - p*d.dot(p); return p, d.normalized()
def lie(p, d, l, lift): q = (p + d*l/.105).normalized(); return at(math.degrees(math.atan2(q.x, q.y)), math.degrees(math.asin(q.z)), lift)
def curl(P, pts, r, w, turns, g, seg=4, step=9, taper=.4):
    """A strand wound round a line."""
    Q = [Vector(p) for p in pts]; n = int(turns*step); ph = g.random()*tau; s = g.choice((-1, 1)); C = []
    for i in range(n+1):
        u = i/n*(len(Q)-1); k = min(int(u), len(Q)-2); t = u-k; p = Q[k].lerp(Q[k+1], t); d = (Q[k+1]-Q[k]).normalized(); x = d.cross(Vector((.2,.3,1)) if abs(d.z) < .9 else Vector((1,.2,0))).normalized(); y = d.cross(x); a = ph + s*i/step*tau; f = min(1, i/step*1.5+.15); C.append(p + (x*cos(a) + y*sin(a))*r*f)
    P.tube('hairlight' if g.random() < .22 else 'hair', C, w, seg, 'head', w*taper); P.l[-1][3] = .1
def hair_waves(P): hair(P)
def hair_long(P):
    """To the middle of the back, parted in the middle, falling in slow waves."""
    g = random.Random(21); scalp(P); top = lambda a, off: at(a*.35, 84, off)
    for layer in (0, 1, 2):
        for s in (-1, 1):
            n = 12 - layer
            for i in range(n):
                k = (i+.5*layer+.4*g.random())/n; a = 40 + 142*k; off = .003 + .005*layer; q = at(s*max(a, 64), 8, off+.004*(a < 75)); fore = k < .26 - .05*layer; ph = k*7 + layer*2.1; end = 1.225 + .03*g.random() + .05*layer if fore else 1.130 + .04*g.random() + .035*layer + .05*(1-smooth(.26,.5,k))
                x = s*(.078 + .075*(k/.26)*.5) if fore else s*.128*max(0, 1-(k-.26)/.74)**.8; p = [top(s*(10+a*.5), .012), at(s*(16+a*.42), 62, .015+.003*layer), at(s*(28+a*.62), 36, .009+.004*layer), q]
                low = Vector((q.x*.93, q.y + (.020 if fore else -.012), 1.600)); p.append(low); z1 = 1.500; side = 1 if fore else -1; L = z1-end
                for u in (0,.14,.28,.42,.56,.70,.84,1.): v = lane(x*(1+.10*u) + .011*sin(ph+u*8)*smooth(0,.3,u), z1-L*u, side, .050 + .007*layer, .072 if fore else .085); v.y += side*.008*cos(ph+u*8)*smooth(0,.3,u); p.append(v)
                clump(P, p, (.0185 + .005*g.random()), 6, 1.05, .5, g=g)
    crown(P, g)
    for s in (-1, 1): [clump(P, [at(s*4, 74, .013), at(s*(24+8*k), 50-6*k, .019), at(s*(50+6*k), 22-6*k, .017), at(s*(66+3*k), -8, .013), at(s*70, -34, .016), Vector((s*(.074+.006*k), .072, 1.510)), lane(s*(.082+.006*k), 1.440, 1, .056), lane(s*(.086+.010*k), 1.36, 1, .060)], .0125, 6, 1., .5, g=g) for k in (0, 1)]
    for q in P.l[1:]: q[2] = trail
def hair_bob(P):
    """To the chin, straight and full, with a fringe."""
    g = random.Random(5); scalp(P)
    for layer in (0, 1):
        for s in (-1, 1):
            n = 15 - 2*layer
            for i in range(n):
                k = (i+.5*layer+.3*g.random())/n; a = 48 + 134*k; c = rad(a); q = at(s*max(a,60), 6, .010+.007*layer); end = 1.548 - .022*k + .012*g.random() + .02*layer; L = q.z-end; o = Vector((s*sin(c), cos(c), 0)); p = [at(s*a*.5, 80, .014), at(s*(14+a*.6), 60, .018+.004*layer), at(s*(20+a*.75), 34, .016+.006*layer), q]
                for u in (.2,.4,.6,.8,.93,1.): p.append(q + Vector((0,0,-L*u)) + o*(.014*sin(min(1,u*1.15)*pi*.75) - .030*smooth(.72,1,u)))
                clump(P, p, .0175 + .003*g.random(), 7, 1.1, .5, .0008, g)
    crown(P, g, 0)
    for i in range(15): a = -54 + 108*(i+.5)/15 + g.uniform(-2,2); clump(P, [at(a*.45, 78, .013), at(a*.75, 58, .021), at(a*.95, 40, .022), at(a, 24, .018), at(a*1.02, 13 - 9*abs(a/54)**2 + g.uniform(-2,2), .012)], .0125, 6, 1.05, .5, .0006, g)
def hair_curls(P):
    """A cloud of loose curls that covers the ears."""
    g = random.Random(9); scalp(P, full=.012)
    for a, b in roots(150, -3, seed=4):
        p, d = swirl(a, b); fall = (1-smooth(20, 70, b))*smooth(-28, 0, b); out = .014 + .016*smooth(-10, 60, b) + .010*g.random(); l = .030 + .042*fall + .014*g.random(); q0, q1 = at(a, b, .002), at(a, b, out); e = lie(p, d, l*.55, out+.004); f = e + (Vector((p.x, p.y, 0))*.010 + Vector((0,0,-1)))*l*.62; f = f if b < 40 else lie(p, d, l*1.05, out*.7)
        if abs(a) < 38 and b < 62: f = lie(p, d, l*.8, out*.55)
        curl(P, [q0, q1, e, f], .0088 + .0024*g.random(), .0056, 4.0, g, 4, 7, .5)
def hair_crop(P):
    """Short, combed forward."""
    g = random.Random(2); scalp(P, full=.004)
    for a, b in roots(190, 1, seed=8):
        if 58 < abs(a) < 104 and b < line(a)+7: continue
        p, d = swirl(a, b); l = (.046 + .012*smooth(30, 70, b) + .010*g.random())*(.55+.45*smooth(-24, 6, b)); up = .005 + .008*smooth(10, 70, b) + .003*g.random(); d = (d + p.cross(d)*g.uniform(-.3,.3)).normalized(); clump(P, [at(a, b, .001), lie(p, d, l*.3, up), lie(p, d, l*.68, up*.95), lie(p, d, l, up*.3)], .0118, 5, 1.4, .5, .0009, g)
def swept(P, g, K, n=40, off=.011, layers=1, step=18, wisps=True):
    """All the hair drawn back along the head to one point."""
    scalp(P, full=.006); k = (K-HEAD).normalized(); s0 = [(a, line(a)+1) for a in ((i+.5)/n*360-180 for i in range(n))]
    for L in range(layers):
        for a, b in s0:
            a += g.uniform(-3,3); b += L*step; p = Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b)))); t = [p.lerp(k, u).normalized() for u in (0,.18,.4,.62,.82)]; f = off + .003*L
            if b > 88: continue
            pts = [at(math.degrees(math.atan2(q.x, q.y)), math.degrees(math.asin(q.z)), f*(.15 if i == 0 and not L else 1)*(1+.5*(i == 1)*(abs(a) < 60))) for i, q in enumerate(t)]; clump(P, pts + [K - k*.004], .0165, 6, 1.2, .5, .0010, g)
    if wisps:
        for s in (-1, 1): clump(P, [at(s*50, 36, .006), at(s*62, 18, .014), at(s*66, -4, .016), at(s*63, -24, .013), at(s*58, -38, .017), at(s*62, -46, .012)], .0065, 4, 1., .34, g=g)
def hair_knot(P):
    """Drawn up into a knot behind the crown."""
    g = random.Random(14); K = at(180, 50, .016); swept(P, g, K); k = (K-HEAD).normalized(); c = K + k*.026; x = k.cross(Vector((1,0,0))).normalized(); y = k.cross(x)
    b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=12, radius=.026); b.transform(Matrix.Translation(c)); P.add('hair', b, 'head', .1, solid=True)
    for i in range(9): a0 = i/9*tau; clump(P, [c + (x*cos(a0+u*3.4) + y*sin(a0+u*3.4))*(.034*sin(.25+u*2.45)+.004) + k*(-.028 + .046*u) for u in (0,.14,.28,.42,.56,.68,.80,.90)], .0125, 5, 1.1, .5, .0008, g)
    P.tube('leather', [K + k*.002 + (x*cos(i/20*tau) + y*sin(i/20*tau))*.0245 for i in range(21)], .0042, 8, 'head')
def hair_braid(P):
    """One heavy plait, laid over the shoulder."""
    g = random.Random(17); K = at(128, -25, .010); swept(P, g, K, 34, layers=4, step=26); C = [K, Vector((.090,-.012,1.560)), Vector((.099,.034,1.520)), Vector((.103,.082,1.470))] + [lane(x, z, 1, .053) for x, z in ((.104,1.415),(.100,1.355),(.095,1.295),(.091,1.235),(.088,1.180))]; D_ = []
    for a, b, c, d in zip([C[0]]+C[:-2], C[:-1], C[1:], C[2:]+[C[-1]]): D_ += [.5*((2*b)+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for u in (0,.125,.25,.375,.5,.625,.75,.875)]
    D_.append(C[-1]); n = len(D_)
    for s in range(3):
        pts = []
        for i, p in enumerate(D_): u = i/(n-1); d = (D_[min(i+1,n-1)]-D_[max(i-1,0)]).normalized(); h = _st.find_nearest(p); o = (p-h[0]).normalized() if p.z < 1.54 else (p-HEAD).normalized(); o = (o-d*o.dot(d)).normalized(); x = d.cross(o); t = i*.62 + s*tau/3; w = smooth(0,.08,u)*(1-.35*u); pts.append(p + x*sin(t)*.0165*w + o*sin(2*t)*.0085*w)
        for q in range(4): e = q/3*2-1; N = [pts[i] + (pts[min(i+1,n-1)]-pts[max(i-1,0)]).normalized().cross(Vector((.3,.7,.2))).normalized()*e*.0062 for i in range(n)]; P.tube('hairlight' if q == 2 else 'hair', N, .0062, 5, trail, .0040); P.l[-1][3] = .1
    e = C[-1]; P.tube('leather', [e + Vector((cos(i/16*tau)*.0135, sin(i/16*tau)*.0105, .006)) for i in range(17)], .0036, 6, trail); [clump(P, [e, e + Vector((.004*s,.002,-.022)), e + Vector((.007*s,.002,-.046)), e + Vector((.002*s,0,-.070))], .0105, 5, 1.1, .5, g=g) for s in (-1, 0, 1)]
    for q in P.l[-9:]: q[2] = trail
def hair_locks(P):
    """Long twisted cords of hair, some caught up behind."""
    g = random.Random(31); scalp(P, full=.010)
    for layer, (n, end) in enumerate(((22,1.395), (19,1.415), (15,1.445))):
        for i in range(n):
            a = -180 + 360*(i+.5*(layer%2)+.3*g.random())/n
            if abs(a) < 47: continue
            s = 1 if a > 0 else -1; c = rad(a); q = at(s*max(abs(a), 66), 4, .009+.010*layer); e = end + .035*g.random() + .085*(1-smooth(100,140,abs(a))); L = q.z-e; ph = g.random()*6; o = Vector((sin(c), cos(c), 0)); p = [at(a*.5, 80, .006), at(a*.75, 62, .015+.007*layer), at(s*(12+abs(a)*.86), 32, .013+.009*layer), q] + [(lambda v: Vector((v.x*(1-.22*smooth(.3,1,u)*smooth(100,140,abs(a))), min(v.y, lane(v.x, v.z, -1, .040+.010*layer).y) if abs(a) > 128 and v.z < 1.52 else v.y, v.z)))(q + Vector((0,0,-L*u)) + o*(.004*sin(ph+u*4) + .006*layer) + Vector((cos(c),-sin(c),0))*.006*sin(ph*2+u*5)) for u in (.2,.4,.6,.8,1.)]
            Q = []; 
            for A, B, C, E in zip([p[0]]+p[:-2], p[:-1], p[1:], p[2:]+[p[-1]]): Q += [.5*((2*B)+(C-A)*u+(2*A-5*B+4*C-E)*u*u+(3*B-A-3*C+E)*u**3) for u in (0,.25,.5,.75)]
            Q.append(p[-1]); bm = bmesh.new(); R = []; N = len(Q)
            for k, v in enumerate(Q): u = k/(N-1); d = (Q[min(k+1,N-1)]-Q[max(k-1,0)]).normalized(); x = d.cross(Vector((.3,.5,1)) if abs(d.z) < .8 else Vector((1,.3,0))).normalized(); y = d.cross(x); w = (.0072+.0010*sin(k*2.1+ph))*(1-.55*smooth(.86,1,u)); R.append([bm.verts.new(v + (x*cos(z/7*tau+k*.5) + y*sin(z/7*tau+k*.5))*w*(1+.16*(z%2))) for z in range(7)])
            for A, B in zip(R, R[1:]): [bm.faces.new((A[k], A[(k+1)%7], B[(k+1)%7], B[k])) for k in range(7)]
            bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); P.add('hairlight' if g.random() < .2 else 'hair', bm, trail, .1, solid=True)
            if g.random() < .14: v = Q[int(N*.80)]; P.tube('gild', [v + Vector((cos(k/10*tau)*.0095, sin(k/10*tau)*.0095, 0)) for k in range(11)], .0024, 6, trail)
    for i in range(9): a = 180 + (i-4)*11; P.tube('hair', [at(a*.0, 80, .010), at(a, 80, .016), at(a, 62, .017), at(a, 40, .016), at(a, 18, .016)], .0074, 7, 'head')
    for i in range(9): a = -44 + 88*i/8; P.tube('hair', [at(a, line(a)+1, .002), at(a*.9, 58, .013), at(a*.7, 76, .017), at(180-a*.6, 80, .016), at(180-a*.5, 60, .022)], .0070, 7, 'head')
def hair_coils(P):
    """A round crown of small tight coils."""
    g = random.Random(12); size = lambda a, b: .030 + .020*smooth(0, 60, b); P.dome('hair', (-180,180), (41,89), lambda a, b: .004 + .72*size(a,b)*smooth(-2, 22, b-line(a)), .010, (52,18), soft=9, edge=lambda a, b, x, y: (a, b + (1-y)*(line(a)-41)))
    for a, b in roots(330, 1, seed=6): r = size(a, b)*(.62+.38*smooth(0,16,b-line(a))); q = at(a+g.uniform(-4,4), b+g.uniform(-3,3), r + .008 + .006*g.random()); curl(P, [at(a, b, r*.45), q], .0062, .0040, 1.9, g, 4, 7, .7)
def hair_tonsure(P):
    """A ring of short hair round a bare crown."""
    g = random.Random(4); top = 50; ring = lambda a: line(a) + 1
    P.dome('hair', (-180,180), (0,1), lambda a, b: .004, .005, (60,8), soft=9, edge=lambda a, b, x, y: (a, ring(a) + (top + 3*sin(a*.09) - ring(a))*y))
    for a, b in roots(220, 1, seed=8):
        if b > top-1 or 55 < abs(a) < 132 and b < line(a)+9: continue
        p, d = swirl(a, b); l = (.040 + .010*g.random())*(.55+.45*smooth(-24, 6, b)); d = (d + p.cross(d)*g.uniform(-.3,.3)).normalized(); clump(P, [at(a, b, .002), lie(p, d, l*.3, .008), lie(p, d, l*.68, .008), lie(p, d, l, .002)], .0118, 5, 1.4, .5, .0009, g)

# ---------------------------------------------------------------- beards
def growth(n, f, seed=8, low=-72):
    """Places on the jaw where hair grows: (point, normal, how near the chin, how near the lip, angle). f says how likely one is."""
    g = random.Random(seed); out = []
    for _ in range(n):
        a = g.uniform(-86,86); b = g.uniform(low,-4); q = at_skin(a, b)
        if q is None or jaw(q[0]) < .5: continue
        chin = math.exp(-(a/26)**2)*smooth(-40,-52,b); lip = math.exp(-((q[0].z-1.5905)/.0050)**2)*(abs(q[0].x) < .032)
        if g.random() < f(a, b, chin, lip): out.append((q[0], q[1], chin, lip, a))
    return out, g
def whisker(P, g, p, n, chin, lip, l, out, r, kids=3, gather=0., wave=0.):
    """A tuft that leaves the skin, hangs, and is drawn toward the middle."""
    s = 1 if p.x > 0 else -1
    if lip > .4: d = Vector((s*.9, .10, -.55)); l = min(l, .020); e = p + d*l; clump(P, [p - n*.001, p + n*.004 + d*l*.35, p + n*.005 + d*l*.7, e + n*.002], r*.8, kids, 1.1, .5, .0004, g); return
    pts = [p - n*.002]
    for u in (.25,.5,.75,1.): v = p + n*out*sin(min(1,u*1.3)*pi*.6) + Vector((0, out*.5*u, -l*u)); v.x *= 1-gather*u*u; v += Vector((sin(p.x*160+u*7), cos(p.x*130+u*6)*.6, 0))*wave*u; pts.append(free(v, .030 + out, 1.50))
    clump(P, pts, r, kids, 1.1, .5, .0007, g)
def beard_short(P): beard(P)
def beard_full(P):
    """Thick, trimmed round."""
    pts, g = growth(5200, lambda a, b, c, l: .12 + .16*c + .55*l)
    for p, n, c, l, a in pts: whisker(P, g, p, n, c, l, .028 + .026*c + .008*g.random(), .010 + .006*c, .0068, 4, .10)
def beard_long(P):
    """An elder's, down to the breast."""
    pts, g = growth(5200, lambda a, b, c, l: .12 + .20*c + .55*l)
    for p, n, c, l, a in pts: k = math.exp(-(a/46)**2); whisker(P, g, p, n, c, l, .026 + .125*k*(.72+.28*g.random()), .011 + .008*k, .0074, 4, .42*k, .0045*k)
    for q in P.l: q[2] = lambda c: ('head', 'torso', .75*smooth(1.500, 1.40, c.z))
def beard_moustache(P):
    """Only the lip, combed out to the sides."""
    g = random.Random(3)
    for s in (-1, 1):
        for i in range(9): u = (i+.3)/9; p, n = at_skin(s*(.8+13*u), -34.2 - 1.3*(i%3)); e = Vector((s*(.024+.020*u), p.y-.003-.011*u, 1.5790 - .007*u + .002*(i%2))); clump(P, [p - n*.001, p.lerp(e,.35) + n*.0060, p.lerp(e,.72) + n*.0055 + Vector((0,0,-.0015)), e + n*.002 + Vector((s*.003,0,.004*u))], .0058, 4, 1.1, .5, .0004, g)
def beard_goatee(P):
    """Lip and chin, drawn to a point."""
    beard_moustache(P); pts, g = growth(5200, lambda a, b, c, l: (.55*c*(l < .3))*(abs(a) < 27))
    for p, n, c, l, a in pts: whisker(P, g, p, n, c, 0, .018 + .034*c*(.8+.2*g.random()), .008 + .005*c, .0075, 4, .45, .0015)

# ---------------------------------------------------------------- raiment
def brooch(P, x, m='gild'):
    c, n = _st.find_nearest(Vector((x,.10,1.445)))[:2]; P.lathe(m, [(.006,0),(.016,.002),(.017,.007),(.010,.011),(.002,.012)], c + n*.030, (-90+math.degrees(math.asin(n.z)),0,-math.degrees(math.atan2(n.x, n.y))), 20, 'torso')
def cord(P, m='leather'):
    """The girdle's two ends, knotted at the hip."""
    for x, l in ((.048,.30), (.070,.36)): P.tube(m, [(.052,.142,1.10), (x,.158,1.06), (x+.004,.170+.10*l,1.10-l*.5), (x+.002,.176+.20*l,1.10-l)], .0050, 7, 'body'); P.lathe(m, [(.005,0),(.011,-.006),(.012,-.030),(.007,-.034)], (x+.002,.176+.20*l,1.10-l), (0,0,0), 10, 'body')
    P.lathe(m, [(.004,-.010),(.012,-.006),(.012,.006),(.004,.010)], (.052,.146,1.10), (-90,0,0), 12, 'body')
def over(P): return BVHTree.FromBMesh(_join([q[1] for q in P.l]))
def _join(L):
    out = bmesh.new()
    for b in L: me = bpy.data.meshes.new('t'); b.to_mesh(me); out.from_mesh(me); bpy.data.meshes.remove(me)
    return out
def band(P, m, path, w, off, n=5, thick=.0045, R=20, joint=None, side=None, wave=0.):
    """A strip of cloth: path gives (middle, across) for u from 0 to 1, laid `off` over everything made so far."""
    T = over(P); bm = bmesh.new(); G = []; K = len(path); L = [0.]
    for a, b in zip(path, path[1:]): L.append(L[-1] + (b[0]-a[0]).length)
    keep = []
    for i, (c, x, o) in enumerate(path):
        G.append([]); W = w(i/(K-1)) if callable(w) else w
        for j in range(n+1):
            t = j/n*2-1; p = c + x*t*W; h = T.ray_cast(p + o*.30, -o, .60); v = (h[0] if h[0] and (h[0]-p).length < .12 else p) + o*(off + wave*sin(t*5+i*.35)); G[-1].append(v)
    for _ in range(7): G = [[(G[max(i-1,0)][j] + G[i][j]*2 + G[min(i+1,K-1)][j])/4 for j in range(n+1)] for i in range(K)]
    V = [[bm.verts.new(v) for v in r] for r in G]
    for a, b in zip(V, V[1:]): [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for j in range(n)]
    bm.normal_update(); o = path[K//2][2]; sum(f.normal.dot(o) for f in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, thick)
    if side: P.side[len(P.l)] = side
    kd = KDTree(K*(n+1)); [kd.insert(G[i][j], i*(n+1)+j) for i in range(K) for j in range(n+1)]; kd.balance(); full = L[-1]; W0 = w(.7) if callable(w) else w
    P.trim[len(P.l)] = lambda c: (lambda i, j: (j/n*.45, full - L[i], R*W0*2/.35))(*divmod(kd.find(c)[1], n+1)); P.add(m, bm, joint, .1)
NECK = (1.462, 1.524)   # higher at the nape than under the scholar's wrap, which hides it
def robe_scholar(P): scholar(P)
def robe_plain(P):
    """Nothing but linen and a cord."""
    robe(P, 'cloth', NECK); brooch(P, .115); brooch(P, -.115); cord(P)
def robe_sash(P):
    """A length of wool from the left shoulder to the right hip."""
    robe(P, 'cloth', NECK); k = len(P.l); N = Vector((.72,0,.69))
    P.plate('wool', lambda c: 1.0 < c.z < 1.56 and abs(c.x) < .20, [((.085,0,1.262), N), ((-.075,0,1.262), -N), ((-.166,0,1.45), (-1,0,.25))], lambda p: .033+.0070*sin((p.x*.72+p.z*.69)*125+3*p.x), .007, .002, 12, 1, only='chest')
    P.plate('wool', lambda c: 1.20 < c.z < 1.56 and c.x < .01 and c.x > -.30, [((-.052,0,1.4),(1,0,.35)), ((0,0,1.512),(0,0,1)), ((0,0,1.345),(.30,0,-1))], lambda p: .030 + .0065*sin(p.z*105 + abs(p.x)*46), .007, .002, 20, 1, only='soft')
    for y, l in ((1, .60), (-1, .52)):   # its ends, before and behind
        X = Vector((1,0,0)); z0 = 1.44; path = [(Vector((-.118 - .006*sin(u*3), 0, z0 - l*u)), X, Vector((0, y, 0))) for u in (i/26 for i in range(27))]; band(P, 'wool', path, lambda u: .036 + .034*u, .012, 10, side='trunk', wave=.006)
    # and the piece that is caught in the girdle on the right
    path = [(Vector((.110 + .012*u, 0, 1.13 - .46*u)), Vector((1,-.25,0)).normalized(), Vector((.35, .94, 0)).normalized()) for u in (i/20 for i in range(21))]; band(P, 'wool', path, lambda u: .030 + .045*u, .012, 10, side='trunk', wave=.007); tuck(P, [i for i in range(k) if P.l[i][0] == 'cloth'], range(k, len(P.l)))
def robe_stole(P):
    """A long stole over the linen, embroidered at both ends."""
    robe(P, 'cloth', NECK); c = Vector((0, -.01, 1.40))
    for s in (-1, 1):
        path = []
        for i in range(14): a = rad(150 - 145*i/13); o = Vector((0, cos(a), sin(a))); path.append((c + Vector((s*(.070+.012*sin(a)), 0, 0)) + o*.12, Vector((1,0,.0)), o))
        for i in range(30): u = (i+1)/30; path.append((Vector((s*(.066 - .010*u), .12, 1.40 - .93*u)), Vector((1,0,0)), Vector((0,1,0))))
        band(P, 'wool', path, lambda u: .034 + .016*u, .017, 6, side='trunk')
    path = [(c + Vector((cos(a)*.085, -.095-.02*sin(a), .055 - .0*a)), Vector((0,.25,1)).normalized(), Vector((cos(a)*.6, -.8, .15)).normalized()) for a in (i/14*pi for i in range(15))]; band(P, 'wool', path, .034, .014, 5, joint='torso')
def robe_coat(P):
    """An open coat without sleeves, to the calf."""
    robe(P, 'cloth', NECK); k = len(P.l); m = 'wool'
    for s in (-1, 1): P.plate(m, lambda c, s=s: c.x*s > .02 and 1.0 < c.z < 1.56 and abs(c.x) < .24 and c.y > -.05, [((s*.062,0,1.3),(-s,0,-.10)), ((0,-.02,0),(0,-1,0)), ((s*.205,0,1.40),(s,0,.1)), ((0,0,1.098),(0,0,-1)), ((0,0,1.505),(0,0,1))], lambda p: .036 + folds(p)*.3, .007, .002, 14, 1, only='chest')
    P.plate(m, lambda c: 1.0 < c.z < 1.57 and abs(c.x) < .24 and c.y < .06, [((0,.03,0),(0,1,0)), ((.205,0,1.40),(1,0,.1)), ((-.205,0,1.40),(-1,0,.1)), ((0,0,1.098),(0,0,-1)), ((0,0,1.515),(0,0,1))], lambda p: .036 + folds(p)*.3, .007, .002, 14, 1, only='chest')
    tier(P, m, 1.125, .36, .034); bm = P.l[-1][1]; open_ = lambda c: abs(math.degrees(math.atan2(c.x, c.y))) < 24 + 5*smooth(1.1,.4,c.z) and c.y > 0; P.keep(bm, lambda c: not open_(c)); tuck(P, [i for i in range(k) if P.l[i][0] == 'cloth'], range(k, len(P.l)))
def robe_shepherd(P):
    """A short tunic, bare arms and knees, a scarf and a bag at the hip."""
    m = 'cloth'; bm = P.keep(P.body('tights'), lambda c: c.z < 1.56 and (c.z > 1.085 if abs(c.x) < .185 else c.z > 1.225)); P.relax(bm, 26); P.fine(bm, 1); P.cut(bm, [((0,.08,1.445),(0,.55,.84)), ((0,0,1.500),(0,0,1))]); P.puff(bm, lambda p: (.022 if abs(p.x) < .185 else .016 + .012*smooth(1.36,1.24,p.z)) + folds(p)*.5 + (.0055*sin(p.x*95+2*sin(p.z*11))*smooth(1.50,1.36,p.z) if abs(p.x) < .17 else 0)); P.clear(bm, .014); P.thicken(bm, .006); P.add(m, bm, wear=.1)
    tier(P, m, 1.115, .555, .004); bm = P.keep(P.body('tights'), lambda c: 1.0 < c.z < 1.50 and abs(c.x) < .19); P.puff(bm, lambda p: .006); P.add(m, bm, wear=0)
    for z, h, o in ((1.110,.011,.037), (1.086,.008,.038)): P.plate('leather', lambda c: abs(c.x) < .19 and .95 < c.z < 1.25, [((0,0,z+h),(0,0,1)), ((0,0,z-h),(0,0,-1))], o, .009, .003, 14, 1)
    bm = P.keep(P.body(), lambda c: c.z < .68); P.cut(bm, [((0,0,.499),(0,0,-1))]); P.add('skin', bm, wear=0); bm = P.keep(P.body(), lambda c: abs(c.x) > .165 and 1.095 < c.z < 1.33); P.side[len(P.l)] = 'arm'; P.add('skin', bm, wear=0)
    n = Vector((.62,0,.78)); P.plate('leather', lambda c: 1.0 < c.z < 1.50 and abs(c.x) < .20, [((-.016,0,1.262), n), ((-.048,0,1.262), -n), ((.15,0,0),(1,0,0)), ((-.150,0,0),(-1,0,0))], .036, .006, .002, 16, 1, only='chest')
    P.box('leather', (.222,-.030,.945), (.066,.165,.150), (0,0,-8), 'body', .016, (.86,.92)); P.box('leather', (.229,-.030,.985), (.070,.172,.080), (0,0,-8), 'body', .012, (.88,.95)); P.box('gild', (.266,-.030,.950), (.006,.020,.018), (0,0,-8), 'body', .002); scarf(P, 'wool')

def follow(P, layers):
    """Joints for what lies on other pieces: the same as the nearest point under it, so that nothing comes through when they bend."""
    K = []
    for k in layers:
        bm = P.l[k][1]; W = skin(bm)
        for v in bm.verts: w = W[v.index]; w[FORE + ARM] = 0; K.append((v.co.copy(), w/w.sum() if w.sum() > .1 else np.eye(16)[1 if v.co.z > 1.1 else 0]))
    kd = KDTree(len(K)); [kd.insert(c, i) for i, (c, _) in enumerate(K)]; kd.balance()
    def f(c): w = sum(K[i][1]/(d+.004) for _, i, d in kd.find_n(c, 3)); a, b = np.argsort(-w)[:2]; return J[int(a)], J[int(b)], float(w[b]/(w[a]+w[b]))
    return f
FIG = [(0,-.02),(.09,-.05),(.22,-.07),(.34,.02),(.44,.15),(.47,.29),(.38,.36),(.25,.33),(.27,.44),(.40,.57),(.46,.72),(.39,.82),(.27,.77),(.16,.62),(.15,.74),(.16,.90),(.09,1.01),(0,1.05)]   # half a fig leaf: five fingers, how far out and how far along
def fig(P, m, T, p, o, down, l, w, off, joint, curl_=.05, turn=0.):
    """A leaf laid on what is under it, with its veins. T: that, o: the way it looks, off: how far its stem stands off, its tips more."""
    bm = bmesh.new(); down = (down - o*down.dot(o)).normalized(); x = down.cross(o).normalized(); down, x = down*cos(turn) + x*sin(turn), x*cos(turn) - down*sin(turn); E = [(a, b) for a, b in FIG] + [(-a, b) for a, b in FIG[-2:0:-1]]
    def pt(a, b, lift):
        q = p + x*a*w + down*b*l; h = T.ray_cast(q + o*.25, -o, .5); return (h[0] if h[0] else q) + o*(off + lift + curl_*l*smooth(.35, 1.1, math.hypot(a*1.5, b)))
    mid = bm.verts.new(pt(0, .36, 0)); R = []
    for k in (.5, 1.): R.append([bm.verts.new(pt(a*k, .36 + (b-.36)*k, 0)) for a, b in E])
    n = len(E); [bm.faces.new((mid, R[0][i], R[0][(i+1) % n])) for i in range(n)]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], b[i], b[(i+1) % n], a[(i+1) % n])) for i in range(n)]
    bm.normal_update(); sum(f.normal.dot(o) for f in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.normal_update(); P.thicken(bm, .0024); P.add(m, bm, joint, .1); v = bmesh.new()
    for a, b in ((0,.96),(.36,.72),(-.36,.72),(.38,.26),(-.38,.26)):   # a vein into every finger
        d = Vector((a, b-.04)).normalized(); c = Vector((-d.y, d.x)); L = []
        for u in (0, .5, 1.): q = Vector((a*u, .04 + (b-.04)*u)); h = .017*(1-u*.75); L.append([v.verts.new(pt(q.x + c.x*h*s, q.y + c.y*h*s, .0014)) for s in (-1, 1)])
        [v.faces.new((e[0], e[1], f[1], f[0])) for e, f in zip(L, L[1:])]
    v.normal_update(); [f.normal_flip() for f in v.faces if f.normal.dot(o) < 0]; v.normal_update(); P.add('laurel2', v, joint, .1)
def robe_leaves(P):
    """Fig leaves sewn together, from the chest to the knee, all the way round: Genesis 3:7. Not among Look.ROBES, a curse puts it on, see Figures.dress."""
    g = random.Random(37); P.soft += ('laurel', 'laurel2', 'stem')
    bm = P.keep(P.body('tights'), lambda c: 1.0 < c.z < 1.46 and abs(c.x) < .19); P.relax(bm, 26); P.fine(bm, 1); P.cut(bm, [((0,0,1.372),(0,0,1)), ((0,0,1.085),(0,0,-1))]); P.puff(bm, .016); P.clear(bm, .012); P.thicken(bm, .006); P.side[len(P.l)] = 'chest'; P.add('stem', bm, wear=.1)
    tier(P, 'stem', 1.115, .560, .002, n=72, Z=22); J_ = follow(P, (0, 1)); P.l[0][2] = P.l[1][2] = J_; T = over(P); O = lambda a: Vector((sin(a), cos(a), 0)); D = Vector((0,0,-1))
    def vine(z, n=96):   # drawn round all of it, and sewn with
        T = over(P); q = []
        for i in range(n): a = i/n*tau; o = O(a); c = Vector((0, .004, z + .007*sin(a*3+z*40) + .003*sin(a*11))); h = T.ray_cast(c + o*.6, -o, .6); q.append((h[0] or c + o*.17) + o*.004)
        for _ in range(2): q = [(q[i-1] + q[i]*2 + q[(i+1) % n])/4 for i in range(n)]
        for w in (0, pi): P.tube('twig', [q[i % n] + O(i/n*tau)*.0036*cos(i*.55+w) + Vector((0,0,.0050*sin(i*.55+w))) for i in range(n+2)], .0042, 6, J_)
    # from the hem up, each row over the stems of the one below
    for r, (z, n, l, off) in enumerate(((.755,12,.205,.010), (.880,12,.205,.013), (1.000,11,.200,.016), (1.110,11,.185,.019), (1.250,9,.185,.006), (1.374,10,.185,.010))):
        for i in range(n):
            a = (i + .5*(r % 2) + .14*(g.random()-.5))/n*tau; o = O(a); c = Vector((0, .004, z + .014*(g.random()-.5))); h = T.ray_cast(c + o*.6, -o, .6); p = h[0] or c + o*.16
            fig(P, 'stem' if (i + r*2) % 3 == 0 else 'laurel', T, p, (o + Vector((0,0,.12))).normalized(), D, l*(.94+.12*g.random()), l*(1.10+.12*g.random()), off + .0040*(i % 2), J_, .10, .30*(g.random()-.5))
    vine(1.098); vine(1.352)
    # one trail of them over the left shoulder, before and behind
    S = P.body('tights'); B = BVHTree.FromBMesh(S); path = []
    for i in range(25): a = rad(16 + 148*i/24); o = Vector((0, cos(a), sin(a))); c = Vector((-.112 + .010*sin(i*.9), -.012, 1.385)); h = B.ray_cast(c + o*.4, -o, .5); path.append(((h[0] or c + o*.1), o))
    P.tube('twig', [p + o*.008 for p, o in path], .0045, 7, 'torso', .0040)
    for i in range(1, 24, 2):
        p, o = path[i]; d = (path[min(i+1, 24)][0] - path[i-1][0]).normalized(); d = -d if i < 12 else d; s = 1 if i % 4 == 1 else -1; fig(P, 'stem' if i % 3 == 0 else 'laurel', B, p, o, (d*.8 + Vector((s*.75, 0, 0))), .082, .092, .007 + .003*(i % 4 == 1), 'torso', .12)
    # what they leave bare. The neck of the head is shaded for a collar, so this lies over it
    bm = P.keep(P.body(), lambda c: (c.z > 1.27 if abs(c.x) < .165 else c.z >= 1.10) and c.z < 1.60 and (c.z < 1.512 or abs(c.x) > .13)); P.puff(bm, lambda p: .0052*smooth(.170, .130, abs(p.x))*smooth(1.35, 1.40, p.z)); P.add('skin', bm, wear=0)
    bm = P.keep(P.body(), lambda c: c.z < .70); P.cut(bm, [((0,0,.499),(0,0,-1))]); P.add('skin', bm, wear=0)

def robe_linen(P):
    """The linen of the dead (John 11:44): a short shirt, and strips wound round arms, legs and breast. Not among Look.ROBES, whoever is called forth wears it, see Figures.wrap."""
    m = 'cloth'; bm = P.keep(P.body('tights'), lambda c: c.z < 1.56 and (c.z > 1.085 if abs(c.x) < .185 else c.z > 1.225)); P.relax(bm, 26); P.fine(bm, 1); P.cut(bm, [((0,.08,NECK[0]),(0,.55,.84)), ((0,0,NECK[1]),(0,0,1))]); P.puff(bm, lambda p: (.022 if abs(p.x) < .185 else .016 + .008*smooth(1.36,1.24,p.z)) + folds(p)*.5 + (.0055*sin(p.x*95+2*sin(p.z*11))*smooth(1.50,1.36,p.z) if abs(p.x) < .17 else 0)); P.clear(bm, .014); P.thicken(bm, .006); P.add(m, bm, wear=.1)
    tier(P, m, 1.115, .500, .002, n=84, Z=18); bm = P.keep(P.body('tights'), lambda c: 1.0 < c.z < 1.50 and abs(c.x) < .19); P.puff(bm, lambda p: .006); P.add(m, bm, wear=0)
    bm = P.keep(P.body(), lambda c: abs(c.x) > .165 and .905 < c.z < 1.33); P.puff(bm, .013); P.side[len(P.l)] = 'arm'; P.add(m, bm, wear=0); bm = P.keep(P.body(), lambda c: .10 < c.z < .70 and abs(c.x) < .200); P.puff(bm, .015); P.add(m, bm, wear=0)   # no skin between the strips
    for s in (-1, 1): wraps(P, 'wool', s, 1.215, .915, 8, .019); wraps(P, 'wool', s, .55, .115, 8, .022, 'leg')
    for i, n in enumerate((Vector((.62,0,.78)), Vector((-.62,0,.78)))):   # two that cross on the breast and on the back
        u = i*2-1; P.plate('wool', lambda c: 1.0 < c.z < 1.535 and -.185 < c.x*u < .190, [((0,0,1.300), n), ((0,0,1.225), -n)], .034 + .006*i, .005, .002, 16, 1, only='soft')   # over the shoulder and round
    for z, h, o in ((1.125,.022,.038), (1.090,.020,.043)): P.plate('wool', lambda c: abs(c.x) < .19 and .95 < c.z < 1.25, [((0,0,z+h),(.10*(z-1.1)/.02,0,1)), ((0,0,z-h),(0,0,-1))], o, .006, .002, 14, 1)
    X = Vector((1,0,0)); Y = Vector((0,1,0)); path = [(Vector((.085 + .010*sin(u*3), 0, 1.09 - .18*u)), X, Y) for u in (i/9 for i in range(10))]; band(P, 'wool', path, .017, .036, 3, side='trunk', wave=.004)   # loose ends: at the hip and at a wrist
    P.tube('wool', [(.262,-.030,.945), (.274,-.044,.915), (.272,-.048,.860), (.279,-.046,.785)], .015, 6, 'foreR', .012, .22)

# ---------------------------------------------------------------- crowns
def crown_linen(P):
    """The strips round a head called forth. They leave eyes, nose and mouth free, and there is no hair under them."""
    f = lambda a: 34 - 58*smooth(52, 100, abs(a)); P.dome('cloth', (-180,180), (0,89), lambda a, b: .007 + .004*smooth(30,70,b), .005, (40,12), soft=9, edge=lambda a, b, x, y: (a, f(a) + (89-f(a))*y))
    def strip(D, w, off, m='wool'):   # round the head along these directions
        bm = bmesh.new(); R = []; n = len(D)
        for i, d in enumerate(D):
            u = (D[(i+1) % n] - D[i-1]).cross(d).normalized(); r = []
            for q in (-1, -.35, .35, 1): e = (d + u*q*w/.105).normalized(); r.append(bm.verts.new(at(math.degrees(math.atan2(e.x, e.y)), math.degrees(math.asin(e.z)), off + .0012*sin(i*1.7 + q*2))))
            R.append(r)
        for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[q], a[q+1], b[q+1], b[q])) for q in range(3)]
        bm.normal_update(); sum(g.normal.dot(g.calc_center_median()-HEAD) for g in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .0035); P.add(m, bm, 'head', .1)
    def d(a, b): return Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b))))
    for i, (front, back, tilt) in enumerate(((36,-22,5), (47,-4,-9), (57,14,8), (33,8,-8), (68,34,6), (30,-34,3))): strip([d(a, (front+back)/2 + (front-back)/2*cos(rad(a)) + tilt*sin(rad(a))) for a in (k/36*360 for k in range(36))], .0165, .016 + .0025*(i % 3), 'wool' if i % 2 == 0 else 'cloth')
    ring = []   # and one over the crown, before the ears and under the chin
    for k in range(40):
        u = k/40*tau; c = cos(u); top = Vector((sin(u), .22 + .10*c, max(c, -.12))).normalized(); q = at(math.degrees(math.atan2(top.x, top.y)), math.degrees(math.asin(top.z)), .021); low = Vector((sin(u)*.092, .046 + .012*c, 1.625 + c*.090)); ring.append(q.lerp(low, smooth(.10, -.25, c)))
    bm = bmesh.new(); R = []
    for k, q in enumerate(ring): d = (ring[(k+1) % 40] - ring[k-1]).normalized(); o = (q - Vector((0, q.y, 1.64))).normalized(); x = d.cross(o).normalized(); R.append([bm.verts.new(q + x*w*.0165) for w in (-1, -.35, .35, 1)])
    for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[w], a[w+1], b[w+1], b[w])) for w in range(3)]
    bm.normal_update(); sum(g.normal.dot(g.calc_center_median()-HEAD) for g in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .0035); P.add('wool', bm, 'head', .1)
    o = [at(172, 0, .024), at(171, -16, .030), at(173, -34, .040), Vector((.022,-.140,1.47))]; clothy(P, 'wool', o, .015, .018)   # a loose end at the nape

BULK = .026   # hair under a crown is about this thick. The shader draws it closer on a bald head
def ring_at(f, n=72): return [(a, f(a)) for a in (i/n*360-180 for i in range(n+1))]
def crown_cord(P):
    """A plain band across the brow, tied behind."""
    for d in (0, 2.6): P.tube('leather', [at(a, 24+d - 14*(1-cos(rad(a)))/2, BULK) for a, _ in ring_at(lambda a: 0)], .0042, 8, 'head')
    for s in (-1, 1): P.tube('leather', [at(180, 11, BULK+.004), at(180+s*6, -4, BULK+.014), at(180+s*8, -20, BULK+.020), at(180+s*10, -34, BULK+.030)], .0036, 7, 'head', .0022)
def leaf_at(P, m, p, d, o, l, w, curl_=.25):
    b = bmesh.new(); x = d.cross(o).normalized(); R = []
    for i in range(6): u = i/5; c = p + d*l*u + o*(curl_*l*sin(u*pi*.6)); h = w*sin(min(1, .10+u*.97)*pi)**.75*(1-.25*u); R.append([b.verts.new(c - x*h + o*h*.35), b.verts.new(c), b.verts.new(c + x*h + o*h*.35)])
    for a, c in zip(R, R[1:]): [b.faces.new((a[k], c[k], c[k+1], a[k+1])) for k in (0, 1)]
    b.normal_update(); P.thicken(b, .0012); P.add(m, b, 'head', .1)
def crown_olive(P):
    """Two branches of olive that meet over the brow."""
    g = random.Random(6)
    for s in (-1, 1):
        q = lambda a, o=0.: at(s*a, 27 - 16*(1-cos(rad(a)))/2, BULK+.002+o); P.tube('twig', [q(176*(1-i/40)+3) for i in range(41)], .0034, 6, 'head', .0018)
        for i in range(34):
            a = 172*(1-i/34)+5; p = q(a, .003); t = (q(max(a-4,0)) - q(a+4)).normalized(); o = (p-HEAD).normalized(); up = o.cross(t)*s; k = 1 if i % 2 else -1; d = (t*.80 + up*k*(.55+.2*g.random()) + o*(.16+.2*g.random())).normalized(); leaf_at(P, 'laurel' if g.random() < .7 else 'laurel2', p, d, (o - d*o.dot(d)).normalized(), .036+.008*g.random(), .0072)
            if i % 7 == 3: b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=10, v_segments=8, radius=.0062); b.transform(Matrix.Translation(p + o*.008 - up*k*.010)); P.add('drupe', b, 'head', .1, solid=True)
def crown_blossom(P):
    """A garland of small flowers."""
    g = random.Random(10); q = lambda a, o=0.: at(a, 28 - 15*(1-cos(rad(a)))/2, BULK+.002+o); P.tube('laurel', [q(a) for a, _ in ring_at(lambda a: 0, 60)], .0048, 6, 'head')
    for i in range(21):
        a = -180 + 360*(i+.5)/21; size = (.0190 if i % 3 == 1 else .0145)*(1+.15*g.random()); p = q(a+g.uniform(-3,3), .008) + Vector((0,0,g.uniform(-.006,.006))); o = (p-HEAD).normalized(); o = (o + Vector((g.uniform(-.3,.3), g.uniform(-.2,.2), g.uniform(-.1,.35)))).normalized(); x = o.cross(Vector((0,0,1))).normalized(); y = o.cross(x); m = ('bloom1','bloom2','bloom3')[i % 3]
        for k in range(5): t = k/5*tau + g.random()*.2; d = (x*cos(t) + y*sin(t) + o*.42).normalized(); leaf_at(P, m, p, d, (o - d*o.dot(d)).normalized(), size, size*.46, .10)
        b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=8, v_segments=6, radius=size*.24); b.transform(Matrix.Translation(p + o*size*.22)); P.add('gild', b, 'head', .1, solid=True)
    for i in range(30): a = -180 + 360*(i+.2)/30; p = q(a, .002); t = (q(a+4)-q(a-4)).normalized(); o = (p-HEAD).normalized(); d = (t*(1 if i%2 else -1)*.6 + o.cross(t)*(.8 if i%3 else -.8) + o*.25).normalized(); leaf_at(P, 'laurel', p, d, (o - d*o.dot(d)).normalized(), .026, .0062)
def crown_circlet(P):
    """A thin gold circlet that rises to a point over the brow."""
    f = lambda a: 22 + 7*math.exp(-(a/13)**2) - 10*(1-cos(rad(a)))/2; P.tube('gild', [at(a, f(a), BULK) for a, _ in ring_at(f, 90)], .0040, 8, 'head', flat=.8); P.tube('gild', [at(a, f(a) - 3.4 - 2.5*math.exp(-(a/9)**2), BULK) for a, _ in ring_at(f, 90)], .0026, 7, 'head')
    p = at(0, 25.5, BULK+.004); o = (p-HEAD).normalized(); b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=8, radius=.0075); b.transform(Matrix.Translation(p)); P.add('pearl', b, 'head', 0, solid=True)
    for s in (-1, 1): [P.tube('gild', [at(s*a, f(a)-1.7+2.2*k, BULK+.001) for k in (-1, 1)], .0024, 6, 'head') for a in (12, 24, 36, 48, 60)]
def crown_pure(P):
    """A crown of pure gold (Psalm 21:3): a broad band set with stones, and lilies round it, the tallest over the brow."""
    f = lambda a: 20 + 3*math.exp(-(a/16)**2) - 11*(1-cos(rad(a)))/2; H = 9.0; out = BULK+.001
    bm = bmesh.new(); R = [[bm.verts.new(at(a, f(a)+H*v, out + .0015*(v == .5))) for v in (0, .5, 1)] for a, _ in ring_at(lambda a: 0, 90)[:-1]]
    for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for j in (0, 1)]
    bm.normal_update(); sum(g.normal.dot(g.calc_center_median()-HEAD) for g in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .0030); P.add('gild', bm, 'head', 0)
    for v in (0, H): P.tube('gild', [at(a, f(a)+v, out+.002) for a, _ in ring_at(lambda a: 0, 60)], .0034, 6, 'head')
    def stone(m, p, r): b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=2 if r > .006 else 1, radius=r); b.transform(Matrix.Translation(p)); P.add(m, b, 'head', 0, solid=True)
    for k in range(8):
        a = k*45; a -= 360*(a > 180); top = at(a, f(a)+H-1, out+.003); o = top-HEAD; o.z = 0; o.normalize(); up = (Vector((0,0,1)) + o*.20).normalized(); x = up.cross(o).normalized(); l = .082 if k == 0 else .064 if k % 2 == 0 else .048
        leaf_at(P, 'gild', top, up, o, l, l*.19, .12)
        for s in (-1, 1): leaf_at(P, 'gild', top, (up*.80 + x*s*.60).normalized(), (o - x*s*.2).normalized(), l*.70, l*.13, .42)
        stone('gild', top + up*.008 + o*.004, .0058); k % 2 == 0 and stone('pearl', top + up*(l+.004) + o*l*.06, .0052)
        stone('sea' if k % 2 else 'scarlet', at(a, f(a)+H*.5, out+.0055), .0092 if k == 0 else .0070)
        for d in (-13, 13): stone('pearl', at(a+22.5+d*.55, f(a+22.5)+H*.5, out+.004), .0036)
        leaf_at(P, 'gild', at(a+22.5, f(a+22.5)+H-1, out+.003), up if k % 2 else Vector((0,0,1)), (at(a+22.5, 20, 0)-HEAD).normalized(), .020, .0065, .15)
def crown_wrap(P):
    """A length of cloth wound round the head."""
    P.dome('band', (-180,180), (41,89), lambda a, b: .040 + .010*smooth(30,70,b), .008, (44,14), soft=10, edge=lambda a, b, x, y: (a, b + (1-y)*(-14 - 24*smooth(40,150,abs(a)))))
    for i in range(7):
        s = 1 if i % 2 else -1; tilt = 7 + 2.2*i; pts = [at(a, 25 + i*5.4 - 12*(1-cos(rad(a)))/2 + s*tilt*sin(rad(a)), .037 + .0035*i + .004*sin(rad(a*2+i*40))) for a, _ in ring_at(lambda a: 0, 60)]; bm = bmesh.new(); R = []; n = 12
        for k, p in enumerate(pts[:-1]):
            o = (p-HEAD).normalized(); t = (pts[k+1]-pts[k-1 if k else -2]).normalized(); u = t.cross(o).normalized(); R.append([bm.verts.new(p + (o*cos(q/n*tau)*.0105 + u*sin(q/n*tau)*.0205)*(1+.13*sin(q/n*tau*3+k*.35)+.12*noise.noise(Vector((k*.3, q*.6, i*4))))) for q in range(n)])
        for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[q], a[(q+1)%n], b[(q+1)%n], b[q])) for q in range(n)]
        P.add('band', bm, 'head', .1, solid=True)
    o = Vector((0,-1,0))
    for s in (-1, 1): G = [at(180+s*9, 6, .046), at(180+s*10, -12, .052), at(180+s*11, -30, .066), Vector((-s*.036,-.150,1.50)), Vector((-s*.044,-.170,1.42)), Vector((-s*.050,-.175,1.35+.02*s))]; clothy(P, 'band', G, .020, .036)
def clothy(P, m, G, w0, w1):
    """A loose end of cloth."""
    G = [free(g, .075) for g in G]; Q = []
    for A, B, C, E in zip([G[0]]+G[:-2], G[:-1], G[1:], G[2:]+[G[-1]]): Q += [.5*((2*B)+(C-A)*u+(2*A-5*B+4*C-E)*u*u+(3*B-A-3*C+E)*u**3) for u in (0,.25,.5,.75)]
    Q.append(G[-1]); bm = bmesh.new(); N = len(Q); V = [[bm.verts.new(p + Vector((1,0,0))*t*(w0+(w1-w0)*i/(N-1)) + Vector((0,-1,0))*.006*sin(t*5+i*.3)) for t in (-1,-.6,-.2,.2,.6,1)] for i, p in enumerate(Q)]
    for a, b in zip(V, V[1:]): [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for j in range(5)]
    bm.normal_update(); sum(f.normal.y for f in bm.faces) > 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .004); P.add(m, bm, trail, .1)
def crown_hood(P):
    """A loose hood, up over the hair and down onto the shoulders."""
    bm = bmesh.new(); R = []; X, Y = 44, 30
    for j in range(Y+1):
        v = j/Y; R.append([]); e = min(v/.50, 1)*pi/2; k = smooth(.50, .74, v); q = smooth(.74, 1, v)   # crown, neck, shoulders
        for i in range(X+1):
            u = i/X*2-1; a = u*rad(124 - 12*k + 22*q); rx = .121*sin(e) - .014*k + .076*q; ry = .140*sin(e) - .022*k + .040*q; z = 1.668 + .148*cos(e) - .150*smooth(.44,.76,v) - .068*q; fold = (.0035 + .0050*k)*sin(a*9 + 2*sin(v*9))*smooth(.15,.5,v) + .005*noise.noise(Vector((a*2, v*4, 3)))
            c = Vector((sin(a)*(rx+fold), -cos(a)*(ry+fold) + .012 + .018*abs(u)**4*(1-k) , z + .012*abs(u)**3*(1-k) - .030*q*cos(a)))
            if v > .72:
                h = _st.ray_cast(Vector((max(abs(c.x), .085), min(max(c.y,-.055),.050), 1.56)), Vector((0,0,-1)), .4); w = sin(a)**2; c.z += q*(((h[0].z if h[0] else 1.46) + .046)*w + (1.415 if cos(a) > 0 else 1.45)*(1-w) - c.z)
                h = _st.find_nearest(c); c += h[1]*max(.040 - (c-h[0]).dot(h[1]), 0)
            R[-1].append(bm.verts.new(c))
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], b[i], b[i+1], a[i+1])) for i in range(X)]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.001); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); P.thicken(bm, .006); P.add('band', bm, 'head', .2)
    P.l[-1][2] = trail

# ---------------------------------------------------------------- light
C0 = Vector((0, -.105, 1.710))
def circle(P, r, w, n=96, m='halo'): P.tube(m, [C0 + Vector((sin(k/n*tau)*r, 0, cos(k/n*tau)*r)) for k in range(n+1)], w, 6, 'head')
def ray(P, a, r0, l, w):
    d = Vector((sin(a), 0, cos(a))); x = Vector((cos(a), 0, -sin(a))); b = bmesh.new(); b.faces.new([b.verts.new(C0 + d*r + x*o) for r, o in ((r0,-w), (r0,w), (r0+l*.35,w*1.25), (r0+l,0), (r0+l*.35,-w*1.25))]); b.normal_update(); P.thicken(b, .002); P.add('halo', b, 'head', 0)
def light_cross(P): halo(P)
def light_ring(P): circle(P, .200, .0062)
def light_twin(P):
    circle(P, .176, .0042); circle(P, .222, .0042)
    for k in range(36): a = k/36*tau; b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=6, v_segments=5, radius=.0046 if k % 3 == 0 else .0026); b.transform(Matrix.Translation(C0 + Vector((sin(a), 0, cos(a)))*.199)); P.add('halo', b, 'head', 0, solid=True)
def light_sun(P):
    circle(P, .172, .0040)
    for k in range(48): ray(P, k/48*tau, .186, (.105 if k % 4 == 0 else .066 if k % 2 == 0 else .036), (.0052 if k % 4 == 0 else .0034 if k % 2 == 0 else .0022))
def light_stars(P):
    """Twelve stars (Revelation 12:1)."""
    circle(P, .212, .0016)
    for k in range(12):
        t = (k+.5)/12*tau; c = C0 + Vector((sin(t), 0, cos(t)))*.212; b = bmesh.new(); r = .024; q = [b.verts.new(c + Vector((sin(i/8*tau+t), 0, cos(i/8*tau+t)))*(r*(1 if i % 4 == 0 else .72) if i % 2 == 0 else r*.24)) for i in range(8)]; m = b.verts.new(c + Vector((0,.003,0))); m2 = b.verts.new(c - Vector((0,.003,0)))
        for i in range(8): b.faces.new((q[i], q[(i+1)%8], m)); b.faces.new((q[(i+1)%8], q[i], m2))
        P.add('halo', b, 'head', 0, solid=True)
def cloak(P): P.cloth('cape')

NAMES = [n for n in list(globals()) if n.split('_')[0] in ('hair','beard','robe','crown','light') and '_' in n or n == 'cloak']
def make(n):
    P = Person(n); kind = n.split('_')[0]
    if kind in ('beard',): face(Person('x'))
    globals()[n](P); kind in ('hair','beard','crown') and grow(P); k = len(P.l); return P, k, kind
def one(n):
    P, k, kind = make(n)
    if kind == 'robe': bm = P.keep(P.body(), lambda c: c.z > 1.40 and abs(c.x) < .13 or abs(c.x) > .17 and c.z < 1.10); P.add('skin', bm, 'head', 0)   # so the neck and the hands throw their shade
    P.save('wear', k)
if __name__ == '__main__':
    todo = sys.argv[1:] or NAMES
    if len(todo) == 1: one(todo[0])
    else:   # four side by side, each in a Blender of its own
        import subprocess; from concurrent.futures import ThreadPoolExecutor
        with ThreadPoolExecutor(4) as ex: bad = [n for n, r in zip(todo, ex.map(lambda n: subprocess.run([sys.executable, __file__, n]).returncode, todo)) if r]
        bad and sys.exit('FAILED ' + ' '.join(bad))
