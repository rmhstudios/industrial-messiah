"""The names of requests and messages are plain strings, and a mistyped one is silently ignored. Finds every request the client sends
that the rules never look for, and every message of the rules that no client code looks for. A name put together at runtime is not checked."""
import re, glob, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
TOKEN = re.compile(r'("""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|#[^\n]*')   # a string, or else a comment
text = []   # the strings of all files. In the code each is replaced by "@its number", so that no bracket or colon in one misleads

def hide(m):
    if not m[1]: return ''
    text.append(m[1].strip('"\'')); return f'"@{len(text) - 1}"' + '\n' * m[1].count('\n')
CODE = {f: TOKEN.sub(hide, open(f).read()) for f in sorted(glob.glob('scripts/**/*.gd', recursive=True) + glob.glob('staging/**/*.gd', recursive=True))}

def split(s, at):   # what stands between the commas from `at`, which is behind an opening bracket, up to its closing one
    depth, last, out = 0, at, []
    for i in range(at, len(s)):
        c = s[i]
        if c in '([{': depth += 1
        elif c in ')]}':
            if not depth: return out + [s[last:i].strip()], i
            depth -= 1
        elif c == ',' and not depth: out.append(s[last:i].strip()); last = i + 1
    return out, len(s)

CALLS = {}   # file -> name of the function -> (where, what stands before the dot, arguments)
for f, s in CODE.items():
    CALLS[f] = {}
    for m in re.finditer(r'\b(\w+)(\.bind)?\(', s):   # with `bind` it is a call that waits, as behind a button
        if s[m.start() - 5:m.start()] == 'func ': continue
        dot = s[m.start() - 1:m.start()] == '.'; owner = re.search(r'\w*$', s[max(0, m.start() - 40):m.start() - 1])[0] if dot else None
        CALLS[f].setdefault(m[1], []).append((m.start(), owner, split(s, m.end())[0], bool(m[2])))

class Func:
    def __init__(self, f, m):
        s = CODE[f]; self.file, self.name = f, m[2]
        params, end = split(s, m.end()); self.params = [re.split(r'[:= ]', p)[0] for p in params]
        eol = s.find('\n', end); eol = len(s) if eol < 0 else eol
        head = re.match(r'\)[^:\n]*:(.*)', s[end:eol])
        if head and head[1].strip(): self.start, self.end = end + 1, eol; return
        self.start, self.end = eol, re.compile(r'(?:\n(?:%s\t[^\n]*|[ \t]*(?=\n|$)))*' % m[1]).match(s, eol).end()
    def body(self): return CODE[self.file][self.start:self.end]
FUNCS = [Func(f, m) for f in CODE for m in re.finditer(r'^(\t*)(?:@\w+(?:\([^)\n]*\))? +)?(?:static )?func (\w+)\(', CODE[f], re.M)]

def names(expr):   # the strings an argument can be: "a", or "a" if ... else "b"
    for part in re.split(r' else ', expr):
        m = re.match(r'&?"@(\d+)"(?:$| if )', part)
        if m: yield text[int(m[1])]

def used(files, base):
    """Every name that is passed on, as (name, file, line). `base`: (function, what it is called on or None for anything, which argument is the name).
    A function that hands one of its own parameters on to those counts as one of them. One with a leading underscore only in its own file."""
    ways = [(c, o, i, None) for c, o, i in base]; done = set()
    def at_place(f, way):
        name, owner, place, own = way
        if own and own != f: return
        for at, on, args, bound in CALLS[f].get(name, []):
            if bound and not (own and name.startswith('_')): continue   # of others, what is bound need not be the parameter in that place
            if own and on is not None or owner == '*' and on is None or owner not in (None, '*', on): continue
            if place < len(args): yield at, args[place]
    grew = True
    while grew:
        grew = False
        for fn in FUNCS:
            if fn.file not in files or not fn.params: continue
            for way in ways[:]:
                for at, arg in at_place(fn.file, way):
                    if fn.start <= at < fn.end and arg in fn.params:
                        i = fn.params.index(arg); key = (fn.file, fn.name, i)
                        if key in done: continue
                        done.add(key); grew = True; ways.append((fn.name, None, i, fn.file))
                        if not fn.name.startswith('_'): ways.append((fn.name, '*', i, None))   # others call it on an object
    out = set()
    for f in files:
        for way in ways:
            for at, arg in at_place(f, way): out.update((n, f, CODE[f].count('\n', 0, at) + 1) for n in names(arg))
    return sorted(out, key=lambda u: (u[1], u[2], u[0]))

