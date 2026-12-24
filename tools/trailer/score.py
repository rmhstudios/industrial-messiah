"""Plays the trailer's music from nothing but numbers: python tools/trailer/score.py OUT.wav. Needs numpy, scipy, soundfile."""
import sys
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve
from plan import *
SR = 48000; N = int(TOTAL*SR); R = np.random.default_rng(7); dry = np.zeros((N, 2)); wet = np.zeros((N, 2))
D1, F1, A1, Bb1, G1, C2 = 36.71, 43.65, 55.0, 58.27, 49.0, 65.41
def T(d): return np.arange(int(d*SR))/SR
def lp(x, f, o=2): return sosfilt(butter(o, min(f, 20000), 'low', fs=SR, output='sos'), x, axis=0)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x, axis=0)
def bp(x, a, b): return sosfilt(butter(2, [a, b], 'band', fs=SR, output='sos'), x, axis=0)
def saw(f, d, ph=0.0): p = np.cumsum(np.broadcast_to(f, (int(d*SR),)))/SR+ph; return 2*(p % 1)-1
def put(x, t, g=1.0, send=.3, pan=0.0):
    if x.ndim == 1: x = np.stack([x*min(1, 1-pan), x*min(1, 1+pan)], 1)
    a = int(t*SR); x = x[:max(0, N-a)]*g; dry[a:a+len(x)] += x; wet[a:a+len(x)] += x*send
def env(t, a, r, d): return np.clip(t/a, 0, 1)*np.clip((d-t)/r, 0, 1)
def braam(t0, f=D1, d=4.0, g=.5):   # brass, too many of them, too low
    t = T(d); out = np.zeros((len(t), 2)); bend = 1-.018*np.clip((t-d*.35)/d, 0, 1)
    for k, a in [(1, 1.0), (2, .85), (3, .34), (4, .30), (6, .12)]:
        for i in range(5): c = 1+(i-2)*.0032*R.uniform(.7, 1.3); out[:, i % 2] += a*saw(f*k*c*bend, d, R.uniform()); out[:, 1-i % 2] += .35*a*saw(f*k*c*1.001*bend, d, R.uniform())
    dark, mid, bright = lp(out, 170), lp(out, 620), lp(out, 2600); q = np.exp(-t/(d*.22))[:, None]; m = np.exp(-t/(d*.5))[:, None]
    x = dark*.9+mid*m*.8+bright*q*.55; x = np.tanh(x*.55)*env(t, .035, d*.55, d)[:, None]; put(x, t0, g, .45); boom(t0, g*1.1)
def boom(t0, g=.7, d=2.6, lo=31):
    t = T(d); f = lo+70*np.exp(-t*16); x = np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*1.9); x += lp(R.standard_normal(len(t)), 900)*np.exp(-t*26)*1.6; x += lp(R.standard_normal(len(t)), 160)*np.exp(-t*3)*1.2; put(np.tanh(x*1.4)*.8, t0, g, .35)
def drum(t0, g=.5, f=62, pan=0.0):
    t = T(.9); x = np.sin(2*np.pi*np.cumsum(f*(1+.9*np.exp(-t*30)))/SR)*np.exp(-t*6.5)+bp(R.standard_normal(len(t)), 180, 1400)*np.exp(-t*38)*.9; put(np.tanh(x*1.5), t0, g, .4, pan)
def tick(t0, g=.1, pan=0.0): t = T(.09); put(bp(R.standard_normal(len(t)), 2500, 9000)*np.exp(-t*70), t0, g, .25, pan)
def metal(t0, g=.2, d=3.0): t = T(d); put(sum(np.sin(2*np.pi*f*t+R.uniform(0, 6))*np.exp(-t*(1+k*.6)) for k, f in enumerate([311, 517, 743, 1130, 1621, 2210]))*.2, t0, g, .7)
def riser(t0, d, g=.3):
    t = T(d); q = t/d; n = R.standard_normal((len(t), 2)); x = sum(bp(n, 300*2**k, 600*2**k)*np.clip(1-abs(q*5-k), 0, 1)[:, None] for k in range(5)); s = saw(D1*4*2**(q*2), d)*.25+saw(D1*4.03*2**(q*2), d)*.25; put((x+lp(s, 3500)[:, None])*(q**2.4)[:, None]*np.clip((d-t)/.02, 0, 1)[:, None], t0, g, .4)
