class_name Flood extends Part
## The end of a finished garden. At the table by the tree the crew agrees on the rain. Then an ark lies on the ground, the water rises over
## everything that was built, and after twenty minutes the door shuts behind them. The old garden is on the disk before the first drop
## falls, under a name of its own: nothing in here may ever cost it. See "The flood" in docs/architecture/flood.md.

const F := Data.FLOOD; const A := Data.ARK; const R := Data.ROAM; const KEY := "rain"; const VOW := "covenant"
const NEAR := 9.0; const HAND := 14.0; const SLACK := 4.0   ## metres from the table to ask, from the hull to hand something over. SLACK: online the host sees people where they were a moment ago
const LONG := 20.0; const WIDE := 7.0   ## half the hull, metres
const STEP := 2                    ## tiles between two places it is tried at
enum {NONE, RAIN, DARK, LIGHT, LAND}   ## it rains and people come aboard, the door is shut, the new light, the ark has landed
var phase: int = NONE; var t := 0.0    ## t: seconds in this phase. They only pass while somebody is there
var ark := 0                       ## its entity
var at := Vector2.INF; var yaw := 0.0   ## where it was laid down
var have := {}                     ## item -> how many were handed over
var rows: Array = []               ## what is aboard: rows of `Part.cargo` with `part`, whose it is, and `who` put it in
var chosen := ""                   ## the covenant of the garden they are going to
var ready := {}                    ## peer -> true: aboard, and they want the door shut
var pace := _hurry()               ## how fast its clock runs, for tests: --flood-pace
var _bare: Array = []              ## its squares in Factory.keep_out
var _pairs := 0                    ## kinds whose two have been called
var _dry := PackedVector2Array(); var _next := 0; var _known := 0; var _again := 0   ## [height it stands at, id] of what the water still has to reach, lowest first. Those before `_next` are under it. Buildings from the id `_known` on are not in it yet
var _pass := 0.0                   ## seconds until the next serpent swims past
var _walk := R.first; var _walks := 0   ## seconds until the next old serpent comes by, where the covenant wants it, and how many did
var _floor := 0.0                  ## the ground under the ark
var _spot := Vector2.INF           ## where the table stands without a tree. It does not move when somebody builds there
var _rest := 0.0                   ## seconds until the table may be asked again after a no
var _far := 900.0                  ## metres from home to which it looks for free ground

static func _hurry() -> float: var u := OS.get_cmdline_user_args(); var i := u.find("--flood-pace"); return clampf(u[i + 1].to_float(), 0.1, 1000.0) if i >= 0 and i + 1 < u.size() else 1.0

# ---------------------------------------------------------------- the table
## It stands beside the tree on the side of the landing, in every world that has reached its end. Without a tree near home.
func table() -> Vector2:
	if not s.finished: return Vector2.INF
	var h := s.home(); var tree: Vector2 = s.parts.fruit.at
	if tree.is_finite(): return tree + (h - tree).normalized() * 4.0
	if not _spot.is_finite(): var q := s.seats.unbuilt(s.terrain.at(h + Vector2(0, 10))); _spot = Vector2(q.x, q.z)
	return _spot
## What has to be over first, or "".
func _under_way() -> String:
	if s.resting(): return "Not on the day of rest"
	return "Not during a raid or a plague" if not s.raid.is_empty() or not s.parts.plagues.now.is_empty() else ""
func _ask(p: Sim.P) -> void:
	if phase != NONE or not s.finished or p.dead > 0.0 or p.vehicle or p.worm or p.on or p.p2().distance_to(table()) > NEAR + (SLACK if s.trust else 0.0): return
	var no := _under_way(); if no != "": s.toast(no, "info", p.peer); return
	if _rest > 0.0: var m := ceili(_rest / 60.0); s.toast("You can ask again in a minute" if m == 1 else "You can ask again in %d minutes" % m, "info", p.peer); return
	no = _without(s.players.keys()); if no != "": s.toast(no, "info", p.peer); return
	s.parts.votes.ask(KEY, "%s asks: shall the rain come?" % p.name, ["Let it rain", "Not yet"], s.players.keys(), F.ask, _answered.bind(p.name), -1, 1)
## On a server nobody drowns behind their back what others have built: all who count have to be among these peers. "" when they are, or somebody plays on the
## machine itself, who is always asked and has the old garden. When they have all been away for a week nobody waits for them, but strangers alone
## still drown nothing: one of these peers has to have the hour, unless nobody has it yet. See "The flood" in docs/architecture/flood.md.
func _without(there: Array) -> String:
	if not s.dedicated: return ""
	var ids := there.filter(func(q): return s.players.has(q)).map(func(q): return s.players[q].id); var l := s.folk.keys().filter(func(k): return not k in ids and s.roster.counts(k)).map(func(k): return s.folk[k][1])
	if l.is_empty(): return "Somebody who has played here for an hour must agree" if s.stays.keys().any(s.roster.settled) and not ids.any(s.roster.settled) else ""
	var says := l if l.size() <= 3 else l.slice(0, 2); var here := s.players.values().map(func(p): return p.name.to_lower()); var twin := says.filter(func(n): return n.to_lower() in here)
	return "Not without %s: all must agree" % Part.names(says + (["%d more" % (l.size() - 2)] if l.size() > 3 else [])) + (". %s played here on another PC" % twin[0] if twin else "")
