extends "res://tests/spec.gd"
## What several rules tests use. A helper that one file alone needs stands in that file.

func sim() -> Sim:
	var s := Sim.new(5); s.old_hub(); s.storage = {}; for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	s.gear["*"] = Data.GEAR.keys() + ["blade2", "blade3"]   # the blades of before: a sword of tier 5
	s.parts.land.fix(0.45)   # land that gives nothing and takes nothing. fix(-1.0) lets it live
	plain_(s)
	return s
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()

## Milk and honey. On living land it grows, by hand or by stream, on withered land it does not.
func farm_sim(rows: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.parts.land.fix(1.0); s.storage = {}
	for r in rows: s.fac.add(r[0], r[1], r[2] if r.size() > 2 else 0)
	s.construction.recount(); s.parts.farm.second(); s.parts.land._feel(); return s
func grow(s: Sim, secs: float) -> void: for i in int(secs * 10.0): s.fac.tick(0.1)
## Gives whatever the next ranks ask for, at the hub of an old world, until none waits for goods any more.
func offer_all(s: Sim) -> void:
	for i in Data.PROPHECIES.size() * 2:
		var l: Dictionary = s.parts.offering.lacks(); if l.is_empty() and s.parts.offering.wanted(s.level + 1).is_empty(): return
		if l.is_empty(): fought(s); s._progress(); continue   # the fight that some ranks ask for, see tests/boons_test.gd
		for k in l: s.storage[k] = l[k]
		s.players[1].pos = s.terrain.at(s.home()); s.request(1, "offer", [""]); s.progress.second()
## Every captain has fallen in this garden and the crooked serpent is tamed.
func fought(s: Sim) -> void: s.parts.keep._fill(); for k in s.parts.keep.list: k.given = true; s.parts.serpent.tamed = true
class Ear extends Part:
	var l: Array
	func _init(to: Array) -> void: l = to
	func heard(what: String, who: String, data: Array) -> void: l.append([what, who, data])

func rail(s: Sim, from: Vector2i, to: Vector2i, by := 1) -> void:
	var d := (to - from).sign(); var way := [[from, 0]]; while way[-1][0] != to: way.append([way[-1][0] + d, 0])
	for i in range(0, way.size(), 80): s.request(by, "line", ["track", way.slice(i, i + 80)])
## A crew of two, 40 tiles of track, a stop near each end and a chariot with one cart, whose noses stand at the first: [sim, said, chariots, id, stop, stop]
func line(who := ["A", "B"]) -> Array:
	var q := crew_(who); var s: Sim = q[0]; s.credits = 1e6; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(50, 86)); rail(s, Vector2i(10, 40), Vector2i(49, 40))
	for x in [12, 42]: s.request(1, "build", ["stop", Vector2i(x, 36), 1])
	run(s, 1.0); var a: Factory.B = s.fac.at(Vector2i(12, 36)); var b: Factory.B = s.fac.at(Vector2i(42, 36)); s.request(1, "chariot_buy", [a.id]); var c = s.parts.chariots
	return [s, q[1], c, c.list[0].id if c.list else 0, a, b]
func toasts_(heard: Array) -> Array: return told_(heard, "toast").map(func(t): return t[1][0])
## A world as an older format would have it: until 5 all of the ground was in it.
static func older(s: Sim, f: int) -> Dictionary:
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.format = f
	if f < 6: d.erase("dug"); d.erase("held"); d.amt = s.spice.nat.amounts()   # up to 5 all of the ground, since then what is missing from it
	return d
## What a feature is to the sim: it counts what it gets.
class Probe_ extends Part:
	var asked := []; var ticks := 0; var seconds := 0; var came := []; var gone := []; var told := []; var seen := true; var kept := {}
	func request(p: Sim.P, act: String, a: Array) -> bool: seen = seen and s.players.get(p.peer) == p; asked.append([act, a]); return act == "poke"
	func tick(_dt: float) -> void: ticks += 1
	func second() -> void: seconds += 1
	func joined(p: Sim.P) -> void: seen = seen and s.players.get(p.peer) == p; came.append(p.name)
	func left(p: Sim.P) -> void: seen = seen and s.players.get(p.peer) == p; gone.append(p.name)
	func heard(what: String, who: String, data: Array) -> void: told.append([what, who, data])
	func state() -> Dictionary: return {n = asked.size()} if asked else {}
	func hello(p: Sim.P) -> Dictionary: seen = seen and s.players.get(p.peer) == p; return {all = 2}
	func keep() -> Dictionary: return kept
	func take(d: Dictionary) -> void: kept = d
