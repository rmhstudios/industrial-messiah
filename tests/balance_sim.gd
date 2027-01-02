extends SceneTree
## Plays a whole campaign against scripts/data.gd with a greedy but human-paced bot, one minute at
## a time. godot --headless --path . -s tests/balance_sim.gd -- [crew 0-2] [--verbose] [fruit=1] [sabbath=1] [wonders=1]
## land=dress: they plant olive groves among their machines, land=subdue: they let the land wither,
## ass=1: everybody has a beast that carries for them, from the first minute on.
## land=mixed: groves only where shrines, lilies and wind flowers stand, smoke at the smelters. Goes with everything else.
## covenant=ear: the second garden of a crew that promised this, see `Data.COVENANTS`. Goes with reserve=1.7 for one person and reserve=3.4 for four.
## gold=38000: talents they begin with. storms=1: with whirlwinds, which are left out otherwise.
## caravan=0: nobody goes to the merchants. years=0: nobody dreams of fat and lean years, years=2 .. draws other goods. deaf=1: they heed no dream and sell as ever. plagues=0: no plagues, to compare with. every=80: what if one came every 80 minutes?
## tiers=0: nobody raises anything with the trowel and nobody buys one of the eleven lessons for it, to compare with. tiers=2, tiers=3: up to II, up to III.
## grow=10: one person alone until this hour, then with a second, or with=4 for four in all, and the world becomes one for a group, see `Sim.grow`.
## temple=3: they raise the temple of Solomon as soon as they know how, with the gifts in the third order. gifts=1 with it: the same, but nobody pays or carries anything.
## callings=1: everybody has a calling from the first minute, spread as a sensible crew would: alone a pilot, with two a scribe as well, with four a smith and a
## husbandman too, with eight two of each. Of their gifts only two are things this model knows: a pilot's harvester digs faster (before the autopilot, then
## nobody drives), and a scribe's research costs less. Steps come after as long as `Data.CALLING` says at a quarter of the fastest pace.
## It is a model, not a playtest: it knows build times, travel, breaks for raids and imperfect play.

const PLACE_MIN := 1.1       ## minutes of one person's time per machine incl. belts, power, walking
const FOCUS := 0.54           ## share of time spent building; the rest is raids, worms, looking at sunsets
const EARLY := 8; const EARLY_WAIT := 60

var crew := 0; var n := 1.0; var cm := 1.0
var st := {}; var credits := 0.0; var glut := {}; var techs := {}; var psalms := {}; var level := 0; var claims := []; var left := []
var mach := {}; var harv := 0; var big := {}; var gift := {}; var idle := false; var derr := 0; var gen := {}; var silos := 0; var shrines := 0; var labour := 0.0; var t := 0; var ext := 0.0; var reserve := 0.0
var log := []; var verbose := false; var rank_t := {}; var earned := 0.0; var made := {}; var last_buy := 0; var worst_gap := 0; var gap_at := ""; var early := 0; var early_at := ""   ## early: the longest wait in the first EARLY hours, when people decide whether to stay

## callings=1, see above. BUSY: the share of `Data.CALLING.pace` at which somebody learns their calling through an evening.
const SPREAD := ["pilot", "scribe", "smith", "husbandman"]; const BUSY := 0.25
var callings := false
func _have(k: String) -> int: return range(int(n)).filter(func(i): return SPREAD[i % SPREAD.size()] == k).size() if callings else 0
func _gift(k: String, what: String) -> float: return Callings.worth(k if _have(k) > 0 else "", t * Data.CALLING.pace * BUSY, what)

## Better ones of the same (scripts/tiers.gd). `tiers`: of each thing how many stand at II and higher, the rest are I. One drags the trowel over many,
## so one raised takes about a tenth of the time of one placed.
const RAISE_MIN := 0.12
const BATCH := 8       ## of one kind raised in a minute, when the goods lie about anyway
const SPARE := 3.0     ## a batch is only made of goods of which there are this many times the price beyond what is held back
const WATCH := {turret = 6, harpoon = 2}   ## what a crew raises of its defence. Gives nothing in this model, but it has to be paid
var tiers := {}; var raising := true; var top := 4; var watched := {}
func _type(key: String) -> String: return key if Data.BUILDINGS.has(key) else machine_of(key)
func _count(key: String) -> int: return racks if key == "rack" else silos if key == "silo" else mach.get(key, gen.get(key, 0))
func _at(key: String, tier: int) -> int:
	var h: Dictionary = tiers.get(key, {}); return h.get(tier, 0) if tier > 1 else _count(key) - _sum(h)
## How many of the first tier all of them are worth, in this: rate, power or store.
func _eff(key: String, attr: String) -> float:
	var r := float(_count(key))
	var skill := Data.psalm(psalms, "skill") if attr == "rate" else 1.0   # the Psalm of Skill: only what is raised
	for t in tiers.get(key, {}): r += tiers[key][t] * (float(Tiers.row(_type(key), t).get(attr, 1.0)) * skill / float(Data.BUILDINGS[_type(key)].get(attr, 1.0)) - 1.0)
	return r
func _raised() -> int: return mach.keys().reduce(func(a, k): return a + _sum(tiers.get(k, {})), 0)
## The lowest that stands and can be raised: [from, to], or nothing.
func _next(key: String) -> Array:
	if not raising or not Tiers.has(_type(key)): return []
	for t in range(1, Tiers.count(_type(key))):
		if _at(key, t) <= 0: continue
		for to in Tiers.next(_type(key), t): if Tiers.rank(_type(key), to) <= top and Tiers.known(_type(key), to, techs): return [t, to]
	return []
func _price(type: String, was: int, to: int) -> Dictionary: return Data.scaled(Tiers.step(type, was, to), f_("build_cost"))
func trowel(key: String, spare := 0.0) -> bool:
	var s := _next(key); if s.is_empty() or labour < RAISE_MIN: return false
	if sat < 0.95 and float(Tiers.row(_type(key), s[1]).power) < float(Tiers.row(_type(key), s[0]).power): return false   # nobody makes a machine hungrier while the power is short
	var it := _price(_type(key), s[0], s[1]); var hold := keep.duplicate()
	for k in _owed():   # what is asked of them is only spent on what helps to make it
		if key in CHAIN: hold.erase(k)
		elif k in FITTINGS and it.has(k): return false
	if not afford(it, 0.0, hold): return false
	for k in it: if st[k] - hold.get(k, 0) < it[k] * spare: return false
	pay(it); labour -= RAISE_MIN; var h: Dictionary = tiers.get_or_add(key, {}); if s[0] > 1: h[s[0]] -= 1
	h[s[1]] = h.get(s[1], 0) + 1; return true
## Busy lines are raised in rows while there is power to spare, and now and then an eye or a bow.
func _raise() -> void:
	if not raising: return
	for type in WATCH:
		for t in [2, 3]:
			var k := "%s%d" % [type, t]; if watched.get(k, 0) >= WATCH[type] or (t == 3 and watched.get(type + "2", 0) < WATCH[type]) or not Tiers.known(type, t, techs): continue
			var it := _price(type, t - 1, t); if labour >= RAISE_MIN and afford(it, 0.0, keep): pay(it); labour -= RAISE_MIN; watched[k] = watched.get(k, 0) + 1
	if sat < 0.95: return
	for key in mach:
		if util.get(key, 1.0) < 0.8 or Data.RECIPES.has(key) and Data.RECIPES[key].input.keys().any(func(k): return starved.has(k)): continue   # a faster one gains nothing where goods are short
		for i in BATCH: if not trowel(key, SPARE): break

## The offering (part `offering`): from some rank on the next one asks for goods besides manna, and gets them out of the stores as they are made. The bot
## sees what is asked once the rank before has come, builds for it, and gives what it has beyond a few for building. Of the fittings it makes no more
## than is asked for, saved up for, or worth keeping ready for the trowel.
const FITTINGS := ["brass", "goldwork", "cunning"]; const READY := {brass = 60, goldwork = 30, cunning = 12}
const CHAIN := ["cunning", "goldwork", "brass", "core", "motor", "frame", "canned", "circuit", "steel", "essence", "gear"]
const PATIENCE := 30.0   ## minutes in which they want to have something made
var given := {}; var want_of := {}; var goods_wait := 0; var manna_wait := 0; var stall := {}
func _owed() -> Dictionary:
	var r := Data.offer(level + 1, crew)
	for k in r.keys():
		r[k] -= given.get(k, 0.0); if r[k] <= 0.5: r.erase(k)
	return r
