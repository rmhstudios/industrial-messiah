"""The weapons of the armoury. Same use as eden.py: python3 tools/blender/arms.py [name ...]   writes assets/models/arms/NAME.glb and NAME_far.glb
A weapon lies in the frame of the blades in people.py: the right hand's grip is the origin, x across the blade, y along it to the tip, z through it.
Godot reads that as x, z, -y: the tip lies along -Z, the flat of the blade looks up and down Y.
One model holds all five tiers. UV2 of a corner is (first tier, last tier) that shows it. UV is (how far along the edge that cuts, 0 to 1, below 0 at the grip; how far
across, -1 to 1). Colour as in kit.py: sky seen, rubbed edge, hollow. Alpha is 1 where it cuts and 0 at the grip."""
import sys, os, math, json, struct, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, kit
from mathutils import Vector, Matrix, Quaternion, noise
from mathutils.bvhtree import BVHTree
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/arms'); REG = {}
X, Y, Z = Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1)); ALL = (1, 5)
for k, c in dict(sea=(.45,.68,.9), feather=(.9,.88,.84), lilac=(.82,.76,1.), worm=(.56,.86,.8), scale=(.52,.86,.75), laurel=(.56,.77,.54), drupe=(.43,.35,.55)).items(): kit.COL.setdefault(k, c)
def model(f): REG[f.__name__] = f; return f
def soft(a, b, x): t = min(max((x-a)/(b-a), 0), 1); return t*t*(3-2*t)
def curve(pts):
    """A smooth line through (y, value) that never swings past its points."""
    n = len(pts); d = [(b[1]-a[1])/(b[0]-a[0]) for a, b in zip(pts, pts[1:])]; m = [d[0]] + [0 if p*q <= 0 else 2*p*q/(p+q) for p, q in zip(d, d[1:])] + [d[-1]]
    def f(y):
        if y <= pts[0][0]: return pts[0][1]
        if y >= pts[-1][0]: return pts[-1][1]
        i = next(k for k in range(n-1) if y <= pts[k+1][0]); (a, p), (b, q) = pts[i], pts[i+1]; h = b-a; t = (y-a)/h
        return p*(1+2*t)*(1-t)**2 + m[i]*h*t*(1-t)**2 + q*t*t*(3-2*t) + m[i+1]*h*t*t*(t-1)
    return f
def lit(r): return .42+.58*(1-(1-r)**1.9)   # what surf.gdshaderinc makes of the first number of a corner's colour
def unlit(k): return 1-(1-min(max((k-.42)/.58, 0), 1))**(1/1.9)
def spread(a, b, n): return [a+(b-a)*i/(n-1) for i in range(n)]

class Arm:
    """edge: y where the edge that cuts begins and ends. half(y): half the width there. hot(v): alpha of a corner, unless the weapon cuts elsewhere."""
    def __init__(s, name, edge, half, hot=None):
        bpy.ops.wm.read_factory_settings(use_empty=True); s.name = name; s.edge = edge; s.half = half; s.L = []; s.mats = []; s.hot = hot or s._hot; s.note = {}; s.mid = lambda y: 0.   # mid: where the middle of a blade that is bent lies
    def _hot(s, v): y0, y1 = s.edge; w = max(s.half(v.y), 1e-3); return soft(y0-.02, y0+(y1-y0)*.22, v.y)*(.25+.75*soft(.25, 1., abs(v.x)/w)) if v.y > y0-.02 else 0.
    def mi(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def add(s, bm, m=None, tiers=ALL, sharp=35, wear=1., turn=True, sky=0., cold=False):
        """m: one material for all of it, else the faces have their own from `mi`. sharp: edges beyond this angle stay hard. sky: least light a corner gets. cold: never cuts, wherever it is."""
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges)
        if turn: outward(bm)
        for f in bm.faces:
            f.smooth = True
            if m: f.material_index = s.mi(m)
        for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(sharp)
        s.L.append((bm, tiers, wear, sky, cold)); return bm
    def seat(s, k, at, n, r): s.note.setdefault('setting %d' % k, []).append((Vector(at), Vector(n).normalized(), r))
    def _bake(s, far=.075, lift=.0012):
        rays = [Vector((sin(a)*r, cos(a)*r, math.sqrt(1-r*r))) for a, r in ((i*2.39996, math.sqrt((i+.5)/48)) for i in range(48))]; out = {}
        for R in {q[1] for q in s.L}:   # shade only from what is there in every tier that shows it
            al = bmesh.new()
            for bm, t, *_ in s.L:
                if t[0] <= R[0] and t[1] >= R[1]: me = bpy.data.meshes.new('t'); bm.to_mesh(me); al.from_mesh(me); bpy.data.meshes.remove(me)
            tree = BVHTree.FromBMesh(al); al.free()
            for i, (bm, t, wear, sky, _) in enumerate(s.L):
                if t != R: continue
                bm.normal_update(); C = []
                for v in bm.verts:
                    q = v.normal.to_track_quat('Z', 'Y'); hit = 0.
                    for r in rays:
                        h = tree.ray_cast(v.co+v.normal*lift, q @ r, far)
                        if h[0]: hit += 1-h[3]/far*.6
                    es = [e.calc_face_angle_signed(0)*(1. if not e.smooth else .25) for e in v.link_edges if len(e.link_faces) == 2]; C.append((max(1-hit/len(rays), sky, .22), kit._soft(.25, .8, max(es, default=0))*wear, kit._soft(.2, .8, -min(es, default=0))))
                out[i] = C
        return out
    def save(s, out=OUT):
        info = s._bake(); al = bmesh.new(); y0, y1 = s.edge
        for i, (bm, t, _, _, cold) in enumerate(s.L):
            col = bm.loops.layers.float_color.new('Color'); uv = bm.loops.layers.uv.new('along'); uv2 = bm.loops.layers.uv.new('tiers'); vt = bm.verts.layers.float.get('tone'); ft = bm.faces.layers.float.get('tone'); bm.verts.index_update()
            for f in bm.faces:
                for l in f.loops:
                    v = l.vert; r, g, b = info[i][v.index]; k = (v[vt] if vt else 1.)*((f[ft] or 1.) if ft else 1.); a = s.hot(v.co); a = 0. if a < .04 or cold else min(a, 1.)
                    l[col] = (unlit(lit(r)*k), max(min(g+max(k-1, 0)*2.2, 1), 0), b, a); l[uv].uv = ((v.co.y-y0)/(y1-y0), 1-max(min((v.co.x-s.mid(v.co.y))/max(s.half(v.co.y), .004), 1), -1)); l[uv2].uv = (t[0], 1-t[1])   # an export turns the second number round
            me = bpy.data.meshes.new('t'); bm.to_mesh(me); al.from_mesh(me); bpy.data.meshes.remove(me); bm.free()
        for n in ('tone',):
            for lay in (al.verts.layers.float, al.faces.layers.float):
                if lay.get(n): lay.remove(lay.get(n))
        me = bpy.data.meshes.new('body'); al.to_mesh(me); al.free(); [me.materials.append(kit.mat(m)) for m in s.mats]; me.color_attributes.active_color = me.color_attributes['Color']; o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o)
        os.makedirs(out, exist_ok=True); p = os.path.join(out, s.name+'.glb')
        bpy.ops.export_scene.gltf(filepath=p, export_apply=True, export_yup=True, export_animations=False, export_texcoords=True, export_extras=False, export_vertex_color='NAME', export_vertex_color_name='Color', export_all_vertex_colors=False); return p

def count(path):
    """Reads a finished file back. -> corners in all, corners shown for each tier, the same in triangles, materials, box as Godot sees it"""
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20+n]); bin_ = d[28+n:]; acc, bv = j['accessors'], j['bufferViews']; V = [0]*6; T = [0]*6; lo, hi = [9]*3, [-9]*3
    for p in j['meshes'][0]['primitives']:
        a = acc[p['attributes']['TEXCOORD_1']]; b = bv[a['bufferView']]; o = b.get('byteOffset', 0)+a.get('byteOffset', 0); uv = [struct.unpack_from('<2f', bin_, o+i*b.get('byteStride', 8)) for i in range(a['count'])]
        q = acc[p['attributes']['POSITION']]; lo = [min(x) for x in zip(lo, q['min'])]; hi = [max(x) for x in zip(hi, q['max'])]
        a = acc[p['indices']]; b = bv[a['bufferView']]; w = {5123: 'H', 5125: 'I', 5121: 'B'}[a['componentType']]; ix = struct.unpack_from('<%d%s' % (a['count'], w), bin_, b.get('byteOffset', 0)+a.get('byteOffset', 0))
        for t in range(1, 6): V[t] += sum(round(u) <= t <= round(v) for u, v in uv); T[t] += sum(round(uv[i][0]) <= t <= round(uv[i][1]) for i in ix[::3])
        V[0] += len(uv); T[0] += len(ix)//3
    return V, T, [m['name'] for m in j['materials']], lo, hi

