"""The people: one anatomical body (human.npz) dressed in layers that are cut from its own surface, so everything fits.
Every vertex carries two joints and a weight (UV), and baked wear and shade (colour). See docs/art/people.md, "Movement".
Usage: python tools/blender/people.py [worker trooper champion pilgrim]"""
import bisect, sys, os, math, numpy as np, bpy, bmesh
from mathutils import Vector, Matrix, noise
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import mat, shade, DRAFT
import places
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../assets/models')
D = np.load(os.path.join(HERE, 'human.npz')); BV, BW = D['v'], D['w']; J = ['body','torso','head','cape','armL','foreL','legL','shinL','armR','foreR','legR','shinR','w1','w2','footL','footR']
used = sorted({i for f in D['body'] for i in f}); KD = KDTree(len(used)); [KD.insert(BV[i], i) for i in used]; KD.balance()
CLOTH = (17, 21)   # columns and rows of the simulated cloth, native/src/cloth.rs
sin, cos, pi, tau, rad = math.sin, math.cos, math.pi, math.tau, math.radians

_nm = bpy.data.meshes.new('n'); _nm.from_pydata(BV.tolist(), [], [list(dict.fromkeys(int(i) for i in f)) for f in D['body']]); BN = [v.normal.copy() for v in _nm.vertices]
def weights(p, n, k=4):
    """Joints of the nearest skin that faces the same way, so a cuff never sticks to the thigh beside it."""
    w = np.zeros(16); near = [q for q in KD.find_n(p, 40) if BN[q[1]].dot(n) > .35] or KD.find_n(p, k)
    for co, i, d in near[:k]: w += BW[i] / (d + .004)
    return w / w.sum()
FORE, ARM, REST = [5, 9], [4, 8], [0, 1, 6, 7, 10, 11, 14, 15]
def skin(bm):
    """Weights for a whole piece. A forearm never touches trunk or leg, so where a piece says it does, the smaller patch is wrong."""
    if not bm.verts: return []
    bm.verts.ensure_lookup_table(); bm.verts.index_update(); W = np.array([weights(v.co, v.normal) for v in bm.verts])
    for i, v in enumerate(bm.verts):   # no sleeve is this far from its arm
        if v.co.z > .86 and W[i, FORE].sum() > .02 and math.hypot(abs(v.co.x) - .239, v.co.y + .03*smooth(1.16, .82, v.co.z)) > .062: W[i, FORE] = 0; W[i] = W[i]/W[i].sum() if W[i].sum() > .1 else np.eye(16)[1 if v.co.z > 1.05 else 0]
    for _ in range(6):
        fore = W[:, FORE].sum(1) > .02; rest = W[:, REST].sum(1) > .55; comp = -np.ones(len(W), int); size = []; touch = []
        for a in range(len(W)):
            if comp[a] >= 0 or not (fore[a] or rest[a]): continue
            comp[a] = len(size); todo = [a]; n = 0; t = set(); kind = fore[a]
            while todo:
                i = todo.pop(); n += 1
                for e in bm.verts[i].link_edges:
                    j = e.other_vert(bm.verts[i]).index
                    if not (fore[j] or rest[j]): continue
                    if fore[j] != kind: t.add(j)
                    elif comp[j] < 0: comp[j] = comp[a]; todo.append(j)
            size.append(n); touch.append(t)
        bad = {c for c in range(len(size)) for j in touch[c] if size[c] < size[comp[j]]}
        if not bad: break
        ok = [i for i in range(len(W)) if comp[i] not in bad]; kd = KDTree(len(ok)); [kd.insert(bm.verts[i].co, i) for i in ok]; kd.balance()
        for i in range(len(W)):
            if comp[i] in bad:
                off = FORE + ARM if fore[i] else REST; w = W[i].copy(); w[off] = 0
                if w.sum() < .2: w = W[kd.find(bm.verts[i].co)[1]].copy()
                W[i] = w / w.sum()
    legs = [6, 7, 14, 10, 11, 15]; low = [v.co.z < .80 and W[v.index, legs].sum() > .5 for v in bm.verts]; seen = set()   # knees nearly touch: a piece belongs to the leg most of it is on, or a strap spans both
    for a in range(len(W)):
        if not low[a] or a in seen: continue
        seen.add(a); todo = [a]; piece = []
        while todo:
            i = todo.pop(); piece.append(i)
            for e in bm.verts[i].link_edges:
                j = e.other_vert(bm.verts[i]).index
                if low[j] and j not in seen: seen.add(j); todo.append(j)
        l, r = W[np.ix_(piece, legs[:3])].sum(), W[np.ix_(piece, legs[3:])].sum()
        if min(l, r) < .35*max(l, r):
            good, bad = (legs[:3], legs[3:]) if l > r else (legs[3:], legs[:3])
            for i in piece: W[i, good] += W[i, bad]; W[i, bad] = 0
    return W
_arm = [i for i in used if BW[i][FORE + ARM].sum() > .6]; ARMS = KDTree(len(_arm)); [ARMS.insert(BV[i], i) for i in _arm]; ARMS.balance()
HEAD = Vector((0, .02, 1.665)); _sk = {}
_bt = BVHTree.FromPolygons([Vector(p) for p in BV], [[int(i) for i in dict.fromkeys(f)] for f in D['body']])
_st = BVHTree.FromPolygons([Vector(p) for p in BV], [[int(i) for i in dict.fromkeys(f)] for f in D['tights']])
def skull(a, b, soft=6):
    """How far the head reaches from its middle in one direction, without nose, lips and ears."""
    k = (round(a, 1), round(b, 1), soft)
    if k not in _sk:
        r = []
        for x in (-2, -1, 0, 1, 2):
            for y in (-2, -1, 0, 1, 2):
                A, B = rad(a + x*soft), rad(min(max(b + y*soft, -60), 89)); h = _bt.ray_cast(HEAD + Vector((sin(A)*cos(B), cos(A)*cos(B), sin(B)))*.35, -Vector((sin(A)*cos(B), cos(A)*cos(B), sin(B))), .30); r.append(.35 - h[3] if h[0] else .10)
        r.sort(); _sk[k] = sum(r[6:19])/13
    return _sk[k]
def smooth(a, b, x): t = min(max((x-a)/(b-a), 0), 1); return t*t*(3-2*t)

