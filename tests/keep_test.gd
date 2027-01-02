extends SceneTree
## godot --headless --path . -s tests/keep_test.gd: the rules of the keeps, see the part `keep`. tests/run.sh runs it with the unit tests.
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

# ---------------------------------------------------------------- helpers, the first few as in tests/unit.gd
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func under(covenant: String, from_seed := 5) -> Sim:
	var s := Sim.new(from_seed, 0, 2, covenant); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.join(1, "A"); return s
func calm_(players_ := 1) -> Array:
	var s := under(""); s.raid_t = 0.0; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.parts.wrath.parties = 1; var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in range(1, players_): s.join(i + 1, char(65 + i))
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(p.peer * 2, 24))
	return [s, said]
func to_(s: Sim, at: Vector2, peer := 1) -> void: s.players[peer].pos = s.terrain.at(at); s.players[peer].hp = 1e9; s.players[peer].dead = 0.0
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
class Ear extends Part:
	var l := []
	func heard(what: String, who: String, data: Array) -> void: l.append([what, who, data])
## The captains and the armoury are others' work: these stand in for them.
class Captains_ extends Part:
	var woken := []; var slept := []
	func wake(ident: String) -> void: woken.append(ident)
	func sleep(ident: String) -> void: slept.append(ident)
class Arms_ extends "res://scripts/sim/parts/arms.gd":
	var got := []; var patterns := []
	func grant(p: Sim.P, boon: String) -> bool: got.append([p.peer, boon]); return true
	func pattern(id_: String) -> void: patterns.append(id_)
class Angels_ extends Part:
	var told := []
	func freed(id_: String, p: Sim.P) -> void: told.append([id_, p.peer])
const M := "og"
func kept_(count := 1, trust := false) -> Array:
	var q := calm_(count); var s: Sim = q[0]; s.trust = trust; s.add_part("captains", Captains_.new()); s.add_part("arms", Arms_.new()); s.add_part("angels", Angels_.new())
	run(s, 0.1); for p: Sim.P in s.players.values(): s.parts.dev.god[p.peer] = true
	q[1].clear(); return [s, q[1], s.parts.keep]
func k_(s: Sim, id := M) -> KeepRules.Held: return s.parts.keep.list[Keeps.IDS.find(id)]
func spot_(s: Sim, t: Vector2i, id := M) -> Vector2: return KeepRules.spot(s.terrain, id, t)
## A tile of that chamber with nothing on it.
func inside_(id: String, c: int) -> Vector2i:
	var p := KeepRules.plan(id); for t: Vector2i in p.of: if p.of[t] == c and "123456789,.".contains(Keeps.at(id, t.x, t.y)): return t
	return Vector2i(-1, -1)
func stand_(s: Sim, c: int, peer := 1, id := M) -> void: to_(s, spot_(s, inside_(id, c), id), peer); s.players[peer].hp = 1e9
func away_(s: Sim) -> void: for p: Sim.P in s.players.values(): to_(s, Vector2(p.peer * 2, 24), p.peer)
func foes_(s: Sim, id := M, c := -1) -> Array:
	var k := k_(s, id); var out := []; for count: int in k.band: if k.band[count] and (c < 0 or count == c): out.append_array(s.parts.wrath.of_band(k.band[count]))
	return out
func clear_(s: Sim, c: int, id := M, peer := 1) -> void:
	var k := k_(s, id)
	for i in 40:
		if KeepRules.cleared(k, c): return
		stand_(s, c, peer, id); run(s, 0.3); for e: Sim.Ent in foes_(s, id, c): s.hurt_enemy(e, 1e9, peer)
		run(s, 0.2)
func keepers_(s: Sim, id := M) -> void: for q: Array in KeepRules.plan(id).keepers: clear_(s, q[0], id)
## Both keepers fell, everybody stands in the court.
func court_(s: Sim, id := M) -> void:
	keepers_(s, id); away_(s)
	for p: Sim.P in s.players.values(): stand_(s, KeepRules.COURT, p.peer, id)
	run(s, 0.3)
func won_(s: Sim, id := M) -> void: court_(s, id); run(s, 9.0); s.parts.keep.fallen(id, [1]); run(s, 0.2)
## The altar gives a minute: all but the end of it is skipped.
func time_(s: Sim) -> void:
	var v: Vote = s.parts.votes.now(); if v: ok(v.left > Data.KEEPS.ask - 5.0, "a minute: %.0f" % v.left); v.left = 0.2
	run(s, 0.5)
func vote_(s: Sim, peer: int, what: int) -> void: s.request(peer, "vote", ["keep_" + M, what])
func at_altar_(s: Sim, peer := 1, id := M) -> void: to_(s, KeepRules.altar_at(s.terrain, id) + Vector2(0, 1.5), peer); s.players[peer].hp = 1e9
func built_(s: Sim, type: String, at: Vector2) -> Factory.B: return s.fac.add(type, Vector2i((at / Data.TILE).floor()), 0)
func row_(s: Sim, i := 0) -> Array: return s.parts.keep.state().k[i]

