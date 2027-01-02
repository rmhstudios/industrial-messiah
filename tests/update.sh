#!/usr/bin/env bash
# update.sh BUILD : the game keeps itself up to date, with an exported build (IndustrialMessiah.x86_64 or .exe) and tests/update.py in the place of GitHub.
# The new version is the same build with a few bytes more behind the end of its library, called 99.0.0. For Windows both kinds: unpacked, and as one single exe. RUN=wine on Linux, with a WINEPREFIX of its own. KINDS=zip or one: only that.
# PARTS="server player word wrong": only these of the four parts, for two machines at a time. Only all of them are all.
set -uo pipefail; cd "$(dirname "$0")/.." || exit 1; PY=$(command -v python3 || command -v python); B=$(cd "$(dirname "$1")" && pwd); T=$(mktemp -d); R=0; T0=$SECONDS; PORT=${PORT:-24570}; H=$T/hub; mkdir "$T/data" "$H" "$T/next"; HUB=; WIN=; PARTS=${PARTS:-server player word wrong}; [[ $1 != *.exe ]] || WIN=1
D=$T/data; U=$T/data; if command -v cygpath > /dev/null; then D=$(cygpath -w "$D"); elif [ -n "${RUN:-}" ]; then U=$(echo "$WINEPREFIX"/drive_c/users/*/AppData/Roaming); fi
if [ $WIN ]; then export APPDATA=$D; U="$U/Godot/app_userdata/Industrial Messiah"; LIB=messiah_native.dll; X="My Garden.exe"; else export XDG_DATA_HOME=$T/data; U="$U/godot/app_userdata/Industrial Messiah"; LIB=libmessiah_native.so; X="My Garden.x86_64"; fi
over() {   # ends every game of ours. On Linux politely, so that a server writes down what it has printed
	if [ -n "${RUN:-}" ]; then wineserver -k; elif [ $WIN ]; then taskkill //F //IM "$X" > /dev/null 2>&1; taskkill //F //IM Guest.exe > /dev/null 2>&1; else for p in $(jobs -p); do [ "$p" = "$HUB" ] || kill "$p" 2> /dev/null; done; pkill -f "^$T/.*/My Garden"; fi
	for p in $(jobs -p); do [ "$p" = "$HUB" ] || wait "$p" 2> /dev/null; done; [ -z $WIN ] || sleep 1; }
trap 'over; kill $HUB 2> /dev/null; chmod -R u+w "$T" 2> /dev/null; rm -rf "$T" 2> /dev/null || true' EXIT
until_() { local n=$1; shift; for _ in $(seq $((n * 5))); do "$@" && return 0; sleep 0.2; done; return 1; }
check() { local what=$1; shift; if "$@"; then echo "  ok   $what"; else echo "  FAIL $what"; R=1; echo "    asked:"; sed 's/^/      /' "$H/asked" 2> /dev/null | tail -n 8; ls -laR "$G" | head -40; tail -n 25 "$T"/*.txt "$U"/logs/*.log 2> /dev/null; fi; }
no() { ! "$@"; }
part() { [[ " $PARTS " == *" $1 "* ]]; }
for p in $PARTS; do [[ " server player word wrong " == *" $p "* ]] || { echo "No part $p"; exit 1; }; done
game() { local n=$1; shift; (cd "$G" && exec ${RUN:-} "./$X" --headless --max-fps 60 "$@") > "$T/$n.txt" 2>&1 & P=$!; }   # GAME's log, arguments
# a fresh folder with the old game in it, under a name of the player's own, and nothing stored
fresh() {
	over; G="$T/$KIND $1"; N="$G/IndustrialMessiah-update"; mkdir "$G"; rm -rf "$U" "$H/asked"; : > "$H/asked"; echo "${2:-}" > "$H/how"
	if [ $KIND = one ]; then cp "$T/one.exe" "$G/$X"; else for f in "$OLD"/*; do n=${f##*/}; cp "$f" "$G/${n/#IndustrialMessiah/My Garden}"; done; fi; }