func _need(k: String, q: float) -> void:
	want_of[k] = want_of.get(k, 0.0) + q; if k not in CHAIN: return
	var rc: Dictionary = Data.RECIPES[k]; var more: float = maxf(0.0, q - st.get(k, 0.0)) / rc.output[k]
	if more > 0.0: for i in rc.input: _need(i, more * rc.input[i])
## What they want to have, and of what it is made.
func _wants() -> void:
	want_of = {}; var owed := _owed(); var ask := {}
	for k in owed: ask[k] = owed[k]
	for k in keep: ask[k] = maxf(ask.get(k, 0.0), keep[k]) if k in FITTINGS else ask.get(k, 0.0)
	if raising and techs.has("steelwork"): ask.brass = ask.get("brass", 0.0) + READY.brass * cm
	if raising and top >= 3 and techs.has("frames") and (techs.has("veins3") or techs.has("works3") or techs.has("watch3")): ask.goldwork = ask.get("goldwork", 0.0) + READY.goldwork * cm
	if raising and top >= 4 and techs.has("logic") and techs.has("works4"): ask.cunning = ask.get("cunning", 0.0) + READY.cunning * cm
	var site := _site(); for k in site: ask[k] = ask.get(k, 0.0) + site[k]
	for k in CHAIN: if ask.has(k): _need(k, ask[k])
	for k in ask: if k not in CHAIN: _need(k, ask[k])
	for k in owed: keep[k] = maxf(keep.get(k, 0), minf(owed[k], cap() * 0.5))
func _give() -> void:
	var owed := _owed()
	for k in owed:
		var q := minf(owed[k], st.get(k, 0.0) - (40.0 if k in ["gear", "steel", "circuit", "motor", "frame"] else 0.0)); if q > 0.0: st[k] -= q; given[k] = given.get(k, 0.0) + q
## Whether these halls are too slow for what is wanted of them.
func _slow(r: String) -> bool: return want_of.get(r, 0.0) > st.get(r, 0.0) and _eff(r, "rate") * 60.0 / Data.RECIPES[r].time < (want_of[r] - st.get(r, 0.0)) / PATIENCE

## fruit=1: at every rank somebody eats at once what the tree bears, fruit=2, 3 .. in another order. The gift stays, the curse runs for 20 of its minutes.
var fruit := false; var eaten := {}; var curses := {}; var rng := RandomNumberGenerator.new()
func f_(key: String) -> float: return Fruit.of(eaten, curses, key) * _v(key) * _t(key)
## What was promised. Everything is taken from `Data.COVENANTS`, so a number changed there is played here. Chariots and what it feels like to be
## hunted from the first day on are not in it.
var second := false; var vow := {}; var share: Array = Data.ERGS.map(func(e): return float(e.share)); var streams := 1   ## second: a covenant was made, vow: its row, and what is tried in its place. share: of all the manna, by field. streams: what one costs, in those of other gardens
func _v(key: String) -> float: return float(vow.get("mods", {}).get(key, 1.0))
const HUNTED := 0.98   ## of their time is left where old serpents roam
const RAIDS := 0.14; const SALVAGE := 0.5   ## share of their time that raids and parties take from rank 3 on: 2 to 3 minutes of 30 at the walls, some four parties an hour out in the fields, and the way there and back. And what they leave of the income beside the market, the rest are contracts
func _peace() -> bool: return _v("raids") == 0.0
## houses=1: they fill contracts for two houses that are no rivals until both are allies, and the other two are neutral: no raids and half of the parties, nothing of
## what raids leave, and contracts pay what allies pay. No gift is in it, for contracts are enough: that makes it the shortest way. houses=-1: all four are sworn
## enemies: raids sooner and larger, and they leave more, but in no hour more than their size. WALLS: what raids take of RAIDS, the rest are parties.
var houses := 0; const WALLS := 0.09; const B := Data.BONDS
func _fights() -> float: return 0.0 if _peace() else (RAIDS - WALLS) * 0.5 if houses > 0 else RAIDS - WALLS + WALLS * Data.WRATH.raid_rest / B.rest * B.large if houses < 0 else RAIDS
func _beside() -> float: return 1.0 - SALVAGE if _peace() else (1.0 - SALVAGE) * (1.0 + B.pays.ally) * 0.5 if houses > 0 else 1.0 + SALVAGE * (B.large - 1.0) if houses < 0 else 1.0
## Half of the first day is light. Sunflowers follow it, and the whirlwinds, if they are played: how much they blow, and what they do to fields, wind flowers and sunflowers.
func _sun() -> float: var k := _v("day") * (1.0 + Data.WONDERS.sun.last / 720.0 if _day > 0 else 1.0); return 2.0 * k / (1.0 + k) * (1.0 - 0.7 * _storms())
var storms := false; func _storms() -> float: return 130.0 / 1430.0 * _v("storm") if storms else 0.0
## wonders=1: from the day they know how, they raise an altar, and every day the sun stands still for them: more light for sunflowers, and a longer day until the next one.
var wonders := false; var altar := {}; var _day := 0
func _offer() -> void:
	_day -= 1; if not wonders or not techs.has("wonders") or _day > 0 or gen.get("solar", 0) == 0: return
	if altar.is_empty() and not build("altar", "altar", altar): return
	var it := Data.scaled(Data.WONDERS.sun.cost, cm); if afford(it): pay(it); _day = 24 + int(Data.WONDERS.sun.last / 60.0); say("the sun stands still")
## visions=1 to 5: from rank 3 on they see one every third night, all five in turn, beginning with this one. Each costs a minute of everybody's. The wheels cost one of them two more and give what
## lies in the jars, the writing makes machines faster for a day, the bones and the statue spare them so many minutes of a fight. The ladder counts for nothing.
var visions := 0; var _shown := 0; var _quick := 0; const SPARES := {bones = 1.5, statue = 1.0}
func _vision() -> void:
	_quick -= 1; if visions == 0 or level < Data.VISIONS.rank or t % (24 * int(Data.VISIONS.every)) != 0: return
	var k: String = Data.VISIONS.time.keys()[(_shown + visions - 1) % 5]; _shown += 1; labour -= n; if k in SPARES and _peace(): k = "wheels"
	match k:
		"wheels":
			labour -= 2.0; var got := {}; for q: Array in Data.VISIONS.wheels.gives: if level >= q[0]: got = q[1]
			for g in got: add(g, got[g] * float(Data.CREWS[crew].reserve))
		"writing": _quick = 24
		"bones", "statue": labour += SPARES[k] * n
	say("a vision of " + k)
func _promise(id: String) -> void:
	second = true; vow = Data.COVENANTS[id]; streams = int(vow.get("cost", {}).get("belt1", 1.0)); var l: Array = vow.get("fields", []); if l.is_empty(): return
	var sum := 0.0; for i in l: sum += share[i]
	for i in share.size(): share[i] = share[i] / sum if i in l else 0.0
## sabbath=1: they keep every seventh day. Five minutes in which nothing is made, dug, sold or paid out while fields, prices and builders go on,
## then faster machines until the next one. bless=1.05: with another blessing than the game's. free=1: as if the rest itself cost nothing.
var ass := false; var sabbath := false; var free := false; var bless := 1.0; const WEEK := 1440 * Data.SABBATH.every / 60; const REST := int(Data.SABBATH.rest / 60.0); const FIRST := int((Data.SABBATH.every - 1 + Data.SABBATH.clock - 0.30) * 24.0) + 1   ## minutes. A world begins at 0.30 of its first day
func _rests() -> bool: return sabbath and not free and t >= FIRST and (t - FIRST) % WEEK < REST
func _blessed() -> bool: return sabbath and t >= FIRST + REST and not _rests()
func _eat() -> void:
	var q := Fruit.draw(rng, eaten); if q.is_empty(): return
	eaten[q[0]] = eaten.get(q[0], 0) + 1; curses[q[1]] = Data.FRUIT.curse / 60.0; say("ate %s and %s" % q)
