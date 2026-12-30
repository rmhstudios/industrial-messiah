"""For one run: which disks and which packing a Mac opens. Removed again."""
import glob, os, subprocess, sys
import importlib.util; sp = importlib.util.spec_from_file_location("dmg", os.path.join(os.path.dirname(os.path.abspath(__file__)), "dmg.py")); dmg = importlib.util.module_from_spec(sp); sp.loader.exec_module(dmg)
def sh(*a): r = subprocess.run(a, capture_output=True, text=True); return r.returncode, (r.stdout + r.stderr).strip()[-300:]
print(sh("sw_vers")); d = sys.argv[1]
def opens(f):
    os.makedirs("mnt", exist_ok=True); r = sh("hdiutil", "attach", "-nobrowse", "-readonly", "-mountpoint", "mnt", f); got = sorted(os.listdir("mnt")) if r[0] == 0 else r[1]; how = sh("mount")[1].splitlines()[-1] if r[0] == 0 else ""
    if r[0] == 0: got = [got, os.path.islink("mnt/Applications"), os.path.exists("mnt/Game.app/Contents/b") and os.path.getsize("mnt/Game.app/Contents/b")]; sh("hdiutil", "detach", "-force", "mnt")
    print("  %-22s" % f, "OPENS" if r[0] == 0 else "no", got, how, "| verify", sh("hdiutil", "verify", f)[0], "| info", sh("hdiutil", "imageinfo", f)[0])
sh("hdiutil", "create", "-volname", "Game", "-srcfolder", d + "/tree", "-fs", "HFS+", "-format", "UDZO", "mac.dmg"); print("made by a Mac"); opens("mac.dmg"); sh("hdiutil", "convert", "mac.dmg", "-format", "UDTO", "-o", "mac"); os.rename("mac.cdr", "macraw.dmg"); opens("macraw.dmg"); dmg.pack("macraw.dmg", "mac-ours.dmg"); opens("mac-ours.dmg")
for f in sorted(glob.glob(d + "/*.raw")):
    n = os.path.basename(f)[:-4]; print(n); os.link(f, n + ".iso"); os.link(f, n + ".raw.dmg"); opens(n + ".iso"); opens(n + ".raw.dmg"); dmg.pack(f, n + "-ours.dmg"); opens(n + "-ours.dmg"); r = sh("hdiutil", "convert", n + ".iso", "-format", "UDZO", "-o", n + "-apple.dmg"); print("  convert", r[0]); r[0] or opens(n + "-apple.dmg")
