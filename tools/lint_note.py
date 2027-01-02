"""Every line of the log goes through scripts/note.gd. Finds a bare print in the game's scripts, see "Logs and errors" in CLAUDE.md."""
import re, glob, sys
# What speaks to somebody at a keyboard and not to a log: the staged pictures, the measurements, and scripts/core.gd, which runs before any class of ours is there.
FREE = {'scripts/note.gd', 'scripts/core.gd', 'scripts/console.gd', 'scripts/probe.gd', 'scripts/client/watch.gd', 'scripts/client/voice.gd', 'scripts/rt/effect.gd'}
# Files with a few lines of that kind, and how many. One that is too high is only told of, so that two pull requests that both take some away do not stop each other.
OLD = {
    'scripts/client/main.gd': 1,   # the picture of the menu
}
bad = 0
for f in sorted(glob.glob('scripts/**/*.gd', recursive=True) + glob.glob('staging/**/*.gd', recursive=True)):
    f = f.replace('\\', '/'); at = [i for i, l in enumerate(open(f, encoding='utf-8'), 1) if re.search(r'(?<![\w.])(print|printerr|prints|printt|printraw|print_rich|print_debug)\(', re.sub(r'"(\\.|[^"\\])*"', '""', l).split('#')[0])]
    n = 0 if f in FREE or f.startswith('staging/') else len(at); old = OLD.get(f, 0)
    if n > old: bad += 1; print(f'{f}:{at[-1]}: {n} bare prints, {old} are allowed. Write with Note.info, Note.warn or Note.error')
    elif n < old: print(f'{f}: {n} bare prints left, take its number in tools/lint_note.py down to that')
print('log lint ok' if not bad else f'{bad} files write past the log'); sys.exit(bool(bad))
