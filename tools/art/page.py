"""The illuminated page of the chronicle (scripts/client/leaf.gd): vellum, a border of vine, lily and pomegranate with drops of gold, a clear window
for the picture and a gilded square for the first letter. All of it is drawn here, nothing is a scan.
Usage: python3 tools/art/page.py"""
import os
from math import sin, cos, pi, tau, hypot, atan2
import numpy as np
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/textures/page.png')
W, H, K = 1600, 2000, 4   # drawn K times as large and made smaller: smooth edges
WINDOW = (140, 170, 1460, 1160); GILT = (140, 1230, 440, 1530); BAND = 80   # middle of the border, which is 100 wide
PLUM = (58, 35, 73); GOLD = (238, 188, 78); LEAF = ((143, 196, 138), (108, 178, 122), (186, 214, 150)); STEM = (93, 160, 106); CORAL = (244, 128, 112); ROSE = (206, 74, 104); LILY = (255, 251, 243); BLUSH = (250, 214, 212)
R = np.random.default_rng(9); im = Image.new('RGBA', (W*K, H*K), (0, 0, 0, 0)); D = ImageDraw.Draw(im)

def clouds(w, h, power, seed):
    """Noise with more strength in large shapes, 0..1."""
    r = np.random.default_rng(seed).normal(size=(h, w)); y, x = np.meshgrid(np.fft.fftfreq(h)*h, np.fft.fftfreq(w)*w, indexing='ij'); k = np.hypot(x, y); k[0, 0] = 1
    c = np.real(np.fft.ifft2(np.fft.fft2(r)*k**-power)); return (c - c.min())/(c.max() - c.min())
def vellum():
    a = clouds(W, H, 1.6, 1); b = clouds(W, H, .9, 2); y, x = np.mgrid[0:H, 0:W]; edge = np.minimum(np.minimum(x, W-1-x), np.minimum(y, H-1-y))
    fibre = Image.new('L', (W, H), 0); f = ImageDraw.Draw(fibre)
    for _ in range(2600):
        px, py, t, l = R.uniform(0, W), R.uniform(0, H), R.normal(.25, .5), R.uniform(12, 60); q = [(px + cos(t + i*.05)*l*i/6, py + sin(t + i*.05)*l*i/6) for i in range(7)]; f.line(q, fill=int(R.uniform(20, 90)), width=1)
    fibre = np.asarray(fibre, float)/255; v = 1 - .07*(a - .5) - .035*(b - .5) - .05*fibre - .10*np.exp(-edge/38); base = np.array((252, 240, 214), float); warm = np.array((1, .985, .95))
    return np.clip(base*v[..., None]*(1 - (1-warm)*(a[..., None])), 0, 255).astype('uint8')
def P(q): return [(x*K, y*K) for x, y in q]
def ink(q, w=3.0, col=PLUM, closed=False, thin=.35):
    """A line of the pen: it swells and thins along its way, and ends in a point unless it is closed."""
    q = [np.array(p, float) for p in q]; q = q + [q[0]] if closed else q; d = [0]
    for a, b in zip(q, q[1:]): d.append(d[-1] + hypot(*(b-a)))
    n = max(2, int(d[-1]*1.4)); f = R.uniform(0, tau); s = np.linspace(0, d[-1], n); xs = np.interp(s, d, [p[0] for p in q]); ys = np.interp(s, d, [p[1] for p in q])
    for i in range(n):
        u = i/(n-1); r = w*.5*(1 - thin*(.5 + .5*sin(f + s[i]*.055 + 1.7*sin(s[i]*.021)))); r = r if closed else r*min(1, .25 + 5*u, .25 + 5*(1-u)); D.ellipse([(xs[i]-r)*K, (ys[i]-r)*K, (xs[i]+r)*K, (ys[i]+r)*K], fill=col)
def shape(q, fill, w=2.8): D.polygon(P(q), fill=fill); ink(q, w, closed=True)
def at(p, a, x, y): return (p[0] + cos(a)*x - sin(a)*y, p[1] + sin(a)*x + cos(a)*y)
def mix(a, b, t): return tuple(int(x + (y-x)*t) for x, y in zip(a, b))

def leaf(p, a, l, bend=.25):
    c = LEAF[R.integers(3)]; wide = l*.27; mid = lambda u: (u*l, bend*l*u*u*.5); side = lambda u: wide*sin(pi*u**.8)*(1 - .25*u)
    U = [i/18 for i in range(19)]; q = [at(p, a, mid(u)[0], mid(u)[1] - side(u)) for u in U] + [at(p, a, mid(u)[0], mid(u)[1] + side(u)) for u in U[::-1]]
    D.polygon(P(q), fill=c); D.polygon(P([at(p, a, *mid(u)) for u in U] + [at(p, a, mid(u)[0], mid(u)[1] + side(u)) for u in U[::-1]]), fill=mix(c, PLUM, .13)); ink(q, 2.6, closed=True)
    ink([at(p, a, *mid(u)) for u in U[:-2]], 1.6)
    for u in (.3, .5, .7):
        for s in (-1, 1): ink([at(p, a, *mid(u)), at(p, a, mid(u)[0] + l*.09, mid(u)[1] + s*side(u + .08)*.75)], 1.1)