# ---------------------------------------------------------------- the ground and what grows on it
## What was made from the rough heights is made from the flat ones, and within the walls nothing grows.
func test_keep_garden() -> void:
	var t := Terrain.clean(5); var g := NativeGarden.new(); g.setup(t.nat, 5, PackedFloat32Array(), PackedFloat32Array(), Data.WATER_SHARE); g.room(null, 0, 1)
	var half := Keeps.N * Keeps.TILE * 0.5
	for id: String in Keeps.IDS:
		var m := Keeps.middle(t, id); t.level_keep(id); g.relaid(PackedFloat32Array([m.x, m.y, half])); g.room(null, 0, 1)
		var room := g.room_bytes(); var tall := t.nat.heights_bytes().to_float32_array(); var inside := 0; var grown := 0; var off := 0.0
		for j in range(-60, 61): for i in range(-60, 61):
			var q := m + Vector2(i, j) * 2.0 + Vector2.ONE; var d := (q - m).abs(); var c := Vector2i(((q + Vector2.ONE * 1024.0) * 0.5).floor())
			if maxf(d.x, d.y) < half: inside += int(room[c.y * 1024 + c.x] > 0)
			elif maxf(d.x, d.y) > half + 2.0: grown += int(room[c.y * 1024 + c.x] > 0)
			var v := Vector2(c) * 2.0 - Vector2.ONE * 1024.0; off = maxf(off, absf(tall[c.y * 1025 + c.x] - t.height(v.x, v.y)))
		ok(inside == 0 and grown > 0, "%s: no grass within, %d tiles of it; %d beyond" % [id, inside, grown]); ok(off < 0.001, "%s: the grass goes by the flat ground, off by %.4f" % [id, off])
		var stood := 0; var floating := 0.0; var beyond := 0
		for layer in [3, 4]:
			var s := 8.0 if layer == 3 else 64.0
			for j in range(floori((m.y - half - 20.0) / s), floori((m.y + half + 20.0) / s) + 1): for i in range(floori((m.x - half - 20.0) / s), floori((m.x + half + 20.0) / s) + 1):
				var list := g.field(layer, i, j, s, 1.0, null); var mid := Vector2(i + 0.5, j + 0.5) * s
				for count in range(0, list.size(), 2):
					var v: PackedFloat32Array = list[count + 1]
					for a in range(0, v.size(), 12):
						var q := mid + Vector2(v[a + 3], v[a + 11]); var d := (q - m).abs(); if maxf(d.x, d.y) < half: stood += 1
						else: beyond += 1; floating = maxf(floating, absf(v[a + 7] - t.height(q.x, q.y)))
		ok(stood == 0 and floating < 0.06, "%s: %d plants within the walls, %d outside them stand %.3f m off the ground at most" % [id, stood, beyond, floating])
	Terrain.drop_levelled()

# ---------------------------------------------------------------- others round a keep
func test_keep_moves_others_on() -> void:
	var q := kept_(); var s: Sim = q[0]; var c: Caravan = s.parts.caravan; var m := Keeps.middle(s.terrain, M)
	c._lift(); c._pitch(m + Vector2(5, 3)); s.parts.keep.second()
	ok(c.at.is_finite() == false or Keeps.here(s.terrain, c.at, Data.CARAVAN.room) == "", "merchants camped within move on: %s" % c.at); ok(s.fac.keep_out.filter(func(r): return r.size() > 2 and r[2] == "The merchants are camped here").size() <= 1, "with one camp")
	var k := k_(s); var h := s.spawn("harvester", m + Vector2(4, 4)); h.state = "idle"; var t := s.spawn("thopter", m + Vector2(-6, 2)); t.state = "idle"; var far := s.spawn("harvester", m + Vector2(90, 0)); far.state = "idle"
	s.parts.keep._raise(k)
	ok(Keeps.here(s.terrain, h.pos) == "" and Keeps.here(s.terrain, t.pos) == "" and h.pos.distance_to(t.pos) > 5.0 and h.pos.distance_to(m) < 70.0, "what was parked stands before the gate: %s %s" % [h.pos - m, t.pos - m]); ok(far.pos == m + Vector2(90, 0), "and what was further off stays")
	s.forget()
func test_keep_fertile() -> void:
	var q := kept_(); var s: Sim = q[0]; var f := Keeps.field(M); s.parts.fertile.second()
	ok(f >= 4 and s.parts.keep.holds(f) and f in s.parts.fertile.held, "the keep takes its share of field %d: %s" % [f, s.parts.fertile.held])
	k_(s).own = true; s.parts.fertile.second(); ok(not f in s.parts.fertile.held or s.parts.strongholds.holds(f), "the crew's own takes none")
	s.forget()

# ---------------------------------------------------------------- which keeps stand
func test_keep_stands() -> void:
	var q := kept_(); var s: Sim = q[0]; var st: Array = s.parts.keep.state().k
	ok(st.size() == 4 and st.map(func(r): return r[0]) == [0, 1, 2, 3] and st.all(func(r): return r[1] == KeepRules.STANDS and r.slice(2, 5) == [0, 0, 0] and r[6] == 0), "%s" % [st])
	ok(st.map(func(r): return r[5]) == [16, 20, 23, 26] and s.parts.keep.hello(s.players[1]) == s.parts.keep.state() and s.count_ents("enemy") == 0, "the garrisons are numbers: %s" % [st])
	for i in 4:
		var id: String = Keeps.IDS[i]; var m := Keeps.middle(s.terrain, id); ok(s.fac.kept(m) and s.fac.kept(m + Vector2(39, 39)) and s.fac._barred(m) == Data.KEEPS.names[i] + " stands here" and s.parts.keep.holds(4 + i), "nobody builds at %s" % id)
		for t: Vector2i in KeepRules.plan(id).of: var w := Keeps.frame(s.terrain, id) * Keeps.spot(t.x, t.y); ok(s.fac.kept(w), "all of it, %s %s" % [id, t])
	ok(not s.parts.keep.holds(1) and not s.parts.keep.holds(0), "no other field")
	for c in ["swords"]: var t: Sim = under(c); t.raid_t = 0.0; run(t, 0.5); ok(t.parts.keep.state() == {} and not t.fac.kept(Keeps.middle(t.terrain, M)), c)
	var never := under(""); run(never, 0.5); ok(never.parts.keep.state() == {} and never.parts.keep.keep() == {} and not never.fac.kept(Keeps.middle(never.terrain, M)), "a world to which nobody comes")
	s.parts.flood.phase = 1; s.parts.keep.tick(0.1); ok(s.parts.keep.state() == {} and not s.fac.kept(Keeps.middle(s.terrain, M)) and not s.parts.keep.holds(4), "none in the flood")
