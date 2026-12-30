extends SceneTree
## Plays a whole campaign against scripts/data.gd with a greedy but human-paced bot, one minute at
## a time. godot --headless --path . -s tests/balance_sim.gd -- [crew 0-2] [--verbose] [fruit=1] [sabbath=1]
## land=dress: they plant olive groves among their machines, land=subdue: they let the land wither,
## ass=1: everybody has a beast that carries for them, from the first minute on.
## land=mixed: groves only where shrines, lilies and wind flowers stand, smoke at the smelters. Goes with everything else.
## covenant=ear: the second garden of a crew that promised this, see `Data.COVENANTS`. Goes with reserve=1.7 for one person and reserve=3.4 for four.
## gold=38000: talents they begin with. storms=1: with whirlwinds, which are left out otherwise.
## caravan=0: nobody goes to the merchants. plagues=0: no plagues, to compare with. every=80: what if one came every 80 minutes?
## It is a model, not a playtest: it knows build times, travel, breaks for raids and imperfect play.

## tiers=1: they raise machines where they stand. writs=1: second recipes from strongholds and keeps. gifts=1: what captains leave for the works.
## arms=1: everybody's weapons and imbuements are made. strife=1: all four. None of it is in the game yet: the numbers are the constants PROPOSED_ below.
## rules=1: no campaign, only the arithmetic: is a higher tier dearer for the same work, and is each writing good for something but not for everything?
## writ=3: only the third of the writings. raise=0.1: share of placing that raising takes. learn=2: lessons at twice the price. teach=0: writings and gifts cost no talents. goods=2: tiers for twice the goods. away=0: strongholds and keeps cost no time.
## pay=1.25 war=0.8 giving=0.05 truce=1: what the houses may become. Contracts by a quarter better, a fifth fewer raids, a twentieth of the income for gifts, three hours of peace with a house whose captain fell.

const PLACE_MIN := 1.1       ## minutes of one person's time per machine incl. belts, power, walking
const FOCUS := 0.54           ## share of time spent building; the rest is raids, worms, looking at sunsets
const EARLY := 8; const EARLY_WAIT := 60
const MIN_HOURS := 30.0
const MAX_HOURS := 75.0; const MAX_SECOND := 90.0   ## a second garden is larger

var crew := 0; var n := 1.0; var cm := 1.0
var st := {}; var credits := 0.0; var glut := {}; var techs := {}; var psalms := {}; var level := 0; var claims := []; var left := []
var mach := {}; var harv := 0; var big := {}; var gift := {}; var idle := false; var derr := 0; var gen := {}; var silos := 0; var shrines := 0; var labour := 0.0; var t := 0; var ext := 0.0; var reserve := 0.0
var log := []; var verbose := false; var rank_t := {}; var earned := 0.0; var made := {}; var last_buy := 0; var worst_gap := 0; var gap_at := ""; var early := 0; var early_at := ""   ## early: the longest wait in the first EARLY hours, when people decide whether to stay

## fruit=1: at every rank somebody eats at once what the tree bears, fruit=2, 3 .. in another order. The gift stays, the curse runs for 20 of its minutes.
var fruit := false; var eaten := {}; var curses := {}; var rng := RandomNumberGenerator.new()
func f_(key: String) -> float: return Fruit.of(eaten, curses, key) * _v(key)
## What was promised. Everything is taken from `Data.COVENANTS`, so a number changed there is played here. Chariots and what it feels like to be
## hunted from the first day on are not in it.
var second := false; var vow := {}; var share: Array = Data.ERGS.map(func(e): return float(e.share)); var streams := 1   ## second: a covenant was made, vow: its row, and what is tried in its place. share: of all the manna, by field. streams: what one costs, in those of other gardens
func _v(key: String) -> float: return float(vow.get("mods", {}).get(key, 1.0))
const HUNTED := 0.98   ## of their time is left where old serpents roam
const PAY := 0.8; const PAYDAY := 25   ## contracts and salvage: how much of what is asked for they fill, and minutes from one time to the next
const RAIDS := 0.14; const SALVAGE := 0.5   ## share of their time that raids and parties take from rank 3 on: 2 to 3 minutes of 30 at the walls, some four parties an hour out in the fields, and the way there and back. And what they leave of the income beside the market, the rest are contracts
## How much of today's raids there is: 1, and 0 under a covenant of peace. A captain's house keeps still for `TRUCE` minutes, that is a quarter of them.
const TRUCE := 180; var war := 1.0; var paid := 1.0; var giving := 0.0; var truce := false; var still := []
func _war() -> float: return 0.0 if _peace() else war * (1.0 - 0.25 * still.filter(func(at): return t < at + TRUCE).size() if truce else 1.0)
func _peace() -> bool: return _v("raids") == 0.0
## Half of the first day is light. Sunflowers follow it, and the whirlwinds, if they are played: how much they blow, and what they do to fields, wind flowers and sunflowers.
func _sun() -> float: var k := _v("day"); return 2.0 * k / (1.0 + k) * (1.0 - 0.7 * _storms())
var storms := false; func _storms() -> float: return 130.0 / 1430.0 * _v("storm") if storms else 0.0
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
## Which way they live with the land (docs/GAME_DESIGN.md). alive: how much of it lives among their machines.
var land := ""; var alive := 0.0; var groves := 0; const L := Data.LAND; const TENDS := 12   ## machines one grove keeps green
const PRAYS := 5   ## and shrines, for `mixed`
func _tend() -> void:
	alive = minf(1.0, groves * float(TENDS) / maxi(1, _sum(mach))) if land == "dress" else 0.0
	if land not in ["dress", "mixed"] or not techs.has("groves") or groves * (TENDS if land == "dress" else PRAYS) >= (_sum(mach) if land == "dress" else shrines) or labour < PLACE_MIN: return
	var it := Data.scaled(Data.BUILDINGS.grove.cost, f_("build_cost")); if afford(it): pay(it); labour -= PLACE_MIN; groves += 1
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
	for x in a: if "=" in x and not x.begins_with("land=") and not x.begins_with("covenant="): c[x.get_slice("=", 0)] = float(x.get_slice("=", 1))
	for k in c: if k in Data.MODS: vow = vow.duplicate(true); vow.get_or_add("mods", {})[k] = c[k]   # price=0.8: what if that were the covenant?
	n = c.players; cm = c.cost; reserve = Data.RESERVE * c.reserve
	st = {plate = 100.0 - Data.BUILDINGS.mast.cost.plate - Data.BUILDINGS.study.cost.plate, gear = 10.0 - Data.BUILDINGS.study.cost.gear}; for e in share: claims.append(claims.is_empty()); left.append(reserve * e)
	credits = c.get("gold", 0.0); storms = c.get("storms", 0.0) > 0.0
	for k in Data.GIANTS: gift[k] = c.get(k, INF) * 60.0   # leviathan=26: what if it is bought at 26 h? The bot itself is short of frames for it
	plagues = c.get("plagues", 1.0) > 0.0; caravan = c.get("caravan", 1.0) > 0.0; _every = int(c.get("every", _every)); sabbath = c.has("sabbath"); free = c.has("free"); bless = c.get("bless", Data.SABBATH.bless); fruit = c.has("fruit"); rng.seed = int(n) + 100 * int(c.get("fruit", 1.0) - 1.0); idle = c.has("idle"); ass = c.has("ass")   # idle=1: the same, but they dig nothing. Compare with this, a giant changes what the bot keeps and sells
	_strife(c)
	if c.has("rules"): quit(0 if _fair() else 1); return
	while ext < reserve - 1.0 and t < 60 * 150: _minute(); t += 1
	var h := t / 60.0
	print("%s%s: %.1f h, earned %s, harvesters %d, derricks %d, machines %d, techs %d/%d, longest wait between unlocks %d min (%s), in the first %d h %d min (%s)" % [c.name, (" with fruit" if fruit else "") + (" resting" if sabbath else ""), h, Data.fmt(earned), harv, derr, _sum(mach), techs.size(), T.size(), worst_gap, gap_at, EARLY, early, early_at])
	var e0 := ext; var c0 := earned; for i in 60 * 10: t += 1; _minute()   # ten hours after the last rank
	var on := (ext - e0) / reserve; print("  after the last rank: %d %% more manna in 10 h, $%s an hour" % [roundi(on * 100.0), Data.fmt((earned - c0) / 10.0)])
	if tiers or writs or gifts or arms: print("  strife: %s" % _told())
	var s := "  ranks:"
	for i in range(1, Data.PROPHECIES.size()): s += " %d@%.1fh" % [i, rank_t.get(i, 999.0)]
	print(s); if verbose: for l in log: print("   ", l)
	var good: bool = h >= MIN_HOURS and h <= (MAX_SECOND if second else MAX_HOURS) and rank_t.get(1, 99) < 0.5 and rank_t.get(3, 99) < 4.0 and worst_gap <= 240 and (early <= EARLY_WAIT or second) and on > 0.1   # whoever makes a covenant has stayed already
	print("  BALANCE %s, %d min" % ["OK" if good else "FAIL", roundi(h * 60.0)]); quit(0 if good else 1)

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
var og: float = PROPOSED_GIFTS.og.stores; var wider := 0.0   ## what tiers and the gift of Og add to the stores
func cap() -> float: return (Data.BUILDINGS.shack.store + racks * Data.BUILDINGS.rack.store + silos * Data.BUILDINGS.silo.store + wider) * maxf(1.0, cm) * f_("stores")
func add(k: String, v: float) -> float: var q := minf(v, cap() - st.get(k, 0.0)); st[k] = st.get(k, 0.0) + q; made[k] = made.get(k, 0.0) + q; return q
func has(k: String, v: float) -> bool: return st.get(k, 0.0) >= v
func afford(items: Dictionary, money := 0.0, keep := {}) -> bool:
	if credits < money: return false
	for k in items: if st.get(k, 0.0) < items[k] + keep.get(k, 0): return false
	return true