# ---------------------------------------------------------------- shapes
def outward(bm):
    """Every piece turned right side out, also those that are open where nobody looks."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); seen = set()
    for f0 in bm.faces[:]:
        if f0 in seen: continue
        todo = [f0]; F = [f0]; seen.add(f0)
        while todo:
            for e in todo.pop().edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); todo.append(g); F.append(g)
        c = sum((f.calc_center_median()*f.calc_area() for f in F), Vector())/max(sum(f.calc_area() for f in F), 1e-12)
        if sum(f.normal.dot(f.calc_center_median()-c)*f.calc_area() for f in F) < 0: bmesh.ops.reverse_faces(bm, faces=F)
def net(bm, R, closed=True, caps=(0, 0)):
    for a, b in zip(R, R[1:]):
        n = len(a)
        for i in range(n if closed else n-1):
            q = [a[i], a[(i+1) % n], b[(i+1) % n], b[i]]
            if len(set(q)) == 4: bm.faces.new(q)
    if caps[0]: bm.faces.new(R[0][::-1])
    if caps[1]: bm.faces.new(R[-1])
    return bm
def rod(pts, rad, seg=10, caps=(1, 1), square=2., rough=0., seed=0., tone=None, turn=0.):
    """Something long along pts. rad(u) -> (half width in the plane of the weapon, half depth). square: 2 round, more for squarer. rough: how uneven a hand left it."""
    pts = [Vector(p) for p in pts]; n = len(pts); bm = bmesh.new(); T = bm.verts.layers.float.new('tone'); R = []; x = None
    for i, p in enumerate(pts):
        d = (pts[min(i+1, n-1)]-pts[max(i-1, 0)]).normalized(); c = d.cross(Z); x = (c.normalized() if c.length > .2 else X) if x is None else (x-d*x.dot(d)).normalized(); y = x.cross(d); a, b = rad(i/(n-1)); r = []
        for k in range(seg):
            q = k/seg*tau+turn; c, s = cos(q), sin(q); m = (abs(c)**square+abs(s)**square)**(-1/square); j = 1+rough*noise.noise(Vector((c*1.3+seed, s*1.3, i*.9+seed))); v = bm.verts.new(p+x*c*a*m*j+y*s*b*m*j); v[T] = tone(i/(n-1), k/seg) if tone else 1.; r.append(v)
        R.append(r)
    return net(bm, R, caps=caps)
def turned(prof, seg=16, flat=1., at=(0,0,0), axis=Y, lobes=0, depth=0., spin=0.):
    """Turned on a lathe: prof [(radius, height along the axis)]. flat squeezes it along z."""
    bm = bmesh.new(); T = bm.verts.layers.float.new('tone'); Q = Y.rotation_difference(Vector(axis).normalized()); R = []
    for r, h in prof:
        if r < 1e-5: v = bm.verts.new(Q @ Vector((0,h,0))+Vector(at)); v[T] = 1.; R.append([v]*seg); continue
        ring = []
        for i in range(seg): a = i/seg*tau+spin; q = r*(1+depth*cos(lobes*(a-spin))); v = bm.verts.new(Q @ Vector((q*cos(a), h, q*sin(a)*flat))+Vector(at)); v[T] = 1.-(.16*(cos(lobes*(a-spin)) < -.5) if depth else 0); ring.append(v)
        R.append(ring)
    for a, b in zip(R, R[1:]):
        for i in range(seg):
            q = []; [q.append(v) for v in (a[i], a[(i+1) % seg], b[(i+1) % seg], b[i]) if v not in q]
            if len(q) > 2: bm.faces.new(q)
    if prof[0] != prof[-1]: [bm.faces.new(r) for r, p in ((R[0][::-1], prof[0]), (R[-1], prof[-1])) if p[0] > 1e-5]
    return bm
def wound(y0, y1, r, pitch, rise, seg=12, flat=.8, prof=((0,0),(.14,1),(.80,.72)), ends=0., back=False):
    """A band wound round the grip, each turn over the one before."""
    bm = bmesh.new(); T = bm.verts.layers.float.new('tone'); n = int(((y1-y0)/pitch+1)*seg); rr = r if callable(r) else lambda y: r; R = []
    for i in range(n+1):
        a = i/seg*tau*(-1 if back else 1); row = []
        for f, h in (*prof, (1, 0)): y = min(max(y0+(i/seg+f-1)*pitch, y0), y1); q = rr(y)+rise*h*(y0 < y < y1); v = bm.verts.new((q*cos(a), y, q*sin(a)*flat)); v[T] = .80 if h == 0 else 1.; row.append(v)
        R.append(row)
    net(bm, R, closed=False); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); return bm
def leaf(p, d, n, L, w, th=.004, bend=0., rows=(0,.14,.34,.58,.82,1), shape=lambda t: sin(pi*t**.8)**.8):
    """An olive leaf with a rib, from p along d. n: the way its upper side looks. bend lifts its point."""
    p, d = Vector(p), Vector(d).normalized(); x = d.cross(Vector(n)).normalized(); n = x.cross(d); bm = bmesh.new(); T = bm.verts.layers.float.new('tone'); R = []
    for t in rows:
        c = p+d*L*t+n*bend*L*t*t; h = max(w*shape(t), w*.10 if t < .5 else .0004); R.append([bm.verts.new(q) for q in (c+x*h, c+n*th*(1-t*.6), c-x*h, c-n*th*.6*(1-t*.6))]); [v.__setitem__(T, k) for v, k in zip(R[-1], (1, .86, 1, .8))]
    return net(bm, R, caps=(1, 1))
def box(at, size, bevel=.002, taper=(1, 1), rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: k = v.co.y > 0; v.co = Vector((v.co.x*size[0]*(taper[0] if k else 1), v.co.y*size[1], v.co.z*size[2]*(taper[1] if k else 1)))
    if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    bm.transform(Matrix.Translation(Vector(at)) @ (rot or Matrix())); return bm

class Blade:
    """The surface of a blade. half(y), deep(y): half its width and half its thickness. cut(t): the section, t 0 in the middle, 1 at the edge -> 0 to 1.
    fuller: (from y, to y, t of its lip, how deep in metres)."""
    def __init__(s, half, deep, cut, fuller=None): s.half, s.deep, s.cut, s.f = half, deep, cut, fuller
    def __call__(s, t, y, side=1, off=0.):
        a = abs(t); h = s.deep(y)*s.cut(a)
        if s.f: y0, y1, lip, dip = s.f; k = soft(y0, y0+.03, y)*soft(y1, y1-.10, y); h += (s.deep(y)*s.cut(max(a, lip))-h)*k-dip*k*soft(lip, lip*.80, a)   # its bed is flat
        return Vector((s.half(y)*t, y, side*(h+off)))
    def body(s, ys, cols, wave=None, tone=None, jag=None, cloud=None, A=None, m=None):
        """cols: t from 0 to 1. wave(t, y, side) slides a line of the net along the face, tone(k, y, side) shades the strip between line k and k+1, cloud(q) a corner. m(k): material of a strip."""
        bm = bmesh.new(); F = bm.faces.layers.float.new('tone'); T = bm.verts.layers.float.new('tone'); ts = [-t for t in cols[::-1]]+[t for t in cols if t > 0]; n = len(ts); R = []
        for y in ys:
            row = []
            for side in (1, -1):
                for k, t in (enumerate(ts) if side > 0 else list(enumerate(ts))[-2:0:-1]):
                    q = s(t+(wave(t, y, side) if wave and 0 < k < n-1 else 0), y, side if 0 < k < n-1 else 0); v = bm.verts.new(q+(jag(q, t, side) if jag else Vector())); v[T] = cloud(q) if cloud else 1.; row.append(v)
            R.append(row)
        for i, (a, b) in enumerate(zip(R, R[1:])):
            for k in range(len(a)):
                f = bm.faces.new((a[k], a[(k+1) % len(a)], b[(k+1) % len(a)], b[k]))
                if tone: side = 1 if k < n-1 else -1; q = k if side > 0 else len(a)-1-k; q = max(q-(n-1)//2, (n-1)//2-1-q); f[F] = tone(q, (ys[i]+ys[i+1])/2, side)
                if A: q = k if k < n-1 else len(a)-1-k; f.material_index = A.mi(m(max(q-(n-1)//2, (n-1)//2-1-q)))
        return bm
    def skin(s, A, ys, lines, mats, off=.0004, sides=(1, -1), mirror=True, tones=None):
        """Thin second skins on the faces: strips between lines t(y), each of its own material."""
        bm = bmesh.new(); F = bm.faces.layers.float.new('tone'); lines = [q if callable(q) else (lambda y, q=q: q) for q in lines]
        for side in sides:
            for m in ((1, -1) if mirror else (1,)):
                R = [[bm.verts.new(s(min(max(l(y), -1), 1)*m, y, side, off) if abs(l(y)) < 1 else Vector((s.half(y)*m*l(y), y, 0))) for l in lines] for y in ys]
                for a, b in zip(R, R[1:]):
                    for k in range(len(lines)-1): q = [a[k], a[k+1], b[k+1], b[k]]; f = bm.faces.new(q if side*m > 0 else q[::-1]); f.material_index = A.mi(mats[k]); f[F] = tones[k] if tones else 1.
        bm.normal_update(); return bm

def seat(A, k, at, n, r, tiers, rim='gild', stone='pearl', claws=6, seg=14):
    """Where an imbuement sits: a cup with claws like the leaves of a bud, and a white stone that waits in it."""
    at, n = Vector(at), Vector(n).normalized(); A.add(turned([(r*1.42,-.004),(r*1.42,.0),(r*1.24,r*.42),(r*1.02,r*.50),(r*.92,r*.30)], seg, at=at, axis=n), rim, tiers, 40)
    A.add(turned([(r*.94,r*.26),(r*.80,r*.56),(r*.46,r*.80),(0,r*.88)], seg, at=at, axis=n), stone, tiers, 60, 0., sky=.75); u = n.orthogonal().normalized(); v = n.cross(u); bm = bmesh.new()
    for i in range(claws):
        a = i/claws*tau+.5*tau/claws; e = u*cos(a)+v*sin(a); q = leaf(at+e*r*1.36+n*.0, n*.85-e*.42, e, r*.95, r*.34, r*.16, rows=(0,.4,.75,1), shape=lambda t: 1-t**2*.92); me = bpy.data.meshes.new('t'); q.to_mesh(me); bm.from_mesh(me); q.free(); bpy.data.meshes.remove(me)
    A.add(bm, rim, tiers, 40); A.seat(k, at+n*r*.45, n, r)
def tassel(A, p, d, L, tiers, m='house', cap='gild', r=.011, seg=8):
    """A cord, a cap and threads, hanging from p along d. Kept close, so it looks right whichever way the weapon points."""
    p, d = Vector(p), Vector(d).normalized(); q = p+d*L*.38; A.add(rod([p, p+d*L*.2+X*.003, q], lambda u: (.0028, .0028), 6), m, tiers); A.add(turned([(0,-.004),(r*.62,-.002),(r*.80,.005),(r*.62,.012)], seg, at=q, axis=d), cap, tiers, 50)
    A.add(turned([(r*.62,.010),(r*.95,L*.16),(r*1.22,L*.40),(r*1.30,L*.60),(r*.5,L*.58)], seg*2, at=q, axis=d, lobes=seg, depth=.16), m, tiers, 50)

# Square letters, cut with a broad chisel: strokes (x0, y0, x1, y1, width) on a line of height 1. What keeps two of them apart is drawn larger than a book would have it: the foot of
# gimel with daylight beside it, the heel of dalet and bet, the round shoulder of resh and kaph, the foot of tav
_h, _v = .20, .165; H = lambda a, b, y, w=_h: (a, y, b, y, w); V = lambda x, a, b, w=_v: (x, a, x, b, w)
ABC = {'א': (.80, [(.06,.97,.74,.03,.20), (.70,1.,.54,.44,.16), (.24,.66,.08,.0,.17)]), 'ב': (.88, [H(.04,.68,.9), V(.60,.1,.9), H(0,.88,.1)]), 'ג': (.66, [H(.12,.43,.9), V(.35,.42,1.), (.35,.52,.57,.0,.165), (.37,.40,.07,.0,.15)]), 'ד': (.84, [H(0,.84,.9), V(.57,0,.9)]),
    'ה': (.76, [H(0,.72,.9), V(.62,0,.9), V(.12,0,.60)]), 'ו': (.36, [V(.24,0,1.), H(.02,.32,.9)]), 'ח': (.78, [H(0,.78,.9), V(.10,0,.9), V(.67,0,.9)]), 'ט': (.80, [V(.09,.1,1.), H(.01,.76,.1), V(.69,.1,.9), H(.44,.77,.9), V(.47,.56,.9)]),
    'י': (.34, [V(.22,.48,1.), H(.02,.30,.9)]), 'כ': (.68, [H(0,.46,.9), (.36,.94,.62,.66,.18), V(.585,.27,.73), (.62,.34,.36,.06,.18), H(0,.46,.1)]), 'ך': (.68, [H(0,.48,.9), (.38,.94,.62,.68,.18), V(.585,-.32,.75)]), 'ל': (.66, [V(.09,.8,1.38), H(.01,.64,.82), (.57,.86,.52,.46,.16), (.54,.50,.24,-.02,.17)]),
    'נ': (.50, [V(.36,.1,1.), H(.14,.44,.9), H(0,.44,.1)]), 'מ': (.78, [(.06,.0,.22,.66,.17), (.03,1.,.30,.66,.16), H(.20,.66,.9), V(.61,.1,.9), H(.34,.72,.1)]), 'ן': (.36, [V(.24,-.32,1.), H(.02,.32,.9)]), 'ס': (.78, [H(0,.76,.9), (.10,.9,.12,.36,.16), (.12,.42,.32,.06,.16), (.66,.9,.64,.36,.16), (.64,.42,.44,.06,.16), H(.28,.50,.08)]),
    'ע': (.76, [(.12,1.,.36,.20,.17), (.68,1.,.58,.40,.17), (.60,.46,.02,.00,.18)]), 'פ': (.76, [H(.04,.68,.9), V(.61,.1,.9), H(0,.68,.1), V(.12,.48,.9), H(.10,.38,.52,.15)]), 'צ': (.72, [(.08,1.,.60,.12,.18), (.62,1.,.36,.52,.16), H(0,.70,.1)]),
    'ץ': (.62, [V(.28,-.32,.62), (.06,1.,.28,.50,.17), (.56,1.,.28,.46,.16)]), 'ר': (.68, [H(0,.48,.9), (.38,.94,.62,.68,.18), V(.585,0,.75)]), 'ש': (.96, [(.08,1.,.20,.06,.165), (.50,1.,.36,.10,.15), (.87,1.,.80,.06,.165), H(.12,.87,.1)]), 'ת': (.88, [H(.10,.84,.9), V(.75,0,.9), V(.28,.1,.9), H(0,.36,.1)])}
def write(text, put, size, room, face):
    """text from right to left along s = 0 to room, spread out to fill it. put(s, t) -> a point on the surface, t from 0 to 1 up the line. face: the way the writing looks."""
    W = [(.46 if c == ' ' else ABC[c][0]*size) if c != ' ' else size*.42 for c in text]; gap = (room-sum(W))/max(len(text)-1, 1); s = 0.; bm = bmesh.new(); face = Vector(face)
    for c, w in zip(text, W):
        if c != ' ':
            for x0, y0, x1, y1, th in ABC[c][1]:
                a, b = Vector((x0, y0)), Vector((x1, y1)); d = (b-a).normalized(); n = Vector((-d.y, d.x))*th/2; q = [bm.verts.new(put(s+w-p.x*size, p.y)) for p in (a-n, b-n, b+n*.92, a+n)]; f = bm.faces.new(q); f.normal_update()
                if f.normal.dot(face) < 0: f.normal_flip()
        s += w+gap
    assert gap > -size*.12, (text, 'does not fit', gap); return bm
def verse(A, B, text, y0, y1, t0, t1, tiers, m, off=.0009, sides=(1, -1), size=None):
    """Along a blade. It reads with the tip to the left, on both faces."""
    for side in sides:
        x0, x1 = (B.half(y)*t for y, t in ((y0, t0), (y0, t1))); h = size or abs(x1-x0); mid = lambda y: B.half(y)*(t0+t1)/2
        put = lambda s, t: (lambda y: B(max(min((mid(y)+(t-.5)*h)*1./B.half(y), 1), -1)*side, y, side, off))(y0+s); A.add(write(text, put, h, y1-y0, (0,0,side)), m, tiers, 10, 0., False, sky=.8)

def begin(y, *L): return tuple((lambda v, q=q: 1-(1-(q(v) if callable(q) else q))*soft(y, y+.09, v)*.999) for q in L[:-1])+(L[-1],)   # lines of a skin that part from the edge at y
def water(ribs, seed=0., far=.07):
    """The grain of folded steel: ribbons that wander, swell and grow thin like a stream round its stones. ribs: [(t of its near bank, t of its far one)], 0 for one that runs
    down the middle. far: how far they wander. Bold, or the painter swallows it."""
    def f(t, y, side):
        for i, (a, b) in enumerate(ribs):
            if abs(t) in (a, b) or a == abs(t):
                q = seed+side*1.9+(5 if t > 0 and a else 0); w = 1.7*noise.noise(Vector((q, y*8, i*.35)))+.45*sin(y*19+q); wide = (b-a)*min(1.5*noise.noise(Vector((q+i*3, y*13, 4.))), .5)
                if a == 0: return max(min(w*far*2.2, .20), -.20)+(math.copysign(wide, t) if t else 0)
                return math.copysign(w*far+(.5 if abs(t) == b else -.5)*wide, t)
        return 0.
    return f
def hammered(amount, seed):
    """Blows that nobody ground away, and an edge with nicks in it."""
    def f(q, t, side):
        if abs(t) < .99: return Vector((0, 0, side*amount*(noise.noise(Vector((q.x*55+seed, q.y*26, side*3+seed)))-.3)))
        n = noise.noise(Vector((q.y*19, t*2, seed))); return Vector((-math.copysign(amount*(1.2*n+3.2*soft(.22,.42,n)), t), 0, 0))
    return f
def shade(half, lo, a=.80, b=1., seed=None):
    """A tone for `cloud`: the flat is deep in the middle and light only at the very edge, or the steel is lost against the sky. seed: with the smoke of the forge on it."""
    return lambda q: (lo+(1-lo)*soft(a, b, abs(q.x)/max(half(q.y), 1e-4)))*(1. if seed is None else .95+.26*noise.noise(Vector((q.x*30+seed, q.y*9, q.z*200))))
LO, FLAT = .82, 'paint2'   # the flat of good steel: deeper than any sky, and lavender, so that the edge and the grain are what shines
TEMPER = (('gild','strut','sea','steel'), (1.,1.,.74,1.))   # what fire leaves on steel: straw, violet, blue, and the edge ground bright again
def moon(A, pts, w, m, tiers, seg=8, n=9, thick=.62):
    """A pair of horns that swell before their points. pts [(x, y)] for the right one."""
    k = len(pts)-1; fx, fy = (curve([(i/k, q[j]) for i, q in enumerate(pts)]) for j in (0, 1)); g = curve([(0,1.), (.35,.72), (.62,.78), (.80,.86), (1,.04)])
    for s in (-1, 1): A.add(rod([(s*fx(u), fy(u), 0) for u in spread(0, 1, n)], lambda u: (w*g(u), w*g(u)*thick), seg, square=1.7), m, tiers, 60, cold=True)
# ---------------------------------------------------------------- the four
@model
def sword(A=None):
    """Plain steel, linen on the grip: a leaf shaped blade, a guard like a young moon, a pomegranate behind the hand."""
    W = curve([(.10,.034),(.22,.030),(.42,.034),(.66,.043),(.80,.043),(.93,.033),(1.03,.016),(1.085,.0)]); D = curve([(.10,.0082),(.70,.0066),(1.0,.0050),(1.085,.0016)])
    A = Arm('sword', (.13, 1.085), W); ys = spread(.084, .94, 25)+[.975, 1.01, 1.04, 1.063, 1.085]
    # 1: out of the smith's hands, never ground
    A.add(Blade(W, D, lambda t: 1-t*.42 if t < .62 else (1-.62*.42)*(1-t)/.38).body(ys[::3]+[.975,1.04,1.085], (0,.30,.64,1), jag=hammered(.0022, 2), cloud=shade(W, .54, .66, 1., 1)), 'steel', (1,1), 17, .5, turn=False)
    B = Blade(W, D, lambda t: 1-t*.30 if t < .74 else (1-.74*.30)*(1-t)/.26, (.02, .82, .44, .0036))
    A.add(B.body(ys, (0,.10,.36,.44,.53,.63,.74,.93,1), water([(0,.10),(.53,.63)], 0., .060), lambda k, y, side: {0: 1.2, 2: .90, 4: 1.2}.get(k, 1.), cloud=shade(W, LO, .88), A=A, m=lambda k: 'steel' if k in (0,4,7) else FLAT), None, (2,2), 22, .25, False)
    A.add(B.body(ys, (0,.10,.36,.44,.74,1), water([(0,.10)], 0., .060), lambda k, y, side: {0: 1.2, 2: .90}.get(k, 1.), cloud=shade(W, LO, .88), A=A, m=lambda k: 'steel' if k == 0 else FLAT), None, (3,5), 22, .25, False)
    A.add(B.skin(A, ys, (lambda y: .55+.03*sin(y*23)+.02*sin(y*41), lambda y: .61+.03*sin(y*23+.4)+.02*sin(y*41), lambda y: .77+.02*sin(y*31+1), .92, 1.012), TEMPER[0], tones=TEMPER[1]), None, (3,5), 40, 0., False)
    # 4: its verse. Psalm 45:3, gird thy sword upon thy thigh
    yb = spread(.135, .765, 14); A.add(B.skin(A, yb, (-.36, .36), ('strut',), mirror=False), None, (4,5), 40, 0., False); A.add(B.skin(A, yb+[.80,.86], (lambda y: .37*soft(.90,.74,y), lambda y: .37*soft(.90,.74,y)+.085*soft(.92,.80,y)), ('gild',), .0007), None, (4,5), 40, 0., False)
    for m, t in (('gild', (4,4)), ('halo', (5,5))): verse(A, B, 'חגור חרבך על ירך', .215, .745, -.3, .3, t, m, size=.0235)
    grips(A, -.082, .066, .0165)
    # the guard: a bar at first, then a young moon with leaves for horns
    A.add(rod([(x,.084+.010*abs(x/.1)**2+.003*sin(x*31),0) for x in spread(-.108,.108,8)], lambda u: (.0115,.0125), 6, square=4, rough=.22, seed=4, turn=pi/6), 'strut', (1,1), 20)
    for m, t in (('steel', (2,2)), ('gild', (3,5))):
        for s in (-1, 1):
            c = [(s*x,y,0) for x, y in ((.0,.085),(.026,.083),(.052,.085),(.076,.093),(.097,.107),(.113,.126),(.123,.149),(.126,.170))]; w = curve([(0,.0125),(.3,.0095),(.55,.0085),(.72,.0135),(.86,.0125),(1,.0006)]); z = curve([(0,.0150),(.3,.0105),(.6,.0075),(1,.0006)]); A.add(rod(c, lambda u: (w(u), z(u)), 10, square=1.8), m, t, 62)
        A.add(turned([(.0,-.021),(.012,-.019),(.0225,-.010),(.0245,.0),(.021,.012),(.010,.024),(.0,.030)], 12, .74, (0,.088,0)), m, t, 30)
    moon(A, [(.012,.080),(.038,.074),(.064,.058),(.082,.030),(.086,-.004),(.074,-.036)], .0125, 'gild', (4,5))   # 4: a second moon that looks back round the hand
    [seat(A, 1, (0,.087,s*.0165), Z*s, .0105, (3,5)) for s in (1, -1)]
    # behind the hand
    A.add(turned([(0,-.128),(.012,-.126),(.021,-.115),(.023,-.103),(.016,-.090),(.011,-.082)], 7, .85), 'strut', (1,1), 20)
    for m, t in (('steel', (2,2)), ('gild', (3,5))): pome(A, (0,-.086,0), .0245, m, t)
    # 5: two sprays of olive that hold the second place
    [seat(A, 2, (0,.158,s*.0062), Z*s, .0088, (5,5)) for s in (1, -1)]; sprays(A, .118, .036, 6, 1.6); tassel(A, (0,-.142,0), (.10,-1,0), .115, (5,5)); return A
def grips(A, a, b, r, m='cloth', collar=True):
    """Linen round the handle, and what keeps it at both ends."""
    A.add(wound(a, b, lambda y: r*(1+.10*sin(pi*(y-a)/(b-a))), .0185, .0030, 12, .82), m, ALL, 30); A.add(rod([(0,a-.006,0),(0,b+.012,0)], lambda u: (r*.98,r*.80), 12), m, ALL, 50)
    for y in (a, b-.003): [A.add(turned([(r*.9,-.005),(r*1.24,-.004),(r*1.34,.001),(r*1.24,.006),(r*.9,.007)], 14, .84, (0,y,0)), q, t, 50) for q, t in (('strut', (1,2)), ('gild', (3,5)))]
def pome(A, at, r, m, tiers):
    """A pomegranate with its crown away from the hand."""
    at = Vector(at); A.add(turned([(r*.42,.004),(r*.50,-r*.12),(r*.92,-r*.52),(r*1.04,-r*1.05),(r*.90,-r*1.55),(r*.50,-r*1.92),(r*.34,-r*2.04)], 18, .90, at, lobes=6, depth=.055), m, tiers, 46)
    bm = bmesh.new()
    for i in range(6): a = (i+.5)/6*tau; e = Vector((cos(a),0,sin(a)*.9)); add(bm, leaf(at+Vector((0,-r*1.96,0))+e*r*.26, Vector((0,-1,0))+e*.75, -e, r*.85, r*.25, r*.09, .25, rows=(0,.4,.75,1), shape=lambda t: 1-t**2*.95))
    A.add(bm, m, tiers, 40)
def add(bm, q): me = bpy.data.meshes.new('t'); q.to_mesh(me); q.free(); bm.from_mesh(me); bpy.data.meshes.remove(me); return bm
def sprays(A, y, x, n, k=1.):
    """Olive leaves of gold up both sides of a blade."""
    bm = bmesh.new()
    for s in (-1, 1):
        for i in range(n):
            u = i/(n-1); add(bm, leaf((s*x*(1-.10*u), y+.105*u*k, 0), (s*(.90-.40*u)*(1 if i % 2 == 0 else .30), 1, (0 if i % 2 == 0 else .16*(1 if i % 4 == 1 else -1))), Z, (.052-.014*u)*k, (.0115-.002*u)*k, .0032*k, 0.))
    A.add(bm, 'gild', (5,5), 40, cold=True)

@model
def gideon(A=None):
    """The sword of Gideon (Judges 7): as tall as a man. Two shofars for a guard, gold in the fuller, a torch in the ring behind the hands."""
    W = curve([(.12,.030),(.27,.030),(.325,.036),(.37,.052),(.44,.056),(.75,.052),(1.02,.050),(1.10,.047),(1.17,.032),(1.225,.0)]); D = curve([(.12,.0120),(.35,.0105),(1.05,.0075),(1.225,.0020)])
    A = Arm('gideon', (.36, 1.225), W); A.note['second'] = -.270; ys = [.105,.15,.21,.27,.30,.325,.347,.37]+spread(.41,1.08,15)+[1.12,1.155,1.185,1.208,1.225]
    A.add(Blade(W, D, lambda t: 1-t*.30 if t < .66 else (1-.66*.30)*(1-t)/.34, (.33, .95, .30, .0035)).body(ys[::2]+[1.225], (0,.20,.32,.66,1), jag=hammered(.0028, 9), cloud=shade(W, .54, .68, 1., 5)), 'steel', (1,1), 17, .5, turn=False)
    B = Blade(W, D, lambda t: 1-t*.26 if t < .70 else (1-.70*.26)*(1-t)/.30, (.30, 1.02, .40, .0045))
    A.add(B.body(ys, (.32,.40,.70,1), cloud=shade(W, LO, .88)), FLAT, (2,5), 22, .25, False)
    for k, ph in ((1, .4), (-1, 2.9)):   # 2: one broad stream on each side, and the edge
        c = lambda y: k*(.625+.150*sin(y*17+ph)+.050*sin(y*39+ph*2)); w = lambda y: (.052+.022*sin(y*23+ph))*soft(.30,.42,y)*soft(1.17,1.02,y); A.add(B.skin(A, spread(.30, 1.17, 40), (lambda y: c(y)-w(y), lambda y: c(y)+w(y)), ('steel',), .0007, mirror=False), None, (2,2), 40, 0., False)
    A.add(B.skin(A, [y for y in ys if y >= .30], begin(.30, .92, 1.010), ('steel',)), None, (2,2), 40, 0., False)
    A.add(B.skin(A, [y for y in ys if y >= .30], begin(.30, lambda y: .60+.03*sin(y*19)+.02*sin(y*37), lambda y: .655+.03*sin(y*19+.4)+.02*sin(y*37), lambda y: .79+.02*sin(y*29+1), .93, 1.010), TEMPER[0], tones=TEMPER[1]), None, (3,5), 40, 0., False)
    # gold in the fuller from the first day: a thread, later the whole bed, later the frame of what is written there. Judges 7:14, the sword of Gideon the son of Joash
    bed = lambda k, a, b: (lambda y: k*soft(a-.002, a+.05, y)*soft(b+.002, b-.09, y))
    A.add(B.skin(A, spread(.345, .90, 14), (lambda y: -bed(.10,.345,.90)(y), 0, bed(.10,.345,.90)), ('gild','gild'), .0009, mirror=False), None, (1,1), 40, 0., False)
    A.add(B.skin(A, spread(.335, 1.00, 16), (lambda y: -bed(.30,.335,1.0)(y), 0, bed(.30,.335,1.0)), ('gild','gild'), .0009, mirror=False), None, (2,3), 40, 0., False)
    yb = spread(.335, 1.00, 16); A.add(B.skin(A, yb, (lambda y: -bed(.33,.335,1.0)(y), bed(.33,.335,1.0)), ('strut',), mirror=False), None, (4,5), 40, 0., False); A.add(B.skin(A, yb, (bed(.33,.335,1.0), lambda y: bed(.33,.335,1.0)(y)+.085*soft(.333,.36,y)*soft(1.002,.95,y)), ('gild',), .0008), None, (4,5), 40, 0., False)
    for m, t in (('gild', (4,4)), ('halo', (5,5))): verse(A, B, 'חרב גדעון בן יואש', .395, .925, -.28, .28, t, m, size=.0315)
    # lugs that keep another blade off the hands
    for s in (-1, 1):
        A.add(rod([(s*.024,.262,0),(s*.044,.268,0),(s*.062,.284,0),(s*.074,.306,0)], lambda u: (.0125*(1-u)**.6+.0006, .0075*(1-u*.8)), 6, square=1.6), 'steel', (1,2), 30, cold=True); A.add(rod([(s*.024,.262,0),(s*.044,.266,0),(s*.066,.280,0),(s*.082,.306,0),(s*.086,.330,0)], lambda u: (.0135*(1-u)**.55+.0006, .0080*(1-u*.8)), 8, square=1.7), 'gild', (3,3), 60, cold=True)
    moon(A, [(.0275,.251),(.054,.250),(.088,.262),(.118,.292),(.130,.336),(.122,.384)], .0170, 'gild', (4,5))   # 4: grown to a moon as wide as the horns
    grip2(A); horns(A)
    [seat(A, 1, (0,.102,s*.0225), Z*s, .0140, (3,5), stone='tooth') for s in (1, -1)]; [seat(A, 2, (0,.205,s*.0113), Z*s, .0115, (5,5), stone='tooth') for s in (1, -1)]
    torch(A, -.472, .064); return A
def grip2(A):
    """Leather for two hands, a ring between them."""
    a, b = -.398, .078; r = lambda y: .0178+.0022*sin(pi*soft(-.13,.08,y))+.0020*sin(pi*soft(-.398,-.13,y)); A.add(rod([(0,a-.012,0),(0,b+.02,0)], lambda u: (.0172,.0142), 12), 'leather', ALL, 50)
    for u, v in ((a, -.138), (-.138, b)): A.add(wound(u, v, r, .0235, .0034, 12, .82), 'leather', ALL, 30)
    for y, k in ((a, 1.), (-.138, 1.12), (b, 1.05)): [A.add(turned([(.0165*k,-.009),(.0235*k,-.008),(.0262*k,-.001),(.0262*k,.002),(.0235*k,.009),(.0165*k,.010)], 14, .84, (0,y,0)), q, t, 46) for q, t in (('strut', (1,2)), ('gild', (3,5)))]
def horns(A):
    """Two rams' horns, the trumpets of the three hundred. They leave the middle side by side and open towards the enemy."""
    c = [(.0,.100),(.034,.090),(.072,.085),(.108,.090),(.138,.107),(.156,.134),(.162,.166),(.170,.198)]; w = curve([(0,.0118),(.30,.0135),(.60,.0175),(.82,.0225),(.94,.0285),(1,.0335)])
    for s in (-1, 1):
        P = [Vector((s*x, y, 0)) for x, y in c]; fine = [P[int(u)].lerp(P[min(int(u)+1, 7)], u-int(u)) for u in spread(0, 7, 14)]
        A.add(rod(fine, lambda u: (w(u)*(1+.05*cos(u*56)), w(u)*.78*(1+.05*cos(u*56))), 10, (1,0), tone=lambda u, k: .72+.30*soft(.0,.8,u)-.14*(cos(u*56) < -.3)), 'tooth', ALL, 62, .4)
        d = (P[-1]-P[-2]).normalized(); e = P[-1]; A.add(turned([(.0325,.0),(.0260,-.012),(.0130,-.034),(0,-.040)], 12, .78, e, d), 'strut', ALL, 60, 0.)
        for m, t, k in (('strut', (1,2), 1.10), ('gild', (3,5), 1.16)): A.add(turned([(.0275*k,-.012*k),(.0325*k,-.006*k),(.0360*k,.002),(.0335*k,.0040),(.0300,.001),(.0290,-.006)], 14, .78, e, d), m, t, 46)
        for i, t in ((5, (3,5)), (10, (4,5))): q = (fine[i+1]-fine[i-1]).normalized(); k = w(i/13)*1.04; A.add(turned([(k*.9,-.0065),(k*1.13,-.0055),(k*1.22,0),(k*1.13,.0055),(k*.9,.0065)], 12, .82, fine[i], q), 'gild', t, 46)
    for m, t in (('strut', (1,1)), ('steel', (2,2)), ('gild', (3,5))): A.add(turned([(.0,-.028),(.018,-.026),(.0300,-.014),(.0325,.0),(.0290,.015),(.017,.030),(.0,.040)], 6 if t == (1,1) else 14, .70, (0,.100,0)), m, t, 24 if t == (1,1) else 34)
