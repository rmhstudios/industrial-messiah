class_name Passing
## What goes along when another machine takes over a world that people are in, see `Sim.saving.to_pass`. A save alone puts whatever anybody carries into the
## stores, and of what is out there it keeps the raiders only. Here everybody comes back within moments and wants to be where they were.
## All of this was written by another machine, so nothing of it is believed unread.

const WAIT := 60.0      ## seconds for which their things are kept for them. Then they are the crew's, as when somebody leaves
const MOST := 1000      ## of one item in a pack: far more than anybody can carry, and too little to spoil a world
const FOES := {enemy = ["walk", "wind", "stagger"], worm = ["approach", "emerge", "circle", "leave"]}   ## what is out there -> the states in which it may come over
const LOT := 200        ## of those
const NOT := ["id", "driver", "kind", "home"]   ## of an entity: told on its own, or never
const RAID := {house = 0, state = "warn", t = 0.0, ang = 0.0, budget = 0.0, lost = 0, n = 0, band = 0, share = 1.0, more = false}
const MORE := {style = "", hush = false, dark = false, price = 0.0, chief = 0, fallen = false, helped = 0, joined = 0}   ## what only some raids have, see Raids: told if it is there
const BAND := {kind = "", house = 0, at = Vector2.ZERO, from = Vector2.ZERO, state = "", t = 0.0, after = 0, lie = false, idle = 0.0}
const HOLD := {id = 0, at = Vector2.ZERO, yaw = 0.0, left = 0.0}

# ---------------------------------------------------------------- people
## Where they are, what they carry and how they are.
static func of(s: Sim, p: Sim.P) -> Dictionary:
	var r := {name = p.name, yaw = p.yaw, pitch = p.pitch, pack = p.pack.duplicate(), press = p.press, press_t = p.press_t, guise = p.guise, out = p.out, deaths = p.deaths}
	var own := {}; for q: Part in s.parts.values(): var d := q.luggage(p); if d: own[q.id] = d
	if own: r.parts = own
	if p.dead > 0.0: return r   # they rise in their bed over there, and nobody has to look for them
	r.hp = p.hp; r.shield = p.shield; r.shield_hp = p.shield_hp
	var e: Sim.Ent = s.ents.get(p.vehicle); if e and e.sub not in Data.LENT and e.lift <= 0.0: r.vehicle = e.id; r.y = e.y
	if p.on > 0 and p.seat == Sim.WALKS: r.deck = p.deck
	r.pos = p.pos if p.on == 0 and p.worm == 0 and p.vehicle == 0 else s.seats.footing(p) if p.worm == 0 else s.seats.ground(p.pos); return r
static func clean(x: Variant) -> Dictionary:
	var r := {}; if not x is Dictionary: return r
	for k in x: var id := SimRoster.hex_id(k); if id != "" and x[k] is Dictionary and r.size() < SimRoster.FOLK: r[id] = x[k]
	return r
static func num(x: Variant, lo: float, hi: float, other: float) -> float: return clampf(x, lo, hi) if (x is float or x is int) and is_finite(x) else other
static func pack(x: Variant) -> Dictionary:
	var r := {}; if x is Dictionary: for k in x: if (k is String or k is StringName) and Data.ITEMS.has(k) and x[k] is int and x[k] > 0: r[String(k)] = mini(x[k], MOST)
	return r
static func press(x: Variant) -> String: return x if x is String and Data.PRESS.has(x) else ""
## What of theirs belongs into the stores when they do not come: item -> number.
static func goods(r: Dictionary) -> Dictionary:
	var g := pack(r.get("pack")); var k := press(r.get("press")); if k != "": for i in Data.PRESS[k]: g[i] = g.get(i, 0) + Data.PRESS[k][i]
	return g