func test_keep_old_world() -> void:
	var s := under(""); built_(s, "crate", Keeps.middle(s.terrain, "nimrod") + Vector2(10, 4)); built_(s, "track", Keeps.middle(s.terrain, "agag") + Vector2(-20, 0)); s.raid_t = 0.0
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("keep"); var t := Sim.from_save(d); t.raid_t = 0.0; t.join(1, "A"); run(t, 0.5)
	ok(t.parts.keep.state().k.map(func(r): return r[0]) == [0, 3] and not t.fac.kept(Keeps.middle(t.terrain, "nimrod")), "a world from before keeps its ground: %s" % [t.parts.keep.state()])
	for b: Factory.B in t.fac.all.values().duplicate(): if Keeps.here(t.terrain, b.center()) != "": t.fac.remove(b)
	run(t, 2); var u := again_(t); u.join(1, "A"); run(u, 0.5); ok(u.parts.keep.state().k.size() == 2, "and never gets that keep, also later")
func test_keep_map() -> void:
	for i in 4:
		var id: String = Keeps.IDS[i]; var p := KeepRules.plan(id); ok(p.keepers.size() == 2 and p.caskets.size() == 3 and p.chambers.size() >= 7 and p.chambers.size() <= 10, "%s: %s" % [id, p.chambers])
		var seen := {}; for q: Array in p.caskets: ok(not seen.has(q[0]), "%s: one casket to a chamber" % id); seen[q[0]] = true
		var total := 0; for c: int in p.chambers: var count := KeepRules.share(i, id, c, 1); ok(count >= 2 and count <= 5 and KeepRules.share(i, id, c, 4) >= count, "%s chamber %d has %d" % [id, c, count]); total += count
		ok(total == Data.KEEPS.garrison[i], "%s: %d" % [id, total]); total = 0; for c: int in p.chambers: total += KeepRules.share(i, id, c, 4)
		ok(total == roundi(Data.KEEPS.garrison[i] * (1.0 + 0.35 * 3)), "%s with four: %d" % [id, total])
		for q: Array in p.keepers: ok(p.chambers.has(q[0]), "%s keeper" % id)

# ---------------------------------------------------------------- the garrison
func test_keep_wakes() -> void:
	for count in [1, 4]:
		var setup := kept_(count); var world: Sim = setup[0]; var spot := KeepRules.plan(M); var key_ := k_(world); var c: int = spot.caskets[0][0]
		stand_(world, c); for i in range(2, count + 1): stand_(world, c, i)
		world.parts.keep.tick(0.1); var want := KeepRules.share(0, M, c, count); ok(key_.band.keys() == [c] and foes_(world).size() == want and key_.living[c].size() == want, "%d in: %d of %d wake, chamber %s" % [count, foes_(world).size(), want, key_.band.keys()])
		ok(row_(world)[2] == 1 << c and row_(world)[5] == range(1).reduce(func(_a, _i): return spot.chambers.reduce(func(sum, x): return sum + KeepRules.share(0, M, x, count), 0), 0), "told: %s" % [row_(world)])
	var q := kept_(); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s); var f := Keeps.frame(s.terrain, M)
	var door: Array = p.doors.filter(func(d): return d[1] in p.chambers and d[2] in p.chambers and d[1] != d[2])[0]
	to_(s, f * (door[0] as Vector2) + Vector2(0, 30)); run(s, 2.2); ok(k.band.size() <= 2, "not all at once")
	away_(s); run(s, 1.5); ok(k.band.is_empty() and s.count_ents("enemy") == 0, "far off they are numbers again")
	# heard through the door, later on tiptoe
	var out := Keeps.all(M, "G")[0]; var gate := f * (Keeps.pairs(M, "G")[0][0] as Vector2); var off := (gate - f.origin).normalized()
	to_(s, gate + off * 4.0); s.players[1].sneak = true; run(s, 1.5); ok(k.band.is_empty(), "on tiptoe not from four metres: %s" % [out]); s.players[1].sneak = false; run(s, 1.5); ok(k.band.size() == 1, "on foot heard at the gate: %s" % [k.band])
func test_keep_cap() -> void:
	var q := kept_(8); var s: Sim = q[0]; var k := k_(s, "tubal"); var p := KeepRules.plan("tubal")
	for i in 8: stand_(s, p.chambers[i % p.chambers.size()], i + 1, "tubal")
	run(s, 1.0); var total := 0; for c: int in k.living: total += k.living[c].size()
	var up: int = s.ents.values().filter(func(e): return e.kind == "enemy" and not Raids.thing(e)).size()   # the manna works beside it are a thing
	ok(up == Data.WRATH.awake and total > Data.WRATH.awake, "%d awake of %d" % [up, total])
	var left_ := 0; for c: int in k.inside: left_ += k.inside[c].size()
	ok(left_ == total - Data.WRATH.awake, "the rest wait as numbers")
	for i in 40: for e: Sim.Ent in foes_(s, "tubal"): s.hurt_enemy(e, 1e9, 1); run(s, 0.1)
	ok(k.living.values().all(func(l): return l.is_empty()), "and come out as there is room: %s" % [k.living])
## Whoever flees is followed one chamber far, nobody strikes through a wall.
func test_keep_follow() -> void:
	var q := kept_(); var s: Sim = q[0]; var p := KeepRules.plan(M)
	var c: int = p.chambers.filter(func(x): return not p.keepers.any(func(kp): return kp[0] == x))[1]; stand_(s, c); run(s, 0.3); var L := foes_(s, M, c); ok(L.size() > 0, "awake")
	var next: int = p.near[c].keys().filter(func(x): return x in p.chambers and x != c)[0]; var far: int = p.chambers.filter(func(x): return x != c and not p.near[c].has(x))[0]
	stand_(s, next); run(s, 0.3); ok(foes_(s, M, c).all(func(e): return e.leash > 1.0), "into the next chamber: %s" % [foes_(s, M, c).map(func(e): return e.leash)])
	stand_(s, far); run(s, 0.3); ok(foes_(s, M, c).all(func(e): return e.leash <= Strongholds.STILL), "no further")
