"""The hunter's lodge: the keep of Nimrod, a mighty hunter before the LORD (Genesis 10:9). python3 tools/blender/keeps.py 'nimrod_*'
Logs, hides and antlers: long houses under steep thatch, a crown of antlers on every gable. Walls 6.4 m high, ledges at 2.4, doorways 3.3 m wide and 4.6 high.
What carries is `iris`, boards are `leather`, thatch `tawny`, hides `fawn` and `russet`, antlers `tooth`. The roof is laid by _hall in tools/keep.gd: roof, rafter, gable, tie and ridge are stretched to fit there."""
from keeps import *
LE = 2.4
FOLD.update(nimrod_wall_a=dict(dusk='iris', leather='iris'), nimrod_post=dict(tawny='iris'), nimrod_brace=dict(tawny='iris', leather='iris'), nimrod_wall_c=dict(russet='fawn', iris='leather'), nimrod_wall_d=dict(iris='leather', dusk='leather'), nimrod_torch=dict(tawny='iris', dark='iris', pit='iris'), nimrod_pillar=dict(tawny='iris', leather='iris', house='iris'), nimrod_stair=dict(iris='leather'),
    nimrod_ledge=dict(dusk='iris', iris='leather', russet='fawn'), nimrod_cap=dict(leather='iris'), nimrod_floor_c=dict(tawny='fawn'), nimrod_fire=dict(iris='ash', tawny='ash', pit='ash'), nimrod_door=dict(leather='iris', tawny='iris'), nimrod_gate=dict(tawny='iris', dusk='iris', fawn='house'), nimrod_leaf=dict(leather='iris'), nimrod_ridge=dict(iris='tawny'),
    nimrod_crown=dict(iris='tooth', tawny='tooth'), nimrod_tower=dict(leather='iris', tawny='iris', russet='fawn', tooth='house'), nimrod_mantlet=dict(leather='iris', tawny='iris', russet='fawn', house='iris'), nimrod_shutter=dict(leather='iris'), nimrod_hides=dict(tawny='iris', russet='fawn'), nimrod_cage=dict(leather='iris'), nimrod_quarry=dict(tawny='russet', tooth='russet', fawn='russet'))
def log(M, a, b, r, m='iris', seg=7, seed=0, r1=None, cut='tawny'):
    """A trunk without its bark, its ends pale where the axe went through."""
    a, b = Vector(a), Vector(b); d = (b-a).normalized(); x = side(d); y = d.cross(x); r1 = r1 or r*.94; bm = bmesh.new(); ring = lambda p, q: [bm.verts.new(p+(x*cos(i/seg*tau+seed)+y*sin(i/seg*tau+seed))*q*(1+.05*noise.noise(V(i*1.7, seed*3.1, p.length*.4)))) for i in range(seg)]
    P = [ring(a, r), ring((a+b)/2+x*r*.10*sin(seed*5), (r+r1)/2), ring(b, r1)]
    for p, q in zip(P, P[1:]): [bm.faces.new((p[i], p[(i+1)%seg], q[(i+1)%seg], q[i])) for i in range(seg)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm)
    if cut:
        bm = bmesh.new(); [bm.faces.new([bm.verts.new(p+(x*cos(i/seg*tau+seed)+y*sin(i/seg*tau+seed))*q+d*e*.004) for i in range(seg)][::int(e)]) for p, q, e in ((a, r, -1), (b, r1, 1))]; put(M, cut, bm, False)
def lash(M, c, r, axis=(0,0,1), h=.22): wound(M, 'tawny', c, r, h, 3, 8, axis)
def antler(M, p, s, k=1., lean=0., yaw=0., m='tooth', seg=6, tines=5):
    """One branch of an antler: out, up and over, its points on the upper side. s: to which side."""
    Q = Matrix.Translation(p) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(lean, 4, 'X'); f = lambda t: Q @ V(s*k*(1.55*sin(t*2.0)), k*(.25*sin(t*3)), k*(2.05*t**1.15+.10)); n = 8 if seg > 4 else 4; M.tube(m, [f(i/n) for i in range(n+1)], .115*k, seg, .025*k)
    for i in range(tines):
        t = .16+.68*i/(tines-1); o = f(t); l = k*(.80-.32*abs(t-.4)); d = V(-s*.55+s*.9*t, .35*(1 if i % 2 else -.3), .85); d = (Q.to_3x3() @ d).normalized(); e = (Q.to_3x3() @ V(s*.9,.2,.1)); M.tube(m, [o, o+e*l*.38+d*l*.35, o+e*l*.42+d*l], .070*k, max(4, seg-1), .010*k)
