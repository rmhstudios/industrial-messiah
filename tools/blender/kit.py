"""Small modelling kit on top of bpy. Units are metres, Blender axes: +Y is the model's front, Z up.
Godot sees front as -Z. Every material name is a slot that scripts/client/mats.gd replaces at load."""
import bpy, bmesh, math, os
import places
from mathutils import Vector, Matrix, Euler

COL = dict(laurel=(.30,.42,.16), laurel2=(.42,.52,.26), twig=(.30,.20,.12), drupe=(.25,.20,.30), bloom1=(.95,.55,.55), bloom2=(.95,.86,.70), bloom3=(.70,.60,.92), band=(.80,.62,.42), cape=(.42,.34,.25), pearl=(.95,.92,.88), holy=(1,1,1), gleam=(1,1,1), flame=(1,.4,.15), stem=(.12,.45,.2), hollow=(0,0,0), peach=(.95,.62,.42), lilac=(.58,.48,.85), eye=(.95,.55,.06), iris=(.20,.08,.03), pupil=(.02,.01,.015), sclera=(.88,.82,.76), lip=(.46,.23,.17), hairlight=(.34,.18,.09), wool=(.40,.27,.17), stubble=(.37,.23,.16), hair=(.24,.12,.06), sash=(.42,.07,.07), halo=(1,.80,.38), gild=(.80,.55,.18), rust=(.36,.18,.10), hull=(.56,.44,.31), hull2=(.33,.27,.22), dark=(.09,.085,.08), steel=(.42,.41,.40), concrete=(.63,.53,.41), concrete2=(.45,.37,.29), copper=(.62,.32,.17),
    armour_a=(.68,.58,.44), armour_b=(.46,.42,.36), armour_c=(.46,.17,.10), paint=(.68,.58,.44), paint2=(.46,.42,.36), oxide=(.46,.17,.10), stone=(.60,.51,.40), enamel=(.92,.86,.74), pane=(.10,.16,.18), tube=(.10,.16,.18), paper=(.70,.60,.42),
    gold=(.85,.58,.22), rubber=(.045,.042,.04), glass=(.10,.16,.18), glow=(1,.42,.10), glowblue=(.18,.55,1), cloth=(.42,.34,.25), cloth2=(.13,.14,.17), quilt=(.20,.20,.23), leather=(.20,.13,.09), skin=(.52,.34,.24), pilgrim=(.80,.62,.56),
    worm=(.50,.40,.31), wormin=(.42,.17,.12), tooth=(.90,.84,.70), rock=(.55,.36,.24), spice=(.85,.36,.10), house=(.5,.1,.1), wing=(.5,.45,.38), duck=(.95,.75,.10), brick=(.70,.52,.33), water=(.1,.4,.7), white=(.85,.83,.78), cloud=(.92,.91,.96), dawn=(1,.84,.50), belt=(.06,.06,.06), sail=(.66,.52,.36), film=(.10,.09,.08), blade=(.12,.115,.11), inner=(.02,.02,.02), strut=(.12,.115,.11), pit=(.02,.02,.02), armour=(.16,.155,.145), armour2=(.09,.088,.085), horn=(.34,.31,.29))
def mat(n):
    m = bpy.data.materials.get(n)
    if not m:
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*COL[n], 1)
        b.inputs['Roughness'].default_value = .3 if n in ('glass','gold','steel') else .75; b.inputs['Metallic'].default_value = 1 if n in ('steel','gold','copper','dark','armour','armour2') else 0
        if n.startswith('glow'): b.inputs['Emission Color'].default_value = (*COL[n], 1); b.inputs['Emission Strength'].default_value = 6
    return m

GREY = False   # goods on belts carry their own colour: shade only
DRAFT = bool(os.environ.get('DRAFT'))   # DRAFT=1: shapes only, no baked shade
def _soft(a, b, x): t = min(max((x-a)/(b-a), 0), 1); return t*t*(3-2*t)
def _shade(job):
    k, lo, hi = job; layers, tree, rays, far, lift, extra = _JOB; bm, wk = layers[k]; out = []
    for v in bm.verts[lo:hi]:
        n = v.normal; hit = 0.
        if not DRAFT:
            q = n.to_track_quat('Z', 'Y')
            for r in rays:
                h = tree.ray_cast(v.co + n*lift, q @ r, far)
                if h[0]: hit += 1 - h[3]/far*.7
        es = [e.calc_face_angle_signed(0) for e in v.link_edges if len(e.link_faces) == 2]; c, c0 = max(es, default=0), min(es, default=0)
        out.append((extra and extra(k, v), ((1-hit/len(rays),)*3 if GREY else (1-hit/len(rays), _soft(.25, .8, c)*wk, _soft(.2, .8, -c0))) + (1.,)))
    return out