SOFT = ('cloth', 'wool')   # shade is baked with the arms down. Loose cloth keeps half its light, hands nearly as much, or they stay black when an arm lifts
class Person:
    def __init__(s, name): bpy.ops.wm.read_factory_settings(use_empty=True); s.name = name; s.l = []; s.side = {}; s.trim = {}; s.seen = {}; s.soft = SOFT
    def add(s, m, bm, joint=None, wear=1., smooth_=True, solid=False):
        """joint: name for a rigid part, None follows the skin under it."""
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces) if solid else None
        for f in bm.faces: f.smooth = smooth_
        s.l.append([m, bm, joint, min(wear, .1) if m in ('hair', 'hairlight', 'band') or m == 'leather' and joint == 'head' else wear]); return s
    def body(s, which='body'):
        bm = bmesh.new(); vs = [bm.verts.new(p) for p in BV]
        for f in D[which]: q = [vs[i] for i in dict.fromkeys(f)]; len(q) > 2 and bm.faces.new(q)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.normal_update(); return bm
    def cut(s, bm, planes):
        for co, no in planes: bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=co, plane_no=no, clear_outer=True, dist=1e-5)
        return bm
    def keep(s, bm, f): bmesh.ops.delete(bm, geom=[q for q in bm.faces if not f(q.calc_center_median())], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); return bm
    def relax(s, bm, n, k=.5):
        for _ in range(n): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=k, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.normal_update(); return bm
    def puff(s, bm, f):
        n = {v: v.normal.copy() for v in bm.verts}
        for v in bm.verts: v.co += n[v] * (f(v.co) if callable(f) else f)
        bm.normal_update(); return bm
    def fine(s, bm, n=1): bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True, smooth=.6); bm.normal_update(); return bm
    def plate(s, m, where, planes, off, thick, bevel=.004, relax=6, fine=0, joint=None, only=None, shape=None, press=None):
        """Hard or soft piece cut out of the skin: `where` picks faces, planes give clean edges, then it gets a thickness."""
        bm = s.keep(s.body('tights'), where); s.relax(bm, relax); fine and s.fine(bm, fine); s.cut(bm, planes); s.puff(bm, off); s.clear(bm, off if not callable(off) else .02); press and s.puff(bm, press); shape and [setattr(v, 'co', shape(v.co)) for v in bm.verts]
        s.thicken(bm, thick); s.rim(bm, bevel)
        if only: s.side[len(s.l)] = only
        return s.add(m, bm, joint)
    def clear(s, bm, off):
        """Lifts a relaxed piece until no point of it is closer than `off` to the skin."""
        for _ in range(2):
            for v in bm.verts:
                h = _st.find_nearest(v.co)
                if h[0]: d = (v.co - h[0]).dot(h[1]); v.co += h[1]*max(off - d, 0)
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=.3, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.normal_update()
    def thicken(s, bm, t):
        """Adds an inner skin `t` below this one and closes the rim. Even on slivers nothing runs away, unlike bmesh.ops.solidify."""
        bmesh.ops.dissolve_degenerate(bm, dist=.0012, edges=bm.edges[:]); bm.normal_update(); fs = bm.faces[:]; rim = [(e.verts[0], e.verts[1], e.link_faces[0]) for e in bm.edges if len(e.link_faces) == 1]; low = {v: bm.verts.new(v.co - v.normal*t) for v in bm.verts[:]}
        for f in fs: bm.faces.new([low[v] for v in reversed(f.verts)])
        for a, b, f in rim:
            q = [l.vert for l in f.loops]; i = q.index(a); a, b = (a, b) if q[(i+1)%len(q)] is b else (b, a); bm.faces.new((b, a, low[a], low[b]))
        bm.normal_update(); return bm
    def dome(s, m, u, v, off, thick, res=(24, 8), joint='head', soft=6, edge=None, shape=None, bevel=.0025):
        """Shell over the head, seen from its middle. u: left to right in degrees, 0 is straight ahead. v: height in degrees. off may follow (u, v)."""
        bm = bmesh.new(); X, Y = res; G = []
        for j in range(Y+1):
            G.append([])
            for i in range(X+1):
                a = u[0] + (u[1]-u[0])*i/X; b = v[0] + (v[1]-v[0])*j/Y
                if edge: a, b = edge(a, b, i/X*2-1, j/Y)
                r = skull(a, b, soft); d = Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b)))); G[-1].append(bm.verts.new(HEAD + d*(r + (off(a, b) if callable(off) else off))))
        for a, b in zip(G, G[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(X)]
        if u[1]-u[0] >= 360: bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
        bm.normal_update(); shape and [setattr(q, 'co', shape(q.co)) for q in bm.verts]
        c = sum((f.normal.dot(f.calc_center_median()-HEAD) for f in bm.faces)); c < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); s.thicken(bm, thick); s.rim(bm, bevel); return s.add(m, bm, joint)
    def rim(s, bm, bevel):
        if bevel: es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .9 and e.calc_length() > .001]; bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=2, profile=.6, affect='EDGES', clamp_overlap=True)
    # plain shapes, placed in the rest pose
    def tube(s, m, pts, r, seg=10, joint=None, r2=None, flat=1.):
        P = [Vector(p) for p in pts]; n = len(P); bm = bmesh.new(); R = []; ref = Vector((.3,.2,1)).normalized()
        for i, p in enumerate(P):
            d = (P[min(i+1,n-1)] - P[max(i-1,0)]).normalized(); x = d.cross(ref).normalized(); y = d.cross(x); q = r + ((r2 if r2 is not None else r) - r)*i/(n-1); R.append([bm.verts.new(p + x*cos(k/seg*tau)*q + y*sin(k/seg*tau)*q*flat) for k in range(seg)])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i])) for i in range(seg)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return s.add(m, bm, joint, solid=True)
    def lathe(s, m, prof, at, rot=(0,0,0), seg=24, joint=None, scale=(1,1,1)):
        bm = bmesh.new(); R = [[bm.verts.new((r*cos(i/seg*tau), r*sin(i/seg*tau), z)) for i in range(seg)] for r, z in prof]
        for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i])) for i in range(seg)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.scale(bm, verts=bm.verts, vec=scale); from mathutils import Euler
        bm.transform(Matrix.Translation(at) @ Euler([rad(a) for a in rot]).to_matrix().to_4x4()); return s.add(m, bm, joint, solid=True)
    def box(s, m, at, size, rot=(0,0,0), joint=None, bevel=.006, taper=(1,1)):
        from mathutils import Euler
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts: t = v.co.z > 0; v.co = Vector((v.co.x*size[0]*(taper[0] if t else 1), v.co.y*size[1]*(taper[1] if t else 1), v.co.z*size[2]))
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, profile=.6, affect='EDGES', clamp_overlap=True); bm.transform(Matrix.Translation(at) @ Euler([rad(a) for a in rot]).to_matrix().to_4x4()); return s.add(m, bm, joint, solid=True)
    def cloth(s, m, thick=.010):
        """A flat grid whose vertices are placed by the cloth simulation: UV.x 1..2 across, UV.y down, colour alpha the side."""
        s.sheet = (m, thick); return s
    def save(s, folder='', count=None):
        """count: only the first so many layers are saved. The others were there to cast their shade."""
        count = len(s.l) if count is None else count; W = [None if q[2] or k >= count else skin(q[1]) for k, q in enumerate(s.l)]
        for k, side in s.side.items():   # pieces that say where they belong never follow the other side
            bm, w = s.l[k][1], W[k]
            if w is None or not len(w): continue
            if side == 'soft':   # gives way evenly from shoulder to arm
                bm.verts.ensure_lookup_table(); near = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
                for _ in range(40): w = np.array([(w[i] + w[q].mean(0))/2 for i, q in enumerate(near)])
                W[k] = w; continue
            if side == 'arm':   # asks only the arm's own skin
                bm.verts.ensure_lookup_table(); W[k] = np.array([np.mean([BW[q[1]] for q in ARMS.find_n(v.co, 4)], 0) for v in bm.verts]); W[k] /= W[k].sum(1)[:, None]; continue
            w[:, FORE if side == 'trunk' else FORE + ARM] = 0; n = w.sum(1); good = [i for i in range(len(w)) if n[i] > .3]; kd = KDTree(len(good)); [kd.insert(bm.verts[i].co, i) for i in good]; kd.balance(); w[good] /= n[good][:, None]
            for i in range(len(w)):
                if n[i] <= .3: w[i] = w[kd.find(bm.verts[i].co)[1]]
            if k in s.trim:   # low down a skirt spans both legs and gives between them, or all of the stride would open in one fold
                for i, v in enumerate(bm.verts):
                    wide = .13*smooth(.46, .22, v.co.z)
                    if abs(v.co.x) < wide: a, b = (14, 15) if w[i, [14, 15]].sum() > w[i, [7, 11]].sum() else (7, 11); w[i] = 0; w[i, b] = smooth(-wide, wide, v.co.x); w[i, a] = 1 - w[i, b]
        def joints(k, v):
            if k >= count: return (0., 0.)
            if callable(s.l[k][2]): a, b, w = s.l[k][2](v.co); return ((J.index(a)*16+J.index(b)+.5)/256, w)
            if s.l[k][2] in TOOLS: a, n = TOOLS[s.l[k][2]]; return ((J.index(a)*16+n+.5)/256, 2.)   # V 2: part of tool n, drawn while it is held
            if s.l[k][2]: a = J.index(s.l[k][2]); return ((a*17+.5)/256, 0.)
            ww = W[k][v.index]; o = np.argsort(-ww); a, b = int(o[0]), int(o[1]); return ((a*16+b+.5)/256, float(ww[b]/(ww[a]+ww[b])))
        for (m, bm, joint, _), w in zip(s.l, W):   # an edge between arm and trunk would stretch into a sheet when the arm goes up
            if joint is None and w is not None and len(w):
                arm = w[:, FORE + ARM].sum(1); bad = [e for e in bm.edges if abs(arm[e.verts[0].index] - arm[e.verts[1].index]) > (.30 if e.verts[0].co.z < 1.30 else .55)]
                if bad: c = np.mean([(abs(e.verts[0].co.x), e.verts[0].co.y, e.verts[0].co.z) for e in bad], 0); print('  TORN %s: %d of %d edges join arm and trunk near %.2f %.2f %.2f' % (m, len(bad), len(bm.edges), *c))
        baked = shade([(q[1], q[3]) for q in s.l], .30, .003, joints, {k for k, q in enumerate(s.l) if q[2] in TOOLS or q[2] in ('foreL', 'foreR') or q[0] in ('halo', 'gleam', 'hair', 'hairlight')}); names = []; out = bmesh.new(); uv = out.loops.layers.uv.new('UVMap'); uv2 = out.loops.layers.uv.new('Trim') if s.trim else None; col = out.loops.layers.float_color.new('Color')
        for n_, (m, bm, joint, wk) in enumerate(s.l[:count]):
            if m not in names: names.append(m)
            info = baked.pop(0)
            me = bpy.data.meshes.new('t'); bm.to_mesh(me); k = len(out.faces); off = len(out.verts); out.from_mesh(me); out.faces.ensure_lookup_table(); out.verts.index_update(); bpy.data.meshes.remove(me)
            for f in out.faces[k:]:
                f.material_index = names.index(m)
                if n_ in s.trim:   # along the hem, in repeats of its pattern, and 1 + metres above it
                    q = [s.trim[n_](l.vert.co) for l in f.loops]; top = max(t[0] for t in q); [setattr(l[uv2], 'uv', ((t[0] + (top - t[0] > .5))*t[2], 1-(1+t[1]))) for l, t in zip(f.loops, q)]
                elif uv2: [setattr(l[uv2], 'uv', (0, 1)) for l in f.loops]
                for l in f.loops: i = info[l.vert.index - off]; c = i[1]; l[uv].uv = (i[0][0], 1-i[0][1]); k = .5 if m in s.soft else .4 if m == 'skin' and l.vert.co.z < 1.2 else 0; l[col] = (k+(1-k)*c[0], *c[1:])
        if hasattr(s, 'sheet'):
            m, th = s.sheet; mi = len(names); names.append(m); X, Y = 40, 44
            for side in (0, 1):
                g = [[out.verts.new(((x/X-.5)*1.0, -.25 - side*th, 1.45-y/Y*1.2)) for x in range(X+1)] for y in range(Y+1)]
                for y in range(Y):
                    for x in range(X):
                        q = [(x,y), (x+1,y), (x+1,y+1), (x,y+1)]; q = q if side else q[::-1]; f = out.faces.new([g[b][a] for a, b in q]); f.material_index = mi; f.smooth = True
                        for l, (a, b) in zip(f.loops, q): l[uv].uv = (1 + a/X, 1 - b/Y); l[col] = (1, 0, 0, side)
        me = bpy.data.meshes.new(s.name); out.to_mesh(me); [me.materials.append(mat(n)) for n in names]; me.set_sharp_from_angle(angle=rad(50)); soft_ = [i for i, n in enumerate(names) if n.startswith('hair')]; sharp = me.attributes.get('sharp_edge'); ek = {e.key: e.index for e in me.edges}; [setattr(sharp.data[ek[k]], 'value', False) for p in me.polygons if sharp and p.material_index in soft_ for k in p.edge_keys]; me.color_attributes.active_color = me.color_attributes['Color']; me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o); path = places.file(os.path.join(OUT, folder), s.name, 'people'); os.makedirs(os.path.dirname(path), exist_ok=True); bpy.ops.export_scene.gltf(filepath=path, export_apply=True, export_yup=True, export_animations=False, export_texcoords=True, export_vertex_color='ACTIVE')
        [print('  %-9s %6d tris' % (q[0], sum(len(f.verts)-2 for f in q[1].faces))) for q in s.l if DRAFT and len(q[1].faces) > 700]; print('PERSON %-9s %d tris' % (s.name, sum(len(p.vertices)-2 for p in me.polygons)))

    def sheet(s, part, rows, rig, ring=True, cap=0):
        """For the multitude, where every corner counts: a net through rows of points. rig: the joint it hangs on, or f(x, y, z) -> two of them and the share of the second. cap: 1 closes the first row, 2 the last."""
        s.few = getattr(s, 'few', []); bm = bmesh.new(); n = len(rows[0]); [bm.verts.layers.float.new(k) for k in ('uv', 'w')]; a, b = (bm.verts.layers.float[k] for k in ('uv', 'w')); R = [[bm.verts.new(p) for p in r] for r in rows]
        for v in bm.verts: i, j, w = rig(*v.co) if callable(rig) else (rig, rig, 0.); v[a] = (J.index(i)*16 + J.index(j) + .5)/256; v[b] = w
        out = 0.   # an open net has no inside of its own, so ask which side looks away from its middle, or from that of the body
        for p, q in zip(R, R[1:]):
            mid = sum((v.co for v in p + q), Vector())/(2*n) if ring else Vector((0, 0, sum(v.co.z for v in p + q)/(2*n)))
            for k in range(n if ring else n-1): f = bm.faces.new((p[k], p[(k+1) % n], q[(k+1) % n], q[k])); f.normal_update(); out += f.normal.dot(f.calc_center_median() - mid)*f.calc_area()
        for c, r in ((1, R[0][::-1]), (2, R[-1])): cap & c and bm.faces.new(r)
        if out < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); s.few.append((PARTS.index(part), bm))
    def spare(s):
        """Saves those: one surface. UV as for all people, UV2: which part it is, and how much of the sky it sees."""
        baked = shade([(bm, 0.) for _, bm in s.few], .45, .004, None, {k for k, q in enumerate(s.few) if q[0] >= PARTS.index('basket')}); out = bmesh.new(); u1, u2 = (out.loops.layers.uv.new(n) for n in ('UVMap', 'Part'))
        for (part, bm), sky in zip(s.few, baked):
            a, b = bm.verts.layers.float['uv'], bm.verts.layers.float['w']; new = [out.verts.new(v.co) for v in bm.verts]; bm.verts.index_update()
            for f in bm.faces:
                g = out.faces.new([new[v.index] for v in f.verts]); g.smooth = True
                for l, v in zip(g.loops, f.verts): l[u1].uv = (v[a], 1 - v[b]); l[u2].uv = ((part + .5)/16, 1 - sky[v.index][1][0])
        me = bpy.data.meshes.new(s.name); out.to_mesh(me); me.materials.append(mat('pilgrim')); o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o)
        path = places.file(OUT, s.name, 'people'); os.makedirs(os.path.dirname(path), exist_ok=True); bpy.ops.export_scene.gltf(filepath=path, export_apply=True, export_yup=True, export_animations=False, export_texcoords=True, export_vertex_color='NONE'); print('PERSON %-9s %d corners, %d tris' % (s.name, len(me.vertices), sum(len(p.vertices)-2 for p in me.polygons)))


# ---------------------------------------------------------------- shared layers
def folds(p):
    """Cloth gathers above joints and at the waist: creases around the limb, soft everywhere else."""
    z = p.z; at = max(math.exp(-((z-h)/s)**2) for h, s in ((1.16,.08), (.93,.05), (.52,.10), (.20,.10), (1.08,.05))); n = noise.noise(Vector((p.x*9, p.y*9, z*42 + p.x*14))); m = noise.noise(Vector((p.x*22+5, p.y*22, z*18)))
    return (.0055*at + .0012) * n * 1.6 + .0014*m
def suit(P, m, seams=True):
    bm = P.keep(P.body('tights'), lambda c: c.z < 1.56 and c.z > .24); P.relax(bm, 2); P.fine(bm, 1); P.cut(bm, [((0,0,.27),(0,0,-1))]); P.cut(bm, [((0,0,1.525),(0,0,1))]); P.puff(bm, lambda p: .010 + folds(p)); return P.add(m, bm, wear=.3)
def gloves(P, m):
    bm = P.keep(P.body(), lambda c: abs(c.x) > .17 and c.z < .96); P.cut(bm, [((0,0,.945),(0,0,1))]); P.puff(bm, .0035); P.side[len(P.l)] = 'arm'; P.add(m, bm, wear=.6)
    for s in (-1, 1): P.plate(m, lambda c, s=s: c.x*s > .17 and .86 < c.z < 1.02, [((0,0,.965),(0,0,1)), ((0,0,.925),(0,0,-1))], .013, .008, .003, only='arm')
