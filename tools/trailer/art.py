"""Makes every picture the Steam store and library ask for: python tools/trailer/art.py STILLS OUTDIR. STILLS holds hero.png, wide.png and
tall.png, the shots art_hero, art_wide and art_tall, and quiet.png, a landscape. All from film.sh --png. Sizes: partner.steamgames.com/doc/store/assets."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from logo import logo, emblem
SRC, OUT = sys.argv[1:3]
def grade(im, ex=.98):
    a = np.asarray(im.convert('RGB'), np.float32)/255*ex; hot = np.clip(a-.62, 0, 1); s = Image.fromarray((np.clip(hot, 0, 1)*255).astype(np.uint8)); w = im.width
    a = a+np.asarray(s.filter(ImageFilter.GaussianBlur(w/50)), np.float32)/255*np.array([.45, .28, .15]); a = a*1.16/(1+a*.16); a = a+.34*(a-.40)*np.clip(1-np.abs(2*a-1)**2, 0, 1); g = a.mean(2, keepdims=True); k = np.clip(1-g*2.4, 0, 1)
    a = g+(a-g)*1.0; a = a*(1-k*.25)+(g*np.array([.84, 1.02, 1.12])+np.array([.004, .010, .016]))*k*.25; return Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8))
def sun(im, cx, cy, a=.5):   # the haze around the low sun, which stands behind the worm
    X, Y = np.meshgrid((np.arange(im.width)/im.width-cx)*im.width/im.height, np.arange(im.height)/im.height-cy); g = np.exp(-(np.hypot(X, Y*1.25)/.30)**1.15)[..., None]*np.array([1.0, .60, .26])*a; b = np.asarray(im, np.float32)/255; return Image.fromarray(((1-(1-b)*(1-g*(.35+.65*np.clip(b.mean(2, keepdims=True)*2.2, 0, 1))))*255).astype(np.uint8))
def crop(im, w, h, cx=.5, cy=.5, zoom=1.0):
    k = min(im.width/w, im.height/h)/zoom; cw, ch = w*k, h*k; x = max(0, min(im.width*cx-cw/2, im.width-cw)); y = max(0, min(im.height*cy-ch/2, im.height-ch)); return im.resize((w, h), Image.LANCZOS, (x, y, min(im.width, x+cw), min(im.height, y+ch)))
def shade(im, y0, y1, a):   # darker towards y1, so that the name stands out
    y = np.arange(im.height)/im.height; k = np.clip((y-y0)/(y1-y0), 0, 1)[:, None, None]; k = k*k*(3-2*k)*a; return Image.fromarray((np.asarray(im, np.float32)*(1-k)+np.array([20, 9, 6.])*k).astype(np.uint8))
def dusk(im, a=.80):   # night comes from the left, where the name goes
    X, Y = np.meshgrid(np.arange(im.width)/im.width, np.arange(im.height)/im.height); k = np.clip(1-(X-.10)/.58, 0, 1); k = (k*k*(3-2*k)*a+.25*np.clip(np.hypot(X-.72, (Y-.5)*.8)-.35, 0, 1))[..., None]; return Image.fromarray((np.asarray(im, np.float32)*(1-k)+np.array([24, 11, 9.])*k).astype(np.uint8))
def name(im, width, cx, cy, glow=.8):
    l = logo(int(width)); x, y = int(im.width*cx-l.width/2), int(im.height*cy-l.height/2); m = Image.new('L', im.size, 0); m.paste(l.getchannel('A'), (x, y)); m = m.filter(ImageFilter.GaussianBlur(im.width/60)); d = Image.new('RGB', im.size, (18, 7, 4)); im = Image.composite(d, im, m.point(lambda v: int(min(255, v*1.5)*glow))); im.paste(l, (x, y), l); return im
def save(im, n, **k): os.makedirs(os.path.dirname(f'{OUT}/{n}') or '.', exist_ok=True); im.save(f'{OUT}/{n}', **k); print(f'{n:44} {im.width}x{im.height}')
if __name__ == '__main__':
    hero, wide, tall, quiet = [grade(Image.open(f'{SRC}/{n}.png')) for n in ('hero', 'wide', 'tall', 'quiet')]; hero = sun(hero, .5, .74); wide = sun(wide, .5, .70); tall = sun(tall, .5, .72)
    left = lambda im, w, cx, cy=.5: name(dusk(im), w, cx, cy); high = lambda im, w: name(shade(im, .34, -.12, .85), w, .5, (w*.243/im.height)/2+.05)
    # store
    save(left(crop(wide, 920, 430, .335, .5), 520, .335), 'store/header_capsule.png'); save(left(crop(wide, 1232, 706, .395, .5), 600, .285), 'store/main_capsule.png'); save(high(crop(tall, 748, 896), 545), 'store/vertical_capsule.png')
    save(name(crop(hero, 462, 174, .5, .36, 1.1).filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: int(v*.45)), 440, .5, .5, .5), 'store/small_capsule.png'); save(left(crop(wide, 707, 232, .40, .45, 1.12), 350, .30), 'store/bundle_header.png')
    a = np.asarray(crop(quiet, 1438, 810).filter(ImageFilter.GaussianBlur(1.5)), np.float32)*.34+np.array([14, 9, 9.])*.66; save(Image.fromarray(a.astype(np.uint8)), 'store/page_background.png')
    # library
    save(high(crop(tall, 600, 900), 505), 'library/library_capsule.png'); save(left(crop(wide, 920, 430, .335, .5), 520, .335), 'library/library_header.png')
    save(crop(wide, 3840, 1240), 'library/library_hero.png'); save(logo(1280), 'library/library_logo.png'); save(logo(3000), 'logo/logo_large.png')
    # icons
    save(hero, 'art/key_art_3840x2160.png'); save(tall, 'art/key_art_portrait.png')
    save(emblem(1024), 'icons/icon_1024.png'); save(emblem(512, .22), 'icons/shortcut_icon_512.png'); save(emblem(184).convert('RGB'), 'icons/app_icon_184.jpg', quality=95)
    emblem(256, .22).save(f'{OUT}/icons/shortcut_icon.ico', sizes=[(s, s) for s in (256, 128, 64, 48, 32, 16)]); emblem(1024, .22).save(f'{OUT}/icons/icon.icns')
    # social: a wide banner with room for the name, not for Steam itself
    save(left(crop(wide, 1920, 1080, .40, .5), 940, .29), 'social/banner_1920x1080.png')
