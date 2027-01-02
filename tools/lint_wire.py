#!/usr/bin/env python3
"""Two builds with the same number that say something else to each other play in a broken world, and `Net.WIRE` is what keeps them apart. This notices
when what is said has changed: which functions are called over the line, which messages and requests there are, and how many values each carries.
tools/wire.txt holds them as they were when somebody last looked, and after which version WIRE was raised.
  lint_wire.py           fails if that list is no longer true
  lint_wire.py --write   writes it anew, and says so if WIRE has to go up first
It cannot see a value that means something else than before. That is up to you."""
import os, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); LIST = 'tools/wire.txt'

def args(s, i):
    """The arguments from the bracket at i on, split at the commas that belong to it."""
    out, deep, at, q = [], 0, i + 1, ''
    while i < len(s):
        c = s[i]
        if q:
            if c == '\\': i += 1
            elif c == q: q = ''
        elif c in '"\'': q = c
        elif c in '([{': deep += 1
        elif c in ')]}':
            deep -= 1
            if deep == 0:
                last = s[at:i].strip()
                return out + [last] if last else out
        elif c == ',' and deep == 1: out.append(s[at:i].strip()); at = i + 1
        i += 1
    return out
def many(x): return str(len(args(x, 0))) if x.startswith('[') and x.endswith(']') and len(args('(' + x + ')', 0)) == 1 and '[' not in tail(x) else '*'
def tail(x):   # what follows the first bracket once it is closed: `[a] if b else []` is no list of one
    deep = 0
    for i, c in enumerate(x):
        deep += c in '([{'; deep -= c in ')]}'
        if deep == 0: return x[i + 1:]
    return ''

def said():
    r = {}
    def put(kind, name, size): r.setdefault((kind, name), set()).add(size)
    for f in subprocess.run(['git', 'ls-files', 'scripts/*.gd'], capture_output=True, text=True).stdout.split():
        if f == 'scripts/client/director.gd': continue   # staged pictures, nobody else is there
        s = re.sub(r'(?m)(^|\s)#.*$', '', open(f, encoding='utf-8').read())
        if f == 'scripts/net.gd':
            for m in re.finditer(r'@rpc\((.*?)\)\s*func (\w+)\((.*?)\) ->', s): put('call', m[2], ', '.join(re.findall(r':\s*(\w+)', m[3])) + ' | ' + m[1].replace('"', ''))
        for pattern, kind in ((r'\bemit\.call(?=\()', 'message'), (r'(?<![\w.])(?:Net\.)?emit_message(?=\()', 'message'), (r'\bNet\.send(?=\()', 'request'), (r'\bguess\.act(?=\()', 'request')):
            for m in re.finditer(pattern, s):
                a = args(s, m.end())
                for name in re.findall(r'^"(\w+)"$', a[0]) if a else []: put(kind, name, many(a[1]) if len(a) > 1 else '0')
    return [f'{k} {n}: {" or ".join(sorted(v))}' for (k, n), v in sorted(r.items())]

def find(f, p): return re.search(p, open(f, encoding='utf-8').read())[1]
wire = int(find('scripts/net.gd', r'const WIRE := (\d+)'))
version = open('VERSION').read().strip() if os.path.exists('VERSION') else find('scripts/data.gd', r'const VERSION := "([^"]+)"')
now = said(); old = open(LIST, encoding='utf-8').read().splitlines() if os.path.exists(LIST) else []
was = re.match(r'WIRE (\d+), raised after (\S+)', old[0]) if old else None
changed = sorted(set(now) ^ set(old[1:]))
if '--write' in sys.argv:
    if was and changed and wire == int(was[1]) and was[2] != version: sys.exit(f'{was[2]} is out with WIRE {wire}, and now something else is said. Raise Net.WIRE by one first, then again')
    raised = was[2] if was and wire == int(was[1]) else version
    open(LIST, 'w', encoding='utf-8').write('\n'.join([f'WIRE {wire}, raised after {raised}'] + now) + '\n'); print(f'{LIST}: {len(now)}'); sys.exit()
if changed or not was or wire != int(was[1]):
    for l in changed[:12]: print(('  new   ' if l in now else '  gone  ') + l)
    sys.exit('What is said over the line has changed: run tools/lint_wire.py --write, and read "Changed messages or saves need no new version" in CLAUDE.md')
print(f'wire ok ({len(now)})')
