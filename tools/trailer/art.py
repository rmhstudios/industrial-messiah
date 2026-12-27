"""Makes every picture the Steam store and library ask for: python tools/trailer/art.py OUTDIR. Sizes: partner.steamgames.com/doc/store/assets.
art/ in there holds pictures of the angel behind the seat, by still.gd with --view (docs/CONTRIBUTING.md). Nothing is cut from those."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
from logo import emblem
from emblem import name as logo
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
    # all from the painting of the menu, without its last crumbs at the edges
    wide = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/ui/title.jpg')).convert('RGB').crop((140, 0, 3760, 2036)); T = .76   # T: where the tree stands
    header = name(crop(wide, 920, 430, .5, .62), 400, .03, .04); save(header, 'store/header_capsule.png'); save(name(crop(wide, 1232, 706), 560, .025, .42), 'store/main_capsule.png'); save(name(crop(wide, 748, 896, T), 640, None, .47), 'store/vertical_capsule.png')
    save(name(crop(wide, 462, 174, .5, .62), 236, .02, .03), 'store/small_capsule.png'); save(name(crop(wide, 707, 232, .5, .62), 310, .025, .035), 'store/bundle_header.png')
    a = np.asarray(crop(wide, 1438, 810).filter(ImageFilter.GaussianBlur(2)), np.float32)*.30+PLUM*.42; save(Image.fromarray(a.astype(np.uint8)), 'store/page_background.png')   # dark, the page's white letters stand on it
    # library
    save(name(crop(wide, 600, 900, T), 540, None, .53), 'library/library_capsule.png'); save(header, 'library/library_header.png'); save(crop(wide, 3840, 1240, .5, .62), 'library/library_hero.png'); save(logo(1280), 'library/library_logo.png'); save(logo(3000), 'logo/logo_large.png'); save(logo(3000, True), 'logo/logo_large_light.png')
    save(name(crop(wide, 1920, 1080), 860, .03, .42), 'social/banner_1920x1080.png')