func pay(items: Dictionary, money := 0.0) -> void:
	credits -= money
	for k in items: st[k] -= items[k]
func sell(k: String, q: float) -> void:
	if q <= 0.0: return
	var d: float = Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market"); var g: float = glut.get(k, 0.0)
	var v: float = Data.ITEMS[k].value * f_("price") * (f_("scales") if k == "tooth" else 1.0) * d * (exp(-g / d) - exp(-(g + q) / d)); credits += v; earned += v; glut[k] = g + q; st[k] -= q

func extract(want: float) -> float:
	var got := 0.0
	for e in left.size():
		if claims[e] and left[e] > 0.0:
			# thin fields are slower to work
			var q := minf(want - got, left[e] * 0.12 + 5.0); left[e] = maxf(0.0, left[e] - q)
			got += q; if got >= want - 0.01: break
	ext += got; return got

func rate() -> float:
	var hv: Dictionary = Data.HARVESTER[2 if techs.has("harvester3") else (1 if techs.has("harvester2") else 0)]
	var run: float = harv if techs.has("autopilot") else minf(harv, n) * 0.5 * 0.75 / 0.5   # driving is hands-on, but wastes no time
	var duty := 0.5 * (1.0 if techs.has("carryall") else 0.85)
	var hand := Data.HAND_RATE * 60.0 * n * ((0.55 if harv == 0 else 0.05) if ass else (0.45 if harv == 0 else 0.04))   # what is left of it after walking home. 60 more in the pack are half as many ways
	return hand + Data.psalm(psalms, "harvest") * f_("digging") * (run * (HUNTED if vow.has("roam") else 1.0) * hv.rate * 60.0 * duty * f_("harvesters") + derr * 36.0 * (3.0 if techs.has("deep_drill") else 1.0) * 0.9 * minf(1.0, sat))

var sat := 1.0; var util := {}; var starved := {}
func _minute() -> void:
	var rests := _rests(); if not rests: _plague()
	if not rests: for k in curses.keys(): curses[k] -= 1.0; if curses[k] < 0.0: curses.erase(k)
	for e in left.size(): left[e] = minf(reserve * share[e], left[e] + reserve * share[e] * 60.0 / Data.REGROW * f_("regrow") * (1.0 + (Data.STORM_GROW - 1.0) * _storms()))
	for k in glut: glut[k] *= exp(-60.0 / Data.MARKET_RECOVERY)
	var room: float = cap() * 1.5 - st.get("raw_spice", 0.0); if not rests: _work(room)
	if plagued == "": labour = minf(labour + n * pow(n, -0.15) * (FOCUS + (RAIDS * (1.0 - _war()) if level >= 3 else 0.0)) * (HUNTED if vow.has("roam") else 1.0) * (1.0 + 0.25 * (f_("pace") - 1.0)) * (0.9 if curses.has("sweat") else 1.0), 12.0 * n)
	if not room and mach.get("plate", 0) > 1 and has("plate", 120.0): st.plate -= 45.0 + 8.0; room = true; labour -= PLACE_MIN; say("ROOM")   # a roof and a bunk, then shelves as they fill up
	if room and racks < 9 and has("plate", 60.0) and st.values().any(func(v): return v > cap() * 0.8) or room and racks < 9 and keep.values().any(func(v): return v > cap() * 0.7) and has("plate", 30.0): st.plate -= Data.BUILDINGS.rack.cost.plate; racks += 1; labour -= PLACE_MIN * 0.3
	if tiers or gifts: _widen()
	_places(); _arms(); _goals(); _tend(); _expand(); if not rests: _market()
	var f := ext / reserve
	while level + 1 < Data.PROPHECIES.size() and f >= Data.PROPHECIES[level + 1].pct - 0.000001: level += 1; rank_t[level] = t / 60.0; unlock("RANK " + Data.PROPHECIES[level].title); if fruit: _eat()
	# contracts and raid salvage
	if t % PAYDAY == 0 and level >= 3 and not rests: var b := (3.0 + level * 1.7) * (18.0 + level * level * 14.0) * PAY * paid * lerpf(1.0, cm, 0.5) * (1.0 - SALVAGE * (1.0 - _war())); credits += b; earned += b
	if giving > 0.0: credits -= maxf(0.0, earned - given) * giving; given = earned
	income = lerpf(income, earned - before, 1.0 / 60.0); before = earned
