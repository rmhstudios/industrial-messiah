extends "res://tests/crew/naming.gd"
## The end of a garden, played by two. The host asks for the rain at the table and both agree. The guest hands over a storey of the ark in its window and puts
## a crook aboard, the host takes it out again and loads a granary, plates and a beast. The water rises, both swim, and only the host goes aboard: the
## other one is fetched in at the last. In the hold both see the same three stalls and choose the covenant. Then they stand in the next garden, each
## in their own clothes, where the guest, who brought nothing along, puts up the granary and kneels beside the beast.

const NAME := "Mehetabel"; const HEAD := 2; const SLOW := 0.02   ## SLOW: how fast the flood's clock runs while somebody has something to do. A slow machine is not late for it
const LOAD := [["building", "Granary", "Host"], ["item", "Iron plate", "Host"], ["beast", NAME, "Host"]]; const CROOK := [["gear", "Shepherd's crook", "Guest"]]   ## what, its name, and who put it in
func _ark(b) -> Feature: return b.w.feature("flood")
func _told(b) -> Dictionary: return b.w.st.get("parts", {}).get("flood", {})
func _kinds(b) -> Array: return _ark(b).rows.map(func(r): return [r[0], r[1], r[3]])
## Metres from the water up to the mouth of somebody, as they are drawn here. The joint is their neck.
func _above(b, id: int) -> float: return (b.w.figs.nat.joint(b.w.me().fig if id == b.w.my_id else b.w.ents.people[id].fig, HEAD) * Vector3(0, 0.1, 0)).y - b.w.fac.water
func _look_of(b, id: int) -> PackedByteArray: return World.mine() if id == b.w.my_id else b.w.looks.get(id, PackedByteArray())
## A digit, once it is counted as an answer.
func _say(b, key: String, digit: Key) -> void: var v: Feature = b.w.feature("votes"); await b.until(func(): return v.key == key and v.hears(), 20, "the question of the %s" % key); await b.press(digit); b.ok(v.picked == digit - KEY_1, "answered")
## To the foot of the ramp and into the window of the ark.
func _hold(b) -> void:
	var ship: Ark = _ark(b).ship; var p: Player = b.w.player; var foot := ship.transform * (Data.ARK.ramp + Vector3(-0.8, 0, 1.4 if b.sim else -1.4)); _put(b, Vector2(foot.x, foot.z)); await b.until(func(): return p.grounded, 3, "ground under your feet"); await _open_hold(b, ship.door())
func _open_hold(b, at: Vector3) -> void:
	await b.look_at(at); await b.until(func(): return b.w.player.target.get("use", "") == "ark_hold", 3, "the words \"Open the hold\""); await b.press(KEY_E); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "flood", 1, "its window")
func _open_window(b) -> bool: return b.w.hud.win != null
## A click in that window, and what it does is there at once.
func _click(b, says: String, beside: String, done: Callable) -> void:
	await b.click_on(says, beside); b.ok(done.call(), "%s: at once" % says)
func _tab(b, name: String) -> void: var page: ArkPage = _ark(b).page_; await _click(b, name, "", func(): return ArkPage.GROUPS.any(func(g): return g[0] == page.group and g[1] == name))
func _shut_window(b) -> void: await b.press(KEY_ESCAPE); b.ok(not _open_window(b), "the window is shut")

