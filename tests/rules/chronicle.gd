extends "res://tests/rules_spec.gd"
## Names, the chronicle, what is told and what is counted.

## A hidden deed is told by the player's own machine: none but the hidden ones are believed.
func test_hidden_deeds() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var got := []; s.emit = func(m, d, to = 0): if m == "ach": got.append([d, to])
	s.request(1, "egg", ["egg_duck"]); ok(got == [["egg_duck", 1]], "a hidden one: %s" % [got]); got.clear()
	for no in ["catapult", "egg_none", ""]: s.request(1, "egg", [no])
	ok(got.is_empty(), "nothing else: %s" % [got])
## Looks, beds, votes and messages all go by name, so no two people in a crew have the same.
func test_names() -> void:
	var s := sim(); var count := func(peer: int, called: String) -> String: return s.join(peer, called).name
	ok(count.call(1, "Asher") == "Asher" and count.call(2, "Asher") == "Asher 2" and count.call(3, " aSHER ") == "aSHER 3", "the second and the third, however they write it"); ok(s.views.slow_state().players.map(func(q): return q[1]) == ["Asher", "Asher 2", "aSHER 3"], "everybody hears it that way")
	s.leave(2); ok(count.call(4, "ASHER") == "ASHER 2", "whoever left frees their name"); ok(count.call(5, "asher 2") == "asher 2 2", "a number of one's own is part of the name"); ok(count.call(6, "") == "Worker" and count.call(7, " ") == "Worker 2", "nor the nameless")
	s = sim(); var long := "Nebuchadnezzar of Babylon"; var a: String = count.call(1, long); var b: String = count.call(2, long); ok(a == "Nebuchadnezzar of Ba" and b == "Nebuchadnezzar of 2" and count.call(3, b) == "Nebuchadnezzar of 3", "never longer than 20: %s, %s" % [a, b]); for i in 9: s.join(10 + i, long)
	var seen := {}; for p: Sim.P in s.players.values(): seen[p.name.to_lower()] = true; ok(p.name.length() <= 20, p.name)
	ok(seen.size() == s.players.size(), "ten and more too: %s" % [seen.keys()]); s = sim(); for i in [1, 2]: s.join(i, "Asher"); s.request(i, "look", [Look.any(i)])
	ok(s.players[2].name == "Asher 2" and s.views.welcome(1).looks == {1: Look.any(1), 2: Look.any(2)} and Look.any(1) != Look.any(2), "each Asher has their own look"); s = sim(); s.join(1, "Asher"); ok(count.call(1, "Asher") == "Asher", "nobody stands in their own way")
## Who comes back is known by the id of their machine, and has the name again that their gear and bed go by. Also when their old self still stands there.
func test_folk() -> void:
	var s := sim(); s.gear = {}; var A := "00000000000000aa"; var B := "00000000000000bb"; var ka := s.roster.folk_key(A); var kb := s.roster.folk_key(B); var t := Probe_.new(); s.add_part("probe", t); var told := []; s.emit = func(m, entry, to = 0): told.append([m, entry, to])
	var count := func(peer: int, called: String, id: Variant = "") -> String: return s.join(peer, called, id).name
	ok(count.call(2, "Asher", A) == "Asher" and count.call(3, "Asher", B) == "Asher 2", "two of them"); s.gear["Asher"] = ["shield"]; s.gear["Asher 2"] = ["hooks"]; s.leave(2); s.leave(3)
	ok(count.call(4, "Asher", B) == "Asher 2" and s.economy.has_gear(s.players[4], "hooks") and not s.economy.has_gear(s.players[4], "shield"), "the second one stays the second, also alone"); ok(count.call(5, "asher", A) == "Asher" and s.economy.has_gear(s.players[5], "shield"), "and the first the first")
	# a crash: the old connection has not been given up yet
	s.players[5].pack = {plate = 7}; var had: int = s.storage.get("plate", 0); var b := s.fac.add("bed", Vector2i(20, 20), 0); s.beds["Asher"] = b.id; t.gone.clear()
	ok(count.call(6, "Asher", A) == "Asher" and not s.players.has(5) and s.players.size() == 2, "they take their own place"); ok(t.gone == ["Asher"] and s.storage.get("plate", 0) == had + 7, "the old one left as anybody does"); ok(s.players[6].p2().distance_to(b.center()) < 0.1 and s.economy.has_gear(s.players[6], "shield"), "in their own bed, with their gear")
	var high: float = s.terrain.height(b.center().x, b.center().y) + 0.7; ok(absf(s.players[6].pos.y - high) < 0.01, "a bed whose floor is broken stands on the ground: %s" % s.players[6].pos); s.players[6].pos = Vector3.ZERO; s.players[6].dead = 0.01; s.tick(); ok(s.players[6].dead == 0.0 and absf(s.players[6].pos.y - high) < 0.01, "and so for who wakes up there: %s" % s.players[6].pos)
	# nothing is kept for who is away, and who lost their name for a day has it again later
	s.leave(6); ok(count.call(7, "Asher") == "Asher" and s.economy.has_gear(s.players[7], "shield"), "from a new machine by name, as always"); ok(count.call(8, "Asher", A) == "Asher 3", "taken: a number"); s.leave(7); s.leave(8); ok(count.call(9, "Asher", A) == "Asher", "free again"); s.leave(9)
	ok(count.call(9, "Boaz", A) == "Boaz", "who asks for another name gets it"); s.leave(9); ok(count.call(9, "Boaz", A) == "Boaz", "and keeps it"); s.leave(9)
	# the id comes from outside
	var size := s.folk.size(); for x in [null, 5, 1.5, [], {}, "", "abc", A + "0", A.left(15), "g".repeat(16), "+" + A.left(15), "a".repeat(100000), A.to_utf8_buffer(), &"00000000000000aa"]: s.join(20, "Odd", x); s.join(21, "Odd", x); ok(s.players.has(20) and s.players[20].id == "" and s.players[21].name == "Odd 2" and s.folk.size() == size, "no id: %s" % str(x).left(20)); s.leave(20); s.leave(21)
	# nobody else hears of it
	count.call(10, "Cain", A); for x in [told, s.views.slow_state(), s.views.welcome(10), s.views.player_snapshot(), s.views.me(10), s.views.ent_snapshot()]: ok(not [A, B, ka, kb, s.salt].any(func(k): return str(x).contains(k)), "it is not told")
	ok(s.folk.has(ka) and ka.length() == 16 and not str(s.to_save()).contains(A), "nor is it in the save, only what is made from it")
	# two saves do not show that the same person played in both, not even two worlds from one seed
	var other := sim(); other.join(1, "Abel", A); ok(other.terrain.nat != null and other.folk.size() == 1 and not other.folk.has(ka) and other.roster.folk_key(A) != ka and s.roster.folk_key(A) == ka, "every world calls them something else")
	var again := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(again.salt == s.salt and again.roster.folk_key(A) == ka, "the same in its save"); for x in ["", "zz", 5, null]: var odd: Dictionary = s.to_save().duplicate(true); odd.salt = x; var o := Sim.from_save(odd); ok(SimRoster.hex_id(o.salt) != "" and o.salt != s.salt and o.folk == {}, "a world without its word gets one, and knows nobody: %s" % x)
	# saved, and bounded
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var u := Sim.from_save(d.duplicate(true)); ok(u.folk == s.folk and u.join(1, "Asher", B).name == "Asher 2", "saved"); d.erase("folk"); ok(SimSaveCheck.sound(d) and Sim.from_save(d.duplicate(true)).folk == {}, "an older save")
	for x in [5, [1], {ka: 5, kb: ["x"], 7: ["a", "b"], "zz": ["a", "b"]}, {ka: ["a", 5], kb: [1, "b"]}]: d.folk = x; ok(SimSaveCheck.sound(d) and Sim.from_save(d.duplicate(true)).folk == {}, "strange: %s" % [x])
	d.folk = {ka: ["Asher", "Asher 2"], kb: 5}; ok(Sim.from_save(d.duplicate(true)).folk == {ka: ["Asher", "Asher 2"]}, "what is right of it stays")
	s.leave(4); for i in 100: s.join(100, "P%d" % i, "%016x" % (4096 + i)); s.leave(100)
	ok(s.folk.size() == 64 and s.folk.has(ka) and not s.folk.has(kb) and s.folk.has(s.roster.folk_key("%016x" % 4195)) and not s.folk.has(s.roster.folk_key("%016x" % 4096)), "at most 64, the oldest who is away goes first: %d" % s.folk.size())