func test_keep_clear_and_refill() -> void:
	for trust in [false, true]:
		var q := kept_(1, trust); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s); var c: int = p.caskets[0][0]
		clear_(s, c); ok(k.living[c].is_empty() and row_(s)[3] == 1 << c, "cleared: %s" % [row_(s)])
		away_(s); run(s, 2); stand_(s, c); run(s, 0.5); ok(foes_(s, M, c).is_empty(), "what was cleared stays cleared")
		away_(s); k.away = Data.KEEPS.refill - 30.0; run(s, 5); ok(k.living.has(c), "not yet"); stand_(s, p.chambers[0]); run(s, 1.2); ok(k.away == 0.0, "somebody has been inside")
		away_(s); run(s, 1.5); k.away = Data.KEEPS.refill - 1.0; run(s, 2); ok(k.living.is_empty() and k.bars == 0 and row_(s)[3] == 0, "it fills again: %s" % [row_(s)])
		stand_(s, c); run(s, 0.5); ok(foes_(s, M, c).size() > 0, "as before")
func test_keep_keepers() -> void:
	for count in [1, 4]:
		var q := kept_(count); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s)
		var c: int = p.keepers[0][0]; stand_(s, c); run(s, 0.3); var boss: Sim.Ent = s.ents[k.keeper[c]]; var plain := Data.ENEMIES.champion.hp * (1.0 + s.level * 0.07) * s.difficulty
		ok(boss.sub == "champion" and is_equal_approx(boss.maxhp, plain * Data.KEEPS.keeper), "a champion with more: %.0f and %.0f" % [boss.maxhp, plain])
		s.hurt_enemy(boss, 1e9, 1); run(s, 0.3); ok(k.bars == 1 and row_(s)[1] == KeepRules.STANDS | KeepRules.BAR1, "a bar of the gate with him: %s" % [row_(s)])
		var other: int = p.keepers[1][0]; clear_(s, other); ok(k.bars == 3, "and the other: %d" % k.bars)
## Two of them strike him in the same tick.
func test_keep_same_tick() -> void:
	var q := kept_(4); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s); var c: int = p.keepers[0][0]
	stand_(s, c); run(s, 0.3); var boss: Sim.Ent = s.ents[k.keeper[c]]; s.hurt_enemy(boss, 1e9, 1); if s.ents.has(boss.id): s.hurt_enemy(boss, 1e9, 2)
	run(s, 0.3); s.parts.keep.tick(0.1); ok(k.bars == 1, "once: %d" % k.bars)
	clear_(s, c); var count: int = p.caskets[0][0]; clear_(s, count); var at := spot_(s, p.caskets[0][1])
	for i in [1, 2]: to_(s, at + Vector2(0, 1), i); s.players[i].hp = 1e9
	var said: Array = q[1]; said.clear(); s.request(1, "casket", [M, count]); var once: Dictionary = s.storage.duplicate(); var pn: int = s.parts.arms.patterns.size(); s.request(2, "casket", [M, count]); ok(s.storage == once and s.parts.arms.patterns.size() == pn and said.filter(func(x): return x[0] == "toast" and x[1][0].contains("casket")).size() == 1 and k.caskets == 1 << count, "one casket, one take")
# ---------------------------------------------------------------- caskets and the angel
func test_keep_caskets() -> void:
	var q := kept_(); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s); var patterns: Array = s.parts.arms.patterns; var kinds := []
	for cas: Array in p.caskets:
		var count: int = cas[0]; var at := spot_(s, cas[1]); to_(s, at + Vector2(0, 1)); var had: Dictionary = s.storage.duplicate(); s.request(1, "casket", [M, count]); ok(s.storage == had and k.caskets & (1 << count) == 0, "sealed until the chamber is cleared")
		away_(s); clear_(s, count); to_(s, at + Vector2(40, 0)); s.request(1, "casket", [M, count]); ok(k.caskets & (1 << count) == 0, "not from afar")
		to_(s, at + Vector2(0, 1)); had = s.storage.duplicate(); var pn := patterns.size(); s.request(1, "casket", [M, count]); ok(k.caskets & (1 << count) != 0, "opened %d" % count)
		var found := {}; for x in s.storage: if s.storage[x] != had.get(x, 0): found[x] = s.storage[x] - had.get(x, 0)
		kinds.append("pattern" if patterns.size() > pn else "parts" if found.has("steel") else "spoils" if found.has("seal") else "?")
		had = s.storage.duplicate(); s.request(1, "casket", [M, count]); ok(s.storage == had, "once")
	kinds.sort(); ok(kinds == ["parts", "pattern", "spoils"], "%s" % [kinds])
	for a in [[], [M], [M, "x"], [M, 99], ["nonsense", 1], [7, 1], [M, -5]]: s.request(1, "casket", a)
	ok(row_(s)[4] == k.caskets, "told")
	var t := kept_(); var u: Sim = t[0]; var none: Part = load("res://scripts/sim/parts/arms.gd").new(); u.add_part("arms", none); var l: Array = KeepRules.plan(M).caskets; var got := 0
	for cas: Array in l: away_(u); clear_(u, cas[0]); to_(u, spot_(u, cas[1]) + Vector2(0, 1)); var had: Dictionary = u.storage.duplicate(); u.request(1, "casket", [M, cas[0]]); got += int(u.storage != had)
	ok(got == 3, "with an armoury that has no patterns the third holds spoils, too")
