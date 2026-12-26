"""The game's name as a picture: the letters of the menu, with a small sun for the dot. logo(width) is transparent, emblem(size) the icon."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/fonts/GrenzeGotisch.ttf')
INK, PLUM, GOLD = (255, 250, 240), (58, 35, 73), (255, 196, 84)   # UI.INK, UI.BONE and the halo
def font(size, wght=800): f = ImageFont.truetype(FONT, size); f.set_variation_by_axes([wght]); return f
def strokes(h, w, seed=3):   # soft slanted brush marks, 0 to 1
    r = np.random.default_rng(seed); o = np.zeros((h, w))
    for s, a in [(26, .6), (11, .4)]: o += a*np.asarray(Image.fromarray((r.random((h//s+3, w//(s*6)+3))*255).astype(np.uint8)).resize((w+h//3, h), 3).transform((w, h), Image.AFFINE, (1, .33, 0, 0, 1, 0)), float)/255
    return o
def sun(d, x, y, r, fill, more=0.0, rays=12):
    for i in range(rays):
        a = 2*np.pi*i/rays-np.pi/2; long = r*(2.25 if i % 2 == 0 else 1.85)+more; u, v = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)]); c = np.array([x, y]); w = r*.17+more
        d.polygon([tuple(c+u*(r*1.32-more)+v*w), tuple(c+u*long), tuple(c+u*(r*1.32-more)-v*w)], fill)
    d.ellipse([x-r-more, y-r-more, x+r+more, y+r+more], fill)
def logo(width=1280):
    S, B = 1000, 530; big, small = font(S), font(B); pad = 190; edge = int(S*.050); base = pad+int(B*.66)+int(S*.775); x0 = pad-big.getbbox('M', anchor='ls')[0]
    W = int(big.getlength('Messıah')+pad*2); H = base+pad+int(S*.16); masks = []
    dot = (x0+big.getlength('Mess')+(big.getbbox('ı', anchor='ls')[0]+big.getbbox('ı', anchor='ls')[2])/2, base-S*.655); up = base-int(S*.775)
    for e in (0, edge):
        im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im); d.text((x0, base), 'Messıah', 255, big, anchor='ls', stroke_width=e, stroke_fill=255); d.text((pad-small.getbbox('I', anchor='ls')[0], up), 'Industrial', 255, small, anchor='ls', stroke_width=e, stroke_fill=255); masks.append(im)
    sm = [Image.new('L', (W, H), 0) for _ in range(2)]
    for im, e in zip(sm, (0, edge*.8)): sun(ImageDraw.Draw(im), *dot, S*.062, 255, e)
    a = lambda im: np.asarray(im, float)[..., None]/255
    face, line, s0, s1 = a(masks[0]), a(masks[1]), a(sm[0]), a(sm[1]); line = np.maximum(line, s1); y = np.linspace(0, 1, H)[:, None, None]; g = strokes(H, W)[..., None]
    cream = np.array(INK)-np.array([4., 22, 34])*np.clip((g-.42)*1.5+(y-.45)*.9, 0, 1); gold = np.array(GOLD)+np.array([0., 26, 60])*(g-.3); plum = np.array(PLUM)+np.array([34., 22, 34])*(g-.4)
    c = plum*(1-face)+cream*face; c = c*(1-s0)+gold*s0
    soft = np.asarray(masks[1].filter(ImageFilter.GaussianBlur(26)), float)[..., None]/255*.42; al = line+soft*(1-line); c = (c*line+np.array(PLUM)*soft*(1-line))/np.maximum(al, 1e-4)
    im = Image.fromarray(np.clip(np.concatenate([c, al*255], 2), 0, 255).astype(np.uint8), 'RGBA'); im = im.crop(im.getchannel('A').point(lambda v: 255*(v > 6)).getbbox()); return im.resize((width, round(im.height*width/im.width)), Image.LANCZOS)
def emblem(size=512, corner=.0):
    """A sun that is also a gear and a halo rises over living water. Flat and few shapes, so it still reads at 16 pixels."""
    S = 2048; k = S/1024; t = np.linspace(0, 1, S)[:, None, None]; sky = np.array([255, 211, 204.])*(1-t)+np.array([255, 240, 216.])*t; im = Image.fromarray(np.broadcast_to(sky, (S, S, 3)).astype(np.uint8)).convert('RGBA'); d = ImageDraw.Draw(im); gold, white = (242, 182, 50), (255, 246, 230)
    q = np.linspace(0, 1, 60)[:, None]; bend = lambda a, b, c, e: (1-q)**3*np.array(a)+3*q*(1-q)**2*np.array(b)+3*q*q*(1-q)*np.array(c)+q**3*np.array(e); area = lambda p, c: d.polygon([tuple(v) for v in np.asarray(p)*k], c); ball = lambda r, c: d.ellipse([(512-r)*k, (640-r)*k, (512+r)*k, (640+r)*k], c)
    tooth = np.concatenate([[(-40., 262.)], (1-q)**2*[-18, 398]+2*q*(1-q)*[0, 416]+q*q*[18, 398], [(40., 262.)]])
    for i in range(-3, 4): a = np.pi*i/8; area(tooth@np.array([[np.cos(a), np.sin(a)], [np.sin(a), -np.cos(a)]])+[512, 640], gold)
    ball(280, gold); ball(190, white)
    for y, c in ((640, (124, 199, 242)), (770, (90, 159, 224)), (900, (75, 58, 134))): area(np.concatenate([bend((0, y), (170, y-50), (340, y+50), (512, y)), bend((512, y), (684, y-50), (854, y-50), (1024, y)), [(1024, 1024), (0, 1024)]]), c)
    if corner: m = Image.new('L', (S, S), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, S-1, S-1], int(S*corner), 255); im.putalpha(m)
    return im.resize((size, size), Image.LANCZOS)