## A part that only changes how the world runs, see Sim.mod.
class Mods_ extends Part:
	var m := {}
	func mod(key: String) -> float: return m.get(key, 1.0)
## A crew of n on the morning of a day, a moment before first light, with nothing else going on. `said`: every message.
func morning(count: int, day := 7, heard := []) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in count: var p := s.join(i + 1, char(65 + i)); p.pos = s.terrain.at(Vector2(24 + i * 3, 24))
	s.days = day - 1; s.clock = 0.2699; return s
func say_(s: Sim, key: String, words: Array) -> void: for i in words.size(): if words[i] >= 0: s.request(i + 1, "vote", [key, words[i]])
func open_(s: Sim, key: String) -> bool: return s.parts.votes.of(key) != null
func again_(s: Sim) -> Sim: return plain_(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))))
## The houses count in plain numbers, see the parts `leaders` and `opinions`.
func plain_(s: Sim) -> Sim: s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true; return s
## A crew of n on the day of rest, as in a real game: every machine decides for its own player. Each stands somewhere else.
func seventh(count: int, heard := []) -> Sim:
	var s := morning(count, 7, heard); s.trust = true; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(30 + p.peer * 4, 30))
	s.parts.sabbath.begin(); return s
## Calls a game, everybody joins, and it runs. meanwhile: what happens before it begins.
func play(s: Sim, id: String, meanwhile := func(): pass) -> Games:
	var g: Games = s.parts.games; s.request(s.players.keys()[0], "game_call", [id]); for q in s.players: s.request(q, "game_join", [])
	meanwhile.call(); run(s, Data.GAMES.soon + 0.1); ok(g.phase == "set" and g.who.size() == s.players.size(), "%s: everybody in place" % id); run(s, g.time_left + 0.1); ok(g.phase == "run", id + " runs"); return g
## Is it over with everything as it was? back: peer -> where they stood.
func over_(s: Sim, back: Dictionary, what: String) -> void:
	var g: Games = s.parts.games; ok(g.phase == "" and g.who.is_empty(), what + ": over"); ok(s.ents.values().all(func(e): return not e.sub in Data.LENT), what + ": nothing lent is left")
	for p: Sim.P in s.players.values(): ok(p.vehicle == 0 and p.worm == 0 and p.on == 0 and p.pos.distance_to(back[p.peer]) < 1.0, "%s: %s stands where they stood" % [what, p.name])
func places_(s: Sim) -> Dictionary:
	var r := {}; for p: Sim.P in s.players.values(): r[p.peer] = p.pos
	return r
## Lifted, kicking, thrown, set down. Nobody stays on a shoulder that is gone, and nobody is lifted who does not want it.
## news: the lines that say who picked up whom.
## Forgets every prank as soon as it is over, so that each rest is as long as the first. What a row of them does: test_carry_rests.
class Calm_ extends Part:
	func tick(_dt: float) -> void: s.parts.carry.row.clear()
## Two friends 80 m apart on open ground with something in their packs, and a serpent beside the first. `got`: what is said, except of the ground and the stores.
func pair(got := []) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.gear = {}; var c := Data.erg_center(0); s.emit = func(m, d, p = 0): if m not in ["ach", "obj", "held"]: got.append([m, d, p])
	var a := s.join(1, "Ada"); var b := s.join(2, "Bo"); a.pos = s.terrain.at(c); b.pos = s.terrain.at(c + Vector2(80, 0)); a.pack = {plate = 7, gear = 1}; b.pack = {plate = 5}; got.clear(); return [s, a, b, serpent(s, c + Vector2(3, 0))]
func serpent(s: Sim, at: Vector2, sub := "") -> Sim.Ent: var w := s.spawn("worm", at, sub); w.state = "circle"; w.maxhp = 900.0; w.hp = 900.0; return w
func said_(got: Array, what: String) -> Array: return got.filter(func(g): return g[0] == what).map(func(g): return g[1])
## The row a line was made from.
func kind_of(row: String) -> String:
	for k in Verses.ROWS: for t: String in Verses.ROWS[k][1]:
		var at := 0; for bit in t.split("{"): at = row.find(bit.get_slice("}", 1) if bit.contains("}") else bit, at) if at >= 0 else -1
		if at >= 0: return k
	return ""
