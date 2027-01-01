"""Renders transparent menu icons from the models. Usage: python tools/blender/icons.py NAME..."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from kit import COL
from mathutils import Vector, Matrix
import re; lin = lambda h: tuple(((int(h[i:i+2], 16)/255 + .055)/1.055)**2.4 for i in (0, 2, 4))
H = os.path.dirname(os.path.abspath(__file__)); IN, OUT = H + '/../../assets/models/', H + '/../../assets/icons/'
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \["\w+", Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())})   # the colours the game paints with
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \[Color\("\w{6}"\), Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())}); COL['eye'] = lin('ffc62e'); COL['belt'] = lin('62c0ee'); COL['holy'] = lin('ffffff'); COL['sand'] = lin('e8bd90'); COL['sea'] = lin('9acbf4'); COL['paneblue'] = lin('a9bcff'); COL['panepink'] = lin('ffb3c4'); COL['panegold'] = lin('ffe09a'); COL['leafcrown'] = lin('6fc48a')   # the game paints the iris with a shader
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
def lampstand():
    """With its seven flames, which are a model of their own, and without what stands in the ground."""
    import bmesh
    for m in ('lampstand', 'lampfire'): bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
    bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); o.matrix_world = Matrix(); bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(0,0,-.03), plane_no=(0,0,1), clear_inner=True); b.to_mesh(o.data); b.free()
def jacob():
    """The foot of Jacob's ladder, on the top step of its dais: the whole of it would be a stroke. Not the Behemoth's rung, which the model `ladder` is."""
    import bmesh
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + 'jacob.glb'); bpy.data.objects.remove(bpy.data.objects['rise']); bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); o.matrix_world = Matrix(); bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(0,0,6.3), plane_no=(0,0,1), clear_outer=True)
        bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z < .75 and math.hypot(v.co.x, v.co.y) > 2.1], context='VERTS'); b.to_mesh(o.data); b.free()
def rod():
    """With a length of its stem left out and the rest a little stouter, or it would be a hair."""
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + 'rod.glb'); bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        M = o.matrix_world.copy(); o.parent = None; o.data.transform(M); o.matrix_world = Matrix()
        for v in o.data.vertices: z = v.co.z; v.co.z = z if z < 1.6 else 1.6 + (z-1.6)*.28 if z < 5.3 else z - 2.66; v.co.x *= 1.25; v.co.y *= 1.25
def law():
    """Without the court they stand in, which would leave little room for them, and with the writing that the game puts on them."""
    import bmesh; from kit import mat
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + 'law.glb'); bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        court = [k for k, m in enumerate(o.data.materials) if m.name in ('concrete2', 'stone', 'bough', 'petal')]; b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); o.matrix_world = Matrix(); bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index in court], context='FACES'); bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(0,0,.13), plane_no=(0,0,1), clear_inner=True)
        loose = [v for v in b.verts if v.co.z < .44 and (abs(v.co.x) > 1.5 or v.co.y < -.9)]; bmesh.ops.delete(b, geom=loose, context='VERTS'); b.to_mesh(o.data); b.free()
    for s in (-1, 1):
        for k, (a, w) in enumerate(((0,.62),(0,.66),(-.06,.54),(0,.66),(-.10,.46))): bpy.ops.mesh.primitive_cube_add(size=1, location=(s*.52-a, .165, 1.84-k*.29)); o = bpy.context.object; o.scale = (w, .02, .085); o.data.materials.append(mat('hull2'))
def seller():
    """The Tower of Babel is 300 m high. Its picture has the steps and two floors, and the cloud comes down to them."""
    import bmesh; from kit import mat
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + 'seller.glb'); bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); o.matrix_world = Matrix(); high = o.name in ('pod', 'cloud'); o.parent = None
        bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(0,0,-1 if high else 15.5), plane_no=(0,0,1), clear_outer=True); b.to_mesh(o.data); b.free()
    for x, y, z, q, m in ((0,.4,15.6,2.6,'dawn'),(-2.6,.2,16.4,2.5,'cloud'),(2.7,.0,16.6,2.4,'cloud'),(.3,-.6,18.0,2.9,'cloud'),(-4.7,-.4,16.0,1.6,'cloud'),(4.8,-.6,16.2,1.5,'cloud')):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=q, location=(x,y,z)); o = bpy.context.object; o.scale = (1,1,.85); o.data.materials.append(mat(m)); bpy.ops.object.shade_smooth()
def temple():
    """The house as it stands in the end: all seven stages, not the bare site."""
    for m in ['temple'] + ['temple%d' % k for k in range(1, 8)]: bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
def harbour():
    """The quay without its feet in the water."""
    import bmesh
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + 'harbour.glb'); bpy.context.view_layer.update()
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); o.matrix_world = Matrix(); o.parent = None; bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(0,0,-.45), plane_no=(0,0,1), clear_inner=True); b.to_mesh(o.data); b.free()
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
    elif n == 'gear_shield':   # a halo: the ring, a finer one in it, and rays that make a cross
        for r, w in ((.44,.030),(.36,.013)): M.tube('gild', [(r*sin_(k*7.5),0,r*cos_(k*7.5)) for k in range(49)], w, 10)
        for k in range(24): a = k*15; l = .24 if k % 6 == 0 else .13 if k % 3 == 0 else .07; w = .040 if k % 6 == 0 else .022; flat('halo', [(q*cos_(a)+r*sin_(a), r*cos_(a)-q*sin_(a)) for q, r in ((-w,.50),(w,.50),(w*1.2,.50+l*.35),(0,.50+l),(-w*1.2,.50+l*.35))][::-1], .02, (0,.01,0), .003)
    elif n == 'gear_jawbone':   # half the jaw of an ass: the hinge above, the grip where the front teeth sit
        def bow(P, k=6): return [tuple(.5*(2*b[i]+(c[i]-a[i])*t+(2*a[i]-5*b[i]+4*c[i]-d[i])*t*t+(3*b[i]-a[i]-3*c[i]+d[i])*t**3) for i in (0, 1)) for a, b, c, d in zip(P[-1:]+P[:-1], P, P[1:]+P[:1], P[2:]+P[:2]) for t in (q/k for q in range(k))]
        flat('stone', bow([(.03,-.56),(-.06,-.44),(-.105,-.18),(-.15,.12),(-.18,.40),(-.16,.64),(-.03,.83),(.15,.93),(.33,.99),(.42,.95),(.40,.87),(.30,.82),(.33,.74),(.45,.70),(.47,.62),(.38,.55),(.22,.50),(.12,.38),(.085,.14),(.065,-.14),(.075,-.38),(.13,-.50),(.11,-.58)]), .15, U, .035)
        for q in range(7): z = .36-q*.082; M.box('white', (.115-.008*q+(.045 if q == 0 else .015 if q == 1 else 0),0,z), (.13-.006*q,.085,.066), (1,1), (0,4*q-10,0), .016)
        for q in range(3): M.box('white', (.150-.010*q,0,-.495-.046*q), (.10,.05,.036), (1,1), (0,28+10*q,0), .012)
        M.tube('leather', [(-.012-.022*q/8,0,-.40+q*.034) for q in range(9)], .112, 16); [M.tube('cloth2', [(-.013-.020*q/4+.118*cos_(k*15),.118*sin_(k*15),-.38+q*.058+.012*sin_(k*15)) for k in range(25)], .012, 7) for q in range(5)]
    elif n == 'gear_ephod':   # Exodus 28: a breastplate with twelve stones between two onyx clasps
        flat('sail', [(-.44,-.56),(.44,-.56),(.40,.42),(.24,.62),(-.24,.62),(-.40,.42)], .06, (0,-.05,0), .02); flat('gild', [(-.34,-.36),(.34,-.36),(.34,.38),(-.34,.38)], .05, (0,.01,0), .015); flat('scarlet', [(-.46,-.56),(.46,-.56),(.46,-.46),(-.46,-.46)], .08, (0,-.04,0), .01)
        for r in range(4):
            for c in range(3): M.ball(('water','lilac','copper','stem')[(r*2+c) % 4], ((c-1)*.21,.045,.28-r*.18), .075, (1.1,.6,.95), 12)
        for s in (-1,1): M.ball('dark', (s*.31,.03,.56), .10, (1,.6,1), 14); M.lathe('gild', (s*.31,-.01,.56), [(.10,-.03),(.13,0),(.10,.03)], 18, rot=(90,0,0)); M.tube('gild', [(s*.31,.03,.47),(s*.335,.04,.42),(s*.32,.04,.37)], .016, 6)
    elif n == 'gear_bells':   # three on their ring, see eden.py
        from eden import jingle; jingle(M, 6)
    else:   # a shepherd's crook
        P = [(0,0,-.50),(.01,0,-.10),(-.01,0,.30),(0,0,.62)] + [(.20-(.20-.018*k)*cos_(k*30), 0, .70+(.21-.015*k)*sin_(k*30)) for k in range(1,10)]; M.tube('bark', P, .040, 12, .024); M.tube('leather', [(.004,0,-.02),(-.005,0,.10),(-.008,0,.22)], .052, 12)
        for z in (-.04,.24): M.lathe('gild', (0,0,z), [(.045,-.02),(.060,-.01),(.060,.01),(.045,.02)], 16)
        M.lathe('gild', (0,0,-.56), [(.004,0),(.036,.04),(.046,.10),(.040,.12)], 14); M.tube('cloth2', [(.05,0,.24),(.13,.02,.14),(.11,.02,.02),(.16,.02,-.08)], .016, 7)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
def curse(n):
    """What the fruit does to people, see Data.FRUIT. Each has to be told from the others at 34 px: one shape, no scenery."""
    import tempfile; from kit import Model; from people import rad
    M = Model(n); M.fine = .3; n = n[6:]
    flat = lambda m, pts, t=.05, at=(0,0,0), b=.010: M.poly(m, pts, t, at, (90,0,0), b)
    def thorn(m, p, a, l=.17, r=.040): M.lathe(m, p, [(r*1.5,0),(r*.8,l*.25),(r*.35,l*.65),(.003,l)], 10, rot=(0,a,0))
    if n == 'thorns':   # a bramble, bent back on itself
        P = [(-.46,0,-.46),(-.40,0,-.18),(-.22,0,.06),(.02,0,.16),(.26,0,.10),(.36,0,-.10),(.26,0,-.28),(.06,0,-.28)]; from eden import spline; K = spline(P, 5); M.tube('twig', K, .052, 12, .022)
        for i, s in ((3,-1),(7,1),(11,-1),(14,1),(18,-1),(22,-1),(26,-1),(31,-1)):
            d = K[i+1]-K[i-1]; a = math.degrees(math.atan2(d.x, d.z)) + 90*s; thorn('tooth', K[i], a - 18*s, .23)
        P2 = spline([(-.36,0,-.10),(-.40,0,.16),(-.28,0,.42),(-.02,0,.52)], 5); M.tube('twig', P2, .036, 10, .014); [thorn('tooth', P2[i], math.degrees(math.atan2((P2[i+1]-P2[i-1]).x, (P2[i+1]-P2[i-1]).z)) + 90*s, .18, .030) for i, s in ((4,-1),(7,1),(11,-1))]
    elif n == 'sweat':   # three drops under a band across the brow
        K = [(.50*sin_(a),-.50*cos_(a)*.55+.2,.34+.05*cos_(a*1.0)) for a in range(100, 261, 8)]; K = [(x,-y,z) for x, y, z in K]
        for z in (-.055, 0, .055): M.tube('cloth2' if z else 'gild', [(x,y,q+z) for x, y, q in K], .040, 10)
        for x, z, r in ((-.27,-.10,.115),(.02,-.34,.150),(.28,-.02,.100)): M.lathe('water', (x,.10,z-r), [(.003,0),(r*.62,r*.16),(r*.95,r*.55),(r,r*.95),(r*.80,r*1.45),(r*.42,r*2.05),(.003,r*2.75)], 24)
    elif n == 'enmity':   # the serpent at the heel
        M.lathe('skin', (.20,0,-.18), [(.002,-.17),(.10,-.165),(.165,-.10),(.175,0),(.150,.14),(.118,.30),(.110,.46),(.125,.62),(.002,.63)], 24); M.ball('skin', (.40,0,-.24), .13, (1.9,.95,.72)); M.ball('skin', (.62,0,-.29), .085, (1.6,1.2,.62))
        from eden import spline; M.tube('stem', spline([(-.66,0,-.36),(-.50,0,-.40),(-.40,0,-.20),(-.52,0,.06),(-.46,0,.26),(-.30,0,.24)], 6), .040, 14, .078); M.ball('stem', (-.20,0,.17), .135, (1.35,.95,.78), rot=(0,28,0)); M.ball('leafdark', (-.115,0,.095), .10, (1.2,1.0,.45), rot=(0,34,0)); M.ball('eye', (-.19,.115,.225), .036)
        M.tube('petal', [(-.06,.0,.08),(.00,.03,.03)], .013, 6); [M.tube('petal', [(.00,.03,.03),(.045,.03,.03+z)], .010, 6, .004) for z in (-.050, .012)]
    elif n == 'nakedness':   # a halo in two
        for a0, a1, o in ((-62, 118, (.05,0,.04)), (140, 278, (-.06,0,-.07))):
            K = [(.40*sin_(a)+o[0],0,.40*cos_(a)+o[2]) for a in range(a0, a1+1, 6)]; M.tube('gild', K, .046, 12)
            for a in range(a0+14, a1-8, 30): l = .15; flat('halo', [(q*cos_(a)+r*sin_(a)+o[0], r*cos_(a)-q*sin_(a)+o[2]) for q, r in ((-.040,.47),(.040,.47),(0,.47+l))][::-1], .04, (0,.01,0), .003)
        [flat('gild', [(x-.05,z-.03),(x+.04,z-.05),(x+.03,z+.05)], .05) for x, z in ((.40,-.36),(-.42,.27),(.52,-.50))]
    elif n == 'dust':   # "for dust thou art": it runs out of nowhere onto its heap
        M.lathe('sand', (0,0,-.50), [(.60,0),(.57,.03),(.42,.12),(.24,.27),(.10,.42),(.03,.50),(.002,.52)], 32, wild=.04); M.lathe('sand', (0,0,-.02), [(.026,0),(.030,.20),(.046,.38),(.080,.50),(.002,.51)], 14)
        import random; g = random.Random(3); [M.ball('sand', (g.gauss(0,.13), .12+g.random()*.1, -.02+.5*g.random()), .016+.014*g.random(), seg=8) for _ in range(16)]; [M.ball('bark', (x,y,z), r, (1.2,1,.7), 10) for x, y, z, r in ((.44,.22,-.45,.045),(-.40,.30,-.46,.038),(.16,.40,-.40,.034))]
        M.ball('skin', (-.03,0,.60), .13, (1.35,1,.80), rot=(0,-12,0)); [M.lathe('skin', (.06+k*.052,.03-k*.02,.60-k*.012), [(.030,-.13),(.036,-.08),(.034,.02),(.002,.05)], 10, rot=(0,-20-k*10,0)) for k in range(3)]; M.lathe('skin', (-.13,0,.64), [(.075,0),(.070,.12),(.085,.24),(.002,.25)], 16, rot=(0,-62,0)); M.lathe('cloth2', (-.29,0,.725), [(.10,0),(.12,.03),(.13,.13),(.002,.14)], 16, rot=(0,-62,0))
    elif n == 'exile':   # the way back is kept by a flame
        W = lambda s, w, z0, z1: flat('marble', [(s*w+q,z0) for q in ((-.07,.07) if 1 else ())] + [(s*w+.07,z1),(s*w-.07,z1)], .20, (0,-.16,0)); W(-1,.40,-.62,.16); W(1,.40,-.62,.16)
        A = [(.47*cos_(a),.16+.47*sin_(a)) for a in range(0,181,12)] + [(.33*cos_(a),.16+.33*sin_(a)) for a in range(180,-1,-12)]; flat('marble', A, .20, (0,-.16,0)); [flat('marble', [(s*.40-.10,z),(s*.40+.10,z),(s*.40+.10,z+.07),(s*.40-.10,z+.07)], .26, (0,-.16,0)) for s in (-1,1) for z in (-.66,.13)]
        T = lambda m, y, k: flat(m, [(-.05*k,-.42),(-.17*k,-.20),(-.12*k,-.02),(-.20*k,.16),(-.10*k,.30),(-.07*k,.44),(.02,.74),(.07*k,.50),(.17*k,.32),(.12*k,.14),(.20*k,-.04),(.11*k,-.20),(.06*k,-.42)], .03, (0,y,0), 0); T('copper', .10, 1.15); T('gild', .14, .80)
        flat('holy', [(-.030,-.46),(-.045,.36),(0,.56),(.045,.36),(.030,-.46)], .03, (0,.19,0), .004); flat('gild', [(-.16,-.50),(.16,-.50),(.16,-.43),(-.16,-.43)], .07, (0,.19,0)); M.cyl('copper', (0,.19,-.60), .032, .20, seg=12); M.ball('gild', (0,.19,-.72), .050)
    elif n == 'toil':   # a spade whose handle gives
        c, q = (cos_(-28), sin_(-28)); R = lambda x, z: (x*c+z*q, z*c-x*q); flat('steel', [R(x, z) for x, z in ((-.17,-.24),(-.185,-.42),(-.13,-.60),(0,-.72),(.13,-.60),(.185,-.42),(.17,-.24),(.05,-.20),(-.05,-.20))], .035)
        L = lambda pts, r, m='twig': M.tube(m, [(R(x, z)[0], .0, R(x, z)[1]) for x, z in pts], r, 12); L([(0,-.44),(0,.06)], .052); [L([(x,.04),(x*1.3,.04+l)], .013) for x, l in ((-.026,.13),(.004,.09),(.028,.15))]
        U = lambda x, z: (R(.09,.19)[0] + x*cos_(-52)+z*sin_(-52)*-1*-1, R(.09,.19)[1] + z*cos_(-52)-x*sin_(-52)); K = lambda pts, r, m='twig': M.tube(m, [(U(x, z)[0], 0, U(x, z)[1]) for x, z in pts], r, 12); K([(0,.02),(0,.44)], .052); K([(-.15,.47),(.15,.47)], .052); [K([(x,.04),(x*1.2,-.10)], .012) for x in (-.026,.022)]
    else:   # one leaf of a fig tree
        from wear import FIG; k = 1.02; flat('laurel', [(a*k, .52-b*k) for a, b in FIG] + [(-a*k, .52-b*k) for a, b in FIG[-2:0:-1]], .04, b=.012)
        for a, b in ((0,.94),(.36,.70),(-.36,.70),(.38,.26),(-.38,.26)): M.tube('laurel2', [(a*k*u, .030+.01*(1-u), .52-(.03+(b-.03)*u)*k) for u in (0,.33,.66,1)], .022, 8, .006)
        M.tube('stem', [(0,.02,.50),(.02,.02,.62),(.07,.02,.72)], .024, 8, .030)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/curse_' + n + '.glb')
def blessing(n):
    """The seventh day's blessing: a small gilt sun, eight rays and no two alike, no face. Read at 28 px."""
    import tempfile; from kit import Model
    M = Model(n); M.fine = .3; turn = lambda q, a: (q[0]*cos_(a)+q[1]*sin_(a), q[1]*cos_(a)-q[0]*sin_(a))
    M.lathe('gild', (0,.10,0), [(.02,-.30),(.20,-.27),(.30,-.19),(.34,-.08),(.34,.02),(.02,.02)], 40, rot=(90,0,0)); M.tube('sail', [(.375*sin_(k*7.5),0,.375*cos_(k*7.5)) for k in range(49)], .030, 9)
    for k, (l, w, b) in enumerate(((.50,.115,.05),(.29,.090,-.07),(.41,.105,.06),(.33,.100,-.05),(.47,.110,-.06),(.27,.085,.08),(.44,.105,.04),(.35,.095,-.07))):   # the point leans to one side, as a flame does
        a = k*45+(4,-3,2,-5,3,5,-4,2)[k]; M.poly('gild' if k % 2 == 0 else 'copper', [turn(q, a) for q in ((-w,.43),(-w*.92,.43+l*.35),(b*.5-w*.45,.43+l*.72),(b,.43+l),(b*.6+w*.35,.43+l*.70),(w*.92,.43+l*.32),(w,.43))][::-1], .07, (0,0,0), (90,0,0), .012)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
