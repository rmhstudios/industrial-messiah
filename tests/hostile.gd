extends SceneTree
## What a hostile machine on the other end of the line can send, see tests/hostile.sh: hostile.gd -- guest|host SEED. The same seed sends the same things.
const TIMES := {guest = 90000, host = 120000}   ## so many of them
const WHOLE := [0, 1, -1, 2, 7, 255, 65536, 2147483647, -2147483648, 9223372036854775807, -9223372036854775807]
const WRONG := [NAN, INF, -INF, 1e38, 0.5, -3.7, 1e300]
var _start: Node = preload("res://tests/rules_spec.gd").new()   ## makes the worlds
var R := RandomNumberGenerator.new(); var last := ""; var file: FileAccess
func _init() -> void: go.call_deferred()
func go() -> void:
	await process_frame; var a := OS.get_cmdline_user_args(); R.seed = int(a[1]); seed(int(a[1])); file = FileAccess.open(a[2], FileAccess.WRITE); var times: int = TIMES[a[0]]; var bad: Array = guest(times) if a[0] == "guest" else host(times)
	for b in bad: print("  FAIL ", b)
	print("HOSTILE %s %s: %d sent, %d did harm" % [a[0], a[1], times, bad.size()]); _start.free(); quit(1 if bad else 0)
## Written down before it is tried, so that it can be read after a crash.
func about(what: String) -> void: last = what.left(600); file.seek(0); file.store_string(last.rpad(700) + "\n"); file.flush()
func one(l: Array) -> Variant: return l[R.randi() % l.size()]
func blob(sizes: Array) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(one(sizes)); for i in b.size(): b[i] = one([0, 255, R.randi() & 255, R.randi() & 7])
	return b

## ---- a guest: every request there is, with anything in it
## The names are read out of the scripts, so a new request is in here by itself.
func acts() -> Array:
	var r := {}; var say := RegEx.create_from_string("\"([a-z_]+)\""); var files := ["res://scripts/sim/sim.gd"]; for f in DirAccess.get_files_at("res://scripts/sim/parts"): if f.ends_with(".gd"): files.append("res://scripts/sim/parts/" + f)
	for f in files:
		var on := false
		for l in FileAccess.get_file_as_string(f).split("\n"):
			if l.begins_with("func "): on = l.begins_with("func request(") or l.begins_with("func _") and l.contains("_request(")
			if on: for m in say.search_all(l): r[m.get_string(1)] = 1
	return r.keys()
func garden() -> Sim:
	var s: Sim = _start.sim(); s.trust = true; s.credits = 1e7; s.level = 14; s.raid_t = 1e9; for p in ["Host", "Guest", "Other"]: s.join(s.players.size() + 1, p)
	for t in ["bed", "tent", "generator", "press", "crate", "station", "harbour", "stop", "track", "study", "workshop", "altar", "seller", "pen"]:
		if Data.BUILDINGS.has(t): for i in 400: var q := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 2); if s.fac.can_place(t, q) == "": s.fac.add(t, q, 0); break
	for k in ["harvester", "thopter", "worm"]: s.spawn(k, s.home() + Vector2(10, 10))
	return s
func any(s: Sim, deep := 0) -> Variant:
	match R.randi() % 16:
		0: return one(WHOLE)
		1: return one(s.fac.all.keys()) if s.fac.all else 1
		2: return one(s.ents.keys()) if s.ents else 1
		3: return one(WRONG)
		4: return Vector2i(one([0, 5, -9, 2147483647, -2147483648, 100000]), one([0, 6, 2147483647, -2147483648]))
		5: return Vector2(one([NAN, INF, 1e30, 0.0, 12.0]), one([NAN, 3.0, -1e30]))
		6: return Vector3(one([NAN, INF, 1e30, 0.0, 12.0]), one([NAN, 3.0]), one([NAN, 3.0, -1e30]))
		7: return one(Data.ITEMS.keys())
		8: return one(Data.BUILDINGS.keys())
		9: return one(Data.TECHS.keys())
		10: return one(["", "x".repeat(5000), "{a}%s%d", "\u202e"])
		11: return R.randi() % 2 == 0
		12: return null
		13: return Rect2i(R.randi_range(-900, 900), R.randi_range(-900, 900), one([0, -5, 20, 2147483647]), one([3, -7, 2147483647]))
		14: return blob([0, 1, 32, 2000])
	var a := []; if deep < 3: for i in R.randi() % 5: a.append(any(s, deep + 1))
	return a
