"""For one run: which packing a Mac opens. Removed again."""
import itertools, os, plistlib, struct, subprocess, sys, zlib
def sh(*a): r = subprocess.run(a, capture_output=True, text=True); return r.returncode, (r.stdout + r.stderr).strip()[-200:]
def check(c): return struct.pack(">II", 2, 32) + struct.pack(">I", c) + bytes(124)
def pack(raw, to, piece, zeros, stored, ident, end, whole, pad):
    b = open(raw, "rb").read(); b += bytes(-len(b) % 512); runs = []; out = b""; n = len(b) // 512
    for s in range(0, n, piece):
        p = b[s * 512:(s + piece) * 512]; z = zlib.compress(p, 9); k = 0x80000005
        if zeros and not any(p): k, z = 2, b""
        elif stored and len(z) >= len(p): k, z = 1, p
        runs.append(struct.pack(">IIQQQQ", k, 0, s, len(p) // 512, len(out), len(z))); out += z
    runs.append(struct.pack(">IIQQQQ", 0xFFFFFFFF, 0, n, 0, len(out), 0)); c = zlib.crc32(b)
    m = b"mish" + struct.pack(">IQQQII", 1, 0, n, 0, piece + 8, 0xFFFFFFFE if whole else 0) + bytes(24) + check(c) + struct.pack(">I", len(runs)) + b"".join(runs)
    name = "Game                             (Apple_ISO : 0)" if whole else "whole disk (unknown partition : 0)"
    x = plistlib.dumps({"resource-fork": {"blkx": [{"Attributes": "0x0050", "CFName": name, "Data": m, "ID": ident, "Name": name}], "plst": [{"Attributes": "0x0050", "Data": bytes(1032), "ID": "0", "Name": ""}] if pad else []}})
    k = b"koly" + struct.pack(">IIIQQQQQII", 4, 512, 1, 0, 0, len(out), 0, 0, 0 if end else 1, 1) + (os.urandom(16) if end else bytes(16)) + check(zlib.crc32(out)) + struct.pack(">QQ", len(out), len(x)) + bytes(120) + check(zlib.crc32(struct.pack(">I", c))) + struct.pack(">IQ", 2 if end else 1, n) + bytes(12)
    open(to, "wb").write(out + x + k)
def opens(f):
    os.makedirs("mnt", exist_ok=True); r = sh("hdiutil", "attach", "-nobrowse", "-readonly", "-mountpoint", "mnt", f); ok = r[0] == 0 and os.path.exists("mnt/Game.app/Contents/b"); r[0] or sh("hdiutil", "detach", "-force", "mnt")
    return "OPENS verify %d" % sh("hdiutil", "verify", f)[0] if ok else "no " + r[1]
d = sys.argv[1]
for raw in ["iso", "hfs"]:
    for v in itertools.product((512, 2048), (1, 0), (1, 0), ("0", "-1"), (0, 1), (0, 1), (0, 1)):
        if v[2] != v[1] or v[6] != v[5]: continue
        f = "t.dmg"; pack(d + "/" + raw + ".raw", f, *v); print(raw, "piece %d zeros %d stored %d id %2s end %d whole %d plst %d" % v, opens(f), flush=True)