## Who comes back from the same machine under another name takes what is theirs along, see `Sim.roster.rename`.
const NAMED_A := "00000000000000aa"
const NAMED_B := "00000000000000bb"
## Comes, and goes again at once: who is away is renamed by no one.
func drop_by_(s: Sim, called: String, id: String) -> void: s.join(9, called, id); s.leave(9)
## Everything that is stored by a player's name, or as near to it as can be had without playing for hours.
func wear_names_(s: Sim, called: String) -> void:
	var p: Sim.P = s.players.values().filter(func(q: Sim.P): return q.name == called)[0]; var b := s.fac.add("bed", Vector2i(20, 20), 0); var tower := s.fac.add("barracks", Vector2i(30, 30), 0)
	s.gear[called] = ["shield"]; s.beds[called] = b.id; s.parts.arms.equip(p, "gideon", 4); s.parts.arms.gift(p, "coal")
	s.parts.beasts.tame[called] = "fox"; s.parts.beasts._found[called] = 12.0; s.parts.beasts._shuns[called] = true
	s.parts.watchmen.with[called] = tower.id; s.parts.brood.folk[called] = "Coil"; s.parts.brood.again[called] = 500.0; s.parts.brood.owner[77] = called
	s.parts.bearer.sash[called] = [1, s.day() + 2]; s.parts.games.wreaths[called] = s.day() + 2; s.parts.games.best[called] = 61.5; s.parts.multitude.love[called] = 5.0
	s.parts.tent.sleepers.append(called); s.parts.tent.untold[called] = Vector2(3, 4); s.parts.farm.fed[called] = 900.0; s.parts.angels.have = [Keeps.IDS[0]]; s.parts.angels.chosen = Keeps.IDS[0]; s.parts.angels.who = called
	s.parts.serpent.act = "lay"; s.parts.serpent.fought[called] = true; s.parts.scapegoat.goat = called; s.parts.scapegoat._id = p.id; s.parts.scapegoat.time_left = 900.0
	s.parts.plagues.now = {kind = "blood", on = false, t = 30.0, wood = {called: 2}, deeds = {called: 3}, fourth = called, cloud = {}, driven = 0, blows = 0, out = {}, springs = [], cut = {}}
	s.parts.keep._fill(); s.parts.keep.list[0].stood = true; s.parts.keep.list[0].trophy = called; s.parts.keep.list[0].striker = called; s.parts.wonders.on["cloud"] = {t = 60.0, who = called, at = Vector2.ZERO}
	s.parts.plans.list.append({id = 1, name = "x", by = called, at = Vector2i.ZERO, size = Vector2i.ONE, rows = [], left = PackedInt32Array(), had = 1, first = "", hold = false})
	s.parts.flood.phase = Flood.RAIN; s.parts.flood.rows = [{part = "fruit", kind = "gift", id = "x", name = "x", icon = "x", data = null, who = called}]
	s.parts.tablets.last[called] = {ids = [], until = 1e9, price = {}, paid = {}}
	s.goals = [["tech", Data.TECHS.keys()[0], called]]
## Where a word stands in what is saved, as a key or by itself.
static func found_(x: Variant, word: String, at := "") -> Array:
	var l := []
	if x is Dictionary:
		for k in x: var to := "%s.%s" % [at, k]; l.append_array(([to] if str(k) == word else []) + found_(x[k], word, to))
	elif x is Array:
		for i in x.size(): l.append_array(found_(x[i], word, "%s.%d" % [at, i]))
	elif (x is String or x is StringName) and x == word: l.append(at)
	return l
func test_new_name() -> void:
	var s := sim(); s.gear = {}; s.raid_t = 1e9; var ka := s.roster.folk_key(NAMED_A); s.join(1, "Ada", NAMED_A); wear_names_(s, "Ada"); s.leave(1)
	var before: Dictionary = s.parts.arms.row("Ada"); var p := s.join(1, "Bea", NAMED_A)
	ok(p.name == "Bea" and s.roster.known_as(ka) == ["Bea", "Bea"] and s.roster.known_as("nobody") == [], "the new name")
	ok(s.gear == {Bea = ["shield"]} and s.economy.has_gear(p, "shield") and s.beds.keys() == ["Bea"] and s.goals[0][2] == "Bea", "gear, bed and goal: %s %s %s" % [s.gear, s.beds, s.goals])
	ok(s.parts.arms.row("Bea") == before and not s.parts.arms.rows.has("Ada"), "weapons: %s" % [s.parts.arms.rows])
	ok(s.parts.beasts.tame == {Bea = "fox"} and s.parts.beasts._found == {Bea = 12.0} and s.parts.beasts.mine.has(1), "their fox is with them at once")
	ok(s.parts.watchmen.with.keys() == ["Bea"] and s.parts.brood.folk == {Bea = "Coil"} and s.parts.brood.owner[77] == "Bea", "watchmen and serpent")
	ok(s.parts.scapegoat._is(p) and s.parts.angels.who == "Bea" and s.parts.wonders.on.cloud.who == "Bea" and s.parts.keep.list[0].trophy == "Bea", "horns, angel, cloud and trophy")
	ok(s.parts.tablets.last.keys() == ["Bea"] and s.parts.tent.sleepers == ["Bea"] and s.parts.farm.fed.keys() == ["Bea"] and s.parts.serpent.fought.keys() == ["Bea"] and s.parts.plagues.now.wood == {Bea = 2}, "and the rest")
	# no key and no word of a later save may still say the old name. What does only tells who did something, and is listed here with why
	var history := ["chronicles"]   # the chronicle, and who ever came: what has happened has happened
	var d := s.to_save(); for k: String in history: d.parts.erase(k)
	ok(found_(d, "Ada") == [], "nothing is left under the old name. A new part that stores by name needs `renamed`: %s" % [found_(d, "Ada")])
	ok(found_(d, "Bea").size() > 25, "and all of it is saved: %d" % found_(d, "Bea").size())
	# back and forth, saved and opened in between
	s.leave(1); s = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); p = s.join(1, "Ada", NAMED_A)
	ok(p.name == "Ada" and s.gear == {Ada = ["shield"]} and s.parts.arms.row("Ada") == before and s.parts.beasts.tame == {Ada = "fox"} and s.beds.keys() == ["Ada"] and s.parts.brood.folk == {Ada = "Coil"} and s.parts.watchmen.with.keys() == ["Ada"], "all of it back: %s %s" % [s.gear, s.parts.beasts.tame])
## Another goes by the old name, or by the new one.
func test_new_name_shared() -> void:
	for here: bool in [false, true]:   # the other one is another machine that is away, or one without an id that is here now
		var game := sim(); game.gear = {}; game.raid_t = 1e9; game.join(1, "Ada", NAMED_A); wear_names_(game, "Ada"); game.leave(1)
		if here: game.join(2, "Ada")
		else: game.folk[game.roster.folk_key(NAMED_B)] = ["Ada", "Ada"]
		var p := game.join(1, "Bea", NAMED_A)
		ok(game.gear == {Ada = ["shield"], Bea = ["shield"]} and game.parts.arms.row("Bea") == game.parts.arms.row("Ada") and game.parts.arms.tier("Bea", "gideon") == 4, "gear and weapons are copied: %s" % [game.gear])
		ok(game.beds.keys() == ["Ada"] and game.parts.beasts.tame == {Ada = "fox"} and game.parts.watchmen.with.keys() == ["Ada"] and game.parts.games.best == {Ada = 61.5} and game.goals[0][2] == "Ada" and p.name == "Bea", "all else stays with the old name")
		ok(game.parts.scapegoat._is(p), "but the horns are on the machine")
	# somebody of the new name was here
	var s := sim(); s.gear = {}; s.raid_t = 1e9; s.join(1, "Bea"); wear_names_(s, "Bea"); var q: Sim.P = s.players[1]
	s.gear.Bea = ["hooks"]; s.parts.arms.equip(q, "gideon", 2); s.parts.arms.equip(q, "abishai", 3); s.parts.arms.gift(q, "step"); s.parts.beasts.tame.Bea = "lion"; s.parts.games.best.Bea = 40.0; s.parts.games.wreaths.Bea = s.day() + 1; s.parts.multitude.love.Bea = 9.0
	var bed: int = s.beds.Bea; s.leave(1); s.join(1, "Ada", NAMED_A); wear_names_(s, "Ada"); s.leave(1); s.join(1, "Bea", NAMED_A); var r: Dictionary = s.parts.arms.row("Bea")
	ok(s.gear == {Bea = ["hooks", "shield"]}, "both: %s" % [s.gear]); ok(r.own.gideon[0] == 4 and r.own.abishai[0] == 3 and "coal" in r.have and "step" in r.have and not s.parts.arms.rows.has("Ada"), "the better tier of each: %s" % [r])
	ok(s.parts.games.best == {Bea = 40.0} and s.parts.games.wreaths == {Bea = s.day() + 2} and s.parts.multitude.love == {Bea = 9.0}, "the better of two counts")
	ok(s.parts.beasts.tame == {Bea = "lion", Ada = "fox"} and s.beds.Bea == bed and s.beds.has("Ada"), "of what one has one of, the other stays: %s %s" % [s.parts.beasts.tame, s.beds])
