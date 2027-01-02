extends "res://tests/view_spec.gd"
## What stands on the picture while you play: hints, cards, captions and what one is told.

## What a stream says of itself, the sides that go first and their arrows, and the windows where one chooses them, five goods and a group of power.
func test_flow_windows() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("flow"); var h = w.hud; s.raid_t = 1e9; s.storm_t = 1e9; s.storage.plate = 900
	var texts := func() -> Array: return h.win.find_children("*", "Button", true, false).map(func(b): return b.text)
	var press := func(what: String) -> void: for b: Button in h.win.find_children("*", "Button", true, false): if (b.text == what or b.tooltip_text == what) and not b.disabled: b.pressed.emit(); return
	var pt: Factory.B = r.put.call("port", Vector2i(24, 60)); s.request(1, "filter", [pt.id, "plate"]); for x in 6: r.put.call("belt1", Vector2i(25 + x, 60), Factory.DIRS.find(Vector2i.RIGHT))
	var right := Factory.DIRS.find(Vector2i.RIGHT); r.put.call("crate", Vector2i(31, 60)); var mid: Factory.B = w.fac.at(Vector2i(28, 60)); r.go.call(12.0); f.word(mid); r.go.call(0.2)
	var says: String = f.word(mid); ok(says.begins_with(Data.ITEMS.plate.name) and " of 120 a minute" in says and "%" in says, "what it carries: %s" % says); ok(not f.forks(mid), "no fork"); ok(f._first.is_empty(), "no arrow")
	r.put.call("belt1", Vector2i(28, 59), Factory.DIRS.find(Vector2i.DOWN)); r.go.call(0.2); ok(f.forks(mid), "two streams meet")
	h.machine = mid; h.open("machine"); await get_tree().process_frame; var ways: Array = texts.call().filter(func(q): return Data.BUILDINGS.belt1.name in q); ok(ways.size() == 2, "two sides to choose from: %s" % [texts.call()])
	press.call(ways[0]); r.go.call(0.2); ok(Factory.first(s.fac.at(mid.pos).filter) >= 1 and f._first.has(mid.id) and f._mm.multimesh.visible_instance_count == 1, "one is first, for the host as well, with an arrow: %s" % s.fac.at(mid.pos).filter)
	press.call(ways[0]); r.go.call(0.2); ok(s.fac.at(mid.pos).filter == "" and f._mm.multimesh.visible_instance_count == 0, "pressed again they are equal")
	r.put.call("sorter", Vector2i(20, 64), right); r.go.call(0.1); var eye: Factory.B = w.fac.at(Vector2i(20, 64)); h.machine = eye; h.rebuild(); var some := Data.ITEMS.keys().slice(0, 6)
	for k in some: press.call(Data.ITEMS[k].name); r.go.call(0.1)
	ok(",".join(Factory.picks(s.fac.at(eye.pos).filter)) == ",".join(some.slice(0, 5)), "five and no more: %s" % s.fac.at(eye.pos).filter); press.call("All but these"); r.go.call(0.1); ok(s.fac.at(eye.pos).filter.begins_with(Factory.BUT) and Factory.picks(s.fac.at(eye.pos).filter).size() == 5, "turned round")
	press.call(Data.ITEMS[some[0]].name); r.go.call(0.1); ok(",".join(Factory.picks(s.fac.at(eye.pos).filter)) == ",".join(some.slice(1, 5)), "one taken out: %s" % s.fac.at(eye.pos).filter)
	r.put.call("turret", Vector2i(20, 68)); r.go.call(0.1); var tower: Factory.B = w.fac.at(Vector2i(20, 68)); ok(Factory.group(tower) == 0, "an eye that watches is first"); h.machine = tower; h.rebuild(); press.call("Last"); r.go.call(0.1); ok(Factory.group(s.fac.at(tower.pos)) == 2 and Factory.group(tower) == 2, "and last if you want")
	h.close(); _leave(r); w.queue_free(); await get_tree().process_frame
