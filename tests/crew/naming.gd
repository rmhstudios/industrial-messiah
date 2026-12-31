extends CrewScene
## Two harts nobody has named stand between the two. Both ask for the name in the same moment: one gets the field, the other reads who is at it,
## kneels down and has a hart of its own. Then a name is put right, one is found that is hard to print, and the guest leaves and comes back.

const HARD := "100% [Bob"; const PLAIN := "100% Bob"   ## what somebody types, and what is left of it
var said := []     ## everything the toasts have shown here
var pages := []    ## and the words of great moments

# ---------------------------------------------------------------- also for tests/crew/helper.gd
func _f(b) -> Feature: return b.w.feature("beasts")
func _listen(b) -> void: b.w.hud.toasts.child_entered_tree.connect(func(c): said.append(c.find_children("*", "Label", true, false)[0].text))
func _hear(m: String, d: Variant) -> void: if m == "page": pages.append(d[1])
func _count(what: String) -> int: return said.count(what)
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
## An open place where they feel at home, the same in both games: even, dry, without rocks. from: metres from the middle of the world.
func _lawn(b, from := 45.0) -> Vector2:
	var t: Terrain = b.w.terrain; var ring := range(24).map(func(i): return Vector2.from_angle(i * TAU / 8.0) * [5.0, 10.0, 16.0][i / 8])
	for i in 4000:
		var c := Vector2.from_angle(i * 2.4) * (from + i * 0.04); var h := t.height(c.x, c.y); if h < b.w.garden.level + 1.0: continue
		if ring.all(func(o): var q: Vector2 = c + o; return not t.is_rock(q.x, q.y) and absf(t.height(q.x, q.y) - h) < 1.0 + o.length() * 0.12 and b.w.fac.at(Factory.tile(t.at(q))) == null): return c
	return Vector2.INF
## [number, kind, place, somebody's] of the nearest one that is seen and wanted, or [].
func _near(b, want: Callable) -> Array:
	var f := _f(b); var best := []; var far := INF
	for i in range(0, f.near.size(), 6): var q := [int(f.near[i]), f._kind(i), f._at(i), f.near[i + 5] != 0.0]; var d: float = q[2].distance_to(b.w.player.pos); if d < far and want.call(q): best = q; far = d
	return best
func _wild(b, kind: String) -> Array: return _near(b, func(q): return q[1] == kind and not q[3] and q[2].distance_to(b.w.player.pos) < 40.0)   # there are others out there
func _spot(b, kind: String) -> Vector3: var q := _wild(b, kind); return q[2] if q else Vector3.INF
## Eyes on it for this frame. -> what you read then.
func _see(b, at: Vector3) -> String:
	var p: Player = b.w.player; if not at.is_finite(): return ""
	var d: Vector3 = at + Vector3.UP * 0.6 - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1, 1)); return p.target.get("text", "")
## Up to it without running, until it is `near` metres away.
func _stroll(b, at: Callable, near: float, limit := 12.0) -> void:
	var p: Player = b.w.player; var step := func() -> bool:
		var q: Vector3 = at.call(); if not q.is_finite(): return false
		var d := Vector2(q.x - p.pos.x, q.z - p.pos.z); p.yaw = atan2(-d.x, -d.y); b.key(KEY_W, d.length() > near); return d.length() <= near
	await b.until(step, limit, "to stand %.1f m from it" % near); b.key(KEY_W, false)
## Real keys, letter for letter. Every one of them does something else when no field is open.
func _type(b, text: String) -> void:
	for c in text:
		for down in [true, false]: var e := InputEventKey.new(); e.keycode = OS.find_keycode_from_string({"%": "5", "[": "BracketLeft", " ": "Space"}.get(c, c.to_upper())); e.physical_keycode = e.keycode; e.shift_pressed = c != c.to_lower() or c == "%"; e.unicode = c.unicode_at(0) if down else 0; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
		await b.get_tree().process_frame
