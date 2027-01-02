"""Looks into exported builds. pck.py take MAC.zip DIR: the compiled Metal shaders. pck.py same MAC.zip LINUX.pck: does the Mac build have every shader the Linux build has?
pck.py lacks GAME.pck: of the shaders named line by line on its input, those that are not in there.
pck.py keep SHADERS DIR [KEPT]: takes them apart, every compiled piece into a file named after its source, for metal/xcrun. Fails if one holds only its source, a library cut short, or another
than metal/xcrun has in KEPT for that source: the source goes into DIR/bad/, for metal/xcrun why.
pck.py one GAME.exe OUT.exe: the Windows build as one file, with GAME.pck and messiah_native.dll from beside it inside. See scripts/core.gd.
pck.py parts FILE ...: writes the list of pieces of each, a single exe, a .zip or a .tar, into FILE.parts. See scripts/pieces.gd.
pck.py store MAC.zip OUT.zip: the same with the big files not packed.
pck.py icon GAME.exe: fails unless Windows shows our icon for it, and not the one of Godot.
pck.py has BUILD: fails unless there are at least as many compiled as shaders/ready/ has materials (Windows and Linux). And unless the wiki of docs/wiki is in there."""
import glob, hashlib, os, struct, subprocess, sys, tarfile, zipfile
def index(b, under='.godot/shader_cache/'):
    base = struct.unpack_from('<Q', b, 24)[0]; at = struct.unpack_from('<Q', b, 32)[0]; n = struct.unpack_from('<I', b, at)[0]; at += 4; r = {}
    for _ in range(n):
        l = struct.unpack_from('<I', b, at)[0]; name = b[at+4:at+4+l].rstrip(b'\0').decode(); at += 4+l; o, s = struct.unpack_from('<QQ', b, at); at += 36
        if under in name: r[name.split(under)[1]] = b[base+o:base+o+s]
    return r
def one(exe, out):
    """What Godot does for embed_pck, and the library in there as well. Windows loads one only from the disk, so the list of libraries names the place where scripts/core.gd puts it."""
    d = os.path.dirname(os.path.abspath(exe)); e = bytearray(open(exe, 'rb').read()); b = open(os.path.splitext(exe)[0]+'.pck', 'rb').read(); lib = open(d+'/messiah_native.dll', 'rb').read()
    v, flags = struct.unpack_from('<I', b, 4)[0], struct.unpack_from('<I', b, 20)[0]; base, at = struct.unpack_from('<QQ', b, 24); end = at; n = struct.unpack_from('<I', b, at)[0]; at += 4; rows = {}
    assert b[:4] == b'GDPC' and v in (3, 4) and flags == 2, 'Godot writes this file differently now, see save_pack in editor_export_platform.cpp'
    for _ in range(n): l = struct.unpack_from('<I', b, at)[0]; rows[b[at+4:at+4+l].rstrip(b'\0')] = b[at+4+l:at+40+l]; at += 40+l
    lst = b'.godot/extension_list.cfg'; was = struct.unpack_from('<QQ', rows[lst]); assert b[base+was[0]:base+was[0]+was[1]].split() == [b'res://native/messiah.gdextension'], 'There are other libraries now'
    h = hashlib.sha256(lib).hexdigest()[:16].encode(); p = bytearray(b[:end])
    for name, x in ((lst, b'user://native/'+h+b'/messiah.gdextension\n'), (b'native/bin/messiah_native.dll', lib), (b'native/bin/one', h)):
        p += bytes(-len(p) % 16); rows[name] = struct.pack('<QQ16sI', len(p)-base, len(x), hashlib.md5(x).digest(), 0); p += x
    p += bytes(-len(p) % 16); struct.pack_into('<Q', p, 32, len(p)); p += struct.pack('<I', len(rows))
    for name, x in rows.items(): name += bytes(-len(name) % 4); p += struct.pack('<I', len(name))+name+x
    e += bytes(-len(e) % 512); start = len(e); p += bytes(-(len(p)+12) % 8)
    # The program finds its files by the section "pck". It goes behind all others, as in fixup_embedded_pck in Godot: where it stood, its size covers the resources, and Windows finds no icon.
    pe = struct.unpack_from('<I', e, 60)[0]; s = pe+24+struct.unpack_from('<H', e, pe+20)[0]; z = s+40*struct.unpack_from('<H', e, pe+6)[0]; k = next(k for k in range(s, z, 40) if e[k:k+8] == b'pck'+bytes(5))
    page, = struct.unpack_from('<I', e, pe+24+32); size, = struct.unpack_from('<I', e, pe+24+56); struct.pack_into('<I', e, k-32, struct.unpack_from('<I', e, k-32)[0]+page)   # no gap where it stood
    e[k:z] = e[k+40:z]+struct.pack('<8s6I2HI', b'pck', 8, size, len(p), start, 0, 0, 0, 0, 0x40000000); struct.pack_into('<I', e, pe+24+56, size+page)
    open(out, 'wb').write(e+p+struct.pack('<Q', len(p))+b'GDPC'); print('%s: %d files, %d MB' % (out, len(rows), os.path.getsize(out) >> 20))