def sill(M):
    """The beam at the foot of a wall. It reaches out over the edge of the tile: the boards stand back, and between them and the floor one saw the grass."""
    plane(M, 'iris', [[V(1,1.03,-.3),V(-1,1.03,-.3),V(-1,1.03,.15),V(1,1.03,.15)],[V(1,1.03,.15),V(-1,1.03,.15),V(-1,.6,.19),V(1,.6,.19)]])
@piece(True)
def nimrod_wall_a(M):
    """Four trunks side by side, bound twice."""
    M.fine = 9; M.floor = .45; n = 4 if not FAR() else 2; q = 5 if not FAR() else 2; bm = bmesh.new(); r = 1/n
    for i in range(n):   # only the half that is seen
        x = -1+(2*i+1)*r; o = .025*((i*3) % 4)/3; R = [[bm.verts.new((x+cos(k/q*pi)*r*1.02, .66+o+sin(k/q*pi)*r*1.05, z)) for k in range(q+1)] for z in (-.4, 3.0+.4*(i % 2), 6.4)]; [bm.faces.new((u[k], u[k+1], w[k+1], w[k])) for u, w in zip(R, R[1:]) for k in range(q)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); bm.faces.ensure_lookup_table(); [f.normal_flip() for f in bm.faces if f.normal.y < 0]; put(M, 'iris', bm); plane(M, 'iris', [[V(1,.64,-.4),V(-1,.64,-.4),V(-1,.64,6.4),V(1,.64,6.4)]])
    if not FAR(): sill(M); [B(M, 'iris', (0,.94,z), (2.0,.10,.20), bevel=0) for z in (1.5,4.4)]
@piece()
def nimrod_wall_b(M):
    """Boards that lie, behind two posts."""
    M.fine = 9; M.floor = .5; sill(M); S = Stone(M, 'leather', 2); z = -.35
    for i in range(9): h = (.78,.70,.82,.74,.76,.80,.72,.78,.72)[i]; S.face(-1, 1, z, min(z+h,6.4), .76+.05*(i % 2), .035, .12, .008, 0, 0); z += h-.005
    S.done(); [log(M, (x,.86,-.4), (x,.86,6.4), .15, 'iris', 7, x+3, None, None) for x in (-.72,)]; log(M, (.72,.90,.2), (-.70,.90,5.9), .11, 'iris', 6, 2, None, None)
def pelt(M, m, c, w, h, y, seed=1, th=.03):
    """A hide stretched flat, its middle at c: four legs, a neck, a tail. Its hair side is towards +y."""
    n = 28; bm = bmesh.new(); O = []
    for i in range(n): a = i/n*tau; k = .78+.30*abs(cos(a*2))**2.4*(1 if abs(cos(a)) > .2 else .4)+.10*(abs(sin(a)) > .97)+.05*sin(a*7+seed); O.append((cos(a)*w*k, sin(a)*h*k))
    v = bm.verts.new; mid = v((c[0], y+.05, c[1])); I = [v((c[0]-x*.72, y+.04, c[1]+z*.72)) for x, z in O]; R = [v((c[0]-x, y+.015*(i % 2), c[1]+z)) for i, (x, z) in enumerate(O)]; B = [v((c[0]-x*.98, y-th, c[1]+z*.98)) for x, z in O]
    for i in range(n): j = (i+1) % n; bm.faces.new((mid, I[i], I[j])); bm.faces.new((I[i], R[i], R[j], I[j])); bm.faces.new((R[i], B[i], B[j], R[j]))
    put(M, m, bm); return O
