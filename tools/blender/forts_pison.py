"""The fortress of the House of Pison, in pieces: python3 tools/blender/forts_pison.py [name ...]
scripts/sim/forts.gd says where each goes. A piece looks to +y. A square in terraces of sandstone with gilded pillars, four broad towers for archers,
a toll house with two ways through, a counting house under a golden roof, stalls, scales and chests. Cloth in `house`. NAME_far is for the distance.
The wall is straight and 3.6 m a piece; it stands 28 m and more from the middle, so all of it goes 2.5 m into the ground."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import camps
from camps import V, mix, ease, drape, hew, cobble, line, report, Model, Matrix, bmesh
from eden import put, ring_, beam
from keeps import Stone, plane, fold
from forts import blocks, band, quad, finish, turned, shutter, hanging, hanging_at, crate, spike, OUT, DEEP
sin, cos, pi, tau, rad = math.sin, math.cos, math.pi, math.tau, math.radians
REG = {}
def piece(f): REG[f.__name__] = (f, False); REG[f.__name__+'_far'] = (f, True); return f
def FAR(): return camps.FAR
def straight(x0, x1): return (lambda s: (V(s,0,0), V(0,1,0))), x0, x1
def box(M, m, x, y, z, a, b, h, top=None, cham=.05):
    """A block that stands at (x, y, z), half as wide a, half as deep b, h high."""
    S = Stone(M, m, int(abs(x*7+y*13+z*31))+1); S.box((x,y,z), a, b, h, top, cham=0 if FAR() else cham); S.done()
def face(M, m, pts, o=(0,1,0)):
    """A flat shape that is seen from the side o."""
    n = (V(*pts[1])-V(*pts[0])).cross(V(*pts[2])-V(*pts[0])); P = [V(*p) for p in pts]; plane(M, m, [P if n.dot(V(*o)) > 0 else P[::-1]])

# ---------------------------------------------------------------- the wall in terraces
def half(z): return 1.05-.12*max(0, z)/2.7 if z < 2.75 else .70   # the terrace at the foot, and the wall that stands back on it
def half_in(z): return .86 if z < 2.75 else .68   # towards the yard it is thinner: the ore lies near
def merlon(M, x, y, z, w=1.0, m='fawn', axis=0):
    """A merlon that steps up, as on the walls of kings."""
    u = (lambda a, b: (a, y+b)) if axis == 0 else (lambda a, b: (y+b, a))
    for k, (a, h, z0) in enumerate(((.50,.45,0),(.31,.38,.45),(.14,.34,.83))):
        p = u(x, 0); a = a*w
        box(M, m, p[0], p[1], z+z0, a if axis == 0 else .24, .24 if axis == 0 else a, h, cham=.04)
        if FAR(): box(M, m, p[0], p[1], z+.45, .3*w if axis == 0 else .24, .24 if axis == 0 else .3*w, .6, (.05, .2) if axis == 0 else (.2, .05)); return
def pillar(M, x, y, z0, z1, r=.30, cap=True):
    """A round pillar on a square foot, its head gilded."""
    if FAR(): box(M, 'fawn', x, y, z0, r, r, z1-z0, cham=0); box(M, 'gild', x, y, z1-.45, r*1.5, r*1.5, .45, cham=0); return
    box(M, 'leather', x, y, z0, r*1.45, r*1.45, .35)
    turned(M, 'fawn', (x,y,z0), [(r*1.25,.30),(r*1.05,.50),(r,1.0),(r*.82,z1-z0-.55),(r,z1-z0-.45)], 9)
    if cap: turned(M, 'gild', (x,y,z1-.55), [(r*.86,0),(r*1.5,.30),(r*1.5,.38),(r*.9,.40)], 9); box(M, 'fawn', x, y, z1-.18, r*1.7, r*1.7, .20)
def curtain(M, L, seed, sides=(1,-1), cren=True):
    """L long along x, +y outwards. A terrace of 2.7, on it the wall to 6.6, a cornice with a gilt band, merlons: 8 to their points."""
    a, b = -L/2, L/2; P, s0, s1 = straight(a, b)
    if FAR():
        for z0, z1, h0, h1, m in ((DEEP,2.6,1.05,.93,'leather'),(2.6,6.6,.70,.70,'fawn')):
            for sd in sides: face(M, m, [(a, sd*h0, z0), (b, sd*h0, z0), (b, sd*h1, z1), (a, sd*h1, z1)], (0,sd,0))
    else:
        for sd in sides:
            h_ = half if sd > 0 else half_in; blocks(M, 'leather', P, a, b, (DEEP, 0, .9, 1.8, 2.6), h_, sd, 1.4, seed+sd, c=.08, deep=.15, lump=.035)
            blocks(M, 'fawn', P, a, b, (2.95, 3.9, 4.8, 5.7, 6.6), h_, sd, 1.8, seed+3+sd, c=.05, deep=.1, lump=.012, stain='russet', much=.45)
    for x, o in ((a+.02, -1), (b-.02, 1)):   # the ends are closed: where two walls meet at a corner one would see into them
        for z0, z1, h0, h1, g0, g1 in ((DEEP, 2.7, 1.0, .9, .82, .82), (2.7, 6.7, .68, .68, .66, .66)):
            face(M, 'leather' if z1 < 3 else 'fawn', [(x, h0, z0), (x, -g0, z0), (x, -g1, z1), (x, h1, z1)], (o,0,0))
    band(M, 'brick', P, a, b, [(.45,2.55),(1.10,2.58),(1.10,2.92),(.45,2.95)], n=1, caps=False); band(M, 'brick', P, a, b, [(-.94,2.58),(-.45,2.55),(-.45,2.95),(-.94,2.92)], n=1, caps=False)
    band(M, 'brick', P, a, b, [(-.74,6.55),(.76,6.55),(1.0,6.95),(1.0,7.15),(-.93,7.15),(-.93,6.95)], n=1, caps=False)
    for sd in sides:
        g = 1.02 if sd > 0 else .945; face(M, 'gild', [(a, sd*g, 6.98), (b, sd*g, 6.98), (b, sd*g, 7.12), (a, sd*g, 7.12)], (0,sd,0))
    if cren:
        for x in (a+L*.25, a+L*.75): merlon(M, x, .68, 7.15, 1.15)
def niche(M, x, y, w=1.35, z0=2.95, h=2.6, sd=1):
    """A pointed arch sunk into the wall, in shade."""
    if FAR(): return
    yy = y+sd*.02; K = [(x-w/2, yy, z0), (x+w/2, yy, z0)]+[(x+w/2*(1-t**1.6), yy, z0+h+.8*sin(t*pi/2)) for t in [i/5 for i in range(6)]]+[(x-w/2*(1-t**1.6), yy, z0+h+.8*sin(t*pi/2)) for t in [i/5 for i in range(4,-1,-1)]]
    face(M, 'leather', K, (0,sd,0))
    if sd > 0: face(M, 'pit', [(x+u, yy+.02, z0+v) for u, v in ((-.10,.55),(.10,.55),(.10,2.3),(0,2.55),(-.10,2.3))], (0,1,0))
    for s in (-1, 1): beam(M, 'brick', [V(x+s*w/2*(1-t**1.6), yy+sd*.04, z0+h+.8*sin(t*pi/2)) for t in [i/5 for i in range(6)]], .16, .14, (0,sd,0)); box(M, 'brick', x+s*(w/2+.04), yy+sd*.02, z0, .09, .08, h)
@piece
def pison_wall(M):
    M.fine = 99; M.floor = .55; curtain(M, 3.6, 4)
    pillar(M, -1.15, .85, 2.9, 6.6, .24); niche(M, .5, .72); niche(M, .3, -.72, sd=-1)
@piece
def pison_wall_b(M):
    """With a long cloth of the house, and a lattice behind which one counts who comes."""
    M.fine = 99; M.floor = .55; curtain(M, 3.6, 11)
    pillar(M, -1.15, .85, 2.9, 6.6, .24); niche(M, .3, -.72, sd=-1)
    merlon(M, 0, .68, 7.15, .9)
    hanging(M, .35, 1.08, 6.45, 1.55, 4.6, 7, wave=.05, sign=False)
    if not FAR():
        for k in range(3): ring_(M, 'gild', (.35, 1.18, 5.3-k*.75), (0,1,0), .26, .045, 12, 4)   # three coins of the house on the cloth
        box(M, 'leather', .35, .9, 6.45, .95, .28, .14)
@piece
def pison_step(M):
    """The short wall that steps back from the long one to a tower, 4.8 long."""
    M.fine = 99; M.floor = .55; curtain(M, 4.8, 23, cren=False)
    for x in (-.9, .9): merlon(M, x, .68, 7.15, 1.2)
    pillar(M, -1.5, .85, 2.9, 7.9, .30)
    if not FAR(): turned(M, 'gild', (-1.5, .85, 7.85), [(.30,0),(.40,.25),(.14,.55),(.02,1.0)], 8)

# ---------------------------------------------------------------- the towers
C = 20.5   # how far from the middle a tower stands, along x and along z
def cut(h): return max(.35, C+h-math.sqrt(32.85**2-(C+h)**2))
def prism(M, m, levels, top=True):
    """A square tower whose outer corner (+x, +y) is cut off so that it stays on the rock. levels [(z, half)]."""
    bm = bmesh.new(); R = []
    for z, h in levels:
        c = cut(h); k = .35; R.append([bm.verts.new(V(x, y, z)) for x, y in ((h-k,-h),(h,-h+k),(h,h-c),(h-c,h),(-h+k,h),(-h,h-k),(-h,-h+k),(-h+k,-h))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[i], a[(i+1)%8], b[(i+1)%8], b[i])) for i in range(8)]
    if top: bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
@piece
def pison_tower(M):
    """Nine metres square, a gallery for archers that hangs over, and on it a pavilion under a roof of gold: 17 to the knob."""
    M.fine = 99; M.floor = .5
    prism(M, 'leather', [(DEEP,4.5),(.0,4.5),(2.6,4.25)]); prism(M, 'brick', [(2.55,4.40),(2.95,4.40),(2.95,4.0)], False)
    prism(M, 'fawn', [(2.9,4.05),(9.2,3.85)], False); prism(M, 'brick', [(9.1,3.9),(9.9,4.45),(10.2,4.45)])
    prism(M, 'fawn', [(10.15,4.35),(11.35,4.35)]); prism(M, 'brick', [(11.3,4.45),(11.55,4.45)])
    face(M, 'gild', [(-3.9, -3.93, 8.75), (3.9, -3.93, 8.75), (3.9, -3.93, 9.0), (-3.9, -3.93, 9.0)], (0,-1,0))
    face(M, 'gild', [(-3.9, 3.93, 8.75), (3.9-cut(3.9), 3.93, 8.75), (3.9-cut(3.9), 3.93, 9.0), (-3.9, 3.93, 9.0)])
    for s in (-1, 1): face(M, 'gild', [(s*3.93, -3.9, 8.75), (s*3.93, 3.9-(cut(3.9) if s > 0 else 0), 8.75), (s*3.93, 3.9-(cut(3.9) if s > 0 else 0), 9.0), (s*3.93, -3.9, 9.0)], (s,0,0))
    # the pavilion: eight pillars, a deep cornice, a low roof in two steps
    Q = [(-2.4,-2.4),(0,-2.5),(2.4,-2.4),(2.5,0),(2.0,2.0),(0,2.5),(-2.4,2.4),(-2.5,0)]
    for x, y in Q: pillar(M, x, y, 11.5, 14.0, .24, not FAR())
    box(M, 'fawn', 0, 0, 11.5, 1.7, 1.7, 2.5)
    box(M, 'brick', -.1, -.1, 14.0, 2.75, 2.75, .5, (2.92,2.92)); box(M, 'leather', -.1, -.1, 14.5, 2.8, 2.8, .2)
    turned(M, 'gild', (0,0,14.65), [(3.65,0),(1.8,1.25),(1.7,1.55),(.25,2.6),(.02,2.7)], 4, 45)
    if FAR():
        for x, y, sx, sy in ((0,-4.36,1,0),(0,4.36,1,0),(4.36,0,0,1),(-4.36,0,0,1)):
            for k in (-2.0, 0, 2.0): box(M, 'fawn', x+sx*k, y+sy*k if not (y > 0) else y-.12, 11.5, .5 if sx else .2, .2 if sx else .5, .8, cham=0)
        return
    turned(M, 'gild', (0,0,17.3), [(.05,0),(.32,.22),(.08,.45),(.20,.62),(.02,.95)], 8)
    for k in (-3.4,-1.15,1.15,3.4):
        merlon(M, k, -4.12, 11.55, .95); merlon(M, k, -4.12, 11.55, .95, axis=1)
        if k < 3.9-cut(4.45): merlon(M, k, 4.12, 11.55, .95); merlon(M, k, 4.12, 11.55, .95, axis=1)
    c = cut(4.45)   # and over the cut corner
    for t in (.28, .72): x = 4.3-c+c*t; box(M, 'fawn', x-.18, 4.3-c*t-.18, 11.55, .36, .36, .8, (.2,.2))
    for x in (-3.0,-1.5,0,1.5,3.0):   # teeth that carry the gallery
        for y, o in ((-3.9,-1), (3.9,1)):
            if o < 0 or x < 3.6-cut(3.9): box(M, 'leather', x, y+o*.22, 9.05, .17, .26, .75, (.20,.42))
            if o < 0 or x < 3.6-cut(3.9): box(M, 'leather', y+o*.22, x, 9.05, .26, .17, .75, (.42,.20))
    for n, x0 in (((0,-1,0), V(0,-1,0)), ((-1,0,0), V(-1,0,0)), ((0,1,0), V(0,1,0)), ((1,0,0), V(1,0,0))):
        t = V(-n[1], n[0], 0)
        for k in (-2.3, 0, 2.3):   # slits to shoot from, high up in the gallery and lower in the shaft
            p = x0*4.37+t*k
            if p.x > 0 and p.y > 0 and abs(p.x)+abs(p.y) > 8.7-cut(4.35): continue
            face(M, 'pit', [tuple(p+t*u+V(0,0,v)) for u, v in ((-.09,10.35),(.09,10.35),(.09,11.05),(0,11.2),(-.09,11.05))], n)
        for k, z in ((-1.4,4.2), (1.4,4.2), (0,6.6)):
            p = x0*(mix(4.05,3.85,(z-2.9)/6.3)+.02)+t*k
            if p.x > 0 and p.y > 0 and abs(p.x)+abs(p.y) > 7.6-cut(3.95): continue
            face(M, 'brick', [tuple(p+t*u+V(0,0,v)) for u, v in ((-.34,z-.18),(.34,z-.18),(.34,z+1.2),(0,z+1.5),(-.34,z+1.2))], n)
            face(M, 'pit', [tuple(p+n0(n)*.02+t*u+V(0,0,v)) for u, v in ((-.12,z),(.12,z),(.12,z+1.1),(0,z+1.28),(-.12,z+1.1))], n)
    for k in (-2.3, 0, 2.3):
        shield(M, (k, -4.37, 10.55), (0,-1,0)); shield(M, (-4.37, k, 10.55), (-1,0,0))
        if k < 0.5: shield(M, (k, 4.37, 10.55), (0,1,0)); shield(M, (4.37, k, 10.55), (1,0,0))
    hanging(M, -1.0, -4.55, 9.0, 2.2, 5.0, 3, out=-1, sign=False, wave=.05); hanging_at(M, V(-4.12, -.6, 9.0), V(-1,0,0), 2.0, 5.0, 8)
    for k in range(3): ring_(M, 'gild', (-1.0, -4.66, 7.9-k*.85), (0,1,0), .30, .05, 12, 4)
def n0(n): return V(*n)

# ---------------------------------------------------------------- the toll house and the small way
def jambx(M, x0, x1, y, z1, seed, rows=.95):
    """A pier of a gate from x0 to x1, y thick to either side, in courses."""
    if FAR(): box(M, 'fawn', (x0+x1)/2, 0, DEEP, (x1-x0)/2, y, z1-DEEP, cham=0); return
    S = Stone(M, 'leather', seed); S.box(((x0+x1)/2, 0, DEEP), (x1-x0)/2, y+.14, -DEEP+.9, cham=.08); S.done()
    S = Stone(M, 'fawn', seed+1); g = random.Random(seed); z = .9
    while z < z1-.3:
        h = min(rows, z1-z); n = max(1, round((x1-x0)/1.5)); K = [x0]+[x0+(x1-x0)*(k+g.uniform(-.2,.2))/n for k in range(1, n)]+[x1]
        for a, b in zip(K, K[1:]): S.box(((a+b)/2, 0, z), (b-a)/2-.01, y+g.uniform(-.02,.02), h, cham=.05, lump=.008)
        z += h
    S.done()
def arch(M, x, w, spring, peak, top, y):
    """A pointed arch over a way 2w wide about x, its stones light and dark by turns, and the wall over it up to `top`."""
    K = lambda t: V(w*(1-t**1.6), 0, spring+(peak-spring)*sin(t*pi/2)); n = 3 if FAR() else 8
    for s in (-1, 1):
        for i in range(n):
            p, q = K(i/n), K((i+1)/n); P = V(x+s*p.x, 0, p.z); Q = V(x+s*q.x, 0, q.z)
            for yy, d in ((y,1), (-y,-1)):
                face(M, 'fawn', [(P.x,yy,P.z), (Q.x,yy,Q.z), (Q.x,yy,top), (P.x,yy,top)], (0,d,0))
                if not FAR():
                    o = lambda v, t: (v.x+s*.45*(1-t), yy+d*.08, v.z+.45*ease(0,.6,t))
                    face(M, 'brick' if i % 2 else 'russet', [(P.x,yy+d*.08,P.z), (Q.x,yy+d*.08,Q.z), o(Q,(i+1)/n), o(P,i/n)], (0,d,0))
            face(M, 'fawn', [(P.x,-y,P.z), (Q.x,-y,Q.z), (Q.x,y,Q.z), (P.x,y,P.z)], (0,0,-1))
def hip(M, m, x, y, z, a, b, h, ridge=.35):
    """A roof with four slopes: half sizes a along x and b along y."""
    bm = bmesh.new(); B = [bm.verts.new(V(x+i*a, y+j*b, z)) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))]; r = a*ridge
    T = [bm.verts.new(V(x-r, y, z+h)), bm.verts.new(V(x+r, y, z+h))]
    for f in ((B[0],B[1],T[1],T[0]), (B[2],B[3],T[0],T[1]), (B[1],B[2],T[1]), (B[3],B[0],T[0])): bm.faces.new(f)
    bm.faces.new(B[::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
def shield(M, c, n, r=.42):
    """A round shield of gold hung out on a wall."""
    c, n = V(*c), V(*n).normalized(); x = V(n.y, -n.x, 0)
    ring = lambda k, o: [tuple(c+x*cos(i*tau/10)*r*k+V(0,0,sin(i*tau/10)*r*k)+n*o) for i in range(10)]
    face(M, 'pit', ring(1.14, .05), tuple(n)); face(M, 'gild', ring(1.0, .07), tuple(n)); face(M, 'russet', ring(.55, .09), tuple(n)); face(M, 'gild', ring(.22, .11), tuple(n))
def grate(M, x, w, y):
    """A portcullis drawn up into the arch, its teeth over whoever goes through."""
    for i in range(7): u = -w+w*2*i/6; top = 3.6+1.7*sin((1-abs(u/w)**(1/1.6) if abs(u) < w else 0)*pi/2); spike(M, (x+u*.96, y, max(top, 3.9)), (x+u*.96, y, 3.42), .07)
    for z in (3.9, 4.45): k = w*(1-((z-3.6)/1.7)*.55); M.tube('pit', [V(x-k, y, z), V(x+k, y, z)], .06, 4)
def scales_sign(M, c, s, o=1):
    """The sign of the house: a balance."""
    c = V(*c); M.box('gild', c+V(0,0,-.75*s), (.14*s,.10,1.5*s), bevel=0); M.box('gild', c+V(0,0,.55*s), (2.1*s,.10,.12*s), bevel=0); ring_(M, 'gild', c+V(0,0,.86*s), (0,1,0), .18*s, .05*s, 10, 4)
    for k in (-1, 1):
        for q in (-.34, .34): M.tube('gild', [c+V(k*.98*s,0,.56*s), c+V((k*.98+q)*s,0,-.18*s)], .022*s, 4)
        M.lathe('gild', c+V(k*.98*s,0,-.40*s), [(.02,0),(.30*s,.08*s),(.40*s,.22*s),(.36*s,.24*s),(.02,.20*s)], 10)
@piece
def pison_gate(M):
    """The toll house: two ways of 3.8 and between them the pier with the window where one pays. Over it an arcade, and a golden roof. 16 wide."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jambx(M, *sorted((s*4.9, s*8.0)), 1.55, 7.0, 3+s)
    jambx(M, -1.1, 1.1, 1.75, 7.0, 9)
    for s in (-1, 1): arch(M, s*3.0, 1.9, 3.6, 5.3, 7.0, 1.50)
    box(M, 'brick', 0, 0, 7.0, 8.15, 1.80, .45, (8.25,1.95))
    box(M, 'leather', 0, 0, 7.45, 7.6, 1.35, 3.1)   # the upper floor, its arcade stands before it
    for y in (-1.70, 1.70):
        for x in (-7.4,-4.95,-2.5,0,2.5,4.95,7.4):
            if FAR(): box(M, 'fawn', x, y, 7.45, .2, .2, 2.6, cham=0); continue
            pillar(M, x, y, 7.45, 10.1, .22)
        if not FAR():
            d = 1 if y > 0 else -1
            for x in (-6.17,-3.72,-1.25,1.25,3.72,6.17):
                face(M, 'leather', [(x+u, d*1.37, 7.45+v) for u, v in ((-.6,.0),(.6,0),(.6,1.7),(0,2.25),(-.6,1.7))], (0,d,0))
    box(M, 'brick', 0, 0, 10.1, 7.85, 1.95, .5, (8.0,2.1))
    face(M, 'gild', [(-8.0,2.12,10.3),(8.0,2.12,10.3),(8.0,2.12,10.52),(-8.0,2.12,10.52)]); face(M, 'gild', [(-8.0,-2.12,10.3),(8.0,-2.12,10.3),(8.0,-2.12,10.52),(-8.0,-2.12,10.52)], (0,-1,0))
    hip(M, 'gild', 0, 0, 10.6, 8.3, 2.3, 2.5, .72)
    for s in (-1, 1):   # a little house over each end, to watch from
        box(M, 'fawn', s*6.6, 0, 10.6, 1.5, 1.6, 3.0); box(M, 'brick', s*6.6, 0, 13.6, 1.75, 1.85, .35); turned(M, 'gild', (s*6.6,0,13.9), [(2.45,0),(.9,1.2),(.02,2.4)], 4, 45)
        if not FAR():
            for y in (-1.62, 1.62): face(M, 'pit', [(s*6.6+u, y, 11.9+v) for u, v in ((-.35,0),(.35,0),(.35,.9),(0,1.3),(-.35,.9))], (0,y,0))
            turned(M, 'gild', (s*6.6,0,16.2), [(.04,0),(.22,.18),(.05,.36),(.02,.6)], 8)
    if FAR():
        for y in (1.62,-1.62):
            for s in (-1,1): face(M, 'house', [(s*7.1,y,2.4),(s*5.9,y,2.4),(s*5.9,y,6.8),(s*7.1,y,6.8)], (0,y,0))
        return
    for s in (-1, 1): grate(M, s*3.0, 1.9, 1.1)
    for x in (-6.17,-3.72,-1.25,1.25,3.72,6.17): shield(M, (x, 1.82, 7.25), (0,1,0), .33)
    for y, d in ((1.95, 1), (-1.95, -1)):
        scales_sign(M, (0, y*1.02, 6.0), 1.0, d)
    for s in (-1, 1):
        hanging(M, s*6.45, 1.90, 6.9, 1.7, 4.6, s+5, sign=False); hanging(M, s*6.45, -1.90, 6.9, 1.7, 4.6, s+7, out=-1, sign=False)
        for k in range(3): ring_(M, 'gild', (s*6.45, 2.02, 5.8-k*.85), (0,1,0), .28, .048, 12, 4)
    # the window of the toll, and its shelf with coins
    face(M, 'russet', [(u, 1.78, v) for u, v in ((-.72,1.1),(.72,1.1),(.72,2.6),(0,3.2),(-.72,2.6))])
    face(M, 'glow', [(u, 1.80, v) for u, v in ((-.46,1.3),(.46,1.3),(.46,2.4),(0,2.85),(-.46,2.4))])
    for u in (-.22, .22): box(M, 'leather', u, 1.84, 1.3, .035, .035, 1.35)
    box(M, 'brick', 0, 2.0, 1.0, .9, .28, .14)
    for k in range(5): turned(M, 'gild', (-.55+.27*k, 2.08, 1.14), [(.10,0),(.10,.05+.03*(k % 3)),(.02,.06+.03*(k % 3))], 8)
    for i in range(7): box(M, 'brick', 0, -1.5+i*.5, -.12, 8.0, .23, .15, cham=.03)
