extends "res://tests/parley_client.gd"
## What a house asks of the crew, as the client shows it: the card, the window, each answer, and an answer that the host did not take. Run by tests/client.gd.

## [world, rules, part of the demands, feature of the demands, feature of the window]
func house_(rank := 9) -> Array:
	var h: Array = await table_(); var s: Sim = h[1]; s.level = rank; s.parts.leaders.plain = true; s.parts.leaders.learned = [[], [], [], []]
	var w: World = h[0]; w.st.level = rank; w.feature("leaders").state(s.parts.leaders.state()); w.feature("wrath").truce = []
	return [w, s, s.parts.demands, w.feature("demands"), h[3]]
func open_(h: Array, kind: String, house := 1, item := "", many := 0) -> void:
	var d: Demands = h[2]; d.matter = {}; d._open(kind, house, Data.DEMANDS.time if kind != "greeting" else Data.DEMANDS.answer, item, many); h[3].state(d.state())
func button_(f: Feature, what: String) -> Button:
	for b: Button in f.w.hud.win.find_children("*", "Button", true, false): if b.get_meta("what", "") == what and not b.is_queued_for_deletion(): return b
	return null
func words_(w: World) -> String: return " ".join(w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))

func test_demands_view_card() -> void:
	var h: Array = await house_(); var w: World = h[0]; var f = h[3]
	ok(not f.waiting() and not f.card.visible, "nothing asked")
	open_(h, "greeting", 0); await frames(3); ok(f.about(0) and f.card.visible and f._title.text == "Hiddekel greets you" and not f._have.visible and (f._time.text == "10:00" or f._time.text.begins_with("9:5")), "the greeting: %s %s" % [f._title.text, f._time.text])
	f.step(30.0); f.state(h[2].state()); ok(absf(f.matter.left - 570.0) < 2.0, "counted down: %s" % f.matter.left)
	h[2].matter = {}; f.state(h[2].state()); await frames(2); ok(not f.waiting() and not f.card.visible, "gone")
	w.st.storage.glass = 40; open_(h, "goods", 1, "glass", 120); await frames(3); ok(f.card.visible and f._have.text.begins_with("40 / 120") and f._chip.item == "glass" and f.short_() == "Missing: 80 glass", "glass: %s %s" % [f._have.text, f.short_()])
	f.on("demand", [1, "answer", "Ada"]); ok(not f.waiting() and not f.card.visible, "somebody else answers: closed for all")
	leave_(w)

func test_demands_view_greeting() -> void:
	for q in [["honour", Data.DEMANDS.honour], ["plain", Data.DEMANDS.plain], ["defy", Data.DEMANDS.defy]]:
		var h: Array = await house_(1); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var table = h[4]
		open_(h, "greeting", 0); var had: float = s.rep[0]; f.command("audience"); await frames(3)
		ok(w.hud.tab == "parley" and table.house == 0 and button_(f, "demand_honour") != null and not table._ui.has("give"), "rank 1, no table: %s %d" % [w.hud.tab, table.house])
		ok(words_(w).contains("The House of Hiddekel greets you") and words_(w).contains("No answer in time is an insult: −12 favour"), "what is said: %s" % words_(w))
		ok(Pad._first(Pad.root()).get_meta("what", "") == "demand_plain" if Pad.on else true, "a controller starts at the plain word")
		button_(f, "demand_" + q[0]).pressed.emit(); await frames(3)
		ok(s.rep[0] == had + q[1] and h[2].matter.is_empty() and not f.waiting() and not f.card.visible, "%s: %s %s" % [q[0], s.rep, h[2].matter])
		ok(table._ui.has("give") and table.shut_(0).begins_with("They listen once"), "the table is back, and says why not: %s" % table.shut_(0))
		w.hud.close(); leave_(w)

