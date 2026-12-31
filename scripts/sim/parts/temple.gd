class_name Temple extends Part
## The temple of Solomon: which stage is being raised, what lies there for it, and the gifts it has given. One stage after the other, in the order of the
## building, and a gift with each, in the order the crew chooses. Goods come by stream, out of chariot stops, out of packs and on the shoulders of pilgrims.
## What stands stays, whatever happens to the building under it. Numbers: `Data.TEMPLE`. How it looks: the feature of the same name.

const T := Data.TEMPLE
const SLACK := 4.0                 ## metres: online the host sees people where they were a moment ago
const STAIR := 17.5                ## metres ahead of the middle: before the front stair, just outside the site

var stage := 0                     ## how many stand, and so also the number of the one at work in `T.stages`
var have := {}                     ## item -> how many lie there for that one
var given: Array = []              ## what each finished stage gave
var next := ""                     ## the gift of the one at work, or "" while nobody has chosen
var haul := false                  ## pilgrims fetch from the stores
var _said := false                 ## everything is there and only the gift is missing: told once
var _load := 0.0                   ## what the pilgrims carry that is no whole thing yet
var _walk := 0.0; var _brought := false   ## seconds until they are seen to set out again, and whether they fetched anything since

func site() -> Factory.B: var l := s.fac.of("temple"); return l[0] if l else null
func done() -> bool: return stage >= T.stages.size()
## Where its plans lie. The client asks the same.
static func desk(b: Factory.B) -> Vector2: return _from(b, T.desk)
## Where pilgrims put down what they bring.
static func stair(b: Factory.B) -> Vector2: return _from(b, Vector2(STAIR, 0.0))
## So many metres ahead of the middle and to the right of it. The front of a model turns like `BuildView.yaw`, which is this way.
static func _from(b: Factory.B, q: Vector2) -> Vector2: return b.center() + Vector2(Factory.DIRS[b.rot]) * q.x + Vector2(Factory.DIRS[(b.rot + 1) % 4]) * q.y
## item -> what is still missing for the stage at work. A crew that grew wants more at once.
func wants() -> Dictionary:
	var r := {}; var c := Data.temple_cost(stage, s.crew); for k in c: var n: int = c[k] - have.get(k, 0); if n > 0: r[k] = n
	return r

# ---------------------------------------------------------------- what players ask for
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act not in ["temple_gift", "temple_give", "temple_haul"]: return false
	var b := site(); if b == null or done() or p.dead > 0.0: return true
	match act:
		"temple_gift": if a and (a[0] is String or a[0] is StringName): _choose(p, String(a[0]))
		"temple_give": _give(p, b)
		"temple_haul": if a and a[0] is bool and a[0] != haul: haul = a[0]; _load = 0.0; _walk = 0.0; _brought = false
	return true
func _choose(p: Sim.P, gift: String) -> void:
	if not T.gifts.has(gift) or gift in given or gift == next: return
	next = gift; if s.players.size() > 1: s.toast("%s chose %s for the temple" % [p.name, T.gifts[gift].name], "faith")
	_look()
## All of their pack that is wanted.
func _give(p: Sim.P, b: Factory.B) -> void:
	if not s.afoot(p) or p.on or desk(b).distance_to(p.p2()) > T.reach + (SLACK if s.trust else 0.0) or not _dry(b): return
	_collect(b); var n := 0; var w := wants()
	for k in w: var m := mini(w[k], p.pack.get(k, 0)); if m > 0: p.pack[k] -= m; n += m; _put(k, m); if p.pack[k] <= 0: p.pack.erase(k)
	if n == 0: s.toast("Nothing you carry is wanted here", "bad", p.peer); return
	s.toast("Unloaded %d items" % n, "good", p.peer); _look()

# ---------------------------------------------------------------- goods
func _put(item: String, n: int) -> void: have[item] = have.get(item, 0) + n
## Under the flood nobody brings anything.
func _dry(b: Factory.B) -> bool: return s.fac.pace(b.id) > 0.0
## What came by stream since the last time. It cannot be too much, but if the stage is another one by now the rest goes into the stores.
func _collect(b: Factory.B) -> void:
	var inv := b.inv; if inv.is_empty(): return
	var w := wants(); b.inv = {}; for k in inv: var n := mini(inv[k], w.get(k, 0)); s.refund({k: inv[k] - n}); if n > 0: _put(k, n)
## Out of every chariot stop that touches it and unloads.
func _unload(b: Factory.B) -> void:
	if s.mod("streams") <= 0.0: return
	var c: Part = s.parts.chariots; for id: int in c.stops:
		var o: Factory.B = s.fac.all.get(id); if o == null or c.stops[id].mode != c.UNLOAD or not touches(b, o) or not _dry(o): continue
		var w := wants(); for k in w: var n := s.fac.nat.fetch(id, Data.IDX[k], mini(w[k], T.stop)); if n > 0: _put(k, n)
