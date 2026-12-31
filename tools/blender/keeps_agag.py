"""The house of veils: the keep of Agag, who came delicately (1 Samuel 15:32). python3 tools/blender/keeps.py 'agag_*'
Narrow and tall, plaster the colour of old bone, pointed openings, and cloth in all of them. Its towers wear a veil over their heads: that is what one sees from the field.
Walls 8.6 m high, ceilings at 7.4, doorways 2.9 m wide and 5.6 high. Everything that carries is `stone`, all that is dark behind it `dusk`, cloth is `house` and `lilac`."""
from keeps import *
HA, CE = 8.6, 7.4
FOLD.update(agag_wall_a=dict(stone='husk'), agag_wall_b=dict(stone='husk'), agag_wall_c=dict(stone='husk'), agag_door=dict(stone='husk'), agag_swag=dict(house='lilac'), agag_lamp=dict(dusk='gild'), agag_pillar=dict(gild='stone'), agag_censer=dict(stone='gild'), agag_mast=dict(gild='stone'),
    agag_gate=dict(gild='stone', tooth='stone', dusk='house'), agag_veil=dict(gild='house'), agag_couch=dict(stone='gild'), agag_screen=dict(gild='stone'), agag_line=dict(gild='house'), agag_drop=dict(gild='house'), agag_tower=dict(gild='stone', lilac='house', dusk='house'))
def arch(w, z0, z1, zs, n=7):
    """The outline of a pointed opening, from its foot on the right over the tip to the left. w: half its width, zs: where it begins to bend."""
    q = [(w*(1-t*t*.35-t**4*.65), zs+(z1-zs)*sin(t*pi/2)**.92) for t in [i/n for i in range(1, n)]]; return [(w, z0), (w, zs)]+q+[(0, z1)]+[(-x, z) for x, z in q[::-1]]+[(-w, zs), (-w, z0)]
