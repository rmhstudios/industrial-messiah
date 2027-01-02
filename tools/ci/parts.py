"""What a game loads only the new pieces of, see scripts/pieces.gd.
parts.py list FILE ...: writes what each is made of, a single exe, a .zip or a .tar, into FILE.parts.
parts.py store MAC.zip OUT.zip: the same with the big files not packed."""
import hashlib, struct, sys, tarfile, zipfile
def store(p, out):
    """The same .zip, but what is big lies in there as it is, so that a game finds its own pieces again. It packs by 8 % only."""
    with zipfile.ZipFile(p) as a, zipfile.ZipFile(out, 'w') as b:
        for i in a.infolist(): x = a.read(i); i.compress_type = zipfile.ZIP_STORED if len(x) > 1 << 23 else zipfile.ZIP_DEFLATED; b.writestr(i, x)
def pieces(p):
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
if __name__ == '__main__':
    if sys.argv[1] == 'store': sys.exit(store(sys.argv[2], sys.argv[3]))
    for f in sys.argv[2:]: open(f+'.parts', 'w', newline='\n').write(pieces(f))
