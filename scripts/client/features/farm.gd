extends Feature
## Milk and honey as you see it: how high the crops stand, what a hand can do at a field, a hive or a fold, the feast on the table, and how long one
## still does you good. The rules are in `Farm`, the numbers in `Data.FARM` and `Data.FEAST`.

const F := Data.FARM; const T := Data.FEAST
const UNTOLD := 0.6; const SOWN := 0.3   ## how high a crop stands of which the host has said nothing, and one that was sown or cut just now
const RISE := 0.7; const CUT := 3.0      ## of their height in a second, where the host's word is far from what you see
const WAIT := 1.5                        ## seconds until the host must have heard that you were there
const HUM := 16.0                        ## metres
const TAKE := {field = "Harvest", vineyard = "Harvest", hive = "Take", seine = "Take", fold = "Take"}
var fed := 0.0; var tables := []         ## seconds a feast still does you good, and the ids of tables with one on them
var _all := T.time                       ## how long that was when it began
var _moves := {}; var _done := {}; var _ate := {}   ## id -> how high it is to stand. Tended just now: id -> seconds. Tables you ate at -> since when
var _near := {}; var _t := 0.0   ## hive -> blossoms, as long as nothing that blossoms comes or goes
var _gauge := UI.v(1); var _ring := UI.Ring.new(54.0); var _left := UI.label("", UI.NOTE, UI.BONE, "num", 700); var _behind := false

func _ready() -> void:
	_gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _gauge.visible = false; _ring.color = UI.GOOD; var i := UI.icon("feast", 34.0); i.set_anchors_preset(Control.PRESET_FULL_RECT); for s in 4: i.set_offset(s, 10.0 if s < 2 else -10.0)
	_ring.add_child(i); _left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _gauge.add_child(_ring); _gauge.add_child(_left); w.hud.vitals.add_child(_gauge)
	for b: Factory.B in w.fac.of("grower"): _stand(b, UNTOLD)
	w.builds.changed.connect(_came)
func _came(b: Factory.B, there: bool) -> void:
	if b.type in F.flowers: _near.clear()
	if not there: _moves.erase(b.id); _done.erase(b.id)
	elif b.kind == "grower" and not b.data.has("full"): _stand(b, SOWN)
func _stand(b: Factory.B, high: float) -> void: w.builds.fill(b, 1.0 if b.type == "hive" else 0.0 if b.type == "seine" else high)

# ---------------------------------------------------------------- what the host tells
func hello(d: Dictionary) -> void: fed = 0.0; tables = []; _ate.clear(); state(d)
func state(d: Dictionary) -> void:
	var left := float((d.get("fed", {}) as Dictionary).get(w.my_stat()[Rows.Crew.NAME], 0.0)); if absf(left - fed) > 1.5 or left == 0.0: _all = maxf(T.time, left) if left > fed + 1.5 else _all; fed = left   # else it would jump to and fro
	_lay(d.get("tables", [])); for table in _ate.keys(): if not table in tables and _t - _ate[table] > WAIT: _ate.erase(table)
func _lay(now: Array) -> void:
	if now == tables: return
	tables = now.duplicate(); for b: Factory.B in w.fac.of("table"): w.builds.fill(b, float(b.id in tables))
func on(m: String, d: Variant) -> bool:
	if m != "feast": return false
	var mine: bool = d[0] == w.my_stat()[Rows.Crew.NAME]; var b: Factory.B = w.fac.all.get(d[1]); if not d[1] in tables: _lay(tables + [d[1]])
	if mine: _ate[d[1]] = _t
	if b == null: return true
	var at := _top(b, 1.0); if not mine: Sfx.play("feast", at)
	w.fx.burst("petals", at)
	if not mine and not w.title and w.player.p2().distance_to(b.center()) < F.near: w.hud.toast("%s joined the feast" % d[0] if _ate.has(d[1]) else "%s keeps a feast. Join within %d s" % [d[0], T.together], "good")
	return true
