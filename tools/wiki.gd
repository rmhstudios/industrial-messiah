extends SceneTree
## Writes the tables of docs/wiki out of scripts/data.gd, so that no number is copied by hand: tools/wiki.sh, or tools/wiki.sh check, which only
## says what is old. A page asks for a table with a line `<!-- data:NAME -->` and ends it with `<!-- /data -->`. NAME is a key of `TABLES`, and
## what follows a second colon is handed to it, as in `buildings:Power`.
const DIR := "res://docs/wiki/"
const PLAYED := [0, 1]   ## rows of Data.CREWS there are, see `Sim.grow`. The others are only in old saves
var TABLES := {items = _items, recipes = _recipes, buildings = _buildings, research = _research, psalms = _psalms, gear = _gear, ranks = _ranks, offering = _offering, fields = _fields, wrecks = _wrecks, vehicles = _vehicles,
	jars = _jars, enemies = _enemies, houses = _houses, bonds = _bonds, favour = _favour, pacts = _pacts, demands = _demands, envoys = _envoys, oaths = _oaths, crowns = _crowns, council = _council, aims = _aims, traits = _traits, gifts = _gifts, curses = _curses, covenants = _covenants, seasons = _seasons, beasts = _beasts, deeds = _deeds, secrets = _secrets, crews = _crews, guide = _guide, ark = _ark, temple = _temple, blessings = _blessings, ashore = _ashore, deck = _deck, press = _press, settings = _settings, soil = _soil, tiers = _tiers, writings = _writings, fleet = _fleet, weapons = _weapons, armtiers = _armtiers, imbues = _imbues, works = _works, boons = _boons, wonders = _wonders, callings = _callings}

func _init() -> void: call_deferred("go")
func go() -> void:
	var check := "check" in OS.get_cmdline_user_args(); var bad := 0; var made := {}
	var mark := RegEx.create_from_string("(?s)<!-- data:([a-z]+):?([A-Za-z]*) -->\\n.*?<!-- /data -->")
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".md"): continue
		var old := FileAccess.get_file_as_string(DIR + f); var new := ""; var at := 0
		for m in mark.search_all(old):
			var n := m.get_string(1); var a := m.get_string(2); new += old.substr(at, m.get_start() - at); at = m.get_end()
			if not TABLES.has(n): print("docs/wiki/%s: no table is called %s" % [f, n]); bad += 1; new += m.get_string(); continue
			made[n + ":" + a if a else n] = true; new += "<!-- data:%s -->\n%s\n<!-- /data -->" % [n + ":" + a if a else n, "\n".join(TABLES[n].callv([a] if a else []))]
		new += old.substr(at); if new == old: continue
		if check: print("docs/wiki/%s: its tables are old, run tools/wiki.sh" % f); bad += 1
		else: print("wrote docs/wiki/", f); var w := FileAccess.open(DIR + f, FileAccess.WRITE); w.store_string(new); w.close()
	for n in TABLES: if n not in ["buildings", "tiers"] and not made.has(n): print("docs/wiki: the table %s is on no page" % n); bad += 1
	for c in Data.CATS: if not made.has("buildings:" + c): print("docs/wiki: buildings:%s is on no page" % c); bad += 1
	for way in Tiers.WAYS: if not made.has("tiers:" + way): print("docs/wiki: tiers:%s is on no page" % way); bad += 1
	for g in Wiki.groups(): for id: String in g[1]:   # the window of the game shows the same pages, see Wiki.parse
		for b: Dictionary in Wiki.page(id).blocks: for l: Array in ([b.runs] if b.has("runs") else [b.head] + b.rows if b.k == "table" else []): var t := Wiki.plain(l) if b.k != "table" else " ".join(l.map(Wiki.plain)); for left in ["**", "](", "<img", "<!--", "<details"]: if left in t: print("docs/wiki/%s.md: the game cannot read %s in: %s" % [id, left, t]); bad += 1
	if not bad: print("wiki tables ok (%d)" % made.size())
	quit(1 if bad else 0)