## The card under the prompt about the machine one looks at.
func test_readout() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var h = w.hud; s.raid_t = 1e9; s.storm_t = 1e9; s.parts.land.fix(0.45)
	var f: Factory.B = r.put.call("smelter", Vector2i(24, 60)); r.put.call("turbine", Vector2i(28, 60)); var c: Factory.B = r.put.call("crate", Vector2i(32, 60)); var wall: Factory.B = r.put.call("wall", Vector2i(36, 60))
	s.request(1, "recipe", [f.id, "plate"]); s.fac.all[f.id].inv = {ore_fe = 50}; s.fac.all[c.id].inv = {plate = 120}; r.go.call(2.0)
	var says := func(b: Factory.B) -> String: p.target = {b = w.fac.all[b.id], text = b.def.name} if b else {}; h._frame(0.6); return " ".join(h.readout.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))
	var t: String = says.call(f); var full := roundi(60.0 / Data.RECIPES.plate.time * Data.RECIPES.plate.output.plate * s.faith_boost()); ok(h.readout.visible and "→" in t and "%d a minute" % full in t and "Power %d kW" % -f.def.power in t, "a machine: %s" % t)
	t = says.call(c); ok(h.readout.visible and "120 / 400" in t and not "a minute" in t, "another: %s" % t)
	says.call(wall); ok(not h.readout.visible, "nothing to say of a wall")
	says.call(f); says.call(null); ok(not h.readout.visible, "nor of nothing")
	_leave(r); w.queue_free(); await get_tree().process_frame

## The breaths for a dash: up while one is missing, true to it, and nothing beside them moves.
func test_breath_pips() -> void:
	var w := world(); w.set_process(false); var h = w.hud; var p := w.player; p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); p.vehicle = 0; p.worm = 0; p.on = 0; p.dead = false; p.control = true; p.grounded = true; p.gait.spend(-9.0); await frames(40)
	var plates := func() -> Array: return [h.vit, h.top, h.right, h.hint_box].map(func(c): return c.get_global_rect())
	var full := func() -> float: return h.r_breath.shown * p.gait.most()
	ok(h.main.visible and not h.breath.visible, "all there: nothing to see"); h.keep_vitals = true; h._show_known(true); await frames(2); var was: Array = plates.call()
	p.gait.spend(1.6); await frames(60); ok(h.breath.is_visible_in_tree() and h.breath.modulate.a == 1.0 and absf(full.call() - 1.4) < 0.01, "one whole and the next 40 %% back: %.2f" % full.call()); ok(h.r_breath.m.get_shader_parameter("parts") == p.gait.most(), "a pip for each"); ok(h.r_breath.m.get_shader_parameter("color") == UI.BONE, "and dark on the paper: %s" % h.r_breath.m.get_shader_parameter("color"))
	ok(plates.call() == was, "nothing beside it moves"); var r: Rect2 = h.breath.get_global_rect(); ok(absf(r.end.y - h.vit.get_global_rect().position.y - 2.0) < 0.6 and absf(r.get_center().x - h.root.size.x * 0.5) < 1.0, "on the sill, in the middle: %s" % r)
	h.vit.visible = false; h._breathe(0.0); ok(absf(h.breath.get_global_rect().end.y - h.root.size.y - 8.0) < 0.6, "without the sill at the foot of the picture"); h.vit.visible = true; h._breathe(0.0)
	@warning_ignore("incompatible_ternary")
	for q in ["vehicle", "worm", "dead", "on"]: var kept = p.get(q); p.set(q, true if q == "dead" else 7); h._breathe(0.016); ok(not h.breath.visible, "gone: %s" % q); p.set(q, kept); h._breathe(1.0); ok(h.breath.visible, "and back after it: %s" % q)
	var name_: Control = w.feature("beasts").plate; name_.visible = true; name_.global_position = h.breath.global_position; h._breathe(0.0); ok(not h.breath.visible, "it makes way where a beast gets its name"); name_.visible = false; h._breathe(0.0); ok(h.breath.visible, "and comes back")
	h.open("map"); await frames(3); ok(not h.breath.is_visible_in_tree(), "under no window"); h.close(); await frames(3); p.control = true
	# asked for in vain
	var alt := func() -> void: for down in [true, false]: var e := InputEventKey.new(); e.physical_keycode = KEY_CTRL; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	alt.call(); ok(p.dodge_t > 0.0 and h._gasp == 0.0, "breath for one more: a dash and no fuss"); alt.call(); ok(h._gasp == 0.0, "nor in the middle of it"); p.dodge_t = 0.0; alt.call(); ok(h._gasp == 1.0 and p.dodge_t == 0.0, "then there is none, and they say so"); await frames(4); ok(h.r_breath.color != UI.BONE and h.breath.offset_left != 0.0, "red, and they shake")
	await frames(40); ok(h._gasp == 0.0 and h.r_breath.color == UI.BONE and h.breath.offset_left == 0.0, "for a moment"); h.pad_do("roll", true); ok(h._gasp == 1.0, "by a controller too"); p.vehicle = 7; h._gasp = 0.0; h.pad_do("roll", true); ok(h._gasp == 0.0, "not at a wheel"); p.vehicle = 0
	p.gait.spend(-9.0); await frames(12); ok(h.breath.visible and h.breath.modulate.a == 1.0, "full again, still there for a moment"); await frames(30); ok(h.breath.visible and h.breath.modulate.a < 1.0, "it fades: %.2f" % h.breath.modulate.a); await frames(40); ok(not h.breath.visible, "and is gone"); leave(w)