## It rains only when everybody who was asked and is still there has said so. Silence is no yes, and a no stays when whoever said it goes.
func _answered(_i: int, v: Vote, who: String) -> void:
	if phase != NONE or not s.finished: return
	if v.voters.any(func(q): return v.said.get(q, -1) != 0): _rest = F.pause
	if v.voters.is_empty() or _rest > 0.0: s.toast("No rain: not everybody agreed", "faith"); return
	var no := _under_way(); if no == "": no = _without(v.voters)
	if no != "": s.toast(no); return   # something began while they were asked, or somebody went
	var keel := _keel(); if keel.is_empty(): s.toast("There is no room for an ark", "bad"); return
	s.kept_as = ""; var why: Variant = s.archive.call(s.save_name.left(43) + " before the flood") if s.archive.is_valid() else ""
	if not why is String or why != "": s.toast("The old garden could not be kept: %s. No rain falls" % (why if why is String else "no answer"), "bad"); return
	_begin(keel, who); if s.kept_as != "": _tell_kept()
## Where the old garden is: with whoever runs the world, and a guest has it nowhere.
func _tell_kept() -> void:
	if s.dedicated: s.toast("The server keeps the old garden as \"%s\"" % s.kept_as, "faith"); return
	for p: Sim.P in s.players.values(): s.toast(("The old garden is kept as \"%s\"" if p.peer == 1 else s.players[1].name.replace("%", "%%") + " keeps the old garden as \"%s\"") % s.kept_as, "faith", p.peer)
## Nobody is asked while they fight.
func heard(what: String, _who: String, _data: Array) -> void: if what == "raid": s.parts.votes.drop(KEY)

func _begin(keel: Array, who: String) -> void:
	phase = RAIN; t = 0.0; have = {}; rows = []; ready = {}; chosen = ""; _pass = 0.0; _pairs = 0; _lay(keel[0], keel[1]); _gauge(); s.mods_changed()
	for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.driver == 0 and e.sub not in Data.LENT and e.state != "leave": s.parts.jonah.out(e.id, "cough"); e.state = "leave"; e.t = 0.0
	s.happen("flood", who)

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"rain": _ask(p)
		"ark_give": if a.size() > 1 and a[0] is String and a[1] is int: _give(p, a[0], a[1])
		"ark_load": if a.size() > 1 and a[0] is String and a[1] is String: _load_in(p, a[0], a[1])
		"ark_unload": if a.size() > 1 and a[0] is String and a[1] is String: _take_out(p, _row(a[0], a[1]))
		"ark_list": if phase == RAIN: s.emit.call("ark_list", [_offer().map(func(r): return [r.part, r.kind, r.id, r.name, r.icon])], p.peer)
		"ark_in": if phase == RAIN and p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0 and gap(p.p2()) <= A.reach + (SLACK if s.trust else 0.0): _board(p)
		"ark_out": if phase == RAIN and _aboard(p): _step_off(p)
		"ark_ready": if phase == RAIN and _aboard(p) and a and a[0] is bool: _ready(p, a[0])
		_: return false
	return true

## Whether somebody swims in so much water. It takes less to go on with it than to begin.
static func swims(deep: float, was: bool) -> bool: return deep > (F.stand if was else F.swim)

# ---------------------------------------------------------------- the ark
## The tiles under it.
func ground() -> Rect2i: return tiles(at, yaw)
static func tiles(c: Vector2, turn: float) -> Rect2i: var n: Vector2i = A.size if turn != 0.0 else Vector2i(A.size.y, A.size.x); return Rect2i(Vector2i((c / Data.TILE - Vector2(n) * 0.5).round()), n)
## Metres from its hull.
func gap(q: Vector2) -> float: return ((q - at).abs() - (Vector2(LONG, WIDE) if yaw != 0.0 else Vector2(WIDE, LONG))).max(Vector2.ZERO).length()
func _aboard(p: Sim.P) -> bool: return ark > 0 and p.on == ark
func safe(p: Sim.P) -> bool: return _aboard(p)
## Behind the shut door nobody gets up any more.
func keeps(p: Sim.P) -> bool: return phase > RAIN and _aboard(p)
## [middle, yaw] of the free rock nearest to home. If there is none, of the place near home with the least on it, which `_lay` clears. [] if there is no even rock at all.
func _keel() -> Array:
	var h := Vector2i((s.home() / Data.TILE).floor()); var no := _obstacles()
	var f := s.terrain.nat.berth(h, int(_far / Data.TILE), EDGE, maxi(A.size.x, A.size.y), mini(A.size.x, A.size.y), SLOPE, s.terrain.level, _taken(no))
	if f: var turn := PI * 0.5 if f[2] else 0.0; return [Vector2(_place(Vector2i.ZERO, turn).size + Vector2i(f[0], f[1]) * 2), turn]
	var w := _weights(h); var l := []; for r in range(0, int(110.0 / Data.TILE), STEP): for o in _ring(r): for turn in [0.0, PI * 0.5]:
		var g := _place(h + o, turn); var q := g.position - h + Vector2i(HALF, HALF); var e := q + g.size; l.append([w[e.y * SIDE + e.x] - w[q.y * SIDE + e.x] - w[e.y * SIDE + q.x] + w[q.y * SIDE + q.x] + _load(g, no), l.size(), g, turn])
	l.sort(); for q in l: if q[0] < NEVER and _even(q[2]): return [Vector2(q[2].position * 2 + q[2].size), q[3]]
	return []