func test_keep_angel() -> void:
	for trust in [false, true]:
		var setup := kept_(1, trust); var world: Sim = setup[0]; var spot := KeepRules.plan(M); var k := k_(world); var at := KeepRules.angel_at(world.terrain, M)
		var c: int = spot.keepers[spot.angel][0]; to_(world, at); world.players[1].hp = 1e9; run(world, 4.0); world.request(1, "bond", [M]); ok(not k.angel, "his keeper first")
		away_(world); clear_(world, c); to_(world, at); world.players[1].hp = 1e9; run(world, 1.0); world.request(1, "bond", [M]); ok(not k.angel, "not at once")
		away_(world); run(world, 0.3); to_(world, at); run(world, Data.KEEPS.hold - 0.4); world.request(1, "bond", [M]); ok(k.angel and row_(world)[1] & KeepRules.ANGEL and world.parts.angels.told == [[M, 1]], "three seconds beside it: %s" % [world.parts.angels.told])
		world.request(1, "bond", [M]); ok(world.parts.angels.told.size() == 1, "once")
		away_(world); run(world, 0.5); k.away = Data.KEEPS.refill; run(world, 1.5); ok(k.angel and k.bars == 0, "freed for good")
	var q := kept_(4); var s: Sim = q[0]; var p := KeepRules.plan(M); clear_(s, p.keepers[p.angel][0]); away_(s)
	for i in [1, 2]: to_(s, KeepRules.angel_at(s.terrain, M), i); s.players[i].hp = 1e9
	run(s, 3.0); s.request(1, "bond", [M]); s.request(2, "bond", [M]); ok(s.parts.angels.told == [[M, 1]], "two in the same tick: %s" % [s.parts.angels.told])
	var t := kept_(); var u: Sim = t[0]; u.parts.erase("angels"); clear_(u, p.keepers[p.angel][0]); to_(u, KeepRules.angel_at(u.terrain, M)); u.players[1].hp = 1e9; run(u, 3.0); u.request(1, "bond", [M]); ok(k_(u).angel, "without the angels' part, too")

# ---------------------------------------------------------------- the captain
func test_keep_captain_gate() -> void:
	for count in [1, 4]:
		var setup := kept_(count); var world: Sim = setup[0]; var k := k_(world); var cap: Captains_ = world.parts.captains
		keepers_(world); away_(world); run(world, 0.3); ok(not k.shut and cap.woken.is_empty(), "open while nobody is there")
		stand_(world, KeepRules.COURT)
		if count > 1:
			for i in range(2, count + 1): to_(world, Keeps.middle(world.terrain, M), i); world.players[i].hp = 1e9
			var gate := Keeps.frame(world.terrain, M) * (Keeps.pairs(M, "I")[0][0] as Vector2); var m := Keeps.middle(world.terrain, M); to_(world, gate + (gate - m).normalized() * 1.5, 2); world.players[2].hp = 1e9; run(world, 0.3); ok(not k.shut, "somebody is still before the gate")
			for i in range(2, count + 1): stand_(world, KeepRules.COURT, i)
		run(world, 0.3); ok(k.shut and cap.woken == [M] and row_(world)[1] & KeepRules.SHUT and row_(world)[6] == 1, "it falls shut: %s" % [row_(world)]); run(world, Data.KEEPS.waking); ok(row_(world)[6] == 2, "he fights")
		for i in range(1, count + 1): world.players[i].dead = 5.0
		run(world, 0.3); ok(not k.shut and row_(world)[6] == 0 and cap.slept == [M], "all dead: it opens and he is whole")
		away_(world); stand_(world, KeepRules.COURT); run(world, 0.3); ok(cap.woken == [M, M], "again")
		away_(world); run(world, 0.3); ok(not k.shut, "all gone")
	var q := kept_(); var s: Sim = q[0]; s.parts.erase("captains"); keepers_(s); away_(s); stand_(s, KeepRules.COURT); run(s, 1.0); ok(not k_(s).shut and row_(s)[6] == 0, "without captains nobody is shut in")
func test_keep_fallen() -> void:
	for trust in [false, true]:
		var setup := kept_(4, trust); var world: Sim = setup[0]; var k := k_(world); var arms: Arms_ = world.parts.arms
		world.parts.keep.fallen(M, [1]); ok(not k.fallen, "not while he sleeps")
		court_(world); run(world, 9.0); world.parts.keep.fallen(M, [2, 1]); world.parts.keep.fallen(M, [3]); run(world, 0.2)
		ok(k.fallen and not k.shut and k.striker == world.players[2].name and world.parts.keep.trophies() == {bed = world.players[2].name} and row_(world)[6] == 3 and row_(world)[1] & KeepRules.FALLEN, "%s" % [row_(world)])
		ok(arms.got.size() == 4 and arms.got.all(func(g): return g[1] == "bed") and world.stats.captains == 1, "each in the court once: %s" % [arms.got])
		ok(world.parts.votes.now() and world.parts.votes.now().options == ["Let it fall", "Let it stand"] and world.parts.votes.now().voters.size() == 4 and world.fac.kept(Keeps.middle(world.terrain, M)), "the altar asks")
	var q := kept_(); var s: Sim = q[0]; s.add_part("ear", Ear.new()); var heard: Array = s.parts.ear.l; won_(s); ok(["captain", "A", [0]] in heard, "the scroll hears: %s" % [heard])
	ok(Verses.ROWS.captain[1].size() >= 3 and Verses.what("captain", [0]) == "Og of Bashan", "and has words")
func test_keep_vote() -> void:
	# alone: the one answer is the answer
	for way in [["vote", 0, false], ["vote", 1, true], ["altar", "stand", true], ["altar", "fall", false], ["none", 0, false]]:
		var q := kept_(); var s: Sim = q[0]; won_(s); var k := k_(s)
		if way[0] == "vote": vote_(s, 1, way[1])
		elif way[0] == "altar": s.request(1, "altar", [M, way[1]]); run(s, 0.2); ok(k.asking, "only at the altar"); at_altar_(s); s.request(1, "altar", [M, way[1]])
		if way[0] == "none": time_(s)
		run(s, 0.5); ok(not k.asking and k.own == way[2] and k.stands == way[2], "%s: %s" % [way, row_(s)])
	# four: most voices, a tie goes to whoever struck last
	for c in [[[1, -1, -1, -1], true], [[0, 1, 1, -1], true], [[1, 0, -1, -1], false], [[0, 1, -1, -1], true], [[1, 0, 0, 0], false], [[-1, 1, 0, -1], true]]:
		var q := kept_(4); var s: Sim = q[0]; court_(s); run(s, 9.0); s.parts.keep.fallen(M, [2]); run(s, 0.2)
		for i in 4: if c[0][i] >= 0: vote_(s, i + 1, c[0][i])
		time_(s); ok(k_(s).own == c[1] and not k_(s).asking, "%s: %s" % [c, k_(s).own])
