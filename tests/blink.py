"""Reads the pictures of `--shot blink` and lists spots that go dark for a moment and come back: a shadow that blinks, a face that turns black.
python tests/blink.py OUT_PREFIX [-v]    Prints blinks per frame, writes PREFIX_blinks.png where they were."""
import sys, glob, numpy as np
from PIL import Image, ImageFilter
P = sys.argv[1]; F = sorted(glob.glob(P + '_[0-9][0-9][0-9].png')); L = np.stack([np.asarray(Image.open(f).convert('L').filter(ImageFilter.BoxBlur(1)), np.float32) for f in F]); n = len(F); hot = np.zeros(L.shape[1:]); out = []
move = np.array([np.abs(L[i+1] - L[i]).mean() for i in range(n-1)])
for i in range(1, n-1):
    best = np.zeros(L.shape[1:])
    for back in (1, 2, 4):
        for on in (1, 2, 4):
            if i-back < 0 or i+on >= n: continue
            a, b = L[i-back], L[i+on]; lo = np.minimum(a, b); best = np.maximum(best, np.where(np.abs(a-b) < 14, lo - L[i], 0))
    d = best > 38; hot = np.maximum(hot, best); out.append(int(d.sum()))
print('BLINK %-40s frames %d  dark blinks: worst frame %d pixels, all %d.  step between frames: median %.2f worst %.2f (frame %d)' % (P.split('/')[-1], n, max(out or [0]), sum(out), np.median(move), move.max(), int(move.argmax())))
if '-v' in sys.argv: print(out); print(np.round(move, 2).tolist())
base = np.asarray(Image.open(F[n//2]).convert('RGB'), np.float32)*.45; k = np.clip(hot/60, 0, 1)[..., None]; Image.fromarray((base*(1-k) + np.array([255, 40, 200])*k).astype(np.uint8)).save(P + '_blinks.png')
