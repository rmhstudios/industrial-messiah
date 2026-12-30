"""For one run: what a Mac writes for the same disk, and which of our variants it takes. Removed again."""
import plistlib, struct, subprocess, sys, os, itertools, zlib
import importlib.util; sp = importlib.util.spec_from_file_location("dmg", os.path.join(os.path.dirname(os.path.abspath(__file__)), "dmg.py")); dmg = importlib.util.module_from_spec(sp); sp.loader.exec_module(dmg)
def sh(*a): r = subprocess.run(a, capture_output=True, text=True); return r.returncode, (r.stdout + r.stderr).strip()
def split(p):
    f = open(p, "rb").read(); k = f[-512:]; at, size = struct.unpack(">QQ", k[216:232]); return f[:at], f[at:at + size], k
def show(p):
    d, x, k = split(p); print("koly", k[:88].hex(), k[88:92].hex(), k[216:232].hex(), k[352:364].hex(), k[488:].hex(), "file", os.path.getsize(p))
    pl = plistlib.loads(x); print("keys", {a: list(b) if isinstance(b, dict) else b for a, b in pl.items()})
    for n, l in pl["resource-fork"].items():
        for e in l: print(n, {a: (len(b), b[:204].hex() if n == "blkx" else b[:64].hex()) if a == "Data" else b for a, b in e.items()})
    for e in pl["resource-fork"]["blkx"]:
        m = e["Data"]; n = struct.unpack(">I", m[200:204])[0]; print(n, "runs"); [print("  ", ["%x" % v for v in struct.unpack(">IIQQQQ", m[204 + 40 * i:244 + 40 * i])]) for i in list(range(min(n, 4))) + list(range(max(4, n - 3), n))]
raw = sys.argv[1]
print("raw as it is", sh("hdiutil", "imageinfo", raw)[0]); os.link(raw, "raw.dmg"); print("raw called dmg", sh("hdiutil", "imageinfo", "raw.dmg")[0]); os.link(raw, "raw.iso"); print("raw called iso", sh("hdiutil", "imageinfo", "raw.iso")[0])
print(sh("hdiutil", "convert", "raw.iso", "-format", "UDZO", "-o", "apple.dmg")); show("apple.dmg") if os.path.exists("apple.dmg") else None
dmg.pack(raw, "ours.dmg"); print("ours"); show("ours.dmg"); D, X, K = split("ours.dmg")
theirs = plistlib.loads(split("apple.dmg")[1]) if os.path.exists("apple.dmg") else None
def build(name, seg=False, desc=None, plst=False, noplst=False, attrs=None, zero=None, ident=None):
    p = plistlib.loads(X); e = p["resource-fork"]["blkx"][0]; m = bytearray(e["Data"])
    if desc is not None: m[36 + 0:40] = m[36:40]; m[36:40] = struct.pack(">I", desc)
    if zero is not None:
        for i in range(struct.unpack(">I", m[200:204])[0]):
            if m[204 + 40 * i:208 + 40 * i] == struct.pack(">I", 2): m[204 + 40 * i:208 + 40 * i] = struct.pack(">I", zero)
    e["Data"] = bytes(m); e["ID"] = ident or e["ID"]
    if plst: p["resource-fork"]["plst"] = [{"Attributes": "0x0050", "Data": bytes(1032), "ID": "0", "Name": ""}]
    if noplst: del p["resource-fork"]["plst"]
    x = plistlib.dumps(p); k = bytearray(K); k[216:232] = struct.pack(">QQ", len(D), len(x))
    if seg: k[64:80] = os.urandom(16)
    f = "v-%s.dmg" % name; open(f, "wb").write(D + x + bytes(k)); r = sh("hdiutil", "imageinfo", f); print("variant", name, r[0], "" if r[0] == 0 else r[1][-160:]); return r[0] == 0
build("same")
for n, o in {"seg": dict(seg=True), "desc": dict(desc=0xFFFFFFFE), "desc0-id-1": dict(ident="-1"), "plst": dict(plst=True), "noplst": dict(noplst=True), "zero": dict(zero=0), "raw1": dict(zero=0, seg=True), "seg+desc": dict(seg=True, desc=0xFFFFFFFE), "seg+plst": dict(seg=True, plst=True), "all": dict(seg=True, desc=0xFFFFFFFE, plst=True, zero=0)}.items(): build(n, **o)
if theirs:   # their list around our data, and ours around theirs
    AD, AX, AK = split("apple.dmg"); k = bytearray(AK); k[216:232] = struct.pack(">QQ", len(AD), len(X)); open("m1.dmg", "wb").write(AD + X + k); print("their data and end, our list", sh("hdiutil", "imageinfo", "m1.dmg")[0])
    k = bytearray(K); k[216:232] = struct.pack(">QQ", len(D), len(AX)); open("m2.dmg", "wb").write(D + AX + k); print("our data and end, their list", sh("hdiutil", "imageinfo", "m2.dmg")[0])
    k = bytearray(AK); k[32:40] = K[32:40]; k[216:232] = K[216:232]; k[492:500] = K[492:500]; open("m3.dmg", "wb").write(D + X + k); print("our data and list, their end", sh("hdiutil", "imageinfo", "m3.dmg")[0])
