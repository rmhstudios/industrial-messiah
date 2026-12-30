"""The keeps of the captains, in pieces on tiles of 2 m: python3 tools/blender/keeps.py [name ...]
scripts/sim/keeps.gd says where each goes. Origin: the middle of its tile, on the ground, its face to +y. Every piece is one MultiMesh, and each
material on it one more draw: so walls are `ash`, all that carries and all that is walked on is `dusk`, and a new piece should do with those. Built to a giant's measure: nothing
here is as high as a man, it is half as high or three times. NAME_far is the same for the distance. The other three keeps are in keeps_agag.py, keeps_nimrod.py
and keeps_tubal.py, each with walls, floors and roofs of its own, and are built from here, too."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import camps
from camps import *
from eden import lick, spline, side, ring_
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models/keeps'); REG = {}; H = 6.12   # how high the walls are, with their coping
def piece(far=False):
    def reg(f): REG[f.__name__] = (f, False); far and REG.__setitem__(f.__name__+'_far', (f, True)); return f
    return reg
class Stone:
    """Blocks of one material in one body. Each is a face with its edges knocked off, and no back: nobody sees it."""
    def __init__(s, M, m, seed=1): s.M, s.m, s.bm, s.r = M, m, bmesh.new(), random.Random(seed)
    def face(s, x0, x1, z0, z1, y, cham=.05, deep=.16, lump=.022, l=1., r=1.):
        """A block that looks to +y. l, r: 0 where the stone runs on into the next tile, so no joint shows there."""
        nx = 1 if lump < .01 else max(2, round((x1-x0)/.6)); v = s.bm.verts.new; cx = lambda k: x0+cham*l+(x1-cham*r-x0-cham*l)*k/nx; zs = (z0+cham, (z0+z1)/2, z1-cham); o = s.r.uniform(0, 90)
        g = [[v((cx(k), y+(lump*(noise.noise(V(cx(k)*1.9+o, z*1.9, 7))*2) if 0 < k < nx or j == 1 and (l if k == 0 else r) else 0), z)) for k in range(nx+1)] for j, z in enumerate(zs)]
        for a, b in zip(g, g[1:]): [s.bm.faces.new((a[k+1], a[k], b[k], b[k+1])) for k in range(nx)]
        lo, hi = [v((mix(x0,x1,k/nx), y-deep, z0)) for k in range(nx+1)], [v((mix(x0,x1,k/nx), y-deep, z1)) for k in range(nx+1)]
        for k in range(nx): s.bm.faces.new((lo[k+1], lo[k], g[0][k], g[0][k+1])); s.bm.faces.new((g[2][k+1], g[2][k], hi[k], hi[k+1]))
        if l: m = v((x0, y-deep, (z0+z1)/2)); s.bm.faces.new((g[0][0], lo[0], m, g[1][0])); s.bm.faces.new((g[1][0], m, hi[0], g[2][0]))
        if r: m = v((x1, y-deep, (z0+z1)/2)); s.bm.faces.new((lo[nx], g[0][nx], g[1][nx], m)); s.bm.faces.new((m, g[1][nx], g[2][nx], hi[nx]))
        return s
    def box(s, c, a, b, h, top=None, turn=0., cham=.05, under=False, lump=0.):
        """A block that stands at c, half sizes a and b, seen from all sides. top: half sizes above. under: it is seen from below, too."""
        A, B = top or (a, b); Q = Matrix.Translation(c) @ Matrix.Rotation(turn, 4, 'Z'); R = []; o = s.r.uniform(0, 90); w = lambda p: p+V(*[lump*2*noise.noise(p*1.1+V(o, i*7, 3)) for i in range(3)])
        for z, x, y, k in (([(cham, a, b, 1)] if under else [])+[(cham if under else 0, a, b, 0)][0 if not under else 1:]+[(h-cham, A, B, 0), (h, A-cham, B-cham, 0)]) if not under else ((0, a-cham, b-cham, 0), (cham, a, b, 0), (h-cham, A, B, 0), (h, A-cham, B-cham, 0)): R.append([s.bm.verts.new(w(Q @ V(x*i, y*j, z))) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))])
        for p, q in zip(R, R[1:]): [s.bm.faces.new((p[i], p[(i+1)%4], q[(i+1)%4], q[i])) for i in range(4)]
        s.bm.faces.new(R[-1]); under and s.bm.faces.new(R[0][::-1]); return s
    def flags(s, Q, z0=None, w=.07, d=.026, under=False):
        """Paving: stones (x0, x1, y0, y1, z) edge to edge, with shallow grooves between them. Nothing in them is steep: chamfers of 45 degrees and open joints
        turn from everywhere far off into a dot of ink here and there, and a whole floor of those is a rash.
        Stones of one piece lie equally high: how light one looks comes from how deep its grooves are, and one that is darker than the others is a dot again. z0: how far down its sides go."""
        v = s.bm.verts.new; low = min(q[4] for q in Q)-d   # all grooves are equally deep, or one sees the grass between two pieces
        for x0, x1, y0, y1, z in Q:
            a, b = [(x0,y0),(x1,y0),(x1,y1),(x0,y1)], [(x0+w,y0+w),(x1-w,y0+w),(x1-w,y1-w),(x0+w,y1-w)]; R = ([[v((x,y,z0)) for x, y in a]] if z0 is not None else [])+[[v((x,y,low)) for x, y in a], [v((x,y,z)) for x, y in b]]
            for p, q in zip(R, R[1:]): [s.bm.faces.new((p[i], p[(i+1)%4], q[(i+1)%4], q[i])) for i in range(4)]
            s.bm.faces.new(R[-1]); under and z0 is not None and s.bm.faces.new(R[0][::-1])
        return s
    def done(s, smooth=True): put(s.M, s.m, s.bm, smooth)
def ceiling(S, z, e=.06, d=.04):
    """The underside of a slab, its edges knocked off."""
    v = S.bm.verts.new; A = [v((x, y, z+d)) for x, y in ((-1,-1),(-1,1),(1,1),(1,-1))]; B = [v((x*(1-e), y*(1-e), z)) for x, y in ((-1,-1),(-1,1),(1,1),(1,-1))]; [S.bm.faces.new((A[i], A[(i+1)%4], B[(i+1)%4], B[i])) for i in range(4)]; S.bm.faces.new(B)
def plane(M, m, quads, smooth=False): bm = bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in q]) for q in quads]; put(M, m, bm, smooth)
def B(M, m, at, size, taper=(1,1), rot=(0,0,0), bevel=.04, shift=(0,0)):
    """As M.box, but plain: that one clads whatever is large and of iron in riveted sheets, and a keep has hundreds of them."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: t = v.co.z > 0; v.co = V(v.co.x*size[0]*(taper[0] if t else 1)+(shift[0] if t else 0), v.co.y*size[1]*(taper[1] if t else 1)+(shift[1] if t else 0), (v.co.z+.5)*size[2])
    return M._add(bm, m, at, rot, bevel, 1)
