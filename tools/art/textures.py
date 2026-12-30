"""Builds assets/textures from the packed scans in tools/art/scans (see pack_textures.py) at twice their size.
Usage: python tools/art/textures.py [name ...]   (needs numpy, scipy, pillow)

NAME.png: R = brightness detail (0.5 = neutral), G = roughness. NAME_n.png: R/G = slope toward +u/+v.
Two maps with two channels each (all but strokes), because graphics memory keeps two unrelated channels well and four badly: packed into one,
the slopes of the worm's hide were off by two thirds of their size, in blocks of 4 x 4 that read as low resolution. Rows are stored bottom up: the shaders use
height as v, so the picture stands upright on a wall and light from above falls on the upper edge of a stone.
A scan ends at its own pixel. Everything finer comes from the scan itself, laid over again at half its size, plus what the
material is known to have: pores, grit, scratches, threads."""
import sys, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree
H = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(H, '../../assets/textures'); S = 2048
fy, fx = np.meshgrid(np.fft.fftfreq(S, 1/S), np.fft.rfftfreq(S, 1/S), indexing='ij'); F = np.hypot(fx, fy); F[0, 0] = 1
fft, ift = np.fft.rfft2, lambda a: np.fft.irfft2(a, (S, S)).astype(np.float32)
smooth = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
norm = lambda a: (a-a.mean())/(a.std()+1e-9)
blur = lambda a, s: nd.gaussian_filter(a, s, mode='wrap')

def noise(seed, lo, hi, beta=1., ax=1., ay=1.):
    """Tiling noise between lo and hi waves per tile. beta: how fast fine waves fade. ax, ay > 1 stretch it along x or y."""
    f = np.hypot(fx*ax, fy*ay); f[0, 0] = 1; w = np.random.default_rng(seed).standard_normal((S, S)); return norm(ift(fft(w)*f**-beta*smooth(lo*.7, lo, f)*(1-smooth(hi*.85, hi, f))))
def cells(seed, n, sx=1., sy=1.):
    """Distance to the nearest and second nearest of n random points, and which one it was."""
    p = np.random.default_rng(seed).random((n, 2))*(sx, sy); t = cKDTree(p, boxsize=(sx, sy)); y, x = np.mgrid[0:S, 0:S]/S; d, i = t.query(np.stack([x*sx, y*sy], -1).reshape(-1, 2), k=2, workers=2); d *= np.sqrt(n/(sx*sy)); return d[:, 0].reshape(S, S), d[:, 1].reshape(S, S), i[:, 0].reshape(S, S)
def pits(seed, n, r0, r1, power=2.5, squash=.35):
    """Round holes, small ones far more common. -> 0..1 depth"""
    g = np.random.default_rng(seed); a = np.zeros((S, S), np.float32)
    for x, y, u, q, t in g.random((n, 5)):
        r = r0+(r1-r0)*u**power; k = int(r*1.6)+2; yy, xx = np.mgrid[-k:k+1, -k:k+1]; c, s = np.cos(t*6.283), np.sin(t*6.283); e = 1+squash*q
        d = np.hypot((xx*c+yy*s)*e, (yy*c-xx*s)/e)/r; i = np.ix_((yy[:, 0]+int(y*S)) % S, (xx[0]+int(x*S)) % S); a[i] = np.maximum(a[i], (1-smooth(.55, 1.1, d))*min(1, r/5))
    return a
def scratches(seed, n, l0, l1, angle=None, spread=.3, w=1, curve=.15):
    """Fine lines that fade at both ends. -> 0..1"""
    g = np.random.default_rng(seed); K = 2; im = Image.new('L', (S*K, S*K)); d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = g.random(2)*S*K; l = (l0+(l1-l0)*g.random()**3)*K; a = g.random()*6.283 if angle is None else angle+g.normal()*spread; b = g.normal()*curve; v = g.random()**2*200+55; m = max(4, int(l/24)); p = [(x, y)]
        for i in range(m): x += np.cos(a)*l/m; y += np.sin(a)*l/m; a += b/m; p.append((x, y))
        for i in range(m):
            c = int(v*np.sin((i+.5)/m*np.pi)**.6)
            for ox in (0, -S*K, S*K):
                for oy in (0, -S*K, S*K):
                    q = [(p[i][0]+ox, p[i][1]+oy), (p[i+1][0]+ox, p[i+1][1]+oy)]
                    if max(q[0][0], q[1][0]) > 0 and min(q[0][0], q[1][0]) < S*K and max(q[0][1], q[1][1]) > 0 and min(q[0][1], q[1][1]) < S*K: d.line(q, fill=c, width=w)
    return np.asarray(im.resize((S, S), Image.BOX), np.float32)/255
