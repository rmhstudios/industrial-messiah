"""What is seen in visions, see scripts/client/features/visions.gd. Painted by shaders/vision.gdshader, but for the jars and the stone, which are left on the ground.
python tools/blender/visions.py [name ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from eden import *
import numpy as np
from sculpt import carve, ball as sb, rod as sr, curve as sc, smin, smax, pleat, tube as st
REG = {}
def model(f): REG[f.__name__] = f; return f

@model
def vision_bones(M):
    """A skeleton 1.75 m high in thirteen parts, each made about its own joint, front +Y. Only a shape: smooth, without teeth."""
    b = 'white'; M.fine = .2
    def knob(p, r): M.ball(b, p, r, seg=12)
    M.part('pelvis'); [M.tube(b, [(0,-.05,.02),(s*.07,-.05,.09),(s*.145,-.01,.10),(s*.15,.05,.02),(s*.09,.05,-.05),(s*.02,.07,-.06)], .030, 8, .020) for s in (-1,1)]; M.ball(b, (0,-.05,.03), .055, (1,.7,1.2), 12)
    M.part('chest'); [M.ball(b, (0,-.055+.02*sin(k*.6),.0+k*.052), .034, (1,1,.62), 10) for k in range(10)]
    for k in range(6):
        w = (.115,.140,.152,.150,.135,.105)[k]; z = .20+k*.052
        for s in (-1,1): M.tube(b, [(0,-.055,z+.03),(s*w*.72,-.075,z+.03),(s*w,.0,z),(s*w*.82,.075,z-.035),(s*.028,.105,z-.030)], .0135, 7)
    M.box(b, (0,.105,.20), (.040,.022,.26), bevel=.008); [M.tube(b, [(0,.10,.485),(s*.10,.05,.515),(s*.19,.0,.50)], .015, 7) for s in (-1,1)]; [knob((s*.19,0,.49), .036) for s in (-1,1)]
    M.part('skull'); M.tube(b, [(0,-.03,-.06),(0,-.01,.04)], .026, 8); M.ball(b, (0,-.005,.145), .098, (.86,1.10,1.0), 24); M.ball(b, (0,.055,.075), .062, (.92,.85,.85), 18); M.tube(b, [(-.058,.0,.05),(-.05,.07,.012),(0,.102,.004),(.05,.07,.012),(.058,.0,.05)], .019, 8)
    [M.ball('dark', (s*.036,.083,.122), .025, (1,.55,1.05), 14) for s in (-1,1)]; M.ball('dark', (0,.103,.082), .011, (.8,.5,1.3), 8)
    for n, L in (('upperarm',.29),('forearm',.26),('thigh',.42),('shin',.42)):
        r = .017 if 'arm' in n else .024; M.part(n); knob((0,0,0), r*1.8); knob((0,0,-L), r*1.6)
        if n in ('forearm','shin'): [M.tube(b, [(s*r*.9,0,-.01),(s*r*1.25,0,-L*.5),(s*r*.7,0,-L+.01)], r*.68, 7) for s in (-1,1)]
        else: M.tube(b, [(0,0,0),(0,.006,-L*.5),(0,0,-L)], r, 8)
        if n == 'forearm': M.ball(b, (0,.01,-L-.045), .032, (1,.55,1.3), 10); [M.tube(b, [(x,.01,-L-.06),(x*1.25,.03,-L-.115),(x*1.1,.055,-L-.14)], .0085, 6) for x in (-.027,-.009,.009,.027)]
        if n == 'shin': M.ball(b, (0,-.01,-L-.03), .036, (.9,1.3,.8), 10); [M.tube(b, [(x*.5,.02,-L-.03),(x,.12,-L-.055),(x*1.1,.17,-L-.06)], .012, 6) for x in (-.034,-.012,.012,.034)]
    M.part('spear'); M.tube('gild', [(0,0,-1.15),(0,0,1.25)], .018, 8); petal(M, 'gild', (0,0,1.22), (0,0,1), (0,1,0), .34, .13, 0, 0, .3, 6, 3, .02)
    M.part('shield'); M.lathe('gild', (0,0,0), [(.02,.09),(.09,.085),(.12,.045),(.33,.0),(.35,.012),(.35,-.012),(.02,.03)], 36, rot=(-90,0,0)); ring_(M, 'gild', (0,.006,0), (0,1,0), .345, .018, 40, 7)

@model
def vision_wheels(M):
    """Two great rims, one through the other, their felloes full of eyes. Lids of gold, white within, and nothing in the middle but light."""
    M.fine = .5
    def rim(R, r, n, e):
        ring_(M, 'gild', (0,0,0), (0,1,0), R, r, 72, 10); [ring_(M, 'gild', (0,y,0), (0,1,0), R-r*.2, r*.28, 72, 6) for y in (-r*1.7,r*1.7)]; ring_(M, 'gild', (0,0,0), (0,1,0), R-r*2.6, r*.35, 72, 6)
        for k in range(n):
            a = k*tau/n; o = Vector((cos(a),0,sin(a))); t = Vector((-sin(a),0,cos(a))); [M.tube('gild', [o*(R-r*2.6)+t*(q*.10*R/6), o*(R-r*.6)+t*(q*.10*R/6)], r*.12, 6) for q in (-3,3)]
            for y in (-1,1):   # an eye on either side of the rim
                c = o*R+Vector((0,y*r*1.02,0)); M.ball('white', c, e*.60, (1,.42,1), 18)
                for u in (-1,1): M.tube('gild', [c+t*e*q+o*u*e*.62*(1-q*q)+Vector((0,y*r*.10*(1-q*q),0)) for q in (-1,-.66,-.33,0,.33,.66,1)], e*.10, 6)
                M.ball('dark', c+Vector((0,y*e*.24,0)), e*.22, (1,.4,1), 14)
    M.part('outer'); rim(6., .42, 18, .62); M.part('inner'); rim(3.1, .26, 12, .40)

def jar(M, m, x, y, s, lid):
    M.lathe(m, (x,y,0), [(.02,0),(.22*s,.0),(.42*s,.35*s),(.46*s,.62*s),(.30*s,.95*s),(.17*s,1.08*s),(.17*s,1.22*s),(.25*s,1.30*s),(.25*s,1.34*s),(.19*s,1.34*s),(.15*s,1.20*s),(.02,1.18*s)], 32); [ring_(M, m, (x,y,z*s), (0,0,1), r*s, .018*s, 32, 6) for z, r in ((.62,.462),(.74,.435),(1.10,.18))]
    [M.tube(m, [(x+k*.17*s,y,1.16*s),(x+k*.36*s,y,1.14*s),(x+k*.42*s,y,.96*s),(x+k*.36*s,y,.82*s)], .035*s, 8) for k in (-1,1)]
    if lid: M.ball(lid, (x,y,1.33*s), .20*s, (1,1,.42), 20)
@model
def vision_jars(M):
    """Three jars of clay, one of them open and full of gold, and what fell out of it."""
    M.fine = .15; [jar(M, 'clay', *q) for q in ((0,0,1.,None),(-.95,.25,.74,'cloth'),(.90,.30,.80,'cloth'))]
    r = np.random.default_rng(3); [M.cyl('gold', (.12*cos(a)*q, .12*sin(a)*q, 1.20+h), .075, .018, seg=14, rot=(t*60,u*60,0), bevel=.004) for q, a, h, t, u in [(r.random(), r.random()*tau, r.random()*.10, r.random()-.5, r.random()-.5) for _ in range(16)]]
    [M.cyl('gold', (.62*cos(a)*q, -.35+.40*sin(a)*q, .02), .075, .018, seg=14, rot=(t*30,u*30,0), bevel=.004) for q, a, t, u in [(r.random(), r.random()*tau, r.random()-.5, r.random()-.5) for _ in range(18)]]
@model
def vision_stone(M):
    """Genesis 28:18: the stone he had for his pillow, set up, with oil on its top. 1.5 m."""
    M.fine = .12; from mathutils import noise
    def f(P):
        d = smax(sr(P, (0,0,.1), (.04,0,1.10), .42, .31), np.abs(P[1]*.92+P[0]*.18)-.24, .10); d = smax(d, P[2]-1.42-.12*P[0], .08); return d+.035*np.sin(P[0]*7+P[2]*4)*np.sin(P[1]*6-P[2]*5+1)
    carve(M, 'stone', f, (-.7,-.6,-.1), (.7,.6,1.6), .035, 5200); carve(M, 'gild', lambda P: smax(smax(f(P)-.012, 1.27+.10*np.sin(P[0]*11+1)+.06*np.sin(P[1]*17)-P[2], .03), P[2]-1.6, .02), (-.7,-.6,1.0), (.7,.6,1.6), .03, 1800)
    for x, y, q in ((-.48,.22,.17),(.50,.12,.14),(.32,-.34,.12),(-.30,-.36,.15)): M.ball('stone', (x,y,.05), q, (1.2,.9,.7), 12)

def crumble(M, n):
    """The same shape once more in n pieces, each a part about its own middle, so that it can fall to bits."""
    src = M.parts['body']; bm = src['bm']; bm.faces.ensure_lookup_table(); C = np.array([f.calc_center_median() for f in bm.faces]); A = np.array([f.calc_area() for f in bm.faces]); r = np.random.default_rng(5)
    S = C[r.choice(len(C), n, replace=False, p=A/A.sum())]
    for _ in range(6): own = np.argmin(((C[:,None,:]-S[None])**2).sum(2), 1); S = np.array([np.average(C[own == k], 0, A[own == k]) if (own == k).any() else S[k] for k in range(n)])
    for k in range(n):
        ids = set(np.nonzero(own == k)[0].tolist())
        if len(ids) < 4: continue
        b = bm.copy(); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f in b.faces if f.index not in ids], context='FACES'); at = Vector(S[k]); bmesh.ops.translate(b, verts=b.verts, vec=-at); M.part('p%d' % k, at); M.cur['bm'] = b; M.cur['mats'] = list(src['mats'])
def king(z0, z1, fun): return lambda P: smax(smax(fun(P), z0-P[2], .05), P[2]-z1, .05)
@model
def vision_statue(M):
    """Daniel 2: a king of 24 m. Fine gold, silver, brass, iron, and feet part of iron and part of clay. Straight as the colossi of old, no mouth, no eyes."""
    M.fine = 2.2; h = .13
    head = lambda P: smin(smin(smin(sb(P, (0,.15,21.6), (1.42,1.50,1.85)), sr(P, (0,0,18.8), (0,0,20.8), 1.05, .95), .4), sc(P, [(-.80,1.36,22.15),(0,1.68,22.2),(.80,1.36,22.15)], .17), .2), sc(P, [(0,1.62,22.15),(0,1.92,21.6),(0,1.95,21.35)], [.14,.20,.24]), .18)
    face = lambda P: smax(head(P), -np.minimum(*[sb(P, (s*.62,1.62,21.72), (.36,.32,.20)) for s in (-1,1)]), .08)
    carve(M, 'gild', king(18.9, 24, face), (-2.2,-2,18.7), (2.2,2.7,24.2), .09, 5200)
    def beard(P):
        w = np.interp(P[2], [17.3,18.2,20.6,21.4], [.45,.88,1.30,1.36]).astype(np.float32); d = smax(np.sqrt((P[0]/w)**2+((P[1]-.35)/(1.18+.10*w))**2)*w-w, np.maximum(17.6-P[2], P[2]-21.15-.45*np.clip(np.abs(P[0])-.55, 0, 1)), .15); d = smax(d, .55-P[1], .1)
        return d - .05*np.sin(P[0]*10)*np.sin(P[2]*7+P[0]*2)
    carve(M, 'gild', beard, (-1.7,.3,17.3), (1.7,2.3,21.9), .075, 6000)
    M.lathe('gild', (0,.10,22.6), [(1.46,0),(1.56,.08),(1.56,.40),(1.46,.50),(1.48,1.5),(1.34,1.7),(1.05,1.7),(.8,2.3),(.02,2.6)], 44); [petal(M, 'gild', (cos(k*tau/12)*1.50,.10+sin(k*tau/12)*1.50,23.05), (cos(k*tau/12)*.12,sin(k*tau/12)*.12,1), (cos(k*tau/12),sin(k*tau/12),0), 1.6, .74, .1, .1, .6, 5, 3, .05) for k in range(12)]
    for s in (-1,1): M.ball('gild', (s*1.42,.1,21.5), .28, (.5,1,1.3), 12)
    hair = lambda P: smax(st(P, [(17.6,1.5,.75),(19,1.75,.95),(21,1.62,1.35),(22.6,1.5,1.45)]) if 0 else sb(P, (0,-.55,20.2), (1.95,1.35,3.0)), P[1]-.45, .15)-.09*np.sin(P[2]*6)-.05*np.sin(P[0]*9)
    carve(M, 'gild', king(17.9, 22.8, hair), (-2.3,-2.3,17.6), (2.3,.8,23), .1, 4500)
    def torso(P):
        d = st(P, [(13,1.9,1.35),(15,2.15,1.45),(17,2.75,1.6),(18.2,2.75,1.4),(18.9,1.9,1.15),(19.4,1.15,.95),(20,.8,.75)])
        for s in (-1,1):
            d = smin(d, sb(P, (s*1.15,1.0,17.1), (1.25,.65,.95)), .4); d = smin(d, sb(P, (s*2.85,0,17.45), (.98,.95,1.05)), .7); d = np.minimum(d, sc(P, [(s*3.15,0,17.3),(s*3.55,-.08,14.1),(s*3.42,.60,10.9)], [.80,.70,.45])); d = np.minimum(d, sb(P, (s*3.40,.72,10.25), (.34,.56,.72)))
        for s in (-1,1):   # hands that hang open: four fingers, and a thumb towards the front
            for k in range(4): y = .30+k*.27; L = (.95,1.12,1.18,1.02)[k]; d = smin(d, sc(P, [(s*3.42,y,9.95),(s*3.40,y+.04,9.95-L*.5),(s*3.24,y+.08,9.95-L)], [.165,.150,.125]), .05)
            d = smin(d, sc(P, [(s*3.32,1.12,10.45),(s*3.18,1.42,10.05),(s*3.10,1.45,9.55)], [.19,.165,.13]), .08)
        z, x = P[2], P[0]; r = np.sqrt(x*x*.55+(z-19.3)**2); front = np.clip(P[1]*2, 0, 1)*(np.abs(x) < 2.7)   # a broad collar in rows, and scales below it
        d = d-front*np.where(r < 2.5, .10+.07*np.sin(r*13), .06*np.abs(np.sin(x*3.4+np.floor(z*2)*1.57))*np.abs(np.cos((z*2 % 1)*1.4)))
        return d
    carve(M, 'steel', king(8.4, 19.4, lambda P: np.where((P[2] < 10.2) & (np.abs(P[0]) < 2.85), 1., torso(P))), (-4.8,-2.4,8.4), (4.8,2.4,19.7), h*.85, 12000); [ring_(M, 'gild', (s*x,y,z), (s*.0,-.25,1), r, .13, 26, 7) for s in (-1,1) for x, y, z, r in ((3.50,-.04,14.9,.78),(3.52,-.02,14.4,.76),(3.44,.52,11.3,.56))]
    skin = lambda P: torso(P)   # what lies on the chest: a collar of three rows, a disc on it, and two bands that cross
    def worn(P):
        x, z = P[0], P[2]; r = np.sqrt(x*x*.55+(z-19.3)**2); rows = np.minimum.reduce([np.abs(r-q)-w for q, w in ((1.25,.13),(1.75,.13),(2.28,.17))]); disc = np.sqrt(x*x+(z-16.35)**2)-.55
        band = np.maximum(np.minimum(np.abs(x*.80+(z-14.75)*.60), np.abs(x*.80-(z-14.75)*.60))-.17, np.abs(z-14.75)-1.75); on = np.minimum(np.minimum(np.maximum(rows, np.abs(x)-2.6), disc), band)
        return smax(smax(skin(P)-.13, on, .05), .35-P[1], .05)
    carve(M, 'gild', worn, (-2.8,.2,12.6), (2.8,2.5,19.4), .085, 6000); M.ball('brick', (0,1.72,16.35), .30, (1,.55,1), 18)
    for k in range(9): a = math.radians(-64+16*k); x, z = 2.02*sin(a)/.74, 19.3-2.02*cos(a); M.ball('gild', (x*.86, 1.62-.10*abs(x)-.09*(19.3-z)*0, z), .13, (1,.8,1.3), 10)
    kilt = lambda P: st(P, [(7,2.75,1.9),(9,2.6,1.8),(12,2.15,1.5),(14,1.95,1.4)]) + .10*np.cos(np.arctan2(P[0], P[1])*26)*np.clip((13-P[2])/3, 0, 1)
    carve(M, 'copper', king(7.2, 13.4, kilt), (-3.4,-2.6,6.9), (3.4,2.6,13.7), .11, 8000); M.lathe('copper', (0,0,13.0), [(2.05,0),(2.18,.1),(2.18,.5),(2.05,.6)], 40); M.box('copper', (0,1.75,7.6), (1.1,.22,5.3), (.8,1), bevel=.08)
    def legs(P): d = None; [d := (q if d is None else np.minimum(d, q)) for q in (smin(sc(P, [(s*1.25,0,8),(s*1.3,.1,5.2),(s*1.3,-.15,3.6),(s*1.3,0,1.6)], [1.02,.84,.90,.60]), sb(P, (s*1.3,.55,5.3), (.55,.5,.6)), .3) for s in (-1,1))]; return d
    carve(M, 'dark', king(1.5, 7.6, legs), (-2.8,-1.6,1.3), (2.8,1.8,7.9), .11, 5000); [ring_(M, 'dark', (s*1.3,0,z), (0,0,1), r, .12, 26, 7) for s in (-1,1) for z, r in ((1.9,.72),(6.3,1.0))]
    feet = lambda P: np.minimum(*[smin(smin(sr(P, (s*1.3,-.1,1.7), (s*1.3,-.1,.9), .74, .95), sb(P, (s*1.35,1.0,.45), (1.0,1.9,.75)), .5), np.minimum.reduce([sb(P, (s*1.35+x,2.7-.18*abs(x),.32), (.24,.5,.34)) for x in (-.66,-.24,.2,.6)]), .15) for s in (-1,1)])
    carve(M, 'brick', king(.02, 1.7, feet), (-3,-1.5,-.1), (3,3.6,2.0), .09, 7000)
    for s in (-1,1): [M.box('dark', (s*1.35+x,y,z), (w,l,.28), (.8,.85), (tx,0,r), .06) for x, y, z, w, l, r, tx in ((-.35,.9,1.0,.8,.7,14,-16),(.45,1.75,.72,.62,.7,-20,-20),(.1,-.75,1.05,.9,.4,6,20),(-.35,2.1,.55,.55,.5,8,-22))]
    crumble(M, 84)
    M.part('rock'); [M.ball('white', (0,0,1.6), 1.6, (1.1,.95,.95), 9)]

@model
def vision_hand(M):
    """Daniel 5:5: the fingers of a man's hand. The tip of the first finger is at 0, the arm fades out to the right. About 2 m, front +Y."""
    M.fine = .3
    def hand(P):
        d = sb(P, (1.02,.36,-.34), (.34,.17,.38)); d = smin(d, sr(P, (1.16,.40,-.50), (1.75,.55,-1.05), .20, .215), .16)
        F = [([(0,.03,0),(.22,.17,.12),(.46,.32,.13),(.86,.40,-.08)], [.060,.074,.084,.098]), ([(.22,.10,-.20),(.26,.26,-.10),(.46,.45,-.14),(.84,.43,-.26)], [.062,.076,.086,.098]), ([(.36,.10,-.36),(.38,.27,-.28),(.54,.45,-.32),(.86,.42,-.42)], [.060,.074,.082,.094]), ([(.50,.12,-.50),(.52,.27,-.44),(.65,.42,-.48),(.92,.38,-.58)], [.052,.064,.070,.082])]
        for p, r in F: d = smin(d, sc(P, p, r), .045)
        return smin(d, sc(P, [(.24,.02,-.05),(.46,.06,-.05),(.72,.14,-.10),(1.0,.26,-.34)], [.062,.080,.095,.12]), .05)
    carve(M, 'white', hand, (-.15,-.2,-1.4), (2.0,.95,.4), .024, 14000)
    [M.ball('gild', (x,y,z), .036, (1.1,.5,.8), 10, (0,r,0)) for x, y, z, r in ((.05,.085,.035,-30),)]
    M.tube('gild', [(1.70+.21*cos(k*tau/24)*.68,.53+.21*sin(k*tau/24)*1.05,-.93+.21*cos(k*tau/24)*.74) for k in range(25)], .028, 7)