# ---------------------------------------------------------------- both
## Beside the hull, until the water carries them, and 10 m through it. Each looks at the other meanwhile.
func _swim(b) -> void:
	var F := Data.FLOOD; var ship: Ark = _ark(b).ship; var p: Player = b.w.player; var g: int = b.friend(); var side := ship.basis.x * (1.0 if b.sim else -1.0); var way := -ship.basis.z; var from := Vector2(ship.at.x + side.x * 17.0 + way.x * -5.0, ship.at.y + side.z * 17.0 + way.z * -5.0)
	_put(b, from); b.mark("beside"); await b.wait_mark("beside"); if b.sim: b.sim.parts.flood.pace = 250.0; await b.until(func(): return b.sim.parts.flood.t >= 1000.0, 20, "the water to rise"); b.sim.parts.flood.pace = 1.0   # not SLOW yet: the water you see catches up with the host's by the same clock
	await b.until(func(): return p.swims and _ark(b).now == Flood.RAIN and _ark(b).t >= 1000.0 and _ark(b).hurry == 1.0 and absf(_ark(b)._shown - _ark(b).level()) < 0.02, 25, "the water to carry you"); var q: Dictionary = b.w.ents.people[g]; await b.until(func(): return q.anim & 31 == Figures.SWIM and absf(q.at.y + F.eyes - b.w.fac.water) < 0.3, 8, "to see the other one swim"); b.mark("swims"); await b.wait_mark("swims"); if b.sim: b.sim.parts.flood.pace = SLOW
	var ramp: Node3D = ship._stages[ship.stage].get_node("ramp"); b.ok(ramp.is_visible_in_tree() and ramp.rotation.z > 0.25, "the ramp is on its way up, she floats 40 cm over the ground: %.2f" % ramp.rotation.z)
	var me := [9.0]; var them := [9.0]; var there: Vector3 = q.at; from = p.p2(); p.yaw = atan2(-way.x, -way.z); b.key(KEY_W, true)
	await b.until(func(): me[0] = minf(me[0], _above(b, b.w.my_id)); them[0] = minf(them[0], _above(b, g)); return p.p2().distance_to(from) > 10.0, 12, "10 m of swimming"); b.key(KEY_W, false); b.mark("swam")
	await b.until(func(): them[0] = minf(them[0], _above(b, g)); return flat(q.at, there) > 9.0, 15, "the other one to have swum as far"); await b.wait_mark("swam"); b.ok(p.swims and me[0] > 0.0 and them[0] > 0.0, "no head was under water: %.2f m over it, theirs %.2f" % [me[0], them[0]])
## Behind the shut door, until the land.
func _below(b) -> Array:
	var f := _ark(b); var p: Player = b.w.player; var id: int = f._id; await b.until(func(): return f.now == Flood.DARK and f.hold.in_, 15, "the hold"); b.ok(p.on == id and p.seat == (0 if b.sim else 1) and b.w.ents.people[b.friend()].on == id and b.w.ents.people[b.friend()].seat == (1 if b.sim else 0), "side by side: %d, %d" % [p.seat, b.w.ents.people[b.friend()].seat])
	await b.until(func(): return said.has("Guest was drawn out of the water"), 2, "to read who was fetched in"); var q: Dictionary = b.w.ents.people[b.friend()]; await b.until(func(): return q.at.distance_to(f.hold.seat(q.seat).origin) < 0.5, 2, "to see them on their bench")
	b.ok(_kinds(b) == LOAD and f.hold._load.get_child_count() == 3, "three stalls: %s" % [_kinds(b)]); await _stay(b, id); await b.until(func(): return f.now == Flood.LIGHT and f.hold._dove.visible, 20, "the dove"); b.ok(_seated(b, id), "both still sit there"); 
	# read before the answer: once everybody has said something the names of who chose it stand there
	var v: Feature = b.w.feature("votes"); await b.until(func(): return v.key == Flood.VOW and v.hears() and v._rows[1].n.text != "", 20, "to read what they mean"); var vow := [v.options[1], v._rows[1].n.text]; await _say(b, Flood.VOW, KEY_2); return vow
func _seated(b, id: int) -> bool: return b.w.player.on == id and b.w.ents.people[b.friend()].on == id and _ark(b).hold.in_ and (b.sim == null or b.sim.players.values().all(func(q): return q.on == id))
## Nobody gets up in there and no window opens, whatever they press.
func _stay(b, id: int) -> void:
	for k: Key in [KEY_E, KEY_SPACE, KEY_B, KEY_M, KEY_I]: await b.press(k); b.ok(_seated(b, id) and b.w.hud.win == null and b.w.player.builder.build == "", "%s does nothing in the hold" % OS.get_keycode_string(k))