## The temple. What it wants goes there from the stores as long as no goal and no machine needs it, `CARRIED` of each good a minute: a quick stream or a chariot. Each
## good of each stage is a line of `LINES` machines' work, and they lay a piece of it before they build anything else. What pilgrims would leave in the stores is left, but the last of a good they bring themselves.
const CARRIED := 600.0; const LINES := 6
var temple := 0; var given_only := false; var stage := -1; var brought := {}; var led := {}; var graces: Array = []; var stood := []   ## stage: how many stand, -1 before the site. led: how far the line of each good is. stood: hours at which each stage was done
func _t(key: String) -> float:
	var k := 1.0; for i in maxi(stage, 0): var g: Dictionary = Data.TEMPLE.gifts[graces[i]]; if g.key == key: k += g.gain
	return k
## What the stage at work still lacks, no more at once than the stores have room for. It is made on purpose, and no hall makes something else of it.
func _site() -> Dictionary:
	var r := {}; if temple == 0 or given_only or stage < 0: return r
	var w := Data.temple_cost(stage, crew); for k in w: var q := minf(w[k] - brought.get(k, 0.0), cap() * 0.5); if q > 0.5: r[k] = q
	return r
func _temple() -> void:
	if temple == 0 or not techs.has("temple") or stage >= Data.TEMPLE.stages.size(): return
	if stage < 0:
		var it := Data.scaled(Data.BUILDINGS.temple.cost, f_("build_cost")); if not given_only and not afford(it, 0.0, keep): return
		if not given_only: pay(it)
		stage = 0; say("TEMPLE begun")
	var want: Dictionary = Data.temple_cost(stage, crew); var full := true; var laid := false
	for k: String in want:
		var q := minf(want[k] - brought.get(k, 0.0), CARRIED); if q <= 0.0: continue
		if not given_only:
			if led.get(k, 0) < LINES:
				full = false; if labour >= PLACE_MIN and not laid: labour -= PLACE_MIN; led[k] = led.get(k, 0) + 1; laid = true
				continue
			q = clampf(st.get(k, 0.0) - keep.get(k, 0) * 1.05 - (Data.TEMPLE.keep if q > Data.TEMPLE.keep else 0.0), 0.0, q); st[k] = st.get(k, 0.0) - q
		brought[k] = brought.get(k, 0.0) + q; full = full and brought[k] >= want[k] - 0.5
	if full: stage += 1; brought = {}; led = {}; stood.append(t / 60.0); say("TEMPLE %d %s, %s" % [stage, Data.TEMPLE.stages[stage - 1].name, graces[stage - 1]])
## Which way they live with the land (docs/GAME_DESIGN.md). alive: how much of it lives among their machines.
var land := ""; var alive := 0.0; var groves := 0; const L := Data.LAND; const TENDS := 12   ## machines one grove keeps green
const PRAYS := 5   ## and shrines, for `mixed`
func _tend() -> void:
	alive = minf(1.0, groves * float(TENDS) / maxi(1, _smokes())) if land == "dress" else 0.0
	if land not in ["dress", "mixed"] or not techs.has("groves") or groves * (TENDS if land == "dress" else PRAYS) >= (_smokes() if land == "dress" else shrines) or labour < PLACE_MIN: return
	var it := Data.scaled(Data.BUILDINGS.grove.cost, f_("build_cost")); if afford(it): pay(it); labour -= PLACE_MIN; groves += 1
func _farms(r: String) -> bool: return Data.RECIPES.has(r) and Data.BUILDINGS[Data.RECIPES[r].machine].kind == "grower"
func _smokes() -> int: return _sum(mach) - mach.keys().reduce(func(a, r): return a + (mach[r] if _farms(r) else 0), 0)
## Crops go by neither power nor faith nor haste. Whoever subdues the land has none of them, and no use for what they lead to.
const PLOTS := 10   ## of each kind and person who counts, for the markets take no more
func _green(r: String) -> bool: return Data.RECIPES.has(r) and Data.BUILDINGS[Data.RECIPES[r].machine].cat == "Farming"
const FARMING := ["fields", "vines", "flocks", "fishing", "seines"]
## The year goes by the days, 24 minutes each: fields rest in winter and bring double in autumn, bushes eat more, see `Data.SEASONS`.
func _year(key: String) -> float: return float(Data.SEASONS.rows[vow.get("season", Data.season_of(t / 24))].get(key, 1.0))
func _kind(r: String) -> String: return Data.BUILDINGS[Data.RECIPES[r].machine].get("year", "")
func _bears(r: String) -> float: return (_year("grow") if _kind(r) in ["crop", "hive"] else 1.0) * 0.85 * (Data.FARM.alone if r in ["wheat", "grape"] and mach.get("honey", 0) == 0 else 1.0) * (_eaten() if plagued == "locusts" else 1.0)
## Withered land makes machines faster, but thorns slow a stream here and there.
func _haste() -> float: return (1.0 + L.fast * f_("dry_gift") * (1.0 - alive)) * (1.0 - 0.04 * (1.0 - alive)) if land else 1.0
func _more() -> float: return 1.0 + L.more * alive if land else 1.0
func _flowers() -> float: return lerpf(1.0 - L.lily, 1.0 + L.lily, minf(1.0, groves) if land == "mixed" else alive) if land else 1.0
## The shrines whose pilgrims come. Where nobody heals the land, it withers with the manna that is taken from it, see `rest` in native/src/land.rs.
func _praying() -> float:
	var kept := float(shrines) if land == "dress" or land == "" else minf(shrines, groves * PRAYS) if land == "mixed" else 0.0
	return kept + (shrines - kept) * Land.house(smoothstep(-0.55, 0.05, 0.62 - pow(minf(ext / reserve, 1.0), 0.7) * 1.05)) / 10.0
## The plagues, one kind after the other. For three minutes everybody does nothing but answer it, and it pays nothing. `plagued`: which one it is right now.
## Frogs take longer for few people: 8 seconds of one of them each, running, and 20 to begin with. Measured by the way over the base of `Stage` and over squares of 120 to 240 m, four at once to the nearest water or edge.
## Lampstands are built once. Later darknesses put them out, and lighting seven again fits into the three minutes.
## Frogs stand on 14 to 38 streams wherever goods go, and there are fewer from minute to minute. A stream with one stops what hangs on it, `LINE` machines on average: measured between lines of
## one smelter each and a base where everything hangs together. The cloud is over 40 m of flowers at a time. `UNDER` of them is an estimate on
## the high side: in the base of `Stage` it is 6 of 18, side by side it could be 78.
const LINE := 3.3; const UNDER := 20.0
func _frogs() -> float: return minf(Data.PLAGUE.frogs.most, Data.PLAGUE.frogs.base + Data.PLAGUE.frogs.rank * level)
func _answer() -> int: return maxi(ANSWER, ceili((20.0 + 8.0 * _frogs() / n) / 60.0)) if plagued == "frogs" else ANSWER
func _still() -> float: return 1.0 - exp(-LINE * _frogs() * (1.0 - (_since + 0.5) / _answer()) / maxf(1.0, _sum(mach)))
func _eaten() -> float: return 1.0 - (1.0 - Data.PLAGUE.locusts.gives) * minf(1.0, UNDER / maxf(1.0, gen.get("turbine", 0) + gen.get("solar", 0) + mach.get("water", 0)))
const ANSWER := 3; var plagues := true; var plagued := ""; var _since := 0; var _nth := 0; var _lit := false; var _every := int((Data.PLAGUE.every.x + Data.PLAGUE.every.y) / 120.0);
func _plague() -> void:
	if not plagues or level < Data.PLAGUE.level: return
	_since += 1
	if plagued != "" and _since >= _answer(): say("PLAGUE " + plagued); plagued = ""; _since = 0; return
	if plagued != "" or _since < _every: return
	plagued = Data.PLAGUE.names.keys()[_nth % 4]; _nth += 1; _since = 0
	if plagued == "darkness" and not _lit: _lit = true; for k in Data.BUILDINGS.lampstand.cost: st[k] = maxf(0.0, st.get(k, 0.0) - Data.BUILDINGS.lampstand.cost[k] * Data.PLAGUE.darkness.stands)