def boots(P, m, sole, strap):
    for s in (-1, 1):
        # sections from toe to heel: y, half width, bottom, top; then the shaft follows the leg
        ox = s*.10; tw = s*.10; F = [(.205,.012,.040,.052), (.198,.030,.026,.068), (.176,.043,.022,.082), (.130,.050,.022,.094), (.080,.049,.022,.112), (.040,.045,.022,.138)]; foot = 'footL' if s < 0 else 'footR'; n = 20; bm = bmesh.new(); R = []
        for y, w, lo, hi in F: R.append([bm.verts.new((ox + (y+.02)*tw + cos(a)*w*(1 if sin(a) > -.2 else 1.02), y-.022*(1 - (sin(a)+1)/2)*(y < .06), (lo+hi)/2 + (hi-lo)/2*math.copysign(abs(sin(a))**.75, sin(a)))) for a in (i/n*tau for i in range(n))])
        for t, z, rx, y0, ry in ((.3,.10,.044,-.012,.062), (.6,.118,.044,-.018,.060), (1,.150,.046,-.018,.056), (1,.19,.050,-.018,.058), (1,.23,.055,-.018,.062), (1,.27,.060,-.018,.066), (1,.31,.063,-.016,.069), (1,.335,.065,-.016,.070)):
            lean = (1-t)*1.0; R.append([bm.verts.new((ox + cos(a)*rx, y0 + sin(a)*ry*(1 - .0*lean), z + sin(a)*lean*.066 + .004*noise.noise(Vector((a*2, z*40, s))))) for a in (i/n*tau for i in range(n))])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i])) for i in range(n)]
        bm.faces.new(R[0][::-1]); heel = bmesh.new(); bmesh.ops.create_uvsphere(heel, u_segments=18, v_segments=12, radius=1)
        for v in heel.verts: v.co = Vector((ox - .004*s + v.co.x*.040, -.048 + v.co.y*.046, .068 + v.co.z*.052))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); P.fine(bm); P.puff(bm, lambda p: .0028*noise.noise(Vector((p.x*9, p.y*9, p.z*46)))*smooth(.09, .14, p.z)); P.add(m, bm); P.add(m, heel, foot)
        q = bmesh.new(); L = []; k = 32
        for z, g in ((0,-.003), (.005,.002), (.024,.002), (.030,-.003)):
            ring = []
            for i in range(k): a = i/k*tau; y = .062 + sin(a)*(.150+g); w = (.044 if y < 0 else .044 + .010*smooth(0,.12,y)) + g; ring.append(q.verts.new((ox + (y+.02)*tw*(y > -.02) + cos(a)*w*(1-.0*abs(sin(a))), y, z)))
            L.append(ring)
        for a, b in zip(L, L[1:]): [q.faces.new((a[i], a[(i+1)%k], b[(i+1)%k], b[i])) for i in range(k)]
        q.faces.new(L[0][::-1]); q.faces.new(L[-1]); P.add(sole, q, foot, solid=True)
        for z, rx, ry in ((.165,.0535,.0625), (.225,.0600,.0680), (.290,.0665,.0730)):
            P.lathe(strap, [(1,-.012), (1.05,-.010), (1.05,.010), (1,.012)], (ox, -.018, z), (0,0,0), 28, 'shinL' if s < 0 else 'shinR', (rx, ry, 1)); P.box('copper', (ox + s*rx*1.05, -.018, z), (.006,.020,.018), bevel=.002, joint='shinL' if s < 0 else 'shinR')
def wraps(P, m, side, a, b, n, off=.016, limb='arm'):
    """Bandage: tilted bands, each lying over the last one."""
    s = side
    for i in range(n):
        z = a + (b-a)*(i+.5)/n; h = abs(b-a)/n*.78; t = .28*(1 if i%2 else -1)*(.6+.4*sin(i*2.1)); w = (lambda c, z=z: c.x*s > .186 and abs(c.z-z) < .07) if limb == 'arm' else (lambda c, z=z: c.x*s > .0 and abs(c.z-z) < .09)
        P.plate(m, w, [((s*.24 if limb == 'arm' else s*.10,0,z+h/2),(t*s,t*.6,1)), ((s*.24 if limb == 'arm' else s*.10,0,z-h/2),(-t*s,-t*.6,-1))], off + .0030*(i%3), .0045, .0015, 6, only='arm' if limb == 'arm' else 'trunk')
def head_skin(P): bm = P.keep(P.body(), lambda c: c.z > 1.46 and abs(c.x) < .13); P.add('skin', bm, 'head' if False else None, wear=0)
def belt(P, m, buckle, pouch, z=1.005):
    P.plate(m, lambda c: abs(c.x) < .19 and abs(c.z-z) < .10, [((0,0,z+.026),(0,0,1)), ((0,0,z-.026),(0,0,-1))], .021, .009, .003, 12)
    y = max(p[1] for p in BV[used] if abs(p[2]-z) < .02 and abs(p[0]) < .02); P.box(buckle, (0,y+.034,z), (.062,.016,.046), bevel=.004, joint='body'); P.box('dark', (0,y+.040,z), (.036,.014,.026), bevel=.003, joint='body')
    for x, a in ((-.150,-52), (.150,52), (-.105,-24), (-.12,-150), (.12,150)): r = rad(a); P.box(pouch, (sin(r)*.198,cos(r)*.142+.004,z-.012), (.062,.034,.078), (0,0,-a), 'body', .010, (.94,.8)); P.box(m, (sin(r)*.216,cos(r)*.160+.004,z+.012), (.064,.010,.030), (0,0,-a), 'body', .003)

# ---------------------------------------------------------------- the settler: what players wear
def at(a, b, off=0.): r = skull(a, b, 5); d = Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b)))); return HEAD + d*(r+off)
def lock(P, m, pts, r, seg=6, flat=.55):
    """A lock of hair along pts: thin at the root, full in the middle, fading to a point, flat against what it lies on."""
    Q = [Vector(p) for p in pts]; K = []
    for a, b, c, d in zip([Q[0]]+Q[:-2], Q[:-1], Q[1:], Q[2:]+[Q[-1]]): K += [.5*((2*b)+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for u in (0, .5)]
    K.append(Q[-1]); n = len(K); bm = bmesh.new(); R = []
    for i, p in enumerate(K):
        u = i/(n-1); d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); o = Vector((p.x, p.y-HEAD.y, 0)); o = (o - d*o.dot(d)).normalized() if o.length > 1e-3 else d.cross(Vector((1,0,0))).normalized(); x = d.cross(o); w = r*(.45+.65*sin(min(1, u*1.35+.08)*pi*.62))*(1-smooth(.55,1.,u)*.95)
        R.append([bm.verts.new(p + x*cos(k/seg*tau)*w*1.45 + o*sin(k/seg*tau)*w*flat) for k in range(seg)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k])) for k in range(seg)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); P.add(m, bm, 'head', .2, solid=True)
def clump(P, pts, r, kids=7, spread=1., steps=.34, frizz=.0016, g=None):
    """Hair as it grows: strands that start side by side and draw together to a point, no two quite alike."""
    Q = [Vector(p) for p in pts]; K = []
    for a, b, c, d in zip([Q[0]]+Q[:-2], Q[:-1], Q[1:], Q[2:]+[Q[-1]]): K += [.5*((2*b)+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for u in ((0,.34,.67) if steps < .4 else (0,.5))]
    K.append(Q[-1]); n = len(K); F = []
    for i, p in enumerate(K):
        d = (K[min(i+1,n-1)]-K[max(i-1,0)]).normalized(); o = Vector((p.x, p.y-HEAD.y, max(0,p.z-HEAD.z)*.9)); o = (o - d*o.dot(d)); o = o.normalized() if o.length > 1e-3 else Vector((0,0,1)); F.append((p, d.cross(o), o))
    for q in range(kids):
        e = (q+.5)/kids*2-1; e += .25*(g.random()-.5); lift = .30*(1-e*e)+.35*g.random(); ph = g.random()*tau; end = 1-.16*g.random()*(q != kids//2); m = 'hairlight' if g.random() < .22 else 'hair'; bm = bmesh.new(); R = []; N = max(4, int(n*end)); w0 = r*1.55/kids*(1+.35*g.random())
        for i in range(N):
            u = i/(N-1); p, x, o = F[i]; s = r*spread*(1-.72*smooth(.25,1,u)); c = p + x*(e*s + frizz*sin(ph+u*9)) + o*(lift*r*.55*(1-u*.6) + frizz*.6*sin(ph*2+u*7)); w = w0*(.55+.55*sin(min(1,u*1.25+.12)*pi*.6))*(1-smooth(.62,1,u)*.94)
            R.append([bm.verts.new(c + x*cos(k/4*tau)*w*1.35 + o*sin(k/4*tau)*w*1.1) for k in range(4)])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%4], b[(k+1)%4], b[k])) for k in range(4)]
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); P.add(m, bm, 'head', .1, solid=True)
def crown(P, g, b1=6, r=.0150):
    """The back of the head, where the parting ends: hair that falls straight back and closes the gap."""
    for i in range(11): a = 180 + (i-5)*9.5 + g.uniform(-2,2); u = abs(i-5)/5; clump(P, [at(PART*.5, 80 - 2*u, .010), at(180+(a-180)*.55, 82, .015), at(a, 66, .0165), at(a, 44, .016), at(a, 24, .015), at(a, b1, .013)], r, 6, 1.05, .5, g=g)
PART = 13   # degrees off the middle where the hair divides
def hair(P, m='hair'):
    """Thick and tousled: a low hairline, a parting off the middle, locks over the brow, waves that flick out at the neck."""
    import random; g = random.Random(11)
    P.dome(m, (-180,180), (41,89), lambda a, b: .001 + .007*smooth(41,74,b), .006, (44,14), soft=9, edge=lambda a, b, x, y: (a, b + (1-y)*(8*math.exp(-((a-PART)/13)**2) - 44*smooth(48,78,abs(a)) - 22*smooth(80,120,abs(a)))))
    top = lambda a, off: at(PART + (a-PART)*.4, 82, off)
    # over the brow: every lock leaves the parting, rises, and falls to a point of its own. (from, tip across, tip height, size)
    # One side is swept back off the forehead, the other falls over the brow, and one strand hangs between the eyes.
    for q, (a, ta, tb, r) in enumerate(((36,62,-14,.0150), (30,56,8,.0140), (23,47,22,.0130), (16,33,30,.0110), (6,-8,-4,.0100), (3,-22,14,.0140), (-6,-38,6,.0150), (-15,-50,-6,.0160), (-24,-63,-20,.0150))):
        s = 1 if a > PART else -1; up = .012 if s > 0 else 0; clump(P, [top(a, .012), at(PART+(a-PART)*.9, 64, .017+up*.4), at(a+(ta-a)*.40, 46, .019+up*.8), at(a+(ta-a)*.80+s*5, 28+tb*.25, .016+up*.5), at(ta+s*2, tb*.6+8, .010), at(ta-s*4, tb, .009)], r*1.05, 7 if r > .0105 else 4, g=g)
    for layer in (0, 1, 2):
        for s in (-1, 1):
            n = 12 - layer
            for i in range(n):
                k = (i+.45*layer+.35*g.random())/n; a = 58 + 124*k; c = rad(a); off = .001 + .005*layer; q = at(s*a, 10 - 6*layer*(1-k), off); end = 1.418 - .050*k + .042*layer + .018*g.random(); ph = k*9 + layer*2.1; L = q.z-end; o = Vector((s*sin(c), cos(c), 0)); tw = Vector((s*cos(c), -sin(c), 0))
                p = [top(s*a*.7, .012), at(s*(20+a*.5), 66, .012 + .003*layer), at(s*(8+a*.85), 40, off+.003), q]
                for u in (.16,.32,.48,.64,.80,.92,1.): out = -.010*math.exp(-((u-.42)/.22)**2) + .040*smooth(.45,.95,u); p.append(q + Vector((0,0,-L*u)) + o*(out + .0065*smooth(0,.3,u)*sin(ph+u*12.5)) + tw*(.0085*smooth(0,.3,u)*cos(ph+u*12.5)))   # waves that neighbours share
                clump(P, [Vector((v.x*.95, v.y, v.z)) for v in p], .0165 + .005*g.random(), 6, spread=1.05, g=g)
    crown(P, g)
def jaw(p):
    """1 where a beard grows, 0 where it does not."""
    d = p - HEAD; a = abs(math.degrees(math.atan2(d.x, d.y))); b = math.degrees(math.asin(max(-1, min(1, d.z/max(d.length, 1e-4)))))
    lip = math.hypot(p.x/.024, (p.z-1.5760)/.0095); edge = -33 - 13*smooth(8,34,a) + 34*smooth(38,86,a); return smooth(edge+2, edge-5, b)*smooth(1.496, 1.512, p.z)*(1 if a < 92 else 0)*smooth(.9, 1.15, lip)*(0 if p.y < .02 else 1)
