extends Feature
## What a player has of the flood: the table where the crew asks for rain, the water that rises, the ark and its places, and what may come along. The ship
## itself is in ark.gd, the rain in rain.gd, its window in ark_page.gd.

const F := Data.FLOOD; const A := Data.ARK
var now := Flood.NONE; var t := 0.0; var rain: Rain; var ship: Ark; var page_ := ArkPage.new()
var have := {}; var rows: Array = []; var willing: Array = []; var offer: Array = []   ## handed over, aboard: [kind, name, icon, who, part, id], who wants the door shut, what could still go aboard: [part, kind, id, name, icon]
var _id := 0; var _table: Node3D; var _spot := Vector2.INF; var clock := 0.0

func _ready() -> void:
	rain = Rain.new(w); add_child(rain); ship = Ark.new(w); add_child(ship); page_.f = self
func warm(stand: Node3D) -> void: var q := MultiMeshInstance3D.new(); q.multimesh = rain.multimesh; stand.add_child(q)
func _exit_tree() -> void: rain.stop()

# ---------------------------------------------------------------- the host's word
func on(m: String, d: Variant) -> bool:
	match m:
		"ark_list": offer = d[0]; page_.fresh()
		"ark_shut": Terrain.ahead(d[0])
		_: return false
	return true
func hello(d: Dictionary) -> void: if d.has("next"): Terrain.ahead(d.next)
func state(d: Dictionary) -> void:
	_stand(d.get("table", Vector2.INF)); var was := now; now = d.get("phase", Flood.NONE); if now == Flood.NONE: _dry(); return
	var to: float = d.get("t", t); if was != now or absf(to - t) > 0.5: t = to
	have = d.get("have", {}); rows = d.get("rows", []); willing = d.get("ready", []); _again()
	if d.has("at"): ship.lay(d.at, d.yaw); ship.build(storeys())
	_id = 0; for e in w.ents.view.values(): if e.kind == "ark": _id = e.id
	if was == Flood.NONE: _shown = level()
	_rise(0.0); for b: Factory.B in w.fac.of("hatch"): w.builds.hide_away(b)
	page_.fresh(); if now > Flood.RAIN and w.hud.win and w.hud.tab == id: w.hud.close()
	if now == Flood.LAND: Net.quiet = -1.0; w.hud.visible = false   # the host says nothing more until everybody goes over, and that is no reason to worry. Crossing takes the last picture, without the screen's own signs

# ---------------------------------------------------------------- what you did yourself is there at once
var _mine: Array = []   ## [until when, what, ...]: deeds of yours that the host's next word may not know yet
func _do(what: Array) -> void: _mine.append([clock + 2.0] + what); _again(); ship.build(storeys()); page_.fresh()
func _again() -> void:
	_mine = _mine.filter(func(q): return q[0] > clock); rows = rows.duplicate(); have = have.duplicate(); willing = willing.duplicate()
	for q in _mine:
		match q[1]:
			"give": have[q[2]] = maxi(have.get(q[2], 0), q[3])
			"load": if _row(q[2][4], q[2][5]) < 0: rows.append(q[2])
			"unload": var i := _row(q[2], q[3]); if i >= 0: rows.remove_at(i)
			"ready": willing.erase(w.my_id); if q[2]: willing.append(w.my_id)
func _row(part: String, what: String) -> int: return rows.find_custom(func(r): return r[4] == part and r[5] == what)
func wanted(item: String) -> int: return maxi(0, Flood.need(item) - int(have.get(item, 0)))
func storeys() -> Array: return A.storeys.map(func(q): return q.keys().all(func(k): return have.get(k, 0) >= q[k]))
func room() -> int: var l := storeys(); return A.most - l.count(false) if l[0] else int(A.raft)
func give(item: String) -> void:
	var n := mini(wanted(item), int(w.st.storage.get(item, 0))); if n <= 0: return
	w.guess.act("ark_give", [item, n]); Sfx.play("drop"); _do(["give", item, int(have.get(item, 0)) + n])
func stow(q: Array) -> void:
	if rows.size() >= room() or _row(q[0], q[2]) >= 0: return
	Net.send("ark_load", [q[0], q[2]]); Sfx.play("build"); _mine = _mine.filter(func(o): return o[1] != "unload" or o[2] != q[0] or o[3] != q[2]); _do(["load", [q[1], q[3], q[4], w.my_stat()[1], q[0], q[2]]])
func take_out(r: Array) -> void:
	Net.send("ark_unload", [r[4], r[5]]); Sfx.play("unbuild"); _mine = _mine.filter(func(o): return o[1] != "load" or o[2][4] != r[4] or o[2][5] != r[5]); _do(["unload", r[4], r[5]])
func shut(yes: bool) -> void: Net.send("ark_ready", [yes]); _mine = _mine.filter(func(o): return o[1] != "ready"); _do(["ready", yes])

# ---------------------------------------------------------------- the water
## Reckoned from the same table as on the host, so that it rises evenly between two of its words.
const LIE := 1.4   ## metres the back of a serpent lies under the water it swims in
var _shown := 0.0; var _pace := Flood._hurry()
func level() -> float: return Data.flood_level(t if now == Flood.RAIN else F.time, w.terrain.level)
func _rise(dt: float) -> void:
	var y := level(); _shown = move_toward(_shown, y, dt * 2.0 * _pace) if absf(y - _shown) < 3.0 else y
	w.fac.water = _shown; w.garden.lift(_shown); w.ents.worms.sea(_shown - LIE); w.ents.ride.sea(_shown); ship.swim(dt, _shown)
