"""What tests/online.sh runs: a stand-in for RMH Studios (sign in, the worlds, who hosts) and for its crossing, by the contract in docs/NETWORKING.md, and real
games that play against them. Each scene has its own of all of it, so they run side by side. `online.py PORT [scene ...]`, `online.py browse URL` is the browser."""
import atexit, base64, hashlib, hmac, json, os, re, secrets, select, shutil, signal, socket, subprocess, sys, tempfile, threading, time, urllib.parse, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
b64 = lambda b: base64.urlsafe_b64encode(b).decode().rstrip('=')
def token(d, key): p = b64(json.dumps(d).encode()); return p + '.' + b64(hmac.new(key.encode(), p.encode(), 'sha256').digest())
def opened(t, key):
    p, _, m = t.partition('.'); assert hmac.compare_digest(m, b64(hmac.new(key.encode(), p.encode(), 'sha256').digest())); return json.loads(base64.urlsafe_b64decode(p + '=' * (-len(p) % 4)))

if sys.argv[1] == 'browse':   # as somebody who is signed in on the site and says yes. Another page knocks first, with a word of its own
    class Stay(urllib.request.HTTPRedirectHandler):
        def redirect_request(s, *a): return None
    try: urllib.request.build_opener(Stay).open(urllib.request.Request(sys.argv[2], headers={'X-User': os.environ['PLAYER']}), timeout=10); to = ''
    except urllib.error.HTTPError as e: to = e.headers['Location']
    try: urllib.request.urlopen(to.split('?')[0] + '?code=evil&state=guessed', timeout=5)
    except urllib.error.HTTPError as e: assert e.code == 400
    urllib.request.urlopen(to, timeout=10).read(); sys.exit()

class No(Exception):
    def __init__(s, code, save=None): super().__init__(code); s.save = save