def torch(A, y, R):
    """A ring, and standing in it a torch whose flame looks away from the hands: seen against the sky it is a hole in the shape of a fire."""
    for m, t, k in (('strut', (1,1), 7), ('steel', (2,2), 16), ('gild', (3,5), 18)):
        A.add(rod([(sin(a)*R*(1.02 if k < 9 else 1), y-cos(a)*R, 0) for a in spread(.0, tau, k*(1 if k > 9 else 2)+1)], lambda u: (.0098,.0125), 8, (0,0), square=2.8 if k > 9 else 4, rough=.0 if k > 9 else .22, turn=pi/8), m, t, 50 if k > 9 else 24)
    for q in (('strut', (1,2)), ('gild', (3,5))): A.add(turned([(.0062,.064),(.0062,.034),(.0085,.030),(.0068,.026),(.0110,.016),(.0165,.010),(.0165,.004),(.0110,.001)], 12, .74, (0,y,0)), *q, 40)
    def fire(L, k, d):
        bm = bmesh.new()
        for pts, w in L:
            P = [Vector((x*k, y+.004-q*k, 0)) for x, q in pts]; fine = [P[int(u)].lerp(P[min(int(u)+1, len(P)-1)], u-int(u)) for u in spread(0, len(P)-1, 7)]; fine = fine[:1]+[(a+b*2+c)/4 for a, b, c in zip(fine, fine[1:], fine[2:])]+fine[-1:]; add(bm, rod(fine, lambda u: (max(w*k*sin(pi*(.24+.76*u))**.85, .0004), max(d*sin(pi*(.24+.76*u)), .0004)), 6, square=1.5))
        return bm
    tongue = [([(0,0),(.0065,.018),(-.0035,.038),(.0060,.064)], .0125)]; sides = [([(-.006,.002),(-.0165,.014),(-.0145,.028),(-.0235,.044)], .0066), ([(.006,.002),(.0175,.011),(.0170,.023),(.0265,.035)], .0062)]
    for m, t in (('house', (1,2)), ('gild', (3,4)), ('glow', (5,5))): A.add(fire(tongue+sides, 1., .0085), m, t, 45)
    A.add(fire(tongue, .60, .0105), 'halo', (5,5), 45)
    A.add(turned([(0,-.018),(.009,-.015),(.0125,-.007),(.009,.002)], 12, .9, (0,y-R-.002,0)), 'strut', (1,2), 46); A.add(turned([(0,-.026),(.007,-.022),(.0135,-.009),(.0115,-.001),(.007,.004)], 12, .9, (0,y-R-.004,0)), 'gild', (3,5), 46)
    bm = bmesh.new()   # 5: the ring burns like a sun
    for i in (-4,-3,-2,-1,1,2,3,4): a = i*tau/12; e = Vector((sin(a), -cos(a), 0)); add(bm, leaf(Vector((0,y,0))+e*(R+.006), e+Vector((e.y,-e.x,0))*.22*(1 if i > 0 else -1), Z, .066 if i % 2 else .044, .0125, .0065, rows=(0,.35,.7,1), shape=lambda t: 1-t**1.6*.97))
    A.add(bm, 'gild', (5,5), 40); [tassel(A, (s*R*.72, y-R*.74, 0), (s*.10,-1,0), .150-.02*s, (5,5), r=.0125) for s in (-1, 1)]

