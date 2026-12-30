"""The four captains of the keeps and the four angels that are held there: python3 tools/blender/captains.py [name ...]
Bodies are carved as distances (sculpt.py) and hang on the sixteen joints of everybody else. What makes a giant of them is `BUILD`: where a joint sits in
the resting body. figures.rs has one table of joints for all, so it has to learn this one, see docs/superpowers/specs/2026-12-30-28-captains-design.md.
Units: a body is modelled as large as a man, and the game draws it `scale` times larger. Weapons, wings and what else is held are in true metres, the hand at
the origin and the blade along +y as in arms.py. NAME_far is the same for the distance. Nothing hostile has a mouth: a beard, a veil or a scarf lies over it."""
import sys, os, math, json, struct, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy, bmesh
from mathutils import Vector, Matrix, noise
from people import Person, J, shade, smooth
from kit import mat, COL
for k in 'pupil lilac holy halo dawn cloud wick glow sclera gild marble feather dusk ash fawn russet tawny sea marble rust strut iris twig'.split(): COL.setdefault(k, (.5,.4,.4))
from sculpt import smin, smax, step, ball, rod, curve, skin
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; V = lambda *q: Vector(q)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/captains'); REG = {}; FAR = False
## Where joints sit, right side. x to the right, y to the front, z up, before `scale`. A hand stays at the height .815: from there down the shader turns it with what it holds.
BUILD = dict(og=dict(scale=2.30, head=(0,.10,1.50), arm=(.325,.0,1.440), fore=(.375,-.01,1.130), hand=(.385,.045,.815)),
    agag=dict(scale=1.42, head=(0,.0,1.58), arm=(.165,.0,1.440), fore=(.190,.0,1.150), hand=(.200,.045,.815)), nimrod=dict(scale=1.36, head=(0,.02,1.56), arm=(.250,.0,1.450), fore=(.285,.0,1.150), hand=(.292,.045,.815)),
    tubal=dict(scale=1.52, head=(0,.07,1.52), arm=(.315,.0,1.430), fore=(.375,.0,1.120), hand=(.385,.045,.815)),
    angel=dict(scale=1.32, head=(0,.0,1.54), arm=(.190,.0,1.440), fore=(.215,.0,1.150), hand=(.225,.045,.815)), angel_mill=dict(scale=1.36, head=(0,.0,1.53), arm=(.236,.0,1.440), fore=(.265,.0,1.150), hand=(.275,.045,.815)))
def model(far=0):
    """far: corners of the one for the distance, 0 for none."""
    def reg(f): REG[f.__name__] = (f, False); far and REG.__setitem__(f.__name__+'_far', (f, True)); return f
    return reg
def lod(near, far): return far if FAR else near
def mix(a, b, t): return a+(b-a)*t
def rows(z, T, k): return np.interp(z, [r[0] for r in T], [r[k] for r in T]).astype(np.float32)
def round_(P, T):
    """An upright body of rounded sections: [(z, half width, half depth, middle)]"""
    X, Y, Z = P; Y = Y-rows(Z, T, 3); a, b = rows(Z, T, 1), rows(Z, T, 2); q = np.sqrt((X/a)**2+(Y/b)**2)+1e-4; return smax(smax((np.sqrt(X*X+Y*Y)+1e-4)*(1-1/q)*.92, Z-T[-1][0], .03), T[0][0]-Z, .02)
def pleats(P, n, z0, z1, amp, y=0., seed=0.):
    """How far cloth lies in folds: nothing at z0, `amp` at the hem z1."""
    X, Y, Z = P; a = np.arctan2(X, Y-y); t = np.clip((z0-Z)/(z0-z1), 0, 1); return (np.sqrt(np.sin(a*n*.5+.8*np.sin(2*a+seed)+t*.9+seed)**2+.06)-.62)*amp*t**.8

class Body(Person):
    def __init__(s, name, B): super().__init__(name); s.B = B; s.soft = ('cloth', 'wool', 'house', 'cape', 'band', 'quilt', 'cloth2')
    def solid(s, m, bm, rig, wear=1., edge=40):
        """Hard things: edges sharper than `edge` stay so. All else is smooth all over, which costs half the corners."""
        for e in bm.edges: e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(edge))
        return s.add(m, bm, rig, wear, solid=True)
    def carve(s, m, fun, lo, hi, h, tris, rig, wear=1.):
        """One skin of `tris` triangles where fun(P) is below nothing."""
        if FAR: h *= 1.7; tris = max(60, int(tris*FAR_K[0]))
        A, Q = skin(fun, lo, hi, h); me = bpy.data.meshes.new('s'); me.from_pydata(A.tolist(), [], Q.tolist()); o = bpy.data.objects.new('s', me); bpy.context.collection.objects.link(o)
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = min(1., tris/(2*len(Q))); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); bm = bmesh.new(); bm.from_mesh(e.to_mesh()); bpy.data.objects.remove(o); return s.add(m, bm, rig, wear, solid=True)
    def hair(s, m, L, rig, seg=5, wear=.3, flat=.6, tip=.12):
        """Locks: [(points, thickness)], each a tapered rope of `seg` sides, thin at the root and at the end."""
        bm = bmesh.new(); seg = lod(seg, 3); L = [q for i, q in enumerate(L) if not FAR or i % FAR_K[1] == 0]
        for pts, r in L:
            K = smoothed([V(*p) for p in pts], lod(2, 1)); n = len(K); R = []; r = r*lod(1, 1.5)
            for i, p in enumerate(K):
                u = i/(n-1); d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); o = V(p.x, p.y, .15*p.z); o = (o-d*o.dot(d)).normalized(); x = d.cross(o); w = r*(.55+.6*sin(min(1, u*1.3+.05)*pi*.6))*(1-smooth(.5, 1, u)*(1-tip)); R.append([bm.verts.new(p+x*cos(k/seg*tau)*w+o*sin(k/seg*tau)*w*flat) for k in range(seg)])
            for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k])) for k in range(seg)]
            bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
        return s.add(m, bm, rig, wear, solid=True)
    def drape(s, m, f, u, v, thick, rig, wear=.2):
        """A cloth f(u, v), seen from both sides."""
        u, v = lod(u, max(3, u//3)), lod(v, max(3, v//3)); bm = bmesh.new(); g = [[bm.verts.new(f(i/u, j/v)) for i in range(u+1)] for j in range(v+1)]
        for a, b in zip(g, g[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(u)]
        bm.normal_update(); s.thicken(bm, thick); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return s.add(m, bm, rig, wear)
    def ring(s, m, c, r, w, rig, h=None, turn=(0,0,0), seg=20, k=6, gap=0.):
        """A band round c. r: one radius or two, w: how thick, h: half its height."""
        rx, ry = r if isinstance(r, tuple) else (r, r); h = h or w; seg, k = lod(seg, 8), lod(k, 4); Q = Matrix.Rotation(turn[2], 3, 'Z') @ Matrix.Rotation(turn[1], 3, 'Y') @ Matrix.Rotation(turn[0], 3, 'X'); bm = bmesh.new(); c = V(*c); R = []; n = seg if not gap else seg+1
        for i in range(n): a = gap/2+(tau-gap)*i/seg; R.append([bm.verts.new(c+Q @ V(cos(a)*(rx+w*cos(b)), sin(a)*(ry+w*cos(b)), h*sin(b))) for b in [(q+.5)/k*tau for q in range(k)]])
        for a, b in zip(R, R[1:] if gap else R[1:]+R[:1]): [bm.faces.new((a[q], a[(q+1)%k], b[(q+1)%k], b[q])) for q in range(k)]
        if gap: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
        return s.add(m, bm, rig, 1., solid=True)
    def horn(s, m, pts, r0, r1, rig, seg=6, wear=1., pow_=1., rough=0.):
        """What tapers: a spike, a tine, a rope."""
        K = smoothed([V(*p) for p in pts], lod(3, 1)); n = len(K); seg = lod(seg, 4); bm = bmesh.new(); R = []; d = (K[1]-K[0]).normalized(); x = d.cross(V(.31,.52,.79)).normalized()
        for i, p in enumerate(K):
            d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); x = (x-d*x.dot(d)).normalized(); y = d.cross(x); w = r1+(r0-r1)*(1-i/(n-1))**pow_; w *= 1+rough*noise.noise(p*40); R.append([bm.verts.new(p+(x*cos(k/seg*tau)+y*sin(k/seg*tau))*w) for k in range(seg)])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k])) for k in range(seg)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return s.add(m, bm, rig, wear, solid=True)
    def bake(s):
        """As Person.save does it: two joints and a share for each corner, shade and wear in the colour. All in one mesh."""
        def joints(k, v): q = s.l[k][2]; a, b, w = q(v.co) if callable(q) else (q, q, 0.); return ((J.index(a)*16+J.index(b)+.5)/256, w)
        baked = shade([(q[1], q[3]) for q in s.l], .30, .003, joints, {k for k, q in enumerate(s.l) if q[2] in ('foreL','foreR') or q[0] in ('gleam','halo')}); names = []; out = bmesh.new(); uv = out.loops.layers.uv.new('UVMap'); col = out.loops.layers.float_color.new('Color')
        for (m, bm, _, _), info in zip(s.l, baked):
            if m not in names: names.append(m)
            me = bpy.data.meshes.new('t'); bm.to_mesh(me); k = len(out.faces); off = len(out.verts); out.from_mesh(me); out.faces.ensure_lookup_table(); out.verts.index_update(); bpy.data.meshes.remove(me); g = .5 if m in s.soft else .3
            for f in out.faces[k:]:
                f.material_index = names.index(m)
                for l in f.loops: i, c = info[l.vert.index-off]; l[uv].uv = (i[0], 1-i[1]); l[col] = (g+(1-g)*c[0], *c[1:])
        me = bpy.data.meshes.new(s.name); out.to_mesh(me); [me.materials.append(mat(n)) for n in names]; me.color_attributes.active_color = me.color_attributes['Color']; me.color_attributes.render_color_index = 0; o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, s.name+'.glb'), export_apply=True, export_yup=True, export_animations=False, export_texcoords=True, export_vertex_color='ACTIVE')
    def done(s): os.makedirs(OUT, exist_ok=True); s.bake(); return measure(os.path.join(OUT, s.name+'.glb'))