@piece()
def nimrod_wall_c(M):
    """The same with a hide drying on it."""
    M.fine = 9; M.floor = .5; sill(M); S = Stone(M, 'leather', 7); z = -.35
    for i in range(9): h = (.78,.70,.82,.74,.76,.80,.72,.78,.72)[i]; S.face(-1, 1, z, min(z+h,6.4), .76+.05*(i % 2), .035, .12, .008, 0, 0); z += h-.005
    S.done(); O = pelt(M, 'fawn', (0,2.75), .78, 1.25, .92); pelt(M, 'russet', (0,2.75), .30, .55, .955)
    F = [(-.92,1.25),(.92,1.25),(.92,4.3),(-.92,4.3)]; [log(M, (a,.95,b), (c,.95,d), .055, 'iris', 5, 1, None, None) for (a,b),(c,d) in zip(F, F[1:]+F[:1])]
    for i in range(2, 28, 5): x, z = O[i]; k = max(abs(x)/.92, abs(z)/1.52); M.tube('iris', [V(-x,.95,2.75+z), V(-x/k,.97,2.75+z/k)], .014, 4)
@piece()
def nimrod_wall_d(M):
    """What he shot, by its crown: antlers on a board of wood."""
    M.fine = 9; M.floor = .5; sill(M); S = Stone(M, 'leather', 7); z = -.35
    for i in range(9): h = (.78,.70,.82,.74,.76,.80,.72,.78,.72)[i]; S.face(-1, 1, z, min(z+h,6.4), .76+.05*(i % 2), .035, .12, .008, 0, 0); z += h-.005
    S.done(); trophy(M, V(0,.86,2.7), .52)
def trophy(M, p, k): M.lathe('iris', p, [(.001,.10),(.62*k,.08),(.70*k,.02),(.70*k,-.02)], 9, rot=(-90,0,0)); hew(M, 'tooth', [(p+V(0,.10,.45*k),V(.26*k,0,0),V(0,.16*k,0)),(p+V(0,.36*k,.10*k),V(.22*k,0,0),V(0,.20*k,0)),(p+V(0,.62*k,-.50*k),V(.10*k,0,0),V(0,.09*k,0))], 1, .02, .07); [M.ball('dusk', p+V(s*.20*k,.42*k,.20*k), .085*k, (1,1,1), 6) for s in (-1,1)]; [antler(M, p+V(s*.14*k,.16,.50*k), s, k*1.05, -.25, seg=5, tines=4) for s in (-1, 1)]
@piece(True)
def nimrod_cap(M):
    """Under the open sky the trunks go on and end in points."""
    M.fine = 9; M.floor = .55; n = 4 if not FAR() else 2
    for i in range(n):
        for j in ((0,3) if not FAR() else (0,1)):
            for x, y in ((-1+(i+.5)*2/n, -1+(j+.5)*2/n),): M.lathe('iris' if (i+j) % 2 else 'leather', (x,y*.96,6.3), [(1/n*1.0,0),(1/n*.98,.30+.12*((i*3+j) % 3)),(.03,.95+.14*((i*3+j) % 3))], 7 if not FAR() else 4)
    if not FAR(): S = Stone(M, 'leather', 3); S.box((0,0,6.25), 1.0, .52, .17, cham=.03); S.done()