is() { if [ $KIND = one ]; then cmp -s "$G/$X" "$T/$1.exe"; else cmp -s "$G/$LIB" "$([ $1 = new ] && echo "$T/next" || echo "$OLD")/$LIB" && [ -x "$G/$X" ] && [ -f "$G/My Garden.pck" ]; fi; }
# shellcheck disable=SC2010  # counts files the test made itself, their names are known
left() { ls -A "$G" | grep -v '^My Garden' | grep -vx "$LIB"; }   # what does not belong to the game
clean() { [ -z "$(left)" ]; }
ready() { [ -f "$N/ready" ]; }
asked() { grep -c "^/$1" "$H/asked"; }
mb() { awk '/^\/signed/ && !/parts/ { if (split($2, q, /[=-]/) == 3 && q[3] != "") n += q[3] - q[2] + 1; else n += 1e9 } END { print int(n / 1048576) }' "$H/asked"; }   # of the game were asked for, 1000 and more: all of it
ran() { [ "$(asked latest)" -gt "${1:-0}" ]; }
listens() { if command -v cygpath > /dev/null; then grep -q "UDP.*:$PORT " <<< "$(netstat -an)"; else ! "$PY" -c "import socket; socket.socket(socket.AF_INET, socket.SOCK_DGRAM).bind(('0.0.0.0', $PORT))" 2> /dev/null; fi; }
if listens; then echo "UDP $PORT is in use already"; exit 1; fi

