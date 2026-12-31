"""What swims in the rivers and lakes, and what one catches it with. Same use as eden.py: python tools/blender/fish.py [name ...]
A fish looks along x. shaders/fish.gdshader bends it by its place along x, so `fish` is one part, 0.7 m long, its middle at 0."""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import kit, bmesh
from kit import Model
from mathutils import Vector, Matrix
from eden import OUT, put, sheet, _boat
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau; REG = {}
def model(f): REG[f.__name__] = f; return f

BODY = [(.300,.012,.012,.010),(.275,.040,.034,.030),(.225,.075,.060,.046),(.150,.112,.088,.058),(.060,.128,.104,.060),(-.040,.112,.094,.052),(-.130,.078,.066,.036),(-.200,.044,.040,.020),(-.235,.036,.034,.012)]   # x, how high and how deep it is there, half as wide
def _fish(M, X=Matrix.Identity(4), back='sea', belly='pearl', fin='sea', eye='pupil', seg=14):
    """A tilapia out of the sea of Galilee: high, flat, with one long fin along its back."""
    for m, a0, a1 in ((back, -.12, pi+.12), (belly, pi+.12, tau-.12)):
        bm = bmesh.new(); n = seg//2; R = []
        for x, up, low, w in BODY:
            R.append([bm.verts.new(X @ Vector((x, w*cos(a), (up if sin(a) > 0 else low)*sin(a)))) for a in [a0+(a1-a0)*i/n for i in range(n+1)]])
        for p, q in zip(R, R[1:]): [bm.faces.new((p[i], p[i+1], q[i+1], q[i])) for i in range(n)]
        put(M, m, bm)
    P = lambda *q: X @ Vector(q); z = lambda x: next(a[1]+(b[1]-a[1])*(a[0]-x)/(a[0]-b[0]) for a, b in zip(BODY, BODY[1:]) if a[0] >= x >= b[0])
    sheet(M, fin, lambda u, v: P(.17-.35*u-.06*v*u, 0, z(.17-.35*u)-.012+v*(.016+.062*sin(pi*u**.8)*(1-.25*u))), 16, 2, .007)            # along the back
    sheet(M, fin, lambda u, v: P(-.10-.09*u-.05*v, 0, -.070+.028*u-v*.055*sin(pi*(.15+.75*u))), 5, 2, .008)                                             # below
    sheet(M, fin, lambda u, v: P(-.225-.135*u*(1-.30*(1-abs(2*v-1)**2)), 0, (2*v-1)*(.036+.088*u)), 5, 8, .008)                                         # tail
    for s in (-1, 1):
        sheet(M, fin, lambda u, v, s=s: P(.13-.11*u, s*(.052+.040*u), -.018-.045*u+(v-.5)*(.022+.050*u)), 4, 3, .006); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=.013)
        bmesh.ops.transform(bm, matrix=X @ Matrix.Translation((.232, s*.040, .022)) @ Matrix.Diagonal((1, .5, 1, 1)), verts=bm.verts); put(M, eye, bm)
@model
def fish(M): _fish(M)
@model
def draught(M):   # two of them, laid head to tail on the leaf, as they go down a stream
    _boat(M)
    for y, turn, up in ((-.13, 8, .02), (.14, 187, .03)):
        _fish(M, Matrix.Translation((0, y, .055+up)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Rotation(math.radians(78), 4, 'X') @ Matrix.Diagonal((1.15, 1.15, 1.15, 1)), 'white', 'white', 'dark', 'dark', 12)
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
