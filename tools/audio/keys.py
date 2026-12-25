"""The instruments of the score: a recorded grand piano played softly, two recorded clocks, a music box, voices, strings, a stone nave.
Used by tools/audio/music.py for the game and tools/trailer/verse_score.py for the trailer. PIANO names the folder with the Salamander
Grand Piano recordings (Alexander Holm, CC BY 3.0, github.com/sfzinstruments/SalamanderGrandPiano), layers v2, v5 and v8 are enough."""
import os
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly
SR = 48000; pi2 = 2*np.pi; PIANO = os.environ.get('PIANO', ''); NOTES = {'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def midi(n): return n if isinstance(n, (int, float)) else NOTES[n[0]]+n.count('#')-n[1:].count('b')+12*(int(n[-1])+1)
def hz(n): return 440*2**((midi(n)-69)/12)
def T(d): return np.arange(int(d*SR))/SR
def flt(x, f, kind='low', o=2): return sosfilt(butter(o, f, kind, fs=SR, output='sos'), x, axis=0)
_raw, _note = {}, {}
def _sample(m, v):   # the nearest recorded string, begun where the hammer lands
    if (m, v) not in _raw:
        x, sr = sf.read(f"{PIANO}/{['C','D#','F#','A'][(m%12)//3]}{m//12-1}v{v}.flac", dtype='float32'); e = np.abs(x).max(1); a = max(0, int(np.argmax(e > e.max()*.06))-int(.004*sr)); x = x[a:a+int(11*sr)]; _raw[m, v] = x*(sr/SR if False else 1), sr
    return _raw[m, v]
LOUD = {2: .040, 5: .085, 8: .17}   # what each layer is brought to, so that three recordings make one keyboard
def string(n, vel):
    """One note, 0..1 how firmly. Soft ones are also darker, as with felt between hammer and string."""
    m = midi(n); v = 2 if vel < .34 else (5 if vel < .68 else 8); key = (m, v, round(vel*12))
    if key not in _note:
        s = min(range(24, 106, 3), key=lambda q: abs(q-m)); x, sr = _sample(s, v); k = 2**((m-s)/12)*sr/SR; t = np.arange(0, len(x)-2, k); i = t.astype(int); f = (t-i)[:, None].astype(np.float32); y = x[i]*(1-f)+x[i+1]*f
        ref = np.sqrt((y[:int(.6*SR)]**2).mean())+1e-9; y = y*(LOUD[v]/ref)*(.55+.9*vel); y = flt(y, float(np.clip(1100+5200*vel+hz(m)*1.6, 1500, 12000)), o=1); _note[key] = y.astype(np.float32)
    return _note[key]
def _clock(c=[]):   # clocks.flac: four ticks each of two recorded clocks, half a second apiece, whole and untreated, struck .04 s in
    if not c: x, sr = sf.read(f'{os.path.dirname(os.path.abspath(__file__))}/clocks.flac'); assert sr == SR; c.append(x.reshape(2, 4, SR//2)*0.531)
    return c[0]
MIX = (.36, .36)   # how much of each clock
class Score:
    def __init__(s, d, seed=12): s.d = d; s.N = int(d*SR); s.dry = np.zeros((s.N+SR*12, 2)); s.wet = np.zeros_like(s.dry); s.R = np.random.default_rng(seed)
    def put(s, x, t, g=1.0, send=.3, pan=0.0):
        if x.ndim == 1: x = np.stack([x*np.sqrt((1-pan)/2), x*np.sqrt((1+pan)/2)], 1)*1.2
        a = int(max(0, t)*SR); x = x[:max(0, len(s.dry)-a)]*g; s.dry[a:a+len(x)] += x*(1-send*.4); s.wet[a:a+len(x)] += x*send
    def env(s, t, a, r): return np.sin(np.clip(t/a, 0, 1)*np.pi/2)**2*np.sin(np.clip((t[-1]-t)/r, 0, 1)*np.pi/2)**2
    # ---- keys
    def key(s, t, n, vel=.4, hold=4.0, g=1.0, send=.38, loose=.010):
        """A piano key. The string rings for `hold` seconds, then the damper falls."""
        y = string(n, float(np.clip(vel+s.R.normal(0, .02), .05, 1))); L = min(len(y), int((hold+.5)*SR)); y = y[:L].copy(); k = min(L, int(.45*SR)); y[-k:] *= (np.linspace(1, 0, k)**2)[:, None]; p = (midi(n)-64)/90; y = y*np.array([1-p, 1+p]); s.put(y, max(0, t+s.R.normal(0, loose)), g, send)
    def chord(s, t, ns, vel=.3, hold=4.0, roll=.045, g=1.0): [s.key(t+i*roll, n, vel*(1 if i == len(ns)-1 else .85), hold-i*roll, g) for i, n in enumerate(ns)]
    def broken(s, t, ns, step=.5, n=4, vel=.22, hold=None, g=1.0): [s.key(t+i*step, ns[i % len(ns)], vel*(1.15 if i == 0 else .9), hold or (n*step-i*step+.4), g) for i in range(n) if ns[i % len(ns)]]
    def line(s, t, notes, vel=.45, step=.5, g=1.0, shift=0, box=0.0):
        """A tune: (note, beats) in steps. Notes that lead somewhere are a little firmer. `box` doubles it on the music box."""
        for i, (n, b) in enumerate(notes):
            if n is not None: m = midi(n)+shift; s.key(t, m, vel*(1.0+.10*(b >= 2)-.12*(b < 1)), b*step+.9, g); box and s.box(t, m+12, box)
            t += b*step
        return t
    def box(s, t0, n, g=.05, pan=None):   # a comb of steel teeth
        t = T(2.6); f = hz(n); x = np.sin(pi2*f*t)*np.exp(-t*2.4)+.30*np.sin(pi2*f*2.76*t)*np.exp(-t*8)+.14*np.sin(pi2*f*5.4*t)*np.exp(-t*20); s.put(x*np.clip(t/.0015, 0, 1), t0+s.R.normal(0, .006), g, .55, s.R.uniform(-.5, .5) if pan is None else pan)
    # ---- the clock
    def tick(s, t0, tock=False, g=.3, pan=0.0):
        """Both clocks at once, as recorded: no filter, no echo."""
        C = _clock(); s.n = getattr(s, 'n', 0)+1; x = MIX[0]*C[0][s.n % 4]+MIX[1]*C[1][(s.n+1) % 4]; s.put(x[max(0, int((.04-t0)*SR)):], t0-.04, g, 0, pan)
    def clock(s, a, b, g=.3, step=1.0): [s.tick(a+i*step, i % 2 == 1, g*s.R.uniform(.96, 1.03), (-.08, .08)[i % 2]) for i in range(int(round((b-a)/step)))]
    # ---- bells, voices, strings, light
    def bell(s, t0, n, g=.2, d=7.0, pan=0.0):
        t = T(d); f = hz(n); x = sum(v*np.sin(pi2*f*q*t+s.R.uniform(0, 6))*np.exp(-t*k) for q, v, k in ((.5,.5,.45),(1,1,.7),(1.183,.45,1.0),(1.506,.35,1.3),(2,.55,1.6),(2.514,.25,2.4),(3.01,.18,3.2),(4.17,.12,4.6),(5.43,.07,6.5))); s.put(x*np.clip(t/.002, 0, 1), t0, g, .6, pan)
    def strings(s, t0, d, ns, g=.1, a=1.2, r=1.6, cut=1500):
        t = T(d); x = np.zeros((len(t), 2))
        for n in ns:
            for i in range(8): v = 1+.0022*np.sin(pi2*(4.8+.21*i)*t+i*1.3)*np.clip(t/1.5, 0, 1)+(i-3.5)*.0011; ph = np.cumsum(hz(n)*v)/SR+s.R.uniform(); x[:, i % 2] += (2*(ph % 1)-1)/8
        s.put(flt(flt(x, cut), 90, 'high')*s.env(t, a, r)[:, None], t0, g, .5)
    def choir(s, t0, d, ns, g=.1, a=1.0, r=1.8, vowel='oo', n=9):
        t = T(d); x = np.zeros((len(t), 2)); F = {'ah': ((700,130,1.0),(1150,150,.55),(2700,260,.24),(3400,300,.13)), 'oo': ((330,90,1.0),(760,130,.32),(2400,260,.05)), 'oh': ((480,110,1.0),(860,130,.6),(2500,260,.10))}[vowel]
        for nn in ns:
            for i in range(n):
                late = s.R.uniform(0, .07); v = 1+.0052*np.sin(pi2*(5.0+s.R.uniform(-.5, .6))*t+s.R.uniform(0, 6))*np.clip((t-.35)/1.0, 0, 1)+s.R.normal(0, .0022)+.0016*np.sin(pi2*s.R.uniform(.1, .4)*t+s.R.uniform(0, 6)); ph = np.cumsum(hz(nn)*v)/SR+s.R.uniform()
                y = 2*(ph % 1)-1; y = y-np.roll(y, int(.35*SR/hz(nn)))*.9; p = s.R.uniform(-.8, .8); e = np.clip((t-late)/.05, 0, 1); x[:, 0] += y*e*np.sqrt((1-p)/2)/n; x[:, 1] += y*e*np.sqrt((1+p)/2)/n
        x += s.R.standard_normal(x.shape)*.05; y = sum(flt(x, [f-b/2, f+b/2], 'band', 1)*v for f, b, v in F)+flt(x, 260)*.35; s.put(y*s.env(t, a, r)[:, None], t0, g*2.2, .85)
    def boom(s, t0, g=.6): t = T(3.0); x = np.sin(pi2*np.cumsum(34+58*np.exp(-t*15))/SR)*np.exp(-t*1.7)+flt(s.R.standard_normal(len(t)), 500)*np.exp(-t*24)*.7; s.put(np.tanh(x*1.3), t0, g, .35)
    def heart(s, t0, g=.3, f=58): t = T(.8); x = np.sin(pi2*np.cumsum(f*(1+.6*np.exp(-t*30)))/SR)*np.exp(-t*7); s.put(np.tanh(x*1.3), t0, g, .3)
    def shimmer(s, t0, d, g=.2, back=False):
        t = T(d); q = t/d; q = 1-q if back else q; x = sum(np.sin(pi2*hz(n)*k*t+s.R.uniform(0, 6))*(.5+.5*np.sin(pi2*s.R.uniform(3, 9)*t)) for n in ('D6','A6','E7','F#7') for k in (1, 1.004)); y = flt(s.R.standard_normal((len(t), 2)), 5000, 'high')*.18+x[:, None]*.12; s.put(y*(q**2.6)[:, None]*np.clip((d-t)/.02, 0, 1)[:, None], t0, g, .7)
    def wind(s, t0, d, g=.03): t = T(d); x = flt(s.R.standard_normal((len(t), 2)), [250, 1100], 'band'); s.put(x*(.6+.4*np.sin(pi2*.23*t+1))[:, None]*s.env(t, .8, .8)[:, None], t0, g, .3)
    def done(s, wet=.55, tail=5.0, loop=False, hold=None):
        """Into the nave. A loop gets its own last echo at the start, so there is no seam."""
        t = T(tail); R = np.random.default_rng(5); ir = R.standard_normal((len(t), 2))*np.exp(-t*6.9/tail)[:, None]*np.clip(t/.02, 0, 1)[:, None]; ir = flt(ir, 4200)*.6+flt(ir, 1300)*.6; ir /= np.sqrt((ir**2).sum(0)); room = np.stack([fftconvolve(s.wet[:, k], ir[:, k])[:len(s.wet)] for k in (0, 1)], 1); m = s.dry+flt(room, 140, 'high')*wet
        if hold is not None: m *= hold(np.arange(len(m))/SR)[:, None]
        m = flt(m, 28, 'high')
        if loop: o = m[:s.N].copy(); k = min(len(m)-s.N, s.N); o[:k] += m[s.N:s.N+k]; return o
        return m[:s.N]
# ---- the tune, ours: it falls a third, then finds its way back up, one bar to each tick and tock
TUNE = [[('A5',3),('F#5',1)], [('E5',2),('C#5',1),('E5',1)], [('D5',3),('F#5',1)], [('B4',4)], [('G5',3),('F#5',1)], [('A5',2),('D5',2)], [('B5',1),('A5',1),('F#5',1),('E5',1)], [('E5',2),('A4',2)]]
HOME = [('D5',4)]; ANSWER = [[('F#5',2),('A5',2)], [('D6',3),('C#6',1)], [('B5',2),('A5',1),('F#5',1)], [('G5',4)], [('E5',2),('G5',2)], [('F#5',2),('D5',2)], [('E5',1),('F#5',1),('G5',1),('E5',1)], [('D5',4)]]
UNDER = [('D3','A3','F#4','A3'), ('C#3','A3','E4','A3'), ('B2','F#3','D4','F#3'), ('G2','D3','B3','D3'), ('E3','B3','G4','B3'), ('F#3','A3','D4','A3'), ('G2','D3','B3','D4'), ('A2','E3','C#4','E3')]
BELOW = [('B2','F#3','D4','F#3'), ('G2','D3','B3','D4'), ('G2','D3','B3','D3'), ('E3','B3','G4','B3'), ('A2','E3','C#4','E3'), ('D3','A3','F#4','A3'), ('A2','E3','C#4','G3'), ('D3','A3','F#4','A3')]
