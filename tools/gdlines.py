"""Lines of a script as the lints read them: what stands in round or square brackets over several lines is one line, so that it makes no difference how
the formatter broke it. The rows of a dictionary stay apart."""
import re

TOKEN = re.compile(r'"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*|[()\[\]{}]|,?[ \t]*\n|[^"\'#()\[\]{}\n,]+|,')


def logical(path):
    """[number of the line it begins on, text]. Comments are kept where they end a line, and left out in the middle of one."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    at = begun = 1
    line = ""
    open_ = []
    for m in TOKEN.finditer(text):
        t = m[0]
        joined = bool(open_) and open_[-1] != "{"
        if t.endswith("\n") and not t.startswith('"'):
            if joined:
                line = line.rstrip() + (", " if t.startswith(",") else "" if line.endswith(("(", "[")) else " ")
            else:
                yield begun, line + t.rstrip("\n")
                line = ""
                begun = at + 1
        elif not (joined and t.startswith("#")):
            if joined and line.endswith(" ") or joined and line.endswith(("(", "[")):
                t = t.lstrip()
            if t in "([{" and t:
                open_.append(t)
            elif t in ")]}" and t:
                line = re.sub(r",? $", "", line) if joined else line
                open_ and open_.pop()
            line += t
        at += m[0].count("\n")
    if line:
        yield begun, line