func test_demands_view_give_and_refuse() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var table = h[4]
	s.storage.glass = 40; w.st.storage.glass = 40; open_(h, "goods", 1, "glass", 120); f.command("audience"); await frames(3)
	ok(words_(w).contains("They demand 120 glass") and words_(w).contains("You have 40") and button_(f, "demand_give").disabled and f._ui.why.text == "Missing: 80 glass", "too little: %s" % words_(w))
	f.reply("give"); ok(f.waiting() and not h[2].matter.is_empty(), "nothing is sent")
	ok(table._ui.marks[1].on and not table._ui.marks[2].on, "a mark on its tab")
	table.choose(2); await frames(3); ok(table._ui.has("give") and button_(f, "demand_give") == null, "the others keep their table"); table.choose(1); await frames(3)
	s.storage.glass = 400; w.st.storage.glass = 400; f.step(0.1); ok(not button_(f, "demand_give").disabled, "now there is enough")
	var had: float = s.rep[1]; button_(f, "demand_give").pressed.emit(); await frames(3)
	ok(s.rep[1] == had + Data.DEMANDS.give and s.storage.glass == 280 and table.said == table.AGREES and table._ui.has("give") and not table._ui.marks[1].on, "given: %s %s %s" % [s.rep, s.storage.glass, table.said])
	open_(h, "talents", 1, "", 500); await frames(3); ok(words_(w).contains("They demand 500 talents") and not table._ui.has("give"), "comes into the open window: %s" % words_(w))
	had = s.rep[1]; var money: float = s.credits; button_(f, "demand_refuse").pressed.emit(); await frames(3)
	ok(s.rep[1] == had + Data.DEMANDS.refuse and s.credits == money and table.said == table.REFUSES and not f.waiting(), "refused: %s" % [s.rep])
	f.command("audience"); await frames(3); ok(w.hud.win == null, "the key closes it again")
	f.command("audience"); await frames(3); ok(w.hud.tab == "parley", "and opens the great houses with nothing asked"); w.hud.close(); leave_(w)

func test_demands_view_guess() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]
	s.credits = 0.0; w.st.credits = 400.0; open_(h, "talents", 1, "", 120)
	f.reply("give"); ok(not f.waiting() and not f.card.visible and h[2].matter.get("n") == 120, "answered at once, though the host has too little: %s %s" % [f.waiting(), h[2].matter])
	f.state(h[2].state()); ok(not f.waiting(), "believed for a moment")
	f.step(f.SURE + 0.1); f.state(h[2].state()); ok(f.waiting() and f.card.visible, "then it is back")
	leave_(w)

func test_demands_view_favour() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var man: Leaders = s.parts.leaders; var told = w.feature("leaders")
	man.plain = false; var two: Array = man.traits(1); man.learned[1] = two.duplicate(); told.state(man.state())
	for a: String in f.ANSWERS: ok(is_equal_approx(f.favour(1, a, 10.0), 10.0 * man.weigh(1, f.ANSWERS[a][1])), "all is known, %s: %s %s" % [a, f.favour(1, a, 10.0), 10.0 * man.weigh(1, f.ANSWERS[a][1])])
	man.learned[1] = []; told.state(man.state())
	for a: String in f.ANSWERS: ok(is_equal_approx(f.favour(1, a, 10.0), 10.0 * Leaders.known_weigh(man.aim(1), [], f.ANSWERS[a][1])), "a hidden trait is not told: %s" % a)
	leave_(w)

func test_demands_view_keys() -> void:
	var h: Array = await house_(); var w: World = h[0]; var f = h[3]; var table = h[4]; var was := Pad.on
	open_(h, "talents", 2, "", 500); await frames(2); var e := InputEventKey.new(); e.physical_keycode = Binds.code("audience"); e.pressed = true; w.hud._unhandled_input(e); await frames(3)
	ok(w.hud.tab == "parley" and table.house == 2, "F5 receives the house that asks: %s %d" % [w.hud.tab, table.house]); w.hud.close()
	Pad.on = true; ok(Pad.say("{audience}") == Pad.say("{tongue}"), "the controller's button: " + Pad.say("{audience}")); w.hud.pad_do("tongue", true); await frames(3)
	ok(w.hud.win != null and w.hud.tab == "parley" and table.house == 2, "it opens the window"); w.hud.close(); Pad.on = was; leave_(w)

## Gihon claims the field of Euphrates.
func side_(h: Array) -> void: h[2].matter = {}; h[2].ask_side(1, 3, 3); h[3].state(h[2].state())