func test_keep_fall_and_rise() -> void:
	var q := kept_(); var s: Sim = q[0]; won_(s); vote_(s, 1, 0); run(s, 0.3); var k := k_(s); var gate := Keeps.frame(s.terrain, M) * Keeps.spot(3, 17)
	away_(s); ok(not k.stands and row_(s)[1] == KeepRules.FALLEN | KeepRules.BAR1 | KeepRules.BAR2 and not s.parts.keep.holds(4) and not s.fac.kept(gate) and s.fac.kept(KeepRules.altar_at(s.terrain, M)), "walls flat, the court and altar stay: %s" % [row_(s)])
	run(s, 30); var b := built_(s, "crate", gate); run(s, 2); ok(k.empty == 0.0, "something is built there"); k.empty = Data.KEEPS.rise; run(s, 2); ok(not k.stands, "nothing rises on what is built")
	s.fac.remove(b); run(s, 1); ok(k.empty >= 1.0, "counting"); k.empty = Data.KEEPS.rise - 1.0; stand_(s, p_first_(), 1); run(s, 3); ok(not k.stands, "not while somebody is there")
	away_(s); run(s, 2); ok(k.stands and not k.fallen and k.bars == 0 and k.living.is_empty() and row_(s)[1] == KeepRules.STANDS and row_(s)[5] == 16 and s.fac.kept(gate), "raised again, whole: %s" % [row_(s)])
	var arms: Arms_ = s.parts.arms; arms.got.clear(); won_(s); ok(arms.got.size() == 1 and s.stats.captains == 1 and k.trophy == "A", "his gift to whoever is in the court, the rest once")
func p_first_() -> int: return KeepRules.plan(M).chambers[0]
func test_keep_own() -> void:
	var q := kept_(); var s: Sim = q[0]; won_(s); vote_(s, 1, 1); run(s, 0.3); var k := k_(s); var p := KeepRules.plan(M); var f := Keeps.frame(s.terrain, M)
	ok(k.own and k.stands and row_(s)[1] == KeepRules.STANDS | KeepRules.BAR1 | KeepRules.BAR2 | KeepRules.FALLEN | KeepRules.OWN, "%s" % [row_(s)])
	for t in Keeps.all(M, "#P"): ok(s.fac.kept(f * Keeps.spot(t.x, t.y)), "not on the wall %s" % t)
	var free := 0; for t in Keeps.all(M, ".,"): var w := f * Keeps.spot(t.x, t.y); free += int(not s.fac.kept(w))
	ok(free > Keeps.all(M, ".,").size() * 0.7, "floors and court are free: %d of %d" % [free, Keeps.all(M, ".,").size()])
	for o: Dictionary in s.terrain.ores: if Keeps.here(s.terrain, o.pos) == M: ok(s.fac.kept(o.pos), "the ore stays shut")
	stand_(s, p.chambers[0]); run(s, 1.5); ok(s.count_ents("enemy") == 0 and row_(s)[5] == 0, "no enemy")
	var open := inside_(M, p.chambers[0]); var b := built_(s, "crate", f * Keeps.spot(open.x, open.y)); away_(s)
	at_altar_(s); s.request(1, "altar", [M, "fall"]); run(s, 0.2); ok(k.stands, "take down what is built first")
	s.fac.remove(b); at_altar_(s); s.request(1, "altar", [M, "fall"]); run(s, 0.2); ok(not k.stands and not k.own, "then it may fall")
	for type in ["bed", "miner"]:
		var setup := kept_(); var world: Sim = setup[0]; won_(world); vote_(world, 1, 1); run(world, 0.3); var at := Keeps.frame(world.terrain, M) * Keeps.spot(open.x, open.y); built_(world, type, at); away_(world); var h := k_(world); h.empty = Data.KEEPS.rise - 1.0; run(world, 3); ok(h.own and h.empty == 0.0, "a %s keeps it" % type)
	var t := kept_(); var u: Sim = t[0]; won_(u); vote_(u, 1, 1); run(u, 0.3); away_(u); k_(u).empty = Data.KEEPS.rise - 1.0; run(u, 3); ok(not k_(u).own and k_(u).stands and not k_(u).fallen, "left empty it rises again")
func test_keep_call() -> void:
	for own in [0, 1]:
		var q := kept_(4); var s: Sim = q[0]; court_(s); run(s, 9.0); s.parts.keep.fallen(M, [1]); run(s, 0.2); for i in 4: vote_(s, i + 1, own)
		run(s, 0.5); var k := k_(s); var cap: Captains_ = s.parts.captains; cap.woken.clear(); var arms: Arms_ = s.parts.arms; arms.got.clear()
		away_(s); at_altar_(s); s.storage.seal = 4; s.request(1, "altar", [M, "call"]); ok(cap.woken.is_empty() and s.storage.seal == 4, "five seals")
		s.storage.seal = 11; to_(s, KeepRules.altar_at(s.terrain, M) + Vector2(30, 0)); s.request(1, "altar", [M, "call"]); ok(cap.woken.is_empty(), "at the altar")
		for i in [1, 2]: at_altar_(s, i)
		s.request(1, "altar", [M, "call"]); s.request(2, "altar", [M, "call"]); ok(cap.woken == [M] and s.storage.seal == 6 and row_(s)[6] == 1, "once, for both: %s %d" % [cap.woken, s.storage.seal])
		ok(k.shut == (own == 1), "the gate only of one that stands"); run(s, 0.3); s.parts.keep.fallen(M, [1, 2]); run(s, 0.2)
		ok(arms.got.size() >= 2 and row_(s)[6] == 3 and not k.asking and k.own == (own == 1) and s.stats.captains == 1, "he falls again, and nothing else changes: %s" % [row_(s)])
		for i in [1, 2]: at_altar_(s, i)
		s.request(1, "altar", [M, "call"]); for i in range(1, 5): s.players[i].dead = 5.0
		run(s, 0.3); ok(row_(s)[6] == 3 and not k.shut, "all dead: the seals are spent, he sleeps")