def wonder(n):
    """The four wonders, each as one thing that reads at 40 px."""
    import tempfile, random; from kit import Model; from eden import sheet, fieldstone, horeb
    M = Model(n); M.fine = .3; g = random.Random(4); w = n[7:]
    if w == 'waters':   # two walls of water that curl away from a road
        for s in (-1,1):
            P = lambda u, v, s=s: Vector((s*(.17+.07*(1-u)+.34*max(0,v-.55)**1.4*1.7+.05*sin_(u*300+v*90)), .55-1.15*u, -.62+1.25*v-(.35*max(0,v-.85)*2)+.05*sin_(u*420)))
            sheet(M, 'sea', P, 16, 14, .05); sheet(M, 'water', lambda u, v, s=s, P=P: P(u, .12+.60*v)+Vector((-s*.035,0,0)), 16, 6, .02)
            sheet(M, 'sea', lambda u, v, s=s, P=P: P(u, 1)*(1-v)+Vector((s*(.62+.06*sin_(u*300)), .55-1.15*u, -.62))*v, 16, 8, .05)
            [M.ball('pearl', P(u, 1)+Vector((s*g.uniform(-.03,.05), 0, g.uniform(-.02,.05))), g.uniform(.05,.095), seg=12) for u in [i/11 for i in range(12)]]
        M.poly('spice', [(-.30,-.62),(.30,-.62),(.17,.55),(-.17,.55)], .06, (0,0,-.68), bevel=.01)
    elif w == 'sun':   # it stands over the hills and does not go down
        M.lathe('gild', (0,0,.12), [(.02,-.09),(.30,-.08),(.36,-.03),(.36,.03),(.02,.09)], 44, rot=(90,0,0))
        for k in range(-1, 14): a = -104+k*16.; l = .30 if k % 2 else .18; M.poly('sail' if k % 2 else 'gild', [(q*cos_(a)+r*sin_(a), r*cos_(a)-q*sin_(a)) for q, r in ((-.055,.43),(.055,.43),(.0,.43+l))][::-1], .05, (0,0,.12), (90,0,0), .008)
        for x, y, z, r, m in ((-.36,.12,-.62,.46,'leafdark'),(.38,.16,-.68,.50,'stem'),(.02,.26,-.80,.50,'laurel2')): M.ball(m, (x,y,z), r, (1.15,.45,.80), 28)
    elif w == 'cloud':   # a pillar of it, and somebody small beneath
        for k in range(46): t = g.random(); a = g.uniform(0,360); q = (.10+.34*max(0,1-t*2.4)**.7+.16*t*t)*g.uniform(.4,1); M.ball('cloud', (cos_(a)*q, sin_(a)*q*.7, -.10+.95*t), g.uniform(.13,.21), seg=16)
        M.lathe('cloth2', (0,.10,-.66), [(.12,0),(.10,.16),(.055,.30),(.02,.32)], 16); M.ball('skin', (0,.10,-.30), .055, seg=14)
    else: bpy.ops.wm.read_factory_settings(use_empty=True); M = Model(n); horeb(M)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
