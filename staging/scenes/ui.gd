extends "res://staging/scenes/ui_windows.gd"
## Every window and situation of the interface, one picture each.

static func serves() -> Dictionary:
	return {
		"ui": {play = "_ui", played = true, staged = "_ui_stage"},
	}

static func _ui_stage(s: Sim, _o: Dictionary) -> void:
	s.spawn("harvester", Vector2(30, 300)); s.spawn("airlifter", Vector2(-20, 330))

func _tablet() -> Feature:
	return director.scene("builder")._tablet()

func _staged(how: int) -> int:
	return director.scene("chariots")._staged(how)

func tale(q: String) -> void:
	director.scene("pages").tale(q)

func _riddling() -> Array:
	return director.scene("pages")._riddling()

func _years(phase: String, who := "Dana", goods := ["glass", "gear"]) -> void:
	director.scene("pages")._years(phase, who, goods)

func _parley_state(s: Sim, house: int, mood: String, offer: bool, full: bool, war := false) -> void:
	director.scene("pages")._parley_state(s, house, mood, offer, full, war)

func _envoys(s: Sim, house: int, owed: int, job := "") -> void:
	director.scene("pages")._envoys(s, house, owed, job)

func _demand(s: Sim, house: int, kind: String, many := 0) -> void:
	director.scene("pages")._demand(s, house, kind, many)

func _scroll_word(open: bool, at: Array = [], looted: Array = []) -> Dictionary:
	return director.scene("temple")._scroll_word(open, at, looted)

func _plans() -> void:
	var part = Net.sim.parts.plans; if part.list: return
	for name_ in ["W".repeat(Data.TABLET.letters), "Forge"]:
		var rows := []; var x := 0
		for k: String in Data.BUILDINGS: if not k in Data.TABLET_NOT and Pattern.layer(k) < 0 and x + int(Data.BUILDINGS[k].size) <= 32: rows.append([k, x, 0, 0, "", ""]); x += int(Data.BUILDINGS[k].size)
		var q: Dictionary = part._add({name = name_, by = "Sabri of the long river", at = Vector2i(0, 80), size = Vector2i(32, 8), rows = rows, left = PackedInt32Array(range(rows.size())), had = 1024}); q.hold = true; Net.sim.emit.call("plan", part._full(q), 0)
## The page of your shelf with two folders and long names, or with nothing on it. The player's own is not looked at: the list is made up in memory.
func _shelf_staged(none: bool) -> void:
	var f := _tablet(); var rect := [Rect2i(8, 12, 25, 8), Rect2i(12, 4, 15, 4), Rect2i(-27, -27, 16, 23)]; _shelf_was = Shelf.dir; Shelf.dir = "user://no_shelf/"; f.shelf = Shelf.new(); f.shelf.begun = true; f.shelf._seen = [].hash(); f._tab = 1; f._folder = ""
	if none: return
	for q in [["A line of ovens", "Iron works", 0], ["Gear mill", "Iron works", 1], ["Refinery with its ports and more", "", 2], ["Smelters in a row", "Iron works", 0], ["Three crafters", "", 1], ["W".repeat(Data.TABLET.letters), "Far fields and vineyards", 2], ["Canning line", "Far fields and vineyards", 1], ["Forge", "", 0]]:
		var slab := Pattern.take(Net.sim.fac, rect[q[2]]); slab.name = q[0]; f.Plan.picture(slab); f.shelf._list.append({name = q[0], folder = q[1], tablet = slab, file = "user://no_shelf/%s.txt" % q[0], at = [0, 0]})
	f.shelf._list.sort_custom(Shelf._before)
var _shelf_was := ""
## Rubble of many kinds, the most a list of it takes up.
func _rubble_for_ui() -> void:
	var rows := []; var n := 0
	for k: String in ["wall", "door", "panel", "belt1", "smelter", "assembler", "turret", "harpoon", "turbine", "generator", "refinery"]:
		@warning_ignore("integer_division")
		for i in 1200 if k == "belt1" else 3: rows.append([k, Vector2i(n % 60, 60 + n / 60), 0, "", "", Vector2(n % 60, 60 + n / 60) * Data.TILE]); n += 1
	w.feature("damage").take([rows, []])
## The page of the ledger after ten minutes of the factory, with the row of plates open and some fires out of ore.
func _ledger_page(s: Sim) -> void:
	var dry := true   # one fire is left without ore, so that a machine stands still
	for p in s.fac.of("port"): if p.filter == "ore_fe": s.storage.ore_fe = 5800; if dry: s.fac.set_filter(p, "ore_cu"); dry = false
	for n in 6000:
		s.fac.tick(Data.TICK)
		if n % 10 == 0: s.parts.ledger.tick(1.0); s.parts.ledger.second()
	w.hud.open("stores"); var f := w.feature("ledger"); await get_tree().create_timer(1.6).timeout
	f.toggle(Data.IDX.plate); await get_tree().create_timer(0.6).timeout; for x in w.hud.toasts.get_children(): x.queue_free()
## The page of what stands still: every cause there is, some of them for many machines, or none at all.
func _idle_page(some: bool) -> void:
	w.stuck = {}; var n := 0; if not some: return
	for b: Factory.B in w.fac.machines:
		var why := 0
		match b.kind:
			"crafter": why = [Data.IDX.ore_fe, -1, Data.IDX.wire, Data.IDX.ore_fe, 0, -3, Data.IDX.gear][n % 7]
			"miner": why = [-1, -2, 0][n % 3]
			"burner": why = Data.IDX[b.def.burn]
			"port": why = -4 if n % 2 else 0
		if why: w.stuck[b.id] = why
		n += 1