def niche(M, m, y, out, deep, z0, z1, back=None, inset=.06):
    """A wall from x -1 to 1 with an opening in it. deep: how far back its bottom lies. back: what that is made of, None if one can walk through."""
    bm = bmesh.new(); n = len(out); v = bm.verts.new; at = lambda x, z, d=0.: v((-x, y-d, z)); f = lambda *q: bm.faces.new(q)
    A = [at(x, z) for x, z in out]; B = [at(x*(1-inset/.6), z-inset*.6*(z > z0+.1), .07) for x, z in out]; C = [at(x*(1-inset/.6), z-inset*.6*(z > z0+.1), deep) for x, z in out]
    E = [at(1, z) if i < n//2 else at(-1, z) for i, (x, z) in enumerate(out)]; mid = n//2; T = [at(1, z1), at(0, z1), at(-1, z1)]; E[mid] = T[1]
    for i in range(n-1):
        if i == mid-1: f(E[i], T[0], T[1], A[mid], A[i])
        elif i == mid: f(A[mid], T[1], T[2], E[i+1], A[i+1])
        else: f(A[i], E[i], E[i+1], A[i+1])
        f(B[i], A[i], A[i+1], B[i+1]); f(C[i], B[i], B[i+1], C[i+1])
    if out[0][1] > z0+.01: f(at(1,z0), E[0], A[0], A[-1], E[-1], at(-1,z0)); f(A[-1], A[0], B[0], B[-1]); f(B[-1], B[0], C[0], C[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); q = max(bm.faces, key=lambda f: f.calc_area()); q.normal.y < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, m, bm, False)
    if back: plane(M, back, [[V(1, y-deep, z0), V(-1, y-deep, z0), V(-1, y-deep, z1), V(1, y-deep, z1)]])
def plinth(M): S = Stone(M, 'husk', 3); S.box((0,.80,-.4), 1.0, .20, 1.1, (1.0,.155), cham=.05); S.done()
def shell(M, y=.90): plane(M, 'husk', [[V(1,.98,-.4),V(-1,.98,-.4),V(-1,.97,.7),V(1,.97,.7)],[V(1,.97,.7),V(-1,.97,.7),V(-1,y,.74),V(1,y,.74)],[V(1,y,.74),V(-1,y,.74),V(-1,y,8.2),V(1,y,8.2)]])
@piece(True)
def agag_wall_a(M):
    """A tall blind arch, dark behind."""
    M.fine = 9; M.floor = .5
    if FAR(): shell(M); return plane(M, 'dusk', [[V(-a,.905,b) for a, b in arch(.42,1.6,6.9,5.2,2)]])
    niche(M, 'husk', .90, arch(.56,1.5,7.2,5.3,5), .30, .0, 8.2, 'dusk'); plinth(M); S = Stone(M, 'stone', 2); S.box((0,.84,1.28), .74, .16, .22, (.70,.13), cham=.03, under=True); S.done()
@piece(True)
def agag_wall_b(M):
    """A lattice with the light behind it."""
    M.fine = 9; M.floor = .5
    if FAR(): shell(M); return plane(M, 'panegold', [[V(-a,.905,b) for a, b in arch(.50,1.9,7.0,5.2,2)]])
    O = arch(.72,1.7,7.3,5.2,5); niche(M, 'husk', .90, O, .26, .0, 8.2); plane(M, 'panegold', [[V(.8,.66,1.6),V(-.8,.66,1.6),V(-.8,.66,7.3),V(.8,.66,7.3)]]); plinth(M); half = lambda z: next((mix(a[0], b[0], (z-a[1])/max(b[1]-a[1], 1e-6)) for a, b in zip(O, O[1:]) if a[1] <= z <= b[1] and a[0] > 0), 0.)
    Q = []; w = .040
    for s in (-1, 1):
        for i in range(-3, 14):
            z0 = 1.2+i*.52; P = [(x, z0+s*x*1.15) for x in [-.7+1.4*k/8 for k in range(9)]]; P = [(x, z) for x, z in P if 1.72 < z < 7.2 and abs(x) < half(z)-.02]
            if len(P) > 1: (a, b), (c, d) = P[0], P[-1]; Q.append([V(-a,.80+.01*s,b-w*1.5),V(-a,.80+.01*s,b+w*1.5),V(-c,.80+.01*s,d+w*1.5),V(-c,.80+.01*s,d-w*1.5)])
    plane(M, 'stone', [q[::-1] for q in Q]); S = Stone(M, 'stone', 2); S.box((0,.86,1.44), .92, .18, .26, (.86,.15), cham=.03, under=True); S.done()
def skull(M, p, r, yaw=0., near=True):
    """No jaw: nothing here has a mouth."""
    Q = Matrix.Translation(p) @ Matrix.Rotation(yaw, 4, 'Z'); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=5, v_segments=4, radius=1)
    for v in bm.verts: q = v.co; k = .80 if q.z < -.2 else 1.; v.co = Q @ V(q.x*r*.86*k, q.y*r*1.08*(.9 if q.y > 0 and q.z < -.2 else 1), q.z*r*(.92 if q.z > 0 else .72)+r*.55)
    put(M, 'tooth', bm); near and plane(M, 'dusk', [[Q @ V(s*r*.36+cos(a)*r*.24, r*1.06, r*.50+sin(a)*r*.27) for a in [i/6*tau for i in range(6)]][::-1] for s in (-1, 1)])