@piece
def pison_postern(M):
    """The small way: one door of 3.8 in the wall, under a little roof. 7.2 wide."""
    M.fine = 99; M.floor = .5
    for s in (-1, 1): jambx(M, *sorted((s*2.1, s*3.6)), 1.10, 6.6, 31+s)
    arch(M, 0, 2.1, 3.4, 5.2, 6.6, 1.0)
    box(M, 'brick', 0, 0, 6.6, 3.62, 1.35, .5); face(M, 'gild', [(-3.6,1.37,6.85),(3.6,1.37,6.85),(3.6,1.37,7.05),(-3.6,1.37,7.05)])
    box(M, 'fawn', 0, 0, 7.1, 2.4, 1.05, 1.9); box(M, 'brick', 0, 0, 9.0, 2.6, 1.25, .25); hip(M, 'gild', 0, 0, 9.25, 2.9, 1.55, 1.3)
    for x in (-3.0, 3.0): merlon(M, x, .9, 7.1, 1.1)
    if FAR(): return
    for x in (-1.2, 0, 1.2):
        for y in (1.07, -1.07): face(M, 'leather', [(x+u, y, 7.5+v) for u, v in ((-.3,0),(.3,0),(.3,.75),(0,1.1),(-.3,.75))], (0,y,0))
    for s in (-1, 1):
        hanging(M, s*2.75, 1.45, 5.9, 1.0, 3.4, s+9, sign=False); M.box('leather', (s*2.0,.40,0), (.16,1.2,3.6), bevel=.03)
        for z in (.7,1.9,3.0): M.box('gild', (s*1.91,.40,z), (.04,1.22,.12), bevel=0)

