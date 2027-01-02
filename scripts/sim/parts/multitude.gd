class_name Multitude extends Part
## The pilgrims as people: whom they look up to, whom they walk behind and what they carry home for them. Where each of them stands and what
## they do there is reckoned on every machine by itself, see native/src/crowd.rs, from the few values in `multi`. Nothing is sent per person.
## Nobody is ever told whom they follow or why. Numbers: `Data.MULTITUDE`.

const M := Data.MULTITUDE
const LOOK := 0.5                 ## seconds between two looks at where the one they follow is
const CALM := 5.0                 ## seconds without danger until they come out again
const FAINT := 0.5                ## a deed that has faded this far is forgotten
const SHOWN := 240                ## no more of them are ever seen
const STEP := 0.5                 ## metres between two points of the way they walk behind, as on every machine
const WAY := 40                   ## and how many of them somebody who joins is told, more than the last row needs

var love := {}                    ## name -> how much they think of them
var best := ""                    ## whom they look up to
var lead := 0                     ## the peer they walk behind, 0: nobody
var from := PackedInt32Array()    ## whose ten walk along, as places in `shrines`
var since := 0.0                  ## `s.time` when they began to
var alarm := false
var dark := false                 ## a plague of darkness: they stand where they are, and time stands still for them
var behind := 0.0                 ## seconds they stood so, in all. That much their time is behind that of the world
var home := 0: set = _settle      ## pilgrims without a shrine, who live at the cottage
var shrines := PackedVector2Array()   ## where they are seen: ten at each, the same place as often as there are tens
var _ids := []; var _with := []   ## what `shrines` and `from` are: ids of buildings, below 0 the tens at the cottage
var _fed := {}                    ## id of a shrine -> when they last ate there
var _own := {}                    ## peer -> {item: how many of it in their pack they took out of a store}. Those stay there until they are used up or put in, whoever walks along, or nobody could fetch anything
var _way := PackedVector2Array()  ## where whom they follow went, the last place first
var _brought := {}                ## item -> how many went to the stores since whoever they carry for, `_whose`, last read of it, at `_said`
var _whose := 0; var _said := -INF
var _tally := {}                  ## name -> raiders they felled in this raid
var blamed := ""                   ## who bore the blame when they last looked
var _rest := 0.0; var _calm := 0.0; var _look := 0.0; var _haul := 0.0
var _told := [0, PackedVector2Array(), 0, PackedInt32Array(), 0.0, false, PackedInt32Array(), false]

func followers() -> int: return mini(M.most, M.each * from.size())
func _settle(n: int) -> void:
	home = n; if s: s.construction.recount()

# ---------------------------------------------------------------- whom they look up to
## What a deed gives beyond the top is taken from whoever else has some. Otherwise nobody could get past somebody who keeps near it.
func praise(name: String, n: float) -> void:
	if name == "" or s.ending(): return   # their garden goes under, and in the next one they know nobody yet
	var to: float = love.get(name, 0.0) + n; love[name] = clampf(to, -M.top, M.top); var over: float = to - M.top; if over <= 0.0: return
	for o: String in love: if o != name and love[o] > 0.0: love[o] = maxf(0.0, love[o] - over)
func _named(name: String) -> Sim.P:
	for p: Sim.P in s.players.values(): if p.name == name: return p
	return null
## Metres to the nearest shrine where some of them are.
func _off(at: Vector2) -> float:
	var d := INF; for q in shrines: d = minf(d, q.distance_to(at))
	return d