def bird(n):
    """A made bird with its wings up: lying flat they would be two lines."""
    bpy.ops.import_scene.gltf(filepath=IN + n + '.glb'); bpy.context.view_layer.update(); T = Matrix.Translation; R = lambda a, x: Matrix.Rotation(math.radians(a), 4, x); up, back, tip, bend = (46, 8, -10, 12) if n == 'dove' else (38, 4, -8, 8)
    for s, q in ((-1,'L'),(1,'R')):
        a, h = bpy.data.objects['arm'+q], bpy.data.objects['hand'+q]; A, H = a.matrix_world.copy(), h.matrix_world.copy(); W = A @ R(-s*up, 'Y') @ R(-s*back, 'Z'); a.matrix_world = W; h.matrix_world = W @ A.inverted() @ H @ R(-s*tip, 'Y') @ R(-s*bend, 'Z')
    l = bpy.data.objects['legs']; l.matrix_world = l.matrix_world @ R(-70, 'X')
def cord():
    """The head of a post, short and stout, with the cord running through its ring: the whole of it would be a stroke."""
    import tempfile; from kit import Model; from eden import limb, ring_
    M = Model('cord'); M.fine = .3; limb(M, 'marble', [Vector((0,0,z)) for z in (-.62,-.40,-.20,0,.12)], .115, .100, 14, .02, 3.)
    for s in (-1,1): K = [Vector((s*.27*math.sin(t*math.pi)**.8, 0, .08+.74*t)) for t in [k/14 for k in range(15)]]; M.tube('marble', K[:13], .058, 12, .036); M.ball('gild', K[12], .056)
    M.lathe('gild', (0,0,.03), [(.10,0),(.15,.03),(.16,.08),(.13,.13),(.09,.14)], 18); R = Vector((0,0,.55)); ring_(M, 'gild', R, (.25,1,0), .135, .034, 30, 12)
    M.tube('scarlet', [Vector((.125+.02,0,0))+Vector((-.145+.145*math.cos(a)*1.0, .145*math.sin(a), -.44+.030*a)) for a in [k*math.tau/16 for k in range(16*2+9)]], .050, 10)
    for s in (-1,1): M.tube('scarlet', [R+Vector((s*.86*u, -s*.10*u, (.36 if s > 0 else .02)*u-.16*4*u*(1-u)*.5-.02)) for u in [k/12 for k in range(13)]], .056, 12)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/cord.glb')