func _init() -> void:
	var a := OS.get_cmdline_user_args(); verbose = "--verbose" in a
	for x in a: if x.is_valid_int(): crew = int(x)
	var c: Dictionary = Data.CREWS[crew].duplicate()
	for x in a: if x.begins_with("land="): land = x.get_slice("=", 1); c.name += ", " + {dress = "dressed", subdue = "subdued", mixed = "mixed"}[land]
	for x in a: if x.begins_with("covenant="): _promise(x.get_slice("=", 1)); c.name += ", " + vow.name
	for x in a: if "=" in x and x != "tiers=all" and not x.begins_with("land=") and not x.begins_with("covenant="): c[x.get_slice("=", 0)] = float(x.get_slice("=", 1))
	for k in c: if k in Data.MODS: vow = vow.duplicate(true); vow.get_or_add("mods", {})[k] = c[k]   # price=0.8: what if that were the covenant?
	n = c.players; cm = c.cost; reserve = Data.RESERVE * c.reserve
	st = {plate = 100.0 - Data.BUILDINGS.mast.cost.plate - Data.BUILDINGS.study.cost.plate, gear = 10.0 - Data.BUILDINGS.study.cost.gear}; for e in share: claims.append(claims.is_empty()); left.append(reserve * e)
	credits = c.get("gold", 0.0); storms = c.get("storms", 0.0) > 0.0
	for k in Data.GIANTS: gift[k] = c.get(k, INF) * 60.0   # leviathan=26: what if it is bought at 26 h? The bot itself is short of frames for it
	top = int(c.get("tiers", 4.0)); plagues = c.get("plagues", 1.0) > 0.0; visions = int(c.get("visions", 0.0)); caravan = c.get("caravan", 1.0) > 0.0; years = int(c.get("years", 1.0)); deaf = c.has("deaf"); _luck.seed = hash([years, int(n)]); _every = int(c.get("every", _every)); sabbath = c.has("sabbath"); free = c.has("free"); ships = c.get("ships", 0.0); bless = c.get("bless", Data.SABBATH.bless); houses = int(c.get("houses", 0.0)); raising = top > 1; fruit = c.has("fruit"); rng.seed = int(n) + 100 * int(c.get("fruit", 1.0) - 1.0); idle = c.has("idle"); callings = c.has("callings"); ass = c.has("ass"); temple = int(c.get("temple", 0.0)); given_only = c.has("gifts"); wonders = c.has("wonders")   # idle=1: the same, but they dig nothing. Compare with this, a giant changes what the bot keeps and sells
	graces = Data.TEMPLE.gifts.keys(); var dice := RandomNumberGenerator.new(); dice.seed = temple; for i in range(graces.size() - 1, 0, -1): var j := dice.randi() % (i + 1); var g: String = graces[i]; graces[i] = graces[j]; graces[j] = g
	while level + 1 < Data.PROPHECIES.size() and t < 60 * 150:
		if c.has("grow") and crew == 0 and t >= int(c.grow * 60.0): _grow(c.get("with", 2.0))
		_minute(); t += 1
	var h := t / 60.0
	if c.has("grow"): c.name += ", grown after %d h with %d" % [c.grow, c.get("with", 2.0)]
	print("%s%s: %.1f h, earned %s, harvesters %d, derricks %d, machines %d, techs %d/%d, longest wait between unlocks %d min (%s), in the first %d h %d min (%s)" % [c.name, (" with fruit" if fruit else "") + (" resting" if sabbath else "") + (" with ships" if ships > 0.0 else "") + (" with wonders" if wonders else "") + (" with callings" if callings else ""), h, Data.fmt(earned), harv, derr, _sum(mach), techs.size(), Data.TECHS.size(), worst_gap, gap_at, EARLY, early, early_at])
	var up := {}; var own := 0; var high := 0   ## own: miners, fires and halls. The refineries that stack up at the end are the rest
	for k in mach:
		var r := 0
		for t in tiers.get(k, {}): up[Tiers.rank(_type(k), t)] = up.get(Tiers.rank(_type(k), t), 0) + tiers[k][t]; r += tiers[k][t]
		if _type(k) in ["miner", "sandpump", "windtrap", "smelter", "assembler"]: own += mach[k]; high += r
	print("  raised: %d at II, %d at III, %d at IV of %d machines, %d %% of miners, fires and halls" % [up.get(2, 0), up.get(3, 0), up.get(4, 0), _sum(mach), 100 * high / maxi(1, own)])
	var long := 0; for l in stall: if stall[l] > stall.get(long, 0): long = l
	var each := ""; for l in stall: each += " %d:%d" % [l, stall[l]]
	print("  ranks waited %.1f h for goods, %.1f h for manna, longest for goods %d min (rank %d), minutes by rank:%s" % [goods_wait / 60.0, manna_wait / 60.0, stall.get(long, 0), long, each])
	var e0 := ext; var c0 := earned; for i in 60 * 10: t += 1; _minute()   # ten hours after the last rank
	var on := (ext - e0) / reserve; print("  after the last rank: %d %% more manna in 10 h, $%s an hour, %d verses of skill" % [roundi(on * 100.0), Data.fmt((earned - c0) / 10.0), psalms.get("skill", 0)])
	var s := "  ranks:"
	for i in range(1, Data.PROPHECIES.size()): s += " %d@%.1fh" % [i, rank_t.get(i, 999.0)]
	if ships > 0.0: s += ", gifts worth %s" % Data.fmt(gifts)
	print(s); if temple: print("  temple, %s: %s" % [", ".join(graces), " ".join(range(stood.size()).map(func(i): return "%d@%.1fh" % [i + 1, stood[i]]))])
	if verbose: for l in log: print("   ", l)
	var good: bool = level + 1 >= Data.PROPHECIES.size() and rank_t.get(1, 99) < 0.5 and rank_t.get(3, 99) < 4.0 and worst_gap <= 240 and (early <= EARLY_WAIT or second) and on > 0.1   # whoever makes a covenant has stayed already
	print("  BALANCE %s, %d min" % ["OK" if good else "FAIL", roundi(h * 60.0)]); quit(0 if good else 1)

## What `Sim.grow` does to it, and the second pair of hands.
func _grow(many: float) -> void:
	var k: float = Data.CREWS[1].reserve / Data.CREWS[0].reserve; crew = 1; n = many; cm = Data.CREWS[1].cost; reserve *= k; ext *= k; for i in left.size(): left[i] *= k
	say("GROWN, %d people" % int(many))
func _sum(d: Dictionary) -> int:
	var r := 0
	for k in d: r += d[k]
	return r
func _short() -> String:
	var r := ""
	for k in st: r += "%s:%d " % [k, st[k]]
	return r
func say(s: String) -> void: log.append("%6.2fh  L%d  $%s  %s" % [t / 60.0, level, Data.fmt(credits), s])
func unlock(s: String) -> void:
	if t - last_buy > early and last_buy < EARLY * 60.0: early = t - last_buy; early_at = "before %s at %.1fh" % [s, t / 60.0]
	if t - last_buy > worst_gap and level < 14: worst_gap = t - last_buy; gap_at = "before %s at %.1fh" % [s, t / 60.0]
	last_buy = t; say(s)
var racks := 0; var room := false
func cap() -> float: return (Data.BUILDINGS.shack.store + _eff("rack", "store") * Data.BUILDINGS.rack.store + _eff("silo", "store") * Data.BUILDINGS.silo.store) * maxf(1.0, cm) * f_("stores")
func add(k: String, v: float) -> float: var q := minf(v, cap() - st.get(k, 0.0)); st[k] = st.get(k, 0.0) + q; made[k] = made.get(k, 0.0) + q; return q
func has(k: String, v: float) -> bool: return st.get(k, 0.0) >= v
func afford(items: Dictionary, money := 0.0, keep := {}) -> bool:
	if credits < money: return false
	for k in items: if st.get(k, 0.0) + yard.get(k, 0.0) < items[k] + keep.get(k, 0): return false
	return true
