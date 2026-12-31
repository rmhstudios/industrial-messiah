"""news.py NAME : puts what lies in scripts/news/ into scripts/news.gd, sorted into the versions it came out with, just before a build is exported. See stamp.sh.
Each file there is one piece of news: its name on the first line, below it what a player could not guess from that, or nothing. The tags know what is out: a file
that is there at the tag v1.2.3, and at none before it, came with 1.2.3. The rest is new in this build, and its row is called NAME. So a text can still be mended
once it is out, while a file with another name is new. Only tags above the newest row of news.gd are asked.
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

if __name__ == "__main__":
    items = read()
    if sys.argv[1] == "check": print(f"news ok ({len(items)})"); sys.exit()
    head, _, tail = open(FILE, encoding="utf-8").read().partition(ALL); assert tail; rows = {}
    for v in tags(max(map(num, re.findall(r'^\t\["(\d+\.\d+\.\d+)", \[$', tail, re.M)), default=(0,))) if items else []:
        for f in git("ls-tree", "--name-only", f"v{v}", DIR + "/").splitlines():
            if os.path.basename(f) in items: rows.setdefault(v, []).append(items.pop(os.path.basename(f)))
    if items: rows[sys.argv[1]] = rows.get(sys.argv[1], []) + list(items.values())
    new = "".join(f'\t["{v}", [\n' + "".join(f"\t\t{json.dumps(i, ensure_ascii=False)},\n" for i in rows[v]) + "\t]],\n" for v in reversed(rows))
    open(FILE, "w", encoding="utf-8", newline="\n").write(head + ALL + new + tail)
