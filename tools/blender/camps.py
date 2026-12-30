"""What stands on ground that enemies hold, and the five things they leave: python3 tools/blender/camps.py [name ...]
Goat hair, dark stone and hooked iron, as the houses' swords are hooked. Their sign is an eye that is shut. Cloth in the slot `house` takes
the colour of whoever holds the place. NAME_far is the same thing for the distance, with a fifth of the corners."""
import sys, os, math, random, json, struct
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
import bmesh
from eden import put, side, ring_, beam, spline, limb, tidy
from mathutils import Vector, Matrix, noise
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models/camps'); sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
FAR = False   # building the version for the distance
def model(far=False):
    def reg(f): REG[f.__name__] = (f, False); far and REG.__setitem__(f.__name__+'_far', (f, True)); return f
    return reg
def lod(near, far): return far if FAR else near
def mix(a, b, t): return a+(b-a)*t
def ease(a, b, x): t = min(max((x-a)/(b-a), 0), 1); return t*t*(3-2*t)
def V(*q): return Vector(q)

def normal(f, u, v, e=1e-3):
    a, b = f(min(u+e, 1), v)-f(max(u-e, 0), v), f(u, min(v+e, 1))-f(u, max(v-e, 0)); n = a.cross(b); return n.normalized() if n.length > 1e-12 else V(0,0,1)
def drape(M, f, us, vs, outer, inner, out, thick=.03, hem=None):
    """Hung cloth with an outside and a lining. us, vs: borders of its panels, outer(i, j): what a panel is made of. out: a way that is outside at the middle."""
    sg = 1 if normal(f, .5, .5).dot(Vector(out)) > 0 else -1; nu, nv = len(us)-1, len(vs)-1; P = [[f(u, v) for v in vs] for u in us]; Q = [[P[i][j]-normal(f, min(max(u, .004), .996), min(max(v, .004), .996))*sg*thick for j, v in enumerate(vs)] for i, u in enumerate(us)]; by = {}
    def face(m, *q): by.setdefault(m, []).append(q if sg > 0 else q[::-1])
    for i in range(nu):
        for j in range(nv): face(outer(i, j) if callable(outer) else outer, P[i][j], P[i+1][j], P[i+1][j+1], P[i][j+1]); face(inner, Q[i][j+1], Q[i+1][j+1], Q[i+1][j], Q[i][j])
    h = hem or (outer if not callable(outer) else inner)
    for i in range(nu): face(h, P[i+1][0], P[i][0], Q[i][0], Q[i+1][0]); face(h, P[i][nv], P[i+1][nv], Q[i+1][nv], Q[i][nv])
    for j in range(nv): face(h, P[0][j], P[0][j+1], Q[0][j+1], Q[0][j]); face(h, P[nu][j+1], P[nu][j], Q[nu][j], Q[nu][j+1])
    for m, F in by.items():
        bm = bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in q]) for q in F]; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5); put(M, m, bm)
def line(M, m, S, P, h=.012):
    """A mark on a surface: S(a, b) -> point and normal there, P: [(a, b, half its width)]. A low ridge, so the brush finds it."""
    bm = bmesh.new(); R = []; n = len(P)
    for i, (a, b, w) in enumerate(P):
        (a0, b0, _), (a1, b1, _) = P[max(i-1, 0)], P[min(i+1, n-1)]; d = Vector((a1-a0, b1-b0)).normalized(); x = (-d.y*w, d.x*w); (l, nl), (c, nc), (r, nr) = S(a+x[0], b+x[1]), S(a, b), S(a-x[0], b-x[1]); R.append([bm.verts.new(q) for q in (l+nl*.002, c+nc*h, r+nr*.002)])
    for p, q in zip(R, R[1:]): [bm.faces.new((p[k], q[k], q[k+1], p[k+1])) for k in (0, 1)]
    bm.normal_update(); bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.dot(S(P[0][0], P[0][1])[1]) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    put(M, m, bm)
def shut(M, m, S, r, w, h=.012, n=9, lashes=5):
    """The sign of the houses: an eye that is shut, r from its middle to a corner."""
    arc = lambda t: (r*t, r*(.16-.44*(1-t*t))); line(M, m, S, [(*arc(-1+2*i/n), w*(.35+.65*(1-abs(-1+2*i/n)**3))) for i in range(n+1)], h)
    for k in range(lashes):
        t = -.72+1.44*k/(lashes-1); a, b = arc(t); d = Vector((t*1.15, -1)).normalized(); l = r*(.46-.12*abs(t)); q = w*.75; line(M, m, S, [(a+d.x*r*.10, b+d.y*r*.10, q), (a+d.x*(r*.10+l*.55), b+d.y*(r*.10+l*.55), q*.72), (a+d.x*(r*.10+l), b+d.y*(r*.10+l), .001)], h)
def hew(M, m, S, seed=0, rough=.05, cham=.28, flat=False):
    """A hewn stone from sections [(middle, half its width as an arrow, half its depth as an arrow)], corners knocked off."""
    bm = bmesh.new(); R = []
    for i, (c, a, b) in enumerate(S):
        c, a, b = Vector(c), Vector(a), Vector(b); k = min(cham, .45*a.length, .45*b.length); ka, kb = 1-k/max(a.length, .01), 1-k/max(b.length, .01); ring = []
        for x, y in ((1,-kb),(1,kb),(ka,1),(-ka,1),(-1,kb),(-1,-kb),(-ka,-1),(ka,-1)): p = c+a*x+b*y; q = p*.55+V(seed*7.3, seed*3.1, 0); ring.append(bm.verts.new(p+(a*x+b*y).normalized()*rough*noise.noise(q)*2+V(0,0,rough*noise.noise(q+V(9,9,9))*(0 < i < len(S)-1))))
        R.append(ring)
    for p, q in zip(R, R[1:]): [bm.faces.new((p[k], p[(k+1)%8], q[(k+1)%8], q[k])) for k in range(8)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, not flat)
def cobble(M, m, c, r, seed, sq=(1,1,.7), sub=2):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); c = Vector(c)
    for v in bm.verts: q = v.co.copy(); q = V(*[math.copysign(abs(k)**.8, k) for k in q])*(1+.34*noise.noise(q*1.2+V(seed*5.7, seed*1.3, 2))); v.co = c+V(q.x*r*sq[0], q.y*r*sq[1], q.z*r*sq[2])
    put(M, m, bm)
def pole(M, m, a, b, r0, r1, seg=7, bow=.02, n=4, seed=0):
    """A stick somebody cut: not quite straight."""
    a, b = Vector(a), Vector(b); l = (b-a).length; x = side((b-a).normalized()); y = (b-a).normalized().cross(x); P = [a.lerp(b, i/n)+(x*sin(i/n*pi+seed)+y*cos(i/n*4+seed*2))*bow*l*sin(i/n*pi) for i in range(n+1)]; limb(M, m, P, r0, r1, seg, .06, seed); return P
def rope(M, a, b, sag=.05, r=.016, m='wool', n=5):
    a, b = Vector(a), Vector(b); M.tube(m, [a.lerp(b, i/n)-V(0,0,sag*4*(i/n)*(1-i/n)) for i in range(n+1)], r, lod(5, 3))
