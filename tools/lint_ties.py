"""What one script asks of another is found missing by GDScript only when that line runs, even where the type is known.
Parts of the rules and features of the client are looked up by name, and GDScript finds out only when that line runs that the name, or what is
asked of it, does not exist. Reads `s.parts.X.y`, `w.feature("X").y`, `w.features.X.y` and local variables that hold one of those, and checks
that there is an X and that its script, or one that it extends, has a y. The same for `x.y` where x is declared as one of the game's own
classes that are no nodes: what a node has from the engine is not written down here."""
import glob
import os
import re
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
TOKEN = re.compile(r'("""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|#[^\n]*')  # a string, or else a comment
# What the engine gives every object and node, as far as it is used on parts and features.
ENGINE = set(
    "add_child call free get get_child_count get_children get_method_argument_count get_parent get_script has_method has_signal is_inside_tree "
    "is_queued_for_deletion name process_mode queue_free set set_process visible".split()
)
LOOKUP = r'(?:\bparts\.(?P<part>(?!get\()\w+)|\bparts\.get\("(?P<got>\w+)"\)|\bfeatures\.(?P<dot>\w+)|\bfeature\("(?P<word>\w+)"\))'
DICTIONARY = {"has", "get", "values", "keys", "is_empty", "size", "erase", "clear", "duplicate"}


def bare(m):  # words of one piece stay, for feature("x"). Of all others only the lines are left
    if not m[1]:
        return ""
    return m[1] if re.fullmatch(r'"\w*"', m[1]) else '""' + "\n" * m[1].count("\n")


CODE = {
    f: TOKEN.sub(bare, open(f, encoding="utf-8").read())
    for d in ("scripts", "staging")
    for f in sorted(glob.glob(d + "/**/*.gd", recursive=True))
}
CLASSES = {m[1]: f for f in CODE for m in re.finditer(r"^class_name +(\w+)", CODE[f], re.M)}


def members(f):
    """Everything the script `f` has, with what it extends."""
    names, seen = set(ENGINE), set()
    while f in CODE and f not in seen:
        seen.add(f)
        for line in CODE[f].split("\n"):
            if line[:1] in ("\t", " ", ""):
                continue
            names.update(re.findall(r"(?:^|; *)(?:@\w+(?:\([^)]*\))? +)*(?:static +)?(?:func|var|const|signal|enum|class) +(\w+)", line))
        for m in re.finditer(r"^enum *\w* *\{([^}]*)\}", CODE[f], re.M):
            names.update(re.findall(r"\w+", m[1]))
        up = re.search(r'^(?:class_name +\w+ +)?extends +(?:"res://([^"]+)"|(\w+))', CODE[f], re.M)
        f = up and (up[1] or CLASSES.get(up[2]))
    return names


def registry(f, name, folder):
    """The names in the table `name` of `f`, each with its script."""
    table = re.search(name + r"[^\n]*?:?= *([\[{][\s\S]*?\n[\]}])", open(f, encoding="utf-8").read())
    out = {}
    for m in re.finditer(r'^\t"?(\w+)"?(?: *[=:] *(?:preload\()?"res://([^"]+)")?', table[1], re.M):
        out[m[1]] = m[2] or f"{folder}/{m[1]}.gd"
    return out


PARTS = registry("scripts/sim/sim.gd", "PARTS", "scripts/sim/parts")
FEATURES = registry("scripts/client/world.gd", "FEATURES", "scripts/client/features")
HAS = {f: members(f) for f in {*PARTS.values(), *FEATURES.values()}}
bad = []


def look(f, at, kind, name, member):
    table = PARTS if kind == "part" else FEATURES
    line = f"{f}:{CODE[f].count(chr(10), 0, at) + 1}: "
    if name not in table:
        bad.append(f"{line}there is no {kind} `{name}`")
    elif member and member not in HAS[table[name]]:
        bad.append(f"{line}{kind} `{name}` has no `{member}`, see {table[name]}")


seen = 0
for f, s in CODE.items():
    for m in re.finditer(LOOKUP + r"(?:\.(?P<member>\w+))?", s):
        if (m["part"] or m["got"]) and not re.search(r"\b(?:s|sim|world)\.$", s[max(0, m.start() - 9) : m.start()]):
            continue  # something else that is called so
        name = m["part"] or m["got"] or m["dot"] or m["word"]
        if name in DICTIONARY:
            continue
        seen += 1
        look(f, m.start(), "part" if m["part"] or m["got"] else "feature", name, m["member"])
    # Inside a function: `var arms := s.parts.arms`, and then `arms.tier(...)`
    for block in re.finditer(r"^(?:static )?func [^\n]*(?:\n(?:[\t ][^\n]*)?(?=\n|$))*", s, re.M):
        for v in re.finditer(r"\bvar (\w+)(?: *: *(?:Part|Feature)?)? *:?= *[\w.]*?" + LOOKUP + r" *(?=;|\n|$)", block[0]):
            name = v["part"] or v["got"] or v["dot"] or v["word"]
            if (v["part"] or v["got"]) and not re.search(r"\b(?:s|sim|world)\.(?:parts\.)", v[0]):
                continue
            if name in DICTIONARY or len(re.findall(r"\b(?:var|for) %s\b" % v[1], block[0])) > 1:
                continue
            for use in re.finditer(r"(?<![\w.])%s\.(\w+)" % v[1], block[0]):
                if use.start() > v.end():
                    seen += 1
                    look(f, block.start() + use.start(), "part" if v["part"] or v["got"] else "feature", name, use[1])
PLAIN = {}  # the game's own classes that are no nodes -> what each has
for name, f in CLASSES.items():
    up = f
    while up in CODE:
        m = re.search(r'^(?:class_name +\w+ +)?extends +(?:"res://([^"]+)"|(\w+))', CODE[up], re.M)
        up = (m[1] or CLASSES.get(m[2], m[2])) if m else "RefCounted"
    if up == "RefCounted" and name != "Part":  # a Part can be any of them
        PLAIN[name] = members(f)
for f, s in CODE.items():
    for block in re.finditer(r"^(?:static )?func [^\n]*(?:\n(?:[\t ][^\n]*)?(?=\n|$))*", s, re.M):
        kinds = {}
        for v in re.finditer(r"(?:[(,] *|\b(?:var|for) )(\w+)(?: *: *([A-Za-z]\w*)\b(?!\.)| *:= *([A-Z]\w*)\.new\(| in |(?= *[,)=:]))", block[0]):
            kinds.setdefault(v[1], set()).add(v[2] or v[3])
        for name, kind in kinds.items():
            if len(kind) > 1 or (only := next(iter(kind))) not in PLAIN:
                continue  # several of that name, or nothing that is known
            for use in re.finditer(r"(?<![\w.])%s\.(\w+)" % name, block[0]):
                seen += 1
                if use[1] not in PLAIN[only]:
                    line = CODE[f].count("\n", 0, block.start() + use.start()) + 1
                    bad.append(f"{f}:{line}: {only} has no `{use[1]}`, see {CLASSES[only]}")
if bad:
    print("\n".join(sorted(set(bad))))
    sys.exit(1)
print(f"ties ok ({seen} uses of {len(PARTS)} parts and {len(FEATURES)} features)")