func _dry() -> void:
	if w.fac.water == -INF: return
	w.fac.water = -INF; w.garden.lift(w.terrain.level); w.ents.worms.sea(-INF); w.ents.ride.sea(-INF); ship.gone(); have = {}; rows = []; willing = []; offer = []; _mine = []; _id = 0
func step(dt: float) -> void:
	clock += dt
	rain.step(dt, 0.0 if not now in [Flood.RAIN, Flood.DARK] else 0.4 + 0.6 * smoothstep(5.0, 60.0, t) if now == Flood.RAIN else 1.0, 3.0)
	if _table: var q: Node3D = _table.get_node_or_null("water"); if q: q.position.y = _still_ + sin(clock * 0.9) * 0.02
	if now == Flood.NONE: return
	t += dt * _pace; _rise(dt)

# ---------------------------------------------------------------- the table and the hull
var _still_ := 0.0
func _stand(at: Vector2) -> void:
	if at == _spot: return
	_spot = at; if _table: _table.visible = at.is_finite()
	if not at.is_finite(): return
	if _table == null: _table = Mats.node("flood_table"); add_child(_table); var q: Node3D = _table.get_node_or_null("water"); _still_ = q.position.y if q else 0.0
	var home: Factory.B = w.fac.home(); var to: Vector2 = home.center() - at if home else Vector2.DOWN; _table.position = w.terrain.at(at); _table.rotation.y = atan2(to.x, to.y)
func round(p: Vector2, r: float) -> Vector2:
	if ship.visible: p = ship.round(p, r)
	if not _spot.is_finite(): return p
	var d := p - _spot; var n := d.length(); return p if n > 1.1 + r else _spot + (d / n if n > 0.01 else Vector2.RIGHT) * (1.1 + r)
## Where the pilgrims go: to the ark, as long as somebody can still come aboard on foot.
func calls() -> Vector2: return ship.at if now == Flood.RAIN and ship.visible and ship.afloat < 0.7 else Vector2.INF
## Do you sit in it, and does it still rain on you?
func sits() -> bool: return _id != 0 and w.player.on == _id and now == Flood.RAIN
func seat(i: int) -> Transform3D: return ship.seat(i)
## What the rays have to see of it: [model, its node].
func bodies() -> Array:
	var r := []; if _table and _table.visible: r.append(["flood_table", _table])
	if ship.visible: r.append(["ark%d" % ship.stage, ship._stages[ship.stage]]); for h in ship._hatches: if h.visible: r.append(["hatch", h])
	return r
func aim(o: Vector3, d: Vector3) -> Dictionary:
	var p := w.player; if p.vehicle or p.worm or p.tumbling or p.dead: return {}
	var hold := {use = "ark_hold", text = "Open the hold"}
	if sits(): return hold if d.dot((ship.to_global(Vector3(0, 4.5, 3.0)) - o).normalized()) > 0.94 else {use = "ark_out", text = "Step off"}
	if p.on: return {}
	if now == Flood.NONE: return {use = "rain", text = "Call the rain"} if _spot.is_finite() and p.p2().distance_to(_spot) < 3.6 and d.dot((w.terrain.at(_spot) + Vector3.UP * 0.5 - o).normalized()) > 0.8 and not w.feature("votes").open_ else {}
	if now != Flood.RAIN or ship.gap(p.p2()) > A.reach: return {}
	var door := ship.door(); var to := door - o; if Vector2(door.x, door.z).distance_to(p.p2()) < 9.0 and d.cross(to).length() < 2.6 and d.dot(to) > 0.0: return hold
	return {use = "ark_in", text = "Come aboard"} if ship.seen(o, d) < 22.0 else {}
func use(q: Dictionary) -> bool:
	var p := w.player
	match q.get("use", ""):
		"rain": p.gesture(Figures.USE); Net.send("rain")
		"ark_hold": w.hud.open(id)
		"ark_in": if _id: Sfx.play("cloth", p.pos); p.climb("ark_in", [], _id, _free(), p.pos)
		"ark_out": var at := Flood.beside(w.fac, ship.at, ship.yaw); willing.erase(w.my_id); p.climb("ark_out", [], 0, 0, Vector3(at.x, p._shore(w.terrain.at(at)), at.y) if at.is_finite() else p.pos)
		_: return false
	return true
## The seat the host will give you.
func _free() -> int:
	var had := []; for k in w.ents.people: if k != w.my_id and w.ents.people[k].on == _id: had.append(w.ents.people[k].seat)
	var i := 0; while i in had: i += 1
	return i
func line() -> String: return "The door shuts in %s" % UI.clock(F.time - t) if now == Flood.RAIN else ""
func goal() -> Array: return [ship.at, "Gopher ark"] if now == Flood.RAIN and ship.visible and w.player.on == 0 and ship.gap(w.player.p2()) > 12.0 and w.hud.way == "" else []

func rehearse(yes: bool) -> void: page_.rehearse(yes)
func draw_page(c: Control) -> void: page_.draw(c)
func page_size() -> Vector2: return ArkPage.SIZE
