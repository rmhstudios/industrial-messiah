extends Node
## Watches the title screen, then starts a game from it. See tests/title.sh.
var bad := 0
func check(t: String, ok: bool) -> void:
	if not ok: bad += 1; print("FAIL ", t)
func seconds(x: float) -> void: for i in int(x * 30.0): await get_tree().process_frame
class Eager extends Feature:
	var asked := 0; var steps := 0
	func aim(_o: Vector3, _d: Vector3) -> Dictionary: asked += 1; return {use = "x", text = "Do it"}
	func command(_a: String) -> bool: asked += 1; return true
	func busy() -> bool: asked += 1; return true
	func step(_dt: float) -> void: steps += 1
	func _input(_e: InputEvent) -> void: asked += 1
func _ready() -> void:
	var m = get_parent(); await seconds(1.0); var before := Saves.list().size(); check("a world runs behind the menu", m.scene != null and m.menu != null and Net.title)
	var f := Eager.new(); m.scene.add_feature("eager", f); await seconds(0.5); Pad.EXTRA.hum = [KEY_U, "x", false]; var e := InputEventKey.new(); e.pressed = true; e.physical_keycode = KEY_U; Input.parse_input_event(e); await seconds(0.2); m.scene.player.command("hum"); m.scene.player._press(); m.scene.hud.open("eager"); check("features are seen there but offer nothing: %d" % f.asked, f.steps > 0 and f.asked == 0 and m.scene.player.target.is_empty() and m.scene.hud.win == null); m.scene.player.lmb = false; Pad.EXTRA.erase("hum")
	var book: Feature = m.scene.feature("chronicles"); Net.sim.emit.call("chronicle", [1, ["And it was evening."], 0], 0); await seconds(0.3); check("it reads nothing aloud: %s" % [book._lines], book.days.size() == 1 and book._lines.is_empty() and not book._label.visible)
	var ask: Feature = m.scene.feature("votes"); Net.sim.emit.call("vote", ["test", "Who?", ["A", "B"], 5.0, true], 0); await seconds(0.3); check("nor asks anybody", ask.open_ and not ask.asks()); Net.sim.emit.call("vote_end", ["test", -2, []], 0)
	var ti: TitleScene = m.scene.director; var worms := 0; var flights := 0; var most := 0; var who := []; var cranes := 0
	for i in 100:
		await seconds(1.0); var k: Array = Net.sim.ents.values().map(func(e): return e.kind); worms += k.count("worm"); flights += k.count("thopter"); cranes += k.count("airlifter"); 
		if k.size() > most: most = k.size(); who = k
		for q in ["big", "small"]: check("the %s one is there at %d s" % [q, i], Net.sim.ents.has(ti.tag[q].id) and not m.scene.terrain.is_rock(ti.tag[q].pos.x, ti.tag[q].pos.y))
	check("a serpent came", worms > 0); check("a wheel of eyes came", flights > 0); check("no crane is sent for", cranes == 0); check("they leave again, at most %s" % [who], most <= 9)
	check("the menu has the picture", m.menu.live and not m.menu.bg.visible and not m.scene.hud.visible)
	m.menu.go("likeness"); await seconds(2.0); check("you get up to be looked at", ti._up == 1.0 and m.scene.player.p2().distance_to(TitleScene.FEET()) < 0.1 and m.menu.glass.world() == m.scene); m.menu.glass._choose(Look.ROBE, 4); await seconds(0.5); check("what you choose is on", Net.sim.players[1].guise[Look.ROBE] == 4 and World.mine()[Look.ROBE] == 4)
	m.menu.go("home"); await seconds(2.0); check("and sit down again", ti._up == 0.0 and m.scene.player.anim == Figures.SIT and m.menu.glass == null); Settings.profile.look = ""
	Settings.temp = false; Net.save(); check("it is never saved", Net.save_now() == "" and Saves.list().size() == before); Settings.temp = true
	Net.stop(); m._failed("Could not reach that server"); await seconds(1.0); check("it comes back after a failed join", m.scene != null and Net.title and m.menu.note.text != "")
	Net.host({seed = 3, crew = 0, name = "bot"}, false); await seconds(1.0); check("a game ends it", m.scene == null and m.menu == null and not Net.title and m.world != null and m.world.hud.visible)
	check("only one world is left", m.get_children().filter(func(c): return c is World).size() == 1); print("BOT title ", "FAILED" if bad else "OK"); get_tree().quit(1 if bad else 0)
