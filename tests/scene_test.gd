extends Node
## Entrance scenes: the eye is in no wall, every one ends, and control comes back however it is cut short.
var fails := 0; var n := 0
const SCENES := ["og_gate", "og_wake", "agag_gate", "agag_wake", "nimrod_gate", "nimrod_wake", "tubal_gate", "tubal_wake"]
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## Who only takes down what a scene asks of the captain.
class Stand extends Feature:
	var said := []; var held := false
	func pose(who: int, name_: String, since: float) -> void: said.append([who, name_, since])
	func hold(_who: int, on: bool) -> void: held = on
var w: World; var s: Sim; var stand: Stand
func _world() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); s = Net.sim; s.raid_t = 1e9
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d)
	await frames(3); s.ents.clear(); w.ents.view.clear(); stand = Stand.new(); w.add_feature("captains", stand); Settings.profile.scenes = []; w.feature("keep")._at_gate.og = true
func _gate() -> Transform3D: return (w.feature("keep") as Object).props("og").gate_at()
## You before the gate, nothing seen yet.
func _stand_at(p: Vector3) -> void:
	w.player.pos = w.terrain.at(Vector2(p.x, p.z)); w.player.vel = Vector3.ZERO; w.player.control = true; await frames(2)
func _play(name_: String) -> bool:
	Settings.profile.scenes = []; return Scene.play(name_, _gate(), [7])
func _given_back(what: String) -> void:
	ok(not Scene.running() and w.player.film == null and not w.player.filmed and not stand.held and w.hud.main.modulate.a == 1.0, what + ": over and given back")

func test_scene_eye() -> void:
	await _world()
	for name_: String in SCENES:
		var d := Scene.read(name_); var ter := w.terrain; var walls := KeepWalls.make(ter, d.keep); var frame := walls._to
		var g := Transform3D(Basis(Vector3.UP, -Keeps.turn(d.keep) * PI * 0.5), Vector3(walls.mid.x, walls.y, walls.mid.y)) * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(Keeps.pairs(d.keep, "G")[0][0].x, 0, 0))
		var was := Vector3.INF; var bad := []
		for i in int(float(d.len) * 30) + 1:
			var p: Vector3 = g * Scene.along(d, i / 30.0)[0]; var l := walls.local(p); var tile := Keeps.tile(Vector2(l.x, l.z))
			if Keeps.at(d.keep, tile.x, tile.y) == "#" and l.y < float(Keeps.HIGH[d.keep]) + 0.3 or l.y < 0.3: bad.append([i / 30.0, "in", l])
			if was.is_finite(): var by := p - was; var far := by.length(); if far > 0.001 and walls.reach(was, by / far, far) < far - 0.001: bad.append([i / 30.0, "through", l])
			was = p
		ok(bad.is_empty(), "%s: the eye meets no wall: %s" % [name_, bad.slice(0, 4)])
		ok(float(d.cam[0][0]) == 0.0 and float(d.cam[-1][0]) == float(d.len), name_ + ": its way is as long as it is")
		ok(d.cues.all(func(q): return q[0] < d.len), name_ + ": nothing is left for later")
	ok(Scene.read("og_wake").len <= float(Data.KEEPS.waking), "the waking is over when he fights")
	Net.stop(false); w.free()
