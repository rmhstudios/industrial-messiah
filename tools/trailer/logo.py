"""The icon of the game: emblem(size). Its name is drawn by emblem.py."""
import numpy as np
from PIL import Image, ImageDraw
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
