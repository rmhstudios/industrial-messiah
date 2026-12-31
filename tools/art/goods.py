"""Menu pictures of the three goods that raise: brass fittings, gold fittings, cunning work. Only the pictures are needed, so no model is kept.
They are lit and framed as every other menu picture, by tools/blender/icons.py. Usage: python tools/art/goods.py"""
import bpy, sys, os, math, tempfile
B = os.path.dirname(os.path.abspath(__file__)) + '/../blender'; sys.path.insert(0, B)
from kit import Model, COL
for m in ("bronze", "gilt", "gild", "halo", "rose", "dark"): COL.setdefault(m, (.5, .45, .4))   # icons.py paints them as the game does
ring = lambda r, turn, at=(0, 0, 0): [(at[0] + r*math.cos(k*math.tau/48), at[1] + r*math.sin(k*math.tau/48)*math.sin(turn), at[2] + r*math.sin(k*math.tau/48)*math.cos(turn)) for k in range(49)]
def cog(M, m, at, r, teeth, t, tilt=(90, 0, 0)):
    q = [(r*(1.0 if k % 4 < 2 else .80)*math.cos(k*math.tau/(teeth*4)), r*(1.0 if k % 4 < 2 else .80)*math.sin(k*math.tau/(teeth*4))) for k in range(teeth*4)]
    M.poly(m, q, t, at, tilt, .014)
def brass(M):   # an elbow of pipe with its two collars, and a nut beside it
    K = [(-.34 + .46*math.sin(a), 0, .34 - .46*math.cos(a)) for a in (k*math.pi/32 for k in range(17))]
    M.tube('gild', K, .13, 24)
    for at, rot in (((-.38, 0, -.12), (0, 90, 0)), ((.12, 0, .30), (0, 0, 0))):
        M.cyl('bronze', at, .22, .10, seg=32, rot=rot, bevel=.018); c = math.radians(rot[1])
        for k in range(6):
            a = k*math.tau/6; u, v = .165*math.cos(a), .165*math.sin(a); M.ball('gild', (at[0] + (-.005 if c else u), at[1] + v, at[2] + (u if c else .105)), .032, seg=10)
    M.cyl('gild', (.30, .16, -.20), .17, .13, seg=6, rot=(0, 24, 0), bevel=.022); M.cyl('dark', (.355, .16, -.076), .075, .012, seg=24, rot=(0, 24, 0), bevel=.003)
def goldwork(M):   # two wheels of gold that mesh, each with a flower at its hub
    cog(M, 'gilt', (-.13, -.02, -.08), .42, 12, .13); cog(M, 'gild', (.34, .02, .28), .25, 8, .10)
    for x, z, r, y in ((-.13, -.08, .11, .02), (.34, .28, .07, .06)):
        for k in range(6): a = k*math.tau/6; M.ball('halo', (x + r*math.cos(a), y + .12, z + r*math.sin(a)), r*.62, (1, .45, 1), 14)
        M.ball('rose', (x, y + .15, z), r*.55, (1, .6, 1), 16)
def cunning(M):   # rings within rings about a light
    M.ball('halo', (0, 0, 0), .17, seg=32)
    for k, (r, turn, m, w) in enumerate(((.48, .0, 'gilt', .036), (.38, 1.15, 'bronze', .030), (.29, -.80, 'gild', .026))):
        M.tube(m, ring(r, turn), w, 14)
    M.tube('gild', [(0, 0, -.62), (0, 0, -.49)], .03, 12); M.lathe('bronze', (0, 0, -.70), [(.20, 0), (.19, .03), (.07, .06), (.04, .10), (.002, .11)], 32)
    for a in (0, 90, 180, 270): x, z = .48*math.sin(math.radians(a)), .48*math.cos(math.radians(a)); M.ball('halo', (x, 0, z), .055, seg=14)
GOODS = dict(brass=(brass, .2), goldwork=(goldwork, .42), cunning=(cunning, .58))   # with each, how far it is lifted: icons.py cuts off what stands lower than the ground
d = tempfile.mkdtemp()
for n, (f, up) in GOODS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True); M = Model(n); M.fine = .3; add = M._add; M._add = lambda bm, m, at, *a, **k: add(bm, m, (at[0], at[1], at[2] + up), *a, **k); f(M); M.export(d)
src = open(B + '/icons.py').read(); was = "IN, OUT = H + '/../../assets/models/',"; assert was in src
sys.argv = ['icons.py', *GOODS]; exec(compile(src.replace(was, "IN, OUT = %r," % (d + '/')), B + '/icons.py', 'exec'), {'__file__': B + '/icons.py', '__name__': 'icons'})