@piece()
def nimrod_plate(M):
    """Where a roof covers it: the timber that the rafters stand on, along x."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'iris', 3); S.box((0,0,6.15), 1.0, .92, .42, cham=.05, under=True); S.done()
@piece(True)
def nimrod_post(M):
    """A whole trunk with a fork, 6.6 high: in corners, and as a pillar under the sky."""
    M.fine = 9; M.floor = .45; log(M, (0,0,-.4), (0,0,6.9), .27, 'iris', 8 if not FAR() else 5, 2, .24); 
@piece(True)
def nimrod_brace(M):
    """What leans on the outside, 9 m: two crossed trunks, tied where they meet."""
    M.fine = 9; M.floor = .5; q = 6 if not FAR() else 4; log(M, (-.75,1.75,-.4), (.55,.55,8.6), .17, 'leather', q, 1, .12); log(M, (.75,1.75,-.4), (-.55,.60,9.1), .17, 'iris', q, 4, .12)
    if not FAR(): lash(M, (0,1.08,5.0), .26, (0,-.13,1), .34)
@piece(True)
def nimrod_door(M):
    """Two trunks and a third across. The way through: 3.3 m wide, 4.6 high."""
    M.fine = 9; M.floor = .5; q = 8 if not FAR() else 5
    for s in (-1, 1):
        for y in (-.86,.86): log(M, (s*1.88,y,-.4), (s*1.88,y,5.2), .26, 'iris', q, s+y, .23)
        B(M, 'leather', (s*1.86,0,-.4), (.30,1.5,5.4), bevel=0)
    for y in (-.86,.86): log(M, (-2.35,y,4.90), (2.35,y,4.90), .29, 'iris', q, 5+y, .27)
    S = Stone(M, 'leather', 4); S.box((0,0,5.1), 2.02, .92, 1.2, cham=.04, under=True); S.done()
    if FAR(): return
    [lash(M, (s*1.88,y,4.86), .33, (0,0,1), .4) for s in (-1,1) for y in (-.86,.86)]
    S = Stone(M, 'leather', 6); S.box((0,0,-.1), 1.72, 1.0, .165, cham=.03); S.done()
@piece()
def nimrod_floor_a(M):
    """Boards, all of them from west to east."""
    M.fine = 9; M.floor = .75; S = Stone(M, 'leather', 2); S.flags(((-1,1,-1,-.36,.055),(-1,1,-.36,.32,.06),(-1,1,.32,1,.05))); S.done()
def straw(M, n, R, seed, z=.065, k=1.):
    g = random.Random(seed); bm = bmesh.new()
    for i in range(n): a = i*2.4; r = R*math.sqrt((i+.5)/n); t = g.uniform(0,pi); l = g.uniform(.16,.34)*k; d = V(cos(t),sin(t),0)*l; w = V(-sin(t),cos(t),0)*.022*k; c = V(cos(a)*r,sin(a)*r,z+.03*g.random()); e = V(0,0,g.uniform(0,.05)); bm.faces.new([bm.verts.new(p) for p in (c-d-w,c-d+w,c+d+w+e,c+d-w+e)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); [f.normal_flip() for f in bm.faces if f.normal.z < 0]; put(M, 'tawny', bm, False)
@piece()
def nimrod_floor_c(M):
    """The yards: earth trodden hard. Its edges fit however it is turned."""
    M.fine = 9; M.floor = .8; n = 4; bm = bmesh.new(); G = [[bm.verts.new((-1+2*i/n, -1+2*j/n, .05+(.035*noise.noise(V(i*1.3,j*1.7,4)) if 0 < i < n and 0 < j < n else 0))) for j in range(n+1)] for i in range(n+1)]; [bm.faces.new((G[i][j], G[i+1][j], G[i+1][j+1], G[i][j+1])) for i in range(n) for j in range(n)]; put(M, 'fawn', bm); straw(M, 7, .9, 8, .085, .8)
@piece(True)
def nimrod_roof(M):
    """Thatch on boards, one stretch of slope: x runs downhill, its upper side at 0."""
    M.fine = 9; M.floor = .7; bm = bmesh.new(); n = 1 if FAR() else 2; W = 1 if FAR() else 4
    for i in range(n):
        x0, x1 = -1+2*i/n, -1+2*(i+1)/n; T = []
        for x, z, k in ((x0,-.12,0),(x1+(.06 if not FAR() else 0),.02,1),(x1,-.12,1)): T.append([bm.verts.new((x+(k*.09*(((j*5+i*3) % 4)/3-.5) if 0 < j < W else 0), -1+2*j/W, z)) for j in range(W+1)])
        for a, b in zip(T, T[1:]): [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for j in range(W)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); bm.faces[0].normal.z < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, 'tawny', bm, False)
    plane(M, 'leather', [[V(-1,1,-.24),V(1,1,-.24),V(1,-1,-.24),V(-1,-1,-.24)]])
@piece()
def nimrod_rafter(M):
    """Under it. x from -.5 to .5 is stretched from the ridge to the eave, and from wall to wall as a tie."""
    M.fine = 9; M.floor = .6; B(M, 'iris', (0,0,-.56), (1.0,.24,.30), bevel=0)
@piece(True)
def nimrod_gable(M):
    """The triangle at the end of a hall: 2 wide and 1 high, stretched to fit. Its boards stand."""
    M.fine = 9; M.floor = .6; n = 12 if not FAR() else 2
    for y, s in ((.14,1),(-.14,-1)):
        Q = []
        for i in range(n): a, b = -1+2*i/n, -1+2*(i+1)/n; o = y+s*.05*(i % 2); q = [V(a,o,-.05),V(b,o,-.05),V(b,o,1-abs(b)),V(a,o,1-abs(a))]; Q.append(q[::-1] if s > 0 else q)
        plane(M, 'leather', [[p for k, p in enumerate(q) if k == 0 or (p-q[k-1]).length > 1e-4 and not (k == 3 and (p-q[0]).length < .06)] for q in Q])
@piece()
def nimrod_ridge(M):
    """A roll of thatch over the ridge, 2 m along x."""
    M.fine = 9; M.floor = .65; bm = bmesh.new(); A = [(-.62,-.36),(-.40,-.02),(0,.17),(.40,-.02),(.62,-.36)]; R = [[bm.verts.new((x, y, z)) for y, z in A] for x in (-1, 1)]; [bm.faces.new((R[0][k], R[0][k+1], R[1][k+1], R[1][k])) for k in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); bm.faces[0].normal.z < 0 and bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); put(M, 'tawny', bm)
@piece(True)
def nimrod_crown(M):
    """On the end of a great ridge: antlers 7 m from tip to tip. They are the outline of the lodge."""
    M.fine = 9; M.floor = .5; q = 7 if not FAR() else 4; [antler(M, V(s*.18,.15,-.5), s, 2.1, -.06, 0, 'tooth', q, 6 if not FAR() else 4) for s in (-1, 1)]; log(M, (0,.1,-1.4), (0,.1,.35), .26, 'iris', q, 1)
@piece(True)
def nimrod_pillar(M):
    """A trunk with the stumps of its boughs, 5.9 high, and struts that go up to the tie."""
    M.fine = 9; M.floor = .5; log(M, (0,0,-.4), (0,0,5.75), .40, 'iris', 9 if not FAR() else 5, 3, .33)
    if FAR(): return
    [log(M, (s*.25,0,3.9), (s*1.35,0,5.65), .13, 'iris', 6, s, None, None) for s in (-1, 1)]; [lash(M, (0,0,z), .42, (0,0,1), .3) for z in (1.6,3.9)]; S = Stone(M, 'leather', 4); S.box((0,0,-.1), .62, .62, .32, cham=.05); S.done(); ring_(M, 'house', (0,0,2.6), (0,0,1), .39, .09, 9, 5)
@piece()
def nimrod_ledge(M):
    """One tile of a ledge: boards at 2.4, on logs, and hides on its edge as high as a breast. It looks to +y."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'leather', 2); S.flags(((-1,1,-1,-.3,2.4),(-1,1,-.3,.34,2.41),(-1,1,.34,1.02,2.4)), 2.24, .06, .025); S.bm.faces.new([S.bm.verts.new(p) for p in ((-1,-1,2.24),(-1,1.02,2.24),(1,1.02,2.24),(1,-1,2.24))]); S.done()
    plane(M, 'dusk', [[V(1,.55,-.1),V(-1,.55,-.1),V(-1,.55,2.3),V(1,.55,2.3)]]); [log(M, (x,.82,-.4), (x,.82,2.24), .15, 'iris', 7, x+2, None, None) for x in (-.8,-.27,.27,.8)]; log(M, (-1,.92,2.12), (1,.92,2.12), .15, 'iris', 7, 1, None, None)
    [log(M, (x,.94,2.3), (x,.94,3.38), .06, 'iris', 5, x, None, None) for x in (-.9,.0,.9)]; log(M, (-1,.94,3.3), (1,.94,3.3), .05, 'iris', 5, 2, None, None)
    f = lambda u, v: V(mix(-.86,.86,u), 1.00+.05*sin(u*9)*v, 3.32-v*(.98+.14*abs(sin(u*7+.4)))); drape(M, f, [i/8 for i in range(9)], [0,.4,.8,1], lambda i, j: 'russet' if i in (3,4) else 'fawn', 'fawn', (0,1,0), .025)
