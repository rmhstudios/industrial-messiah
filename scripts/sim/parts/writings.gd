class_name Writings extends Part
## Writings, a second recipe for something that is made already (`Data.RECIPES`, the rows with `writ`), and supplied defence (`Data.SUPPLY`).
## A writing belongs to the crew as research does: it is kept in `Sim.techs` under the recipe's own name, so saves and messages are as they were.
## The stronghold of a field holds its writings, a captain's keep the others: they are found when he falls for the first time. Where nobody can be driven out, in a
## world with *Swords into plowshares* or on ground that was settled before there were camps, they are learned at the scriptorium instead.
## One marked `lost` is none of these: it has no field and lies in the lost treasury alone, see the part `scrolls`.

var _fallen := {}   ## tower id -> seconds one of its watchmen has been missing while it is supplied and an enemy is near

static func ids() -> Array: return Data.RECIPES.keys().filter(func(r): return Data.RECIPES[r].has("writ"))
## The recipes of a machine, each writing right after the usual way to the same.
static func beside(machine: String) -> Array:
	var l := Data.recipes_for(machine).filter(func(r): return not Data.RECIPES[r].has("writ"))
	for id in ids(): if Data.RECIPES[id].machine == machine: var i := l.find(Data.RECIPES[id].of); l.insert(i + 1 if i >= 0 else l.size(), id)   # the usual one may be made elsewhere
	return l
static func price(id: String, crew: int) -> Dictionary:
	var p: Dictionary = Data.WRITING_PRICES[Data.RECIPES[id].field]; var r := {}; var m := lerpf(1.0, float(Data.CREWS[crew].cost), 0.6)
	for k in p.items: r[k] = int(ceil(p.items[k] * m))
	return r
func cost(id: String) -> float: return float(Data.WRITING_PRICES[Data.RECIPES[id].field].cost) * float(s.crew_def().cost) * s.mod("research")
static func rank(id: String) -> int: return Data.ERGS[Data.RECIPES[id].field].level

## Found: from now on every machine of its kind offers it. False: no writing, or known already. A machine that ran goes on as it was.
func learn(id: String, by := "") -> bool:
	if not Data.RECIPES.get(id, {}).has("writ") or s.techs.has(id): return false
	s.techs[id] = true; var d: Dictionary = Data.RECIPES[id]
	s.toast("%s%s: a writing for the %s" % [by + " found " if by != "" else "", d.name, Data.BUILDINGS[d.machine].name.to_lower()], "good")
	return true
## The stronghold beside that field has fallen. 0, the squatters, hold none.
func field(f: int) -> void:
	for id in ids(): if Data.RECIPES[id].get("field") == f and not Data.RECIPES[id].has("keep"): learn(id)

## The keep that holds a writing. The four stand beside the fields after those of the strongholds, in the same order.
func _keep(id: String) -> KeepRules.Held:
	var i: int = Data.RECIPES[id].get("field", 0) - Data.HELD.fields.size() - 1; var l: Array = s.parts.keep.list; return l[i] if Data.RECIPES[id].has("keep") and i >= 0 and i < l.size() else null
## Those that the scriptorium teaches in this world, whatever the rank.
func taught() -> Array:
	var peace: bool = s.promise().get("mods", {}).get("raids", 1.0) <= 0.0
	return ids().filter(func(id): return not s.techs.has(id) and not Data.RECIPES[id].has("lost") and (peace or (_keep(id) != null and _keep(id).never if Data.RECIPES[id].has("keep") else _settled(Data.RECIPES[id].field))))
func _settled(f: int) -> bool: return s.parts.strongholds.list.any(func(h): return h.q.id == Data.HELD.squat.size() + f - 1 and h.free == 2)
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "writ": return false
	if a.size() != 1 or not a[0] is String or not a[0] in taught() or s.level < rank(a[0]) or not s._at(p, "study"): return true
	var id: String = a[0]; var it := price(id, s.crew)
	if not s.can_afford(it, cost(id)): s.toast("Research needs more talents or materials", "bad", p.peer); return true
	s.pay(it, cost(id)); learn(id); s.happen("research", p.name, [id]); return true