WORDS = dict(sign_in='Sign in', not_found='There is no such garden', password_needed='That garden has a password', wrong_password='Wrong password', full='Full', banned='You are shut out', not_host='Somebody else hosts now', bad_input='No', no_harbour='No harbour has that code', no_friend='No ship goes there any more', moved_on='They have changed their offer', at_sea='The ship is not there yet')
class Site:
    LEASE = 30; HEARD = 13
    def __init__(s, port, ttl=3600):
        s.codes, s.access, s.refresh, s.worlds, s.log, s.puts, s.answers, s.lock = {}, {}, {}, {}, [], [], [], threading.RLock(); s.kept, s.gone, s.spoil, s.slow, s.hold, s.room = {}, False, False, 0, 0, 1000; s.lose, s.beats = 0, []; s.ttl = ttl; s.down = False; s.ports, s.routes, s.ships = {}, set(), {}; s.secret = secrets.token_hex(16); s.renewed = 0
        s.users = {n.lower(): dict(id='u_' + n.lower(), name=n, handle=n.lower(), who=hashlib.sha256(n.encode()).hexdigest()[:16]) for n in ['Adam', 'Eve', 'Seth', 'Enoch']}
        s.crossing = RealCrossing(port + 5000, s.secret) if os.environ.get('CROSSING') else Crossing(port + 1, s.secret); site = s
        class H(BaseHTTPRequestHandler):
            protocol_version = 'HTTP/1.1'
            def log_message(s, *a): pass
            def do(s):
                raw = s.rfile.read(int(s.headers.get('Content-Length') or 0))
                if site.down: s.connection.shutdown(socket.SHUT_RDWR); s.close_connection = True; return
                if site.lose and s.path.endswith('/beat'): site.lose -= 1; time.sleep(9); s.close_connection = True; return   # lost on the way: the game waits for as long as it likes
                u = urllib.parse.urlsplit(s.path); q = dict(urllib.parse.parse_qsl(u.query)); code, body, more = 200, b'', {}
                try:
                    r = site.oauth(s, u.path, q, raw) if u.path.startswith('/api/auth/') else site.cloud(s, s.command, u.path, q, raw) if u.path.startswith('/api/cloud-saves') else site.harbour(s, s.command, u.path, raw) if u.path.startswith('/api/harbours') else site.ask(s, s.command, u.path, q, raw)
                    if isinstance(r, str): code, more = 302, {'Location': r}
                    elif isinstance(r, bytes): body, more, code = r, {'Content-Type': 'application/octet-stream'}, 200 if r else 204
                    else: body, more = json.dumps(r).encode(), {'Content-Type': 'application/json'}
                except No as e:
                    c = str(e); code = {'sign_in': 401, 'not_found': 404, 'not_host': 409, 'invalid_grant': 400, 'conflict': 409, 'no_harbour': 404, 'no_friend': 409, 'moved_on': 409, 'at_sea': 409, 'newer_save': 409, 'full': 409, 'damaged': 422}.get(c, 403); body = json.dumps({'error': WORDS.get(c, c), 'code': c, **({'save': e.save} if e.save else {})}).encode(); more = {'Content-Type': 'application/json'}
                if site.gone: site.gone = False; s.connection.shutdown(socket.SHUT_RDWR); s.close_connection = True; return   # it is done, and nobody hears of it
                site.answers.append((s.headers.get('Authorization', '')[7:], u.path, code, body if len(body) < 5000 else b''))
                s.send_response(code); [s.send_header(k, v) for k, v in more.items()]; s.send_header('Content-Length', str(len(body))); s.end_headers(); s.wfile.write(body)
            do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do
        ThreadingHTTPServer.daemon_threads = True; s.http = ThreadingHTTPServer(('127.0.0.1', port), H); threading.Thread(target=s.http.serve_forever, daemon=True).start()
    def oauth(s, h, path, q, raw):
        if path.endswith('/authorize'):
            assert q['client_id'] == 'industrial-messiah' and q['code_challenge_method'] == 'S256' and set(q['scope'].split()) >= {'openid', 'offline_access', 'worlds'} and re.match(r'http://127\.0\.0\.1:\d+/callback$', q['redirect_uri']) and len(q['state']) > 20
            c = secrets.token_urlsafe(16); s.codes[c] = (h.headers['X-User'], q['redirect_uri'], q['code_challenge']); return q['redirect_uri'] + '?' + urllib.parse.urlencode({'code': c, 'state': q['state']})
        d = dict(urllib.parse.parse_qsl(raw.decode()))
        with s.lock:
            if path.endswith('/revoke'): s.refresh.pop(d['token'], None); return {}
            if d['grant_type'] == 'authorization_code':
                who, uri, ch = s.codes.pop(d['code'], (None, None, None))
                if who is None or uri != d['redirect_uri'] or b64(hashlib.sha256(d['code_verifier'].encode()).digest()) != ch: raise No('invalid_grant')
            else:
                who = s.refresh.pop(d['refresh_token'], None); s.renewed += 1   # good for one time only
                if who is None: s.log.append('a refresh token was used twice'); raise No('invalid_grant')
            a, r = secrets.token_urlsafe(24), secrets.token_urlsafe(24); s.access[a] = (who, time.time() + s.ttl); s.refresh[r] = who; return dict(access_token=a, refresh_token=r, token_type='Bearer', expires_in=s.ttl + 15)   # says it holds longer than it does: 401 comes as well
    def show(s, w, u):
        mine, member = w['owner'] == u['id'], u['id'] in w['members']; o = next(x for x in s.users.values() if x['id'] == w['owner']); on = time.time() < w['until']
        r = dict(id=w['id'], name=w['name'], owner={k: o[k] for k in ['id', 'name', 'handle']}, visibility=w['visibility'], locked=bool(w['password']), running=on, players=len(w['players']) if on else 0, maxPlayers=8, version=w['version'], playedSeconds=w['seconds'], lastPlayedAt=None, createdAt='2026-12-29T00:00:00Z', mine=mine, member=member)
        if mine or member: r['code'] = w['code']
        return r
    def cloud(s, h, how, path, q, raw):   # worlds on the account, by docs/cloud-saves.md of the site. kept: id -> [owner, name, [versions, the newest last]]
        who, until = s.access.get((h.headers.get('Authorization') or '')[7:], (None, 0))
        if who is None or time.time() > until: raise No('sign_in')
        time.sleep(s.slow + s.hold * (how == 'PUT')); p = path.split('/')[3:]; show = lambda i: dict({k: v for k, v in s.kept[i][2][-1].items() if k != 'raw'}, id=i, name=s.kept[i][1])
        with s.lock:
            if not p: assert q == {'game': 'industrial-messiah'}; return {'saves': [show(i) for i in s.kept if s.kept[i][0] == who]}
            i = p[0]; w = s.kept.get(i); assert re.fullmatch('[0-9a-f]{32}', i)
            if w and w[0] != who: raise No('not_found')
            if how == 'PUT':
                base, sha = int(q['base']), hashlib.sha256(raw).hexdigest(); assert q['game'] == 'industrial-messiah' and q['name'] and q['version'] and int(q['format']) > 5 and int(q['seconds']) >= 0 and q['device']
                if sha != q['sha256']: raise No('damaged')
                if w and w[2][-1]['sha256'] == sha: return {'save': show(i)}
                if not w and base: raise No('not_found')
                if w and int(q['format']) < w[2][-1]['format']: raise No('newer_save', show(i))
                if w and base != w[2][-1]['rev']: raise No('conflict', show(i))
                if not w and sum(x[0] == who for x in s.kept.values()) >= s.room: raise No('full')
                w = s.kept.setdefault(i, [who, '', []]); w[1] = q['name']; now = time.gmtime()
                w[2].append(dict(rev=base + 1, sha256=sha, size=len(raw), version=q['version'], format=int(q['format']), playedSeconds=int(q['seconds']), device=q['device'], savedAt=time.strftime('%Y-%m-%dT%H:%M:%S.000Z', now), raw=raw)); return {'save': show(i)}
            if not w: raise No('not_found')
            if how == 'DELETE': del s.kept[i]; return {'ok': True}
            if p[1] == 'versions': return {'versions': [{k: v for k, v in x.items() if k != 'raw'} for x in reversed(w[2])]}
            b = next(x['raw'] for x in w[2] if x['rev'] == int(q.get('rev', w[2][-1]['rev']))); return b[:-9] + b'\0' * 9 if s.spoil else b
    SAIL = 1.5   # seconds one way
    def harbour(s, h, how, path, raw):   # ships between worlds, by docs/harbours.md of the site
        who, until = s.access.get((h.headers.get('Authorization') or '')[7:], (None, 0))
        if who is None or time.time() > until: raise No('sign_in')
        p = path.split('/')[3:]; i = p[0]; d = json.loads(raw); now = time.time(); assert re.fullmatch('[0-9a-f]{32}', i); good = lambda g: isinstance(g, dict) and len(g) <= 8 and all(isinstance(n, int) and 0 < n <= 10**6 for n in g.values()); what = p[1] if len(p) > 1 else ''
        with s.lock:
            me = s.ports.get(i); world = me['world'] if me else d.get('world')
            w = s.worlds[world] if world else None
            if world and (w['host'] != s.users[who]['id'] or w['epoch'] != d.get('epoch')): raise No('not_host')
            if not world and me and me['owner'] != who: raise No('not_found')
            if how == 'PUT':
                assert d['game'] == 'industrial-messiah' and d['name'] and len(json.dumps(d['about'])) <= 4000
                if not me:
                    c = ''.join(secrets.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(8)); me = s.ports[i] = dict(owner=who, world=d.get('world'), code=c[:4] + '-' + c[4:]); old = d.get('after')
                    if old in s.ports: s.routes |= {frozenset(i if x == old else x for x in r) for r in s.routes if old in r}; [v.update(state='home', due=now) for v in s.ships.values() if old in (v['from'], v['to']) and v['state'] == 'open']
                me.update(name=d['name'], about=d['about'], seen=now)
            elif not me: raise No('not_found')
            elif what == 'friends':
                f = next((k for k, x in s.ports.items() if x['code'].replace('-', '') == d['code'].upper().replace('-', '').replace(' ', '') and k != i), None)
                if not f: raise No('no_harbour')
                s.routes.add(frozenset((i, f)))
            elif what == 'part': s.routes.discard(frozenset((i, d['friend']))); [v.update(state='home', due=now + s.SAIL) for v in s.ships.values() if {v['from'], v['to']} == {i, d['friend']} and v['state'] == 'open']
            elif what == 'voyages':
                assert good(d['cargo']) and d['cargo'] and good(d['pay']) and re.fullmatch('[0-9a-f]{32}', d['id'])
                if d['id'] not in s.ships:
                    if frozenset((i, d['to'])) not in s.routes: raise No('no_friend')
                    s.ships[d['id']] = {'from': i, 'to': d['to'], 'cargo': d['cargo'], 'take': d['cargo'], 'pay': d['pay'], 'state': 'open', 'turn': 'to', 'rev': 0, 'due': now + s.SAIL, 'landed': set()}
            elif what == 'answer':
                v = s.ships[d['id']]; side = 'from' if v['from'] == i else 'to'; assert i in (v['from'], v['to']); other = {'from': 'to', 'to': 'from'}[side]; say = d['say']
                again = v['rev'] == d['rev'] + 1 and (say == 'agree' and v['state'] == 'agreed' and v['turn'] == side or say == 'end' and v['state'] == 'home' or say == 'offer' and v['state'] == 'open' and v['turn'] == other and (v['take'], v['pay']) == (d['take'], d['pay']))
                if not again:
                    if v['state'] != 'open' or v['rev'] != d['rev']: raise No('moved_on')
                    if side == 'to' and v['due'] > now: raise No('at_sea')
                    if say != 'end' and v['turn'] != side: raise No('moved_on')
                    if say == 'offer': assert good(d['take']) and good(d['pay']) and all(n <= v['cargo'].get(k, 0) for k, n in d['take'].items()); v.update(take=d['take'], pay=d['pay'], turn=other)
                    else: v.update(state={'agree': 'agreed', 'end': 'home'}[say], due=now + s.SAIL)
                    v['rev'] += 1
            elif what == 'landed':
                for k in d['ids']:
                    v = s.ships.get(k); assert v is None or i in (v['from'], v['to']) and v['state'] != 'open'
                    if v: v['landed'].add(i)
                    if v and len(v['landed']) == 2: del s.ships[k]
            left = lambda v: max(0, int(v['due'] - now + 0.999)); side = lambda v: 'from' if v['from'] == i else 'to'; far = lambda v: v['to'] if v['from'] == i else v['from']
            return dict(harbour=dict(id=i, name=me['name'], code=me['code']), friends=[dict(id=k, name=s.ports[k]['name'], owner=s.ports[k]['owner'].title(), about=s.ports[k]['about'], away=int(now - s.ports[k]['seen'])) for r in s.routes if i in r for k in r - {i}],
                voyages=[dict(id=k, side=side(v), friend=far(v), friendName=s.ports[far(v)]['name'], wait=left(v), **{x: v[x] for x in ['cargo', 'take', 'pay', 'state', 'turn', 'rev']}) for k, v in s.ships.items() if i in (v['from'], v['to']) and i not in v['landed']])
    def ask(s, h, how, path, q, raw):
        who, until = s.access.get((h.headers.get('Authorization') or '')[7:], (None, 0))
        if who is None or time.time() > until: raise No('sign_in')
        u = s.users[who]; p = path.split('/')[3:]; d = json.loads(raw) if raw and how != 'PUT' else {}
        with s.lock:
            if p == ['me']: return {'user': u}
            if p == [] and how == 'GET': return {'worlds': [s.show(w, u) for w in s.worlds.values() if w['visibility'] == 'public' and q.get('q', '').lower() in w['name'].lower()], 'nextCursor': None}
            if p == ['mine']: return {'worlds': [s.show(w, u) for w in s.worlds.values() if u['id'] == w['owner'] or u['id'] in w['members']]}
            if p == []:
                c = ''.join(secrets.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(8)); w = dict(id='w_' + secrets.token_hex(6), name=d['name'], owner=u['id'], visibility=d['visibility'], password=d.get('password'), code=c[:4] + '-' + c[4:], members=set(), banned=set(), epoch=0, host=None, until=0, heard=0, key='', players=[], heir=None, saves=[], seconds=0, version=None)
                assert d['game'] == 'industrial-messiah' and d['maxPlayers'] == 8; s.worlds[w['id']] = w; return {'world': s.show(w, u)}
            if p[0] == 'code': return {'world': s.show(s.find(lambda w: w['code'] == p[1]), u)}
            if p == ['join']: return s.join(u, d)
            w = s.find(lambda w: w['id'] == urllib.parse.unquote(p[0])); what = p[1] if len(p) > 1 else ''; ep = int(q.get('epoch', d.get('epoch', -1))); now = time.time(); own = w['owner'] == u['id']
            if what in ('beat', 'pass', 'rest') or what == 'save' and 'epoch' in q:
                if ep != w['epoch'] or u['id'] != w['host']: s.log.append((round(now, 1), who, what, ep, 'refused')); raise No('not_host')
            elif not own and what == 'save' and u['id'] in w['banned']: raise No('banned')
            elif not own and (what not in ('leave', 'save') or u['id'] not in w['members']): raise No('not_found')
            if what == 'beat':
                w['until'], w['heard'] = now + s.LEASE, now; s.beats.append(now); w['players'] = d['players']; w['seconds'] = d['seconds']; assert set(d) == {'epoch', 'players', 'seconds'}; return {'ok': True, 'banned': sorted(w['banned']), 'crossing': s.cross(w, u, 'host')}
            if what == 'pass': w['heir'] = (d['to'], now + 30); w['until'] = max(w['until'], now + 30); s.log.append((round(now, 1), who, 'pass', d['to'])); return {'ok': True}
            if what == 'rest': w['until'] = 0; w['heir'] = None; w['players'] = []; s.log.append((round(now, 1), who, 'rest', ep)); return {'ok': True}
            if what == 'save' and how == 'PUT': assert 0 < len(raw) <= 16 << 20; w['saves'].insert(0, (secrets.token_hex(4), raw)); s.puts.append((now, w['id'], ep, who, len(raw))); w['resting'] = False; return {'ok': True, 'saveId': w['saves'][0][0]}
            if what == 'save': return w['saves'][0][1] if w['saves'] else b''
            if what == 'saves': return {'saves': [dict(id=i, createdAt='', playedSeconds=0, size=len(b), version=None, by=None) for i, b in w['saves'][:10]]}
            if what == 'restore': w['saves'].insert(0, next(x for x in w['saves'] if x[0] == d['saveId'])); return {'ok': True}
            if what == 'leave': w['members'].discard(u['id']); return {'ok': True}
            if what == 'ban': (w['banned'].add if d['banned'] else w['banned'].discard)(d['userId']); w['members'].discard(d['userId']); return {'ok': True}
            if how == 'DELETE': del s.worlds[w['id']]; return {'ok': True}
            for k in ['name', 'visibility', 'password']:
                if k in d: w[k] = d[k]
            return {'world': s.show(w, u)}
    def find(s, f):
        for w in s.worlds.values():
            if f(w): return w
        raise No('not_found')
    def join(s, u, d):
        w = s.find(lambda w: w['id'] == d.get('id') if 'id' in d else w['code'] == d.get('code')); in_ = u['id'] == w['owner'] or u['id'] in w['members']; now = time.time(); assert d['version'] and d['build'] and d['format']
        if 'id' in d and w['visibility'] != 'public' and not in_: raise No('not_found')
        if u['id'] in w['banned']: raise No('banned')
        if w['password'] and not in_:
            if 'password' not in d: raise No('password_needed')
            if d['password'] != w['password']: raise No('wrong_password')
        w['members'].add(u['id']); lost = d.get('lost'); dead = lost == w['epoch'] and lost and now - w['heard'] > s.HEARD
        if w['heir'] and now > w['heir'][1]: w['heir'] = None
        if w['heir'] and w['heir'][0] != u['id']: return dict(role='wait', world=s.show(w, u), retryMs=250)
        if w['heir'] or now > w['until'] or dead or w['host'] == u['id']:
            w['epoch'] += 1; w.update(host=u['id'], until=now + s.LEASE, heard=now, key=secrets.token_hex(16), players=[u['id']], heir=None, version=d['version']); s.log.append((round(now, 1), u['name'], 'hosts', w['epoch']))
            return dict(role='host', world=s.show(w, u), epoch=w['epoch'], hostKey=w['key'], hasSave=bool(w['saves']), crossing=s.cross(w, u, 'host'))
        if lost == w['epoch']: return dict(role='wait', world=s.show(w, u), retryMs=1000)
        t = token(dict(w=w['id'], e=w['epoch'], u=u['id'], i=u['who'], n=u['name'], x=int(now + 120)), w['key'])
        return dict(role='guest', world=s.show(w, u), epoch=w['epoch'], ticket=t, crossing=s.cross(w, u, 'guest'))
    def cross(s, w, u, r): return dict(host='127.0.0.1', port=s.crossing.port, token=token(dict(w=w['id'], e=w['epoch'], u=u['id'], r=r, x=int(time.time() + 3600)), s.secret))