FOLD = {}   # {piece: {material: the one it is made of instead}}. Every material on a piece is one draw more, so what is only a detail takes that of the thing it is on
def fold(M, to):
    for p in M.parts.values():
        old = [to.get(m, m) for m in p['mats']]; new = list(dict.fromkeys(old)); p['mats'] = new
        for f in p['bm'].faces: f.material_index = new.index(old[f.material_index])
COURSE = ((-.4,.92,.96),(.92,2.22,.86),(2.22,3.42,.82),(3.42,4.62,.78),(4.62,5.78,.74))   # from, to, how far out. The same in every piece, so that a stone can run on into the next
def courses(M, cuts, seed, skip=(), top=5.78):
    """The face of a wall. cuts: for every course where its joints are, and None at an end where the stone runs on."""
    S = Stone(M, 'ash', seed); C = []; y = .60
    for i, ((z0, z1, out), row) in enumerate(zip(COURSE, cuts)):
        if z0 >= top: continue
        K = [-1.]+[k for k in row if k is not None and abs(k) < 1]+[1.]; l, r = row[0] is not None, row[-1] is not None
        for j in range(len(K)-1):
            if (i, j) in skip: C.append((K[j], K[j+1], z0, z1)); continue
            S.face(K[j], K[j+1], z0, min(z1, top), out+S.r.uniform(-.02,.02)*(0 < j < len(K)-2), .06 if i else .09, l=1. if j else float(l), r=1. if j < len(K)-2 else float(r))
    S.done(); return C
def core(M, y=.70, z=5.8, m='ash'): plane(M, m, [[V(1,y,-.4),V(-1,y,-.4),V(-1,y-.06,z),V(1,y-.06,z)]])

@piece(True)
def wall_a(M):
    """The plain one, and the most frequent."""
    M.fine = 9; M.floor = .5
    if FAR(): return shell(M)
    core(M); courses(M, ((-1,.25,1),(None,-.45,None),(-1,.15,1),(None,.5,None),(-1,-.3,1)), 1)
@piece()
def wall_b(M):
    """A rib of the wall: it carries a beam."""
    M.fine = 9; M.floor = .5; core(M); courses(M, ((-1,1),(None,.2,None),(-1,1),(None,-.2,None),(-1,1)), 2); S = Stone(M, 'ash', 5); S.box((0,.95,-.4), .52, .42, 1.25, (.46,.34), cham=.07); S.box((0,.90,.85), .40, .34, 3.05, (.33,.24), cham=.07, lump=.02); S.box((0,.90,3.9), .50, .36, .42, (.56,.46), cham=.05, under=True); S.done()
@piece()
def wall_c(M):
    """Stones are missing, and a crack runs through."""
    M.fine = 9; M.floor = .5; core(M); C = courses(M, ((-1,-.35,1),(None,.35,None),(-1,-.2,.45,1),(None,-.5,.3,None),(-1,.1,1)), 3, ((2,1),(3,1))); S = Stone(M, 'ash', 9); S.box((.15,1.12,0), .20, .16, .26, (.15,.12), .5, .05, lump=.05); S.box((-.45,1.20,0), .12, .11, .16, (.09,.09), 1.1, .03, lump=.03); S.face(-.17, .12, 2.24, 2.62, .78, .04); S.done()
    line(M, 'ash', lambda a, b: (V(-a, .885 if b < 2.22 else .845, b), V(0,1,0)), [(-.55,2.2,.03),(-.42,1.9,.045),(-.52,1.6,.04),(-.34,1.25,.03),(-.42,1.0,.004)], .012)
@piece()
def wall_d(M):
    """Their sign cut into it, five times over, at the height of an eye."""
    M.fine = 9; M.floor = .5; core(M); courses(M, ((-1,.5,1),(None,None),(None,None),(-1,.3,1),(None,-.4,None)), 4)
    for i in range(3): x = -.64+.64*i; line(M, 'dusk', lambda a, b, x=x: (V(-(a+x), .895, b), V(0,1,0)), [(-.17,1.95,.02),(-.10,1.40,.06),(.03,1.26,.07),(.15,1.36,.06),(.18,1.58,.04),(.08,1.72,.004)], .035)
    for y in (1.02,2.10): line(M, 'dusk', lambda a, b: (V(-a, .895, b), V(0,1,0)), [(-1,y,.028),(0,y,.028),(1,y,.028)], .02)