## Who is not renamed.
func test_new_name_not() -> void:
	var s := sim(); s.gear = {}; s.raid_t = 1e9; var ka := s.roster.folk_key(NAMED_A); s.join(1, "Ada", NAMED_A); s.gear.Ada = ["shield"]; s.leave(1)
	# only a number for a day: the asked name is the same
	s.join(2, "Ada"); var p := s.join(1, "Ada", NAMED_A); ok(p.name == "Ada 2" and s.gear == {Ada = ["shield"]} and s.roster.known_as(ka) == ["Ada", "Ada"], "taken today: %s" % [s.gear]); s.leave(1); s.leave(2)
	p = s.join(1, "ADA", NAMED_A); ok(p.name == "Ada" and s.economy.has_gear(p, "shield") and s.gear == {Ada = ["shield"]}, "other letters, the same name: %s" % p.name); s.leave(1)
	# the same name from another machine, and another machine under another name
	p = s.join(1, "Ada", NAMED_B); ok(s.economy.has_gear(p, "shield"), "by name, as ever"); s.leave(1); drop_by_(s, "Cid", NAMED_B)
	ok(s.gear == {Ada = ["shield"], Cid = ["shield"]}, "shared with the first machine, so copied: %s" % [s.gear])
	# who was numbered for good, and changes their name
	s = sim(); s.gear = {}; s.raid_t = 1e9; s.join(1, "Ada", NAMED_A); s.join(2, "Ada", NAMED_B); s.gear["Ada 2"] = ["hooks"]; s.gear.Ada = ["shield"]; s.leave(2); drop_by_(s, "Dan", NAMED_B)
	ok(s.gear == {Ada = ["shield"], Dan = ["hooks"]}, "the second's goes along: %s" % [s.gear]); s.join(2, "Eve"); drop_by_(s, "Eve", NAMED_B)
	ok(s.gear == {"Ada": ["shield"], "Eve 2": ["hooks"]} and s.roster.known_as(s.roster.folk_key(NAMED_B)) == ["Eve", "Eve 2"], "to the numbered name, if that is theirs now: %s" % [s.gear])
	# "*" is everybody's
	s = sim(); s.gear = {"*": ["hooks"]}; drop_by_(s, "*", NAMED_A); drop_by_(s, "Ada", NAMED_A); ok(s.gear == {"*": ["hooks"]}, "nobody takes what is everybody's")
	# whoever is still aboard: nothing is touched until they come as anybody does
	s = sim(); s.gear = {}; s.raid_t = 1e9; s.join(1, "Ada", NAMED_A); s.gear.Ada = ["shield"]; var o := Sim.from_save(bytes_to_var(var_to_bytes(s.saving.to_pass([1]))))
	o.join(1, "Bea", NAMED_A); ok(o.gear == {Ada = ["shield"]}, "aboard: %s" % [o.gear]); o.leave(1); o.join(1, "Bea", NAMED_A); ok(o.gear == {Bea = ["shield"]}, "the next time: %s" % [o.gear])
## Every happening is told once, with who did it.
func test_happenings() -> void:
	var s := sim(); var t := Probe_.new(); s.add_part("probe", t); s.raid_t = 1e9; s.credits = 1e9; var p := s.join(1, "A"); p.pos = s.terrain.at(Vector2(24, 24)); var told := func(what: String) -> Array: return t.told.filter(func(line_): return line_[0] == what).map(func(line_): return line_.slice(1))
	ok(told.call("joined") == [["A", []]], "joined")
	s.request(1, "build", ["room", Vector2i(16, 16), 0]); ok(s.fac.has_room() and told.call("built") == [["A", ["room"]]], "a room is one thing, not thirty: %s" % [told.call("built")])
	s.request(1, "build", ["belt1", Vector2i(12, 12), 0]); s.request(1, "build", ["belt1", Vector2i(12, 12), 1]); ok(told.call("built").size() == 2, "turning a belt builds nothing"); s.request(1, "remove", [s.fac.at(Vector2i(12, 12)).id]); ok(told.call("removed") == [["A", ["belt1"]]] and told.call("lost").is_empty(), "removed")
	s.construction.hurt(s.fac.add("turret", Vector2i(8, 12), 0), 1e9); ok(told.call("lost") == [["", ["turret"]]], "lost")
	s.techs.erase("harvester"); s.fac.add("study", Vector2i(12, 8), 0); s.level = 20; s.request(1, "research", ["harvester"]); s.request(1, "research", ["harvester"]); ok(told.call("research") == [["A", ["harvester"]]], "research"); s.level = 0
	s.fac.add("mast", Vector2i(8, 8), 0); var had := s.credits; s.request(1, "sell", ["plate", 5]); s.request(1, "sell", ["plate", 0]); var sold: Array = told.call("sold"); ok(sold.size() == 1 and sold[0][0] == "A" and is_equal_approx(sold[0][1][0], s.credits - had), "sold: %s" % [sold])
	s.spice.nat.extracted = s.spice.reserve * (Data.PROPHECIES[2].pct + 0.0001); s.progress.second(); ok(told.call("rank") == [["", [1]], ["", [2]]], "every rank: %s" % [told.call("rank")])
	s.start_raid(2); s.start_raid(1); s._end_raid(true); s._end_raid(true); s.start_raid(0); s._end_raid(false); ok(told.call("raid") == [["", [2]], ["", [0]]] and told.call("raid_won") == [["", []]] and told.call("raid_lost") == [["", []]], "raids")
	s.harm.take_hit(p, 10.0, Vector2.ZERO, true, "parry"); ok(told.call("parry") == [["A", []]], "parry")
	s.harm.kill_player(p); ok(told.call("fell") == [["A", []]] and told.call("rose").is_empty(), "fell"); run(s, 9.0); ok(told.call("rose") == [["A", []]], "rose")
	var at := Data.erg_center(0); p.pos = s.terrain.at(at); var w := s.spawn("worm", at + Vector2(3, 0)); w.state = "circle"; w.maxhp = 5000.0; w.hp = 5000.0; w.sub = "brood"; s.request(1, "mount", []); ok(p.worm == w.id and told.call("worm_ridden") == [["A", []]], "ridden"); s.request(1, "dismount", [])
	w.sub = ""; w.state = "circle"; s.request(1, "attack", [true, 0.0]); ok(w.hp < 5000.0, "struck"); s.fight.hurt_worm(w, 1e9); var v := s.spawn("worm", at); v.maxhp = 1.0; s.fight.hurt_worm(v, 9.0); ok(told.call("worm_slain") == [["A", []], ["", []]], "put to flight, by the last who struck it or by nobody: %s" % [told.call("worm_slain")])
	var g := s.spawn("harvester", at, "leviathan"); g.maxhp = 1.0; g.hp = 0.1; var h := s.spawn("harvester", at); h.maxhp = 1.0; h.hp = 1.0; s.jaws.bite(s.spawn("worm", at, "old")); ok(not s.ents.has(h.id) and told.call("giant_lost") == [["", ["leviathan"]]], "a giant lost, a common harvester is not one")
## Days are counted from the first, and a world from before they were gets its count from its age.
func test_days() -> void:
	var s := Sim.new(3); s.raid_t = 1e9; ok(s.days == 0 and s.day() == 1, "a new world is in its first day"); s.clock = 0.9999; run(s, 1.0); ok(s.day() == 2 and s.clock < 0.01, "midnight brings the second"); run(s, 1.0); ok(s.day() == 2, "once")
	s.days = 41; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(Sim.from_save(d).day() == 42, "kept"); d.erase("days"); d.time = 8208.0; d.clock = 0.0; var o := Sim.from_save(d); ok(o.days == 6 and o.day() == 7, "an old world: %d" % o.days)
	d.time = 0.0; d.clock = 0.9; ok(Sim.from_save(d).days == 0, "never before the first")
	s = sim(); s.raid_t = 1e9; var t := Probe_.new(); s.add_part("probe", t); s.join(1, "A"); s.join(2, "B"); var told := func(what: String) -> Array: return t.told.filter(func(h): return h[0] == what).map(func(h): return h.slice(1))
	var at := Data.erg_center(0); for by in [1, 0]: var h := s.spawn("harvester", at); h.maxhp = 1.0; h.hp = 1.0; h.driver = by; s.jaws.bite(s.spawn("worm", at)); ok(not s.ents.has(h.id), "eaten")
	ok(told.call("eaten") == [["A", [""]], ["", [""]]] and told.call("giant_lost").is_empty(), "with who drove it: %s" % [told.call("eaten")])
	var b := s.fac.add("thumper", Vector2i(12, 12), 0); s.request(2, "thump", [b.id]); s.request(2, "thump", [99999]); ok(told.call("horn") == [["B", []]], "who sounded the horn: %s" % [told.call("horn")])
