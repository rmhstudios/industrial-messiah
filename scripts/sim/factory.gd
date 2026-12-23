class_name Factory
extends RefCounted
## Tile based production. One item per belt tile, machines with input buffers, one power grid.
## Pure logic: no nodes, so tests can run thousands of ticks headless.

const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

class B:
	var id := 0; var type := ""; var def: Dictionary; var kind := ""
	var pos := Vector2i.ZERO; var rot := 0; var size := 1
	var hp := 1.0; var maxhp := 1.0
	var item := ""; var prog := 0.0            # belts
	var recipe := ""; var inv := {}; var out := {}; var busy := false; var active := false
	var rr := 0; var outs: Array = []; var next: B = null; var link: B = null; var entry := false
	var filter := ""; var timer := 0.0; var acc := 0.0; var idle := 0.0; var data := {}
	func center() -> Vector2: return (Vector2(pos) + Vector2(size, size) * 0.5) * Data.TILE

var sim                                ## Sim (untyped to avoid a cyclic class reference)
var all := {}                          ## id -> B
var tiles := {}                        ## Vector2i -> B
var order: Array = []                  ## belt-like buildings, downstream first
var machines: Array = []
var topo := true
var next_id := 1
var version := 0                       ## bumps whenever the belt list changes
var gen := 0.0; var draw := 0.0; var sat := 1.0
var made := {}                         ## lifetime production per item

func _init(s) -> void: sim = s

func footprint(type: String, pos: Vector2i) -> Array:
	var n: int = Data.BUILDINGS[type].size; var r := []
	for y in n: for x in n: r.append(pos + Vector2i(x, y))
	return r

## "" if the building may stand here, otherwise the reason shown to the player.
func can_place(type: String, pos: Vector2i) -> String:
	var def: Dictionary = Data.BUILDINGS[type]; var lo := 1e9; var hi := -1e9; var sand := 0; var n: int = def.size
	for t in footprint(type, pos):
		var o: B = tiles.get(t)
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
			if not sim.claims[sim.spice.erg[SpiceField.index(c)] - 1]: return "Buy the charter for this erg first"
		"sand": if sand < n * n * 0.9: return "Needs open sand"
	return ""

func add(type: String, pos: Vector2i, rot: int, id := 0) -> B:
	var b := B.new(); b.def = Data.BUILDINGS[type]; b.type = type; b.kind = b.def.kind; b.pos = pos; b.rot = rot; b.size = b.def.size
	b.maxhp = b.def.hp; b.hp = b.maxhp
	if id == 0: id = next_id
	b.id = id; next_id = maxi(next_id, id + 1)
	for t in footprint(type, pos):
		var o: B = tiles.get(t)
		if o: b.item = o.item; b.prog = o.prog; remove(o)
	for t in footprint(type, pos): tiles[t] = b
	all[b.id] = b
	if b.kind == "crafter":
		var r := Data.recipes_for(type); b.recipe = r[0] if not r.is_empty() else ""
	elif b.kind == "miner":
		b.data.item = {"miner": sim.terrain.ore_at(b.center()), "sandpump": "sand", "windtrap": "water"}[type]
	elif b.kind == "thumper": b.timer = 180.0
	topo = true; return b

func remove(b: B) -> void:
	for t in footprint(b.type, b.pos):
		if tiles.get(t) == b: tiles.erase(t)
	all.erase(b.id); topo = true

static func beltlike(b: B) -> bool: return b.kind in ["belt", "splitter", "sorter", "tunnel"]

func rebuild() -> void:
	topo = false; version += 1; order.clear(); machines.clear()
	for b in all.values(): b.next = null; b.link = null; b.entry = false; b.outs = []
	var ids := all.keys(); ids.sort()
	for id in ids:
		var b: B = all[id]
		if b.kind == "tunnel" and b.link == null:
			for i in range(1, 7):
				var o: B = tiles.get(b.pos + DIRS[b.rot] * i)
				if o and o.kind == "tunnel" and o.rot == b.rot and o.link == null: b.link = o; b.entry = true; o.link = b; break
		if beltlike(b): b.next = tiles.get(b.pos + DIRS[b.rot])
		else:
			machines.append(b)
			for s in b.size:
				for q in [[Vector2i(b.size, s), 0], [Vector2i(s, b.size), 1], [Vector2i(-1, s), 2], [Vector2i(s, -1), 3]]:
					var o: B = tiles.get(b.pos + q[0])
					if o and beltlike(o) and o.rot == q[1]: b.outs.append(o)
	var seen := {}
	for id in ids:
		var b: B = all[id]
		if not beltlike(b): continue
		var chain := []
		while b and beltlike(b) and not seen.has(b.id):
			seen[b.id] = true; chain.append(b)
			b = b.link if b.kind == "tunnel" and b.entry else b.next
		chain.reverse(); order.append_array(chain)

