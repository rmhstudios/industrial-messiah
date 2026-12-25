"""Collects the licence texts of every Rust crate in the native core into assets/licences/rust.txt, which the game shows under Credits.
Run after changing native/Cargo.toml: python tools/licences.py"""
import json, subprocess, os, glob
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); meta = json.loads(subprocess.run(['cargo', 'metadata', '--format-version', '1', '--locked'], cwd=root + '/native', capture_output=True, text=True, check=True).stdout)
texts = {}
for p in sorted(meta['packages'], key=lambda p: p['name']):
    if p['source'] is None: continue   # our own
    d = os.path.dirname(p['manifest_path']); files = sorted(f for f in glob.glob(d + '/*') if os.path.basename(f).upper().startswith(('LICENSE', 'LICENCE', 'COPYING', 'NOTICE')) and os.path.isfile(f))
    mit = [f for f in files if 'MIT' in f.upper()]   # where there is a choice, MIT is the shortest to carry along
    for f in (mit or files): texts.setdefault(open(f, encoding='utf-8', errors='replace').read().strip(), []).append(p['name'])
    if not files: texts.setdefault('Licence: %s\nSource: %s' % (p['license'], p.get('repository') or ''), []).append(p['name'])
os.makedirs(root + '/assets/licences', exist_ok=True)
with open(root + '/assets/licences/rust.txt', 'w', encoding='utf-8') as o:
    for t, names in sorted(texts.items(), key=lambda q: q[1]): o.write(', '.join(sorted(set(names))) + '\n\n' + t + '\n\n\n')
print('%d crates, %d texts' % (len(meta['packages']) - 1, len(texts)))
