extends Feature
## The duel as it is seen and felt: the offer, the ring on the ground, the two bars at the top, the knee. Who your blade met is judged here,
## and whether you blocked, parried or were gone as well. The rules are in scripts/sim/parts/duel.gd.

const D := Data.DUEL; const STONES := 44
const STONE := Color(0.70, 0.66, 0.59)   ## pale limestone
var duels := []; var offers := {}; var fray := {}   ## fray: whoever was struck outside a duel, as in the part
var _foe := 0        ## whom you struck last there, or who struck you
var _sent: Variant = null; var _hold := -1; var _t := 0.0; var _ring: UI.Ring; var _took := 0
var _stones: MultiMeshInstance3D; var _laid := Vector2.INF; var _bars: Control; var _made := []; var _knelt := false

func _ready() -> void:
	var m := SphereMesh.new(); m.radius = 0.11; m.height = 0.12; m.radial_segments = 8; m.rings = 4
	var mat := StandardMaterial3D.new(); mat.albedo_color = STONE; mat.roughness = 1.0; mat.emission_enabled = true; mat.emission = STONE; mat.emission_energy_multiplier = 0.1; m.material = mat   # a little of its own light, so that the ring is found by night
	_stones = Mats.multi(m, STONES, false); _stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _stones.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); _stones.multimesh.visible_instance_count = 0; add_child(_stones)

func state(d: Dictionary) -> void: duels = d.get("d", []); offers = d.get("o", {}); fray = d.get("f", {})
func on(m: String, d: Variant) -> bool:
	if m == "duel": state(d); return true
	if m != "duel_struck": return false
	_struck(d[0], d[1], d[2]); return true
func mine() -> Dictionary:
	for d: Dictionary in duels: if w.my_id in [d.a, d.b]: return d
	return {}
func kneels(q: int) -> bool: return fray.has(q) and fray[q][2] > 0.0
## May you strike them, though you have no duel with them? The mirror of Duel._fray.
func foes(q: int) -> bool: return w.st.rules.get("blades", false) and mine().is_empty() and not kneels(q) and not kneels(w.my_id) and Duel.FRAYS.any(func(k): return w.feature(k).foes(q))
func name_of(peer: int) -> String: var p: Array = w.stat(peer); return String(p[Rows.Crew.NAME]).replace("{", "").replace("}", "") if p.size() > Rows.Crew.NAME else ""
func _other(d: Dictionary) -> int: return d.b if d.a == w.my_id else d.a
## A weapon of the five in hand.
func _drawn() -> bool: return w.player.blade.arm() != 0
func _facing(at: Vector3) -> bool: var to := at - w.player.pos; return Vector2(to.x, to.z).normalized().dot(Vector2(-sin(w.player.yaw), -cos(w.player.yaw))) > 0.6

func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	if not w.st.rules.get("blades", false) or not Settings.v.blades: return {}
	var p := w.player; if mine() or p.vehicle or p.worm or p.on or p.dead or w.feature("bearer").who() == w.my_id: return {}
	if offers.has(w.my_id): var o: Array = offers[w.my_id]; return {text = "{guard} meet %s's blade" % name_of(o[0]), bar = o[1] / D.answer}
	if not _drawn(): return {}
	for q: int in w.ents.people:
		var a: Dictionary = w.ents.people[q]; if q == w.my_id or q == w.feature("bearer").who() or not a.has("at") or a.dead or a.vehicle or a.worm or a.on or p.pos.distance_to(a.at) > D.ask or not _facing(a.at): continue
		if offers.has(q): return {text = "Waiting for %s" % name_of(q)} if offers[q][0] == w.my_id else {}
		return {use = "duel", id = q, text = "Hold to challenge %s" % name_of(q)}
	return {}
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "duel": return false
	_hold = t.id; _t = 0.0; return true
func released(_a: String) -> void: _hold = -1; if _ring: _ring.visible = false

## The blade came down: did it meet the one you duel?
func blow(_at: Vector3, _way: Vector3, _most: int) -> void:
	var d := mine(); var p := w.player; if d and d.phase != "fight" or not p.act in [Figures.LIGHT, Figures.HEAVY] or not _drawn(): return
	for q: int in ([_other(d)] if d else w.ents.people.keys().filter(func(o): return o != w.my_id and foes(o))): _met(q)
func _met(q: int) -> void:
	var p := w.player; var a: Dictionary = w.ents.people.get(q, {}); if not a.has("at") or absf(a.at.y - p.pos.y) > 2.0: return
	var n: String = p.blade.wielded(); var b := 3 if p.act == Figures.HEAVY else mini(p.blade.stage, 2)
	if not Arms.met(n, b, p.p2(), p.yaw, Vector2(a.at.x, a.at.z)): return
	_foe = q; Net.send("duel_hit", [q, b, int(Data.WEAPONS[n].num)]); w.tempo.land(int(Data.WEAPONS[n].num), mini(b, 3)); w.fx.sparks(a.at + Vector3.UP * 1.2, 6); Pad.buzz(0.5, 0.9 if b >= 3 else 0.45, 0.1)