def beard(P, m='hair'):
    """A week's growth: the skin darkens along the jaw, short hairs lie on it, fuller at the chin and over the lip."""
    import random; g = random.Random(8); pts = []
    for _ in range(9000):
        a = g.uniform(-84,84); b = g.uniform(-72,-4); q = at_skin(a, b)
        if q is None: continue
        k = jaw(q[0]); chin = math.exp(-(a/24)**2)*smooth(-44,-54,b); lipk = math.exp(-((q[0].z-1.5905)/.0045)**2)*(abs(q[0].x) < .030)
        if k > .5 and g.random() < .16 + .42*chin + .75*lipk: pts.append((q, chin, lipk, a))
    for (p, n), chin, lipk, a in pts:
        l = .0085 + .0230*chin*(.7+.5*g.random()) + .0060*lipk; s = 1 if a > 0 else -1; down = Vector((s*(.75 if lipk > .4 else -.20*chin), .10+.25*chin, -1)); down = (down - n*down.dot(n)*.75).normalized(); e = p + down*l + n*(.0018 + .005*chin) + Vector((g.uniform(-1,1), 0, 0))*l*.18
        lock(P, 'hairlight' if g.random() < .15 else m, [p - n*.001, p.lerp(e,.35) + n*.0016, p.lerp(e,.7) + n*.0018, e], .00062 + .00050*chin + .00025*lipk, 3, .8)
def at_skin(a, b):
    d = Vector((sin(rad(a))*cos(rad(b)), cos(rad(a))*cos(rad(b)), sin(rad(b)))); h = _face.ray_cast(HEAD + d*.35, -d, .30); return (h[0], h[1]) if h[0] else None
_face = None
def face(P):
    """Open, tired, kind: strong brows over warm eyes, a lean jaw."""
    bm = P.keep(P.body(), lambda c: c.z > 1.40 and abs(c.x) < .13)
    for v in bm.verts:
        for s in (-1, 1): d = v.co - Vector((s*.0335, .100, 1.6475)); k = 1-smooth(.4, 1., math.hypot(d.x/.026, d.z/.022)); v.co.z += (.0014 if d.z > 0 else -.0022)*k*smooth(0, .003, abs(d.z)) if v.co.y > .06 else 0
        k = smooth(1.62, 1.54, v.co.z)*smooth(0, .05, v.co.y)*smooth(1.50, 1.53, v.co.z); v.co.x *= 1 - .13*k
    global _face; P.fine(bm, 1); _face = BVHTree.FromBMesh(bm); mouth = lambda p: math.hypot(p.x/(.0225), (p.z-1.5762)/.0072) < 1 and p.y > .09   # the skin is parted by colour: lips, a beard's shadow, the rest
    parts = {'lip': lambda p: mouth(p), 'stubble': lambda p: not mouth(p) and jaw(p) > .5, 'skin': lambda p: not mouth(p) and jaw(p) <= .5}
    for name, f in parts.items(): q = bm.copy(); P.keep(q, f); P.add(name, q, wear=0)
    for s in (-1, 1):
        c = Vector((s*.0335, .0835, 1.6470)); b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=12, radius=.0148); b.transform(Matrix.Translation(c)); P.add('holy', b, 'head', 0, solid=True)   # white all over, and light goes out from them
        b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=12, radius=.040); b.transform(Matrix.Translation(c + Vector((0,.010,0)))); P.add('gleam', b, 'head', 0, solid=True)
        for i in range(46):   # the brow, hair by hair: upright by the nose, lying flat toward the temple
            u = (i % 23 + .5)/23; row = i//23; a0 = 8+27*u; b0 = -1.2 + 6.4*sin(min(1,u*1.25)*pi*.62) - 5.*smooth(.65,1,u) + (row-.5)*2.6*(1-.75*u); q = at_skin(s*a0, b0)
            if q: p, n = q; d = Vector((s*(.35+.75*u), 0, .75-1.05*u)); d = (d - n*d.dot(n)).normalized(); e = p + d*(.0115-.002*u); lock(P, 'hair', [p - n*.001, p.lerp(e,.4) + n*.0022, p.lerp(e,.75) + n*.0020, e + n*.0004], .00125, 3, .9)
        lock(P, 'hair', [Vector((s*.0215,.0985,1.6495)), Vector((s*.0335,.1010,1.6541)), Vector((s*.0475,.0935,1.6484))], .0019, 5, .8)
def halo(P):
    """Light, not metal: a ring, a finer one inside it, and rays that make a cross."""
    C = Vector((0, -.105, 1.710)); ring = lambda r, w, n=96: P.tube('halo', [C + Vector((sin(k/n*tau)*r, 0, cos(k/n*tau)*r)) for k in range(n+1)], w, 6, 'head')
    ring(.205, .0056); ring(.184, .0020)
    for k in range(72):
        a = k/72*tau; big = k % 18 == 0; mid = k % 6 == 0; near = min(abs((math.degrees(a)+45) % 90 - 45), 45); l = .150 if big else .070 if mid else .020 + .055*max(0, 1-near/17); r0 = .218
        if k == 36: continue
        d = Vector((sin(a), 0, cos(a))); x = Vector((cos(a), 0, -sin(a))); w = .0062 if big else .0030 if mid else .0018; b = bmesh.new(); q = [b.verts.new(C + d*r + x*o + Vector((0, y, 0))) for r, o, y in ((r0,-w,0), (r0,w,0), (r0+l*.35,w*1.25,0), (r0+l,0,0), (r0+l*.35,-w*1.25,0))]; b.faces.new(q); b.normal_update(); P.thicken(b, .002); P.add('halo', b, 'head', 0)
def pleat(a, u, s=0.): return (abs(sin(9.5*a+.8*sin(3*a+s)+.5*u))**.7 - .55) + .35*sin(4*a+s+u)
def fray(a, k=1.): return k*(.007*sin(31*a)+.006*sin(47*a+1)+.010*sin(5*a+2))
def tier(P, mat_, z0, z1, lift=0., slant=0., n=108, Z=26, tw=0.):
    """A skirt in pleats from z0 to z1. slant: how much lower it hangs on the left. The hem is worn."""
    bm = bmesh.new(); R = []
    for j in range(Z+1):
        t = j/Z; ring = []
        for i in range(n):
            a = i/n*tau; z = z0 + (z1 + slant*cos(a) - z0)*t; u = min(max((1.115-z)/1.07, 0), 1); w = .150 + .118*u**1.25; d = .108 + .128*u**1.35; f = (.004 + .024*u**.8)*(1 if not tw else .75); p = pleat(a + tw*t, u, tw*3)
            ring.append(bm.verts.new((cos(a)*(w + lift + f*p), sin(a)*(d + lift + f*p) + .006 - .030*u*u*(sin(a) < 0)*abs(sin(a)), z + (fray(a) if j == Z else 0))))
        R.append(ring)
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], b[i], b[(i+1)%n], a[(i+1)%n])) for i in range(n)]
    turn = lambda c: math.atan2(c.y-.006, c.x) % tau; H = sorted((turn(v.co), v.co.copy()) for v in R[-1]); far = [0.]   # the pattern runs along the cloth, into every pleat, not around the middle
    for (_, p), (_, q) in zip(H, H[1:] + H[:1]): far.append(far[-1] + (q - p).to_2d().length)
    def along(c):
        t = turn(c); k = bisect.bisect([h[0] for h in H], t) - 1; lo = H[k][0] - (tau if k < 0 else 0); hi = H[(k+1) % len(H)][0] + (tau if k == len(H)-1 else 0); u = min(max((t - lo)/max(hi - lo, 1e-6), 0), 1)
        return ((far[k] if k >= 0 else far[-2]) + u*(far[k+1] - far[k] if k >= 0 else far[-1] - far[-2]))/far[-1] % 1
    a_ = lambda c: math.atan2((c.y-.006)/.8, c.x)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); P.thicken(bm, .006); P.side[len(P.l)] = 'trunk'; P.trim[len(P.l)] = lambda c: (along(c), c.z - z1 - slant*cos(a_(c)), round(far[-1]/.062)); P.add(mat_, bm, wear=.1)
def robe(P, m, neck=(1.445, 1.500)):
    """A plain linen chiton to the ankles, girded high with a cord, with wide sleeves."""
    bm = P.keep(P.body('tights'), lambda c: c.z < 1.56 and (c.z > 1.085 if abs(c.x) < .185 else c.z > 1.120)); P.relax(bm, 26); P.fine(bm, 1); P.cut(bm, [((0,.08,neck[0]),(0,.55,.84)), ((0,0,neck[1]),(0,0,1))]); P.puff(bm, lambda p: (.022 if abs(p.x) < .185 else .012 + .010*smooth(1.24,1.36,p.z)) + folds(p)*.5 + (.0055*sin(p.x*95+2*sin(p.z*11))*smooth(1.50,1.36,p.z) if abs(p.x) < .17 else 0)); neck[1] > 1.51 and P.clear(bm, .014); P.thicken(bm, .006); P.add(m, bm, wear=.1)
    tier(P, m, 1.115, .055)
    bm = P.keep(P.body('tights'), lambda c: 1.0 < c.z < 1.50); P.puff(bm, lambda p: .006 + .019*smooth(.055, .025, abs(abs(p.x)-.165))*smooth(1.12,1.17,p.z)*smooth(1.40,1.34,p.z)); P.add(m, bm, wear=0)   # a shirt under it all, fuller below the arms, so no gap shows through
    for s in (-1, 1):   # sleeves hang from the forearm, longest behind
        bm = bmesh.new(); R = []; n = 40; Z = 14
        for j in range(Z+1):
            u = j/Z; r = .050 + .020*smooth(0,.14,u) + .046*u**1.6
            R.append([bm.verts.new((s*(.232+.006*u) + cos(a)*(r*.80+.006*u*sin(6*a)), -.012 - .050*u*u + sin(a)*(r*1.12+.006*u*sin(6*a+1)), 1.235 - .250*u - .085*u*u*max(0,-sin(a)) + (fray(a,.4) if j == Z else 0))) for a in (i/n*tau for i in range(n))])
        for a, b in zip(R, R[1:]): [bm.faces.new((a[i], b[i], b[(i+1)%n], a[(i+1)%n])) for i in range(n)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); P.thicken(bm, .005); P.trim[len(P.l)] = lambda c, s=s: (lambda a: (a/tau % 1, c.z - .985 + .085*max(0,-sin(a)), 9))(math.atan2(c.y+.03, c.x-s*.235)); P.add(m, bm, 'foreL' if s < 0 else 'foreR', .1)
    for z, h, o in ((1.108,.006,.030), (1.094,.006,.031)): P.plate('leather', lambda c: abs(c.x) < .19 and .95 < c.z < 1.25, [((0,0,z+h),(0,0,1)), ((0,0,z-h),(0,0,-1))], o + .012*(neck[1] > 1.51), .009, .003, 14, 1)
