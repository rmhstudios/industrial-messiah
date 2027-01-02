extends Feature
## The line at the watchmen's tower: {use} takes its three along, and sends them home. The rules are in scripts/sim/parts/watchmen.gd.

var with := {}   ## what the part tells: name -> tower id

func state(d: Dictionary) -> void: with = d.get("with", {})
## Who goes with a tower wears one of twelve raiments, see `EntView._brother`, and they are read behind the loading cover: whoever is read only
## when they come into view stands there as loose limbs.
func warm(_stand: Node3D) -> void:
	var figs: Figures = w.figs
	for i in 12: figs.parts_of(Look.any(100 + i), PackedInt32Array(), true)
	for k: String in figs.coming.keys(): if figs.made.has(k): figs.coming.erase(k); for f: int in figs.worn_by: figs.redo(f)
func _name() -> String: var p: Array = w.stat(w.my_id); return p[Rows.Crew.NAME] if p.size() > Rows.Crew.NAME else ""
## The tower one looks at from close by.
func _tower(dir: Vector3) -> Factory.B:
	var p := w.player
	for i in 14:
		var q := p.pos + Vector3.UP * 1.2 + dir * i * 0.6; var b: Factory.B = w.fac.at(Vector2i(floori(q.x * 0.5), floori(q.z * 0.5)))
		if b: return b if b.kind == "barracks" and Factory.gap(b, p.p2()) <= Data.WATCH.reach else null
	return null
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	var b := _tower(dir); if b == null: return {}
	var bad: String = w.trouble(b); if bad: return {}
	var head: String = b.def.name + w.feature("trowel").numeral(b) + "   "
	var other: Variant = with.find_key(b.id); if other != null and other != _name() and w.st.get("players", []).any(func(q): return q[Rows.Crew.NAME] == other): return {text = head + "With " + String(other).replace("{", "").replace("}", "")}
	return {use = "watch", id = b.id, text = head + ("Send them home" if with.get(_name(), 0) == b.id else "Take them along")}
## The word stands here at once, the host confirms.
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "watch": return false
	if with.get(_name(), 0) == t.id: with.erase(_name())
	else: with[_name()] = t.id
	Net.send("watch", [t.id]); Sfx.play("cloth", w.player.pos); w.player.tools.gesture(Figures.USE)
	return true