@piece(True)
def wall_torn(M):
    """Its head has come down, but nobody climbs it. Without a coping, and filled up to the middle of the tile."""
    M.fine = 9; M.floor = .5; E = [(-1,4.9),(-.62,4.72),(-.35,4.05),(.05,4.25),(.38,3.62),(.72,4.30),(1,4.75)] if not FAR() else [(-1,4.9),(0,3.9),(1,4.75)]
    plane(M, 'ash', [[V(b,.72,-.4),V(a,.72,-.4),V(a,.72,h),V(b,.72,k)] for (a,h),(b,k) in zip(E,E[1:])]+[[V(b,.72,k),V(a,.72,h),V(a,-.02,h+.25),V(b,-.02,k+.25)] for (a,h),(b,k) in zip(E,E[1:])])
    if FAR(): return plane(M, 'ash', [[V(1,.96,-.4),V(-1,.96,-.4),V(-1,.80,3.4),V(1,.80,3.4)]])
    courses(M, ((-1,-.1,1),(None,.35,None),(-1,-.35,.4,1)), 6); S = Stone(M, 'ash', 6); S.face(-1,-.42,3.42,4.62,.78); S.face(.62,1,3.42,4.3,.78); S.box((-.8,.42,4.62), .24, .34, .42, (.18,.26), .15, .05, lump=.06); S.box((.2,.45,3.75), .26, .30, .40, (.2,.22), .4, .05, lump=.06)
    for x, y, r, t in ((-.35,1.30,.34,.4),(.35,1.22,.25,1.2),(.05,1.62,.20,.8),(-.75,1.45,.17,.1)): S.box((x,y,-.05), r, r*.75, r*1.1, (r*.8,r*.6), t, .05, lump=.07)
    S.done()
def FAR(): return camps.FAR
def shell(M):
    """A wall from the field: what stands out below, and the face above it."""
    plane(M, 'ash', [[V(1,.96,-.4),V(-1,.96,-.4),V(-1,.94,.92),V(1,.94,.92)],[V(1,.94,.92),V(-1,.94,.92),V(-1,.86,.96),V(1,.86,.96)],[V(1,.86,.96),V(-1,.86,.96),V(-1,.74,5.8),V(1,.74,5.8)]])
@piece(True)
def cap(M):
    """The coping on every tile of wall."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'ash', 3)
    if FAR(): S.box((0,0,5.72), 1.0, 1.0, .40, cham=.04, under=False)
    else: S.flags(((-1,.36,-1,1,6.12),(.36,1,-1,1,6.10)), 5.70, .07, .035, True)
    S.done()
@piece()
def post(M):
    """Where two walls meet, inside and outside. Its middle is the middle of the corner."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'dusk', 8); z = -.4
    for i, (h, r) in enumerate(((1.5,.40),(1.25,.34),(1.1,.36),(1.25,.33),(1.12,.36))): S.box((0,0,z), r, r, h, (r-.015,r-.015), cham=.055, lump=.012); z += h
    S.done()
@piece(True)
def horn(M):
    """What makes the outline: a tusk of stone that leans on the wall from outside and bends over it. It stands alone, too, as a pillar under the sky."""
    M.fine = 9; M.floor = .5; K = [(-.5,1.42,.62,.60),(.6,1.36,.58,.52),(2.2,1.22,.52,.46),(4.0,1.06,.47,.42),(5.8,.90,.42,.38),(7.2,.62,.34,.32),(8.3,.12,.24,.24),(9.0,-.50,.12,.13),(9.25,-.95,.02,.02)]; K = K if not FAR() else [K[i] for i in (0,3,5,7,8)]; P = [V(0,y,z) for z,y,w,d in K]; S = []
    for i, (z,y,w,d) in enumerate(K): t = (P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); S.append((P[i], V(w,0,0), t.cross(V(1,0,0))*-d))
    hew(M, 'dusk', S, 3, .07*(not FAR()), .20)
    if FAR(): return
    for z, y, w, d in ((3.05,1.145,.53,.47),(3.32,1.12,.52,.465)): hew(M, 'house', [(V(0,y,z-.12),V(w+.01,0,0),V(0,d+.01,0)),(V(0,y,z),V(w+.07,0,.02),V(0,d+.06,0)),(V(0,y,z+.12),V(w+.0,0,0),V(0,d+.0,0))], 1, .02, .24)
    f = lambda u, v: V(-.12+(u-.5)*.34*(1+.3*v)+.04*sin(v*6), 1.62+.04*sin(u*5+v*5)*v+.16*v, 3.05-v*(1.25-.2*abs(sin(u*7)))); drape(M, f, [i/3 for i in range(4)], [j/5 for j in range(6)], 'house', 'house', (0,1,0), .02)
@piece(True)
def door(M):
    """A doorway two tiles wide and one deep, for somebody of nine cubits. Its middle is between its two tiles. The way through: 3.7 m at the foot, 3.4 at the head, 4.7 high."""
    M.fine = 9; M.floor = .5
    if FAR(): S = Stone(M, 'dusk', 1); [S.box((s*2.12,0,-.4), .30, 1.12, 5.2, (.42,1.06)) for s in (-1,1)]; S.box((0,0,4.7), 2.5, 1.1, 1.5, cham=.06, under=True); S.done(); return
    S = Stone(M, 'dusk', 2)
    for s in (-1, 1):
        z = -.4
        for i, (h, a) in enumerate(((1.7,.36),(1.45,.34),(1.05,.40),(.98,.48))): S.box((s*(2.16-.0*i),0,z), a, 1.16-.02*i, h, (a+.02,1.14-.02*i), cham=.07, lump=.025); z += h
    S.box((0,0,4.70), 2.62, 1.20, .92, (2.55,1.14), cham=.10, under=True, lump=.035); S.done()
    S = Stone(M, 'ash', 4); S.box((0,0,5.62), 2.05, 1.08, .66, (1.55,1.02), cham=.09, lump=.03); [S.box((s*2.34,0,5.62), .30, 1.06, .50, (.24,1.0), cham=.07) for s in (-1,1)]; [S.box((s*2.12,y*1.12,-.4), .46, .26, .85, (.40,.20), cham=.06) for s in (-1,1) for y in (-1,1)]; S.done()
    for y in (-1, 1): shut(M, 'ash', lambda a, b, y=y: (V(-a*y, y*(1.195-.06*(b)/.9), 5.32+b), V(0,y,.06)), .74, .06, .05, 8, 5)
    # a step worn hollow in the middle
    S = Stone(M, 'ash', 6); S.box((0,0,-.1), 1.86, 1.02, .17, cham=.05); S.done()