func pay(items: Dictionary, money := 0.0) -> void:
	credits -= money
	for k in items:
		var q := minf(items[k], yard.get(k, 0.0)); if q > 0.0: yard[k] -= q
		st[k] = st.get(k, 0.0) - items[k] + q
## ships=1 (2: twice as fast as `Data.SHIPS` has it): friends of a finished world send gifts, always just what is short next and as much of it as comes ashore, see `Data.SHIPS`. More help than that nobody can get.
var ships := 0.0; var yard := {}; var heap := 0.0; var gifts := 0.0
## What they have to make themselves of what is needed next.
func _own(k: String) -> float: return maxf(0.0, keep.get(k, 0.0) - yard.get(k, 0.0))
func _gifts() -> void:
	if ships == 0.0 or not techs.has("ships"): return
	var rate_ := ships * Data.ashore(level, crew); heap = minf(heap + rate_, rate_ * Data.SHIPS.heap); var can := Harbour.useful(techs); var short_ := keep.duplicate(); for k in ["plate", "gear", "wire", "motor", "circuit", "glass"]: short_[k] = maxf(short_.get(k, 0.0), 150.0 * cm)
	for k: String in short_:
		if not k in can: continue
		var q := minf(short_[k] - st.get(k, 0.0) - yard.get(k, 0.0), heap / float(Data.ITEMS[k].value)); if q > 0.0: yard[k] = yard.get(k, 0.0) + q; heap -= q * float(Data.ITEMS[k].value); gifts += q * float(Data.ITEMS[k].value)
func sell(k: String, q: float) -> void:
	if q <= 0.0: return
	var d: float = Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market") * _thin(k); var g: float = glut.get(k, 0.0)
	var v: float = Data.ITEMS[k].value * f_("price") * (f_("scales") if k == "tooth" else 1.0) * _tide(k) * d * (exp(-g / d) - exp(-(g + q) / d)); credits += v; earned += v; glut[k] = g + q; st[k] -= q

## Fertile land, see `Data.FERTILE`. Modelled on the side of the shortest campaign: each field has a rich part and a rest, both as the
## map of a real world has them, the rich part is dug first, and a stronghold is broken the moment its charter is signed, so nothing is
## held. want: what a minute digs where the ground is 1. room: how much still fits.
func extract(want: float, room := INF) -> float:
	if rich.is_empty(): _land_up()
	for e in left.size():   # what grew back since the last time, to both parts alike
		rich[e] = clampf(rich[e] + maxf(0.0, left[e] - seen[e]) * part_rich[e], 0.0, minf(left[e], reserve * share[e] * part_rich[e])); seen[e] = left[e]
	var got := 0.0; var time := 1.0; want = maxf(want, 0.0)
	for poor in [false, true]:
		for e in left.size():
			var have: float = left[e] - rich[e] if poor else rich[e]
			if not claims[e] or have <= 0.0: continue
			# thin fields are slower to work
			var y: float = gives_rest[e] if poor else gives_rich[e]
			var q := minf(minf(want * time * y, have * 0.12 + 5.0), room - got); left[e] = maxf(0.0, left[e] - q); if not poor: rich[e] -= q
			seen[e] = left[e]; got += q; time -= q / maxf(want * y, 0.001)
			if time <= 0.001 or got >= room - 0.01: break
		if time <= 0.001 or got >= room - 0.01: break
	ext += got; return got

var part_rich := []; var gives_rich := []; var gives_rest := []; var rich := []; var seen := []
## The share of each field's manna that lies on rich ground, and how fast that and the rest are dug, from the world of seed 1.
func _land_up() -> void:
	var sp := SpiceField.new(Terrain.of(1), Data.RESERVE); var am := sp.nat.amounts(); var all := []; var of_rich := []; var sum_rich := []; var sum_rest := []
	for e in Data.ERGS.size(): all.append(0.0); of_rich.append(0.0); sum_rich.append(0.0); sum_rest.append(0.0)
	for k in am.size():
		if am[k] <= 0.0: continue
		var at := SpiceField.center(k); var e := sp.erg_at(at); var y := sp.rich_soil(at); all[e] += am[k]
		if Fertile.grade(y) == Data.FERTILE.grades.size() - 1: of_rich[e] += am[k]; sum_rich[e] += am[k] * y
		else: sum_rest[e] += am[k] * y
	for e in Data.ERGS.size():
		part_rich.append(of_rich[e] / all[e]); gives_rich.append(sum_rich[e] / of_rich[e] if of_rich[e] > 0.0 else 1.0); gives_rest.append(sum_rest[e] / (all[e] - of_rich[e]))
		rich.append(left[e] * part_rich[e]); seen.append(left[e])
	if verbose: for e in Data.ERGS.size(): say("field %s: %d %% rich at %.2f, the rest %.2f" % [Data.ERGS[e].name, roundi(part_rich[e] * 100.0), gives_rich[e], gives_rest[e]])

func rate() -> float:
	var hv: Dictionary = Data.HARVESTER[2 if techs.has("harvester3") else (1 if techs.has("harvester2") else 0)]
	var run: float = harv if techs.has("autopilot") else minf(harv, n) * 0.5 * 0.75 / 0.5   # driving is hands-on, but wastes no time
	if not techs.has("autopilot") and harv > 0: run *= 1.0 + (_gift("pilot", "dig") - 1.0) * minf(_have("pilot"), minf(harv, n)) / minf(harv, n)   # those that a pilot drives
	var duty := 0.5 * (1.0 if techs.has("carryall") else 0.85)
	var hand := Data.HAND_RATE * 60.0 * n * ((0.55 if harv == 0 else 0.05) if ass else (0.45 if harv == 0 else 0.04))   # what is left of it after walking home. 60 more in the pack are half as many ways
	return hand + Data.psalm(psalms, "harvest") * f_("digging") * (run * (HUNTED if vow.has("roam") else 1.0) * hv.rate * 60.0 * duty * f_("harvesters") + derr * 36.0 * (3.0 if techs.has("deep_drill") else 1.0) * 0.9 * minf(1.0, sat))

var sat := 1.0; var util := {}; var starved := {}
const SERVED := 0.04; var potters := 0   ## a potter's house: what its four servants lay, raise and carry is so much of a crew's own work. One stands by the factory, and two where the crew builds
func _minute() -> void:
	var rests := _rests(); if not rests: _plague()
	if not rests: for k in curses.keys(): curses[k] -= 1.0; if curses[k] < 0.0: curses.erase(k)
	for e in left.size(): left[e] = minf(reserve * share[e], left[e] + reserve * share[e] * 60.0 / Data.REGROW * f_("regrow") * (1.0 + (Data.STORM_GROW - 1.0) * _storms()))
	for k in glut: glut[k] *= exp(-60.0 / Data.MARKET_RECOVERY)
	var room: float = cap() * 1.5 - st.get("raw_spice", 0.0); if not rests: _work(room)
	if plagued == "": labour = minf(labour + n * pow(n, -0.15) * (FOCUS + (RAIDS - _fights() if level >= 3 else 0.0)) * (HUNTED if vow.has("roam") else 1.0) * (1.0 + 0.25 * (f_("pace") - 1.0)) * (1.0 + SERVED * potters) * (0.9 if curses.has("sweat") else 1.0), 12.0 * n)
	if not room and mach.get("plate", 0) > 1 and has("plate", 120.0): st.plate -= 45.0 + 8.0; room = true; labour -= PLACE_MIN; say("ROOM")   # a roof and a bunk, then shelves as they fill up
	if room and racks < 9 and has("plate", 60.0) and st.values().any(func(v): return v > cap() * 0.8) or room and racks < 9 and keep.values().any(func(v): return v > cap() * 0.7) and has("plate", 30.0): st.plate -= Data.BUILDINGS.rack.cost.plate; racks += 1; labour -= PLACE_MIN * 0.3
	if racks >= 9 and keep.values().any(func(v): return v > cap() * 0.7): trowel("rack")
	if not rests: _dream()
	_gifts(); _goals(); _wants(); _tend(); _offer(); _vision(); if not rests: _temple()
	_expand(); _raise(); _give(); if not rests: _market()
	var f := ext / reserve
	while level + 1 < Data.PROPHECIES.size() and f >= Data.PROPHECIES[level + 1].pct - 0.000001 and _owed().is_empty() and not _friendless(): level += 1; given = {}; rank_t[level] = t / 60.0; unlock("RANK " + Data.PROPHECIES[level].title); if fruit: _eat()
	if level + 1 < Data.PROPHECIES.size() and not Data.offer(level + 1, crew).is_empty():
		if _owed().is_empty(): manna_wait += 1
		elif f >= Data.PROPHECIES[level + 1].pct: goods_wait += 1; stall[level + 1] = stall.get(level + 1, 0) + 1
	# contracts and raid salvage
	if t % 25 == 0 and level >= 3 and not rests: var b := (3.0 + level * 1.7) * (18.0 + level * level * 14.0) * 0.8 * lerpf(1.0, cm, 0.5) * _beside(); credits += b; earned += b