def slope(h, k): return (-k*(np.roll(h, -1, 1)-np.roll(h, 1, 1))/2, k*(np.roll(h, -1, 0)-np.roll(h, 1, 0))/2)   # toward the right, toward the top

class Tex:
    """r, nx, ny, a around 0, in 8 bit steps; h is the height the slopes belong to."""
    def __init__(s, scan=None, rough=200.):
        if scan is None: s.r = s.nx = s.ny = s.h = np.zeros((S, S), np.float32); s.a = np.full((S, S), rough, np.float32); return
        q = np.asarray(Image.open(f'{H}/scans/{scan}.png'), np.float32); up = lambda c: nd.zoom(np.pad(c, 8, 'wrap'), 2, order=3, mode='grid-wrap', grid_mode=True)[16:-16, 16:-16]
        s.r, s.nx, s.ny, s.a = (up(q[..., i])-(0 if i == 3 else q[..., i].mean()) for i in range(4)); s.src = q; s._h()
    def _h(s): N = lambda c: fft(c); s.h = norm(ift(np.where(F > .5, (1j*fx*N(-s.nx) + 1j*fy*N(s.ny))/(-F*F), 0)))   # height from slopes
    def finer(s, k=.8, kn=.8, lo=300):
        """The octave the scan does not have: the scan itself at half size, only its finest waves."""
        w = smooth(lo, lo*1.7, F); q = s.src; t = lambda c: ift(fft(np.roll(np.tile(c-c.mean(), (2, 2)), (311, 173), (0, 1)))*w); e = np.abs(s.r-blur(s.r, 6)); e = blur(e, 24); e = np.clip(e/e.mean(), .5, 1.6)   # rough places get more
        s.r = s.r+t(q[..., 0])*k*e; s.nx = s.nx+t(q[..., 1])*kn*e; s.ny = s.ny+t(q[..., 2])*kn*e; s.a = s.a+t(q[..., 3])*k*e; return s
    def add(s, h, k, r=0., a=0.): gx, gy = slope(h, k); s.nx = s.nx+gx; s.ny = s.ny+gy; s.r = s.r+h*r; s.a = s.a+h*a; return s
    def cavity(s, k, sig=5): s._h(); c = s.h-blur(s.h, sig); s.r = s.r+np.clip(c/c.std(), -3, 2)*k; return s
    def flatten(s, k, sig): s.r = s.r-blur(s.r, sig)*k; return s   # calm big blotches, which show the repeat
    def save(s, name, r=None, size=S, size_n=0):
        c = np.stack([128+(s.r-s.r.mean())*(r/s.r.std() if r else 1), 128+s.nx-s.nx.mean(), 128+s.ny-s.ny.mean(), s.a], 2); 
        for f, pair, z in ((name, (0, 3), size), (name+'_n', (1, 2), size_n or size)): q = c[..., pair]; k = S//z; q = q.reshape(z, k, z, k, 2).mean((1, 3)) if k > 1 else q; Image.fromarray(np.flipud(np.concatenate([q.round().clip(1, 255), q[..., :1]*0], 2).astype(np.uint8))).save(f'{OUT}/{f}.png', optimize=True)
        print('%-9s brightness %5.1f  slope %5.1f %5.1f  rough %5.0f +- %.0f' % (name, *c.std((0, 1))[:3], s.a.mean(), s.a.std()), flush=True)