## In the next garden, once its world stands.
func _ashore(b, vow: Array) -> void:
	await b.until(func(): return b.w != null and b.w.planet == 2 and not Crossing.lies() and b.friend() != 0 and b.w.ents.people.get(b.friend(), {}).has("at"), 60, "the next garden, and the other one in it")
	var me: String = "host" if b.sim else "guest"; var here := [b.w.terrain.seed, b.w.covenant, vow, b.w.st.gifts, b.w.st.storage.plate, _f(b).given.get("lamb", []).slice(0, 2), roundi(b.sim.spice.reserve if b.sim else b.w.spice.reserve)]; b.keep(me, here); b.mark("ashore"); await b.wait_mark("ashore", 60); b.ok(b.kept("guest" if b.sim else "host") == here, "the same land with the same covenant for both: %s" % [here])
	b.ok(b.w.covenant == Data.COVENANTS.find_key(Data.COVENANTS.values().filter(func(c): return c.name == vow[0])[0]) and Data.COVENANTS[b.w.covenant].say == vow[1], "the one they chose"); b.ok(here[3] == {silo = 2} and here[4] == 500 and here[5] == [NAME, "Guest"], "what they brought along"); b.ok(roundi(b.w.spice.reserve) == here[6], "and all the manna that is in it")
	b.ok([b.w.my_id, b.friend()].all(func(i): return _look_of(b, i) == Look.any(i)), "each in their own clothes")
	# on foot, away from each other
	var p: Player = b.w.player; var from := p.p2(); var q: Dictionary = b.w.ents.people[b.friend()]; var there: Vector3 = q.at; b.mark("stands"); await b.wait_mark("stands"); p.yaw = PI * 0.5 if b.sim else -PI * 0.5; b.key(KEY_W, true); await b.until(func(): return p.p2().distance_to(from) > 6.0, 10, "a few steps"); b.key(KEY_W, false)
	await b.until(func(): return flat(q.at, there) > 5.0, 10, "the other one to walk as well")
## From the build menu to the ground before you.
func _build(b, tab: String, what: String, type: String) -> void:
	var p: Player = b.w.player; await b.press(KEY_B); await b.click_on(tab); await b.click_on(what); b.ok(p.builder.build == type and not _open_window(b), "in hand"); var tile: Vector2i = b.nearest(type, Factory.tile(p.pos + p.fwd() * 6.0)); var n: int = Data.BUILDINGS[type].size
	await b.look_at(b.w.terrain.at((Vector2(tile) + Vector2(n, n) * 0.5) * 2.0)); await b.until(func(): return p.builder.why == "" and not p.builder.path.is_empty(), 2, "a place for it"); await b.click(); await b.until(func(): return b.w.fac.count.get(type, 0) == 1, 2, "it to stand"); await b.press(KEY_ESCAPE)
	if _open_window(b): await b.press(KEY_ESCAPE)

# ---------------------------------------------------------------- each
func _begin(b) -> void:
	_listen(b); Settings.profile.look = Look.to_text(Look.any(b.w.my_id)); Net.send("look", [World.mine()]); b.w.player.weapon = 0
	await b.until(func(): return _look_of(b, b.friend()) == Look.any(b.friend()), 5, "to see what the other one wears")

func host(b) -> void: await _finish_world(b); await _host_rain(b); await _host_hold(b); await _swim(b); await _host_board(b); var vow := await _below(b); await _ashore(b, vow); await _host_there(b)
func guest(b) -> void: await _begin(b); await b.wait_mark("finished"); await _guest_rain(b); await _guest_hold(b); await _swim(b); await _guest_wait(b); var vow := await _below(b); await _ashore(b, vow); await _guest_there(b)

func _finish_world(b) -> void:
	var s: Sim = b.sim; s.parts.flood.pace = SLOW; Stage.put(s, "shack", Vector2i(-2, -2)); var shack: Factory.B = s.fac.of("hub")[0]; s.emit.call("badd", [shack.id, shack.type, shack.pos, shack.rot, shack.hp, "", ""], 0); s.construction.recount()
	s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.rules.plagues = false; s.clock = 0.4; s.techs.merge({silos = true, hooks = true}); s.gear = {Guest = ["hooks"]}; s.parts.beasts.given = {lamb = [NAME, "Guest", 1]}; for k in Data.ARK.storeys[0]: s.storage[k] = 2500
	await _begin(b); await b.until(func(): return _told(b).get("table", Vector2.INF).is_finite(), 3, "the table"); b.mark("finished")
