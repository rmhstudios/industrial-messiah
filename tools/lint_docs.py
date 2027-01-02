"""Finds dead pointers into the docs. Usage: lint_docs.py [repo root]

Every docs/....md named anywhere in the repository has to exist, and so has every relative link from one .md file to another.
Where a text says "Heading" in docs/x.md, or docs/x.md, "Heading", that file has to have the heading, or a paragraph that begins with it in bold."""
import os
import re
import subprocess
import sys

# Files of the site's repository, which is another one.
ELSEWHERE = {"docs/cloud-saves.md", "docs/game-reports.md", "docs/harbours.md", "docs/hosted-worlds.md"}
TEXT = (".c", ".cfg", ".gd", ".gdshader", ".gdshaderinc", ".glsl", ".godot", ".h", ".json", ".md", ".metal", ".py", ".rs", ".sh",
        ".toml", ".txt", ".yaml", ".yml")
PATH = r"(?<![\w/.-])(docs/[\w./-]*\w\.md)"
FILE = r"((?:docs/[\w./-]*\w|CLAUDE)\.md)"
NAMED = re.compile(r'"([^"]{2,80})"\s+(?:in|of)\s+`?' + FILE)
AFTER = re.compile(FILE + r'`?,\s+"([^"]{2,80})"')
WRAP = re.compile(r"\n[ \t]*(?:#+|//[!/]?)?[ \t]*")  # a sentence of a comment that goes on in the next line

os.chdir(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def plain(name):
    return re.sub(r"[`*]", "", name).strip().rstrip(".,:\\").strip()


def headings(text):
    found = re.findall(r"^#{1,6} +(.+?) *$", text, re.M)
    found += re.findall(r"^(?:[-*] |\d+\. )?\*\*(.+?)\*\*", text, re.M)
    return {plain(h) for h in found} | {re.sub(r"^\d+\. ", "", plain(h)) for h in found}


def anchors(text):
    return {re.sub(r"[^\w\- ]", "", plain(h).lower()).replace(" ", "-") for h in re.findall(r"^#{1,6} +(.+?) *$", text, re.M)}


listed = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True, check=True).stdout.splitlines()
bad = []
for f in listed:
    if f == "tools/lint_docs.py" or not os.path.isfile(f) or (os.path.splitext(f)[1] not in TEXT and os.path.splitext(f)[1]):
        continue
    text = read(f)
    for number, line in enumerate(text.split("\n"), 1):
        for path in re.findall(PATH, line):
            if path not in ELSEWHERE and not os.path.isfile(path):
                bad.append(f"{f}:{number}: {path} is not there")
    joined = WRAP.sub(" ", text)
    for heading, path in NAMED.findall(joined) + [(h, p) for p, h in AFTER.findall(joined)]:
        if os.path.isfile(path) and plain(heading.rstrip("\\")) not in headings(read(path)):
            bad.append(f'{f}: {path} has no heading "{heading}"')
    if not f.endswith(".md"):
        continue
    for url in re.findall(r"\]\(([^)\s]+)\)", text):
        path, _, anchor = url.partition("#")
        if re.match(r"[a-z]+:", url) or (path and not path.endswith(".md")):
            continue
        target = os.path.normpath(os.path.join(os.path.dirname(f), path)) if path else f
        if not os.path.isfile(target):
            bad.append(f"{f}: link {url} leads nowhere")
        elif anchor and re.sub(r"-\d+$", "", anchor) not in anchors(read(target)) and anchor not in anchors(read(target)):
            bad.append(f"{f}: link {url}: no such heading")

for b in bad:
    print(b)
if bad:
    sys.exit(1)
