"""A leading `_` says "only for this file and the scripts that extend it". Finds every place in scripts/ that reaches into another file's
name, with a dot or by a string. What a receiver is, the text mostly does not say: `x._name` is a fault unless x is self or super, or the
file declares `_name` itself and x is not clearly of another class. tests/ and tools/ may look inside."""
import re, glob, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# Staging code, which gets its own folder soon: it puts the game into a pose and takes pictures or times of it, and may look inside like a test.
STAGING = {'scripts/client/bench.gd', 'scripts/client/director.gd', 'scripts/client/stage.gd'}
# The engine's own virtual functions: anybody may call them.
ENGINE = {'_init', '_static_init', '_ready', '_process', '_physics_process', '_enter_tree', '_exit_tree', '_notification', '_input', '_unhandled_input',
          '_unhandled_key_input', '_shortcut_input', '_gui_input', '_draw', '_get', '_set', '_to_string', '_get_property_list', '_get_minimum_size',
          '_has_point', '_make_custom_tooltip', '_get_drag_data', '_can_drop_data', '_drop_data', '_initialize', '_finalize', '_render_callback'}
TOKEN = re.compile(r'("""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|#[^\n]*')   # a string, or else a comment
DECL = re.compile(r'^(\t*)(?:@\w+(?:\([^)\n]*\))? +)*(?:static )?(?:func|var|const|signal|enum|class) +(_\w+)', re.M)
DOT = re.compile(r'((?:\w+(?:\("\w*"\))?\.)*\w*)([)\]"]?)\s*\.(_\w+)')
BY_NAME = re.compile(r'(?:(\w+)\.)?\b(call|call_deferred|callv|has_method|has_signal|emit_signal|get|set|set_deferred|rpc|rpc_id|tween_property|Callable)\(\s*(?:[\w.]+,\s*)?[&^]?["\'](_\w+)["\'] *[,)]')

FILES = sorted(f.replace('\\', '/') for f in glob.glob('scripts/**/*.gd', recursive=True))
TEXT = {f: open(f, encoding='utf-8').read() for f in FILES}

def bare(m):   # a string that is one word stays, so that feature("id") can be read. Of all others only the lines are left
    if not m[1]: return ''
    return m[1] if re.fullmatch(r'["\']\w*["\']', m[1]) else '""' + '\n' * m[1].count('\n')
CODE = {f: TOKEN.sub(bare, TEXT[f]) for f in FILES}   # neither words nor comments
CLASSES = {m[1]: f for f in FILES for m in re.finditer(r'^class_name +(\w+)', CODE[f], re.M)}
if os.path.exists('project.godot'): CLASSES.update(re.findall(r'^(\w+)="\*?res://(scripts/[\w/]+\.gd)"', open('project.godot', encoding='utf-8').read(), re.M))

def chain(f):   # the file and those it extends
    out = []
    while f in TEXT and f not in out:
        out.append(f); m = re.search(r'^(?:class_name +\w+ +)?extends +(?:"res://([^"]+)"|(\w+))', TEXT[f], re.M)
        f = m and (m[1] or CLASSES.get(m[2]))
    return out

def own(f):   # every name the file may use: declared by a class in it or by one that it extends. Not the locals of functions
    names = set()
    inner = [g for f_ in chain(f) for m in re.finditer(r'^\t*class +\w+ +extends +"res://([^"]+)"', TEXT[f_], re.M) for g in chain(m[1])]   # of its inner classes
    for g in chain(f) + inner:
        inside = [0]   # how far the members of each open class are indented
        for line in CODE[g].split('\n'):
            if not line.strip(): continue
            tabs = len(line) - len(line.lstrip('\t'))
            while tabs < inside[-1]: inside.pop()
            if tabs == inside[-1]:
                m = DECL.match(line)
                if m: names.add(m[2])
                if re.match(r'\t*(?:@\w+(?:\([^)\n]*\))? +)*(?:static +)?(?:var|const|signal)\b', line): names.update(re.findall(r'; *(?:static +)?(?:var|const|signal) +(_\w+)', line))   # `var a := 0; var _b := 1`
            if re.match(r'\t*class +\w+', line): inside.append(tabs + 1)
    return names

# The members of all scripts that have one type wherever they are declared, so that `w.hud` is known to be the HUD.
MEMBERS = {}
for f in FILES:
    for line in CODE[f].split('\n'):
        if line.startswith(('\t', ' ')): continue   # locals
        for name, kind, made in re.findall(r'\bvar +(\w+)(?: *: *([A-Z]\w*)| *:= *([A-Z]\w*)\.new\()?', line):
            MEMBERS.setdefault(name, set()).add(CLASSES.get(kind or made))

def stranger(f, expr):   # True if the receiver is clearly something of another class than this file's
    part = re.search(r'(?<!\w)(?:parts\.(\w+)|feature\("(\w+)"\))$', expr)
    x = re.search(r'\w*$', expr)[0]
    if part: kinds = {f'scripts/sim/parts/{part[1]}.gd' if part[1] else f'scripts/client/features/{part[2]}.gd'}
    elif not x: return False
    elif x in CLASSES: kinds = {CLASSES[x]}
    elif '.' in expr: kinds = MEMBERS.get(x, set())
    else: kinds = {CLASSES.get(m[1] or m[2]) for m in re.finditer(r'\b%s *(?:: *([A-Z]\w*)|:= *([A-Z]\w*)\.new\()' % re.escape(x), CODE[f])}   # a local or a member, typed
    return len(kinds) == 1 and None not in kinds and not any(k in chain(f) or f in chain(k) for k in kinds)

def faults():
    for f in FILES:
        if f in STAGING: continue
        mine = own(f)
        for i, line in enumerate(CODE[f].split('\n'), 1):
            for m in DOT.finditer(line):
                x, closing, name = m[1], m[2], m[3]
                call = re.search(r'(?:\w+\.)*feature\("\w*"$', line[:m.start(2)]) if closing == ')' else None
                if call: x, closing = call[0] + ')', ''
                if name in ENGINE or not closing and (x in ('self', 'super') or x.isdigit()): continue
                if name not in mine or not closing and x and stranger(f, x): yield f, i, x + closing, name
        for m in BY_NAME.finditer(TEXT[f]):
            x, how, name = m[1], m[2], m[3]
            if name in ENGINE or name in mine or not any(name in own(g) for g in FILES): continue
            yield f, TEXT[f].count('\n', 0, m.start()) + 1, f'{how}("' + (x or ''), name

if __name__ == '__main__':
    bad = 0
    for f, i, x, name in faults():
        bad += 1; print(f'{f}:{i}: {x}.{name} reaches into another file. Ask for something public, or drop the _ where {name} is declared')
    print('private lint ok (scripts/ keeps its _ names to itself)' if not bad else f'{bad} places reach into the _ names of another file'); sys.exit(bool(bad))
