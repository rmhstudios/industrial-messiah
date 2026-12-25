"""Cuts the trailer: python tools/trailer/cut.py FOOTAGE SCORE.wav VOICEDIR OUT.mp4 [--sound] [--still 12.5,40 DIR]. FOOTAGE comes from film.sh,
the music from score.py, the voice from voice.py, the timing from plan.py. Needs numpy, scipy, pillow, soundfile, opencv-python-headless, ffmpeg."""
import glob, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import cv2, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve
from logo import logo
from plan import *
SRC, SCORE, VO, OUT = sys.argv[1:5]; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..'); W, H, PH = 1920, 1080, 804; SR = 48000
FILES = {n: sorted(glob.glob(f'{SRC}/{n}/*.jpg')) for n in AT}; cv2.setNumThreads(1)
SAND = {'dead', 'ripple', 'steps', 'dug', 'drum', 'taken', 'run', 'stand', 'behind'}
START = {'eyes': 6}   # frames to skip at the start of a shot
SHUTTER = {'taken': .35, 'behind': .35, 'eyes': .4, 'art': 0}   # share of a frame the shutter is open, .5 is what film does
LOOK = {'night': (.95, 1.25), 'steps': (1.18, 1.0), 'drum': (1.15, 1.0), 'ripple': (1.12, 1.0), 'swords': (.92, 1.0), 'wings': (.88, 1.0), 'behind': (1.05, 1.0)}   # exposure, how cold the shadows are
_d = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_FAST); gx, gy = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(PH, dtype=np.float32))
def load(n, k):
    fs = FILES[n]; f = fs[min(max(0, k), len(fs)-1)] if fs else None
    if f is None: return np.zeros((PH, W, 3), np.uint8)
    a = cv2.imread(f)
    if n in SAND:   # single glittering grains flicker. They stay, but softer
        m = cv2.medianBlur(a, 3); l, s = a.max(2).astype(np.int16), m.max(2).astype(np.int16); k = cv2.GaussianBlur((((l-s) > 26) & (s < 120)).astype(np.float32), (0, 0), .7)[..., None]; a = (a+(m.astype(np.float32)-a)*np.clip(k*1.6, 0, .8)).astype(np.uint8)
    if a.shape[:2] != (PH, W): a = cv2.resize(a, (W, PH), interpolation=cv2.INTER_LANCZOS4); a = cv2.addWeighted(a, 1.35, cv2.GaussianBlur(a, (0, 0), 1.1), -.35, 0)
    return a