## What digs and makes for a minute. room: for manna that still fits.
func _work(room: float) -> void:
	var got := extract(minf(rate(), maxf(room, 0.0))); st["raw_spice"] = st.get("raw_spice", 0.0) + got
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
	var g: float = float(Data.BUILDINGS.shack.power) + _does("turbine", "turbine", gen.get("turbine", 0)) * 24.0 * (1.0 + 0.8 * _storms()) * _flowers() * wind + _does("solar", "solar", gen.get("solar", 0)) * 22.0 * _sun() * sun; var d := derr * 12.0 + harv * 2.0 - (Data.PLAGUE.darkness.stands * float(Data.BUILDINGS.lampstand.power) if _lit else 0.0)
	for r in mach: d += _draws(machine_of(r), r, mach[r]) * -float(Data.BUILDINGS[machine_of(r)].power)
	d *= f_("draw")
	for q in [["generator", "fuel", 12.0, 160.0], ["reactor", "canned", 6.0, 900.0]]:
		var u: float = minf(_does(q[0], q[0], gen.get(q[0], 0)), st.get(q[1], 0.0) / q[2]); g += u * q[3]; st[q[1]] = st.get(q[1], 0.0) - u * q[2] * clampf(d / maxf(g, 1.0), 0.2, 1.0)
	sat = clampf(g / maxf(d, 1.0), 0.12, 1.0); var boost := sat * (1.0 + minf(0.5, _praying() * 0.05)) * Data.psalm(psalms, "labour") * 0.85 * f_("machines") * (bless if _blessed() else 1.0)
	if has_gift("agag"): boost *= 1.0 + STREAMED * (PROPOSED_GIFTS.agag.streams - 1.0)
	boost *= _haste() * (1.0 - _still() if plagued == "frogs" else 1.0)
	for r in ["ore_fe", "ore_cu", "sand", "water"]: add(r, _does(machine_of(r), r, mach.get(r, 0)) * {"ore_fe": 60.0, "ore_cu": 60.0, "sand": 60.0, "water": 40.0 * _flowers() * wet}[r] * boost)
	starved = {}
	var protect := {}   # things the current goal is short of, and what they are made from
	for k in keep:
		if st.get(k, 0.0) < keep[k]:
			protect[k] = keep[k]
			for w in _ways(k): if RC.has(w) and (w == k or mach.has(w)): for i in RC[w].input: if i in ["residue", "steel", "refined", "bile", "circuit", "gear", "motor"]: protect[i] = maxf(protect.get(i, 0.0), 1.0)
	if sat < 0.9 and big.size() > 0: protect.fuel = 1500.0; protect.residue = 600.0   # short of power, fuel comes before steel
	for r in ["ore_fe", "ore_cu", "sand", "water"]: util[r] = 1.0
	var order: Array = ["refined"] + RC.keys().filter(func(r): return r != "refined"); var asks := {}   # residue is shared out by who asks for how much, like a splitter does, so nobody takes it all
	for r in order: if mach.get(r, 0) and RC[r].input.has("residue") and st.get(of(r), 0.0) < cap() * 0.95: asks[r] = _does(RC[r].machine, r, mach[r]) * 60.0 / RC[r].time * boost * RC[r].input.residue
	for r in order:
		var m: int = mach.get(r, 0); if m == 0: util[r] = 1.0; continue
		var rc: Dictionary = RC[r]; var p := of(r); var q: float = _does(rc.machine, r, m) * 60.0 / rc.time * boost; var want := q; if plagued == "blood" and rc.input.has("water") or rc.has("of") and _rests_line(rc, p, protect): q = 0.0
		if r == "canned" and (tiers or writs or gifts or arms) and protect.has("refined") and not protect.has("canned") and st.get("canned", 0.0) > cap() * 0.15: q = 0.0   # pots enough, the next goal waits for what they are filled with
		for k in rc.input:
			var a: float = maxf(0.0, st.get(k, 0.0) - (150.0 if k in ["plate", "wire", "gear", "steel", "glass", "circuit"] and (p != "gear" or st.get("gear", 0.0) > 600.0) else _hearth() if k == "fuel" else 0.0)) / rc.input[k]   # keep parts back for building
			if k == "residue" and asks.has(r): var all: float = asks.values().reduce(func(x, y): return x + y, 0.0); a = minf(a, a * asks[r] / all); asks.erase(r)
			if a < want * 0.9: starved[k] = maxf(starved.get(k, 0.0), 1.0 - a / want)
			q = minf(q, a)
		for k in rc.input: if protect.has(k) and not protect.has(p) and k != p: q = minf(q, maxf(0.0, st.get(k, 0.0) - protect[k] * 1.05) / rc.input[k])
		util[r] = q / want
		for k in rc.output: if k != "residue": q = minf(q, cap() * (1.0 if not rc.input.has("residue") or st.get("residue", 0.0) > cap() * 0.2 else maxf(0.25, keep.get(p, 0) * 1.2 / cap())) - st.get(k, 0.0))
		q = maxf(q, 0.0)
		for k in rc.input: st[k] -= q * rc.input[k]
		for k in rc.output: add(k, q * rc.output[k] * _more())
	if verbose and t % 60 == 0: say("GOAL %s $%.0f boost %.2f starved %s util %s" % [keep, keep_money, boost, starved, util]); say("raw/min %.0f sat %.2f mach %s gen %s st %s" % [rate(), sat, mach, gen, _short()])