func test_demands_view_side_card() -> void:
	var h: Array = await house_(); var w: World = h[0]; var f = h[3]; var lands = w.feature("feuds")
	ok(lands.owners == Feuds.defaults() and lands.fought() == -1, "as it begins")
	side_(h); await frames(3); ok(f.about(1) and f.about(3) and not f.about(0) and f.card.visible and f._title.text == "Gihon and Euphrates fight" and f._have.text == Data.ERGS[3].name and not f._chip.visible, "the card: %s %s" % [f._title.text, f._have.text])
	ok(lands.fought() == 3, "swords on the map while they ask")
	h[2].matter = {}; f.state(h[2].state()); lands.state({owner = [0, 1, 2, 1, 0, 1, 2, 3], fight = {attacker = 1, defender = 3, field = 7, left = 100}}); ok(lands.of(3) == 1 and lands.fought() == 7, "the host's word: %s" % [lands.owners])
	lands.state({}); ok(lands.of(3) == 3 and lands.fought() == -1, "and back")
	leave_(w)

func test_demands_view_side() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var table = h[4]
	s.credits = 0.0; w.st.credits = 0.0; side_(h); f.command("audience"); await frames(3)
	ok(w.hud.tab == "parley" and table.house == 1, "the one who claims is received")
	ok(words_(w).contains("The House of Gihon claims the %s from the House of Euphrates" % Data.ERGS[3].name) and words_(w).contains("if you stand aside") and words_(w).contains("50% if you stand aside, 80% if you help Gihon, 20% if you help Euphrates"), "what is said: %s" % words_(w))
	ok(button_(f, "demand_attacker").disabled and button_(f, "demand_defender").disabled and not button_(f, "demand_aside").disabled and f._ui.why.text.begins_with("You have only"), "no talents: %s" % f._ui.why.text)
	ok(table._ui.marks[1].on and table._ui.marks[3].on and not table._ui.marks[0].on, "a mark on both")
	table.choose(3); await frames(3); ok(button_(f, "demand_aside") != null and not table._ui.has("give"), "the other has the same sheet")
	table.choose(0); await frames(3); ok(button_(f, "demand_aside") == null and table._ui.has("give"), "the rest keep their table"); table.choose(3); await frames(3)
	f.command("audience"); await frames(3); ok(w.hud.win == null, "the key closes it from either")
	s.credits = 1e9; w.st.credits = 1e9; s.parts.war.declare(3, "Ada"); w.feature("war").state(s.parts.war.state()); f.command("audience"); await frames(3)
	ok(not button_(f, "demand_attacker").disabled and button_(f, "demand_defender").disabled and f._ui.why.text == "You are at war with the House of Euphrates", "no help for an enemy: %s" % f._ui.why.text)
	f.reply("defender"); ok(f.waiting() and not h[2].matter.is_empty(), "nothing is sent")
	var had: float = s.rep[1]; button_(f, "demand_attacker").pressed.emit(); await frames(3)
	ok(s.rep[1] == had + Data.FEUDS.stood and h[2].matter.is_empty() and s.parts.feuds.fight.side == 1 and not f.waiting() and not f.card.visible, "helped: %s %s" % [s.rep, s.parts.feuds.fight])
	w.hud.close(); leave_(w)

func test_demands_view_tribute() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var table = h[4]
	s.credits = 1e9; w.st.credits = 1e9; open_(h, "tribute", 1, "", 900); await frames(3); ok(f._title.text == "Gihon asks tribute", "the card: %s" % f._title.text)
	f.command("audience"); await frames(3)
	ok(words_(w).contains("They ask a tribute of 900 talents") and words_(w).contains("War. It begins in 2 minutes, and their favour falls to −30") and words_(w).contains("No answer in time means war"), "said plainly: %s" % words_(w))
	button_(f, "demand_refuse").pressed.emit(); await frames(3)
	ok(s.parts.war.soon.has(1) and table.said == table.WAR_VERSE and not f.waiting(), "war: %s %s" % [s.parts.war.soon, table.said])
	w.hud.close(); leave_(w)


