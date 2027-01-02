#!/usr/bin/env bash
# one.sh GAME.exe : makes the single file out of an exported Windows build and starts it as a server, alone in an empty folder and with nothing stored:
# the first start has to put the Rust core onto the disk and begin again, the second has to find it there, and a newer build has to replace it. RUN=wine on Linux, with a WINEPREFIX of its own.
# Then the game keeps itself up to date, see update.sh.
set -uo pipefail; cd "$(dirname "$0")/.." || exit 1; PY=$(command -v python3 || command -v python); T=$(mktemp -d); R=0; mkdir "$T/data" "$T/game"; X="$T/game/IndustrialMessiah-windows.exe"
trap 'rm -rf "$T" 2> /dev/null || true' EXIT
"$PY" -I tools/ci/pck.py one "$1" "$X" && "$PY" -I tools/ci/pck.py icon "$X" || exit 1; chmod +x "$X"
# Wine always puts a player's files into its own folder. Windows does as APPDATA says.
D=$T/data; U=$T/data; if command -v cygpath > /dev/null; then D=$(cygpath -w "$D"); elif [ -n "${RUN:-}" ]; then U=$(echo "$WINEPREFIX"/drive_c/users/*/AppData/Roaming); fi; U="$U/Godot/app_userdata/Industrial Messiah"
over() { if [ -n "${RUN:-}" ]; then wineserver -k; else taskkill //F //IM "$(basename "$X")" > /dev/null 2>&1; fi; sleep 1; }   # by name: the first start is over at once, and another goes on in its place
listens() {   # what the game writes down reaches the disk late, so the port has to tell. Windows lets a second program have a port that is taken by one that also speaks IPv6
	if command -v cygpath > /dev/null; then grep -q 'UDP.*:24551 ' <<< "$(netstat -an)"; else ! "$PY" -c "import socket; socket.socket(socket.AF_INET, socket.SOCK_DGRAM).bind(('0.0.0.0', 24551))" 2> /dev/null; fi; }
if listens; then echo "UDP 24551 is in use already"; exit 1; fi
rm -rf "$U/native"; mkdir -p "$U/native/older"; touch "$U/native/older/messiah_native.dll"; L=$U/logs/godot.log
for n in first second updated; do
	if [ $n = updated ]; then   # the player puts a newer build in the place of this one. Bytes behind the end of a library change nothing but what it is
		mkdir "$T/new"; cp "${1%.*}".* "$(dirname "$1")/messiah_native.dll" "$T/new/"; echo newer >> "$T/new/messiah_native.dll"; "$PY" -I tools/ci/pck.py one "$T/new/$(basename "$1")" "$X" || R=1
	fi
	rm -f "$U"/logs/*; APPDATA=$D ${RUN:-} "$X" --headless -- --server x --nosave --port 24551 --name "Two Words" > "$T/$n.txt" 2>&1 & P=$!
	up=; for _ in $(seq 25); do listens && up=1 && break; sleep 1; done; sleep 1; again=$(cat "$U"/logs/* | grep -ac 'native/[0-9a-f]*/messiah.gdextension')
	over; wait $P 2> /dev/null; bad=$(grep -aE 'SCRIPT ERROR|Parse Error|^ERROR' "$L")
	if [ "$up" ] && [ -z "$bad" ] && { [ $n != second ] || [ "$again" = 0 ]; }; then echo "ok   $n start"; else echo "FAIL $n start"; tail -n 30 "$U"/logs/* "$T/$n.txt"; R=1; fi
done
# An early build has to say where a script went wrong, a numbered one must not pay for it. ERRORS as for tools/export.sh. See "The log" in docs/ARCHITECTURE.md.
rm -f "$U"/logs/*; APPDATA=$D ${RUN:-} "$X" --headless -- --server x --nosave --port 24551 --fault x > "$T/fault.txt" 2>&1 & P=$!; for _ in $(seq 25); do listens && break; sleep 1; done; sleep 1; over; wait $P 2> /dev/null
said=; grep -qaE '^SCRIPT ERROR: ' "$L" && grep -qa 'at: _fault (res://scripts/client/main.gd' "$L" && said=1; what="an error in a script is $([ "${ERRORS:-}" ] || echo "not ")in the log"
if [ "$said" = "${ERRORS:-}" ]; then echo "ok   $what"; else echo "FAIL $what"; tail -n 20 "$L"; R=1; fi
# shellcheck disable=SC2010  # counts files the test made itself, their names are known
[ "$(ls "$U"/native/*/ | grep -c messiah)" = 2 ] && [ "$(ls "$U/native" | wc -l)" = 1 ] && cmp "$U"/native/*/messiah_native.dll "$T/new/messiah_native.dll" || { echo "FAIL the core of the newest build lies there, whole and alone"; ls -R "$U/native"; R=1; }
tests/update.sh "$1" || R=1   # KINDS=one takes the single file alone, the unpacked one runs on another machine
exit $R
