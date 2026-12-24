"""All sound and music for the game, synthesized from nothing (numpy + ffmpeg). No samples, no licences.
Usage: python tools/audio/synth.py [sfx|loops|NAME of a track...]   Output: assets/audio/*.ogg"""
import numpy as np, os, subprocess, sys
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../assets/audio/'; R = np.random.default_rng(7); TAU = 2*np.pi
def T(d): return np.arange(int(d*SR))/SR
def noise(d): return R.standard_normal(int(d*SR))
def filt(x, lo=None, hi=None, o=2):
    if lo and hi: s = butter(o, [lo, min(hi, 21000)], 'band', fs=SR, output='sos')
    elif lo: s = butter(o, lo, 'high', fs=SR, output='sos')
    else: s = butter(o, hi, 'low', fs=SR, output='sos')
    return sosfilt(s, x, axis=0)
def env(d, a=.005, r=None, p=2.):
    t = T(d); r = r or d - a; return np.minimum(t/a, 1)*np.clip(1 - (t - a)/r, 0, 1)**p
def sweep(d, f0, f1, k=3.): t = T(d); f = f1 + (f0 - f1)*np.exp(-t*k/d); return np.sin(TAU*np.cumsum(f)/SR)
def mix(d, *parts):
    o = np.zeros(int(d*SR))
    for at, x in parts: i = int(at*SR); n = min(len(x), len(o) - i); o[i:i + n] += x[:n]
    return o
def wobble(d, f, depth=1.):  # slow random curve, 0..1
    n = max(4, int(d*f) + 3); y = R.random(n); x = np.linspace(0, n - 1, int(d*SR)); i = x.astype(int).clip(0, n - 2); u = x - i; u = u*u*(3 - 2*u); return 1 - depth + depth*(y[i]*(1 - u) + y[i + 1]*u)
def sat(x, g=1.): return np.tanh(x*g)
def ir(d, dark=4000, seed=1): r = np.random.default_rng(seed); t = T(d); x = r.standard_normal((len(t), 2))*np.exp(-t*6.9/d)[:, None]; x = filt(x, 120, dark); return x/np.sqrt((x**2).sum(0))
def verb(x, d=2.5, wet=.3, dark=4000):
    if x.ndim == 1: x = np.stack([x, x], 1)
    h = ir(d, dark); y = np.stack([fftconvolve(x[:, c], h[:, c]) for c in (0, 1)], 1); o = np.zeros_like(y); o[:len(x)] = x*(1 - wet*.5); return o + y*wet