func test_scene_plays() -> void:
	await _world(); var c := w.cine
	await _stand_at(_gate() * Vector3(0, 0, 8.0))
	for name_: String in SCENES:
		ok(_play(name_) and Scene.running() and not w.player.control, name_ + " begins")
		ok(not Scene.play(name_, _gate()), "one at a time")
		var ran := 0; while Scene.running() and ran < 2000: await get_tree().process_frame; ran += 1
		_given_back(name_); ok(w.player.control, name_ + ": you move at once")
	ok(stand.said.map(func(q): return q[1]).slice(0, 3) == ["sit", "rise", "free"], "he is posed: %s" % [stand.said])
	# walking up to the gate of a keep that stands begins it by itself
	Settings.profile.scenes = []; var kf: Object = w.feature("keep"); kf.state({k = [[0, 1, 0, 0, 0, 20, 0]]}); kf._at_gate.clear(); await _stand_at(_gate() * Vector3(0, 0, 8.0)); ok(c.id == "og_gate" and c.t < 1.0, "at the gate it begins: '%s' %s %s" % [c.id, kf.rows.get("og"), kf._at_gate]); c.stop()
	# with a window open as you come it waits, and begins when you stand there with nothing in the way; from the side too
	Settings.profile.scenes = []; kf._at_gate.clear(); w.hud.open("pause"); await _stand_at(_gate() * Vector3(9.0, 0, 2.0)); ok(not Scene.running(), "a window hinders"); w.hud.close(); await frames(3); ok(c.id == "og_gate", "then it begins: '%s'" % c.id); c.stop()
	# dark: flames and lamps out, and all of it back afterwards
	var v: KeepView = kf.props("og"); var lit := v.lamps.map(func(l): return l[3]); ok(_play("og_gate"), "begins"); c.t = 10.0; await frames(30); ok(c._dark and c._shade.color.a > 0.3 and v.lamps.all(func(l): return l[3] == 0.0 or l[4] == "angel"), "it is dark: %s" % c._shade.color.a); c.stop(); ok(v.lamps.map(func(l): return l[3]) == lit, "the lamps are as before")
	# the second time only the end
	ok(_play("og_gate"), "begins"); c.stop()
	ok(Scene.play("og_gate", _gate()) and c.t >= float(c.data.len) - Scene.AGAIN, "seen: only the last of it, from %.1f" % c.t); c.stop()
	Settings.v.scenes = false; ok(not _play("og_gate"), "turned off"); Settings.v.scenes = true
	Net.stop(false); w.free()
func test_scene_cut_short() -> void:
	await _world(); var c := w.cine
	await _stand_at(_gate() * Vector3(0, 0, 8.0))
	# skipped at many moments: the view is yours and keys work
	var key := [false]; c.holds = func() -> bool: return key[0]
	for when: float in [0.1, 0.8, 4.0, 9.9, 13.0]:
		ok(_play("og_gate"), "begins"); await frames(2); c.t = when; key[0] = true
		var ran := 0; while Scene.running() and ran < 500: await get_tree().process_frame; ran += 1
		key[0] = false; _given_back("skipped at %.1f" % when); ok(w.player.control, "keys work"); await frames(40)
		var eye := w.player.cam.global_position; ok(eye.distance_to(w.player.pos) < 4.0, "the view is yours again: %.1f m" % eye.distance_to(w.player.pos))
	key[0] = true; ok(_play("og_gate"), "begins with the key down"); for i in 90: await get_tree().process_frame
	ok(Scene.running(), "a key held from before skips nothing"); key[0] = false; c.stop()
	var cuts := {
		hit = func(): w._on("hurt", [3.0, w.player.p2()]), window = func(): w.hud.open("pause"), raid = func(): w.st["raid"] = {state = "on"},
		death = func(): w.player.dead = true, riding = func(): w.player.worm = 99, moved = func(): w.player.pos += Vector3(30, 0, 0),
		off = func(): Settings.v.scenes = false, friend = func(): w.ents.people[2] = {dead = true, at = w.player.pos, fig = -1},
		enemy = func(): w.ents.view[5] = {kind = "enemy", sub = "raider", pos = w.player.p2() + Vector2(3, 0)}}
	for k: String in cuts:
		ok(_play("og_wake"), k + ": begins"); c.who = 7; cuts[k].call(); c._process(0.016); _given_back(k)
		ok(w.player.control == (k != "window"), k + ": control is where it belongs")
		if k == "window": w.hud.close()
		w.st.erase("raid"); w.player.dead = false; w.player.worm = 0; Settings.v.scenes = true; w.ents.people.erase(2); w.ents.view.erase(5); w.hurt = 0.0; await _stand_at(_gate() * Vector3(0, 0, 8.0))
	# another machine runs the world: the old one goes, with a scene in it
	var done := [false]; c.ended.connect(func(): done[0] = true); ok(_play("og_gate"), "begins"); Net.stop(false); w.free(); ok(done[0] and not Scene.running(), "gone with its world")
func test_scene_warm() -> void:
	await _world(); var stand_ := Node3D.new(); w.add_child(stand_); w.cine.warm(stand_); ok(stand_.get_child_count() == 4, "a title for each gate: %d" % stand_.get_child_count()); await frames(2); Net.stop(false); w.free()
