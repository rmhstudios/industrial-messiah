"""How a script is laid out: one statement on each line, no line longer than 120 columns. tools/format.py does it.
Holds for everything in DONE. The older scripts are brought there folder by folder, and then the folder goes into the list."""
import glob
import os
import re
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
WIDE = 120
TAB = 4
DONE = [
    "scripts/client/player/",
    "scripts/sim/core/",
]
TOKEN = re.compile(r'("""[\s\S]*?"""|&?"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|(#[^\n]*)')  # a string, or else a comment
OPENS = re.compile(r"^\t*(?:static +)?(?:func|if|elif|else|for|while|match|class)\b")


def faults(path):
    """[line, what] of everything that is not as it should be in the script."""
    text = open(path, encoding="utf-8").read()
    for i, line in enumerate(text.split("\n"), 1):
        if len(line.expandtabs(TAB)) > WIDE:
            yield i, f"longer than {WIDE} columns"
    code = TOKEN.sub(lambda m: '""' + "\n" * m[0].count("\n") if m[1] else "", text)
    depth = 0
    for i, line in enumerate(code.split("\n"), 1):
        outside = depth == 0
        for at, c in enumerate(line):
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == ";":
                yield i, "more than one statement"
                break
            elif c == ":" and depth == 0 and outside and OPENS.match(line) and line[at + 1 :].strip() and line[at + 1] != "=":
                if not re.match(r"^\t*(?:static +)?(?:var|const|for \w+$)", line[:at]):
                    yield i, "a statement behind a colon"
                break


if __name__ == "__main__":
    files = sys.argv[1:] or [f for d in DONE for f in sorted(glob.glob(d + "**/*.gd", recursive=True))]
    bad = [f"{f}:{i}: {what}" for f in files for i, what in faults(f)]
    if bad:
        print("\n".join(bad[:200]))
        sys.exit(1)
    print(f"style ok ({len(files)} scripts)")