@piece()
def agag_wall_c(M):
    """The dead of the valley, in shelves: heads, and between them the ends of long bones."""
    M.fine = 9; M.floor = .5; plinth(M); g = random.Random(8); plane(M, 'husk', [[V(1,.90,-.4),V(-1,.90,-.4),V(-1,.90,1.0),V(1,.90,1.0)],[V(1,.90,5.35),V(-1,.90,5.35),V(-1,.90,8.2),V(1,.90,8.2)]]); plane(M, 'dusk', [[V(1,.55,.9),V(-1,.55,.9),V(-1,.55,5.4),V(1,.55,5.4)]]); S = Stone(M, 'stone', 4)
    for i in range(6): S.box((0,.73,1.0+.85*i), 1.0, .19, .13, cham=.02, under=True)
    [S.box((s*.93,.73,1.0), .07, .19, 4.3, cham=.02) for s in (-1, 1)]; S.done()
    for i in range(5):
        z = 1.13+.85*i
        if i in (0,3): [skull(M, (x,.70,z), .30, g.uniform(-.3,.3)) for x in (-.55,.05,.62)]
        else:
            plane(M, 'tooth', [[V(x+(.12 if j else 0)+cos(a)*.115, .86, z+.12+.23*j+sin(a)*.115) for a in [-i/5*tau for i in range(5)]] for k in range(6) for j in range(2) for x in [-.74+.27*k]])
@piece(True)
def agag_cap(M):
    """The coping, and on it a thin leaf of stone, like the teeth of a comb."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'stone', 3)
    if FAR(): S.box((0,0,8.2), 1.0, 1.0, .40, cham=.04)
    else: S.flags(((-1,1,-1,1,8.6),), 8.15, .07, .03, True)
    S.done(); M.lathe('stone', (0,0,0), [(.24,8.55),(.40,9.0),(.02,10.05)], 6 if not FAR() else 4)
@piece()
def agag_post(M):
    """A bundle of three thin shafts in a corner."""
    M.fine = 9; M.floor = .5
    for a in (.5, 2.6, 4.7): x, y = cos(a)*.13, sin(a)*.13; M.lathe('stone', (x,y,0), [(.18,-.4),(.17,.5),(.11,.6),(.09,7.0),(.17,7.35),(.17,8.2)], 5)
def tall(P, k=0.): return [(a+k, b) for a, b in P]
@piece(True)
def agag_door(M):
    """A pointed doorway two tiles wide and one deep. The way through: 2.9 m wide, 5.6 high."""
    M.fine = 9; M.floor = .5; O = arch(1.46,-.1,5.65,3.7,5 if not FAR() else 2); n = len(O); bm = bmesh.new(); v = bm.verts.new; R = []; f = bm.faces.new
    for y, k in ((1.04,.12),(1.0,0.),(-1.0,0.),(-1.04,.12)): R.append([v((x*(1+k/1.46), y, z+k*(z > 3))) for x, z in O])
    for a, b in zip(R, R[1:]): [f((a[i], a[i+1], b[i+1], b[i])) for i in range(n-1)]
    for y, r in ((1.04, R[0]), (-1.04, R[-1])):
        E = [v((2.02 if i < n//2 else -2.02, y, z)) for i, (x, z) in enumerate(O)]; T = [v((2.02,y,8.2)), v((0,y,8.2)), v((-2.02,y,8.2))]; m = n//2
        for i in range(n-1): f((E[i], T[0], T[1], r[m], r[i]) if i == m-1 else (r[m], T[1], T[2], E[i+1], r[i+1]) if i == m else (r[i], E[i], E[i+1], r[i+1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); q = max((f for f in bm.faces if abs(f.normal.y) > .9), key=lambda f: f.calc_area()); q.normal.y*q.calc_center_median().y < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, 'husk', bm, False); S = Stone(M, 'husk', 3); S.flags(((-2.02,2.02,-1.04,1.04,8.6),), 8.2, .07, .03, True)
    if FAR(): return S.done()
    [S.box((s*1.74,0,-.4), .26, 1.12, 1.15, (.24,1.09), cham=.05) for s in (-1, 1)]; S.box((0,0,-.1), 1.46, 1.0, .165, cham=.03); S.done()
    for y in (-1, 1): [M.lathe('stone', (s*1.60,y*1.10,-.1), [(.17,.8),(.12,.9),(.10,3.3),(.17,3.5),(.17,3.72),(.02,3.74)], 7) for s in (-1, 1)]; shut(M, 'dusk', lambda a, b, y=y: (V(-a*y, y*1.045, 6.55+b), V(0,y,0)), .62, .06, .02, 8, 5)
@piece()
def agag_floor_a(M):
    """Pale flags, and where four of them meet a dark lozenge: half of the pattern of every room."""
    M.fine = 9; M.floor = .75; S = Stone(M, 'ash', 2); S.flags(((-1,0,-1,0,.055),(0,1,-1,0,.06),(-1,0,0,1,.06),(0,1,0,1,.055))); S.done(); plane(M, 'dusk', [[V(0,-.34,.066),V(.34,0,.066),V(0,.34,.066),V(-.34,0,.066)]])
@piece(True)
def agag_roof(M):
    """The ceiling, 7.4 to 8.3: from below a coffer, dark in the middle."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'husk', 5); S.flags(((-1,1,-1,1,8.3),), 7.44)
    if FAR(): ceiling(S, 7.4); return S.done()
    v = S.bm.verts.new; R = [[v((x*k, y*k, z)) for x, y in ((-1,-1),(-1,1),(1,1),(1,-1))] for k, z in ((1.,7.44),(.96,7.4),(.80,7.4),(.74,7.62))]
    for a, b in zip(R, R[1:]): [S.bm.faces.new((a[i], a[(i+1)%4], b[(i+1)%4], b[i])) for i in range(4)]
    S.done(); plane(M, 'dusk', [[V(-.76,-.76,7.62),V(-.76,.76,7.62),V(.76,.76,7.62),V(.76,-.76,7.62)]])
