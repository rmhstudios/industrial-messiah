extends CrewScene
## Two at the tables of stone. The host carves a rule from the menus while the guest writes one of their own, whose words stay. The guest reads it, sees the smelter
## that keeps it, gives it other words, and the smelter goes on for both.

func _f(b) -> Feature: return b.w.feature("law")
func _menu(b, what: String) -> Control:
	for c in Pad._targets(b.w.hud.win): if c.get_meta("what", "") == what: return c
	return null
func _pick(b, what: String, says: String) -> void:
	var o: OptionButton = _menu(b, what); for i in o.item_count: if o.get_item_text(i) == says: o.select(i); o.item_selected.emit(i); return
	b.fail("%s is not in the menu" % says)
func _reads(b, t: String) -> bool: return b.w.hud.win != null and b.w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
func _smelter(b) -> Factory.B:
	for m: Factory.B in b.w.fac.machines: if m.type == "smelter" and m.recipe == "plate": return m
	return null
func _go(b) -> void: await b.until(func(): return b.w.fac.station("law", Vector2.ZERO) != null, 5, "the tables"); var t: Factory.B = b.w.fac.station("law", Vector2.ZERO); b.w.player.pos = b.w.terrain.at(t.center() + Vector2(1.2 if b.part == "host" else -1.2, -3.2)); await b.wait(0.5)
func _open(b) -> void: var t: Factory.B = b.w.fac.station("law", Vector2.ZERO); await b.look_at(b.w.terrain.at(t.center()) + Vector3.UP * 1.0); await b.press(KEY_E); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "law", 2, "the window")
## On the nearest free ground.
func _put(s: Sim, type: String, near: Vector2i, recipe := "") -> void:
	for i in 900:
		var at: Vector2i = near + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.8); if s.fac.can_place(type, at) != "": continue
		var m := s.fac.add(type, at, 0); if recipe: s.fac.set_recipe(m, recipe)
		s.emit.call("badd", [m.id, type, at, 0, m.hp, recipe, ""], 0); return

func host(b) -> void:
	var s: Sim = b.sim; s.techs.law = true; for k in ["plate", "ore_fe"]: s.storage[k] = 600
	_put(s, "law", Vector2i(-12, 8)); _put(s, "smelter", Vector2i(-6, 8), "plate")
	await _go(b); await _open(b); await b.wait_mark("writing", 15)
	_pick(b, "law_what", "iron plates"); var n: LineEdit = _menu(b, "law_n"); n.text = "500"; n.text_changed.emit("500"); _menu(b, "law_carve").pressed.emit(); await b.until(func(): return s.parts.law.laws.size() == 1, 1, "it to be carved"); b.mark("carved")
	await b.until(func(): return b.w.trouble(_smelter(b)) == "rests by commandment I", 4, "the smelter to rest"); b.ok(s.fac.pace(_smelter(b).id) == 0.0, "it stands"); b.mark("rests")
	await b.wait_mark("changed", 20); await b.until(func(): return _reads(b, "When iron plates are over 900, thou shalt not make iron plates") and _reads(b, "Guest"), 2, "to read the other words"); b.ok(s.parts.law.laws.size() == 1, "still one")
	await b.until(func(): return s.fac.pace(_smelter(b).id) == 1.0 and b.w.trouble(_smelter(b)) != "rests by commandment I", 15, "the smelter to go on")
func guest(b) -> void:
	var f := _f(b); await _go(b); await _open(b); _pick(b, "law_what", "iron plates"); var n: LineEdit = _menu(b, "law_n"); n.text = "77"; n.text_changed.emit("77"); b.mark("writing"); await b.wait_mark("carved", 15)
	await b.until(func(): return _reads(b, "When iron plates are over 500, thou shalt not make iron plates") and _reads(b, "Host"), 3, "to read it"); b.ok(_menu(b, "law_n").text == "77", "and your own words are still there")
	await b.until(func(): return f._txt[0].text == "When iron plates are over 500, thou shalt not make iron plates" and f.stone.visible, 2, "it on the stone"); await b.wait_mark("rests", 10); await b.until(func(): return b.w.trouble(_smelter(b)) == "rests by commandment I", 2, "the smelter to say so"); await b.until(func(): return _reads(b, "In force"), 1, "a mark in the window")
	var id: int = f.laws[0][0]; _menu(b, "change%d" % id).pressed.emit(); await b.wait(0.2); n = _menu(b, "law_n"); n.text = "900"; n.text_changed.emit("900"); _menu(b, "law_carve").pressed.emit(); b.ok(f.shown()[0][1][2] == 900, "at once"); await b.until(func(): return f.laws[0][1][2] == 900, 2, "the host to agree"); b.mark("changed")
	await b.until(func(): return b.w.trouble(_smelter(b)) != "rests by commandment I", 15, "the smelter to go on")