def suck(t0, d=1.4, g=.35): t = T(d); put(lp(R.standard_normal((len(t), 2)), 2600)*((t/d)**5)[:, None], t0, g, .5)
def drone(t0, d, fs, g=.12, a=2.0, r=2.0, cut=300):
    t = T(d); x = np.zeros((len(t), 2))
    for f in fs:
        for i in range(4): x[:, i % 2] += saw(f*(1+(i-1.5)*.0025), d, R.uniform())*(1+.35*np.sin(2*np.pi*(.07+.03*i)*t+i))
    x = lp(x, cut, 4); put(x*env(t, a, r, d)[:, None], t0, g, .5)
def pulse(t0, d, f, g=.16, step=.25, accents=(1, .45, .6, .45), grow=.0):   # low strings, short bows
    n = int(d/step)
    for i in range(n):
        t = T(step*1.5); fr = f[i % len(f)]; x = sum(saw(fr*c, step*1.5, R.uniform()) for c in (1, 1.004, .996, 2.002)); x = lp(x, 900+500*(i % 4 == 0)+1600*grow*i/n)*np.exp(-t*11)*np.clip(t/.006, 0, 1); put(x, t0+i*step, g*accents[i % 4]*(1+grow*i/n), .25, .25*(-1)**i)
def choir(t0, d, fs, g=.1, a=.8, r=1.5):   # voices on ah: a buzz through the shape of a mouth
    t = T(d); x = np.zeros((len(t), 2))
    for f in fs:
        for i in range(6): v = 1+.0045*np.sin(2*np.pi*(4.6+.25*i)*t+i*1.7)*np.clip(t/1.0, 0, 1)+(i-2.5)*.0022; x[:, i % 2] += saw(f*v, d, R.uniform())
    y = bp(x, 560, 860)*1.0+bp(x, 980, 1320)*.7+bp(x, 2500, 3100)*.22+lp(x, 340)*.35; put(y*env(t, a, r, d)[:, None], t0, g, .9)
def horn(t0, d, f, g=.12):
    t = T(d); x = sum(saw(f*c, d, R.uniform()) for c in (1, 1.003, .997)); sw = np.clip(t/(.25*d), 0, 1)*np.clip((d-t)/(.3*d), 0, 1); put((lp(x, 500)*(1-sw)+lp(x, 1500)*sw)*sw, t0, g, .8)
A = AT
# one: emptiness, a heart, something under it
drone(0, 19, [D1, D1*1.5], .11, 4, 1.0, 190); drone(6, 12.4, [D1*2, D1*2*1.0595], .035, 5, .4, 700)
for k in range(9): b = .6+k*1.95; drum(b, .20+.02*k, 44); drum(b+.32, .12+.012*k, 40)
metal(A['dead']+.2, .10, 5); braam(A['ripple']+.45, D1, 5.0, .30); metal(A['steps'], .10, 4); horn(A['steps']+.8, 3.6, D1*4, .045); riser(A['steps']+1.8, 3.65, .20)
# two: work. One blow for every sentence
for n, f, g in [('dug', D1, .52), ('burned', Bb1/2, .52), ('belts', G1, .34), ('built', A1*.5, .56), ('drum', D1, .40)]: braam(A[n], f, 3.6, g)
pulse(A['dug'], 12.5, [D1*2]*8+[Bb1]*8+[G1]*8+[A1]*8, .11, .25, grow=.8)
for i in range(25): drum(A['dug']+i*.5, .20 if i % 4 else .34, 58, .2*(-1)**i); tick(A['dug']+i*.5+.25, .10, .4)
# the stake calls: drum and nothing else, then more of them
for i in range(13): drum(A['drum']+i*.5, .34+.02*i, 50); drum(A['drum']+i*.5+.17, .13, 78)
for i in range(14): drum(A['hunt']+i*.25, .10+.018*i, 74, .4*(-1)**i)
drone(A['drum'], 11.0, [D1, D1*1.0595, D1*2], .10, 3, .1, 420); choir(A['hunt'], 8.0, [D1*4, D1*4*1.0595], .035, 5, .1); braam(A['sky'], D1, 4.4, .42); riser(A['sky'], 4.45, .42); suck(A['sky']+3.1, 1.4, .45)
# it comes up out of silence
braam(A['taken']+.25, D1*.75, 5.4, .74); metal(A['taken']+.25, .28, 5); braam(A['taken']+2.0, D1, 3.4, .42); choir(A['taken']+.4, 5.0, [D1*4, F1*4, A1*4], .05, .3, 1.0)
# three: war at 120 beats a minute
t0, t1 = A['night'], A['falls']+LEN['falls']; pulse(t0, t1-t0, [D1*2,D1*2,F1*2,D1*2, D1*2,D1*2,A1*2,G1*2]*2+[Bb1,Bb1,D1*4,Bb1, Bb1,Bb1,A1*2,Bb1]+[A1,A1,C2,A1, A1,A1,D1*4*1.0595/1.0595,A1], .16, .125, (1, .5, .7, .5), .9)
for i in range(int((t1-t0)*4)):
    b = t0+i*.25; k = i % 8
    if k in (0, 3, 6): drum(b, .46 if k == 0 else .32, 52)
    if k in (4,): drum(b, .40, 88)
    tick(b, .13 if i % 2 else .08, .5*(-1)**i)
    if b > A['run']: drum(b+.125, .16, 96, .5*(-1)**i)
