#!/usr/bin/env python3
"""Plays the Discord app for two games: a host and a friend at the title screen. The host must show a detailed status and an
invitation. The friend accepts it and must end up in the host's expedition. Then someone asks to join and is let in.
usage: discord.py HOST_DIR FRIEND_DIR"""
import json, os, socket, struct, sys, threading, time

class App:
    def __init__(self, folder):
        os.makedirs(folder, exist_ok=True); self.said = []; self.conn = None; self.hello = None; self.closed = False
        self.sock = socket.socket(socket.AF_UNIX); self.sock.bind(folder + '/discord-ipc-0'); self.sock.listen(1)
        threading.Thread(target=self.run, daemon=True).start()
    def put(self, op, d): b = json.dumps(d).encode(); self.conn.sendall(struct.pack('<II', op, len(b)) + b)
    def take(self, n):
        b = b''
        while len(b) < n:
            p = self.conn.recv(n - len(b))
            if not p: raise EOFError
            b += p
        return b
    def run(self):
        self.conn, _ = self.sock.accept()
        try:
            while True:
                op, n = struct.unpack('<II', self.take(8)); d = json.loads(self.take(n))
                if op == 0: self.hello = d; self.put(1, {'cmd': 'DISPATCH', 'evt': 'READY', 'data': {'v': 1, 'user': {'id': '1', 'username': 'tester'}}}); self.put(3, {'beat': 1})
                else: self.said.append((op, d, time.time()))
                if op == 1: self.put(1, {'cmd': d['cmd'], 'data': {}, 'evt': None, 'nonce': d['nonce']})
        except (EOFError, OSError): self.closed = True
    def last(self): return next((d['args']['activity'] for op, d, _ in reversed(self.said) if op == 1 and d['cmd'] == 'SET_ACTIVITY'), {})
    def event(self, evt, data): self.put(1, {'cmd': 'DISPATCH', 'evt': evt, 'data': data})

bad = []
def step(name, test, wait=25):
    end = time.time() + wait
    while time.time() < end and not test(): time.sleep(0.1)
    good = bool(test()); print('  ok  ' if good else '  FAIL', name, flush=True)
    if not good: bad.append(name)
    return good
host, friend = App(sys.argv[1]), App(sys.argv[2]); print('READY', flush=True)
step('both games find Discord', lambda: host.hello and friend.hello, 40)
step('they say who they are', lambda: host.hello == {'v': 1, 'client_id': '123456789012345678'})
step('they answer a ping', lambda: any(op == 4 for op, _, _ in host.said))
step('they listen for invitations', lambda: {'ACTIVITY_JOIN', 'ACTIVITY_JOIN_REQUEST'} <= {d.get('evt') for op, d, _ in host.said if op == 1})
step('title screen status', lambda: friend.last().get('details') == 'At the title screen' and friend.last().get('buttons'))
step('host status has rank, party and a way in', lambda: 'spice taken' in host.last().get('state', '') and host.last().get('party', {}).get('size') == [1, 8] and host.last().get('secrets'))
a = host.last(); print('      ', json.dumps(a, ensure_ascii=False))
step('no button beside an invitation, texts within limits', lambda: 'buttons' not in a and all(2 <= len(str(a[k])) <= 128 for k in ['details', 'state']) and len(a['secrets']['join']) <= 128)
if a.get('secrets'):
    friend.event('ACTIVITY_JOIN', {'secret': 'rubbish;999.1.1.1:5;evil.example:80'}); time.sleep(0.5)
    step('a bad invitation is ignored', lambda: friend.last().get('details') == 'At the title screen', 1)
    friend.event('ACTIVITY_JOIN', {'secret': a['secrets']['join']})
    step('the friend arrives: 2 of 8 on both sides', lambda: host.last().get('party', {}).get('size') == [2, 8] and friend.last().get('party', {}).get('size') == [2, 8])
    step('same party, and the friend can invite too', lambda: friend.last().get('party', {}).get('id') == a['party']['id'] and friend.last().get('secrets') == a['secrets'])
    host.event('ACTIVITY_JOIN_REQUEST', {'user': {'id': '42', 'username': 'alia', 'global_name': 'Alia'}})
    step('letting someone in sends them an invitation', lambda: any(op == 1 and d['cmd'] == 'SEND_ACTIVITY_JOIN_INVITE' and d['args'] == {'user_id': '42'} for op, d, _ in host.said))
t = [x for op, d, x in host.said if op == 1 and d['cmd'] == 'SET_ACTIVITY']
step('never more than five updates in 20 s', lambda: all(sum(1 for y in t if x <= y < x + 20) <= 5 for x in t))
print('DISCORD OK' if not bad else 'DISCORD FAILED: ' + ', '.join(bad)); sys.exit(bool(bad))
