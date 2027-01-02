"""Lays scripts out the way tools/lint_style.py wants them: tools/format.py FILE...
First one statement goes on each line (gdck leaves `a; b` and `if x: y` as they are), with the comment of such a line above it.
Then gdck does the rest: long lines, spaces, empty lines. What it makes of a long a.b.c(...), a line for each step, goes back onto one line. Says which files gdck did not take, they have to be mended by hand.
gdck 0.6.0: https://github.com/eth0net/gdck, as `gdck` in the PATH, or its path in GDCK."""

import os
import re
import subprocess
import sys

W = 120


def scan(line, start=0):
    """(code, comment) and the places of ; and block colons at depth 0"""
    i = 0
    n = len(line)
    depth = start
    semi = []
    colon = []
    while i < n:
        c = line[i]
        if c in "\"'":
            if line[i : i + 3] == c * 3:
                j = line.find(c * 3, i + 3)
                i = (j + 3) if j >= 0 else n
                continue
            j = i + 1
            while j < n and line[j] != c:
                j += 2 if line[j] == "\\" else 1
            i = j + 1
            continue
        if c == "#":
            return line[:i].rstrip(), line[i:].strip(), depth, semi, colon
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif depth == 0 and c == ";":
            semi.append(i)
        elif depth == 0 and c == ":" and line[i + 1 : i + 2] != "=":
            colon.append(i)
        i += 1
    return line.rstrip(), "", depth, semi, colon


BLOCK = re.compile(r"(?:static\s+)?(?:func|if|elif|else|for|while|match|class)\b")
LAMBDA = re.compile(r"\bfunc\b\s*\w*\s*\(")


def outer(s):
    """s with strings and everything inside brackets blanked"""
    s = re.sub(r'"(?:\\.|[^"\\])*"', lambda m: '"' * len(m[0]), s)
    d = 0
    o = ""
    for c in s:
        if c in ")]}":
            d -= 1
        o += c if d <= 0 or c in "([{" and d == 0 else " "
        if c in "([{":
            d += 1
    return o


def head_end(s):
    """index of the colon that opens the block of statement s, or -1"""
    if not BLOCK.match(s):
        return -1
    code, _, _, _, colon = scan(s)
    for c in colon:
        pre = s[:c]
        if re.match(r"for\s+\w+\s*$", pre):
            continue  # type of the loop variable
        if re.match(r"(?:static\s+)?func\b", s) or not LAMBDA.search(outer(pre)):
            return c
        return -1
    return -1


def split_semi(s):
    """the statements between ; at depth 0. A one-line lambda in an assignment swallows what follows it only if it has a body with ;, which then has to stay"""
    _, _, _, semi, _ = scan(s)
    out = []
    last = 0
    for k in semi:
        out.append(s[last:k].strip())
        last = k + 1
    out.append(s[last:].strip())
    return [x for x in out if x]


def emit(s, ind, out, arm=False):
    """s: one logical line without comment. Everything behind a block colon belongs to the block, also after ;"""
    s = s.strip()
    if not s:
        return
    m = re.match(r"(@rpc(?:\([^()]*\))?)\s+(func\b.*)", s)
    if m:
        out.append("\t" * ind + m[1])
        emit(m[2], ind, out)
        return
    m = re.match(r"(set\(\w+\)|get):\s*(\S.*)", s)
    if m:
        out.append("\t" * ind + m[1] + ":")
        emit(m[2], ind + 1, out)
        return
    h = head_end(s)
    if arm:
        c = scan(s)[4]
        h = c[0] if c else -1
    if h >= 0:
        rest = s[h + 1 :].strip()
        if not rest:
            out.append("\t" * ind + s[: h + 1])
            return
        out.append("\t" * ind + s[: h + 1])
        flat = outer(rest)
        m = (
            re.search(r"\b(else:|elif\b)", flat)
            if re.match(r"(if|elif)\b", s)
            and not re.match(r"(if|for|while)\b|.*;\s*if\b", flat[: flat.find("else:")] if "else:" in flat else flat)
            else None
        )
        if m:
            emit(rest[: m.start()], ind + 1, out)
            emit(rest[m.start() :], ind, out)
            return
        emit(rest, ind + 1, out)
        return
    # a statement, then perhaps more. A lambda behind `=` at depth 0 takes the rest of the line
    code, _, _, semi, colon = scan(s)
    m = re.match(r'(?:(?:static )?var|const)\s+\w+|[\w.\[\]"]+\s*[-+*/]?=|return\b', s)
    first = semi[0] if semi else len(s)
    lam = LAMBDA.search(re.sub(r'"(?:\\.|[^"\\])*"', lambda m: '"' * len(m[0]), s[:first])) if m else None
    if lam and scan(s[: lam.start()])[2] == 0 and re.search(r"(=|return)\s*$", s[: lam.start()]):
        # `var f := func(a) -> T: x; y` : the body runs to the end of the line
        k = next(
            (c for c in colon if c > lam.start() and s[lam.start() : c].count("(") == s[lam.start() : c].count(")")),
            None,
        )
        body = s[k + 1 :].strip() if k else ""
        if body:
            out.append("\t" * ind + s[: k + 1])
            emit(body, ind + 1, out)
            return
        out.append("\t" * ind + s)
        return
    if semi:
        out.append("\t" * ind + s[:first].rstrip())
        emit(s[first + 1 :], ind, out)
        return
    out.append("\t" * ind + s)


