extends "res://staging/scene.gd"
## What `ui` asks of each window besides its picture: whether a controller gets everywhere, and whether all fits.

## With --reach: walks the highlight of a controller from where a window begins, every way from everything it gets to, and says what it never got to.
func _dpad(q: String) -> void:
	Pad.on = true; for i in 4: await get_tree().process_frame
	var root := Pad.root(); if root == null or Pad.targets(root).is_empty(): return   # nothing there to get to
	for i in 10:   # a window that is made anew in this very frame has its highlight back in the next
		if not is_instance_valid(Pad.at): await get_tree().process_frame
	if not is_instance_valid(Pad.at): print("UI %s: reach: no highlight" % q); return
	var got := {Pad._way(root, Pad.at): true}; var todo: Array = got.keys()   # by place in the tree: a window may be made anew meanwhile
	var fast := q in ["market", "marks", "set_pad", "set_asks", "set6"]   # long ones: no frame passes where nothing rolled
	while not todo.is_empty():
		var way: Array = todo.pop_back()
		for s: String in Pad.SIDES:
			var c: Node = Pad.root(); for i: int in way: c = c.get_child(i) if c and i < c.get_child_count() else null
			if not c is Control or (c is Slider or c is OptionButton) and Pad.SIDES[s].x != 0.0: continue
			var box := Pad.scroll_of(c); var was := box.scroll_vertical if box else 0; Pad.focus(c); if not fast or box and box.scroll_vertical != was: await get_tree().process_frame
			for i in 40:   # where there is nothing further the list rolls, and then there may be
				var sc := Pad._list(); var y := sc.scroll_vertical if sc else 0; Pad._go(s); if not fast or sc and sc.scroll_vertical != y: await get_tree().process_frame
				if Pad.at != c or sc == null or sc.scroll_vertical == y: break
			if not is_instance_valid(Pad.at): continue
			var to := Pad._way(Pad.root(), Pad.at); if not got.has(to): got[to] = true; todo.append(to)
	root = Pad.root(); var tabs := Pad.tabs()
	for c: Control in Pad.targets(root):
		if not got.has(Pad._way(root, c)) and c.is_visible_in_tree() and not (tabs and tabs.is_ancestor_of(c)) and not (c is BaseButton and c.disabled): print("UI %s: not reached: %s" % [q, _called(c)])
## A control by what it says, or by what stands beside it.
func _called(c: Control) -> String:
	var says: String = c.text if c is Button or c is LineEdit else ""; if c is LineEdit and says == "": says = c.placeholder_text
	var n: Node = c
	while says == "" and n.get_parent() is Control:
		n = n.get_parent(); for l: Label in n.find_children("*", "Label", true, false): if says == "": says = l.text
	return "%s '%s'" % ["Switch" if c is UI.Switch else c.get_class(), says.left(40)]