func test_envoys_view_send_and_recall() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var table = h[4]; var e = w.feature("envoys"); var part: Envoys = s.parts.envoys
	s.credits = 1e9; w.st.credits = 1e9; table.open_on(1); await frames(3); button_(table, "envoys").pressed.emit(); await frames(3)
	ok(table.sending and not table._ui.has("give") and button_(table, "envoy_court") != null and words_(w).contains("Envoys to the House of Gihon") and words_(w).contains("Free: 3 of 3"), "the sheet: %s" % words_(w))
	ok(words_(w).contains("+7 favour") and words_(w).contains("Caught 2 times in 10: −10 favour") and words_(w).contains("A job takes 24 minutes"), "what each brings: %s" % words_(w))
	ok(Pad._first(Pad.root()).get_meta("what", "") == "envoy_back" if Pad.on else true, "a controller starts at Back")
	ok(button_(table, "envoy_sow").disabled and words_(w).contains("Choose a house"), "a foe first: %s" % words_(w))
	button_(table, "envoy_foe2").pressed.emit(); await frames(3)
	ok(e.foe == 2 and (button_(table, "envoy_sow").disabled == (e.why_not(1, "sow") != "")), "chosen: %s" % e.why_not(1, "sow"))
	button_(table, "envoy_court").pressed.emit(); await frames(3)
	ok(part.out.get(1, {}).get("job") == "court" and e.out.has(1) and button_(table, "envoy_court") == null and button_(table, "envoy_home") != null and words_(w).contains("Time left 2") and words_(w).contains("Free: 2 of 3"), "sent: %s %s" % [part.out, words_(w)])
	e.state(part.state()); e.step(30.0); ok(absf(e.out[1].left - 1410.0) < 2.0, "counted down: %s" % e.out[1].left)
	button_(table, "envoy_home").pressed.emit(); await frames(3)
	ok(part.out.is_empty() and e.out.is_empty() and button_(table, "envoy_court") != null, "home: %s" % [part.out])
	button_(table, "envoy_back").pressed.emit(); await frames(3); ok(not table.sending and table._ui.has("give"), "Back returns to the table")
	button_(table, "envoys").pressed.emit(); await frames(2); button_(table, "envoys").pressed.emit(); await frames(2); ok(not table.sending, "and so does Envoys")
	w.hud.close(); leave_(w)

func test_envoys_view_guess() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var e = w.feature("envoys"); var part: Envoys = s.parts.envoys
	s.credits = 0.0; w.st.credits = 1e9; e.send(0, "court"); ok(e.out.has(0) and part.out.is_empty(), "shown at once, though the host has too little")
	e.state(part.state()); ok(e.out.has(0), "believed for a moment"); e.step(e.SURE + 0.1); e.state(part.state()); ok(not e.out.has(0), "then it is gone")
	s.credits = 1e9; e.send(0, "court"); e.state(part.state()); e.recall(0); ok(not e.out.has(0), "recalled")
	part.out = {0: {job = "court", foe = -1, left = 100.0, caught = 0.0}}; e.state(part.state()); ok(not e.out.has(0), "an old word does not bring him back")
	part.owed = [2, 0, 0, 0]; e.state(part.state()); e.spent(0); e.state(part.state()); ok(e.owed(0) == 1, "a debt called in shows at once")
	e.step(e.SURE + 0.1); e.state(part.state()); ok(e.owed(0) == 2, "and is back if the host did not take it")
	w.st.level = 2; ok(e.why_not(1, "court").begins_with("Envoys go out once"), "rank 3: %s" % e.why_not(1, "court"))
	leave_(w)

func test_envoys_view_debt_table() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var p: Parley = s.parts.parley; var table = h[4]; var e = w.feature("envoys"); var part: Envoys = s.parts.envoys
	table.open_on(1); await frames(3); ok(not table._ui.debt.visible and not words_(w).contains("debt"), "nothing owed, nothing shown")
	part.owed[1] = 1; e.state(part.state()); table._refresh(); await frames(2)
	ok(table._ui.debt.visible and words_(w).contains("They owe you a debt") and words_(w).contains("Call in a debt"), "one: %s" % words_(w))
	part.owed[1] = 2; e.state(part.state()); table._refresh(); ok(words_(w).contains("They owe you 2 debts"), "two: %s" % words_(w))
	table.set_pact("passage", true); table._ui.debt_switch.flip(); await frames(2)
	ok(table.terms(1).debt and str(Parley.weigh(table.see(1), table.terms(1))) == str(Parley.weigh(p.sight(1), table.terms(1))) and words_(w).contains("They owe you"), "both weigh alike: %s" % [Parley.weigh(table.see(1), table.terms(1))])
	table.balance(); table.propose(); await frames(3)
	ok(p.holds(1, "passage") and part.owed[1] == 1 and e.owed(1) == 1, "struck: %s %s" % [part.owed, p.pacts])
	w.hud.close(); leave_(w)