## Until just after the next dusk.
func dusk(s: Sim) -> void:
	if s.clock >= 0.75: s.days += 1
	s.clock = 0.7499; run(s, 0.4)

## A quiet world of that rank in which only wrath sends anybody, and as many people at home. [sim, what it said]
func calm_(count := 1, level := 5, covenant := "") -> Array:
	var s := under(covenant); s.raid_t = 0.0; s.worm_cd = 1e9; s.level = level; s.raids_won = 1; s.parts.wrath.parties = 1; var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in range(1, count): s.join(i + 1, char(65 + i))
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(p.peer * 2, 24))
	return [s, heard]
## A harvester that somebody steers and digs with in the middle of a field.
func digger_(s: Sim, field := 0, peer := 1) -> Sim.Ent:
	var h := s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(field), []))); h.maxhp = 600.0; h.hp = 600.0; h.driver = peer; h.dig = true; s.players[peer].vehicle = h.id; s.players[peer].pos = s.terrain.at(h.pos); return h
## Digs until a party stands around them.
func ambush_(s: Sim, h: Sim.Ent) -> Dictionary:
	var w: Wrath = s.parts.wrath; for i in 900: if h.chain == 0: h.dig = true; s.players[h.driver].hp = 100.0; s.tick()
	return w.bands.get(h.chain, {})
func fell_(s: Sim, id: int) -> void: for e: Sim.Ent in s.parts.wrath.of_band(id): s.fight.hurt_enemy(e, 1e9, 1)

func base_sim(trusting := false) -> Sim:
	var s := Sim.new(5); s.trust = trusting; s.join(1, "Ada"); s.raid_t = 1e9; s.storm_t = 1e9; s.level = 14; s.credits = 1e9; for k in Data.ITEMS: s.storage[k] = 5000
	s.players[1].pos = s.terrain.at(Vector2(0, 8)); s.request(1, "build", ["shack", Vector2i(-2, -2), 0]); return s
## A world as version 0.3.6 left it: tests/data was written by that version.
func old_world() -> Sim:
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/world_0.3.6.bin").decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = PackedFloat32Array(); d.amt.resize(65536); ok(d.version == "0.3.6" and not d.has("gifts") and SimSaveCheck.sound(d), "a real old save"); return Sim.from_save(d)
func note_(t: String) -> void: print("    ", t)

## A bit of everything inside 20 by 14: a room with bed and shelves, a line that smelts, streams that bend, part, sort and burrow.
func eden(s: Sim, at: Vector2i) -> void:
	var put := func(type: String, x: int, y: int, rot := 0, filter := "", recipe := "") -> void: var b := s.fac.add(type, at + Vector2i(x, y), rot); if filter: s.fac.set_filter(b, filter); if recipe: s.fac.set_recipe(b, recipe)
	for q in Factory.kit(at + Vector2i(1, 1), 0): s.fac.add(q[0], q[1], q[2])
	put.call("bed", 1, 1); put.call("rack", 3, 3, 2)
	put.call("port", 0, 8, 0, "ore_fe", str(Data.PORT_KEEP[0])); put.call("belt1", 1, 8); put.call("belt1", 2, 8, 1); put.call("belt1", 2, 9); put.call("belt1", 3, 9); put.call("smelter", 4, 8, 0, "", "plate"); put.call("belt1", 6, 9); put.call("belt1", 7, 9); put.call("crate", 8, 8)
	put.call("splitter", 12, 2, 1); put.call("sorter", 12, 5, 3, "plate"); put.call("tunnel", 12, 12); put.call("tunnel", 16, 12); put.call("turbine", 8, 1); put.call("wall", 19, 13)
## Hears what the engine complains of. What strangers send must not fill anybody's log.
class Ear_ extends Logger:
	var heard: Array[String] = []; var _m := Mutex.new()
	func _log_error(f: String, _file: String, _line: int, code: String, why: String, _edit: bool, _kind: int, _trace: Array[ScriptBacktrace]) -> void: _m.lock(); heard.append(f + ": " + (why if why else code)); _m.unlock()
