"""Finds redundant on-screen text. The rule is in docs/ART_GUIDE.md, "Words on screen". Usage: lint_text.py [repo root]"""
import re, sys, os, glob
os.chdir(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# The only places where a small capital label is right: it names a group in a list, or a number that means nothing alone.
HEADINGS = {'"Manna taken"', 'heading', '"Standing"', '"On your network"', 'Data.PROPHECIES[lv].title'}
FILLER = re.compile(r'^(this|toggles?|enables?|disables?|controls?|adjusts?|sets?|changes?|allows?|lets you|used (to|for|by)|click|press here|here you|a list of|shows?|displays?|choose|select|manage|view your)\b', re.I)
UNITS = {'metre', 'meter', 'second', 'percent', 'fps', 'pixel', 'degree', 'minute'}
STOP = set('a an the of for to in on at by and or with your you it its is are be from all every more new'.split())
LONG = 115
def stem(w): return re.sub(r'(ing|ed|es|s|e)$', '', w)
def words(s): return {stem(w) for w in re.findall(r"[a-z0-9]+", s.lower()) if w not in STOP}
bad = []
def judge(where, name, text):
    if text == '': return
    w = words(text)
    if w <= words(name): bad.append(f'{where}: "{text}" only repeats the name "{name}"')
    elif w <= {stem(u) for u in UNITS}: bad.append(f'{where}: "{text}" is only a unit, put it on the value')
    elif FILLER.match(text): bad.append(f'{where}: "{text}" describes the control. Say what a player could not guess, or nothing')
    elif len(text) > LONG: bad.append(f'{where}: {len(text)} characters, keep it under {LONG}: "{text}"')
STR = r'"((?:[^"\\]|\\.)*)"'
n = 0
for i, l in enumerate(open('scripts/data.gd'), 1):
    m = re.search(r'\bname = ' + STR, l); d = re.search(r'\bdesc = ' + STR, l); p = re.search(r'\bpanel = ' + STR, l)
    if not (m and d) or 'secret' in l: continue
    n += 1; judge(f'scripts/data.gd:{i}', m[1], d[1])
    if p and p[1] == d[1]: bad.append(f'scripts/data.gd:{i}: panel is the same as desc, leave it out')
for i, l in enumerate(open('scripts/client/settings.gd'), 1):
    m = re.match(r'\t\w+ = \[' + STR + r'.*, ' + STR + r'\],\s*$', l)
    if m: n += 1; judge(f'scripts/client/settings.gd:{i}', m[1], m[2])
for f in sorted(glob.glob('scripts/client/*.gd')):
    for i, l in enumerate(open(f), 1):
        if 'static func caps' in l: continue
        for m in re.finditer(r'UI\.caps\(((?:"[^"]*"|[^,()]|\([^()]*\))*)', l):
            n += 1
            if m[1].strip() not in HEADINGS: bad.append(f'{f}:{i}: small label {m[1].strip()}. Eyebrows are not used. If it really names a group, add it to HEADINGS')
        for m in re.finditer(r'_row\(' + STR + r', UI\.edit\([^,]+, ' + STR, l): n += 1; judge(f'{f}:{i} placeholder', m[1], m[2])
        for m in re.finditer(r'UI\.label\(' + STR, l): n += 1; judge(f'{f}:{i}', '', m[1]) if len(words(m[1])) > 3 else None
for b in bad: print(b)
print(f'text lint ok ({n} checked)' if not bad else f'{len(bad)} redundant or unclear texts'); sys.exit(bool(bad))
