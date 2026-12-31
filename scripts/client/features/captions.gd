class_name Captions extends Feature
## Sounds that warn you, in words above the sill, each with an arrow to where it came from. For whoever does not hear them. See `Sfx.CAPTIONS`.

const MOST := 3; const STAYS := 3.5; const FAR := 260.0; const HERE := 3.0   ## lines, seconds, metres from which nothing is heard, and at which there is no direction
var said: Array[Dictionary] = []   ## {text, at, t}, newest first. at: where, or null for everywhere
var rows: Array[Control] = []; var _box := UI.v(4)

func _ready() -> void:
	if w.title: return
	_box.alignment = BoxContainer.ALIGNMENT_END; _box.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud._pin(_box, 0.5, 1, Vector2(0, -150), Vector2.ZERO); _box.grow_horizontal = Control.GROW_DIRECTION_BOTH; _box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for i in MOST:
		var r := UI.tag(Vector4(14, 5, 16, 6)); r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; r.visible = false; var h := UI.h(8); r.add_child(h); var a := Control.new(); a.custom_minimum_size = Vector2(18, 18); a.size_flags_vertical = Control.SIZE_SHRINK_CENTER; a.draw.connect(_arrow.bind(a, i)); h.add_child(a)
		h.add_child(UI.label("", 16, UI.BONE, "body", 600)); r.set_meta("say", ""); _box.add_child(r); rows.append(r)
	Sfx.heard.connect(_heard)
func _heard(text: String, at: Variant) -> void:
	if at is Vector3 and at.distance_to(w.player.pos) > FAR: return
	said = said.filter(func(q): return q.text != text); said.push_front({text = text, at = at, t = STAYS}); if said.size() > MOST: said.resize(MOST)
## Where it is from where you look, 0 ahead, a quarter turn to the right. NAN: everywhere, or right here.
func way(q: Dictionary) -> float:
	if not q.at is Vector3: return NAN
	var d := Vector2(q.at.x - w.player.pos.x, q.at.z - w.player.pos.z); return NAN if d.length() < HERE else wrapf(d.angle() + PI * 0.5 + w.player.yaw, -PI, PI)
func _arrow(c: Control, i: int) -> void:
	if i >= said.size() or is_nan(way(said[i])): c.draw_arc(Vector2(9, 9), 5.0, 0, TAU, 24, UI.AMBER, 2.0, true); return
	var p := PackedVector2Array(); for q in [Vector2(0, -8), Vector2(6, 7), Vector2(0, 3.5), Vector2(-6, 7)]: p.append(Vector2(9, 9) + q.rotated(way(said[i])))
	c.draw_colored_polygon(p, UI.AMBER)
func step(dt: float) -> void:
	for q in said: q.t -= dt
	said = said.filter(func(q): return q.t > 0.0)
	for i in rows.size():
		var r := rows[i]; r.visible = i < said.size(); if not r.visible: continue
		if r.get_meta("say") != said[i].text: r.set_meta("say", said[i].text); r.get_child(0).get_child(1).text = said[i].text
		r.modulate.a = minf(1.0, said[i].t * 3.0); r.get_child(0).get_child(0).queue_redraw()
