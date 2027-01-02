#!/usr/bin/env bash
# FULL=1: into a world late in the game, KBIT=256: everybody on a line that narrow.
# Dedicated server plus N headless clients (default 8) behind lag_proxy.py (150 ms ping, uneven, 2 % lost. LAG=0 JITTER=0 LOSS=0 for none). Everyone builds, walks, fights and chats, then all worlds must match. Two fall on the way: one is borne by a friend and lies until the worlds were compared, the other wakes. At the end they carry each other, and one leaves with a friend on the shoulder. The 320 s are only for one that hangs: a machine with other work lets the last step end after 170 s and more.
cd "$(dirname "$0")/.." || exit 1; N=${1:-8}; P=${PORT:-24590}; G=${GODOT:-godot}; D=$(mktemp -d); PIDS=()
# shellcheck disable=SC2046  # the words are meant to be split
$G --headless --path . --max-fps 60 -- --nosave --server x --port $P --crew 1 $([ -n "${FULL:-}" ] && echo "--full x" || echo "--rich x --giants x") > "$D/server.log" 2>&1 & SRV=$!
for i in $(seq 60); do grep -q "SERVER listening" "$D/server.log" && break; sleep 0.25; done
python3 tools/lag_proxy.py $((P + 1)) $P "${LAG:-75}" "${JITTER:-30}" "${LOSS:-2}" > "$D/proxy.txt" & PRX=$!; sleep 0.5
for i in $(seq "$N"); do timeout -k 5 320 $G --headless --path . --max-fps 30 -- --join 127.0.0.1:$((P + 1)) --name "Bot$i" --set-pranked true --bot net --out "$D/$i.json" > "$D/$i.log" 2>&1 & PIDS+=($!); sleep 0.2; done
for p in "${PIDS[@]}"; do wait "$p"; done; kill $SRV $PRX; wait $SRV $PRX 2>/dev/null
python3 - "$D" "$N" <<'PY'
import json,sys,glob,re
d,n=sys.argv[1],int(sys.argv[2]); r=[json.load(open(f)) for f in sorted(glob.glob(d+'/*.json'))]; bad=[]
if len(r)!=n: bad.append(f'{len(r)} of {n} clients reported')
if any(x['players']<n or x['names']<n for x in r): bad.append('someone did not see everyone')
if len({(x['buildings'],x['hash']) for x in r})!=1: bad.append(f"worlds differ: {[(x['buildings'],x['hash']) for x in r]}")
if len({x['rots'] for x in r})>1: bad.append('belts turned differently')
if len({x['looks'] for x in r})>1: bad.append('people look different to each other')
if any(x['late'] for x in r): bad.append(f"looks that never arrived: {[x['late'] for x in r]}")
if any(x['guesses'] for x in r): bad.append(f"guesses never settled: {[x['guesses'] for x in r]}")
if any(x.get('attached') for x in r): bad.append(f"somebody hangs on who is gone: {[x.get('attached') for x in r]}")
if any(x['lying']!=int(n>4) for x in r): bad.append(f"fallen, one is: {[x['lying'] for x in r]}")
if n>4 and not any(x.get('bore') for x in r): bad.append('nobody was borne')
if any(x.get('moved',9)<1 for x in r): bad.append(f"somebody cannot walk: {[x.get('moved') for x in r]}")
if n>1 and (any(x['lifts'] and not x['lifted'] for x in r) or n%2==0 and not any(x.get('left') for x in r)): bad.append(f"nobody lifted: {[x.get('lifted') for x in r]}")
if any(x['herd'][0]<20 or x['herd'][1]>1200 for x in r): bad.append(f"packets about beasts, and the largest: {[x['herd'] for x in r]}")
errs=[l for f in glob.glob(d+'/*.log') for l in open(f) if re.search('SCRIPT ERROR|handle_crash|^ERROR',l) and 'leaked' not in l and 'still in use' not in l]
if r and r[0]["buildings"]<n*4: bad.append("only %d buildings"%r[0]["buildings"])
if errs: bad.append('errors: '+' '.join(sorted(set(errs))[:4]))
took=sorted(t for x in r for t in x.get('took',[])) or [0]; print('  a request is done and known after %d ms, 95 of 100 after %d'%(took[len(took)//2],took[int(len(took)*.95)]))
print('NETWORK OK: %d clients, %d players seen, %d buildings, identical worlds'%(len(r),r[0]['players'] if r else 0,r[0]['buildings'] if r else 0) if not bad else 'NETWORK FAILED\n  '+'\n  '.join(bad)); sys.exit(bool(bad))
PY
R=$?; MOST=; [ "$N" != 8 ] || [ -n "${FULL:-}" ] || MOST=150   # young and with all eight. In a full world more is right
awk '/KB.s/ {n++; l[n]=$5} END {m=0; for (i in l) if (l[i]>m) m=l[i]; if (n) printf "  at most %.0f KB/s to all of them over 5 s\n", m; exit !(most && m > most)}' most="$MOST" "$D/proxy.txt" && { echo "NETWORK FAILED: more than $MOST KB/s, see \"What a guest needs\" in docs/networking/line.md"; R=1; }; [ $R = 0 ] && rm -rf "$D" || echo "logs: $D"; exit $R
