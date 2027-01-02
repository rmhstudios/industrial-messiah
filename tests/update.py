"""Stands in for GitHub in tests/update.sh. update.py DIR: serves DIR/IndustrialMessiah-* as version 99.0.0 and writes its address to DIR/address and every
request to DIR/asked. DIR/how may say `wrong` (another SHA-256 than the file has) or `cut` (the line breaks once in the middle, the next one is told to go on),
`whole` (no list of pieces, and no linux.tar), `lie` (a list whose pieces are in the wrong order) or `deaf` (all of the file, whatever was asked for).
As there, a file lies behind an address that is good for one request only."""
import hashlib, http.server, json, os, socket, socketserver, sys, urllib.parse
D = sys.argv[1]; signed = set(); cut = set(); sums = {}
def how(): return open(D+'/how').read().split() if os.path.exists(D+'/how') else []
def sha(p):
    k = (p, os.path.getmtime(p), os.path.getsize(p))
    if k not in sums:
        h = hashlib.sha256(); f = open(p, 'rb')
        while b := f.read(1 << 20): h.update(b)
        sums[k] = h.hexdigest()
    return sums[k]
class Hub(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def say(self, code, body=b'', **head):
        self.send_response(code); [self.send_header(k.replace('_', '-'), v) for k, v in head.items()]; self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        r = self.headers.get('Range', ''); me = 'http://'+self.headers['Host']; p = urllib.parse.urlparse(self.path).path; n = os.path.basename(p); f = os.path.join(D, n)
        with open(D+'/asked', 'a') as o: o.write('%s %s %s\n' % (p, r or '-', self.headers.get('User-Agent')))
        if p == '/latest':
            return self.say(200, json.dumps({'tag_name': 'v99.0.0', 'draft': False, 'prerelease': False, 'assets': [{'name': x, 'size': os.path.getsize(D+'/'+x), 'browser_download_url': me+'/file/'+x,
                'digest': 'sha256:'+('0'*64 if 'wrong' in how() else sha(D+'/'+x))} for x in sorted(os.listdir(D)) if x.startswith('IndustrialMessiah-') and not ('whole' in how() and x.endswith(('.parts', '.tar')))]}).encode())
        if p.startswith('/file/') and os.path.exists(f): s = '%d' % (len(signed)+len(cut)+hash(os.urandom(8))); signed.add(s); return self.say(302, Location=me+'/signed/%s?key=%s' % (n, s))
        k = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query).get('key', [''])[0]
        if not p.startswith('/signed/') or k not in signed: return self.say(403)
        signed.discard(k); size = os.path.getsize(f); r = '' if 'deaf' in how() else r; a, _, z = r[6:].partition('-'); a = int(a or 0); end = int(z)+1 if z else size
        if 'lie' in how() and n.endswith('.parts'): l = open(f).read().split('\n'); b = '\n'.join(l[-2::-1]).encode(); return self.say(200, b)
        self.send_response(206 if r else 200); self.send_header('Content-Length', str(end-a)); self.send_header('Content-Type', 'application/octet-stream')
        if r: self.send_header('Content-Range', 'bytes %d-%d/%d' % (a, end-1, size))
        self.end_headers()
        if 'cut' in how() and n not in cut: cut.add(n); end = (a+end)//2
        with open(f, 'rb') as i:
            i.seek(a)
            while a < end: b = i.read(min(1 << 18, end-a)); self.wfile.write(b); a += len(b)
        if a < (int(z)+1 if z else size): self.connection.shutdown(socket.SHUT_RDWR); self.close_connection = True
class Server(http.server.ThreadingHTTPServer):
    def handle_error(self, *a): pass   # who has heard enough hangs up
    def server_bind(self): socketserver.TCPServer.server_bind(self); self.server_name, self.server_port = self.server_address   # without asking the network for the name of this machine, which can take long on Windows
s = Server(('127.0.0.1', 0), Hub); open(D+'/address.new', 'w').write('http://127.0.0.1:%d/latest' % s.server_port); os.replace(D+'/address.new', D+'/address'); s.serve_forever()
