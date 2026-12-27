"""Cuts the painted trailer: python tools/trailer/verse_cut.py FOOTAGE SCORE.wav OUT.mp4 [--still 2.5,17 DIR]. FOOTAGE holds one folder of
pictures a shot, from film.sh at 24 frames a second. The words, the verses and all timing come from verse_plan.py. Needs numpy, pillow, ffmpeg."""
import glob, math, os, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from verse_plan import *
SRC, SCORE, OUT = sys.argv[1:4]; W, H, SS = 1920, 1080, 2; FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/fonts/')
def font(name, size, wght=0):
    f = ImageFont.truetype(FONTS+name, int(size*SS))
    if wght: f.set_variation_by_axes([wght])
    return f
def dial(d, cx, cy, r, hour=None, minute=None, second=None, w=1.6, ink=255, sweep=1.0, rays=False):
    """A clock face that is also a halo and a sun."""
    X = lambda a, q: (SS*(cx+math.sin(a)*q), SS*(cy-math.cos(a)*q)); W_ = lambda k: max(1, round(k*SS)); box = [SS*(cx-r), SS*(cy-r), SS*(cx+r), SS*(cy+r)]; d.arc(box, -90, -90+360*sweep, ink, W_(w))
    for i in range(60 if r > 120 else 12):
        big = i % 5 == 0 if r > 120 else True; a = math.tau*i/(60 if r > 120 else 12)
        if a > math.tau*sweep: break
        if rays:
            if big: q = r*(1.62 if i % 15 == 0 else 1.30); b = .034 if i % 15 == 0 else .022; d.polygon([X(a-b, r*1.06), X(a+b, r*1.06), X(a, q)], ink)
            elif i % 5 in (2, 3): d.line([X(a, r*1.08), X(a, r*1.15)], ink, W_(w*.8))
        else: d.line([X(a, r*(.86 if big else .94)), X(a, r*.985)], ink, W_(w*(1.3 if big else .7)))
    if hour is not None:
        for a, q, k in ((math.tau*((hour % 12)+minute/60)/12, .50, 2.2), (math.tau*minute/60, .76, 1.3)): d.line([X(a+math.pi, r*.09), X(a, r*q)], ink, W_(w*k))
    if second is not None: a = math.tau*second/60; d.line([X(a+math.pi, r*.16), X(a, r*.90)], ink, W_(w*.8)); d.ellipse([SS*(cx-w*1.8), SS*(cy-w*1.8), SS*(cx+w*1.8), SS*(cy+w*1.8)], ink)
def plate(): im = Image.new('L', (W*SS, H*SS), 0); return im, ImageDraw.Draw(im)
def finish(im): return np.repeat(np.asarray(im.resize((W, H), Image.LANCZOS))[..., None], 3, 2)
def wrap(words, size, room, lines=2):   # the largest size at which the words fit, on as few lines as it takes
    while True:
        f = font('Forum.ttf', size); L = ['']
        for x in words.split(): L = L[:-1]+[(L[-1]+' '+x).strip()] if f.getlength((L[-1]+' '+x).strip()) < room*SS else L+[x]
        if len(L) <= lines and max(f.getlength(l) for l in L) < room*SS:
            w = words.split(); return f, min(([' '.join(w[:i]), ' '.join(w[i:])] for i in range(1, len(w))), key=lambda q: max(map(f.getlength, q))) if len(L) == 2 else L   # two lines of like length
        size *= .94
def card(words, verse, d, n):
    im, p = plate(); quick = d <= .5; f, L = wrap(words, 380 if quick else (210 if len(words) < 20 else 150), 1500, 1 if quick else 2); a, b = f.getmetrics(); lh = (a+b)*.86; y = H*SS*.47-lh*len(L)/2
    side = (0, -1, 1)[n % 3] if quick and len(L) == 1 else 0
    for l in L: w = f.getlength(l); x = W*SS/2-w/2+side*max(0, (W*SS-w)/2-150*SS)*.55; p.text((x, y), l, 255, f, stroke_width=round(f.size/110), stroke_fill=255); y += lh
    h, m = map(int, verse.split(':')); g = font('Nunito.ttf', 40, 300); s = f'{h} : {m}'; w = g.getlength(s); dial(p, W/2-w/SS/2-42, 980, 27, h, m, w=1.3, ink=215); p.text((W*SS/2-w/2+12*SS, 980*SS), s, 215, g, anchor='lm'); return finish(im)
def ease(x): x = min(1, max(0, x)); return x*x*(3-2*x)
def hand(t):   # a hand that jumps and settles
    k = math.floor(t); q = t-k; return k-1+min(1, q/.07)+(.22*math.exp(-q*22)*math.sin(q*70) if q > .05 else 0)
def opening(t): im, p = plate(); dial(p, W/2, H/2, 250, 12, 59.98 if t < 1 else 60, 58+hand(t)+1, w=2.0, ink=int(255*ease(t/.35)), sweep=1); return finish(im)
def stopped(words, verse, t, d):
    a = card(words, verse, d, 0).astype(np.float32); im, p = plate(); dial(p, W/2, H*.47, 400, 11, 59, 59, w=1.6, ink=120); r = finish(im).astype(np.float32)*(1-ease((t-.7)/1.1)); return np.maximum(a*ease((t-.25)/.3), r).astype(np.uint8)