class Crossing:
    """All goes through here, and nobody is told where the other is."""
    def __init__(s, port, secret):
        s.port, s.secret = port, secret; s.main = s.bind(port); s.hosts, s.lines, s.passed, s.wrong, s.deaf = {}, {}, 0, 0, ''; threading.Thread(target=s.run, daemon=True).start()
    def bind(s, p): u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.bind(('127.0.0.1', p)); return u
    def cut(s):   # every line there is passes nothing any more, for good. A new one works
        for l in list(s.lines.values()): l.update(cut=True, ok=True)
    def moved(s, who):   # the address of every 'g'uest or 'h'ost has changed: what still comes from there is nobody's, until they say who they are
        for l in s.lines.values(): l[who] = ('127.0.0.1', 9)
    def run(s):
        while True:
            for u in select.select([s.main] + [l['u'] for l in s.lines.values()], [], [], 0.1)[0]:
                b, a = u.recvfrom(65535)
                try: s.heard(u, b, a)
                except Exception as e: s.wrong += 1; print('crossing', type(e), e, b[:20])
            for l in s.lines.values():
                if l['told'] < 10 and not l['ok'] and time.time() - l['last'] > 0.5: s.tell(l)
    def tell(s, l):
        h = s.hosts[(l['w'], l['e'])]; l['told'] += 1; l['last'] = time.time(); s.main.sendto(b'RMHXl' + l['port'].to_bytes(2, 'big'), h['ctl'])
    def heard(s, u, b, a):
        rm = b[:4] == b'RMHX'
        if u is s.main:
            assert rm; k, t = chr(b[4]), b[5:]
            if k in s.deaf: return
            if k == 'L': [l.update(ok=True) for l in s.lines.values() if l['port'] == int.from_bytes(t[:2], 'big') and len(t) == 2]; return
            d = opened(t.decode(), s.secret); at = (d['w'], d['e'])
            if k == 'H': assert d['r'] == 'host'; s.hosts.setdefault(at, {}).update(ctl=a, x=d['x']); u.sendto(b'RMHXh', a)
            elif k == 'G':
                assert d['r'] == 'guest'; h = s.hosts.get(at)
                if not h or 'ctl' not in h: u.sendto(b'RMHXw', a); return
                l = s.lines.get(at + (d['u'], a))   # a line for each address somebody asks from, and the one before stays
                if l is None: n = s.bind(0); l = s.lines[at + (d['u'], a)] = dict(u=n, port=n.getsockname()[1], w=d['w'], e=d['e'], h=None, g=None, bytes=0, guest=a, told=0, ok=False, last=0); s.tell(l)
                u.sendto(b'RMHXg' + l['port'].to_bytes(2, 'big'), a)
            return
        l = next(x for x in s.lines.values() if x['u'] is u)
        if l.get('cut'): return
        if rm:
            if b[4:5] == b'B': d = opened(b[5:].decode(), s.secret); l['h' if d['r'] == 'host' else 'g'] = a
            return
        to = l['h'] if a == l['g'] else l['g'] if a == l['h'] else None
        if to: u.sendto(b, to); s.passed += len(b)

class RealCrossing:
    """The very service that runs at the site, built from web-rs/crates/crossing there: CROSSING=/path/to/rmh-crossing. Its lines take the ports after its own."""
    def __init__(s, port, secret):
        s.port = port; s.lines = {}; s.wrong = 0
        s.p = subprocess.Popen([os.environ['CROSSING']], env={**os.environ, 'CROSSING_SECRET': secret, 'CROSSING_PORT': str(port), 'CROSSING_LINES': '20', 'CROSSING_BIND': '127.0.0.1', 'CROSSING_HEALTH_PORT': str(port)}); atexit.register(s.p.kill)
    @property
    def passed(s): return json.load(urllib.request.urlopen(f'http://127.0.0.1:{s.port}/health', timeout=5))['bytes']

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); GODOT = os.environ.get('GODOT', 'godot')
class Game:
    def __init__(s, scene, name, tag=None, **env):
        s.name, s.scene = name, scene; s.home = f'{scene.dir}/{name}'; os.makedirs(s.home, exist_ok=True); s.logf = f'{scene.dir}/{tag or name}.log'; l = socket.socket(); l.bind(('127.0.0.1', 0)); l.listen(1); scene.ports += 1
        s.p = subprocess.Popen([GODOT, '--headless', '--path', ROOT, '--max-fps', '30', '--', '--bot', 'online', '--drive', str(l.getsockname()[1]), '--port', str(scene.port + 10 + scene.ports), '--site', f'http://127.0.0.1:{scene.port}'], stdout=open(s.logf, 'w'), stderr=subprocess.STDOUT,
            env={**os.environ, 'XDG_DATA_HOME': s.home, 'MESSIAH_BROWSER': scene.browser, 'PLAYER': name.lower(), 'MESSIAH_DISCORD_ID': '', **env}); scene.games.append(s)
        l.settimeout(60); s.c, _ = l.accept(); s.f = s.c.makefile('r'); s.n = 0; s.got = {}
    def start(s, what, *a): s.n += 1; s.c.sendall((json.dumps(dict(id=s.n, do=what, a=a)) + '\n').encode()); return s.n
    def end(s, i, t=90):
        s.c.settimeout(t)
        while i not in s.got: l = s.f.readline(); assert l, f'{s.name} is gone'; d = json.loads(l); s.got[int(d['id'])] = d['r']
        return s.got.pop(i)
    def __call__(s, what, *a, t=90): return s.end(s.start(what, *a), t)
    def on(s, *a): return s('online', *a)
    def kill(s, sig=signal.SIGKILL): s.p.send_signal(sig)
    def log(s): return open(s.logf, errors='replace').read()