@piece(True)
def roof(M):
    """One slab of the ceiling, 5.25 to 6.12. Farther from the walls it lies .7 higher each time, so its edge is seen from both sides."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'dusk', 5)
    if FAR(): S.box((0,0,5.25), 1.0, 1.0, .87, cham=.03)
    else: S.flags(((-1,.08,-1,1,6.10),(.08,1,-1,.1,6.10),(.08,1,.1,1,6.10)), 5.29, d=.036); ceiling(S, 5.25)
    S.done()
@piece()
def roof_gap(M):
    """Here it has fallen in, and the day comes down."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'dusk', 7)
    for i in range(9): a = i/9*tau; r = (.86,.94,.80,.92,.88,.78,.95,.84,.90)[i]; x, y = cos(a), sin(a); k = max(abs(x), abs(y)); S.box((x/k*(1.0-.17), y/k*(1.0-.17), 5.25), .20+.06*(i % 3), .19+.05*((i+1) % 3), .72+.12*(i % 2), cham=.05, turn=a*.3, under=True, lump=.06)
    S.done()
@piece()
def beam_(M):
    """A cedar on its way across the ceiling, 2 m of it."""
    M.fine = 9; M.floor = .6; bm = bmesh.new(); R = [[bm.verts.new((x, y, z)) for y, z in ((-.24,5.28),(-.27,4.92),(-.19,4.80),(.19,4.80),(.27,4.92),(.24,5.28))] for x in (-1,-.3,.4,1)]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[k+1], b[k+1], b[k])) for k in range(5)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); [bm.faces.ensure_lookup_table(), bm.faces[2].normal.z > 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:])]; put(M, 'leather', bm); [M.box('leather', (x,0,4.77), (.16,.60,.50), bevel=0) for x in (.62,)]
@piece(True)
def pillar(M):
    """Under a roof, 5.25 high. Where the ceiling is higher it is stretched."""
    M.fine = 9; M.floor = .5
    if FAR(): return M.cyl('dusk', (0,0,-.4), .62, 5.65, seg=6, bevel=0)
    S = Stone(M, 'dusk', 4); S.box((0,0,-.4), .88, .88, .85, (.80,.80), cham=.08, lump=.02); S.box((0,0,4.72), .70, .70, .58, (.98,.98), cham=.07, under=True); S.done(); N = 10; L = []
    for i, (z, r) in enumerate(((.42,.70),(1.55,.62),(1.62,.58),(2.75,.585),(2.82,.55),(3.85,.55),(3.92,.525),(4.75,.55))): L.append((r, z))
    M.lathe('dusk', (0,0,0), L, N, wild=.035, grain=1.4); ring_(M, 'dusk', (0,0,2.05), (0,0,1), .60, .06, 10, 5); ring_(M, 'dusk', (0,0,2.40), (0,0,1), .59, .06, 10, 5)
FLOOR = 'dusk'
@piece()
def floor_a(M):
    """Three great flags. Their top lies .06 over the ground."""
    M.fine = 9; M.floor = .75; S = Stone(M, FLOOR, 2); S.flags(((-1,.2,-.28,1,.06),(-1,.2,-1,-.28,.06),(.2,1,-1,1,.06)), d=.036); S.done()
@piece()
def floor_b(M):
    """Broken ones, with grass between them: Eden takes it back."""
    M.fine = 9; M.floor = .75; S = Stone(M, FLOOR, 3); S.box((-.46,-.50,-.12), .52, .48, .18, cham=.035, turn=.03); S.box((.52,-.42,-.13), .44, .55, .17, cham=.035, turn=-.05); S.box((-.30,.55,-.12), .66, .40, .165, cham=.035, turn=.04); S.box((.72,.62,-.14), .25, .34, .17, cham=.035, turn=.2); S.done()
    bm = bmesh.new(); g = random.Random(4)
    for x, y, n in ((.45,.32,7),(-.98+.10,.05,4),(.38,.88,5),(.05,-.05,3)):
        for i in range(n): a = g.uniform(0,tau); r = g.uniform(0,.13); h = g.uniform(.12,.30); p = V(x+cos(a)*r, y+sin(a)*r, 0); d = V(cos(a),sin(a),0)*h*.5; w = V(-sin(a),cos(a),0)*.028; bm.faces.new([bm.verts.new(q) for q in (p-w, p+w, p+d+V(0,0,h))]); bm.faces.new([bm.verts.new(q) for q in (p+w, p-w, p+d+V(0,0,h))])
    put(M, 'stem', bm, False)
