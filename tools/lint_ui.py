#!/usr/bin/env python3
"""The interface takes its letters and colours from scripts/client/ui.gd. Finds a size of letters given as a plain number and
a colour made on the spot, outside it. A line with `# sign` (a figure across the whole picture) or `# world` (a thing in the
world, not on the screen) may do so."""
import glob, os, re, sys

os.chdir(os.path.join(os.path.dirname(__file__), '..'))
OWN = {'scripts/client/ui.gd', 'scripts/client/hues.gd', 'scripts/client/director.gd'}  # director: stages pictures for the tests
# Still to take the named sizes, or changed right now by steps that do not know of them. Take a file out of here once it has.
LATER = {
    'scripts/client/features/council.gd',
    'scripts/client/features/crowns.gd',
    'scripts/client/features/demands.gd',
    'scripts/client/features/envoys.gd',
    'scripts/client/features/fealty.gd',
    'scripts/client/features/land.gd',
    'scripts/client/features/layers.gd',
    'scripts/client/features/parley.gd',
    'scripts/client/windows/map.gd',
    'scripts/client/windows/market.gd',
    'scripts/client/menu.gd',
    'scripts/client/settings.gd',
    'scripts/client/windows/settings.gd',
}
# call -> which of its arguments is the size
SIZES = {'UI.label': 1, 'UI.title': 1, 'UI.caps': 1, 'UI.button': 3, 'UI.tabs': 3, 'UI.prose': 2, 'UI.journal': 0, 'UI.rule': 1, 'UI.measure': 3,
    'UI.Keys.make': 1, 'Keys.make': 1, 'UI.Gauge.new': 3, '_buttons': 1, 'draw_string': 5, 'draw_string_outline': 5, 'get_string_size': 3,
    'add_theme_font_size_override': 1, 'set_font_size': 2, '_word': 2}
CALL = re.compile(r'(?<![\w.])(UI\.(?:Keys\.make|Gauge\.new|label|title|caps|button|tabs|prose|journal|rule|measure)|Keys\.make)\(|'
    r'(?<!\w)(_buttons|draw_string_outline|draw_string|get_string_size|add_theme_font_size_override|set_font_size|_word)\(')
INTERFACE = re.compile(r'\bUI\.|add_theme_|\bdraw_\w+\(|StyleBox|font_color')
COLOUR = re.compile(r'\bColor8?\(\s*(?:"[^"]*"|(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+))')


def arguments(s, i):
    """s[i] is '('. The arguments of the call."""
    depth, quote, start, out, j = 0, None, i + 1, [], i
    while j < len(s):
        c = s[j]
        if quote:
            if c == '\\':
                j += 1
            elif c == quote:
                quote = None
        elif c in '"\'':
            quote = c
        elif c == '#':
            k = s.find('\n', j)
            j = k if k >= 0 else len(s)
            continue
        elif c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0:
                return out + [s[start:j]]
        elif c == ',' and depth == 1:
            out.append(s[start:j])
            start = j + 1
        j += 1
    return out


bad = []
for path in sorted(glob.glob('scripts/**/*.gd', recursive=True)):
    if path in OWN | LATER:
        continue
    text = open(path, encoding='utf-8').read()
    lines = text.split('\n')
    for m in CALL.finditer(text):
        name = m.group(1) or m.group(2)
        start = text.rfind('\n', 0, m.start()) + 1
        before = text[start:m.start()]
        line = text.count('\n', 0, m.start())
        if before.endswith('func ') or before.lstrip().startswith('#') or '# sign' in lines[line]:
            continue
        args = arguments(text, m.end() - 1)
        at = SIZES[name]
        if len(args) > at and re.search(r'(?<![\w.])[1-9]\d+(?![\w.])', args[at]) and not re.search(r'\*|/|\.', args[at]):
            bad.append('%s:%d: %s with the size %s: use UI.NOTE, TEXT, LEAD, TITLE or GREAT' % (path, line + 1, name, args[at].strip()))
    for n, line in enumerate(lines):
        if not INTERFACE.search(line) or '# world' in line or line.lstrip().startswith('#'):
            continue
        for m in COLOUR.finditer(line):
            if m.group(1) and all(float(x) in (0.0, 1.0) for x in m.groups()):
                continue  # pure black or white: only how much of a thing shows
            bad.append('%s:%d: %s...: name the colour in ui.gd' % (path, n + 1, m.group(0)))
print('\n'.join(bad) if bad else 'ui lint ok')
sys.exit(1 if bad else 0)