## Only what matters is on the picture, F1 brings the rest and then takes all away.
func test_hud_what_matters() -> void:
	var was: Array = [Settings.temp, Settings.v.hud, Settings.v.guide, Settings.profile.used.duplicate()]; Settings.temp = true; Settings.v.hud = 0; Settings.v.guide = false; Settings.profile.used = {}
	var w := world(true); var h = w.hud; w.set_process(false); var p := w.player; p.control = true; p.grounded = true; p.weapon = 0; var me := w.my_stat(); me[2] = 100.0; me[3] = {}; h.refresh(); h._show_known(true)
	ok(not h.hp_box.visible and not h.r_pack.visible and not h.vit.visible, "whole and empty-handed: no plate"); ok(not h.rank.visible and not h.pw_box.visible, "no rank and no power")
	ok(h.hint.shows().contains("{build}"), "a key not known yet: %s" % h.hint.shows()); for i in Settings.LEARNT: Settings.learn("build")
	h._frame(0.02); ok(h.bare.text == "{bare} show all" and h.bare.is_visible_in_tree(), "the way to everything is always told: %s" % h.bare.text)
	h._hint(); ok(not h.hint.shows().contains("{build}") and h.hint.text.contains("{build}"), "used often enough it goes, and the row still says all")
	p.weapon = 1; h._hint(); ok(h.hint_box.visible and h.hint.shows() == h.hint.text, "a sword explains itself"); for i in 100: h._fade_keys(0.1)
	ok(not h.hint_box.visible, "for a while"); p.weapon = 0; h._hint(); p.weapon = 1; h._hint(); ok(h.hint_box.visible, "and again when it is drawn again"); p.weapon = 0
	h.command("bare"); h._frame(0.02); ok(Settings.v.hud == 1 and h.rank.visible and h.pw_box.visible and h.hint.shows() == h.hint.text, "F1: everything"); ok(h.bare.text == "{bare} hide all" and h.bare.is_visible_in_tree(), "and what it does next: %s" % h.bare.text)
	h.command("bare"); ok(not h.root.visible, "again: nothing"); h.command("bare"); ok(h.root.visible and Settings.v.hud == 0, "and back to what matters")
	Settings.temp = was[0]; Settings.v.hud = was[1]; Settings.v.guide = was[2]; Settings.profile.used = was[3]; leave(w)