@model
def abishai(A=None):
    """The spear of Abishai (2 Samuel 23:18), lifted up against three hundred. Ash, a long leaf of bronze, a red cord."""
    W = curve([(1.330,.013),(1.372,.026),(1.42,.047),(1.475,.056),(1.54,.053),(1.63,.041),(1.72,.024),(1.785,.010),(1.815,.0)]); D = curve([(1.330,.0150),(1.45,.0125),(1.70,.0085),(1.815,.0018)])
    A = Arm('abishai', (1.360, 1.815), W, lambda v: soft(1.24,1.44,v.y)*(.30+.70*soft(.25,1.,abs(v.x)/max(W(v.y), 1e-3)) if v.y > 1.33 else .30)); A.note['second'] = .440; ys = [1.330,1.350]+spread(1.375,1.72,13)+[1.75,1.775,1.797,1.815]
    A.add(Blade(W, D, lambda t: 1-t*1.3 if t < .30 else .61*(1-t)/.70).body(ys, (0,.30,.66,1), jag=hammered(.0026, 6), cloud=shade(W, .78, .60, 1., 3)), 'copper', (1,1), 17, turn=False)
    B = Blade(W, D, lambda t: 1-.25*(t/.16)**2 if t < .16 else (.44-.10*(t-.24) if t > .24 else .75-.31*(t-.16)/.08) if t < .68 else .396*(1-t)/.32)
    A.add(B.body(ys, (0,.09,.16,.24,.30,.42,.50,.59,.68,1), water([(.30,.42),(.50,.59)], 1., .035), lambda k, y, side: {0: 1., 1: .86, 2: .56, 4: .56, 6: .62, 8: .92}.get(k, .96)), 'copper', (2,5), 24, turn=False)
    A.add(B.skin(A, ys[1:], begin(1.35, lambda y: .59+.04*sin(y*41)+.02*sin(y*67), lambda y: .65+.04*sin(y*41+.4)+.02*sin(y*67), lambda y: .78+.03*sin(y*47), .92, 1.010), TEMPER[0], tones=TEMPER[1]), None, (3,5), 40, 0., False)
    yb = spread(1.39,1.70,9); A.add(B.skin(A, yb, (lambda y: .27, lambda y: .27+.33*soft(1.385,1.43,y)*soft(1.71,1.62,y)), ('strut',)), None, (4,5), 40, 0., False); A.add(B.skin(A, ys[1:-1], (-.17,0,.17), ('gild','gild'), .0006, mirror=False), None, (4,5), 40, 0., False)
    for m, t in (('gild', (4,4)), ('halo', (5,5))):   # he lifted up his spear
        verse(A, B, 'עורר', 1.430, 1.615, .29, .61, t, m, .0013); verse(A, B, 'חניתו', 1.430, 1.615, -.61, -.29, t, m, .0013)
    shaft(A, -.530, 1.255, .0182, 5); fork(A); return A