## What digs and makes for a minute. room: for manna that still fits.
func _work(room: float) -> void:
	var got := extract(rate(), maxf(room, 0.0)); st["raw_spice"] = st.get("raw_spice", 0.0) + got
	for k in Data.GIANTS:
		var d: Dictionary = Data.GIANTS[k]; if t >= gift[k] and not big.has(k) and credits >= d.price * cm: credits -= (d.price + (0.0 if techs.has(k) else float(Data.TECHS[k].cost))) * cm; techs[k] = true; big[k] = t; say(k)
		if not big.has(k): continue
		if idle: pass
		else:   # half its time it is in the air or unloading. What the stores cannot take goes off-planet
			var k2 := "refined" if d.refines else "raw_spice"; var per := 3.0 if d.refines else 1.0; var dug := extract(d.rate * Data.psalm(psalms, "harvest") * f_("digging") * f_("harvesters") * 60.0 * (0.5 if d.refines else 0.55)) / per; var kept := add(k2, dug); if d.refines: add("residue", dug)
			credits += (dug - kept) * d.bulk * cm * f_("price"); earned += (dug - kept) * d.bulk * cm * f_("price")
		if t - big[k] > 240 and d.bite >= 1.0: big.erase(k); say("lost the " + k)   # now and then an old worm gets it
	if mach.get("ore_fe", 0) == 0: add("ore_fe", 22.0 * n)
	# power
	var wind: float = _eaten() if plagued == "locusts" else 1.0; var sun := 0.0 if plagued == "darkness" else wind; var wet := 0.0 if plagued == "blood" else wind
	var g: float = float(Data.BUILDINGS.shack.power) + _eff("turbine", "power") * 24.0 * (1.0 + 0.8 * _storms()) * _flowers() * wind + _eff("solar", "power") * 22.0 * _sun() * _year("sun") * sun; var d := derr * 12.0 + harv * 2.0 - (Data.PLAGUE.darkness.stands * float(Data.BUILDINGS.lampstand.power) if _lit else 0.0)
	for r in mach: d += _eff(r, "power") * -float(Data.BUILDINGS[{"ore_fe": "miner", "ore_cu": "miner", "sand": "sandpump", "water": "windtrap"}.get(r, Data.RECIPES[r].machine if Data.RECIPES.has(r) else "miner")].power)
	d *= f_("draw")
	for q in [["generator", "fuel", 12.0, 160.0], ["reactor", "canned", 6.0, 900.0]]:
		var eats: float = q[2] * (_year("fuel") if q[0] == "generator" else 1.0); var u: float = minf(gen.get(q[0], 0), st.get(q[1], 0.0) / eats); g += u * q[3] * _eff(q[0], "power") / maxf(1.0, gen.get(q[0], 0)); st[q[1]] = st.get(q[1], 0.0) - u * eats * clampf(d / maxf(g, 1.0), 0.2, 1.0)
	sat = clampf(g / maxf(d, 1.0), 0.12, 1.0); var boost := sat * (1.0 + minf(0.5, _praying() * 0.05)) * Data.psalm(psalms, "labour") * 0.85 * f_("machines") * (bless if _blessed() else 1.0) * (Data.VISIONS.writing.fast if _quick > 0 else 1.0)
	boost *= _haste() * (1.0 - _still() if plagued == "frogs" else 1.0)
	for r in ["ore_fe", "ore_cu", "sand", "water"]: add(r, _eff(r, "rate") * {"ore_fe": 60.0, "ore_cu": 60.0, "sand": 60.0, "water": 40.0 * _flowers() * wet}[r] * boost)
	starved = {}
	var protect := {}   # things the current goal is short of, and what they are made from
	for k in keep:
		if st.get(k, 0.0) < _own(k):
			protect[k] = keep[k]
			if Data.RECIPES.has(k): for i in Data.RECIPES[k].input: if i in ["residue", "steel", "refined", "bile", "circuit", "gear", "motor", "brass", "goldwork", "core", "essence"]: protect[i] = maxf(protect.get(i, 0.0), 1.0)
	var site := _site(); for k in site: protect[k] = protect.get(k, 0.0) + site[k]
	if sat < 0.9 and big.size() > 0: protect.fuel = 1500.0; protect.residue = 600.0   # short of power, fuel comes before steel
	for r in ["ore_fe", "ore_cu", "sand", "water"]: util[r] = 1.0
	var order: Array = ["refined"] + Data.RECIPES.keys().filter(func(r): return r != "refined" and r not in FITTINGS); var at := order.find("steel") + 1
	for r in ["frame", "motor"].filter(func(r): return keep.has(r) and not _owed().has(r) or r == "motor" and want_of.get(r, 0.0) > st.get(r, 0.0)) + FITTINGS: order.erase(r); order.insert(at, r); at += 1   # what is saved up for, then what raises and is offered, gets the steel before the rest
	var asks := {}   # residue is shared out by who asks for how much, like a splitter does, so nobody takes it all
	for r in order: if mach.get(r, 0) and Data.RECIPES[r].input.has("residue") and st.get(r, 0.0) < cap() * 0.95: asks[r] = _eff(r, "rate") * 60.0 / Data.RECIPES[r].time * boost * Data.RECIPES[r].input.residue
	for r in order:
		var m: int = mach.get(r, 0); if m == 0: util[r] = 1.0; continue
		var rc: Dictionary = Data.RECIPES[r]; var q: float = _eff(r, "rate") * 60.0 / rc.time * (_bears(r) if _farms(r) else boost); var want := q; if plagued == "blood" and rc.input.has("water"): q = 0.0
		for k in rc.input:
			var a: float = maxf(0.0, st.get(k, 0.0) - (150.0 if k in ["plate", "wire", "gear", "steel", "glass", "circuit"] and (r != "gear" or st.get("gear", 0.0) > 600.0) else 0.0)) / rc.input[k]   # keep parts back for building
			if k == "residue" and asks.has(r) and want_of.get(r, 0.0) <= st.get(r, 0.0): var all: float = asks.values().reduce(func(x, y): return x + y, 0.0); a = minf(a, a * asks[r] / all); asks.erase(r)
			if a < want * 0.9: starved[k] = maxf(starved.get(k, 0.0), 1.0 - a / want)
			q = minf(q, a)
		for k in rc.input: if protect.has(k) and not protect.has(r) and k != r: q = minf(q, maxf(0.0, st.get(k, 0.0) - protect[k] * 1.05) / rc.input[k])
		util[r] = q / want if want > 0.0 else 0.0   # in winter nobody lays out another field
		if r in FITTINGS: q = minf(q, maxf(0.0, want_of.get(r, 0.0) - st.get(r, 0.0)))
		for k in rc.output: if k != "residue": q = minf(q, cap() * (1.0 if not rc.input.has("residue") or st.get("residue", 0.0) > cap() * 0.2 else maxf(0.25, keep.get(r, 0) * 1.2 / cap())) - st.get(k, 0.0))
		q = maxf(q, 0.0)
		for k in rc.input: st[k] -= q * rc.input[k]
		for k in rc.output: add(k, q * rc.output[k] * ((_year("harvest") if _kind(r) == "crop" else 1.0) if _farms(r) else _more()))
	if verbose and t % 60 == 0: say("OWED %s want %s" % [_owed(), want_of]); say("FIT %s %s %s made %d" % [tiers.get("cunning", {}), tiers.get("goldwork", {}), tiers.get("brass", {}), made.get("cunning", 0.0)]); say("GOAL %s $%.0f boost %.2f starved %s util %s" % [keep, keep_money, boost, starved, util]); say("raw/min %.0f sat %.2f mach %s gen %s st %s" % [rate(), sat, mach, gen, _short()])

