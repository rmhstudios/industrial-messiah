"""Renders transparent menu icons from the models. Usage: python tools/blender/icons.py NAME..."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import COL
from mathutils import Vector
H = os.path.dirname(os.path.abspath(__file__)); IN, OUT = H + '/../../assets/models/', H + '/../../assets/icons/'
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; bpy.ops.import_scene.gltf(filepath=IN + n + '.glb'); bpy.context.view_layer.update()
    for m in bpy.data.materials:   # the vertex colours are baked shade for the game's shader, not paint
        b = m.node_tree.nodes.get('Principled BSDF') if m.node_tree else None; c = COL.get(m.name.split('.')[0])
        if b and c:
            for l in list(b.inputs['Base Color'].links): m.node_tree.links.remove(l)
            b.inputs['Base Color'].default_value = (*c, 1)
    P = [o.matrix_world @ Vector(c) for o in s.objects if o.type == 'MESH' for c in o.bound_box]; lo = Vector(map(min, *P)); hi = Vector(map(max, *P)); lo.z = max(lo.z, -.15); c = (lo + hi)/2
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; d = Vector((.75, 1, .62)).normalized(); cam.location = c + d*90; cam.data.clip_end = 300; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = (hi - lo).length*.86
    if n == 'thopter':   # long and thin: frame what is seen, not the box around it
        bpy.context.view_layer.update(); I = cam.matrix_world.inverted(); V = [I @ (o.matrix_world @ v.co) for o in s.objects if o.type == 'MESH' for v in o.data.vertices]; a, b = [min(v[k] for v in V) for k in (0, 1)], [max(v[k] for v in V) for k in (0, 1)]; cam.data.ortho_scale = max(b[0]-a[0], b[1]-a[1])*1.04; cam.location = cam.matrix_world @ Vector(((a[0]+b[0])/2, (a[1]+b[1])/2, 0)); s.view_settings.exposure = 1.3
    for a, e, col in ((-60, 5, (1, .84, .64)), (110, 1.3, (.55, .7, 1))):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); s.collection.objects.link(l); l.data.energy = e; l.data.color = col; l.rotation_euler = (math.radians(52), 0, math.radians(180 + a))
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .42, .34, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .5
    s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.use_denoising = True; s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 160; s.view_settings.view_transform = 'AgX'; s.render.filepath = OUT + n + '.png'; s.render.threads_mode = 'FIXED'; s.render.threads = 2; bpy.ops.render.render(write_still=True)