func accept(b: B, item: String, from: B) -> bool:
	match b.kind:
		"belt":
			if b.item != "" or b.next == from and from != null and beltlike(from) and from.next == b: return false
			b.item = item; b.prog = 0.0; return true
		"splitter", "sorter":
			if b.item != "": return false
			b.item = item; b.prog = 0.0; b.data.from = from.id if from else 0; return true
		"tunnel":
			if b.item != "" or (b.link and not b.entry and from != b.link): return false
			b.item = item; b.prog = 0.0; return true
		"crafter":
			if b.recipe == "": return false
			var need: int = Data.RECIPES[b.recipe].input.get(item, 0)
			if need == 0 or b.inv.get(item, 0) >= maxi(need * 3, 4): return false
			b.inv[item] = b.inv.get(item, 0) + 1; return true
		"hub": return sim.deposit(item, 1) == 1
		"crate":
			if b.acc >= b.def.cap: return false
			b.inv[item] = b.inv.get(item, 0) + 1; b.acc += 1; return true
		"seller":
			if b.acc >= 40: return false
			b.inv[item] = b.inv.get(item, 0) + 1; b.acc += 1; return true
		"burner":
			if item != b.def.burn or b.inv.get(item, 0) >= 20: return false
			b.inv[item] = b.inv.get(item, 0) + 1; return true
	return false

func _emit(b: B, item: String) -> bool:
	for i in b.outs.size():
		var o: B = b.outs[(b.rr + i) % b.outs.size()]
		if accept(o, item, b): b.rr = (b.rr + i + 1) % b.outs.size(); return true
	return false

func tick(dt: float) -> void:
	if topo: rebuild()
	_belts(); _power(dt)
	var boost: float = sat * sim.faith_boost()
	for b: B in machines:
		match b.kind:
			"crafter": _craft(b, dt * boost)
			"miner":
				b.active = b.outs.size() > 0 and b.out.get(b.data.item, 0) < 5
				if b.active: b.acc += b.def.rate / 60.0 * dt * boost
				while b.acc >= 1.0: b.acc -= 1.0; b.out[b.data.item] = b.out.get(b.data.item, 0) + 1; _count(b.data.item, 1)
				_flush(b)
			"derrick":
				b.active = b.out.get("raw_spice", 0) < 8 and b.outs.size() > 0
				if b.active:
					var mul := 3.0 if sim.techs.has("deep_drill") else 1.0
					var got: float = sim.extract(b.center(), b.def.rate / 60.0 * dt * boost * mul, 20.0)
					b.acc += got; b.data.dry = got <= 0.0; b.active = got > 0.0
					while b.acc >= 1.0: b.acc -= 1.0; b.out["raw_spice"] = b.out.get("raw_spice", 0) + 1
				_flush(b)
			"pad": 
				if b.out.get("raw_spice", 0) > 0: for i in b.outs.size(): if b.out.raw_spice > 0 and _emit(b, "raw_spice"): b.out.raw_spice -= 1
			"crate":
				for k in b.inv.keys():
					if b.inv[k] > 0 and _emit(b, k):
						b.inv[k] -= 1; b.acc -= 1
						if b.inv[k] == 0: b.inv.erase(k)
						break
			"port":
				if b.filter != "" and b.outs.size() > 0 and sim.storage.get(b.filter, 0) > 0:
					for i in b.outs.size(): if sim.storage.get(b.filter, 0) > 0 and _emit(b, b.filter): sim.storage[b.filter] -= 1
			"seller":
				b.timer += dt * 10.0 * sat
				b.active = b.acc > 0
				while b.timer >= 1.0:
					b.timer -= 1.0
					if b.acc > 0:
						var k: String = b.inv.keys()[b.rr % b.inv.size()]; b.rr += 1; b.inv[k] -= 1; b.acc -= 1
						if b.inv[k] == 0: b.inv.erase(k)
						sim.market_sell(k, 1); sim.stats.auto_sold = sim.stats.get("auto_sold", 0) + 1

