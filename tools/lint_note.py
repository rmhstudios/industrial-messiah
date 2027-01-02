"""Every line of the log goes through scripts/note.gd. Finds a bare print in the game's scripts, see "Logs and errors" in CLAUDE.md."""
import re, glob, sys
# What speaks to somebody at a keyboard and not to a log: the staged pictures, the measurements, and scripts/core.gd, which runs before any class of ours is there.
FREE = {'scripts/note.gd', 'scripts/core.gd', 'scripts/console.gd', 'scripts/probe.gd', 'scripts/client/director.gd', 'scripts/client/watch.gd', 'scripts/client/stage.gd', 'scripts/client/voice.gd', 'scripts/rt/effect.gd'}
# Older ones that have not gone over to it yet, and how many. Only ever fewer: take a number down with each that goes. One that is too high is only told of, so that two pull requests that both take some away do not stop each other.
OLD = {
    'scripts/account.gd': 1,
    'scripts/client/main.gd': 1,
    'scripts/client/settings.gd': 2,
    'scripts/cloud.gd': 2,
    'scripts/net.gd': 4,
    'scripts/online.gd': 9,
    'scripts/saves.gd': 4,
    'scripts/sim/sim.gd': 6,
}
bad = 0
for f in sorted(glob.glob('scripts/**/*.gd', recursive=True)):
    f = f.replace('\\', '/'); at = [i for i, l in enumerate(open(f, encoding='utf-8'), 1) if re.search(r'(?<![\w.])(print|printerr|prints|printt|printraw|print_rich|print_debug)\(', re.sub(r'"(\\.|[^"\\])*"', '""', l).split('#')[0])]
    n = 0 if f in FREE else len(at); old = OLD.get(f, 0)
    if n > old: bad += 1; print(f'{f}:{at[-1]}: {n} bare prints, {old} are allowed. Write with Note.info, Note.warn or Note.error')
    elif n < old: print(f'{f}: {n} bare prints left, take its number in tools/lint_note.py down to that')
print('log lint ok' if not bad else f'{bad} files write past the log'); sys.exit(bool(bad))