const EDGE := 440; const SLOPE := 0.4   ## tiles from the middle of the land, metres
const HALF := 80; const SIDE := HALF * 2 + 1   ## tiles
## How much is built around home, as sums over everything above and to the left: four of them tell what stands on any stretch. The stores last, a temple never, so each of its tiles weighs as much as all of it.
func _weights(h: Vector2i) -> PackedFloat64Array:
	var w := PackedFloat64Array(); w.resize(SIDE * SIDE)
	for b: Factory.B in s.fac.all.values():
		var k := (60.0 if b.def.has("reach") else 1.0) / (b.size * b.size) if b.type not in STAYS else NEVER
		for y in b.size: for x in b.size: var u: Vector2i = b.pos + Vector2i(x, y) - h + Vector2i(HALF, HALF); if u.x >= 0 and u.y >= 0 and u.x < SIDE - 1 and u.y < SIDE - 1: w[(u.y + 1) * SIDE + u.x + 1] += k
	for y in range(1, SIDE): for x in range(1, SIDE): w[y * SIDE + x] += w[(y - 1) * SIDE + x] + w[y * SIDE + x - 1] - w[(y - 1) * SIDE + x - 1]
	return w
@warning_ignore("integer_division")
static func _place(tile: Vector2i, turn: float) -> Rect2i: var n: Vector2i = A.size if turn != 0.0 else Vector2i(A.size.y, A.size.x); return Rect2i(tile - n / 2, n)
## Tiles about that far from the middle, always in the same order.
static func _ring(r: int) -> Array:
	if r == 0: return [Vector2i.ZERO]
	var l := []; var n := ceili(TAU * r / STEP); for i in n: var o := Vector2i((Vector2.from_angle(i * TAU / n) * r / STEP).round()) * STEP; if l.is_empty() or l.back() != o: l.append(o)
	return l
## Rock all over, as even as a floor and above the river, whatever is built on it.
func _even(g: Rect2i) -> bool:
	var ter := s.terrain; var lo := INF; var hi := -INF; if maxi(absi(g.position.x), absi(g.position.y)) > EDGE: return false
	for q: Vector2i in [g.position, g.end - Vector2i.ONE, Vector2i(g.position.x, g.end.y - 1), Vector2i(g.end.x - 1, g.position.y), g.get_center()]:   # most places fail here
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * Data.TILE; if not ter.is_rock(c.x, c.y): return false
		var y := ter.bed_height(c.x, c.y); lo = minf(lo, y); hi = maxf(hi, y); if hi - lo > SLOPE or y < ter.level: return false
	for y in range(g.position.y, g.end.y): for x in range(g.position.x, g.end.x):
		var c := Vector2(x + 0.5, y + 0.5) * Data.TILE; if not ter.is_rock(c.x, c.y): return false
		var hy := ter.bed_height(c.x, c.y); lo = minf(lo, hy); hi = maxf(hi, hy); if hi - lo > SLOPE: return false
	return true
const NEVER := 1e6; const STAYS := ["hub", "temple"]
## All tiles something stands on or somebody needs, as [x, y, width, height, ...].
func _taken(no: Array) -> PackedInt32Array:
	var l := PackedInt32Array(); for b: Factory.B in s.fac.all.values(): l.append_array([b.pos.x, b.pos.y, b.size, b.size])
	for q in no: var a := Vector2i((q[0] as Rect2).position.floor()); var e := Vector2i((q[0] as Rect2).end.ceil()); l.append_array([a.x, a.y, e.x - a.x, e.y - a.y])
	return l
## [square of tiles, what it weighs]: people, vehicles, what one comes to look at, and ground that is kept.
func _obstacles() -> Array:
	var l := []; var add := func(c: Vector2, half: float, k: float) -> void: l.append([Rect2(c / Data.TILE - Vector2.ONE * half / Data.TILE, Vector2.ONE * half), k])
	for k in s.fac.keep_out: if k.size() < 4: add.call(k[0], k[1], NEVER)   # whoever holds ground is gone before the water comes
	for p: Sim.P in s.players.values(): add.call(p.p2(), 1.5, 3.0)
	for e: Sim.Ent in s.ents.values(): if e.kind in Data.DRIVEN or e.kind == "wreck": for q in [e.pos, e.to] if e.to != Vector2.ZERO else [e.pos]: add.call(q, Data.GIANTS[e.sub].half.y if Data.GIANTS.has(e.sub) else 8.0, NEVER if e.sub == "behemoth" and (q == e.pos or e.lift > 0.0) else 20.0)   # there may be a village on its back
	for q: Vector2 in s.terrain.landmarks.values(): add.call(q, 8.0, 20.0)
	if s.parts.has("scrolls"): for q: Array in s.parts.scrolls.held(): add.call(q[0], q[1], 20.0)
	return l