func heard(what: String, who: String, data: Array) -> void:
	match what:
		"felled":
			if who != "": _tally[who] = _tally.get(who, 0) + 1
			if data and (data[0] == "champion" or Data.ENEMIES.get(data[0], {}).get("lead", false)): praise(who, M.points.felled)
		"raid": _tally.clear()
		"raid_lost": _tally.clear()
		"raid_won":   # all of them won it, so it is theirs who did most, or nobody would ever lead
			for n: String in _tally: if _tally[n] == _tally.values().max(): praise(n, M.points.raid_won)
			_tally.clear()
		"parry", "fed": var p := _named(who); if p and _off(p.p2()) <= M.near: praise(who, M.points[what])   # not told of far away
		"rank":
			var near: Sim.P = null; var bd := INF
			for p: Sim.P in s.players.values(): var d := _off(p.p2()); if p.dead <= 0.0 and d < bd: bd = d; near = p
			if near: praise(near.name, M.points.rank)
		"worm_ridden", "called": praise(who, M.points[what])
		"friend_sold": if data and data[0] is String: praise(data[0], M.points.sold)
func _fade() -> void:
	for n: String in love.keys(): love[n] *= pow(0.5, 1.0 / M.half); if absf(love[n]) < FAINT: love.erase(n)
## Whoever is ten ahead of everybody else. They keep to them until another is.
func _choose() -> void:
	var first := ""; var most := -INF; var runner_up := -INF
	for p: Sim.P in s.players.values():
		var n: float = love.get(p.name, 0.0); if n > most: runner_up = most; most = n; first = p.name
		else: runner_up = maxf(runner_up, n)
	if most >= M.lead and most >= runner_up + M.lead: best = first
	elif _named(best) == null or love.get(best, 0.0) < M.lead: best = ""

func second() -> void:
	var g: Part = s.parts.get("scapegoat"); var goat: String = g.goat if g else ""; if goat != blamed: blamed = goat; praise(goat, M.points.goat)
	_fade(); _choose(); _gather(); _tell()

# ---------------------------------------------------------------- where they are, and behind whom
## They come to a shrine that says 10 of 10. Those of withered ones still count for the machines, see `Land.house`, but are not seen.
func _gather() -> void:
	var all: Array = s.fac.of("shrine").duplicate(); all.sort_custom(func(a, b): return a.id < b.id); var ids := []; var at := PackedVector2Array()
	for b: Factory.B in all: var v: float = s.parts.land.at(b.center()); if Land.house(v) >= M.each or b.id in _ids and v >= M.gone: ids.append(b.id); at.append(b.center())
	@warning_ignore("integer_division")
	for i in mini(home, SHOWN) / int(M.each): ids.append(-1 - i); at.append(s.home())
	_ids = ids; shrines = at; _with = _with.filter(func(bid): return bid in ids); _join(null)
	for bid in _fed.keys(): if not s.fac.all.has(bid): _fed.erase(bid)
	if lead and _with.is_empty(): _end(0.0)
## The tens whose shrine they pass come along. Places in `shrines` change when one is built or withers, so they are found anew.
func _join(p: Sim.P) -> void:
	if p: for i in shrines.size(): if _with.size() * M.each < M.most and shrines[i].distance_to(p.p2()) <= M.call and not _ids[i] in _with: _with.append(_ids[i])
	from = PackedInt32Array(_with.map(func(bid): return _ids.find(bid)))
## Raiders, and serpents that are up. Neither whom somebody rides, nor those of a game.
func _foes() -> PackedVector2Array:
	var l := PackedVector2Array(); for e: Sim.Ent in s.ents.values(): if (e.kind == "enemy" or e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["emerge", "circle", "leave"]) and e.sub not in Data.LENT and not Strongholds.idle(e): l.append(e.pos)
	return l
## Up on the deck of a giant. They wait for them on the ground, where that one went up.
func _above(p: Sim.P) -> bool: return p.peer == lead and Village.up(p)
## Can anybody walk behind them, there and now?
func _leads(p: Sim.P, foes: PackedVector2Array) -> bool:
	var up := _above(p); var at := _way[0] if up else p.p2()
	return p.dead <= 0.0 and (up or s.afoot(p) and p.on == 0) and not s.parts.games.plays(p) and s.parts.land.at(at) > M.withered and NativeFoes.nearest(foes, at, M.foe) < 0