func _host_rain(b) -> void:
	var p: Player = b.w.player; var at: Vector2 = _told(b).table; _put(b, at + Vector2(0, 2.4)); await b.wait_mark("near"); await b.look_at(b.w.terrain.at(at) + Vector3.UP * 0.5); await b.until(func(): return p.target.get("use", "") == "rain", 3, "the words \"Call the rain\"")
	await b.press(KEY_E); await _say(b, Flood.KEY, KEY_1); await b.until(func(): return _ark(b).now == Flood.RAIN and _ark(b).ship.visible, 10, "the first drop"); b.mark("rain")
func _guest_rain(b) -> void:
	await b.until(func(): return _told(b).get("table", Vector2.INF).is_finite(), 3, "the table"); _put(b, _told(b).table + Vector2(4, 4)); b.mark("near"); await _say(b, Flood.KEY, KEY_1); await b.wait_mark("rain", 20); await b.until(func(): return _ark(b).now == Flood.RAIN and _ark(b).ship.visible, 5, "the first drop")
func _host_hold(b) -> void:
	var s: Sim = b.sim; var f := _ark(b); await b.wait_mark("plates", 25); await b.until(func(): return f.have.get("plate", 0) == 2000, 1, "to know of the plates"); await b.wait_mark("crook", 20); await b.until(func(): return _kinds(b) == CROOK, 1, "to know of the crook"); b.ok(f.storeys() == [true, false, false] and f.room() == 6 and f.ship.stage == 1, "one storey, six places, and the hull is as high: %d" % f.ship.stage)
	await _hold(b); await _click(b, "✕", "Shepherd's crook", func(): return f.rows.is_empty()); b.mark("out"); await b.wait_mark("empty", 10)
	for q in [["Buildings", "Granary"], ["Goods", "400 Iron plate"], ["Beasts", NAME]]: var n: int = f.rows.size(); await _tab(b, q[0]); await _click(b, q[1], "", func(): return f.rows.size() == n + 1)
	b.ok(_kinds(b) == LOAD, "aboard: %s" % [_kinds(b)]); await _shut_window(b); b.mark("loaded"); await b.wait_mark("sees", 10); b.ok(s.parts.flood.rows.size() == 3 and s.storage.plate == 100, "the plates were paid for: %d left" % s.storage.plate)
func _guest_hold(b) -> void:
	# what you did yourself is laid over what the host says for 2 s, so it takes that long at most until you see that the other one undid it
	var f := _ark(b); await _hold(b); await _click(b, "Hand over", "0 of 2000", func(): return f.have.get("plate", 0) == 2000); b.mark("plates"); await _click(b, "Hand over", "0 of 400", func(): return f.storeys()[0] and f.ship.stage == 1)
	await _tab(b, "Gear"); await _click(b, "Shepherd's crook", "", func(): return _kinds(b) == CROOK); b.mark("crook"); await b.wait_mark("out", 25)
	await b.until(func(): return f.rows.is_empty() and b._button("✕", "Shepherd's crook") == Vector2.INF, 3, "its place to be empty"); await b.until(func(): return b._button("Gear", "").is_finite(), 3, "gear to be offered again"); await _tab(b, "Gear"); await b.until(func(): return b._button("Shepherd's crook", "").is_finite(), 3, "it to be offered again")
	# the host loads while your button is down on another tab: nothing is made anew under your hand, and the click arrives
	var old: Control = b.w.hud.win; var goods: Vector2 = b._button("Goods", ""); await b.hold_at(goods, true); b.mark("empty"); await b.wait_mark("loaded", 25); await b.until(func(): return _kinds(b) == LOAD, 1, "what the host has loaded"); b.ok(b.w.hud.win == old and f.page_.group == "gear", "the window waits for your hand")
	await b.hold_at(goods, false); await b.until(func(): return f.page_.group == "item" and b._button("✕", NAME).is_finite(), 1, "the tab you clicked, and the new places"); b.ok(b._button("✕", NAME).is_finite(), "in the window as well"); await _shut_window(b); b.mark("sees")
