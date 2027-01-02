"""A choir that sings words. The voices are Kokoro-82M (hexgrad, Apache 2.0, trained on public-domain, freely licensed and synthetic speech), a model
that speaks. We open it: how long each sound lasts, how high it is and how firm a vowel stays come from the score instead of from the model, so it sings. No singer is copied:
every voice of the choir is a mixture of several of the model's own. KOKORO names the unpacked folder kokoro-multi-lang-v1_0 from
github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models. Needs onnx, onnxruntime, pyworld. Used by songs.py."""
import os, re, hashlib
import numpy as np, pyworld as pw
from keys import midi, hz
FS = 24000; FIRM = 8.8; K = os.environ.get('KOKORO', ''); KEEP = os.environ.get('SING_CACHE', '')   # one frame of the model is 25 ms
_net = []
def net():
    if _net: return _net
    import onnx, onnxruntime as ort; from onnx import helper, TensorProto as T
    m = onnx.load(f'{K}/model.onnx')
    for n in m.graph.node:
        for k, x in enumerate(n.input):
            if n.name == '/Clip' and k == 0: n.input[0] = 'durations'
            elif x == '/If_output_0': n.input[k] = 'pitch'
            elif x == '/If_1_output_0': n.input[k] = 'firm'
    i = next(i for i, n in enumerate(m.graph.node) if '/If_1_output_0' in n.output); m.graph.node.insert(i+1, helper.make_node('Max', ['/If_1_output_0', 'least'], ['firm']))   # a speaker lets go of a long vowel, and it turns to breath
    m.graph.input.extend([helper.make_tensor_value_info('durations', T.FLOAT, None), helper.make_tensor_value_info('pitch', T.FLOAT, [1, None]), helper.make_tensor_value_info('least', T.FLOAT, [1, None])]); o = ort.SessionOptions(); o.enable_cpu_mem_arena = o.enable_mem_pattern = False; o.intra_op_num_threads = int(os.environ.get('THREADS', 2))
    tok = {}
    for l in open(f'{K}/tokens.txt', encoding='utf8'): p = l.rstrip('\n').rsplit(' ', 1); tok[p[0]] = int(p[1])
    names = dict(reversed(p.split('->')) for p in next(p.value for p in m.metadata_props if p.key == 'id2speaker').split(','))
    raw = m.SerializeToString(); del m, n; _net.extend([ort.InferenceSession(raw, o), tok, np.fromfile(f'{K}/voices.bin', 'f4').reshape(-1, 510, 1, 256), {k: int(v) for k, v in names.items()}]); return _net
# ---- how it is said. One reading throughout, the one of the schools: b, k and p soften after a vowel, w is v, q is k, h with a dot is the ch of loch, the ayin a catch
SOUND = {'ts': 'ʦ', 'kh': 'x', 'sh': 'ʃ', 'y': 'j', 'r': 'ɾ', "'": 'ʔ', 'g': 'ɡ'}; LONG = {'x': 5, 'ʃ': 6, 's': 6, 'f': 5, 'h': 4, 'z': 5, 'v': 4, 'm': 4, 'n': 4, 'l': 4, 'j': 3, 'ɾ': 2, 'ʔ': 2, 't': 4, 'k': 4, 'p': 4, 'd': 3, 'ɡ': 3, 'b': 3, 'ʦ': 6}; DUMB = 'ʦxʃsfhtkpʔ'
def sounds(s): return [SOUND.get(q, q) for q in re.findall(r"ts|kh|sh|[a-z']", s)]
def parse(line):
    """'le:B3.1 he:D4.1 -ve:F#4.3' : syllable, note, halves of a second. + joins notes to one syllable, ^ marks the stress, _ ends a word, r.2 is a rest."""
    out = []
    for w in line.split():
        if w.startswith('r.'): out.append((None, [(None, int(w[2:]))], 0, 1)); continue
        s, n = w.split(':'); out.append((s.strip('^_'), [(a.rsplit('.', 1)[0], int(a.rsplit('.', 1)[1])) for a in n.split('+')], '^' in s, '_' in s))
    return out