def smoothed(Q, n):
    if n < 2 or len(Q) < 3: return Q
    K = []
    for a, b, c, d in zip([Q[0]]+Q[:-2], Q[:-1], Q[1:], Q[2:]+[Q[-1]]): K += [.5*((2*b)+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for u in [k/n for k in range(n)]]
    return K+[Q[-1]]
def measure(path):
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20+n]); A = j['accessors']; lo, hi = [9e9]*3, [-9e9]*3; c = t = q = 0
    for m in j['meshes']:
        for p in m['primitives']: a = A[p['attributes']['POSITION']]; c += a['count']; t += A[p['indices']]['count']//3; q += 1; lo = [min(x) for x in zip(lo, a['min'])]; hi = [max(x) for x in zip(hi, a['max'])]
    print('CAPTAIN %-16s %6d corners %6d triangles %2d surfaces   from (%.2f %.2f %.2f) to (%.2f %.2f %.2f)   %s' % (os.path.basename(path)[:-4], c, t, q, *lo, *hi, ' '.join(m['name'] for m in j['materials'])), flush=True); return c

# ---------------------------------------------------------------- which joint a corner hangs on
def two(a, b, w): return (a, b, min(max(w, 0.), .999))
def arm_(B, d):
    S, E = B['arm'], B['fore']
    def f(c):
        if c.z > E[2]+.055: return two('arm'+d, 'torso', .55*smooth(S[2]-.06, S[2]+.10, c.z)*smooth(S[0]+.03, S[0]-.07, abs(c.x)))
        return two('fore'+d, 'arm'+d, smooth(E[2]-.055, E[2]+.055, c.z))
    return f
def leg_(d): return lambda c: two('foot'+d, 'shin'+d, smooth(.07, .15, c.z)) if c.z < .30 else two('shin'+d, 'leg'+d, smooth(.46, .58, c.z))
def trunk(c): return two('body', 'torso', smooth(1.0, 1.13, c.z))
def beard(z0, z1): return lambda c: two('torso', 'head', smooth(z0, z1, c.z))
def cape(z0=1.44, z1=1.0, k=.999): return lambda c: two('torso', 'cape', k*smooth(z0, z1, c.z))
def skirt(wide=.16, waist=.93):
    """Cloth gives between two joints: from the girdle to the thighs, from a knee to the shin, and in the middle from one leg to the other."""
    def f(c):
        x, y, z = c; a, b = ('L', 'R') if x < 0 else ('R', 'L'); w = wide if z > .60 else wide*.7; near = 1-abs(smooth(-w, w, x)*2-1)
        if z > waist: return two('body', 'torso', smooth(1.02, 1.13, z))
        if z > .60: return two('leg'+a, 'leg'+b, near/2) if near > .45 and z < .84 and y > 0 else two('leg'+a, 'body', max(smooth(.66, waist+.02, z), smooth(-.02, -.14, y)*smooth(.50, .80, z)))
        if near > .3: return two('leg'+a, 'leg'+b, near/2) if z > .50 else two('shin'+a, 'shin'+b, near/2)
        return two('shin'+a, 'leg'+a, smooth(.40, .60, z))
    return f
SIDES = ((-1, 'L'), (1, 'R')); IRON = 'pit'

# ---------------------------------------------------------------- flesh
def fist(P, B, k, r):
    """A closed right hand round a handle that runs along y. k: how large, r: half as thick as the handle is."""
    X, Y, Z = P; hx, hy, hz = B['hand']; ax, az = hx-.042, hz-.012; R = r+.013*k; d = rod(P, (hx+.004*k,.004,hz+.075), (hx+.008*k,hy-.004,hz+.028), .027*k, .036*k)
    for i in range(4):
        y = hy+(1.5-i)*.0245*k; t = [V(ax+cos(a)*R*(1.04 if a > 0 else 1), y+.003*sin(a), az+sin(a)*R) for a in (.95, .35, -.35, -1.05, -1.75, -2.45, -3.05)]; d = smin(d, curve(P, [tuple(q) for q in t], [.0150*k,.0150*k,.0142*k,.0135*k,.0130*k,.0122*k,.0105*k]), .008*k)
    t = [(hx-.004,.030,hz+.045), (ax-.004*k,hy+.052*k,az+R*1.02), (ax-R*.80,hy+.045*k,az+R*.55), (ax-R*1.05,hy+.030*k,az-.004)]; return smin(d, curve(P, t, [.022*k,.019*k,.017*k,.012*k]), .010*k)
def limb(P, B, up, low, wrist, bulge=1.):
    """An arm that hangs: thickness above the elbow, below it, at the wrist."""
    S, E, H = B['arm'], B['fore'], B['hand']; d = rod(P, (S[0]+.004,S[1],S[2]-.02), (E[0],E[1],E[2]+.02), up*.92, up*.74); d = smin(d, ball(P, (S[0]+.012,S[1],S[2]-.015), (up*1.24,up*1.22,up*1.50)), .05)
    d = smin(d, ball(P, (mix(S[0],E[0],.52),S[1]+up*.36,mix(S[2],E[2],.54)), (up*.80,up*.74,.088*bulge)), .03); d = smin(d, ball(P, (mix(S[0],E[0],.45)+.01,S[1]-up*.40,mix(S[2],E[2],.44)), (up*.78,up*.70,.105*bulge)), .03)
    d = smin(d, rod(P, E, (H[0],.004,H[2]+.075), low*.80, wrist), .03); return smin(d, ball(P, (E[0]+low*.16,E[1]+low*.12,E[2]-.075), (low,low*.96,.105*bulge)), .04)
def foot(P, s, k, x=.10):
    """Bare, on the ground, five toes."""
    d = smin(rod(P, (x,-.012,.12), (x,-.022,.050), .040*k, .044*k), ball(P, (x,-.045,.042), (.040*k,.052*k,.042)), .02); d = smin(d, rod(P, (x+.004,-.01,.070), (x+.014,.110,.034), .040*k, .036*k), .03)
    for i in range(5): t = i/4; d = smin(d, rod(P, (x-.022*k+.0165*k*i,.120-.020*t*t,.024), (x-.026*k+.0185*k*i,.175-.050*t**1.3,.015), .0150*k*(1.25-.45*t), .0135*k*(1.25-.45*t)), .008)
    return smax(d, -P[2]-.002, .006)
def shank(P, k, x=.10, thigh=.085):
    d = rod(P, (.098,0,.86), (x,-.004,.54), thigh, .056*k); d = smin(d, rod(P, (x,-.006,.50), (x,-.012,.12), .054*k, .034*k), .03); d = smin(d, ball(P, (x+.004,-.034*k,.375), (.050*k,.050*k,.125)), .03); return smin(d, ball(P, (x,.030*k,.525), (.040*k,.030*k,.045)), .02)
def skull(P, c, s, nose=1., brow=1., jaw=1., cheek=1., ears=True, age=0., frown=.014):
    """A head that looks along +y. s: 1 is a man's."""
    q = [(p-o)/s for p, o in zip(P, c)]; X, Y, Z = q; A = np.abs(X); m = (A, Y, Z); d = smin(ball(q, (0,-.012,.028), (.077,.096,.094)), ball(q, (0,.022,-.040), (.056*jaw,.066,.074)), .05); d = smin(d, ball(q, (0,.070,-.096), (.026*jaw,.022,.022)), .03)
    d = smin(d, rod(m, (.006,.092,.022-frown), (.054,.068,.026), .012*brow, .011*brow), .014); d = smin(d, ball(m, (.047,.058,-.030), (.022*cheek,.020,.019)), .025)
    d = smax(d, -ball(m, (.031,.103,-.002), (.019,.022,.013+.002*age)), .014); d = smin(d, rod(q, (0,.090,.014), (0,.110+.010*nose,-.036), .0085, .0150*nose), .012); d = smin(d, ball(m, (.012,.098,-.040), (.010*nose,.013,.009)), .008)
    if age: d = d+.0022*age*np.sin(Z*150)*step(.045, .062, Z)*step(.02, .07, Y)
    if ears: d = np.minimum(d, smax(ball(m, (.081,-.006,-.008), (.011,.022,.034)), -ball(m, (.092,.002,-.006), (.008,.011,.018)), .006))
    return d*s
def eyes(P, c, s, m='pit', r=.0125):
    """Narrow, deep under the brow, drawn down towards the nose."""
    for k in (-1, 1): bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=lod(10, 5), v_segments=lod(8, 4), radius=r*s); bm.transform(Matrix.Translation(V(c[0]+k*.030*s, c[1]+.0805*s, c[2]-.004*s)) @ Matrix.Rotation(-k*.24, 4, 'Y') @ Matrix.Diagonal((1.45,.9,.58,1))); P.add(m, bm, 'head', 0., solid=True)