@piece()
def agag_roof_gap(M):
    """A lattice in the roof, open to the sky."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'stone', 7); [S.box((x,y,7.4), a, b, .95, cham=.05, under=True) for x, y, a, b in ((-.9,0,.1,1),(.9,0,.1,1),(0,-.9,.8,.1),(0,.9,.8,.1))]; [S.box((o*.38,0,7.7), .035, 1.02, .12, turn=t, cham=.01, under=True) for t in (pi/4, -pi/4) for o in (0,)]; [S.box((x,y,7.7), .035, .6, .12, turn=t, cham=.01, under=True) for x, y, t in ((.42,.42,pi/4),(-.42,-.42,pi/4),(-.42,.42,-pi/4),(.42,-.42,-pi/4))]; S.done()
@piece()
def agag_shaft(M):
    """The light that falls through it, 7.4 m to the floor. It only adds light and has no shadow."""
    M.fine = 9; bm = bmesh.new(); n = 12; R = [[bm.verts.new((cos(a)*r+x, sin(a)*r, z)) for a in [i/n*tau for i in range(n)]] for z, r, x in ((7.5,.72,0),(3.6,.92,.35),(.07,1.10,.70))]
    for a, b in zip(R, R[1:]): [bm.faces.new((b[i], b[(i+1)%n], a[(i+1)%n], a[i])) for i in range(n)]
    put(M, 'gleam', bm)
@piece(True)
def agag_pillar(M):
    """Two thin shafts bound together, 7.4 high."""
    M.fine = 9; M.floor = .5
    if FAR(): return M.cyl('stone', (0,0,-.4), .34, 7.8, seg=6, bevel=0)
    S = Stone(M, 'stone', 4); S.box((0,0,-.4), .62, .62, .85, (.56,.56), cham=.06); S.box((0,0,7.0), .5, .5, .42, (.72,.72), cham=.05, under=True); S.done()
    for s in (-1, 1): M.lathe('stone', (s*.24,s*.10,0), [(.30,.4),(.30,.55),(.20,.70),(.18,2.4),(.155,5.6),(.20,6.4),(.32,6.9),(.32,7.05)], 9)
    [B(M, 'stone', (0,0,z), (.95,.70,.16), rot=(0,0,22), bevel=.03) for z in (2.0,4.6)]
def fall(M, m, x0, x1, y, z0, z1, seed=0, wave=.09, n=14, k=6, torn=.35, inner=None):
    """A cloth that hangs from a rod, in folds that open towards the ground."""
    g = random.Random(seed); ph = g.uniform(0,6); L = z0-z1; f = lambda u, v: V(mix(x0,x1,u)*(1-.05*sin(v*pi)), y+wave*sin(u*(x1-x0)*7+ph)*(.45+.55*v)+.06*sin(u*5+v*4+ph)*v, z0-v*(L-torn*abs(sin(u*6.1+ph))**2*ease(.5,1,v))); drape(M, f, [i/n for i in range(n+1)], [j/k for j in range(k+1)], m, inner or (m if isinstance(m, str) else 'lilac'), (0,1,0), .012); return f
def rod(M, w, z): M.tube('gild', [(-w,0,z),(w,0,z)], .045, 6); [M.ball('gild', (s*w,0,z), .10, (1,1,1), 8) for s in (-1, 1)]
VW, VZ = 1.62, 5.05
@piece()
def agag_veil(M):
    """Whole: 3.2 m wide, 5.05 high, for a doorway or a hall. Its rod stays when it is cut. Pivot: on the floor under the middle of it."""
    M.fine = 9; M.floor = .7; rod(M, VW+.06, VZ); m = lambda i, j: 'house' if j >= 6 or i in (0,13) else 'lilac'; fall(M, m, -VW, VW, 0, VZ, .12, 2, wave=.17, k=8, torn=.22)
@piece()
def agag_veil_cut(M):
    """Cut through at the height of a breast: rags from the rod, and the rest of it on the floor."""
    M.fine = 9; M.floor = .7; rod(M, VW+.06, VZ); f = lambda u, v: V(mix(-VW,VW,u), .09*sin(u*23)*(.45+.55*v), VZ-v*(1.0+2.6*abs(sin(u*9.3+.6))**3+.5*u)); drape(M, f, [i/18 for i in range(19)], [j/4 for j in range(5)], lambda i, j: 'house' if i in (0,17) else 'lilac', 'lilac', (0,1,0), .012)
    g = lambda u, v: V(mix(-1.5,1.4,u)+.15*sin(v*5), mix(-.45,.75,v)+.18*sin(u*6), .085+.14*abs(sin(u*8+v*4))*sin(v*pi)*sin(u*pi)); drape(M, g, [i/14 for i in range(15)], [j/6 for j in range(7)], lambda i, j: 'house' if j in (0,5) else 'lilac', 'lilac', (0,0,1), .012)
@piece()
def agag_veil_burnt(M):
    """Burnt away: a charred fringe on the rod, ashes under it."""
    M.fine = 9; M.floor = .7; rod(M, VW+.06, VZ); f = lambda u, v: V(mix(-VW,VW,u), .07*sin(u*23)*(.45+.55*v), VZ-v*(.25+.75*abs(sin(u*11.3+.6))**2)); drape(M, f, [i/16 for i in range(17)], [0,.5,1], 'pit', 'pit', (0,1,0), .012); [cobble(M, 'pit', (x,y,.05), r, i, (1.3,.9,.22), 1) for i, (x, y, r) in enumerate(((-.9,.1,.30),(-.2,-.15,.38),(.6,.12,.34),(1.2,-.05,.2)))]
@piece()
def agag_swag(M):
    """Cloth under the ceiling from wall to wall, one tile of it. It lies along x and sags across."""
    M.fine = 9; M.floor = .65; f = lambda u, v: V(mix(-1,1,u), mix(-1,1,v), 7.36-1.25*sin(v*pi)**.8-.05*sin(v*21)); drape(M, f, [0,.5,1], [i/8 for i in range(9)], lambda i, j: 'house' if j in (0,7) else 'lilac', 'lilac', (0,0,-1), .012)
@piece()
def agag_drop(M):
    """A cloth down the whole of a wall, with their sign."""
    M.fine = 9; M.floor = .6; M.tube('gild', [(-.92,1.06,7.75),(.92,1.06,7.75)], .05, 6); fall(M, 'house', -.80, .80, 1.10, 7.75, 1.0, 5, .06, 10, 7, .7); shut(M, 'lilac', lambda a, b: (V(-a,1.23,5.3+b), V(0,1,0)), .56, .06, .02, 9, 5)
@piece(True)
def agag_tower(M):
    """A minaret 17.4 m high with a veil over its head. It stands on a tile of its own or on a corner of the wall. From the field they are women who do not turn round."""
    M.fine = 9; M.floor = .5; far = FAR(); n = 6 if far else 10; K = [(1.02,-.4),(1.0,1.0),(.84,1.15),(.72,8.4),(.92,8.65),(.92,9.0),(.66,9.2),(.56,13.0),(.80,13.3),(.80,13.6),(.44,13.8),(.42,15.0)]; M.lathe('stone', (0,0,0), K if not far else [K[i] for i in (0,3,4,6,7,11)], n)
    if not far:
        for i in range(5): a = i/5*tau; B(M, 'dusk', (cos(a)*.60,sin(a)*.60,10.2), (.16,.26,1.9), rot=(0,0,math.degrees(a)), bevel=0)
    m = 10 if far else 26; k = 5 if far else 11
    def veil(u, v):   # the crown of a head, shoulders, and folds that go down one side
        a = u*tau; t = v; r = .72*sin(min(t/.24,1)*pi/2)+.40*ease(.24,.55,t)+.34*max(0,t-.5); z = 17.4-1.35*(1-cos(min(t/.24,1)*pi/2))-5.6*max(0,t-.24); fold = 1+(.13*sin(a*9)+.05*sin(a*4+1))*ease(.2,.7,t)*(not far); z -= .9*ease(.6,1,t)*(sin(a)+.6*abs(sin(a*4.5))); return V(cos(a)*r*fold, sin(a)*r*fold*1.05, z)
    drape(M, veil, [i/m for i in range(m)]+[1.], [.004]+[j/k for j in range(1, k+1)], lambda i, j: 'house' if j < k-1 or far else 'lilac', 'house', (0,1,0) if normal(veil,.25,.5).y > 0 else (0,1,0), .02)
    if not far: ring_(M, 'gild', (0,0,15.72), (0,0,1), .80, .06, 18, 5)
@piece()
def agag_mast(M):
    """A thin pole of 9 m under the open sky, that lines go from."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'stone', 4); S.box((0,0,-.4), .48, .48, .85, (.40,.40), cham=.06); S.done(); M.lathe('stone', (0,0,0), [(.24,.4),(.17,.7),(.13,8.3),(.20,8.5),(.20,8.65),(.05,8.8),(.02,9.6)], 8); [ring_(M, 'gild', (0,0,z), (0,0,1), .19, .04, 10, 5) for z in (2.2,8.1)]