## Hints name keys and buttons, for each kind of controller.
func test_hints() -> void:
	var all := {}; for o in Data.OBJECTIVES: all[o.text] = o.id
	for t: String in found("\"([^\"\\n]*\\{[a-z]+\\}[^\"\\n]*)\""): all[t] = "script"
	ok(all.size() > 30, "%d hints" % all.size()); var x := RegEx.create_from_string("\\{([a-z_]+)\\}"); var kept := [Pad.on, Pad.sony]
	for t: String in all: for m in x.search_all(t): var a := m.get_string(1); ok(a in Binds.hints() or Pad.find(a).size() > 0, "%s: {%s} in \"%s\" is no key" % [all[t], a, t.left(60)])
	for mode in [[false, false], [true, false], [true, true]]: Pad.on = mode[0]; Pad.sony = mode[1]; for o in Data.OBJECTIVES: ok(not Pad.say(o.text).contains("{"), "%s for %s: %s" % [o.id, mode, Pad.say(o.text)])
	Pad.on = kept[0]; Pad.sony = kept[1]
func test_note() -> void:
	var l := Note.line("", "SERVER", "Ada\nERROR SAVE gone\u001b[2J"); ok(l.substr(8) == " SERVER Ada ERROR SAVE gone[2J" and l[2] == ":" and l[5] == ":", "one line stays one: " + l)
	var t := 1000000; var f := func(ms: int, same := "x") -> String: return Note.rarely("WARN", "TEST", "gone", same, t + ms).substr(9)
	ok(f.call(0) == "WARN TEST gone" and f.call(10) == "" and f.call(59999) == "" and f.call(20, "y") == "WARN TEST gone", "the same once a minute, another at once")
	ok(f.call(60001) == "WARN TEST gone, and 2 times more before" and f.call(120002) == "WARN TEST gone", "then how many were left out")
## Whatever was said can be read again, by its kind, and where it happened can be found.
## The page "While you were away": by itself once when nothing else wants you, else a line in the news, and in the Journal. See the part `away`.
func test_away_page() -> void:
	var w := world(); await frames(3); var h = w.hud; var s: Sim = Net.sim; var f: Feature = w.feature("away"); var id := "b2".repeat(8); Tidings.lines.clear()
	var shown := func() -> Array: return h.win.find_children("*", "Label", true, false).map(func(label_): return label_.text)
	h.open("journal"); await frames(3); ok(not f.page() and not buttons_(h.win).has("While you were away"), "nothing to read, nothing in the Journal"); h.close()
	s.join(2, "Ben", id); s.leave(2); s.time += 4000.0; for q in [["built", "Ben B", ["turret", 6]], ["raid_won", "", []], ["research", "Ben B", ["refining"]]]: s.happen(q[0], q[1], q[2])
	var hi: Dictionary = s.parts.away.hello(s.join(2, "Ben", id)); f.hello(hi); await frames(3); ok(h.win and h.tab == "away" and not w.get_tree().paused, "opens by itself"); var l: Array = shown.call(); ok("1h 06m" in str(l) and "Won 1" in l and "×6" in l and "Refining" in l and "Ben B" in l and "Built 6" in l and not "Lost" in l, "what there is, and no zeros: %s" % [l])
	h.pad_back(); await frames(2); ok(h.win == null and w.player.control, "closed with Escape or B, and you walk on"); await frames(3); ok(h.win == null, "only once")
	h.open("journal"); await frames(3); var b: Dictionary = buttons_(h.win); ok(b.has("While you were away"), "in the Journal"); b["While you were away"].pressed.emit(); await frames(3); ok(h.tab == "away", "and from there"); h.close()
	s.start_raid(0); w.st = s.views.slow_state(); await frames(3); Tidings.lines.clear(); f.hello(hi); await frames(3); ok(h.win == null, "not in a raid"); ok(Tidings.lines[-1].get("page") == "away", "a line in the news instead: %s" % [Tidings.lines[-1]]); h.open("tidings"); await frames(8); b = buttons_(h.win); ok(b.has("Show"), "that leads there"); b.Show.pressed.emit(); await frames(3); ok(h.tab == "away", "the page"); h.close()
	s.raid = {}; w.st = s.views.slow_state(); h.open("map"); f.hello(hi); await frames(3); ok(h.tab == "map", "nor over another window"); h.close(); f.data = {}
	f.hello({}); await frames(3); ok(h.win == null and not f.page(), "nothing told, nothing shown"); leave(w)