def himation(P, m):
    """The scholar's wrap: one great length of undyed wool, round the hips, up across the breast, over the shoulders, loose about the neck."""
    tier(P, m, 1.135, .47, .027, .13, tw=.55)
    N = Vector((.72,0,.69)); P.plate(m, lambda c: 1.0 < c.z < 1.56 and abs(c.x) < .20, [((.115,0,1.262), N), ((-.105,0,1.262), -N), ((-.166,0,1.45), (-1,0,.25))], lambda p: .034+.0065*sin((p.x*.72+p.z*.69)*120+3*p.x), .007, .002, 12, 1, only='chest')
    # over both shoulders, longer on the left
    P.plate(m, lambda c: 1.12 < c.z < 1.56 and abs(c.x) < .33, [((0,0,1.512),(0,0,1)), ((0,0,1.285),(.42,-.12,-1))], lambda p: .026 + .0065*sin(p.z*105 + abs(p.x)*46 + 2.2*sin(p.x*13)) + .004*noise.noise(p*24), .007, .002, 24, 1, only='soft')
    # loose folds round the neck, deep in front
    for i, (rx, ry, z, dip, r) in enumerate(((.082,.080,1.512,.030,.020), (.104,.098,1.497,.058,.023), (.130,.114,1.476,.088,.024))):
        bm = bmesh.new(); R = []; K = 44; n = 10
        for k in range(K):
            a = k/K*tau; o = Vector((cos(a), sin(a), 0)); f = max(0, sin(a)); c = Vector((cos(a)*rx, sin(a)*ry*(1+.22*f) + .004, z - dip*f**1.6 + .010*sin(a*2+i*1.7) - .012*abs(cos(a))*i)); h = _st.find_nearest(c); d = (c-h[0]).dot(h[1]); c += h[1]*max(.030-d, 0)
            R.append([bm.verts.new(c + (o*cos(q/n*tau)*1.15 + Vector((0,0,1))*sin(q/n*tau)*.95)*r*(1+.22*noise.noise(Vector((a*2+i*5, q*.8, i)))+.12*sin(q/n*tau*3+a*3+i))) for q in range(n)])
        for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[q], a[(q+1)%n], b[(q+1)%n], b[q])) for q in range(n)]
        P.add(m, bm, 'torso', .1, solid=True)
    # the end thrown over the left shoulder
    bm = bmesh.new(); G = []; X, Z = 16, 30
    for j in range(Z+1):
        u = j/Z; z = 1.455 - .80*u; G.append([])
        for i in range(X+1):
            t = i/X; x = -.128 + (t-.5)*(.095+.050*u); hx = max(x, -.118); h = _st.ray_cast(Vector((hx, .6, z)), Vector((0,-1,0)), .8); y = max((h[0].y if h[0] else .02) + .054 - .55*(hx-x)*smooth(.25,0,u), .150 + .085*max(0,u-.34) if u > .2 else 0); G[-1].append(bm.verts.new((x, y + .009*sin(t*19+u*2)*(.4+u), z - .02*t*u + (fray(t*3) if j == Z else 0))))
    bmesh.ops.smooth_vert(bm, verts=[v for r in G[1:-1] for v in r], factor=.5, use_axis_x=False, use_axis_y=True, use_axis_z=False)
    for a, b in zip(G, G[1:]): [bm.faces.new((a[i], b[i], b[i+1], a[i+1])) for i in range(X)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); (sum(f.normal.y for f in bm.faces) < 0) and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .005); P.side[len(P.l)] = 'trunk'; P.add(m, bm, wear=.1)
def tuck(P, under, over, gap=.011, low=.93):
    """Presses the layers `under` below those that lie `over` them, or linen would show through wool in ragged spots."""
    from mathutils.bvhtree import BVHTree
    T = [BVHTree.FromBMesh(P.l[i][1]) for i in over]; n = 0
    for i in under:
        for v in P.l[i][1].verts:
            if v.co.z < low: continue
            h = _st.find_nearest(v.co)
            if not h[0]: continue
            a, o = h[0], h[1]
            if v.co.z < 1.13 and abs(v.co.x) < .24: a = Vector((0, .006, v.co.z)); o = (v.co-a).normalized()   # skirts hang free of the skin: measure from the middle
            off = (v.co-a).dot(o); D = [q[3] for q in (t.ray_cast(a, o, .40) for t in T) if q[0]]
            if D and off > min(D)-gap: v.co += o*(max(min(D)-gap, .0015)-off); n += 1
        P.l[i][1].normal_update()
    print('TUCK', n, flush=True)
def sandals(P):
    bm = P.keep(P.body(), lambda c: c.z < .52); P.cut(bm, [((0,0,.50),(0,0,1))]); P.add('skin', bm, wear=0)
    for s in (-1, 1):
        ft = 'footL' if s < 0 else 'footR'; F = [Vector(BV[i]) for i in used if BV[i][2] < .06 and BV[i][0]*s > 0]; y0, y1 = min(p.y for p in F), max(p.y for p in F); bm = bmesh.new(); L = []; n = 28
        for z, g in ((-.012,.0),(-.010,.005),(.006,.006),(.008,.002)):
            ring = []
            for i in range(n):
                a = i/n*tau; y = (y0+y1)/2+sin(a)*((y1-y0)/2+.006+g); B = [p.x for p in F if abs(p.y-min(max(y,y0+.012),y1-.012)) < .022]; lo, hi = min(B), max(B); ring.append(bm.verts.new(((lo+hi)/2+cos(a)/max(abs(cos(a)),.55)*((hi-lo)/2+.004+g) if abs(cos(a)) > .55 else (lo+hi)/2+cos(a)/.55*((hi-lo)/2+.004+g), y, z)))
            L.append(ring)
        for a, b in zip(L, L[1:]): [bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i])) for i in range(n)]
        bm.faces.new(L[0][::-1]); bm.faces.new(L[-1]); P.add('leather', bm, ft, solid=True)
        for (c, no) in (((s*.10,.115,.05),(0,.94,.34)), ((s*.10,.065,.07),(0,.80,.60)), ((s*.10,0,.125),(0,.15,1)), ((s*.10,0,.175),(0,-.12,1)), ((s*.10,0,.235),(0,.12,1))): v = Vector(no).normalized(); c = Vector(c); P.plate('leather', lambda q, s=s, c=c: q.x*s > 0 and (q-c).length < .13, [(c+v*.009, v), (c-v*.009, -v)], .004, .004, .001, 2)
def grow(P):
    """A little more head than nature gives, so a face reads from afar."""
    for q in P.l:
        for v in q[1].verts: k = .12*smooth(1.495, 1.585, v.co.z); v.co = Vector((v.co.x*(1+k), .02+(v.co.y-.02)*(1+k), 1.50+(v.co.z-1.50)*(1+k)))
def scholar(P): k = len(P.l); robe(P, 'cloth'); n = len(P.l); himation(P, 'wool'); tuck(P, [i for i in range(k, n) if P.l[i][0] == 'cloth'], range(n, len(P.l)))
def hands(P): bm = P.keep(P.body(), lambda c: abs(c.x) > .17 and c.z < 1.10); P.side[len(P.l)] = 'arm'; P.add('skin', bm, wear=0)
def worker(P):
    """The pilgrim, bare: face, hands, feet and what they carry. Hair, beard, raiment, crown, light and cloak are made in wear.py."""
    face(P); grow(P); hands(P); sandals(P); leaf(P); flame(P); sifter(P); wand(P); pick(P); stake(P); tablets(P); jawbone(P); k = len(P.l); scholar(P); return k

def harness(P, m):
    """A strap over the left shoulder down to a satchel on the right hip."""
    n = Vector((.62,0,.78)); P.plate(m, lambda c: 1.0 < c.z < 1.50 and abs(c.x) < .20, [((-.012,0,1.262), n), ((-.052,0,1.262), -n), ((.15,0,0),(1,0,0)), ((-.150,0,0),(-1,0,0))], .040, .006, .002, 16, 1, only='chest')
    P.box('copper', (-.024,.178,1.252), (.050,.010,.036), (0,-51,0), 'torso', .003); P.box(m, (.232,-.055,.925), (.070,.175,.165), (0,0,-8), 'body', .018, (.82,.92)); P.box('leather', (.240,-.055,.968), (.074,.180,.085), (0,0,-8), 'body', .014, (.86,.95)); P.box('copper', (.279,-.055,.934), (.006,.026,.022), (0,0,-8), 'body', .002)
    for y in (-.10, -.005): P.box('cloth2', (.276,y,.945), (.006,.016,.10), (0,0,-8), 'body', .002)
def scarf(P, m):
    for i, (r, z, t, off) in enumerate(((.118,1.500,.032,.0), (.104,1.535,.028,.8), (.124,1.470,.030,1.9))):
        pts = [((r+.012*sin(3*a+off))*cos(a)*1.08, (r+.010*sin(2*a+off))*sin(a)*.95+.006, z+.012*sin(a*2+off)+.022*sin(a-1.2)) for a in (k/36*tau for k in range(37))]; bm = bmesh.new(); R = []; n = 14
        for k, p in enumerate(pts[:-1]):
            a = k/36*tau; o = Vector((cos(a), sin(a), 0)); R.append([bm.verts.new(Vector(p) + (o*cos(q/n*tau) + Vector((0,0,1))*sin(q/n*tau)*1.15)*t*(1+.16*noise.noise(Vector((a*3+i*7, q*.9, 0)))+.10*sin(q/n*tau*4+a*2))) for q in range(n)])
        for a, b in zip(R, R[1:]+R[:1]): [bm.faces.new((a[q], a[(q+1)%n], b[(q+1)%n], b[q])) for q in range(n)]
        P.add(m, bm, 'torso', .2, solid=True)
def hood(P, m):
    """Loose hood: an ellipsoid around the skull, open in front, falling onto the shoulders."""
    bm = bmesh.new(); R = []; X, Y = 30, 22
    for j in range(Y+1):
        v = j/Y; R.append([])
        for i in range(X+1):
            u = (i/X*2-1); lim = rad(128 - 14*smooth(.5,1,v)); a = u*lim; top = v < .55; e = v/.55*pi/2 if top else pi/2; k = 0 if top else (v-.55)/.45
            rx = .124*sin(e) + .050*k*k; ry = .150*sin(e) + .030*k; z = 1.700 + .150*cos(e) if top else 1.700 - .185*k; fold = .006*noise.noise(Vector((a*4, v*7, 3))) + .005*k*sin(a*7)
            R[-1].append(bm.verts.new((sin(a)*(rx+fold), -cos(a)*(ry+fold) + .010 + .020*(1-abs(k))*(abs(u)**4), z + .010*(abs(u)**3) - .010*abs(sin(a*3))*k)))
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], b[i], b[i+1], a[i+1])) for i in range(X)]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.001); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); P.thicken(bm, .007); P.add(m, bm, 'head', .3)
def still(P):
    """The water still on the back: two flasks in a frame, a coil between them."""
    for s in (-1, 1): P.lathe('copper', [(.010,0),(.036,.006),(.044,.022),(.044,.205),(.036,.222),(.018,.230),(.018,.244),(.024,.246),(.024,.258),(.008,.262)], (s*.058,-.205,1.130), (4,0,0), 20, 'torso'); [P.lathe('leather', [(.046,0),(.0475,.003),(.0475,.013),(.046,.016)], (s*.058,-.205-z*.07,1.130+z), (4,0,0), 20, 'torso') for z in (.05,.165)]
    P.box('hull2', (0,-.165,1.255), (.17,.034,.255), (4,0,0), 'torso', .010); P.box('dark', (0,-.215,1.25), (.030,.030,.19), (4,0,0), 'torso', .006); P.tube('steel', [(.014*cos(a*2.2), -.215+.014*sin(a*2.2), 1.17+a*.0085) for a in range(19)], .004, 6, 'torso')
    P.tube('rubber', [(-.058,-.215,1.395),(-.085,-.20,1.44),(-.115,-.14,1.475),(-.125,-.05,1.480),(-.118,.05,1.455),(-.085,.105,1.42),(-.06,.135,1.36)], .009, 8, 'torso'); P.lathe('copper', [(.012,0),(.014,.002),(.014,.018),(.010,.022)], (-.06,.137,1.345), (-90,0,0), 12, 'torso')

GRIP = Vector((.240, .045, .815))
TOOLS = dict(w1=('w1',1), w2=('w2',2), b3=('w2',3), l3=('foreL',3), p4=('w2',4), s5=('w2',5), j6=('w2',6), t7=('w2',7))   # joint it hangs on, number of the tool
def blade_of(P, m, pts, thick, joint, ridge=.5):
    """A blade from half outlines (left x, right x, y): thick in the middle, sharp at both edges."""
    bm = bmesh.new(); R = []
    for a, b, y in pts: c = a + (b-a)*ridge; t = thick*min(1, (b-a)/.03); R.append([bm.verts.new(GRIP + Vector(q)) for q in ((a,y,0), (c,y,t/2), (b,y,0), (c,y,-t/2))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%4], b[(i+1)%4], b[i])) for i in range(4)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return P.add(m, bm, joint, 1., False, solid=True)
def grip(P, joint, a, b, r=.0165, m='leather', pommel='copper'):
    g = lambda *q: GRIP + Vector(q); P.tube(m, [g(0,a+(b-a)*k/16,0) for k in range(17)], r, 12, joint, flat=.8)
    for k in range(9): y = a + (b-a)*(k+.5)/9; P.lathe('cloth2', [(r*1.06,-.003), (r*1.16,0), (r*1.06,.003)], g(0,y,0), (90,0,18*(1 if k%2 else -1)), 12, joint, (1,.8,1))
    P.lathe(pommel, [(.010,0),(.021,.006),(.022,.018),(.012,.026)], g(0,a,0), (90,0,0), 14, joint)