class Scene:
    def __init__(s, name, port, top, **o): s.name, s.port, s.dir = name, port, f'{top}/{name}'; os.makedirs(s.dir); s.games, s.bad, s.ports, s.said = [], [], 0, []; s.browser = f'{s.dir}/browser'; open(s.browser, 'w').write(f'#!/bin/sh\nexec python3 "{ROOT}/tests/online.py" browse "$1" >> "{s.dir}/browser.txt" 2>&1\n'); os.chmod(s.browser, 0o755); s.site = Site(port, **o); s.crossing = s.site.crossing; s.t0 = time.time()
    def ok(s, c, what): s.said.append(f"{'ok  ' if c else 'FAIL'} {time.time() - s.t0:5.1f} s  {what}"); s.bad += [] if c else [what]; return c
    def till(s, f, t, what):
        e = time.time() + t; r = None
        while time.time() < e:
            r = f()
            if r: break
            time.sleep(0.1)
        s.ok(r, what); return r
    def crew(s, *names): g = [Game(s, n) for n in names]; i = [x.start('sign_in') for x in g]; r = [x.end(k) for x, k in zip(g, i)]; s.ok(all(q['state'] == 'in' and q['user']['name'] == n for q, n in zip(r, names)), f'signed in: {", ".join(names)}'); return g
    def play(s, host, *guests, password=''):
        w = host.on('create', f'Garden of {host.name}', 'unlisted', password)['world']; r = host('enter', dict(id=w['id'])); s.ok(r.get('role') == 'host', f'{host.name} hosts: {r.get("error", "")}'); host('stands', 60000)
        i = [g.start('enter', dict(code=w['code'].replace('-', ' ').lower(), password=password)) for g in guests]
        for g, k in zip(guests, i): r = g.end(k); s.ok(r.get('role') == 'guest', f'{g.name} is in by code: {r.get("error", "")}, read {r.get("said")}'); s.ok(not any(re.search(r'\d+\.\d+\.\d+\.\d+', t) for t in r['said']), 'no address on the way')
        for g in guests: g('stands', 60000)
        return w
    def together(s, games, t, what):   # all of them in one world, one of them hosts it. t is for one that never comes: on a busy machine a world alone takes 40 s to load
        def told(q):   # everybody knows what they carry. What is used up counts for nothing
            h = next(x for x in q if x['part'] == 'host')['there']; return all({k: n for k, n in h.get(x['me'][1], [0, 0, 0, 0, {}])[4].items() if n} == {k: n for k, n in x['me'][3].items() if n} for x in q)
        def f():
            q = [g('state') for g in games]; n = sorted(g.name for g in games); return q if all(x['plays'] and sorted(x.get('names', [])) == n for x in q) and sum(x['part'] == 'host' for x in q) == 1 and len({(x['epoch'], x['hash']) for x in q}) == 1 and told(q) else None
        r = s.till(f, t, what)
        if not r: s.said.append('     ' + str([{k: g('state').get(k) for k in ['part', 'epoch', 'names', 'plays', 'menu', 'note', 'busy', 'buildings', 'hash']} for g in games]))
        return r or [g('state') for g in games]
    def places(s, games):   # each somewhere else, with something in the pack
        for i, g in enumerate(games): games[0]('give', g.name, 'plate', 5 + i); g('go', 20 + 6 * i, -18 - 4 * i, 0.7 + i, -0.2 - 0.05 * i)
        g = games[0]; g('build', 'belt1', 12, 12); g('build', 'belt1', 13, 12); time.sleep(1.2)
    def same(s, before, after, what, near=1.5, pack=True):
        far = {a['me'][1]: round(sum((x - y) ** 2 for x, y in zip(a['pos'], b['pos'])) ** 0.5, 2) for a, b in zip(after, before)}; s.ok(all(v < near for v in far.values()), f'{what}: where they were, off by {far} m')
        s.ok(all(abs(a['yaw'] - b['yaw']) < 0.02 and abs(a['pitch'] - b['pitch']) < 0.02 for a, b in zip(after, before)), f'{what}: looking the same way'); h = next(x for x in after if 'there' in x)['there']
        s.ok(all(sum((x - y) ** 2 for x, y in zip(h[b['me'][1]][:3], b['pos'])) ** 0.5 < near + 1 for b in before), f'{what}: and the new host knows'); s.ok(after[0]['buildings'] == before[0]['buildings'] and after[0]['hash'] == before[0]['hash'] and after[0]['buildings'] > 0, f"{what}: the same {after[0]['buildings']} buildings")
        if pack: s.ok(all(a['me'][3] == b['me'][3] and b['me'][3] for a, b in zip(after, before)), f"{what}: with their packs {[a['me'][3] for a in after]}, before {[b['me'][3] for b in before]}")
        s.ok(all(a['menus'] == b['menus'] for a, b in zip(after, before)) and all(a['party']['id'] == before[0]['party']['id'] != '' and a['party']['at'] == [] for a in after), f'{what}: nobody saw a menu, one party, no address')
    def end(s):
        for g in s.games:
            if g.p.poll() is None: g.p.kill()
            g.p.wait()
        for g in s.games:
            e = sorted({l.strip()[:200] for l in g.log().splitlines() if re.search('SCRIPT ERROR|handle_crash|panic|^ERROR', l) and not re.search('leaked|still in use', l)}); s.ok(not e, f'no errors in {g.name} {e[:3]}')
            for t in list(s.site.access) + list(s.site.refresh): 
                if t in g.log(): s.ok(False, 'a token is in the log')
        n = {}; two = [p for p in s.site.puts if n.setdefault(p[1], p[2]) > p[2] or n.update({p[1]: p[2]})]; one = {}; [one.setdefault((p[1], p[2]), set()).add(p[3]) for p in s.site.puts]
        s.ok(not two and all(len(v) == 1 for v in one.values()), f'{len(s.site.puts)} saves, one host at a time: {sorted((e, *w) for (_, e), w in one.items())}'); s.ok(not s.crossing.wrong and not [l for l in s.site.log if isinstance(l, str)], 'nothing strange was said to the site or the crossing')