def shaft(A, a, b, r, seed):
    """A young ash that somebody shaved with a knife: nearly straight, a knot here and there, long lines of the grain."""
    n = 30; knots = ((.17,.05), (.43,.62), (.66,.30), (.86,.80)); at = lambda u: Vector((.0024*sin(u*7.1+seed)+.0010*sin(u*19), a+(b-a)*u, .0020*sin(u*5.7+seed*2)))
    def grain(u, q):   # q: how far round. The lines part where a twig once grew
        d = max(math.exp(-((u-v)/.011)**2-((q-w+.5) % 1-.5)**2/.012) for v, w in knots); return (1. if noise.noise(Vector((q*9+seed, u*3.1, 1.))) > -.05 else .76)-.34*d
    fade = lambda u: soft(0,.08,u)*soft(1,.94,u); us = sorted(set(spread(0, 1, n)+[v+d for v, _ in knots for d in (-.011,0,.011)])); pts = [Vector((at(u).x*fade(u), at(u).y, at(u).z*fade(u))) for u in us]; thick = lambda u: r*(1.03-.16*u+.045*sum(math.exp(-((u-v)/.014)**2) for v, _ in knots)); of = lambda i: us[round(i*(len(us)-1))]
    A.add(rod(pts, lambda i: (thick(of(i)),)*2, 10, tone=lambda i, q: grain(of(i), q)), 'leather', ALL, 50, .3, sky=.5)
def fork(A):
    """What holds the leaf to the wood, the red cord under it, and what is wound where the hands go."""
    A.add(turned([(.0200,1.196),(.0300,1.202),(.0305,1.214),(.0250,1.224),(.0225,1.270),(.0270,1.282),(.0190,1.310),(.0165,1.345),(.0135,1.362)], 14), 'gild', (3,5), 40)   # its socket is sheathed in gold, so the tier tells from afar
    A.add(turned([(.0200,1.205),(.0225,1.212),(.0215,1.235),(.0180,1.300),(.0150,1.345),(.0125,1.372),(.004,1.40)], 8, 1, spin=.3), 'copper', (1,1), 20); A.add(turned([(.0195,1.200),(.0235,1.204),(.0235,1.216),(.0205,1.224),(.0178,1.300),(.0158,1.345),(.0120,1.380),(.004,1.41)], 14), 'copper', (2,5), 40)
    A.add(wound(1.060, 1.196, .0180, .0130, .0050, 12, 1., ((0,0),(.25,.9),(.75,.9))), 'house', ALL, 40); [A.add(rod([(.0,1.128,0),(.020,1.130,.008*s),(.030,1.120,.012*s),(.034,1.100,.012*s)], lambda u: (.0040,.0040), 7), 'house', ALL, 60) for s in (1,)]
    tassel(A, (.033,1.108,.012), (.10,-1,.02), .130, (1,2), cap='copper', r=.0120); tassel(A, (.033,1.108,.012), (.10,-1,.02), .175, (3,5), r=.0145); tassel(A, (-.024,1.075,-.008), (-.12,-1,-.02), .150, (5,5), r=.0125); A.note['tassel'] = (.033,1.108,.012)
    for q in (.0, .440): A.add(wound(q-.075, q+.062, .0180, .0195, .0030, 12, 1.), 'cloth', (2,5), 30); [A.add(turned([(.0185,-.005),(.0232,-.004),(.0240,.0),(.0232,.004),(.0185,.005)], 12, 1, (0,q+d,0)), 'gild', (3,5), 50) for d in (-.078,.072)]
    A.add(turned([(.004,-.585),(.010,-.578),(.0185,-.562),(.0205,-.540),(.0200,-.520),(.017,-.515)], 8), 'leather', (1,1), 25)   # the butt
    for m, t in (('copper', (2,2)), ('gild', (3,5))): A.add(turned([(0,-.585),(.0055,-.570),(.0085,-.552),(.0190,-.536),(.0225,-.522),(.0195,-.512),(.0205,-.470),(.0225,-.464),(.0225,-.454),(.018,-.450)], 12), m, t, 36)
    A.add(turned([(.0190,1.215),(.0265,1.219),(.0290,1.236),(.0290,1.252),(.0260,1.270),(.0185,1.275)], 14), 'gild', (3,5), 40); [seat(A, 1, (0,1.244,s*.0275), Z*s, .0130, (3,5)) for s in (1, -1)]
    A.add(rod([(.0195*cos(a*tau*3), .85+.19*a, .0195*sin(a*tau*3)) for a in spread(0,1,43)], lambda u: (.0036*sin(pi*min(max(u,.04),.96))**.4,)*2, 6), 'gild', (4,5), 60)   # a vine
    bm = bmesh.new()
    for i in range(5): a = .12+.19*i; q = Vector((cos(a*tau*3), 0, sin(a*tau*3))); add(bm, leaf(q*.0215+Vector((0,.85+.19*a,0)), Y+q*.30+Vector((-q.z,0,q.x))*.5, q, .044, .0110, .0030, .1, rows=(0,.3,.65,1)))
    A.add(bm, 'gild', (4,5), 40); bm = bmesh.new()   # leaves that hold the second place
    for s in (-1, 1): add(bm, leaf((s*.014,1.292,0), (s*.95,-.12,0), Z, .128, .0180, .0060, .0)); add(bm, leaf((s*.018,1.262,0), (s*.72,-.70,0), Z, .104, .0150, .0055, .0))
    A.add(bm, 'gild', (5,5), 40, cold=True); moon(A, [(.008,1.302),(.040,1.298),(.074,1.310),(.100,1.338),(.110,1.378),(.102,1.420)], .0130, 'gild', (4,5)); [seat(A, 2, (0,1.322,s*.0165), Z*s, .0100, (5,5)) for s in (1, -1)]

class Block:
    """The head of the hammer as a surface: S(x, k) for the corners k of its section, 0 to 15, starting in the middle of the side that looks along +y."""
    def __init__(s, secs, seed=0, rough=0.): s.y, s.z, s.c = (curve([(q[0], q[i]) for q in secs]) for i in (1, 2, 3)); s.seed, s.rough = seed, rough
    def __call__(s, x, k, off=0.):
        a, b, c = s.y(x), s.z(x), s.c(x); P = [(a,0),(a,(b-c)*.55),(a,b-c),(a-c*.36,b-c*.36),(a-c,b),((a-c)*.55,b)]; P = P+[(0,b)]+[(-p, q) for p, q in P[:0:-1]]; k = k % 24; p, q = P[k] if k < 12 else (-P[k-12][0], -P[k-12][1])
        n = Vector((0, p/a if abs(p) > a-c*1.01 else 0, q/b if abs(q) > b-c*1.01 else 0)); v = Vector((x, HY+p, q))+(n.normalized() if n.length else n)*off
        return v+Vector((.5*noise.noise(v*23+Vector((s.seed,0,9))), noise.noise(v*19+Vector((s.seed,3,0))), noise.noise(v*19+Vector((5,0,s.seed)))))*s.rough
