extends "res://tests/view_spec.gd"
## Agag as he is seen: his poses, a blade in each hand, and what stands beside him in a world.

const View := preload("res://scripts/client/captain_view.gd")
const C: Dictionary = Data.CAPTAINS.agag

func pose(v: Node3D, act: String, t: float, again := false) -> void:
	var a: Dictionary = C.acts[act]; v.put(Vector3.ZERO, 0.0, act, t, a.len, PackedFloat32Array(a.get("hit", [])), 0.0, 0.0, 1.0 / 60.0, again)
func to(v: Node3D, act: String, t: float) -> void: for i in int(t * 60.0) + 1: pose(v, act, minf(i / 60.0, t), i == 0)
func tip(v: Node3D, hand: int) -> Vector3: var w: Transform3D = (v.weapon if hand == 0 else v._second)[0].transform; return w * Vector3(0, 0, -1.2)

func test_agag_poses() -> void:
	var v: Node3D = View.new("agag"); add_child(v); ok(v._second.size() == 2, "a blade in the left hand too")
	for a: String in C.acts:
		var span: float = maxf(C.acts[a].len, 1.0); var good := true; var jump := 0.0; var was := []
		if a == "walk": continue
		for i in int(span * 60.0) + 2:
			pose(v, a, i / 60.0, i == 0); var at_now := []; for j in 16: at_now.append(v.joint(j).origin)
			at_now.append_array([tip(v, 0), tip(v, 1)]); good = good and at_now.all(func(p): return p.is_finite())
			if was: for j in 16: jump = maxf(jump, (at_now[j] as Vector3).distance_to(was[j]))
			was = at_now
		ok(good, a + " is whole"); ok(jump < 1.0, "%s never leaps: %.2f m in a picture" % [a, jump])
	v.put(Vector3.ZERO, 0.0, "walk", 0.5, 1.0, PackedFloat32Array(), 0.0, 0.0, 1.0, true); ok(v.joint(2).origin.y > 2.0 and v.joint(2).origin.y < 2.8, "he stands, his head at %.1f m" % v.joint(2).origin.y)
	to(v, "thrust", C.acts.thrust.hit[0]); ok(tip(v, 0).z < -2.0 and tip(v, 1).z < -2.0, "both blades go out ahead: %s %s" % [tip(v, 0), tip(v, 1)])
	to(v, "one", C.acts.one.hit[0]); ok(tip(v, 0).z < -0.8, "across before him: %s" % tip(v, 0))
	to(v, "two", C.acts.two.hit[0]); ok(tip(v, 1).z < -0.8, "and back with the left: %s" % tip(v, 1))
	v.free()

func test_agag_seen() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.views.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var show: CaptainShow = f.shows.agag; var p := w.player.pos
	w.on_message("captain", [99, "walk", p.x, p.z - 9.0, PI, 0.0, 1]); f.list[99].who = "agag"
	w.on_message("captain_x", ["agag", "others", false, [201, 202]]); ok(show.others.size() == 2, "two shrouded ones")
	f.step(0.02); var hp: float = w.my_stat()[Rows.Crew.HP]; w.on_message("captain_x", ["agag", "strike", 201, p.x, p.z - 2.0, PI])
	for i in 80: f.step(1.0 / 60.0)
	ok(w.my_stat()[Rows.Crew.HP] < hp, "a shade's blow hurts: %s from %s" % [w.my_stat()[Rows.Crew.HP], hp])
	w.on_message("captain_x", ["agag", "others", true, [203, 204]]); ok(show.three and show.others.size() == 2, "three of him")
	show.state({three = true, others = [203]}); ok(show.others.size() == 1, "one has fallen")
	w.on_message("captain_x", ["agag", "over"]); ok(show.others.is_empty() and not show.three, "nothing stands about")
	Net.set_process(true); Net.stop(false); w.free()

## A real client's blade cuts a veil, through `ask` to the host and back to what is seen.
func test_agag_veil_from_the_client() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.views.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var show: CaptainShow = f.shows.agag; s.parts.captains.wake("agag"); var fight: Captains.Fight = s.parts.captains.fights.agag
	var q: Array = show.Way.ends(w.terrain, 26); var mid: Vector2 = (q[0] + q[1]) * 0.5; var n_: Vector2 = (q[1] - q[0]).orthogonal().normalized(); var at: Vector2 = mid + n_ * 1.5
	var p: Sim.P = s.players[1]; p.pos = s.terrain.at(at); w.player.pos = p.pos
	f._new(fight.e.id, "agag", s.terrain.at(fight.e.pos), 0.0)
	f.blow(w.player.pos, Vector3(-n_.x, 0.0, -n_.y), 1); ok(fight.way.down.get(26, "") == "cut", "cut on the host: %s" % [fight.way.down])
	for m: Array in [["captain_x", ["agag", "veil", 26, "cut"]]]: w.on_message(m[0], m[1])
	ok(show.down.get(26, "") == "cut" and w.feature("keep").props("agag")._veil[26] == 1, "and seen")
	w.on_message("captain_x", ["agag", "stir", 27]); ok(w.feature("keep").props("agag")._stirs.has(27), "cloth stirs")
	w.on_message("captain_x", ["agag", "whole"]); ok(show.down.is_empty() and w.feature("keep").props("agag")._veil[26] == 0, "whole again")
	Net.set_process(true); Net.stop(false); w.free()
