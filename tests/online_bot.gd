extends Node
## A game that does what tests/online.py tells it over a socket: one JSON a line, {id, do, a}, answered by {id, r}. `--bot online --drive PORT`.
## It also watches how long nobody could play, whenever the world changes hands: `gaps`.
var s := StreamPeerTCP.new(); var left := ""; var main: Node; var gaps := []; var _off := 0; var _was := false; var menus := 0; var _menu := false
func _ready() -> void:
	main = get_parent(); process_mode = Node.PROCESS_MODE_ALWAYS; Settings.profile.port = int(main.args.port); Settings.profile.upnp = false; Settings.v.update = false; s.connect_to_host("127.0.0.1", int(main.args.drive))
func plays() -> bool: return main.world != null and not Net.hold and main.world.process_mode == PROCESS_MODE_INHERIT and not Crossing.lies() and (Net.sim != null or Net.linked())
func _process(_dt: float) -> void:
	var on := plays(); if on and not _was and _off: gaps.append(Time.get_ticks_msec() - _off)
	if not on and _was: _off = Time.get_ticks_msec()
	_was = on; if (main.menu != null) != _menu: _menu = main.menu != null; menus += int(_menu)
	s.poll(); if s.get_status() != StreamPeerTCP.STATUS_CONNECTED: return
	var n := s.get_available_bytes(); if n > 0: left += s.get_data(n)[1].get_string_from_utf8()
	while left.contains("\n"): var l := left.get_slice("\n", 0); left = left.substr(l.length() + 1); _do(JSON.parse_string(l))
func _do(d: Dictionary) -> void:
	var r: Variant = await _act(d.do, d.a); s.put_data((JSON.stringify({id = d.id, r = r}) + "\n").to_utf8_buffer())
func _act(what: String, a: Array) -> Variant:
	var w: World = main.world
	match what:
		"sign_in": Account.sign_in(); await Account.until(func(): return Account.state != "asking", 20000); return {state = Account.state, user = Account.user, error = Account.error}
		"sign_out": await Account.sign_out(); return Account.state
		"online": return await Online.callv(a[0], a.slice(1))
		"enter":   # and whatever is said on the way in
			var said := {}; var note := func() -> void: said[Net.way_in()] = true
			Account.step.connect(note); var r: Dictionary = await Online.enter(a[0]); Account.step.disconnect(note); r = r.duplicate(); r.said = said.keys(); return r
		"stands": return await Account.until(plays, int(a[0]))
		"go": w.player.pos = w.terrain.at(Vector2(a[0], a[1])) + Vector3.UP * 0.1; w.player.yaw = a[2]; w.player.pitch = a[3]; await Account.wait(400); return true
		"send": return Net.send(a[0], a[1].map(func(x): return int(x) if x is float and x == floorf(x) else x))
		"give": for p: Sim.P in Net.sim.players.values(): if p.name == a[0]: p.pack[a[1]] = int(a[2])
		"build": w.guess.act("build", [a[0], Vector2i(a[1], a[2]), 0]); return true
		"leave": await Online.leave(); Net.failed.emit(""); return true
		"stop": Net.stop(); Net.failed.emit(""); return true   # as a window does that knows nothing of worlds on the site
		"quit":
			var own: bool = Net.keeper == null; get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); if own: get_tree().quit()   # as the engine does it by itself for a real window
			return true
		"local": var e := Net.host({seed = 5, crew = 0, name = a[0]}, false); await Account.until(plays, 60000); return e
		"save": Net.save(); return true
		"own": var e := Net.host({save = a[0]}.merged({copy = a[1]} if a.size() > 1 else {}), false); await Account.until(plays, 60000); return e
		"close": Net.stop(); Net.failed.emit(""); return true
		"cloud": return await Cloud.callv(a[0], a.slice(1))
		"sort": a[0].sort = int(a[0].sort); return load("res://scripts/client/menu.gd").sorted(Cloud.rows(), a[0]).map(func(q): return q.title)
		@warning_ignore("static_called_on_instance")
		"rows": return Cloud.rows().map(func(q): q.copies = Saves.copies(q.name).size() if q.state != "there" else 0; q.sha = Cloud.sha(Cloud._here(q.name)); q.older = Saves.copies(q.name).map(func(c): return Cloud.sha(FileAccess.get_file_as_bytes(c.file))) if q.state != "there" else []; q.link = Cloud._link(q.name); return q)
		"saves": return Saves.list().map(func(q): return q.name)
		"state": return state()
		"harbour":   # one built on the nearest shore, with somebody at it, and goods for it in the stores
			for i in range(200, 20000):
				var t := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.9); var rot := range(4).filter(func(q): return Net.sim.fac.can_place("harbour", t, q) == ""); if rot: Net.sim.fac.add("harbour", t, rot[0]); break
			for t in Data.TECHS: Net.sim.techs[t] = true
			for k in Data.ITEMS: Net.sim.storage[k] = 0
			for k in a[0]: Net.sim.storage[k] = int(a[0][k])
			Net.sim.construction.recount(); return _at_harbour()
		"ships": _at_harbour(); var p: Harbour = Net.sim.parts.harbour; return p.known.merged({storage = Net.sim.storage, yard = p.yard, lying = p.lying, landed = p.landed.map(func(l): return l[0]), trouble = p.trouble, friends = [], voyages = [], waits = p.say})
	return null
func _at_harbour() -> bool:
	var b: Factory.B = Net.sim.fac.of("harbour")[0]; main.world.player.pos = Net.sim.terrain.at(b.center()) + Vector3.UP; Net.sim.raid_t = 1e9; b.timer = 5.0; return true
func state() -> Dictionary:
	var w: World = main.world; var r := {part = Online._part, folk = main.world.st.players.map(func(p): return Online.who(p[0])) if main.world and main.world.st else [], epoch = Online.host_epoch, world = Online.world, busy = Online.busy, account = Account.state, menu = main.menu != null, menus = menus, plays = plays(), gaps = gaps, party = Net.party, note = main.menu.note.text if main.menu else "", debts = Online._debts(), sent = Net.sent}
	if w and not w.st.is_empty():
		var ids := Array(w.fac.nat.belt_ids()); r.merge({me = Array(w.my_stat()).slice(0, 4), names = w.st.players.map(func(p): return p[1]), pos = [w.player.pos.x, w.player.pos.y, w.player.pos.z], yaw = w.player.yaw, pitch = w.player.pitch, buildings = w.fac.all.size(), hash = hash(w.fac.all.keys().map(func(k): return [k, w.fac.all[k].type, w.fac.all[k].pos, w.fac.all[k].rot])), belts = ids.size(), storage = w.st.storage, guesses = w.guess._temps.size() + w.guess.spent.size(), seq = w.my_stat()[Rows.Crew.SEQ], seed = w.terrain.seed, time = w.st.time})
	if Net.sim: r.there = {}; for p: Sim.P in Net.sim.players.values(): r.there[p.name] = [p.pos.x, p.pos.y, p.pos.z, p.yaw, p.pack]
	return r
