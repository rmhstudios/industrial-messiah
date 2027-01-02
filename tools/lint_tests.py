"""No test may be forgotten: every file with tests is run by a script, every suite and path in tests/all.sh exists, everything a player can ask Sim for is asked for in a test, and every script has its .uid file."""
import fnmatch, glob, os, re, subprocess, sys

BY_HAND = ["balance.sh", "blink.sh"]  # run when somebody wants to know, see CLAUDE.md
IN_CI = ["all.sh", "one.sh", "update.sh"]  # all.sh is what runs the others, the rest needs a finished build: .github/workflows/build.yml
# the runners tests/rules.gd and tests/view.gd take every file of these, which has to be of their kind
FOUND_BY_FOLDER = {"tests/rules": "tests/rules_spec.gd", "tests/view": "tests/view_spec.gd"}


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def rows(text):
    """The suites of tests/all.sh: (name, command, paths), with the lists they share filled in."""
    lists = dict(re.findall(r"^([A-Z]+)='(.*)'", text, re.M))
    table = re.search(r'^SUITES="(.*?)"$', text, re.S | re.M)[1]
    table = re.sub(r"(?<!\\)\$([A-Z]+)", lambda m: lists.get(m[1], m[0]), table)
    for line in table.split("\n"):
        name, _, _, _, command, paths = line.split("|")
        yield name, command, paths.split()


def unlisted_files(scripts):
    """Files with tests in them that nothing runs."""
    for path in sorted(glob.glob("tests/**/*.gd", recursive=True)):
        folder, name = os.path.split(path)
        if not re.search(r"^func test_", read(path), re.M):
            continue
        if folder in FOUND_BY_FOLDER:
            base = FOUND_BY_FOLDER[folder]
            if not re.search(rf'^extends "res://{base}"', read(path), re.M):
                yield f"{path} has to extend {base}"
        elif folder != "tests" or not re.search(rf"\b{name[:-3]}\b", scripts):
            yield f"{path} has tests, but nothing runs them: put it into {' or '.join(FOUND_BY_FOLDER)}"


def unlisted_suites(suites):
    commands = " ".join(command for _, command, _ in suites)
    for path in sorted(glob.glob("tests/*.sh")):
        name = os.path.basename(path)
        if name not in BY_HAND + IN_CI and not re.search(rf"tests/{re.escape(name)}\b", commands):
            yield f"{path} is in no row of tests/all.sh. If it is only run by hand, name it in {sys.argv[0]}"


def dead_paths(suites, files):
    for name, _, paths in suites:
        for path in paths:
            p = path.removeprefix(":!")
            if not any(f == p or f.startswith(p + "/") or fnmatch.fnmatch(f, p) for f in files):
                yield f"tests/all.sh: the suite {name} waits for {p}, which does not exist"


def untested_requests(tests):
    body = re.search(r"^func request\(.*?(?=^func )", read("scripts/sim/sim.gd"), re.S | re.M)[0]
    names = [n for arm in re.findall(r'^\t\t((?:"\w+"(?:, )?)+):', body, re.M) for n in re.findall(r'"(\w+)"', arm)]
    assert len(names) > 30, "Sim.request is written in another way now: mend untested_requests"
    for name in names:
        if f'"{name}"' not in tests:
            yield f'Sim.request "{name}" is asked for in no test'


def without_uid(kept):
    """Godot makes a .uid file for every script. Left out of git, it turns up anew on every other machine."""
    for path in kept:
        if path.endswith(".gd") and path + ".uid" not in kept:
            yield f"{path} has no .uid file in git. Import the project and commit {path}.uid"


def main():
    kept = set(subprocess.check_output(["git", "ls-files"], text=True).split("\n"))
    files = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard"], text=True).split("\n")
    suites = list(rows(read("tests/all.sh")))
    scripts = "".join(read(p) for p in glob.glob("tests/*.sh"))
    # a test file may be run by another: dye.gd runs dye_test.gd
    runners = scripts + read("tests/dye.gd")
    tests = "".join(read(p) for p in glob.glob("tests/**/*.gd", recursive=True))
    bad = [*unlisted_files(runners), *unlisted_suites(suites), *dead_paths(suites, files), *untested_requests(tests), *without_uid(kept)]
    print("\n".join(bad) or "test lint ok")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