var keep := {}; var keep_money := 0.0
func _goals() -> void:
	keep = {}; keep_money = 0.0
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
	for id in T: if not techs.has(id) and (id != "groves" or land in ["dress", "mixed"]) and level >= T[id].level and (not T[id].has("place") or won.has(T[id].place)): ids.append(id)
	ids.sort_custom(func(x, y): return _weight(x) < _weight(y))
	var song := ""; for id in Data.PSALMS: if level >= Data.PSALMS[id].level and (song == "" or Data.psalm_cost(id, psalms.get(id, 0), crew) < Data.psalm_cost(song, psalms.get(song, 0), crew)): song = id
	if song != "":
		var c := Data.psalm_cost(song, psalms.get(song, 0), crew); var it := Data.psalm_items(song, psalms.get(song, 0), crew)
		if (ids.is_empty() or c <= _weight(ids[0]) * cm * 0.6 or credits > c * 4.0) and afford(it, c): pay(it, c); psalms[song] = psalms.get(song, 0) + 1; unlock("psalm %s %d" % [song, psalms[song]]); return
		if ids.is_empty() or c <= _weight(ids[0]) * cm * 0.6: keep = it; keep_money = c
	for id in ids:
		var it := {}
		for k in T[id].items: it[k] = ceil(T[id].items[k] * lerpf(1.0, cm, 0.6))
		var c: float = T[id].cost * cm * f_("research"); if afford(it, c): pay(it, c); techs[id] = true; if PROPOSED_WRITS.has(id): RC[id] = PROPOSED_WRITS[id]; ways[of(id)].append(id)
		if techs.has(id): unlock("tech " + id); return
		if keep.is_empty(): keep = it; keep_money = c
		else: for k in it: if not keep.has(k): keep[k] = it[k]
func _weight(id: String) -> float: return T[id].cost * (1.6 if id in ["blade2", "blade3", "catapult", "hooks", "thopter", "shield", "barracks", "repair", "harpoons"] else 1.0)

func ok_tech(id: String) -> bool: return id == "" or techs.has(id)
func build(type: String, key: String, into: Dictionary) -> bool:
	var def: Dictionary = Data.BUILDINGS[type]; if def.has("tech") and not techs.has(def.tech): return false
	var it: Dictionary = def.cost.duplicate(); it["plate"] = it.get("plate", 0) + 6 * streams; it = Data.scaled(it, f_("build_cost"))
	if labour < PLACE_MIN: return false
	if not afford(it) and (techs.is_empty() or mach.get("plate", 0) == 0): # early on people top up at the hub
		for k in it: 
			var miss: float = it[k] - st.get(k, 0.0); var c: float = Data.ITEMS[k].value * Data.BUY_MARKUP * miss
			if miss > 0.0 and k in Data.BUYABLE and credits - c > 0.0: credits -= c; st[k] = it[k]
	if not afford(it): return false
	pay(it); labour -= PLACE_MIN; into[key] = into.get(key, 0) + 1; return true
const DUG := {ore_fe = "miner", ore_cu = "miner", sand = "sandpump", water = "windtrap"}
func machine_of(r: String) -> String: return DUG[r] if DUG.has(r) else RC[r].machine

func _expand() -> void:
	for step in (6 if not tiers else 24):
		if labour < PLACE_MIN: return
		if techs.has("harvester") and harv < int(Data.CREWS[crew].fleet) and (harv < n or techs.has("autopilot")) and st.get("raw_spice", 0.0) < cap() * 0.7:
			var c := Data.harvester_price(harv, crew) * cm; var it := Data.HARVESTER_COST.duplicate(); it.plate += Data.BUILDINGS.pad.cost.plate + 10 * streams; it.gear += Data.BUILDINGS.pad.cost.gear + 2 * streams   # a pad and its belts
			if harv == 0: for k in Data.BUILDINGS.garage.cost: it[k] += Data.BUILDINGS.garage.cost[k]
			if c < maxf(400.0 * cm, credits * 0.5) and afford(it, c): pay(it, c); harv += 1; labour -= PLACE_MIN * 2.0; say("harvester %d" % harv); continue
		var one := ""; for k in Data.GIANTS: if one == "" and not big.has(k) and techs.has(k) and afford(Data.GIANTS[k].cost, Data.GIANTS[k].price * cm): one = k
		if one != "": pay(Data.GIANTS[one].cost, Data.GIANTS[one].price * cm); big[one] = t; say(one); continue
		if sat < 0.95:
			if techs.has("reactor") and grow("reactor", "reactor", gen): continue
			if techs.has("fuel") and st.get("fuel", 0.0) > maxf(60.0, (_does("generator", "generator", gen.get("generator", 0)) + 1.0) * 12.0 * 5.0) and grow("generator", "generator", gen): continue
			if techs.has("solar") and st.get("glass", 0.0) > 100 and st.get("circuit", 0.0) > 30 and grow("solar", "solar", gen): continue
			if grow("turbine", "turbine", gen): continue
		var want := ""; var worst := 1e9; var most := 0
		for r in ["ore_fe", "ore_cu", "sand", "water"] + Data.RECIPES.keys():
			var tech: String = Data.RECIPES[r].get("tech", "") if Data.RECIPES.has(r) else {"sand": "glasswork", "water": "windtraps"}.get(r, ""); if tech != "" and not techs.has(tech): continue
			var way := ""; var low := 1e18; var m := 0.0; var all := _ways(r) if writs else [r]; var limit := int({"ore_fe": 40, "ore_cu": 30}.get(r, 60) * cm)
			for w in all:   # of all the ways to make it the cheapest that has what it needs and room left
				var by := machine_of(w); var d: Dictionary = Data.BUILDINGS[by]; if d.has("tech") and not techs.has(d.tech): continue
				var here: int = mach.get(w, 0); var fed := 1.0; m += _does(by, w, here) if tiers else here
				if RC.has(w): for k in RC[w].input: if st.get(k, 0.0) < RC[w].input[k] * 6 + (_hearth() if k == "fuel" else 0.0): fed = 0.0; if w == r: starved[k] = maxf(starved.get(k, 0.0), 0.3) if here == 0 else starved.get(k, 0.0)
				if (here > 0 and util.get(w, 1.0) < 0.8) or (here == 0 and fed == 0.0) or here >= limit and not _may_raise(by, w, here): continue
				var dear := _dear(w) if all.size() > 1 else 0.0; if dear < low: low = dear; way = w
			if way == "": continue
			var full: float = st.get(r, 0.0) / cap(); var need: float = maxf(st.get(r, 0.0) / maxf(keep.get(r, 0) * 1.1, 1.0), 0.0)
			if full > 0.3 and need > 1.0 and not starved.has(r): continue
			if r == "refined" and st.get("raw_spice", 0.0) < 200.0: continue
			var s: float = full + m * 0.04 - (0.6 if keep.has(r) and need < 1.0 else 0.0) - (0.5 if m == 0 else 0.0) - starved.get(r, 0.0) * 0.7; if s < worst: worst = s; want = way; most = limit
		if want != "" and grow(machine_of(want), want, mach, most): continue
		if st.get("raw_spice", 0.0) > cap() * 0.5 and (not lean or util.get("refined", 1.0) > 0.8) and grow("refinery", "refined", mach): continue
		if techs.has("derricks") and derr < 40 * cm and st.get("raw_spice", 0.0) < cap() * 0.5 and build("derrick", "x", {}): derr += 1; continue
		if techs.has("silos") and silos < 3 + level and build("silo", "x", {}): silos += 1; continue
		if techs.has("shrines") and shrines < 10 and build("shrine", "x", {}): shrines += 1; continue
		if tiers and (_raise("silo", "silo", silos) or _raise("rack", "rack", racks)): continue
		return