func test_tidings() -> void:
	Tidings.lines.clear(); var w := world(); await frames(3); var h = w.hud; var f: Tidings = w.feature("tidings"); f.lines.clear(); var shown := func() -> Array: return h.win.find_children("*", "Label", true, false).map(func(l): return l.text)
	h.open("tidings"); await frames(10); ok("Nothing yet" in shown.call(), "empty at first: %s" % [shown.call()]); h.close(); await frames(1)
	var spot := Vector2(140, -60); h.on_message("toast", ["Research complete: Streams", "good"]); h.on_message("warn", ["serpent", [], spot]); h.on_message("warn", ["raid", [2]]); h.on_message("chat", ["Eve", "hi {x}"]); for i in 3: h.on_message("toast", ["Not enough plates", "bad"])
	h.on_message("prophecy", 2); h.achievement("raid_clean"); ok(f.lines.size() == 7, "each once, and the same thing again only counts: %s" % [f.lines])
	h.open("tidings"); await frames(10); var all: Array = shown.call(); for t in ["Research complete: Streams", "Serpent", "House of Pison approaches. \"%s\"" % Data.HOUSES[2].motto, "Eve   hi {x}", "Not enough plates   ×3", "%s. %s" % [Data.ACHIEVEMENTS.raid_clean.name, Data.ACHIEVEMENTS.raid_clean.desc]]: ok(t in all, "%s in %s" % [t, all])
	ok(all.any(func(t): return t.begins_with(Data.PROPHECIES[2].title)), "a rank, too"); ok(all.find("Eve   hi {x}") < all.find("Serpent"), "the newest on top")
	f.pick(3); await frames(10); all = shown.call(); ok("Eve   hi {x}" in all and not "Serpent" in all, "only the chat"); f.pick(2); await frames(10); all = shown.call(); ok("Serpent" in all and all.any(func(t): return "Pison" in t) and not "Eve   hi {x}" in all and not "Research complete: Streams" in all, "only dangers"); f.pick(1); await frames(10); all = shown.call(); ok("Research complete: Streams" in all and not "Serpent" in all, "only news"); f.pick(0); await frames(10)
	var go: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Show"); ok(go.size() == 1, "one of them has a place: %d" % go.size()); go[0].pressed.emit(); await frames(2); ok(h.win == null and h.goal() == [spot, "Serpent"], "the mark leads there: %s" % [h.goal()])
	h.open("tidings"); await frames(10); go = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Stop"); ok(go.size() == 1, "and can be sent away"); go[0].pressed.emit(); await frames(1); ok(f.goal().is_empty(), "gone"); h.close(); await frames(1)
	var pins = w.feature("pins"); pins.rows = [[1, Vector2(300, 0), "Sapphire", "dig", false, "Eve", false], [2, Vector2(0, 300), "Well", "dig", false, "Eve", false]]; pins.follow = 1; f.lead(spot, "Serpent"); ok(h.goal() == [spot, "Serpent"], "before a pin you followed: %s" % [h.goal()]); pins.follow = 2; ok(h.goal().size() > 1 and h.goal()[0] == Vector2(0, 300), "but not before one you choose now: %s" % [h.goal()]); pins.follow = 0; pins.rows = []
	f.lead(spot, "Serpent"); w.player.pos = w.terrain.at(spot + Vector2(3, 0)); f.step(0.1); ok(f.goal().is_empty(), "or when you are there"); for i in 400: f.put("News %d" % i, "info")
	h.open("tidings"); ok(h.cur.jobs.size() == 1, "many lines come bit by bit"); for i in 900: if h.cur.jobs: await frames(1)   # so much a picture as there is time for
	ok(h.win.find_children("*", "Label", true, false).size() > 550, "until all are there"); h.close(); await frames(1)
	ok(f.lines.size() == Tidings.MOST and f.lines[-1].text == "News 399", "only so many are kept: %d, %s" % [f.lines.size(), f.lines[-1]])
	h.on_message("toast", ["Serpent {jump}", "info", "nowhere"]); ok(f.lines[-1].at == Vector2.INF and not "{" in f.lines[-1].text, "a strange place is none, and keys are named"); var e := InputEventKey.new(); e.physical_keycode = KEY_F3; e.pressed = true; h._unhandled_input(e); ok(h.tab == "tidings" and h.win != null, "a key opens it"); h.close(); await frames(1); leave(w)
	w = world(); await frames(2); ok(w.feature("tidings").lines.size() == Tidings.MOST, "the same garden again: still there"); leave(w); Tidings.lines.clear()