@piece()
def nimrod_stair(M):
    """Up to a ledge: eight steps over 4 m, from y -2 at the floor to y 2 at 2.4. Its middle is between its two tiles."""
    M.fine = 9; M.floor = .5; n = 8
    for i in range(n): y = -2+4*(i+.5)/n; z = LE*(i+1)/n; S = Stone(M, 'leather', i+2); S.box((0,y,z-.16), .86, .29, .16, cham=.025, under=True); S.done()
    for s in (-1, 1): M.tube('iris', [V(s*.92,-2.1,-.05),V(s*.92,2.0,LE-.05)], .15, 6); [log(M, (s*.95,y,-.3), (s*.95,y,LE*(y+2)/4+.95), .06, 'iris', 5, y, None, None) for y in (-1.7,.1,1.9)]; M.tube('iris', [V(s*.95,-1.75,1.05),V(s*.95,1.95,LE+.93)], .05, 5)
@piece()
def nimrod_shutter(M):
    """The leaf of a shutter, 1.5 wide and 1.3 high. It turns about its upper edge, the origin, and hangs down on the wall that is behind it (+y looks into the room)."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'iris', 3); [S.box((-.56+.375*i,.05,-1.32), .18, .05, 1.30, cham=.02, under=True) for i in range(4)]; S.done(); [B(M, 'leather', (0,.13,z), (1.5,.07,.13), bevel=.015) for z in (-.30,-1.10)]; [M.tube('iris', [V(s*.5-.12,.05,.0),V(s*.5+.12,.05,.0)], .06, 6) for s in (-1,1)]
@piece()
def nimrod_hatch(M):
    """What the shutter shuts: a hole in the wall, its lower edge at 3.0, its upper at 4.3. The shutter's origin: 1.00 before the middle of the tile of that wall, 4.34 high."""
    M.fine = 9; M.floor = .5; plane(M, 'dusk', [[V(.72,.93,3.0),V(-.72,.93,3.0),V(-.72,.93,4.3),V(.72,.93,4.3)]]); [B(M, 'iris', (0,.93,z), (1.9,.20,.18), bevel=.02) for z in (2.84,4.28)]; [B(M, 'iris', (s*.80,.93,2.9), (.17,.18,1.5), bevel=.02) for s in (-1,1)]