func _ui() -> void:
	if a.has("room"):   # a window without a screen has no size, so the test says how much room there is
		var z: PackedStringArray = a.room.split("x"); var wi := get_window(); wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE; wi.content_scale_size = Vector2i(int(z[0]), int(z[1])); await get_tree().process_frame; print("ROOM ", w.hud.root.size)
	var p := w.player; var h = w.hud; var s := Net.sim; cam = p.cam; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(10, 262)); var e := w.terrain.at(Vector2(60, 235)) + Vector3.UP * 2.0; cam.fov = 60; cam.look_at_from_position(e, w.terrain.at(Vector2(-40, 300)) + Vector3.UP * 2.0); p.yaw = 0.9; h.visible = false
	var sheet := CanvasLayer.new(); sheet.layer = 1; add_child(sheet); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_SCALE; sheet.add_child(pic)
	if a.has("bg"): pic.texture = ImageTexture.create_from_image(Image.load_from_file(a.bg))
	elif DisplayServer.get_name() == "headless": pass
	else: for i in 20: await RenderingServer.frame_post_draw
	if not a.has("bg") and DisplayServer.get_name() != "headless": pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	get_viewport().disable_3d = true; h.visible = true; w.set_process(false); s.contracts = [{house = 0, item = "refined", n = 120, pay = 2600.0, left = 1500.0, on = false}, {house = 2, item = "canned", n = 40, pay = 3900.0, left = 700.0, on = true, got = 14}]; s.goals = [["buy", "behemoth", "Ilyra"], ["build", "reactor", "Sabri of the long river"], ["tech", "blade3", "Ada"], ["build", "turret", "Ada"]]; s.hoard = {plate = 300, gear = 80}; s.rep = [64.0, -72.0, -12.0, 0.0]; var wr: Wrath = s.parts.wrath; wr.last = [["filled", 10], ["stronghold", -12], ["rival", int(Data.BONDS.rival)], ["captain", 38]]; wr.truce[3] = 10740.0; wr.dear[0] = 7200.0
	var eye := cam.global_transform
	var todo := [[1, "W".repeat(60), Vector2(-240, 180), "Ilyra", [w.my_stat()[Rows.Crew.NAME], "Sabri of the long river"], true, 0.0, ""], [2, "Bring plates and a cable to the old harvester by the river", null, "Ada", [w.my_stat()[Rows.Crew.NAME]], true, 0.0, ""], [3, "Mine sapphire", Vector2(300, -260), "Tahn", [w.my_stat()[Rows.Crew.NAME]], true, 0.0, ""], [4, "Raise a second wall", Vector2(60, 420), "Ada", [], false, 0.0, ""], [5, "Water the fig tree", null, "Tahn", ["Tahn"], false, 90.0, "Tahn"]]
	for q in (UI_WINDOWS.keys() if a.has("reach") else UI_VIEWS + UI_WINDOWS.keys()):
		if a.has("only") and not q in String(a.only).split(",") or q == "rules" and Data.RULES.is_empty(): continue
		Stage.rich(s); s.raid_t = Data.WRATH.never; s.objective = Data.OBJECTIVES.size() - 2; Settings.profile.tips = h.GAUGES.keys(); s.spice.nat.extracted = s.spice.reserve * 0.062; s.fac.gen = 640.0; s.fac.draw = 512.0; s.fac.sat = 1.0; s.threat = 38.0; s.raid = {}; var m := w.my_stat(); m[2] = 100.0; m[3] = {raw_spice = 26}; m[5] = 60.0; m[6] = 74.0; m[4] = 0.0; p.weapon = 0; p.builder.build = ""; p.target = {}; p.vehicle = 0; p.dead = false; h.machine = null; w.feature("gestures")._shut(); var secs := 0.7; Online.world = {id = "ui", name = "The Long River", code = "KQ7M-2XHD", mine = true, locked = true} if q.ends_with("_online") else {}; Online._people = {2: "a", 3: "b", 4: "c"}; Account.state = "in" if q == "invite_in" else "out"
		Settings.v.hud = int(q == "full"); Settings.profile.used = {}; h._sit = ""; h._why_t = 0.0   # somebody who knows the keys and the step he is at
		if not q in ["spawn", "early"]: for k in ["build", "research", "market", "map", "stores", "dye", "overview", "tablets", "swap", "plant"]: Settings.profile.used[k] = Settings.LEARNT
		w.feature("tasks")._take([] if q in ["spawn", "early", "tasks_none"] else todo.duplicate(true))
		match q:
			"scrolls", "scrolls_open", "map_scrolls": s.parts.scrolls.second(); w.feature("scrolls").take(_scroll_word(q == "scrolls_open")); h.open("map" if q == "map_scrolls" else "scrolls")
			"workshop", "workshop_hidden", "workshop_gear":   # the armoury with the most there is to show, then with next to nothing
				var all: bool = q != "workshop_hidden"; Armoury.page = int(q == "workshop_gear"); Armoury.pick = "gideon" if all else "abishai"; Armoury.mark = "lightning" if all else "bed"
				s.parts.arms.rows[m[1]] = {own = {sword = [5, ["frost", "water"]], gideon = [3, ["lightning", ""]], fang = [2, ["", ""]]}, hold = ["gideon", "fang"], have = ["frost", "water", "lightning", "coal", "step"]} if all else {own = {sword = [1, ["", ""]]}, hold = ["sword", ""], have = []}
				w.feature("arms").rows = {m[1]: s.parts.arms.row(m[1])}
			"spawn", "early": s.techs.clear(); s.storage.clear(); s.credits = 0.0 if q == "spawn" else 412.0; s.level = 0; s.objective = 0 if q == "spawn" else Data.step("miner"); s.spice.nat.extracted = 0.0 if q == "spawn" else 640.0; s.threat = 0.0; s.fac.gen = 0.0; s.fac.draw = 0.0; m[3] = {}; m[6] = 100.0 if q == "spawn" else 62.0; m[5] = 0.0; secs = 1.4   # the finished step says so for 1.1 s, then the next slides in
			"armed": p.weapon = 1; m[2] = 44.0; m[5] = 25.0; m[6] = 13.0; m[3] = {raw_spice = 100}; s.threat = 91.0; s.fac.sat = 0.5; s.fac.gen = 300.0
			"more": Net.online = true; Pad.on = true; Pad._down = {back = "more"}; Pad.changed.emit()   # View held, with friends: the longest line of keys
			"sword", "jaw": p.control = true; p.grounded = true; p.weapon = 1 if q == "sword" else Figures.JAWBONE   # with every key these rows can have
			"place", "place_calm", "place_no": p.builder.build = "refinery"; p.builder.why = "Something is in the way" if q == "place_no" else ""
			"hang": var f := _tablet(); f.hang(1); f._cost = {plate = 183, wire = 99999}; f._red = 13; f._show_card(); f._card.visible = true
			"tablets": _tablet().back_left = 14.0; _plans(); s.storage.clear()   # with plans on top, at their widest: long names, and every good lacking
			"law", "law_none", "law_full", "law_change": var f := w.feature("law"); Stage.laws(s, {law = 4, law_none = 0, law_full = 10, law_change = 10}[q]); f.on("law", [s.parts.law.laws.map(func(l): return [l[0], l[1], "W".repeat(20)]), [2, 5]]); f._at = 7 if q == "law_change" else 0; f._r = f.laws[6][1].duplicate() if f._at else []
			"tablets_name": _tablet()._new = Rect2i(8, 12, 25, 8)
			"harbour", "harbour_load", "harbour_haggle", "harbour_new", "harbour_none":
				Ships.set_process(false); if s.fac.count.get("harbour", 0) == 0: var b := s.fac.add("harbour", Vector2i(p.p2() / Data.TILE) + Vector2i(3, 0), 0); s.construction.recount(); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0)
				Stage.trade(s); var harbour: Harbour = s.parts.harbour; if q == "harbour_new": harbour.known.merge({friends = [], voyages = []}, true); harbour.lying = {}; harbour.yard = {}
				if q == "harbour_none": harbour.known = {}; harbour.trouble = "sign_in"; harbour.lying = {}; harbour.yard = {}
				harbour.tell(); w.feature("harbour").state(harbour.state())
			"tablets_none": w.feature("tablets").heads = []
			"market_none": s.storage.clear(); s.glut.clear(); w.st = s.views.slow_state()
			"tablets_shelf", "tablets_shelf_none": _shelf_staged(q == "tablets_shelf_none")
			"away": w.feature("away").rehearse(true); for x in h.toasts.get_children(): x.queue_free()
			# `rest`: it began a while ago, so its great words are gone when a game is on
			"games", "games_call": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 247.0; w.feature("sabbath").rest = 247.0; s.join(2, "Ilyra"); w.feature("games").best = {m[1]: 47.3}
			"game", "count", "seek": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 247.0; w.feature("sabbath").rest = 247.0; s.join(2, "Ilyra")
			"blessed": s.parts.sabbath.till = s.day() + 6
			"drive": for x in w.ents.view.values(): if x.kind == "harvester": p.vehicle = x.id
			"lift": for x in w.ents.view.values(): if x.kind == "airlifter": p.vehicle = x.id
			"voices", "crew", "crew_online": for i in 3: s.join(2 + i, ["Ilyra", "Tahn", "Sabri of the long river"][i])
			"living": s.parts.land.fix(1.0)
			"withered": s.parts.land.fix(0.0)
			"prompt": p.target = {use = "stores", text = "Open the stores"}
			"reins": p.on = _staged(0); p.seat = 8
			"chariots", "chariots_new", "chariots_stop", "chariots_none", "chariots_full", "chariots_idle", "chariots_copy", "chariots_shared": _staged(["chariots", "chariots_new", "chariots_stop", "chariots_none", "chariots_full", "chariots_idle", "chariots_copy", "chariots_shared"].find(q))
			"fruit": s.parts.fruit.plant(); s.parts.fruit.hang = ["discernment", "toil", 2]; p.target = {by = "fruit", use = "bite", text = "Eat (hold)"}
			"curses": p.weapon = 1; m[2] = 44.0; m[3] = {raw_spice = 100}; s.parts.fruit.curses = {toil = 1187.0, shame = 640.0, sweat = 59.0}
			"fed": p.weapon = 1; m[2] = 44.0; m[3] = {wheat = 100}; s.parts.fruit.curses = {toil = 1187.0, shame = 640.0, sweat = 59.0}; s.parts.farm.fed = {m[1]: 1650.0}; p.target = {use = "feast", text = "Join the feast", cost = Data.FEAST.cost}
			"tend": p.target = {use = "tend", text = "Harvest 48 grapes   nothing grows on withered land"}   # the longest there is
			"carried": p.target = {text = "{jump} break free from " + "W".repeat(24), bar = 0.5}   # no name is longer
			"wade":   # the usual row at its longest, and one key more
				p.control = true; p.grounded = true
				for x: Factory.B in w.fac.all.values(): if x.kind == "belt" and not w.feature("carry")._wet(p.pos): p.pos = w.terrain.at(x.center()); w.pool.anew(); for i in 4: w.pool.update(0.05, p.pos)
		if q in ["damage", "map_damage", "report"]: _rubble_for_ui()
		w.obj = [s.objective, 0.0]
		await get_tree().create_timer(0.6).timeout
		h._step = -1; w.feature("wings").gauge.visible = false; h.refresh(); h._show_known(true)   # nothing stays up from the situation before
		h._why_t = h.WHY if q in ["spawn", "early"] else 0.0; h._unfold()
		if q == "place_calm": h._sit_t = -h.FADE; h._hint()
		match q:
			"omen": s.storm_t = 42.0; s.clock = 0.42
			"signs":
				var n := 0; w.stuck = {}; var keys := ["ore_fe", "plate", "gear", "water", "raw_spice", "wire", "fuel", "circuit"].filter(func(k): return Data.ITEMS.has(k)); for b in w.fac.machines: w.stuck[b.id] = Data.KEYS.find(keys[n % keys.size()]) if n % 5 < 4 else -1; n += 1
				var near: Vector2 = w.fac.machines[0].center(); for b in w.fac.machines: if b.type == "smelter": near = b.center()
				eye = cam.global_transform; cam.look_at_from_position(w.terrain.at(near + Vector2(9, 16)) + Vector3.UP * 9.0, w.terrain.at(near) + Vector3.UP * 1.0)
			"captions": Settings.v.captions = true; Sfx.play("wormsign", p.pos + Vector3(30, 0, 0)); Sfx.play("horn"); Sfx.play("raven", p.pos + Vector3(-8, 0, -20)); w.feature("captions").step(0.01)
			"gestures": p.control = true; p.grounded = true; var f := w.feature("gestures"); f.command("gesture"); f.chosen = 0; f.ring.queue_redraw()
			"toasts": h.toast("Not enough water in your stores", "bad"); h.toast("Contract delivered. House of Pison pays ◎ 3,900", "good"); secs = 0.5
			"deed": h.ach_busy = false; h.ach_q = []; s.time = 9999.0; await get_tree().create_timer(0.6).timeout; h.achievement("first_harvester")
			"console", "console_small":
				Con.deaf = false; Con.wipe(); Con.place = Rect2(40, 60, 1, 1) if q == "console_small" else Rect2(); Con.open(); Con.run("cvarlist"); var v = Con.view; v._line("c"); v._ask()
				if q == "console_small": v._rows = [["voice_enable", "Open microphone"], ["engine_no_focus_sleep_and_longer_than_any", "Exclusive fullscreen"], ["cl_firstperson_vehicle", "1"], ["condump", ""]]; v._put_list()   # below the title, or it would rightly be over that
			"tip": h.r_pack.visible = true; h.vit.visible = true; h._tips.append(["pack", h.GAUGES.pack[1] % w.pack_max(), h.r_pack]); h._say()
			"warn": s.raid = {house = 0, state = "warn", t = 42.0, ang = 0.0, budget = 3, lost = 0, n = 0}; h.warn("raid", [0]); secs = 1.4
			"raid": s.raid = {house = 2, state = "on", t = 0.0, ang = 0.0, budget = 3, lost = 0, n = 7}
			"frogs", "locusts", "darkness", "blood": s.parts.plagues.begin(q); s.parts.plagues.now.wood[s.players[1].name] = 20; secs = 1.2   # with wood it is the longest line there is
			"worm": s.threat = 100.0; h.warn("serpent"); secs = 1.4
			"rank": h.prophecy(9); secs = 1.4
			"dead", "dead_silent": p.dead = true; m[2] = 0.0; m[4] = 7.0; if q == "dead_silent": Net.quiet = 99.0
			"chat": h.toast("Ilyra   The harvester is full, I bring it home", "chat"); h.toast("Tahn   Serpent at the second field", "chat"); h._chat(true); h.chat.text = "On my way"
			"demand": _demand(s, 1, "goods", 99999)
			"demand_side", "demand_tribute": _demand(s, 1, q.trim_prefix("demand_"), 99999999)
			"ask", "work_on": w.on_message("vote", ["ui", Sabbath.question() if q == "ask" else Sabbath.work_on(), ["Yes", "No"], 45.0, true]); w.feature("votes").step(9.0)
			"rain_ask": w.on_message("vote", [Flood.KEY, "%s asks: shall the rain come?" % "W".repeat(20), ["Let it rain", "Not yet"], 60.0, true]); w.feature("votes").step(9.0)
			"covenant": var l := Data.COVENANTS.keys(); l.sort_custom(func(x, y): return Data.COVENANTS[x].say.length() > Data.COVENANTS[y].say.length()); w.feature("flood")._vows = l.slice(0, 3); w.on_message("vote", [Flood.VOW, "What shall be the covenant?", l.slice(0, 3).map(func(k): return Data.COVENANTS[k].name), 30.0, true]); w.feature("votes").step(9.0)
			"vote", "voted", "votes":
				w.on_message("vote", ["ui", Data.GOAT.ask, ["Ilyra", "Tahn", "Bartholomew the Meek", "Nobody"] if q != "votes" else ["Ilyra", "Tahn", "Bartholomew the Meek", "Ruth", "Obadiah", "Noah", "Esther", "Dorcas", "Nobody"], 30.0, true]); w.feature("votes").step(9.0)
				if q == "voted": w.feature("votes")._choose(2)
				elif q == "votes": w.on_message("vote_end", ["ui", 2, [["Ilyra", 2], ["Tahn", 2], ["Bartholomew the Meek", 0], ["Ruth", 2], ["Obadiah", 2], ["Noah", 8], ["Esther", 8], ["Dorcas", 0]]])
			"crew", "crew_online": Net.pings = {2: 40, 3: 180, 4: 620}; for x in h.toasts.get_children(): x.queue_free()
			"games": for x in h.toasts.get_children(): x.queue_free()
			"game", "count", "seek", "games_call":
				var f := w.feature("games"); var id: String = {game = "race", count = "derby", seek = "hide", games_call = "race"}[q]; w.on_message("game", [{id = id, phase = {game = "run", games_call = "call"}.get(q, "set"), left = {game = 90.0, seek = 17.0, games_call = 14.0}.get(q, 2.8), spot = Vector2.ZERO, seeker = [1], who = [[2, 0, false]] + ([[1, 3, false]] if q != "games_call" else [])}])
				for x in h.toasts.get_children(): x.queue_free()
				if q == "game": f._times.assign([4.0, 9.0, 15.0]); f._t = 21.4; f.use({}); f._hold = 0.6
				if q != "games_call": f._draw(true); f._go(true, 0.0); p.target = {}
			"reading": h.toast("Tahn joined the crew"); await get_tree().process_frame; tale("reading"); w.feature("chronicles").step(0.01); w.feature("chronicles").step(1.0)
			"dream":
				s.parts.caravan.camps = maxi(1, s.parts.caravan.camps); for x in h.toasts.get_children(): x.free()   # the merchants come without a word
				var y := w.feature("years"); _years("told", "W".repeat(24), _riddling()); y.on("dream", [y.goods, y.signs]); y.step(0.01); y.step(2.0)
			"famine": _years("lean", "W".repeat(24), _riddling()); w.st = s.views.slow_state()
			"voices": Voice.staged = [[1, 0.12, true], [2, 0.08, false], [3, 0.15, true], [4, 0.03, true]]
			"fruit": w.feature("fruit").use(p.target); w.feature("fruit").hold = 0.8; w.feature("fruit").step(0.001); await get_tree().process_frame; w.feature("fruit").step(0.0)
			"curses", "fed": w.feature("fruit").step(0.01); w.feature("farm").step(0.01)
			"naming": w.feature("beasts")._open("hart"); w.feature("beasts")._left = 31.0; w.feature("beasts")._look_after(0.01); w.feature("beasts").edit.text = "W".repeat(24)
			"taming": var f := w.feature("beasts"); f._tamer.visible = true; f._tamer.value = 0.6; p.target = {use = "", text = "W".repeat(24) + "   {kneel} beside it with 5 raw manna"}; if OS.get_environment("ABROAD"): p.target.text = "שועל קטן   {kneel} beside it with 5 raw manna"; w.on_message("named", ["fox", "حمامة السلام", "מרים", "מרים", 3])
			"blessed": await get_tree().process_frame; w.feature("sabbath").step(0.0)
			"slow_line": var line: Feature = w.features.wire; line._t = -INF; line.feel(640, 0.0)
			"silent": Net.quiet = 99.0; h.toast("Tahn   Serpent at the second field", "chat"); p.target = {use = "stores", text = "Open the stores"}
			"finale": h.finale({made = {plate = 90210}, time = 180000.0, earned = 7.2e7, kills = 412}); secs = 4.0
			"report": w.on_message("damage", [{wall = 118, smelter = 24, belt1 = 260, turret = 16, assembler = 3, turbine = 2}, {plate = 98000, steel = 12400, gear = 310, circuit = 96, wire = 4000, motor = 12}])
		if q.begins_with("parley"): _parley_state(s, 1, "friend" if q == "parley_offer" else "neutral", q == "parley_offer", q != "parley_war" and q != "parley_ask", q == "parley_war"); s.parts.caravan.camps = maxi(1, s.parts.caravan.camps)
		if q.begins_with("parley_envoy"): _envoys(s, 1, Data.ENVOYS.owed, "sow" if q == "parley_envoy_busy" else ""); s.credits = 0.0; w.st.credits = 0.0
		if q in ["parley_greet", "parley_demand"]: _demand(s, 1, "greeting" if q == "parley_greet" else "goods", 99999999)
		if q in ["parley_side", "parley_tribute"]: _demand(s, 1, q.trim_prefix("parley_"), 99999999)
		if a.has("reach"): Pad.on = true; Pad.changed.emit()
		if UI_WINDOWS.has(q):
			var i: int = UI_WINDOWS[q]; h.pages.build.cat = i; h.pages.market.tab = i; h.pages.settings.tab = i; h.pages.stores.tab = {ledger = 1, marks = 2, idle = 3, idle_none = 3}.get(q, 0)
			if q in ["crafter", "port", "living", "withered"]:
				for b in w.fac.machines: if b.type == {crafter = "assembler", port = "port"}.get(q, "smelter"): h.machine = b
				h.open("machine")
			elif q in ["eye", "parting", "meeting", "power"]:   # five goods, a side that is first, and what the defence draws
				var fl := w.feature("flow"); for b: Factory.B in w.fac.all.values(): if b.kind == {eye = "sorter", parting = "splitter", meeting = "belt", power = "turret"}[q] and (q == "power" or q == "eye" or fl.forks(b)): h.machine = b; break
				if h.machine: h.machine.filter = {eye = "!refined,residue,steel,feed,essence", parting = "1", meeting = "2", power = ""}[q]; h.open("machine")
				else: print("UI %s: nothing of the kind stands here" % q)
			elif q == "refiner":   # a refiner's fire: the usual recipes, the written ones, and under one the usual way elsewhere
				for id in ["cast_gear", "iron_wire"]: s.techs[id] = true; if not id in w.st.techs: w.st.techs.append(id)
				for b in w.fac.machines: if b.type == "smelter": h.machine = b
				h.open("machine")
			elif q == "writings":   # what the scriptorium teaches under Swords into plowshares, the last of them not yet for this rank. The host says so itself, or its next word takes them away again
				var was := [s.covenant, w.st.level]; s.covenant = "swords"; w.st.level = 5; w.feature("writings").state(s.parts.writings.state()); h.open("research")
				for frame in 30: await get_tree().process_frame
				for l: Label in h.win.find_children("*", "Label", true, false): if l.text == "Writings": h.scroller.ensure_control_visible(l.get_parent().get_child(l.get_index() + 1))
				s.covenant = was[0]; w.st.level = was[1]; for x in h.toasts.get_children(): x.queue_free()
			elif q == "ledger": await _ledger_page(s)
			elif q in ["idle", "idle_none"]: _idle_page(q == "idle"); h.open("stores")
			elif q == "marks": w.feature("alerts").limits = {plate = [2000, -1], wire = [-1, 1000]}; Settings.profile.pins = ["plate", "wire", "sand"]; h.open("stores"); w.feature("alerts").limits.sand = [90000, 99999]
			elif q == "map_feud": var d: Feuds = s.parts.feuds; d.owner[4] = 1; d.fight = {attacker = 0, defender = 1, field = 5, left = 90.0, side = -1}; w.feature("feuds").state(d.state()); h.open("map")
			elif q == "map_damage": h.open("map")
			elif q == "map_land": Settings.v.map_turn = true; h.open("map"); h.chart.find(p.p2()); w.feature("land").light(true)   # closer and turned
			elif q == "map_idle": _idle_page(true); Settings.profile.hidden = []; h.open("map"); h.chart.zoom = 7.0; h.chart.at = w.fac.machines[0].center(); h.chart.fit()
			elif q == "map_fertile": h.open("map"); w.feature("fertile").light(true)
			elif q in ["orders", "orders_none"]:
				var f := w.feature("orders"); if q == "orders_none": s.techs.erase("autopilot")
				else: s.ents.values().map(func(x): x.auto = x.kind == "harvester"); var l: Array = f.fleet(); s.parts.orders.shut = [1, 4]; s.parts.orders._count(); s.parts.orders.of = {l[0].id: [5, f.pads()[0].id if f.pads() else 0]}
				h.open("orders")
			elif q in ["tasks", "tasks_none"]: Net.online = true; h.open("tasks"); Net.online = false
			elif q == "task_sheet": h.open("tasks"); w.feature("tasks").ask(1)
			elif q == "task_plate": h.open("map"); w.feature("tasks").peek(1)
			elif q == "task_pick": w.feature("tasks").pick({id = 0, text = "Mine sapphire", at = null})
			elif q.begins_with("pin"):
				var f := w.feature("pins"); if q != "pins_none": f.rows = [[1, Vector2(-240, 180), "Sapphire", "dig", false, "Ilyra", false], [2, Vector2(300, -260), "W".repeat(24), "warn", false, "W".repeat(24), false], [3, Vector2(60, 420), "", "eye", true, w.my_stat()[Rows.Crew.NAME], true]]; f.follow = 2
				h.open("map" if q == "pin_plate" else "pins"); if q == "pin_plate": Net.online = true; f.ask(Vector2(300, -260), 3); Net.online = false
			elif q.begins_with("wiki"):
				WikiView.here = {wiki = ["factory", "from-ore-to-living-water", ""], wiki_table = Wiki.about("building", "catapult"), wiki_found = ["movement", "", ""]}[q]; h.open("wiki"); if q == "wiki_found": var v: WikiView = w.feature("wiki").view; v._find.text = "hold space"; v._look("hold space"); v._first()
			elif q == "chronicles": tale(q); h.open(q)
			elif q == "callings":   # at its widest: seven others of one calling with long names, and away from every bed
				var f := w.feature("callings"); var were: Array = w.st.players; w.st.players = [m] + range(2, 9).map(func(k): return [k, "W".repeat(24), 100.0, {}, 0.0, 0.0, 100.0, 0]); f.mine = ["scribe", {scribe = 100.0, smith = 400.0, pilot = 90.0}, 0.0]; f.crew = {}; for k in range(2, 9): f.crew[k] = ["shepherd", 3]
				h.open(q); w.st.players = were
			elif q == "tidings":
				Tidings.lines.clear(); for n in [["Contract delivered. House of Pison pays ◎ 3,900", "good"], ["Serpent", "worm", Vector2(140, -60)], ["%s approaches. \"%s\"" % [Data.HOUSES[0].name, Data.HOUSES[0].motto], "raid", Vector2(0, 215)], ["The wind turns. A whirlwind comes in a minute", "worm"], ["Not enough water in your stores", "bad"], ["Research complete: %s" % Data.TECHS.values()[3].name, "good"], ["%s   %s" % ["W".repeat(24), "the serpent took the harvester by the river, bring plates and a cable " + "M".repeat(60)], "chat"], ["A raven cries out. A serpent is under you", "bad"]]: w.feature(q).callv("put", n)
				for n in 3: w.feature(q).put("Not enough iron plate", "bad")
				h.open(q)
			elif q in ["set_pad", "set_asks"]:   # the page of the keys for a controller, and with a key that is taken
				Pad.on = q == "set_pad"; Pad.changed.emit(); h.open("settings"); var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]; if q == "set_asks": page._choose("use", KEY_W); await get_tree().process_frame; h.scroller.ensure_control_visible(page.rows.use.note)
			elif q in ["flood", "flood_raft"]:
				var f := w.feature("flood"); f.now = Flood.RAIN; f._id = 77; p.on = 77; f.page_.rehearse(true); f.offer = f.offer.map(func(o): return [o[0], o[1], o[2], "W".repeat(24) if o[1] in ["beast", "tablet"] else o[3], o[4]]) + range(9).map(func(k): return ["flood", "beast", str(k), "SERPENT %d" % k, "beast_lamb"])
				if q == "flood_raft": f.have = {}; f.rows = f.rows.slice(0, 3); f.rows[0] = ["beast", "W".repeat(24), "beast_lamb", "W".repeat(24), "beasts", "lamb"]
				h.open("flood"); for k in 3: await get_tree().process_frame
			elif q in ["temple", "temple_done"]:
				var f := w.feature("temple"); f.page_.rehearse(true); m[3] = {gear = 26}; if q == "temple_done": f.stage = 7; f.given = Data.TEMPLE.gifts.keys()
				h.open("temple")
			elif q == "beasts": var f := w.feature("beasts"); f.given = {lamb = ["Kevin", "Ilyra", 2], hart = ["Bucky", "Tahn", 3], raven = ["SERPENT", "Sabri of the long river", 12], fox = ["שועל קטן", "מרים", 3], dove = ["حمامة السلام", "يوسف", 4], ass = ["W".repeat(24), "W".repeat(24), 4000]}; f.mine = [7, "ass"]; h.open(q)
			else: h.open(UI_OF.get(q, q))
			if q == "tablets_shelf": var f := w.feature("tablets"); f._moving = f.shelf.all()[0].file; h.rebuild()
			if q in ["harbour_load", "harbour_haggle"]:
				var f := w.feature("harbour"); f._go(f.friends[0].id if q == "harbour_load" else f.voyages[0].id); f.left = {plate = 300, wire = 150, gear = 40}; f.right = {steel = 100}; h.rebuild()
			if h.tab == "likeness": p.vehicle = 0; h.cur.glass.look = Look.any(i); h.cur.glass.look[Look.TRIM] = 3; h.cur.glass.look[Look.CLOAK] = 1; h.cur.glass.go(i)   # with every row there can be
			h.pages.market.tab = i; if h.tab == "market": h.rebuild()
			if q == "build_found": Settings.profile.favourites = ["belt1", "miner", "smelter", "assembler", "", "panel", "", "statue"]; h.open_shelf().edit.text = "st"; h.open_shelf().look("st")
			elif q.begins_with("recipes"): w.feature("recipes").choose({recipes_long = "elixir", recipes_spoil = "shroud"}.get(q, "motor"))
			if q == "build" and a.has("tip"):   # the note on one card, as a controller shows it
				var d: Dictionary = Data.BUILDINGS[a.tip]; h.pages.build.cat = Data.CATS.find(d.cat); h.rebuild(); await get_tree().process_frame; Pad.on = true; Pad.changed.emit()
				for frame in 60:   # cards are made a few at a time, and the highlight takes the first by itself
					await get_tree().process_frame; for b: Button in h.win.find_children("*", "Button", true, false): if b.tooltip_text == Data.about(a.tip, w.covenant) and Pad.at != b: Pad.focus(b)
			elif q == "research" and a.has("tip"):   # down to one card of the list
				for frame in 60:
					await get_tree().process_frame; for l: Label in h.win.find_children("*", "Label", true, false): if l.text == Data.TECHS[a.tip].desc: for sc in h.win.find_children("*", "ScrollContainer", true, false): if sc.is_ancestor_of(l): sc.ensure_control_visible(l.get_parent())
		if q == "parley_ask": w.feature("parley").ask_war(true)
		if q.begins_with("parley_envoy"): w.feature("envoys").foe = 3; w.feature("parley").envoys(true)
		await get_tree().create_timer(secs).timeout; if q == "early": await get_tree().create_timer(0.5).timeout   # the goal card is still sliding in
		if q.begins_with("parley"): for x in h.toasts.get_children(): x.free()   # the window is wide: what others say meanwhile is not what is looked at here
		if h.win and h.win.scale.x < 0.899 and not h.tab in ["map", "parley"]: print("UI %s: shrunk to %d %% of its set size" % [q, roundi(h.win.scale.x * 100.0)])   # the interface size has to reach the large windows too
		w.feature("votes").step(0.0); w.feature("damage").step(0.0); for l in [] if a.has("reach") else _misfits(h, h.over if is_instance_valid(h.over) else h.root) if not q.begins_with("console") else _misfits(h, Con.view.root): print("UI %s: %s" % [q, l])
		if UI_WINDOWS.has(q) and h.win and _blank(h.win): print("UI %s: a window without any letters" % q)
		if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT ui ", q, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if a.has("reach") and h.win: await _dpad(q)
		if q.begins_with("console"): Con.close(); Con.wipe(); Con.place = Rect2(); p.control = false
		if h.win: h.close()
		if q in ["demand", "demand_side", "demand_tribute", "parley_greet", "parley_demand", "parley_side", "parley_tribute"]: _demand(s, 0, "")
		if q == "map_feud": s.parts.feuds.take({}); w.feature("feuds").state({})
		if q.begins_with("parley"): s.parts.war.take({}); s.parts.parley.pacts = []; s.parts.parley.offers = {}; _envoys(s, 1, 0)   # else a war begins over the windows that follow
		if q.begins_with("tablets_shelf"): var f := w.feature("tablets"); f._tab = 0; f.shelf = Shelf.new(); Shelf.dir = _shelf_was
		if q in ["damage", "map_damage", "report"]: var f := w.feature("damage"); f.take([[], f.rows.keys()]); f.card.visible = false
		if q == "reins": p.on = 0; p.seat = 0
		if q.begins_with("place"): p.builder.build = ""; p.builder.why = ""
		if q in ["flood", "flood_raft", "covenant"]: var f := w.feature("flood"); f.now = Flood.NONE; f._id = 0; p.on = 0; f._vows = []; if q.begins_with("flood"): f.page_.rehearse(false)
		if q in ["temple", "temple_done"]: w.feature("temple").page_.rehearse(false)
		if q in ["scrolls", "scrolls_open", "map_scrolls"]: w.feature("scrolls").take({})
		if q == "covenant": w.on_message("vote_end", [Flood.VOW, -2, []])
		if q in ["chariots_full", "chariots_idle", "chariots_copy", "chariots_shared"]: w.feature("chariots")._asked = 0; w.feature("chariots")._copying = false
		if q == "map_land": w.feature("land").light(false); Settings.v.map_turn = false
		if q == "map_fertile": w.feature("fertile").light(false)
		if q == "withered": s.parts.land.fix(-1.0)
		if q.begins_with("orders"): s.parts.orders.take({})
		if q.begins_with("task"): w.feature("tasks")._pick = {}; w.feature("tasks")._lay_bar()
		if q.begins_with("pin"): w.feature("pins").rows = []; w.feature("pins").follow = 0
		if q in Data.PLAGUE.names: s.parts.plagues.finish(false)
		if q in ["reading", "chronicles"]: var f := w.feature("chronicles"); f._lines.clear(); f.days.clear(); f.pages.clear(); f.step(0.0)
		if q in ["dream", "famine"]: _years("", "", []); w.feature("years")._dream = ""; w.feature("years")._hide()
		if q in ["beasts", "naming", "taming"]: var f := w.feature("beasts"); f.drop(); f._typed.clear(); f.given = {}; f.mine = []; f._tamer.visible = false; p.target = {}; p.control = false
		if q == "fed": s.parts.farm.fed = {}; w.feature("farm").state({}); w.feature("farm").step(0.0)
		if q in ["fruit", "curses", "fed"]: s.parts.fruit.hang = []; s.parts.fruit.curses = {}; w.feature("fruit").state({}); p.target = {}; w.feature("fruit").step(0.0)
		w.feature("tablets").unhang(); w.feature("tablets")._new = Rect2i()
		Net.quiet = -1.0; Voice.staged = []; for i in 3: s.players.erase(2 + i)
		if q == "chat": h._chat(false)
		if q in ["omen", "captions"]: s.storm_t = 900.0; Settings.v.captions = false; w.feature("captions").step(9.0)
		if q == "signs": cam.global_transform = eye; w.stuck = {}
		w.feature("sabbath").rest = 0.0; s.parts.sabbath.phase = ""; s.parts.sabbath.till = 0; w.on_message("game", [{}]); w.feature("games")._draw(false); w.feature("games")._go(false, 0.0); p.control = false
		w.on_message("vote_end", ["ui", -2, []]); w.feature("votes").step(9.0)
		if q == "slow_line": w.features.wire._t = 0.0; w.features.wire._left = 0.0; w.features.wire.feel(-1, 0.0)
		if q == "more": Net.online = false; Pad.on = false; Pad._down = {}; Pad.changed.emit()
		if q == "set_pad" or a.has("reach"): Pad.on = false; Pad.changed.emit()
		for x in h.toasts.get_children(): x.queue_free()
		if "ban_t" in h: h.banner.visible = false
		if is_instance_valid(h.last): h._stay(); p.control = false
	get_tree().quit()
