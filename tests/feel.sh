#!/usr/bin/env bash
# What a player on a bad line feels: server, lag_proxy.py and two clients. Prints response times and how evenly others move.
# SEED=garden: always the same, because in some the bot finds its way to the harvester blocked.
# LAG=one way ms, JITTER=ms, LOSS=%. Default is a poor home connection: 150 ms ping, uneven, 2 % lost.
cd "$(dirname "$0")/.." || exit 1; P=${PORT:-24690}; G=${GODOT:-godot}; D=$(mktemp -d); LAG=${LAG:-75}
$G --headless --path . --max-fps 60 -- --nosave --server x --port $P --crew 1 --seed "${SEED:-5}" --rich x > "$D/server.log" 2>&1 & SRV=$!
python3 tools/lag_proxy.py $((P + 1)) $P $LAG "${JITTER:-30}" "${LOSS:-2}" > "$D/proxy.log" & PRX=$!
for i in $(seq 60); do grep -q "SERVER listening" "$D/server.log" && break; sleep 0.25; done; PIDS=()
for i in 1 2; do timeout -k 5 100 $G --headless --path . --max-fps 60 -- --join 127.0.0.1:$((P + 1)) --name "Bot$i" --bot feel --out "$D/$i.json" > "$D/$i.log" 2>&1 & PIDS+=($!); sleep 0.5; done
wait "${PIDS[@]}"; kill $SRV $PRX; wait $SRV $PRX 2>/dev/null
python3 - "$D" <<'PY'
import json,sys,glob,re,os
d=sys.argv[1]; bad=[]; r=json.load(open(d+'/2.json')) if os.path.exists(d+'/2.json') else {}
errs=[l for f in glob.glob(d+'/*.log') for l in open(f) if re.search('SCRIPT ERROR|handle_crash',l)]
if errs: bad.append('errors: '+' '.join(sorted(set(errs))[:4]))
if not r: bad.append('no report')
else:
    for k,n,v in [('walk','another player walking',4),('drive','a harvester they drive',2)]:
        w=r.get(k,dict(speed=0,stutter=100,uneven=100)); print(f"  {n}: {w['stutter']:.1f} % stuttering frames, speed uneven by {w['uneven']:.0f} % (at {w['speed']:.1f} m/s)")
        if w['speed']<v: bad.append(n+': did not move')
        if w['stutter']>3 or w['uneven']>15: bad.append(n+': not even')
    print(f"  build {r['build']:.0f} ms   enter {r['enter']:.0f} ms   leave {r['leave']:.0f} ms")
    if not (r.get('guessed') and r.get('refused')): bad.append('a refused building stays or keeps its price')
    if not r.get('stayed'): bad.append('leaving a vehicle did not last')
    if max(r['build'],r['enter'],r['leave'])>60: bad.append('an action waits for the server')
print('FEEL OK' if not bad else 'FEEL FAILED\n  '+'\n  '.join(bad)); print('  '+([l for l in open(d+'/proxy.log') if 'KB/s' in l] or ['']) [-1].strip()); sys.exit(bool(bad))
PY
R=$?; [ $R = 0 ] && rm -rf "$D" || echo "logs: $D"; exit $R