## Some ranks ask for a friend among the houses (part `offering`). Whoever has filled no contracts for it (`houses`) saves up once the manna is there, and gives one house
## gift after gift until it thinks that much of them, from 0 on: what fades and what was done to it is not in the model.
var courted := 0   ## the highest rank for which that was done
func _friendless() -> bool: return houses <= 0 and level + 1 < Data.PROPHECIES.size() and Data.PROPHECIES[level + 1].has("bond") and courted <= level

var keep := {}; var keep_money := 0.0
func _goals() -> void:
	keep = {}; keep_money = 0.0
	if _friendless() and ext / reserve >= Data.PROPHECIES[level + 1].pct - 0.000001:
		var gifts_ := 0.0; for i in ceili(Data.BONDS.levels[Data.PROPHECIES[level + 1].bond] / Data.BONDS.gift): gifts_ += Wrath.price_at(level, cm, i)
		if credits < gifts_: keep_money = gifts_; return
		credits -= gifts_; courted = level + 1; say("gifts to a house, %s talents" % Data.fmt(gifts_))
	for e in claims.size():
		if not claims[e] and share[e] > 0.0 and level >= Data.ERGS[e].level:
			var avail := 0.0
			for i in left.size(): if claims[i]: avail += left[i]
			var c: float = Data.ERGS[e].charter * cm
			if credits >= c: credits -= c; claims[e] = true; unlock("charter " + Data.ERGS[e].name)
			elif avail < reserve * 0.05: keep_money = c; return
			break
	# buy the first affordable tech from cheapest to dearest, save up for the cheapest one that is not
	var ids := []
	for id in Data.TECHS: if not techs.has(id) and not (id.right(1).is_valid_int() and id.left(-1) in ["veins", "works", "grow", "watch", "fire"] and int(id.right(1)) > top) and (id != "groves" or land in ["dress", "mixed"]) and (id != "boat" and id not in FARMING or land != "subdue") and (id != "temple" or temple > 0) and (id != "ships" or ships > 0.0) and level >= Data.TECHS[id].level: ids.append(id)
	ids.sort_custom(func(x, y): return _weight(x) < _weight(y))
	var song := ""; for id in Data.PSALMS: if level >= Data.PSALMS[id].level and id != "skill" and (song == "" or Data.psalm_cost(id, psalms.get(id, 0), crew) < Data.psalm_cost(song, psalms.get(song, 0), crew)): song = id
	# Skill is worth it once much is raised, and then even if it is a little dearer than the cheapest
	if raising and level >= Data.PSALMS.skill.level and techs.has("logic") and _raised() >= 30 and (song == "" or Data.psalm_cost("skill", psalms.get("skill", 0), crew) < Data.psalm_cost(song, psalms.get(song, 0), crew) * 1.5): song = "skill"
	if song != "":
		var c := Data.psalm_cost(song, psalms.get(song, 0), crew); var it := Data.psalm_items(song, psalms.get(song, 0), crew)
		if (ids.is_empty() or c <= _weight(ids[0]) * cm * 0.6 or credits > c * 4.0) and afford(it, c): pay(it, c); psalms[song] = psalms.get(song, 0) + 1; unlock("psalm %s %d" % [song, psalms[song]]); return
		if ids.is_empty() or c <= _weight(ids[0]) * cm * 0.6: keep = it; keep_money = c
	for id in ids:
		var it := {}
		for k in Data.TECHS[id].items: it[k] = ceil(Data.TECHS[id].items[k] * lerpf(1.0, cm, 0.6))
		var c: float = Data.TECHS[id].cost * cm * f_("research") * _gift("scribe", "learn"); if afford(it, c): pay(it, c); techs[id] = true; unlock("tech " + id); return
		if keep.is_empty(): keep = it; keep_money = c
		else: for k in it: if not keep.has(k): keep[k] = it[k]
func _weight(id: String) -> float: return Data.TECHS[id].cost * (0.4 if id in ["harvester2", "harvester3", "deep_drill"] else 1.0) * (1.6 if id in ["blade2", "blade3", "catapult", "hooks", "thopter", "dove", "eagle", "shield", "barracks", "repair", "harpoons"] else 1.0)   # manna is what the ranks ask for, so what digs more is bought early

func ok_tech(id: String) -> bool: return id == "" or techs.has(id)
func build(type: String, key: String, into: Dictionary) -> bool:
	var def: Dictionary = Data.BUILDINGS[type]; if def.has("tech") and not techs.has(def.tech): return false
	var it: Dictionary = def.cost.duplicate(); it["plate"] = it.get("plate", 0) + 6 * streams; it = Data.scaled(it, f_("build_cost"))
	if labour < PLACE_MIN: return false
	if not afford(it) and (techs.is_empty() or mach.get("plate", 0) == 0 or credits > 200000.0 * cm): # early on people top up at the hub, and later whoever is rich and out of something
		for k in it: 
			var miss: float = it[k] - st.get(k, 0.0); var c: float = Data.ITEMS[k].value * Data.BUY_MARKUP * miss
			if miss > 0.0 and k in Data.BUYABLE and credits - c > 0.0: credits -= c; st[k] = it[k]
	if not afford(it): return false
	pay(it); labour -= PLACE_MIN; into[key] = into.get(key, 0) + 1; return true
func machine_of(r: String) -> String: return {"ore_fe": "miner", "ore_cu": "miner", "sand": "sandpump", "water": "windtrap"}.get(r, Data.RECIPES[r].machine if Data.RECIPES.has(r) else "")