func test_verses() -> void:
	ok(Verses.ordinal(1) == "first" and Verses.ordinal(9) == "ninth" and Verses.ordinal(12) == "twelfth" and Verses.ordinal(20) == "twentieth" and Verses.ordinal(21) == "twenty-first" and Verses.ordinal(40) == "fortieth" and Verses.ordinal(99) == "ninety-ninth", "ordinals"); ok([100, 101, 102, 103, 111, 112, 113, 122].map(Verses.ordinal) == ["100th", "101st", "102nd", "103rd", "111th", "112th", "113th", "122nd"], "and large ones: %s" % [[100, 101, 102, 103, 111, 112, 113, 122].map(Verses.ordinal)])
	ok(Verses.count(1) == "one" and Verses.count(12) == "twelve" and Verses.count(13) == "13", "counts"); ok(Verses.clean("") == "a certain labourer" and Verses.clean(" \n\t") == "a certain labourer" and Verses.clean("Da\nna\u0007") == "Dana" and Verses.clean("A".repeat(24)) == "A".repeat(24) and Verses.clean("A".repeat(40)) == "A".repeat(24) + "…", "names")
	ok(Verses.fill("{who} and {what}, {none}{", {who = "{what}", what = "{who}"}) == "{what} and {who}, {", "nothing in a name is filled in again"); ok(Verses.ROWS.size() >= 30, "%d rows" % Verses.ROWS.size())
	var about := {season = ["winter"], built = ["smelter"], removed = ["belt1"], lost = ["turret"], rank = [3], research = ["harvester"], raid = [2], raid_won = [2], raid_lost = [2], sold = [1234.5], giant_lost = ["leviathan"], ate = ["dominion", "dust"], plague = ["frogs"], commanded = ["thou shalt not make glass"], sample = ["canned"], temple = [3], anointed = ["sword"], famine = ["wire", "gear"]}
	var thing := {season = "winter", commanded = "Thou shalt not make glass", built = "the refiner's fire", removed = "the stream", lost = "the watching eye", rank = "Tiller", research = "Manna harvester", raid = "the men of the House of Pison", raid_won = "the men of the House of Pison", raid_lost = "the men of the House of Pison", sold = "1,235 talents", giant_lost = "the leviathan", ate = "dust", plague = "frogs", sample = "pots of manna", temple = "the molten sea", anointed = "the flaming sword"}
	for k in thing: ok(Verses.what(k, about[k]) == thing[k], "%s: %s" % [k, Verses.what(k, about[k])])
	for q in [["seller", "the Tower of Babel"], ["statue", "the Colossus of the Messiah"], ["repair", "the balm of Gilead"], ["garage", "the ark"], ["room", "a whole room"]]: ok(Verses.what("built", [q[0]]) == q[1], Verses.what("built", [q[0]]))
	for q in [[0.2, "not one whole talent"], [1.0, "one talent"], [1.4, "one talent"], [2.0, "2 talents"]]: ok(Verses.what("sold", [q[0]]) == q[1], Verses.what("sold", [q[0]]))
	for k in Verses.ROWS: ok(Verses.what(k, []) != "" and Verses.what(k, [77]) != "" and Verses.what(k, [{}]) != "", "%s about nonsense" % k)
	for k: String in Verses.ROWS:
		var l: Array = Verses.ROWS[k][1]; ok(l.size() >= 3, k + " has three wordings")
		for t: String in l:
			for called: String in ["", "A".repeat(40), "{who}", "[b]x{n}", "Dana"]:
				var other: bool = t.contains("{other}"); var row := Verses.fill(t, Verses.words(k, called, about.get(k, [called]), 3, 9)); var as_ := Verses.clean(called); var uses := t.count("{who}") + t.count("{other}")
				if row == "" or row[0] != row[0].to_upper() or row[0] == row[0].to_lower() or row.count("{") > as_.count("{") * uses or row.count(as_) != uses or other and k in about: ok(false, "%s with %s: %s" % [k, called, row])
			var plain := t; for q in ["who", "what", "other", "n", "day"]: plain = plain.replace("{%s}" % q, "")
			ok(not plain.contains("{") and not plain.contains("}") and not plain.contains("*"), "nothing unknown to fill in: " + t); ok(RegEx.create_from_string("(?i)\\b(spice|sand|worms?|thumper|thopter|shield|solaris|desert|dunes?)\\b").search(plain) == null, "no old word: " + t)
	var r := RandomNumberGenerator.new(); for i in 40: r.seed = i; ok(not Verses.say("built", "A", ["belt1"], 1, 1, r).contains("one works"), "one is not counted"); if fails: break
	ok(Verses.say("nothing", "", [], 0, 1, r) == "And the evening and the morning were the first day." and Verses.nothing(12) == "And the evening and the morning were the twelfth day.", "nothing"); for k in Verses.GREAT: ok(Verses.ROWS.has(k) and Verses.ROWS[k][1].all(func(t): return not t.contains("{n}")), k + " reads the same at once and at dusk")
	# letters nobody sees turn the line around for everybody
	ok(Verses.clean("\u202EDana\u2066") == "Dana" and Verses.clean("Da\u200Bna\uFEFF") == "Dana" and Verses.clean("\u202E\u200B") == "a certain labourer" and Verses.fit("ate", "\u202E\u2069", ["dominion", "dust"], 1).all(func(t): return not t.contains("{who}")), "a name without what turns the line around"); ok(Pattern.clean("\u202E[b]a\u200B") == "ba" and Verses.clean("[b]") == "[b]", "one rule for both, but a name keeps its brackets")
	var odd := sim(); odd.join(1, "\u202EDana"); ok(odd.players[1].name == "\u202EDana", "who they are is left alone")
	# whatever the rules tell is in the book, or kept out of it on purpose
	var seen := {}; var re := RegEx.create_from_string("happen\\(\"(\\w+)\"(?: if [^,)]+ else \"(\\w+)\")?"); var dirs := ["res://scripts/sim"]
	while dirs:
		var dir: String = dirs.pop_back(); for q in DirAccess.get_directories_at(dir): dirs.append(dir + "/" + q)
		for f in DirAccess.get_files_at(dir): if f.ends_with(".gd"): for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + f)): for g in [1, 2]: if m.get_string(g) != "": seen[m.get_string(g)] = f
	ok(seen.size() >= 20 and seen.has("raid_lost") and seen.has("ate"), "%d happenings found" % seen.size()); for k in seen: ok(Verses.ROWS.has(k) or k in Verses.QUIET, "%s (%s) needs a row in Verses.ROWS or a place in QUIET" % [k, seen[k]])

func test_wordings() -> void:
	var about := {season = Data.SEASONS.rows.keys().map(func(k): return [k]), rank = range(Data.PROPHECIES.size()).map(func(i): return [i]), research = Data.TECHS.keys().map(func(k): return [k]), sold = [[0.2], [1.0], [1.4], [2.0], [999.6], [1234567.0]], giant_lost = Data.GIANTS.keys().map(func(k): return [k]), ate = Data.FRUIT.curses.keys().map(func(k): return ["dominion", k]), plague = [["frogs"], ["locusts"], ["thick darkness"], ["darkness"], ["blood"]], sample = Data.ITEMS.keys().map(func(k): return [k]), temple = range(1, 8).map(func(i): return [i]), commanded = laws_().map(func(r): return [Law.act_says(r)]), famine = Verses.DREAMS.keys().map(func(k): return [k])}
	for k in ["built", "removed", "lost"]: about[k] = Data.BUILDINGS.keys().map(func(b): return [b])
	for k in ["raid", "raid_won", "raid_lost", "party", "party_won", "robbed", "stronghold", "retaken"]: about[k] = range(Data.HOUSES.size()).map(func(i): return [i]) + [[]]
	var bad := RegEx.create_from_string("[{}]|  | [,.;:!?]|\\b(\\w+) \\1\\b|\\b(the|a|an) (the|a|an)\\b|\\b(1|one) (talents|times|works)\\b|certain labourer|\\b(babel|gilead|messiah|eden|pison|gihon|hiddekel|euphrates|colossus|tower of)\\b"); var end := RegEx.create_from_string("^[A-Z].*[.!?]$"); var all := 0
	for k: String in Verses.ROWS:
		for who: String in ["Dana", "", " \n"]: for count: int in [1, 2, 20]: for data: Array in about.get(k, [["Old Tom"], [""], []]):
			var l := Verses.fit(k, who, data, count); if l.is_empty(): ok(false, "%s has no wording for %s" % [k, [who, count, data]]); continue
			for t: String in l:
				all += 1; var row := Verses.fill(t, Verses.words(k, who, data, count, 21)); var m := bad.search(row); if m or not end.search(row): ok(false, "%s: \"%s\" in: %s" % [k, m.get_string() if m else "", row])
		# a thing may be one or many, with an article or without: nothing beside it may ask which
		if not k.begins_with("raid") and k != "giant_lost": for t: String in Verses.ROWS[k][1]: ok(RegEx.create_from_string("\\{what\\}[^.]*\\b(was|were|is|are|it|thereof)\\b|\\b(was|were|is|are|there was|a|the) \\{what\\}").search(t) == null, "one or many: " + t)
	ok(all > 5000, "%d lines" % all)
	for c in Data.FRUIT.curses: var called: String = Data.FRUIT.curses[c].name; ok(not Verses.what("ate", ["", c]).contains(called.left(1) + called.substr(1)), "small letters: " + called)
	var book := "\n".join(Verses.ROWS.values().map(func(q): return "\n".join(q[1])))
	for q in ["There was neither hammer nor axe nor any tool of iron heard in the house, while it was in building;", "Behold, the half was not told me:", "And they said unto {who}, What is this that thou hast done unto us?", "And the rain was upon the earth forty days and forty nights.", "How are the mighty fallen in the midst of the battle!", "Pride goeth before destruction, and an haughty spirit before a fall.", "Go thou to the sea, and cast an hook, and take up the fish that first cometh up; and when thou hast opened his mouth, thou shalt find a piece of money.", "that the race is not to the swift, nor the battle to the strong,", "To every thing there is a season, and a time to every purpose under the heaven:", "For a just man falleth seven times, and riseth up again:", "For in much wisdom is much grief: and he that increaseth knowledge increaseth sorrow.", "With the jawbone of an ass, heaps upon heaps,", "the driving is like the driving of Jehu the son of Nimshi; for he driveth furiously.", "behold, there appeared a chariot of fire, and horses of fire, and parted them both asunder;", "behold, the mountain was full of horses and chariots of fire", "As an eagle stirreth up her nest, fluttereth over her young, spreadeth abroad her wings, taketh them, beareth them on her wings:", "A golden bell and a pomegranate, a golden bell and a pomegranate, upon the hem of the robe round about", "lo, the smoke of the country went up as the smoke of a furnace.", "Remove not the ancient landmark, which thy fathers have set.", "It is naught, it is naught, saith the buyer: but when he is gone his way, then he boasteth.", "Go to, let us build us a city and a tower, whose top may reach unto heaven;", "As cold waters to a thirsty soul, so is good news from a far country.", "behold, a company of Ishmeelites came from Gilead with their camels bearing spicery and balm and myrrh", "put them in an earthen vessel, that they may continue many days", "I will give thee the treasures of darkness, and hidden riches of secret places", "Cursed be he that removeth his neighbour's landmark.", "Let there be no strife, I pray thee, between me and thee"]: ok(book.contains(q), "as it is written: " + q)
