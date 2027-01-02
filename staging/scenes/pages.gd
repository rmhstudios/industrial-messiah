extends "res://staging/scene.gd"
## What is read and what is looked through: dreams and the chronicle, the window of the houses, the console, the camera and damage.

static func serves() -> Dictionary:
	return {
		"chronicle": {play = "_chronicle", played = true},
		"leaf": {play = "_chronicle", played = true},
		"dream": {play = "_dream", played = true},
		"parley": {play = "_parley", played = true},
		"console": {play = "_console"},
		"lens": {play = "_camera_shot", played = true},
		"damage": {play = "_damage", played = true, staged = "_damage_stage"},
	}

static func _damage_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s); _wreck(s)

## Five evenings of a chronicle, and for the window three pages, one of them written.
func tale(q: String) -> void:
	var f := w.feature("chronicles"); var r := RandomNumberGenerator.new(); r.seed = 4; var long := "Bartholomew the Meekest o"; var say := func(k: String, who: String, x: Array, day: int) -> String: return Verses.say(k, who, x, 12, day, r)
	if q == "reading": f._tell(9, [say.call("called", long, [long], 9)], 0); return
	for i in 5: f._tell(77 + i, [["joined", []], ["starved", []], ["research", ["hooks"]], ["friend_sold", [long]], ["horn_eaten", []], ["giant_lost", ["leviathan"]]].slice(0, 2 + i % 5).map(func(k): return say.call(k[0], ["Ilyra", long][i % 2], k[1], 77 + i)), 0)
	f._lines.clear(); if f.pages.is_empty(): for i in 3: f.put({key = "ate", line = say.call("ate", long, ["frogs"], 77 + i), day = 77 + i, tex = Mats.tex("noise"), kept = 2 * int(i == 1)})
## The two goods with the longest riddles.
func _riddling() -> Array:
	var n := func(k: String) -> int: return maxi(Verses.DREAMS[k][0].length(), Verses.DREAMS[k][1].length())
	var l := Verses.DREAMS.keys(); l.sort_custom(func(x, y): return n.call(x) > n.call(y)); return l.slice(0, 2)
## Years as they go on, by the real rules' own state. The two riddles are the longest there are.
func _years(phase: String, who := "Dana", goods := ["glass", "gear"]) -> void:
	var y: Part = Net.sim.parts.years; y.phase = phase; y.who = who; y.goods = goods; y.time_left = 512.0; y.signs = []
	for k in goods: var l: Array = Verses.DREAMS[k]; y.signs.append(int(l[1].length() > l[0].length()))
	w.feature("years").state(y.state())
## `--shot dream`: the dream before your eyes, the market while it is only told, and in the lean years. `--only lean` takes just that.
func _dream() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var f := w.feature("years"); var out := String(a.out).trim_suffix(".png"); var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT dream", n)
	var drawn := func(n: int) -> void: RenderingServer.render_loop_enabled = true; for i in n: await get_tree().process_frame   # and not while anybody waits: needs --fixed-fps
	place(); RenderingServer.render_loop_enabled = false; _years("told"); w.on_message("dream", [f.goods, f.signs]); while f._t < 2.0: await get_tree().process_frame
	if not a.has("only"): await drawn.call(6); await snap.call("")
	RenderingServer.render_loop_enabled = false; f._dream = ""; f._hide(); Net.sim.storage.merge({glass = 380, gear = 412, plate = 640, refined = 210, canned = 96}, true)
	for q in ["told", "lean"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		_years(q); w.st = Net.sim.views.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); w.hud.pages.market.tab = 0; w.hud.rebuild(); for i in 40: await get_tree().process_frame
		await drawn.call(4); await snap.call("_" + q); RenderingServer.render_loop_enabled = false; w.hud.close()
	get_tree().quit()
