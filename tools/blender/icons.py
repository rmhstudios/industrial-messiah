"""Renders transparent menu icons from the models. Usage: python tools/blender/icons.py NAME..."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from kit import COL
from mathutils import Vector, Matrix
import re; lin = lambda h: tuple(((int(h[i:i+2], 16)/255 + .055)/1.055)**2.4 for i in (0, 2, 4))
H = os.path.dirname(os.path.abspath(__file__)); IN, OUT = H + '/../../assets/models/', H + '/../../assets/icons/'
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \["\w+", Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())})   # the colours the game paints with
COL['eye'] = lin('ffc62e')   # the game paints the iris with a shader
def room():
    # a whole room, half its roof left off
    q = [('floor', x*2, y*2, 0) for x in range(3) for y in range(3)] + [('roof', x*2, 0, 0) for x in range(3)] + [('panel', x*2, -1, 0) for x in range(3)] + [('panel', -1, y*2, 90) for y in range(3)] + [(('panel','door','window')[x], x*2, 5, 0) for x in range(3)] + [(('window','panel','panel')[y], 5, y*2, 90) for y in range(3)]
    for m, x, y, a in q:
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
        for o in [o for o in bpy.context.selected_objects if o.parent is None]: o.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(a), 4, 'Z') @ o.matrix_world
def gear(n):
    """What people make at the workshop. Only its picture is needed, so the model is not kept."""
    import tempfile; from kit import Model; from detail import Quad
    M = Model(n); M.fine = .3; U = (0, 0, 0)
    def blade(m, L, w, tip):   # upright in the picture plane, tip to the upper left
        M.poly(m, [(-w,.0),(w,.0),(w*.9,L*.55),(tip,L),(-w*.95,L*.8)], .022, U, (90,0,0), .006); M.box('copper', (0,0,-.03), (w*5.2,.07,.06), bevel=.012); M.cyl('leather', (0,0,-.36), .036, .32, seg=12, bevel=.004); [M.lathe('copper', (0,0,-.34+k*.07), [(.036,0),(.041,.012),(.036,.024)], 14) for k in range(5)]; M.ball('copper', (0,0,-.39), .055, seg=14)
    if n == 'gear_blade2': blade('steel', 1.0, .055, .05); M.box('glow', (0,-.016,.40), (.012,.006,.66), bevel=0); M.box('glow', (0,.016,.40), (.012,.006,.66), bevel=0)
    elif n == 'gear_blade3': blade('white', 1.0, .075, -.10); [M.poly('white', [(0,0),(.09,.03),(0,.09)], .02, (.062-.004*k,0,.10+.11*k), (90,0,0), .004) for k in range(7)]; [M.box('dark', (-.01,s*.013,.42), (.03,.006,.6), bevel=0) for s in (-1,1)]
    elif n == 'gear_bag':
        M.lathe('leather', U, [(.02,0),(.30,.04),(.36,.20),(.35,.42),(.26,.62),(.10,.72),(.085,.78),(.02,.79)], 26, sc=(1,.55,1)) if 'sc' in Model.lathe.__code__.co_varnames else M.lathe('leather', U, [(.02,0),(.26,.04),(.31,.20),(.30,.42),(.22,.62),(.10,.72),(.085,.78),(.02,.79)], 26)
        M.lathe('copper', (0,0,.76), [(.09,0),(.10,.03),(.10,.12),(.06,.14),(.02,.14)], 18); [M.lathe('hull2', (0,0,z), [(r,0),(r+.02,.015),(r+.02,.055),(r,.07)], 26) for z, r in ((.17,.305),(.44,.29))]; M.tube('leather', [(-.10,0,.80),(-.34,0,.98),(-.05,0,1.22),(.30,0,1.02),(.10,0,.80)], .022, 8); M.lathe('glass', (0,.30,.30), [(.01,0),(.07,.0),(.08,.02),(.01,.05)], 16, rot=(-90,0,0))
    elif n == 'gear_shield':
        M.lathe('leather', U, [(.40,-.09),(.43,-.09),(.43,.09),(.40,.09),(.40,-.09)], 34, rot=(0,0,0)); M.lathe('hull', (0,.44,0), [(.02,.10),(.12,.09),(.19,.05),(.21,0),(.02,0)], 22, rot=(-90,0,0)); M.lathe('glowblue', (0,.50,0), [(.01,.07),(.07,.06),(.09,.03),(.01,.03)], 18, rot=(-90,0,0)); [M.lathe('copper', (.44*sin_(a),.44*cos_(a),0), [(.02,.05),(.06,.05),(.07,0),(.02,0)], 14, rot=(-90,0,-a)) for a in (-52,52,100,-100)]
    else:   # a pair of worm hooks
        for s, y in ((-1,0),(1,.12)): M.tube('hull2', [(s*.10,y,-.45),(s*.16,y,.45)], .028, 10); M.tube('steel', [(s*.16,y,.42),(s*.20,y,.70),(s*.36,y,.84),(s*.54,y,.76),(s*.60,y,.56)], .026, 9); M.poly('steel', [(-.05,0),(.05,0),(.01,-.20)], .03, (s*.60,y,.58), (90,0,0), .006); [M.lathe('leather', (s*.10+s*.06*k/6,y,-.40+k*.075), [(.03,0),(.042,.01),(.042,.055),(.03,.065)], 12) for k in range(5)]; M.ball('copper', (s*.10,y,-.47), .045, seg=12)
    d = tempfile.mkdtemp(); M.export(d); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=d + '/' + n + '.glb')
sin_ = lambda a: math.sin(math.radians(a)); cos_ = lambda a: math.cos(math.radians(a))
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    if n == 'room': room()
    elif n.startswith('gear_'): gear(n); s = bpy.context.scene
    else: bpy.ops.import_scene.gltf(filepath=IN + n + '.glb')
    import bmesh
    for o in [o for o in s.objects if o.type == 'MESH']:   # two faces in one plane trace black: lift every loose piece by its own hair's breadth
        b = bmesh.new(); b.from_mesh(o.data); left = set(b.verts); i = 0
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