@piece()
def slime(M):
    """Slime pits (Genesis 14:10), one tile of them: pitch that swells slowly, folds of it that shine, and bubbles. Its edges fit on every side, however it is turned."""
    M.fine = 9; M.floor = .9; plane(M, 'pit', [[V(-1,-1,.02),V(1,-1,.02),V(1,1,.02),V(-1,1,.02)]]); g = random.Random(6); bm = bmesh.new()
    for x, y, a, b, t in ((-.35,-.40,.52,.20,.5),(.38,.10,.46,.17,-.4),(-.25,.55,.50,.18,.2),(.55,-.66,.34,.14,.9)):   # folds: long low cushions with a bent back
        n = 9; c = [V(x+cos(t)*a*u-sin(t)*.16*sin(u*3), y+sin(t)*a*u+cos(t)*.16*sin(u*3), 0) for u in [-1+2*i/n for i in range(n+1)]]; R = []
        for i, p in enumerate(c): d = (c[min(i+1,n)]-c[max(i-1,0)]).normalized(); w = V(-d.y,d.x,0)*b*math.sqrt(max(1-(2*i/n-1)**2,.004)); R.append([bm.verts.new(p+w*k+V(0,0,z)) for k, z in ((1,.012),(.5,.050*w.length/b+.012),(-.5,.050*w.length/b+.012),(-1,.012))])
        for u, v in zip(R, R[1:]): [bm.faces.new((u[k+1], u[k], v[k], v[k+1])) for k in range(3)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); [f.normal_flip() for f in bm.faces if f.normal.z < 0]; put(M, 'gut', bm)
    for x, y, r in ((-.62,.18,.17),(-.44,.27,.08),(.62,.52,.13),(.10,-.70,.09)): M.ball('gut', (x,y,.0), r, (1,1,.62), 10, cut=0)
@piece()
def brink(M):
    """The edge of a pit, on the side of the slime tile that looks to +y: stones that are sinking in, and dark behind them."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'dusk', 5); x = -1.02
    for i, w in enumerate((.46,.34,.52,.30,.44)): S.box((x+w/2, .90-.05*(i % 2), -.12), w/2-.012, .20+.04*((i*2) % 3), .30+.05*((i*3) % 4), (w/2-.05,.15), cham=.04, turn=.08*((i % 3)-1), lump=.03); x += w-.005
    S.done(); plane(M, 'dusk', [[V(-1,.95,.075),V(-1,.42,.034),V(1,.42,.034),V(1,.95,.075)]])

# ---------------------------------------------------------------- what stands and hangs in it
@piece()
def leaf(M):
    """The inner gate: one leaf of iron and cedar in the doorway. It sinks into the ground, 4.65 m, and rises again: above the lintel it would be seen. The bars are pieces of their own."""
    M.fine = 9; M.floor = .5
    for i in range(7): x = -1.56+.52*i; M.box('leather', (x,0,.10), (.44,.20,4.55-.0*i), taper=(1,1), bevel=.03); M.lathe('dark', (x,0,-.12), [(.001,0),(.13,.26),(.14,.34)], 5)
    for z in (.55,2.35,4.2): M.box('dark', (0,0,z), (3.62,.34,.26), bevel=.05); [M.ball('dark', (-1.56+.52*i,sy*.18,z+.13), .075, (1,.6,1), 6) for i in range(7) for sy in (-1,1)]
    for s in (-1, 1): M.box('dark', (s*1.72,0,.05), (.20,.32,4.6), bevel=.03)
@piece()
def bar(M):
    """One of the two bars before it, on the side of the forecourt: 1.55 and 3.25 high. While its keeper lives the eye on it glows."""
    M.fine = 9; M.floor = .5; hew(M, 'dark', [(V(x,.62,0),V(0,0,h),V(0,d,0)) for x, h, d in ((-2.30,.20,.16),(-2.1,.30,.22),(-.7,.27,.20),(0,.40,.26),(.7,.27,.20),(2.1,.30,.22),(2.30,.20,.16))], 2, .02, .08); shut(M, 'stained', lambda a, b: (V(-a,.885,.13+b), V(0,1,0)), .40, .045, .035, 8, 5)
@piece()
def grate(M):
    """One of two leaves of bars before the angel's cell. Its hinge is the origin, it reaches to -x, and turned half round it is the other one. One sees through it: that is what it is for."""
    M.fine = 9; M.floor = .6; W = 1.74
    for x in (-.02,-W+.06): M.box('dark', (x,0,.10), (.13,.17,4.52), bevel=.03)
    for z in (.30,1.75,3.2,4.48): M.box('dark', (-W/2,0,z), (W,.13,.14), bevel=.02)
    for i in range(1,5): x = -W*i/5; M.cyl('dark', (x,0,.10), .036, 4.45, seg=5, bevel=0); M.ball('dark', (x,0,1.82), .085, (1,1,1), 6)
    for z in (.7,3.8): M.cyl('dark', (-.02,.0,z-.18), .13, .36, seg=8, bevel=0)
def links(M, path, r=.115, w=.034):
    """A chain along a line, every other link on its side."""
    P = spline(path, 12); L = [0]; [L.append(L[-1]+(b-a).length) for a, b in zip(P, P[1:])]; n = max(2, round(L[-1]/(r*1.55)))
    for i in range(n):
        s = L[-1]*(i+.5)/n; k = max(j for j in range(len(P)-1) if L[j] <= s); d = (P[k+1]-P[k]).normalized(); x = side(d); x = x if i % 2 else d.cross(x); ring_(M, 'dark', P[k].lerp(P[k+1], (s-L[k])/max(L[k+1]-L[k],1e-6)), x, r, w, 7, 4)