func _expand() -> void:
	for step in 6:
		if labour < PLACE_MIN: return
		if techs.has("harvester") and harv < int(Data.CREWS[crew].fleet) and (harv < n or techs.has("autopilot")) and st.get("raw_spice", 0.0) < cap() * 0.7:
			var c := Data.harvester_price(harv, crew) * cm; var it := Data.HARVESTER_COST.duplicate(); it.plate += Data.BUILDINGS.pad.cost.plate + 10 * streams; it.gear += Data.BUILDINGS.pad.cost.gear + 2 * streams   # a pad and its belts
			if harv == 0: for k in Data.BUILDINGS.garage.cost: it[k] += Data.BUILDINGS.garage.cost[k]
			if c < maxf(400.0 * cm, credits * 0.5) and afford(it, c): pay(it, c); harv += 1; labour -= PLACE_MIN * 2.0; say("harvester %d" % harv); continue
		var one := ""; for k in Data.GIANTS: if one == "" and not big.has(k) and techs.has(k) and afford(Data.GIANTS[k].cost, Data.GIANTS[k].price * cm): one = k
		if one != "": pay(Data.GIANTS[one].cost, Data.GIANTS[one].price * cm); big[one] = t; say(one); continue
		if silos > 0 and keep.values().any(func(v): return v > cap() * 0.7) and trowel("silo"): continue
		if sat < 0.95:
			if ["reactor", "generator", "solar", "turbine"].any(func(k): return trowel(k)): continue
			if techs.has("reactor") and st.get("canned", 0.0) > (gen.get("reactor", 0) + 1) * 6.0 * 5.0 and build("reactor", "reactor", gen): continue
			if techs.has("fuel") and st.get("fuel", 0.0) > maxf(60.0, (gen.get("generator", 0) + 1) * 12.0 * 5.0) and build("generator", "generator", gen): continue
			if techs.has("solar") and st.get("glass", 0.0) > 100 and st.get("circuit", 0.0) > 30 and build("solar", "solar", gen): continue
			if build("turbine", "turbine", gen): continue
		if techs.has("servants") and potters < 3 and build("potter", "x", {}): potters += 1; say("potter's house %d" % potters); continue
		var want := ""; var worst := 1e9
		for r in ["ore_fe", "ore_cu", "sand", "water"] + Data.RECIPES.keys():
			var tech: String = Data.RECIPES[r].get("tech", "") if Data.RECIPES.has(r) else {"sand": "glasswork", "water": "windtraps"}.get(r, ""); if tech != "" and not techs.has(tech): continue
			var d: Dictionary = Data.BUILDINGS[machine_of(r)]; if d.has("tech") and not techs.has(d.tech): continue
			var m: int = mach.get(r, 0); var full: float = st.get(r, 0.0) / cap(); var fed := 1.0
			if Data.RECIPES.has(r): for k in Data.RECIPES[r].input: if st.get(k, 0.0) < Data.RECIPES[r].input[k] * 6: fed = 0.0; starved[k] = maxf(starved.get(k, 0.0), 0.3) if m == 0 else starved.get(k, 0.0)
			var need: float = maxf(st.get(r, 0.0) / maxf(_own(r) * 1.1, 1.0), 0.0)
			if (m > 0 and util.get(r, 1.0) < 0.8) or (m == 0 and fed == 0.0): continue
			var slow := Data.RECIPES.has(r) and want_of.has(r) and _slow(r)
			if r in FITTINGS and not slow: continue
			if full > 0.3 and need > 1.0 and not starved.has(r) and not slow: continue
			if r == "refined" and st.get("raw_spice", 0.0) < 200.0: continue
			if _green(r) and need > 1.0 and st.get("plate", 0.0) < 300.0: continue   # nobody lays out a field while the smelters starve
			var limit := int((PLOTS if _green(r) else {"ore_fe": 40, "ore_cu": 30}.get(r, 60)) * cm)
			if m >= limit and _next(r).is_empty(): continue
			var s: float = full + m * 0.04 - (0.6 if keep.has(r) and need < 1.0 else 0.0) - (0.5 if m == 0 else 0.0) - starved.get(r, 0.0) * 0.7 - (0.8 if slow else 0.0); if s < worst: worst = s; want = r
		if want != "" and (trowel(want) or mach.get(want, 0) < int((PLOTS if _green(want) else {"ore_fe": 40, "ore_cu": 30}.get(want, 60)) * cm) and build(machine_of(want), want, mach)): continue
		if st.get("raw_spice", 0.0) > cap() * 0.5 and st.get("refined", 0.0) < cap() * 0.8 and (trowel("refined") or build("refinery", "refined", mach)): continue
		if techs.has("derricks") and derr < 40 * cm and st.get("raw_spice", 0.0) < cap() * 0.5 and build("derrick", "x", {}): derr += 1; continue
		if techs.has("silos") and silos < 3 + level and build("silo", "x", {}): silos += 1; continue
		if techs.has("shrines") and shrines < 10 and build("shrine", "x", {}): shrines += 1; continue
		return

## Every ten minutes from their rank on somebody takes the merchants a sample. caravan=0: nobody ever does.
const TRIP := 3.0; const TRIPS := 10   ## minutes one takes, there and back, and from one to the next
var caravan := true; var _due := 0; var _last := ""
func _worth(k: String) -> float: return Data.ITEMS[k].value * f_("price") * (f_("scales") if k == "tooth" else 1.0)
func _deep(k: String) -> float: return Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market") * _thin(k)
func _trip() -> void:
	if not caravan or level < Data.CARAVAN.level or t < _due or labour < TRIP: return
	var now := func(k): return _worth(k) * _tide(k) * exp(-glut.get(k, 0.0) / _deep(k))
	var most := func(q): return _worth(q) * minf(1.0, _tide(q))
	var k := Caravan.pick(st, _last, most, now, cm, int(n)); if k == "": return
	var p: float = now.call(k); glut[k] = glut.get(k, 0.0) - _deep(k) * log(Caravan.lifted(p, most.call(k), cm, int(n)) / p); st[k] -= Data.CARAVAN.sample; _last = k; _due = t + TRIPS; labour -= TRIP

## They read every dream aright: from that night on they keep the two goods, as far as the stores hold them, and sell them in the lean years.
## SLEEP: minutes from when a dream may come until somebody wakes from it.
const SLEEP := 10; var years := 1; var deaf := false; var _phase := ""; var _left := -1.0; var _goods := []; var _luck := RandomNumberGenerator.new()
func _tide(k: String) -> float: return Years.times(_phase) if k in _goods else 1.0
func _thin(k: String) -> float: return Years.buys(int(n)) if _phase == "lean" and k in _goods else 1.0
func _pour(k: float) -> void: for g in _goods: glut[g] = glut.get(g, 0.0) * k
func _dream() -> void:
	const Y := Data.YEARS
	if years == 0 or level < Y.level: return
	if _left < 0.0: _left = _luck.randf_range(Y.first.x, Y.first.y) / 60.0 + SLEEP
	_left -= 1.0; if _left > 0.0: return
	match _phase:
		"":
			var l := Data.ITEMS.keys().filter(func(k): return Verses.DREAMS.has(k) and made.get(k, 0.0) >= Y.made); var fresh := l.filter(func(k): return not k in _goods); if fresh.size() >= Y.goods: l = fresh
			if l.size() < Y.goods: _left = 1.0; return
			_goods = []; for i in Y.goods: _goods.append(l.pop_at(_luck.randi() % l.size()))
			_phase = "told"; _left = Y.soon / 60.0; say("DREAM %s" % [_goods])
		"told": _phase = "fat"; _left = Y.seven / 60.0
		"fat": _phase = "lean"; _pour(Years.buys(int(n))); _left = Y.seven / 60.0; say("FAMINE %s, have %s" % [_goods, _goods.map(func(k): return int(st.get(k, 0.0)))])
		"lean": _phase = ""; _pour(1.0 / Years.buys(int(n))); _left = _luck.randf_range(Y.rest.x, Y.rest.y) / 60.0 + SLEEP

func _market() -> void:
	_trip()
	var budget := {}; var lift: float = (240.0 * (1 + level / 3)) if techs.has("orbital") else 160.0 * minf(n, 3.0)
	var ks := st.keys(); ks.sort_custom(func(a, b): return Data.ITEMS[a].value * _tide(a) > Data.ITEMS[b].value * _tide(b))
	for k in ks:
		if lift <= 0.0: break
		var lean: bool = _phase == "lean" and k in _goods and not deaf; if not deaf and k in _goods and _phase in ["told", "fat"]: continue
		if k in ["ore_fe", "ore_cu", "sand", "water", "residue"]: if st[k] < cap() * 0.95: continue
		var hold: float = _own(k) * 1.05 + minf(cap() * 0.12, 160.0)
		if k == "raw_spice": hold = 0.0 if not techs.has("refining") else (400.0 if mach.get("refined", 0) == 0 else cap() * 0.4)
		if k in ["plate", "gear", "wire", "fuel"]: hold += cap() * 0.2
		if lean: hold = keep.get(k, 0) * 1.05
		var d: float = Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market") * _thin(k); var room: float = d * (1.1 + (log(Data.YEARS.lean) if lean else 0.0)) - glut.get(k, 0.0)   # do not dump below a third of the price
		if k == "refined" and st[k] > cap() * 0.85 and (big.size() > 0 or want_of.get("residue", 0.0) > st.get("residue", 0.0)): room = INF   # full stores stop the digging and give no residue, so it goes for what it fetches
		var q := minf(minf(st[k] - hold, room), lift); if q > 0.0: sell(k, q); lift -= q