func test_envoys_view_remind() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var table = h[4]; var e = w.feature("envoys"); var part: Envoys = s.parts.envoys
	s.credits = 1e9; w.st.credits = 1e9; open_(h, "tribute", 1, "", 900); f.command("audience"); await frames(3)
	ok(button_(f, "demand_debt") == null, "nothing owed")
	part.owed[1] = 1; e.state(part.state()); await frames(3)
	ok(button_(f, "demand_debt") != null and words_(w).contains("Uses the debt they owe you"), "comes into the open window: %s" % words_(w))
	var had: float = s.rep[1]; button_(f, "demand_debt").pressed.emit(); await frames(3)
	ok(h[2].matter.is_empty() and part.owed[1] == 0 and e.owed(1) == 0 and s.rep[1] == had and s.credits == 1e9 and not s.parts.war.at_war(1) and not f.waiting(), "settled: %s %s" % [part.owed, s.rep])
	w.hud.close(); leave_(w)

func test_fealty_view() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var table = h[4]; var f = w.feature("fealty"); var part: Fealty = s.parts.fealty
	s.credits = 1e9; w.st.credits = 1e9; table.open_on(1); await frames(3)
	var b := button_(table, "fealty"); ok(b != null and b.is_visible_in_tree() and b.disabled and words_(w).contains("They swear as your ally") and button_(table, "release") != null and not button_(table, "release").is_visible_in_tree(), "not yet: %s" % words_(w))
	s.rep[1] = Data.FEALTY.favour; w.st.rep[1] = Data.FEALTY.favour; f.step(0.1); await frames(2); ok(not b.disabled and words_(w).contains("◎ %s" % Data.fmt(f.cost(1))), "what it costs: %s" % words_(w))
	b.pressed.emit(); await frames(3); ok(part.sworn(1) and f.oath.has(1), "sworn to you at once: %s" % [part.oath])
	f.state(part.state()); f.step(0.1); await frames(2)
	ok(words_(w).contains("Sworn to you") and words_(w).contains("Loyalty") and words_(w).contains("a day") and words_(w).contains("−10 favour") and f._ui.n.text == "60" and not b.is_visible_in_tree(), "how it keeps it: %s" % words_(w))
	button_(table, "war").pressed.emit(); await frames(3); ok(words_(w).contains("Their oath to you ends"), "war says what it ends: %s" % words_(w))
	button_(table, "war_no").pressed.emit(); await frames(3)
	button_(table, "release").pressed.emit(); await frames(3); ok(not part.sworn(1) and not f.oath.has(1) and button_(table, "fealty").is_visible_in_tree(), "released: %s" % [part.oath])
	w.st.level = 6; f.step(0.1); await frames(2); ok(not button_(table, "fealty").is_visible_in_tree(), "nothing of it before rank 7")
	w.hud.close(); leave_(w)

## The council sits, as the client shows it.
func council_(h: Array, a := "mills", b := "cheap") -> void: var c: Council = h[1].parts.council; c.open = {}; c.meet(a, b); h[0].feature("council").state(c.state())

