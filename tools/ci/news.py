"""news.py NAME : sorts what lies in the row "next" of scripts/news.gd into the versions it came out with, just before a build is exported. See stamp.sh.
Nobody closes that row in the repository. The tags know what is out: what "next" already held at the tag v1.2.3, and at none before it, came with 1.2.3. The rest is new in
this build, and its row is called NAME. Something is known by its name in quotes, so that its description can still be mended. Only tags above the newest row with a number
are asked: who gives what is out a row with its number spares the builds that."""
import re, subprocess, sys

FILE = "scripts/news.gd"; ITEM = re.compile(r'\t\t\["((?:[^"\\]|\\.)+)", "(?:[^"\\]|\\.)*"\],')
def git(*a): return subprocess.run(["git", *a], check=True, stdout=subprocess.PIPE, encoding="utf-8").stdout
def num(v): return tuple(map(int, v.split(".")))

def split(text): # what stands before the row "next", its items by name, what comes after it
    m = re.fullmatch(r'(.*?\n)\t\["next", \[\n(.*?)\t\]\],\n(.*)', text, re.S)
    if not m: return text, {}, ""
    items = {}
    for line in m[2].splitlines():
        i = ITEM.fullmatch(line)
        if not i or i[1] in items: sys.exit(f'{FILE}, row "next": not ["name", "text"], on a line of its own, or there twice: {line}')
        items[i[1]] = line
    if '\n\t["next"' in m[3]: sys.exit(f'{FILE} has more than one row "next"')
    return m[1], items, m[3]

def tags(above): # the versions out there above that one, the oldest first, and their files at hand
    t = [r.split("refs/tags/v")[1] for r in git("ls-remote", "--tags", "--refs", "origin", "v*").splitlines() if re.search(r"refs/tags/v\d+\.\d+\.\d+$", r)]
    t = sorted((v for v in t if num(v) > above), key=num)
    if t: git("fetch", "-q", "--no-tags", "--filter=blob:none", *(["--depth=1"] if git("rev-parse", "--is-shallow-repository").strip() == "true" else []), "origin", *(f"+refs/tags/v{v}:refs/tags/v{v}" for v in t))
    return t

if __name__ == "__main__":
    head, items, tail = split(open(FILE, encoding="utf-8", newline="").read().replace("\r\n", "\n"))
    if items or tail:
        rows = {}
        for v in tags(max(map(num, re.findall(r'^\t\["(\d+\.\d+\.\d+)", \[$', tail, re.M)), default=(0,))) if items else []:
            for name in split(git("show", f"v{v}:{FILE}"))[1]:
                if name in items: rows.setdefault(v, []).append(items.pop(name))
        if items: rows[sys.argv[1]] = rows.get(sys.argv[1], []) + list(items.values())
        new = "".join(f'\t["{v}", [\n' + "".join(i + "\n" for i in rows[v]) + "\t]],\n" for v in reversed(rows))
        open(FILE, "w", encoding="utf-8", newline="\n").write(head + new + tail)