## A minute before a whirlwind the clock says so, the wind rises and turns, and what sings falls silent.
func test_storm_seen() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var h = w.hud; s.storm_t = 1e9; s.clock = 0.4; w.on_message("state", s.views.slow_state()); h._state(); ok(not "Storm" in h.clock.text and w.omen == 0.0 and w.figs.turned == 0.0, "a calm day: %s" % h.clock.text); await seconds(1.0); ok(w.sky.storm < 0.01 and w.birdsong() > 0.5, "birds sing: %.2f" % w.birdsong())
	s.storm_t = 42.0; w.on_message("state", s.views.slow_state()); h._state(); ok(h.clock.text.begins_with("Storm 0:4") and h.clock.text.length() < 12, "in place of the time, where no room is for both: %s" % h.clock.text); await seconds(8.0); ok(w.omen > 0.9 and w.sky.storm > 0.05 and w.sky.storm < 0.2 and absf(w.figs.turned) > 1.0, "the wind rises and turns: %.2f, %.2f" % [w.sky.storm, w.figs.turned]); ok(w.birdsong() < 0.05, "and no bird sings: %.2f" % w.birdsong()); ok(s.storm == 0.0, "nothing of it is a storm yet")
	s.storming = true; s.storm = 1.0; s.storm_t = 100.0; w.on_message("state", s.views.slow_state()); h._state(); ok(h.clock.text.begins_with("Storm   "), "then it says: %s" % h.clock.text); s.storming = false; s.storm = 0.0; s.storm_t = 1e9; w.on_message("state", s.views.slow_state()); await seconds(12.0); ok(w.birdsong() > 0.4 and absf(w.figs.turned) < 0.2, "and after it they sing again: %.2f" % w.birdsong())
	s.clock = 0.0; w.on_message("state", s.views.slow_state()); await seconds(0.3); ok(w.birdsong() < 0.01, "not at night"); leave(w)
## Laid out from what came out at the host it would be rounded a second time, and be a grain less.
func test_same_manna() -> void:
	var w := world(true); await frames(2); var again := 0
	for i in 8:
		var s := Sim.new(778610 + i * 7, i % 2, 1 + i % 3, "summer" if i % 2 else ""); s.join(1, "Eve"); if i > 3: s.request(1, "rule", ["manna", "less" if i % 2 else "more"])
		var d := s.views.welcome(1); d.you = 1; var f := World.field(d, s.terrain); ok(f.reserve == s.spice.reserve or i > 3 and roundi(f.reserve) == roundi(s.spice.reserve), "garden %d: %.4f, %.4f" % [i, f.reserve, s.spice.reserve]); var twice := SpiceField.new(s.terrain, s.spice.reserve, []); again += int(twice.reserve != s.spice.reserve); s.forget()
	print("  laid out twice: %d of 8 differ" % again); leave(w)