## Kneels beside one of a kind until it is theirs. meanwhile: called when half of the time is over.
func _win(b, kind: String, meanwhile := Callable()) -> void:
	var f := _f(b); var had: Array = _wild(b, kind); if not b.ok(had != [], "a %s to kneel beside" % kind): return
	var id: int = had[0]; await _stroll(b, func(): return f._place_of(id), 3.0); b.key(KEY_ALT, true); var t0: float = b.t
	if meanwhile.is_valid(): await b.wait(1.5); b.ok(f._t > 1.0, "kneeling for %.1f s" % f._t); meanwhile.call()
	await b.until(func(): return f.mine != [], 6, "it to be yours"); b.key(KEY_ALT, false); b.ok(b.t - t0 >= Data.HERD.tame_time - 0.1, "after %.1f s on your knees" % (b.t - t0)); b.ok(f.mine == [id, kind], "the one you knelt beside: %s, %d" % [f.mine, id])
	await b.until(func(): return b.w.my_stat()[3].get("raw_spice", 0) == 0, 2, "the manna to be gone"); b.mark("tame")
## Of whom which beast is, by what this game was told: its number, or 0.
func _of(b, who: int) -> int: return b.w.st.get("parts", {}).get("beasts", {}).get("tame", {}).get(who, [0])[0]
## How far the beast of somebody is from them as both are drawn here. INF: it is not seen.
func _gap(b, who: int) -> float:
	var at: Vector3 = _f(b)._place_of(_of(b, who)); var q: Vector3 = b.w.player.pos if who == b.w.my_id else b.w.ents.people[who].at; return Vector2(at.x - q.x, at.z - q.z).length() if at.is_finite() else INF

# ---------------------------------------------------------------- both
## Both press in the same moment. -> whether the name is theirs to find.
func _ask(b) -> bool:
	var p: Player = b.w.player; var f := _f(b); await _stroll(b, func(): return _spot(b, "hart"), 5.0); var ready := func() -> bool: return _see(b, _spot(b, "hart")) == "Name this beast"
	await b.until(ready, 5, "to be asked for a name"); b.mark("set"); await b.until(func(): ready.call(); return b.heard("set"), 15, "the other to look at it, too"); await b.wait_mark("set")
	b.key(KEY_E, true); await b.get_tree().process_frame; var open: bool = f.open_; b.key(KEY_E, false); b.ok(open and f.plate.is_visible_in_tree() and f.edit.text == "" or f._taken.has("hart"), "the field is there at once, and empty, unless somebody else was heard of before")
	await b.wait(1.0); var mine: bool = f.open_; b.mark("field" if mine else "none"); await b.wait_mark("none" if mine else "field", 5); return mine
func _both(b, other: String) -> void:
	var p: Player = b.w.player; var f := _f(b); var me: String = b.w.my_stat()[1]; var friend: int = b.friend(); p.weapon = 0; var mine: bool = await _ask(b); var who := me if mine else other; b.ok(true, "%s was first" % who)
	if mine: await b.wait_mark("busy", 5); await _type(b, "Kevin"); b.ok(f.edit.text == "Kevin" and b.w.hud.win == null, "every key is a letter: \"%s\"" % f.edit.text); await b.press(KEY_ENTER)
	else: b.ok(_count("%s is finding a name for it" % other) == 1, "told who is at it: %s" % [said]); await b.until(func(): return _see(b, _spot(b, "hart")) == "%s is finding a name for it" % other, 2, "to read it over the hart as well"); b.mark("busy")
	await b.until(func(): return _count("And %s called it Kevin; and that was the name thereof." % who) == 1, 5, "everybody to read it"); await b.until(func(): return pages.size() == 1, 2, "a page about it")
	await b.until(func(): return _see(b, _spot(b, "hart")) == "Kevin   {kneel} beside it with 5 raw manna", 2, "its name over it"); b.ok(not f.open_ and p.control, "and the field is gone"); b.mark("read"); await b.wait_mark("read", 10)
	if mine: await _watch(b, friend)
	else: await _win(b, "hart"); await _lead(b)
