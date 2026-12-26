"""GDScript trap: in `if a: x; if b: y` the next line's `else:` belongs to the INNER if. Finds every such line."""
import re, glob, sys
def strip(s):  # blank out strings and comments
    s = re.sub(r'"(\\.|[^"\\])*"', '""', s); return s.split('#')[0]
def nested(s):  # an inline `if`/`for`/`while` statement after the first colon of the line, outside brackets
    d = 0; seen = False; i = 0
    while i < len(s):
        c = s[i]
        if c in '([{': d += 1
        elif c in ')]}': d -= 1
        elif d == 0 and c == ':' and s[i+1:i+2] != '=': 
            m = re.match(r':\s*(.*)', s[i:]); seen = True; body = s[i+1:]
            q = 0; parts = ['']
            for ch in body:
                if ch in '([{': q += 1
                if ch in ')]}': q -= 1
                if ch == ';' and q == 0: parts.append('')
                else: parts[-1] += ch
            return any(re.match(r'\s*(if|for|while)\b', p) for p in parts)
        i += 1
    return False
bad = 0
for f in glob.glob('scripts/**/*.gd', recursive=True) + glob.glob('tests/**/*.gd', recursive=True) + glob.glob('tools/*.gd'):
    L = open(f).read().split('\n')
    for i, l in enumerate(L[1:], 1):
        m = re.match(r'(\t*)(else|elif)\b', l)
        if not m: continue
        j = i - 1
        while j >= 0 and (not L[j].strip() or len(L[j]) - len(L[j].lstrip('\t')) > len(m[1])): j -= 1
        p = L[j]
        if j == i - 1 and re.match(r'\t*(if|elif|for|while)\b', p) and nested(strip(p)): bad += 1; print(f'{f}:{i+1}: else/elif binds to an inner inline statement on line {j+1}\n    {p.strip()[:150]}')
print('else lint ok' if not bad else f'{bad} suspicious'); sys.exit(bool(bad))