def store(p, out):
    """The same .zip, but what is big lies in there as it is, so that a game finds its own pieces again. It packs by 8 % only."""
    with zipfile.ZipFile(p) as a, zipfile.ZipFile(out, 'w') as b:
        for i in a.infolist(): x = a.read(i); i.compress_type = zipfile.ZIP_STORED if len(x) > 1 << 23 else zipfile.ZIP_DEFLATED; b.writestr(i, x)
def parts(p):
    """The list of what a file is made of, from its first byte to its last, for scripts/pieces.gd: a line `MD5 size` for each file in the .pck and for each MB of all else, `0 size` for zeros."""
    b = open(p, 'rb').read(); stretches = []; rows = []
    if p.endswith('.zip'):
        for i in zipfile.ZipFile(p).infolist(): o = i.header_offset; o += 30+sum(struct.unpack_from('<2H', b, o+26)); stretches.append((o, i.compress_size, i.compress_type == 0 and i.filename.endswith('.pck')))
    elif p.endswith('.tar'):
        for i in tarfile.open(p): stretches.append((i.offset_data, i.size, i.name.endswith('.pck'))) if i.isfile() else None
    else: n = struct.unpack_from('<Q', b, len(b)-12)[0]; assert b[-4:] == b'GDPC'; o = len(b)-12-n; stretches = [(0, o, False), (o, n, True)]
    def add(o, e):
        for k in range(o, e, 1 << 20): x = b[k:min(e, k+(1 << 20))]; rows.append('%s %d' % (hashlib.md5(x).hexdigest() if any(x) else '0', len(x)))
    at = 0
    for o, size, pck in sorted(stretches):
        add(at, o); at = o+size
        if not pck: add(o, at); continue
        assert b[o:o+4] == b'GDPC' and struct.unpack_from('<I', b, o+4)[0] in (3, 4); base, d = struct.unpack_from('<QQ', b, o+24); n = struct.unpack_from('<I', b, o+d)[0]; d += o+4; files = set(); k = o
        for _ in range(n): d += 4+struct.unpack_from('<I', b, d)[0]; files.add((o+base+struct.unpack_from('<Q', b, d)[0], struct.unpack_from('<Q', b, d+8)[0], bytes(b[d+16:d+32]).hex())); d += 36
        for f, s, m in sorted(files):
            if s and f >= k: add(k, f); rows.append('%s %d' % (m, s)); k = f+s
        add(k, at)
    add(at, len(b)); assert sum(int(r.split()[1]) for r in rows) == len(b); return '\n'.join(rows)+'\n'
def icons(exe):
    """The pictures of the icon that Windows shows for a program, the first group in there, by their size in pixels."""
    b = open(exe, 'rb').read(); pe = struct.unpack_from('<I', b, 60)[0]; root = struct.unpack_from('<I', b, pe+24+112+2*8)[0]; first = pe+24+struct.unpack_from('<H', b, pe+20)[0]
    def at(rva): return next(raw+rva-va for size, va, n, raw in (struct.unpack_from('<4I', b, first+40*k+8) for k in range(struct.unpack_from('<H', b, pe+6)[0])) if va <= rva < va+n)
    res = at(root)
    def rows(o): named, ids = struct.unpack_from('<2H', b, res+o+12); return [struct.unpack_from('<2I', b, res+o+16+8*k) for k in range(named+ids)]
    def data(o):   # the first language
        while o >> 31: o = rows(o & 0x7fffffff)[0][1]
        rva, n = struct.unpack_from('<2I', b, res+o); return b[at(rva):at(rva)+n]
    kinds = dict(rows(0)); pics = dict(rows(kinds[3] & 0x7fffffff)); g = data(kinds[14])
    return {g[6+14*k] or 256: data(pics[struct.unpack_from('<H', g, 6+14*k+12)[0]]) for k in range(struct.unpack_from('<H', g, 4)[0])}
def icon(exe):
    ico = open(os.path.join(os.path.dirname(__file__), '../../media/steam/icons/shortcut_icon.ico'), 'rb').read(); ours = {}
    for k in range(struct.unpack_from('<H', ico, 4)[0]): w, n, o = struct.unpack_from('<B7x2I', ico, 6+16*k); ours[w or 256] = ico[o:o+n]
    if icons(exe) != ours: return exe+' does not have our icon, see application/icon in export_presets.cfg'
    print('icon of this program: ours, in %d sizes' % len(ours))
def mac(p, *under):
    with zipfile.ZipFile(p) as z: return index(z.read(next(n for n in z.namelist() if n.endswith('.pck'))), *under)
