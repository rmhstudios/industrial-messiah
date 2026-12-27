"""Renders transparent menu icons from the models. Usage: python tools/blender/icons.py NAME..."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from kit import COL
from mathutils import Vector, Matrix
import re; lin = lambda h: tuple(((int(h[i:i+2], 16)/255 + .055)/1.055)**2.4 for i in (0, 2, 4))
H = os.path.dirname(os.path.abspath(__file__)); IN, OUT = H + '/../../assets/models/', H + '/../../assets/icons/'
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \["\w+", Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())})   # the colours the game paints with
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \[Color\("\w{6}"\), Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())}); COL['eye'] = lin('ffc62e'); COL['belt'] = lin('62c0ee'); COL['holy'] = lin('ffffff'); COL['sea'] = lin('9acbf4'); COL['paneblue'] = lin('a9bcff'); COL['panepink'] = lin('ffb3c4'); COL['panegold'] = lin('ffe09a'); COL['leafcrown'] = lin('6fc48a')   # the game paints the iris with a shader
def room():
    # a whole room, half its roof left off
    q = [('floor', x*2, y*2, 0) for x in range(3) for y in range(3)] + [('roof', x*2, 0, 0) for x in range(3)] + [('panel', x*2, -1, 0) for x in range(3)] + [('panel', -1, y*2, 90) for y in range(3)] + [(('panel','door','window')[x], x*2, 5, 0) for x in range(3)] + [(('window','panel','panel')[y], 5, y*2, 90) for y in range(3)]
    for m, x, y, a in q:
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
        for o in [o for o in bpy.context.selected_objects if o.parent is None]: o.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(a), 4, 'Z') @ o.matrix_world
def chariot():
    """The car on its two wheels, without the horses and the train of fire: they would leave no room for it."""
    import bmesh
    for m, x, z in (('chariot',0,0),('chariot_wheel',-.95,.55),('chariot_wheel',.95,.55)):
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
        for o in [o for o in bpy.context.selected_objects if o.parent is None]: o.matrix_world = Matrix.Translation((x, 0, z)) @ o.matrix_world
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); far = [v for v in b.verts if not -1.05 < (o.matrix_world @ v.co).y < .95]; bmesh.ops.delete(b, geom=far, context='VERTS'); b.to_mesh(o.data); b.free()
def gear(n):
    """What people make at the workshop. Only its picture is needed, so the model is not kept."""
    import tempfile; from kit import Model; from detail import Quad
    M = Model(n); M.fine = .3; U = (0, 0, 0)
    flat = lambda m, pts, t=.022, at=U, b=.006: M.poly(m, pts, t, at, (90,0,0), b)   # upright in the picture plane
    def sword(m, k=1.):
        flat(m, [(-.055*k,.02),(-.045*k,.14),(-.085*k,.42),(-.095*k,.62),(-.06*k,.84),(0,1.02),(.06*k,.84),(.095*k,.62),(.085*k,.42),(.045*k,.14),(.055*k,.02)]); M.cyl('leather', (0,0,-.21), .038, .36, seg=14, bevel=.004)
        for q in range(5): M.lathe('cloth2', (0,0,-.34+q*.07), [(.036,0),(.043,.012),(.036,.024)], 14)
        M.box('gild', (0,0,0), (.34,.075,.055), bevel=.016); [M.ball('gild', (q*.18,0,0), .042, seg=14) for q in (-1,1)]; M.ball('gild', (0,0,-.42), .058, seg=14)
    if n == 'gear_blade2': sword('steel', 1.15); [flat('white', [(-.012,.10),(-.016,.60),(0,.84),(.016,.60),(.012,.10)], .008, (0,y,0), 0) for y in (-.012,.020)]
    elif n == 'gear_blade3':   # it burns: tongues of coral behind tongues of gold
        def fire(m, y, w, h, s): flat(m, [(-.06,.0)] + [q for k in range(6) for q in ((-w*(.55+.45*math.sin(.5+k*.52)), .06+k*.155*h), (-w*(.98+.55*math.sin(.7+k*.5))-.03*s, .24+k*.155*h))][:-1] + [(.02*s,1.18*h)] + [q for k in range(5,-1,-1) for q in ((w*(.98+.55*math.sin(.7+k*.5))+.03*s, .19+k*.155*h), (w*(.55+.45*math.sin(.5+k*.52)), .02+k*.155*h))] + [(.06,.0)], .02, (0,y,0), 0)
        fire('copper', -.05, .17, 1.10, 1); fire('hull', -.025, .125, 1.0, -1); sword('white', .92)
    elif n == 'gear_bag':   # a goatskin with a wooden stopper
        M.lathe('leather', U, [(.02,0),(.20,.03),(.31,.14),(.34,.30),(.30,.48),(.19,.66),(.10,.78),(.075,.88),(.02,.89)], 30); M.lathe('gild', (0,0,.80), [(.085,0),(.105,.02),(.105,.06),(.08,.08)], 20); M.lathe('barkwhite', (0,0,.88), [(.05,0),(.055,.07),(.075,.09),(.075,.14),(.02,.16)], 16)
        M.tube('cloth2', [(.09,0,.84),(.40,0,.86),(.58,0,.58),(.50,0,.24),(.30,0,.14)], .026, 9); [M.box('cloth2', (.335*math.cos(q*.16-1.85)*.99,-.0+.335*math.sin(q*.16-1.85)*.99,.30+.02*(q%2)), (.03,.03,.09), (1,1), (0,0,math.degrees(q*.16-1.85)), .006) for q in range(5)]
        M.lathe('water', (.16,.36,-.06), [(.002,.0),(.055,.03),(.065,.07),(.045,.13),(.002,.22)], 16)
    elif n == 'gear_shield':   # a halo: the ring, a finer one in it, and rays that make a cross
        for r, w in ((.44,.030),(.36,.013)): M.tube('gild', [(r*sin_(k*7.5),0,r*cos_(k*7.5)) for k in range(49)], w, 10)
        for k in range(24): a = k*15; l = .24 if k % 6 == 0 else .13 if k % 3 == 0 else .07; w = .040 if k % 6 == 0 else .022; flat('halo', [(q*cos_(a)+r*sin_(a), r*cos_(a)-q*sin_(a)) for q, r in ((-w,.50),(w,.50),(w*1.2,.50+l*.35),(0,.50+l),(-w*1.2,.50+l*.35))][::-1], .02, (0,.01,0), .003)
    elif n == 'gear_jawbone':   # half the jaw of an ass: the hinge above, the grip where the front teeth sit
        def bow(P, k=6): return [tuple(.5*(2*b[i]+(c[i]-a[i])*t+(2*a[i]-5*b[i]+4*c[i]-d[i])*t*t+(3*b[i]-a[i]-3*c[i]+d[i])*t**3) for i in (0, 1)) for a, b, c, d in zip(P[-1:]+P[:-1], P, P[1:]+P[:1], P[2:]+P[:2]) for t in (q/k for q in range(k))]
        flat('stone', bow([(.03,-.56),(-.06,-.44),(-.105,-.18),(-.15,.12),(-.18,.40),(-.16,.64),(-.03,.83),(.15,.93),(.33,.99),(.42,.95),(.40,.87),(.30,.82),(.33,.74),(.45,.70),(.47,.62),(.38,.55),(.22,.50),(.12,.38),(.085,.14),(.065,-.14),(.075,-.38),(.13,-.50),(.11,-.58)]), .15, U, .035)
        for q in range(7): z = .36-q*.082; M.box('white', (.115-.008*q+(.045 if q == 0 else .015 if q == 1 else 0),0,z), (.13-.006*q,.085,.066), (1,1), (0,4*q-10,0), .016)
        for q in range(3): M.box('white', (.150-.010*q,0,-.495-.046*q), (.10,.05,.036), (1,1), (0,28+10*q,0), .012)
        M.tube('leather', [(-.012-.022*q/8,0,-.40+q*.034) for q in range(9)], .112, 16); [M.tube('cloth2', [(-.013-.020*q/4+.118*cos_(k*15),.118*sin_(k*15),-.38+q*.058+.012*sin_(k*15)) for k in range(25)], .012, 7) for q in range(5)]
    elif n == 'gear_bells':   # three on their ring, see eden.py
        from eden import jingle; jingle(M, 6)
    else:   # a shepherd's crook
        P = [(0,0,-.50),(.01,0,-.10),(-.01,0,.30),(0,0,.62)] + [(.20-(.20-.018*k)*cos_(k*30), 0, .70+(.21-.015*k)*sin_(k*30)) for k in range(1,10)]; M.tube('bark', P, .040, 12, .024); M.tube('leather', [(.004,0,-.02),(-.005,0,.10),(-.008,0,.22)], .052, 12)
        for z in (-.04,.24): M.lathe('gild', (0,0,z), [(.045,-.02),(.060,-.01),(.060,.01),(.045,.02)], 16)
        M.lathe('gild', (0,0,-.56), [(.004,0),(.036,.04),(.046,.10),(.040,.12)], 14); M.tube('cloth2', [(.05,0,.24),(.13,.02,.14),(.11,.02,.02),(.16,.02,-.08)], .016, 7)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
sin_ = lambda a: math.sin(math.radians(a)); cos_ = lambda a: math.cos(math.radians(a))
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    if n == 'room': room()
    elif n == 'chariot': chariot()
    elif n.startswith('gear_'): gear(n); s = bpy.context.scene
    else: bpy.ops.import_scene.gltf(filepath=IN + n + '.glb')
    import bmesh
    for o in [o for o in s.objects if o.type == 'MESH']:   # two faces in one plane trace black: lift every loose piece by its own hair's breadth
        b = bmesh.new(); b.from_mesh(o.data); shine = [k for k, m in enumerate(o.data.materials) if m and m.name.startswith('gleam')]; bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index in shine], context='FACES'); left = set(b.verts); i = 0   # light round an eye is not a thing
        while left:
            todo = [left.pop()]; i += 1
            while todo:
                v = todo.pop(); v.co.z += (i % 9)*.0009; v.co.y += (i % 9)*.0009
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w in left: left.discard(w); todo.append(w)
        b.to_mesh(o.data); b.free()
    bpy.context.view_layer.update()
    for m in bpy.data.materials:   # vertex colours carry wear and shade for the game, not paint
        for k in [k for k in (m.node_tree.links if m.node_tree else []) if k.to_socket.name == 'Base Color']: b = k.to_socket; m.node_tree.links.remove(k); b.default_value = (*COL.get(m.name.split('.')[0], (.5, .45, .4)), 1)
    P = [o.matrix_world @ Vector(c) for o in s.objects if o.type == 'MESH' for c in o.bound_box]; lo = Vector(map(min, *P)); hi = Vector(map(max, *P)); lo.z = max(lo.z, -.9 if n.startswith('gear_') else -.15); c = (lo + hi)/2
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; d = Vector((.42, 1, .16) if n == 'thopter' else (.75, 1, .62)).normalized(); cam.location = c + d*90; cam.data.clip_end = 300; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = (hi - lo).length*(1.02 if max(hi - lo) < 5 else .86)   # an eye looks at you
    if n in ('old', 'thopter'):   # long and thin: frame what is seen, not the box around it
        bpy.context.view_layer.update(); I = cam.matrix_world.inverted(); V = [I @ (o.matrix_world @ v.co) for o in s.objects if o.type == 'MESH' for v in o.data.vertices]; a, b = [min(v[k] for v in V) for k in (0, 1)], [max(v[k] for v in V) for k in (0, 1)]; cam.data.ortho_scale = max(b[0]-a[0], b[1]-a[1])*1.04; cam.location = cam.matrix_world @ Vector(((a[0]+b[0])/2, (a[1]+b[1])/2, 0)); s.view_settings.exposure = 1.3 if n == 'old' else 0.
    for a, e, col in ((-60, 2.6, (1, .95, .86)), (110, .8, (.55, .7, 1))):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); s.collection.objects.link(l); l.data.energy = e; l.data.color = col; l.rotation_euler = (math.radians(52), 0, math.radians(180 + a))
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.80, .84, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .75
    s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.use_denoising = True; s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 256; s.view_settings.view_transform = 'Standard'; s.render.filepath = OUT + n + '.png'; s.render.threads_mode = 'FIXED'; s.render.threads = 2; bpy.ops.render.render(write_still=True)