## Whoever hears nothing reads which sound warns them, and from where.
func test_captions() -> void:
	var w := world(); await frames(3); var f: Captions = w.feature("captions"); var p := w.player; p.yaw = 0.0; var read := func() -> Array: return f.rows.filter(func(r): return r.visible).map(func(r): return r.get_meta("say"))
	Settings.v.captions = false; Sfx.play("wormsign", p.pos + Vector3(30, 0, 0)); f.step(0.1); ok(read.call().is_empty() and f.said.is_empty(), "off, it is silent")
	Settings.v.captions = true; for q in [["wormsign", 30, 0], ["raven", 0, -20], ["click", 5, 5]]: Sfx.play(q[0], p.pos + Vector3(q[1], 0, q[2]))
	Sfx.play("horn")
	f.step(0.1); ok(read.call() == [Sfx.CAPTIONS.horn, Sfx.CAPTIONS.raven, Sfx.CAPTIONS.wormsign], "only what warns, the newest on top: %s" % [read.call()])
	ok(absf(f.way(f.said[2]) - PI * 0.5) < 0.1 and absf(f.way(f.said[1])) < 0.1 and is_nan(f.way(f.said[0])), "to the right, ahead, everywhere"); p.yaw = PI * 0.5; ok(absf(absf(f.way(f.said[2])) - PI) < 0.1, "behind, once you turn: %.2f" % f.way(f.said[2]))
	Sfx.play("wormsign", p.pos + Vector3(0, 0, 30)); f.step(0.1); ok(f.said.size() == 3 and f.said[0].text == Sfx.CAPTIONS.wormsign, "the same again moves up, it is not told twice")
	Sfx.play("drum", p.pos); f.step(0.1); ok(read.call().size() == 3 and f.said.size() == 3, "never more than three"); Sfx.play("lion", p.pos + Vector3(900, 0, 0)); f.step(0.1); ok(f.said[0].text != Sfx.CAPTIONS.lion, "too far to be heard")
	f.step(9.0); ok(read.call().is_empty(), "they go by"); for k: String in Sfx.CAPTIONS: ok(k in ["wings"] or FileAccess.file_exists("res://assets/audio/%s.ogg.import" % k) or FileAccess.file_exists("res://assets/audio/%s1.ogg.import" % k), "a sound: " + k)
	Settings.v.captions = false; leave(w)
## Nearly beside the eye a place lands thousands of pixels away. Shapes cannot be drawn there, and twelve that nobody sees would leave none for those in the picture.
func test_signs_in_view() -> void:
	var w := world(true); await frames(3); var h = w.hud; var cam: Camera3D = w.player.cam; var b: Factory.B = null; for q: Factory.B in w.fac.all.values(): if q.data.has("xf"): b = q
	ok(b != null, "something stands there"); w.stuck = {b.id: 1}; w.player.camera_owned = true; var at: Vector3 = b.data.xf.origin + Vector3.UP * (Data.TOP.get(b.type, 2.0) + 1.0); var from := at + Vector3(0, 0, 20)
	cam.look_at_from_position(from, at); ok(h.signs().size() == 1, "in the picture: %s" % [h.signs()])
	cam.look_at_from_position(from, from + Vector3(20, 0, -0.5)); var far: Vector2 = cam.unproject_position(at); ok(not cam.is_position_behind(at) and far.length() > 5000.0 and h.signs().is_empty(), "far beside it: %s, %s" % [far, h.signs()]); leave(w)
## Whoever drives is offered the autopilot once it is known, and one on autopilot that stands still says why above itself.
func test_autopilot_told() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var h := s.spawn("harvester", Vector2(30, 60)); h.maxhp = 600.0; h.hp = 600.0; s.techs.erase("autopilot"); w.on_message("state", s.views.slow_state())
	var marks := func(state: String) -> Array: h.state = state; w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1); return w.hud._marks().map(func(m): return m[1])
	marks.call("idle"); w.player.vehicle = h.id; w.hud._hint(); ok(not w.hud.hint.text.contains("autopilot"), "not before it is researched"); s.techs.autopilot = true; w.on_message("state", s.views.slow_state()); w.hud._hint(); ok(w.hud.hint.text.contains("{auto} autopilot"), "then it is: %s" % w.hud.hint.text); w.player.vehicle = 0
	h.auto = true; ok("No manna left on your fields" in marks.call("idle"), "nothing to dig"); ok("Needs a harvester pad" in marks.call("wait"), "nowhere to go"); w.fac.add("pad", Vector2i(-6, 34), 0); ok("No room to unload" in marks.call("wait"), "all is full"); ok(marks.call("dig") == marks.call("home"), "and nothing while it works"); leave(w)

