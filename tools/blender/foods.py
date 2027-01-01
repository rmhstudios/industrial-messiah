"""The manna mill. What is baked of its flour is here as well, but only as pictures: see tools/blender/icons.py. python tools/blender/foods.py [name ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from eden import *
kit.COL.update(crust=(.76,.36,.11), biscuit=(1,.75,.42), honey=(1,.46,.03), hive=(.95,.52,.14), honeywax=(1,.82,.55), boughpink=(1,.34,.51))
REG = {}
def model(f): REG[f.__name__] = f; return f
def wafer(M, c, r, h, m='biscuit', n=10, seg=26):
    c = Vector(c); M.lathe(m, c, [(.02,0),(r*.92,0),(r,h*.3),(r,h*.7),(r*.90,h),(.02,h*1.05)], seg, lobes=n, depth=r*.05); ring_(M, 'gild', c+Vector((0,0,h)), (0,0,1), r*.62, h*.10, 26, 5)
    for k in range(6): a = k*tau/6; M.tube('gild', [c+Vector((cos(a)*r*.12,sin(a)*r*.12,h*1.02)), c+Vector((cos(a)*r*.52,sin(a)*r*.52,h*1.0))], h*.09, 5)
def loaf(M, c, r, a=0.):
    c = Vector(c); M.ball('crust', c+Vector((0,0,r*.42)), r, (1.5,.85,.62), 20, (0,0,math.degrees(a)))
    for k in (-1,0,1): d = Vector((cos(a),sin(a),0)); n = Vector((-sin(a),cos(a),0)); M.tube('white', [c+d*k*r*.62+n*t*r*.42+Vector((0,0,r*(1.045-.20*abs(k)-.22*t*t))) for t in (-1,-.5,0,.5,1)], r*.06, 6)
def cake(M, c, r): c = Vector(c); M.lathe('crust', c, [(.02,0),(r*.8,0),(r,r*.18),(r*.96,r*.42),(r*.70,r*.56),(.02,r*.50)], 48); [M.ball('laurel', c+Vector((cos(k*tau/5)*r*.52,sin(k*tau/5)*r*.52,r*.56)), r*.13, seg=9) for k in range(5)]; M.ball('gild', c+Vector((0,0,r*.5)), r*.2, (1,1,.6), 12)
def pot(M, c, r, m='gild', fill='honey'):
    c = Vector(c); M.lathe(m, c, [(r*.55,0),(r*.9,r*.3),(r,r*.8),(r*.82,r*1.35),(r*.62,r*1.55),(r*.78,r*1.72),(r*.70,r*1.74),(r*.55,r*1.6),(.02,r*1.58)], 26); M.lathe(fill, c+Vector((0,0,r*1.52)), [(r*.60,0),(r*.60,r*.12),(.02,r*.16)], 20)
def grapes(M, c, s):
    c = Vector(c)
    for h in range(4):
        n = (7,5,3,1)[h]; [M.ball('lilac', c+Vector((cos(k*tau/n+h)*s*.34*(1-h*.26)*(n > 1), sin(k*tau/n+h)*s*.34*(1-h*.26)*(n > 1), -h*s*.26)), s*.17, seg=9) for k in range(n)]
def sack(M, c, r): c = Vector(c); M.lathe('cloth', c, [(.02,0),(r*.80,.01),(r*.98,r*.14),(r*1.06,r*.42),(r*1.03,r*.70),(r*.88,r*1.0),(r*.62,r*1.20),(r*.45,r*1.32),(r*.60,r*1.50),(r*.50,r*1.52),(.02,r*1.36)], 48, lobes=8, depth=r*.04); M.lathe('gild', c+Vector((0,0,r*1.27)), [(r*.46,0),(r*.52,r*.05),(r*.46,r*.10)], 16); M.ball('white', c+Vector((0,0,r*1.40)), r*.44, (1,1,.5), 14)
def bee(M, c, d, s=1.):
    c, d = Vector(c), Vector(d).normalized(); a = math.degrees(math.atan2(d.y, d.x)); M.ball('gild', c, .10*s, (1.5,1,1), 12, (0,0,a)); n = side(d)
    [ring_(M, 'russet', c+d*q*s, d, .094*s, .016*s, 14, 5) for q in (-.05,.035)]; [petal(M, 'white', c+Vector((0,0,.08*s)), n*k-d*.4+Vector((0,0,.5)), (0,0,1), .24*s, .15*s, .1, 0, .5, 4, 3, .01) for k in (-1,1)]
@model
def mill(M):
    # a tower like the bud of a lily; the river turns a flower as high as a house
    M.fine = .8; plinth(M, 6, .3); rng = random.Random(5)
    M.lathe('marble', (-.6,0,.28), [(2.25,0),(2.28,.16),(2.08,.24),(1.95,.5),(1.72,3.6),(1.80,3.72),(2.02,3.80),(2.02,3.98),(1.75,4.02),(.02,4.02)], 40)
    M.lathe('gild', (-.6,0,4.10), [(1.98,0),(2.06,.03),(2.06,.10),(1.98,.13)], 40)
    for k in range(12): a = k*tau/12; o = Vector((cos(a),sin(a),0)); column(M, -.6+o.x*1.62, o.y*1.62, 4.28, 1.25, .085)
    M.lathe('marble', (-.6,0,5.50), [(1.55,0),(1.95,.05),(1.98,.20),(1.70,.28),(.02,.28)], 40); M.lathe('honey', (-.6,0,4.28), [(.95,0),(1.05,.6),(.80,1.1),(.02,1.2)], 20)
    for ring, (n, L, W, r0, m, up) in enumerate(((6,4.0,2.5,1.45,'peach',0),(6,3.7,2.3,1.62,'white',0))):
        for k in range(n): a = (k+ring*.5)*tau/n; o = Vector((cos(a),sin(a),0)); petal(M, m, Vector((-.6,0,5.72))+o*r0, o*(.16-.02*ring)+Vector((0,0,1)), o, L, W, -.42, .92, .40, 14, 8, .05)
    M.lathe('gild', (-.6,0,8.7), [(.34,0),(.26,.4),(.10,.9),(.03,1.3)], 14); M.ball('gild', (-.6,0,10.05), .15, seg=14)
    for k in range(9): a = k*tau/9+.2; o = Vector((cos(a),sin(a),0)); petal(M, 'stem', Vector((-.6,0,5.78))+o*1.72, o+Vector((0,0,-.45)), Vector((0,0,1)), 1.05, .55, .2, .3, .2, 5, 3, .03)
    # the door, a window over it, the chute the flour comes down
    arch(M, 'marble', (-.6,2.02,.3), 1.25, 2.45, .42, .26); M.box('dark', (-.6,1.92,.3), (1.25,.12,1.9), bevel=0); [M.box('hull2', (-.6+s*.31,1.99,.3), (.58,.09,1.75), bevel=.02) for s in (-1,1)]; [M.ball('gild', (-.6+s*.08,2.07,1.15), .055, seg=9) for s in (-1,1)]
    ring_(M, 'marble', (-.6,1.86,3.15), (0,1,0), .42, .10, 28, 8); M.lathe('stained', (-.6,1.84,3.15), [(.01,0),(.40,0),(.40,.05),(.01,.05)], 26, rot=(-90,0,0))
    M.tube('copper', [(-2.35,.6,2.6),(-2.75,.85,2.1),(-2.8,1.3,1.35)], .17, 12, .22); [sack(M, p, r) for p, r in (((-2.75,1.55,.28),.40),((-2.25,2.35,.28),.36),((-3.0,2.45,.28),.31))]
    # the wheel: hub, axle and twelve petals that catch the water
    c = Vector((2.75,0,1.75)); R = 2.9; M.tube('gild', [(.9,0,1.75),(3.75,0,1.75)], .16, 14); [M.box('marble', (x,y,-2.2), (.34,.42,3.9), taper=(.7,.7), bevel=.04) for x, y in ((1.72,0),(3.78,0))]; [M.box('marble', (x,0,1.57), (.46,.52,.36), bevel=.05) for x in (1.72,3.78)]
    M.rig(1, tuple(c)); [ring_(M, 'gild', c+Vector((x,0,0)), (1,0,0), R*.74, .075, 56, 8) for x in (-.58,.58)]; [ring_(M, 'strut', c+Vector((x,0,0)), (1,0,0), R*.40, .05, 40, 7) for x in (-.58,.58)]
    M.lathe('gild', c+Vector((-.66,0,0)), [(.05,0),(.36,.04),(.42,.20),(.42,1.12),(.36,1.28),(.05,1.32)], 24, rot=(0,90,0)); M.ball('boughpink', c+Vector((.68,0,0)), .30, (.5,1,1), 18)
    for k in range(12):
        a = k*tau/12; o = Vector((0,cos(a),sin(a))); t = Vector((0,-sin(a),cos(a))); [M.tube('gild', [c+Vector((x,0,0))+o*.38, c+Vector((x,0,0))+o*R*.76], .045, 7) for x in (-.58,.58)]
        petal(M, ('boughpink','white')[k % 2], c+o*R*.46, o, t, R*.62, 1.5, .16, .22, .15, 8, 6, .06)
    M.rig()
    [lamp(M, (-.6+s*.95,2.05,2.25), .10) for s in (-1,1)]
# Read at 34 px: one pile each, as high as it is wide
def bread(M): wafer(M, (-.30,.0,0), .50, .34, 'crust', 8, 72); wafer(M, (.34,.10,0), .46, .32, 'crust', 8, 72); wafer(M, (.0,.02,.34), .54, .38, 'crust', 8, 72)
def wafers(M):
    for i in range(4): wafer(M, (.03*(-1)**i,0,i*.20), .52, .18, seg=80)
    M.lathe('honey', (0,0,.81), [(.46,0),(.48,.04),(.34,.09),(.02,.11)], 70, lobes=5, depth=.08)
    for a, d in ((.5,.34),(1.35,.55),(2.2,.30),(3.3,.42),(4.6,.5),(5.6,.36)): M.tube('honey', [(cos(a)*r,sin(a)*r,z) for r, z in ((.40,.875),(.47,.865),(.525,.83),(.55,.77),(.555,.80-d*.6),(.555,.80-d))], .055, 16, .07); M.ball('honey', (cos(a)*.555,sin(a)*.555,.80-d), .075, seg=16)
def cakes(M):
    for x, y, z in ((-.38,.05,0),(.38,.08,0),(0,.30,.02),(0,.10,.40)): cake(M, (x,y,z), .44)
    M.tube('stem', [(-.50,.42,.42),(-.20,.50,.86),(.16,.46,1.06)], .03, 6)
    for k in range(6): petal(M, 'stem', (-.44+k*.12,.45,.55+k*.10), (-.5+(k % 2),.3,.6), (0,1,0), .40, .17, .2, .3, .2, 4, 2, .015)
REG.update(bread=bread, wafers=wafers, cakes=cakes)
if __name__ == '__main__':
    for n in (sys.argv[1:] or ['mill']): M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)), flush=True)