## Their blade reached you, by their eyes. What you did against it is yours to say.
func _struck(by: int, from: Vector2, blow_: int) -> void:
	var p := w.player; var how := "dodge" if p.dodge_t > 0.0 else p.blade.guard(from)
	_foe = by; Net.send("duel_took", [by, how])
	if how == "dodge": return
	if how == "parry": Pad.buzz(1.0, 0.7, 0.16); w.tempo.strike(3); w.effect("parry", p.pos, 0); return
	Sfx.play("smite" if blow_ >= 3 and how == "" else "swing_heavy", p.pos + Vector3.UP); Pad.buzz(0.4 if how else 0.9, 0.4 if how else 0.9, 0.14)
	if how == "": w.shake(0.3 if blow_ >= 3 else 0.14); w.fx.sparks(p.pos + Vector3.UP * 1.2, 10)
	else: w.effect("block", p.pos, 0)

func step(dt: float) -> void:
	var p := w.player
	if _sent != Settings.v.blades and not w.title: _sent = Settings.v.blades; Net.send("blades", [_sent])
	for q: int in offers: offers[q][1] = maxf(0.0, offers[q][1] - dt)
	if _hold >= 0:
		if p.target.get("use", "") != "duel" or p.target.get("id", -1) != _hold: released("use")
		else:
			_t += dt; var r := _the_ring(); r.visible = true; r.position = w.hud.overlay.size * 0.5 + Vector2(-32, 26); r.value = _t / D.hold; r.shown = r.value; r.queue_redraw()
			if _t >= D.hold: Net.send("duel_offer", [_hold]); Sfx.play("draw", p.pos); released("use")
	# whoever is asked answers by raising their blade towards who asked
	if offers.has(w.my_id) and p.anim & 31 == Figures.BLOCK and _drawn():
		var from: int = offers[w.my_id][0]; var a: Dictionary = w.ents.people.get(from, {})
		if _took != from and a.has("at") and _facing(a.at): _took = from; Net.send("duel_take", [from])
	if not offers.has(w.my_id): _took = 0
	var d := mine()
	var kneel: bool = not d.is_empty() and d.phase == "kneel" and d.lost == w.my_id or kneels(w.my_id)
	if kneel != _knelt:
		_knelt = kneel
		if kneel: p.unbind(); p.builder.set_build(""); p.gamepad.pad_let_go(); p.drop_deeds(); p.bound = true; p.pace = 0.0; p.manner = Figures.KNEEL; Sfx.play("cloth", p.pos)
		else: p.unbind()
	_lay(d if d else (duels[0] if duels else {})); _show(d if d or not (fray.has(w.my_id) or fray.has(_foe)) or w.ents.people.get(_foe, {}).is_empty() else {a = w.my_id, b = _foe, hp = [w.my_id, _foe].map(func(q): return fray[q][0] if fray.has(q) else D.hp), won = [0, 0], of = 1})
func _the_ring() -> UI.Ring:
	if _ring == null: _ring = UI.Ring.new(64); _ring.color = UI.SPICE; _ring.visible = false; _ring.size = Vector2(64, 64); w.hud.overlay.add_child(_ring)
	return _ring
## Pale stones round about, so that one sees where it ends without looking down for it.
func _lay(d: Dictionary) -> void:
	var at: Vector2 = d.get("c", Vector2.INF); if at == _laid: return
	_laid = at; var mm := _stones.multimesh; mm.visible_instance_count = 0 if at == Vector2.INF else STONES; if at == Vector2.INF: return
	for i in STONES: var q := at + Vector2.from_angle(i * TAU / STONES) * D.ring * 0.5; mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 if i % 4 else 1.7)), w.terrain.at(q) + Vector3.UP * 0.07))
## Two bars at the top middle, yours on the left, and for best of three what each has won. Nothing else.
func _show(d: Dictionary) -> void:
	if d.is_empty():
		if _bars: _bars.visible = false
		return
	if _bars == null: _make_bars()
	_bars.visible = w.hud.win == null
	var i := 0 if d.a == w.my_id else 1
	for k in 2:
		var j := i if k == 0 else 1 - i; var row: Array = _made[k]
		row[0].text = name_of(d.a if j == 0 else d.b); row[1].value = d.hp[j] / D.hp; row[2].visible = d.of == 3; row[2].put(d.won[j])
func _make_bars() -> void:
	var h := UI.h(20); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.anchor_left = 0.5; h.anchor_right = 0.5; h.offset_left = -210; h.offset_right = 210; h.offset_top = 76; h.offset_bottom = 120
	for k in 2:
		var v := UI.v(4); v.custom_minimum_size.x = 200; var head := UI.h(8); var name_ := UI.label("", UI.NOTE, UI.BONE, "body", 700); var won := UI.pips(0, 2)
		var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(200, 10), UI.GOOD if k == 0 else UI.RUST)
		if k: head.alignment = BoxContainer.ALIGNMENT_END; head.add_child(won); head.add_child(name_)
		else: head.add_child(name_); head.add_child(won)
		v.add_child(head); v.add_child(bar); h.add_child(v); _made.append([name_, bar, won])
	_bars = h; w.hud.overlay.add_child(h)