func quiet_(what: String, f: Callable) -> void:
	var e := Ear_.new(); OS.add_logger(e); f.call(); OS.remove_logger(e); ok(e.heard.is_empty(), "%s: %d complaints, %s" % [what, e.heard.size(), e.heard.slice(0, 2)])
func spent_goods_(had: Dictionary, s: Sim) -> Dictionary:
	var r := {}; for k in had: if had[k] != s.storage.get(k, 0): r[k] = had[k] - s.storage.get(k, 0)
	return r
func crew_(names: Array) -> Array:   # [a sim, what it said: [message, data, to whom]]
	var s := sim(); s.raid_t = 1e9; var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i])
	return [s, heard]
func told_(heard: Array, what: String) -> Array: return heard.filter(func(q): return q[0] == what)
## Your shelf: files of tablets in folders, on your own computer. It is read once, on a thread.
func wipe_(at: String) -> void:
	if not DirAccess.dir_exists_absolute(at): return
	for d in DirAccess.get_directories_at(at): wipe_(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)
func put_file_(path: String, text: String) -> void: var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(text); f.close()
func names_(l: Shelf) -> Array: return l.all().map(func(e): return [e.folder, e.name])

func land_of(s: Sim) -> NativeLand: var l := NativeLand.new(); l.setup(s.terrain.nat, s.seed); return l
func rest(l: NativeLand, s: Sim, dig := PackedFloat32Array()) -> PackedByteArray: l.settle(s.spice.nat, s.fac.nat, s.spice.fraction(), dig); return l.bytes()
func feel(s: Sim, l: NativeLand) -> void: s.fac.nat.feel(l, PackedFloat32Array([Data.LAND.more, Data.LAND.fast, Data.LAND.lily]))
## Plates that arrive in this chest in so many seconds.
func _through(s: Sim, d: Factory.B, sec: float) -> int:
	var count := 0
	for i in int(sec):
		d.inv = {}; for k in 10: s.fac.tick(0.1)
		count += d.inv.get("plate", 0)
	return count

## Living land with n shrines in a row, 8 m from each other.
func shrines(s: Sim, count: int) -> Array:
	s.parts.land.fix(1.0); var l := []; for i in count: l.append(s.fac.add("shrine", Vector2i(20 + i * 4, 20), 0))
	s.construction.recount(); return l
func quiet_sim(names: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; for i in names.size(): s.join(i + 1, names[i])
	return s

## Where that place on it is seen: as every client has it hang, reckoned anew.
func seen_(s: Sim, e: Sim.Ent, q: Vector3) -> Vector3: var r := NativeRide.new(); r.setup(s.terrain.nat); return r.sit(1, e.pos, e.yaw, Deck.FEET, 0.0) * q
func upon(at := Vector2(60, 60)) -> Array:
	var s := sim(); s.raid_t = 1e9; s.worm_cd = 1e9; s.join(1, "A"); var e := s.spawn("harvester", at, "behemoth"); e.maxhp = 5200; e.hp = 5200; e.quiet = 1e9; e.yaw = 0.7; e.state = "idle"; var p: Sim.P = s.players[1]
	p.pos = seen_(s, e, Vector3(2.6, 0.3, 38.0)); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); return [s, e, p, s.parts.village]
## Into the middle of the garden, from where all of it is in reach.
func up_deck_(p: Sim.P) -> void: p.deck = Vector3(0, Deck.Y, 4)

func house(s: Sim) -> void:   ## two by two tiles, a doorway to the west
	for t in [[2, 2, 0], [2, 3, 0], [4, 2, 0], [4, 3, 0], [2, 2, 1], [3, 2, 1], [2, 4, 1], [3, 4, 1]]: s.request(1, "deck_build", ["door" if t == [2, 2, 0] else "panel", Vector2i(t[0], t[1]), t[2]])
	for x in 2: for y in 2: s.request(1, "deck_build", ["roof", Vector2i(2 + x, 2 + y), 0])

