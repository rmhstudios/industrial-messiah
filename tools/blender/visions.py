"""What is seen in visions, see scripts/client/features/visions.gd. Painted by shaders/vision.gdshader, but for the jars and the stone, which are left on the ground.
python tools/blender/visions.py [name ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from eden import *
import numpy as np; tau_ = 2*np.pi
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
def grid_(x, z, a, b): i = np.floor(z/b); return ((x/a+.5*(i % 2)) % 1)-.5, ((z/b) % 1)-.5, i   # rows of tiles, every other one moved by half
def rough(P, k=1.): X, Y, Z = P; return .5*np.sin(X*2.1*k+1.7*np.sin(Z*1.3*k+Y*k))+.32*np.sin(Y*3.7*k-Z*2.9*k+2)+.24*np.sin(X*5.3*k+Z*6.1*k+Y*4.3*k)
@model
def vision_statue(M):
    """Daniel 2: a king of 24 m, as they were hewn in Assyria. Fine gold, silver, brass, iron, and feet part of iron and part of clay. His eyes are shut."""
    M.fine = 2.2; from sculpt import step
    # ---------- the head, of fine gold
    def head(P):
        X, Y, Z = P; A = (np.abs(X), Y, Z)
        d = smin(sb(P, (0,.10,21.75), (1.32,1.42,1.75)), sr(P, (0,0,18.8), (0,.05,20.8), 1.05, .95), .4); d = smin(d, sb(A, (.62,1.05,21.15), (.48,.42,.42)), .25)   # cheeks
        d = smin(d, sc(A, [(.10,1.50,22.28),(.55,1.50,22.42),(1.05,1.10,22.20)], [.13,.17,.11]), .10); d = d-.035*np.sin(X*26)*np.exp(-((Z-22.36)/.13)**2)*(Y > .8)   # brows
        d = smax(d, -sb(A, (.55,1.62,22.02), (.40,.24,.24)), .10); d = np.minimum(d, sb(A, (.55,1.27,22.00), (.34,.24,.24)))   # lids that are shut
        d = smax(d, .045-sc(A, [(.24,1.50,21.93),(.55,1.56,21.86),(.88,1.40,21.95)], .0), .03)
        d = smin(d, sc(P, [(0,1.50,22.30),(0,1.72,21.85),(0,1.92,21.42)], [.14,.17,.25]), .10); return smin(d, sb(A, (.20,1.72,21.36), (.15,.17,.13)), .06)
    carve(M, 'gild', king(18.9, 24, head), (-1.9,-1.8,18.7), (1.9,2.4,24.1), .062, 9000)
    def curls(P, c, rows, a, b):   # a beard and hair in rows of tight curls
        X, Y, Z = P; u, v, _ = grid_(np.arctan2(X, Y-c)*1.5, Z, a, b); r = np.sqrt((u*a)**2+(v*b)**2)/(.5*b); return rows*(1-np.clip(r, 0, 1)**2)*(.70+.30*np.cos(r*9+np.arctan2(v, u)))
    def beard(P):
        X, Y, Z = P; w = table_(Z, [(16.6,1.02),(18.2,1.10),(20.2,1.26),(21.5,1.38)]); d = (((np.abs(X)/w)**3+(np.abs(Y-.35)/(1.02+.22*w))**3+1e-6)**(1/3)-1)*w
        d = smax(d, smax(16.7-Z, Z-20.95-.55*np.clip((np.abs(X)-.50)*2, 0, 1), .1), .12); d = smax(d, .45-Y, .1); return d-curls(P, .2, .15, .46, .46)
    carve(M, 'gild', beard, (-1.7,.2,16.5), (1.7,2.3,21.9), .055, 12000)
    for s in (-1,1): M.tube('gild', [(s*.04,1.86,21.12),(s*.34,1.84,20.98),(s*.70,1.62,20.92),(s*.92,1.40,21.10)], .17, 10, .08); M.ball('gild', (s*1.38,.1,21.7), .30, (.5,1,1.3), 14); M.ball('gild', (s*1.46,.15,21.05), .17, (1,1,1.5), 12)
    hair = lambda P: smax(((np.abs(P[0])/1.95)**2.6+(np.abs(P[1]+.45)/1.25)**2.6+1e-6)**(1/2.6)-1+np.clip(P[2]-21.6, 0, 2)*.22, P[1]-.35, .12)-curls(P, -.5, .15, .52, .52)
    carve(M, 'gild', king(17.7, 22.9, hair), (-2.4,-2.2,17.5), (2.4,.8,23.1), .075, 8000)
    M.lathe('gild', (0,.05,22.55), [(1.44,0),(1.58,.06),(1.58,.16),(1.50,.20),(1.50,.62),(1.60,.68),(1.60,.80),(1.42,.84),(1.30,2.2),(1.10,2.9),(.70,3.2),(.02,3.3)], 56)
    for k in range(20): a = k*tau/20; M.ball('gild', (cos(a)*1.52,.05+sin(a)*1.52,22.96), .17, (1,1,1), 10)
    for k in range(18): a = k*tau/18; petal(M, 'gild', (cos(a)*1.44,.05+sin(a)*1.44,23.3), (cos(a)*.10,sin(a)*.10,1), (cos(a),sin(a),0), 1.25, .50, .10, .1, .5, 5, 3, .05)
    M.ball('gild', (0,.05,26.0), .34, (1,1,1.2), 16)
    # ---------- breast and arms, of silver
    E_ = {1: [(2.92,0,17.45),(3.55,-.10,14.55),(3.30,1.05,11.75),(3.28,1.22,11.25)], -1: [(-2.92,0,17.45),(-3.42,.35,14.60),(-1.35,2.35,13.95),(-.80,2.52,14.00)]}
    def arm(P, s):
        a, b, c, w = E_[s]; m = lambda p, q, t: tuple(i+(j-i)*t for i, j in zip(p, q)); d = smin(sb(P, a, (1.02,1.05,1.12)), sr(P, a, b, .70, .52), .35)
        e = m(a, b, .50); d = smin(d, sb(P, (e[0]-s*.05,e[1]+.28,e[2]), (.60,.52,1.05)), .22); d = smin(d, sb(P, (e[0]+s*.10,e[1]-.34,e[2]+.1), (.52,.46,1.00)), .22)   # the two of the upper arm
        d = smin(d, sb(P, b, (.55,.55,.50)), .15); d = smin(d, sc(P, [b, m(b, c, .30), c], [.52,.66,.36]), .18); return smin(d, sr(P, c, w, .35, .36), .1)
    def fist(P, s):
        if s > 0:   # it holds a mace upright
            d = sb(P, (3.26,1.32,10.72), (.36,.52,.55))
            for k in range(4): z = 11.10-k*.27; d = smin(d, sc(P, [(3.62,1.12,z),(3.68,1.62,z),(3.30,1.95,z),(3.00,1.78,z)], [.15,.165,.155,.13]), .035)
            return smin(d, sc(P, [(2.98,1.05,11.05),(2.92,1.50,11.12),(3.12,1.88,11.20)], [.17,.16,.13]), .05)
        d = sb(P, (-.42,2.55,14.02), (.62,.26,.46))   # it lies flat on the breast
        for k in range(4): z = 14.36-k*.245; L = (.92,1.08,1.02,.82)[k]; d = smin(d, sc(P, [(-.05,2.62,z),(.05+L*.5,2.60,z+.03),(.05+L,2.36,z+.02)], [.145,.135,.105]), .035)
        return smin(d, sc(P, [(-.62,2.58,14.40),(-.30,2.66,14.78),(.04,2.60,14.98)], [.17,.15,.11]), .07)
    def torso(P):
        X, Y, Z = P; A = (np.abs(X), Y, Z); d = st(P, [(12.6,1.80,1.30),(13.6,1.80,1.28),(15,2.15,1.42),(16.6,2.72,1.58),(18.0,2.80,1.40),(18.8,2.00,1.15),(19.4,1.15,.95),(20,.8,.75)])
        d = smin(d, sb(A, (1.12,.88,17.05), (1.22,.80,.98)), .18); d = smin(d, sb(A, (2.05,-.25,15.9), (.70,1.0,1.75)), .35); d = smin(d, sc(A, [(.2,.2,19.5),(1.4,-.2,18.9),(2.7,-.1,18.2)], [.7,.72,.6]), .4)   # breast, sides, neck to shoulder
        for z in (15.55,14.70,13.85): d = smin(d, sb(A, (.44,1.18,z), (.46,.38,.44)), .10)
        return smax(d, .05-sr(P, (0,1.9,13.2), (0,2.1,17.6), .06), .10)
    def shawl(P):   # a cloth over his left shoulder and round the hips, its folds run the way it hangs
        X, Y, Z = P; q = X*.86+(Z-15.6)*.52; d = torso(P)-.24; pull = (Z*.86-X*.52); d = d-(np.abs(np.sin(pull*2.6+.5*np.sin(Z*1.1+X)+.4*np.sin(Y*2)))**.7-.5)*.26
        return smax(smax(d, .75-q, .12), Z-19.0, .1)
    def silver(P):
        X, Y, Z = P; b = torso(P); u, v, i = grid_(np.arctan2(X, Y)*2.3, Z, .52, .46); scale = np.clip(1-((u*1.25)**2+((v-.2)*.9)**2)*3.2, 0, 1)   # mail in small scales
        d = b-.075*scale*(Z < 17.9)*(Z > 12.8); d = np.minimum(d, shawl(P))
        for s in (-1,1):
            a = arm(P, s); z = P[2]; a = a-.035*np.clip(np.sin(np.arctan2(P[1], P[0]-s*3.1)*22), -.2, 1)*(np.abs(z-15.75) < .22); d = np.minimum(d, a); d = np.minimum(d, fist(P, s))
        return d
    carve(M, 'steel', king(8.4, 19.4, silver), (-4.7,-2.4,9.8), (4.8,3.2,19.7), .078, 30000)
    def rims(P):   # what is of gold on it: the hem of the shawl, a collar in three rows
        X, Y, Z = P; q = X*.86+(Z-15.6)*.52; pull = Z*.86-X*.52; hem = np.maximum(np.abs(q-.80)-.20, Z-18.9); r = np.sqrt(X*X*.55+(Z-19.35)**2); rows = np.maximum(np.minimum.reduce([np.abs(r-c)-w for c, w in ((1.25,.12),(1.72,.13),(2.22,.16))]), .1-Y)
        body = np.minimum(torso(P), shawl(P)); d = smax(body-.10-.05*np.sin(pull*9), hem, .05); return smax(np.minimum(d, smax(body-.13-.05*np.abs(np.sin(np.arctan2(X, 19.35-Z)*9)), rows, .05)), 12.9-Z, .05)
    carve(M, 'gild', rims, (-3.4,-2.4,12.7), (3.4,2.9,19.4), .072, 13000)
    for s, (x, y, z, n, r) in ((1,(3.18,-.04,16.15,(.24,-.04,-1),.80)),(1,(3.30,1.02,12.0,(-.05,.25,-1),.50)),(-1,(-3.15,.14,16.15,(-.17,.12,-1),.80)),(-1,(-1.62,2.16,14.03,(1,.75,0),.50))):
        [ring_(M, 'gild', (x+q*n[0]*.24,y+q*n[1]*.24,z+q*n[2]*.24), n, r, .085, 30, 7) for q in (-1,0,1)]
    M.tube('gild', [(3.26,1.42,8.6),(3.26,1.42,13.6)], .15, 12); M.ball('gild', (3.26,1.42,14.1), .52, (1,1,1.05), 20); [petal(M, 'gild', (3.26+cos(k*tau/8)*.34,1.42+sin(k*tau/8)*.34,13.6), (cos(k*tau/8)*.5,sin(k*tau/8)*.5,1), (cos(k*tau/8),sin(k*tau/8),0), .95, .34, .1, .2, .4, 5, 3, .04) for k in range(8)]; M.ball('gild', (3.26,1.42,8.5), .24, seg=12)
    # ---------- belly and thighs, of brass: three rows of tongues, as they wove them from wool
    def kilt(P):
        X, Y, Z = P; d = st(P, [(6.6,2.95,2.10),(9,2.62,1.85),(11.5,2.15,1.52),(13.4,1.92,1.42)]); a = np.arctan2(X/2.6, Y/1.85); q = (13.0-Z)/1.30; i = np.floor(q); f = q-i; u = ((a*34/tau_+.5*(i % 2)) % 1)-.5
        tongue = np.clip(1-(2*np.abs(u))**4-np.clip((f-.62)/.38, 0, 1)**2*(1-(1-np.clip(2*np.abs(u), 0, 1)**2)), 0, 1); return d-(.05+.20*f)*tongue-.04*np.cos(u*tau_*3)*tongue*f+.03
    carve(M, 'copper', king(6.7, 13.2, kilt), (-3.6,-2.8,6.4), (3.6,2.8,13.4), .085, 26000)
    M.lathe('copper', (0,0,12.75), [(2.00,0),(2.16,.06),(2.16,.20),(2.08,.24),(2.08,.62),(2.16,.66),(2.16,.80),(2.00,.86)], 48); [M.ball('gild', (cos(a)*2.10*1.0,sin(a)*2.10*.76,13.18), .17, (1,1,1), 10) for a in [k*tau/24 for k in range(24)]]; M.ball('gild', (0,1.72,13.18), .50, (1.15,.45,1), 20)
    for x in (-.42,.42): M.tube('gild', [(x,1.72,12.7),(x*1.3,2.02,10.8),(x*1.5,2.30,8.6)], .26, 8, .20); [M.tube('gild', [(x*1.5+k*.10,2.30,8.6),(x*1.5+k*.16,2.42,7.7)], .055, 5) for k in (-2,-1,0,1,2)]
    # ---------- legs of iron, and feet where iron and clay do not cleave one to another
    def low(P):
        X, Y, Z = P; A = (np.abs(X)-1.32, Y, Z); d = sc(A, [(0,0,8),(0,.10,5.9),(0,.02,5.4),(0,-.15,3.9),(0,0,1.7),(0,-.1,1.0)], [1.04,.86,.80,.80,.56,.72])
        d = smin(d, sb(A, (.18,-.52,4.35), (.62,.55,1.25)), .25); d = smin(d, sb(A, (-.22,-.48,4.15), (.55,.52,1.15)), .25); d = smin(d, sb(A, (0,.68,5.75), (.52,.42,.58)), .16); d = smin(d, sr(A, (0,.52,5.1), (0,.36,2.0), .30, .24), .14)   # calves, knee, shin
        d = smin(d, smin(sb(A, (.05,.95,.50), (.98,1.95,.80)), sb(A, (0,-.72,.55), (.72,.75,.62)), .4), .5)
        for k in range(5): x = (-.70,-.27,.12,.48,.80)[k]; r = (.30,.23,.22,.205,.19)[k]; y = (2.85,3.02,2.86,2.62,2.32)[k]; d = smin(d, sc(A, [(x*.95,y-.95,.50),(x,y-.35,.46),(x,y,.26)], [r*1.05,r*1.08,r]), .06); d = smax(d, -sb(A, (x,y+r*.55,.36), (r*.62,r*.55,.10)), .03)
        return smax(d, .02-Z, .05)
    mix = lambda P: P[2]-1.75-1.15*rough(P, .62)-.35*rough(P, 1.9)
    greave = lambda P: low(P)-.05*(np.abs(((P[2]-2.0)/.92) % 1-.5) < .10)*(P[2] > 2.2)*(P[2] < 5.0)
    carve(M, 'dark', king(.02, 7.2, lambda P: smax(greave(P)-.05, -np.minimum(mix(P), 9), .04)), (-3,-2,-.1), (3,3.7,7.4), .078, 15000)
    def clay(P): c = np.abs(rough(P, 1.35)+.4*rough(P, 3.1)); return smax(smax(low(P), .055-c*.30-.0, .03) if 0 else low(P)+.10*np.exp(-(c/.055)**2), mix(P)-.02, .04)
    carve(M, 'brick', king(.02, 4.5, clay), (-3,-2,-.1), (3,3.7,4.4), .070, 15000)
    for s in (-1,1):
        for z, r in ((2.35,.70),(5.05,.98),(6.55,1.06)): ring_(M, 'dark', (s*1.32,-.02,z), (0,0,1), r, .11, 30, 7)
        [M.ball('dark', (s*1.32+cos(a)*.80,sin(a)*.80,6.55), .13, seg=8) for a in [k*tau/10 for k in range(10)]]
    crumble(M, 84)
    M.part('rock'); [M.ball('white', (0,0,1.6), 1.6, (1.1,.95,.95), 9)]
def table_(z, rows): return np.interp(z, [r[0] for r in rows], [r[1] for r in rows]).astype(np.float32)
@model
def vision_town(M):
    """What stands at his feet, so that one sees how high he is: houses with flat roofs, a wall with a gate, cypresses. In his own metres, 2.1 to one."""
    M.fine = .5; r = np.random.default_rng(8)
    def house(x, y, w, d, h):
        M.box('clay', (x,y,h/2), (w,d,h), bevel=.03); M.box('clay', (x,y,h+.04), (w*1.08,d*1.08,.10), bevel=.02); M.box('dark', (x+w*.18,y-d/2-.01,.26), (.22,.04,.50)); [M.box('gild', (x+q*w,y-d/2-.01,h*.68), (.10,.05,.16)) for q in (-.28,.0,.30) if r.random() < .75]
    for k in range(26):   # none before his feet
        x = -15+30*(k+.5)/26+r.uniform(-.4,.4); x += (4.2 if x > 0 else -4.2)*(abs(x) < 3.8); y = -(4.4+r.uniform(0,3.2)); house(x, y, r.uniform(.8,1.5), r.uniform(.8,1.3), r.uniform(.8,1.7))
    [M.cyl('clay', (x,-8.4,0), .42, 1.9, .40, seg=14) for x in (-14,-8,-4,4,8,14)]; [M.box('clay', (x,-8.4,.62), (w,.28,1.24)) for x, w in ((-11,6),(-6,4),(6,4),(11,6))]
    for k in range(20): x, y = r.uniform(3.9,17)*(-1)**k, -(3.6+r.uniform(0,6.5)); h = r.uniform(1.8,3.0); M.lathe('leaf', (x,y,0), [(.05,0),(.06,.25),(.30,.45),(.34,h*.35),(.20,h*.75),(.02,h)], 10)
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