def dot(p, r):
    D.ellipse([(p[0]-r)*K, (p[1]-r)*K, (p[0]+r)*K, (p[1]+r)*K], fill=GOLD); ink([(p[0]+cos(i/24*tau)*r, p[1]+sin(i/24*tau)*r) for i in range(24)], 1.9, closed=True); h = r*.32; D.ellipse([(p[0]-r*.35-h)*K, (p[1]-r*.35-h)*K, (p[0]-r*.35+h)*K, (p[1]-r*.35+h)*K], fill=(255, 240, 190))
def drops(p, a):
    """Three drops of gold on hairs."""
    for i, t in enumerate((-.55, 0, .55)): l = 17 if i == 1 else 13; q = at(p, a + t, l, 0); ink([p, q], 1.2); dot(q, 4.6 if i == 1 else 3.7)
def lily(p, a, r):
    for ring in (0, 1):
        for i in range(3):
            t = a + (i*2 + ring)*tau/6; q = [at(p, t, r*u, r*.27*sin(pi*min(1, u**1.15))*(1 if u < .97 else 0)) for u in [k/12 for k in range(13)]] + [at(p, t, r*u, -r*.27*sin(pi*min(1, u**1.15))*(1 if u < .97 else 0)) for u in [k/12 for k in range(12, -1, -1)]]
            D.polygon(P(q), fill=LILY if ring else BLUSH); ink(q, 2.5, closed=True); ink([at(p, t, r*.12, 0), at(p, t, r*.72, 0)], 1.4, ROSE)
    for i in range(6): t = a + .26 + i*tau/6; q = at(p, t, r*.40, 0); ink([p, q], 1.5, STEM); dot(q, 3.1)
def pomegranate(p, a, r):
    """a: the way its crown points."""
    crown = [at(p, a, r*x, r*y) for x, y in ((.86, -.26), (1.50, -.46), (1.18, -.14), (1.56, 0), (1.18, .14), (1.50, .46), (.86, .26))]; shape(crown, mix(CORAL, GOLD, .45), 2.4)
    q = [at(p, a, r*cos(t)*(1 + .05*cos(6*t)), r*sin(t)*(1 + .05*cos(6*t))) for t in (i/40*tau for i in range(40))]; D.polygon(P(q), fill=CORAL)
    D.polygon(P([at(p, a, r*cos(t), r*sin(t)) for t in (i/20*pi for i in range(21))] + [at(p, a, r*.92*cos(t), r*.55*sin(t)) for t in (i/20*pi for i in range(20, -1, -1))]), fill=mix(CORAL, ROSE, .5)); ink(q, 2.8, closed=True)
    U = [i/14 for i in range(15)]; slit = [at(p, a, r*(-.62 + 1.24*u), -r*.05 - r*.30*sin(pi*u)) for u in U] + [at(p, a, r*(-.62 + 1.24*u), -r*.05 + r*.30*sin(pi*u)) for u in U[::-1]]; shape(slit, (255, 226, 190), 2.2)
    for x, y in ((-.34, -.05), (-.12, -.17), (-.12, .07), (.12, -.17), (.12, .07), (.34, -.05)): c = at(p, a, r*x, r*y); s = r*.105; D.ellipse([(c[0]-s)*K, (c[1]-s)*K, (c[0]+s)*K, (c[1]+s)*K], fill=ROSE); D.ellipse([(c[0]-s*.6)*K, (c[1]-s*.6)*K, (c[0])*K, (c[1])*K], fill=(255, 190, 196))
def tendril(p, a, s, turn):
    q = [p]; x, y = p
    for i in range(34): a += turn*(.035 + i*.0085); x += cos(a)*s; y += sin(a)*s; q.append((x, y))
    ink(q, 2.0, STEM); dot(q[-1], 3.4)