func _callings() -> Array:
	return _table(["", "Calling", "Grows with", "I", "II", "III"], Data.CALLINGS.keys().map(func(k):
		var d: Dictionary = Data.CALLINGS[k]; return [_pic(d.icon), "**%s**" % d.name, d.by] + d.gifts.map(Callings.says)))
## Rows of cells to lines of Markdown. A head that starts with > is a column of numbers.
func _table(head: Array, rows: Array) -> Array:
	var r := ["", "| %s |" % " | ".join(head.map(func(h): return h.trim_prefix(">"))), "|%s|" % "|".join(head.map(func(h): return "--:" if h.begins_with(">") else "---"))]
	for q in rows: r.append("| %s |" % " | ".join(q.map(func(c): return str(c).replace("|", "\\|").strip_edges())))
	return r + [""]
func _pic(n: String, size := 48) -> String: return '<img src="../../assets/icons/%s.png" width="%d" alt="">' % [n, size] if FileAccess.file_exists("res://assets/icons/%s.png" % n) else ""
func _num(x: float) -> String: return Data.fmt(x) if absf(x) >= 1000.0 or is_equal_approx(x, roundf(x)) else String.num(x, 2 if absf(x) < 10.0 else 1)
func _goods(d: Dictionary) -> String: return ", ".join(d.keys().map(func(k): return "%s %s" % [_num(d[k]), Data.ITEMS[k].name.to_lower()])) if d else "free"
func _tech(d: Dictionary) -> String: return "[%s](research.md), %d" % [Data.TECHS[d.tech].name, Data.TECHS[d.tech].level] if d.has("tech") else ""
func _gain(say: String, gain: float) -> String: return say % roundi(absf(gain) * 100.0)
func _reserve(crew: int) -> float: return Data.RESERVE * Data.CREWS[crew].reserve

func _items() -> Array:
	return _table(["Item", ">Price", ">Depth", ">Market sells at", "Made in", "Goes into"], Data.ITEMS.keys().map(func(k):
		var made := Data.RECIPES.keys().filter(func(r): return Data.RECIPES[r].output.has(k)).map(func(r): return Data.BUILDINGS[Data.RECIPES[r].machine].name)
		var into := {}; for r in Data.RECIPES: if Data.RECIPES[r].input.has(k): into[Data.ITEMS[Data.RECIPES[r].output.keys()[0]].name.to_lower()] = true
		var once := {}; for m in made: once[m] = true
		var d: Dictionary = Data.ITEMS[k]; return [d.name, _num(d.value), _num(d.depth), _num(d.value * Data.BUY_MARKUP) if k in Data.BUYABLE else "", ", ".join(once.keys()), ", ".join(into.keys())]))
func _recipes() -> Array:
	return _table(["Makes", "Machine", "Out of", ">Seconds", ">A minute", "Research, rank"], Data.RECIPES.keys().filter(func(r): return not Data.RECIPES[r].has("writ")).map(func(k):
		var d: Dictionary = Data.RECIPES[k]; return [_goods(d.output), _pic(d.machine, 28) + " " + Data.BUILDINGS[d.machine].name, _goods(d.input), _num(d.time), _num(60.0 / d.time * d.output[k]), _tech(d)]))
func _writings() -> Array:
	return _table(["Writing", "Makes", "Machine", "Out of", ">Seconds", "The usual way takes", ">Seconds", "At the scriptorium"], Writings.ids().map(func(k):
		var d: Dictionary = Data.RECIPES[k]; var u: Dictionary = Data.RECIPES[d.of]; var p: Dictionary = {} if d.has("lost") else Data.WRITING_PRICES[d.field]
		return ["**%s**" % d.name, _goods(d.output), _pic(d.machine, 28) + " " + Data.BUILDINGS[d.machine].name, _goods(d.input), _num(d.time), "%s for %s" % [_goods(u.input), _goods(u.output)], _num(u.time), "%s talents, %s" % [_num(p.cost), _goods(p.items)] if p else "never"]))