@piece()
def agag_line(M):
    """A line of small veils from mast to mast, 12 m along x, at 8.1 m, hanging down to 4.2."""
    M.fine = 9; M.floor = .7; z = lambda x: 8.1-1.1*(1-(x/6)**2); M.tube('gild', [(x,0,z(x)) for x in [-6+i for i in range(13)]], .03, 4)
    for i in range(7): x = -4.8+1.6*i; h = z(x)-.05; fall(M, 'house' if i % 2 else 'lilac', x-.62, x+.62, 0, h, h-(2.2+.7*((i*3) % 4)/3), i, .07, 7, 4, .5)
@piece()
def agag_lamp(M):
    """A bowl of gold on an arm from the wall. The fire: .40 m before the middle of the tile's wall side, 3.05 high."""
    M.fine = 9; M.floor = .5; B(M, 'dusk', (0,-1.08,2.9), (.22,.12,1.2), bevel=.02); M.tube('gild', [V(0,-1.05,3.9),V(0,-.7,4.25),V(0,-.38,4.1)], .04, 6); [M.tube('gild', [V(0,-.38,4.1),V(cos(a)*.30,-.38+sin(a)*.30,2.98)], .014, 4) for a in (.5,2.6,4.7)]; M.lathe('gild', (0,-.38,2.62), [(.001,0),(.14,.02),(.30,.18),(.36,.36),(.32,.36),(.24,.22),(.001,.16)], 12)