@piece()
def nimrod_mantlet(M):
    """A shield of hide on two wheels, 2.3 m wide and 2.2 high, to push before you. It looks to +y, the bar to push is behind it. It moves as a whole: its origin is on the ground between the wheels."""
    M.fine = 9; M.floor = .5
    for s in (-1, 1): log(M, (s*.95,.15,.45), (s*.95,.42,2.25), .065, 'iris', 6, s, None, None); log(M, (s*.95,.12,.55), (s*.80,-.95,1.10), .055, 'iris', 5, s+2, None, None); ring_(M, 'iris', (s*1.08,0,.46), (1,0,0), .40, .065, 14, 5); [M.tube('leather', [V(s*1.08,cos(a)*.40,.46+sin(a)*.40),V(s*1.08,-cos(a)*.40,.46-sin(a)*.40)], .03, 4) for a in (0,pi/3,2*pi/3)]; M.ball('tawny', (s*1.12,0,.46), .10, seg=6)
    log(M, (-1.2,0,.46), (1.2,0,.46), .06, 'iris', 6, 1); log(M, (-.95,-.95,1.10), (.95,-.95,1.10), .05, 'iris', 6, 3); [log(M, (-1.05,y,z), (1.05,y,z), .055, 'iris', 5, z, None, None) for y, z in ((.18,.62),(.42,2.22))]
    f = lambda u, v: V(mix(-1.08,1.08,u)*(1+.05*sin(v*9)), .52-.26*v+.13*sin(u*pi)*sin(v*pi)+.02*sin(u*20), 2.34-1.95*v+.07*sin(u*11)*(v > .9)-.06*sin(u*8)*(v < .1)); drape(M, f, [i/10 for i in range(11)], [j/6 for j in range(7)], lambda i, j: 'russet' if (i-4.5)**2/9+(j-2.5)**2/4 < .8 else 'fawn', 'fawn', (0,1,0), .03); shut(M, 'house', lambda a, b: (f(min(max(.5-a/2.16,0),1), .46-b/1.95)+V(0,.012,0), V(0,1,.1).normalized()), .5, .055, .02, 9, 5)
@piece()
def nimrod_torch(M):
    """Pitch in a fork of iron, on the wall. The fire: .58 m before the wall, 2.75 high."""
    M.fine = 9; M.floor = .5; log(M, (0,-1.02,1.7), (0,-.42,2.62), .06, 'iris', 6, 1); [M.tube('dark', [V(0,-.42,2.55),V(cos(a)*.17,-.42+sin(a)*.17,2.65),V(cos(a)*.15,-.42+sin(a)*.15,2.95)], .022, 4, .01) for a in (.3,1.9,3.5,5.1)]; M.ball('pit', (0,-.42,2.68), .13, seg=7); B(M, 'iris', (0,-1.04,1.6), (.26,.12,.5), bevel=.02)