## Seconds to the host and back. You move at once, and your own hart answers so much later.
func _trip(b) -> float: return 0.0 if b.w.my_id == 1 else b.multiplayer.multiplayer_peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0
## 20 m away with it. The 5 m are those of a line that costs nothing, and on none are more than 7 allowed.
func _lead(b) -> void:
	var p: Player = b.w.player; var from := p.p2(); var far := [0.0]; p.yaw = PI if b.w.my_id == 1 else 0.0; await b.wait_mark("look"); b.key(KEY_W, true)
	await b.until(func(): far[0] = maxf(far[0], _gap(b, b.w.my_id)); return p.p2().distance_to(from) > 20.0, 9, "20 m on foot"); b.key(KEY_W, false); var most: float = minf(5.0 + Player.WALK * _trip(b), 7.0); b.ok(far[0] <= most, "never further behind than %.1f m, of %.1f" % [far[0], most]); b.mark("led"); await b.wait_mark("seen", 5)
func _watch(b, who: int) -> void:
	await b.wait_mark("tame", 25); await b.until(func(): return _gap(b, who) < 5.0, 3, "the hart beside them"); var from: Vector3 = b.w.ents.people[who].at; var far := [0.0]; b.mark("look")
	await b.until(func(): far[0] = maxf(far[0], _gap(b, who)); return b.heard("led"), 12, "them to walk"); await b.wait_mark("led"); var way: float = b.w.ents.people[who].at.distance_to(from); b.ok(way > 18.0 and far[0] <= 5.0, "%.0f m with them, never further behind than %.1f m" % [way, far[0]]); b.mark("seen")

# ---------------------------------------------------------------- each
func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var me: int = b.w.my_id; var part: Beasts = s.parts.beasts; var at := _lawn(b); _listen(b); Net.message.connect(_hear); s.clock = 0.4; s.rules.pranks = true
	if not b.ok(at.is_finite() and s.parts.land.at(at) > Data.HERD.alive, "a lawn at %s" % at): return
	for i in 2: part.bring("hart", at + Vector2(0, 3 - i * 6), 1)
	for o: Sim.P in s.players.values(): o.pack = {raw_spice = 5}
	_put(b, at - Vector2(11, 0)); b.mark("harts"); await _both(b, "Guest")
	# the guest has one in the end, whoever was first
	await b.wait_mark("have", 40); var had: int = part.mine.get(g, 0); b.ok(had != 0, "the guest has a hart")
	await b.wait_mark("eyes", 15); b.w.hud.open("beasts"); await b.wait(0.3); var field := _field(b, "Kevin"); if not b.ok(field != null, "its name can be written over"): return
	field.grab_focus(); field.edit(); field.select_all(); await _type(b, "Karen"); var old := field.get_instance_id(); await b.press(KEY_ENTER); b.mark("karen"); await b.until(func(): return not is_instance_id_valid(old) and _field(b, "Karen") != null and part.given.hart[0] == "Karen", 1, "it to be Karen on a new page"); await b.press(KEY_ESCAPE); b.ok(b.w.hud.win == null and b.w.player.control, "the page is closed")
	# a hard one
	part.bring("ass", at + Vector2(0, -8), 1); await b.until(func(): return part.given.has("ass"), 25, "the guest to name the next"); b.ok(part.given.ass[0] == PLAIN and part.given.ass[1] == "Guest", "%s" % [part.given.ass])
	await _hard(b, "Guest"); b.w.hud.open("beasts"); await b.wait(0.2); b.ok(_field(b, PLAIN) != null, "and on the page"); b.w.hud.close(); await b.wait_mark("hard", 10)
	# away and back
	var tame := func() -> int: return Array(part.herd.near(Vector2.ZERO, 3000.0)).filter(func(id): return part.herd.row(id)[5] != 0.0).size()
	var all: int = tame.call(); b.mark("go"); await b.until(func(): return s.players.size() == 1, 10, "the guest to leave"); b.ok(tame.call() == all - 1 and part.herd.row(had).is_empty(), "and it with them"); b.ok(part.tame.get(q.name) == "hart", "but it is theirs")
	await b.until(func(): return b.friend() != 0 and b.friend() != g and part.mine.has(b.friend()), 25, "them to come back"); g = b.friend(); await b.wait_mark("back", 25); b.ok(tame.call() == all, "one, not two: %d" % tame.call()); await b.until(func(): return _gap(b, g) < 5.0, 3, "it to be seen beside them")

