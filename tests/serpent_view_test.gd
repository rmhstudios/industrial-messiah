extends Node
## The crooked serpent as the client shows it: every act, its blows on your own player and yours on it, the prompts, the bar, and nothing left when it
## sleeps. The feature is driven by hand, so that no word of the host comes between. Run by tests/client.gd.
var fails := 0; var n := 0; var update: Update
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame

func test_serpent_seen() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); await frames(8)
	var f: Feature = w.feature("serpent"); var D := Data.SERPENT; var mid: Vector2 = f.mid; var p := w.player
	w.hud.open("map"); await frames(3); w.hud.close(); await frames(3)
	w.set_process(false); p.control = true; p.dead = false; p.vehicle = 0; p.worm = 0; p.on = 0; p.dodge_t = 0.0; w.ward = 0
	var stand := func(at: Vector2) -> void: p.pos = w.terrain.at(at)
	var run := func(sec: float) -> void: for i in int(sec * 30.0): f.step(1.0 / 30.0)
	var say := func(act: String, goal: Vector2, ring: float = D.ring) -> void: f.on("serpent", [act, 40.0, goal.x, goal.y, ring, 0.0, 1])

	stand.call(mid + Vector2(200, 0)); run.call(0.2)
	ok(f.shown.get("mound", []).size() > 30 and not f.shown.has("head") and not f.bar.visible, "asleep: a furrow and nothing else")
	ok(f.round(mid, 0.4) == mid, "nothing to walk into")
	var lies := func(far: int) -> int: return f._many.mound[far][0][0].visible_instance_count
	var near: int = lies.call(0) + lies.call(1); ok(near > 30, "the furrow is drawn: %d" % near); f._many.mound[0][0][0].visible_instance_count = 0; f._many.mound[1][0][0].visible_instance_count = 0; run.call(0.2); ok(lies.call(0) + lies.call(1) == 0, "and not anew while nothing changes")

	var to := mid + Vector2(12, -9)
	for act: String in D.acts:
		say.call(act, mid if act in ["wake", "coil"] else to, D.acts.coil.ring if act == "coil" else D.ring)
		stand.call(mid + Vector2(0, 5))
		var long: float = maxf(D.acts[act].len, 3.0); var whole := true
		for i in int(long * 15.0):
			f.step(1.0 / 15.0)
			whole = whole and f.shown.get("head", []).size() == 1 and f.shown.get("seg", f.shown.get("seg_open", [])).size() == NativeCrooked.PARTS - 1 and (f.shown.head[0][0] as Transform3D).is_finite()
		ok(whole, "%s is shown" % act)
		ok(f.bar.visible == (act != "lay"), "the bar in %s" % act); ok(f.crowns() == f.bar.visible, "and its place in %s" % act)
		me_up(w)

	# its blows: the head comes down on whoever stands there, a dash takes them through it
	var base := Serpent.base(mid, 40.0); var end: Vector2 = to + base.direction_to(to) * float(D.acts.strike.over)
	for dash in [false, true]:
		say.call("strike", to); stand.call(end); me_up(w); p.dodge_t = 9.0 if dash else 0.0; var had: float = w.my_stat()[2]; var shield: float = w.my_stat()[5]
		run.call(2.0)
		var took: float = had - w.my_stat()[2] + shield - w.my_stat()[5]
		ok(absf(took - (0.0 if dash else D.acts.strike.dmg)) < 0.5, "a strike takes %s from one who %s" % [took, "dashes" if dash else "stands"])
	p.dodge_t = 0.0; me_up(w)

	# yours on it: the body on the ring, the head that lies, nothing where it is not
	say.call("circle", mid); run.call(3.0)
	var seg: Vector3 = f.nat.body()[14].origin; stand.call(Vector2(seg.x, seg.z))
	ok(f.cut(p.p2(), 0.0, "sword", 0) == "body", "a blow on its side")
	ok(f.round(p.p2(), 0.4).distance_to(p.p2()) > 3.0, "nobody stands in it")
	stand.call(mid); ok(f.cut(p.p2(), 0.0, "sword", 0) == "", "nothing in the middle")
	say.call("strike", to); run.call(2.0); var brow: Vector3 = f.nat.brow(); stand.call(Vector2(brow.x, brow.z))
	ok(f.cut(p.p2(), 0.0, "sword", 3) == "head", "a blow on its head where it lies, at %s" % [brow])
	say.call("swim", mid + Vector2(-20, 6)); run.call(2.0); var back: Vector3 = f.nat.brow(); stand.call(Vector2(back.x, back.z))
	ok(f.cut(p.p2(), 0.0, "sword", 0) == "back", "its back where it swims")
	ok(f.round(p.p2(), 0.4) == p.p2(), "it is under the ground")

	# coals, and putting them out
	say.call("circle", mid); f.coals = [[mid.x - 5.0, mid.y, mid.x + 5.0, mid.y, 1, 30.0]]; run.call(0.2); stand.call(mid + Vector2(0, 2))
	ok(f.shown.get("coal", []).size() > 8, "coals lie there"); ok(f.cut(p.p2(), 0.0, "sword", 0) == "coal", "a blow beside them")

	# its breath is seen
	say.call("breathe", to); stand.call(mid + Vector2(0, 80)); run.call(2.0); ok(f.shown.has("breath"), "fire from its mouth")

	# bowed: the hand on its head, with a crook
	say.call("lay", to); run.call(3.0); stand.call(to + Vector2(3, 0)); var dir := Vector3(-1, 0, 0); w.st.gear = {}
	ok(f.aim(p.pos, dir).get("text", "") == "You need a shepherd's crook", "without a crook: %s" % [f.aim(p.pos, dir)])
	w.st.gear = {"*": ["hooks"]}; ok(f.aim(p.pos, dir).get("use", "") == "serpent_tame", "with one: %s" % [f.aim(p.pos, dir)])
	ok(f.use(f.aim(p.pos, dir)), "and it is held"); f.released("use")

	# asleep again, and at the horn
	f.state({}); run.call(0.2)
	ok(not f.shown.has("head") and not f.shown.has("coal") and not f.shown.has("breath") and not f.bar.visible and f.round(to, 0.4) == to, "all gone")
	var horn: Factory.B = w.fac.add("thumper", Factory.tile(w.terrain.at(mid)), 0); w.builds.active[horn.id] = true; stand.call(horn.center() + Vector2(2, 0))
	w.st.storage.seal = 0; ok(f.aim(p.pos, dir).get("text", "") == "You need a seal of wrath", "no seal: %s" % [f.aim(p.pos, dir)])
	w.st.storage.seal = 1; ok(f.aim(p.pos, dir).get("use", "") == "serpent_wake", "with a seal: %s" % [f.aim(p.pos, dir)])

	# what a state from the host brings
	f.state({a = ["circle", 0.0, mid.x, mid.y, D.ring, 0.0, 0], hp = 0.4, open = true, pinned = false, missing = [], coals = []}); run.call(0.5)
	ok(f.share == 0.4 and f.shown.has("seg_open"), "its health, and its scales that stand up")
	Net.stop(false); w.free()

func me_up(w: World) -> void: var me := w.my_stat(); me[2] = 100.0; w.player.dead = false