## Every ten minutes from their rank on somebody takes the merchants a sample. caravan=0: nobody ever does.
const TRIP := 3.0; const TRIPS := 10   ## minutes one takes, there and back, and from one to the next
var caravan := true; var _due := 0; var _last := ""
func _worth(k: String) -> float: return Data.ITEMS[k].value * f_("price") * (f_("scales") if k == "tooth" else 1.0)
func _deep(k: String) -> float: return Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market")
func _trip() -> void:
	if not caravan or level < Data.CARAVAN.level or t < _due or labour < TRIP: return
	var now := func(k): return _worth(k) * exp(-glut.get(k, 0.0) / _deep(k))
	var k := Caravan.pick(st, _last, _worth, now, cm, int(n)); if k == "": return
	var p: float = now.call(k); glut[k] = glut.get(k, 0.0) - _deep(k) * log(Caravan.lifted(p, _worth(k), cm, int(n)) / p); st[k] -= Data.CARAVAN.sample; _last = k; _due = t + TRIPS; labour -= TRIP

func _market() -> void:
	_trip()
	var budget := {}; var lift: float = (240.0 * (1 + level / 3)) if techs.has("orbital") else 160.0 * minf(n, 3.0)
	var ks := st.keys(); ks.sort_custom(func(a, b): return Data.ITEMS[a].value > Data.ITEMS[b].value)
	for k in ks:
		if lift <= 0.0: break
		if k in ["ore_fe", "ore_cu", "sand", "water", "residue"]: if st[k] < cap() * 0.95: continue
		var hold: float = keep.get(k, 0) * 1.05 + minf(cap() * 0.12, 160.0)
		if k == "raw_spice": hold = 0.0 if not techs.has("refining") else (400.0 if mach.get("refined", 0) == 0 else cap() * 0.4)
		if k in ["plate", "gear", "wire", "fuel"]: hold += cap() * 0.2
		var d: float = Data.ITEMS[k].depth * cm * Data.psalm(psalms, "plenty") * f_("market"); var room: float = d * 1.1 - glut.get(k, 0.0)   # do not dump below a third of the price
		if k == "refined" and big.size() > 0 and st[k] > cap() * 0.85: room = INF   # full stores stop the digging, so it goes for what it fetches
		var q := minf(minf(st[k] - hold, room), lift); if q > 0.0: sell(k, q); lift -= q

# ---- What the major update brings (docs/superpowers/plans/2026-12-30-30-major-update.md). The rules are not there yet, so the numbers stand here, in the shape in which they go into `Data`.

