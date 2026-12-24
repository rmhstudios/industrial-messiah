"""All game models. Style: monolithic, brutalist, matte, few big shapes with small detail for scale.
Usage: python tools/blender/models.py [name ...]   (needs `pip install bpy`)"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from kit import Model
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); R = random.Random(4)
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
    M.box('concrete2', (0,0,-.8), (7.9,7.9,1.0), taper=(.97,.97), bevel=.08); M.box('dark', (0,0,.18), (5.0,6.2,.08), bevel=.02)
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
    for a in range(3): t = a*tau/3; M.tube('dark', [(.75*cos(t),.75*sin(t),-.3),(.22*cos(t),.22*sin(t),1.6)], .06, 8)
    M.lathe('hull', (0,0,1.4), [(.24,0),(.3,.1),(.3,.9),(.2,1.1),(.01,1.15)], 20); M.box('glow', (0,.3,2.0), (.05,.03,.35), bevel=0); M.cyl('steel', (0,0,2.5), .04, .7)
    M.part('ram', (0,0,.9)); M.cyl('steel', (0,0,.2), .09, 1.4); M.lathe('dark', (0,0,-.05), [(.3,0),(.34,.08),(.3,.28),(.1,.34)], 20)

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

def beltbase(M, m, arrow):
    M.box('dark', (0,0,.12), (1.5,2.0,.16), bevel=.0); [M.box(m, (s*.86,0,-.35), (.24,2.0,.78), taper=(.8,1), bevel=.025) for s in (-1,1)]
    for i in range(4): M.box('steel', (0,-.75+i*.5,.27), (1.45,.07,.02), bevel=0)
    if arrow: [M.box(arrow, (s*.86,0,.42), (.07,.9,.025), bevel=0) for s in (-1,1)]
@model
def belt1(M): beltbase(M, 'concrete2', None)
@model
def belt2(M): beltbase(M, 'hull', 'glow')
@model
def belt3(M): beltbase(M, 'hull2', 'glowblue')
def corner(M, s):
    """Belt fed from the side: s=1 enters from the right (+X), leaves to the front (+Y)."""
    M.box('dark', (0,0,.12), (1.5,1.5,.16), bevel=0); M.box('dark', (s*.87,0,.12), (.26,1.5,.16), bevel=0); M.box('dark', (0,.87,.12), (1.5,.26,.16), bevel=0)
    M.box('concrete2', (-s*.86,-.0,-.35), (.24,2.0,.78), taper=(.8,1), bevel=.025); M.box('concrete2', (0,-.86,-.35), (2.0,.24,.78), taper=(1,.8), bevel=.025); M.box('concrete2', (s*.86,.86,-.35), (.24,.24,.78), taper=(.8,.8), bevel=.025)
    for i in range(4): a = math.radians(12+22*i); M.box('steel', (s*(.86-.86*sin(a)*1.0),.86-.86*cos(a),.27), (.07,1.3,.02), rot=(0,0,s*math.degrees(a)+90*0), bevel=0)
@model
def corner_l(M): corner(M, -1)
@model
def corner_r(M): corner(M, 1)
@model
def splitter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05); M.box('dark', (0,0,.4), (1.3,1.3,.12), bevel=.03); M.lathe('steel', (0,0,.5), [(.5,0),(.45,.12),(.01,.16)], 24); [M.box('glow', (.75*cos(a),.75*sin(a),.41), (.08,.3,.04), rot=(0,0,math.degrees(a)), bevel=0) for a in (0,pi/2,pi,-pi/2)]
@model
def sorter(M): M.box('hull', (0,0,-.35), (1.9,1.9,.75), bevel=.05); [M.box('hull2', (s*.8,0,.3), (.25,1.4,.9), bevel=.04) for s in (-1,1)]; M.box('hull2', (0,0,1.1), (1.9,1.0,.28), bevel=.05); M.box('glowblue', (0,.52,1.18), (.9,.03,.08), bevel=0); M.box('dark', (0,0,.38), (1.2,1.9,.06), bevel=0)
@model
def tunnel(M): M.box('concrete', (0,-.35,-.6), (1.96,1.25,1.75), taper=(.9,.6), bevel=.06); M.box('dark', (0,.28,.05), (1.4,.7,.7), bevel=.03); [M.box('concrete2', (s*.86,.5,-.4), (.24,1.0,.85), bevel=.03) for s in (-1,1)]; M.box('dark', (0,.5,.1), (1.5,1.0,.16), bevel=0)

@model
def harvester(M):
    # 11 m crawler: a slab of a hull on six track pods, a wide intake jaw in front, exhaust stacks behind
    M.box('hull', (0,-.4,1.9), (5.4,8.6,2.1), taper=(.86,.92), bevel=.18); M.box('hull', (0,-1.6,3.9), (4.3,5.2,1.5), taper=(.80,.82), shift=(0,-.2), bevel=.16); M.box('hull2', (0,-2.2,5.3), (2.8,3.2,.7), taper=(.8,.8), bevel=.1)
    M.box('hull2', (0,-.4,1.45), (4.9,8.2,.6), bevel=.08)
    for s in (-1,1):
        for y in (-3.3,-.4,2.5):   # tracks
            M.poly('rubber', [(1.45*cos(t)*1.0, .72*sin(t)) if abs(cos(t))<.8 else (1.45*cos(t), .60*sin(t)) for t in [i/20*tau for i in range(20)]], .95, (s*2.75-.475,y,.72), rot=(90,0,90), bevel=.03)
            M.box('hull', (s*2.8,y,1.0), (1.15,2.5,.95), taper=(.85,.8), bevel=.1)
            for k in (-.8,0,.8): M.cyl('dark', (s*3.24-(.06 if s<0 else 0),y+k,.62), .30, .08, rot=(0,90,0), seg=16, bevel=.01)
        M.box('hull2', (s*2.5,-1.2,3.1), (.35,5.6,.7), taper=(.7,.9), bevel=.05); ribs(M, 'dark', s*2.2, -1.6, 4.1, .12, 9, .8, step=.45, axis='y')
        M.lathe('dark', (s*1.1,-4.0,4.6), [(.34,0),(.30,1.6),(.38,1.8),(.38,1.95),(.24,1.95)], 18, rot=(12,0,0)); M.ball('glow', (s*2.2,3.95,2.9), .13); M.box('glow', (s*1.6,3.72,3.35), (.7,.06,.07), bevel=.01)
        M.tube('dark', [(s*1.9,3.6,2.6),(s*2.1,4.8,2.4),(s*2.0,5.4,1.5)], .16)
    M.box('glass', (0,1.05,4.35), (2.6,.30,.55), rot=(-14,0,0), bevel=.04); M.box('hull', (0,1.0,4.9), (3.0,.8,.25), bevel=.05)
    M.box('hull', (0,4.5,1.0), (5.2,1.5,1.7), taper=(.92,.45), shift=(0,-.35), bevel=.12)
    for i in range(6): M.box('steel', (-2.1+i*.84,4.28,3.62), (.06,.06,.7), bevel=0)
    M.box('steel', (0,4.28,4.3), (4.3,.06,.06), bevel=0); M.cyl('dark', (1.2,-2.6,5.9), .05, 2.6, .02, seg=8); M.ball('glow', (1.2,-2.6,8.5), .08); M.box('house', (0,-4.72,2.6), (2.2,.05,.9), rot=(-4,0,180), bevel=.02)
    M.part('drum', (0,5.4,.75)); M.cyl('dark', (-2.6,5.4,.75), .55, 5.2, rot=(0,90,0), seg=20)
    for r in range(11):
        for k in range(5): t = k/5*tau+r*.33; M.box('steel', (-2.4+r*.48,5.4+.62*cos(t),.75+.62*sin(t)), (.12,.2,.3), taper=(1,.2), rot=(math.degrees(t)-90,0,0), bevel=0)

@model
def thopter(M):
    # dragonfly: armoured glass head, tapered tail, four pairs of blade wings
    M.lathe('hull', (0,-1.2,1.9), [(.02,-5.6),(.12,-5.5),(.20,-4.0),(.34,-2.4),(.62,-1.0),(.92,.3),(1.02,1.4),(.96,2.3),(.80,2.9)], 20, rot=(-90,0,0))
    M.ball('glass', (0,1.7,1.95), 1.02, (.92,1.25,.92), 14); [M.tube('hull2', [(0+x*.2,2.95,1.95+.1*x),(x*.75,2.3,2.0+.55*abs(x)),(x*.70,1.2,2.2+.5*abs(x))], .055, 6) for x in (-1,1)]; M.tube('hull2', [(0,2.98,1.9),(0,2.5,2.62),(0,1.3,2.92),(0,.2,2.9)], .07, 6); M.tube('hull2', [(0,2.98,1.9),(0,2.5,1.2),(0,1.3,1.0)], .09, 6)
    M.box('hull2', (0,.1,2.55), (1.5,2.4,.55), taper=(.7,.8), bevel=.12); M.box('dark', (0,-.2,.95), (1.2,2.6,.45), taper=(1.1,1), bevel=.08)
    for s in (-1,1): M.box('hull', (s*.55,-6.3,1.9), (1.3,.7,.06), taper=(1,1), rot=(0,s*20,-s*24), bevel=.02); M.tube('dark', [(s*.5,1.0,1.1),(s*1.3,1.3,.5),(s*1.45,1.4,.06)], .07, 8); M.box('dark', (s*1.45,1.4,0), (.22,1.1,.08), bevel=.02); M.tube('dark', [(s*.4,-1.4,1.1),(s*1.2,-1.6,.5),(s*1.35,-1.7,.06)], .07, 8); M.box('dark', (s*1.35,-1.7,0), (.22,1.0,.08), bevel=.02); M.lathe('dark', (s*.85,-.9,2.3), [(.2,-.8),(.3,-.4),(.3,.5),(.22,.7)], 16, rot=(-90,0,0)); M.ball('glow', (s*.85,-1.75,2.3), .15)
    for i,(y,sw,l) in enumerate([(.95,16,6.2),(.35,4,6.8),(-.25,-8,6.6),(-.85,-20,5.8)]):
        for s in (-1,1):
            M.part('wing%d%s' % (i,'L' if s<0 else 'R'), (s*.72,y,2.85)); M.ball('dark', (s*.72,y,2.85), .16)
            M.poly('wing', [(0,-.07),(.7,-.13),(l*.55,-.30),(l*.93,-.24),(l,-.02),(l*.9,.10),(l*.4,.12),(0,.07)] if s>0 else [(0,.07),(-l*.4,.12),(-l*.9,.10),(-l,-.02),(-l*.93,-.24),(-l*.55,-.30),(-.7,-.13),(0,-.07)], .035, (s*.72,y,2.85), rot=(0,-s*5,s*sw), bevel=.008)

@model
def carryall(M):
    # flying crane: broad shouldered lifting body with four ducted engines
    M.box('hull', (0,0,0), (4.2,11,1.7), taper=(.8,.9), bevel=.25); M.box('hull', (0,3.8,.5), (3.0,4.6,1.6), taper=(.7,.65), bevel=.22); M.box('glass', (0,5.7,1.0), (1.9,.6,.5), rot=(-24,0,0), bevel=.05); M.box('hull2', (0,-4.2,1.4), (2.6,3.4,1.4), taper=(.4,.7), shift=(0,-.6), bevel=.12)
    for s in (-1,1):
        M.box('hull', (s*4.4,.2,.75), (5.2,6.8,.55), taper=(.95,.75), rot=(0,s*7,0), bevel=.12)
        for y in (2.2,-2.4): M.lathe('hull2', (s*6.4,y,-.3), [(1.45,0),(1.7,.25),(1.72,1.3),(1.5,1.6),(1.3,1.5),(1.25,.1)], 36); M.lathe('dark', (s*6.4,y,.4), [(1.3,0),(1.3,.1),(.3,.35),(.02,.45)], 36); M.lathe('glow', (s*6.4,y,-.28), [(1.28,0),(1.34,.04),(1.28,.08)], 36)
        for y in (2.8,-2.8): M.tube('dark', [(s*1.6,y,.1),(s*2.6,y,-.9),(s*2.7,y,-2.6),(s*2.2,y,-3.2)], .2, 8)

@model
def worm_head(M):
    # faces +Y. The hide narrows to three heavy lips around a deep round throat lined with baleen.
    def ring(z0, r0, r1, n=7): return [(r0 + (r1 - r0)*k/n + .16*(k/n)**.5 - (.22 if k == 0 else 0) - (.05 if k == n else 0), z0 + 1.15*k/n) for k in range(n + 1)]
    prof = [(2.6,-5.4)]; r = [3.02,3.05,3.02,2.95,2.82,2.64]
    for i in range(5): prof += ring(-5.3 + i*1.18, r[i], r[i + 1])
    M.lathe('worm', (0,0,0), prof, 96, rot=(-90,0,0), lobes=24, depth=.010, wild=.20, grain=.9)
    M.lathe('worm', (0,0,0), [(2.35,.2),(2.74,.5),(2.88,.95),(2.86,1.45),(2.66,1.95),(2.36,2.22),(2.06,2.16),(1.90,1.8),(1.86,1.2),(1.9,.4)], 120, rot=(-90,0,0), lobes=3, depth=.085, wild=.12, grain=1.6)
    M.lathe('wormin', (0,0,0), [(1.92,1.5),(1.86,.7),(1.62,-.6),(1.2,-2.0),(.7,-3.4),(.02,-4.6)], 72, rot=(-90,0,0), lobes=18, depth=.03, wild=.1, grain=2)
    for ring_, (rr, y, n, l) in enumerate([(1.94,1.72,110,.95),(1.90,1.25,100,1.10),(1.84,.72,90,1.15),(1.74,.1,76,1.1),(1.6,-.6,60,1.0)]):
        for i in range(n):
            t = (i + .5*(ring_ % 2))/n*tau; k = l*(.72 + .5*R.random()); c, q = cos(t), sin(t); lift = .34 - .10*ring_
            M.tube('tooth', [(rr*c, y, rr*q), ((rr - k*.5)*c, y + lift*.8, (rr - k*.5)*q), ((rr - k)*c, y + lift*.35, (rr - k)*q)], .034, 4, .004)
@model
def worm_seg(M):
    # one body ring, 3.4 m long, front +Y; each ring tucks under the one ahead
    M.lathe('worm', (0,0,0), [(2.70,-1.9),(2.90,-1.72),(2.98,-1.3),(3.02,-.8),(3.05,-.62),(2.90,-.56),(2.96,-.3),(3.02,.2),(3.07,.52),(2.92,.58),(2.97,.85),(3.03,1.3),(3.05,1.6),(2.86,1.68),(2.70,1.75)], 80, rot=(-90,0,0), lobes=26, depth=.016, wild=.17, grain=1.5)

HAND = (.25,.012,.875)
def held(M, name, f):
    M.part(name); f(M); M.cur['off'] = __import__('mathutils').Vector(HAND)
def body(M, armour, hood, accent):
    """Articulated figure, 1.8 m, parts pivot at the joints. armour: house trooper, else desert suit."""
    s1, s2 = ('hull2','dark') if armour else ('cloth2','leather')
    M.lathe(s1, (0,0,.92), [(.155,0),(.165,.1),(.15,.2)], 16); M.part('torso', (0,0,1.05)); M.lathe(s1, (0,0,1.05), [(.15,0),(.165,.12),(.20,.30),(.205,.40),(.15,.50),(.07,.54)], 18, lobes=2, depth=.12)
    for i in range(5): M.lathe(s2, (0,0,1.10+i*.075), [(.172+i*.008,0),(.180+i*.008,.012),(.172+i*.008,.03)], 18, lobes=2, depth=.12)
    if armour: M.box('dark', (0,.13,1.22), (.34,.12,.30), taper=(1.1,.6), bevel=.03); M.box('dark', (0,-.13,1.2), (.34,.12,.34), taper=(1.1,.6), bevel=.03); M.box(accent, (0,.195,1.36), (.10,.02,.12), bevel=.005)
    else: M.tube('dark', [(.08,.19,1.12),(.13,.19,1.3),(.10,.14,1.48),(.04,.13,1.56)], .012, 6); M.tube('dark', [(-.10,.18,1.10),(-.15,.16,1.35),(-.09,.10,1.52)], .012, 6); M.box('leather', (0,-.2,1.18), (.24,.10,.30), bevel=.03)
    M.lathe('leather', (0,0,1.03), [(.172,0),(.18,.01),(.18,.06),(.172,.07)], 18, lobes=2, depth=.12)
    M.part('head', (0,0,1.58), 'torso'); M.lathe('skin', (0,0,1.55), [(.055,0),(.055,.08)], 12); M.ball('skin', (0,.012,1.71), .098, (.88,1.0,1.18), 18); M.ball('skin', (0,.108,1.695), .018, (.8,1.2,1.4), 8)
    if armour: M.ball('dark', (0,0,1.725), .128, (.95,1.05,1.15), 20, cut=-.02); M.box('dark', (0,.10,1.62), (.13,.07,.09), taper=(1.3,1), bevel=.015); M.box('glow', (0,.128,1.735), (.12,.012,.012), bevel=0)
    else:
        # face wrap over nose and mouth, shaded brow, small blue eyes
        [M.ball('glowblue', (s*.033,.099,1.732), .0068, (1.5,.6,.8), seg=6) for s in (-1,1)]; M.lathe('cloth2', (0,.010,1.575), [(.082,0),(.098,.03),(.106,.08),(.104,.115),(.088,.135)], 20, lobes=3, depth=.03, wild=.012, grain=14); M.tube('dark', [(.012,.120,1.700),(.05,.112,1.672),(.092,.06,1.640),(.10,.0,1.60)], .0055, 6); M.ball('skin', (0,.085,1.765), .045, (1.5,.6,.34), 10)
    if hood: M.cloth('cloth', [(1.872,.03,.03,.004),(1.862,.09,.10,.006),(1.80,.132,.148,.004),(1.70,.140,.145,-.018),(1.60,.125,.135,-.015),(1.54,.16,.15,-.01),(1.46,.25,.19,0)], 26, 5, .014, 74)
    M.part('cape', (0,-.02,1.5), 'torso')
    if hood: M.cloth('cloth', [(1.50,.215,.165,-.01),(1.38,.275,.215,-.02),(1.1,.29,.25,-.05),(.75,.33,.30,-.08),(.42,.37,.35,-.11)], 30, 9, .035, 120)
    elif armour: M.cloth('cloth2', [(1.0,.18,.15,0),(.8,.21,.18,0),(.58,.24,.21,-.01)], 24, 7, .02, 60)
    for s, n in ((-1,'L'),(1,'R')):
        M.part('arm'+n, (s*.225,0,1.44), 'torso'); M.ball(s2 if armour else s1, (s*.235,0,1.43), .085 if armour else .068, seg=12); M.tube(s1, [(s*.235,0,1.43),(s*.246,0,1.23),(s*.25,0,1.16)], .055, 10, .045)
        M.part('fore'+n, (s*.25,0,1.16), 'arm'+n); M.tube(s1, [(s*.25,0,1.16),(s*.25,.003,1.09),(s*.25,.01,.92)], .046, 10, .035); M.box(s2, (s*.25,.0,.93), (.085,.095,.17), taper=(1.15,1.1), bevel=.015); M.ball('leather' if not armour else 'dark', (s*.25,.012,.875), .042, (.8,1,1.3), 10)
        M.part('leg'+n, (s*.095,0,.95)); M.tube(s1, [(s*.095,0,.97),(s*.096,.001,.88),(s*.099,.008,.60),(s*.10,.01,.52)], .082, 12, .06)
        M.part('shin'+n, (s*.10,.01,.52), 'leg'+n); M.tube(s1, [(s*.10,.01,.52),(s*.10,.006,.44),(s*.10,-.008,.17),(s*.10,-.01,.10)], .06, 12, .045); M.box(s2, (s*.10,.045,.40), (.09,.05,.16), bevel=.015); M.part('foot'+n, (s*.10,-.01,.10), 'shin'+n); M.ball('leather' if not armour else 'dark', (s*.10,-.01,.10), .056, seg=12); M.box('leather' if not armour else 'dark', (s*.10,.04,0), (.10,.27,.12), taper=(.9,.6), shift=(0,-.05), bevel=.025)
@model
def worker(M): body(M, False, True, 'gold'); held(M, 'w1', blade); held(M, 'w2', sifter)
@model
def trooper(M): body(M, True, False, 'house'); held(M, 'w1', sword); held(M, 'w2', gun)
@model
def champion(M):
    body(M, True, False, 'house'); M.part('crest', (0,0,1.8), 'head'); M.box('house', (0,-.03,1.82), (.03,.26,.14), taper=(1,.5), bevel=.008); M.part('mantle', (0,0,1.5), 'torso'); [M.box('dark', (s*.24,0,1.42), (.22,.26,.10), taper=(.6,.8), rot=(0,s*18,0), bevel=.03) for s in (-1,1)]; M.cloth('house', [(1.50,.2,.15,-.02),(1.3,.27,.2,-.04),(.8,.3,.28,-.10),(.25,.36,.36,-.16)], 28, 8, .035, 170); held(M, 'w1', sword)
@model
def blade(M):
    # grip at the origin, blade along +Y. ivory curve like a worm tooth
    M.tube('leather', [(0,-.09,0),(0,.06,0)], .016, 10); M.box('dark', (0,.075,-.012), (.07,.02,.024), bevel=.005); M.poly('tooth', [(-.017,.08),(-.020,.3),(-.006,.55),(.022,.78),(.014,.5),(.017,.3),(.018,.08)], .007, (0,0,-.0035), bevel=.0025); M.ball('dark', (0,-.10,0), .02, seg=10)
@model
def sword(M): M.tube('dark', [(0,-.11,0),(0,.07,0)], .017, 10); M.box('steel', (0,.085,-.014), (.13,.022,.028), bevel=.006); M.poly('steel', [(-.022,.09),(-.020,.80),(0,.90),(.020,.80),(.022,.09)], .009, (0,0,-.0045), bevel=.003)
@model
def gun(M): M.box('dark', (0,.15,-.04), (.05,.5,.08), bevel=.012); M.cyl('steel', (0,.38,.0), .014, .35, rot=(-90,0,0), seg=10); M.box('leather', (0,-.08,-.10), (.035,.06,.12), rot=(18,0,0), bevel=.01)
@model
def sifter(M): M.tube('leather', [(0,-.5,0),(0,.35,0)], .015, 8); M.lathe('steel', (0,.52,0), [(.19,0),(.21,.02),(.20,.06),(.18,.05)], 24); M.lathe('copper', (0,.52,.01), [(.18,0),(.01,-.03)], 24)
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

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or REG): R.seed(4); M = Model(n); REG[n](M); t = M.export_figure(OUT) if n in ('worker','trooper','champion') else M.export(OUT); print('MODEL %-12s %6d tris %d parts' % (n, t, len(M.parts)))