func _buildings(cat: String) -> Array:
	return _table(["", "Building", ">Tiles", "Cost", ">Power, kW", ">Health", "Research, rank", ""], Data.BUILDINGS.keys().filter(func(k): return Data.BUILDINGS[k].cat == cat).map(func(k):
		var d: Dictionary = Data.BUILDINGS[k]; return [_pic(k), "**%s**" % d.name, "%d×%d" % [d.size, d.size], _goods(_kit() if d.kind == "kit" else d.cost), ("%+d" % d.power) if d.power else "", _num(d.hp) if d.kind != "kit" else "", _tech(d), d.desc]))
## What a room alone really costs: the sum of its pieces.
func _kit() -> Dictionary:
	var r := {}; for q in Factory.kit(Vector2i.ZERO, 0): var c: Dictionary = Data.BUILDINGS[q[0]].cost; for k in c: r[k] = r.get(k, 0) + c[k]
	return r
## Every tier of the things that grow one way, see Tiers. Streams are swift too, each tier under its own name.
func _tiers(way: String) -> Array:
	var rows := []; var numeral := ["", "I", "II", "III", "IV"]
	if way == "road": for i in Tiers.ROADS.size(): var k: String = Tiers.ROADS[i]; var d: Dictionary = Data.BUILDINGS[k]; rows.append([_pic(k) if i == 0 else "", "**%s**" % d.name, numeral[i + 1], d.desc.trim_suffix("."), "", _change(Tiers.step(k, i, i + 1)) if i else _goods(d.cost), _tech(d)])
	for type: String in Tiers.OF:
		if Tiers.OF[type].way != way: continue
		for t in range(1, Tiers.count(type) + 1):
			var d := Tiers.row(type, t); var says := Tiers.says(type, t, d) if t > 1 or way != "works" else ""
			var cost: Dictionary = d.cost if t == 1 else Tiers.OF[type].up[t - 2].cost
			var name: String = "**%s**" % d.name if t == 1 or d.name != Data.BUILDINGS[type].name else ""
			rows.append([_pic(type) if t == 1 else "", name, numeral[Tiers.rank(type, t)], says, ("%+d" % d.power) if d.power else "", _goods(cost), _tech(d)])
	return _table(["", "", "Tier", "What it does", ">Power, kW", "Cost of this step", "Research, rank"], rows)
## A step that costs some goods and gives others back.
func _change(d: Dictionary) -> String:
	var pay := {}; var back := {}; for k in d: (pay if d[k] > 0 else back)[k] = absi(d[k])
	return _goods(pay) + (", and gives back " + _goods(back) if back else "")
## What the whole crew learns once, and every one of them has it.
func _fleet() -> Array:
	var rows := []; var numeral := ["", "I", "II", "III", "IV"]
	for k: String in Tiers.FLEET: for i in Tiers.FLEET[k].size(): var t: String = Tiers.FLEET[k][i]; rows.append([Data.BUILDINGS.derrick.name if k == "derrick" else "Harvester", numeral[i + 1], _tech({tech = t})])
	return _table(["", "Tier", "Research, rank"], rows)
func _research() -> Array:
	var keys := Data.TECHS.keys(); keys.sort_custom(func(a, b): return [Data.TECHS[a].level, Data.TECHS[a].cost] < [Data.TECHS[b].level, Data.TECHS[b].cost])
	return _table([">Rank", "Research", ">Talents", "Goods", "Gives"], keys.map(func(k):
		var d: Dictionary = Data.TECHS[k]; var gives := []
		for b in Data.BUILDINGS: if Data.BUILDINGS[b].get("tech", "") == k: gives.append(Data.BUILDINGS[b].name)
		for r in Data.RECIPES: if Data.RECIPES[r].get("tech", "") == k and not Data.ITEMS[r].name in gives: gives.append(Data.ITEMS[r].name)
		for g in Data.GEAR: if Data.GEAR[g].get("tech", "") == k: gives.append(Data.GEAR[g].name)
		return [d.level, "**%s**" % d.name, _num(d.cost), _goods(d.items), ", ".join(gives) + (". " if gives and d.desc else "") + d.desc]))
