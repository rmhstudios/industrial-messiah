"""Makes tools/blender/human.npz: one anatomical body in the rest pose of native/src/figures.rs, joint weights included.
Source: the MakeHuman base mesh, CC0 (docs/ASSETS.md). Only needed again to change the build of the body.
Usage: python tools/blender/human_import.py PATH_TO/makehuman/data"""
import sys, os, json, numpy as np
D = sys.argv[1]
J = ['body','torso','head','cape','armL','foreL','legL','shinL','armR','foreR','legR','shinR','w1','w2','footL','footR']

v, faces, g = [], {}, ''
for l in open(D + '/3dobjs/base.obj'):
    p = l.split()
    if not p: continue
    if p[0] == 'v': v.append([float(x) for x in p[1:4]])
    elif p[0] == 'g': g = p[1]
    elif p[0] == 'f': faces.setdefault(g, []).append([int(q.split('/')[0]) - 1 for q in p[1:]])
v = np.array(v)
def target(f, k):
    for l in open(D + '/targets/macrodetails/' + f + '.target'):
        p = l.split()
        if len(p) == 4 and p[0].isdigit(): v[int(p[0])] += k * np.array([float(x) for x in p[1:]])
for f, k in (('caucasian-male-young', .34), ('african-male-young', .33), ('asian-male-young', .33), ('universal-male-young-averagemuscle-averageweight', .45), ('universal-male-young-maxmuscle-averageweight', .55)): target(f, k)
v = np.stack([-v[:,0], v[:,2], v[:,1]], 1)   # ours: +X right hand, +Y front, Z up
joint = {k[6:]: v[sorted({i for f in q for i in f})].mean(0) for k, q in faces.items() if k.startswith('joint-')}
body = sorted({i for f in faces['body'] for i in f}); lo = v[body,2].min(); hi = v[body,2].max(); S = 1.80 / (hi - lo)
fix = lambda p: (p - [0, 0, lo]) * S
v = fix(v); joint = {k: fix(p) for k, p in joint.items()}; cy = joint['pelvis'][1]; v[:,1] -= cy
for k in joint: joint[k][1] -= cy

W = json.load(open(D + '/rigs/default_weights.mhw'))['weights']
def owner(b):
    s = 'L' if b.endswith('.L') else 'R'
    for k, j in (('upperarm','arm'), ('lowerarm','fore'), ('wrist','fore'), ('finger','fore'), ('metacarpal','fore'), ('upperleg','leg'), ('lowerleg','shin'), ('foot','foot'), ('toe','foot')):
        if b.startswith(k): return j + s
    if b.startswith(('head','jaw','neck02','neck03','eye','oculi','orbicularis','levator','oris','temporalis','risorius','special','tongue','mentalis')): return 'head'
    if b.startswith(('root','pelvis','spine05','spine04')): return 'body'
    return 'torso'
w = np.zeros((len(v), 16)); curl = {}
for b, l in W.items():
    a = np.array(l); i = a[:,0].astype(int); w[i, J.index(owner(b))] += a[:,1]
    if b.startswith('finger'): curl.setdefault((b[-1], b[6], b[8]), np.zeros(len(v)))[i] += a[:,1]
w /= np.maximum(w.sum(1, keepdims=True), 1e-6)

def rot(axis, a):
    x, y, z = axis / np.linalg.norm(axis); c, s = np.cos(a), np.sin(a); K = np.array([[0,-z,y],[z,0,-x],[-y,x,0]]); return np.eye(3) + s*K + (1-c)*K@K
# Fingers close to a loose fist, tip first, so they hold a grip and still look at ease.
for side, s in (('L','l'), ('R','r')):
    for f in '12345':
        J_ = [joint['%s-finger-%s-%d' % (s, f, i)] for i in (1,2,3,4)]; palm = joint['%s-hand-3' % s] if ('%s-hand-3' % s) in joint else joint[s+'-hand']
        along = J_[3] - J_[0]; across = joint[s+'-finger-5-1'] - joint[s+'-finger-2-1']
        for i, a in ((3, .75), (2, .95), (1, .70)) if f != '1' else ((3, .55), (2, .45), (1, .10)):
            m = sum((curl.get((side, f, str(q)), 0) for q in range(i, 4)), np.zeros(len(v))); ax = across if f != '1' else along * 0 + (J_[0] - joint[s+'-elbow'])
            R = rot(ax, a * (1 if side == 'L' else -1)); p = J_[i-1]; v += m[:,None] * (((v - p) @ R.T + p) - v)