func test_chronicle() -> void:
	var make := func() -> Sim: var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.join(1, "Dana"); s.join(2, "Bo"); return s
	var busy := func(s: Sim) -> void:
		for i in 40: s.happen("built", "Bo", ["belt1"])
		for i in 3: s.happen("parry", "Dana")
		s.happen("rose", "Dana"); s.happen("who_knows", "Dana"); s.happen("fell", "Bo"); s.time += 1.0; s.happen("rank", "", [3]); s.happen("raid", "", [2]); s.happen("raid_won"); s.happen("worm_slain", "Dana")
	var kinds := func(list: Array) -> Array: return list.map(kind_of)
	var a: Sim = make.call(); var b: Sim = make.call(); var heard := []; a.emit = func(m, d, to = 0): if m in ["chronicle", "page"]: heard.append([m, d, to])
	var die := a.rng.state; busy.call(a); busy.call(b); ok(a.rng.state == die, "it never touches the dice of the world"); var pages: Array = heard.map(func(q): return q[1]); ok(heard.all(func(q): return q[0] == "page" and q[2] == 0) and pages.map(func(q): return q[0]) == ["rank", "raid_won", "worm_slain"] and pages.all(func(q): return q[2] == 1), "a page for every great moment: %s" % [pages]); heard.clear()
	dusk(a); dusk(b); var c: Chronicles = a.parts.chronicles; ok(c.days == b.parts.chronicles.days and c.days.size() == 1 and c.days[0][0] == 1, "the same world tells the same"); var l: Array = c.days[0][1]
	ok(kinds.call(l) == ["fell", "rank", "raid_won", "worm_slain"], "the four that weigh most, in order: %s" % [l]); ok(heard == [["chronicle", [1, l, 0], 0]], "read to everybody"); ok(pages.all(func(q): return q[1] in l), "what a page says is what is read")
	for day in [2, 3]: busy.call(a); dusk(a); ok(c.days[-1][0] == day and kinds.call(c.days[-1][1]).all(func(key_): return key_ in ["built", "parry", "joined", "raid", ""]), "day %d repeats none of it: %s" % [day, c.days[-1][1]])
	ok(kinds.call(c.days[1][1]).has("built") and c.days[2][1] == [Verses.nothing(3)], "nor what the second day told"); busy.call(a); dusk(a); ok(kinds.call(c.days[3][1]).has("worm_slain"), "on the third day after, it may"); heard.clear()
	dusk(a); ok(c.days[-1] == [5, [Verses.nothing(5)]], "a day in which nothing happened"); run(a, 5.0); ok(heard.size() == 1, "dusk comes once a day")
	# by day, by night, and what is said at once
	heard.clear(); c.tell("goat", "Bo", []); ok(c.days[-1][0] == 6 and heard.size() == 1 and heard[0][1][2] == 0 and heard[0][1][1].size() == 1, "told at once, after dusk already for the next day: %s" % [heard]); a.happen("smote", "Bo", ["Dana"]); dusk(a); ok(c.days[-1][0] == 6 and c.days[-1][1].size() == 2 and heard[-1][1][2] == 1, "dusk adds to it, and only that is new: %s" % [heard[-1]])
	var had := fails; for i in 9: c.tell("vindicated", "Bo", []); ok(c.days[-1][1].size() <= 6 and heard[-1][1][2] == c.days[-1][1].size() - 1, "never more than six lines"); if fails > had: break
	for i in 5: a.happen("goat", "Bo")
	a.happen("belled", "Bo", ["Dana"]); a.happen("called", "Bo", ["Dana"]); var full: Array = c.days[-1].duplicate(true); heard.clear(); ok(full[1].size() == 6 and c._log.size() == 2, "two things wait on a full day"); dusk(a); ok(c.days[-1] == full and heard.is_empty() and c._log.is_empty() and not c.told.has("called"), "a full day stays as it is, and nothing counts as told"); dusk(a); ok(c.days[-1][1] == [Verses.nothing(8)], "and what is only said is not told at dusk: %s" % [c.days.slice(-3)])
	for i in 70: dusk(a)
	ok(c.days.size() == 60 and c.days[-1][0] == a.day() and c.days[0][0] == a.day() - 59, "sixty days are kept"); heard.clear(); a.clock = 0.2; a.days += 1; a.tick(); a.clock = 0.9; a.tick(); a.clock = 0.1; a.days += 1; a.tick(); ok(heard.size() == 1 and heard[0][1][0] == a.day() - 1, "whoever sleeps over dusk still hears it, once: %s" % [heard])
	heard.clear(); a.clock = 0.4; a.tick(); ok(heard.is_empty(), "morning"); a.clock = 0.8; a.tick(); a.clock = 0.7499; a.tick(); ok(heard.size() == 1, "a clock set back"); a.happen("smote", "Bo", ["Dana"]); run(a, 0.4); ok(heard.size() == 2 and heard[1][1][2] == 1 and c.days.count(c.days[-1]) == 1, "passes dusk again, and the day goes on: %s" % [heard])
	# somebody speaks in the very tick that crosses dusk, before this part has its turn
	var e: Sim = make.call(); var ec: Chronicles = e.parts.chronicles; var es := []; e.emit = func(m, d, _to = 0): if m in ["chronicle", "page"]: es.append([m, d])
	e.happen("smote", "Bo", ["Dana"]); e.clock = 0.7501; ec.tell("goat", "Bo", []); e.tick(); ok(ec.days.map(func(q): return q[0]) == [1, 2] and kind_of(ec.days[0][1][0]) in ["smote", "joined"] and ec.days[1][1].size() == 1 and es.map(func(q): return q[1][0]) == [1, 2], "the old day is read first: %s" % [ec.days])
	dusk(e); es.clear(); e.days += 1; e.clock = 0.7501; e.happen("worm_slain", "Dana"); e.tick(); ok(es.size() == 2 and es[0][0] == "chronicle" and es[1][1][2] == ec.now, "and so with what happens: %s" % [es]); var page: String = es[1][1][1]; dusk(e); ok(page in ec.days[-1][1], "told as the page said")
	ec.tell("goat", "Bo", []); e.clock = 0.7; e.tick(); e.happen("called", "Bo", ["Dana"]); dusk(e); var order: Array = ec.days.map(func(q): return q[0]); var sorted := order.duplicate(); sorted.sort(); ok(order == sorted and range(order.size()).all(func(i): return order.count(order[i]) == 1), "a clock set back mixes up no days: %s" % [order])
	# kept
	var o: Sim = make.call(); busy.call(o); var p := Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); dusk(o); dusk(p); ok(p.parts.chronicles.days == o.parts.chronicles.days and kinds.call(p.parts.chronicles.days[0][1]).size() == 4, "saved in the middle of a day"); ok(p.parts.chronicles.told == o.parts.chronicles.told and p.parts.chronicles.met == ["Dana", "Bo"], "and what was told, and who came")
	p = Sim.from_save(bytes_to_var(var_to_bytes(p.to_save()))); ok(p.views.welcome().parts.is_empty(), "nobody to greet"); p.join(1, "Dana"); var hi: Dictionary = p.views.welcome(1).parts.chronicles; ok(hi.days == p.parts.chronicles.days, "who joins gets the book"); hi.days.clear(); ok(p.parts.chronicles.days.size() == 1, "a copy of it"); ok(not p.views.slow_state().parts.has("chronicles"), "and nobody all the time"); p.covenant = "summer"; dusk(p); dusk(p); dusk(p); dusk(p); ok(p.parts.chronicles.days.slice(1).all(func(q): return q[1] == [Verses.nothing(q[0])]), "a name it knows is no newcomer")
	var world: Sim = make.call(); var k: Chronicles = world.parts.chronicles; k.take({days = "x", told = 3}); ok(k.days == [] and k.told == {} and k.met == [] and k.now == 1, "nonsense is left out"); k.take({days = [5, [1, 2], [2, ["a"]]], told = {fell = 1, x = 2, rank = "y"}, met = [1, "A"], log = [4, {key = "zz"}, {key = "built", who = "A", data = [{}], n = 2, sum = 0.0, t = 1.0}], now = "z"}); ok(k.days == [[2, ["a"]]] and k.told == {fell = 1} and k.met == ["A"] and k._log.size() == 1, "and what is sound is taken"); dusk(world); ok(k.days.size() == 2, "nothing breaks")
	var old := Sim.new(3).to_save(); ok(old.parts.is_empty(), "nothing to keep, nothing kept"); old.erase("days"); old.time = 14400.0; var w := Sim.from_save(old); w.raid_t = 1e9; run(w, 1.0); ok(w.day() == 11 and w.parts.chronicles.days.is_empty(), "an old world is not told ten days at once")
	# a server that strangers come and go on
	var busy_ := sim(); busy_.raid_t = 1e9; busy_.happen("worm_slain", "Dana"); var bc: Chronicles = busy_.parts.chronicles
	for i in 1000: busy_.happen("joined", "P%d" % i)
	ok(bc.met.size() == Data.CHRONICLE.names and bc.met[-1] == "P999" and bc._log.size() == Data.CHRONICLE.rows, "%d names, %d rows" % [bc.met.size(), bc._log.size()]); ok(bc._log.has(["worm_slain", "Dana"]) and bc._log.has(["joined", "P999"]), "what matters is not pushed out by who came"); var big_ := bc.keep(); big_.met = range(5000).map(func(i): return "Q%d" % i); big_.log = range(5000).map(func(i): return {key = "joined", who = "Q%d" % i, data = [], n = 1, sum = 0.0, t = 1.0})
	bc.take(big_); ok(bc.met.size() == Data.CHRONICLE.names and bc.met[-1] == "Q4999" and bc._log.size() == Data.CHRONICLE.rows, "nor does a save bring more: %d, %d" % [bc.met.size(), bc._log.size()])
	# alone
	var solo := sim(); solo.raid_t = 1e9; solo.join(1, "Ruth"); solo.happen("fell", "Ruth"); solo.happen("worm_ridden", "Ruth"); solo.happen("research", "Ruth", ["harvester"]); solo.happen("sold", "Ruth", [100.0]); solo.happen("sold", "Ruth", [150.0]); ok(solo.parts.chronicles._log[["sold", "Ruth"]].sum == 250.0, "sums"); dusk(solo); ok("Ruth" in " ".join(solo.parts.chronicles.days[0][1]), "one alone is told by name: %s" % [solo.parts.chronicles.days[0][1]])
	var bare := sim(); bare.raid_t = 1e9; for i in 12: bare.join(i + 1, "P%d" % i); for go in 80: bare.happen("removed", "P%d" % i, ["crate"])
	dusk(bare); ok(bare.parts.chronicles.days[0][1].size() == 2, "one line of a kind, however many did it")
