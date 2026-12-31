"""The list of merged pull requests that GitHub makes for a release, stdin to stdout, with every title as plain text. GitHub puts titles in as they are, so a <code> in one
turns the rest of the page into code. Only what stands between "* " and " by @somebody in https://.../pull/1" is touched."""
import re, sys

def plain(t):
    t = re.sub(r"[\\`*_~<>&|$\[\]()!]", r"\\\g<0>", t)
    t = re.sub(r"^([#+=-]|\d+(?=[.)]))", lambda m: "\\" + m[0] if not m[0].isdigit() else m[0] + "\\", t)   # a heading, a rule or a list inside the list
    t = re.sub(r"(?i)(?<=\bwww)(?=\.)|(?=://)", r"\\", t)   # an address that GitHub makes a link of would take the \ behind it along
    return t.replace("@", "@&#8203;")   # nobody of that name is called or thanked

if __name__ == "__main__":
    sys.stdin.reconfigure(encoding="utf-8", newline=""); sys.stdout.reconfigure(encoding="utf-8", newline="")
    sys.stdout.write(re.sub(r"(?m)^(\* )(.*)( by @\S+ in https://\S+/pull/\d+\r?)$", lambda m: m[1] + plain(m[2].strip()) + m[3], sys.stdin.read()))