def peg(M, p, to):
    p = Vector(p); d = (p-Vector(to)); d.z = 0; d = d.normalized(); M.tube('leather', [p-d*-.05-V(0,0,.20), p+d*.10+V(0,0,.20)], .035, 5, .028)
def wound(M, m, c, r, h, k=3, seg=9, axis=None):
    """Cord round a pole."""
    d = Vector(axis or (0,0,1)).normalized()
    for i in range(k): ring_(M, m, Vector(c)+d*h*((i+.5)/k-.5), d, r, h/k*.52, seg, 5)
HOOK = [(-.045,0),(-.056,.24),(-.052,.44),(-.082,.57),(-.15,.655),(-.25,.685),(-.385,.615),(-.335,.775),(-.205,.90),(-.045,.95),(.072,.875),(.112,.70),(.086,.42),(.045,0)]   # up one side, round the tip and down the other
def hooked(M, m, at, k=1., flip=1, thick=.028, ang=0., yaw=0.):
    """The head of a pole: the hooked end of the houses' swords. flip: which way it hooks."""
    P = HOOK if not FAR else [HOOK[i] for i in (0,3,6,7,10,13)]; P = [V(x*k*flip, 0, z*k) for x, z in P]; Q = Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(ang, 4, 'Y'); n = len(P); bm = bmesh.new(); rim = [bm.verts.new(Q @ p) for p in P]
    for s in (-1, 1):   # ground to an edge all round
        top = [bm.verts.new(Q @ (p.lerp(P[n-1-i], .36)+V(0,s*thick*k*.5,0))) for i, p in enumerate(P)]
        for i in range(n): j = (i+1) % n; bm.faces.new((rim[i], rim[j], top[j], top[i])[::s])
        for i in range(n//2-1): bm.faces.new((top[i], top[i+1], top[n-2-i], top[n-1-i])[::s])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)

# ---------------------------------------------------------------- the camp
def standard(u, v):
    """The cloth of the banner, u from the pole out, v from its top down: it hangs a little already, and case 25 of clockwork() lets it hang more."""
    l = 2.45+.95*abs(2*v-1)**1.5-(.10*sin(v*23)*u); x = .08+u*l; h = 1.62*(1-.22*u*(1-u)*2-.10*u)
    return V(x, (.13*sin(u*7.2+v*1.6)+.05*sin(u*13+v*4))*u**.7, 4.62-v*h-.20*u**1.6-.05*sin(v*pi)*(1-u)**2+.035*abs(sin(v*pi*3))*(1-u)**6)
@model(True)
def banner(M):
    M.fine = 9; M.floor = .55; P = [V(0,0,-.6),V(.02,.01,.8),V(-.02,.02,2.2),V(.015,0,3.6),V(0,0,4.86)]; limb(M, 'twig', P if not FAR else P[::2], lod(.085,.11), lod(.058,.08), lod(9,5), .05, 3); hooked(M, 'steel', (0,0,4.80), .92, 1, .05)
    for i in range(lod(8,4)): a = i*2.4+.5; r = .16+.24*((i*7) % 5)/5; cobble(M, 'rock' if i % 3 else 'ash', (cos(a)*r*1.25, sin(a)*r*1.25, .07), .17+.05*(i % 3), i+1, sub=lod(2,1))
    if not FAR:
        for z in (1.3,2.5): wound(M, 'wool', (.0,.01,z), .078, .16)
        for z in (4.60,3.84,3.06): wound(M, 'pit', (0,0,z), .074, .07, 2)
        M.lathe('gild', (0,0,4.74), [(.058,0),(.085,.02),(.085,.07),(.058,.09)], 9)
    M.part('cloth', (0,0,4.62)); n, k = lod((16,8), (6,2)); col = lambda i, j: 'pit' if i/n > .86 or j == 0 and not FAR else 'house'
    drape(M, standard, [i/n for i in range(n+1)], [j/k for j in range(k+1)], col, 'house', (0,1,0), .014)
    if not FAR: drape(M, lambda u, v: standard(u, v)-V(0,.016,0), [.86+.14*i/2 for i in range(3)], [j/k for j in range(k+1)], 'pit', 'pit', (0,-1,0), .002)
    for s in (-1, 1): S = lambda a, b, s=s: (lambda u, v: (standard(u, v)+V(0, .004 if s > 0 else -.018, 0), normal(standard, u, v)*(s if normal(standard, .5, .5).y > 0 else -s)))(min(max(.43+a/2.6, 0), 1), min(max(.47-b/1.5, 0), 1)); shut(M, 'band', S, .62, .058, .010, lod(10,5), lod(5,3))
@model()
def banner_cut(M):
    """After somebody held {use} for three seconds. The stump stands where the pole stood."""
    M.fine = 9; M.floor = .5; limb(M, 'twig', [V(0,0,-.6),V(.01,.0,.2),V(.02,.01,.62)], .085, .078, 9, .05, 3); rng = random.Random(4); g = .062
    for i in range(6): a = i/6*tau; q = V(cos(a), sin(a), 0); h = rng.uniform(.08,.34); M.tube('tawny', [V(.02,.01,.56)+q*.046, V(.02,.01,.62+h*.5)+q*.055, V(.02,.01,.62+h)+q*(.050+.03*h)], .034, 5, .004)
    for i in range(8): a = i*2.4+.5; r = .16+.24*((i*7) % 5)/5; cobble(M, 'rock' if i % 3 else 'ash', (cos(a)*r*1.25, sin(a)*r*1.25, .07), .17+.05*(i % 3), i+1)
    A, B = V(.55,-.42,.34), V(2.95,.62,.085); d = (B-A).normalized(); limb(M, 'twig', [A, A.lerp(B,.3)+V(0,0,-.02), A.lerp(B,.65)+V(0,.02,.0), B], .078, .058, 9, .05, 9); wound(M, 'pit', A.lerp(B,.93), .074, .07, 2, 9, d); [M.tube('tawny', [A+V(0,0,.0)+q*.03, A-d*l+q*.05], .034, 5, .004) for q, l in ((V(0,.7,.7),.26),(V(0,-.7,.3),.16),(V(.2,0,-.8),.20))]
    Q = math.atan2(d.y, d.x); hooked(M, 'steel', B+V(0,0,-.0), .92, 1, .05, pi/2+.03, Q)
    x, y = V(d.x, d.y, 0).normalized(), V(d.y, -d.x, 0).normalized()
    def fallen(u, v):   # it came down over its own pole
        l = 2.30+.8*abs(2*v-1)**1.4; a = 1.85-u*l*.80; b = -.26+1.55*v*(1-.20*u)+.34*sin(u*2.6); p = A+x*a+y*b; r = math.exp(-(b/.16)**2); f = abs(sin(u*8.5+v*3.2+1.2*sin(v*4)))**1.6*.17*(.35+.65*v)*(1-.4*u)+abs(sin(v*9-u*4))**2*.05; return V(p.x, p.y, max(.03, .035+f+r*(max(.02, .30-.13*a)+.05)))
    n, k = 22, 11; drape(M, fallen, [i/n for i in range(n+1)], [j/k for j in range(k+1)], lambda i, j: 'pit' if i/n > .86 or j == 0 else 'house', 'pit', (0,0,1), .014)
    S = lambda a, b: (lambda u, v: (fallen(u, v), normal(fallen, u, v)*(1 if normal(fallen, .5, .5).z > 0 else -1)))(min(max(.43-a/2.6, 0), 1), min(max(.50+b/1.5, 0), 1)); shut(M, 'band', S, .62, .058, .014, 12)
def panels(n, pat): return lambda i, j: pat[min(i, n-1-i) % len(pat)]
@model(True)
def tent_big(M):
    """Black tents of goat hair (Song of Solomon 1:5): low, wide, two poles that push it up like horns."""
    M.fine = 9; M.floor = .42; X = 3.0; PK = ((-1.30,-.20),(1.30,-.20))
    def roof(u, v):
        w = 2*u-1; s = abs(w); x = X*math.copysign(s**.86, w)*(1+.03*sin(v*9)); q = x/X; k = max(0, 1-s**2.24)**.62; K = [(0,-2.02,0),(.18,-1.86,.92),(.52,-.20,2.12),(1,1.95,1.86)]; i = 0 if v < .18 else 1 if v < .52 else 2; (v0,y0,z0),(v1,y1,z1) = K[i], K[i+1]; t = (v-v0)/(v1-v0); y, z = mix(y0,y1,t), mix(z0,z1,t)
        z -= .16*sin(t*pi) if i else 0; y = y*(1-.22*abs(q)**3); front = ease(.6,1,v); z = z*k*(1-.10*front*abs(sin(q*pi*1.5))) + (.10*front*math.exp(-(x/.5)**2)); z += min(1, k*1.25)*sum(.98*math.exp(-math.hypot(x-a, (y-b)*.8)/.40) for a, b in PK); return V(x, y-.10*front*abs(sin(q*pi*1.5)), z-.06*(v < .01))
    n, m = lod((28,14), (10,6)); us = [i/n for i in range(n+1)]; vs = [j/m for j in range(m+1)]; pat = ('dusk','dusk','house','dusk','ash','ash','dusk','house','dusk','dusk','ash','dusk','dusk','house') if not FAR else ('dusk','house','dusk','house','dusk')
    drape(M, roof, us, vs, panels(n, pat), 'pit', (0,0,1), .04, 'house')
    for a, b in PK:   # the poles come through and end in hooks
        s = 1 if a > 0 else -1; top = V(a+s*.20, b, 3.52); pole(M, 'twig', (a-s*.14,b,-.4), top, .075, .05, lod(7,4), .01, lod(4,2), a); hooked(M, 'steel', top-V(0,0,.05), .62, -s, .05, s*.10)
        if not FAR: wound(M, 'wool', (a+s*.125,b,3.02), .078, .16, 3)
    for x, z in ((0,2.02),(-1.72,1.50),(1.72,1.50)): p = roof(.5+.5*math.copysign(abs(x/X)**(1/.86), x), 1); pole(M, 'twig', (x*1.03,p.y+.02,-.35), (x,p.y-.02,p.z+.18), .055, .045, lod(6,4), .012, lod(3,1), x)
    N = lod(15,7)   # a border along the front, cut into broad tongues
    for i in range(N):
        a, b = .06+.88*i/N, .06+.88*(i+1)/N; p, q = roof(a,1), roof(b,1); c = (p+q)/2; h = min(.40, c.z*.6); o = V(0,.03,0); bm = bmesh.new(); f = [bm.verts.new(t) for t in (p+o, q+o, (p*.06+q*.94)+o*1.5-V(0,0,h*.80), c+o*2-V(0,0,h), (p*.94+q*.06)+o*1.5-V(0,0,h*.80))]; bm.faces.new(f); bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.02); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'dusk' if i % 2 else 'house', bm, False)
    for s, x0, x1 in ((-1,-2.40,-.35),(1,2.40,1.70)):   # one side is drawn half across, so it is a tent and no maw
        f = lambda u, v: (lambda t: V(mix(mix(x0,x1,u), mix(x0,x1,u*(.62 if s < 0 else .42)), sin(min(v*1.35,1)*pi/2)), t.y-.10+.07*sin(u*17)*(.3+v), t.z*(1-v)))(roof(.5+.5*math.copysign(abs(mix(x0,x1,u)/X)**(1/.86), x0), 1)); a, b = lod((14,5), (4,2)); drape(M, f, [i/a for i in range(a+1)], [j/b for j in range(b+1)], lambda i, j: 'house' if j == b-1 else 'ash', 'ash', (0,1,0), .02)
    if FAR: return
    M.box('house', (.25,.55,-.02), (2.3,1.9,.06), bevel=.02); M.box('pit', (.25,.55,-.01), (2.0,1.6,.065), bevel=0); M.box('ash', (.25,.55,-.01), (1.5,1.1,.07), bevel=0)   # a carpet, its edge in the light
    M.box('leather', (-.75,-.75,.0), (.95,.55,.50), bevel=.03); M.box('gild', (-.75,-.75,.0), (.14,.57,.52), bevel=0); M.ball('house', (.85,-.45,.18), .30, (1.3,.9,.6), 12)
    for u, v, p in ((.14,1,(-3.05,2.75,0)),(.86,1,(3.05,2.75,0)),(.5,1,(0,3.25,0)),(.02,.55,(-3.75,-.25,0)),(.98,.55,(3.75,-.25,0)),(.25,.10,(-1.7,-2.85,0)),(.75,.10,(1.7,-2.85,0))): t = roof(u, v); rope(M, t, V(*p)+V(0,0,.10)); peg(M, p, t)