## By kind of building, what tier II and III are, beside I. work: what it makes, digs or gives. power: what it draws. burn: fuel it eats. store: what fits in. hp, strike, reach (metres more). goods: what each step costs over the one below.
const PROPOSED_TIERS := {
	smelter = {work = [1.5, 2.0, 2.5], power = [1.75, 2.5, 3.5], goods = [{steel = 6, gear = 4}, {frame = 1, motor = 2, circuit = 3}, {frame = 2, core = 1}]},   # the last is the first forge
	assembler = {work = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 10, gear = 8}, {frame = 2, motor = 3, circuit = 6}]},
	refinery = {work = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 16, gear = 12}, {frame = 3, motor = 5, circuit = 8}]},
	miner = {work = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 4, gear = 3}, {frame = 1, motor = 1, circuit = 1}]},
	sandpump = {work = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 6, gear = 5}, {frame = 1, motor = 2, circuit = 2}]},
	windtrap = {work = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 6, gear = 5}, {frame = 1, motor = 2, circuit = 2}]},
	worm_pen = {work = [1.5], power = [1.75], goods = [{steel = 70, gear = 30, motor = 10}]},
	turbine = {work = [1.5, 2.0], goods = [{steel = 5, gear = 3}, {frame = 1, motor = 1, circuit = 1}]},
	solar = {work = [1.5, 2.0], goods = [{steel = 8, gear = 8}, {motor = 3, circuit = 12}]},
	generator = {work = [1.5, 2.0], burn = [1.5, 2.0], goods = [{steel = 30, gear = 28}, {frame = 6, motor = 8, circuit = 12}]},
	reactor = {work = [1.5, 2.0], burn = [1.5, 2.0], goods = [{frame = 40, motor = 65}, {frame = 60, motor = 80, core = 20}]},
	tunnel = {work = [2.0], goods = [{steel = 1, motor = 1}]},
	crate = {store = [1.5, 2.0], goods = [{steel = 4, gear = 3}, {motor = 2, circuit = 2}]},
	rack = {store = [1.5, 2.0], goods = [{steel = 3, gear = 2}, {motor = 2, circuit = 1}]},
	silo = {store = [1.5, 2.0], goods = [{steel = 18, gear = 12}, {frame = 4, motor = 4}]},
	pad = {store = [1.5, 2.0], power = [1.75, 2.5], goods = [{steel = 8, gear = 5}, {frame = 2, motor = 2}]},
	turret = {strike = [1.25, 1.5], power = [1.5, 2.0], goods = [{steel = 10, gear = 8}, {frame = 2, motor = 2, circuit = 4}]},
	harpoon = {strike = [1.25, 1.5], power = [1.5, 2.0], goods = [{steel = 40, gear = 75}, {frame = 12, motor = 14, circuit = 22}]},
	repair = {reach = [6.0, 12.0], power = [1.75, 2.8], goods = [{steel = 18, gear = 16}, {frame = 4, motor = 5, circuit = 8}]},
	wall = {hp = [2.0, 4.0], goods = [{steel = 2}, {circuit = 5}]},
}
const FORGE := 3   ## the step that only the first forge brings, of the refiner's fire
## The two lessons at the scriptorium, by the tier they open.
const PROPOSED_LESSONS := {
	wrought = {name = "Wrought works", level = 6, cost = 40000, items = {steel = 400, gear = 300}, desc = ""},
	perfect = {name = "Perfect works", level = 11, cost = 300000, items = {frame = 300, motor = 300, circuit = 600}, desc = ""},
}
## Second recipes. of: what it is another way for, and `place` is where it is found. cost: talents to learn it at the scriptorium once it is found.
const PROPOSED_WRITS := {
	gear_cast = {machine = "smelter", time = 6.0, input = {steel = 2}, output = {gear = 3}, of = "gear", place = "field1", cost = 1000},
	wire_iron = {machine = "smelter", time = 3.0, input = {ore_fe = 3}, output = {wire = 2}, of = "wire", place = "field2", cost = 3000},
	steel_ore = {machine = "smelter", time = 8.0, input = {ore_fe = 10, fuel = 1}, output = {steel = 2}, of = "steel", place = "field3", cost = 10000},
	motor_mind = {machine = "assembler", time = 14.0, input = {circuit = 3, steel = 2, gear = 1}, output = {motor = 2}, of = "motor", place = "og", cost = 15000},
	circuit_veil = {machine = "assembler", time = 5.0, input = {glass = 2, plate = 1}, output = {circuit = 1}, of = "circuit", place = "agag", cost = 30000},
	feed_hunt = {machine = "refinery", time = 6.0, input = {canned = 1}, output = {feed = 6}, of = "feed", place = "nimrod", cost = 50000},
	frame_forged = {machine = "smelter", time = 12.0, input = {steel = 5, fuel = 2}, output = {frame = 1}, of = "frame", place = "tubal", cost = 75000},
	core_fire = {machine = "assembler", time = 10.0, input = {circuit = 3, essence = 1}, output = {core = 1}, of = "core", place = "tubal", cost = 75000},
}
## Where they are found. level: the first rank at which the field beside it can be had, and with it the way there. takes: minutes with the way, for everybody. arms: tier of weapon they wait for. parts: goods in its caskets.
const PROPOSED_PLACES := {
	field1 = {level = 3, takes = 6, arms = 1, parts = {steel = 60, circuit = 30}},
	field2 = {level = 5, takes = 7, arms = 2, parts = {steel = 150, circuit = 80, motor = 20}},
	field3 = {level = 7, takes = 8, arms = 3, parts = {steel = 200, circuit = 120, motor = 50}},
	og = {level = 8, takes = 20, arms = 3, parts = {steel = 400, circuit = 150, motor = 50}},
	agag = {level = 10, takes = 20, arms = 4, parts = {steel = 400, circuit = 150, motor = 50}},
	nimrod = {level = 11, takes = 20, arms = 4, parts = {frame = 40, motor = 120, circuit = 300}},
	tubal = {level = 13, takes = 20, arms = 4, parts = {frame = 40, motor = 120, circuit = 300}},
}
## What a captain leaves for the works. cost: talents until the scriptorium has learned to use it, as with a writing.
const PROPOSED_GIFTS := {
	og = {stores = 1.1, cost = 20000},
	agag = {streams = 1.1, cost = 30000},
	nimrod = {perch = 5, cost = 50000},   # nothing the bot could feel: with a seraph it loses no harvester as it is
	tubal = {forge = true, cost = 80000},
}
## Goods for the weapon somebody fights with, by tier, for each person. first: a second weapon, and it begins one tier below. gear: what is made beside it.
const PROPOSED_ARMS := [{level = 1, goods = {}}, {level = 2, goods = {plate = 40, gear = 10}}, {level = 4, goods = {steel = 30, gear = 15}}, {level = 7, goods = {circuit = 40, steel = 30, bile = 20}}, {level = 10, goods = {motor = 30, frame = 5, tooth = 6}}]
const PROPOSED_WEAPON := {steel = 20, gear = 20}   ## another weapon, at the tier below the best and never above the fourth, where the sword is there from the start
const PEACE := 4.0        ## under *Swords into plowshares* writings and gifts cost this many times the talents, and nobody fetches them
const PROPOSED_CROOK := {level = 11, cost = 300000, place = "nimrod"}   ## the shepherd's crook is found with the third captain, and then learned like a writing. Else what is studied at rank 6 today would cost nothing, and that alone is 1 %
const RAISE_MIN := PLACE_MIN / 3.0   ## a guess. Drawn over a hundred at once it is less
const STREAMED := 0.05    ## a guess: how much of the works waits for a stream and not for anything else
const WAGE := 0.1         ## what the next machine is worth against the average one, when they weigh hands against goods

var lean := false; var tiers := false; var writs := false; var gifts := false; var arms := false; var _raise_min := RAISE_MIN; var _goods := 1.0; var _away := 1.0
var T: Dictionary = Data.TECHS; var RC: Dictionary = Data.RECIPES; var ways := {}; var won := {}; var armed := 1; var high := {}   ## high: of the machines in `mach`, `gen` and the stores how many are of tier II, III and the forge
var income := 0.0; var before := 0.0; var given := 0.0; var raised := 0
func of(r: String) -> String: return RC[r].get("of", r) if RC.has(r) else r
func _ways(p: String) -> Array: return ways.get(p, [p])
func has_gift(id: String) -> bool: return techs.has("gift_" + id)
func _strife(c: Dictionary) -> void:
	var all := c.has("strife"); tiers = all or c.has("tiers"); writs = all or c.has("writs"); gifts = all or c.has("gifts"); arms = all or c.has("arms")
	_raise_min = PLACE_MIN * c.get("raise", RAISE_MIN / PLACE_MIN); _goods = c.get("goods", 1.0); _away = c.get("away", 1.0); war = c.get("war", 1.0); paid = c.get("pay", 1.0); giving = c.get("giving", 0.0); truce = c.has("truce"); og = c.get("og", og); lean = tiers or c.has("lean")
	if tiers or writs or gifts: T = T.duplicate()
	var k: float = c.get("learn", 1.0); var learn := func(id: String, row: Dictionary) -> void: T[id] = row.merged({cost = row.cost * k}, true)
	if tiers: for id in PROPOSED_LESSONS: learn.call(id, PROPOSED_LESSONS[id])
	if writs:
		RC = RC.duplicate(); for id in PROPOSED_WRITS.keys() if not c.has("writ") else [PROPOSED_WRITS.keys()[int(c.writ) - 1]]: var w: Dictionary = PROPOSED_WRITS[id]; ways[w.of] = ways.get(w.of, [w.of]); learn.call(id, {level = PROPOSED_PLACES[w.place].level, cost = w.cost * (PEACE if _peace() else c.get("teach", 1.0)), items = {}, place = w.place})
	if gifts and not c.has("hooks"): T.hooks = T.hooks.merged(PROPOSED_CROOK, true); T.hooks.cost = c.get("crook", T.hooks.cost)
	if gifts: for id in PROPOSED_GIFTS: T["gift_" + id] = {level = PROPOSED_PLACES[id].level, cost = PROPOSED_GIFTS[id].cost * (PEACE if _peace() else c.get("teach", 1.0)), items = {}, place = id}
