"""All game models. Style: monolithic, brutalist, matte, few big shapes with small detail for scale.
Usage: python tools/blender/models.py [name ...]   (needs `pip install bpy`)"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
from detail import Loft, Quad, plate, plates, hull as skin, clad, ladder, rail, ram, hose, lamp
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); R = random.Random(4)
from mathutils import Vector, Matrix, noise
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau
REG = {}
def model(f): REG[f.__name__] = f; return f

def plinth(M, w, h=.35, m='concrete2', d=None): M.box(m, (0,0,-.6), (w-.08, (d or w)-.08, h+.6), taper=(.97,.97), bevel=.05)
def ribs(M, m, x, y, z, w, n, h, t=.06, step=.25, axis='x'):
    for i in range(n):
        o = (i-(n-1)/2)*step; M.box(m, (x+(o if axis=='x' else 0), y+(o if axis=='y' else 0), z), (t if axis=='x' else w, w if axis=='x' else t, h), bevel=.012)
def vent(M, at, w, h, n=6, rot=0, m='dark'):
    a = math.radians(rot)
    for i in range(n): M.box(m, (at[0], at[1], at[2]+i*h/n), (w, .10, h/n*.55), rot=(28,0,rot), bevel=.008)

@model
def hub(M):
    # a stepped ziggurat fortress, 12 x 12 m, 15 m tall
    M.box('concrete2', (0,0,-1), (12,12,1.6), taper=(.98,.98), bevel=.1)
    for s in (0,90,180,270):   # four battered buttress walls with a doorway on each side
        a = math.radians(s); f = lambda x,y: (x*cos(a)-y*sin(a), x*sin(a)+y*cos(a))
        for sx in (-1,1): x,y = f(sx*3.55,4.75); M.box('concrete', (x,y,.55), (3.6,2.3,5.2), taper=(.82,.55), rot=(0,0,s), shift=(-sx*.1,-.5), bevel=.10)
        x,y = f(0,5.15); M.box('dark', (x,y,.55), (3.0,.7,2.6), rot=(0,0,s), bevel=.03); x,y = f(0,5.55); M.box('glow', (x,y,3.12), (2.6,.10,.07), rot=(0,0,s), bevel=.01)
        x,y = f(0,4.9); M.box('concrete', (x,y,3.2), (4.2,1.6,1.5), taper=(.95,.6), rot=(0,0,s), shift=(0,-.3), bevel=.08)
    M.box('concrete', (0,0,.5), (9.2,9.2,6.6), taper=(.80,.80), bevel=.14); M.box('concrete2', (0,0,7.05), (7.5,7.5,.35), bevel=.05)
    M.box('concrete', (0,0,7.4), (6.4,6.4,3.6), taper=(.74,.74), bevel=.12); M.box('dark', (0,0,10.95), (4.9,4.9,.4), bevel=.04); M.box('concrete', (0,0,11.3), (3.9,3.9,3.0), taper=(.55,.8), bevel=.1)
    for s in (-1,1): M.box('concrete2', (s*2.9,0,7.4), (.5,3.2,2.6), taper=(.6,.8), bevel=.05); vent(M, (0,s*3.0,8.0), 2.4, 1.4, 7, 0 if s<0 else 180)
    M.cyl('dark', (0,0,14.2), .10, 5.5, .03); M.cyl('steel', (.9,.3,14.1), .05, 3.2, .02); M.ball('glow', (0,0,19.6), .13)
    M.part('dish', (-1.0,-.4,14.2)); M.cyl('dark', (-1.0,-.4,14.2), .12, .8); M.lathe('hull', (-1.0,-.4,15.0), [(.05,0),(.6,.08),(1.1,.30),(1.25,.45),(1.2,.45),(.6,.16),(.02,.1)], rot=(-55,0,0))

@model
def smelter(M):
    plinth(M, 4); M.box('concrete', (0,-.25,.3), (3.3,2.9,2.3), taper=(.78,.72), bevel=.09); M.box('dark', (0,1.25,.35), (1.7,.8,1.15), taper=(.9,.6), bevel=.04); M.box('glow', (0,1.62,.55), (1.15,.12,.5), bevel=.03)
    M.lathe('concrete2', (-.65,-.7,2.4), [(.66,0),(.60,.5),(.50,1.9),(.55,2.3),(.55,2.5),(.40,2.5),(.38,2.2)], 20); M.lathe('concrete2', (.75,-.7,2.4), [(.5,0),(.46,.4),(.40,1.2),(.44,1.45),(.44,1.6),(.3,1.6),(.28,1.3)], 20)
    M.ball('glow', (-.65,-.7,4.62), .36, (1,1,.25)); M.tube('steel', [(1.45,.9,.3),(1.5,.9,1.3),(1.2,.3,1.9),(.75,-.4,2.6)], .11); vent(M, (-1.36,-.2,.9), 1.4, .9, 5, 90)

@model
def assembler(M):
    plinth(M, 6); M.box('hull', (0,-.4,.3), (5.0,4.2,2.0), taper=(.92,.86), bevel=.12); M.box('dark', (0,1.6,.35), (4.2,1.0,1.1), bevel=.04)
    M.box('hull2', (0,-.8,2.25), (3.6,2.6,.9), taper=(.8,.7), bevel=.08)
    for x in (-1.5,0,1.5): M.box('glow', (x,2.12,.95), (.8,.05,.07), bevel=.01)
    for s in (-1,1): M.box('concrete', (s*2.45,-.4,.3), (.6,4.4,2.6), taper=(.6,.85), shift=(-s*.12,0), bevel=.06); ribs(M, 'dark', s*1.2, -1.0, 3.1, 1.5, 4, .28, step=.22)
    M.part('arm', (0,1.2,2.35)); M.cyl('dark', (0,1.2,2.2), .32, .35); M.box('steel', (0,1.75,2.5), (.26,1.4,.24), bevel=.04); M.box('dark', (0,2.4,1.75), (.34,.34,.9), taper=(1.1,1.1), bevel=.04); M.cyl('glow', (0,2.4,1.68), .07, .12)

@model
def refinery(M):
    plinth(M, 6); M.box('concrete', (-.9,-.6,.3), (3.6,4.3,2.9), taper=(.8,.86), bevel=.12)
    for i,(x,y,r,h) in enumerate([(1.75,1.35,.95,5.2),(1.75,-.95,.85,6.6)]):
        M.lathe('hull', (x,y,.3), [(r*1.12,0),(r*1.12,.35),(r,.6),(r*.96,h*.5),(r*1.03,h*.52),(r*.94,h*.56),(r*.86,h-.5),(r*.6,h-.1),(.12,h)], 32)
        for k in range(3): M.lathe('dark', (x,y,.9+k*h*.2), [(r*1.0,0),(r*1.05,.05),(r*1.05,.14),(r*1.0,.19)], 32)
    M.tube('copper', [(1.75,1.35,5.4),(1.75,1.35,6.0),(1.2,.9,6.2),(.2,.2,5.0),(-.6,-.2,3.1)], .15); M.tube('steel', [(1.75,-.95,6.8),(1.4,-1.6,7.1),(.2,-1.8,6.0),(-.9,-1.6,3.1)], .17)
    M.lathe('dark', (-1.4,-1.3,3.15), [(.55,0),(.5,.3),(.42,1.7),(.5,1.9),(.36,1.9)], 20); M.box('glow', (-.9,1.63,1.1), (2.0,.05,.09), bevel=.01); vent(M, (-.9,1.58,1.5), 2.2, 1.0, 5)
    M.box('dark', (0,2.6,.3), (4.6,.5,.7), bevel=.05)

@model
def silo(M):
    plinth(M, 6); M.lathe('concrete', (0,0,.3), [(2.7,0),(2.65,.3),(2.45,4.5),(2.5,4.7),(2.5,5.0),(2.2,5.3),(1.3,6.2),(.5,6.6),(.01,6.65)], 48, lobes=12, depth=.012)
    for k in range(5): M.lathe('concrete2', (0,0,.9+k*.85), [(2.60-.045*k,0),(2.68-.045*k,.05),(2.68-.045*k,.16),(2.60-.045*k,.2)], 48)
    M.box('dark', (0,2.45,.3), (1.5,.7,1.9), taper=(.9,.8), bevel=.05); M.cyl('dark', (0,0,6.7), .35, .5); M.tube('steel', [(-2.5,.6,.4),(-2.45,.6,4.8),(-1.6,.4,6.1),(-.2,0,7.0)], .1)

@model
def pad(M):
    M.box('concrete2', (0,0,-.8), (7.9,7.9,1.0), taper=(.97,.97), bevel=.08); M.box('dark', (0,0,.18), (5.0,6.2,.08), bevel=.02, plain=True)
    for i in range(9): M.box('steel', (0,-2.6+i*.65,.24), (4.7,.10,.06), bevel=.01)
    for s in (-1,1):
        M.box('concrete', (s*3.45,-.2,.15), (.75,6.6,1.6), taper=(.5,.9), shift=(-s*.1,0), bevel=.08); M.box('glow', (s*2.98,3.1,.24), (.12,.9,.05), bevel=.01); M.box('glow', (s*2.98,-3.1,.24), (.12,.9,.05), bevel=.01)
        M.box('concrete', (s*3.3,-3.2,.15), (1.0,1.2,4.6), taper=(.55,.6), shift=(-s*.2,.2), bevel=.08)
    M.box('hull', (0,-3.0,4.1), (6.4,.9,.8), taper=(.95,.8), bevel=.08); M.box('dark', (0,-3.0,3.5), (1.6,1.0,.7), taper=(1.2,1), bevel=.05)

@model
def derrick(M):
    M.box('concrete2', (0,0,-1.2), (3.5,3.5,1.5), taper=(.85,.85), bevel=.07)
    for x in (-1,1):
        for y in (-1,1): M.tube('dark', [(x*1.45,y*1.45,.1),(x*.42,y*.42,6.4)], .12, 8, .08)
    for z,w in ((1.6,1.15),(3.1,.92),(4.6,.68)):
        for a in range(4): t = a*pi/2; M.box('steel', (w*cos(t),w*sin(t),z), (.09,w*2,.09), rot=(0,0,math.degrees(t)), bevel=.01)
    M.box('hull', (0,0,6.2), (1.5,1.5,.9), taper=(.7,.7), bevel=.07); M.ball('glow', (0,0,7.25), .1); M.box('hull', (0,-1.15,.3), (1.6,.9,1.1), taper=(.9,.7), bevel=.06)
    M.part('drill', (0,0,3.4)); M.cyl('steel', (0,0,.0), .20, 5.6)
    for i in range(14): t = i*.75; M.box('dark', (.26*cos(t),.26*sin(t),.1+i*.2), (.34,.2,.06), rot=(14,0,math.degrees(t)), bevel=.008)
    M.cyl('hull2', (0,0,4.0), .42, .8)

@model
def miner(M):
    plinth(M, 4, .3); M.box('hull', (0,-.9,.25), (3.1,1.8,1.7), taper=(.85,.7), bevel=.1)
    for s in (-1,1): M.box('concrete', (s*1.5,.3,.25), (.45,2.6,1.3), taper=(.6,.7), bevel=.05)
    M.box('hull2', (0,.4,1.7), (1.5,2.6,.6), taper=(.85,.9), rot=(-6,0,0), bevel=.07); M.box('glow', (0,-1.72,1.2), (1.6,.05,.07), rot=(0,0,180), bevel=.01)
    M.part('drill', (0,.75,1.2)); M.cyl('steel', (0,.75,.5), .22, 1.4); M.lathe('dark', (0,.75,-.2), [(.02,0),(.35,.35),(.62,.85),(.62,1.0),(.3,1.1)], 9, lobes=3, depth=.12)

@model
def sandpump(M):
    plinth(M, 4, .3); M.lathe('hull', (0,-.3,.25), [(1.3,0),(1.35,.25),(1.15,1.4),(1.2,1.5),(.9,1.8),(.4,2.0),(.01,2.0)], 32); M.tube('dark', [(0,-.3,2.0),(0,-.1,2.7),(0,.8,2.8),(0,1.5,2.0),(0,1.6,.3)], .22); M.box('dark', (0,1.55,.0), (1.5,.7,.6), taper=(.7,.8), bevel=.05); M.bolts('steel', (0,-.3,1.72), 1.0, 10)
    M.part('fan', (0,-.3,1.95)); [M.box('steel', (.45*cos(i*pi/3),-.3+.45*sin(i*pi/3),1.98), (.6,.12,.03), rot=(20,0,i*60), bevel=0) for i in range(6)]

@model
def windtrap(M):
    # tall scooped monolith facing the wind
    plinth(M, 4, .3); M.box('concrete', (0,-.5,.25), (3.0,2.2,6.4), taper=(.72,.5), shift=(0,-.35), bevel=.1)
    for s in (-1,1): M.box('concrete', (s*1.35,.75,.25), (.5,1.7,5.4), taper=(.55,.35), shift=(-s*.22,-.6), bevel=.06)
    for i in range(9): M.box('dark', (0,.62-.055*i,1.1+i*.5), (2.1-.07*i,.55,.07), rot=(-30,0,0), bevel=.01)
    M.box('dark', (0,1.35,.25), (1.5,.7,.7), bevel=.05); M.ball('glowblue', (0,1.72,.6), .09); M.tube('steel', [(1.3,-1.2,.3),(1.35,-1.25,2.2),(.9,-1.35,3.4)], .1)

@model
def seller(M):
    # orbital lift: ring gantry around a launch rail
    M.box('concrete2', (0,0,-.8), (7.9,7.9,1.1), taper=(.97,.97), bevel=.08)
    for a in range(3): t = a*tau/3+pi/2; M.box('concrete', (2.75*cos(t),2.75*sin(t),.25), (1.5,1.9,7.4), taper=(.42,.5), rot=(0,0,math.degrees(t)), shift=(-.7,0), bevel=.1)
    M.lathe('hull', (0,0,7.2), [(1.5,0),(2.0,.1),(2.15,.5),(2.0,.9),(1.5,1.0),(1.45,.5)], 40); M.lathe('dark', (0,0,.25), [(1.7,0),(1.6,.5),(1.2,.7),(1.1,.7),(1.0,.3)], 40); M.lathe('glow', (0,0,.98), [(1.12,0),(1.18,.03),(1.12,.06)], 40)
    M.lathe('hull2', (0,0,4.6), [(1.35,0),(1.5,.1),(1.5,.35),(1.35,.45)], 40)
    M.part('pod', (0,0,1.0)); M.lathe('hull', (0,0,1.0), [(.02,0),(.5,.1),(.8,.5),(.85,1.6),(.7,2.4),(.35,2.9),(.02,3.05)], 28); M.lathe('dark', (0,0,2.0), [(.84,0),(.88,.04),(.88,.2),(.84,.24)], 28); [M.box('dark', (.85*cos(i*pi/2),.85*sin(i*pi/2),1.1), (.5,.08,.9), taper=(.4,1), rot=(0,0,i*90), bevel=.01) for i in range(4)]

@model
def turbine(M):
    plinth(M, 4, .3); M.lathe('concrete', (0,0,.25), [(.85,0),(.7,.5),(.36,6.8),(.34,7.0)], 20); M.box('hull', (0,-.1,6.85), (.8,1.7,.8), taper=(.8,.85), bevel=.1)
    M.part('rotor', (0,.95,7.25)); M.ball('dark', (0,.95,7.25), .36, (1,1.2,1))
    for i in range(3):
        a = 120*i; M.poly('wing', [(-.18,.2),(-.30,1.0),(-.16,3.6),(.02,3.9),(.10,3.6),(.16,.9),(.14,.2)], .07, (0,.98,7.25), rot=(90,a,0), bevel=.02)

@model
def solar(M):
    plinth(M, 4, .25); M.cyl('concrete', (0,0,.2), .4, 1.3, .25); M.part('panel', (0,0,1.5)); M.box('dark', (0,0,1.5), (3.7,3.3,.12), rot=(24,0,0), bevel=.02)
    for x in (-1.2,0,1.2):
        for y in (-.8,.8): M.box('glass', (x,y*cos(math.radians(24)),1.62+y*sin(math.radians(24))), (1.12,1.5,.04), rot=(24,0,0), bevel=.005)

@model
def generator(M):
    plinth(M, 4, .3); M.box('hull', (0,-.2,.25), (3.2,2.9,1.5), taper=(.9,.85), bevel=.1); M.lathe('hull2', (-1.5,-.1,1.75), [(.75,0),(.8,.1),(.8,2.9),(.75,3.0)], 28, rot=(0,90,0))
    for i in range(6): M.lathe('dark', (-1.2+i*.45,-.1,1.75), [(.82,0),(.9,.03),(.9,.1),(.82,.13)], 28, rot=(0,90,0))
    M.lathe('dark', (1.0,-1.1,1.6), [(.3,0),(.26,1.8),(.34,2.0),(.34,2.15),(.22,2.15)], 18); M.box('glow', (0,1.28,.8), (1.8,.05,.1), bevel=.01); vent(M, (0,1.32,1.0), 2.2, .5, 3)

@model
def reactor(M):
    M.box('concrete2', (0,0,-.8), (7.9,7.9,1.2), taper=(.96,.96), bevel=.1); M.lathe('concrete', (0,0,.35), [(3.5,0),(3.3,.6),(2.7,3.0),(2.5,5.2),(2.65,6.6),(2.8,7.0),(2.5,7.0),(2.3,6.4),(2.2,5.4)], 56, lobes=16, depth=.012)
    M.ball('glow', (0,0,5.2), 1.5, (1,1,.5)); 
    for a in range(4): t = a*pi/2+pi/4; M.box('hull', (3.0*cos(t),3.0*sin(t),.35), (1.4,1.2,4.2), taper=(.5,.7), rot=(0,0,math.degrees(t)), shift=(-.45,0), bevel=.08); M.tube('copper', [(3.3*cos(t+.4),3.3*sin(t+.4),.5),(3.0*cos(t+.4),3.0*sin(t+.4),2.8),(2.4*cos(t+.4),2.4*sin(t+.4),3.8)], .16)

@model
def worm_pen(M):
    # a sunken ring of leaning monoliths
    n = 14
    for i in range(n):
        t = i/n*tau; h = 2.6+.7*(i%2); M.box('concrete', (5.15*cos(t),5.15*sin(t),-.8), (1.0,2.05,h+.8), taper=(.55,.75), rot=(0,0,math.degrees(t)), shift=(-.35,0), bevel=.07)
        if i%2: M.box('glowblue', (4.62*cos(t),4.62*sin(t),1.5), (.05,.5,.05), rot=(0,0,math.degrees(t)), bevel=.01)
    M.lathe('hull2', (0,0,-.5), [(4.9,0),(4.9,.62),(4.6,.72),(4.5,.5)], 56); M.tube('steel', [(5.6,0,.0),(5.6,0,3.8),(4.6,0,4.4),(3.4,0,3.7)], .14); M.lathe('dark', (3.4,0,3.1), [(.55,0),(.3,.5),(.14,.7)], 20)

@model
def thumper(M):
    # the drumstake: a stake screwed into the sand, a skin drum hung round it, and a stone collar that climbs and drops
    M.cyl('steel', (0,0,-.7), .055, 3.05, .04, 16)
    for k in range(22): a = k*.75; M.box('copper', (.085*cos(a), .085*sin(a), -.55+k*.036), (.11,.05,.018), rot=(0,14,math.degrees(a)), bevel=.004)
    M.lathe('horn', (0,0,.30), [(.10,-.12),(.30,-.08),(.48,.03),(.57,.17),(.585,.27),(.55,.27),(.50,.16),(.30,.06),(.06,.02)], 40); M.lathe('quilt', (0,0,.54), [(.60,-.05),(.605,0),(.57,.035),(.30,.018),(.06,.012)], 40); M.lathe('copper', (0,0,.47), [(.597,-.02),(.62,0),(.597,.02)], 40)
    for k in range(20):   # lacing between hoop and bowl
        a, b = k*tau/20, (k+.5)*tau/20; M.tube('cloth2', [(.612*cos(a),.612*sin(a),.47), (.56*cos(b),.56*sin(b),.38), (.33*cos(b),.33*sin(b),.225)], .009, 6)
    for k in range(3):   # splayed feet
        a = k*tau/3+.5; c, d = cos(a), sin(a); M.tube('hull2', [(.10*c,.10*d,.20),(.42*c,.42*d,.13),(.70*c,.70*d,-.02),(.78*c,.78*d,-.35)], .036, 10, .018); M.lathe('leather', (.42*c,.42*d,.13), [(.036,-.03),(.052,0),(.036,.03)], 14, rot=(90,0,math.degrees(a)+90))
    M.lathe('hull', (0,0,2.05), [(.06,-.14),(.15,-.10),(.19,0),(.17,.12),(.10,.20),(.05,.22)], 28); M.lathe('copper', (0,0,2.07), [(.188,-.012),(.205,0),(.188,.012)], 28); M.ball('glow', (0,.185,2.12), .028)
    M.tube('steel', [(.12,0,2.09),(.34,0,2.09)], .016, 8); M.tube('steel', [(.34,0,2.09),(.34,0,2.27)], .016, 8); M.tube('leather', [(.34,0,2.27),(.46,0,2.27)], .026, 10)   # the crank that winds it
    for k in range(3): a = k*tau/3; M.tube('steel', [(.13*cos(a),.13*sin(a),1.95),(.13*cos(a),.13*sin(a),.60)], .010, 6)
    M.part('ram', (0,0,.9)); M.lathe('concrete', (0,0,.60), [(.07,0),(.27,.015),(.315,.07),(.32,.20),(.285,.30),(.17,.345),(.07,.35)], 36); M.lathe('copper', (0,0,.71), [(.316,-.03),(.336,-.02),(.336,.02),(.316,.03)], 36); M.lathe('leather', (0,0,.58), [(.07,0),(.22,0),(.25,.02),(.22,.035)], 28)
    for k in range(3): a = k*tau/3; M.lathe('steel', (.13*cos(a),.13*sin(a),.94), [(.028,-.03),(.034,0),(.028,.05),(.012,.05)], 14)

@model
def wall(M): M.box('concrete', (0,0,-.8), (1.98,1.98,3.4), taper=(1,.5), bevel=.06); M.box('concrete2', (0,0,2.55), (1.98,1.2,.35), bevel=.04); M.box('dark', (0,.86,1.5), (1.2,.06,.10), rot=(-10,0,0), bevel=.01)

@model
def turret(M):
    M.box('concrete', (0,0,-.5), (1.7,1.7,1.9), taper=(.6,.6), bevel=.07); M.part('head', (0,0,1.6)); M.ball('hull', (0,0,1.7), .58, (1,1.1,.75)); M.cyl('dark', (0,0,1.35), .42, .25)
    for s in (-1,1): M.cyl('steel', (s*.22,.4,1.75), .06, 1.2, rot=(-90,0,0), seg=12); M.cyl('dark', (s*.22,1.35,1.75), .09, .22, rot=(-90,0,0), seg=12)
    M.ball('glow', (0,.62,1.72), .07)

@model
def harpoon(M):
    plinth(M, 4, .3); M.lathe('concrete', (0,0,.25), [(1.6,0),(1.5,.4),(1.1,1.2),(1.0,1.3)], 32); M.part('head', (0,0,1.6)); M.box('hull', (0,-.3,1.5), (1.5,2.4,1.0), taper=(.8,.85), bevel=.12)
    for s in (-1,1): M.box('dark', (s*.95,-.2,1.3), (.35,1.6,1.5), taper=(.8,.6), bevel=.06)
    M.cyl('steel', (0,.6,2.05), .16, 2.8, rot=(-90,0,0)); M.lathe('dark', (0,3.3,2.05), [(.10,0),(.28,.2),(.02,1.1)], 6, rot=(-90,0,0)); M.lathe('copper', (0,-.9,2.55), [(.5,-.4),(.5,.4)], 24, rot=(0,90,0))

@model
def repair(M): M.box('concrete', (0,0,-.5), (1.5,1.5,1.3), taper=(.7,.7), bevel=.06); M.lathe('hull', (0,0,.75), [(.42,0),(.25,.4),(.17,2.9),(.3,3.1),(.3,3.3),(.01,3.5)], 20); M.lathe('glowblue', (0,0,3.9), [(.30,0),(.34,.03),(.30,.06)], 20); M.part('arm', (0,0,3.0)); M.box('steel', (0,.6,3.0), (.12,1.2,.12), bevel=.02); M.box('dark', (0,1.15,2.5), (.1,.1,.6), bevel=.02)

@model
def barracks(M):
    plinth(M, 6); M.box('concrete', (0,-.1,.3), (5.4,5.2,2.7), taper=(.8,.78), bevel=.12); M.box('concrete2', (0,-.1,2.95), (3.6,3.3,.7), taper=(.85,.85), bevel=.07); M.box('dark', (0,2.15,.35), (1.3,.8,2.0), taper=(.9,.8), bevel=.05)
    for s in (-1,1):
        for y in (-1.3,0,1.3): M.box('dark', (s*2.38,y,1.4), (.3,.22,1.0), rot=(0,-s*12,0), bevel=.03)
        M.box('house', (s*1.45,2.32,.9), (.6,.05,1.7), rot=(12,0,0), bevel=.01); M.cyl('dark', (s*2.3,2.3,0), .05, 4.4, seg=8)

@model
def catapult(M):
    plinth(M, 4, .3); M.box('hull', (0,-.9,.25), (2.6,1.8,.9), taper=(.9,.8), bevel=.08); [M.box('concrete', (s*1.35,-.2,.25), (.5,2.8,2.0), taper=(.6,.5), bevel=.07) for s in (-1,1)]; M.cyl('steel', (-1.5,-.2,1.75), .14, 3.0, rot=(0,90,0))
    M.part('arm', (0,-.2,1.75)); M.box('hull2', (0,.75,1.62), (.5,3.6,.3), taper=(1,1), bevel=.05); M.lathe('dark', (0,2.0,1.9), [(.02,0),(.7,.08),(.85,.3),(.78,.3),(.6,.14)], 24); M.box('dark', (0,-1.3,1.1), (1.1,.8,1.1), bevel=.07)

@model
def shrine(M):
    plinth(M, 6, .3); [M.box('concrete2', (0,0,.3+i*.28), (5.2-i*.9,5.2-i*.9,.3), bevel=.03) for i in range(3)]
    for s in (-1,1): M.box('concrete', (s*1.15,0,1.1), (.9,1.6,5.4), taper=(.5,.5), shift=(-s*.35,0), rot=(0,0,0), bevel=.08)
    M.box('concrete', (0,0,5.6), (2.1,1.0,.6), taper=(.6,.7), bevel=.06); M.ball('glow', (0,0,3.7), .42); M.lathe('gold', (0,0,3.7), [(.70,-.03),(.76,0),(.70,.03),(.66,0)], 40, rot=(90,0,0)); [M.cyl('white', (2.0*cos(a),2.0*sin(a),.55), .07, .3+.2*R.random(), seg=8) for a in [i*.7 for i in range(9)]]

@model
def dock(M):
    M.box('concrete2', (0,0,-.8), (7.9,7.9,1.1), taper=(.97,.97), bevel=.08); M.lathe('dark', (0,0,.28), [(3.1,0),(3.1,.06),(2.9,.06),(2.9,0)], 56); M.lathe('glow', (0,0,.29), [(2.3,0),(2.3,.05),(2.2,.05),(2.2,0)], 56)
    for s in (-1,1): M.box('concrete', (s*3.3,-2.8,.25), (1.1,1.6,6.4), taper=(.5,.45), shift=(-s*.2,.35), bevel=.09)
    M.box('hull', (0,-2.5,6.2), (6.6,1.3,.8), taper=(.96,.7), bevel=.08); M.tube('dark', [(0,-2.5,6.3),(0,-1.4,6.1),(0,-.8,5.0),(0,-.8,4.0)], .14)

@model
def statue(M):
    # hooded colossus, 27 m
    M.box('concrete2', (0,0,-1), (11.8,11.8,2.6), taper=(.94,.94), bevel=.12); M.box('concrete2', (0,0,1.6), (9.4,9.4,1.4), taper=(.92,.92), bevel=.1)
    M.cloth('concrete', [(20.5,1.9,1.5,0),(18.5,3.0,2.0,0),(14,3.1,2.3,.1),(8,3.4,2.7,.2),(3,4.0,3.3,.3)], 72, 13, .28); M.lathe('concrete', (0,.1,19.5), [(1.9,0),(1.75,1.4),(1.6,3.0),(1.2,4.4),(.5,5.3),(.01,5.5)], 40); M.ball('dark', (0,.75,22.0), 1.15, (.85,.8,1.35)); M.ball('concrete', (0,1.0,21.9), .85, (.75,.8,1.25))
    for s in (-1,1): M.tube('concrete', [(s*2.6,0,18.6),(s*3.6,1.2,15.5),(s*2.2,2.9,13.8),(s*.5,3.5,14.2)], .95, 20, .55); M.ball('glowblue', (s*.27,1.62,22.15), .10)
    M.box('steel', (0,3.7,3.2), (.55,.22,12), taper=(1,1), bevel=.05); M.box('gold', (0,3.7,14.6), (2.2,.4,.35), bevel=.05); M.cyl('leather', (0,3.7,14.9), .22, 1.6)

@model
def crate(M):
    plinth(M, 4, .2); M.box('hull', (0,0,.18), (3.4,3.4,2.0), taper=(.94,.94), bevel=.1); [M.box('hull2', (s*1.05,0,.18), (.26,3.5,2.08), taper=(1,.94), bevel=.03) for s in (-1,1)]; M.box('dark', (0,1.68,.9), (.8,.08,.4), bevel=.02)
@model
def port(M): M.box('concrete2', (0,0,-.5), (1.94,1.94,.85), bevel=.04); M.box('hull', (0,-.35,.3), (1.6,1.1,1.2), taper=(.9,.7), bevel=.07); M.box('dark', (0,.35,.33), (1.0,.7,.5), bevel=.03); M.box('glowblue', (0,.18,1.05), (.8,.04,.06), bevel=0)

def arc(r, a, b, n, c, s): return [(c[0]-s*r*sin(a+(b-a)*i/n), c[1]-r*cos(a+(b-a)*i/n)) for i in range(n+1)]
def beltlegs(M):
    for y in (-.62,.62): [M.box('concrete2', (s*.80,y,-.5), (.24,.26,.52), taper=(.7,.7), bevel=.02) for s in (-1,1)]; M.box('dark', (0,y,-.06), (1.5,.07,.10), bevel=.01)
def beltbase(M, m, light):
    """A rubber belt on rollers between two steel channels. The shader moves the slot `belt` and its chevrons."""
    M.fine = .7; beltlegs(M); M.box('belt', (0,0,.205), (1.46,2.0,.075), bevel=0)
    for y in (-.75,-.25,.25,.75): M.cyl('steel', (-.76,y,.125), .07, 1.52, rot=(0,90,0), seg=10, bevel=0)
    for s in (-1,1):
        M.box(m, (s*.86,0,.02), (.07,2.0,.36), bevel=0); M.box(m, (s*.82,0,.375), (.17,2.0,.035), bevel=.008); M.box(m, (s*.90,0,.02), (.12,2.0,.035), bevel=0)
        for y in (-.75,-.25,.25,.75): M.cyl('dark', (s*.895-.02,y,.125), .05, .04, rot=(0,90,0), seg=8, bevel=0)
        for y in (-.5,.5): M.poly('gold', [(-.045,-.10),(0,-.05),(.045,-.10),(.045,.03),(0,.10),(-.045,.03)], .008, (s*.82,y,.41), bevel=0)
        if light: M.box(light, (s*.925,0,.23), (.03,1.7,.05), bevel=0)
@model
def belt1(M): beltbase(M, 'hull', None)
@model
def belt2(M): beltbase(M, 'hull2', 'glow')
@model
def belt3(M): beltbase(M, 'dark', 'glowblue')
def corner(M, s):
    """Belt fed from the side: s=1 enters from the right (+X), leaves to the front (+Y)."""
    M.fine = .6; c = (s*1.,1.); q = pi/2; ring = lambda r0, r1, n=12: arc(r1, 0, q, n, c, s) + arc(r0, q, 0, n, c, s); M.box('concrete2', (-s*.62,-.62,-.5), (.3,.3,.52), rot=(0,0,45), taper=(.7,.7), bevel=.02); M.box('concrete2', (s*.72,.72,-.5), (.3,.3,.52), taper=(.7,.7), bevel=.02)
    M.poly('belt', ring(.27,1.73), .075, (0,0,.205), bevel=0)
    for r in (.14,1.86): M.poly('hull', ring(r-.035,r+.035), .36, (0,0,.02), bevel=0); M.poly('hull', ring(max(r-.085,.02),r+.085) if r > 1 else ring(r-.05,r+.12), .035, (0,0,.375), bevel=.008)
    for i in range(4): a = (i+.5)*q/4; x, y = c[0]-s*sin(a), c[1]-cos(a); M.tube('steel', [(c[0]-s*.2*sin(a),c[1]-.2*cos(a),.125),(c[0]-s*1.8*sin(a),c[1]-1.8*cos(a),.125)], .065, 8)
    for a in (.4,1.17): x, y = c[0]-s*1.86*sin(a), c[1]-1.86*cos(a); M.poly('gold', [(-.045,-.10),(0,-.05),(.045,-.10),(.045,.03),(0,.10),(-.045,.03)], .008, (x,y,.41), rot=(0,0,s*(90-math.degrees(a))), bevel=0)
@model
def corner_l(M): corner(M, -1)
@model
def corner_r(M): corner(M, 1)
@model
def arrow(M): M.poly('glow', [(-.5,-.55),(0,-.15),(.5,-.55),(.5,.05),(0,.55),(-.5,.05)], .10, (0,0,0), bevel=.02)
@model
def splitter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05, plain=True); M.box('dark', (0,0,.4), (1.3,1.3,.12), bevel=.03); M.lathe('steel', (0,0,.5), [(.5,0),(.45,.12),(.01,.16)], 24); [M.box('glow', (.75*cos(a),.75*sin(a),.41), (.08,.3,.04), rot=(0,0,math.degrees(a)), bevel=0) for a in (0,pi/2,pi,-pi/2)]
@model
def sorter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05, plain=True); [M.box('hull2', (s*.8,0,.3), (.25,1.4,.9), bevel=.04) for s in (-1,1)]; M.box('hull2', (0,0,1.1), (1.9,1.0,.28), bevel=.05); M.box('glowblue', (0,.52,1.18), (.9,.03,.08), bevel=0); M.box('belt', (0,0,.38), (1.2,1.9,.06), bevel=0)
@model
def tunnel(M): M.box('concrete', (0,-.35,-.6), (1.96,1.25,1.75), taper=(.9,.6), bevel=.06); M.box('dark', (0,.28,.05), (1.4,.7,.7), bevel=.03); [M.box('hull', (s*.86,.5,-.4), (.12,1.0,.81), bevel=.02) for s in (-1,1)]; M.box('belt', (0,.5,.205), (1.46,1.0,.075), bevel=0)

@model
def harvester(M):
    # 12 m crawler. A beetle: overlapping shell plates over an open engine bay, four track units on arms, a wide intake in front.
    L = Loft([(-5.1,1.7,.7,.5,3.3,3.2),(-4.4,2.45,1.7,.9,3.1,3.4),(-2.6,2.75,2.35,1.1,3.0,3.6),(-.4,2.75,2.5,1.1,2.95,3.6),(1.6,2.6,2.05,1.1,2.9,3.6),(3.0,2.35,1.35,1.0,2.8,3.8),(3.9,2.05,.75,.8,2.7,4.0)])
    skin(M, 'dark', L, 26, 40); rng = random.Random(2)
    for i in range(6):   # the back shell: six bands, each lying over the one behind it
        u0 = .35+i*.92; plates(M, 'hull', L, [u0, u0+1.02], [.035+k*.0775 for k in range(13)], gap=.035, off=.03+.02*(i % 2), thick=.10, cham=.03, nu=4, nv=3, jitter=.015, skip=lambda _, j, i=i: (i in (1, 2, 3) and j in (0, 11)) or (i == 4 and j in (5, 6)), rng=rng)
    plates(M, 'hull2', L, [.5, 1.5, 2.5, 3.5, 4.5, 5.4], [.54, .60, .66], gap=.05, off=.02, thick=.06, nu=3, nv=2, rng=rng); plates(M, 'hull2', L, [.5, 1.5, 2.5, 3.5, 4.5, 5.4], [.84, .90, .96], gap=.05, off=.02, thick=.06, nu=3, nv=2, rng=rng)
    M.box('dark', (0,-.6,1.35), (3.4,7.6,.7), bevel=.06)
    # spine: conveyor housing with louvres
    M.box('hull2', (0,-1.6,5.25), (1.15,5.2,.42), taper=(.78,.94), bevel=.05); ribs(M, 'dark', 0, -1.6, 5.62, .72, 14, .10, .10, .33, 'y')
    # bridge
    B = Loft([(1.0,.9,.7,.4,4.75,3.4),(1.6,1.35,.85,.6,4.75,3.6),(2.6,1.45,.80,.7,4.65,3.8),(3.25,1.30,.55,.6,4.55,4.0)]); skin(M, 'hull2', B, 10, 32); plates(M, 'hull', B, [.1, 1.0, 1.9, 2.75], [.03, .12, .20, .30, .38, .47], gap=.03, off=.0, thick=.05, nu=3, nv=2, rng=rng)
    for i in range(5): x = -.98+i*.49; M.box('glass', (x,3.22+.05*(2-abs(i-2)),4.34), (.44,.10,.52), rot=(-14,0,-(i-2)*7), bevel=.02, plain=True); M.box('hull2', (x-.245,3.27+.03*(2-abs(i-2.5)),4.30), (.05,.12,.60), rot=(-14,0,0), bevel=.01)
    M.box('hull', (0,3.42,4.92), (2.85,.62,.10), rot=(-8,0,0), bevel=.03); M.box('hull2', (0,3.38,4.18), (2.8,.35,.12), bevel=.03)
    for s in (-1, 1):
        M.tube('dark', [(s*1.2,1.4,5.5),(s*1.2,1.2,6.4)], .03, 6); lamp(M, (s*1.05,3.72,5.06), .10); lamp(M, (s*1.8,3.98,3.12), .19); lamp(M, (s*1.32,4.05,3.02), .12)
        # engine bay: pipes, tanks, tie rods seen under the lifted shell
        for z, r in ((2.35,.13),(2.72,.09),(2.05,.07)): M.tube('copper' if z == 2.35 else 'steel', [(s*2.05,-3.9,z+.3),(s*2.62,-3.3,z),(s*2.70,-.2,z),(s*2.62,2.2,z),(s*2.1,3.0,z+.1)], r, 10)
        for y in (-2.6,-1.2,.2): M.lathe('hull2', (s*2.62,y,3.30), [(.02,-.60),(.24,-.56),(.30,-.44),(.30,.44),(.24,.56),(.02,.60)], 18, rot=(-90,0,0)); M.box('steel', (s*2.62,y-.3,2.98), (.66,.06,.64), bevel=.01); M.box('steel', (s*2.62,y+.3,2.98), (.66,.06,.64), bevel=.01)
        rail(M, [(s*1.5,1.0,5.05),(s*1.95,.2,5.0),(s*2.0,-2.6,5.0),(s*1.5,-3.7,4.95)], .8); ladder(M, (s*2.95,1.45,1.75), (s*2.35,1.05,4.65), side=(0,1,0)); hose(M, (s*2.5,2.5,3.3), (s*2.15,4.6,2.0), .25, .05); hose(M, (s*2.35,2.5,3.1), (s*2.0,4.6,1.8), .30, .04)
        # track units
        for y in (2.35,-3.05):
            M.tube('dark', [(s*1.6,y,1.75),(s*2.75,y,1.05)], .34, 14); M.box('hull', (s*2.75,y,1.28), (1.22,3.0,.42), taper=(.82,.72), bevel=.06); M.box('hull2', (s*2.75,y,.98), (1.02,2.5,.34), bevel=.03)
            path = []; n = 30; hl, rr = 1.45, .56
            for i in range(240):
                t = i/240*(4*hl+tau*rr); q = 2*hl
                if t < q: path.append((-hl+t, .06, 0))
                elif t < q+pi*rr: a = (t-q)/rr; path.append((hl+rr*sin(a), .06+rr-rr*cos(a), a))
                elif t < 2*q+pi*rr: path.append((hl-(t-q-pi*rr), .06+2*rr, pi))
                else: a = (t-2*q-pi*rr)/rr; path.append((-hl-rr*sin(a), .06+rr+rr*cos(a), pi+a))
            for i in range(n):
                py, pz, a = path[int(i*240/n)]; M.box('rubber', (s*2.75,y+py+sin(a)*.0,pz), (.98,.235,.09), rot=(math.degrees(a),0,0), bevel=.012); M.box('dark', (s*2.75,y+py+.045*sin(a),pz-.045*cos(a)), (.86,.05,.05), rot=(math.degrees(a),0,0), bevel=0)
            for k in (-1.45,1.45): M.lathe('dark', (s*2.75,y+k,.62), [(.10,-.30),(.42,-.28),(.47,-.18),(.47,.18),(.42,.28),(.10,.30)], 20, rot=(0,90,0)); M.bolts('steel', (s*3.05,y+k,.62), .28, 8, .03, (0,90,0), .03)
            for k in (-.88,-.30,.30,.88): M.lathe('dark', (s*2.75,y+k,.40), [(.06,-.32),(.25,-.30),(.28,-.20),(.28,.20),(.25,.30),(.06,.32)], 16, rot=(0,90,0)); M.cyl('steel', (s*3.04,y+k,.40), .09, .06, rot=(0,90,0), seg=10, bevel=0)
        ram(M, (s*2.1,.7,2.1), (s*2.7,1.7,1.45), .11); ram(M, (s*2.1,-1.3,2.1), (s*2.7,-2.3,1.45), .11)
        # intake arms
        M.poly('hull', [(2.6,2.55),(4.2,2.25),(5.9,1.15),(6.15,.72),(5.9,.32),(5.3,.28),(4.7,.85),(2.6,1.55)], .16, (s*2.72-.08,0,0), (90,0,90), .03); M.poly('hull2', [(3.0,2.25),(4.2,1.95),(5.5,1.05),(4.9,1.0),(3.0,1.75)], .22, (s*2.72-.11,0,0), (90,0,90), .02); M.lathe('steel', (s*2.84,5.4,.75), [(.02,-.05),(.30,-.03),(.30,.03),(.02,.05)], 20, rot=(0,90,0)); M.bolts('dark', (s*2.86,5.4,.75), .20, 6, .035, (0,90,0), .05); ram(M, (s*1.95,3.5,2.9), (s*2.35,5.1,1.75), .12)
    # intake hood: a curved lip over the drum
    H = Loft([(3.6,2.45,.30,.25,2.35,5),(4.5,2.6,.32,.22,2.15,5),(5.4,2.6,.26,.18,1.78,5),(6.05,2.5,.16,.12,1.42,5)]); skin(M, 'dark', H, 8, 24); plates(M, 'hull', H, [.05, 1.0, 2.0, 2.95], [.06, .155, .25, .345, .44], gap=.03, off=0, thick=.05, nu=3, nv=2, rng=rng)
    M.box('dark', (0,4.1,.55), (4.7,.5,1.5), taper=(1,.7), bevel=.04); [M.box('steel', (-2.2+i*.4,5.98,1.28), (.10,.34,.10), rot=(-38,0,0), bevel=.012) for i in range(12)]
    # stacks, mast, house plate
    for x, h in ((-1.1,2.0),(0,2.35),(1.1,2.0)):
        M.lathe('dark', (x,-4.05,4.35), [(.40,0),(.42,.25),(.31,.35),(.30,h-.35),(.39,h-.25),(.40,h),(.30,h),(.26,h-.5)], 20, rot=(9,0,0)); [M.lathe('steel', (x,-4.05-.16*(.55+k*.4),4.35+.55+k*.4), [(.31,0),(.345,.02),(.345,.07),(.31,.09)], 20, rot=(9,0,0)) for k in range(3)]
    M.box('dark', (0,-4.72,3.0), (2.6,.5,1.25), taper=(.9,.6), bevel=.05); vent(M, (0,-5.02,3.05), 2.3, 1.05, 8, 180, 'steel'); M.box('house', (0,-5.16,2.45), (2.0,.05,.42), bevel=.01)
    M.tube('dark', [(1.0,-.2,5.4),(1.0,-.25,8.0)], .045, 8, .018); M.ball('glow', (1.0,-.25,8.03), .07, seg=10); M.tube('steel', [(.7,-.24,7.2),(1.3,-.24,7.2)], .015, 5); M.lathe('hull2', (-.95,-.1,5.35), [(.30,0),(.30,.12),(.12,.18),(.12,.5)], 16); M.box('hull', (-.95,-.1,5.85), (1.2,.12,.18), rot=(0,0,20), bevel=.02)
    M.part('drum', (0,5.4,.75)); M.lathe('dark', (0,5.4,.75), [(.18,-2.6),(.44,-2.58),(.46,-2.4),(.40,-2.35),(.40,2.35),(.46,2.4),(.44,2.58),(.18,2.6)], 24, rot=(0,90,0))
    for r in range(15):   # picks wound in two spirals from the middle outward
        for k in range(3): t = k/3*tau+abs(r-7)*.38; x = -2.24+r*.32; M.box('hull2', (x,5.4+.38*cos(t),.75+.38*sin(t)), (.13,.13,.12), rot=(math.degrees(t)-90,0,0), bevel=.01); M.box('steel', (x,5.4+.48*cos(t),.75+.48*sin(t)), (.07,.10,.22), taper=(.5,.15), rot=(math.degrees(t)-64,0,0), bevel=0)

def tri(M, m, p, thick):
    """Flat three sided pane, p counterclockwise seen from outside."""
    import bmesh; bm = bmesh.new(); n = (p[1]-p[0]).cross(p[2]-p[0]).normalized(); g = (p[0]+p[1]+p[2])/3; a = [bm.verts.new(q) for q in p]; b = [bm.verts.new(q-n*thick) for q in p]; bm.faces.new(a)
    for i in range(3): bm.faces.new((a[i], b[i], b[(i+1) % 3], a[(i+1) % 3]))
    M._add(bm, m, (0,0,0), (0,0,0), 0)
def film(M, rows):
    """Skin between two edges: one sheet, seen from both sides."""
    import bmesh; bm = bmesh.new(); R = [[bm.verts.new(a), bm.verts.new(b)] for a, b in rows]
    for a, b in zip(R, R[1:]): bm.faces.new((a[0], b[0], b[1], a[1]))
    M._add(bm, 'film', (0,0,0), (0,0,0), 0)
THOPTER_WINGS = ((1.30,2.66),(.36,2.74),(-.58,2.70)); THOPTER_SPAN = (8.2,8.8,7.8)   # hinge (y, z) of the three blades on a side, their length
THOPTER_LEGS = (('A',(.58,1.95,1.52),(1.50,2.45,1.98),(1.95,3.05,.05)),('B',(.56,-.95,1.72),(1.52,-1.60,2.02),(2.05,-2.35,.05)))   # hip, knee, foot
class Facet:
    """Body of flat faces along Y. secs from back to front: (y, keel, low, chine, shoulder, ridge), each (half width, z). Face 0 lies right over the chine, 2 on top, 7 is the belly."""
    def __init__(s, secs, cx=0.):
        s.k = []
        for y, k, l, c, h, r in secs: R = [c, h, r]; s.k.append([Vector((cx+x, y, z)) for x, z in R + [(-x, z) for x, z in R[::-1]] + [(-l[0], l[1]), (-k[0], k[1]), k, l]])
        s.n = len(secs)-1; s.m = 10
    def __call__(s, u, v): u = min(max(u, 0), s.n); i = min(int(u), s.n-1); v = v % 1*s.m; j = int(v); a, b = (s.k[q][j].lerp(s.k[q][(j+1) % s.m], v-j) for q in (i, i+1)); return a.lerp(b, u-i)
    def cell(s, i, j): a, b = s.k[i], s.k[i+1]; q = (j+1) % s.m; return Quad(a[j], b[j], b[q], a[q])
    def core(s, M, m, sink=.02):   # the closed body under the plates
        import bmesh; bm = bmesh.new(); R = []
        for ring in s.k: c = sum(ring, Vector())/s.m; R.append([bm.verts.new(p-(p-c).normalized()*sink) for p in ring])
        for a, b in zip(R, R[1:]):
            for j in range(s.m): q = (j+1) % s.m; bm.faces.new((a[j], b[j], b[q], a[q]))
        bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), 0)
def pane(M, m, Q, r=(0,1,0,1), gap=.02, off=0., thick=.03, cham=.012):
    """One flat plate on part r of a patch, gap in metres."""
    w, h = Q.size(); a, b, c, d = r; plate(M, m, Q, (a+gap/w/2, b-gap/w/2, c+gap/h/2, d-gap/h/2), off, thick, cham)
def foil(M, m, secs, bevel=0.):
    """Solid blade with a diamond section. secs: [(leading point, trailing point, thickness, up)]"""
    import bmesh; bm = bmesh.new(); R = []
    for a, b, t, up in secs: a, b, up = Vector(a), Vector(b), Vector(up); c = a.lerp(b, .38); R.append([bm.verts.new(q) for q in (a, c+up*t/2, b, c-up*t/2)])
    for a, b in zip(R, R[1:]):
        for j in range(4): q = (j+1) % 4; bm.faces.new((a[j], b[j], b[q], a[q]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)

@model
def thopter(M):
    # a dragonfly in armour: flat faceted plates, a glass head, a thin tail, six rigid blades on two gearboxes, four folding legs
    # Hinges here are read back by scripts/client/flyer.gd. Wings are built straight out to the side, legs standing.
    rng = random.Random(5); up = Vector((0,0,1))
    B = Facet([(-2.1,(.13,1.86),(.27,1.93),(.37,2.16),(.30,2.40),(.13,2.52)),(-1.1,(.26,1.54),(.54,1.68),(.74,2.10),(.60,2.60),(.24,2.84)),(.4,(.32,1.34),(.68,1.54),(.90,2.06),(.72,2.70),(.28,2.98)),(1.6,(.30,1.27),(.64,1.46),(.86,2.00),(.70,2.64),(.26,2.94)),
        (2.15,(.28,1.25),(.62,1.42),(.90,1.94),(.73,2.55),(.23,2.84)),(3.05,(.25,1.21),(.58,1.36),(.89,1.80),(.69,2.37),(.18,2.65)),(3.95,(.19,1.23),(.46,1.33),(.71,1.66),(.53,2.06),(.13,2.26)),(4.65,(.13,1.30),(.31,1.37),(.48,1.57),(.35,1.82),(.09,1.93)),(5.0,(.06,1.40),(.13,1.43),(.20,1.52),(.14,1.62),(.04,1.66))])
    B.core(M, 'inner')
    for i in range(B.n):
        for j in range(10):
            Q = B.cell(i, j); w, h = Q.size()
            if 4 <= i <= 6 and j in (0,1,3,4,5,9): continue   # glass
            m = 'armour' if j in (0,1,2,3,4) else 'armour2'
            if w > 1.1 and h > .25:
                t = rng.choice((.36,.62)); [pane(M, m if rng.random() > .3 else 'armour2', Q, r, .014, 0, .024+.012*rng.random()) for r in ((0,t,0,1),(t,1,0,1))]
                x = (t+1)/2 if t < .5 else t/2; pane(M, 'armour2', Q, (x-.13/w*1.4, x+.13/w*1.4, .5-.10/h, .5+.10/h), 0, .035, .012, .008); [pane(M, 'steel', Q, (x+k*.15/w-.012/w, x+k*.15/w+.012/w, .5+q*.075/h-.012/h, .5+q*.075/h+.012/h), 0, .035, .010, .004) for k in (-1,1) for q in (-1,1)]
            else: pane(M, m, Q, gap=.016, thick=.026+.010*rng.random())
    # head: every pane is broken over a point in its middle, like the eye of an insect
    for i in (4, 5, 6):
        for j in (0,1,3,4,5,9):
            Q = B.cell(i, j); low = j in (5, 9); c = Q.c; mid = Q(.5, .5) + (c[1]-c[0]).cross(c[3]-c[0]).normalized()*(.030 if low else .065)
            for a, b in ((0,1),(1,2),(2,3),(3,0)):
                T = [c[a], c[b], mid]; g = sum(T, Vector())/3; n = (T[1]-T[0]).cross(T[2]-T[0]).normalized(); T = [p+(g-p).normalized()*.022 for p in T]; tri(M, 'glass', [p+n*.012 for p in T], .03)
        for j in (0,1,3,4,5,9): a, b = B.k[i][j], B.k[i+1][j]; M.tube('blade', [a, b], .021, 5)
        ring = B.k[i]; [M.tube('blade', [ring[j], ring[(j+1) % 10]], .030 if i > 4 else .045, 5) for j in (0,1,3,4,5,9)]
    ring = B.k[7]; [M.tube('blade', [ring[j], ring[(j+1) % 10]], .028, 5) for j in range(10)]
    # tail: long armoured segments, each a little wider at its end than the start of the next
    n = 6; ys = [-1.85-6.35*(k/n)**.94 for k in range(n+1)]; rad = lambda y: .345-.255*((-1.85-y)/6.35)**.8; zc = lambda y: 2.18+.0062*(y+1.85)**2
    def sec(y, r): z = zc(y); return (y, (r*.34,z-r*.92), (r*.78,z-r*.60), (r*1.02,z+r*.05), (r*.70,z+r*.66), (r*.24,z+r*1.0))
    M.tube('inner', [(0,y,zc(y)) for y in ys], .27, 10, .06)
    for a, b in zip(ys, ys[1:]):
        r0, r1 = rad(a), rad(b); S = Facet([sec(b+.05, r1*1.09), sec((a+b)/2, (r0+r1)*.51), sec(a-.035, r0*.97)]); S.core(M, 'inner', .012); [pane(M, 'armour' if q < 5 else 'armour2', S.cell(k, q), gap=.010, thick=.016, cham=.007) for q in range(10) for k in (0, 1)]
        foil(M, 'blade', [((0,a-.12,zc(a)+r0*.92),(0,b+.10,zc(b)+r1*1.0),.05,(1,0,0)),((0,a-.45,zc(a)+r0*1.0+.07),(0,b+.12,zc(b)+r1*1.0+.05),.012,(1,0,0))])
    e = zc(-8.2)
    for s in (-1, 1): foil(M, 'blade', [((s*.05,-7.35,e+.03),(s*.05,-8.15,e+.03),.07,(0,0,1)),((s*.98,-8.25,e+.46),(s*.98,-8.60,e+.46),.03,(0,0,1)),((s*1.20,-8.62,e+.55),(s*1.20,-8.76,e+.55),.010,(0,0,1))]); foil(M, 'blade', [((s*.04,-7.6,e-.02),(s*.04,-8.15,e-.02),.05,(0,0,1)),((s*.44,-8.25,e-.40),(s*.44,-8.5,e-.40),.015,(0,0,1))])
    M.lathe('armour2', (0,-8.2,e), [(.10,0),(.10,.12),(.05,.34),(.012,.62)], 8, rot=(90,0,0)); M.ball('glow', (0,-8.28,e+.10), .035, (1,1.6,.6), 8)
    # spine: gearbox cooler between the wings
    M.box('dark', (0,.35,2.98), (.50,2.0,.16), taper=(.7,.86), bevel=.03, plain=True); [M.box('steel', (0,-.45+k*.16,3.10), (.30,.045,.07), rot=(28,0,0), bevel=.006) for k in range(11)]; foil(M, 'blade', [((0,1.30,2.95),(0,-1.0,2.86),.12,(1,0,0)),((0,.55,3.30),(0,-1.05,3.02),.04,(1,0,0))])
    M.tube('dark', [(.13,-.9,2.95),(.13,-1.25,3.75)], .014, 5, .005)
    # chin: sensor ball, two probes like jaws
    M.lathe('armour2', (0,3.75,1.24), [(.19,0),(.21,-.05),(.17,-.12)], 10); M.ball('dark', (0,3.77,1.10), .145, seg=14); M.ball('glass', (0,3.86,1.06), .085, seg=10)
    for s in (-1, 1):
        M.cur = M.parts['body']; M.tube('dark', [(s*.17,4.55,1.38),(s*.20,5.0,1.30)], .040, 7, .032); M.tube('dark', [(s*.20,4.95,1.31),(s*.19,5.75,1.24)], .024, 6, .010)
        M.box('dark', (s*.335,4.20,1.24), (.17,.16,.12), bevel=.02); lamp(M, (s*.335,4.29,1.30), .055)
        # shoulder gearbox: one long faceted housing, the wings come out of three collars
        G = Facet([(-1.75,(.07,2.38),(.12,2.42),(.14,2.52),(.11,2.62),(.05,2.66)),(-1.05,(.14,2.30),(.26,2.40),(.30,2.64),(.22,2.88),(.10,2.96)),(.4,(.17,2.26),(.31,2.38),(.36,2.68),(.26,2.98),(.11,3.08)),(1.55,(.14,2.28),(.27,2.38),(.31,2.62),(.22,2.86),(.09,2.94)),(2.25,(.05,2.38),(.10,2.41),(.12,2.48),(.09,2.55),(.04,2.58))], s*.80)
        G.core(M, 'inner')
        for i in range(G.n):
            for j in range(10):
                Q = G.cell(i, j); side = j in ((0, 9) if s > 0 else (4, 5)); hid = j in ((4, 5) if s > 0 else (0, 9))
                if hid: continue
                if i in (1, 2) and not side and Q.size()[1] > .15: [pane(M, 'armour', Q, r, .014, 0, .022+.012*rng.random()) for r in ((0,.5,0,1),(.5,1,0,1))]
                else: pane(M, 'armour' if not side else 'armour2', Q, gap=.014, thick=.024)
        for k, (y, z) in enumerate(THOPTER_WINGS):
            M.lathe('blade', (s*1.02,y,z), [(.27,0),(.27,.09),(.22,.16),(.19,.16),(.17,.05)], 12, rot=(0,s*90,0)); M.ball('dark', (s*1.10,y,z), .155, seg=14); M.bolts('steel', (s*1.125,y,z), .235, 6, .015, (0,s*90,0), .015)
            hose(M, (s*.82,y+.32,z+.12), (s*1.08,y+.18,z+.08), -.04, .014, n=5)
        # intake: a wedge that grows out of the flank and opens forward, exhaust slots behind it
        W = [(-.35,.80,.84,1.80,1.98),(.7,.80,1.05,1.64,2.10),(1.62,.78,1.16,1.60,2.16)]; ring = lambda q, g=0.: [Vector(p) for p in ((s*q[1],q[0],q[3]+g),(s*(q[2]-.10),q[0],q[3]+g),(s*(q[2]-g),q[0],q[3]+.12+g),(s*(q[2]-g),q[0],q[4]-.10-g),(s*(q[2]-.14),q[0],q[4]-g),(s*q[1],q[0],q[4]-g))]
        for a, b in zip(W, W[1:]):
            A, D = ring(a), ring(b)
            for k in range(5): Q = Quad(A[k], D[k], D[k+1], A[k+1]) if s > 0 else Quad(D[k], A[k], A[k+1], D[k+1]); pane(M, 'armour2' if k in (0, 4) else 'armour', Q, gap=.006, thick=.03, cham=.010)
        A = ring(W[2]); M.box('inner', (s*.90,1.12,1.70), (.36,.78,.36), bevel=.01, plain=True); [M.tube('blade', [A[k], A[k+1]], .024, 5) for k in range(5)]; [M.box('dark', (s*(.86+.085*q),1.50,1.64), (.014,.14,.48), rot=(0,0,s*10), bevel=0) for q in range(4)]
        for q in range(4): M.box('dark', (s*(.80-.035*q),-.50-.17*q,1.94+.01*q), (.10,.09,.30), rot=(0,0,-s*20), bevel=.012, taper=(1,.7))
        M.lathe('dark', (s*.36,-1.72,2.38), [(.13,-.4),(.15,0),(.145,.30),(.115,.30),(.10,.05)], 8, rot=(90,0,0)); M.lathe('glow', (s*.36,-1.81,2.38), [(.02,0),(.095,.0),(.095,.01),(.02,.01)], 8, rot=(90,0,0))
        # legs: thigh and shin are parts of their own, hip sockets stay on the body
        for n, H, K, F in THOPTER_LEGS:
            H, K, F = (Vector((s*q[0], q[1], q[2])) for q in (H, K, F)); side = 'L' if s < 0 else 'R'; M.cur = M.parts['body']; M.ball('dark', H, .17, seg=14); M.lathe('armour2', H-Vector((s*.10,0,0)), [(.24,-.10),(.24,.06),(.18,.12)], 10, rot=(0,s*90,0))
            d = (K-H).normalized(); o = d.cross(up).normalized(); q = o.cross(d).normalized(); q = q if q.z > 0 else -q
            M.part('thigh'+n+side, H); foil(M, 'blade', [(H+d*.08+q*.09, H+d*.08-q*.11, .11, o),(H+d*.55+q*.15, H+d*.55-q*.13, .15, o),(K-d*.10+q*.09, K-d*.10-q*.08, .11, o)], .008); ram(M, H-q*.12+d*.12, K-q*.10-d*.12, .032); M.lathe('blade', K-o*.09, [(.02,0),(.08,0),(.095,.02),(.095,.16),(.08,.18),(.02,.18)], 10, rot=[math.degrees(a) for a in o.to_track_quat('Z','Y').to_euler()])
            d = (F-K).normalized(); o = d.cross(Vector((0,1,0))).normalized(); q = o.cross(d).normalized(); L = (F-K).length
            M.part('shin'+n+side, K); foil(M, 'blade', [(K-d*.10+q*.02, K-d*.10-q*.05, .05, o),(K+d*.10+q*.12, K+d*.10-q*.07, .10, o),(K+d*L*.40+q*.085, K+d*L*.40-q*.05, .09, o),(F-d*.42+q*.04, F-d*.42-q*.035, .05, o)], .006); M.tube('steel', [F-d*.50, F-d*.06], .030, 8); hose(M, K+q*.10, F-d*.45+q*.05, .02, .011, n=5); M.ball('dark', F-d*.07, .055, seg=10)
            f = 1 if K.y > 0 else -1
            for a, l in ((-22,.42),(22,.42),(180,.26)): a = math.radians(a); t = Vector((sin(a), cos(a)*f, 0)); c = Vector((F.x, F.y, .07)); x = Vector((t.y,-t.x,0)); foil(M, 'blade', [(c+x*.055+up*.02, c-x*.055+up*.02, .07, up),(c+t*l*.6+x*.05-up*.03, c+t*l*.6-x*.05-up*.03, .05, up),(c+t*l-up*.062, c+t*l+x*.01-up*.062, .008, up)])
        # wings: a solid forward spar, a dark film behind it in a thin frame. Straight edges, square cut tip.
        for k, (y, z) in enumerate(THOPTER_WINGS):
            J = Vector((s*1.10, y, z)); L = THOPTER_SPAN[k]; M.part('wing%d%s' % (k, 'L' if s < 0 else 'R'), J); X = Vector((s,0,0)); Y = Vector((0,1,0))
            E = [(.0,.09,.09),(.05,.10,.10),(.17,.25,.44),(.55,.22,.41),(.90,.13,.26),(1.0,-.06,.17)]   # share of the length, reach forward, reach back
            def edge(t, i): 
                for a, b in zip(E, E[1:]):
                    if t <= b[0]: return a[i]+(b[i]-a[i])*(t-a[0])/(b[0]-a[0])
                return E[-1][i]
            at = lambda t, v, h=0.: J + X*(t*L) + Y*(edge(t, 1)*(1-v)-edge(t, 2)*v) + up*(h+.10*sin(t*pi*.5))   # v 0 leading edge, 1 trailing edge
            T = [0,.05,.17,.36,.55,.73,.90,1.0]; foil(M, 'blade', [(at(t,0), at(t,.42 if t > .06 else 1), .13*(1-t)**.8+.014, up) for t in T]); foil(M, 'blade', [(at(t,-.03), at(t,.06), .030*(1-t)+.012, up) for t in T[2:]])
            M.lathe('blade', J, [(.075,.0),(.075,.24),(.10,.27),(.10,.36),(.06,.40)], 8, rot=(0,s*90,0))
            foil(M, 'blade', [(at(t,.95), at(t,1.02), .026*(1-t)+.010, up) for t in [.10]+T[2:]]); R = [.13+.0775*q for q in range(12)]
            for t in R: M.tube('dark', [at(t,.36,.004), at(min(t+.028,1),.98)], .013*(1-t*.5), 4)
            film(M, [(at(t,.38), at(t,1.0)) for t in [.10]+T[2:]])

@model
def carryall(M):
    # flying crane: broad shouldered lifting body with four ducted engines
    M.box('hull', (0,0,0), (4.2,11,1.7), taper=(.8,.9), bevel=.25); M.box('hull', (0,3.8,.5), (3.0,4.6,1.6), taper=(.7,.65), bevel=.22); M.box('glass', (0,5.7,1.0), (1.9,.6,.5), rot=(-24,0,0), bevel=.05); M.box('hull2', (0,-4.2,1.4), (2.6,3.4,1.4), taper=(.4,.7), shift=(0,-.6), bevel=.12)
    for s in (-1,1):
        M.box('hull', (s*4.4,.2,.75), (5.2,6.8,.55), taper=(.95,.75), rot=(0,s*7,0), bevel=.12)
        for y in (2.2,-2.4): M.lathe('hull2', (s*6.4,y,-.3), [(1.45,0),(1.7,.25),(1.72,1.3),(1.5,1.6),(1.3,1.5),(1.25,.1)], 36); M.lathe('dark', (s*6.4,y,.4), [(1.3,0),(1.3,.1),(.3,.35),(.02,.45)], 36); M.lathe('glow', (s*6.4,y,-.28), [(1.28,0),(1.34,.04),(1.28,.08)], 36)
        for y in (2.8,-2.8): M.tube('dark', [(s*1.6,y,.1),(s*2.6,y,-.9),(s*2.7,y,-2.6),(s*2.2,y,-3.2)], .2, 8)

HIDE = lambda q, n: n*(noise.fractal(q*.9, 1., 2., 4)*.10 + noise.noise(q*.35)*.16)
ROCKY = lambda q, n: n*(noise.fractal(q*1.7, 1., 2.1, 5)*.13)
def armour(M, L, us, n, off, thick, rng, lap=.35, keep=1.):
    """Overlapping horn plates around the body, every ring turned half a plate against the last."""
    for i, (a, b) in enumerate(us):
        for k in range(n):
            if rng.random() > keep: continue
            w = 1/n*(1.02+.12*rng.random()); v = (k+.5*(i % 2))/n + (rng.random()-.5)*.012; lift = thick*(.8+.6*rng.random())
            def P(u, q, a=a, b=b, v=v):   # a scale: broad where it grows, narrow and lifted at the free end
                t = min(max((u-a)/(b-a), 0), 1); q = v+(q-v)*(.30+.70*min(1, t*1.9)**.7); return L(u, q) + _norm(L, u, q)*(off + (1-t)*.16)
            plate(M, 'horn', P, (a, b, v-w/2, v+w/2), 0, lift, thick*.6, 6, 5, None, ROCKY)
def _norm(L, u, v): p = L(u, v); q = Vector((p.x, 0, p.z)); return q.normalized() if q.length > 1e-6 else Vector((0,0,1))
@model
def worm_head(M):
    # faces +Y. Horn plates lie over each other like slates, and the mouth is a beak of four parts that folds open.
    rng = random.Random(9); L = Loft([(-5.6,2.45,2.45,2.45,0,2),(-4.2,2.75,2.75,2.75,0,2),(-2.6,2.85,2.85,2.85,0,2),(-1.0,2.72,2.72,2.72,0,2),(.4,2.45,2.45,2.45,0,2),(1.3,2.15,2.15,2.15,0,2)]); skin(M, 'worm', L, 60, 96, warp=lambda q, n: HIDE(q, n) + n*.07*sin(q.y*9))
    armour(M, L, [(.0,1.5),(.75,2.3),(1.5,3.1),(2.3,3.9),(3.1,4.7),(3.9,4.98)], 12, .02, .17, rng); armour(M, L, [(4.45,5.0)], 16, .10, .10, rng)
    T = [(2.0,1.35),(1.85,.4),(1.55,-.9),(1.05,-2.4),(.5,-3.8),(.02,-4.6)]; M.lathe('wormin', (0,0,0), T, 72, rot=(-90,0,0), lobes=16, depth=.04, wild=.12, grain=2)
    for r_, (r, y, n) in enumerate([(1.86,.9,26),(1.72,.2,22),(1.55,-.6,18),(1.34,-1.4,14)]):   # hooks that point down the throat
        for i in range(n): t = (i+.5*(r_ % 2))/n*tau; c, q = cos(t), sin(t); M.tube('tooth', [(r*c,y,r*q),((r-.26)*c,y+.06,(r-.26)*q),((r-.40)*c,y-.22,(r-.40)*q),((r-.42)*c,y-.46,(r-.42)*q)], .085, 6, .008)
    for j in range(4):   # beak
        t = j*tau/4+tau/8; c, q = cos(t), sin(t); X, Z, Y = Vector((-q,0,c)), Vector((c,0,q)), Vector((0,1,0)); hinge = Z*2.12+Y*1.15; M.part('jaw%d' % j, hinge)
        def P(u, v, X=X, Z=Z, Y=Y):   # u 0..1 along the beak, v -1..1 across
            u = min(max(u, 0.), .9995); w = (1-u**5)**.5; a = v*w*tau/8*1.03; r = 2.20*(1-u**2.3)**.55+.02; return (X*sin(a)+Z*cos(a))*r + Y*(1.10+u*2.55)
        plate(M, 'horn', P, (0, .985, -1, 1), .0, .14, .05, 14, 12, Z, ROCKY); plate(M, 'wormin', P, (.0, .97, -.97, .97), .02, .05, .02, 12, 10, -Z)
        for k, (a, b) in enumerate(((.02,.42),(.30,.68),(.58,.90))): [plate(M, 'horn', P, (a, b, v-.36+.05*k, v+.36-.05*k), .13+.05*k, .13, .06, 6, 5, Z, ROCKY) for v in ((-.5,.5) if k == 0 else (0,))]
        for side in (-1, 1):
            for k in range(9): u = .08+k*.098; p = P(u, side*.93); d = (X*-side*.55-Z*.75).normalized(); l = .34*(1-.45*u); M.tube('tooth', [p-Z*.02, p+d*l*.6, p+d*l+Y*.10], .062*(1-.4*u), 6, .008)
        for k in range(5): u = .15+k*.15; [M.ball('wormin', P(u, v)-Z*.10, .10, (1,1.6,1), 8) for v in (-.3,.3)]
@model
def worm_seg(M):
    # one body ring, 3.4 m long, front +Y. Slates of horn over folded hide
    rng = random.Random(4); L = Loft([(-1.95,2.70,2.70,2.70,0,2),(-1.2,2.88,2.88,2.88,0,2),(0,2.94,2.94,2.94,0,2),(1.2,2.86,2.86,2.86,0,2),(1.9,2.62,2.62,2.62,0,2)]); skin(M, 'worm', L, 24, 72, warp=lambda q, n: HIDE(q, n)*.6 + n*.07*sin(q.y*8))
    armour(M, L, [(.05,2.0),(1.05,3.0),(2.0,3.95)], 12, .04, .17, rng)

@model
def shield(M): M.ball('glowblue', (0,0,0), 1, seg=24)
@model
def item(M): M.box('white', (0,0,0), (.62,.62,.42), taper=(.9,.9), bevel=.05); M.box('dark', (0,0,.12), (.65,.65,.05), bevel=.01)
@model
def pile(M): M.lathe('spice', (0,0,0), [(.36,0),(.30,.10),(.17,.24),(.05,.32),(.01,.33)], 14, lobes=3, depth=.07)
@model
def ingot(M): M.box('white', (0,-.16,0), (.7,.26,.16), taper=(.85,.7), bevel=.03); M.box('white', (0,.16,0), (.7,.26,.16), taper=(.85,.7), bevel=.03); M.box('white', (0,0,.16), (.7,.26,.16), taper=(.85,.7), bevel=.03)
@model
def can(M): [M.lathe('white', (x,y,0), [(.15,0),(.17,.03),(.17,.42),(.15,.46),(.05,.47)], 16) for x,y in ((-.18,-.18),(.18,-.18),(-.18,.18),(.18,.18))]
@model
def veins(M):
    for i in range(26):
        a = R.random()*tau; r = 6.3*math.sqrt(R.random()); h = .3+R.random()*.9; M.box('white' if i%3 else 'rock', (r*cos(a),r*sin(a),-.3), (.5+R.random(),.4+R.random()*.7,h), taper=(.3,.4), rot=(R.uniform(-25,25),R.uniform(-25,25),R.random()*180), bevel=.05)
def boulder(M, seed, sx, sy, sz):
    import bmesh; from mathutils import noise, Vector
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    for v in bm.verts:
        n = noise.fractal(v.co*1.3+Vector((seed*7,0,0)), 1.0, 2.0, 4); q = v.co*(1+.32*n); q.z = round(q.z*4)/4*.45+q.z*.55; v.co = Vector((q.x*sx, q.y*sy, max(q.z,-.35)*sz))
    M._add(bm, 'rock', (0,0,0), (0,0,0), 0)
@model
def rock1(M): boulder(M, 1, 2.4, 1.7, 1.8)
@model
def rock2(M): boulder(M, 2, 1.3, 1.6, 1.0)
@model
def rock3(M): boulder(M, 3, 3.4, 2.2, 4.2)
# ---- small things that lie about in the desert, set out by NativeTerrain.scatter. Thousands of them: few triangles
@model
def stones(M):
    import bmesh; from mathutils import noise, Vector
    M.fine = 9
    for i in range(8):
        a = R.random()*tau; r = (0 if i == 0 else .35+.95*R.random()); k = .30 if i == 0 else .07+.13*R.random()**2; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3 if i == 0 else 2, radius=1)
        for v in bm.verts: q = v.co*(1+.42*noise.noise(v.co*1.1+Vector((i*7.3,0,0)))); v.co = Vector((q.x*k*1.35, q.y*k, max(q.z, -.3)*k*.72))
        M._add(bm, 'rock', (r*cos(a), r*sin(a), k*.05), (0,0,R.random()*360), 0)
@model
def scrub(M):
    M.fine = 9
    for i in range(15):   # dead, brushed over by the wind
        a = i*2.39996; t = .35+.75*R.random(); h = .35+.55*R.random(); x, y = cos(a)*.03, sin(a)*.03; p = [(x,y,-.1)]
        for j in (1,2,3): u = j/3; p.append((cos(a)*t*u**1.3*.62+R.uniform(-.05,.05)+.16*u*u, sin(a)*t*u**1.3*.62+R.uniform(-.05,.05), h*u-.18*u**3*t))
        M.tube('leather', p, .013, 3, .004)
        for j in (2,3):
            q = p[j]; b = a+R.uniform(-1.3,1.3); l = .14+.16*R.random(); M.tube('leather', [p[j-1], ((p[j-1][0]+q[0])/2+cos(b)*l*.5, (p[j-1][1]+q[1])/2+sin(b)*l*.5, (p[j-1][2]+q[2])/2+l*.45), ((p[j-1][0]+q[0])/2+cos(b)*l, (p[j-1][1]+q[1])/2+sin(b)*l, (p[j-1][2]+q[2])/2+l*.6)], .006, 3, .002)
@model
def ribs(M):
    # something large died here long ago. Its back lies in the sand
    import bmesh; from mathutils import Vector
    M.fine = 9
    for i in range(9):
        y = -3.4+i*.85; k = sin(pi*(i+1.3)/11)**.7; w, h = 1.35*k, 2.5*k
        for s in (-1,1):
            if (i, s) in ((2,1),(6,-1)): continue
            f = .55 if (i, s) in ((4,1),(7,1)) else 1.; pts = [(s*w*sin(t*2.35)*1.05, y+.25*t+.05*sin(i*3+s), -.35+h*(1-cos(t*2.35))*.60) for t in [f*j/13 for j in range(14)]]
            bm = bmesh.new(); rings = []
            for j, p in enumerate(pts):   # flat like a rib, not round like a pipe
                d = (Vector(pts[min(j+1,13)])-Vector(pts[max(j-1,0)])).normalized(); u = Vector((0,1,0)).cross(d).normalized(); v = d.cross(u); r = (.13*k+.03)*(1-(j/13)**2*(.75 if f == 1 else .1)); rings.append([bm.verts.new(Vector(p)+u*cos(a*tau/8)*r*.55+v*sin(a*tau/8)*r) for a in range(8)])
            for a, b in zip(rings, rings[1:]):
                for j in range(8): bm.faces.new((a[j], a[(j+1)%8], b[(j+1)%8], b[j]))
            bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'tooth', (0,0,0), (0,0,0), 0)
@model
def duck(M):
    M.box('concrete2', (0,0,-.5), (1.4,1.4,1.4), taper=(.8,.8), bevel=.05); M.ball('duck', (0,-.05,1.2), .38, (.85,1.15,.8)); M.ball('duck', (0,.22,1.68), .25); M.ball('glow', (0,.47,1.65), .10, (1.1,1.2,.45), 12); [M.ball('dark', (s*.10,.42,1.75), .03, seg=8) for s in (-1,1)]; M.lathe('gold', (0,.2,1.9), [(.12,0),(.13,.05),(.15,.16),(.11,.10),(.11,0)], 10, lobes=5, depth=.12)
@model
def pyramid(M):
    for i in range(13): w = 2.6-i*.2; M.box('brick', (0,0,i*.125-.1), (w,w,.125), bevel=.012)
@model
def box(M): M.box('concrete2', (0,0,-.4), (.9,.9,1.2), taper=(.85,.85), bevel=.04); M.box('dark', (0,0,.85), (.5,.5,.45), bevel=.02); M.box('glow', (0,.255,.95), (.24,.01,.22), bevel=0); M.box('gold', (0,0,1.29), (.52,.52,.03), bevel=.005)
@model
def monkey(M):
    import bpy, bmesh
    M.box('concrete2', (0,0,-.5), (2.2,2.2,1.3), taper=(.85,.85), bevel=.06); bm = bmesh.new(); bmesh.ops.create_monkey(bm); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, smooth=1.0, use_grid_fill=True); M._add(bm, 'gold', (0,0,1.75), (0,0,180), 0)
    for a in range(5): M.cyl('white', (1.5*cos(a*1.2),1.5*sin(a*1.2),0), .06, .3+.1*a, seg=8)

# ---------------------------------------------------------------- the base: pieces of 2 m, walls 4 m high, centred on their edge
def _holes(M, y, zs, xs=(-.45,.45), s=1):
    for z in zs:
        for x in xs: M.cyl('dark', (x, y, z), .035, .03, seg=8, rot=(-90*s,0,0), bevel=0)
def _cast(M, x0, x1, z0, z1, t=.36, rng=None):
    """One lift of poured concrete, both faces cut into slabs that never quite line up."""
    rng = rng or R; w = x1-x0; h = z1-z0; bat = lambda z: t/2 + (4-z)*.028
    for s in (-1, 1):
        q = Quad((x0,s*bat(z0),z0),(x1,s*bat(z0),z0),(x1,s*bat(z1),z1),(x0,s*bat(z1),z1)); c = .42+.16*rng.random()
        plates(M, 'concrete', q, [0, c, 1], [0, 1], .008, 0, .035+.02*rng.random(), .014, out=Vector((0,s,0)), jitter=.018, rng=rng)
    bm = bmesh_box(x0, x1, bat(z0), bat(z1), z0, z1); M._add(bm, 'concrete2', (0,0,0), (0,0,0), 0)
def bmesh_box(x0, x1, a, b, z0, z1):
    import bmesh; bm = bmesh.new(); v = [bm.verts.new(p) for p in ((x0,-a,z0),(x1,-a,z0),(x1,a,z0),(x0,a,z0),(x0,-b,z1),(x1,-b,z1),(x1,b,z1),(x0,b,z1))]
    for f in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([v[i] for i in f])
    return bm
def bmesh_wedge(x0, x1, y0, y1, w0, w1, z0, z1):
    """A block whose front runs from y0 below to y1 above, its back from w0 to w1."""
    import bmesh; bm = bmesh.new(); v = [bm.verts.new(p) for p in ((x0,y0,z0),(x1,y0,z0),(x1,w0,z0),(x0,w0,z0),(x0,y1,z1),(x1,y1,z1),(x1,w1,z1),(x0,w1,z1))]
    for f in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([v[i] for i in f])
    return bm
def _frame(M):
    """What every wall shares: posts that hide the joints, a footing of field stone, a dark coping."""
    for x, w in ((-1,.66),(1,.62)): M.box('concrete', (x,0,-.35), (w,w,4.36), taper=(.80,.80), bevel=.035); M.box('concrete', (x,0,1.32), (w*.99,w*.99,.09), bevel=.02); M.box('hull2', (x,0,3.62), (w*.90,w*.90,.10), bevel=.015)
    rr = random.Random(11)
    for s in (-1, 1):
        for i in range(4): M.box('rock', (-.62+i*.41,s*.27,-.3), (.40*rr.uniform(.85,1.05),.24,.46+.2*rr.random()), taper=(.86,.7), rot=(0,0,rr.uniform(-7,7)), bevel=.05)
@model
def panel(M):
    M.fine = .5; _frame(M); rr = random.Random(5)
    for a, b in ((0,1.36),(1.36,2.74),(2.74,4.0)): _cast(M, -.75, .75, a, b, rng=rr)
    for s in (-1, 1): _holes(M, s*.25, (1.0,1.75), s=s); _holes(M, s*.215, (2.35,3.1), s=s)
    M.box('dark', (0,.27,3.28), (.62,.05,.20), bevel=.01); vent(M, (0,.30,3.28), .58, .20, 3)
@model
def window(M):
    M.fine = .5; _frame(M); rr = random.Random(8); _cast(M, -.75, .75, 0, 1.36, rng=rr); _cast(M, -.75, .75, 2.74, 4.0, rng=rr)
    for a, b in ((-.75,-.42),(-.10,.10),(.42,.75)): _cast(M, a, b, 1.36, 2.74, rng=rr)
    for x in (-.26,.26): M.box('dark', (x,0,1.36), (.32,.06,1.38), bevel=0); M.box('glow', (x,-.03,1.42), (.24,.02,1.22), bevel=0); [M.box('copper', (x,s*.20,1.36), (.34,.10,.07), bevel=.015) for s in (-1,1)]
    for s in (-1, 1): M.box('concrete2', (0,s*.30,2.72), (1.5,.36,.16), taper=(1,.7), bevel=.03); _holes(M, s*.25, (.95,), s=s)
@model
def door(M):
    M.fine = .5; _frame(M); rr = random.Random(9); _cast(M, -.75, .75, 2.78, 4.0, rng=rr)
    for s in (-1, 1):
        M.box('concrete2', (s*.79,0,0), (.16,.60,2.62), taper=(.8,.86), bevel=.02); M.box('concrete2', (0,s*.34,2.56), (1.72,.42,.26), taper=(.96,.7), bevel=.035); M.box('copper', (0,s*.50,2.60), (1.2,.05,.07), bevel=.01); M.box('glow', (0,s*.47,2.50), (.30,.08,.05), bevel=0)
    M.box('rock', (0,0,-.3), (1.5,.7,.335), bevel=.03)
    M.box('hull', (-.66,.05,.04), (.10,.52,2.5), bevel=.02); [M.cyl('steel', (-.60,-.12,z), .03, .34, seg=8, rot=(-90,0,0)) for z in (.9,1.5)]   # the leaf, slid into its pocket
@model
def floor(M):
    M.fine = .55; rr = random.Random(3); M.box('concrete2', (0,0,-1.0), (2.0,2.0,.955), bevel=0)
    for i in range(2):
        for j in range(3):
            w = 1.0; d = 2/3; M.box('rock' if rr.random() < .2 else 'concrete', (-.5+i, -1+d*(j+.5), -.09), (w-.022, d-.022, .088+.002*rr.random()), bevel=.014)
@model
def roof(M):
    M.fine = .55; M.box('concrete2', (0,0,.03), (2.0,2.0,.19), bevel=0)
    for i in range(2):
        for j in range(2): M.box('concrete', (-.5+i,-.5+j,.20), (.975,.975,.05), bevel=.014)
    for i in (-1,0,1): M.box('hull2', (i*.66,0,-.16), (.16,2.0,.20), taper=(1.2,1), bevel=.02)
    M.box('hull2', (0,0,-.05), (2.0,.12,.10), bevel=.015)
@model
def crest(M):
    # stands on the outer wall of a roofed room, facing -y: a heavy parapet that leans in
    M.fine = .5; rr = random.Random(21)
    for a, b, h in ((-1,-.36,.98),(-.36,.36,.70),(.36,1,.98)):
        w = b-a; q = Quad((a,-.46,0),(b,-.46,0),(b,-.24,h),(a,-.24,h)); M._add(bmesh_wedge(a, b, -.42, -.20, .20, .10, 0, h), 'concrete2', (0,0,4.0), (0,0,0), 0)
        plates(M, 'concrete', lambda u, v, q=q: q(u, v)+Vector((0,0,4.0)), [0,1], [0,.52,1], .012, 0, .05, .016, out=Vector((0,-1,0)), jitter=.012, rng=rr)
        M.box('concrete', ((a+b)/2,-.05,4.0+h), (w-.015,.52,.12), bevel=.025)
    M.box('hull2', (0,-.46,3.94), (2.0,.12,.12), bevel=.02); M.box('dark', (0,-.42,4.30), (.34,.10,.09), bevel=.01)
    for x in (-.68,.68): M.box('concrete2', (x,-.52,3.62), (.24,.30,.40), taper=(1,1.5), bevel=.03)
@model
def talus(M):
    # the splayed foot of the same wall
    M.fine = .5; rr = random.Random(22)
    for k, (x, w) in enumerate(((-.67,.62),(0,.64),(.68,.60))): M._add(bmesh_wedge(x-w/2, x+w/2, -.58-.03*rr.random(), -.30, 0, 0, -.35, .82+.16*rr.random()), 'concrete' if k != 1 else 'concrete2', (0,0,0), (0,0,0), .02)
@model
def bastion(M):
    # a tapering buttress, leaning into the corner it holds. -y -x is outside
    M.fine = .5; rr = random.Random(33); H = 5.35; at = lambda z: (1.02-.46*z/H)
    for z0, z1 in ((-.4,1.25),(1.25,2.55),(2.55,3.8),(3.8,H)):
        a, b = at(z0), at(z1); M._add(bmesh_box(-a+.05, a-.05, a-.05, b-.05, z0, z1), 'concrete2', (0,0,0), (0,0,0), 0)
        for k in range(4):
            r = Matrix.Rotation(k*pi/2, 3, 'Z'); q = Quad((-a,-a,z0+.012),(a,-a,z0+.012),(b,-b,z1-.012),(-b,-b,z1-.012)); c = .36+.28*rr.random()
            plates(M, 'concrete', lambda u, v, q=q, r=r: r @ q(u, v), [0,c,1], [0,1], .012, -.05, .06+.02*rr.random(), .02, out=r @ Vector((0,-1,0)), jitter=.02, rng=rr)
    M.box('hull2', (0,0,3.66), (1.50,1.50,.13), bevel=.02); M.box('concrete', (0,0,H-.02), (1.36,1.36,.20), taper=(.94,.94), bevel=.04); M.box('concrete2', (0,0,H+.18), (.92,.92,.34), taper=(.72,.72), bevel=.04)
    for k in range(4): r = k*90; c, s = cos(r*pi/180), sin(r*pi/180); M.box('dark', (.70*s,-.70*c,4.18), (.16,.12,.72), rot=(0,0,r), bevel=.01); M.box('glow', (.685*s,-.685*c,4.26), (.05,.12,.56), rot=(0,0,r), bevel=0)
    for i in range(9): a = i/9*tau; M.box('rock', (1.02*cos(a),1.02*sin(a),-.3), (.42*rr.uniform(.8,1.1),.40,.40+.28*rr.random()), taper=(.8,.7), rot=(0,0,a*57.3+rr.uniform(-12,12)), bevel=.05)
@model
def bed(M):
    M.box('hull', (0,0,.12), (1.0,1.94,.16), bevel=.03); [M.box('hull2', (x,y,0), (.08,.08,.3), bevel=.01) for x in (-.44,.44) for y in (-.86,.86)]
    M.box('sail', (0,-.05,.26), (.92,1.7,.14), bevel=.06, taper=(.96,.98)); M.box('cloth', (0,.22,.36), (.98,1.1,.09), bevel=.04); M.box('cloth', (0,-.72,.38), (.62,.34,.13), bevel=.055); M.box('hull', (0,-.99,.1), (1.0,.06,.62), bevel=.02)
    M.box('dark', (.72,-.66,0), (.34,.40,.46), bevel=.03); M.ball('glow', (.72,-.66,.55), .07); M.cyl('copper', (.72,-.66,.45), .09, .03, seg=14)
@model
def rack(M):
    # sealed canisters with clamped lids, tied grain sacks that sag, latched crates, a coil and a folded blanket
    rr = random.Random(11); [M.box('hull2', (x,y,0), (.06,.06,2.3), bevel=.01) for x in (-.88,.88) for y in (-.42,.42)]
    for z in (.12,.82,1.52,2.2): M.box('hull', (0,0,z), (1.84,.92,.035), bevel=.008); [M.box('hull2', (0,y,z-.05), (1.76,.03,.07), bevel=.006) for y in (-.43,.43)]
    for y in (-.42,.42): M.box('hull2', (0,y,1.15), (1.9,.012,.05), rot=(0,50 if y < 0 else -50,0), bevel=0) if y < 0 else None
    def can(x, y, z, r, h, m):
        M.lathe(m, (x,y,z), [(0,0),(r*.94,0),(r,.02),(r,h*.30),(r*1.035,h*.32),(r*1.035,h*.37),(r,h*.39),(r,h*.74),(r*.90,h*.84),(r*.90,h*.87)], seg=18)
        M.lathe('steel', (x,y,z+h*.87), [(r*.95,0),(r*.97,.012),(r*.97,.04),(r*.80,.055),(r*.3,.06),(0,.06)], seg=18); M.box('dark', (x+r*.95,y,z+h*.76), (.03,.05,.12), bevel=.006)
    def sack(x, y, z, r, h):
        q = rr.uniform(0,360); M.lathe('cloth', (x,y,z), [(0,0),(r*.80,.0),(r*1.03,h*.13),(r*1.05,h*.32),(r*.93,h*.55),(r*.62,h*.74),(r*.26,h*.84),(r*.17,h*.87),(r*.24,h*.93),(r*.36,h),(r*.2,h*.985),(0,h*.95)], seg=26, rot=(rr.uniform(-5,5),rr.uniform(-5,5),q), lobes=9, depth=.035, wild=.02, grain=6.)
        M.lathe('belt', (x,y,z+h*.855), [(r*.20,-.012),(r*.23,0),(r*.20,.014)], seg=12)
    def box(x, z, w, h):
        M.box('hull2' if rr.random() < .6 else 'rust', (x,.0,z), (w,.62,h), bevel=.012, taper=(.985,.985)); M.box('hull', (x,0,z+h-.05), (w+.02,.64,.05), bevel=.01)
        for y in (-.315,.315): M.box('dark', (x,y,z+h*.62), (.05,.03,.10), bevel=.006); [M.box('steel', (x+k*(w*.5-.03),y,z+.0), (.035,.012,h), bevel=0) for k in (-1,1)]
    can(-.66,.20,.155,.15,.46,'copper'); can(-.64,-.20,.155,.16,.40,'hull2'); sack(-.22,.10,.155,.23,.50); sack(.10,-.18,.155,.19,.42); box(.54,.155,.56,.34)
    box(-.55,.855,.54,.38); can(-.08,.18,.855,.13,.44,'copper'); can(-.10,-.16,.855,.13,.38,'copper'); sack(.30,.06,.855,.22,.46); can(.68,.18,.855,.12,.50,'hull2'); can(.68,-.16,.855,.13,.34,'rust')
    sack(-.60,.02,1.555,.24,.48); sack(-.16,.14,1.555,.19,.40); can(.20,.10,1.555,.15,.42,'rust')
    for i in range(3): M.box('sail' if i % 2 else 'cloth2', (.62,0,1.555+i*.075), (.46-.02*i,.60-.03*i,.07), bevel=.032)
@model
def mast(M):
    plinth(M, 1.9, .28); M.box('concrete', (0,0,.2), (1.1,1.1,.9), taper=(.72,.72), bevel=.05); M.box('dark', (0,.44,.5), (.5,.14,.34), bevel=.02); M.box('glow', (0,.52,.6), (.34,.02,.10), bevel=0)
    legs = [(cos(a)*.42, sin(a)*.42) for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4)]
    for i, (x, y) in enumerate(legs):
        M.tube('hull2', [(x,y,.9),(x*.30,y*.30,6.4)], .045, 8)
        for j in range(6): t, u = j/6, (j+1)/6; q = legs[(i+1) % 4]; k = lambda f: 1-.7*f; M.tube('steel', [(x*k(t),y*k(t),.9+5.5*t),(q[0]*k(u),q[1]*k(u),.9+5.5*u)], .016, 5)
    M.lathe('copper', (0,.34,5.0), [(.05,0),(.34,.07),(.55,.20),(.60,.26),(.55,.24),(.30,.10),(0,.05)], 24, rot=(-62,0,0)); M.tube('steel', [(0,.34,5.0),(0,.78,5.24)], .02, 6)
    M.tube('hull2', [(0,0,6.2),(0,0,7.3)], .022, 6); M.ball('glow', (0,0,7.3), .07); [M.box('steel', (0,0,6.5+i*.22), (.9-i*.2,.03,.03), bevel=0) for i in range(3)]
    M.poly('cloth', [(0,0),(1.25,-.14),(1.1,-.42),(1.3,-.70),(0,-.62)], .015, (.05,0,6.1), (90,0,0), bevel=0)
@model
def rubble(M):
    # what is left of a cast wall: a low heap of grit, slabs snapped along ragged edges, shards sunk in it, thin torn rods
    import bmesh; from mathutils import noise as N; rr = random.Random(5); M.fine = .5
    bm = bmesh.new(); n = 26; R = []; hgt = lambda x, y: max(0, 1-(x*x+y*y)/1.02)**1.4*.34*(1+.7*N.noise(Vector((x*2.3,y*2.3,1)))) + .05*N.noise(Vector((x*9,y*9,4)))*max(0, 1-(x*x+y*y))
    for i in range(1, 9): q = i/8*1.02; R.append([bm.verts.new((q*math.cos(j/n*tau)*(1+.12*N.noise(Vector((j*.9,i*.2,2)))), q*math.sin(j/n*tau)*(1+.12*N.noise(Vector((j*.9,i*.2,7)))), 0)) for j in range(n)])
    top = bm.verts.new((0,0,0)); [bm.faces.new((top,R[0][j],R[0][(j+1)%n])) for j in range(n)]
    for a, b in zip(R, R[1:]): [bm.faces.new((a[j],b[j],b[(j+1)%n],a[(j+1)%n])) for j in range(n)]
    for v in bm.verts: v.co.z = hgt(v.co.x, v.co.y)-.03
    M._add(bm, 'concrete2', (0,0,0), (0,0,0), 0)
    def slab(x, y, r, th, rot, m='concrete'):
        k = rr.randint(6,9); M.poly(m, [(r*rr.uniform(.62,1.08)*math.cos((i+rr.uniform(-.25,.25))/k*tau), r*rr.uniform(.5,.95)*math.sin((i+rr.uniform(-.25,.25))/k*tau)) for i in range(k)], th, (x,y,hgt(x,y)-th*.35+rr.uniform(0,.05)), rot, bevel=.012)
    slab(-.18,.10,.52,.15,(24,-10,20)); slab(.42,-.22,.40,.14,(-18,22,75)); slab(-.42,-.46,.34,.13,(12,30,140), 'concrete2'); slab(.20,.52,.30,.12,(-34,8,200))
    for i in range(30):
        a = rr.uniform(0,tau); q = rr.uniform(.15,1.05); x, y = q*math.cos(a), q*math.sin(a); slab(x, y, rr.uniform(.05,.17)*(1.2-q*.5), rr.uniform(.04,.10), (rr.uniform(-50,50),rr.uniform(-50,50),rr.uniform(0,360)), rr.choice(['concrete','concrete2','concrete2']))
    for x, y, a, h in ((-.30,.22,.6,.42),(-.12,.30,1.1,.34),(.02,.26,1.5,.46),(.55,-.10,-.5,.30),(.62,-.24,-.2,.24)):
        z = hgt(x,y); M.tube('rust', [(x,y,z-.1),(x+.03*math.cos(a),y+.03*math.sin(a),z+h*.5),(x+.12*math.cos(a),y+.12*math.sin(a),z+h*.85),(x+.27*math.cos(a),y+.27*math.sin(a),z+h*.92)], .011, 6)
@model
def shack(M):
    """Field stone, the bent shell of a dead crawler for a roof, canvas for shade, a barrel for dew."""
    from mathutils import noise as N; rr = random.Random(4); M.fine = .42
    M.box('rock', (0,-.5,-.6), (5.2,4.4,.64), taper=(.97,.97), bevel=.06)
    def course(x0, y0, x1, y1, h, t=.62):
        L = math.hypot(x1-x0, y1-y0); a = math.degrees(math.atan2(y1-y0, x1-x0)); z = 0; row = 0
        M.box('concrete', ((x0+x1)/2,(y0+y1)/2,-.1), (L,t*.80,h+.06), rot=(0,0,a), taper=(.99,.86), bevel=.05)   # mud core, the stones stand a little proud of it
        while z < h-.05:
            c = min(rr.uniform(.20,.36), h-z+.04); x = -.16 if row % 2 else -.04
            while x < L-.10:
                w = min(rr.uniform(.26,.66), L-x+.12); k = (x+w/2)/L; q = rr.uniform(-.02,.02); lean = 1-.10*z/h
                M.box('concrete2', (x0+(x1-x0)*k+q,y0+(y1-y0)*k+q,z), (w*.95,t*lean*rr.uniform(.93,1.10),c*.94), taper=(rr.uniform(.86,.97),rr.uniform(.86,.97)), rot=(rr.uniform(-3,3),rr.uniform(-3,3),a+rr.uniform(-3,3)), bevel=min(.055,c*.24)); x += w
            z += c; row += 1
    course(-2.2,-2.35, 2.2,-2.35, 1.9); course(-2.2,-2.2,-2.2,1.2, 1.7); course(2.2,-2.2,2.2,1.2, 1.7); course(-2.2,1.25,-.75,1.25, 1.9); course(.75,1.25,2.2,1.25, 1.9)
    L = Loft([(-2.9,2.45,1.05,.25,1.75,2.6),(-1.6,2.62,1.22,.25,1.72,2.6),(0,2.66,1.26,.25,1.72,2.6),(1.75,2.52,1.12,.25,1.78,2.6)]); wob = lambda q, n: n*.05*N.noise(q*1.3)
    skin(M, 'dark', L, 10, 26, warp=wob); plates(M, 'rust', L, [0,.95,1.95,3.0], [i/16 for i in range(0,9)], .02, .01, .045, .012, 3, 2, jitter=.05, out=None, warp=wob, rng=rr, stagger=.3); plates(M, 'hull2', L, [.2,1.2,2.2], [.10,.19,.30], .03, .075, .035, .01, 3, 2, jitter=.03, warp=wob, rng=rr)
    for y in (-2.0,-.6,.9): M.tube('hull2', [L((y+2.9)/1.55 if y < -1.3 else 1.4+(y+.6)*.8, v/20) + Vector((0,0,.10)) for v in range(0,11)], .045, 7)
    M.box('dark', (0,1.0,0), (1.5,.12,2.0), bevel=0); M.box('hull2', (0,1.36,1.92), (1.9,.34,.16), bevel=.03); M.poly('cloth', [(-.62,0),(-.02,.04),(-.08,-1.78),(-.5,-1.84),(-.66,-1.7)], .02, (0,1.46,1.92), (90,0,0), bevel=0)
    # the awning, slack between four poles
    import bmesh; bm = bmesh.new(); n = 18; V = {}
    for i in range(n+1):
        for j in range(n+1): u, v = i/n, j/n; x = -2.3+4.6*u; y = 1.3+1.65*v; V[i,j] = bm.verts.new((x, y, 2.42-.42*v-.30*sin(pi*u)*sin(pi*v)-.12*sin(pi*u)*v+.025*sin(u*34+v*3)*v+.03*N.noise(Vector((x*2,y*2,0)))))
    for i in range(n):
        for j in range(n): bm.faces.new((V[i,j],V[i+1,j],V[i+1,j+1],V[i,j+1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.02); M._add(bm, 'sail', (0,0,0), (0,0,0), 0)
    for x in (-2.25,2.25): M.tube('hull2', [(x,2.86,-.3),(x*1.01,2.93,2.12)], .05, 8); M.tube('rubber', [(x,2.92,2.05),(x*1.28,3.0,-.1)], .012, 5)
    M.box('hull2', (1.45,2.2,.74), (1.3,.62,.07), bevel=.02); [M.box('hull2', (1.45+s*.55,2.2,0), (.08,.5,.74), bevel=.01) for s in (-1,1)]; M.box('copper', (1.15,2.2,.81), (.30,.22,.18), rot=(0,0,18), bevel=.03); lamp(M, (1.75,2.15,.95), .10)
    for x, y, z, r in ((-1.75,2.25,0,12),(-1.1,2.4,0,-8),(-1.5,2.3,.52,28)): M.box('hull', (x,y,z), (.62,.52,.52), rot=(0,0,r), bevel=.04); M.box('dark', (x,y,z+.20), (.64,.54,.05), rot=(0,0,r), bevel=.01)
    M.lathe('copper', (-2.72,.2,-.05), [(.34,0),(.38,.08),(.36,.32),(.39,.36),(.36,.40),(.38,.74),(.30,.92),(.10,.97)], 24); M.tube('hull2', [(-2.72,-.05,-.1),(-2.72,-.05,3.3)], .04, 8)
    for i in range(6): a = -.95+i*.38; b = a+.38; M.poly('cloth', [(0,0),(1.25*sin(a),1.25*cos(a)),(1.18*sin((a+b)/2),1.18*cos((a+b)/2)),(1.25*sin(b),1.25*cos(b))], .012, (-2.72,0,2.0), (90,0,0), bevel=0)
    M.tube('hull2', [(1.9,-1.9,2.2),(1.95,-1.95,4.4)], .035, 8); M.ball('glow', (1.95,-1.95,4.42), .06)

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): R.seed(4); M = Model(n); REG[n](M); t = M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)))