def leaf(P):
    """The settlers' blade: broad and leaf shaped, ground out of hull plate."""
    grip(P, 'w1', -.085, .062); P.box('copper', GRIP+Vector((0,.074,0)), (.098,.018,.026), joint='w1', bevel=.005); [P.lathe('copper', [(.004,0),(.013,.004),(.013,.014),(.004,.018)], GRIP+Vector((s*.052,.083,0)), (90,0,0), 12, 'w1') for s in (-1,1)]
    blade_of(P, 'steel', [(-.018,.018,.08), (-.016,.016,.13), (-.026,.026,.26), (-.034,.032,.40), (-.032,.028,.50), (-.020,.016,.59), (-.002,.001,.655)], .0085, 'w1')
def flame(P):
    """What burns round the blade of a flaming sword: two sheets that cross. The shader makes them lick, and hides them on any other sword."""
    for flat in (1, 0):
        b = bmesh.new(); w = .115 if flat else .085; g = [[b.verts.new(GRIP + Vector((x if flat else 0, .07+.80*j/15, 0 if flat else x))) for x in (-w,-w*.5,0,w*.5,w)] for j in range(16)]
        for j in range(15):
            for i in range(4): b.faces.new((g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i]))
        P.add('flame', b, 'w1', 0)
def hook(P):
    """The houses' sword: long and straight with a hooked tip."""
    grip(P, 'w1', -.11, .070, .017, 'cloth2', 'steel'); P.box('steel', GRIP+Vector((0,.083,0)), (.135,.020,.030), joint='w1', bevel=.005); P.box('house', GRIP+Vector((0,.083,0)), (.040,.024,.036), joint='w1', bevel=.004)
    blade_of(P, 'steel', [(-.020,.020,.09), (-.018,.019,.45), (-.017,.018,.72), (-.030,.017,.78), (-.046,.012,.82), (-.020,.006,.875), (.002,.004,.92)], .008, 'w1')
def sifter(P):
    """Pan on a pole, a rim of mesh, for washing spice out of sand."""
    g = lambda *q: GRIP + Vector(q); P.tube('leather', [g(0,-.52+k*.055,.004*sin(k)) for k in range(17)], .014, 10, 'w2'); [P.lathe('steel', [(.017,0),(.019,.003),(.019,.016),(.017,.019)], g(0,y,0), (-90,0,0), 14, 'w2') for y in (-.50,-.12,.12,.33)]
    P.lathe('hull', [(.03,-.040),(.12,-.038),(.176,-.020),(.198,.018),(.206,.020),(.206,.028),(.194,.026),(.170,-.010),(.116,-.028),(.03,-.030)], g(0,.545,0), (0,0,0), 36, 'w2'); P.tube('copper', [g(.206*cos(a/40*tau), .545+.206*sin(a/40*tau), .026) for a in range(41)], .0065, 8, 'w2')
    [P.box('steel', g(.10*cos(a), .545+.10*sin(a), -.0405), (.150,.010,.006), (0,0,math.degrees(a)), 'w2', .002) for a in (0,pi/3,2*pi/3,pi,4*pi/3,5*pi/3)]
    P.lathe('spice', [(.182,-.002),(.160,.004),(.120,.009),(.080,.018),(.045,.026),(.018,.030),(.002,.031)], g(.012,.538,0), (0,0,0), 40, 'w2')   # what it just scooped: an empty pan is a black disc in your face
def wand(P):
    """Survey set for building: a hand lamp that draws the plan on the ground, and a slate for the other hand."""
    g = lambda *q: GRIP + Vector(q); P.tube('leather', [g(0,-.070+k*.013,0) for k in range(11)], .0175, 14, 'b3', flat=.85); P.lathe('copper', [(.012,0),(.021,.004),(.021,.014),(.012,.018)], g(0,-.086,0), (-90,0,0), 18, 'b3')
    P.lathe('hull2', [(.018,0),(.027,.012),(.029,.050),(.036,.075),(.036,.118),(.031,.126),(.026,.120),(.024,.100)], g(0,.058,0), (-90,0,0), 28, 'b3'); P.lathe('copper', [(.0365,0),(.0395,.003),(.0395,.011),(.0365,.014)], g(0,.142,0), (-90,0,0), 28, 'b3'); P.lathe('glowblue', [(.001,.004),(.014,.003),(.024,0)], g(0,.158,0), (-90,0,0), 24, 'b3')
    for k in range(3): a = k*tau/3+.5; P.box('steel', g(.033*cos(a), .196, .033*sin(a)), (.007,.050,.007), (0,-math.degrees(a),0), 'b3', .0015); P.box('glowblue', g(.031*cos(a), .223, .031*sin(a)), (.005,.006,.005), (0,-math.degrees(a),0), 'b3', .001)
    P.box('dark', g(0,.085,.036), (.014,.050,.014), joint='b3', bevel=.003); P.box('glow', g(0,.085,.0435), (.006,.030,.003), joint='b3', bevel=.001)
    c = Vector((-.128, .058, .792)); q = lambda x, z, y=0: c + Vector((x, y, z))
    P.box('hull2', c, (.196,.012,.148), joint='l3', bevel=.005); P.box('dark', q(0,0,.0055), (.176,.004,.126), joint='l3', bevel=.002); [P.box('copper', q(s*.094, t*.070, .001), (.016,.017,.016), joint='l3', bevel=.003) for s in (-1,1) for t in (-1,1)]
    for k in range(7): P.box('glowblue', q(-.075+k*.025, 0, .0078), (.0009,.0012,.112), joint='l3', bevel=0.0002)
    for k in range(5): P.box('glowblue', q(0, -.050+k*.025, .0078), (.158,.0012,.0009), joint='l3', bevel=0.0002)
    for x, z, w, h in ((-.0375,.0125,.022,.022), (.0125,.0125,.022,.022), (.0500,-.0250,.046,.046)): P.box('glow', q(x,z,.0082), (w,.0012,h), joint='l3', bevel=.0005)
    P.box('leather', q(-.100,-.005,-.004), (.016,.022,.090), joint='l3', bevel=.005); P.tube('rubber', [q(.05,-.074), q(.03,-.090), q(-.03,-.092), q(-.06,-.074)], .004, 8, 'l3')
def pick(P):
    """Rock pick: a chisel before, a beak behind."""
    g = lambda *q: GRIP + Vector(q); P.tube('leather', [g(0,-.17+k*.022,.002*sin(k*1.7)) for k in range(16)], .0165, 12, 'p4', flat=.8); P.tube('hull', [g(0,.15+k*.03,0) for k in range(10)], .0140, 12, 'p4', flat=.75); P.lathe('steel', [(.010,0),(.022,.005),(.022,.016),(.012,.022)], g(0,-.195,0), (-90,0,0), 16, 'p4')
    P.box('steel', g(0,.425,0), (.040,.056,.060), joint='p4', bevel=.008); [P.lathe('copper', [(.017,0),(.0215,.003),(.0215,.012),(.017,.015)], g(0,y,0), (-90,0,0), 18, 'p4') for y in (.378,.170)]
    blade = lambda pts: [P.box('steel', g(0,y,z), (w,h,d), (r,0,0), 'p4', min(.004,w*.3)) for z,y,w,h,d,r in pts]
    blade([(-.045,.424,.034,.046,.050,0), (-.085,.420,.030,.038,.050,5), (-.125,.413,.025,.029,.050,10), (-.162,.404,.019,.020,.044,14), (-.192,.395,.011,.012,.034,18), (.045,.424,.036,.044,.050,0), (.080,.422,.044,.034,.044,-3), (.110,.419,.054,.020,.036,-6), (.132,.416,.060,.009,.024,-8)])
def stake(P):
    """A small ram's horn: the great one's call in the hand."""
    from eden import horn
    C = [GRIP + Vector((0, y, z)) for y, z in ((-.30+.80*k/47, .16*(1-k/47)**2.2 + .13*(k/47)**2.4 - .03) for k in range(48))]; out, dark = horn(C, .013, .098, 18, 1.4); P.add('wool', out, 's5', 0); P.add('dark', dark, 's5', 0)
    def band(u, r, w): i = int(u*47); d = (C[min(i+1,47)]-C[max(i-1,0)]).normalized(); x = Vector((1,0,0)); y = d.cross(x); P.tube('gild', [C[i]+(x*cos(k/24*tau)*.84+y*sin(k/24*tau))*r for k in range(25)], w, 7, 's5')
    band(1., .096, .0065); band(.86, .068, .005); band(.56, .034, .004); band(.18, .022, .004); P.tube('gild', [C[0]+(C[0]-C[1]).normalized()*.02, C[0], C[1]], .018, 14, 's5', .015)
    P.tube('cloth2', [C[8]+Vector((0,0,-.02)), C[14]+Vector((.02,0,-.12)), C[24]+Vector((.03,0,-.17)), C[34]+Vector((.02,0,-.12)), C[39]+Vector((0,0,-.05))], .005, 7, 's5')
def tablets(P):
    """The two tables of stone, open like a book. The right hand has them by the lower corner, the left one holds on, see `second_hand` in figures.rs."""
    from eden import tables, by_kind
    for _, m, bm in tables():
        bm.transform(Matrix.Translation(GRIP + Vector((-.12, .17, 0)))); [P.add(k, b, 't7', .4, False) for k, b in (by_kind(bm) if m == 'stone' else [(m, bm)]) if b.faces]
def loft(P, m, secs, joint, seg=16, fine=5):
    """A bone: ellipses along a line that lies in the plane of y and z. secs: (y, z, half its height, half its thickness)."""
    S = [Vector(q) for q in secs]; S = [S[0]*2-S[1]] + S + [S[-1]*2-S[-2]]; L = [.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for a, b, c, d in zip(S, S[1:], S[2:], S[3:]) for t in [k/fine for k in range(fine)]] + [S[-2]]; bm = bmesh.new(); R = []
    for i, q in enumerate(L):
        d = L[min(i+1, len(L)-1)]-L[max(i-1, 0)]; d = Vector((d[0], d[1])).normalized(); R.append([bm.verts.new(GRIP+Vector((q[3]*sin(k/seg*tau), q[0]-d.y*q[2]*cos(k/seg*tau), q[1]+d.x*q[2]*cos(k/seg*tau)))) for k in range(seg)])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1)%seg], b[(k+1)%seg], b[k])) for k in range(seg)]
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return P.add(m, bm, joint, 1., solid=True)
def jawbone(P):
    """Half the jaw of an ass, held by the end where the front teeth sit: a bow of bone that rises at the back into the hinge, teeth inwards."""
    g = lambda *q: GRIP + Vector(q); b = lambda *a, **k: P.box(*a, joint='j6', **k)
    loft(P, 'marble', [(-.150,-.034,.005,.008), (-.142,-.026,.013,.014), (-.115,-.012,.017,.014), (-.07,-.003,.016,.013), (.0,.0,.016,.012), (.07,.002,.019,.012), (.13,.006,.026,.015), (.21,.008,.034,.017), (.29,.004,.040,.016), (.36,-.010,.050,.013), (.415,-.045,.058,.011), (.445,-.095,.052,.010), (.455,-.135,.038,.010), (.458,-.160,.020,.009)], 'j6')
    loft(P, 'marble', [(.462,-.125,.020,.010), (.474,-.165,.016,.011), (.482,-.190,.019,.017), (.485,-.203,.015,.015), (.486,-.208,.004,.005)], 'j6'); loft(P, 'marble', [(.420,-.115,.022,.009), (.404,-.155,.015,.007), (.386,-.188,.009,.006), (.374,-.205,.003,.003)], 'j6')   # the hinge, and the horn before it
    for k in range(7): y = .100+k*.0345; h = .034-.0015*abs(k-3); b('white', g(0, y, -.030-.0045*k-(.004 if k%2 else 0)), (.021+.001*k, .0305, h+.014), rot=(3*k-10,0,0), bevel=.006, taper=(1.14,1.10))
    for k in range(3): b('white', g((k-1)*.0095, -.153-.002*(k==1), -.050), (.0095,.013,.036), rot=(-28,0,0), bevel=.004, taper=(1.2,1.2))
    P.tube('leather', [g(0, -.085+k*.012, -.004+.004*min(1,k/6)) for k in range(13)], .0195, 14, 'j6', flat=.82)
    for k in range(5): P.tube('cloth2', [g(.0205*.82*cos(a/20*tau), -.076+k*.030+.004*sin(a/20*tau), -.002+.0205*sin(a/20*tau)) for a in range(21)], .0026, 6, 'j6')
