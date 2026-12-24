class_name Factory
extends RefCounted
## Buildings: placement rules, metadata and saves. Belts, machines and power run in native/src/factory.rs.
## The server ticks it. Clients keep an un-ticked mirror for placement checks and belt order.

const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const LOGISTICS := ["belt", "splitter", "sorter", "tunnel"]

## One building. Fast-changing numbers are read through to the native core on demand.
class B:
	var nat: NativeFactory
	var id := 0; var type := ""; var def: Dictionary; var kind := ""
	var pos := Vector2i.ZERO; var rot := 0: set = _sr
	var size := 1; var maxhp := 1.0; var touched = null   ## ids whose saved row is out of date, shared by the factory
	var hp := 1.0: set = _sh
	var recipe := "": set = _sc
	var filter := "": set = _sf
	var timer := 0.0; var acc := 0.0; var data := {}
	var item: String: get = _gi, set = _si
	var inv: Dictionary: get = _gv, set = _sv
	var out: Dictionary: get = _go, set = _so
	var active: bool: get = _ga
	var idle: float: get = _gd
	var prog: float: get = _gp
	func center() -> Vector2: return (Vector2(pos) + Vector2(size, size) * 0.5) * Data.TILE
	func _touch() -> void: if touched != null: touched[id] = true
	func _sr(v: int) -> void: rot = v; _touch()
	func _sh(v: float) -> void: hp = v; _touch()
	func _sc(v: String) -> void: recipe = v; _touch()
	func _sf(v: String) -> void: filter = v; _touch(); if nat: nat.set_filter(id, Data.IDX.get(v, 0))
	func _gi() -> String: return Data.KEYS[int(nat.belt_state(id).x)]
	func _si(v: String) -> void: nat.put_belt(id, Data.IDX[v], 0.0)
	func _gv() -> Dictionary: return Factory.unpack(nat.inv(id))
	func _sv(v: Dictionary) -> void: nat.set_inv(id, Factory.pack(v))
	func _go() -> Dictionary: return Factory.unpack(nat.out(id))
	func _so(v: Dictionary) -> void: nat.set_out(id, Factory.pack(v))
	func _ga() -> bool: return nat.status(id).x > 0.0
	func _gd() -> float: return nat.status(id).z
	func _gp() -> float: return nat.status(id).y

static func pack(d: Dictionary) -> PackedInt32Array:
	var r := PackedInt32Array(); r.resize(Data.KEYS.size())
	for k in d: r[Data.IDX[k]] = int(d[k])
	return r
static func unpack(a: PackedInt32Array) -> Dictionary:
	var r := {}
	for i in a.size(): if a[i] != 0: r[Data.KEYS[i]] = a[i]
	return r

static var RECIPE_IDS: Array = Data.RECIPES.keys()
var nat := NativeFactory.new()
var sim                                ## Sim or client world: needs .terrain .spice .claims
var all := {}                          ## id -> B
var machines: Array = []               ## everything that is not a conveyor
var count := {}                        ## type -> how many
var belts := 0
var next_id := 1
var gen: float: get = _gen
var draw: float: get = _draw
var sat: float: get = _sat
var made: Dictionary: get = _made      ## lifetime production per item

func _gen() -> float: return nat.gen_kw
func _draw() -> float: return nat.draw_kw
func _sat() -> float: return nat.sat
func _made() -> Dictionary:
	var r := {}; var a := nat.made_all()
	for i in a.size(): if a[i] > 0: r[Data.KEYS[i]] = a[i]
	return r
func load_made(d: Dictionary) -> void:
	var a := PackedInt64Array(); a.resize(Data.KEYS.size())
	for k in d: a[Data.IDX[k]] = d[k]
	nat.load_made(a)

func _init(s) -> void:
	sim = s; var rs := []
	for k in RECIPE_IDS:
		var r: Dictionary = Data.RECIPES[k]; var i := PackedInt32Array(); var o := PackedInt32Array()
		for q in r.input: i.append_array([Data.IDX[q], r.input[q]])
		for q in r.output: o.append_array([Data.IDX[q], r.output[q]])
		rs.append([float(r.time), i, o])
	nat.setup(Data.ITEMS.size(), rs, s.spice.nat, Data.IDX.raw_spice)

func at(t: Vector2i) -> B: return all.get(nat.id_at(t.x, t.y))
static func beltlike(b: B) -> bool: return b.kind in LOGISTICS

## "" if the building may stand here, otherwise the reason shown to the player.
func can_place(type: String, pos: Vector2i) -> String:
	var def: Dictionary = Data.BUILDINGS[type]; var lo := 1e9; var hi := -1e9; var sand := 0; var n: int = def.size
	for ty in n: for tx in n:
		var t := pos + Vector2i(tx, ty); var o := at(t)
		if o and not (def.kind == "belt" and o.kind == "belt" and o.type != type): return "Something is already here"
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
		if absf(p.x) > 930.0 or absf(p.y) > 930.0: return "Outside the survey area"
		var y: float = sim.terrain.height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
		if not sim.terrain.is_rock(p.x, p.y): sand += 1
	if hi - lo > 0.9 * n: return "Too steep"
	var c := (Vector2(pos) + Vector2(n, n) * 0.5) * Data.TILE
	match def.get("place", ""):
		"ore": if sim.terrain.ore_at(c) == "": return "Needs an ore vein"
		"spice":
			if sim.spice.amount_at(c) <= 0.0: return "Needs a spice field"
			if not sim.claims[sim.spice.erg_at(c)]: return "Buy the charter for this erg first"
		"sand": if sand < n * n * 0.9: return "Needs open sand"
	return ""