P = dict(body=(0,0,.95), torso=(0,0,1.05), head=(0,0,1.58), armR=(.208,0,1.44), foreR=(.238,0,1.16), legR=(.095,0,.95), shinR=(.10,.01,.52), footR=(.10,-.01,.10))
P = {k: np.array(p, float) for k, p in P.items()}; P |= {k[:-1]+'L': p*[-1,1,1] for k, p in P.items() if k[-1] == 'R' and k != 'body'}
print({k: joint[k].round(3).tolist() for k in ('pelvis','spine-3','neck','head','r-shoulder','r-elbow','r-hand','r-upper-leg','r-knee','r-ankle','r-foot-1','r-finger-3-1')})
def seg(a0, a1, b0, b1, twist=0.):
    """Moves a bone a0-a1 onto b0-b1: shift, turn, stretch along the bone."""
    u, t = a1-a0, b1-b0; lu, lt = np.linalg.norm(u), np.linalg.norm(t); u, t = u/lu, t/lt; ax = np.cross(u, t); s = np.linalg.norm(ax); R = rot(ax, np.arctan2(s, u@t)) if s > 1e-6 else np.eye(3)
    St = np.eye(3) + (lt/lu - 1) * np.outer(u, u); M = rot(t, twist) @ R @ St; return lambda q: (q - a0) @ M.T + b0
T = {}
for s, S_, sg in (('l','L',-1), ('r','R',1)):
    sh, el, ha = joint[s+'-shoulder'], joint[s+'-elbow'], joint[s+'-hand']; l2 = np.linalg.norm(ha-el); hand = P['fore'+S_] + np.array([0, .045, -1.]) / np.linalg.norm([0,.045,1.]) * l2
    T['arm'+S_] = seg(sh, el, P['arm'+S_], P['fore'+S_], sg*.35); T['fore'+S_] = seg(el, ha, P['fore'+S_], hand, sg*.55)
    hp, kn, an = joint[s+'-upper-leg'], joint[s+'-knee'], joint[s+'-ankle']; T['leg'+S_] = seg(hp, kn, P['leg'+S_], P['shin'+S_]); T['shin'+S_] = seg(kn, an, P['shin'+S_], P['foot'+S_])
    d = joint[s+'-foot-1'] - an; a = np.arctan2(d[0], d[1]); R = rot(np.array([0,0,1.]), a - sg*.10); k = P['foot'+S_][2] / an[2]; T['foot'+S_] = lambda q, an=an, R=R, k=k, o=P['foot'+S_]: ((q - an) * [1,1,k]) @ R.T + o
hp = (joint['l-upper-leg'] + joint['r-upper-leg'])/2; sh = (joint['l-shoulder'] + joint['r-shoulder'])/2; hd = joint['head']
def trunk(q):
    z = np.interp(q[:,2], [hp[2]-.2, hp[2], sh[2], hd[2], 1.9], [P['body'][2]-.2, P['body'][2], P['armR'][2], 1.60, 1.60+(1.9-hd[2])*1.08]); k = P['armR'][0] / abs(joint['r-shoulder'][0])
    wide = np.interp(q[:,2], [1.2, 1.4, 1.5], [1., k, 1.]); y0 = np.interp(q[:,2], [hp[2], sh[2], hd[2]], [hp[1], sh[1], hd[1]]); return np.stack([q[:,0]*wide, q[:,1]-y0, z], 1)
for k in ('body','torso','head'): T[k] = trunk
out = np.zeros_like(v)
for k, f in T.items(): out += w[:,[J.index(k)]] * f(v)
def grip(s): return np.mean([out[i] for i in body if w[i, J.index('fore'+s)] > .9 and out[i,2] < .92], 0)
print('hands', grip('L').round(3), grip('R').round(3), 'top', out[body,2].max().round(3), 'sole', out[body,2].min().round(3))
np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'human.npz'), v=out.astype(np.float32), w=w.astype(np.float32), **{n: np.array(faces[k], np.int32) for n, k in (('body','body'), ('tights','helper-tights'))}, eyeL=joint['l-eye'], eyeR=joint['r-eye'])