# ---------------------------------------------------------------- the counting house
@piece
def pison_house(M):
    """Where the house counts what is its: a colonnade before a hall of 13 by 8, over it a drum and a golden dome. 15 to the point. Its front: +y."""
    M.fine = 99; M.floor = .5
    for k, (a, b, h) in enumerate(((6.9,4.9,.16), (6.6,4.6,.30))): box(M, 'brick', 0, 0, -.1, a, b, h+.1, cham=.04)
    box(M, 'fawn', 0, -1.1, 0, 5.9, 2.9, 5.2)
    box(M, 'brick', 0, 0, 5.0, 6.7, 4.55, .55, (6.85,4.7)); face(M, 'gild', [(-6.85,4.72,5.3),(6.85,4.72,5.3),(6.85,4.72,5.52),(-6.85,4.72,5.52)])
    for x in (-6.1,-3.7,-1.5,1.5,3.7,6.1): pillar(M, x, 3.9, .2, 5.0, .34)
    for x in (-6.1,6.1): pillar(M, x, .9, .2, 5.0, .34)
    box(M, 'leather', 0, -.3, 5.55, 5.2, 3.3, 2.2); box(M, 'brick', 0, -.3, 7.75, 5.5, 3.6, .35)
    for x, y in ((-4.9,-3.2),(4.9,-3.2),(-4.9,2.6),(4.9,2.6)):
        turned(M, 'fawn', (x,y,8.1), [(.55,0),(.55,1.0),(.72,1.15)], 8, 22.5); turned(M, 'gild', (x,y,9.25), [(.68,0),(.72,.3),(.45,.75),(.08,1.1),(.02,1.6)], 8, 22.5)
    turned(M, 'fawn', (0,-.3,8.1), [(2.9,0),(2.85,1.5),(3.2,1.65),(3.2,1.9)], 12, 15)
    turned(M, 'gild', (0,-.3,10.0), [(3.05,0),(3.25,.7),(3.05,1.6),(2.35,2.55),(1.25,3.25),(.45,3.75),(.20,4.2),(.02,4.3)], 16)
    turned(M, 'gild', (0,-.3,14.2), [(.06,0),(.36,.3),(.08,.6),(.22,.82),(.03,1.3)], 8)
    if FAR(): return
    for i in range(12): a = i*tau/12; face(M, 'pit', [(cos(a)*2.95-sin(a)*u, -.3+sin(a)*2.95+cos(a)*u, 8.45+v) for u, v in ((-.26,0),(.26,0),(.26,.65),(0,.95),(-.26,.65))], (cos(a),sin(a),0))
    for i in range(16): a = (i+.5)*tau/16; beam(M, 'fawn', [V(cos(a)*r, -.3+sin(a)*r, 10+z) for r, z in ((3.12,.05),(3.30,.7),(3.10,1.6),(2.40,2.55),(1.30,3.27))], .09, .09, (cos(a),sin(a),0))
    face(M, 'russet', [(u, 1.82, v) for u, v in ((-1.45,.2),(1.45,.2),(1.45,3.2),(0,4.5),(-1.45,3.2))]); face(M, 'pit', [(u, 1.84, v) for u, v in ((-1.1,.2),(1.1,.2),(1.1,3.0),(0,4.1),(-1.1,3.0))])
    for s in (-1,1):
        M.box('leather', (s*1.55,2.25,.2), (.16,.9,3.0), bevel=.02)
        for z in (.7,1.7,2.7): M.box('gild', (s*1.55,2.25,z), (.19,.92,.10), bevel=0)
        for x in (2.6, 4.6):
            face(M, 'brick', [(s*x+u, 1.82, v) for u, v in ((-.65,1.1),(.65,1.1),(.65,2.9),(0,3.6),(-.65,2.9))]); face(M, 'glow', [(s*x+u, 1.84, v) for u, v in ((-.42,1.35),(.42,1.35),(.42,2.75),(0,3.25),(-.42,2.75))])
            for u in (-.14,.14): box(M, 'leather', s*x+u, 1.88, 1.35, .03, .03, 1.7)
        hanging(M, s*4.9, 4.45, 4.95, 1.3, 3.0, s+3, sign=False)
    scales_sign(M, (0, 3.45, 6.7), .85)
    for x in (-4.5,-2.6,2.6,4.5): face(M, 'pit', [(x+u, 3.03, 5.95+v) for u, v in ((-.3,0),(.3,0),(.3,.9),(0,1.3),(-.3,.9))])