def feast():
    """A cup of wine and a loaf, as large as they go: read at 34 px."""
    import tempfile; from kit import Model; from farm import loaf
    M = Model('feast'); M.fine = .3; M.lathe('gild', (-.20,0,-.62), [(.02,0),(.27,0),(.26,.06),(.09,.13),(.075,.42),(.13,.50),(.30,.62),(.37,.84),(.38,1.08),(.32,1.08),(.30,.86),(.02,.80)], 40); M.lathe('scarlet', (-.20,0,-.62), [(.325,1.02),(.02,1.03)], 36)
    loaf(M, (.30,.34,-.62), .36, 12, long=1.15); d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/feast.glb')
def food(n):
    """What the house of bread bakes of manna, on its dish."""
    import tempfile; from kit import Model; import foods
    M = Model(n); M.fine = .3; foods.REG[{'manna_bread': 'bread', 'wafer': 'wafers', 'oilcake': 'cakes'}[n[5:]]](M); d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
sin_ = lambda a: math.sin(math.radians(a)); cos_ = lambda a: math.cos(math.radians(a))
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    if n == 'room': room()
    elif n == 'chariot': chariot()
    elif n == 'lampstand': lampstand()
    elif n == 'law': law()
    elif n == 'jacob': jacob()
    elif n == 'rod': rod()
    elif n == 'cord': cord(); s = bpy.context.scene
    elif n == 'feast': feast(); s = bpy.context.scene
    elif n == 'seller': seller()
    elif n == 'temple': temple()
    elif n == 'harbour': harbour()
    elif n.startswith('gear_'): gear(n); s = bpy.context.scene
    elif n.startswith('curse_'): curse(n); s = bpy.context.scene
    elif n == 'blessing': blessing(n); s = bpy.context.scene
    elif n.startswith('food_'): food(n); s = bpy.context.scene
    elif n.startswith('wonder_'): wonder(n); s = bpy.context.scene
    elif n in ('dove', 'eagle'): bird(n)
    else: bpy.ops.import_scene.gltf(filepath=IN + n + '.glb')
    import bmesh
    hair = .0009 if not n.startswith('beast_') else .00005
    for o in [o for o in s.objects if o.type == 'MESH']:   # two faces in one plane trace black: lift every loose piece by its own hair's breadth
        b = bmesh.new(); b.from_mesh(o.data); shine = [k for k, m in enumerate(o.data.materials) if m and m.name.startswith('gleam')]; bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index in shine], context='FACES'); left = set(b.verts); i = 0   # light round an eye is not a thing
        while left:
            todo = [left.pop()]; i += 1
            while todo:
                v = todo.pop(); v.co.z += (i % 9)*hair; v.co.y += (i % 9)*hair
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w in left: left.discard(w); todo.append(w)
        b.to_mesh(o.data); b.free()
    bpy.context.view_layer.update()
    for m in bpy.data.materials:   # vertex colours carry wear and shade for the game, not paint
        for k in [k for k in (m.node_tree.links if m.node_tree else []) if k.to_socket.name == 'Base Color']: b = k.to_socket; m.node_tree.links.remove(k); b.default_value = (*COL.get(m.name.split('.')[0], (.5, .45, .4)), 1)
    P = [o.matrix_world @ Vector(c) for o in s.objects if o.type == 'MESH' for c in o.bound_box]; lo = Vector(map(min, *P)); hi = Vector(map(max, *P)); lo.z = max(lo.z, -.9 if n.startswith(('gear_', 'curse_', 'blessing', 'wonder_', 'feast')) else -.15); c = (lo + hi)/2
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; d = Vector((.42, 1, .16) if n == 'thopter' else (1, .62, .34) if n in ('dove', 'eagle') else (.48, 1, .30) if n == 'law' else (.30, 1, .22) if n == 'lampstand' else (.22, 1, .20) if n.startswith(('curse_', 'blessing', 'wonder_', 'feast')) else (1, .90, .34) if n.startswith('beast_') else (.75, 1, .62)).normalized(); cam.location = c + d*90; cam.data.clip_end = 300; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = (hi - lo).length*(1.02 if max(hi - lo) < 5 else .86)   # an eye looks at you
    if n in ('old', 'thopter', 'lampstand', 'law', 'blessing', 'dove', 'eagle', 'cord', 'feast', 'jacob', 'pot', 'rod') or n.startswith(('curse_', 'beast_', 'wonder_')):   # long and thin: frame what is seen, not the box around it
        bpy.context.view_layer.update(); I = cam.matrix_world.inverted(); V = [I @ (o.matrix_world @ v.co) for o in s.objects if o.type == 'MESH' for v in o.data.vertices]; a, b = [min(v[k] for v in V) for k in (0, 1)], [max(v[k] for v in V) for k in (0, 1)]; cam.data.ortho_scale = max(b[0]-a[0], b[1]-a[1])*1.04; cam.location = cam.matrix_world @ Vector(((a[0]+b[0])/2, (a[1]+b[1])/2, 0)); s.view_settings.exposure = 1.3 if n == 'old' else 0.
    for a, e, col in ((-60, 2.6, (1, .95, .86)), (110, .8, (.55, .7, 1))):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); s.collection.objects.link(l); l.data.energy = e; l.data.color = col; l.rotation_euler = (math.radians(52), 0, math.radians(180 + a))
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.80, .84, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .75
    s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.use_denoising = True; s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 256; s.view_settings.view_transform = 'Standard'; s.render.filepath = OUT + n + '.png'; s.render.threads_mode = 'FIXED'; s.render.threads = 2; bpy.ops.render.render(write_still=True)