func _walk() -> void:
	var foes := _foes(); for q in foes: if NativeFoes.nearest(shrines, q, M.alarm) >= 0: _calm = CALM; break
	alarm = _calm > 0.0; var p: Sim.P = s.players.get(lead)
	if lead:
		if p == null or p.name != best or s.ending(): _end(0.0)
		elif dark: pass   # they see neither whom they follow nor any danger, and stand there until it is light
		elif s.time - since >= M.time - 0.001: _end(M.rest)
		elif alarm or not _leads(p, foes): _end(M.pause)
		elif not _above(p): _join(p)
	if lead == 0 and best != "" and _rest <= 0.0 and not alarm and not dark and not s.ending():
		p = _named(best); if p and _leads(p, foes): _join(p); if from: lead = p.peer; since = s.time; _haul = 0.0; _way = PackedVector2Array([p.p2(), p.p2() + Vector2(sin(p.yaw), cos(p.yaw)) * STEP])
	_tell()
func _end(rest: float) -> void: _way.clear(); lead = 0; since = 0.0; _with = []; from = PackedInt32Array(); _rest = maxf(_rest, rest)
func left(p: Sim.P) -> void:
	_own.erase(p.peer); if p.peer == _whose: _brought.clear()
	if p.name == best: best = ""
	if p.peer == lead: _end(0.0); _tell()

func tick(dt: float) -> void:
	if dark: behind += dt
	if dark != s.parts.plagues.is_plague("darkness"): dark = not dark; _tell()
	_rest = maxf(0.0, _rest - dt); _calm = maxf(0.0, _calm - dt); _look += dt; if _brought and s.time - _said >= M.told: _say()
	if _look >= LOOK - 0.001: _look = 0.0; _walk()
	for k: int in _own.keys(): _less(k)
	if lead == 0 or dark: return
	var p: Sim.P = s.players[lead]; if _above(p): return
	var d := _way[0].distance_to(p.p2())
	if d > M.call: _end(M.pause); _tell(); return   # set down somewhere else. Nobody would be there to carry
	if d >= STEP: _way.insert(0, p.p2()); if _way.size() > WAY: _way.resize(WAY)
	_haul += dt; if _haul >= M.every - 0.001: _haul = 0.0; _carry(p)

# ---------------------------------------------------------------- what they do for them, and what for them
func took(p: Sim.P, item: String, n: int) -> void: var o: Dictionary = _own.get_or_add(p.peer, {}); o[item] = o.get(item, 0) + n
func put(p: Sim.P) -> void: _own.erase(p.peer)
func luggage(p: Sim.P) -> Dictionary: return {own = _own[p.peer].duplicate()} if _own.has(p.peer) else {}
func unpack(p: Sim.P, d: Dictionary) -> void: var o := Passing.pack(d.get("own")); if o: _own[p.peer] = o
## What is no longer in the pack is not kept there either. What they gathered goes first.
func _less(peer: int) -> void:
	var p: Sim.P = s.players.get(peer); var o: Dictionary = _own[peer]
	for k in o.keys(): o[k] = mini(o[k], p.pack.get(k, 0) if p else 0); if o[k] <= 0: o.erase(k)
	if o.is_empty(): _own.erase(peer)
## One thing each, and nobody carries a burden on the day of rest. What the stores have no room for stays where it is, and so much raw manna as a beast asks for.
func _carry(p: Sim.P) -> void:
	if followers() < M.help or p.dead > 0.0 or s.resting(): return
	var b := s.fac.store_near(p.p2(), M.reach); if b == null: return
	var free := followers(); var own: Dictionary = _own.get(p.peer, {}); var item := ""; var most := 0
	for k: String in Data.KEYS:
		var n: int = mini(free, p.pack.get(k, 0) - maxi(own.get(k, 0), Data.HERD.price if k == "raw_spice" else 0)); if n > 0: n = s.economy.deposit(k, n)
		if n <= 0: continue
		p.pack[k] -= n; free -= n; if p.pack[k] <= 0: p.pack.erase(k)
		if n > most: most = n; item = k
		if _whose != p.peer: _say(); _whose = p.peer
		_brought[k] = _brought.get(k, 0) + n
	if most: s.emit.call("bring", [item, followers() - free, b.center()], 0)
