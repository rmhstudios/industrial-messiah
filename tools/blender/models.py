"""All game models. Style: monolithic, brutalist, matte, few big shapes with small detail for scale.
Usage: python tools/blender/models.py [name ...]   (needs `pip install bpy`)"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
from detail import Loft, Quad, plate, plates, hull as skin, clad, ladder, rail, ram, hose, lamp
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); R = random.Random(4)
from mathutils import Vector, noise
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

def underside(M, y0, y1, half, z, n):
    """What hangs over your head when a giant is carried: ribs, two keel beams, hatches, pipes and work lamps. half, z: width and height of the belly at y."""
    L = (y1-y0)/n
    for k in range(n+1): y = y0+k*L; w = half(y); M.box('hull2', (0,y,z(y)-.12), (2*w,.42,.5), bevel=0, plain=True); [M.box('steel', (s*w*.5,y,z(y)-.40), (w*.7,.22,.10), bevel=0) for s in (-1, 1)]
    for s in (-1, 1):
        M.tube('hull2', [(s*half(y)*.42,y,z(y)-.30) for y in (y0,(y0+y1)*.5,y1)], .34, 6); M.tube('gold', [(s*half(y)*.42+s*.7,y,z(y)-.22) for y in (y0+.4,(y0+y1)*.5,y1-.4)], .13, 6)
        for k in range(n):
            y = y0+(k+.5)*L; w = half(y); x = s*w*.72
            if k % 3 == 1: M.lathe('steel', (x,y,z(y)), [(.05,-.28),(.62,-.28),(.72,-.16),(.95,-.16),(.95,.1)], 14); lamp(M, (s*w*.2,y,z(y)-.25), .20)
            else: M.box('hull2', (x,y,z(y)-.06), (w*.46,L-.55,.22), bevel=0, plain=True)
    for k in range(n):   # floor plates, no two bays alike
        y = y0+(k+.5)*L; w = half(y)*.74; q = (k*5+2) % 7
        if q in (0, 3): [M.box('hull2', (s*w*.25,y,z(y)-.07), (w*.47,L-.55,.24), bevel=0, plain=True) for s in (-1, 1)]
        elif q == 5: M.box('dark', (0,y,z(y)-.10), (w*.9,L-.6,.3), bevel=0, plain=True); [M.box('steel', (0,y+d*(L-.8)/8,z(y)-.27), (w*.84,.14,.10), bevel=0) for d in range(-3, 4)]
        else: M.box('hull2', (0,y,z(y)-.05), (w*.96,L-.55,.24), bevel=0, plain=True); M.box('hull', ((q-3)*w*.10,y,z(y)-.14), (w*.34,L*.42,.20), bevel=0, plain=True)
@model
def broadback(M):
    # 58 m ore barge. A faceted shell shaped like a boat, widest behind the middle, over six wide track units. Two rows of open holds beside a pipe spine, a low tower on the starboard quarter, splayed plough jaws ahead of the drum.
    import bmesh; from mathutils import Euler; M.fine = 4.2; rng = random.Random(21); V = Vector; add = M._add; M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m, at, rot, bevel, 1, smooth)
    # stations from stern to bow: y, deck half width and height, shoulder, hem, keel height
    T = [(-28.6,5.6,6.7,8.8,5.3,8.6,3.7,3.6),(-23.5,8.8,9.5,12.9,6.7,13.2,3.4,3.2),(-9,9.4,10.2,14.0,7.0,14.4,3.3,3.1),(6,8.7,9.6,13.2,6.6,13.6,3.3,3.1),(16.5,7.6,8.2,11.6,5.9,11.9,3.3,3.2),(23.4,6.6,6.0,9.6,4.7,9.6,3.5,3.4)]
    def patch(s, a, b, part):
        P = lambda q, k: V((s*q[1+2*k],q[0],q[2+2*k])); i, j = part; q = (P(a,i), P(b,i), P(b,j), P(a,j)); return Quad(*(q if s < 0 else q[::-1]))
    def at_y(y, k): return next(a[k]+(b[k]-a[k])*(y-a[0])/(b[0]-a[0]) for a, b in zip(T, T[1:]) if a[0] <= y <= b[0])
    deck = lambda x, y: at_y(y, 2)
    bm = bmesh.new(); R = []
    for y, xd, zd, xs, zs, xh, zh, zk in T: R.append([bm.verts.new(q) for q in ((xd,y,zd),(xs,y,zs),(xh,y,zh),(xh-2.2,y,zk),(-xh+2.2,y,zk),(-xh,y,zh),(-xs,y,zs),(-xd,y,zd))])
    for a, b in zip(R, R[1:]): [bm.faces.new((a[k], a[(k+1) % 8], b[(k+1) % 8], b[k])) for k in range(8)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'dark', (0,0,0), (0,0,0), 0, smooth=False)
    for s in (-1, 1):
        for i, (a, b) in enumerate(zip(T, T[1:])):
            clad(M, patch(s, a, b, (1, 2)), 'oxide' if i not in (0, 4) else 'paint', big=3.6, thick=.14, gap=.08, rng=rng, busy=.26, bolts=False)
            for k, m, r in ((0, 'hull', .20), (1, 'oxide', .15)): M.tube(m, [(s*a[1+2*k],a[0],a[2+2*k]+.05),(s*b[1+2*k],b[0],b[2+2*k]+.05)], r, 6)
    # the slopes: four courses of armour, each tucked under the one above so that it throws a shadow, over ribs, with a pipe run and tie-downs
    def slab(m, q, n, lift, t):   # q: four corners from the upper edge round, lift: how far each stands off
        bm = bmesh.new(); lo = [bm.verts.new(p+n*l) for p, l in zip(q, lift)]; hi = [bm.verts.new(p+n*(l+t)) for p, l in zip(q, lift)]; bm.faces.new(hi); bm.faces.new(lo); [bm.faces.new((lo[k], lo[(k+1) % 4], hi[(k+1) % 4], hi[k])) for k in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), .03, smooth=False)
    for s in (-1, 1):
        S = lambda y, t: V((s*(at_y(y,1)+(at_y(y,3)-at_y(y,1))*t), y, at_y(y,2)+(at_y(y,4)-at_y(y,2))*t)); nrm = lambda y: ((S(y+.05,.5)-S(y-.05,.5)).cross(S(y,.6)-S(y,.4))*-s).normalized()
        for c in range(4):
            y = -28.0; k = 0
            while y < 22.9:
                L = rng.choice((1.9,2.8,3.4,4.6)); e = min(y+L, 23.3); e = next((q[0] for q in T[1:-1] if y+.4 < q[0] < e), e); m = (y+e)/2; n = nrm(m); z = rng.random(); t0, t1 = c*.25-.02*(c > 0), (c+1)*.25+.035+.03*(rng.random() < .3); g = .05; k += 1
                if z > .07 and e-y > .5:
                    dent = .05 if rng.random() < .15 else 0; slab('paint2' if z < .20 else ('oxide' if .20 < z < .235 else 'paint'), [S(y+g,t0),S(e-g,t0),S(e-g,min(t1,1.03)),S(y+g,min(t1,1.03))], n, [.05,.05+dent,.36-dent,.36], .13)
                    if z > .80 and e-y > 1.7: [slab('dark', [S(m-.6,t0+.09+q*.028),S(m+.6,t0+.09+q*.028),S(m+.6,t0+.105+q*.028),S(m-.6,t0+.105+q*.028)], n, [.34]*4, .05) for q in range(4)]
                    elif z > .66 and e-y > 1.7: slab('hull2', [S(m-.55,t0+.07),S(m+.55,t0+.07),S(m+.55,t0+.19),S(m-.55,t0+.19)], n, [.24,.24,.36,.36], .09); M.box('steel', S(m,t0+.13)+n*.42, (.34,.10,.10), bevel=0)
                else: [M.tube('copper' if q else 'steel', [S(y,t0+.07+q*.07)+n*.16, S(e,t0+.07+q*.07)+n*.16], .09, 6) for q in range(3)]
                if k % 3 == 0 and c in (1, 3): p = S(y,t1-.08)+n*.5; M.tube('steel', [p-V((0,.22,.12)), p-V((0,.2,0))+n*.16, p+V((0,.2,0))+n*.16, p+V((0,.22,-.12))], .05, 5)
                y = e
        for y in (-23.5,-19,-13.6,-9,-3.8,1.2,6,11.2,16.5): n = nrm(y+.1); slab('hull', [S(y-.22,-.02),S(y+.22,-.02),S(y+.22,1.03),S(y-.22,1.03)], n, [.30,.30,.52,.52], .30); [M.cyl('steel', S(y,t)+n*.80, .11, .10, rot=(0,s*50,0), seg=6, bevel=0) for t in (.12,.37,.62,.87)]
        for t, q, m in ((.535,.20,'copper'),(.585,.11,'steel')): M.tube(m, [S(y,t)+nrm(y+.1)*.95 for y in (-22.5,-16,-9.1,-1,5.9,12,16)], q, 8)
        for y in range(-20, 16, 5): M.box('hull2', S(y,.56)+nrm(y+.1)*.72, (.5,.24,.62), rot=(0,s*38,0), bevel=0, plain=True)
    # deck: six holds with ore showing through their gratings, coamings and hinged lids, and plating between them
    for j, y in enumerate((11.2, 2.4, -6.6)):
        for s in (-1, 1):
            z = deck(0, y); pitch = math.degrees(math.atan2(deck(0, y+3)-deck(0, y-3), 6)); x = s*5.0; R3 = Euler((math.radians(pitch),0,0)).to_matrix(); at = lambda q, x=x, y=y, z=z, R3=R3: R3 @ V(q) + V((x,y,z))
            for q, w in (((0,3.55,0),(5.6,.42,.85)),((0,-3.55,0),(5.6,.42,.85)),((2.6,0,0),(.42,7.5,.85)),((-2.6,0,0),(.42,7.5,.85))): M.box('paint', at(q), w, taper=(.96,.96), rot=(pitch,0,0), bevel=.05, plain=True)
            M.box('dark', at((0,0,-.05)), (5.0,6.9,.12), rot=(pitch,0,0), bevel=0, plain=True); hb = bmesh.new(); G = [[hb.verts.new(at((-2.3+4.6*a/7,-3.2+6.4*b/9,.10+.62*math.sin(pi*a/7)*math.sin(pi*b/9)*(.7+.5*rng.random())))) for b in range(10)] for a in range(8)]
            for a in range(7): [hb.faces.new((G[a][b], G[a+1][b], G[a+1][b+1], G[a][b+1])) for b in range(9)]
            M._add(hb, 'spice', (0,0,0), (0,0,0), 0)
            for a in range(6): M.box('steel', at((-2.1+a*.84,0,.80)), (.10,6.9,.10), rot=(pitch,0,0), bevel=0)
            for b in range(3): M.box('hull2', at((0,-1.8+b*1.8,.76)), (5.0,.16,.14), rot=(pitch,0,0), bevel=0, plain=True)
            if (j+(s > 0)) % 3 != 1: M.box('oxide' if j == 1 else 'paint', at((s*2.75,0,.85)), (.18,6.6,2.7), taper=(1,.9), rot=(pitch,s*34,0), bevel=.04, plain=True); [M.box('hull2', at((s*3.05,-2.3+k*2.3,.9)), (.34,.22,2.3), taper=(.8,1), rot=(pitch,s*34,0), bevel=0, plain=True) for k in range(3)]; [M.tube('steel', [at((s*2.8,q,.2)), at((s*3.75,q,2.0))], .07, 6) for q in (-2.9,2.9)]
    Q = lambda x0, x1, y0, y1: Quad((x0,y0,deck(0,y0)),(x1,y0,deck(0,y0)),(x1,y1,deck(0,y1)),(x0,y1,deck(0,y1)))
    for y0, y1 in ((-2.55,-1.75),(6.55,7.05),(-11.6,-10.6)): clad(M, Q(-8,8,y0,y1), 'hull', big=2.6, thick=.08, gap=.06, rng=rng, busy=.1, bolts=False)
    for y0, y1 in ((-23.4,-17.4),(-17.3,-11.7)):
        for s in (-1, 1): clad(M, Q(min(s*8.2,s*1.9),max(s*8.2,s*1.9),y0,y1), 'paint', big=3.3, thick=.13, gap=.08, rng=rng, busy=.25, bolts=False)
    clad(M, Quad((-5.4,-28.1,6.95),(5.4,-28.1,6.95),(8.2,-23.6,9.38),(-8.2,-23.6,9.38)), 'paint', big=2.8, thick=.14, gap=.08, rng=rng, busy=.35, bolts=False)
    clad(M, Q(-6.4,6.4,16.6,23.3), 'paint', big=3.4, thick=.14, gap=.08, rng=rng, busy=.26, bolts=False)
    # the spine: a raised walk with pipes on both sides
    for a, b in zip(T[1:], T[2:5]):
        L = math.hypot(b[0]-a[0], b[2]-a[2]); pt = math.degrees(math.atan2(b[2]-a[2], b[0]-a[0])); M.box('hull', (0,(a[0]+b[0])/2,(a[2]+b[2])/2), (2.5,L,.95), taper=(.8,1), rot=(pt,0,0), bevel=.06, plain=True); n = int(L/1.5)
        for k in range(n): y = a[0]+(b[0]-a[0])*(k+.5)/n; M.box('dark', (0,y,deck(0,y)+.96), (1.7,1.2,.05), rot=(pt,0,0), bevel=0, plain=True)
    for s in (-1, 1):
        for x, z, r, m in ((1.55,.32,.24,'copper'),(1.52,.80,.13,'steel')): M.tube(m, [(s*x,q[0],q[2]+z) for q in T[1:5]], r, 8)
        rail(M, [(s*.98,q[0],q[2]+.98) for q in T[1:5]], 1.05, step=2.1); rail(M, [(s*(q[1]-.1),q[0],q[2]+.1) for q in T[1:6]], 1.05, step=2.1)
    # flanks: hanging shingles over the tracks, ports and doors above them
    for s in (-1, 1):
        for k in range(17):
            y = -23.0+k*2.72; x = at_y(y, 5); w = at_y(min(y+.2, 23), 5)-at_y(max(y-.2, -28), 5); yaw = math.degrees(math.atan2(-s*w, .4)); drop = 1.45 if k % 6 in (2, 3) else 1.05
            M.box('paint' if k % 5 else 'hull', (s*(x-.05),y,at_y(y, 6)-drop+.35), (.24,2.5,drop+.25), rot=(0,s*7,yaw), bevel=.05, plain=True); M.box('hull2', (s*(x+.12),y,at_y(y, 6)+.10), (.22,1.9,.26), rot=(0,0,yaw), bevel=.03, plain=True)
        for y in (-20,-17.6,-4.6,-2.2,.2,9.4): x = (at_y(y, 3)+at_y(y, 5))/2; z = (at_y(y, 4)+at_y(y, 6))/2+.35; M.box('hull2', (s*(x+.10),y,z-.42), (.30,1.5,.84), bevel=.05, plain=True); [M.box('glow', (s*(x+.27),y-.42+k*.42,z-.14), (.05,.26,.30), bevel=0) for k in range(3)]
        for y in (-13.2,4.6):
            x = (at_y(y, 3)+at_y(y, 5))/2; z = at_y(y, 6); M.box('hull', (s*(x+.08),y,z+.15), (.34,1.5,2.4), taper=(.9,.9), bevel=.05, plain=True); M.box('dark', (s*(x+.25),y,z+.25), (.08,1.0,2.0), bevel=.02, plain=True); M.box('glow', (s*(x+.30),y,z+2.35), (.08,.4,.07), bevel=0)
            M.box('hull2', (s*(x+.7),y,z-.05), (1.4,2.4,.14), bevel=.02, plain=True); rail(M, [(s*(x+1.35),y-1.2,z+.09),(s*(x+1.35),y+1.2,z+.09)], 1.05, step=1.2); ladder(M, (s*(x+1.4),y,.7), (s*(x+1.4),y,z+.1), .5, side=(0,1,0))
    for s in (-1, 1):
        for k in range(13): y = -21.5+k*3.1; M.box('paint2' if k % 4 else 'hull2', (s*(at_y(y,1)-.55),y,deck(0,y)-.05), (.5,.9+.5*(k % 3),.42), taper=(.8,.9), bevel=.03, plain=True)
    M.box('hull2', (-5.2,-18.5,deck(0,-18.5)+.02), (3.4,9.8,.10), rot=(math.degrees(math.atan2(deck(0,-15)-deck(0,-22),7)),0,0), bevel=0, plain=True)
    for s in (-1, 1):   # lugs for the cables of the airlifter, see Lifter.HOLD
        for y in (-2.1,-11.1): z = deck(0, y); M.box('hull2', (s*3.6,y,z), (1.3,1.1,.45), taper=(.8,.8), bevel=.05, plain=True); M.poly('gold', [(-.5,0),(.5,0),(.3,.75),(.12,.95),(-.12,.95),(-.3,.75)], .26, (s*3.6-.13,y,z+.35), (90,0,90), .04); M.cyl('dark', (s*3.6-.2,y,z+.95), .17, .4, rot=(0,90,0), seg=12, bevel=0)
    underside(M, -27.0, 22.0, lambda y: min(8.4, at_y(y, 5)-2.4), lambda y: at_y(y, 7), 12)
    # tower on the starboard quarter: two offset storeys, a slit of windows, a mast
    X, Y = 5.2, -15.2; z = deck(0, Y); M.box('paint', (X,Y,z-.2), (5.2,7.4,1.9), taper=(.90,.90), bevel=.10); M.box('hull', (X,Y+.4,z+1.65), (4.2,5.6,.35), bevel=.05, plain=True); M.box('paint', (X-.2,Y+.6,z+1.95), (3.7,4.8,1.45), taper=(.86,.84), shift=(0,-.15), bevel=.08, plain=True)
    for k in range(6): M.box('glow' if k != 4 else 'glass', (X-1.75+k*.62,Y+2.86,z+2.45), (.46,.05,.48), rot=(12,0,0), bevel=0); M.box('glow' if k not in (0, 3) else 'glass', (X-2.0,Y-1.0+k*.62,z+2.45), (.05,.46,.48), rot=(0,9,0), bevel=0)
    M.box('oxide', (X-.2,Y+.75,z+3.38), (4.1,5.3,.22), bevel=.05, plain=True); rail(M, [(X-2.4,Y+3.4,z+2.0),(X+2.0,Y+3.4,z+2.0)], 1.0, step=1.2)
    M.tube('dark', [(X+1.0,Y-1.0,z+3.5),(X+1.0,Y-1.2,z+7.4)], .09, 7, .03); M.ball('glow', (X+1.0,Y-1.2,z+7.5), .13, seg=8); [M.tube('steel', [(X+1.0-w,Y-1.1,z+q),(X+1.0+w,Y-1.1,z+q)], .03, 5) for w, q in ((.8,5.2),(.5,6.2))]; M.lathe('hull2', (X-1.0,Y-.6,z+3.55), [(.55,0),(.55,.3),(.42,.62),(.05,.7)], 14)
    # port quarter: a bank of coolers, and the stern fan that throws the dust
    for k in range(3): y = -21.6+k*3.1; z = deck(0, y); M.lathe('hull2', (-5.2,y,z+.05), [(1.32,0),(1.32,.55),(1.18,.66),(1.02,.62),(1.02,.2)], 20); [M.box('steel', (-5.2,y,z+.42), (2.1,.09,.05), rot=(0,0,a), bevel=0) for a in (0,45,90,135)]; M.lathe('dark', (-5.2,y,z+.2), [(.28,0),(.28,.26),(.05,.3)], 10)
    for k in range(5):
        x = -5.4+k*2.7; a = x*2.2; M.box('hull', (x,-27.4,3.9), (2.2,2.2,2.0), taper=(.9,.8), rot=(28,0,-a), bevel=.07, plain=True); M.box('dark', (x*1.03,-28.45,4.15), (1.7,.3,1.4), rot=(28,0,-a), bevel=0, plain=True); [M.box('hull2', (x*1.03,-28.62,4.32+q*.34), (1.7,.22,.07), rot=(50,0,-a), bevel=0) for q in range(4)]
    for s in (-1, 1): lamp(M, (s*8.0,-27.0,5.2), .22, rot=(90,0,0))
    # bow: a brow over the drum and two splayed jaws that herd the sand together
    M.poly('paint', [(-9.6,0),(9.6,0),(7.9,3.0),(-7.9,3.0)], .5, (0,23.2,4.6), (-9,0,0), .08); clad(M, Quad((-9.0,23.5,5.14),(9.0,23.5,5.14),(7.6,25.9,4.76),(-7.6,25.9,4.76)), 'oxide', big=3.0, thick=.10, gap=.08, rng=rng, busy=.12, bolts=False); [M.box('steel', (-7.2+k*.96,26.1,3.95), (.40,.8,.24), rot=(-24,0,0), taper=(.6,.5), bevel=0) for k in range(16)]
    for k in range(6): M.box('glow' if k != 2 else 'glass', (-3.3+k*1.32,23.72,5.42), (.7,.14,.20), rot=(-9,0,0), bevel=0)
    for s in (-1, 1):
        # a mouldboard hollow like a plough, ribbed behind, with a cutting edge in worn pieces
        A, B = V((s*8.3,23.3,0)), V((s*13.3,29.8,0)); D = (B-A).normalized(); N = V((D.y*s,-D.x*s,0)); L = (B-A).length; W = [(.0,-.05),(.34,.55),(.50,1.15),(.44,1.8),(.14,2.45),(-.18,2.85)]; at = lambda u, k, o=0: A+D*u+N*(W[k][0]+o)+V((0,0,W[k][1]))
        for k in range(5):
            for q in range(4): u0, u1 = L*q/4+.03, L*(q+1)/4-.03; slab('steel' if k < 2 else ('oxide' if k == 4 else ('paint2' if (q+k) % 3 == 0 else 'paint')), [at(u0,k+1),at(u1,k+1),at(u1,k),at(u0,k)], N, [0,0,0,0], .16)
        for q in range(6): u = .25+(L-.5)*q/5; M.poly('hull', [(.18,0),(1.75,0),(1.65,.7),(1.0,2.0),(.72,2.8),(.05,2.8),(.34,2.4),(.62,1.8),(.68,1.15),(.54,.55)], .20, A+D*(u-.1), (90,0,math.degrees(math.atan2(N.y,N.x))), .03)
        for z, o, w in ((.35,1.35,.26),(1.45,1.05,.20),(2.6,.55,.24)): M.tube('hull2', [A+N*(o+.1)+V((0,0,z)), B+N*(o+.1)+V((0,0,z))], w, 8)
        for q in range(8): u = L*(q+.5)/8; M.box('steel', A+D*u-N*.10+V((0,0,-.32+.05*(q*5 % 3))), (.95,.24,.62), taper=(.94,.35), rot=(0,0,math.degrees(math.atan2(D.y,D.x))), bevel=0); [M.cyl('dark', A+D*(u+w)+N*-.02+V((0,0,.18)), .07, .10, rot=(90,0,math.degrees(math.atan2(D.y,D.x))), seg=6, bevel=0) for w in (-.28,.28)]
        for q in range(3): p = B-D*.1; M.box('steel', p+D*.45+V((0,0,-.2+q*.55)), (1.1,.34,.42), taper=(.4,.5), rot=(0,-14,math.degrees(math.atan2(D.y,D.x))), bevel=0)   # tip teeth
        M.box('hull2', (s*9.0,21.6,.9), (1.7,3.6,1.5), taper=(.8,.8), bevel=.10, plain=True); M.tube('copper', [(s*9.2,20.6,4.0),(s*10.2,22.6,3.7),(s*10.7,25.0,2.9)], .07, 6)
        ram(M, (s*9.3,19.6,4.4), (s*11.7,25.6,2.9), .24); ram(M, (s*8.3,20.4,4.6), (s*10.1,25.2,2.95), .18); lamp(M, (s*8.4,25.0,5.4), .26); lamp(M, (s*13.2,28.6,3.2), .18); M.lathe('steel', (s*8.0,24.6,1.9), [(1.25,0),(1.3,.05),(1.3,.3),(.7,.42),(.05,.44)], 18, rot=(0,s*90,0))
    M.box('dark', (0,21.6,1.4), (15.0,2.0,3.4), bevel=.08, plain=True)
    # track units: frame, wheels and covers. The plates themselves run round in the game, see EntView
    for si, s in enumerate((-1, 1)):
        for j, y in enumerate((13.2,-2.6,-18.4)):
            x = s*(11.1 if j else 9.1); M.part('bogie%d' % (si*3+j), (x,y,0)); M.box('hull2', (x,y,1.15), (3.9,12.0,1.3), taper=(.92,.80), bevel=.10, plain=True); M.box('hull', (x-s*.5,y,2.45), (2.4,3.4,1.7), taper=(.8,.8), bevel=.10, plain=True)
            for q in (-5.7, 5.7): M.lathe('dark', (x,y+q,1.5), [(.2,-1.95),(1.05,-1.9),(1.22,-1.5),(1.22,1.5),(1.05,1.9),(.2,1.95)], 16, rot=(0,90,0)); M.lathe('steel', (x+s*1.9,y+q,1.5), [(.75,0),(.75,.12),(.3,.28),(.02,.3)], 12, rot=(0,s*90,0))
            for q in range(6): M.lathe('dark', (x,y-3.9+q*1.56,.74), [(.1,-1.98),(.58,-1.94),(.58,1.94),(.1,1.98)], 12, rot=(0,90,0)); M.cyl('steel', (x+s*1.95-(.1 if s < 0 else 0),y-3.9+q*1.56,.74), .22, .1, rot=(0,90,0), seg=8, bevel=0)
            for q in (-1, 1): ram(M, (x+s*.5,y+q*2.6,2.3), (x-s*.6,y+q*1.3,4.1), .16)
    # one track plate, laid round the units by the game
    M.part('pad', (0,0,0)); M.box('hull2', (0,0,-.11), (4.5,.74,.20), taper=(1,.86), bevel=0, plain=True); M.box('steel', (0,0,.09), (4.3,.20,.17), taper=(.96,.5), bevel=0, plain=True); [M.box('steel', (q,-.02,.08), (.5,.62,.12), taper=(.8,.7), bevel=0, plain=True) for q in (-1.5,1.5)]
    # drum with paddles in a zigzag
    A = (0,24.6,1.9); M.part('drum', A); M.lathe('dark', A, [(.4,-7.85),(1.15,-7.8),(1.15,7.8),(.4,7.85)], 18, rot=(0,90,0))
    for r in range(17):
        for k in range(5): t = k/5*tau+(r % 2)*.63+r*.09; x = -7.4+r*.925; M.box('oxide' if r % 4 == 0 else 'hull2', (x,A[1]+1.1*cos(t),A[2]+1.1*sin(t)), (.80,.16,.62), rot=(math.degrees(t)-90,0,0), bevel=0); M.box('steel', (x,A[1]+1.62*cos(t),A[2]+1.62*sin(t)), (.74,.10,.22), taper=(.8,.3), rot=(math.degrees(t)-90,0,0), bevel=0)

@model
def leviathan(M):
    # 52 m factory on one giant track a side. A carapace of seven overlapping bands over a refinery, a lit bridge above a mouth as wide as the machine, bins and stacks astern.
    import bmesh; M.fine = 3.4; rng = random.Random(8); V = Vector; add = M._add; M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m, at, rot, bevel, 1, smooth)   # one cut per edge is enough at this size
    S = Loft([(-20.6,3.4,3.0,1.0,7.6,3.0),(-18.6,5.3,5.2,1.6,7.4,3.0),(-14,6.35,6.9,1.8,7.2,2.9),(-8,6.6,7.5,1.8,7.2,2.9),(-2,6.35,7.0,1.8,7.2,2.9),(3.2,5.9,5.7,1.8,7.1,3.1),(7.6,5.4,4.2,1.6,6.9,3.6)])
    C = Loft([(-21.5,3.9,1.2,1.3,4.9,6),(-12,4.7,1.5,1.7,4.9,6),(6,4.7,1.5,1.7,4.9,6),(14,4.5,1.4,1.5,4.9,6),(17.2,4.0,1.0,1.0,4.8,6)])
    skin(M, 'dark', C, 12, 24); plates(M, 'hull2', C, [.04+k*.36 for k in range(12)], [-.085, .0, .085], gap=.06, off=0, thick=.07, nu=2, nv=2, jitter=.03, rng=rng); plates(M, 'hull2', C, [.04+k*.36 for k in range(12)], [.415, .5, .585], gap=.06, off=0, thick=.07, nu=2, nv=2, jitter=.03, rng=rng)
    skin(M, 'dark', S, 24, 36); underside(M, -19.5, 14.0, lambda y: 3.3, lambda y: 3.3, 9)
    # carapace: every band starts tucked under the one ahead of it and flares toward the tail
    U = [.10, .95, 1.80, 2.62, 3.44, 4.26, 5.08, 5.92]
    for i in range(7):
        a, b = U[i], U[i+1]+.10; F = lambda u, v, a=a, b=b: S(u, v) + (S(u, v)-V((0, S(u, v).y, 7.2))).normalized()*(.62*(1-(u-a)/(b-a))); vs = [.015+k*.0588 for k in range(9)]; vs = vs[:-1] + [.5-q for q in reversed(vs[:-1])]
        low = lambda j: j in (0, 1, 14, 15) or i % 3 == 1 and 4 < j < 11; [plates(M, m, F, [a, a+(b-a)*.5, b], vs, gap=.05, off=.03, thick=.13, cham=.035, nu=1, nv=2, jitter=.03, skip=lambda r, j, i=i, t=t: low(j) != t or i in (2, 4) and j in (0, 1, 14, 15) and r == 0, rng=rng) for m, t in (('hull', False), ('dark', True))]
        rim = [F(a-.02, .012+.976*.5*k/18) for k in range(19)]; M.tube('gold' if i % 2 else 'copper', rim, .10, 6); M.tube('dark', [F(a+.03, .012+.976*.5*k/14) - V((0,0,.12)) for k in range(15)], .20, 5)
        for _ in range(9):   # hatches, louvres and patches, so that no two plates are alike
            k = rng.random(); u = a+.25+(b-a-.5)*rng.random(); v = .03+.43*rng.random(); v = v if rng.random() < .5 else .5-v; w, h = (.10,.014) if k < .4 else ((.07,.026) if k < .7 else (.16,.020))
            if k < .4: [plate(M, 'hull2', F, (u-w, u+w, v+(q-2)*.0065-.0022, v+(q-2)*.0065+.0022), .15, .10, .03) for q in range(5)]
            else: plate(M, 'hull2' if k < .55 else 'hull', F, (u-w, u+w, v-h, v+h), .13, .10, .03); k > .7 or plate(M, 'dark', F, (u-w*.25, u+w*.25, v-h*.2, v+h*.2), .22, .06, .02)
    for s in (-1, 1):
        for y in (-13.6,-1.4): p = S({-13.6:2.07, -1.4:4.11}[y], .165 if s > 0 else .335); M.box('hull2', (p.x,y,p.z-.3), (1.5,2.2,1.0), taper=(.7,.7), bevel=.10, plain=True); M.poly('gold', [(-.8,0),(.8,0),(.55,1.1),(.25,1.45),(-.25,1.45),(-.55,1.1)], .34, (p.x-.17,y,p.z+.55), (90,0,90), .05); M.cyl('dark', (p.x-.24,y,p.z+1.42), .27, .48, rot=(0,90,0), seg=16, bevel=0)   # hoist lugs
    # spine walk with rails, exhaust stacks in two rows leaning astern, a heat exchanger between them
    M.box('hull2', (0,-7.4,14.45), (2.3,17.5,.34), bevel=.05, plain=True); [M.box('dark', (0,-15.4+i*.98,14.79), (1.9,.62,.05), bevel=0) for i in range(17)]; ribs(M, 'steel', 0, -10.4, 14.8, .9, 12, .10, .42, 1.0, 'y')
    for s in (-1, 1): rail(M, [(s*1.1,-16,14.79),(s*1.1,1.1,14.79)], 1.05, step=1.7)
    for j, y in enumerate((-15.6,-11.9,-8.2)):
        for s in (-1, 1):
            h = 7.4-.7*j; q = (s*(2.7+.25*(j % 2)),y,12.9-.1*(j == 0)); M.lathe('hull2', q, [(.95,0),(.95,1.25),(.70,1.45),(.62,1.5),(.58,h-.8),(.70,h-.7),(.70,h),(.56,h),(.50,h-1.4)], 18, rot=(11,0,0)); D = V((0,-.191,.982))
            for t in (.36, .50, .64): M.lathe('steel', V(q)+D*h*t, [(.58,-.05),(.68,-.03),(.68,.09),(.58,.11)], 16, rot=(11,0,0))
            M.lathe('copper', V(q)+D*(h-.62), [(.68,0),(.76,.03),(.76,.16),(.68,.19)], 16, rot=(11,0,0)); M.tube('steel', [V(q)+D*h*.7+V((0,.8,0)), V((s*1.6,y+3.0,14.3))], .05, 5)
    # head and mouth
    H = Loft([(5.2,5.0,3.6,2.0,7.0,3.8),(9,5.2,3.3,2.5,6.9,4.4),(13,5.0,2.4,2.5,6.5,4.6),(16.6,4.6,1.0,2.0,5.9,5)]); skin(M, 'dark', H, 12, 28); vh = [.0, .06, .125, .20, .30, .375, .44, .50]
    plates(M, 'hull', H, [.05, .55, 1.05, 1.5, 2.0, 2.5, 2.95], vh, gap=.05, off=0, thick=.12, cham=.03, nu=2, nv=2, jitter=.04, rng=rng); plates(M, 'hull2', H, [.05, .7, 1.4, 2.1, 2.95], [.90, .95, 1.0], gap=.05, off=0, thick=.08, nu=2, nv=1, rng=rng); plates(M, 'hull2', H, [.05, .7, 1.4, 2.1, 2.95], [.5, .55, .60], gap=.05, off=0, thick=.08, nu=2, nv=1, rng=rng)
    K = Loft([(12.5,5.2,.6,.5,6.3,5),(16,6.5,.7,.5,6.0,5),(20,7.0,.7,.45,5.1,5),(23.4,7.0,.5,.35,4.0,5),(25.3,6.9,.25,.2,3.0,5)]); skin(M, 'dark', K, 10, 24); M.tube('copper', [K(3.93, .03+.047*k)+V((0,0,.05)) for k in range(11)], .12, 6); plates(M, 'hull', K, [.05, .8, 1.6, 2.4, 3.2, 3.95], [.05+.0445*k for k in range(10)], gap=.05, off=0, thick=.11, cham=.03, nu=2, nv=1, jitter=.03, rng=rng)
    for _ in range(16): u = .4+3.1*rng.random(); v = .08+.34*rng.random(); k = rng.random(); [plate(M, 'dark', K, (u-.11, u+.11, v+(q-2)*.009-.003, v+(q-2)*.009+.003), .11, .09, .03) for q in range(5)] if k < .5 else plate(M, 'hull2' if k < .8 else 'dark', K, (u-.13, u+.13, v-.02, v+.02), .10, .10, .03)
    for v in (.06, .185, .315, .44): M.tube('dark', [K(.3+k*.4, v)+V((0,0,.22)) for k in range(10)], .13, 6)
    for k in range(24): M.box('steel', (-6.55+k*.57,25.45,2.72), (.26,.95,.24), rot=(-34,0,0), taper=(.7,.5), bevel=0)
    M.box('dark', (0,18.4,1.6), (11.6,3.6,3.6), taper=(1,.5), shift=(0,-1.2), bevel=.08, plain=True); [M.box('hull2', (-5+k*2,20.1,1.1), (.24,1.4,3.4), rot=(18,0,0), bevel=.02) for k in range(6)]
    for s in (-1, 1):   # arms that carry the drums
        M.poly('hull2', [(10.5,7.4),(15,7.2),(20,5.2),(24.6,2.6),(25.0,1.7),(24.4,.8),(23.0,.75),(20.6,2.4),(15.5,4.5),(10.5,5.2)], .55, (s*7.15-.275,0,0), (90,0,90), .07); M.poly('dark', [(12,6.7),(15,6.5),(19.4,4.8),(22.6,2.9),(20.4,3.2),(15.6,5.2),(12,5.8)], .72, (s*7.15-.36,0,0), (90,0,90), .04)
        M.lathe('steel', (s*7.42,23.7,1.72), [(.02,-.02),(.95,0),(.95,.16),(.6,.22),(.55,.34),(.02,.36)], 24, rot=(0,s*90,0)); M.bolts('dark', (s*7.58,23.7,1.72), .78, 10, .07, (0,s*90,0), .06); M.lathe('steel', (s*7.35,12.2,6.3), [(.02,0),(1.05,0),(1.05,.25),(.7,.32),(.62,.5),(.02,.52)], 24, rot=(0,s*90,0)); M.lathe('gold', (s*7.86,12.2,6.3), [(.02,0),(.42,0),(.42,.08),(.02,.09)], 18, rot=(0,s*90,0)); M.box('hull2', (s*5.9,12.2,5.4), (2.6,1.9,1.8), bevel=.12, plain=True)
        for d in (0, .55): ram(M, (s*(6.2+d),12.9,8.3), (s*(6.7+d*.6),19.4,5.7), .20)
        for z, r in ((5.55,.16),(5.15,.11)): M.tube('copper', [(s*4.9,10,z),(s*6.2,14.6,z+.1),(s*6.6,18,z-.6),(s*6.65,21.4,z-2.0)], r, 8)
        lamp(M, (s*6.9,21.4,5.35), .30); lamp(M, (s*6.2,21.6,5.42), .22)
    # bridge: a low armoured head, one slit of windows under a heavy brow
    B = Loft([(3.4,2.6,2.0,.8,10.2,3.6),(5.4,3.9,2.9,1.0,10.3,4.2),(9.4,4.5,2.9,1.0,10.2,4.8),(12.2,4.4,2.1,1.0,9.9,5.2)]); skin(M, 'hull2', B, 10, 32); plates(M, 'hull', B, [.05, .7, 1.3, 1.95, 2.55], [.0, .07, .14, .20, .30, .36, .43, .50], gap=.05, off=0, thick=.10, cham=.03, nu=2, nv=2, jitter=.04, rng=rng); W = lambda t, r=0: V(((14+r)*sin(t), 12.55-14+(14+r)*cos(t), 0))
    M.box('hull2', (0,11.6,9.0), (8.9,2.1,1.35), taper=(.98,.9), bevel=.08, plain=True)
    for k in range(11):
        t = (k-5)*.0605; M.box('glow' if k not in (3, 8) else 'glass', W(t, -.05)+V((0,0,10.42)), (.80,.05,.86), rot=(-13,0,-math.degrees(t)), bevel=0); t += .03025; [M.box('hull2', W(t+(-.0605 if q else 0), .02)+V((0,0,10.30)), (.13,.30,1.12), rot=(-13,0,-math.degrees(t)), bevel=0) for q in ((0, 1) if k == 0 else (0,))]
    for k in range(6): t = (k-2.5)*.112; M.box('hull', W(t, -.55)+V((0,0,11.36)), (1.60,2.1,.26), taper=(.97,.93), rot=(-7,0,-math.degrees(t)), bevel=.05, plain=True); M.box('gold', W(t, .53)+V((0,0,11.26)), (1.58,.10,.20), rot=(-7,0,-math.degrees(t)), bevel=.02); M.box('hull', W(t, .02)+V((0,0,9.72)), (1.56,.75,.55), taper=(.97,.6), rot=(0,0,-math.degrees(t)), bevel=.05, plain=True)
    rail(M, [(-4.3,13.4,9.05),(4.3,13.4,9.05)], 1.0, step=1.5); [rail(M, [(q*4.9,4.4,10.0),(q*5.1,11.6,9.6)], 1.05, step=1.6) for q in (-1, 1)]; [M.box('hull2', (q*4.75,8,9.55), (1.3,7.6,.22), rot=(-3,0,0), bevel=.03, plain=True) for q in (-1, 1)]
    M.box('hull2', (-1.9,7.2,12.9), (1.9,2.8,.9), taper=(.8,.8), bevel=.08); M.box('hull', (1.7,5.8,12.9), (1.3,1.6,.7), taper=(.8,.8), bevel=.06, plain=True)
    M.tube('dark', [(1.5,8.2,12.9),(1.5,8.0,20.2)], .13, 8, .04); M.ball('glow', (1.5,8.0,20.3), .16, seg=10); [M.tube('steel', [(1.5-w,8.05,z),(1.5+w,8.05,z)], .035, 5) for w, z in ((1.0,16.2),(.7,17.6),(.45,18.8))]; M.tube('steel', [(1.5,8.05,17.8),(0,2.8,14.8)], .02, 4)
    M.lathe('hull2', (-1.7,7.4,13.7), [(.5,0),(.5,.25),(.2,.35),(.2,1.1)], 14); M.lathe('white', (-1.7,7.4,14.9), [(.05,-.22),(.55,-.05),(.9,.28),(.86,.29),(.5,.05),(.03,-.1)], 18, rot=(-62,0,-24))
    for s in (-1, 1): M.lathe('hull2', (s*3.6,11.6,11.6), [(.26,0),(.26,.5),(.14,.55)], 10); lamp(M, (s*3.6,11.9,12.35), .34)
    # galleries along both flanks: the yardstick on the machine itself
    for s in (-1, 1):
        G = 5.95; M.box('hull2', (s*7.45,-5.4,G-.26), (2.1,28.6,.26), bevel=.04, plain=True); [M.box('dark', (s*7.5,-19.1+i*1.62,G), (1.7,1.45,.035), bevel=0, plain=True) for i in range(17)]; M.box('hull', (s*8.46,-5.4,G-.34), (.14,28.7,.42), bevel=.03, plain=True); rail(M, [(s*8.42,-19.6,G),(s*8.42,8.8,G)], 1.1, step=2.0); rail(M, [(s*6.6,-19.6,G),(s*8.42,-19.6,G)], 1.1)
        for i in range(8): y = -18.6+i*3.8; M.poly('hull2', [(0,0),(2.0,0),(2.0,-.25),(.4,-1.5),(0,-1.5)], .22, (s*6.45,y+(.11 if s < 0 else -.11),G-.26), (90,0,0) if s > 0 else (90,0,180), .02)
        for i, y in enumerate((-15.9,-11.0,-6.1,-1.1,3.4)):   # doors with a lamp over them, lit ports between
            x = abs(S({0:1.62, 1:2.5, 2:3.3, 3:4.17, 4:5.05}[i], .0).x)+.34; M.box('hull', (s*x,y,G), (.5,1.5,2.5), taper=(.6,.9), bevel=.06, plain=True); M.box('dark', (s*(x+.22),y,G+.08), (.08,1.0,2.05), rot=(0,-s*2.3,0), bevel=.02, plain=True); M.box('steel', (s*(x+.28),y+.34,G+1.0), (.05,.06,.26), bevel=0); M.box('glow', (s*(x+.25),y,G+2.30), (.12,.4,.07), bevel=0)
            for d in (1.75, 2.75): z = G+1.55; M.lathe('steel', (s*(x-.12),y+d,z), [(.36,0),(.36,.14),(.26,.18)], 14, rot=(0,s*88,0)); M.ball('glow', (s*(x+.02),y+d,z), .25, (.25,1,1), 10)
        for z, r, m in ((5.05,.24,'copper'),(4.55,.15,'steel'),(4.2,.15,'copper'),(3.75,.10,'steel')): M.tube(m, [(s*4.2,-20.6,z+.2),(s*5.35,-18.8,z),(s*5.45,8.0,z),(s*4.7,11.2,z+.2)], r, 9); [M.box('dark', (s*5.4,-16+i*4.7,z-r-.03), (.3,.16,2*r+.06), bevel=0) for i in range(6)]
        for y in (-11.4,-.6): M.lathe('hull2', (s*5.7,y,3.7), [(.02,-1.7),(.55,-1.6),(.75,-1.2),(.75,1.2),(.55,1.6),(.02,1.7)], 18, rot=(-90,0,0)); [M.lathe('steel', (s*5.7,y+q,3.7), [(.75,-.07),(.81,-.06),(.81,.06),(.75,.07)], 18, rot=(-90,0,0)) for q in (-.9,0,.9)]
        ladder(M, (s*8.75,7.9,4.0), (s*8.75,7.9,7.0), .5, side=(0,1,0)); M.box('hull2', (s*7.4,9.6,G-.26), (2.0,2.0,.26), bevel=.03, plain=True)
        for i in range(14): M.box('steel', (s*6.35,3.9+i*.30,G+.12+i*.29), (1.0,.30,.05), bevel=0)   # stair from the gallery to the bridge deck
        for x in (5.85, 6.85): M.tube('hull2', [(s*x,3.7,G),(s*x,8.1,G+4.05)], .07, 6); M.tube('steel', [(s*x,3.7,G+1.05),(s*x,8.1,G+5.1)], .03, 5); [M.tube('steel', [(s*x,3.7+t*4.4,G+t*4.05),(s*x,3.7+t*4.4,G+1.05+t*4.05)], .025, 5) for t in (0,.33,.66,1)]
    for s in (-1, 1):
        for u in (2.18, 3.82):
            for q in range(5): p = S(u-.32+q*.16, .05 if s > 0 else .45); M.tube('copper' if q % 2 else 'steel', [S(u-.32+q*.16, (lambda t: t if s > 0 else .5-t)(t))+V((s*.12,0,0)) for t in (.01,.04,.07,.10,.13)], .12, 7)
    # stern: sorting bins under a conveyor that climbs out of the shell, chutes for the tailings
    M.box('hull2', (0,-22.6,4.7), (13.4,5.4,.45), bevel=.06, plain=True); M.box('dark', (0,-22,3.3), (8.5,4.6,1.4), taper=(1.1,1.05), bevel=.08, plain=True)
    for i, x in enumerate((-4.7,-1.57,1.57,4.7)):
        M.box('hull', (x,-23.1,5.15), (2.2,2.9,3.1), taper=(1.30,1.25), bevel=.06, plain=True); [M.box('hull2', (x,-23.1,5.15+z), (2.2*(1+.30*z/3.1)+.22,2.9*(1+.25*z/3.1)+.22,.22), bevel=.03, plain=True) for z in (.5,1.7,2.85)]; M.box('dark', (x,-23.1,8.24), (2.5,3.2,.04), bevel=0, plain=True); M.lathe('spice', (x,-23.0,8.05), [(1.25,0),(1.0,.35),(.5,.8),(.05,1.0+.12*i)], 14, lobes=3, depth=.05); M.box('house' if i in (0, 3) else 'gold', (x,-24.93,6.9), (1.3,.05,.55), rot=(6.7,0,0), bevel=.01)
        M.lathe('dark', (x,-23.2,3.2), [(.35,0),(.45,.1),(.8,1.5)], 14)
    rail(M, [(-6.6,-20.2,5.15),(-6.6,-25.2,5.15),(6.6,-25.2,5.15),(6.6,-20.2,5.15)], 1.1, step=1.9)
    M.box('hull2', (0,-20.4,9.9), (10.6,1.6,.5), bevel=.06, plain=True); M.box('belt', (0,-20.4,10.4), (10.0,1.1,.08), bevel=0); [M.cyl('steel', (-4.8+i*1.2,-21.05,10.5), .11, 1.3, rot=(-90,0,0), seg=8, bevel=0) for i in range(9)]; [M.box('hull2', (x,-21.4,9.2), (1.0,1.6,.8), rot=(28,0,0), bevel=.04, plain=True) for x in (-4.7,-1.57,1.57,4.7)]
    for s in (-1, 1): M.tube('hull2', [(s*3.4,-21.0,4.4),(s*3.7,-24.6,3.9),(s*3.8,-26.2,2.4)], .62, 14, .50); [M.lathe('steel', (s*(3.4+.1*k),-21.8-1.3*k,4.3-.12*k), [(.62,-.08),(.74,-.06),(.74,.06),(.62,.08)], 16, rot=(82,0,0)) for k in range(3)]; lamp(M, (s*6.4,-25.3,6.6), .22, rot=(90,0,0)); M.tube('hull2', [(s*4.9,-20.4,5.1),(s*4.9,-20.4,9.9)], .16, 8)
    # track units ride up and down on their own. The plates are laid round them by the game: EntView.TRACKS holds the same loop
    for si, s in enumerate((-1, 1)):
        n = si; y = -3.0; x = s*8.6; h = 15.2; Y = lambda q: y+q; o = lambda d: x+s*d; M.part('bogie%d' % n, (x,y,0))
        # long walking beam, cross axles into the hull and the rams that hold it
        M.poly('hull2', [(-h+.9,2.25),(-h+2.4,2.85),(h-2.4,2.85),(h-.9,2.25),(h-1.6,1.0),(h-3.0,.55),(-h+3.0,.55),(-h+1.6,1.0)], 2.1, (x-1.05,y,0), (90,0,90), .10)
        for q in (-11.4,-3.8,3.8,11.4):
            M.lathe('dark', (o(-1.0),Y(q),2.0), [(.1,0),(1.05,0),(1.05,1.9),(.85,2.1),(.85,3.6),(.1,3.6)], 18, rot=(0,-s*90,0)); M.box('hull2', (o(-2.6),Y(q),1.2), (1.5,2.6,2.2), taper=(.8,.7), bevel=.14, plain=True)
            for d in (-1, 1): M.tube('dark', [(o(-3.0),Y(q+d*.6),5.3),(o(-2.0),Y(q+d*1.45),3.9)], .30, 10); M.tube('steel', [(o(-2.0),Y(q+d*1.45),3.9),(o(-1.3),Y(q+d*1.9),2.7)], .19, 9)
        # road wheels in pairs on rocker arms, seen under the skirt
        W = [-13.0+k*2.0 for k in range(14)]
        for q in W: M.lathe('dark', (x,Y(q),.18), [(.74,-1.38),(.80,-1.25),(.80,1.25),(.74,1.38),(.2,1.42)], 14, rot=(0,90,0)); M.lathe('steel', (o(1.36),Y(q),.18), [(.62,0),(.60,.06),(.28,.16),(.02,.32)], 10, rot=(0,s*90,0))
        for q in W[::2]: M.poly('hull2', [(-1.15,-.22),(1.15,-.22),(1.15,.22),(.35,1.15),(-.35,1.15),(-1.15,.22)], .22, (o(1.48)-.11,Y(q+1.0),.22), (90,0,90), .05); M.lathe('gold', (o(1.60),Y(q+1.0),1.05), [(.26,0),(.26,.10),(.02,.12)], 10, rot=(0,s*90,0))
        # armoured skirt over the upper run: thick plates with gaps, a kick rail, brackets
        N = 13; L = 2*(h-1.0)/N
        for k in range(N):
            q = -h+1.0+(k+.5)*L; low = .55 if k % 3 == 1 else 0; M.box('hull' if k % 4 != 2 else 'hull2', (o(1.86),Y(q),1.62-low), (.26,L-.12,2.35+low), taper=(.85,.985), rot=(0,-s*3,0), bevel=.05, plain=True); M.box('hull2', (o(2.02),Y(q),2.55), (.10,L-.7,.75), bevel=.03, plain=True); M.box('steel', (o(2.06),Y(q),1.95), (.08,L-.5,.10), bevel=0); [M.cyl('steel', (o(1.98)-(.12 if s < 0 else 0),Y(q+d*(L*.5-.35)),3.62), .10, .12, rot=(0,90,0), seg=8, bevel=0) for d in (-1, 1)]
        M.box('hull', (o(1.0),Y(0),3.98), (2.0,2*h-1.6,.14), rot=(0,s*3,0), bevel=.04, plain=True); [M.box('hull2', (o(1.0),Y(-h+1.6+k*(2*h-3.2)/(N-1)),4.10), (1.8,.24,.12), rot=(0,s*3,0), bevel=0, plain=True) for k in range(N)]; M.tube('gold', [(o(2.0),Y(-h+.9),3.96),(o(2.0),Y(h-.9),3.96)], .07, 6); rail(M, [(o(1.9),Y(-h+1.2),4.05),(o(1.9),Y(h-1.2),4.05)], 1.0, step=2.2)
        ladder(M, (o(2.15),Y(h-1.9),.3), (o(2.15),Y(h-1.9),4.1), .5, side=(0,1,0)); lamp(M, (o(1.6),Y(h-.7),4.25), .20)
        # idler ahead, toothed drive wheel astern. Both turn
        for e in (1, -1):
            A = (x,Y(e*h),2.0); M.part('roll%d_%d' % (n, e > 0), A)
            for d in (-1, 1):
                M.lathe('dark', (x+d*.95,A[1],2.0), [(1.15,-.32),(1.50,-.30),(1.50,.30),(1.15,.32)], 20, rot=(0,90,0)); M.lathe('hull2', (x+d*.95,A[1],2.0), [(.2,-.30),(.55,-.30),(.55,.36),(.2,.36)], 14, rot=(0,90,0))
                for k in range(6): t = k/6*tau; M.box('hull2', (x+d*.95,A[1]+.85*cos(t),2.0+.85*sin(t)), (.34,.34,.85), taper=(1,.8), rot=(math.degrees(t)-90,0,0), bevel=0, plain=True); M.box('dark', (x+d*.95,A[1]+.85*cos(t),2.0+.85*sin(t)), (.12,.5,.5), rot=(math.degrees(t)-90,0,0), bevel=0, plain=True)
                if e < 0: [M.box('steel', (x+d*.95,A[1]+1.47*cos(k/14*tau),2.0+1.47*sin(k/14*tau)), (.40,.30,.26), taper=(.9,.5), rot=(math.degrees(k/14*tau)-90,0,0), bevel=0) for k in range(14)]
            M.lathe('dark', A, [(.45,-.7),(.45,.7)], 10, rot=(0,90,0)); M.lathe('steel', (o(1.28),A[1],2.0), [(.62,0),(.62,.12),(.36,.28),(.02,.54)], 12, rot=(0,s*90,0)); M.bolts('dark', (o(1.42),A[1],2.0), .5, 8, .06, (0,s*90,0), .05)
    M.part('pad', (0,0,0)); M.box('dark', (0,0,-.10), (3.3,.84,.22), taper=(1,.9), bevel=0, plain=True); M.box('hull2', (0,.10,.10), (3.4,.20,.26), taper=(.97,.45), bevel=0, plain=True); [M.box('hull2', (q,-.12,.09), (.62,.50,.13), taper=(.8,.8), bevel=0, plain=True) for q in (-1.25,0,1.25)]; [M.box('steel', (q,0,-.30), (.16,.40,.22), taper=(.7,.6), bevel=0, plain=True) for q in (-.35,.35)]
    # drums: picks wound in two spirals from the middle outward, an auger behind
    A = (0,23.7,1.72); M.part('drum', A); M.lathe('dark', A, [(.4,-6.75),(1.12,-6.72),(1.18,-6.4),(1.05,-6.3),(1.05,6.3),(1.18,6.4),(1.12,6.72),(.4,6.75)], 24, rot=(0,90,0))
    for r in range(31):
        for k in range(4): t = k/4*tau+abs(r-15)*.27; x = -6.1+r*.407; M.box('hull2', (x,A[1]+1.0*cos(t),A[2]+1.0*sin(t)), (.26,.34,.30), rot=(math.degrees(t)-90,0,0), bevel=0); M.box('steel', (x,A[1]+1.24*cos(t),A[2]+1.24*sin(t)), (.15,.24,.52), taper=(.5,.12), rot=(math.degrees(t)-62,0,0), bevel=0)
    A = (0,20.9,1.75); M.part('drum2', A); M.lathe('hull2', A, [(.2,-6.0),(.45,-6.0),(.45,6.0),(.2,6.0)], 14, rot=(0,90,0)); bm = bmesh.new(); W = []
    for k in range(97): x = -5.9+k*11.8/96; t = abs(x)*2.0; W.append([bm.verts.new((x+d, A[1]+r*cos(t), A[2]+r*sin(t))) for d, r in ((-.04,.40),(-.02,1.12),(.02,1.12),(.04,.40))])
    for a, b in zip(W, W[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(3)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'steel', (0,0,0), (0,0,0), 0)

@model
def thopter(M):
    # a glider that beats two broad sails, ribbed like a ray's wings; two ducted fans push it along
    L = Loft([(-5.9,.10,.10,.10,2.15,2),(-4.6,.22,.24,.20,2.12,2.2),(-3.0,.46,.50,.40,2.05,2.6),(-1.4,.86,.82,.66,1.98,2.9),(.2,1.10,.98,.80,1.95,3.0),(1.7,1.04,.92,.78,1.92,2.8),(2.9,.72,.62,.60,1.84,2.5),(3.7,.26,.24,.26,1.76,2.2)])
    skin(M, 'hull2', L, 36, 32); rng = random.Random(5); vs = [.0, .09, .17, .25, .33, .41, .5, .60, .70, .80, .90, 1.0]
    plates(M, 'hull', L, [.15, .8, 1.5, 2.2, 2.9, 3.6, 4.35], vs, gap=.016, off=0, thick=.028, cham=.009, nu=4, nv=3, jitter=.006, rng=rng); plates(M, 'hull', L, [4.35, 5.1, 5.8, 6.6], [.55, .65, .75, .85, .95], gap=.016, off=0, thick=.028, cham=.009, nu=4, nv=3, rng=rng)
    plates(M, 'glass', L, [4.42, 5.0, 5.65, 6.35], [.02, .10, .18, .25, .32, .40, .48], gap=.055, off=.0, thick=.03, cham=.008, nu=4, nv=3, rng=rng); plates(M, 'hull2', L, [4.36, 4.44], [.0, .125, .25, .375, .5], gap=0, off=0, thick=.07, nu=1, nv=4, rng=rng)
    M.tube('steel', [(.0,3.6,1.72),(.05,4.7,1.66)], .02, 6, .006); M.box('hull2', (0,-.7,2.72), (.9,2.7,.30), taper=(.6,.7), bevel=.05); vent(M, (0,-1.95,2.75), .6, .25, 3, 180)
    body = M.cur
    for s in (-1, 1):
        M.cur = body   # the sail before this side made itself the current part
        M.lathe('hull2', (s*1.0,.35,2.62), [(.05,-.62),(.30,-.55),(.36,-.2),(.36,.2),(.30,.55),(.05,.62)], 22, rot=(-90,0,0)); M.bolts('steel', (s*1.0,.35+.56,2.62), .20, 8, .025, (-90,0,0), .03)   # shoulder drum
        ram(M, (s*.7,-.9,2.45), (s*1.35,-.35,2.75), .06)
        F = (s*1.28,-2.0,2.05); M.lathe('hull', F, [(.44,.55),(.55,.50),(.60,.25),(.57,-.35),(.46,-.62),(.42,-.60),(.50,-.1),(.48,.42)], 32, rot=(-90,0,0)); M.lathe('dark', F, [(.03,.42),(.14,.22),(.15,-.3),(.03,-.55)], 16, rot=(-90,0,0)); [M.box('steel', (F[0]+.30*cos(k*tau/9),F[1]+.1,F[2]+.30*sin(k*tau/9)), (.34,.015,.10), rot=(28*cos(k*tau/9),-math.degrees(k*tau/9),0), bevel=0) for k in range(9)]; M.lathe('glow', (F[0],F[1]-.52,F[2]), [(.40,0),(.425,.02),(.40,.04)], 28, rot=(-90,0,0)); M.box('hull2', (s*.85,-1.95,1.95), (.7,.75,.16), bevel=.03)
        P = lambda u, v, s=s: Vector((s*(.12+u*1.55), -5.15-.55*u-(1-v)*(.95-.45*u), 2.18+u*.42)); plates(M, 'hull', P, [0, .5, 1], [0, .5, 1], gap=.012, off=0, thick=.03, nu=2, out=Vector((0,0,1))); plates(M, 'hull2', P, [0, .5, 1], [0, .5, 1], gap=.012, off=0, thick=.03, nu=2, out=Vector((0,0,-1)))
        for y, f in ((1.7,.45),(-1.15,-.25)): M.tube('hull2', [(s*.52,y,1.60),(s*1.15,y+f*.4,.85)], .085, 10); ram(M, (s*.52,y+.2,1.62), (s*1.32,y+f*.7,.42), .05); M.tube('steel', [(s*1.1,y+f*.4,.9),(s*1.45,y+f,.10)], .05, 8); M.poly('dark', [(-.13,-.42),(.13,-.42),(.16,.25),(0,.62),(-.16,.25)], .06, (s*1.45,y+f,.02), bevel=.015)
        lamp(M, (s*.42,3.05,1.42), .09)
        # sail: seven ribs fan out from the shoulder, membrane between them. The outer half hangs on its own joint.
        n = 'L' if s < 0 else 'R'; J = Vector((s*1.0,.35,2.75)); K = Vector((s*4.3,.75,2.95)); R = [(9.6,1.3),(9.3,.1),(8.6,-1.2),(7.4,-2.4),(5.9,-3.2),(4.2,-3.6),(2.5,-3.5)]
        def rib(i, t):   # t 0..1 from joint to tip
            x, y = R[i]; q = Vector((s*x, y, 2.95+.10*math.sin(i*1.1))); b = Vector((s*1.0,.35-i*.13,2.75)); p = b.lerp(q, t); p.y += (1-abs(2*t-1)**2)*(.75-.11*i); p.z += .30*sin(pi*t); return p
        def sail(u, v, s=s): u = min(max(u, 0), 5.999); i = int(u); k = u-i; a, b = rib(i, v), rib(i+1, v); p = a.lerp(b, k); p.z -= sin(pi*k)*.16*v; edge = max(0., v-.86)/.14; return p + (rib(i, .8).lerp(rib(i+1, .8), k) - p)*edge*sin(pi*k)*.42
        for part, a, b in (('wing', .0, .46), ('tip', .46, 1.)):
            M.part(part+n, J if part == 'wing' else K, None if part == 'wing' else 'wing'+n)
            for i in range(7): M.tube('hull2' if i else 'hull', [rib(i, a+(b-a)*k/8) for k in range(9)], (.105 if i == 0 else .055)*(1 if part == 'wing' else .8), 8, (.085 if i == 0 else .045)*(1 if part == 'wing' else .28))
            for i in range(6):
                for up, m in ((1, 'sail'), (-1, 'sail')): plate(M, m, sail, (i+.0001, i+.9999, max(a, .05), b), .004, .006, .001, 6, 8 if part == 'wing' else 10, Vector((0,0,up)))
            if part == 'wing': M.ball('dark', J, .26, seg=16); M.ball('dark', K, .15, seg=12); [M.box('steel', rib(0, t), (.05,.30,.26), bevel=.02) for t in (.12,.24,.36)]; hose(M, (s*1.1,.6,2.95), rib(0, .3), -.05, .025)
            else: M.ball('hull2', K, .13, seg=12)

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

def limb(M, m, secs, bevel=.0):
    """Eight sided strut hanging down from the origin. secs: [(z, half width x, half width y, shift x)]"""
    import bmesh; bm = bmesh.new(); R = []; q = .42
    for z, x, y, o in secs: R.append([bm.verts.new((o+a*x, b*y, z)) for a, b in ((1,-q),(1,q),(q,1),(-q,1),(-1,q),(-1,-q),(-q,-1),(q,-1))])
    for a, b in zip(R, R[1:]):
        for j in range(8): bm.faces.new((a[j], a[(j+1) % 8], b[(j+1) % 8], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, (0,0,0), (0,0,0), bevel, 1)
def hoop(M, m, at, prof, seg=40, rot=(0,0,0)):
    """A ring: a closed outline [(radius, z)] turned round the axis."""
    import bmesh; bm = bmesh.new(); R = [[bm.verts.new((r*cos(i/seg*tau), r*sin(i/seg*tau), z)) for r, z in prof] for i in range(seg)]; n = len(prof)
    for i in range(seg):
        a, b = R[i], R[(i+1) % seg]
        for j in range(n): bm.faces.new((a[j], b[j], b[(j+1) % n], a[(j+1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, m, at, rot, 0)
def deck(M, m, line, z, holes, up, seg=40):
    """Flat sheet inside an outline, with round holes (y, radius)."""
    import bmesh; bm = bmesh.new(); E = []
    for L in [[(x, y) for x, y in line]] + [[(r*cos(i/seg*tau), c+r*sin(i/seg*tau)) for i in range(seg)] for c, r in holes]: V = [bm.verts.new((x, y, z)) for x, y in L]; E += [bm.edges.new((V[i], V[(i+1) % len(V)])) for i in range(len(V))]
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=E, normal=(0,0,up)); bm.normal_update()
    for f in bm.faces:
        if f.normal.z*up < 0: f.normal_flip()
    M._add(bm, m, (0,0,0), (0,0,0), 0)
def split(M, m, m2, Q, rng, size, thick, gap):
    """Armour over one flat patch: cut into plates about `size` long, some darker, some with a hatch or louvres."""
    w, h = Q.size(); a, b = max(1, round(w/size)), max(1, round(h/size)); s = thick/.10
    for i in range(a):
        for j in range(b):
            r = (i/a, (i+1)/a, j/b, (j+1)/b); k = rng.random(); pane(M, m2 if k < .18 else m, Q, r, gap, 0, thick*(.75+.5*rng.random()), thick*.35); u, v = (r[0]+r[1])/2, (r[2]+r[3])/2; W, H = w/a, h/b
            if min(W, H) < size*.45: continue
            if .30 < k < .42: [plate(M, m2, Q, (u-.30*W/w, u+.30*W/w, v+(q*.16-.03)*H/h, v+(q*.16+.03)*H/h), thick, thick*.9, thick*.3) for q in (-1.5,-.5,.5,1.5)]
            elif .42 < k < .52: x, y = min(W, .9*s)*.5, min(H, .9*s)*.4; plate(M, m, Q, (u-x/w, u+x/w, v-y/h, v+y/h), thick, thick*.5, thick*.2); plate(M, 'strut', Q, (u-x*.4/w, u+x*.4/w, v-y*.12/h, v+y*.12/h), thick*1.5, thick*.4, thick*.1)

Euler_z = lambda s: Vector((0,-sin(math.radians(38)),cos(math.radians(38))))
# The two flying cranes come from one yard and share their construction. k is the size next to the big one. Arms, claws, hooks, pods and
# fans are built once at the origin; scripts/client/lifter.gd hangs copies of them on the machine and bends the arms to whatever they hold.
def lean(M, f, bevels=0.):
    """Fewer sides on everything round, one cut or none per edge, and small parts share the paint of large ones: a crane is drawn in many pieces."""
    same = dict(steel='strut', dark='strut', copper='gold', pit='strut'); add, lathe, ball, tube, box = M._add, M.lathe, M.ball, M.tube, M.box
    M._add = lambda bm, m, at, rot, bevel, seg=1, smooth=True: add(bm, m if M.cur['name'] == 'body' else same.get(m, m), at, rot, bevel if bevel >= bevels else 0, 1, smooth)
    M.lathe = lambda m, at, prof, seg=32, **k: lathe(m, at, prof, max(6, round(seg*f)), **k); M.ball = lambda m, at, r, scale=(1,1,1), seg=24, **k: ball(m, at, r, scale, max(6, round(seg*f)), **k); M.tube = lambda m, pts, r, seg=10, r2=None: tube(m, pts, r, max(3, round(seg*f)), r2)
def crane_pod(M, k, L, W, R, C, n):
    """Lift housing: two fans in a row inside one faceted cowl. Nose to +Y."""
    import bmesh; rng = random.Random(3); at = [(-1.45,.84),(-.75,1.),(.65,.98),(1.75,.82)]; out = [(1,-.32),(1,.32),(.68,.70),(.13,1.),(-.13,1.),(-.68,.70),(-1,.32),(-1,-.32),(-.68,-.70),(-.13,-1.),(.13,-1.),(.68,-.70)]; M.part('pod', (0,0,0))
    P = [[Vector((x*W*f, y*L*(f**.35 if abs(y) < .9 else f**.12), (z*(1 if abs(y) < .9 else .36)-(.5 if abs(y) > .9 else 0))*k)) for x, y in out] for z, f in at]; far = [j for j in range(12) if abs(out[j][1]) < .9]
    for i in range(3):
        for j in range(12): split(M, 'armour2' if i == 0 else 'armour', 'armour2', Quad(P[i][j], P[i][(j+1) % 12], P[i+1][(j+1) % 12], P[i+1][j]), rng, 4.6*k**.45, .11*k**.7, .05*k**.7)
    for i, up in ((0, -1), (3, 1)):
        deck(M, 'armour2' if i == 0 else 'armour', [(P[i][j].x, P[i][j].y) for j in far], at[i][0]*k, [(c, R+.24*k) for c in C], up, n)
        for q in ((2,3,4,5), (8,9,10,11)): c = [P[i][j] for j in q]; Q = Quad(*(c if up > 0 else c[::-1])); split(M, 'armour2' if i == 0 else 'armour', 'armour2', Q, rng, 4.2*k**.45, .11*k**.7, .05*k**.7)
        for j in range(12): M.tube('gold' if i == 0 and out[j][1]*out[(j+1) % 12][1] > .2 else 'strut', [P[i][j], P[i][(j+1) % 12]], .10*k**.8, 5)
    bm = bmesh.new(); V = [[bm.verts.new(q*.985) for q in A] for A in P]   # wall behind the plates
    for a, b in zip(V, V[1:]): [bm.faces.new((a[j], a[(j+1) % 12], b[(j+1) % 12], b[j])) for j in range(12)]
    for A in (V[0], V[3]): [bm.faces.new([A[j] for j in q]) for q in ((2,3,4,5), (8,9,10,11))]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); M._add(bm, 'strut', (0,0,0), (0,0,0), 0)
    for y in (-1, 1): foil(M, 'armour2', [((0,y*L*.70,1.75*k),(0,y*L*.96,.45*k),.34*k,(1,0,0)),((0,y*L*.78,2.55*k),(0,y*L*1.02,1.9*k),.08*k,(1,0,0))])   # keel fins
    for c in C:
        hoop(M, 'strut', (0,c,0), [(R+.05*k,-1.5*k),(R+.05*k,1.8*k),(R+.32*k,0)], n); hoop(M, 'gold', (0,c,1.8*k), [(R,-.05*k),(R+.20*k,.22*k),(R+.55*k,-.05*k)], n); hoop(M, 'armour', (0,c,-1.5*k), [(R-.02*k,.05*k),(R+.18*k,-.32*k),(R+.58*k,.05*k)], n)
        hoop(M, 'glow', (0,c,-1.05*k), [(R-.03*k,0),(R+.06*k,.08*k),(R-.03*k,.16*k)], n)
        for q in range(5): a = q/5*tau+.3; d = Vector((cos(a), sin(a), 0)); t = Vector((-sin(a), cos(a), 0)); o = Vector((0,c,-.95*k)); foil(M, 'armour2', [(o+d*.5*k-Vector((0,0,.55*k)), o+d*.5*k+Vector((0,0,.45*k)), .30*k, t), (o+d*(R+.1*k)-Vector((0,0,.30*k)), o+d*(R+.1*k)+Vector((0,0,.40*k)), .16*k, t)])
        M.lathe('armour', (0,c,-.95*k), [(.02,-.95*k),(.42*k,-.80*k),(.72*k,-.35*k),(.78*k,.20*k),(.60*k,.55*k)], 16); M.lathe('gold', (0,c,-.95*k), [(.735*k,-.20*k),(.80*k,-.18*k),(.80*k,-.06*k),(.75*k,-.04*k)], 16)
    # intake ridge between the fans, lamps under nose and tail, collar for the pylon on either side
    M.box('armour2', (0,0,1.75*k), (1.1*k,1.7*k,.5*k), taper=(.6,.7), bevel=.05*k, plain=True)
    for s in (-1, 1): M.lathe('strut', (s*W*.95,0,.05*k), [(1.05*k,0),(1.05*k,.45*k),(.80*k,.62*k),(.3*k,.62*k)], 16, rot=(0,s*90,0)); M.lathe('gold', (s*W*.95,0,.05*k), [(.82*k,.44*k),(.90*k,.46*k),(.90*k,.60*k),(.78*k,.64*k)], 16, rot=(0,s*90,0)); lamp(M, (s*W*.13,L*.93,-1.08*k), max(.10, .24*k)); M.ball('glow', (s*W*.93,-L*.33,-.95*k), max(.06,.10*k), seg=8)
    M.part('fan', (0,0,0)); M.lathe('strut', (0,0,-.18*k), [(.62*k,0),(.66*k,.1*k),(.60*k,.7*k),(.30*k,1.05*k),(.02,1.12*k)], 18); M.lathe('gold', (0,0,.12*k), [(.64*k,0),(.70*k,.03*k),(.70*k,.13*k),(.63*k,.16*k)], 18)
    for q in range(9):   # broad scimitars, twisted, tips swept back
        a = q/9*tau; E = []
        for r, w, sw, tw in ((.55*k,.95*k,0,52),(R*.35,1.15*k,.05,40),(R*.7,1.25*k,.16,27),(R*.985,.80*k,.34,18)):
            b = a-sw; d = Vector((cos(b), sin(b), 0)); t = Vector((-sin(b), cos(b), 0)); h = t*cos(math.radians(tw))*w/2-Vector((0,0,1))*sin(math.radians(tw))*w/2; o = d*r+Vector((0,0,.15*k)); E.append((o-h, o+h, .10*k*(1.2-r/R), t.cross(d)))
        foil(M, 'armour', E)
def crane_arm(M, k, A, B, rungs):
    """Thigh of length A, shin of length B, a claw of two talons and a thumb. All hang down from their joint, outside is +X."""
    z = lambda t, L: -t*L; T = math.degrees
    M.part('thigh', (0,0,0)); M.ball('strut', (0,0,0), .95*k, seg=16); limb(M, 'armour', [(-.4*k,.55*k,.70*k,0),(z(.22,A),.85*k,1.0*k,.08*k),(z(.70,A),.80*k,.92*k,.06*k),(-A+.5*k,.52*k,.66*k,0)], .05*k); limb(M, 'armour2', [(z(.28,A),.30*k,.70*k,.72*k),(z(.38,A),.34*k,.74*k,.80*k),(z(.66,A),.32*k,.66*k,.76*k),(z(.74,A),.26*k,.6*k,.66*k)], .03*k)
    for y in (-1, 1): ram(M, (-.35*k,y*.92*k,-.5*k), (-.40*k,y*.80*k,-A+.9*k), .17*k)
    M.lathe('strut', (0,-1.0*k,-A), [(.02,0),(.78*k,0),(.90*k,.12*k),(.90*k,1.88*k),(.78*k,2.0*k),(.02,2.0*k)], 18, rot=(-90,0,0)); [M.lathe('gold', (0,y*1.0*k,-A), [(.02,.02*k),(.50*k,.02*k),(.50*k,.10*k),(.30*k,.16*k),(.02,.16*k)], 14, rot=(-90*y,0,0)) for y in (-1, 1)]
    M.part('shin', (0,0,0)); limb(M, 'armour', [(.55*k,.30*k,.50*k,.10*k),(-.3*k,.72*k,.62*k,.12*k),(z(.16,B),.86*k,.84*k,.10*k),(z(.55,B),.58*k,.62*k,.02*k),(-B+1.0*k,.40*k,.46*k,0),(-B+.3*k,.34*k,.42*k,0)], .04*k)
    limb(M, 'armour2', [(z(.10,B),.22*k,.52*k,.88*k),(z(.18,B),.28*k,.60*k,.92*k),(z(.40,B),.24*k,.46*k,.72*k),(z(.47,B),.16*k,.36*k,.60*k)], .03*k); [M.tube('copper', [(-.62*k,y*.30*k,z(.07,B)),(-.92*k,y*.34*k,z(.17,B)),(-.62*k,y*.30*k,z(.55,B)),(-.42*k,y*.24*k,-B+.8*k)], .085*k, 6) for y in (-1, 1)]
    for t in (.52, .72): limb(M, 'gold', [(z(t,B)+.10*k,.66*k-.24*k*(t > .6),.70*k-.24*k*(t > .6),.02*k),(z(t,B)-.10*k,.66*k-.25*k*(t > .6),.70*k-.25*k*(t > .6),.02*k)])
    if rungs: ladder(M, (.78,0,z(.52,B)), (.56,0,-B+1.4), .42, side=(0,1,0)); lamp(M, (.75*k,-.72*k,z(.17,B)), .16, rot=(180,0,0)); M.ball('glow', (.62*k,.60*k,z(.30,B)), .09, seg=8)
    M.part('claw', (0,0,0)); M.lathe('strut', (0,-1.35*k,0), [(.02,0),(.50*k,0),(.60*k,.10*k),(.60*k,2.6*k),(.50*k,2.7*k),(.02,2.7*k)], 16, rot=(-90,0,0)); [M.lathe('gold', (0,y*1.35*k,0), [(.02,.01),(.34*k,.01),(.34*k,.10*k),(.02,.12*k)], 12, rot=(-90*y,0,0)) for y in (-1, 1)]
    def hook(m, y, pts, w):   # flat steel, cut to a curve, thick at the root
        n = len(pts); I, O = [], []
        for i, (x, h) in enumerate(pts): a, b = pts[max(i-1, 0)], pts[min(i+1, n-1)]; d = Vector((b[0]-a[0], 0, b[1]-a[1])).normalized(); q = Vector((-d.z, 0, d.x))*(.52-.42*i/(n-1))*k; p = Vector((x*k, y*k, h*k)); I.append(p+q); O.append(p-q)
        foil(M, m, [(a, b, w*k*(1-.55*i/(n-1)), Vector((0,1,0))) for i, (a, b) in enumerate(zip(I, O))])
    for y in (-1, 1): hook('armour', y*1.0, [(0,0),(.05,-.9),(-.15,-1.9),(-.75,-2.65),(-1.6,-2.95),(-2.5,-2.70)], .62); hook('gold', y*1.0, [(-1.55,-2.93),(-2.1,-2.88),(-2.75,-2.55)], .40)
    M.part('thumb', (0,0,0)); hook('armour2', 0, [(0,0),(-.7,.25),(-1.45,.05),(-2.0,-.45),(-2.25,-1.05)], .85); M.ball('strut', (0,0,0), .62*k, (1,.8,1), 14); hook('gold', 0, [(-1.95,-.38),(-2.2,-.8),(-2.32,-1.35)], .55)
def crane_hook(M, k):
    """Sheave block that closes on a hoist lug, and one metre of its rope."""
    M.part('hook', (0,0,0))
    for s in (-1, 1): M.poly('gold', [(-.62*k,-.45*k),(.62*k,-.45*k),(.85*k,.5*k),(.62*k,1.5*k),(-.62*k,1.5*k),(-.85*k,.5*k)], .14*k, (s*.38*k-.07*k,0,0), (90,0,90), .03*k); M.lathe('strut', (s*.45*k,0,0), [(.02,0),(.30*k,0),(.30*k,.12*k),(.02,.14*k)], 12, rot=(0,s*90,0))
    M.lathe('steel', (-.26*k,0,1.0*k), [(.02,0),(.62*k,0),(.62*k,.10*k),(.50*k,.16*k),(.50*k,.36*k),(.62*k,.42*k),(.62*k,.52*k),(.02,.52*k)], 18, rot=(0,90,0)); M.part('rope', (0,0,0)); [M.tube('strut', [(0,y*.5*k,0),(0,y*.5*k,-1)], .055*k**.5, 6) for y in (-1, 1)]
def crane_back(M, B, rng, size, thick, gap, skip=lambda i, j: False):
    B.core(M, 'pit', thick*.6)
    for i in range(B.n):
        for j in range(10):
            if not skip(i, j): split(M, 'armour' if j in (0,1,2,3,4) else 'armour2', 'hull2', B.cell(i, j), rng, size, thick, gap)
def crane_eye(M, B, cells, pane_, k, lit, rng):
    """Bug eyed glasshouse: flat facets cut into panes, a few of them lit from inside."""
    for i, js in cells:
        for j in js:
            Q = B.cell(i, j); w, h = Q.size(); a, b = max(1, round(w/pane_)), max(1, round(h/pane_))
            for p in range(a):
                for q in range(b): pane(M, 'glow' if rng.random() < lit else 'glass', Q, (p/a,(p+1)/a,q/b,(q+1)/b), .10*k**.4, 0, .05*k**.5, .02*k**.5)
            c = Q.c; [M.tube('armour', [c[u], c[v]], .11*k**.7, 5) for u, v in ((0,1),(1,2),(2,3),(3,0))]
@model
def airlifter(M):
    # carries the giants, 55 m from feelers to tail. An armoured spine with a wasp's tail and a glass head, four lift housings of two fans each, four arms
    M.flies = True; M.fine = 7.; lean(M, .6, .1); rng = random.Random(12); up = Vector((0,0,1)); 
    B = Facet([(-15.5,(1.0,-1.5),(2.0,-.9),(2.5,.6),(1.9,1.9),(.7,2.5)),(-12,(1.8,-2.5),(3.3,-1.6),(3.9,.5),(2.9,2.6),(1.1,3.5)),(-4,(1.9,-2.8),(3.5,-1.9),(4.2,.5),(3.2,2.9),(1.2,3.9)),(5,(1.9,-2.8),(3.5,-1.9),(4.2,.5),(3.2,2.9),(1.2,3.9)),(13.5,(1.7,-2.6),(3.2,-1.7),(3.9,.3),(2.9,2.4),(1.0,3.2)),(16.6,(1.2,-2.1),(2.3,-1.4),(2.8,.0),(2.1,1.6),(.7,2.2)),
        (17.6,(1.5,-2.9),(2.9,-2.0),(3.6,-.2),(2.8,1.6),(.9,2.3)),(21.0,(1.4,-3.1),(2.7,-2.2),(3.4,-.6),(2.5,1.0),(.7,1.6)),(24.2,(.9,-2.8),(1.8,-2.2),(2.3,-1.2),(1.6,-.1),(.45,.3)),(25.8,(.4,-2.4),(.8,-2.1),(1.0,-1.6),(.7,-1.1),(.2,-.9))])
    crane_back(M, B, rng, 3.7, .12, .06, lambda i, j: i in (6, 7) and j in (0,1,3,4,5,9)); crane_eye(M, B, [(6,(0,1,3,4,5,9)),(7,(0,1,3,4,5,9))], 1.15, 1, .13, rng)
    for i in (1, 2, 3, 4, 6): ring = [p+(p-Vector((0,p.y,.4))).normalized()*.10 for p in B.k[i]]; [M.tube('gold' if i in (1, 4) else 'strut', [ring[j], ring[(j+1) % 10]], .17, 6) for j in range(10)]
    # tail: armoured segments that climb a little, a fork of fins, a lamp
    n = 6; ys = [-15.2-14.5*(q/n)**.93 for q in range(n+1)]; rad = lambda y: 1.95-1.45*((-15.2-y)/14.5)**.85; zc = lambda y: .55+.0095*(y+15.2)**2
    def sec(y, r): z = zc(y); return (y, (r*.36,z-r*.92), (r*.80,z-r*.60), (r*1.04,z+r*.05), (r*.72,z+r*.66), (r*.26,z+r*1.0))
    M.tube('pit', [(0,y,zc(y)) for y in ys], 1.4, 10, .35)
    for a, b in zip(ys, ys[1:]):
        r0, r1 = rad(a), rad(b); T = Facet([sec(b+.2, r1*1.12), sec(a-.18, r0*.96)]); T.core(M, 'pit', .06); [pane(M, 'armour' if q < 5 else 'armour2', T.cell(0, q), (0,1,0,1), .05, 0, .08, .03) for q in range(10)]; foil(M, 'strut', [((0,a-.5,zc(a)+r0*.9),(0,b+.5,zc(b)+r1),.22,(1,0,0)),((0,a-1.4,zc(a)+r0+.40),(0,b+.55,zc(b)+r1+.25),.05,(1,0,0))]); ring = T.k[0]; [M.tube('gold', [ring[j], ring[(j+1) % 10]], .07, 5) for j in range(10)]
    e = zc(-29.7)
    for s in (-1, 1): foil(M, 'armour', [((s*.2,-26.0,e-.2),(s*.2,-29.6,e+.1),.34,up),((s*4.6,-29.2,e+2.0),(s*4.6,-31.2,e+2.1),.14,up),((s*5.7,-31.4,e+2.5),(s*5.7,-32.1,e+2.5),.04,up)]); foil(M, 'armour2', [((s*.15,-27.0,e-.3),(s*.15,-29.4,e-.1),.24,up),((s*2.2,-29.4,e-1.9),(s*2.2,-30.6,e-1.9),.05,up)])
    M.lathe('armour2', (0,-29.4,e), [(.52,0),(.50,.6),(.22,1.7),(.04,2.9)], 8, rot=(90,0,0)); M.ball('glow', (0,-29.9,e+.5), .13, (1,1.6,.6), 8)
    # back: walkway with rails, cooler, twin exhausts, mast. A person's size can be read from every rail
    M.box('strut', (0,1.2,3.86), (2.0,17.0,.22), bevel=.04, plain=True); [rail(M, [(s*.95,-7.2,4.08),(s*.95,9.6,4.08)], 1.05, step=3.4) for s in (-1, 1)]; [M.box('strut', (0,-6.6+i*1.55,4.08), (1.7,1.35,.03), bevel=0) for i in range(11)]
    for s in (-1, 1):
        for q in range(2): M.lathe('strut', (s*(1.35+.1*q),-8.2-2.1*q,2.9), [(.52,0),(.52,1.0),(.40,1.15),(.38,2.0),(.50,2.05),(.50,2.6),(.38,2.6),(.34,1.8)], 14, rot=(38,0,s*-8)); M.lathe('gold', Vector((s*(1.35+.1*q),-8.2-2.1*q,2.9))+Euler_z(s)*2.2, [(.50,0),(.56,.03),(.56,.16),(.50,.19)], 14, rot=(38,0,s*-8))
        for q in range(9): M.box('steel', (s*3.35,-1.9+q*.62,2.0), (1.15,.12,.9), rot=(0,s*-52,0), bevel=0)
        ladder(M, (s*4.42,3.4,-1.0), (s*3.0,3.4,3.7), .5, side=(0,1,0)); [M.tube('copper', [(s*(3.4+.0),-11.5,z),(s*(4.05),-9.5,z),(s*4.38,-4,z),(s*4.38,4.6,z),(s*4.1,12,z-.1)], .14, 7) for z in (-.35,-.72)]
        # neck gallery beside the head, feelers, landing lamps, chin winches
        [M.tube('strut', [(s*.75,24.9,-2.3),(s*.95,27.0,-2.9),(s*.7,30.2,-2.7)], .16, 7, .035)]; lamp(M, (s*1.25,24.9,-2.05), .30); lamp(M, (s*2.75,17.9,-2.35), .26); lamp(M, (s*3.0,13.0,3.0), .22)
        M.box('strut', (s*3.35,15.1,-1.95), (1.5,2.6,.16), bevel=.03, plain=True); rail(M, [(s*4.05,13.9,-1.79),(s*4.05,16.3,-1.79)], 1.05, step=1.2)
        # pylons: broad armoured roots that taper into the collar of the housing
        for y in (-12., 12.):
            foil(M, 'armour', [((s*3.2,y+3.4,.7),(s*3.2,y-3.4,.7),2.5,up),((s*7.4,y+2.3,.75),(s*7.4,y-2.3,.75),1.75,up),((s*12.3,y+1.25,.35),(s*12.3,y-1.25,.35),1.5,up)], .06)
            for sg in (-1, 1):   # plates on both slopes, top and bottom
                for y0, y1, z0, z1 in ((3.4,.8,0.,1.), (.8,-3.4,1.,0.)):
                    c = [Vector((s*x, y+yy*f, z+sg*(h*t+.02))) for x, f, z, h in ((3.9,.96,.7,1.2),(12.0,.40,.38,.74)) for yy, t in ((y0,z0),(y1,z1))]; Q = Quad(c[0], c[2], c[3], c[1]) if s*sg < 0 else Quad(c[2], c[0], c[1], c[3]); split(M, 'armour' if sg > 0 else 'armour2', 'hull2', Q, rng, 3.6, .09, .05)
            M.lathe('gold', (s*11.9,y,.35), [(.95,0),(1.08,.04),(1.08,.34),(.95,.38)], 18, rot=(0,s*90,0))
            for q in (-1, 1): ram(M, (s*3.9,y+q*2.4,-1.0), (s*11.2,y+q*1.0,-.45), .20)
            M.tube('strut', [(s*4.6,y,2.6),(s*11.5,y,1.75)], .04, 5); M.ball('glow', (s*8.2,y+1.6,1.05), .10, seg=8)
        for y in (-14.5, 15.0): M.lathe('armour2', (s*2.6,y,-1.1), [(1.5,0),(1.5,.9),(1.15,1.3),(.9,1.3)], 16, rot=(0,s*90,0)); M.lathe('gold', (s*3.45,y,-1.1), [(1.42,0),(1.56,.05),(1.56,.25),(1.42,.3)], 16, rot=(0,s*90,0))
        for y in (-13.6, -1.4): M.box('armour2', (s*3.1,y,-3.6), (1.7,2.3,1.9), taper=(1.1,1.1), bevel=.08, plain=True); M.lathe('steel', (s*3.1,y-1.0,-3.55), [(.02,0),(.95,0),(.95,.14),(.62,.2),(.62,1.8),(.95,1.86),(.95,2.0),(.02,2.0)], 18, rot=(-90,0,0)); M.lathe('gold', (s*3.1,y-1.02,-3.55), [(.02,-.12),(.42,-.12),(.42,0),(.02,0)], 14, rot=(-90,0,0))
    # belly: gangway hung between the winches with lamps under it
    M.box('strut', (0,.5,-4.05), (1.7,24.0,.16), bevel=.03, plain=True); [rail(M, [(s*.82,-11.2,-3.89),(s*.82,12.2,-3.89)], 1.0, step=3.4) for s in (-1, 1)]; [M.ball('glow', (0,-10.5+q*3.7,-4.10), .15, (1,1,.5), 8) for q in range(7)]
    M.tube('strut', [(0,-6.4,4.0),(0,-7.0,9.6)], .11, 7, .03); M.ball('glow', (0,-7.0,9.7), .13, seg=8); [M.tube('steel', [(-w,-6.7,z),(w,-6.7,z)], .03, 4) for w, z in ((.8,6.8),(.5,7.9))]
    M.lathe('hull2', (0,11.6,3.2), [(.55,0),(.55,.5),(.25,.6),(.25,1.0)], 14); M.ball('strut', (0,11.6,4.45), .55, seg=14); M.ball('glass', (0,11.9,4.5), .38, seg=12)
    M.lathe('strut', (0,25.7,-1.6), [(.85,0),(.62,.35),(.36,.8),(.05,1.0)], 14, rot=(-96,0,0)); M.lathe('gold', (0,25.75,-1.6), [(.80,.0),(.88,.05),(.86,.16),(.74,.2)], 14, rot=(-96,0,0)); crane_pod(M, 1., 11.3, 4.5, 3.05, (-3.45,3.45), 28); crane_arm(M, 1., 7.5, 15.5, True); crane_hook(M, 1.)

@model
def liftwing(M):
    # the small sister: one lift housing on each side, four arms that take a harvester by the edge of its shell
    M.flies = True; M.fine = 2.5; lean(M, .5, 1.); rng = random.Random(21); up = Vector((0,0,1)); k = .34
    B = Facet([(-4.4,(.26,-.42),(.52,-.26),(.66,.12),(.50,.48),(.18,.64)),(-3.2,(.48,-.68),(.86,-.44),(1.02,.10),(.78,.66),(.28,.90)),(1.6,(.50,-.72),(.90,-.46),(1.08,.10),(.82,.72),(.30,.98)),(3.6,(.42,-.66),(.76,-.42),(.92,.04),(.70,.58),(.24,.80)),
        (4.0,(.46,-.86),(.86,-.60),(1.08,-.04),(.84,.54),(.24,.76)),(5.1,(.42,-.90),(.80,-.64),(1.02,-.16),(.76,.34),(.18,.52)),(6.1,(.26,-.80),(.52,-.62),(.68,-.32),(.48,.02),(.12,.14)),(6.6,(.12,-.66),(.22,-.58),(.30,-.44),(.20,-.28),(.06,-.22))])
    crane_back(M, B, rng, 2.3, .04, .022, lambda i, j: i in (4, 5) and j in (0,1,3,4,5,9)); crane_eye(M, B, [(4,(0,1,3,4,5,9)),(5,(0,1,3,4,5,9))], .62, .3, .10, rng)
    for i in (1, 2, 3): ring = [p+(p-Vector((0,p.y,.1))).normalized()*.03 for p in B.k[i]]; [M.tube('gold' if i != 2 else 'strut', [ring[j], ring[(j+1) % 10]], .045, 5) for j in range(10)]
    n = 5; ys = [-4.3-3.9*(q/n)**.93 for q in range(n+1)]; rad = lambda y: .50-.36*((-4.3-y)/3.9)**.85; zc = lambda y: .12+.03*(y+4.3)**2
    def sec(y, r): z = zc(y); return (y, (r*.36,z-r*.92), (r*.80,z-r*.60), (r*1.04,z+r*.05), (r*.72,z+r*.66), (r*.26,z+r*1.0))
    M.tube('pit', [(0,y,zc(y)) for y in ys], .36, 8, .10)
    for a, b in zip(ys, ys[1:]): T = Facet([sec(b+.05, rad(b)*1.12), sec(a-.05, rad(a)*.96)]); T.core(M, 'pit', .015); [pane(M, 'armour' if q < 5 else 'armour2', T.cell(0, q), gap=.018, thick=.025, cham=.01) for q in range(10)]
    e = zc(-8.2)
    for s in (-1, 1):
        foil(M, 'armour', [((s*.06,-7.2,e-.05),(s*.06,-8.15,e),.10,up),((s*1.35,-8.1,e+.60),(s*1.35,-8.65,e+.62),.04,up),((s*1.65,-8.7,e+.74),(s*1.65,-8.9,e+.74),.012,up)])
        M.tube('strut', [(s*.20,6.4,-.62),(s*.26,7.0,-.78),(s*.18,7.9,-.72)], .04, 6, .012); lamp(M, (s*.36,6.35,-.58), .09); lamp(M, (s*.80,4.05,-.70), .08)
        foil(M, 'armour', [((s*.85,1.55,.16),(s*.85,-1.35,.16),.72,up),((s*2.0,1.0,.17),(s*2.0,-.8,.17),.52,up),((s*3.15,.52,.10),(s*3.15,-.32,.10),.44,up)], .02); M.lathe('gold', (s*3.02,.1,.10), [(.32,0),(.37,.02),(.37,.13),(.32,.15)], 14, rot=(0,s*90,0)); [ram(M, (s*.95,.1+q*.95,-.30), (s*2.9,.1+q*.36,-.12), .06) for q in (-1, 1)]
        for y in (-3.0, 2.5): M.lathe('armour2', (s*.62,y,-.30), [(.46,0),(.46,.26),(.36,.38),(.28,.38)], 14, rot=(0,s*90,0)); M.lathe('gold', (s*.86,y,-.30), [(.43,0),(.48,.02),(.48,.09),(.43,.11)], 14, rot=(0,s*90,0))
        for q in range(2): M.lathe('strut', (s*.42,-2.1-.65*q,.72), [(.17,0),(.17,.35),(.13,.40),(.12,.75),(.16,.78),(.16,.95),(.12,.95),(.11,.7)], 10, rot=(38,0,s*-8))
        M.tube('copper', [(s*.90,-3.0,-.16),(s*1.09,-1.6,-.16),(s*1.11,1.4,-.16),(s*.98,3.3,-.18)], .045, 6); rail(M, [(s*.27,-1.2,.98),(s*.27,2.9,.94)], .8, step=1.4)
    ladder(M, (1.14,2.05,-.30), (.62,2.05,.95), .40, side=(0,1,0)); M.tube('strut', [(0,-1.5,.95),(0,-1.65,2.5)], .025, 6, .01); M.ball('glow', (0,-1.65,2.52), .05, seg=8)
    [M.box('strut', (0,-2.3+q*1.5,-.86), (.7,.22,.20), bevel=.02) for q in range(4)]; [M.ball('glow', (0,-1.6+q*1.6,-.80), .07, (1,1,.5), 8) for q in range(3)]
    M.lathe('strut', (0,6.55,-.46), [(.25,0),(.18,.10),(.03,.26)], 14, rot=(-96,0,0)); crane_pod(M, k, 4.1, 1.55, 1.05, (-1.25,1.25), 15); crane_arm(M, k*.9, 2.6, 4.9, False)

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
    rr = random.Random(12)
    for i in range(26):
        a = rr.random()*tau; r = 1.0*rr.random()**.7; k = rr.uniform(.12,.42)*(1.2-r*.6); M.box(['concrete','concrete2','rock','rust'][rr.choice((0,0,1,1,2,3))], (r*cos(a),r*sin(a),-.06+.22*(1-r)*rr.random()), (k*1.3,k,k*.8), taper=(rr.uniform(.5,.9),rr.uniform(.5,.9)), rot=(rr.uniform(-35,35),rr.uniform(-35,35),rr.random()*180), bevel=.02)
    for i in range(5): a = rr.random()*tau; M.tube('rust', [(.3*cos(a),.3*sin(a),0),(.8*cos(a),.8*sin(a),.3+.4*rr.random()),(1.0*cos(a+.2),1.0*sin(a+.2),.25+.5*rr.random())], .018, 5)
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
