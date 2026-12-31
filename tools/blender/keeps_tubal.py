"""The first forge: the keep of Tubal-cain, an instructer of every artificer in brass and iron (Genesis 4:22). python3 tools/blender/keeps.py 'tubal_*'
Dark stone in blocks as long as a man, bound with brass, chimneys, and fire that runs through every hall. Walls 7.2 m high, ceilings from 6.0, doorways 3.4 m wide and 4.6 high.
Stone is `pit`, iron `dark`, brass `copper`, fire `glow`. What moves has its pivot at the origin and says how far it goes."""
from keeps import *
HT = 7.2
FOLD.update(tubal_wall_a=dict(dark='copper'), tubal_wall_b=dict(copper='dark'), tubal_wall_c=dict(copper='pit', dark='pit'), tubal_sluice=dict(copper='pit', dark='pit'), tubal_cap=dict(copper='pit'), tubal_post=dict(copper='pit'), tubal_buttress=dict(pit='copper', dark='copper'),
    tubal_roof=dict(copper='pit'), tubal_roof_gap=dict(dark='pit', copper='pit'), tubal_cresset=dict(copper='dark', glow='dark'), tubal_pillar=dict(pit='dark', copper='dark'), tubal_crucible=dict(dark='copper', glow='copper'), tubal_door=dict(copper='dark'), tubal_gate=dict(copper='dark', glow='dark'), tubal_leaf=dict(copper='dark', glow='dark'),
    tubal_furnace=dict(dark='copper'), tubal_anvil=dict(pit='dark', copper='dark'), tubal_trough=dict(copper='pit', dark='pit'), tubal_ingots=dict(gild='copper'), tubal_hammerframe=dict(copper='dark'), tubal_hammer=dict(copper='dark'), tubal_bellows=dict(pit='leather', copper='leather', dark='leather'), tubal_bellows_skin=dict(leather='russet', copper='russet'), tubal_wheel=dict(dark='copper'), tubal_chimney=dict(dark='pit', copper='pit'))
def rivets(M, P, r=.055, n=(0,1,0), m='copper'):
    n = V(*n); bm = bmesh.new(); x = side(n) if abs(n.z) < .9 else V(1,0,0); y = n.cross(x)
    for p in P: p = Vector(p); R = [bm.verts.new(p+(x*cos(a)+y*sin(a))*r) for a in [i/5*tau for i in range(5)]]; t = bm.verts.new(p+n*r*.7); [bm.faces.new((R[i], R[(i+1)%5], t)) for i in range(5)]
    put(M, m, bm)
def band(M, z, h=.30, y=1.0, x0=-1, x1=1, m='copper', studs=2):
    """A strap of brass across the wall."""
    plane(M, m, [[V(x1,y,z),V(x0,y,z),V(x0,y,z+h),V(x1,y,z+h)],[V(x1,y-.09,z+h+.02),V(x1,y,z+h),V(x0,y,z+h),V(x0,y-.09,z+h+.02)],[V(x1,y,z),V(x1,y-.09,z-.02),V(x0,y-.09,z-.02),V(x0,y,z)]]); studs and rivets(M, [(x0+(x1-x0)*(i+.5)/studs, y, z+h/2) for i in range(studs)], .06, m='dark')
BLOCKS = ((-.4,1.35,.98),(1.35,2.95,.92),(2.95,4.45,.86),(4.45,5.85,.80),(5.85,6.85,.74))   # battered: each course steps back
def courses(M, cuts, seed, skip=()):
    S = Stone(M, 'pit', seed)
    for i, ((z0, z1, out), row) in enumerate(zip(BLOCKS, cuts)):
        K = [-1.]+[k for k in row if k is not None and abs(k) < 1]+[1.]; l, r = row[0] is not None, row[-1] is not None
        for j in range(len(K)-1): (i, j) in skip or S.face(K[j], K[j+1], z0, z1, out, .07, .20, .012, 1. if j else float(l), 1. if j < len(K)-2 else float(r))
    S.done()
def back(M, y=.62): plane(M, 'pit', [[V(1,y,-.4),V(-1,y,-.4),V(-1,y,6.9),V(1,y,6.9)]])
@piece(True)
def tubal_wall_a(M):
    """Great blocks, one strap of brass."""
    M.fine = 9; M.floor = .5
    if FAR(): plane(M, 'pit', [[V(1,.98,-.4),V(-1,.98,-.4),V(-1,.76,6.9),V(1,.76,6.9)]]); return band(M, 4.30, .30, .92, studs=0)
    back(M); courses(M, ((-1,1),(None,.1,None),(-1,1),(None,-.2,None),(-1,1)), 1); band(M, 4.30, .30, .93)
