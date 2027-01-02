extends Node
## The table of the great houses as the client shows it: what the host says and how it is counted down, what you lay on the table, what is sent, and the
## gestures of those who speak. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## [world, its rules, the part, the feature]. A crew that may bargain, with talents and a trade mast, and no raid before it.
func table_() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.council.still = true; s.parts.feuds.still = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 9; s.credits = 1e9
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

func test_parley_view_leader() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = h[2]; var f = h[3]; var man: Leaders = s.parts.leaders; var told = w.feature("leaders")
	man.plain = false; told.state(man.state()); ok(told.after(1) == man.aim(1) and told.found(1).is_empty(), "in: %s %s" % [told.aims, told.known])
	var t := Parley.nothing(); t.pacts = ["passage"]; t.give = 500.0; p.oath = 100.0; f.state(p.state())
	ok(f.see(1).aim == p.sight(1).aim and str(Parley.weigh(f.see(1), t)) == str(Parley.weigh(p.sight(1), t)), "the host weighs the same: %s %s" % [Parley.weigh(f.see(1), t), Parley.weigh(p.sight(1), t)])
	man.learned[1] = [man.traits(1)[0]]; told.state(man.state()); f.open_on(1); await frames(3)
	var says := func(): return f._ui.traits.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(says.call() == [Data.LEADERS.aims[man.aim(1)].name, Data.LEADERS.traits[man.traits(1)[0]].name, "?"], "the chips: %s" % [says.call()])
	ok(f._ui.traits.get_child(1).tooltip_text == Data.LEADERS.traits[man.traits(1)[0]].text, "what the trait does")
	man.plain = true; ok(man.state().aims == ["", "", "", ""], "plain: no aim is said"); told.state({}); f._refresh(); ok(told.after(1) == "" and says.call() == [], "gone: %s" % [says.call()])
	w.hud.close(); leave_(w)

func test_parley_view_reasons() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var told = w.feature("opinions")
	s.rep = [0.0, 3.0, 0.0, 0.0]; s.parts.opinions.why[1] = {gift = [12.0, 3600.0], dig = [-9.0, 600.0]}; told.state(s.parts.opinions.state()); f.open_on(1); await frames(3)
	var says := func(): return f._ui.reasons.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(says.call() == ["A gift", "+12", "1 h 00", "A load dug by hand", "−9", "10 min"], "why: %s" % [says.call()])
	f.choose(2); await frames(3); ok(f._ui.reasons.get_child_count() == 0, "none of that house")
	f.choose(1); await frames(3); s.parts.opinions.why[1] = {}; s.rep[1] = 0.0; told.state(s.parts.opinions.state()); f._refresh(); ok(told.why.is_empty() and f._ui.reasons.get_child_count() == 0, "gone")
	w.hud.close(); leave_(w)

func test_parley_view_war_state() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var wars = w.feature("war")
	s.parts.war.take({at = [1], soon = {2: 90.0}, league = [1, 600.0, [0]]}); s.rep[0] = -50.0; s.parts.war.begun = [0, 1]; s.parts.war.league = {victim = 1, left = 600.0, others = [0]}; wars.state(s.parts.war.state())
	ok(wars.fighting(1) and wars.fighting(0) and wars.declared(2) and wars.with(1) and wars.with(2) and not wars.with(3) and wars.members() == [1, 0], "in: %s %s %s" % [wars.at, wars.soon, wars.league])
	wars.step(0.5); ok(absf(wars.soon[2] - 89.5) < 0.6 and wars.league[1] < 600.0, "counted down: %s %s" % [wars.soon, wars.league])
	var had: float = wars.soon[2]; wars.state({at = [0, 1], soon = {2: ceili(had)}, league = [1, 600, [0]]}); ok(wars.soon[2] == had, "whole seconds do not set it back")
	f.open_on(1); ok(f.stage.act == "threat", "he threatens: %s" % f.stage.act); await frames(3); ok(f.said == f.WAR_VERSE and f._ui.at_war.text == "At war" and not f._ui.war.visible and f._ui.swords[1].on and f._ui.swords[2].on and not f._ui.swords[3].on, "at war with him: %s" % f._ui.at_war.text); ok(f.stage.act == "threat", "he threatens: %s" % f.stage.act)
	ok(f._ui.league.visible and f._ui.league.text.contains("Gihon, Hiddekel") and (f._ui.league.text.contains("10:00") or f._ui.league.text.contains(" 9:5")), "the league: %s" % f._ui.league.text)
	f.choose(2); await frames(2); ok(f._ui.at_war.text.begins_with("War begins in 1:"), "declared: %s" % f._ui.at_war.text)
	s.parts.war.take({}); wars.state({}); f._refresh(); ok(not wars.with(1) and wars.league.is_empty() and f._ui.war.visible and not f._ui.league.visible and not f._ui.swords[1].on, "all gone")
	w.hud.close(); leave_(w)