# ---------------------------------------------------------------- Og of Bashan
@model(2500)
def og(P):
    """The last of the giants, and old. A mountain with a small tired head set low between the shoulders, an iron crown his hair has grown round, a beard to his girdle."""
    B = P.B; r = random.Random(4); flesh = 'stubble'; T = [(.80,.215,.190,.0),(.92,.238,.222,.020),(1.04,.246,.236,.032),(1.16,.255,.216,.024),(1.28,.290,.196,.010),(1.40,.310,.180,-.010),(1.49,.240,.150,-.015),(1.55,.120,.110,.03)]
    H = (0,.140,1.592); s = .98
    P.carve(flesh, lambda Q: smin(skull(Q, H, s, 1.05, 1.5, 1.1, 1.3, True, 1., .004), rod(Q, (0,.03,1.42), (0,.105,1.550), .100, .066), .04), (-.14,-.12,1.36), (.14,.31,1.74), lod(.0062,.012), 2400, lambda c: two('torso', 'head', smooth(1.44, 1.52, c.z)), 0)
    eyes(P, H, s, 'pupil', .0105)
    for sd in (-1, 1): P.hair('band', [([(sd*x,.232-9*(x-.03)**2*(x>.03)*.35,1.624+.004*k), (sd*(x+.014),.247-.3*k*.01,1.630-.004*k), (sd*(x+.034),.226-.012*k,1.612-.010*k)], .0115) for k, x in enumerate((.012,.026,.040,.054))], 'head', 4)
    for sd, d in SIDES:
        M = lambda Q, sd=sd: (Q[0]*sd, Q[1], Q[2]); lo, hi = ((.17,-.16,.70), (.53,.17,1.62)); a, b = (lo[0], hi[0]) if sd > 0 else (-hi[0], -lo[0])
        P.carve(flesh, lambda Q: smin(limb(M(Q), B, .090, .088, .056, 1.1), fist(M(Q), B, 1.50, .038), .02), (a,lo[1],lo[2]), (b,hi[1],hi[2]), lod(.0078,.013), 2500, arm_(B, d), .3)
        a, b = sorted((sd*.0, sd*.22)); P.carve(flesh, lambda Q: smin(shank(M(Q), 1.42, .105), foot(M(Q), 1, 1.34, .105), .02), (a,-.13,-.01), (b,.22,.62), lod(.0085,.014), 1500, leg_(d), .3)
        for z, w in ((1.005,.094),(.955,.083)): P.ring(IRON, (sd*(B['fore'][0]+.008),-.002,z), w, .009, 'fore'+d, .017)
        P.ring(IRON, (sd*.105,-.012,.150), .070, .010, 'shin'+d, .018)
    # a tunic of wool to the knee, bare at the right breast
    fold_ = lambda Q: round_(Q, [(.44,.285,.255,.0),(.60,.268,.242,.0),(.80,.250,.226,.008),(.95,.250,.234,.022),(1.06,.244,.242,.036),(1.16,.262,.228,.024),(1.28,.282,.200,.0),(1.40,.278,.180,-.012),(1.50,.200,.150,-.01)])-pleats(Q, 17, 1.02, .44, .040, .01, 1.)
    P.carve('dusk', lambda Q: smax(smax(smax(fold_(Q), -(fold_(Q)+.045), .01), .485+.030*np.sin(Q[0]*31)+.02*np.sin(Q[0]*77+1)-Q[2], .01), (Q[2]-1.44)*.7+(Q[0]+.02)*.72, .02), (-.36,-.32,.42), (.36,.34,1.52), lod(.0105,.017), 2100, skirt(.18), .2)
    P.carve(flesh, lambda Q: smin(round_(Q, T), ball((np.abs(Q[0]),Q[1],Q[2]), (.110,.120,1.320), (.125,.075,.085)), .05), (-.31,-.26,1.05), (.31,.30,1.54), lod(.012,.02), 1000, trunk, .2)
    # girdle: a belt of iron plates, as from a door
    for z in (1.010, 1.048): P.ring(IRON, (0,.030,z), (.252,.246), .010, 'body', .013, seg=36)
    for i in range(lod(15, 7)):
        a = i/lod(15, 7)*tau; c = V(sin(a)*.258, .030+cos(a)*.252, 1.029); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.); bm.transform(Matrix.Translation(c) @ Matrix.Rotation(-a, 4, 'Z') @ Matrix.Diagonal((.066,.024,.060 if i else .115,1))); P.solid(IRON, bm, 'body')
    # the mantle, a whole bull's hide once dyed in the colour of his house, trodden to rags at the end
    def mantle(u, v):
        t = u*2-1; w = mix(.315, .400, smooth(0, .8, v))*(1+.05*sin(v*7)); z = mix(1.505-.050*t*t, -.0, v)+.0; back = -.115-.085*(1-t*t)-.050*smooth(0,.12,v)-.105*smooth(.10,.42,v)-.10*smooth(.6,1,v)+.085*abs(t)**3*(1-v*.7); f = .026*smooth(.05,.5,v)*sin(t*13+1.2*sin(v*3))
        if v > .90: z += .035*sin(t*23)*(v-.90)/.1+.02
        return V(t*w, back+f+(.055*(1-v/.10)**2 if v < .10 else 0), max(z, .012))
    P.drape('house', mantle, 30, 26, .014, cape(1.42, 1.02))
    # the fleece on his shoulders: it makes a mountain of him
    L = []
    for q in range(4):
        n = 19-q*2
        for i in range(n):
            a = -2.62+5.24*(i+.5*(q%2))/(n-1+.5*(q%2)); o = V(sin(a), -cos(a), 0); f = (abs(a)/2.62)**2; x, y = o.x*(.150+.088*q), -.02+o.y*(.140+.040*q)+.06*f*(1-q*.1); p = V(x, y, 1.612-.030*q-.060*f*(1-q*.15)-.45*max(0, abs(x)-.24)**1.5); e = V(o.x*(.150+.088*q+.125), y+o.y*.115, p.z-.120-.022*q-.04*r.random()); L.append(([p, p.lerp(e,.42)+V(0,0,.056), e], .050+.010*r.random()))
    P.hair('iris', L, 'torso', 5, flat=.72)
    # the beard: it covers the mouth, falls to the girdle and is bound with iron
    L = []
    for i in range(27):
        a = (i-13)/13; q = 1-abs(a); x0 = a*.080; y0 = .140+.080*math.sqrt(max(0, 1-(a*.92)**2)); z0 = 1.560+.045*abs(a)**1.5; l = .20+.27*q**.8+.03*r.random(); L.append(([(x0,y0,z0), (x0*1.35,y0+.050+.02*q,z0-.07), (x0*1.45,.262+.050*q,z0-l*.55), (x0*(1.2+.3*sin(i*2.4)),.282+.020*q,z0-l)], .021+.007*q))
    for i in range(7): a = (i-3)/3; L.append(([(a*.028,.240,1.560), (a*.050,.256,1.545), (a*.066,.248,1.505), (a*.070,.250,1.455)], .013))
    P.hair('band', L, beard(1.33, 1.52), 6, flat=.8)
    for x in (-1, 0, 1):   # three plaits
        K = [V(x*.060,.300-abs(x)*.02,1.31), V(x*.080,.345-abs(x)*.02,1.20), V(x*.088,.350-abs(x)*.02,1.10), V(x*.085,.345-abs(x)*.02,1.00-.07*(x==0))]; P.horn('band', K, .044, .020, 'torso', 7, .2, .7); P.ring(IRON, K[1], .036, .007, 'torso', .012, seg=12); P.ring(IRON, K[2].lerp(K[3],.5), .025, .006, 'torso', .010, seg=12)
    L = []; hy = .125
    for i in range(24):   # hair, long and thin, under the crown and over it
        a = .95+(tau-1.90)*i/23; o = V(sin(a), cos(a), 0); L.append(([(o.x*.082,hy+o.y*.098,1.660), (o.x*.108,hy-.007+o.y*.118,1.590), (o.x*.150,hy-.05+o.y*.135,1.520), (o.x*(.185+.02*sin(i*3)),hy-.08+o.y*.165,1.430+.03*sin(i*1.7))], .021))
    for i in range(11): a = i/11*tau+.2; o = V(sin(a), cos(a), 0); L.append(([(o.x*.020,hy+o.y*.02,1.724), (o.x*.066,hy+o.y*.080,1.712), (o.x*.108,hy+o.y*.126,1.672), (o.x*.106,hy+o.y*.124,1.632)], .017))
    P.hair('band', L, beard(1.42, 1.53), 5)
    # the crown: a hoop, and what was once nine horns of iron. One is broken, none is like the next
    P.ring(IRON, (0,hy+.002,1.672), (.097,.113), .013, 'head', .026, (-.10,0,0), 30)
    for i in range(9):
        a = i/9*tau; o = V(sin(a), cos(a), 0); h = (.250,.190,.255,.175,.230,.245,.180,.060,.215)[i]; b = V(o.x*.099,hy+.002+o.y*.115,1.672-.010*o.y); t = o.cross(V(0,0,1)); j = (-1)**i
        P.horn(IRON, [b-V(0,0,.02), b+o*.050+V(0,0,h*.36), b+o*.078+t*.012*j+V(0,0,h*.72), b+o*.066+t*.030*j+V(0,0,h)] if h > .1 else [b-V(0,0,.02), b+o*.022+V(0,0,h*.6), b+o*.036+V(0,0,h)], .0245, .003 if h > .1 else .018, 'head', 5, 1., .8)