## Aboard, and nobody else.
func _host_board(b) -> void:
	var p: Player = b.w.player; var f: Flood = b.sim.parts.flood; var ship: Ark = _ark(b).ship
	await b.until(func(): var d: Vector2 = ship.at - p.p2(); p.yaw = atan2(-d.x, -d.y); b.key(KEY_W, true); return ship.gap(p.p2()) < 3.0, 15, "the hull"); b.key(KEY_W, false)
	await b.look_at(Vector3(ship.at.x, ship.position.y + 4.0, ship.at.y)); await b.until(func(): return p.target.get("use", "") == "ark_in", 3, "the words \"Come aboard\""); b.ok(p.swims, "out of the water"); await b.press(KEY_E); await b.until(func(): return p.on == f.ark and not p.swims and b.sim.players[1].on == f.ark, 2, "a seat")
	await _open_hold(b, ship.to_global(Vector3(0, 4.5, 3.0))); var lever: Array = b.w.hud.win.find_children("*", "Control", true, false).filter(func(c): return c is UI.Switch); if not b.ok(lever.size() == 1 and lever[0].is_visible_in_tree(), "the switch for the door"): return
	await b.click_at(lever[0].get_global_transform_with_canvas() * (lever[0].size * 0.5)); b.ok(_ark(b).willing == [1], "ready"); await b.wait_mark("waits", 10); b.ok(f.phase == Flood.RAIN and b.sim.players[b.friend()].on == 0, "it stays open for the guest"); await _shut_window(b)
	f.pace = 100.0; await b.until(func(): return f.phase == Flood.DARK, 15, "the door to shut"); f.pace = 8.0
func _guest_wait(b) -> void: var p: Player = b.w.player; await b.until(func(): return _ark(b).willing == [1], 30, "the host to want the door shut"); b.ok(p.on == 0 and p.swims, "you are still in the water"); b.mark("waits")
## What came along.
func _host_there(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var had: float = b.w.st.cap; await b.wait_mark("granary", 30); await b.until(func(): return b.w.fac.count.get("silo", 0) == 1 and b.w.st.gifts == {silo = 1} and b.w.st.cap > had, 3, "the granary to hold more than %.0f" % had)
	b.ok(not s.techs.has("silos"), "which nobody here can build yet"); await _build(b, "Logistics", "Treasure chest", "crate"); await b.until(func(): return b.w.st.storage.plate == 480, 2, "it to be paid for with the plates, %d" % b.w.st.storage.plate); b.mark("chest")
	# wild ones of a kind with a name come by themselves, so there may be more than the two from the ark. Those went ashore on the nearest green
	var herd = s.parts.beasts.herd; var green: Vector2 = s.parts.beasts._green(); var two := Array(herd.near(green, 60.0)).map(func(i): return herd.row(i)).filter(func(r): return Beasts.KINDS[int(r[0])] == "lamb"); if not b.ok(two.size() >= 2, "two of a kind where they went ashore: %d" % two.size()): return
	s.clock = 0.4; s.players[g].pack = {raw_spice = 5}; b.keep("beast", Vector2(two[0][1], two[0][2])); b.mark("lamb"); await b.wait_mark("tame", 30); await b.until(func(): return _gap(b, g) < 6.0, 8, "to see it beside the guest"); b.ok(s.parts.beasts.tame == {Guest = "lamb"}, "it is theirs")
func _guest_there(b) -> void:
	var p: Player = b.w.player; await _build(b, "Logistics", "Granary", "silo"); await b.until(func(): return b.w.st.gifts == {silo = 1}, 3, "one that is left"); b.mark("granary"); await b.wait_mark("chest", 30); await b.until(func(): return b.w.fac.count.get("crate", 0) == 1 and b.w.st.storage.plate == 480, 2, "the host's chest")
	await b.wait_mark("lamb", 10); var at: Vector2 = b.kept("beast"); _put(b, at + (p.p2() - at).normalized() * 12.0); await b.until(func(): return _spot(b, "lamb").is_finite(), 5, "the beast"); await _stroll(b, func(): return _spot(b, "lamb"), 4.0); await b.until(func(): return _see(b, _spot(b, "lamb")).begins_with(NAME), 4, "its name over it"); await _win(b, "lamb")
