extends "res://tests/view_spec.gd"
## Nimrod as he is seen: his poses, the bow in his left hand, and what is his alone in a world.

const View := preload("res://scripts/client/captain_view.gd")

func pose(v: Node3D, act: String, t: float, again := false) -> void:
	var a: Dictionary = Data.CAPTAINS.nimrod.acts[act]; v.put(Vector3.ZERO, 0.0, act, t, a.len, PackedFloat32Array(a.get("hit", [])), 0.0, 0.0, 1.0 / 60.0, again)
func to(v: Node3D, act: String, t: float) -> void: for i in int(t * 60.0) + 1: pose(v, act, minf(i / 60.0, t), i == 0)

func test_nimrod_poses() -> void:
	var v: Node3D = View.new("nimrod"); add_child(v)
	for a: String in Data.CAPTAINS.nimrod.acts:
		var span: float = Data.CAPTAINS.nimrod.acts[a].len; var good := true; var jump := 0.0; var was := []
		for i in int(span * 60.0) + 2:
			pose(v, a, i / 60.0, i == 0); good = good and range(16).all(func(j): return v.joint(j).is_finite()) and v.reach(1.0).is_finite() and v.fist(true).is_finite()
			var at_now := []; for j in 16: at_now.append(v.joint(j).origin)
			if was: for j in 16: jump = maxf(jump, (at_now[j] as Vector3).distance_to(was[j]))
			was = at_now
		ok(good, a + " is whole"); ok(jump < 1.0, "%s never leaps: %.2f m in a picture" % [a, jump])
	to(v, "arrow3", 0.65); var bow: Vector3 = v.fist(false); var draw: Vector3 = v.fist(true)
	ok(bow.z < -0.5 and draw.z - bow.z > 0.6, "the bow before him in the left hand, the right draws it back: %s %s" % [bow, draw])
	ok((v.reach(1.0) - bow).length() > 0.9 and v.reach(1.0).y > bow.y + 0.6, "the bow stands in that fist: %s" % v.reach(1.0))
	var tall: float = v.joint(2).origin.y; to(v, "long", 1.9); ok(v.joint(2).origin.y < tall - 0.3, "for the long arrow he kneels: %.2f then %.2f" % [tall, v.joint(2).origin.y])
	v.free()
	var og: Node3D = View.new("og"); add_child(og); og.put(Vector3.ZERO, 0.0, "walk", 0.0, 1.0, PackedFloat32Array(), 0.0, 0.0, 0.016, true); ok(og.reach(0.0).distance_to(og.fist(true)) < 0.05, "Og's post stays in his right"); og.free()

func test_nimrod_seen() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.views.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var p := w.player.pos; var x: CaptainShow = f.shows.nimrod
	w.on_message("captain", [99, "mark", p.x, p.z - 14.0, PI, 0.0, w.my_id]); f.list[99].who = "nimrod"
	f.list[99].view.queue_free(); f.list[99].view = View.new("nimrod"); f.add_child(f.list[99].view)
	for i in 20: f.step(1.0 / 60.0)
	ok(x.mark.visible and x.mark.position.y > p.y + 2.0, "the sign stands over the marked one")
	var hp: float = w.my_stat()[Rows.Crew.HP]; w.on_message("captain", [99, "arrow1", p.x, p.z - 14.0, PI, 0.0, w.my_id])
	var flew := false; for i in 75: f.step(1.0 / 60.0); flew = flew or not x.flying.is_empty()
	ok(flew, "the arrow is seen to fly")
	ok(w.my_stat()[Rows.Crew.HP] < hp, "the arrow hurts who stands: %s from %s" % [w.my_stat()[Rows.Crew.HP], hp])
	hp = w.my_stat()[Rows.Crew.HP]; w.on_message("captain_x", ["nimrod", "rain", p.x, p.z, 0.3]); ok(x.rain.size() == 1, "a ring")
	for i in 30: f.step(1.0 / 60.0)
	ok(w.my_stat()[Rows.Crew.HP] < hp and x.rain.is_empty(), "and what falls in it hurts")
	w.on_message("captain_x", ["nimrod", "rain", p.x + 9.0, p.z, 0.3]); hp = w.my_stat()[Rows.Crew.HP]; for i in 30: f.step(1.0 / 60.0)
	ok(w.my_stat()[Rows.Crew.HP] >= hp, "not who stands outside")
	x.state({r = [[p.x + 5.0, p.z, 1.0]], dark = true}); ok(x.rain.size() == 1 and x.dark, "who joins sees rings and dark")
	w.on_message("captain_x", ["nimrod", "clear"]); ok(x.rain.is_empty() and x.flying.is_empty() and not x.dark, "all cleared away")
	Net.set_process(true); Net.stop(false); w.free()

## A real client walks against a shield, shoots it through `ask`, and sees it glide; the dark stays dark through news of the keep.
func test_nimrod_shields_from_the_client() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.views.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var x: CaptainShow = f.shows.nimrod; x.set_process(false); s.parts.captains.wake("nimrod"); var fight: Captains.Fight = s.parts.captains.fights.nimrod
	var m: Vector2 = x.Way.shield({}, 6)[0]; var shield_from := Keeps.frame(w.terrain, "nimrod"); var at: Vector2 = shield_from * (m + Vector2(0, -1.0)); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(at); w.player.pos = p.pos
	var way_: Vector2 = shield_from.basis_xform(Vector2(0, 1)); var want := Vector3(way_.x, 0.0, way_.y)
	ok(x.shoving(w.player.pos, want) == [6, 0, 1] and x.shoving(w.player.pos, -want).is_empty(), "walking against it, not from it: %s" % [x.shoving(w.player.pos, want)])
	x.ask(["push", 6, 0, 1]); ok(fight.way.shields.has(6), "the push reaches the host")
	w.on_message("captain_x", ["nimrod", "shield", 6, m.x, m.y + 2.0, 0, true]); var k: KeepView = w.feature("keep").props("nimrod")
	for i in 10: k._roll(1.0 / 60.0)
	ok(k._rolls[6][0].y > m.y and k._rolls[6][0].y < m.y + 2.0, "it glides: %s" % [k._rolls[6]])
	x._lamps(false); k.fires(true); ok(k.snuffed, "news of the keep leaves the dark"); x._lamps(true); ok(not k.snuffed, "until he falls")
	w.on_message("captain_x", ["nimrod", "hunt", 10, at.x, at.y]); ok(x.hunts.size() == 1, "an arrow from a hatch"); var hp: float = w.my_stat()[Rows.Crew.HP]
	for i in 80: x._process(1.0 / 60.0)
	ok(x.hunts.is_empty(), "and it lands: %s of %s" % [w.my_stat()[Rows.Crew.HP], hp])
	w.on_message("captain_x", ["nimrod", "whole"]); ok(x.shields.is_empty(), "whole again")
	Net.set_process(true); Net.stop(false); w.free()