func _psalms() -> Array:
	return _table([">Rank", "Psalm", ">First verse, talents", "Goods", "Each verse"], Data.PSALMS.values().map(func(d): return [d.level, "**%s**" % d.name, _num(d.cost), _goods(d.items), _gain(d.desc, d.gain)]))
func _gear() -> Array:
	return _table(["", "Gear", "Cost", "Research, rank", ""], Data.GEAR.keys().filter(func(k): return Data.GEAR[k].has("tech")).map(func(k): var d: Dictionary = Data.GEAR[k]; return [_pic("gear_" + k), "**%s**" % d.name, _goods(d.cost), _tech(d), d.say.format({shield = "G", jawbone = "4"})]))
func _weapons() -> Array:
	return _table(["Weapon", ">Quick", ">Every, s", ">Slow", ">Reach, m", "Hands"], Data.WEAPONS.values().map(func(d): return ["**%s**" % d.name, _num(d.quick), _num(d.gap), _num(d.heavy), _num(d.reach), "two" if d.two else "one"]))
func _armtiers() -> Array:
	return _table([">Tier", "", ">Harm", "Costs", ">Rank", "Research"], range(Data.ARM_TIERS.size()).map(func(i): var d: Dictionary = Data.ARM_TIERS[i]; return [i + 1, "**%s**" % d.name, "×%s" % _num(d.factor), _goods(d.goods), d.rank if d.has("tech") else "", "[%s](research.md)" % Data.TECHS[d.tech].name if d.has("tech") else ""]))
func _imbues() -> Array:
	return _table(["Imbuement", "What it does", "Made of"], Data.IMBUE.values().map(func(d): return ["**%s**" % d.name, d.say, "cannot be made" if d.get("won", false) else _goods(d.goods)]))
func _ranks() -> Array:
	return _table([">Rank", "Title"] + PLAYED.map(func(c): return ">" + Data.CREWS[c].name) + ["House", "Fight", "Opens"], range(Data.PROPHECIES.size()).map(func(i):
		var p: Dictionary = Data.PROPHECIES[i]; var opens := Data.ERGS.filter(func(e): return e.level == i and e.charter > 0).map(func(e): return "charter for the %s" % e.name)
		for k in Data.TECHS: if Data.TECHS[k].level == i: opens.append(Data.TECHS[k].name.to_lower())
		for k in Data.PSALMS: if Data.PSALMS[k].level == i: opens.append(Data.PSALMS[k].name)
		var fight := "the crooked serpent tamed" if p.has("serpent") else "" if not p.has("captains") else "1 captain" if p.captains == 1 else "%d captains" % p.captains
		return [i, "**%s**" % p.title] + PLAYED.map(func(c): return _num(roundf(p.pct * _reserve(c)))) + [{friend = "a friend", ally = "an ally"}.get(p.get("bond", ""), ""), fight, ", ".join(opens)]))
func _offering() -> Array:
	return _table([">Rank", "Title"] + PLAYED.map(func(c): return Data.CREWS[c].name), range(Data.PROPHECIES.size()).filter(func(i): return Data.PROPHECIES[i].has("offer")).map(func(i):
		return [i, "**%s**" % Data.PROPHECIES[i].title] + PLAYED.map(func(c): return _goods(Data.offer(i, c)))))
func _fields() -> Array:
	return _table(["Field", ">Rank", ">Charter, talents", ">Metres from home", ">Share of the manna"], Data.ERGS.map(func(e): return ["**%s**" % e.name, e.level, _num(e.charter) if e.charter else "yours", e.dist, "%d%%" % roundi(e.share * 100.0)]))
