"""The game's logo, drawn from Jost and three shapes of our own. logo(width) gives a transparent picture, emblem(size) the icon."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/fonts/Jost.ttf')
def font(size, wght):
    f = ImageFont.truetype(FONT, size); f.set_variation_by_axes([wght]); return f
def noise(h, w, seed=3):   # a few sizes of grain in one
    r = np.random.default_rng(seed); o = np.zeros((h, w))
    for s, a in [(3, .35), (9, .35), (40, .3)]: o += a*np.asarray(Image.fromarray((r.random((h//s+2, w//s+2))*255).astype(np.uint8)).resize((w, h), 3), float)/255
    return o
def letters(cap=1000):
    """MESSIAH as a mask. A has no bar, I is the spire and stands taller than the rest. Gives mask, x and top of the spire."""
    f = font(int(cap/.70), 560); box = f.getbbox('H', anchor='ls'); k = cap/-box[1]; f = font(int(cap/.70*k), 560); st = int(cap*.150); gap = int(cap*.155); up = int(cap*.62); parts = []; x = gap
    for c in 'MESS|AH':
        if c == '|': parts.append((c, x)); x += int(cap*.235)+gap
        elif c == 'A': parts.append((c, x-int(gap*.35))); x += int(cap*.88)+gap-int(gap*.70)
        else: b = f.getbbox(c, anchor='ls'); parts.append((c, x-b[0])); x += b[2]-b[0]+gap
    im = Image.new('L', (x, cap+up+int(cap*.05)), 0); d = ImageDraw.Draw(im); y = cap+up; spire = None
    for c, px in parts:
        if c == '|': w = int(cap*.235); d.polygon([(px, y), (px, y-int(cap*1.12)), (px+w//2, y-cap-up+int(cap*.03)), (px+w, y-int(cap*1.12)), (px+w, y)], 255); spire = (px+w//2, y-cap-up)
        elif c == 'A': w = int(cap*.88); s = st*1.10; d.polygon([(px, y), (px+w/2-s*.42, y-cap), (px+w/2+s*.42, y-cap), (px+w, y), (px+w-s, y), (px+w/2, y-cap*.74), (px+s, y)], 255)
        else: d.text((px, y), c, 255, f, anchor='ls')
    return im, spire, y, x
def logo(width=1280, sun=True, wear=.5):
    m, sp, base, W = letters(); H = m.height; cap = 1000; top = int(cap*.62)
    f = font(int(cap*.30), 480); word = 'INDUSTRIAL'; ws = [f.getlength(c) for c in word]; L, Rr = int(cap*.155), sp[0]-int(cap*.60)   # it sits over MESS, left of the sun
    gap = (Rr-L-sum(ws))/(len(word)-1); d = ImageDraw.Draw(m); x = L-f.getbbox('I', anchor='ls')[0]
    for c, w in zip(word, ws): d.text((x, top-int(cap*.16)), c, 255, f, anchor='ls'); x += w+gap
    a = np.asarray(m, float)/255; n = noise(H, W); yy = np.linspace(0, 1, H)[:, None]; low = np.clip((np.arange(H)[:, None]-(base-cap*.42))/(cap*.42), 0, 1)
    a = a*np.clip(1-np.clip((n-.80+.26*low**2*wear*2)*14, 0, 1)*low*wear*1.6, 0, 1)   # sand has been at the feet of it
    hi, mid, lo = np.array([255, 246, 228.]), np.array([240, 206, 158.]), np.array([218, 156, 100.]); q = np.clip((np.arange(H)[:, None, None]-top)/cap, 0, 1); col = np.where(q < .5, hi+(mid-hi)*q*2, mid+(lo-mid)*(q*2-1)); col = col*(.90+.2*n[..., None])
    rgba = np.zeros((H, W, 4)); 
    if sun:
        X, Y = np.meshgrid(np.arange(W), np.arange(H)); r = np.hypot(X-sp[0], Y-(top-cap*.06)); s = np.clip((cap*.40-r)/3, 0, 1); cut = np.clip((np.abs(X-sp[0])-cap*.155)/3, 0, 1); flat = np.clip((top-cap*.075-Y)/3+0, 0, 1); s = s*cut*np.where(Y < top-cap*.075, 1, 0)
        g = np.clip((Y-(top-cap*.46))/(cap*.4), 0, 1)[..., None]; sc = np.array([255, 196, 110.])*(1-g)+np.array([214, 92, 38.])*g; rgba[..., :3] = sc; rgba[..., 3] = s*255
    k = a[..., None]; rgba[..., :3] = rgba[..., :3]*(1-k)+col*k; rgba[..., 3] = np.maximum(rgba[..., 3], a*255); im = Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), 'RGBA'); im = im.crop(im.getbbox())
    return im.resize((width, int(im.height*width/im.width)), Image.LANCZOS)
def emblem(size=512, corner=.0):
    S = 1536; Y, X = np.mgrid[0:S, 0:S]/S; sky = np.array([226, 150, 88.])*(1-Y[..., None])+np.array([104, 40, 20.])*Y[..., None]; c = sky.copy(); r = np.hypot(X-.5, Y-.40); c += np.array([255, 170, 90.])*np.exp(-np.clip(r-.25, 0, 1)*7)[..., None]*.45
    s = np.clip((.255-r)*S/2, 0, 1)[..., None]; c = c*(1-s)+np.array([255, 236, 204.])*s
    for h, col in [(.66+.07*np.sin(X*5.0+.6)+.02*np.sin(X*13), (96, 40, 22)), (.78+.06*np.sin(X*4.2+3.1), (44, 18, 12))]: k = np.clip((Y-h)*S/2, 0, 1)[..., None]; c = c*(1-k)+np.array(col, float)*k
    w = .078; k = np.where(np.abs(X-.5) < np.clip((Y-.13)/.17, 0, 1)*w, 1., 0.)*(Y < .84); side = np.where(X > .5, 1.0, .55)[..., None]; c = c*(1-k[..., None])+np.array([20, 11, 10.])*side*k[..., None]
    k = np.clip((Y-(.80+.05*np.sin(X*4.2+3.1)))*S/2, 0, 1)[..., None]; c = c*(1-k)+np.array([38, 15, 10.])*k; im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert('RGBA')
    if corner: m = Image.new('L', (S, S), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, S-1, S-1], int(S*corner), 255); im.putalpha(m)
    return im.resize((size, size), Image.LANCZOS)