@piece(True)
def tubal_wall_b(M):
    """A rib of iron that carries the roof."""
    M.fine = 9; M.floor = .5
    if FAR(): plane(M, 'pit', [[V(1,.98,-.4),V(-1,.98,-.4),V(-1,.76,6.9),V(1,.76,6.9)]]); return B(M, 'dark', (0,.85,-.4), (.7,.5,7.2), taper=(1,.6), bevel=0)
    back(M); courses(M, ((-1,1),(None,None),(-1,1),(None,None),(-1,1)), 2); band(M, 4.30, .30, .93, -1, -.36, studs=1); band(M, 4.30, .30, .93, .36, 1, studs=1)
    B(M, 'dark', (0,.90,-.4), (.62,.42,7.2), taper=(1,.75), bevel=0); B(M, 'dark', (0,1.02,-.4), (.26,.46,6.6), taper=(1,.7), bevel=0); [B(M, 'copper', (0,.98-.035*i,.2+1.5*i), (.74,.50,.22), bevel=0) for i in range(1, 4)]
@piece()
def tubal_wall_c(M):
    """A small mouth with the fire behind its bars."""
    M.fine = 9; M.floor = .5; back(M); courses(M, ((-1,1),(None,-.62,.62,None),(-1,-.62,.62,1),(None,None),(-1,1)), 3, ((1,1),(2,1))); plane(M, 'glow', [[V(.7,.66,1.4),V(-.7,.66,1.4),V(-.7,.66,3.8),V(.7,.66,3.8)]])
    S = Stone(M, 'pit', 3); S.box((0,.76,3.5), .72, .16, .95, cham=.05, under=True); S.done(); [B(M, 'dark', (x,.86,1.30), (.10,.10,2.25), bevel=0) for x in (-.42,-.14,.14,.42)]; [B(M, 'copper', (0,.93,z), (1.42,.20,.20), bevel=.03) for z in (1.25,3.42)]; [B(M, 'copper', (s*.64,.93,1.3), (.18,.20,2.2), bevel=.03) for s in (-1, 1)]