@piece()
def nimrod_fire(M):
    """In the yards: a ring of stones, half a tree burns in it. The fire: .45 high."""
    M.fine = 9; M.floor = .45; [cobble(M, 'ash', (cos(a)*.95,sin(a)*.95,.12), .24+.04*(i % 3), i, (1,1,.8), 1) for i, a in enumerate([i/9*tau for i in range(9)])]; [log(M, (cos(a)*.95,sin(a)*.95,.12), (-cos(a)*.1,-sin(a)*.1,.50), .11, 'iris', 6, a, .08) for a in (.4,1.7,2.9,4.1,5.3)]; M.lathe('pit', (0,0,0), [(.80,.05),(.4,.12),(.001,.14)], 9)
@piece()
def nimrod_hides(M):
    """A frame of poles 4.2 m wide and 3.6 high with hides on it, as cover in the yards. A lamp behind it throws whoever stands there upon it."""
    M.fine = 9; M.floor = .55
    for s in (-1, 1): log(M, (s*2.0,.30,-.3), (s*1.95,-.06,3.9), .075, 'iris', 6, s); log(M, (s*2.0,-.30,-.3), (s*1.95,.06,3.9), .075, 'iris', 6, s+3)
    log(M, (-2.25,0,3.62), (2.25,0,3.62), .07, 'iris', 6, 1)
    for x, w, m, d, s in ((-1.18,.82,'fawn',2.75,1),(.12,.62,'russet',2.35,2),(1.25,.78,'fawn',2.85,3)): f = lambda u, v, x=x, w=w, d=d, s=s: V(x+mix(-w,w,u)*(1-.22*sin(v*pi)+.10*(v > .9)), .05*sin(u*7+s)+.06*sin(v*4+s)*v, 3.62-d*v-.42*v*abs(2*u-1)**1.5); drape(M, f, [i/8 for i in range(9)], [j/6 for j in range(7)], m, 'tawny', (0,1,0), .025)
@piece(True)
def nimrod_tower(M):
    """A lookout 14 m high on four legs, a roof of hide over it and somebody's horn on top. From here the arrow flies."""
    M.fine = 9; M.floor = .5; far = FAR(); q = 7 if not far else 4; P = lambda sx, sy, t: V(sx*mix(1.55,.95,t), sy*mix(1.55,.95,t), mix(-.4,9.2,t))
    for sx in (-1, 1):
        for sy in (-1, 1): log(M, P(sx,sy,0), P(sx,sy,1), .21, 'iris', q, sx+sy*2+4, .15)
    if not far:
        for t0, t1 in ((.10,.42),(.42,.70),(.70,.96)):
            for a, b in (((-1,-1),(1,-1)),((1,-1),(1,1)),((1,1),(-1,1)),((-1,1),(-1,-1))): log(M, P(*a,t0), P(*b,t1), .08, 'leather', 5, t0, None, None); log(M, P(*a,t1), P(*b,t1), .09, 'iris', 5, t1, None, None)
    S = Stone(M, 'leather', 2); S.box((0,0,8.9), 1.55, 1.55, .22, cham=.04, under=True); S.done(); [log(M, (sx*1.40,sy*1.40,9.0), (sx*1.36,sy*1.36,11.9), .10, 'iris', max(4,q-2), sx, None, None) for sx in (-1,1) for sy in (-1,1)]
    for a in range(4): t = a*pi/2; f = lambda u, v, t=t: Matrix.Rotation(t, 3, 'Z') @ V(mix(-1.4,1.4,u), 1.50+.04*sin(u*12), 10.35-1.25*v-.12*abs(sin(u*9))*v); drape(M, f, [i/(6 if not far else 1) for i in range((6 if not far else 1)+1)], [0,1], 'russet' if a % 2 else 'fawn', 'fawn', Matrix.Rotation(t, 3, 'Z') @ V(0,1,0), .03)
    n = 16 if not far else 6; f = lambda u, v: V(cos(u*tau)*(2.35*v+.04)*(1+.07*cos(u*tau*4)), sin(u*tau)*(2.35*v+.04)*(1+.07*cos(u*tau*4)), 14.2-2.75*v**.75-.18*abs(sin(u*tau*4))*v); drape(M, f, [i/n for i in range(n+1)], [0,.3,.65,1] if not far else [0,1], lambda i, j: 'house' if j == 2 else 'fawn', 'fawn', (0,0,1) if False else (0,-1,.5), .03)
