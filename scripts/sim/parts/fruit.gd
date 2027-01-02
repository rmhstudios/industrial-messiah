class_name Fruit extends Part
## The forbidden fruit: one tree near the landing, one fruit at every rank. Whoever bites first gives everybody a gift for good and a
## curse for a while. What they do is in `Data.FRUIT`, how it acts on the world in `Sim.mod`.

const RING := 24                   ## how many places it looks at on every ring around home
const ASIDE := deg_to_rad(65.0)   ## how far the bough points past home: whoever leaves the house sees the fruit clear of the trunk, and from most sides it does not hang before a wall
const BOUGH := Vector2(2.4, 2.6)   ## where the low bough that bears the fruit ends, seen from the trunk in the model

var at := Vector2.INF              ## not finite: no free ground yet
var turn := 0.0
var hang := []                     ## [gift, curse, rank that ripened it]
var eaten := {}                    ## gift -> how often
var curses := {}                   ## curse -> seconds left
var _bare := []                    ## its square in Factory.keep_out
var _next := -1; var _wait := 0    ## the place it looks at next while it searches for ground, else -1, and seconds since it last did

## [gift, curse], or [] when every gift was eaten as often as it can be. Like a shuffled pack: none comes again before all have come.
static func draw(rng: RandomNumberGenerator, had: Dictionary) -> Array:
	var gifts: Array = Data.FRUIT.gifts.keys(); var least: int = gifts.map(func(k): return had.get(k, 0)).min(); if least >= Data.FRUIT.most: return []
	gifts = gifts.filter(func(k): return had.get(k, 0) == least)
	var gift := str(gifts[rng.randi() % gifts.size()]); var bad: Array = Data.FRUIT.curses.keys().filter(func(k): return not [gift, str(k)] in Data.FRUIT.never)   # keys are StringNames, and in a list those are no Strings
	return [gift, str(bad[rng.randi() % bad.size()])]
## What gifts and running curses make of a key in `Data.MODS`.
static func of(had: Dictionary, running: Dictionary, key: String) -> float:
	var r := 1.0
	for k in had: if Data.FRUIT.gifts[k].key == key: r += had[k] * Data.FRUIT.gifts[k].gain
	for k in running: r *= Data.FRUIT.curses[k].mods.get(key, 1.0)
	return r
## A curse that rests does not act either.
func mod(key: String) -> float: return 1.0 if key == "wane" else of(eaten, curses if s.mod("wane") > 0.0 else {}, key)

## A gift without fruit or curse. False when there is no more of it. The one that hangs is spoken for.
func give(gift: String) -> bool:
	if not Data.FRUIT.gifts.has(gift) or eaten.get(gift, 0) + int(not hang.is_empty() and hang[0] == gift) >= Data.FRUIT.most: return false
	eaten[gift] = eaten.get(gift, 0) + 1; s.mods_changed(); return true

func cargo() -> Array: return eaten.keys().filter(func(k): return eaten[k] > 0).map(func(k): return {kind = "gift", id = String(k), name = Data.FRUIT.gifts[k].name, icon = "blessing", data = null})
func unload(r: Dictionary) -> void: give(r.id)

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "bite": return false
	if p.dead > 0.0 or p.vehicle or p.worm or p.on > 0 or a.is_empty() or not a[0] is int or not at.is_finite() or p.p2().distance_to(at) > Data.FRUIT.reach + (5.0 if s.trust else 0.0): return true
	if not s.rules.fruit_free and p != s.chief(): s.toast("Only the host may eat", "bad", p.peer); return true
	if hang.is_empty() or hang[2] != a[0]: s.toast("Nothing was left", "info", p.peer); return true
	var gift: String = hang[0]; var curse: String = hang[1]; hang = []; eaten[gift] = eaten.get(gift, 0) + 1; curses[curse] = Data.FRUIT.curse; s.mods_changed()
	s.emit.call("ate", [p.name, gift, curse, Data.FRUIT.curse], 0); s.happen("ate", p.name, [gift, curse]); return true

## Drawn from the seed and not from Sim.rng: an older save bears the same fruit, and no raid falls otherwise because of it.
func heard(what: String, _who: String, data: Array) -> void:
	if what == "rank": _ripen(int(data[0]))