def shade(layers, far, lift, extra=None, ghosts=(), light={}):
    """Per vertex: how much sky it sees, how rubbed its edge is, how deep in a corner it lies. -> [[(extra(k, v), colour)]].
    layers: [(bmesh in one common space, wear)]. All of them cast shade on each other, but for faces with the material light[layer]. Spread over the processor's cores."""
    global _JOB; import multiprocessing as mp; from mathutils.bvhtree import BVHTree
    all_ = bmesh.new()
    for k, (bm, w) in enumerate(layers):
        bm.normal_update(); bm.verts.ensure_lookup_table()
        if k in ghosts: continue   # not always there, so it casts no baked shade
        me = bpy.data.meshes.new('t'); bm.to_mesh(me); all_.from_mesh(me); bpy.data.meshes.remove(me)
        if k in light: all_.faces.ensure_lookup_table(); bmesh.ops.delete(all_, geom=[f for f in all_.faces[-len(bm.faces):] if f.material_index == light[k]], context='FACES')
    rays = [Vector((math.sin(a)*r, math.cos(a)*r, math.sqrt(1-r*r))) for a, r in ((i*2.39996, math.sqrt((i+.5)/32)) for i in range(32))]; _JOB = (layers, BVHTree.FromBMesh(all_), rays, far, lift, extra)
    jobs = [(k, i, min(i+400, len(q[0].verts))) for k, q in enumerate(layers) for i in range(0, len(q[0].verts), 400)]
    with mp.get_context('fork').Pool(4) as pool: parts = pool.map(_shade, jobs, 1)
    out = [[] for _ in layers]; [out[j[0]].extend(p) for j, p in zip(jobs, parts)]; all_.free(); return out

