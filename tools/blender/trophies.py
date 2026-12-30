"""What the captains and the crooked serpent leave for the home: python3 tools/blender/trophies.py [name ...]
Each is a building, see Data.TROPHIES. Their shapes are those of the keeps and of the shed skin."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import keeps as K, keeps_agag as A, keeps_nimrod as N, keeps_tubal as T, serpent as S
from keeps import *
OUT = os.path.join(os.path.dirname(__file__), '../../assets/models'); TROPHIES = {}
def model(f): TROPHIES[f.__name__] = f; return f

@model
def trophy_bed(M):
    """The bedstead of Og, at a size that stands in a room."""
    K.bed(M); M.size = .68
@model
def trophy_veils(M):
    """Three lengths on a rod between two posts, 6 m wide. The cloth is a part of its own: it moves in the wind, from the rod at 3.9 m down."""
    M.fine = 9; M.floor = .7; S_ = Stone(M, 'stone', 3); [S_.box((s*2.75,0,-.1), .24, .34, .42, cham=.05) for s in (-1, 1)]; S_.box((0,0,-.15), 2.55, .62, .40, cham=.07); S_.done()
    for s in (-1, 1): M.lathe('gild', (s*2.75,0,.2), [(.11,0),(.07,.25),(.06,3.7),(.13,3.85),(.05,3.95),(.14,4.15),(.02,4.42)], 8)
    M.tube('gild', [(-2.75,0,3.9),(2.75,0,3.9)], .055, 8)
    M.part('cloth', fine=.22)
    for i, (m, hem) in enumerate((('lilac','house'), ('house','lilac'), ('lilac','house'))):
        x = -2.5+1.72*i; A.fall(M, lambda a, b, m=m, hem=hem: hem if b >= 7 or a in (0, 9) else m, x, x+1.56, 0, 3.86, .45+.12*(i % 2), 5+i, wave=.10, n=10, k=9, torn=.18)
@model
def trophy_antlers(M):
    """A doorway of two trunks with a crown of antlers, 3.6 m between the posts. Three hooks under the lintel, see the feature `trophies`."""
    M.fine = 9; M.floor = .5
    for s in (-1, 1):
        N.log(M, (s*1.75,0,-.3), (s*1.68,0,3.45), .24, 'iris', 8, s+3, .19); N.lash(M, (s*1.69,0,3.0), .23); S_ = Stone(M, 'ash', 4+s); S_.box((s*1.75,0,-.2), .38, .42, .42, cham=.06, lump=.04); S_.done()
        for z in HOOKS: M.tube('tooth', [V(s*1.66,.14,z-.07), V(s*1.52,.34,z-.10), V(s*1.50,.40,z+.04)], .045, 6, .022)
    N.log(M, (-2.05,0,3.45), (2.05,0,3.45), .22, 'iris', 8, 2); N.trophy(M, V(0,.2,3.55), .72)
    for s in (-1, 1): N.antler(M, V(s*.55,.04,3.55), s, .80, -.12, 0, 'tooth', 7, 5)
HOOKS = (3.02, 2.62, 2.22)
@model
def trophy_anvil(M):
    """The anvil of Tubal-cain on its stump of iron, with the hammer he left on it."""
    T.tubal_anvil(M); K.B(M, 'leather', (.62,.30,1.50), (.12,.95,.12), rot=(0,0,-32), bevel=.03); K.B(M, 'dark', (.40,-.05,1.49), (.62,.34,.32), rot=(0,0,-32), bevel=.06); M.size = .9
@model
def trophy_skin(M):
    """The shed skin of serpent.sloughed, forty metres of it, pressed flat and laid out in three runs, so that it has room on 18 by 18 m."""
    S.FAR = False; S.sloughed(M); a, r = 6.5, 3.25; run = [a, pi*r, a, pi*r, a]; whole = sum(run)
    def path(s):
        for i, l in enumerate(run):
            if s <= l or i == 4: break
            s -= l
        y = (-2*r, -2*r, 0, 0, 2*r)[i]
        if i % 2 == 0: d = -1 if i == 2 else 1; return V(-d*a/2+d*s, y, 0), V(d, 0, 0)
        side_ = 1 if i == 1 else -1; t = s/r; return V(side_*(a/2+r*sin(t)), y+r-r*cos(t), 0), V(side_*cos(t), sin(t), 0)
    for p in M.parts.values():
        for v in p['bm'].verts:
            c = v.co+p['at']; u = (20-c.y)/40; off = c.x-(3.6*sin(u*7.3)+1.3*sin(u*17.0)); q, d = path(min(max(u, 0), 1)*whole); d = d.normalized()
            v.co = q+V(-d.y, d.x, 0)*(-off*.66)+d*(u-min(max(u, 0), 1))*whole+V(0, 0, c.z*.22)-p['at']

if __name__ == '__main__':
    for n in ([k for k in TROPHIES if k in sys.argv[1:]] or TROPHIES):
        camps.FAR = False; R_ = random.seed(4); M = Model(n); TROPHIES[n](M); report(M, OUT)