@model
def vision_words(M):
    """Daniel 5:25, two lines, 1 m a line, from the left. Front +Y."""
    import bpy; M.fine = .4; f = bpy.data.fonts.load(os.path.abspath(OUT+'/../fonts/Forum.ttf'))
    for i, t in enumerate(('MENE  MENE','TEKEL  UPHARSIN')):
        c = bpy.data.curves.new('t', 'FONT'); c.body = t; c.font = f; c.size = 1.25; c.extrude = .035; c.bevel_depth = .012; c.bevel_resolution = 1; c.align_x = 'CENTER'; c.space_character = 1.06; c.offset = .012; o = bpy.data.objects.new('t', c); bpy.context.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()); w = max(v.co.x for v in bm.verts)*2; bpy.data.objects.remove(o); M.part('line%d' % i); M._add(bm, 'gild', (0,0,1.1-i*1.05), (90,0,180), 0); print('WIDTH', t, round(w,2))

@model
def vision_step(M):
    """One step 5.2 m wide: tread, riser and the cheek on both sides, so deep and high that it stands on the one below."""
    M.fine = 3.; M.box('white', (0,-.20,-.15), (5.2,1.36,.15), bevel=.03); M.box('steel', (0,.36,-1.0), (5.0,.14,.86), bevel=.01); M.tube('gild', [(-2.6,-.86,-.06),(2.6,-.86,-.06)], .05, 8)
    for s in (-1,1): M.box('white', (s*2.72,-.10,-1.05), (.34,1.5,1.50), bevel=.05); M.box('gild', (s*2.72,-.10,.45), (.42,1.52,.09), bevel=.03)