# ---------------------------------------------------------------- Agag
def agag_(P, shade_):
    """He came delicately: a crown that opens like a lily with the crest of a heron on it, a dark veil in which only the shape of a face stands, long thin arms, and feet that touch the ground with their tips. What is "the ankle" of everybody else is
    the ball of his foot. shade_: one of the two that are only veil. Nobody is in it: no feet, no gold."""
    B = P.B; r = random.Random(7); H = (0,.018,1.668); s = .94; veil = 'lilac'
    T = [(.86,.098,.088,.0),(.95,.108,.094,-.005),(1.06,.092,.078,.0),(1.16,.098,.082,.004),(1.30,.128,.094,.004),(1.40,.138,.086,-.004),(1.46,.105,.070,-.006),(1.52,.052,.052,.0)]
    # the veil: it lies on brow, nose and chin, and is dark there
    C = [(1.38,.120,.108,.014),(1.45,.098,.098,.018),(1.52,.078,.092,.020),(1.60,.080,.096,.018),(1.70,.084,.100,.012),(1.78,.078,.092,.006),(1.82,.050,.060,.0)]
    def head(Q):
        X, Y, Z = Q; d = smin(round_(Q, C), skull(Q, H, s*1.06, 1.25, 1.2, .8, 1.5, False)-.004, .022); front = step(.02, .07, Y); d = d+.012*front*step(1.60, 1.66, Z)*step(1.70, 1.675, Z)*np.exp(-((np.abs(X)-.032)/.018)**2); return d-pleats(Q, 11, 1.58, 1.38, .030, .02, 2.)
    P.carve('dusk' if not shade_ else veil, lambda Q: smax(head(Q), 1.400+.030*np.cos(np.arctan2(Q[0], Q[1])*5)-.05*step(.0, .1, Q[1])-Q[2], .008), (-.17,-.16,1.32), (.17,.18,1.86), lod(.0068,.011), 2200, lambda c: two('torso', 'head', smooth(1.44, 1.56, c.z)), .2)
    # a second veil over the crown of his head, open before the face, blown back
    def shawl(u, v):
        k = u*2-1; a = k*mix(1.95, 2.55, smooth(.0,.5,v)); R_ = mix(.096, .235, v**1.4); return V(sin(a)*R_, -.004-cos(a)*(R_+.022)-.26*v*v*(1-.5*k*k)+.016*sin(k*14)*v, mix(1.765, 1.20, v)+.05*k*k*v-.012*sin(k*9+1)*v)
    P.drape(veil, shawl, 20, 12, .006, lambda c: two('cape' if c.z < 1.42 else 'torso', 'torso' if c.z < 1.42 else 'head', smooth(1.18, 1.42, c.z) if c.z < 1.42 else smooth(1.42, 1.58, c.z)), .1)
    if not shade_:
        F = [(1.745,.090,.104),(1.775,.084,.098),(1.84,.090,.103),(1.91,.110,.120),(1.955,.138,.144)]; bm = bmesh.new(); n = lod(28, 12); G = [[bm.verts.new((sin(i/n*tau)*a*(1+.045*(i%2)*(z > 1.75)), .006-.10*(z-1.74)+cos(i/n*tau)*b*(1+.045*(i%2)*(z > 1.75)), z+.020*(i%2)*(z > 1.93)-.18*(cos(i/n*tau))*0)) for i in range(n)] for z, a, b in F+[(1.90,.085,.095),(1.84,.02,.02)]]
        for x, y in zip(G, G[1:]): [bm.faces.new((x[i], x[(i+1)%n], y[(i+1)%n], y[i])) for i in range(n)]
        bm.faces.new(G[-1]); P.solid('gild', bm, 'head', 1., 80); P.ring('house', (0,.006,1.758), (.090,.105), .008, 'head', .014, (0,0,0), 26)
        for i in range(lod(11, 0)): a = (i-5)*.23; P.ring('gild', (sin(a)*.098,.012+cos(a)*.113,1.722-.014*(i%2)), .0095, .0035, 'head', .0095, (0,0,-a), 6, 4)
    for i in range(5 if not shade_ else 3):   # plumes: the crest of a heron
        a = (i-(2 if not shade_ else 1))*.34; l = 1-.13*abs(i-2) if not shade_ else .75; top = 1.90 if not shade_ else 1.79
        def plume(u, v, a=a, l=l, i=i):
            k = u*2-1; w = .026*sin(pi*min(1, .14+v*.88))**.7*(1+.12*sin(v*40)); back = .06-.62*l*v**1.35; z = top+.46*l*sin(min(1, v*1.12)*pi*.62)-.10*v*v; return V(sin(a)*(.03+.50*l*v)+k*w*cos(a), back-abs(k)*.004-k*w*sin(a), z-abs(k)*.010)
        P.drape('house' if i % 2 == 0 else veil, plume, 2, 16, .006, 'head', .1)
    # a bodice wound tight, bare shoulders under gauze
    P.carve('house', lambda Q: smin(round_(Q, T), rod((np.abs(Q[0]),Q[1],Q[2]), (.05,0,1.455), (.150,0,1.440), .040, .040), .04)-.0045*np.sin((Q[2]+Q[0]*.5)*105), (-.22,-.13,.84), (.22,.13,1.54), lod(.0085,.013), 1500, trunk, .2)
    for sd, d in SIDES:
        M = lambda Q, sd=sd: (Q[0]*sd, Q[1], Q[2]); a, b = sorted((sd*.10, sd*.27))
        P.carve('lip' if not shade_ else veil, lambda Q: smin(smin(rod(M(Q), B['arm'], B['fore'], .040, .028), rod(M(Q), B['fore'], (B['hand'][0],.004,.885), .029, .019), .015), fist(M(Q), B, .86, .017), .012), (a,-.06,.72), (b,.13,1.50), lod(.0058,.011), 1500, arm_(B, d), .1)
        if not shade_:
            for z, w in ((1.40,.043),(1.375,.043),(1.105,.032),(.930,.024),(.912,.024),(.894,.024)): P.ring('gild', (sd*mix(B['arm'][0], B['fore'][0], min(1,(1.44-z)/.29)),0,z), w, .0045, 'arm'+d if z > 1.2 else 'fore'+d, .008, seg=14)
            for i in range(lod(3, 0)): P.ring('gild', (sd*(B['hand'][0]-.004),.045+(1.5-i)*.021,.818), .0135, .0030, 'fore'+d, .005, (1.57,0,0), 8, 4)
            # legs of a wader: the heel never comes down
            a, b = sorted((sd*.03, sd*.17)); P.carve('lip', lambda Q: smin(smin(rod(M(Q), (.075,0,.90), (.098,.012,.52), .062, .036), rod(M(Q), (.098,.008,.50), (.100,-.045,.225), .034, .021), .02), smin(ball(M(Q), (.099,-.034,.40), (.032,.034,.090)), curve(M(Q), [(.100,-.045,.225),(.100,.012,.120),(.100,.055,.045),(.100,.080,.012)], [.025,.026,.024,.013]), .02), .02), (a,-.12,-.01), (b,.14,.95), lod(.0075,.012), 1100, lambda c, d=d: two('foot'+d, 'shin'+d, smooth(.10, .20, c.z)) if c.z < .3 else two('shin'+d, 'leg'+d, smooth(.46, .58, c.z)), .1)
            for z, w in ((.255,.026),(.238,.026),(.56,.040)): P.ring('gild', (sd*.10,-.036 if z < .3 else .010,z), w, .0050, 'shin'+d if z < .5 else 'leg'+d, .009, seg=14)
        # a wing of gauze behind each arm: raised, it hangs
        def sleeve(u, v, sd=sd): z = mix(1.43, .895, u); w = .030+.42*(u**1.3)*(1+.10*sin(u*17)); x = mix(B['arm'][0], B['hand'][0], u); return V(sd*(x+.012+.035*v*sin(u*21+v*2)), -.018-w*v, z-.22*u*v+.02*sin(v*5))
        P.drape(veil, sleeve, 14, 8, .006, arm_(B, d), .1)
    # the skirt: seven long tongues of cloth, open in front, that end in the air behind him
    for i in range(7):
        a0 = -2.45+4.9*i/6
        def tongue(u, v, a0=a0, i=i):
            k = (u*2-1); w = mix(.42, .30 if v < .75 else .30*(1-((v-.75)/.25)**2*.96), v); a = a0+k*w; R = .100+.215*v**1.25+.012*(i % 2)+.014*sin(k*5+v*4+i); back = .5-.5*cos(a); lo = mix(.36, .045, back)+.05*(i % 2); return V(sin(a+pi)*0+sin(a)*R*(1.02), -cos(a)*0+(-.005-cos(a)*R*(.92+.35*v*back)) if False else (-.005+cos(a+pi)*-1*0)+(-cos(a)*-1*0)-cos(a-pi)*0+(cos(pi-a)*R*(.90+.45*v*back)), mix(1.075, lo, v))
        P.drape(veil if i % 2 == 0 else 'house', tongue, 5, 12, .006, skirt(.12), .1)
    if not shade_: P.ring('gild', (0,0,1.070), (.100,.088), .007, 'torso', .013, seg=28)
    for sd in (-1, 1):   # two streamers from the shoulders
        P.drape(veil, lambda u, v, sd=sd: V(sd*(.115+.10*v)+(u-.5)*(.10+.05*v), -.070-.26*v-.020*sin(v*9+u*3), 1.455-1.12*v+.05*sin(v*8+sd)), 4, 16, .006, cape(1.44, 1.10), .1)
@model(2500)
def agag(P): agag_(P, False)
@model(1200)
def agag_shade(P): agag_(P, True)