@model(True)
def tent_small(M):
    """A shelter for two: a wedge, high in front, crossed poles over the way in."""
    M.fine = 9; M.floor = .42; Y0, Y1 = -1.75, 1.45
    def skin(u, v):   # u from the back to the front, v from the ground on the left over the ridge to that on the right
        y = mix(Y0, Y1, u); h = 2.10*(.30+.70*u**1.15)*ease(-.16,.20,u)-.10*sin(u*pi); w = mix(.80,1.42,u**.8); t = 2*v-1; a = abs(t); return V(math.copysign(w*(1-(1-a)**1.05), t)*(1+.03*sin(u*11)), y+.20*(1-a)*u**3-.12*a*u**4, h*(1-a)**.86-.13*sin(a*pi)*(.5+u)-.05*(a > .99))
    n, m = lod((14,16), (5,6)); pat = ('dusk','ash','dusk','dusk','house','dusk','dusk','ash','dusk','dusk','house','dusk','dusk','house') if not FAR else ('dusk','ash','dusk','house','dusk')
    drape(M, skin, [i/n for i in range(n+1)], [j/m for j in range(m+1)], lambda i, j: pat[i], 'pit', (0,0,1), .035, 'house'); r = skin(1,.5)
    for s in (-1, 1): a = V(s*1.36,Y1+.10,-.3); b = V(-s*.42,Y1+.16+.06*s,2.82); pole(M, 'twig', a, b, .065, .045, lod(7,4), .01, lod(4,2), s); hooked(M, 'steel', b-V(0,0,.05), .50, -s*-1, .05, -s*.30)
    if not FAR: wound(M, 'wool', (0,Y1+.18,2.28), .10, .16, 3)
    pole(M, 'twig', (0,Y0+.24,-.2), (0,Y0+.20,1.05), .05, .04, lod(6,4), .01, 2)
    for s in (-1, 1):   # the flaps: one hangs half across, the other is thrown back
        def flap(u, v):
            e = skin(1, .5+s*.5*mix(1, .10, v)); return e+(V(-s*u*.76*(1-e.z/2.4), .05+.05*sin(u*9)*(1-v), 0) if s < 0 else V(s*u*.62, .10*sin(u*pi)-.42*u, .02*u)*(.35+.65*v))
        a, b = lod((6,8), (2,3)); drape(M, flap, [i/a for i in range(a+1)], [j/b for j in range(b+1)], lambda i, j: 'house' if s > 0 or i == a-1 else 'ash', 'house', (0,1,0) if s < 0 else (s,0,.3), .02)
    if FAR: return
    M.box('house', (.1,.55,-.02), (1.35,1.7,.06), bevel=.02); M.box('ash', (.1,.55,-.01), (1.0,1.35,.065), bevel=0); M.lathe('quilt', (-.35,.1,.17), [(.02,0),(.15,0),(.17,.03),(.17,.87),(.15,.90),(.02,.90)], 10, rot=(0,90,20))
    for u, v, p in ((.93,.30,(-2.15,1.60,0)),(.93,.70,(2.15,1.60,0)),(.4,.16,(-1.85,-.7,0)),(.4,.84,(1.85,-.7,0)),(.06,.5,(0,-2.65,0))): t = skin(u, v); rope(M, t, V(*p)+V(0,0,.10)); peg(M, p, t)
