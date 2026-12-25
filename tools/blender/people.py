"""The people: one anatomical body (human.npz) dressed in layers that are cut from its own surface, so everything fits.
Every vertex carries two joints and a weight (UV), and baked wear and shade (colour). See docs/ART_GUIDE.md, "People".
Usage: python tools/blender/people.py [worker trooper champion]"""
import sys, os, math, numpy as np, bpy, bmesh
from mathutils import Vector, Matrix, noise
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import mat, COL, shade, DRAFT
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

class Person:
    def __init__(s, name): bpy.ops.wm.read_factory_settings(use_empty=True); s.name = name; s.l = []; s.side = {}
    def add(s, m, bm, joint=None, wear=1., smooth_=True, solid=False):
        """joint: name for a rigid part, None follows the skin under it."""
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces) if solid else None
        for f in bm.faces: f.smooth = smooth_
        s.l.append([m, bm, joint, wear]); return s
    def body(s, which='body'):
        bm = bmesh.new(); vs = [bm.verts.new(p) for p in BV]; w = bm.verts.layers.deform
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
    def save(s):
        W = [None if q[2] else skin(q[1]) for q in s.l]
        for k, side in s.side.items():   # pieces that say where they belong never follow the other side
            bm, w = s.l[k][1], W[k]
            if not len(w): continue
            if side == 'soft':   # gives way evenly from shoulder to arm
                bm.verts.ensure_lookup_table(); near = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
                for _ in range(40): w = np.array([(w[i] + w[q].mean(0))/2 for i, q in enumerate(near)])
                W[k] = w; continue
            if side == 'arm':   # asks only the arm's own skin
                bm.verts.ensure_lookup_table(); W[k] = np.array([np.mean([BW[q[1]] for q in ARMS.find_n(v.co, 4)], 0) for v in bm.verts]); W[k] /= W[k].sum(1)[:, None]; continue
            w[:, FORE if side == 'trunk' else FORE + ARM] = 0; n = w.sum(1); good = [i for i in range(len(w)) if n[i] > .3]; kd = KDTree(len(good)); [kd.insert(bm.verts[i].co, i) for i in good]; kd.balance(); w[good] /= n[good][:, None]
            for i in range(len(w)):
                if n[i] <= .3: w[i] = w[kd.find(bm.verts[i].co)[1]]
        def joints(k, v):
            if s.l[k][2] in TOOLS: a, n = TOOLS[s.l[k][2]]; return ((J.index(a)*16+n+.5)/256, 2.)   # V 2: part of tool n, drawn while it is held
            if s.l[k][2]: a = J.index(s.l[k][2]); return ((a*17+.5)/256, 0.)
            ww = W[k][v.index]; o = np.argsort(-ww); a, b = int(o[0]), int(o[1]); return ((a*16+b+.5)/256, float(ww[b]/(ww[a]+ww[b])))
        for (m, bm, joint, _), w in zip(s.l, W):   # an edge between arm and trunk would stretch into a sheet when the arm goes up
            if joint is None and len(w):
                arm = w[:, FORE + ARM].sum(1); bad = [e for e in bm.edges if abs(arm[e.verts[0].index] - arm[e.verts[1].index]) > (.30 if e.verts[0].co.z < 1.30 else .55)]
                if bad: c = np.mean([(abs(e.verts[0].co.x), e.verts[0].co.y, e.verts[0].co.z) for e in bad], 0); print('  TORN %s: %d of %d edges join arm and trunk near %.2f %.2f %.2f' % (m, len(bad), len(bm.edges), *c))
        baked = shade([(q[1], q[3]) for q in s.l], .30, .003, joints); names = []; out = bmesh.new(); uv = out.loops.layers.uv.new('UVMap'); col = out.loops.layers.float_color.new('Color')
        for m, bm, joint, wk in s.l:
            if m not in names: names.append(m)
            info = baked.pop(0)
            me = bpy.data.meshes.new('t'); bm.to_mesh(me); k = len(out.faces); off = len(out.verts); out.from_mesh(me); out.faces.ensure_lookup_table(); out.verts.index_update(); bpy.data.meshes.remove(me)
            for f in out.faces[k:]:
                f.material_index = names.index(m)
                for l in f.loops: i = info[l.vert.index - off]; l[uv].uv = (i[0][0], 1-i[0][1]); l[col] = i[1]
        if hasattr(s, 'sheet'):
            m, th = s.sheet; mi = len(names); names.append(m); X, Y = 40, 44
            for side in (0, 1):
                g = [[out.verts.new(((x/X-.5)*1.0, -.25 - side*th, 1.45-y/Y*1.2)) for x in range(X+1)] for y in range(Y+1)]
                for y in range(Y):
                    for x in range(X):
                        q = [(x,y), (x+1,y), (x+1,y+1), (x,y+1)]; q = q if side else q[::-1]; f = out.faces.new([g[b][a] for a, b in q]); f.material_index = mi; f.smooth = True
                        for l, (a, b) in zip(f.loops, q): l[uv].uv = (1 + a/X, 1 - b/Y); l[col] = (1, 0, 0, side)
        me = bpy.data.meshes.new(s.name); out.to_mesh(me); [me.materials.append(mat(n)) for n in names]; me.set_sharp_from_angle(angle=rad(50)); me.color_attributes.active_color = me.color_attributes['Color']; me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, s.name + '.glb'), export_apply=True, export_yup=True, export_animations=False, export_texcoords=True, export_vertex_color='ACTIVE')
        [print('  %-9s %6d tris' % (q[0], sum(len(f.verts)-2 for f in q[1].faces))) for q in s.l if DRAFT and len(q[1].faces) > 700]; print('PERSON %-9s %d tris' % (s.name, sum(len(p.vertices)-2 for p in me.polygons)))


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
def worker(P):
    suit(P, 'cloth2'); gloves(P, 'leather'); boots(P, 'leather', 'rubber', 'cloth'); belt(P, 'leather', 'copper', 'leather')
    # quilted breast and back, three plates of scuffed ceramic over it
    P.plate('quilt', lambda c: abs(c.x) < .22 and 1.0 < c.z < 1.52, [((0,0,1.47),(0,0,1)), ((0,0,1.045),(0,0,-1)), ((.165,0,1.3),(1,0,.22)), ((-.165,0,1.3),(-1,0,.22))], .016, .010, .004, 10, 1, only='chest', press=lambda p: .0075*abs(sin((p.z+.03*abs(p.x))*pi/.036))**.45)
    for s in (-1, 1): P.plate('white', lambda c, s=s: c.x*s > -.02 and c.y > .0 and 1.2 < c.z < 1.47, [((s*.008,0,0),(-s,0,0)), ((0,0,1.425),(s*.35,0,1)), ((0,0,1.275),(s*-.30,0,-1)), ((s*.150,0,0),(s,0,.25)), ((0,.03,0),(0,-1,0))], .031, .008, .003, 14, 1)
    P.plate('white', lambda c: abs(c.x) < .15 and c.y > 0 and 1.05 < c.z < 1.30, [((0,0,1.225),(0,0,1)), ((0,0,1.120),(0,0,-1)), ((.095,0,1.17),(1,0,-.4)), ((-.095,0,1.17),(-1,0,-.4)), ((0,.03,0),(0,-1,0))], .029, .008, .003, 14, 1)
    for s in (-1, 1):
        P.plate('white', lambda c, s=s: c.x*s > .12 and 1.28 < c.z < 1.55, [((s*.155,0,1.44),(-s,0,-.35)), ((0,0,1.335),(s*.25,0,-1))], .020, .008, .003, 10, 1, only='soft')
        P.plate('white', lambda c, s=s: c.x*s > 0 and c.y > -.02 and .40 < c.z < .66, [((0,0,.585),(0,0,1)), ((0,0,.455),(0,0,-1)), ((0,.020,.5),(0,-1,0))], .024, .010, .004, 12, 1)
        P.plate('leather', lambda c, s=s: c.x*s > 0 and .30 < c.z < .66, [((0,0,.545),(0,0,1)), ((0,0,.515),(0,0,-1))], .018, .006, .002, 8)
    wraps(P, 'cloth', 1, .975, 1.135, 6); wraps(P, 'cloth', -1, .975, 1.135, 6); P.plate('leather', lambda c: c.x < -.186 and .95 < c.z < 1.12, [((0,0,1.075),(0,0,1)), ((0,0,1.000),(0,0,-1)), ((-.238,0,0),(1,0,0))], .030, .010, .004, 10, only='arm')
    P.box('glass', (-.300,.004,1.036), (.010,.036,.052), (0,0,0), 'foreL', .003); P.box('glowblue', (-.3055,.004,1.050), (.004,.026,.005), (0,0,0), 'foreL', .001)
    harness(P, 'leather')
    # head: skin, wrapped cloth, a smooth mask with one slit of dark glass
    P.dome('cloth2', (-180,180), (-52,89), .008, .006, (40,18), soft=9)
    ring = lambda x: x*x
    P.dome('white', (-74,74), (-47,-4), lambda a, b: .013 + .016*math.exp(-(a/34)**2)*smooth(-50,-18,b), .007, (26,12), soft=9, edge=lambda a, b, x, y: (a, b + 7*ring(x)*(1-y) - 3*ring(x)*y))
    P.dome('glass', (-80,80), (-1,17), lambda a, b: .019, .006, (28,5), soft=10)
    P.dome('leather', (-82,82), (-7,0), lambda a, b: .024, .012, (30,3), soft=10); P.dome('leather', (-180,180), (17,25), lambda a, b: .022, .012, (48,3), soft=10)
    for s in (-1, 1): P.lathe('copper', [(.017,0),(.020,.003),(.020,.012),(.015,.016),(.014,.012),(.002,.012)], HEAD + Vector((s*.060,.092,-.062)), (-90,0,-s*36), 18, 'head')
    scarf(P, 'cloth'); hood(P, 'cloth'); still(P); leaf(P); sifter(P); wand(P); pick(P); stake(P); P.cloth('cloth')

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
TOOLS = dict(w1=('w1',1), w2=('w2',2), b3=('w2',3), l3=('foreL',3), p4=('w2',4), s5=('w2',5))   # joint it hangs on, number of the tool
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
    """The drumstake, folded for the way."""
    g = lambda *q: GRIP + Vector(q); P.tube('steel', [g(0,-.30+k*.06,0) for k in range(16)], .017, 14, 's5'); P.tube('leather', [g(0,-.075+k*.015,0) for k in range(11)], .021, 14, 's5')
    for k in range(12): a = k*.8; P.box('copper', g(.024*cos(a), .42+k*.014, .024*sin(a)), (.028,.006,.012), (0,-math.degrees(a),10), 's5', .002)
    P.lathe('horn', [(.030,0),(.085,.010),(.118,.034),(.122,.056),(.112,.056),(.060,.030),(.025,.026)], g(0,.215,0), (-90,0,0), 36, 's5'); P.lathe('copper', [(.120,0),(.127,.004),(.120,.008)], g(0,.262,0), (-90,0,0), 36, 's5'); P.lathe('quilt', [(.121,0),(.119,.007),(.050,.004),(.02,.002)], g(0,.272,0), (-90,0,0), 36, 's5')
    P.lathe('concrete', [(.020,0),(.066,.008),(.074,.030),(.070,.066),(.048,.080),(.020,.082)], g(0,-.215,0), (-90,0,0), 30, 's5'); P.lathe('hull', [(.018,0),(.040,.006),(.044,.026),(.030,.044),(.016,.046)], g(0,-.33,0), (-90,0,0), 24, 's5'); P.lathe('glow', [(.001,.003),(.010,.002),(.013,0)], g(0,-.336,0), (90,0,0), 16, 's5')
    for k in range(3): a = k*tau/3; P.tube('hull2', [g(.028*cos(a),.33,.028*sin(a)), g(.036*cos(a),.45,.036*sin(a)), g(.026*cos(a),.57,.026*sin(a))], .0085, 10, 's5', .005)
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
    """Smooth casque, slats before the eyes, a low keel from brow to nape, and lames that guard the neck."""
    P.dome('dark', (-180,180), (-50,89), .012, .006, (32,12), soft=10); P.dome(m, (-180,180), (14,89), lambda a, b: .034 + .010*math.exp(-(a/12)**2)*smooth(10,40,b), .010, (48,12), soft=12); P.dome(m, (62,298), (-34,16), .034, .010, (36,8), soft=12)
    P.dome(m, (-64,64), (-56,-15), lambda a, b: .034 + .018*math.exp(-(a/30)**2)*smooth(-20,-44,b), .009, (26,8), soft=12)
    for i in range(5): P.dome('steel' if i % 2 == 0 else 'dark', (-66,66), (-14+i*5.6, -10.4+i*5.6), .030 + .003*(i%2 == 0), .007, (22,2), soft=12, bevel=.0015)
    P.dome('glowblue', (-52,52), (-12,13), .016, .002, (18,2), soft=12, bevel=0); P.dome(trim, (-180,180), (12,17), .040, .008, (48,2), soft=12)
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

if __name__ == '__main__':
    for n in sys.argv[1:] or ['worker', 'trooper', 'champion']: P = Person(n); globals()[n](P); P.save()