func test_parley_view_war_declared() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = h[2]; var f = h[3]; var wars = w.feature("war"); var war: War = s.parts.war
	p.pacts = [[1, "trade", 3000.0, -1]]; f.state(p.state()); f.open_on(1); await frames(3)
	f._ui.war.pressed.emit(); await frames(3); ok(f.asking and war.soon.is_empty(), "it asks first")
	var said := " ".join(w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text))
	ok(said.contains("Every pact with them ends: Trade pact") and said.contains("Their favour falls to −30") and said.contains("The war begins in 2 minutes"), "what it does: %s" % said)
	f.ask_war(false); await frames(3); ok(not f.asking and war.soon.is_empty() and is_instance_valid(f._ui.war), "Cancel: nothing happens")
	f.ask_war(true); await frames(2); f.declare_war(); ok(f.stage.act == "threat", "he threatens: %s" % f.stage.act); await frames(3)
	ok(war.soon.has(1) and p.pacts.is_empty() and wars.declared(1) and not f.asking and f.said == f.WAR_VERSE and is_instance_valid(f._ui.give), "declared: %s %s" % [war.soon, f.said])
	f.state(p.state()); wars.state(war.state()); ok(wars.declared(1), "and the host says so: %s" % [wars.soon])
	for i in 121: war.second()
	wars.state(war.state()); f.state(p.state()); f._refresh()
	ok(wars.fighting(1) and f._ui.at_war.text == "At war", "begun: %s" % [wars.at])
	ok(Parley.why_not(f.see(1), "trade") == "You are at war with them" and Parley.why_not(f.see(1), "peace") == "", "peace is all there is: %s" % Parley.why_not(f.see(1), "trade"))
	f.set_pact("peace", true); f.balance(); ok(f.verdict(1)[0] == "They agree", "peace at a price: %s %s" % [f.terms(1), f.verdict(1)])
	f.propose(); await frames(3); wars.state(war.state()); ok(not war.at_war(1) and not wars.with(1) and p.holds(1, "peace") and f.said == f.AGREES, "peace made: %s %s" % [war.begun, f.said])
	w.hud.close(); leave_(w)

func test_parley_view_treachery() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var wars = w.feature("war"); var war: War = s.parts.war
	s.rep = [-10.0, 0.0, -10.0, 10.0]; f.open_on(1); await frames(3); war.struck(1); await frames(3); wars.state(war.state()); f._refresh()
	ok(f.said == f.BROKEN and f.stage.act == "threat" and wars.fighting(1) and wars.members().size() == war.members().size() and war.members().size() > 1, "treachery: %s %s" % [f.said, wars.members()])
	w.hud.close(); leave_(w)

func test_parley_view_commas() -> void:
	var h: Array = await table_(); var w: World = h[0]; var f = h[3]
	f.open_on(2); await frames(3); var e: LineEdit = f._ui.give; e.grab_focus()
	e.text = "12345"; e.caret_column = 5; e.text_changed.emit(e.text); ok(e.text == "12,345" and e.caret_column == 6 and f.terms(2).give == 12345.0, "%s %d" % [e.text, e.caret_column])
	e.text = "129,345"; e.caret_column = 3; e.text_changed.emit(e.text); ok(e.text == "129,345" and e.caret_column == 3, "typed in the middle: %s %d" % [e.text, e.caret_column])
	e.text = ""; e.text_changed.emit(""); ok(e.text == "" and f.terms(2).give == 0.0, "emptied")
	e.release_focus(); f.drafts[2].give = 1200000.0; f._refresh(); ok(e.text == "1,200,000", "set from outside: %s" % e.text)
	w.hud.close(); leave_(w)

## What the d-pad can get to from where a controller starts. Left and right on a switch turn it, so from there only up and down lead on.
func reached_() -> Array:
	var r: Control = Pad.root(); var seen := [Pad._first(r)]; var i := 0
	while i < seen.size():
		for d: String in ["up", "down"] if seen[i] is UI.Switch else ["up", "down", "left", "right"]:
			Pad._focus(seen[i]); Pad._go(d)
			if not Pad.at in seen: seen.append(Pad.at)
		i += 1
	return seen
func lost_() -> Array:
	var got := reached_()
	return Pad._targets(Pad.root()).filter(func(c): return c.is_visible_in_tree() and not c in got).map(func(c): return c.get_meta("what", c.get_class()))

func test_parley_view_pad() -> void:
	var h: Array = await table_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = h[2]; var f = h[3]; var was := Pad.on
	Pad.on = true; p.pacts = [[1, "trade", 3000.0, -1], [1, "passage", 3000.0, -1]]; f.state(p.state()); f.open_on(1); await frames(4)
	f.set_pact("hold", true); f.set_item(Data.HOUSES[1].wants[0]); await frames(3)
	ok(lost_() == [], "every control of the table: %s" % [lost_()])
	Pad._tab(1); await frames(4); ok(f.house == 2, "the right shoulder button goes to the next house: %d" % f.house); Pad._tab(-1); await frames(4); ok(f.house == 1, "the left one back")
	p.offers[1] = {terms = {give = 500.0, item = "", n = 0, take = 0.0, pacts = ["peace"], foe = -1}, left = 300.0}; f.drafts.clear(); f.state(p.state()); f._refresh(); await frames(3)
	ok(lost_() == [], "with an offer: %s" % [lost_()])
	f.ask_war(true); await frames(4); ok(Pad._first(Pad.root()).get_meta("what", "") == "war_no" and lost_() == [], "the question starts at Cancel: %s" % [lost_()])
	Pad._focus(Pad._first(Pad.root())); Pad._press(); await frames(4); ok(not f.asking and s.parts.war.soon.is_empty(), "pressed: cancelled")
	w.hud.close(); Pad.on = was; leave_(w)