# ---------------------------------------------------------------- told and kept
func saved_(s: Sim) -> Sim:
	var t := again_(s); t.raid_t = 0.0; t.parts.sabbath.phase = ""; t.add_part("captains", Captains_.new()); t.add_part("arms", Arms_.new()); t.add_part("angels", Angels_.new()); t.join(1, "A"); t.players[1].hp = 1e9; return t
func test_keep_save() -> void:
	var q := kept_(); var s: Sim = q[0]; var k := k_(s); var p := KeepRules.plan(M)
	# in the middle of a fight
	var c: int = p.keepers[0][0]; stand_(s, c); run(s, 0.3); var L := foes_(s, M, c); var count := L.size(); s.hurt_enemy(L.filter(func(e): return e.id != k.keeper[c])[0], 1e9, 1); run(s, 0.2)
	var t := saved_(s); var u := k_(t); ok(u.living[c].size() == count - 1 and u.living[c].has("keeper") and u.band.is_empty(), "awake ones are numbers again: %s" % [u.living])
	stand_(t, c); run(t, 0.3); ok(foes_(t, M, c).size() == count - 1 and u.keeper.has(c), "and come back")
	# cleared, bars, angel, casket
	clear_(s, c); var cas: Array = p.caskets[0]; clear_(s, cas[0]); to_(s, spot_(s, cas[1]) + Vector2(0, 1)); s.request(1, "casket", [M, cas[0]]); clear_(s, p.keepers[p.angel][0]); to_(s, KeepRules.angel_at(s.terrain, M)); s.players[1].hp = 1e9; run(s, 3.0); s.request(1, "bond", [M])
	t = saved_(s); u = k_(t); ok(u.angel and u.bars == k.bars and u.caskets == k.caskets and u.living == k.living and row_(t).slice(1) == row_(s).slice(1), "%s and %s" % [row_(t), row_(s)])
	# the gate shut
	keepers_(s); away_(s); stand_(s, KeepRules.COURT); run(s, 0.3); ok(k.shut, "shut"); t = saved_(s); u = k_(t); ok(not u.shut and u.cap == 0 and u.bars == 3, "opened again, he sleeps: %s" % [row_(t)])
	# asking
	run(s, 9.0); s.parts.keep.fallen(M, [1]); run(s, 0.2); t = saved_(s); u = k_(t); run(t, 1.5); ok(u.asking and u.fallen and t.parts.votes.now() != null and u.striker == "A" and u.trophy == "A", "it asks again: %s" % [u.asking])
	t.request(1, "vote", ["keep_" + M, 1]); run(t, 0.3); ok(u.own, "and hears")
	# own, fallen, called
	vote_(s, 1, 1); run(s, 0.3); t = saved_(s); ok(k_(t).own and k_(t).stands and row_(t) == row_(s) and t.parts.keep.keep()[M].own, "own: %s" % [row_(t)])
	away_(s); at_altar_(s); s.storage.seal = 7; s.request(1, "altar", [M, "call"]); ok(k.called and s.storage.seal == 2, "called"); t = saved_(s); ok(t.storage.seal == 7 and not k_(t).called and k_(t).cap == KeepRules.DOWN, "a fight cut short costs nothing: %d" % t.storage.seal)
	s.players[1].dead = 5.0; run(s, 0.3); s.players[1].dead = 0.0; at_altar_(s); s.request(1, "altar", [M, "fall"]); run(s, 0.2); t = saved_(s); ok(not k_(t).stands and k_(t).fallen and row_(t) == row_(s) and not t.fac.kept(Keeps.frame(t.terrain, M) * Keeps.spot(3, 17)), "fallen: %s" % [row_(t)])
	k.empty = 500.0; t = saved_(s); ok(k_(t).empty >= 500.0, "the wait goes on")
func test_keep_strange_save() -> void:
	var q := kept_(); var s: Sim = q[0]
	for bad in [{}, {og = 3}, {og = {}}, {og = {never = "x", stands = 4, bars = "a", living = 5, caskets = NAN, met = -3, away = "no", trophy = 7, striker = null}}, {og = {living = {1: 3, "x": ["raider"], 99: ["raider"], 2: ["raider", "ghost", 4]}, bars = 999.0}}, {nonsense = {fallen = true}}]:
		s.parts.keep.take(bad); run(s, 0.3); ok(s.parts.keep.state().k.size() == 4 and s.parts.keep.state().k[0][1] & KeepRules.STANDS, "%s" % [bad])
		if bad.get("og") is Dictionary and bad.og.get("living") is Dictionary: ok(k_(s).living == {2: ["raider"]} and k_(s).bars == 3, "%s %d" % [k_(s).living, k_(s).bars])

## The world passes to another machine while a crew is behind the shut inner gate: nobody is stuck, what was done stays done, and it falls shut anew when all are back.
func test_keep_pass() -> void:
	var ids := ["00000000000000a1", "00000000000000a2", "00000000000000a3"]
	var s := under(""); s.leave(1); s.raid_t = 0.0; s.level = 8; s.raids_won = 1; s.parts.wrath.parties = 1
	for i in 3: s.join(i + 1, char(65 + i), ids[i])
	s.add_part("captains", Captains_.new()); run(s, 0.1); for p: Sim.P in s.players.values(): s.parts.dev.god[p.peer] = true
	court_(s); var k := k_(s); ok(k.shut and k.cap != KeepRules.SLEEPS, "shut behind the crew")
	var at: Vector3 = s.players[2].pos; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_pass([2, 3]))); ok(Sim.sound(d), "sound")
	var t := Sim.from_save(d); t.add_part("captains", Captains_.new()); var u := k_(t); t.raid_t = 0.0
	t.join(1, "B", ids[1]); t.parts.dev.god[1] = true; run(t, 0.3)
	ok(t.players[1].pos.distance_to(at) < 0.1, "back where they stood, on the same ground: %s %s" % [t.players[1].pos, at])
	ok(not u.shut and u.bars == 3 and u.cap == KeepRules.SLEEPS and not KeepWalls.of(t.terrain, M).nat.gone(Keeps.to_map(t.terrain, M, t.players[1].p2()), Keeps.pairs(M, "G")[0][0] + Vector2(-5, 0)) == INF, "one is back, the gate stands open, the way out is free")
	t.join(2, "C", ids[2]); t.parts.dev.god[2] = true; run(t, 0.3); ok(u.shut and t.parts.captains.woken == [M], "all who were expected are there: it falls shut and he wakes anew")
	for p: Sim.P in t.players.values(): p.dead = 5.0
	run(t, 0.3); ok(not u.shut, "and opens when they fall")
	s.forget(); t.forget()