@model(True)
def stakes(M):
    """4 m along x, from edge to edge, points hardened in the fire. The points look to +y: that way out."""
    M.fine = 9; M.floor = .45; rng = random.Random(6); n = lod(10,7)
    for i in range(n):
        x = -2+4*(i+.5)/n; h = (2.35,1.95,2.65,2.15,2.45,1.85,2.60,2.05,2.50,2.20)[i]; r = lod(.145,.19)*rng.uniform(.88,1.1); a, b = V(x,-.10,-.45), V(x+rng.uniform(-.13,.13),.42+rng.uniform(-.05,.05),h-.42); d = (b-a).normalized(); limb(M, ('twig','leather','twig')[i % 3], [a, a.lerp(b,.5)+V(rng.uniform(-.02,.02),0,0), b], r, r*.92, lod(7,5), .08, i*3.); M.lathe('pit', b-d*.02, [(r*.93,0),(r*.70,.12),(r*.34,.30),(.004,.47)], lod(7,5), rot=(-math.degrees(math.atan2(d.y, math.hypot(d.x, d.z))), math.degrees(math.atan2(d.x, d.z)), 0))
    for z, y in ((.62,-.045),(1.38,.115)):
        beam(M, 'twig', [(-2,y,z),(-.6,y,z+.03),(.7,y,z-.02),(2,y,z)], .10, .13)
        if not FAR: [wound(M, 'wool', (-2+4*(i+.5)/n, y+.10, z+.04), .165, .12, 2, 7, (0,.22,1)) for i in range(n) if (i+(z > 1)) % 2]
    for x in lod((-1.5,-.5,.5,1.5), ()):   # and lower ones, for whoever runs
        a, b = V(x,-.05,-.25), V(x+.05,1.12,.78); d = (b-a).normalized(); limb(M, 'twig', [a, a.lerp(b,.5), b], .085, .075, lod(7,4), .06, x); M.lathe('pit', b-d*.02, [(.076,0),(.05,.12),(.003,.32)], lod(7,4), rot=(-math.degrees(math.atan2(d.y, d.z)),0,0))
    if FAR: return
    f = lambda u, v: V(-.62+.30*u+.05*sin(v*5), .42+.05*sin(u*8+v*3)+.10*v, 1.62-v*(.70+.14*sin(u*9))); drape(M, f, [i/4 for i in range(5)], [j/4 for j in range(5)], 'house', 'house', (0,1,0), .015); ring_(M, 'house', (-.72,.18,1.62), (0,.22,1), .165, .04, 8, 5)
@model()
def campfire(M):
    """The fire itself is the game's: it burns at (0, .20, 0), .45 m wide, up to the pot at .85."""
    M.fine = 9; M.floor = .4; rng = random.Random(2)
    for i in range(10): a = i/10*tau+rng.uniform(-.08,.08); cobble(M, ('rock','ash','rock','rock','husk')[i % 5], (cos(a)*.66,sin(a)*.66,.08), rng.uniform(.15,.20), i, (1,1,.80))
    M.lathe('ash', (0,0,-.4), [(.02,.44),(.30,.46),(.56,.42),(.60,.30)][::-1], 14, wild=.05, grain=3)
    for i in range(11): a = i*2.4; r = .30*math.sqrt((i+.5)/11); cobble(M, 'glow' if i % 2 else 'pit', (cos(a)*r,sin(a)*r,.09), .055+.03*(i % 3)/2, i+20, (1,1,.8), 1)
    for i in range(5): a = i/5*tau+.3; o = V(cos(a),sin(a),0); p, q = o*.60+V(0,0,.08), V(cos(a+.5)*.05,sin(a+.5)*.05,.32); limb(M, 'leather', [p, p.lerp(q,.62)], .062, .058, 7, .10, i); limb(M, 'pit', [p.lerp(q,.60), q], .058, .034, 7, .15, i+9)
    T = V(0,0,1.78)
    for i in range(3): a = i/3*tau+.5; o = V(cos(a),sin(a),0); pole(M, 'twig', o*.94+V(0,0,-.2), T-o*.13+V(0,0,.24), .042, .032, 6, .012, 3, i)
    wound(M, 'wool', T-V(0,0,.02), .075, .14, 3); M.tube('dark', [T, V(0,0,1.26)], .014, 5); K = [(.02,0),(.17,.02),(.26,.12),(.275,.24),(.23,.33),(.205,.35),(.245,.385),(.245,.40),(.19,.39),(.18,.33),(.02,.32)]; M.lathe('dark', (0,0,.85), K, 14); M.lathe('tawny', (0,0,.85), [(.186,.335),(.09,.35),(.001,.35)], 10)
    M.tube('dark', [V(cos(a)*.235, 0, 1.24+.20*sin(a)) for a in [i/8*pi for i in range(9)]], .013, 5); M.tube('twig', spline([(.10,.02,1.10),(.20,.05,1.32),(.27,.07,1.52)], 3), .018, 5)
def buckler(M, c, r, rot, field, half):
    Q = Matrix.Translation(c) @ rot; P = [(1,-.05),(1,.03),(.93,.055),(.90,.035),(.60,.11),(.30,.155),(.27,.15)]; seg = 18; by = {}
    pt = lambda k, z, i: Q @ V(k*r*cos(i/seg*tau), k*r*sin(i/seg*tau), z*r*1.3)
    for (k0,z0),(k1,z1),part in zip(P, P[1:], range(9)):
        for i in range(seg): by.setdefault('steel' if part < 3 else half if (i*4//seg) % 2 else field, []).append((pt(k0,z0,i), pt(k0,z0,i+1), pt(k1,z1,i+1), pt(k1,z1,i)))
    by['leather'] = [[pt(1,-.05,i) for i in range(seg)][::-1]]
    for m, F in by.items(): bm = bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in q]) for q in F]; tidy(bm); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); put(M, m, bm)
    b = bmesh.new(); L = [[b.verts.new(pt(k,z,i*2)) for i in range(9)] for k, z in ((.31,.13),(.25,.24),(.12,.31))]; [b.faces.new((p[i],p[(i+1)%9],q[(i+1)%9],q[i])) for p, q in zip(L, L[1:]) for i in range(9)]; b.faces.new(L[-1]); bmesh.ops.recalc_face_normals(b, faces=b.faces); put(M, 'gild', b)