# ---------------------------------------------------------------- the market
def coins(M, x, y, z, r, seed):
    g = random.Random(seed)
    if FAR(): return turned(M, 'gild', (x,y,z), [(r,0),(.02,r*.6)], 6)
    turned(M, 'gild', (x,y,z), [(r,0),(r*.7,r*.28),(r*.25,r*.55),(.02,r*.6)], 9)
    for i in range(7): a = g.uniform(0,tau); d = g.uniform(.7,1.4)*r; turned(M, 'gild', (x+cos(a)*d, y+sin(a)*d, z), [(.07,0),(.07,.025),(.02,.03)], 6)
def jar(M, m, x, y, r, h, z=0): M.lathe(m, (x,y,z), [(.02,0),(r*.5,0),(r*.96,h*.36),(r,h*.52),(r*.8,h*.74),(r*.4,h*.86),(r*.4,h*.94),(r*.58,h),(.02,h*.96)], 10)
def awning(M, w, d, h, seed, stripes=('house','band')):
    """A roof of striped cloth on four posts: front +y."""
    f = lambda u, v: V((u-.5)*w, (v-.5)*d, h-v*.45-.13*sin(u*3*pi)**2*sin(v*pi))
    for x in (-w/2+.1, w/2-.1):
        for y, top in ((-d/2+.1, h-.05), (d/2-.1, h-.45)):
            if FAR(): box(M, 'leather', x, y, -.1, .08, .08, top+.1, cham=0)
            else: camps.pole(M, 'leather', (x,y,-.1), (x,y,top), .09, .07, 6, .004, 2, x+y)
    if FAR():
        for i in range(3): a, b = i/3, (i+1)/3; face(M, stripes[i % 2], [tuple(f(a,0)), tuple(f(b,0)), tuple(f(b,1)), tuple(f(a,1))], (0,0,1))
        return
    drape(M, f, [i/8 for i in range(9)], [0,.5,1], lambda i, j: stripes[i % 2], 'house', (0,0,1), .025)
    for i in range(8):   # tongues along the front
        a, b = f(i/8,1), f((i+1)/8,1); c = (a+b)/2-V(0,0,.36); face(M, stripes[i % 2], [tuple(a), tuple(b), tuple(c)]); face(M, stripes[i % 2], [tuple(b), tuple(a), tuple(c)], (0,-1,0))
