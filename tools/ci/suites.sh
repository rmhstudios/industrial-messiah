#!/usr/bin/env bash
# suites.sh NAME ... : runs these tests one after the other on one machine, all of them even if one fails. To get a machine ready takes a minute, most
# tests take less, so several share one. How they are dealt out is in .github/workflows/build.yml: about two minutes and a half for each machine.
cd "$(dirname "$0")/../.."; R=0; SAID=
run() {
	case $1 in
		check) tools/check.sh && tests/metal.sh ;;
		unit) PART=unit tests/run.sh ;;
		client) PART=client tests/run.sh ;;
		covenants) tests/balance.sh covenants ;;
		crew*) SHARE=${1#crew} tests/crew.sh ;;   # all scenes. Should they get too many for one machine: crew1/2 and crew2/2, and never only some shares, or some scenes run nowhere
		play) LIMIT=900 tests/play.sh ;;
		dye) sudo apt-get update -qq && sudo apt-get install -y -qq xvfb mesa-vulkan-drivers libvulkan1 > /dev/null && tests/dye.sh ;;   # looks at a real window
		frames) LIMIT_MS=40 tests/frames.sh ;;   # shared machines are uneven, so this only catches gross hitches
		*) "tests/$1.sh" ;;
	esac
}
for s in "$@"; do
	T0=$SECONDS; echo "::group::$s"; if run "$s"; then r=ok; else r=FAILED; R=1; fi; echo "::endgroup::"
	[ $r = ok ] || echo "::error::$s failed"; SAID+="$s $r, $((SECONDS - T0)) s"$'\n'
done
printf '%s' "$SAID"; exit $R