OLD=$T/old; mkdir "$OLD"; cp "$B"/IndustrialMessiah.{pck,"${1##*.}"} "$B/$LIB" "$OLD/"; chmod +x "$OLD"/IndustrialMessiah.*; cp "$OLD"/* "$T/next/"; echo newer >> "$T/next/$LIB"
if [ $WIN ]; then
	"$PY" -I tools/ci/pck.py one "$OLD/IndustrialMessiah.exe" "$T/one.exe" && "$PY" -I tools/ci/pck.py one "$T/next/IndustrialMessiah.exe" "$T/new.exe" || exit 1; cp "$T/one.exe" "$T/old.exe"; cp "$T/new.exe" "$H/IndustrialMessiah-v99.0.0-windows.exe"
	"$PY" -c "import sys, zipfile, os; z = zipfile.ZipFile(sys.argv[2], 'w', zipfile.ZIP_DEFLATED, compresslevel=1); [z.write(os.path.join(sys.argv[1], f), f) for f in os.listdir(sys.argv[1])]" "$T/next" "$H/IndustrialMessiah-v99.0.0-windows.zip" && "$PY" -I tools/ci/parts.py list "$H/IndustrialMessiah-v99.0.0-windows.exe" || exit 1
else (cd "$T/next" && tar cf - . | gzip -1 > "$H/IndustrialMessiah-v99.0.0-linux.tar.gz" && tar cf "$H/IndustrialMessiah-v99.0.0-linux.tar" *) && "$PY" -I tools/ci/parts.py list "$H/IndustrialMessiah-v99.0.0-linux.tar" || exit 1; fi
if command -v cygpath > /dev/null; then "$PY" tests/update.py "$(cygpath -w "$H")" & else "$PY" tests/update.py "$H" & fi; HUB=$!; until_ 60 test -f "$H/address" || { echo "The stand-in for GitHub did not start"; exit 1; }; MESSIAH_UPDATE_FEED=$(cat "$H/address"); export MESSIAH_UPDATE_FEED; G=$H; KIND=

for KIND in ${KINDS:-$([ $WIN ] && echo zip one || echo tar)}; do echo "$KIND"
	# a server alone in its folder, and somebody on it from just before the new version is ready
	if part server; then
		fresh server "cut whole"; mkdir "$T/$KIND guest"; for f in "$OLD"/*; do n=${f##*/}; cp "$f" "$T/$KIND guest/${n/#IndustrialMessiah/Guest}"; done
		game server -- --server x --fresh x --update x --port $PORT --name Keep; SRV=$P; check "a server asks" until_ 30 ran
		check "it goes on where the line broke" until_ 60 grep -q '^/signed/.*bytes=[1-9]' "$H/asked"; until_ 60 test -d "$N/new"; (cd "$T/$KIND guest" && exec ${RUN:-} "./Guest.${X##*.}" --headless --max-fps 30 -- --nosave --join 127.0.0.1:$PORT --name Guest) > "$T/guest.txt" 2>&1 & GUEST=$!
		check "the new version is there" until_ 90 ready; sleep 14; check "never while somebody is on it" is old
		if [ -n "${RUN:-}" ]; then wine taskkill /F /IM Guest.exe > /dev/null 2>&1; elif [ $WIN ]; then taskkill //F //IM Guest.exe > /dev/null 2>&1; else kill $GUEST; fi
		check "it goes over by itself" until_ 90 is new; check "and is up again" until_ 40 listens; check "nothing is left lying about" until_ 30 clean
		# shellcheck disable=SC2010  # counts files the test made itself, their names are known
		check "one world, the same" test "$(ls "$U/saves" | grep -c sav$)" = 1
		[ $WIN ] || check "in the same process" kill -0 $SRV; n=$(asked file); over
		[ $WIN ] || check "with the same garden" test "$(grep -oE 'seed [0-9]+' "$T/server.txt" | sort | uniq -c | awk '{print $1}')" = 2
		n2=$(asked latest); game again; check "it asks again" until_ 30 ran "$n2"; sleep 3; check "and does not load it twice" test "$(asked file)" = "$n"
	fi

	# a player in the menu, while a second game runs from the same folder
	if part player; then
		fresh player cut; game first; check "loaded while the menu is up" until_ 90 ready; check "the game that runs stays as it is" is old
		game second -- --server x --nosave --port $PORT; until_ 30 listens; sleep 1; check "a second one does not take over under the first" is old; over
		n=$(asked latest); game third; check "the next start does" until_ 30 is new; check "and runs" until_ 30 ran "$n"; check "nothing is left lying about" until_ 30 clean; check "it was loaded once" test "$(grep -v parts "$H/asked" | grep -c ^/file)" -lt 20; [ $KIND = zip ] || check "and only what is new, $(mb) MB" test "$(mb)" -lt 40
	fi

	if part word; then
		fresh word; W=$PWD/tests/update_word.gd; [ -z $WIN ] || ! command -v cygpath > /dev/null || W=$(cygpath -m "$W"); printf '[autoload]\nTheWord="*%s"\n' "$W" > "$G/override.cfg"
		game word; check "the word in the menu does it at once" until_ 90 is new; check "and the game is back" until_ 30 ran 1; rm "$G/override.cfg"; check "nothing is left lying about" until_ 30 clean
	fi

	if part wrong; then
		if [ $KIND != zip ]; then for how in lie deaf; do
			fresh $how $how; game $how; check "with a list or a line that is no good ($how) it loads all of it" until_ 120 ready; check "and the game is as it was" is old
		done; fi
		fresh wrong "wrong whole"; game wrong; until_ 60 grep -q ^/signed "$H/asked"; sleep 5; check "a file with another sum is thrown away" clean; check "and the game is as it was" is old
		# that version has a library no system would load
		mkdir "$T/broken$KIND"; cp "$OLD"/* "$T/broken$KIND/"; echo nonsense > "$T/broken$KIND/$LIB"; mkdir -p "$T/kept"; mv "$H"/IndustrialMessiah-* "$T/kept/"
		if [ $KIND = one ]; then "$PY" -I tools/ci/pck.py one "$T/broken$KIND/IndustrialMessiah.exe" "$H/IndustrialMessiah-v99.0.0-windows.exe" || R=1; elif [ $WIN ]; then "$PY" -c "import sys, zipfile, os; z = zipfile.ZipFile(sys.argv[2], 'w'); [z.write(os.path.join(sys.argv[1], f), f) for f in os.listdir(sys.argv[1])]" "$T/broken$KIND" "$H/IndustrialMessiah-v99.0.0-windows.zip"; else tar czf "$H/IndustrialMessiah-v99.0.0-linux.tar.gz" -C "$T/broken$KIND" .; fi
		fresh broken whole; game broken; check "one that does not run here is noted" until_ 90 grep -rqs failed "$U/installs"; check "and the game is as it was" is old
		# Windows can hold a program for longer than the minute that the game tries for, see _rid in scripts/update.gd. Then the next start has to throw it away, and the check after this one says whether it did
		if until_ 75 clean || [ -z $WIN ]; then check "and thrown away" clean; else echo "  --   Windows still holds it after 75 s, so it is left for the next start"; fi; over
		mkdir -p "$N/new"; echo x > "$N/new/x"; game left; check "what could not be thrown away goes at the next start" until_ 60 clean; check "and it is not loaded again" test "$(asked file)" = 1; over; rm "$H"/IndustrialMessiah-*; mv "$T"/kept/* "$H/"
		if [ -z $WIN ] && { [ "$(id -u)" != 0 ] || [ -n "$(command -v setpriv)" ]; }; then   # root may write everywhere
			fresh closed; mkdir -p "$U"; chmod a-w "$G"; AS=; if [ "$(id -u)" = 0 ]; then chmod 755 "$T"; chown -R 65534 "$T/data"; AS="setpriv --reuid=65534 --clear-groups"; fi
			(cd "$G" && HOME=$T/data exec $AS "./$X" --headless --max-fps 60) > "$T/closed.txt" 2>&1 & check "a folder that cannot be written" until_ 30 ran; sleep 2; check "nothing is loaded for it" test "$(asked file)" = 0; check "and the game is as it was" is old; chmod u+w "$G"
		fi
	fi
done
over; grep -hE "SCRIPT ERROR|handle_crash" "$T"/*.txt | grep -v broken && R=1
[ $R = 0 ] && echo "UPDATE OK in $((SECONDS - T0)) s" || echo "UPDATE FAILED"; exit $R