@piece
def pison_awning(M):
    """A shade with a rug under it, cushions and a low table: where a bargain is struck."""
    M.fine = 99; M.floor = .5; awning(M, 4.0, 2.8, 3.1, 4)
    box(M, 'house', 0, 0, 0, 1.7, 1.15, .05)
    if FAR(): return
    box(M, 'fawn', 0, 0, .0, 1.45, .9, .065)
    box(M, 'leather', 0, 0, .34, .55, .35, .10); [box(M, 'leather', x, 0, 0, .07, .28, .36) for x in (-.42,.42)]
    M.lathe('gild', (.1,.0,.44), [(.02,0),(.11,0),(.05,.10),(.14,.26),(.10,.38),(.05,.44),(.08,.50),(.02,.50)], 10); coins(M, -.3, .05, .44, .12, 3)
    for x, y, m in ((-1.15,.4,'russet'),(1.15,-.35,'house'),(-1.0,-.6,'house'),(1.2,.55,'band')): cobble(M, m, (x,y,.17), .32, int(x*9)+20, (1.1,1,.55))
@piece
def pison_stall(M):
    """A booth: a counter with wares, shelves behind it, a striped roof."""
    M.fine = 99; M.floor = .5; awning(M, 3.6, 2.4, 3.0, 9, ('band','house'))
    box(M, 'leather', 0, .65, 0, 1.55, .35, .95)
    if FAR(): box(M, 'leather', 0, -.95, 0, 1.55, .12, 2.2, cham=0); return
    box(M, 'gild', 0, .66, .80, 1.57, .37, .06); box(M, 'fawn', 0, .65, .95, 1.65, .45, .09)
    for k in range(5): face(M, 'house' if k % 2 else 'fawn', [(-1.5+k*.6, 1.01, .1), (-.9+k*.6, 1.01, .1), (-.9+k*.6, 1.01, .75), (-1.5+k*.6, 1.01, .75)])
    for x in (-1.55, 1.55): box(M, 'leather', x, -.95, 0, .08, .12, 2.3)
    for z in (1.0, 1.65, 2.3):
        box(M, 'leather', 0, -.95, z-.08, 1.6, .28, .08)
        g = random.Random(int(z*10))
        for i in range(6): x = -1.3+i*.52; jar(M, g.choice(('russet','tawny','fawn','gild')), x, -.95, g.uniform(.13,.2), g.uniform(.3,.5), z)
    for x, m in ((-1.15,'russet'),(-.6,'tawny'),(.0,'gild')):
        M.lathe('leather', (x,.65,1.04), [(.02,0),(.18,0),(.25,.14),(.21,.14),(.02,.08)], 10); cobble(M, m, (x,.65,1.15), .16, int(x*10)+40, (1,1,.55), 1)
    for k in range(3): coins(M, .55+k*.38, .65, 1.04, .10+.03*(k % 2), k)