## Everybody goes. It takes from their building what `FOCUS` leaves of those minutes.
func _places() -> void:
	if not writs and not gifts: return
	for id in PROPOSED_PLACES:
		var p: Dictionary = PROPOSED_PLACES[id]; if won.has(id) or level < p.level or arms and armed < p.arms and not _peace(): continue
		won[id] = t; if _peace(): continue
		labour -= p.takes * _away * n * pow(n, -0.15) * FOCUS; say("WON " + id)
		for k in p.parts: add(k, p.parts[k] * reserve / Data.RESERVE)
		if PROPOSED_GIFTS.has(id): still.append(t)
		return
func _arms() -> void:
	if not arms or _peace() or armed >= PROPOSED_ARMS.size() or level < PROPOSED_ARMS[armed].level: return
	var it: Dictionary = PROPOSED_ARMS[armed].goods.duplicate(); if armed > 1: for i in [PROPOSED_WEAPON, PROPOSED_ARMS[armed - 1].goods]: for k in i: it[k] = it.get(k, 0) + i[k] * (1 if i != PROPOSED_WEAPON or armed == 2 else 0)
	it = Data.scaled(it, n); if not afford(it): return
	pay(it); armed += 1; say("ARMS %d" % armed)

## What `count` of a machine do and draw, in machines of tier I. key: which of them, as in `mach` and `gen`.
func _sum_of(type: String, key: String, count: float, what: String) -> float:
	if not high.has(key): return count
	var f: Array = PROPOSED_TIERS[type].get(what, PROPOSED_TIERS[type].get("store", [])); var r := count; for i in f.size(): r += high[key][i] * (f[i] - 1.0)
	return r
func _does(type: String, key: String, count: float) -> float: return _sum_of(type, key, count, "work")
func _draws(type: String, key: String, count: float) -> float: return _sum_of(type, key, count, "power")
## The highest step they know, 1 for II.
func _step(type: String) -> int:
	if not tiers or not PROPOSED_TIERS.has(type) or not techs.has("wrought"): return 0
	return mini(PROPOSED_TIERS[type].goods.size(), (FORGE if type == "smelter" and has_gift("tubal") else 2) if techs.has("perfect") else 1)
func _at(key: String, i: int, count: int) -> int: return high.get(key, [0, 0, 0])[i - 1] if i > 0 else count - _sum_a(high.get(key, []))
func _sum_a(a: Array) -> int: return a.reduce(func(x, y): return x + y, 0)
func _may_raise(type: String, key: String, count: int) -> bool: return range(_step(type)).any(func(i): return _at(key, i, count) > 0)
func _step_cost(type: String, i: int) -> Dictionary: return Data.scaled(PROPOSED_TIERS[type].goods[i], f_("build_cost") * _goods)
## Goods as they are worth to them: what the stores are full of is hardly worth anything.
func _price(it: Dictionary) -> float:
	var r := 0.0; for k in it: r += Data.ITEMS[k].value * it[k] * lerpf(1.0, 0.2, clampf(st.get(k, 0.0) / cap(), 0.0, 1.0))
	return r
## A minute of somebody's hands: a share of what the crew earns in it, and nothing if they have time left anyway.
func _wage() -> float: return WAGE * income / (n * pow(n, -0.15) * FOCUS) * (1.0 - clampf(labour / (12.0 * n), 0.0, 1.0))
## Room for more of the same: a new one, a new one that is raised at once, or one of those that stand there, whichever asks least for what it adds. most: no more of them than this, 0 for no such limit.
func grow(type: String, key: String, into: Dictionary, most := 0) -> bool:
	var top := _step(type); if top == 0: return build(type, key, into)
	var have: int = into.get(key, 0); var row: Dictionary = PROPOSED_TIERS[type]; var f: Array = [1.0] + row.work; var p: Array = [1.0] + row.get("power", []); var kw: float = maxf(0.0, -float(Data.BUILDINGS[type].power)); var wage := _wage()
	var it: Dictionary = Data.BUILDINGS[type].cost.duplicate(); it["plate"] = it.get("plate", 0) + 6 * streams; it = Data.scaled(it, f_("build_cost")); var best := 1e18; var pick := {}
	if most == 0 or have < most: for i in top + 1:
		if i > 0: for k in _step_cost(type, i - 1): it[k] = it.get(k, 0) + _step_cost(type, i - 1)[k]
		if not (afford(it) if i == 0 else _spare(it)): break
		var c: float = (_price(it) + wage * PLACE_MIN + kw * p[i if p.size() > i else 0] * KW) / f[i]; if c < best: best = c; pick = {it = it.duplicate(), to = i, from = -1, time = PLACE_MIN}
	for i in top:
		if _at(key, i, have) < 1: continue
		var s := _step_cost(type, i); if not _spare(s): continue
		var c: float = (_price(s) + wage * _raise_min + kw * (p[i + 1] - p[i] if p.size() > 1 else 0.0) * KW) / (f[i + 1] - f[i]); if c < best: best = c; pick = {it = s, to = i + 1, from = i, time = _raise_min}
	if pick.is_empty(): return false
	_put(key, pick); if pick.from < 0: into[key] = have + 1
	return true
func _widen() -> void:
	wider = (_does("rack", "rack", racks) - racks) * Data.BUILDINGS.rack.store + (_does("silo", "silo", silos) - silos) * Data.BUILDINGS.silo.store
	if has_gift("og"): wider += (Data.BUILDINGS.shack.store + racks * Data.BUILDINGS.rack.store + silos * Data.BUILDINGS.silo.store + wider) * (og - 1.0)
const KW := 5.0   ## what a kilowatt costs in talents: a wind flower and its place, shared out
func _put(key: String, pick: Dictionary) -> void:
	pay(pick.it); labour -= pick.time; if pick.to > 0 or pick.from > 0: high[key] = high.get(key, [0, 0, 0])
	if pick.to > 0: high[key][pick.to - 1] += 1
	if pick.from > 0: high[key][pick.from - 1] -= 1
	if pick.from >= 0: raised += 1