## `--shot chronicle`: a line read over the garden, then the window with days and pages that were really taken. `--shot leaf`: one page large, and the same page kept.
func _chronicle() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var f := w.feature("chronicles"); var out := String(a.out).trim_suffix(".png"); var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT ", a.shot, n)
	place(); for i in 6: await get_tree().process_frame
	if a.shot == "chronicle": f._tell(9, ["And it came to pass in the ninth day, that Dana removed the stream, and the fires went cold."], 0); while f._t < 1.0: await get_tree().process_frame
	if a.shot == "chronicle": await snap.call("_read"); f._lines.clear()
	var many := [["worm_slain", "And Dana slew the serpent, and spake of it at supper, and the day after also.", 9], ["raid_won", "And the men of the House of Hiddekel came one way, and fled seven ways.", 10], ["friend_sold", Verses.fill("And {who} knew not {other}, for there was silver in the matter.", {who = "Bartholomew the Meekest o…", other = "Bartholomew the Meekest o…"}), 77]]
	for q in many if a.shot == "chronicle" else many.slice(0, 1): w.on_message("page", q); w.on_message("page", q); place(); var n: int = f.pages.size(); for i in 90: if f.pages.size() == n: await get_tree().process_frame
	print("PAGES ", f.pages.size(), " waiting ", f._due.size()); if a.shot == "chronicle": tale("chronicles")
	w.hud.open("chronicles"); for i in 12: await get_tree().process_frame
	if a.shot == "leaf":
		if f.pages.is_empty(): print("ERROR no page"); get_tree().quit(1); return
		f.keep(f.pages[0]); for i in 90: if f.pages[0].kept == 1: await get_tree().process_frame
		f._large(f.pages[0])
	for i in 12: await get_tree().process_frame
	await snap.call(""); get_tree().quit()
## The table of the houses as it is at a given moment: how `house` stands (`mood`: hostile, neutral, friend), `offer`: it has made one. `full`: with all there can be on it at once,
## for the room it takes. What the host's part keeps is set, so that its next word says the same.
func _parley_state(s: Sim, house: int, mood: String, offer: bool, full: bool, war := false) -> void:
	var f := w.feature("parley"); var part = s.parts.parley; s.level = 9; w.st.level = 9; s.credits = 250000.0; w.st.credits = s.credits
	var x: float = {hostile = -55.0, neutral = 8.0, friend = 58.0}[mood]; var rep := [12.0, -20.0, 4.0, -8.0]; rep[house] = x; if full: rep[Wrath.rival(house)] = 64.0
	s.rep = rep.duplicate(); w.st.rep = rep.duplicate(); for k: String in Data.ITEMS: s.storage[k] = 400; w.st.storage[k] = 400
	f.house = house; part.pacts = []; part.offers = {}; part.oath = 0.0; s.parts.war.take({}); w.feature("war").state({}); part.purse = [1.0, 1.0, 1.0, 1.0]; f.drafts.clear()
	var wants: Array = Data.HOUSES[house].wants
	if full:
		var other := (house + 1) % 4; for id: String in f.PACTS: part.pacts.append([house, id, Data.PARLEY.pacts[id].last * 0.2, other if id == "hold" else -1])
		part.oath = 7100.0; w.st.storage[wants[0]] = 99999999
		if not offer: f.drafts[house] = {give = 999999999.0, item = wants[0], n = 99999999, take = 999999999.0, pacts = f.PACTS.duplicate(), foe = other, debt = true}
	elif mood == "neutral": part.pacts = [[house, "passage", 2750.0, -1]]
	elif mood == "friend" and not offer: part.pacts = [[house, "trade", 4100.0, -1]]
	if offer:
		part.offers[house] = {terms = {give = 12400.0, item = wants[1] if full else "", n = 180 if full else 0, take = 0.0, pacts = ["aid", "passage"] if full else ["aid"], foe = -1}, left = 571.0}
		part.offers[(house + 2) % 4] = {terms = {give = 900.0, item = "", n = 0, take = 0.0, pacts = ["trade"], foe = -1}, left = 300.0}
	_envoys(s, house, Data.ENVOYS.owed if full else 0)
	if war:   # the most a war can come to: at war with this one and two others, and war declared on the last
		var l := range(4).filter(func(h): return h != house); part.pacts = []; part.offers = {}; f.drafts.clear()
		s.parts.war.take({at = [house, l[0], l[1]], soon = {l[2]: 95.0}, league = [house, 6900.0, [l[0], l[1]]]}); w.feature("war").state(s.parts.war.state())
	var man: Leaders = s.parts.leaders; man.learned = [[], [], [], []]; man.learned[house] = man.traits(house).slice(0, 2 if full else 1); w.feature("leaders").state(man.state())
	var x_ := int(x); var why: Dictionary = {works = -24, charter = -16, dig = -15} if mood == "hostile" else {gift = 22, filled = 30, bargain = 6} if mood == "friend" else {gift = 14, filled = 10, charter = -7, dig = -9}
	if full: why = {before = 99, load = -99, filled = 98, rival = -98, gift = 97, wreck = -97, bargain = maxi(x_, 0) + 10, stronghold = x_ - maxi(x_, 0) - 10}
	s.parts.opinions.why = [{}, {}, {}, {}]; for k: String in why: s.parts.opinions.why[house][k] = [float(why[k]), Data.OPINIONS.last.get(k, Data.OPINIONS.last.default) * 0.8]
	w.feature("opinions").state(s.parts.opinions.state())
	f.state(part.state()); if full: f.told.fear = [15.0, 15.0, 15.0, 15.0]
	if war: f.drafts[house] = {give = 48000.0, item = "", n = 0, take = 0.0, pacts = ["peace"], foe = -1}
	if not offer and not full and not war: f.drafts[house] = {give = 0.0, item = "", n = 0, take = 0.0, pacts = [{hostile = "peace", neutral = "trade", friend = "aid"}[mood]], foe = -1}; f.balance()