def balance(M, x, y, z, s):
    """A balance on a foot, one bowl lower than the other."""
    turned(M, 'gild', (x,y,z), [(.34*s,0),(.30*s,.06*s),(.08*s,.14*s),(.055*s,1.05*s),(.12*s,1.12*s),(.02,1.28*s)], 8)
    a, b = V(x-.85*s, y, z+.90*s), V(x+.85*s, y, z+1.20*s); M.tube('gild', [a, b], .04*s, 5)
    for e, k in ((a, 0), (b, 1)):
        d = .55*s; bowl = e+V(0,0,-d)
        for q in range(3): an = q*tau/3+.5; M.tube('leather', [e, bowl+V(cos(an)*.30*s, sin(an)*.30*s, .10*s)], .012*s+.004, 3)
        M.lathe('gild', bowl, [(.02,0),(.20*s,.02*s),(.33*s,.12*s),(.30*s,.13*s),(.02,.08*s)], 10)
        if k == 0: coins(M, bowl.x, bowl.y, bowl.z+.08*s, .18*s, 5)
        else: M.box('pit', (bowl.x, bowl.y, bowl.z+.08*s), (.2*s,.2*s,.16*s), bevel=.02)
@piece
def pison_scales(M):
    """The great balance, in which one weighs what a sack holds: 3.4 high on a plinth of two steps."""
    M.fine = 99; M.floor = .5
    box(M, 'brick', 0, 0, -.2, 1.0, .8, .45); box(M, 'fawn', 0, 0, .25, .7, .55, .3)
    if FAR():
        box(M, 'gild', 0, 0, .55, .1, .1, 2.6, cham=0); box(M, 'gild', 0, 0, 2.9, 1.7, .08, .14, cham=0)
        for x in (-1.6, 1.6): turned(M, 'gild', (x,0,1.3), [(.05,0),(.55,.25),(.02,.3)], 6)
        return
    balance(M, 0, 0, .55, 2.1)