@model()
def rack(M):
    M.fine = 9; M.floor = .45
    for s in (-1, 1):
        for d in (-1, 1): pole(M, 'twig', (s*1.02,d*.46,-.2), (s*1.0,-d*.13,1.52), .052, .042, 7, .01, 3, s+d*2)
        wound(M, 'wool', (s*1.01,0,1.22), .085, .13, 3)
    pole(M, 'leather', (-1.32,0,1.31), (1.32,0,1.31), .05, .045, 7, .008, 3, 4); pole(M, 'leather', (-1.1,-.30,.42), (1.1,-.30,.42), .04, .036, 6, .008, 2, 7)
    for i, (x, l, t, k) in enumerate(((-.80,2.50,.10,1),(-.42,2.72,-.05,0),(.02,2.46,.06,1),(.40,2.78,-.09,1),(.78,2.42,.05,0))):
        a, b = V(x-t*1.6,.52,0), V(x+t,-.15,l-.12); d = (b-a).normalized(); limb(M, ('twig','leather')[i % 2], [a, a.lerp(b,.5)+V(0,.015,0), b], .028, .024, 6, .04, i); h = b+d*.02
        if k: hooked(M, 'steel', h-V(0,0,.03), .46, (1,-1)[i % 2], .07, t*.3, .25*(i-2))
        else: ex = side(d); bm = bmesh.new(); q = [bm.verts.new(v) for v in (h, h+d*.16+ex*.070, h+d*.44, h+d*.16-ex*.070, h+d*.16+ex.cross(d)*.022, h+d*.16-ex.cross(d)*.022)]; [bm.faces.new([q[j] for j in f]) for f in ((0,1,4),(1,2,4),(2,3,4),(3,0,4),(1,0,5),(2,1,5),(3,2,5),(0,3,5))]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'steel', bm, False)
        wound(M, 'pit', b-d*.03, .032, .10, 2, 7, d)
        if i % 2: f = lambda u, v: b-d*(.10+.26*v*(1-u*.8))+V(.03+.40*u, .03*sin(u*7), -.16*u*u); drape(M, f, [j/5 for j in range(6)], [0,.5,1], 'house', 'house', (0,1,0), .01)
    for x, r, m, h, lean, y in ((-.62,.43,'house','dusk',19,.50),(.22,.46,'dusk','ash',24,.56),(.86,.38,'house','band',21,.50)): R = Matrix.Rotation(math.radians(-90+lean), 4, 'X') @ Matrix.Rotation(x*2, 4, 'Z'); buckler(M, V(x,y-sin(math.radians(lean))*r*1.0+.02,r*cos(math.radians(lean))+.01), r, R, m, h)
@model()
def bales(M):
    """What they carried off: other people's jars and chests, still in the colours of home, with their own net over it."""
    from mathutils.bvhtree import BVHTree
    M.fine = 9; M.floor = .42
    def sack(x, y, z, r, h, m, t=0): M.lathe(m, (x,y,z), [(.02,0),(r*.80,0),(r,h*.16),(r*.98,h*.45),(r*.66,h*.76),(r*.22,h*.88),(r*.34,h),(.02,h*.97)], 12, rot=(t,0,0), wild=.06, grain=3); ring_(M, 'leather', V(x,y,z)+Matrix.Rotation(math.radians(t), 3, 'X') @ V(0,0,h*.87), (0,-sin(math.radians(t)),cos(math.radians(t))), r*.24, .022, 9, 5)
    def jar(x, y, z, r, h, m): M.lathe(m, (x,y,z), [(.02,0),(r*.50,0),(r*.96,h*.36),(r,h*.52),(r*.80,h*.74),(r*.40,h*.86),(r*.40,h*.94),(r*.56,h),(.02,h)], 12); M.lathe('gild', (x,y,z+h*.50), [(r*.98,0),(r*1.05,.03),(r*.99,.06)], 12)
    M.box('fawn', (-.48,-.12,0), (.92,.74,.62), rot=(0,0,6), bevel=.07); M.box('white', (.46,-.22,0), (.86,.62,.58), rot=(0,0,-9), bevel=.04); M.box('gild', (.46,-.22,0), (.15,.645,.60), rot=(0,0,-9), bevel=0); M.box('gild', (.46,-.22,.22), (.88,.64,.09), rot=(0,0,-9), bevel=0)
    M.box('dusk', (-.18,-.16,.60), (.86,.58,.42), rot=(0,0,-14), bevel=.06); [M.box('wool', (-.18+sx*.22,-.16-sx*.055,.595), (.05,.60,.44), rot=(0,0,-14), bevel=0) for sx in (-1,1)]
    sack(-.86,.46,0,.32,.74,'quilt'); sack(.52,-.18,.58,.27,.60,'wool'); jar(.10,.42,0,.25,.78,'sea'); jar(.62,.40,0,.22,.62,'sail')
    M.ball('gild', (.20,.86,.10), .10, seg=8); M.lathe('gild', (-.28,.84,.0), [(.02,0),(.09,.0),(.03,.05),(.03,.12),(.13,.20),(.14,.26),(.02,.22)], 9, rot=(0,68,30))   # a cup and a fruit of gold rolled out
    bm = M.cur['bm']; bm.normal_update(); T = BVHTree.FromBMesh(bm); N = 34; H = {}   # the net lies on whatever is highest, and hangs in between
    for i in range(N+1):
        for j in range(N+1): p = V(-1.45+2.9*i/N, -1.0+1.86*j/N, 3); h = T.ray_cast(p, V(0,0,-1))[0]; H[i,j] = h.z if h else 0
    for _ in range(9): H = {(i,j): max(H[i,j], sum(H.get((i+a,j+b), 0) for a, b in ((1,0),(-1,0),(0,1),(0,-1)))/4-.004) for i, j in H}
    def at(x, y): a, b = min(max((x+1.45)/2.9*N, 0), N-.01), min(max((y+1)/1.86*N, 0), N-.01); i, j = int(a), int(b); s, t = a-i, b-j; return V(x, y, mix(mix(H[i,j],H[i+1,j],s), mix(H[i,j+1],H[i+1,j+1],s), t)+.035)
    for s in (-1, 1):
        for k in range(-3, 4):
            c = k*.36; L = [at(t*.80+c*.5-.02, s*t*.62-s*c*.42-.10) for t in [-1+2*i/12 for i in range(13)]]; L = [p for p in L if p.z > .06]
            if len(L) > 2: M.tube('tawny', L, .017, 3)
    [cobble(M, 'rock', p, .13, i, sub=1) for i, p in enumerate(((-1.12,-.42,.05),(1.02,-.52,.05),(1.0,.12,.05)))]