func _load(g: Rect2i, no: Array) -> float:
	var r := Rect2(g); var n := 0.0; for q in no: if q[0].intersects(r): n += q[1]
	return n

func _lay(c: Vector2, turn: float) -> void:
	at = c; yaw = turn; var g := ground(); _clear(g); _floor = -INF
	for y in range(g.position.y, g.end.y + 1): for x in range(g.position.x, g.end.x + 1): _floor = maxf(_floor, s.terrain.bed_height(x * Data.TILE, y * Data.TILE))
	var e := s.spawn("ark", at); e.yaw = yaw; e.y = _rides(); ark = e.id
	for i in [WIDE - LONG, 0.0, LONG - WIDE]: _bare.append([at + (Vector2(i, 0) if yaw != 0.0 else Vector2(0, i)), WIDE, "The ark stands here"])
	s.fac.keep_out.append_array(_bare); var there := _hatches()
	for b: Factory.B in s.fac.of("hatch").duplicate(): if not b.pos in there: s.economy.refund(b.inv); s.construction.destroy(b, false)
	# the list is a row of `Rows.Built`
	for q: Vector2i in there: if s.fac.at(q) == null: var b := s.fac.add("hatch", q, 0); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter], 0)
	s.construction.recount(false)
## One in the middle of each long side, flush with it, so that streams from outside run into it.
func _hatches() -> Array: var g := ground(); return [g.position + Vector2i(9, 0), g.position + Vector2i(9, 5)] if yaw != 0.0 else [g.position + Vector2i(0, 9), g.position + Vector2i(5, 9)]
## Where its ramp stands on the ground.
func foot() -> Vector2: var q := Basis(Vector3.UP, yaw) * A.ramp; return at + Vector2(q.x, q.z)
func _rides() -> float: return maxf(_floor, level() - A.draft)
## What stands where it is laid down goes, roofs first, and all of it is paid back: price, goods, gifts and chariots.
func _clear(g: Rect2i) -> void:
	for slot in [1, 2, 3]: for y in range(g.position.y, g.end.y + int(slot == 3)): for x in range(g.position.x, g.end.x + int(slot == 2)): _give_back(s.fac.piece(Vector2i(x, y), slot))
	for y in range(g.position.y, g.end.y): for x in range(g.position.x, g.end.x):
		for i in 2: _give_back(s.fac.at(Vector2i(x, y)))   # under a lamp lies track
		_give_back(s.fac.piece(Vector2i(x, y), 0))
func _give_back(b: Factory.B) -> void:
	if b == null or b.type == "hatch" or b.type in STAYS: return
	if b.kind in Factory.RAILS: var c: Dictionary = s.parts.chariots.of(s.fac.rails.over(b.pos.x, b.pos.y)); if c: s.parts.chariots.sell(c)
	if Factory.given(b): s.gifts[b.type] = s.gifts.get(b.type, 0) + 1; s.economy.refund(s.economy.back(Tiers.step(b.type, 1, b.tier, s.covenant)) if b.tier > 1 else {})   # the gift goes back, and what was spent on raising it
	else: s.economy.refund(s.economy.back(Factory.price(b, s.covenant)))
	s.economy.refund(Factory.goods(b)); s.construction.destroy(b, false)

# ---------------------------------------------------------------- handing over
static func need(item: String) -> int: return A.storeys.reduce(func(n, q): return n + q.get(item, 0), 0)
func wanted(item: String) -> int: return need(item) - int(have.get(item, 0))
## Which storeys of it stand with that much handed over.
static func built(have_: Dictionary) -> Array: return A.storeys.map(func(q): return q.keys().all(func(k): return have_.get(k, 0) >= q[k]))
func storeys() -> Array: return built(have)
## How much may come along. Without the first storey it is a raft.
static func holds(l: Array) -> int: return A.most - l.count(false) if l[0] else int(A.raft)
func room() -> int: return holds(storeys())
func _take_in(item: String, n: int) -> void: have[item] = have.get(item, 0) + n
func _by(p: Sim.P) -> bool: return p.dead <= 0.0 and (_aboard(p) or gap(p.p2()) <= HAND + (SLACK if s.trust else 0.0))
func _give(p: Sim.P, item: String, n: int) -> void:
	if phase != RAIN or not _by(p): return
	n = mini(n, mini(wanted(item), int(s.storage.get(item, 0)))); if n > 0: s.storage[item] -= n; _take_in(item, n)