@piece
def pison_table(M):
    """A table where one weighs and writes: a small balance, a book, weights, a stool."""
    M.fine = 99; M.floor = .5
    box(M, 'leather', 0, 0, .85, 1.25, .55, .12)
    for x in (-1.05, 1.05):
        for y in (-.38, .38): box(M, 'leather', x, y, -.05, .08, .08, .92)
    if FAR(): turned(M, 'gild', (-.45,0,.97), [(.4,0),(.04,.8)], 4); return
    box(M, 'house', 0, 0, .78, 1.28, .58, .08); balance(M, -.45, 0, .97, .62)
    box(M, 'russet', .55, .05, .97, .30, .22, .07); box(M, 'fawn', .55, .05, 1.04, .27, .19, .025)
    for i, r in enumerate((.11,.085,.065)): turned(M, 'pit', (1.02-i*.02, -.3+i*.24, .97), [(r,0),(r*.8,r*1.6),(r*.35,r*1.9),(r*.45,r*2.2),(.02,r*2.3)], 8)
    coins(M, .12, -.25, .97, .13, 7)
    box(M, 'leather', .2, -1.05, .40, .32, .28, .09); [box(M, 'leather', .2+x, -1.05+y, -.05, .05, .05, .46) for x in (-.24,.24) for y in (-.2,.2)]
def chest(M, x, y, z, w, d, h, turn, open_=False):
    Q = Matrix.Rotation(turn, 4, 'Z'); at = lambda u, v, q: V(x,y,z)+Q @ V(u,v,q)
    M.box('russet', (x,y,z), (w,d,h), rot=(0,0,math.degrees(turn)), bevel=.03)
    for k in (-.36, 0, .36): M.box('gild', tuple(at(k*w,0,-.005)), (.09,d+.03,h+.015), rot=(0,0,math.degrees(turn)), bevel=0)
    if open_:
        face(M, 'russet', [tuple(at(-w/2,-d/2,h)), tuple(at(w/2,-d/2,h)), tuple(at(w/2,-d/2-.28,h+d*.85)), tuple(at(-w/2,-d/2-.28,h+d*.85))], tuple(Q @ V(0,1,.3)))
        face(M, 'leather', [tuple(at(-w/2,-d/2-.02,h)), tuple(at(-w/2,-d/2-.30,h+d*.85)), tuple(at(w/2,-d/2-.30,h+d*.85)), tuple(at(w/2,-d/2-.02,h))], tuple(Q @ V(0,-1,0)))
        p = at(0,0,h-.02); coins(M, p.x, p.y, p.z, min(w,d)*.42, int(x*9)+3)
    else:
        M.box('russet', tuple(at(0,0,h)), (w*.98,d*.8,.16), rot=(0,0,math.degrees(turn)), bevel=.07); M.box('gild', tuple(at(0,d/2+.01,h-.18)), (.18,.04,.22), rot=(0,0,math.degrees(turn)), bevel=0)
@piece
def pison_chests(M):
    """What has been counted: chests bound in gold, one of them open, sacks, a few coins that fell."""
    M.fine = 99; M.floor = .45
    if FAR(): box(M, 'russet', 0, 0, 0, 1.3, .55, .9); box(M, 'gild', .5, 0, .9, .4, .3, .2); return
    chest(M, -.75, 0, 0, 1.15, .72, .66, .08); chest(M, .55, .05, 0, 1.1, .70, .62, -.12, True); chest(M, -.55, -.08, .82, .92, .60, .48, -.15)
    for x, y, r in ((1.5,.2,.36),(1.45,-.45,.30)): cobble(M, 'band', (x,y,r*.8), r, int(x*30)+int(y*7), (1,.9,1.0)); ring_(M, 'leather', (x,y,r*1.45), (0,0,1), r*.30, .035, 8, 3); cobble(M, 'band', (x,y,r*1.6), r*.3, 4, (1,1,.8), 1)
    for x, y, r in ((.9,.75,.14),(-1.55,.35,.18)): coins(M, x, y, 0, r, int(x*5)+9)
@piece
def pison_bales(M):
    """Goods that wait for their toll: bales of cloth on a sledge, rolls of carpet leaning."""
    M.fine = 99; M.floor = .45
    if FAR(): box(M, 'band', 0, 0, 0, 1.2, .7, 1.1); box(M, 'house', 0, 0, 1.1, .7, .5, .45); return
    for x in (-.9,.9): box(M, 'leather', x, 0, 0, .09, .9, .12)
    g = random.Random(5)
    for x, y, z, a, b, h, m in ((-.65,0,.12,.62,.55,.62,'band'),(.65,.05,.12,.58,.58,.66,'leather'),(-.15,-.05,.76,.66,.52,.55,'house'),(.05,.02,1.3,.45,.40,.42,'band')):
        box(M, m, x, y, z, a, b, h, (a*.93,b*.93), .12)
        for k in (-.4,.4): box(M, 'leather', x+k*a, y, z-.005, .03, b+.012, h+.012, (.03,b*.93+.012))
    for x, y, m in ((1.55,.3,'house'),(1.75,-.1,'russet'),(1.55,-.5,'band')):
        M.tube(m, [V(x+.3,y,.05), V(x-.05,y,1.75)], .16, 9); ring_(M, 'gild', (x+.12,y,.9), (-.2,0,1), .17, .025, 9, 3)