def looked_for(files, seeds):
    """Every string that the name is compared with, in the functions that get it: `seeds` (function, its parameter), and those of their own file that they pass it on to."""
    todo, seen, found = list(seeds), set(), set()
    while todo:
        fn, var = todo.pop()
        if (id(fn), var) in seen: continue
        seen.add((id(fn), var)); s = fn.body(); v = r'(?<![\w.])' + re.escape(var)
        for m in re.finditer(v + r' (?:==|!=) "@(\d+)"', s): found.add(text[int(m[1])])
        for m in re.finditer(v + r' (?:not )?in \[([^\]]*)\]', s): found.update(text[int(i)] for i in re.findall(r'"@(\d+)"', m[1]))
        for m in re.finditer(r'^(\t*)[^\n]*?\bmatch ' + re.escape(var) + r':[ \t]*$', s, re.M):
            for line in s[m.end():].split('\n')[1:]:
                tabs = len(line) - len(line.lstrip('\t'))
                if line.strip() and tabs <= len(m[1]): break
                if tabs == len(m[1]) + 1: found.update(text[int(i)] for i in re.findall(r'"@(\d+)"', line.split(':')[0].split(' when ')[0]))
        for m in re.finditer(r'(?<![\w.])(\w+)\(', s):   # and the functions of the same file that get it
            args = split(s, m.end())[0]
            if var in args: todo += [(g, g.params[args.index(var)]) for g in FUNCS if g.name == m[1] and g.file == fn.file and args.index(var) < len(g.params)]
    return found

RULES = [f for f in CODE if f.startswith('scripts/sim/') or f == 'scripts/net.gd']
SEEN = [f for f in CODE if f.startswith(('scripts/client/', 'staging/')) or f in ('scripts/net.gd', 'scripts/online.gd')]
bad = 0
def check(sent, known, what):
    global bad
    for n, f, line in sent:
        if n not in known: bad += 1; print(f'{f}:{line}: {what % n}')

# a) requests: the client asks, the rules answer. Net.send, and whoever hands a name on to it. The screenshots also ask the rules themselves.
clients = [f for f in CODE if not f.startswith('scripts/sim/')]
asked = used(clients, [('send', 'Net', 0)])
for f in clients:
    for at, on, args, _ in CALLS[f].get('request', []):
        if on is not None and len(args) > 1 and re.search(r'^\d+$|\bplayers\[|\.peer$', args[0]): asked += [(n, f, CODE[f].count('\n', 0, at) + 1) for n in names(args[1])]
answered = looked_for(RULES, [(f, f.params[1]) for f in FUNCS if f.file in RULES and f.name == 'request' and len(f.params) > 2]
                           + [(f, p) for f in FUNCS if f.file == 'scripts/net.gd' for p in f.params if p == 'act'])
check(asked, answered, 'request "%s" is sent, and nothing in scripts/sim or net.gd looks for it')
# b) messages: the rules tell, the client shows
told = used(list(CODE), [('call', 'emit', 0), ('emit_message', None, 0), ('_hand', None, 0), ('emit', 'message', 0), ('rpc_id', '_msg', 1)])
heard = looked_for(SEEN, [(f, f.params[0]) for f in FUNCS if f.file in SEEN and f.name in ('on', 'on_message', '_on', 'told', '_msg') and f.params[:1] in (['m'], ['msg'])])
check(told, heard, 'message "%s" is sent, and no client code looks for it')
if '-v' in sys.argv: print(f'requests sent {sorted({a[0] for a in asked})}\nmessages sent {sorted({a[0] for a in told})}')
if not asked or not told: bad += 1; print('lint_names finds no requests or no messages: it no longer knows how they are sent')
print(f'names ok ({len({a[0] for a in asked})} requests, {len({a[0] for a in told})} messages)' if not bad else f'{bad} names nobody answers'); sys.exit(bool(bad))