func test_council_view() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var table = h[4]; var f = w.feature("council"); var part: Council = s.parts.council
	part.still = true; s.rep = [-30.0, -30.0, -30.0, -30.0]; w.st.rep = s.rep.duplicate(); ok(not f.waiting() and not f.card.visible, "no council")
	council_(h); await frames(3); ok(f.waiting() and f.card.visible and f._vote.text == "You have not voted" and (f._time.text == "15:00" or f._time.text.begins_with("14:5")), "the card: %s %s" % [f._vote.text, f._time.text])
	open_(h, "talents", 2, "", 500); await frames(3); ok(not f.card.visible and h[3].card.visible, "a demand comes first")
	f.command("audience"); ok(w.hud.win == null, "its key too"); h[2].matter = {}; h[3].state({}); await frames(3)
	f.command("audience"); await frames(3)
	ok(w.hud.tab == "parley" and table.meeting and not table._ui.has("give") and button_(table, "council_0") != null and words_(w).contains("The council of the houses") and words_(w).contains("Machines work 10% faster") and words_(w).contains("thinks ill of you"), "the sheet: %s" % words_(w))
	ok(f._ui.count.text == "0 to 4" and not button_(table, "sway0").visible, "all against, and nothing to call in: %s" % f._ui.count.text)
	s.parts.envoys.owed[0] = 1; w.feature("envoys").state(s.parts.envoys.state()); f.step(0.1); await frames(2); ok(button_(table, "sway0").is_visible_in_tree(), "a debt")
	button_(table, "council_0").pressed.emit(); await frames(3); ok(part.open.crew == 0 and f.open.crew == 0 and f._ui.count.text == "1 to 4" and words_(w).contains("Your vote: Busy mills"), "voted: %s %s" % [part.open, f._ui.count.text])
	button_(table, "sway0").pressed.emit(); await frames(3); ok(part.open.bought == [0] and f._ui.count.text == "2 to 3" and words_(w).contains("you called in a debt") and not button_(table, "sway0").visible, "bought: %s %s" % [part.open, f._ui.count.text])
	f.command("audience"); await frames(3); ok(w.hud.win == null, "the key closes it")
	table.open_on(1); await frames(3); ok(table._ui.has("give") and button_(table, "council").visible, "the great houses as ever, with a way to the council")
	button_(table, "council").pressed.emit(); await frames(3); button_(table, "council_back").pressed.emit(); await frames(3); ok(not table.meeting and table._ui.has("give"), "there and back")
	button_(table, "council").pressed.emit(); await frames(3); part.open.left = 1.0; part.still = false; part.second(); f.state(part.state()); await frames(3)
	ok(not f.waiting() and not f.card.visible and table._ui.has("give") and not button_(table, "council").visible and f.ruling() == "From the council: The market pays 15% less", "over: %s" % f.ruling())
	w.hud.close(); leave_(w)

func test_council_view_guess() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var f = w.feature("council"); var part: Council = s.parts.council
	council_(h); s.parts.flood.phase = 1; f.vote(1); ok(f.open.crew == 1 and part.open.crew == -1, "shown at once, though the host does not take it")
	s.parts.flood.phase = 0; f.state(part.state()); ok(f.open.crew == 1, "believed for a moment"); f.step(f.SURE + 0.1); f.state(part.state()); ok(f.open.crew == -1, "then it is gone")
	leave_(w)
func test_crowns_view() -> void:
	var h: Array = await house_(); var w: World = h[0]; var s: Sim = h[1]; var table = h[4]; var f = w.feature("crowns"); var war: War = s.parts.war
	s.parts.crowns.take({}); f.state({}); s.rep[1] = 0.0; w.st.rep[1] = 0.0; table.open_on(1); await frames(3)
	button_(table, "crowns").pressed.emit(); await frames(3)
	ok(words_(w).contains("Won by the sword") and words_(w).contains("Won by gold") and words_(w).contains("Won by peace") and words_(w).contains("0 of 3 sworn") and words_(w).contains("0 of 4 owe you") and button_(table, "trial").disabled and words_(w).contains("They agree as your ally"), "the sheet: %s" % words_(w))
	s.raid_t = 0.0; s.parts.keep.tick(0.1); w.feature("keep").state(s.parts.keep.state()); s.rep[1] = Data.TRIAL.favour; w.st.rep[1] = Data.TRIAL.favour; f.step(0.1); await frames(2)
	var b := button_(table, "trial"); ok(not b.disabled, "an ally may be asked: %s" % words_(w))
	b.pressed.emit(); await frames(3); w.feature("war").state(war.state()); f.step(0.1); await frames(2)
	ok(war.tried(1) and b.disabled and words_(w).contains("Their captain waits in his keep for"), "agreed at once: %s %s" % [war.trial, words_(w)])
	button_(table, "crowns_back").pressed.emit(); await frames(3); ok(button_(table, "trial") == null and button_(table, "fealty") != null, "back to the table")
	war.trial = {}; w.feature("war").trial = []