func _soil() -> Array:
	var g: Array = Data.FERTILE.grades
	return _table(["Ground", "Digs this many times as fast"], range(g.size()).map(func(i): return ["**%s**" % g[i].name, "under %s" % _num(g[1].from) if i == 0 else ("%s and more" % _num(g[i].from) if i == g.size() - 1 else "%s to %s" % [_num(g[i].from), _num(g[i + 1].from)])]))
func _wrecks() -> Array:
	return _table([">Metres from home", ">Manna on board", "Parts"], Data.WRECKS.map(func(w): return [_num(w.dist), _num(w.spice), _goods(w.items)]))
func _vehicles() -> Array:
	var r := []
	for i in Data.HARVESTER.size(): var h: Dictionary = Data.HARVESTER[i]; var t: String = ["harvester", "harvester2", "harvester3"][i]; r.append([_pic("harvester"), "**%s**" % ["Harvester", "Stronger", "Mighty"][i], _tech({tech = t}), _num(h.rate * 60.0), _num(h.cap), _goods(Data.HARVESTER_COST) if i == 0 else "all of them at once", _num(Data.HARVESTER_PRICE) if i == 0 else ""])
	for k in Data.GIANTS: var g: Dictionary = Data.GIANTS[k]; r.append([_pic(k), "**%s**" % g.name, _tech({tech = k}), _num(g.rate * 60.0), _num(g.cap), _goods(g.cost), _num(g.price)])
	r.append([_pic("thopter"), "**%s**" % Data.TECHS.thopter.name, _tech({tech = "thopter"}), "", "", _goods(Data.THOPTER.cost), _num(Data.THOPTER.price)])
	return _table(["", "Vehicle", "Research, rank", ">Manna a minute", ">Hold", "Parts", ">Talents"], r)
func _enemies() -> Array:
	return _table(["Enemy", ">Health", ">Damage", ">Reach, m", ">Run, m/s", "Halo", ">Counts as"], Data.ENEMIES.values().filter(func(e): return not e.has("captain") and e.name != Data.ENEMIES.works.name).map(func(e): return ["**%s**" % e.name, _num(e.hp), _num(e.dmg), _num(e.range), _num(e.speed), "yes" if e.shield else "", _num(e.cost)]))
func _houses() -> Array:
	return _table(["House", "Wants", "Sends most"], Data.HOUSES.map(func(h):
		var c: Array = h.comp.keys(); c.sort_custom(func(a, b): return h.comp[a] > h.comp[b]); return ["**%s**" % h.name, ", ".join(h.wants.map(func(k): return Data.ITEMS[k].name.to_lower())), ", ".join(c.map(func(k): return "%s %d%%" % [Data.ENEMIES[k].name.to_lower(), roundi(100.0 * h.comp[k] / h.comp.values().reduce(func(s, x): return s + x))]))]))
func _bonds() -> Array:
	var B := Data.BONDS; var l: Array = B.levels.keys(); l.reverse(); var does := {ally = "Sends fighters when another house raids you. No parties, no raids", friend = "No parties, no raids", neutral = "Parties, but no raids", hostile = "Parties and raids", sworn = "Parties and raids, sooner and %d%% larger" % roundi((B.large - 1.0) * 100.0)}
	return _table(["Level", ">From", "What the house does", ">Its contracts pay"], l.map(func(k): return ["**%s**" % B.names[k], _num(B.levels[k]), does[k], "×" + _num(B.pays.get(k, 1.0))]))
func _pacts() -> Array:
	var P := Data.PARLEY; var l := []
	for id: String in P.pacts:
		var p: Dictionary = P.pacts[id]; var x: Variant = p.cost; var c := ", ".join(["neutral", "hostile", "sworn"].map(func(k): return "%d for a %s" % [-x[k], {neutral = "neutral house", hostile = "hostile one", sworn = "sworn enemy"}[k]])) if x is Dictionary else "%+d" % -x
		l.append(["**%s**" % p.name, p.desc, "%s h" % _num(p.last / 3600.0), {sworn = "", neutral = "Neutral", friend = "Friend"}[p.from], c])
	return _table(["Pact", "What it does", ">Lasts", "They must be at least", "Points"], l)