def concrete():
    # cast walls: 6.25 m a tile, 3 mm a pixel. Board marks, blowholes, grit, water streaks
    t = Tex('concrete').finer(.8, .9).flatten(.55, 90)
    y, x = np.mgrid[0:S, 0:S]; g = np.random.default_rng(1); n = 32; b = (y*n//S); off = g.normal(size=n)[b]; e = np.abs((y*n/S) % 1-.5)*2
    keep = smooth(-.3, .9, noise(10, 1, 6, 1.5)); joint = smooth(.93, .99, e)*keep; grain = noise(11, 30, 900, .7, .06, 1)*keep   # rough sawn boards, where the lime skin has not covered them
    t.add(off*keep*.6, 0, 3.0); t.add(blur(-joint, 1.), 26, 14, -20); t.add(grain, 1.6, 1.7)
    grit = noise(12, 260, 1000, .1); d1, d2, i = cells(13, 90000); stone = g.random(90000)[i]; t.add(grit, 2.2, 2.6, 3); t.r += np.where(stone > .93, 9, np.where(stone < .06, -13, 0))*(1-smooth(.25, .5, d1))
    h = np.maximum(pits(14, 5200, 1.3, 6), pits(15, 260, 4, 13)); hb = blur(h, .7); t.add(-hb, 30); t.r -= hb*34; t.a += hb*40
    d1, d2, i = cells(16, 70); w = noise(17, 6, 60, 1.2); c = (1-smooth(0, .030, np.abs(d2-d1+w*.03)))*smooth(.5, 1.3, noise(18, 2, 8, 1)); t.add(-c, 22); t.r -= c*26   # hairline cracks
    m = smooth(-.5, 1.3, noise(20, 2, 10, 1.4)); run = noise(19, 5, 400, .8, 1, 10)*m; t.r += -13*smooth(.4, 2.2, run)+9*smooth(.7, 2.4, -run)
    t.cavity(3.0).save('concrete', 14)
def metal():
    # painted plate: 3.3 m a tile. The scan's one lap joint would repeat across every hull, so only its scuffs stay
    t = Tex('metal'); g = blur(np.abs(t.nx), (60, 3)); m = smooth(1.2, 2.2, g); m = nd.maximum_filter(m, (1, 41), mode='wrap'); m = blur(m, (0, 9))
    for k in ('r', 'a'): c = getattr(t, k); c = c-(blur(c, 100) if k == 'r' else 0); setattr(t, k, c*(1-m)+np.roll(c, 620, 1)*m)
    t.nx = t.nx*0; t.ny = t.ny*0; sp = np.clip(t.r, 0, 60)
    t.add(noise(30, 2, 9, 1.2), 26, 1.5); t.add(noise(31, 90, 700, .5), 2.2, 1.0, 2); t.r += noise(32, 40, 1000, .6, .05, 1)*1.5   # buckled sheet, orange peel, brushed
    s1 = scratches(33, 420, 20, 420, 0, .5); s2 = scratches(34, 900, 6, 90); s3 = scratches(35, 26, 200, 900, .1, .5, 3); s = np.maximum(np.maximum(s1, s2*.8), s3); t.add(-blur(s, .6), 34); t.r += s*34; t.a -= s*22
    c = noise(36, 5, 700, 1.35)+noise(37, 2, 6, 1.5)*.55; c = blur(c, .8); chip = smooth(2.05, 2.25, c+noise(28, 60, 500, .8)*.12); rim = smooth(1.8, 2.05, c)*.35*(1-chip); t.add(-blur(chip, .8), 40); t.r += chip*24-rim*20; t.a += chip*30   # chipped paint, grime along its rim
    run = noise(38, 6, 300, .9, 1, 9)*smooth(-.4, 1.4, noise(29, 2, 8, 1.2)); t.r -= 9*smooth(.7, 2.4, run); t.a += 16*smooth(.7, 2.4, run); t.a += noise(39, 3, 40, 1.3)*6; t.save('metal', 9, size_n=1024)
def rust():
    # bare steel and copper: 2 to 2.5 m a tile. Mill streaks under pitted bloom
    t = Tex('rust').finer(1.1, 1.6).flatten(.4, 90); b = smooth(4, 16, -t.r); t.add(noise(40, 60, 1000, .5, .05, 1), 2.0, 3.0, 5); m = noise(44, 20, 1000, .75); b = np.maximum(b*.35, smooth(.75, 1.35, b*1.25+m*.42)); t.r -= b*13; p = pits(41, 12000, 1.2, 5)*(.25+b); t.add(-blur(p, .6), 26); t.r -= p*22; t.a += p*40
    t.add(noise(42, 200, 1000, .2)*b, 6, 7); s = scratches(43, 500, 10, 260, 1.57, .7); t.add(-blur(s, .6), 24); t.r += s*40; t.a -= s*30; t.a += b*34; t.cavity(1.5).save('rust', 20, 1024)
def rock():
    # flat rock and boulders: 9 m a tile on the ground
    t = Tex('rock').finer(.9, .9).flatten(.4, 160); w = noise(50, 4, 200, 1.1); d1, d2, i = cells(51, 420); c = (1-smooth(0, .05, np.abs(d2-d1+w*.05)))*smooth(.0, 1.0, noise(52, 2, 9, 1)); t.add(-blur(c, .7), 34); t.r -= c*26
    t.add(noise(53, 120, 1000, .5), 15, 5, 4); p = pits(54, 3500, 1.3, 7); t.add(-blur(p, .7), 26); t.r -= p*20; t.a += noise(55, 10, 300, .9)*8; t.cavity(5).save('rock', 23)
def cliff():
    # beds of sandstone: 18 m a tile, so the finest pixel is a centimetre
    t = Tex('cliff').finer(.6, .6).flatten(.35, 160); y, x = np.mgrid[0:S, 0:S]/S; l = noise(60, 24, 420, 1.0, .05, 1); k = .4+smooth(-.8, 1.2, noise(61, 2, 12, 1.2)); t.add(l*k, 9, 4.5, 3)   # thin beds
    t.add(noise(62, 120, 1000, .5), 13, 5, 4); d1, d2, i = cells(63, 500, 1., 2.2); w = noise(64, 5, 200, 1.1); c = (1-smooth(0, .045, np.abs(d2-d1+w*.05)))*smooth(.2, 1.1, noise(65, 3, 10, 1)); t.add(-blur(c, .7), 34); t.r -= c*24
    v = noise(66, 3, 300, .9, 1, 14); t.r -= 8*smooth(.8, 2.4, v); t.a += noise(67, 8, 300, .9)*8; t.cavity(4.5).save('cliff', 19.5)
def leather():
    # straps, rubber, belts, skin
    t = Tex('leather').finer(1.0, 1.0, 420); d1, d2, i = cells(70, 60000); t.add(-smooth(.25, 0, d1), 6, 5); w = noise(71, 5, 120, 1.2); q = np.abs(noise(72, 4, 60, 1.1, 1, 1.8)+w*.25); c = 1-smooth(0, .10, q); t.add(-blur(c, 1.2), 46); t.r -= c*24; t.a += c*20   # creases where it bends
    s = scratches(73, 900, 12, 260, None, .3, 2); t.r += s*46; t.add(-blur(s, .6), 6); t.cavity(3).save('leather', 20, 1024)
def hide():
    # worm skin and horn: 7 m a tile. Growth lines, cracks, sand worn pores
    t = Tex('hide').finer(1.2, .9).flatten(.3, 160); k = .5+.5*smooth(-1, 1, noise(80, 2, 10, 1.2)); t.add(noise(81, 20, 500, .8, 1, 12)*k, 9, 4)
    d1, d2, i = cells(82, 5200); w = noise(83, 20, 300, .9); c = (1-smooth(0, .16, d2-d1+w*.06)); t.add(-blur(c, .8)*k, 22); t.r -= c*k*13; t.add(-blur(pits(84, 5000, 1.3, 6), .7), 24); t.add(noise(85, 220, 1000, .2), 4, 2.5)
    t.cavity(5); c = t.h-blur(t.h, 12); c /= c.std(); t.a = 226-np.clip(c, -2, 2)*13+noise(86, 5, 300, 1)*6; t.save('hide', 22.5)   # its roughness had only two steps
def sand():
    # 1.8 m a tile: a pixel is a grain
    t = Tex('sand').finer(.9, 1.0).flatten(.3, 120); t.r *= .7; t.nx *= .7; t.ny *= .7; g = np.random.default_rng(90); d1, d2, i = cells(91, 260000); v = g.random(260000)[i]; dome = 1-np.clip(d1, 0, 1)**2; t.add(dome, 16); t.r += (v-.5)*13+dome*7
    t.r += np.where(v > .985, 26, np.where(v < .02, -34, 0))*(1-smooth(.35, .6, d1)); t.add(noise(92, 20, 120, .8, 1, 2.6), 10, 2); b = pits(93, 420, 2, 6); t.add(blur(b, .8), 26, 6); t.r += noise(94, 40, 500, .6)*5; t.cavity(3).save('sand', 17)
def cloth():
    # 2/2 twill: warp and weft yarn, every thread a little different, slubs and stray fibres
    t = Tex(rough=214); n = 128; q = S//n; y, x = np.mgrid[0:S, 0:S]; wob = noise(100, 2, 24, 1.2)*1.1; u, v = (x+wob)/q, (y+np.roll(wob, 500, 0))/q; i, j = np.floor(u).astype(int), np.floor(v).astype(int); a, b = u-i-.5, v-j-.5; over = ((i+j) % 4) < 2
    g = np.random.default_rng(101); ph = (((i+j) % 4) % 2 + np.where(over, b, a) + .5)/2; bow = np.sin(np.clip(ph, 0, 1)*np.pi); h = np.sqrt(np.clip(1-(np.where(over, a, b)*2)**2, 0, 1))*.7+bow*.5
    ply = np.sin((np.where(over, b+a*.9, a+b*.9))*2*np.pi*2)*.10; thread = np.where(over, g.normal(size=n)[i % n], g.normal(size=n)[j % n]); slub = np.where(over, noise(102, 1, 200, .6, 40, 1)*0+noise(103, 3, 100, .4, 1, 30), noise(104, 3, 100, .4, 30, 1))
    t.add(h+ply, 150); t.r += (h-.8)*20+thread*.9+slub*1.3+ply*20+noise(105, 200, 1000, .2)*2; f = scratches(106, 1500, 10, 60, None, .3, 1, 1.5); t.r += f*22; t.add(blur(f, .6), 20); t.add(blur(slub, 2), 10); t.a += -h*10+noise(107, 4, 60, 1)*5; t.save('cloth', 13, 1024)
def ripple():
    """Wind ripples, wind toward +u, about 17 a tile: R, G = slope, B = height. Sand waves are a pattern that grows by itself: every
    wave length but one dies out, waves across the wind win, and where two sets meet they fork. Then the wind pushes them over."""
    N = 512; k0 = 17.; ky, kx = np.meshgrid(np.fft.fftfreq(N, 1/N), np.fft.rfftfreq(N, 1/N), indexing='ij'); f = lambda a: np.fft.irfft2(a, (N, N)); K = (kx*kx+ky*ky)/k0**2
    grow = .30-(1-K)**2*1.3-.20*(ky/k0)**2; u = np.random.default_rng(110).standard_normal((N, N))*.1; m = np.random.default_rng(111).standard_normal((N, N)); q = np.hypot(kx, ky); m = f(np.fft.rfft2(m)*(q > 0)*np.exp(-(q/2.6)**2)); m = .26+.20*norm(m); d = .5
    for _ in range(110): u = f((np.fft.rfft2(u+d*(m*u-u**3)))/(1-d*grow))
    h = nd.zoom(np.pad(u, 8, 'wrap'), S//N, order=3, mode='grid-wrap', grid_mode=True)[8*S//N:-8*S//N, 8*S//N:-8*S//N]; h = h/h.std()
    y, x = np.mgrid[0:S, 0:S].astype(np.float32); w = S/k0; x += noise(113, 1, 7, 1.2)*w*.30; b = h
    for _ in range(3): b = nd.map_coordinates(h, [y, x-w*.095*b], order=1, mode='grid-wrap')   # crests lean downwind
    h = blur(b, 4); h = h+noise(112, 10, 90, 1.6)*.07; gx, gy = slope(h, 1); z = 40/max(gx.std(), gy.std())
    c = np.stack([128+gx*z, 128+gy*z, 128+h/h.std()*42], 2).reshape(S//2, 2, S//2, 2, 3).mean((1, 3)); Image.fromarray(np.flipud(c.round().clip(1, 255).astype(np.uint8))).save(f'{OUT}/ripple.png', optimize=True); print('ripple     slope %5.1f %5.1f' % (gx.std()*z, gy.std()*z))
def pan():
    # ground the wind has laid bare: 6 m a tile. Dried mud in plates with curled rims, gravel on top. G is height, so that sand can lie in the cracks
    t = Tex(rough=128); w1, w2 = noise(120, 3, 60, 1.3)*9, noise(121, 3, 60, 1.3)*9; y, x = np.mgrid[0:S, 0:S]; warp = lambda a: nd.map_coordinates(a, [y+w1, x+w2], order=1, mode='grid-wrap')
    d1, d2, i = cells(122, 150); e = warp(d2-d1); plate = np.random.default_rng(123).normal(size=150)[i]; plate = nd.map_coordinates(plate, [y+w1, x+w2], order=0, mode='grid-wrap'); crack = 1-smooth(.02, .15, e+noise(124, 30, 300, .8)*.012); rim = np.exp(-((e-.24)/.13)**2)
    d1, d2, i = cells(125, 1300); e2 = warp(d2-d1); fine = (1-smooth(.0, .11, e2))*smooth(.5, 1.8, noise(126, 2, 9, 1.2))
    h = -crack*1.0+rim*.25-fine*.35+noise(127, 6, 700, 1.0)*.05; t.add(blur(h, 1.2), 210); t.r += plate*6+rim*9-crack*34-fine*16+noise(128, 60, 1000, .4)*4
    d1, d2, i = cells(129, 17000); g = np.random.default_rng(130); has = g.random(17000)[i] < .13*np.exp(noise(131, 2, 8, 1.2)*.8); r = (.18+.26*g.random(17000)**2)[i]; st = np.where(has, np.sqrt(np.clip(1-(d1/r)**2, 0, 1)), 0); t.add(blur(st, .8)*1., 60); t.r += (st > 0)*(g.normal(size=17000)[i]*15-7)   # gravel
    hh = blur(h+st*.7, 1); t.a = 128+hh/hh.std()*34; t.save('pan', 20, 1024)
def value_noise():
    """Four channels of cloud: broad, broad, middle, fine. Same clouds as ever, sharper by one octave."""
    N = 1024
    def one(seed, base):
        r = np.random.default_rng(seed); a = np.zeros((N, N), np.float32); amp = 1.
        for o in range(7):
            n = base*2**o; g = np.pad(r.random((n, n)), ((1, 2), (1, 2)), 'wrap'); u = np.arange(N)*n/N+1; i = u.astype(int); f = u-i; f = f*f*f*(f*(f*6-15)+10)
            a += amp*((g[np.ix_(i, i)]*(1-f)[None]+g[np.ix_(i, i+1)]*f[None])*(1-f)[:, None]+(g[np.ix_(i+1, i)]*(1-f)[None]+g[np.ix_(i+1, i+1)]*f[None])*f[:, None]); amp *= .5
            if o == 5: lo, hi = a.min(), a.max(); m = a.mean()
        a += m-a.mean(); return ((a-lo)/(hi-lo)*255).clip(0, 255).round().astype(np.uint8)
    Image.fromarray(np.stack([one(1, 4), one(2, 4), one(3, 16), one(4, 32)], 2), 'RGBA').save(f'{OUT}/noise.png', optimize=True); print('noise')
def strokes():
    """The painter's hand, laid on whatever the world is made of (shaders/strokes.gdshaderinc): 24 broad dabs a side, small ones here and there, each on top of
    what was there. They follow a swirl, bend a little and run dry at the far end. The swirl turns at least twice across the picture: one great whorl is known again
    wherever the picture comes round, two or three times across a cliff. R: how light this dab is and the marks of its bristles, 0.5 on average.
    G: which load of paint, 0 cool to 1 warm. B, A: slope of the paint. Four channels, so it is the one map graphics memory gets as it is, 5.6 MB: one read has to do."""
    N = 24; g = np.random.default_rng(140); turn = noise(141, 2, 6, 1.2)*1.2; C = [np.full((S, S), v, np.float32) for v in (0, .5, 0)]; hair = noise(142, 40, 700, .35); hair = np.clip(hair*.19+.5, 0, 1)
    def layer(n, share, lift):
        s = S/n; at = [(i, j) for i in range(n) for j in range(n) if g.random() < share]
        for k in g.permutation(len(at)):
            c = (np.array(at[k])+.5+(g.random(2)-.5)*.8)*s; a = turn[int(c[1]) % S, int(c[0]) % S]+(g.random()-.5)*.7; load, hue, bow = g.random(), g.random(), (g.random()-.5)*.45; r = int(s*1.15); X, Y = np.meshgrid(np.arange(-r, r+1), np.arange(-r, r+1)); i = np.ix_((Y[:, 0]+int(c[1])) % S, (X[0]+int(c[0])) % S)
            x, y = (X*np.cos(a)+Y*np.sin(a))/s, (Y*np.cos(a)-X*np.sin(a))/s; y = y+bow*x*x; u, v = g.random(2)*S; h = nd.map_coordinates(hair, [v+y*s*(S/n/85), u+x*s*.07], order=1, mode='grid-wrap')   # long marks along the dab
            wide = .36*np.sqrt(np.clip(1-np.clip(np.abs(x)/1.02, 0, 1)**3.5, 0, 1)); m = np.minimum(wide-np.abs(y)-(h-.5)*.10, .98-np.abs(x)-np.clip(h-.35, 0, 1)*1.5*(x > 0)); on = smooth(0, .035, m)
            rim = np.exp(-((m-.05)/.035)**2)*.35+smooth(0, .07, m); t = (load-.5)*1.4+(h-.5)*1.4*(1-.3*x)   # paint is pushed up along both sides
            for b, new in zip(C, (t, hue, (rim*.55+h*.95)*lift)): b[i] += (new-b[i])*on
    for i in range(3): layer(N, 1, 1.)
    layer(N*2+3, .42, .55)
    half = lambda q: q.reshape(S//2, 2, S//2, 2).mean((1, 3)); t, hue, h = map(half, C); t = np.clip(t-blur(np.tile(t, (2, 2)), 40)[:S//2, :S//2]*.8, -1.1, 1.1); t = (t-t.mean())*52;   # no patches, which would show the repeat
    hue = (hue-hue.mean())*250
    d = lambda ax: (np.roll(h, -1, ax)-np.roll(h, 1, ax))/2; gx, gy = -d(1), d(0); z = 30/np.hypot(gx.std(), gy.std())*1.414/2; soft = lambda a: np.tanh(a*z*1.15/46)*46; q = np.stack([t, hue, soft(gx), soft(gy)], 2); q = np.flipud((q-q.mean((0, 1))+127.5).round().clip(0, 255).astype(np.uint8))
    Image.fromarray(q, 'RGBA').save(f'{OUT}/strokes.png', optimize=True); print('strokes    mean', *q.mean((0, 1)).round(2), ' spread', *q.std((0, 1)).round(1))

ALL = dict(concrete=concrete, metal=metal, rust=rust, rock=rock, cliff=cliff, leather=leather, hide=hide, sand=sand, cloth=cloth, ripple=ripple, pan=pan, noise=value_noise, strokes=strokes)
if __name__ == '__main__':
    for k in sys.argv[1:] or ALL: ALL[k]()
