"""A bad connection for testing multiplayer. Clients join LISTEN, traffic goes to the server on TARGET and back.
Usage: lag_proxy.py LISTEN TARGET [one way delay ms] [jitter ms] [loss %] [kbit/s] [queue ms]. Order is not kept, like on the real internet.
kbit/s: every client has a line of its own that is this wide, each way. What does not fit waits in its router, at most `queue ms` long, and is lost beyond that. 0 is as wide as you like."""
import asyncio, os, random, sys, socket
listen, target = int(sys.argv[1]), int(sys.argv[2]); delay, jitter, loss, wide, queue = [float(x) for x in (sys.argv[3:8] + ['75', '30', '2', os.environ.get('KBIT', '0'), os.environ.get('QUEUE', '300')][len(sys.argv) - 3:])]
random.seed(1); peers = {}; count = [0, 0, 0]; free = {}
def later(send, data, way):
    wait = 0.0
    if wide:   # 28: what IP and UDP put in front
        now = asyncio.get_running_loop().time(); start = max(now, free.get(way, 0.0))
        if (start - now) * 1000 > queue: count[2] += 1; return
        free[way] = start + (len(data) + 28) * 8 / (wide * 1000); wait = free[way] - now
    if random.random() * 100 < loss: return
    asyncio.get_running_loop().call_later(wait + max(0.0, delay + abs(random.gauss(0, jitter))) / 1000, send, data)
class Back(asyncio.DatagramProtocol):   # server -> one client
    def __init__(s, addr): s.addr = addr
    def connection_made(s, t): s.t = t
    def datagram_received(s, d, _): count[1] += len(d); later(lambda x: front.sendto(x, s.addr), d, (s.addr, 'down'))
class Front(asyncio.DatagramProtocol):  # clients -> server
    def datagram_received(s, d, addr): asyncio.ensure_future(s.go(d, addr))
    async def go(s, d, addr):
        count[0] += len(d)
        if addr not in peers: peers[addr] = asyncio.ensure_future(asyncio.get_running_loop().create_datagram_endpoint(lambda: Back(addr), remote_addr=('127.0.0.1', target)))
        t, _ = await asyncio.shield(peers[addr]); later(t.sendto, d, (addr, 'up'))
async def main():
    global front; front, _ = await asyncio.get_running_loop().create_datagram_endpoint(Front, local_addr=('127.0.0.1', listen)); print('PROXY ready', flush=True)
    while True: await asyncio.sleep(5); print('KB/s up %.1f down %.1f' % (count[0] / 5120, count[1] / 5120) + (', %d did not fit' % count[2] if wide else ''), flush=True); count[:] = [0, 0, 0]
asyncio.run(main())
