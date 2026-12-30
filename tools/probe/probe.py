import ctypes, ctypes.wintypes as w, os, shutil, struct, subprocess, sys, time
k = ctypes.WinDLL('kernel32', use_last_error=True)
class SI(ctypes.Structure): _fields_ = [('cb', w.DWORD), ('a', w.LPWSTR), ('b', w.LPWSTR), ('c', w.LPWSTR)] + [('d%d' % i, w.DWORD) for i in range(8)] + [('e', w.WORD), ('f', w.WORD), ('g', ctypes.c_void_p), ('h1', w.HANDLE), ('h2', w.HANDLE), ('h3', w.HANDLE)]
class PI(ctypes.Structure): _fields_ = [('p', w.HANDLE), ('t', w.HANDLE), ('pid', w.DWORD), ('tid', w.DWORD)]
def start(p, args='--headless -- --trial nothing', env=None):
    si = SI(); si.cb = ctypes.sizeof(si); pi = PI(); c = ctypes.create_unicode_buffer('"%s" %s' % (p, args))
    ok = k.CreateProcessW(None, c, None, None, False, 0x08000020, None, None, ctypes.byref(si), ctypes.byref(pi)); e = ctypes.get_last_error()
    print('START', p, 'ok' if ok else 'ERROR %d %s' % (e, ctypes.FormatError(e)), flush=True)
    if ok: time.sleep(1); k.TerminateProcess(pi.p, 0); k.CloseHandle(pi.p)
src = os.path.abspath(sys.argv[1]); d = os.path.abspath('probe dir'); os.makedirs(d+'/zip'); os.makedirs(d+'/next')
for f in os.listdir(src): shutil.copy(src+'/'+f, d+'/zip/'+f); shutil.copy(src+'/'+f, d+'/next/'+f)
open(d+'/next/messiah_native.dll', 'ab').write(b'newer\n')
pck = os.path.abspath('tools/ci/pck.py')
subprocess.check_call([sys.executable, '-I', pck, 'one', d+'/zip/IndustrialMessiah.exe', d+'/one.exe']); subprocess.check_call([sys.executable, '-I', pck, 'one', d+'/next/IndustrialMessiah.exe', d+'/new.exe'])
for n in ('one.exe', 'new.exe'):
    b = open(d+'/'+n, 'rb').read(4096); pe = struct.unpack_from('<I', b, 60)[0]; s = pe+24+struct.unpack_from('<H', b, pe+20)[0]; c = struct.unpack_from('<H', b, pe+6)[0]
    print(n, os.path.getsize(d+'/'+n), 'image', struct.unpack_from('<I', b, pe+80), [struct.unpack_from('<8s4I', b, s+40*i) for i in range(c-2, c)])
for n in ('zip/IndustrialMessiah.exe', 'one.exe', 'new.exe'): start((d+'/'+n).replace('/', '\\'))
script = os.path.abspath('tools/probe/probe.gd').replace('\\', '/')
for kind in ('zip', 'one'):
    g = d+'/game '+kind; os.makedirs(g)
    if kind == 'zip': [shutil.copy(d+'/zip/'+f, g+'/'+f) for f in os.listdir(d+'/zip')]; x = g+'/IndustrialMessiah.exe'
    else: x = g+'/IndustrialMessiah.exe'; shutil.copy(d+'/one.exe', x)
    open(g+'/override.cfg', 'w').write('[autoload]\nProbe="*%s"\n' % script)
    for turn in (1, 2):   # the single exe begins a second time by itself on turn 1 only
        out = '%s%d.txt' % (kind, turn); env = dict(os.environ, PROBE=d.replace('\\', '/'), PROBE_OUT=out, APPDATA=d+'\\data_'+kind); env.pop('MESSIAH_AGAIN', None); t = time.time(); os.makedirs(env['APPDATA'], exist_ok=True)
        p = subprocess.Popen([x, '--headless'], cwd=g, env=env, stdout=open(d+'/log_'+out, 'w'), stderr=subprocess.STDOUT)
        while time.time()-t < 45 and not (os.path.exists(d+'/'+out) and 'end' in open(d+'/'+out).read().split('\n')): time.sleep(0.5)
        print('=== game', kind, 'turn', turn, 'after %.0f s' % (time.time()-t)); print(open(d+'/'+out).read() if os.path.exists(d+'/'+out) else 'nothing', flush=True); print(open(d+'/log_'+out, errors='replace').read()[-1500:])
        if os.path.exists(d+'/made.exe'): start((d+'/made.exe').replace('/', '\\')); os.remove(d+'/made.exe') if not time.sleep(1) else None
        subprocess.call('taskkill /F /IM IndustrialMessiah.exe', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