## They are back: `p` has just come in as anybody does, and stands by their bed.
static func back(s: Sim, p: Sim.P, r: Dictionary) -> void:
	p.pack = pack(r.get("pack")); p.press = press(r.get("press")); p.press_t = num(r.get("press_t"), 0.0, Data.PRESS_TIME, Data.PRESS_TIME); p.hp = num(r.get("hp"), 1.0, Data.PLAYER_HP, Data.PLAYER_HP)
	p.deaths = int(num(r.get("deaths"), 0.0, 1e6, 0.0)); if r.get("guise") is PackedByteArray and r.guise: p.guise = Look.clean(r.guise)
	p.out = r.get("out") is bool and r.out; p.shield = r.get("shield") is bool and r.shield and s.economy.has_gear(p, "shield"); p.shield_hp = num(r.get("shield_hp"), 0.0, 60.0, 0.0) if p.shield else 0.0
	if r.get("parts") is Dictionary: for q: Part in s.parts.values(): if r.parts.get(q.id) is Dictionary: q.unpack(p, r.parts[q.id])
	if s.parts.flood.phase > Flood.RAIN or not r.get("pos") is Vector3: return   # the ark has them already
	p.yaw = num(r.get("yaw"), -1e4, 1e4, 0.0); p.pitch = num(r.get("pitch"), -1.6, 1.6, 0.0); p.look = p.yaw; p.view = [p.yaw, p.pitch]
	var e: Sim.Ent = s.ents.get(r.vehicle) if r.get("vehicle") is int else null
	if e and e.kind in Data.DRIVEN and e.driver == 0 and not (e.kind in Data.FLIES and s.mod("flight") <= 0.0):
		s.seats.let_go(p); e.driver = p.peer; e.auto = false; if e.kind in Data.FLIES: var low := s.terrain.height(e.pos.x, e.pos.y); e.y = num(r.get("y"), low, low + 400.0, low)
		if e.kind == "airlifter": e.state = "idle"
		p.vehicle = e.id; p.steer = Vector3(e.pos.x, e.y, e.pos.y); p.steer_yaw = e.yaw; p.pos = Vector3(e.pos.x, maxf(e.y, s.terrain.height(e.pos.x, e.pos.y)), e.pos.y); return
	var hull := s.crawlers.giant("behemoth"); if hull and r.get("deck") is Vector3 and r.deck.is_finite() and s.parts.village.put_up(p, hull.id, r.deck): return
	if sane(s, r.pos): s.seats.let_go(p); p.pos = place(s, r.pos)
static func sane(s: Sim, at: Vector3) -> bool: return at.is_finite() and maxf(absf(at.x), absf(at.z)) < Data.WORLD * 0.5 and at.y > s.terrain.height(at.x, at.z) - 2.0 and at.y < s.terrain.height(at.x, at.z) + 400.0
## Not inside of what is built there. On top of it is a place like any other.
static func place(s: Sim, at: Vector3) -> Vector3:
	var b := s.building_at(Vector2(at.x, at.z)); if b == null or Factory.low(b) or s.fac.roof_at(Vector2(at.x, at.z), at.y) or at.y > s.fac.base_y(b.type, b.pos) + Data.TOP.get(b.type, 2.0) - 0.6: return Vector3(at.x, maxf(at.y, s.terrain.height(at.x, at.z)), at.z)
	return s.seats.unbuilt(at)

# ---------------------------------------------------------------- what is out there
## A raid and parties with everybody in them, and serpents, or only those of `kinds`. Whatever is not as it began is told: most of an entity never is.
static func now(s: Sim, kinds: Array = FOES.keys()) -> Dictionary:
	var l := []; var plain := Sim.Ent.new()
	for e: Sim.Ent in s.ents.values():
		if not e.kind in kinds or e.kind == "worm" and (e.home != 0 or Brood.ours(e.sub)) or e.state == "roam": continue   # those of the brood come to a horn again
		if e.kind == "enemy" and s.parts.wrath.bands.get(e.band, {}).get("kind", "") == "hold": continue   # a garrison wakes by itself, see Strongholds
		var q := {}; for k in _vars(): var x: Variant = e.get(k); if x != plain.get(k): q[k] = x
		if not e.state in FOES[e.kind]: q.state = "leave" if e.kind == "worm" else "walk"; q.t = 0.0   # ridden, or in the air from a jawbone
		l.append([e.id, e.kind, q])
	var w: Wrath = s.parts.wrath; var b := {}; for id: int in w.bands: if w.bands[id].kind != "hold": b[id] = w.bands[id].duplicate(true)
	var raid := s.raid.duplicate(); if s.ents.values().any(func(e): return e.kind == "guard" and e.band != 0 and e.band == raid.get("band", 0)): raid.erase("helped")   # friends come once more: they are not kept
	return {raid = raid, foes = l, bands = b, ids = w.next_id} if l or s.raid or b else {}