HY = .770
@model
def breaker(A=None):
    """A hammer that breaketh the rock in pieces (Jeremiah 23:29): a block of hewn stone in iron, on oak. The face that strikes looks along +x."""
    face = .205; hot = lambda v: soft(.02, face, v.x)*(v.y > HY-.16)*(1. if v.x > .13 else .75)+(.35*soft(-.05,-.2,v.x) if v.y > HY-.14 else 0)
    A = Arm('breaker', (HY-.115, HY+.115), lambda y: face, hot); A.note['second'] = -.340
    raw = [(-.215,.046,.044,.022),(-.195,.070,.062,.030),(-.12,.092,.082,.034),(-.03,.104,.096,.036),(.07,.112,.102,.034),(.15,.114,.106,.030),(.19,.108,.100,.030),(.205,.092,.086,.026)]; hewn = [(-.218,.040,.044,.012),(-.205,.056,.056,.016),(-.115,.088,.082,.022),(-.095,.094,.088,.022),(.085,.104,.098,.022),(.105,.112,.106,.024),(.185,.114,.108,.024),(.205,.100,.095,.022)]
    def rock(S, xs, m, tiers, sharp, tone, dish):
        bm = bmesh.new(); T = bm.verts.layers.float.new('tone'); R = [[bm.verts.new(S(x, k)) for k in range(24)] for x in xs]; net(bm, R)
        for r, d in ((R[0], -1), (R[-1], 1)):
            c = sum((v.co for v in r), Vector())/24; I = [bm.verts.new(c+(v.co-c)*.62+X*d*dish+X*S.rough*1.6*noise.noise(v.co*19)) for v in r]; net(bm, [r, I]); o = bm.verts.new(c+X*d*dish*1.2); [bm.faces.new((I[k], I[(k+1) % 24], o)) for k in range(24)]
        for v in bm.verts: v[T] = tone(v.co)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) == 4], quad_method='SHORT_EDGE'); return bm if tiers is None else A.add(bm, m, tiers, sharp)
    chip = lambda v: .93+.17*noise.noise(v*16)
    R1, R2 = Block(raw, 3, .0085), Block(hewn, 7, .0032); rock(R1, [-.215,-.19,-.14,-.09,-.03,.03,.09,.14,.18,.205], 'stone', (1,1), 12, lambda v: .84+.24*noise.noise(v*14), .004)
    xs = [-.218,-.205,-.16,-.115,-.095,-.04,.02,.085,.105,.145,.185,.205]; rock(R2, xs, 'stone', (2,5), 13, chip, .006); tree = BVHTree.FromBMesh(rock(R2, xs, None, None, 0, chip, .006))
    # the haft, and what goes round the block
    n = 26; oak = lambda u, q: .98 if noise.noise(Vector((q*7, u*4.5, 3.))) > -.02 else .76
    A.add(rod([(.004*sin(u*6), -.505+1.393*u, .003*sin(u*4.3+1)) for u in spread(0,1,n)], lambda u: ((.0235+.0045*soft(.12,.0,u)+.0035*soft(.62,.80,u))*(1+.05*sin(u*41)*soft(.7,.5,u)), .0185+.0040*soft(.12,.0,u)+.003*soft(.62,.80,u)), 12, square=2.5, tone=oak), 'twig', ALL, 45, .3, sky=.45)
    def hoop(S, x, w, th, m, tiers, sharp=30, k0=0, k1=24):
        bm = bmesh.new(); net(bm, [[bm.verts.new(S(x+dx, k, o)) for dx, o in ((-w/2,-.004),(-w/2,th*.6),(-w/2+.004,th),(w/2-.004,th),(w/2,th*.6),(w/2,-.004))] for k in list(range(k0, k1))+([k0] if k1-k0 == 24 else [k1])], closed=False); A.add(bm, m, tiers, sharp)
    hoop(Block(raw, 3, .003), .010, .046, .013, 'strut', (1,1), 14)
    for x in (-.105, .095): hoop(R2, x, .036, .0085, 'strut', (2,5))
    for s in (-1, 1):   # straps that hold the block to the haft, a point at the lower end
        z = s*.0208; bm = bmesh.new(); O = [(-.021,HY-.10),(-.021,.505),(-.013,.480),(0,.460),(.013,.480),(.021,.505),(.021,HY-.10)]; q = [[bm.verts.new((x*k, y+(1-k)*.0, z+s*d)) for x, y in O] for k, d in ((1,-.012),(1,.0040),(.80,.0062))]; net(bm, q, caps=(0,1)); A.add(bm, 'strut', (2,5), 30)
        [A.add(turned([(.0072,0),(.0060,.0035),(.0028,.0055),(0,.006)], 8, at=(0,y,z+s*.0058), axis=Z*s), m, t, 60) for y in (.505,.565) for m, t in (('steel', (2,2)), ('gild', (3,5)))]
    for x in (-.105, .095):
        for y in (-.052, .052): [A.add(turned([(.0088,0),(.0074,.0045),(.0035,.0070),(0,.0076)], 9, at=(x,HY+y,s*(R2.z(x)+.0075)), axis=Z*s), m, t, 60) for s in (-1, 1) for m, t in (('steel', (2,2)), ('gild', (3,5)))]
    # 1: tied on with whatever was there
    T1 = BVHTree.FromBMesh(rock(R1, [-.215,-.19,-.14,-.09,-.03,.03,.09,.14,.18,.205], None, None, 0, chip, .004))
    for lean, sh in ((.62, 0), (-.62, .004)):
        u, w = Vector((sin(lean), cos(lean), 0)), Z; P = []
        for a in spread(0, tau, 25):
            d = u*cos(a)+w*sin(a); h = T1.ray_cast(Vector((.0,HY,0))+d*.6, -d); q = h[0] or d*.1; P.append(q+d*(.005+sh+.012*soft(.048,.030,abs(q.x-.010))))
        A.add(rod(P, lambda u: (.0080,.0080), 7, (0,0)), 'cloth', (1,1), 60)
    A.add(wound(.575, .665, lambda y: .0285, .0150, .0050, 12, .82, ((0,0),(.25,.9),(.75,.9))), 'cloth', (1,1), 40)
    # its handle
    for m, t in (('cloth', (1,1)), ('leather', (2,5))): [A.add(wound(a, b, lambda y: .0290, .0260, .0036, 12, .84), m, t, 30) for a, b in ((-.425,-.255), (-.090,.090))]
    for m, t in (('strut', (2,2)), ('gild', (3,5))):
        [A.add(turned([(.022,-.006),(.0325,-.005),(.0348,0),(.0325,.005),(.022,.006)], 14, .85, (0,y,0)), m, t, 46) for y in (-.430,-.250,-.095,.095)]; A.add(turned([(0,-.532),(.016,-.530),(.0290,-.520),(.0360,-.503),(.0350,-.480),(.029,-.470)], 14, .86), m, t, 34)
    A.add(box((0,.888,0), (.040,.026,.010), .002, (1.1,1.4)), 'strut', (1,2), 30)   # the wedge
    # 3: a rim of steel round the face, blue from the fire
    bm = bmesh.new(); rim = [(.150,-.003),(.150,.007),(.156,.0115),(.181,.0115),(.187,.0115),(.1990,.0110),(.2120,.002),(.2125,-.012),(.2060,-.020)]; mats = ('steel','steel','steel','strut','sea','steel','steel','steel')
    r_ = [[bm.verts.new(R2(min(x,.187), k, o if x <= .187 else o)+X*max(x-.187, 0)) for x, o in rim] for k in range(24)]
    for k in range(24): [setattr(bm.faces.new((r_[k][i], r_[(k+1) % 24][i], r_[(k+1) % 24][i+1], r_[k][i+1])), 'material_index', A.mi(mats[i])) for i in range(len(rim)-1)]
    A.add(bm, None, (3,5), 30)
    # 4: a beak behind, for the seams of the rock
    hoop(R2, -.205, .032, .0080, 'gild', (4,5)); f = curve([(0,.0),(.35,-.002),(.7,-.022),(1,-.062)]); w = curve([(0,.050),(.18,.046),(.55,.031),(.85,.013),(1,.002)]); A.add(rod([(-.200-.150*u, HY+f(u), 0) for u in spread(0, 1, 8)], lambda u: (w(u), w(u)*.86), 8, square=3.4, turn=pi/8), 'strut', (4,5), 30)
    # its places
    A.add(turned([(.0225,.604),(.0320,.6065),(.0355,.616),(.0355,.638),(.0320,.6475),(.024,.650)], 16, .90), 'gild', (3,5), 40); [seat(A, 1, (0,.627,s*.0310), Z*s, .0150, (3,5)) for s in (1, -1)]
    A.add(turned([(.050,-.008),(.050,.002),(.044,.010),(.036,.014),(.034,.022),(.029,.026)], 16, .84, (0,HY+.100,0)), 'gild', (3,5), 36); A.add(turned([(.030,.024),(.022,.032),(.0,.036)], 14, .84, (0,HY+.100,0)), 'gild', (3,4), 60); seat(A, 2, (0,HY+.125,0), Y, .0185, (5,5))
    bm = bmesh.new()   # 5: it burns like a fire
    for i in range(7): a = i/7*tau; e = Vector((cos(a), 0, sin(a)*.8)); add(bm, leaf(Vector((0,HY+.106,0))+e*.034, Y*(1. if i % 2 else .62)+e*.85, Y-e*.5, .105, .0190, .0060, .35, rows=(0,.3,.62,1)))
    A.add(bm, 'gild', (5,5), 40, cold=True); cracks(A, R2, tree)
    for m, t in (('gild', (4,4)), ('glow', (5,5))):   # like a hammer, it breaketh, the rock
        for s in (-1, 1):
            for word, y, w in (('כפטיש', .046, .128), ('יפצץ', .000, .100), ('סלע', -.050, .086)):
                put = lambda q, t, y=y, w=w, s=s: (lambda x: Vector((x, HY+y+(t-.5)*.033, s*(max(tree.ray_cast(Vector((x, HY+y, s*.4)), Vector((0,0,-s)))[0].z*s, 0)+.0016))))((w/2-q)*s-.005); A.add(write(word, put, .033, w, (0,0,s)), m, t, 10, 0., False, sky=.85); m == 'gild' and A.add(write(word, lambda q, t: put(q, t)+Vector((.0016,-.0019,-.0009*s)), .033, w, (0,0,s)), 'strut', (4,5), 10, 0., False)
    [tassel(A, (.006*s,-.520,.0), (s*.16,-1,.05*s), .15-.02*s, (5,5), r=.0130) for s in (-1, 1)]; return A
def cracks(A, S, tree):
    """Where it broke once and was mended with gold."""
    rng = random.Random(4); W = [[(.150,3),(.125,5),(.128,8),(.118,11)], [(-.125,1),(-.140,4),(-.128,6),(-.150,9),(-.140,11)], [(.115,13),(.135,16),(.122,19),(.140,22)], [(-.215,22),(-.170,20),(-.150,18),(-.125,16),(-.135,13)], [(.070,1),(.040,2.4),(.052,3.6)], [(-.075,23),(-.050,21.6),(-.062,20.4)], [(.075,8.6),(.048,9.4),(.060,10.6)], [(-.140,4),(-.180,4.6),(-.215,3.4)]]
    for m, t, w, h in (('strut', (2,3), .0034, .0005), ('gild', (4,4), .0058, .0026), ('glow', (5,5), .0055, .0022)):
        bm = bmesh.new()
        for L in W:
            P = []
            for (x0, k0), (x1, k1) in zip(L, L[1:]):
                for i in range(3): u = i/3; P.append((x0+(x1-x0)*u, k0+(k1-k0)*u))
            P.append(L[-1]); rows = []
            for x, k in P:
                v = S(x, int(k)).lerp(S(x, int(k)+1), k-int(k)); d = Vector((0, v.y-HY, v.z)); d.normalize(); hit = tree.ray_cast(v+d*.05, -d); rows.append((hit[0]+Vector((rng.uniform(-.004,.004),0,0)), hit[1]) if hit[0] else (v, d))
            R = []
            for i, (v, n) in enumerate(rows):
                d = (rows[min(i+1, len(rows)-1)][0]-rows[max(i-1, 0)][0]).normalized(); e = d.cross(n).normalized(); k = w*(.35+.65*sin(pi*min(max(i/(len(rows)-1), .06), .94)))*(1+.4*noise.noise(v*60)); R.append([bm.verts.new(q) for q in (v+e*k-n*.001, v+n*(h+.0006), v-e*k-n*.001)])
            net(bm, R, closed=False)
        bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.dot(Vector((0, f.calc_center_median().y-HY, f.calc_center_median().z))) < 0]; A.add(bm, m, t, 50, .3, False, sky=.6)

# ---------------------------------------------------------------- the fifth: a tooth
FW = [(.045,.0235),(.075,.0245),(.12,.0235),(.17,.0205),(.22,.0165),(.265,.0120),(.295,.0078),(.320,.0)]   # half its width
FX = [(.045,.0),(.085,-.0060),(.14,-.0085),(.19,-.0030),(.235,.0120),(.275,.0350),(.300,.0535),(.320,.0740)]   # its middle: a belly, then the hook. The hollow of the hook looks along +x, the way of a blow
FD = [(.045,.0125),(.09,.0112),(.18,.0085),(.26,.0055),(.320,.0008)]
class Tooth(Blade):
    """A tooth is not two halves alike: a round back along -x, the edge ground along the hollow of its hook, and the groove the venom ran in."""
    def __init__(s, k=1.): s.half = curve([(y, w*k) for y, w in FW]); s.cx = curve(FX); s.deep = curve(FD)
    def cut(s, t): return max(1-t**2*.80, 0)**.5*(1 if t > -.999 else 0) if t < .1 else (1-((t-.1)/.9)**1.5)*(1-.01*.80)**.5
    def __call__(s, t, y, side=1, off=0.):
        h = s.deep(y)*s.cut(t); k = soft(.062,.085,y)*soft(.285,.235,y); h -= .0034*k*max(0, 1-((t+.45)/.17)**2)
        return Vector((s.cx(y)+s.half(y)*t, y, side*(h+off) if side else 0))
    def t(s, q): return (q.x-s.cx(q.y))/max(s.half(q.y), 1e-4)
FCOLS = (0,.12,.28,.36,.45,.53,.62,.80,1)
def clearing(A, bm, y):
    """Milk, dulled at the root by the cloud of its tone, and towards the point it grows clear: the light comes through. Each passes into the next ragged, along the grain."""
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        c = f.calc_center_median(); v = c.y+.018*noise.noise(Vector((c.x*170, c.z*260, 2.))); f.material_index = A.mi('tooth' if v < y else 'feather' if v < .283 else 'lilac')
    return bm
def hoop_at(A, c, R, r, m, tiers, seg=8, n=25, turn=0.):
    """A ring that lies in the plane of the weapon."""
    A.add(rod([Vector(c)+Vector((sin(a)*R, cos(a)*R, 0)) for a in spread(0, tau, n)], lambda u: (r, r), seg, (0,0), turn=turn), m, tiers, 50, cold=True)
def scales(y0, y1, r, rows, around=9, flat=.80):
    """The skin of a serpent: scales that lie over each other, their free ends to the butt."""
    bm = bmesh.new()
    for i in range(rows):
        y = y0+(y1-y0)*(i+.5)/rows
        for k in range(around):
            a = (k+.5*(i % 2))/around*tau; e = Vector((cos(a), 0, sin(a)*flat)); n = Vector((cos(a), 0, sin(a)/flat)).normalized(); w = tau*r/around*.60
            add(bm, leaf(e*r+Vector((0, y+(y1-y0)/rows*.8, 0)), -Y+n*.16, n, (y1-y0)/rows*1.65, w*(.62+.38*abs(cos(a))), .0016, 0., rows=(0,.3,.62,1), shape=lambda t: (1-t**2.4*.94)*(.55+.45*soft(0,.35,t))))
    return bm