@piece()
def agag_censer(M):
    """In the courts: a bowl on three thin legs. The fire: 2.35 high."""
    M.fine = 9; M.floor = .45; M.lathe('gild', (0,0,0), [(.02,1.62),(.30,1.66),(.62,1.92),(.74,2.24),(.80,2.30),(.72,2.32),(.60,2.10),(.02,2.05)], 14); [M.tube('stone', [V(cos(a)*.92,sin(a)*.92,-.1),V(cos(a)*.42,sin(a)*.42,1.0),V(cos(a)*.70,sin(a)*.70,2.1)], .07, 6, .05) for a in (.5,2.6,4.7)]; ring_(M, 'gild', (0,0,1.0), (0,0,1), .42, .04, 12, 5)
@piece()
def agag_heap(M):
    """A heap of bones as high as a breast, 3.4 m wide. One climbs over it."""
    M.fine = 9; M.floor = .5; g = random.Random(12); cobble(M, 'tooth', (0,0,-.15), 1.32, 5, (1.2,1.05,.72), 2)
    for i in range(16): a = i*2.4; r = 1.5*math.sqrt((i+.5)/16); z = .78*(1-(r/1.75)**2)+.02; p = V(cos(a)*r*1.12, sin(a)*r, z); d = V(g.uniform(-1,1), g.uniform(-1,1), g.uniform(-.2,.35)).normalized(); l = g.uniform(.5,.95); M.tube('tooth', [p-d*l/2+V(0,0,.06), p+d*l/2+V(0,0,.06)], .05, 5); [M.ball('tooth', p+d*l*e/2+V(0,0,.06), .085, seg=6) for e in (-1, 1)]
    for i in range(9): a = i*2.4+1; r = 1.25*math.sqrt((i+.2)/9); skull(M, (cos(a)*r*1.1, sin(a)*r, .80*(1-(r/1.7)**2)+.02), .20, a-pi/2+g.uniform(-.7,.7))