func guest(b) -> void:
	var p: Player = b.w.player; var f := _f(b); _listen(b); Net.message.connect(_hear); await b.wait_mark("harts"); _put(b, _lawn(b) + Vector2(11, 0)); await b.until(func(): return _wild(b, "hart") != [], 3, "the harts")
	await _both(b, "Host"); if f.mine.is_empty(): await _win(b, "hart")
	b.mark("have"); b.mark("eyes"); var own := func() -> String: return _see(b, f._place_of(f.mine[0]))
	await b.until(func(): return own.call() == "Send Kevin away", 4, "your own under your eyes")
	await b.until(func(): own.call(); return b.heard("karen"), 15, "the host to write"); await b.wait_mark("karen"); await b.until(func(): return own.call() == "Send Karen away", 1, "its new name")
	await b.until(func(): return _wild(b, "ass") != [], 6, "an ass"); await _stroll(b, func(): return _spot(b, "ass"), 5.0, 20.0); await b.until(func(): return _see(b, _spot(b, "ass")) == "Name this beast", 4, "to be asked for its name")
	await b.press(KEY_E); await _type(b, HARD); b.ok(f.edit.text == HARD, "typed: %s" % f.edit.text); await b.press(KEY_ENTER); await _hard(b, "Guest"); b.mark("hard")
	# away and back. The old world goes as it does when a player leaves, or it would tell the host once more where they were
	await b.wait_mark("go", 15); var old: int = b.w.get_instance_id(); var where := Net._joined; Net.stop(false); b.get_parent().world.queue_free(); b.get_parent().world = null; await b.wait(1.0); Net.join(where); await b.until(func(): return b.w != null and b.w.get_instance_id() != old and b.w.my_id != 0 and _f(b) != null, 25, "the world again"); await b.until(func(): return not _f(b).mine.is_empty(), 5, "to have it again")
	f = _f(b); await b.until(func(): return _gap(b, b.w.my_id) < 5.0, 5, "it beside you"); var mine: Array = f.mine; await b.wait(1.5); b.ok(_near(b, func(q): return q[3] and q[0] != mine[0] and q[2].distance_to(b.w.player.pos) < 8.0) == [], "and no second one"); await b.until(func(): return _see(b, f._place_of(mine[0])) == "Send Karen away", 4, "Karen"); b.mark("back")

func _field(b, text: String) -> LineEdit:
	for e: LineEdit in b.w.hud.win.find_children("*", "LineEdit", true, false) if b.w.hud.win else []: if e.text == text and not e.is_queued_for_deletion(): return e
	return null
## Everywhere where it is printed.
func _hard(b, who: String) -> void:
	await b.until(func(): return _count("And %s called it %s; and that was the name thereof." % [who, PLAIN]) == 1, 5, "everybody to read it"); await b.until(func(): return pages.size() == 2, 2, "a page about it"); b.ok(not "Bob" in pages[1] or PLAIN in pages[1], pages[1])
	await _stroll(b, func(): return _spot(b, "ass"), 5.0, 20.0); await b.until(func(): return _see(b, _spot(b, "ass")).begins_with(PLAIN), 5, "its name over it"); await b.wait(0.1); b.ok(b.w.hud.prompt.visible, "to be read")