## What does not fit: plates over each other or off the picture, letters outside their plate, letters over letters. Works without a screen, see tests/ui.sh.
func _misfits(h, at: Control = h.root) -> Array:
	var out := []; var all := Rect2(Vector2.ZERO, h.root.size).grow(13.0); var plates: Array = at.find_children("*", "PanelContainer", true, false).filter(func(c): return c is UI.Plate and c.is_visible_in_tree() and _clearly(c) and not c.is_queued_for_deletion())
	for c: UI.Plate in plates:
		var r := c.get_global_rect(); if not all.encloses(r): out.append("plate off the picture %s in %s" % [r, h.root.size])
		for o: UI.Plate in plates: if o.get_instance_id() > c.get_instance_id() and (at == h.root or not Con.view.list in [c, o]) and r.grow(-2.0).intersects(o.get_global_rect()) and ((not c in [h.banner, h.dead_box] and not o in [h.banner, h.dead_box]) or h.silent in [c, o] and h.dead_box in [c, o]) and not c.is_ancestor_of(o) and not o.is_ancestor_of(c): out.append("plates meet: %s and %s" % [_says(c), _says(o)])
		for q: Control in c.find_children("*", "HBoxContainer", true, false):
			if q.is_in_group("bands") and q.is_visible_in_tree() and (q.size.y > UI.HEAD - 2.0 * UI.AIR + 0.5 or absf((c.get_global_transform().affine_inverse() * q.get_global_transform() * q.size).x - c.size.x + UI.AIR) > 0.5): out.append("not in the middle of its band: %s" % _says(c))
		var mid: Vector2 = h.radar.global_position + h.RC; if at == h.root and h.radar.is_visible_in_tree() and not c.is_ancestor_of(h.radar) and mid.distance_to(mid.clamp(r.position, r.end)) < h.RR: out.append("over the compass: %s" % _says(c))
	var gone := at.get_children().filter(func(g): return g.is_queued_for_deletion())   # a window that was made anew: the old one is away before the next picture, as with the plates above
	var seen := []
	for l: Control in at.find_children("*", "Label", true, false) + at.find_children("*", "Button", true, false) + at.find_children("*", "Control", true, false).filter(func(c): return c is UI.Keys):
		if not l.is_visible_in_tree() or not _clearly(l) or gone.any(func(g): return g.is_ancestor_of(l)) or l.get("text") == "" and l.get_child_count() == 0: continue
		var r := l.get_global_rect(); var sc := l.get_parent(); var holder: Control = null
		while sc and sc != at:
			if sc is UI.Plate and holder == null: holder = sc
			if sc is ScrollContainer: break
			sc = sc.get_parent()
		if sc is ScrollContainer: var b: Rect2 = sc.get_global_rect(); if r.position.x < b.position.x - 1.0 or (sc as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and r.end.x > b.end.x + 1.0: out.append("cut off at the side: %s" % _says(l))
		if sc is ScrollContainer and not (sc.get_global_rect() as Rect2).encloses(r): continue
		if holder and not holder.get_global_rect().grow(1.0).encloses(r): out.append("outside its plate: %s" % _says(l))
		if l is Label and (l as Label).get_line_count() > 1 and (l as Label).get_line_height() + l.get_theme_constant("line_spacing") < l.get_theme_font_size("font_size"): out.append("lines run into each other: %s" % _says(l))
		if l is Label and (l as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not (l as Label).clip_text: var z := (l as Label).get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, (l as Label).get_theme_font_size("font_size")) * l.get_global_transform().get_scale(); r = Rect2(r.position + Vector2(((r.size.x - z.x) * 0.5) if (l as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else ((r.size.x - z.x) if (l as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0), 0.0), Vector2(z.x, r.size.y))
		for o in seen:
			if h.banner.is_ancestor_of(l) != h.banner.is_ancestor_of(o[0]) and (h.top.is_ancestor_of(l) or h.top.is_ancestor_of(o[0])): continue   # news slides out from behind the lintel
			elif (o[1] as Rect2).grow(-1.5).intersects(r.grow(-1.5)) and not (o[0] as Node).is_ancestor_of(l) and not l.is_ancestor_of(o[0]): out.append("over each other: %s and %s" % [_says(o[0]), _says(l)])
		seen.append([l, r])
	return out
## Nothing to read below its band: a page that failed to fill, or an empty list without a word.
func _blank(win: Control) -> bool:
	return not (win.find_children("*", "Label", true, false) + win.find_children("*", "Button", true, false)).any(func(c): return c.text != "" and c.is_visible_in_tree() and not _banded(c, win))
static func _banded(c: Node, win: Node) -> bool:
	while c != win and not c.is_in_group("bands"): c = c.get_parent()
	return c != win
func _says(c: Node) -> String:
	if c.get("text"): return "\"%s\"" % String(c.text).left(40)
	for l in c.find_children("*", "Label", true, false): if l.text != "" and l.visible: return "\"%s\"" % String(l.text).left(40)
	return str(c)
func _clearly(c: Node) -> bool:
	var k := 1.0
	while c is CanvasItem: k *= (c as CanvasItem).modulate.a; c = c.get_parent()
	return k > 0.5