FVERSE = ('המחצבת רהב', 'מחוללת תנין')   # Isaiah 51:9. That hath cut Rahab, and wounded the dragon: a line for each face
@model
def fang(A=None):
    """Rahab's Fang (Isaiah 51:9): one tooth of a great serpent, its root wound in cord and in the serpent's own skin, a ring at the butt. No guard."""
    B = Tooth(); A = Arm('fang', (.075, .320), B.half, lambda v: soft(.062,.10,v.y)*(.12+.88*soft(.15,.95,B.t(v)))); A.mid = B.cx; ys = spread(.045,.27,24)+[.280,.290,.299,.307,.314,.320]
    cloud = lambda q: .76+.24*soft(.06,.21,q.y)+.05*soft(.6,1.,abs(B.t(q)))
    # 1: as it came out of the jaw: stained at the root, pitted, its edge not yet ground
    rough = lambda q, t, side: Vector((-.0016*max(noise.noise(Vector((q.y*85, 3., 1.))), 0) if t > .99 else 0, 0, side*.0011*noise.noise(Vector((q.x*120, q.y*55, side*4.)))))
    A.add(clearing(A, B.body(ys[::2]+[.320], (0,.28,.45,.62,1), jag=rough, cloud=lambda q: (.70+.30*soft(.06,.23,q.y))*(.94+.12*noise.noise(Vector((q.x*140, q.y*60, q.z*90))))), .262), None, (1,1), 30, .5, False)
    # 2 on: polished, and the grain inside it comes up: long faint lines that run to the point
    grain = water([(0,.12),(.45,.53),(.62,.80)], 3., .085)
    A.add(clearing(A, B.body(ys, FCOLS, grain, lambda k, y, side: {0: .86, 4: .84, 6: .90}.get(k, 1.), cloud=cloud), .232), None, (2,5), 32, .25, False)
    # the groove, with what is left of the venom in it
    yg = spread(.066,.262,18); gw = lambda y: .085*soft(.066,.09,y)*soft(.262,.21,y)+.004
    for m, t, o in (('strut', (1,1), .0003), ('drupe', (2,3), .0004), ('laurel', (4,4), .0005), ('glowblue', (5,5), .0005)):
        A.add(B.skin(A, yg, (lambda y: -.45-gw(y), lambda y: -.45+gw(y)), (m,), o if t[0] < 5 else .0004, mirror=False, tones=(.80,) if t[0] < 4 else None), None, t, 40, 0., False)
    # the edge ground along the hollow: it takes the light
    A.add(B.skin(A, [y for y in ys if .07 < y < .316], (lambda y: 1-.17*soft(.07,.11,y)-.01, .995), ('pearl',), .0003, mirror=False), None, (2,5), 40, 0., False)
    # 4: its verse, cut into the flat and filled with gold. 5: it burns
    yb = spread(.064,.232,14); bed = lambda k: (lambda y: .22+k*soft(.064,.078,y)*soft(.232,.205,y))
    A.add(B.skin(A, yb, (bed(-.43), bed(.43)), ('strut',), .0003, mirror=False, tones=(.92,)), None, (4,5), 40, 0., False)
    A.add(B.skin(A, yb, (bed(.45), bed(.53)), ('gild',), .0007, mirror=False), None, (4,5), 40, 0., False)
    for m, t in (('gild', (4,4)), ('halo', (5,5))):
        for side, text, y0, y1 in ((1, FVERSE[0], .075, .218), (-1, FVERSE[1], .072, .222)):
            put = lambda s, u, side=side, y0=y0: (lambda y: B(max(min(.22+side*(u-.5)*.0150/B.half(y), .9), -.9), y, side, .0009))(y0+s)
            A.add(write(text, put, .0150, y1-y0, (0,0,side)), m, t, 10, 0., False, sky=.9)
    # the grip: the root of the tooth, the serpent's skin round it
    r = lambda y: .0148+.0022*sin(pi*soft(-.070,.050,y))+.0016*soft(-.02,-.062,y)
    A.add(rod([(0,y,0) for y in spread(-.066,.056,9)], lambda u: (r(-.066+.122*u)*.98, r(-.066+.122*u)*.80), 14), 'tooth', ALL, 50)
    # 1: rough cord, wound crosswise, the ends hanging
    for m, back, ph in (('twig', False, 0), ('leather', True, 1)): A.add(wound(-.062, .050, lambda y: r(y)*(1.07+.03*ph), .0250, .0026, 11, .80, ((0,0),(.18,1),(.46,.8),(.52,0)), back=back), m, (1,1), 40)
    A.add(rod([(.012,-.060,.010),(.021,-.072,.012),(.022,-.096,.011),(.018,-.112,.012)], lambda u: (.0026, .0026), 6), 'twig', (1,1), 60)
    # 2 on: the skin, and scarlet-dyed cord at both ends of it
    A.add(rod([(0,y,0) for y in spread(-.060,.048,9)], lambda u: (r(-.060+.108*u)*1.05, r(-.060+.108*u)*.87), 16), 'worm', ALL, 50)
    A.add(scales(-.040, .030, .0174, 7), 'worm', (2,3), 40, .4); A.add(scales(-.040, .030, .0174, 7), 'scale', (4,5), 40, .4)
    for a, b in ((-.064,-.040), (.030,.053)):
        for m, t in (('leather', (2,4)), ('house', (5,5))): A.add(wound(a, b, lambda y: r(y)*1.09, .0072, .0028, 12, .82), m, t, 40)
    for m, t in (('gild', (4,5)),): A.add(rod([(cos(a)*r(y)*1.20, y, sin(a)*r(y)*1.20*.82) for a, y in ((u*tau*2.5, -.038+.066*u) for u in spread(0,1,41))], lambda u: (.0013, .0013), 5), m, t, 60, cold=True)
    # where tooth and grip meet: cord, then a collar of gold with claws that hold the tooth like a stone
    A.add(wound(.050, .066, lambda y: B.half(y)*1.07+.0008, .0062, .0030, 16, .60), 'twig', (1,2), 40)
    A.add(turned([(.0215,.046),(.0258,.049),(.0272,.056),(.0262,.062),(.0238,.065)], 18, .60, (0,0,0)), 'gild', (3,5), 40)
    bm = bmesh.new()
    for side in (1, -1):
        for t, L in ((-.72,.030), (0,.022), (.60,.026)): p = B(t, .062, side, .0008); add(bm, leaf(p, (t*.12, 1, -side*.10), (0,0,side), L, .0055, .0022, 0., rows=(0,.35,.7,1), shape=lambda u: 1-u**1.5*.96))
    A.add(bm, 'gild', (3,5), 40, cold=True); [seat(A, 1, (0,.056,s*.0158), Z*s, .0072, (3,5), stone='tooth') for s in (1, -1)]
    # the butt: a ring, of horn, then of gold
    c = (0,-.0840,0)
    for m, t, q, R in (('twig', (1,1), .0042, .0140), ('tooth', (2,2), .0044, .0145), ('gild', (3,5), .0044, .0150)): hoop_at(A, c, R, q, m, t, 8, 25)
    for m, t in (('strut', (1,2)), ('gild', (3,5))): A.add(turned([(.0150,-.060),(.0188,-.063),(.0196,-.067),(.0150,-.070),(.0080,-.074)], 16, .82), m, t, 40)
    # 5: a second place in the eye of the ring, and new cloth
    hoop_at(A, c, .0068, .0022, 'gild', (5,5), 6, 17); [seat(A, 2, (0,-.0840,s*.0012), Z*s, .0062, (5,5), stone='tooth', claws=4) for s in (1, -1)]
    tassel(A, (0,-.101,0), (.28,-1,0), .085, (5,5), r=.0105); tassel(A, (-.009,-.098,0), (-.30,-1,0), .066, (5,5), r=.0085)
    return A

# ---------------------------------------------------------------- the same from some metres on. What shows in the outline is there, what is written is a line of light
def wide(pts, k): return curve([(y, w*k) for y, w in pts])   # a little broader than it is, or it is a hair at 20 m
def edge_of(A, W, D, ys, m, bed, tone=.96, flat=None):
    """A blade with a ridge, its blue edge, and from tier 4 a line of gold in a dark bed. bed: (from, to, t). flat: of what it is from tier 2 on."""
    B = Blade(W, D, lambda t: 1-t*.30 if t < .70 else .79*(1-t)/.30); A.add(B.body(ys, (0,.70,1), cloud=shade(W, .60 if flat else .78, .65)), m, (1,1), 20, .4, False); A.add(B.body(ys, (0,.70,1), cloud=lambda q: tone), flat or m, (2,5), 20, .3, False)
    A.add(B.skin(A, ys, (.74,.90,1.03), ('sea','steel'), .0008, tones=(.74,1.)), None, (3,5), 40, 0., False)
    if flat: A.add(B.skin(A, ys, (.84,1.03), ('steel',), .0008), None, (2,2), 40, 0., False)
    a, b, t = bed; yb = [a, a+(b-a)*.1, a+(b-a)*.85, b]; k = lambda q: (lambda y: q*(a+.001 < y < b-.001)); A.add(B.skin(A, yb, (lambda y: -k(t)(y), k(t)), ('strut',), .0012, mirror=False), None, (4,5), 40, 0., False)
    for q, i in (('gild', (4,4)), ('halo', (5,5))): A.add(B.skin(A, yb, (lambda y: -k(t*.45)(y), k(t*.45)), (q,), .0024, mirror=False), None, i, 40, 0., False)
def moon_far(A, pts, w): A.add(add(rod([(x,y,0) for x, y in pts], lambda u: (w*(1-u)**.5+.0008, w*.62*(1-u)**.5+.0008), 4, (0,0)), rod([(-x,y,0) for x, y in pts], lambda u: (w*(1-u)**.5+.0008, w*.62*(1-u)**.5+.0008), 4, (0,0))), 'gild', (4,5), 100, cold=True)
def leaves_far(A, L, th=.006):
    """L: [(from, towards, how long, how wide)], for both sides."""
    bm = bmesh.new(); [add(bm, leaf((s*p[0],p[1],0), (s*d[0],d[1],0), Z, l, w, th, rows=(0,.45,1))) for p, d, l, w in L for s in (-1, 1)]; A.add(bm, 'gild', (5,5), 100, cold=True)
def pair(A, make, m1, m2='gild', sharp=50): A.add(make(), m1, (1,2), sharp); A.add(make(), m2, (3,5), sharp)
@model
def sword_far():
    W = wide([(.10,.034),(.22,.030),(.42,.034),(.66,.043),(.80,.043),(.93,.033),(1.03,.016),(1.085,.0)], 1.15); A = Arm('sword_far', (.13, 1.085), W); edge_of(A, W, lambda y: .0075, [.084,.22,.42,.66,.80,.93,1.03,1.085], 'steel', (.13,.80,.40), LO, FLAT)
    A.add(rod([(0,-.09,0),(0,0,0),(0,.085,0)], lambda u: (.0190,.0160), 6), 'cloth', ALL, 70)
    pair(A, lambda: rod([(x,y,0) for x, y in ((-.126,.170),(-.113,.126),(-.076,.093),(0,.083),(.076,.093),(.113,.126),(.126,.170))], lambda u: ((.003,.003) if u in (0,1) else (.0165,.0130)), 5), 'strut'); pair(A, lambda: turned([(0,-.150),(.012,-.142),(.026,-.112),(.012,-.086)], 7), 'strut')
    moon_far(A, [(.012,.080),(.064,.058),(.086,-.004),(.074,-.036)], .0160); leaves_far(A, [((.030,.120),(.95,1),.095,.021), ((.032,.180),(.75,1),.090,.019), ((.030,.235),(.45,1),.085,.017)])
    A.add(turned([(0,.0),(.012,.02),(.017,.075),(0,.080)], 6, at=(.004,-.150,0), axis=-Y), 'house', (5,5), 50); return A