THIN = .055   # metres. Thinner tubes than this are rails, rungs and cables
class Model:
    def __init__(s, name):   # floor: least sky a vertex sees. Raise it where black joints would sparkle from afar. grime: most dirt a corner holds
        bpy.ops.wm.read_factory_settings(use_empty=True); s.name = name; s.parts = {}; s.cur = None; s.floor = 0.; s.grime = 1.; s.size = 1.; s.part('body')
    def part(s, name, at=(0,0,0), parent=None, fine=0):   # fine: longest edge in this part, if it is not that of the others
        s._rig = None; s.cur = dict(name=name, at=Vector(at), bm=bmesh.new(), mats=[], parent=parent, fine=fine); s.parts[name] = s.cur; return s
    def rig(s, code=0, at=(0,0,0)):
        """What is made from here on turns or slides about `at` while the building works. code: see case 9 of clockwork() in surf.gdshaderinc. rig() ends it."""
        s._rig = (code, *at) if code else None; return s
    def _mi(s, m):
        if m not in s.cur['mats']: s.cur['mats'].append(m)
        return s.cur['mats'].index(m)
    def _add(s, bm, m, at, rot, bevel, seg=2, smooth=True):
        if bevel > 0:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .5]
            if es: bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, profile=.6, affect='EDGES', clamp_overlap=True)
        M = Matrix.Translation(Vector(at) - s.cur['at']) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4(); bm.transform(M)
        mi = s._mi(m)
        for f in bm.faces: f.material_index = mi; f.smooth = smooth
        if s._rig:
            for n, q in zip(('rk','rx','ry','rz'), s._rig):
                k = bm.verts.layers.float.new(n)
                for v in bm.verts: v[k] = q
        me = bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); s.cur['bm'].from_mesh(me); bpy.data.meshes.remove(me); return s
    def box(s, m, at, size, taper=(1,1), rot=(0,0,0), bevel=.04, shift=(0,0)):
        """Box standing on `at`. taper scales the top, shift slides it."""
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = v.co.z > 0; v.co = Vector((v.co.x*size[0]*(taper[0] if t else 1) + (shift[0] if t else 0), v.co.y*size[1]*(taper[1] if t else 1) + (shift[1] if t else 0), (v.co.z+.5)*size[2]))
        return s._add(bm, m, at, rot, bevel)
    def cyl(s, m, at, r, h, r2=None, seg=24, rot=(0,0,0), bevel=.02):
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
        bmesh.ops.translate(bm, verts=bm.verts, vec=(0,0,h/2)); return s._add(bm, m, at, rot, bevel, 1)
    def ball(s, m, at, r, scale=(1,1,1), seg=24, rot=(0,0,0), cut=None):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg//2, radius=r); bmesh.ops.scale(bm, verts=bm.verts, vec=scale)
        if cut is not None: bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(0,0,cut), plane_no=(0,0,1), clear_inner=True)
        return s._add(bm, m, at, rot, 0)
    def lathe(s, m, at, prof, seg=32, rot=(0,0,0), lobes=0, depth=0, wild=0., grain=1.):
        """prof: [(radius, z)]. lobes/depth push the outline in and out (worm rings, fluted towers)."""
        bm = bmesh.new(); rings = []
        for r, z in prof:
            rings.append([bm.verts.new((r*(1+depth*math.cos(lobes*i/seg*math.tau))*math.cos(i/seg*math.tau), r*(1+depth*math.cos(lobes*i/seg*math.tau))*math.sin(i/seg*math.tau), z)) for i in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg): bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i]))
        if prof[0][0] > 1e-3 and prof[0] != prof[-1]: bm.faces.new(rings[0][::-1])   # a profile that closes on itself is a ring
        if prof[-1][0] > 1e-3 and prof[0] != prof[-1]: bm.faces.new(rings[-1])
        if wild:  # organic skin: stretched noise along the axis, so folds run lengthwise
            from mathutils import noise
            for v in bm.verts:
                r = Vector((v.co.x, v.co.y, 0)); q = Vector((v.co.x*grain, v.co.y*grain, v.co.z*grain*.45)); v.co += r.normalized()*wild*(noise.fractal(q, 1., 2., 4)) if r.length > .01 else Vector()
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); return s._add(bm, m, at, rot, 0)
    def tube(s, m, pts, r, seg=10, r2=None):
        pts = [Vector(p) for p in pts]; bm = bmesh.new(); rings = []; up = Vector((0,0,1)); n = len(pts)
        for i, p in enumerate(pts):
            d = (pts[min(i+1,n-1)] - pts[max(i-1,0)]).normalized(); x = d.cross(up) if i == 0 else x - d*x.dot(d); x = Vector((1,0,0)) if x.length < 1e-3 else x.normalized(); y = d.cross(x).normalized(); rr = r + ((r2 if r2 is not None else r) - r)*i/(n-1)  # noqa: F821  (x is read only after the first round has set it)
            rings.append([bm.verts.new(p + x*math.cos(k/seg*math.tau)*rr + y*math.sin(k/seg*math.tau)*rr) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg): bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i]))
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if max(r, r2 or 0) <= THIN:   # the shader keeps it at least a pixel wide
            k = bm.verts.layers.float.new('thin')
            for v in bm.verts: v[k] = r
        return s._add(bm, m, (0,0,0), (0,0,0), 0)
    def poly(s, m, pts, thick, at=(0,0,0), rot=(0,0,0), bevel=.02):
        """Outline in XY extruded up by thick."""
        bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x,y,0)) for x,y in pts]); r = bmesh.ops.extrude_face_region(bm, geom=[f]); bmesh.ops.translate(bm, verts=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)], vec=(0,0,thick)); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return s._add(bm, m, at, rot, bevel)
    def cloth(s, m, rows, seg=20, folds=7, amp=.05, open_front=0):
        """Draped skirt or cloak from rows of (z, rx, ry, y offset). Folds deepen toward the hem."""
        bm = bmesh.new(); R = []; n = len(rows)
        for j, (z, rx, ry, oy) in enumerate(rows):
            k = j/(n-1); a = amp*k; R.append([bm.verts.new(((rx+a*math.sin(folds*t))*math.cos(t), (ry+a*math.sin(folds*t+.7))*math.sin(t)+oy, z+.03*k*math.sin(folds*t*.5))) for t in [math.pi/2+math.radians(open_front)/2 + i/seg*(math.tau-math.radians(open_front)) for i in range(seg+1)]])
        for a, b in zip(R, R[1:]):
            for i in range(seg): bm.faces.new((a[i], b[i], b[i+1], a[i+1]))
        g = bm.faces[:]; bmesh.ops.solidify(bm, geom=g, thickness=.015); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return s._add(bm, m, (0,0,0), (0,0,0), 0)
    def bolts(s, m, at, r, n, size=.05, rot=(0,0,0), h=.05):
        M = Euler([math.radians(a) for a in rot]).to_matrix()
        for i in range(n):
            p = Vector(at) + M @ Vector((r*math.cos(i/n*math.tau), r*math.sin(i/n*math.tau), 0)); s.cyl(m, p, size, h, seg=6, rot=rot, bevel=0)
        return s
    def export(s, out, far=None, fine=None):
        """far: how far shade reaches, fine: longest edge, so shade has points to live on."""
        global GREY; GREY = s.name in ('item', 'pile', 'ingot', 'can', 'draught'); L = []
        for n, p in s.parts.items():
            bm = p['bm']; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); p['at'] = p['at']*s.size; bm.transform(Matrix.Translation(p['at']) @ Matrix.Scale(s.size, 4)); L.append(bm)
        lo = Vector([min((v.co[i] for bm in L for v in bm.verts), default=0) for i in range(3)]); hi = Vector([max((v.co[i] for bm in L for v in bm.verts), default=1) for i in range(3)]); size = (hi-lo).length
        far = far or min(max(size*.16, .05), 2.2); fine = fine or getattr(s, 'fine', 0) or max(size*.055, .10)
        for bm, p in zip(L, s.parts.values()):
            for _ in range(3):
                es = [e for e in bm.edges if e.calc_length() > (p['fine'] or fine)]
                if not es or len(bm.faces) > 40000: break
                bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        ground = bmesh.new(); r = size*2; q = [ground.verts.new((x*r, y*r, -.02 if lo.z < -.3 else lo.z-.001)) for x, y in ((-1,-1),(1,-1),(1,1),(-1,1))]; ground.faces.new(q); sits = lo.z < -.3
        baked = shade([(bm, 1.) for bm in L] + ([(ground, 0.)] if sits else []), far, getattr(s, 'lift', 0) or size*.0006 + .001, light={k: p['mats'].index('gleam') for k, p in enumerate(s.parts.values()) if 'gleam' in p['mats']}); ground.free(); objs = {}
        for (n, p), bm, info in zip(s.parts.items(), L, baked):
            col = bm.loops.layers.float_color.new('Color'); bm.verts.index_update()
            for f in bm.faces:
                for l in f.loops: c = info[l.vert.index][1]; l[col] = (max(c[0], s.floor), c[1], min(c[2], s.grime), *c[3:])
            rk = bm.verts.layers.float.get('rk')
            if rk:   # Godot reads x, up, back. An export turns the second number of each pair round
                q = [bm.verts.layers.float[n] for n in ('rx','ry','rz')]; u0 = bm.loops.layers.uv.new('rig'); u1 = bm.loops.layers.uv.new('rig2'); at = p['at'] if n != 'body' else Vector()
                for f in bm.faces:
                    for l in f.loops: a, b, c = (l.vert[k]*s.size for k in q); l[u0].uv = (l.vert[rk], 1-(a-at.x)); l[u1].uv = (c-at.z, 1+(b-at.y))
            k = bm.verts.layers.float.get('thin'); round_ = []
            if k:
                for f in bm.faces:
                    for l in f.loops:
                        if l.vert[k] > 0: c = l[col]; l[col] = (c[0], c[1], c[2], min(l.vert[k]*s.size*10, .98)); s.thin = getattr(s, 'thin', 0) + 1
                bm.edges.index_update(); round_ = [e.index for e in bm.edges if all(v[k] > 0 for v in e.verts) and len(e.link_faces) == 2 and e.calc_face_angle(0) < 1.4]
            bm.transform(Matrix.Translation(-p['at'])); me = bpy.data.meshes.new(n); bm.to_mesh(me); bm.free()
            for m in p['mats']: me.materials.append(mat(m))
            me.set_sharp_from_angle(angle=math.radians(38))
            for i in round_: me.edges[i].use_edge_sharp = False
            me.color_attributes.active_color = me.color_attributes['Color']; o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); objs[n] = o; o.location = p['at']
        for n, p in s.parts.items():
            par = p['parent'] or ('body' if n != 'body' else None)
            if par: objs[n].parent = objs[par]; objs[n].location = p['at'] - s.parts[par]['at']
        path = places.file(out, s.name); os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, export_apply=True, export_yup=True, export_animations=False, export_texcoords=any('rig' in o.data.uv_layers for o in objs.values()), export_extras=False, export_vertex_color='NAME', export_vertex_color_name='Color', export_all_vertex_colors=False)
        return sum(sum(len(q.vertices)-2 for q in o.data.polygons) for o in objs.values())