def gear(M, c, R, r, n, m='copper', w=.16, spokes=5, axis='y'):
    """A toothed wheel that looks to +y, its middle at c."""
    c = Vector(c); bm = bmesh.new(); O = []
    for i in range(n):
        for a, q in ((-.30,R*.88),(-.18,R),(.18,R),(.30,R*.88)): t = (i+.5*a*2)/n*tau; O.append((cos(t)*q, sin(t)*q))
    k = len(O); L = [[bm.verts.new(c+V(x*f, y, z*f)) for x, z in O] for f, y in ((r/R,-w/2),(1,-w/2),(1,w/2),(r/R,w/2))]
    for a, b in zip(L, L[1:]+L[:1]): [bm.faces.new((a[i], a[(i+1)%k], b[(i+1)%k], b[i])) for i in range(k)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(M, m, bm, False)
    for i in range(spokes): t = i/spokes*tau; M.tube(m, [c+V(cos(t)*R*.12,0,sin(t)*R*.12), c+V(cos(t)*r*1.05,0,sin(t)*r*1.05)], R*.055, 5)
    M.lathe('dark', c+V(0,-w*.9,0), [(.001,0),(R*.18,0),(R*.18,w*1.8),(.001,w*1.8)], 9, rot=(-90,0,0))
@piece()
def tubal_sluice(M):
    """The wall that the fire runs under, for the letter U: an arch 1.3 m wide and 1.2 high."""
    M.fine = 9; M.floor = .5; back(M, .60); courses(M, ((-1,-.68,.68,1),(None,None),(-1,1),(None,-.2,None),(-1,1)), 4, ((0,1),)); band(M, 4.30, .30, .93); plane(M, 'glow', [[V(.7,.70,-.3),V(-.7,.70,-.3),V(-.7,.70,1.2),V(.7,.70,1.2)],[V(.56,1.02,.02),V(.56,.6,.02),V(-.56,.6,.02),V(-.56,1.02,.02)]])
    P = [(.80,-.2),(.80,.70),(.52,1.16),(0,1.34),(-.52,1.16),(-.80,.70),(-.80,-.2)]; M.tube('copper', [V(x,1.02,z) for x, z in P], .15, 6); plane(M, 'pit', [[V(-.7,.90,1.2),V(-.7,.90,1.4),V(.7,.90,1.4),V(.7,.90,1.2)]])
@piece(True)
def tubal_cap(M):
    """An iron coping, and blocks on it like the teeth of a wheel."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'pit', 3); S.flags(((-1,1,-1,1,7.2),), 6.75, .07, .03, True) if not FAR() else S.box((0,0,6.75), 1.0, 1.0, .45, cham=.03); S.box((0,0,7.16), .50, .86, .62, (.42,.74), cham=.05); S.done()
@piece()
def tubal_post(M):
    """A corner bound in iron."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'pit', 8); z = -.4
    for i, (h, r) in enumerate(((1.75,.36),(1.6,.32),(1.5,.30),(1.4,.27),(1.0,.25))): S.box((0,0,z), r, r, h, (r-.02,r-.02), cham=.05); z += h
    S.done(); [B(M, 'copper', (0,0,z), (r*2,r*2,.24), bevel=.03) for z, r in ((1.25,.40),(4.33,.35))]
@piece(True)
def tubal_door(M):
    """Leaning jambs and a lintel of one iron beam. The way through: 3.7 m wide at the foot, 3.2 at the head, 4.6 high."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'pit', 2)
    for s in (-1, 1):
        if FAR(): S.box((s*2.15,0,-.4), .32, 1.12, 5.1, (.56,1.0))
        else:
            z = -.4
            for i, h in enumerate((1.75,1.65,1.65)): S.box((s*(2.14-.08*i),0,z), .30+.08*i, 1.16-.05*i, h, (.36+.08*i,1.13-.05*i), cham=.06); z += h
    S.box((0,0,5.35), 2.30, .98, 1.5, (2.05,.86), cham=.08); S.done(); B(M, 'dark', (0,0,4.62), (4.9,2.34,.78), bevel=.06)
    if FAR(): return
    for y in (-1, 1): rivets(M, [(-2.1+.7*i, y*1.17, z) for i in range(7) for z in (4.80,5.20)], .08, (0,y,0)); [B(M, 'copper', (s*2.0,y*.95,1.3), (.75,.52,.26), bevel=.03) for s in (-1, 1)]
    S = Stone(M, 'pit', 6); S.box((0,0,-.1), 1.86, 1.02, .17, cham=.04); S.done()
@piece()
def tubal_floor_a(M):
    """Plates red with rust and the scale that falls from the hammers."""
    M.fine = 9; M.floor = .75; S = Stone(M, 'iris', 2); S.flags(((-1,0,-1,1,.055),(0,1,-1,0,.06),(0,1,0,1,.05))); S.done()
@piece(True)
def tubal_roof(M):
    """Plates of iron over the hall, 6.0 to 7.0."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'pit', 5); S.flags(((-1,0,-1,1,6.98),(0,1,-1,1,7.0)), 6.05); ceiling(S, 6.0, .08, .05); S.done()
@piece()
def tubal_roof_gap(M):
    """A louvre: the smoke goes out, and the light of the fire with it."""
    M.fine = 9; M.floor = .6; S = Stone(M, 'pit', 7); [S.box((x,y,6.0), a, b, 1.5, cham=.05, under=True) for x, y, a, b in ((-.88,0,.12,1),(.88,0,.12,1),(0,-.88,.76,.12),(0,.88,.76,.12))]; S.done(); [B(M, 'dark', (0,y,6.75), (1.5,.30,.05), rot=(38,0,0), bevel=0) for y in (-.55,-.18,.19,.56)]; B(M, 'copper', (0,0,7.45), (2.16,2.16,.14), bevel=.03); B(M, 'glow', (0,0,7.42), (1.3,1.3,.20), bevel=0)
@piece()
def tubal_beam(M):
    """A girder across the hall, 2 m of it along x."""
    M.fine = 9; M.floor = .6; [B(M, 'dark', (0,0,z), (2.0,.46,.09), bevel=0) for z in (5.40,5.95)]; B(M, 'dark', (0,0,5.45), (2.0,.10,.52), bevel=0); [B(M, 'dark', (x,0,5.46), (.09,.40,.50), bevel=0) for x in (-.5,.5)]
@piece(True)
def tubal_pillar(M):
    """An iron column on a block of stone, 6.0 high."""
    M.fine = 9; M.floor = .5
    if FAR(): return M.cyl('dark', (0,0,-.4), .52, 6.4, seg=6, bevel=0)
    S = Stone(M, 'pit', 4); S.box((0,0,-.4), .86, .86, 1.0, (.76,.76), cham=.08); S.done(); M.lathe('dark', (0,0,0), [(.62,.6),(.62,.80),(.46,.95),(.42,5.0),(.62,5.35),(.80,5.62),(.80,6.0)], 10); [M.lathe('copper', (0,0,z), [(.44,0),(.52,.02),(.52,.24),(.44,.26)], 10) for z in (1.7,3.6)]; [rivets(M, [(cos(a)*.52,sin(a)*.52,z)], .06, (cos(a),sin(a),0), 'dark') for z in (1.83,3.73) for a in [i/6*tau for i in range(6)]]
@piece(True)
def tubal_pylon(M):
    """Under the open sky: a post of iron with a hook, 7.6 high."""
    M.fine = 9; M.floor = .5; B(M, 'pit', (0,0,-.4), (1.3,1.3,1.1), taper=(.85,.85), bevel=.05); B(M, 'dark', (0,0,.6), (.62,.62,6.6), taper=(.7,.7), bevel=.04); B(M, 'dark', (0,.75,6.9), (.34,2.1,.34), bevel=.04)
    if not FAR(): [B(M, 'copper', (0,0,z), (.76-.03*z,.76-.03*z,.22), bevel=.03) for z in (1.6,3.6,5.6)]; [ring_(M, 'dark', (0,1.55,6.75-.26*i), (1,0,0) if i % 2 else (0,1,0), .13, .03, 7, 4) for i in range(7)]; M.tube('dark', [V(0,1.55,5.0),V(0,1.55,4.8),V(.18,1.55,4.55),V(.36,1.55,4.75)], .05, 5, .015)
@piece(True)
def tubal_buttress(M):
    """What leans on the outside: a block with a pipe of brass that climbs over the wall."""
    M.fine = 9; M.floor = .5; B(M, 'pit', (0,1.30,-.4), (1.05,1.0,5.4), taper=(.8,.45), bevel=.06 if not FAR() else 0, shift=(0,-.25)); q = 8 if not FAR() else 4; M.tube('copper', [V(.0,2.0,-.3),V(0,1.95,2.8),V(0,1.55,5.4),V(0,1.35,7.4),V(0,.95,8.05),V(0,.2,8.1)] if not FAR() else [V(0,2.0,-.3),V(0,1.5,5.4),V(0,1.2,8.0),V(0,.2,8.1)], .22, q)
    if not FAR(): [B(M, 'dark', (0,y,z), (.62,.62,.20), bevel=.03) for y, z in ((1.96,1.2),(1.62,4.8))]
@piece(True)
def tubal_chimney(M):
    """The outline of the forge: a stack 17 m high with fire in its throat. It stands on the wall and behind it."""
    M.fine = 9; M.floor = .5; far = FAR(); q = 12 if not far else 6; K = [(1.75,-.4),(1.70,1.2),(1.50,1.4),(1.28,7.0),(1.42,7.2),(1.42,7.7),(1.16,7.9),(.98,14.6),(1.25,15.0),(1.40,16.6),(1.40,17.0),(1.10,17.0),(.95,16.0)]; M.lathe('pit', (0,0,0), K if not far else [K[i] for i in (0,3,7,8,10,11)], q); M.cyl('glow', (0,0,15.8), 1.02, .35, seg=q, bevel=0)
    for z, r in ((3.6,1.45),(9.7,1.16),(12.4,1.09)): M.lathe('copper', (0,0,z), [(r-.04,0),(r+.09,.03),(r+.09,.42),(r-.06,.45)], q)
    if not far: [B(M, 'glow', (cos(a)*1.32,sin(a)*1.32,15.4), (.08,.34,.9), rot=(0,0,math.degrees(a)), bevel=0) for a in [i/6*tau for i in range(6)]]; [M.tube('dark', [V(cos(a)*1.25,sin(a)*1.25,14.9),V(cos(a)*1.52,sin(a)*1.52,15.6),V(cos(a)*1.52,sin(a)*1.52,17.3)], .07, 5) for a in [i/6*tau+.5 for i in range(6)]]
def runs(M, open_):
    """A tile of the fire, open to those of its sides: 0 north (+y), 1 west (-x), 2 south, 3 east. 1.2 m wide between kerbs, its surface at .02, crusts swim on it."""
    M.fine = 9; M.floor = .55; S = Stone(M, 'pit', 5); k = .62; Q = [(x0, x1, y0, y1, .17) for x0, x1 in ((-1,-k),(k,1)) for y0, y1 in ((-1,-k),(k,1))]; C = {0: (-k,k,k,1,.17), 1: (-1,-k,-k,k,.17), 2: (-k,k,-1,-k,.17), 3: (k,1,-k,k,.17)}
    if set(open_) == {1, 3}: Q = [(-1,1,-1,-k,.17),(-1,1,k,1,.17)]
    else: Q += [C[i] for i in range(4) if i not in open_]
    S.flags(Q, -.1, .06, .025); S.done(); plane(M, 'glow', [[V(-1,-1,.02),V(1,-1,.02),V(1,1,.02),V(-1,1,.02)]]); g = random.Random(4); bm = bmesh.new()
    for x, y, a, b in ((-.40,.22,.22,.15),(-.02,-.34,.26,.13),(.40,.20,.17,.16),(.44,-.40,.12,.09),(-.42,-.36,.13,.10),(.02,.44,.16,.08)): bm.faces.new([bm.verts.new((x+cos(t)*a*g.uniform(.75,1.15), y+sin(t)*b*g.uniform(.75,1.15), .045)) for t in [i/8*tau for i in range(8)]])
    put(M, 'pit', bm, False)
@piece()
def tubal_channel(M): runs(M, (1,3))
@piece()
def tubal_tee(M):
    """Round a corner, too: what is open then lies against a wall."""
    runs(M, (0,1,3))
@piece()
def tubal_grating(M):
    """The grating over it, at .20. Fire breathes up through it, 1.2 m wide and as high as a man."""
    M.fine = 9; M.floor = .6; [B(M, 'dark', (x,0,.12), (.09,1.76,.09), bevel=0) for x in [-.92+.23*i for i in range(9)]]; [B(M, 'dark', (0,y,.11), (2.0,.12,.11), bevel=0) for y in (-.84,-.3,.3,.84)]
@piece()
def tubal_cresset(M):
    """An iron basket on a chain of brass. The fire: .62 m before the wall, 2.75 high."""
    M.fine = 9; M.floor = .5; B(M, 'copper', (0,-1.06,2.2), (.42,.14,1.5), bevel=.03); B(M, 'dark', (0,-.72,3.55), (.12,.80,.14), bevel=.02); [M.tube('dark', [V(0,-.38,3.55),V(cos(a)*.32,-.38+sin(a)*.32,2.85)], .02, 4) for a in (.5,2.6,4.7)]; M.lathe('dark', (0,-.38,2.35), [(.02,0),(.20,.03),(.34,.30),(.36,.50),(.30,.50),(.02,.25)], 9); M.ball('glow', (0,-.38,2.66), .26, (1,1,.5), 8)
@piece()
def tubal_crucible(M):
    """In court and yard: a pot of molten brass on iron legs, 1.8 high. The fire: 1.75 high."""
    M.fine = 9; M.floor = .5; [M.tube('dark', [V(cos(a)*1.02,sin(a)*1.02,-.1),V(cos(a)*.80,sin(a)*.80,1.2),V(cos(a)*.86,sin(a)*.86,1.65)], .09, 6) for a in (.4,1.97,3.54,5.11)]; ring_(M, 'dark', (0,0,1.18), (0,0,1), .82, .07, 14, 5); M.lathe('copper', (0,0,0), [(.02,.42),(.42,.50),(.70,.85),(.78,1.30),(.86,1.74),(.90,1.82),(.76,1.82),(.70,1.62)], 14); M.cyl('glow', (0,0,1.60), .72, .06, seg=14, bevel=0)
def head_(M, w, z, h, d=.75): B(M, 'dark', (0,0,z), (w,d*2,h), bevel=.07); [B(M, 'copper', (x,0,z+.12*h), (.26,d*2+.12,h*.80), bevel=.03) for x in (-w*.36,w*.36)]
@piece()
def tubal_hammer(M):
    """The head that falls, 4.5 m along x, 1.5 deep and 1.5 high. Its origin: under its middle, on the floor, as it lies when it has struck. Raised it hangs 3.3 m higher."""
    M.fine = 9; M.floor = .5; head_(M, 4.5, .08, 1.5); rivets(M, [(-1.1+.55*i, s*.75, z) for i in range(5) for s in (-1,1) for z in (.40,1.25)], .09, (0,1,0)); [B(M, 'dark', (x,0,1.5), (.34,.34,2.2), bevel=.03) for x in (-1.2,1.2)]; plane(M, 'glow', [[V(2.0,s*.765,.16),V(-2.0,s*.765,.16),V(-2.0,s*.765,.30),V(2.0,s*.765,.30)][::s] for s in (-1, 1)])
@piece()
def tubal_hammerframe(M):
    """What holds it: two posts, 5.4 m from outside to outside, a beam at 5.2 and the plate it strikes, let into the floor."""
    M.fine = 9; M.floor = .5
    for s in (-1, 1): B(M, 'dark', (s*2.50,0,-.1), (.34,1.1,5.4), taper=(1,.75), bevel=.04); [B(M, 'copper', (s*2.50,0,z), (.42,1.16-.05*z,.20), bevel=.03) for z in (.5,2.6,4.6)]
    B(M, 'dark', (0,0,5.1), (5.4,.70,.62), bevel=.05); S = Stone(M, 'copper', 2); S.flags(((-2.3,2.3,-.85,.85,.075),), -.05); S.done(); gear(M, (0,.55,5.4), .62, .42, 10, spokes=4); gear(M, (0,-.55,5.4), .62, .42, 10, spokes=4)
@piece()
def tubal_anvil(M):
    """In the court: 3 m long and 1.5 high, on a stump of iron. Its horn to -x."""
    M.fine = 9; M.floor = .45; B(M, 'pit', (0,0,-.1), (2.0,1.5,.42), bevel=.06); B(M, 'dark', (0,0,.3), (1.35,1.0,.62), taper=(.72,.72), bevel=.06); hew(M, 'dark', [(V(-1.75,0,1.32),V(0,.04,0),V(0,0,.04)),(V(-1.1,0,1.24),V(0,.26,0),V(0,0,.20)),(V(-.62,0,1.18),V(0,.42,0),V(0,0,.30)),(V(-.60,0,1.18),V(0,.50,0),V(0,0,.32)),(V(1.10,0,1.18),V(0,.50,0),V(0,0,.32)),(V(1.45,0,1.26),V(0,.40,0),V(0,0,.24))], 1, .01, .07); B(M, 'glow', (.35,.05,1.50), (1.3,.20,.09), bevel=.02); [B(M, 'copper', (x,0,.30), (.2,1.12,.16), bevel=.02) for x in (-.45,.45)]
@piece(True)
def tubal_furnace(M):
    """Against the east wall of the court: 7.2 m wide, 3.8 deep, 12 high, its back to -y. The mouth: 3 m wide, 3.3 high, 1.0 above the floor. The fire runs out on both sides of it."""
    M.fine = 9; M.floor = .45; S = Stone(M, 'pit', 3); far = FAR(); S.box((0,-.2,-.3), 3.6, 1.7, 1.35, (3.45,1.6), cham=.08); [S.box((s*2.45,-.2,1.05), 1.0, 1.55, 3.9, (.82,1.35), cham=.08) for s in (-1, 1)]; S.box((0,-.25,4.5), 3.1, 1.45, 1.9, (2.6,1.25), cham=.08, under=True); S.box((0,-.35,6.4), 2.2, 1.2, 2.2, (1.55,.95), cham=.08); S.box((0,-.45,8.6), 1.35, .9, 3.4, (1.1,.75), cham=.08); S.done()
    plane(M, 'glow', [[V(1.6,.35,1.0),V(-1.6,.35,1.0),V(-1.6,.35,4.6),V(1.6,.35,4.6)]]); B(M, 'dark', (0,.95,4.35), (4.2,.55,.60), bevel=.05); B(M, 'copper', (0,-.25,6.25), (5.5,2.75,.34), bevel=.05); B(M, 'copper', (0,-.45,11.3), (2.7,2.0,.35), bevel=.05); B(M, 'glow', (0,-.45,11.7), (1.7,1.0,.40), bevel=0)
    if far: return
    rivets(M, [(-1.8+.6*i, 1.23, 4.65) for i in range(7)], .09); [M.tube('dark', [V(x,1.0,1.0),V(x,1.05,2.0)], .06, 5) for x in (-1.2,-.6,0,.6,1.2)]; B(M, 'dark', (0,1.03,1.95), (2.9,.12,.14), bevel=.02)
    for s in (-1, 1): plane(M, 'glow', [[V(s*2.45-.34,1.42,.95),V(s*2.45-.34,1.62,.10),V(s*2.45+.34,1.62,.10),V(s*2.45+.34,1.42,.95)][::-1]]); B(M, 'copper', (s*2.45,1.30,.95), (1.1,.55,.26), bevel=.03); M.tube('copper', [V(s*3.2,-.3,1.2),V(s*3.45,-.2,3.6),V(s*3.1,-.3,6.0),V(s*2.0,-.4,7.4),V(s*1.3,-.4,8.6)], .26, 8)
@piece()
def tubal_bellows(M):
    """As large as a house, 4.2 by 7.8 m and 5.2 high when full. This is what stands: the lower board on a bed of stone, the pipe to -y, the posts."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'pit', 2); S.box((0,.6,-.1), 1.9, 2.9, .62, cham=.07); S.done(); O = teardrop(1.); bm = bmesh.new(); lo, hi = [[bm.verts.new((x, y, z)) for x, y in O] for z in (.52,.86)]; [bm.faces.new((lo[i], lo[(i+1)%len(O)], hi[(i+1)%len(O)], hi[i])) for i in range(len(O))]; bm.faces.new(hi); put(M, 'leather', bm, False)
    M.lathe('copper', (0,-2.9,1.0), [(.52,0),(.42,.35),(.26,1.0),(.34,1.05),(.34,1.2),(.02,1.2)], 10, rot=(90,0,0))
    for s in (-1, 1): B(M, 'dark', (s*2.02,1.5,-.1), (.30,.50,5.6), taper=(.8,.8), bevel=.04)
    B(M, 'dark', (0,1.5,5.3), (4.4,.46,.46), bevel=.05); [links(M, [V(s*.5,1.5,5.3),V(s*.5,1.5,4.5)], .13, .035) for s in (-1, 1)]
def teardrop(k, n=18):
    """The board of the bellows: round behind, narrow at the pipe."""
    o = []
    for i in range(n): a = i/n*tau+pi/2; y = sin(a); w = 1.85 if y > 0 else 1.85*(1+y*.86); o.append((cos(a)*w*k, (.95+y*2.35 if y > 0 else .95+y*3.75)*k if k == 1 else (.95+(y*2.35 if y > 0 else y*3.75)*k)))
    return o
@piece()
def tubal_bellows_skin(M):
    """What breathes: the folds of hide and the upper board. It is full as it stands, 3.4 m over the lower board: pressed down it is scaled in height to .25 about its origin. That lies .86 over the ground, in the middle of the bellows."""
    M.fine = 9; M.floor = .5; bm = bmesh.new(); n = 18; L = []
    for i in range(11): z = 3.1*i/10; k = 1.0 if i % 2 == 0 else .86; L.append([bm.verts.new((x, y, z*(1+.10*(y-.95)/2.35))) for x, y in teardrop(k*.9999)])
    for a, b in zip(L, L[1:]): [bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i])) for i in range(n)]
    put(M, 'russet', bm, False); bm = bmesh.new(); lo, hi = [[bm.verts.new((x*1.03, .95+(y-.95)*1.03, (3.1+d)*(1+.10*(y-.95)/2.35))) for x, y in teardrop(1.)] for d in (0.,.30)]; [bm.faces.new((lo[i], lo[(i+1)%n], hi[(i+1)%n], hi[i])) for i in range(n)]; bm.faces.new(hi); bm.faces.new(lo[::-1]); put(M, 'leather', bm, False); [B(M, 'copper', (0,y,3.36+.13*(y-.95)), (3.5-.5*abs(y-1),.34,.10), bevel=.02) for y in (-.6,1.0,2.4)]
@piece()
def tubal_trough(M):
    """Where he quenches: water in stone, 3.4 by 1.5 m, 1.0 high. With a skin of it the anvil is cooled."""
    M.fine = 9; M.floor = .5; S = Stone(M, 'pit', 3); [S.box((0,s*.62,-.1), 1.7, .13, 1.1, cham=.04) for s in (-1,1)]; [S.box((s*1.55,0,-.1), .15, .5, 1.1, cham=.04) for s in (-1,1)]; S.done(); B(M, 'sea', (0,0,.70), (2.9,1.1,.06), bevel=0); [B(M, 'copper', (x,0,.2), (.18,1.60,.20), bevel=.02) for x in (-1.0,1.0)]; M.tube('dark', [V(.5,-.3,1.9),V(.3,.1,.6)], .035, 5); M.tube('dark', [V(.62,-.3,1.9),V(.3,.1,.6)], .035, 5)
@piece()
def tubal_ingots(M):
    """Brass in bars, laid crosswise, 1.2 high."""
    M.fine = 9; M.floor = .5
    for j in range(4):
        for i in range(4): p, r = ((-.66+.44*i, 0), 0) if j % 2 == 0 else ((0, -.48+.32*i), 90); B(M, 'copper' if (i+j) % 3 else 'gild', (*p, .02+.28*j), (.36,1.3,.26) if r == 0 else (1.75,.27,.26), taper=(.78,.94) if r == 0 else (.94,.78), bevel=.02)
@piece()
def tubal_wheel(M):
    """A wheel of 4.4 m that turns on a wall, about the origin, once in 40 s. It looks to +y: place it 1.35 before the middle of the wall's tile, 3.6 high."""
    M.fine = 9; M.floor = .5; gear(M, (0,0,0), 2.2, 1.65, 18, 'copper', .26, 6); ring_(M, 'dark', (0,.13,0), (0,1,0), 1.72, .07, 24, 5)
@piece()
def tubal_leaf(M):
    """The inner gate: one leaf of iron plates with brass studs. It sinks into the ground, 4.7 m."""
    M.fine = 9; M.floor = .5; B(M, 'dark', (0,0,-.1), (3.6,.34,4.75), bevel=.04); [B(M, 'copper', (0,0,z), (3.62,.50,.26), bevel=.04) for z in (.45,2.25,4.1)]
    for s in (-1, 1): rivets(M, [(-1.5+.5*i, s*.17, z) for i in range(7) for z in (1.1,1.75,3.0,3.6)], .08, (0,s,0)); [B(M, 'glow', (x,s*.16,2.68), (.5,.05,.13), bevel=0) for x in (-.9,0,.9)]
@piece(True)
def tubal_gate(M):
    """Before the gate: two blocks as high as the wall, an iron beam between them, and a hammer over it that waits. The way through is 3.8 m wide."""
    M.fine = 9; M.floor = .5; far = FAR(); S = Stone(M, 'pit', 6)
    for s in (-1, 1): S.box((s*3.0,0,-.4), 1.05, 1.15, 3.4, (.98,1.02), cham=.09); S.box((s*2.95,0,3.0), .95, 1.0, 3.2, (.82,.86), cham=.09); S.box((s*2.9,0,6.2), .80, .84, 2.4, (.62,.66), cham=.09)
    S.done(); B(M, 'dark', (0,0,5.3), (7.6,1.5,.95), bevel=.06); [B(M, 'copper', (s*2.98,0,2.75), (2.3,2.4,.42), bevel=.05) for s in (-1, 1)]; [B(M, 'copper', (s*2.92,0,8.5), (1.6,1.7,.35), bevel=.05) for s in (-1, 1)]; [B(M, 'glow', (s*2.92,0,8.8), (.9,.9,.25), bevel=0) for s in (-1, 1)]
    head = [(-1.5,9.9,.9),(1.5,9.9,.9)]; B(M, 'dark', (0,0,8.6), (3.3,1.5,1.7), bevel=.08); B(M, 'copper', (0,0,9.2), (3.4,1.6,.34), bevel=.04); B(M, 'dark', (0,0,6.2), (.45,.45,2.5), bevel=.04); [B(M, 'dark', (s*2.0,0,8.2), (.9,.35,.35), bevel=.03) for s in (-1, 1)]
    if far: return
    rivets(M, [(-3.4+.68*i, .76, z) for i in range(11) for z in (5.5,6.0)], .09); gear(M, (0,.85,7.35), .95, .68, 13, spokes=5); shut(M, 'glow', lambda a, b: (V(-a,.76,9.55+b), V(0,1,0)), .9, .08, .04, 9, 5)