WRIST, STAKE = V(.74,.30,1.62), V(1.62,-.15,2.95)   # where the cuffs hang, and the rings that hold them. The angel stands between
def bonds_(M, whole):
    M.fine = 9; M.floor = .55; S = Stone(M, 'dusk', 4)
    for s in (-1, 1): S.box((s*1.66,-.55,-.1), .30, .34, 3.7 if whole or s < 0 else 2.75, (.20,.25), cham=.07, lump=.03)
    S.box((0,-.1,-.1), 1.12, .88, .20, cham=.05, lump=.02); S.done()
    for s in (-1, 1):
        R = V(s*STAKE.x, STAKE.y+.02, STAKE.z)
        if whole or s < 0: ring_(M, 'dark', R-V(0,0,.30), (0,1,0), .34, .070, 14, 6); M.box('dark', R+V(0,-.14,-.10), (.30,.34,.26), bevel=.04)
        else: ring_(M, 'dark', (s*1.05,.75,.17), (.25,.1,1), .34, .070, 14, 6)
        if whole:
            W = V(s*WRIST.x, WRIST.y, WRIST.z); links(M, [R-V(0,0,.64),R.lerp(W,.35)-V(0,-.04,.92),R.lerp(W,.75)-V(0,0,.62),W+V(s*.13,0,0)]); ring_(M, 'dark', W, (s,0,-.35), .115, .045, 12, 6)
            links(M, [V(s*.95,-.10,.10),V(s*.70,.35,.14),V(s*.38,.12,.14)], .095, .030); ring_(M, 'dark', V(s*.26,.02,.17), (0,.1,1), .15, .040, 12, 6)
        else:
            if s < 0: links(M, [R-V(0,0,.64),R-V(.0,-.05,1.4),R-V(-.08,-.10,2.15)])
            links(M, [V(s*1.45,.30,.09),V(s*1.0,.95,.14),V(s*.45,.70,.14),V(s*.30,1.15,.14)])
            C = V(s*.18,1.32,.13); [M.tube('dark', [C+V(cos(a)*.14+o,sin(a)*.14+o*.4,0) for a in [e*pi+q/6*pi for q in range(7)]], .042, 6) for e, o in ((0,.05*s),(1,-.12*s))]
@piece()
def bonds(M):
    """What holds the angel. It stands at the origin on a low stone, its feet .10 above the floor, and looks to +y: its wrists belong at (+-.74, .30, 1.62). Free over it 5.2 m, between the posts 2.9, before it all."""
    bonds_(M, True)
@piece()
def bonds_broken(M):
    """The same when somebody has come."""
    bonds_(M, False)
@piece()
def casket(M):
    """A chest that takes two to carry. Its lid is a part of its own and turns about its back edge, 105 degrees when it stands open."""
    M.fine = 9; M.floor = .5; M.box('leather', (0,0,.08), (1.70,.94,.62), taper=(1.05,1.06), bevel=.03); [M.box('leather', (x,0,.04), (.16,1.02,.68), taper=(1.03,1.04), bevel=.02) for x in (-.66,.66)]; [M.box('leather', (sx*.70,sy*.34,-.1), (.26,.24,.22), bevel=.03) for sx in (-1,1) for sy in (-1,1)]
    M.lathe('gild', (0,.52,.44), [(.16,0),(.17,.03),(.13,.06),(.001,.07)], 9, rot=(-90,0,0)); M.box('gild', (0,0,.60), (1.62,.86,.06), bevel=0); g = random.Random(2)
    for i in range(9): M.lathe('gild', (g.uniform(-.62,.62), g.uniform(-.28,.28), .655), [(.001,.0),(.09,.0),(.09,.03),(.001,.03)], 7, rot=(g.uniform(-25,25),g.uniform(-25,25),0))
    M.part('lid', (0,-.49,.72)); bm = bmesh.new(); A = [(-.52,.70),(-.46,.95),(-.24,1.11),(0,1.16),(.24,1.11),(.46,.95),(.52,.70)]
    for x0, x1, k, m in ((-.90,.90,1.,'leather'),(-.75,-.57,1.05,'leather'),(.57,.75,1.05,'leather')): bm = bmesh.new(); L = [[bm.verts.new((x, y*k, .70+(z-.70)*k)) for y, z in A] for x in (x0, x1)]; [bm.faces.new((L[0][i], L[1][i], L[1][i+1], L[0][i+1])) for i in range(6)]; [bm.faces.new(r) for r in L]; bm.faces.new((L[0][0], L[0][-1], L[1][-1], L[1][0])); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
@piece()
def wallfire(M):
    """An iron basket on the wall behind it, for a tile that is walked on. The fire: .62 m before the face of the wall, 2.95 high."""
    M.fine = 9; M.floor = .5; y = -.02; C = V(0,y+.10,2.42)   # the face of the wall is at y -1.0 from the middle of the tile
    M.box('dark', (0,-1.08,1.95), (.34,.14,1.15), taper=(.8,1), bevel=.03); M.tube('dark', [V(0,-1.05,2.15),V(0,-.85,1.98),V(0,-.58,2.02),V(0,-.40,2.30)], .055, 6); C = V(0,-.38,2.35)
    M.lathe('dark', C, [(.02,-.10),(.16,-.06),(.30,.14),(.36,.34),(.40,.36),(.40,.42),(.34,.42),(.26,.20),(.02,.18)], 10); [M.tube('dark', [C+V(cos(a)*.37,sin(a)*.37,.38),C+V(cos(a)*.44,sin(a)*.44,.62),C+V(cos(a)*.34,sin(a)*.34,.86)], .035, 4, .008) for a in [i/5*tau+.3 for i in range(5)]]
    [cobble(M, 'dark', C+V(cos(i*2.4)*.18*(i > 0),sin(i*2.4)*.18*(i > 0),.36+.10*(i == 0)), .14, i, (1,1,.8), 1) for i in range(5)]
