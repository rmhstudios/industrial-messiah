"""Writes the pages of docs/wiki the way the wiki on GitHub needs them, into a checkout of it: README is its Home, links go from page to page, pictures come
from main, and the list at the side is made out of the tables in README. Whatever else lies in there goes. Usage: wiki.py OUT OWNER/REPO, see .github/workflows/wiki.yml"""
import re, sys, os, glob, posixpath
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..'))
out, repo = sys.argv[1:3] if len(sys.argv) == 3 else sys.exit(__doc__)
W, SITE = 'docs/wiki', f'https://github.com/{repo}'
name = lambda f: 'Home' if f == 'README.md' else f[0].upper() + f[1:-3]   # GitHub makes the title out of it: Getting-started is "Getting started"
text = {os.path.basename(f): open(f, encoding='utf-8').read() for f in sorted(glob.glob(W + '/*.md'))}
def link(u):
    if re.match(r'[a-z]+:|#', u): return u
    path, _, a = u.partition('#'); a = a and '#' + a; q = posixpath.normpath(posixpath.join(W, path))
    # Whole addresses: Home is also shown at /wiki, where a link that only names a page would leave the wiki
    if posixpath.dirname(q) == W and posixpath.basename(q) in text: return f'{SITE}/wiki/{name(posixpath.basename(q))}{a}'
    if re.search(r'\.(jpe?g|png|gif|svg|webp)$', q): return f'https://raw.githubusercontent.com/{repo}/main/{q}'
    return f'{SITE}/blob/main/{q}{a}'
def page(f, t):
    t = re.sub(r'\A<!-- from: .+? -->\n', '', t); h = re.match(r'# (.+)\n+', t)
    if h and h[1].strip().lower() == name(f).replace('-', ' ').lower(): t = t[h.end():]   # GitHub writes it above the page already
    t = re.sub(r'(\]\()([^)\s]+)(\))', lambda m: m[1] + link(m[2]) + m[3], t)
    return re.sub(r'((?:src|href)=")([^"]+)(")', lambda m: m[1] + link(m[2]) + m[3], t)
new = {name(f) + '.md': page(f, t) for f, t in text.items()}
side = [f'**[Home]({SITE}/wiki)**']
for h, a, u in re.findall(r'^## (.+)$|^\| \[([^\]]+)\]\(([^)]+)\)', text['README.md'], re.M): side.append(f'\n**{h}**\n' if h else f'- [{a}]({link(u)})')
new['_Sidebar.md'] = '\n'.join(side) + '\n'
new['_Footer.md'] = f'Written from [{W}]({SITE}/tree/main/{W}). Changes made here are lost with the next one there.\n'
for d, dirs, files in os.walk(out):
    if '.git' in dirs: dirs.remove('.git')
    for f in files:
        if f != '.git': os.remove(os.path.join(d, f))
for f, t in new.items(): open(os.path.join(out, f), 'w', encoding='utf-8', newline='\n').write(t)
print(f'{len(text)} pages')