# ---------------------------------------------------------------- Nimrod
@model(2500)
def nimrod(P):
    """A mighty hunter: antlers, the mane of a lion over his shoulders and down his back, hides, and arms made for one thing."""
    B = P.B; r = random.Random(12); flesh = 'stubble'; H = (0,.050,1.648); s = 1.0
    T = [(.84,.165,.135,.0),(.95,.168,.138,.004),(1.06,.152,.124,.008),(1.18,.172,.130,.008),(1.32,.222,.140,.006),(1.42,.230,.124,-.004),(1.50,.150,.095,-.004),(1.56,.075,.075,.010)]
    P.carve(flesh, lambda Q: smin(skull(Q, H, s, 1.15, 1.35, 1.0, 1.1), rod(Q, (0,.0,1.46), (0,.025,1.60), .070, .060), .03), (-.11,-.09,1.42), (.11,.19,1.80), lod(.0058,.011), 2400, lambda c: two('torso', 'head', smooth(1.50, 1.58, c.z)), 0); eyes(P, H, s, 'pupil', .0105)
    P.carve(flesh, lambda Q: smin(smin(round_(Q, T), ball((np.abs(Q[0]),Q[1],Q[2]), (.100,.092,1.345), (.105,.055,.070)), .04), ball((np.abs(Q[0]),Q[1],Q[2]), (.045,.108,1.16), (.040,.030,.085)), .025), (-.26,-.17,1.02), (.26,.18,1.58), lod(.010,.017), 1400, trunk, .2)
    for sd, d in SIDES:
        M = lambda Q, sd=sd: (Q[0]*sd, Q[1], Q[2]); a, b = sorted((sd*.14, sd*.39)); P.carve(flesh, lambda Q: smin(limb(M(Q), B, .070, .060, .038), fist(M(Q), B, 1.12, .022), .015), (a,-.12,.71), (b,.14,1.58), lod(.0072,.012), 1800, arm_(B, d), .3)
        a, b = sorted((sd*.0, sd*.20)); P.carve(flesh, lambda Q: smin(shank(M(Q), 1.12, .10, .10), foot(M(Q), 1, 1.08), .02), (a,-.12,-.01), (b,.20,.88), lod(.0085,.013), 1300, leg_(d), .3)
        P.ring('leather', (sd*(B['fore'][0]+.004),.0,.985), .050, .012, 'fore'+d, .075, seg=14, k=6)   # the string would flay him otherwise
        L = [];
        for q in range(2):   # boots of fur
            for i in range(11): a = (i+.5*q)/11*tau; o = V(sin(a), cos(a), 0); L.append(([(sd*.10+o.x*.050,-.012+o.y*.052,.41-.10*q), (sd*.10+o.x*.082,-.014+o.y*.086,.36-.10*q), (sd*.10+o.x*.074,-.014+o.y*.080,.255-.10*q)], .024))
        P.hair('iris', L, 'shin'+d, 4)
        P.ring('house', (sd*.10,-.012,.300), .078, .008, 'shin'+d, .012, seg=12, k=4)
    # a kilt of hides, one over the other, and the skin of a great cat hanging from the girdle
    k_ = lambda Q: round_(Q, [(.52,.232,.200,.0),(.70,.205,.178,.0),(.90,.182,.152,.002),(1.00,.172,.142,.006),(1.09,.158,.130,.008)])-pleats(Q, 11, 1.0, .52, .036, .0, .4)
    P.carve('fawn', lambda Q: smax(smax(k_(Q), -(k_(Q)+.03), .01), .575+.06*np.abs(np.sin(np.arctan2(Q[0], Q[1])*4.5))**.7+.10*step(-.05, .1, Q[1])*np.abs(Q[0])/.2-Q[2], .01), (-.27,-.24,.52), (.27,.24,1.12), lod(.0095,.015), 1900, skirt(.14), .2)
    P.ring('house', (0,.006,1.055), (.160,.132), .013, 'body', .030, seg=28); P.ring('gild', (0,.145,1.055), .030, .008, 'body', .020, (1.57,0,0), 12)
    P.drape('house', lambda u, v: V((u-.5)*(.13+.03*v)+.02*sin(v*6), .150+.050*v+.010*sin(u*7+v*5), 1.05-.52*v+.05*(v > .9)*sin(u*9)), 5, 10, .007, skirt(.14))
    # the mane: thick at the neck, over both shoulders, to the small of his back
    L = []
    for q in range(5):
        n = 17-q
        for i in range(n):
            a = -2.5+5.0*(i+.5*(q%2))/(n-1+.5*(q%2)); o = V(sin(a), -cos(a), 0); f = (abs(a)/2.5)**2; p = V(o.x*(.105+.055*q), -.01+o.y*(.105+.022*q)+.035*f, 1.605-.040*q-.050*f*(1+.2*q)); l = (.150+.055*q*(1-.6*f))*(1+.25*r.random()); e = V(p.x+o.x*.085, p.y+o.y*.080, p.z-l); L.append(([p, p.lerp(e,.40)+V(o.x*.030,o.y*.03,.030), e], .038+.008*r.random()))
    for i in range(15): a = .95+(tau-1.9)*i/14; o = V(sin(a), cos(a), 0); L.append(([(o.x*.060,.035+o.y*.065,1.758), (o.x*.110,.030+o.y*.125,1.715), (o.x*.150,.015+o.y*.155,1.620), (o.x*.155,.0+o.y*.165,1.520)], .034))
    P.hair('iris', [q for i, q in enumerate(L) if i%3 != 1], beard(1.52, 1.62), 5, flat=.75); P.hair('tawny', [q for i, q in enumerate(L) if i%3 == 1], beard(1.52, 1.62), 5, flat=.75)
    P.drape('fawn', lambda u, v: V((u*2-1)*mix(.215,.125,v)*(1 if v < .85 else 1-(v-.85)*3), -.135-.045*v-.03*(1-(u*2-1)**2), 1.45-.62*v), 8, 10, .020, cape(1.42, 1.10)); P.horn('fawn', [(0,-.17,.86),(.02,-.21,.62),(-.03,-.20,.40),(.02,-.24,.24)], .016, .012, 'cape', 6); P.hair('iris', [([(.02,-.24,.27),(.02+.03*sin(k),-.25+.03*cos(k),.20),(.02,-.25,.10)], .024) for k in range(5)], 'cape')
    L = []   # beard: short, thick, dark
    for i in range(23): a = (i-11)/11; x0 = a*.076; y0 = .050+.082*math.sqrt(max(0, 1-(a*.93)**2)); z0 = 1.612+.052*abs(a)**1.6; l = .120*(1-.45*abs(a)); L.append(([(x0,y0,z0), (x0*1.25,y0+.022,z0-l*.4), (x0*.9,y0+.022,z0-l)], .017))
    for i in range(5): a = (i-2)/2; L.append(([(a*.020,.150,1.618), (a*.040,.158,1.604), (a*.052,.145,1.570)], .011))
    P.hair('iris', L, 'head', 5)
    # antlers on a band of gold
    P.ring('gild', (0,.040,1.728), (.086,.104), .008, 'head', .013, (-.10,0,0), 26)
    for sd in (-1, 1):
        K = [V(sd*x, y, z) for x, y, z in ((.050,.045,1.725),(.120,.030,1.815),(.225,-.010,1.885),(.325,-.030,1.985),(.355,-.015,2.105),(.320,.020,2.215))]; P.horn('twig', K, .030, .006, 'head', 7, 1., .8, .12)
        for i, (dx, dy, dz) in ((1,(.020,.120,.085)),(2,(-.030,.075,.150)),(3,(.115,.040,.075)),(3,(-.055,.02,.130)),(4,(.095,.030,.085))): b = K[i]; e = b+V(sd*dx,dy,dz); P.horn('twig', [b, b.lerp(e,.5)+V(0,.012,-.012), e], .0195, .004, 'head', 6, 1., .8)
    # the quiver: spears that others would throw by hand
    P.horn('leather', [(.13,-.265,1.02),(.02,-.262,1.25),(-.12,-.245,1.52)], .062, .070, 'torso', 10, 1.); P.ring('gild', (-.105,-.247,1.495), .072, .008, 'torso', .012, (.10,-.44,0), 14); P.ring('gild', (.105,-.265,1.07), .066, .008, 'torso', .012, (.10,-.44,0), 14)
    P.ring('leather', (.012,.004,1.33), (.262,.165), .010, 'torso', .022, (0,.86,0), 24, 4)
    for i in range(6):
        a = i/6*tau; o = V(cos(a)*.036, sin(a)*.036, 0); b = V(-.115,-.244,1.50)+o; e = b+V(-.125,.010,.235+.03*sin(i*2.6))+o*.7; P.horn('twig', [b, e], .0075, .0070, 'torso', 4)
        for k in range(3): q = k/3*tau+i; n = V(cos(q), sin(q), .0); P.solid('house', plane_([e-(e-b)*.02, e-(e-b)*.02+n*.030-V(-.02,0,.04), e-(e-b)*.42+n*.026, e-(e-b)*.52]), 'torso', 0)