func _ripen(rank: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash([s.seed, s.planet, rank]); hang = draw(rng, eaten)
	if hang: hang.append(rank); s.happen("ripe", "", [hang[0]])

func second() -> void:
	if not at.is_finite() and _next < 0: _wait += 1; if _wait >= 60: _wait = 0; _next = 0
	var over := []; var by := s.mod("wane")
	for k in curses.keys(): curses[k] -= by; if curses[k] <= 0.0: curses.erase(k); over.append(Data.FRUIT.curses[k].name)
	if over: s.mods_changed(); s.toast("The curse is lifted: " + ", ".join(over), "good")
func tick(_dt: float) -> void: if _next >= 0: _look()
## The nearest ring at once: a new world has its tree there from the first moment.
func joined(_p: Sim.P) -> void:
	if not at.is_finite() and _next < 0: _wait = 0; _next = 0; while _next >= 0 and _next < RING: _look()

# ---------------------------------------------------------------- where it stands
## The free ground nearest to home. In a new world that hangs on the seed alone.
func plant() -> void:
	uproot(); _next = 0; while _next >= 0: _look()
func uproot() -> void: s.fac.keep_out.erase(_bare); at = Vector2.INF; _next = -1
## Eight places at a time, one lot a tick: a full plateau takes up to 70 ms to search.
func _look() -> void:
	@warning_ignore("integer_division")
	var c := s.home(); var a0 := fposmod(s.seed * 2.399963, TAU); var r: float = Data.FRUIT.away + _next / RING * 2.0
	for i in 8:
		var q := c + Vector2.from_angle(a0 + _next % RING * TAU / RING) * r; _next += 1
		if is_free(q): var d := c - q; turn = wrapf(atan2(d.x, d.y) - atan2(BOUGH.x, BOUGH.y) + ASIDE, -PI, PI); _next = -1; _root(q)
		else: continue
		if s.level > 0 and hang.is_empty() and eaten.is_empty(): _ripen(s.level)   # its ranks are behind it: without this a finished world has a tree that never bears
		return
	if r + 2.0 > Data.FRUIT.far and _next % RING == 0: _next = -1
func _root(q: Vector2) -> void: at = q; _bare = [q, Data.FRUIT.room]; s.fac.keep_out.append(_bare)
func is_free(q: Vector2) -> bool:
	var lo := INF; var hi := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]: var h := s.terrain.bed_height(q.x + o.x, q.y + o.y); lo = minf(lo, h); hi = maxf(hi, h); if not s.terrain.is_rock(q.x + o.x, q.y + o.y): return false
	if hi - lo >= 1.2 or s.players.values().any(func(p): return p.p2().distance_to(q) < 3.0): return false   # nobody is grown over
	for e: Sim.Ent in s.ents.values():   # nor through what is parked there or about to come down
		var hull: Vector2 = Data.GIANTS[e.sub].half if Data.GIANTS.has(e.sub) else Data.FRUIT.hulls.get(e.kind, Vector2.ZERO); if hull == Vector2.ZERO: continue
		var to := (e.to if e.state in ["out", "land"] or e.kind == "airlifter" and e.state == "home" or e.sub != "" and e.lift > 0.0 else e.pos) - q; var f := Vector2(-sin(e.yaw), -cos(e.yaw)); if Vector2(absf(to.cross(f)) - hull.x, absf(to.dot(f)) - hull.y).max(Vector2.ZERO).length() < Data.FRUIT.room: return false
	for o in s.terrain.ores: if o.pos.distance_to(q) < 8.0: return false
	for o: Vector2 in s.terrain.landmarks.values(): if o.distance_to(q) < 8.0: return false
	var t := Vector2i((q / Data.TILE).floor()); var bare := Rect2i(t - Vector2i(3, 3), Vector2i(7, 7))
	for r in s.ruins: if bare.intersects(Rect2i(r[1], Vector2i.ONE * int(Data.BUILDINGS[r[0]].get("size", 1)))): return false   # it is to be mended yet
	for y in range(-3, 4): for x in range(-3, 4): var u := t + Vector2i(x, y); if s.fac.at(u) or s.fac.piece(u, 0) or s.fac.piece(u, 1) or s.fac.piece(u, 2) or s.fac.piece(u, 3): return false
	return true

# ---------------------------------------------------------------- told and kept
## The curse of a fruit that hangs is told to nobody.
func state() -> Dictionary:
	var remaining := {}; for k in curses: remaining[k] = ceili(curses[k])
	var host := s.chief(); return {at = at, turn = turn, hang = [hang[0], hang[2]] if hang else [], eaten = eaten.duplicate(), curses = remaining, only = host.peer if host and not s.rules.fruit_free else 0}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary:
	if not at.is_finite() and hang.is_empty() and eaten.is_empty() and curses.is_empty(): return {}
	return {at = at, turn = turn, hang = hang.duplicate(), eaten = eaten.duplicate(), curses = curses.duplicate()}
func take(d: Dictionary) -> void:
	var num := func(v) -> bool: return (v is int or v is float) and is_finite(v)
	uproot(); if d.get("at") is Vector2 and d.at.is_finite(): _root(d.at)
	turn = float(d.turn) if num.call(d.get("turn")) else 0.0
	eaten = {}; if d.get("eaten") is Dictionary: for k in d.eaten: if Data.FRUIT.gifts.has(k) and num.call(d.eaten[k]) and d.eaten[k] >= 1: eaten[k] = mini(int(d.eaten[k]), Data.FRUIT.most)
	curses = {}; if d.get("curses") is Dictionary: for k in d.curses: if Data.FRUIT.curses.has(k) and num.call(d.curses[k]) and d.curses[k] > 0.0: curses[k] = minf(d.curses[k], Data.FRUIT.curse)
	hang = []; var h: Variant = d.get("hang"); if h is Array and h.size() == 3 and Data.FRUIT.gifts.has(h[0]) and Data.FRUIT.curses.has(h[1]) and h[2] is int and eaten.get(h[0], 0) < Data.FRUIT.most: hang = h.duplicate()
	s.mods_changed()