func _raise(type: String, key: String, count: int) -> bool:
	for i in _step(type):
		if _at(key, i, count) > 0 and _spare(_step_cost(type, i)): _put(key, {it = _step_cost(type, i), to = i + 1, from = i, time = _raise_min}); return true
	return false
## Tiers are paid from what is left beside the next thing to learn and the next spire.
func _spare(it: Dictionary) -> bool:
	for k in it: if st.get(k, 0.0) < it[k] + maxf(keep.get(k, 0), Data.BUILDINGS.derrick.cost.get(k, 0) * 2.0 if techs.has("derricks") else 0.0): return false
	return true
## Fuel that stays for the burning bushes, twenty minutes of it, before a writing may have some.
func _hearth() -> float: return _does("generator", "generator", gen.get("generator", 0)) * 12.0 * 20.0
## A line made by a writing stands still while there is plenty of its goods, or while it would eat up what the next goal is made of.
func _rests_line(rc: Dictionary, p: String, protect: Dictionary) -> bool:
	if protect.has(p): return false
	return st.get(p, 0.0) > cap() * 0.3 or rc.input.keys().any(func(k): return RC.has(k) and RC[k].input.keys().any(func(j): return protect.has(j) and st.get(j, 0.0) < 200.0))
## What one piece costs them made this way: its goods, dearer for whatever the works lack, and the time of the machine with its hands and its power.
func _dear(w: String) -> float:
	if not RC.has(w): return 0.0
	var rc: Dictionary = RC[w]; var it := {}; for k in rc.input: it[k] = rc.input[k] * (1.0 + 3.0 * starved.get(k, 0.0))
	var b: Dictionary = Data.BUILDINGS[rc.machine]; return (_price(it) + rc.time / 36000.0 * (_price(b.cost) + _wage() * PLACE_MIN) - rc.time * b.power * 0.004) / rc.output[of(w)]
func _told() -> String:
	var a := [0, 0, 0]; for k in high: if k in mach: for i in 3: a[i] += high[k][i]
	var s := "%d raised, machines of II %d, of III %d, forges %d, weapons of tier %d." % [raised, a[0], a[1], a[2], armed]
	for w in PROPOSED_WRITS: if techs.has(w): s += " %s %d" % [w, mach.get(w, 0)]
	return s

# ---- rules=1: is it fair? Only arithmetic. One wrong row fails.
func _value(it: Dictionary) -> float: return it.keys().reduce(func(v, k): return v + Data.ITEMS[k].value * it[k], 0.0)
## The rank from which goods can be made.
func _rank_of(k: String) -> int: return Data.TECHS[Data.RECIPES[k].tech].level if Data.RECIPES.has(k) and Data.RECIPES[k].has("tech") else 0
## What one piece needs from the ground up, every step made the usual way: ore, manna, power in kW s, ground in tiles s, time of machines in s.
func _chain(row: Dictionary, made_of: String) -> Dictionary:
	var b: Dictionary = Data.BUILDINGS[row.machine]; var r := {iron = 0.0, copper = 0.0, sand = 0.0, manna = 0.0, power = -b.power * row.time, ground = b.size * b.size * row.time, time = row.time, goods = _value(row.input)}
	for k in row.input: var q: Dictionary = _whole(k); for what in q: r[what] += q[what] * row.input[k]
	for what in r: r[what] /= row.output[made_of]
	return r
func _whole(k: String) -> Dictionary:
	if k in ["raw_spice", "residue", "tooth"]: return {manna = 1.0} if k != "tooth" else {}
	if DUG.has(k):
		var b: Dictionary = Data.BUILDINGS[DUG[k]]; var time: float = 60.0 / b.rate; var q := {power = -b.power * time, ground = b.size * b.size * time, time = time}; if k != "water": q[{ore_fe = "iron", ore_cu = "copper", sand = "sand"}[k]] = 1.0
		return q
	var r := _chain(Data.RECIPES[k], k); r.erase("goods"); return r
func _fair() -> bool:
	var good := true; print("tiers: goods in talents for each unit of work, power likewise. A step up against more of the first")
	for type in PROPOSED_TIERS:
		var row: Dictionary = PROPOSED_TIERS[type]; var b: Dictionary = Data.BUILDINGS[type]; var one := _value(b.cost); var sum := one; var f: Array = row.get("work", row.get("store", row.get("strike", row.get("hp", []))))
		if row.has("reach"): f = row.reach.map(func(m): return pow(1.0 + m / b.range, 2.0))   # what counts is the ground it reaches
		var a := [one]; var kw := [1.0]; var why := ""
		for i in f.size():
			var step := _value(row.goods[i]); sum += step; a.append(sum / f[i]); if row.has("power"): kw.append(row.power[i] / f[i])
			if a[i + 1] <= a[i] * 1.02: why += " tier %d is no dearer for its work" % (i + 2)
			if row.has("power") and kw[i + 1] <= kw[i]: why += " tier %d draws no more for its work" % (i + 2)
			if step <= one * [1.0, 2.0, 0.5][i]: why += " step %d is cheaper than more of the first" % (i + 2)
			for k in row.goods[i]: if _rank_of(k) > [6, 11, 13][i] and _rank_of(k) > Data.TECHS.get(b.get("tech", ""), {level = 0}).level: why += " %s is not known yet" % k
		if row.has("burn"): for i in f.size(): if row.burn[i] < f[i]: why += " burns too little"
		good = good and why == ""; print("  %-10s goods %-28s power %-22s steps %s%s" % [type, " > ".join(a.map(func(v): return "%.0f" % v)), " > ".join(kw.map(func(v): return "%.2f" % v)) if row.has("power") else "-", " + ".join(row.goods.map(func(g): return "%.0f" % _value(g))), "  FAIL" + why if why else ""])
	print("writings: one piece from the ground up, usual > written. Three ores, manna, goods that go in, power in kW s, ground in tiles s, time of machines in s")
	for id in PROPOSED_WRITS:
		var w: Dictionary = PROPOSED_WRITS[id]; var x := _chain(Data.RECIPES[w.of], w.of); var y := _chain(w, w.of); var less := []; var more := []; var row := []
		for k in x: if x[k] > 0.0 or y[k] > 0.0:
			row.append("%s %.1f > %.1f" % [k, x[k], y[k]])
			if y[k] < x[k] * 0.98: less.append(k)
			elif y[k] > x[k] * 1.02: more.append(k)
		var ok := not less.is_empty() and not more.is_empty(); good = good and ok; print("  %-13s %s\n      for whoever is short of %s and has %s%s" % [id, ", ".join(row), ", ".join(less), ", ".join(more), "" if ok else "  FAIL"])
	print("  RULES %s" % ("OK" if good else "FAIL")); return good