## What came by stream. The rest lies there and stops the stream, as in any full chest.
func _unload_hatches() -> void:
	for b: Factory.B in s.fac.of("hatch"):
		var inv := b.inv; for k: String in inv: var n := mini(inv[k], wanted(k)); if n > 0: n = s.fac.nat.fetch(b.id, Data.IDX[k], n); if n > 0: _take_in(k, n)

# ---------------------------------------------------------------- what goes along
## All that could still go aboard, of every part.
func _offer() -> Array:
	var l := []; for q: Part in s.parts.values(): for r: Dictionary in q.cargo(): r.part = q.id; if _row(r.part, r.id) < 0: l.append(r)
	return l
func _row(part: String, what: String) -> int: return rows.find_custom(func(r): return r.part == part and r.id == what)
func _load_in(p: Sim.P, part: String, what: String) -> void:
	if phase != RAIN or not _by(p) or rows.size() >= room() or not s.parts.has(part) or _row(part, what) >= 0: return
	for r: Dictionary in s.parts[part].cargo():
		if r.id != what: continue
		if r.kind == "item": s.storage[r.id] -= _stacks(r.id)[r.id]   # out of the stores alone: what friends sent stays here
		r.part = part; r.who = p.name; rows.append(r); return
func _take_out(p: Sim.P, i: int) -> void:
	if phase != RAIN or not _by(p) or i < 0 or i >= rows.size(): return
	var r: Dictionary = rows.pop_at(i); if r.kind == "item": s.economy.refund(_stacks(r.id))
	if r.who != p.name: for q: Sim.P in s.players.values(): if q.name == r.who: s.toast("%s took %s out of the ark" % [p.name, r.name.replace("{", "(").replace("}", ")")], "info", q.peer)
static func _stacks(item: String) -> Dictionary: return {item: 2 * int(Data.ITEMS[item].stack)}
## As it is on the last day: somebody may have learned another verse of it. What is no longer there goes as it was when it came aboard.
func _look_over() -> void:
	for r in rows: if s.parts.has(r.part): for q: Dictionary in s.parts[r.part].cargo(): if q.id == r.id: r.merge(q, true)
## Who is told when what they put in is taken out.
func renamed(from: String, to: String, shared: bool) -> void:
	if not shared: for r: Dictionary in rows: if r.who == from: r.who = to
## What belongs to nobody else.
func cargo() -> Array:
	var l := []; var add := func(kind: String, k: String, name: String, icon: String) -> void: l.append({kind = kind, id = k, name = name, icon = icon, data = null})
	for k: String in Data.BUILDINGS: var d: Dictionary = Data.BUILDINGS[k]; if d.has("tech") and s.economy.has_tech(d) and k not in Data.NOT_ALONE and k != "hatch" and d.kind != "kit": add.call("building", k, d.name, k)
	for k: String in s.psalms: if s.psalms[k] > 0: add.call("psalm", k, Data.PSALMS[k].name, "study")
	for k: String in Data.ITEMS: if s.storage.get(k, 0) >= _stacks(k)[k]: add.call("item", k, Data.ITEMS[k].name, k)
	for k: String in Data.GEAR: if s.gear.values().any(func(q): return k in q): add.call("gear", k, Data.GEAR[k].name, "gear_" + k)
	return l
func unload(r: Dictionary) -> void:
	var k: String = r.id
	match r.kind:
		"building" when Data.BUILDINGS.has(k):
			s.gifts[k] = s.gifts.get(k, 0) + 2; if not k in s.brought: s.brought.append(k)
		"psalm" when Data.PSALMS.has(k): s.psalms[k] = 2
		"item" when Data.ITEMS.has(k): s.economy.refund(_stacks(k))
		"gear" when Data.GEAR.has(k):
			if not s.gear.has("*"): s.gear["*"] = []
			if not k in s.gear["*"]: s.gear["*"].append(k)

# ---------------------------------------------------------------- the next garden
func _seed() -> int: return absi(hash([s.seed, s.planet, "flood"])) % 1000000
## The three covenants there are to choose from before the garden with this seed.
static func offered(world_seed: int) -> Array:
	var g := RandomNumberGenerator.new(); g.seed = hash([world_seed, "covenant"]); var l := Data.COVENANTS.keys().map(func(k): return String(k))
	for i in range(l.size() - 1, 0, -1): var j := g.randi() % (i + 1); var k: String = l[i]; l[i] = l[j]; l[j] = k
	return l.slice(0, 3)
## Asks until there is an answer: nobody remembers the question when a save is opened again.
func _choose() -> void:
	if chosen != "" or s.parts.votes.of(VOW): return
	var l := offered(_seed()); s.parts.votes.ask(VOW, "What shall be the covenant?", l.map(func(k): return Data.COVENANTS[k].name), s.players.keys(), F.choose, _vowed.bind(l))