@piece()
def agag_screen(M):
    """A lattice that stands in the way, 2.6 m wide and 2.7 high: one is seen through it, and not struck."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'stone', 4); S.box((0,0,-.1), 1.36, .24, .40, cham=.04); [S.box((s*1.24,0,.3), .10, .12, 2.35, cham=.03) for s in (-1,1)]; S.box((0,0,2.55), 1.36, .15, .18, cham=.03, under=True); S.done(); bm = bmesh.new(); w = .03
    for s in (-1, 1):
        for i in range(-3, 6):
            P = [(x, .3+i*.58+s*(x+1.14)*1.0+(0 if s > 0 else 2.28)) for x in [-1.14+2.28*k/14 for k in range(15)]]; P = [q for q in P if .28 < q[1] < 2.58]
            if len(P) > 1:
                (a, b), (c, d) = P[0], P[-1]; q = [[bm.verts.new((x, y, z)) for x, z in ((a,b-w),(a,b+w),(c,d+w),(c,d-w))] for y in (-.035, .035)]; bm.faces.new(q[0][::-1]); bm.faces.new(q[1]); [bm.faces.new((q[0][j], q[0][(j+1)%4], q[1][(j+1)%4], q[1][j])) for j in range(4)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, 'gild', bm, False)
@piece()
def agag_couch(M):
    """Where he lies: a couch under a veil of his own, on three steps. Its back to -y, 4.4 by 4 m, 6.4 high."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'stone', 3); [S.box((0,-.1*i,-.1+.24*i), 2.2-.32*i, 2.0-.32*i, .30, cham=.04) for i in range(3)]; S.done(); z = .68
    B(M, 'gild', (0,-.35,z), (2.3,1.15,.22), bevel=.05); B(M, 'house', (0,-.35,z+.2), (2.2,1.05,.26), bevel=.10); [M.tube('gild', [V(s*1.12,-.35,z+.1),V(s*1.45,-.35,z+.55),V(s*1.25,-.35,z+1.0),V(s*1.10,-.35,z+.8)], .07, 6) for s in (-1, 1)]; [M.ball('lilac', (x,-.55,z+.62), .34, (1.1,.6,.62), 10, rot=(20,0,0)) for x in (-.70,.10,.72)]
    for s in (-1, 1): M.lathe('gild', (s*1.45,-1.25,z-.1), [(.10,0),(.06,.15),(.05,5.2),(.10,5.3),(.02,5.6)], 7)
    C = V(0,-1.25,z+5.35); M.tube('gild', [V(-1.45,-1.25,z+5.1),V(1.45,-1.25,z+5.1)], .05, 6); fall(M, 'lilac', -1.42, 1.42, -1.22, z+5.1, z+.25, 3, .08, 14, 6, .1)
    for s in (-1, 1): f = lambda u, v, s=s: V(s*(.30+1.55*v+.35*u*(1-v)), -1.25+1.5*v*(.4+.6*u)+.06*sin(u*13), mix(z+5.75, z+5.15-3.9*v-.8*sin(v*pi), v)); drape(M, f, [i/7 for i in range(8)], [j/7 for j in range(8)], 'house', 'house', (-s,0,.3), .012)
