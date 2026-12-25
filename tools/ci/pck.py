"""Looks into exported builds. pck.py take MAC.zip DIR: the compiled Metal shaders. pck.py same MAC.zip LINUX.pck: does the Mac build have every shader the Linux build has?"""
import os, struct, sys, zipfile
def index(b):
    base = struct.unpack_from('<Q', b, 24)[0]; at = struct.unpack_from('<Q', b, 32)[0]; n = struct.unpack_from('<I', b, at)[0]; at += 4; r = {}
    for _ in range(n):
        l = struct.unpack_from('<I', b, at)[0]; name = b[at+4:at+4+l].rstrip(b'\0').decode(); at += 4+l; o, s = struct.unpack_from('<QQ', b, at); at += 36
        if '.godot/shader_cache/' in name: r[name.split('.godot/shader_cache/')[1]] = b[base+o:base+o+s]
    return r
def mac(p):
    with zipfile.ZipFile(p) as z: return index(z.read(next(n for n in z.namelist() if n.endswith('.pck'))))
if __name__ == '__main__':
    m = mac(sys.argv[2])
    if sys.argv[1] == 'take':
        for n, b in m.items():
            if '..' in n or not n.endswith('.metal.cache'): continue
            p = os.path.join(sys.argv[3], n); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(b)
        print(len(m), 'shaders for Metal')
    else:
        fam = lambda d: {n.rsplit('/', 1)[0] for n in d}; gone = fam(index(open(sys.argv[3], 'rb').read()))-fam(m)
        print('%d shaders for Metal, %d missing' % (len(m), len(gone))); [print('  '+g) for g in sorted(gone)]
        if gone: print('::warning::%d shaders of the Mac build are compiled at the first start, until the job "Mac" has run on main' % len(gone))