def blank(s):
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', lambda m: '"' * len(m[0]), s)


def lay(line):
    """a lambda inside brackets with more than one statement, or a block, gets lines of its own"""
    if line.lstrip().startswith("#") or '"""' in line:
        return [line]
    code, com, *_ = scan(line)
    b = blank(code)
    ind = len(line) - len(line.lstrip("\t"))
    for m in LAMBDA.finditer(b):
        pre = b[: m.start()]
        if not re.search(r"[(\[{,:=]\s*$", pre):
            continue
        i = m.end() - 1
        d = 0
        colon = -1
        end = -1
        semi = False
        for j in range(i, len(b)):
            c = b[j]
            if c in "([{":
                d += 1
            elif c in ")]}":
                d -= 1
                if d < 0:
                    end = j
                    break
            elif c == ":" and d == 0 and colon < 0 and b[j + 1 : j + 2] != "=":
                colon = j
            elif c == "," and d == 0 and colon >= 0:
                end = j
                break
            elif c == ";" and d == 0:
                semi = True
        if colon < 0 or end < 0:
            continue
        body = code[colon + 1 : end].strip()
        if not body or not (semi or BLOCK.match(body) and not body.startswith("func")):
            continue
        r = []
        emit(body, ind + 1, r)
        out = ["\t" * ind + com] if com else []
        out.append(code[: colon + 1])
        out += r
        return lays(out) + lays(["\t" * ind + code[end:]])
    return [line]


def lays(L):
    return [x for l in L for x in lay(l)]


def file(text):
    """A block whose head moved in, because it stood behind another colon, moves in with it"""
    text = text.split("\n")
    res = []
    S = []
    IF = {}
    raw = pieces("\n".join(text))
    for ind, src, lines in raw:  # ind: how far the first line was in, src: that line, lines: what became of it
        if ind is None:  # empty or comment
            l = lines[0]
            if l.strip():
                k = len(l) - len(l.lstrip("\t"))
                ex = sum(x for a, x in S if k > a)
                l = "\t" * ex + l
            res.append(l)
            continue
        stay = re.match(r"\t*(elif|else)\b", src)
        while S and ind <= S[-1][0]:
            S.pop()
        ex = (
            IF[ind] - ind if stay and ind in IF else sum(x for a, x in S)
        )  # it belongs to the innermost `if` of the line before at its own depth
        lines = ["\t" * ex + l if l.strip() else l for l in lines]
        res += lines
        for l in lines:
            if re.match(r"\t*(if|elif)\b", l):
                IF[ind] = len(l) - len(l.lstrip("\t"))
        code = scan(lines[-1])[0]
        if code.endswith(":"):
            k = len(code) - len(code.lstrip("\t")) - ind - sum(x for a, x in S)
            if k > 0:
                S.append((ind, k))
    out = []
    inside = False
    for l in "\n".join(res).split("\n"):
        odd = l.count('"""') % 2
        out += [l] if inside or odd else lay(l)
        if odd:
            inside = not inside
    return "\n".join(out)