func _demands() -> Array:
	var D := Data.DEMANDS; var F := Data.FEUDS; var p := func(x: float) -> String: return ("+" if x > 0.0 else "") + _num(x)
	var m := func(x: float) -> String: return "%s min" % _num(x / 60.0)
	return _table(["The house", "Your answer", ">Favour", ">Time to answer"], [
		["Greets you", "*Honour*", "%s, and %s with its rival" % [p.call(D.honour), p.call(D.rival.honour)], m.call(D.answer)], ["", "*Greet*", p.call(D.plain), ""], ["", "*Defy*", "%s, and %s with its rival" % [p.call(D.defy), p.call(D.rival.defy)], ""],
		["Demands goods or talents", "*Give*", p.call(D.give), m.call(D.time)], ["", "*Refuse*", p.call(D.refuse), ""], ["Demands, or asks for tribute", "*Remind them*, if they owe you a debt", "0", ""],
		["Greets you or demands", "none", p.call(D.silence), ""],
		["Asks for tribute", "*Give*", p.call(D.give), m.call(D.time)], ["", "*Refuse*, or none", "war", ""],
		["Claims a field", "*Help* one side", "%s, and %s with the other" % [p.call(F.stood), p.call(F.against)], m.call(D.time)], ["", "*Stand aside*", "%s with both" % p.call(F.aside), ""], ["", "none", "%s with both" % p.call(F.silence), ""]])
func _envoys() -> Array:
	var D := Data.ENVOYS; var caught := func(k: String) -> String: var c: float = D.jobs[k].catch; return "%d in 10" % roundi(c * 10.0) if c > 0.0 else "never"
	var does := {court = "+%s favour" % _num(D.court), learn = "a trait of the leader, or with both known a debt", sow = "their claim on a field of the house you choose"}
	return _table(["Job", "What you get", ">Caught"], D.jobs.keys().map(func(k): return ["**%s**" % D.jobs[k].name, does[k], caught.call(k)]))
func _oaths() -> Array:
	var D := Data.FEALTY; var p := func(x: float) -> String: return ("+" if x > 0.0 else "−") + _num(absf(x))
	return _table(["What happens", ">Loyalty"], [["A minute goes by, for an even-tempered leader", p.call(-D.fall)], ["You send them a gift", p.call(D.rise.gift)], ["You deliver a contract of theirs", p.call(D.rise.filled)], ["You take their side in a fight of two houses", p.call(D.rise.side)], ["You use up a debt they owe you", p.call(D.rise.debt)], ["A raid is beaten that their fighters helped against", p.call(D.rise.helped)], ["You take the side of the other house", p.call(D.against)], ["Their rival swears to you", p.call(D.rival)]])
func _crowns() -> Array:
	return _table(["Way", "What it takes", "First time", "Second time", "Third time"], Data.CROWNS.of.keys().map(func(k):
		return ["**%s**" % Data.CROWNS.of[k].name, Victories.need(k)] + range(1, 4).map(func(n): return Victories.says(k, n))))
## The rules of the council, each with where every kind of leader ranks it.
func _council() -> Array:
	var C := Data.COUNCIL; var aims: Array = C.likes.keys()
	return _table(["Rule", "What it does", "For you"] + aims.map(func(a): return ">" + String(Data.LEADERS.aims[a].name)), C.decrees.keys().map(func(k):
		var q: Dictionary = C.decrees[k]
		return ["**%s**" % q.name, q.say, "Good" if q.good else "Burden"] + aims.map(func(a): return str(C.likes[a].find(String(k)) + 1))))
