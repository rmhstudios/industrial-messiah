#!/usr/bin/env python3
"""Plays the Discord app for three games: a host, a friend in the same expedition and one at the title screen.
usage: discord.py HOST_DIR FRIEND_DIR IDLE_DIR"""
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

bad = []
def step(name, test, wait=25):
    end = time.time() + wait
    while time.time() < end and not test(): time.sleep(0.1)
    good = bool(test()); print('  ok  ' if good else '  FAIL', name, flush=True)
    if not good: bad.append(name)
    return good
host, friend, idle = (App(d) for d in sys.argv[1:4]); print('READY', flush=True); size = lambda a: a.last().get('party', {}).get('size')
step('all three games find Discord', lambda: host.hello and friend.hello and idle.hello, 150)   # the friend only starts once the host listens, and on a busy machine each start takes a while
step('they say who they are', lambda: host.hello == {'v': 1, 'client_id': '123456789012345678'})
step('they answer a ping', lambda: any(op == 4 for op, _, _ in host.said))
step('title screen status', lambda: idle.last().get('details') == 'At the title screen' and idle.last().get('buttons') and 'party' not in idle.last())
step('crew of 2 of 8 on both sides, one party', lambda: size(host) == size(friend) == [2, 8] and host.last()['party']['id'] == friend.last()['party']['id'], 120)
step('the friend leaves: 1 of 8', lambda: friend.closed and size(host) == [1, 8], 40)
step('the host has shown every situation', lambda: host.closed, 170)
t = [(x, d['args']['activity']) for a in (host, friend, idle) for op, d, x in a.said if op == 1 and d['cmd'] == 'SET_ACTIVITY']
step('texts within limits, no way in offered', lambda: t and all(2 <= len(x) <= 128 for _, a in t for x in [a['details'], a.get('state', 'ok'), *a['assets'].values()]) and not any('secrets' in a for _, a in t), 1)
x = [x for op, d, x in host.said if op == 1 and d['cmd'] == 'SET_ACTIVITY']
step('never more than five updates in 20 s, and %d in all' % len(x), lambda: len(x) > 5 and all(sum(1 for y in x if a <= y < a + 20) <= 5 for a in x), 1)
print('PIPE OK' if not bad else 'PIPE FAILED: ' + ', '.join(bad)); sys.exit(bool(bad))
