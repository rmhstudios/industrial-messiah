extends Node
## The table of the great houses as the client shows it: what the host says and how it is counted down, what you lay on the table, what is sent, and the
## gestures of those who speak. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## [world, its rules, the part, the feature]. A crew that may bargain, with talents and a trade mast, and no raid before it.
func table_() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 9; s.credits = 1e9
	s.fac.add("mast", Vector2i(30, 30), 0)
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d)
	await frames(3); var p: Parley = s.parts.parley; var f = w.feature("parley"); ok(w.fac.trading() and f.shut_(1) == "", "they listen: %s" % f.shut_(1)); f.state(p.state())
	return [w, s, p, f]
func leave_(w: World) -> void: Net.stop(false); w.free()

func test_parley_view_state() -> void:
	var h: Array = await table_(); var w: World = h[0]; var f = h[3]
	var t := Parley.nothing(); t.pacts = ["trade"]; t.give = 500.0
	var d := {purse = [50, 100, 100, 100], pacts = [[1, "peace", 600, -1]], offers = {2: [t, 300]}, oath = 120}
	f.state(d); ok(f.told.pacts.size() == 1 and f.told.offers.has(2) and f.told.oath == 120.0, "in: %s" % [f.told])
	f.step(10.0); ok(is_equal_approx(f.told.pacts[0][2], 590.0) and is_equal_approx(f.told.offers[2][1], 290.0) and is_equal_approx(f.told.oath, 110.0), "the seconds count down: %s" % [f.told])
	f.state(d); ok(is_equal_approx(f.told.pacts[0][2], 590.0) and is_equal_approx(f.told.offers[2][1], 290.0), "whole minutes do not set them back: %s" % [f.told])
	f.step(300.0); ok(f.told.offers.is_empty() and f.told.pacts.size() == 1, "an offer runs out: %s" % [f.told])
	f.state({}); ok(f.told.pacts.is_empty() and f.told.offers.is_empty(), "all gone")
	leave_(w)

func test_parley_view_offer() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = h[2]; var f = h[3]
	var t := Parley.nothing(); t.pacts = ["trade"]; t.give = 500.0
	p.offers[1] = {terms = t, left = 300.0}; f.state(p.state()); f.house = 1
	ok(f.offered(1) and f.terms(1) == t and f.verdict(1)[0].begins_with("Their offer stands"), "their offer lies on the table: %s %s" % [f.terms(1), f.verdict(1)])
	f.set_number("give", "700"); ok(not f.offered(1) and f.terms(1).give == 700.0 and f.terms(1).pacts == ["trade"] and f.told.offers[1][0].give == 500.0, "changed, it is yours: %s" % [f.terms(1)])
	f.drafts.erase(1); var had: float = s.credits; f.reply(true)
	ok(p.holds(1, "trade") and is_equal_approx(s.credits, had - 500.0) and not p.offers.has(1) and not f.told.offers.has(1), "accepted: %s %s" % [p.pacts, had - s.credits])
	leave_(w)

func test_parley_view_propose() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = h[2]; var f = h[3]
	f.house = 1; ok(f.why_not_send(1) == "Put something on the table", "nothing yet: %s" % f.why_not_send(1))
	f.set_pact("trade", true); ok(f.terms(1).pacts == ["trade"] and f.verdict(1)[0] != "" and (f.verdict(1)[0] == "They agree") == Parley.agrees(f.see(1), f.terms(1)), "the verdict is theirs: %s" % [f.verdict(1)])
	f.balance(); ok(f.verdict(1)[0] == "They agree" and Parley.agrees(f.see(1), f.terms(1)), "balanced: %s %s" % [f.terms(1), f.verdict(1)])
	var give: float = f.terms(1).give; var had: float = s.credits; ok(f.why_not_send(1) == "", "it can be sent: %s" % f.why_not_send(1))
	f.propose(); ok(p.holds(1, "trade") and is_equal_approx(s.credits, had - give), "the host has what was sent: %s, paid %s of %s" % [p.pacts, had - s.credits, give])
	ok(f.said == f.AGREES and f.stage.act == "yes" and f.drafts.is_empty(), "he agrees: %s %s" % [f.said, f.stage.act])
	f.state(p.state()); f.set_pact("hold", true); f.set_foe(2); var sent: Dictionary = f.terms(1); ok(sent.foe == 2 and "hold" in sent.pacts, "a house to hold back: %s" % [sent])
	leave_(w)

func test_parley_view_typing() -> void:
	var h: Array = await table_(); var w: World = h[0]; var p: Parley = h[2]; var f = h[3]
	f.open_on(2); await frames(3); ok(w.hud.tab == "parley" and f.house == 2, "the window is open: %s" % w.hud.tab)
	var e: LineEdit = f._ui.give; e.grab_focus(); e.text = "12"; e.caret_column = 2; e.text_changed.emit("12"); ok(f.terms(2).give == 12.0, "typed: %s" % [f.terms(2)])
	f.state(p.state()); f._refresh(); await frames(2)
	ok(is_instance_valid(e) and f._ui.give == e and e.text == "12" and e.has_focus(), "a state leaves what is typed")
	e.text = "1a3"; e.text_changed.emit("1a3"); ok(e.text == "13" and f.terms(2).give == 13.0, "figures only: %s" % e.text)
	w.hud.close(); leave_(w)

func test_parley_view_gestures() -> void:
	for who: String in Parley.CAPTAINS:
		var v: ParleyStage.View = ParleyStage.View.new(who); add_child(v); var heads := {}
		for act: String in ["hear", "speak", "yes", "no", "threat"]:
			var len_: float = ParleyStage.LENGTH.get(act, 3600.0); var fine := true
			for i in 21:
				v.put(Vector3.ZERO, 0.0, act, i * 0.15, len_, PackedFloat32Array([0.4]), 0.0, 0.0, 0.15, i == 0)
				for j in 16: fine = fine and v.joint(j).is_finite()
				fine = fine and v.fist(true).is_finite() and v.fist(false).is_finite()
				if i == 7: heads[act] = v.joint(2)
			ok(fine, "%s %s: every joint is somewhere" % [who, act])
		for act: String in ["speak", "yes", "no", "threat"]: ok(not (heads[act] as Transform3D).is_equal_approx(heads.hear), "%s %s moves his head" % [who, act])
		v.free()