for n, f, g in [('night', D1, .58), ('swords', D1, .36), ('eyes', Bb1/2, .44), ('wings', G1*.5*1.5, .36), ('parry', A1/2, .44), ('run', D1, .60), ('falls', Bb1/2, .60)]: braam(A[n], f, 3.0, g)
for n, c in [('eyes', [Bb1*2, D1*4, F1*4]), ('wings', [G1*2, D1*4, Bb1*4]), ('parry', [A1*2, A1*4, C2*2*1.12]), ('run', [D1*4, F1*4, A1*4, D1*8]), ('falls', [Bb1*2, D1*4, F1*4, D1*8])]: choir(A[n], LEN[n]+.4, c, .058, .15, .5)
riser(A['falls']+1.0, 3.0, .45); suck(A['falls']+2.7, 1.3, .5)
# four: alone. Then the whole orchestra
drone(A['stand'], 7.0, [D1], .10, 1.0, .3, 160)
for k in range(5): b = A['stand']+.3+k*1.25; drum(b, .30, 44); drum(b+.3, .18, 40)
horn(A['stand']+2.0, 4.6, D1*4, .06); riser(A['stand']+4.6, 2.4, .40); suck(A['stand']+5.7, 1.25, .45)
r = A['ride']
for i, (bas, ch) in enumerate([(D1, [D1*2, D1*4, F1*4, A1*4, D1*8]), (Bb1/2, [Bb1*2, D1*4, F1*4, Bb1*4, D1*8]), (F1, [F1*2, A1*2, C2*2, F1*4, A1*4, F1*8]), (C2/2, [C2*2, G1*2, G1*4, C2*4, C2*2*1.26])]): braam(r+i*2, bas, 2.8, .50); choir(r+i*2-.05, 2.5, ch, .085, .12, .5)
for i, (f, d) in enumerate([(D1*8, 1.5), (F1*8, .5), (D1*8, 1.0), (A1*4, 1.0), (C2*4, 1.5), (A1*4, .5), (G1*4, 1.0), (A1*8, 1.0)]): horn(r+sum([1.5, .5, 1, 1, 1.5, .5, 1, 1][:i]), d+.35, f, .085)
pulse(r, 8, [D1*4]*16+[Bb1*2]*16+[F1*4]*16+[C2*2]*16, .11, .125)
for i in range(32): drum(r+i*.25, .44 if i % 8 == 0 else (.28 if i % 2 == 0 else .15), 54 if i % 4 else 48, .3*(-1)**i)
braam(A['title'], D1, 6.0, .85); metal(A['title'], .30, 6); choir(A['title'], 5.0, [D1*2, D1*4, A1*4, D1*8], .075, .03, 3.5)
drone(A['behind']-.3, 4.2, [D1*2, D1*2*1.0595, D1*4*1.0595], .045, 1.5, .05, 900); drum(A['behind']+.2, .3, 44); drum(A['behind']+.52, .2, 40); riser(A['behind']+1.9, 2.1, .45); boom(A['behind']+4.0, 1.0, 1.5, 28)
ir = R.standard_normal((int(3.6*SR), 2))*np.exp(-T(3.6)*1.75)[:, None]; ir = hp(lp(ir, 5200), 130); ir /= np.sqrt((ir**2).sum(0)); w = np.stack([fftconvolve(wet[:, c], ir[:, c])[:N] for c in (0, 1)], 1)
for n in ('sky', 'falls', 'stand'):   # the room goes quiet too
    e = int((A[n]+LEN[n])*SR); w[e:e+int(.45*SR)] *= .25
x = hp(dry+w*.55, 24); x /= np.quantile(np.abs(x), .9995); x = np.tanh(x*1.15)*.86; sf.write(sys.argv[1], x.astype(np.float32), SR); print('SCORE %.1f s' % TOTAL)
