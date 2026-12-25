"""The game's name as a picture: the letters of the menu, with a small sun for the dot. logo(width) is transparent, emblem(eye, size) the icon."""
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
def emblem(eye, size=512, corner=.0):
    im = eye.convert('RGBA').resize((size*2, size*2), Image.LANCZOS)
    if corner: m = Image.new('L', im.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, size*2-1, size*2-1], int(size*2*corner), 255); im.putalpha(m)
    return im.resize((size, size), Image.LANCZOS)