def save(n, x, peak=.8, q=4, loop=False):
    if loop:  # crossfade the tail into the head so the loop has no seam
        f = int(min(len(x)/SR*.2, 4)*SR); w = np.sqrt(np.linspace(0, 1, f)); w = w[:, None] if x.ndim == 2 else w; h = x[:f]*w + x[-f:]*w[::-1]; x = np.concatenate([h, x[f:-f]])
    else: k = min(400, len(x)//4); w = np.linspace(1, 0, k); x[-k:] *= w[:, None] if x.ndim == 2 else w
    x = x/max(np.abs(x).max(), 1e-9)*peak; ch = 1 if x.ndim == 1 else 2
    p = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', str(ch), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), OUT + n + '.ogg'], input=x.astype('<f4').tobytes()); assert p.returncode == 0; print(n, round(len(x)/SR, 1))
def metal(d, f, n=9, dec=5., seed=0):
    r = np.random.default_rng(seed); t = T(d); return sum(np.sin(TAU*f*k*(1 + r.uniform(-.01, .01))*t + r.random()*6)*np.exp(-t*dec*(1 + i*.35))/(1 + i*.5) for i, k in enumerate((1, 1.51, 2.32, 2.76, 3.9, 5.4, 6.7, 8.2, 10.1)[:n]))
def thump(d, f0=110, f1=38, k=6): return sweep(d, f0, f1, k)*env(d, .002, None, 2.4)

def drum(): d = 1.5; save('drum', taiko(d, 44) + .5*filt(noise(d), 200, 1400)*env(d, .001, .05) + .30*filt(noise(d), 700, 3200)*env(d, .01, .35), .9)
def sfx():
    drum()
    for i in range(4):
        d = .26; save(f'step_sand{i+1}', filt(noise(d), 380 + i*70, 3400)*env(d, .03, None, 2.2)*wobble(d, 60, .7) + .35*filt(noise(d), None, 180)*env(d, .01, .12), .5)
        d = .16; save(f'step_rock{i+1}', filt(noise(d), 900, 6000)*env(d, .001, .05, 3)*.5 + thump(d, 190 + i*18, 90)*.6 + filt(noise(d), 300, 1400)*env(d, .002, .12)*.4, .5)
    for i in range(3): d = .32; save(f'swing{i+1}', filt(noise(d), 700 + i*220, 4200)*np.sin(np.pi*np.clip(T(d)/.26, 0, 1))**3, .5)
    d = .55; save('swing_heavy', filt(noise(d), 260, 1900)*np.sin(np.pi*np.clip(T(d)/.5, 0, 1))**4 + .3*sweep(d, 190, 80)*env(d, .15), .6)
    d = .4; save('hit', mix(d, (0, thump(.3, 170, 55)), (0, filt(noise(.2), 500, 3000)*env(.2, .001, .1)), (.02, filt(noise(.3), 200, 900)*env(.3, .01)*.7)), .8)
    d = 1.3; save('parry', metal(d, 1240, 9, 5, 2) + .8*metal(d, 1873, 7, 7, 3) + filt(noise(d), 4000)*env(d, .001, .06)*1.2, .6)
    d = .5; save('clang', metal(d, 620, 7, 11, 4) + thump(d, 160, 70)*.8 + filt(noise(d), 2000)*env(d, .001, .04), .6)
    d = .6; t = T(d); save('shield', np.sin(TAU*92*t + 5*np.sin(TAU*184*t)*np.exp(-t*7))*env(d, .004, None, 2) + filt(noise(d), 2500, 7000)*env(d, .001, .1)*.4, .5)
    d = .22; save('dart', filt(noise(d), 1400, 7000)*env(d, .001, .12, 3) + sweep(d, 900, 170, 6)*env(d, .001, .1)*.8, .5)
    d = 1.2; save('harpoon', mix(d, (0, thump(.6, 140, 34)*1.2), (0, filt(noise(.5), 300, 5000)*env(.5, .001, .35)), (.06, metal(1.1, 340, 6, 5, 6)*.4), (.1, filt(noise(.9), 1200, 3000)*env(.9, .1)*.25)), .8)
    d = 3.2; save('explode', verb(mix(2.2, (0, sat(thump(1.6, 95, 24, 5)*3)), (0, sat(filt(noise(1.8), None, 900)*env(1.8, .002, None, 3)*2.5)), (.02, filt(noise(1.2), 1200, 6000)*env(1.2, .001, .5, 4)*.5), (.25, filt(noise(1.9), 60, 420)*env(1.9, .1)*1.2)), 2.4, .35, 1800)[:int(d*SR)], .9)
    d = .1; save('chip', metal(d, 2100, 4, 40, 7) + filt(noise(d), 2000)*env(d, .001, .03), .35)
    d = .5; save('sift', filt(noise(d), 900, 5200)*np.sin(np.pi*np.clip(T(d)/.5, 0, 1))**1.5*wobble(d, 34, .8), .45)
    d = .5; save('land', thump(d, 90, 40)*.9 + filt(noise(d), 200, 2600)*env(d, .004)*.8, .7)
    d = .7; save('fall', mix(d, (0, filt(noise(.3), 200, 1500)*env(.3, .05)), (.16, thump(.45, 100, 42)*1.2), (.16, filt(noise(.5), 250, 2600)*env(.5, .004)*.7)), .6)
    d = .35; save('hurt', thump(d, 210, 60)*1.2 + filt(noise(d), 150, 1100)*env(d, .002), .7)
    d = .3; save('cloth', filt(noise(d), 500, 2800)*np.sin(np.pi*T(d)/d)**2*wobble(d, 40, .7), .35)
    d = .7; save('draw', filt(noise(d), 2600, 9000)*np.clip(T(d)/.35, 0, 1)**2*env(d, .3) + metal(d, 2300, 5, 7, 8)*np.clip(T(d)/.3, 0, 1)**3*.4, .4)
    d = .9; save('build', mix(d, (0, thump(.4, 120, 48)*1.3), (.01, metal(.6, 210, 6, 9, 9)*.35), (.13, thump(.3, 170, 80)*.6), (.13, filt(noise(.5), 300, 3000)*env(.5, .003)*.6), (.3, filt(noise(.55), 700, 4000)*env(.55, .1)*.35)), .75)
    d = .6; save('unbuild', mix(d, (0, metal(.4, 260, 5, 12, 10)*.4), (.05, filt(noise(.5), 200, 2600)*env(.5, .02)), (.2, thump(.35, 90, 45))), .6)
    d = .5; save('drop', mix(d, *[(i*.05, filt(noise(.12), 800, 4000)*env(.12, .004)*(1 - i*.1)) for i in range(6)]), .45)
    d = .8; save('hatch', mix(d, (0, filt(noise(.35), 1800, 8000)*env(.35, .05)*.6), (.28, thump(.4, 130, 52)*1.2), (.28, metal(.5, 180, 6, 9, 11)*.4)), .65)
    d = 1.1; save('catapult', mix(d, (0, metal(.3, 300, 5, 14, 12)*.5), (.02, thump(.7, 150, 30)*1.4), (.03, filt(noise(1.), 300, 4500)*env(1., .01)*.8)), .9)
    # interface: short, soft, wooden. Never a beep.
    def tick(f, d=.09): t = T(d); return np.sin(TAU*f*t)*np.exp(-t*60) + .4*np.sin(TAU*f*2.76*t)*np.exp(-t*110) + filt(noise(d), 1500, 5000)*np.exp(-t*260)*.12
    save('click', tick(620), .3); save('open', verb(mix(.3, (0, tick(392)), (.05, tick(587))), .7, .25)[:int(.8*SR)], .3); save('close', verb(mix(.3, (0, tick(587)), (.05, tick(392))), .7, .25)[:int(.8*SR)], .28)
    def bell(f, d=2.4, b=1.): t = T(d); return (np.sin(TAU*f*t) + .5*np.sin(TAU*f*2.004*t)*np.exp(-t*2) + .22*np.sin(TAU*f*5.43*t)*np.exp(-t*8)*b)*np.exp(-t*2.6)*np.minimum(t/.004, 1)
    save('note', verb(bell(440, 1.2)*.6, 1.2, .3)[:SR], .25); save('good', verb(mix(1.6, (0, bell(440)), (.11, bell(659))), 1.6, .35)[:SR*2], .32); save('bad', verb(mix(1.4, (0, bell(233)), (.13, bell(207)), (0, thump(.5, 80, 45)*.8)), 1.4, .35)[:SR*2], .42)
    save('research', verb(mix(3, *[(i*.12, bell(f)) for i, f in enumerate((293.7, 440, 554.4, 740))]), 2.6, .45)[:SR*4], .4); save('objective', verb(mix(3, (0, bell(220)*.8), (.02, bell(330)), (.22, bell(440)*.8), (0, thump(1, 70, 40))), 2.8, .45)[:SR*4], .42)
    save('ach', verb(mix(3.2, *[(i*.09, bell(f)*.8) for i, f in enumerate((370, 440, 554.4, 740, 880))]), 2.8, .5)[:SR*4], .42)
    # the horn: wide brass-like stack with slow swell
    d = 4.2; t = T(d); h = sum(np.sin(TAU*f*t*(1 + dt) + k)/(k**.9) for f in (58.3, 87.4) for dt in (-.003, 0, .004) for k in range(1, 14)); h = filt(sat(h*.25*np.clip(t/.5, 0, 1)*np.clip((d - t)/1.6, 0, 1), 1.5), None, 900); save('horn', verb(h, 4, .45, 2200)[:int(6*SR)], .85)
    # worms: sub sweep, throat noise with moving formants, and a grain layer for sand
    d = 5.; t = T(d); g = np.clip(t/.7, 0, 1)*np.clip((d - t)/2.2, 0, 1)**1.4; f = 34 + 16*wobble(d, 1.4); ph = np.cumsum(f)/SR; src = sum(np.sin(TAU*ph*k + k)/k**.7 for k in range(1, 26))*(.6 + .4*np.sin(TAU*np.cumsum(17 + 9*wobble(d, 2))/SR)); th = filt(src, 180, 420) + .8*filt(src, 600, 1000) + .5*src; save('worm_roar', verb(sat(th*g*.4, 1.6) + filt(noise(d), 300, 3400)*g*.45*wobble(d, 9, .7) + np.sin(TAU*np.cumsum(27 + 10*wobble(d, .8))/SR)*g*1.4, 4, .4, 1800)[:int(7*SR)], .95)
    d = 6.; t = T(d); g = np.sin(np.pi*t/d)**1.3; save('wormsign', verb(np.sin(TAU*np.cumsum(24 + 12*wobble(d, 1.2))/SR)*g + filt(noise(d), 40, 260)*g*1.1*wobble(d, 5, .5) + filt(noise(d), 900, 4200)*g*.14*wobble(d, 12, .8), 3, .3, 900)[:int(7*SR)], .85)
    d = 9.; t = T(d); root = 73.4; g = np.clip(t/2.5, 0, 1)*np.clip((d - t)/4, 0, 1); save('prophecy', verb(np.stack([sum(voice(root*r, d, c)*a for r, a in ((1, 1), (1.5, .7), (2, .7), (2.997, .35))) + mix(d, (.0, taiko(2.4)*1.6), (3.0, taiko(2.4)*1.2)) for c in (0, 1)], 1)*g[:, None], 5, .5, 3600)[:int(13*SR)], .8)
def voice(f, d, seed=0, vow=(520, 1000, 2500)):  # choir-like: detuned saws through formants
    t = T(d); r = np.random.default_rng(int(f*10) + seed*77); x = np.zeros(len(t))
    for _ in range(5): fv = f*(1 + r.uniform(-.006, .006))*(1 + .004*np.sin(TAU*r.uniform(4, 5.6)*t + r.random()*6)); p = np.cumsum(fv)/SR + r.random(); x += 2*(p % 1) - 1
    return filt(x, None, 700)*.5 + sum(filt(x, v*.86, v*1.14)*a for v, a in zip(vow, (1, .55, .16)))
def taiko(d=1.8, f=62): t = T(d); return sat(np.sin(TAU*np.cumsum(f + 70*np.exp(-t*26))/SR)*np.exp(-t*3.4)*1.8) + filt(R.standard_normal(len(t)), 120, 1300)*np.exp(-t*24)*.6

def loops():
    d = 22.; save('wind', np.stack([filt(noise(d), 90, 620)*wobble(d, .5, .8) + .35*filt(noise(d), 700, 1500)*wobble(d, .8, .95)**2 for _ in (0, 1)], 1), .5, 3, True)
    d = 16.; save('storm', np.stack([sat(filt(noise(d), 70, 1300)*wobble(d, 1.1, .6)*1.4) + .6*filt(noise(d), 1600, 6000)*wobble(d, 2.5, .7) for _ in (0, 1)], 1), .75, 3, True)
    d = 8.; t = T(d); e = sum(np.sin(TAU*36*k*t + k*1.3)/k**.8 for k in range(1, 16))*(.7 + .3*np.sin(TAU*9*t)); save('harvester', sat(filt(e, None, 520)*.5) + filt(noise(d), 60, 480)*(.6 + .4*np.sin(TAU*4.5*t)) + filt(noise(d), 1400, 4800)*.12*(.5 + .5*np.sin(TAU*2.25*t))**4 + .10*np.sin(TAU*288*t)*(.5 + .5*np.sin(TAU*2.25*t)), .7, 3, True)
    d = 6.; t = T(d); fl = np.clip(np.sin(TAU*22*t), 0, 1)**1.5; save('thopter', filt(noise(d), 80, 900)*fl*1.5 + sat(np.sin(TAU*22*t)*1.4)*.5 + sum(np.sin(TAU*110*k*t)/k for k in range(1, 6))*.10 + filt(noise(d), 2000, 6000)*fl*.22, .7, 3, True)
    d = 12.; t = T(d); m = filt(noise(d), 50, 300)*.8 + sum(np.sin(TAU*50*k*t)/k for k in (1, 2, 4))*.14
    for i in range(24): m = m + mix(d, (i*.5, thump(.2, 120 if i % 2 else 90, 50)*.55), (i*.5 + .22, filt(noise(.12), 900, 3500)*env(.12, .01)*.35), (i*.5 + .33, metal(.15, 480, 4, 26, i % 4)*.05))
    save('factory', m, .55, 3, True)
    d = 10.; save('rumble', np.sin(TAU*np.cumsum(25 + 9*wobble(d, 1.))/SR)*.9 + filt(noise(d), 35, 190)*1.6*wobble(d, 3, .5), .85, 3, True)

# ------------------------------------------------------------------ music. D phrygian dominant: D Eb F# G A Bb C
N = lambda s: 73.416*2**(s/12)
def pad(L, notes, d, amp=.22, dark=1100): 
    t = T(d); g = np.sin(np.pi*np.clip(t/d, 0, 1))**.7
    return np.stack([filt(sum(voice(N(n), d, c + 3) for n in notes), None, dark)*g*amp for c in (0, 1)], 1)
def duduk(f0, f1, d):  # reed with breath and slow vibrato, sliding in
    t = T(d); f = f1 + (f0 - f1)*np.exp(-t*14); f = f*(1 + .011*np.sin(TAU*5.1*t)*np.clip((t - .35)/.5, 0, 1)); p = np.cumsum(f)/SR; x = sum(np.sin(TAU*p*k + .3*k)*a for k, a in enumerate((1, .15, .62, .1, .34, .06, .16, .03, .07), 1)); g = np.clip(t/.12, 0, 1)*np.clip((d - t)/.28, 0, 1)*(.85 + .15*np.sin(TAU*5.1*t)); return (filt(x, 200, 2600) + filt(R.standard_normal(len(t)), 900, 3600)*.05)*g
def pluck(f, d=1.6):  # Karplus-Strong string, made with a comb in the frequency domain for speed
    t = T(d); k = np.arange(1, 24); return (np.sin(TAU*f*k[:, None]*t*(1 + .00008*k[:, None]**2))*np.exp(-t*(2.2 + k[:, None]*.55))*(np.sin(k*.9)/k)[:, None]).sum(0)
def add(o, at, x, g=1., pan=0.):
    if x.ndim == 1: x = np.stack([x*(1 - max(pan, 0)), x*(1 + min(pan, 0))], 1)
    i = int(at*SR); n = min(len(x), len(o) - i)
    if n > 0: o[i:i + n] += x[:n]*g
def drums(o, a, b, bpm, pat, g=1., f=62):
    s = 60/bpm/4; i = 0; hits = {'O': (taiko(1.8, f), 1), 'o': (taiko(1., f*1.5), .5), 'x': (filt(noise(.12), 1200, 5000)*env(.12, .001, .08), .35), 'k': (metal(.3, 900, 5, 22, 5)*.5, .3)}
    while a + i*s < b: 
        c = pat[i % len(pat)]
        if c in hits: add(o, a + i*s, hits[c][0], hits[c][1]*g*R.uniform(.82, 1.05), R.uniform(-.25, .25))
        i += 1
def line(o, at, notes, g=.35, pan=0., oct=24):
    p = None
    for n, d in notes:
        if n is not None: add(o, at, duduk(N((p if p is not None else n - 1) + oct), N(n + oct), d*1.04), g, pan); p = n
        else: p = None
        at += d
A = [(7, 2.5), (8, .7), (7, 2.6), (None, .6), (4, 1.2), (5, .6), (4, .6), (1, .7), (0, 3.6), (None, 1.4)]
B = [(12, 1.6), (10, .5), (8, .5), (7, 2.6), (None, .4), (8, .7), (7, .5), (5, .6), (4, 1.8), (1, .8), (0, 4.)]
def tracks():
    def title():
        o = np.zeros((int(76*SR), 2))
        for i, c in enumerate([(0, 7, 12), (0, 8, 12), (1, 8, 13), (0, 7, 12), (0, 7, 16), (-2, 5, 12), (1, 8, 13), (0, 7, 12)]): add(o, i*9, pad(o, c, 12.5), 1)
        line(o, 14, A, .3, -.15); line(o, 32, B, .3, .1); line(o, 50, A, .28, 0); add(o, 50, pad(o, (24, 31), 20, .05, 2600)); drums(o, 27, 68, 54, 'O.......o.....o.', .8); return o, 'title'
    def calm():
        o = np.zeros((int(110*SR), 2))
        for i, c in enumerate([(0, 7), (0, 7, 13), (1, 8), (0, 7), (-2, 5, 10), (0, 7, 16), (1, 8, 13), (0, 7)]): add(o, i*13, pad(o, c, 18, .17, 800))
        for k in range(46): add(o, 4 + k*2.25 + R.uniform(-.1, .1), pluck(N([0, 7, 12, 13, 16, 19][R.integers(6)] + 12)), .16, R.uniform(-.6, .6))
        line(o, 22, A, .2, .3); line(o, 66, B, .2, -.3); return o, 'calm'
    def night():
        o = np.zeros((int(96*SR), 2))
        for i, c in enumerate([(-12, 0, 7), (-12, 1, 8), (-12, 0, 5), (-12, 0, 7), (-14, -2, 5), (-12, 0, 7)]): add(o, i*15, pad(o, c, 21, .2, 520))
        for k in range(16): t = T(6); f = N([24, 31, 25, 28][R.integers(4)] + 12); add(o, 3 + k*5.6, np.sin(TAU*f*t)*np.exp(-t*1.1)*np.minimum(t/.02, 1) + .3*np.sin(TAU*f*2.01*t)*np.exp(-t*2), .07, R.uniform(-.8, .8))
        line(o, 40, A[:5], .13, .4, 12); return o, 'night'
    def work():
        o = np.zeros((int(104*SR), 2)); s = 60/84/2
        for i, c in enumerate([(0, 7), (0, 8), (1, 8), (0, 7), (-2, 5), (0, 7), (1, 8, 13), (0, 7, 12)]): add(o, i*12.4, pad(o, c, 16, .13, 900))
        seq = [0, 12, 7, 12, 1, 12, 7, 13, 0, 12, 7, 16, 5, 13, 8, 7]
        for k in range(int(96/s)): add(o, 2 + k*s, pluck(N(seq[k % 16] + 12), .8), .15*(1 if k % 4 == 0 else .6), .5*np.sin(k*.4))
        drums(o, 12, 98, 84, 'O...x.k.o...x.kk', .5, 52); drums(o, 46, 98, 84, '..x...x...x.x.x.', .4); line(o, 36, B, .17, .25); line(o, 70, A, .17, -.25); return o, 'work'
    def battle():
        o = np.zeros((int(72*SR), 2))
        drums(o, 0, 70, 116, 'O..oO..oO.oOo.oo', 1.0); drums(o, 8, 70, 116, 'x.xxx.xxx.xxxxkx', .7); drums(o, 0, 70, 58, 'O...............', 1.1, 44)
        for k in range(17): t = T(3.4); f = N([0, 0, 1, 0][k % 4] - 12); add(o, k*4.138, filt(sat(sum(np.sin(TAU*f*j*t + j)/j**.7 for j in range(1, 20))*np.clip(1 - t/3.4, 0, 1)**1.5*np.minimum(t/.03, 1), 1.2), None, 1300), .28)
        for i, c in enumerate([(12, 19), (13, 20), (12, 19), (16, 22)]): add(o, 16 + i*12, pad(o, c, 15, .12, 2400))
        line(o, 33, [(12, 1.), (13, .5), (12, .5), (10, .5), (8, .5), (7, 2.), (8, .5), (7, .5), (4, 2.)], .24); return o, 'battle'
    def trailer():  # 90 s, cut to the picture: quiet, build, hit at 60, silence at 80, last hit at 82
        o = np.zeros((int(92*SR), 2)); w = np.stack([filt(noise(30), 90, 600)*wobble(30, .5, .8) for _ in (0, 1)], 1); w *= np.clip(1 - T(30)/30, 0, 1)[:, None]; add(o, 0, w, .5)
        for i, c in enumerate([(0,), (0, 7), (0, 7, 12), (1, 8, 13), (0, 7, 12), (-2, 5, 10), (1, 8, 13)]): add(o, i*8, pad(o, c, 12, .15 + i*.012, 700 + i*170))
        line(o, 5, A[:4], .3); line(o, 21, B[:4], .3, -.2)
        for k in range(8): add(o, k*4 + 2, taiko(3, 46), .55)
        drums(o, 32, 48, 72, 'O.......o...o...', .8); drums(o, 45.33, 60, 96, 'O..oO..oO.oOo.oo', .8); drums(o, 45.33, 60, 96, 'x.x.x.xxx.x.xxxx', .6)
        seq = [0, 12, 7, 12, 1, 12, 7, 13]; s = 60/96/2
        for k in range(int(28/s)): add(o, 32 + k*s, pluck(N(seq[k % 8] + 12), .7), .10 + .10*min(k*s/28, 1), .5*np.sin(k*.4))
        drums(o, 60, 79.5, 120, 'O.oOO.oOO.oOOoOO', 1.05); drums(o, 60, 79.5, 120, 'xxkxxxkxxxkxxkxx', .7); drums(o, 60, 79.5, 60, 'O...............', 1.2, 42)
        for i, c in enumerate([(0, 12, 19, 24), (1, 13, 20, 25), (-2, 10, 17, 22), (0, 12, 19, 28)]): add(o, 60 + i*5, pad(o, c, 7, .2, 3400))
        for k in range(5): t = T(4); f = N([0, 1, -2, 0, 0][k] - 12); add(o, 60 + k*4, filt(sat(sum(np.sin(TAU*f*j*t + j)/j**.6 for j in range(1, 24))*np.clip(1 - t/4, 0, 1)*np.minimum(t/.02, 1), 1.4), None, 1500), .34)
        line(o, 62, [(12, 1.6), (13, .8), (12, 1.), (16, 2.4), (13, .8), (12, 3.2)], .34); d = 3.; add(o, 57, filt(noise(d), 400, 6000)*(T(d)/d)**3, .5); add(o, 77, filt(noise(d), 400, 6000)*(T(d)/d)**3, .6)
        o[int(80*SR):] = 0; add(o, 82, taiko(4, 40), 1.6); add(o, 82, pad(o, (-12, 0, 7, 12), 10, .3, 1500), 1); return o, 'trailer'
    return dict(title=title, calm=calm, night=night, work=work, battle=battle, trailer=trailer)
def track(k):
    o, n = tracks()[k](); o = verb(o, 4.2, .42, 3600)[:len(o)]; o = filt(o, 28); o = sat(o/np.percentile(np.abs(o), 99.9)*.95)
    save('music_' + n, o, .85, 4, n not in ('trailer',))
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for a in sys.argv[1:] or ['sfx', 'loops', *tracks()]: dict(sfx=sfx, loops=loops, drum=drum).get(a, lambda: track(a))()
