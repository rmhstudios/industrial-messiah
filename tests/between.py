"""tests/between.py DRAWN MADE: folders from `--shot glide`. For each made picture: how far it is from the drawn one (0 to 255, mean), and how far the last drawn picture is, which is what a screen shows without it."""
import re, sys
from pathlib import Path
import numpy as np
from PIL import Image
load = lambda f: np.asarray(Image.open(f).convert("RGB"), dtype=np.float32)
true = {int(re.search(r"_(\d+)\.png", f.name)[1]): f for f in Path(sys.argv[1]).glob("glide_*.png")}
last, held, made, base = None, [], [], []
for f in sorted(Path(sys.argv[2]).glob("glide_*.png")):
    n = int(re.search(r"_(\d+)m?\.png", f.name)[1])
    if n not in true: continue
    a, t = load(f), load(true[n])
    if not f.stem.endswith("m"): last = a; base.append(np.abs(a - t).mean()); continue
    if last is None: continue
    made.append(np.abs(a - t).mean()); held.append(np.abs(last - t).mean()); print(f"{n:3}  made {made[-1]:5.2f}   held {held[-1]:5.2f}")
print(f"mean made {np.mean(made):.2f}  held {np.mean(held):.2f}  drawn pictures of both runs differ by {np.mean(base):.2f}")
