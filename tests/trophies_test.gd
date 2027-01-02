extends SceneTree
## godot --headless --path . -s tests/trophies_test.gd: the rules of the trophies, see the part `trophies`. tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

# ---------------------------------------------------------------- helpers
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world() -> Array:
	var s := Sim.new(5, 0, 4, ""); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; var said := []
	for i in 4: s.join(i + 1, char(65 + i))
	s.emit = func(m, d, _to = 0): said.append([m, d])
	run(s, 1.2); return [s, said]
## Every captain has fallen and the serpent has bowed. The treasury of the scrolls is opened by `all_`.
func win(s: Sim) -> void: s.parts.keep._fill(); for k in s.parts.keep.list: k.trophy = "A"
func all_(s: Sim) -> void: win(s); s.parts.serpent.tamed = true; s.parts.scrolls.open = true; run(s, 1.2)
func spot_(s: Sim, type: String, from := Vector2i(12, 24)) -> Vector2i:
	for r in 60:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var t := from + Vector2i(x, y); if maxi(absi(x), absi(y)) == r and s.fac.can_place(type, t) == "": return t
	return Vector2i.MAX
func build(s: Sim, type: String, pos: Vector2i) -> Factory.B:
	s.players[1].pos = s.terrain.at(Vector2(pos) * 2.0); s.request(1, "build", [type, pos, 0]); var b := s.fac.at(pos); return b if b and b.type == type else null
## A room of nine tiles, for the bed.
func room(s: Sim) -> Vector2i:
	var at := spot_(s, "room"); s.players[1].pos = s.terrain.at(Vector2(at) * 2.0); s.request(1, "build", ["room", at, 0]); return at
func put(s: Sim, type: String) -> Factory.B:
	if type == "trophy_bed": var at := s.fac.of("bed"); return build(s, type, room(s) if at.is_empty() else at[0].pos)
	return build(s, type, spot_(s, type))
func toasts(said: Array) -> Array: return said.filter(func(q): return q[0] == "toast" and str(q[1]).contains("Won for the home"))

func test_trophies_not_before_won() -> void:
	var q := world(); var s: Sim = q[0]
	for type: String in Data.TROPHIES:
		ok(not s.parts.trophies.won(type) and put(s, type) == null and s.fac.count.get(type, 0) == 0, "%s before it is won" % type)
func test_trophies_won_once_each() -> void:
	var q := world(); var s: Sim = q[0]; win(s); run(s, 3.0)
	for type: String in Data.TROPHIES: ok(s.parts.trophies.won(type) == (type not in ["trophy_skin", "trophy_manna"]), "the captains bring all but the skin and the pot: " + type)
	s.parts.serpent.tamed = true; s.parts.scrolls.open = true; run(s, 3.0); ok(s.parts.trophies.won("trophy_skin") and s.parts.trophies.won("trophy_manna") and toasts(q[1]).size() == 6, "told once each: %d" % toasts(q[1]).size())
func test_trophies_one_of_each_and_moved() -> void:
	var q := world(); var s: Sim = q[0]; all_(s)
	for type: String in Data.TROPHIES:
		var had: int = s.storage.plate; var b := put(s, type); ok(b != null, "placed: " + type); if b == null: continue
		ok(type == "trophy_bed" or s.storage.plate == had, "for nothing: " + type)
		var other := spot_(s, type, b.pos + Vector2i(14, 0)); ok(type == "trophy_bed" or build(s, type, other) == null and s.fac.count[type] == 1, "one at a time: " + type)
		s.players[1].pos = s.terrain.at(b.center()); ok(s.take_down(b) == "" and s.fac.count.get(type, 0) == 0, "taken down: " + type)
		ok((build(s, type, b.pos) if type == "trophy_bed" else put(s, type)) != null, "and set up again: " + type)
func test_trophies_saved() -> void:
	var q := world(); var s: Sim = q[0]; all_(s); var at := {}
	for type: String in Data.TROPHIES: var b := put(s, type); if b: at[type] = b.pos
	ok(at.size() == 6, "all placed: %s" % [at.keys()])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var said := []; t.emit = func(m, d, _to = 0): said.append([m, d])
	run(t, 2.0)   # a line of its own: after the lambda it would belong to it
	for type: String in at: var b := t.fac.at(at[type]); ok(b != null and b.type == type and t.parts.trophies.won(type), "loaded: " + type)
	ok(toasts(said).is_empty(), "not told again")
func test_trophies_unhurt() -> void:
	var q := world(); var s: Sim = q[0]; all_(s)
	for type: String in Data.TROPHIES:
		var b := put(s, type); if b == null: ok(false, "placed: " + type); continue
		s.hurt_building(b, 1e9); ok(b.hp == b.maxhp and s.fac.all.has(b.id) and b.def.power == 0, "nothing hurts it: " + type)
func test_trophies_four_in_the_bed() -> void:
	var q := world(); var s: Sim = q[0]; all_(s); var b := put(s, "trophy_bed"); ok(b != null, "placed"); if b == null: return
	for i in 4: s.players[i + 1].pos = s.terrain.at(b.center()); s.request(i + 1, "bed", [b.id])
	ok(range(1, 5).all(func(i): return s.beds[s.players[i].name] == b.id), "all four: %s" % [s.beds])
	ok(range(1, 5).all(func(i): var at := s._arrival(i); return Vector2(at.x, at.z).distance_to(b.center()) < 3.0), "and wake there")