func _count(item: String, n: int) -> void: made[item] = made.get(item, 0) + n

func _flush(b: B) -> void:
	for k in b.out:
		while b.out[k] > 0 and _emit(b, k): b.out[k] -= 1

func _craft(b: B, dt: float) -> void:
	_flush(b)
	if b.recipe == "": b.active = false; return
	var r: Dictionary = Data.RECIPES[b.recipe]
	if not b.busy:
		for k in r.input: if b.inv.get(k, 0) < r.input[k]: b.active = false; b.idle += dt; return
		for k in r.output: if b.out.get(k, 0) >= maxi(r.output[k] * 2, 4): b.active = false; return
		for k in r.input: b.inv[k] -= r.input[k]
		b.busy = true; b.prog = 0.0
	b.active = true; b.idle = 0.0; b.prog += dt / r.time
	if b.prog >= 1.0:
		b.busy = false; b.prog = 0.0
		for k in r.output: b.out[k] = b.out.get(k, 0) + r.output[k]; _count(k, r.output[k])
		_flush(b)

func _belts() -> void:
	for b: B in order:
		if b.item == "": continue
		if b.prog < 1.0:
			b.prog += b.def.speed
			if b.prog < 0.999: continue
			b.prog = 1.0
		var ok := false
		match b.kind:
			"belt": ok = b.next != null and accept(b.next, b.item, b)
			"tunnel":
				if b.entry: ok = accept(b.link, b.item, b)
				elif b.next: ok = accept(b.next, b.item, b)
			"splitter":
				for i in 4:
					var d := (b.rr + i) % 4; var o: B = tiles.get(b.pos + DIRS[d])
					if o == null or o.id == b.data.get("from", 0) or (beltlike(o) and o.rot == (d + 2) % 4): continue
					if accept(o, b.item, b): b.rr = (d + 1) % 4; ok = true; break
			"sorter":
				if b.item == b.filter: ok = b.next != null and accept(b.next, b.item, b)
				else:
					for i in 2:
						var d := (b.rot + (1 if (b.rr + i) % 2 == 0 else 3)) % 4; var o: B = tiles.get(b.pos + DIRS[d])
						if o == null or (beltlike(o) and o.rot == (d + 2) % 4): continue
						if accept(o, b.item, b): b.rr += i + 1; ok = true; break
		if ok: b.item = ""; b.prog = 0.0

func _power(dt: float) -> void:
	gen = 0.0; draw = 0.0
	for b: B in machines:
		var p: float = b.def.power
		match b.kind:
			"wind": gen += p * (1.0 + sim.storm * 0.8)
			"solar": gen += p * sim.sunlight()
			"burner":
				if b.timer <= 0.0 and b.inv.get(b.def.burn, 0) > 0: b.inv[b.def.burn] -= 1; b.timer = 60.0 / b.def.burn_rate
				b.active = b.timer > 0.0
				if b.active: b.timer -= dt * clampf(b.data.get("load", 1.0), 0.15, 1.0); gen += p
			_:
				if p > 0.0: gen += p
				elif p < 0.0: draw += -p * (1.0 if b.active or b.kind in ["turret", "harpoon", "repair", "dock"] else 0.2)
	sat = 1.0 if draw <= gen else maxf(0.12, gen / draw)
	var load := clampf(draw / maxf(gen, 1.0), 0.0, 1.0)
	for b: B in machines: if b.kind == "burner": b.data.load = load

func save() -> Array:
	var r := []
	for b: B in all.values():
		r.append([b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter, b.inv, b.out, b.item, b.prog, b.acc, b.timer, b.data, b.busy])
	return r

func load_from(a: Array) -> void:
	for d in a:
		var b := add(d[1], d[2], d[3], d[0]); b.hp = d[4]; b.recipe = d[5]; b.filter = d[6]; b.inv = d[7]; b.out = d[8]
		b.item = d[9]; b.prog = d[10]; b.acc = d[11]; b.timer = d[12]; b.data = d[13]; b.busy = d[14]