def border():
    x0, y0, x1, y1 = BAND, BAND, W-BAND, H-BAND; r = 46; w, h = x1-x0, y1-y0
    way = []   # the middle of the border, round at the corners: (x, y, direction)
    for cx, cy, a in ((x1-r, y0+r, -pi/2), (x1-r, y1-r, 0), (x0+r, y1-r, pi/2), (x0+r, y0+r, pi)):
        way += [(cx + cos(a + t*pi/2)*r, cy + sin(a + t*pi/2)*r) for t in (i/12 for i in range(13))]
    way.append(way[0]); s = np.cumsum([0] + [hypot(b[0]-a[0], b[1]-a[1]) for a, b in zip(way, way[1:])]); L = s[-1]
    def mid(u): u %= L; return np.interp(u, s, [p[0] for p in way]), np.interp(u, s, [p[1] for p in way])
    n = 34; amp = 25
    def vine(u): x, y = mid(u); a, b = mid(u-3), mid(u+3); t = atan2(b[1]-a[1], b[0]-a[0]); o = amp*sin(u/L*n*tau); return (x - sin(t)*o, y + cos(t)*o), t
    q = [vine(i/2400*L)[0] for i in range(2400)]; ink(q, 9.5, PLUM, True, .18); ink(q, 5.2, STEM, True, .25)
    for i in range(n*2):   # at every bend something grows into the free side
        u = (i + .5)*L/(n*2); p, t = vine(u); out = 1 if i % 2 == 0 else -1; into = t - out*pi/2; c = (p[0] + cos(into)*35, p[1] + sin(into)*35); kind = i % 8
        if kind == 2: ink([p, c], 4.6, STEM); lily(c, into, 31)
        elif kind == 5: ink([p, c], 4.6, STEM); pomegranate(c, into, 19)
        else:
            leaf(p, into - out*.35, 44, out*.5); leaf(p, into + out*.75 + pi*0, 33, -out*.4)
            if kind in (0, 7): tendril(p, into + out*1.25, 1.75, out)
            else: drops(at(p, into + out*1.35, 15, 0), into + out*1.0)
        drops(at(p, into + pi, 5, 0), into + pi) if i % 2 == 1 else None
def rules():
    def frame(x0, y0, x1, y1, w, col): ink([(x, y0) for x in range(x0, x1, 8)] + [(x1, y) for y in range(y0, y1, 8)] + [(x, y1) for x in range(x1, x0, -8)] + [(x0, y) for y in range(y1, y0, -8)], w, col, True, .16)
    frame(24, 24, W-24, H-24, 5.0, GOLD); frame(18, 18, W-18, H-18, 2.2, PLUM)
    x0, y0, x1, y1 = WINDOW; frame(x0-7, y0-7, x1+7, y1+7, 11.0, GOLD); frame(x0-13, y0-13, x1+13, y1+13, 2.6, PLUM); frame(x0-1, y0-1, x1+1, y1+1, 3.4, PLUM)
def gilt():
    """Beaten gold with lozenges pressed into it."""
    x0, y0, x1, y1 = GILT; n = (x1-x0)*K; c = clouds(n, n, 1.2, 5); y, x = np.mgrid[0:n, 0:n]/K; loz = np.minimum(np.abs(((x+y) % 50) - 25), np.abs(((x-y) % 50) - 25)); line = np.exp(-(loz/1.6)**2); shine = .5 + .5*np.sin((x+y)*.018 + 2.4*c)
    v = np.array(GOLD, float)*(1.0 + .13*(c-.5) - .11*line)[..., None] + np.array((22, 34, 60))*(shine**3)[..., None]; im.paste(Image.fromarray(np.clip(v, 0, 255).astype('uint8')).convert('RGBA'), (x0*K, y0*K))
    q = lambda o: [(x0+o+i*(x1-x0-2*o)/20, y0+o) for i in range(20)] + [(x1-o, y0+o+i*(y1-y0-2*o)/20) for i in range(20)] + [(x1-o-i*(x1-x0-2*o)/20, y1-o) for i in range(20)] + [(x0+o, y1-o-i*(y1-y0-2*o)/20) for i in range(20)]
    ink(q(0), 5.0, closed=True, thin=.16); ink(q(11), 1.9, closed=True, thin=.16)
    for cx, cy, a in ((x0+13, y0+13, pi/4), (x1-13, y0+13, 3*pi/4), (x1-13, y1-13, 5*pi/4), (x0+13, y1-13, 7*pi/4)): leaf((cx, cy), a - .42, 40, .3); leaf((cx, cy), a + .42, 40, -.3); dot(at((cx, cy), a, 9, 0), 5)

if __name__ == '__main__':
    paper = vellum(); rules(); border(); gilt(); art = im.resize((W, H), Image.LANCZOS); page = Image.fromarray(paper).convert('RGBA'); page.alpha_composite(art)
    a = np.asarray(page).copy(); x0, y0, x1, y1 = WINDOW; hole = np.asarray(art)[y0:y1, x0:x1, 3]; a[y0:y1, x0:x1, 3] = hole; a[y0:y1, x0:x1, :3] = np.where(hole[..., None] > 0, np.asarray(art)[y0:y1, x0:x1, :3], np.array(PLUM)); Image.fromarray(a).save(OUT, optimize=True); print(os.path.getsize(OUT)//1024, 'KB')
