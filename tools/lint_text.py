"""Finds redundant on-screen text. The rule is in docs/art/interface.md, "Words on screen", and in docs/TEXT.md. Usage: lint_text.py [repo root]"""
import re, sys, os, glob
os.chdir(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# The only places where a small capital label is right: it names a group in a list, or a number that means nothing alone.
HEADINGS = {'"Manna taken"', 'heading', '"Standing"', '"On your network"', 'Data.PROPHECIES[lv].title', '"Open fields"', '"Plans"', '"Writings"'}
# Where King James wording belongs, see docs/TEXT.md: whole files, and single lines by what stands in them.
OLD_FILES = {'scripts/verses.gd', 'scripts/sim/riddles.gd', 'scripts/client/loading.gd', 'scripts/sim/parts/law.gd', 'scripts/client/features/law.gd', 'scripts/news.gd'}
OLD_LINES = ['motto = "', '"DUST THOU ART ', 'name = "Bruise Thy Head"', 'sweat = {name = "Sweat of thy face"', 'feast = {name = "My Cup Runneth Over"', 'const VERSE := {waters', '{hostile = "', '\tneutral = "', '\tfriend = "', 'const AGREES :=', 'const NO_PEACE :=', 'const WAR_VERSE :=']
OLD = re.compile(r"\b(thou|thee|thy|thine|ye|hath|doth|shalt|unto|[a-z]{2,}(?<!be)(?<!te)eth(?<!teeth)(?<!beneath)(?<!something))\b", re.I)
# Made for us, not for players: staged pictures and measurements.
STAGED = {'scripts/client/director.gd', 'scripts/client/stage.gd', 'scripts/client/bench.gd'}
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
for f in ['scripts/data.gd', *sorted(glob.glob('scripts/data/*.gd'))]:
    for i, l in enumerate(open(f), 1):
        m = re.search(r'\bname = ' + STR, l); d = re.search(r'\bdesc = ' + STR, l); p = re.search(r'\bpanel = ' + STR, l)
        if not (m and d) or 'secret' in l: continue
        n += 1; judge(f'{f}:{i}', m[1], d[1])
        if p and p[1] == d[1]: bad.append(f'{f}:{i}: panel is the same as desc, leave it out')
for i, l in enumerate(open('scripts/client/settings.gd'), 1):
    m = re.match(r'\t\w+ = \[' + STR + r'.*, ' + STR + r'\],\s*$', l)
    if m: n += 1; judge(f'scripts/client/settings.gd:{i}', m[1], m[2])
for f in sorted(glob.glob('scripts/client/**/*.gd', recursive=True)):
    for i, l in enumerate(open(f), 1):
        if 'static func caps' in l: continue
        for m in re.finditer(r'UI\.caps\(((?:"[^"]*"|[^,()]|\([^()]*\))*)', l):
            n += 1
            if m[1].strip() not in HEADINGS: bad.append(f'{f}:{i}: small label {m[1].strip()}. Eyebrows are not used. If it really names a group, add it to HEADINGS')
        for m in re.finditer(r'_row\(' + STR + r', UI\.edit\([^,]+, ' + STR, l): n += 1; judge(f'{f}:{i} placeholder', m[1], m[2])
        for m in re.finditer(r'UI\.label\(' + STR, l): n += 1; judge(f'{f}:{i}', '', m[1]) if len(words(m[1])) > 3 else None
for f in sorted(glob.glob('scripts/**/*.gd', recursive=True)):
    if f in OLD_FILES or f in STAGED: continue
    for i, l in enumerate(open(f), 1):
        if l.lstrip().startswith('#') or any(q in l for q in OLD_LINES): continue
        for m in re.finditer(STR + r'|#.*', l):
            if m[1] is None: break
            if ' ' not in m[1]: continue
            n += 1; o = OLD.search(m[1])
            if o: bad.append(f'{f}:{i}: "{o[0]}" is old English. What a player has to understand is plain, see docs/TEXT.md: "{m[1]}"')
        for m in re.finditer(r'toast\(' + STR, l):
            n += 1
            if len(m[1]) > LONG: bad.append(f'{f}:{i}: {len(m[1])} characters, keep it under {LONG}: "{m[1]}"')
for f in sorted(glob.glob('scripts/**/*.gd', recursive=True)):
    for i, l in enumerate(open(f), 1) if f not in STAGED else ():
        m = re.search(r'\.text\s*(?:==|!=)\s*"[^"]', l)
        if m: bad.append(f'{f}:{i}: compares what stands on screen. In another language it reads otherwise: ask a variable, or UI.sure for a second press, see docs/TEXT.md')
for b in bad: print(b)
print(f'text lint ok ({n} checked)' if not bad else f'{len(bad)} redundant or unclear texts'); sys.exit(bool(bad))