## When everybody has left, that is no answer, and whoever comes back is asked anew.
func _vowed(i: int, v: Vote, l: Array) -> void: if phase == LIGHT and not v.voters.is_empty(): chosen = l[maxi(i, 0)]
## The garden they step out into: nobody is in it yet, and what was aboard is.
func heir() -> Sim:
	var to := _seed(); var n := Sim.new(to, s.crew, s.planet + 1, chosen if chosen != "" else offered(to)[0])
	n.take_rules(s.rules)
	n.salt = s.salt; n.folk = s.folk.duplicate(true); n.kin = s.kin.duplicate()   # who was away when they left is still known when they come
	for k in n.parts: if s.parts.has(k): n.parts[k].follow(s.parts[k])
	for r in rows:
		if n.parts.has(r.part): n.parts[r.part].unload(r.duplicate(true))
		else: push_warning("Nobody unloads " + r.part)
	n.construction.recount(); return n

# ---------------------------------------------------------------- giants in the earth
## From rank `hunts` on every second one goes for the loudest that is to be heard.
func _giants() -> void:
	if not s.promise().get("roam", false) or s.calm(): return
	_walk -= s.mod("serpents") * s.measure("serpents"); if _walk > 0.0: return
	_walk += R.every; _walks += 1; var l := s.serpents.noises() if s.level >= R.hunts and _walks % 2 == 0 else []
	if l.is_empty(): _cross(); return
	var most: Array = l.reduce(func(q, n): return n if n[1] > q[1] else q); s.serpents.spawn_worm(most[0], false, false, "old", "loudest noise")
## From one stretch of deep grass to another, past home and never over it.
func _cross() -> void:
	var l := Array(s.terrain.deeps).filter(func(q): return q.distance_to(s.home()) >= R.from); var ways := []; var h := s.home()
	for a: Vector2 in l: for b: Vector2 in l: if a.distance_to(b) > R.from and Geometry2D.get_closest_point_to_segment(h, a, b).distance_to(h) > R.shy + R.near: ways.append([a, b])
	if ways.is_empty(): return
	var w: Array = ways[s.rng.randi() % ways.size()]; var e := s.spawn("worm", w[0], "old"); e.state = "roam"; e.to = w[1]; e.target = e.to; e.span = w[0].distance_to(w[1]) / R.time; e.maxhp = s.serpents.worm_hp("old"); e.hp = e.maxhp; e.yaw = atan2(w[0].x - w[1].x, w[0].y - w[1].y)
## It goes its way round the hills until somebody is near.
func roam(e: Sim.Ent, dt: float) -> void:
	if e.t > R.time or e.pos.distance_to(e.to) < 12.0: e.state = "leave"; e.t = 0.0; return
	var q := SimWorms.steer_worm(s.terrain, e.pos, e.yaw, atan2(e.pos.x - e.to.x, e.pos.y - e.to.y), dt * e.span / Data.WORM_RIDE, false); e.pos = Vector2(q.x, q.y); e.yaw = q.z
	for h: Sim.Ent in s.ents.values(): if h.kind == "harvester" and h.sub not in Data.LENT and h.lift <= 0.0 and _prey(e, h.pos): _hunt(e, h.pos, h.sub if h.sub != "" else "harvester"); return
	for p: Sim.P in s.players.values(): if p.dead <= 0.0 and s.afoot(p) and not s.harm.safe(p) and _prey(e, p.p2()): _hunt(e, p.p2(), p.name, true); return
func _prey(e: Sim.Ent, q: Vector2) -> bool: return e.pos.distance_to(q) < R.near and not s.terrain.is_rock(q.x, q.y) and (s.level >= R.hunts or q.distance_to(s.home()) > R.shy + R.near)
func _hunt(e: Sim.Ent, q: Vector2, whom: String, player := false) -> void: e.state = "approach"; e.t = 0.0; e.target = q; s.warn("serpent_old_you" if player else "serpent_old", [whom], 0, q)
## In a young garden none comes near to home, whatever it hunts: it turns and goes.
func _shun() -> void:
	if s.level >= R.hunts or not s.promise().get("roam", false): return
	for e: Sim.Ent in s.ents.values():
		if e.kind == "worm" and e.sub == "old" and e.state in ["approach", "circle", "leave", "roam"] and e.pos.distance_to(s.home()) < R.shy + 5.0:
			var d := s.home() - e.pos; e.yaw = atan2(d.x, d.y); if e.state != "leave": e.state = "leave"; e.t = 0.0

# ---------------------------------------------------------------- who is aboard
func _board(p: Sim.P) -> void:
	var had := s.seats.held_by(ark).map(func(q): return q.seat); s.seats.holder_gone(-p.peer)
	var i := 0; while i in had: i += 1
	s.seats.hold(p, ark, i)   # more than there are places cannot be, but nobody is left behind
func _ready(p: Sim.P, yes: bool) -> void:
	if yes: ready[p.peer] = true
	else: ready.erase(p.peer)
## Down beside it, where nothing stands.
func _step_off(p: Sim.P) -> void:
	ready.erase(p.peer); var q := beside(s.fac, at, yaw)
	if q.is_finite(): s.seats.let_go(p, s.seats.ground(s.terrain.at(q)))
	else: s.seats.let_go(p)