def phrase(line, step=.5, breath=.32, rng=None, late=0.0, deep=32, move=0):
    """The sounds, their frames and the pitch of a line whose first beat is PRE seconds in."""
    S = parse(line); ph, du, f0, marks = [' '], [24], [], []; t = PRE = .6; plan = []; at = PRE
    for s, notes, st, end in S:
        L = sum(b for _, b in notes)*step
        if s: plan.append([s, notes, st, end, at, at+L])
        at += L
    F = lambda x: int(round(x/.025)); now = 24; tr = []   # frames so far, and what they say
    split = lambda s: (lambda q, i: (q[:i], q[i], q[i+1:]))(sounds(s), next(i for i, c in enumerate(sounds(s)) if c in 'aeiou'))
    parts = [split(p[0]) for p in plan]; ln = lambda q: sum(LONG[c] for c in q)
    ph, du = [], []
    for i, (p, (a, v, z)) in enumerate(zip(plan, parts)):
        if i == 0: lead = F(p[4])-ln(a); now = lead
        for c in a: ph.append(c); du.append(LONG[c]); now += LONG[c]
        gap = i+1 < len(plan) and plan[i+1][4]-p[5] > .01; nxt = parts[i+1][0] if i+1 < len(plan) else []; last = i+1 == len(plan) or gap
        stop = F(p[5]-(breath if last else 0))-(0 if last else ln(nxt)+(1 if p[3] else 0)); start = now; n = max(3, stop-now-ln(z)-(1 if p[2] else 0))
        if p[2]: ph.append('ˈ'); du.append(1); now += 1
        long = n > 18; ph.extend([v, 'ː'] if long else [v]); du.extend([n//2, n-n//2] if long else [n]); now += n; marks.append((p[0], start*.025, now*.025))
        for c in z: ph.append(c); du.append(LONG[c]); now += LONG[c]
        if last and i+1 < len(plan): g = F(plan[i+1][4])-ln(nxt)-now; ph.append(' '); du.append(max(1, g)); now += max(1, g)
        elif p[3] and not last: ph.append(' '); du.append(1); now += 1
    N = lead+sum(du)+12; f = np.zeros(N*2); x = np.arange(N*2)*.0125; R = rng or np.random.default_rng(1); first = None; tgt = np.full(N*2, np.nan)
    for p in plan:
        b = p[4]
        for n, l in p[1]: m = midi(n)+move; k = (x >= b-.03) & (x < b+l*step); tgt[k] = m; b += l*step
    good = np.where(~np.isnan(tgt))[0]; tgt = np.interp(np.arange(N*2), good, tgt[good]); score = tgt.copy()
    w = np.hanning(11); w /= w.sum(); y = np.convolve(np.pad(tgt, 5, 'edge'), w, 'valid'); vib = np.zeros(N*2)
    for i, p in enumerate(plan):
        b = p[4]; L = p[5]-b; q = x-b; k = (q >= -.12) & (q < L)
        if i == 0 or p[4]-plan[i-1][5] > .01 or plan[i-1][5]-plan[i-1][4] > 1.4: y[k] -= .7*np.exp(-np.clip(q[k]+.12, 0, None)/.07)   # it finds the first note from below
        if L >= .9: vib[k] = np.clip((q[k]-.45)/.8, 0, 1)*np.clip((L-q[k])/.2, 0, 1)*deep/100
    y += vib*np.sin(2*np.pi*np.cumsum(5.2+.25*np.sin(x*1.7+R.uniform(0, 6)))*.0125+R.uniform(0, 6)); d = np.convolve(R.standard_normal(N*2+80), np.hanning(81)/9.0, 'valid')[:N*2]; y += d*.05
    f = 440*2**((y-69)/12); k = 0; F0 = f.copy(); edge = [lead]+list(np.cumsum(du)+lead)
    for c, a, b in zip(ph, edge, edge[1:]):
        if c in DUMB: F0[a*2:b*2] = 0
    return ph, [lead]+du+[12], F0, score, marks, PRE
def voice(mix, n):
    _, _, V, who = net(); return sum(w*V[who[k]][min(509, max(n, 60))] for k, w in mix.items())/sum(mix.values())
def mend(y, marks, f0):
    """Where a held vowel has still turned to a whisper it gets its voice back: the same mouth, the pitch of the score, less breath."""
    n = len(y)//120+1; t = np.arange(n)*.005; f = np.interp(t, np.arange(len(f0))*.0125, np.interp(np.arange(len(f0)), np.where(f0 > 0)[0], f0[f0 > 0])).astype(float)
    ap = pw.d4c(y, f, t, FS); m = ap.shape[1]; br = ap[:, m//12:m//3].mean(1); bad = [(a, b) for _, a, b in marks if b-a > .3 and br[(t > a+.05) & (t < b-.03)].mean() > .36]
    if not bad: return y
    sp = pw.cheaptrick(y, f, t, FS); top = np.clip(.10+.75*np.linspace(0, 1, m)**.8, 0, 1); z = pw.synthesize(f, sp, np.minimum(ap, top), FS); z = np.pad(z, (0, max(0, len(y)-len(z))))[:len(y)]; x = np.arange(len(y))/FS
    for a, b in bad: w = np.clip((x-a+.01)/.03, 0, 1)*np.clip((b+.01-x)/.03, 0, 1); y = y*np.cos(w*np.pi/2)+z*np.sin(w*np.pi/2)
    return y
def sing(line, mix, step=.5, seed=1, deep=32, move=0, top=62.5, breath=.32, throat=1.0):
    """The line in that voice, 24 kHz mono, first beat PRE seconds in. Above `top` the model breaks: then it sings lower and is raised, the throat unchanged."""
    key = hashlib.md5(repr((line, sorted(mix.items()), step, seed, deep, move, top, breath, throat, 9)).encode()).hexdigest(); path = f'{KEEP}/{key}.npy'
    if KEEP and os.path.exists(path): return np.load(path)
    R = np.random.default_rng(seed); ph, du, f0, score, marks, PRE = phrase(line, step, breath, R, deep=deep, move=move); net_, tok, _, _ = net(); down = max(0.0, score.max()-top); k = 2**(-down/12)
    edge = np.cumsum(du); least = np.full(edge[-1]*2, -99., 'f4')
    for c, b, n in zip(ph, edge, du[1:]):
        if c in 'aeiouː': least[b*2:(b+n)*2] = FIRM
    y = net_.run(None, {'least': least[None], 'tokens': np.array([[0]+[tok[c] for c in ph]+[0]]), 'style': voice(mix, len(ph)).reshape(1, 256).astype('f4'), 'speed': np.ones(1, 'f4'), 'durations': np.array([du], 'f4'), 'pitch': (f0*k)[None].astype('f4')})[0].reshape(-1).astype(float)
    y = mend(y, marks, f0*k)
    if down > 0 or throat != 1.0:
        q, t = pw.harvest(y, FS, f0_floor=65, f0_ceil=520); q = pw.stonemask(y, q, t, FS); sp = pw.cheaptrick(y, q, t, FS); ap = pw.d4c(y, q, t, FS)
        if throat != 1.0: g = np.clip(np.arange(sp.shape[1])/throat, 0, sp.shape[1]-1); sp = np.stack([np.interp(g, np.arange(sp.shape[1]), r) for r in sp]); sp = np.ascontiguousarray(sp)
        y = pw.synthesize(q/k, sp, ap, FS)
    y = y/(np.sqrt(np.mean(y[np.abs(y) > np.abs(y).max()*.05]**2))+1e-9)*.1
    if KEEP: np.save(path, y)
    return y