## A base with something for every plague: a full stream between two chests, a wind flower, a sunflower and a dew lily. One is on.
func works(s: Sim) -> Sim.P:
	s.raid_t = 1e9; s.level = 4; var a := s.fac.add("crate", Vector2i(-32, 20), 0); a.inv = {plate = 2000}; for i in 60: s.fac.add("belt1", Vector2i(i - 30, 20), 0)
	s.fac.add("crate", Vector2i(30, 20), 0); s.fac.add("turbine", Vector2i(20, -30), 0); s.fac.add("solar", Vector2i(24, -30), 0); s.fac.add("windtrap", Vector2i(-30, -30), 0)
	var p: Sim.P = s.players.get(1); if p == null: p = s.join(1, "A")
	p.pos = s.terrain.at(Vector2(0, 30)); run(s, 40.0); return p
func beast_at(h: NativeHerd, id: int) -> Vector2: var r := h.row(id); return Vector2(r[1], r[2]) if r else Vector2.INF
## Open ground at least `gap` m from rock and water all round, near a place.
func open_ground(s: Sim, near: Vector2, gap := 24.0) -> Vector2:
	for i in 400:
		var q := near + Vector2.from_angle(i * 2.4) * sqrt(i) * 12.0
		if q.length() < 880.0 and range(24).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * TAU / 8.0) * gap * (k / 8 + 1) / 3.0; return not s.terrain.is_rock(o.x, o.y) and s.terrain.height(o.x, o.y) > s.parts.land.level() + 0.6): return q
	return Vector2.INF