def spread(p, text, size, x, y, w):   # letters from x to x + w, the air between them all alike, like emblem.py sets them
    f = font('Forum.ttf', size); box = [f.getbbox(c, anchor='ls') for c in text]; air = (w*SS-sum(b[2]-b[0] for b in box))/(len(text)-1); x *= SS
    for c, b in zip(text, box): p.text((x-b[0], y*SS), c, 255, f, anchor='ls', stroke_width=round(size*SS/110), stroke_fill=255); x += b[2]-b[0]+air
def title(t, d):
    """The name of the game, white on black: the star goes round by one ray a tick."""
    k = 2.0; cx, cy = W/2, H*.48; r = 166*k; u = k*166/150; im, p = plate(); r0 = r+8*u; h = .5*math.pi*r0/48; go = math.tau/48*(hand(t+.001)+1)
    for i in range(48):
        a = math.tau*i/48+go; L = r0+40*u*(1 if i % 2 == 0 else .55); c, q = math.cos(a), math.sin(a); p.polygon([((cx+c*r0-q*h)*SS, (cy+q*r0+c*h)*SS), ((cx+c*L)*SS, (cy+q*L)*SS), ((cx+c*r0+q*h)*SS, (cy+q*r0-c*h)*SS)], 255)
    for q, w in ((r, 5.5*u), (r-12*u, 2.2*u)): p.ellipse([(cx-q)*SS, (cy-q)*SS, (cx+q)*SS, (cy+q)*SS], outline=255, width=round(w*SS))
    ring = finish(im).astype(np.float32)/255; im, p = plate(); X, Y = cx-380*k, cy-258*k; spread(p, 'INDUSTRIAL', 60*k, X+76*k, Y+206*k, 608*k); spread(p, 'MESSIAH', 158*k, X+70*k, Y+352*k, 620*k)
    im = im.resize((W, H), Image.LANCZOS); word = np.asarray(im, np.float32)[..., None]/255; hush = np.asarray(im.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(9)), np.float32)[..., None]/255
    glow = np.asarray(Image.fromarray((ring[..., 0]*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(24)), np.float32)[..., None]/255; ring = ring*(1-np.clip(hush*2.6, 0, 1)); gold = np.array([1.0, .84, .45])
    o = (ring*.95+glow*.7)*gold*ease(t/.7)*(1-word)+word*np.array([1, .985, .955])*ease((t-.05)/.35); return (np.clip(o, 0, 1)*ease((d-t)/.35)*255).astype(np.uint8)
FILES = {c[1]: sorted(glob.glob(f'{SRC}/{c[1]}/*.*g')) for c in CUT if c[0] == 'shot'}; keep = {}
def frame(i):
    t = i/FPS+1e-6; k = max(j for j in range(len(CUT)) if AT[j] <= t); c = CUT[k]; q = t-AT[k]; d = c[-1]
    if c[0] == 'clock': return opening(q)
    if c[0] == 'title': return title(q, d)
    if c[0] == 'card':
        if c[1] == 'time no longer': return stopped(c[1], c[2], q, d)
        if k not in keep: keep.clear(); keep[k] = card(c[1], c[2], d, k)
        a = keep[k].astype(np.float32); a = a*ease(q/.16) if CUT[k-1][0] != 'card' else a   # quick, but never a jolt
        return (a+(255-a)*ease((q-d+.25)/.25)).astype(np.uint8) if c[1] == 'light' and q > d-.25 else a.astype(np.uint8)
    def still(name, q): L = FILES[name]; n = int(q*FPS+.01); return np.asarray((Image.open(L[min(n, len(L)-1)]) if L else Image.new('RGB', (W, H), (40, 60, 50))).convert('RGB').resize((W, H), Image.LANCZOS), np.float32)
    a = still(c[1], q); was = CUT[k-1]
    if was[0] == 'shot' and q < MELT: b = still(was[1], was[2]+q); u = ease(q/MELT); a = np.sqrt((b*b)*(1-u)+(a*a)*u)   # light adds up, so nothing dims half way
    elif was[0] == 'card' and was[1] != 'light': a = a*ease((q+.06)/.45)   # out of the black, gently
    if c[1] == 'va_dawn': a = a+(255-a)*(1-ease(q/1.4))
    if c[1] == 'tr_throne': a = a*ease(q/.8)
    if CUT[k+1][0] != 'shot': a = a*ease((d-q+.05)/.4)
    return a.astype(np.uint8)
def raw(i): return frame(i).tobytes()
if __name__ == '__main__':
    if '--still' in sys.argv:
        i = sys.argv.index('--still'); os.makedirs(sys.argv[i+2], exist_ok=True)
        for s in sys.argv[i+1].split(','): Image.fromarray(frame(int(float(s)*FPS))).save(f'{sys.argv[i+2]}/{float(s):06.2f}.png')
        sys.exit()
    p = subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-i',SCORE,'-c:v','libx264','-preset','veryfast','-b:v','8500k','-maxrate','14M','-bufsize','20M','-pix_fmt','yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-vf','scale=out_color_matrix=bt709','-af','loudnorm=I=-16:TP=-1.5:LRA=14,aresample=48000','-c:a','aac','-b:a','256k','-movflags','+faststart','-t',str(TOTAL),OUT], stdin=subprocess.PIPE)
    with Pool() as many:
        for b in many.imap(raw, range(int(TOTAL*FPS)), 6): p.stdin.write(b)
    p.stdin.close(); print('CUT', OUT, p.wait())