@piece()
def agag_leaf(M):
    """The inner gate: thin bars like a comb, a veil of iron links behind them. It sinks into the ground, 5.6 m."""
    M.fine = 9; M.floor = .5
    for i in range(9): x = -1.32+.33*i; h = 5.35-1.9*(abs(x)/1.46)**2.2; M.tube('dark', [V(x,0,-.1),V(x,0,h)], .055, 5); M.lathe('gild', (x,0,h), [(.001,-.05),(.10,.02),(.001,.32)], 6)
    for z in (.5,1.6,3.2): B(M, 'dark', (0,0,z), (2.86,.16,.16), bevel=.03)
    shut(M, 'gild', lambda a, b: (V(-a,.12,2.5+b), V(0,1,0)), .75, .07, .03, 9, 5); shut(M, 'gild', lambda a, b: (V(a,-.12,2.5+b), V(0,-1,0)), .75, .07, .03, 9, 5)
@piece(True)
def agag_gate(M):
    """Before the gate: a narrow porch 13 m high, its curtains drawn aside as before a bed. The way through is 3.6 m wide."""
    M.fine = 9; M.floor = .5; far = FAR(); q = 9 if not far else 5
    for s in (-1, 1):
        for y in (-.55, .55): M.lathe('stone', (s*2.35,y,0), [(.42,-.4),(.42,.5),(.26,.7),(.22,8.6),(.34,8.9),(.34,9.2),(.22,9.4),(.05,11.6)] if not far else [(.40,-.4),(.24,8.9),(.05,11.6)], q)
        f = lambda u, v, s=s: V(s*mix(2.25, .10+1.95*ease(0,.55,v)**.7-.25*ease(.6,1,v), u), .55+.10*sin(u*17)*(.3+v), mix(10.9-1.9*u**2*0-abs(u)*0, .5, v)-(1-u)*2.0*(1-v)); n = 9 if not far else 3; drape(M, f, [i/n for i in range(n+1)], [0,.1,.25,.4,.52,.62,.8,1] if not far else [0,.3,.6,1], 'house', 'lilac', (0,1,0), .02)
        if not far: ring_(M, 'gild', (s*2.12,.55,4.7), (0,0,1), .30, .05, 12, 5)
    P = [V(-2.35,0,9.0),V(-1.5,0,10.6),V(-.6,0,12.0),V(0,0,13.2),V(.6,0,12.0),V(1.5,0,10.6),V(2.35,0,9.0)]
    for y in (-.55, .55): M.tube('stone', [p+V(0,y,0) for p in P], .20, 6 if not far else 4)
    skull(M, V(0,.70,11.0), .75, 0., not far); shut(M, 'dusk', lambda a, b: (V(-a,.80,9.9+b), V(0,1,0)), .8, .09, .03, 9, 5) if not far else None