@piece()
def hearth(M):
    """What burns in the courts and before the gate: a bowl on three tusks, higher than a man. The fire: 2.35 high."""
    M.fine = 9; M.floor = .45
    for i in range(3):
        a = i/3*tau+pi/2; o, y = V(cos(a),sin(a),0), V(-sin(a),cos(a),0); K = [(1.02,-.3,.20,.24),(.92,.25,.19,.22),(.56,.95,.16,.18),(.50,1.45,.15,.17),(.92,2.05,.16,.19),(1.14,2.6,.13,.16),(1.02,3.05,.08,.10),(.78,3.32,.014,.014)]; P = [o*w+V(0,0,z) for w,z,_,_ in K]; S = []
        for j, (w,z,t,d) in enumerate(K): q = (P[min(j+1,7)]-P[max(j-1,0)]).normalized(); S.append((P[j], y*t, y.cross(q)*d))
        hew(M, 'dusk', S, i, .02, .10)
    M.lathe('dark', (0,0,0), [(.02,1.42),(.36,1.46),(.72,1.72),(.95,2.10),(1.03,2.12),(1.03,2.26),(.92,2.26),(.78,2.06),(.02,2.02)], 16)
@piece()
def fire(M):
    """Flames, .9 m wide and up to 1.4 high, from where they stand. Drawn by steed.gdshader: its custom data is (0, 1, a number of its own, 0)."""
    g = random.Random(3)
    for i in range(9): a = i*2.4; r = .40*math.sqrt(i/9); lick(M, (cos(a)*r,sin(a)*r,-.05), (-cos(a)*r*.5+g.uniform(-.1,.1),-sin(a)*r*.5+g.uniform(-.1,.1),1), (1.40-.75*(r/.40))*g.uniform(.85,1.1), .17+.05*g.random(), (g.uniform(-.1,.1),g.uniform(-.1,.1),0), flat=.9)
@piece()
def shield(M):
    """Of a giant, 1.7 m across, for the wall of a hall. Its middle is 3.35 high."""
    M.fine = 9; M.floor = .6; Q = Matrix.Translation((0,.98,3.35)) @ Matrix.Rotation(-pi/2, 4, 'X'); seg = 14; pt = lambda r, z, i: Q @ V(r*cos(i/seg*tau), r*sin(i/seg*tau), z); by = {}
    for (r0,z0),(r1,z1),k in (((.86,-.06),(.86,.04),0),((.86,.04),(.76,.06),0),((.76,.04),(.40,.15),1),((.40,.15),(.26,.18),1),((.27,.17),(.20,.30),0),((.20,.30),(.02,.36),0)):
        for i in range(seg): by.setdefault('dark' if k == 0 or (i // 2) % 7 in (1,4) else 'house', []).append([pt(r0,z0,i), pt(r0,z0,i+1), pt(r1,z1,i+1), pt(r1,z1,i)])
    for m, F in by.items(): bm = bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in q]) for q in F]; tidy(bm); put(M, m, bm)
@piece()
def hanging(M):
    """A cloth as long as three men on the wall, with their sign."""
    M.fine = 9; M.floor = .6; f = lambda u, v: V((u-.5)*1.72*(1-.06*sin(v*pi)), 1.02+.06*sin(u*17+v*1.5)*(.35+.65*v)+.05*v, 5.05-v*(3.75-.55*abs(sin(u*8.2+.5))*ease(.3,1,v)*v)); M.tube('house', [(-1.0,1.05,5.08),(1.0,1.05,5.08)], .055, 6); drape(M, f, [i/10 for i in range(11)], [0,.12,.3,.5,.7,.85,1], 'house', 'house', (0,1,0), .015)
    shut(M, 'dusk', lambda a, b: (f(.5-a/1.72, .42-b/3.6)+V(0,.012,0), V(0,1,0)), .56, .055, .014, 10, 5)
@piece()
def chain(M):
    """It hangs from the ceiling, 5.25, and ends in a hook over your head."""
    M.fine = 9; M.floor = .6
    for i in range(9): ring_(M, 'dark', (0,0,5.15-.26*i), (1,0,0) if i % 2 else (0,1,0), .13, .030, 7, 4)
    M.tube('dark', [V(0,0,2.92),V(0,0,2.72),V(.10,0,2.55),V(.24,0,2.56),V(.29,0,2.70)], .040, 5, .010)
@piece()
def bones(M):
    """Of what was eaten here: oxen, by the size of them."""
    M.fine = 9; M.floor = .6; g = random.Random(5)
    def bone(p, d, l, r): p, d = Vector(p), Vector(d).normalized(); x = side(d); M.tube('tooth', [p, p+d*l*.5+V(0,0,.02), p+d*l], r, 5, r*.85); [M.ball('tooth', p+d*l*e+x*s*r*1.1, r*1.55, seg=6) for e in (0,1) for s in (-1,1)]
    for p, d, l, r in (((-.55,-.30,.10),(1,.35,.02),.85,.055),((.15,.45,.09),(.8,-.7,.0),.70,.050),((-.45,.35,.09),(.5,.9,0),.55,.045),((.10,-.05,.20),(-.8,.5,.10),.75,.048)): bone(p, d, l, r)
    for i in range(4): x = .28+.17*i; M.tube('tooth', [V(x,-.62,.04),V(x+.02,-.66,.34),V(x+.04,-.46,.52),V(x+.05,-.22,.50)], .030, 5, .010)
    M.tube('tooth', [V(.18,-.62,.07),V(.55,-.65,.08),V(.95,-.60,.07)], .045, 5)
