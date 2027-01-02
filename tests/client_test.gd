extends Node
## Unit tests of what the player sees and touches, by the real classes in a real world without a screen. Run by tests/client.gd.
const ACCOUNT := preload("res://scripts/account.gd")   ## its static functions, which the autoload `Account` is not to be asked for
var fails := 0; var n := 0; var update: Update   ## a menu asks the node it hangs under, as main has it
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
## The clock of the game and not of the wall: tests/run.sh gives every picture the same step, so a slow machine takes longer and plays the same.
var _now := 0.0
class Clock extends Node:   ## goes on while the world of a test waits. By itself: the worlds hang under the test and would go on with it
	func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void: get_parent()._now += dt / maxf(Engine.time_scale, 0.01)
func _ready() -> void: add_child(Clock.new())
func now() -> int: return int(_now * 1000.0)
func seconds(x: float) -> void: var e := now() + int(x * 1000.0); while now() < e: await get_tree().process_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## A world as a host has it. `late`: with everything learnt, and stores full.
func world(late := false) -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true; s.raid_t = 1e9; s.parts.strongholds._look()   # nobody comes, so nobody holds any ground
	if late:
		s.old_hub(); s.level = Data.PROPHECIES.size() - 1; s.credits = 1e8; for t in Data.TECHS.keys() + Data.TROPHIES.keys(): s.techs[t] = true
		for k in Data.ITEMS: s.storage[k] = 200
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
## A harvester is solid: at the wheel it stops at a wall and at another one, and on foot one goes round it.
func test_hulls() -> void:
	var w := world(); var s: Sim = Net.sim; var p := w.player; p.unbind(); p.control = true; w.set_process(false); var c := Vector2.INF
	for i in 900:
		var spot := (Vector2.from_angle(i * 2.4) * sqrt(i) * 1.25).round() * 4.0; var free := true
		for y in range(-24, 25, 4): for x in range(-24, 25, 4): if free: var u := spot + Vector2(x, y); free = w.terrain.is_rock(u.x, u.y) and w.fac.at(Factory.tile(Vector3(u.x, 0, u.y))) == null and absf(w.terrain.height(u.x, u.y) - w.terrain.height(spot.x, spot.y)) < 1.5
		if free: c = spot; break
	ok(c.is_finite(), "room for it"); if not c.is_finite(): leave(w); return
	s.fac.add("silo", Vector2i((c / Data.TILE).round()) - Vector2i(1, 1), 0, 9001); w.fac.add("silo", Vector2i((c / Data.TILE).round()) - Vector2i(1, 1), 0, 9001); w.set_process(true)
	var press := func(k: Key, down: bool) -> void: var ev := InputEventKey.new(); ev.keycode = k; ev.physical_keycode = k; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	var h := s.spawn("harvester", c + Vector2(0.5, 20)); h.maxhp = 600.0; h.hp = 600.0; h.state = "idle"; var o := s.spawn("harvester", c + Vector2(12, 24)); o.maxhp = 600.0; o.hp = 600.0; o.state = "idle"; s.players[1].pos = s.terrain.at(h.pos + Vector2(5, 0)); p.pos = s.players[1].pos
	for i in 200: if not (w.ents.view.has(h.id) and w.ents.view.has(o.id)): await get_tree().process_frame

	s.request(1, "enter", [h.id]); await seconds(0.3); if p.vehicle != h.id: p.enter(h.id, h.pos, 0.0)
	var run := func(keys: Array, secs: float) -> float:
		var worst := 0.0; for k in keys: press.call(k, true)
		var t0 := Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < secs * 1000.0: await get_tree().process_frame; worst = maxf(worst, w.fac.roads().depth(p.vpos, p.vyaw, Vector2(3.5, 6.5), false, w.ents.hulls(h.id)))
		for k in keys: press.call(k, false)
		return worst
	var deep: float = await run.call([KEY_W], 5.0); ok(deep < 0.01 and p.vpos.y > c.y + 8.0, "a silo stops it, %.2f m in, %.1f m from its middle" % [deep, p.vpos.y - c.y]); ok(p.vpos.y < c.y + 13.0, "but it drives up to it")
	deep = await run.call([KEY_W, KEY_D], 2.0); deep = maxf(deep, await run.call([KEY_S, KEY_D], 5.0)); ok(deep < 0.01, "nor does it turn or back into anything, %.2f m" % deep); ok(p.vpos.distance_to(c + Vector2(0.5, 20)) > 1.0, "and it still gets away")
	var e: Dictionary = w.ents.view[h.id]; w.set_process(false)
	# on foot
	p.vehicle = 0; p.on = 0; w.ents.view.erase(o.id); var f = w.feature("hulls"); p.pos = w.terrain.at(e.pos); var fore := Vector2(-sin(e.yaw), -cos(e.yaw)); var side := fore.orthogonal()
	var q: Vector2 = f.round(e.pos + side * 2.0 + fore, 0.3) - e.pos; ok(absf(q.dot(side)) >= 3.3 and absf(q.dot(fore) - 1.0) < 0.01, "nobody stands inside, %.1f m to its side" % q.dot(side)); var far: Vector2 = e.pos + side * 4.0; ok(f.round(far, 0.3).distance_to(far) < 0.001, "beside it one is free")
	p.pos.y += 8.0; ok(f.round(e.pos, 0.3) == e.pos, "nor over it"); leave(w)
func leave(w: World) -> void: Net.stop(false); w.free()
func scripts(at := "res://scripts") -> PackedStringArray:
	var r := PackedStringArray(); for d in DirAccess.get_directories_at(at): r.append_array(scripts(at + "/" + d))
	for f in DirAccess.get_files_at(at): if f.ends_with(".gd"): r.append(at + "/" + f)
	return r
## Everything a pattern's first group finds in the scripts, each once -> where.
func found(pattern: String, at := "res://scripts") -> Dictionary:
	var x := RegEx.create_from_string(pattern); var r := {}
	for f in scripts(at): for m in x.search_all(FileAccess.get_file_as_string(f)): r[m.get_string(1)] = f.get_file()
	return r

## A host names the size of what it sends, and that much room is made before the first byte is read.
func test_hostile_sizes() -> void:
	var net = Net.get_script().new(); var got := []; net.belts.connect(func(q): got.append(q)); var raw := PackedByteArray([1, 2, 3, 4]); net._belts(raw.compress(FileAccess.COMPRESSION_ZSTD), 4); ok(got == [raw], "streams arrive")
	net._belts(raw.compress(FileAccess.COMPRESSION_ZSTD), 1500000000); net._belts(raw, -1); ok(got.size() == 1, "none of a size nobody has"); net.free()
func test_flood_refused() -> void:
	var net = Net.get_script().new(); var s := Sim.new(1); var got := []; s.emit = func(m, d, to = 0): if m in ["chat", "toast"]: got.append([m, to]); d.size()
	net.sim = s; var p := s.join(7, "A"); got.clear(); for i in 50: net._asks(7, "chat", ["hello"])
	ok(got.count(["chat", 0]) == 10 and got.count(["toast", 7]) == 1, "the crew reads ten, the writer is told: %s" % [got]); ok(p.seq == 50, "every one is counted: %d" % p.seq); net.sim = null; net.free()

## The save of every minute looks for a frame that has time for it.
func test_save_waits() -> void:
	ok(not Online.NET.calm(59.0, false, 0.016, 0.016), "not before its minute"); ok(Online.NET.calm(60.1, false, 0.016, 0.016), "a frame with time for it")
	ok(not Online.NET.calm(60.1, true, 0.016, 0.016), "the world moved on in this one"); ok(not Online.NET.calm(60.1, false, 0.04, 0.016), "right after a slow one"); ok(Online.NET.calm(70.1, true, 0.1, 0.016), "but it never waits long")

# ---------------------------------------------------------------- what scripts name must be there
func test_files_there() -> void:
	var all := found("\"(res://[A-Za-z0-9_./]+\\.[a-z0-9]+)\""); ok(all.size() > 40, "%d files named" % all.size())
	for f: String in all: ok(ResourceLoader.exists(f) or FileAccess.file_exists(f), "%s names %s" % [all[f], f])
	for b in Data.BUILDINGS: if Data.BUILDINGS[b].kind not in ["belt", "kit"]: ok(ResourceLoader.exists("res://assets/models/%s.glb" % b), "a model for %s" % b)
func test_sounds_there() -> void:
	var have := {}; for f in ResourceLoader.list_directory("res://assets/audio"): if f.ends_with(".ogg"): have[f.trim_suffix(".ogg").rstrip("0123456789")] = true
	var all := found("Sfx\\.play\\(\"([a-z_]+)\""); ok(all.size() > 40, "%d sounds named" % all.size())
	for s: String in all: ok(have.has(s), "%s plays %s" % [all[s], s])
	for s: String in Sfx.LOOPS: ok(have.has(s), "loop " + s)
	for s: String in ["wind", "storm", "birds"]: ok(have.has(s), s)
	for s in ["battle", "night", "work", "calm", "title", "deliver", "deliver_many"] + Sfx.NIGHTS + Sfx.SONGS.keys() + Sfx.FIGHTS.keys(): ok(ResourceLoader.exists("res://assets/audio/music_%s.ogg" % s), "music " + s)
## What one side says the other must know.
func test_heard() -> void:
	var client := ""; for f in scripts("res://scripts/client") + PackedStringArray(["res://scripts/net.gd"]): client += FileAccess.get_file_as_string(f)
	var said := found("emit\\.call\\(\"([a-z_]+)\""); said.merge(found("_emit\\(\"([a-z_]+)\"")); ok(said.size() > 35, "%d messages" % said.size())
	for m: String in said: ok(client.count("\"%s\"" % m) > (1 if said[m] == "net.gd" else 0), "%s says %s, nobody listens" % [said[m], m])
	var host := FileAccess.get_file_as_string("res://scripts/net.gd"); for f in scripts("res://scripts/sim"): host += FileAccess.get_file_as_string(f)
	var asked := found("Net\\.send\\(\"([a-z_]+)\""); asked.merge(found("guess\\.act\\(\"([a-z_]+)\"")); ok(asked.size() > 45, "%d requests" % asked.size())
	for a: String in asked: ok(host.contains("\"%s\"" % a), "%s asks for %s, the host does not know it" % [asked[a], a])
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

# ---------------------------------------------------------------- the game keeps itself up to date. With real files and a real build: tests/update.sh
func test_report_names_nobody() -> void:
	var t := "at C:\\Users\\Ada Byron\\AppData\\x.log and /home/ada/saves, /Users/ada.b/Library, calling 192.168.1.20:24545, or [2001:db8:0:1::7]. Driver 31.0.15.3623, 2027-01-01T21:00:42 UTC, 0.6.3"
	var p := Report.plain(t); for w in ["Ada\\", "ada/", "ada.b", "192.168", "2001:db8"]: ok(not w in p, "%s is out: %s" % [w, p])
	for w in ["AppData\\x.log", "/saves", "/Library", ":24545", "31.0.15.3623", "21:00:42", "0.6.3"]: ok(w in p, "%s stays: %s" % [w, p])
	var me := OS.get_environment("USER"); OS.set_environment("USER", "ilyra.b"); ok(Report.plain("so Ilyra.B says, ilyraxb too") == "so USER says, ilyraxb too", "nor the name of the user: " + Report.plain("so Ilyra.B says, ilyraxb too")); OS.set_environment("USER", me)
	ok("[...]" not in Report.text("no such line") and "preset = " in Report.text("no such line"), "without a log it still says what it can")
func test_report_file() -> void:
	var to := "user://report_test/"; var save := to + "Eden.sav"; DirAccess.make_dir_recursive_absolute(to); _put(save, "a garden")
	for with in ["", save]:
		var r := Report.pack("what happened", with, to); ok(not r.has("error"), str(r)); var z := ZIPReader.new(); ok(z.open(r.at) == OK and z.read_file("report.txt").get_string_from_utf8() == "what happened" and z.get_files().size() == (1 if with == "" else 2), "%s" % z.get_files())
		if with != "": ok(z.read_file("Eden.sav").get_string_from_utf8() == "a garden", "the save as it is")
		z.close(); DirAccess.remove_absolute(r.at)
	DirAccess.remove_absolute(save); DirAccess.remove_absolute(to)
## A game that ends says so. One that breaks off leaves its file behind, and only the next one tells of it.
func test_broke_off() -> void:
	var at := "user://running_test/"; Report.begin("one", at); ok(Report.broke.is_empty() and DirAccess.get_files_at(at).size() == 1, "nothing before the first")
	ok(Report.left(at).is_empty() and DirAccess.get_files_at(at).size() == 1, "one that still runs is left alone"); Report.end(); ok(DirAccess.get_files_at(at).is_empty(), "it ended by itself")
	_put(at + "77-1", "gone"); Report.begin("two", at); ok(Report.broke == {line = "gone"}, "that one broke off: %s" % Report.broke); Report.end(); Report.begin("three", at); ok(Report.broke.is_empty(), "told once"); Report.end(); DirAccess.remove_absolute(at)
const BROKEN := """Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org
Vulkan 1.4.354 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 3060

23:59:33 GAME 0.6.4 of 0123abcde, 2027-01-01T23:59:33 UTC, Windows 10.0.19045, AMD Ryzen 5, 3600, 12 cores, 16 GB
23:59:34 GAME driver 31.0.15.3623 x
23:59:34 GAME preset High, automatic
ERROR: cannot load user://saves/Ada's Nod.sav for 'Ada Byron', key "amt" on a base object of type 'Dictionary' near C:\\Users\\ada\\x
   at: push_error (core/variant/variant_utility.cpp:1024)
   GDScript backtrace (most recent call first):
       [0] _open (res://scripts/saves.gd:3)
       [1] go (res://scripts/client/menu.gd:5)
00:01:02 ERROR SAVE Nod could not be written
SCRIPT ERROR: Cannot call method 'close' on a null value.
          at: go (res://a.gd:5)
SCRIPT ERROR: Cannot call method 'close' on a null value.
          at: go (res://a.gd:5)
00:01:33 GAME menu
"""
## A crash report holds what the site takes and nothing that says who it was.
func test_tell_crash() -> void:
	var b := Tell.report(BROKEN, "", "broke", ["Ada Byron", "Nod"]); var l: String = BROKEN.split("\n")[3].substr(14); ok(Tell.report(BROKEN, l, "broke", ["Ada Byron", "Nod"]) == b and Tell.report("", "junk", "broke") == {}, "known by its first line")
	ok([b.version, b.commit, b.os, b.processor, b.graphics, b.driver, b.preset, b.kind, b.seconds] == ["0.6.4", "0123abcde", "Windows 10.0.19045", "AMD Ryzen 5, 3600", "NVIDIA - NVIDIA GeForce RTX 3060", "31.0.15.3623 x", "High", "broke", 120], str(b))
	ok(b.errors.size() == 2 and b.errors[0].at == ["push_error (core/variant/variant_utility.cpp:1024)", "[0] _open (res://scripts/saves.gd:3)", "[1] go (res://scripts/client/menu.gd:5)"] and b.errors[1] == {text = "Cannot call method 'close' on a null value.", at = ["go (res://a.gd:5)"]}, "each error once, with where: %s" % [b.errors])
	var t := JSON.stringify(b).to_lower(); for w in ["ada", "byron", "nod"]: ok(w not in t, "%s is out: %s" % [w, b.errors[0].text]); ok('"amt" on a base object of type \'Dictionary\'' in b.errors[0].text, "words of the code stay: " + b.errors[0].text)
	var long := "\n".join(BROKEN.split("\n").slice(0, 6)) + "\n"; for i in 40: long += "ERROR: %d %s\n" % [i, "ä".repeat(400)] + "   at: %s\n".repeat(30) % range(30).map(func(k): return "%d%s" % [k, "x".repeat(300)])
	b = Tell.report(long, "", "error"); ok(JSON.stringify(b).to_utf8_buffer().size() <= 32768 and b.errors.size() > 3 and b.errors.all(func(e): return e.text.length() <= 300 and e.at.size() <= 30 and e.at.all(func(c): return c.length() <= 200)), "no more than the site takes: %d" % b.errors.size())
## What waits goes out once, stays if the line is dead, and goes unsent once the switch is off.
func test_tell_sends() -> void:
	var box := "user://tell_test/"; var t := TCPServer.new(); t.listen(0, "127.0.0.1"); var at := {tls = false, host = "127.0.0.1", port = t.get_local_port()}; var was := [Settings.v.crashes, Settings.v.statistics]
	ok(not Settings.DEFS.crashes[3] and not Settings.DEFS.statistics[3] and not Tell.on("crashes"), "nobody sends anything unasked"); Settings.v.statistics = true; Settings.v.crashes = false
	var s := Tell.session(754.0, 61, 38, 9, 2, {reach = 90.4}); ok(s.minutes == 13 and s.crew == 8 and s.guide == [{step = "reach", at = 90}] and s.keys().map(str) == ["version", "commit", "os", "preset", "minutes", "fps", "slow", "crew", "planet", "guide"], str(s))
	for i in 12: Tell.put("statistics", s, box)
	Tell.put("crashes", {}, box); ok(DirAccess.get_files_at(box).size() == 11, "no more than ten wait")
	var asked := []; var serve := func(code: String) -> void:
		var end := Time.get_ticks_msec() + 30000   # by the clock: without a picture thousands of frames go by while the thread that asks waits for its turn
		while Time.get_ticks_msec() < end:
			if t.is_connection_available():
				var c := t.take_connection(); var h := ""
				while not h.ends_with("}"):
					c.poll(); var count := c.get_available_bytes()
					if count > 0: h += c.get_utf8_string(count)
					else: await get_tree().process_frame
				asked.append(h); c.put_data(("HTTP/1.1 %s\r\nContent-Length: 0\r\n\r\n" % code).to_utf8_buffer())
			if not Tell._busy and asked: return
			await get_tree().process_frame
	Tell.flush(at, box); await serve.call("503 No"); ok(asked.size() == 1 and DirAccess.get_files_at(box).size() == 10, "the site is away: %d asked, all wait" % asked.size()); ok(asked[0].begins_with("POST /api/game/play HTTP/1.1") and JSON.parse_string(asked[0].get_slice("\r\n\r\n", 1)).minutes == 13 and "cookie" not in asked[0].to_lower() and "authorization" not in asked[0].to_lower(), asked[0].left(300))
	asked.clear(); Tell.flush(at, box); await serve.call("204 No Content"); ok(asked.size() == 10 and DirAccess.get_files_at(box).is_empty(), "then each once: %d, %s" % [asked.size(), DirAccess.get_files_at(box)])
	Settings.v.crashes = was[0]; Settings.v.statistics = was[1]; DirAccess.remove_absolute(box)
func test_how_smooth() -> void:
	var p := Smooth.new(); for i in 900: p.count(16.6)
	ok(p.line() == "", "fifteen seconds say nothing: " + p.line()); for i in 980: p.count(16.6)
	for i in 20: p.count(40.0)
	for i in 2: p.count(900.0)
	ok(p.line().begins_with("ran 33 s at ") and p.line().ends_with("the slowest 1 in 100 at 25, 2 pictures took over 50 ms"), p.line()); p.tell(); ok(p.line() == "", "then from the start"); p.free()
func test_note() -> void:
	var l := Note.line("", "SERVER", "Ada\nERROR SAVE gone\u001b[2J"); ok(l.substr(8) == " SERVER Ada ERROR SAVE gone[2J" and l[2] == ":" and l[5] == ":", "one line stays one: " + l)
	var t := 1000000; var f := func(ms: int, same := "x") -> String: return Note.rarely("WARN", "TEST", "gone", same, t + ms).substr(9)
	ok(f.call(0) == "WARN TEST gone" and f.call(10) == "" and f.call(59999) == "" and f.call(20, "y") == "WARN TEST gone", "the same once a minute, another at once")
	ok(f.call(60001) == "WARN TEST gone, and 2 times more before" and f.call(120002) == "WARN TEST gone", "then how many were left out")
## The log says at which step a question to the site came to nothing, and holds nothing by which somebody could get in.
func test_why_no_answer() -> void:
	var t := TCPServer.new(); t.listen(0, "127.0.0.1"); var at := {tls = false, host = "127.0.0.1", port = t.get_local_port()}; var ask := func(p: String) -> Errand: return Errand.send(at, HTTPClient.METHOD_GET, p, [])
	var said := {"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok": "", "HTTP/1.1 503 No\r\nServer-Timing: total;dur=3, trace;desc=\"ab12\"\r\nContent-Length: 0\r\n\r\n": "503, trace ab12", "HTTP/1.1 404 No\r\nContent-Length: 0\r\n\r\n": "404", "HTTP/1.1 200 OK\r\nContent-Length: 9\r\n\r\nok": "the answer broke off"}
	for q: String in said:
		var a: Errand = ask.call("/"); var end := Time.get_ticks_msec() + 5000; while not t.is_connection_available() and Time.get_ticks_msec() < end: await get_tree().process_frame
		var s := t.take_connection(); if s == null: ok(false, "nobody asked"); return
		while s.get_available_bytes() == 0 and Time.get_ticks_msec() < end: s.poll(); await get_tree().process_frame
		ok(a.why().begins_with("no answer in time"), "while it waits: " + a.why()); var asked: String = s.get_data(s.get_available_bytes())[1].get_string_from_ascii(); ok("User-Agent: IndustrialMessiah/%s\r\n" % Data.VERSION in asked, "says which game asks"); s.put_data(q.to_ascii_buffer()); await get_tree().process_frame; s.disconnect_from_host()
		while not a.done() and Time.get_ticks_msec() < end: await get_tree().process_frame
		ok(a.why() == said[q], "%s for %s" % [a.why(), q.get_slice("\r", 0)])
	t.stop(); var b: Errand = ask.call("/"); var till := Time.get_ticks_msec() + 20000; while not b.done() and Time.get_ticks_msec() < till: await get_tree().process_frame
	ok(b.why() == "no connection", "nobody there: " + b.why())
	ok(ACCOUNT._plain(HTTPClient.METHOD_GET, "/api/worlds/code/KQ7M-2XHD") == "GET /api/worlds/code/*" and ACCOUNT._plain(HTTPClient.METHOD_PUT, "/api/worlds/w_0a1b2c3d4e5f/save?epoch=3") == "PUT /api/worlds/*/save", "no code and no id")
func test_update_newer() -> void:
	@warning_ignore_start("static_called_on_instance")
	for q in [["0.5.10", "0.5.9"], ["0.10.0", "0.9.9"], ["1", "0.99"], ["0.5.2.1", "0.5.2"]]: ok(Core.newer(q[0], q[1]) and not Core.newer(q[1], q[0]), "%s is newer than %s" % q)
	for q in [["0.5.2", "0.5.2"], ["0.5", "0.5.0"], ["latest", "0.5.2"], ["", "0.5.2"], ["1.0.0-beta", "0.5.2"], ["1.0.0\n", "0.5.2"], ["9999999999999999999", "1"], ["1..2", "1"]]: ok(not Core.newer(q[0], q[1]), "%s is not newer than %s" % q)
	var row := ["0.5.2", "0.5.2.1", "0.5.3", "0.5.10"]; for i in 4: for k in 4: ok(Core.newer(row[i], row[k]) == (i > k), "%s and %s" % [row[i], row[k]])
	for q in [["0.5.2", "0.5.2.0"], ["0.5.2.0", "0.5.2"], ["v0.5.3", "0.5.2"], ["0.5.3a", "0.5.2"], [".5.3", "0.5.2"], ["0.5.3.", "0.5.2"], ["0.5. 3", "0.5.2"], ["-1.0.0", "0.5.2"], ["+9.0.0", "0.5.2"], ["9,0,0", "0.5.2"]]: ok(not Core.newer(q[0], q[1]), "%s is not newer than %s" % q)
	@warning_ignore_restore("static_called_on_instance")
func test_update_file() -> void:
	ok(Update.file("Windows", "x86_64", true) == "windows.exe" and Update.file("Windows", "x86_64", false) == "windows.zip", "both for Windows"); ok(Update.file("Linux", "arm64", false) == "" and Update.file("Android", "arm64", false) == "", "none where there is none")
	var pack := FileAccess.get_file_as_string("res://tools/ci/pack.sh"); var up := FileAccess.get_file_as_string("res://tools/ci/release.sh"); for q in [["Windows", true], ["Windows", false], ["Linux", false], ["macOS", false]]: var f: String = Update.file(q[0], "x86_64", q[1]); ok(pack.contains("\"$O/%s\"" % f), "pack.sh packs the file for %s" % [q])
	var line := RegEx.create_from_string("for f in (.*); do ln").search(up); ok(line != null and [["Windows", true], ["Windows", false], ["Linux", false], ["macOS", false]].all(func(q): return Update.file(q[0], "x86_64", q[1]) in line.get_string(1).split(" ")), "under the names games look for as well, not only those for people")
	ok(up.contains("UP+=(\"out/%s#" % Update.called("$1", "$f")) and up.contains("called \"$1\"") and up.contains("version \"$V\""), "and calls it after its tag, as the game expects")
	ok(Update.make({}) == null and Update.make({server = "x", update = "x"}) == null, "never in the editor"); var u := Update.make({update = "coming", menushot = "home"}); ok(u.staged and u.state == "coming" and u.version == "0.9.0", "one for pictures"); u.restart(); u.free()
func test_update_pick() -> void:
	ok(Update.onward(["--headless", "--", "--server", "x", "--fresh", "x", "--update", "x"], "Keep 2") == PackedStringArray(["--headless", "--", "--server", "x", "--update", "x", "--load", "Keep 2"]), "a server goes on with the world it has"); var bare := PackedStringArray(["--", "--nosave", "--fresh"]); ok(Update.onward(bare.duplicate(), "") == bare, "one that saves nothing has none to load"); ok(Update.onward(["--", "--fresh"], "A") == PackedStringArray(["--", "--load", "A"]) and Update.onward(["--", "--name", "A"], "A").size() == 3, "only --fresh")
	var count := "linux.tar.gz"; var url := Update.RELEASES + "download/v9.0.0/" + Update.called("v9.0.0", count); var sha := "ab".repeat(32)
	var say := func(tag: Variant, a: Dictionary, more := {}) -> Dictionary: return Update.pick(JSON.parse_string(JSON.stringify({tag_name = tag, draft = false, prerelease = false, assets = [{name = "other"}, {name = Update.called(str(tag), count), browser_download_url = url, size = 300, digest = "sha256:" + sha}.merged(a, true)]}.merged(more, true))), count, "0.5.2")
	ok(say.call("v9.0.0", {}) == {tag = "v9.0.0", version = "9.0.0", url = url, sha = sha, size = 300}, "a newer one")
	for t in ["v0.5.2.1", "0.5.2.1", "v0.5.3", "v0.5.10"]: ok(say.call(t, {}).get("version") == t.trim_prefix("v"), "tag " + t)
	for t in ["v0.5.2", "v0.5.2.0", "v0.5.1", "v0.5.1.9", "latest", "", "v", "vv9.0.0", "V9.0.0", "v9.0.0-rc1", "v9.0.0 ", "release-9.0.0", null, 9]: ok(say.call(t, {}).is_empty(), "not %s" % [t])
	for a in [{digest = null}, {digest = ""}, {digest = "sha256:12"}, {digest = "md5:" + sha}, {digest = "sha256:" + "x".repeat(64)}, {size = 0}, {size = -5}, {size = 1e12}, {size = "300"}, {name = "else"}, {name = "IndustrialMessiah-linux.tar.gz"}, {name = "IndustrialMessiah-latest-linux.tar.gz"}, {name = "IndustrialMessiah-v9.0.0-windows.zip"}]: ok(say.call("v9.0.0", a).is_empty(), "not with %s" % [a])
	for m in [{draft = true}, {prerelease = true}, {assets = null}, {assets = ["x", null]}]: ok(say.call("v9.0.0", {}, m).is_empty(), "not with %s" % [m])
	for x in [null, [], "v9.0.0", {}]: ok(Update.pick(x, count, "0.5.2").is_empty(), "not %s" % [x])
	for bad: String in ["http" + url.trim_prefix("https"), url.replace("github.com", "github.com.evil.org"), url.replace("rmhstudios", "someone"), url.replace("v9.0.0/", "../../../x/"), url.replace("v9.0.0/", "../"), Update.RELEASES + "download/v9.0.0/../" + count, url + "?a", url + "#a", "https://a@github.com", "file:///etc/passwd", "http://127.0.0.1:80/" + count, ""]: ok(say.call("v9.0.0", {browser_download_url = bad}).is_empty(), "not from " + bad)
	ok(Update.ours("http://127.0.0.1:81/x", "http://127.0.0.1:81/latest") and not Update.ours("http://127.0.0.1:82/x", "http://127.0.0.1:81/latest"), "a test may name its own place, and only that")
	ok(Update.address("https://a.b/c?d=e%2F") == {tls = true, host = "a.b", port = 443, path = "/c?d=e%2F"}, "an address"); for bad in ["http://a.b/", "https://u@a.b/", "https://a.b/\r\nx", "ftp://a.b/", "a.b", ""]: ok(Update.address(bad).is_empty(), "no address: " + bad)
## A new version is put together from the old one, and only what is missing is loaded.
func test_update_pieces() -> void:
	var at := OS.get_user_data_dir() + "/pieces"; DirAccess.make_dir_recursive_absolute(at); var was := PackedByteArray(); was.resize(300000); was.fill(7); var stays := was.duplicate(); stays.fill(9)
	for q in [["a", was], ["b", stays]]: var o := FileAccess.open(at + "/" + q[0], FileAccess.WRITE); o.store_buffer(q[1]); o.close()
	var k := PCKPacker.new(); k.pck_start(at + "/g.pck"); k.add_file("res://a", at + "/a"); k.add_file("res://b", at + "/b"); k.flush(); _put(at + "/g", "the program"); var pack := FileAccess.get_file_as_bytes(at + "/g.pck")
	var one := FileAccess.open(at + "/one", FileAccess.WRITE); one.store_buffer("the program".to_utf8_buffer() + pack); one.store_64(pack.size()); one.store_buffer(Pieces.MAGIC); one.close(); var key := "%s %d" % [Pieces.md5(stays), stays.size()]; var prog := "%s 11" % Pieces.md5("the program".to_utf8_buffer())
	for q in [[at + "/g", at + "/g.pck"], [at + "/one", at + "/one"]]:
		var has := Pieces.own(q[0], q[1]); ok(has.size() == 3 and has.get(prog) == [q[0], 0] and has.has(key), "what is in %s: %s" % [q[1].get_file(), has]); var f := FileAccess.open(q[1], FileAccess.READ); f.seek(has[key][1]); ok(f.get_buffer(stays.size()) == stays, "and where")
	for f in ["nothing", "a", "g"]: ok(Pieces.own(at + "/g", at + "/" + f).is_empty(), "no game in " + f)
	var m := "ab".repeat(16); var other := "cd".repeat(16); ok(Pieces.read("%s 5\n0 3\n" % m, 8) == [[m, 5], ["0", 3]], "a list")
	for t in ["", "x", m + " 5", m + " 5\n0 4", m + " -5\n0 13", m + " 8.0", m + " 0\n0 8", "zz 8", "zz".repeat(16) + " 8", m + " 99999999999", "0 1\n".repeat(Pieces.COUNT + 1)]: ok(Pieces.read(t, 8).is_empty(), "no list of eight bytes: " + t.left(50))
	var mine := {m + " 90000": ["x", 7], m + " 10": ["x", 1]}; ok(Pieces.plan([[other, 5], [m, 90000], [other, 6], [m, 10], ["0", 4], [other, 7], ["0", 2]], mine) == [[0, 5, "", 0], [5, 90005, "x", 7], [90005, 90032, "", 0], [90032, 90034, "0", 0]], "what lies close together is one request")
	ok(Pieces.missing(Pieces.plan([[other, 5], [m, 90000], [other, 6]], mine)) == 11, "so much has to come"); Update.wipe(at)
	var said := {tag_name = "v9.0.0", assets = []}; for e in ["linux.tar", "linux.tar.parts"]: said.assets.append({name = Update.called("v9.0.0", e), browser_download_url = Update.RELEASES + "download/v9.0.0/" + Update.called("v9.0.0", e), size = 3.0, digest = "sha256:" + "ab".repeat(32)})
	ok(Update.pick(said, "linux.tar", "0.5.2").get("list") == said.assets[1].browser_download_url, "the list beside the file"); said.assets[1].browser_download_url = "https://else.org/x"; ok(not Update.pick(said, "linux.tar", "0.5.2").has("list"), "but from nowhere else")
func test_update_names() -> void:
	ok(Update.names(["IndustrialMessiah.pck", "libmessiah_native.so", "IndustrialMessiah.x86_64"], "My Garden.x86_64", false, "Linux") == [["IndustrialMessiah.x86_64", "My Garden.x86_64"], ["libmessiah_native.so", "libmessiah_native.so"], ["IndustrialMessiah.pck", "My Garden.pck"]], "under the player's name, the .pck last")
	ok(Update.names(["IndustrialMessiah.x86_64", "IndustrialMessiah.pck"], "messiah", false, "Linux")[1][1] == "messiah.pck", "a name without an ending")
	@warning_ignore("static_called_on_instance")
	ok(Update.names(["IndustrialMessiah-windows.exe"], "game (1).exe", true, "Windows") == [["IndustrialMessiah-windows.exe", "game (1).exe"]], "the single exe"); var mac := Core.place("/Applications/Garden.app/Contents/MacOS/Industrial Messiah", "macOS")
	ok(mac == {dir = "/Applications", app = "/Applications/Garden.app", own = "Garden.app/Contents/MacOS/Industrial Messiah", beside = "/Applications/IndustrialMessiah-update"} and Update.names(["Industrial Messiah.app"], mac.own, false, "macOS") == [["Industrial Messiah.app", "Garden.app"]], "the app: %s" % mac)
	for q in [[["IndustrialMessiah.pck"], "Linux"], [["IndustrialMessiah.x86_64", "x"], "Linux"], [[], "macOS"], [["a", "b.app"], "macOS"], [["IndustrialMessiah.x86_64", "IndustrialMessiah.pck"], "Windows"]]: ok(Update.names(q[0], "a.x86_64", false, q[1]).is_empty(), "no game: %s" % [q])
	@warning_ignore("static_called_on_instance")
	for f in ["../x", "a/b", "", "..", 3, null, "a\\b"]: ok(not Core._flat(f), "no name: %s" % [f])
## A folder with an old game, and beside it a new one that waits. The new one has a file more.
func _waiting(at: String) -> Array:
	Update.wipe(at); var b := at + "/" + Core.BESIDE; DirAccess.make_dir_recursive_absolute(b + "/new"); var r := []
	for q in [["IndustrialMessiah.x86_64", "g.x86_64", "old program"], ["core.so", "core.so", "old core"], ["more.txt", "more.txt", ""], ["IndustrialMessiah.pck", "g.pck", "old rules"]]:
		@warning_ignore("static_called_on_instance")
		_put(b + "/new/" + q[0], "new " + q[1]); r.append([q[0], q[1], Core.weight(b + "/new/" + q[0])]); if q[2]: _put(at + "/" + q[1], q[2])
	return r
func _put(f: String, t: String) -> void: var o := FileAccess.open(f, FileAccess.WRITE); o.store_string(t); o.close()
func _all(at: String, new: bool) -> bool:
	for q in [["g.x86_64", "old program"], ["core.so", "old core"], ["g.pck", "old rules"]]: if FileAccess.get_file_as_string(at + "/" + q[0]) != ("new " + q[0] if new else q[1]): return false
	return FileAccess.file_exists(at + "/more.txt") == new
func test_update_swap() -> void:
	var count = ClassDB.instantiate("NativeInstall"); var at := OS.get_cache_dir().path_join("messiah-swap-%d" % OS.get_process_id()); var b: String = at + "/" + Core.BESIDE; var f := _waiting(at)
	@warning_ignore("static_called_on_instance")
	ok(Core.swap(count, b, at, f) == "" and _all(at, true), "all of it goes over"); ok(FileAccess.get_file_as_string(b + "/old/g.pck") == "old rules", "the old one is kept"); ok(Core.swap(count, b, at, f) == "" and _all(at, true), "a second time changes nothing")
	@warning_ignore("static_called_on_instance")
	ok(Core.undo(count, b, at, f) and _all(at, false), "and back")
	for i in 5:   # cut off after so many files
		f = _waiting(at); DirAccess.make_dir_absolute(b + "/old"); for k in i: if k < f.size(): count.trade(b + "/new/" + f[k][0], at + "/" + f[k][1], b + "/old/" + f[k][1])
		@warning_ignore("static_called_on_instance")
		ok(Core.swap(count, b, at, f) == "" and _all(at, true), "goes on after %d files" % i)
	for k in 4:   # a virus scanner took one of the new files away, or left half of it
		@warning_ignore_start("static_called_on_instance")
		f = _waiting(at); DirAccess.remove_absolute(b + "/new/" + f[k][0]); ok(Core.swap(count, b, at, f) != "" and _all(at, false), "%s is gone: nothing changes" % f[k][0])
		f = _waiting(at); _put(b + "/new/" + f[k][0], "ne"); ok(Core.swap(count, b, at, f) != "" and _all(at, false), "half of %s: nothing changes" % f[k][0])
	f = _waiting(at); DirAccess.make_dir_recursive_absolute(b + "/old/g.pck.none/x"); DirAccess.remove_absolute(at + "/g.pck"); DirAccess.make_dir_absolute(at + "/g.pck"); _put(at + "/g.pck/in", "way"); f[3][2] = 99; ok(Core.swap(count, b, at, f) != "" and FileAccess.get_file_as_string(at + "/core.so") == "old core", "what does not fit is not begun")
	@warning_ignore_restore("static_called_on_instance")
	ok(Update.wipe(at) and not DirAccess.dir_exists_absolute(at), "nothing is left")
func test_update_staged() -> void:
	@warning_ignore_start("static_called_on_instance")
	var at := OS.get_cache_dir().path_join("messiah-ready-%d" % OS.get_process_id()); var h := Core.place(at + "/g.x86_64", "Linux"); DirAccess.make_dir_recursive_absolute(h.beside); var good := {version = "9.0.0", tag = "v9.0.0", by = "0.5.2", own = "g.x86_64", files = [["a", "b", 3]]}
	ok(Core.staged(h).is_empty(), "nothing waits"); _put(h.beside + "/ready", JSON.stringify(good)); ok(Core.staged(h).get("version") == "9.0.0", "it waits")
	for bad in [{own = "other"}, {files = [["a", "../b", 3]]}, {files = [["a", "b"]]}, {files = 3}, {by = null}, {tag = 3}]: _put(h.beside + "/ready", JSON.stringify(good.merged(bad, true))); ok(Core.staged(h).is_empty(), "not with %s" % [bad])
	_put(h.beside + "/ready", "{"); ok(Core.staged(h).is_empty(), "not half of it"); var z := ZIPPacker.new(); var zip := at + "/z.zip"; var out: String = h.beside + "/new"; DirAccess.make_dir_absolute(out)
	@warning_ignore_restore("static_called_on_instance")
	for q in [["a.txt", ""], ["../a.txt", "a strange name in it: ../"], ["in/a.txt", "a strange name in it: in/"]]: z.open(zip); z.start_file(q[0]); z.write_file("hello".to_utf8_buffer()); z.close_file(); z.close(); var said := Update.unzip(zip, out, func() -> bool: return false); ok(said == q[1], "unpacks %s: %s" % [q[0], said])
	ok(FileAccess.get_file_as_string(out + "/a.txt") == "hello" and not FileAccess.file_exists(h.beside + "/a.txt"), "only where it belongs"); Update.wipe(at)
	@warning_ignore("static_called_on_instance")
	var me := "/nowhere/%d" % OS.get_process_id(); Core.note(me, "v1", "installed"); Core.note(me, "v2", "failed"); ok(Core.noted(me).tags == {v1 = "installed", v2 = "failed"} and Core.noted("/else").tags.is_empty(), "it remembers what became of them"); DirAccess.remove_absolute(Core.NOTES + me.md5_text() + ".txt")

# ---------------------------------------------------------------- settings and small helpers
func test_settings() -> void:
	var kept := Settings.v.duplicate(); var was: int = Settings.preset
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; ok(Settings.v.has(k), k + " has a value"); ok(d.size() == 7 and d[1] in ["Display", "Lighting", "World", "Game", "Controls", "Sound"], k + " is on a page")
		var inside := func(v) -> bool: return v >= 0 and v < d[4].size() if d[2] == "opt" else v >= d[4][0] and v <= d[4][1] if d[2] == "range" else v is bool or d[2] == "mic"
		ok(inside.call(d[3]), k + " starts inside its range"); ok(d[5].size() in [0, Settings.PRESETS.size()], k + ": a value for every preset"); for v in d[5]: ok(inside.call(v), "%s: preset value %s" % [k, v])
	for i in Settings.PRESETS.size(): Settings.use_preset(i); for k in Settings.DEFS: if Settings.DEFS[k][5]: ok(Settings.v[k] == Settings.DEFS[k][5][i], "%s at %s" % [k, Settings.PRESETS[i]])
	Settings.v = kept; Settings.preset = was; Settings.apply()
## Nights take turns with the sung one. A great rank has a song that nothing but a fight cuts short.
func test_songs() -> void:
	var was := [Sfx.track, Sfx._hold, Sfx._night]; Sfx.track = "calm"; Sfx._hold = 0.0; Sfx._night = 0
	ok(Sfx.nightly() == "blessed", "the first night is sung"); Sfx.track = "blessed"; ok(Sfx.nightly() == "blessed" and Sfx.nightly() == "blessed", "and stays so till morning")
	Sfx.track = "work"; Sfx._hold = 9.0; ok(Sfx.nightly() == "blessed", "it does not change its mind while the day still plays"); Sfx._hold = 0.0; ok(Sfx.nightly() == "night", "the next is not sung")
	Sfx.track = "battle"; Sfx.sing("throne"); ok(Sfx._hold == 0.0, "nobody sings in a fight"); Sfx.track = "calm"; Sfx.sing("throne"); ok(Sfx._hold == Sfx.SONGS.throne, "the song is let finish")
	for song: String in Sfx.SONGS: var s: AudioStream = load("res://assets/audio/music_%s.ogg" % song); ok(absf(s.get_length() - Sfx.SONGS[song]) < 1.0, "%s lasts %.1f s" % [song, s.get_length()])
	ok(Data.SUNG_RANK < Data.PROPHECIES.size(), "there is a rank for it"); Sfx.track = was[0]; Sfx._hold = was[1]; Sfx._night = was[2]
## Who prays hears it at once and with as many voices as there are friends. A raid begins with its song, and a serpent is louder than both.
func test_raid_songs() -> void:
	var was := [Sfx.track, Sfx._fight, Sfx._praying, Sfx._hold]; Sfx.track = "work"; Sfx._fight = ""; Sfx._praying = 0
	ok(Sfx.fight(false, false) == "battle", "a fight that is no raid is as before"); ok(Sfx.fight(true, false) == "stand", "a raid begins with the song"); Sfx.track = "stand"; ok(Sfx.fight(true, false) == "stand", "and it goes on")
	Sfx._fight = "stand"; ok(Sfx._ends(150.5) and not Sfx._ends(149.0), "to its end"); ok(Sfx.fight(false, false) == "stand", "the raid is over: they finish the line"); Sfx._fight = "stand"
	ok(Sfx.fight(true, true) == "battle", "a serpent ends it"); Sfx.track = "battle"; ok(Sfx.fight(true, false) == "battle", "and what plays then is not cut either"); ok(Sfx.fight(false, false) == "battle" and Sfx.fight(true, false) == "stand", "the next raid has the song again")
	Sfx.pray(1); ok(Sfx.fight(true, false) == "deliver", "one prays even while they come"); ok(Sfx.fight(true, true) == "battle", "not while a serpent does"); Sfx.track = "calm"; Sfx._hold = 0.0; Sfx.sing("throne"); ok(Sfx._hold == 0.0, "no other song comes between")
	var v: AudioStreamSynchronized = Sfx.vow(); ok(v.stream_count == 2 and absf(v.get_sync_stream(0).get_length() - v.get_sync_stream(1).get_length()) < 0.001, "both halves are as long as each other"); ok(v.get_sync_stream(0).loop and v.get_sync_stream(1).loop, "and go round")
	ok(v.get_sync_stream_volume(1) < -50.0, "alone: one voice"); var old := -60.0
	for i in [2, 3, 4, 5]: Sfx.pray(i); ok(v.get_sync_stream_volume(1) > old, "%d pray: more voices" % i); old = v.get_sync_stream_volume(1)
	Sfx.pray(9); ok(v.get_sync_stream_volume(1) == 0.0, "no louder than all"); Sfx.pray(0); ok(Sfx._praying == 0 and Sfx.fight(false, false) == "battle", "nobody prays any more")
	for song: String in Sfx.FIGHTS: var s: AudioStream = load("res://assets/audio/music_%s.ogg" % song); ok(absf(s.get_length() - Sfx.FIGHTS[song]) < 0.1, "%s lasts %.1f s" % [song, s.get_length()])
	ok(absf(fposmod(Sfx.FIGHTS.stand + 0.001, Sfx.LINE)) < 0.01, "whole lines"); Sfx.track = was[0]; Sfx._fight = was[1]; Sfx._hold = was[3]; Sfx.pray(was[2])
## In the background the game falls silent for whoever wants that, the crew does not. 100 % is half as loud to the ear as the files are.
func test_hush() -> void:
	var kept := Settings.v.duplicate(); var was: bool = Settings.away; var bus := func(b: String) -> Array: var i := AudioServer.get_bus_index(b); return [AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i)]
	var master: Array = bus.call("Master"); for b in ["Music", "Effects"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)   # without a screen there are none
	Settings.sound.connect(Sfx._vol); Settings.v.merge({master = 0.7, music = 1.0, sfx = 1.0, hush = true}, true); var look := func(x: int) -> Dictionary: Settings.notification(x); return {Music = bus.call("Music"), Effects = bus.call("Effects"), Master = bus.call("Master"), Voice = bus.call("Voice")}
	var here: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_IN); var gone: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); Settings.v.hush = false; var off: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); Settings.v.hush = true; look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); var back: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_IN)
	for b in ["Music", "Effects"]: ok(absf(here[b][0] + 10.0) < 0.5 and not here[b][1], "%s at 100 %%: %s" % [b, here[b]]); ok(gone[b][1], b + " is silent in the background"); ok(off[b] == here[b], b + " goes on without the option"); ok(back[b] == here[b], b + " is back as before")
	ok(absf(here.Master[0] - linear_to_db(0.7)) < 0.01, "the master volume is what was set: %s" % [here.Master]); for b in ["Master", "Voice"]: ok(gone[b] == here[b] and not gone[b][1], b + " stays as it is")
	Settings.v.music = 0.01; Settings.sound.emit(); ok(not bus.call("Music")[1], "the lowest step is still heard")
	Settings.sound.disconnect(Sfx._vol); Settings.v = kept; Settings.away = was; for b in ["Music", "Effects"]: AudioServer.remove_bus(AudioServer.get_bus_index(b))
	AudioServer.set_bus_volume_db(0, master[0]); AudioServer.set_bus_mute(0, master[1]); Settings.sound.emit()
## The calm picture is what everybody gets: no preset lays paint on, and nothing saved by an older version does.
func test_calm() -> void:
	var D: Dictionary = Settings.DEFS; ok(D.dabs[3] == Settings.Paint.OFF and D.dabs[5].all(func(x): return x == Settings.Paint.OFF), "no preset paints strokes"); ok(not D.has("canvas") and not D.has("brush"), "older choices are let go")
	ok(D.wiggle[3] == false and D.wiggle[5].is_empty(), "outlines hold still unless somebody asks for it")
	var w := world(); var kept := Settings.v.duplicate(); for on: bool in [false, true, false]: Settings.v.wiggle = on; Settings.apply(); await frames(2); ok(w.ink.get_shader_parameter("wiggle") == float(on), "the switch reaches the pen: %s" % on)
	Settings.v = kept; Settings.apply(); leave(w)
	for q: Array in [["ink", "beat"], ["post", "round_"]]:   # beat: only with the switch. round_: light under water
		var lines := Array(FileAccess.get_file_as_string("res://shaders/%s.gdshader" % q[0]).split("\n")).filter(func(l): return "TIME" in l.get_slice("//", 0) and not q[1] in l); ok(lines.is_empty(), "%s holds still: %s" % [q[0], lines])
## No preset shifts the picture from frame to frame, and whoever chose that keeps it only below full size.
func test_still_edges() -> void:
	var D: Dictionary = Settings.DEFS; ok(D.upscaler[5].all(func(x): return x < 2) and D.aa[5].all(func(x): return x != 3), "presets hold still"); var kept := Settings.v.duplicate(); var was := [Settings.auto, Settings.preset]; Settings.auto = false; Settings.v.dynres = false
	var vp := SubViewport.new(); vp.size = Vector2i(320, 180); add_child(vp)
	for q in [[2, 1.5, 0, Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.SCREEN_SPACE_AA_SMAA], [2, 1.0, 1, Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.SCREEN_SPACE_AA_FXAA], [2, 0.7, 0, Viewport.SCALING_3D_MODE_FSR2, 0.7, Viewport.SCREEN_SPACE_AA_DISABLED], [1, 0.77, 2, Viewport.SCALING_3D_MODE_FSR, 0.77, Viewport.SCREEN_SPACE_AA_SMAA], [0, 1.5, 0, Viewport.SCALING_3D_MODE_BILINEAR, 1.5, Viewport.SCREEN_SPACE_AA_DISABLED]]:
		Settings.v.upscaler = q[0]; Settings.v.scale = q[1]; Settings.v.aa = q[2]; Settings.view(vp); ok(vp.scaling_3d_mode == q[3] and is_equal_approx(vp.scaling_3d_scale, q[4]) and vp.screen_space_aa == q[5] and not vp.use_taa, "%s: %s %s %s" % [q, vp.scaling_3d_mode, vp.scaling_3d_scale, vp.screen_space_aa])
	vp.queue_free(); Settings.v = kept; Settings.auto = was[0]; Settings.preset = was[1]; Settings.apply()
## Paint texture, back and forth while playing: only `Screen` has the pass and its dabs, only `World` the strokes on things.
func test_paint() -> void:
	var w := world(); var kept := Settings.v.duplicate(); var P := Settings.Paint; var seen := DisplayServer.get_name() != "headless"; Settings.v.rt = 0; Settings.v.post = 0.8; Settings.v.dabs = P.OFF; Settings.apply(); await frames(3)
	for i: int in [P.OFF, P.SCREEN, P.WORLD, P.SCREEN, P.OFF, P.WORLD, P.OFF, P.SCREEN]:
		Settings.v.dabs = i; Settings.apply(); await frames(3); var on := i == P.SCREEN; var m := w._pm; var c := get_viewport().get_camera_3d(); var name_: String = P.find_key(i)
		ok(m.get_shader_parameter("paint") == (1.0 if on else 0.0) and m.get_shader_parameter("strength") == 0.8 and w.post.visible, "%s: painted on the screen %s" % [name_, m.get_shader_parameter("paint")])
		ok((c.compositor != null and c.compositor.compositor_effects.has(w.daubs)) == on, "%s: dabs only on the screen" % name_); ok(Settings.strokes() == (0.8 if i == P.WORLD else 0.0), "%s: strokes on things %s" % [name_, Settings.strokes()])
		ok((m.get_shader_parameter("held") == true) == (on and seen) and (m.get_shader_parameter("seeds_a") != null) == (on and seen), "%s: held %s" % [name_, m.get_shader_parameter("held")])   # without a screen nothing is ever laid out
	for i: int in P.values(): Settings.v.dabs = i; Settings.v.post = 0.0; Settings.apply(); await frames(2); ok(Settings.strokes() == 0.0 and not w.post.visible and w._pm.get_shader_parameter("held") != true, "the bare picture has no strokes")
	Settings.v = kept; Settings.apply(); leave(w)
## Speed and blows widen the view for a moment. Strokes on things keep the size the view at rest asks for, and the sky has the same lens as the ground.
func test_paint_lens() -> void:
	var w := world(); await frames(3); var p := w.player; var c := p.cam; var t := func(deg: float) -> float: return tan(deg_to_rad(deg) * 0.5)
	p.rest = 70.0; c.fov = 70.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(70.0)), "at rest dabs are as the camera says: %s" % w._calm)
	c.fov = 86.0; w._lens(); ok(is_equal_approx(w._calm, t.call(70.0) / t.call(86.0)) and is_equal_approx(w.sky.lens, t.call(70.0)), "a wider view for a moment leaves them alone: %s" % w._calm)
	ok(is_equal_approx(w.sky.mat.get_shader_parameter("lens"), t.call(70.0)), "the sky knows the lens")
	p.rest = 0.0; c.fov = 40.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(40.0)), "a mirror or a long lens is a view of its own: %s" % w._calm)
	p.rest = 70.0; p.camera_owned = false; c.fov = 55.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(55.0)), "so is a camera somebody else holds: %s" % w._calm)
	p.camera_owned = true; leave(w)
## The automatic preset ends where the card holds the pace, from wherever it starts, and is not talked into the same mistake twice.
## The Tower of Babel ends in its cloud, higher than anybody flies, and that cloud never comes down to earth.
func test_babel() -> void:
	var part := {}; for p in Mats.model("seller"): part[p.name] = [p.xf.origin.y + p.mesh.get_aabb().position.y, p.xf.origin.y + p.mesh.get_aabb().end.y, p.mesh]
	var sky: float = part.cloud[0]; ok(sky > 260.0, "the cloud hangs over everybody who flies, at %.0f m" % sky); ok(part.shaft[1] > sky and part.shaft[1] < part.cloud[1], "the tower ends inside it"); ok(part.pod[1] + 25.0 > sky and part.pod[1] + 25.0 < part.cloud[1], "so do the baskets, at the end of their way")
	var at := {}; for v: Vector3 in part.pod[2].get_faces(): at[roundi(v.y * 100.0)] = true
	var low: float = part.pod[2].get_aabb().position.y; ok(range(12).all(func(i): return at.has(roundi((low + i * 25.0) * 100.0)) or at.has(roundi((low + i * 25.0) * 100.0) + 1) or at.has(roundi((low + i * 25.0) * 100.0) - 1)), "a basket every 25 m, as clockwork 15 lifts them")
	var w := world(true); var s: Sim = Net.sim; var b := s.fac.add("seller", Vector2i(20, 20), 0); w.fac.all[b.id] = b; w.builds.added(b); w.builds.flush(); var c: Dictionary = w.builds.cells[b.data.vk]; var up: float = b.data.xf.origin.y; var t := 0.0; var seen := []
	while w.builds.young.has(b.id) and t < 30.0:
		w.builds.grow(0.1); t += 0.1; seen.append([w.builds._heaven(c, b.data.vi, c.sky), c.xf[b.data.vi].origin.y])
	ok(t > 4.0 and t < 12.0, "it takes its time to rise: %.1f s" % t); ok(seen[2][1] < up - 100.0 and absf(seen[-1][1] - up) < 0.01, "out of the ground, and stands on it at last"); ok(seen.all(func(q): return q[0].origin.y > up + 260.0), "its cloud stays above"); ok(seen[2][0].basis.x.length() < 0.1 and seen[-1][0].basis.x.length() > 0.99, "and gathers there")
	w.builds.removed(b); t = 0.0; while w.builds.sinking.has(b.id) and t < 30.0: w.builds.grow(0.1); t += 0.1
	ok(t > 4.0 and t < 12.0 and c.ids.is_empty(), "and to fall: %.1f s" % t); leave(w)
func test_climb() -> void:
	var S = Settings.get_script(); for want in [16.67, 8.33]: for power in [0.3, 1.0, 3.0, 9.0, 30.0]: for start in 5:
		var i: int = start; var top := 99; var steps := 0
		while steps < 9:
			var j: int = S.climb(i, power * S.LOAD[i], want, top); steps += 1; if j < i: top = i
			if j == i: break
			i = j
		ok(steps < 7 and (i == 0 or power * S.LOAD[i] <= want), "%.1f ms at High, %.1f there: from %d to %d in %d" % [power, want, start, i, steps]); ok(i == 4 or i + 1 >= top or power * S.LOAD[i + 1] > want * 0.7, "and no lower than it must")
	ok(S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Apple M4 Max") == 3 and S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Apple M1") == 2 and S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Intel UHD 620") == 1 and S.guess(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "RTX") == 3, "a first guess")
	for i in 5: var s: float = Settings.DEFS.scale[5][i]; ok(absf(S.STEPS[S.first_step(s)] - s) < 0.02, "%.2f has a step" % s)
	var kept: Dictionary = Settings.card.duplicate(); var on: bool = Settings.auto; Settings.auto = true; Settings.put("shadow", 2); ok(not Settings.auto, "a setting changed by hand ends it"); Settings.use_preset(3); Settings.auto = on; Settings.card = kept
func test_between() -> void:
	var S = Settings.get_script()
	for wide in [1280, 1920, 2560, 3024, 3840]: for every in [2, 3, 4]: for s in [1.0, 0.88, 0.77, 0.67, 0.59, 0.5]:
		var t: float = S.fit(s, wide, every); var r := int(8.0 * pow(float(wide) / int(wide * t), 2.0)); var met := {}; for i in r: met[i * every % r] = true
		ok(met.size() == r and t <= s and t > s - 0.09, "%d wide, 1 of %d drawn: %.2f becomes %.3f, %d of %d places in a pixel" % [wide, every, s, t, met.size(), r])
	ok(S.fit(0.77, 1920, 1) == 0.77, "every picture drawn: left alone")
	var a := Transform3D(Basis.from_euler(Vector3(-0.1, 3.1, 0)), Vector3(4, 2, 1)); var b := Transform3D(Basis.from_euler(Vector3(-0.1, -3.1, 0)), Vector3(5, 2, 1)); var c := Between.ahead(a, b, 1.0)
	ok(c.origin.is_equal_approx(Vector3(6, 2, 1)) and absf(angle_difference(c.basis.get_euler().y, -3.1 + TAU - 6.2)) < 0.01, "goes on the short way round"); ok(Between.ahead(a, b, 0.0).is_equal_approx(b), "and starts where it is")
	var w := Between.wide(Vector2i(1920, 1080)); ok(w.y == 1080 and w.x > 1920 and (w.x - 1920) % 2 == 0, "wider by whole pixels on both sides")
	var q := Between.new(); q.w = World.new(); ok(q.step(0.01) == 0.01, "off: every step is one of the world"); q.w.free(); q.free()
## Frame generation rests while its pictures cannot come evenly.
func test_pace() -> void:
	var run := func(pace: Pace, ms: float, count: int, hz: float, over: float, took := 0.0, capped := false) -> Array:
		var t := 0.0
		while t < over:
			t += ms; var say := pace.feed(ms, count, 1000.0 / hz, took, capped); if say: return [say, t]
		return [0, t]
	var p := Pace.new(); ok(run.call(p, 21.0, 4, 280.0, 3000.0)[0] == 0, "one uneven stretch is not enough"); var r: Array = run.call(p, 21.0, 4, 280.0, 2000.0); ok(r[0] == 1 and p.resting and absf(p.seen - 21.0) < 0.1, "280 Hz, 4x, 21 ms: rests after two, %s" % [r])
	p.reset(); ok(run.call(p, 13.9, 4, 280.0, 20000.0)[0] == 0 and not p.resting, "13.9 ms is in time")
	p.reset(); ok(run.call(p, 33.0, 2, 60.0, 20000.0)[0] == 0, "60 Hz, 2x, 33 ms"); ok(run.call(p, 50.0, 2, 60.0, 8000.0)[0] == 1, "50 ms is not")
	p.reset(); run.call(p, 13.9, 4, 280.0, 1500.0); ok(p.feed(400.0, 4, 1000.0 / 280.0, 0.0, false) == 0, "a hitch"); ok(run.call(p, 13.9, 4, 280.0, 6000.0)[0] == 0, "is left out")
	p.reset(); run.call(p, 21.0, 4, 280.0, 8000.0); ok(run.call(p, 14.0, 4, 280.0, 60000.0)[0] == 0, "no room to spare: it goes on resting")
	p.reset(); run.call(p, 21.0, 4, 280.0, 8000.0); r = run.call(p, 8.0, 4, 280.0, 700000.0); ok(r[0] == 2 and not p.resting and absf(r[1] - Pace.WAIT) < 50.0, "tries again after the wait: %s" % [r])
	p.pause(); ok(run.call(p, 21.0, 4, 280.0, 8000.0)[0] == 1, "rests once more"); r = run.call(p, 8.0, 4, 280.0, 700000.0); ok(r[0] == 2 and absf(r[1] - 2.0 * Pace.WAIT) < 50.0, "and waits twice as long: %s" % [r])
	for i in 8: run.call(p, 21.0, 4, 280.0, 8000.0); run.call(p, 8.0, 4, 280.0, 700000.0)
	ok(p.wait() == Pace.LONGEST, "never longer than ten minutes")
	p.reset(); ok(run.call(p, 16.7, 2, 60.0, 8000.0, 25.0, true)[0] == 1, "under a frame rate limit a slow world rests it"); ok(run.call(p, 16.7, 2, 60.0, 30000.0, 18.0, true)[0] == 0, "and it stays so while the world is slow"); ok(run.call(p, 16.7, 2, 60.0, 30000.0, 10.0, true)[0] == 2, "not once it is quick")
	var kept: Array = [Settings.v.gen, Settings.rests, Settings._apply_in, Settings._save_in]
	Settings.v.gen = 3; Settings.rests = false; ok(Settings.made() == 3, "4x"); Settings.rest(true, "test"); ok(Settings.made() == 0 and Settings.v.gen == 3, "resting, and still chosen"); Settings.put("gen", 2); ok(not Settings.rests and Settings.made() == 2, "a choice ends the rest")
	Settings.rest(true, "test"); Settings.put("sens", Settings.v.sens); ok(Settings.rests, "a hand on the mouse does not")
	Settings.v.gen = kept[0]; Settings.rests = kept[1]; Settings._apply_in = kept[2]; Settings._save_in = kept[3]
func test_words() -> void:
	ok(UI.clock(0.0) == "0:00" and UI.clock(61.4) == "1:01" and UI.clock(-5.0) == "0:00", "clock"); ok(UI.clock(3700.0).length() < 8, "hours: " + UI.clock(3700.0))
	for x in [0.0, 1.0, 999.0, 1000.0, 15300.0, 2.5e6, 7e8]: ok(UI.short(x).length() in range(1, 8), "short %s: %s" % [x, UI.short(x)])
	for a in [["10.1.2.3", true], ["192.168.0.9", true], ["172.16.0.1", true], ["172.40.0.1", false], ["8.8.8.8", false]]: ok(Invite.private(a[0]) == a[1], "%s at home: %s" % a)
	ok(Discord._fit("x".repeat(400)).length() == 128, "Discord takes 128 letters"); ok(Discord._many(1, "machine") == "1 machine" and Discord._many(3, "machine") == "3 machines", "one and many")
	for k in ["body", "title"]: for q in [400, 600, 800]: var f := UI.font(k, q); ok(f != null and f.get_string_size("Messiah", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 30.0, "font %s %d" % [k, q])
	@warning_ignore("static_called_on_instance")
	ok(Pad.zone(Vector2(0.1, 0.0), 0.15) == Vector2.ZERO and is_equal_approx(Pad.zone(Vector2(1.0, 0.0), 0.15).x, 1.0), "dead zone")
func test_probe() -> void:
	Probe.on = true; for i in 220: Probe.go(); Probe.lap("nothing"); Probe.next(i)
	ok(Probe.parts.has("nothing") and Probe.worst.size() < 30, "measures, and keeps only the worst: %d" % Probe.worst.size()); Probe.on = false; Probe.parts = {}; Probe.worst = []
## Files are read behind the menu, all of them, and let go again.
func test_ahead() -> void:
	Ahead._listed = false; Ahead._left = PackedStringArray(); Ahead.forget(); Ahead.hurry = true; var a := Ahead.new(); add_child(a); var e := Time.get_ticks_msec() + 60000; var folk := -1
	while not a.done() and Time.get_ticks_msec() < e: await get_tree().process_frame; if folk < 0 and a.folk(): folk = Ahead._kept.size()
	ok(a.done(), "all read"); ok(folk > 0 and folk < Ahead._kept.size(), "people first: %d of %d" % [folk, Ahead._kept.size()]); for k in Ahead._kept: ok(Ahead._kept[k] != null, "%s" % k)
	Ahead.forget(); ok(Ahead._kept.is_empty(), "let go"); Ahead.hurry = false; a.free()

# ---------------------------------------------------------------- menu and windows
func test_menu_pages() -> void:
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); await frames(2); ok(m.page == "home", "starts at home")
	for p in ["new", "continue", "worlds", "settings", "credits", "news"]:
		m.go(p, false); await frames(2); ok(m.page == p, p); ok(Pad._targets(m.panel).size() > 0, p + " can be used with a controller"); m.pad_back(); await frames(2); ok(m.page == "home", p + " goes back")
	m.notice("No answer from 1.2.3.4:24545"); ok(m.note.text != "", "says what went wrong"); m.free()
## What is new comes up once after an update, and never for somebody who has just begun.
## Each way back to the menu once left the parts of a HUD behind that never was on the screen.
func test_menu_leaves_nothing() -> void:
	var M: GDScript = load("res://scripts/client/menu.gd"); var left := []
	for i in 3: var m: Node = M.new(); add_child(m); m.go("settings", false); await frames(3); m.free(); await frames(3); left.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	ok(left[2] == left[0], "nothing is left of a menu: %s" % [left])
func test_news() -> void:
	for q in News.rows(): ok(q[1].size() > 0 and q[1].all(func(x): return x.size() == 2 and x[0] != ""), q[0])
	const D := "user://some_news"; DirAccess.make_dir_recursive_absolute(D); var put := func(file_name: String, s: String): var f := FileAccess.open(D + "/" + file_name, FileAccess.WRITE); f.store_string(s); f.close()
	var a := [["1.0.0", [["Old", ""]]]]; ok(News.rows(a, "1.0.1", D) == a and News.rows(a, "1.0.1", "res://none") == a, "a version without news has no row"); put.call("wine.txt", "Wine\nIt keeps.\n"); put.call("bread.txt", "Bread\n")
	var count := [["Bread", ""], ["Wine", "It keeps."]]; ok(News.rows(a, "1.0.0", D) == [["next", count], a[0]], "what is not out yet: %s" % [News.rows(a, "1.0.0", D)]); ok(News.rows(a, "1.0.1", D) == [["1.0.1", count], a[0]], "raising the number is enough")
	ok(News.rows([["next", [["Map", ""]]], a[0]], "1.0.0", D) == [["next", count + [["Map", ""]]], a[0]], "with those from the script")
	for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + "/" + f)
	DirAccess.remove_absolute(D)
	var first := "news" if News.rows().any(func(q): return q[0] == Data.VERSION) else "home"
	var S = Settings; var Menu_: GDScript = load("res://scripts/client/menu.gd"); var known: bool = S._known; S.temp = false
	for t in [[true, "", first], [true, "0.0.1", first], [true, Data.VERSION, "home"], [false, "", "home"]]:
		S._known = t[0]; S.profile.seen = t[1]; var m = Menu_.new(); add_child(m); ok(m.page == t[2], "%s opens %s, not %s" % [t, t[2], m.page]); ok(S.profile.seen == Data.VERSION and not S.updated(), "and only once"); m.free()
	S._known = known; S._save_in = -1.0; S.temp = true
## Everybody moves and holds what they hold in the second world of an evening, too, and after a look into the mirror of the menu.
func test_figures_again() -> void:
	var a := Figures.new(); add_child(a); a.nat.spawn(0, 1.0); a.update(0.016, Vector3.ZERO); var m := Mats.slot("cloth", 0, true); var d := Mats.dyed("cloth", 6); a.free()
	var b := Figures.new(); add_child(b); var i := b.nat.spawn(0, 1.0); b.nat.put(i, Vector3.ZERO, 0.0, 0.0, 0, 0.0, 0.0, Figures.LAMP, 0.0, 0.0); for k in 60: b.update(0.016, Vector3.ZERO)
	for q in [["joints", Mats.joints], ["capes", Mats.capes]]: ok(m.get_shader_parameter(q[0]) == q[1] and d.get_shader_parameter(q[0]) == q[1], "%s: the one that is written to" % q[0])
	ok(d.get_shader_parameter("guise") == Mats.guise, "and the colours"); ok(Mats.slot("cloth", 0, true) == m, "with the materials of before"); b.free()
## What nobody wears or holds near by is not handed to the graphics card, which would draw it for nothing, and what somebody has on is there at once.
func test_figures_only_worn() -> void:
	var f := Figures.new(); add_child(f); var all: Array = f._worn + f._racks; var seen := func() -> Array: return range(all.size()).filter(func(k: int) -> bool: return all[k].visible)
	f.update(0.016, Vector3.ZERO); ok(seen.call() == [], "nobody is there: %s" % [seen.call()])
	var i := f.nat.spawn(0, 1.0); f.nat.bear(i, 1, 1); var at := func(z: float) -> Array: f.nat.put(i, Vector3(0, 0, z), 0.0, 0.0, 0, 0.0, 0.0, 1, 0.0, 0.0); f.update(0.016, Vector3.ZERO); return seen.call()
	f.nat.watch(Vector3.BACK, 0.8, PackedFloat32Array(Figures.UNTIL)); 	var near: Array = at.call(0.0); ok(near.size() > 2 and near.size() < all.size() * 0.5 and near.any(func(k: int) -> bool: return k >= f._worn.size()), "one with a sword: %s of %d" % [near, all.size()])
	var far: Array = at.call(40.0); ok(far.size() > 2 and far != near, "other shapes further off: %s" % [far]); ok(at.call(0.0) == near, "and back")
	f.nat.release(i); f.update(0.016, Vector3.ZERO); ok(seen.call() == [], "gone: %s" % [seen.call()]); f.free()
## From behind the garden is as thick around you as through your own eyes, and to look from one to the other plants nothing anew.
func test_view_behind() -> void:
	var w := world(false); var p := w.player; await frames(3); p.puppet = false; p.control = true; p.camera_owned = true; p.pos = w.terrain.at(Vector2(60, 90)); p.dist = 12.0; p.first_person = true; p._in = 1.0; await frames(3)
	var own := w.middle(); ok(own.distance_to(w.cam_pos()) < 0.01, "through your own eyes: where they are"); p.first_person = false; p._in = 0.0; await frames(90)
	ok(w.cam_pos().distance_to(p.pos) > 5.0, "from behind the camera stands off: %.1f m" % w.cam_pos().distance_to(p.pos)); ok(w.middle().distance_to(own) < 2.5, "and the middle stays with you: %.1f m" % w.middle().distance_to(own))
	ok(w.figs.close > w.cam_pos().distance_to(p.pos), "your own body is drawn in full"); p.camera_owned = false; ok(w.middle() == w.cam_pos(), "a film looks for itself"); leave(w)
## What a host reads about the way in from outside, whatever the router says.
func test_way_out() -> void:
	@warning_ignore_start("static_called_on_instance")
	var hand := "Forward it."; ok(Net.told("203.0.113.9", "", "", hand) == {ip = "203.0.113.9", text = hand}, "forwarded by hand: the address from outside, not the one at home")
	ok(Net.told("203.0.113.9", "", "Refused. ", hand) == {ip = "203.0.113.9", text = "Refused. " + hand}, "a router that says no hides nothing"); ok(Net.told("", "203.0.113.9", "", "") == {ip = "203.0.113.9", text = ""}, "the router alone knows it")
	ok(Net.told("203.0.113.9", "100.70.0.1", "", "").ip == "" and Net.told("203.0.113.9", "192.168.0.2", "", "").ip == "203.0.113.9", "shared by the provider, or a second router"); ok(Net.told("", "", "", "").ip == "" and Net.told("", "", "", "").text != "", "nobody knows it")
	@warning_ignore_restore("static_called_on_instance")
	for p in [0, 80, 70000, Net.LAN_PORT]: var e: String = Net.open_up(p, false); ok(e != "" and not Net.online, "port %d: %s" % [p, e])
## A router that is made up. says: lease -> its answer. slow: ms it takes to open a port.
class Router extends RefCounted:
	var asked := []; var says := {}; var slow := 0; var igd_our_addr := ""
	func discover(_ms: int) -> int: asked.append(["discover"]); return 0
	func get_gateway() -> Router: return self
	func is_valid_gateway() -> bool: return true
	func query_external_address() -> String: return "203.0.113.9"
	func add_port_mapping(port: int, _own: int, _desc: String, _proto: String, lease: int) -> int: OS.delay_msec(slow); asked.append(["add", port, lease]); return says.get(lease, 0)
	func delete_port_mapping(port: int, _proto: String) -> int: asked.append(["delete", port]); return 0
## The router opens the port for an hour, or for good if it only does that, and only what it opened for us is renewed and closed again.
func test_router_port() -> void:
	var none := UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED; var no := UPNP.UPNP_RESULT_ACTION_FAILED; var seen := func(): return "203.0.113.9"
	var settled := func() -> void: var end := Time.get_ticks_msec() + 5000; while Net._job and Time.get_ticks_msec() < end: await get_tree().process_frame
	var net = Net.get_script(); var u := Router.new(); var r: Dictionary = net.look_out(25000, false, seen, u); ok(u.asked.is_empty() and not r.has("held"), "not asked: %s" % [u.asked])
	for c in [[{}, Net.LEASE, [Net.LEASE]], [{Net.LEASE: none}, 0, [Net.LEASE, 0]], [{Net.LEASE: no}, 0, [Net.LEASE, 0]], [{Net.LEASE: no, 0: no}, -1, [Net.LEASE, 0]]]:
		u = Router.new(); u.says = c[0]; Net._ask_router(func(_h): return net.look_out(25000, true, seen, u)); await settled.call()
		ok(u.asked.slice(1) == c[2].map(func(l): return ["add", 25000, l]) and Net._ours.get("lease", -1) == c[1], "asked %s, holds %s" % [u.asked, Net._ours.get("lease")])
		u.asked.clear(); Net._renew_t = Net.RENEW - 0.01; await frames(3); await settled.call(); ok(u.asked == ([["add", 25000, c[1]]] if c[1] > 0 else []), "half an hour later: %s" % [u.asked])
		u.asked.clear(); Net.stop(); await settled.call(); Net.stop(); await settled.call(); ok(u.asked == ([["delete", 25000]] if c[1] >= 0 else []), "closed once, if it was opened: %s" % [u.asked])
	u = Router.new(); u.slow = 500; Net._ask_router(func(_h): return net.look_out(25000, true, seen, u)); var t := Time.get_ticks_msec(); Net.stop(); ok(Time.get_ticks_msec() - t < 300, "leaving does not wait for the router: %d ms" % (Time.get_ticks_msec() - t))
	await settled.call(); ok(u.asked.size() == 3 and u.asked[2] == ["delete", 25000] and Net._ours.is_empty(), "what it opened after we left is closed all the same: %s" % [u.asked])
## A guest is told how far they have come, and is never left waiting without end.
func test_way_in() -> void:
	var said := []; var hear := func(t): said.append(t)
	Net.failed.connect(hear); ok(Net.join("two words") != "" and Net.way_in() == "", "no address, no call")
	for stage in [[Net.CALLING, Net.CALL], [Net.GREETED, Net.GREET]]:
		said.clear(); ok(Net.join(" 127.0.0.1:9 ") == "" and Net.reached == Net.CALLING and "127.0.0.1:9" in Net.way_in(), "calling: " + Net.way_in())
		Net.reached = stage[0]; Net._heard = Time.get_ticks_msec() - stage[1] + 2000; Net._patience(); ok(said.is_empty() and Net.way_in() != "", "waits: " + Net.way_in())
		Net._heard -= 2100; Net._patience(); ok(said.size() == 1 and "127.0.0.1:9" in said[0] and not Net.online and Net.way_in() == "", "gives up and says why: %s" % [said])
		said.clear(); Net.join("127.0.0.1:9"); Net.reached = stage[0]; Net._heard -= 1000; Net._frame -= stage[1] + 1000; Net._heard -= stage[1]; Net._look_back(); Net._patience(); ok(said.is_empty(), "our own game stood still, and that does not count")
		Net._heard -= stage[1]; Net._patience(); ok(said.size() == 1, "after that it does")
	Net.reached = Net.IN; Net._heard = 0; Net._patience(); ok(said.size() == 1, "whoever is in stays in"); Net.reached = Net.AWAY; Net.failed.disconnect(hear)
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); var words := func() -> Array: return m.panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	for p in ["new", "continue"]: m.go(p, false); await frames(1); ok(not words.call().any(func(t): return t in ["Port (UDP)", "Crew", "Let others join"]), p + ": one kind of world, and nobody is asked who may come: %s" % [words.call()])
	for p in m.UP: ok(m.UP[p] in ["continue", "past", "worlds", "own", "stored", "broke"], p + " has a way back")
	m.free()
## Every window at the start of a game and at its end: it opens, has something to choose and closes without a trace.
func test_windows() -> void: await _windows(false)
func test_windows_late() -> void: await _windows(true)
func _windows(late: bool) -> void:
	var w := world(late); await frames(3); var h = w.hud; var here := h.root.get_child_count() as int
	for t: String in h.ORDER + ["garage", "airfield", "nest", "workshop", "pause", "journal", "crew", "invite", "settings", "rules", "problem"] + w.features.keys().filter(func(f): return w.features[f].page().size() == 2):
		h.open(t); if t == "market" and not late: ok(h.win == null, "no market without a mast"); continue
		for i in 90: if h.nxt or h.cur.get("jobs", []): await get_tree().process_frame
		ok(is_instance_valid(h.win) and h.tab == t, t + " opens"); if not is_instance_valid(h.win): continue
		ok(not h.cur.jobs, t + " is complete"); ok(h.win.find_children("*", "Label", true, false).any(func(l): return l.text != ""), t + " says something"); if t != "rules": ok(Pad._targets(h.win).size() > 0, t + " can be used with a controller")
		var s: Vector2 = h.win.size * h.win.scale; ok(s.x <= h.root.size.x + 1.0 and s.y <= h.root.size.y + 1.0, "%s fits: %s in %s" % [t, s, h.root.size]); h.close(); await frames(1); ok(h.win == null and w.player.control, t + " closes")
	var rows := func(t: String) -> Array: h.open(t); var l: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return not b.text in ["✕", "Back"]).map(func(b): return b.text); h.close(); await frames(1); return l
	ok(await rows.call("pause") == ["Return", "Journal", "Crew", "Settings", "Save now", "Leave world", "Quit to desktop", "Report a problem"], "the menu is short"); var book: Array = await rows.call("journal")
	ok(book[0] == "Deeds" and w.features.values().all(func(f): return f.page().is_empty() or f.page()[1] in book), "every window of a feature is in the journal: %s" % [book])
	var rules := Data.RULES; for q in [rules, {}]: Data.RULES = q; var l: Array = await rows.call("crew"); ok("Invite friends" in l and ("World rules" in l) == (not q.is_empty()), "the crew: %s" % [l])
	Data.RULES = rules
	for t in h.UP: h.open(t); h.pad_back(); ok(h.tab == h.UP[t], "back from %s to %s" % [t, h.tab]); h.close(); await frames(1)
	if late:
		for i in 4: h.pages.market.tab = i; h.open("market"); h.pages.market.tab = i; h._rebuild(); await frames(2); ok(is_instance_valid(h.win), "market page %d" % i)
		for i in Data.CATS.size(): h.open("build"); h.pages.build.cat = i; h._rebuild(); await frames(2); ok(is_instance_valid(h.win), "build page %d" % i)
		h.close()
	await seconds(0.6); ok(h.root.get_child_count() <= here + h.pages.values().filter(func(q): return q.keeps()).size() + 14, "nothing piles up: %d, then %d" % [here, h.root.get_child_count()]); leave(w)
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
	s.start_raid(0); w.st = s.slow_state(); await frames(3); Tidings.lines.clear(); f.hello(hi); await frames(3); ok(h.win == null, "not in a raid"); ok(Tidings.lines[-1].get("page") == "away", "a line in the news instead: %s" % [Tidings.lines[-1]]); h.open("tidings"); await frames(8); b = buttons_(h.win); ok(b.has("Show"), "that leads there"); b.Show.pressed.emit(); await frames(3); ok(h.tab == "away", "the page"); h.close()
	s.raid = {}; w.st = s.slow_state(); h.open("map"); f.hello(hi); await frames(3); ok(h.tab == "map", "nor over another window"); h.close(); f.data = {}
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
	var w := world(true); await frames(3); var s: Sim = Net.sim; var h = w.hud; s.storm_t = 1e9; s.clock = 0.4; w._on("state", s.slow_state()); h._state(); ok(not "Storm" in h.clock.text and w.omen == 0.0 and w.figs.turned == 0.0, "a calm day: %s" % h.clock.text); await seconds(1.0); ok(w.sky.storm < 0.01 and w.birdsong() > 0.5, "birds sing: %.2f" % w.birdsong())
	s.storm_t = 42.0; w._on("state", s.slow_state()); h._state(); ok(h.clock.text.begins_with("Storm 0:4") and h.clock.text.length() < 12, "in place of the time, where no room is for both: %s" % h.clock.text); await seconds(8.0); ok(w.omen > 0.9 and w.sky.storm > 0.05 and w.sky.storm < 0.2 and absf(w.figs.turned) > 1.0, "the wind rises and turns: %.2f, %.2f" % [w.sky.storm, w.figs.turned]); ok(w.birdsong() < 0.05, "and no bird sings: %.2f" % w.birdsong()); ok(s.storm == 0.0, "nothing of it is a storm yet")
	s.storming = true; s.storm = 1.0; s.storm_t = 100.0; w._on("state", s.slow_state()); h._state(); ok(h.clock.text.begins_with("Storm   "), "then it says: %s" % h.clock.text); s.storming = false; s.storm = 0.0; s.storm_t = 1e9; w._on("state", s.slow_state()); await seconds(12.0); ok(w.birdsong() > 0.4 and absf(w.figs.turned) < 0.2, "and after it they sing again: %.2f" % w.birdsong())
	s.clock = 0.0; w._on("state", s.slow_state()); await seconds(0.3); ok(w.birdsong() < 0.01, "not at night"); leave(w)
## Laid out from what came out at the host it would be rounded a second time, and be a grain less.
func test_same_manna() -> void:
	var w := world(true); await frames(2); var again := 0
	for i in 8:
		var s := Sim.new(778610 + i * 7, i % 2, 1 + i % 3, "summer" if i % 2 else ""); s.join(1, "Eve"); if i > 3: s.request(1, "rule", ["manna", "less" if i % 2 else "more"])
		var d := s.welcome(1); d.you = 1; var f := World.field(d, s.terrain); ok(f.reserve == s.spice.reserve or i > 3 and roundi(f.reserve) == roundi(s.spice.reserve), "garden %d: %.4f, %.4f" % [i, f.reserve, s.spice.reserve]); var twice := SpiceField.new(s.terrain, s.spice.reserve, []); again += int(twice.reserve != s.spice.reserve); s.forget()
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
## A sign over a machine shows the good in the same form as everywhere, not by its colour alone.
func test_good_shapes() -> void:
	var c := Control.new(); add_child(c); var drew := []; c.draw.connect(func(): for k in Data.ITEMS: UI.good(c, k, Rect2(0, 0, 18, 18), 0.5); drew.append(k)); c.queue_redraw(); await frames(2); ok(drew.size() == Data.ITEMS.size(), "all of them: %d" % drew.size()); c.free()
	ok(FileAccess.get_file_as_string("res://scripts/client/hud.gd").contains("UI.good(overlay"), "over machines, too")
## Nearly beside the eye a place lands thousands of pixels away. Shapes cannot be drawn there, and twelve that nobody sees would leave none for those in the picture.
func test_signs_in_view() -> void:
	var w := world(true); await frames(3); var h = w.hud; var cam: Camera3D = w.player.cam; var b: Factory.B = null; for q: Factory.B in w.fac.all.values(): if q.data.has("xf"): b = q
	ok(b != null, "something stands there"); w.stuck = {b.id: 1}; w.player.camera_owned = true; var at: Vector3 = b.data.xf.origin + Vector3.UP * (Data.TOP.get(b.type, 2.0) + 1.0); var from := at + Vector3(0, 0, 20)
	cam.look_at_from_position(from, at); ok(h.signs().size() == 1, "in the picture: %s" % [h.signs()])
	cam.look_at_from_position(from, from + Vector3(20, 0, -0.5)); var far: Vector2 = cam.unproject_position(at); ok(not cam.is_position_behind(at) and far.length() > 5000.0 and h.signs().is_empty(), "far beside it: %s, %s" % [far, h.signs()]); leave(w)
## Running and kneeling can be held or pressed once.
func test_press_once() -> void:
	var w := world(); await frames(3); var p := w.player; var pad_: bool = Pad.on; Pad.on = false; p.control = true
	var press := func(k: int): for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k as Key; e.pressed = d; p._unhandled_input(e)
	Settings.v.run_press = 0; Settings.v.kneel_press = 0; press.call(KEY_SHIFT); press.call(KEY_ALT); ok(not p.held("run") and not p.held("kneel"), "held, as ever")
	Settings.v.run_press = 1; Settings.v.kneel_press = 1; press.call(KEY_SHIFT); ok(p.held("run"), "pressed once"); press.call(KEY_SHIFT); ok(not p.held("run"), "and once more"); press.call(KEY_SHIFT); p.latch(1.0, false); ok(p.held("run"), "it waits for you to go"); p.latch(0.5, true); p.latch(0.1, false); ok(p.held("run"), "a change of key is no stop"); p.latch(0.3, false); ok(not p.held("run"), "it ends when you stop")
	press.call(KEY_ALT); ok(p.held("kneel"), "on your knees"); p.latch(0.1, false); ok(p.held("kneel"), "still"); p.latch(0.1, true); ok(not p.held("kneel"), "until you go"); press.call(KEY_ALT); press.call(KEY_ALT); ok(not p.held("kneel"), "or press again"); press.call(KEY_ALT); p.command("jump"); p.latch(0.1, true); ok(not p.held("kneel"), "or jump")
	press.call(KEY_SHIFT); press.call(KEY_ALT); p.pad_let_go(); ok(not p.held("run") and not p.held("kneel"), "a window ends both"); Settings.v.run_press = 0; Settings.v.kneel_press = 0; Pad.on = pad_; leave(w)
## Digging by hand and guarding can be held or pressed once, like running.
func test_press_dig_guard() -> void:
	var w := world(); await frames(3); var p := w.player; var pad_: bool = Pad.on; Pad.on = false; p.control = true; await frames(30)
	var down := func(b: int, d: bool): var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = d; p._unhandled_input(e)
	var press := func(b: int): down.call(b, true); await frames(3); down.call(b, false); await frames(3)
	await press.call(MOUSE_BUTTON_LEFT); ok(not p.lmb, "held, as ever")
	Settings.v.dig_press = 1; await press.call(MOUSE_BUTTON_LEFT); ok(p.lmb and p.anim & 31 == Figures.MINE, "pressed once, you dig"); await press.call(MOUSE_BUTTON_LEFT); ok(not p.lmb, "and once more, you stop")
	await press.call(MOUSE_BUTTON_LEFT); p.pos.x += 0.5; await frames(3); ok(p.lmb, "a step is nothing"); p.pos.x += Data.DIG_LEAVE; await frames(3); ok(not p.lmb, "gone from it, it ends")
	await press.call(MOUSE_BUTTON_LEFT); w._on("hurt", [1, p.pos]); ok(not p.lmb, "a blow ends it")
	await press.call(MOUSE_BUTTON_LEFT); p._take(1); await frames(3); ok(not p.lmb and p.weapon == 1, "a blade ends it")
	await press.call(MOUSE_BUTTON_RIGHT); ok(not p.rmb, "guard held, as ever"); down.call(MOUSE_BUTTON_LEFT, true); await frames(30); down.call(MOUSE_BUTTON_LEFT, false); ok(p.act == Figures.HEAVY, "a held blow is still the slow blade"); await frames(90)
	Settings.v.guard_press = 1; await press.call(MOUSE_BUTTON_RIGHT); ok(p.rmb and p.shields(), "pressed once, the guard is up"); await press.call(MOUSE_BUTTON_RIGHT); ok(not p.rmb, "and once more, down")
	down.call(MOUSE_BUTTON_RIGHT, true); await frames(3); ok(p.guard(p.p2() + Vector2(-sin(p.yaw), -cos(p.yaw)) * 2.0) == "parry", "the first moment of it parries"); down.call(MOUSE_BUTTON_RIGHT, false)
	await press.call(MOUSE_BUTTON_LEFT); ok(not p.rmb and p.act == Figures.LIGHT, "your own blow ends it"); await frames(90)
	await press.call(MOUSE_BUTTON_RIGHT); p.command("roll"); await frames(3); ok(not p.rmb, "a dash ends it"); await frames(60)
	await press.call(MOUSE_BUTTON_RIGHT); p._take(0); await frames(3); ok(not p.rmb, "the blade away, too"); p._take(1); await frames(3)
	p.pad_do("guard", true, "lt"); p.pad_do("guard", false); await frames(3); ok(p.rmb, "by a controller"); p.pad_do("guard", true, "lt"); p.pad_do("guard", false); ok(not p.rmb, "and down"); p.pad_do("guard", true, "lt"); p.pad_let_go(); ok(not p.rmb, "a window ends it")
	p._take(2); p.pad_do("hit", true, "rt"); p.pad_do("hit", false); await frames(3); ok(p.lmb, "a trigger digs on"); p.control = false; await frames(3); ok(not p.lmb, "a window ends it")
	Settings.v.dig_press = 0; Settings.v.guard_press = 0; Pad.on = pad_; leave(w)
## Looking up and down has a measure of its own.
func test_look_up_down() -> void:
	var w := world(); await frames(3); var p := w.player; var turned := func() -> Vector2: p.yaw = 0.0; p.pitch = 0.0; p.turn_by(Vector2(40, 40)); return Vector2(p.yaw, p.pitch)
	var was: Vector2 = turned.call(); Settings.v.sens_y = 2.0; var turn: Vector2 = turned.call(); ok(is_equal_approx(turn.x, was.x) and is_equal_approx(turn.y, was.y * 2.0), "the mouse: %s, %s" % [was, turn]); Settings.v.sens_y = 1.0
	var pad_: bool = Pad.on; var ax := Pad._ax.duplicate(); Pad.on = true; Pad._ax[2] = 0.6; Pad._ax[3] = 0.6; was = Pad.look(0.1); Settings.v.pad_sens_y = 0.5; turn = Pad.look(0.1); ok(is_equal_approx(turn.x, was.x) and is_equal_approx(turn.y, was.y * 0.5), "the stick: %s, %s" % [was, turn])
	Settings.v.pad_sens_y = 1.0; Pad._ax = ax; Pad.on = pad_; leave(w)
## How hard the world is can be chosen when it begins and later in its rules, and everybody pays what the host says.
func test_measures_chosen() -> void:
	var press := func(at: Node, row: String, word: String) -> bool:
		for l: Label in at.find_children("*", "Label", true, false): if l.text == row: for b: Button in l.get_parent().find_children("*", "Button", true, false): if b.text == word: b.pressed.emit(); return true
		return false
	var chosen := func(at: Node, row: String) -> String:
		for l: Label in at.find_children("*", "Label", true, false): if l.text == row: for t: Node in l.get_parent().get_children(): if t.is_in_group("tabs"): return t.find_children("*", "Button", true, false)[t.get_meta("i")].text
		return ""
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); m.go("new", false); await frames(1); ok(Data.MEASURES.keys().all(func(k): return chosen.call(m.panel, Data.MEASURES[k].name) == "Usual"), "a new world is as ever")
	ok(press.call(m.panel, "Raids", "Weak"), "a choice"); await frames(2); ok(m.o.rules.get("raids") == "weak" and chosen.call(m.panel, "Raids") == "Weak" and chosen.call(m.panel, "Serpents") == "Usual", "it shows: %s" % [m.o.rules]); m.free()
	var w := world(true); await frames(3); var h = w.hud; h.open("rules"); await frames(2); ok(press.call(h.win, "Goods to build and research", "Less"), "in the rules of the world"); await frames(2); ok(Net.sim.rules.goods == "less" and chosen.call(h.win, "Goods to build and research") == "Less", "the host has it, and it shows: %s" % [Net.sim.rules]); h.close(); await frames(1)
	w._on("state", Net.sim.slow_state()); var s: Sim = Net.sim; s.gifts = {}; for k in ["smelter", "room", "belt1", "track"]: ok(w.build_cost(k) == s.cost_of(k), "both ask the same for %s: %s, %s" % [k, w.build_cost(k), s.cost_of(k)])
	for k in ["thumpers", "refining"]: ok(w.tech_items(k) == s.tech_items(k) and w.goal_items(["tech", k, "Eve"]) == s.goal_items(["tech", k, "Eve"]), "and for %s, also as a goal" % k)
	ok(w.back(Data.BUILDINGS.smelter.cost) == s.back(Data.BUILDINGS.smelter.cost), "and give back the same"); var had := w.spice.reserve; s.request(1, "rule", ["manna", "more"]); await frames(2); ok(is_equal_approx(w.spice.reserve, s.spice.reserve) and w.spice.reserve > had * 1.4, "more manna for everybody at once: %.0f, %.0f" % [w.spice.reserve, s.spice.reserve])
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; ok(is_equal_approx(d.stats.reserve, w.spice.reserve), "whoever comes later knows it, too"); leave(w)
## How friends are let in: with a code where the world lives on the site, else it can be put there. Nobody reads an address, but for whoever typed one.
func test_invite_page() -> void:
	var w := world(false); await frames(3); var h = w.hud
	var says := func() -> Array: return h.win.find_children("*", "", true, false).filter(func(c): return c is Label or c is Button).map(func(c): return c.text)
	var addresses := func() -> bool: return says.call().any(func(t): return RegEx.create_from_string("\\d+\\.\\d+\\.\\d+\\.\\d+").search(t) != null)
	var was := [Online.world, Account.state, Net._joined, Net.party, Net.online]; Online.world = {}; Account.state = "out"; h.open("invite"); await frames(2); ok("Sign in with RMH Studios" in says.call() and "Open" in says.call(), "not signed in: %s" % [says.call()])
	Account.state = "in"; var till := now() + 3000; while now() < till and not "Put this world online" in says.call(): await get_tree().process_frame
	ok("Put this world online" in says.call(), "the page follows: %s" % [says.call()]); h.close(); await frames(1); Net.party = {id = "x", at = ["203.0.113.9:24545"]}; Net.online = true; h.open("invite"); await frames(2); ok(not addresses.call() and "Open to your network" in says.call(), "open to the network, without an address: %s" % [says.call()]); h.close(); await frames(1); Net.online = was[4]
	Online.world = {id = "w", code = "KQ7M-2XHD", mine = false, locked = false}; h.open("invite"); await frames(2); ok("KQ7M-2XHD" in says.call() and "Copy link" in says.call() and not addresses.call() and not "Put this world online" in says.call(), "a code: %s" % [says.call()]); h.close(); await frames(1); Online.world = {}
	var sim = Net.sim; Net.sim = null; Net._joined = "messiah.example"; h.open("invite"); await frames(2); ok("messiah.example" in says.call() and not addresses.call(), "where you went yourself: %s" % [says.call()]); h.close(); Net.sim = sim
	# only the owner sends people away
	Net.sim.join(2, "Ilyra"); for i in 60: if w.st.players.size() < 2: await get_tree().process_frame
	h.open("crew"); await frames(2); ok(not "Ban" in says.call() and not "Download this world" in says.call(), "in a world of one's own computer: %s" % [says.call()]); h.close(); await frames(1); Online.world = {id = "w", mine = true}; h.open("crew"); await frames(2); ok(not "Ban" in says.call() and "Send away" in says.call(), "whose account it is, is not known yet"); Online._people = {2: "u2"}; till = now() + 3000; while now() < till and not "Ban" in says.call(): await get_tree().process_frame
	ok("Ban" in says.call() and "Send away" in says.call() and "Download this world" in says.call(), "the owner: %s" % [says.call()])
	Online.world.name = "The Long River"; h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "Download this world")[0].pressed.emit(); await frames(2); var f: FileDialog = h.root.get_children().filter(func(x): return x is FileDialog)[0]; ok(f.visible and f.current_file == "The Long River.sav", "it asks where to: %s" % f.current_file); f.canceled.emit(); await frames(2); ok(not is_instance_valid(f), "and is gone again")
	var b: Button = h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "Ban")[0]; b.pressed.emit(); ok(b.text == "Really?", "asked once more"); h.close(); await frames(1)
	Online._people = {}; Online.world = was[0]; Account.state = was[1]; Net._joined = was[2]; Net.party = was[3]; Net.online = was[4]; leave(w)
## Whoever drives is offered the autopilot once it is known, and one on autopilot that stands still says why above itself.
func test_autopilot_told() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var h := s.spawn("harvester", Vector2(30, 60)); h.maxhp = 600.0; h.hp = 600.0; s.techs.erase("autopilot"); w._on("state", s.slow_state())
	var marks := func(state: String) -> Array: h.state = state; w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1); return w.hud._marks().map(func(m): return m[1])
	marks.call("idle"); w.player.vehicle = h.id; w.hud._hint(); ok(not w.hud.hint.text.contains("autopilot"), "not before it is researched"); s.techs.autopilot = true; w._on("state", s.slow_state()); w.hud._hint(); ok(w.hud.hint.text.contains("{auto} autopilot"), "then it is: %s" % w.hud.hint.text); w.player.vehicle = 0
	h.auto = true; ok("No manna left on your fields" in marks.call("idle"), "nothing to dig"); ok("Needs a harvester pad" in marks.call("wait"), "nowhere to go"); w.fac.add("pad", Vector2i(-6, 34), 0); ok("No room to unload" in marks.call("wait"), "all is full"); ok(marks.call("dig") == marks.call("home"), "and nothing while it works"); leave(w)
## Every gauge tells its shader its colour from the start, also one in the colour that a gauge has anyway. Without one the shader draws white, and a full gauge looks empty.
func test_gauge_colour() -> void:
	for c: Color in [UI.BONE, UI.SPICE]:
		var g := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(180, 30), c); ok(g.m.get_shader_parameter("color") == c, "made in %s, drawn in %s" % [c, g.m.get_shader_parameter("color")])
		g.color = UI.BAD; ok(g.m.get_shader_parameter("color") == UI.BAD, "then red"); g.color = c; ok(g.m.get_shader_parameter("color") == c, "and back"); g.free()
	var w := world(); await frames(3); var h = w.hud; for k: String in ["r_hp", "r_sh", "r_pack", "bar", "obj_bar", "prompt_g"]: var g: UI.Gauge = h.get(k); ok(g.m.get_shader_parameter("color") == g.color, "%s is %s, drawn in %s" % [k, g.color, g.m.get_shader_parameter("color")])
	leave(w)
## Every message a host may send, to the world and what stands on the screen.
func test_messages() -> void:
	var w := world(true); await frames(2); var h = w.hud; var p: Vector3 = w.player.pos
	h.on_message("toast", ["Hello", "good"]); h.on_message("toast", ["No", "bad"]); h.on_message("chat", ["Eve", "hi"]); ok(h.find_children("*", "Label", true, false).any(func(l): return l.text.contains("hi")), "chat is shown")
	for i in Data.PROPHECIES.size(): h.on_message("prophecy", i)
	h.on_message("finale", {time = 9000.0, earned = 1e6, kills = 7, made = {plate = 40}}); h._stay(); ok(w.player.control, "and after the end it goes on"); w._on("obj", [3, 0.5]); ok(w.obj == [3, 0.5], "goal"); w._on("hurt", [12.0]); ok(w.hurt > 0.0, "a blow shows"); w._on("died", null); w._on("spawn", p + Vector3(3, 0, 0)); ok(not w.player.dead and w.player.pos == p + Vector3(3, 0, 0), "back on your feet")
	w._on("active", PackedInt32Array()); w._on("stuck", PackedInt32Array([7, -1])); ok(w.stuck == {7: -1}, "stuck"); w._on("look", [9, Look.any(4)]); ok(w.looks.has(9), "a look")
	for i in 40: await get_tree().process_frame
	leave(w)

# ---------------------------------------------------------------- the world
## A building is drawn into the shadows once for each way it moves and not once for each of its materials, and nothing of it is missing there.
func test_one_shadow() -> void:
	var drawn := 0; var dark := 0; var types := Data.BUILDINGS.keys().filter(func(k: String) -> bool: return k != "temple" and ResourceLoader.exists("res://assets/models/%s.glb" % k)); var of := func(m: ShaderMaterial) -> Array: return [m.shader, m.get_shader_parameter("anim"), m.get_shader_parameter("sway")]
	for t: String in types + Array(ResourceLoader.list_directory("res://assets/models")).filter(func(f: String) -> bool: return f.begins_with("trim_")).map(func(f: String) -> String: return f.get_basename()):
		for p: Dictionary in Mats.model(t):
			var ways := []; var seen := 0; var box := AABB(); var mesh: Mesh = p.mesh
			for i in mesh.get_surface_count(): var m: ShaderMaterial = mesh.surface_get_material(i); if not "shadows_disabled" in m.shader.code: seen += 1; if not of.call(m) in ways: ways.append(of.call(m))
			drawn += seen; if p.name == "cloud": continue
			dark += p.shade.get_surface_count() if p.has("shade") else seen; if not p.has("shade"): ok(seen < 2, "%s/%s: set tools/shade_import.gd in its .import file" % [t, p.name]); continue
			var has := []; for i in p.shade.get_surface_count(): has.append(of.call(p.shade.surface_get_material(i)))
			ok(ways.all(func(x: Array) -> bool: return x in has) and has.all(func(x: Array) -> bool: return x in ways), "%s/%s: its shadow moves as it does" % [t, p.name]); box = p.shade.get_aabb(); ok(box.grow(0.02).encloses(mesh.get_aabb()) or seen < mesh.get_surface_count(), "%s/%s: and is as large, %s not %s" % [t, p.name, box, mesh.get_aabb()])
	ok(dark * 3 < drawn, "%d surfaces in the shadows instead of %d" % [dark, drawn])
## All that can be built stands, turns and goes again, and leaves nothing behind.
func test_buildings_seen() -> void:
	var w := world(true); await frames(2); var before := w.fac.all.size(); var id := 1 << 20; var at := Vector2i(60, 60); var ids := []
	for b: String in Data.BUILDINGS:
		if b == "hub" or Data.BUILDINGS[b].kind == "kit": continue
		for r in 4:
			id += 1; at.x += Data.BUILDINGS[b].get("size", 1) + 1; if at.x > 100: at = Vector2i(60, at.y + 7)
			w.placed([id, b, at, r, 1.0, "", ""], false); var q: Factory.B = w.fac.all.get(id); ok(q != null, "%s stands" % b); if q == null: continue
			ids.append(id); ok(w.builds.transform_of(q).is_finite() and not is_zero_approx(w.builds.transform_of(q).basis.determinant()), "%s turned %d" % [b, r]); ok(ResourceLoader.exists("res://assets/models/%s.glb" % w.builds.shape(q)), "%s is drawn as %s" % [b, w.builds.shape(q)])
	for i in 10: w.builds.update(0.1, w.player.pos); await get_tree().process_frame
	for i in ids: w.gone(i, false)
	for i in 30: w.builds.update(0.2, w.player.pos)
	ok(w.fac.all.size() == before, "all gone again: %d, then %d" % [before, w.fac.all.size()]); leave(w)
func test_land_on_map() -> void:
	var w := world(); await frames(2); var h = w.hud; h.open("map"); await frames(2); var said: Array = h.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok("Alive" in said and "Withered" in said, "the map says which is which")
	var a := UI.GROWN.get_luminance(); var b := UI.STRAW.get_luminance(); ok(absf(a - b) > 0.25, "light and dark, too: %.2f, %.2f" % [a, b]); ok(absf(UI.STRAW.h - UI.BAD.h) > 0.08, "and nobody takes it for a raider"); h.close(); leave(w)
## The map grades the fields by name and by light and dark, one layer at a time, and follows who holds them. A spire says its grade.
func test_fertile_on_map() -> void:
	var w := world(); await frames(2); var h = w.hud; var f = w.feature("fertile"); h.open("map"); await frames(2)
	var shown := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	ok("Fertility" in shown.call() and not "Rich" in shown.call(), "off at first, names and all"); f.light(true); await frames(2)
	for g in Data.FERTILE.grades: ok(g.name in shown.call(), "named: %s" % g.name)
	for i in UI.SOILS.size() - 1: var d: float = UI.SOILS[i + 1].get_luminance() - UI.SOILS[i].get_luminance(); ok(d > 0.15, "each step lighter than the one before: %.2f" % d)
	w.feature("land").light(true); ok(not f._lit and not "Rich" in shown.call(), "the land's layer puts it out"); f.light(true); ok(not w.feature("land")._lit, "and this one the land's")
	var rich := Vector2.INF
	for k in 65536: var c := SpiceField.center(k); if w.spice.erg_at(c) == 1 and w.spice.rich_soil(c) > 1.4: rich = c; break
	var px := func() -> Color: f._map = null; f._picture(); return f._map.get_image().get_pixelv(Vector2i((rich + Vector2(1024, 1024)) / 8.0))
	ok(px.call().is_equal_approx(UI.SOILS[3]), "rich ground is drawn so"); ok(f._map.get_image().get_pixel(0, 0).a == 0.0, "nothing where no field is")
	var at := Vector2i((rich / Data.TILE).floor()) - Vector2i.ONE; var b: Factory.B = Factory.B.new(); b.pos = at; b.type = "derrick"; b.size = 2; b.def = Data.BUILDINGS.derrick
	ok(f.word(b) == "Rich ground", "a spire says it: %s" % f.word(b)); ok(f.ghost_word("derrick", rich) == "Rich ground" and f.ghost_word("derrick", Vector2.ZERO) == "" and f.ghost_word("smelter", rich) == "", "and so does its ghost, on a field")
	f.state({held = [1]}); ok(w.spice.fat_at(rich) <= float(Data.FERTILE.held) + 0.0001 and f.word(b) == "Lean ground", "held: %s" % f.word(b)); ok(px.call().is_equal_approx(UI.SOILS[1]), "and drawn so")
	f.state({}); ok(w.spice.fat_at(rich) > 1.4 and px.call().is_equal_approx(UI.SOILS[3]), "freed"); f.light(false); h.close(); leave(w)
## Land in a staged picture is as it would be after a long time with all that stands there.
func test_staged_land() -> void:
	var w := world(); var s: Sim = Net.sim; var film = load("res://tools/trailer/shots.gd").new()
	for q in ["film", "hub", "vista"]:
		s.old_hub(); s.parts.land.fix(1.0); s.parts.land.fix(-1.0)
		if q == "film": film.a = {trailer = film.shots().keys().filter(func(k): return film.shots()[k].get("base"))[0]}; film.prepare(s)
		else: Director.prepare({shot = q, taken = "0.9"})
		var a: PackedByteArray = s.parts.land.nat.bytes(); s.parts.land.settle(); ok(a == s.parts.land.nat.bytes() and a.count(255) < 64500, "%s is at rest, %d places whole" % [q, a.count(255)])
	film.free(); leave(w)
## What you ask for shows at once. The host's word takes its place, or takes it back.
func test_guess() -> void:
	var w := world(true); await frames(2); var g := w.guess; var at := Vector2i(40, 40); var sim: Sim = Net.sim; Net.sim = null   # as a guest
	var had := w.fac.all.size(); g._put(5, "wall", at, 0); ok(w.fac.all.size() == had + 1, "it stands at once"); var temp: int = w.fac.all.keys().max(); ok(temp >= Guess.TEMP, "under a number of its own")
	w._on("badd", [4711, "wall", at, 0, 1.0, "", ""]); ok(w.fac.all.has(4711) and not w.fac.all.has(temp), "the host's takes its place"); ok(w.fac.all.size() == had + 1, "and there is one")
	g._put(9, "smelter", at + Vector2i(6, 6), 0); g.caught_up(8); ok(w.fac.all.size() == had + 2, "not answered yet"); for i in 3: g.caught_up(9 + i)
	ok(w.fac.all.size() == had + 1, "refused: gone again"); Net.sim = sim; leave(w)
## A tablet is paid ticks after the host has heard of it, when all of it is asked and what was laid before it is done. Until then the price stays off the stores you see.
func test_guess_tablet() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("tablets"); var part = s.parts.tablets; s.storage.plate = 9000
	var post := []; s.emit = func(m, d, to = 0): if to in [0, 1]: post.append([m, d])
	var tell := func() -> void: post.append(["state", bytes_to_var(var_to_bytes(s.slow_state()))]); for q in post: w._on(q[0], q[1])
	var clear := func() -> void: tell.call(); post.clear()
	for q in [["Many", 20], ["Few", 1]]: part._add(Pattern.sound({name = q[0], size = Vector2i(30, q[1]), rows = range(30 * q[1]).map(func(i): return ["belt1", i % 30, i / 30, 0, "", ""])})[0], "A")
	clear.call(); for h in part.list: f.bodies[h.id] = Pattern.unpack(part._raw(h))[0]
	var lay := func(id: int, at: Vector2i) -> int:   # asked for and seen as paid. The host has not heard of it
		f.unhang(); w.player.pos = w.terrain.at(Vector2(at) * 2.0); f.hang(id); f.at = at; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; for i in 40: f._ask()
		var count: int = f._states.count(Pattern.FREE); f._wants = true; f._lay(); Net.sim = s; Net.multiplayer.multiplayer_peer = line; return count
	var seen := []; var hear := func(id: int, at: Vector2i) -> void: s.request(1, "tablet_lay", [id, at, 0]); s.players[1].seq = Net.sent
	var run := func(count: int) -> void: for i in count: s.tick(); clear.call(); seen.append(w.st.storage.plate)
	# a large one with a small one behind it
	s.players[1].pos = w.terrain.at(Vector2(80, 80)); var had: int = s.storage.plate; var many: int = lay.call(1, Vector2i(40, 34)); var few: int = lay.call(2, Vector2i(40, 60)); ok(many > 400 and few > 10 and w.st.storage.plate == had - many - few, "paid at once: %d and %d, %d of %d left" % [many, few, w.st.storage.plate, had])
	hear.call(1, Vector2i(40, 34)); hear.call(2, Vector2i(40, 60)); run.call(30); ok(seen.all(func(x): return x == had - many - few), "and never back: %s" % [seen]); ok(s.storage.plate == had - many - few and f._asked.is_empty() and w.guess._spent.is_empty(), "as the host has it: %d" % s.storage.plate)
	# refused: all of it is back, and so it is when nobody answers
	seen.clear(); had = s.storage.plate; many = lay.call(1, Vector2i(40, -60)); ok(many > 100 and w.st.storage.plate == had - many, "again"); s.storage.plate = 10; hear.call(1, Vector2i(40, -60)); s.storage.plate = 10; run.call(6); ok(seen.back() == 10 and f._asked.is_empty() and w.guess._spent.is_empty(), "too dear: %s" % [seen])
	s.storage.plate = had; clear.call(); many = lay.call(1, Vector2i(40, -60)); clear.call(); ok(w.st.storage.plate == had - many, "on its way"); f._let_go(f._asked[0]); ok(w.st.storage.plate == had and w.guess._spent.is_empty(), "nobody has answered: %d of %d" % [w.st.storage.plate, had])
	f.unhang(); s.emit = func(_m, _d, _p = 0): pass; leave(w)
## Mirrored as you see it, from wherever you look, and what hangs is what will stand: turned pieces, none of them a mirror image itself.
func test_tablet_mirrored_light() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("tablets"); var p := w.player; var part = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000
	part._add(Pattern.sound({name = "Mill", size = Vector2i(6, 4), rows = [["port", 0, 0, 0, "0", ""], ["belt1", 1, 0, 0, "", ""], ["belt1", 2, 0, 1, "", ""], ["belt1", 2, 1, 0, "", ""], ["smelter", 3, 0, 0, "plate", ""], ["floor", 0, 3, 0, "", ""], ["panel", 0, 3, 0, "", ""], ["window", 0, 3, 1, "", ""]]})[0], "A")
	var id: int = part.list[-1].id; f.bodies[id] = Pattern.unpack(part._raw(part.list[-1]))[0]; var count: int = f.bodies[id].rows.size(); ok(count == 8, "%d pieces" % count)
	ok(not f.command("mirror") and w.command("mirror") == null and f.turns == 0, "nothing hangs, nothing is mirrored")
	var ask := func() -> void: for i in 20: f._ask()
	for q: Vector2i in [Vector2i(40, 34), Vector2i(40, 60), Vector2i(40, -60), Vector2i(60, 20), Vector2i(-50, 40)]:   # room for it both as it was carved and on its side
		var st := PackedByteArray(); Pattern.check(w.fac, s.techs, Pattern.order(Pattern.way(f.bodies[id], 5).rows), q, st, 0, count)
		f.unhang(); p.pos = w.terrain.at(Vector2(q) * 2.0); s.players[1].pos = p.pos; f.hang(id); f.at = q; ask.call(); if st.count(Pattern.FREE) == count and f._states.count(Pattern.FREE) == count: break
	ok(f.mode == f.HANG and f._states.count(Pattern.FREE) == count, "room for it: %s" % [f._states]); ok(f.hint().contains("{mirror} mirror") and f.pad_mode() == "hang", "it says how"); var plain = f._g; plain.visible = true
	p.yaw = 0.0; ok(w.command("mirror") == f and f.turns == 4 and f._g != plain and f._g.visible and not plain.visible, "left for right, in a light of its own: %d" % f.turns); p.yaw = PI; f.command("mirror"); ok(f.turns == 0 and f._g == plain and plain.visible, "from behind it is the same, so it is back: %d" % f.turns)
	p.yaw = PI * 0.5; f.command("mirror"); ok(f.turns == 6, "from the side the other two change places: %d" % f.turns); f.command("turn"); ok(f.turns == 7, "turned: %d" % f.turns); f.command("turn"); f.command("turn_back"); ok(f.turns == 7, "and back: %d" % f.turns)
	f._wants = true; f.command("mirror"); ok(f.turns == 7, "not what is being laid"); f._wants = false; f.command("turn"); f.command("turn"); ok(f.turns == 5, "a quarter, mirrored: %d" % f.turns); ask.call(); ok(f._states.count(Pattern.FREE) == count, "it has room this way, too: %s" % [f._states])
	# what each piece looks like while it hangs
	var rows: Array = f._way(f.turns).rows; var to: Vector2i = f.at; var hung := []; var stand: Transform3D = f._stand(to, f.turns)
	for r in rows:
		var l = f._g.leaves[r[0]][0]; var k: int = f._g.slot[r[6]] * 16; var b: PackedFloat32Array = l.buf
		hung.append([stand * Transform3D(Vector3(b[k], b[k + 4], b[k + 8]), Vector3(b[k + 1], b[k + 5], b[k + 9]), Vector3(b[k + 2], b[k + 6], b[k + 10]), Vector3(b[k + 3], 0, b[k + 11])), l.xf])
	ok(hung.all(func(h): return signf(h[0].basis.determinant()) == signf(h[1].basis.determinant())), "none is a mirror image")
	var post := []; s.emit = func(m, d, for_ = 0): if for_ in [0, 1]: post.append([m, d])
	f._wants = true; f._lay(); ok(f._asked.size() == 1 and f._asked[0].where == [to, 5], "laid: %d on their way" % f._asked.size()); f.unhang(); ok(f._sides == [null, null] and f._g == null, "both lights are gone")
	for i in 5: s.tick()
	for m in post: w._on(m[0], m[1])
	ok(f._asked.is_empty(), "and the host is through with it"); s.emit = func(_m, _d, _p = 0): pass
	for fac: Factory in [s.fac, w.fac]: var st := PackedByteArray(); Pattern.check(fac, s.techs, rows, to, st, 0, count); ok(st.count(Pattern.SAME) == count, "%s has all of it: %s" % ["the host" if fac == s.fac else "your side", st])
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	for i in count:
		var r: Array = rows[i]; if Pattern.layer(r[0]) >= 0: continue
		var b: Factory.B = w.fac.at(to + Vector2i(r[1], r[2])); if b == null: continue
		var is_: Transform3D = w.builds.transform_of(b) * hung[i][1]; var was: Transform3D = hung[i][0]; ok(flat.call(is_.origin).distance_to(flat.call(was.origin)) < 0.01 and range(3).all(func(j): return flat.call(is_.basis[j]).distance_to(flat.call(was.basis[j])) < 0.01), "%s stands as it hung: %s, %s" % [r[0], was, is_])
	leave(w)
func wipe_dir_(at: String) -> void:
	if not DirAccess.dir_exists_absolute(at): return
	for d in DirAccess.get_directories_at(at): wipe_dir_(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)
## The page: this garden and your own shelf. Keep, carve here, lay from the shelf, rename, move, search.
func find_(w: World, text: String, under: Control = null) -> Array: return (under if under else w.hud.win).find_children("*", "Button", true, false).filter(func(b): return b.text == text and b.is_visible_in_tree())
func slab_(w: World, title_: String) -> Control:
	for e: LineEdit in w.hud.win.find_children("*", "LineEdit", true, false):
		if e.text != title_: continue
		var c: Control = e
		while not c is PanelContainer: c = c.get_parent()
		return c
	return null
func test_tablet_shelf_page() -> void:
	var was := Shelf.dir; Shelf.dir = "user://test_page/"; wipe_dir_("user://test_page"); var w := world(true); await frames(3); var s: Sim = Net.sim; var f = w.feature("tablets"); f.shelf = Shelf.new(); f._tab = 0; f._folder = ""; var part = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000
	var mill := {name = "Mill", size = Vector2i(3, 3), rows = [["belt1", 0, 0, 0, "", ""], ["belt1", 1, 0, 0, "", ""]]}; part._add(Pattern.sound(mill)[0], "Ada"); part._add(Pattern.sound({name = "Oven", size = Vector2i(2, 2), rows = [["belt1", 0, 0, 0, "", ""]]})[0], "Ada"); await seconds(3.0)
	w.player.pos = w.terrain.at(Vector2(80, 80)); s.players[1].pos = w.player.pos; w.hud.open("tablets"); await seconds(0.6)
	ok(find_(w, "Keep").size() == 2, "each can be kept: %d" % find_(w, "Keep").size()); find_(w, "Keep", slab_(w, "Mill"))[0].pressed.emit(); await frames(3)
	ok(f.shelf.all().size() == 1 and FileAccess.file_exists("user://test_page/Mill.txt") and find_(w, "Kept", slab_(w, "Mill")).size() == 1 and find_(w, "Kept")[0].disabled, "kept: %s" % [f.shelf.all().map(func(e): return e.name)])
	# searching
	var search: LineEdit = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; search.grab_focus(); search.edit(); search.text = "ov"; search.text_changed.emit("ov"); await frames(2)
	ok(not slab_(w, "Mill").visible and slab_(w, "Oven").visible and search.is_editing(), "only what fits, and you go on typing")
	f._redraw(); await seconds(0.3); search = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; ok(search.text == "ov" and search.is_editing() and not slab_(w, "Mill").visible, "also when the page is made anew: %s %s" % [search.text, search.is_editing()])
	search.text = ""; search.text_changed.emit(""); search.release_focus()
	# the shelf
	f._turn_to(1); await seconds(0.3); ok(slab_(w, "Mill") != null and slab_(w, "Oven") == null and find_(w, "Carve new").is_empty() and find_(w, "All").is_empty(), "your shelf: no folder yet, nothing to carve")
	var here: Button = find_(w, "In this garden")[0] if find_(w, "In this garden") else null; ok(here != null and here.disabled, "the garden has the very same")
	# renaming, and it is no longer the same
	var title_: LineEdit = slab_(w, "Mill").find_children("*", "LineEdit", true, false)[0]; title_.text = "Press"; title_.focus_exited.emit(); await seconds(0.3); ok(f.shelf.all()[0].name == "Press" and FileAccess.file_exists("user://test_page/Press.txt") and slab_(w, "Press") != null, "renamed: %s" % f.shelf.trouble)
	ok(find_(w, "Carve here").size() == 1 and not find_(w, "Carve here")[0].disabled, "so the garden lacks it"); find_(w, "Carve here")[0].pressed.emit(); await seconds(0.3)
	ok(part.list.size() == 3 and part.list[-1].name == "Press", "carved here: %s" % [part.heads()]); ok(find_(w, "In this garden").size() == 1, "and it says so")
	# moving into a new folder
	find_(w, "Move")[0].pressed.emit(); await frames(3); var into: LineEdit = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "folder")[0]; into.text_submitted.emit("Iron"); await seconds(0.3)
	ok(f.shelf.folders() == ["Iron"] and FileAccess.file_exists("user://test_page/Iron/Press.txt") and find_(w, "All").size() == 1 and find_(w, "Iron").size() == 1, "in a folder of its own: %s %s" % [f.shelf.folders(), f.shelf.trouble])
	find_(w, "Iron")[0].pressed.emit(); await frames(3); ok(f._folder == "Iron" and slab_(w, "Press") != null, "which can be opened")
	search = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; search.text = "iro"; search.text_changed.emit("iro"); ok(slab_(w, "Press").visible, "and found by the folder's name"); search.text = ""; search.text_changed.emit("")
	# lay: the garden has none of it, so it is carved and hangs
	s.request(1, "tablet_erase", [part.list[-1].id]); await seconds(1.5); ok(part.list.size() == 2 and find_(w, "Carve here").size() == 1, "gone from the garden")
	find_(w, "Lay")[0].pressed.emit(); await seconds(1.0); ok(part.list.size() == 3 and f.mode == f.HANG and f._what == part.list[-1].id and w.hud.win == null, "carved here and hung: %d %d" % [part.list.size(), f.mode])
	f.unhang(); w.hud.open("tablets"); await seconds(0.3); find_(w, "Lay")[0].pressed.emit(); await seconds(0.5); ok(part.list.size() == 3 and f.mode == f.HANG, "what is there is hung, not carved twice: %d" % part.list.size()); f.unhang()
	# the garden's list: a new name, and a new pattern
	f._tab = 0; w.hud.open("tablets"); await seconds(0.6); title_ = slab_(w, "Oven").find_children("*", "LineEdit", true, false)[0]; title_.text = "Kiln"; title_.focus_exited.emit(); await seconds(0.3); var oven: Dictionary = part.list[1]; ok(oven.name == "Kiln" and f._head_of(oven.id)[1] == "Kiln" and f.bodies[oven.id].name == "Kiln", "renamed in the garden")
	var at := Vector2i(40, 40); for i in 3: s.fac.add("belt1", at + Vector2i(i, 0), 0); w.placed([9000 + i, "belt1", at + Vector2i(i, 0), 0, 40.0, "", ""], false)
	w.player.pos = w.terrain.at(Vector2(at) * 2.0); s.players[1].pos = w.player.pos; w.hud.close(); f._carve_anew(oven.id); ok(f.mode == f.CARVE, "carving again"); f._frame.rect = Rect2i(at, Vector2i(3, 1)); f._n = 3; f._frame.drawn = true; w.player.control = true; f.release(); await frames(2)
	ok(f.mode == f.NONE and w.hud.win != null and f.bodies[oven.id].rows.size() == 3 and f._head_of(oven.id)[5] == 3, "drawn anew, no name asked, seen at once"); await seconds(2.0); ok(part.list[1].n == 3 and part.list[1].name == "Kiln" and f.bodies[oven.id].rows.size() == 3 and not f._loose.has(oven.id), "and as the host has it")
	w.hud.close(); f._carve_anew(oven.id); f.unhang(); ok(f._redraw_id == 0, "Esc leaves the old one"); await frames(2)
	f._tab = 0; f.shelf = Shelf.new(); wipe_dir_("user://test_page"); Shelf.dir = was; leave(w)
## A lamp takes the place of a tile of track, and leaves it there again: both at once, and back as it was if the host will not have it.
func test_guess_lamp() -> void:
	var w := world(true); await frames(2); var g := w.guess; var sim: Sim = Net.sim; var at := Vector2i(40, 40); var count := 0; for x in range(36, 45): count += 1; w.placed([4700 + count, "track", Vector2i(x, 40), 0, 60.0, "", ""], true)
	var id: int = w.fac.at(at).id; var stock: Dictionary = w.st.storage.duplicate(); var split := func() -> bool: return w.fac.rails.block(39, 40) != w.fac.rails.block(41, 40)
	Net.sim = null; g._put(5, "beacon", at, 0); var b: Factory.B = w.fac.at(at); ok(b.type == "beacon" and b.id >= Guess.TEMP and split.call() and w.builds.posts.has(b.id), "it stands at once"); ok(stock.wire - w.st.storage.wire == Data.BUILDINGS.beacon.cost.wire, "and is paid for")
	g.caught_up(4); ok(w.fac.at(at) == b, "not answered yet"); g.caught_up(5); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id == id and not split.call() and w.builds.posts.is_empty(), "refused: the track is back, %s" % [b.id if b else 0])
	g._put(6, "beacon", at, 0); w._on("badd", [4800, "beacon", at, 0, 60.0, "", ""]); g.caught_up(6); b = w.fac.at(at); ok(b.type == "beacon" and b.id == 4800 and not w.fac.all.has(id) and w.fac.count.beacon == 1 and w.fac.count.track == count - 1, "granted: one lamp")
	g._gone(7, b); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id >= Guess.TEMP and not split.call() and w.builds.posts.is_empty(), "taken down: track at once"); w._on("bdel", [4800, false]); w._on("badd", [4801, "track", at, 0, 60.0, "", ""]); g.caught_up(7); ok(w.fac.at(at).id == 4801 and w.fac.count.track == count and w.fac.count.beacon == 0, "and it is the host's")
	g._put(8, "beacon", at, 0); w._on("bdel", [4801, true]); g.caught_up(8); ok(w.fac.at(at) == null, "what was broken meanwhile does not come back")
	g._put(9, "beacon", Vector2i(38, 40), 0); g._cancel(w.fac.at(Vector2i(38, 40))); ok(w.fac.at(Vector2i(38, 40)).type == "track", "taken down before the host knew of it"); Net.sim = sim; leave(w)
## In a garden with a covenant, with something from the ark: what you see at once is what the host will say.
func test_guess_covenant() -> void:
	var w := world(true); await frames(2); var g := w.guess; var sim: Sim = Net.sim; Net.sim = null; w.covenant = "narrow"; w.st = w.st.duplicate(true); w.st.gifts = {refinery = 1}; w.st.brought = ["refinery"]; w.st.techs = w.st.techs.filter(func(t): return String(t) not in ["refining", "fuel"]); w.st.mods = {price = 0.5, scales = 2.0}
	var had: Dictionary = w.st.storage.duplicate(); g._put(5, "refinery", Vector2i(40, 40), 0); g._put(6, "refinery", Vector2i(46, 40), 0); var b: Factory.B = w.fac.at(Vector2i(40, 40)); ok(b != null and Factory.given(b) and w.fac.at(Vector2i(46, 40)) == null and w.st.storage == had, "the one gift stands, no second, and nothing was paid: %s %s %s" % [b, w.fac.at(Vector2i(46, 40)), w.fac.can_place("refinery", Vector2i(40, 40))])
	ok(w.may_build("refinery") and w.can_make("fuel") and not Data.knows(Data.RECIPES.fuel, w.st.techs), "it can do what it does"); w._on("badd", [4711, "refinery", Vector2i(40, 40), 0, 1.0, "", Factory.GIFT]); b = w.fac.at(Vector2i(40, 40)); ok(b.id == 4711 and Factory.given(b), "the host's"); g._gone(8, b); ok(w.st.storage == had, "taken down it gives nothing")
	g._put(7, "belt1", Vector2i(50, 50), 0); ok(had.plate - w.st.storage.plate == 2 and w.line_cost("belt1", [[Vector2i(1, 1), 0], [Vector2i(2, 1), 0]]) == {plate = 4}, "a stream costs double: %d" % (had.plate - w.st.storage.plate)); w.player.on = 9; w.player.seat = Sim.WALKS; ok(not w.may_build("refinery") and w.build_cost("refinery") == Data.BUILDINGS.refinery.cost, "on a deck no gift counts"); w.player.on = 0; w.player.seat = 0; ok(w.may_build("refinery") and w.build_cost("refinery").is_empty(), "on the ground it does"); w.st.gifts.belt1 = 1; ok(w.line_cost("belt1", [[Vector2i(1, 1), 0], [Vector2i(2, 1), 0]]) == {plate = 2}, "less the gift")
	w.st.gifts = {}; w._on("badd", [4712, "belt1", Vector2i(52, 50), 0, 40.0, "", ""]); w._on("badd", [4713, "belt2", Vector2i(53, 50), 0, 60.0, "", ""]); var over := range(3).map(func(i): return [Vector2i(52 + i, 50), 0]); ok(w.line_cost("belt2", over) == {plate = 2, gear = 4}, "over a slow stream only the difference, over its own kind nothing: %s" % w.line_cost("belt2", over))
	ok(w.value("plate") == 1.25 and w.value("tooth") == 150.0, "prices"); Net.sim = sim; w.covenant = ""; leave(w)
## Under every covenant the market shows what the next one of it will bring, sold before or not.
func test_market_covenant() -> void:
	for id: String in ["", "swords", "giants"]:
		var w := world(true); var s: Sim = Net.sim; s.covenant = id; s.mods_changed(); w.covenant = id; s.fac.add("mast", Vector2i(60, 60), 0); w.st = s.slow_state(); w.hud.open("market"); await frames(40); ok(w.st.price.is_empty() and w.hud.win != null, "nothing was sold yet"); if w.hud.win == null: leave(w); continue
		var seen := 0; for l: Label in w.hud.win.find_children("*", "Label", true, false):
			var k: Variant = Data.ITEMS.find_key(Data.ITEMS.values().filter(func(d): return d.name == l.text).pop_back()); if k == null: continue
			seen += 1; var row := l.get_parent(); var said: Array = row.find_children("*", "Label", true, false).map(func(q): return q.text); ok("◎ %.2f" % s.price(k) in said, "%s, %s brings %.2f: %s" % [id, k, s.price(k), said]); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge): ok(is_equal_approx(g.value, 1.0), "%s: a full bar, %.2f" % [k, g.value])
		ok(seen > 10, "%d goods" % seen); w.covenant = ""; leave(w)
## A field and a table: how high the crops stand, what the use key says and does there, and a feast that shows and makes you quick.
func test_farm() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("farm"); var p := w.player; p.control = true; p.dead = false; var at := Vector2i(60, 60); var id := 1 << 20; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes())
	for q in [["field", at], ["hive", at + Vector2i(4, 0)], ["fold", at + Vector2i(7, 0)], ["table", at + Vector2i(0, 5)]]: id += 1; w.placed([id, q[0], q[1], 0, 9.0, "", ""], false)
	var b: Factory.B = w.fac.of("field")[0]; var hive: Factory.B = w.fac.of("hive")[0]; var fold: Factory.B = w.fac.of("fold")[0]; var table: Factory.B = w.fac.of("table")[0]; var pack := func(x: Dictionary) -> void: w.my_stat()[3] = x
	var row := func(built: Factory.B, high: int, ripe: int) -> PackedByteArray: var r := PackedByteArray(); r.resize(Farm.ROW); r.encode_u32(0, built.id); r[4] = high; r[5] = ripe; return r
	ok(b.data.full == f.SOWN and is_equal_approx(w.builds._state(b.id).r, f.SOWN), "sown and low"); f.swift(row.call(b, 255, 7)); for i in 90: f.step(0.02)
	ok(is_equal_approx(b.data.full, 1.0) and b.data.ripe == 7 and is_equal_approx(w.builds._state(b.id).r, 1.0), "it stands as high as the host says: %s" % b.data.full); f.swift(row.call(b, 250, 7)); ok(absf(b.data.full - 250.0 / 255.0) < 0.001, "small steps at once")
	f.swift(PackedByteArray([1, 2, 3])); f.swift(row.call(table, 9, 9)); ok(table.data.get("full", 0.0) == 0.0 and not table.data.has("ripe"), "nonsense is passed over")
	# what the key does there
	p.pos = w.terrain.at(b.center()); pack.call({}); var t: Dictionary = f.offer(b); ok(t.get("use", "") == "tend" and t.text == "Harvest 7 wheat", "ripe: %s" % t); p.pos = w.terrain.at(b.center() + Vector2(30, 0)); ok(f.offer(b).is_empty() and f.word(b) == "7 ripe", "from afar one only sees it: %s" % f.word(b)); p.pos = w.terrain.at(b.center())
	pack.call({plate = w.pack_max()}); ok(f.offer(b) == {text = "Wheat field   7 ripe, your pack is full"}, "no room: %s" % f.offer(b)); pack.call({plate = w.pack_max() - 3}); ok(f.offer(b).text == "Harvest 3 wheat", "room for three"); pack.call({plate = 5})
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null   # as a guest
	t = f.offer(b); t.b = b; ok(f.use(t) and w.my_stat()[3] == {plate = 5, wheat = 7}, "in the pack at once: %s" % w.my_stat()[3]); ok(f.offer(b).is_empty(), "once is enough"); f.swift(row.call(b, 255, 7)); ok(b.data.ripe == 0, "what the host said before counts no more")
	for i in 90: f.step(0.02)
	ok(is_equal_approx(b.data.full, f.SOWN), "cut: %s" % b.data.full); f.swift(row.call(b, 90, 0)); w.stuck = {b.id: Data.IDX.water}; ok(f.offer(b).get("text", "") == "Water", "dry: %s" % f.offer(b)); w.stuck = {}; w.builds.active = {b.id: true}; ok(f.offer(b).is_empty(), "it grows, there is nothing to do")
	p.pos = w.terrain.at(fold.center()); w.stuck = {fold.id: Data.IDX.wheat}; w.st.storage.wheat = 0; ok(f.offer(fold).get("text", "") == "Feed", "out of the pack"); pack.call({}); ok(f.offer(fold).is_empty(), "nothing to feed them"); w.st.storage.wheat = 9; ok(f.offer(fold).get("use", "") == "tend", "out of the stores"); w.stuck = {}
	ok(f.blossoms(hive) == 1 and f.word(hive) == "1 of 4 blossoms", "a hive says what it lacks: %s" % f.word(hive)); f.swift(row.call(hive, 80, 0)); ok(hive.data.full == 1.0 and f.hum(w.terrain.at(hive.center())).size() == 3, "bees about it"); w.gone(b.id, false); ok(f.word(hive) == "no blossoms within 20 m", "none left: %s" % f.word(hive)); f.swift(row.call(hive, 80, 0)); for i in 60: f.step(0.02)
	ok(hive.data.full == 0.0 and f.hum(w.terrain.at(hive.center())).is_empty(), "they stay at home")
	# a feast
	p.pos = w.terrain.at(table.center() + Vector2(0, 4)); w.st.storage.merge({bread = 1, wine = 5, honey = 5, fish = 0}, true); ok(f.offer(table) == {text = "Feast table   needs 2 bread"}, "too little: %s" % f.offer(table)); w.st.storage.bread = 5; t = f.offer(table); ok(t.get("use", "") == "feast" and t.text == "Eat" and t.cost == Data.FEAST.cost, "there is enough")
	t.b = table; f.use(t); ok(w.st.storage.bread == 3 and w.st.storage.wine == 4 and w.st.storage.honey == 4, "out of the stores at once: %s" % w.st.storage.bread); ok(f.offer(table) == {text = "You have already eaten here"}, "one meal each"); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	var me: String = w.my_stat()[1]; ok(f.pace() == 1.0 and f.might() == 1.0 and not f._gauge.visible, "not yet"); ok(f.on("feast", [me, table.id, 1]) and table.data.full == 1.0, "the table is laid"); f.state({fed = {me: 600.0, "B": 9.0}, tables = [table.id]}); f.step(0.5)
	ok(f._gauge.visible and w.hud.keep_vitals and f._left.text == "9:59" and f.pace() == Data.FEAST.pace and f.might() == Data.FEAST.might, "it does you good: %s" % f._left.text); f.state({fed = {me: 750.0}, tables = [table.id]}); f.step(0.0); ok(is_equal_approx(f._ring.value, 1.0), "more with a friend")
	w.feature("fruit").state({curses = {toil = 50.0}}); w.feature("fruit").step(0.1); f.state({}); f.step(0.1); ok(not f._gauge.visible and w.hud.keep_vitals and f.pace() == 1.0 and table.data.full == 0.0, "over, the curse stays"); w.feature("fruit").state({}); w.feature("fruit").step(0.1); f.step(0.1); ok(not w.hud.keep_vitals, "nothing left on the sill")
	f._t += 9.0; f.state({}); ok(f.offer(table).get("text", "") == "Eat", "and there may be another")
	# with the real rules
	var o: Factory.B = s.fac.add("vineyard", at + Vector2i(-6, 0), 0); w.placed([o.id, "vineyard", o.pos, 0, 9.0, "", ""], false); o.out = {grape = 9}; s.players[1].pos = w.terrain.at(o.center()); s.players[1].pack = {}; p.pos = s.players[1].pos; s.parts.farm._n = 0; f.swift(s.parts.farm.swift(s.players[1])); var v: Factory.B = w.fac.all[o.id]; pack.call({}); t = f.offer(v); t.b = v
	ok(t.get("text", "").begins_with("Harvest 9 grapes"), "what is ripe there: %s" % t); f.use(t); ok(s.players[1].pack == {grape = 9} and o.out.is_empty() and o.inv.get("water", 0) == 3 * Data.FARM.tend, "picked and watered: %s %s" % [s.players[1].pack, o.inv]); leave(w)
## Fishing: what the use key offers at the water, a net that takes who swims under it, a line that waits for a bite, and feet that frighten.
func test_fishing() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("fish"); var F := Data.FISH; var p := w.player; p.control = true; p.dead = false; s.techs.fishing = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes()); w.st.techs = s.techs.keys(); w.my_stat()[3] = {}; s.players[1].pack = {}
	var i := 0; for k in f.nat.len(): if f.nat.lies(k).y < 7.0: i = k; break
	var c: Vector2 = f.nat.at(i); var cell: int = f.nat.cell(i); var stand := func(far: float) -> void: p.pos = Vector3(c.x + far, f._sea + 0.5, c.y); p.vel = Vector3.ZERO; p.ground_speed = 0.0; p.swims = false; s.players[1].pos = p.pos; p.cam.global_position = p.pos + Vector3.UP * 1.5
	var look := func(at: Vector2) -> Dictionary: var o := Vector3(p.pos.x, f._sea + 2.0, p.pos.z); return f.aim(o, (Vector3(at.x, f._sea, at.y) - o).normalized())
	stand.call(4.0); f.step(0.3); ok(f.nat.count(i) == F.full, "a full shoal: %d" % f.nat.count(i)); var t: Dictionary = look.call(c); ok(t.get("use", "") == "fish_net" and t.has("late"), "a net from close by: %s" % t); stand.call(12.0); t = look.call(c); ok(t.get("use", "") == "fish_cast", "a line from further off: %s" % t); stand.call(40.0); ok(look.call(c).is_empty(), "too far")
	stand.call(4.0); w.st.techs = []; ok(look.call(c).is_empty(), "nobody knows how"); w.st.techs = s.techs.keys(); w.my_stat()[3] = {plate = w.pack_max()}; ok(look.call(c).text == "Your pack is full", "no room"); w.my_stat()[3] = {}
	# the net falls where one threw it, and takes who is under it then
	t = look.call(c); ok(f.use(t) and f._nets.size() == 1 and look.call(c).is_empty(), "it flies"); var count := 0; for k in 40: count = f.nat.under(i, c, F.wide) if f._nets and f._nets[0][3] < f.FLY else count; f.step(0.02)
	ok(count > 0 and s.players[1].pack.get("fish", 0) == mini(count, F.haul) and f.nat.away(i) and ceilf(f.low[cell]) == float(mini(count, F.haul)), "%d were under it, %s in the pack" % [count, s.players[1].pack]); ok(look.call(c).is_empty(), "the others have fled")
	for k in 100: f.step(0.1)
	ok(not f.nat.away(i) and f._nets.is_empty() and f._spare_fish.size() >= 9, "they are back, the net is put away")
	# a line
	stand.call(12.0); t = look.call(c); var had: int = s.players[1].pack.get("fish", 0); ok(f.use(t) and f.busy() and s.parts.fish.lines.has(1), "it is out"); f.step(1.0); ok(f._corks.multimesh.visible_instance_count == 1, "one sees the cork"); f._line.wait = 0.01; f.step(0.02); ok(f._line.bite > 0.0 and f.aim(Vector3.ZERO, Vector3.DOWN).text == "Pull it in", "a bite")
	ok(f.press() and s.players[1].pack.fish == had + 1 and f.busy(), "caught, and out again"); f._line.wait = 0.01; f.step(0.02); f.step(F.pull + 0.1); ok(f._line.bite <= 0.0 and f._line.wait > 1.0, "missed, the next one comes"); f.press(); ok(not f.busy() and not s.parts.fish.lines.has(1), "pulled for nothing, it is in"); f.use(look.call(c)); stand.call(60.0); f.step(0.1); ok(not f.busy(), "gone away from it")
	# feet
	stand.call(4.0); for k in 100: f.step(0.1)
	ok(not f.nat.away(i), "whoever stands frightens nobody"); p.ground_speed = 7.0; f.step(0.3); ok(f.nat.away(i), "whoever runs does"); f.on("fish", [2, cell, 2, c, false, 5.0]); ok(f.low[cell] == 5.0 and f._nets.size() == 1, "a friend throws"); f.state({lines = {1: [cell, c], 2: [cell, c]}}); ok(f.lines.keys() == [2], "your own line you know better"); leave(w)
## A boat: got into from the bank, rowed and never onto land, fished from without taking aim, seen under a friend, and left onto the bank.
func test_boat_view() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("boats"); var fish = w.feature("fish"); var B := Data.BOAT; var p := w.player; p.control = true; p.dead = false; s.techs.fishing = true; s.techs.boat = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes()); w.st.techs = s.techs.keys(); w.my_stat()[3] = {}; s.players[1].pack = {}
	var i := -1; for k in fish.nat.len(): if NativeFish.deep(fish.nat.cell(k)) and i < 0: i = k
	var c: Vector2 = fish.nat.at(i); var e := s.spawn("boat", c + Vector2(9, 0)); e.maxhp = B.hp; e.hp = B.hp; e.state = "idle"; e.y = s.terrain.level; p.pos = Vector3(e.pos.x + 3.0, e.y - 1.0, e.pos.y); s.players[1].pos = p.pos; await seconds(0.5)
	ok(w.ents.view.has(e.id) and w.ents.view[e.id].node.position.distance_to(Vector3(e.pos.x, e.y, e.pos.y)) < 0.3, "it floats"); p._aim(); ok(p.target.get("text", "") == "Row the boat", "offered, also to a swimmer: %s" % p.target); p.command("use"); await seconds(0.3); ok(p.vehicle == e.id and e.driver == 1 and f.aboard() and w.busy() == f and p.pad_mode() == "row", "aboard")
	# the deep: a line without taking aim, no net
	p.vpos = c + Vector2(5, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.2); f.step(0.02); ok(f._have.get("use", "") == "fish_cast" and "cast a line" in f.hint(), "a line at once: %s" % f.hint()); f.press(); ok(fish.drawn(), "it is out"); await seconds(0.2); ok(s.parts.fish.lines.has(1), "the host knows"); fish._line.t = 2.0; fish._line.wait = 0.01; fish.step(0.02); ok("pull it in" in f.hint(), "a bite"); f.press(); await frames(2)
	ok(s.players[1].pack == {deepfish = 1} and w.my_stat()[3].get("deepfish", 0) == 1, "a fish of the deep: %s" % s.players[1].pack); fish._take_in()
	# the great fish: it draws the boat, and gives in
	var g: int = fish.nat.len() - 1; var gc: Vector2 = fish.nat.at(g); s.players[1].pack = {}; p.vpos = gc + Vector2(12, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.3); f.step(0.02); ok(f._have.get("i", -1) == g, "it is within reach: %s" % f._have)
	if f._have.get("i", -1) == g:
		f.press(); f.release(); fish._line.t = 2.0; fish._line.wait = 0.0; await frames(2); ok(fish.bites(), "it bites"); f.press(); ok(not fish.fights().is_empty(), "and is on"); f.release(); var was := p.vpos; await seconds(4.0)
		ok(p.vpos.distance_to(was) > 0.5 and ("let go" in f.hint() or "Hold" in f.hint()), "it draws the boat: %.1f m, %s" % [p.vpos.distance_to(was), f.hint()]); if fish.fights(): fish.fights().merge({force = 0.001, strain = 0.0, runs = false, left = 9.0}, true)
		f.press(); await seconds(0.3); f.release(); ok(s.players[1].pack == {greatfish = 1} and not fish.drawn(), "landed: %s" % s.players[1].pack)
	p.vpos = c + Vector2(5, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.2)
	# rowing against every bank there is
	var off := -INF; for k in 1600: var r: PackedFloat32Array = f.row(1.0, 1.0 if k % 400 < 60 else 0.0, 0.05); p.vpos = Vector2(r[0], r[1]); p.vyaw = r[2]; p.vspd = r[3]; off = maxf(off, w.terrain.height(r[0], r[1]) - s.terrain.level); ok(r[4] == s.terrain.level or k, "on the water")
	ok(off < -B.draft * 0.5 and p.vpos.distance_to(c) > 12.0, "80 s of rowing, never on land: %.2f, %.0f m" % [off, p.vpos.distance_to(c)])
	# out again: onto the bank where there is one, else into the water
	w.ents.ride.take(p.vpos, p.vyaw, e.y); p.vspd = 0.0; var bank: Vector3 = f.ashore(p.vpos); p.command("use"); await seconds(0.3); ok(p.vehicle == 0 and e.driver == 0 and (not bank.is_finite() or p.p2().distance_to(Vector2(bank.x, bank.z)) < 1.5), "out: %s %s" % [bank, p.pos]); var o := Vector2.INF
	for k in fish.nat.len(): if fish.nat.lies(k).y < 6.0: o = fish.nat.at(k); break
	ok(f.ashore(o).is_finite() and not w.terrain.wet(f.ashore(o).x, f.ashore(o).z) and not f.ashore(c).is_finite(), "a bank is found"); leave(w)
## The camp of the merchants: what you are offered in each state, the 20 out of your pack at once, and the old camp, which stays until you are away from it.
func test_merchants() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var part = s.parts.caravan; var f = w.feature("caravan"); var till := func() -> void: for i in 300: if not part.at.is_finite(): part._look()   # one lot a second, flat rock that nobody holds is rare
	till.call()
	var p := w.player; p.control = true; p.dead = false; ok(part.at.is_finite(), "there is a camp"); var at: Vector2 = part.at; part.last = ""; f.state(part.state()); ok(f.stands == at and f._camp.visible, "and it stands there"); ok(f._camp.position.distance_to(w.terrain.at(at)) < 1.2, "on the ground")
	ok(w.statics.any(func(q): return q[0] == "merchants") and w.fac.kept(at), "rays see it, and nothing can be built on it")
	var front := func(q: Vector2, d: float) -> void: var o: Vector3 = f._camp.transform * Vector3(0, 0, -d); p.pos = w.terrain.at(Vector2(o.x, o.z)); ok(absf(p.p2().distance_to(q) - d) < 0.6, "before it")
	var look := func() -> Dictionary: var o := p.pos + Vector3.UP * 1.65; return f.aim(o, (f._camp.transform * Vector3(0, 1.1, 0) - o).normalized())
	var pack := func(x: Dictionary) -> void: w.my_stat()[3] = x; s.players[1].pack = x.duplicate()
	front.call(at, 4.0); s.players[1].pos = p.pos; pack.call({}); w.st.price = {}; ok(look.call() == {use = "", text = "Bring 20 of one thing"}, "nothing in the pack: %s" % look.call())
	pack.call({refined = 19}); ok(look.call().get("text", "") == "Bring 20 of one thing", "19 are too few")
	s.glut.refined = s.depth("refined"); w.st = s.slow_state(); pack.call({refined = 25, plate = 30}); var t: Dictionary = look.call(); var price_now := s.price("refined"); var to: float = Caravan.lifted(price_now, s.value("refined"), s.cost_mul(), 1)
	ok(t.get("use", "") == "sample" and t.get("item", "") == "refined" and t.text == "Give 20 refined manna  ◎ %.2f → %.2f" % [price_now, to] and to > price_now, "the one with the most to gain: %s" % t)
	ok(f.aim(p.pos + Vector3.UP * 1.65, Vector3.UP).is_empty(), "not while you look away"); f.last = "refined"; pack.call({refined = 25}); ok(look.call() == {use = "", text = "They have refined manna. Bring another thing"}, "the same again: %s" % look.call()); f.last = ""
	w.st.price.refined = s.value("refined") * Data.CARAVAN.high; ok(look.call().get("text", "") == "Nothing you carry can rise in price", "at its best: %s" % look.call()); w.st = s.slow_state(); pack.call({refined = 25})
	front.call(at, 8.0); ok(look.call().is_empty(), "too far"); front.call(at, 4.0)
	# as a guest: at once, and only once
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; t = look.call(); f.use(t); ok(w.my_stat()[3] == {refined = 5}, "out of the pack at once: %s" % [w.my_stat()[3]]); ok(look.call().is_empty(), "they have had it"); w.my_stat()[3] = {refined = 45}; f.use(t); ok(w.my_stat()[3] == {refined = 45}, "a second press does nothing")
	f.step(f.WAIT + 0.1); ok(look.call().get("use", "") == "sample", "the host never heard of it: they would take it still"); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	# the host has it: they have moved on, what you see stays
	pack.call({refined = 25}); s.request(1, "sample", ["refined"]); ok(is_equal_approx(s.price("refined"), to), "the price is what was said: %.2f, %.2f" % [s.price("refined"), to]); till.call(); var next: Vector2 = part.at; ok(next != at and s.players[1].pack == {refined = 5}, "they moved on"); f.state(part.state())
	ok(f.at == next and f.stands == at and f._camp.visible and look.call().is_empty(), "the old camp is still there and offers nothing"); ok(w.fac.kept(next) and not w.fac.kept(at), "only the new place is kept free"); ok(f.marks().is_empty(), "no mark on the old one")
	p.pos = w.terrain.at(at + Vector2(80, 0)); f.step(0.1); ok(f.stands == at, "80 m away it still stands"); p.pos = w.terrain.at(at + Vector2(100, 0)); f.step(0.1); ok(f.stands == next and w.statics.filter(func(q): return q[0] == "merchants").size() == 1, "out of sight it is at the new place, once")
	p.pos = w.terrain.at(next + Vector2(100, 0)); ok(f.marks().size() == 1 and f.marks()[0][1] == "Merchants", "a mark from 100 m"); p.pos = w.terrain.at(next + Vector2(0, 300)); ok(f.marks().is_empty(), "none from 300 m")
	# you walk around what stands there, and to the table
	for i in 24: var q: Vector2 = next + Vector2.from_angle(i * TAU / 24.0) * 3.0; var r: Vector2 = f.round(q, 0.3); ok(r.is_finite() and r.distance_to(q) < 1.6, "%d: moved %.2f m" % [i, r.distance_to(q)])
	var ass: Vector3 = f._camp.transform * Vector3(3.35, 0, 0.35); ok(f.round(Vector2(ass.x, ass.z), 0.3).distance_to(Vector2(ass.x, ass.z)) > 0.4, "not through an ass"); var rug: Vector3 = f._camp.transform * Vector3(0, 0, -1.2); ok(f.round(Vector2(rug.x, rug.z), 0.3).is_equal_approx(Vector2(rug.x, rug.z)), "the rug is free")
	# on the map
	w.hud.open("map"); await frames(3); ok(w.hud.win != null, "the map with them on it"); w.hud.close()
	var dots := [0]; f.map(w.hud.radar, func(_q): dots[0] += 1; return Vector2.INF); ok(dots[0] == 1, "one dot")
	f.state({}); ok(not f._camp.visible and not f.stands.is_finite() and f.marks().is_empty() and not w.fac.kept(next) and not w.statics.any(func(q): return q[0] == "merchants"), "gone with the garden"); f.on_map(null, Callable(), 1.0); f.map(null, Callable()); ok(f.round(next, 0.3) == next, "nothing in the way")
	leave(w)
## Above its value a price has a longer bar, and never one that is drawn beyond its end.
func test_market_above_full() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); s.glut.refined = -s.depth("refined") * log(Data.CARAVAN.high); w.st = s.slow_state(); w.hud.open("market"); await frames(40); ok(w.hud.win != null, "the market")
	var seen := 0; var plain := 0.0; if w.hud.win: for l: Label in w.hud.win.find_children("*", "Label", true, false):
		if l.text not in [Data.ITEMS.refined.name, Data.ITEMS.plate.name]: continue
		var row := l.get_parent(); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge):
			seen += 1; ok(g.value <= 1.0, "%s: %.2f" % [l.text, g.value]); ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "%s fits: %.0f of %.0f" % [l.text, row.get_combined_minimum_size().x, row.size.x])
			if l.text == Data.ITEMS.plate.name: plain = g.size.x
			else: ok(absf(g.size.x - 112.5) < 1.0 and "◎ %.2f" % (s.value("refined") * 1.25) in row.get_children().filter(func(q): return q is Label).map(func(q): return q.text), "125 %%: %.0f wide" % g.size.x)
	ok(seen == 2 and is_equal_approx(plain, 90.0), "both seen: %d, %.0f" % [seen, plain]); leave(w)
## Numbers that are typed: how much of a good "All" leaves, and what a port leaves, beside its quick choices.
func test_typed_numbers() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); s.storage = {plate = 500}; s.goals = [["build", "smelter", "Ada"]]; w.st = s.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); await frames(40)
	var need: int = s.cost_of("smelter").plate; var row: Control = w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.text == Data.ITEMS.plate.name)[0].get_parent(); var e: LineEdit = row.get_children().filter(func(q): return q is LineEdit)[0]; var all: Button = row.get_children().filter(func(q): return q is Button and q.text == "All")[0]
	ok(e.text == "0" and "+%d" % need in row.find_children("*", "Label", true, false).map(func(l): return l.text), "what the goal takes stands beside it"); ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "it fits: %.0f of %.0f" % [row.get_combined_minimum_size().x, row.size.x])
	e.grab_focus(); e.text = "1x20"; e.text_changed.emit(e.text); ok(e.text == "120", "only figures: " + e.text); all.pressed.emit(); ok(s.hoard == {plate = 120} and s.storage.plate == 120 + need, "typed and sold at once: %s, %s" % [s.hoard, s.storage]); w.st = s.slow_state(); w.hud._live(); ok(all.disabled, "nothing to spare")
	s.hoard = {plate = 7}; w.st = s.slow_state(); w.hud._live(); ok(e.text == "7", "a friend changed it"); w.hud.close()
	var b := s.fac.add("port", Vector2i(30, 30), 0); if not w.fac.all.has(b.id): w.fac.all[b.id] = b
	var field := func() -> LineEdit: return w.hud.win.find_children("*", "LineEdit", true, false)[0]
	w.hud.open_machine(b); await frames(3); e = field.call(); ok(e.text == str(Data.PORT_KEEP[1]), "as every new one"); e.grab_focus(); e.text = "345"; e.text_submitted.emit("345"); await frames(3); ok(Factory.keeps(b) == 345 and field.call().text == "345", "Enter: %d" % Factory.keeps(b))
	var tabs: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "200"); ok(tabs.size() == 1, "the quick ones are still there"); e = field.call(); e.grab_focus(); e.text = "9"; tabs[0].pressed.emit(); await frames(3); ok(Factory.keeps(b) == 200 and field.call().text == "200", "the button counts, not what stood there half typed: %d" % Factory.keeps(b))
	e = field.call(); e.grab_focus(); e.text = ""; e.text_submitted.emit(""); ok(Factory.keeps(b) == 200, "nothing typed is not 0"); e.grab_focus(); e.text = "77"; w.hud.close(); await frames(3); ok(Factory.keeps(b) == 77 and w.hud.win == null, "closing keeps it: %d" % Factory.keeps(b)); leave(w)
## What the market says a sale brings is what the host pays for it, the buttons say it, and a fallen price says when it is back.
func test_market_sums() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); var y: Years = s.parts.years; var f = w.feature("years"); var k: String = y.goods[0] if y.goods else "glass"
	var cases := {fresh = func(): pass, glut = func(): s.glut[k] = s.depth(k) * 1.3, above = func(): s.glut[k] = -s.depth(k) * 0.2, late = func(): s.spice.nat.extracted = s.spice.reserve * 7.0; s.glut[k] = 40.0, lean = func(): y.goods = [k, "gear"]; y.phase = "lean"; y.thin = 0.5; y.time_left = 500.0; s.glut[k] = 90.0}
	for c: String in cases:
		cases[c].call(); f.state(y.state()); w.st = s.slow_state()
		for count: int in [1, 50, 500]:
			var was := s.glut.duplicate(); var told := w.sale(k, count); var off: float = 0.001 * s.depth(k) * (1.0 - exp(-count / s.depth(k))) + 1e-6; var paid := s.market_sell(k, count); s.glut = was
			ok(absf(told - paid) <= off and is_equal_approx(w.depth(k), s.depth(k)), "%s, %d: %f told, %f paid" % [c, count, told, paid])
	y.phase = ""; f.state({}); s.spice.nat.extracted = 0.0; s.glut = {plate = s.depth("plate")}; s.storage = {plate = 30, gear = 5}; s.goals = []; s.hoard = {gear = 5}; w.st = s.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); await frames(40)
	var row := func(k_: String) -> Control: return w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.text == Data.ITEMS[k_].name)[0].get_parent()
	var sells := func(k_: String) -> Array: return row.call(k_).get_children().filter(func(q): return q is Button and q.has_meta("sum"))
	var said := func(k_: String) -> Array: return sells.call(k_).map(func(b): return b.get_meta("sum").text)
	var sum := func(count: int) -> String: return "◎ %.1f" % w.sale("plate", count)
	ok(said.call("plate") == [sum.call(1), sum.call(30), sum.call(30), sum.call(30)], "plates: %s" % [said.call("plate")])
	ok(said.call("gear")[3] == "" and sells.call("gear")[3].disabled and not sells.call("gear")[0].disabled, "all of the gearsets are kept: %s" % [said.call("gear")])
	var back := func(k_: String) -> String: var g: Control = row.call(k_).get_children().filter(func(q): return q is UI.Gauge)[0]; return (g.find_children("*", "Label", false, false)[0] as Label).text
	var full: float = w.price_back("plate"); ok(absf(full - Data.MARKET_RECOVERY * log(100.0)) < 2.0 and back.call("plate") == "back in %d min" % ceili(full / 60.0) and back.call("gear") == "", "%.0f s: %s" % [full, back.call("plate")])
	for i in int(full) - 5: s._second()
	ok(s.price("plate") < s.value("plate") * (1.0 - Data.MARKET_BACK), "not yet"); for i in 30: s._second()
	ok(s.price("plate") >= s.value("plate") * (1.0 - Data.MARKET_BACK), "back when it was said: %f" % s.price("plate"))
	s.storage = {}; w.st = s.slow_state(); w.hud._live(); ok(sells.call("plate").all(func(b): return b.disabled) and said.call("plate") == ["", "", "", ""] and back.call("plate") == "", "nothing to sell: %s" % [said.call("plate")])
	ok(row.call("plate").get_combined_minimum_size().x <= row.call("plate").size.x + 0.5, "it fits")
	y.goods = ["elixir", "steel"]; y.phase = "lean"; y.time_left = 500.0; f.state(y.state()); s.storage = {elixir = 99999, steel = 99999, plate = 99999}; s.goals = [["build", "smelter", "Ada"]]; s.hoard = {elixir = 99999, plate = 99999}; w.st = s.slow_state(); w.hud._rebuild(); await seconds(0.5)
	var rows: Control = w.hud.scroller.get_child(0); var room: float = 976.0 - w.hud.scroller.get_v_scroll_bar().get_combined_minimum_size().x
	ok(rows.get_combined_minimum_size().x <= room, "nor in lean years with the longest of everything: %.0f of %.0f" % [rows.get_combined_minimum_size().x, room]); leave(w)
## Goals from three windows, their order, and the card on the screen.
func test_goal_list() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.level = 3; s.techs = {}; s.storage = {}; s.credits = 0.0; w.st = s.slow_state(); var h = w.hud; var words := func(c: Control) -> Array: return c.find_children("*", "Label", true, false).map(func(l): return l.text)
	h._aim("tech", "refining"); h._aim("buy", "harvester"); h._aim("build", "study"); ok(s.goals.size() == 3 and h.pin_card.visible and Data.TECHS.refining.name in words.call(h.pin_card) and "Then Manna harvester, Scriptorium" in words.call(h.pin_card), "the first, and what comes then: %s" % [words.call(h.pin_card)])
	h.open("research"); await frames(40); var press := func(t: String) -> void: h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == t)[-1].pressed.emit()
	press.call("First"); ok(s.goals[0][1] == "study" and Data.BUILDINGS.study.name in words.call(h.pin_card), "to the front: %s" % [s.goals]); press.call("Drop"); ok(s.goals.map(func(g): return g[1]) == ["study", "refining"], "dropped: %s" % [s.goals]); h.close()
	h._aim("build", "study"); h._aim("tech", "refining"); h._aim("buy", "harvester"); ok("Research %s first" % Data.TECHS.harvester.name in words.call(h.pin_card), "why it waits: %s" % [words.call(h.pin_card)]); h._aim("buy", "harvester"); ok(s.goals.is_empty() and not h.pin_card.visible, "none left")
	h.pages.build.cat = Data.CATS.find(Data.BUILDINGS.study.cat); h.open("build"); await frames(40); ok(h.win.find_children("*", "Button", true, false).any(func(q): return q.has_meta("also")), "flags: %s" % [h.pages.build.cat]); var card: Button = h.win.find_children("*", "Button", true, false).filter(func(q): return q.has_meta("also"))[0]; card.get_meta("also").pressed.emit(); ok(s.goals.size() == 1 and s.goals[0][0] == "build" and h.win != null and card.get_meta("also").tooltip_text == "Drop goal", "the flag on a card, and the menu stays open: %s" % [s.goals]); h.close(); leave(w)
## A dream waits: beds say so. It stands before the eyes of the dreamer, not over a window nor over news, and is read again from the beginning after one.
## The year on this side: the host says which season it is, the look glides into it, and what one reads says the same as the host's rules.
func test_seasons() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("seasons"); var G: float = Data.SEASONS.glide
	ok(f.now == "spring" and f.left == 3 and f.weights == Vector4(1, 0, 0, 0), "a world begins in spring: %s %d %s" % [f.now, f.left, f.weights])
	s.parts.land.fix(1.0); var at := Vector2i(60, 60); var id := 1 << 20; for q in [["field", at], ["fold", at + Vector2i(7, 0)], ["generator", at + Vector2i(14, 0)]]: id += 1; w.placed([id, q[0], q[1], 0, 9.0, "", ""], false)
	w.set_process(false); f.state({now = "winter", left = 2, ice = true}); var field: Factory.B = w.fac.of("field")[0]; var fold: Factory.B = w.fac.of("fold")[0]
	ok(f.weights == Vector4(1, 0, 0, 0), "not at once"); f.step(G * 0.5); ok(f.weights.is_equal_approx(Vector4(0.5, 0, 0, 0.5)) and is_equal_approx(f.winter(), 0.5), "half way: %s" % f.weights); f.step(G); ok(f.weights == Vector4(0, 0, 0, 1), "there: %s" % f.weights); ok(w.garden._iced == 1.0 and w.year == f.weights and w.garden.rush == 1.0, "the garden shows it")
	ok(f.fallow(field) and not f.fallow(fold) and f.thirst("generator") == 1.5 and f.thirst("reactor") == 1.0 and f.title() == "Winter", "what rests and what eats more")
	var farm = w.feature("farm"); ok("rests in winter" in farm.word(field) and not "rests" in farm.word(fold), "%s / %s" % [farm.word(field), farm.word(fold)]); w.stuck = {field.id: -7}; ok(w.trouble(field) == "rests in winter" and w.hud.signs().is_empty(), "it says so, and no sign stands over it all winter")
	f.hello({now = "autumn", left = 1}); ok(f.weights == Vector4(0, 0, 1, 0), "at once for whoever comes in: %s" % f.weights); ok(w.garden._iced == 0.0, "no ice in autumn"); w.set_process(true); w.stuck = {}
	s.days = 9; await seconds(1.5); ok(f.now == "winter" and f.left == 3 and s.parts.seasons.state().ice, "the host's word: %s %d" % [f.now, f.left]); ok("Winter" in w.hud.clock.text, "beside the clock: " + w.hud.clock.text)
	w.hud.open("seasons"); await frames(3); var read: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok("Winter" in read and "3 days left" in read and Data.SEASONS.rows.spring.say in read, "the journal: %s" % read); w.hud.close()
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w.free(); w = World.new(); add_child(w); w.setup(d); f = w.feature("seasons"); ok(f.now == "winter" and f.weights == Vector4(0, 0, 0, 1), "joining in the middle: %s %s" % [f.now, f.weights]); leave(w)
func test_dream_seen() -> void:
	var w := world(true); await frames(2); var f = w.feature("years"); w.set_process(false); w.player.dead = false
	f.state({sleep = true}); ok(f.sleep and f.phase == "" and w.season("glass") == 1.0, "it waits")
	ok(w.feature("village").DO.bed[1] == "Make this bed yours", "what a bed says otherwise")
	f.state({}); ok(not f.sleep, "it waits no longer"); ok(not f._label.visible and not f._veil.visible, "nothing to be seen")
	w._on("dream", [["glass", "gear"], [0, 1]]); w.hud.banner.visible = false; w.hud.win = null; w.hud.toast("News"); f.step(0.01); ok(not f._label.visible, "first the news"); for x in w.hud.toasts.get_children(): x.free()
	f.step(0.01); ok(f._label.visible and f._veil.visible and Verses.DREAMS.glass[0] in f._label.text and Verses.DREAMS.gear[1] in f._label.text, "the dream: %s" % f._label.text)
	f.step(3.0); ok(is_equal_approx(f._label.modulate.a, 1.0) and f._veil.color.a > 0.3 and f._veil.mouse_filter == Control.MOUSE_FILTER_IGNORE, "clear to read"); ok(f._long() > 10.0 and f._long() < 30.0, "%.0f s to read it" % f._long())
	w.hud.open("stores"); f.step(0.1); ok(w.hud.win != null and not f._label.visible and f._dream != "", "not over a window"); w.hud.close(); w.hud.win = null; f.step(0.01); ok(f._label.visible and f._t < 0.1, "and from the beginning")
	w.hud.banner.visible = true; f.step(0.1); ok(not f._label.visible, "nor over news"); w.hud.banner.visible = false; w.player.dead = true; f.step(0.1); ok(not f._label.visible, "nor for the dead"); w.player.dead = false
	f.step(0.01); for i in 300: f.step(0.1)
	ok(f._dream == "" and not f._label.visible and not f._veil.visible, "gone when it was read"); w.set_process(true); leave(w)
## The prompt of a bed on the ground while a dream waits.
func test_dream_bed() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("years"); var p := w.player; var y: Part = s.parts.years; y.wait = 1e9
	var c := Vector2i(60, 60); while s.fac.at(c) or not s.terrain.is_rock(c.x * 2.0 + 1.0, c.y * 2.0 + 1.0): c.x -= 1
	s.request(1, "build", ["bed", c, 0]); await frames(4); if w.fac.at(c) == null: var b: Factory.B = s.fac.add("bed", c, 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false)
	var at := Vector2(c) * 2.0 + Vector2.ONE; p.control = true; p.dead = false; p.weapon = 0; p.build = ""
	var look := func() -> String:
		for i in 6: p.pos = w.terrain.at(at + Vector2(0, 2.2)); p.yaw = 0.0; p.pitch = -0.75; await get_tree().process_frame
		return p.target.get("text", "")
	var said: String = await look.call(); ok(said.begins_with("Make this bed yours"), "as ever: %s" % said)
	s.fac.load_made({glass = 1000, gear = 1000, plate = 1000})
	y.wait = 0.0; f.state(y.state()); ok(f.sleep, "the host says that one waits: %s" % y.state()); said = await look.call(); ok(said.begins_with("Sleep here"), "a dream waits: %s" % said)
	p.command("use"); await seconds(2.5); ok(y.phase == "told" and f.phase == "told", "and it is dreamed: %s, %s" % [y.phase, f.phase]); ok(f._dream != "", "by you"); said = await look.call(); ok(said.begins_with("Take up a calling"), "once, and the bed is yours now: %s" % said); leave(w)
## The market says who dreamed what, then which years these are, and marks the two goods. No bar grows past its end.
func test_market_years() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); var y: Part = s.parts.years; var f = w.feature("years"); y.goods = ["glass", "steel"]; y.signs = [0, 1]; y.who = "Dana"
	for phase in ["", "told", "fat", "lean"]:
		y.phase = phase; y.time_left = 500.0; w.st = s.slow_state(); f.state(y.state()); w.hud.open("market"); w.hud.pages.market.tab = 0; w.hud._rebuild(); await frames(40); ok(w.hud.win != null, "the market"); if w.hud.win == null: break
		var ls: Array = w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()); var all: Array = ls.map(func(l): return l.text); var head: String = {told = "Dana dreamed", fat = "Seven fat years", lean = "Seven lean years"}.get(phase, "")
		ok(all.any(func(t): return "Dana dreamed" in t) == (phase != "") and (head == "" or head in all), "%s: %s" % [phase, all.slice(0, 14)]); ok(all.any(func(t): return t.ends_with(" left")) == (phase in ["fat", "lean"]), "how long, once it began")
		var word: String = {fat = "plenty", lean = "famine"}.get(phase, ""); ok(all.count("plenty") + all.count("famine") == (2 if word else 0) and (word == "" or all.count(word) == 2), "%s: the goods are named only when it is so" % phase); if word: ok(all.find(Data.ITEMS.glass.name) < all.find(Data.ITEMS.plate.name) and all.find(Data.ITEMS.steel.name) < all.find(Data.ITEMS.raw_spice.name), "and stand on top")
		for l: Label in ls:
			if l.text not in [Data.ITEMS.glass.name, Data.ITEMS.steel.name, Data.ITEMS.plate.name]: continue
			var k: String = Data.ITEMS.find_key(Data.ITEMS.values().filter(func(d): return d.name == l.text)[0]); var row := l.get_parent(); ok("◎ %.2f" % s.price(k) in row.get_children().filter(func(q): return q is Label).map(func(q): return q.text), "%s %s sells for %.2f" % [phase, k, s.price(k)])
			ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "%s fits: %.0f of %.0f" % [l.text, row.get_combined_minimum_size().x, row.size.x]); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge): ok(g.size.x <= 90.0 * Data.CARAVAN.high + 0.5 and g.value <= 1.0, "%s %s: a bar of %.0f" % [phase, k, g.size.x])
		for k in Data.ITEMS: ok(is_equal_approx(w.season(k), s.season(k)), "%s %s: both say the same" % [phase, k]); ok(is_equal_approx(f.deep(k), y.deep(k)), "%s %s: and how much of it is wanted" % [phase, k])
		w.hud.close()
	# what the merchants could do is what the host lets them do, and time goes on between two words of the host
	y.phase = "fat"; f.state(y.state()); w.st = s.slow_state(); var c = w.feature("caravan"); ok(is_equal_approx(c.price("glass"), s.price("glass")) and is_equal_approx(c.worth("glass"), s.value("glass") * Data.YEARS.fat), "in fat years: %.2f" % c.worth("glass"))
	y.phase = "lean"; y.time_left = 500.0; y.thin = Data.YEARS.thin; f.state(y.state()); ok(f.deep("glass") == Data.YEARS.thin and f.deep("plate") == 1.0, "less of it is wanted"); ok(is_equal_approx(c.worth("glass"), s.value("glass")), "in lean years: %.2f" % c.worth("glass")); f.step(2.0); ok(is_equal_approx(f.left, 498.0), "%.1f s left" % f.left); f.state({}); ok(f.phase == "" and w.season("glass") == 1.0 and f.mark("glass") == "", "over"); leave(w)
## The day is as long in the sky as with the host.
func test_day_covenant() -> void:
	for k: float in [1.0, 3.0]:
		var w := world(); await frames(2); w.st.mods = {day = k}; w.sky.clock = 0.4; w.st.clock = 0.4; w._process(0.1); var step := 0.1 / 1440.0 / k; ok(absf((w.sky.clock - 0.4) / (step * exp(-0.06)) - 1.0) < 0.02, "%.0f times: %.4f of a second in its day" % [k, (w.sky.clock - 0.4) * 1440.0]); leave(w)
## What the build menu says of track under a covenant that makes it cheaper, and the card of the guide when a step is left out.
func test_words_covenant() -> void:
	ok(Data.about("track", "").begins_with("The price is for 2 tiles") and Data.about("track", "narrow").begins_with("The price is for 4 tiles") and Data.about("silo", "narrow") == Data.BUILDINGS.silo.desc, Data.about("track", "narrow"))
	var w := world(true); w.covenant = "narrow"; w.hud.open("build"); w.hud.pages.build.cat = Data.CATS.find("Logistics"); w.hud._rebuild(); await frames(40); ok(w.hud.win.find_children("*", "Button", true, false).any(func(b): return b.tooltip_text == Data.about("track", "narrow")), "in the menu"); w.hud.close(); w.covenant = ""
	var was: bool = Settings.v.guide; Settings.v.guide = true; w.hud._step = Data.step("raid"); w.hud._done_t = 0.0; w.obj = [Data.step("raid"), 0.0]; w.hud._card_now(); w.obj = [Data.step("auto"), 0.0]; w.hud._card_now(); ok(w.hud.obj_text.text == Pad.say(Data.OBJECTIVES[Data.step("raid")].text), "what was done is told, not what was left out: " + w.hud.obj_text.text); Settings.v.guide = was; leave(w)
func test_effects() -> void:
	var w := world(); await frames(2); var p: Vector3 = w.player.pos
	for k: String in Fx.BURSTS: w.fx.burst(k, p); ok(w.fx._pool.has(k) and w.fx._pool[k].any(func(e): return e.position == p), "burst " + k)
	w.fx.sparks(p); w.fx.beam(p, p + Vector3(0, 0, 9), Color.WHITE); w.fx.flash(p, Color.WHITE, 2.0, 5.0, 0.1); var was := w.fx.get_child_count(); for i in 60: w.fx.update(0.05)
	ok(w.fx.beams.any(func(q): return q[1] < 0.0) and w.fx.get_child_count() <= was, "nothing piles up"); ok((w.fx.beams + w.fx.lights).all(func(q): return not q[0].visible), "beams and flashes go out"); leave(w)
## Nothing may show when a field of plants goes from one mesh to the next: each holds all that the shader still draws of any plant in it, see Levels.
func test_levels_of_plants() -> void:
	for count: String in Levels.KINDS:
		var all := Levels.of(count); var t := all.map(func(m: ArrayMesh) -> int: return range(m.get_surface_count()).reduce(func(a: int, i: int) -> int: return a + m.surface_get_array_index_len(i), 0) / 3)
		ok(all.size() == Levels.KINDS[count].steps.size() and range(1, t.size()).all(func(i: int) -> bool: return t[i] < t[i - 1]) and t[-1] < 400, "%s, each plainer than the one before: %s" % [count, t])
		var how: Dictionary = Levels.KINDS[count]; for k in range(1, how.steps.size()): var d := Levels.from(how, k); ok(minf(Levels.share(d, 1.0), 1.0) <= how.steps[k].x + 1e-3, "mesh %d holds all that is seen from %.1f on" % [k, d])
	var w := world(); var g := w.garden; var cam := get_viewport().get_camera_3d(); var bad := 0; var seen := {}; var fields := 0
	for i in 12:
		var at: Vector3 = w.terrain.at(Vector2(120, 90) + Vector2.from_angle(i) * i * 30.0) + Vector3.UP * (2.0 + 9.0 * (i % 4)); cam.global_position = at; g.update(at + Vector3(20.0 * (i % 3), 0, 0), 0.016, true); var near := Levels.reach(cam); var drawn := {}
		for k: Vector3i in g._f:
			if k.x != 3 and not Garden.TREES.has(k.x): continue
			for j in g._f[k].nodes.size():
				var m: MultiMeshInstance3D = g._f[k].nodes[j]; var v: PackedFloat32Array = m.get_meta("v"); var step := Levels.of(g._f[k].names[j]).find(m.multimesh.mesh as ArrayMesh); var span: Vector4 = m.get_instance_shader_parameter("span"); fields += 1
				for a in range(0, v.size(), 12):
					var o := Vector3(v[a + 3], v[a + 7], v[a + 11]) + m.position; var far := o.distance_to(g._mid); if far < span.y or far >= span.w: continue
					var spot := Vector2i(roundi(o.x * 10.0), roundi(o.z * 10.0)); seen[step] = true; if k.x != 3: drawn[spot] = drawn.get(spot, 0) + 1
					if step > 0 and minf(Levels.share(o.distance_to(at), near * Levels.KINDS[g._f[k].names[j]].near, Levels.whole(g._f[k].names[j]).y), 1.0) > Levels.KINDS[g._f[k].names[j]].steps[step].x + 1e-3: bad += 1
		ok(drawn.size() > 300 and drawn.values().all(func(c: int) -> bool: return c == 1), "%d trees, each drawn by one layer" % drawn.size())
	@warning_ignore("integer_division")
	ok(bad == 0 and seen.size() >= 6, "no mesh lacks what should be seen: %d, steps %s" % [bad, seen.keys()]); ok(fields / 12 < 1800, "%d fields at a time" % (fields / 12)); leave(w)
func test_levels_of_plain_models() -> void:
	var w := world(); var t := w.tv; var was := Levels.now; var l: Array = t.lying.filter(func(q): return q[3] == 0 and q[1] > 20)[0]; var at: Vector3 = l[4]; var count := []
	for d: float in [0.0, 300.0, 600.0, 5000.0]: t.update(at + Vector3(d + 64.0, 5, 0), 0.016); count.append(l[0].visible_instance_count)
	ok(count[0] >= count[1] and count[1] > count[2] and count[2] >= count[3] and count[3] == 0, "small stones go first: %s of %d" % [count, l[1]])
	var z: PackedFloat32Array = t._sizes[l[0]]; var up := z.duplicate(); up.sort(); ok(z == up and z[0] < 0.0, "the largest comes first")
	var a := GeometryInstance3D.new(); w.add_child(a); Levels.between(a, 100.0, 0.0); Levels.turn(2.0, get_tree()); ok(a.visibility_range_begin == 200.0 and a.visibility_range_end == 0.0, "a long lens sends the plain one further out")
	Levels.turn(was, get_tree()); ok(is_equal_approx(a.visibility_range_begin, 100.0 * was), "and back"); a.free(); leave(w)
func test_garden_seen() -> void:
	var w := world(); var c: Vector3 = w.terrain.at(Vector2(120, 90)); w.garden.update(c, 0.016, true); var a := w.garden.census(c); ok(a.size() > 8 and a.values().all(func(x): return x[0] > 0), "something grows: %s" % a)
	w.garden.shake(c, 8.0, 1.0); for i in 30: w.garden.update(c + Vector3(i, 0, 0), 0.05); w.pool.update(0.05, c)
	ok(w.pool.deep(c) >= 0.0 and is_finite(w.pool.deep(c)), "depth of water"); w.garden.update(c, 0.1, true); await frames(1); var kids := w.garden.get_child_count(); for i in 6: w.garden.update(c + Vector3(400.0 * (i % 2), 0, 0), 0.1, true); await frames(1)
	w.garden.update(c, 0.1, true); await frames(1); ok(w.garden.get_child_count() <= kids * 1.2, "walking about piles nothing up: %d, then %d" % [kids, w.garden.get_child_count()]); leave(w)
## Microseconds, the best of many: the neighbours on this machine say nothing about it.
func _cheapest(q: Callable) -> float:
	var best := INF; for i in 25: var t := Time.get_ticks_usec(); q.call(); best = minf(best, Time.get_ticks_usec() - t)
	return best
## Thorns stand where the host says, over their streams whichever way these turn, and go with them. Yours goes at once, and comes back when the host never heard of your blow.
func test_thorns_seen() -> void:
	@warning_ignore("integer_division")
	var w := world(); await frames(2); var f = w.feature("land"); var at := Vector2i(150, 60); var ids := PackedInt32Array(); var none := PackedInt32Array(); for i in 40: ids.append((1 << 20) + i); w.placed([ids[i], "belt1", at + Vector2i(i % 20, i / 20 * 2), 0, 1.0, "", ""], false)
	var seen := func() -> Array: var k: Array = f._row.keys(); k.sort_custom(func(x, y): return f._row[x][0] < f._row[y][0]); return k   # in the order of their rows
	var right := func() -> bool: var k: Array = seen.call(); return f._mm.multimesh.visible_instance_count == k.size() and range(k.size()).all(func(i): return f._row[k[i]][0] == i and f._row[k[i]][1].is_equal_approx(f._place(k[i])))
	w._on("thorns", [ids, none]); await frames(2); ok(seen.call().size() == 40 and right.call(), "all of them: %d" % seen.call().size())
	var paces := func(id: int) -> Array: return [w.fac.pace(id), w.builds.belt_view.pace(id)]   # by the rules here, and as the view of the goods has it
	w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(ids[8]) == [0.5, 0.5], "goods under one go at half pace: %s" % [paces.call(ids[8])])
	var had: Array = seen.call(); w._on("thorns", [none, PackedInt32Array([had[0]])]); await frames(2); ok(seen.call() == [had[39]] + had.slice(1, 39) and right.call(), "one goes, the last one takes its place and no other row changes")
	# its stream turns, another is laid over one, one is taken away
	var was: Transform3D = f._row[ids[5]][1]; w._on("bupd", [ids[5], 1, 1.0, "", "", 2, 0]); await frames(2); ok(not f._row[ids[5]][1].is_equal_approx(was) and right.call(), "it turns with its stream"); ok(paces.call(ids[5]) == [0.5, 0.5], "which stays as slow")
	w.placed([1 << 21, "belt2", w.fac.all[ids[6]].pos, 0, 1.0, "", ""], false); await frames(2); ok(not ids[6] in seen.call() and right.call(), "another stream in its place has none"); w._on("thorns", [PackedInt32Array([1 << 21]), PackedInt32Array([ids[6]])]); await frames(2); ok(1 << 21 in seen.call() and right.call(), "until one grows there"); w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(1 << 21) == [0.5, 0.5] and paces.call(ids[6]) == [1.0, -1.0], "the slow one is the new one: %s, %s" % [paces.call(1 << 21), paces.call(ids[6])])
	w.gone(ids[7], false); await frames(2); ok(not ids[7] in seen.call() and right.call(), "nor has one that is gone")
	# a blow. The host refuses all of them without a word, as it does with the dead
	Net.sim.players[1].dead = 1e9; var a := w.terrain.at(w.fac.all[ids[30]].center() + Vector2(0, 1.2)); var many: int = seen.call().size()
	f.blow(a + Vector3(0, 0, 0.5), Vector3(0, 0, 1), 1); ok(seen.call().size() == many, "nothing behind you"); f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(not ids[30] in seen.call() and not f.stands(ids[30]) and seen.call().size() == many - 1 and right.call(), "the one before you, at once"); ok(paces.call(ids[30]) == [0.5, 0.5], "goods wait for the host's word")
	f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(seen.call().size() == many - 2, "then the next one beside it"); f.blow(a, Vector3(0, 0, -1), 3); await frames(1); ok(seen.call().size() == many - 3, "and what is left in reach: %d" % (many - seen.call().size()))
	w._on("thorns", [none, PackedInt32Array([ids[30]])]); ok(paces.call(ids[30]) == [1.0, 1.0], "then they rush on: %s" % [paces.call(ids[30])]); f.step(f.TRUST - 0.5); ok(seen.call().size() == many - 3, "it stays away while the host may be on its way"); f.step(1.0); ok(seen.call().size() == many - 1 and not ids[30] in seen.call() and right.call(), "refused: the others stand again, the one he cleared does not")
	# as many as are ever shown, and more: a stroke and a change cost no more than with a few
	@warning_ignore("integer_division")
	var row := PackedInt32Array(); for i in 560: row.append((1 << 22) + i); w.placed([row[i], "belt1", Vector2i(-260 + i % 100, 150 + i / 100 * 2), 0, 1.0, "", ""], false)
	var hit := func() -> void: f.blow(a + Vector3(0, 0, 60), Vector3(0, 0, -1), 1)
	var pick := []; var turn := func() -> void: var one := PackedInt32Array([pick.pop_back()]); w._on("thorns", [none, one]); f.step(0.001); w._on("thorns", [one, none]); f.step(0.001)
	pick.assign(seen.call()); var few := [_cheapest(hit), _cheapest(turn)]; w._on("thorns", [row, none]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "%d of %d are shown" % [seen.call().size(), f.thorns.size()]); pick.assign(seen.call()); var lots := [_cheapest(hit), _cheapest(turn)]
	print("  a stroke ", few[0], " us, among 512 thorns ", lots[0], ", a change ", few[1], ", ", lots[1]); ok(lots[0] < few[0] * 3.0 + 40.0, "a stroke among them: %.0f us, %.0f before" % [lots[0], few[0]]); ok(lots[1] < few[1] * 3.0 + 60.0, "a change: %.0f us, %.0f before" % [lots[1], few[1]])
	w._on("thorns", [none, PackedInt32Array(seen.call().slice(0, 20))]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "where some go, those that waited come: %d" % seen.call().size())
	f.hello({thorns = PackedInt32Array([ids[2], 77])}); await frames(2); ok(seen.call() == [ids[2]] and right.call(), "greeted anew: %s" % [seen.call()]); ok(w.fac.hindered.keys() == [ids[2]] and paces.call(ids[2]) == [0.5, 0.5] and paces.call(ids[8]) == [1.0, 1.0], "and nothing else is slow"); leave(w)
## Whoever stands on a thorn cuts it with a real blow, though the lunge and the stream carry them past its middle before the blade lands.
func test_thorn_underfoot() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var mid: Factory.B
	for i in 9: var b := s.fac.add("belt1", Vector2i(-10, 10 + i), 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); if i == 4: mid = b
	await frames(4); var c := mid.center(); p.control = true; p.weapon = 1
	for heavy: bool in [false, true]: for look: float in [0.0, PI * 0.5, PI]: for past: float in [0.0, 0.4, 0.9]:
		l._thorn(mid.id); w._on("thorns", [PackedInt32Array([mid.id]), PackedInt32Array()]); p.pos = w.terrain.at(c + Vector2(-sin(look), -cos(look)) * past); p.vel = Vector3.ZERO; p.act = 0; p.yaw = look; p.body_yaw = look; p.grounded = true
		await frames(2); p.attack(heavy); var t := now(); while f.stands(mid.id) and now() - t < 1500: await frames(1)
		ok(not f.stands(mid.id), "%s blow, looking %.1f, %.1f m past its middle" % ["a slow" if heavy else "a quick", look, past]); await frames(3); ok(not l.thorns.has(mid.id), "and the host knows"); l.clear([mid.id]); w._on("thorns", [PackedInt32Array(), PackedInt32Array([mid.id])])
	leave(w)
## A fast stream carries whoever stands on it metres on before the blade lands: what stood before them when they swung goes all the same.
func test_thorn_carried() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var mid: Factory.B
	for i in 9: var b := s.fac.add("belt2", Vector2i(-10, 10 + i), 1); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); if i == 2: mid = b
	await frames(4); var c := mid.center(); p.control = true; p.weapon = 1; var far := 0.0
	for heavy: bool in [false, true]: for from: float in [1.2, 1.8, 2.4]:
		l._thorn(mid.id); w._on("thorns", [PackedInt32Array([mid.id]), PackedInt32Array()]); p.pos = w.terrain.at(c + Vector2(0, from)); p.vel = Vector3.ZERO; p.act = 0; p.yaw = 0.0; p.body_yaw = 0.0; p.grounded = true; p.attack(heavy)
		while p._due >= 0.0: await frames(1)
		far = maxf(far, p.p2().distance_to(c)); await frames(3); ok(not f.stands(mid.id) and not l.thorns.has(mid.id), "%s blow from %.1f m, landed at %.1f m" % ["a slow" if heavy else "a quick", from, p.p2().distance_to(c)]); l.clear([mid.id])
	ok(far > Data.LAND.thorn.reach, "it did carry them out of reach: %.1f m" % far); leave(w)
## A thorn on a stream that lies hidden under another, as in worlds of older versions, and one the host knows nothing of: whatever is seen can be cut, and stays away.
func test_thorn_hidden() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var at := Vector2i(-10, 14); var none := PackedInt32Array(); p.control = true; p.weapon = 1
	var lay := func(type: String) -> Factory.B: var b := s.fac.add(type, at, 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); return b
	var swing := func() -> void: p.pos = w.terrain.at(Vector2(at) * 2.0 + Vector2(1.0, 2.4)); p.vel = Vector3.ZERO; p.act = 0; p.yaw = 0.0; p.body_yaw = 0.0; p.grounded = true; await frames(2); p.attack(false); await seconds(0.8)
	var low: Factory.B = lay.call("belt1"); var over: Factory.B = lay.call("crate"); ok(s.fac.all.has(low.id) and s.fac.at(at) == over, "a stream under a crate"); s._kill_building(over, false); await frames(2); var top: Factory.B = lay.call("belt1"); await frames(2)
	ok(s.fac.at(at) == top and w.fac.at(at).id == top.id and w.fac.all.has(low.id), "and then under another stream"); l._thorn(low.id); w._on("thorns", [PackedInt32Array([low.id]), none]); await frames(2); ok(f._row.has(low.id), "its thorn is seen")
	await swing.call(); ok(not f._row.has(low.id) and not l.thorns.has(low.id), "one blow clears it"); await seconds(f.TRUST + 0.5); ok(f._row.is_empty(), "for good")
	w._on("thorns", [PackedInt32Array([top.id]), none]); await swing.call(); ok(f._row.is_empty(), "one that only you see"); await seconds(f.TRUST + 0.5); ok(f._row.is_empty() and not f.thorns.has(top.id), "does not come back either")
	s.fac.load_from([]); ok(not s.fac.all.has(low.id) and s.fac.all.has(top.id) and s.fac.at(at) == top, "a world that is opened has no hidden streams")
	leave(w)
## The light changes slowly the whole day, never by a jump, and there is always some.
func test_day() -> void:
	var w := world(); await frames(1); var last := Vector3.ZERO; var worst := 0.0; var dark := 9.0
	for i in 721:
		@warning_ignore("standalone_ternary")
		w.sky.clock = fposmod(i / 720.0, 1.0); w.sky.update(); var d: Vector3 = w.sky.sun_dir(); ok(d.is_finite() and absf(d.length() - 1.0) < 0.01, "a direction at %d" % i) if i % 60 == 0 else null
		if i > 0: worst = maxf(worst, last.angle_to(d))
		last = d; dark = minf(dark, w.sky.env.ambient_light_energy + w.sky.sun.light_energy)
	ok(dark > 0.7, "dark at some hour: %.2f" % dark)
	ok(worst < deg_to_rad(3.0), "the sun jumps by %.1f degrees" % rad_to_deg(worst)); leave(w)
## Without a graphics card that traces, asking for rays changes nothing.
## The water of the flood as you meet it: it rises by itself between two words of the host, carries you, and nothing drives or stands in it.
func test_flood_swim() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; ok(w.fac.water == -INF and w.garden.level == w.terrain.level, "no flood yet"); Stage.flood(s, 1000.0); w.stat(2)
	var until := func(q: Callable, sec := 4.0) -> bool:
		var till := now() + int(sec * 1000.0); while now() < till and not q.call(): await get_tree().process_frame
		return q.call()
	ok(await until.call(func(): return f.now == Flood.RAIN), "told"); await seconds(1.0); var y: float = Data.flood_level(s.parts.flood.t, w.terrain.level); ok(absf(w.fac.water - y) < 0.1 and absf(w.garden.water.position.y - w.fac.water) < 0.001 and absf(w.garden.nat.level - w.garden.level) < 0.001, "as high as there: %.2f %.2f" % [w.fac.water, y])
	ok(absf(f.ship.position.y - (w.fac.water - Data.ARK.draft)) < 0.15 , "the ark swims on it: %.2f" % (w.fac.water - f.ship.position.y))
	w.rt._build(); w.rt._frame(); ok(absf(w.rt.fx.sea - w.fac.water) < 0.1, "rays know how high: %s" % w.rt.fx.sea); ok(f.rain.now > 0.0 and f.rain.visible and w.sky.rain > 0.0 and w.sky.deep > 0.5, "it rains, and the day is dusky"); ok(w.garden._wet.get_shader_parameter("flood") > 0.0, "the river is painted as a flood")
	# far lightning: the light swells once and goes, and not again for a while
	f.rain._next = 0.0; var shone := []; for i in 180: await frames(1); shone.append(w.sky.flash)
	ok(shone.max() > 0.3 and shone.max() < 0.65 and shone[-1] == 0.0 and range(1, 179).filter(func(i): return shone[i] > shone[i - 1] and shone[i] >= shone[i + 1]).size() == 1, "one soft swell: %.2f" % shone.max()); ok(range(1, 180).all(func(i): return absf(shone[i] - shone[i - 1]) < 0.06), "never a jump"); ok(f.rain._next - f.rain._t > 30.0, "%s" % (f.rain._next - f.rain._t))
	var seen := []; for i in 30: seen.append(w.fac.water); await frames(1)
	ok(range(29).all(func(i): return seen[i + 1] > seen[i] and seen[i + 1] - seen[i] < 0.02), "a little in every picture")
	var low := Vector2.INF; var bank := Vector2.INF
	for i in 40000:
		var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); var deep: float = w.fac.water - w.terrain.height(q.x, q.y); var clear := w.garden.nat.round(q, 0.3) == q
		if clear and deep > 3.0 and deep < 5.0 and low == Vector2.INF and range(8).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * 0.8) * 9.0; return w.fac.water - w.terrain.height(o.x, o.y) > 2.0): low = q
		if clear and deep > 0.4 and deep < 0.7 and bank == Vector2.INF: bank = q
		if low != Vector2.INF and bank != Vector2.INF: break
	p.first_person = true; p.weapon = 1; p.pos = w.terrain.at(low); p.control = true; ok(await until.call(func(): return p.swims and absf(p.pos.y - w.fac.water + Data.FLOOD.eyes) < 0.05, 2.0), "carried up: %.2f under %.2f" % [p.pos.y, w.fac.water]); ok(p.anim == Figures.SWIM, "swims, with empty hands: %d" % p.anim); ok(p.cam.global_position.y > w.fac.water + 0.1, "eyes above: %.2f" % (p.cam.global_position.y - w.fac.water))
	ok(w.pool.nat.deep(p.pos).x > 2.0 and absf(w.pool.nat.deep(p.pos).y - w.fac.water) < 0.1, "the water round you knows too: %s" % w.pool.nat.deep(p.pos)); var press := func(k: Key, down: bool) -> void: var event := InputEventKey.new(); event.physical_keycode = k; event.keycode = k; event.pressed = down; Input.parse_input_event(event)
	p.command("jump"); p.command("roll"); p.set_build("crate"); p.command("remove"); await frames(3); ok(p.vel.y < 1.0 and p.dodge_t == 0.0 and p.build == "" and not p.removing and not p.hands(), "no jump, no tool")
	var from := p.p2(); for k in [KEY_W, KEY_SHIFT]: press.call(k, true)
	await seconds(2.0); ok(p.ground_speed > 2.2 and p.ground_speed <= Data.SWIM.run + 0.01 and p.p2().distance_to(from) > 3.0, "slowly: %.2f" % p.ground_speed); for k in [KEY_W, KEY_SHIFT]: press.call(k, false)
	p.pos = w.terrain.at(bank); await seconds(0.3); ok(not p.swims and p.pos.y > w.fac.water - Data.FLOOD.stand and p.hands(), "it wades near the bank"); p.fling(Vector3(0, 9, 0), w.terrain.at(low) + Vector3.UP * 6.0); ok(await until.call(func(): return p.swims and not p.tumbling, 5.0) and p.pos.y > w.fac.water - 2.0, "flung into it you do not hit the ground")
	p.pos = w.terrain.at(low); p.dead = true; await frames(4); var me: Dictionary = w.ents.people[w.my_id]; ok(me.act == Figures.FLOAT and absf(me.at.y - w.fac.water) < 0.2, "who falls floats where friends see them: %.2f" % (me.at.y - w.fac.water)); p.dead = false
	# what drives stands in it, and lets you out at the top
	var e := s.spawn("harvester", low); w.stat(2); ok(await until.call(func(): return w.ents.view.has(e.id)), "a harvester"); p.enter(e.id, low, 0.0); press.call(KEY_W, true); await seconds(1.0); ok(p.vehicle == e.id and p.vpos.distance_to(low) < 0.5, "it does not drive: %.1f m" % p.vpos.distance_to(low)); press.call(KEY_W, false); p.command("use"); ok(p.vehicle == 0 and p.pos.y > w.fac.water - 1.3, "out, and up")
	var v := w.feature("village"); p.swims = false; p.pos = w.terrain.at(low); ok(v._drowned(w.ents.view[e.id]) and not v.aim(Vector3.ZERO, Vector3.ZERO).has("id"), "nobody is offered a seat under water")
	s.parts.flood.take({}); s.parts.flood.phase = Flood.NONE; w.stat(2); ok(await until.call(func(): return f.now == Flood.NONE), "over"); await frames(3); ok(w.fac.water == -INF and w.garden.level == w.terrain.level and w.garden.water.position.y == w.garden.level and not p.swims, "as it was")
	ok(w.garden._wet.get_shader_parameter("flood") == -99.0, "the river is painted as one again: %s" % w.garden._wet.get_shader_parameter("flood")); ok(await until.call(func(): return f.rain.now == 0.0 and w.sky.rain == 0.0, 6.0) and not f.rain.visible and w.sky.deep == 0.0 and Sfx.rain == Vector2.ZERO, "the rain is over: %.2f" % f.rain.now); w.rt._frame(); ok(w.rt.fx.sea == -INF, "rays know that, too")
	# both move over the land as if there had never been a flood
	var goes := func(id: int) -> Array:
		w.ents.ride.take(low, 0.0, w.terrain.height(low.x, low.y) + 1.0); var r := PackedFloat32Array(); for i in 60: r = w.ents.ride.fly(0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 0.05)
		var x: Transform3D; for i in 40: x = w.ents.worms.step(id, "roam", i * 0.05, low, 0.0, 1.0, 0.05)
		w.ents.worms.forget(id); return [r[4], x.origin.y]
	var after: Array = goes.call(987654); w.ents.ride.sea(-INF); w.ents.worms.sea(-INF); var plain: Array = goes.call(987654); ok(absf(after[0] - plain[0]) < 0.01, "a wheel of eyes comes down to the grass again: %.2f, not %.2f" % [plain[0], after[0]]); ok(absf(after[1] - plain[1]) < 0.01, "and a serpent goes through the ground: %.2f, not %.2f" % [plain[1], after[1]]); leave(w)
## In a lake one dives: what is said about it, what is drawn of you there, and where you are put when you fall or get out of a seat over it.
## A place on a bank from which one looks over a river, its yaw, and the road there.
func _bank(w: World) -> Array:
	for i in 20000:
		var q := Vector2.from_angle(i * 2.39996) * (60.0 + sqrt(i) * 5.0); var yaw := i * 0.7; var l := Wonders.crossing(w.terrain, q, yaw); if not l or l[0].distance_to(l[1]) > 45.0: continue
		var m: Vector2 = (l[0] + l[1]) * 0.5; if w.garden.level - w.terrain.height(m.x, m.y) > 2.5: return [q, yaw, l]
	return []
func test_wonders_road() -> void:
	var w := world(true); var s: Sim = Net.sim; s.worm_cd = 1e9; await frames(3); var p := w.player; var f = w.feature("wonders"); var part: Wonders = s.parts.wonders; var k := _bank(w); ok(not k.is_empty(), "a river"); if not k: leave(w); return
	p.control = true; p.dead = false; p.vel = Vector3.ZERO; p.pos = w.terrain.at(k[0]); p.yaw = k[1]; s.players[1].pos = p.pos; await frames(2); ok(f.aim(p.pos, p.fwd()).is_empty(), "nothing waits, nothing is offered on the bank")
	part.ready.waters = true; f.state(part.state()); await seconds(0.4); ok(f.aim(p.pos, p.fwd()).get("text", "") == "Part the waters", "it says so on the bank"); p.yaw += PI; await seconds(0.4); ok(f.aim(p.pos, p.fwd()).is_empty(), "not with your back to it"); p.yaw = k[1]
	var m: Vector2 = (k[2][0] + k[2][1]) * 0.5; var bed := w.terrain.at(m); var eye := bed + Vector3.UP; var plane: Mesh = w.garden.water.mesh; ok(w.depths.covers(eye) and p.water(bed) == w.garden.level, "deep water before")
	s.players[1].pos = p.pos; f.summon("waters"); await seconds(2.5); ok(part.on.has("waters") and f.on_.has("waters") and f.view.open == Data.WONDERS.waters.wide and w.dry(bed), "it is open: %s" % f.view.open); ok(not w.depths.covers(eye) and p.water(bed) == -INF and w.garden.water.mesh != plane, "no water there, and a hole in the river")
	var side: Vector2 = (k[2][1] - k[2][0]).normalized().orthogonal() * 6.0; ok(w.depths.covers(w.terrain.at(m + side) + Vector3.UP * 0.3) and p.water(w.terrain.at(m + side)) == w.garden.level, "beside it stands the river")
	p.pos = bed; p.vel = Vector3.ZERO; await seconds(1.0); ok(not p.swims and p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.1 and p.p2().distance_to(m) < 0.2, "dry feet on the bed, and no current"); ok(w.pool.deep(p.pos) == 0.0, "the living water knows"); ok(s.tide(m) == -INF, "and the host")
	ok(f._plates.waters[0].visible and f._plates.waters[1].text.begins_with("0:"), "how long it lasts: %s" % f._plates.waters[1].text); ok(not f.view.heard(p.pos).is_empty(), "it is heard")
	part.on.waters.t = 0.2; await seconds(4.0); ok(f.view.open == 0.0 and w.road.is_empty() and w.garden.water.mesh == plane and w.garden.water.position.x == 0.0 and w.depths.roof.mesh != w.garden.water.mesh and not f._plates.waters[0].visible, "all as it was"); ok(p.swims and w.garden.level - p.pos.y < 2.0, "and you swim: %.2f" % (w.garden.level - p.pos.y)); leave(w)
func test_wonders_called() -> void:
	var w := world(true); var s: Sim = Net.sim; s.worm_cd = 1e9; await frames(3); var p := w.player; var f = w.feature("wonders"); var part: Wonders = s.parts.wonders; p.control = true; p.dead = false; p.grounded = true
	var altar := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * (6.0 + i * 0.05)); if s.fac.can_place("altar", q, 0) == "": altar = q; break
	s.request(1, "build", ["altar", altar, 0]); await frames(2); var b: Factory.B = w.fac.at(altar); ok(b != null and b.type == "altar", "an altar"); ok(f.page() == ["wonders", "Signs and wonders"], "in the pause menu")
	var buttons := func(t: String) -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(x): return x.text == t)
	p.pos = w.terrain.at(b.center() + Vector2(60, 0)); w.hud.open_station(b); await frames(3); ok(w.hud.tab == "wonders" and buttons.call("Offer").size() == 4 and buttons.call("Offer").all(func(x): return x.disabled), "far from it none can be offered for"); w.hud.close()
	p.pos = w.terrain.at(b.center() + Vector2(0, 3.0)); s.players[1].pos = p.pos; w.hud.open_station(b); await seconds(0.5); ok(buttons.call("Offer").all(func(x): return not x.disabled), "at the altar all can"); var had: int = s.storage.glass; buttons.call("Offer")[2].pressed.emit(); await seconds(0.8)
	ok(part.ready.has("rock") and "rock" in f.ready_ and s.storage.glass < had, "offered for the rock"); ok(buttons.call("Call it").size() == 1 and buttons.call("Offer").size() == 3, "and it waits"); w.hud.close()
	# as a guest: it is there at once, a no takes it back
	var at := Vector2.INF; for i in 5000: var q := Vector2.from_angle(i * 2.4) * (150.0 + sqrt(i) * 4.0); if Wonders.site(s.fac, s.terrain, q, 0.3).is_finite(): at = q; break
	p.pos = w.terrain.at(at); p.yaw = 0.3; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.summon("rock"); ok(f.on_.has("rock") and not "rock" in f.ready_ and "rock" in f.spent, "at once"); f.state(part.state()); ok(f.on_.has("rock"), "the host's older word does not take it away"); f.view.step(0.1); ok(f.view.rock.visible and w.statics.any(func(q): return q[0] == "horeb"), "there it rises")
	f.on("wonder_no", "rock"); f.view.step(0.1); ok(not f.on_.has("rock") and "rock" in f.ready_ and not f.view.rock.visible and not w.statics.any(func(q): return q[0] == "horeb"), "the host said no"); f.summon("rock"); f.step(f.HOLD + 0.1); f.state(part.state()); ok(not f.on_.has("rock") and "rock" in f.ready_, "or never heard of it"); f.view.step(0.1); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	s.players[1].pos = p.pos; f.summon("rock"); await seconds(2.0); ok(part.on.has("rock") and f.view._rose == 1.0, "it stands"); var o: Vector2 = part.on.rock.at; ok(f.round(o, 0.3).distance_to(o) > 1.0 or f.round(o + Vector2(0.1, 0), 0.3).distance_to(o) > 1.0, "nobody walks through it"); ok(w.fac.kept(o), "nor builds on it"); p.pos = w.terrain.at(o + Vector2(60, 0)); ok(f.marks().size() == 1, "marked from afar")
	# the cloud goes with you, and away
	part.ready.cloud = true; f.state(part.state()); s.players[1].pos = p.pos; f.summon("cloud"); await seconds(4.0); ok(f.view.cloud.visible and Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()) < 2.0, "over your head"); p.pos = w.terrain.at(p.p2() + Vector2(30, 0)); s.players[1].pos = p.pos; await seconds(6.0); ok(Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()) < 4.0, "it comes after you: %.1f" % Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()))
	part.on.cloud.t = 0.1; await seconds(6.0); ok(not f.view.cloud.visible, "and it is gone"); leave(w)
func test_swim_lake() -> void:
	var w := world(); await frames(3); var p := w.player; var y: float = w.garden.level; var low := Vector2.INF; Net.sim.worm_cd = 1e9
	for i in 60000: var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); if w.garden.nat.round(q, 0.3) == q and y - w.terrain.height(q.x, q.y) > 4.0 and range(8).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * 0.8) * 7.0; return y - w.terrain.height(o.x, o.y) > 2.5): low = q; break
	ok(low != Vector2.INF, "a lake"); var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
	p.first_person = true; p.weapon = 1; p.pos = w.terrain.at(low); p.vel = Vector3.ZERO; p.control = true; await seconds(2.5); ok(p.swims and absf(p.pos.y - y + Data.SWIM.eyes) < 0.05 and p.cam.global_position.y > y + 0.1, "up from the bed: %.2f" % (p.pos.y - y)); p.set_build("crate"); ok(p.build == "" and not p.hands(), "no tool")
	w.hud._hint(); ok(w.hud.hint.text.contains("{sneak} dive") and w.hud.hint.text.contains("leap"), "it says how: %s" % w.hud.hint.text); var me: Dictionary = w.ents.people[w.my_id]; press.call(KEY_C, true); await seconds(1.0); press.call(KEY_C, false)
	ok(me.act == Figures.SWIM and me.at.y < y - 3.0 and p.cam.global_position.y < y - 1.0, "below: %.2f, the eye %.2f" % [me.at.y - y, p.cam.global_position.y - y]); w.hud._hint(); ok(w.hud.hint.text.contains("rise"), "and up: %s" % w.hud.hint.text); ok(not p._loud(), "unheard")
	p.gait.spend(9.0); w.hud._gasp = 0.0; press.call(KEY_CTRL, true); await frames(1); ok(p.dodge_t == 0.0 and w.hud._gasp > 0.5, "without breath no dash, and the pips say so: %.2f" % w.hud._gasp); press.call(KEY_CTRL, false); await frames(40); p.gait.spend(-9.0); press.call(KEY_CTRL, true); await frames(1); ok(p.dodge_t > 0.0 and w.hud._gasp == 0.0, "with it there is one: %.2f" % w.hud._gasp); press.call(KEY_CTRL, false)
	p.dead = true; await frames(4); ok(me.act == Figures.FLOAT and absf(me.at.y - y) < 0.2, "who falls floats where friends see them: %.2f" % (me.at.y - y)); p.dead = false
	var s: Sim = Net.sim; ok(absf(y - s.ground(w.terrain.at(low)).y - Data.FLOOD.swim) < 0.01, "for the host, too"); p.enter(0, low, 0.0); ok(p.pos.y > y - 1.3, "nobody gets out onto the bed: %.2f" % (p.pos.y - y)); leave(w)
## Winter on a lake: somebody stands on it, walks across it, and swims again when it thaws. Whoever is under it as it forms comes up onto it.
func test_ice_walk() -> void:
	var w := world(); await frames(3); var p := w.player; var t := w.terrain; var y := t.level; var low := Vector2.INF; Net.sim.worm_cd = 1e9
	var deep := func(o: Vector2) -> bool: return t.still(o) and y - t.bed_height(o.x, o.y) > 2.0 and w.garden.nat.round(o, 0.3) == o
	for i in 60000: var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); if deep.call(q) and range(24).all(func(k): return deep.call(q + Vector2.from_angle(k % 8 * 0.8) * (3.0 + (k / 8) * 3.0))): low = q; break
	ok(low != Vector2.INF, "a still lake"); if low == Vector2.INF: leave(w); return
	var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
	p.first_person = true; p.weapon = 1; p.control = true; p.vel = Vector3.ZERO; p.pos = t.at(low); await seconds(2.5); ok(p.swims, "it swims there in summer")
	t.freeze(true); w.garden.ice(1.0); await frames(2); ok(not p.swims and p.pos.y < y - 0.02, "no leap out of it: %.2f" % (p.pos.y - y)); await seconds(2.0); ok(absf(p.pos.y - y) < 0.05 and p.grounded and not p.swims, "up onto the ice: %.2f" % (p.pos.y - y))
	ok(w.pool.deep(p.pos) == 0.0 and not w.depths.covers(p.pos + Vector3.DOWN * 0.1) and w.garden._wet.get_shader_parameter("ice") == 1.0, "no water on it, nothing under water, and it is painted")
	var from := p.p2(); press.call(KEY_W, true); var off := 0.0; var end := now() + 1200; while now() < end: await get_tree().process_frame; if t.frozen(p.p2()): off = maxf(off, absf(p.pos.y - y))
	press.call(KEY_W, false); ok(p.p2().distance_to(from) > 3.0 and off < 0.1 and not p.swims, "walks across: %.1f m, %.2f off" % [p.p2().distance_to(from), off])
	p.pos = t.at(low); p.vel = Vector3.ZERO; await seconds(0.5); t.freeze(false); w.garden.ice(0.0); await seconds(3.0); ok(p.swims and p.pos.y < y - 0.3, "it thaws, and you swim: %.2f" % (p.pos.y - y)); leave(w)
## The table, the ark one climbs aboard, and its window. What you do shows before the host has said anything.
func test_flood_ark() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; var b := s.join(2, "Benjamin"); w.stat(2); for i in 90: if f._table == null: await frames(1)
	var at: Vector2 = s.parts.flood.table(); p.first_person = true; ok(f._table != null and f._table.visible and f._spot == at, "the table stands: %s" % at); ok(f.round(at, 0.3).distance_to(at) > 1.3, "and is in the way")
	var look := func(to: Vector3) -> void: var o := p.cam.global_position; var d := (to - o).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y); await frames(3)
	p.control = true; p._in = 1.0; p.pos = w.terrain.at(at + Vector2(0, 2.6)); s.players[1].pos = p.pos; await frames(3); await look.call(w.terrain.at(at) + Vector3.UP * 0.5); ok(p.target.get("use", "") == "rain", "offered: %s %s %s" % [p.target, p.p2().distance_to(at), -p.cam.global_basis.z]); p.command("use"); ok(s.parts.votes.of("rain") != null, "asked"); await frames(2); var v := w.feature("votes"); ok(v._rows[0].n.text == "The garden goes under within 20 minutes, for good. A copy is kept" and v._rows[0].names.visible and v._rows[1].n.text == "", "what it costs: %s" % v._rows[0].n.text); s.parts.votes.drop("rain")
	Stage.flood(s, 60.0); s.parts.flood.have = {}; w.stat(2); for i in 90: if f.now == Flood.NONE or not f._id: await frames(1)
	await frames(3); var ship: Ark = f.ship; ok(ship.visible and ship.stage == 0 and not f._table.visible, "a raft, and no table"); ok(w.ents.view.has(f._id), "it is there"); ok(f.line().begins_with("The door shuts in 1"), f.line()); ok(not f.goal().is_empty(), "the way to it")
	for q: Vector2 in [Vector2(0, 0), Vector2(5, 12), Vector2(-6.5, -3), Vector2(0, 19), Vector2(9, 7)]: var o: Vector2 = ship.at + q.rotated(-ship.yaw); var to: Vector2 = f.round(o, 0.3); ok(to.distance_to(f.round(to, 0.3)) < 0.01 and to.distance_to(o) > 0.3 and to.distance_to(o) < 9.0, "nobody stands in it: %s %s" % [q, to - o])
	var far: Vector2 = ship.at + Vector2(30, 0).rotated(-ship.yaw); ok(f.round(far, 0.3) == far, "beside it you do")
	# up and off
	var by: Vector2 = Flood.beside(w.fac, ship.at, ship.yaw); p.pos = w.terrain.at(by); s.players[1].pos = p.pos; b.pos = p.pos; await frames(3); await look.call(ship.to_global(Vector3(0, 2.0, 0))); ok(p.target.get("text", "") == "Come aboard", "offered: %s" % p.target); s.request(2, "ark_in", []); w.stat(2); await frames(2)
	p.command("use"); ok(p.on == f._id, "aboard at once"); await frames(4); ok(p.on == f._id and p.seat != b.seat and p.pos.distance_to(f.seat(p.seat).origin) < 0.2, "on a bench of your own: %d %d" % [p.seat, b.seat]); ok(p.anim & 31 in [Figures.IDLE, Figures.SIT], "and sit: %d" % p.anim); ok(f.sits() and p.target.get("text", "") in ["Step off", "Open the hold"], "%s" % p.target)
	await look.call(ship.to_global(Vector3(0, 4.5, 3.0))); ok(p.target.get("text", "") == "Open the hold", "%s" % p.target); p.command("use"); ok(w.hud.win != null and w.hud.tab == "flood", "its window")
	var shown := func(t: String) -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(label_): return label_.text == t and label_.is_visible_in_tree())
	await frames(20); ok(shown.call("Hand over").size() == 7, "seven kinds are wanted: %d" % shown.call("Hand over").size()); ok(f.offer.size() > 10, "and much could come along: %d" % f.offer.size())
	s.storage.plate = 5000; s.storage.frame = 5000; w.stat(2); shown.call("Hand over")[0].pressed.emit(); ok(f.have.get("plate") == 2000 and s.parts.flood.have.plate == 2000 and s.storage.plate == 3000, "handed over: %s" % f.have); shown.call("Hand over")[0].pressed.emit(); ok(f.storeys()[0] and ship.stage == 1 and f.room() == 6, "the first storey stands: %s" % ship.stage)
	var q: Array = f.offer.filter(func(o): return o[1] == "building")[0]; f.stow(q); ok(f.rows.size() == 1 and f.rows[0][5] == q[2] and s.parts.flood.rows.size() == 1, "stowed: %s" % [f.rows]); w.stat(2); await frames(12); ok(f.rows.size() == 1 and shown.call("✕").size() == 2, "it has a place, and can be taken out")
	f.take_out(f.rows[0]); ok(f.rows.is_empty() and s.parts.flood.rows.is_empty(), "out again"); w.stat(2); await frames(12); ok(w.hud.win.find_children("*", "Control", true, false).any(func(c): return c is UI.Switch), "the switch of the door"); f.shut(true); ok(s.parts.flood.ready == {1: true} and f.willing == [1], "you are ready"); w.hud.close()
	await frames(3); ok(w.hud.command("stores") and w.hud.tab == "flood", "the key of the stores opens the hold here"); w.hud.close(); await look.call(ship.to_global(Vector3(0, 4.0, -60.0))); ok(p.target.get("text", "") == "Step off", "%s" % p.target); p.command("use"); ok(p.on == 0 and p.p2().distance_to(by) < 0.5 and s.players[1].on == 0, "off, beside it: %s" % p.p2().distance_to(by))
	# into the hull on foot: it is as hard as a wall
	var least := INF; for a in [0.0, 0.5, -0.6]:
		p.pos = w.terrain.at(by); p.yaw = atan2(-(ship.at.x - by.x), -(ship.at.y - by.y)) + a; key_(KEY_W, true); for i in 150: await frames(1); least = minf(least, ship.gap(p.p2()))
		key_(KEY_W, false); await frames(2)
	ok(least > 0.2 and least < 1.0, "you walk up to the hull and not into it: %.2f" % least)
	# and out of the water
	s.parts.flood.t = 1040.0; w.stat(2); for i in 240: if ship.afloat < 1.0 or not p.swims: await frames(1)
	ok(p.swims, "in the water: %.1f" % ship.afloat); var ramp: Node3D = ship._stages[ship.stage].get_node("ramp"); ok(ship.afloat > 0.7 and ramp.visible and absf(ramp.rotation.z - 0.42) < 0.01, "the ramp drawn up level: %.2f" % ramp.rotation.z); await look.call(ship.to_global(Vector3(0, 3.0, 0))); ok(p.target.get("text", "") == "Come aboard", "offered to whoever swims: %s" % p.target); s.players[1].pos = p.pos; p.command("use"); await frames(6); ok(p.on == f._id and not p.swims and s.players[1].on == f._id, "aboard out of the water: %d %s" % [p.on, p.swims]); leave(w)
## Friends load the ark while your button is down, while you have scrolled, or while a controller stands on a card: what you do still reaches what you meant.
func test_flood_page() -> void:
	var until := func(q: Callable, sec := 4.0) -> bool:
		var e := now() + int(sec * 1000.0); while now() < e and not q.call(): await get_tree().process_frame
		return q.call()
	var w := world(true); await frames(3); var s: Sim = Net.sim; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; s.join(2, "Benjamin"); Stage.flood(s, 300.0, 3); for k in Data.ITEMS: s.storage[k] = 100000
	w.stat(2); await until.call(func(): return f.now == Flood.RAIN and f._id != 0)
	w.hud.open("flood"); await until.call(func(): return not f.offer.is_empty() and w.hud.nxt.is_empty()); f.page_.group = "item"; w.hud._rebuild(); await until.call(func(): return w.hud.nxt.is_empty()); await frames(3); var all: Array = f.offer.filter(func(q): return q[1] == "item"); ok(all.size() > 15, "%d goods" % all.size())
	var card := func(q: Array) -> Button: var l: Array = w.hud.win.find_children("*", "Label", true, false).filter(func(count): return count.text.ends_with(" " + q[3]) and count.get_parent().get_parent() is Button); return l[0].get_parent().get_parent() if l else null
	var mouse := func(aim_at: Vector2, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = get_viewport().get_final_transform() * aim_at; e.global_position = e.position; Input.parse_input_event(e); await frames(2)
	var load_ := func(q: Array) -> void: var had: int = s.parts.flood.rows.size(); s.storage[q[2]] = 100000; s.request(2, "ark_load", [q[0], q[2]]); ok(s.parts.flood.rows.size() == had + 1, "a friend loads %s" % q[3]); w.stat(2); await until.call(func(): return f.rows.size() > had); await frames(4)
	var spot: Vector2 = card.call(all[0]).get_global_rect().get_center(); await mouse.call(spot, true); await mouse.call(spot, false); await frames(3); ok(f._row(all[0][0], all[0][2]) >= 0, "a click alone")
	# a window that was half made when the button went down comes once it is up
	var old: Control = w.hud.win; w.hud._rebuild(); ok(not w.hud.nxt.is_empty(), "not made in one frame"); await mouse.call(Vector2(5, 5), true); for i in 60: await frames(1)
	ok(w.hud.win == old and w.hud.nxt.jobs.is_empty(), "ready, and waits"); await mouse.call(Vector2(5, 5), false); await frames(2); ok(w.hud.win != old and w.hud.nxt.is_empty(), "then it is there")
	# and it is scrolled to where you pulled the old one meanwhile
	w.hud._rebuild(); ok(not w.hud.nxt.is_empty(), "half made again"); await mouse.call(Vector2(5, 5), true); w.hud.cur.scroller.scroll_vertical = 90; for i in 30: await frames(1)
	old = w.hud.win; await mouse.call(Vector2(5, 5), false); await frames(4); ok(w.hud.win != old and w.hud.scroller.scroll_vertical == 90, "pulled to 90, and there it stays: %d" % w.hud.scroller.scroll_vertical); w.hud.scroller.scroll_vertical = 0; await frames(2)
	# the button is down when it comes. Yours is the fifth, so it moves up by one
	var at: Vector2 = card.call(all[4]).get_global_rect().get_center(); old = w.hud.win; await mouse.call(at, true); await load_.call(all[1]); ok(w.hud.win == old and w.hud.nxt.is_empty(), "nothing is made anew under your hand"); await mouse.call(at, false); await frames(4)
	ok(f._row(all[4][0], all[4][2]) >= 0 and f._row(all[5][0], all[5][2]) < 0, "the click arrives, and at what it was meant for: %s" % [f.rows.map(func(r): return r[1])]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[1]) == null); ok(card.call(all[1]) == null and card.call(all[4]) == null and card.call(all[5]) != null, "then the window shows it")
	# scrolled, and in a group of your own choice
	w.hud.scroller.scroll_vertical = 110; await frames(2); await load_.call(all[2]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[2]) == null); await frames(3); ok(w.hud.scroller.scroll_vertical == 110 and f.page_.group == "item", "where you were: %d %s" % [w.hud.scroller.scroll_vertical, f.page_.group])
	# a controller stands on the ninth
	w.hud.scroller.scroll_vertical = 0; var was := [Pad.host, Pad.on]; Pad.host = w.hud; Pad.on = true; await frames(3); Pad._focus(card.call(all[9])); await load_.call(all[3]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[3]) == null); await frames(3); ok(Pad.at != null and Pad.at == card.call(all[9]), "still on the same thing: %s" % [Pad.at])
	Pad._press(); await frames(3); ok(f._row(all[9][0], all[9][2]) >= 0, "and that is what goes aboard: %s" % [f.rows.map(func(r): return r[1])]); await until.call(func(): return is_instance_valid(Pad.at)); ok(is_instance_valid(Pad.at), "then on the next one"); Pad.host = was[0]; Pad.on = was[1]
	# few cards are there at once, not after some frames. That click must arrive, too
	s.parts.flood.rows = []; for k in s.storage: s.storage[k] = 0
	for q in all.slice(0, 3): s.storage[q[2]] = 100000
	w.stat(2); await until.call(func(): return f.rows.is_empty()); f._mine.clear(); f.page_._ask(); await until.call(func(): return f.offer.filter(func(q): return q[1] == "item").size() == 3 and w.hud.nxt.is_empty()); await frames(4); all = f.offer.filter(func(q): return q[1] == "item")
	at = card.call(all[1]).get_global_rect().get_center(); await mouse.call(at, true); await load_.call(all[0]); await mouse.call(at, false); await frames(4); ok(f._row(all[1][0], all[1][2]) >= 0 and f._row(all[2][0], all[2][2]) < 0, "a short list, the same: %s" % [f.rows.map(func(r): return r[1])]); w.hud.close(); leave(w)
## From the shut door to the new land: the bench in the dark, what stands in the stalls, the dove, the question with its meanings, and the white picture at the end.
func test_flood_hold() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; var b := s.join(2, "Benjamin"); Stage.flood(s, 300.0, 3); s.parts.beasts.given = {lamb = ["Fluff", "A", 1]}
	for q in [["flood", "silo"], ["beasts", "lamb"]]: var r: Dictionary = s.parts[q[0]].cargo().filter(func(c): return c.id == q[1])[0]; r.part = q[0]; r.who = "A"; s.parts.flood.rows.append(r)
	for i in 90: if not f._id: await frames(1)
	var hold: Hold = f.hold; ok(not hold.in_ and w.sky.dim == 1.0 and not f.busy(), "not yet"); w.hud.open("flood"); s.request(1, "ark_in", []); s.request(2, "ark_in", []); w.stat(2); await frames(4); s.parts.flood.t = Data.FLOOD.time - 0.05
	for i in 200: if not f._going: await frames(1)
	ok(f._going and not hold.in_, "the door falls to"); p.command("use"); w.hud.command("map"); await frames(3); ok(p.on == f._id and w.hud.win == null, "too late to get up: %d" % p.on)
	for i in 400: if not hold.in_: await frames(1)
	await frames(3); ok(hold.in_ and p.within and p.on == f._id and p.on > 0, "down there: %s %s" % [hold.in_, p.on]); ok(w.hud.win == null and not w.hud.main.visible and w.hud.root.visible, "no window and no signs, but room for talk"); ok(not w.hud.overlay.visible, "nor any signs over the picture")
	var round_ := func() -> float: var k: Variant = ((w.aura.multimesh.mesh as QuadMesh).material as ShaderMaterial).get_shader_parameter("strength"); return 1.0 if k == null else k
	ok(round_.call() < 0.5, "the lanterns give the light, not the crew"); ok(p.pos.distance_to(hold.seat(p.seat).origin) < 0.3 and absf(p.pos.y - Hold.DEEP) < 1.0, "on your bench: %s" % p.pos)
	var o: Dictionary = w.ents.people[2]; ok(o.at.distance_to(hold.seat(b.seat).origin) < 0.3 and b.seat != p.seat, "and your friend on theirs"); ok(hold._load.get_child_count() == 2 and hold._load.get_child(1).get_child_count() == 2, "a granary, and two lambs"); ok(w.sky.dim < 0.2, "dark"); ok(not hold._dove.visible and not hold._day.visible and hold._model.get_node("bar").visible, "shut and barred")
	await seconds(2.0); ok(f._lid.color.a < 0.02 and not f._lid.visible, "the lid is open again: %.2f" % f._lid.color.a)
	# whatever is pressed here, keys or a controller: you stay on your bench, and nothing lies on the picture
	var high := []; var bad := []
	var tried := func(what: String) -> void:
		high.append(p.pos.y); if p.on != f._id: bad.append(what)
		for i in 3: await frames(1); high.append(p.pos.y); high.append(w.cam_pos().y); if p.on != f._id or w.hud.win or p.vehicle or p.build != "" or p.removing or p.overview or not hold.in_: bad.append(what); w.hud.close()
	var sent := Net.sent; p.command("use"); p.pad_do("use", true); p.pad_do("use", false); ok(Net.sent == sent and p.on == f._id, "nobody even asks to get up, for a host far away would answer late: %d" % (Net.sent - sent))
	for a: String in ["use", "turn", "swap", "remove", "auto", "shield", "plant", "lifter", "overview", "jump", "roll"] + Pad.EXTRA.keys(): p.command(a); await tried.call(a); p.pad_do(a, true); await tried.call("pad " + a); p.pad_do(a, false)
	for a: String in ["build", "research", "market", "map", "stores", "deeds"] + Pad.EXTRA.keys(): w.hud.command(a); await tried.call(a); w.hud.pad_do(a, true); await tried.call("pad " + a)
	for k: Key in [KEY_E, KEY_B, KEY_T, KEY_P, KEY_M, KEY_I, KEY_J, KEY_V, KEY_TAB, KEY_SPACE, KEY_CTRL, KEY_1, KEY_X, KEY_F, KEY_G, KEY_H, KEY_L, KEY_Q, KEY_R]: key_(k, true); await frames(1); key_(k, false); await tried.call(OS.get_keycode_string(k))
	ok(bad.is_empty(), "keys that do something: %s" % [bad]); ok(high.size() > 300 and high.max() < Hold.DEEP + 5.0, "never outside: %.1f" % high.max()); s.request(1, "leave_seat", []); await frames(3); ok(s.players[1].on == f._id and p.on == f._id, "the host lets nobody get up either")
	w.hud.command("chat"); ok(w.hud.chat.visible, "talk goes on"); w.hud._chat(false); w.hud.pad_do("pause", true); ok(w.hud.tab == "pause" and w.hud.win != null, "and one may pause"); w.hud.close(); await frames(2)
	ok(f.busy() and f.press() and f.guard(true), "nothing to strike here"); var yaw := p.yaw; p.yaw += 1.0; await frames(3); ok(absf(p.yaw - yaw - 1.0) < 0.01, "but you may look round"); var out := w.cam_pos(); ok(out.y < Hold.DEEP + 3.0 and out.y > Hold.DEEP + 0.5, "from there: %s" % out)
	var fl: Flood = s.parts.flood; fl._go(Flood.LIGHT);
	for i in 200: if not w.feature("votes").open_ or f._vows.is_empty(): await frames(1)
	var v := w.feature("votes"); ok(v.open_ and v._rows[0].n.text == Data.COVENANTS[f._vows[0]].say and v._rows[0].names.visible, "what each of them means: %s" % v._rows[0].n.text); ok(v.asks(), "and it can be answered")
	hold.show_at(Flood.LIGHT, Hold.COMES + 0.7); ok(hold._dove.visible and hold._dove.get_node("wing_l").visible and hold._day.visible, "she comes"); hold.show_at(Flood.LIGHT, 12.0); ok(hold._dove.visible and hold._dove.get_node("rest").visible and not hold._dove.get_node("wing_l").visible, "and sits")
	fl.chosen = f._vows[0]; s.parts.votes.drop(Flood.VOW); fl._go(Flood.LAND); s.hush = false; f.state(fl.state()); f.t = 1.3; f.step(0.01); ok(absf(hold._model.get_node("door").rotation.x + PI * 0.5) < 0.01 and not hold._model.get_node("bar").visible, "the door has fallen"); f.t = 2.9; f.step(0.01); ok(f._lid.visible and f._lid.color.a == 1.0 and f._lid.color.v > 0.9, "all light: %s" % f._lid.color)
	f.state({}); await frames(1); ok(not hold.in_ and not p.within and w.sky.dim == 1.0 and not f._lid.visible and not w.hud.still and not p.shut and round_.call() == 1.0, "and if it were not so, everything is as it was"); Net.quiet = 0.0; leave(w)
## Whoever comes when the door is shut already sits with the others, and gets up in the same land.
func test_flood_late() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; Stage.flood(s, 300.0, 3); w.stat(2); await frames(4); s.request(1, "ark_in", []); s.parts.flood.t = Data.FLOOD.time - 0.05; for i in 400: if s.parts.flood.phase != Flood.DARK or s.parts.flood.t < 4.0: await frames(1)
	w.free(); s.let_go(s.players[1]); s.parts.flood.joined(s.players[1]); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); var f := w.feature("flood"); ok(s.parts.flood.phase == Flood.DARK, "still dark"); for i in 240: if not f.hold.in_: await frames(1)
	await frames(3); ok(f.hold.in_ and w.player.within and w.player.on == f._id and w.player.pos.distance_to(f.hold.seat(w.player.seat).origin) < 0.3, "brought down: %s %s" % [f.hold.in_, w.player.pos]); ok(absf(f.t - s.parts.flood.t) < 0.6, "at the same hour: %.1f %.1f" % [f.t, s.parts.flood.t]); await seconds(2.0); ok(not f._lid.visible, "and it can be seen"); leave(w)
func test_no_rays() -> void:
	var w := world(); var kept: int = Settings.v.rt; for q in 4: Settings.v.rt = q; Settings.apply(); await frames(2)
	ok(is_instance_valid(w.rt), "the world goes on"); Settings.v.rt = kept; Settings.apply(); leave(w)
	for f in ["raygen", "hit", "common"]: ok(FileAccess.get_file_as_string("res://scripts/rt/%s.txt" % f).length() > 200, f)
## Swallowed on your own machine's word, thrown about in there, and coughed up. What the host refuses is taken back, and nothing of the room stays.
func test_belly() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("jonah"); s.worm_cd = 1e9; s.storm_t = 1e9; var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); p.pos = s.terrain.at(c); b.pos = s.terrain.at(c + Vector2(70, 0)); w.stat(2)
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var worm := func() -> Sim.Ent: var ent := s.spawn("worm", s.players[1].p2() + Vector2(4, 0)); ent.state = "circle"; ent.maxhp = 9e9; ent.hp = 9e9; return ent
	var never := func() -> bool: return false
	var key := func(k: Key) -> void: for down in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.keycode = k; ev.pressed = down; p._unhandled_input(ev)
	await until.call(never, 0.6); var e: Sim.Ent = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); s._bite(e)
	ok(await until.call(func(): return f._in == e.id and s.players[1].on == e.id), "swallowed, and the host knows"); await frames(2); ok(p.within and p.inside() and w.sky.dim < 0.5 and Sfx.inner == 1.0 and f._room.visible, "you see the room, not the garden"); ok(p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 10.0 and w.cam_pos().distance_to(p.pos) < 2.0, "through your own eyes, far under the ground: %.1f under, eyes %s" % [s.terrain.height(p.pos.x, p.pos.z) - p.pos.y, w.cam_pos() - p.pos])
	await until.call(never, 1.8); ok(p.on == e.id and p.seat >= Data.JONAH.seat, "and it stays so"); s.join(3, "Ilyra"); s.request(2, "x", []); ok(f.full(e.id) and w.ents.worms.belly(e.id) != Transform3D.IDENTITY, "the serpent is full")
	ok(w.hud._marks().is_empty(), "no mark of the garden is seen in there: %s" % [w.hud._marks()]); var o: Dictionary = w.ents.people[2]; var kept := o.duplicate(); o.on = p.on; o.seat = 101; ok(w.hud._marks().map(func(m): return w.hud._mark(m)) == ["Benjamin"], "only who sits with you, and nobody has to say how far")
	o.pos = p.pos + Vector3(2, 0, 0); ok(Voice._place(2)[1] == Vector2(1, 0), "in one belly you hear each other well"); o.on = 0; o.pos = s.terrain.at(p.p2() + Vector2(3, 0)); var hush := Talk.gains(3.0, false, true); ok(Voice._place(2)[1].is_equal_approx(hush) and hush.x < 0.6, "from outside through the hide: %s" % [Voice._place(2)[1]]); o.on = e.id + 1; o.seat = 100; o.pos = p.pos + Vector3(3, 0, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "nor from another belly"); o.merge(kept, true)
	ok(f.busy() and f.press() and f._pound > 0.0, "a blow on the wall"); var hit: float = f._full[e.id].hit; ok(hit == 0.0, "throws the room about"); await until.call(func(): return f._full[e.id].hit > 0.3); ok(f._full[e.id].hit > 0.3, "once, and not again when the host passes it on"); w._on("writhe", [e.id, 2]); ok(f._full[e.id].hit == 0.0, "a friend's blow is felt"); ok(p.anim & 31 == Figures.SIT or p.anim & 31 == Figures.POUND, "you sit"); ok(w.hud._hint_text().contains("strike") if w.hud.has_method("_hint_text") else Pad.say(f.hint()).contains("strike"), "the hint")
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "coughed up"); ok(not p.within and w.sky.dim == 1.0 and Sfx.inner == 0.0 and not f._room.visible, "nothing of the room stays"); ok(p.tumbling or p.pos.y >= s.terrain.height(p.pos.x, p.pos.z) - 0.1, "in the air or on the ground"); ok(w.figs._soiled.has(w.my_id) and f._slime.has(w.my_id), "and full of slime")
	ok(await until.call(func(): return f._full.is_empty() and not p.tumbling), "the bulge is gone, and you are down"); o.on = 999; o.seat = 100; o.vehicle = 0; o.pos = p.pos + Vector3(3, -14, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "and out here somebody in a belly: %s" % [Voice._place(2)[1]]); o.merge(kept, true); ok(not w.hud._marks().is_empty(), "the marks are back"); f._slime[w.my_id][0] = 0.0; await frames(2); ok(w.figs._soiled.is_empty(), "it comes off")
	# out of a real bite: its body still comes up through where the room hangs
	Settings.v.eyes = false; p.first_person = false; s.parts.jonah.bites = 0; s.parts.jonah._grace.clear(); p.pos = s.terrain.at(c); await until.call(never, 0.6); e = s.spawn("worm", c); e.state = "emerge"; e.maxhp = 9e9; e.hp = 9e9; ok(await until.call(func(): return w.ents.view.has(e.id) and w.ents.view[e.id].node.visible), "there it comes"); ok(await until.call(func(): return f._in == e.id), "swallowed by a real bite"); await frames(2)
	var far := 9e9; var end := now() + 9000; var seen := false; while now() < end and far > 5.0: b.stamp = s.time; await get_tree().process_frame; seen = seen or w.ents.worm_mm.visible or w.ents.view[e.id].node.visible or w.ents.view[e.id].dust.visible or w.ents.view[e.id].pour.visible; for x: Transform3D in w.ents.worms.rings(): far = minf(far, x.origin.distance_to(p.pos))
	ok(far <= 5.0 and not seen, "its hide passes at %.1f m, and nobody in there sees it" % far)
	ok(p.seeing() and p.inside(), "through your own eyes, whatever the options say"); p.see(false); p.command("overview"); p.command("remove"); p.weapon = 0; key.call(KEY_1); key.call(KEY_V); w.hud.command("build"); p.set_build("belt1"); ok(not p.first_person and not Settings.v.eyes and not p.overview and not p.removing and p.build == "" and p.weapon == 0 and w.hud.win == null, "nothing else can be begun"); w.hud._hint(); ok(w.hud.hint.text == f.hint(), "nor is it offered: " + w.hud.hint.text)
	w.my_stat()[2] = 20.0; w._struck([24.0, c, true, 0, 0.0]); ok(not p.dead and p.on == e.id and w.my_stat()[2] == 20.0, "a blow that was on its way reaches nobody in there"); w.my_stat()[2] = 100.0
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "out again"); await frames(2); ok(w.ents.worm_mm.visible and (not w.ents.view.has(e.id) or w.ents.view[e.id].node.visible), "and there it is"); await until.call(func(): return not p.tumbling); p.first_person = true; Settings.v.eyes = true
	# the host does not see it so
	var from := p.pos; e = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); f._close(e.id, 20.0, e.pos, w.stood(w.ents.beat.t)); ok(p.bound, "the lid closes"); ok(await until.call(func(): return f._in == e.id), "your own machine says so"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "refused"); ok(not p.within and w.sky.dim == 1.0 and p.pos.distance_to(from) < 1.5, "back where you stood: %s, %s" % [p.pos, from]); await until.call(func(): return f._shut == 0.0); ok(not f._lid.visible, "and the lid is open")
	p.dodge_t = 0.4; w._stand(); f._close(e.id, 20.0, e.pos, w._stood[-1]); ok(not f._then.is_valid(), "whoever rolls away is not swallowed"); var beat := AudioStreamPlayer.new(); Sfx.add_child(beat); Sfx.amb.belly = beat; leave(w); ok(not Sfx.amb.has("belly") and beat.is_queued_for_deletion(), "no heart beats in the menu")
## You lie as a body, seen from above, are carried and may wake. A friend who lies is carried home with the real keys and called forth, in linen.
func test_body() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("lazarus"); s.worm_cd = 1e9; var me: Sim.P = s.players[1]; var b := s.join(2, "Benjamin"); var L := Data.LAZARUS
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var never := func() -> bool: return false
	var press := func(k: Key, down: bool) -> void: var event := InputEventKey.new(); event.physical_keycode = k; event.keycode = k; event.pressed = down; Input.parse_input_event(event)
	p.pos = s.terrain.at(Vector2(0, 60)); b.pos = s.terrain.at(Vector2(1.2, 60)); await until.call(never, 0.6); s.kill_player(me); ok(await until.call(func(): return f.mine()), "you wait"); await frames(2); ok(p.target.is_empty(), "not offered in the moment of the fall"); p.command("use"); await until.call(never, 0.4); ok(me.dead > 100.0 and f.mine() and s.parts.lazarus.bodies.has(1), "a key pressed in the fight gives up nothing"); await until.call(func(): return p.target.get("use", "") == "wake", 2.0)
	var stick := func() -> float: var was := [Pad.on, p.yaw]; Pad.on = true; Pad._ax[2] = 0.9; await frames(20); Pad._ax[2] = 0.0; Pad.on = was[0]; return absf(angle_difference(was[1], p.yaw))
	var turned: float = await stick.call(); ok(turned > 0.05, "the stick turns the view while you lie: %.2f" % turned); await until.call(never, 0.6); var eye: Vector3 = p.cam.global_position - p.pos; ok(eye.y > 3.0 and eye.length() > 4.0 and p.cam.global_rotation.x < -0.85, "seen from above: %s, %.2f" % [eye, p.cam.global_rotation.x])
	for k in ["overview", "remove", "jump", "roll", "swap", "plant", "shield", "dye"]: p.command(k)
	var halo: bool = w.me().get("shield_on", false); p.weapon = 0; for k in [KEY_1, KEY_V, KEY_G, KEY_X]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.pressed = true; p._unhandled_input(ev)
	p._press(); p.set_build("belt1"); w.hud.command("build"); ok(not p.overview and not p.removing and p.build == "" and p.weapon == 0 and not p.lmb and w.me().get("shield_on", false) == halo and w.hud.win == null and p.first_person == Settings.v.eyes, "nothing can be begun while you lie there"); w.hud._hint(); var line: String = w.hud.hint.text; ok(line.contains("{map}") and not ["build", "swap", "plant", "dye", "overview", "tablets", "remove", "hit"].any(func(q): return line.contains("{%s}" % q)), "only what works is offered: " + line); w.hud.command("map"); ok(w.hud.win != null, "the map opens"); w.hud.close()
	ok(p.target.get("use", "") == "wake", "you may wake: %s" % p.target); s.request(2, "bear", [1]); ok(await until.call(func(): return p.on == -2 and w.me().get("act", 0) == Figures.CARRIED), "over a shoulder"); await until.call(never, 0.5); turned = await stick.call(); ok(turned > 0.05, "and while you are carried: %.2f" % turned); ok(p.target.get("use", "") == "wake" and p.cam.global_position.y > p.pos.y + 3.0, "still from above"); p.command("use"); await frames(2); ok(p.target.is_empty() and w.my_stat()[4] <= L.soon, "the time is short at once: %.1f" % w.my_stat()[4]); ok(await until.call(func(): return not p.dead, 30.0), "and up"); ok(p.on == 0 and p.hands() and not f.mine() and me.hp == 100.0, "on your own feet")
	# the other way round
	var home := s.fac.home().center(); var far := home + Vector2(0, 40); p.pos = s.terrain.at(far); b.pos = s.terrain.at(far + Vector2(0, -1.2)); b.pack = {plate = 5}; p.yaw = 0.0; p.pitch = -0.9; await until.call(never, 0.6); s.kill_player(b); ok(await until.call(func(): return f.beside() == 2 and w.titles.has(2)), "a body beside you, and its name says so"); await frames(2); ok(p.target.get("use", "") == "bear", "you may carry them: %s" % p.target); ok(f.tip().contains("half"), "or raise them here")
	press.call(KEY_ALT, true); await until.call(never, 0.5); ok(p.target.get("bar", 0.0) > 0.0 and p.target.text.begins_with("Raise") and p.anim & 31 == Figures.KNEEL, "kneeling: %s" % p.target); var e := s.spawn("enemy", far + Vector2(4, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.cd = 99.0; ok(await until.call(func(): return f._near), "an enemy too near"); await frames(1); ok(p.target.bar == 0.0, "the bar starts over"); s.ents.erase(e.id); press.call(KEY_ALT, false); await until.call(func(): return f._whom == 0); ok(f._whom == 0, "letting go"); await frames(2)
	p.command("use"); ok(await until.call(func(): return b.on == -1 and f.busy()), "on your shoulder"); ok(w.busy() == f and f.press() and w.ents.load_() == 2 and is_equal_approx(p.pace, Data.CARRY.help), "nobody is thrown"); press.call(KEY_ALT, true); await until.call(never, 0.4); ok(f._whom == 0 and not f.hint().contains("{kneel}"), "nothing out here"); press.call(KEY_ALT, false); await frames(2)
	p.pos = s.terrain.at(home + Vector2(0, L.home - 2.0)); await until.call(never, 0.4); ok(f.hint().contains("{kneel}"), "at home"); press.call(KEY_ALT, true); await until.call(never, 0.6); ok(p.target.get("text", "").begins_with("Call") and p.anim & 31 == Figures.KNEEL, "called forth: %s" % p.target); ok(await until.call(func(): return b.dead == 0.0), "and up"); press.call(KEY_ALT, false); await until.call(never, 0.4)
	ok(b.pack == {plate = 5} and b.on == 0 and not w.titles.has(2), "with all they carried"); ok(p.hands() and p.pace == 1.0 and p.manner == 0 and not f.busy(), "your hands are free: %s %s" % [p.bound, p.manner]); var fig: int = w.ents.people[2].fig; ok(w.figs._linen.has(2) and w.figs._on[fig].parts[Look.PARTS.keys().find(Look.ROBE)] == w.figs._made.robe_linen, "in linen"); s.parts.lazarus.linen[2] = 0.01; ok(await until.call(func(): return not w.figs._linen.has(2)), "until it comes off")
	leave(w)
## The rider of a full serpent kneels by the keys that sneak, on either device.
func test_kneel_keys() -> void:
	var was := Pad.on; Pad.on = false; ok(Pad.say("{kneel}") == "ALT", "on the keyboard: " + Pad.say("{kneel}")); Pad.on = true; ok(Pad.find("kneel").size() == 2 and Pad.MAP.ride.rb == "sneak" and Pad.MAP.ride.l3 == "run", "two buttons at once, on a serpent too"); Pad.on = was
## A base with every kind of thing that moves: the picture follows the game, frame by frame.
func test_lives() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; for k in ["harvester", "thopter", "airlifter", "worm", "enemy"]: s.spawn(k, Vector2(90 + 14 * hash(k) % 60, 80), Data.ENEMIES.keys()[0] if k == "enemy" else "")
	for i in 60: Net._process(0.05); await get_tree().process_frame
	ok(w.ents.view.size() >= 4, "%d of them are seen" % w.ents.view.size()); ok(w.player.pos.is_finite(), "you stand somewhere"); var c := get_viewport().get_camera_3d(); ok(c != null and c.global_transform.is_finite(), "and see something"); leave(w)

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

# ---------------------------------------------------------------- wings
func bird_(w: World, kind: String, at: Vector2) -> Sim.Ent:
	var s: Sim = Net.sim; var e := s.spawn(kind, at); e.maxhp = 200.0; e.hp = 200.0; e.y = s.terrain.at(at).y; e.state = "idle"; for i in 120: if not w.ents.view.has(e.id): await frames(1)
	return e
## The silver dove by its keys: up by beating, on by gliding, breath out and in, down again, and off it in the air.
func test_wings_flown() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); p.pos = s.terrain.at(c); var cab: bool = Settings.v.cab; Settings.v.cab = false; var e: Sim.Ent = await bird_(w, "dove", c + Vector2(4, 0))
	var high := func() -> float: return p.vy - s.terrain.height(p.vpos.x, p.vpos.y)
	await seconds(0.3); ok(p.target.get("text", "") == "Fly silver dove", "offered: %s" % p.target); ok(not f.gauge.visible, "no breath on foot"); p.command("use"); await frames(2); ok(p.vehicle == e.id and e.driver == 1, "on it"); ok(f.gauge.visible and p.pad_mode() == "soar" and f.hint().contains("{beat}") and not f.hint().contains("seize"), "a gauge and its keys: %s" % f.hint())
	var node: Node3D = w.ents.view[e.id].node; ok(node.get_node("handR").transform.origin.distance_to(node.get_node("armR").transform.origin) > 0.3 and w.ents.view[e.id].rest > 0.9, "it stands with its wings let down"); p.yaw = 0.7; p.pitch = 0.1; key_(KEY_SPACE, true); await seconds(5.0); key_(KEY_SPACE, false)
	ok(high.call() > 8.0, "five seconds of beating: %.1f m up" % high.call()); var had: float = f.gauge.value; ok(had < 0.95, "which costs breath: %.2f" % had); ok(w.ents.view[e.id].rest < 0.05 and w.ents.view[e.id].gear < 0.3, "wings out, feet in"); var me: Dictionary = w.ents.people[1]; ok(me.act == Figures.SIT and me.at.distance_to(node.transform * (Flyer.BIRDS.dove.pilot as Transform3D).origin) < 0.02, "and you are seen on its back: %d" % me.act)
	p.pitch = 0.0; var y := p.vy; await seconds(2.0); ok(f.gauge.value > had, "gliding brings it back: %.2f" % f.gauge.value); ok(y - p.vy < 9.0, "%.1f m lost in two seconds" % (y - p.vy)); ok(p.p2().distance_to(e.pos) < 2.0 and e.y > 1.0, "the host has it there too")
	key_(KEY_S, true); for i in 1500: if not w.ents.view[e.id].stands: await frames(1)
	key_(KEY_S, false); ok(w.ents.view[e.id].stands and high.call() < 0.2, "spread wings bring it down: %.2f m" % high.call()); var hp: float = w.my_stat()[2]; p.command("use"); await frames(2); ok(p.vehicle == 0 and not f.gauge.visible and w.my_stat()[2] == hp, "off, unhurt")
	await seconds(0.5); p.pos = s.terrain.at(e.pos + Vector2(3, 0)); await seconds(0.3); p.command("use"); await frames(2); ok(p.vehicle == e.id, "on again: %s" % p.target); key_(KEY_SPACE, true); await seconds(5.0); key_(KEY_SPACE, false); var up: float = high.call(); p.command("use"); await frames(1); ok(p.vehicle == 0 and up > 5.0 and p.pos.y - s.terrain.height(p.pos.x, p.pos.z) > up - 3.0, "off in the air: %.1f m" % up)
	for i in 900: if e.state != "idle" or not p.grounded: await frames(1)
	ok(p.grounded and e.state == "idle" and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.3, "and both come down"); Settings.v.cab = cab; leave(w)
## The same through a controller: the trigger beats, the button that hits seizes.
func test_wings_pad() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); p.pos = s.terrain.at(c); var e: Sim.Ent = await bird_(w, "eagle", c + Vector2(5, 0)); await seconds(0.3); p.command("use"); await frames(2)
	var axis := func(a: JoyAxis, v: float) -> void: var ev := InputEventJoypadMotion.new(); ev.device = 0; ev.axis = a; ev.axis_value = v; Input.parse_input_event(ev); Input.flush_buffered_events()
	var push := func(b: JoyButton, down: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	axis.call(JOY_AXIS_TRIGGER_RIGHT, 1.0); await seconds(2.0); ok(Pad.on and p.helm.z > 0.9 and p.vy - s.terrain.height(p.vpos.x, p.vpos.y) > 3.0, "the right trigger beats: %s, %.1f m" % [p.helm, p.vy - s.terrain.height(p.vpos.x, p.vpos.y)]); axis.call(JOY_AXIS_TRIGGER_RIGHT, 0.0); axis.call(JOY_AXIS_TRIGGER_LEFT, 1.0); await frames(3); ok(p.helm.z < -0.9 and w.ents.view[e.id].folds > 0.8, "the left one folds: %s" % p.helm); axis.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis.call(JOY_AXIS_LEFT_Y, 1.0); await frames(3); ok(w.ents.view[e.id].flares > 0.8, "the stick back spreads: %s" % p.helm); axis.call(JOY_AXIS_LEFT_Y, 0.0); push.call(JOY_BUTTON_A, true); await frames(2); ok(f._holds, "A reaches out"); push.call(JOY_BUTTON_A, false); await frames(2); ok(not f._holds, "until it is let go"); Input.joy_connection_changed.emit(0, false); await frames(2); Pad.on = false; leave(w)
## The claws: a raider and a friend, seized at once and let go at once, taken back when the host will not have it. Then you hang there.
func test_claws_seen() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); b.pos = s.terrain.at(c + Vector2(60, 0)); p.pos = s.terrain.at(c)
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var over := func(at: Vector2, up: float) -> void: p.vpos = at; p.vyaw = 0.0; p.vspd = 0.0; p.yaw = 0.0; p.pitch = 0.0; p.vy = s.terrain.at(at).y + up; w.ents.ride.take(at, 0.0, p.vy); b.stamp = s.time; await frames(2)
	var e: Sim.Ent = await bird_(w, "eagle", c + Vector2(5, 0)); await until.call(func(): return p.target.get("use", "") == "enter"); ok(p.target.get("text", "") == "Fly great eagle", "offered: %s" % p.target); p.command("use"); await frames(2)
	var foe := s.spawn("enemy", c + Vector2(20, 0), "raider"); foe.maxhp = 60.0; foe.hp = 60.0; foe.cd = 1e9; var big := s.spawn("enemy", c + Vector2(-30, 0), "champion"); big.maxhp = 1e6; big.hp = 1e6; big.cd = 1e9; await until.call(func(): return w.ents.view.has(foe.id) and w.ents.view.has(big.id))
	await over.call(big.pos, 6.0); ok(f.near() == 0, "a champion is too heavy"); await over.call(foe.pos, 25.0); ok(f.near() == 0, "too far down"); await over.call(foe.pos, 6.0); ok(f.near() == foe.id and p.target.get("text", "").contains("{hit}"), "within reach: %s" % p.target)
	p._press(); var x: Dictionary = w.ents.view[foe.id]; ok(f.mine == foe.id and x.state == "seized", "seized in the same frame"); p._release(); ok(foe.state == "seized", "the host agrees"); await until.call(func(): return not x.has("from"), 1.0); await frames(2); var g := Flyer.grip(w.ents.view[e.id]).origin; ok(f.hung(x, 0.0)[0].distance_to(g) < 0.01 and f.hung(x, 0.0)[2] == Figures.CARRIED, "hangs in the claws"); ok(f.hint().contains("let go"), "and the keys say so: %s" % f.hint())
	await over.call(c + Vector2(0, 20), 9.0); p._press(); p._release(); ok(f.mine == 0 and f._fell.has(foe.id), "let go at once"); await until.call(func(): return not f._fell.has(foe.id) and x.state != "seized", 4.0); ok(foe.state != "seized" and foe.hp < 60.0 and foe.hp > 0.0, "9 m down it hurts: %.0f of 60" % foe.hp); ok(f.hung(x, 0.0).is_empty(), "and then they walk again")
	# the host says no
	foe.hp = 60.0; foe.state = "idle"; await until.call(func(): return x.state != "seized"); var part = s.parts.wings; await over.call(foe.pos, 6.0); s.parts.erase("wings"); p._press(); p._release(); ok(f.mine == foe.id, "shown"); await until.call(func(): return f.mine == 0, 3.0); ok(f.mine == 0 and x.state != "seized", "and taken back"); s.parts.wings = part
	# a friend
	s.ents.erase(foe.id); s.ents.erase(big.id); b.pos = s.terrain.at(c + Vector2(0, -20)); await until.call(func(): return w.ents.people.has(2) and w.ents.people[2].get("at", Vector3.ZERO).distance_to(b.pos) < 1.0); await seconds(0.3); await over.call(Vector2(b.pos.x, b.pos.z), 5.0); ok(f.near() == -2 and p.target.get("text", "").contains("Benjamin"), "a friend: %s" % p.target)
	p._press(); p._release(); var q: Dictionary = w.ents.people[2]; ok(q.on == e.id and q.seat == Data.CLAWS.seat, "at once"); await frames(3); ok(b.on == e.id and q.act == Figures.CARRIED and q.at.distance_to(Flyer.grip(w.ents.view[e.id]).origin) < 0.6, "hangs there: %d, %.2f m" % [q.act, q.at.distance_to(Flyer.grip(w.ents.view[e.id]).origin)]); await until.call(func(): return false, 1.0); ok(f.mine == -2, "and stays")
	p._press(); p._release(); ok(q.on == 0 and f.mine == 0 and w.ents.over.has(2), "and falls when you let go"); await frames(2); ok(b.on == 0, "the host agrees"); await until.call(func(): return not w.ents.over.has(2), 5.0); p.command("use"); await until.call(func(): return p.vehicle == 0 and p.grounded, 6.0)
	# the other way round
	await until.call(func(): return e.state == "idle" and e.driver == 0, 15.0); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); b.pos = s.terrain.at(e.pos); s.request(2, "enter", [e.id]); ok(e.driver == 2, "he flies it"); var y: float = e.y + 6.0; e.y = y; b.steer = Vector3(e.pos.x, y, e.pos.y); p.pos = s.terrain.at(e.pos); s.players[1].pos = p.pos; await until.call(func(): return w.ents.view[e.id].driver == 2 and w.ents.people[2].vehicle == e.id)
	await frames(3); q = w.ents.people[2]; ok(q.act == Figures.SIT and q.at.distance_to(w.ents.view[e.id].node.transform * (Flyer.BIRDS.eagle.pilot as Transform3D).origin) < 0.05, "seen on its back: %d" % q.act); s.request(2, "seize", [-1]); await frames(3); ok(p.on == e.id and p.seat == Data.CLAWS.seat and p.bound and not p.hands() and w.ents.people[1].act == Figures.CARRIED, "seized: %s" % [[p.on, p.seat, p.bound, w.ents.people[1].act]]); ok(w.busy() == f and f.hint() == "{use} let go", "one way out: %s" % f.hint())
	p.command("use"); await frames(2); ok(p.on == 0 and not p.bound and s.players[1].on == 0, "taken"); var hp: float = w.my_stat()[2]; await until.call(func(): return p.grounded and not p.tumbling, 5.0); ok(p.grounded and w.my_stat()[2] == hp, "down, unhurt: %s" % [[p.grounded, p.tumbling, p.pos, p.vel, p.vehicle, p.on, p.dead, p.bound, p.surface(p.pos), w.my_stat()[2], hp]]); leave(w)

# ---------------------------------------------------------------- riding along
## Benjamin drives, you ride along: offered, seated at once, carried without a tremble, and off with the speed of what carried you.
func test_along_seen() -> void:
	for k: String in Data.VILLAGE.seats: ok(EntView.SEATS.get(k, []).size() == Data.VILLAGE.seats[k] or k == "worm", "%s: a place for each of %d" % [k, Data.VILLAGE.seats[k]])
	@warning_ignore("static_called_on_instance")
	ok(EntView.SEATS.keys().all(func(k): return Data.VILLAGE.seats.has(k)) and Data.VILLAGE.seats.worm < Sim.BELLY, "and none that nobody may take"); ok(Voice._room(0, 7, 255) == 0 and Voice._room(0, 7, 2) == 0 and Voice._room(0, 7, 100) == 7 and Voice._room(3, 0, 0) == 3, "only a hull or a belly shuts sound in"); ok(Voice.with(3, 0, 0) == Voice.with(0, 3, 1) and Voice.with(0, 3, 100) != Voice.with(0, 3, 1) and Voice.with(0, 3, 255) == 0 and Voice.with(0, -3, 0) == 0, "a driver and their passenger are together, nobody else")
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); var cc := s.join(3, "Cy"); w.stat(2)
	var until := func(k: Callable, most := 4.0) -> bool:
		var e := now() + int(most * 1000.0); while not k.call() and now() < e: b.stamp = s.time; cc.stamp = s.time; await get_tree().process_frame
		return k.call()
	for k in [["harvester", ""], ["thopter", ""], ["airlifter", ""], ["harvester", "leviathan"]]:
		s.ents.clear(); p.pos = s.terrain.at(c); p.vel = Vector3.ZERO; b.pos = p.pos; cc.pos = s.terrain.at(c + Vector2(60, 0)); var e := s.spawn(k[0], c + Vector2(13.5 if k[1] else 5.0, 0), k[1]); e.maxhp = 1e6; e.hp = 1e6; e.y = s.terrain.at(e.pos).y; e.state = "idle"
		ok(await until.call(func(): return w.ents.view.has(e.id) and p.target.get("use", "") == "enter"), "%s: empty it is yours to drive: %s" % [k, p.target]); s.request(2, "enter", [e.id]); s.hold(cc, e.id, 0)
		ok(await until.call(func(): return p.target.get("use", "") == "along"), "%s: offered: %s" % [k, p.target]); if p.target.get("use", "") != "along": continue
		p.command("use"); ok(p.on == e.id and p.seat == 1 and me.on == e.id and me.seat == 1, "%s: the first free place, at once" % [k]); ok(p.hands() and p.aboard(), "hands are free"); p.set_build("belt1"); ok(p.build == "", "but not to build"); await frames(2)
		var L: Transform3D = EntView.SEATS[k[1] if k[1] else k[0]][1]; var off := 0.0
		var seen: Vector3 = w.ents.view[e.id].node.position; for i in 90:   # it goes 9 m/s under them, as its driver's machine says
			e.pos += Vector2(9.0 * get_process_delta_time(), 0); e.yaw += 0.3 * get_process_delta_time(); b.steer = Vector3(e.pos.x, e.y, e.pos.y); b.steer_yaw = e.yaw; b.stamp = s.time; await get_tree().process_frame
			off = maxf(off, p.pos.distance_to(w.ents.view[e.id].node.transform * L.origin)); off = maxf(off, w.ents.people[1].at.distance_to(p.pos)); off = maxf(off, w.ents.people[3].at.distance_to(w.ents.view[e.id].node.transform * (EntView.SEATS[k[1] if k[1] else k[0]][0] as Transform3D).origin))
		var way: float = seen.distance_to(w.ents.view[e.id].node.position); ok(off < 0.002 and way > 3.0, "%s: %.3f m from their places on the way of %.1f m" % [k, off, way]); ok(w.ents.people[1].act == EntView.POSES.get(k[0], Figures.IDLE), "%s: they sit as it is made for: %d" % [k, w.ents.people[1].act])
		p.weapon = 1; p.attack(false); await frames(2); ok(w.ents.people[1].act == Figures.LIGHT and p.act == Figures.LIGHT, "%s: a blade is swung from there" % [k]); await until.call(func(): return p.act == 0, 1.0); p.weapon = 0
		s.request(2, "exit", [e.pos, e.y, e.yaw]); await frames(1); ok(p.on == e.id and s.held_by(e.id).size() == 2, "%s: the driver goes, you stay" % [k]); f._vel = Vector3(9, 0, 3); p.command("use"); ok(p.on == 0 and me.on == 0, "off"); await frames(1); ok(p.vel.x > 6.0 and p.vel.z > 1.5 and p.vel.y > 1.0 and not p.tumbling and not p.grounded, "%s: with its speed, %s" % [k, p.vel]); await until.call(func(): return p.grounded, 3.0); s.let_go(cc)
	# full
	s.ents.clear(); var h := s.spawn("harvester", p.p2() + Vector2(5, 0)); h.maxhp = 1e6; h.hp = 1e6; b.vehicle = h.id; h.driver = 2; b.steer = Vector3(h.pos.x, h.y, h.pos.y); b.steer_yaw = h.yaw; s.hold(cc, h.id, 0); for i in 2: s.hold(s.join(8 + i, "R%d" % i), h.id, i + 1)
	await until.call(func(): return w.ents.people.has(9) and w.ents.people[9].on == h.id); await frames(2); ok(p.target.get("use", "") != "along", "full: not offered: %s" % p.target); var at := p.pos; p.climb("along", [h.id, 1], h.id, 1, p.pos); await frames(2); ok(p.on == 0 and p.pos.distance_to(at) < 0.5 and Vector2(p.vel.x, p.vel.z).length() < 0.5, "and whoever is refused stands where they stood: %s" % (p.pos - at))
	# below you is out of a blade's reach
	var low := s.spawn("enemy", p.p2() + Vector2(0, -1.5), "raider"); low.maxhp = 1e6; low.hp = 1e6; low.cd = 99.0; low.state = "stagger"; await until.call(func(): return w.ents.view.has(low.id)); p.pos = s.terrain.at(low.pos + Vector2(0, 1.5)); var y := p.pos.y; p.pos.y = y + 7.0; ok(low.id in w.ents.cut(false, 0.0), "7 m under you"); p.pos.y = y + 9.0; ok(low.id not in w.ents.cut(false, 0.0), "not 9 m"); s.ents.clear(); p.pos.y = y; leave(w)
## Behind the rider of a serpent, and thrown off by them. And the other way round: you ride, hold it back, and turn too hard.
func test_along_worm_seen() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); s.gear["*"] = ["hooks"]; w.stat(2)
	var e := s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; b.pos = s.terrain.at(c); var pace := [0.0]
	var go := func(k: Callable, most := 4.0) -> bool:   # Benjamin steers it as his own machine would
		var end := now() + int(most * 1000.0)
		while not k.call() and now() < end:
			b.stamp = s.time; if b.worm: var dt := get_process_delta_time(); e.yaw += 0.05 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * pace[0] * dt; b.steer = Vector3(e.pos.x, 0, e.pos.y); b.steer_yaw = e.yaw
			await get_tree().process_frame
		return k.call()
	var never := func() -> bool: return false
	p.pos = s.terrain.at(c + Vector2(100, 100)); await go.call(func(): return w.ents.worms.known(e.id)); s.request(2, "mount", [e.id]); ok(b.worm == e.id, "Benjamin rides"); pace[0] = 9.0; await go.call(never, 2.5)
	var stand := func() -> void: var r: Vector3 = w.ents.worms.back(e.id, 3).origin; p.pos = s.terrain.at(Vector2(r.x, r.z) + Vector2(cos(e.yaw), -sin(e.yaw)) * 9.0); p.vel = Vector3.ZERO
	stand.call(); await go.call(never, 0.2); stand.call(); ok(await go.call(func(): return p.target.get("use", "") == "along", 1.0), "held back, you may climb on: %s, %.1f m/s" % [p.target, w.ents.view[e.id].spd]); p.command("use"); ok(p.on == e.id and p.seat == 0 and me.on == e.id, "behind him, and no hooks are asked for"); await go.call(never, 0.6)
	ok(p.pos.distance_to(w.ents.worms.back(e.id, 3).origin) < 0.05 and w.ents.people[1].act == Figures.RIDE and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 4.0, "on its back: %.2f m off" % p.pos.distance_to(w.ents.worms.back(e.id, 3).origin)); pace[0] = 21.0; await go.call(never, 1.0); ok(f._vel.length() > 12.0, "as fast as it goes: %.1f" % f._vel.length())
	s.request(2, "along_shake", []); ok(p.on == 0 and p.tumbling and p.vel.length() > 20.0, "shaken off, through the air: %s" % p.vel); await frames(2); ok(p.tumbling and p.target.get("text", "") == "Benjamin shook you off" and f.busy(), "and you read who did it: %s" % p.target); await go.call(func(): return not p.tumbling); await frames(2); ok(p.hands() and not f.busy() and p.target.get("text", "") != "Benjamin shook you off", "then you stand")
	# too fast to climb on, and he lets go while you sit there
	stand.call(); await go.call(never, 0.5); stand.call(); await frames(1); ok(p.target.get("use", "") != "along", "not at %.0f m/s" % w.ents.view[e.id].spd); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); s.hold(me, e.id, 0); await go.call(never, 0.5); ok(p.on == e.id, "behind him again"); var at := p.pos; s.request(2, "dismount", []); s.tick(); ok(p.on == 0 and p.pos.distance_to(at) < 3.0, "he is off, so are you, right there: %.1f m" % p.pos.distance_to(at)); await frames(1); await frames(1); ok(p.vel.y > -4.0 and Vector2(p.vel.x, p.vel.z).length() > 8.0, "with its speed: %s" % p.vel)
	# you ride. The host is told where you are: 70 m at one stroke it would otherwise know only a thirtieth of a second later, and the serpent can be there before
	s.ents.clear(); e = s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; p.pos = s.terrain.at(c); me.pos = p.pos; await go.call(func(): return w.ents.worms.known(e.id)); p.yaw = e.yaw; Net.send("mount", [e.id]); ok(p.worm == e.id, "you ride"); s.hold(b, e.id, 0); var press := func(k: Key, down: bool) -> void: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; Input.parse_input_event(v)
	await go.call(never, 0.4); ok(p.trot == 21.0, "at a run"); p.control = true; press.call(KEY_S, true); ok(await go.call(func(): return p.trot == 9.0, 4.0), "held back: %.1f" % p.trot); w.hud._hint(); ok(w.hud.hint.text.contains("{rein}"), w.hud.hint.text); s.hold(s.join(3, "Cy"), e.id, 101); ok(await go.call(func(): return w.feature("jonah").full(e.id), 2.0), "with somebody in its belly"); w.hud._hint(); ok(w.hud.hint.text == w.hud.RIDING + "     {kneel} make it cough", w.hud.hint.text); s.leave(3); press.call(KEY_S, false); ok(await go.call(func(): return p.trot == 21.0, 4.0), "and off again")
	var hard := now(); while b.on and now() - hard < 12000: p.yaw = e.yaw + 1.5; b.stamp = s.time; await get_tree().process_frame
	ok(b.on == 0 and now() - hard > 1500, "a hard turn for %.1f s shakes him off" % ((now() - hard) * 0.001)); leave(w)
## Pictures given by hand, each of another length, as a busy machine has them. By the clock of tests/run.sh all of them are a sixtieth, and what takes that
## for granted is not seen. `each`: moves things on by one tick of the host. A call of what this gives is one picture, and says how long it was.
func uneven_(w: World, each := Callable()) -> Callable:
	var count := [0, 0.0]; w.set_process(false); Net.set_process(false); Net._acc = 0.0
	return func() -> float:
		var dt: float = [0.008, 0.05, 0.021, 0.034][count[0] % 4]; count[0] += 1; count[1] += dt
		while count[1] >= Data.TICK:
			count[1] -= Data.TICK; if Net.sim.players.has(2): Net.sim.players[2].stamp = Net.sim.time
			if each.is_valid(): each.call()
			Net._process(Data.TICK)
		w._process(dt); return dt
## Behind the rider of a serpent, and with somebody behind you, on a machine whose pictures never take equally long: how fast it goes, how fast you leave it and how long a hard turn lasts do not hang on that.
func test_along_uneven() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); s.gear["*"] = ["hooks"]; w.stat(2); var pace := [9.0]
	var e := s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; b.pos = s.terrain.at(c); p.pos = s.terrain.at(c + Vector2(100, 100))
	var go := uneven_(w, func() -> void: if b.worm: e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * pace[0] * Data.TICK; b.steer = Vector3(e.pos.x, 0, e.pos.y); b.steer_yaw = e.yaw)
	for i in 20: go.call()
	s.request(2, "mount", [e.id]); for i in 120: go.call()
	var off := 0.0; for i in 40: go.call(); off = maxf(off, absf(w.ents.view[e.id].spd - 9.0))
	ok(b.worm == e.id and off < 1.0, "seen as fast as it is: %.1f m/s off" % off)
	s.hold(me, e.id, 0); pace[0] = 21.0; for i in 100: go.call()
	off = 0.0; for i in 40: go.call(); off = maxf(off, absf(f._vel.length() - 21.0))
	ok(p.on == e.id and off < 3.0, "and so would you be, getting off: %.1f m/s off" % off); s.request(2, "dismount", []); for i in 30: go.call()
	s.ents.clear(); e = s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; p.pos = s.terrain.at(c); me.pos = p.pos; for i in 20: go.call()
	p.yaw = e.yaw; Net.send("mount", [e.id]); s.hold(b, e.id, 0); for i in 12: go.call()
	var hard := 0.0; while b.on and hard < 12.0: p.yaw = w.ents.view[e.id].yaw + 1.5; hard += go.call()
	ok(p.worm == e.id and b.on == 0 and hard > Data.VILLAGE.whip_t - 0.1 and hard < Data.VILLAGE.whip_t + 0.6, "a hard turn shakes off after %.1f s" % hard); Net.set_process(true); leave(w)
## What stands on the Behemoth is the same on both sides, also for who comes later, and shelves there count for both.
func test_deck_mirror() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.raid_t = 1e9; s.worm_cd = 1e9; for k in Data.ITEMS: s.storage[k] = 1000
	var f := w.feature("village"); var part: Village = s.parts.village; var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.state = "idle"; var b := s.join(2, "Benjamin"); var q := Vector3(2.6, 0.3, 38.0); b.stamp = s.time; b.pos = part.hull(e) * q; s.request(2, "deck_on", [e.id, q]); ok(b.seat == Sim.WALKS, "up"); b.deck = Vector3(0, Deck.Y, 4)
	for x in 2: for t in [["panel", 0], ["panel", 1]]: s.request(2, "deck_build", [t[0], Vector2i(x, x), t[1]])
	s.request(2, "deck_build", ["crate", Vector2i(4, 4), 0]); s.request(2, "deck_build", ["mast", Vector2i(6, 6), 0]); s.request(2, "deck_remove", [72]); await frames(2); ok(f.deck.rows() == part.deck.rows() and f.deck.pieces() == 5, "the same here: %s" % [f.deck.rows()]); ok(w.fac.all.values().all(func(x): return x.type != "mast"), "and nothing of it on the plateau")
	b.pack = {plate = 40}; var chest: Factory.B = part.deck.of("crate")[0]; e.pos = Vector2(0, 400); s.request(2, "deck_load", [chest.id]); await frames(2); ok(f.deck.piece(chest.id).data.chest == {plate = 40}, "what lies in a chest is known here"); e.pos = Vector2(60, 60)
	await get_tree().create_timer(0.8).timeout; ok(w.fac.extra.mast and w.fac.trading(), "its mast calls the traders"); f.deck.clear(); f.hello(part.hello(b)); ok(f.deck.rows() == part.deck.rows(), "whoever comes later knows of it"); s.happen("giant_lost", "", ["behemoth"]); await frames(2); ok(f.deck.pieces() == 0 and part.deck.pieces() == 0, "gone on both sides"); leave(w)

func test_deck_trowel() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var v = h[5]; var f := w.feature("trowel"); for k in Data.ITEMS: s.storage[k] = 500
	s.techs.steelwork = true; s.techs.frames = true; me.pos = s.parts.village.hull(e) * Vector3(0, Deck.Y, 5); s.request(1, "deck_on", [e.id, Vector3(0, Deck.Y, 5)]); v.put(e.id, Vector3(0, Deck.Y, 5)); s.request(1, "deck_build", ["crate", Vector2i(3, 6), 0]); await frames(3)
	var b: Factory.B = v.deck.of("crate")[0]; var look := func() -> void:
		v.q = Vector3(0, Deck.Y, 5.0); p.vel = Vector3.ZERO; var d: Vector3 = Deck.place(b) + Vector3.UP * 0.6 - v.q - Vector3.UP * 1.58; p.yaw = (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.first_person = true; for i in 30: look.call(); await frames(1)
	p.command("trowel"); ok(f.out, "the trowel on the deck"); for i in 5: look.call(); await frames(1)
	ok(f.here == b, "what you look at: %s" % [f.here]); var c: Dictionary = f.card(); ok(c.get("tier", 0) == 2 and c.get("pay") == Tiers.step("crate", 1, 2), "the card: %s" % [c])
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p._press(); p._release()
	var step := Tiers.step("crate", 1, 2); var k: String = step.keys()[0]; ok(b.tier == 2 and w.st.storage[k] == had[k] - step[k], "raised and paid at once: %d" % b.tier); w._on("draised", [[], w.my_id, Net.sent]); ok(b.tier == 1 and w.st.storage == had and w.guess._spent.is_empty(), "refused: taken back, %d" % b.tier)
	p._press(); p._release(); w.guess.caught_up(Net.sent); ok(b.tier == 1 and f._asked.is_empty() and f._above.is_empty(), "never answered: taken back as well"); Net.sim = sim
	look.call(); await frames(1); p._press(); p._release(); await frames(3); ok(s.parts.village.deck.piece(b.id).tier == 2 and b.tier == 2 and v.view.sets.trim_crate_2.ids == [b.id], "with the host here: %d, with its trim" % b.tier); leave(w)

# ---------------------------------------------------------------- walking on the Behemoth
func key_(k: Key, down: bool) -> void: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; Input.parse_input_event(v); Input.flush_buffered_events()
## [world, its rules, the hull, you, what the host knows of you, the feature, until: waits for something while your friends' machines go on]. The hull stands on the plateau and has a driver.
func hull_() -> Array:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 1e6; e.hp = 1e6; e.quiet = 1e9; e.yaw = 0.7; e.state = "idle"; s.join(2, "Benjamin"); e.driver = 3; s.join(3, "Cy").vehicle = e.id
	var until := func(k: Callable, most := 4.0) -> bool:
		var end := now() + int(most * 1000.0); while not k.call() and now() < end: s.players[2].stamp = s.time; await get_tree().process_frame
		return k.call()
	w.player.weapon = 0; w.player.control = true; ok(await until.call(func(): return w.ents.view.has(e.id)), "it is there"); await frames(2); return [w, s, e, w.player, s.players[1], w.feature("village"), until]
## Where somebody is seen on it.
func on_(w: World, e: Sim.Ent, at: Vector3) -> Vector3: return (w.ents.view[e.id].node as Node3D).transform.affine_inverse() * at
func to_(w: World, e: Sim.Ent, q: Vector3) -> Vector3: return (w.ents.view[e.id].node as Node3D).transform * q
## What another machine says about where it is on the deck counts, unless it is about something else.
func test_deck_told() -> void:
	var s := Sim.new(5); s.join(1, "A"); var p := s.join(2, "B"); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.yaw = 0.7; var net = Net.get_script().new(); net.sim = s; var q := Vector3(3, 17.75, 2)
	var say := func(at: Vector3, frame: int) -> void: net._apply_state(2, [at, 0.25, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 7.0, 0, 0.5, frame])
	p.pos = s.terrain.at(Vector2(70, 70)); var was := p.pos; say.call(q, e.id); ok(p.pos == was and absf(p.yaw - 0.95) < 0.001, "on foot by what the host knows: they stay, %s" % p.pos); say.call(was + Vector3.RIGHT, 0); ok(p.pos == was + Vector3.RIGHT, "and walk")
	p.deck = Vector3(0, 17.75, 0); s.hold(p, e.id, 255); say.call(q, e.id); ok(p.deck == q and p.pos.distance_to(s.parts.village.hull(e) * q) < 0.01 and absf(p.yaw - 0.95) < 0.001 and absf(p.look - 1.2) < 0.001, "up there: %s, %.2f" % [p.deck, p.yaw]); var up := p.pos
	for f in [0, 7777]: say.call(Vector3(9, 9, 9), f); ok(p.deck == q and p.pos == up, "nothing about the ground or another hull: %d" % f)
	s.hold(p, e.id, 0); say.call(Vector3(9, 9, 9), e.id); ok(p.deck == q, "nor from a seat"); net.free()
## The word that they climbed up can get lost and comes again later. Their places do not wait for it. But one from before they left puts nobody up again.
func test_deck_early() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.join(2, "C"); s.join(3, "D"); var p := s.join(4, "B"); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.yaw = 0.7; var net = Net.get_script().new(); net.sim = s; var up := Vector3(2.6, 0.3, 38.0); var hull := s.parts.village.hull(e) as Transform3D
	var say := func(at: Vector3, frame: int) -> void: net._apply_state(4, [at, 0.25, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 7.0, 0, 0.5, frame])
	var foot := hull * up; say.call(foot, 0); ok(p.on == 0, "on foot"); say.call(up, e.id); ok(p.on == e.id and p.seat == 255 and p.deck == up and p.pos.distance_to(foot) < 0.01, "their place says that they are up there: %d, %s" % [p.on, p.deck])
	say.call(up + Vector3(0, 0.3, -0.6), e.id); ok(p.deck.z < 37.5, "and on they go"); s.request(4, "deck_on", [e.id, up]); ok(p.on == e.id and p.deck.z < 37.5, "the word that comes late puts nobody back: %s" % p.deck)
	s.request(4, "deck_off", [foot]); say.call(up, e.id); say.call(up, e.id); ok(p.on == 0 and p.pos == foot, "an old place puts nobody up again"); say.call(foot + Vector3.RIGHT, 0); ok(p.pos == foot + Vector3.RIGHT, "and they walk"); s.time += 1.0; say.call(up, e.id); ok(p.on == e.id, "until they climb up once more")
	s.let_go(p, foot); say.call(foot, 0); s.time += 1.0; s.request(4, "deck_on", [e.id, up]); s.request(4, "deck_off", [foot]); say.call(up, e.id); s.time += 0.3; say.call(up, e.id); ok(p.on == 0 and p.pos == foot, "on and off before the host heard a place up there: the late one pulls nobody back: %s" % p.pos)
	s.time += 1.0; say.call(up, e.id); ok(p.on == e.id, "who is up there later is up there"); s.let_go(p, foot); say.call(foot, 0); s.time += 1.0; s.kill_player(p); say.call(up, e.id); ok(p.on == 0, "nobody who has fallen"); p.dead = 0.0; say.call(foot, 0); p.pos = foot + Vector3(90, 0, 0); say.call(up, e.id); ok(p.on == 0, "nor from far away")
	say.call(foot, 0); s.parts.sabbath.begin(); for k in [1, 4]: s.request(k, "game_call" if k == 1 else "game_join", ["hide"] if k == 1 else [])
	var g: Games = s.parts.games; g.time_left = 0.01; s.tick(); ok(g.plays(p) and p.on == 0, "a game: %s" % g.phase); p.pos = foot; say.call(up, e.id); s.request(4, "deck_on", [e.id, up]); ok(p.on == 0, "who plays hides elsewhere"); s.players[2].pos = foot; s.request(2, "deck_on", [e.id, up]); ok(s.players[2].on == e.id, "whoever does not play may"); net.free()
## Up the stair, about, against rail and posts, along with it, and off again, without a key for any of it.
func test_deck_walk() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	p.pos = to_(w, e, Vector3(2.6, 0, 41)); p.pos.y = s.terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.yaw = turn.call(); var last := [on_(w, e, p.pos)]; var jump := [0.0]; var wide := [0.0]
	var look := func() -> void: var q := on_(w, e, p.pos); jump[0] = maxf(jump[0], q.distance_to(last[0])); last[0] = q; wide[0] = maxf(wide[0], Vector2(q.x / Deck.TOP_AXES.x, (q.z - Deck.MIDDLE) / Deck.TOP_AXES.y).length() if q.z < 10.0 else 0.0)
	key_(KEY_W, true); ok(await until.call(func(): look.call(); return p.on == e.id), "up the first step by walking"); ok(p.seat == Sim.WALKS and p.hands() and p.stands() and me.on == e.id and me.seat == 255, "the host agrees at once"); ok(await until.call(func(): look.call(); return f.q.z < 6.0, 20.0), "all the way: %s" % f.q); ok(jump[0] < 0.6, "no jump on the way: %.2f m" % jump[0]); ok(f.q.y == Deck.Y and p.grounded and me.deck.distance_to(f.q) < 1.5 and me.pos.y > s.terrain.height(60, 60) + 15.0, "on the deck: %s, %s" % [f.q, me.deck])
	# the rail, all round
	for a in [0.5, 2.4, -1.6]: f.q = Vector3(6.0 * -sin(a), Deck.Y, 2.6 - 10.0 * cos(a)); p.yaw = turn.call() + a; var end := now() + 1500; key_(KEY_SHIFT, true); while now() < end: look.call(); await get_tree().process_frame
	key_(KEY_SHIFT, false); ok(wide[0] < 1.0 and wide[0] > 0.8 and p.on == e.id, "the rail holds: %.3f of the way out" % wide[0])
	for c in [Deck.POSTS[0], Deck.POSTS[2], Deck.POSTS[5], Deck.POSTS[8]]: f.q = Vector3(c.x * 0.7, Deck.Y, c.y - 3.2 * signf(c.y)); p.vel = Vector3.ZERO; var to := Vector2(c.x - f.q.x, c.y - f.q.z); p.yaw = turn.call() + atan2(-to.x, -to.y); var least := [9.0]; await until.call(func(): least[0] = minf(least[0], Vector2(f.q.x - c.x, f.q.z - c.y).length()); return false, 1.0); ok(least[0] > c.z + 0.29, "round a post at %s: %.2f" % [c, least[0]])
	key_(KEY_W, false); await until.call(func(): return p.ground_speed < 0.01, 2.0); await frames(2); ok(w.ents.people[1].at == p.pos, "your body is where you are")
	# it drives and turns
	f.q = Vector3(4, Deck.Y, 9); await frames(2); var stood: Vector3 = f.q; var rel := angle_difference(turn.call(), p.yaw); var from := p.pos; var off := [0.0, 0.0]; var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.12 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 5.0 * dt
	await until.call(func(): go.call(); off[0] = maxf(off[0], on_(w, e, p.pos).distance_to(stood)); off[1] = maxf(off[1], absf(angle_difference(angle_difference(turn.call(), p.yaw), rel))); return false, 3.0); ok(off[0] < 0.01 and off[1] < 0.001 and p.pos.distance_to(from) > 8.0, "standing you go along, %.1f m, %.4f m off, view %.5f off" % [p.pos.distance_to(from), off[0], off[1]])
	# in the air you are in its frame too
	last[0] = f.q; p.command("jump"); ok(not p.grounded, "a jump"); await until.call(func(): go.call(); return p.grounded and f.q.y == Deck.Y); ok(Vector2(f.q.x - stood.x, f.q.z - stood.z).length() < 0.05, "lands where it began: %s" % f.q)
	ok(p.on == e.id and p.seat == 255, "still up there"); leave(w)
## Off it again: over the rail with its speed, out of the air onto it, down the stair, and refused.
func test_deck_leave() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.12 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 5.0 * dt
	s.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 2)); await frames(2); ok(p.on == e.id and p.seat == 255, "up there")
	f.q = Vector3(8.0, Deck.Y, 2.0) + Vector3(0, 0, 4); p.yaw = turn.call() - PI * 0.5; await until.call(func(): go.call(); return false, 0.4); p.command("jump"); p.vel.y = 9.0; key_(KEY_W, true); var fast := Vector3.ZERO; ok(await until.call(func(): go.call(); return p.on == 0, 6.0), "over the rail and down the shell: %s" % f.q); fast = p.vel; key_(KEY_W, false); ok(me.on == 0 and not p.tumbling and p.hands(), "off on your own feet")
	var way := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); ok(fast.dot(way) > 2.5 and fast.dot(way) < 8.0, "with its speed: %.1f" % fast.dot(way)); ok(await until.call(func(): return p.grounded, 6.0), "to the ground"); await until.call(func(): return false, 0.3); ok(p.on == 0 and me.pos.distance_to(p.pos) < 2.0, "and the host knows where")
	# out of the air onto the deck
	await until.call(func(): return false, 0.5); p.pos = to_(w, e, Vector3(-3, Deck.Y + 6.0, 0)); p.vel = Vector3.ZERO; p.grounded = false; me.pos = p.pos; await frames(1); ok(await until.call(func(): return p.on == e.id and p.grounded, 4.0) and absf(f.q.y - Deck.Y) < 0.01, "a fall ends there: %s" % f.q)
	# down the stair on foot
	f.q = Vector3(2.6, Deck.Y, 14); p.yaw = turn.call() + PI; key_(KEY_W, true); ok(await until.call(func(): return p.on == 0, 15.0), "down and out"); ok(p.grounded and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 1.0, "at the foot of it: %.2f" % (p.pos.y - s.terrain.height(p.pos.x, p.pos.z))); await until.call(func(): return false, 0.4); ok(p.on == 0, "and away"); key_(KEY_W, false)
	# the host will not have it
	me.vehicle = 1; p.pos = to_(w, e, Vector3(2.6, 0.5, 38.4)); p.yaw = turn.call(); key_(KEY_W, true); var sent := Net.sent; await until.call(func(): return false, 0.6); key_(KEY_W, false); ok(p.on == 0 and Net.sent - sent <= 4, "refused: on the ground, and not asked for in every frame: %d" % (Net.sent - sent)); me.vehicle = 0; leave(w)
## Whoever gets onto it while it drives, as fast as it is, stands still up there, and whoever leaves it is as fast as it was, however long the picture takes in which they do.
func test_deck_speed() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var go := uneven_(w, func() -> void: e.yaw += 0.1 * Data.TICK; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 8.0 * Data.TICK); var on := []; var off := []; for i in 60: go.call()
	for k in 4:
		p.pos = to_(w, e, Vector3(-3, Deck.Y + 1.0, 0)); h[4].pos = p.pos; p.vel = Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * 8.0; p.grounded = false; f._shy = 0.0; for i in 60 + k: go.call(); if p.on: break
		var at: Vector3 = f.q; var v := Vector2(p.vel.x, p.vel.z).length(); for i in 12: go.call()
		if p.on != e.id or v > 1.2 or Vector2(f.q.x - at.x, f.q.z - at.z).length() > 0.25: on.append([p.on, v, f.q - at])
		for i in k: go.call()
		p.vel = Vector3.ZERO; f._leave(); v = Vector2(p.vel.x, p.vel.z).dot(Vector2(-sin(e.yaw), -cos(e.yaw))); if p.on or absf(v - 8.0) > 1.2: off.append([p.on, v])
	ok(on.is_empty(), "up there they stand still: %s" % [on]); ok(off.is_empty(), "and off it they are as fast as it was: %s" % [off]); Net.set_process(true); leave(w)
## Others change over: off a seat they go on from where you saw them sit, and what is said of them from before they changed over is no place in the new frame.
func test_seen_over() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; var go := uneven_(w); var o: Dictionary = w.ents.people[2]; h[3].pos = s.terrain.at(Vector2(0, 0))
	var big := s.spawn("harvester", Vector2(0, 60), "leviathan"); big.maxhp = 1e6; big.hp = 1e6; big.state = "idle"; s.hold(b, big.id, 1); for i in 30: go.call()
	var sat: Vector3 = o.at; ok(o.on == big.id and o.seat == 1 and sat.distance_to(b.pos) > 2.0, "on a seat, far from where the host counts them: %.1f m" % sat.distance_to(b.pos))
	s.let_go(b, sat); var far := 0.0; for i in 30: go.call(); far = maxf(far, o.at.distance_to(sat))
	ok(o.on == 0 and far < 0.1, "off it they are where you saw them: %.2f m" % far)
	# onto the deck and off it by your own hand: for a moment the host still speaks of the other frame
	for up: bool in [true, false]:
		var q := Vector3(3, Deck.Y, 4) if up else Vector3(2.6, 0.3, 41); var to := to_(w, e, q); var away := func() -> float: return on_(w, e, o.at).distance_to(q) if up else o.at.distance_to(to)
		w.ents.claim(2, e.id if up else 0, Sim.WALKS if up else 0, to); far = 0.0
		for i in 12: go.call(); far = maxf(far, away.call())
		if up: b.deck = q; s.hold(b, e.id, Sim.WALKS)
		else: s.let_go(b, to)
		for i in 20: go.call(); far = maxf(far, away.call())
		ok(o.frame == (e.id if up else 0) and far < 0.1, "%s: never anywhere else: %.2f m" % ["set down up there" if up else "taken down", far])
	Net.set_process(true); leave(w)
## You fall up there, lie there and get up there. And with a friend on your shoulder: up, down beside you, and out over the rail.
func test_deck_friend() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	p.pos = to_(w, e, Vector3(2.6, 0, 40)); p.pos.y = s.terrain.height(p.pos.x, p.pos.z); p.yaw = e.yaw; b.pos = p.pos + p.fwd() * 1.2; await until.call(never, 0.5); ok(p.target.get("use", "") == "lift", "in reach: %s" % p.target); p.command("use"); ok(b.on == -1, "on your shoulder"); key_(KEY_W, true); var up := func() -> bool:
		for c in s.parts.carry.chain.values(): c[0] = s.time   # a prank does not last that long, help does
		return f.q.z < 8.0 and p.on == e.id
	ok(await until.call(up, 25.0), "up the stair with them"); key_(KEY_W, false); await until.call(never, 0.4)
	ok(b.on == -1 and w.ents.load_() == 2 and p.manner == Figures.CARRY and w.ents.people[2].at.distance_to(p.pos) < 2.5, "still there"); ok(p.target.get("use", "") == "set_down", "you may set them down: %s" % p.target); p.command("use"); ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(f.q) < 1.3 and p.manner == 0, "beside you: %s" % b.deck); var at := b.deck; await until.call(never, 0.6); ok(on_(w, e, w.ents.people[2].at).distance_to(at) < 0.02 and w.ents.people[2].on == e.id, "and there you see them")
	s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.feature("carry").rest.clear(); f.q = at + Vector3(0, 0, 1.2); p.yaw = w.ents.view[e.id].node.transform.basis.get_euler().y; ok(await until.call(func(): return p.target.get("use", "") == "lift", 2.0), "again: %s" % p.target); p.command("use"); ok(b.on == -1, "lifted up there"); await until.call(never, 0.3); var seen: Vector3 = w.ents.people[2].at; e.lift = 0.5; e.pos += Vector2(12, 0); p._press(); ok(b.on == 0 and w.feature("carry")._air.has(2), "and thrown"); ok(b.pos.distance_to(s.parts.village.hull(e) * on_(w, e, seen)) < 0.3, "from your shoulder, though the host has the hull elsewhere: %.2f m" % b.pos.distance_to(s.parts.village.hull(e) * on_(w, e, seen))); e.lift = 0.0; e.pos -= Vector2(12, 0); await until.call(never, 0.3)
	# you fall
	f.q = Vector3(-4, Deck.Y, 5); await until.call(never, 0.2); s.kill_player(me); ok(p.dead and p.on == e.id and me.on == e.id and me.deck.distance_to(Vector3(-4, Deck.Y, 5)) < 0.3, "you lie up there: %s" % me.deck); var from := p.pos; await until.call(func(): e.pos += Vector2(4.0 * get_process_delta_time(), 0); return false, 1.0)
	ok(p.pos.distance_to(from) > 1.5 and on_(w, e, p.pos).distance_to(me.deck) < 0.01 and w.ents.people[1].at.distance_to(p.pos) < 0.01, "and go with it"); b.pos = me.pos; b.deck = me.deck; s.hold(b, e.id, 255); if me.dead > 0.0: s.parts.lazarus.raise(me, b, 2)
	await frames(2); ok(not p.dead and p.on == e.id and p.seat == 255 and on_(w, e, p.pos).distance_to(me.deck) < 0.3, "up again, up there: %s" % on_(w, e, p.pos)); leave(w)
## You lie up there when the Behemoth is lost: then you lie on the ground, where everybody sees you, and do not hang in the air.
func test_deck_fallen() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var never := func() -> bool: return false
	me.pos = s.parts.village.hull(e) * Vector3(-4, Deck.Y, 5); s.request(1, "deck_on", [e.id, Vector3(-4, Deck.Y, 5)]); f.put(e.id, Vector3(-4, Deck.Y, 5)); await until.call(never, 0.3); s.kill_player(me); await until.call(never, 0.3); ok(p.dead and p.on == e.id and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 12.0, "you lie up there")
	s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"]); await until.call(func(): return p.on == 0, 2.0); await until.call(never, 0.5); ok(me.on == 0 and p.on == 0 and p.dead, "it is lost"); ok(p.pos.distance_to(me.pos) < 0.1 and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.5, "you lie where the host has you: %.1f m apart, %.1f m over the ground" % [p.pos.distance_to(me.pos), p.pos.y - s.terrain.height(p.pos.x, p.pos.z)]); leave(w)
## From up there no pattern is hung, laid or carved: it would lie far below, and the hull drives on. The stone in your hands may come along.
func test_deck_tablet() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var until: Callable = h[6]; var t = w.feature("tablets"); var never := func() -> bool: return false
	for i in 4: s.fac.add("belt1", Vector2i(5 + i, 30), 1)
	s.request(1, "carve", ["Row", Rect2i(5, 30, 4, 1)]); s.request(1, "tablet_read", [1]); await until.call(func(): return t.bodies.has(1), 2.0); t.hang(1); ok(t.mode == t.HANG, "on the ground it hangs before you"); await frames(2); p.command("overview"); ok(t.mode == t.HANG and not p.overview, "and goes with you on foot")
	behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return p.decked(), 6.0), "up"); key_(KEY_W, false); await frames(2); ok(t.mode == t.NONE, "up there no longer"); t.hang(1); ok(t.mode == t.NONE, "nor anew"); w.hud.open("tablets"); await frames(2)
	var off: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.disabled).map(func(b): return b.text); ok("Lay" in off and "Carve new" in off, "the page says so: %s" % [off]); w.hud.close(); t._have(1); await frames(2); ok(t.up == 1 and p.decked() and "lay" not in t.hint(), "the stone is still in your hands: %s" % t.hint())
	t.press(); ok(t.mode == t.NONE, "and is not laid"); var count := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(40, 20), 0]); await until.call(never, 0.5); ok(s.players[1].on == e.id and s.fac.all.size() == count, "nor does the host lay it"); s.request(1, "deck_off", [p.pos]); s.request(1, "tablet_lay", [1, Vector2i(40, 20), 0]); await until.call(never, 0.5); ok(s.fac.all.size() == count + 4, "from the ground it does: %d" % (s.fac.all.size() - count)); leave(w)
## In the darkness a lampstand up there goes out, is lit with the same key as below and burns at once, its flame rides along, and it gives its light to
## whoever stands beside it, not to those on the ground. With frogs in hand you walk up, and nothing up there takes them from you.
func test_deck_plague() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var v = w.feature("plagues"); var never := func() -> bool: return false
	rich_(s); s.level = 4; for k in Data.ITEMS: s.storage[k] = 200
	s.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 6)); await frames(2); var q: Plagues = s.parts.plagues
	s.request(1, "deck_build", ["lampstand", Vector2i(3, 4), 0]); ok(await until.call(func(): return v.view._lit.size() == 1), "it burns by day, without power"); var id: int = f.lamps().keys()[0]; var flame := func() -> Vector3: return v.view._flames._at[v.view._flames._of[id]]
	ok(id < 0 and on_(w, e, flame.call()).distance_to(Deck.place(s.parts.village.lamp(-id))) < 0.05, "a flame on it: %s" % on_(w, e, flame.call()))
	q.begin("darkness"); ok(await until.call(func(): return v.view._lit.is_empty() and w.sky.gloom >= 1.0, 6.0), "out, and dark"); await until.call(never, 0.3); ok(f.view.lamps.all(func(l): return not l.visible), "no light from it"); ok(v.line().begins_with("Darkness   ·   0 of 7"), v.line())
	p.first_person = true; await until.call(never, 1.0); ok(absf(w.sky.sight - Data.PLAGUE.darkness.sight) < 0.1, "9 m beside a dead one: %.1f" % w.sky.sight)
	var look := func() -> void: f.q = Vector3(0, Deck.Y, 5.0); p.vel = Vector3.ZERO; var d: Vector3 = Deck.place(s.parts.village.lamp(-id)) + Vector3.UP * 1.3 - f.q - Vector3.UP * 1.58; p.yaw = (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	look.call(); await frames(3); ok(p.target.get("text", "") == "Light the lampstand", "offered: %s" % p.target); p.command("use"); ok(v.burns(id), "at once"); await until.call(never, 0.5); ok(q.state().out.is_empty() and v.view._lit.has(id) and v.line().begins_with("Darkness   ·   0 of 7"), "none of the seven: %s" % v.line()); ok(w.sky.sight > Data.PLAGUE.darkness.light - 0.6 and f.view.lamps[0].visible, "and one sees by it: %.1f" % w.sky.sight)
	e.yaw += 0.6; var off := 0.0; for i in 30: await frames(1); off = maxf(off, on_(w, e, flame.call()).distance_to(Deck.place(s.parts.village.lamp(-id))))
	ok(off < 0.02, "the flame turns with it: %.2f m" % off)
	s.request(1, "deck_off", [p.pos]); p.be_held(0, 0, to_(w, e, Vector3(0, 0, 0))); p.pos = s.terrain.at(Vector2(p.pos.x, p.pos.z)); f._shy = 99.0; p.control = false; await until.call(never, 1.0); ok(w.sky.sight - v.view._behind(w.cam_pos()) < Data.PLAGUE.darkness.sight + 0.1, "right below it is dark: %.1f" % w.sky.sight); p.control = true; q.finish(false)
	# frogs
	for i in 12: s.fac.add("belt1", Vector2i(-20 + i, 20), 1)
	q.begin("frogs"); q.frogs = []; q._frog(s.fac.at(Vector2i(-20, 20)).id, Vector2(-39, 41)); q._frog(s.fac.at(Vector2i(-12, 20)).id, Vector2(-23, 41)); q._changed(); q.frogs[0].at = 0; q.frogs[0].by = 1; q._changed(); await frames(2); ok(w.full() and v.mine.size() == 1, "one in hand")
	behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return p.decked() and not f.hangs(), 6.0), "up with it"); key_(KEY_W, false); await until.call(never, 0.5); ok(v.mine.size() == 1 and q._in_hand(me).size() == 1, "still in hand"); ok(v.hint() == "Let them go on the ground", v.hint()); p._press(); p._release(); await until.call(never, 0.3); ok(v.mine.size() == 1 and q._in_hand(me).size() == 1 and w.full(), "nor let go by a click"); p.set_build("lampstand"); ok(p.build == "", "and nothing is built with full hands")
	s.request(1, "deck_off", [p.pos]); p.be_held(0, 0, to_(w, e, Vector3(0, 0, 60))); p.pos = s.terrain.at(Vector2(p.pos.x, p.pos.z)); p.grounded = true; await until.call(never, 0.3); p._press(); p._release(); await until.call(never, 0.3); ok(v.mine.is_empty() and not w.full(), "on the ground it goes"); leave(w)
## Somebody else on it, on the clock of their own machine: no tremble, no slide, and no jump where they climb up.
func test_deck_seen() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; s.raid_t = 1e9; h[3].pos = s.terrain.at(Vector2(0, 0)); var q := [Vector3(2.6, 0.3, 44.0)]; var last := [Vector3.INF]; var jump := [0.0]; b.on = 0; var then := [s.time]
	var step := func(v: float) -> void:   # their machine: along the stair at that speed on the clock of the game, which a busy machine lets fall behind, while the hull drives
		var dt: float = s.time - then[0]; then[0] = s.time; e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 4.0 * dt; b.stamp = s.time; q[0].z -= v * dt; q[0].y = maxf(0.3, Deck.stair_y(q[0]) if q[0].z > 16.4 else Deck.Y); b.yaw = e.yaw; b.look = e.yaw
		if q[0].z < 38.0 and b.on == 0: b.deck = q[0]; s.hold(b, e.id, 255)
		if b.on: b.deck = q[0]; b.pos = s.seat_pos(b)
		else: b.pos = s.parts.village.hull(e) * q[0]
		await get_tree().process_frame
	for i in 20: await step.call(0.0)
	while q[0].z > 8.0:
		await step.call(5.0); var at := on_(w, e, w.ents.people[2].at); if last[0].is_finite(): jump[0] = maxf(jump[0], at.distance_to(last[0]) - 7.0 * get_process_delta_time())
		last[0] = at
	ok(jump[0] < 0.3, "climbing up: %.2f m at most in one picture" % jump[0]); for i in 40: await step.call(0.0)
	var stood := on_(w, e, w.ents.people[2].at); var off := 0.0; for i in 90: await step.call(0.0); off = maxf(off, on_(w, e, w.ents.people[2].at).distance_to(stood))
	ok(off < 0.01 and stood.distance_to(q[0]) < 0.02, "standing: %.4f m, %s" % [off, stood]); ok(w.ents.people[2].spd < 0.1 and absf(angle_difference(w.ents.people[2].yaw, w.ents.view[e.id].node.transform.basis.get_euler().y)) < 0.02, "at rest, and turned with it"); leave(w)

## The same on a machine whose pictures never take equally long: they walk as fast as they do, and stand where they stand.
func test_deck_seen_uneven() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; h[3].pos = s.terrain.at(Vector2(0, 0)); var o: Dictionary = w.ents.people[2]; var walk := [0.0]; b.deck = Vector3(0, Deck.Y, 9); s.hold(b, e.id, 255)
	var go := uneven_(w, func() -> void: e.yaw += 0.1 * Data.TICK; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 4.0 * Data.TICK; b.deck.z -= walk[0] * Data.TICK); for i in 60: go.call()
	walk[0] = 4.0; for i in 16: go.call()
	var last := on_(w, e, o.at); var most := 0.0; var least := INF
	for i in 60: var dt: float = go.call(); var at := on_(w, e, o.at); most = maxf(most, last.distance_to(at) / dt); least = minf(least, last.distance_to(at) / dt); last = at
	ok(least > 3.0 and most < 5.0, "4 m/s, seen between %.1f and %.1f" % [least, most]); ok(o.spd > 3.5 and o.spd < 4.5, "and their legs go so: %.1f" % o.spd); walk[0] = 0.0; for i in 40: go.call()
	ok(on_(w, e, o.at).distance_to(b.deck) < 0.02, "standing: %.3f m off" % on_(w, e, o.at).distance_to(b.deck)); Net.set_process(true); leave(w)

# ---------------------------------------------------------------- the ladder on its tail
## Places where the Behemoth can stand, [where, yaw]: on the plateau or in the fields.
func stands_(s: Sim, count: int, fields: bool, seed_: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_; var l := []
	while l.size() < count:
		var at := Vector2.from_angle(r.randf() * TAU) * (r.randf_range(140, 900) if fields else r.randf_range(50, 190)); var yaw := r.randf() * TAU; var h: float = s.terrain.height(at.x, at.y); if s.terrain.is_rock(at.x, at.y) == fields: continue
		if not [38.5, 19.0, -19.0, -38.5].any(func(k): return absf(s.terrain.height(at.x - sin(yaw) * k, at.y - cos(yaw) * k) - h) > 12.7): l.append([at, yaw])   # steeper it does not climb
	return l
## Puts it there, and you on the ground four metres behind its tail, looking at it. Where the tail stands in a slope: behind where the stair comes out of it.
func set_(h: Array, to: Array) -> void:
	var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var v: Dictionary = w.ents.view[e.id]; e.pos = to[0]; e.yaw = to[1]; e.to = to[0]; v.pos = to[0]; v.yaw = to[1]; w.ents.ride.forget(e.id); v.node.transform = w.ents.ride.sit(e.id, to[0], to[1], w.ents.TRACKS.behemoth.feet, 0.016)
	h[5]._hull = 0; h[5]._long = 0.0; if p.on: Net.sim.let_go(h[4], p.pos)
	p.be_held(0, 0, p.pos); behind_(h, 4.0)
func behind_(h: Array, far: float) -> void:
	var p: Player = h[3]; var x: Transform3D = h[0].ents.view[h[2].id].node.transform; var tie := x * Deck.LADDER; var yaw := x.basis.get_euler().y; var q := Deck.LADDER; while q.z > 20.0 and tie.y < h[0].terrain.height(tie.x, tie.z): q.z -= 0.2; q.y = Deck.stair_y(q); tie = x * q
	p.pos = tie + Vector3(sin(yaw), 0, cos(yaw)) * far; p.pos.y = h[0].terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = yaw; h[5]._shy = 0.0; h[4].pos = p.pos
## Up onto the stair and down to the ground again by walking forwards. `next` lets time pass. -> "" or what went wrong.
func climb_(h: Array, _to: Array, next: Callable, most: int, by := 0.025) -> String:
	var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var last := p.pos; var jump := 0.0; var deep := 0.0; var count := 0; key_(KEY_W, true)
	while count < most and not (p.on == e.id and f.q.z < 36.0 and p.grounded and not f.hangs()): last = p.pos; var dt := minf(get_process_delta_time(), 0.05) if w.is_processing() else by; await next.call(); count += 1; jump = maxf(jump, p.pos.distance_to(last) - 10.0 * dt); deep = maxf(deep, w.terrain.height(p.pos.x, p.pos.z) - p.pos.y)
	if count >= most: return "not up: on %d, %s, gap %.1f" % [p.on, f.q if p.on else on_(w, e, p.pos), f._gap()]
	if h[4].on != e.id: return "the host does not know"
	if absf(p.pos.y - (w.ents.view[e.id].node.transform * Vector3(f.q.x, f._floor(f.q), f.q.z)).y) > 0.7: return "not on the stair"
	p.yaw += PI; count = 0
	while count < most and not (p.on == 0 and p.grounded): last = p.pos; var dt := minf(get_process_delta_time(), 0.05) if w.is_processing() else by; await next.call(); count += 1; jump = maxf(jump, p.pos.distance_to(last) - 10.0 * dt); deep = maxf(deep, w.terrain.height(p.pos.x, p.pos.z) - p.pos.y)
	if count >= most: return "not down: %s, gap %.1f" % [f.q, f._gap()]
	for i in roundi(0.3 / by): await next.call()
	key_(KEY_W, false); if p.on or h[4].on: return "up again"
	var bed := w.terrain.height(p.pos.x, p.pos.z); var foot := clampf(p.pos.y, bed, maxf(bed, p.water() - Data.SWIM.eyes)) if p.swims else bed   # who swims comes up from the bed of a lake
	return "" if jump < 0.2 and deep < 0.6 and absf(p.pos.y - foot) < 0.3 else "jump %.2f, %.2f under the ground, at last %.2f over it" % [jump, deep, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)]
## Wherever it can stand, on the plateau and in the fields, one walks up from the ground and down to it. 240 places, as fast as the machine counts.
func test_deck_ladder_all() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var p: Player = h[3]; w.set_process(false); w.player.set_process(false); w.ents.set_process(false); var bad := []; var far := [0, 0]; key_(KEY_W, false); await frames(1)
	var next := func() -> void: Net.sim.time += 0.025; p.tick(0.025)
	for fields in [false, true]:
		for to: Array in stands_(h[1], 120, fields, 7 if fields else 8):
			key_(KEY_W, false); set_(h, to); key_(KEY_W, true); Input.flush_buffered_events(); h[5]._follow(w.ents.view[h[2].id]); if h[5]._gap() > 1.2: far[int(fields)] += 1
			var no: String = await climb_(h, to, next, 1200); if no != "": bad.append([fields, to, no])
	ok(bad.is_empty(), "%d of 240, first: %s" % [bad.size(), bad.slice(0, 6)]); ok(far[1] > 40, "and there the ladder is needed: %s" % [far]); w.set_process(true); leave(w)
## The same in real time, with the ladder looked at: it hangs down to the ground and not through it.
func ladders_(fields: bool) -> void:
	var h: Array = await hull_(); var w: World = h[0]; var f = h[5]; var bad := []; var next := func() -> void: Net.sim.players[2].stamp = Net.sim.time; await get_tree().process_frame
	key_(KEY_SHIFT, true)   # running: there are many of them
	for to: Array in stands_(h[1], 12, fields, 21 if fields else 22):
		key_(KEY_W, false); set_(h, to); await h[6].call(func(): return false, 0.7); behind_(h, 4.0); await next.call(); var no: String = await climb_(h, to, next, 4000)
		var x: Transform3D = w.ents.view[h[2].id].node.transform; var gap: float = f._gap(x); var end: float = f.rungs.multimesh.visible_instance_count * f.RUNG if f.rungs.visible else 0.0
		if no == "" and (end > maxf(gap, 0.0) + 0.05 or gap > 0.8 and end < minf(gap, 44.0) - 0.45 or gap <= 0.8 and f.rungs.visible): no = "%.2f of %.2f m" % [end, gap]
		if no != "": bad.append([to, no])
	key_(KEY_SHIFT, false); ok(bad.is_empty(), "%d of 12, first: %s" % [bad.size(), bad.slice(0, 4)]); leave(w)
## A picture that takes a tenth to a third of a second, in which one runs over the last step: what is left of its time counts on the ladder, not
## all of it once more, and nobody leaps down there.
func test_deck_ladder_slow() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var p: Player = h[3]; w.set_process(false); w.player.set_process(false); w.ents.set_process(false); var bad := []; await frames(1); key_(KEY_SHIFT, true)
	for to: Array in stands_(h[1], 8, true, 21): for dt: float in [0.1, 0.3]: for k in 8:
		var i := [0]; var next := func() -> void: i[0] += 1; var t := 0.004 * k + 0.004 if i[0] % 5 == 0 else dt; Net.sim.time += t; p.tick(t)   # now and then a short one, so that the last step is met at every spot
		key_(KEY_W, false); set_(h, to); behind_(h, 4.0); key_(KEY_W, true); Input.flush_buffered_events(); h[5]._follow(w.ents.view[h[2].id])
		var no: String = await climb_(h, to, next, 1200, 0.05); if no != "": bad.append([to, dt, no])   # nobody moves on by more than 0.05 s in one picture
	key_(KEY_SHIFT, false); ok(bad.is_empty(), "%d of 128, first: %s" % [bad.size(), bad.slice(0, 4)]); w.set_process(true); leave(w)
func test_deck_ladder_rock() -> void: await ladders_(false)
func test_deck_ladder_fields() -> void: await ladders_(true)
## On a slope the host has a friend on deck, stair and ladder where you see them, also while it drives and turns: what is offered is granted.
func test_deck_slope() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	var off := 0.0; var under := 0.0; var no := []; var count := 0; var last := []
	for to: Array in stands_(s, 400, true, 9):
		if count >= 5: break
		set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() < 5.0 or f._gap() > 14.0: continue
		count += 1; last = to; var gap: float = f._gap(); await until.call(never, 0.4)
		for q: Vector3 in [Vector3(-6, Deck.Y, 8), Vector3(2.6, 12, 28.6), on_(w, e, f._tie(w.ents.view[e.id].node.transform) * Vector3(0, 1.0 - gap, f.BACK))]:
			b.deck = q; s.hold(b, e.id, 255); b.anim = Figures.CLIMB if Deck.hangs(q) else 0; await until.call(never, 1.0); off = maxf(off, b.pos.distance_to(w.ents.people[2].at))
		# they hang a metre over the ground, you stand before them
		behind_(h, 1.6); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.feature("carry").rest.clear(); s.parts.carry.chain.clear(); await until.call(func(): return p.target.get("use", "") == "lift", 1.0); if p.target.get("use", "") != "lift": no.append([to, p.target, p.pos.distance_to(w.ents.people[2].at)]); continue
		p.command("use"); if b.on != -1: no.append([to, "refused"]); continue
		s.let_go(b, p.pos)
	ok(count == 5 and off < 0.3, "%d slopes: %.2f m from where they are seen" % [count, off]); ok(no.is_empty(), "offered and granted: %s" % [no])
	set_(h, last); b.deck = Vector3(2.6, 0.31, 38.1); b.anim = 0; s.hold(b, e.id, 255); await until.call(never, 1.5); var end := now() + 3000
	while now() < end:
		var dt := get_process_delta_time(); e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 3.6 * dt; s.players[2].stamp = s.time; await get_tree().process_frame; under = maxf(under, b.pos.distance_to(w.ents.people[2].at))
	ok(under < 1.5, "and while it drives and turns, but for the time in between: %.2f m" % under); leave(w)
## The host's own friend plays a game from the ladder. Afterwards you hang there again, though the hull stands on another slope by now.
func test_deck_back() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var l := []; var never := func() -> bool: return false
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 3.0 and f._gap() < 9.0: l.append(to); if l.size() > 1: break
	ok(l.size() == 2, "two slopes")
	set_(h, l[0]); behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down < f._gap() - 0.8, 4.0), "on the ladder"); key_(KEY_W, false); await until.call(never, 0.2); ok(Deck.hangs(me.deck) and me.on == e.id, "the host has it so: %s" % me.deck)
	s.parts.sabbath.begin(); var g: Games = s.parts.games; s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; ok(await until.call(func(): return g.phase != "call" and p.on == 0, 4.0) and me.on == 0 and w.playing(), "off it, into the game"); await until.call(never, 0.3); var said: Dictionary = p.target; ok(said.get("use", "") not in ["along", "deck_bed"], "no seat is offered")
	e.driver = 0; e.pos = l[1][0]; e.yaw = l[1][1]; e.to = e.pos; await until.call(func(): return Vector2(w.ents.view[e.id].node.position.x, w.ents.view[e.id].node.position.z).distance_to(e.pos) < 0.1, 5.0); g._over([]); ok(await until.call(func(): return p.on == e.id and f.hangs(), 3.0), "over, and on the ladder again: on %d, %s" % [p.on, f.q])
	await until.call(never, 0.5); var tie: Transform3D = f._tie(w.ents.view[e.id].node.transform); var o := tie.affine_inverse() * p.pos; ok(p.on == e.id and me.on == e.id and Vector2(o.x, o.z).length() < 0.5 and -o.y <= f._gap() + 0.05 and me.pos.distance_to(p.pos) < 0.1, "hand on its rungs, for the host too: %s, %.2f m" % [o, me.pos.distance_to(p.pos)])
	# the same up on the deck, and with the hull gone
	f.put(e.id, Vector3(3, Deck.Y, 5)); s.hold(me, e.id, 255); await until.call(never, 0.3); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; await until.call(func(): return g.phase != "call" and p.on == 0, 4.0); g._over([]); ok(await until.call(func(): return p.on == e.id and f.q.distance_to(Vector3(3, Deck.Y, 5)) < 0.3, 3.0), "in the garden again: %s" % f.q)
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; await until.call(func(): return g.phase != "call" and p.on == 0, 4.0); s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"]); await until.call(never, 0.4); g._over([]); ok(await until.call(func(): return not w.playing() and p.on == 0 and p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.3, 3.0), "or on the ground"); leave(w)
## One picture for the rays, over and over, without a card that can trace: what goes wrong there goes wrong in every one of them, and no
## other test turns them on. tests/leviathan.sh rays looks at every model.
func test_rays_frame() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var f = h[5]; var place: Array = []
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 3.0 and f._gap() < 9.0: place = to; break
	set_(h, place); for q in [["panel", 2, 2], ["roof", 2, 2], ["turret", 0, 0], ["crate", 4, 4]]: s.parts.village.deck.put(q[0], Vector2i(q[1], q[2]), 0)
	w._on("deck", s.parts.village.deck.rows()); s.players[2].deck = Vector3(0, Deck.Y, 5); s.hold(s.players[2], e.id, 255); s.spawn("harvester", e.pos + Vector2(60, 0)); s.spawn("thopter", e.pos + Vector2(70, 0)); s.spawn_worm(e.pos + Vector2(0, 80)).state = "circle"; s.spawn("enemy", e.pos + Vector2(20, 60), "raider").cd = 1e9
	await h[6].call(func(): return f.rungs.visible and w.ents.view.size() > 4, 3.0); w.rt._build(); var fx: RTEffect = w.rt.fx; var count := 0
	for i in 4: w.rt._frame(); count = fx._dy.size(); await frames(2)
	var names: Array = fx._dy.map(func(d): return d[0]); ok(names.all(func(k): return fx.geos.has(k)), "all of it is known: %s" % [names.filter(func(k): return not fx.geos.has(k))]); for k in ["behemoth/", "panel/", "roof/", "turret/", "crate/", "ladder/", "person/", "serpent_seg/", "thopter/"]: ok(names.any(func(x): return x.begins_with(k)), "%s is traced" % k)
	ok(count > 40 and fx._dy.all(func(d): return (d[1] as Transform3D).is_finite()), "%d parts" % count)
	var on_it := func() -> Array: return ["panel", "roof", "crate", "ladder"].filter(func(k): return fx._dy.any(func(d): return d[0].begins_with(k + "/")))
	for far in [180.0, 420.0]: w.player.control = false; w.player.pos = s.terrain.at(e.pos + Vector2(far, 0)); await h[6].call(func(): return false, 0.3); w.rt._frame(); ok(on_it.call() == (["panel", "roof", "crate"] if far < 200.0 else []), "%d m away the rays leave out what nobody sees: %s" % [far, on_it.call()])
	leave(w)
## Whoever walks past the ladder at a slant is not caught by it, whoever walks towards it is.
func test_deck_ladder_past() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var place: Array = []; var got := []
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 5.0 and f._gap() < 9.0: place = to; break
	for deg in [0, 10, 20, 50, 80]:
		set_(h, place); await until.call(func(): return false, 0.4); var t: Transform3D = f._tie(w.ents.view[e.id].node.transform); var yaw := t.basis.get_euler().y; var turn := deg_to_rad(90.0 - deg); var dir := Vector3(sin(turn), 0, -cos(turn))
		p.pos = t.origin + t.basis * (Vector3(0, 0, 0.3) - dir * 3.0); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = yaw - turn; f._shy = 0.0; s.players[1].pos = p.pos
		key_(KEY_W, true); if await until.call(func(): return p.on == e.id, 1.6): got.append(deg)
		key_(KEY_W, false); await frames(2)
	ok(got == [50, 80], "caught at %s degrees towards the hull" % [got]); leave(w)
## Somebody on it while the hull drives, turns sharply, is lifted and falls: they hang on, and whoever lets go is on the ground.
func test_deck_ladder_ride() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	var place: Array = []; for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 5.0 and f._gap() < 9.0: place = to; break
	ok(not place.is_empty(), "a tail in the air"); await until.call(never, 1.0); behind_(h, 4.0); await frames(1); ok(f.rungs.visible and f.rungs.multimesh.visible_instance_count >= 12, "it hangs there: %d" % f.rungs.multimesh.visible_instance_count)
	key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down < f._gap() - 1.5, 6.0), "on it: %s" % f._down); ok(p.anim & 31 == Figures.CLIMB and p.hands() and me.on == e.id and Deck.hangs(me.deck), "hand over hand: %d %s" % [p.anim, me.deck]); p.gait.spend(-9.0); p.vel = p.gait.dash(Vector3.ZERO, p.fwd(), true); f._hold_on(f._down); ok(p.gait.may_dash(true), "no dash goes on there"); key_(KEY_W, false); await until.call(never, 0.4)
	var at: float = f._down; var off := [0.0]; var side := [0.0]; var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 3.6 * dt
	var watch := func() -> bool:
		go.call(); var t: Transform3D = f._tie(w.ents.view[e.id].node.transform); var o := t.affine_inverse() * p.pos; side[0] = maxf(side[0], Vector2(o.x, o.z - f.BACK).length()); off[0] = maxf(off[0], w.terrain.height(p.pos.x, p.pos.z) - p.pos.y); return p.on == 0
	await until.call(watch, 3.0); ok(p.on == e.id and side[0] < 0.02 and f._slack == Vector3.ZERO and off[0] < 0.05, "it takes you along: %.3f m beside it, %.2f under the ground" % [side[0], off[0]]); ok(f._down <= at + 0.01, "and nobody climbs by themselves")
	# who lets go
	p.command("jump"); await frames(2); ok(p.on == 0 and me.on == 0 and not p.tumbling, "a jump lets go"); ok(await until.call(func(): return p.grounded, 4.0) and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.3, "to the ground")
	# another one on it, seen from here
	set_(h, place); await until.call(never, 0.7); behind_(h, 14.0); var tie: Transform3D = f._tie(w.ents.view[e.id].node.transform); var low: Vector3 = tie * Vector3(0, -3.0, f.BACK); b.deck = on_(w, e, low); s.hold(b, e.id, 255); b.anim = Figures.CLIMB; await until.call(never, 0.8)
	low = to_(w, e, b.deck); ok(w.ents.people[2].at.distance_to(low) < 0.05 and w.ents.people[2].act == Figures.CLIMB, "you see them there: %s" % w.ents.people[2].at.distance_to(low))
	# and fallen
	s.kill_player(b); ok(b.on == 0 and b.dead > 0.0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.3, "who falls there lies on the ground"); s.let_go(b)
	set_(h, place); await until.call(never, 0.7); f.put(e.id, Vector3(2.6, 0.31, 38.1)); s.hold(me, e.id, 255); p.yaw += PI; key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down > 1.5, 4.0), "down it"); ok(f.aim(p.pos, p.fwd()).is_empty() and not s.parts.village.set_down(b, me), "nobody is set down there"); p.fling(Vector3(0, 4, 3)); key_(KEY_W, false); await frames(3); ok(p.on == 0 and p.tumbling, "struck off it"); ok(await until.call(func(): return not p.tumbling and p.grounded, 5.0), "and on the ground"); leave(w)
## It drives slowly and turns as sharply as it can: whoever runs for the end of its stair gets on.
func test_deck_board_turning() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var no := []
	for way: Array in [[2.0, 0.1], [2.0, -0.1], [0.0, 0.15], [3.6, 0.0], [3.6, 0.05], [-2.0, 0.1]]:
		key_(KEY_W, false); set_(h, [Vector2(60, 60), 0.7]); await until.call(func(): return false, 0.7); behind_(h, 5.0); key_(KEY_SHIFT, true); key_(KEY_W, true); var flick := [0, 0]
		var run := func() -> bool:
			var dt := get_process_delta_time(); e.yaw += way[1] * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * way[0] * dt; if p.on != flick[1]: flick[0] += 1; flick[1] = p.on
			var x: Transform3D = w.ents.view[e.id].node.transform; var to := x * (Deck.LADDER + Vector3(0, 0, -0.8)) - p.pos; if p.on == 0: p.yaw = atan2(-to.x, -to.z)
			else: p.yaw = x.basis.get_euler().y
			return p.on == e.id and not f.hangs() and f.q.z < 34.0
		if not await until.call(run, 12.0): no.append([way, p.on, on_(w, e, p.pos)])
		elif flick[0] > 2: no.append([way, "on and off %d times" % flick[0]])
	key_(KEY_SHIFT, false); key_(KEY_W, false); ok(no.is_empty(), "%s" % [no]); leave(w)

# ---------------------------------------------------------------- the village on it
func rich_(s: Sim) -> void: for t in Data.TECHS: s.techs[t] = true
## You build up there as on the ground: a plan where you look, in the frame of the hull, laid at once, and the host has the same.
func test_deck_hand() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; rich_(s); for k in Data.ITEMS: s.storage[k] = 200
	var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	var look := func(at: Vector3, to: Vector3) -> void: f.q = at; p.vel = Vector3.ZERO; var d := to - at - Vector3.UP * 1.58; p.yaw = turn.call() + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await frames(3)
	await until.call(func(): return w.st.techs.size() == Data.TECHS.size(), 2.0); p.first_person = true; s.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 6)); await frames(2)
	p.set_build("belt1"); ok(p.build == "", "no stream up here"); p.set_build("panel"); ok(p.build == "panel", "but a wall")
	await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); ok(p.why == "" and p.path == [[Vector2i(3, 4), 1]], "where you look: %s %s" % [p.path, p.why])
	var g: Node3D = p._ghosts[0]; var hull: Node3D = w.ents.view[e.id].node; ok(g.is_visible_in_tree() and (hull.transform.affine_inverse() * g.global_position).distance_to(Deck.AT + Vector3(7, Deck.Y + 0.02, 8)) < 0.01, "the plan lies on the deck: %s" % [hull.transform.affine_inverse() * g.global_position])
	e.yaw += 0.5; await frames(2); await until.call(func(): return absf(angle_difference(turn.call(), e.yaw)) < 0.01); ok(absf(angle_difference(g.global_basis.get_euler().y, turn.call() + BuildView.yaw(1))) < 0.02, "and turns with it")
	var plates: int = s.storage.plate; await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); p._press(); p._release(); var part: Deck = s.parts.village.deck; ok(part.pieces() == 1 and f.deck.rows() == part.rows() and s.storage.plate == plates - 2, "it stands, and is paid for"); ok(p.doing == Figures.PLACE, "a hand that sets it down")
	await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); ok(p.why == "Something is already here", "not twice: " + p.why)
	await look.call(Vector3(0, Deck.Y, 6), Vector3(-2, Deck.Y, 1.5)); p._press(); await look.call(Vector3(0, Deck.Y, 6), Vector3(-6, Deck.Y, 1.5)); ok(p.path.size() == 3, "a line: %s" % [p.path]); p._release(); ok(part.pieces() == 4, "of walls")
	p.set_build("roof"); await look.call(Vector3(0, Deck.Y, 4.2), Vector3(0, Deck.Y + 4, 0.6)); ok(p.why == "" and p.path == [[Vector2i(3, 3), 0]], "a roof is laid over your head: %s %s" % [p.path, p.why]); p._press(); p._release(); ok(part.pieces() == 5, "it holds")
	p.set_build("crate"); await look.call(Vector3(0, Deck.Y, 6), Vector3(6.6, Deck.Y, 9)); ok(p.path.size() == 1 and p.path[0][0].x == 6 and p.why == "Off the deck", "a chest covers four tiles, and two of these hang over the edge: %s %s" % [p.path, p.why])   # both looks go to the middle of a tile: the head still moves a little from the last work
	await look.call(Vector3(0, Deck.Y, 6), Vector3(4.6, Deck.Y, 9)); ok(p.path.size() == 1 and p.path[0][0].x == 5 and p.why == "", "one further in they all lie on it: %s %s" % [p.path, p.why]); p._press(); p._release(); var chest: Factory.B = part.of("crate")[0]
	await look.call(Vector3(0, Deck.Y, 6), Vector3(9, Deck.Y, 6)); ok(p.why == "Off the deck" and not (p.ghost_mat.get_shader_parameter("col") as Color).b > 0.5, "beside it nothing stands: " + p.why); await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y + 3, -9)); ok(p.why == "Too far away" and not p._ghosts[0].visible, "nor in the sky")
	# what one can use
	p.set_build(""); me.pack = {plate = 7}; w.my_stat()[3] = {plate = 7}; await look.call(Vector3(0, Deck.Y, 6), Deck.place(chest) + Vector3.UP * 0.6); ok(p.target.get("text", "") == "Unload pack", "into the chest: %s" % p.target); p.command("use"); ok(chest.data.chest == {plate = 7} and me.pack.is_empty(), "there it lies")
	await until.call(func(): return w.pack_load() == 0, 2.0); await frames(2); ok(p.target.get("text", "") == "Treasure chest   7 / 400" and not p.target.has("use"), "and you see how much: %s" % p.target)
	s.request(1, "deck_build", ["mast", Vector2i(1, 5), 0]); await look.call(Vector3(0, Deck.Y, 6), Vector3(-4, Deck.Y + 1.5, 4.4)); ok(p.target.get("text", "") == "Open the market", "the mast: %s" % p.target); p.command("use"); ok(w.hud.win != null and w.hud.tab == "market", "it opens: %s %s" % [w.hud.tab, w.hud.win]); w.hud.close()
	var bunk := part.put("bed", Vector2i(1, 7), 0); s.emit.call("dadd", [bunk.id, "bed", bunk.pos, bunk.rot, 1, 0], 0); await look.call(Vector3(0, Deck.Y, 6), Deck.place(bunk) + Vector3.UP * 0.4); ok(p.target.get("text", "") == "Make this bed yours", "the bed: %s" % p.target); w.feature("years").sleep = true; var bid: Dictionary = f._offer(); ok(bid.get("text", "") == "Sleep here" and bid.use == "deck_bed", "while a dream waits: %s" % bid); w.feature("years").sleep = false; s.request(1, "deck_remove", [bunk.id]); await frames(2)
	# the menu has only what may stand here
	w.hud.open("build"); await frames(20); var cards: int = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.custom_minimum_size.y > 150.0).size(); var says: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok(cards == Deck.kinds().size() and "7 / 60" in says, "%d cards, %s" % [cards, says.slice(0, 5)]); w.hud.close()
	# and away again
	p.command("remove"); ok(p.removing, "to take down"); await look.call(Vector3(0, Deck.Y, 6), Deck.place(chest) + Vector3.UP * 0.6); ok(p.target.get("b") == f.deck.piece(chest.id), "what you look at: %s" % p.target); var back: int = s.storage.plate; p._press(); ok(part.piece(chest.id) == null and f.deck.piece(chest.id) == null and s.storage.plate == back + 27, "gone, with what lay in it, %d" % (s.storage.plate - back))
	p.command("remove"); ok(not p.removing, "enough"); p.set_build("panel"); f.q = Vector3(9.9, Deck.Y, 2.6); p.pos = to_(w, e, f.q); f._leave(); await frames(2); ok(p.on == 0 and p.build == "panel" and p._ghosts.all(func(x): return x.get_parent() == w), "a wall in hand is one on the ground too"); p.set_build("belt1")
	p.pos = to_(w, e, Vector3(0, Deck.Y + 0.4, 6)); p.vel = Vector3.ZERO; p.grounded = false; ok(await until.call(func(): return p.decked()), "back on it"); await frames(2); ok(p.build == "" and p._ghosts.is_empty(), "a stream is put away: %s, %d" % [p.build, p._ghosts.size()]); leave(w)
## What is drawn: every kind in its place on the hull, growing, turning, opening, and gone with what carries it.
func test_deck_drawn() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var hull: Node3D = w.ents.view[e.id].node; var never := func() -> bool: return false
	ok(f.view.traced().is_empty() and f.view.get_children().all(func(count): return not count.visible), "nothing yet"); var nodes: int = f.view.get_child_count(); var i := 0; var kinds := Deck.kinds()
	@warning_ignore("integer_division")
	for k: String in kinds: f.on("dadd", [100 + i, k, Vector2i(i % 3 * 2, i / 3 * 2), i % 4 if Data.BUILDINGS[k].kind != "shell" else i % 2, 2, 1]); i += 1
	await frames(1); ok(f.deck.pieces() == kinds.size() and f.view.young.size() == kinds.size(), "one of each, growing"); await until.call(never, 0.6); ok(f.view.young.is_empty() and f.view.get_child_count() == nodes, "grown, and no node more"); hull = w.ents.view[e.id].node
	var rows: Array = f.view.traced(); var known := {}; for k in kinds: for x in Mats.model(k): known[k + "/" + x.name] = x.xf
	ok(rows.size() == known.size() and rows.all(func(r): return known.has(r[0])), "for the rays: %d of %d" % [rows.size(), known.size()])
	var flat := func(b: Factory.B) -> Transform3D: return w.builds.piece_at(b.type, b.pos, b.rot, 0.0) if b.kind == "shell" else Transform3D(Basis(Vector3.UP, BuildView.yaw(b.rot)), Vector3(b.center().x, 0, b.center().y))
	for b: Factory.B in f.deck.fac.all.values():
		if b.id <= Deck.FLOORS: continue
		for x in Mats.model(b.type):
			var to: Transform3D = hull.global_transform * Transform3D(Basis(), Deck.AT + Vector3.UP * Deck.Y) * flat.call(b) * x.xf; var r: Array = rows.filter(func(q): return q[0] == b.type + "/" + x.name); ok(r.size() == 1 and r[0][1].is_equal_approx(to), "%s stands as on the ground, on the hull" % b.type)
	# many pieces that come at once are drawn once, and only the kinds that changed
	var other: MultiMesh = f.view.sets.bed.nodes[0].multimesh; var walls: MultiMesh = f.view.sets.wall.nodes[0].multimesh; var was := other.get_instance_transform(0); other.set_instance_transform(0, Transform3D.IDENTITY); var room := [Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2)]
	for x in 3: f.on("dadd", [200 + x, "wall", room[x], 0, 2, 1])
	ok(walls.visible_instance_count == 1, "not one by one"); await frames(1); ok(walls.visible_instance_count == 4 and other.get_instance_transform(0) == Transform3D.IDENTITY, "in the next picture, and beds are left alone: %d" % walls.visible_instance_count)
	other.set_instance_transform(0, was); f.on("ddel", [200, 201, 202]); await until.call(never, 0.4); ok(walls.visible_instance_count == 1, "gone again")
	# an eye turns to what it struck
	var eye: Factory.B = f.deck.of("turret")[0]; var prey: Vector3 = to_(w, e, Deck.place(eye) + Vector3(-20, -14, -6)); f.on("dshot", [eye.id, prey]); ok(not w.fx.beams.any(func(q): return q[1] > 0.0), "it turns first"); ok(await until.call(func(): return w.fx.beams.any(func(q): return q[1] > 0.0), 1.0), "and strikes")
	var ray: Transform3D = w.fx.beams.filter(func(q): return q[1] > 0.0)[0][0].transform; var ends := [ray.origin - ray.basis.y * 0.5, ray.origin + ray.basis.y * 0.5]; ok(ends[1].distance_to(prey) < 0.1 and on_(w, e, ends[0]).distance_to(Deck.place(eye) + Vector3.UP * 1.7) < 2.2, "from its muzzle to there: %s" % [ends]); var d: Vector3 = on_(w, e, ends[0]) - Deck.place(eye); ok(Vector2(d.x, d.z).normalized().dot(Vector2(-20, -6).normalized()) > 0.97, "which looks that way")
	# a door
	var door: Factory.B = f.deck.fac.all.values().filter(func(x): return x.type == "door")[0]; var o: Vector3 = f.view.at[door.id].origin; ok(f.view.doors[door.id].g < 0.5, "shut"); s.hold(me, e.id, 255); f.put(e.id, o + Vector3(1.4, 0, 0.6)); ok(await until.call(func(): return f.view.doors[door.id].g > 0.5, 2.0), "it opens for you"); f.q = o + Vector3(0, 0, 7); ok(await until.call(func(): return f.view.doors[door.id].g < 0.5, 2.0), "and shuts behind you")
	f.on("ddel", [100, 101]); ok(f.view.traced().size() < rows.size(), "taken down"); f.on("deck", []); ok(f.view.traced().is_empty(), "the village fell"); f.on("dadd", [300, "wall", Vector2i(1, 1), 0, 2, 1]); await frames(2); ok(not f.view.traced().is_empty(), "again one"); s.let_go(me, s.terrain.at(Vector2.ZERO)); s.ents.erase(e.id); ok(await until.call(func(): return not w.ents.view.has(e.id)), "the Behemoth is gone"); await frames(2); ok(f.view.traced().is_empty() and not f.view.visible, "and with it what it bore"); leave(w)
## As a guest: at once, and the host has the last word.
func test_deck_guess() -> void:
	var w := world(true); await frames(2); var f = w.feature("village"); var g := w.guess; var sim: Sim = Net.sim; Net.sim = null; var had: int = w.st.storage.plate; var count: int = f.deck.pieces(); var ids := func() -> Array: return f.deck.rows().map(func(r): return r[0])
	g.act("deck_build", ["wall", Vector2i(1, 1), 0]); ok(f.deck.pieces() == count + 1 and ids.call()[-1] >= Guess.TEMP and w.st.storage.plate < had, "it stands at once"); var cost: int = had - w.st.storage.plate; g.act("deck_build", ["wall", Vector2i(1, 1), 0]); ok(f.deck.pieces() == count + 1 and w.st.storage.plate == had - cost, "once")
	w._on("dadd", [71, "wall", Vector2i(1, 1), 0, 1, Net.sent - 1]); ok(ids.call() == [71], "the host's takes its place: %s" % [ids.call()]); g.caught_up(Net.sent); ok(ids.call() == [71], "and stays")
	g.act("deck_line", ["wall", [[Vector2i(3, 1), 0], [Vector2i(4, 1), 0]]]); ok(f.deck.pieces() == 3, "a line"); w._on("dadd", [72, "wall", Vector2i(3, 1), 0, 2, 9]); ok(f.deck.pieces() == 3, "somebody else was faster"); g.caught_up(Net.sent - 1); ok(f.deck.pieces() == 3, "not answered yet"); g.caught_up(Net.sent); ok(ids.call() == [71, 72], "refused: gone again")
	g.act("deck_remove", [72]); ok(ids.call() == [71], "taken down at once"); g.caught_up(Net.sent); ok(ids.call() == [71, 72], "the host will not: it is back"); g.act("deck_remove", [72]); w._on("ddel", [72]); g.caught_up(Net.sent); ok(ids.call() == [71], "now it is gone")
	g.act("deck_build", ["wall", Vector2i(5, 5), 0]); var temp: int = ids.call()[-1]; var asked := Net.sent; g.act("deck_remove", [temp]); ok(ids.call() == [71] and Net.sent == asked, "taken back before the host has heard of it"); w._on("dadd", [73, "wall", Vector2i(5, 5), 0, 1, asked]); ok(ids.call() == [71] and Net.sent == asked + 1, "so it is asked to when it has a number: %s" % [ids.call()])
	w._on("ddel", [73]); g.act("deck_build", ["wall", Vector2i(6, 6), 0]); g.act("deck_remove", [ids.call()[-1]]); g.caught_up(Net.sent); g.act("deck_build", ["wall", Vector2i(6, 6), 0]); w._on("dadd", [75, "wall", Vector2i(6, 6), 0, 1, Net.sent]); ok(ids.call() == [71, 75], "a refusal is forgotten: %s" % [ids.call()]); w._on("ddel", [75])
	w._on("dadd", [74, "crate", Vector2i(2, 6), 0, 2, 1]); w.my_stat()[3] = {plate = 390, gear = 30}; g.act("deck_load", [74]); ok(f.deck.piece(74).data.chest.values().reduce(func(a, b): return a + b, 0) == 400 and w.pack_load() == 20, "a chest takes 400: %s" % [w.my_stat()[3]]); ok(g._temps.is_empty(), "nothing left over"); Net.sim = sim; leave(w)
## Head and tail change places, up to 14 m apart: whoever holds the reins glides there, over the ground and without being turned round.
## The page of a stop that is still a guess: what is clicked there waits for the number the host gives it.
## The host says nothing while it is one, as on a line. What you ask goes through Net: only then is its word known to be older than yours.
func _asked_early(w: World, s: Sim, f, new: int, pump: Callable) -> void:
	var b: Factory.B = w.fac.all[new]; var guess := Guess.TEMP + 7; var row := [guess, b.type, b.pos, b.rot, b.hp, "", ""]; var press := func(t: String) -> void: for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t: q.pressed.emit(); return
	var part = s.parts.chariots; Net.hold = true; w.gone(new, false, true); f.stops.erase(new); w.placed(row, true); f.open(guess); await frames(2); ok(f.at == guess and w.hud.win != null, "the page of a stop nobody has confirmed"); var sent := Net.sent
	press.call("Unload"); await frames(2); press.call("Turn"); await frames(2); ok(Net.sent == sent and part.stops[new].mode == 0 and f.stops[guess][1] == 1, "asks nobody yet, and shows what was chosen: %s" % [f.stops])
	w.gone(guess, false, true); row[0] = new; w.placed(row, true); Net.hold = false; Net._ts = 1.0; await frames(3); ok(f.at == new and not f.stops.has(guess) and f.stops[new][1] == 1, "the page goes on with the real number, whatever the host says before it has heard of it: %d %s" % [f.at, f.stops]); await pump.call(30)
	ok(part.stops[new].mode == 1 and f.stops[new][1] == 1 and s.fac.all[new].rot == (row[3] + 1) % 4, "and the host has heard both: %s %d" % [part.stops[new], s.fac.all[new].rot]); w.hud.close()
	guess += 1; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; sent = Net.sent; f._ask("stop_set", [guess, "", 1, ""]); f._ask("chariot_orders", [f.list.keys()[0], [[new, 2, 30], [guess, 0, 30]]]); await frames(2); ok(not f.stops.has(guess) and f._later.is_empty() and Net.sent == sent + 1, "one that was refused is asked nothing, the rest goes out"); await pump.call(30); ok(part.list[0].orders == [[new, 2, 30]], "without it: %s" % [part.list[0].orders])
	guess += 1; var c: int = f.list.keys()[0]; f._new[guess] = Vector2i(1, 1); sent = Net.sent; f._ask("chariot_orders", [c, [[new, 2, 30], [guess, 0, 30]]]); f._ask("chariot_orders", [c, [[new, 1, 30]]]); ok(f._later.is_empty() and Net.sent == sent + 1, "newer orders take the place of those that wait"); await pump.call(30); ok(part.list[0].orders == [[new, 1, 30]], "and stay: %s" % [part.list[0].orders])
	guess += 1; f._new[guess] = Vector2i(1, 1); f._ask("stop_set", [guess, "", 1, ""]); f._named(); ok(not f.stops.has(guess) and f._later.is_empty(), "one that is taken down does not come back for a moment")
	Net.send("chariot_orders", [c, []]); await pump.call(12)
## What the window and the row of keys say of limits nobody can see.
func _told_why(w: World, f, id: int) -> void:
	var says := func(t: String) -> bool: return w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	var kept: Array = [f.list.duplicate(true), f.stops.duplicate(true)]; var asked: int = f._asked; f._asked = 1 << 40; var stop: int = f.stops.keys()[0]; for k: int in f.stops: f.stops[k][1] = 0
	var c: Dictionary = f.list[id]; c.say = ""; c.load = {plate = Data.CHARIOT.cart * 4}; c.orders = f.stops.keys().slice(0, 2).map(func(k): return [k, 0, 30]); c.at = 0; f.open(id); await frames(3); ok(says.call("No stop unloads"), "full, and nowhere to leave it")
	c.load = {plate = 1}; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "not while it fills"); c.load = {plate = 800}; f.stops[f.stops.keys()[1]][1] = 1; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "nor with a stop that unloads")
	c.say = "Bitten, 9 s left"; for k: int in f.stops: f.stops[k][1] = 0
	await get_tree().create_timer(0.7).timeout; ok(says.call("Bitten, 9 s left"), "what the host says comes first"); var many := "%d / %d" % [Data.CHARIOT.max, Data.CHARIOT.max]
	f.open(stop); await frames(3); ok(not says.call(many), "room for more"); for i in Data.CHARIOT.max: f.list[-100 - i] = {name = "X", load = {}, orders = [], at = 0, with = 0, say = ""}
	await get_tree().create_timer(0.7).timeout; ok(says.call(many), "why there are no more"); w.hud.close(); f.list.clear(); f.list.merge(kept[0]); f.stops.clear(); f.stops.merge(kept[1]); f._asked = asked
	var was := Pad.on; for on: bool in [false, true]:
		Pad.on = on; w.hud._hint(); var t: String = w.hud.hint.text; ok("{walk} drive, steer" in t and "{auto} orders" in t and "{use} get out" in t, "all one can do at the reins: %s" % t); ok(w.hud.hint._rows.size() == 1, "in one line")
	@warning_ignore("static_called_on_instance")
	Pad.on = was; w.hud._hint(); for i in [0, 3, 8]: ok(Voice._room(0, 7, i) == 0, "voices on seat %d are not muffled" % i)
func _turned_round(_s: Sim, w: World, f, id: int) -> void:
	var p: Player = w.player; for i in 3: Net.send("chariot_cart", [id, 1])
	for i in 30: Net._process(0.05); await get_tree().process_frame
	p.yaw = 0.7; var from := p.pos; var last := from; var most := 0.0; var low := INF; var seen := false; f._rails().turn(id); var then: float = f._clock; var end := then + 8.0
	while f._clock < end and not (seen and f._turned.is_empty()):
		await get_tree().process_frame; most = maxf(most, p.pos.distance_to(last) / maxf(f._clock - then, 1.0 / 60.0) / 60.0); last = p.pos; then = f._clock; low = minf(low, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); if f._turned.has(id): seen = true
	ok(seen and last.distance_to(from) > 5.0, "it turned, and the reins are %.1f m from where they were" % last.distance_to(from)); ok(most < 0.75, "at most 0.75 m in a sixtieth of a second: %.2f" % most); ok(low > 0.4, "never in the ground: %.2f" % low); ok(absf(angle_difference(p.yaw, 0.7)) < 0.01, "you look where you looked: %.2f" % p.yaw)
	ok(f._wall.multimesh.visible_instance_count == 0, "and the fire is out")
	# once more: it turned a moment ago and does so again, and the place on the bench has been empty since a ride far away
	var again := func() -> void: var r: PackedFloat32Array = f._stood[id].duplicate(); r[4] += PI; f._stood[id] = r
	f._turned[id] = {t = 0.2, from = {8: Transform3D(Basis(), p.pos + Vector3(12, 0, 0))}, walls = [], rows = [], own = 8}; await get_tree().process_frame; last = p.pos; ok(last.distance_to(f._car(id, 0).origin) > 3.0, "on the way to the reins"); again.call(); await get_tree().process_frame
	ok(f._turned[id].t < 0.1 and p.pos.distance_to(last) < 1.0, "a second turn goes on from there: %.2f m" % p.pos.distance_to(last)); while not f._turned.is_empty(): await get_tree().process_frame
	# and in pictures that never take equally long: whoever sits there is known to have sat there, and the fire stands as long as ever
	var go := uneven_(w); var no := []; for k in 4:
		for i in k + 1: go.call()
		again.call(); go.call(); var knew: bool = f._turned.has(id) and f._turned[id].from.has(8); var t := 0.0; while f._turned.has(id) and t < 5.0: t += go.call()
		if not knew or absf(t - f.TURN.fire) > 0.06: no.append([knew, t])
	ok(no.is_empty(), "however long a picture takes, you glide, and it burns for %.2f s: %s" % [f.TURN.fire, no]); w.set_process(true); Net.set_process(true)
	f._sat[id * 16 + 1] = Transform3D(Basis(), p.pos + Vector3(120, 0, 90)); again.call(); await get_tree().process_frame; ok(f._turned.has(id) and f.use({use = "chariot", id = id, seat = 1}), "climbs on while it turns"); most = 0.0
	for i in 8: await get_tree().process_frame; most = maxf(most, p.pos.distance_to(f._car(id, 1).origin))
	ok(most < 12.0, "and is on that bench, not where it was last used: %.1f m" % most)
## Two chariots face to face: one of them is seen to rise, with fire beneath it and nobody climbing on, to pass over the other and to come down again.
func test_chariot_overhead() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var c = s.parts.chariots; var pump := func(k: int, seen: bool) -> void: for i in k: Net._process(0.05); if seen: await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(92, 86)); s.players[1].pos = p.pos; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; w.free(); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); p = w.player
	var count := 0; while count < 1200 and not l.any(func(rider): return s.ents[rider.id].state == "fly"): await pump.call(1, count % 10 == 0); count += 1
	var up: int = l.filter(func(rider): return s.ents[rider.id].state == "fly").map(func(rider): return rider.id).pop_back() if count < 1200 else 0; ok(up > 0, "one rises"); if not up: leave(w); return
	var high := func(k: int) -> float: var x: Vector3 = f._car(up, k).origin; return x.y - w.terrain.height(x.x, x.z)
	await get_tree().create_timer(1.6).timeout; var e: Dictionary = w.ents.view[up]; ok(high.call(0) > 5.0 and high.call(1) > 5.0, "chariot and cart are seen up there: %.1f and %.1f m" % [high.call(0), high.call(1)]); ok(f._was[up][0] == "fly" and f._whirls[0].emitting and f._whirls[0].position.y < f._car(up, 0).origin.y - 5.0, "it was heard, and the fire turns beneath it")
	ok(f._seat(up, 0, e) == -1 and f._seat(up, 1, e) == -1, "no place to climb on"); ok(f.seat(up, 0).origin.y > w.terrain.height(e.pos.x, e.pos.y) + 5.0, "who sits on it goes with it"); count = 0; while count < 600 and s.ents[up].state == "fly": await pump.call(1, count % 10 == 0); count += 1
	await get_tree().create_timer(2.5).timeout; ok(count < 600 and high.call(0) < 0.5 and high.call(1) < 0.5 and f._was[up][0] != "fly" and not f._whirls[0].emitting, "down again: %.1f m" % high.call(0))
	# taken apart while it is seen up there, in the fire of a turn: nothing of it stays
	while s.ents[up].state == "fly": Net._process(0.05)
	await frames(2); var end := now() + 8000; while now() < end and f._rails().height(up, 1) < 5.4: var x: PackedFloat32Array = f._rails().row(up); f._rails().hear(up, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	ok(high.call(0) > 5.0 and f._whirls[0].emitting, "up once more"); ok(f._twist.multimesh.visible_instance_count == 2, "a whirl of fire under each car"); var r: PackedFloat32Array = f._stood[up].duplicate(); r[4] += PI; f._stood[up] = r; await frames(3)
	ok(f._turned.has(up) and f._turned[up].walls.all(func(x): return x.y > 5.0), "what turns up there burns up there: %s" % [f._turned.get(up, {}).get("walls", [])]); s.request(1, "chariot_away", [up]); await pump.call(3, true); await frames(3)
	ok(not s.ents.has(up) and not f._whirls[0].emitting and f._wall.multimesh.visible_instance_count + f._twist.multimesh.visible_instance_count == 0 and f._rein.multimesh.visible_instance_count == 2, "gone, and its fire with it. One with reins is left: %d" % f._rein.multimesh.visible_instance_count); leave(w)
## Fire in the air ends however the flight ends: two at once, who joins while they are up, seen from far off, and the track torn out beneath them.
func test_chariot_whirl_ends() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; s.credits = 1e7; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; var count := 0; while count < 1200 and not l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); count += 1
	for i in 30: Net._process(0.05)
	var up: int = l.filter(func(r): return s.ents[r.id].state == "fly").map(func(r): return r.id).pop_back() if count < 1200 else 0; ok(up > 0, "one is up"); if not up: leave(w); return
	w.free(); var at: Vector2 = s.ents[up].pos + Vector2(0, 14); s.players[1].pos = Vector3(at.x, 0, at.y); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); var f = w.feature("chariots"); Net.set_process(false)   # from here on the host goes on only when it is told to, however slow this machine is
	var fires := func() -> Array: return [f._twist.multimesh.visible_instance_count, int(f._whirls[0].emitting) + int(f._whirls[1].emitting)]
	var hold := func(ids: Array, done: Callable) -> void: var k := 0; while k < 400 and not done.call(): k += 1; for id: int in ids: var x: PackedFloat32Array = f._rails().row(id); if x: f._rails().hear(id, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	for i in 10: Net._process(0.05); await get_tree().process_frame
	await hold.call([up], func(): return f._rails().height(up, 0) > 5.0 and fires.call() == [2, 1]); ok(f._rails().height(up, 0) > 5.0 and fires.call() == [2, 1], "who joins sees it up there: %s" % [fires.call()])
	await hold.call([l[0].id, l[1].id], func(): return fires.call() == [4, 2]); ok(fires.call() == [4, 2], "two at once, a whirl under each car: %s" % [fires.call()])
	var p: Player = w.player; var back := p.pos; p.pos = w.terrain.at(Vector2(back.x, back.z + 340.0)); await frames(4); ok(w.cam_pos().distance_to(back) > 310.0 and fires.call() == [0, 0], "from far off none: %s" % [fires.call()]); p.pos = back; await frames(4)
	var other: int = l.filter(func(r): return r.id != up)[0].id; var way: float = signf(s.ents[other].pos.x - s.ents[up].pos.x)   # right above the other it would hang there until there is track again
	count = 0; while count < 600 and (s.ents[up].pos.x - s.ents[other].pos.x) * way < 4.0: Net._process(0.05); count += 1
	ok(s.ents[up].state == "fly", "past the other, and still in the air")
	for x in range(10, 83): var t: Factory.B = s.fac.at(Vector2i(x, 40)); if t: s._kill_building(t, true)
	count = 0; while count < 1200 and l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); count += 1; if count % 10 == 0: await get_tree().process_frame
	ok(count < 1200, "no track, so it came down"); count = 0; while count < 400 and not (fires.call() == [0, 0] and f._rails().height(up, 0) == 0.0): Net._process(0.05); count += 1; await get_tree().process_frame
	Net.set_process(true)
	ok(fires.call() == [0, 0] and f._rails().height(up, 0) == 0.0, "and its fire is out: %s" % [fires.call()]); leave(w)
## A house holds the harvester you drive: your own machine stands still as well, whether you are the host or a guest who hears and is heard three ticks later,
## and drives on once they are felled or have what they came for.
func test_chained_driver() -> void:
	for guest: bool in [false, true]: for end in ["felled", "robbed"]:
		var who := "%s, %s" % ["guest" if guest else "host", end]; var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("wrath"); var p: Player = w.player; var wr: Wrath = s.parts.wrath; var me: Sim.P = s.players[1]; s.worm_cd = 1e9; s.rogue_t = 1e9; s.storm_t = 1e9
		var h := s.spawn("harvester", Data.erg_center(1)); h.maxhp = 1e9; h.hp = 1e9; h.hopper = 50.0; h.driver = 1; me.vehicle = h.id; me.pos = s.terrain.at(h.pos); await frames(8); var line := [[]]; var own := s.emit; var steers := []
		if guest: Net.sim = null; s.emit = func(m, d, to = 0): if to in [0, 1] or to < -1: line[-1].append([Net.message, m, d])
		var go := func(k: int) -> void:
			for i in k:
				me.hp = 100.0; w.me()["hp"] = 100.0
				if guest and i % 6 == 0:
					steers.append([p.pos, p.yaw, 0.0, 0, 0, p.vpos, 0.0, p.vyaw, p.dig, s.time + 0.05, h.id, p.yaw, 0]); if steers.size() > 3: Net.sim = s; Net._apply_state(1, steers.pop_front()); Net.sim = null
					s.tick(); line[-1].append([Net.ents, s.time, s.ent_snapshot()]); line[-1].append([Net.message, "state", s.slow_state()]); line.append([])
					if line.size() > 4: for m: Array in line.pop_front(): if m[0] == Net.ents: Net.ents.emit(m[1], m[2], 1, 1) else: Net.message.emit(m[1], m[2])
				await get_tree().process_frame
		var key := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = down; Input.parse_input_event(e)
		p.control = true; p.enter(h.id, h.pos, 0.0); key.call(true); await go.call(90); ok(p.vspd > 3.0 and h.chain == 0, "%s: drives %.1f m/s" % [who, p.vspd])
		wr.parties = 1; wr._ask[1] = {what = "dig", id = h.id}; wr._set_out(1); var id: int = wr.bands.keys().back(); wr.bands[id].t = 0.0; wr._come(id, wr.bands[id]); for i in 100:
			if h.chain: break
			if i % 20 == 0: for e in wr.of_band(id): e.pos = h.pos + Vector2(e.id % 3 * 2.0 - 2.0, -26.0).rotated(-h.yaw)   # ahead of it, once more if it got past them
			await go.call(6)
		await go.call(100); ok(h.chain == id and f.holds(h.id), "%s: they hold it" % who); if h.chain == 0: key.call(false); Net.sim = s; s.emit = own; leave(w); continue
		var at: Vector2 = wr.bands[id].hold.at; p.dig = true; var far := [0.0]; for i in 20: await go.call(6); far[0] = maxf(far[0], maxf(p.vpos.distance_to(at), h.pos.distance_to(at)))
		ok(far[0] < 0.03 and not p.dig and absf(p.vspd) < 0.01, "%s: at full throttle %.2f m from there, digs %s" % [who, far[0], p.dig]); ok("Chains 2:" in w.hud.hint.text and not "{dig}" in w.hud.hint.text, "%s: %s" % [who, w.hud.hint.text]); ok(f._mm.multimesh.visible_instance_count > 20, "%s: %d links are seen" % [who, f._mm.multimesh.visible_instance_count])
		for e in wr.of_band(id) if end == "felled" else []: s.hurt_enemy(e, 1e9, 1)
		if end == "robbed": wr.bands[id].hold.left = 0.1
		await go.call(150); ok(h.chain == 0 and not f.holds(h.id) and f.chained.is_empty() and p.vpos.distance_to(at) > 8.0, "%s: free, %.0f m on" % [who, p.vpos.distance_to(at)]); ok(h.pos.distance_to(p.vpos) < 6.0, "%s: for the host as well: %.1f m" % [who, h.pos.distance_to(p.vpos)]); ok(f._mm.multimesh.visible_instance_count == 0, "%s: nothing is left lying" % who); ok((h.hopper == 0.0) == (end == "robbed"), "%s: %.0f in it" % [who, h.hopper])
		key.call(false); await frames(1); Net.sim = s; s.emit = own; leave(w)
## Whoever lies in wait beside the way home is on no map until they get up. A band that is on its way is, and what stands in chains says for how long.
func test_wrath_maps() -> void:
	var w := world(true); await frames(2); var f = w.feature("wrath"); var s: Sim = Net.sim; Net.set_process(false); s.ents.clear(); var at := Vector2(300, 120)
	var lost := s.spawn("wreck", at); lost.hopper = 0.0; var h := s.spawn("harvester", at + Vector2(60, 0)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "dig"; var foe := s.spawn("enemy", at + Vector2(-40, 0), "raider"); foe.house = 2; foe.maxhp = 50.0; foe.hp = 50.0; var other := s.spawn("enemy", at + Vector2(-40, 4), "raider"); other.house = 1; other.maxhp = 50.0; other.hp = 50.0
	w.ents.snapshot(s.time, s.ent_snapshot(), 1, 1); var tell := func(b: Array, chains := []) -> void: f.state({bands = b, chains = chains}); f.step(0.1)
	var see := func(id: int) -> bool: return f.hides(w.ents.view[id])
	tell.call([[5, "party", 2, at.x - 40.0, at.y, 2, lost.id]]); ok(f.lies(f.bands[0]) and see.call(foe.id) and not see.call(other.id) and not see.call(h.id), "they lie, and only they are hidden")
	tell.call([[5, "party", 2, at.x - 40.0, at.y, 1, lost.id]]); ok(not f.lies(f.bands[0]) and not see.call(foe.id), "one fell, so they are found out"); tell.call([[5, "party", 2, at.x - 40.0, at.y, 1, lost.id]]); ok(not f.lies(f.bands[0]), "and stay so")
	tell.call([[6, "party", 2, at.x - 40.0, at.y, 2, lost.id]]); tell.call([[6, "party", 2, at.x - 30.0, at.y, 2, lost.id]]); ok(not see.call(foe.id), "they are up"); tell.call([[7, "party", 2, at.x - 40.0, at.y, 2, h.id]]); ok(not f.lies(f.bands[0]), "who comes for a harvester does not lie in wait")
	tell.call([[7, "party", 2, at.x + 50.0, at.y, 2, h.id]], [[h.id, 95]]); foe.pos = at + Vector2(52, 0); w.ents.snapshot(s.time + 0.1, s.ent_snapshot(), 1, 1); await frames(30); var said: Array = w.hud._marks().filter(func(m): return Vector2(m[0].x, m[0].z).distance_to(h.pos) < 8.0); ok(said.size() == 1 and String(said[0][1]).begins_with("Chains 1:3"), "one mark, not two: %s" % [said])
	s.fac.add("mast", Vector2i(60, 60), 0); w.st = s.slow_state(); w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud._rebuild(); await frames(40); tell.call([]); await frames(20); w.hud.close()
	ok(f.chained.is_empty() and f._mm.multimesh.visible_instance_count == 0, "gone"); Net.set_process(true); leave(w)
## The market shows how each house thinks of the crew, and the gift on the button costs what the host takes for it.
func test_wrath_market() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var wr: Wrath = s.parts.wrath; s.level = 6; s.fac.add("mast", Vector2i(60, 60), 0); s.contracts = []; s.rep = [64.0, -30.0, 10.0, 0.0]; wr.last[1] = ["dig", -3]; s.parts.war.take({at = [3]}); wr.captain(3); var one := s.gift_cost(); s.credits = one * 3.0; Net.set_process(false)
	var tell := func() -> void: w.st = s.slow_state(); w.feature("wrath").state(w.st.parts.get("wrath", {})); w.hud._state(); await frames(40)
	var texts := func(kind: String) -> Array: return w.hud.win.find_children("*", kind, true, false).filter(func(label_): return label_.is_visible_in_tree() and not label_.is_queued_for_deletion()).map(func(label_): return label_.text)
	var gifts := func() -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(label_): return label_.text.begins_with("Send gift") and not label_.is_queued_for_deletion())
	await tell.call(); w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud._rebuild(); await tell.call(); var l: Array = texts.call("Label")
	ok(["Ally", "Hostile", "Neutral"].all(func(x): return x in l) and "a load dug by hand  -3" in l and "Truce 3h 00m" in l and l.count("Rival: Pison") == 1, "how it stands: %s" % [l]); var b: Array = gifts.call(); ok(b.size() == 4 and b.all(func(x): return x.text == "Send gift  ◎ " + UI.short(one) and not x.disabled), "%s" % [b.map(func(x): return x.text)])
	b[1].pressed.emit(); s.request(1, "gift", [1]); if s.credits == one * 3.0 or s.credits < one * 2.0: Net._process(0.05)
	ok(s.credits in [0.0, one * 2.0] and s.rep[1] >= -15.0, "sent: %s, %s left" % [s.rep, s.credits / one]); wr.dear.fill(0.0); wr.dear[1] = 3600.0; s.credits = one * 1.5; await tell.call(); b = gifts.call()
	ok(b.size() == 4 and b[1].text == "Send gift  ◎ " + UI.short(wr.price(1)) and wr.price(1) == one * 2.0 and b[1].disabled and not b[0].disabled, "the next one is dearer: %s" % [b.map(func(x): return [x.text, x.disabled])]); ok("Neutral" in texts.call("Label") and "a gift  +15" in texts.call("Label"), "without opening it again")
	var war := w.feature("war"); war.state({at = [0], soon = {2: 60}}); await tell.call(); b = gifts.call(); ok(b.size() == 4 and b[0].disabled and b[2].disabled and not b[3].disabled, "no gifts to a house at war, or one it is declared on: %s" % [b.map(func(x): return x.disabled)])
	war.state({}); await tell.call(); ok(not gifts.call()[0].disabled, "after the war they take them again"); w.hud.close(); Net.set_process(true); leave(w)
## Accepted contracts stand below the goals, or in their place, with what is missing and the time. The market unpins and pins them, for this screen only.
func test_contract_card() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.contract_t = 1e9; s.fac.add("mast", Vector2i(60, 60), 0); s.storage = {plate = 10, wire = 90}; s.goals = []; var h = w.hud
	s.contracts = [{house = 0, item = "gear", n = 20, pay = 5.0, left = 500.0, on = false}, {house = 1, item = "plate", n = 50, pay = 5.0, left = 1000.0, on = true, got = 10}, {house = 2, item = "wire", n = 30, pay = 5.0, left = 250.0, on = true}]
	var tell := func() -> void: w.st = s.slow_state().duplicate(true); h._state(); await frames(3)
	var words := func() -> Array: return h.deal_card.find_children("*", "Label", true, false).filter(func(label_): return label_.visible).map(func(label_): return label_.text)
	await tell.call(); ok(h.deal_card.visible and words.call() == ["10 / 40", UI.clock(1000.0), "30 / 30", "Ready to deliver", UI.clock(250.0)], "both accepted, not the offer: %s" % [words.call()])
	var l: Array = h.deal_card.find_children("*", "Label", true, false); var tone := func(i: int) -> Color: return l[i].get_theme_color("font_color")
	ok(tone.call(0) == UI.BAD and tone.call(2) == UI.BONE and tone.call(3) == UI.GOOD and tone.call(5) == UI.BAD, "missing, time, ready, short of time")
	s.goals = [["build", "smelter", "Ada"]]; await tell.call(); ok(h.deal_card.position.y >= h.pin_card.position.y + h.pin_card.size.y, "below the goals")
	s.goals = []; await tell.call(); ok(not h.pin_card.visible and h.deal_card.position.y <= maxf(14.0, h.obj_card.position.y + h.obj_card.size.y + 8.0) + 0.5, "in their place")
	h.crowded = true; ok(h.deal_card.modulate.a == 0.0, "makes way"); h.crowded = false
	h.open("market"); h.pages.market.tab = 2; h._rebuild(); await frames(40); var buttons := func(t: String) -> Array: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == t)
	ok(buttons.call("Unpin").size() == 2, "only what is accepted"); buttons.call("Unpin")[0].pressed.emit(); ok(buttons.call("Pin").size() == 1 and words.call() == ["30 / 30", "Ready to deliver", UI.clock(250.0)], "unpinned: %s" % [words.call()])
	await tell.call(); ok(words.call().size() == 3, "it stays so"); buttons.call("Pin")[0].pressed.emit(); ok(words.call().size() == 5, "pinned again"); buttons.call("Unpin")[0].pressed.emit()
	var gone: Dictionary = s.contracts[1]; s.contracts.remove_at(1); await tell.call(); ok(h.unpinned.is_empty(), "forgotten with it: %s" % [h.unpinned]); s.contracts.append(gone); await tell.call(); ok(words.call().size() == 5, "a new one is pinned")
	s.contracts = []; await tell.call(); ok(not h.deal_card.visible, "none left"); h.close(); leave(w)
## On the day of rest, and while its fire burns low, a chariot under your reins stays where the host has it, and the screen says for how long.
func test_chariot_reins_rest() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; var f = w.feature("chariots"); var p: Player = w.player; s.credits = 1e7; s.raid_t = 1e9; var pump := func(k: int) -> void: for i in k: Net._process(0.05); if i % 5 == 0: await get_tree().process_frame
	s.players[1].pos = w.terrain.at(Vector2(60, 86)); p.pos = s.players[1].pos; s.request(1, "line", ["track", range(40).map(func(x): return [Vector2i(10 + x, 40), 0])]); s.request(1, "build", ["stop", Vector2i(12, 36), 1]); await pump.call(30); s.request(1, "chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(c.list.size() == 1, "one"); if c.list.is_empty(): leave(w); return
	var id: int = c.list[0].id; p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; f.use({use = "chariot", id = id, seat = 8}); await pump.call(10); ok(f.mine() == id and s.players[1].seat == 8, "at the reins")
	for why in ["rest", "low"]:
		if why == "rest": s.parts.sabbath.begin()
		else: s.parts.sabbath._end(false); c.list[0].low = 50.0
		await pump.call(30); await frames(2); var at: float = f._rails().row(id)[0]; var held := InputEventKey.new(); held.physical_keycode = KEY_W; held.keycode = KEY_W; held.pressed = true; Input.parse_input_event(held); await get_tree().create_timer(1.2).timeout; await pump.call(10); await frames(3)
		ok(f._pull[0] == 1.0, "%s: pulled: %s" % [why, f._pull]); var row_now: PackedFloat32Array = f._rails().row(id); ok(absf(row_now[0] - at) < 0.1 and row_now[1] == 0.0, "%s: it stands: %.2f m on, %.1f m/s" % [why, row_now[0] - at, row_now[1]]); ok(("Rests for another" in f.hint()) == (why == "rest"), "%s: %s" % [why, f.hint()])
		held = held.duplicate(); held.pressed = false; Input.parse_input_event(held); await frames(2)
	c.list[0].low = 0.0; await pump.call(10); ok(f._rails().row(id).size() > 0 and s.ents[id].state != "low", "and again as ever"); leave(w)
## Golden tracks and chariots on the player's side: each piece lies where its neighbours ask it to, what is bought is drawn, one climbs on
## at once and is driven off the track by nobody's word but one's own, and each page of the window stands.
func test_chariots_seen() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var from := Vector2i(20, 40); var pump := func(k: int) -> void: for i in k: Net._process(0.05); await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(60, 86)); s.players[1].pos = p.pos; ok(f.page().is_empty(), "no page before there is anything")
	Net.send("line", ["track", range(20).map(func(x): return [from + Vector2i(x, 0), 0])]); Net.send("line", ["track", range(1, 5).map(func(y): return [from + Vector2i(9, y), 1])]); Net.send("build", ["stop", from + Vector2i(2, -4), 1]); Net.send("build", ["beacon", from + Vector2i(14, 0), 0]); await pump.call(30)   # what is yours comes once a second
	var shapes := {}; for b: Factory.B in w.fac.all.values(): if b.kind in Factory.RAILS: var k: String = w.builds.shape(b); shapes[k] = shapes.get(k, 0) + 1
	ok(shapes == {track = 20, track_end = 3, track_switch = 1}, "a line, three ends and a switch: %s" % shapes); ok(f.stops.size() == 1, "the stop has a name: %s" % f.stops)
	if f.stops.is_empty(): leave(w); return
	Net.send("chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(f.list.size() == 1, "one chariot: %s" % f.list); if f.list.is_empty(): leave(w); return
	var id: int = f.list.keys()[0]; ok(f._mm.map(func(m): return m.multimesh.visible_instance_count).slice(0, 6) == [1, 2, 2, 8, 1, 2], "a car, two horses with four legs each, a cart, four wheels: %s" % [f._mm.map(func(m): return m.multimesh.visible_instance_count)])
	for count in [0, 1, 8]: var x: Transform3D = f.seat(id, count); ok(x.is_finite() and absf(x.origin.z - 81.0) < 1.0 and x.origin.y > w.terrain.height(x.origin.x, x.origin.z), "seat %d is on the track: %s" % [count, x.origin])
	p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; ok(f.use({use = "chariot", id = id, seat = 8}) and p.on == id and f.mine() == id, "at the reins at once"); await pump.call(6); ok(p.on == id, "and the host agrees")
	ok(f.command("auto") and w.hud.tab == "chariots" and f.at == id, "its page"); await frames(3); f._adding = true; f._again(); await frames(3); ok(is_instance_valid(w.hud.win), "choosing a stop"); f._show(f.stops.keys()[0]); await frames(3); ok(is_instance_valid(w.hud.win) and f.at != id, "the stop's page"); w.hud.close()
	var had: Array = s.fac.all.keys(); Net.send("build", ["stop", from + Vector2i(12, -4), 1]); var new: int = s.fac.all.keys().filter(func(q): return not had.has(q))[0]; for i in 20: if not w.fac.all.has(new): await pump.call(1)
	Net.hold = true; f.stops.erase(new); f.open(new); await frames(3); Net.hold = false; ok(f.at == new and is_instance_valid(w.hud.win) and w.hud._making.win.get_meta("first").get_child(0).get_child(1).text == Data.BUILDINGS.stop.name, "a stop that has no name yet shows its own page"); await pump.call(30); ok(f.at == new and f.stops[new][0] in Data.STOP_NAMES, "and keeps it: %s" % f.stops); w.hud.close()
	await _asked_early(w, s, f, new, pump)
	await _told_why(w, f, id)
	var knew := [f.list.size(), f.stops.size(), f.at]; f.rehearse(true); ok(f.list.size() == 1 and f.stops.size() == 1 and f._sham != null, "something to show behind the loading cover"); w.hud.rehearse("chariots"); f.rehearse(false); ok(knew == [f.list.size(), f.stops.size(), f.at] and f._sham == null and w.hud.win == null, "and nothing of it stays: %s" % [knew])
	await _turned_round(s, w, f, id)
	w.free(); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); ok(w.builds.posts.size() == 1 and f.list.size() == 1 and f._mm[0].multimesh.visible_instance_count == 1, "who comes later sees the lamp and the chariot too: %s %s" % [w.builds.posts.size(), f.list]); leave(w)

## One list of orders for several chariots: taken and given up in the window, seen at once while the host says nothing, and asked in the order it was meant.
func test_chariot_share_seen() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var c = s.parts.chariots; var pump := func(k: int) -> void: for i in k: Net._process(0.05); await get_tree().process_frame
	var press := func(t: String) -> bool:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and q.is_visible_in_tree() and not q.is_queued_for_deletion(): q.pressed.emit(); return true
		return false
	var says := func(t: String) -> bool: return w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	s.credits = 1e7; s.players[1].pos = w.terrain.at(Vector2(60, 86)); w.player.pos = s.players[1].pos
	s.request(1, "line", ["track", range(40).map(func(i): return [Vector2i(10 + i, 40), 0])]); for x in [12, 42]: s.request(1, "build", ["stop", Vector2i(x, 36), 1])
	for x in [20, 30]: s.request(1, "build", ["beacon", Vector2i(x, 40), 0])
	await pump.call(30); s.request(1, "chariot_buy", [s.fac.at(Vector2i(12, 36)).id]); for x in [28, 38]: ok(s.fac.rails.put(s.next_ent, x, 40, 1), "room"); c._add(c.free_name(Data.CHARIOT_NAMES, c._names(c.list)), 1)
	ok(c.list.size() == 3, "three"); if c.list.size() != 3: leave(w); return
	var x: int = c.list[0].id; var y: int = c.list[1].id; var z: int = c.list[2].id; var a: int = s.fac.at(Vector2i(12, 36)).id; var b: int = s.fac.at(Vector2i(42, 36)).id
	await pump.call(30); f.open(y); await frames(3); ok(not press.call("Copy orders"), "nobody has orders to give")
	s.request(1, "chariot_orders", [x, [[a, 2, 5], [b, 2, 5]]]); await pump.call(30); f.open(y); await frames(3); ok(press.call("Copy orders"), "somebody has"); await frames(3); var mine: String = f.list[x].name
	ok(says.call(mine) and says.call("Bethel, Shiloh") and not press.call("Add a stop"), "who, and where it goes, in place of the stops to add")
	# seen at once, while the host says nothing
	Net.hold = true; ok(press.call("Share"), "share"); await frames(3); ok(f.list[y].with == 1 and f.list[x].with == 1 and f.list[y].orders == f.list[x].orders and not is_same(f.list[y].orders, f.list[x].orders), "at once: %s" % f.list[y]); ok(says.call("Shared with " + mine) and not press.call("Copy orders"), "and said so, with nothing left to copy")
	f._edit(y, func(rows): rows.remove_at(0)); ok(f.list[x].orders == [[b, 2, 5]] and f.list[y].orders == [[b, 2, 5]], "a change shows for both: %s" % [f.list[x].orders])
	Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(x).with == 1 and c.of(y).with == 1 and c.of(x).orders == [[b, 2, 5]] and c.of(y).orders == [[b, 2, 5]] and f.list[y].with == 1 and f.list[y].orders == [[b, 2, 5]] and f.list[y].at == c.of(y).at, "the host agrees: %s %s" % [c.of(y).orders, f.list[y]])
	f.open(y); await frames(3); Net.hold = true; ok(press.call("Own orders"), "own"); await frames(3); ok(f.list[x].with == 0 and f.list[y].with == 0 and f.list[y].orders == [[b, 2, 5]], "on its own at once, and so is the other")
	Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(x).with == 0 and c.of(y).with == 0 and f.list[y].with == 0, "the host too")
	f.open(z); await frames(3); press.call("Copy orders"); await frames(3); Net.hold = true; ok(press.call("Copy"), "copy"); await frames(3); ok(f.list[z].orders == [[b, 2, 5]] and f.list[z].with == 0, "a copy at once: %s" % [f.list[z].orders]); Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(z).orders == [[b, 2, 5]] and c.of(z).with == 0, "and there")
	w.hud.close()
	# orders that wait for a stop's number are not overtaken, and do not overtake
	var guess := Guess.TEMP + 7; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; var sent := Net.sent
	f._order(x, [[a, 2, 30], [guess, 2, 30]]); f._copy(z, x, false); ok(f._later.map(func(q): return q[0]) == ["chariot_orders", "chariot_copy"] and Net.sent == sent, "the copy waits behind them: %s" % [f._later])
	f._order(x, [[a, 1, 30]]); f._order(x, [[a, 0, 30]]); ok(f._later.map(func(q): return q[0]) == ["chariot_orders", "chariot_copy", "chariot_orders"] and f._later[2][1][1] == [[a, 0, 30]] and Net.sent == sent, "newer orders wait behind the copy, and only they replace each other: %s" % [f._later])
	f._own(z); ok(f._later.size() == 4 and Net.sent == sent, "so does leaving"); f._named(); ok(f._later.is_empty() and Net.sent == sent + 4, "all go out"); await pump.call(30); ok(c.of(z).orders == [[a, 2, 30]] and c.of(x).orders == [[a, 0, 30]], "in the order they were asked: %s %s" % [c.of(z).orders, c.of(x).orders])
	# the last word counts for all who share
	f._copy(y, x, true); await pump.call(30); guess += 1; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; sent = Net.sent; f._order(x, [[b, 2, 30], [guess, 2, 30]]); f._order(y, [[b, 1, 30], [guess, 2, 30]]); ok(f._later.size() == 1 and f._later[0][1][0] == y, "the other's newer ones take their place: %s" % [f._later])
	f._order(y, [[b, 0, 30]]); ok(f._later.is_empty() and Net.sent == sent + 1, "and newest ones that need not wait go at once"); await pump.call(30); ok(c.of(x).orders == [[b, 0, 30]] and c.of(y).orders == [[b, 0, 30]], "and stay: %s" % [c.of(x).orders])
	leave(w)

# ---------------------------------------------------------------- the multitude
## What they see somebody do, and which of their movements that is.
func test_crowd_acts() -> void:
	var f = load("res://scripts/client/features/multitude.gd"); var tools := 32
	for q in [[Figures.IDLE, 0.0, 0.0, 0], [Figures.IDLE, 0.2, 0.0, 0], [Figures.IDLE, 0.4, 0.0, 1], [Figures.IDLE, 3.3, 0.0, 1], [Figures.IDLE, 3.5, 0.0, 2], [Figures.IDLE + tools, 3.5, 0.0, 2], [Figures.KNEEL, 0.0, 0.0, 5], [Figures.KNEEL + tools, 0.0, 0.4, 5], [Figures.FLOAT, 1.0, 2.0, 6],
			[Figures.FALL, 0.0, 0.0, 7], [Figures.IDLE, 4.0, 0.24, 2], [Figures.IDLE, 4.0, 0.25, 7], [Figures.SNEAK, 2.0, 0.0, 8], [Figures.SNEAK, 0.0, 0.0, 8], [Figures.SNEAK, 2.0, 0.6, 7], [Figures.SMITE, 0.0, 0.0, 9], [Figures.SMITE + 6 * tools, 0.0, 0.5, 9], [Figures.BLOCK + Figures.JAWBONE * tools, 0.0, 0.0, 9], [Figures.BLOCK + tools, 0.0, 0.0, 0], [Figures.BLOCK, 2.0, 0.0, 1],
			[Figures.LIGHT, 0.0, 0.0, 0], [Figures.POUND, 0.0, 0.0, 0], [Figures.VAULT, 6.0, 0.8, 7], [Figures.HANG + 7 * tools, 14.0, 3.0, 9], [Figures.SLIDE + tools, 9.0, 0.0, 2], [Figures.SLIDE, 0.0, 0.0, 0], [Figures.WALL_L, 9.0, 3.0, 2], [Figures.WALL_R, 3.0, 3.0, 1], [Figures.DODGE, 9.0, 0.0, 2], [Figures.DODGE, 13.0, 2.0, 7]]: ok(f.act_of(q[0], q[1], q[2]) == q[3], "pose %d at %.1f m/s, %.2f m up is %d, not %d" % [q[0], q[1], q[2], q[3], f.act_of(q[0], q[1], q[2])])
	ok(Figures.JAWBONE == 6, "the jawbone is the sixth tool")
## Whoever joined over a bad line heard the time late. What the host says twice a second puts it right.
func test_multitude_clock() -> void:
	var w := world(true); var f: Feature = w.feature("multitude"); var s: Sim = Net.sim; f.hello({m = [0, PackedVector2Array(), 0, PackedInt32Array(), 0.0, 100.0, false, PackedInt32Array(), 0.0, false]}); f._now = 100.0
	for i in 4: w.st.time = 103.0 + i * 0.5; w._tell_features(); f.step(0.5)
	ok(absf(f._now - w.st.time - 0.5) < 0.6, "three seconds behind the host: %.2f, host %.2f" % [f._now, w.st.time]); var was: float = f._now; w.st.time = was - 0.3; w._tell_features(); ok(f._now == was, "a little late is only the line: %.2f" % f._now); w.st.time = was + 0.4; w._tell_features(); ok(f._now == was + 0.4, "no line brings a time that has not been yet: %.2f, not %.2f" % [f._now, was + 0.4]); w.st.time = was - 4.0; w._tell_features(); ok(f._now == was - 4.0, "ahead is as wrong: %.2f" % f._now); ok(s != null, "a host"); leave(w)
## Those of a new shrine know from the first picture on what stands there, or for seconds they would walk elsewhere than where others see them who heard of it a little sooner.
func test_multitude_new() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 5, Vector2i(0, 40), 6.0); s.parts.land.fix(1.0); s.parts.multitude._gather(); w.player.control = false; for b: Factory.B in s.fac.all.values(): if not w.fac.all.has(b.id): w._on("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""])
	var g: Feature = load(World.FEATURES.multitude).new(); g.w = w; w.add_child(g); var worst := 0.0; var walk := 0
	for k in 12:
		var m: Array = s.parts.multitude._multi(); m[5] = 100.0 + k * 37.0; w.st.time = m[5]; for q in [f, g]: var none := m.duplicate(); none[0] = 0; none[1] = PackedVector2Array(); q._take(none); q._now = m[5]; q.step(0.1)
		for i in 40: f.step(0.1); g.step(0.1)   # those of before have faded
		m[5] += 4.0 + 2 * 0.1; w.st.time = m[5]; g.hello({m = m}); f.on("multi", m); f._now = g._now
		for i in 20: f.step(0.1); g.step(0.1)
		for i in 50: worst = maxf(worst, f.crowd.place(i).distance_to(g.crowd.place(i))); walk += int(f.crowd.act_of(i) == 1)
	ok(walk > 20, "%d were on their way" % walk); ok(worst < 0.05, "at worst %.2f m apart two seconds later" % worst); leave(w)
## In the darkness nobody of them stirs or sings, their time stands still, and afterwards it goes on from there and not from where the host's is.
func test_multitude_dark() -> void:
	var w := world(true); var f: Feature = w.feature("multitude"); var c: NativeCrowd = f.crowd; w.player.control = false; w.sky.clock = 0.8; w.sky.storm = 0.0
	var m := func(t: float, behind: float, dark: bool) -> Array: return [30, PackedVector2Array([Vector2(0, 90), Vector2(30, 90), Vector2(60, 90)]), 0, PackedInt32Array(), 0.0, t, false, PackedInt32Array(), behind, dark]
	w.st.time = 100.0; f.hello({m = m.call(100.0, 0.0, false)}); for i in 300: f.step(0.1)
	ok(c.choir().w == 30.0, "they sing: %s" % c.choir()); w.st.time = 130.3; w._on("multi", m.call(130.3, 0.0, true)); f.step(0.1); var had := range(30).map(func(i): return c.place(i)); ok(absf(f._now - 130.3) < 0.01 and c.choir().w == 0.0, "all at once silent: %s, %.2f" % [c.choir(), f._now])
	for i in 100: w.st.time += 0.1; f.step(0.1); w._tell_features()
	ok(range(30).all(func(i): return c.place(i) == had[i]) and absf(f._now - 130.3) < 0.01 and f.heard_at()[0][1] == 0.0, "nobody moves: %.2f" % f._now); w.st.time += 0.1; w._on("multi", m.call(w.st.time, w.st.time - 130.3, false)); w._tell_features(); ok(absf(f._now - 130.3) < 0.01, "their time goes on from there: %.2f" % f._now)
	for i in 100: w.st.time += 0.1; f.step(0.1); w._tell_features()
	ok(absf(f._now - 140.3) < 0.1 and c.choir().w == 30.0, "%.2f, and they sing again: %s" % [f._now, c.choir()]); leave(w)
## Loops of a world end with it, also where nothing calls `Sfx.scene` any more.
func test_loops_end() -> void:
	var w := world(true); var p := AudioStreamPlayer3D.new(); var g := AudioStreamGenerator.new(); p.stream = g; Sfx.add_child(p); Sfx.loops.choir = p; p.play(); ok(p.playing, "they sing"); leave(w); ok(not p.playing, "and stop with the world"); Sfx.loops.erase("choir"); p.queue_free()
## In the flood they don't sing, and they hear how high the water stands.
func test_multitude_flood() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 3, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); w._on("multi", s.parts.multitude._multi()); w.player.control = false; w.sky.clock = 0.8; w.sky.storm = 0.0
	var sings := func() -> bool: return range(f.crowd.count()).any(func(i): return f.crowd.act_of(i) == 10)
	for i in 300: f.step(0.1)
	ok(sings.call(), "at dusk they sing"); w.feature("flood").state({phase = Flood.RAIN, t = 100.0}); ok(is_equal_approx(w.fac.water, Data.flood_level(100.0, w.terrain.level)), "the water here: %.2f" % w.fac.water)
	for i in 20: f.step(0.1)
	ok(f.crowd.count() == 30 and not sings.call(), "nobody sings in the rain"); w.feature("flood").state({phase = Flood.DARK, t = 1.0}); for i in 20: f.step(0.1)
	ok(w.fac.water == 84.0 and not f._mms.any(func(m): return m.visible), "nor is anybody seen when all is under water"); w.feature("flood").state({}); ok(w.fac.water == -INF, "and dry again"); leave(w)

## Whoever joins while they walk up from the water sees them where everybody else does. One cannot feed them then.
func test_multitude_flood_late() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 3, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); w.player.control = false; w._on("multi", s.parts.multitude._multi()); var flood: Feature = w.feature("flood"); var low := INF; var high := -INF
	for q in f.shrines: var h := w.terrain.height(q.x, q.y); low = minf(low, h); high = maxf(high, h)
	var t := 0.0; while Data.flood_level(t, w.terrain.level) < low - 1.0: t += 1.0
	var late: Array = []; var worst := 0.0; var walk := 0; t = maxf(0.0, t - 20.0); var from: float = w.st.time - t
	for k in 1200:
		if k % 5 == 0:
			w.st.time = from + t; flood.state({phase = Flood.RAIN, t = t}); f.state({}); for g in late: g.state({})
		if k in [230, 330, 500]: var g: Feature = load(World.FEATURES.multitude).new(); g.w = w; w.add_child(g); var m: Array = s.parts.multitude._multi(); m[5] = w.st.time; g.hello({m = m}); g.state({}); g._now = f._now; late.append(g)
		t += 0.1; f.step(0.1); walk += range(30).filter(func(i): return f.crowd.act_of(i) == 1).size()
		for g in late: g.step(0.1); for i in 30: worst = maxf(worst, g.crowd.place(i).distance_to(f.crowd.place(i)))
	ok(walk > 0 and late.size() == 3, "they went up"); ok(worst < 3.0, "at worst %.1f m from where the others see them" % worst); leave(w)

func test_multitude_seen() -> void:
	var was: int = Settings.v.pilgrims; Settings.v.pilgrims = 3; var far: float = Settings.v.shadow_dist; Settings.v.shadow_dist = 260.0; var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); var c: NativeCrowd = f.crowd; ok(not f._mms.any(func(m): return m.visible) and c.count() == 0 and f.heard_at()[0][0] == Vector3.INF, "nobody without shrines")
	s.raid_t = 1e9; s.parts.strongholds.tick(0.0)   # nobody holds the ground they stand on
	Stage.shrines(s, 6, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); for b: Factory.B in s.fac.all.values(): if b.type == "shrine" and not w.fac.all.has(b.id): w._on("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""])
	var told: Array = s.parts.multitude._multi(); w._on("multi", told); w.player.control = false; w.sky.clock = 0.4; f.step(0.1); ok(c.count() == 60 and f._mms[2].visible and f._mms[2].multimesh.visible_instance_count == 60, "sixty at six shrines, and their shadows: %d" % c.count()); for i in 8: f.step(0.1)
	ok(f._solid.size() >= 6 and f._todo.is_empty(), "they know what stands there: %d" % f._solid.size()); ok(not f._look(), "and do not look again before something is built")
	var one: Factory.B = s.fac.of("shrine")[0]; var near := Factory.B.new(); near.pos = one.pos + Vector2i(6, 0); near.def = Data.BUILDINGS.crate; w.builds.changed.emit(near, true); var by := range(6).filter(func(i): var d: Vector2i = Factory.tile(Vector3(f.shrines[i].x, 0, f.shrines[i].y)) - near.pos; return maxi(absi(d.x), absi(d.y)) <= 10).size(); ok(by > 1 and by < 6 and f._todo.size() == by, "%d look where something is built among them: %d" % [by, f._todo.size()]); while f._look(): pass
	near.pos = one.pos + Vector2i(400, 0); w.builds.changed.emit(near, true); ok(f._todo.is_empty() and not f._look(), "none of them far away"); near.pos = one.pos - Vector2i(Data.BUILDINGS.crate.size + 9, 0); w.builds.changed.emit(near, true); ok(f._todo.size() >= 1 and f._todo.size() < 6, "only the nearest at the edge: %d" % f._todo.size()); while f._look(): pass
	# fewer by the setting
	Settings.v.pilgrims = 0; f.step(0.1); ok(c.count() == 0 and f._mms[2].visible, "0 pilgrims, and they do not go in one picture: %d" % c.count()); for i in 9: f.step(0.1)
	ok(not f._mms.any(func(m): return m.visible), "but soon"); Settings.v.pilgrims = 1; f.step(0.1); ok(c.count() == 60, "60 at most"); Settings.v.pilgrims = 3
	# the feed
	var b: Factory.B = s.fac.of("shrine")[0]; var p := w.player; p.control = true; p.pos = w.terrain.at(b.center() + Vector2(0, 6.0)); var at := func() -> Dictionary: return f.aim(p.pos + Vector3.UP * 1.6, Vector3(0, 0, -1))
	s.storage.canned = 15; w.st.storage.canned = 15; w.st.credits = s.credits; var t: Dictionary = at.call(); ok(t.get("use") == "feed" and t.what == b.id and t.cost == {canned = 10}, "ten pots: %s" % t)
	ok(f.aim(p.pos, Vector3(0, 0, 1)).is_empty(), "nothing behind you"); var seen: PackedVector2Array = f.shrines; f.shrines = PackedVector2Array([Vector2(9, 9)]); ok(at.call().is_empty(), "nor where nobody lives"); f.shrines = seen; p.pos.z += 3.0; ok(at.call().is_empty(), "nor from 7 m"); p.pos.z -= 3.0
	told[7] = PackedInt32Array([b.id]); w._on("multi", told); ok(at.call().is_empty() and w.feature("land").word(b) == "10 of 10 pilgrims", "whoever has eaten needs nothing, and one reads how many they are"); w.fac.water = 0.0; told[7] = PackedInt32Array(); w._on("multi", told); ok(at.call().is_empty(), "nor does anybody in the flood"); w.fac.water = -INF; told[7] = PackedInt32Array(); w._on("multi", told); ok(at.call().get("use") == "feed", "until they are hungry")
	Net.sim = null; ok(f.use(t) and w.st.storage.canned == 5, "a guest sees them gone at once: %s" % w.st.storage.canned); f.use(t); ok(w.st.storage.canned == 5, "not what is not there"); ok(at.call().is_empty(), "nor does it ask again at once"); f.step(4.0); ok(at.call().get("use") == "feed", "but when the host did not hear of it"); Net.sim = s; ok(not f.use({use = "mount"}), "nothing else is theirs")
	# at dusk
	w.sky.clock = 0.8; w.sky.dark = 0.8; w.sky.storm = 0.0; for i in 400: f.step(0.1)
	ok(c.choir().w > 40.0, "they sing: %s" % c.choir()); ok(f._lamps.filter(func(l): return l.visible and l.light_energy > 0.3).size() == 4, "four lights stand by them: %s" % [f._lamps.map(func(l): return l.light_energy)]); var h: Array = f.heard_at(); ok(h[0][1] > 0.0 and h[0][0].distance_to(w.cam_pos()) < 110.0, "and one hears it: %s" % [h])
	var lit := func() -> Array: return f._lamps.map(func(l): return l.light_energy)
	var had: Array = lit.call(); f.alarm = true; c.alarm(true); f.step(0.5); var left: Array = lit.call(); ok(had.max() > 0.8 and range(4).all(func(i): return absf(left[i] - maxf(0.0, had[i] - 0.4)) < 0.001), "a light goes out in its own time, however long a picture is: %s, %s" % [had, left]); for i in 300: f.step(0.1)
	ok(c.choir().w == 0.0 and f.heard_at()[0][1] == 0.0 and not f._lamps.any(func(l): return l.visible), "not in danger"); f.alarm = false; c.alarm(false); w.sky.clock = 0.4
	# rays, and games
	var q := c.place(0); ok(f.bodies(q).size() > 0 and f.bodies(q + Vector3(5000, 0, 0)).is_empty(), "rays meet those who are near"); var g: Feature = w.feature("games"); g.now = {id = "hide", phase = "run", left = 60.0, spot = Vector2(q.x, q.z), seeker = 1, who = {}}; for i in 12: f.step(0.1)
	ok(f.bodies(q).is_empty() and c.around(q, 40.0).w == 0.0, "nobody stands where people hide"); g.now = {}; for i in 12: f.step(0.1)
	ok(f.bodies(q).size() > 0, "they come back"); g.now = {id = "race", phase = "run", left = 60.0, spot = Vector2.ZERO, seeker = 0, who = {}}; f.step(0.1); ok(f._race.size() > 60, "the way of a race is free"); g.now = {}; f.step(0.1); ok(f._race.is_empty(), "until it is over"); Settings.v.pilgrims = was; Settings.v.shadow_dist = far; leave(w)

# ---------------------------------------------------------------- the scarlet cord
## A world with a post on each of these tiles, tied one after the other, in which nothing moves by itself: [world, you, the feature, its rules].
func cords_(l: Array) -> Array:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c: Cords = s.parts.cords
	for t: Vector2i in l: s.players[1].pos = s.terrain.at(Vector2(t) * 2.0 + Vector2(1, 4)); Net.send("build", ["cord", t, 0]); ok(s.fac.at(t) != null, "a post at %s" % t)
	c.sync(); c.ties.clear(); for i in l.size() - 1: c.ties[Cords.key(l[i], l[i + 1])] = true
	c._tell(); await frames(3); for count: Node in [w, w.player, w.ents, Net]: count.set_process(false)
	w.figs.set_process(false); var f = w.feature("cords"); ok(f.lines.size() == l.size() - 1, "the cords: %d" % f.lines.size()); return [w, w.player, f, c]
## You beneath a cord, looking along it.
func under_(w: World, p: Player, a: Vector2i, b: Vector2i, u: float) -> void:
	var x := Vector2(a) * 2.0 + Vector2.ONE; var y := Vector2(b) * 2.0 + Vector2.ONE; p.unbind(); p.pos = w.terrain.at(x.lerp(y, u)); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = atan2(-(y - x).x, -(y - x).y); p.body_yaw = p.yaw; p.pitch = 0.0
const LINE: Array[Vector2i] = [Vector2i(18, 24), Vector2i(38, 24), Vector2i(38, 42)]
func test_cord_ride() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; ok(Cords.HANG == Figures.HANG, "the rules know the same number"); var go := func(sec: float, dt := 1.0 / 60.0) -> void: for i in roundi(sec / dt): p.tick(dt); f.step(dt)
	under_(w, p, LINE[0], LINE[1], 0.3); go.call(0.05); ok(p.target.get("use", "") == "cord_hold" and p.target.text == "Take hold", "under a cord: %s" % [p.target]); var from := p.pos; p.command("use"); ok(p.bound and p.manner == Figures.HANG and p.guide.is_valid() and f.busy(), "it takes hold at once"); p.tick(1.0 / 60.0); ok(p.pos.distance_to(from) < 0.5, "and is drawn up, not thrown: %.2f" % p.pos.distance_to(from))
	go.call(0.6); var c: Vector3 = f.near(p.pos + Vector3.UP * 1.2)[2]; ok(absf(c.y - p.pos.y - Data.CORD.hang) < 0.1 + f._legs and p.anim & 31 == Figures.HANG, "hangs below it: %.2f" % (c.y - p.pos.y)); ok(p.vel.x > 11.0 and p.ground_speed > 11.0 and absf(p.vel.z) < 0.5, "goes the way it looks: %s" % p.vel); go.call(0.5); ok(absf(p.ground_speed - 14.0) < 1.5, "at 14 m/s: %.1f" % p.ground_speed)
	# over the post onto the next one, looking there
	p.yaw = atan2(0.0, -1.0); var worst := 0.0; var bend := 0.0; var was := p.pos; var post := Vector2(LINE[1]) * 2.0 + Vector2.ONE; var close := INF
	for i in 150: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); worst = maxf(worst, p.pos.distance_to(was)); bend = maxf(bend, absf(p.pos.y - was.y)); was = p.pos; close = minf(close, Vector2(p.pos.x, p.pos.z).distance_to(post)); if p.pos.z > post.y + 12.0: break
	ok(f._key == Cords.key(LINE[1], LINE[2]) and p.vel.z > 11.0, "it goes over to the other cord: %s" % p.vel); ok(worst < 0.5 and bend < 0.12, "without a jump: %.2f, %.2f up or down" % [worst, bend]); ok(close > 0.3, "and round the post: %.2f" % close)
	# letting go keeps it all
	var v := p.vel; p.command("jump"); ok(not p.bound and p.manner == 0 and not p.guide.is_valid() and not f.busy(), "a leap ends it"); ok(Vector2(p.vel.x - v.x, p.vel.z - v.z).length() < 0.01 and is_equal_approx(p.vel.y, maxf(v.y, 0.0) + Data.CORD.leap) and not p.grounded, "with all the speed: %s, %s" % [v, p.vel]); p.tick(1.0 / 60.0); f.step(1.0 / 60.0); ok(p.target.get("use", "") != "cord_hold", "nor is it offered in the same breath")
	go.call(0.3); ok(p.target.get("use", "") == "cord_hold" or p.grounded, "but soon, also in the air"); go.call(2.0)
	# at the last post, or with nothing ahead, one flies on
	under_(w, p, LINE[1], LINE[2], 0.7); f.hold(Cords.key(LINE[1], LINE[2]), 0.7 if LINE[1] < LINE[2] else 0.3); for i in 200: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if not p.bound: break
	ok(not p.bound and p.vel.z > 11.0 and absf(p.pos.z - LINE[2].y * 2.0 - 1.0) < 1.0, "at the end it lets go with its speed: %s at %s" % [p.vel, p.pos]); go.call(2.0)
	# who takes hold at the last post looking out
	under_(w, p, LINE[2], LINE[1], 0.02); p.yaw += PI; f._free = 0.0; go.call(0.02); f.hold(Cords.key(LINE[1], LINE[2]), 0.98); go.call(0.3); ok(p.bound and p.vel.z < -5.0, "goes back along it: %s" % p.vel)
	# pulling back turns one round
	var z := p.vel.z; p.yaw = PI; key_(KEY_W, true); await frames(1); go.call(0.2); ok(p.bound and p.vel.z < 0.0 and p.vel.z > z + 3.0, "against the way it brakes: %s" % p.vel); go.call(0.5); ok(p.bound and p.vel.z > 4.0, "and turns: %s" % p.vel); key_(KEY_W, false); await frames(1); f.let_go(true)
	Net.set_process(true); leave(w)
## What ends it: the cord is gone, a fall, a blow, something in the way.
func test_cord_ends() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var rules: Cords = h[3]; var go := func(sec: float) -> void: for i in roundi(sec * 60.0): p.tick(1.0 / 60.0); f.step(1.0 / 60.0)
	var k := Cords.key(LINE[0], LINE[1]); var up := func() -> void: under_(w, p, LINE[0], LINE[1], 0.2); f.hold(k, 0.2); go.call(0.5)
	up.call(); ok(p.bound, "rides"); var v := p.vel; w._on("cords", Cords.flat({Cords.key(LINE[1], LINE[2]): true})); f.step(0.0); p.tick(1.0 / 60.0); ok(not p.bound and p.manner == 0 and p.vel.x > 10.0 and absf(p.vel.y - v.y) < 1.0, "the cord is gone, the speed is not: %s" % p.vel); go.call(1.5); w._on("cords", Cords.flat(rules.ties)); f.step(0.0)
	up.call(); p.fling(Vector3(0, 6, 9)); go.call(0.1); ok(f._key == Vector4i.ZERO and p.tumbling and p.bound, "whoever is thrown falls off"); go.call(3.0); ok(not p.tumbling and not p.bound, "and lands")
	up.call(); p.fall(); go.call(0.1); ok(f._key == Vector4i.ZERO and not p.guide.is_valid() and p.dead, "whoever falls lets go"); p.dead = false
	up.call(); p.be_held(0, 0, p.pos); p.on = 0; p.unbind(); go.call(0.1); ok(not f.busy(), "whoever is taken somewhere else too")
	# a post that is taken down
	up.call(); w.gone(w.fac.at(LINE[1]).id, true); f.step(0.0); p.tick(1.0 / 60.0); ok(not p.bound and f.lines.is_empty(), "the post is gone"); w.placed([Net.sim.fac.at(LINE[1]).id, "cord", LINE[1], 0, 80.0, "", ""], false); f.step(0.0); go.call(2.0)
	# full hands
	under_(w, p, LINE[0], LINE[1], 0.5); go.call(0.05); ok(p.target.get("use", "") == "cord_hold", "with empty hands"); p.armful = 7; f.hold(k, 0.5); ok(not p.bound and f.aim(p.cam.global_position, p.fwd()).is_empty(), "not with full ones"); p.armful = 0; p.extra = 3; ok(f.aim(p.cam.global_position, p.fwd()).is_empty(), "nor with a load"); p.extra = 0
	# from the water
	p.swims = true; ok(f.aim(p.cam.global_position, p.fwd()).get("use", "") == "cord_hold", "but out of the water"); f.hold(k, 0.5); ok(p.bound, "it takes you"); go.call(0.3); ok(p.bound, "and you ride"); p.command("use"); ok(not p.bound, "the use key lets go as well"); ok(not p.swims, "and out of the water nobody swims")
	# a machine in the way: over a low one with the legs drawn up, before a high one one drops
	var low := Vector2i(28, 24); w.placed([900001, "port", low, 0, 80.0, "", ""], false); up.call(); var clear := true; var over := false
	for i in 90: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if Factory.tile(p.pos) == low: over = true; clear = clear and p.pos.y >= w.fac.at(low).data.xf.origin.y + Data.TOP.port
	ok(over and clear and p.bound, "over a wellhouse: %s %s %s" % [over, clear, p.bound]); f.let_go(false); w.gone(900001, false, true); w.placed([900002, "silo", Vector2i(27, 23), 0, 500.0, "", ""], false); up.call(); var inside := false
	for i in 120: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); var b: Factory.B = w.fac.at(Factory.tile(p.pos)); inside = inside or b != null and b.type == "silo" and p.pos.y < b.data.xf.origin.y + 5.5 and w.solid.caught(p.pos, Solid.STEP)
	ok(not p.bound and not inside and p.pos.x < 54.6, "a granary stops you, and you are not in it: %s" % p.pos); under_(w, p, LINE[0], LINE[1], 0.52); p.grounded = false; ok(f.near(p.pos + Vector3.UP * 1.2).is_empty() or f.near(p.pos + Vector3.UP * 1.2)[1] < 0.42, "nor can one take hold there"); Net.set_process(true); leave(w)
## The same ride however many pictures there are, and however fast one comes.
func test_cord_smooth() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[0], LINE[1]); var got := []
	for fps: float in [30.0, 60.0, 144.0, 240.0]:
		under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(21, 0, 0); f.hold(k, 0.1); var left := 1.4
		while left > 0.0001: var dt := minf(left, 1.0 / fps); left -= dt; f._glide(dt); if not p.bound: break
		got.append([p.pos, p.vel]); ok(p.bound, "still on it at %d" % fps); f.let_go(false)
	for i in 3: ok((got[i][0] as Vector3).distance_to(got[3][0]) < 0.6 and (got[i][1] as Vector3).distance_to(got[3][1]) < 0.5, "as at 240: %s, %s" % [got[i], got[3]])
	ok(got[3][0].x > 37.0 + 4.0 + 25.0, "who comes fast stays fast: %s" % [got[3]])
	# 60 m/s over a post
	under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(60, 0, 0); f.hold(k, 0.1); p.yaw = PI; for i in 40: f._glide(1.0 / 30.0); if not p.bound: break
	ok(not p.bound and p.vel.length() > 45.0 and p.vel.z > 45.0, "60 m/s, round a corner and off its end: %s" % p.vel); Net.set_process(true); leave(w)
## With the key ahead held, and the one for jumping: off the end of a ride, letting go anywhere near a post and falling past one, nobody climbs onto the thin air above it.
func test_cord_posts() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[1], LINE[2]); var end := Vector2(LINE[2]) * 2.0 + Vector2.ONE; var over := []; key_(KEY_W, true); key_(KEY_SPACE, true); Input.flush_buffered_events(); ok(p.wish().length() > 0.9, "the keys are down")
	for i in 12:
		under_(w, p, LINE[1], LINE[2], 0.6); f.hold(k, 0.6 if LINE[1] < LINE[2] else 0.4)
		for j in 260:
			p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if p._over: over.append(["ride", i, p.pos]); break
			if p.bound and i and p.pos.z > end.y - i * 0.4: f.let_go(i % 2 == 0)
			if not p.bound and p.pos.z > end.y + 3.0: break
	for i in 60:   # past it, falling
		var d := Vector2.from_angle(i * 0.7); under_(w, p, LINE[1], LINE[2], 0.6); var c := end - d * (0.6 + i % 3 * 0.3); p.pos = Vector3(c.x, w.terrain.height(end.x, end.y) + 1.6 + i % 10 * 0.25, c.y); p.vel = Vector3(d.x * 3.0, -2.0, d.y * 3.0); p.grounded = false; p.yaw = atan2(-d.x, -d.y)
		for j in 30: p.tick(1.0 / 60.0); if p._over: over.append(["fall", i, p.pos]); break
	key_(KEY_W, false); key_(KEY_SPACE, false); ok(over.is_empty(), "there is nothing to stand on: %d, %s" % [over.size(), over.slice(0, 5)]); Net.set_process(true); leave(w)
## At 60 m/s and few pictures a second a wall across the cord stops whoever hangs on it as at 14. A horn that was about to be planted is forgotten.
func test_cord_wall() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[0], LINE[1]); var t := LINE[0] + Vector2i(12, 0); w.fac.add("panel", t, 0); w.fac.add("floor", t, 0); var through := []
	for fast: float in [14.0, 33.0, 60.0]: for fps: float in [12.0, 20.0, 30.0, 60.0]: for i in 6:
		under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(fast, 0, 0); f.hold(k, 0.1 + i * 0.004)
		for j in 200: f._glide(1.0 / fps); if not p.bound or p.pos.x > t.x * 2.0 + 4.0: break
		if p.pos.x > t.x * 2.0: through.append([fast, fps, i, p.pos.x - t.x * 2.0])
		f.let_go(false)
	ok(through.is_empty(), "nobody through a wall: %d, %s" % [through.size(), through.slice(0, 6)])
	under_(w, p, LINE[0], LINE[1], 0.1); p._stake = Vector2i(20, 25); p.kneel_t = 0.9; p._due = 0.3; p.do_t = 0.4; p.dodge_t = 0.3; f.hold(k, 0.1); ok(p._stake.x == 9999 and p.kneel_t == 0.0 and p._due < 0.0 and p.do_t == 0.0 and p.dodge_t == 0.0, "the hands are full"); f.let_go(false); Net.set_process(true); leave(w)
## Up and down a slope.
func test_cord_slope() -> void:
	var w := world(true); await frames(2); var t := w.terrain; var pair := []
	for i in 6000:
		var a := Vector2i(Vector2.from_angle(i * 2.4) * (50.0 + i * 0.03)); var b := a + Vector2i(Vector2.from_angle(i * 0.7) * 24.0); if w.fac.can_place("cord", a) != "" or w.fac.can_place("cord", b) != "": continue
		var x := Cords.ring(w.fac, a); var y := Cords.ring(w.fac, b); if y.y - x.y < 7.0 or Cords.bars(t, x, y) != "": continue
		pair = [a, b]; break
	ok(pair.size() == 2, "a slope"); if pair.is_empty(): leave(w); return
	leave(w); var h: Array = await cords_(pair); w = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(pair[0], pair[1]); var at := func(q: float) -> float: return q if Vector2i(k.x, k.y) == pair[0] else 1.0 - q
	under_(w, p, pair[0], pair[1], 0.1); f.hold(k, at.call(0.1)); for i in 90: if p.bound: f._glide(1.0 / 60.0)
	var up := p.vel.length(); ok(p.vel.y > 0.5 and up >= 7.9 and up < 13.9, "slower uphill, never too slow: %.1f" % up); if p.bound: f.let_go(false)
	under_(w, p, pair[1], pair[0], 0.1); f.hold(k, at.call(0.9)); for i in 90: if p.bound: f._glide(1.0 / 60.0)
	ok(p.vel.y < 0.0 and p.vel.length() > 15.0, "faster downhill: %.1f" % p.vel.length()); Net.set_process(true); leave(w)
## Tying by hand, and what a guest sees of it before the host has said a word.
func test_cord_tie() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var rules: Cords = h[3]; var s := Net.sim; var tile := func(t: Vector2i) -> void: var q := w.terrain.at(Vector2(t) * 2.0 + Vector2(1.0, 3.2)); p.pos = q; s.players[1].pos = q; p.vel = Vector3.ZERO; p.grounded = true; p.yaw = 0.0; p.pitch = -0.35; for i in 4: p.tick(1.0 / 60.0); f.step(1.0 / 60.0)
	p._in = 1.0; tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_from" and p.target.text == "Tie a cord", "at the foot of a post: %s" % [p.target]); p.command("use"); ok(f.busy() and f.hint() != "", "a cord in the hand"); f.step(0.0); ok(f._dream.multimesh.visible_instance_count == 1, "it is seen")
	tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_end", "at the same one it can be left"); tile.call(LINE[2]); ok(p.target.get("use", "") == "cord_tie", "at another it can be tied: %s" % [p.target]); p.command("use"); f.step(0.0); ok(rules.ties.size() == 3 and f.lines.size() == 3 and not f.busy(), "and is")
	tile.call(LINE[2]); p.command("use"); ok(f.busy(), "from the other end"); tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_untie", "the same way it comes off: %s" % [p.target]); p.command("use"); f.step(0.0); ok(rules.ties.size() == 2 and f.lines.size() == 2, "untied")
	tile.call(LINE[0]); p.command("use"); ok(f.busy(), "again"); p._press(); ok(not f.busy(), "a click lets it lie"); p._release()
	# a guest: seen at once, taken back when the host says no
	Net.sim = null; f._want(Cords.key(LINE[0], LINE[2]), true); f.step(0.0); ok(f.lines.size() == 3, "seen before it is true"); w.my_stat()[7] = Net.sent; f.state({}); for i in 40: f.step(1.0 / 60.0)
	ok(f.lines.size() == 2 and f._wish.is_empty(), "and gone when the host has done nothing about it"); f._want(Cords.key(LINE[0], LINE[1]), false); f.step(0.0); ok(f.lines.size() == 1, "the same for one that is untied"); f._wish.clear(); f._due = true; f.step(0.0)
	w.placed([Guess.TEMP + 5, "cord", Vector2i(28, 34), 0, 80.0, "", ""], false); f.step(0.0); ok(f.lines.size() == 3, "a post of yours is tied at once"); w.gone(Guess.TEMP + 5, false, true); f.step(0.0); ok(f.lines.size() == 2, "and goes with its cord"); Net.sim = s
	# the ghost says to which
	f._wish.clear(); p.pos = w.terrain.at(Vector2(57, 74)); p.build = "cord"; p.why = ""; p.path = [[Vector2i(28, 34), 0]]; f._dreams(); ok(f._dream.multimesh.visible_instance_count == 1, "a ghost cord"); p.path = [[Vector2i(-200, 34), 0]]; f._dreams(); ok(f._dream.multimesh.visible_instance_count == 0, "none where there is nobody to tie to"); p.build = ""
	# nobody walks through it
	var c := Vector2(LINE[0]) * 2.0 + Vector2.ONE; ok(f.round(c + Vector2(0.1, 0), 0.3).distance_to(c) > 0.45 and f.round(c + Vector2(0.9, 0), 0.3) == c + Vector2(0.9, 0), "round the stem"); Net.set_process(true); leave(w)
# ---------------------------------------------------------------- buildings are solid where their models are
## A world for bodies alone.
func shapes_() -> World: var w := world(true); w.player.control = false; await frames(1); return w
## A level or a sloping place for a building of so many tiles, with nothing near.
func site_(w: World, count: int, steep := false) -> Vector2i:
	for r in range(20, 90): for a in 24:
		var t := Vector2i(Vector2.from_angle(a * TAU / 24.0) * r * 1.5); var h := []; var clear := true
		for y in range(-3, count + 4, 2): for x in range(-3, count + 4, 2): var q := (Vector2(t) + Vector2(x, y)) * 2.0; h.append(w.terrain.height(q.x, q.y)); clear = clear and w.garden.nat.round(q, 0.9) == q and w.fac.at(t + Vector2i(x, y)) == null
		var by: float = h.max() - h.min(); if clear and (by > 1.5 and by < 4.0 if steep else by < 0.5): return t
	ok(false, "no place %d wide, steep: %s" % [count, steep]); return Vector2i.ZERO
var _id := 1 << 21
func stand_(w: World, type: String, at: Vector2i, rot := 0) -> Factory.B: _id += 1; w.placed([_id, type, at, rot, 1.0, "", ""], false); return w.fac.all[_id]
## One picture of a body on foot that wants to go that way, as Player._physics has it. -> does it stand?
func pace_(w: World, way: Vector3, jump := false, dt := 0.05) -> bool:
	var p := w.player; w.ents.now += dt; if p.grounded and jump: p.vel.y = 6.8; p.grounded = false
	p.vel = Vector3(way.x, p.vel.y - Player.G * dt, way.z); p._slide(way * dt); var step := p._rise(p.vel.y * dt); var f: float = p.surface(p.pos, step)[0]
	p.grounded = p.pos.y <= f or p.grounded and p.pos.y - f < 0.45 and p.vel.y <= 0.0; if p.grounded: p.pos.y = f; p.vel.y = 0.0
	return p.grounded
func put_(w: World, at: Vector3) -> void: var p := w.player; p.pos = at; p.vel = Vector3.ZERO; p.grounded = false; p.feet.loose = 0; p.feet._ask = -1e9
func free_(w: World) -> bool: return w.fac.at(Factory.tile(w.player.pos)) == null
## Somebody who wants away from a place, and tries another way where they get no further. -> how many pictures it took, -1: they are stuck
func away_(w: World, mid: Vector3, rng: RandomNumberGenerator, most := 600) -> int:
	var p := w.player; var d := (p.pos - mid) * Vector3(1, 0, 1); d = d.normalized() if d.length() > 0.1 else Vector3.RIGHT; var was := p.pos; var left := 8
	for i in most:
		if free_(w): return i
		pace_(w, d * Player.WALK, left == 3); left -= 1; if left > 0: continue
		if Vector2(p.pos.x - was.x, p.pos.z - was.z).length() < 0.5: d = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		was = p.pos; left = 8
	return -1

func test_solid_shapes() -> void:
	var w := await shapes_(); var none := []; var site := site_(w, 6)
	for k: String in Solid.kinds():
		for r in 4:
			@warning_ignore("integer_division")
			var b := stand_(w, k, site, r); var top := 0.0; for i in 36: top = maxf(top, w.solid.ground(Vector3(site.x * 2.0 + b.size * (i % 6 + 0.5) / 3.0, 90, site.y * 2.0 + b.size * (i / 6 + 0.5) / 3.0), 0.0).x)
			if not b.data.get("firm", false) or top < b.data.xf.origin.y + 0.2: none.append([k, r, top])
			w.gone(b.id, false)
	ok(none.is_empty(), "every kind has a shape, and it stands where it is seen: %s" % [none]); var p := w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)
	ok(w.solid.ground(p, 0.55) == Vector2(-INF, 0.0), "gone with the building"); leave(w)
## Whoever runs or hops against a building from anywhere is stopped by it. Nothing lets them into something solid, and nothing lets go of them but a place without a way out.
func test_solid_fast() -> void:
	var w := await shapes_(); var bad := []; var p := w.player; var hits := 0; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for steep in [false, true]:
		var site := site_(w, 6, steep)
		for k: String in Solid.kinds(): for fast: float in [Player.RUN, 22.0, 60.0]:
			var b := stand_(w, k, site, rng.randi() % 4); var mid := w.terrain.at(b.center())
			for i in 24:
				var d := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU); var at := mid - d * (b.size + 4.0) + d.cross(Vector3.UP) * rng.randf_range(-0.9, 0.9) * b.size; put_(w, w.terrain.at(Vector2(at.x, at.z))); var hit := false
				for j in 24:
					var was := p.pos; var shut: bool = w.solid.pent(was, p._low_at(was), Solid.HOP); pace_(w, d * fast, j % 8 == 7); hit = hit or Vector2(p.pos.x - was.x, p.pos.z - was.z).length() < fast * 0.025
					if w.solid.caught(p.pos, Solid.STEP) and p.feet.loose == 0 or p.feet.loose and not shut: bad.append([k, steep, fast, was - mid, p.pos - mid])
					if p.feet.loose or not bad.is_empty() and bad[-1][4] == p.pos - mid: break
				hits += int(hit)
			w.gone(b.id, false)
	ok(bad.is_empty(), "never into something solid: %d, %s" % [bad.size(), bad.slice(0, 10)]); ok(hits > 1000, "and most of them were in the way: %d" % hits); leave(w)
## Whoever comes down anywhere on or in a building gets away from it on foot.
func test_solid_free() -> void:
	var w := await shapes_(); var stuck := []; var rng := RandomNumberGenerator.new(); var count := 0; var slow := [0, ""]
	for steep in [false, true]:
		var site := site_(w, 6, steep)
		for k: String in Solid.kinds(): for r in 4:
			rng.seed = hash([k, r, steep])   # its own luck, so that a new building changes nothing for the others
			var b := stand_(w, k, site, r); var s: int = b.size; var m := mini(s * 2, 5); var mid := w.terrain.at(b.center())
			for i in m * m:
				@warning_ignore("integer_division")
				var at := Vector2(site) * 2.0 + Vector2(i % m + rng.randf(), i / m + rng.randf()) * 2.0 * s / m; put_(w, w.terrain.at(at) + Vector3.UP * (40.0 if i & 1 else 0.0)); var from := w.player.pos; count += 1; var t := away_(w, mid, rng)
				if t < 0: stuck.append([k, r, steep, from - mid, w.player.pos - mid])
				elif t > slow[0]: slow = [t, k]
			w.gone(b.id, false)
	ok(stuck.is_empty(), "nobody is stuck: %d of %d, %s" % [stuck.size(), count, stuck.slice(0, 12)]); ok(slow[0] < 200, "and nobody searches for long: %s" % [slow]); leave(w)
## A machine that somebody builds where you stand lets you go, whichever way you walk, and also among others.
func test_solid_onto() -> void:
	var w := await shapes_(); var bad := []; var site := site_(w, 6); var p := w.player; var caught := 0; var rng := RandomNumberGenerator.new(); rng.seed = 9
	for k: String in Solid.kinds():
		for i in 8:
			var s: int = Data.BUILDINGS[k].size; var at := Vector2(site) * 2.0 + Vector2.ONE * s; put_(w, w.terrain.at(at)); for j in 3: pace_(w, Vector3.ZERO)
			var b := stand_(w, k, site); var in_: bool = w.solid.caught(p.pos, 0.55); caught += int(in_); var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * Player.WALK; var count := 0; while not free_(w) and count < 120: pace_(w, way, count % 12 == 11); count += 1
			if count == 120 and (in_ or away_(w, w.terrain.at(at), rng) < 0): bad.append([k, i, p.pos - w.terrain.at(at)])   # who stands under it may meet a column, but finds a way
			w.gone(b.id, false)
	@warning_ignore("integer_division")
	ok(bad.is_empty() and caught > 150, "out on every side: %s, %d in something solid" % [bad.slice(0, 12), caught]); var l := []; for i in 9: l.append(stand_(w, "crate", site + Vector2i(i % 3, i / 3) * 2))
	for i in 8:
		put_(w, w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)); var count := 0; while not free_(w) and count < 120: pace_(w, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * Player.WALK); count += 1
		ok(count < 120, "out of the middle of nine crates, %d" % i)
	ok(p.feet.loose == 1, "still loose on the last step"); pace_(w, Vector3.ZERO); ok(p.feet.loose == 0, "and solid again on free ground"); leave(w)
## Between round buildings, where nothing is solid and nothing leads out.
func test_solid_pockets() -> void:
	var w := await shapes_(); var site := site_(w, 6); var rng := RandomNumberGenerator.new(); rng.seed = 3; var mid := w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)
	for k: String in ["silo", "barracks", "refinery", "assembler", "shack"]:
		@warning_ignore("integer_division")
		var l := []; for i in 4: l.append(stand_(w, k, site + Vector2i(i % 2, i / 2) * 3, i))
		put_(w, mid); ok(not w.solid.caught(mid, 0.55), "there is room between four of %s" % k); var t := away_(w, mid + Vector3(0.3, 0, 0.1), rng); ok(t >= 0 and t < 200, "%s: out after %d" % [k, t]); for b: Factory.B in l: w.gone(b.id, false)
	var pen := stand_(w, "worm_pen", site)
	for i in 6: put_(w, mid + Vector3(3, 0, 0).rotated(Vector3.UP, i)); var t := away_(w, mid, rng); ok(t >= 0 and t < 200, "out of the basket after %d" % t)
	put_(w, mid + Vector3(9, 0, 0)); for i in 60: pace_(w, Vector3.LEFT * Player.WALK)
	ok(w.player.pos.x > mid.x + 4.5 and w.player.feet.loose == 0, "but not into it: %.1f" % (w.player.pos.x - mid.x)); w.gone(pen.id, false); leave(w)
## From high up onto the roof, never through it, in pictures however long.
func test_solid_falls() -> void:
	var w := await shapes_(); var site := site_(w, 6); var bad := []; var p := w.player
	for k: String in Solid.kinds():
		var b := stand_(w, k, site); var s: int = b.size
		for i in 9: for dt: float in [0.016, 0.1]:
			@warning_ignore("integer_division")
			var at := Vector2(site) * 2.0 + Vector2(0.5 + i % 3, 0.5 + i / 3) * 2.0 * s / 3.0; var low := w.terrain.at(at); var top: float = maxf(w.solid.ground(low + Vector3.UP * 90.0, 0.0).x, low.y); put_(w, low + Vector3.UP * 60.0); p.vel.y = -30.0
			var count := 0; while not pace_(w, Vector3.ZERO, false, dt) and count < 400: count += 1
			var least := top; for j in 8: least = minf(least, maxf(w.solid.ground(low + Vector3(0.4, 90, 0).rotated(Vector3.UP, j * TAU / 8.0), 0.0).x, low.y))   # beside an edge one slips off
			if p.pos.y < least - 0.02 - absf(w.terrain.height(p.pos.x, p.pos.z) - low.y) or p.pos.y > top + 0.02: bad.append([k, i, dt, p.pos.y - low.y, top - low.y])
		w.gone(b.id, false)
	ok(bad.is_empty(), "%d fell through or stayed in the air: %s" % [bad.size(), bad.slice(0, 12)]); leave(w)
## Wherever one can stand under something, one also gets out again, and a jump ends at what is over the head.
func test_solid_under() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var under := {}; var bad := []; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k: String in Solid.kinds():
		var b := stand_(w, k, site); var s: int = b.size; var mid := w.terrain.at(b.center())
		for z in s * 4: for x in s * 4:
			var at := w.terrain.at(Vector2(site) * 2.0 + Vector2(x + 0.5, z + 0.5) * 0.5); var g: Array = p.surface(at); if g.size() > 2: continue
			at.y = g[0]; var h: float = w.solid.head(at); if h == INF or w.solid.pent(at, at.y, 1.05): continue
			if h - at.y < Player.G * 0.17: under[k] = under.get(k, 0) + 1
			put_(w, at); pace_(w, Vector3.ZERO); var hit := 9.0; for i in 30: pace_(w, Vector3.ZERO, i == 0); hit = minf(hit, w.solid.head(p.pos) - p.pos.y - Solid.TALL)
			if hit < -0.01: bad.append([k, hit, h - at.y])
			if p.feet.loose == 0 and away_(w, mid, rng) < 0: bad.append([k, "in there", at - mid])
		w.gone(b.id, false)
	ok(bad.is_empty(), "heads and ways out: %s" % [bad.slice(0, 12)]); ok(under.has_all(["stop", "pad", "assembler"]), "one walks in under these: %s" % under); leave(w)
## Furniture stands along the walls of a room, and what is round pushes: never through the wall.
func test_solid_rooms() -> void:
	var w := await shapes_(); var site := site_(w, 6) + Vector2i.ONE; var p := w.player; var rng := RandomNumberGenerator.new(); rng.seed = 11; var bad := []; var area := Rect2(Vector2(site) * 2.0, Vector2.ONE * 8.0)
	for i in 4: stand_(w, "panel", site + Vector2i(0, i), 0); stand_(w, "panel", site + Vector2i(4, i), 0); stand_(w, "panel", site + Vector2i(i, 0), 1); stand_(w, "panel", site + Vector2i(i, 4), 1)
	for k: String in Solid.kinds():
		var s: int = Data.BUILDINGS[k].size; if s > 3: continue
		for r in 4:
			@warning_ignore("integer_division")
			var b := stand_(w, k, site + Vector2i(r % 2, r / 2) * (4 - s), r); var from := site + Vector2i(3 - 3 * (r % 2), 3 - 3 * (r / 2)); put_(w, w.terrain.at((Vector2(from) + Vector2.ONE * 0.5) * 2.0)); var d := Vector3.ZERO
			for i in 400:
				if i % 10 == 0: d = (w.terrain.at(b.center()) - p.pos).normalized().rotated(Vector3.UP, rng.randf_range(-1.6, 1.6)) * Player.RUN
				pace_(w, d, i % 30 == 5); if not area.grow(-0.2).has_point(Vector2(p.pos.x, p.pos.z)): bad.append([k, r, i, p.pos - w.terrain.at(area.get_center())]); break
			w.gone(b.id, false)
	ok(bad.is_empty(), "nobody through the wall: %s" % [bad.slice(0, 12)])
	# nothing but furniture between four walls, and no door
	var t := site + Vector2i(1, 1); for l in [[t, 0], [t + Vector2i(1, 0), 0], [t, 1], [t + Vector2i(0, 1), 1]]: stand_(w, "panel", l[0], l[1])
	var bed := stand_(w, "crate" if Data.BUILDINGS.crate.size == 1 else "port", t); put_(w, w.terrain.at(bed.center())); var count := 0; while Factory.tile(p.pos) == t and count < 200: pace_(w, Vector3(Player.WALK, 0, 0.3)); count += 1
	ok(count < 200, "walled in with it: out after %d" % count); leave(w)
## What the eye sees is what stops you: the Tower of Babel from its four sides, and close by the trade mast.
func test_solid_true() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var b := stand_(w, "seller", site); var mid := w.terrain.at(b.center())
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5); put_(w, mid + d * 8.0); var least := 9.0; for j in 80: pace_(w, d * -Player.RUN, j % 20 == 10); least = minf(least, Vector2(p.pos.x - mid.x, p.pos.z - mid.z).length())
		ok(least > 2.6 and least < 4.3, "outside the tower and close to it: %.2f" % least)
	w.gone(b.id, false); b = stand_(w, "mast", site); mid = w.terrain.at(b.center())
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5); var side := d.cross(Vector3.UP); put_(w, mid - d * 3.0 + side * 0.8); var off := 0.0; for j in 40: pace_(w, d * Player.WALK, false, 0.033); off = maxf(off, absf((p.pos - mid).dot(side) - 0.8))
		ok(off < 0.05 and (p.pos - mid).dot(d) > 2.5, "past the mast, %.2f aside, %.1f on" % [off, (p.pos - mid).dot(d)])
	put_(w, mid + Vector3(3, 0, 0)); for j in 60: pace_(w, Vector3.LEFT * Player.WALK)
	ok(p.pos.x > mid.x + 0.3, "not through its pole: %.2f" % (p.pos.x - mid.x)); w.gone(b.id, false)
	# the camera
	b = stand_(w, "silo", site); mid = w.terrain.at(b.center()); var eye := mid + Vector3(6, 1.6, 0); ok(p._room(eye, Vector3.LEFT, 0.4) < 9 and p._room(eye, Vector3.LEFT, 0.4) > 3, "the camera stops at a granary: %d" % p._room(eye, Vector3.LEFT, 0.4)); ok(p._room(eye + Vector3.UP * 9.0, Vector3.LEFT, 0.4) == 12, "and goes over it"); leave(w)
## From behind the camera stays as far off as it was set, whatever stands between, unless one always wants to see oneself. It never stands in anything.
func test_camera_past_things() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var was: bool = Settings.v.seen; var b := stand_(w, "silo", site + Vector2i(2, 2)); var mid := w.terrain.at(b.center())
	var eye := mid + Vector3(-5, 1.6, 0); var back := Vector3.RIGHT; var wide := 0.0; var near := INF
	for d: float in [3.0, 4.4, 5.5, 7.0, 9.0, 12.0]:
		var at := p._farthest(eye, back, d); var q := eye + back * at; near = minf(near, at); wide = maxf(wide, at)
		ok(at <= d and at > 2.0 and not p.solid.fills(q, 0.25) and p.surface(q, 0.0)[0] + 0.3 < q.y, "%.1f m asked, %.2f m, not in anything" % [d, at])
	ok(p._farthest(eye, back, 12.0) == 12.0 and p._stand_off(eye, back, 12.0, false) == 12.0, "past the granary"); ok(p._stand_off(eye, back, 12.0, true) < 5.0, "and before it for who always wants to see themselves")
	ok(p._farthest(eye, Vector3.DOWN, 12.0) < 1.6, "not in the ground")
	p.puppet = false; p.control = false; p.camera_owned = true; p.first_person = false; p._in = 0.0; Settings.v.cab = false; p.pos = mid + Vector3(-5, 0, 0); p.vel = Vector3.ZERO; p.yaw = PI * 0.5; p.body_yaw = p.yaw; p.pitch = 0.0; p.dist = 12.0
	var off := func() -> float:
		for i in 40: p._camera(0.05)
		return p.cam.global_position.distance_to(p._pivot)
	Settings.v.seen = false; var far: float = off.call(); ok(far > 11.5, "the picture is taken from behind it: %.2f m" % far); var g := p.gaze(); ok(g[0].distance_to(p._pivot) < 0.1, "and one points from beside the head"); ok((g[0] - mid).dot(-back) > 3.0, "so never at the granary behind")
	Settings.v.seen = true; far = off.call(); ok(far < 5.0, "before it: %.2f m" % far); ok(p.gaze()[0] == p.cam.global_position, "and one points from the camera"); Settings.v.seen = was; leave(w)
## Whatever puts somebody down beside or in a building lets them go on: the palm catapult, a seat, a friend's place in bed.
func test_solid_out() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var rng := RandomNumberGenerator.new(); rng.seed = 2
	for r in 4:
		var b := stand_(w, "catapult", site, r); var middle := w.terrain.at(b.center()); p.launch(b); var v := p.vel; for i in 20: pace_(w, Vector3(v.x, 0, v.z), false, 0.02)
		ok((p.pos - middle).dot(BuildView.dirv(r)) > 14.0 and p.pos.y > middle.y + 7.0, "off the catapult, turned %d: %s" % [r, p.pos - middle]); w.gone(b.id, false)
	var bed := stand_(w, "bed", site); put_(w, w.terrain.at(bed.center())); ok(away_(w, p.pos, rng) >= 0, "up from the bed"); w.gone(bed.id, false)
	var l := [stand_(w, "garage", site), stand_(w, "hub", site + Vector2i(6, 0))]; var mid := w.terrain.at(l[0].center()); p.vehicle = 0
	for i in 8:
		p.vpos = l[0].center() + Vector2.from_angle(i * TAU / 8.0) * 7.0; p.vyaw = i * 0.7; var at := p._beside(); ok(p.surface(at).size() < 3, "beside a machine, never in it"); put_(w, at); ok(away_(w, mid, rng) >= 0, "and on from there, %d" % i)
	leave(w)
## The same on the back of the Behemoth.
func test_deck_solid() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	s.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 0)); await frames(2); s.storage.plate = 900; w.st.storage.plate = 900; var tile := Vector2i(3, 3); s.request(1, "deck_build", ["mast", tile, 0]); await frames(2); var b: Factory.B = f.deck.of("mast")[0]; var mid := Deck.place(b); ok(b.data.firm, "it has a shape")
	f.q = Vector3(mid.x + 0.8, Deck.Y, mid.z + 2.5); p.vel = Vector3.ZERO; p.yaw = turn.call(); key_(KEY_W, true); ok(await until.call(func(): return f.q.z < mid.z - 1.5, 3.0) and absf(f.q.x - mid.x - 0.8) < 0.1, "past the pole within its tile: %s" % (f.q - mid))
	f.q = Vector3(mid.x, Deck.Y, mid.z + 2.5); p.vel = Vector3.ZERO; var least := [9.0]; await until.call(func(): least[0] = minf(least[0], Vector2(f.q.x - mid.x, f.q.z - mid.z).length()); return false, 1.2); key_(KEY_W, false); ok(least[0] > 0.25 and least[0] < 1.2, "and not through it: %.2f" % least[0])
	s.request(1, "deck_remove", [b.id]); await frames(2); ok(f.deck.solid.ground(mid - Deck.AT + Vector3.UP * 20.0, 0.0).x == -INF, "gone with it"); leave(w)

# ---------------------------------------------------------------- the console
## One key, down and up, as the window hears it. `letter`: what it writes.
func tap_(k: Key, letter := "", shift := false) -> void:
	for down in [true, false]: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; v.shift_pressed = shift; v.unicode = letter.unicode_at(0) if letter and down else 0; Input.parse_input_event(v)
	Input.flush_buffered_events(); await frames(2)
func words_(t: String) -> void: for l in t: await tap_(KEY_SPACE if l == " " else OS.find_keycode_from_string(l) as Key, l)
func console_() -> void: Con.close(); Con.deaf = false; Con.wipe(); Con.past = []; Con.place = Rect2(); Con._far.clear()
func quiet_() -> void: Con.close(); Con.deaf = true; Con.w = null; Con.wipe(); Con.past = []; Con.place = Rect2(); Pad.on = false
func test_console_key() -> void:
	console_(); await tap_(KEY_QUOTELEFT, "`"); ok(Con.shown() and Con.typing() and Con.view.entry.text == "" and Con.view.entry.is_editing(), "opens in the menu, and does not write itself: \"%s\"" % Con.view.entry.text)
	await tap_(KEY_G, "ĝ"); ok(Con.view.entry.text == "g", "nor its sign on the first letter: \"%s\"" % Con.view.entry.text); await tap_(KEY_E, "ê"); ok(Con.view.entry.text == "gê", "later ones are meant"); await tap_(KEY_QUOTELEFT, "^", true); ok(not Con.shown(), "closes, with Shift too")
	await tap_(KEY_QUOTELEFT); ok(Con.shown() and Con.view.entry.text == "", "empty again"); await tap_(KEY_ESCAPE); ok(not Con.shown(), "Escape closes it")
	Settings.v.console = false; await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "not when it is off"); Con.run("showconsole"); ok(not Con.shown(), "nor by its command"); Con.run("con_enable 1"); ok(Settings.v.console, "until somebody wants it"); Con.run("showconsole"); ok(Con.shown(), "then it does"); Con.run("con_enable 0"); await frames(2); ok(not Con.shown(), "and it goes when it is turned off"); Settings.v.console = true
	for q in ["dedicated", "title"]: Net.set(q, true); await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "not when " + q); Net.set(q, false)
	Con.deaf = true; await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "nor without a picture"); Con.deaf = false; Pad.on = true; Con.open(); ok(Con.shown() and not Pad.on, "the keyboard takes over"); Pad._switch(true); ok(not Con.shown(), "a controller closes it"); quiet_()
func test_console_world() -> void:
	console_(); var w := world(); Con.w = w; await frames(3); var h = w.hud; var p := w.player; Con.close(); h.close(); var free := func() -> bool: return Pad._free
	ok(p.control and not free.call(), "playing"); p.lmb = true; key_(KEY_W, true); await frames(2); ok(p.key("forward"), "walks"); await tap_(KEY_QUOTELEFT); ok(Con.shown() and not p.control and not p.lmb and not p.key("forward") and free.call(), "nothing stays held")
	var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.unicode = 119; e.pressed = true; e.echo = true; Input.parse_input_event(e); await frames(2); ok(Con.view.entry.text == "", "nor does it go on into the line"); key_(KEY_W, false)
	await words_("bt1"); ok(h.win == null and p.weapon == 0 and Con.view.entry.text == "bt1", "no window opens under it: \"%s\"" % Con.view.entry.text); await tap_(KEY_F1); ok(h.root.visible, "nor F1")
	Con.view.text.grab_focus(); await tap_(KEY_M, "m"); ok(h.win == null and Con.view.entry.text == "bt1m", "a letter finds its way back to the line"); p.control = true; Pad.mouse(false); await frames(2); ok(not p.control and free.call(), "whoever sets the player free has to wait"); await tap_(KEY_ESCAPE)
	ok(not Con.shown() and h.win == null and p.control and not free.call(), "Escape opens no menu, and you go on")
	# over a window, which goes while it is up
	await tap_(KEY_B); ok(h.win != null, "build"); Con.open(); await frames(2); Con.close(); ok(h.win != null and not p.control and free.call(), "the window has its state back"); Con.open(); h.close(); await frames(2); ok(not p.control and free.call(), "it closes underneath"); Con.close(); ok(p.control and not free.call(), "then nothing holds you")
	Con.open(); h.open("map"); Con.close(); ok(h.win != null and not p.control and free.call(), "one that came meanwhile has you"); h.close()
	h._chat(true); Con.open(); await words_("a"); ok(h.chat.text == "" and h.chat.visible, "the talk hears nothing"); Con.close(); ok(not p.control and free.call() and h.chat.has_focus() and h.chat.is_editing(), "and goes on after it"); h._chat(false)
	p.dead = true; await tap_(KEY_QUOTELEFT); ok(Con.shown(), "when fallen"); p.dead = false; Con.close(); h._freeze(true); await tap_(KEY_QUOTELEFT); ok(Con.shown(), "while the world stands still"); await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "and closes"); h._freeze(false)
	w._on("vote", ["ui", "Which?", ["One", "Two"], 30.0, true]); w.feature("votes").step(9.0); Con.open(); await words_("1"); ok(w.feature("votes").picked < 0 and Con.view.entry.text == "1", "a digit answers no question"); Con.view.text.grab_focus(); await words_("2"); ok(w.feature("votes").picked < 0, "nor from the log"); Con.close(); w._on("vote_end", ["ui", -2, []])
	w.feature("beasts")._open("hart"); await frames(2); Con.open(); await frames(2); await words_("x"); ok(Con.view.entry.text == "x" and w.feature("beasts").edit.text == "", "a name that is asked for waits: \"%s\"" % Con.view.entry.text); await tap_(KEY_ESCAPE); ok(w.feature("beasts").open_ and not Con.shown() and free.call(), "Escape was for the console"); w.feature("beasts").drop()
	# the world goes, and another one comes
	await frames(2); Con.open(); leave(w); await frames(2); ok(Con.shown() and Con._playing() == false, "the world is gone, the console is not"); Con.run("echo still"); ok(Con.log[-1][0] == "still", "and answers"); w = world(); Con.w = w; await frames(3); ok(Con.shown() and not w.player.control and Pad._free, "over the next one"); Con.close(); ok(w.player.control and not Pad._free, "which is yours when it closes"); Con.w = null; leave(w); Con.open(); Con.close(); ok(Pad._free, "without a world the pointer is free"); quiet_()
## `benchmark` starts a game of its own, so never beside a garden, and brings back what that one wrote.
func test_console_benchmark() -> void:
	console_(); var w := world(); Con.w = w; await frames(2); Con.run("benchmark"); ok(ConCommands._lap == 0 and "Only from the menu" in Con.log[-1][0], "not beside a garden: %s" % [Con.log]); leave(w); await frames(2)
	DirAccess.remove_absolute(ConCommands.LAP); ConCommands._lap = 999999999; ConCommands._landed(); ok(ConCommands._lap == 0 and "before the end" in Con.log[-1][0], "closed too soon")
	_put(ConCommands.LAP, "60 fps"); ConCommands._lap = 999999999; ConCommands._landed(); ok("60 fps" in Con.log[-2][0], "what it found"); DirAccess.remove_absolute(ConCommands.LAP); console_()
func test_console_loading() -> void:
	console_(); var l := Loading.open(get_tree()); await frames(2); await tap_(KEY_QUOTELEFT); ok(Con.shown() and Con.view.layer > l.layer, "over the loading picture"); var w := World.new(); add_child(w); ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var d: Dictionary = Net.sim.welcome(1); d.you = 1; d.pos = Net.sim.players[1].pos; Con.w = w; w.up(d)
	var count := 0; while w.soft: await frames(1); count += 1; if count % 3 == 0: Con.close(); Con.open()
	ok(count > 5 and Con.shown() and not w.player.control and Pad._free, "opened and closed all the while: %d" % count); Con.close(); ok(w.player.control and not Pad._free, "then you play"); Loading.done(); if is_instance_valid(l): l.queue_free()
	Con.w = null; leave(w); quiet_()
func test_console_line() -> void:
	console_(); var got := []; for k in ["zz_ark", "zz_bell", "zz_crook"]: Con.c.add_cmd(k, func(a, _r): got.append([k, a]))
	Con.c.add_var("zz_dew", "5"); Con.open(); var v = Con.view; await words_("zz"); ok(v.list.visible and v._rows.size() == 4 and v._worth[3].text == "5", "completes, with values: %s" % [v._rows]); await tap_(KEY_TAB); ok(v.entry.text == "zz_ark", "Tab takes the first"); await tap_(KEY_DOWN); ok(v.entry.text == "zz_bell", "down the next"); await tap_(KEY_UP); await tap_(KEY_UP); ok(v.entry.text == "zz_dew", "up goes round: " + v.entry.text); await tap_(KEY_TAB, "", true); ok(v.entry.text == "zz_crook", "Shift and Tab back"); ok(v.list.visible and v.list.get_global_rect().end.y <= v.entry.global_position.y, "the list stands on the line")
	v._btns[1].pressed.emit(); await frames(1); ok(v.entry.text == "zz_bell", "a click takes one"); await words_(" 7"); await tap_(KEY_ENTER); ok(got.size() == 1 and got[0][0] == "zz_bell" and Array(got[0][1]) == ["7"] and v.entry.text == "" and not v.list.visible and v.entry.is_editing(), "Enter runs it: %s" % [got]); ok(Con.log[-1] == ["] zz_bell 7", "echo"], "%s" % [Con.log[-1]])
	await words_("zz"); await tap_(KEY_ESCAPE); ok(Con.shown() and not v.list.visible and v.entry.text == "zz", "Escape closes the list first"); v._line(""); Con.run("zz_ark"); Con.run("zz_ark"); v._hi = Con.past.size(); ok(Con.past == ["zz_bell 7", "zz_ark"], "remembered once"); await tap_(KEY_UP); await tap_(KEY_UP); await tap_(KEY_UP); ok(v.entry.text == "zz_bell 7" and not v.list.visible, "back to the first line: " + v.entry.text); await tap_(KEY_DOWN); ok(v.entry.text == "zz_ark", "and on"); await tap_(KEY_DOWN); await tap_(KEY_DOWN); ok(v.entry.text == "", "to the empty one")
	for i in 30: Con.c.add_cmd("zy_%02d" % i, func(_a, _r): pass)
	v._line("zy"); v._ask(); ok(v._btns.filter(func(b): return b.visible).size() == v.ROWS, "twelve at most"); for i in 20: v._step(1)
	ok(v.entry.text == "zy_19" and v._btns.any(func(b): return b.visible and v._names[v._btns.find(b)].text == "zy_19"), "and it rolls along"); v._line("  "); v.submit(); ok(Con.past.size() == 2, "nothing is no line")
	for q in [["zz_ark", false], ["zz_secret lilies", true], ["ZZ_Secret \"li; lies\"", true], ["echo a; zz_secret lilies; echo lilies2", true], ["alias x \"zz_secret lilies\"", true], ["bind k \"echo a; zz_secret lilies\"", true], ["zz_secret\"lilies\"", true], ["\"zz_secret\" lilies", true], ["zz_secret", false], ["zz_secrets lilies", false], ["toggle zz_secret lilies roses", true]]:
		Con.c.add_var("zz_secret", "", "", Cvars.PROTECTED); Con.wipe(); Con.past = []; Con._veiled = {}; Con.run(q[0]); var said: String = Con.log[0][0]; ok((said != "] " + q[0]) == q[1] and not (q[1] and said.contains("lilies") and not q[0].contains("lilies2")), "%s -> %s" % [q[0], said])
		Con._store("user://zz_console.cfg"); var kept: Array = Con.past; Con.past = []; Con._recall("user://zz_console.cfg"); ok(Con.past == ([] if q[1] else [q[0]]) and kept == [q[0]], "on the disk: %s" % [Con.past])
	Con.wipe(); Con.c.run("alias x"); ok(Con.log.size() == 1 and not Con.log[0][0].contains("lilies"), "an alias that is listed: %s" % [Con.log]); Con.wipe(); Con.c.run("zz_secret"); Con.c.run("cvarlist zz_"); ok(Con.log[0][0].contains("PROTECTED***\"") and Con.log.any(func(q): return q[0].begins_with("zz_secret\t: ***")), "and what may be read stays: %s" % [Con.log])
	Con.past = range(200).map(func(i): return "echo %d" % i); Con.place = Rect2(30, 40, 600, 400); Con._store("user://zz_console.cfg"); Con.past = []; Con.place = Rect2(); Con._recall("user://zz_console.cfg"); ok(Con.past.size() == Con.PAST and Con.past[-1] == "echo 199" and Con.place == Rect2(30, 40, 600, 400), "64 lines and its place come back")
	var f := FileAccess.open("user://zz_console.cfg", FileAccess.WRITE); f.store_string("[console]\nplace=\"x\"\npast=[1, \"echo a\", null]"); f.close(); Con.past = []; Con.place = Rect2(); Con._recall("user://zz_console.cfg"); ok(Con.past == ["echo a"] and Con.place == Rect2(), "a strange file is borne"); DirAccess.remove_absolute("user://zz_console.cfg")
	for k in Con.c.cmds.keys() + Con.c.vars.keys(): if k.begins_with("zz_") or k.begins_with("zy_"): Con.c.cmds.erase(k); Con.c.vars.erase(k)
	Con.c.aliases.clear(); Con.c._names.clear(); quiet_()
func test_console_list() -> void:
	console_(); for i in 40: Con.c.add_cmd("zy_%02d" % i, func(_a, _r): pass)
	Con.open(); var v = Con.view; for i in 100: Con.say("row %d" % i)
	await frames(5); v._line("zy"); v._ask(); await frames(2); ok(v.bar.visible and v._names[0].text == "zy_00" and v.list.get_global_rect().encloses(v.bar.get_global_rect()), "one sees that there is more")
	var turn := func(b: MouseButton, at: Vector2) -> void:
		for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = at; e.global_position = at; v.get_viewport().push_input(e, true)
		await frames(1)
	var mid: Vector2 = v._btns[4].get_global_rect().get_center(); var was: float = v.text.get_v_scroll_bar().value; await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid); ok(v._names[0].text == "zy_03" and v.bar.value == 3.0, "the wheel goes on: " + v._names[0].text); ok(v.get_viewport().is_input_handled(), "and nothing below hears it")
	for i in 20: await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid)
	ok(v._names[v.ROWS - 1].text == "zy_39", "to the last: " + v._names[v.ROWS - 1].text); for i in 20: await turn.call(MOUSE_BUTTON_WHEEL_UP, mid)
	ok(v._names[0].text == "zy_00" and v.text.get_v_scroll_bar().value == was and v.entry.text == "zy", "and back, the log stays"); v.bar.value = 9.0; ok(v._names[0].text == "zy_09", "its bar can be pulled"); await turn.call(MOUSE_BUTTON_LEFT, mid); ok(v.entry.text == "zy_13", "a click takes what stands there: " + v.entry.text)
	v._line("zy"); v._ask(); v._step(1); await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid); ok(v._names[0].text == "zy_03", "away from the row the keys are at"); v._step(1); ok(v._names[0].text == "zy_01" and v._pick == 1, "which comes back with them: " + v._names[0].text)
	var look := func(i: int, k: String) -> StyleBox: return v._btns[i].get_theme_stylebox(k)
	ok(look.call(0, "normal") != look.call(1, "hover") and look.call(1, "hover").low == UI.WARM and look.call(0, "normal").bar == UI.SPICE and look.call(1, "hover").bar.a == 0.0, "chosen is not pointed at")
	v._line("zy_3"); v._ask(); ok(not v.bar.visible, "no bar when all are there")
	Con.place = Rect2(20, 20, 1, 1); v._lay(); v._rows = [["a_name_that_is_longer_than_the_smallest_window_is_wide", "MetalFX Temporal"], ["x", "a value that is longer than the smallest window is wide, all of it and more"], ["cl_showfps", "1"]]; v._put_list(); await frames(2)
	for i in 3: ok(v._names[i].get_global_rect().end.x <= v._worth[i].get_global_rect().position.x and v._names[i].size.x > 8.0 and v._btns[i].get_global_rect().encloses(v._worth[i].get_global_rect()), "the name ends before the value: %s %s" % [v._names[i].get_global_rect(), v._worth[i].get_global_rect()])
	# what stands in the log
	var f := UI.font("num", 500); var stops: PackedFloat32Array = v.text.tab_stops
	for q in Con.c.vars.values(): for o in q.options + [q.def]: ok(f.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x < stops[0] and f.get_string_size(": " + o, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x < stops[1], "fits its column: %s %s" % [q.name, o])
	for k in UI.SAYS: for g: Color in [UI.SUNK, UI.MARK]: var a := g.srgb_to_linear().get_luminance() + 0.05; var b: float = UI.SAYS[k].srgb_to_linear().get_luminance() + 0.05; ok(a / b >= 4.5, "\"%s\" can be read on %s: %.2f" % [k, g.to_html(false), a / b])
	for k in Con.c.cmds.keys(): if k.begins_with("zy_"): Con.c.cmds.erase(k)
	Con.c._names.clear(); quiet_()
func test_console_place() -> void:
	console_(); Con.open(); var v = Con.view; var room: Vector2 = v.root.size; var all := Rect2(Vector2.ZERO, room); ok(room.x > 400.0 and all.encloses(v.win.get_global_rect()), "on the picture: %s in %s" % [v.win.get_global_rect(), room])
	var drag := func(at: Vector2, to: Vector2) -> void:
		for q in [[at, 1], [at.lerp(to, 0.5), 2], [to, 2], [to, 0]]:
			@warning_ignore("incompatible_ternary")
			var e: InputEventMouse = InputEventMouseMotion.new() if q[1] == 2 else InputEventMouseButton.new(); if e is InputEventMouseButton: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = q[1] == 1
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if q[1] else 0; e.position = q[0]; e.global_position = q[0]; v.get_viewport().push_input(e, true); await frames(1)
	var r: Rect2 = v.win.get_global_rect(); await drag.call(r.position + Vector2(300, 30), r.position + Vector2(250, 60)); ok(v.win.get_global_rect().position.is_equal_approx(r.position + Vector2(-50, 30)) and v.win.size == r.size, "moved by its band: %s to %s" % [r, v.win.get_global_rect()])
	r = v.win.get_global_rect(); await drag.call(r.get_center(), r.get_center() + Vector2(40, 40)); ok(v.win.get_global_rect() == r, "and by nothing else")
	for q in [[30.0, Control.CURSOR_MOVE], [UI.HEAD + 6.0, Control.CURSOR_ARROW]]: var over := InputEventMouseMotion.new(); over.position = r.position + Vector2(300, q[0]); over.global_position = over.position; v.get_viewport().push_input(over, true); ok(v.win.mouse_default_cursor_shape == q[1], "the pointer says so: %s" % [q])
	await drag.call(r.position + Vector2(300, 30), Vector2(-900, -900)); ok(all.encloses(v.win.get_global_rect()), "never off it: %s" % v.win.get_global_rect())
	r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), r.end + Vector2(-112, -62)); ok(v.win.size.is_equal_approx(r.size - Vector2(100, 50)) and v.win.position == r.position, "pulled smaller at its corner: %s to %s" % [r.size, v.win.size]); r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), Vector2(9000, 9000)); ok(all.encloses(v.win.get_global_rect()) and v.win.position == r.position, "as far as there is picture"); r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), Vector2.ZERO); ok(v.win.size.is_equal_approx(v.LEAST), "and not to nothing: %s" % v.win.size)
	# every size tests/ui.sh knows, and places left by a larger one
	for z in [Vector2(1600, 900), Vector2(1600, 1000), Vector2(2150, 900), Vector2(1333, 750), Vector2(1143, 643), Vector2(1000, 562), Vector2(2286, 1286), Vector2(400, 220)]: for p: Rect2 in [Rect2(), Rect2(1900, 1100, 900, 540), Rect2(-50, -50, 9000, 9000), Rect2(300, 200, 1, 1)]: var q: Rect2 = v.fit(p, z); ok(Rect2(Vector2.ZERO, z).encloses(q) and q.size.x >= minf(v.LEAST.x, z.x - 24.0) and q.size.y >= minf(v.LEAST.y, z.y - 24.0), "%s in %s: %s" % [p, z, q])
	for s: Vector2 in [v.LEAST, Vector2(900, 540)]:
		Con.place = Rect2(Vector2(20, 20), s); v._lay(); v._line("c"); v._ask(); await frames(2); var inner: Rect2 = v.win.get_global_rect(); ok(v.win.size == s, "it can be that small: %s" % v.win.size)
		for c: Control in [v.text, v.entry, v.entry.get_parent().get_child(1), v.grip]: ok(inner.encloses(c.get_global_rect()) and c.size.x > 20.0 and c.size.y > 20.0, "%s inside: %s" % [c, c.get_global_rect()])
		ok(all.encloses(v.list.get_global_rect()) and v.list.visible and v.list.size.x <= v.entry.size.x + 1.0, "and the list: %s" % v.list.get_global_rect())
	quiet_()
func test_console_log() -> void:
	console_(); Con.open(); var v = Con.view; await frames(2); var heard := []; var hear := func(t: String, k: String): heard.append([t, k])
	Con.printed.connect(hear)
	var th := Thread.new(); th.start(func(): Con.say("\n".join(range(50).map(func(i): return "row %d" % i))); push_warning("a warning from afar"))
	th.wait_to_finish(); await frames(3); ok(Con.log.filter(func(q): return q[0].begins_with("row ")).size() == 50, "from another thread, in order: %d" % Con.log.size()); ok(Con.log.any(func(q): return q[1] == "warn" and q[0].contains("a warning from afar") and q[0].contains("client_test.gd:")), "and what goes wrong there"); ok(heard.size() == Con.log.size(), "every row once"); Con.printed.disconnect(hear)
	Con.wipe(); print("not yet"); await frames(2); ok(Con.log.is_empty(), "prints only for developers: %s" % [Con.log]); Con.run("developer 1"); print("now\nand here"); Con.say("too", "dev"); await frames(2); ok(["now", "dev"] in Con.log and ["and here", "dev"] in Con.log and ["too", "dev"] in Con.log, "%s" % [Con.log]); Con.run("developer 0")
	# whoever listens makes an error for every row: it must not become a row, or they would never end
	Con.wipe(); var angry := func(_t: String, _k: String): push_warning("inside"); Con.say("deeper")
	Con.printed.connect(angry); Con.say("once"); await frames(5); Con.printed.disconnect(angry); ok(Con.log == [["once", ""]], "one row stays one: %s" % [Con.log.slice(0, 4)]); Con.say("after"); ok(Con.log[-1][0] == "after", "and it still speaks")
	Con.wipe(); await frames(2); var t0 := Time.get_ticks_usec(); for i in 5000: Con.say("%d\tof many rows that come at once, as wide as rows are" % i)
	var took := (Time.get_ticks_usec() - t0) / 1000.0; ok(Con.log.size() == Con.KEEP and Con.log[-1][0].begins_with("4999\t"), "the last of them: %d" % Con.log.size()); var worst := 0.0; var count := 0
	while v._at < Con.total and count < 500: t0 = Time.get_ticks_usec(); await frames(1); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); count += 1
	print("  tick  5000 rows said in %.1f ms, shown in %d pictures, the longest %.1f ms" % [took, count, worst]); ok(count >= Con.KEEP / v.BATCH and count < 60 and v._n == v.text.get_paragraph_count() and v._n == Con.KEEP, "in batches: %d pictures, %d rows" % [count, v.text.get_paragraph_count()]); await frames(2); ok(v._low(), "and it follows the last")
	worst = 0.0; var most := 0; var shown: RichTextLabel = v.text; var turns := 0; for i in 3000: Con.say("one more %d" % i); if i % 10 == 9: t0 = Time.get_ticks_usec(); await frames(1); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); most = maxi(most, v.text.get_paragraph_count()); turns += int(v.text != shown); shown = v.text; if turns == 1 and not v._low(): ok(false, "at the end after a turn")
	print("  tick  300 pictures with ten rows more each: %.1f ms at worst, %d rows at most" % [worst, most]); ok(turns >= 2 and v._n == v.text.get_paragraph_count() and most < Con.KEEP * 2 and v.text.get_parsed_text().ends_with("one more 2999") and v.text.visible and not v.spare.visible, "the oldest go: %d turns, %d rows" % [turns, v._n]); await frames(1); ok(v._low(), "still at the end"); v._roll(-3.0); await frames(1); var at: float = v.text.get_v_scroll_bar().value; for i in 10: Con.say("read on")
	await frames(2); ok(absf(v.text.get_v_scroll_bar().value - at) < 1.0 and not v._low(), "whoever reads is left alone"); Con.view._line("echo x"); v.submit(); await frames(3); ok(v._low(), "until they say something")
	v._line(""); v.text.select_all(); await frames(1); ok(v.text.get_selected_text().length() > 1000, "it can be marked"); Con.close(); var stood: int = v._at; Con.say("unseen"); await frames(3); ok(v._at == stood, "nothing is laid out while it is shut"); Con.open(); await frames(2); ok(v._at == Con.total, "but then"); Con.run("clear"); await frames(2); ok(v.text.get_parsed_text() == "" and Con.log.is_empty(), "clear")
	Con.run("con_filter_enable 1; con_filter_text manna; con_filter_text_out raw"); for t in ["Manna", "raw manna", "water"]: Con.say(t)
	ok(Con.log.filter(func(q): return q[1] == "") == [["Manna", ""]], "filtered: %s" % [Con.log]); Con.run("con_filter_enable 0; con_filter_text \"\"; con_filter_text_out \"\""); Con.say("x".repeat(9000)); ok(Con.log[-1][0].length() == Con.WIDE + 1, "a row has an end")
	var name_ := "zz_%d" % Time.get_ticks_usec(); Con.run("con_logfile ../%s.cfg" % name_); Con.say("written"); await frames(2); Con.run("con_logfile \"\""); var p := "user://%s.cfg.log" % name_; ok(FileAccess.get_file_as_string(p).contains("written\n"), "a file beside the saves, and no other kind"); DirAccess.remove_absolute(p); Con.run("condump"); var last: String = Con.log[-1][0].trim_prefix("Console dumped to "); ok(FileAccess.get_file_as_string(last).contains("written\n"), last); DirAccess.remove_absolute(last); quiet_()
func test_console_paged() -> void:
	console_(); Con.open(); for i in 300: Con.say("row %d" % i)
	await frames(8); var v = Con.view; ok(v._low(), "at the end"); await tap_(KEY_PAGEUP); ok(not v._low() and v.entry.has_focus(), "a page back"); await tap_(KEY_PAGEDOWN); await tap_(KEY_PAGEDOWN); ok(v._low(), "and on again"); Con.close()
	Con.open(); Con.run("history"); ok(Con.log.any(func(q): return q[0].strip_edges() == "1  history"), "%s" % [Con.log.slice(-2)]); Con.run("hideconsole"); ok(not Con.shown(), "hidden"); Con.run("toggleconsole"); ok(Con.shown(), "and back"); Con.view._line("c"); Con.view._ask(); ok(Con.view.list.visible, "a list"); Con.close(); Con.open(); ok(not Con.view.list.visible, "is not there the next time"); quiet_()

# ---------------------------------------------------------------- what the console can do here
## Everything the console said since it was last asked.
func said_() -> String: var t := "\n".join(Con.log.map(func(q): return q[0])); Con.wipe(); return t
## A folder of its own for each process: others run tests beside this one.
var CFG_ := "user://cfg_test_%d/" % OS.get_process_id()
func wipe_() -> void:
	for f in DirAccess.get_files_at(CFG_) if DirAccess.dir_exists_absolute(CFG_) else PackedStringArray(): DirAccess.remove_absolute(CFG_ + f)
	DirAccess.remove_absolute(CFG_)
func con_(cheats := false) -> World:
	ConCommands.dir = CFG_; wipe_()
	ConCommands.binds.clear(); Con.c.aliases.clear(); var w := world(); await frames(3); if cheats: Con.run("sv_cheats 1"); ok(Con.c.on("sv_cheats"), "cheats are on")
	said_(); return w
func uncon_(w: World) -> void:
	leave(w); await frames(2); ConCommands.binds.clear(); Con.c.aliases.clear(); wipe_(); ConCommands.dir = "user://cfg/"; Con.wipe(); Con.past = []; ok(Con.w == null and Engine.time_scale == 1.0 and not Con.c.on("sv_cheats"), "nothing is left of it")
func test_con_settings() -> void:
	var c: Cvars = Con.c; var seen := {}; var old := RegEx.create_from_string("(^|_)(spice|sand|worm|thumper|drum|hooks|thopter|carryall|airlifter|lifter|orbital|shield|blade3|windtrap|turbine|solar|generator|reactor|turret|harpoon|silo|catapult|bile|tooth|garage|beacon|erg|deep|solaris|crowd)(_|$)")
	for k: String in Settings.DEFS:
		var count := ConCommands.named(k); var d: Array = Settings.DEFS[k]; ok(c.vars.has(count) and not c.cmds.has(count), "%s is a variable: %s" % [k, count]); ok(not seen.has(count), "%s has its own name" % k); seen[count] = true; ok(old.search(count) == null, "no old word: " + count)
		if d[2] == "mic": continue
		for i in 3:   # there and back, at the ends and in the middle
			var x: Variant = d[3]; var t := ""
			match d[2]:
				"bool": x = i > 0; t = str(int(x))
				"opt": x = [0, d[4].size() / 2, d[4].size() - 1][i]; t = ConCommands._options(k)[x]
				"range": x = snappedf(lerpf(d[4][0], d[4][1], i * 0.5), d[4][2]); if d[3] is int: x = int(x)
			if d[2] == "range": t = str(x)
			c.run("%s \"%s\"" % [count, t]); ok(is_equal_approx(float(Settings.v[k]), float(x)) and typeof(Settings.v[k]) == typeof(d[3]), "%s %s: %s" % [count, t, Settings.v[k]]); Settings.v[k] = x; ok(c.text(count) == Cvars._tidy(c.vars[count], t), "%s reads %s" % [count, c.text(count)])
		var was = Settings.v[k]; c.run(count + " rubbish"); ok(typeof(Settings.v[k]) == typeof(d[3]) and (d[2] == "range" or k == "console" or Settings.v[k] == was), "%s bears rubbish" % count)
	c.run("fps_max 0"); ok(Settings.v.fps == 0, "without a limit"); c.run("fps_max 144"); ok(Settings.DEFS.fps[4][Settings.v.fps] == "144" and c.num("fps_max") == 144.0, "a limit by its number"); c.run("fps_max 60"); ok(Settings.DEFS.fps[4][Settings.v.fps] == "60", "60 is no place in a list"); c.run("mat_vsync 0"); ok(Settings.v.vsync == 0, "by number"); c.run("mat_vsync adaptive"); ok(Settings.v.vsync == 2, "by name"); c.run("r_farz 99999"); ok(Settings.v.view == 2600, "and no farther than the slider")
	var w := await con_(); c.run("fov 100"); ok(w.player._fov == 100.0, "seen at once"); c.run("cl_firstperson 0"); ok(not w.player.first_person, "from behind"); c.run("firstperson"); ok(w.player.first_person and Settings.v.eyes, "and back"); await uncon_(w)
func test_con_binds() -> void:
	var w := await con_(); var c: Cvars = Con.c; var p := w.player; p.control = true; var log_ := []; for count in ["+zz", "-zz", "zz"]: c.add_cmd(count, func(_a, _r): log_.append(count))
	c.run("bind k zz; bind KP_PLUS \"+zz; zz\"; bind mouse3 zz; bind w \"+back\"; bind o +forward"); key_(KEY_K, true); await frames(2); ok(log_ == ["zz"] and not Input.is_physical_key_pressed(KEY_K), "runs, and the game does not hear of it: %s" % [log_]); key_(KEY_K, false); await frames(2); ok(log_ == ["zz"], "nothing to end")
	log_.clear(); key_(KEY_KP_ADD, true); await frames(3); ok(log_ == ["+zz", "zz"], "both: %s" % [log_]); key_(KEY_KP_ADD, false); await frames(2); ok(log_ == ["+zz", "zz", "-zz"], "and its end: %s" % [log_])
	log_.clear(); var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_MIDDLE; b.pressed = true; Input.parse_input_event(b); await frames(2); ok(log_ == ["zz"], "a button"); b = b.duplicate(); b.pressed = false; Input.parse_input_event(b); await frames(2)
	key_(KEY_W, true); await frames(3); ok(p.key("back") and not p.key("forward"), "one key is another"); key_(KEY_W, false); await frames(3); ok(not p.key("back") and ConCommands._out.is_empty() and ConCommands._held.is_empty(), "and lets go")
	c.run("bind w +forward"); key_(KEY_W, true); await frames(3); ok(p.key("forward"), "a key that presses itself"); await frames(5); key_(KEY_W, false); await frames(3); ok(not p.key("forward") and not Input.is_physical_key_pressed(KEY_W), "does not stick")
	# whatever takes the keys away lets them go
	var ways := {"a window": func(on: bool): w.hud.call.callv(["open", "map"] if on else ["close"]), "the focus": func(on: bool): Settings.away = on, "the console": func(on: bool): Con.deaf = not on; Con.call("open" if on else "close")}
	for q: String in ways:
		key_(KEY_O, true); await frames(3); ok(Input.is_physical_key_pressed(KEY_W), "walks before " + q); ways[q].call(true); await frames(3); ok(not Input.is_physical_key_pressed(KEY_W) and ConCommands._held.is_empty(), "stands: " + q); key_(KEY_O, false); await frames(2); ways[q].call(false); await frames(3); ok(not Input.is_physical_key_pressed(KEY_W), "still stands")
	Con.deaf = false; Con.open(); c.run("+forward"); await frames(2); ok(not Input.is_physical_key_pressed(KEY_W), "not while it is up"); Con.close(); Con.deaf = true; await frames(2); ok(p.key("forward"), "typed there it goes on after it"); c.run("-forward"); await frames(2); ok(not p.key("forward"), "until its end")
	said_(); c.run("bind escape zz"); c.run("bind ` zz"); ok(not ConCommands.binds.has("escape") and not ConCommands.binds.has("`") and said_().count("can't be bound") == 2, "not these two"); c.run("bind foo zz"); ok(said_() == "\"foo\" isn't a valid key", "no such key"); c.run("bind k"); ok(said_() == "\"k\" = \"zz\"", "what it does"); c.run("bind p"); ok(said_() == "\"p\" is not bound", "or not"); c.run("key_findbinding forward"); ok(said_() == "\"o\" = \"+forward\"\n\"w\" = \"+forward\"", "found"); c.run("unbind k"); ok(not ConCommands.binds.has("k"), "gone")
	c.run("bind f7 zz"); log_.clear(); w.hud.open("map"); await frames(1); key_(KEY_F7, true); await frames(2); key_(KEY_F7, false); await frames(2); ok(log_ == ["zz"], "over a window too"); w.hud.close(); c.run("bind g \"bind g zz\""); key_(KEY_G, true); await frames(2); key_(KEY_G, false); await frames(2); ok(ConCommands.binds.g == "zz", "a bind may bind")
	key_(KEY_O, true); await frames(3); await uncon_(w); ok(not Input.is_physical_key_pressed(KEY_W) and ConCommands._out.is_empty(), "nor when the world goes"); key_(KEY_O, false); for count in ["+zz", "-zz", "zz"]: c.cmds.erase(count)
	c._names.clear()
func test_con_files() -> void:
	var w := await con_(); var c: Cvars = Con.c; for count in ["../x", "..", "/etc/passwd", "a/b", "a\\b", "C:x", "", ".cfg", "con", "NUL.cfg", "x\n", "~", "x.gd", "user://x"]: ok(ConCommands.file(count) == "", "no file: %s" % count)
	ok(ConCommands.file("my binds") == ConCommands.dir + "my binds.cfg" and ConCommands.file("a.cfg") == ConCommands.file("a"), "in its folder"); DirAccess.make_dir_recursive_absolute(ConCommands.dir)
	var put := func(count: String, item: String): var f := FileAccess.open(ConCommands.dir + count, FileAccess.WRITE); f.store_string(item); f.close()
	put.call("a.cfg", "// mine\necho one // here\nexec b; echo three\r\n"); put.call("b.cfg", "echo two"); c.run("exec a; echo four"); ok(said_() == "execing a.cfg\none\nexecing b.cfg\ntwo\nthree\nfour", "in their order"); c.run("exec nothing"); ok(said_() == "exec: couldn't exec nothing", "not there")
	put.call("loop.cfg", "exec loop; exec loop"); var t0 := Time.get_ticks_msec(); c.run("exec loop"); ok(Time.get_ticks_msec() - t0 < 1000 and said_().contains("loop.cfg left out"), "no circle without end")
	# config.cfg comes back as it was
	c.add_var("zz_kept", "1", "", Cvars.ARCHIVE); c.add_var("zz_secret", "", "", Cvars.ARCHIVE | Cvars.PROTECTED); c.add_var("zz_free", "1"); c.run("zz_kept 7; zz_secret lilies; zz_free 3; rcon_password lilies; fov 90")
	c.run("bind k \"echo a; echo b\"; bind ' \"+forward\"; bind / \"say it's // so\"; bind l \"rcon_password lilies\"; alias two \"echo 1; echo 2\"; alias said bind k \"echo a; echo c\"; alias odd echo \"a  b\" c"); await frames(1); var binds: Dictionary = ConCommands.binds.duplicate(); var al := c.aliases.duplicate(); binds.erase("l")
	c.run("host_writeconfig mine"); var t := FileAccess.get_file_as_string(ConCommands.dir + "mine.cfg"); ok(t.contains("zz_kept \"7\"") and not t.contains("lilies") and not t.contains("zz_free") and not t.contains("fov"), "only what belongs there: %s" % t)
	ConCommands.binds.clear(); c.aliases.clear(); c.run("zz_kept 1; bind p gone; exec mine"); ok(ConCommands.binds == binds, "the same keys: %s and %s" % [ConCommands.binds, binds]); ok(c.aliases == al, "the same aliases: %s and %s" % [c.aliases, al]); ok(c.text("zz_kept") == "7", "the same variable")
	c.run("host_writeconfig"); ok(not FileAccess.file_exists(ConCommands.dir + "config.cfg"), "a game that keeps nothing keeps this neither"); c.run("host_writeconfig ../../x"); ok(said_().contains("no name for a file"), "nor elsewhere")
	Settings.temp = false; ConCommands._loaded = true; ConCommands._text = ""; ConCommands.keep(); ok(FileAccess.get_file_as_string(ConCommands.dir + "config.cfg") == t, "by itself"); Settings.temp = true; ConCommands._loaded = false
	put.call("config.cfg", "bind z zoo"); put.call("autoexec.cfg", "bind x ox"); Settings.temp = false; ConCommands._start(); Settings.temp = true; ConCommands._loaded = false; ok(ConCommands.binds.get("z") == "zoo" and ConCommands.binds.get("x") == "ox", "read when the game starts")
	c.run("rcon_password \"\""); for count in ["zz_kept", "zz_secret", "zz_free"]: c.vars.erase(count)
	c._names.clear(); await uncon_(w); ConCommands.dir = CFG_; DirAccess.make_dir_recursive_absolute(CFG_); put.call("server.cfg", "sv_cheats 1; host_timescale 2"); w = world(); Settings._save_in = -1.0; Settings.temp = false; await frames(3); Settings.temp = true; ok(Con.c.on("sv_cheats") and Net.sim.parts.dev.c.num("host_timescale") == 2.0, "server.cfg, when a world starts"); await uncon_(w)
func test_con_noclip() -> void:
	var w := await con_(); var p := w.player; p.control = true; Con.run("noclip"); ok(not p.guide.is_valid() and said_().contains("sv_cheats"), "it is a cheat"); Con.run("sv_cheats 1; noclip"); ok(p.guide.is_valid(), "off you go")
	var solid := func(x: Factory.B) -> bool: var c := x.center(); return p.surface(Vector3(c.x, w.terrain.height(c.x, c.y) + 0.5, c.y)).size() > 2
	p.pitch = -0.4; await frames(5); Con.run("build refinery"); await frames(10); var hub: Factory.B = null; for x in w.fac.all.values(): if x.data.has("xf") and solid.call(x): hub = x
	if hub == null: ok(false, said_()); await uncon_(w); return
	ok(hub != null, "a building to go through"); var m := Vector3(hub.center().x, 0, hub.center().y); m.y = w.terrain.height(m.x, m.z); p.pos = m + Vector3(0, 1, 14); p.yaw = 0.0; p.pitch = 0.0
	var in_it := false; key_(KEY_W, true); for i in 200: await frames(1); in_it = in_it or p.surface(p.pos).size() > 2; if p.pos.z < m.z - 12.0: break
	key_(KEY_W, false); ok(in_it and p.pos.z < m.z - 12.0, "straight through: %s" % p.pos); await frames(30); var y := p.pos.y; key_(KEY_SPACE, true); await frames(30); key_(KEY_SPACE, false); ok(p.pos.y > y + 3.0, "up"); await frames(60); y = p.pos.y; await frames(30); ok(absf(p.pos.y - y) < 0.05, "and it stays there"); key_(KEY_SHIFT, true); key_(KEY_W, true); var z := p.pos.z; await frames(60); key_(KEY_SHIFT, false); key_(KEY_W, false); ok(absf(p.pos.z - z) > 35.0, "fast: %.0f m" % absf(p.pos.z - z))
	p.pos = m + Vector3(0, 0.5, 0); p.vel = Vector3.ZERO; ok(p.surface(p.pos).size() > 2, "inside of it"); Con.run("noclip"); ok(not p.guide.is_valid() and p.pos.y > m.y + 1.0 and p.surface(p.pos).size() < 3, "on top of it after that: %s" % (p.pos - m)); await frames(30); ok(p.pos.y > m.y + 1.0, "and stands")
	var far := Vector3(60, 0, 60); far.y = w.terrain.height(60, 60); Con.run("noclip"); p.pos = far + Vector3.DOWN * 2.5; Con.run("noclip"); ok(p.pos.y >= far.y - 0.05, "not under the ground")
	Con.run("noclip"); p.pos = far + Vector3.UP * 30.0; Con.run("sv_cheats 0"); await frames(2); ok(not p.guide.is_valid(), "ends with the cheats"); await frames(200); ok(p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 1.0, "and comes down")
	Con.run("sv_cheats 1; noclip"); p.pos = far + Vector3.UP * 30.0; Con.run("kill"); await frames(20); ok(p.dead and not p.guide.is_valid() and p.pos.y < far.y + 2.0, "whoever falls lies on the ground: %.1f" % (p.pos.y - far.y)); said_(); Con.run("noclip"); ok(not p.guide.is_valid(), "and flies no more")
	p.dead = false; w.my_stat()[2] = 100.0; Net.sim.players[1].dead = 0.0; Net.sim.players[1].hp = 100.0; await frames(40); Con.run("noclip"); ok(p.guide.is_valid(), "up again"); p.be_held(-7, 0, Vector3.ZERO); await frames(2); ok(not p.guide.is_valid() and not w.feature("dev")._on, "a friend takes you"); Con.run("noclip"); ok(not p.guide.is_valid(), "not from there"); p.be_held(0, 0, far); await frames(2)
	Con.run("noclip"); p.unbind(); p.enter(99, Vector2(60, 60), 0.0); await frames(1); ok(not w.feature("dev")._on, "nor in a vehicle"); p.vehicle = 0; await uncon_(w)
func test_con_places() -> void:
	var w := await con_(true); var p := w.player; Con.run("setpos 60 -40 70"); ok(p.pos.is_equal_approx(Vector3(60, 70, -40)), "x y and the height: %s" % p.pos); Con.run("noclip; setpos 10.5 20.25 55; setang -12.5 135 0"); await frames(2); said_(); Con.run("getpos"); var t := said_().get_slice("\n", 1); var at := p.pos; var yaw := p.yaw; var pitch := p.pitch; ok(t.begins_with("setpos ") and t.contains(";setang "), t)
	Con.run("setpos 0 0 90;setang 0 0 0"); ok(p.pos.y == 90.0 and p.yaw == 0.0, "elsewhere"); Con.run(t); ok(p.pos.distance_to(at) < 0.001 and absf(p.yaw - yaw) < 0.001 and absf(p.pitch - pitch) < 0.001, "and back"); ok(absf(pitch - deg_to_rad(12.5)) < 0.001, "below zero is up")
	Con.run("noclip; setpos 60 60 -500"); ok(p.pos.y >= w.terrain.height(60, 60) - 0.05, "not into the ground"); var was := p.pos; for l in ["setpos", "setpos a b", "setpos nan 1 2", "setpos inf 1 2", "setpos 1", "setpos 1 2 3 4"]: Con.run(l)
	ok(p.pos == was, "rubbish moves nobody"); Con.run("setpos 1e30 -1e30 1e30"); ok(p.pos.is_finite() and absf(p.pos.x) <= 1000.0, "nor out of the world"); Con.run("cam_idealdist 20"); ok(p.dist == 20.0, "the camera"); Con.run("thirdperson"); ok(not Settings.v.eyes, "from behind"); Con.run("sv_cheats 0; setpos 5 5"); ok(said_().contains("sv_cheats"), "a cheat"); await uncon_(w)
func test_con_cheats() -> void:
	var w := await con_(true); var c: Cvars = Con.c; var p := w.player; Con.run("host_timescale 3; ent_text 2; mat_debugdraw unshaded; r_drawviewmodel 0; sv_freebuild 1; god; fadeout 0"); await frames(40)
	ok(c.num("host_timescale") == 3.0 and Engine.time_scale > 1.0 and w.speed == 3.0, "time runs: %.2f" % Engine.time_scale); ok(w.gratis and w.build_cost("refinery").is_empty() and w.cant_afford({plate = 1e9}) == "" and w.line_cost("belt", [[Vector2i.ZERO, 0]]).is_empty(), "nothing costs"); ok(w.ward == 2, "a god"); ok(get_viewport().debug_draw == Viewport.DEBUG_DRAW_UNSHADED, "the bare picture"); ok(w.feature("dev")._fade.color.a == 1.0, "dark")
	var hp: float = w.my_stat()[2]; w._struck([50.0, p.p2() + Vector2.UP, false, 0, 0.0]); ok(w.my_stat()[2] == hp, "unhurt"); Con.run("god; buddha"); await frames(40); ok(w.ward == 1, "only on their feet"); for i in 3: w._struck([90.0, p.p2() + Vector2.UP, false, 0, 0.0])
	ok(w.my_stat()[2] >= 1.0 and not p.dead, "hurt, but does not fall: %.1f" % w.my_stat()[2]); Con.run("sv_cheats 0"); await frames(40); for count in c.vars: if c.vars[count].flags & Cvars.CHEAT: ok(c.vars[count].value == c.vars[count].def, "%s is as before" % count)
	ok(Engine.time_scale == 1.0 and w.speed == 1.0 and not w.gratis and w.ward == 0 and get_viewport().debug_draw == 0 and w.feature("dev")._fade.color.a == 0.0, "and so is all else"); said_(); Con.run("host_timescale 5"); ok(said_().contains("sv_cheats") and w.speed == 1.0, "nor again"); await uncon_(w)
func test_con_time() -> void:
	var w := await con_(true); var s := Net.sim; var pass_ := func(count: int) -> float: var t := s.time; await frames(count); return s.time - t
	var one: float = await pass_.call(60); Con.run("host_timescale 4"); await frames(35); var four: float = await pass_.call(60); ok(absf(four / one - 4.0) < 0.6, "four times as much happens: %.2f and %.2f s" % [one, four]); Con.run("host_timescale 0.5"); await frames(80); var half: float = await pass_.call(60); ok(absf(half / one - 0.5) < 0.2, "or half: %.2f s" % half)
	# a blow holds the breath of whatever time there is
	Settings.v.tempo = true; Con.run("host_timescale 2"); await frames(35); w.tempo.strike(3); var least := 9.0; for i in 40: await frames(1); least = minf(least, Engine.time_scale)
	ok(least < 1.6, "slower in a blow: %.2f" % least); await frames(120); ok(is_equal_approx(Engine.time_scale, 2.0), "and on: %.2f" % Engine.time_scale); Net.online = true; w.tempo.strike(3); await frames(4); ok(is_equal_approx(Engine.time_scale, 2.0) and w.slow < 1.0, "with others only what you see of it: %.2f" % w.slow); Net.online = false; await uncon_(w)
func test_con_rcon() -> void:
	var w := await con_(); var d: Dev = Net.sim.parts.dev; d.rcon = "myrrh"; var s := Net.sim; Net.sim = null; Con.run("rcon status"); ok(said_().contains("rcon_password"), "a word first"); Con.run("rcon_password myrrh"); Net.sim = s; ConCommands._asked = ["say hi", "status"]
	var talk := []; var was := s.emit; s.emit = func(m, x, to):
		if m == "chat": talk.append(x[1])
		else: was.call(m, x, to)
	Net.send("rcon_ask", []); ok(talk == ["hi"] and ConCommands._asked.is_empty(), "the word is known: %s" % [talk]); ok(said_().contains("hostname"), "and it answers"); ConCommands.salted("rubbish"); ConCommands.salted(PackedByteArray([1])); s.emit = was; Con.run("rcon_password \"\""); await uncon_(w)
func test_con_everything() -> void:
	var w := await con_(true); var c: Cvars = Con.c; var not_ := ["quit", "exit", "condump", "con_logfile"]; var had := {}; for count in c.vars: had[count] = c.vars[count].value
	for count: String in Dev.CMDS: ok(c.cmds.has(count), "from the host's table: " + count)
	for count: String in Dev.vars(): ok(c.vars.has(count) and c.vars[count].flags & Cvars.SERVER, "variable: " + count)
	for count in "map maps load save saves_list disconnect connect retry killserver ping quit exit version pause unpause setpause bind unbind unbindall key_listboundkeys key_findbinding exec host_writeconfig +forward -forward +back +moveleft +moveright +jump +duck +speed +use +attack +attack2 +voicerecord +showscores -showscores noclip setpos setang getpos thirdperson firstperson stats screenshot play stopsound soundlist fadein fadeout shake rcon status".split(" "): ok(c.cmds.has(count), "the command " + count)
	for count in "password name cam_idealdist cl_drawhud cl_showfps cl_showpos net_graph ent_text mat_debugdraw r_drawviewmodel host_speeds sv_cheats host_timescale sensitivity fov volume rcon_password".split(" "): ok(c.vars.has(count), "the variable " + count)
	var both := 0; var all: Array = c.cmds.keys() + c.vars.keys(); all.sort()
	for count: String in all:
		if count in not_: continue
		for l in ["", "\"\"", "rubbish", "-1 nan inf", "99999999999999999999 1e308 -5", "\"a b\" ; ; //", "€ ☃ \\ %s %d", "all", "1 2 3 4 5 6 7 8 9"]:
			c.run("%s %s" % [count, l]); both += 1; w.hud._freeze(false)
		c.complete(count + " "); c.complete(count + " a b "); if both % 60 == 0: await frames(1)
		if not c.on("sv_cheats"): c.run("sv_cheats 1")
	await frames(60); ok(both > 1500 and is_instance_valid(w) and Net.sim != null, "%d lines run" % both); c.run("unbindall"); for count in had: if c.vars.has(count) and not c.vars[count].flags & Cvars.SERVER and not ConCommands.kept.has(count): c._put(c.vars[count], had[count], false)
	await frames(5); await uncon_(w); for count in ["give", "noclip", "getpos", "ping", "pause"]: Con.c.run(count); ok(said_().contains("not connected" if count not in ["give", "noclip"] else "sv_cheats"), count + " without a world")
	Con.deaf = true; ConCommands.dir = CFG_; for count: String in all: if not count in not_: for l in ["", "rubbish", "1 2 3"]: Con.c.run("%s %s" % [count, l])
	ok(Con.w == null and Net.sim == null, "nor does any of them make one here"); Con.c.reset(Cvars.CHEAT); Con.c.reset(Cvars.SERVER); Con.c.run("unbindall"); for count in had: if Con.c.vars.has(count) and not Con.c.vars[count].flags & Cvars.SERVER and not ConCommands.kept.has(count): Con.c._put(Con.c.vars[count], had[count], false)
	wipe_(); ConCommands.dir = "user://cfg/"
func test_con_views() -> void:
	var w := await con_(true); var f: Feature = w.feature("dev"); Con.run("cl_showpos 1; cl_showfps 2; net_graph 3; host_speeds 1; ent_text 2; npc_create raider"); await frames(60); ok(f._pos.visible and f._pos.text.begins_with("pos: "), f._pos.text); ok(f._fps.visible and f._net.visible and f._graph.visible and f._speeds.visible and f._speeds.text != "", "readings: %s" % f._speeds.text); ok(f._tags[0].visible or not w.ents.view.is_empty(), "names over them")
	for l: Label in f._tags: if l.visible: ok(not l.text.contains("|") and l.text.contains("#"), l.text)
	ok(Probe.on and Probe.parts.size() < 20, "the probe keeps nothing"); Con.run("host_speeds 0; net_graph 0; cl_showpos 0; cl_showfps 0; ent_text 0; +showscores"); await frames(3); ok(f._crew.visible and f._rows[0].text == w.st.players[0][1], "the crew"); Con.run("-showscores"); await frames(3); ok(not Probe.on and not [f._pos, f._fps, f._net, f._graph, f._speeds, f._crew].any(func(q): return q.visible), "nothing left")
	Con.run("cl_drawhud 0"); ok(not w.hud.root.visible, "no hud"); Con.run("cl_drawhud 1"); ok(w.hud.root.visible, "again"); Con.run("pause"); ok(Net.halt and w.hud.frozen, "time stands"); Con.run("pause"); ok(not Net.halt, "and goes on"); Net.online = true; Con.run("pause"); ok(not Net.halt, "not with others"); Net.online = false
	# what you look at, and nothing else
	w.player.pitch = -0.4; await frames(20); Con.run("ent_remove_all raider; build refinery; ent_text 1"); await frames(20); var what: Dictionary = f.look(); ok(w.fac.all.has(what.building) and w.fac.all[what.building].type == "refinery" and what.ent == 0, "a building: %s" % what)
	ok(f._tags[0].visible and f._tags[0].text.begins_with("Refinery\n#") and not f._tags[1].visible, "its name: %s" % f._tags[0].text); var c: Dictionary = f.ctx(); ok(c.at.is_finite() and c.building == what.building and c.yaw == w.player.yaw, "and the host is told: %s" % c)
	Con.run("build_remove"); await frames(20); ok(f.look().building == 0 and not f._tags[0].visible, "gone"); Con.run("npc_create raider"); await frames(10); for e in w.ents.view.values(): if e.kind == "enemy": var at: Vector3 = f._middle(e) - w.player.cam.global_position; w.player.yaw = atan2(-at.x, -at.z); w.player.pitch = atan2(at.y, Vector2(at.x, at.z).length())
	await frames(4); ok(w.ents.view.has(f.look().ent), "a raider: %s" % f.look())
	await uncon_(w)
## Hard cases of the console on the player's machine. `wheel_`: one notch, with or without the word that it is over.
func wheel_(b: MouseButton, ends := true) -> void: for d in [true, false] if ends else [true]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e)
func test_con_held() -> void:
	var w := await con_(); var c: Cvars = Con.c; var p := w.player; p.control = true; var down := func(k: Key) -> bool: return Input.is_physical_key_pressed(k)
	c.run("bind o +forward; bind p +forward; bind i \"wait 10; +forward\"; bind u +use")
	key_(KEY_O, true); await frames(3); key_(KEY_W, true); await frames(3); key_(KEY_W, false); await frames(4); ok(down.call(KEY_W), "the game's own key let go, the bound one still down: walks on"); key_(KEY_O, false); await frames(3); ok(not down.call(KEY_W), "then stands")
	key_(KEY_W, true); await frames(3); key_(KEY_O, true); await frames(3); key_(KEY_O, false); await frames(3); ok(down.call(KEY_W), "the bound one let go, the game's own still down: walks on"); key_(KEY_W, false); await frames(3); ok(not down.call(KEY_W) and ConCommands._real.is_empty(), "then stands")
	key_(KEY_O, true); await frames(3); key_(KEY_P, true); await frames(3); key_(KEY_O, false); await frames(3); ok(down.call(KEY_W), "two keys hold one pair: the second still does"); key_(KEY_P, false); await frames(3); ok(not down.call(KEY_W) and ConCommands._want.is_empty(), "until it is up too")
	var used := [0]; var uses := func(e: InputEvent) -> void: if e is InputEventKey and e.physical_keycode == KEY_E and e.pressed and e.device == ConCommands.MINE and not get_viewport().is_input_handled(): used[0] += 1
	var seen := Heard_.new(); seen.f = uses; get_tree().root.add_child(seen)
	key_(KEY_U, true); await frames(3); key_(KEY_E, true); await frames(3); key_(KEY_E, false); await frames(5); ok(down.call(KEY_E) and used[0] == 1, "held again for the engine alone: nothing is used twice, %d" % used[0]); key_(KEY_U, false); await frames(3); ok(not down.call(KEY_E), "and let go"); seen.free()
	key_(KEY_I, true); await frames(2); key_(KEY_I, false); await frames(30); ok(not down.call(KEY_W) and ConCommands._want.is_empty(), "a + that waited until its key was up begins nothing"); c.run("+forward"); await frames(3); ok(down.call(KEY_W), "one that is typed does"); c.run("-forward"); await frames(3)
	key_(KEY_O, true); await frames(3); c.run("-forward"); await frames(3); ok(not down.call(KEY_W), "what is typed ends it for every key"); key_(KEY_O, false); await frames(2)
	var log_ := []; c.add_cmd("zz", func(_a, _r): log_.append("zz")); c.run("bind mwheelup zz; bind mwheeldown +jump"); wheel_(MOUSE_BUTTON_WHEEL_UP, false); await frames(3); wheel_(MOUSE_BUTTON_WHEEL_UP); await frames(3); ok(log_ == ["zz", "zz"] and ConCommands._held.is_empty(), "a wheel that never says it is over turns again: %s" % [log_])
	wheel_(MOUSE_BUTTON_WHEEL_DOWN, false); await frames(4); ok(not down.call(KEY_SPACE) and ConCommands._out.is_empty(), "and holds nothing down"); c.cmds.erase("zz"); c._names.clear()
	await uncon_(w); c.run("+forward; +showscores"); ok(ConCommands._want.is_empty(), "in the menu nothing begins"); w = await con_(); w.player.control = true; await frames(5); ok(not down.call(KEY_W) and not ConCommands.on("showscores"), "so nobody walks into the next world"); await uncon_(w)
## Hears keys before the game does.
class Heard_ extends Node:
	var f: Callable
	func _unhandled_input(e: InputEvent) -> void: f.call(e)
func test_con_host() -> void:
	var w := await con_(); var c: Cvars = Con.c; var f: Feature = w.feature("dev"); var fov = Settings.v.fov; var me: String = Settings.profile.name; var p := w.player; p.control = true
	# a host may be anybody. It sets its own variables and says rows, and that is all
	f.state({vars = {fov = "110", name = "Judas", con_logfile = "evil", volume = "0", con_enable = "0", rcon_password = "x", password = "pw", developer = "1", hostname = "h".repeat(100000), host_timescale = "nan"}})
	ok(Settings.v.fov == fov and Settings.profile.name == me and Settings.v.console and Settings.v.master > 0.0, "no setting of this machine"); ok(Con._file == null and not FileAccess.file_exists("user://evil.log"), "no file"); ok(c.text("rcon_password") == "" and Net.key == "" and not Con._dev, "no word and no switch")
	ok(c.text("hostname").length() <= ConCommands.LONG, "a name of a sane length"); for x in ["nan", "inf", "-5", "0", "1e30", 1e30, -INF, null, [], "abc"]: f.state({vars = {host_timescale = x}}); ok(w.speed >= Data.DEV.slow and w.speed <= Data.DEV.quick, "time stays sane with %s: %s" % [x, w.speed])
	for d in [{vars = 5}, {vars = {5: 6}, god = 7, buddha = "x", free = "yes"}, {vars = []}]: f.state(d); ok(w.ward == 0 and not w.gratis, "rubbish is nothing: %s" % d)
	said_(); for d in [[], "x", 5, null, ["salt"], [1, 2], ["cheats"], ["exec", "quit"], ["run", "map 5"]]: for m in ["dev", "dev_do"]: f.on(m, d)
	ok(is_instance_valid(w) and Net.sim != null and Con.w == w, "and nothing it sends is run")
	var s := Net.sim; Net.sim = null; ConCommands._room = ConCommands.ROWS; ConCommands._full = false; var t0 := Time.get_ticks_msec(); var had := Con.total; f.on("dev", ["", "x\n".repeat(200000)]); for i in 20000: f.on("dev", ["bad", "row %d" % i])
	for i in 2000: ConCommands.told({hostname = "h%d" % i, sv_cheats = i % 2})
	Net.sim = s; var most: float = ConCommands.ROWS + 50 + (Time.get_ticks_msec() - t0) * 0.001 * ConCommands.PACE; ok(Con.total - had < most, "it cannot say without end: %d rows in %d ms" % [Con.total - had, Time.get_ticks_msec() - t0]); var count := said_().count("more than there is room for"); ok(count >= 1 and count <= 1 + most / ConCommands.ROWS, "and that is said once for each time the room was used up: %d" % count); f.on("dev", ["purple", "a row"]); ok(Con.log[-1] == ["a row", ""], "a kind nobody knows is plain")
	# what the host gave ends when its word no longer has it
	f.state({}); Con.run("sv_cheats 1; god; sv_freebuild 1; host_timescale 4; noclip; ent_text 2"); await frames(40); ok(w.ward == 2 and w.gratis and w.speed == 4.0 and f._on, "a god who builds for nothing and flies"); f.state({}); ok(w.ward == 0 and not w.gratis and w.speed == 1.0 and not f._on and not p.guide.is_valid() and c.text("ent_text") == "0" and not c.on("sv_cheats"), "all of it ends with the state: %s" % [[w.ward, w.gratis, w.speed, f._on, p.guide.is_valid(), c.text("ent_text"), c.on("sv_cheats")]])
	Con.run("sv_cheats 1; sv_cheats 0; noclip"); ok(not c.on("sv_cheats") and not f._on and said_().contains("Can't use cheat command noclip"), "after the host's `sv_cheats 0` this machine knows it too"); Con.run("sv_cheats 1; noclip"); await frames(40); f.state({vars = {sv_cheats = "0"}}); ok(not f._on and not c.on("sv_cheats"), "a 0 that is said aloud ends it too"); await frames(40)
	# gone at once with the world, for the rest of the line
	Con.run("sv_cheats 1; host_timescale 3"); await frames(5); ok(ConCommands._out_of_it() and not c.on("sv_cheats") and c.num("host_timescale") == 1.0, "nothing of the host's outlasts `disconnect`"); await uncon_(w)
func test_con_free() -> void:
	var w := await con_(true); var st: Dictionary = w.st; var g: Guess = w.guess; Con.run("sv_freebuild 1"); await frames(40); ok(w.gratis, "nothing costs"); var had: Dictionary = st.storage.duplicate(); var at := Factory.tile(w.player.pos) + Vector2i(6, 6)
	# what a guest shows before the host has answered: as the host will have it, so nothing is taken for the meantime
	g._put(7, "belt1", at, 0); ok(w.fac.at(at) != null and w.fac.at(at).id >= Guess.TEMP, "a belt, guessed"); ok(st.storage == had, "and the stores do not dip for it"); g._put(8, "room", at + Vector2i(12, 0), 0); ok(st.storage == had, "nor for a room")
	var s := Net.sim; Net.sim = null; var o: Variant = g.owe({plate = 5}); Net.sim = s; ok(st.storage == had, "nor for what is paid later"); g.spare(o); ok(st.storage == had, "and nothing comes back that was never taken")
	g.caught_up(9); Con.run("sv_freebuild 0"); await frames(40); had = w.st.storage.duplicate(); g._put(10, "belt1", at + Vector2i(0, 3), 0); ok(w.st.storage != had, "with a price it is taken again"); g.caught_up(11); await uncon_(w)
## What is drawn in red across other streams is not laid: it would turn or replace them.
func test_red_stream() -> void:
	var w := world(); await frames(3); var s := Net.sim; var p := w.player; s.storage.plate = 500; s.raid_t = 1e9; s.storm_t = 1e9; w.set_process(false); var o := Factory.tile(p.pos) + Vector2i(4, 4)
	for y in 3: Net.send("build", ["belt1", o + Vector2i(2, y - 1), 1])
	await frames(3); var across: Factory.B = s.fac.at(o + Vector2i(2, 0)); ok(across != null and across.rot == 1 and w.fac.at(across.pos) != null, "a stream runs across"); if across == null: leave(w); return
	var draw := func(row: int) -> void: p.build = "belt1"; p.drag = o; p.cursor = w.terrain.at(Vector2(o) * 2.0); p.path = range(5).map(func(x): return [o + Vector2i(x, row), 0]); p._release()
	var count := s.fac.all.size(); draw.call(0); await frames(3); ok(across.rot == 1 and s.fac.at(across.pos) == across and s.fac.all.size() == count and w.fac.at(across.pos).rot == 1, "nothing turns and nothing is laid: %d of %d" % [s.fac.all.size(), count])
	ok(w.hud.toasts.get_child_count() > 0 and p.drag.x == 9999 and p.path.is_empty(), "it says why, and the next one can be drawn")
	draw.call(4); await frames(3); ok(s.fac.all.size() == count + 5, "where nothing is in the way it lies: %d" % s.fac.all.size())
	# whoever starts on a stream turns that tile: one that ended beside a machine has turned into it, and has to lead on from there
	p.build = "belt1"; p.path = [[o + Vector2i(2, 0), 0], [o + Vector2i(3, 0), 0]]; p.drag = o; p.cursor = w.terrain.at(Vector2(o) * 2.0); ok(p._blocked() != "" and p._blocked(false) == "", "a warning, no more"); p._release(); await frames(3); ok(across.rot == 0 and s.fac.at(o + Vector2i(3, 0)) != null, "the line leads on from there"); count = s.fac.all.size()
	p.path = range(4).map(func(y): return [o + Vector2i(3, y - 3), 1]); p.drag = o; p._release(); await frames(3); ok(s.fac.at(o + Vector2i(3, 0)).rot == 0 and s.fac.all.size() == count, "but not into it from the side"); p.set_build(""); leave(w)
## The same once burrows are learned: the line goes under, and says so before you let go.
func test_dive_drawn() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var o := Vector2i(38, 37); w.feature("trowel").chosen.clear()
	for y in 3: s.request(1, "build", ["belt1", o + Vector2i(3, y - 1), 1])
	await frames(2); var at := func(x: int) -> Vector3: return w.terrain.at((Vector2(o + Vector2i(x, 0)) + Vector2(0.5, 0.5)) * Data.TILE)
	p.set_build("belt1"); await aim.call(at.call(0)); p._press(); ok(p.drag == o, "it begins: %s" % p.drag); await aim.call(at.call(6)); ok(p.path.size() == 6 and p.under == [[o + Vector2i(3, 0), 0]] and p.why == "", "under the stream: %s %s" % [p.path, p.why])
	ok(p._ghosts.slice(0, 6).map(func(g): return g.get_meta("shape")) == ["belt1", "belt1", "tunnel", "tunnel", "belt1", "belt1"] and p._dives.multimesh.visible_instance_count == 1, "both ends are seen, and the way below")
	ok(absf(p._ghosts[3].position.x - at.call(4).x) < 0.01, "where they will stand"); var cost: Dictionary = w.feature("trowel").line_cost("belt1", p.path); ok(cost == {plate = 4 + 12, gear = 2}, "with their price: %s" % cost)
	var sim: Sim = Net.sim; Net.sim = null; p._release(); ok(w.fac.at(o + Vector2i(2, 0)).type == "tunnel" and w.fac.at(o + Vector2i(4, 0)).type == "tunnel" and w.fac.at(o + Vector2i(3, 0)).rot == 1, "it lies at once"); Net.sim = sim
	await frames(2); ok(p.under.is_empty() and p._dives.multimesh.visible_instance_count == 0, "let go"); w.guess.caught_up(1 << 40); ok(w.fac.at(o + Vector2i(2, 0)) == null, "the host has not heard of it")
	await aim.call(at.call(0)); p._press(); await aim.call(at.call(6)); p._release(); await frames(2); ok(s.fac.count.get("tunnel", 0) == 2 and s.fac.at(o + Vector2i(6, 0)) != null and w.fac.at(o + Vector2i(4, 0)).type == "tunnel", "it lies at the host's")
	s.request(1, "undo", []); s.techs.erase("sorting"); w.st.techs = w.st.techs.filter(func(t): return String(t) != "sorting"); await aim.call(at.call(0)); p._press(); await aim.call(at.call(6)); ok(p.why == "Another stream is in the way" and p.under.is_empty(), "not before that is learned: %s" % p.why); p.set_build(""); leave(w)
## With full stores a loaded pack does not keep you from opening them.
func test_full_stores() -> void:
	var w := world(); await frames(3); w.st.cap = 100; w.st.storage = {plate = 100, gear = 140, wire = 95}; var me: Array = w.my_stat()
	me[3] = {plate = 9, gear = 2}; ok(not w.can_unload(), "nothing of it fits"); me[3] = {plate = 9, wire = 9}; ok(w.can_unload(), "some of it does")
	me[3] = {plate = 9, gear = 2, wire = 9}; var sim := Net.sim; Net.sim = null; w.guess.act("deposit"); Net.sim = sim; ok(w.my_stat()[3] == {plate = 9, gear = 2, wire = 4} and w.st.storage == {plate = 100, gear = 140, wire = 100}, "a guest sees at once what stays: %s %s" % [w.my_stat()[3], w.st.storage]); leave(w)
## The windows of what you built are called as it is.
func test_station_titles() -> void:
	var w := world(); await frames(3)
	for k: String in ["garage", "airfield", "workshop"]:
		w.hud.open(k); await frames(1); var all: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text.to_lower()) if w.hud.win else []; ok(Data.BUILDINGS[k].name.to_lower() in all, "%s: %s" % [k, all.slice(0, 4)]); w.hud.close()
	leave(w)
func test_con_strides() -> void:
	var w := await con_(true); var p := w.player; p.control = true; p.pos = w.terrain.at(Vector2(60, 60)); p.yaw = 0.0; await frames(30)
	var walk := func(count: int) -> float: var a := p.p2(); var t := Net.sim.time; key_(KEY_W, true); await frames(count); key_(KEY_W, false); var r := a.distance_to(p.p2()) / (Net.sim.time - t); await frames(20); return r
	var one: float = await walk.call(60); ok(w.strides == 1, "one step a picture as ever"); Con.run("host_timescale 8"); await frames(40); var eight: float = await walk.call(40); ok(w.strides == 3, "several when time runs: %d" % w.strides)
	ok(absf(eight / one - 1.0) < 0.15, "and one walks as fast as the world goes: %.2f and %.2f m in each of its seconds" % [one, eight]); Con.run("host_timescale 0.5"); await frames(40); ok(w.strides == 1, "never more than needed"); await uncon_(w)
func test_con_did() -> void:
	var w := await con_(); var d: Dev = Net.sim.parts.dev
	# the host hears of a cheat that only this machine sees: once, and only when something came of it
	Con.run("noclip; ent_text 1"); await frames(70); ok(not d.cheated, "without cheats there is nothing to tell")
	Con.run("sv_cheats 1; setpos"); w.player.fling(Vector3.UP * 3.0); Con.run("noclip"); await frames(70); ok(not d.cheated and ConCommands._cheated.is_empty(), "what was refused is no cheat"); await frames(120)
	Con.run("noclip"); ok(d.cheated and ConCommands._cheated.keys() == ["noclip"], "flying is: %s" % [ConCommands._cheated]); Con.run("noclip; noclip; noclip"); ok(ConCommands._cheated.size() == 1, "said once"); d.cheated = false; Con.run("mat_debugdraw unshaded"); await frames(70); ok(d.cheated and ConCommands._cheated.has("mat_debugdraw"), "a variable that leaves its default too")
	d.cheated = false; await frames(130); ok(not d.cheated, "and not again every second"); Con.run("mat_debugdraw off; r_drawviewmodel 0"); await frames(70); ok(d.cheated, "each by its own name")
	# such a world gives no deed for the next garden either, by whichever way one goes there
	var st: Dictionary = Net.sim.welcome(1).stats; ok(st.parts.dev.get("cheated") == true, "the mark is in what a client is told"); var count: int = Settings.profile.planets; Settings.achievements.erase("ng_plus"); World.onward(st); ok(Settings.profile.planets == count and not Settings.achievements.has("ng_plus"), "no deed from a cheated world")
	World.onward({parts = {dev = 5}}); World.onward({}); ok(Settings.profile.planets == count + 2 and Settings.achievements.has("ng_plus"), "an honest one gives it"); Settings.profile.planets = count; Settings.achievements.erase("ng_plus")
	ok(not FileAccess.get_file_as_string("res://scripts/client/hud.gd").contains("unlock(\"ng_plus\")") and not FileAccess.get_file_as_string("res://scripts/client/main.gd").contains("unlock(\"ng_plus\")"), "and nobody gives it past that"); await uncon_(w)
func test_con_caught() -> void:
	var w := await con_(true); var p := w.player; p.control = true; var f: Feature = w.feature("dev"); var far: Vector3 = w.terrain.at(Vector2(60, 60))
	for how in ["within", "shut"]:
		Con.run("setpos 60 60"); await frames(20); Con.run("noclip"); ok(f._on, "flies"); p.pos = far + Vector3.UP * 12.0; p.set(how, true); await frames(3); ok(not f._on and not p.guide.is_valid(), "nobody flies about once %s" % how); said_(); Con.run("noclip"); ok(not f._on, "nor begins to"); p.set(how, false); await frames(200); ok(p.grounded, "and comes down")
	Net.hold = true; said_(); Con.run("noclip; setpos 1 1; getpos"); ok(not f._on and said_().count("not connected") == 3, "behind the loading picture nobody stands anywhere"); Net.hold = false
	# time stands: its windows go by the clock on the wall
	Con.run("host_timescale 6"); await frames(40); ok(Engine.time_scale == 6.0, "time runs"); Con.run("pause"); await frames(3); ok(get_tree().paused and Engine.time_scale == 1.0, "not for the window of a world that stands: %.1f" % Engine.time_scale); Con.run("unpause"); await frames(3); ok(Engine.time_scale == 6.0, "and on")
	# a guest keeps the pace of what arrives
	var s := Net.sim; Net.sim = null; w.ents._stamp = 100.0; ok(w._keep_pace(0.016) == 6.0, "by the host's word at first"); for i in 130: w.ents._stamp += 0.016 * 6.0; w._keep_pace(0.016)
	ok(w.pace == 6.0, "and as long as the host keeps it"); for i in 260: w.ents._stamp += 0.016 * 2.5; w._keep_pace(0.016)
	ok(absf(w.pace - 2.5) < 0.1, "a host that falls behind is followed: %.2f" % w.pace); for i in 260: w._keep_pace(0.016)
	ok(absf(w.pace - 2.5) < 0.1, "silence is no pace"); for i in 260: w.ents._stamp += 0.016 * 0.3; w._keep_pace(0.016)
	ok(w.pace == 1.0, "never slower than time is"); w.ents._stamp = 5.0; ok(w._keep_pace(0.016) == 6.0, "a host that starts over is believed again"); Net.sim = s; await uncon_(w)
func test_con_names() -> void:
	for count in ["con ", "NUL  ", "com1 ", "lpt9 .cfg", "aux ", "prn "]: ok(ConCommands.file(count) == "", "Windows takes it for a machine: \"%s\"" % count)
	ok(ConCommands.file("console") != "" and ConCommands.file("com 1") != "", "others are files"); ConCommands.dir = CFG_; wipe_(); Con.c.run("bind k zz"); ok(ConCommands._put(ConCommands.file("a"), "x") and ConCommands._put(ConCommands.file("a"), "y"), "written, and again")
	ok(Array(DirAccess.get_files_at(CFG_)) == ["a.cfg"] and FileAccess.get_file_as_string(CFG_ + "a.cfg") == "y", "and nothing lies beside it: %s" % [DirAccess.get_files_at(CFG_)]); DirAccess.make_dir_absolute(CFG_ + "b.cfg"); ok(not ConCommands._put(ConCommands.file("b"), "x") and DirAccess.get_files_at(CFG_).size() == 1, "nor when it cannot be written")
	DirAccess.remove_absolute(CFG_ + "b.cfg"); Con.c.run("unbindall"); wipe_(); ConCommands.dir = "user://cfg/"
	for count in ["con", "NUL.txt", "com1.log", "../aux"]: Con.c.run("con_logfile \"%s\"" % count); ok(Con._file == null, "the log goes to no machine either: %s" % count)
	Con.c.run("con_logfile \"\""); said_()
## The harbour: what its window shows and asks for, and the ship at the quay. The site's word is made up, see `Stage.trade`.
func press_(w: World, t: String, nth := 0) -> bool:
	var l: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == t and b.is_visible_in_tree() and not b.disabled) if w.hud.win else []; if l.size() <= nth: return false
	l[nth].pressed.emit(); await frames(3); return true
func test_harbour() -> void:
	Ships.set_process(false); var w := world(true); await frames(2); var s: Sim = Net.sim; var h: Harbour = s.parts.harbour; var f = w.feature("harbour"); for k in Data.ITEMS: s.storage[k] = 2000
	w.st.storage = s.storage.duplicate(); Stage.harbour(s); var b: Factory.B = s.fac.of("harbour")[0]; s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0); w.player.unbind(); w.player.pos = w.terrain.at(b.center()) + Vector3.UP; await seconds(1.0); h.settle("own"); Stage.trade(s); h.tell(); await seconds(0.8); f._of = Vector3i.MAX; await frames(2)   # as for somebody who comes in
	ok(f.friends.size() == 3 and f.voyages.size() == 4 and w.hud.off("harbour") == 0.0, "it knows how things stand, and you stand there"); w.hud.open("harbour"); await frames(3); var says := func(t: String) -> bool: return w.hud.win != null and w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t)
	for t in ["Harbour", "From Havilah", "At the quay", "To Land of Nod", "They have made a new offer", "FIG-TREE-42"]: ok(says.call(t), "it says " + t)
	# the ship: a friend's, afloat, with goods. Nobody walks through it
	ok(f._ship.visible and f._which == h.known.voyages[0].id and f._goods.all(func(got_): return got_.visible), "the friend's ship lies there"); var o: Vector3 = f._berth.origin; ok(w.terrain.wet(o.x, o.z) and absf(f._ship.position.y - w.terrain.level) < 0.2, "in the water"); var q: Vector2 = f.round(Vector2(o.x, o.z), 0.4); ok(q.distance_to(Vector2(o.x, o.z)) > 1.4 and f.round(q, 0.4).is_equal_approx(q), "one goes round it")
	ok(absf(f._berth.basis.x.dot(Vector3(Factory.DIRS[b.rot].x, 0, Factory.DIRS[b.rot].y))) < 0.01, "along the quay"); var said := h.say.size()
	ok(await press_(w, "Haggle"), "haggle"); f.right = {glass = 100}; ok(await press_(w, "Offer"), "offer"); ok(h.say.size() == said + 1 and h.say[-1].say == "offer" and h.say[-1].take == {steel = 200, motor = 40} and h.say[-1].pay == {glass = 100} and s.storage.glass == 1900, "what we offer goes to the site: %s" % [h.say]); await frames(3)
	ok(await press_(w, "Agree") and h.say.size() == said + 2 and h.say[-1].say == "agree", "the other offer is taken"); ok(await press_(w, "Call it back") and h.say[-1].say == "end", "and a third called back")
	f._go(f.friends[1].id); await frames(3); var g: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(x): return x.tooltip_text == Data.ITEMS.plate.name); ok(g.size() == 2 and not await press_(w, "Cast off"), "nothing loaded, nothing sails"); g[0].pressed.emit(); await frames(3); ok(f.left == {plate = Data.ITEMS.plate.stack}, "a stack at a time: %s" % [f.left])
	ok(await press_(w, "Cast off") and h.say[-1].do == "send" and h.say[-1].cargo == {plate = Data.ITEMS.plate.stack} and h.say[-1].to == f.friends[1].id and s.storage.plate == 2000 - Data.ITEMS.plate.stack, "loaded and gone: %s" % [h.say[-1]])
	w.hud.close(); w.hud.open("stores"); await seconds(1.0); ok(w.hud.win.find_children("*", "Label", true, false).any(func(l): return " from friends" in l.text), "the stores show what came from friends"); w.hud.close(); ok(w.have("glass") == w.st.storage.glass + f.yard.glass, "and one builds with it")
	# it sails when it is answered, by water all the way, and ours comes home once none is out
	h.say = []; h.known.voyages = []; h.tell(); await seconds(0.5); ok(f._way != null and not f._in and f._ship.visible, "it casts off"); var c: Curve3D = f._way; var dry := range(int(c.get_baked_length())).filter(func(m): var p := c.sample_baked(m, true); return not w.terrain.wet(p.x, p.z)).size(); ok(c.get_baked_length() > 25.0 and dry == 0, "%d m, %d of them dry" % [c.get_baked_length(), dry])
	var last := f._ship.position as Vector3; var jump := 0.0; var turn := 0.0; var yaw: float = f._ship.rotation.y; for i in 60 * 70: await frames(1); jump = maxf(jump, f._ship.position.distance_to(last) if f._which != "" and f._ship.scale.x > 0.1 and not (f._in and f._k < 0.02) else 0.0); last = f._ship.position; turn = maxf(turn, absf(angle_difference(yaw, f._ship.rotation.y)) if f._ship.scale.x > 0.1 and not (f._in and f._k < 0.02) else 0.0); yaw = f._ship.rotation.y; if f._which == "own" and f._way == null: break
	ok(f._which == "own" and f._way == null and not f._goods.any(func(x): return x.visible), "ours is home, and empty"); ok(jump < 0.3 and turn < 0.1, "it glides: %.2f m and %.2f rad in a frame at most" % [jump, turn]); s.fac.remove(b); w.fac.remove(w.fac.all[b.id]); await frames(2); ok(not f._ship.visible, "no harbour, no ship"); Ships.set_process(true); leave(w)

# ---------------------------------------------------------------- the temple of Solomon
## A world in which it stands so far, with everything of it there.
func temple_(stage: int, of := 0.0, rot := 2) -> World:
	var w := world(true); w.player.control = false; await frames(2); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.rules.plagues = false; var b := Stage.temple(s, stage, of, Vector2i(30, 30), rot); ok(b != null, "there is room for it"); if b == null: return w
	w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); w.stat(2); w.feature("temple").hello(s.parts.temple.state()); await frames(2); return w
func test_temple_rises() -> void:
	var w: World = await temple_(0); var s: Sim = Net.sim; var f := w.feature("temple"); var p := w.player; var t: Temple = s.parts.temple; var b: Factory.B = f.site(); var told := func() -> void: f.state(t.state())
	var till := func(q: Callable, limit := 12.0) -> bool:
		var e := now() + int(limit * 1000.0); while now() < e and not q.call(): await frames(1)
		return q.call()
	ok(b != null and b.data.get("firm", false) and f.visible and f._up.is_empty() and not f._works.visible and not f._rise.visible, "a bare site, firm at once"); ok(not b.data.stays and not b.data.begun and w.fac.held(b) == "" and Factory.turns(b), "that can go and turn"); ok(f.bodies().is_empty(), "nothing for the rays")
	for count in f._tri: ok(not f._tri[count].is_empty() and load("res://assets/models/%s.glb" % count).instantiate().has_meta("firm"), "%s brings what is firm of it, see tools/solid_import.gd" % count)
	for i in range(1, 8): for count in ["temple%d", "temple_works%d"]: var q: Node = load("res://assets/models/%s.glb" % (count % i)).instantiate(); ok(q.has_meta("firm"), count % i); q.free()
	# half of the goods: walls as high as that, firm in steps, and not a floor of the finished thing
	var c := Data.temple_cost(0, s.crew); for k in c: t.have[k] = int(c[k] * 0.6)
	t._look(); told.call(); ok(b.data.begun and not b.data.stays and not Factory.turns(b), "begun: it keeps its place"); await frames(2); ok(f._works.visible and f._shown < 0.1, "scaffolding at once, walls slowly"); var was: float = f._shown; ok(await till.call(func(): return absf(f._shown - 0.6 * f.OPEN) < 0.01), "up to where the goods are: %.2f" % f._shown); ok(was < f._shown, "they rose")
	ok(await till.call(func(): return f._firm == [0, 2, true]), "firm so far: %s" % [f._firm]); var top := -INF; var o: Vector3 = b.data.xf.origin; for x in range(-14, 15): for z in range(-14, 15): var g: float = w.solid.ground(o + Vector3(x, 90, z), 0.0).x; if g < o.y + f._high(0.5) + 0.02: top = maxf(top, g)
	ok(absf(top - o.y - f._high(0.5)) < 0.05, "as high as half of it: %.2f of %.2f" % [top - o.y, f._high(0.5)]); ok(f.bodies().size() == 1, "rays see the scaffolding")
	# somebody stands on the site as the floor comes
	var in_: Vector3 = b.data.xf * Vector3(0, 0, 4); ok(f.word(b) == "%s  %d%%" % [Data.TEMPLE.stages[0].name, floori(f.share() * 100.0)], f.word(b)); put_(w, in_); p.pos.y = w.solid.ground(in_ + Vector3.UP * 9.0, 0.0).x; p.grounded = true; p.feet.loose = 0
	t.next = "feet"; for k in c: t.have[k] = c[k]
	t._look(); ok(t.stage == 1, "it stands"); ok(f.stage == 1 and f._joy, "told at once"); told.call(); ok(await till.call(func(): return f._up.size() == 1 and f._firm == [1, 0, false]), "drawn and firm: %s" % [f._firm]); ok(not f._works.visible and f._at == 1, "its scaffolding is gone")
	await seconds(1.0); ok(p.feet.loose == 0 and p.surface(p.pos).size() == 2 and p.pos.y > in_.y + 0.4, "who stood there stands on it: %.2f %d" % [p.pos.y - in_.y, p.feet.loose]); ok(b.data.stays and w.fac.held(b) != "", "and it stays"); ok(f.bodies()[0][0] == "temple1", "rays see it")
	for k: String in Data.TEMPLE.gifts: if k not in t.given: t.next = k; t.have = Data.temple_cost(t.stage, s.crew); t._look()
	told.call(); ok(t.done() and f._joy, "all of it"); ok(await till.call(func(): return f._firm == [7, 0, false] and f._joy.is_empty(), 25.0), "stands and was praised: %s" % [f._firm]); ok(f._rise == null and f._works == null and f._up.size() == 7 and f.bodies().size() == 7, "nothing is left of the work")
	f.state({}); f.step(0.0); ok(not f.visible and f.bodies().is_empty(), "and a world without one shows none"); leave(w)   # at once, for the host goes on telling of it
func test_temple_plans() -> void:
	var w: World = await temple_(2); var s: Sim = Net.sim; var f := w.feature("temple"); var p := w.player; var t: Temple = s.parts.temple; var b: Factory.B = f.site(); var h = w.hud; p.control = true; p.first_person = true; p._in = 1.0
	var at := Temple.desk(b); var from := at + (at - b.center()).normalized() * 2.2; p.pos = w.terrain.at(from); s.players[1].pos = p.pos; await frames(3); var d := (Vector3(at.x, b.data.xf.origin.y + 1.1, at.y) - p.cam.global_position).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y); await frames(3)
	ok(p.target.get("text", "") == "Read the plans", "at the desk: %s" % p.target); p.command("use"); ok(h.win != null and h.tab == "temple", "its window"); if h.win == null: leave(w); return
	var says := func(x: String) -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.text == x and l.is_visible_in_tree())
	var card := func(k: String) -> Button: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.get_meta("what", "") == k)[0]
	var give: Button = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Hand over your pack")[0]; var c := Data.temple_cost(2, s.crew); await frames(4)
	for q in Data.TEMPLE.stages: ok(says.call(q.name).size() == 1, q.name)
	for k in c: ok(says.call("0 of %s" % Data.fmt(c[k])).size() >= 1, "wants %s" % k)
	for k: String in Data.TEMPLE.gifts: ok(card.call(k).disabled == (k in t.given), "%s can be chosen once" % k)
	ok(give.disabled, "nothing to give"); s.players[1].pack = {wire = 30, plate = 5}; w.my_stat()[3] = {wire = 30, plate = 5}; f.page_.fresh(); ok(not give.disabled, "now there is"); give.pressed.emit(); ok(t.have.get("wire") == 30 and f.have.get("wire") == 30 and s.players[1].pack == {plate = 5}, "handed over: %s %s" % [t.have, s.players[1].pack]); ok(says.call("30 of %s" % Data.fmt(c.wire)).size() == 1, "and shown")
	card.call("quiet").pressed.emit(); ok(t.next == "quiet" and f.next == "quiet", "chosen"); await frames(3); f.carry(true); ok(t.haul and f.haul, "they carry")
	t.next = ""; for k in c: t.have[k] = c[k]
	f._mine.clear(); f.state(t.state()); await frames(4); ok(says.call("Everything is there. Choose the gift, and it stands").size() == 1 and says.call("Hand over your pack").is_empty(), "only the gift is missing"); card.call("lamps").pressed.emit(); await frames(4); ok(t.stage == 3 and f.stage == 3 and h.win != null, "it stands")
	ok(card.call("lamps").disabled, "and has given that"); for k: String in Data.TEMPLE.gifts: if k not in t.given and not t.done(): t.next = k; for i in Data.temple_cost(t.stage, s.crew): t.have[i] = Data.temple_cost(t.stage, s.crew)[i]
	t._look(); h.close(); t.stage = 7; t.given = Data.TEMPLE.gifts.keys(); f.state(t.state()); h.open("temple"); await frames(3); for k: String in Data.TEMPLE.gifts: ok(says.call(Data.temple_says(k)).size() == 1, "all stand: %s" % k)
	ok(h.win.find_children("*", "Button", true, false).size() == 1, "nothing left to do"); h.close(); ok(f.word(b) == "", "and its name is enough"); leave(w)
## Goes through all of these places one after the other, in the frame of the building, on foot and without a jump. -> where they got no further, or "".
func through_(w: World, x: Transform3D, way: Array) -> String:
	var p := w.player; put_(w, x * (way[0] as Vector3)); p.pos.y = w.terrain.height(p.pos.x, p.pos.z) if way[0].y == 0.0 else x.origin.y + way[0].y; for i in 4: pace_(w, Vector3.ZERO)
	for q: Vector3 in way.slice(1):
		var to := x * q; var count := 0; while count < 260 and Vector2(to.x - p.pos.x, to.z - p.pos.z).length() > 0.35: count += 1; pace_(w, (to - p.pos) * Vector3(1, 0, 1) / maxf(0.01, Vector2(to.x - p.pos.x, to.z - p.pos.z).length()) * Player.WALK)
		var at := x.affine_inverse() * p.pos; if count == 260 or absf(at.y - q.y) > 0.3: return "to %s, but came to %s" % [q, at.snappedf(0.01)]
	return ""
func test_temple_walks() -> void:
	const C := 0.9; const H := 1.8; const AHEAD := [Vector3(0, 0, -21), Vector3(0, C, -11)]   # floors of court and house
	const WAYS := {
		1: {"up the stair and onto the floor of the house" = AHEAD + [Vector3(0, H, -5), Vector3(0, H, 8)]},
		2: {"through the left gate, along both cloisters, out on the right" = [Vector3(-21, 0, 0), Vector3(-10, C, 0), Vector3(-10, C, 5), Vector3(-13.6, C, 5), Vector3(-13.6, C, -5), Vector3(-10, C, -5), Vector3(-6.2, C, -8.4), Vector3(-6, C, -11), Vector3(5.4, C, -11), Vector3(5.6, C, -8.4), Vector3(10, C, -6), Vector3(10, C, 5), Vector3(13.6, C, 5), Vector3(13.6, C, -5), Vector3(10, C, -5), Vector3(10, C, 0), Vector3(16.6, 0, 0)]},
		3: {"past the altar and behind the sea" = AHEAD + [Vector3(-6.2, C, -10), Vector3(-9.6, C, -6.6), Vector3(0, C, -9.4), Vector3(5.6, C, -10), Vector3(9, C, -6.8), Vector3(12.2, C, -10)]},
		4: {"through the porch" = AHEAD + [Vector3(0, H, -7), Vector3(0, H, -3), Vector3(0, H, 3)]},
		5: {"round the hall and through its far door" = AHEAD + [Vector3(0, H, -3), Vector3(-1.6, H, 1), Vector3(-1.6, H, 5), Vector3(1.6, H, 5), Vector3(1.6, H, 1), Vector3(0, H, 5), Vector3(0, H, 8.4)]},
		6: {"before the cherubim" = AHEAD + [Vector3(0, H, 5), Vector3(0, H, 9.4), Vector3(-2, H, 9.4), Vector3(2, H, 9.4), Vector3(0, H, 9.4), Vector3(0, H, 3)]}, 7: {}}
	var w := await temple_(1); var f := w.feature("temple"); var p := w.player; var t: Temple = Net.sim.parts.temple; var x: Transform3D = f.site().data.xf; var done_ := {}
	for i in range(1, 8):
		done_.merge(WAYS[i]); for of: float in ([0.0, 0.7] if i < 7 else [0.0]):   # and with the next one half up between its scaffolding: the way into the house stays open, in the yards lie heaps to walk round
			t.stage = i; t.given = Data.TEMPLE.gifts.keys().slice(0, i); t.have = {}; var c := Data.temple_cost(i, Net.sim.crew); for k in c: if of > 0.0: t.have[k] = int(c[k] * of)
			f.hello(t.state()); ok(f._firm == [i, 2 if of > 0.0 else 0, of > 0.0], "%d and %.1f: %s" % [i, of, f._firm])
			for count: String in done_: if of == 0.0 or not count in WAYS[2] and not count in WAYS[3]: var bad := through_(w, x, done_[count]); ok(bad == "", "%d stand, %.1f of the next: %s %s" % [i, of, count, bad])
	# inside, seen from behind: the picture stays between the walls
	p.first_person = false; for q: Vector3 in [Vector3(0, H, 3), Vector3(0, H, 9.6), Vector3(0, H, -3), Vector3(-13.6, C, 3)]:
		for yaw in 8: put_(w, x * q + Vector3.UP * 0.05); p.yaw = yaw * TAU / 8.0; p.pitch = -0.1; await frames(12); var cam := x.affine_inverse() * p.cam.global_position; var side := p.cam.global_basis.x; ok(cam.y > q.y and [0.0, 0.6, -0.6].any(func(k: float) -> bool: var eye := p.pos + Vector3.UP * 1.5 + side * k; var way := p.cam.global_position - eye; return w.solid.reach(eye, way, way.length()) >= way.length() - 0.02), "from %s, %d: picture from %s" % [q, yaw, cam.snappedf(0.1)])
	leave(w)

# ---------------------------------------------------------------- the keeps, as seen. What the host says is made up here, the rules have tests of their own
func test_keep_view() -> void:
	var w := world(true); await frames(2); var f = w.feature("keep"); Net.set_process(false); var v: KeepView = f.props("og")
	f.state({})   # with the rules in, the host has already said which stand
	ok(f.keeps.size() == 4 and not v.visible and v.lamps.size() > 20, "built, and hidden until the host says that they stand")
	var say := func(flags: int, awake := 0, cleared := 0, caskets := 0) -> void: f.state({k = [[0, flags, awake, cleared, caskets, 20, 0]]})
	var veins := func() -> Array: return w.get_children().filter(func(count): return count.get_class() == "Node3D" and w.terrain.ores.any(func(o): return Keeps.here(w.terrain, o.pos) == "og" and Vector2(count.position.x, count.position.z) == o.pos))
	say.call(1); ok(veins.call().size() > 0 and veins.call().all(func(count): return not count.visible), "the ore under it is put away: %d veins" % veins.call().size())
	ok(v.visible and not v.leaf_open() and not f.props("agag").visible, "one stands, its inner gate shut")
	say.call(1 | 4); v.step(2.0, 1.0, 10.0); ok(v._now.bar1 == 1.0 and v._now.bar0 == 0.0 and not v.leaf_open(), "the upper bar fell, and it alone")   # without a screen no MultiMesh says where its pieces are
	say.call(1 | 6 | 16, 0, 1 << 1, 0); for i in 20: v.step(0.2, 1.0, 10.0)
	ok(v.leaf_open() and v._now.leaf == 1.0, "both bars off, the leaves are in the ground"); say.call(1 | 6 | 8); ok(not v.leaf_open(), "and shut behind whoever fights")
	var at := func(p: Vector2) -> void: var q: Vector3 = v.world_at(p, 0.1); w.player.pos = q
	var toward := func(p: Vector2) -> Dictionary: var d: Vector3 = v.world_at(p) - w.player.pos; return f.aim(w.player.pos + Vector3.UP * 1.6, d.normalized())
	var angel: Vector2 = Keeps.pairs("og", "a")[0][0]; say.call(1); at.call(angel + Vector2(0, -2.0)); ok(toward.call(angel).get("use") == "bond", "the angel: %s" % [toward.call(angel)])
	var c: Vector2i = Keeps.all("og", "c")[0]; var spot := Keeps.spot(c.x, c.y); var room: int = f._chamber("og", c); at.call(spot + Vector2(1.6, 0)); var t: Dictionary = toward.call(spot); ok(room > 0 and t.get("use") == "casket" and t.n == room, "a casket, in chamber %d: %s" % [room, t])
	say.call(1, 0, 0, 1 << room); for i in 8: v.step(0.2, 1.0, 10.0)
	ok(toward.call(spot).is_empty() and v._now.lid0 == 1.0, "opened, it stays open")
	var altar: Vector2 = Keeps.pairs("og", "A")[0][0]; at.call(altar + Vector2(-2.0, 0)); say.call(1); ok(toward.call(altar).is_empty(), "the altar says nothing while he lives"); f.state({k = [[0, 1 | 32, 0, 0, 0, 0, 3]]}); t = toward.call(altar); ok(t.get("use") == "altar", "and does after: %s" % [t])
	f.use(t); await frames(3); var buttons: Array = w.hud.win.find_children("*", "Button", true, false).map(func(b): return b.text); ok(buttons.any(func(x): return x.begins_with("Call him back")) and "Let it fall" in buttons and "Let it stand" in buttons, "what it offers: %s" % [buttons]); w.hud.close()
	f.state({k = [[0, 32, 0, 0, 0, 0, 3]]}); for i in 30: v.step(0.2, 1.0, 10.0)
	ok(v.visible and v.down and v._rest.all(func(q): return not q[0].visible) and v.near.get_children().any(func(i): return i.visible), "the wall is down flat, the court and the altar stay")
	say.call(1); for i in 30: v.step(0.2, 1.0, 10.0)
	ok(not v.down and v._rest.all(func(q): return q[0].visible and q[0].transform.is_equal_approx(Transform3D.IDENTITY)), "and stands again")
	# the light of it: fourteen lamps at most, six with shadows, and none that pop
	w.player.camera_owned = false; w.player.cam.global_position = v.world_at(Vector2(-6, 0), 2.0); for i in 20: f.step(0.1)
	for q: Array in f._slots: q[1] = []; q[2] = 0.0
	f._lamp_t = 0.0; f.step(0.05); var lit: Array = f._slots.filter(func(q): return q[0].visible); ok(lit.size() <= 14 and lit.size() > 6 and lit.all(func(q): return q[2] < 0.3) and f._slots.filter(func(q): return q[0].shadow_enabled).size() <= 6, "%d lamps, faint at first" % lit.size())
	var hall := Keeps.spot(27, 12); w.player.cam.global_position = v.world_at(hall, 1.7); for i in 12: f.step(0.05)
	ok(w.sky.under == 1.0 and w.sky.env.ambient_light_sky_contribution == 0.0, "under a roof the sky gives nothing"); w.player.cam.global_position = v.world_at(Vector2.ZERO, 1.7); for i in 12: f.step(0.05)
	ok(w.sky.under == 0.0 and w.sky.env.ambient_light_sky_contribution == 1.0, "and in the court all again")
	var took := Time.get_ticks_usec(); for i in 200: f.step(1.0 / 60.0)
	print("  keep: %.3f ms a frame" % ((Time.get_ticks_usec() - took) / 200000.0))
	var a: KeepView = f.props("agag"); f.state({k = [[1, 1, 0, 0, 0, 20, 0]]}); a.veil(0, "cut"); ok(a._veil[0] == 1, "a veil cut"); a.veil(1, "burn"); for i in 20: a.step(0.1, 1.0 + i * 0.1, 10.0)
	ok(a._burns.is_empty() and a._veil[1] == 2 and not v.visible, "and one burnt, and the keep the host no longer names is gone")
	f.state({}); ok(not a.visible and veins.call().all(func(count): return count.visible), "none of them, and the ore is there"); Net.set_process(true); leave(w)
## Pointing sees no further than the walls of a keep.
func test_keep_sight() -> void:
	var w := world(true); await frames(2); var t: Terrain = w.terrain; var f = w.feature("beckon"); t.level_keep("og"); var k := KeepWalls.raise(t, "og")   # in a quiet world its walls are down
	var from := k.world(Vector3(-35.0, 1.6, -7.0)); var to := k.world(Vector3(-27.0, 1.6, -7.0)); ok(not f.sees(from, to), "not through the outer wall")
	ok(f.sees(from, from + Vector3.UP * 3.0), "beside it one sees")
	var d := (to - from).normalized(); var s: Array = f._blocked(from, d, 8.0); ok(s[0] < 4.0, "the mark stops at the wall, after %.1f m" % s[0])
	KeepWalls.fall(t, "og"); ok(f.sees(from, to), "and a fallen one hides nothing"); leave(w)
# ---------------------------------------------------------------- the trowel
## You stand on open ground with full stores, eyes on what you are told to.
func masons_() -> Array:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; for k in Data.ITEMS: s.storage[k] = 500
	p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.first_person = true; await seconds(0.7)
	var look := func(b: Factory.B) -> void:
		for i in 12: var d := w.terrain.at(b.center()) + Vector3.UP * (0.15 if Factory.beltlike(b) else 0.8) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	var put := func(type: String, at: Vector2i, rot := 0) -> Factory.B: s.request(1, "build", [type, at, rot]); await frames(1); return w.fac.at(at)
	return [w, s, p, w.feature("trowel"), look, put]
func test_trowel_raise() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); ok(smelter != null, "a fire stands")
	p.command("trowel"); ok(f.out and f.busy() and p.extra == Figures.LAMP and p.pad_mode() == "trowel", "in hand"); ok(Pad.MAP.more.start == "trowel", "View and Menu"); p.pad_do("trowel", true); ok(not f.out, "the same button puts it away"); p.pad_do("trowel", true); await look.call(smelter); ok(f.here == smelter and p.target.is_empty(), "what you look at: %s" % [f.here])
	var c: Dictionary = f.card(); ok(c.name == Data.BUILDINGS.smelter.name and c.tier == 2 and c.says == Tiers.says("smelter", 2) and c.pay == Tiers.step("smelter", 1, 2), "the card: %s" % [c]); ok(f.hint().contains("{swap}"), "and the line below")
	# nothing waits for the line
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p._press(); p._release()
	var step := Tiers.step("smelter", 1, 2); var k: String = step.keys()[0]; ok(smelter.tier == 2 and w.st.storage[k] == had[k] - step[k], "raised and paid at once: %d, %d of %d" % [smelter.tier, w.st.storage[k], had[k]])
	w._on("raised", [[[smelter.id, 2]], w.my_id, Net.sent]); ok(smelter.tier == 2 and w.st.storage[k] == had[k] - step[k], "the host says the same")
	s.fac.refit(s.fac.all[smelter.id], 2); w.guess.caught_up(Net.sent)
	# refused: all of it is back
	await look.call(smelter); had = w.st.storage.duplicate(); p._press(); p._release(); ok(smelter.tier == 3, "the next one: %d" % smelter.tier); w._on("raised", [[], w.my_id, Net.sent]); ok(smelter.tier == 2 and w.st.storage == had and w.guess._spent.is_empty(), "taken back: %d" % smelter.tier)
	p._press(); p._release(); w.guess.caught_up(Net.sent); ok(smelter.tier == 2 and f._asked.is_empty(), "never answered: taken back as well"); Net.sim = sim
	# with the host here it is paid once
	await seconds(0.7); await look.call(smelter); had = s.storage.duplicate(); p._press(); p._release(); ok(smelter.tier == 3 and s.fac.all[smelter.id].tier == 3 and had.goldwork - s.storage.goldwork == Tiers.step("smelter", 2, 3).goldwork, "once: %d" % (had.goldwork - s.storage.goldwork))
	p.command("remove"); ok(not f.out and p.removing and p.extra == 0, "taking down puts it away"); p.command("trowel"); ok(f.out and not p.removing, "and back"); p._guard(true); ok(not f.out and not p.rmb, "the other button too"); leave(w)
func test_trowel_draw() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var row := []; for i in 5: row.append(await put.call("belt1", Vector2i(38 + i, 43), 1))
	var other: Factory.B = await put.call("smelter", Vector2i(44, 39))
	p.command("trowel"); await look.call(row[0]); ok(f.here == row[0], "a stream: %s" % [f.here]); await seconds(0.3)
	var had: Dictionary = w.st.storage.duplicate(); var step := Tiers.step("belt1", 1, 2); var sim: Sim = Net.sim; Net.sim = null; p._press(); await look.call(row[4]); await look.call(other)
	ok(f.marked.size() == 5 and f.card().note == "5 marked", "all that was drawn over, and no fire among them: %s" % [f.marked.size()]); for k in step: ok(f.card().pay[k] == step[k] * 5, "the price of all: %s" % [f.card().pay])
	var k0: String = step.keys()[0]; w.st.storage[k0] = step[k0] * 3; ok(f.card().note == "3 of 5 can be paid for", "%s" % f.card().note); w.st.storage[k0] = had[k0]
	p._release(); ok(row.all(func(b): return b.type == "belt2"), "raised: %s" % [row.map(func(b): return b.type)]); for k in step: ok(had[k] - w.st.storage[k] == step[k] * 5, "paid: %d of %s" % [had[k] - w.st.storage[k], k])
	w._on("raised", [[[row[0].id, 2], [row[1].id, 2]], w.my_id, Net.sent]); ok(row.map(func(b): return b.type) == ["belt2", "belt2", "belt1", "belt1", "belt1"], "the host did two: %s" % [row.map(func(b): return b.type)]); for k in step: ok(had[k] - w.st.storage[k] == step[k] * 2, "two are paid: %d" % (had[k] - w.st.storage[k]))
	Net.sim = sim; leave(w)
func test_trowel_cycle() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var eye: Factory.B = await put.call("turret", Vector2i(42, 40)); p.command("trowel"); await look.call(eye); ok(f.here == eye and f.card().tier == 2, "the next step first")
	ok(f.options("turret", 1) == [2, 3, 4] and f.options("turret", 2) == [3, 4, 1] and f.options("turret", 3) == [0, 1, 2, 4], "%s %s %s" % [f.options("turret", 1), f.options("turret", 2), f.options("turret", 3)])
	var seen := []; for i in 3: p.command("swap"); seen.append(f.card().tier)
	ok(seen == [3, 4, 2] and f.to == 0 and p.weapon == 0, "Q goes through all and round: %s" % [seen])
	w.st.techs = w.st.techs.filter(func(t): return String(t) != "watch2"); ok(f.options("turret", 1) == [2], "only what is known, and the next one: %s" % [f.options("turret", 1)]); var had: Dictionary = w.st.storage.duplicate(); p._press(); p._release(); ok(eye.tier == 1 and w.st.storage == had and f.refusal() != "", "nothing not learned: %s" % f.refusal()); leave(w)
func test_trowel_build() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]
	f.chosen.clear(); p.set_build("smelter"); ok(p.pad_mode() == "plan" and f.build_tier("smelter") == 1 and f.build_cost("smelter") == w.build_cost("smelter"), "the first one, unless you ask")
	p.command("swap"); ok(f.build_tier("smelter") == 2 and f.build_cost("smelter") == Tiers.price("smelter", 2), "Q: %d" % f.build_tier("smelter")); p.set_build("belt1"); ok(p.pad_mode() == "place" and f.more("belt1").is_empty(), "streams are three things"); p.set_build("smelter"); ok(f.build_tier("smelter") == 2 and f.card().tier == 2, "remembered")
	var at := Vector2i(43, 39); for i in 12: var d := w.terrain.at((Vector2(at) + Vector2.ONE) * 2.0) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	ok(p.why == "" and p.path.size() == 1, "a plan: %s %s" % [p.why, p.path]); at = p.path[0][0]
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p._press(); p._release(); var b: Factory.B = w.fac.at(at)
	ok(b != null and b.tier == 2, "at once, and higher"); for k in Tiers.price("smelter", 2): ok(had[k] - w.st.storage[k] == Tiers.price("smelter", 2)[k], "at its price: %d of %s" % [had[k] - w.st.storage[k], k])
	w.guess.caught_up(Net.sent); ok(w.fac.at(at) == null and w.guess._spent.is_empty(), "refused: gone again"); Net.sim = sim; await frames(3)
	had = s.storage.duplicate(); p._press(); p._release(); b = s.fac.at(at); ok(b != null and b.tier == 2 and w.fac.at(at).tier == 2, "the host builds it"); for k in Tiers.price("smelter", 2): ok(had[k] - s.storage[k] == Tiers.price("smelter", 2)[k], "for the same: %d of %s" % [had[k] - s.storage[k], k])
	had = s.storage.duplicate(); for bad in [99, "2", 0, -1, 2.0]: s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, bad])
	s.request(1, "build", ["belt1", at + Vector2i(0, 4), 0, 2]); s.gifts.smelter = 1; s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, 2]); s.gifts.erase("smelter"); s.techs.erase("works2"); s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, 2]); s.techs.works2 = true; ok(s.fac.at(at + Vector2i(0, 4)) == null and s.storage == had, "nothing that may not be")
	s.request(1, "line", ["wall", [[at + Vector2i(0, 6), 0], [at + Vector2i(1, 6), 0]], 3]); ok(s.fac.at(at + Vector2i(1, 6)).tier == 3 and had.goldwork - s.storage.goldwork == 2 * Tiers.price("wall", 3).goldwork, "a line of them")
	# the window of a machine
	p.set_build(""); await frames(2); b = w.fac.at(at); w.hud.open_machine(b); await frames(3); var press := func(t: String) -> bool:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and not q.disabled: q.pressed.emit(); return true
		return false
	ok(w.hud.win.find_children("*", "Control", true, false).any(func(q): return q is UI.Pips), "pips beside its name"); ok(press.call("Raise to III") and b.tier == 3 and s.fac.all[b.id].tier == 3, "one button: %d" % b.tier); await frames(3); ok(press.call("Raise to IV") and b.tier == 4, "and the next"); w.hud.close()
	f.chosen.clear(); leave(w)
## Held ground: the camp stands, the ghost says whose ground it is, {use} held at the banner cuts it, and spoils are walked up.
func test_strongholds() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("strongholds"); var part = s.parts.strongholds; var p: Player = w.player; s.raid_t = 0.0   # over `never`, nobody would hold anything
	var pump := func(k: int) -> void: for i in k: Net._process(0.05); if i % 4 == 0: await get_tree().process_frame
	await pump.call(30); ok(f.camps.size() == part.list.size() and f.camps.size() >= 7, "every held place stands: %d" % f.camps.size()); if f.camps.is_empty(): leave(w); return
	var stand := Node3D.new(); w.feature("watchmen").warm(stand); stand.free(); for i in 12: w.figs._parts(Look.any(100 + i), PackedInt32Array())
	ok(w.figs.dressed(), "no watchman has anything still to be read")
	var c: Dictionary = f.camps[0]; var at := Vector2(c.at.x, c.at.z); var tile := Vector2i(((at + Vector2(14, 0)) / Data.TILE).floor()); ok(w.fac.can_place("miner", tile) == "Squatters hold this ground", "the ghost says why: '%s'" % w.fac.can_place("miner", tile))
	var hold: Dictionary = f.camps[4]; ok(w.fac.holder(Vector2(hold.at.x - 20.0, hold.at.z)).ends_with("holds this ground"), "a house too"); ok(hold.things.size() == 2 and c.things.size() > 3, "of a house only the banner, of squatters the camp")
	ok(f.round(at, 0.4).distance_to(at) > 0.6, "the banner is walked around")
	await pump.call(8); var tent: Array = c.things.filter(func(m): return m[0].begins_with("tent"))[0]; var mid: Vector3 = (tent[1] as Transform3D).origin + Vector3.UP * 0.8; var side: Vector3 = (tent[1] as Transform3D).basis.x
	ok(p.solid.reach(mid + side * 6.0, -side, 12.0) < 6.0, "the camera stops before a tent: %.1f" % p.solid.reach(mid + side * 6.0, -side, 12.0))
	p.pos = w.terrain.at(at + Vector2(2.0, 0)); s.players[1].pos = p.pos; var o: Vector3 = p.pos + Vector3.UP * 1.6; var dir: Vector3 = (c.at + Vector3.UP * 1.6 - o).normalized()
	f._seen.clear(); var t: Dictionary = f.aim(o, dir); ok(t.get("use", "x") == "" and t.text.contains("still hold"), "while some live: %s" % t)
	s.parts.dev.unseen[1] = true   # two steps from its fire it would see you within a second
	await pump.call(20); var foes: Array = s.ents.values().filter(func(e): return e.kind == "enemy"); ok(foes.size() > 0, "the garrison is up")
	ok(w.ents.view.values().any(func(e): return e.kind == "enemy" and f.hides(e)), "who has seen nobody is in no arrow and no music"); s.parts.dev.unseen.erase(1)
	for e in foes: s.ents.erase(e.id)
	for h in part.list: if h.q.id == 0: h.left = []; h.inside = []
	await pump.call(70); t = f.aim(o, dir); ok(t.get("use", "") == "banner", "nobody left: %s" % t)
	ok(f.use(t), "held"); f.step(1.0); ok(f._ring.visible and f._ring.value > 0.2, "the ring fills"); f.released("use"); ok(not f._ring.visible, "let go")
	f.use(t); for i in 7: f.step(0.5)
	await pump.call(30); ok(c.broken and part.list[0].broken, "the banner is cut"); ok(w.fac.can_place("miner", tile) != "Squatters hold this ground", "the ground is free"); ok(f.round(at, 0.4) == at, "nothing in the way of who walks there"); var down: Array = c.things.filter(func(m): return m[0].begins_with("tent"))[0]; var was: Vector3 = (down[1] as Transform3D).origin + Vector3.UP * 0.8; ok(p.solid.reach(was + (down[1] as Transform3D).basis.x * 6.0, -(down[1] as Transform3D).basis.x, 12.0) > 6.0, "nor of the camera")
	var q := at + Vector2(0, 12); part.spoils[77] = [0, q, 100.0]; await pump.call(20); ok(f.left.has(77), "lies there"); var had: int = s.storage.get("blade_shard", 0); p.pos = w.terrain.at(q); s.players[1].pos = p.pos; await pump.call(40)
	ok(not f.left.has(77) and s.storage.get("blade_shard", 0) == had + 1, "walked up: %s %d" % [f.left, s.storage.get("blade_shard", 0)]); leave(w)

# ---------------------------------------------------------------- the offering
## A guest's or a host's world at the rank before one that asks for two goods, a scriptorium beside you.
func giver_() -> Array:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var put: Callable = h[5]
	var desk: Factory.B = await put.call("study", Vector2i(43, 39)); p.pos = w.terrain.at(desk.center() + Vector2(-desk.size - 1.0, 0)); s.players[1].pos = p.pos
	s.level = 6; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[6].pct; await seconds(0.7)
	return [w, s, p, w.feature("offering")]
func test_offering_card() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]
	var a: Dictionary = f.asks(); ok(a == Data.offer(7, 0) and a.size() == 2, "two goods: %s" % [a]); s.storage.brass = a.brass - 10; s.storage.motor = 500; await seconds(0.7)
	var all := func(c: String) -> Array: return w.hud.win.find_children("*", c, true, false).filter(func(q): return q.is_visible_in_tree())
	var btn := func(t: String) -> Array: return all.call("Button").filter(func(q): return q.text == t)
	w.hud.open("research"); await frames(30)
	ok(all.call("Label").any(func(l): return l.text == "Offering for " + Data.PROPHECIES[7].title), "the card"); ok(btn.call("Give").size() == 2 and btn.call("Give all").size() == 1, "a button for each and one for all")
	ok(not btn.call("Give")[0].disabled, "at the scriptorium")
	var near := p.pos; p.pos = w.terrain.at(p.p2() + Vector2(-60, 0)); w.hud.refresh(); ok(btn.call("Give").all(func(b): return b.disabled) and btn.call("Give all")[0].disabled, "not from afar"); p.pos = near; s.players[1].pos = near; w.hud.refresh()
	btn.call("Give")[0].pressed.emit(); await seconds(0.7); ok(s.parts.offering.given().get("brass", 0) == a.brass - 10 and s.storage.get("brass", 0) == 0 and f.got("brass") == a.brass - 10, "all the stores had: %s" % [f.given])
	ok(all.call("Label").any(func(l): return l.text == "%s / %s" % [Data.fmt(a.brass - 10), Data.fmt(a.brass)]), "it is counted on the card"); ok(btn.call("Give")[0].disabled, "nothing left of it")
	s.storage.brass = 500; w.hud.refresh(); await seconds(0.7); btn.call("Give all")[0].pressed.emit(); await seconds(0.7); ok(s.level == 6 and s.parts.offering.lacks().is_empty() and s.storage.motor == 500 - a.motor, "complete: %s" % [s.parts.offering.lacks()]); ok(btn.call("Give").is_empty() and btn.call("Give all").is_empty(), "no button is left")
	w.hud.close(); s.spice.nat.extracted = 0.0; s.level = 2; await seconds(0.7); w.hud.open("research"); await frames(30); ok(f.asks().is_empty() and not all.call("Label").any(func(l): return l.text.begins_with("Offering for")), "no card where none is asked"); w.hud.close(); s.level = Data.PSALMS.skill.level; await seconds(0.7); w.hud.open("research"); await frames(30); ok(all.call("Label").any(func(l): return l.text == Data.PSALMS.skill.name), "the Psalm of Skill stands among the psalms"); w.hud.close(); leave(w)
func test_offering_hud() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; s.level = 5; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[5].pct; await seconds(0.7)
	var says := func() -> Array: return w.hud.owed.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)
	var a: Dictionary = f.asks(); for k in a: s.storage[k] = 0
	w.hud.refresh(); ok(not w.hud.owed.visible, "with the manna still to take, the goods wait"); Settings.v.hud = 1; w.hud.refresh(); ok(w.hud.owed.visible and says.call() == a.values().map(func(count): return "0 / %s" % UI.short(count)), "all asked for, under the rank: %s" % [says.call()]); ok(w.hud.rank.text.contains("next in") and w.hud.bar.color == UI.SPICE, "manna first: %s" % w.hud.rank.text)
	s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[6].pct * 1.01; await seconds(1.2); ok(s.level == 5 and w.st.ext >= Data.PROPHECIES[6].pct * w.st.reserve, "the manna is there, the rank is not: %d" % s.level)
	ok(w.hud.rank.text.contains("offering") and w.hud.bar.color == UI.COPPER and w.hud.bar.value == 0.0, "the bar says what is wanting: %s" % w.hud.rank.text); Settings.v.hud = 0; w.hud.refresh(); ok(w.hud.owed.visible and w.hud.rank.visible, "and it stays in view")
	ok(Discord.rank(w.st, f.waits()).contains("offering") and not Discord.rank(w.st).contains("offering"), Discord.rank(w.st, f.waits()))
	var o := range(Data.OBJECTIVES.size()).filter(func(i): return Data.step_rank(i) == 6); ok(not o.is_empty(), "a step of that rank"); w.obj = [o[0], 0]; Settings.v.guide = true; w.hud._step = -1; w.hud.refresh()
	ok(w.hud._lack(o[0]) == 0.0 and w.hud._owes(o[0]) and w.hud.obj_text.text == "Make what the offering asks for", "the guide: %s" % w.hud.obj_text.text)
	s.storage[a.keys()[0]] = 500; w.hud.refresh(); await seconds(0.7); ok(w.hud.obj_text.text == "Give the offering at the scriptorium" and w.hud.goal()[1] == Data.BUILDINGS.study.name, "and shows the way: %s %s" % [w.hud.obj_text.text, w.hud.goal()])
	f.give(a.keys()[0]); await seconds(0.7); ok(w.hud.bar.value > 0.0 and says.call()[0] == "%s / %s" % [UI.short(a.values()[0]), UI.short(a.values()[0])], "given: %s" % [says.call()]); leave(w)
## What a rank asks for in a fight stands where its goods do, and the guide leads there.
func test_boons_hud() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; s.raid_t = 900.0; s.level = 9; s._step_to(Data.step("captain"))
	var was: bool = Settings.v.guide; Settings.v.guide = true; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[10].pct * 1.01; await seconds(1.5)
	var texts := func() -> Array: return w.hud.win.find_children("*", "Label", true, false).filter(func(q): return q.is_visible_in_tree()).map(func(q): return q.text)
	ok(f.foe(10) == {captains = 1} and f.waits(), "told by the host: %s" % [f.foe(10)])
	w.hud.open("research"); await frames(30); ok("Defeat a captain in his keep" in texts.call() and "and a captain defeated" in texts.call(), "on the card and in the list: %s" % [texts.call().filter(func(x): return x.contains("captain"))])
	w.hud.close(); var o: Offering = s.parts.offering; o.given(); o._given = s.offer(10).duplicate(); s.emit.call("offered", [o._given.duplicate(), 10], 0); await seconds(1.5); w.hud.refresh()
	ok(w.hud.rank.text.contains("captain") and w.hud.obj_text.text.begins_with("Defeat\u0020a captain"), "on the line and the card: %s / %s" % [w.hud.rank.text, w.hud.obj_text.text])
	ok(w.hud.obj_why.text.replace("\u00a0", " ").ends_with("Declare war on his house first") and Offering.first({captains = 2}) == "Declare war on their houses first" and Offering.first({serpent = true}) == "", "and what comes before: %s" % w.hud.obj_why.text)
	var g: Array = w.hud.goal(); ok(not g.is_empty() and g[1] in Data.KEEPS.captains, "and the mark leads to a keep: %s" % [g])
	w.hud.open("map"); await frames(30); var l: Array = texts.call(); ok("Og of Bashan" in l and "Stores +20%" in l and "Crooked serpent" in l and "Regrowth +25%" in l, "who can be beaten stands beside the map: %s" % [l]); w.hud.close()
	Settings.v.guide = was; leave(w)
func test_offering_guess() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var f = h[3]
	var a: Dictionary = f.asks(); var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null   # as a guest
	f.give(); ok(f.got("brass") == a.brass and f.got("motor") == a.motor and w.st.storage.brass == had.brass - a.brass and not f.waits(), "given at once: %s" % [w.st.storage.brass])
	f.give(); ok(w.st.storage.brass == had.brass - a.brass, "and only once")
	w.st.storage = had.duplicate(); w.guess.caught_up(Net.sent); ok(f.got("brass") == 0 and w.st.storage == had and w.guess._spent.is_empty(), "refused: all of it is back")
	f.give("brass"); w._on("offered", [{brass = 20}, 7]); ok(f.got("brass") == a.brass, "the host's word on others does not undo yours"); w.guess.caught_up(Net.sent); ok(f.got("brass") == 20, "then its word counts: %d" % f.got("brass"))
	w._on("offered", [{}, 8]); ok(f.got("brass") == 0, "what is for another rank counts for nothing"); Net.sim = sim; leave(w)
## Who has a keyboard or a controller hears of the trowel.
func test_trowel_told() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var put: Callable = h[5]
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); p.set_build("belt1"); w.hud._hint(); ok(w.hud.hint.text.contains("{trowel}"), "while you place: %s" % w.hud.hint.text)
	p.set_build(""); w.hud.open_machine(smelter); await frames(3); var keys := func() -> bool: return w.hud.win.find_children("*", "Control", true, false).any(func(q): return q is UI.Keys and q.text.contains("{trowel}"))
	ok(keys.call(), "and in the window of what can be raised"); w.hud.close()
	w.st.techs = {}; ok(w.feature("trowel").hand_hint() == "", "not before anything can be"); leave(w)
## Why a thing cannot go where you aim stands on a plate under the crosshair, and no longer in the line of keys.
func test_why_plate() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var put: Callable = h[5]; var hud = w.hud
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); p.set_build("smelter")
	for i in 12: var d := w.terrain.at(smelter.center()) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)   # at the ground below it, which is where the ghost goes
	await frames(3); var mid: Vector2 = hud.main.size * 0.5
	ok(p.why != "" and hud.no_plate.is_visible_in_tree() and hud.no_l.text == p.why, "it says why: %s, %s" % [p.why, hud.no_l.text]); ok(hud.no_plate.position.y > mid.y and absf(hud.no_plate.position.x + hud.no_plate.size.x * 0.5 - mid.x) < 2.0, "just under the crosshair: %s" % hud.no_plate.position)
	hud._hint(); ok(not hud.hint.text.contains(p.why) and hud.hint.text.ends_with(Data.BUILDINGS.smelter.name), "the keys name the building only: %s" % hud.hint.text)
	var why := p.why; p.set_physics_process(false); p.set_process(false); p.why = ""; hud._no(0.1); ok(hud.no_plate.visible and hud.no_l.text == why, "it stays a moment"); hud._no(0.1); ok(not hud.no_plate.visible, "and goes with the reason")
	p.why = why; hud._no(0.0); hud.command("bare"); hud.command("bare"); ok(hud.no_plate.visible and not hud.no_plate.is_visible_in_tree(), "F1 hides it with all else"); hud.command("bare")
	p.set_build(""); hud._no(0.0); ok(not hud.no_plate.visible, "nothing in hand, nothing said"); leave(w)

# ---------------------------------------------------------------- the ledger
const LedgerTrace := preload("res://scripts/client/features/ledger.gd")
func test_ledger_page() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f = w.feature("ledger"); var part: Part = s.parts.ledger
	p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; s.storage.ore_fe = 600; s.threat = -1e9; await seconds(0.7)
	var put := func(type: String, at: Vector2i) -> Factory.B: s.request(1, "build", [type, at, 0]); await frames(1); return w.fac.at(at)
	var port: Factory.B = await put.call("port", Vector2i(38, 43)); await put.call("belt1", Vector2i(39, 43)); var fire: Factory.B = await put.call("smelter", Vector2i(40, 43)); await put.call("belt1", Vector2i(42, 43))
	var idle: Factory.B = await put.call("smelter", Vector2i(44, 39)); s.request(1, "filter", [port.id, "ore_fe"]); s.request(1, "recipe", [port.id, "0"]); ok(port != null and fire != null and idle != null, "a factory")
	await seconds(6.0); w.hud.command("stores"); await seconds(1.5); ok(w.hud.tab == "stores" and part.watching.is_empty() and f.told.is_empty(), "the stores alone ask for nothing")
	var find := func(t: String) -> Button:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and q.is_visible_in_tree(): return q
		return null
	var tabs: Control = w.hud.win.find_children("*", "PanelContainer", true, false).filter(func(q): return q.is_in_group("tabs"))[0]; ok(tabs.get_parent().get_index() == 0, "a controller turns these tabs, as those of the market")
	find.call("Ledger").pressed.emit(); await seconds(2.5); ok(w.hud.pages.stores.tab == 1 and part.watching.keys() == [1] and f.told.has(Data.IDX.ore_fe), "open, it is told: %s" % [f.told.keys()])
	ok(f.losing(Data.IDX.ore_fe) and not f.losing(Data.IDX.plate) and f.order()[0] == Data.IDX.ore_fe, "ore is only used, and stands first: %s" % [f.order()])
	var row := func(id: int) -> Button:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.get_meta("row", -1) == id: return q
		return null
	ok(row.call(Data.IDX.plate) != null and row.call(f.power()) != null and row.call(f.talents()) != null and row.call(Data.IDX.ore_fe).get_meta("what") == "ledger%d" % Data.IDX.ore_fe, "a row for each, known to a controller")
	row.call(Data.IDX.plate).pressed.emit(); await seconds(6.0); var says: Array = w.hud.win.find_children("*", "Label", true, false).map(func(q): return q.text)
	ok(f.open_id == Data.IDX.plate and "2 × Refiner's fire" in says, "which machines: %s" % [says.filter(func(t): return "Refiner" in t)]); ok("1 stands still: needs iron ore" in says, "and why one stands: %s" % [says.filter(func(t): return "still" in t)])
	# further back
	ok(f.span == 0 and find.call("10 min") != null and find.call("Last ten minutes") == null, "ten minutes first"); var first: Array = f.order()
	find.call("All").pressed.emit(); await seconds(1.5); ok(f.span == 3 and part.spans[1] == 3 and f.told_span == 3, "the whole garden: %s %s" % [part.spans, f.told_span]); ok(f.values(Data.IDX.ore_fe).size() == 4 and f.values(Data.IDX.ore_fe)[3] > 0.0 and f.values(f.power()).size() == 4, "its columns are filled: %s" % [f.values(Data.IDX.ore_fe)])
	ok(f.order() == first and f.losing(Data.IDX.ore_fe), "no row moves"); var traces: Array = w.hud.win.find_children("*", "Control", true, false).filter(func(q): return q is LedgerTrace.Trace); ok(traces.size() > 0 and traces.all(func(q): return q.stretch) and traces.any(func(q): return q.made.size() > 0), "and the lines are of it")
	var stale: PackedByteArray = part.nat.pack(1); f.on("ledger", stale); ok(f.told_span == 3, "an answer to another question is not shown")
	f.span = 1; f.told_span = 3; ok(f.values(Data.IDX.ore_fe).size() == 2, "nothing under a span before the host has told of it"); f.span = 3
	find.call("10 min").pressed.emit(); await seconds(0.5); ok(f.span == 0 and part.spans[1] == 0 and f.told_span == 0, "and back")
	p.pos = w.terrain.at(Vector2(120, 110)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; await frames(2); var show_: Button = null
	for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == "Show" and "needs iron ore" in str(q.get_meta("what")): show_ = q
	show_.pressed.emit(); await frames(3); ok(w.hud.win == null and f.mark == idle.id and w.hud.goal() == [idle.center(), idle.def.name], "it leads to it: %s" % [w.hud.goal()]); ok(part.watching.is_empty(), "closed, nobody is told")
	p.pos = w.terrain.at(idle.center() + Vector2(5, 0)); await frames(3); ok(f.mark == 0 and f.goal().is_empty(), "until you are there")
	w.hud.command("stores"); await seconds(1.5); ok(w.hud.pages.stores.tab == 1 and part.watching.keys() == [1], "it opens where you left it"); w.hud.close(); await frames(3); ok(part.watching.is_empty(), "and closes"); leave(w)
## Taking back: the host's own game does it, and a guest sees it before the host has answered. The host's word wins.
func test_undo() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f = w.feature("undo"); p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos
	var row := func(x: int) -> Array: return range(4).map(func(i): return [Vector2i(x + i, 36), 0])
	ok(f.hinted("done") == "done", "nothing to take back, nothing offered"); w.guess.act("line", ["wall", row.call(36)]); await seconds(0.4)
	ok(f.deeds.size() == 1 and f.deeds[0][0] == "built" and f.deeds[0][1].size() == 4, "told of it: %s" % [f.deeds]); ok(f.hinted("done\nWall") == "done     {undo} undo\nWall", "offered: %s" % f.hinted("done\nWall"))
	var had: int = s.storage.values().reduce(func(a, count): return a + count, 0); p.command("undo"); await seconds(0.4)
	ok(w.fac.at(Vector2i(36, 36)) == null and s.fac.at(Vector2i(36, 36)) == null and f.deeds.is_empty() and s.storage.values().reduce(func(a, count): return a + count, 0) > had, "taken back: %s" % [f.deeds])
	# as a guest
	w.guess.act("line", ["wall", row.call(36)]); await seconds(0.4); var told := []; var ids: Array = f.deeds[-1][1].duplicate(); s.emit = func(m, d, _to = 0): told.append([m, d])
	var plate: int = w.st.storage.plate; Net.sim = null; p.command("undo"); ok(ids.all(func(id): return not w.fac.all.has(id)) and w.st.storage.plate > plate and f.deeds.is_empty(), "gone at once, and paid back")
	w._on("undo", [Net.sent, [], []]); ok(ids.all(func(id): return w.fac.all.has(id)) and w.fac.at(Vector2i(39, 36)) != null, "the host kept them: there again")
	Net.sim = s; w._on("undo", [Net.sent, [["built", ids, Undo.REACH]], null]); Net.sim = null; p.command("undo"); w._on("undo", [Net.sent, [], ids]); ok(ids.all(func(id): return not w.fac.all.has(id)) and f._kept.is_empty(), "the host took them: they stay gone")
	# what is still on its way is left to the host: nothing older disappears in its place
	w._on("undo", [Net.sent, [["built", [], Undo.REACH], ["built", [ids[0]], Undo.REACH]], null]); w.placed([ids[0], "wall", Vector2i(36, 36), 0, 100.0, "", ""], false)
	w.guess.act("build", ["wall", Vector2i(40, 40), 0]); var temp: int = w.fac.at(Vector2i(40, 40)).id; p.command("undo"); ok(w.fac.all.has(ids[0]) and w.fac.all.has(temp) and f.deeds.size() == 2, "waits for the host"); w._on("badd", [9001, "wall", Vector2i(40, 40), 0, 100.0, "", ""]); w._on("bdel", [9001, false]); w._on("undo", [Net.sent, [["built", [], Undo.REACH]], [9001]]); w.guess.caught_up(Net.sent)
	ok(w.fac.at(Vector2i(40, 40)) == null and w.fac.all.has(ids[0]) and f.deeds.size() == 1 and w.guess._spent.is_empty(), "and then it is gone, with no guess left: %s" % [f.deeds])
	Net.sim = s; leave(w)
# ---------------------------------------------------------------- take one like it
func test_clear_area() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f = w.feature("clear"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); p.pos = w.terrain.at(Vector2(0, 26)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.4; p.pitch = -0.2; await seconds(0.5)
	var hit := func(b: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)
	s.request(1, "line", ["belt1", range(5).map(func(i): return [Vector2i(i, 15), 0])]); s.request(1, "build", ["smelter", Vector2i(1, 17), 0]); await seconds(0.3); var many := w.fac.all.size()
	p.command("remove"); ok(not f.busy(), "on foot it is as ever"); p.command("remove"); p.command("overview"); await seconds(0.6); p.command("remove"); ok(f.busy() and w.hud.tab == "", "from above the frame waits")
	await to.call(Vector2(5, 31)); await frames(2); ok(f.picks == [w.fac.at(Vector2i(2, 15))] and f._lit.size() > 0, "what a press would take glows: %s" % [f.picks]); await to.call(Vector2(-9, 31)); await frames(2); ok(f.picks.is_empty() and f._lit.is_empty(), "and nothing on bare ground")
	await to.call(Vector2(-3, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 39)); await frames(2); ok(f.picks.size() == 6 and f._lit.size() > 1 and f._frame.plate.visible and f._frame.words.text == "Take down 6" and f._frame.more.get_child_count() > 0, "%d glow, and it says what comes back: %s" % [f.picks.size(), f._frame.words.text])
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.removing and not f._frame.drawn and f.picks.is_empty() and not f._frame.plate.visible, "the right button lets it stand"); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.2); ok(w.fac.all.size() == many, "nothing is gone")
	await to.call(Vector2(-3, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 39)); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.4); ok(w.fac.all.size() == many - 6 and s.fac.at(Vector2i(2, 15)) == null and s.fac.at(Vector2i(1, 17)) == null and p.removing, "all six gone: %d of %d" % [w.fac.all.size(), many])
	p.command("undo"); await seconds(0.4); ok(w.fac.all.size() == many and s.fac.at(Vector2i(1, 17)) != null, "one undo brings them back")
	# a guest sees it at once, and what the host keeps stands again
	var ids: Array = [w.fac.at(Vector2i(0, 15)).id, w.fac.at(Vector2i(1, 17)).id]; var had: Dictionary = w.st.storage.duplicate(); Net.sim = null; w.guess.act("clear", [ids]); ok(ids.all(func(id): return not w.fac.all.has(id)) and w.st.storage != had, "gone at once, and paid back")
	w._on("cleared", [Net.sent, PackedInt32Array([ids[0]])]); ok(not w.fac.all.has(ids[0]) and w.fac.all.has(ids[1]) and w.feature("undo")._kept.is_empty(), "the host kept one"); Net.sim = s; leave(w)
func test_moving_hand() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f = w.feature("moving"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); p.pos = w.terrain.at(Vector2(0, 26)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.0; p.pitch = -0.2; await seconds(0.5)
	var hit := func(button: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(3)
	s.request(1, "line", ["belt1", range(5).map(func(i): return [Vector2i(i, 15), 0])]); s.request(1, "build", ["smelter", Vector2i(1, 17), 0]); await seconds(0.3); var many := w.fac.all.size(); var b: Factory.B = w.fac.at(Vector2i(1, 17)); s.fac.at(Vector2i(1, 17)).inv = {plate = 3}
	p.command("overview"); await seconds(0.6); p.command("remove"); p.command("swap"); ok(f.busy() and not p.removing and w.busy() == f, "Q goes over to picking up"); p.command("swap"); ok(not f.busy() and p.removing and p.sky.on(), "and back, still from above"); p.command("swap")
	await to.call(Vector2(3, 36)); ok(f.picks == [b] and f._lit.size() > 0, "it glows: %s" % [f.picks]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); ok(f.held == [b] and w.fac.at(Vector2i(1, 17)) == b, "in the hand, and still there")
	await to.call(Vector2(-9, 37)); ok(f._g.visible and f._red == 0, "there is room"); p.command("turn"); await frames(2); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(3)
	ok(f.held.is_empty() and f.busy() and w.fac.at(Vector2i(1, 17)) == null and b.rot == 1 and b.pos.x < -3 and w.fac.at(b.pos) == b and b.data.has("vk") and s.fac.at(b.pos) != null and s.fac.at(b.pos).inv == {plate = 3}, "set down, turned: %s" % b.pos)
	# an area, and no room for it
	await to.call(Vector2(-1, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 33)); ok(f._frame.words.text == "Pick up 5", f._frame.words.text); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(f.held.size() == 5, "five: %d" % f.held.size())
	await to.call((Vector2(b.pos) + Vector2.ONE * 1.5) * 2.0); ok(f._red > 0 and w.hud.no_plate.visible and w.hud.no_l.text == "%d cannot stand here" % f._red, "red over what stands there: %d, %s" % [f._red, w.hud.no_l.text]); ok(not p.sky.points() or w.hud.no_plate.position.x > p.sky.point().x, "beside the pointer from above: %s to %s" % [w.hud.no_plate.position, p.sky.point()]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(f.held.size() == 5, "and it stays in the hand")
	p.command("mirror"); await frames(2); ok(f._g.visible and f.turns >= 4, "mirrored"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.held.is_empty() and f.busy() and w.fac.at(Vector2i(2, 15)) != null, "left where it was"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not f.busy(), "done")
	ok(w.fac.all.size() == many, "none more, none fewer"); p.command("undo"); await seconds(0.3); ok(b.pos == Vector2i(1, 17) and b.rot == 0, "one undo")
	# out of the window, for this one alone
	p.sky.show(false); await seconds(0.3); f.take([b]); ok(f.held == [b] and p.overview, "from the window"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not f.busy() and not p.overview, "and the view goes with it")
	# a guest sees it at once, and what the host will not do goes back
	Net.sim = null; w.guess.act("move", [[b.id], Vector2i(-6, 17), 0]); ok(b.pos == Vector2i(-6, 17), "at once"); w._on("resettled", [w.my_id, Net.sent, PackedByteArray(), 0]); ok(b.pos == Vector2i(1, 17) and f._was.is_empty(), "the host would not")
	w.guess.act("move", [[b.id], Vector2i(-6, 17), 0]); var mine := Net.sent; var word := func(who: int, q: int, x: int) -> void: var raw := var_to_bytes([PackedInt32Array([b.id, x, 17, 0]), {}]); w._on("resettled", [who, q, raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()])
	word.call(77, 3, -5); ok(b.pos == Vector2i(-5, 17), "a friend was first"); w._on("resettled", [w.my_id, mine, PackedByteArray(), 0]); ok(b.pos == Vector2i(-5, 17), "and there it stays"); Net.sim = s; leave(w)
## `masons_` with everything that stands put straight into the client's world, so that no place is too picky for it.
func copiers_() -> Array:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; s.gifts.clear(); w.st.gifts = {}; var f = w.feature("copy")
	var aim := func(at: Vector3) -> void:
		for i in 12: var d := at - w.player.cam.global_position; w.player.yaw = atan2(-d.x, -d.z); w.player.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	return [w, s, w.player, f, aim]
## The ring round what reaches somewhere: in the hand, and when you look at it. What it lights is what the rules mean.
func test_reach() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("reach"); var id := [6000]
	var put := func(type: String, at: Vector2i) -> Factory.B: id[0] += 1; w.placed([id[0], type, at, 0, float(Data.BUILDINGS[type].hp), "", ""], false); return w.fac.all[id[0]]
	var lit := func(b: Factory.B) -> bool: return f._slot.has(b.id) and b.center().distance_to(f._at) <= f._far
	var ground := w.terrain.at(Vector2(83, 75)); await aim.call(ground); p.set_build("smelter"); await seconds(0.3); ok(f._of == "" and not f._ring.visible, "a furnace reaches nowhere")
	var near: Factory.B = put.call("smelter", Vector2i(46, 38)); var stream: Factory.B = put.call("belt1", Vector2i(46, 42)); var away: Factory.B = put.call("crate", Vector2i(75, 38)); var vine: Factory.B = put.call("vineyard", Vector2i(36, 34))
	for type: String in f.KINDS: ok(f.far(type) > 0.0, type); for t in range(1, (Tiers.count(type) if Tiers.OF.has(type) else 1) + 1): ok(f.far(type, t) >= f.far(type) - 0.01, "%s %d: %.0f m" % [type, t, f.far(type, t)])
	w.feature("trowel").chosen.clear(); p.set_build("turret"); await seconds(0.8); ok(f._of == "turret" and f._ring.visible and f._shown == 1.0 and f._laid.z == 26.0, "an eye in the hand: %s" % f._laid)
	ok(f._at.distance_to((Vector2(p.path[0][0]) + Vector2(0.5, 0.5)) * Data.TILE) < 0.02, "round the tile it would stand on: %s" % f._at); ok(lit.call(near) and not lit.call(stream) and f._slot.has(away.id) and not lit.call(away), "a furnace is covered, a stream needs no eye, and the far chest lies outside")
	var high: PackedFloat32Array = f._mat.get_shader_parameter("high"); var e: Vector2 = f._at + Vector2(0, 26); ok(absf(high[f.N / 4] - maxf(w.garden.level, w.terrain.height(e.x, e.y))) < 0.01, "it lies on the ground")
	w.st.mods = {sight = 0.5}; f.step(0.0); ok(f._laid.z == 13.0, "in the dark it sees half as far"); w.st.mods = {}
	p.command("swap"); await frames(2); ok(f._laid.z == f.far("turret", 2), "the tier in your hand"); w.feature("trowel").chosen.clear()
	p.set_build("grove"); await seconds(0.4); ok(lit.call(stream) and not lit.call(near), "a grove keeps streams"); p.set_build("hive"); await seconds(0.4); ok(lit.call(vine) and not lit.call(near), "bees go to what blossoms"); p.set_build("repair"); await seconds(0.4); ok(lit.call(stream) and lit.call(near), "a balm mends all")
	var late: Factory.B = put.call("crate", Vector2i(45, 36)); await frames(2); ok(lit.call(late), "what comes meanwhile"); w.gone(late.id, false, true); await frames(2); ok(not f._slot.has(late.id), "and goes")
	p.set_build(""); await seconds(0.5); ok(f._of == "" and not f._ring.visible and f._slot.is_empty(), "put away")
	var pot: Factory.B = put.call("potter", Vector2i(41, 36)); var chest: Factory.B = put.call("crate", Vector2i(48, 36)); await aim.call(spot_(w, pot)); await seconds(0.6); ok(f._of == "potter" and f._laid.z == Data.CLAY.reach and lit.call(chest) and not lit.call(near) and not f._slot.has(pot.id), "one that stands, when you look at it: %s" % f._of)
	for b: Factory.B in w.fac.all.values(): if f._slot.has(b.id) and b.type == "crate": ok(lit.call(b) == Servants.reaches(pot, b.center()), "as its servants have it")
	var one: Factory.B = put.call("turret", Vector2i(39, 40)); var two: Factory.B = put.call("turret", Vector2i(42, 40)); await aim.call(spot_(w, one)); await seconds(0.5); ok(f._key == "#%d" % one.id and lit.call(two) and not f._slot.has(one.id), "an eye: %s" % f._key)
	await aim.call(spot_(w, two)); await seconds(0.16); ok(f._key == "#%d" % two.id and lit.call(one) and not f._slot.has(two.id), "straight on to the next: the first is one of the others now")
	@warning_ignore("integer_division")
	var room: int = f._lit.multimesh.instance_count; for i in 300: put.call("crate", Vector2i(100 + i % 20 * 2, 100 + i / 20 * 2))
	await frames(12); ok(f._lit.multimesh.instance_count > room and lit.call(chest) and f._slot.size() >= 301, "room for more: %d" % f._slot.size())
	await aim.call(ground + Vector3.UP * 30.0); await seconds(0.5); ok(f._of == "", "you look away"); leave(w)
## Where to look at it from the open ground south of it.
func spot_(w: World, b: Factory.B) -> Vector3:
	if b.kind != "shell": return w.terrain.at(b.center()) + Vector3.UP * (0.15 if Factory.beltlike(b) or b.type == "track" else 0.8)
	var at := w.terrain.at(b.center()); at.y = b.level + [0.02, Data.ROOM_H, 2.0][b.def.layer]; return at
## After a fault in the Rust core the player is told once, and the save from before it stays for good.
func test_fault_told() -> void:
	var w := world(true); await frames(2); var dir := Saves.dir; var temp: bool = Settings.temp; var name_: String = Net.save_name; Settings.temp = false; Saves.dir = "user://test_fault_%d/" % OS.get_process_id(); Net.save_name = "Fault"; Net._faults = 0
	var held := func() -> int: return Saves.copies("Fault").filter(func(c): return "-first" in c.file).size()
	ok(Net.save_now() == "" and held.call() == 0, "saved, and nothing is held"); Engine.print_error_messages = false; _at_fault([]); Engine.print_error_messages = true; w.hud._faulty = false; for x in w.hud.toasts.get_children(): x.free()
	await frames(3); ok(w.hud.toasts.get_child_count() == 1, "told once: %d" % w.hud.toasts.get_child_count()); Net.sim.credits += 5.0; ok(Net.save_now() == "" and held.call() == 1, "the one from before is"); Net.sim.credits += 5.0; ok(Net.save_now() == "" and held.call() == 1, "and no other")
	OS.execute("rm", ["-rf", ProjectSettings.globalize_path(Saves.dir)]); Saves.dir = dir; Settings.temp = temp; Net.save_name = name_; leave(w)
func _at_fault(back: Array) -> void: back.append(NativeFaults.cause())
func test_copy_every() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var aim: Callable = h[4]; var t = w.feature("trowel"); var id := 5000; var seen := 0
	for type: String in Data.BUILDINGS:
		var d: Dictionary = Data.BUILDINGS[type]; if d.kind == "kit" or type in ["hub", "hatch"]: continue
		for tier in range(1, (Tiers.count(type) if Tiers.OF.has(type) else 1) + 1):
			id += 1; var rot := id % 2 if d.get("layer", 0) == 2 else id % 4; var at := Vector2i(41, 37)
			w.placed([id, type, at, rot, float(d.hp), "", ""], false); var b: Factory.B = w.fac.all[id]; if tier > 1: t._fit(id, tier, false)
			p.set_build(""); t.chosen.clear(); await aim.call(spot_(w, b)); p.command("copy"); seen += 1
			ok(p.build == type and p.rot == b.rot and t.build_tier(type) == tier, "%s %d turned %d: %s %d %d" % [type, tier, b.rot, p.build, p.rot, t.build_tier(type)])
			p.set_build(""); w.gone(id, false, true); await frames(1)
	ok(seen > 40, "all of them: %d" % seen); leave(w)
func test_copy_last() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var aim: Callable = h[4]; var ground := w.terrain.at(Vector2(75, 74))
	await aim.call(ground); p.command("copy"); ok(p.build == "", "nothing was in hand yet")
	w.placed([6001, "assembler", Vector2i(41, 37), 1, 100.0, "frame", ""], false); await aim.call(spot_(w, w.fac.all[6001]))
	var had: Dictionary = w.st.storage.duplicate(); p.command("trowel"); p.command("copy"); ok(p.build == "assembler" and not w.feature("trowel").out and w.st.storage == had, "in hand, the trowel is put away, and nothing is paid")
	ok(f.more("assembler") == [1, "frame", ""] and f.ghost_word("assembler", Vector2.ZERO) == Data.ITEMS.frame.name, "it comes along: %s %s" % [f.more("assembler"), f.ghost_word("assembler", Vector2.ZERO)])
	await frames(2); p.set_build("belt1"); await frames(2); ok(f.along.is_empty(), "something else in hand")
	p.set_build(""); await aim.call(ground); p.command("copy"); ok(p.build == "belt1", "the last one: %s" % p.build)
	p.set_build(""); w.gone(6001, false, true); w.placed([6002, "assembler", Vector2i(41, 37), 1, 100.0, "frame", ""], false); await aim.call(spot_(w, w.fac.all[6002])); p.command("copy")
	p.set_build(""); await aim.call(ground); w.gone(6002, false, true); await frames(1); p.command("copy"); ok(p.build == "assembler" and p.rot == 1 and f.more("assembler") == [1, "frame", ""], "with its settings: %s %d %s" % [p.build, p.rot, f.more("assembler")])
	p.command("remove"); p.command("copy"); ok(p.build == "assembler" and not p.removing, "also while taking down")
	f.chose(); p.set_build("assembler"); ok(f.more("assembler").is_empty(), "chosen in the menu: a fresh one")
	# what cannot be taken
	p.set_build(""); w.st.techs = w.st.techs.filter(func(q): return String(q) != Data.BUILDINGS.smelter.get("tech", "")); w.placed([6003, "turret", Vector2i(41, 37), 0, 100.0, "", ""], false); w.st.techs = []
	await aim.call(spot_(w, w.fac.all[6003])); p.command("copy"); ok(p.build == "", "not learned"); w.gone(6003, false, true)
	w.placed([6004, "hub", Vector2i(39, 33), 0, 100.0, "", ""], false); await aim.call(spot_(w, w.fac.all[6004])); p.command("copy"); ok(p.build == "", "nobody builds a temple"); leave(w)
func test_copy_settings() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var at := Vector2i(41, 37)
	for q in [["assembler", "frame", "", "frame", ""], ["sorter", "", "glass", "", "glass"]]:
		w.placed([7001, q[0], at, 0, 100.0, q[1], q[2]], false); var b: Factory.B = w.fac.all[7001]; await aim.call(spot_(w, b)); p.command("copy"); w.gone(7001, false, true)
		var sim: Sim = Net.sim; await aim.call(w.terrain.at(b.center())); ok(p.why == "" and p.path.size() == 1, "a plan: %s %s" % [p.why, p.path]); var spot: Vector2i = p.path[0][0]
		Net.sim = null; p._press(); p._release(); var mine: Factory.B = w.fac.at(spot); ok(mine != null and mine.recipe == q[3] and mine.filter == q[4], "%s at once on a guest: %s %s" % [q[0], mine.recipe if mine else "-", mine.filter if mine else "-"])
		w.guess.caught_up(Net.sent); Net.sim = sim; await frames(2); p._press(); p._release(); var theirs: Factory.B = s.fac.at(spot)
		ok(theirs != null and theirs.recipe == q[3] and theirs.filter == q[4] and w.fac.at(spot).recipe == q[3], "%s on the host: %s %s" % [q[0], theirs.recipe if theirs else "-", theirs.filter if theirs else "-"])
		p.set_build(""); if theirs: s.request(1, "remove", [theirs.id]); await frames(2)
	# a port keeps both its item and how many of it stay
	var count := str(Data.PORT_KEEP[3]); s.request(1, "build", ["port", at, 0, 1, count, "glass"]); var port: Factory.B = s.fac.at(at); ok(port != null and port.filter == "glass" and Factory.keeps(port) == Data.PORT_KEEP[3], "a port: %s %s" % [port.recipe if port else "-", port.filter if port else "-"]); s.request(1, "remove", [port.id])
	for bad in [["sword", "nothing"], [99, 99], [{}, []], ["plate", ""], ["", ""]]:
		s.request(1, "build", ["assembler", at, 0, 1] + bad); var b: Factory.B = s.fac.at(at); ok(b != null and b.recipe == Data.recipes_for("assembler")[0] and b.filter == "", "ignored: %s" % [bad]); if b: s.request(1, "remove", [b.id])
	s.techs.erase(Data.RECIPES.motor.get("tech", "")); ok(not s.can_make("motor"), "a lesson forgotten"); s.request(1, "build", ["assembler", at, 0, 1, "motor", ""]); var c: Factory.B = s.fac.at(at); ok(c != null and c.recipe != "motor", "a recipe nobody learned is ignored"); leave(w)

## The wheel of gestures: held, the mouse and the stick choose and the view stays, let go makes it. It ends by itself, by walking, and never starts where it has no place.
func test_gestures() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var f: Gestures = w.feature("gestures"); p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); p.control = true; p.weapon = 1; await seconds(1.0); ok(p.grounded and p.tool() == 1, "on your feet, the blade in hand")
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	key.call(KEY_9, true); await frames(2); ok(f.open and f.ring.visible and p.picking and f.chosen == -1, "held, it is there"); var yaw := p.yaw; var pitch := p.pitch
	p.turn_by(Vector2(0, 80)); await frames(2); ok(f.chosen == 3 and p.yaw == yaw and p.pitch == pitch, "the mouse moves the choice and not the view: %d" % f.chosen)
	p.turn_by(Vector2(0, -200)); await frames(2); ok(f.chosen == 0, "and back up: %d" % f.chosen)
	key.call(KEY_9, false); await frames(2); ok(not f.open and not f.ring.visible and p.mime == Figures.WAVE and p.pose_only() == Figures.WAVE and p.tool() == 0, "let go: a wave with an empty hand, %d" % p.pose_only())
	await seconds(Data.GESTURES.time[0] + 0.3); ok(p.mime == 0 and p.pose_only() == 0 and p.tool() == 1, "it ends by itself, and the blade is back")
	key.call(KEY_9, true); await frames(2); key.call(KEY_9, false); await frames(2); ok(not f.open and p.mime == 0, "nothing chosen, nothing made")
	key.call(KEY_9, true); await frames(2); key.call(KEY_6, true); key.call(KEY_6, false); await frames(2); ok(not f.open and p.mime == Figures.REST, "a number chooses at once: %d" % p.mime); key.call(KEY_9, false)
	await seconds(3.0); ok(p.mime == Figures.REST, "you stay sitting"); key.call(KEY_W, true); await seconds(0.4); key.call(KEY_W, false); ok(p.mime == 0, "until you walk")
	await seconds(1.0); p.make_mime(Figures.WAVE); key.call(KEY_W, true); await seconds(0.3); key.call(KEY_W, false); ok(p.mime == Figures.WAVE, "a wave goes along"); p.drop_deeds()
	await seconds(1.0); p.swims = true; p.make_mime(Figures.BOW); ok(p.mime == 0, "not in the water"); p.swims = false
	p.dead = true; p.make_mime(Figures.BOW); ok(p.mime == 0, "not dead"); p.dead = false
	p.armful = 7; p.make_mime(Figures.BOW); ok(p.mime == 0, "not with your arms full"); p.armful = 0
	p.make_mime(Figures.BOW); ok(p.mime == Figures.BOW, "else it does"); p.drop_deeds()
	# a controller: the stick chooses, the view stays, and a stick that springs back keeps its choice
	var axis := func(a: JoyAxis, v: float) -> void: var ev := InputEventJoypadMotion.new(); ev.device = 0; ev.axis = a; ev.axis_value = v; Input.parse_input_event(ev); Input.flush_buffered_events()
	var push := func(b: JoyButton, down: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	push.call(JOY_BUTTON_BACK, true); push.call(JOY_BUTTON_DPAD_LEFT, true); await frames(3); ok(f.open, "View and D-pad left"); yaw = p.yaw
	axis.call(JOY_AXIS_RIGHT_X, 0.87); axis.call(JOY_AXIS_RIGHT_Y, 0.5); await seconds(0.3); axis.call(JOY_AXIS_RIGHT_X, 0.0); axis.call(JOY_AXIS_RIGHT_Y, 0.0); await frames(3); ok(f.chosen == 2 and p.yaw == yaw, "the right stick: %d" % f.chosen)
	push.call(JOY_BUTTON_DPAD_LEFT, false); push.call(JOY_BUTTON_BACK, false); await frames(3); ok(not f.open and p.mime == Figures.BOW, "let go: %d" % p.mime); p.drop_deeds(); Pad.on = false; Pad.changed.emit()
	# the host takes a sign, and nothing else that only looks like one
	var me: Sim.P = s.players[1]; var say := func(o: Variant) -> int: Net._apply_state(1, [p.pos, 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, s.time + 100.0, 0, 0.0, 0, 0, o]); return me.only
	ok(say.call(Figures.CHEER) == Figures.CHEER and say.call(Figures.REST) == Figures.REST, "a sign without any weapon"); ok(say.call(200) == 0 and say.call(1) == 0 and say.call("wave") == 0 and say.call(Figures.REST + 1) == 0, "nothing else")
	# the pilgrims do what you do
	var m: Script = w.feature("multitude").get_script()
	for i in 5: ok(m.act_of(Figures.IDLE, 0.0, 0.0, Figures.WAVE + i) == 12 + i, "they copy %s" % Data.GESTURES.names[i])
	ok(m.act_of(Figures.IDLE, 0.0, 0.0, Figures.REST) == 3, "they sit with you"); ok(m.act_of(Figures.IDLE, 2.0, 0.0, Figures.WAVE) != 12, "not while you walk")
	leave(w)

# ---------------------------------------------------------------- look here
func test_beckon_look() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("beckon"); var part = s.parts.beckon; var ground := w.terrain.at(Vector2(75, 74))
	var point := func() -> Dictionary: f.command("beckon"); await frames(2); var entry: Dictionary = f.aimed.duplicate(); f.released("beckon"); return entry
	await aim.call(ground); var d: Dictionary = await point.call(); ok(d.get("what") == part.PLACE and d.pos.distance_to(ground) < 1.5, "the ground: %s" % [d]); ok(f.stood.size() == 1 and part.marks.get(1, {}).get("what") == part.PLACE, "a light here and at the host")
	ok(f.marks().size() == 1 and f.marks()[0][1].begins_with(String(w.my_stat()[1])), "named: %s" % [f.marks()]); await seconds(0.3); ok(f._lights[0].visible and f._lights[0].global_position.distance_to(d.pos) < 0.1, "and it stands there")
	p.command("beckon"); await frames(2); ok(not f.holding and f.marks().size() == 1, "a key that is let go at once")
	f.command("beckon"); await frames(2); f.dropped("beckon"); ok(not f.holding and part.marks[1].what == part.PLACE, "taken away, nothing is sent")
	f._said.clear(); f.command("beckon"); w.hud.open("map"); await frames(3); var was: Vector3 = part.marks[1].pos; f.released("beckon"); ok(not f.holding and part.marks[1].pos == was, "a window cancels"); w.hud.close(); await frames(3)
	# a chest, and a machine that waits
	w.placed([8001, "assembler", Vector2i(41, 37), 0, 100.0, "frame", ""], false); var b: Factory.B = w.fac.all[8001]; w.stuck[8001] = Data.IDX.plate; await aim.call(spot_(w, b)); f.command("beckon"); await frames(1); w.stuck[8001] = Data.IDX.plate
	ok(f.aimed.get("what") == part.BUILDING and f.aimed.id == 8001 and f.words(part.BUILDING, 8001) == "%s, needs %s" % [b.def.name, Data.ITEMS.plate.name.to_lower()], "why it stands: %s %s" % [f.aimed, f.words(part.BUILDING, 8001)]); f.dropped("beckon")
	# not through a wall
	var eye := p.cam.global_position; var far := w.terrain.at(Vector2(75, 66)) + Vector3.UP * 1.0; ok(f.sees(eye, far), "open ground"); ok(not f.sees(eye, far + Vector3.DOWN * 6.0), "not under the ground")
	w.gone(8001, false, true); for x in range(36, 40): w.placed([8100 + x, "floor", Vector2i(x, 36), 0, 100.0, "", ""], false); w.placed([8200 + x, "panel", Vector2i(x, 37), 1, 100.0, "", ""], false)
	var wall_: Factory.B = w.fac.all[8237]; var behind := Vector3(75, wall_.level + 1.0, 70); var before_ := Vector3(75, wall_.level + 1.0, 80)
	ok(not f.sees(before_, behind), "a wall is in the way"); ok(f.sees(before_ + Vector3.UP * 6.0, behind + Vector3.UP * 6.0), "over it is not: %s" % [f._blocked(before_ + Vector3.UP * 6.0, Vector3(0, 0, -1), 9.5)])
	await aim.call(Vector3(75, wall_.level + 1.2, 74)); var on_wall: Dictionary = f.pick(); ok(on_wall.get("what") == part.BUILDING and on_wall.id == 8237, "the wall itself: %s" % [on_wall])
	for x in range(36, 40): w.gone(8100 + x, false, true); w.gone(8200 + x, false, true)
	# a raider keeps the light while they walk, and takes it along
	var e := s.spawn("enemy", Vector2(75, 72)); e.kind = "enemy"; e.sub = "raider"; e.hp = 1e6; e.maxhp = 1e6; e.state = "idle"; await seconds(1.0)
	await aim.call(w.ents._at3(w.ents.view[e.id]) + Vector3.UP * 1.0); f._said.clear(); part._said.clear(); d = await point.call(); ok(d.get("what") == part.THING and d.id == e.id and f.words(d.what, d.id) == Data.ENEMIES.raider.name, "the raider: %s" % [d])
	var first: Vector3 = f.stood[1].pos; e.pos += Vector2(5, 0); await seconds(1.0); ok(f.stood.has(1) and f.stood[1].pos.distance_to(first) > 1.0, "it goes with them: %s %s" % [first, f.stood.get(1, {}).get("pos")])
	s.ents.erase(e.id); await seconds(0.8); ok(not f.stood.has(1), "gone with them")
	# a friend's, and no more than three in ten seconds of your own
	s.join(2, "Bo"); await seconds(0.8); w._on("beckon", [2, part.PLACE, 0, ground]); ok(f.stood.has(2) and f.marks().any(func(m): return m[1] == "Bo: Here"), "theirs: %s" % [f.marks()]); ok(f.colour(1) != f.colour(2), "in a colour of their own: %s %s" % [f.colour(1), f.colour(2)])
	f._said.clear(); f.stood.clear(); await aim.call(ground); for i in 3: await point.call()
	f.stood.clear(); await point.call(); ok(f.stood.is_empty(), "the fourth waits"); await seconds(Data.BECKON.per); await point.call(); ok(f.stood.has(1), "and goes later"); await seconds(Data.BECKON.life + 0.3); ok(f.stood.is_empty() and not f._lights[0].visible, "eight seconds")
	leave(w)
# ---------------------------------------------------------------- keys that can be changed
## Every action on another key: the game goes by it, every hint says so, and only what was moved is kept.
func test_keys_moved() -> void:
	var was := Pad.on; Pad.on = false; var w := world(); await frames(3); var p := w.player; var h = w.hud
	var free := [KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10]; for k in range(KEY_A, KEY_Z + 1): if not k in [KEY_W, KEY_B]: free.append(k)   # those two are to do nothing further down
	free.append_array([KEY_KP_PERIOD, KEY_KP_ENTER, KEY_PAUSE, KEY_SCROLLLOCK, KEY_F13, KEY_F14])
	for k in range(KEY_KP_0, KEY_KP_9 + 1): free.append(k)
	free.append_array([KEY_COMMA, KEY_PERIOD, KEY_SLASH, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH, KEY_MINUS, KEY_EQUAL, KEY_INSERT, KEY_DELETE, KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_KP_MULTIPLY, KEY_KP_DIVIDE])
	var given := {}; var n_ := 0; for a: String in Binds.all(): while free[n_] == Binds.first(a): n_ += 1
	for a: String in Binds.all():
		var piece: int = free.pop_at(-2 if free[-1] == Binds.first(a) else -1); ok(Binds.fits(a, piece), "%s may have %s" % [a, Binds.text(piece)]); Binds.put(a, piece); given[a] = piece
	for a: String in Binds.all(): ok(Binds.code(a) == given[a] and Pad.say("{%s}" % a) == Binds.text(given[a]), "%s: %s" % [a, Pad.say("{%s}" % a)])
	ok(Pad.say("{walk}") == " ".join(["forward", "left", "back", "right"].map(Binds.name_of)) and Pad.say("{beat}") == Binds.name_of("climb") and Pad.say("{stoop}") == Binds.name_of("descend"), "several in one: " + Pad.say("{walk}"))
	for a: String in Binds.HELD:
		key_(given[a], true); await frames(1); ok(Binds.down(a), "%s is held by its new key" % a); key_(given[a], false); await frames(1)
	key_(given.forward, true); await frames(2); ok(p.wish().length() > 0.5, "walks by it"); key_(given.forward, false); key_(KEY_W, true); await frames(2); ok(p.wish() == Vector3.ZERO, "and no more by W"); key_(KEY_W, false)
	await tap_(given.build); ok(h.win != null and h.tab == "build", "its window opens: %s by %s" % [h.tab if h.win else "none", Binds.text(given.build)]); h.close(); await tap_(KEY_B); ok(h.win == null, "B is a letter like any other")
	await tap_(given.sword); ok(p.weapon == 1, "the sword"); await tap_(given.hands); ok(p.weapon == 0, "and away")
	var c := ConfigFile.new(); Binds.write(c); ok(c.get_section_keys("keys").size() == given.size() and not c.has_section("pad"), "what was moved is written: %d" % c.get_section_keys("keys").size())
	Binds.as_it_was(); c = ConfigFile.new(); Binds.write(c); ok(not c.has_section("keys") and not c.has_section("keys2") and Pad.say("{build}") == "B", "and as it was, nothing")
	ok(Pad.say("{hit}, {dig}, {guard}, {done}, {copy}") == "LEFT MOUSE, LMB, RMB, RMB, MMB", "the mouse as the game comes: " + Pad.say("{hit}, {dig}, {guard}, {done}, {copy}")); Pad.on = was; leave(w)
## Two on one key in one place are told and not allowed, and can change places.
func test_keys_clash() -> void:
	var was := Pad.on; Pad.on = false
	ok(Binds.clash("use", KEY_Q) == "swap" and Binds.clash("forward", KEY_SPACE) == "jump" and Binds.clash("climb", KEY_W) == "throttle", "who has it")
	ok(Binds.clash("forward", KEY_W) == "" and Binds.clash("throttle", KEY_W) == "" and Binds.clash("climb", KEY_SPACE) == "", "on foot and at a wheel are two places")
	ok(Binds.can_swap("use", KEY_Q), "they can change places"); Binds.swap("use", KEY_Q); ok(Binds.code("use") == KEY_Q and Binds.code("swap") == KEY_E and Pad.say("{use} {swap}") == "Q E", "and do")
	Binds.swap("use", KEY_E); ok(Binds.own.is_empty(), "back")
	ok(Binds.clashes("use", KEY_W) == ["forward", "throttle"], "%s" % [Binds.clashes("use", KEY_W)]); ok( Binds.can_swap("use", KEY_W), "two that never meet take E together"); Binds.swap("use", KEY_W); ok(Binds.code("forward") == KEY_E and Binds.code("throttle") == KEY_E, "both"); Binds.as_it_was()
	ok(Binds.clash("use", KEY_MASK_SHIFT | KEY_X) == "trowel" and not Binds.fits("use", KEY_MASK_SHIFT | KEY_X), "what is held is one key"); ok(not Binds.can_swap("trowel", KEY_E), "so use cannot take two")
	for k: int in [KEY_ESCAPE, KEY_QUOTELEFT, KEY_F11, KEY_NONE]: ok(not Binds.fits("use", k), "never %d" % k)
	Pad.on = was
## Two keys together go first, then the key alone, whatever else is held to run or sneak.
func test_keys_chords() -> void:
	var ev := func(k: int, m := 0) -> InputEventKey: var e := InputEventKey.new(); e.physical_keycode = k as Key; e.pressed = true; e.shift_pressed = m & KEY_MASK_SHIFT != 0; e.ctrl_pressed = m & KEY_MASK_CTRL != 0; e.alt_pressed = m & KEY_MASK_ALT != 0; return e
	ok(Binds.action(ev.call(KEY_Z)) == "mirror" and Binds.action(ev.call(KEY_Z, KEY_MASK_CTRL)) == "undo", "Z and Ctrl+Z")
	ok(Binds.action(ev.call(KEY_X)) == "remove" and Binds.action(ev.call(KEY_X, KEY_MASK_SHIFT)) == "trowel" and Binds.action(ev.call(KEY_R, KEY_MASK_SHIFT | KEY_MASK_CTRL)) == "turn_back", "Shift")
	ok(Binds.action(ev.call(KEY_E, KEY_MASK_CTRL)) == "use" and Binds.action(ev.call(KEY_B, KEY_MASK_SHIFT)) == "build" and Binds.action(ev.call(KEY_CTRL, KEY_MASK_CTRL)) == "roll", "sneaking and running block nothing")
	var mac: InputEventKey = ev.call(KEY_Z); mac.meta_pressed = true; ok(Binds.action(mac) == "undo", "Command is Ctrl")
	Binds.put("build", KEY_MASK_SHIFT | KEY_E); ok(Binds.action(ev.call(KEY_E, KEY_MASK_SHIFT)) == "build" and Binds.action(ev.call(KEY_E)) == "use", "a chord of your own"); ok(Binds.text(KEY_MASK_SHIFT | KEY_E) == "SHIFT+E", Binds.text(KEY_MASK_SHIFT | KEY_E)); Binds.as_it_was()
## A file from before loads as ever, one with nonsense in it keeps what makes sense.
## The buttons of a mouse and its wheel are keys like any other, where a window does not need them.
func test_keys_mouse() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_XBUTTON1; e.pressed = true
	ok(Binds.action(e) == "" and Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1] and Binds.text(Binds.code("talk", 1)) == "MOUSE 4", "talk has two: %s" % [Binds.codes("talk")])
	for q in [[MOUSE_BUTTON_LEFT, "hit"], [MOUSE_BUTTON_RIGHT, "guard"], [MOUSE_BUTTON_MIDDLE, "copy"], [MOUSE_BUTTON_WHEEL_UP, "closer"], [MOUSE_BUTTON_WHEEL_DOWN, "farther"]]: e.button_index = q[0]; ok(Binds.action(e) == q[1] and Binds.code(q[1]) == q[0], "%s: %s" % [q[1], Binds.action(e)])
	for a: String in Binds.all(): ok(Binds.fits(a, MOUSE_BUTTON_WHEEL_UP) != (a in Binds.HELD), "the wheel is never held: %s" % a)
	for a: String in ["build", "research", "market", "map", "stores", "deeds", "chat", "talk", "tongue", "bare", "picture", "tablets", "games"]: ok(not Binds.fits(a, MOUSE_BUTTON_LEFT) and not Binds.fits(a, MOUSE_BUTTON_RIGHT) and Binds.fits(a, MOUSE_BUTTON_MIDDLE) and Binds.fits(a, MOUSE_BUTTON_XBUTTON2), "a click on a window is the window's: %s" % a)
	for a: String in ["hit", "guard", "jump", "use", "copy", "closer", "dye", "view", "overview"]: ok(Binds.fits(a, MOUSE_BUTTON_LEFT) and Binds.fits(a, MOUSE_BUTTON_RIGHT), "%s may have them" % a)
	ok(not Binds.fits("map", KEY_MASK_SHIFT | MOUSE_BUTTON_MIDDLE) and not Binds.fits("hit", KEY_MASK_CTRL | KEY_G), "no two together")
	Binds.put("map", MOUSE_BUTTON_XBUTTON1); e.button_index = MOUSE_BUTTON_XBUTTON1
	ok(Binds.action(e) == "map" and Binds.name_of("map") == "MOUSE 4" and Binds.clashes("deeds", e.button_index) == ["map"] and Binds.codes("talk") == [KEY_N] and Binds.second.is_empty(), "talk gives it up unasked: %s" % [Binds.codes("talk")])
	Binds.put("map", KEY_M); ok(Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1], "and has it back"); Binds.put("talk", 0, 1); ok(Binds.codes("talk") == [KEY_N] and Binds.second == {talk = 0}, "emptied: %s" % [Binds.second]); Binds.as_it_was(); Pad.on = was
## Every action may have a second key or button, and it plays as the first does.
func test_keys_second() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var w := world(); await frames(3); var p := w.player; var h = w.hud; p.control = true
	Binds.put("forward", KEY_UP, 1); Binds.put("build", KEY_F6, 1); Binds.put("hit", KEY_F7, 1); Binds.put("guard", KEY_F8, 1)
	for k: Key in [KEY_W, KEY_UP]: key_(k, true); await frames(2); ok(p.wish().length() > 0.5, "walks by %d" % k); key_(k, false); await frames(2); ok(p.wish() == Vector3.ZERO, "and stops")
	await tap_(KEY_F6); ok(h.win != null and h.tab == "build", "the second key builds"); h.close(); await tap_(KEY_B); ok(h.win != null and h.tab == "build", "as the first does"); h.close(); await frames(3)
	p.weapon = 0; key_(KEY_F7, true); await frames(2); ok(p.lmb, "a key strikes"); key_(KEY_F7, false); await frames(2); ok(not p.lmb, "until it is let go")
	key_(KEY_F8, true); await frames(2); ok(p.rmb, "a key guards"); key_(KEY_SHIFT, true); var up := InputEventKey.new(); up.physical_keycode = KEY_F8; up.keycode = KEY_F8; up.shift_pressed = true; Input.parse_input_event(up); await frames(2); ok(not p.rmb, "let go with something else held"); key_(KEY_SHIFT, false)
	# both at once: the second to go down does nothing, the last to come up ends it
	var mouse := InputEventMouseButton.new(); mouse.button_index = MOUSE_BUTTON_LEFT; mouse.pressed = true; var key := InputEventKey.new(); key.physical_keycode = KEY_F7; key.pressed = true
	p._unhandled_input(mouse); ok(p.lmb, "the button"); p.lmb_t = 0.2; p._unhandled_input(key); ok(p.lmb and p.lmb_t == 0.2, "the key on top of it begins nothing anew")
	mouse.pressed = false; p._unhandled_input(mouse); ok(p.lmb, "one is still down"); key.pressed = false; p._unhandled_input(key); ok(not p.lmb, "the last one ends it")
	key.pressed = true; key.echo = true; p._unhandled_input(key); ok(not p.lmb, "an echo never counts"); key.echo = false
	key_(KEY_F7, true); await frames(2); p.control = false; await frames(2); key_(KEY_F7, false); await frames(2); p.control = true; p.lmb = false; mouse.pressed = true; p._unhandled_input(mouse); ok(p.lmb, "what a window swallowed is forgotten"); mouse.pressed = false; p._unhandled_input(mouse); ok(not p.lmb, "and no more")
	# the console presses the first key, whatever that is
	Binds.put("hit", KEY_F10); Con.run("+attack"); await frames(4); ok(p.lmb and Input.is_physical_key_pressed(KEY_F10), "+attack follows the key"); Con.run("-attack"); await frames(4); ok(not p.lmb and not Input.is_physical_key_pressed(KEY_F10), "and lets go"); Binds.as_it_was()
	# the wheel moves to another action
	ok(Binds.clash("map", MOUSE_BUTTON_WHEEL_UP) == "closer" and Binds.can_swap("map", MOUSE_BUTTON_WHEEL_UP), "the wheel is the camera's"); Binds.swap("map", MOUSE_BUTTON_WHEEL_UP); ok(Binds.code("closer") == KEY_M and Binds.code("map") == MOUSE_BUTTON_WHEEL_UP, "they change places")
	var far := p.dist; var turn := InputEventMouseButton.new(); turn.button_index = MOUSE_BUTTON_WHEEL_UP; turn.pressed = true; p._unhandled_input(turn); h._unhandled_input(turn); ok(p.dist == far and h.win != null and h.tab == "map", "and the wheel opens the map"); h.close(); await frames(3)
	turn.button_index = MOUSE_BUTTON_WHEEL_DOWN; p.dist = 4.4; p._unhandled_input(turn); ok(p.dist > 4.4, "the other way is still the camera's"); Binds.as_it_was(); Pad.on = was; leave(w)
## Two keys of one action change places, a key that is taken can be taken over, and nothing is ever on two.
func test_keys_two() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was()
	Binds.put("forward", KEY_UP, 1); ok(Binds.codes("forward") == [KEY_W, KEY_UP], "two"); Binds.put("forward", KEY_UP); ok(Binds.codes("forward") == [KEY_UP, KEY_W], "they change places: %s" % [Binds.codes("forward")])
	Binds.put("forward", KEY_UP, 1); ok(Binds.codes("forward") == [KEY_W, KEY_UP] and Binds.own.is_empty(), "and back"); Binds.put("forward", 0, 1); ok(Binds.codes("forward") == [KEY_W] and Binds.second.is_empty(), "emptied")
	Binds.put("jump", KEY_SPACE, 1); ok(Binds.codes("jump") == [KEY_SPACE], "the first is never empty")
	ok(not Binds.can_swap("build", KEY_M, 1), "map has nothing else"); Binds.put("map", KEY_F8, 1)
	ok(Binds.can_swap("build", KEY_M, 1), "it has now"); Binds.swap("build", KEY_M, 1); ok(Binds.codes("build") == [KEY_B, KEY_M] and Binds.codes("map") == [KEY_F8], "taken, and the second moves up: %s %s" % [Binds.codes("build"), Binds.codes("map")])
	Binds.put("map", KEY_F10, 1); Binds.put("research", 0, 1); ok(Binds.can_swap("research", KEY_F10, 1), "a second can be taken"); Binds.swap("research", KEY_F10, 1); ok(Binds.codes("map") == [KEY_F8] and Binds.codes("research") == [KEY_T, KEY_F10], "and is gone there")
	Binds.as_it_was(); Binds.put("use", KEY_F8, 1); Binds.swap("use", KEY_Q, 1); ok(Binds.codes("use") == [KEY_E, KEY_Q] and Binds.codes("swap") == [KEY_F8], "what was there goes back: %s %s" % [Binds.codes("use"), Binds.codes("swap")])
	Binds.as_it_was(); Binds.put("build", KEY_F8, 1); ok(Binds.clash("use", KEY_F8) == "build" and Binds.can_swap("use", KEY_F8), "somebody's second counts"); Binds.swap("use", KEY_F8); ok(Binds.codes("build") == [KEY_B, KEY_E] and Binds.codes("use") == [KEY_F8], "%s %s" % [Binds.codes("build"), Binds.codes("use")])
	Binds.as_it_was(); ok(not Binds.can_swap("hit", KEY_M), "a window cannot have the button, so strike cannot take its key"); Binds.put("map", KEY_F8, 1); ok(not Binds.can_swap("hit", KEY_M), "nor with a second one"); ok(Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE) and not Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE, 1), "copy can go by space, but not by nothing")
	Binds.put("copy", KEY_F3, 1); ok(Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE, 1), "with a second key it can give the button up"); Binds.as_it_was(); Pad.on = was
func test_keys_file() -> void:
	var c := ConfigFile.new(); c.set_value("options", "fov", 70); c.set_value("me", "name", "Ada"); Binds.read(c); ok(Binds.own.is_empty() and not Binds.pad_changed(), "an old file")
	c.set_value("keys", "use", KEY_P); c.set_value("keys", "nothing_of_the_kind", KEY_U); c.set_value("keys", "jump", "banana"); c.set_value("keys", "run", KEY_MASK_CTRL | KEY_K); c.set_value("keys", "map", KEY_ESCAPE); c.set_value("keys", "build", 0x40fffff); c.set_value("keys", "undo", KEY_MASK_CTRL | KEY_Y)
	c.set_value("pad", "foot/a", "b"); c.set_value("pad", "foot/b", "a"); c.set_value("pad", "seat/x", "y"); c.set_value("pad", "more/a", "nonsense"); Binds.read(c)
	ok(Binds.own == {use = KEY_P, undo = KEY_MASK_CTRL | KEY_Y}, "only sense: %s" % [Binds.own]); ok(Binds.pads == {foot = {a = "b", b = "a"}, seat = {}, more = {}}, "and only whole exchanges: %s" % [Binds.pads])
	var d := ConfigFile.new(); Binds.write(d); Binds.read(d); ok(Binds.own.use == KEY_P and Binds.pads.foot.a == "b", "and back again")
	c = ConfigFile.new(); c.set_value("keys", "map", 8); Binds.read(c); ok(Binds.own == {map = 8} and Binds.second.is_empty() and Binds.codes("talk") == [KEY_N], "a file of 0.6.0: %s" % [Binds.own])
	c.set_value("keys2", "forward", KEY_UP); c.set_value("keys2", "talk", 0); c.set_value("keys2", "hit", KEY_F7); c.set_value("keys2", "guard", MOUSE_BUTTON_WHEEL_UP); c.set_value("keys2", "build", KEY_B); c.set_value("keys2", "jump", "banana"); c.set_value("keys2", "run", KEY_ESCAPE); c.set_value("keys2", "nothing_of_the_kind", KEY_U); c.set_value("keys2", "use", 0); Binds.read(c)
	ok(Binds.second == {forward = KEY_UP, talk = 0, hit = KEY_F7}, "only sense there too: %s" % [Binds.second]); d = ConfigFile.new(); Binds.write(d); Binds.read(d); ok(Binds.own == {map = 8} and Binds.second == {forward = KEY_UP, talk = 0, hit = KEY_F7}, "and back: %s" % [Binds.second]); Binds.read(ConfigFile.new())
## The second key on the page, and every button of the mouse.
## The dash took the key of the broken steps, they that of the kneeling, and that the one of the dash. What somebody chose stays.
func test_keys_changed_places() -> void:
	var own := Binds.own; var sec := Binds.second; var pads := Binds.pads; var c := ConfigFile.new(); c.set_value("keys", "jump", KEY_F8); Binds.read(c); ok(Binds.code("roll") == KEY_CTRL and Binds.code("sneak") == KEY_C and Binds.code("kneel") == KEY_ALT, "the new places")
	c = ConfigFile.new(); c.set_value("keys", "sneak", KEY_F8); c.set_value("keys", "map", KEY_CTRL); Binds.read(c); ok(Binds.code("map") == KEY_CTRL and Binds.code("roll") == KEY_ALT and Binds.code("sneak") == KEY_F8, "their own key stays, and the dash where it was: %s" % [Binds.own])
	for a: String in Binds.BEFORE: ok(Binds.clash(a, Binds.code(a)) == "", "%s has a key of its own" % a)
	Binds.own = own; Binds.second = sec; Binds.pads = pads; Binds.version += 1
## Ctrl+Z takes back what was built and throws nobody.
func test_dash_or_undo() -> void:
	var w := world(); var p := w.player; p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); p.vehicle = 0; p.on = 0; p.dead = false; p.control = true; p.grounded = true; p.gait.spend(-9.0); await frames(2)
	var key := func(k: Key, down: bool, ctrl := false) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; e.ctrl_pressed = ctrl; p._pressed(e)
	p.set_build("crate"); key.call(KEY_CTRL, true); key.call(KEY_Z, true, true); key.call(KEY_Z, false, true); key.call(KEY_CTRL, false); ok(not p.gait.dashing(), "with another key it is no dash")
	key.call(KEY_CTRL, true); ok(not p.gait.dashing(), "who builds waits"); key.call(KEY_CTRL, false); ok(p.gait.dashing(), "until it is let go"); p.unbind(); p.set_build(""); p.gait.spend(-9.0); key.call(KEY_CTRL, true); ok(p.gait.dashing(), "with free hands at once"); key.call(KEY_CTRL, false); leave(w)
## The page of the keys: found by name or by key, and parts that shut.
func test_keys_page_search() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); KeysPage.shut = {}; var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	var shown := func() -> KeysPage: return h.win.find_children("*", "KeysPage", true, false)[0]
	var seen := func() -> Array: var q: KeysPage = shown.call(); return q.rows.keys().filter(func(id): return q.rows[id].key.is_visible_in_tree())
	var head := func(g: String) -> Button: return shown.call().groups.filter(func(q): return q[0] == g)[0][1]
	var type_ := func(t: String) -> void: var e: LineEdit = shown.call().edit; e.text = t; e.text_changed.emit(t); await frames(2)
	var page: KeysPage = shown.call()
	var all: int = page.rows.size(); ok(seen.call().size() == all and h.cur.win.get_meta("search") == page.edit and not page.is_ancestor_of(page.edit), "all open, and a field above the list")
	await type_.call("map: clo"); ok(seen.call() == ["map_in"] and head.call("Windows").visible and page.groups.filter(func(q): return q[1].visible).size() == 1, "by name, without empty headings: %s" % [seen.call()])
	await type_.call("f4"); ok(seen.call() == ["wiki"], "by key: %s" % [seen.call()]); await type_.call("zzzz"); ok(seen.call().is_empty() and page._none.visible, "nothing")
	_tap(KEY_SLASH); _tap(KEY_SLASH, false); await frames(2); ok(h.tab == "settings" and page.edit.is_editing(), "/ goes into it"); _tap(KEY_ESCAPE); _tap(KEY_ESCAPE, false); await frames(2); ok(h.tab == "settings" and page.edit.text == "" and seen.call().size() == all and not page._none.visible, "Escape empties first")
	head.call("Windows").pressed.emit(); await frames(2); var few: int = seen.call().size(); ok(few < all and not "build" in seen.call() and head.call("Windows").visible and not head.call("Windows").get_meta("sign").open, "a press shuts: %d" % few)
	await type_.call("build"); ok("build" in seen.call() and head.call("Windows").get_meta("sign").open, "a search opens all"); head.call("Windows").pressed.emit(); await type_.call(""); ok(seen.call().size() == few, "and shut stays shut")
	_tap(KEY_ESCAPE); _tap(KEY_ESCAPE, false); await frames(2); h.close(); h.open("settings"); await frames(3); page = shown.call(); ok(seen.call().size() == few and page.edit.text == "", "also in the next window"); head.call("Windows").pressed.emit(); await frames(2); ok(seen.call().size() == all, "until it is pressed again")
	Pad.on = true; Pad.changed.emit(); await frames(3); var by: String = Pad.WORDS.xbox[Binds.to("foot", "lb")] if not Pad.sony else Pad.WORDS.sony[Binds.to("foot", "lb")]; await type_.call(by.to_lower()); ok("foot/lb" in seen.call() and not "foot/a" in seen.call(), "a controller's button: %s" % [seen.call()]); await type_.call("jump"); ok(seen.call() == ["foot/a"], "and what it does: %s" % [seen.call()])
	h.close(); h.pages.settings.tab = 0; KeysPage.shut = {}; Pad.on = was; leave(w)
## The ledger and the marks: what matters first, the rest folded behind one row, and nothing moves while numbers do.
func test_goods_folded() -> void:
	var on := Pad.on; Pad.on = false; var pins: Array = Settings.profile.pins; Settings.profile.pins = []; var w := world(true); await frames(3); var h = w.hud; var s: Sim = Net.sim
	var tell := func() -> void: w.st = s.slow_state().duplicate(true); h._state(); await frames(3)
	s.storage = {plate = 40}; s.fac.load_made({plate = 40, wire = 3, gear = 2}); await tell.call()
	var shown := func() -> Array: return h.win.find_children("*", "", true, false).filter(func(c): return c.has_meta("find") and c is Control and c.is_visible_in_tree()).map(func(c): return c.get_meta("find")[0][0])
	var more := func() -> Button:
		for b: Button in h.win.find_children("*", "Button", true, false): if str(b.get_meta("what", "")).ends_with(" more") and b.is_visible_in_tree(): return b
		return null
	var type_ := func(t: String) -> void: var e: LineEdit = h._field(); e.text = t; e.text_changed.emit(t); await frames(2)
	for tab in [2, 1]:
		var name_ := "marks" if tab == 2 else "ledger"; s.storage = {plate = 40}; await tell.call(); h.pages.stores.tab = tab; h.open("stores"); await seconds(0.6)
		var first: Array = shown.call(); ok("Iron plate" in first and not "Copper wire" in first and more.call() != null, "%s: what matters, and a row for the rest: %s" % [name_, first])
		s.storage = {wire = 9}; await tell.call(); await seconds(1.5); ok(shown.call() == first, "%s: nothing moves while numbers change: %s" % [name_, shown.call()])
		await type_.call("wire"); ok(shown.call() == ["Copper wire"] and more.call() == null, "%s: search goes over all: %s" % [name_, shown.call()]); await type_.call(""); ok(shown.call() == first and more.call() != null, "%s: and back: %s" % [name_, shown.call()])
		more.call().pressed.emit(); await seconds(0.6); ok("Copper wire" in shown.call() and "Gearset" in shown.call() and more.call().get_meta("sign").open, "%s: unfolded: %s" % [name_, shown.call()])
		more.call().pressed.emit(); await seconds(0.6); ok(shown.call() == first, "%s: folded again: %s" % [name_, shown.call()]); more.call().pressed.emit(); await seconds(0.6)
		h.close(); await frames(3); h.open("stores"); await seconds(0.6); ok("Copper wire" in shown.call() and not "Gearset" in shown.call() and not more.call().get_meta("sign").open, "%s: decided anew when it opens: %s" % [name_, shown.call()]); h.close(); await frames(3)
	w.feature("alerts").limits = {gear = [5, -1]}; h.pages.stores.tab = 2; h.open("stores"); await seconds(0.6); ok("Gearset" in shown.call(), "a mark matters: %s" % [shown.call()]); h.close(); await frames(2)
	w.feature("alerts").limits = {}; h.pages.stores.tab = 0; Settings.profile.pins = pins; Pad.on = on; leave(w)
func test_keys_page_mouse() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	if is_instance_valid(Loading.now): Loading.now.visible = false   # without a screen nobody takes the cover away, and it is in the way of the pointer
	var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]
	var click := func(c: Control, b := MOUSE_BUTTON_LEFT) -> void:
		h.scroller.ensure_control_visible(c); await frames(3); var at := c.get_global_transform_with_canvas() * (c.size / 2)
		for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
		await frames(3)
	var row := func(id: String) -> Dictionary: return page.rows[id]
	ok(row.call("talk").key.text == "N" and row.call("talk").key2.text == "MOUSE 4" and row.call("build").key2.text == "" and row.call("hit").key.text == "LMB" and row.call("closer").key.text == "WHEEL UP", "two keys a row")
	await click.call(row.call("jump").key2); ok(page.waiting == "jump" and row.call("jump").key2.text == "Press a key" and row.call("jump").key.text == "SPACE" and not row.call("jump").note.visible, "the second waits")
	await click.call(row.call("jump").key2); ok(page.waiting == "" and row.call("jump").says.text == "LMB is Strike, dig, place already", "the left button, on the button that waits: " + row.call("jump").says.text); await click.call(row.call("jump").no)
	await click.call(row.call("hit").key2); await click.call(row.call("hit").key2); ok(page.waiting == "" and Binds.codes("hit") == [MOUSE_BUTTON_LEFT], "what it has already changes nothing"); await click.call(row.call("jump").key2); await click.call(row.call("jump").key2, MOUSE_BUTTON_XBUTTON2); ok(Binds.codes("jump") == [KEY_SPACE, MOUSE_BUTTON_XBUTTON2], "a side button: %s" % [Binds.codes("jump")])
	await click.call(row.call("kneel").key2); await click.call(row.call("run").key2); ok(page.waiting == "run" and Binds.codes("kneel") == [KEY_ALT], "anywhere else it gives up: %s" % page.waiting)
	await click.call(row.call("run").key, MOUSE_BUTTON_WHEEL_DOWN); ok(page.waiting == "run" and Binds.code("run", 1) == 0, "a wheel that cannot be had only scrolls")
	await click.call(row.call("jump").key, MOUSE_BUTTON_MIDDLE); ok(page.waiting == "" and Binds.code("run", 1) == 0 and row.call("run").says.text == "MMB is Take one like it already", "the middle button anywhere: " + row.call("run").says.text)
	ok(not row.call("run").swap.visible, "it has nothing else to go by"); await click.call(row.call("run").no)
	await click.call(row.call("map").key); await click.call(row.call("map").key, MOUSE_BUTTON_RIGHT); ok(page.waiting == "" and Binds.codes("map") == [KEY_M], "no right button for a window")
	await click.call(row.call("map").key); await click.call(row.call("map").key); ok(page.waiting == "" and Binds.codes("map") == [KEY_M], "nor the left, and it does not start anew")
	await click.call(row.call("jump").key2); ok(row.call("jump").empty.visible, "a second key can be given up"); await click.call(row.call("jump").empty); ok(Binds.codes("jump") == [KEY_SPACE] and page.waiting == "" and not row.call("jump").note.visible, "left empty")
	await click.call(row.call("talk").key2); await click.call(row.call("talk").empty); ok(Binds.codes("talk") == [KEY_N] and row.call("talk").back.visible, "talk too"); row.call("talk").back.pressed.emit(); ok(Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1] and not Binds.changed(), "as it was")
	await click.call(row.call("map").key2); await tap_(KEY_F8); await click.call(row.call("build").key2); await tap_(KEY_M); ok(row.call("build").swap.text == "Take it" and row.call("build").says.text == "M is Map already", "nothing would come back: " + row.call("build").swap.text)
	await click.call(row.call("build").swap); ok(Binds.codes("build") == [KEY_B, KEY_M] and Binds.codes("map") == [KEY_F8], "taken: %s %s" % [Binds.codes("build"), Binds.codes("map")])
	row.call("map").back.pressed.emit(); ok(Binds.codes("map") == [KEY_F8] and row.call("map").says.text == "M is Build already", "as it was asks: " + row.call("map").says.text)
	row.call("map").swap.pressed.emit(); ok(Binds.codes("map") == [KEY_M] and Binds.codes("build") == [KEY_B, KEY_F8], "%s %s" % [Binds.codes("map"), Binds.codes("build")])
	row.call("build").back.pressed.emit(); ok(Binds.codes("build") == [KEY_B] and not Binds.changed() and page.all_back.disabled, "all as it was")
	await click.call(row.call("forward").key2); await tap_(KEY_UP); page.all_back.pressed.emit(); ok(Binds.codes("forward") == [KEY_W] and row.call("forward").key2.text == "", "all as they were"); h.close(); h.pages.settings.tab = 0; Pad.on = was; leave(w)
## The controller: two buttons change places, per group, and hints draw the new one.
func test_keys_pad() -> void:
	var was := Pad.on; Pad.on = true; var w := world(); await frames(3); var p := w.player
	var push := func(b: JoyButton, down_: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down_; Input.parse_input_event(ev); Input.flush_buffered_events()
	Binds.pad_put("foot", "a", "y"); ok(Binds.to("foot", "a") == "y" and Binds.to("foot", "y") == "a" and Binds.from("foot", "y") == "a", "swapped")
	ok(Pad.find("jump") == ["y"] and Pad.find("swap") == ["a"] and Pad.find("jawbone") == ["a"], "hints: %s %s %s" % [Pad.find("jump"), Pad.find("swap"), Pad.find("jawbone")])
	push.call(JOY_BUTTON_Y, true); await frames(6); ok(Pad.held("jump") and not p.grounded, "Y jumps"); push.call(JOY_BUTTON_Y, false); await frames(60)
	@warning_ignore("static_called_on_instance")
	Binds.pad_put("more", "x", "lb"); ok(Pad.under("lb") == "dye" and Pad.under("x") == "plant" and Pad.find("dye") == ["back", "lb"] and Pad.find("plant") == ["back", "x"], "under View: %s %s" % [Pad.find("dye"), Pad.find("plant")])
	Binds.pad_put("seat", "x", "a"); ok(Binds.from("seat", "a") == "x" and Binds.from("foot", "x") == "x", "a wheel has its own"); Binds.pad_put("seat", "a", "lt"); ok(not "lt" in Binds.pads.seat.values(), "its triggers stay")
	Binds.pad_put("foot", "start", "a"); Binds.pad_put("foot", "a", "start"); ok(Binds.to("foot", "a") == "y", "Menu stays"); Binds.pad_as_it_was(); ok(Pad.find("jump") == ["a"] and not Binds.pad_changed(), "as it was"); Pad.on = was; leave(w)
## The page itself: press the row, press the key. Nothing else hears it, Escape gives up, and a controller does the same.
# ---------------------------------------------------------------- pins on the map, and flyers sent home
func test_pins_rules() -> void:
	var said := []; var s := Sim.new(5); s.emit = func(m, d, to := 0): said.append([m, d, to])
	var a := s.join(1, "Ada", "a1".repeat(8)); var b := s.join(2, "Ben", "b2".repeat(8)); var pins: Pins = s.parts.pins; var at := Vector2(30, 40)
	var told := func(to: int) -> Array: var r: Array = said.filter(func(q): return q[0] == "pins" and q[2] == to); return r[-1][1][0] if r else [null]
	s.request(1, "pin_put", [0, at, "  Good\n ore  here and much more than fits  ", "dig", false]); var l: Array = told.call(2)
	ok(l.size() == 1 and l[0][1] == at and l[0][2] == "Good ore here and much m" and l[0][3] == "dig" and l[0][5] == "Ada" and not l[0][6] and told.call(1)[0][6], "the crew sees it, trimmed: %s" % [l])
	said.clear(); s.request(1, "pin_put", [0, at, "mine", "star", true]); ok(told.call(1).size() == 2 and told.call(2) == [null] and pins.hello(b).rows.size() == 1, "one's own is told to nobody else")
	ok(a.id != "" and not str(said).contains(a.id) and not str(pins.hello(b)).contains(a.id), "and nobody hears who somebody is")
	var own: int = pins.all.keys()[1]; var crew: int = pins.all.keys()[0]
	s.request(2, "pin_put", [own, at, "x", "flag", false]); s.request(2, "pin_drop", [own]); ok(pins.all[own].name == "mine", "nor may touch it"); s.request(2, "pin_put", [crew, at, "x", "flag", true]); ok(not pins.all[crew].own, "what another set stays the crew's")
	s.request(2, "pin_put", [crew, Vector2(1, 2), "", "eye", false]); ok(pins.all[crew].at == Vector2(1, 2) and pins.all[crew].name == "" and told.call(1)[0][3] == "eye" and pins.all[crew].who == "Ada", "but anybody may change it")
	said.clear(); s.request(1, "pin_put", [crew, at, "", "eye", true]); ok(told.call(2) == [], "who set it may take it back"); s.request(1, "pin_put", [crew, at, "", "eye", false]); ok(told.call(2).size() == 1, "and give it again")
	for x in [[], [0], [0, "x", "", "flag", false], [0, Vector2(INF, 0), "", "flag", false], [0, Vector2(2000, 0), "", "flag", false], [0, at, "", "skull", false], [0, at, 3, "flag", false], [99, at, "", "flag", false], ["1", at, "", "flag", false], [0, at, "", "flag", 1]]: s.request(2, "pin_put", x)
	for x in [[], ["1"], [99]]: s.request(2, "pin_drop", x)
	ok(pins.all.size() == 2, "nonsense changes nothing"); ok(s.goals == [], "the goal of the crew is another thing")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var c := t.join(7, "Ada", "a1".repeat(8)); var e := t.join(8, "Eve", "e5".repeat(8)); ok(t.parts.pins.rows(c) == pins.rows(a) and t.parts.pins.rows(e).size() == 1, "all is there after loading, and whose it is")
	t.request(7, "pin_put", [0, at, "", "flag", false]); ok(t.parts.pins.all.size() == 3 and t.parts.pins.all.has(own), "a new number for a new one")
	t.parts.pins.take({next = "x", all = [3, [1, at], [4, Vector2(NAN, 0), "", "flag", false, "", ""], [5, at, "ok", "flag", false, "k", "Z"]]}); ok(t.parts.pins.all.keys() == [5], "of a strange save only what is sound")
	for i in 60: s.request(2, "pin_put", [0, at, "", "flag", false]); s.request(2, "pin_put", [0, at, "", "flag", true])
	ok(pins.all.values().filter(func(q): return not q.own).size() == Data.PINS.most and pins.all.values().filter(func(q): return q.own and q.by == Pins.key(b)).size() == Data.PINS.own, "there is a limit"); s.request(2, "pin_drop", [crew]); ok(not pins.all.has(crew) and told.call(1).size() == Data.PINS.most, "taken down for all")

## The plan of a tent says that it moves the one that stands, and asks only for what that costs. Where you look at it, it says whose it is.
func test_tent_seen() -> void:
	var w := world(true); await frames(2); var f: Feature = w.feature("tent"); var s: Sim = Net.sim; var c := w.terrain.outposts[1]; var t := Vector2i.MAX
	for i in 900:
		var q := Factory.tile(w.terrain.at(c + Vector2.from_angle(i * 2.4) * sqrt(float(i)))); if s.fac.can_place("tent", q) == "": t = q; break
	ok(t != Vector2i.MAX and f.ghost_word("tent", c) == "", "the first one moves nothing"); s.players[1].pos = w.terrain.at((Vector2(t) + Vector2(6, 1)) * Data.TILE); Net.send("build", ["tent", t, 0])
	for i in 240: if not f.mine(): await frames(1)   # the host says it with its next state
	ok(w.fac.of("tent").size() == 1 and f.mine() and f.ghost_word("tent", c) == "moves the tent" and f.ghost_word("bed", c) == "", "the next one does")
	var o: Factory.B = w.fac.of("tent")[0]; var z = w.feature("lazarus"); w.player.dead = true; z.bodies[w.my_id] = true; z._lain = 99.0; ok(z.offer().get("text") == "Wake at the tent", "not in a bed: %s" % z.offer()); w.player.dead = false; z.bodies.clear(); ok(f.offer(o) == {use = "", text = "You wake here"}, "yours: %s" % f.offer(o)); var k: Feature = w.feature("callings"); k.bed = 7; ok(not k.wakes(7), "your bed at home can be made yours again"); f.names = []; ok(k.wakes(7), "and is then"); ok(f.offer(o).use == "tent" and f.offer(o).text == "Wake here", "not yours")
	ok(w.outlay("tent", {plate = 6}).plate == 0 and w.outlay("bed", {plate = 8}).plate == 8, "it costs nothing to move"); w.st.storage.plate = 0; ok(w.cant_afford(w.outlay("tent", w.build_cost("tent"))) == "" and w.cant_afford(w.build_cost("tent")) != "", "also with empty stores")
	leave(w)

func buttons_(c: Control) -> Dictionary:
	var r := {}; for b in c.find_children("*", "Button", true, false): r[b.text if b.text else b.tooltip_text] = b
	return r
func test_pins_seen() -> void:
	var w := world(true); await frames(2); var h = w.hud; var f: Feature = w.feature("pins"); var at := Vector2(200, -150); h.open("map"); await frames(3)
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(c): return c.custom_minimum_size == Vector2(600, 600))[0]
	var press := func(q: Vector2) -> void: var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = true; event.position = h.chart.spot(q); m.gui_input.emit(event); event = event.duplicate(); event.pressed = false; m.gui_input.emit(event)
	var buttons := buttons_
	press.call(at); await frames(2); ok(is_instance_valid(h.over) and h.pad_root() == h.over, "a press on the ground asks")
	var e: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; e.text = "Ore"; var b: Dictionary = buttons.call(h.over); ok(not b.has("Only me") and not b.has("Follow"), "alone nobody asks for whom: %s" % [b.keys()]); b.Star.pressed.emit(); b.Set.pressed.emit(); await frames(2)
	ok(not is_instance_valid(h.over) and h.win != null and f.rows.size() == 1 and f.rows[0][1].distance_to(at) < 0.01 and f.rows[0][2] == "Ore" and f.rows[0][3] == "star", "set, and the map stays open: %s" % [f.rows])
	press.call(at + Vector2(0, -30)); await frames(2); b = buttons.call(h.over); b.Follow.pressed.emit(); await frames(2); var id_: int = f.rows[0][0]; ok(f.follow == id_ and h.goal() == [f.rows[0][1], "Ore"], "a press on it, and the marks lead there: %s" % [h.goal()])
	h.way = "study"; ok(f.goal() == [], "what you look for yourself goes first"); h.way = ""
	f.put(id_, Vector2(50, 60), "", "drop", false); ok(h.goal() == [Vector2(50, 60), "Water"], "it moves along, and a sign has a word"); Net.sim.request(1, "pin_drop", [id_]); await frames(2); ok(f.follow == 0 and f.rows.is_empty(), "gone with the pin")
	f.put(0, Vector2(300, 0), "Far", "flag", false); h.open("pins"); await frames(4); b = buttons.call(h.win); ok(b.has("Pin this place") and b.has("Follow") and b.has("Remove"), "the page: %s" % [b.keys()]); b.Follow.pressed.emit(); await frames(3); b = buttons.call(h.win); ok(b.has("Stop following"), "says what you follow")
	b["Pin this place"].pressed.emit(); await frames(2); var win: Control = h.win; f.put(0, Vector2(310, 0), "New", "flag", false); await frames(3); ok(h.win == win and is_instance_valid(h.over), "nothing is pulled from under the plate"); h.lift(); await frames(4); ok(h.win.find_children("*", "Label", true, false).any(func(l): return l.text == "New"), "but afterwards it is there")
	h.lift(); h.close(); for to: Vector2 in [Data.across(Vector2(200, 0)), Data.skyward(Vector2(200, 0))]:
		w.player.pos = Vector3(to.x, 0, to.y); var g: Array = h.goal(); ok(g.size() == 2 and g[0].distance_to(w.player.p2() + Vector2(100, 0)) < 0.1 and g[1] == "Far", "from below and from above it leads as far as over the ground: %s from %s" % [g, to])
		h.open("pins"); w.player.pos = Vector3(to.x, 0, to.y); h._rebuild(); b = buttons.call(h.win); ok(not b.has("Pin this place") and h.win.find_children("*", "Label", true, false).any(func(l): return l.text == "100 m"), "none is set there, and the page says how far: %s" % [b.keys()]); h.close()
	w.player.pos = w.terrain.at(Vector2(295, 0)); f.step(0.1); ok(f.follow == 0, "there"); leave(w)

## The same map shows the caverns, which lie far beside the garden.
func test_chart_below() -> void:
	var c := Chart.new(); var half: float = Data.CAVERN.half; var mid := Vector2(Data.CAVERN.aside * Data.TILE, 0); c.over(Rect2(mid - Vector2(half, half), Vector2(half, half) * 2.0)); ok(c.spot(mid).is_equal_approx(Vector2(300, 300)) and absf(c.spot(mid + Vector2(half, 0)).x - 600.0) < 0.1, "all of them fill it")
	c.closer(3.0, Vector2(100, 100)); var p := c.place(Vector2(420, 80)); ok(c.spot(p).distance_to(Vector2(420, 80)) < 0.1 and Data.below(p.x), "closer, and still in them"); c.move(Vector2(1e5, 0)); ok(c.place(Vector2(600, 300)).x < mid.x + half + 0.1, "not past their rim")
	c.over(Rect2(-1024, -1024, 2048, 2048)); ok(c.at == Vector2.ZERO and c.zoom == 1.0 and c.spot(Vector2.ZERO).is_equal_approx(Vector2(300, 300)), "back above, the whole garden")
## The large map comes closer at the pointer, is pulled along, and turns with you if you like. A pull sets no pin.
func test_map_moves() -> void:
	var was: Dictionary = Settings.v.duplicate(); var pad := Pad.on; Pad.on = false; Settings.v.map_turn = false; Settings.v.compass_turn = true; var w := world(true); await frames(2); var h = w.hud; var c: Chart = h.chart; w.player.yaw = 0.0; h.open("map"); await frames(3)
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(q): return q.custom_minimum_size == Vector2(600, 600))[0]
	var hit := func(b: int, down: bool, at: Vector2) -> void: var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = down; e.position = at; m.gui_input.emit(e)
	var glide := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = at; e.button_mask = MOUSE_BUTTON_MASK_LEFT; m.gui_input.emit(e)
	ok(c.place(Vector2.ZERO).distance_to(Vector2(-1024, -1024)) < 0.1 and c.place(Vector2(600, 600)).distance_to(Vector2(1024, 1024)) < 0.1, "all of it, north up")
	hit.call(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(100, 100)); ok(c.zoom == 1.0 and c.at == Vector2.ZERO, "no farther than all of it")
	var px := Vector2(420, 200); var p := c.place(px); for i in 4: hit.call(MOUSE_BUTTON_WHEEL_UP, true, px)
	ok(c.zoom > 2.0 and c.place(px).distance_to(p) < 0.5, "closer, and what the pointer is on stays there: %.1f x, %s" % [c.zoom, c.place(px) - p])
	hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(-30, 40)); ok(c.place(px + Vector2(-30, 40)).distance_to(p) < 0.5, "it hangs on the pointer"); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(-30, 40)); await frames(2); ok(not is_instance_valid(h.over), "and asks for no pin")
	hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(2, 1)); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(2, 1)); await frames(2); ok(is_instance_valid(h.over), "a hand that shakes a little still presses")
	var o := c.at; key_(KEY_D, true); await frames(4); ok(c.at == o, "nothing moves under the plate"); h.lift(); await frames(4); key_(KEY_D, false); ok(c.at.x > o.x and is_equal_approx(c.at.y, o.y), "D goes east"); var z := c.zoom; key_(KEY_EQUAL, true); await frames(4); key_(KEY_EQUAL, false); ok(c.zoom > z, "a key for closer")
	z = c.zoom; key_(KEY_MINUS, true); await frames(4); key_(KEY_MINUS, false); ok(c.zoom < z, "and for farther"); for i in 40: hit.call(MOUSE_BUTTON_WHEEL_UP, true, px)
	ok(c.zoom == Chart.NEAR, "there is an end to it"); w.player.pos = w.terrain.at(Vector2(300, -200)); buttons_(h.win).values().filter(func(b): return b.tooltip_text == "Where you are")[0].pressed.emit(); ok(c.spot(w.player.p2()).distance_to(Vector2(300, 300)) < 0.5, "you in its middle"); w.player.pos = w.terrain.at(Vector2(320, -200)); await frames(2); ok(c.spot(w.player.p2()).distance_to(Vector2(300, 300)) < 0.5, "and it goes along")
	w.player.yaw = 0.9; var ahead := w.player.p2() + Vector2(-sin(0.9), -cos(0.9)) * 20.0; await frames(2); ok(c.yaw == 0.0 and c.spot(ahead).x < 290.0, "north stays up"); await tap_(KEY_0); await frames(2); ok(Settings.v.map_turn and absf(c.spot(ahead).x - 300.0) < 0.5 and c.spot(ahead).y < 299.0, "turned: what is ahead of you is up: %s" % c.spot(ahead))
	ok(c.place(c.spot(Vector2(77, -55))).distance_to(Vector2(77, -55)) < 0.1, "there and back"); p = c.place(px); hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(50, 20)); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(50, 20)); ok(c.place(px + Vector2(50, 20)).distance_to(p) < 0.5 and not c.with_me, "pulled while it is turned")
	var f: Feature = w.feature("pins"); f.put(0, c.place(Vector2(200, 300)), "Ore", "star", false); await frames(2); ok(h.pages.map._spot_at(Vector2(200, 288)).size() > 0 and h.pages.map._spot_at(Vector2(200, 288))[1] == "Ore", "the head of a pin is above its foot, however the map lies")
	for i in 60: hit.call(MOUSE_BUTTON_WHEEL_DOWN, true, px)
	for q in [Vector2(-1024, -1024), Vector2(1024, 1024), Vector2(1024, -1024)]: c.move(c.spot(q) - Vector2(300, 300)); ok(Rect2(0, 0, 600, 600).has_point(c.spot(q)), "every corner can be reached: %s" % c.spot(q))
	Settings.v.map_turn = false; await frames(2); ok(c.yaw == 0.0 and c.zoom == 1.0 and c.at == Vector2.ZERO, "north up again, and nothing outside")
	h.close(); await frames(2); var disc: ShaderMaterial = h.disc.material; ok(is_equal_approx(disc.get_shader_parameter("yaw"), 0.9), "the compass turns"); Settings.v.compass_turn = false; await frames(4); ok(disc.get_shader_parameter("yaw") == 0.0, "or does not"); Settings.v = was; Pad.on = pad; leave(w)

## A guest sees their own pin before the host has answered, and an older word does not take it away.
func test_pins_guess() -> void:
	var w := world(); await frames(2); var f: Feature = w.feature("pins"); var s: Sim = Net.sim; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.put(0, Vector2(9, 9), "Mine", "flag", true)
	ok(f.rows.size() == 1 and f.spots().is_empty(), "at once, but not to be pressed yet"); f.on("pins", [[], f._asked - 1]); ok(f.rows.size() == 1, "an older word"); f.on("pins", [[[4, Vector2(9, 9), "Mine", "flag", true, "unit", true]], f._asked]); ok(f.rows[0][0] == 4 and f.spots().size() == 1, "the host's own"); f.drop(4); ok(f.rows.is_empty(), "gone at once")
	f.hello({rows = [[4, Vector2.ZERO, "", "eye", false, "x", false]]}); f.chase(4); f.hello({}); ok(f.rows.is_empty() and f.follow == 0, "a world without any"); Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)

## Tasks in the crew's own words: written, taken on by two, done and open again, and kept in the save.
func test_tasks_rules() -> void:
	var said := []; var s := Sim.new(5); s.emit = func(m, entry, to := 0): said.append([m, entry, to])
	var a := s.join(1, "Ada", "a1".repeat(8)); var b := s.join(2, "Ben", "b2".repeat(8)); var t: Tasks = s.parts.tasks; var at := Vector2(30, 40)
	var told := func(to: int) -> Array: var r: Array = said.filter(func(q): return q[0] == "tasks" and q[2] == to); return r[-1][1][0] if r else [null]
	var toasts := func(to: int) -> Array: return said.filter(func(q): return q[0] == "toast" and q[2] == to).map(func(q): return q[1])
	said.clear(); s.request(1, "task_put", [0, "  Bring\n plates {hit}  " + "x".repeat(80), at]); var l: Array = told.call(2)
	ok(l.size() == 1 and l[0][1].begins_with("Bring plates hit xx") and l[0][1].length() == Data.TASKS.letters and l[0][2] == at and l[0][3] == "Ada" and l[0][4] == [] and not l[0][5] and l[0][6] == 0.0, "written, trimmed: %s" % [l])
	ok(toasts.call(2).size() == 1 and toasts.call(2)[0][0].begins_with("Ada set a task: Bring plates hit") and toasts.call(2)[0][2] == at and toasts.call(1) == [], "the others hear of it, with the place: %s" % [toasts.call(2)])
	var i: int = l[0][0]; s.request(2, "task_take", [i, true]); s.request(1, "task_take", [i, true]); s.request(1, "task_take", [i, true])
	ok(told.call(1)[0][4] == ["Ben", "Ada"] and told.call(1)[0][5] and told.call(2)[0][5], "two on one: %s" % [told.call(1)]); ok(a.id != "" and not str(said).contains(a.id) and not str(t.hello(b)).contains(a.id), "nobody hears who somebody is")
	s.request(1, "task_take", [i, false]); ok(told.call(1)[0][4] == ["Ben"] and not told.call(1)[0][5], "put down again")
	s.request(2, "task_put", [i, "Bring glass", null]); ok(told.call(1)[0][1] == "Bring glass" and told.call(1)[0][2] == null and told.call(1)[0][3] == "Ada", "anybody may change it")
	said.clear(); s.time = 50.0; s.request(2, "task_done", [i, true]); ok(told.call(1)[0][6] == 50.0 and told.call(1)[0][7] == "Ben" and toasts.call(1).size() == 1 and toasts.call(1)[0][0] == "Ben has done: Bring glass" and toasts.call(2) == [], "ticked off: %s" % [told.call(1)])
	s.request(1, "task_put", [i, "no", null]); s.request(1, "task_take", [i, true]); ok(t.all[i].text == "Bring glass" and t.all[i].on.size() == 1, "a finished one stays as it is")
	s.request(1, "task_done", [i, false]); ok(told.call(2)[0][6] == 0.0 and told.call(2)[0][4] == ["Ben"], "open again, and still his")
	var before := var_to_str(t.all)
	for x in [[], [0], [0, "", null], [0, "  \n ", null], [0, 3, null], [0, "a", "b"], [0, "a", Vector2(INF, 0)], [0, "a", Vector2(5000, 0)], ["0", "a", null], [99, "a", null]]: s.request(2, "task_put", x)
	for act in ["task_take", "task_done"]:
		for x in [[], [i], [i, 1], ["1", true], [99, true]]: s.request(2, act, x)
	for x in [[], ["1"], [99], [i, i]]: s.request(2, "task_drop", x)
	ok(var_to_str(t.all) == before, "nonsense changes nothing")
	s.players.erase(2); var c := s.join(3, "Benno", "b2".repeat(8)); ok(t.rows(c)[0][4] == ["Benno"] and t.rows(c)[0][5], "still theirs when they come back: %s" % [t.rows(c)])
	var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var d := u.join(7, "Ben", "b2".repeat(8)); ok(u.parts.tasks.rows(d)[0][5] and u.parts.tasks.all.size() == 1, "there after loading")
	u.parts.tasks.take({next = "x", all = [3, [1, "a"], [2, "", null, "A", [], 0.0, ""], [3, "a", Vector2(NAN, 0), "A", [], 0.0, ""], [4, "a", null, "A", [], NAN, ""], [5, "good", null, "Z".repeat(99), [["k", "n"], ["k", "n"], 3, ["x"]], 0.0, ""]]})
	ok(u.parts.tasks.all.keys() == [5] and u.parts.tasks.all[5].on == [["k", "n"]] and u.parts.tasks.all[5].by.length() == 24, "of a strange save only what is sound: %s" % [u.parts.tasks.all])
	for k in Data.TASKS.most + 5: s.request(1, "task_put", [0, "Task %d" % k, null])
	var open := func() -> int: return t.all.values().filter(func(q): return q.done == 0.0).size()
	ok(open.call() == Data.TASKS.most, "only so many are open")
	var ids: Array = t.all.keys(); for k in 20: s.time = 100.0 + k; s.request(1, "task_done", [ids[k], true])
	var done: Array = t.all.keys().filter(func(q): return t.all[q].done > 0.0); ok(done.size() == Data.TASKS.done and not t.all.has(ids[0]) and t.all.has(ids[19]), "the oldest finished ones fall out: %s" % [done])
	s.request(1, "task_drop", [ids[19]]); ok(not t.all.has(ids[19]) and told.call(3).size() == t.all.size(), "removed for all")

## The page, the sheet, a place pressed on the map, the tick and the card on the screen.
func test_tasks_seen() -> void:
	var w := world(); await frames(2); var h = w.hud; var f: Feature = w.feature("tasks"); var pins: Feature = w.feature("pins"); var buttons := buttons_
	var words := func(c: Control) -> Array: return c.find_children("*", "Label", true, false).map(func(q): return q.text)
	h.open("journal"); await frames(2); ok(buttons.call(h.win).has("Tasks"), "in the journal"); buttons.call(h.win).Tasks.pressed.emit(); await frames(3); ok(h.tab == "tasks", "the page")
	buttons.call(h.win)["New task"].pressed.emit(); await frames(2); var e: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; e.text = "Fetch water"; var b: Dictionary = buttons.call(h.over); ok(b.has("No place") and b.has("Here") and b.has("On the map"), "the sheet: %s" % [b.keys()])
	b["On the map"].pressed.emit(); await frames(4); ok(h.tab == "map" and f.choosing() and not is_instance_valid(h.over), "on the map")
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(c): return c.custom_minimum_size == Vector2(600, 600))[0]; ok("Press where the task is" in words.call(m), "says what to do: %s" % [words.call(m)])
	key_(KEY_ESCAPE, true); key_(KEY_ESCAPE, false); await frames(3); ok(h.tab == "tasks" and not f.choosing() and h.over.find_children("*", "LineEdit", true, false)[0].text == "Fetch water" and f.rows.is_empty(), "Escape goes back to the sheet")
	buttons.call(h.over)["On the map"].pressed.emit(); await frames(4)
	var press := func(q: Vector2) -> void: var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = h.chart.spot(q); m.gui_input.emit(ev); ev = ev.duplicate(); ev.pressed = false; m.gui_input.emit(ev)
	var at := Vector2(200, -150); pins.put(0, at, "Old", "flag", false); press.call(at); await frames(3)
	ok(h.tab == "tasks" and is_instance_valid(h.over) and h.over.get_meta("slot") == "task" and h.over.find_children("*", "LineEdit", true, false)[0].text == "Fetch water", "a press there, even on a pin, and back in the sheet with the words"); ok(not f.choosing(), "chosen")
	buttons.call(h.over).Add.pressed.emit(); await frames(3); ok(f.rows.size() == 1 and f.rows[0][1] == "Fetch water" and f.rows[0][2].distance_to(at) < 0.01 and not is_instance_valid(h.over), "written: %s" % [f.rows])
	ok(not h.pin_card.visible, "not on the screen before you take it on"); b = buttons.call(h.win); b["Take on"].pressed.emit(); await frames(3)
	ok(f.rows[0][5] and h.pin_card.visible and "Fetch water" in words.call(h.pin_card), "taken on, and on the screen: %s" % [words.call(h.pin_card)])
	b = buttons.call(h.win); b.Follow.pressed.emit(); await frames(2); ok(h.goal() == [f.rows[0][2], "Fetch water"], "followed: %s" % [h.goal()])
	pins.chase(pins.rows[0][0]); await frames(2); ok(f.follow == 0 and h.goal() == [at, "Old"], "a pin takes over"); f.chase(f.rows[0][0]); ok(pins.follow == 0 and h.goal() == [f.rows[0][2], "Fetch water"], "and back")
	h.open("map"); await frames(3); ok(f.spots().size() == 1 and f.spots()[0][0] == f.rows[0][2], "a mark on the map"); f.spots()[0][2].call(); await frames(2); b = buttons.call(h.over); ok(b.has("Put down") and b.has("Done") and b.has("Change"), "pressed: %s" % [b.keys()])
	b.Done.pressed.emit(); await frames(3); ok(f.rows[0][6] > 0.0 and f.spots().is_empty() and f.follow == 0 and not h.pin_card.visible, "done: no mark, nothing to follow, off the screen")
	h.open("tasks"); await frames(3); buttons.call(h.win)["Open again"].pressed.emit(); await frames(3); ok(f.rows[0][6] == 0.0 and h.pin_card.visible, "open again"); buttons.call(h.win).Remove.pressed.emit(); await frames(3); ok(f.rows.is_empty() and not h.pin_card.visible, "removed")
	h.open("tasks"); f.ask(); await frames(2); buttons.call(h.over)["On the map"].pressed.emit(); await frames(3); h.close(); await frames(3); ok(not f.choosing(), "going elsewhere ends the choosing")
	var pad := Pad.on; Pad.on = true; Pad.changed.emit(); h.open("tasks"); f.ask(); await frames(3); var line: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; line.text = "By hand"; buttons.call(h.over)["On the map"].pressed.emit(); await frames(8)
	ok(Pad.at is Button and Pad.at.text == "Here in the middle" and h.chart.zoom > 1.0, "a controller has no pointer, so the middle of a closer map is it: %s" % Pad.at); var mid: Vector2 = h.chart.place(Vector2.ONE * Chart.SIDE * 0.5); Pad.at.pressed.emit(); await frames(4)
	ok(h.tab == "tasks" and is_instance_valid(h.over) and h.over.find_children("*", "LineEdit", true, false)[0].text == "By hand", "back in the sheet"); buttons.call(h.over).Add.pressed.emit(); await frames(3); ok(f.rows.size() == 1 and f.rows[0][2].distance_to(mid) < 0.5, "there: %s" % [f.rows])
	h.open("map"); await frames(3); f.pick({id = 0, text = "x", at = null}); await frames(3); h.pad_back(); await frames(3); ok(h.tab == "tasks" and not f.choosing() and is_instance_valid(h.over), "B goes back to the sheet"); Pad.on = pad; Pad.changed.emit(); h.lift(); h.open("tasks"); await frames(2); var was := w.player.pos
	for aside: int in [Data.CAVERN.aside, Data.CLOUD.aside]:
		w.player.pos = was + Vector3(aside * Data.TILE, 0, 0); f.ask(); b = buttons.call(h.over); ok(b.has("No place") and not b.has("Here") and not b.has("On the map"), "no place in the caverns or the clouds: %s" % [b.keys()])
		ok(absf(w.metres(mid) - Vector2(was.x, was.z).distance_to(mid)) < 0.1, "as far as over the ground: %.0f m" % w.metres(mid)); h.lift()
	w.player.pos = was; leave(w)

## A guest sees what they do before the host has answered.
func test_tasks_guess() -> void:
	var w := world(); await frames(2); var f: Feature = w.feature("tasks"); var s: Sim = Net.sim; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.put(0, "Dig", null)
	ok(f.rows.size() == 1 and f.rows[0][0] == -1, "at once"); f.on("tasks", [[], f._asked - 1]); ok(f.rows.size() == 1, "an older word"); f.on("tasks", [[[4, "Dig", null, "unit", [], false, 0.0, ""]], f._asked]); ok(f.rows[0][0] == 4, "the host's own")
	f.take_on(4, true); ok(f.rows[0][5] and f.mine() == ["Dig"], "taken at once"); f.tick_off(4, true); ok(f.rows[0][6] > 0.0 and f.mine().is_empty(), "ticked at once"); f.drop(4); ok(f.rows.is_empty(), "gone at once")
	Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)

func test_recall() -> void:
	var s := Sim.new(5); var said := []; s.emit = func(m, d, to := 0): if m == "toast": said.append([d[0], to])
	s.join(1, "Ada", "a1".repeat(8)); s.join(2, "Ben", "b2".repeat(8)); s.raid_t = 1e9; s.storm_t = 1e9; s.fac.add("shack", Vector2i(-1, -1), 0); s._count_buildings()
	var run := func(sec: float): for i in int(sec / Data.TICK): s.tick()
	var new := func(at: Vector2) -> Sim.Ent: var ent := s.spawn("thopter", at); ent.hp = 200; ent.maxhp = 200; ent.state = "seek"; return ent   # as it comes out of a save
	var out := Vector2(420, 180); var e: Sim.Ent = new.call(out); var ask := func(peer: int, id_: Variant) -> String: said.clear(); s.request(peer, "recall", [id_]); return said[-1][0] if said else ""
	e.driver = 2; ok(ask.call(1, e.id) == "Somebody sits in it" and said[0][1] == 1, "not from under its pilot"); e.driver = 0; s.players[2].on = e.id; ok(ask.call(1, e.id) == "Somebody sits in it", "nor with somebody riding along"); s.players[2].on = 0
	ok(ask.call(1, 999) == "" and ask.call(1, "x") == "" and ask.call(1, s.spawn("harvester", out).id) == "", "nothing else is sent home"); s.ents.erase(s.next_ent - 1)
	ok(ask.call(1, e.id) == "The wheel of eyes flies home" and e.state == "land", "off it goes: %s" % [said]); var slid := 0.0; var from := e.pos
	for i in 20: s.tick(); if e.y - s.terrain.height(e.pos.x, e.pos.y) < 2.0: slid = maxf(slid, e.pos.distance_to(from))
	ok(slid < 3.0, "it rises first: %.1f m along the ground" % slid); ok(ask.call(2, e.id) == "It is on its way", "once is enough"); run.call(4.0); ok(absf(angle_difference(e.yaw, atan2(e.pos.x - e.to.x, e.pos.y - e.to.y))) < 0.05, "its nose goes first")
	run.call(60.0); ok(e.state == "idle" and e.pos.distance_to(s.home()) < 60.0 and s._tile(e.pos) == null and s.terrain.is_rock(e.pos.x, e.pos.y), "it stands by the cottage: %s, %.0f m" % [e.state, e.pos.distance_to(s.home())]); ok(ask.call(1, e.id) == "It is home already", "and stays")
	# with landing flowers: the nearest, if nothing stands on it or is on its way there
	var fa := s.fac.add("airfield", Vector2i(-24, 8), 0); var fb := s.fac.add("airfield", Vector2i(16, 8), 0); s.ents.erase(e.id); var x: Sim.Ent = new.call(out); var y: Sim.Ent = new.call(out + Vector2(20, 0)); var z: Sim.Ent = new.call(out + Vector2(0, 20))
	for q in [x, y, z]: ask.call(1, q.id)
	ok(x.to == fb.center() and y.to == fa.center() and z.to != fa.center() and z.to != fb.center(), "one on each, the third beside them"); run.call(70.0); ok([x, y, z].all(func(q): return q.state == "idle"), "all are down: %s" % [[x, y, z].map(func(q): return q.state)])
	ok(x.pos.distance_to(fb.center()) < 0.2 and s._tile(z.pos) == null, "where they should be"); ok(ask.call(1, z.id) == "It is home already", "beside it is home too")
	# taken down or built over in the meantime
	x.pos = out; s.ents.erase(y.id); s.ents.erase(z.id); ask.call(1, x.id); run.call(3.0); s.fac.remove(fb); s.fac.remove(fa); s.fac.add("silo", Vector2i(18, 10), 0); run.call(70.0); ok(x.state == "idle" and s._tile(x.pos) == null, "never in a building: %s" % x.state)
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.ents.has(x.id), "saved"); x.pos = out; s._mods.flight = 0.0; ok(ask.call(1, x.id) == "Nobody can fly now", "nobody flies: nor does it")

## The great eagle goes to a nest, not to a landing flower. A dove finds home by itself.
func test_recall_eagle() -> void:
	var s := Sim.new(5); var said := []; s.emit = func(m, d, _to := 0): if m == "toast": said.append(d[0])
	s.join(1, "Ada", "a1".repeat(8)); s.join(2, "Ben", "b2".repeat(8)); s.raid_t = 1e9; s.storm_t = 1e9; s.fac.add("shack", Vector2i(-1, -1), 0); s._count_buildings()
	var run := func(sec: float): for i in int(sec / Data.TICK): s.tick()
	var out := Vector2(420, 180); var new := func(kind: String, at: Vector2) -> Sim.Ent: var e := s.spawn(kind, at); e.maxhp = Data.BIRDS[kind].hp; e.hp = e.maxhp; e.state = "idle"; return e
	var ask := func(e: Sim.Ent) -> String: said.clear(); s.request(1, "recall", [e.id]); return said[-1] if said else ""
	s.fac.add("airfield", Vector2i(16, 8), 0); var nest := s.fac.add("nest", Vector2i(-24, 8), 0); var x: Sim.Ent = new.call("eagle", out); var y: Sim.Ent = new.call("eagle", out + Vector2(20, 0)); var dove: Sim.Ent = new.call("dove", out)
	x.driver = 2; ok(ask.call(x) == "Somebody sits in it", "not from under its pilot"); x.driver = 0; ok(ask.call(dove) == "" and dove.state == "idle", "a dove is not sent")
	ok(ask.call(x) == "The great eagle flies home" and ask.call(y) != "" and x.to == nest.center() and y.to != nest.center(), "one into the nest, one beside it: %s %s" % [x.to, y.to]); run.call(4.0); ok(absf(angle_difference(x.yaw, atan2(x.pos.x - x.to.x, x.pos.y - x.to.y))) < 0.05, "its beak goes first"); run.call(66.0)
	ok(x.state == "idle" and x.pos.distance_to(nest.center()) < 0.2 and y.state == "idle" and s._tile(y.pos) == null, "both are down: %s %s" % [x.state, y.state]); ok(ask.call(x) == "It is home already" and ask.call(y) == "It is home already", "and at home")

func test_recall_seen() -> void:
	var w := world(true); var s: Sim = Net.sim; var h = w.hud; var f: Feature = w.feature("recall"); var e := s.spawn("thopter", Vector2(400, 100)); e.hp = 200; e.maxhp = 200; e.state = "idle"; await seconds(0.6)
	var one := func(c: Control) -> Array: return c.find_children("*", "Button", true, false).filter(func(label_): return label_.text == "Send home")
	h.open("airfield"); await frames(4); var b: Array = one.call(h.win); ok(b.size() == 1 and b[0].visible, "a button in its row"); ok(f.spots().size() == 1 and f.spots()[0][1] == "Wheel of eyes", "and on the map")
	f.spots()[0][2].call(); await frames(2); ok(one.call(h.over).size() == 1, "which asks first"); one.call(h.over)[0].pressed.emit(); await frames(2); ok(not is_instance_valid(h.over) and e.state == "land" and f.spots().is_empty(), "sent"); await seconds(0.5); ok(not b[0].visible, "not twice")
	ok(f.button({id = 1, kind = "airlifter"}) == null, "the cherub finds home by itself")
	var g := s.spawn("eagle", Vector2(-400, 100)); g.hp = 260; g.maxhp = 260; g.state = "idle"; await seconds(0.6); h.open("nest"); await frames(4); b = one.call(h.win); ok(b.size() == 1 and b[0].visible, "the eagle has one at the nest"); b[0].pressed.emit(); await frames(2); ok(g.state == "land", "and goes"); leave(w)

## The page of the harvesters: what one chooses stands there at once and reaches the host, and what an order stops says so.
func test_orders_page() -> void:
	var w := world(); var s: Sim = Net.sim; var h = w.hud; var f: Feature = w.feature("orders"); var e := s.spawn("harvester", Data.erg_center(0)); e.maxhp = 600.0; e.hp = 600.0; var a := s.fac.add("pad", Vector2i(-6, 34), 0); s.emit.call("badd", [a.id, a.type, a.pos, a.rot, a.hp, "", ""], 0)
	s.techs.autopilot = true; for i in 120: if f.fleet().is_empty() or f.pads().is_empty() or not w.st.techs.has("autopilot"): await frames(1)
	h.open("orders"); await frames(3)
	var find := func(what: String) -> Control: return h.win.find_children("*", "Control", true, false).filter(func(c): return c.get_meta("what", "") == what)[0]
	var o: OptionButton = find.call("of%d" % e.id); o.select(1); o.item_selected.emit(1); o = find.call("at%d" % e.id); ok(o.item_count == 2 and o.get_item_text(1).begins_with("Pad 1"), "the pad has a name: %s" % o.get_item_text(1)); o.select(1); o.item_selected.emit(1)
	ok(s.parts.orders.of == {e.id: [0, a.id]} and f.row({id = e.id}) == [0, a.id], "both reach the host: %s" % s.parts.orders.of); (find.call("field0") as UI.Switch).flip(); ok(s.parts.orders.shut == [0], "and a field is closed")
	ok(f.halts({id = e.id, auto = true, state = "idle", x = 0.0}) == "Its field is closed" and f.halts({id = e.id, auto = false, state = "idle", x = 0.0}) == "", "only an autopilot is held by it")
	var full := {id = e.id, auto = true, state = "wait", x = 0.0}; ok(f.halts(full) == "No room on its pad", "its pad is full"); w.fac.rested[a.id] = "Ada"; ok(f.halts(full) == "", "switched off it is not to blame"); w.fac.rested.erase(a.id)
	var sw: UI.Switch = find.call("auto%d" % e.id); ok(not sw.on, "nobody drives it"); sw.flip(); ok(f.auto(w.ents.view[e.id]), "on at once"); await frames(2); ok(e.auto, "and at the host"); sw.flip(); await frames(2); ok(not e.auto, "off again")
	var all: Button = h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "All on autopilot")[0]; await seconds(0.5); ok(not all.disabled, "there is one to send off"); all.pressed.emit(); await seconds(0.5); ok(e.auto and sw.on and all.disabled, "all are on their way"); h.close()
	# a guest: an older word of the host does not take it back
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f._close(0, true); w.my_stat()[7] = f._asked - 1; f.state({shut = [0]}); ok(f.shut == [], "it stays open"); w.my_stat()[7] = f._asked; f.state({shut = [0]}); ok(f.shut == [0], "until the host has said so"); Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)

## Looking from above: the eye flies, the body stays, and the pointer says what is meant. A short press of the right button ends what a long one only turns round.
func test_free_camera() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f := w.feature("tablets"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); var home := Vector2(0, 26); p.pos = w.terrain.at(home); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.4; p.pitch = -0.2; await seconds(0.5)
	var hit := func(button: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; p._unhandled_input(e)
	var slide := func(v: Vector2) -> void: var e := InputEventMouseMotion.new(); e.relative = v; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)
	var held := func(k: Key, t: float) -> void: key_(k, true); await seconds(t); key_(k, false); await seconds(0.6)
	p.command("overview"); await seconds(0.6); var o := p.cam.global_position; ok(p.sky.on() and Pad._points and o.distance_to(p.pos) > 30.0, "the eye goes up and the pointer is free: %.1f m" % o.distance_to(p.pos))
	var stood := p.pos; await held.call(KEY_W, 0.5); var count := p.cam.global_position; ok(p.pos.distance_to(stood) < 0.05 and count.distance_to(o) > 5.0 and absf(count.y - o.y) < 0.5 and (count - o).normalized().dot(p.fwd()) > 0.95, "W flies ahead and the body stays: %s" % (count - o)); await held.call(KEY_S, 0.5)
	o = p.cam.global_position; await held.call(KEY_SPACE, 0.4); ok(p.cam.global_position.y > o.y + 3.0 and p.grounded, "Space rises and nobody jumps"); await held.call(KEY_CTRL, 0.4); ok(absf(p.cam.global_position.y - o.y) < 3.0, "Ctrl comes down")
	key_(KEY_SHIFT, true); await held.call(KEY_W, 5.0); key_(KEY_SHIFT, false); ok(Vector2(p.sky.at.x, p.sky.at.z).distance_to(home) < Data.SKY.reach + 0.5, "no further than its reach"); p.sky.at = Vector3.INF; await seconds(0.3)
	for q in [Vector2(9, 30), Vector2(-11, 19)]: await to.call(q); ok(p.cursor.is_finite() and Vector2(p.cursor.x, p.cursor.z).distance_to(q) < 0.4, "the ground under the pointer: %s, wanted %s" % [p.cursor, q])
	o = p.cam.global_position; hit.call(MOUSE_BUTTON_WHEEL_UP, true); await seconds(0.6); count = p.cam.global_position; ok((count - o).normalized().dot((w.terrain.at(Vector2(-11, 19)) - o).normalized()) > 0.97, "the wheel goes to what the pointer is on")
	# building: drag with the pointer, turn the view with the plan in hand, a short press ends it
	p.set_build("belt1"); await to.call(Vector2(1, 31)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(9, 31)); ok(p.path.size() == 5, "a line of %d" % p.path.size()); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.3); var line: Array = range(5).map(func(i): return w.fac.at(Vector2i(i, 15))); ok(line.all(func(built): return built != null and built.type == "belt1"), "laid: %s" % [line])
	var yaw := p.yaw; var spot := p.sky.point(); hit.call(MOUSE_BUTTON_RIGHT, true); slide.call(Vector2(2, 0)); ok(p.yaw == yaw and not p.sky.turns, "a hand that shakes turns nothing"); slide.call(Vector2(80, 10)); ok(p.sky.turns and not Pad._points and p.yaw != yaw, "held it turns the view"); ok(p.sky.point().is_equal_approx(spot), "the plan stays where the pointer was"); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.build == "belt1" and Pad._points and not p.sky.turns, "and the plan stays in hand")
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.build == "" and not p.rmb, "a short press ends it")
	Binds.put("guard", KEY_KP_5, 1); var kp := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_KP_5; e.pressed = down; p._unhandled_input(e)
	p.set_build("belt1"); yaw = p.yaw; kp.call(true); slide.call(Vector2(80, 0)); ok(p.sky.turns and p.yaw != yaw, "another key of the guard turns the view, too"); kp.call(false); ok(p.build == "belt1" and not p.sky.turns, "until it is up"); kp.call(true); kp.call(false); ok(p.build == "", "and a short press ends it"); Binds.put("guard", 0, 1); p.yaw = yaw
	# taking down and opening
	await seconds(0.2); p.command("remove"); await to.call(Vector2(5, 31)); ok(p.target.get("b") == line[2], "points at the third: %s" % p.target); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.3); ok(w.fac.at(Vector2i(2, 15)) == null and w.fac.at(Vector2i(1, 15)) != null, "only that one is gone")
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not p.removing, "a short press ends this, too")
	p.sky.at = Vector3.INF; p.yaw = 0.4; p.pitch = -1.0; s.request(1, "build", ["smelter", Vector2i(-4, 6), 0]); await seconds(0.5); var b := w.fac.at(Vector2i(-4, 6)); ok(b != null, "a smelter"); if b: await to.call(b.center()); ok(p.target.get("b") == b and p.target.get("use", "") == "panel", "it can be opened from there: %s" % p.target); await frames(3); var tag: Rect2 = w.hud.prompt.get_global_rect(); ok(w.hud.prompt.visible and tag.get_center().distance_to(p.sky.point()) < 130.0 and w.hud.root.get_global_rect().encloses(tag), "its name stands by the pointer: %s, pointer %s" % [tag, p.sky.point()]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(w.hud.tab == "machine" and w.hud.win != null and not p.lmb, "a click opens it"); w.hud.close(); await frames(2); ok(Pad._points, "and the pointer is free again")
	# tablets use the very same view
	o = p.sky.at; f._carve(); await frames(3); ok(f.mode == f.CARVE and p.sky.at.distance_to(o) < 0.1, "carving goes on from where you look"); await to.call(Vector2(-1, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 33)); ok(f._n == 4, "%d pieces in the frame" % f._n); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(w.hud.tab == "tablets" and p.overview, "it asks for a name, and the view stays"); w.hud.close()
	p.command("overview"); await seconds(0.6); ok(not p.overview and not Pad._points and is_equal_approx(p.yaw, 0.4) and is_equal_approx(p.pitch, -0.2), "back in your body you look where you did: %.2f %.2f" % [p.yaw, p.pitch])
	f._carve(); await seconds(0.5); ok(p.sky.on(), "carving takes you up"); hit.call(MOUSE_BUTTON_RIGHT, true); slide.call(Vector2(60, 0)); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.mode == f.CARVE, "turning the view ends nothing"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.mode == f.NONE and not p.overview, "a short press does, and you are back")
	s.request(1, "carve", ["Row", Rect2i(0, 15, 5, 1)]); s.request(1, "tablet_read", [1]); await seconds(0.5); f.hang(1); await seconds(0.5); ok(f.mode == f.HANG and p.sky.on(), "laying has the same view"); await to.call(Vector2(-9, 37)); await seconds(0.2); ok(Rect2i(f.at, f._way(f.turns).size).has_point(Vector2i(-5, 18)), "it hangs at the pointer: %s" % f.at); var many: int = w.fac.all.size(); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.6); ok(w.fac.all.size() == many + 4, "laid: %d more" % (w.fac.all.size() - many))
	p.command("overview"); ok(f.mode == f.HANG and not p.overview, "Tab goes back to your own eyes with it"); f.unhang(); p.command("overview"); await frames(2); p.fall(); ok(not p.overview and not p.sky.on(), "who falls comes back"); leave(w); ok(not Pad._points, "nothing is left of it")
func test_keys_page() -> void:
	var was := Pad.on; Pad.on = false; var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]; var key := func(id: String) -> Button: return page.rows[id].key
	ok(page.rows.size() == Binds.all().size() and key.call("build").text == "B" and not page.rows.build.back.visible and page.all_back.disabled, "every action with its key")
	key.call("build").pressed.emit(); ok(page.waiting == "build" and key.call("build").text == "Press a key", "waits"); await tap_(KEY_M); ok(h.win != null and h.tab == "settings" and page.waiting == "", "no window opens under it")
	ok(Binds.code("build") == KEY_B and page.rows.build.note.visible and page.rows.build.swap.visible and page.rows.build.says.text == "M is Map already", "told: " + page.rows.build.says.text)
	page.rows.build.swap.pressed.emit(); ok(Binds.code("build") == KEY_M and Binds.code("map") == KEY_B and key.call("map").text == "B" and page.rows.build.back.visible and not page.rows.build.note.visible, "swapped")
	key.call("use").pressed.emit(); await tap_(KEY_ESCAPE); ok(page.waiting == "" and Binds.code("use") == KEY_E and h.win != null, "Escape gives up, and closes nothing")
	key.call("use").pressed.emit(); await tap_(KEY_QUOTELEFT); ok(page.waiting == "use" and not Con.shown(), "the console's key is not to be had"); await tap_(KEY_F6); ok(Binds.code("use") == KEY_F6, "F6")
	key.call("sneak").pressed.emit(); key_(KEY_CTRL, true); await frames(1); ok(page.waiting == "sneak", "a modifier waits to be let go"); key_(KEY_CTRL, false); await frames(1); ok(page.rows.sneak.says.text == "CTRL is Dash already", "and is a key alone: " + page.rows.sneak.says.text)
	page.rows.sneak.no.pressed.emit(); ok(not page.rows.sneak.note.visible and Binds.code("sneak") == KEY_C, "kept")
	key.call("build").pressed.emit(); key_(KEY_CTRL, true); await frames(1); var e := InputEventKey.new(); e.physical_keycode = KEY_G; e.pressed = true; e.ctrl_pressed = true; Input.parse_input_event(e); await frames(2); key_(KEY_G, false); key_(KEY_CTRL, false); ok(Binds.name_of("build") == "CTRL+G", "two together: " + Binds.name_of("build"))
	page.rows.build.back.pressed.emit(); ok(page.rows.build.says.text == "B is Map already", "as it was may be taken"); page.rows.build.swap.pressed.emit(); page.all_back.pressed.emit(); ok(Binds.own.is_empty() and key.call("use").text == "E", "all as they were")
	var push := func(b: JoyButton) -> void: for down_ in [true, false]: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down_; Input.parse_input_event(ev); Input.flush_buffered_events(); await frames(2)
	await push.call(JOY_BUTTON_DPAD_DOWN); ok(Pad.on and page.pad and page.rows.has("foot/a") and page.rows.has("seat/x") and page.rows.has("more/x") and not page.rows.has("seat/lt") and not page.rows.has("foot/start"), "the buttons now")
	Pad._focus(key.call("foot/a")); await push.call(JOY_BUTTON_A); ok(page.waiting == "foot/a" and key.call("foot/a").text == "Press a button", "waits"); await push.call(JOY_BUTTON_B)
	ok(Binds.to("foot", "a") == "b" and h.win != null and page.rows["foot/a"].glyph.text == "{b}" and page.rows["foot/b"].glyph.text == "{a}", "swapped, and B closed nothing"); ok(Pad.at == key.call("foot/a"), "the highlight stays")
	await push.call(JOY_BUTTON_B); ok(h.tab == "pause", "B is the way back as ever in a window")
	h.open("settings"); await frames(3); page = h.win.find_children("*", "KeysPage", true, false)[0]; page.rows["foot/x"].key.pressed.emit(); await push.call(JOY_BUTTON_START); ok(page.waiting == "" and h.tab == "settings" and not Binds.pads.foot.has("x"), "Menu gives up")
	Binds.pad_as_it_was(); h.close(); h.pages.settings.tab = 0; Pad.on = false; leave(w)
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); await frames(2); m.go("settings", false); m.settings_page.tab = 6; m.redo_settings(); await frames(3)
	page = m.panel.find_children("*", "KeysPage", true, false)[0]; page.rows.use.key.pressed.emit(); await tap_(KEY_F6); ok(Binds.code("use") == KEY_F6 and page.rows.use.key.text == "F6", "and in the title menu"); Binds.as_it_was(); m.settings_page.tab = 0; m.free(); Pad.on = was

# ---------------------------------------------------------------- the commandments
## A late world with the tables beside you. -> [world, feature]
func law_(at := true) -> Array:
	var w := world(true); await frames(3); var s := Net.sim; var f = w.feature("law"); w.st.techs = s.techs; if at: var b := s.fac.add("law", Factory.tile(w.player.pos) + Vector2i(2, 2), 0); w._on("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""]); w.player.pos = w.terrain.at(b.center() + Vector2(0, -3)); s.players[1].pos = w.player.pos; await frames(3)
	return [w, f]
func menu_(w: World, what: String) -> Control:
	for c in Pad._targets(w.hud.win): if c.get_meta("what", "") == what: return c
	return null
func pick_(o: OptionButton, says: String) -> void:
	for i in o.item_count: if o.get_item_text(i) == says: o.select(i); o.item_selected.emit(i); return
	ok(false, "%s is in the menu" % says)
func reads_(w: World) -> Array: return w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
func test_law_window() -> void:
	var q := await law_(); var w: World = q[0]; var f = q[1]; var h = w.hud; var l: Law = Net.sim.parts.law; h.open("law"); await frames(3)
	ok(f.page() == ["law", "Commandments"], "in the menu while they stand"); ok(menu_(w, "law_what") != null and h.win.get_meta("first") == menu_(w, "law_what"), "the sentence is there at once")
	pick_(menu_(w, "law_what"), "copper wire"); ok(f._r == ["over", "wire", 500, "make", "wire"], "what is made follows the good: %s" % [f._r]); ok(menu_(w, "law_many").get_item_text(0) == "is over", "one is, many are")
	var count: LineEdit = menu_(w, "law_n"); count.text = "1a2 3,45"; count.text_changed.emit(count.text); ok(count.text == "12345" and f._r[2] == 12345, "digits only: %s" % count.text); count.text = "99999999"; count.text_changed.emit(count.text); ok(count.text == "1000000", "no more than the most"); count.text = "750"; count.text_changed.emit(count.text)
	menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws.size() == 1 and l.laws[0][1] == ["over", "wire", 750, "make", "wire"], "carved: %s" % [l.laws]); ok(reads_(w).has("When copper wire is over 750, thou shalt not make copper wire") and reads_(w).has("1 / 10"), "and read: %s" % [reads_(w)])
	pick_(menu_(w, "law_what"), "a raid cometh"); ok(not menu_(w, "law_n"), "nothing to count in a raid"); pick_(menu_(w, "law_act"), "rest the"); pick_(menu_(w, "law_aim"), "whelk pumps"); menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws.size() == 2 and l.laws[1][1] == ["raid", "", 0, "rest", "sandpump"], "a second: %s" % [l.laws])
	pick_(menu_(w, "law_what"), "a raid cometh"); pick_(menu_(w, "law_act"), "rest the"); pick_(menu_(w, "law_aim"), "whelk pumps"); for i in 40: await get_tree().process_frame
	ok(menu_(w, "law_carve").disabled, "not twice the same"); menu_(w, "change2").pressed.emit(); await frames(3); ok(f._at == 2 and reads_(w).has("II") and not menu_(w, "change2"), "the row becomes the menus"); pick_(menu_(w, "law_what"), "it is night"); menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws[1][0] == 2 and l.laws[1][1][0] == "night", "other words, the same place")
	menu_(w, "break1").pressed.emit(); ok(l.laws.size() == 2, "asks first"); menu_(w, "break1").pressed.emit(); await frames(3); ok(l.laws.size() == 1 and l.laws[0][0] == 2, "broken")
	w.player.pos.x += 60.0; for i in 40: await get_tree().process_frame
	ok(menu_(w, "law_carve").disabled and menu_(w, "break2").disabled, "only at the tables"); leave(w)
## Somebody else carves while you write: your words, your letters and your place in them stay.
func test_law_others() -> void:
	var q := await law_(); var w: World = q[0]; var f = q[1]; var a := ["over", "plate", 9, "make", "plate"]; w.hud.open("law"); await frames(3); pick_(menu_(w, "law_what"), "glass"); var count: LineEdit = menu_(w, "law_n"); count.grab_focus(); count.text = "42"; count.text_changed.emit("42"); count.caret_column = 1
	f.on("law", [[[5, a, "Eve"]], []]); await frames(4); count = menu_(w, "law_n"); ok(count.text == "42" and count.has_focus() and count.caret_column == 1 and f._r[1] == "glass", "what you write stays"); ok(reads_(w).has("Eve") and not reads_(w).has("In force"), "and theirs is there"); var win = w.hud.win
	f.on("law", [[[5, a, "Eve"]], [5]]); for i in 40: await get_tree().process_frame
	ok(w.hud.win == win and reads_(w).has("In force"), "what applies says so, in the same window"); menu_(w, "change5").pressed.emit(); await frames(3); f.on("law", [[], []]); await frames(4); ok(f._at == 0 and f._r == a, "broken meanwhile: it may be carved anew"); leave(w)
func test_switches_window() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("switches"); var l := []
	for x in [38, 41]: s.request(1, "build", ["smelter", Vector2i(x, 37), 0]); l.append(w.fac.at(Vector2i(x, 37)))
	ok(l.all(func(item): return item != null), "two forges"); var b: Factory.B = l[0]; w.hud.machine = b; w.hud.open("machine"); await frames(2)
	ok(menu_(w, "switch").text == "Rest", "one button"); menu_(w, "switch").pressed.emit(); await frames(3); ok(s.fac.rested.has(b.id) and w.fac.rested.has(b.id) and menu_(w, "switch").text == "Wake" and reads_(w).has("Rests, switched off"), "it rests: %s" % [reads_(w)]); ok(w.trouble(b) == "rests, switched off", "and says why: " + w.trouble(b))
	f._have([b.id], "Eve"); ok(w.trouble(b) == "rests, switched off by Eve", "and who"); var idle = w.feature("idle"); idle.look(); ok(idle.causes.get("Rests, switched off by Eve", {}).get("bad") == idle.REST, "on the page Idle, too: %s" % [idle.causes.keys()]); menu_(w, "switch_many").pressed.emit(); await frames(2); ok(w.hud.win == null and f.busy() and f.on_, "the switch in hand wakes")
	await aim.call(spot_(w, b)); ok(f._here == b and f._glow.size() > 0, "it glows"); p._press(); p._release(); ok(not s.fac.rested.has(b.id) and not w.fac.rested.has(b.id), "awake"); p.command("swap"); ok(not f.on_ and f.hint().contains("{hit} rest"), "the other way")
	p._press(); await aim.call(spot_(w, l[1])); await frames(2); p._release(); ok(s.fac.rested.has(b.id) and s.fac.rested.has(l[1].id), "a row in one go: %s" % [s.fac.rested]); await frames(2)
	p.set_build("wall"); await frames(2); ok(not f.busy() and f._glow.is_empty(), "something else in hand"); p.set_build("")
	var cam := p.cam; var top: Vector3 = b.data.xf.origin; w.set_process(false); p.set_process(false); p.set_physics_process(false); cam.look_at_from_position(top + Vector3(0, 60, 1), top); ok(f.marked(w.hud.overlay.size).is_empty(), "too far for signs on foot")
	p.overview = true; ok(p.sky.on() and f.marked(w.hud.overlay.size).size() == 2, "from above they show: %s" % [f.marked(w.hud.overlay.size)]); p.overview = false; w.set_process(true); p.set_process(true); p.set_physics_process(true)
	var sim: Sim = Net.sim; Net.sim = null; f.ask([b.id], true); ok(not w.fac.rested.has(b.id), "a guest sees it at once"); w._on("rested", [PackedInt32Array([b.id]), "Eve"]); ok(w.fac.rested[b.id] == "Eve", "the host's word counts"); Net.sim = sim; leave(w)
func test_law_stone() -> void:
	var q := await law_(false); var w: World = q[0]; var f = q[1]; ok(not f.stone.visible and f.page() == [], "no tables, no letters"); var b := stand_(w, "law", Factory.tile(w.player.pos) + Vector2i(2, 2)); await frames(2); ok(f.stone.visible and f.stone.position.distance_to(b.data.xf.origin) < 0.01, "they stand on the stone")
	f.on("law", [[[1, ["night", "", 0, "rest", "smelter"], "Eve"], [2, ["raid", "", 0, "make", "gear"], "Eve"]], [2]]); ok(f._txt[1].text == "When a raid cometh, thou shalt not make gearsets" and f._txt[2].text == "" and f._num[9].text == "X", "written"); ok(f._txt[1].modulate != f._txt[0].modulate, "what applies glows")
	var m := stand_(w, "assembler", Factory.tile(w.player.pos) + Vector2i(8, 2)); w.fac.set_recipe(m, "gear"); ok(w.trouble(m) == "rests by commandment II", "a machine says why: %s" % w.trouble(m)); w.hud.machine = m; w.hud.open("machine"); await frames(2); ok(reads_(w).has("rests by commandment II"), "in its window too"); w.hud.close()
	w.fac.set_recipe(m, "motor"); ok(not w.trouble(m).begins_with("rests"), "another recipe is free"); w.gone(b.id, false); await frames(2); ok(not f.stone.visible, "gone with the stone"); leave(w)

# ---------------------------------------------------------------- the build menu: search and favourites
func test_favourites() -> void:
	var was: Variant = Settings.profile.favourites; var F := Favourites; Settings.profile.favourites = []; ok(F.all().size() == 9 and not F.some() and F.at(-1) == "" and F.at(9) == "", "nine, and all free")
	F.put(2, "belt1"); ok(F.at(2) == "belt1" and F.of("belt1") == 2 and F.some(), "kept"); F.put(4, "belt1"); ok(F.at(2) == "" and F.of("belt1") == 4, "moved, not doubled"); F.put(4, "miner"); ok(F.at(4) == "miner" and F.of("belt1") == -1, "another takes its place"); F.put(4, "miner"); ok(not F.some(), "said again it is out")
	ok(F.flip("wall") and F.of("wall") == 0 and F.flip("wall") and F.of("wall") == -1, "onto the first free one, and out"); var l := ["belt1", "belt2", "belt3", "wall", "miner", "smelter", "crate", "port", "bed"]; for k in l: F.flip(k)
	ok(F.all() == l and not F.flip("door") and F.of("door") == -1, "no more than nine"); F.put(0, "nothing"); F.put(0, "hub"); F.put(12, "door"); ok(F.all() == l, "only what can be built, and only on nine keys")
	for x in [null, 7, "belt1", {}, [1, null, ["a"], "gone", "hub", "wall", "wall"] + range(20)]: Settings.profile.favourites = x; ok(F.all().size() == 9 and F.all().filter(func(k): return k != "") == (["wall"] if x is Array else []), "a file with nonsense: %s" % [x])
	var may := func(k): return k != "belt1"
	var kinds := Data.BUILDINGS.keys().filter(F.known); ok(F.search(kinds, " STREAM ", may) == ["belt1", "belt2", "belt3"] and F.search(kinds, "eam", may) == ["belt2", "belt3", "belt1"], "the name that begins with it comes first: %s" % [F.search(kinds, "stream", may)])
	ok(F.search(kinds, "gear", may) == ["smelter", "assembler"] and "smelter" in F.search(kinds, "glass", may) and "miner" in F.search(kinds, "ore", may), "a good leads to its machine"); ok(F.search(kinds, "xyz", may).is_empty() and F.matches("wall", " ") == -1, "nothing for nothing"); Settings.profile.favourites = was; await frames(1)
func _tap(code: int, down := true) -> void:
	var e: InputEvent; if code < 16: e = InputEventMouseButton.new(); e.button_index = code; e.position = Vector2(-50, -50)
	else: e = InputEventKey.new(); e.physical_keycode = code
	e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func _hover(at: Vector2, press := 0) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	if press: for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = press as MouseButton; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
## Without the guide: its next step makes the window anew, whenever that comes.
func test_build_search() -> void:
	var was: Variant = Settings.profile.favourites; Settings.profile.favourites = []; var on := Pad.on; Pad.on = false; var guide: bool = Settings.v.guide; Settings.v.guide = false; var w := world(true); await frames(3); var h = w.hud; var p := w.player; p.control = true; h._state(); await frames(40); h.open("build"); await seconds(0.8); var s: Favourites = h._shelf(); var win: Control = h.win
	ok(s._say.text != "" and s._tab.visible and s._cards.is_empty(), "it says how, and no card is made for nothing"); _tap(KEY_SLASH); _tap(KEY_SLASH, false); ok(s.edit.is_editing() and s.edit.text == "", "ready to type")
	s.edit.text = "gran"; s.look("gran"); await frames(20); ok(s.list == ["silo"] and s._cards.keys() == ["silo"] and s.found.visible and not s._tab.visible and h.win == win, "one card, in the same window: %s" % [s.list]); var card: Control = s._cards.silo
	s.look("wa"); await frames(20); ok(s.list[0] == "panel" and not card.visible and s.found.get_child(0) == s._cards.panel, "the best first: %s" % [s.list]); s.look("gran"); await frames(2); ok(s._cards.silo == card and card.visible, "kept, not made again"); s.look("zzz"); ok(s._none.visible, "nothing is called that")
	s.edit.text = "gran"; s.look("gran"); await frames(3); _hover(card.get_global_rect().get_center()); await frames(1); ok(s.pointed() == "silo", "points at it: %s" % get_viewport().gui_get_hovered_control()); _tap(KEY_5); _tap(KEY_5, false); ok(Favourites.at(4) == "silo" and s.edit.text == "gran", "a digit in the field keeps what is pointed at"); await frames(35); ok(s._say.text == "" and not s._slots[4].disabled and s._slots[4].tooltip_text == "Granary", "it is in the row")
	_hover(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT); ok(Favourites.of("silo") == -1, "right click lets go"); _hover(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT); ok(Favourites.of("silo") == 0, "and takes the first free one"); card.get_meta("mark").call(); ok(not Favourites.some(), "the mark of a card")
	s.edit.text = "gran"; s.type(); h._rebuild(); h.kept.clear(); h.cur.key = "old"; h._state(); await seconds(0.4); s = h._shelf(); ok(h.win != win and s.edit.text == "gran" and s.edit.is_editing() and s.list == ["silo"], "made anew under your hands"); s.edit.text_submitted.emit("gran"); ok(h.win == null and p.build == "silo", "Enter takes it: " + p.build); p.set_build(""); Favourites.put(0, "wall"); Favourites.put(1, "smelter"); h.open("build"); await frames(3); s = h._shelf(); ok(s.edit.text == "" and s._tab.visible, "opened again it is empty")
	_hover(Vector2(2, 2)); _tap(KEY_2); _tap(KEY_2, false); ok(h.win == null and p.build == "smelter", "its number builds it: " + p.build); p.control = true; p.weapon = 2; _tap(KEY_1); _tap(KEY_1, false); ok(p.build == "wall" and p.weapon == 2, "and the next, while placing"); _tap(KEY_3); _tap(KEY_3, false); ok(p.weapon == 0, "a free number is what it was"); h._hint(); ok("{favourite}" in h.hint.text, "told while placing")
	p.set_build(""); _tap(KEY_1); _tap(KEY_1, false); ok(p.weapon == 1 and p.build == "", "with nothing in hand it is the sword"); w.st.techs = []; w.st.gifts = {}; Favourites.put(2, "silo"); p.set_build("wall"); _tap(KEY_3); _tap(KEY_3, false); ok(p.build == "wall", "not what nobody has learnt")
	h.open("build"); await frames(40); Pad.on = true; await frames(3); Pad._focus(h.win.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("building", "") == "shack")[0]); Pad._menu("y"); ok(Favourites.at(3) == "shack", "Y on a controller: %s" % [Favourites.all()]); ok("{y}" in Pad.view._says(h.win), "and it is told"); Pad._menu("y"); ok(Favourites.of("shack") == -1, "out again")
	Pad.on = on; h.close(); await frames(1); Settings.profile.favourites = was; Settings.v.guide = guide; leave(w)
## Research, market and stores have the field of the build menu: it narrows what is shown, also what comes later, and typing is typing.
func test_search_lists() -> void:
	var on := Pad.on; Pad.on = false; var guide: bool = Settings.v.guide; Settings.v.guide = false; var w := world(true); await frames(3); var h = w.hud; var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0)
	var tell := func() -> void: w.st = s.slow_state().duplicate(true); h._state(); await frames(3)
	s.level = 3; s.techs = {}; s.storage = {}; s.credits = 0.0; s.goals = []; await tell.call()
	var type_ := func(t: String) -> void: for c in t: for down in [true, false]: var event := InputEventKey.new(); event.unicode = c.unicode_at(0) if down else 0; event.physical_keycode = OS.find_keycode_from_string(c.to_upper()); event.keycode = event.physical_keycode; event.pressed = down; Input.parse_input_event(event); Input.flush_buffered_events()
	var shown := func() -> Array: return h.win.find_children("*", "PanelContainer", true, false).filter(func(c): return c.has_meta("find") and c.is_visible_in_tree()).map(func(c): return c.get_meta("find")[0][0])
	var none := func() -> String: var row: Search = h._field().get_parent(); return row.none.text if row.none.visible else ""
	var caps := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	h.open("research"); await seconds(0.5); var all: int = shown.call().size(); var e: LineEdit = h._field(); ok(e != null and e.text == "" and all > 20 and none.call() == "", "a field, and all of them: %d" % all)
	_tap(KEY_SLASH); _tap(KEY_SLASH, false); ok(e.is_editing() and e.text == "" and h.tab == "research", "/ goes into it"); var win: Control = h.win
	type_.call("granary"); await frames(3); var by: String = Data.TECHS[Data.BUILDINGS.silo.tech].name; ok(e.text == "granary" and h.win == win and h.tab == "research" and by in shown.call() and shown.call().size() < 4, "found by what it teaches to build, and no key of the game: %s %s" % [e.text, shown.call()])
	ok(not Data.PROPHECIES[5].title in caps.call() or Data.TECHS[Data.BUILDINGS.silo.tech].level == 5, "headings without a hit are gone")
	_tap(KEY_ESCAPE); _tap(KEY_ESCAPE, false); await frames(2); ok(h.win == win and e.text == "" and shown.call().size() == all, "Escape empties first")
	type_.call("zzzz"); await frames(2); ok(shown.call().is_empty() and none.call() == "Nothing found", "%s" % none.call()); Search.wipe(e)
	var q: Search = e.get_parent(); q.pay.flip(); await frames(2); ok(shown.call().is_empty() and none.call() == "Nothing you can pay for yet", "with empty stores: %s" % [shown.call()])
	var k: String = Data.TECHS.keys().filter(func(t): return Data.TECHS[t].level == 1)[0]; s.storage = w.tech_items(k).duplicate(); s.credits = w.tech_cost(k); await tell.call(); var can: Array = shown.call(); ok(Data.TECHS[k].name in can and can.size() < all and none.call() == "", "what the stores pay for: %s" % [can])
	for t in Data.TECHS: if Data.TECHS[t].name in can: ok(w.cant_afford(w.tech_items(t)) == "" and w.st.credits >= w.tech_cost(t) and Data.TECHS[t].level <= 3, t + " can be paid")
	e.text = "zzzz"; e.text_changed.emit("zzzz"); ok(none.call() == "Nothing found", "no such name: %s" % none.call()); Search.wipe(e); ok(not q.pay.on and shown.call().size() == all, "Escape ends the filter too")
	q.pay.flip(); Search.type_in(e); type_.call("a"); var had: Array = shown.call(); h.kept.clear(); h.cur.key = "old"; await tell.call(); await seconds(0.5); e = h._field(); q = e.get_parent(); ok(h.win != win and e.text == "a" and e.is_editing() and e.caret_column == 1 and q.pay.on and shown.call() == had, "made anew under your hands: %s %s" % [e.text, shown.call()])
	h.close(); await frames(2); h.open("research"); ok(h._field().text == "" and not h._field().get_parent().pay.on, "gone with the window"); h._field().text = "granary"; Search.go_on(h._field(), ["granary", false, 0, false]); await seconds(0.6); ok(by in shown.call() and shown.call().size() < 4, "rows that come later obey: %s" % [shown.call()]); h.close()
	w.feature("callings").mine = ["scribe", {scribe = 400.0}, 0.0]; s.storage = w.tech_items(k).duplicate(); s.credits = w.learn_cost(k); await tell.call(); h.open("research"); await seconds(0.5); h._field().get_parent().pay.flip(); await frames(2)
	ok(w.learn_cost(k) < w.tech_cost(k) and Data.TECHS[k].name in shown.call(), "a scribe pays less, and the list knows: %s" % [shown.call()]); w.feature("callings").mine = ["", {}, 0.0]; h.close()
	s.storage = {plate = 40, gear = 5, wire = 3}; await tell.call(); h.open("market"); h.pages.market.tab = 0; h._rebuild(); await seconds(0.5); e = h._field(); var held: Array = shown.call(); ok(held.size() == 3, "what you have: %s" % [held])
	while not h.cur.jobs.is_empty(): await frames(1)
	e.text = "iron"; e.text_changed.emit("iron"); ok(shown.call() == ["Iron plate"], "no ore that you have none of: %s" % [shown.call()]); e.text = "ore"; e.text_changed.emit("ore"); ok(shown.call().is_empty() and none.call() == "None in your stores", "there is such a thing: %s" % none.call()); e.text = "zzz"; e.text_changed.emit("zzz"); ok(none.call() == "Nothing found", "%s" % none.call()); e.text = "iron"; e.text_changed.emit("iron"); await tell.call(); ok(shown.call() == ["Iron plate"], "and it stays so")
	h.pages.market.tab = 4; h._rebuild(); await seconds(0.5); e = h._field(); ok(e.text == "" and shown.call().size() == Data.BUYABLE.size(), "another page, an empty field: %s" % [shown.call()]); e.text = "gl"; e.text_changed.emit("gl"); ok(shown.call() == ["Glass"], "buy parts: %s" % [shown.call()])
	h.pages.market.tab = 0; h._rebuild(); await seconds(0.3); ok(h._field().text == "" and shown.call() == held, "and back, empty: %s" % [shown.call()]); h.pages.market.tab = 2; h._rebuild(); await seconds(0.3); ok(h._field() == null, "contracts have none"); h.close()
	h.pages.stores.tab = 0; h.open("stores"); await seconds(0.5); e = h._field(); e.text = "gear"; e.text_changed.emit("gear"); ok(shown.call() == ["Gearset"], "stores: %s" % [shown.call()])
	h.pages.stores.tab = 2; h._rebuild(); await seconds(0.5); e = h._field(); ok(e != null and e.text == "" and shown.call().size() == 3, "marks: %s" % [shown.call()]); e.text = "wire"; e.text_changed.emit("wire"); ok(shown.call() == ["Copper wire"], "one of them: %s" % [shown.call()])
	h.pages.stores.tab = 1; h._rebuild(); await seconds(0.3); ok(h._field() != null, "the ledger has one"); h.pages.stores.tab = 3; h._rebuild(); await seconds(0.3); ok(h.win != null and h._field() == null, "not what stands still"); _tap(KEY_SLASH); _tap(KEY_SLASH, false); ok(h.tab == "build" and h._field().is_editing(), "there / opens the build menu as ever"); h.close()
	Pad.on = true; h.pages.stores.tab = 0; h.open("stores"); await seconds(0.5); e = h._field(); Pad._focus(e); Pad._press(); ok(Pad.view.board.visible and Pad.view.edit == e, "letters for a controller"); for c in "gear": Pad.view._put(c)
	ok(e.text == "gear" and shown.call() == ["Gearset"], "they narrow: %s" % [shown.call()])
	win = h.win; s.storage = {}; h.cur.key = "old"; h.kept.clear(); await tell.call(); await seconds(0.3); ok(h.win == win and Pad.view.edit == e, "not made anew while they are up"); Pad.view.shut(true); await seconds(0.5); ok(h.win != win and h._field().text == "gear", "and after, with what was typed")
	Pad.on = on; h.close(); Settings.v.guide = guide; h.pages.stores.tab = 0; leave(w)
## The picture of a good says its name wherever it is, and does not stand in the way of the button under it.
func test_chip_name() -> void:
	var on := Pad.on; Pad.on = false; var hits := []; var b := UI.button("", func(): hits.append(1)); b.size = Vector2(80, 80); var top := CanvasLayer.new(); top.layer = 99; add_child(top); top.add_child(b); var row := UI.h(4); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.set_anchors_preset(Control.PRESET_FULL_RECT); b.add_child(row); var c := UI.Chip.make("gear", 40); row.add_child(c); await frames(3)
	_hover(c.get_global_rect().get_center()); await frames(1); ok(get_viewport().gui_get_hovered_control() == c and UI.Chip.under(get_viewport()) == "gear" and c.get_tooltip() == "Gearset", "it says what it is: %s" % get_viewport().gui_get_hovered_control()); ok(b.is_hovered(), "the button lights up as well")
	_hover(c.get_global_rect().get_center(), MOUSE_BUTTON_LEFT); await frames(1); ok(hits.size() == 1, "the click goes through"); c.item = "wire"; ok(c.tooltip_text == "Copper wire", "another good, another name"); top.queue_free(); Pad.on = on; await frames(1)
## The book of recipes: opened on a good from another window, by click, by typing, and what it says when machines get faster.
func test_recipes_page() -> void:
	var w := world(true); await frames(3); var h = w.hud; var f = w.feature("recipes"); f.ask("elixir"); await frames(6); var row: Control = f._rows.elixir; ok(h.tab == "recipes" and f._list.get_global_rect().grow(1.0).encloses(row.get_global_rect()), "opens on it, and the list shows it: %s in %s" % [row.get_global_rect(), f._list.get_global_rect()])
	var says := func() -> Array: return f._sums.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	var win: Control = h.win; f._rows.plate.pressed.emit(); await frames(4); ok(f.item == "plate" and h.win == win and f.amount == "30" and "1 Refiner's fire" in says.call() and "10 kW" in says.call(), "a click leads there: %s" % [says.call()])
	var e: LineEdit = f._page.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree())[0]; e.text = "90,0"; e.text_changed.emit("90,0"); await frames(2); ok("3 Refiner's fire" in says.call() and "3 Ore miner" in says.call() and "30 kW" in says.call() and is_instance_valid(e) and e.is_visible_in_tree(), "typed, and the field stays: %s" % [says.call()])
	e.text_changed.emit("x"); await frames(2); ok(says.call().is_empty(), "nothing for nonsense"); e.text_changed.emit("90"); w.st.psalms = {labour = 10}; w.st.techs = w.st.techs.duplicate(); var fast: float = Data.psalm(w.st.psalms, "labour"); for q in h.live: q.call()
	await frames(2); ok("%d Refiner's fire" % ceili(3.0 / fast - 0.0001) in says.call(), "faster machines, fewer of them (%s): %s" % [fast, says.call()]); f.ask("shroud"); await frames(3); w.st.psalms = {labour = 20}; for q in h.live: q.call()
	ok(f._page.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree()).is_empty() and f._page.find_children("*", "Label", true, false).any(func(l): return "duelist" in l.text), "what the fallen leave is not reckoned"); f.ask("motor"); await frames(3); ok(f.item == "motor" and h.win == win, "another good in the open book"); f.ask(); ok(h.win == null, "and closed"); leave(w)
## The wiki in its window: every page fits, links and the way back, a search that leads to the place, spoilers only when asked for.
func test_wiki_window() -> void:
	var was := WikiView.here; WikiView.here = ["getting-started", "", ""]; WikiView.past = []; var w := world(); await frames(3); var h = w.hud; var f = w.feature("wiki"); f.command("wiki"); await frames(2); var v: WikiView = f.view; ok(h.tab == "wiki" and v._name.text == "Getting started", "the key opens it")
	var made := func(times := 6) -> void:
		while v._jobs: v._jobs.pop_front().call()
		await frames(times)
	for g in Wiki.groups():
		for id: String in g[1]: v.go(id); await made.call(2); ok(v._name.text == Wiki.page(id).title and v._body.get_combined_minimum_size().x <= WikiView.PAGE + 0.5 and v._lower.get_child_count() > 3, "%s fits: %s" % [id, v._body.get_combined_minimum_size()])
	v.go("combat"); await made.call(); v._follow("factory.md#power"); await made.call(); var sees := func(t: String) -> bool: return v._body.find_children("*", "Label", true, false).any(func(l): return l.text == t and v._page.get_global_rect().encloses(l.get_global_rect()))
	ok(v._name.text == "Factory" and sees.call("Power") and v._body.modulate.a == 1.0, "a link leads to the heading"); v.back(); await made.call(); ok(v._name.text == "Combat", "and back")
	v.go("buildings", "faith", "Palm catapult"); var tick := 0; while not v._seen and tick < 200: tick += 1; await frames(1)
	var line: Control = v._to; var y := line.global_position.y; ok(v._jobs.size() > 0 and v._page.get_global_rect().encloses(line.get_global_rect()), "the row shows before the page is complete"); while v._jobs or v._wait: await frames(1); ok(absf(line.global_position.y - y) < 1.5, "nothing moves while the page grows above: %s" % [line.global_position.y - y])
	await frames(3); ok(absf(line.global_position.y - y) < 1.5 and v._upper.get_parent() == v._body and v._page.scroll_vertical > 3000, "nor after: %s %s" % [line.global_position.y - y, v._page.scroll_vertical])
	v._look("whelk pump glass"); ok(not v._side.get_children().is_empty() and v._side.get_child(0) is Button, "found"); v._first(); await made.call(); ok(v._page.scroll_vertical > 0 or WikiView.here[1] == "", "its place: %s" % [WikiView.here]); v._look("xyzzy"); ok(v._side.get_child(0) is Label, "nothing for nonsense"); v._look(""); ok(v._rows.has("factory"), "the list is back")
	v.go("forbidden-fruit"); await made.call(); var count := v._lower.get_child_count(); var b: Button = v._lower.get_children().filter(func(q): return q is Button)[0]; b.pressed.emit(); await made.call(); ok(v._lower.get_child_count() > count, "a spoiler opens when pressed")
	f.command("wiki"); ok(h.win == null, "the key closes it"); WikiView.here = was; leave(w)
## The key opens the page on what is before you.
func test_wiki_subject() -> void:
	var was := WikiView.here; var w := world(true); await frames(3); var h = w.hud; var f = w.feature("wiki"); var p := w.player
	p.build = "splitter"; ok(f.subject()[1].begins_with("parting"), "in hand: %s" % [f.subject()]); p.build = ""
	p.target = {b = w.fac.all.values()[0], text = ""}; ok(f.subject() == Wiki.about("building", w.fac.all.values()[0].type), "looked at"); p.target = {}
	h.open("research"); ok(f.subject()[0] == "research", "a window"); h.pages.stores.tab = 1; h.open("stores"); ok(f.subject() == ["factory", "the-ledger", ""], "and its page: %s" % [f.subject()]); h.pages.stores.tab = 0; ok(f.TABS.stores.size() == h.pages.stores.STORES.size(), "every page of the stores has its heading")
	h.open("market"); f.command("wiki"); await frames(3); ok(h.tab == "wiki" and WikiView.here[0] == "trade", "it opens there"); h.close()
	for k: String in Data.BUILDINGS: ok(not Wiki.page(Wiki.about("building", k)[0]).is_empty(), "a page for %s" % k)
	for q in [["worm", ""], ["worm", "old"], ["enemy", "gunner"], ["harvester", ""], ["harvester", "behemoth"], ["dove", ""], ["wreck", ""]]: w.ents.view[-7] = {id = -7, kind = q[0], sub = q[1]}; ok(not f._thing(-7).is_empty(), "a page for %s" % [q])
	w.ents.view.erase(-7); WikiView.here = was; leave(w)

## A world that is over goes out of memory. One that goes on, as when the site gives us one that we had, does not.
func test_worlds_end() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var was: WeakRef = weakref(Net.sim); Net.sim.tick(); Net.stop(false); await frames(2); ok(was.get_ref() == null, "the first is gone once it has been left")
	Net.host({seed = 6, crew = 0, name = "unit"}, false); var s: Sim = Net.sim; var parts := s.parts.size(); ok(Net.host({sim = s, file = "worlds_end", name = "unit", seed = 6}, false) == "" and Net.sim == s, "the same again"); await frames(2); ok(parts > 0 and s.parts.size() == parts, "and it goes on: %d of %d parts" % [s.parts.size(), parts]); s = null
	Net.stop(false); await frames(2)

## A tag says that the line is bad: when it takes much longer than at its best, or so long that anybody feels it. Never to a host.
func test_slow_line() -> void:
	var w := await con_(true); var f: Feature = w.feature("wire"); ok(not f.tag.visible, "not at first"); var t := 0.0
	for i in 20: t += 0.5; f.feel(60, t); f._left -= 0.5
	ok(not f.tag.visible, "a good line says nothing")
	for i in 4: t += 0.5; f.feel(260, t)
	ok(f.tag.visible and f._text.text == "Slow connection, 260 ms", "200 ms more than usual: %s" % f._text.text)
	for i in 20: t += 0.5; f._left -= 0.5; f.feel(60, t)
	ok(not f.tag.visible, "over"); f.feel(450, t + 0.5); ok(f.tag.visible, "too long for anybody"); f._left = 0.0; f.feel(-1, t + 1.0); ok(not f.tag.visible and Net.ping() == -1, "the host has no line to itself")
	Net._msg("pings", {5: 140}); ok(Net.pings == {5: 140}, "how the others are"); Net._msg("pings", 3); ok(Net.pings == {}, "nonsense is nothing")