@model
def vision_angel(M):
    """A figure of light, 2.1 m: a robe in deep folds, a girdle, bowed head without a face, two wings of three rows of feathers. Front +Y."""
    M.fine = .8
    def robe(P):
        a = np.arctan2(P[0], P[1]); z = P[2]; k = np.clip((1.12-z)/1.1, 0, 1); d = st(P, [(0,.40,.38),(.30,.33,.30),(.70,.26,.22),(1.08,.185,.15),(1.30,.215,.165),(1.48,.20,.13),(1.60,.10,.085)])
        d = d+(.006+.040*k)*(np.cos(a*11+1.2*np.sin(z*2.2))+.45*np.cos(a*19+z*2)) + .010*np.sin(z*26+np.abs(P[0])*34)*np.clip((z-1.10)*6, 0, 1)*(P[1] > 0); return smax(smax(d, .02-z, .02), z-1.62, .03)
    carve(M, 'white', robe, (-.55,-.55,0), (.55,.55,1.66), .016, 6500)
    carve(M, 'white', lambda P: smin(smin(sb(P, (0,.050,1.80), (.105,.125,.140)), sr(P, (0,0,1.58), (0,.03,1.72), .06, .055), .03), sb(P, (0,-.035,1.80), (.125,.115,.155)), .015), (-.2,-.2,1.5), (.2,.25,2.0), .014, 1200)
    for s in (-1,1):
        def sleeve(P, s=s): d = smin(sr(P, (s*.19,.0,1.46), (s*.25,.09,1.17), .075, .085), sr(P, (s*.25,.09,1.17), (s*.05,.26,1.27), .085, .105), .05); return d+.007*np.sin(P[0]*70+P[2]*50)
        carve(M, 'white', sleeve, (-.45,-.2,.95), (.45,.45,1.6), .015, 900)
    M.lathe('gild', (0,0,1.05), [(.185,0),(.200,.015),(.200,.055),(.185,.07)], 40); M.tube('gild', [(.05,.17,1.08),(.07,.21,.90),(.05,.25,.62)], .014, 7); M.tube('gild', [(-.02,.17,1.08),(.0,.22,.84),(-.03,.25,.50)], .014, 7); ring_(M, 'gild', (0,-.10,1.92), (0,1,.12), .27, .013, 48, 7)
    for s in (-1,1):
        M.part('wing%d' % ((s+1)//2), (s*.09,-.12,1.42))
        arm = lambda t: Vector((s*(.09+1.02*t), -.13-.10*sin(pi*t), 1.42+.98*sin(pi*(.12+.60*t))-.36*(1-t)*1.0))   # up from the shoulder, over, and out
        M.tube('white', [arm(k/14) for k in range(15)], .070, 10, .030)
        for r, (m, n, L0, L1, W, y) in enumerate((('white',14,.66,1.66,.290,0),('steel',14,.42,.92,.230,.055),('gild',14,.20,.42,.165,.105))):
            for k in range(n):
                t = .05+.95*k/(n-1); a = math.radians(-97+62*t**1.5); d = Vector((s*cos(a), -.05, sin(a))); o = arm(t)+Vector((0,y+.010*(k%2),0)); L = L0+(L1-L0)*t**.8
                petal(M, m, o, d, (0,1,0), L, W, .16, .12, .80, 6, 2, .014); M.tube('gild' if m == 'white' else 'white', [o+d*L*q+Vector((0,.030+.02*sin(pi*q),0)) for q in (.12,.45,.80)], .007, 4, .003)
if __name__ == '__main__':
    for n in (sys.argv[1:] or REG): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-14s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
