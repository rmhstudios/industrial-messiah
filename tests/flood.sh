#!/usr/bin/env bash
# The flood, with real games: a crew ends its garden and goes over into the next one on the same line (150 ms, uneven, 2 % lost. LAG=0 JITTER=0 LOSS=0 for none).
# crew: a host and two guests agree, load the ark and make a covenant. All must stand in the same new garden without having seen a menu, and the old one must still open.
# late: one is killed in the dark and comes back, one comes for the first time in the new light, and one stands still for 7 s and until the host has gone over, 15 s at most.
# server: a dedicated server on which nobody is for a moment in the middle of it, started again afterwards. alone: a host nobody can join.
# killed: a host dies between the landing and its own new world, at once or a moment later. What was done up to the shutting of the door is kept. RUNS="crew late+server" picks some, and those with a + run side by side.
cd "$(dirname "$0")/.." || exit 1; G=${GODOT:-godot}; P=${PORT:-24830}; D=$(mktemp -d); F=0
up() { local n=$1 fps=$2; shift 2; XDG_DATA_HOME="$R/$n" exec timeout -s KILL "${LIMIT:-300}" $G --headless --path . --max-fps "$fps" -- "$@" > "$R/$n.log" 2>&1; }
host() { up "$1" 60 --host x --name Eden --bot flood --flood x --out "$R/$1.json" --port "$PO" "${@:2}" & PIDS+=($!); till "$1" "BOT stands"; }
guest() { up "$1" 30 --nosave --name "$2" --id "$3" --bot flood --join "127.0.0.1:$((PO + VIA))" --out "$R/$1.json" "${@:4}" & PIDS+=($!); }
line() { python3 tools/lag_proxy.py $((PO + 1)) "$PO" "${LAG:-75}" "${JITTER:-30}" "${LOSS:-2}" > "$R/proxy.txt" & PRX=$!; sleep 0.4; }
till() { local p=${3:-$!}; while ! grep -q "$2" "$R/$1.log" 2> /dev/null; do kill -0 "$p" 2> /dev/null || { echo "  $1 never came to: $2"; return 1; }; sleep 0.1; done; }   # as long as that game runs, however slow the machine is
game() { pgrep -P "$1" | head -1; }   # behind `timeout`
begin() { R="$D/$1"; PO=$2; VIA=${3:-1}; PIDS=(); mkdir "$R"; }
saves() { XDG_DATA_HOME="$R/$1" $G --headless --path . -s tests/flood.gd 2>&1 | grep -E '^SAVE|SCRIPT ERROR' > "$R/saves.txt"; }

