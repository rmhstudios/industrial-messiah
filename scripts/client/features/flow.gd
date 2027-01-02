extends Feature
## Streams and power at a glance: what flows in a stream you look at, a sign where one side of a parting or a meeting of streams comes first, and
## what one chooses in the window of an eye, a parting, a stream and of everything that needs power. The rules are in Factory and in the core.

const ASK := 0.7                      ## seconds between two looks of the host at the stream you look at
const KEEP := 3.0                     ## seconds one of its goods stays named after it was last seen, or a thin stream would flicker
const NAMES := 2                      ## goods named at most, the rest is counted
const OUT := 0.72; const HIGH := 0.8 ## metres from the middle of the tile and above it, where the sign lies
const ARROWS := ["↑", "→", "↓", "←"]
var _id := 0; var _asked := 0.0; var _now := 0.0; var _read := PackedFloat32Array(); var _goods := {}   ## item -> when it was last seen
var _mm: MultiMeshInstance3D; var _first := {}; var _due := false   ## id -> building with a side that comes first

func _ready() -> void:
	var p: Dictionary = Mats.model("arrow")[0]; _mm = Mats.multi(p.mesh, 16); _mm.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 600, 2400)); _mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _mm.multimesh.visible_instance_count = 0; add_child(_mm)
	w.builds.changed.connect(_built); for b: Factory.B in w.fac.all.values(): _built(b, true)
func warm(stand: Node3D) -> void:
	var m := Mats.multi(_mm.multimesh.mesh, 1); stand.add_child(m); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.05), Vector3.ZERO))

# ---------------------------------------------------------------- the sign
func _built(b: Factory.B, there: bool) -> void:
	if not b.kind in ["belt", "splitter"]: return
	if there and Factory.first(b.filter) >= 0: _first[b.id] = b; _due = true
	elif _first.erase(b.id): _due = true
func step(dt: float) -> void:
	_now += dt; if not _due: return
	_due = false; var m := _mm.multimesh; if m.instance_count < _first.size(): m.instance_count = _first.size() + 16
	m.visible_instance_count = _first.size(); var i := 0; for b: Factory.B in _first.values(): m.set_instance_transform(i, _sign(b)); m.set_instance_custom_data(i, Color(0, 0, 0, 0)); i += 1
## Out of a parting it points outwards, onto a stream inwards.
func _sign(b: Factory.B) -> Transform3D:
	var side := (b.rot + Factory.first(b.filter)) % 4; var d := BuildView.dirv(side); var x: Transform3D = b.data.get("xf", w.builds.transform_of(b)); var way := side if b.kind == "splitter" else (side + 2) % 4
	return Transform3D(Basis(Vector3.UP, BuildView.yaw(way)).scaled(Vector3.ONE * 0.7), x * (x.basis.inverse() * d * OUT) + Vector3.UP * HIGH)

# ---------------------------------------------------------------- what flows
func on(m: String, d: Variant) -> bool:
	if m != "flow": return false
	if d.size() > 2: w.hud.readout.take(d); return true   # of a machine, see Readout
	if d[0] == _id: _read = d[1]; for i in range(2, _read.size()): _goods[int(_read[i])] = _now
	return true
func word(b: Factory.B) -> String:
	if not Factory.beltlike(b) or b.id >= Guess.TEMP: return ""
	if b.id != _id: _id = b.id; _asked = -INF; _read = PackedFloat32Array(); _goods = {}
	if _now - _asked > ASK: _asked = _now; Net.send("flow", [b.id])
	return "" if _read.is_empty() else _say(b)
func _say(b: Factory.B) -> String:
	for i in _goods.keys(): if _now - _goods[i] > KEEP: _goods.erase(i)
	var l := _goods.keys().map(func(i): return Data.ITEMS[Data.KEYS[i]].name); if l.is_empty(): return "empty"
	var t := ", ".join(l.slice(0, NAMES)) + (" and %d more" % (l.size() - NAMES) if l.size() > NAMES else ""); var n := roundi(_read[0])
	return t + ("   %d of %d a minute   %d%% full" % [n, roundi(b.def.speed * 600.0), roundi(_read[1] * 100.0)] if b.kind in ["belt", "tunnel", "hoist"] else "   %d a minute" % n)

