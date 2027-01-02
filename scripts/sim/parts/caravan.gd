class_name Caravan extends Part
## Merchants camped somewhere in the garden. Whoever brings them a sample of one thing raises its price, and they move on. Never the same
## thing twice in a row, or a crew could live off one. The numbers are `Data.CARAVAN`.

const C := Data.CARAVAN; const SLACK := 2.0; const TRIES := 200; const GIVE_UP := 6000   ## SLACK: metres more than the client allows itself, for it is a moment ahead. TRIES: places looked at in a second, GIVE_UP: after so many the place they left will do again
var at := Vector2.INF              ## where they are, INF: nowhere
var last := ""                     ## the item they had last
var camps := 0                     ## how many there have been
var _from := Vector2.INF           ## the camp before this one
var _next := 0; var _bare := []    ## the next place to look at, and the row in `Factory.keep_out`

# ---------------------------------------------------------------- what a sample does
## The price after it. cost: `Data.CREWS`, people: how many are here.
static func lifted(price: float, value: float, cost: float, people: int) -> float:
	return maxf(price, minf(value * C.high, price * exp(C.lift / (cost * pow(maxi(1, people), C.crowd)))))
## Which of the things in a pack to give, "" for none: the one that has the most to gain. The client asks the same.
static func pick(pack: Dictionary, last_: String, value: Callable, price: Callable, cost: float, people: int) -> String:
	var best := ""; var most := 0.0001
	for k: String in pack:
		if k == last_ or pack[k] < C.sample or not Data.ITEMS.has(k) or k in Data.SPOILS: continue
		var now: float = price.call(k); var gain: float = (lifted(now, value.call(k), cost, people) - now) * float(Data.ITEMS[k].depth); if gain > most: most = gain; best = k
	return best
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act == "sample" and a and a[0] is String: _sample(p, a[0])
	return act == "sample"
func _sample(p: Sim.P, k: String) -> void:
	if not at.is_finite() or not Data.ITEMS.has(k) or k in Data.SPOILS or k == last or p.dead > 0.0 or p.on != 0 or not s.afoot(p) or p.p2().distance_to(at) > C.reach + SLACK or p.pack.get(k, 0) < C.sample: return
	var now := s.market.price(k); var to := lifted(now, s.market.value(k) * minf(1.0, s.market.season(k)), s.cost_mul(), s.players.size())
	if to <= now * 1.0001: s.toast("It cannot sell for more", "bad", p.peer); return
	p.pack[k] -= C.sample; if p.pack[k] <= 0: p.pack.erase(k)
	s.glut[k] = s.glut.get(k, 0.0) - s.market.depth(k) * log(to / now); last = k
	s.toast("%s sampled %s: ◎ %.2f → %.2f" % [p.name, Data.ITEMS[k].name, now, to], "good"); s.happen("sample", p.name, [k]); move_on()

# ---------------------------------------------------------------- where they are
func second() -> void:
	if s.ending(): _lift(); return
	if not at.is_finite() and s.level >= C.level and s.players: _look()
func _lift() -> void: s.fac.keep_out.erase(_bare); at = Vector2.INF; _next = 0
func _pitch(q: Vector2) -> void: at = q; _bare = [q, C.room, "The merchants are camped here"]; s.fac.keep_out.append(_bare)
func move_on() -> void: _from = at; _lift(); _look()
## So many places at a time, one lot a second. Flat rock that nobody holds is rare, about one place in two thousand, so it goes on looking ever closer.
func _look() -> void:
	var h := s.home()
	for i in TRIES:
		var k := _next + camps * 131 + s.seed % 4096; _next += 1
		var q := h + Vector2.from_angle(k * 2.399963) * lerpf(C.near, C.far, fposmod(k * 0.7548777, 1.0)); if not _good(q): continue
		if camps == 0: s.toast("Merchants are here: %d of one thing lifts its price" % C.sample, "info", 0, q)
		camps += 1; _pitch(q); return
	if _next % GIVE_UP == 0: _from = Vector2.INF
func _good(q: Vector2) -> bool:
	if not s.terrain.is_rock(q.x, q.y) or maxf(absf(q.x), absf(q.y)) > Data.WORLD * 0.5 - 60.0 or _from.is_finite() and q.distance_to(_from) < C.apart or s.fac.kept(q) or s.parts.strongholds.near(q, Data.HELD.merchants): return false
	var lo := INF; var hi := -INF
	for i in 9:
		var o := q + (Vector2.from_angle(i * TAU / 8.0) * 5.0 if i else Vector2.ZERO); var y := s.terrain.bed_height(o.x, o.y); lo = minf(lo, y); hi = maxf(hi, y)
		if hi - lo > C.flat or not s.terrain.is_rock(o.x, o.y) or s.terrain.wet(o.x, o.y): return false
	return s.parts.fruit.is_free(q)   # nothing built, parked, broken or to be dug there

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary: return {at = at, last = last} if at.is_finite() else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return {at = at, last = last, camps = camps} if camps else {}
func take(d: Dictionary) -> void:
	_lift(); _from = Vector2.INF; last = d.last if d.get("last") is String and Data.ITEMS.has(d.last) else ""; camps = d.camps if d.get("camps") is int and d.camps > 0 else 0
	if camps and d.get("at") is Vector2 and d.at.is_finite() and maxf(absf(d.at.x), absf(d.at.y)) < Data.WORLD * 0.5: _pitch(d.at)