## A cause that is known makes one line of two.
func test_causes() -> void:
	var make := func() -> Array:   # six machines at work
		var world := sim(); world.raid_t = 1e9; world.storm_t = 1e9; world.join(1, "Ada"); world.join(2, "Bo"); world.fac.sat = 1.0; var l := []; for i in 6: var b := world.fac.add("thumper", Vector2i(12 + i * 3, 12), 0); b.timer = 500.0; l.append(b)
		world.parts.chronicles._log.clear(); return [world, l]
	var gone := func(world: Sim, who: int, type: String) -> void: world.request(who, "remove", [world.fac.add(type, Vector2i(12, 20), 0).id])
	var keys := func(world: Sim) -> Array: return world.parts.chronicles._log.values().map(func(e): return [e.key, e.who])
	var q: Array = make.call(); var s: Sim = q[0]; ok(s.views.active_ids().size() == 6, "six at work: %d" % s.views.active_ids().size()); gone.call(s, 1, "belt1"); ok(keys.call(s) == [["removed", "Ada"]], "a stream is taken away"); run(s, 10.0); ok(keys.call(s) == [["removed", "Ada"]], "and nothing stands still")
	for i in 4: q[1][i].timer = 0.0
	run(s, 1.1); ok(keys.call(s) == [["starved", "Ada"]], "four of six stand still: %s" % [keys.call(s)]); for b in q[1]: b.timer = 0.0
	run(s, 3.0); ok(s.parts.chronicles._log.values()[0].n == 1, "said once"); dusk(s); ok(s.parts.chronicles.told.keys() == ["starved"], "dusk tells of it"); ok("Ada" in s.parts.chronicles.days[0][1][0], "by name: %s" % [s.parts.chronicles.days[0][1]])
	q = make.call(); s = q[0]; gone.call(s, 1, "belt1"); s.time += 60.5; for i in 4: q[1][i].timer = 0.0
	run(s, 2.0); ok(keys.call(s) == [["removed", "Ada"]], "a minute later it is no cause: %s" % [keys.call(s)])
	q = make.call(); s = q[0]; gone.call(s, 1, "crate"); for i in 4: q[1][i].timer = 0.0
	run(s, 2.0); ok(keys.call(s) == [["removed", "Ada"]], "a crate feeds nothing"); gone.call(s, 1, "sorter"); q[1][4].timer = 0.0; q[1][5].timer = 0.0; run(s, 2.0); ok(not ["starved", "Ada"] in keys.call(s), "two machines are no factory")
	q = make.call(); s = q[0]; gone.call(s, 1, "belt1"); run(s, 5.0); gone.call(s, 2, "splitter"); for i in 3: q[1][i].timer = 0.0
	run(s, 1.1); ok(keys.call(s) == [["removed", "Ada"], ["starved", "Bo"]], "the last hand did it: %s" % [keys.call(s)])
	s = make.call()[0]; s.happen("horn", "Bo"); s.time += 100.0; s.happen("eaten", "Ada", [""]); ok(keys.call(s) == [["horn_eaten", "Bo"]], "the horn called it: %s" % [keys.call(s)]); s.happen("eaten", "", [""]); ok(keys.call(s) == [["horn_eaten", "Bo"]] and s.parts.chronicles._log.values()[0].n == 2, "and both it ate")
	s = make.call()[0]; s.happen("horn", "Bo"); s.time += 181.0; s.happen("eaten", "Ada", [""]); ok(keys.call(s) == [["horn", "Bo"], ["eaten", "Ada"]], "three minutes later they are two things: %s" % [keys.call(s)])
## What happens somewhere says where, so that the news can lead there.
func test_toast_places() -> void:
	var heard := []; var s := quiet_sim(["A"]); s.emit = func(m, d, _to = 0): if m in ["toast", "warn"]: heard.append(d)
	s.toast("x"); s.toast("y", "bad", 1, Vector2(3, 4)); ok(heard == [["x", "info"], ["y", "bad", Vector2(3, 4)]], "only what has a place: %s" % [heard]); heard.clear(); var at := Data.erg_center(0)
	s.serpents.spawn_worm(at); ok(heard[-1].size() == 3 and heard[-1][2] == at, "a serpent"); var h := s.spawn("harvester", at); h.maxhp = 1.0; h.hp = 1.0; s.jaws.bite(serpent(s, at)); ok(heard[-1][0].contains("harvester") and heard[-1][2] == h.pos, "what it cast down: %s" % [heard[-1]])
	s.level = 5; s.start_raid(1); ok(heard[-1].slice(0, 2) == ["raid", [1]] and is_equal_approx(heard[-1][2].length(), 215.0) and absf(angle_difference(heard[-1][2].angle(), s.raid.ang)) < 0.01, "where raiders come from: %s" % [heard[-1]]); s.raid = {}; s.harm.kill_player(s.players[1]); ok(heard.any(func(d): return d[0] == "A fell" and d.size() == 3), "who fell")
## A whirlwind is seen coming for a minute, by everybody and only when there is one.
func test_storm_sign() -> void:
	var heard := []; var s := quiet_sim(["A"]); s.emit = func(m, d, to = 0): if m == "toast": heard.append([d[0], to])
	var winds := func() -> Array: return heard.filter(func(q): return "wind" in q[0].to_lower())
	s.storm_t = 65.0; run(s, 3.0); ok(s.storm_in() == 0.0 and s.views.slow_state().omen == 0 and winds.call().is_empty(), "nothing to be seen yet"); run(s, 4.0); ok(s.storm_in() <= 60.0 and s.storm_in() > 55.0 and s.views.slow_state().omen == ceili(s.storm_in()), "a minute before: %.1f" % s.storm_in()); ok(winds.call().size() == 1 and winds.call()[0][1] == 0 and not s.storming, "said once, to all: %s" % [winds.call()])
	run(s, 40.0); ok(winds.call().size() == 1 and s.views.slow_state().omen < 25 and s.views.slow_state().omen > 10, "it counts down"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.storm_in() > 0.0, "also in a save"); run(s, 25.0); ok(s.storming and s.storm_in() == 0.0 and s.views.slow_state().omen == 0 and winds.call().size() == 2, "then it is here")
	s = quiet_sim(["A"]); s.storm_t = 40.0; var fast := Mods_.new(); fast.m = {storm = 0.0}; s.add_part("ma", fast); run(s, 2.0); ok(s.storm_in() == 0.0, "none will come: no sign"); fast.m = {storm = 2.0}; s.mods_changed(); ok(absf(s.storm_in() - 20.0) < 0.1, "twice as fast: %.1f" % s.storm_in())
	s = quiet_sim(["A"]); s.storm_t = 40.0; s.parts.sabbath.begin(); ok(s.storm_in() == 0.0, "nor on the day of rest")