@piece
def pison_jars(M):
    """Oil and wine in great jars, and a ladder's worth of amphorae in a rack."""
    M.fine = 99; M.floor = .45
    if FAR(): box(M, 'russet', 0, 0, 0, 1.1, .5, 1.0); return
    for x, y, r, h, m in ((-.9,.0,.42,1.3,'russet'),(-.15,-.25,.36,1.1,'tawny'),(-.3,.45,.24,.7,'russet'),(.55,.05,.45,1.4,'russet'),(1.3,-.1,.33,1.0,'tawny'),(1.05,.5,.22,.62,'russet')):
        jar(M, m, x, y, r, h); ring_(M, 'leather', (x,y,h*.52), (0,0,1), r*1.0, .022, 10, 3); turned(M, 'fawn', (x,y,h*.97), [(r*.55,0),(r*.4,.07),(.02,.1)], 8)
@piece
def pison_lamp(M):
    """A bowl of fire on a gilded stem."""
    M.fine = 99; M.floor = .5
    box(M, 'brick', 0, 0, -.2, .34, .34, .42)
    if FAR(): box(M, 'gild', 0, 0, .2, .07, .07, 1.9, cham=0); box(M, 'glow', 0, 0, 2.2, .2, .2, .35, cham=0); return
    turned(M, 'gild', (0,0,.2), [(.18,0),(.07,.15),(.055,1.6),(.12,1.72),(.07,1.82),(.34,2.05),(.38,2.16),(.30,2.18),(.02,2.08)], 8)
    for i in range(4): a = i*1.7; M.lathe('glow', (cos(a)*.11*(i > 0), sin(a)*.11*(i > 0), 2.12), [(.02,0),(.11,.06),(.07,.20),(.02,.42-.06*i)], 6)
@piece
def pison_pillar(M):
    """A column that stands alone, with a golden beast's coin on it: where the way through the market is."""
    M.fine = 99; M.floor = .5
    box(M, 'brick', 0, 0, -.2, .75, .75, .5); pillar(M, 0, 0, .3, 6.2, .40)
    turned(M, 'gild', (0,0,6.2), [(.30,0),(.42,.28),(.14,.55),(.02,.62)], 8)
    if not FAR(): scales_sign(M, (0,0,7.2), .55); hanging(M, 0, .52, 5.4, .8, 3.0, 12, sign=False)
    else: box(M, 'gild', 0, 0, 6.8, .45, .07, .9, cham=0); face(M, 'house', [(-.4,.5,2.4),(.4,.5,2.4),(.4,.5,5.4),(-.4,.5,5.4)])
@piece
def pison_toll(M):
    """A toll bar, raised: it stands open beside the way."""
    M.fine = 99; M.floor = .5
    box(M, 'leather', 0, 0, -.1, .36, .36, 1.2)
    a, b = V(0,.0,1.0), V(.55,0,4.6)
    for i in range(1 if FAR() else 7):
        p, q = (a, b) if FAR() else (a.lerp(b,i/7), a.lerp(b,(i+1)/7)); M.tube('house' if i % 2 == 0 else 'fawn', [p, q], .10, 4 if FAR() else 7)
    if FAR(): return
    turned(M, 'gild', (0,0,1.1), [(.3,0),(.14,.2),(.02,.5)], 8); M.box('pit', (-.12,0,.55), (.30,.30,.50), bevel=.04); turned(M, 'gild', (b.x,0,b.z), [(.09,0),(.17,.14),(.02,.34)], 8)
    box(M, 'russet', -.75, .1, 0, .28, .24, .6); box(M, 'gild', -.75, .1, .6, .31, .27, .07); face(M, 'pit', [(-.87,.10,.675),(-.63,.10,.675),(-.63,.14,.675),(-.87,.14,.675)], (0,0,1))
@piece
def pison_banner(M):
    """On the face of the wall, from under the cornice: a long cloth with coins. Its pole at y 0."""
    M.fine = 99; M.floor = .6; hanging(M, 0, 0, 6.4, 1.6, 4.4, 8, wave=.05, sign=False)
    if not FAR():
        for k in range(3): ring_(M, 'gild', (0, .14, 5.25-k*.8), (0,1,0), .27, .045, 12, 4)
@piece
def pison_flags(M):
    """Great paving stones of the market."""
    M.fine = 99; M.floor = .8
    if FAR(): return face(M, 'fawn', [(-.4,-.4,0),(.4,-.4,0),(.4,.4,0),(-.4,.4,0)], (0,0,1))
    S = Stone(M, 'fawn', 5); S.flags(((-1.2,-.04,-1.2,-.04,.045),(.04,1.2,-1.2,-.04,.04),(-1.2,-.04,.04,1.2,.04),(.04,1.2,.04,1.2,.045)), -.05, .06, .03); S.done()

# what is only a detail takes the material of what it is on: every material is a draw
FOLD = dict(pison_wall_b={'band':'fawn'}, pison_gate={'band':'fawn'}, pison_postern={'band':'fawn'}, pison_tower={'band':'fawn','russet':'leather'}, pison_house={'band':'fawn','russet':'leather'},
    pison_banner={'leather':'band','pit':'leather'}, pison_chests={'pit':'leather'}, pison_stall={'tawny':'russet'}, pison_table={'pit':'leather'}, pison_jars={'tawny':'russet','brick':'russet'},
    pison_pillar={'leather':'fawn','band':'gild'}, pison_lamp={'brick':'fawn'}, pison_bales={'leather':'fawn'})

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ([k for k in REG if k in sys.argv[1:] or k.removesuffix('_far') in sys.argv[1:]] or REG):
        f, camps.FAR = REG[n]; M = Model(n); f(M); fold(M, FOLD.get(n.removesuffix('_far'), {})); report(M, OUT)