# ---------------------------------------------------------------- supplied defence
func fed(b: Factory.B) -> bool: return b.def.has("burn") and not s.fac.rested.has(b.id) and s.fac.nat.supply(b.id) > 0.0
## How hard the watchmen of this tower strike.
func harm(home: Factory.B) -> float: return Data.SUPPLY.harm if fed(home) else 1.0
## Great bows, once a second: the serpent first, as ever. A supplied one strikes harder, and raiders under the open sky as well.
func bows() -> void:
	for b: Factory.B in s.fac.of("harpoon"):
		if s.fac.rested.has(b.id): continue
		var c := b.center(); var far: float = b.def.range * s.mod("sight"); var more := fed(b)
		var dps: float = b.def.dps * s.fac.sat * Data.psalm(s.psalms, "shelter") * s.mod("strike") * (Data.SUPPLY.harm if more else 1.0); var mark: Sim.Ent = null
		for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.driver == 0 and not Brood.ours(e.sub) and e.hp > 0.0 and (e.rogue or e.state == "circle") and e.pos.distance_to(c) < far: mark = e; break
		if mark == null and more:
			var bd := far
			for e: Sim.Ent in s.ents.values(): if Sim.on_foot(e) and not Strongholds.home(e) and e.pos.distance_to(c) < bd and not s.fac.indoors(Vector2i((e.pos / Data.TILE).floor())): bd = e.pos.distance_to(c); mark = e
		if mark == null: continue
		if more: s.fac.nat.burn(b.id, 1.0)
		s.fx("harpoon", s.terrain.at(c) + Vector3.UP * 3.0, s.terrain.at(mark.pos) + Vector3.UP * (3.0 if mark.kind == "worm" else 1.2))
		if mark.kind == "worm": s.hurt_worm(mark, dps)
		else: s.hurt_enemy(mark, dps * (b.def.get("pierce", 0.5) if Data.ENEMIES[mark.sub].shield else 1.0))
## A tower burns while an enemy is near enough for its watchmen, and then one who fell stands again soon.
func _towers() -> void:
	var near: Array = s.fac.of("barracks").filter(func(b): return fed(b) and s.ents.values().any(func(e): return Sim.on_foot(e) and not Strongholds.home(e) and e.pos.distance_to(b.center()) < Data.HELD.watch))
	for k in _fallen.keys(): if not near.any(func(b): return b.id == k): _fallen.erase(k)
	for b: Factory.B in near:
		s.fac.nat.burn(b.id, 1.0)
		if s.parts.watchmen.leader(b.id) or s.parts.watchmen.down(b.id) > 0: _fallen.erase(b.id); continue   # who went along and fell far off is not back in five seconds
		if s.ents.values().filter(func(e): return e.kind == "guard" and e.band == 0 and e.home == b.id).size() >= b.def.guards: _fallen.erase(b.id); continue
		_fallen[b.id] = _fallen.get(b.id, 0) + 1
		if _fallen[b.id] < Data.SUPPLY.again: continue
		_fallen.erase(b.id); var g := s.spawn("guard", b.center() + Vector2(4.5, 0)); g.home = b.id; g.maxhp = 120.0 + s.level * 12.0; g.hp = g.maxhp

func second() -> void:
	for f in range(1, Data.HELD.fields.size() + 1): if s.parts.strongholds.won(Data.HELD.squat.size() + f - 1): field(f)   # fallen before there were writings
	for id in ids(): var k := _keep(id); if k and k.given: learn(id, k.striker)
	_towers()

## sup: [id, how full: 0 empty, 1 low, 2 full] for each defence that has some or has a stream beside it. The others show no mark: nobody meant to feed them.
func state() -> Dictionary:
	var d := {}; var t := taught(); if t: d.study = t
	var l := PackedInt32Array()
	for k in ["turret", "harpoon", "barracks"]:
		for b: Factory.B in s.fac.of(k):
			var n: float = s.fac.nat.supply(b.id)
			if n > 0.0 or _led(b): l.append_array([b.id, 0 if n <= 0.0 else 2 if n >= Data.SUPPLY.full else 1])
	if l: d.sup = l
	return d
func _led(b: Factory.B) -> bool:
	for i in b.size:
		for t: Vector2i in [b.pos + Vector2i(-1, i), b.pos + Vector2i(b.size, i), b.pos + Vector2i(i, -1), b.pos + Vector2i(i, b.size)]: var o: Factory.B = s.fac.at(t); if o and o.kind in Factory.LOGISTICS: return true
	return false
