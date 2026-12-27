"""emblem.py : the name of the game for the menu, the star that turns and the letters, into assets/ui. `name(width)` is both together for artwork,
`light` with pale letters for dark or busy places.
Needs fonttools, Pillow, and node with Playwright, which turns the drawing into pixels."""
import math, os, subprocess, tempfile
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../assets/ui')
INK, BONE = '#4a2a55', '#fffaf0'; F = TTFont(os.path.join(HERE, '../../assets/fonts/Forum.ttf')); GS, CM, EM = F.getGlyphSet(), F.getBestCmap(), F['head'].unitsPerEm
def line(text, size, x, y, w):
    """Letters from x to x + w exactly, the air between them all alike."""
    k = size / EM; g = [CM[ord(c)] for c in text]; box = []
    for n in g: b = BoundsPen(GS); GS[n].draw(b); box.append(b.bounds)
    adv = [GS[n].width * k for n in g]; ink = sum(adv) - box[0][0] * k - (adv[-1] - box[-1][2] * k); air = (w - ink) / (len(g) - 1); at = x - box[0][0] * k; d = ''
    for n, a in zip(g, adv): p = SVGPathPen(GS, lambda v: '%.2f' % v); GS[n].draw(TransformPen(p, (k, 0, 0, -k, at, y))); d += p.getCommands() + ' '; at += a + air
    return d
def path(d, w=0, o=1, soft=False, light=False): return '<path d="%s" fill="%s" %s opacity="%g" %s/>' % (d, (INK, BONE)[bool(w) != light], 'stroke="%s" stroke-width="%g" stroke-linejoin="round"' % (INK if light else BONE, w) if w else '', o, 'filter="url(#soft)"' if soft else '')
def letters(light=False):
    o = ''
    for d, edge in [(line('MESSIAH', 158, 70, 352, 620), 9), (line('INDUSTRIAL', 60, 76, 206, 608), 7)]: o += path(d, edge + 14, .55, True, light) + path(d, edge + 5 * light, 1, False, light) + path(d, 2.5 * light, 1) if light else path(d, edge + 14, .55, True) + path(d, edge) + path(d)
    return o
def ring(cx, cy, r, c, w): return '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="%g"/>' % (cx, cy, r, c, w)
def star(cx, cy, r):
    k = r / 150; o = '<circle cx="%g" cy="%g" r="%g" fill="url(#glow)"/>' % (cx, cy, r * 1.75); r0 = r + 8 * k; n = 48; h = .5 * math.pi * r0 / n
    for i in range(n):
        a = 2 * math.pi * i / n; c, s = math.cos(a), math.sin(a); L = r0 + 40 * k * (1 if i % 2 == 0 else .55)
        o += '<path d="M%g %gL%g %gL%g %gZ" fill="#ffd873" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (cx + c * r0 - s * h, cy + s * r0 + c * h, cx + c * L, cy + s * L, cx + c * r0 + s * h, cy + s * r0 - c * h, INK, 1.1 * k)
    return o + ring(cx, cy, r, INK, 9 * k) + ring(cx, cy, r, '#ffd873', 5.5 * k) + ring(cx, cy, r - 12 * k, '#ffe7a8', 2.2 * k)
def svg(body, box, w, cx, cy, r, far=1.75):
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="%g %g %g %g" width="%d" height="%d"><defs><filter id="soft" filterUnits="userSpaceOnUse" x="-50" y="-50" width="900" height="650"><feGaussianBlur stdDeviation="9"/></filter><radialGradient id="glow" gradientUnits="userSpaceOnUse" cx="%g" cy="%g" r="%g">%s</radialGradient></defs>%s</svg>' % (*box, w, round(w * box[3] / box[2]), cx, cy, r * far, ''.join('<stop offset="%g" stop-color="#fff3c8" stop-opacity="%g"/>' % q for q in [(0, .95), (.55, .43), (1, 0)]), body)
JS = "const {chromium}=require('playwright'),fs=require('fs');(async()=>{const b=await chromium.launch();for(const f of process.argv.slice(1)){const s=fs.readFileSync(f,'utf8'),[,w,h]=s.match(/width=\"(\\d+)\" height=\"(\\d+)\"/);const p=await b.newPage({viewport:{width:+w,height:+h}});await p.setContent('<style>*{margin:0}body{background:transparent}</style>'+s);await p.screenshot({path:f.replace('.svg','.png'),omitBackground:true})}await b.close()})()"
C = (380, 258, 166)
def draw(o):   # name -> svg, gives name -> picture
    with tempfile.TemporaryDirectory() as t:
        for n in o: open('%s/%s.svg' % (t, n), 'w').write(o[n])
        subprocess.run(['node', '-e', JS] + ['%s/%s.svg' % (t, n) for n in o], check=True); return {n: Image.open('%s/%s.png' % (t, n)).convert('RGBA') for n in o}
def name(width, light=False): return draw({'n': svg(star(*C) + letters(light), (55, 32, 650, 452), width, *C, 1.36)})['n']
if __name__ == '__main__':
    for n, im in draw({'logo_star': svg(star(0, 0, 166), (-300, -300, 600, 600), 1200, 0, 0, 166), 'logo_words': svg(letters(), (40, 130, 680, 260), 1360, *C)}).items(): im.save('%s/%s.webp' % (OUT, n), quality=94, alpha_quality=100, method=6)