func swift(r: PackedByteArray) -> void:
	@warning_ignore("integer_division")
	for i in r.size() / Farm.ROW:
		var b: Factory.B = w.fac.all.get(r.decode_u32(i * Farm.ROW)); if b == null or b.kind != "grower" or _done.has(b.id): continue   # that was said before you were there
		b.data.ripe = r[i * Farm.ROW + 5]; _to(b, r[i * Farm.ROW + 4] / 255.0)
## A step of a second is too small to be seen, more of it takes a while. Of a hive only the bees tell something.
func _to(b: Factory.B, high: float) -> void:
	if b.type == "seine": high = minf(1.0, float(b.data.get("ripe", 0)) / b.def.cap) ** 0.5
	if b.type == "hive": high = float(alive(b) > 0.01 and blossoms(b) > 0)
	var gap := absf(high - b.data.get("full", 0.0)); _moves.erase(b.id)
	if gap > 0.1: _moves[b.id] = high
	elif gap > 0.003: w.builds.fill(b, high)

# ---------------------------------------------------------------- how it does
func alive(b: Factory.B) -> float: return NativeLand.green(w.feature("land").nat.at(b.center()))
func blossoms(b: Factory.B) -> int:
	if not _near.has(b.id): _near[b.id] = Farm.blossoms(b.center(), Farm.flowers(w.fac))
	return _near[b.id]
static func item(b: Factory.B) -> String: return Data.recipes_for(b.type)[0]
func _says(b: Factory.B) -> String:
	if alive(b) <= 0.01: return "nothing grows on withered land"
	if w.feature("seasons").fallow(b): return "rests in winter"
	if b.type == "seine": return w.feature("fish").says(b)
	if b.type == "hive": var n := blossoms(b); return "" if n >= F.full else "%d of %d blossoms" % [n, F.full] if n else "no blossoms within %d m" % F.bees
	return "no bees within %d m" % F.bees if b.type != "fold" and not Farm.bees(b.center(), w.fac) else ""
func word(b: Factory.B) -> String:
	if b.kind != "grower": return ""
	var l := ["%d ripe" % b.data.ripe] if b.data.get("ripe", 0) > 0 else []; var s := _says(b); if s: l.append(s)
	return "   ".join(l)
## What it waits for. The host says so only after a while, but one that rests and holds nothing can lack only this.
func _lacks(b: Factory.B) -> String:
	if w.feature("seasons").fallow(b): return ""
	var why: int = w.stuck.get(b.id, 0); if why > 0: return Data.KEYS[why]
	var need: Dictionary = Data.RECIPES[item(b)].input; return need.keys()[0] if need and why == 0 and b.data.get("ripe", 0) == 0 and not w.builds.active.has(b.id) and not w.resting() and alive(b) > 0.01 else ""

# ---------------------------------------------------------------- what a hand can do
## The use key on this building: {use, text, ...}, or {} for nothing but its name.
func offer(b: Factory.B) -> Dictionary:
	if b.id >= Guess.TEMP or Factory.gap(b, w.player.p2()) > (w.gift("tend") if b.kind == "grower" else F.reach): return {}
	if b.kind == "table": return _seat(b)
	if _done.has(b.id): return {}
	var ripe: int = b.data.get("ripe", 0); var n := mini(ripe, w.pack_max() - w.pack_load()); var s := _says(b); if s: s = "   " + s
	if n > 0: return {use = "tend", by = id, text = "%s %d %s%s" % [TAKE[b.type], n + Farm.more(n, w.pack_max() - w.pack_load() - n, w.gift("glean")), Data.ITEMS[item(b)].name.to_lower(), s]}
	var k := _lacks(b); if k == "water" and not w.feature("plagues").here("blood"): return {use = "tend", by = id, text = "Water" + s}
	if k == "wheat" and (w.st.storage.get(k, 0) > 0 or w.my_stat()[Rows.Crew.PACK].get(k, 0) > 0): return {use = "tend", by = id, text = "Feed" + s}
	return {text = "%s   %d ripe, your pack is full" % [b.def.name, ripe]} if ripe else {}