def pieces(text):
    L = text.split("\n")
    out = []
    i = 0
    M = []  # M: how far the arms of each open match are indented
    while i < len(L):
        l = L[i]
        if not l.strip() or l.lstrip().startswith("#"):
            out.append((None, l, [l]))
            i += 1
            continue
        code, com, depth, semi, colon = scan(l)
        ind = len(l) - len(l.lstrip("\t"))
        while M and ind < M[-1]:
            M.pop()
        arm = bool(M) and ind == M[-1]
        if re.match(r"match\b.*:$", code.strip()):
            M.append(ind + 1)
        if l.count('"""') % 2:  # a text over several lines: nothing in it is touched
            j = i + 1
            while j < len(L) and L[j].count('"""') % 2 == 0:
                j += 1
            out.append((ind, l, L[i : j + 1]))
            i = j + 1
            continue
        if depth > 0 or '"""' in l:  # goes on over several lines: stays, gdck lays it out
            if re.match(r'\s*"""', l):
                out.append((ind, l, [l]))
                i += 1
                continue
            here = []
            j = i
            d = depth
            block = [l]
            while d > 0 and j + 1 < len(L):
                j += 1
                was = d
                d = scan(L[j], d)[2]
                block.append(L[j])
            # what stands before the statement that opens the bracket may be split off
            ind = len(l) - len(l.lstrip("\t"))
            pre = []
            if (semi or arm or head_end(l.strip()) >= 0) and not com:
                emit(l.strip(), ind, pre, arm)
                shift = len(pre[-1]) - len(pre[-1].lstrip("\t")) - ind
                block = ["\t" * shift + b if b.strip() else b for b in block]
                here += pre[:-1]
                block[0] = pre[-1]
            else:
                pre = [l]
            last = scan(block[-1], was if len(block) > 1 else 0)
            if last[3] and len(block) > 1 and d == 0:  # more statements behind the closing bracket
                k = last[3][0]
                tail = block[-1][k + 1 :]
                c2 = last[1]
                block[-1] = block[-1][:k].rstrip()
                here += block
                ind2 = len(block[0]) - len(block[0].lstrip("\t"))
                t = []
                emit(scan(tail)[0], ind2, t)
                if c2:
                    here.append("\t" * ind2 + c2)
                here += t
            else:
                here += block
            out.append((ind, l, here))
            i = j + 1
            continue
        ind = len(l) - len(l.lstrip("\t"))
        r = []
        emit(code, ind, r, arm)
        if com:
            if len(r) == 1 and len(r[0].expandtabs(4)) + 2 + len(com) <= W:
                r = [r[0] + "   " + com if not r[0].strip() == "" else com]
            else:
                r = ["\t" * ind + com] + r
        out.append((ind, l, r))
        i += 1
    return out


def wrap(text):
    out = []
    for l in text.split("\n"):
        m = re.match(r"(\t*)(#+ ?)(.*)", l)
        if m and len(l.expandtabs(4)) > W and not m[3].startswith("---"):
            room = W - 4 * len(m[1]) - len(m[2])
            cur = ""
            for w in m[3].split(" "):
                if cur and len(cur) + 1 + len(w) > room:
                    out.append(m[1] + m[2] + cur)
                    cur = w
                else:
                    cur = cur + " " + w if cur else w
            out.append(m[1] + m[2] + cur)
        else:
            out.append(l)
    return "\n".join(out)


def guard(t):
    L = t.split("\n")
    put = []
    for i, l in enumerate(L):
        if l.lstrip().startswith("#") or not re.search(r"(=|return)\s*func\b.*:\s*(#.*)?$", l):
            continue
        ind = len(l) - len(l.lstrip("\t"))
        j = i + 1
        while j < len(L) and (
            not L[j].strip() or L[j].lstrip().startswith("#") or len(L[j]) - len(L[j].lstrip("\t")) > ind
        ):
            j += 1
        k = j
        while k > i + 1 and (not L[k - 1].strip() or L[k - 1].startswith("\t" * ind + "#")):
            k -= 1
        if ind and j < len(L) and len(L[j]) - len(L[j].lstrip("\t")) == ind and L[j].strip()[0] not in ")]},":
            put.append((k, ind))
    for k, ind in sorted(put, reverse=True):
        L.insert(k, "\t" * ind + MARK)
    return "\n".join(L)


def even(s):
    s = re.sub(r'"(?:\\.|[^"\\])*"', '""', s)
    return all(s.count(a) == s.count(b) for a, b in ("()", "[]", "{}"))