def wiki(p):
    """The pages of the wiki the game shows, see addons/wiki."""
    pages = mac(p, 'docs/wiki/') if p.endswith('.zip') else index(open(os.path.splitext(p)[0]+'.pck', 'rb').read(), 'docs/wiki/')
    have = sum(n.endswith('.md') for n in pages); want = len(glob.glob(os.path.join(glob.escape(os.path.dirname(os.path.abspath(__file__))), '../../docs/wiki/*.md')))
    if 'README.md' not in pages or have < want: sys.exit('The wiki is missing in %s: %d of %d pages, see addons/wiki' % (p, have, want))
def pieces(d, bad=None, kept=None):
    """Godot's files for Metal, see rendering_shader_container_metal.cpp: before each packed piece lies [stage, packed size, 1, size], after it [vertex mask, keeps its place, fast, hash of the source, size of source, size of library]."""
    packed = []; heads = []; names = []
    for f in sorted(glob.glob(d+'/**/*.metal.cache', recursive=True)):
        b = open(f, 'rb').read(); i = b.find(b'\x28\xb5\x2f\xfd')
        while i >= 0:
            n, how, size = struct.unpack_from('<3I', b, i-12); e = i+n+(-n) % 4; src = lib = -1
            if how == 1 and e+52 <= len(b): still, h, src, lib = struct.unpack_from('<4xI4x32s2I', b, e)
            if src+lib == size: packed.append(b[i:i+n]); heads.append((still, h, src, lib)); names.append('%s stage %d' % (f[len(d):].lstrip('/'), struct.unpack_from('<I', b, i-16)[0])); i = e-4
            i = b.find(b'\x28\xb5\x2f\xfd', i+4)
    b = subprocess.run(['zstd', '-dcq'], input=b''.join(packed), stdout=subprocess.PIPE, check=True).stdout; at = 0
    for (still, h, src, lib), name in zip(heads, names):
        a = at+src; at = a+lib; k = h.hex()+'i'*still
        ok = b[a:a+4] == b'MTLB' and lib > 24 and struct.unpack_from('<Q', b, a+16)[0] == lib and hashlib.sha256(b[a-src:a]).digest() == h   # Apple writes the size of a library into it
        if ok and kept and not os.path.exists(kept+'/other'):   # those with flags it does not know the stand-in passes on and keeps none
            p = os.path.join(kept, k); ok = os.path.exists(p) and open(p, 'rb').read() == b[a:at]; name += '' if ok else ', with a library not made of it'
        if ok: yield k, b[a:at]
        elif bad is not None: bad.setdefault(k, (b[a-src:a], []))[1].append(name)
if __name__ == '__main__':
    if sys.argv[1] == 'one': sys.exit(one(sys.argv[2], sys.argv[3]))
    if sys.argv[1] == 'store': sys.exit(store(sys.argv[2], sys.argv[3]))
    if sys.argv[1] == 'parts': [open(f+'.parts', 'w').write(parts(f)) for f in sys.argv[2:]]; sys.exit()
    if sys.argv[1] == 'icon': sys.exit(icon(sys.argv[2]))
    if sys.argv[1] == 'keep':
        o = sys.argv[3]; os.makedirs(o, exist_ok=True); bad = {}; n = 0
        for k, b in dict(pieces(sys.argv[2], bad, sys.argv[4] if len(sys.argv) > 4 else None)).items(): open(os.path.join(o, k), 'wb').write(b); n += 1
        print('%d compiled pieces, %d not compiled' % (n, len(bad)))
        for k, (b, at) in bad.items():
            os.makedirs(o+'/bad', exist_ok=True); open(os.path.join(o, 'bad', k+'.metal'), 'wb').write(b); print('  %s in %s' % (k, ', '.join(at)))
        sys.exit(bool(bad) or not n)
    if sys.argv[1] == 'lacks':
        have = {x.split('.')[0] for x in index(open(sys.argv[2], 'rb').read())}; [print(x) for x in sys.stdin.read().split() if x.split('.')[0] not in have]; sys.exit()
    if sys.argv[1] == 'has':
        p = sys.argv[2]; wiki(p); n = 0 if p.endswith('.zip') else len({x.split('.')[0] for x in index(open(os.path.splitext(p)[0]+'.pck', 'rb').read())}); want = 78 + len(os.listdir(os.path.join(os.path.dirname(__file__), '../../shaders/ready')))
        print('shaders in this build:', n or 'see pck.py same'); sys.exit(0 if n >= want or p.endswith('.zip') else 'Too few: the engine alone brings 78, and shaders/ready is missing')
    m = mac(sys.argv[2])
    if sys.argv[1] == 'take':
        for n, b in m.items():
            if '..' in n or not n.endswith('.metal.cache'): continue
            p = os.path.join(sys.argv[3], n); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(b)
        print(len(m), 'shaders for Metal')
    else:
        fam = lambda d: {n.split('.')[0] for n in d}; gone = fam(index(open(sys.argv[3], 'rb').read()))-fam(m)
        print('%d shaders for Metal, %d missing' % (len(m), len(gone))); [print('  '+g) for g in sorted(gone)]
        if gone: print('::warning::%d shaders of the Mac build are missing here, the job "Mac" compiles them' % len(gone))
