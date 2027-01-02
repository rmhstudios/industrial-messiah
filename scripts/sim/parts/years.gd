class_name Years extends Part
## Seven fat years and seven lean ones, foretold in a dream to whoever wakes in bed (Genesis 41). Two goods are worth little first and several
## times their value afterwards. Without a dream nothing comes. The numbers are `Data.YEARS`, the words `Verses.DREAMS`.

const C := Data.YEARS; const PHASES := ["told", "fat", "lean"]
var phase := ""                    ## "told": dreamed and still to come, "fat", "lean", or nothing
var time_left := 0.0                ## seconds of it
var wait := -1.0                   ## seconds until a dream may come, below 0: the crew has not reached the rank
var goods: Array = []              ## what it is about
var signs: Array = []              ## which riddle stood for each of them
var who := ""                      ## who dreamed it
var thin := 1.0                    ## how much of a good starving houses can pay for, against other times. Everybody is told, for `Sim.market.depth` hangs on it
var dreams := 0                    ## how many there have been. With the seed of the world it says what comes next
var _woke := {}                    ## peer -> seconds until they remember what they dreamed

# ---------------------------------------------------------------- what it does to a price
static func times(phase_: String) -> float: return C.fat if phase_ == "fat" else C.lean if phase_ == "lean" else 1.0
func season(item: String) -> float: return times(phase) if item in goods else 1.0
## The more people there are, the more they could bring, and the less it takes of each.
static func buys(people: int) -> float: return C.thin / pow(maxi(1, people), C.crowd)
func deep(item: String) -> float: return thin if phase == "lean" and item in goods else 1.0
## Those whose price is another one just now.
func moved() -> Array: return goods if phase in ["fat", "lean"] else []

# ---------------------------------------------------------------- the dream
## What the crew has made enough of, in the order of `Data.ITEMS`.
func known() -> Array: var made := s.fac.made; return Data.ITEMS.keys().filter(func(k): return Verses.DREAMS.has(k) and made.get(k, 0) >= C.made)
func ready() -> bool: return phase == "" and wait == 0.0 and not s.calm() and known().size() >= C.goods
## Somebody woke in bed: they rose after a fall, or came into the world. `slept`: they lay down for it, see `Sim.beds`.
func woke(p: Sim.P) -> void: _woke[p.peer] = C.wake
func slept(p: Sim.P) -> void: if ready(): _woke[p.peer] = minf(1.0, _woke.get(p.peer, 1.0))
func joined(p: Sim.P) -> void: woke(p)
func left(p: Sim.P) -> void: _woke.erase(p.peer)
## Another machine took over: they were awake all the while. Who had fallen rises over there, and that counts.
func luggage(p: Sim.P) -> Dictionary: return {up = true} if p.dead <= 0.0 else {}
func unpack(p: Sim.P, d: Dictionary) -> void: if d.get("up") is bool and d.up: _woke.erase(p.peer)
## Always the same for the same dream of the same world.
func _dice() -> RandomNumberGenerator: var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, dreams, "years"]); return r
func dream(p: Sim.P) -> void:
	var r := _dice(); var l := known(); var fresh := l.filter(func(k): return not k in goods); if fresh.size() >= C.goods: l = fresh   # not the same ones again
	goods = []; signs = []; for i in C.goods: var k: String = l.pop_at(r.randi() % l.size()); goods.append(k); signs.append(r.randi() % Verses.DREAMS[k].size())
	who = p.name; dreams += 1; phase = "told"; time_left = C.soon; _woke.clear()
	s.emit.call("dream", [goods.duplicate(), signs.duplicate()], p.peer)
	for q: Sim.P in s.players.values(): if q != p: s.toast("%s dreamed of years to come. The market has the dream" % who, "faith", q.peer)
	s.happen("dreamed", who)

# ---------------------------------------------------------------- the years
## On the day of rest they stand still, and the flood ends them.
func second() -> void:
	if s.ending(): _over(); wait = -1.0; return
	if s.resting(): return
	if phase != "":
		time_left -= 1.0; if time_left <= 0.0: next_phase()
		return
	if s.level < C.level: _woke.clear(); return
	if wait < 0.0: var f: Vector2 = C.first; wait = _dice().randf_range(f.x, f.y)
	wait = maxf(0.0, wait - 1.0); var may := ready()
	for k: int in _woke.keys():
		var p: Sim.P = s.players.get(k); if p == null or p.dead > 0.0: _woke.erase(k); continue
		_woke[k] -= 1.0; if _woke[k] > 0.0: continue
		_woke.erase(k); if may: dream(p); return
func next_phase() -> void:
	match phase:
		"told": phase = "fat"; time_left = C.seven; s.toast("Seven fat years begin. The market shows what the houses have too much of", "faith")
		"fat":
			phase = "lean"; time_left = C.seven; thin = buys(s.players.size()); _pour(thin)
			s.toast("Seven lean years begin. The houses starve for %s" % Part.names(goods.map(func(k): return String(Data.ITEMS[k].name).to_lower())), "faith"); s.happen("famine", "", goods.duplicate())
		"lean": _over(); s.toast("The lean years are over", "faith")
## What was sold before counts for as much of the price as it did.
func _pour(k: float) -> void: for g in goods: if s.glut.has(g): s.glut[g] *= k
func _over() -> void:
	if phase == "": return
	if phase == "lean": _pour(1.0 / thin)
	thin = 1.0
	phase = ""; time_left = 0.0; who = ""; signs = []; var f: Vector2 = C.rest; wait = _dice().randf_range(f.x, f.y)   # `goods` stay: the next dream is about others

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary: return {phase = phase, left = time_left, who = who, goods = goods, signs = signs, thin = thin} if phase != "" else {sleep = true} if ready() else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return {phase = phase, left = time_left, wait = wait, goods = goods.duplicate(), signs = signs.duplicate(), who = who, thin = thin, dreams = dreams} if wait >= 0.0 or phase != "" else {}
func take(d: Dictionary) -> void:
	phase = ""; time_left = 0.0; goods = []; signs = []; who = ""; thin = 1.0; var most := maxf(C.first.y, C.rest.y); dreams = d.dreams if d.get("dreams") is int and d.dreams > 0 else 0; wait = Passing.num(d.get("wait"), -1.0, most, -1.0)
	if d.get("goods") is Array: for k in d.goods: if k is String and Verses.DREAMS.has(k) and not k in goods and goods.size() < C.goods: goods.append(k)
	if not d.get("phase") in PHASES or goods.size() < C.goods or not d.get("signs") is Array or d.signs.size() != goods.size(): return
	for i in goods.size(): if not d.signs[i] is int or d.signs[i] < 0 or d.signs[i] >= Verses.DREAMS[goods[i]].size(): return
	signs = d.signs.duplicate()
	phase = d.phase; thin = Passing.num(d.get("thin"), buys(Data.MAX_PLAYERS), C.thin, C.thin) if phase == "lean" else 1.0; time_left = Passing.num(d.get("left"), 0.0, C.soon if phase == "told" else C.seven, 0.0); who = d.who.left(24) if d.get("who") is String else ""