def row(g, name): return next((r for r in g('rows') if r['name'] == name), {})
def at(s, g, name, state, what, t=20): return s.till(lambda: row(g, name) if row(g, name).get('state') == state else None, t, f'{what}: {state}') or s.ok(False, f'     but {row(g, name)} {g("state")["note"]}') or row(g, name)
def played(s, g, name, more, copy=None):   # in, one belt more, saved and out again. How much stands there afterwards
    e = g('own', name, *([copy] if copy else [])); s.ok(e == '' and g('stands', 60000), f'{g.name} plays {name} {e}'); n = g('state')['buildings']
    for k in range(more): g('build', 'belt1', 12 + n % 9 + k, 14 + n // 9)
    s.till(lambda: g('state')['buildings'] == n + more, 10, f'{more} built on {n}'); g('close'); return n + more
def newest(s, name): return next(w[2][-1] for w in s.site.kept.values() if w[1] == name)

def cloud(s):   # one player, two computers
    a = Game(s, 'Adam'); s.ok(a('local', 'Eden') == '', 'a world without an account'); a('close'); s.ok(row(a, 'Eden')['state'] == '', 'nobody is signed in, and nothing is said of it'); a('local', 'Nod'); a('close'); s.ok(not s.site.kept, 'nothing goes anywhere'); a('sign_in')
    at(s, a, 'Eden', 'same', 'signed in, it goes up by itself'); at(s, a, 'Nod', 'same', 'and so does the other'); s.ok(not a('cloud', 'take_off', row(a, 'Nod')).get('error'), 'one of them off again'); n = first = played(s, a, 'Eden', 2); r = at(s, a, 'Eden', 'same', 'it goes up once it is played')
    s.ok(newest(s, 'Eden')['sha256'] == r.get('sha'), 'what is there is what lies on the disk')
    b = Game(s, 'Laptop', PLAYER='adam'); b('sign_in'); r = at(s, b, 'Eden', 'there', 'the other computer'); q = b('cloud', 'fetch', r); s.ok(q == {'name': 'Eden'}, f'fetched {q}'); m = played(s, b, 'Eden', 1); s.ok(m == n + 1, f'goes on with {n}'); at(s, b, 'Eden', 'same', 'and back up')
    q = a('cloud', 'fetch', row(a, 'Eden')); s.ok(q == {'name': 'Eden'} and row(a, 'Eden')['state'] == 'same', f'the first one takes what is newer {q}'); n = played(s, a, 'Eden', 1); s.ok(n == m + 1, f'and goes on with {m}'); at(s, a, 'Eden', 'same', 'up again')
    s.site.spoil = True; b('cloud', 'look'); r = at(s, b, 'Eden', 'down', 'newer elsewhere'); q = b('cloud', 'fetch', r); s.ok(q.get('code') == 'damaged' and row(b, 'Eden')['sha'] == r['sha'], f'what comes damaged replaces nothing {q}'); s.site.spoil = False
    # Both go on without each other. Whichever is chosen, the other one stays
    s.site.down = True; x = played(s, b, 'Eden', 3); s.ok(row(b, 'Eden')['state'] == 'both', 'played on without the newer one'); played(s, a, 'Eden', 1); at(s, a, 'Eden', 'up', 'no line, so it waits'); s.site.down = False; a('cloud', 'look'); at(s, a, 'Eden', 'same', 'and goes up when there is one'); b('cloud', 'look')
    r = at(s, b, 'Eden', 'both', 'two computers'); q = b('cloud', 'fetch', r); s.ok(q.get('code') == 'both', 'the player is asked'); rev = newest(s, 'Eden')['rev']; o = b('cloud', 'other', 'Eden'); s.ok(o.get('time', -1) >= 0 and o.get('device') == 'Linux', f'and told what the other is {o}')
    theirs = newest(s, 'Eden')['sha256']; q = b('cloud', 'choose', 'Eden', True); s.ok(q == {'name': 'Eden'} and theirs in row(b, 'Eden')['older'], f'ours: the other one lies among the copies {q}'); r = at(s, b, 'Eden', 'same', 'ours goes up'); s.ok(newest(s, 'Eden')['rev'] == rev + 1 and newest(s, 'Eden')['sha256'] == r.get('sha'), 'as the next version')
    s.site.hold = 4; played(s, a, 'Eden', 1); a('cloud', 'look'); r = at(s, a, 'Eden', 'both', 'the other way round, chosen while ours is still on its way'); s.ok(a('cloud', 'other', 'Eden').get('device') == 'Linux', 'and told of it'); q = a('cloud', 'choose', 'Eden', False); t = row(a, 'Eden'); s.ok(q == {'name': 'Eden'} and t['state'] == 'same' and t['sha'] == newest(s, 'Eden')['sha256'] and r['sha'] in t['older'], f'theirs: ours lies among the copies {q} {t} {r["sha"]} {newest(s, "Eden")["sha256"]}'); s.site.hold = 0
    v = a('cloud', 'versions', t); s.ok([k['rev'] for k in v] == list(range(rev + 1, 0, -1)), f'{len(v)} versions'); q = a('cloud', 'earlier', t, v[-1]); s.ok('copy' in q, f'the first one comes {q}'); k = played(s, a, 'Eden', 0, q['copy']); s.ok(k <= first, f'back to the first one, with {k} of {first}'); at(s, a, 'Eden', 'same', 'which is the newest now')
    q = a('cloud', 'take_off', row(a, 'Eden')); s.ok(not q.get('error') and not s.site.kept and row(a, 'Eden')['state'] == 'here', f'taken off, and still here {q}'); played(s, a, 'Eden', 1); time.sleep(1); s.ok(not s.site.kept, 'it stays off'); b('cloud', 'look'); s.ok(row(b, 'Eden')['state'] == 'here', 'the other computer keeps its own, too')
    q = a('cloud', 'put', 'Eden'); s.ok(not q.get('error') and row(a, 'Eden')['state'] == 'same', f'on it again {q}')

def cloud_shelf(s):   # names, files, order, and away with it, on two computers
    a = Game(s, 'Adam'); a('sign_in'); s.ok(a('local', 'Eden: "East" 冒険') == '', 'a name no file can have'); a('close'); r = at(s, a, 'Eden East', 'same', 'on the account'); s.ok(r['title'] == 'Eden: "East" 冒険' == next(w[1] for w in s.site.kept.values()), f'the name is whole here and there: {r["title"]}')
    b = Game(s, 'Laptop', PLAYER='adam'); b('sign_in'); s.till(lambda: b('rows'), 10, 'the other computer'); r = b('rows')[0]; s.ok(r['title'] == 'Eden: "East" 冒険' and r['state'] == 'there', 'has it before the file'); q = b('cloud', 'fetch', r); r = row(b, q['name']); s.ok(r['title'] == 'Eden: "East" 冒険' and r['state'] == 'same', f'and with it {r}')
    q = b('cloud', 'rename', r, 'Nod 🌳'); r = at(s, b, q['name'], 'same', 'renamed there, and up'); a('cloud', 'look'); r = at(s, a, 'Eden East', 'down', 'here it is new'); s.ok(r['title'] == 'Nod 🌳', 'the list says so at once'); q = a('cloud', 'fetch', r); r = row(a, 'Eden East'); s.ok(r['title'] == 'Nod 🌳' and r['state'] == 'same' and len(a('rows')) == 1, 'the same file under the new name'); played(s, a, 'Eden East', 1); r = at(s, a, 'Eden East', 'same', 'played on'); s.ok(r['title'] == 'Nod 🌳' and newest(s, 'Nod 🌳')['rev'] == 3, 'it stays')
    q = a('cloud', 'twice', r); s.ok(q['title'] == 'Nod 🌳 2', f'once more {q}'); t = at(s, a, q['name'], 'same', 'a world of its own'); s.ok(len(s.site.kept) == 2 and t['sha'] != r['sha'], 'also there')
    f = f'{s.dir}/away.sav'; q = a('cloud', 'export', r, f); s.ok(not q.get('error') and hashlib.sha256(open(f, 'rb').read()).hexdigest() == r['sha'], 'exported to the byte'); s.ok('error' in a('cloud', 'export', r, s.dir + '/no/such/place.sav'), 'not where nothing can be')
    q = b('cloud', 'bring_in', f); s.ok(q.get('title') == 'Nod 🌳 2' or q.get('title') == 'Nod 🌳', f'imported {q}'); n = q['name']; s.ok(b('own', n) == '' and b('stands', 60000) and b('state')['buildings'] == 1, 'and played'); b('close'); at(s, b, n, 'same', 'on the account like any other')
    x = bytearray(open(f, 'rb').read()); x[len(x) // 2] ^= 1; open(f, 'wb').write(x); s.ok(b('cloud', 'bring_in', f).get('code') == 'damaged', 'a damaged file'); open(f, 'w').write('hello'); s.ok('error' in b('cloud', 'bring_in', f) and 'error' in b('cloud', 'bring_in', f + 'x'), 'no save, and no file')
    b('cloud', 'look'); k = len(b('rows')); s.site.down = True; s.ok('error' in a('cloud', 'remove', r) and row(a, 'Eden East'), 'no line: nothing is deleted'); s.site.down = False; q = a('cloud', 'remove', r); s.ok(not q.get('error') and not row(a, 'Eden East') and r['id'] not in s.site.kept, f'deleted, here and there {q}'); b('cloud', 'look'); s.ok(len(b('rows')) == k and row(b, 'Eden East')['state'] == 'here', f'what the other computer has of it stays there, and nowhere else {k} {[(q["title"], q["state"]) for q in b("rows")]}')
    t = row(a, t['name']); h = next(f'{d}/{t["name"]}.sav' for d, _, l in os.walk(a.home) if t['name'] + '.sav' in l and 'backups' not in d); a.kill(); a.p.wait(); os.remove(h); shutil.rmtree(f'{os.path.dirname(h)}/backups/{t["name"]}', True); a = Game(s, 'Adam', 'Adam2'); s.till(lambda: any(r['id'] == t['id'] and r['state'] == 'there' for r in a('rows')), 20, 'somebody has deleted the files by hand: the account still has it')
    for k, v in [(0, 'sort'), (3, 'by name')]: l = b('sort', dict(sort=k, opened={}, order=[])); s.ok(len(l) == len(b('rows')) and (k == 0 or l == sorted(l, key=str.lower)), f'{v}: {l}')

def cloud_rough(s):   # what can go wrong on the way
    a = Game(s, 'Adam'); a('sign_in'); s.ok(a('local', 'Eden') == '', 'a new world'); a('save'); r = at(s, a, 'Eden', 'same', 'goes up while it is played'); rev = newest(s, 'Eden')['rev']
    a('build', 'belt1', 12, 12); s.site.gone = True; a('save'); s.till(lambda: newest(s, 'Eden')['rev'] == rev + 1, 10, 'it arrives, but the answer is lost'); a('build', 'belt1', 13, 12); a('save'); s.till(lambda: newest(s, 'Eden')['rev'] == rev + 2, 30, 'the next one goes on from it'); at(s, a, 'Eden', 'same', 'nobody is asked anything')
    s.site.down = True; a('build', 'belt1', 14, 12); a('save'); at(s, a, 'Eden', 'up', 'no line'); a.kill(); a.p.wait(); s.site.down = False; a = Game(s, 'Adam', 'Adam2'); s.till(lambda: newest(s, 'Eden')['rev'] == rev + 3, 20, 'killed: it goes up at the next start'); r = at(s, a, 'Eden', 'same', 'and all is well'); s.ok(newest(s, 'Eden')['sha256'] == r.get('sha'), 'the very one from the disk')
    s.ok(a('own', 'Eden') == '' and a('stands', 60000), 'once more'); a('build', 'belt1', 15, 12); time.sleep(0.5); s.site.slow = 0.6; t = time.time(); a.start('quit'); a.p.wait(20); s.site.slow = 0; f = next(f'{d}/Eden.sav' for d, _, l in os.walk(a.home) if 'Eden.sav' in l and 'backups' not in d)
    s.ok(newest(s, 'Eden')['sha256'] == hashlib.sha256(open(f, 'rb').read()).hexdigest(), f'the window is closed: the last save goes up first, {time.time() - t:.1f} s'); s.ok(a.p.returncode == 0, 'and the game ends well')
    os.remove(next(f'{d}/cloud.json' for d, _, l in os.walk(a.home) if 'cloud.json' in l)); [os.remove(f'{d}/cloud.json.bak') for d, _, l in os.walk(a.home) if 'cloud.json.bak' in l]; a = Game(s, 'Adam', 'Adam3'); at(s, a, 'Eden', 'same', 'nobody knows any more what belongs together: found again'); 
    for n in ['Nod', 'Ararat']: s.ok(a('local', n) == '', n); a('close'); at(s, a, n, 'same', 'on the account')
    s.site.room = 3; s.ok(a('local', 'Uz') == '', 'no room for one more'); a('save'); time.sleep(1); s.ok(row(a, 'Uz')['state'] == 'here' and len(s.site.kept) == 3, 'it stays here, and none had to go'); a('close'); q = a('cloud', 'put', 'Uz'); s.ok(q.get('code') == 'full', f'it says so {q}'); s.site.room = 1000; a('cloud', 'look'); at(s, a, 'Uz', 'same', 'and goes up once there is')
    a('cloud', 'take_off', row(a, 'Nod')); a('sign_out'); s.ok(all(r['state'] == '' for r in a('rows')) and len(a('rows')) == 4, 'signed out: all four are still here'); a('local', 'Ophir'); a('close')
    a.p.kill(); a.p.wait(); a = Game(s, 'Adam', 'Adam4', PLAYER='eve'); a('sign_in'); at(s, a, 'Ophir', 'same', 'somebody else signs in here: what is on no account goes to theirs'); time.sleep(1); s.ok(all(row(a, n)['state'] == 'here' for n in ['Eden', 'Uz', 'Nod']) and sum(w[0] == 'eve' for w in s.site.kept.values()) == 1, 'and nothing of the one before, not even what they took off')

def crew(s):
    s.site.ttl = 12; adam, eve, seth = s.crew('Adam', 'Eve', 'Seth')
    r = eve.on('look_up', 'ABCD-EFGH'); s.ok(r == dict(error=WORDS['not_found'], code='not_found'), f'an unknown code: {r}')
    w = s.play(adam, password='olive'); n = len(s.site.answers)
    for q, code in [(dict(code=w['code']), 'password_needed'), (dict(code=w['code'], password='fig'), 'wrong_password'), (dict(code='ZZZZ-ZZZZ', password='olive'), 'not_found'), (dict(id=w['id'], password='olive'), 'not_found'), (dict(code='no code'), 'bad_input')]:
        r = eve('enter', q); s.ok(r.get('code') == code and not eve('state')['part'], f"{list(q)}: {r.get('error')}")
    s.ok(not any(re.search(rb'ticket|hostKey|crossing|127\.0|:\d{5}', a[3]) for a in s.site.answers[n:] if a[1].endswith('/join') and a[2] != 200) and not any(b'ticket' in a[3] for a in s.site.answers[n:]), 'and nothing leaked')
    i = [g.start('enter', dict(code='http://x/join/' + w['code'], password='olive')) for g in (eve, seth)]; s.ok(all(g.end(k).get('role') == 'guest' for g, k in zip((eve, seth), i)), 'both in with the password'); s.together([adam, eve, seth], 90, 'three in one garden'); all_ = [adam, eve, seth]
    s.places(all_); before = s.together(all_, 90, 'what is built is there for all'); i = adam.start('leave'); t = time.time(); after = s.together([eve, seth], 40, 'Adam leaves, one of the others goes on'); s.said.append(f'     all together again after {time.time() - t:.1f} s, nobody could play for {after[0]["gaps"][-1]} and {after[1]["gaps"][-1]} ms, epoch {after[0]["epoch"]}')
    adam.end(i); s.same(before[1:], after, 'handed over'); a = adam('state'); s.ok(a['menu'] and not a['part'] and not a['debts'], 'Adam is at the title'); s.ok(any(l[2] == 'pass' for l in s.site.log), 'it was passed on')
    host = eve if after[0]['part'] == 'host' else seth; other = seth if host is eve else eve; before = [other('state')]; 
    host.kill(signal.SIGTERM); after = s.together([other], 40, f'{host.name} is told to end, {other.name} goes on alone'); s.same(before, after, 'handed over again'); s.said.append(f'     nobody could play for {after[0]["gaps"][-1]} ms'); s.ok(host.p.wait(15) == 0, f'{host.name} ended by itself')
    r = adam('enter', dict(id=w['id'])); s.ok(r.get('role') == 'guest', 'Adam comes back without the password'); adam('stands', 60000); s.together([adam, other], 90, 'two again'); n = len(s.site.puts); adam('leave'); s.together([other], 90, 'a guest leaves, and nothing happens'); before = other('state')
    other('quit'); s.ok(other.p.wait(30) == 0, f'the last one, {other.name}, closes the window'); s.ok(len(s.site.puts) > n and s.site.log[-1][2] == 'rest', 'the save is on the site, and the garden rests')
    r = adam('enter', dict(id=w['id'])); adam('stands', 60000); q = adam('state'); s.ok(r.get('role') == 'host' and q['hash'] == before['hash'] and q['storage'].get('plate', 0) + q['me'][3].get('plate', 0) == before['storage'].get('plate', 0) + before['me'][3].get('plate', 0), f"Adam opens it as it was left: {q['buildings']} buildings, {q['storage'].get('plate')} plates"); s.ok(q['time'] >= before['time'] - 0.5, 'at the hour it was left')
    adam('stop'); s.till(lambda: s.site.log[-1][2:] == ('rest', q['epoch']), 10, 'left by a window that knows nothing of it: put away all the same'); s.ok(s.site.renewed > 2, f'keys renewed {s.site.renewed} times, each once'); adam('sign_out'); s.ok(adam('state')['account'] == 'out' and not os.path.exists(glob1(adam.home, 'account.json')), 'signed out, and no key is left')
def glob1(d, n): return next((os.path.join(r, n) for r, _, f in os.walk(d) if n in f), '/nowhere')

def crash(s):
    adam, eve, seth = s.crew('Adam', 'Eve', 'Seth'); w = s.play(adam, eve, seth); all_ = [adam, eve, seth]; s.places(all_); s.together(all_, 90, 'built'); n = len(s.site.puts); adam('save'); s.till(lambda: len(s.site.puts) > n, 15, 'saved on the site')
    f = glob1(adam.home, 'account.json'); s.ok(os.stat(f).st_mode & 0o77 == 0, 'only the player can read the key'); before = [eve('state'), seth('state')]; t = time.time(); adam.kill(); after = s.together([eve, seth], 90, 'the host is killed, the crew goes on')
    s.said.append(f'     {time.time() - t:.1f} s after the kill. Behind the cover for {after[0]["gaps"][-1]} and {after[1]["gaps"][-1]} ms'); s.same(before, after, 'after the crash', pack=False); s.said.append(f"     packs {[a['me'][3] for a in after]}")
    eve('go', 30, 30, 1.0, 0.0); s.ok(any(g('state').get('there', {}).get('Eve', [0])[0] == 30 for g in (eve, seth)), 'and they can walk')
    back = Game(s, 'Adam', 'Adam2'); s.ok(back('state')['account'] == 'in', 'Adam starts again and is still signed in'); r = back('enter', dict(id=w['id'])); s.ok(r.get('role') == 'guest', f'and joins the others: {r.get("error", "")}'); back('stands', 60000); s.together([back, eve, seth], 90, 'all three'); s.till(lambda: not back('state')['debts'], 10, 'what he had left over is settled')

def line(s):
    adam, eve = s.crew('Adam', 'Eve'); w = s.play(adam, eve); s.together([adam, eve], 90, 'by the crossing'); s.ok(s.crossing.passed > 20000, f'by the crossing, {s.crossing.passed} bytes'); s.places([adam, eve]); before = s.together([adam, eve], 90, 'built')
    s.ok(all(l['h'] and l['g'] for l in s.crossing.lines.values()), 'both ends have said who they are'); n = s.crossing.passed; adam('leave'); after = s.together([eve], 40, 'handed over through the crossing'); s.same(before[1:], after, 'by the line'); r = adam('enter', dict(id=w['id'])); s.ok(r.get('role') == 'guest', 'and back in on another line'); adam('stands', 60000); s.together([adam, eve], 90, 'two again')
    s.till(lambda: sorted(adam('state')['folk']) == ['u_adam', 'u_eve'], 5, 'the owner knows who is who'); s.ok(eve('state')['part'] == 'host', 'though she hosts'); adam.on('ban', w['id'], 'u_eve', True); s.together([adam], 40, 'he shuts her out, and holds it himself'); s.till(lambda: 'shut you out' in eve('state')['note'], 10, 'she reads why')

def blocked(s):
    if os.environ.get('CROSSING'): return
    adam, eve = s.crew('Adam', 'Eve'); s.crossing.deaf = 'HG'; w = adam.on('create', 'Shut', 'unlisted', '')['world']; adam('enter', dict(id=w['id'])); adam('stands', 60000)
    s.till(lambda: 'the crossing does not answer' in adam.log(), 20, 'the host hears that nobody can join'); r = eve('enter', dict(code=w['code'])); s.ok('server that connects players does not answer' in r.get('error', '') and r.get('code') == 'no_way', f'nothing gets through: {r}'); s.ok(not eve('state')['part'], 'and she is out again')
    s.crossing.deaf = 'H'; r = eve('enter', dict(code=w['code'])); s.ok('has no line to the server' in r.get('error', ''), f'only the host does not get through: {r}')
    s.crossing.deaf = ''; time.sleep(1.5); r = eve('enter', dict(code=w['code'])); s.ok(r.get('role') == 'guest', f'open again, and she is in: {r}'); eve('stands', 60000); s.together([adam, eve], 90, 'two in one garden')

def cut(s):   # the line of a guest dies and the host goes on, as when the crossing is started anew
    if os.environ.get('CROSSING'): return
    adam, eve = s.crew('Adam', 'Eve'); w = s.play(adam, eve); s.places([adam, eve]); before = s.together([adam, eve], 10, 'built'); n = len(before[1]['gaps']); lines = len(s.crossing.lines); s.crossing.cut(); t = time.time()
    # how long the world takes to build is the machine's affair, so that is not counted
    q = s.till(lambda: (lambda q: q if len(q['gaps']) > n and q['plays'] else None)(eve('state')), 60, 'Eve is back'); t = time.time() - t; built = q['gaps'][-1] / 1000 if q else 0; s.ok(q and t - built <= 15, f'{t - built:.1f} s after the line died, and {built:.1f} s more to build the world'); time.sleep(1); after = s.together([adam, eve], 20, 'two again')
    s.ok([g['part'] for g in after] == ['host', 'guest'] and after[1]['epoch'] == before[1]['epoch'] and sum(l[2] == 'hosts' for l in s.site.log) == 1 and len(s.crossing.lines) > lines, 'with the same host, on a new line'); s.same(before, after, 'back', pack=False)   # what a guest carried goes to the stores when their line dies, as ever

def moved(s):   # the address of a guest changes, then that of the host, and nobody notices much. The pass of the host is renewed, and he hears it when the crossing falls silent later on
    if os.environ.get('CROSSING'): return
    adam, eve = s.crew('Adam', 'Eve'); w = s.play(adam, eve); s.together([adam, eve], 20, 'both in'); h = next(iter(s.crossing.hosts.values())); x = h['x']; lines = len(s.crossing.lines); gaps = len(eve('state')['gaps'])
    for who, name in (('g', 'the guest'), ('h', 'the host')):
        s.crossing.moved(who); t = time.time(); n = s.crossing.passed; s.till(lambda: s.crossing.passed - n > 2000, 10, f'{name} has a new address, and the game goes on'); s.ok(time.time() - t < 7, f'after {time.time() - t:.1f} s'); time.sleep(2)
    a = s.together([adam, eve], 10, 'the same two'); s.ok(len(a[1]['gaps']) == gaps and len(s.crossing.lines) == lines, 'without coming in anew'); s.till(lambda: h['x'] > x, 25, 'he calls with a new pass')
    s.ok('the crossing does not answer' not in adam.log(), 'all was well so far'); s.crossing.deaf = 'H'; s.till(lambda: 'the crossing does not answer' in adam.log(), 35, 'the crossing falls silent, and he hears it')

def two(s):
    adam, eve = s.crew('Adam', 'Eve'); s.play(adam, eve); s.places([adam, eve]); s.together([adam, eve], 90, 'built'); n = len(s.site.puts); adam('save'); s.till(lambda: len(s.site.puts) > n, 15, 'saved'); adam.kill(signal.SIGSTOP); s.till(lambda: eve('state')['part'] == 'host', 60, 'the host stands still for long, Eve takes over'); s.together([eve], 90, 'she plays on')
    adam.kill(signal.SIGCONT); adam('save'); s.together([adam, eve], 40, 'he wakes up, is not the host any more and joins her'); s.ok(any(l[1] == 'adam' and l[-1] == 'refused' for l in s.site.log), 'the site took nothing from him'); s.ok(eve('state')['part'] == 'host', 'she still is')

def beats(s):   # two of the host's calls in a row are lost, and the garden is still his
    adam, = s.crew('Adam'); w = s.play(adam); q = s.site.worlds[w['id']]; s.till(lambda: s.site.beats, 15, 'the host calls'); n = len(s.site.beats); s.site.lose = 2; ran = []
    s.till(lambda: ran.append(time.time() > q['until']) or ran[-1] or len(s.site.beats) > n, 60, 'heard again'); s.ok(not s.site.lose and not any(ran), 'two calls lost, and the lease ' + ('ran out before he was heard again' if any(ran) else f'held: {s.site.beats[-1] - s.site.beats[n - 1]:.1f} of {s.site.LEASE} s without a call'))

def heir(s):
    adam, eve, seth = s.crew('Adam', 'Eve', 'Seth'); s.play(adam, eve, seth); all_ = [adam, eve, seth]; s.places(all_); before = s.together(all_, 90, 'built'); eve.kill(signal.SIGSTOP); seth.kill(signal.SIGSTOP); i = adam.start('leave'); time.sleep(3); seth.kill(signal.SIGCONT)
    after = s.together([seth], 90, 'Adam leaves while nobody can take it. Seth wakes and does'); s.same(before[2:], after, 'handed to the second'); s.ok(adam.end(i), 'Adam is out'); s.said.append('     ' + str([l for l in adam.log().splitlines() if 'left after' in l])); eve.kill(signal.SIGCONT); after = s.together([eve, seth], 90, 'Eve wakes later and finds them'); s.same(before[1:], after, 'both')

def ships(s):   # two gardens of two players who are never asked whether the other is there. All goods are counted: none may be lost or doubled
    adam, eve = s.crew('Adam', 'Eve'); G = dict(plate=1000, glass=1000, wire=1000)
    for g, n in ((adam, 'Eden'), (eve, 'Nod')): s.ok(g('local', n) == '', n); s.ok(g('harbour', G), f'{n} has a harbour')
    see = lambda g: g('ships'); a = s.till(lambda: see(adam).get('code'), 30, 'Adam has a code'); s.till(lambda: see(eve).get('code'), 30, 'Eve too'); eve('send', 'ship_friend', ['nonsense']); time.sleep(1); s.ok(not see(eve)['friends'], 'a wrong code'); eve('send', 'ship_friend', [a.replace('-', ' ').lower()])
    f = s.till(lambda: see(adam)['friends'] and see(eve)['friends'], 20, 'friends on both sides'); to = see(adam)['friends'][0]['id']; frm = see(eve)['friends'][0]['id']; mine = lambda g, side: next((v for v in see(g)['voyages'] if v['side'] == side and v['id'] not in see(g)['landed']), None)
    def total(k): return sum(sum(q[w].get(k, 0) for w in ('storage', 'yard', 'lying')) for q in (see(adam), see(eve)))   # one look at each: goods are carried from one place to the other all the time
    adam('send', 'ship_send', [to, dict(plate=300), dict(glass=200)]); s.till(lambda: see(adam)['storage']['plate'] == 700, 5, 'loaded'); v = s.till(lambda: (lambda v: v if v and v['wait'] == 0 else None)(mine(eve, 'to')), 40, 'it lies at Eve\'s quay'); s.ok(v['take'] == dict(plate=300), f'{v}')
    eve('send', 'ship_answer', [v['id'], v['rev'], 'offer', dict(plate=300), dict(glass=100)]); s.till(lambda: see(eve)['storage']['glass'] == 900, 5, 'she offers half and sets it aside'); v = s.till(lambda: (lambda v: v if v and v['turn'] == 'from' else None)(mine(adam, 'from')), 40, 'Adam reads it')
    s.site.gone = True; adam('send', 'ship_answer', [v['id'], v['rev'], 'agree', {}, {}]); s.till(lambda: see(eve)['lying'].get('plate', 0) + see(eve)['yard'].get('plate', 0) == 300, 40, 'agreed though the answer was lost: the plates are hers'); s.till(lambda: see(adam)['lying'].get('glass', 0) + see(adam)['yard'].get('glass', 0) == 100, 40, 'and the glass is his')
    s.till(lambda: not s.site.ships, 40, 'both have unloaded, the voyage is forgotten'); s.ok(total('plate') == 2000 and total('glass') == 2000, f"nothing lost, nothing twice: {total('plate')} {total('glass')}")
    # Eve is away, and Adam dies in the middle of it
    eve('save'); time.sleep(0.5); eve('close'); adam('send', 'ship_send', [to, dict(wire=400), {}]); s.till(lambda: s.site.ships, 20, 'a gift sails to a garden where nobody is'); adam.kill(); adam.p.wait(); adam = Game(s, 'Adam', 'Adam2'); s.ok(adam('own', 'Eden') == '' and adam('stands', 60000), 'killed, and opened again')
    s.till(lambda: see(adam).get('code'), 30, 'the harbour is the same'); s.ok(see(adam)['storage']['wire'] == 600 and see(adam)['code'] == a, f"what sailed is not in the stores: {see(adam)['storage']['wire']}"); s.ok(eve('own', 'Nod') == '' and eve('stands', 60000), 'Eve looks in'); v = s.till(lambda: mine(eve, 'to'), 40, 'and finds a ship')
    eve('send', 'ship_answer', [v['id'], v['rev'], 'end', {}, {}]); s.till(lambda: see(adam)['storage']['wire'] == 1000, 40, 'sent back: all of it is in his stores again'); s.till(lambda: not s.site.ships, 40, 'and forgotten')
    # the save that knew of the last ship is undone: a copy of the world is opened
    adam('send', 'ship_send', [to, dict(wire=100), {}]); v = s.till(lambda: mine(eve, 'to'), 40, 'another gift'); s.till(lambda: mine(eve, 'to')['wait'] == 0, 20, 'there'); v = mine(eve, 'to'); eve('send', 'ship_answer', [v['id'], v['rev'], 'agree', {}, {}]); s.till(lambda: not s.site.ships, 60, 'taken'); s.ok(total('wire') == 2000 and total('plate') == 2000 and total('glass') == 2000, 'all is still there once')
    adam('send', 'ship_part', [to]); s.till(lambda: not see(adam)['friends'] and not see(eve)['friends'], 40, 'they part'); s.site.down = True; s.till(lambda: see(adam)['trouble'] != '', 40, 'no line, and the window says so'); s.site.down = False; s.till(lambda: see(adam)['trouble'] == '', 40, 'until there is one again')

def away(s):
    adam, eve = s.crew('Adam', 'Eve'); s.ok(adam('local', 'Old garden') == '', 'a garden of his own'); adam('build', 'belt1', 12, 12); time.sleep(0.5); old = adam('state'); adam('stop')
    w = adam.on('create', 'Shared', 'public', '', 'Old garden'); s.ok('world' in w, f'put online: {w.get("error", "")}'); w = w['world']; s.ok(any(x['id'] == w['id'] and 'code' not in x for x in eve.on('list')['worlds']), 'on the list, without its code'); r = adam('enter', dict(id=w['id'])); adam('stands', 60000); q = adam('state'); s.ok(q['hash'] == old['hash'] and q['seed'] == old['seed'], 'it is the same garden')
    s.ok(adam('saves') == ['Old garden'], 'and not a second time among his own'); r = eve('enter', dict(id=w['id'])); s.ok(r.get('role') == 'guest', 'Eve comes in from the list'); eve('stands', 60000); adam('build', 'belt1', 14, 12); time.sleep(0.6); f = [f'{s.dir}/{n}.sav' for n in ('adam', 'eve', 'shut')]; a = adam.on('download', w['id'], f[0]); s.ok(a == {}, f'the host downloads it: {a}'); s.till(lambda: open(f[0], 'rb').read() in [b for _, b in s.site.worlds[w['id']]['saves']], 10, 'as it is this moment'); a = eve.on('download', w['id'], f[1]); s.ok(a == {} and open(f[1], 'rb').read() == open(f[0], 'rb').read(), f'and a guest the same: {a}'); a = eve('cloud', 'bring_in', f[1]); s.ok(a.get('title') == 'Shared', f'which goes on among her own: {a}'); a = eve.on('download', w['id'], '/nowhere/at/all.sav'); s.ok('error' in a, f'no such folder: {a}'); adam.on('ban', w['id'], 'u_eve', True); s.till(lambda: eve('state')['menu'], 10, 'shut out'); s.ok('shut you out' in eve('state')['note'], eve('state')['note']); s.ok(eve('enter', dict(code=w['code'])).get('code') == 'banned', 'and stays out'); s.ok(eve.on('download', w['id'], f[2]).get('code') == 'banned' and not os.path.exists(f[2]), 'and gets no save any more')
    adam('build', 'belt1', 13, 12); time.sleep(0.6); q = adam('state'); s.site.down = True; n = len(s.site.puts); adam('leave', t=60); s.ok(adam('state')['debts'], 'the site is away as he leaves: the garden is kept here'); s.ok(len(s.site.puts) == n, 'nothing came through'); adam.kill(); s.site.down = False
    back = Game(s, 'Adam', 'Adam2'); s.till(lambda: len(s.site.puts) > n, 20, 'the next start brings it there'); s.till(lambda: not back('state')['debts'], 5, 'and that is all'); r = back.on('keep_copy', w['id']); s.ok(r.get('name') == 'Shared' and 'Shared' in back('saves'), f'a copy among his own: {r}'); r = back('enter', dict(id=w['id'])); back('stands', 60000); a = back('state'); s.ok(a['hash'] == q['hash'] and a['buildings'] == old['buildings'] + 2, 'with what was built last')

if __name__ == '__main__':
    port, names = int(sys.argv[1]), sys.argv[2:] or ['crew', 'crash', 'beats', 'heir', 'cloud', 'cloud_rough', 'cloud_shelf', 'line', 'cut', 'moved', 'blocked', 'two', 'away', 'ships']; top = tempfile.mkdtemp(); bad = 0; todo = list(enumerate(names)); lock = threading.Lock(); t0 = time.time()
    def work():
        global bad
        while True:
            with lock:
                if not todo: return
                i, n = todo.pop(0)
            try: s = Scene(n, port + 30 * i, top)
            except OSError as e:   # such as somebody else on its port
                with lock: bad += 1; print(f'{n}: FAILED, it could not start: {e}', flush=True)
                continue
            try: globals()[n](s)
            except Exception as e: import traceback; s.ok(False, f'broke off: {e!r}'); traceback.print_exc()
            s.end(); l = [x for x in s.said if not x.startswith('ok') or os.environ.get('LOUD')] 
            with lock: bad += len(s.bad); print(f"{n}: {'OK' if not s.bad else 'FAILED'}, {sum(x.startswith('ok') for x in s.said)} checks in {time.time() - s.t0:.0f} s", *l, sep='\n  ', flush=True)
    t = [threading.Thread(target=work) for _ in range(int(os.environ.get('JOBS', 2)))]; [x.start() for x in t]; [x.join() for x in t]
    print('ONLINE OK' if not bad else f'ONLINE FAILED, logs: {top}', f'in {time.time() - t0:.0f} s'); shutil.rmtree(top) if not bad else None; sys.exit(bool(bad))