## So many debts of that house, and one envoy there or none: job "" or a key of Data.ENVOYS.jobs. What the host's part keeps is set, so that its next word says the same.
func _envoys(s: Sim, house: int, owed: int, job := "") -> void:
	var part = s.parts.envoys; part.out = {} if job == "" else {house: {job = job, foe = (house + 1) % 4 if job == "sow" else -1, left = 1372.0, caught = 0.0}}; part.owed = [0, 0, 0, 0]; part.owed[house] = owed
	w.feature("envoys").state(part.state())
## A matter of that house, or none: kind "greeting", "goods", "talents", "tribute" or "side", of so much. A side is claimed from its rival. What the host's part keeps is set, so that its next word says the same.
func _demand(s: Sim, house: int, kind: String, many := 0) -> void:
	var part = s.parts.demands; part.matter = {} if kind == "" else {id = part.ids + 1, kind = kind, house = house, left = 512.0 if kind == "greeting" else 872.0, item = Data.HOUSES[house].wants[0] if kind == "goods" else "", n = many, warned = false}
	if kind == "side": part.matter.foe = Wrath.rival(house); part.matter.field = s.parts.feuds.owner.find(Wrath.rival(house))
	part.ids += 1; w.feature("demands").state(part.state()); w.feature("demands").step(1.0)   # faded in
## `--shot parley`: the window of the houses. `--house 0,1,2,3` takes one picture each, `--mood hostile`, `neutral` or `friend`, `--offer` lays their offer on the table,
## `--down` has the captain defeated, `--matter greeting`, `goods`, `talents`, `tribute` or `side` has the house ask something, `--act speak,yes` catches him in those gestures, `--at` seconds into one.
## `--envoys` shows your envoys, `--job court`, `learn` or `sow` with one away, `--debt N` has the house owe so many.
func _parley() -> void:
	var s := Net.sim; var p := w.player; cam = p.cam; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(10, 262)); cam.fov = 60; cam.look_at_from_position(w.terrain.at(Vector2(60, 235)) + Vector3.UP * 2.0, w.terrain.at(Vector2(-40, 300)) + Vector3.UP * 2.0)
	w.hud.visible = false; for i in 8: await get_tree().process_frame
	var back := CanvasLayer.new(); back.layer = 1; add_child(back); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_SCALE; back.add_child(pic)
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	get_viewport().disable_3d = true; w.hud.visible = true; w.set_process(false); var f: Feature = w.feature("parley"); var out := String(a.out).trim_suffix(".png")
	for h in String(a.get("house", "0")).split(","):
		var house := int(h); var mood := String(a.get("mood", "neutral")); _parley_state(s, house, mood, a.has("offer"), a.has("full"), a.has("war")); s.parts.caravan.camps = maxi(1, s.parts.caravan.camps); _demand(s, house, String(a.get("matter", "")), 120)
		if a.has("debt") or a.has("envoys"): _envoys(s, house, int(a.get("debt", 0)), String(a.get("job", "")))
		if a.has("down"): f.told.down = [house]; if s.parts.keep.list.size() > house: s.parts.keep.list[house].fallen = true
		for act in String(a.get("act", "hear")).split(","):
			f.said = ""; w.hud.close(); f._turn_to(house); w.hud.open("parley")
			for x in w.hud.toasts.get_children(): x.queue_free()
			if a.has("ask"): f.ask_war(true)
			if a.has("envoys"): w.feature("envoys").foe = (house + 2) % 4; f.envoys(true)
			if act != "hear": f.answer({yes = "yes", no = "no", threat = "broken", speak = "offer"}[act])
			elif not a.has("war"): f.stage.gesture("hear")
			for i in int(float(a.get("at", "0.9" if act != "hear" else "1.6")) * 30.0): RenderingServer.render_loop_enabled = false; f.step(1.0 / 30.0); await get_tree().process_frame
			RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
			for x in w.hud.toasts.get_children(): x.free()
			if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d_%s.png" % [out, house, act])
			print("SHOT parley %d %s" % [house, act])
	get_tree().quit()