crew() {
	begin crew "$P"; host Eden --flood-pace 40 --crew 3 --full 3; line; guest Abel Abel 00000000000000ab --crew 3 --full 3; guest Enoch Enoch 00000000000000ec --crew 3 --full 3
	wait "${PIDS[@]}"; kill $PRX; saves Eden
}
late() {
	begin late $((P + 10)); host Eden --flood-pace 5 --crew 3 --full 4; line; guest Abel Abel 00000000000000ab --crew 3 --full 4; guest Enoch Enoch 00000000000000ec --crew 3 --full 4; local gone=$! slow=${PIDS[1]}
	till Eden "PHASE 2" "${PIDS[0]}"; kill -9 "$(game $gone)"; sleep 2.5; guest Enoch2 Enoch 00000000000000ec --full 4; till Eden "PHASE 3" "${PIDS[0]}"; guest Seth Seth 00000000000000ce --full 4
	till Abel "PHASE 4" "$slow"; local s; s=$(game "$slow"); kill -STOP "$s"; sleep 7; for _ in $(seq 80); do grep -q "PHASE 0" "$R/Eden.log" && break; sleep 0.1; done; kill -CONT "$s"; wait "${PIDS[@]}"; kill $PRX; saves Eden
}
server() {
	begin server $((P + 20)) 0; serve() { XDG_DATA_HOME="$R/Eden" $G --headless --path . --max-fps 60 -- --server x --name Eden --port "$PO" --flood x --flood-pace 5 > "$R/$1.log" 2>&1 & SRV=$!; till "$1" "SERVER listening"; }
	serve s1; guest Abel Abel 00000000000000ab --lead x; till Abel "PHASE 2" "${PIDS[0]}"; kill -TERM "$(game "${PIDS[0]}")"; till s1 "SERVER rests.* at [1-9]" $SRV; sleep 1; guest Abel2 Abel 00000000000000ab --lead x; wait "${PIDS[@]}"
	kill $SRV; wait $SRV; serve s2; kill $SRV; wait $SRV; saves Eden
}
alone() { begin alone $((P + 30)); (up Eden 60 --host x --alone x --name Eden --bot flood --flood x --flood-pace 40 --out "$R/Eden.json" --port "$PO"); saves Eden; }
killed() { local k; for k in now written; do begin "killed_$k" $((P + 40)); (up Eden 60 --host x --alone x --name Eden --bot flood --flood x --flood-pace 40 --die $k --port "$PO"); saves Eden; done; }
T0=$SECONDS
for r in ${RUNS:-crew+alone+killed late+server}; do for q in ${r//+/ }; do $q 2> /dev/null & done; wait; done
python3 - "$D" ${RUNS:-crew+alone+killed late+server} <<'PY'
import json,sys,glob,re,os
d=sys.argv[1]; runs=' '.join(sys.argv[2:]).replace('+',' ').split(); bad=[]
WHO=dict(crew=['Eden','Abel','Enoch'],late=['Eden','Abel','Enoch2','Seth'],server=['Abel2'],alone=['Eden'])
def no(run,what): bad.append(f'{run}: {what}')
for run in runs:
    if run=='killed':
        for k in ['now','written']:
            p=f'{d}/killed_{k}/'; log=open(p+'Eden.log',errors='replace').read(); s=[l.strip()[5:].split('|') for l in open(p+'saves.txt') if l.startswith('SAVE Eden|')]; q=s[0] if s else None
            print(f"  killed {k}: {''.join(re.findall('KILLED.*',log))}, on the disk {q}")
            if 'KILLED' not in log or 'SCRIPT ERROR' in log: no(run,f'{k}: was not killed as it should be'); continue
            if not q or len(q)<7 or not (q[1]=='2' or k=='now' and q[1]=='1' and int(q[5])>=2 and q[6]=='2'): no(run,f'{k}: the save is {q}')
            if k=='written' and 'still to come' not in log: no(run,'the new garden is on the disk only once the world of the host stands')
        continue
    p=f'{d}/{run}/'; r=[json.load(open(p+n+'.json')) for n in WHO[run] if os.path.exists(p+n+'.json')]; saves={l[5:].split('|')[0]:l.strip()[5:].split('|') for l in open(p+'saves.txt') if l.startswith('SAVE')} if os.path.exists(p+'saves.txt') else {}
    errs={l.strip() for f in glob.glob(p+'*.log') for l in open(f,errors='replace') if re.search('SCRIPT ERROR|handle_crash|panic|^ERROR',l) and not re.search('leaked|still in use',l)}
    if errs: no(run,'errors: '+' '.join(sorted(errs)[:4]))
    if len(r)!=len(WHO[run]): no(run,f'only {[x["name"] for x in r]} of {WHO[run]} came to the new garden'); continue
    for k in ['seed','covenant','hash','buildings']:
        if len({str(x[k]) for x in r})!=1: no(run,f'{k} differs: {[x[k] for x in r]}')
    a=r[0]; print(f"  {run}: garden {a['planet']}, seed {a['seed']}, {a['covenant']}, {a['buildings']} buildings, {a['names']}, the world stood after {[x['took'] for x in r]} ms, pictures and seconds of a core: {[(x['work'][0],round(x['work'][1],1)) for x in r]}{', never saw the garden before: '+', '.join(x['name'] for x in r if x['looks']==-1) if any(x['looks']==-1 for x in r) else ''}")
    if a['covenant']=='': no(run,'no covenant')
    new=sum(x['looks']==-1 for x in r)   # never saw the old garden: nobody could know their looks at the landing
    for x in r:
        n=x['name']
        if x['planet']!=2: no(run,f"{n} is in garden {x['planet']}")
        if x['menu'] or x['failed'] or x['mute']: no(run,f"{n} saw a menu for {x['menu']} frames, was told {x['failed']}, read {x['mute']} frames that the host does not answer")
        if x['moved']<5: no(run,f"{n} cannot walk: {x['moved']}")
        if x['chests']!=len(r) or x['temps']: no(run,f"{n} sees {x['chests']} chests, {x['temps']} of them guessed")
        if x['sent']!=x['seq']: no(run,f"{n} sent {x['sent']} requests, the host counts {x['seq']}")
        if x['jump']>3: no(run,f"somebody jumped {x['jump']:.1f} m before {n}")
        if x['naked']: no(run,f"{n} sees {x['naked']} in clothes that are not theirs")
        if x['mine']!=n or sorted(x['names'])!=sorted(y['name'] for y in r): no(run,f"{n} is called {x['mine']}, and there are {x['names']}")
        if x['gifts']!={'silo':2} or x['psalms'] or x['plates']<100: no(run,f"{n}: the ark held {x['gifts']}, {x['psalms']}, {x['plates']} plates")
        if x['looks']!=-1 and (x['welcomes']<2 or x['planets']<1 or not x['ng']): no(run,f"{n}: {x['welcomes']} welcomes, {x['planets']} gardens before this one, achievement {x['ng']}")
        if x['phase']: no(run,f"{n}: it still rains")
        if x['work'][0]>600 or x['work'][1]>20: no(run,f"{n} needed {x['work'][0]} pictures and {x['work'][1]:.1f} s of a core until the new garden stood")   # 20 s at 30 pictures a second, and also when the machine has other things to do
    for x in r:
        if x['welcomes']>=2 and x['looks']!=-1 and x['looks']<len(r)-new: no(run,f"{x['name']} was told only {x['looks']} looks with the welcome")
        if n not in ('Seth','Enoch2','Abel2') and run=='crew' and x['covers']!=['Crossing']: no(run,f"{x['name']} saw {x['covers']}")
    old,new=saves.get('Eden before the flood'),saves.get('Eden')
    if not old or old[1]!='1' or old[5]!='0' or run!='server' and int(old[3])!=a['had']: no(run,f"the old garden: {old}, it had {a['had']} buildings")
    if not new or new[1:3]!=['2',str(a['seed'])] or new[5]!='0' or new[4]!=a['covenant']: no(run,f'the new one: {new}')
    if run=='server':
        s=[l for l in open(p+'s2.log') if 'SERVER listening' in l]
        if not s or f"seed {a['seed']}" not in s[0]: no(run,f'started again it goes on with {s}')
        if new and int(new[3])!=a['buildings']: no(run,f"saved {new[3]} of {a['buildings']} buildings")
print('FLOOD OK' if not bad else 'FLOOD FAILED\n  '+'\n  '.join(bad)); sys.exit(bool(bad))
PY
F=$?; echo "$((SECONDS - T0)) s"; [ $F = 0 ] && rm -rf "$D" || echo "logs: $D"; exit $F