# ---------------------------------------------------------------- with the walls
## No enemy is ever in a wall, and they come to whoever stands a chamber off, round the corners and through the door.
func test_keep_ways() -> void:
	for id: String in Keeps.IDS:
		var p := KeepRules.plan(id); var done := 0; var c := 0; var next := 0; var there := Vector2.INF; var s: Sim
		for x: int in p.chambers:
			for y: int in p.near.get(x, {}):
				if done or x == y or not y in p.chambers or inside_(id, x).x < 0: continue
				s = kept_()[0]; stand_(s, x, 1, id); run(s, 0.3)   # somebody who walks, and a place of the next chamber that they can make out from there
				for e: Sim.Ent in foes_(s, id, x):
					if e.dug.is_finite(): continue
					for tile: Vector2i in p.of:
						var at := spot_(s, tile, id)
						if p.of[tile] == y and "123456789,.".contains(Keeps.at(id, tile.x, tile.y)) and at.distance_to(e.post) < 20.0 and at.distance_to(e.pos) < 20.0 and is_finite(KeepWalls.of(s.terrain, id).gone(e.pos, at)): there = at; c = x; next = y; done = 1
		ok(done == 1, "%s: a walker and a place next door" % id); if not done: continue
		to_(s, there); var bad := []; var best := INF
		for i in 300:
			run(s, 0.1)
			for e: Sim.Ent in foes_(s, id, c):
				var t := Keeps.tile(Keeps.to_map(s.terrain, id, e.pos)); if "#PU".contains(Keeps.at(id, t.x, t.y)): bad.append(t)
				best = minf(best, e.pos.distance_to(there))
		ok(bad.is_empty(), "%s: in a wall: %s" % [id, bad.slice(0, 4)]); ok(best < 3.5, "%s: from chamber %d to %d they came within %.1f m" % [id, c, next, best])
## A bot that only walks by way() and strikes whom it sees clears the whole ring, keepers and all, alone and four abreast.
func test_keep_bot() -> void:
	for count in [1, 4]:
		var q := kept_(count); var s: Sim = q[0]; var p := KeepRules.plan(M); var k := k_(s); var walls := KeepWalls.of(s.terrain, M); var f := Keeps.frame(s.terrain, M)
		var from: Vector2 = f * ((Keeps.pairs(M, "G")[0][0] as Vector2) + Vector2(-5, 0)); var ticks := 0; var stuck := []
		for i in range(1, count + 1): to_(s, from + Vector2(i * 0.3, 0), i)
		for c: int in p.chambers:
			var goal := spot_(s, inside_(M, c))
			while ticks < 12000 and not KeepRules.cleared(k, c):
				ticks += 1
				for pl: Sim.P in s.players.values():
					var to := goal; var near := 1e9
					for e: Sim.Ent in foes_(s): if walls.sees(s.terrain.at(e.pos) + Vector3.UP * 1.5, s.terrain.at(pl.p2()) + Vector3.UP * 1.5) and e.pos.distance_to(pl.p2()) < near: near = e.pos.distance_to(pl.p2()); to = e.pos
					if near < 3.0:
						if ticks % 5 == 0: for e: Sim.Ent in foes_(s): if e.pos.distance_to(pl.p2()) < 3.0: s.hurt_enemy(e, 60.0, pl.peer)
					else:
						var d: Vector2 = walls.way(pl.p2(), to) - pl.p2(); if d == Vector2.ZERO: d = goal - pl.p2()
						var at := walls.slide(Vector3(pl.pos.x, walls.y, pl.pos.z), Vector3(d.x, 0, d.y).limit_length(0.5)); pl.pos = s.terrain.at(Vector2(at.x, at.z))
					pl.hp = 1e9
				s.tick()
			if not KeepRules.cleared(k, c): stuck.append(c)
		ok(stuck.is_empty() and k.bars == 3, "%d: stuck at %s, bars %d, after %d ticks" % [count, stuck, k.bars, ticks])

## Each captain's keep gives up its writings when he first falls, also in a save from before, and the scriptorium teaches those of a keep that never stood.
func test_keep_writings() -> void:
	var s: Sim = kept_()[0]; var w: Writings = s.parts.writings; var of := func(f: int) -> Array: return Writings.ids().filter(func(k): return Data.RECIPES[k].get("field") == f)
	w.second(); ok(Writings.ids().all(func(k): return not s.techs.has(k)), "none yet")
	for i in Keeps.IDS.size():
		s.parts.keep.list[i].given = true; w.second(); var want: Array = of.call(4 + i); ok(want.size() == [1, 1, 1, 2][i] and want.all(func(k): return s.techs.has(k)), "%s holds %s" % [Keeps.IDS[i], want])
		ok(Writings.ids().filter(func(k): return s.techs.has(k)).size() == [1, 2, 3, 5][i], "and no others")
	s = kept_()[0]; won_(s); s.parts.writings.second(); ok(of.call(4).all(func(k): return s.techs.has(k)), "Og has fallen")
	s = kept_()[0]; w = s.parts.writings; ok(w.taught().is_empty(), "a keep that stands is not read about"); s.parts.keep.list[1].never = true; ok(w.taught() == of.call(5), "one that never stood is")