## A line for whoever they carry for, on all of it together. The first at once, the next ones not before `told` seconds are over.
func _say() -> void:
	if _brought.is_empty(): return
	var l := _brought.keys(); l.sort_custom(func(a, b): return _brought[a] > _brought[b]); var t := l.slice(0, 4).map(func(k): return "%d %s" % [_brought[k], Data.ITEMS[k].name.to_lower()]); if l.size() > 4: t.append("more")
	_brought.clear(); _said = s.time; s.toast("Carried to the stores: " + Part.names(t), "info", _whose)
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "feed": return false
	var b: Factory.B = s.fac.all.get(a[0]) if a and a[0] is int else null
	if b == null or b.type != "shrine" or p.dead > 0.0 or not s.afoot(p) or p.on or Factory.gap(b, p.p2()) > (12.0 if s.trust else 6.0): return true
	if s.ending(): s.toast("Pilgrims cannot eat during the flood", "bad", p.peer); return true
	if b.id not in _ids: _gather()   # it may have been built just now
	if b.id not in _ids: s.toast("Pilgrims do not eat on withered land. Heal it first", "bad", p.peer); return true
	if s.time - _fed.get(b.id, -INF) < M.fed: s.toast("They have already eaten", "bad", p.peer); return true
	var cost := {canned = M.feed}; if s.economy.lacks(p, cost): return true
	s.economy.pay(cost); _fed[b.id] = s.time; s.toast("%s fed the multitude" % p.name, "faith"); s.happen("fed", p.name); _tell(); return true

# ---------------------------------------------------------------- into the next garden
## Those at the cottage may come along again, too.
func cargo() -> Array: _gather(); return _ids.map(func(i): return {kind = "pilgrim", id = str(i), name = "Ten pilgrims", icon = "shrine", data = null})
func unload(_r: Dictionary) -> void: home = mini(home + int(M.each), SHOWN)

# ---------------------------------------------------------------- told and kept
## [how many are seen, `shrines`, `lead`, `from`, `since`, what time it is, `alarm`, ids of the shrines that have eaten, `behind`, `dark`]
func _multi() -> Array: return [shrines.size() * int(M.each), shrines, lead, from, since, s.time, alarm, PackedInt32Array(_fed.keys().filter(func(bid): return s.time - _fed[bid] < M.fed)), behind, dark]
func _tell() -> void:
	var m := _multi(); var now := m.duplicate(); now.remove_at(8); now.remove_at(5); if now == _told: return
	_told = now; s.emit.call("multi", m, 0)
## way: only while they follow somebody, or their rows would stand elsewhere than on the other machines
func hello(_p: Sim.P) -> Dictionary: _gather(); return {m = _multi(), way = _way} if lead else {m = _multi()}
func renamed(old: String, now: String, shared: bool) -> void:
	if shared: return
	for d: Dictionary in [love, _tally]: Part.pass_on(d, old, now, func(a, b): return maxf(a, b))
	if blamed == old: blamed = now
func keep() -> Dictionary: return {love = love.duplicate(), home = home} if love or home else {}
func take(d: Dictionary) -> void:
	love = {}; if d.get("love") is Dictionary: for n in d.love: var v: Variant = d.love[n]; if (n is String or n is StringName) and n != "" and (v is float or v is int) and is_finite(v): love[str(n)] = clampf(float(v), -M.top, M.top)
	home = clampi(d.home, 0, SHOWN) if d.get("home") is int else 0; blamed = s.parts.scapegoat.goat   # they knew that before