## The deeds of coming here are told once somebody can hear them, and only when they came.
func test_greeted() -> void:
	var s := sim(); var got := []; s.emit = func(m, d, to = 0): if m == "ach": got.append([d, to])
	s.join(7, " Ruth "); ok(got.is_empty(), "nobody hears yet"); s.greeted(7); s.greeted(7); ok(got == [["egg_name", 7]], "once: %s" % [got]); got.clear()
	for i in range(1, 7): s.join(i, "P%d" % i); s.greeted(i)
	ok(got.is_empty(), "seven"); s.join(8, "P8"); s.greeted(8); ok(got == [["eight", 0]], "all eight: %s" % [got])
## What everybody did here is counted, goes with the save, and can be read without opening the world. So can its picture.
## What somebody who is not here is told when they come back, see the part `away`.
func test_away() -> void:
	Saves.dir = "user://test_away_%d/" % OS.get_process_id(); var s := Sim.new(5); s.old_hub(); var A: Away = s.parts.away; var ids := ["a1".repeat(8), "b2".repeat(8), "c3".repeat(8)]
	var a := s.join(1, "Ada", ids[0]); var b := s.join(2, "Ben", ids[1]); ok(A.books.is_empty() and A.hello(a).is_empty(), "nobody is gone: nothing")
	s.time = 100.0; s.days = 2; s.leave(2); ok(A.books.size() == 1 and A.books.has(b.id), "one record for who is gone")
	for q in [["built", "Ada", ["belt2", 500]], ["built", "Ada", ["belt3"]], ["built", "Ada", ["turret"]], ["removed", "Ada", ["turret"]], ["built", "Ada", ["wall", 3]], ["lost", "", ["wall"]], ["research", "Ada", ["refining"]], ["raid_won", "", []], ["raid_lost", "", []], ["felled", "Ada", ["x"]], ["worm_slain", "", []], ["fell", "Ada", []], ["sold", "Ada", [250.0]], ["sold", "Ben", [9.0]], ["giant_lost", "", ["behemoth"]], ["parry", "Ada", []]]: s.happen(q[0], q[1], q[2])
	var r: Dictionary = A.books[b.id]; ok(r.built == {belt1 = 501, wall = 3} and r.lost == {wall = 1} and r.techs == ["refining"] and r.raids == [1, 1] and r.giants == ["behemoth"], "counted: %s" % [r])
	ok(r.by.keys() == ["Ada"] and r.by.Ada == {built = 505.0, found = 1.0, felled = 1.0, fell = 1.0, sold = 250.0}, "who did what, and nothing under one's own name: %s" % [r.by])
	s.time = 400.0; var c := s.join(3, "Cy", ids[2]); s.leave(3); s.happen("built", "Ada", ["smelter"]); ok(A.books[c.id].built == {smelter = 1} and A.books[b.id].built.smelter == 1, "two who are gone, each from their own time")
	var saved := s.to_save(); var t := Sim.from_save(saved); var T: Away = t.parts.away; ok(T.books.get(b.id) == A.books[b.id] and T.books.get(c.id) == A.books[c.id], "saved and back: %s" % [T.books]); ok(T.books.has(a.id) and T.books[a.id].since == 400.0, "who was here when it was saved counts from then on")
	s.time = 900.0; s.days = 5; s.level = 2; var j := s.join(2, "Ben", ids[1]); var p: Dictionary = A.hello(j).get("page", {}); ok(p and p.time == 800.0 and p.days == s.day() - 3 and p.rank == 0 and p.to == 2 and p.built.belt1 == 501, "told: %s" % [p]); ok(not A.books.has(j.id), "and the record is closed")
	s.time = 920.0; s.leave(2); ok(A.books[j.id].since == 100.0, "gone again at once: nothing is lost"); s.time = 930.0; j = s.join(2, "Ben", ids[1]); ok(A.hello(j).page.time == 830.0, "and told again")
	var kept: Dictionary = A.keep().books; ok(kept[j.id].since == 100.0, "saved while they have hardly read it"); s.time = 1000.0; s.leave(2); ok(A.books[j.id].since == 1000.0, "after a minute it has been read"); s.happen("built", "Ada", ["turret"])
	s.time = 1300.0; j = s.join(2, "Ben", ids[1]); ok(A.hello(j).is_empty(), "back too soon: nothing"); s.time = 1400.0; s.leave(2)
	s.time = 5000.0; j = s.join(2, "Ben", ids[1]); ok(A.hello(j).is_empty(), "long gone and nothing happened: nothing")
	var cc := s.join(3, "Cy", ids[2]); ok(A.hello(cc).page.built == {smelter = 1, turret = 1}, "Cy was gone all along: %s" % [A.hello(cc)])
	for i in Data.AWAY.people + 5: s.time += 1.0; var k := "%016x" % (i + 100); s.join(9, "n%d" % i, k); s.leave(9)
	ok(A.books.size() == Data.AWAY.people and A.books.values().all(func(row): return row.since > 5005.0), "the longest gone fall out: %d" % A.books.size())
	var k0: String = A.books.keys()[0]; s.happen("built", "Ada", ["belt1", 100000000]); for i in 40: s.happen("built", "x%d" % i, [Data.BUILDINGS.keys()[i]])
	ok(A.books[k0].built.belt1 == Data.AWAY.n and A.books[k0].built.size() <= Data.AWAY.kinds and A.books[k0].by.size() <= Data.AWAY.by, "everything has its cap")
	for x in [{}, {books = 7}, {books = {nobody = {}}}, {books = {k0 = 3}}]: T.take(x); ok(T.books.is_empty(), "nothing in %s" % [x])
	T.take({books = {a.id: {since = NAN, days = "x", rank = 99, techs = ["nothing", 4, "law", "law"], built = {"belt2": 3, "turret": -1, "smelter": "many", "odd": 2, 5: 1}, lost = [1], raids = [1], giants = ["whale"], by = {7: {}, "a\nb": {built = INF, fell = 2, odd = 1}}}}}); var q: Dictionary = T.books.get(a.id, {})
	ok(q and q.since == t.time and q.rank == Data.PROPHECIES.size() - 1 and q.techs == ["law"] and q.built.is_empty() and q.lost.is_empty() and q.raids == [0, 0] and q.giants.is_empty() and q.by == {"ab": {fell = 2.0}}, "a strange save: %s" % [q])
	var alone := Sim.new(5); alone.join(1, "Ada", ids[0]); var again := Sim.from_save(alone.to_save()); var me := again.join(1, "Ada", ids[0]); ok(again.parts.away.hello(me).is_empty(), "alone there is never anything")
	var w := Sim.new(5); w.join(1, "Ada", ids[0]); w.join(2, "Ben", ids[1]); w.time = 50.0; w.leave(2); w.happen("built", "Ada", ["turret"]); w.time = 900.0; var over := Sim.from_save(w.saving.to_pass([1])); ok(over.parts.away.books.has(w.roster.folk_key(ids[1])), "whoever takes the world over carries the records of the others")
	var back := over.join(2, "Ben", ids[1]); ok(over.parts.away.hello(back).get("page", {}).get("built") == {turret = 1}, "and they are told there")
