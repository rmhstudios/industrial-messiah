"""Makes every picture the Steam store and library ask for: python tools/trailer/art.py STILLS OUTDIR. STILLS holds wide.png and tall.png,
taken from the living title with --view (docs/CONTRIBUTING.md). Without STILLS
only the icons. Sizes: partner.steamgames.com/doc/store/assets."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
from logo import logo, emblem
PLUM = np.array([58, 35, 73.])
def crop(im, w, h, cx=.5, cy=.5, zoom=1.0):
    k = min(im.width/w, im.height/h)/zoom; cw, ch = w*k, h*k; x = max(0, min(im.width*cx-cw/2, im.width-cw)); y = max(0, min(im.height*cy-ch/2, im.height-ch)); return im.resize((w, h), Image.LANCZOS, (x, y, min(im.width, x+cw), min(im.height, y+ch)))
def name(im, width, x, y):   # x from the left edge, y to the lower edge, both as parts of the picture. x None: in the middle
    im = im.convert('RGBA'); l = logo(int(width)); im.alpha_composite(l, (int((im.width-l.width)/2 if x is None else im.width*x), int(im.height*(1-y)-l.height))); return im.convert('RGB')
def save(im, n, **k): os.makedirs(os.path.dirname(f'{OUT}/{n}') or '.', exist_ok=True); im.save(f'{OUT}/{n}', **k); print(f'{n:44} {im.width}x{im.height}')
if __name__ == '__main__':
    OUT = sys.argv[-1]
    save(emblem(1024), 'icons/icon_1024.png'); save(emblem(512, .22), 'icons/shortcut_icon_512.png'); save(emblem(184).convert('RGB'), 'icons/app_icon_184.jpg', quality=95)
    emblem(256, .22).save(f'{OUT}/icons/shortcut_icon.ico', sizes=[(s, s) for s in (256, 128, 64, 48, 32, 16)]); emblem(1024, .22).save(f'{OUT}/icons/icon.icns')
    if len(sys.argv) < 3: sys.exit()
    wide, tall = [Image.open(f'{sys.argv[1]}/{n}.png').convert('RGB') for n in ('wide', 'tall')]
    # store
    header = name(crop(wide, 920, 430, .5, .62), 400, .03, .05); save(header, 'store/header_capsule.png'); save(name(crop(wide, 1232, 706), 540, .03, .05), 'store/main_capsule.png'); save(name(crop(tall, 748, 896, .4), 620, None, .035), 'store/vertical_capsule.png')
    save(name(crop(wide, 462, 174, .30, .36, 2.0), 262, .02, .12), 'store/small_capsule.png'); save(name(crop(wide, 707, 232, .5, .52), 300, .025, .06), 'store/bundle_header.png')
    a = np.asarray(crop(wide, 1438, 810).filter(ImageFilter.GaussianBlur(2)), np.float32)*.30+PLUM*.42; save(Image.fromarray(a.astype(np.uint8)), 'store/page_background.png')   # dark, the page's white letters stand on it
    # library
    save(name(crop(tall, 600, 900, .40), 520, None, .04), 'library/library_capsule.png'); save(header, 'library/library_header.png'); save(crop(wide, 3840, 1240, .5, .47), 'library/library_hero.png'); save(logo(1280), 'library/library_logo.png'); save(logo(3000), 'logo/logo_large.png')
    # without the name, and for anywhere but Steam
    save(wide, 'art/key_art_3840x2160.jpg', quality=92); save(tall, 'art/key_art_portrait.jpg', quality=92); save(name(crop(wide, 1920, 1080), 830, .03, .05), 'social/banner_1920x1080.png')