def moving(n, k):
    """One frame with the smear a real shutter leaves, from how the picture moves to the next one."""
    a = load(n, k); last = k+1 >= len(FILES[n]); b = load(n, k-1 if last else k+1); sh = SHUTTER.get(n, .5)
    p, q = [cv2.cvtColor(cv2.resize(x, (W//3, PH//3), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2GRAY) for x in (a, b)]; fl = _d.calc(p, q, None)*(-3 if last else 3); m = np.hypot(fl[..., 0], fl[..., 1])
    if np.median(m) > 160 or m.max() < 1.2: return a.astype(np.float32)/255
    fl = cv2.resize(cv2.GaussianBlur(fl, (0, 0), 3), (W, PH))*sh; m = np.hypot(fl[..., 0], fl[..., 1]); fl *= np.minimum(1, 70/np.maximum(m, 1e-3))[..., None]; N = int(np.clip(np.percentile(m, 98)/3, 3, 13))|1; o = np.zeros((PH, W, 3), np.float32)
    for i in range(N): s = i/(N-1)-.5; o += cv2.remap(a, gx+fl[..., 0]*s, gy+fl[..., 1]*s, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    return o/(N*255)
VIG = 1-.34*np.clip(np.hypot((gx/W-.5)*1.05, (gy/PH-.5)*.95)*1.45-.28, 0, 1)**1.6
def grade(a, ex=1.0, cold=1.0):
    a = a*ex*1.10; lum = a@np.array([.07, .72, .21], np.float32); hot = np.clip(a-.62, 0, 1)   # BGR
    s = cv2.resize(hot, (W//6, PH//6), interpolation=cv2.INTER_AREA); a = a+cv2.resize(cv2.GaussianBlur(s, (0, 0), 5), (W, PH))*np.array([.10, .20, .38], np.float32)+cv2.resize(cv2.GaussianBlur(s, (0, 0), 28), (W, PH))*np.array([.10, .15, .22], np.float32)   # film glows red around light
    a = np.clip(a, 0, None); a = a*1.16/(1+a*.16); a = a+.36*(a-.40)*np.clip(1-np.abs(2*a-1)**2, 0, 1); k = np.clip(1-lum*2.6, 0, 1)[..., None]; g = a.mean(2, keepdims=True)
    a = g+(a-g)*.90; a = a*(1-k*.30*cold)+(g*np.array([1.14, 1.04, .80], np.float32)+np.array([.020, .013, .004], np.float32))*k*.30*cold; return np.clip(a*VIG[..., None], 0, 1)
def dust(t, seed, n, lo):   # sparks on the wind for the title
    r = np.random.default_rng(seed); im = np.zeros((H//2, W//2, 3), np.float32)
    for i in range(n):
        x, y, z, v, w = r.random(5); px = ((x+t*(.02+.05*z*z)) % 1.1-.05)*W/2; py = ((y-t*(.004+.02*v)+.02*np.sin(t*(1+w)+i)) % 1)*H/2; b = (.25+.75*z**3)*(.6+.4*np.sin(t*(2+5*w)+i))
        cv2.circle(im, (int(px*8), int(py*8)), int((.35+1.0*z**4)*8), (.16*b, .42*b, 1.0*b), -1, cv2.LINE_AA, 3)
    im = im+cv2.GaussianBlur(im, (0, 0), 6)*1.6; return cv2.resize(im, (W, H))*lo
LG = np.asarray(logo(1180)).astype(np.float32)/255
def title(t, d):
    im = np.zeros((H, W, 3), np.float32); X, Y = np.meshgrid(np.linspace(-1, 1, W, dtype=np.float32), np.linspace(-.5625, .5625, H, dtype=np.float32)); r = np.hypot(X-.18, (Y+.12)*1.35); e = np.exp(-t*.55)
    im += (np.exp(-r*3.2)*(.30+.55*np.exp(-t*3.2)))[..., None]*np.array([.10, .27, .72], np.float32)*min(1, t*20+.35); im += dust(t, 5, 150, .9*min(1, t*2)); z = 1.0+.022*t+.05*np.exp(-t*9)
    M = np.array([[z, 0, W/2-LG.shape[1]/2*z], [0, z, H/2-LG.shape[0]/2*z]], np.float32); L = cv2.warpAffine(LG*np.append(LG[..., 3:]*0+1, LG[..., 3:]*0+1, 2)[..., :1], M, (W, H), flags=cv2.INTER_LINEAR); a = L[..., 3:]; sweep = np.exp(-((X-(-1.0+t*1.5))/.10)**2)[..., None]*.55
    c = L[..., 2::-1]*(1+2.2*np.exp(-t*4.5))+sweep*a; gl = cv2.resize(cv2.GaussianBlur(cv2.resize(c*a, (W//4, H//4)), (0, 0), 12), (W, H)); im = im*(1-a)+c*a+gl*np.array([.35, .55, 1.0], np.float32)*(.20+1.1*np.exp(-t*3)); return im*min(1, max(0, (d-t)/.9))
def frame(i):
    t = i/FPS+1e-6; im = np.zeros((H, W, 3), np.float32); y = (H-PH)//2
    for n, a in AT.items():
        if not a <= t < a+LEN[n]: continue
        q = t-a
        if n == 'title': im = title(q, LEN[n]); break
        p = grade(moving(n, int(q*FPS+.01)+START.get(n, 0)), *LOOK.get(n, (1.0, 1.0)))
        if n == 'dead': p *= np.clip(q/2.6, 0, 1)**1.5
        if n == 'taken': p = p+(1-p)*.55*np.exp(-q*14)
        if n == 'ride': p *= np.clip((LEN[n]-q)/.25, 0, 1)*.3+.7
        im[y:y+PH] = p; break
    g = np.random.default_rng(i).standard_normal((H//2, W//2)).astype(np.float32); g = cv2.resize(cv2.GaussianBlur(g, (0, 0), .6), (W, H)); lum = im.mean(2); im = im+(g*.020*np.sqrt(np.clip(lum, 0, 1))*(1.2-lum))[..., None]
    return (np.clip(im, 0, 1)*255+.5).astype(np.uint8).tobytes()
# --- sound
def db(x): return 10**(x/20)
CACHE = {}
def clip(n):
    if n not in CACHE: p = f'{ROOT}/assets/audio/{n}.ogg'; CACHE[n] = np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','2','-ar',str(SR),'-f','f32le','-'], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2)
    return CACHE[n]
def fx():
    """name, start, length (0 = whole), gain, fade in, fade out, speed (below 1 is lower and longer)"""
    A = AT; L = [('wind',0,13.5,-7,2,1.5,1),('wind',A['steps']-.5,6.2,-9,.5,.6,1),('rumble',A['ripple']+.3,10.2,-6,2.5,.4,.8),('wormsign',A['ripple']+1.0,0,-13,0,0,.7),
     ('harvester',A['dug'],3.7,-6,.05,.2,.9),('harvester',A['dug']+.1,3.5,-10,.05,.2,.55),('factory',A['burned'],9.2,-8,.05,.3,.85),('drum',A['drum']+.55,0,-4,0,0,.8),('drum',A['drum']+1.75,0,-3,0,0,.8),('wind',A['drum'],3,-12,.1,.2,1),
     ('rumble',A['hunt'],8.0,-3,.8,.05,.8),('storm',A['hunt']+1.5,6.45,-5,3,.04,1),('wormsign',A['sky']+.4,0,-7,0,0,.8),('worm_roar',A['taken']+.30,0,2,0,0,.72),('explode',A['taken']+.28,0,-1,0,0,.6),('rumble',A['taken']+.2,5.3,-2,.02,1,.8),
     ('worm_roar',A['run']+.2,0,-3,0,0,.85),('storm',A['run'],4.5,-9,.1,.3,1),('thopter',A['wings'],2.6,-3,.1,.15,1),('thopter',A['wings']+.05,2.4,-8,.1,.15,.6),('storm',A['falls'],4.0,-7,.1,.05,1),
     ('wind',A['stand']-.4,7.4,-7,.8,.3,1),('rumble',A['stand']+1.0,6.0,-6,2.5,.1,.7),('worm_roar',A['stand']+3.0,0,-9,.3,0,.6),('storm',A['ride'],8.0,-7,.1,1,1),('rumble',A['ride'],8.0,-5,.1,1,.8),('worm_roar',A['ride']+3.2,0,-4,0,0,.7),('wind',A['behind']-.2,4.2,-7,.3,.05,1),
     ('cloth',A['behind']+.6,0,-6,0,0,.8),('worm_roar',A['behind']+2.2,1.8,2,1.2,.02,.65)]
    L += [(f'step_sand{i%4+1}', A['dead']+.5+i*.72, 0, -16, 0, 0, .9) for i in range(8)]+[(f'step_sand{i%4+1}', A['steps']+.15+i*.52, 0, -3, 0, 0, .8) for i in range(10)]+[(f'step_sand{i%4+1}', A['run']+.05+i*.11, 0, -8-i%3, 0, 0, .9) for i in range(38)]
    L += [('explode', A['night']+.1+i*.42, 0, -5-i%3*2, 0, 0, .8+.1*(i%3)) for i in range(7)]+[('dart', A['night']+.2+i*.19, 0, -12, 0, 0, 1) for i in range(14)]+[('explode', A['falls']+.05+i*.40, 0, -4-i%3*2, 0, 0, .7+.12*(i%3)) for i in range(9)]
    for n, T in [('swords', [('parry',.35,-3),('swing1',.75,-5),('hit',.9,-5),('swing_heavy',1.35,-3),('clang',1.55,-2),('shield',1.75,-5),('parry',2.15,-3)]), ('eyes', [('clang',.12,-1),('swing2',.55,-4),('hit',.72,-4),('swing_heavy',1.25,-2),('shield',1.5,-3)]), ('parry', [('parry',.30,1),('swing1',.8,-4),('clang',1.0,-1),('swing_heavy',1.45,-2)])]: L += [(a, A[n]+x, 0, g, 0, 0, .9) for a, x, g in T]
    return L
def put(x, a, at, g):
    k = int(at*SR); a = a[max(0, -k):]; k = max(0, k); a = a[:max(0, len(x)-k)]; x[k:k+len(a)] += a*g
def sound(out):
    N = int(TOTAL*SR); m, sr = sf.read(SCORE, dtype='float32'); music = np.zeros((N, 2), np.float32); music[:min(N, len(m))] = m[:N]; f = np.zeros((N, 2), np.float32); v = np.zeros((N, 2), np.float32)
    for n, at, ln, g, fi, fo, sp in fx():
        a = clip(n)
        if sp != 1: k = np.arange(0, len(a)-1, sp); j = k.astype(int); u = (k-j)[:, None]; a = a[j]*(1-u)+a[j+1]*u
        if ln: a = np.tile(a, (int(ln*SR)//len(a)+1, 1))[:int(ln*SR)].copy()
        else: a = a.copy()
        for d, s in ((fi, 1), (fo, -1)):
            if d: k = min(len(a), int(d*SR)); a[::s][:k] *= np.linspace(0, 1, k)[:, None]
        put(f, a, at, db(g))
    for n, at in VOICE: a, _ = sf.read(f'{VO}/{n}.wav', dtype='float32'); put(v, np.stack([a, a], 1), at, 1.0)
    R = np.random.default_rng(2); T = np.arange(int(2.6*SR))/SR; ir = R.standard_normal((len(T), 2))*np.exp(-T*2.6)[:, None]; ir = sosfilt(butter(2, [240, 4200], 'band', fs=SR, output='sos'), ir, axis=0); ir[:int(.028*SR)] = 0; ir /= np.sqrt((ir**2).sum(0))
    room = np.stack([fftconvolve(v[:, c], ir[:, c])[:N] for c in (0, 1)], 1); e = np.abs(v[:, 0]); k = int(.09*SR); e = np.convolve(e, np.ones(k)/k, 'same'); e = sosfilt(butter(1, 5, fs=SR, output='sos'), np.clip(e/.05, 0, 1)); duck = (1-.60*np.clip(e, 0, 1))[:, None]
    x = music*db(-3.0)*duck+f*db(-7)*(.35+.65*duck)+v*db(3.2)+room*db(-11); x = x.astype(np.float32); sf.write(out+'_.wav', x*.5, SR)
    subprocess.run(['ffmpeg','-v','error','-y','-i',out+'_.wav','-af',f'volume=6dB,acompressor=threshold=-10dB:ratio=2:attack=20:release=250,volume=1.5dB,alimiter=limit=0.86:attack=3:release=90:level=0,afade=t=out:st={TOTAL-1.2}:d=1.2',out], check=True); os.remove(out+'_.wav')
if __name__ == '__main__':
    if '--still' in sys.argv:
        k = sys.argv.index('--still'); d = sys.argv[k+2]; os.makedirs(d, exist_ok=True)
        for s in sys.argv[k+1].split(','): cv2.imwrite(f'{d}/{float(s):05.1f}.jpg', np.frombuffer(frame(int(float(s)*FPS)), np.uint8).reshape(H, W, 3), [1, 92])
        sys.exit()
    wav = OUT+'.wav'; sound(wav)
    if '--sound' in sys.argv: sys.exit()
    N = int(TOTAL*FPS); ff = subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','bgr24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-i',wav,'-c:v','libx264','-preset','medium','-crf','15','-maxrate','28M','-bufsize','40M','-pix_fmt','yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','320k','-movflags','+faststart','-shortest',OUT], stdin=subprocess.PIPE)
    with ProcessPoolExecutor(4) as ex:
        for b in ex.map(frame, range(N), chunksize=6): ff.stdin.write(b)
    ff.stdin.close(); sys.exit(ff.wait())