# ---------------------------------------------------------------- Tubal-cain
@model(2500)
def tubal(P):
    """An instructer of every artificer: he is mostly arms. His right side went into the fire once and came out of it."""
    B = P.B; r = random.Random(3); flesh, burnt = 'stubble', 'iris'; H = (0,.110,1.612); s = 1.02
    T = [(.80,.190,.170,.0),(.95,.205,.190,.012),(1.08,.215,.196,.020),(1.20,.240,.190,.014),(1.32,.285,.180,.004),(1.42,.290,.160,-.012),(1.50,.215,.130,-.010),(1.56,.105,.100,.03)]
    head = lambda Q: smin(skull(Q, H, s, 1.3, 1.7, 1.25, 1.2, True, .6), rod(Q, (0,.02,1.44), (0,.085,1.57), .105, .080), .04); body = lambda Q: smin(round_(Q, T), ball((np.abs(Q[0]),Q[1],Q[2]), (.115,.105,1.340), (.130,.070,.085)), .05); seam = lambda Q: Q[0]-.012-.016*np.sin(Q[2]*55+1)-.010*np.sin(Q[2]*131)
    for m, sg in ((flesh, 1), (burnt, -1)):
        P.carve(m, lambda Q: smax(head(Q)+(.0035*np.sin(Q[2]*170+Q[1]*90)*np.sin(Q[1]*150) if sg < 0 else 0), sg*seam(Q), .002), (-.15,-.12,1.40), (.15,.27,1.77), lod(.0060,.011), 1500, lambda c: two('torso', 'head', smooth(1.46, 1.54, c.z)), 0)
        P.carve(m, lambda Q: smax(body(Q)+(.004*np.sin(Q[2]*90+Q[0]*60)*np.sin(Q[0]*80) if sg < 0 else 0), sg*seam(Q), .003), (-.33,-.22,1.02), (.33,.24,1.58), lod(.011,.018), 800, trunk, .2)
    eyes(P, H, s, 'pupil', .0110)
    for sd, d in SIDES:
        M = lambda Q, sd=sd: (Q[0]*sd, Q[1], Q[2]); a, b = sorted((sd*.16, sd*.55)); m = burnt if sd > 0 else flesh
        P.carve(m, lambda Q: smin(limb(M(Q), B, .118, .108, .066, 1.12), fist(M(Q), B, 1.62, .034), .02)+(.0035*np.sin(Q[2]*100+Q[1]*70)*np.sin(Q[1]*95+1) if sd > 0 else 0), (a,-.18,.69), (b,.18,1.66), lod(.0088,.014), 2100, arm_(B, d), .3)
        a, b = sorted((sd*.0, sd*.23)); P.carve('pit', lambda Q: smin(shank(M(Q), 1.45, .11, .11), smin(rod(M(Q), (.11,-.03,.055), (.122,.135,.050), .066, .058), rod(M(Q), (.11,-.012,.09), (.11,-.012,.30), .070, .078), .03), .02), (a,-.13,-.01), (b,.23,.86), lod(.0100,.015), 900, leg_(d), .4)
        for z, w in ((.985,.100),(.935,.088),(.885,.078)): P.ring('pit', (sd*(B['fore'][0]+.006),.002,z), w, .010, 'fore'+d, .019, seg=16)
    # fire is still in the arm
    for K in ([(.44,.085,1.42),(.47,.098,1.33),(.445,.108,1.26),(.47,.092,1.19)], [(.475,.045,1.40),(.488,.060,1.32),(.478,.075,1.27)], [(.30,.115,1.47),(.36,.132,1.40),(.40,.118,1.34)], [(.46,.095,1.08),(.445,.105,1.03),(.462,.088,.99)]): P.horn('glow', K, .0085, .003, 'armR' if K[-1][2] > 1.15 else 'foreR', 4, 0.)
    # apron, from the breast to the shins, scorched at the hem; straps cross on his back
    def apron(u, v):
        k = u*2-1; z = mix(1.36, .30, v); w = mix(.150, .235, smooth(0,.25,v))*(1 if v < .9 else 1-.10*sin(k*17)*(v-.9)*10); a = k*mix(.75, 1.25, smooth(0,.3,v)); y = .012+cos(a)*(np.interp(z, [q[0] for q in T], [q[2] for q in T])+.020)+.055*max(0,.95-z)*1.6+.014*sin(k*9)*smooth(.35,1,v); return V(sin(a)*w/max(sin(mix(.75,1.25,smooth(0,.3,v))),.1)*1.02, y, z+(.04*sin(k*11)*(v-.9)/.1 if v > .9 else 0))
    P.drape('wool', apron, 16, 20, .016, skirt(.20), .5)
    k_ = lambda Q: round_(Q, [(.46,.262,.236,-.01),(.70,.235,.215,-.005),(.92,.214,.200,.010),(1.05,.222,.206,.018)])-pleats(Q, 13, 1.0, .46, .040, .0, .2)
    P.carve('house', lambda Q: smax(smax(smax(k_(Q), -(k_(Q)+.03), .01), .50+.02*np.sin(Q[0]*50)-Q[2], .01), Q[1]-.11, .02), (-.31,-.28,.46), (.31,.16,1.07), lod(.0105,.016), 1300, skirt(.20), .2)
    P.ring('pit', (0,.018,1.045), (.224,.210), .012, 'body', .032, seg=30)
    for sd in (-1, 1): P.drape('leather', lambda u, v, sd=sd: (lambda x, z: V(x+(u-.5)*.050, (1 if v < .42 else -1)*(np.interp(z, [q[0] for q in T], [q[2] for q in T])*math.sqrt(max(.04, 1-(x/np.interp(z, [q[0] for q in T], [q[1] for q in T]))**2))+.016)*(1 if abs(v-.42) > .05 else abs(v-.42)/.05), z))(sd*mix(.13, .15 if v < .42 else -.11, v if v < .42 else (v-.42)/.58), mix(1.35, 1.512, sin(min(v/.42,1)*pi/2)) if v < .42 else mix(1.512, 1.06, (v-.42)/.58)), 2, 20, .012, 'torso', .4)
    # the beard, in two horns, and sparks that have lodged in it
    L = []; S = []
    for i in range(29):
        a = (i-14)/14; q = 1-abs(a); x0 = a*.086; y0 = .110+.084*math.sqrt(max(0, 1-(a*.93)**2)); z0 = 1.575+.050*abs(a)**1.6; sg = 1 if a > 0 else -1; l = .15+.15*q+.03*r.random(); K = [V(x0,y0,z0), V(x0*1.4+sg*.012,y0+.045,z0-l*.35), V(x0*1.5+sg*.050,y0+.080,z0-l*.75), V(x0*1.2+sg*.085,y0+.115,z0-l*.98)]; L.append((K, .023)); S += [K[2], K[1].lerp(K[2],.5), K[3]] if i % 2 else [K[3]]
    for i in range(7): a = (i-3)/3; L.append(([(a*.026,.212,1.582), (a*.054,.226,1.566), (a*.085,.212,1.520)], .015))
    P.hair('pupil', L, beard(1.36, 1.54), 5, flat=.8)
    bm = bmesh.new()
    for p in S[:lod(26, 8)]: bmesh.ops.create_icosphere(bm, subdivisions=0 if False else 1, radius=.0080+.0060*r.random(), matrix=Matrix.Translation(p+V(r.uniform(-.012,.012), .017, r.uniform(-.01,.01))))
    P.add('glow', bm, beard(1.36, 1.54), 0)
    for sd in (-1, 1): P.hair('pupil', [([(sd*x,.196-.35*x*x*9,1.655+.004*k), (sd*(x+.018),.206-.4*x*x*9,1.668+.004*k), (sd*(x+.034),.190-.5*x*x*9,1.658)], .010) for k, x in enumerate((.018,.034,.050))], 'head', 4)
    # tongs over the back, a second hammer and nails at the girdle
    for sg in (-1, 1): P.horn('pit', [(sg*.20,-.215,.98),(sg*.09,-.225,1.22),(0,-.222,1.40),(-sg*.060,-.215,1.48),(-sg*.085,-.21,1.57),(-sg*.030,-.21,1.65)], .017, .014, 'torso', 6)
    P.ring('pit', (0,-.232,1.40), .030, .010, 'torso', .012, (1.57,0,0), 10)
    P.horn('leather', [(-.255,.02,1.02),(-.275,.03,.74)], .015, .013, two_('body','legL',.4), 5); P.solid('pit', box_(V(-.258,.022,1.03), (.060,.120,.060)), 'body')

def two_(a, b, w): return lambda c: (a, b, w)
def plane_(Q): bm = bmesh.new(); bm.faces.new([bm.verts.new(q) for q in Q]); return bm
def box_(c, s, rot=(0,0,0), taper=1.):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.)
    for v in bm.verts: v.co = V(v.co.x*s[0]*(taper if v.co.z > 0 else 1), v.co.y*s[1]*(taper if v.co.z > 0 else 1), v.co.z*s[2])
    bm.transform(Matrix.Translation(c) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')); return bm

# ---------------------------------------------------------------- the four that are bound
def icon(P, c, s):
    """The face of an angel: an egg, a long thin nose out of two high brows, and nothing where a mouth would be."""
    q = [(p-o)/s for p, o in zip(P, c)]; m = (np.abs(q[0]), q[1], q[2]); d = smin(ball(q, (0,-.006,.034), (.074,.092,.094)), ball(q, (0,.024,-.045), (.045,.064,.088)), .05); d = smax(d, -ball(m, (.034,.108,.000), (.026,.026,.022)), .012)
    d = smin(d, curve(m, [(.004,.094,-.004),(.014,.094,.028),(.036,.084,.038),(.058,.062,.024)], [.0060,.0065,.0060,.0040]), .006); return smin(d, rod(q, (0,.088,.020), (0,.106,-.046), .0065, .0090), .010)*s
def angel_(P, robe, over, cut=.0, wide=1., girdle='gild', hair_='band', curl=0, sleeves=.13):
    """Brass where there is flesh, eyes that are only light and never shut, no mouth. A robe to the ground of which every fold falls straight."""
    B = P.B; H = (0,.018,B['head'][2]+.088); s = .98; brass = 'gild'; T = [(.98,.120*wide,.098,.0),(1.06,.112*wide,.092,.0),(1.18,.130*wide,.104,.004),(1.32,.168*wide,.116,.004),(1.42,.172*wide,.104,-.004),(1.49,.110*wide,.080,-.004),(1.54,.055,.058,.004)]
    P.carve(brass, lambda Q: smin(icon(Q, H, s), rod(Q, (0,-.012,1.46), (0,-.014,H[2]-.04), .043, .036), .014), (-.10,-.10,1.44), (.10,.16,H[2]+.14), lod(.0056,.010), 1700, lambda c: two('torso', 'head', smooth(1.48, 1.55, c.z)), 0)
    for k in (-1, 1): bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=lod(12, 6), v_segments=lod(8, 4), radius=1.); bm.transform(Matrix.Translation(V(k*.0335*s, H[1]+.0800*s, H[2]+.001)) @ Matrix.Rotation(k*.38, 4, 'Z').inverted() @ Matrix.Diagonal((.0190,.010,.0125,1))); P.add('holy', bm, 'head', 0., solid=True); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=lod(12, 6), v_segments=lod(8, 4), radius=1.); bm.transform(Matrix.Translation(V(k*.0345*s, H[1]+.0765*s, H[2]+.001)) @ Matrix.Rotation(k*.38, 4, 'Z').inverted() @ Matrix.Diagonal((.0270,.0100,.0185,1))); P.add('pit', bm, 'head', 0., solid=True)
    n = 15; g = lambda Q: round_(Q, [(-.02,.215*wide,.200,-.01),(.25,.190*wide,.176,-.006),(.60,.158*wide,.142,.0),(.90,.134*wide,.114,.0)]+[(z,a+.012,b+.012,m) for z, a, b, m in T[1:-1]])-pleats(Q, n, 1.02, .0, .036, .0, .3)+.0022*np.cos(np.arctan2(Q[0], Q[1])*n)*step(1.02, 1.20, Q[2])
    P.carve(robe, lambda Q: smax(smax(g(Q), -(g(Q)+.03), .01), cut+.018*np.sin(np.arctan2(Q[0], Q[1])*n)-Q[2], .008), (-.32*wide,-.30,-.03), (.32*wide,.28,1.52), lod(.0105,.017), 2300, skirt(.16), .1)
    for sd, d in SIDES:
        M = lambda Q, sd=sd: (Q[0]*sd, Q[1], Q[2]); a, b = sorted((sd*.10, sd*.46)); hz = B['hand']
        P.carve(brass, lambda Q: smin(rod(M(Q), (mix(B['fore'][0],hz[0],.3),0,1.05), (hz[0],.004,.885), .036, .025), fist(M(Q), B, 1.0, .017), .012), (a,-.08,.72), (b,.14,1.10), lod(.0060,.011), 800, arm_(B, d), .1)
        def sl(Q):   # a sleeve that opens like a bell
            X, Y, Z = M(Q); d_ = smin(rod((X,Y,Z), B['arm'], B['fore'], .068*wide, .060), rod((X,Y,Z), B['fore'], (hz[0],-.012,.93), .060, sleeves*.72), .03); return smax(smax(d_+.004*np.sin(Z*60+X*25), -smax(d_+.012, Z-1.03, .01), .006), .925-.35*np.clip(-Y, 0, .2)-Z, .008)
        P.carve(robe, sl, (a,-.17,.82), (b,.16,1.53), lod(.0088,.014), 750, arm_(B, d), .1)
        if not FAR: P.ring(girdle, (sd*hz[0],.004,.905), .032, .006, 'fore'+d, .016, seg=16)
    # over it a stole, crossed on the breast, that falls before and behind to the hem
    for y in (1, -1): P.drape(over, lambda u, v, y=y: (lambda z, k: V(k*mix(.055,.085,v)*wide, y*(np.interp(z, [-.02,.25,.60,.90,1.06,1.18,1.32,1.42,1.49], [.232,.206,.172,.142,.118,.128,.138,.126,.100])+.010*sin(k*3+v*6)+.012), z))(mix(1.485, cut+.13, v)-.035*abs(u*2-1), u*2-1), 4, 18, .010, skirt(.16), .1)
    P.ring(girdle, (0,.002,1.055), (.128*wide,.110), .009, 'torso', .020, seg=28); P.ring(girdle, (0,-.002,1.478), (.118*wide,.094), .010, 'torso', .014, (.06,0,0), 26)
    L = []   # hair of small tight locks, all combed one way
    for q in range(4):
        n_ = (15,13,10,6)[q]
        for i in range(n_):
            a = (.80 if q < 2 else .2)+(tau-(1.60 if q < 2 else .4))*i/(n_-1); o = V(sin(a), cos(a), 0); ph = (.15,.55,.95,1.30)[q]; c = V(0,H[1]-.012,H[2]+.028); p = c+V(o.x*.079*cos(ph), o.y*.097*cos(ph), .096*sin(ph)); L.append(([p-V(0,0,.0), p+o*.022+V(0,-.012 if not curl else 0,-.010+.045*curl), p+o*(.026+.012*curl)+V(0,-.022,-.062+.200*curl)], .021))
    P.hair(hair_, L, 'head', 5, flat=.8)
