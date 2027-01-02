#!/usr/bin/env bash
# A server with a password: no word and a wrong one are turned away, the right one gets in, and the word itself never crosses the network.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; P=${PORT:-24630}; D=$(mktemp -d); export XDG_DATA_HOME="$D/data"; R=0; W=OldWaterUnderStone
say() { if [ "$1" = 0 ]; then echo "  ok   $2"; else echo "  FAIL $2"; R=1; fi; }
$G --headless --path . --max-fps 60 -- --server x --nosave --port $P --password $W > "$D/s.log" 2>&1 & SRV=$!
for _ in $(seq 80); do grep -q "SERVER listening" "$D/s.log" && break; sleep 0.25; done
python3 - $((P + 1)) $P "$D/wire" <<'PY' & PRX=$!
import socket,sys,select   # hands packets on and writes them down
a=int(sys.argv[1]); b=('127.0.0.1',int(sys.argv[2])); f=open(sys.argv[3],'wb'); front=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); front.bind(('127.0.0.1',a)); back={}
while True:
    for s in select.select([front]+list(back.values()),[],[])[0]:
        d,w=s.recvfrom(65535); f.write(d); f.flush()
        if s is front:
            if w not in back: back[w]=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); back[w].bind(('127.0.0.1',0))
            back[w].sendto(d,b)
        else: front.sendto(d,[k for k,v in back.items() if v is s][0])
PY
guest() { exec timeout -s KILL "$1" $G --headless --path . --max-fps 30 -- --nosave --join 127.0.0.1:$((P + 1)) --name Guest "${@:2}" > "$D/g$RANDOM.log" 2>&1; }
until_() { for _ in $(seq 240); do grep -q "$1" "$D/s.log" && return; sleep 0.25; done; return 1; }   # a busy machine takes long to start a game
(guest 90) & A=$!; (guest 90 --password nope) & B=$!; until_ "has a password"; say $? "no password: turned away"; until_ "Wrong password"; say $? "wrong password: turned away"
sleep 2; ! grep -q "goes on" "$D/s.log"; say $? "neither got in"; kill $A $B; (guest 90 --password $W) & C=$!; until_ "goes on"; say $? "the right one gets in"
[ -s "$D/wire" ] && ! grep -qa "$W" "$D/wire"; say $? "the word was never sent"; ! grep -qE "SCRIPT ERROR|handle_crash" "$D"/*.log; say $? "no errors"
kill $C $SRV $PRX; wait 2>/dev/null; [ $R = 0 ] && { echo "PASSWORD OK"; rm -rf "$D"; } || echo "PASSWORD FAILED, logs: $D"; exit $R