## What a leader counts for more or less, and how many times.
const DEEDS := {gift = "gifts", filled = "contracts you deliver", failed = "contracts you miss", charter = "charters", dig = "loads you dig by hand", giant = "giants on his land", load = "autopilot loads", works = "broken works", stronghold = "broken fortresses", lower = "everything that costs you favour", heal = "how fast wrongs fade"}
const DEALS := {goods = "goods you give", give = "talents you give", passage = "what Right to dig costs", oath = "your broken word"}
func _counts(d: Dictionary, words: Dictionary) -> String: return ", ".join(d.keys().map(func(k): return "%s ×%s" % [words[k], _num(d[k])]))
func _aims() -> Array:
	return _table(["He is", "What you notice", "Deeds count", "In a bargain"], Data.LEADERS.aims.values().map(func(d): return ["**%s**" % d.name, d.text, _counts(d.does, DEEDS), _counts(d.deals, DEALS)]))
func _traits() -> Array:
	var l := Data.LEADERS.traits.values()
	return _table(["Trait", "What you notice", "In numbers"], l.map(func(d): return ["**%s**" % d.name, d.text, _counts(d.does, DEEDS) if d.has("does") else "keeps his word %d times in 100" % roundi(d.word * 100.0) if d.has("word") else "what it takes until his house raids ×%s" % _num(snappedf(1.0 / d.nerve, 0.01))]))
func _favour() -> Array:
	var B := Data.BONDS; var what := {gift = "Send a gift", filled = "Deliver a contract", load = "Loads that autopilots bring home, all together", dig = "Dig a load with a [harvester](harvesters.md) you drive", wreck = "Tie a lost harvester to yours", giant = "Set a [giant](giants-and-flight.md) digging", charter = "Buy a [charter](manna-and-ranks.md#fields)", works = "Break [manna works](held-ground.md#manna-works)", stronghold = "Break a [fortress](held-ground.md#the-fortresses)", failed = "Miss the time of a contract you accepted"}
	var whose := {gift = "the house you send it to, and its rival %s" % _num(B.rival), filled = "the house that made the offer, and its rival %s" % _num(B.rival), failed = "the house that made the offer", wreck = "the house of the nearest field", works = "the house whose works they are", stronghold = "the house that holds it"}
	return _table(["What you do", ">Change", "With whom"], what.keys().map(func(k): return [what[k], ("+" if B[k] > 0.0 else "") + _num(B[k]) + (", once in %d minutes at most" % roundi(B.loads / 60.0) if k == "load" else ""), whose.get(k, "the house of the field")]))
## What broken manna works give with a full store, by field.
func _works() -> Array:
	var D := Data.DIGGINGS; var rows := []
	for i in D.fields.size(): rows.append([Data.ERGS[D.fields[i]].name, _num(D.hp[i])] + D.pay.keys().map(func(k): return _num(D.pay[k][i])))
	return _table(["Field", ">Health"] + D.pay.keys().map(func(k): return ">" + String(Data.ITEMS[k].name)), rows)