@model(2000)
def angel_mill(P): angel_(P, 'cloth', 'ash', wide=1.28, girdle='gild')
@model(2000)
def angel_sword(P): angel_(P, 'lilac', 'cloth', wide=.90)
@model(2000)
def angel_camp(P): angel_(P, 'cloth2', 'dawn', cut=.50, wide=1.02)
@model(2000)
def angel_altar(P): angel_(P, 'dawn', 'sail', wide=.94, hair_='sail', curl=1)

def quill(bm, p, d, up, l, w, bend=0., k=4):
    """One feather: a blade with a spine, `l` long, that hangs from p along d."""
    d = d.normalized(); x = d.cross(up).normalized(); n = x.cross(d); k = lod(k, 2); R = []
    for i in range(k+1): t = i/k; c = p+d*l*t+x*bend*l*t*t-n*.05*l*t*t; q = w*(.55+.75*t)*(1-t**5*.92) if t < 1 else w*.10; R.append([bm.verts.new(v) for v in (c-x*q, c+n*(.010+.10*q), c+x*q*.8, c-n*.006)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%4], b[(i+1)%4], b[i])) for i in range(4)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
def wings(T, bone, a0, a1, L0, L1, w, slots, n=15, bend=.10, part=True, y=-.10, only=(-1, 1)):
    """A pair, the place between the shoulder blades at the origin. bone: how the arm of it runs, out and up. a0, a1: which way the first and the last quill hang, 0 is out and -90 is down."""
    M = T.M; K = smoothed([V(*q) for q in bone], 6); f = lambda u: K[int(u*(len(K)-1)+.5)]
    for sd in only:
        sl = slots if isinstance(slots, list) else slots[sd]; S = lambda q: V(q.x*sd, q.y, q.z)
        if part: M.part('left' if sd < 0 else 'right', (0,0,0))
        for q, k in enumerate((1., .62, .36)[:lod(3, 2)]):
            bm = bmesh.new(); m = n if q == 0 else n+2*q; m = lod(m, max(5, m//3))
            for i in range(m):
                u = (i+.5*(q%2))/(m-1+.5*(q%2)); a = math.radians(mix(a0, a1, u**1.15)); p = f(u); d = V(cos(a), y*.4, sin(a)); quill(bm, S(p+V(0,.022*q-.0,0)), S(d), V(0,1,0), mix(L0, L1, u**.8)*k*(1+.04*sin(i*2.1)), w*(1.0 if q == 0 else .85)*lod(1, 2.4), -bend*sd, 4 if q == 0 else 3)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, sl[q], (0,0,0), (0,0,0), 0, smooth=True)
        M.tube(sl[2], [S(q+V(0,.02,.0)) for q in K[::lod(2, 4)]], .050, lod(7, 4), .022)
SPREAD = dict(mill=dict(bone=[(.06,-.06,.0),(.42,-.22,.34),(.98,-.20,.52),(1.42,-.12,.46)], a0=-92, a1=-34, L0=1.05, L1=1.20, w=.115, n=12), sword=dict(bone=[(.05,-.06,.0),(.22,-.20,.62),(.62,-.20,1.30),(1.02,-.12,1.62)], a0=-90, a1=62, L0=1.30, L1=1.55, w=.066, n=18, bend=.0),
    camp=dict(bone=[(.05,-.06,.0),(.50,-.26,.40),(1.20,-.30,.62),(1.80,-.20,.44)], a0=-100, a1=-8, L0=.90, L1=1.50, w=.090, n=16, bend=.16), altar=dict(bone=[(.05,-.06,.0),(.34,-.20,.18),(.66,-.22,.62),(.78,-.16,1.10)], a0=-60, a1=96, L0=.80, L1=1.50, w=.075, n=17, bend=-.18))
SHUT = dict(mill=dict(bone=[(.06,-.08,.0),(.26,-.22,.24),(.42,-.22,.30),(.52,-.10,.10)], a0=-96, a1=-86, L0=1.20, L1=1.15, w=.110, n=9), sword=dict(bone=[(.05,-.08,.0),(.12,-.22,.55),(.22,-.22,.86),(.32,-.12,.62)], a0=-92, a1=-90, L0=1.70, L1=1.80, w=.055, n=10, bend=.0),
    camp=dict(bone=[(.05,-.08,.0),(.22,-.24,.30),(.36,-.24,.36),(.46,-.10,.14)], a0=-98, a1=-78, L0=1.10, L1=1.30, w=.085, n=10), altar=dict(bone=[(.05,-.08,.0),(.22,-.24,.10),(.40,-.20,.02),(.50,-.08,-.22)], a0=-96, a1=-70, L0=.95, L1=1.05, w=.072, n=11, bend=.16))
FEATHERS = dict(mill=['marble','stone','marble'], sword=['white','lilac','white'], camp={-1: ['cloth2','cloth','cloth2'], 1: ['sail','dawn','sail']}, altar=['sail','dawn','gild'])
def pair(name, tab, tail):
    def f(T): wings(T, slots=FEATHERS[name], **tab[name])
    f.__name__ = 'angel_'+name+tail; f.__annotations__ = {}; f.thing = True; model(500)(f)

# ---------------------------------------------------------------- what they hold, in true metres
class Thing:
    """A thing of its own: no joints. Parts that move are objects of their own."""
    def __init__(s, name): from kit import Model; s.M = Model(name); s.M.fine = 9; s.M.floor = .35; s.name = name
    def done(s): os.makedirs(OUT, exist_ok=True); s.M.export(OUT); return measure(os.path.join(OUT, s.name+'.glb'))
def along(prof): return [(r, z) for r, z in prof]
@model(500)
def og_post(T):
    """The bedpost, as torn out: the grip is thin, what strikes is its foot, and a piece of the frame still hangs on it. Two hands: the left one .75 m behind the right."""
    M = T.M; seg = lod(10, 6); rot = (-90,0,0)
    M.lathe('dark', (0,-1.12,0), [(.001,0),(.075,.01),(.10,.07),(.062,.15),(.075,.22),(.075,.30),(.078,1.30),(.092,1.46),(.170,1.52),(.170,1.62),(.095,1.70),(.120,1.80),(.120,2.02),(.215,2.10),(.245,2.18),(.215,2.26),(.120,2.34),(.110,2.46),(.150,2.56),(.001,2.57)], seg, rot)
    M.box('dark', (0,1.68,0), (.50,.50,.50), bevel=.045, rot=(0,0,0)); M.lathe('dark', (0,1.90,0), [(.17,0),(.21,.05),(.13,.13),(.17,.22),(.24,.34),(.19,.50),(.05,.62),(.001,.66)], seg, rot)
    M.box('strut', (0,1.68,.42), (.16,.30,.40), bevel=.02, rot=(0,0,0)); M.box('strut', (.02,1.72,.68), (.13,.22,.22), bevel=.02, rot=(-16,8,0), taper=(.4,.3))   # the rail, broken off in its joint
    for x, z in ((-1,-1),(1,-1),(-1,1),(1,1)): M.lathe('house', (x*.16,1.68+.0*z,-.24 if z < 0 else .24), [(.001,-.03),(.045,-.02),(.045,.02),(.001,.03)], 6)
    for k in range(lod(4, 0)): M.lathe('house', (0,-.36+.17*k,0), [(.080,0),(.094,.02),(.094,.13),(.080,.15)], seg, rot)
    if not FAR: M.tube('house', [(.0,.30,-.08),(.03,.27,-.26),(-.02,.30,-.46),(.03,.26,-.62)], .040, 5, .012)

@model(200)
def agag_blade(T):
    """Narrow, and curved like the moon two days old. One in each hand: the edge is the outer side, -x."""
    M = T.M; n = lod(22, 9); bm = bmesh.new(); R = []; arc = lambda t: (-.34*(1-(1-t)**2.0)*0+.30*t**2.1-.05*sin(t*pi), .07+1.02*t)
    for i in range(n+1):
        t = i/n; (x, y), (x2, y2) = arc(t), arc(min(1, t+.01)) if t < 1 else arc(1); (x1, y1) = arc(max(0, t-.01)); d = V(x2-x1, y2-y1, 0).normalized(); o = V(-d.y, d.x, 0); w = .030*(1-t**3)+.001; c = V(x, y, 0); R.append([bm.verts.new(q) for q in (c+o*w, c+V(0,0,.0065*(1-t*.8)), c-o*w*.8, c-V(0,0,.0065*(1-t*.8)))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%4], b[(k+1)%4], b[k])) for k in range(4)]
    bm.faces.new(R[0][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'steel', (0,0,0), (0,0,0), 0, smooth=False)
    M.lathe('gild', (0,-.10,0), [(.001,0),(.020,.006),(.020,.022),(.013,.034),(.0145,.10),(.013,.165),(.030,.175),(.030,.190),(.012,.20)], lod(10, 5), (-90,0,0))
    if not FAR: M.tube('house', [(0,-.10,0),(.02,-.17,.01),(.0,-.26,-.01),(.03,-.36,.01)], .012, 4, .004)
@model(300)
def nimrod_bow(T):
    """Taller than he is: two horns of a beast nobody has seen, bound in gold. The arrow goes to -x, the string is at +x. Limbs are parts `up` and `down` that turn about where they leave the
    grip, and `cord` is a string one metre long to be drawn from a tip to the hand."""
    M = T.M; k = lod(9, 5); M.tube('leather', [(-.01,-.20,0),(-.022,0,0),(-.01,.20,0)], .034, k); [M.lathe('gild', (-.006,y,0), [(.034,-.03),(.046,-.022),(.046,.022),(.034,.03)], k, (-90,0,0)) for y in (-.20,.20)]
    for sg, n in ((1,'up'),(-1,'down')):
        M.part(n, (0,sg*.20,0)); P_ = [V(-.004,sg*.20,0),V(-.045,sg*.45,0),V(-.030,sg*.80,0),V(.085,sg*1.15,0),V(.250,sg*1.42,0),V(.310,sg*1.56,0),V(.265,sg*1.68,0)]; K = smoothed(P_, lod(3, 1)); M.tube('twig', K, .044, k, .012)
        for i in range(lod(6, 0)): q = K[4+i*2]; d = (K[5+i*2]-K[3+i*2]).normalized(); Qr = V(0,0,1).rotation_difference(d).to_euler(); M.lathe('twig', q, [(.038-.0035*i,-.012),(.047-.0035*i,0),(.038-.0035*i,.012)], 8, [math.degrees(a) for a in Qr])
        M.lathe('gild', K[-1-lod(3,1)], [(.001,-.03),(.026,-.02),(.026,.02),(.001,.03)], k, (-90,0,0))
    M.part('cord', (0,0,0)); M.tube('white', [(0,0,0),(0,.5,0),(0,1,0)], .006, 4)
@model(120)
def nimrod_arrow(T):
    """1.7 m. Its nock is at the origin, it flies to +y."""
    M = T.M; M.tube('twig', [(0,0,0),(0,.8,0),(0,1.52,0)], .013, lod(6, 4), .011); M.lathe('steel', (0,1.48,0), [(.012,0),(.040,.05),(.026,.14),(.001,.30)], 4, (-90,0,0))
    for k in range(3):
        a = k/3*tau; n = V(cos(a), 0, sin(a)); bm = bmesh.new(); bm.faces.new([bm.verts.new(q) for q in (V(0,.04,0), V(0,.0,0)+n*.075, V(0,.30,0)+n*.060, V(0,.42,0))]); M._add(bm, 'house', (0,0,0), (0,0,0), 0, smooth=False)
@model(500)
def tubal_hammer(T):
    """As large as a man. The part `cold` is its head as it is, `hot` the same out of the fire: the game shows one of them, or both while it fades. Second hand .85 m behind the first."""
    M = T.M; k = lod(10, 6); M.tube('twig', [(0,-.62,0),(.012,-.3,0),(-.008,.5,0),(0,1.30,0)], .044, k, .050)
    for y in (-.60,.20,.78): M.lathe('pit', (0,y,0), [(.046,-.05),(.060,-.04),(.060,.04),(.046,.05)], k, (-90,0,0))
    for i in range(lod(9, 0)): M.lathe('leather', (0,-.40+.055*i,0), [(.046,-.026),(.056,-.018),(.056,.018),(.046,.026)], k, (-90,0,0))
    for n, m, e in (('cold', 'dark', 0.), ('hot', 'glow', .006)):   # a block, worn round at the faces, waisted in the middle
        M.part(n, (0,1.36,0)); bm = bmesh.new(); R = []
        for x, h, d, c in ((-.62,.20,.20,.05),(-.58,.275,.265,.06),(-.40,.29,.28,.05),(-.30,.235,.225,.05),(.30,.235,.225,.05),(.40,.29,.28,.05),(.58,.275,.265,.06),(.62,.20,.20,.05)):
            h += e; d += e; R.append([bm.verts.new((x*(1+e), 1.36+a, b)) for a, b in ((-h+c,-d),(h-c,-d),(h,-d+c),(h,d-c),(h-c,d),(-h+c,d),(-h,d-c),(-h,-d+c))])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[q], a[(q+1)%8], b[(q+1)%8], b[q])) for q in range(8)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=False)
        for x in (-.32,.32): M.box('strut' if n == 'cold' else 'pit', (x,1.36,-.262-e), (.10,.54+2*e,.524+2*e), bevel=.02)
        if n == 'cold':
            for z in (-1, 1): M.lathe('gild', (0,1.36,z*.226), [(.14,-.01),(.17,0),(.14,.01)], lod(14, 8))   # the sign of his house: a ring