def carbine(P):
    g = lambda *q: GRIP + Vector(q); b = lambda *a, **k: P.box(*a, joint='w2', **k)
    b('leather', g(0,-.005,-.005), (.034,.050,.115), rot=(-14,0,0), bevel=.010, taper=(1,1.1)); b('hull2', g(0,.135,.070), (.052,.340,.072), bevel=.010); b('dark', g(0,-.105,.062), (.044,.170,.058), bevel=.012); b('dark', g(0,-.200,.050), (.040,.030,.110), bevel=.010); b('steel', g(0,.120,.112), (.030,.240,.016), bevel=.004)
    for i in range(7): b('dark', g(0,.200+i*.017,.088), (.056,.007,.040), bevel=.002)
    P.tube('steel', [g(0,.30+k*.04,.076) for k in range(9)], .0135, 14, 'w2'); P.lathe('dark', [(.014,0),(.021,.004),(.021,.052),(.016,.056),(.010,.050)], g(0,.60,.076), (-90,0,0), 16, 'w2'); P.lathe('copper', [(.018,0),(.030,.004),(.030,.085),(.018,.090)], g(0,.150,-.012), (0,0,0), 16, 'w2'); b('glowblue', g(.0275,.115,.075), (.003,.050,.007), bevel=.001); P.tube('rubber', [g(.02,.17,.02), g(.045,.20,.03), g(.05,.25,.05), g(.028,.29,.066)], .006, 8, 'w2')

# ---------------------------------------------------------------- the houses' soldiers
def armour(P, big):
    m, h = ('hull2', 'house'); suit(P, 'cloth2'); gloves(P, 'leather'); boots(P, 'leather', 'rubber', 'dark'); belt(P, 'leather', 'steel', 'leather')
    # breast and back of three overlapping lames, open at the sides
    for i, (z0, z1, o) in enumerate(((1.050,1.165,.024), (1.140,1.270,.029), (1.245,1.462,.034))):
        for y in (1, -1): P.plate(m if i < 2 or y < 0 else h if big else m, lambda c, y=y: abs(c.x) < .22 and c.y*y > -.03 and .96 < c.z < 1.56, [((0,0,z1),(0,0,1)), ((0,0,z0),(0,y*.10,-1)), ((.158,0,1.3),(1,0,.30 if i == 2 else 0)), ((-.158,0,1.3),(-1,0,.30 if i == 2 else 0)), ((0,y*.012,0),(0,-y,0))], o, .008, .003, 16, int(i == 2), only='chest')
    for s in (-1, 1):
        n = 4 if big else 3
        P.plate(h, lambda c, s=s: c.x*s > .10 and 1.18 < c.z < 1.56, [((s*.135,0,1.44),(-s,0,-.45)), ((s*.24,0,1.392),(s*.22,0,-1))], .020 + n*(.007 if big else .0045), .008, .003, 12, 1, only='soft')
        for i in range(1, n): z = 1.40 - i*.050; P.plate(m, lambda c, s=s: c.x*s > .17 and 1.10 < c.z < 1.50, [((s*(.204 if i == 1 else .190),0,z),(-s,0,-.2 if i == 1 else 0)), ((s*.24,0,z-.034),(s*.16,0,-1)), ((s*.24,0,z+.028),(-s*.16,0,1))], .018 + (n-i)*(.006 if big else .0045), .007, .0025, 12, 1, only='arm')   # rings around the arm, each under the one above
        P.plate(m, lambda c, s=s: c.x*s > .186 and .92 < c.z < 1.16, [((0,0,1.105),(0,0,1)), ((0,0,.965),(0,0,-1))], .017, .009, .003, 10, only='arm'); P.plate('steel', lambda c, s=s: c.x*s > .186 and .92 < c.z < 1.20, [((0,0,1.116),(0,0,1)), ((0,0,1.096),(0,0,-1))], .023, .008, .002, 10, only='arm')
        P.plate(m, lambda c, s=s: c.x*s > 0 and c.y > -.02 and .24 < c.z < .56, [((0,0,.475),(0,0,1)), ((0,0,.335),(0,0,-1)), ((0,.010,.5),(0,-1,0))], .022, .010, .004, 12, 1); P.plate(m, lambda c, s=s: c.x*s > 0 and c.y > -.02 and .40 < c.z < .66, [((0,0,.580),(0,0,1)), ((0,0,.480),(0,0,-1)), ((0,.018,.5),(0,-1,0))], .027, .010, .004, 12, 1)
        for i in range(3): P.plate(m, lambda c, s=s: .01 < c.x*s < .188 and .66 < c.z < 1.02, [((0,0,.965-i*.062),(0,0,1)), ((0,0,.895-i*.062),(0,0,-1)), ((s*(.060+i*.008),0,0),(-s,0,0))], .030+i*.004, .007, .003, 12, only='trunk')
    # a panel in the house's colour before and behind, bent with the hips
    for y in (1, -1):
        bm = bmesh.new(); R = [[bm.verts.new((x*(.062+.018*j/12), y*(.150+.012*j/12) + .004*sin(x*7+j*.7) + (.006 if y > 0 else -.012), .985-j*.036)) for x in (-1,-.6,-.2,.2,.6,1)] for j in range(13)]
        for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(5)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); y*sum(f.normal.y for f in bm.faces) < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); P.thicken(bm, .006); P.add(h, bm, 'body', .5)
    P.box('dark', (0,-.170,1.300), (.170,.050,.170), (3,0,0), 'torso', .014); [P.box('steel', (x,-.198,1.300), (.012,.010,.130), (3,0,0), 'torso', .003) for x in (-.055,-.018,.018,.055)]
def helm(P, m, trim):
    """A knight's helm: plain casque, a keel from brow to chin, one dark slit to see through and holes to breathe through. Nothing looks out."""
    P.dome('hollow', (-180,180), (-50,89), .012, .006, (32,12), soft=10); keel = lambda a: .012*math.exp(-(a/13)**2)
    P.dome(m, (-180,180), (9,89), lambda a, b: .034 + keel(a)*smooth(89,60,b), .010, (56,14), soft=12); P.dome(m, (62,298), (-34,11), .034, .010, (36,8), soft=12)
    P.dome(m, (-66,66), (-56,-1), lambda a, b: .034 + keel(a) + .016*math.exp(-(a/30)**2)*smooth(-18,-44,b), .010, (36,12), soft=12)   # the face, up to the slit
    P.dome(m, (-6,6), (-2,10), lambda a, b: .034 + keel(a), .010, (6,4), soft=12); P.dome(trim, (-180,180), (9,14), lambda a, b: .040 + keel(a), .008, (56,2), soft=12); P.dome(trim, (-66,66), (-4,-.5), lambda a, b: .040 + keel(a), .007, (36,2), soft=12)
    for s in (-1,1):
        for r in range(3):
            for c in range(3): P.dome('hollow', (s*(20+c*9)-1.6, s*(20+c*9)+1.6), (-17-r*7, -14-r*7), lambda a, b: .0345 + keel(a) + .016*math.exp(-(a/30)**2)*smooth(-18,-44,b), .012, (2,2), soft=12, bevel=0)
    for i in range(3): P.lathe(m, [(.106+.010*i,.0), (.118+.012*i,-.034), (.124+.012*i,-.034), (.113+.010*i,.002)], (0,.012,1.560-.022*i), (6,0,0), 32, 'torso' if i == 2 else 'head', (1,1.06,1))
    for s in (-1, 1): P.lathe('steel', [(.022,0),(.026,.004),(.026,.012),(.018,.016),(.004,.016)], (s*.120,.010,1.655), (0,s*90,0), 20, 'head')
def trooper(P): armour(P, False); helm(P, 'hull2', 'house'); hook(P); carbine(P)
def champion(P):
    armour(P, True); helm(P, 'gold', 'house')
    # a half disc of thin ribs over the crown
    for i in range(19): a = rad(-84 + i*9.33); d = Vector((sin(a), 0, cos(a))); c = Vector((0,-.030,1.700)); L = .215 + .055*cos(a)**2; P.box('gold' if i % 2 else 'house', c + d*(.135+L/2), (.010 if i % 2 else .022, .012, L), (0,-math.degrees(-a),0), 'head', .002)
    for s in (-1, 1):   # clasps of the cape, on top of the breastplate
        c, n = _st.find_nearest(Vector((s*.112,.14,1.415)))[:2]; r = math.degrees(math.atan2(n.x, n.y)); P.lathe('gold', [(.012,0),(.034,.004),(.036,.012),(.024,.020),(.004,.022)], c + n*.036, (-90+math.degrees(math.asin(n.z)),0,-r), 24, 'torso')
    hook(P); carbine(P); P.cloth('house')

# ---------------------------------------------------------------- the multitude
PARTS = ['robe', 'scarf', 'skin', 'eye', 'rope', 'basket', 'bread', 'lily', 'lantern', 'flame', 'leaf']   # what crowd.gdshader calls them by number. From `basket` on they are only there while somebody carries them
def hangs(x, y, z):   # cloth gives between two joints: from the girdle to the thighs, from a knee to the shin, and in the middle from one leg to the other
    a, b = ('L', 'R') if x < 0 else ('R', 'L'); wide = .16 if z > .60 else .105; near = 1 - abs(smooth(-wide, wide, x)*2 - 1)   # 1 in the middle
    if z > .93: return 'body', 'torso', smooth(1.02, 1.12, z)
    if z > .60: return ('leg'+a, 'leg'+b, near/2) if near > .45 and z < .84 and y > 0 else ('leg'+a, 'body', max(smooth(.66, .95, z), smooth(-.02, -.12, y)*smooth(.50, .80, z)))   # what is behind stays behind, or whoever sits has no seat
    if near > .3: return ('leg'+a, 'leg'+b, near/2) if z > .50 else ('shin'+a, 'shin'+b, near/2)
    return 'shin'+a, 'leg'+a, smooth(.40, .60, z)