## What must never be, whoever asks for it. "" if all is well.
func harm(s: Sim) -> String:
	for e: Sim.Ent in s.ents.values(): if not e.pos.is_finite() or not is_finite(e.y) or not is_finite(e.yaw) or not is_finite(e.hp): return "a %s stands at %s, %s" % [e.kind, e.pos, e.y]
	for p: Sim.P in s.players.values(): if not p.pos.is_finite() or not is_finite(p.hp) or not is_finite(p.yaw): return "%s stands at %s" % [p.name, p.pos]
	for k in s.storage: if not s.storage[k] is int or s.storage[k] < 0: return "%s of %s in store" % [s.storage[k], k]
	return "" if is_finite(s.credits) else "%s talents" % s.credits
func guest(times: int) -> Array:
	var all := acts(); var s := garden(); var bad := {}; var net = root.get_node("Net").get_script().new()
	if all.size() < 200: bad["only %d requests found" % all.size()] = 1
	for i in times:
		var act: String = one(all); var a := []; for k in R.randi() % 6: a.append(any(s))
		if R.randi() % 3 == 0 and a: a[0] = one(s.fac.all.keys()) if s.fac.all else 0
		if R.randi() % 3 == 0 and a: a[0] = one(s.ents.keys()) if s.ents else 0
		if R.randi() % 8 == 0:
			act = "where they are"; a = [Vector3(1, 0, 1), 0.0, 0.0, 0, 0, Vector2(3, 3), 0.0, 0.0, false, i * 1.0, s.players[2].vehicle, 0.0, 0, 0, 0]; a[R.randi() % a.size()] = any(s); about(act + str(a)); net.sim = s; net._apply_state(2, a); net.sim = null
		else: about(act + " " + str(a)); s.request(2, act, a)
		if i % 40 == 0: about("a tick after " + last); s.tick()
		var why := harm(s); if why: bad[why + ", after " + last.left(200)] = 1; s = garden()
		if not s.players.has(2): s.join(2, "Guest")
		if bad.size() > 9: break
	net.free(); return bad.keys()

## ---- a host: bytes into all that reads them off the line
func host(times: int) -> Array:
	var s := garden(); var bad := {}; var D := preload("res://scripts/sim/parts/damage.gd"); var ear: NativeEar = NativeEar.at(1); var belts: Object = ClassDB.instantiate("NativeBeltView"); var herd: Object = ClassDB.instantiate("NativeHerdView"); var clay: Object = ClassDB.instantiate("NativeClayView")
	var net = root.get_node("Net").get_script().new(); var heard := [0]
	var into := {voice = func(b: PackedByteArray): b.resize(mini(b.size(), 160)); if b.size() > 8: b[3] = one([0x10, 0x30, 0x50]); heard[0] += int(NativeEar.sane(b)); ear.push(b); ear.pull(640),
		spice = s.spice.nat.apply_tints, dug = s.spice.nat.load_dug.bind(5.0), ents = Wire.unpack_ents, people = Wire.unpack_people, land = s.parts.land.nat.apply, life = s.parts.land.nat.fill, belts = belts.snapshot, herd = herd.heard, clay = clay.heard,
		ledger = func(b): s.parts.ledger.nat.load(b, PackedStringArray(Data.KEYS)), chart = s.parts.ledger.decode, ruins = func(b): D.opened([b, one(WHOLE)]), streams = func(b): net._belts(b, one(WHOLE)),
		faces = func(_b): var o := s.fac.add(one(["belt1", "sorter", "miner", "tunnel", "track"]), Vector2i(300, 300), one(WHOLE)); s.fac.set_rot(o, one(WHOLE)); s.fac.nat.belt_bytes(); s.fac.remove(o)}
	var was := OS.get_static_memory_peak_usage()
	s.parts.land.nat.fill(blob([65536])); for i in times: var k: String = one(into.keys()); var b := blob([0, 3, 4, 5, 9, 14, 30, 160]); about(k + " " + b.hex_encode()); into[k].call(b)
	if heard[0] == 0: bad["no voice got as far as being heard"] = 1
	var took := (OS.get_static_memory_peak_usage() - was) >> 20; if took > 300: bad["%d MB taken for a few bytes" % took] = 1
	net.free(); return bad.keys()