## Reckoned by the client as well, who does not wait. INF: there is no such place.
static func beside(f: Factory, c: Vector2, turn: float) -> Vector2:
	var along := Vector2(1, 0) if turn != 0.0 else Vector2(0, 1)
	for i in 17: for side in [1.0, -1.0]:
		@warning_ignore("integer_division")
		var q: Vector2 = c + along * ((i + 1) / 2 * (2.0 if i % 2 else -2.0)) + along.orthogonal() * side * (WIDE + 1.6); var b := f.at(Vector2i(floori(q.x / Data.TILE), floori(q.y / Data.TILE))); if b == null or Factory.low(b): return q
	return Vector2.INF
## Out of the water, a wheel, a belly or a friend's hands into a place aboard, whole and with their pack. Whoever lay there stands again.
func _draw_in(p: Sim.P) -> void:
	s.parts.carry.gone.erase(p.peer); s.vehicles.leave_wheel(p); s.seats.holder_gone(-p.peer); s.seats.let_go(p)
	if p.dead > 0.0: p.dead = 0.0; p.hp = Data.PLAYER_HP; s.emit.call("spawn", p.pos, p.peer); s.parts.lazarus.risen(p)
	_board(p)
var _late := {}                    ## peers who came once the door was shut: told once more where they are, for they were not there yet to hear it
func joined(p: Sim.P) -> void: if phase > RAIN: _draw_in(p); _late[p.peer] = true
func left(p: Sim.P) -> void: ready.erase(p.peer); _late.erase(p.peer)

# ---------------------------------------------------------------- the rain
func level() -> float: return s.terrain.level if phase == NONE else Data.flood_level(t if phase == RAIN else F.time, s.terrain.level)
func mod(key: String) -> float:
	var k: float = s.promise().get("mods", {}).get(key, 1.0); if phase == NONE: return k
	return 0.0 if key in ["raids", "serpents", "serpent_ears", "contracts"] or key == "harvesters" and (phase > RAIN or t >= F.rise[1][0]) else k
func tick(dt: float) -> void:
	_shun(); _rest = maxf(0.0, _rest - dt); if phase == NONE: return
	for k in ready.keys(): if not _aboard(s.players[k]): ready.erase(k)
	if s.players and not s.resting():
		t += dt * (pace if phase != LAND else 1.0); if phase > RAIN: Terrain.ahead(_seed())
		match phase:
			RAIN: _rain(dt * pace)
			DARK: if t >= F.dark: _go(LIGHT)
			LIGHT:
				_choose(); if t >= F.choose and chosen != "": _go(LAND)
			LAND: if t >= F.hush and s.heir == null: s.heir = heir()
		if phase > RAIN: for p: Sim.P in s.players.values(): if not _aboard(p): _draw_in(p)
	_sink(500); var e: Sim.Ent = s.ents.get(ark); if e: e.y = _rides()
func second() -> void:
	_giants()
	for k in _late: s.seats.tell(s.players[k])
	_late.clear(); if phase == NONE: return
	_more(); if phase == RAIN: _unload_hatches()
func _go(to: int) -> void: phase = to; t = 0.0; s.hush = to == LAND; s.mods_changed()
func _rain(dt: float) -> void:
	if t >= F.time or s.players.values().all(func(p): return ready.has(p.peer)): _shut(); return
	var l: Array = s.parts.beasts.given.keys(); if _pairs < l.size() and t >= A.pairs.x + _pairs * A.pairs.y:   # "two and two" (Genesis 7:9)
		if level() < _floor: s.parts.beasts.gather(l[_pairs], foot())
		_pairs += 1
	if t >= F.rise[1][0]: for p: Sim.P in s.players.values(): if p.worm: s.vehicles.dismount(p)   # the grass is under water
	if t >= F.rise[2][0]: _pass -= dt; if _pass <= 0.0: _pass += F.past; _swim_by()
func _shut() -> void:
	for p: Sim.P in s.players.values(): if not _aboard(p): _draw_in(p); s.toast("%s was drawn out of the water" % p.name)
	ready = {}; _look_over(); _go(DARK); s.due = true; s.emit.call("ark_shut", [_seed()], 0); for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.state == "roam": s.ents.erase(e.id)
## 300 m straight past the ark, 35 m from its middle.
func _swim_by() -> void:
	var way := Vector2.from_angle(s.rng.randf() * TAU); var mid := at + way.orthogonal() * (35.0 if s.rng.randf() < 0.5 else -35.0)
	var e := s.spawn("worm", mid - way * 150.0); e.state = "roam"; e.to = mid + way * 150.0; e.target = e.to; e.span = 7.0; e.yaw = atan2(-way.x, -way.y); e.maxhp = Data.WORM_HP; e.hp = e.maxhp