def fold(a, k): return k*(cos(6*a+.5) + .45*sin(3*a+1.1))
def pilgrim(P):
    """One of the multitude, a hundredth of the price of a player: a robe like a bell, a cloth over a round head, two strokes for eyes, no more. As big as the human all others are cut from, and it hangs on the same joints."""
    n = 20; R = []
    for z, rx, ry, y0, k in ((1.525,.070,.066,.004,0), (1.490,.120,.090,.0,0), (1.425,.182,.112,-.004,.002), (1.310,.178,.128,.0,.003), (1.190,.160,.122,.002,.005), (1.105,.144,.108,.004,.006), (1.050,.166,.131,.004,.008), (.940,.188,.158,.0,.010), (.760,.204,.180,-.004,.013), (.560,.222,.200,-.008,.017), (.330,.246,.224,-.012,.022), (.065,.276,.252,-.016,.027)):
        R.append([(cos(a)*(rx+fold(a,k)), sin(a)*(ry+fold(a,k)) + y0, z + (.012*sin(5*a) if z < .1 else 0)) for a in (i/n*tau for i in range(n))])
    P.sheet('robe', R, hangs)
    for s in (-1, 1):
        d = 'L' if s < 0 else 'R'; c = [((s*.150,.0,1.452),.058,.066), ((s*.212,.0,1.395),.060,.070), ((s*.232,-.004,1.270),.058,.072), ((s*.242,-.010,1.150),.062,.082), ((s*.244,-.020,1.040),.070,.100), ((s*.246,-.034,.945),.078,.122)]; m = 8
        P.sheet('robe', [[(x + cos(a)*rx, y + sin(a)*ry, z - (.030*max(0, -sin(a)) if i == 5 else 0) + (s*cos(a)*-.030 if i == 0 else 0)) for a in (k/m*tau for k in range(m))] for i, ((x, y, z), rx, ry) in enumerate(c)],
            lambda x, y, z, d=d: ('torso', 'arm'+d, .5) if z > 1.40 and abs(x) < .20 else ('arm'+d, 'arm'+d, 0) if z > 1.20 else ('fore'+d, 'arm'+d, smooth(1.10, 1.21, z)))
        P.sheet('skin', [[(s*(x + cos(a)*rx), y + sin(a)*ry, z) for a in (k/6*tau for k in range(6))] for x, y, z, rx, ry in ((.243,.0,.99,.025,.029), (.243,.004,.900,.021,.027), (.238,.022,.850,.020,.044), (.232,.050,.800,.022,.036), (.224,.070,.755,.012,.022))], 'fore'+d, cap=2)
        P.sheet('skin', [[(s*(x + cos(a)*r), y + sin(a)*r, z) for a in (k/3*tau for k in range(3))] for x, y, z, r in ((.226,.040,.862,.012), (.212,.070,.828,.011), (.206,.082,.800,.006))], 'fore'+d, cap=2)
        P.sheet('skin', [[(s*(x + cos(a)*r), y + sin(a)*r*1.1, z) for a in (k/5*tau for k in range(5))] for x, y, z, r in ((.100,-.012,.34,.044), (.105,-.020,.11,.036))], lambda x, y, z, d=d: ('foot'+d if z < .2 else 'shin'+d,)*2 + (0,))
        P.sheet('skin', [[(s*(x + cos(a)*rx), y, max(z + sin(a)*rz, .004)) for a in ((k+.5)/6*tau for k in range(6))] for y, x, rx, z, rz in ((-.074,.106,.022,.030,.026), (-.040,.106,.036,.045,.060), (.040,.108,.040,.040,.056), (.125,.114,.047,.024,.032), (.194,.113,.034,.014,.013))], 'foot'+d, cap=3)
    # the cloth over the head: closed above the brow and below the chin, open between, and its edge stands out over the face
    X = 11; R = []
    for z, rx, ry, y0, gap in ((1.876,.004,.004,.0,0), (1.858,.076,.082,.0,0), (1.808,.130,.138,.004,0), (1.768,.148,.156,.008,33), (1.700,.156,.163,.010,45), (1.630,.150,.156,.010,44), (1.572,.134,.142,.008,31), (1.535,.128,.132,.004,0), (1.480,.176,.140,-.002,0), (1.400,.224,.160,-.008,0)):
        R.append([])
        for i in range(X+1):
            u = i/X*2-1; a = rad(180-gap)*u; e = abs(u)**6*(gap > 0); k = .012*sin(4*a+1)*smooth(1.54, 1.42, z); R[-1].append((sin(a)*(rx+k), -cos(a)*(ry+k) + y0 + .024*e, z + (.034*cos(a) if z < 1.45 else 0)))
    P.sheet('scarf', R, lambda x, y, z: ('head', 'torso', smooth(1.60, 1.47, z)), ring=False)
    P.sheet('skin', [[(.122*u*c, .150 - .042*u*u*c - .020*v*v, 1.668 + .128*v) for u in (-1,-.5,0,.5,1)] for v, c in ((1,.62), (.55,.94), (0,1), (-.55,.90), (-1.05,.60))], 'head', ring=False)
    for s in (-1, 1): P.sheet('eye', [[(s*(.047+.022*u), .1525 - .042*((.047+.022*u)/.122)**2, 1.676 - .010*(1-u*u) + h*(1-.55*u*u)) for u in (-1,-.4,.3,1)] for h in (.0056,-.0056)], 'head', ring=False)
    # girdle of rope with two ends
    P.sheet('rope', [[(cos(a)*(.156+r+.006*cos(6*a+.5)), sin(a)*(.120+r+.006*cos(6*a+.5)) + .004, 1.100 + h) for a in (i/12*tau for i in range(12))] for r, h in ((-.004,.017), (.012,.0), (-.004,-.017))], 'torso')
    for x, l in ((.030,.30), (.058,.23)): P.sheet('rope', [[(x + .4*t*.05 + cos(a)*r, .128 + .034*t + sin(a)*r, 1.095 - l*t) for a in (k/3*tau for k in range(3))] for t, r in ((0,.009), (.5,.008), (.9,.008), (1,.014))], hangs)
    # at the breast, held in both arms: bread, and lilies of the field
    C = (0, .300, 1.155); ring = lambda r, z, m=9, w=0.: [(C[0] + cos(k/m*tau)*r, C[1] + sin(k/m*tau)*r*.92, C[2] + z + w*(k % 2)) for k in range(m)]
    P.sheet('basket', [ring(.100,-.085), ring(.142,-.030), ring(.162,.042), ring(.146,.050), ring(.120,.010)], 'torso', cap=1)
    for x, y, z, r in ((-.060,.016,.050,.076), (.052,.052,.054,.068), (.034,-.050,.062,.066)): P.sheet('bread', [[(C[0] + x + cos(k/5*tau)*r*q, C[1] + y + sin(k/5*tau)*r*q*.9, C[2] + z + h) for k in range(5)] for q, h in ((1,.0), (.84,.034), (.34,.050))], 'torso', cap=2)
    for x, y, t, l in ((.096,.010,.7,.110), (-.070,-.060,-.6,.120)):
        q = (C[0] + x, C[1] + y, C[2] + .05); e = (q[0] + t*.06, q[1] + .02, q[2] + l); P.sheet('leaf', [[(q[0]-.005, q[1], q[2]), (q[0]+.005, q[1], q[2])], [(e[0]-.004, e[1], e[2]), (e[0]+.004, e[1], e[2])]], 'torso', ring=False)
        P.sheet('lily', [[(e[0] + cos(k/5*tau)*r, e[1] + sin(k/5*tau)*r, e[2] + h + (.012 if k % 2 and r > .02 else 0)) for k in range(5)] for r, h in ((.004,-.004), (.018,.020), (.046,.036))], 'torso', cap=1)
    # a small lamp of clay on a hook. The shader hangs it from the hand, straight down whatever the arm does
    G = (.236, .050, .800); hoop = lambda r, z, m=5: [(G[0] + cos(k/m*tau)*r, G[1] + sin(k/m*tau)*r, G[2] + z) for k in range(m)]
    P.sheet('lantern', [hoop(.004,.0,3), hoop(.004,-.075,3)], 'foreR'); P.sheet('lantern', [hoop(.006,-.070), hoop(.040,-.098), hoop(.050,-.108), hoop(.034,-.110)], 'foreR', cap=1); P.sheet('flame', [hoop(.034,-.110), hoop(.041,-.150), hoop(.034,-.190)], 'foreR'); P.sheet('lantern', [hoop(.036,-.188), hoop(.050,-.194), hoop(.040,-.216), hoop(.024,-.220)], 'foreR', cap=2)
def pilgrim_far(P):
    """The same with a quarter of the triangles, from some metres on: nothing that shows in the outline is left out. Fewer corners cut a circle smaller, so each is a little wider."""
    plain(P, 9, [(1.496,.112,.084,.0), (1.425,.184,.114,-.004), (1.190,.163,.125,.002), (1.095,.149,.113,.004), (1.030,.174,.139,.004), (.900,.196,.168,-.001), (.720,.212,.189,-.005), (.500,.232,.210,-.009), (.280,.256,.234,-.013), (.065,.286,.262,-.016)], 5, (0, 2, 3, 5), 7, True)
def pilgrim_shade(P):
    """And the one that only casts shadows."""
    plain(P, 6, [(1.440,.190,.120,-.004), (1.060,.170,.135,.004), (.760,.215,.195,-.004), (.480,.240,.220,-.009), (.065,.292,.268,-.016)], 3, (0, 3, 5), 5, False)
def plain(P, n, robe, m, arm, X, face):
    turn = lambda k, n: (k+.5)/n*tau; net = lambda c, n: [[(x + cos(turn(k, n))*rx, y + sin(turn(k, n))*ry, z) for k in range(n)] for x, y, z, rx, ry in c]
    P.sheet('robe', net([(0, y, z, rx, ry) for z, rx, ry, y in robe], n), hangs)
    for s in (-1, 1):
        d = 'L' if s < 0 else 'R'; c = [(s*.150,.0,1.452,.060,.068), (s*.212,.0,1.395,.063,.074), (s*.232,-.004,1.270,.062,.076), (s*.242,-.010,1.150,.066,.087), (s*.244,-.020,1.040,.074,.105), (s*.246,-.040,.938,.083,.128)]
        P.sheet('robe', net([c[i] for i in arm], m), lambda x, y, z, d=d: ('torso', 'arm'+d, .5) if z > 1.40 and abs(x) < .20 else ('arm'+d, 'arm'+d, 0) if z > 1.20 else ('fore'+d, 'arm'+d, smooth(1.10, 1.21, z)))
        P.sheet('skin', net([(s*.243,.002,.96,.026,.030), (s*.235,.030,.835,.022,.044), (s*.224,.070,.758,.013,.022)][0 if face else 1:], 4 if face else 3), 'fore'+d)
        if face: P.sheet('skin', [[(s*(.107 + x), y, z) for x, z in q] for y, q in ((-.066, ((-.024,.006), (.024,.006), (.022,.066), (-.022,.066))), (.060, ((-.040,.004), (.040,.004), (.034,.078), (-.034,.078))), (.186, ((-.032,.004), (.036,.004), (.030,.024), (-.026,.024))))], 'foot'+d, cap=2)
    H = [(1.874,.002,.002,.0,0), (1.854,.082,.088,.0,0), (1.808,.134,.142,.004,0), (1.768,.151,.159,.008,33), (1.660,.156,.163,.010,45), (1.560,.134,.142,.007,24), (1.530,.131,.136,.004,0), (1.390,.232,.166,-.008,0)]; R = []
    for z, rx, ry, y0, gap in H if face else [(z, rx, ry, y0, 0) for z, rx, ry, y0, _ in (H[0], H[3], H[5], H[7])]:
        R.append([]); a_ = [i/X*2-1 for i in range(X+1)]
        for u in a_: a = rad(180-gap)*u; e = abs(u)**6*(gap > 0); R[-1].append((sin(a)*rx, -cos(a)*ry + y0 + .024*e, z + (.034*cos(a) if z < 1.45 else 0)))
    P.sheet('scarf', R, lambda x, y, z: ('head', 'torso', smooth(1.60, 1.47, z)), ring=False)
    if face:
        P.sheet('skin', [[(.122*u*c, .150 - .042*u*u*c - .020*v*v, 1.668 + .128*v) for u in (-1,0,1)] for v, c in ((1,.66), (.3,1), (-1.05,.64))], 'head', ring=False)
        for s in (-1, 1): P.sheet('eye', [[(s*(.047+.022*u), .1545 - .042*((.047+.022*u)/.122)**2, 1.676 + h) for u in (-1,1)] for h in (.0050,-.0050)], 'head', ring=False)
        P.sheet('rope', net([(0,.004,1.118,.166,.130), (0,.004,1.082,.166,.130)], 8), 'torso')
        P.sheet('rope', [[(.026,.128,1.09), (.044,.130,1.09)], [(.036,.160,.80), (.056,.162,.80)]], hangs, ring=False)
    C = (0, .300, 1.155); k = 6 if face else 5; P.sheet('basket', net([(0, C[1], C[2]-.085, .106, .098), (0, C[1], C[2]+.050, .166, .152)], k), 'torso', cap=1)
    P.sheet('bread', net([(-.004, C[1]+.004, C[2]+.040, .128, .118), (.0, C[1], C[2]+.108, .066, .060)], k), 'torso', cap=2)
    if face:
        for x, y, t, l in ((.096,.010,.7,.110), (-.070,-.060,-.6,.120)): e = (C[0] + x + t*.06, C[1] + y + .02, C[2] + .05 + l); P.sheet('lily', [[(e[0] + cos(turn(k, 4))*r, e[1] + sin(turn(k, 4))*r, e[2] + h) for k in range(4)] for r, h in ((.006,-.004), (.044,.034))], 'torso')
    G = (.236, .050, .800); P.sheet('lantern', net([(G[0], G[1], G[2]-.068, .010, .010), (G[0], G[1], G[2]-.110, .050, .050)], 4), 'foreR'); P.sheet('flame', net([(G[0], G[1], G[2]-.110, .037, .037), (G[0], G[1], G[2]-.190, .037, .037)], 4), 'foreR'); P.sheet('lantern', net([(G[0], G[1], G[2]-.190, .050, .050), (G[0], G[1], G[2]-.204, .040, .040)], 4), 'foreR', cap=2)

if __name__ == '__main__':
    for n in sys.argv[1:] or ['worker', 'trooper', 'champion', 'pilgrim', 'pilgrim_far', 'pilgrim_shade']: P = Person(n); k = globals()[n](P); P.spare() if hasattr(P, 'few') else P.save(count=k)