static var _names: PackedStringArray
static func _vars() -> PackedStringArray:
	if _names.is_empty(): for v in Sim.Ent.new().get_property_list(): if v.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not v.name in NOT: _names.append(v.name)
	return _names
static func _like(x: Variant, y: Variant) -> bool:
	match typeof(y):
		TYPE_FLOAT: return (x is float or x is int) and is_finite(x)
		TYPE_VECTOR2: return x is Vector2 and x.is_finite() and x.length() < 2000.0
		TYPE_STRING: return x is String and x.length() <= 64
	return typeof(x) == typeof(y)
static func _shape(x: Variant, as_: Dictionary) -> Dictionary:
	var r := {}; if x is Dictionary: for k in as_: if x.has(k) and _like(x[k], as_[k]): r[k] = x[k]
	return r
static func resume(s: Sim, x: Variant) -> void:
	if not x is Dictionary: return
	var w: Wrath = s.parts.wrath; var top := maxi(1, int(num(x.get("ids"), 1.0, 1e6, 1.0))); var found := {}
	for id in x.get("bands") if x.get("bands") is Dictionary else {}:
		var b := BAND.merged(_shape(x.bands[id], BAND), true); if not id is int or id < 1 or id >= top or not b.kind in ["party", "raid"] or b.house < 0 or b.house >= Data.HOUSES.size() or found.size() >= 16: continue
		if b.kind == "party" and not b.state in ["gather", "lie", "go", "leave"]: continue
		b.hold = {}; var h: Variant = x.bands[id].get("hold"); if h is Dictionary and h: var q := _shape(h, HOLD); if q.size() == HOLD.size() and s.ents.has(q.id) and s.ents[q.id].kind == "harvester": b.hold = q
		found[id] = b
	for r in x.get("foes") if x.get("foes") is Array else []:
		if not r is Array or r.size() != 3 or not r[0] is int or r[0] < 1 or s.ents.has(r[0]) or not FOES.has(r[1]) or not r[2] is Dictionary or s.ents.size() >= 2000: continue
		var e := Sim.Ent.new(); for k in _vars(): if r[2].has(k) and _like(r[2][k], e.get(k)): e.set(k, r[2][k])
		if not e.state in FOES[r[1]] or not (Data.ENEMIES.has(e.sub) if r[1] == "enemy" else e.sub in ["", "old"]) or e.hp <= 0.0 or e.hp > e.maxhp or e.way < 0 or e.way >= Raids.WAYS.size() or e.maxhp > 1e7 or r[1] == "enemy" and not found.has(e.band) or x.foes.find(r) >= LOT: continue
		e.id = r[0]; e.kind = r[1]; s.next_ent = maxi(s.next_ent, e.id + 1); s.ents[e.id] = e
	for id: int in found: if found[id].hold: s.ents[found[id].hold.id].chain = id
	w.bands = found; w.next_id = maxi(w.next_id, top); var raid := _shape(x.get("raid"), RAID)
	if raid.size() >= RAID.size() - 2 and raid.has("house") and raid.house >= 0 and raid.house < Data.HOUSES.size() and raid.get("state") in ["warn", "fight", "leave"] and (raid.state == "warn" or found.has(raid.get("band", 0))):
		var more := _shape(x.raid, MORE); if not more.get("style", "plain") in Raids.WAYS or not more.get("helped", -1) in range(-1, Data.HOUSES.size()) or not more.get("joined", -1) in range(-1, Data.HOUSES.size()): return
		s.raid = RAID.merged(raid, true).merged(more)
