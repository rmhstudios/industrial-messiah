"""The sound effects of the game, synthesized from nothing (numpy + ffmpeg). No samples, no licences.
Usage: python tools/audio/synth.py [sfx|loops|drum|fight|wings|feathers|crawler|works|brook|bleat|vesper|fruit|silver|tablets|dye|bone|chariot|jonah|sabbath|snap|beasts|choir|murmur|flood|cord|steps|birds|arms|glory|visions|farm]   Output: assets/audio/*.ogg"""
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
def save(n, x, peak=.8, q=4, loop=False):   # loop None: runs in a circle already
    if loop:  # crossfade the tail into the head so the loop has no seam
        f = int(min(len(x)/SR*.2, 4)*SR); w = np.sqrt(np.linspace(0, 1, f)); w = w[:, None] if x.ndim == 2 else w; h = x[:f]*w + x[-f:]*w[::-1]; x = np.concatenate([h, x[f:-f]])
    elif loop is not None: k = min(400, len(x)//4); w = np.linspace(1, 0, k); x[-k:] *= w[:, None] if x.ndim == 2 else w
    x = x/max(np.abs(x).max(), 1e-9)*peak; ch = 1 if x.ndim == 1 else 2
    p = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', str(ch), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), OUT + n + '.ogg'], input=x.astype('<f4').tobytes()); assert p.returncode == 0; print(n, round(len(x)/SR, 1))
def metal(d, f, n=9, dec=5., seed=0):
    r = np.random.default_rng(seed); t = T(d); return sum(np.sin(TAU*f*k*(1 + r.uniform(-.01, .01))*t + r.random()*6)*np.exp(-t*dec*(1 + i*.35))/(1 + i*.5) for i, k in enumerate((1, 1.51, 2.32, 2.76, 3.9, 5.4, 6.7, 8.2, 10.1)[:n]))
def thump(d, f0=110, f1=38, k=6): return sweep(d, f0, f1, k)*env(d, .002, None, 2.4)

# What the works are made of: wood that knocks, clay and stone that thud, brass that rings in D and A like the music, bellows that breathe
def wood(d, f, dec=34, seed=0): r = np.random.default_rng(seed); t = T(d); return sum(np.sin(TAU*f*k*t*(1 + r.uniform(-.01, .01)))*np.exp(-t*dec*(1 + i*.8))*a for i, (k, a) in enumerate(((1, 1), (2.41, .45), (3.9, .2), (5.8, .1))))  + filt(R.standard_normal(len(t)), f*2, f*9)*np.exp(-t*dec*5)*.25*np.minimum(t/.001, 1)
def brass(d, f, dec=2.6): t = T(d); return (np.sin(TAU*f*t) + .42*np.sin(TAU*f*2.003*t + 1)*np.exp(-t*dec) + .20*np.sin(TAU*f*2.76*t)*np.exp(-t*dec*2) + .10*np.sin(TAU*f*5.4*t)*np.exp(-t*dec*4))*np.exp(-t*dec)*np.minimum(t/.003, 1)
def breathe(d, lo, hi, at=.4): t = T(d)/d; return filt(noise(d), lo, hi)*np.where(t < at, np.sin(np.pi*.5*t/at)**2, np.cos(np.pi*.5*(t - at)/(1 - at))**2)
def drop(f, d=.09): t = T(d); return np.sin(TAU*(f*t + f*2.2*t*t/d*.12))*np.exp(-t/d*4.5)*np.clip(t/.003, 0, 1)
def ring(d, e, make):   # makes d + e seconds and folds the end over the beginning: it runs in a circle
    x = make(d + e); c = len(x) - len(T(d)); w = np.linspace(0, 1, c); w = w[:, None] if x.ndim == 2 else w; x[:c] = x[:c]*np.sqrt(w) + x[-c:]*np.sqrt(1 - w); return x[:len(T(d))]
def drum():
    """The ram's horn, one short blast: the lips catch, it breaks upwards from D to A and holds, a little rough, with breath round it and the valley answering."""
    global R; keep, R = R, np.random.default_rng(44); d = 1.25; t = T(d); up = 1/(1 + np.exp(-(t - .16)*48)); f = 146.8*(1 + .5*up)*(1 - .10*np.exp(-t*30))*(1 + .012*np.sin(TAU*6.2*t)*np.clip((t - .4)/.3, 0, 1))*(1 - .16*np.clip((t - .82)/.3, 0, 1)**2)
    p = np.cumsum(f)/SR; g = np.clip(t/.035, 0, 1)*np.clip((1.02 - t)/.28, 0, 1)**1.3*(.80 + .20*up); x = sum(np.sin(TAU*p*k + .7*k)*np.exp(-(k - 1)*(.36 - .13*g))*(1 + .9*np.exp(-((146.8*1.5*k - 820)/260)**2)) for k in range(1, 15))*g
    x = sat(x*.8*(1 + .10*wobble(d, 34))) + .11*filt(noise(d), 500, 3800)*g; save('drum', verb(filt(x, 90, 4200), 2.2, .34, 3000)[:int(2.4*SR)], .8); R = keep
def fight():
    """Swords. The knights are ink and smoke, so a hit is a heavy blow into something that tears and breathes out, never flesh. A parry rings like a
    bell in the key of the music, D and A, the one bright sound in a fight. A knight that falls lets go of a breath and the bell answers from afar."""
    global R; R = np.random.default_rng(41)
    def whoosh(d, at, lo, hi, w):   # air parts before the blade: thin, then full, then gone
        t = T(d); g = np.exp(-((t - at)/w)**2)*(t < at) + np.exp(-((t - at)/(w*1.7))**2)*(t >= at); return filt(noise(d), lo, lo*3.2)*g + filt(noise(d), hi, hi*2.4)*g**3*.55
    def blow(d, f0, f1, g=2.6): x = sat(sweep(d, f0, f1, 9)*env(d, .001, None, 3.2)*g); return filt(x, 55) + .5*filt(sat(x*2), 150, 700)   # the second part is what small speakers can play
    def breath(d, lo, hi, a=.06): return filt(noise(d), lo, hi)*env(d, a, None, 2.6)*wobble(d, 26, .55)
    def tear(d): t = T(d); return filt(noise(d)*(R.random(len(t)) < .16*np.exp(-t*9)), 700, 5200)*2.4   # ink that rips
    def bell(f, d, dec): t = T(d); return sum(np.sin(TAU*f*k*t + i)*a*np.exp(-t*dec*q)*(1 + .25*np.sin(TAU*(1.1 + i*.7)*t)) for i, (k, a, q) in enumerate(((.5, .5, .55), (1, 1, 1), (1.19, .45, 1.3), (1.5, .4, 1.5), (2.01, .7, 1.8), (2.66, .3, 3), (3.98, .28, 4.5), (5.3, .16, 7))))
    for i in range(3): d = .42; save(f'swing{i+1}', whoosh(d, .13 + i*.015, 420 + i*110, 2300 + i*420, .055), .55)
    d = .75; save('swing_heavy', whoosh(d, .30, 210, 1500, .11) + .16*sweep(d, 190, 75)*np.exp(-((T(d) - .33)/.13)**2), .75)
    for i in range(3): d = .9; k = 1 + (i - 1)*.09; save(f'hit{i+1}', mix(d, (0, blow(.45, 270*k, 62*k)), (0, filt(noise(.09), 700, 5200)*env(.09, .0005, .06, 3)*1.5), (.004, tear(.4)*1.3), (.03, breath(.8, 260*k, 1500*k)*1.5)), .8)
    d = 2.2; save('parry', verb(mix(1.9, (0, blow(.5, 280, 66)*.55), (0, filt(noise(.12), 3200, 14000)*env(.12, .0004, .07, 3)*1.1), (0, metal(.5, 1960, 8, 14, 2)*.4), (.004, bell(587.3, 1.8, 2.6)*.52), (.012, bell(880, 1.6, 3.2)*.34)), 1.9, .3, 6500)[:int(d*SR)], .72)
    for i in range(3): d = .8; k = (1, 1.12, .91)[i]; save(f'clang{i+1}', mix(d, (0, blow(.35, 230*k, 70)*.6), (0, filt(noise(.08), 2200, 9000)*env(.08, .0005, .05, 3)*1.1), (0, metal(.7, 505*k, 8, 8, 4 + i)*.7), (.018, metal(.4, 1370*k, 5, 17, 9 + i)*.34)), .7)
    d = 2.6; save('fall', verb(mix(2.2, (0, breath(1.3, 170, 1100, .12)*2.2), (.05, breath(1.6, 900, 3600, .5)*.8), (.10, blow(.6, 150, 58, 1.8)*.7), (.42, bell(293.7, 1.7, 2.2)*.16), (.60, bell(440, 1.6, 2.4)*.11)), 2.2, .4, 5000)[:int(d*SR)], .7)
def snap():
    """A dry cane breaks under one blow, two thinner ones after it, and what hung on them rustles."""
    global R; keep, R = R, np.random.default_rng(17); d = .4
    save('thorn', mix(d, (0, wood(.10, 880, 70, 21)), (.04, wood(.10, 1020, 70, 22)*.55), (.09, wood(.10, 760, 70, 23)*.45), (0, filt(noise(.36), 1800, 6500)*env(.36, .01, .36, 1.4)*wobble(.36, 46, .7)*.55)), .45); R = keep
def splash():
    """A foot or a blade goes into water: a soft slap, bubbles that close with small rising notes, and drops that fall back."""
    global R; keep = R; R = np.random.default_rng(53)
    for i in range(4):
        d = .85; x = [(0, filt(noise(.30), 350, 2600)*env(.30, .006, None, 2.6)*.8), (.03, filt(noise(.6), 1500, 7000)*env(.6, .08, None, 3)*wobble(.6, 40, .8)*.22)]
        for n in range(11 + i*2): l = R.uniform(.03, .08); f = R.uniform(380, 1500); t = T(l); x.append((R.uniform(.02, .55), np.sin(TAU*(f*t + f*5*t*t))*np.exp(-t/l*4)*np.clip(t/.003, 0, 1)*R.uniform(.05, .22)))
        save(f'splash{i+1}', mix(d, *x), .5)
    R = keep
def steps():
    """Bare soles, as a microphone near the ground would hear them. Each step is a crowd of tiny grains, every one its own scrap of noise with its own colour,
    length and soft edges, strewn as a foot sets them off: the heel comes down, the weight rolls over, the toes push off. Nothing with a pitch, no boom, no beat."""
    global R; keep, R = R, np.random.default_rng(61)
    def strewn(d, short, long, dark, swells):   # each swell: when, how long, how many grains, how loud, and from which to which pitch
        x = np.zeros(int(d*SR))
        for at, wide, n, a, lo, hi in swells:
            for _ in range(n):
                f = lo*(hi/lo)**R.random(); l = max(R.uniform(short, long), 2/f); w = 2**R.uniform(.8, 1.4); g = filt(noise(l + .01), f/w, f*w, 1)[int(.01*SR):]; k = np.arange(len(g))/len(g); up = R.uniform(.3, .55)
                i = int(np.clip(R.normal(at, wide), .002, d - l - .012)*SR); x[i:i + len(g)] += g/g.std()*np.sin(np.pi*.5*np.minimum(k/up, (1 - k)/(1 - up)))**2*a*(f/600)**-dark*np.exp(R.normal(0, .25))
        return filt(filt(x, 190, None, 3), None, 3600, 1)   # no boom below, and softer the higher
    def even(n, x, to):   # no grain sticks out, and each is as loud to the ear as the others: what counts is the strength of the middle pitches while it is loudest
        loud = lambda y: np.sqrt(np.convolve(filt(y, 500, 6000, 1)**2, np.ones(2205)/2205).max()); x = sat(x, .3/loud(x)); save(n, x, np.abs(x).max()*to/loud(x))
    for i, (d, at, heel, roll, toe, c) in enumerate(((.27, .17, 1., .75, .6, 1.), (.24, .24, .7, 1., .4, 1.2), (.31, .14, .9, .5, .95, .9), (.25, .20, 1., .4, .35, .8), (.29, .16, .5, .7, 1.1, 1.1), (.26, .28, .8, 1., .7, 1.35))):   # blades that bend and brush past
        even(f'step_sand{i+1}', strewn(d, .005, .015, .35, ((d*at, d*.06, 36, heel, 290*c, 1500*c), (d*(at + .24), d*.10, 44, roll*.8, 340*c, 2500*c), (d*(.64 + .02*i), d*.07, 30, toe*.7, 360*c, 2900*c))), .06)
    for i, (d, at, heel, grit, toe, c) in enumerate(((.16, .15, 1., .5, .6, 1.), (.14, .22, 1., .8, .3, 1.2), (.19, .13, .7, .5, 1., .9), (.15, .18, .9, .3, .8, .85), (.17, .20, .6, 1., .7, 1.1), (.13, .26, 1., .6, .45, 1.3))):   # a dry sole on stone or planks, and the dust under it
        even(f'step_rock{i+1}', strewn(d, .003, .009, .15, ((d*at, d*.055, 40, heel, 270*c, 1600*c), (d*(at + .24), d*.11, 44, grit*.4, 600*c, 3200*c), (d*(.60 + .025*i), d*.06, 28, toe*.6, 300*c, 1900*c))), .042)
    R = keep
def dye():
    """A robe goes into the vat: a small splash, three drops that rise D, A, D, and the linen is wrung once."""
    global R; keep, R = R, np.random.default_rng(81); d = .7; t = T(.36); wring = filt(noise(.36), 420, 1900)*np.sin(np.pi*t/.36)**2*(.45 + .55*np.sin(TAU*np.cumsum(23 + 26*t/.36)/SR)**2)
    save('dye', mix(d, (0, filt(noise(.20), 380, 2600)*env(.20, .005, None, 2.8)*.55), (.02, filt(noise(.3), 1600, 6500)*env(.3, .05, None, 3)*.12), *[(.10 + i*.09, drop(f, .13)*.5) for i, f in enumerate((587.3, 880, 1174.7))], (.32, wring*.6)), .45); R = keep
def sfx():
    drum(); fight(); splash(); tablets(); dye(); bone(); snap(); steps()
    d = 1.1; save('shield', verb(mix(.9, (0, brass(.9, 440, 4)*.5), (.006, brass(.9, 660, 5)*.35), (0, thump(.3, 130, 70)*.5), (0, filt(noise(.12), 2200, 7000)*env(.12, .001, .08)*.25)), 1.2, .3, 6000)[:int(d*SR)], .5)   # a halo is struck like a small bowl
    d = .34; save('dart', mix(d, (0, wood(.16, 520, 40, 3)*.55), (.004, breathe(.24, 1300, 6200, .18)*1.1), (.01, sweep(.16, 760, 300, 5)*env(.16, .002, .12)*.25)), .5)   # a reed pipe spits a thorn
    d = 1.4; t = T(.9); save('harpoon', mix(d, (0, thump(.6, 140, 40)*1.1), (0, wood(.4, 150, 16, 5)*.8), (.005, np.minimum(t/.004, 1)*sum(np.sin(TAU*73.4*k*t*(1 + .010*np.exp(-t*9)) + k)/k for k in range(1, 9))*np.exp(-t*5)*.35), (.02, breathe(.9, 500, 3400, .12)*.8)), .8)   # the string of a great bow
    d = 3.2; save('explode', verb(mix(2.2, (0, sat(thump(1.6, 95, 24, 5)*3)), (0, sat(filt(noise(1.8), None, 900)*env(1.8, .002, None, 3)*2.5)), (.02, filt(noise(1.2), 1200, 6000)*env(1.2, .001, .5, 4)*.5), (.25, filt(noise(1.9), 60, 420)*env(1.9, .1)*1.2)), 2.4, .35, 1800)[:int(d*SR)], .9)
    d = .22; save('chip', mix(d, (0, wood(.12, 1250, 60, 7)*.6), (0, brass(.2, 2349, 26)*.3), (0, filt(noise(.05), 2000)*env(.05, .001, .03)*.6)), .35)
    d = .5; save('sift', filt(noise(d), 900, 5200)*np.sin(np.pi*np.clip(T(d)/.5, 0, 1))**1.5*wobble(d, 34, .8), .45)
    d = .5; save('land', thump(d, 90, 40)*.9 + filt(noise(d), 200, 2600)*env(d, .004)*.8, .7)
    d = .35; save('hurt', thump(d, 210, 60)*1.2 + filt(noise(d), 150, 1100)*env(d, .002), .7)
    d = .3; save('cloth', filt(noise(d), 500, 2800)*np.sin(np.pi*T(d)/d)**2*wobble(d, 40, .7), .35)
    d = .7; save('draw', filt(noise(d), 2600, 9000)*np.clip(T(d)/.35, 0, 1)**2*env(d, .3) + metal(d, 2300, 5, 7, 8)*np.clip(T(d)/.3, 0, 1)**3*.4, .4)
    d = 1.5; save('build', verb(mix(1.2, (0, thump(.4, 125, 55)*1.1), (0, wood(.3, 210, 18, 9)*.7), (.13, wood(.25, 315, 24, 10)*.6), (.13, thump(.25, 170, 90)*.4), (.10, breathe(.6, 500, 3600, .2)*.35), (.24, brass(.9, 587.3, 4)*.13), (.31, brass(.8, 880, 5)*.09)), 1.2, .22, 5000)[:int(d*SR)], .7)   # set down, pegged in, and it answers
    d = .75; save('unbuild', mix(d, (0, wood(.3, 280, 20, 11)*.7), (.09, wood(.25, 190, 20, 12)*.6), (.04, breathe(.6, 350, 2800, .2)*.7), (.2, thump(.4, 95, 50)*.9)), .6)
    d = .5; save('drop', mix(d, *[(i*.05, filt(noise(.12), 800, 4000)*env(.12, .004)*(1 - i*.1)) for i in range(6)]), .45)
    d = .9; save('hatch', mix(d, (0, breathe(.45, 900, 4800, .55)*.6), (.05, wood(.2, 420, 30, 13)*.3), (.34, wood(.4, 165, 14, 14)*1.), (.34, thump(.4, 125, 58)*.9), (.40, brass(.5, 440, 8)*.10)), .62)
    d = 1.3; t = T(.5); save('catapult', mix(d, (0, wood(.4, 130, 10, 15)*.9), (.01, thump(.7, 150, 40)*1.2), (.02, np.sin(TAU*(95*t + 9*np.sin(TAU*7*t)*np.exp(-t*6)))*np.exp(-t*7)*.6), (.03, breathe(1.2, 350, 3800, .18)*1.3)), .88)   # a palm bent to the ground is let go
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
def clay():   # servants of clay: how one wakes, how it falls to pieces
    d = 1.6; save('clay_wake', verb(mix(d, (0, filt(noise(.5), 200, 1400)*np.sin(np.pi*T(.5)/.5)**2*wobble(.5, 22, .7)*.7), (.34, wood(.4, 262, 15, 21)*.7), (.50, wood(.4, 392, 15, 22)*.6), (.68, brass(.9, 523.3, 4)*.22), (.68, breathe(.8, 500, 3000, .2)*.3)), 1.2, .2), .5)
    d = 1.1; r = np.random.default_rng(5); save('clay_break', mix(d, (0, thump(.35, 150, 60)*.8), *[(float(a), wood(.14, float(r.uniform(700, 1900)), 45, int(k))*float(.6*(1-a))) for k, a in enumerate(np.sort(r.uniform(0, .7, 16)))], (0, filt(noise(.9), 700, 4200)*env(.9, .003, None, 3)*.5)), .6)
def voice(f, d, seed=0, vow=(520, 1000, 2500)):  # choir-like: detuned saws through formants
    t = T(d); r = np.random.default_rng(int(f*10) + seed*77); x = np.zeros(len(t))
    for _ in range(5): fv = f*(1 + r.uniform(-.006, .006))*(1 + .004*np.sin(TAU*r.uniform(4, 5.6)*t + r.random()*6)); p = np.cumsum(fv)/SR + r.random(); x += 2*(p % 1) - 1
    return filt(x, None, 700)*.5 + sum(filt(x, v*.86, v*1.14)*a for v, a in zip(vow, (1, .55, .16)))
def bleat():
    """A goat that is not amused: D4 through a throat, shaken seven times a second, with breath."""
    global R; keep, R = R, np.random.default_rng(71); d = .7; t = T(d); shake = .5 + .5*np.sin(TAU*7*t - 1.2); f = 293.7*(1 + .035*shake - .10*np.clip((t - .45)/.25, 0, 1)); p = np.cumsum(f)/SR; src = 2*(p % 1) - 1
    x = filt(src, None, 800)*.35 + filt(src, 620, 980) + filt(src, 1500, 2100)*.8 + filt(src, 2500, 3300)*.35 + breathe(d, 900, 4200, .15)*.35; g = np.clip(t/.03, 0, 1)*np.clip((d - t)/.16, 0, 1)*(.30 + .70*shake)
    save('bleat', verb(x*g, .8, .18)[:SR], .5); R = keep
def vesper():
    """One low bell at dusk, D2 and its fifth, struck softly and far off."""
    d = 4.; t = T(d); one = lambda f, a, dec: sum(np.sin(TAU*f*k*t*(1 + s) + i)*b*np.exp(-t*dec*q) for i, (k, b, q) in enumerate(((1, 1, 1), (2.0, .55, 1.5), (2.4, .22, 2.2), (3.0, .22, 2.6), (4.1, .12, 4), (5.4, .06, 7))) for s in (0, .0016))*a
    x = one(73.4, 1., .75) + one(110., .6, .9); save('vesper', verb(x*np.clip(t/.012, 0, 1)*np.clip((d - t)/1.2, 0, 1), 2.4, .3, 2200)[:len(t)], .4)
def fruit():
    """The forbidden fruit. Ripe: four low bells up to a major third that ends too sweetly, with leaves moving. Bite: skin and flesh give in two cracks, then a low D that sinks half a tone."""
    global R; keep, R = R, np.random.default_rng(71); N_ = lambda d, f, g: brass(d, f, 1.9)*g; d = 2.4
    x = mix(d, *[(i*.24, N_(d - i*.24, f, g)) for i, (f, g) in enumerate(((146.8, .8), (220., .7), (293.7, .62), (370., .72)))], (0, breathe(1.5, 1800, 7000, .55)*.10), (.7, breathe(1.5, 2400, 9000, .4)*.07)); save('ripe', verb(x*np.clip((d - T(d))/.5, 0, 1), 1.8, .34)[:int(d*SR)], .6); d = 1.8
    crack = lambda n, seed: (lambda y: filt(y, 1500, 7000)*np.exp(-T(n)*48) + filt(y, 300, 1100)*np.exp(-T(n)*30)*.5)(np.random.default_rng(seed).standard_normal(int(n*SR))*(np.random.default_rng(seed + 9).random(int(n*SR)) < .22 + .78*np.exp(-T(n)*90)))
    t = T(1.45); f = 73.4*2**(-np.clip((t - .25)/.8, 0, 1)/12); p = TAU*np.cumsum(f)/SR; low = (np.sin(p) + .80*np.sin(p*2.003 + 1)*np.exp(-t*1.6) + .45*np.sin(p*3.01)*np.exp(-t*2.6))*np.exp(-t*2.0)*np.minimum(t/.02, 1)
    x = mix(d, (0, crack(.12, 1)*1.0), (.075, crack(.16, 2)*.8), (.13, filt(noise(.20), 500, 2200)*env(.20, .03)*.12), (.30, low*.30)); save('bite', verb(x*np.clip((d - T(d))/.4, 0, 1), 1.6, .22, 3000)[:int(d*SR)], .7); R = keep
def taiko(d=1.8, f=62): t = T(d); return sat(np.sin(TAU*np.cumsum(f + 70*np.exp(-t*26))/SR)*np.exp(-t*3.4)*1.8) + filt(R.standard_normal(len(t)), 120, 1300)*np.exp(-t*24)*.6

def wings():
    """Six great wings: seven slow beats in six seconds, each a push of air with a rustle of feathers behind it, over wheels that hum in D and A."""
    global R; keep, R = R, np.random.default_rng(43); d = 6.; e = 1.; t = T(d + e); n = 7; x = np.zeros(len(t))
    for lag, a, lo, hi in ((0., 1., 60, 420), (.14, .62, 90, 700), (.29, .42, 140, 1100)):   # three pairs, one after the other
        f = (t*n/d - lag) % 1.; push = np.clip(f/.16, 0, 1)**2*np.exp(-np.clip(f - .16, 0, None)*6.5); back = np.exp(-((f - .66)/.11)**2)*.30
        x += filt(noise(d + e), lo, hi)*(push + back)*a*1.5 + filt(noise(d + e), 1500, 5200)*np.clip(push - .25, 0, 1)*a*.16
    c = len(t) - len(T(d)); w = np.sqrt(np.linspace(0, 1, c)); x[:c] = x[:c]*w + x[-c:]*w[::-1]; x = x[:-c]; t = T(d)
    f = lambda q: round(q*d)/d   # whole waves in the loop
    hum = sum(np.sin(TAU*f(q)*t + p)*a*(.75 + .25*np.sin(TAU*m/d*t + p)) for q, a, p, m in ((73.4, 1., 0, 1), (110., .7, 1.1, 2), (146.8, .5, 2.3, 1), (220., .22, .4, 3), (293.7, .10, 1.9, 2)))
    save('thopter', x + hum*.085, .7, 3, None); R = keep

def feathers():
    """The made birds. A stroke of a great wing: linen fills, pushes a soft bank of air down, and the feathers close with a whisper. The eagle far off: three falling calls between A and D, from the
    other side of a valley. And the air over the feathers of one that glides, which has a faint D and A in it as a reed has."""
    global R; keep, R = R, np.random.default_rng(126); d = .46; t = T(d); push = np.clip(t/.13, 0, 1)**2*np.exp(-np.clip(t - .13, 0, None)*13); fill = np.exp(-((t - .07)/.035)**2)
    x = filt(noise(d), 60, 330)*push*1.9 + filt(noise(d), 250, 950)*push**1.5*.62 + sweep(d, 104, 52, 4)*push*.42 + filt(noise(d), 900, 2600)*fill*.16 + filt(noise(d), 1700, 5600)*np.exp(-((t - .27)/.07)**2)*wobble(d, 60, .7)*.13
    save('wing', x*np.clip((d - t)/.10, 0, 1), .6)
    def call(l, f0, f1, a):   # up in a moment, held, and down: a voice with a little breath in it
        t = T(l); u = t/l; f = (f0*(1 - .16*np.exp(-t*42)) + (f1 - f0)*np.clip((u - .22)/.78, 0, 1)**1.25)*(1 + .010*np.sin(TAU*23*t)*np.clip(u*3, 0, 1)); p = np.cumsum(f)/SR; g = np.clip(t/.022, 0, 1)*np.clip(1 - u, 0, 1)**.9
        return (np.sin(TAU*p) + .34*np.sin(TAU*2*p + .5) + .15*np.sin(TAU*3*p + 1.1) + .05*np.sin(TAU*4*p))*g*a*(1 - .16*wobble(l, 60)) + filt(noise(l), 1600, 4200)*g*a*.10
    d = 1.3; x = mix(1.05, (0, call(.52, 1760, 1174.7, 1.)), (.46, call(.24, 1568, 1174.7, .50)), (.68, call(.34, 1480, 880, .62))); save('cry', verb(filt(x, 400, 5200), 2.4, .52, 3000)[:int(d*SR)]*np.clip((d - T(d))/.40, 0, 1)[:, None], .5)
    d = 6.
    def air(l):
        t = T(l); w = lambda k, p, a: 1 - a + a*(.5 + .5*np.sin(TAU*k/d*t + p)); reed = sum(np.sin(TAU*round(f*d)/d*t + p + .5*np.sin(TAU*k/d*t))*a*w(k, p, .7) for f, a, p, k in ((293.7, .030, 0, 2), (440., .026, 1.3, 3), (587.3, .012, 2.1, 5)))
        return np.stack([filt(noise(l), 140, 620)*.85*w(2, q, .30) + filt(noise(l), 600, 2100)*.50*w(3, q + 1, .45) + filt(noise(l), 2400, 5800)*.15*w(5, q + 2, .7)*(.7 + .3*np.sin(TAU*14*t + q)) + reed for q in (0., 1.1)], 1)
    save('glide', ring(d, 1., air), .5, 3, None); R = keep
def crawler():
    """A harvester is a creature the size of a house: it purrs in D and A, breathes in and out twice, and its petals brush through the grass with a soft wooden patter."""
    global R; keep, R = R, np.random.default_rng(61); d = 8.
    def make(n):
        t = T(n); f = lambda q: round(q*d)/d; purr = sum(np.sin(TAU*f(36.7)*k*t + k*1.3)/k**1.15 for k in range(1, 11))*(.72 + .28*np.sin(TAU*f(11)*t)); chest = np.sin(TAU*f(110)*t + .5*np.sin(TAU*f(5.5)*t))*.16
        slow = .5 - .5*np.cos(TAU*2/d*t); x = filt(purr, None, 420)*.30*(.8 + .2*slow) + filt(purr, 240, 900)*.55*(.5 + .5*slow) + chest*(.6 + .4*slow) + filt(noise(n), 220, 1300)*.42*slow**2 + filt(noise(n), 1500, 5200)*.13*(.4 + .6*np.sin(TAU*2.*t)**2)
        for i in range(int(n*4)): x = x + mix(n, (i*.25 + R.uniform(0, .03), wood(.12, (294, 330, 247, 370)[i % 4], 42, i % 7)*R.uniform(.08, .17)))
        return x
    save('harvester', ring(d, 1., make), .66, 3, None); R = keep
def works():
    """The works of a garden, twelve seconds: a wheel that turns in water, bellows, a slow wooden knock that never quite keeps time, and now and then a brass bowl, D, A, E, far off."""
    global R; keep, R = R, np.random.default_rng(62); d = 12.
    def make(n):
        t = T(n); x = filt(noise(n), 220, 900)*.20*(.7 + .3*np.sin(TAU*t/2)) + filt(noise(n), None, 160)*.45 + sum(np.sin(TAU*q*t)*a for q, a in ((73.5, .10), (110, .07), (146.75, .04)))
        for i in range(int(n/3)): x = x + mix(n, (i*3 + .2, breathe(1.5, 260, 1500, .55)*.30), (i*3 + 1.75, breathe(1.1, 180, 900, .25)*.24))
        for i in range(int(n)): x = x + mix(n, (i + R.uniform(0, .05), wood(.3, (196, 220, 165)[i % 3], 20, i % 5)*.30), (i + .5 + R.uniform(0, .04), wood(.18, (330, 294)[i % 2], 32, 5 + i % 3)*.12), (i + .53, thump(.2, 105, 62)*.18))
        for i, (at, f) in enumerate(((1.1, 587.3), (4.6, 440), (7.2, 659.3), (10.1, 587.3))): x = x + mix(n, (at, brass(2.4, f, 2.4)*.07))
        for i in range(int(n*5)): x = x + mix(n, (R.uniform(0, n - .2), drop(R.uniform(500, 1500), R.uniform(.05, .11))*R.uniform(.02, .09)))
        return x
    save('factory', ring(d, 1.2, make), .55, 3, None); R = keep
def brook():
    """Water that runs over stones: a soft hush, and many small notes that close and rise, thick here and thin there."""
    global R; keep, R = R, np.random.default_rng(63); d = 14.
    def side(n):
        x = filt(noise(n), 260, 1300)*.20*wobble(n, 1.3, .5) + filt(noise(n), 1500, 6000)*.065*wobble(n, 2.4, .7); many = wobble(n, .8, .8)
        for i in range(int(n*46)):
            at = R.uniform(0, n - .25); f = np.exp(R.normal(6.6, .42)); l = np.clip(70/f, .03, .16)*R.uniform(.7, 1.4); g = R.uniform(.03, .20)*many[int(at*SR)]; k = int(at*SR); y = drop(f, l)*g; x[k:k + len(y)] += y
        return x
    save('stream', ring(d, 2., lambda n: np.stack([side(n), side(n)], 1).mean(1)), .5, 3, None); R = keep

def tablets():
    """A pattern is laid: three slabs set down one after the other, under a short brass fifth on D. A chisel in stone. And a tablet that breaks."""
    global R; keep, R = R, np.random.default_rng(64); out = lambda x, d: x[:int(d*SR)]*np.clip((d - T(d))/.3, 0, 1)[:, None]
    grit = lambda d, lo=1400, hi=6500: filt(noise(d)*(R.random(int(d*SR)) < .10), lo, hi)*env(d, .002, None, 3)*3
    slab = lambda k: mix(.4, (0, thump(.36, 95*k, 48)), (0, filt(noise(.1), 300, 1900)*env(.1, .001, .08, 3)*.55), (0, wood(.12, 210*k, 48, 3)*.25))
    d = .9; save('tablet_lay', out(verb(mix(d, (0, slab(1)), (.13, slab(1.12)*.8), (.27, slab(.92)*1.1), (.27, brass(.6, 293.7, 5)*.16), (.275, brass(.6, 440, 6)*.11)), .9, .22, 3200), d), .7)
    def chisel(f): return mix(.4, (0, metal(.16, f, 5, 42, 5)*.45), (0, wood(.07, 900, 70, 8)*.35), (0, thump(.12, 230, 120)*.45), (.006, grit(.30)*.8))
    d = 1.; save('tablet_carve', out(verb(mix(d, (.02, chisel(2100)), (.50, chisel(1900)*.85), (.62, grit(.3, 900, 4000)*.4)), .7, .16, 5000), d), .4)
    d = 1.4; x = [(0, filt(noise(.22), 800, 6000)*env(.22, .0006, .16, 4)*1.3), (0, thump(.4, 150, 48)*1.0), (.012, grit(.5)*.8)]
    for i, (at, f) in enumerate(((.16, 900), (.29, 1500), (.38, 1150), (.55, 700), (.74, 1300))): x += [(at, wood(.22, f, 30, i)*(.55 - .07*i)), (at, thump(.12, 170, 90)*.35), (at + .01, grit(.12)*.3)]
    save('tablet_break', out(verb(mix(d, *x), 1.3, .3, 4200), d), .75); R = keep
def bone():
    """A jaw meets a friend: hollow bone knocks, something dull gives way, and the teeth rattle after it. And four small golden bells,
    A, D, B and E, for whoever has them on their back."""
    global R; keep, R = R, np.random.default_rng(15); d = .5; dull = filt(sat(sweep(.30, 190, 58, 9)*env(.30, .001, None, 3.2)*2.6), 55); dull = dull + .5*filt(sat(dull*2), 150, 700)
    save('smite', mix(d, (0, wood(.2, 330, 26, 2)*1.0), (0, sweep(.14, 830, 780)*np.exp(-T(.14)*34)*.75), (0, dull*.32), (0, filt(noise(.05), 900, 4200)*env(.05, .0005, .04, 3)*.5), *[(.075 + i*.0225 + R.uniform(-.004, .004), wood(.10, R.uniform(900, 1400), 62, 20 + i)*(.42 - .06*i)) for i in range(5)]), .75)
    for i, f in enumerate((1760, 2349, 1976, 2637)): d = .7; b = brass(.62, f, 7) + .18*brass(.62, f*1.19, 11); save(f'bell{i+1}', mix(d, (0, b), (.04, b*.55), (0, filt(noise(.02), 4000, 12000)*env(.02, .0004, .015, 3)*.12)), .45)
    R = keep
def jonah():
    """A serpent swallows somebody and coughs them up again: a wet fall and a lid that closes over it, the belly from inside with its slow heart, a palm on wet
    leather, one long breath that bursts. And the stone that is moved aside when a friend is called forth."""
    global R; keep, R = R, np.random.default_rng(217); out = lambda x, d, e=.3: x[:int(d*SR)]*np.clip((d - T(d))/e, 0, 1)[:, None]
    wet = lambda d, n, lo, hi, g: mix(d, *[(R.uniform(0, d - .15), drop(np.exp(R.uniform(np.log(lo), np.log(hi))), R.uniform(.04, .12))*R.uniform(.3, 1)*g) for _ in range(n)])
    d = 1.3; t = T(.62); f = 50 + 130*(1 - t/.62)**1.6; gl = np.sin(TAU*np.cumsum(f)/SR)*(.55 + .45*np.sin(TAU*np.cumsum(13 - 8*t/.62)/SR))*np.minimum(t/.03, 1)*np.clip((.62 - t)/.12, 0, 1)
    lid = thump(.45, 96, 36)*1.3 + filt(noise(.45), 90, 700)*env(.45, .003, .22, 3)*.7
    save('gulp', out(verb(mix(d, (0, sat(gl*1.8)*.8), (.02, filt(noise(.6), 180, 900)*env(.6, .05, None, 1.4)*wobble(.6, 22, .8)*.5), (.05, wet(.6, 16, 260, 900, .30)), (.62, lid)), 1.1, .25, 1500), d), .85)
    def room(n):
        def one(c):
            x = filt(noise(n), 40, 170)*.10*wobble(n, .6, .5)
            for i in range(int(np.ceil(n/6))): x = x + mix(n, (i*6 + .1 + c*.03, filt(breathe(min(2.9, n - i*6 - .2), 120, 520, .55), None, 700)*.42), (i*6 + 3.1, filt(breathe(min(2.7, max(.3, n - i*6 - 3.2)), 90, 380, .3), None, 520)*.36))
            for i in range(int(n/1.5)): beat = lambda f, g: (np.sin(TAU*f*T(.34)) + .35*np.sin(TAU*f*2*T(.34)))*env(.34, .018, None, 2.4)*g; x = x + mix(n, (i*1.5 + .05, beat(48, .85)), (i*1.5 + .38, beat(43, .55)))   # forty a minute
            return x
        dry = np.stack([one(0), one(1)], 1); far = mix(n, *[(R.uniform(0, n - .3), drop(R.uniform(420, 1300), R.uniform(.07, .13))*R.uniform(.05, .15)) for _ in range(int(n*.9))]); return dry + verb(far, 2.6, .85, 2600)[:len(dry)]
    save('belly', ring(12., 2.4, room), .6, 3, None)
    d = .4; save('slap', mix(d, (0, filt(noise(.09), 300, 2600)*env(.09, .0006, .07, 3)*1.1), (0, thump(.34, 170, 62, 8)*1.0), (.004, filt(sat(sweep(.2, 330, 150, 6)*2)*env(.2, .001, None, 3), 120, 1200)*.45), (.03, wet(.3, 6, 400, 1300, .16))), .7)
    d = 1.5; t = T(.74); cut = 150*(12 ** (t/.74)); x = noise(.74); y = np.zeros(len(x)); lo = 0.; bp = 0.
    for i in range(len(x)): g = 2*np.sin(np.pi*cut[i]/SR); lo += g*bp; hi_ = x[i] - lo - .55*bp; bp += g*hi_; y[i] = bp   # one breath whose colour climbs
    burst = filt(noise(.5), 200, 5200)*env(.5, .002, .30, 3)*1.5 + mix(.5, (0, thump(.4, 130, 45)*1.2)); spill = filt(noise(.7), 500, 4200)*env(.7, .01, None, 2.2)*wobble(.7, 24, .7)*.5
    save('cough', out(verb(mix(d, (0, y*(t/.74)**1.7*.55), (.10, sat(sweep(.64, 70, 190, 1.2)*(T(.64)/.64)**1.5*1.6)*.5), (.74, burst), (.78, spill), (.80, wet(.65, 22, 300, 1500, .35))), 1.2, .2, 3500), d), .85)
    d = 2.8; grind = filt(noise(.6), 60, 420)*env(.6, .06, .5, 1.3)*wobble(.6, 30, .85)*1.6 + filt(noise(.6)*(R.random(int(.6*SR)) < .05), 500, 2600)*env(.6, .06, .5, 1.5)*1.6 + mix(.6, (.46, thump(.14, 80, 45)*.8)); sing = lambda f, n, s: voice(f, n, s, (480, 980, 2400))*np.sin(np.pi*np.clip(T(n)/n, 0, 1))**.7
    save('rise', out(verb(mix(d, (0, grind), (.50, breathe(.62, 500, 2600, .75)*.35), (1.00, sing(293.7, .85, 1)*.30), (1.38, sing(440, .95, 2)*.30), (1.80, sing(587.3, 1., 3)*.34)), 2.2, .45, 4200), d, .5), .7); R = keep
def loops():
    d = 22.; save('wind', np.stack([filt(noise(d), 90, 620)*wobble(d, .5, .8) + .35*filt(noise(d), 700, 1500)*wobble(d, .8, .95)**2 for _ in (0, 1)], 1), .5, 3, True)
    d = 16.; save('storm', np.stack([sat(filt(noise(d), 70, 1300)*wobble(d, 1.1, .6)*1.4) + .6*filt(noise(d), 1600, 6000)*wobble(d, 2.5, .7) for _ in (0, 1)], 1), .75, 3, True)
    crawler(); works(); brook()
    wings()
    d = 10.; save('rumble', np.sin(TAU*np.cumsum(25 + 9*wobble(d, 1.))/SR)*.9 + filt(noise(d), 35, 190)*1.6*wobble(d, 3, .5), .85, 3, True)

# ------------------------------------------------------------------ music. D phrygian dominant: D Eb F# G A Bb C
N = lambda s: 73.416*2**(s/12)
def pad(L, notes, d, amp=.22, dark=1100): 
    t = T(d); g = np.sin(np.pi*np.clip(t/d, 0, 1))**.7
    return np.stack([filt(sum(voice(N(n), d, c + 3) for n in notes), None, dark)*g*amp for c in (0, 1)], 1)
def duduk(f0, f1, d):  # reed with breath and slow vibrato, sliding in
    t = T(d); f = f1 + (f0 - f1)*np.exp(-t*14); f = f*(1 + .011*np.sin(TAU*5.1*t)*np.clip((t - .35)/.5, 0, 1)); p = np.cumsum(f)/SR; x = sum(np.sin(TAU*p*k + .3*k)*a for k, a in enumerate((1, .15, .62, .1, .34, .06, .16, .03, .07), 1)); g = np.clip(t/.12, 0, 1)*np.clip((d - t)/.28, 0, 1)*(.85 + .15*np.sin(TAU*5.1*t)); return (filt(x, 200, 2600) + filt(R.standard_normal(len(t)), 900, 3600)*.05)*g
def silver():
    """What the Tower pays for a friend: a leather pouch set down, and twenty pieces counted out of it, faster and faster."""
    global R; keep, R = R, np.random.default_rng(20); o = np.zeros(int(1.6*SR)); k = int(.06*SR); o[:k] += filt(noise(.06), 150, 900)*env(.06, .004, None, 1.6)*1.5
    for i in range(20):
        a = int((.10 + 1.1*(i/19)**.62)*SR); d = .22; t = T(d); q = R.uniform(.92, 1.08); x = (np.sin(TAU*3100*q*t) + .6*np.sin(TAU*5200*q*R.uniform(.98, 1.02)*t))*np.exp(-t*28)*np.minimum(t/.0006, 1)*R.uniform(.35, .75); o[a:a + len(x)] += x*.5
    save('silver', verb(o, .8, .3)[:int(1.6*SR)], .5); R = keep
def beasts():
    """The eight kinds of the garden, each with a small soft voice in D or A, and the moment one of them gets its name: a page turns under three bells.
    Nothing here may frighten: the lion only breathes out."""
    global R; keep, R = R, np.random.default_rng(219)
    def throat(f, form, soft=900):   # a voiced tone along the curve f, through a throat of these formants
        p = np.cumsum(f)/SR; src = 2*(p % 1) - 1; return filt(src, None, soft)*.4 + sum(filt(src, v*.82, v*1.2)*a for v, a in form)
    def shape(d, a, r): t = T(d); return np.clip(t/a, 0, 1)*np.clip((d - t)/r, 0, 1)**1.4
    def out(n, x, d, room, wet, peak): x = verb(x, room, wet, 3600)[:int(d*SR)]; x *= np.clip((d - T(d))/.25, 0, 1)[:, None]; save(n, x, peak)
    d = .55; t = T(d); shake = .5 + .5*np.sin(TAU*8.5*t); f = 440*(1 + .02*shake)*(1 + .05*np.sin(np.pi*np.clip(t/d, 0, 1)) - .09*np.clip((t - .38)/.17, 0, 1)); out('lamb', throat(f, ((880, .8), (1750, .5)))*shape(d, .05, .22)*(.55 + .45*shake) + breathe(d, 1200, 4000, .2)*.10, .9, .8, .2, .34)
    d = 1.0; t = T(d); f = 146.8*(1 + .5*np.sin(np.pi*np.clip(t/d, 0, 1))**2*.35); out('hart', throat(f, ((430, 1.), (900, .35)), 600)*shape(d, .22, .5)*(.8 + .2*wobble(d, 9)) + breathe(d, 300, 1500, .35)*.22, 1.5, 1.6, .32, .34)
    d = .20; t = T(d); yip = lambda k: throat(587.3*k*(1 + .32*np.sin(np.pi*t/d)**1.5), ((1200, .6), (2300, .25)), 1500)*shape(d, .025, .13) + breathe(d, 1500, 5000, .2)*.12; out('fox', mix(.62, (0, yip(.75)*.7), (.24, yip(1.))), .9, .8, .2, .30)
    d = .07; t = T(d); sniff = lambda k: breathe(d, 1800*k, 5200*k, .3) + .25*np.sin(TAU*880*k*t)*np.sin(np.pi*t/d)**2; out('hare', mix(.55, *[(i*.105 + .02*(i > 2), sniff(1 + .06*(i % 2))*(1 - .14*i)) for i in range(5)]), .6, .4, .12, .20)
    def coo(d, f, a): t = T(d); r = 1 + .10*np.sin(TAU*21*t); g = f*(1 + .10*np.sin(np.pi*t/d)**2); p = np.cumsum(g)/SR; return (np.sin(TAU*p) + .22*np.sin(TAU*p*2 + .6) + .06*np.sin(TAU*p*3))*r*np.sin(np.pi*t/d)**1.2*a + breathe(d, 400, 1300, .4)*.05*a
    out('dove', mix(1.3, (0, coo(.24, 440, .6)), (.27, coo(.52, 587.3, 1.)), (.86, coo(.36, 440, .7))), 1.6, 1.1, .24, .34)
    reed = lambda f: mix(.16, (0, wood(.14, f, 44, 5)*.9), (.004, filt(throat(np.full(int(.10*SR), f*.5), ((f*1.9, .8),), 1100)*env(.10, .003, None, 2.4), 200, 3000)*.8)); out('raven', mix(.6, (0, reed(587.3)), (.21, reed(440)*.85)), 1.0, .9, .22, .36)
    d = 1.15; t = T(d); up = t < .42; f = np.where(up, 293.7, 220.)*(1 + .012*np.sin(TAU*11*t)); a = np.exp(-((t - .20)/.14)**2)*.42 + np.exp(-((t - .70)/.24)**2); out('ass', throat(f, ((520, 1.), (1150, .45)), 700)*a + breathe(d, 500, 2200, .12)*.35*(t < .4), 1.5, 1.1, .24, .34)
    d = 1.35; t = T(d); f = 73.4*(1 + .06*np.exp(-t*4)); out('lion', throat(f, ((190, 1.), (420, .4)), 260)*shape(d, .25, .85)*(.75 + .25*wobble(d, 16)) + breathe(d, 160, 900, .25)*.55, 1.6, 1.4, .26, .38)
    d = .55; page = filt(noise(d), 900, 7000)*np.sin(np.pi*np.clip(T(d)/d, 0, 1))**2*wobble(d, 40, .8) + mix(d, (.36, filt(noise(.10), 500, 3500)*env(.10, .004, None, 2)*1.2))
    bell = lambda f, a: (brass(1.7, f, 2.6) + .25*brass(1.7, f*2, 4))*a; out('named', mix(2.1, (0, page*.42), (.16, bell(587.3, .5)), (.40, bell(880, .42)), (.68, bell(1174.7, .46))), 2.2, 1.8, .3, .5); R = keep
def sabbath():
    """The day of rest and its games. Rest: three slow bells, D3 A3 D4, over a breath of open strings. A gate of the race: a brass ring on A5 with
    D6 behind it. Two harvesters meet: hulls of wood and a rattle of brass. And a crown: D A D and up to F sharp, on wood and brass."""
    global R; keep, R = R, np.random.default_rng(777); d = 6.; t = T(d)
    bell = lambda l, f, a: sum(np.sin(TAU*f*k*T(l)*(1 + s) + i)*b*np.exp(-T(l)*.72*q) for i, (k, b, q) in enumerate(((1, 1, 1), (2., .55, 1.6), (2.4, .18, 2.4), (3., .24, 2.6), (4.2, .10, 4.5), (5.4, .05, 7))) for s in (0, .0013))*a*np.minimum(T(l)/.006, 1)
    string = lambda f, seed: (lambda r: sum(((T(d)*f*(1 + r.uniform(-.0025, .0025)) + r.random()) % 1)*2 - 1 for _ in range(4)))(np.random.default_rng(seed))
    bow = lambda f, seed: filt(string(f, seed), f*.8, f*4.5)*np.sin(np.pi*np.clip(t/d, 0, 1))**1.5
    x = mix(d, (.05, bell(5.9, 146.8, .60)), (1.45, bell(4.5, 220., .52)), (2.9, bell(3.1, 293.7, .50))); s = np.stack([bow(73.4, 1 + c)*.030 + bow(110., 3 + c)*.024 + bow(146.8, 5 + c)*.018 for c in (0, 1)], 1); s += filt(np.stack([noise(d), noise(d)], 1), 1500, 5000)*(np.sin(np.pi*t/d)**2)[:, None]*.004
    save('rest', verb((x[:, None] + s)*np.clip((d - t)/1.4, 0, 1)[:, None], 2.6, .32, 3200)[:len(t)], .55)
    d = .8; t = T(d); save('gate', verb(mix(d, (0, brass(d, 880, 4.2)*.8), (.07, brass(d - .07, 1174.7, 4.0)*.65), (0, filt(noise(.02), 4000, 12000)*env(.02, .0004, .015, 3)*.10))*np.clip((d - t)/.25, 0, 1), 1.0, .24)[:len(t)], .5)
    for i, k in enumerate((1., .88, 1.13)):
        d = .6; x = [(0, wood(.34, 92*k, 13, 60 + i)*1.0), (.014 + .006*i, wood(.30, 131*k, 16, 70 + i)*.8), (0, thump(.34, 140*k, 52)*.9), (0, filt(noise(.07), 400, 2600)*env(.07, .0006, .06, 3)*.45)]
        x += [(.03 + j*.046 + R.uniform(-.008, .008), brass(.16, R.choice((587.3, 880., 1174.7, 1480.))*R.uniform(.985, 1.015), 24)*(.24 - .024*j)) for j in range(8)]; save(f'bump{i + 1}', mix(d, *x), .75)
    d = 1.6; t = T(d); x = []
    for i, (at, f) in enumerate(((0, 293.7), (.17, 440.), (.34, 587.3), (.52, 740.))): x += [(at, wood(.3, f, 15, 80 + i)*.45), (at + .004, brass(d - at - .004, f*2, 3.4 if i < 3 else 2.2)*(.30 + .07*i)), (at, brass(d - at, f, 4)*.22)]
    save('crown', verb(mix(d, *x)*np.clip((d - t)/.5, 0, 1), 1.4, .28)[:len(t)], .55); R = keep

def chariot():
    """Horses of fire at a canter, eight seconds: three beats and a breath on golden rails, two horses never quite in step, wheels that hum in D and A, and
    over it fire, soft as a sail. `go` is the breath in which it catches, `low` the sigh in which it sinks, `hit` somebody who was in its way."""
    global R; keep, R = R, np.random.default_rng(116); d = 8.; n = 14
    def make(l):
        t = T(l); f = lambda q: round(q*d)/d; spin = .82 + .18*np.sin(TAU*f(9)*t)
        hum = sum(np.sin(TAU*f(q)*t + p + .5*np.sin(TAU*f(q*2)*t))*a*(.8 + .2*np.sin(TAU*m/d*t + p)) for q, a, p, m in ((73.4, .8, 0, 1), (110., .8, 1.1, 2), (146.8, .55, 2.3, 3), (220., .30, .4, 2), (440., .06, 1.9, 5)))*spin
        fire = filt(noise(l), 2200, 7000)*wobble(l, 7, .7)*.16 + filt(noise(l), 180, 900)*wobble(l, 3, .5)*.34; x = hum*.17 + fire
        for i in range(int(l*n/d) + 1):
            for h, late, loud in ((0, 0., 1.), (1, .09, .5)):   # the second horse
                for at, k, g in ((0., 1., .8), (.27, .86, .75), (.30, 1.12, .6), (.55, .94, 1.)):   # hind foot, two together, the leading one
                    b = (i + at + late)*d/n + R.uniform(-.006, .006); g *= loud*R.uniform(.85, 1.1)
                    if 0 <= b < l - .3: x = x + mix(l, (b, wood(.16, 520*k*(1 + .06*h), 40, 3 + h)*.34*g), (b, thump(.17, 150*k, 52, 7)*.75*g))
        return x
    save('chariot', ring(d, 1., make), .7, 3, None)
    def breath(l, f0, f1, catch, dark):   # a tone that glides inside a gust, as a flame does when one blows on it
        t = T(l)/l; u = np.clip((t - .10)/.62, 0, 1); u = u*u*(3 - 2*u); p = np.cumsum(f0*(f1/f0)**u)/SR; g = np.clip(t/catch, 0, 1)**1.6*np.clip((1 - t)/(1 - catch), 0, 1)**1.7
        tone = sum(np.sin(TAU*p*k + k)*a for k, a in ((1, 1.), (2, .5), (3, .22), (4, .1)))*wobble(l, 13, .4); spark = filt(noise(l)*(R.random(len(t)) < .004), 1800, 7500)*np.clip(t*4, 0, 1)
        return (filt(noise(l), 130, dark)*1.0 + filt(noise(l), dark, dark*3.2)*.42*wobble(l, 16, .7) + tone*.34 + spark*2.2)*g
    save('chariot_go', verb(breath(1.2, 146.8, 220., .34, 900), 1.2, .22, 5200)[:int(1.2*SR)], .68)
    save('chariot_low', verb(breath(1.5, 220., 146.8, .14, 620)*np.exp(-T(1.5)*.9), 1.4, .25, 3600)[:int(1.5*SR)], .42)
    save('chariot_hit', verb(mix(1.0, (0, thump(.4, 190, 55, 7)*.9), (.01, breath(.8, 220., 440., .10, 1100)*.9), (.02, wood(.2, 430, 30, 9)*.4)), 1.1, .25, 5200)[:int(1.1*SR)], .72); R = keep

def visions():   # what one hears in a vision, each as long as it lasts (`Data.VISIONS.time`), all in D as the music is
    global R; keep, R = R, np.random.default_rng(37)
    def swell(d, a, b): t = T(d); return np.sin(np.pi*.5*np.clip(t/a, 0, 1))**2*np.sin(np.pi*.5*np.clip((d - t)/b, 0, 1))**2
    def choir_(d, notes, a, b): return sum(voice(f, d, k)*(.8 if k else 1.) for k, f in enumerate(notes))*swell(d, a, b)/len(notes)
    def drone(d, f, a, b): t = T(d); return (np.sin(TAU*f*t) + .5*np.sin(TAU*f*1.002*t + 1) + .35*np.sin(TAU*f*2*t + 2) + .15*np.sin(TAU*f*3.003*t))*swell(d, a, b)
    # bones: a shaking (verse 7) that thickens, bone to his bone, breath, and the feet of a host
    d = 12.; hits = []
    for k in range(230): at = R.beta(2.2, 2.0)*5.2 + 1.0; hits.append((at, wood(.22, R.choice([293.7, 440, 587.3, 880, 1174.7])*R.uniform(.98, 1.02), R.uniform(38, 70), k)*R.uniform(.10, .42)*(.5 + .5*np.sin(np.pi*(at - 1)/5.2))))
    feet = [(8.5 + k*.561, mix(.5, *[(R.uniform(0, .07), thump(.3, 95, 40)*.30 + filt(noise(.3), 300, 2200)*env(.3, .002, .12)*.10) for _ in range(5)])) for k in range(6)]
    save('vision_bones', verb(mix(d, *hits, (0, drone(d, 73.4, 3, 2)*.22), (4.6, breathe(4.4, 240, 1500, .6)*.55), (5.6, choir_(6.2, (146.8, 220, 293.7, 440), 2.4, 2.2)*.62), *feet), 3.2, .35, 4200), .62)
    # wheels: rims that ring as they turn one within the other, and the beam that comes down
    d = 11.; t = T(d); turn = sum(np.sin(TAU*f*t + 1.5*np.sin(TAU*r*t))*(.5 + .5*np.sin(TAU*r*t + p))*g for f, r, p, g in ((293.7, .31, 0, .30), (440, .43, 2, .22), (587.3, .62, 1, .14), (880, .81, 3, .07), (146.8, .20, 1, .34)))*swell(d, 1.8, 1.8)
    save('vision_wheels', verb(mix(d, (0, turn), (0, filt(noise(d), 200, 900)*(.5 + .5*np.sin(TAU*.62*t))*swell(d, 2, 2)*.16), *[(1.2 + k*1.01, brass(2.2, f, 2.2)*.16) for k, f in enumerate((587.3, 880, 740, 1174.7, 880, 587.3, 740, 880))], (3.6, choir_(6.6, (293.7, 370, 440, 587.3), 1.2, 2.4)*.55), (5.1, mix(2., (0, wood(.5, 220, 18, 5)*.5), (.25, wood(.5, 293.7, 18, 6)*.4), (.5, wood(.5, 246.9, 18, 7)*.4)))), 3.6, .42, 5200), .55)
    # statue: a low brass pride, the stone, and all of it comes down and is wind
    d = 12.; fall = [(5.7 + .9*R.random()**.6*1.9, mix(.7, (0, thump(.6, R.uniform(80, 150), 36)*R.uniform(.25, .7)), (0, metal(.6, R.choice([146.8, 220, 293.7]), 6, 9, k)*R.uniform(.05, .22)), (0, filt(noise(.5), 200, 2600)*env(.5, .002, .4)*R.uniform(.1, .35)))) for k in range(34)]
    pride = sat((drone(6., 73.4, 2.2, .5) + .7*drone(6., 110, 2.6, .5) + .4*drone(6., 146.8, 3, .5))*1.1); whistle = filt(noise(1.15), 500, 1500)*(T(1.15)/1.15)**2*.5
    save('vision_statue', verb(mix(d, (0, pride*.42), (3.85, whistle), (5.0, thump(1.4, 120, 30, 5)*1.3), (5.0, filt(noise(.9), 150, 3000)*env(.9, .001, .8, 3)*.8), *fall, (6.6, breathe(5.2, 260, 1500, .35)*.75), (7.6, choir_(4.2, (146.8, 220, 293.7), 1.5, 2.2)*.40)), 3.2, .32, 3800), .72)
    # writing: a finger on plaister in an empty hall
    d = 10.; t = T(d); busy = np.zeros(len(t))
    for a, b in ((1.8, 4.0), (4.5, 7.3)): m = (t > a) & (t < b); busy[m] = np.abs(np.sin(TAU*1.43*(t[m] - a)))**.6*np.minimum(1, np.minimum(t[m] - a, b - t[m])*8)
    save('vision_writing', verb(mix(d, (0, filt(noise(d), 900, 3600)*busy*.22 + filt(noise(d), 180, 520)*busy*.20), (0, drone(d, 73.4, 2, 2)*.20 + drone(d, 77.8, 5, 2)*.05), (.6, choir_(3., (293.7, 349.2), 1.2, 1.4)*.20), *[(a, brass(2.4, f, 1.8)*.22) for a, f in ((4.0, 293.7), (7.3, 220), (7.32, 146.8))]), 4.2, .5, 3000), .5)
    # ladder: strings that climb, step on step, to an open fifth
    d = 11.; scale = [146.8, 185, 220, 246.9, 293.7, 370, 440, 493.9, 587.3, 740, 880, 987.8, 1174.7, 1480, 1760]
    def string(f): return sum(np.sin(TAU*f*k*T(2.6)*(1 + .0002*k*k))*np.exp(-T(2.6)*(1.6 + .7*k))/k**1.2 for k in range(1, 7))*np.minimum(T(2.6)/.002, 1)
    climb = [(.4 + k*.27, string(scale[min(len(scale) - 1, (k % 5) + k//5*2)])*(.16 + .004*k)) for k in range(32)]
    save('vision_ladder', verb(mix(d, *climb, (2.2, choir_(8.4, (293.7, 440, 587.3, 740), 3, 2.6)*.62), (0, drone(d, 146.8, 3, 2.6)*.14), (3.4, breathe(1.6, 400, 1700)*.12), (5.6, breathe(1.6, 400, 1700)*.12)), 3.6, .42, 5600), .55)
    save('vision_gift', verb(mix(2.6, *[(k*.07, brass(2., f, 2.4)*.3) for k, f in enumerate((587.3, 740, 880, 1174.7))], (0, choir_(2.2, (293.7, 440), .5, 1.4)*.4)), 2.2, .35, 5200), .5); R = keep

def round_(d, *parts):   # like mix, but what goes on beyond the end begins again at the start
    n = int(d*SR); o = np.zeros(n)
    for at, x in parts: np.add.at(o, (np.arange(len(x)) + int(at*SR)) % n, x)
    return o
def nave(x, d, wet, dark): y = verb(np.concatenate([x, x]), d, wet, dark).mean(1); return y[len(x):2*len(x)]   # the echo of a loop, the end of which is heard in its beginning
def choir():
    """The multitude at dusk, thirty-two seconds: eight voices on "oo", two notes at a time, B and F sharp, then G and D, and round again. Every voice comes in when it is ready and takes its breath at a time of its own, so
    nobody hears where a chord begins. They are many and far from each other, so it is soft and wide, and nothing in it is a word."""
    global R; keep, R = R, np.random.default_rng(118); L = []
    for i, two in enumerate(((246.9, 370.), (196., 293.7))*2):
        for k in range(8):
            f = two[k % 2]*(.5 if k in (4, 6) and two[k % 2] > 280 else 1); late, l = R.uniform(-.9, .5), R.uniform(8.6, 9.8); t = T(l); g = np.sin(np.pi*.5*np.clip(t/R.uniform(1.3, 2.2), 0, 1))**2*np.sin(np.pi*.5*np.clip((l - t)/R.uniform(1.5, 2.4), 0, 1))**2
            x = voice(f*(1 + R.uniform(-.0025, .0025)), l, i*8 + k, (335, 740, 2350)); L.append(((i*8 + late) % 32, (x/np.sqrt((x**2).mean())*(1 - .22*wobble(l, .7)) + .10*filt(noise(l), 400, 1500))*g*(.62 if f < 200 else 1.)))
    save('choir', nave(filt(filt(round_(32, *L), 110), None, 2600), 2.6, .42, 2400), .6, 3, None); R = keep
def murmur():
    """Many people near a shrine, twelve seconds: voices low in the throat, broken off before a word comes of them, and now and then bare feet on the grass."""
    global R; keep, R = R, np.random.default_rng(119); L = []
    for who in range(9):
        low = R.uniform(98, 205); at = R.uniform(0, 2)
        while at < 12:
            for _ in range(R.integers(2, 6)):   # so many syllables, then the other one has a turn
                l = R.uniform(.10, .24); t = T(l); vow = [(330, 800), (430, 900), (520, 1050), (300, 1100)][R.integers(4)]; x = voice(low*R.uniform(.90, 1.14), l, who + int(at*50), (*vow, 2300)); L.append((at % 12, x/np.sqrt((x**2).mean())*np.sin(np.pi*t/l)**1.4*R.uniform(.35, 1.)*(.5 + .5*(who % 3 == 0)))); at += l*R.uniform(.75, 1.25)
            at += R.uniform(.7, 2.6)
    for i in range(26): l = .16; t = T(l); L.append((R.uniform(0, 12), (filt(noise(l), 90, 420)*np.exp(-t*38)*2.4 + filt(noise(l), 900, 3200)*np.exp(-t*60)*.35)*np.clip(t/.008, 0, 1)*R.uniform(.4, 1.)))
    save('murmur', nave(filt(filt(round_(12, *L), 85), None, 1300), .9, .30, 1500), .5, 3, None); R = keep

def plagues():
    """Frogs that call each other in D and A, dry wings by the thousand, and four omens, each over one low bell in D."""
    global R; keep, R = R, np.random.default_rng(77); smooth = lambda x: x*x*(3 - 2*x)
    def reed(f, d, rate, seed=0):   # one croak: a reed in a full throat, let go in soft pulses
        t = T(d); g = np.random.default_rng(seed); p = np.cumsum(f*(1 + .10*np.clip(t/.05, 0, 1) - .13*t/d))/SR; x = sum(np.sin(TAU*p*k + .4*k)*a for k, a in ((1, 1.), (2, .55), (3, .62), (4, .28), (5, .30), (6, .10), (7, .10)))
        beat = np.cumsum(rate*(1 - .25*t/d))/SR; return filt(x*(.22 + .78*np.clip(np.sin(TAU*beat), 0, 1)**.8), 90, 1700)*np.clip(t/.02, 0, 1)*np.clip((d - t)/(d*.45), 0, 1)**1.3*g.uniform(.9, 1.)
    croaks = lambda i: [mix(.50, (0, reed(146.8, .40, 27, 1))), mix(.52, (0, reed(146.8, .15, 30, 2)*.8), (.17, reed(220., .30, 34, 3))), mix(.46, (0, reed(110., .36, 24, 4)))][i]
    for i in range(3): save('croak%d' % (i + 1), verb(filt(croaks(i), 80, 2600), .5, .14, 2600)[:int(.7*SR)], (.55, .50, .55)[i])
    d = 8.
    def wings_(l):   # crowds of wings, each crowd a dry rustle at a beat of its own, that near and go
        t = T(l); x = np.zeros((len(t), 2))
        for i, (beat, lo, hi, a) in enumerate(((19, 900, 2600, .8), (23, 1500, 4200, .8), (27, 2200, 5600, .55), (31, 1200, 3400, .6), (38, 2800, 6400, .30))):
            f = round(beat*d)/d; n = noise(l); g = (.45 + .55*(.5 + .5*np.sin(TAU*f*t + 2.2*np.sin(TAU*(1 + i % 3)/d*t + i)))**1.6)*(.62 + .38*np.sin(TAU*(1 + i % 2)/d*t + i*1.9)); y = filt(n, lo, hi)*g*a
            x[:, 0] += y*(.5 + .4*np.sin(i*2.1)); x[:, 1] += y*(.5 - .4*np.sin(i*2.1))
        hum = sum(np.sin(TAU*round(q*d)/d*t + q)*a for q, a in ((146.8, .10), (220., .08), (293.7, .05)))*(.7 + .3*np.sin(TAU/d*t)); return x*.9 + (filt(noise(l), 220, 700)*.35*(.7 + .3*np.sin(TAU*2/d*t)) + hum)[:, None]
    save('locusts', ring(d, 1., lambda l: filt(wings_(l), None, 5200)), .45, 3, None)
    def omen(n, x, wet, peak):   # 4 s: the bell, and what is coming
        d = 4.; t = T(d); bell = sum(np.sin(TAU*f*t + i)*a*np.exp(-t*q)*(1 + .2*np.sin(TAU*(.7 + .5*i)*t)) for i, (f, a, q) in enumerate(((73.4, 1., .75), (146.8, .62, .95), (174.6, .20, 1.3), (220., .30, 1.5), (293.7, .22, 2.0), (404., .10, 3.2))))*np.minimum(t/.006, 1) + mix(d, (0, thump(.35, 130, 70, 6)*.5))
        save(n, verb(bell*.48 + x, 2.6, wet, 3400)[:int(d*SR)]*np.clip((d - t)/.9, 0, 1)[:, None]**1.4, peak)
    far = np.zeros(int(4*SR)); r = np.random.default_rng(5)
    for k in range(16): at = .55 + 2.9*(k/16)**.85 + r.uniform(-.06, .06); y = croaks(int(r.integers(3))); at = min(at, 3.4); far += mix(4., (at, y*r.uniform(.25, .6)*(.5 + .5*k/16)))[:len(far)]
    omen('omen_frogs', filt(far, 100, 1500)*1.5, .42, .62)
    t = T(4.); up = smooth(np.clip((t - .25)/2.9, 0, 1)); f = 13 + 20*up; whirr = (filt(noise(4.), 700, 2400)*(1 - .5*up) + filt(noise(4.), 2000, 5600)*up*.9)*(.35 + .65*(.5 + .5*np.sin(TAU*np.cumsum(f)/SR))**1.5); tone = sum(np.sin(TAU*np.cumsum(k*(110 + 110*up))/SR)*a for k, a in ((1, .30), (2, .16), (3, .07)))
    omen('omen_locusts', (whirr*1.1 + tone)*up**1.2*np.clip((4 - t)/.8, 0, 1)*.8, .28, .62)
    u = np.clip(t/3.3, 0, 1); gust = sum(filt(noise(4.), a, b)*np.clip(1 - np.abs(u - c)/.36, 0, 1)**1.5*g for a, b, c, g in ((500, 2200, .10, .9), (220, 1000, .32, .9), (110, 480, .58, 1.)))   # it loses its breath from above
    omen('omen_darkness', gust*(1 - u)**.8*1.5 + sum(np.sin(TAU*np.cumsum(q*(1 - .06*u))/SR)*a for q, a in ((146.8, .12), (220., .07)))*(1 - u), .34, .62)
    drops = np.zeros(int(4*SR)); at = .35; gap = .10
    while at < 3.3: k = (at - .35)/2.95; drops += mix(4., (at, drop(620*(1 - .62*k)*r.uniform(.85, 1.15), .10 + .16*k)*(.5 + .5*k)))[:len(drops)]; at += gap; gap *= 1.13   # ever fewer, lower, and slower to close
    run = filt(noise(4.), 500, 2200)*(1 - u)**2*wobble(4., 11, .7)*.7 + filt(noise(4.), 110, 520)*np.sin(np.pi*u)*wobble(4., 4, .7)*.7
    omen('omen_blood', drops*1.0 + run*1.3, .26, .62); R = keep

def stirs():
    """What hands do about the plagues: locusts struck off a stalk, and a wick that takes fire."""
    r = np.random.default_rng(78); d = .75; t = T(d); beat = .35 + .65*(.5 + .5*np.sin(TAU*np.cumsum(31 - 9*t/d)/SR))**1.6
    x = sum(filt(r.standard_normal(len(t)), a, b)*g for a, b, g in ((700, 2400, .8), (1900, 5200, .7)))*beat*np.clip(t/.05, 0, 1)*np.clip((d - t)/.6, 0, 1)**1.5 + np.sin(TAU*np.cumsum(165 + 40*np.exp(-t*8))/SR)*.10*np.exp(-t*5); save('whirr', verb(x, .6, .12, 4200)[:int(d*SR)], .55)
    d = .9; t = T(d); g = r.standard_normal(len(t)); puff = filt(g, 160, 900)*np.clip(t/.05, 0, 1)*np.exp(-t*6.5) + filt(g, 900, 3200)*.35*np.clip(t/.02, 0, 1)*np.exp(-t*13); burn = filt(r.standard_normal(len(t)), 90, 420)*np.clip(t/.25, 0, 1)*np.exp(-t*3.2)*.45*(.7 + .3*np.sin(TAU*9*t)); save('kindle', verb(puff + burn, .7, .16, 3000)[:int(d*SR)], .55)

def flood():
    """The rain that ends a garden. Outside: thousands of drops on leaves and on the water, near and far, in slow gusts. In the hold: the same on a roof of wood, as a low drumming, with water
    along the hull, timbers that creak and a few drops through a seam. A door as heavy as a house, thunder behind the mountains, and the dove: wings that come in and settle, then a soft call in D."""
    global R; keep, R = R, np.random.default_rng(6011); d = 20.
    def drops(n, per, lo, hi, a, long=.05):   # single drops, each a short ring at a height of its own
        x = np.zeros(int(n*SR)); m = int(n*per); at = R.integers(0, int((n - long)*SR), m); f = np.exp(R.uniform(np.log(lo), np.log(hi), m)); g = R.random(m)**2.5*a; t = T(long)
        for i in range(m): x[at[i]:at[i] + len(t)] += np.sin(TAU*f[i]*t*(1 + t*2.5))*np.exp(-t/long*7)*np.minimum(t/.0008, 1)*g[i]
        return x
    def gust(n, hz, k):   # has come round when the loop has
        t = T(n); a, b = R.uniform(0, 6, 2); return 1 - k + k*(.5 + .5*np.sin(TAU*round(hz*d)/d*t + a))*(.5 + .5*np.sin(TAU*round(hz*2.3*d)/d*t + b))
    def outside(n):
        far = filt(noise(n), 500, 5200)
        return np.stack([(filt(noise(n), 650, 6500)*.62 + far*.38)*gust(n, .1, .35) + filt(noise(n), 160, 620)*.42*gust(n, .15, .5) + filt(noise(n), 5200, 11000)*.16*gust(n, .2, .6) + drops(n, 95, 900, 3800, .85) + drops(n, 14, 420, 1100, .7, .09) for _ in (0, 1)], 1)
    save('rain', ring(d, 2.5, outside), .5, 3, None)
    def creak(l, f, up):   # wood that sticks and slips: a row of small knocks that quickens and slows, heard through the boards
        t = T(l); p = np.cumsum(f*(1 + up*np.sin(np.pi*t/l*1.3))*(1 + .10*wobble(l, 7)))/SR; tick = (np.diff(np.floor(p), prepend=0) > 0)*(.6 + .4*R.random(len(t)))
        return (filt(tick, 170, 330) + filt(tick, 460, 640)*.7 + filt(tick, 1050, 1300)*.25)*np.sin(np.pi*t/l)**1.2*16
    def inside(n):
        t = T(n); swell = .5 - .5*np.cos(TAU*3/d*t); x = np.stack([(filt(noise(n), 110, 520)*1.05 + filt(noise(n), 520, 1500)*.26)*gust(n, .1, .35) + drops(n, 70, 190, 620, .6, .07) for _ in (0, 1)], 1)
        hull = filt(noise(n), 60, 260)*(.25 + .75*swell**2) + filt(noise(n), 260, 900)*.16*swell**3 + sum(np.sin(TAU*round(f*d)/d*t + p)*a for f, a, p in ((36.7, .10, 0), (55., .07, 1.), (73.4, .05, 2.)))*(.4 + .6*swell); x += hull[:, None]
        put = lambda at, y, side: mix(n, (at, y))[:, None]*np.array([1 - side, side])
        for i, (at, l, f, up, a, side) in enumerate(((3.1, 1.5, 34, .8, .55, .3), (6.0, .9, 52, .5, .34, .75), (8.7, 1.9, 27, .9, .62, .6), (12.4, 1.1, 44, .6, .38, .2), (15.3, 1.7, 31, 1., .55, .5), (18.3, .8, 58, .4, .28, .85))): x += put(at, creak(l, f, up)*a, side) + put(at + l*.8, wood(.4, 146.8 if i % 2 else 110., 12, 40 + i)*a*.35, side)
        for i in range(6): x += put(3. + i*2.9 + R.uniform(0, 1.6), drop((587.3, 880., 440.)[i % 3], .16)*.20, R.uniform(.2, .8))
        return x
    save('rain_wood', ring(d, 2.5, inside), .5, 3, None)
    l = 3.; swing = creak(1.35, 30, 1.1)*.9 + breathe(1.35, 120, 700, .8)*.45   # it swings on its hinges, falls to in a hollow hull in D, and the bar drops
    body = thump(1.0, 150, 36.7, 7); boom = mix(2.2, (0, body*.75 + filt(sat(body*3), 130, 650)*.55), (0, wood(.9, 73.4, 6.5, 81)*.8), (.012, wood(.7, 146.8, 8, 82)*.75), (.03, wood(.5, 220., 11, 83)*.55), (0, filt(noise(.10), 300, 2600)*env(.10, .0008, .09, 3)*.6), (0, sum(np.sin(TAU*f*T(2.2))*np.exp(-T(2.2)*q)*a for f, q, a in ((36.7, 1.5, .18), (73.4, 1.9, .26), (110., 2.4, .20)))))
    bar = mix(.8, (0, wood(.3, 293.7, 22, 84)*.5), (.11, wood(.5, 146.8, 12, 85)*.9), (.11, thump(.4, 150, 60)*.6), (.13, brass(.6, 440, 6)*.08)); save('ark_door', verb(mix(l, (0, swing), (1.18, boom), (1.92, bar)), 1.9, .30, 1700)[:int(l*SR)]*np.clip((l - T(l))/.5, 0, 1)[:, None], .82)
    l = 6.; t = T(l); roll = np.clip(t/.9, 0, 1)**1.6*np.clip((l - t)/3.6, 0, 1)**1.5*(.45 + .55*wobble(l, 2.6)); save('thunder', verb(np.stack([sat(filt(noise(l), 32, 120)*roll*2.4, 1.1) + filt(noise(l), 120, 420)*roll**1.5*.75*wobble(l, 7, .6) + filt(noise(l), 380, 900)*roll**2*.30*wobble(l, 9, .7) for _ in (0, 1)], 1), 3.5, .45, 1100)[:len(t)]*np.clip((l - t)/1.2, 0, 1)[:, None], .7)
    beat = lambda k: filt(noise(.16), 260*k, 1500*k)*env(.16, .035, None, 2.2) + filt(noise(.16), 1800, 6000)*env(.16, .05, None, 2.6)*.30
    def coo(l, f, a): t = T(l); p = np.cumsum(f*(1 + .10*np.sin(np.pi*t/l)**2))/SR; return (np.sin(TAU*p) + .22*np.sin(TAU*p*2 + .6) + .06*np.sin(TAU*p*3))*(1 + .10*np.sin(TAU*21*t))*np.sin(np.pi*t/l)**1.2*a + breathe(l, 400, 1300, .4)*.05*a
    l = 3.2; x = mix(2.7, *[(i*.115 + .006*i*(i - 1), beat(1 + .05*(i % 2))*(.34 + .07*i if i < 6 else .76 - .16*(i - 6))) for i in range(9)], (1.40, breathe(.35, 700, 3600, .25)*.22), (1.70, coo(.26, 440, .55)), (2.0, coo(.62, 587.3, .9))); save('dove_leaf', verb(x, 2.2, .30, 3400)[:int(l*SR)]*np.clip((l - T(l))/.4, 0, 1)[:, None], .42); R = keep
def cord():
    """Riding along the scarlet cord, four seconds in a circle: hands and a leather strap run over its strands, thirty a second, the cord sings under it in D and A, and air goes by. The game plays it faster the
    faster one rides. `take` is the moment one catches hold, or goes over a post: leather claps round it, the cord gives and twangs, and the golden ring answers."""
    global R; keep, R = R, np.random.default_rng(140); d = 4.
    def ride(l):
        t = T(l); f = lambda q: round(q*d)/d; lay = f(30)*t + .25*np.sin(TAU*f(.5)*t) + .12*np.sin(TAU*f(1.25)*t + 1); tick = np.exp(-((lay % 1)/.16)**2) + .6*np.exp(-(((lay + .42) % 1)/.13)**2)
        rub = filt(noise(l), 900, 3600)*tick*.55 + filt(noise(l), 260, 900)*tick*.75 + filt(noise(l), 2600, 8000)*.10*wobble(l, 5, .6)
        hum = sum(np.sin(TAU*f(q)*t + p + .35*np.sin(TAU*f(30)*t))*a*(.75 + .25*np.sin(TAU*m/d*t + p)) for q, a, p, m in ((146.8, .7, 0, 1), (220., .55, 1.3, 2), (293.7, .30, 2.1, 3), (440., .12, .6, 2)))
        return rub + hum*.20 + filt(noise(l), 300, 1500)*.18*wobble(l, 2, .5)
    save('cord', ring(d, .8, ride), .55, 3, None)
    t = T(.9); f = 146.8*(1 + .5*np.exp(-t*16)); p = np.cumsum(f)/SR; twang = sum(np.sin(TAU*p*k + k)*np.exp(-t*(5 + 2.6*k))/k**.9 for k in range(1, 9))*np.clip(t/.002, 0, 1)
    save('cord_take', verb(mix(1.0, (0, filt(noise(.07), 700, 4200)*env(.07, .001, .06, 3)*.55), (0, thump(.16, 190, 80)*.45), (.012, filt(twang, 110)*.42), (.05, brass(.8, 1174.7, 5.5)*.07), (.05, brass(.8, 880., 5.)*.05)), 1.2, .18, 4200)[:int(1.1*SR)], .6); R = keep

def farm():
    """A handful of corn cut and laid over the arm, cups that meet over bread, and bees: eight seconds in a circle, some near and some far, each on a note of its own round A."""
    global R; keep, R = R, np.random.default_rng(90)
    for i in range(2):
        d = .8; k = 1 + .14*i; cut = lambda l: filt(noise(l), 1500*k, 7000)*env(l, .05, None, 2.2)*wobble(l, 60, .75)
        save(f'reap{i+1}', mix(d, (0, cut(.30)), (.15, cut(.40)*.7), (.02, filt(noise(.4), 350, 1300)*env(.4, .06, None, 2.)*.5), (.10, wood(.10, 760*k, 70, 31 + i)*.35)), .45)
    ting = lambda f, a: brass(1.3, f, 4.2)*a + filt(noise(1.3), 2500, 7000)*env(1.3, .001, .04, 3)*a*.5
    save('feast', verb(mix(2.2, (0, ting(1174.7, .5)), (.035, ting(880., .4)), (.26, ting(1318.5, .28)), (.05, wood(.25, 220, 26, 41)*.5), (.45, wood(.25, 185, 26, 42)*.3), *[(.62 + i*.085, drop(520 + 45*i, .10)*.22) for i in range(6)]), 1.4, .22, 5200)[:int(2.2*SR)], .55)
    d = 8.
    def swarm(l):
        t = T(l); x = np.zeros((len(t), 2))
        for i in range(9):
            f = round(R.uniform(205, 262)*d)/d; m = R.integers(1, 4); p = R.uniform(0, 6, 3); a = TAU*f*t + 5*np.sin(TAU*m/d*t + p[0]) + 1.6*np.sin(TAU*(m + 3)/d*t + p[1]); g = (.25 + .75*(.5 + .5*np.sin(TAU*m/d*t + p[2]))**2)*R.uniform(.4, 1)
            x += (sum(np.sin(a*k)/k**1.15 for k in range(1, 9))*g)[:, None]*np.array([1 - i/8, i/8])**.5
        return filt(x, 160, 2600)
    save('bees', ring(d, 1., swarm), .5, 3, None); R = keep

def birds():
    """Small birds in the trees, half a minute in a circle. Five of them, each with a phrase of its own that it varies, near and far, with rests between. The game plays it by day and lets it fall silent before a storm."""
    r = np.random.default_rng(327); d = 30.; n = int(d*SR); x = np.zeros((n, 2))
    def note(l, f0, f1, bend=0., trill=0., deep=0.):   # a whistle that glides from f0 to f1, over an arch, with a trill in it
        t = T(l); u = t/l; f = f0*(f1/f0)**u*(1 + bend*np.sin(np.pi*u))*(1 + deep*np.sin(TAU*trill*t)); p = np.cumsum(f)/SR
        return (np.sin(TAU*p) + .10*np.sin(TAU*p*2 + .5))*np.sin(np.pi*u**.7)**1.4
    songs = [   # at, length, from, to, arch, trill, its depth, loudness: written round D and A, far up
        [(0, .10, 3520, 3960, .05, 0, 0, .7), (.15, .10, 3960, 3520, .04, 0, 0, .8), (.31, .34, 3136, 2960, .03, 26, .05, 1.)],
        [(i*.115, .075, 4700, 3700, .08, 0, 0, .5 + .08*i) for i in range(6)],
        [(0, .24, 2349, 2640, .02, 0, 0, .9), (.30, .38, 2640, 2349, .03, 0, 0, 1.)],
        [(0, .16, 2960, 3520, .06, 0, 0, .8), (.20, .07, 4400, 4100, 0, 0, 0, .6), (.29, .07, 4400, 4100, 0, 0, 0, .6), (.40, .50, 3136, 3000, .02, 34, .07, .9)],
        [(0, .09, 5000, 4300, .05, 0, 0, .6), (.13, .09, 5000, 4300, .05, 0, 0, .6)]]
    for s, (song, side, loud, rest) in enumerate(zip(songs, (.2, .85, .5, .7, .1), (.9, .45, .8, .55, .4), (6.5, 5.2, 9., 7.5, 3.8))):
        at = r.uniform(.3, rest)
        while at < d - .5:
            up = 2**(r.choice((-2, 0, 0, 0, 2, 3))/12); a = loud*r.uniform(.55, 1.)
            for q, l, f0, f1, bend, trill, deep, g in song[:len(song) if r.random() < .75 else max(1, len(song) - 1)]:
                y = note(l, f0*up, f1*up, bend, trill, deep)*g*a; i = np.arange(len(y)) + int((at + q)*SR); x[i % n, 0] += y*np.sqrt(1 - side); x[i % n, 1] += y*np.sqrt(side)
            at += rest*r.uniform(.6, 1.5)
    y = verb(np.concatenate([x, x]), 1.6, .55, 5200)[n:2*n]   # what rings on from the end is there at the beginning
    save('birds', filt(y, 900, 7500), .5, 3, None)

def arms():
    """Five weapons, four sounds each: it moves, it meets flesh, it meets a guard or a halo, it is drawn or set down. Told apart by weight: the hammer is stone and low air, the great
    sword long, the spear wood and a thin whistle, the sword the bell, the fang bone and the hiss of the serpent it came from. What rings is in D or A."""
    global R; keep, R = R, np.random.default_rng(163)
    def air(d, at, lo, hi, w, top=.55):
        t = T(d); g = np.exp(-((t - at)/w)**2)*(t < at) + np.exp(-((t - at)/(w*1.7))**2)*(t >= at); return filt(noise(d), lo, lo*3.2)*g + filt(noise(d), hi, min(hi*2.4, 16000))*g**3*top
    def blow(d, f0, f1, g=2.6): x = sat(sweep(d, f0, f1, 9)*env(d, .001, None, 3.2)*g); return filt(x, 55) + .5*filt(sat(x*2), 150, 700)
    def burst(d, lo, hi, a=.0005): return filt(noise(d), lo, hi)*env(d, a, d*.7, 3)
    def tear(d, lo=700, hi=5200): t = T(d); return filt(noise(d)*(R.random(len(t)) < .16*np.exp(-t*9)), lo, hi)*2.4
    def slide(d, lo, hi, p=2): return filt(noise(d), lo, hi)*np.clip(T(d)/(d*.6), 0, 1)**p*env(d, d*.5)
    def stone(d): return mix(d, (0, burst(.05, 900, 3800)*1.2), (.012, tear(d*.8, 300, 2600)*.9))   # chips that fly
    def out(n, x, peak): x = x*np.clip((len(x) - np.arange(len(x)))/(SR*.02), 0, 1); save(n, x, peak)
    out('sword_swing', air(.42, .14, 480, 2500, .055), .52)
    out('sword_hit', mix(.7, (0, blow(.4, 270, 62)), (0, burst(.09, 700, 5200)*1.4), (.004, tear(.35)*1.2), (.03, breathe(.6, 260, 1500, .15)*.7)), .78)
    out('sword_block', mix(.8, (0, blow(.3, 230, 70)*.55), (0, burst(.08, 2200, 9000)*1.1), (0, metal(.7, 587.3, 8, 8, 4)*.7), (.018, metal(.4, 1174.7, 5, 17, 9)*.3)), .68)
    out('sword_draw', slide(.65, 2600, 9000) + metal(.65, 2349.3, 5, 7, 8)*np.clip(T(.65)/.3, 0, 1)**3*.4, .38)
    out('gideon_swing', mix(.8, (0, air(.8, .32, 190, 1300, .12)), (0, brass(.8, 146.8, 3)*np.exp(-((T(.8) - .33)/.12)**2)*.22)), .55)
    out('gideon_hit', mix(1.0, (0, blow(.6, 190, 42, 3.2)*1.2), (0, burst(.12, 500, 4200)*1.4), (.006, tear(.5, 500, 4000)*1.3), (.04, breathe(.8, 180, 1100, .15)*.8)), .74)
    out('gideon_block', mix(1.4, (0, blow(.4, 180, 55)*.7), (0, burst(.1, 1600, 8000)), (0, metal(1.3, 293.7, 9, 4.5, 21)*.75), (.02, brass(1.2, 440, 3.5)*.18)), .58)
    out('gideon_draw', mix(1.1, (0, slide(.85, 1500, 6500)), (.1, metal(.9, 1174.7, 6, 4, 23)*np.clip(T(.9)/.4, 0, 1)**2*.35), (.8, thump(.2, 150, 60)*.5)), .4)
    out('abishai_swing', air(.5, .17, 900, 3400, .05, .8) + .12*sweep(.5, 880, 440)*np.exp(-((T(.5) - .18)/.05)**2), .5)
    out('abishai_hit', mix(.6, (0, blow(.22, 340, 90)*.9), (0, burst(.05, 1500, 7000)*1.3), (.01, tear(.25, 900, 6000)), (.02, wood(.3, 146.8, 22, 31)*.6)), .72)
    out('abishai_block', mix(.7, (0, wood(.4, 220, 20, 32)*1.1), (0, burst(.04, 2000, 8000)*.8), (.004, metal(.55, 880, 6, 11, 33)*.45), (.06, wood(.3, 293.7, 34, 34)*.35)), .68)
    out('abishai_draw', mix(.8, (0, slide(.5, 500, 2600, 1)), (.42, wood(.3, 146.8, 24, 35)*.8), (.44, burst(.3, 3000, 9000, .04)*.25)), .38)
    out('breaker_swing', mix(.9, (0, air(.9, .40, 110, 640, .15, .35)), (0, sweep(.9, 146.8, 55)*np.exp(-((T(.9) - .43)/.13)**2)*.45)), .38)
    out('breaker_hit', mix(1.1, (0, thump(.6, 150, 34)*1.3), (0, blow(.5, 160, 38, 3.4)), (0, stone(.7)*1.1), (.05, breathe(.7, 150, 800, .1)*.6)), .6)
    out('breaker_block', mix(1.2, (0, thump(.35, 130, 50)), (0, stone(.6)), (0, metal(1.0, 220, 8, 6, 41)*.55), (.015, brass(.9, 587.3, 6)*.15)), .7)
    out('breaker_draw', mix(.9, (0, slide(.45, 250, 1500, 1)*.8), (.36, thump(.4, 120, 38)), (.37, stone(.35)*.45)), .23)
    out('fang_swing', air(.3, .09, 1500, 5200, .034, .7) + filt(noise(.3), 5200, 9500)*np.exp(-((T(.3) - .11)/.05)**2)*.5, .45)
    out('fang_hit', mix(.45, (0, blow(.2, 420, 110)*.7), (0, burst(.035, 1800, 8000)*1.2), (.006, tear(.2, 1400, 7000)*1.1), (.02, breathe(.3, 2600, 7000, .2)*.5)), .66)
    out('fang_block', mix(.55, (0, wood(.2, 880, 40, 51)*1.0), (0, burst(.03, 3000, 11000)*.8), (.004, metal(.45, 1760, 5, 13, 52)*.4), (.012, wood(.15, 1174.7, 60, 53)*.4)), .6)
    out('fang_draw', mix(.75, (0, breathe(.55, 3200, 9000, .7)*.8), (.30, brass(.45, 1174.7, 7)*.22), (.31, brass(.4, 1760, 9)*.12), (.33, wood(.12, 440, 60, 54)*.35)), .36)
    R = keep

def glory():
    """The sword of light: it comes down as a breath with voices in it, and strikes as a great bell over a drum. And a prayer that is heard: three small bells going up."""
    global R; keep, R = R, np.random.default_rng(77)
    d = .62; t = T(d); up = (t/d)**2.2; tail = np.clip((d - t)/.03, 0, 1)
    save('light_fall', (filt(noise(d), 900, 5200)*up*.8 + sum(np.sin(TAU*f*t*(1 + .12*(1 - t/d)))*g for f, g in ((587.3, .5), (880, .4), (1174.7, .3), (1760, .18)))*up*.5)*tail, .5)
    save('light_strike', verb(mix(2.6, (0, thump(.9, 120, 32)*1.4), (0, filt(noise(.12), 900, 7000)*env(.12, .001, .1, 3)*1.1), (0, metal(2.4, 293.7, 9, 2.6, 71)*.55), (.01, brass(2.3, 587.3, 2.2)*.35), (.02, brass(2.0, 880, 2.6)*.2)), 1.8, .3, 5200).mean(1), .85)
    save('prayed', verb(mix(2.4, (0, brass(1.8, 587.3, 2.4)*.5), (.16, brass(1.8, 880, 2.4)*.45), (.34, brass(1.9, 1174.7, 2.2)*.4)), 2.2, .4, 5200).mean(1), .5); R = keep

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for a in sys.argv[1:] or ['sfx', 'loops']: dict(sfx=sfx, loops=loops, clay=clay, drum=drum, fight=fight, wings=wings, feathers=feathers, crawler=crawler, works=works, brook=brook, bleat=bleat, vesper=vesper, fruit=fruit, silver=silver, tablets=tablets, dye=dye, bone=bone, chariot=chariot, jonah=jonah, sabbath=sabbath, plagues=plagues, stirs=stirs, snap=snap, beasts=beasts, choir=choir, murmur=murmur, flood=flood, cord=cord, steps=steps, birds=birds, arms=arms, glory=glory, visions=visions, farm=farm)[a]()