## Ada and Bo beside two hinds nobody has named, with everything said to them kept.
func eden_(names: Array, kind := "hart", count := 2) -> Array:
	var q := crew_(names); var s: Sim = q[0]; s.storm_t = 1e9; s.rogue_t = 1e9; s.parts.beasts._open(); var o := open_ground(s, Vector2(300, 0), 40.0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(o + Vector2(p.peer, 0)); p.pack = {}
	var id: int = s.parts.beasts.bring(kind, o + Vector2(0, 3), count); q[1].clear(); return [s, q[1], s.parts.beasts, id, o]
## Theirs at once, with a name if it has none.
func own_(s: Sim, peer: int, kind: String, called: String) -> int:
	var b: Beasts = s.parts.beasts; var p: Sim.P = s.players[peer]; if not b.given.has(kind): b.given[kind] = [called, p.name, 1]
	var id := b.bring(kind, p.p2() + Vector2(1, 1), 1); p.pack = {raw_spice = 5}; s.request(peer, "tame", [id]); ok(b.mine.get(peer) == id, "%s is theirs" % kind); return id

## Everything is grown, and nothing comes upon them by itself.
func ended() -> Sim:
	var s := sim(); s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.join(1, "A"); s.join(2, "B"); return s
## The first of them calls the rain, and each says this: 0 yes, 1 not yet, -1 nothing.
func pour(s: Sim, say := [0, 0]) -> void:
	var f: Flood = s.parts.flood; for i in 80: if s.parts.votes._line or s.parts.votes._still > 0.0: s.tick()
	f._rest = 0.0; s.players[1].pos = s.terrain.at(f.table()); s.request(1, "rain", []); var i := 0
	for k in s.players:
		if say[i] >= 0: s.request(k, "vote", ["rain", say[i]])
		i += 1
	run(s, 0.2)
## A world in which it rains.
func rains() -> Sim: var s := ended(); pour(s); return s
func beside(s: Sim, peer: int) -> Sim.P: var p: Sim.P = s.players[peer]; s.seats.let_go(p); p.pos = s.terrain.at(s.parts.flood.at + Vector2.from_angle(-s.parts.flood.yaw) * 9.0); return p

## A server on which these have played for so many hours and were last there so many days ago. The first of them is there and stands at the table.
func served(who: Array) -> Sim:
	var s := Sim.new(5); s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.dedicated = true; s.wall = func(): return 1.8e9
	for i in who.size(): var k: String = s.join(i + 1, who[i][0], "%016x" % (i + 1)).id; s.stays[k] = [who[i][1] * 3600.0, 1.8e9 - who[i][2] * 86400.0]; if i: s.leave(i + 1)
	s.players[1].pos = s.terrain.at(s.parts.flood.table()); return s

## It rains on a crew that has some of everything, and the ark is whole.
func laden() -> Sim:
	var s := rains(); var f: Flood = s.parts.flood; for q: Dictionary in Data.ARK.storeys: for k in q: f.have[k] = q[k]
	s.parts.beasts.given = {lamb = ["Fluff", "A", 3]}; s.parts.fruit.eaten = {abundance = 2}; s.psalms = {labour = 5}; s.gear = {A = ["jawbone"]}
	for i in 2: s.fac.add("crate", Vector2i(60 + i * 4, 60), 0); s.fac.add("turbine", Vector2i(60, 64 + i * 4), 0)
	for i in 3: s.parts.tablets._add(Pattern.sound({name = "Plan %d" % i, size = Vector2i(1 + i, 1), rows = range(i + 1).map(func(x): return ["belt1", x, 0, 0, "", ""])})[0], "A")
	beside(s, 1); beside(s, 2); return s
func reopened(s: Sim) -> Sim: var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(SimSaveCheck.sound(d), "sound"); return plain_(Sim.from_save(d))
## A world with this covenant in which everything can be built. Without one it is the same world.
func under(covenant: String, from_seed := 5) -> Sim:
	var s := Sim.new(from_seed, 0, 2, covenant); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.join(1, "A"); return s

## A world in which `dev` is heard: rows of [who, kind, text], and what `dev_do` said as [who, "do", data].
func dev_world_(cheats := true, count := 2) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; var heard := []
	s.emit = func(m, d, p = 0): if m in ["dev", "dev_do", "toast", "ach", "chat"]: heard.append([p, d[0], d[1]] if m == "dev" else [p, "do" if m == "dev_do" else m, d])
	for i in count: s.join(i + 1, ["Ada", "Bo", "Cy"][i])
	if cheats: s.request(1, "dev", ["sv_cheats", ["1"]])
	heard.clear(); return [s, s.parts.dev, heard]
func dev_(q: Array, who: int, row: String, ctx := {}) -> Array:
	q[2].clear(); for w: PackedStringArray in Cvars.split(row): q[0].request(who, "dev", [w[0], Array(w.slice(1)), ctx])
	return q[2].filter(func(r): return r[0] == who and r[1] in ["", "warn", "bad", "good"]).map(func(r): return r[2])
func bad_(q: Array) -> bool: return q[2].any(func(r): return r[1] == "bad")

## A quiet garden in which somebody holds ground, with its part and what everybody was told.
func held_(count := 1, level := 5, covenant := "") -> Array: var q := calm_(count, level, covenant); run(q[0], 0.1); q[1].clear(); return [q[0], q[1], q[0].parts.strongholds]
func to_(s: Sim, at: Vector2, peer := 1) -> void: s.players[peer].pos = s.terrain.at(at); s.players[peer].hp = 1e6; s.players[peer].dead = 0.0
## All of them fall, whoever stood there, and the banner is cut.
func break_(s: Sim, id: int, peer := 1) -> void:
	var h: Strongholds = s.parts.strongholds; var c: Strongholds.Camp = h.list[id]; to_(s, c.q.at, peer); run(s, 1.2); fell_(s, c.band); run(s, 3.2); s.request(peer, "banner", [id]); run(s, 0.1)
## Fertile land, see `Data.FERTILE` and the part `fertile`.
class Holds extends Part:
	var on := {}; var list: Array = []
	func holds(field: int) -> bool: return on.has(field)
	func won(_place: int) -> bool: return false
	func trophies() -> Dictionary: return {}
func undo_crew_() -> Array:   # [a sim, what it said, two who stand in the middle of the ground they build on]
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; a.pos = s.terrain.at(Vector2(40, 40)); b.pos = a.pos; return [s, q[1], a, b]

const ABEL := "00000000000000aa"; const EVE := "00000000000000ee"
func passed(s: Sim, staying: Array) -> Sim: var d: Dictionary = bytes_to_var(var_to_bytes(s.saving.to_pass(staying))); ok(SimSaveCheck.sound(d), "sound"); return Sim.from_save(d)

## One rule for everything that can be asked for.
func laws_() -> Array: return Law.makes().map(func(k): return ["night", "", 0, "make", k]) + Data.LAW.rest.keys().map(func(k): return ["raid", "", 0, "rest", k]) + Data.ITEMS.keys().map(func(k): return ["over", k, 2000, "give", k])
func stands_(s: Sim, b: Factory.B) -> bool: return s.fac.pace(b.id) == 0.0
func foe_(s: Sim, sub: String, at: Vector2) -> Sim.Ent: var e := s.spawn("enemy", at, sub); e.maxhp = 1e6; e.hp = 1e6; e.state = "walk"; return e