@model
def gideon_far():
    W = wide([(.12,.030),(.27,.030),(.325,.036),(.37,.052),(.44,.056),(.75,.052),(1.02,.050),(1.10,.047),(1.17,.032),(1.225,.0)], 1.12); A = Arm('gideon_far', (.36, 1.225), W); D = lambda y: .0105; ys = [.105,.30,.38,1.02,1.12,1.18,1.225]; edge_of(A, W, D, ys, 'steel', (.335,1.,.36), LO, FLAT)
    A.add(Blade(W, D, lambda t: 1-t*.30 if t < .70 else .79*(1-t)/.30).skin(A, [.335,.40,.92,1.], (lambda y: -.30*(.34 < y < .99), 0, lambda y: .30*(.34 < y < .99)), ('gild','gild'), .0010, mirror=False), None, (1,3), 40, 0., False)
    A.add(rod([(0,-.41,0),(0,-.13,0),(0,.085,0)], lambda u: (.0205,.0170), 6), 'leather', ALL, 70); w = curve([(0,.0120),(.6,.0185),(1,.0345)])
    for s in (-1, 1):
        c = [(s*x,y,0) for x, y in ((0,.098),(.085,.084),(.150,.118),(.170,.198))]; A.add(rod(c, lambda u: (w(u)*1.12, w(u)*.9), 5, (0,1)), 'tooth', ALL, 70); d = Vector((s*.21,1,0)).normalized(); pair(A, lambda: turned([(.031,-.012),(.0400,.001),(.030,.003)], 5, .8, c[-1], d), 'strut')
        for m, t in (('steel', (1,2)), ('gild', (3,3))): A.add(rod([(s*.022,.262,0),(s*.064,.280,0),(s*.084,.328,0)], lambda u: (.0120*(1-u)+.0006, .0080*(1-u)+.0006), 3, (0,0)), m, t, 100, cold=True)
    pair(A, lambda: turned([(0,-.028),(.033,.0),(0,.040)], 6, .72, (0,.100,0)), 'strut'); pair(A, lambda: rod([(sin(a)*.064, -.472-cos(a)*.064, 0) for a in spread(0, tau, 9)], lambda u: (.0125,.0135), 4, (0,0), turn=pi/4), 'strut')
    for m, t in (('house', (1,2)), ('gild', (3,4)), ('glow', (5,5))): A.add(turned([(.006,.060),(.007,.014),(.019,-.018),(0,-.062)], 4, .5, (0,-.472,0)), m, t, 60)
    moon_far(A, [(.016,.252),(.088,.262),(.130,.336),(.122,.384)], .0200); leaves_far(A, [((R*sin(a),-.472-R*cos(a)),(sin(a),-cos(a)),.074,.017) for R in (.066,) for a in (.45,1.25,2.05)], .008)
    [A.add(turned([(0,.02),(.012,.05),(.018,.125),(0,.130)], 4, at=(s*.046,-.52,0), axis=(s*.1,-1,0)), 'house', (5,5), 50) for s in (-1, 1)]; return A
@model
def abishai_far():
    W = wide([(1.330,.013),(1.372,.026),(1.42,.047),(1.475,.056),(1.54,.053),(1.63,.041),(1.72,.024),(1.785,.010),(1.815,.0)], 1.22); A = Arm('abishai_far', (1.360, 1.815), W, lambda v: soft(1.24,1.44,v.y)*(.30+.70*soft(.25,1.,abs(v.x)/max(W(v.y), 1e-3)) if v.y > 1.33 else .30)); edge_of(A, W, lambda y: .013 if y < 1.7 else .008, [1.33,1.372,1.42,1.475,1.54,1.63,1.72,1.815], 'copper', (1.38,1.73,.55), .74)
    A.add(rod([(0,y,0) for y in (-.575,-.2,.3,.8,1.10)], lambda u: (.0215-.002*u,)*2, 6), 'leather', ALL, 70); A.add(rod([(0,1.05,0),(0,1.20,0)], lambda u: (.0255,.0255), 6), 'house', ALL, 70); A.add(turned([(.0215,1.195),(.0180,1.30),(.006,1.39)], 6), 'copper', ALL, 70)
    A.add(turned([(.026,1.212),(.030,1.244),(.026,1.275)], 7), 'gild', (3,5), 50); [A.add(rod([(0,q-.075,0),(0,q+.065,0)], lambda u: (.0225,.0225), 6), 'cloth', (2,5), 70) for q in (0, .44)]
    for t, L, r in (((1,2),.13,.014), ((3,5),.17,.018)): A.add(turned([(0,.0),(.007,L*.40),(r,L*.98),(0,L)], 6, at=(.033,1.108,.012), axis=(.1,-1,.02)), 'house', t, 50)
    A.add(turned([(0,-.585),(.0075,-.555),(.0235,-.530),(.0235,-.455)], 6), 'copper', (2,2), 50); A.add(turned([(0,-.585),(.0075,-.555),(.0235,-.530),(.0235,-.455)], 6), 'gild', (3,5), 50); moon_far(A, [(.008,1.302),(.074,1.306),(.110,1.372),(.102,1.420)], .0165); leaves_far(A, [((.014,1.292),(.95,-.12),.128,.021), ((.018,1.262),(.72,-.70),.104,.018)]); return A
@model
def breaker_far():
    face = .205; A = Arm('breaker_far', (HY-.115, HY+.115), lambda y: face, lambda v: soft(.02, face, v.x)*(v.y > HY-.16)*(1. if v.x > .13 else .75)+(.35*soft(-.05,-.2,v.x) if v.y > HY-.14 else 0))
    def ring(x, a, b, c): return [Vector((x, HY+p, q)) for p, q in ((a,b-c),(a-c,b),(c-a,b),(-a,b-c),(-a,c-b),(c-a,-b),(a-c,-b),(a,c-b))]
    def shell(R, caps=(0,0)): bm = bmesh.new(); return net(bm, [[bm.verts.new(q) for q in r] for r in R], caps=caps)
    A.add(shell([ring(-.212,.048,.046,.022), ring(-.12,.090,.082,.030), ring(.07,.112,.102,.032), ring(.19,.108,.100,.030), ring(.205,.090,.086,.026)], (1,1)), 'stone', (1,1), 24); A.add(shell([ring(-.215,.046,.048,.014), ring(-.115,.088,.082,.022), ring(.105,.111,.105,.024), ring(.205,.110,.104,.024)], (1,1)), 'stone', (2,5), 24)
    A.add(shell([ring(-.013,.118,.112,.036), ring(.033,.122,.114,.036)]), 'strut', (1,1), 24); [A.add(shell([ring(x-.018,a,b,.026), ring(x+.018,a,b,.026)]), 'strut', (2,5), 24) for x, a, b in ((-.105,.100,.094), (.095,.119,.113))]
    A.add(shell([ring(.150,.120,.114,.026), ring(.185,.122,.116,.026)]), 'steel', (3,5), 24); A.add(shell([ring(.185,.122,.116,.026), ring(.208,.114,.108,.024), ring(.211,.092,.086,.020)]), 'sea', (3,5), 24); A.add(shell([ring(.180,.100,.094,.020), ring(.206,.098,.092,.020)], (0,1)), 'stone', (3,5), 24, 0., sky=.8)
    A.add(rod([(-.200-.150*u, HY+d, 0) for u, d in ((0,0),(.5,-.010),(1,-.062))], lambda u: (.060*(1-u)**.75+.002, .052*(1-u)**.75+.002), 4, (0,0), square=2., turn=pi/4), 'strut', (4,5), 30); A.add(shell([ring(-.212,.062,.062,.016), ring(-.182,.072,.070,.018)]), 'gild', (4,5), 40)
    leaves_far(A, [((.012,HY+.110),(.25,1),.105,.022), ((.026,HY+.106),(1,.8),.105,.022)], .012)
    A.add(rod([(0,-.51,0),(0,.1,0),(0,.70,0)], lambda u: (.0255,.0215), 6), 'twig', ALL, 65); A.add(rod([(0,.66,0),(0,.888,0)], lambda u: (.026,.022), 6), 'twig', (1,2), 70); [A.add(rod([(0,a,0),(0,b,0)], lambda u: (.0290,.0245), 6), m, t, 70) for a, b in ((-.425,-.255), (-.09,.09)) for m, t in (('cloth', (1,1)), ('leather', (2,5)))]
    [A.add(box((0,.575,s*.0225), (.040,.21,.007), 0), 'strut', (2,5), 30) for s in (-1, 1)]; A.add(turned([(.034,.606),(.037,.627),(.034,.648)], 7), 'gild', (3,5), 50); A.add(turned([(.052,-.006),(.036,.018),(0,.038)], 7, .85, (0,HY+.1,0)), 'gild', (3,5), 50); A.add(turned([(0,-.532),(.034,-.505),(.028,-.474)], 6), 'gild', (3,5), 50)
    for m, t in (('gild', (4,4)), ('glow', (5,5))):
        bm = bmesh.new()
        for s in (-1, 1):
            for y, w in ((.046,.128), (.0,.100), (-.046,.086)): q = [bm.verts.new((x*w/2-.005, HY+y+j*.011, s*(.0985+.05*x*w))) for x, j in ((-1,-1),(1,-1),(1,1),(-1,1))]; bm.faces.new(q if s > 0 else q[::-1])
            q = [bm.verts.new((x, HY+y, s*(b+.0015))) for x, y, b in ((.128,-.085,.107),(.138,-.02,.108),(.126,.085,.107),(.120,.0,.1065))]; bm.faces.new(q if s > 0 else q[::-1])
        A.add(bm, m, t, 40, 0., False, sky=.9)
    [A.add(turned([(0,.02),(.012,.05),(.018,.13),(0,.135)], 5, at=(0,-.52,0), axis=(s*.16,-1,.05*s)), 'house', (5,5), 50) for s in (-1, 1)]; return A

@model
def fang_far():
    B = Tooth(1.14); A = Arm('fang_far', (.075, .320), B.half, lambda v: soft(.062,.10,v.y)*(.12+.88*soft(.15,.95,B.t(v)))); A.mid = B.cx; ys = [.045,.09,.14,.19,.232,.262,.29,.308,.320]
    A.add(clearing(A, B.body(ys, (0,.45,1), cloud=lambda q: .72+.28*soft(.06,.23,q.y)), .262), None, (1,1), 35, .4, False)
    A.add(clearing(A, B.body(ys, (0,.45,1), cloud=lambda q: .86+.14*soft(.07,.2,q.y)), .232), None, (2,5), 35, .3, False)
    A.add(rod([(0,y,0) for y in (-.066,-.01,.056)], lambda u: (.0190, .0155), 6), 'worm', ALL, 70); A.add(wound(-.050,.030, lambda y: .0192, .025, .002, 6, .82), 'twig', (1,1), 70)
    for m, t in (('leather', (2,4)), ('house', (5,5))): A.add(rod([(0,.030,0),(0,.054,0)], lambda u: (.0208, .0170), 6), m, t, 70)
    A.add(turned([(.021,.046),(.0285,.056),(.023,.066)], 8, .62), 'gild', (3,5), 50)
    for m, t in (('strut', (1,2)), ('gild', (3,5))): hoop_at(A, (0,-.0840,0), .0145, .0050, m, t, 4, 9, pi/4)
    for q, i in (('gild', (4,4)), ('halo', (5,5))): A.add(B.skin(A, [.072,.09,.16,.205,.225], (lambda y: .22-.20*(.075 < y < .22), lambda y: .22+.20*(.075 < y < .22)), (q,), .0012, mirror=False), None, i, 40, 0., False)
    A.add(turned([(0,.0),(.006,.03),(.0125,.082),(0,.085)], 5, at=(.004,-.100,0), axis=(.28,-1,0)), 'house', (5,5), 50); return A

if __name__ == '__main__':
    for n in ([q for a in sys.argv[1:] for q in ((a,) if a.endswith('_far') else (a, a+'_far'))] or REG):
        A = REG[n](); p = A.save(); V, T, M, lo, hi = count(p); far = n.endswith('_far')
        print('ARM %-12s corners %5d of %s   for each tier %s   triangles %s' % (n, V[0], '1200' if far else '14000', V[1:], T[1:])); print('    materials %s\n    in Godot from (%.3f, %.3f, %.3f) to (%.3f, %.3f, %.3f)' % (' '.join(M), *lo, *hi)); fits = V[0] <= (1200 if far else 14000) and max(V[1:]) <= 9000; fits or print('    TOO MANY CORNERS')
        g = lambda v: '(%.3f, %.3f, %.3f)' % (v[0], v[2], -v[1])   # as Godot reads it
        if not far:
            print('    second hand at y %+.3f, which is %s in Godot. The edge from y %.3f to %.3f' % (A.note['second'], g(Vector((0, A.note['second'], 0))), *A.edge)) if 'second' in A.note else print('    one hand. The edge from y %.3f to %.3f' % A.edge)
            for k, q in sorted((k, q) for k, q in A.note.items() if k.startswith('setting')): print('    %s: %s' % (k, '   '.join('%s looks %s radius %.4f' % (g(a), g(n_), r) for a, n_, r in q)))