def chains(text):
    L = text.split("\n")
    i = 0
    out = []
    while i < len(L):
        m = re.match(r"(\t*)(\S.*)?\($", L[i])
        ok = False
        if m and (m[2] is None or re.search(r"(^(el)?if|^while|=|\b(return|and|or|not|await|in)) $", m[2])):
            k = len(m[1])
            t = "\t" * (k + 2)
            j = i + 1
            steps = []
            while (
                j < len(L)
                and L[j].startswith(t)
                and not L[j].startswith(t + "\t")
                and not L[j].endswith("(")
                and even(L[j])
                and "#" not in L[j]
                and (not steps or L[j][k + 2] == ".")
            ):
                steps.append(L[j].strip())
                j += 1
            if len(steps) >= 1 and j < len(L) and re.match(re.escape(t) + r"\.\w+\($", L[j]):
                e = j + 1
                while e < len(L) and not (re.match(t + r"\)", L[e]) and not L[e].startswith(t + "\t")):
                    e += 1
                head = m[1] + (m[2] or "") + "".join(steps) + L[j].strip()
                if (
                    e + 1 < len(L)
                    and L[e] == t + ")"
                    and re.match("\t" * k + r"\)(:|)$", L[e + 1])
                    and len(head.expandtabs(4)) <= 120
                ):
                    out.append(head)
                    out += [l[2:] if l.startswith("\t\t") else l for l in L[j + 1 : e]]
                    out.append("\t" * k + ")" + L[e + 1][k + 1 :])
                    i = e + 2
                    ok = True
            elif (
                steps
                and j < len(L)
                and re.match("\t" * k + r"\)(?!\t)", L[j])
                and (len(steps) > 1 or m[2] is None and " = " in L[j].replace("+=", " = "))
            ):
                one = "".join(steps)
                rest = L[j][k + 1 :]
                if m[2] is None and re.match(r" [-+*/]?= ", rest) or m[2] and m[2].endswith("= ") and rest == "":
                    line = m[1] + (m[2] or "") + one + rest
                else:
                    line = m[1] + (m[2] or "") + "(" + one + ")" + rest
                last = re.match(r"(\.\w+\()(.+)\)$", steps[-1])
                bare = m[2] is None and re.match(r" [-+*/]?= ", rest)
                if len(line.expandtabs(4)) <= 120:
                    out.append(line)
                    i = j + 1
                    ok = True
                elif bare and not rest.endswith("("):
                    out += [m[1] + one + bare[0] + "(", t + rest[bare.end() :], m[1] + ")"]
                    i = j + 1
                    ok = True
                elif last and rest in ("", ":"):
                    first = m[1] + (m[2] or "") + "".join(steps[:-1]) + last[1]
                    if len(first.expandtabs(4)) <= 120:
                        out += [first, t + last[2], m[1] + ")" + rest]
                        i = j + 1
                        ok = True
        if not ok:
            out.append(L[i])
            i += 1
    return "\n".join(out)


def names(text):
    out = []
    for l in text.split("\n"):
        m = re.match(r"\t+(\.\w+(\(.*)?)$", l)
        if (
            m
            and out
            and "#" not in out[-1]
            and "#" not in l
            and re.search(r"[\w\]]$", out[-1])
            and not re.search(r"\b(and|or|not|in|else|if|return)$", out[-1])
            and len((out[-1] + m[1]).expandtabs(4)) <= 120
        ):
            out[-1] += m[1]
        else:
            out.append(l)
    return "\n".join(out)


MARK = "pass # format"


def run(path):
    """gdck reads what comes right behind `x = func(): (several lines)` as part of the lambda: a `pass` goes between the two and out again afterwards.
    A second round, because it breaks some lines otherwise once they are broken."""
    gdck = os.environ.get("GDCK", "gdck")
    text = wrap(file(open(path, encoding="utf-8").read()))
    bad = []
    for _ in range(4):
        before = text
        open(path, "w", encoding="utf-8").write(guard(text))
        said = subprocess.run([gdck, "format", "--fix", path], capture_output=True, text=True)
        bad = [line for line in (said.stdout + said.stderr).split("\n") if "cannot" in line or "rejected" in line]
        text = re.sub(r"\t*pass +# format\n", "", open(path, encoding="utf-8").read())
        while text != (text := chains(names(text))):
            pass
        open(path, "w", encoding="utf-8").write(text)
        if bad or text == before:
            break
    return bad


if __name__ == "__main__":
    bad = [line for path in sys.argv[1:] for line in run(path)]
    print("\n".join(bad) or f"formatted {len(sys.argv) - 1} files")
    sys.exit(1 if bad else 0)