func _gifts() -> Array: return _table(["Gift", "For good"], Data.FRUIT.gifts.values().map(func(d): return ["**%s**" % d.name, _gain(d.say, d.gain)]))
func _curses() -> Array: return _table(["", "Curse", "While it lasts"], Data.FRUIT.curses.keys().map(func(k): var d: Dictionary = Data.FRUIT.curses[k]; return [_pic("curse_" + k, 32), "**%s**" % d.name, d.say]))
func _jars() -> Array: return _table([">From rank", "In the jars"], Data.VISIONS.wheels.gives.map(func(q): return [_num(q[0]), _goods(q[1])]))
func _wonders() -> Array: return _table(["", "Wonder", "Offering", ">Minutes"], Data.WONDERS.keys().map(func(k): var d: Dictionary = Data.WONDERS[k]; return [_pic("wonder_" + k), "**%s**" % d.name, _goods(d.cost), _num(d.last / 60.0)]))
func _covenants() -> Array: return _table(["Covenant", "In the next garden"], Data.COVENANTS.values().map(func(d): return ["**%s**" % d.name, d.say]))
func _seasons() -> Array: return _table(["Season", "What it brings"], Data.SEASONS.rows.values().map(func(d): return ["**%s**" % d.name, d.say]))
func _beasts() -> Array: return _table(["", ">Group", ">Runs, m/s", "Once tame"], Data.BEASTS.keys().map(func(k): var d: Dictionary = Data.BEASTS[k]; return [_pic("beast_" + k, 72), "%d to %d" % d.group, _num(d.run), (d.say % "It").replace("It follows you. ", "")]))
func _deeds() -> Array: return _table(["Deed", "How"], Data.ACHIEVEMENTS.values().filter(func(d): return not d.has("secret")).map(func(d): return ["**%s**" % d.name, d.desc]))
func _secrets() -> Array: return _table(["Deed", "How"], Data.ACHIEVEMENTS.values().filter(func(d): return d.has("secret")).map(func(d): return ["**%s**" % d.name, d.desc]))
func _crews() -> Array:
	return _table(["", ">Raids reckon with", ">Manna in the garden", ">Talents for research, charters", ">Raids", ">Harvesters"], PLAYED.map(func(i): var c: Dictionary = Data.CREWS[i]; return ["**%s**" % c.name, c.players, _num(_reserve(i)), "×" + _num(c.cost), "×" + _num(c.raid), c.fleet]))
func _guide() -> Array:
	var keys := {build = "B", hit = "left mouse", use = "E", market = "P", swap = "1", plant = "H", auto = "F"}
	return _table([">Step", "Do", "Why"], range(Data.OBJECTIVES.size()).map(func(i): var d: Dictionary = Data.OBJECTIVES[i]; return [i + 1, d.text.format(keys), d.why.format(keys)]))
func _boons() -> Array:
	var names := {crooked = "The crooked serpent"}; for i in Keeps.IDS.size(): names[Keeps.IDS[i]] = Data.KEEPS.captains[i]
	return _table(["Beaten", "Once", "Twice", "Three times"], Data.BOONS.of.keys().map(func(k): return ["**%s**" % names[k]] + range(1, 4).map(func(n): return Boons.says(k, n))))
func _temple() -> Array:
	return _table([">", "Stage"] + PLAYED.map(func(c): return Data.CREWS[c].name), range(Data.TEMPLE.stages.size()).map(func(i): return [i + 1, "**%s**" % Data.TEMPLE.stages[i].name] + PLAYED.map(func(c): return _goods(Data.temple_cost(i, c)))))
func _blessings() -> Array: return _table(["Gift", "For good"], Data.TEMPLE.gifts.keys().map(func(k): return ["**%s**" % Data.TEMPLE.gifts[k].name, Data.temple_says(k)]))
func _ashore() -> Array:
	var from: int = Data.TECHS.ships.level; return _table(["Rank"] + [from, 6, 8, 10, 12, 14, 16].map(func(l): return ">%d" % l), PLAYED.map(func(c): return [Data.CREWS[c].name] + [from, 6, 8, 10, 12, 14, 16].map(func(l): return _num(roundf(Data.ashore(l, c))))))
func _ark() -> Array: return _table([">Storey", "Goods"], range(Data.ARK.storeys.size()).map(func(i): return [i + 1, _goods(Data.ARK.storeys[i])]))
func _deck() -> Array: return ["", ", ".join(Data.DECK_MAY.map(func(k): return "%s %s" % [_pic(k, 28), Data.BUILDINGS[k].name])) + ".", ""]
func _settings() -> Array:
	var d: Dictionary = load("res://scripts/client/settings.gd").DEFS
	return _table(["Page", "Option", ""], d.values().map(func(o): return [o[1], "**%s**" % o[0], o[6].format({talk = "N"})]))
func _press() -> Array: return _table(["Makes", "Out of", ">Seconds"], Data.PRESS.keys().map(func(k): return [_goods({k: Data.PRESS_MAKES}), _goods(Data.PRESS[k]), _num(Data.PRESS_TIME)]))
