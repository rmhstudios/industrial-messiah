"""news.py NAME : puts what lies in scripts/news/ into scripts/news.gd, sorted into the versions it came out with, just before a build is exported. See stamp.sh.
Each file there is one piece of news: its name on the first line, below it what a player could not guess from that, or nothing. The tags know what is out: a file
that is there at the tag v1.2.3, and at none before it, came with 1.2.3. The rest is new in this build, and its row is called NAME. So a text can still be mended
once it is out, while a file with another name is new. Only tags above the newest row of news.gd are asked.
The row "next" of news.gd is from before there were files. What is in there is known by its name instead.
news.py list VERSION : writes nothing. Prints what is in no version out there as Markdown, for the Releases page, see release.sh. VERSION itself does not count as out.
news.py check : whether all files are as they should be."""
import json, os, re, subprocess, sys

FILE = "scripts/news.gd"; DIR = "scripts/news"; ALL = "const ALL := [\n"
def git(*a): return subprocess.run(["git", *a], check=True, stdout=subprocess.PIPE, encoding="utf-8").stdout
def num(v): return tuple(map(int, v.split(".")))

def read(): # file: [name, text], by the alphabet
    r, bad = {}, []
    for f in sorted(os.listdir(DIR)):
        if f == ".gdignore": continue
        t = open(f"{DIR}/{f}", encoding="utf-8").read().strip().split("\n") if re.fullmatch(r"[a-z0-9-]+\.txt", f) else bad.append(f"{DIR}/{f}: call it like-this.txt") or [""]
        r[f] = [t[0].strip(), " ".join(l.strip() for l in t[1:] if l.strip())]
        if not t[0].strip(): bad.append(f"{DIR}/{f}: its first line is the name")
        elif len(t[0]) > 70: bad.append(f"{DIR}/{f}: the first line is the name, keep it under 70. The rest goes below")
    if bad: sys.exit("\n".join(bad))
    return r

def tags(above): # the versions out there above that one, the oldest first, with their lists of files at hand
    t = [r.split("refs/tags/v")[1] for r in git("ls-remote", "--tags", "--refs", "origin", "v*").splitlines() if re.search(r"refs/tags/v\d+\.\d+\.\d+$", r)]
    t = sorted((v for v in t if num(v) > above), key=num)
    if t: git("fetch", "-q", "--no-tags", "--filter=blob:none", *(["--depth=1"] if git("rev-parse", "--is-shallow-repository").strip() == "true" else []), "origin", *(f"+refs/tags/v{v}:refs/tags/v{v}" for v in t))
    return t

def split(text): # what stands before the row "next", its lines by name, what comes after it
    m = re.fullmatch(r'(.*?\n)\t\["next", \[\n(.*?)\t\]\],\n(.*)', text, re.S)
    if not m: h, a, t = text.partition(ALL); return h + a, {}, t
    return m[1], {json.loads(l.strip().rstrip(","))[0]: json.loads(l.strip().rstrip(",")) for l in m[2].splitlines()}, m[3]

def plain(t): # as Markdown that shows exactly this, and calls nobody by their name
    return re.sub(r"(?i)(?<=\bwww)(?=\.)|(?=://)", r"\\", re.sub(r"[\\`*_~<>&|$\[\]()!#]", r"\\\g<0>", t)).replace("@", "@&#8203;")

if __name__ == "__main__":
    lists = len(sys.argv) == 3 and sys.argv[1] == "list" and re.fullmatch(r"\d+\.\d+\.\d+", sys.argv[2])
    if not lists and (len(sys.argv) != 2 or not re.fullmatch(r"\d+\.\d+\.\d+|latest|check", sys.argv[1])): sys.exit(__doc__)   # before anything is written
    if odd := [r for r in re.findall(r'^\t\["(.*)", \[$', open(FILE, encoding="utf-8").read(), re.M) if not re.fullmatch(r"\d+\.\d+\.\d+|next", r)]: sys.exit(f"{FILE}: a row is a version or \"next\", not {', '.join(odd)}. What this script writes belongs into a build, never into the repository")
    items = read(); head, old, tail = split(open(FILE, encoding="utf-8").read()); assert tail; items |= old
    if sys.argv[1] == "check": print(f"news ok ({len(items)})"); sys.exit()
    rows = {}
    for v in tags(max(map(num, re.findall(r'^\t\["(\d+\.\d+\.\d+)", \[$', tail, re.M)), default=(0,))) if items else []:
        there = [os.path.basename(f) for f in git("ls-tree", "--name-only", f"v{v}", DIR + "/").splitlines()]
        for k in there + (list(split(git("show", f"v{v}:{FILE}"))[1]) if old else []):
            if k in items and not (lists and v == sys.argv[2]): rows.setdefault(v, []).append(items.pop(k))
    if lists: sys.stdout.reconfigure(encoding="utf-8", newline=""); sys.stdout.write("".join(f"- **{plain(n)}**" + (f": {plain(t)}" if t else "") + "\n" for n, t in items.values())); sys.exit()
    if items: rows[sys.argv[1]] = rows.get(sys.argv[1], []) + list(items.values())
    new = "".join(f'\t["{v}", [\n' + "".join(f"\t\t{json.dumps(i, ensure_ascii=False)},\n" for i in rows[v]) + "\t]],\n" for v in reversed(rows))
    open(FILE, "w", encoding="utf-8", newline="\n").write(head + new + tail)