@piece()
def nimrod_cage(M):
    """Bent boughs, 2.4 wide and 2.3 high, its door open: what was in it is out, or was eaten."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'leather', 4); S.box((0,0,-.05), 1.15, 1.15, .28, cham=.04); S.done(); c = lambda a, t: V(cos(a)*1.05*cos(t)**.45, sin(a)*1.05*cos(t)**.45, .2+2.05*sin(t))
    for i in range(9): a = i/9*tau; [M.tube('iris', [c(a, j/6*pi/2*.985) for j in range(7)], .05, 5)] if i != 2 else 0
    [ring_(M, 'iris', (0,0,.2+2.05*sin(t)), (0,0,1), 1.05*cos(t)**.45, .04, 18, 5) for t in (.35,.8)]
@piece()
def nimrod_quarry(M):
    """What hangs under the ceiling to dry, 5.7 to 3.0: joints and a string of birds nobody misses."""
    M.fine = 9; M.floor = .6
    for x, y, z, m in ((-.4,.1,3.4,'russet'),(.3,-.2,3.1,'fawn'),(.1,.4,3.7,'russet')): M.tube('tawny', [V(x,y,5.75),V(x,y,z+.9)], .02, 4); M.lathe(m, (x,y,z), [(.001,0),(.15,.06),(.20,.28),(.13,.62),(.05,.92),(.001,.96)], 8); M.tube('tooth', [V(x,y,z+.85),V(x+.03,y,z+1.1)], .035, 5)
@piece()
def nimrod_leaf(M):
    """The inner gate: sharpened trunks side by side, bound with iron. It sinks into the ground, 4.7 m."""
    M.fine = 9; M.floor = .5
    for i in range(7): x = -1.41+.47*i; log(M, (x,0,-.1), (x,0,4.05+.18*(i % 2)), .235, 'iris' if i % 2 else 'leather', 8, i, .22, None); M.lathe('leather', (x,0,4.03+.18*(i % 2)), [(.22,0),(.02,.42)], 8)
    for z in (.7,2.3,3.6): B(M, 'dark', (0,0,z), (3.2,.56,.18), bevel=.03)
@piece(True)
def nimrod_gate(M):
    """Before the gate: two whole trees, and between them the crown of the greatest thing he ever shot. The way through is 3.8 m wide."""
    M.fine = 9; M.floor = .5; far = FAR(); q = 9 if not far else 5
    for s in (-1, 1): log(M, (s*2.75,0,-.4), (s*2.35,0,7.4), .42, 'iris', q, s+3, .32); antler(M, V(s*.35,.25,6.9), s, 2.5, -.12, 0, 'tooth', 7 if not far else 4, 7 if not far else 4)
    log(M, (-3.3,0,6.6), (3.3,0,6.6), .34, 'iris', q, 5, .30); hew(M, 'tooth', [(V(0,.35,7.7),V(.85,0,0),V(0,.45,0)),(V(0,.85,6.9),V(.78,0,0),V(0,.55,0)),(V(0,1.15,5.9),V(.50,0,0),V(0,.42,0)),(V(0,1.25,5.0),V(.26,0,0),V(0,.24,0))], 1, .03, .2); [M.ball('dusk', (s*.50,1.22,6.95), .24, (.8,.7,1), 8) for s in (-1, 1)]
    if far: return
    [lash(M, (s*2.42,0,6.55), .50, (0,0,1), .6) for s in (-1, 1)]
    for s in (-1, 1): f = lambda u, v, s=s: V(s*(1.35+1.15*u), .42+.06*sin(u*9+v*3), 6.3-v*(2.6+.5*abs(sin(u*6+s)))); drape(M, f, [i/7 for i in range(8)], [0,.3,.7,1], lambda i, j: 'house' if 1 < i < 5 and j else 'fawn', 'fawn', (0,1,0), .03)