# ---------------------------------------------------------------- the high place
def tusk(s, broken):
    """How a stone of the gate stands: it leans in and its head hooks, as their swords do."""
    K = [(-.7,2.98,1.08,.72),(.0,2.92,1.04,.70),(1.2,2.80,.96,.66),(2.6,2.62,.88,.62),(4.0,2.42,.80,.58),(5.3,2.21,.73,.54),(6.4,2.02,.64,.49),(7.2,1.80,.50,.42),(7.85,1.47,.33,.33),(8.35,1.03,.15,.20),(8.55,.70,.03,.05)]
    if broken: K = K[:7]+[(6.95,1.95,.50,.44),(7.25,2.10,.26,.36)]
    P = [V(s*x, 0, z) for z, x, w, d in K]; out = []
    for i, (z, x, w, d) in enumerate(K): t = (P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); a = V(0,1,0).cross(t); a = a if a.x > 0 else -a; out.append((P[i], a*w, V(0,d,0)))
    return out
@model(True)
def gate(M):
    M.fine = lod(1.1, 99); M.floor = lod(.45,.6); M.grime = .7
    for s, br in ((-1,True),(1,False)):
        S = tusk(s, br); S = S if not FAR else [S[i] for i in ((1,4,6,8) if br else (1,4,7,8,10))]; hew(M, 'dusk', S, s*2+3, lod(.09,.0), .26)
        if FAR: hew(M, 'house', [(V(s*2.40,0,4.02),V(.86,0,0),V(0,.66,0)),(V(s*2.34,0,4.34),V(.84,0,0),V(0,.65,0))], 0, 0); continue
        F = lambda a, b, s=s: (V(s*(2.92-.14*(b-0)*.95)+a, .72-.032*b, b), V(0,1,.03)); G = lambda a, b, s=s: (V(s*(2.92-.14*b*.95)-a, -.72+.032*b, b), V(0,-1,.03))
        for D in (F, G):
            for k in range(5): z = .75+k*.56; line(M, 'ash', D, [(-.34*s,z+.16,.03),(-.06*s,z-.02,.065),(.20*s,z+.02,.060),(.34*s,z+.17,.045),(.30*s,z+.33,.004)], .05)   # hooks, one over the other, as one counts
        c = 4.15; w = lambda z: (2.40-.14*(z-4.15), .80, .60)
        for i, z in enumerate((3.98,4.18,4.38)): x, a, b = w(z); hew(M, 'house', [(V(s*x,0,z-.11),V(a+.02,0,0),V(0,b+.02,0)),(V(s*x,0,z),V(a+.09,0,.02*(i-1)),V(0,b+.08,0)),(V(s*x,0,z+.11),V(a+.01,0,0),V(0,b+.01,0))], i, .02, .30)
        for x0, l, ww in ((s*2.05,1.75,.34),(s*2.50,1.25,.28)): f = lambda u, v, x0=x0, l=l, ww=ww: V(x0+(u-.5)*ww*(1+.25*v)+.05*sin(v*5), .74+.05*sin(u*5+v*6)*v+.03*v, 4.02-v*(l-.22*abs(sin(u*7)))); drape(M, f, [i/4 for i in range(5)], [j/7 for j in range(8)], 'house', 'house', (0,1,0), .02)
    N = [(-3.42,5.42,.30,.50),(-3.20,5.40,.47,.66),(-1.7,5.60,.62,.72),(0,5.66,.70,.76),(1.7,5.62,.62,.72),(3.25,5.50,.46,.66),(3.60,5.52,.25,.44)]; N = N if not FAR else N[1:-1:2]+[N[-2]]
    hew(M, 'ash', [(V(x,0,z),V(0,0,h),V(0,d,0)) for x, z, h, d in N], 5, lod(.07,0), .12); Z = 6.07
    for y in (1, -1): S = lambda a, b, y=y: (V(a*y, y*(.785-.012*abs(a)), Z+b), V(0,y,0)); shut(M, 'pit', S, 1.26, .15, .02, lod(14,5), lod(5,3)); shut(M, 'stained', S, 1.22, .080, .05, lod(14,5), lod(5,3))
    if FAR: return
    hew(M, 'ash', [(V(0,0,-.30),V(2.05,0,0),V(0,1.0,0)),(V(0,0,.10),V(1.95,0,0),V(0,.90,0)),(V(0,0,.14),V(1.85,0,0),V(0,.80,0))], 8, .05, .25)
    for i, (x, y, r) in enumerate(((-3.95,.55,.42),(-3.55,1.05,.28),(4.05,-.25,.45),(3.75,.85,.33),(3.35,1.12,.20),(-3.6,-.95,.34),(3.4,-1.0,.30),(-2.15,1.15,.24))): cobble(M, 'dusk' if i % 3 else 'ash', (x,y,r*.35), r, i+3)
    cobble(M, 'dusk', (-1.55,1.75,.24), .50, 31, (1.3,.7,.8))   # what broke off its head
@model(True)
def brazier(M):
    """Flames belong at (0, 2.45, 0), 1.2 m wide: the coals lie heaped there, and the three claws reach .8 m over them."""
    M.fine = lod(.6, 9); M.floor = .42; W = [(.92,-.25),(.88,.10),(.62,.55),(.36,1.05),(.30,1.45),(.52,1.80),(.86,2.10),(1.06,2.45),(1.08,2.80),(.90,3.10),(.66,3.24)]; T = [.12,.14,.14,.12,.12,.125,.13,.125,.105,.07,.012]; D = [.20,.22,.19,.15,.15,.17,.19,.18,.14,.09,.012]; K = range(11) if not FAR else (1,3,4,6,8,10)
    for i in range(3):
        a = i/3*tau+pi/2; o, y = V(cos(a),sin(a),0), V(-sin(a),cos(a),0); P = [o*W[k][0]+V(0,0,W[k][1]) for k in K]; S = []
        for j, k in enumerate(K): t = (P[min(j+1,len(P)-1)]-P[max(j-1,0)]).normalized(); S.append((P[j], y*T[k], y.cross(t)*D[k]))
        hew(M, 'dusk', S, i, 0, .05)
        if not FAR: cobble(M, 'ash', o*.90+V(0,0,.0), .26, i, (1.1,1.1,.55)); f = lambda u, v: (lambda b: V(cos(b)*(.80+.02*sin(v*6)), sin(b)*(.80+.02*sin(v*6)), 2.02-v*(.80-.28*abs(2*u-1))))(a+pi/3+(u-.5)*.62); drape(M, f, [q/4 for q in range(5)], [q/4 for q in range(5)], 'house', 'house', V(cos(a+pi/3),sin(a+pi/3),0), .02)
    B = [(.02,1.62),(.30,1.66),(.60,1.84),(.80,2.08),(.90,2.34),(.97,2.36),(.97,2.44),(.86,2.44),(.76,2.24),(.02,2.20)]; M.lathe('strut', (0,0,0), B if not FAR else [B[0],B[2],B[4],B[6],B[9]], lod(24,9)); not FAR and M.lathe('gild', (0,0,0), [(.905,2.25),(.955,2.27),(.955,2.33),(.905,2.34)], 24)
    if not FAR: wound(M, 'strut', (0,0,1.27), .36, .20, 2, 15)
    if FAR: M.lathe('glow', (0,0,2.28), [(.80,0),(.45,.16),(.001,.20)], 8); return
    M.lathe('pit', (0,0,2.24), [(.80,0),(.5,.10),(.001,.12)], 14)
    for i in range(20): a = i*2.4; r = .66*math.sqrt((i+.5)/20); cobble(M, 'glow' if i % 3 else 'pit', (cos(a)*r,sin(a)*r,2.42-.16*r), .15, i, (1,1,.85), 1)