func _seat(b: Factory.B) -> Dictionary:
	if _ate.has(b.id): return {text = "You have already eaten here"}
	var no: String = w.cant_afford(T.cost); if no: return {text = "%s   %s" % [b.def.name, no.to_lower()]}
	return {use = "feast", by = id, text = "Join the feast" if b.id in tables else "Eat", cost = Farm.meal(w.st.storage)}
func use(t: Dictionary) -> bool:
	if not t.get("use", "") in ["tend", "feast"] or w.player.idle(): return false
	var b: Factory.B = t.b; w.player.tools.gesture(Figures.USE); if t.use == "feast": _ate[b.id] = _t; Sfx.play("feast", _top(b, 1.0)); w.guess.act("feast", [b.id]); return true
	var n := mini(b.data.get("ripe", 0), w.pack_max() - w.pack_load()); var at := _hand(b); var leaf: bool = n > 0 and b.type in ["field", "vineyard"]
	if leaf: Sfx.play("reap", at); w.fx.burst("nibble", at)
	elif _lacks(b) == "wheat": Sfx.play("cloth", at)
	else: Sfx.play("splash", at, 0.6)
	if not leaf and n == 0: w.fx.burst("splash" if _lacks(b) != "wheat" else "nibble", at)
	w.guess.act("tend", [b.id]); _done[b.id] = WAIT; b.data.ripe = b.data.get("ripe", 0) - n; if b.data.ripe == 0 and n > 0: _to(b, SOWN)
	return true
func _top(b: Factory.B, up: float) -> Vector3: var c := b.center(); return Vector3(c.x, w.builds.base_y(b.type, b.pos) + up, c.y)
## Where your hand is in it.
func _hand(b: Factory.B) -> Vector3: var p := w.player; var q := p.pos + p.fwd() * 1.2; var r := b.size - 0.4; var c := b.center(); var at := _top(b, 0.7); at.x = clampf(q.x, c.x - r, c.x + r); at.z = clampf(q.z, c.y - r, c.y + r); return at

func pace() -> float: return T.pace if fed > 0.0 else 1.0
func might() -> float: return T.might if fed > 0.0 else 1.0
## The nearest hive with bees about it: [metres, where], or [].
func hum(c: Vector3) -> Array:
	var best := HUM; var r := []; for b: Factory.B in w.fac.of("hive"): if b.data.get("full", 0.0) > 0.5: var d := Vector2(c.x, c.z).distance_to(b.center()); if d < best: best = d; r = [d, _top(b, 1.5), null]
	return r

func step(dt: float) -> void:
	_t += dt; for i in _done.keys(): _done[i] -= dt; if _done[i] <= 0.0: _done.erase(i)
	for i in _moves.keys():
		var b: Factory.B = w.fac.all.get(i); if b == null: _moves.erase(i); continue
		var to: float = _moves[i]; var now: float = b.data.get("full", 0.0); now = move_toward(now, to, dt * (RISE if to > now else CUT)); w.builds.fill(b, now); if now == to: _moves.erase(i)
	if fed > 0.0 and not w.resting(): fed = maxf(0.0, fed - dt)
	_draw()
func _draw() -> void:
	var seen := fed > 0.0 or _behind; if seen: w.hud.keep_vitals = true
	if seen != _gauge.visible: _gauge.visible = seen; if not seen: w.hud.keep_vitals = not w.feature("fruit").curses.is_empty()
	if not seen: return
	_ring.value = fed / _all; var s := UI.clock(fed); if _left.text != s: _left.text = s
func warm(_stand_: Node3D) -> void:
	_behind = true; _draw(); for i in 4: await get_tree().process_frame
	_behind = false; _draw()