func _mouse(at: Vector2, b: MouseButton) -> void:
	for e: InputEventMouse in [InputEventMouseMotion.new(), InputEventMouseButton.new()]:
		e.position = at; e.global_position = at; if e is InputEventMouseButton: e.button_index = b; e.pressed = true
		get_viewport().push_input(e, true)
## `--shot console`: its log with a row of every kind, what completes a line, the log read back, and the smallest it can be over an open window. `--only log,list` takes just those.
func _console() -> void:
	done = true; var p := w.player; cam = p.cam; p.pos = w.terrain.at(Vector2(3, 15)); p.yaw = 0.2; p.pitch = -0.05; for i in 20: await RenderingServer.frame_post_draw
	w.hud.visible = false; for i in 2: await RenderingServer.frame_post_draw
	var sheet := CanvasLayer.new(); add_child(sheet); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image()); sheet.add_child(pic); get_viewport().disable_3d = true; w.hud.visible = true   # as in `_ui`: one picture of the world behind all of them
	for q in ["log", "list", "wheel", "marked", "read", "small"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		Con.wipe(); Con.past = []; Con.place = Rect2(); Con.open(); var v = Con.view; var e: LineEdit = v.entry
		Con.run("developer 1"); Con.say("Loaded 214 sounds", "dev"); Con.run("developer"); Con.run("developer 0"); Con.run("fovv 80"); Con.run("alias home \"echo home; wait 2; echo there\"; home")
		Con.say("Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1.", "warn"); Con.say("Cannot call method 'height' on a null value.   scripts/client/features/chariots.gd:223", "bad"); Con.say("Saved First Expedition", "good"); Con.run("cvarlist con_fi")
		Con.say("The harvester at the second field stands still, its hopper is full and no seraph has room for it. ".repeat(2).strip_edges())
		if q == "list": e.text = "con_"; v._ask(); for i in 3: v._step(1)
		if q == "wheel": v._line("c"); v._ask(); v._step(1); v._step(1); await RenderingServer.frame_post_draw; for i in 2: _mouse(v._btns[4].get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		if q == "wheel": v._pick = v._top + 7; v._line(v._rows[v._pick][0]); v._put_list()   # the keys at one row, the mouse at another
		if q == "marked":
			for i in 3: await RenderingServer.frame_post_draw
			var r: Rect2 = v.text.get_global_rect(); _mouse(r.position + Vector2(60, 30), MOUSE_BUTTON_LEFT); get_viewport().warp_mouse(r.position + Vector2(300, 210))   # what is marked follows the real pointer
		if q == "read": Con.run("cmdlist"); v._line("find manna")
		if q == "small": Con.close(); w.hud.open("stores"); Con.place = Rect2(40, 60, 100, 100); Con.open(); v._line("c"); v._ask()
		for i in 12: await RenderingServer.frame_post_draw
		if q == "read": v._roll(-1.0); v.grip._light(true); for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT console ", q); v.grip._light(false); Con.close(); if w.hud.win: w.hud.close()
	get_tree().quit()
## `--shot lens`: the camera for pictures. The panel with your own figure from outside, the same view at another hour, through a wide and a long lens, with a
## near thing in focus, and what Save keeps of it. Pictures end in _panel.png and so on. `--only panel,blur` takes just those, `--at x,z` stands elsewhere.
func _camera_shot() -> void:
	var p := w.player; var f: Feature = w.feature("lens"); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var at: PackedFloat64Array = String(a.get("at", "12,44")).split_floats(",")
	w.hud.visible = true; p.pos = w.terrain.at(Vector2(at[0], at[1])); p.yaw = float(a.get("yaw", "0.5")); p.body_yaw = p.yaw; p.pitch = -0.08; p.view.first_person = true; p.view.own_blend = 1.0; p.camera_owned = true; p.control = true
	var wait := func(k: int) -> void: RenderingServer.render_loop_enabled = false; for i in k: await get_tree().process_frame
	await wait.call(40); f.start(); var see := func(off: Vector3, to: Vector3) -> void: f.eye = f.held_in(p.pos + Basis(Vector3.UP, p.body_yaw) * off); var d: Vector3 = p.pos + Basis(Vector3.UP, p.body_yaw) * to - f.eye; f.yaw = atan2(-d.x, -d.z); f.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	var put := func(n: String, v: float) -> void: f._rows[n][0].value = v
	var mm := func(x: float) -> void: put.call("lens", f._at(x, f._widest, f.MM.y))
	var far := func(x: float) -> void: put.call("focus", f._at(x, f.NEAREST, f.FARTHEST))
	var drawn := func(_n: String) -> void: RenderingServer.render_loop_enabled = true; for i in int(a.get("frames", "8")): await get_tree().process_frame
	var snap := func(n: String) -> void:   # drawn only for the last frames before each picture, software Vulkan is slow
		if only and not n in only: return
		@warning_ignore("integer_division")
		await drawn.call(n); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT ", n, " at ", Time.get_ticks_msec() / 1000, " s"); RenderingServer.render_loop_enabled = false
	mm.call(24.0); see.call(Vector3(1.6, 1.7, -3.6), Vector3(0.0, 1.1, 0.0)); put.call("hour", 12.0); await snap.call("panel")
	put.call("hour", 18.4); await snap.call("dusk")
	put.call("hour", 10.0); see.call(Vector3(2.0, 2.2, -13.0), Vector3(0.0, 1.2, 0.0)); await snap.call("wide")
	mm.call(135.0); await snap.call("tele")
	mm.call(50.0); see.call(Vector3(0.9, 1.6, -2.4), Vector3(-0.5, 1.2, 0.0)); far.call(f.eye.distance_to(p.pos + Vector3.UP * 1.3)); put.call("blur", 0.8); await snap.call("blur")
	if only.is_empty() or "saved" in only:
		RenderingServer.render_loop_enabled = true; DirAccess.make_dir_recursive_absolute("user://shots"); var before := Array(DirAccess.get_files_at("user://shots")); await f.save()
		var new := Array(DirAccess.get_files_at("user://shots")).filter(func(q): return not q in before); if new: DirAccess.copy_absolute("user://shots/" + new[0], out + "_saved.png"); DirAccess.remove_absolute("user://shots/" + new[0]); print("SHOT saved")
	RenderingServer.render_loop_enabled = true; get_tree().quit()
## Raiders have been through `Stage.base`: smelters, guns and walls lie there, others stand broken.
static func _wreck(s: Sim) -> void:
	var broken := {}; for k: String in ["smelter", "turret", "wall", "turbine", "assembler", "belt1"]: broken[k] = {smelter = 4, turret = 3, wall = 5, turbine = 2, assembler = 1, belt1 = 8}[k]
	for b: Factory.B in s.fac.all.values().duplicate(): if broken.get(b.type, 0) > 0 and b.pos.x > 7: broken[b.type] -= 1; s.construction.destroy(b, true)
	for b: Factory.B in s.fac.all.values(): if b.type in ["refinery", "silo"]: b.hp = b.maxhp * 0.4; s.construction.update(b)
	@warning_ignore("integer_division")
	for i in 60: s.repair.to_rubble(["wall", Vector2i(150 + i % 20, -120 + i / 20 * 6), 0, "", "", (Vector2(150 + i % 20, -120 + i / 20 * 6) + Vector2.ONE * 0.5) * Data.TILE])
## `--shot damage`: the card after a raid, the page and the map, in pictures that end in _card.png, _page.png and _map.png.
func _damage() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = true; cam = p.cam; var f := w.feature("damage"); var s := Net.sim; var out := String(a.out).trim_suffix(".png")
	var at := w.terrain.at(Vector2(46, 34)); p.pos = w.terrain.at(Vector2(52, 52)); cam.fov = 55.0; cam.look_at_from_position(at + Vector3(10, 11, 22), at)
	for i in 30: await get_tree().process_frame
	var lost := {}; var bill := {}; for r: Array in s.ruins: lost[r[0]] = lost.get(r[0], 0) + 1; var c := SimRepair.mend_cost(r, s.covenant); for k: String in c: bill[k] = bill.get(k, 0) + c[k]
	w.on_message("damage", [lost, bill]); await _snap(out + "_card")
	w.hud.open("damage"); await _snap(out + "_page")
	w.hud.open("map"); await _snap(out + "_map")
	print("SHOT damage rubble %d, shown %d" % [f.rows.size(), f._rubble.multimesh.visible_instance_count]); get_tree().quit()
func _snap(to: String) -> void:
	for i in 14: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(to + ".png"); print("SHOT ", to.get_file())