func add(type: String, pos: Vector2i, rot: int, id := 0) -> B:
	var b := B.new(); b.nat = nat; b.def = Data.BUILDINGS[type]; b.type = type; b.kind = b.def.kind; b.pos = pos; b.rot = rot; b.size = b.def.size
	b.maxhp = b.def.hp; b.hp = b.maxhp
	if id == 0: id = next_id
	b.id = id; next_id = maxi(next_id, id + 1); var keep := Vector2.ZERO
	if b.kind == "belt": var o := at(pos); if o: keep = nat.belt_state(o.id); remove(o)
	var product := 0
	if b.kind == "miner": product = Data.IDX[{"miner": sim.terrain.ore_at(b.center()), "sandpump": "sand", "windtrap": "water"}[type]]; b.data.item = Data.KEYS[product]
	nat.add(id, b.kind, pos.x, pos.y, rot, PackedFloat32Array([b.size, b.def.get("speed", 0.0), b.def.power, b.def.get("rate", b.def.get("burn_rate", 0.0)), b.def.get("cap", 0), product, Data.IDX.get(b.def.get("burn", ""), 0)]))
	if keep.x > 0.0: nat.put_belt(id, int(keep.x), keep.y)
	all[id] = b; b.touched = _touched; _touched[id] = true; count[type] = count.get(type, 0) + 1
	if beltlike(b): belts += 1
	else: machines.append(b)
	if b.kind == "crafter": set_recipe(b, Data.recipes_for(type)[0])
	elif b.kind == "port": set_recipe(b, str(Data.PORT_KEEP[1]))
	elif b.kind == "thumper": b.timer = Data.DRUM_TIME
	return b

func remove(b: B) -> void:
	if not all.has(b.id): return
	nat.remove(b.id); all.erase(b.id); _rows.erase(b.id); count[b.type] -= 1
	if beltlike(b): belts -= 1
	else: machines.erase(b)
func set_rot(b: B, r: int) -> void: b.rot = r; nat.set_rot(b.id, r)
## For a storage port the recipe is how many of the item it leaves in the hub.
func set_recipe(b: B, r: String) -> void:
	b.recipe = r; if b.kind == "port": nat.set_keep(b.id, int(r)); return
	nat.set_recipe(b.id, RECIPE_IDS.find(r))
func set_filter(b: B, item: String) -> void: b.filter = item

func tick(dt: float) -> void:
	var before := pack(sim.storage); var plates: int = before[Data.IDX.plate]
	var after := nat.tick(dt, before, sim._cap, sim.faith_boost(), sim.storm, sim.sunlight(), 3.0 if sim.techs.has("deep_drill") else 1.0)
	if after != before:
		for i in range(1, after.size()): if after[i] != before[i]: sim.storage[Data.KEYS[i]] = after[i]
		if after[Data.IDX.plate] > plates: sim._obj("feed_hub", after[Data.IDX.plate] - plates)
	var sold := nat.take_sold()
	for i in sold.size(): if sold[i] > 0: sim.market_sell(Data.KEYS[i], sold[i]); sim.stats.auto_sold = nat.auto_sold

func save() -> Array: return rows(capture())
## A copy of this moment, as cheap as it gets. `rows` turns it into what is saved, on any thread.
func capture() -> Array:
	for id in _touched:
		var b: B = all.get(id); if b: _rows[id] = [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter]
	_touched.clear(); var clocks := {}; for b: B in machines: clocks[b.id] = [b.acc, b.timer]
	return [all.keys(), _rows.duplicate(), clocks, nat.snapshot()]
var _rows := {}; var _touched := {}   ## id -> what is saved of it, never changed, only replaced
static func rows(c: Array) -> Array:
	var s: Array = c[3]; var belt := {}; var mach := {}; var n: int = s[3].size() / maxi(1, s[2].size()); var r := []; for i in s[0].size(): belt[s[0][i]] = s[1][i]
	for i in s[2].size(): mach[s[2][i]] = i
	for id in c[0]:
		var q: Array = c[1][id]; var w := q.duplicate(); var m: int = mach.get(id, -1); var k: Array = c[2].get(id, [0.0, 0.0])
		if Data.BUILDINGS[q[1]].kind in LOGISTICS: var at: Vector2 = belt.get(id, Vector2.ZERO); w.append_array([int(at.x), at.y])
		elif m < 0: w.append_array([{}, {}, PackedFloat32Array(), k[0], k[1]])
		else: w.append_array([unpack(s[3].slice(m * n, m * n + n)), unpack(s[4].slice(m * n, m * n + n)), s[5].slice(m * 5, m * 5 + 5), k[0], k[1]])
		r.append(w)
	return r

func load_from(a: Array) -> void:
	for d in a:
		var b := add(d[1], d[2], d[3], d[0]); b.hp = d[4]
		if d[5] != "": set_recipe(b, d[5])
		if d[6] != "": set_filter(b, d[6])
		if beltlike(b): nat.put_belt(b.id, d[7], d[8])
		else: b.inv = d[7]; b.out = d[8]; nat.set_mstate(b.id, d[9]); b.acc = d[10]; b.timer = d[11]
	capture()   # so the first save has nothing to catch up on