func test_tally() -> void:
	Saves.dir = "user://test_tally_%d/" % OS.get_process_id(); var s := sim(); s.leave(1); var a := s.join(1, "Adam", "00000000000000aa"); var e := s.join(2, "Eve", "00000000000000ee"); var t: Tally = s.parts.tally; var of := func(p: Sim.P) -> Dictionary: return t.by.get(p.id, {})
	for q in [["parry", "Adam", []], ["built", "Adam", ["belt1"]], ["built", "Adam", ["belt1", 40]], ["sold", "Eve", [250.0]], ["felled", "Eve", ["x"]], ["worm_slain", "", []], ["fell", "Nobody", []], ["rank", "", [2]]]: s.happen(q[0], q[1], q[2])
	ok(of.call(a) == {parried = 1.0, built = 41.0} and of.call(e) == {earned = 250.0, felled = 1.0} and t.by.size() == 2, "each their own: %s" % [t.by]); a.pos = Vector3(10, 0, 10); t.tick(0.1); t.left(a); t.tick(0.1); a.pos.x += 3.0; t.tick(0.1); a.pos.x += 400.0; t.tick(0.1); a.vehicle = 9; a.pos.x += 2.0; t.tick(0.1); a.vehicle = 0; ok(absf(of.call(a).walked - 3.0) < 0.01 and absf(of.call(a).rode - 2.0) < 0.01, "a leap is no walk: %s" % of.call(a))
	s.stays[a.id] = [7200.0, 1790000000.0]; s.leave(2); s.happen("parry", "Eve"); ok(of.call(e).parried == 1.0, "what somebody did who has just left"); var sum := t.sum(); ok(sum.folk == 2 and sum.who[0][0] == "Adam" and sum.who[0][1] == 7200.0 and sum.who.size() == 2 and not str(sum).contains(a.id), "who played longest comes first, and no key goes outside: %s" % sum); ok(Tally.read(sum).who[0][3].built == 41.0 and Tally.read(sum).folk == 2, "and is read again")
	for x in [null, 7, [], {}, {who = 3}]: ok(Tally.read(x).is_empty(), "nothing: %s" % [x])
	var bad := Tally.read({who = [3, ["A"], ["A", "x", NAN, {built = INF, walked = -4, odd = 3, fell = 2}], ["", 1.0, 1, {}], ["a\u202eb\n", 1e300, 5, {}]], days = "x", built = -3, folk = 2}); ok(bad.who.size() == 2 and bad.who[0] == ["A", 0.0, 0, {fell = 2.0}] and bad.who[1][0] == "ab" and bad.days == 0 and bad.built == 0, "from a stranger's file: %s" % bad)
	var i := Image.create(1320, 990, false, Image.FORMAT_RGBA8); for y in 99: for x in 132: i.fill_rect(Rect2i(x * 10, y * 10, 10, 10), Color.from_hsv(fmod(x * 0.13 + y * 0.07, 1.0), 0.6, 0.5 + 0.5 * fmod(x * y * 0.37, 1.0)))
	var v := Saves.small(i); ok(v.size() > 500 and v.size() <= Saves.VIEW_MOST and Saves.seen(v).get_size() == Saves.VIEW, "a picture of %d bytes" % v.size()); var big := v.duplicate(); big.encode_u16(26, 16383); var png := i.save_png_to_buffer(); ok(Saves.seen(big) == null and Saves.seen(png) == null and Saves.seen(PackedByteArray()) == null, "nothing else is unpacked")
	var w := Saves.new(); var count := w.fresh("Eden"); w.view = v; w.start(s, count); ok(w.finish() == "", "saved"); w.release(); var r: Dictionary = Saves.list()[0]; ok(r.view == v and r.sum.who[0][3].built == 41.0 and r.sum.days == s.day(), "both stand outside: %s" % r.sum); var o: Sim = Saves.open(count).sim; ok(o.parts.tally.by == t.by, "and the counts are in it: %s" % [o.parts.tally.by])
	w = Saves.new(); w.claim(count); w.start(o, count); w.finish(); w.release(); ok(Saves.list()[0].view == v, "the picture stays until there is a newer one"); ok(Saves.rename(count, "Nod") == "" and Saves.list()[0].view == v and Saves.list()[0].sum == r.sum, "also under another name"); ok(Saves.aside(o, "Before", v) == "" and Saves.list().all(func(q): return q.view == v), "and in the garden that is kept")
	OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)]); s.forget(); o.forget()
## The save keeps when each step of the guide was finished, the first time only. Worlds from before that lack them.
func test_tally_steps() -> void:
	var s := Sim.new(5); s.join(1, "Ada", "00000000000000aa"); var t: Tally = s.parts.tally; var first: String = Data.OBJECTIVES[0].id; ok(not t.keep().has("steps"), "nothing yet")
	s.time = 90.0; s.progress.advance_to(Data.OBJECTIVES[0].goal); ok(t.steps.get(first) == 90.0 and s.objective >= 1, "noted: %s" % t.steps); s.time = 700.0; s.progress.step_to(0); s.progress.advance_to(Data.OBJECTIVES[0].goal); ok(t.steps[first] == 90.0, "the first time counts")
	var d := s.to_save(); var o := Sim.from_save(d.duplicate(true)); ok(o.parts.tally.steps == t.steps and Tally.read(t.sum()).guide == s.objective, "kept")
	d.parts.tally.steps = {first: 80, "nonsense": 4.0, 7: 1.0, "reach": INF, "sift": 701.0, "sell": -1.0, "ore": "x"}; var q := Sim.from_save(d.duplicate(true)); ok(q.parts.tally.steps == {first: 80.0}, "a strange save: %s" % q.parts.tally.steps)
	d.parts.erase("tally"); ok(Sim.from_save(d).parts.tally.steps.is_empty(), "an older save"); ok(Tally.read({who = []}).guide == 0, "and its row in the list")
func test_folk_stays() -> void:
	var now := [1.8e9]; var tell := func(): return now[0]
	var s := sim(); s.wall = tell; var A := "00000000000000aa"; var a := s.join(1, "Abel", A).id; var b := s.join(2, "Eve", "00000000000000bb").id; s.join(3, "Nobody")
	run(s, 10); ok(s.stays[a][0] >= 9.0 and s.stays[a][0] <= 11.0 and s.stays[a][1] == 1.8e9 and s.stays.size() == 2, "counted: %s" % [s.stays]); s.leave(2); now[0] += 50.0; run(s, 5); ok(s.stays[b][1] == 1.8e9 and s.stays[a][1] == 1.8e9 + 50.0, "who is away stays where they were"); var had: float = s.stays[b][0]; s.join(2, "Eve", "00000000000000bb"); ok(s.stays[b][0] == had, "back, it goes on"); s.leave(2)
	s.stays[a][0] = 3599.0; ok(not s.roster.counts(a), "not yet"); run(s, 2); ok(s.roster.counts(a), "an hour"); ok(not s.roster.counts(b) and not s.roster.counts("") and not s.roster.counts("nobody"), "the others do not")
	var u := reopened(s); ok(u.stays == s.stays, "saved")
	# older saves
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.erase("stays"); var o := Sim.from_save(d.duplicate(true)); ok(o.stays.keys() == o.folk.keys() and o.stays.values().all(func(q): return q[0] == 3600.0 and absf(q[1] - Time.get_unix_time_from_system()) < 60.0) and o.roster.counts(b), "nobody knows how long: %s" % [o.stays]); ok(reopened(o).stays == o.stays, "only once"); var t := Time.get_unix_time_from_system() + 8 * 86400.0; o.wall = func(): return t
	ok(not o.roster.counts(b), "and a week later it is over")
	for x in [5, {a: 5}, {a: [1]}, {a: ["x", 1.0]}, {a: [NAN, 1.0]}, {a: [1.0, INF]}, {a: [-5.0, 1.0]}]: d.stays = x; var q := Sim.from_save(d.duplicate(true)); ok(SimSaveCheck.sound(d) and q.stays[a][0] == 3600.0 and is_finite(q.stays[a][1]), "strange: %s" % [x])
	d.stays = {"0123456789abcdef": [9e9, 9e9]}; ok(Sim.from_save(d.duplicate(true)).stays.keys() == d.folk.keys(), "nobody without a name")
	# strangers push out nobody who counts
	s.stays[b] = [7200.0, now[0]]; for i in 200: s.join(9, "P%d" % i, "%016x" % (4096 + i)); s.leave(9)
	ok(s.folk.has(b) and s.roster.counts(b) and s.folk.size() == SimRoster.FOLK and s.stays.size() == s.folk.size(), "200 strangers came by: %d %d" % [s.folk.size(), s.stays.size()])
	for k in s.stays: s.stays[k] = [7200.0, now[0]]
	s.join(9, "Late", "%016x" % 1); ok(s.folk.size() == SimRoster.FOLK + 1, "all of them count: one more"); s.leave(9); now[0] += 8 * 86400.0; s.join(9, "Later", "%016x" % 2); ok(s.folk.size() == SimRoster.FOLK and s.folk.has(a), "a week later there is room again: %d" % s.folk.size())
	s.stays[b] = [7200.0, now[0] - 9 * 86400.0]; s.folk = {b: ["Eve", "Eve"]}; for i in 200: s.join(9, "Q%d" % i, "%016x" % (8192 + i)); s.leave(9)
	ok(s.folk.has(b) and s.folk.size() == SimRoster.FOLK, "nor whoever had the hour and is away for longer, while there are others")
	# in the garden after the flood everybody begins anew
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); var world: Sim = s.parts.flood.heir(); world.join(1, "Abel", "", s.players[1]); var ida: String = s.players[1].id; run(world, 5); ok(world.folk.size() == 2 and world.stays.has(ida) and world.stays[ida][0] > 3.0 and world.stays[ida][0] < 7.0 and not world.roster.counts(ida), "from nothing, and it is counted: %s" % [world.stays]); ok(not reopened(world).folk.keys().any(func(k): return world.roster.counts(k)), "nor after a save")
	# a clock that is wrong
	s = sim(); s.wall = tell; now[0] = 4e9; a = s.join(1, "Abel", A).id; b = s.join(2, "Eve", "00000000000000bb").id; s.stays[b][0] = 9999.0; run(s, 2); s.leave(2); now[0] = 1.8e9; run(s, 5); ok(s.roster.counts(b) and s.stays[b][1] == 4e9, "it was far ahead and is set right: she counts"); for i in 3700: s.roster.second()
	ok(s.stays[b][1] == 1.8e9 and s.roster.counts(b), "an hour later it is believed: %s" % [s.stays[b]]); now[0] += 8 * 86400.0; ok(not s.roster.counts(b), "so nobody waits for her for ever")
	now[0] = 100.0; for i in 60: s.roster.second()
	now[0] = 1.8e9; s.roster.second(); ok(s.stays[b][1] == 1.8e9 and s.stays[a][1] == 1.8e9, "a machine that starts without the time forgets nothing"); s.stays[b] = [9999.0, 1.8e9]; now[0] = 4e9; ok(not s.roster.counts(b), "far ahead she is long gone"); s.roster.second(); now[0] = 1.8e9; ok(s.roster.counts(b), "until it is right again")
