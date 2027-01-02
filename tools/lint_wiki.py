"""Finds what is wrong with docs/wiki: dead links and pictures, pages nobody can reach, pages without a source, rules and numbers no page tells of, places scripts/wiki.gd opens that are gone.
The first line of a page names what it was written from: <!-- from: scripts/sim/parts/fruit.gd Data.FRUIT -->. Usage: lint_wiki.py [repo root]"""
import re, sys, os, glob
os.chdir(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
W = 'docs/wiki'
# Parts and numbers of Data that no player needs to read about. Everything new belongs on a page instead.
SKIP = set('''VERSION CELL TICK TOP RULE_HELP RULE_SAID MODS NOT_ALONE STOP_NAMES CHARIOT_NAMES LENT CATS FLIES BIG SOLD_AT OLD_STEPS HUB_DOES SIGN'''.split())
bad = []
def slug(h):
    h = re.sub(r'<[^>]+>|[`*]', '', h); h = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', h).strip().lower()
    return re.sub(r'[^\w\- ]', '', h).replace(' ', '-')
def anchors(t):
    seen, r = {}, set()
    for h in re.findall(r'^#{1,6} +(.+?) *$', t, re.M):
        s = slug(h); n = seen.get(s, 0); seen[s] = n + 1; r.add(s if n == 0 else f'{s}-{n}')
    return r
text = {os.path.relpath(f): open(f, encoding='utf-8').read() for f in sorted(glob.glob(W + '/*.md'))}
links, used, told = {}, set(), ''
for f, t in text.items():
    links[f] = set(); m = re.match(r'<!-- from: (.+?) -->\n', t)
    if m: told += ' ' + m[1]
    elif os.path.basename(f) != 'README.md': bad.append(f'{f}: the first line must say what it was written from')
    if m:
        for s in m[1].split():
            if not s.startswith(('Data.', 'Tiers.')) and not os.path.exists(s): bad.append(f'{f}: written from {s}, which is gone')
    for u in re.findall(r'\]\(([^)\s]+)\)', t) + re.findall(r'(?:src|href)="([^"]+)"', t):
        if re.match(r'[a-z]+:', u): continue
        path, _, a = u.partition('#'); q = os.path.normpath(os.path.join(os.path.dirname(f), path)) if path else f
        if q.startswith('..'): continue   # ../../releases on GitHub
        if not os.path.exists(q): bad.append(f'{f}: {u} leads nowhere'); continue
        links[f].add(q); used.add(q)
        if a and q.endswith('.md') and a not in anchors(open(q, encoding='utf-8').read()): bad.append(f'{f}: {u} names no heading')
    for u in re.findall(r'!\[\]\(([^)]+)\)', t): bad.append(f'{f}: {u} needs words for who cannot see it')
seen, todo = set(), [W + '/README.md']
while todo:
    f = todo.pop()
    if f in seen or f not in links: continue
    seen.add(f); todo += links[f]
bad += [f'{f}: no way leads there from {W}/README.md' for f in text if f not in seen]
bad += [f'{f}: no page shows it' for f in sorted(glob.glob(W + '/img/*')) if os.path.normpath(f) not in used]
bad += [f'{p}: no page of {W} is written from it' for p in sorted(glob.glob('scripts/sim/parts/*.gd')) if p not in told.split() and os.path.basename(p)[:-3] not in SKIP]
data = ''.join(open(f, encoding='utf-8').read() for f in ['scripts/data.gd', *sorted(glob.glob('scripts/data/*.gd'))])   # Data and all that it extends
names = re.findall(r'^(?:const|static var) ([A-Z][A-Z_]+)\b', data, re.M)
bad += [f'Data.{n}: no page of {W} is written from it' for n in names if n not in SKIP and n not in ('KEYS', 'IDX') and f'Data.{n}' not in told.split()]
numbers = re.findall(r'^const ([A-Z][A-Z_]+)\b', open('scripts/tiers.gd', encoding='utf-8').read(), re.M)
bad += [f'Tiers.{n}: no page of {W} is written from it' for n in numbers if f'Tiers.{n}' not in told.split()]
# What the game opens the wiki at (scripts/wiki.gd) has to be there, and every building must be in it.
code = open('scripts/wiki.gd', encoding='utf-8').read()
places = dict(re.findall(r'^const (BUILDINGS|THINGS|BEASTS|WINDOWS|FEATURES|ITEMS) := (\{.*?\}|"[^"]*")$', code, re.M | re.S))
for u in sorted(set(re.findall(r'"([^"]+)"', ' '.join(places.values())))):
    p, _, a = u.partition('#'); q = os.path.normpath(f'{W}/{p}.md')
    if q not in text or p == 'README' or (a and a not in anchors(text[q])): bad.append(f'scripts/wiki.gd: {u} leads nowhere')
built = re.search(r'^const BUILDINGS := \{(.*?)^\}', data, re.M | re.S)[1]
bad += [f'Data.BUILDINGS.{k}: no row in Wiki.BUILDINGS' for k in re.findall(r'^\t(\w+) = \{', built, re.M) if not re.search(rf'\b{k} = "', places.get('BUILDINGS', ''))]
for b in bad: print(b)
print(f'wiki ok ({len(text)} pages)' if not bad else f'{len(bad)} faults in the wiki'); sys.exit(bool(bad))