@piece()
def rubble(M):
    """Fallen from the walls."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'ash', 12)
    for x, y, r, t in ((-.30,.10,.42,.3),(.42,-.15,.32,1.0),(.10,.55,.24,.7),(-.62,-.48,.22,.2),(.20,-.62,.18,.9),(.75,.42,.16,.4),(-.12,.05,.26,1.3)): S.box((x,y,-.06+(.40 if r == .26 else 0)), r, r*.72, r*1.05, (r*.8,r*.55), t, .06, lump=.09)
    S.done()
@piece()
def bed(M):
    """His bedstead was a bedstead of iron, nine cubits long and four cubits wide (Deuteronomy 3:11). On a step of stone, its head to -y. One of its four posts is gone: he carries it."""
    M.fine = 9; M.floor = .5; L, W = 2.06, .93; S = Stone(M, 'ash', 3); S.box((0,0,-.3), 1.92, 2.92, .52, cham=.07); S.box((0,0,.20), 1.52, 2.52, .24, cham=.07); S.done(); z = .44
    for sx, sy, h in ((-1,-1,3.3),(1,-1,3.3),(-1,1,2.2)):
        x, y = sx*(W+.10), sy*(L+.04); M.lathe('dark', (x,y,z), [(.24,0),(.24,.12),(.15,.22),(.13,.8),(.19,.9),(.19,1.0),(.12,1.1),(.10,h-.55),(.17,h-.42),(.17,h-.30),(.09,h-.2)], 8); hooked(M, 'dark', V(x,y,z+h-.30), .95, sx, .10)
    M.lathe('dark', (W+.10,L+.04,z), [(.24,0),(.24,.12),(.15,.22),(.13,.34),(.10,.42),(.001,.36)], 8)
    for sx in (-1,1): M.box('dark', (sx*(W+.08),0,z+.52), (.16,2*L,.30), bevel=.04)
    M.box('dark', (0,L+.04,z+.50), (2*W+.2,.14,.55), bevel=.04)
    for i in range(7): x = -W+.12+(2*W-.24)*i/6; M.box('dark', (x,-L-.02,z+.6), (.10,.10,1.75+.35*sin(i/6*pi)), bevel=.02)
    M.box('dark', (0,-L-.02,z+1.05), (2*W+.1,.13,.22), bevel=.03); shut(M, 'stained', lambda a, b: (V(-a,-L+.09,z+1.98+b), V(0,1,0)), .52, .055, .04, 8, 5)
    M.box('house', (0,-.05,z+.55), (2*W-.10,2*L-.16,.42), bevel=.10); M.ball('house', (0,-L+.48,z+1.05), .5, (1.45,.72,.40), 12, rot=(12,0,0))
    f = lambda u, v: (lambda a, y: V(a, y+.10*sin(u*9)*(v > .9), z+1.01+.05*sin(a*5+y*3)+.03*sin(y*7) if abs(a) < W else z+1.0-(abs(a)-W)*2.4))(mix(-1.12,1.12,u)*(1+.06*sin(v*7)), mix(-.75,1.95,v)); drape(M, f, [0,.06,.12,.3,.5,.7,.88,.94,1], [i/7 for i in range(8)], 'house', 'house', (0,0,1), .03)
@piece()
def table(M):
    """7.4 by 3.2 and 2.1 high: a man sees only its legs. Its long side lies along x."""
    M.fine = 9; M.floor = .5; g = random.Random(3)
    for i in range(5): M.box('leather', (g.uniform(-.06,.06),-1.28+.64*i,1.86), (7.3+g.uniform(-.2,.2),.60,.26), bevel=.05)
    for x in (-2.7,2.7): [M.box('leather', (x,s*1.0,-.1), (.52,.46,2.0), taper=(.8,.8), bevel=.06) for s in (-1,1)]; M.box('leather', (x,0,1.52), (.46,2.9,.36), bevel=.05); M.box('leather', (x,0,.35), (.30,2.2,.26), bevel=.04)
    M.box('leather', (0,0,.36), (5.4,.26,.24), bevel=.04)
    for x, y, r in ((-2.2,.5,.55),(.3,-.4,.62),(2.3,.6,.5)): M.lathe('dark', (x,y,2.12), [(.001,.02),(r*.7,.0),(r,.10),(r*.96,.14),(r*.6,.06),(.001,.06)], 12)
    M.lathe('dark', (-.9,.9,2.12), [(.001,0),(.22,0),(.26,.06),(.10,.14),(.10,.34),(.30,.50),(.33,.85),(.28,.85),(.24,.55),(.001,.5)], 10); M.lathe('dark', (1.5,-1.0,2.40), [(.001,0),(.22,0),(.26,.06),(.10,.14),(.10,.34),(.30,.50),(.33,.85),(.28,.85),(.24,.55),(.001,.5)], 10, rot=(0,94,40))
@piece()
def stool(M):
    """As high as a man's breast."""
    M.fine = 9; M.floor = .5; M.lathe('leather', (0,0,1.12), [(.001,0),(.72,0),(.78,.06),(.78,.18),(.70,.24),(.001,.20)], 12); [M.box('leather', (cos(a)*.60,sin(a)*.60,-.1), (.26,.26,1.28), taper=(.8,.8), rot=(0,0,math.degrees(a)), bevel=.04, shift=(-cos(a)*.10,-sin(a)*.10)) for a in (.5,2.6,4.7)]
if __name__ == '__main__':
    import keeps as K, keeps_agag, keeps_nimrod, keeps_tubal; REG = K.REG   # this file runs a second time under its own name: theirs are written there, too
    os.makedirs(OUT, exist_ok=True); names = {n.rstrip('_') if n.endswith('_') else n: n for n in REG}
    for n in ([k for k in names if k in sys.argv[1:] or any(a.endswith('*') and k.startswith(a[:-1]) for a in sys.argv[1:])] or names):
        f, camps.FAR = REG[names[n]]; M = Model(n); f(M); fold(M, K.FOLD.get(n.removesuffix('_far'), {})); report(M, OUT)