HOLLOWS = [(-.96,.10),(-.50,-.06),(0,-.12),(.50,-.06),(.96,.10)]
@model()
def altar(M):
    """An altar with horns (Exodus 27:2), and five hollows for seals, see HOLLOWS: their floor is at .955."""
    M.fine = .5; M.floor = .5; hew(M, 'dusk', [(V(0,0,-.35),V(1.18,0,0),V(0,.60,0)),(V(0,0,.12),V(1.10,0,0),V(0,.54,0)),(V(0,0,.48),V(.90,0,0),V(0,.40,0)),(V(0,0,.74),V(1.12,0,0),V(0,.52,0))], 4, .03, .12)
    hew(M, 'ash', [(V(0,0,.70),V(1.34,0,0),V(0,.62,0)),(V(0,0,.76),V(1.42,0,0),V(0,.70,0)),(V(0,0,.90),V(1.42,0,0),V(0,.70,0)),(V(0,0,.95),V(1.38,0,0),V(0,.66,0))], 7, .015, .14)
    for x, y in ((-1,-1),(1,-1),(1,1),(-1,1)):
        P = [(1.20,.52,.80,.20),(1.27,.58,.98,.16),(1.33,.63,1.14,.115),(1.32,.62,1.28,.06),(1.27,.58,1.37,.01)]; hew(M, 'dusk', [(V(x*a,y*b,z),V(r,0,0),V(0,r,0)) for a, b, z, r in P], 1, 0, .08)
    for x, y in HOLLOWS: M.lathe('dusk', (x,y,.93), [(.235,0),(.225,.055),(.200,.070),(.175,.060),(.165,.025),(.002,.022)], 16); M.lathe('pit', (x,y,.93), [(.164,.027),(.002,.025)], 14)
    shut(M, 'stained', lambda a, b: (V(a, mix(.42,.545,min(max(abs(b+.02)/.36,0),1)), .46+b), V(0,1,0)), .52, .045, .03, 12)

# ---------------------------------------------------------------- what they leave. The ground is at 0, the middle over the origin
def blade(M, P, Q, t, m='steel', edge='white'):
    """Steel between two outlines of as many points, P the back, Q the edge that cuts."""
    bm = bmesh.new(); C = [p.lerp(q, .62) for p, q in zip(P, Q)]; n = (Q[1]-P[1]).cross(P[2]-P[1]).normalized()*t*.5; e = len(P)-1; add = lambda k, *q: setattr(bm.faces.new([bm.verts.new(v) for v in q]), 'material_index', k)
    for i in range(e):
        for s in (-1, 1): add(0, P[i]+n*s*.7, P[i+1]+n*s*.7, C[i+1]+n*s, C[i]+n*s); add(1, C[i]+n*s, C[i+1]+n*s, Q[i+1], Q[i])
        add(0, P[i]+n*.7, P[i]-n*.7, P[i+1]-n*.7, P[i+1]+n*.7)
    for i in (0, e): add(0, P[i]+n*.7, C[i]+n, C[i]-n, P[i]-n*.7); add(0, C[i]+n, Q[i], C[i]-n)
    tidy(bm); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for k, q in ((0, m), (1, edge)): b = bm.copy(); bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index != k], context='FACES'); put(M, q, b, False)
@model()
def shard(M):
    """A sword of theirs in two: the hilt with a hand's breadth of blade lies against a stone, the hooked end stands where it fell."""
    M.fine = 9; M.floor = .7; R = Matrix.Translation((.135,.035,.030)) @ Matrix.Rotation(math.radians(48), 4, 'X') @ Matrix.Rotation(math.radians(-82), 4, 'Y'); A = lambda x, z, y=0.: R @ V(x,y,z)
    M.tube('pit', [A(0,.0),A(0,.045),A(0,.092)], .0165, 7, .015); M.tube('steel', [A(-.062,.100),A(0,.103),A(.062,.100)], .0135, 6, .0135); M.ball('gild', A(0,-.008), .020, seg=8)
    blade(M, [A(*q) for q in ((-.032,.104),(-.031,.150),(-.030,.190),(-.020,.206),(-.012,.232))], [A(*q) for q in ((.034,.104),(.033,.150),(.032,.196),(.026,.244),(.012,.262))], .022)
    Q = Matrix.Translation((-.045,-.045,0)) @ Matrix.Rotation(math.radians(14), 4, 'Z') @ Matrix.Rotation(math.radians(-10), 4, 'Y'); y = lambda *q: [Q @ V(x,0,h) for x, h in q]
    blade(M, y((.026,-.03),(.027,.04),(.031,.092),(.050,.122),(.082,.130),(.122,.104)), y((-.034,-.03),(-.034,.045),(-.034,.105),(-.018,.156),(.036,.186),(.128,.110)), .020)
    for i, (x, y_, r) in enumerate(((-.030,.050,.044),(.050,-.052,.028),(-.095,-.030,.024))): cobble(M, 'rock', (x,y_,r*.4), r, i, sub=1)
@model()
def shroud(M):
    """A veil that still stands as if somebody were under it, open in front, and nobody is. Its hem is torn to strips."""
    M.fine = 9; M.floor = .6; rag = (.55,1.20,.66,1.02,.48,1.12,.60,1.25,.55,1.08,.62,1.18,.56); L = ((0,.004,.462),(.10,.055,.452),(.22,.086,.412),(.35,.090,.350),(.46,.098,.300),(.60,.150,.245),(.80,.172,.130),(1.,.200,.012))   # how far down, how wide, how high: a head, a neck, shoulders
    def f(u, v):
        k = round(u*16); q = .72+(v-.72)*rag[k % 13] if v > .72 else v; n = next((n for n in range(1, 7) if L[n][0] >= q), 7); t = min((q-L[n-1][0])/(L[n][0]-L[n-1][0]), 1); r, z = mix(L[n-1][1],L[n][1],t), mix(L[n-1][2],L[n][2],t)
        a = -pi/2+(u-.5)*2*(2.72-.45*ease(.4,1,q)); r += (.013 if k % 2 else -.013)*ease(.30,.70,q); return V(cos(a)*r*1.08+.03*max(0,q-.5), sin(a)*r-.022*(1-ease(0,.5,q)), max(z, .008))
    drape(M, f, [i/16 for i in range(17)], [0,.10,.22,.35,.46,.60,.72,1.], 'dusk', 'lilac', (0,0,1), .008)
    for k, (a, l, w) in enumerate(((-.5,.20,.06),(1.1,.15,.05),(3.5,.17,.055))): d = V(cos(a),sin(a),0); n = V(-d.y,d.x,0); g = lambda u, v: d*(.17+l*(u-.25*u*abs(2*v-1)))+n*((v-.5)*w*(1-.5*u)+.02*sin(u*5+k*2))+V(0,0,.012+.010*abs(sin(u*7+k))); drape(M, g, [0,.35,.7,1], [0,.5,1], 'dusk', 'lilac', (0,0,1), .006)