# ---------------------------------------------------------------- what lies under it
## Everything is measured once when the rain begins, so a tick only looks at the lowest that is still dry. Floors, walls and track have nothing to stop, the hatches float with the ark.
func _gauge() -> void: _dry = PackedVector2Array(); _next = 0; _known = 0; _again = s.fac.again; _more(); _sink(0)
func _more() -> void:
	if s.fac.again != _again:   # some are back under an old number, or stand elsewhere
		for bid: int in s.fac.hindered.keys(): s.fac.hinder(bid, "flood", 1.0)
		_gauge(); _sink(1 << 30); return
	var l := PackedVector2Array(); var from := _known; _known = s.fac.next_id
	for b: Factory.B in (s.fac.all.values() if from == 0 else range(from, _known).map(func(i): return s.fac.all.get(i)).filter(func(b): return b != null)):
		if b.kind != "shell" and not b.kind in Factory.RAILS and b.type != "hatch": l.append(Vector2(s.fac.base_y(b.type, b.pos), b.id))
	if from == 0: _dry = l; _dry.sort()
	else: for q in l: _dry.insert(maxi(_next, _dry.bsearch(q)), q)
func _sink(most: int) -> void:
	var w := level(); s.fac.water = w
	while most > 0 and _next < _dry.size() and _dry[_next].x < w - Factory.DROWN: s.fac.hinder(int(_dry[_next].y), "flood", 0.0); _next += 1; most -= 1

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	if phase == NONE: return {table = table()} if s.finished else {}
	var more := {offer = offered(_seed()), chosen = chosen} if phase >= LIGHT else {}
	return {phase = phase, t = t, at = at, yaw = yaw, have = have.duplicate(), rows = rows.map(func(r): return [r.kind, r.name, r.icon, r.who, r.part, r.id]), room = room(), ready = ready.keys()}.merged(more).merged({pace = pace} if pace != 1.0 else {})
func hello(_p: Sim.P) -> Dictionary: return state().merged({next = _seed()} if phase > RAIN else {})
func keep() -> Dictionary:
	var d := {walk = _walk, walks = _walks} if s.promise().get("roam", false) else {}
	if _spot.is_finite(): d.table = _spot
	return d if phase == NONE else {phase = phase, t = t, at = at, yaw = yaw, have = have.duplicate(), rows = rows.duplicate(true), chosen = chosen}.merged(d)
## Who was aboard is not saved: they sit down again. Neither is what stands under water, that is found out anew.
func take(d: Dictionary) -> void:
	var num := func(v: Variant) -> bool: return (v is int or v is float) and is_finite(v)
	_spot = d.table if d.get("table") is Vector2 and d.table.is_finite() and d.table.length() < 1300.0 else Vector2.INF
	_undo(); s.hush = false; phase = d.phase if d.get("phase") is int and d.phase > NONE and d.phase <= LAND and num.call(d.get("t")) else NONE
	_walk = clampf(d.walk, 0.0, R.every) if num.call(d.get("walk")) else R.first; _walks = d.walks if d.get("walks") is int else 0
	chosen = d.chosen if d.get("chosen") is String and Data.COVENANTS.has(d.chosen) else ""
	have = {}; rows = []; ready = {}; t = maxf(0.0, d.t) if phase != NONE else 0.0; if phase == NONE: _undone(); s.mods_changed(); return
	if d.get("have") is Dictionary: for k in d.have: if (k is String or k is StringName) and num.call(d.have[k]) and int(d.have[k]) > 0 and need(k) > 0: have[String(k)] = mini(int(d.have[k]), need(k))
	if d.get("rows") is Array: rows = d.rows.filter(_whole).slice(0, A.most)
	var keel := [d.at, PI * 0.5 if d.yaw != 0.0 else 0.0] if d.get("at") is Vector2 and d.at.is_finite() and d.at.length() < 1300.0 and num.call(d.get("yaw")) else _keel()
	if keel.is_empty(): keel = [Vector2.ZERO, 0.0]
	_pairs = maxi(0, floori((t - A.pairs.x) / A.pairs.y) + 1); _lay(keel[0], keel[1]); var past: float = t - F.rise[2][0]; _pass = F.past - fmod(past, F.past) if past > 0.0 else 0.0
	s.hush = phase == LAND; _gauge(); _sink(1 << 30); s.mods_changed()
static func _whole(r: Variant) -> bool: return r is Dictionary and ["part", "kind", "id", "name", "icon", "who"].all(func(k): return r.get(k) is String) and r.has("data") and (r.kind != "item" or Data.ITEMS.has(r.id)) and (r.kind != "gear" or Data.GEAR.has(r.id))
## As if it had never been laid down.
func _undo() -> void:
	s.ents.erase(ark); ark = 0; for q in _bare: s.fac.keep_out.erase(q)
	_bare = []; s.fac.water = -INF; for bid in s.fac.hindered.keys(): s.fac.hinder(bid, "flood", 1.0)
	_dry = PackedVector2Array(); _next = 0
func _undone() -> void: at = Vector2.INF; yaw = 0.0; for b: Factory.B in s.fac.of("hatch").duplicate(): s.economy.refund(b.inv); s.construction.destroy(b, false)
