"""One small texture for every plate of the interface (shaders/plate.gdshader), cut from the scans the world uses.
Red: grain of cast iron, green: grain of sandstone, blue: soft blotches for wear and dust. Tiles in both directions.
Usage: python3 tools/art/ui_cast.py"""
import os
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/textures/'); N = 512

def flat(name, blur):
    """Brightness without the large patches, spread over the whole range."""
    a = np.asarray(Image.open(D + name).convert('L').resize((N, N), Image.LANCZOS), float); f = np.fft.fft2(a); y, x = np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N), indexing='ij')
    low = np.exp(-(x * x + y * y) * (np.pi * blur) ** 2); g = a - np.real(np.fft.ifft2(f * low)); g /= g.std() + 1e-6; return np.clip(0.5 + g * 0.17, 0, 1)
def clouds(seed):
    """Tiling noise whose strength falls with frequency."""
    r = np.random.default_rng(seed).normal(size=(N, N)); y, x = np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N), indexing='ij'); k = np.hypot(x, y); k[0, 0] = 1.0
    c = np.real(np.fft.ifft2(np.fft.fft2(r) * k ** -1.45 * (k > 1.5 / N))); c = np.argsort(np.argsort(c.ravel())).reshape(N, N) / (N * N - 1.0); return c   # every value equally often
im = np.dstack([flat('metal.png', 60), flat('concrete.png', 60), clouds(3)]); Image.fromarray((im * 255 + 0.5).astype('uint8')).save(D + 'ui_cast.png')