@model()
def quill(M):
    """A dart that flew: plum where others say black, a pale rib, a head of iron in the ground."""
    M.fine = 9; M.floor = .75; R = Matrix.Rotation(math.radians(16), 4, 'Y') @ Matrix.Rotation(.5, 4, 'Z'); A = lambda *q: R @ V(*q); M.tube('ash', [A(0,0,.02),A(.002,0,.14),A(0,0,.30)], .0105, 6, .005); M.lathe('steel', (0,0,0), [(.001,-.03),(.017,.030),(.010,.055),(.008,.075)], 6, rot=(0,16,0)); M.lathe('gild', A(0,0,.078), [(.010,0),(.016,.004),(.016,.014),(.010,.018)], 7, rot=(0,16,0))
    for k in range(3):   # three vanes, barbs torn out here and there
        a = k/3*tau; o = V(cos(a),sin(a),0); n = V(-sin(a),cos(a),0); bm = bmesh.new(); N = 9; W = [.026,.056,.076,.086,.087,.080,.067,.047,.024]
        for i in range(N):
            if (i+k*2) % 7 == 3: continue
            z0, z1 = .095+.0205*i, .095+.0205*(i+1)-.003; w0 = W[i]; w1 = W[min(i+1,N-1)]; q = [A(*(o*r+V(0,0,z)+n*y)) for r, z, y in ((.006,z0,0),(w0,z0+.036,.004),(w1+.002,z1+.034,.004),(.006,z1,0))]; f = [bm.verts.new(p) for p in q]; g = [bm.verts.new(p+(R.to_3x3() @ n)*.005) for p in q]; bm.faces.new(f); bm.faces.new(g[::-1]); [bm.faces.new((f[j], f[(j+1)%4], g[(j+1)%4], g[j])) for j in (0,1,2)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'pit' if k else 'dusk', bm, False)
@model()
def ember(M):
    """A coal in a cup of clay that has cracked from it."""
    M.fine = 9; M.floor = .6; seg = 14; P = [(.050,0),(.062,.012),(.094,.060),(.104,.105),(.094,.150),(.100,.166),(.086,.166),(.080,.145),(.086,.105)]; chip = lambda i: -.034 if i in (3,4) else -.016 if i in (5,10) else 0
    bm = bmesh.new(); R = [[bm.verts.new((r*cos(i/seg*tau), r*sin(i/seg*tau), z+(chip(i) if 4 <= k <= 6 else 0))) for i in range(seg)] for k, (r, z) in enumerate(P)]; [bm.faces.new((a[i],a[(i+1)%seg],b[(i+1)%seg],b[i])) for a, b in zip(R, R[1:]) for i in range(seg)]; bm.faces.new(R[0][::-1]); put(M, 'copper', bm)
    def S(a, b): z = min(max(b, .012), .160); k = next(i for i in range(1, 6) if P[i][1] <= z <= P[i+1][1]); (r0,z0),(r1,z1) = P[k], P[k+1]; r = mix(r0, r1, (z-z0)/(z1-z0)); return V(cos(a)*r, sin(a)*r, z), V(cos(a),sin(a),0)
    for a0, H in ((1.45,(.142,.112,.086,.058,.030)),(3.7,(.148,.118,.092,.070)),(5.3,(.158,.130,.104,.074,.046))): line(M, 'glow', lambda a, b: S(a0+a/.1, b), [((-1)**i*.011, z, .0062 if 0 < i < len(H)-1 else .003) for i, z in enumerate(H)], .004)
    cobble(M, 'glow', (0,0,.142), .072, 3, (1,1,.80)); [cobble(M, 'pit', (cos(a)*r,sin(a)*r,z), s, i, (1,1,.45), 1) for i, (a, r, z, s) in enumerate(((.3,.052,.180,.028),(1.6,.050,.182,.027),(2.8,.054,.176,.029),(4.0,.050,.178,.026),(5.2,.052,.180,.028),(0,.004,.203,.026)))]
@model()
def seal(M):
    """Iron with wax poured over it, and in the wax an eye that is shut. It leans, so that one sees its face."""
    M.fine = 9; M.floor = .65; R = Matrix.Translation((0,-.012,.128)) @ Matrix.Rotation(math.radians(-72), 4, 'X'); seg = 20
    def disc(m, prof, lob=lambda i: 1): bm = bmesh.new(); L = [[bm.verts.new(R @ V(r*lob(i)*cos(i/seg*tau), r*lob(i)*sin(i/seg*tau), z)) for i in range(seg)] for r, z in prof]; [bm.faces.new((a[i],a[(i+1)%seg],b[(i+1)%seg],b[i])) for a, b in zip(L, L[1:]) for i in range(seg)]; bm.faces.new(L[0][::-1]); bm.faces.new(L[-1]); put(M, m, bm)
    disc('dark', [(.132,-.016),(.140,-.010),(.140,.008),(.128,.014)], lambda i: 1.0 if i % 4 else .90); disc('stained', [(.106,.012),(.112,.020),(.104,.030),(.086,.030),(.080,.025)], lambda i: 1+.075*sin(i/seg*tau*3+1)+.035*sin(i/seg*tau*7))
    shut(M, 'pit', lambda a, b: (R @ V(-a,-b-.020,.027), R.to_3x3() @ V(0,0,1)), .076, .0125, .009, 8, 3)
    for s in (-1, 1): f = lambda u, v: V(s*(.035+.050*v)+(u-.5)*.052, .030+.055*v+.008*sin(v*8+s), .040-.034*min(v*1.6,1)+.006*sin(v*9)); drape(M, f, [0,.5,1], [j/4 for j in range(5)], 'dusk', 'dusk', (0,.6,1), .006)

def corners(path):
    """What the graphics card has to turn: corners, triangles, and the box in metres as the game sees it (x, up, z)."""
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20+n]); v = t = 0
    for m in j['meshes']:
        for p in m['primitives']: v += j['accessors'][p['attributes']['POSITION']]['count']; t += j['accessors'][p['indices']]['count']//3
    return v, t
def report(M, out):
    """Writes it, and says what it costs and how much room it takes."""
    n = M.name; P = [v.co+p['at'] for p in M.parts.values() for v in p['bm'].verts]; lo, hi = ([g(p[i] for p in P) for i in range(3)] for g in (min, max)); foot = max((math.hypot(p.x, p.y) for p in P if p.z < 1.0), default=0); M.export(out); path = os.path.join(out, n+'.glb'); c, t = corners(path); d = open(path, 'rb').read(); d = json.loads(d[20:20+struct.unpack('<I', d[12:16])[0]])
    print('MODEL %-15s %5d corners %5d tris %2d draws   %.2f wide %.2f deep %.2f high   reaches %.2f from the middle below 1 m   parts %s' % (n, c, t, sum(len(m['primitives']) for m in d['meshes']), hi[0]-lo[0], hi[1]-lo[1], hi[2], foot, ' '.join(M.parts)), flush=True)
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): f, FAR = REG[n]; M = Model(n); f(M); report(M, OUT)
