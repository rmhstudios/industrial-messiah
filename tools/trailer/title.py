"""title.py WHOLE.png SKY.png : the three pictures of the menu from two renders of tools/trailer/still.gd, one with `--sky x`. See docs/CONTRIBUTING.md."""
import sys, os
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/ui/')
whole, sky = (Image.open(p).convert('RGB') for p in sys.argv[1:3])
whole.save(O + 'title.jpg', quality=93, subsampling=0); sky.resize((2560, 1440), Image.LANCZOS).save(O + 'title_sky.jpg', quality=92, subsampling=0)
W, H = 1920, 1080
a, b = (np.asarray(i.resize((W, H), Image.LANCZOS)).astype(float) for i in (whole, sky))
d = np.abs(a - b).max(2)
cut = np.clip((nd.gaussian_filter(d, 0.8) - 14) / 22, 0, 1)
lab, n = nd.label(cut > 0.3); sizes = nd.sum(cut > 0.3, lab, range(n + 1)); keep = np.isin(lab, np.nonzero(sizes > 5)[0]); cut *= nd.binary_dilation(keep, iterations=3)   # single strokes that fell another way
x = np.linspace(-1, 1, W); top = H - 1 - np.argmax(np.pad(cut, ((1, 0), (0, 0)))[:0:-1] < 0.5, 0); on = np.ones(W, bool)   # from below, the first sky. Trees only ever make it higher
for i in range(40): line = np.polyval(np.polyfit(x[on], top[on], 4), x); on = top > line - (12 if i < 30 else 4)
up = line[None, :] - np.arange(H)[:, None]; grass = np.clip(-up / 40.0, 0, 1)
r, g, bl = a[..., 0], a[..., 1], a[..., 2]; leaf = ((r > g * 1.10) | (g > r * 1.12)) & (cut > 0.3) & (up > 0)
sway = nd.gaussian_filter(np.clip(nd.gaussian_filter(leaf.astype(float), 9) * 1.5, 0, 1), 6) * np.clip(up / 260.0, 0, 1)   # what stands on the hill stands still at its foot
Image.fromarray((np.dstack([cut, sway, grass]) * 255).round().astype('uint8')).save(O + 'title_cut.png', optimize=True)
