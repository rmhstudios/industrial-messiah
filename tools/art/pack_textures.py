"""Packs CC0 photo textures into single RGBA detail maps so triplanar shading needs one fetch per axis.
R = brightness detail (0.5 = neutral), G/B = tangent normal x/y, A = roughness.
Usage: python tools/art/pack_textures.py SRC_DIR   (SRC_DIR holds <asset>_col/nrm/rgh.jpg from Poly Haven)"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter
src, out = sys.argv[1], os.path.join(os.path.dirname(__file__), '../../assets/textures')
S = 1024
def L(n, k, d=128):
    p = os.path.join(src, f'{n}_{k}.jpg'); return np.asarray(Image.open(p).convert('RGB').resize((S, S), Image.LANCZOS), np.float32) if os.path.exists(p) else np.full((S, S, 3), d, np.float32)
def pack(name, a, gain=1.0, ng=1.0, high=64):
    g = L(a, 'col').mean(2); big = np.tile(g, (3, 3)); lo = np.asarray(Image.fromarray(big.astype(np.uint8)).filter(ImageFilter.GaussianBlur(high)), np.float32)[S:2*S, S:2*S]
    d = 128 + (g - lo) * gain; n = L(a, 'nrm'); nx = 128 + (n[..., 0] - 128) * ng; ny = 128 + (n[..., 1] - 128) * ng; r = L(a, 'rgh', 190).mean(2)
    Image.fromarray(np.stack([d, nx, ny, r], 2).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(out, name + '.png')); print(name, d.std().round(1))
pack('concrete', 'concrete_wall_003', .55, 1.0, 160); pack('metal', 'blue_metal_plate', 1.6, 1.0, 120); pack('rust', 'rusty_metal_02', .55, .8, 120); pack('rock', 'rock_face_03', 1.3, 1.2, 140); pack('cliff', 'cliff_side', 1.0, 1.2, 160)
pack('leather', 'brown_leather', 2.0, 1.2); pack('hide', 'sandstone_cracks', 1.4, 1.5, 120); pack('sand', 'sand_01', .8, .6, 60)
# woven cloth, generated: fine twill with slubs
rng = np.random.default_rng(3); y, x = np.mgrid[0:S, 0:S]; k = 2*np.pi/S; tw = np.sin((x*128 + y*128)*k)*.5 + np.sin((x*256)*k)*np.sin((y*256)*k)*.5
sl = np.asarray(Image.fromarray((rng.random((64, S//4))*255).astype(np.uint8)).resize((S, S), Image.BICUBIC), np.float32)/255 - .5; h = tw*.35 + sl*.9
gx, gy = np.gradient(h)[1], np.gradient(h)[0]; Image.fromarray(np.stack([128+h*38, 128-gx*150, 128+gy*150, 215+h*20], 2).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(out, 'cloth.png'))
# tileable value noise, 4 independent channels, for shaders
def noise(seed, base):
    r = np.random.default_rng(seed); a = np.zeros((512, 512), np.float32); amp = 1.
    for o in range(6):
        n = base*2**o; g = r.random((n, n)); g = np.pad(g, ((1, 2), (1, 2)), 'wrap'); u = np.arange(512)*n/512 + 1; i = u.astype(int); f = u - i; f = f*f*(3-2*f)
        a += amp*((g[np.ix_(i, i)]*(1-f)[None]+g[np.ix_(i, i+1)]*f[None])*(1-f)[:, None] + (g[np.ix_(i+1, i)]*(1-f)[None]+g[np.ix_(i+1, i+1)]*f[None])*f[:, None]); amp *= .5
    return ((a-a.min())/(a.max()-a.min())*255).astype(np.uint8)
Image.fromarray(np.stack([noise(1, 4), noise(2, 4), noise(3, 16), noise(4, 32)], 2), 'RGBA').save(os.path.join(out, 'noise.png'))