for n_ in SPREAD: pair(n_, SPREAD, '_wings'); pair(n_, SHUT, '_shut')
@model(400)
def angel_stone(T):
    """A stone like a great millstone, 1.5 m across. It stands upright on the axis y, its middle at the origin."""
    M = T.M; k = lod(30, 14); M.lathe('stone', (0,0,0), [(.17,-.16),(.70,-.17),(.755,-.12),(.765,0),(.755,.12),(.70,.17),(.17,.16),(.15,.10),(.15,-.10),(.17,-.16)], k, (-90,0,0)); M.lathe('gild', (0,0,0), [(.770,-.05),(.785,-.03),(.785,.03),(.770,.05)], k, (-90,0,0))
    for i in range(lod(12, 0)):
        for y in (-1, 1): a = i/12*tau; M.box('strut', (cos(a+.25)*.43,y*.166,sin(a+.25)*.43), (.40,.016,.030), rot=(0,-math.degrees(a+.5),0))
@model(200)
def angel_blade(T):
    """A drawn sword that is all light, 1.9 m. Two hands."""
    M = T.M; bm = bmesh.new(); R = []
    for y, w in ((.16,.045),(.30,.060),(1.40,.052),(1.72,.036),(1.90,.002)): R.append([bm.verts.new(q) for q in ((-w,y,0),(0,y,.016),(w,y,0),(0,y,-.016))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%4], b[(k+1)%4], b[k])) for k in range(4)]
    bm.faces.new(R[0][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'holy', (0,0,0), (0,0,0), 0, smooth=False)
    M.tube('gild', [(-.24,.20,0),(-.10,.125,0),(0,.11,0),(.10,.125,0),(.24,.20,0)], .022, lod(8, 4), .030); M.lathe('gild', (0,-.30,0), [(.001,0),(.036,.02),(.036,.05),(.020,.08),(.020,.40)], lod(10, 5), (-90,0,0))
def tongues(M, m, n, r0, r1, h, seed, th, side=None, z0=0.):
    """Flames: n tongues in a ring, each a blade broad below the middle that ends in a curl, all twisted one way."""
    r = random.Random(seed); bm = bmesh.new(); k = lod(6, 3)
    for i in range(n):
        a = (i+.4*r.random())/n*tau if side is None else side+pi*(i+.5)/n-pi/2; l = h*(.55+.45*r.random()); R_ = mix(r0, r1, r.random()); w0 = th*(.8+.5*r.random()); ph = r.random()*6; R = []
        for q in range(k+1):
            t = q/k; b = a+.95*t+.16*sin(t*7+ph)*t; Q = R_*(1+.35*sin(pi*min(1,t*1.5))-.62*t*t); c = V(cos(b)*Q, sin(b)*Q, z0+l*t); o = V(cos(b), sin(b), 0); x = V(-sin(b), cos(b), 0); w = w0*(.55+1.9*t*(1-t)**.8+.45*(1-t))*(1-t**6)+.003; R.append([bm.verts.new(v) for v in (c-x*w, c+o*w*.42, c+x*w, c-o*w*.42)])
        for A_, B_ in zip(R, R[1:]): [bm.faces.new((A_[q], A_[(q+1)%4], B_[(q+1)%4], B_[q])) for q in range(4)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0, smooth=True)
@model(500)
def angel_pillar(T):
    """Below his girdle he is a pillar: cloud on his left hand, fire on his right. 1.5 m high, he stands in it. Part `cloud` and part `fire`, that each can turn about the middle."""
    M = T.M; r = random.Random(8); M.part('cloud', (0,0,0))
    for i in range(lod(18, 9)): t = i/lod(18, 9); a = pi/2+pi*r.random(); R_ = .10+.30*sin(pi*min(1,.25+.75*(1-t)))*r.random()**.5; w = mix(.27, .16, t)*(.8+.4*r.random()); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=lod(2, 1), radius=w, matrix=Matrix.Translation((cos(a)*R_, sin(a)*R_, .16+1.28*t)) @ Matrix.Diagonal((1.15,1.15,.80,1))); M._add(bm, 'cloth2' if i % 3 == 0 else 'cloud', (0,0,0), (0,0,0), 0, smooth=True)
    M.part('fire', (0,0,0)); tongues(M, 'glow', lod(10, 5), .28, .42, 2.0, 1, .125, side=-.45); tongues(M, 'dawn', lod(10, 4), .36, .48, 1.45, 2, .095, side=-.35); tongues(M, 'wick', lod(6, 2), .44, .52, .75, 3, .065, side=-.45)
@model(400)
def angel_flame(T):
    """The flame of the altar in which he ascends, 2.6 m. Bound, the game draws it a third as high."""
    M = T.M; tongues(M, 'glow', lod(12, 7), .40, .52, 2.5, 5, .105); tongues(M, 'dawn', lod(13, 5), .50, .62, 1.75, 6, .085); tongues(M, 'wick', lod(9, 3), .60, .68, .80, 7, .060)
@model(200)
def angel_rays(T):
    """Light behind the one with the sword: a gate of narrow rays."""
    M = T.M; n = lod(17, 9)
    for i in range(n): a = pi*(i+.5)/n; l = .95+.55*sin(a)**3+.16*(i%2); M.tube('halo', [(cos(a)*.34,0,sin(a)*.40),(cos(a)*l*.6,0,sin(a)*l)], .014, 4, .003)
FAR_K = (.13, 5)
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); json.dump(BUILD, open(os.path.join(OUT, 'build.json'), 'w'), indent=1)   # the same table for whoever moves them
    for n in sys.argv[1:] or [n for n in REG if not n.endswith('_far')]:
        for q in ([n] if n.endswith('_far') or n+'_far' not in REG or os.environ.get('NEAR') else [n, n+'_far']):
            f, FAR = REG[q]; key = f.__name__ if f.__name__ in BUILD else f.__name__.split('_')[0]
            if f.__annotations__.get('T') or f.__code__.co_varnames[0] == 'T': T = Thing(q); f(T); T.done()
            else: P = Body(q, BUILD[key]); f(P); P.done()