# ---------------------------------------------------------------- what one chooses
## Two streams meet on it, or it parts them: one side can come first.
func forks(b: Factory.B) -> bool: return b.kind == "splitter" or b.kind == "belt" and b.id < Guess.TEMP and (b.filter != "" or _count(w.fac.nat.sides_of(b.id)) > 1)
static func _count(bits: int) -> int: return range(4).reduce(func(n, k): return n + (bits >> k & 1), 0)
func _choose(b: Factory.B, to: String) -> void: w.guess.act("filter", [b.id, to]); w.fac.set_filter(b, to); w.builds.touch(b); w.hud._rebuild()
## The middle of the window.
func fill(v: Control, b: Factory.B) -> void:
	match b.kind:
		"sorter": _eye(v, b)
		"splitter", "belt": _sides(v, b)
## How high that is.
static func high(b: Factory.B) -> float: return 504.0 if b.kind in ["crafter", "sorter", "port"] else 418.0 if b.kind in ["splitter", "belt"] else 244.0
func _eye(v: Control, b: Factory.B) -> void:
	var but := b.filter.begins_with(Factory.BUT); var l := Factory.picks(b.filter); var put := func(yes: bool, items: Array) -> void: _choose(b, (Factory.BUT if yes else "") + ",".join(items))
	var r := UI.h(12); r.add_child(UI.label("Straight on", UI.NOTE)); r.add_child(UI.tabs(["Only these", "All but these"], int(but), func(i: int): put.call(i == 1, l))); r.add_child(UI.gap()); r.add_child(UI.label("%d / %d" % [l.size(), Data.EYE_MOST], UI.NOTE, UI.DIM)); v.add_child(r)
	var g := UI.grid(9, 8); v.add_child(g)
	for k: String in Data.ITEMS:
		var picked := k in l; var bt := UI.button("", func(): put.call(but, l.filter(func(q): return q != k) if picked else l + [k]), picked); bt.custom_minimum_size = Vector2(52, 52); bt.tooltip_text = Data.ITEMS[k].name; bt.disabled = not picked and l.size() >= Data.EYE_MOST; g.add_child(bt)
		var ch := UI.Chip.make(k, 30); ch.position = Vector2(11, 11); ch.size = Vector2(30, 30); ch.modulate.a = 0.4 if bt.disabled else 1.0; bt.add_child(ch)
	if l: v.add_child(UI.wrap(UI.label(", ".join(l.map(func(k): return Data.ITEMS[k].name)), UI.NOTE), 546))
## The tile from above, up is where you look. A press on the side that is first already makes them equal again.
func _sides(v: Control, b: Factory.B) -> void:
	var bits: int = w.fac.nat.sides_of(b.id); var first := Factory.first(b.filter); var f := w.player.fwd(); var ahead: int = range(4).reduce(func(x, y): return y if BuildView.dirv(y).dot(f) > BuildView.dirv(x).dot(f) else x)
	var g := UI.grid(3, 8); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(g)
	for i in 9:
		var at: int = [-1, 0, -1, 3, -1, 1, -1, 2, -1][i]; var side := posmod(ahead + at - b.rot, 4); if at < 0 or not (bits >> side & 1) and side != first: var c := UI.label(b.def.name if i == 4 else "", UI.NOTE, UI.DIM); c.custom_minimum_size = Vector2(172, 54); c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; g.add_child(c); continue
		var o: Factory.B = w.fac.at(b.pos + Factory.DIRS[(ahead + at) % 4]); var arrow: String = ARROWS[at if b.kind == "splitter" else (at + 2) % 4]
		var bt := UI.button("%s  %s" % [arrow, o.def.name if o else "Nothing"], func(): _choose(b, "" if side == first else str(side)), side == first); bt.clip_text = true; bt.custom_minimum_size = Vector2(172, 54); g.add_child(bt)
## Who gets power before whom, for the foot of the window.
func power(b: Factory.B) -> Control:
	var r := UI.h(10); r.add_child(UI.label("Power", UI.NOTE)); r.add_child(UI.tabs(["First", "Normal", "Last"], Factory.group(b), func(i: int): _choose(b, Data.POWER.groups[i]))); r.tooltip_text = "When power is short, the last slow down first."; return r