## Side by side. A corner is not enough.
static func touches(b: Factory.B, o: Factory.B) -> bool:
	var over := (b.pos + Vector2i.ONE * b.size).min(o.pos + Vector2i.ONE * o.size) - b.pos.max(o.pos); return over.x == 0 and over.y > 0 or over.y == 0 and over.x > 0
## What the stores can spare of this: not the last of it, nor what the crew saves up for.
func surplus(item: String) -> int:
	var goal: Dictionary = s.tech_items(s.pin[0]) if s.pin and Data.TECHS.has(s.pin[0]) else {}; return maxi(0, int(s.storage.get(item, 0)) - int(T.keep) - int(goal.get(item, 0)))
## Whoever is counted for the machines fetches as well: of what is missing most first.
func _fetch(b: Factory.B) -> void:
	_walk -= 1.0; var m: Part = s.parts.multitude; var folk := mini(s.pilgrims(), T.most); if not haul or folk < 1 or s.calm() or m.alarm or m.dark: _load = 0.0; return
	_load += folk * T.carry; var free := int(_load); _load -= free
	var w := wants(); var l := w.keys(); l.sort_custom(func(x, y): return w[x] > w[y]); for k: String in l:
		var n := mini(free, mini(w[k], surplus(k))); if n > 0: s.storage[k] -= n; _put(k, n); free -= n; _brought = true
	if _brought and _walk <= 0.0: _walk = T.every; _brought = false; s.emit.call("temple_haul", [folk, stair(b)], 0)

func second() -> void:
	var b := site(); if b == null: undone(); return
	_collect(b); if not done() and _dry(b): _unload(b); _fetch(b)
	_look()
## Whether the stage at work is finished, and what the building has to know after any change.
func _look() -> void:
	var b := site(); if b == null: return
	if not done():
		var full := wants().is_empty(); if full and next != "": _raise()
		elif not full: _said = false
		elif not _said: _said = true; s.toast("Everything for %s is there. Choose its gift at the plans" % _stage_name(stage), "faith")
	b.data.stays = stage > 0; b.data.begun = stage > 0 or not have.is_empty(); s.fac.nat.set_want(b.id, Factory.pack(wants() if _dry(b) else {}))
static func _stage_name(i: int) -> String: return T.stages[i].name.left(1).to_lower() + T.stages[i].name.substr(1)
func _raise() -> void:
	var gift := next; stage += 1; given.append(gift); next = ""; have = {}; _said = false; if done(): haul = false
	s.mods_changed(); s.emit.call("temple_up", [stage], 0); s.toast("%s stands. %s" % [T.stages[stage - 1].name, Data.temple_says(gift)], "faith"); s.happen("temple", "", [stage])
	if done(): s.ach("solomon")
## The site is gone. Before the first stage that is as if it had never been, and everything goes back into the stores. Nothing takes down more than that, but if it
## should happen what stands and the gifts are kept, and go on wherever it is placed anew.
func undone() -> void:
	if stage == 0 and (have or next != "" or haul): s.refund(have); have = {}; next = ""; haul = false
	_said = false

# ---------------------------------------------------------------- told and kept
func mod(key: String) -> float:
	var k := 1.0; for g in given: if T.gifts[g].key == key: k += T.gifts[g].gain
	return k
func state() -> Dictionary:
	var b := site(); return {id = b.id if b else 0, stage = stage, have = have.duplicate(), given = given.duplicate(), next = next, haul = haul} if b or given else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return {stage = stage, have = have.duplicate(), given = given.duplicate(), next = next, haul = haul} if stage > 0 or have or next != "" or haul else {}
## There are as many gifts as stages, or one of the two is wrong and the smaller number counts.
func take(d: Dictionary) -> void:
	given = []; if d.get("given") is Array: for g in d.given: if (g is String or g is StringName) and T.gifts.has(g) and not String(g) in given: given.append(String(g))
	stage = clampi(d.stage, 0, given.size()) if d.get("stage") is int else 0; given = given.slice(0, stage)
	next = String(d.next) if (d.get("next") is String or d.get("next") is StringName) and T.gifts.has(d.next) and not String(d.next) in given and not done() else ""; haul = d.get("haul") is bool and d.haul and not done()
	have = {}; var c := Data.temple_cost(stage, s.crew); if d.get("have") is Dictionary: for k in c: var n: Variant = d.have.get(k); if (n is int or n is float) and is_finite(n) and n >= 1: have[k] = mini(int(minf(n, 1e9)), c[k])
	_said = false; _load = 0.0; _walk = 0.0; _brought = false; s.mods_changed(); var b := site(); if b: _collect(b); _look()