## Whoever opens a world under a name the garden remembers hears of the deed, after the world itself.
func test_deed_heard() -> void:
	var was: String = Net.my_name; var got := []; var hear := func(m: String, d: Variant): if m in ["welcome", "ach"]: got.append(m if m == "welcome" else d)
	Net.my_name = "Ruth"; Net.message.connect(hear); ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); ok(got == ["welcome", "egg_name"], "in this order: %s" % [got])
	Net.message.disconnect(hear); Net.stop(false); Net.my_name = was
## Alone, the menu makes the world wait, and says so. What is only read out of it does too. With others it never waits.
func test_pause_word() -> void:
	var w := world(); var h: Node = w.hud; var said := func(item: String) -> bool: return h.win.find_children("*", "Label", true, false).any(func(label_): return label_.text == item)
	var still := func() -> bool: return Net.halt and get_tree().paused
	h.open("pause"); ok(said.call("Paused") and still.call(), "it stands still"); var t: float = Net.sim.time; await frames(20); ok(Net.sim.time == t and h.win.is_visible_in_tree(), "for as long as it is open")
	for q in ["settings", "pause", "crew", "invite", "rules", "journal", "problem"] + h.READS: h.open(q); await frames(2); ok(still.call(), q + ": still")
	h.close(); ok(not Net.halt and not get_tree().paused, "goes on"); await frames(20); ok(Net.sim.time > t, "time too")
	for q in h.READS + ["map", "build", "stores"]: h.open(q); ok(not Net.halt, q + " by its key: goes on"); h.close()
	var l := Loading.new(); Loading.now = l; h.open("pause"); await frames(2); ok(not Net.halt, "a world being made is not held up"); l.free(); await frames(2); ok(still.call() and said.call("Paused"), "once it stands it is"); h.close(); await frames(2); ok(not Net.halt, "closed")
	h.open("pause"); h.open("map"); ok(not Net.halt, "a window to act in lets it go on"); h.close(); h.pad_lost(); ok(said.call("Paused") and still.call(), "no controller"); h.close(); ok(not Net.halt, "and goes on")
	h.open("pause"); h.open("invite"); Net.online = true; await frames(2); ok(not Net.halt and not get_tree().paused, "opened to others, it goes on"); h.close(); h.open("pause"); ok(said.call("Menu") and not said.call("Paused") and not Net.halt, "and the menu no longer stops it"); h.close(); h.pad_lost(); ok(not Net.halt, "nor does a lost controller"); Net.online = false; h.close(); leave(w)
## Why a thing cannot go where you aim stands on a plate under the crosshair, and no longer in the line of keys.
func test_why_plate() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var put: Callable = h[5]; var hud = w.hud
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); p.builder.set_build("smelter")
	for i in 12: var d := w.terrain.at(smelter.center()) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)   # at the ground below it, which is where the ghost goes
	await frames(3); var mid: Vector2 = hud.main.size * 0.5
	ok(p.builder.why != "" and hud.no_plate.is_visible_in_tree() and hud.no_l.text == p.builder.why, "it says why: %s, %s" % [p.builder.why, hud.no_l.text]); ok(hud.no_plate.position.y > mid.y and absf(hud.no_plate.position.x + hud.no_plate.size.x * 0.5 - mid.x) < 2.0, "just under the crosshair: %s" % hud.no_plate.position)
	hud._hint(); ok(not hud.hint.text.contains(p.builder.why) and hud.hint.text.ends_with(Data.BUILDINGS.smelter.name), "the keys name the building only: %s" % hud.hint.text)
	var why := p.builder.why; p.set_physics_process(false); p.set_process(false); p.builder.why = ""; hud._no(0.1); ok(hud.no_plate.visible and hud.no_l.text == why, "it stays a moment"); hud._no(0.1); ok(not hud.no_plate.visible, "and goes with the reason")
	p.builder.why = why; hud._no(0.0); hud.command("bare"); hud.command("bare"); ok(hud.no_plate.visible and not hud.no_plate.is_visible_in_tree(), "F1 hides it with all else"); hud.command("bare")
	p.builder.set_build(""); hud._no(0.0); ok(not hud.no_plate.visible, "nothing in hand, nothing said"); leave(w)
