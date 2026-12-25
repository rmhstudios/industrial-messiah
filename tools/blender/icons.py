"""Renders transparent menu icons from the models. Usage: python tools/blender/icons.py NAME..."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from kit import COL
from mathutils import Vector, Matrix
import re; lin = lambda h: tuple(((int(h[i:i+2], 16)/255 + .055)/1.055)**2.4 for i in (0, 2, 4))
H = os.path.dirname(os.path.abspath(__file__)); IN, OUT = H + '/../../assets/models/', H + '/../../assets/icons/'
COL.update({k: lin(c) for k, c in re.findall(r'(\w+) = \["\w+", Color\("(\w{6})', open(H + '/../../scripts/client/mats.gd').read())})   # the colours the game paints with
COL['film'] = lin('8fc7e8'); AS = dict(thopter='ophan')   # drawn under another model's name
def room():
    # a whole room, half its roof left off
    q = [('floor', x*2, y*2, 0) for x in range(3) for y in range(3)] + [('roof', x*2, 0, 0) for x in range(3)] + [('panel', x*2, -1, 0) for x in range(3)] + [('panel', -1, y*2, 90) for y in range(3)] + [(('panel','door','window')[x], x*2, 5, 0) for x in range(3)] + [(('window','panel','panel')[y], 5, y*2, 90) for y in range(3)]
    for m, x, y, a in q:
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=IN + m + '.glb')
        for o in [o for o in bpy.context.selected_objects if o.parent is None]: o.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(a), 4, 'Z') @ o.matrix_world
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    if n == 'room': room()
    else: bpy.ops.import_scene.gltf(filepath=IN + AS.get(n, n) + '.glb')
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
    P = [o.matrix_world @ Vector(c) for o in s.objects if o.type == 'MESH' for c in o.bound_box]; lo = Vector(map(min, *P)); hi = Vector(map(max, *P)); lo.z = max(lo.z, -.15); c = (lo + hi)/2
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; d = Vector((.75, 1, .62)).normalized(); cam.location = c + d*90; cam.data.clip_end = 300; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = (hi - lo).length*(1.02 if max(hi - lo) < 5 else .86)
    if n == 'old':   # long and thin: frame what is seen, not the box around it
        bpy.context.view_layer.update(); I = cam.matrix_world.inverted(); V = [I @ (o.matrix_world @ v.co) for o in s.objects if o.type == 'MESH' for v in o.data.vertices]; a, b = [min(v[k] for v in V) for k in (0, 1)], [max(v[k] for v in V) for k in (0, 1)]; cam.data.ortho_scale = max(b[0]-a[0], b[1]-a[1])*1.04; cam.location = cam.matrix_world @ Vector(((a[0]+b[0])/2, (a[1]+b[1])/2, 0)); s.view_settings.exposure = 1.3
    for a, e, col in ((-60, 2.6, (1, .95, .86)), (110, .8, (.55, .7, 1))):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); s.collection.objects.link(l); l.data.energy = e; l.data.color = col; l.rotation_euler = (math.radians(52), 0, math.radians(180 + a))
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.80, .84, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .75
    s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.use_denoising = True; s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 256; s.view_settings.view_transform = 'Standard'; s.render.filepath = OUT + n + '.png'; s.render.threads_mode = 'FIXED'; s.render.threads = 2; bpy.ops.render.render(write_still=True)
