"""The rules run on the server and must not lean on what only a client has. Finds every class, autoload or path of scripts/client, scripts/rt or staging that they name."""
import re, glob, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
RULES = glob.glob('scripts/sim/**/*.gd', recursive=True) + ['scripts/data.gd', 'scripts/tiers.gd', 'scripts/verses.gd', 'scripts/look.gd']
names = set(re.findall(r'^(\w+)="\*?res://scripts/(?:client|rt)/', open('project.godot').read(), re.M))
for f in glob.glob('scripts/client/**/*.gd', recursive=True) + glob.glob('scripts/rt/**/*.gd', recursive=True) + glob.glob('staging/**/*.gd', recursive=True):
    names.update(re.findall(r'^class_name +(\w+)', open(f).read(), re.M))
NAME = re.compile(r'(?<![\w.])(?:' + '|'.join(sorted(names)) + r')\b')
PATH = re.compile(r'(?:res://scripts|\.\.)/(?:client|rt)/[\w./]*|res://staging/[\w./]*')
TOKEN = re.compile(r'("""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|#[^\n]*')   # a string, or else a comment
bad = 0
for f in sorted(RULES):
    t = open(f).read(); found = []
    for m in TOKEN.finditer(t):
        for p in PATH.finditer(m[1] or ''): found.append((t.count('\n', 0, m.start()) + 1, p[0]))
    code = TOKEN.sub(lambda m: '""' + '\n' * m[1].count('\n') if m[1] else '', t)
    for i, l in enumerate(code.split('\n'), 1): found += [(i, m[0]) for m in NAME.finditer(l)]
    for i, what in found: bad += 1; print(f'{f}:{i}: the rules name {what}, which belongs to the client')
print('layers ok' if not bad else f'{bad} places where the rules lean on the client'); sys.exit(bool(bad))
