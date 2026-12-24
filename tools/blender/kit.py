"""Small modelling kit on top of bpy. Units are metres, Blender axes: +Y is the model's front, Z up.
Godot sees front as -Z. Every material name is a slot that scripts/client/mats.gd replaces at load."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Euler

COL = dict(hull=(.56,.44,.31), hull2=(.33,.27,.22), dark=(.09,.085,.08), steel=(.42,.41,.40), concrete=(.63,.53,.41), concrete2=(.45,.37,.29), copper=(.62,.32,.17),
    gold=(.85,.58,.22), rubber=(.045,.042,.04), glass=(.10,.16,.18), glow=(1,.42,.10), glowblue=(.18,.55,1), cloth=(.42,.34,.25), cloth2=(.16,.14,.13), leather=(.20,.13,.09), skin=(.52,.34,.24),
    worm=(.50,.40,.31), wormin=(.42,.17,.12), tooth=(.90,.84,.70), rock=(.55,.36,.24), spice=(.85,.36,.10), house=(.5,.1,.1), wing=(.5,.45,.38), duck=(.95,.75,.10), brick=(.70,.52,.33), water=(.1,.4,.7), white=(.85,.83,.78))
def mat(n):
    m = bpy.data.materials.get(n)
    if not m:
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*COL[n], 1)
        b.inputs['Roughness'].default_value = .3 if n in ('glass','gold','steel') else .75; b.inputs['Metallic'].default_value = 1 if n in ('steel','gold','copper','dark') else 0
        if n.startswith('glow'): b.inputs['Emission Color'].default_value = (*COL[n], 1); b.inputs['Emission Strength'].default_value = 6
    return m

class Model:
    def __init__(s, name): bpy.ops.wm.read_factory_settings(use_empty=True); s.name = name; s.parts = {}; s.cur = None; s.part('body')
    def part(s, name, at=(0,0,0), parent=None):
        s.cur = dict(name=name, at=Vector(at), bm=bmesh.new(), mats=[], parent=parent); s.parts[name] = s.cur; return s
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
        if prof[0][0] > 1e-3: bm.faces.new(rings[0][::-1])
        if prof[-1][0] > 1e-3: bm.faces.new(rings[-1])
        if wild:  # organic skin: stretched noise along the axis, so folds run lengthwise
            from mathutils import noise
            for v in bm.verts:
                r = Vector((v.co.x, v.co.y, 0)); q = Vector((v.co.x*grain, v.co.y*grain, v.co.z*grain*.45)); v.co += r.normalized()*wild*(noise.fractal(q, 1., 2., 4)) if r.length > .01 else Vector()
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); return s._add(bm, m, at, rot, 0)
    def tube(s, m, pts, r, seg=10, r2=None):
        pts = [Vector(p) for p in pts]; bm = bmesh.new(); rings = []; up = Vector((0,0,1)); n = len(pts)
        for i, p in enumerate(pts):
            d = (pts[min(i+1,n-1)] - pts[max(i-1,0)]).normalized(); x = d.cross(up); x = Vector((1,0,0)) if x.length < 1e-3 else x.normalized(); y = d.cross(x).normalized(); rr = r + ((r2 if r2 is not None else r) - r)*i/(n-1)
            rings.append([bm.verts.new(p + x*math.cos(k/seg*math.tau)*rr + y*math.sin(k/seg*math.tau)*rr) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg): bm.faces.new((a[i], a[(i+1)%seg], b[(i+1)%seg], b[i]))
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return s._add(bm, m, (0,0,0), (0,0,0), 0)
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
        g = bm.faces[:]; ret = bmesh.ops.solidify(bm, geom=g, thickness=.015); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return s._add(bm, m, (0,0,0), (0,0,0), 0)
    def bolts(s, m, at, r, n, size=.05, rot=(0,0,0), h=.05):
        M = Euler([math.radians(a) for a in rot]).to_matrix()
        for i in range(n):
            p = Vector(at) + M @ Vector((r*math.cos(i/n*math.tau), r*math.sin(i/n*math.tau), 0)); s.cyl(m, p, size, h, seg=6, rot=rot, bevel=0)
        return s
    def export_figure(s, out):
        """One mesh for the whole figure. UV.x carries the joint number so the GPU can pose it (see native/src/figures.rs)."""
        J = ['body','torso','head','cape','armL','foreL','legL','shinL','armR','foreR','legR','shinR','w1','w2','footL','footR']; same = {'crest':'head','mantle':'cape'}
        # Around knees, ankles, elbows and hips a vertex follows two joints, so limbs bend instead of hinging. The part of UV.x
        # after the joint number says how much: below .5 shared with the joint above, over .5 with the one below.
        limb = {'foreL':'armL','foreR':'armR','shinL':'legL','shinR':'legR','legL':'body','legR':'body','footL':'shinL','footR':'shinR'}; below = {v:k for k,v in limb.items() if v != 'body'}
        def share(n, z):
            if n in limb: w = .5 - (s.parts[n]['at'].z - z) / .16; w = min(max(w, 0), .5)
            else: w = 0
            if w > 0: return .5 - w*.9
            if n in below: w = .5 - (z - s.parts[below[n]]['at'].z) / .16; return .5 + min(max(w, 0), .5)*.9
            return .5
        names = []; bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap')
        for n, p in s.parts.items():
            q = p['bm']; q.transform(Matrix.Translation(p.get('off', p['at']))); remap = []
            for m in p['mats']:
                if m not in names: names.append(m)
                remap.append(names.index(m))
            for f in q.faces: f.material_index = remap[f.material_index]
            j = J.index(same.get(n, n)); me = bpy.data.meshes.new('t'); q.to_mesh(me); q.free(); k = len(bm.faces); bm.from_mesh(me); bm.faces.ensure_lookup_table()
            for f in bm.faces[k:]:
                for l in f.loops: l[uv].uv = ((j+share(n, l.vert.co.z))/16, 1-min(max(l.vert.co.z/2.2, 0), 1))
        me = bpy.data.meshes.new(s.name); bm.to_mesh(me); bm.free(); [me.materials.append(mat(m)) for m in names]; me.set_sharp_from_angle(angle=math.radians(38))
        o = bpy.data.objects.new('body', me); bpy.context.collection.objects.link(o)
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, s.name + '.glb'), export_apply=True, export_yup=True, export_animations=False, export_texcoords=True); return len(me.polygons)
    def export(s, out):
        objs = {}
        for n, p in s.parts.items():
            me = bpy.data.meshes.new(n); bm = p['bm']; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(me); bm.free()
            for m in p['mats']: me.materials.append(mat(m))
            me.set_sharp_from_angle(angle=math.radians(38)); o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); objs[n] = o; o.location = p['at']
        for n, p in s.parts.items():
            par = p['parent'] or ('body' if n != 'body' else None)
            if par: objs[n].parent = objs[par]; objs[n].location = p['at'] - s.parts[par]['at']
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, s.name + '.glb'), export_apply=True, export_yup=True, export_animations=False, export_texcoords=False, export_extras=False)
        return sum(len(o.data.loop_triangles) or len(o.data.polygons) for o in objs.values())
