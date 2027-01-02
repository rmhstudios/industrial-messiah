#!/usr/bin/env bash
# The giants through the real client. First one person: buy, enter, fly out, dig until it is full, unload, escape a worm.
# Then a host and one client, who must see it in the same place while it drives, flies and stands.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; P=${PORT:-24790}; D=$(mktemp -d); R=0
begun() { for _ in $(seq 900); do grep -q "^BOT" "$1" && return; sleep 0.1; done; }   # a host hears nobody while it builds its world, and a guest calls for 15 s only
for B in ${GIANTS:-leviathan behemoth pilot smooth rays}; do echo "$B"; O=$(timeout -k 5 ${LIMIT:-500} $G --headless --fixed-fps 30 --path . -- --nosave --host x --port $P --bot $B 2>&1) || R=1
echo "$O" | grep -E '^BOT|^  +[0-9]|SCRIPT ERROR|^ERROR|at: .*res://|handle_crash' | grep -vE 'leaked at exit|still in use'; echo "$O" | grep -qE 'SCRIPT ERROR|handle_crash' && R=1; done
timeout -k 5 170 $G --headless --path . --max-fps 60 -- --nosave --host x --port $((P + 1)) --bot crawl --out "$D/host.json" > "$D/host.log" 2>&1 & A=$!
begun "$D/host.log"
timeout -k 5 160 $G --headless --path . --max-fps 60 -- --join 127.0.0.1:$((P + 1)) --name Bot2 --bot crawl --out "$D/client.json" > "$D/client.log" 2>&1 & B=$!; wait $A $B
grep -hE 'FAIL|SCRIPT ERROR|handle_crash' "$D"/*.log && R=1
python3 - "$D" <<'PY' || R=1
import json,sys,bisect,math
h,c=[json.load(open(f'{sys.argv[1]}/{n}.json')) for n in ('host','client')]; T=[q[0] for q in h]; c=[q for q in c if q[0]>c[0][0]+3];   # the first moments of the delivery flight are still being buffered
far={'stands':0,'drives':0,'flies':0}; n=dict.fromkeys(far,0)
for q in c:
    i=bisect.bisect(T,q[0]); near=[x for x in h[max(0,i-60):i+6] if q[0]-x[0]<0.45]
    if i<60 or i>=len(h)-6 or not near: continue
    a,b=h[i-60],h[i]; v=math.hypot(b[1]-a[1],b[2]-a[2])/max(b[0]-a[0],.01); k='flies' if b[5]>1 or a[5]>1 else ('drives' if v>.3 else 'stands')
    # others are played back a moment late: compare with the path of the last 0.45 s
    d=min(math.hypot(q[1]-x[1],q[2]-x[2]) for x in near); far[k]=max(far[k],d); n[k]+=1
bad=[k for k in far if n[k]<60 or far[k]>{'stands':.5,'drives':1,'flies':6}[k]]
print('  host and client:',', '.join(f'{k} {far[k]:.2f} m apart at most ({n[k]} frames)' for k in far)); print('LEVIATHAN SAME PLACE' if not bad else f'LEVIATHAN FAILED {bad}'); sys.exit(bool(bad))
PY
# A crew of two: the host flies the airlifter, the other one sits in the giant it carries
timeout -k 5 300 $G --headless --path . --max-fps 60 -- --nosave --host x --port $((P + 2)) --bot wing > "$D/wing_host.log" 2>&1 & A=$!; begun "$D/wing_host.log"
timeout -k 5 295 $G --headless --path . --max-fps 60 -- --join 127.0.0.1:$((P + 2)) --name Bot2 --bot wing > "$D/wing_client.log" 2>&1 & B=$!; wait $A $B
for f in host client; do grep -E '^BOT|FAIL|SCRIPT ERROR|handle_crash' "$D/wing_$f.log"; grep -q "BOT wing OK" "$D/wing_$f.log" || R=1; grep -qE 'SCRIPT ERROR|handle_crash' "$D/wing_$f.log" && R=1; done
echo "logs: $D"; exit $R
