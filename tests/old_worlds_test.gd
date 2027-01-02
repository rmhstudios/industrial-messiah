extends SceneTree
## godot --headless --path . -s tests/old_worlds_test.gd: a world of every published version, as its release wrote it, opens and loses nothing.
## tests/run.sh runs it with the unit tests. The worlds are tests/data/worlds/VERSION.sav, the newest comes from tools/published.sh.
const AT := "res://tests/data/worlds/"
const SHARES := 6   ## so many test functions, each takes every sixth world, so that the cores share them
var fails := 0; var n := 0; var dir := ""
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	dir = "user://old_worlds_test_%d/" % OS.get_process_id(); Saves.dir = dir
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	clear_(dir); print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

func test_old_worlds_1() -> void: share_(0)
func test_old_worlds_2() -> void: share_(1)
func test_old_worlds_3() -> void: share_(2)
func test_old_worlds_4() -> void: share_(3)
func test_old_worlds_5() -> void: share_(4)
func test_old_worlds_6() -> void: share_(5)
func test_old_worlds_there() -> void:
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/published.json"))
	ok(p.version in versions_(), "the newest published version, %s, has no world in %s: tools/published.sh %s" % [p.version, AT, p.version])
	if p.version in versions_(): ok(read_(AT + p.version + ".sav").format == int(p.format), "the world of %s is of the format that published.json says" % p.version)

# ---------------------------------------------------------------- helpers
## Oldest first.
static func versions_() -> Array:
	var r: Array = Array(DirAccess.get_files_at(AT)).filter(func(f): return f.ends_with(".sav")).map(func(f): return f.trim_suffix(".sav"))
	r.sort_custom(func(a, b): return number_(a) < number_(b)); return r
static func number_(v: String) -> int:
	var q := v.split("."); return int(q[0]) * 1000000 + int(q[1]) * 1000 + int(q[2])
func share_(i: int) -> void:
	var l := versions_(); for j in l.size(): if j % SHARES == i: world_(l[j])
## What the file says, without anything built from it.
static func read_(f: String) -> Dictionary:
	var r := NativeSaves.read(ProjectSettings.globalize_path(f)); return bytes_to_var(r[2].decompress(r[0], FileAccess.COMPRESSION_ZSTD)) if r.size() > 2 else {}
static func clear_(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d): return
	for s in DirAccess.get_directories_at(d): clear_(d + s + "/")
	for f in DirAccess.get_files_at(d): DirAccess.remove_absolute(d + f)
	DirAccess.remove_absolute(d)
## The same with every name as a String: older saves have StringNames where today's have those, and the other way round.
static func plain_(x: Variant) -> Variant:
	if x is StringName: return String(x)
	if x is Array: return x.map(plain_)
	if x is Dictionary:
		var r := {}; for k in x: r[plain_(k)] = plain_(x[k])
		return r
	return x
func same_(a: Variant, b: Variant, what: String) -> void:
	var x: Variant = plain_(a); var y: Variant = plain_(b); var same: bool = typeof(x) == typeof(y) and x == y
	ok(same, what if same else "%s: %s is now %s" % [what, str(x).left(200), str(y).left(200)])

func world_(v: String) -> void:
	var f := AT + v + ".sav"; var w := read_(f); var r := Saves._open(f); ok(r.has("sim"), v + " opens"); if not r.has("sim"): return
	var s: Sim = r.sim; ok(r.format == w.format, "%s: format %s" % [v, r.format])
	ok(r.v == v or r.v == "" and number_(v) < number_("0.2.1"), "%s says it is of %s" % [v, r.v])   # the first two did not say
	var e := s.to_save(); kept_(v, w, e, s)
	# saved anew in today's format, and opened again
	var out := Saves.new(); var name_ := "w" + v.replace(".", "_"); out.start(s, name_); var why := out.finish(); ok(why == "", "%s is saved anew: %s" % [v, why])
	ok(Sim.sound(read_(Saves.file(name_))), v + " saved anew is sound")
	var again := Saves._open(Saves.file(name_)); ok(again.has("sim") and again.format == Sim.FORMAT, v + " saved anew opens"); if not again.has("sim"): return
	var t: Sim = again.sim; var e2 := t.to_save(); ok(e2.keys().size() == e.keys().size(), v + " opened again has all the same things")
	ok(e2.next_ent >= e.next_ent, v + " opened again, next_ent goes back")   # what is not saved gets a new id every time
	if number_(v) < number_("0.3.0"): clipped_(v, s, t); e2.dug = e.dug
	for k in e: if k != "next_ent": same_(e[k], e2.get(k), "%s opened again, %s" % [v, k])
	var had: int = t.fac.all.size(); t.join(1, "Ada", "00000000000000aa"); for i in 100: t.tick()
	ok(t.fac.all.size() >= had, "%s: 10 seconds of play, %d of %d buildings are left" % [v, t.fac.all.size(), had])

## Before 0.3.0 manna lay a little differently. What such a save has above what a field holds today stays until it has been saved anew, and is cut
## off when that is opened: a few dozen cells at most.
func clipped_(v: String, s: Sim, t: Sim) -> void:
	var a := s.spice.nat.amounts(); var b := t.spice.nat.amounts(); var cells := 0; var lost := 0.0
	for i in a.size():
		if a[i] != b[i]: cells += 1; lost += a[i] - b[i]; ok(b[i] < a[i], v + ": manna out of nowhere")
	ok(cells <= 40 and lost < 18000.0, "%s opened again: %d cells hold %.0f less manna" % [v, cells, lost])

## w: as the file has it. e: as today's game would save what it made of it. All that an older version saved is still there and the same, but for
## what is translated on purpose, see Sim.from_save.
func kept_(v: String, w: Dictionary, e: Dictionary, s: Sim) -> void:
	var want: Dictionary = plain_(w)
	# buildings: every one, with all that was saved of it
	var now := {}; for b in e.buildings: now[b[0]] = b
	ok(e.buildings.size() == w.buildings.size(), "%s: %d buildings are now %d" % [v, w.buildings.size(), e.buildings.size()])
	var bad: Array = w.buildings.filter(func(b): return not now.has(b[0]) or plain_(b) != plain_(now[b[0]]))
	ok(bad.is_empty(), "%s: %d buildings changed, the first: %s is now %s" % [v, bad.size(), str(bad.slice(0, 1)).left(200), str(now.get(bad[0][0]) if bad else null).left(200)])
	# vehicles: every one, and maybe the cherub that carries giants besides
	var cars := {}; for h in e.harvesters: cars[h[0]] = h
	for h in w.harvesters: same_(h, cars.get(h[0], []).slice(0, h.size()), "%s: vehicle %d" % [v, h[0]]); cars.erase(h[0])
	ok(cars.size() <= 1 and cars.values().all(func(h): return h[1] == "airlifter"), "%s: vehicles out of nowhere: %s" % [v, cars.values()])
	# the ground: until format 5 all of it was saved, since then what is missing from it
	if w.format < 6: ok(s.spice.nat.amounts() == w.amt, v + ": the manna in the ground")
	else: same_(w.dug, e.dug, v + ": the manna in the ground"); same_(w.held, e.held, v + ": the manna in the deep")
	# the translations
	if w.format < 2 and w.crew > 0: want.crew += 1   # 0.1.0 had two sizes of group
	if not w.has("gear"): want.gear = {"*": (Data.GEAR.keys() + ["blade2", "blade3"]).filter(func(k): return w.techs.has(k))}   # gear was research
	for who in want.gear: want.gear[who] = want.gear[who].filter(func(k): return not k in ["bag", "bag2", "bag3"])
	if want.techs.erase("hooks") and not "hooks" in want.gear.get("*", []): want.gear["*"] = want.gear.get("*", []) + ["hooks"]
	want.gear = plain_(want.gear); var got: Dictionary = plain_(e.gear); for who in got: got[who].sort()   # as Strings: StringNames sort by chance
	for who in want.gear: want.gear[who].sort()
	same_(want.gear, got if w.has("gear") or want.gear["*"] else {"*": []}, v + ": gear"); want.erase("gear")
	var step: String = w.step if w.has("step") else Data.OLD_STEPS[w.objective] if w.has("objective") else ""
	same_("serpent" if step == "ride" else step, e.step, v + ": the step of the guide")
	if not w.has("goals"): want.goals = [["tech"] + want.pin] if want.get("pin", []).size() == 2 and not w.techs.has(want.pin[0]) else []
	var parts: Dictionary = want.get("parts", {})
	if parts.has("chariots"): for c: Array in parts.chariots.get("c", []): if c.size() == 10: c.append(0)   # who goes with them
	if parts.has("village"): for row: Array in parts.village.get("rows", []): if row.size() == 5: row.append(1)   # the tier
	var new_parts: Dictionary = plain_(e.get("parts", {}))
	if w.format < 7 and not parts.has("strongholds"): new_parts.erase("strongholds")   # no camps before 0.6.0, they are pitched on opening
	same_(parts.keys().size(), new_parts.keys().size(), "%s: parts %s, now %s" % [v, parts.keys(), new_parts.keys()])
	for k in parts: same_(parts[k], new_parts.get(k), "%s: part %s" % [v, k])
	for k in want.get("rules", {}): same_(want.rules[k], e.rules.get(k), "%s: rule %s" % [v, k])   # newer rules may join them
	for k in ["next_id", "next_ent"]: if w.has(k): ok(e[k] >= w[k], "%s: %s goes back" % [v, k])
	# all the rest stays as it is. "now" is what was out there at that moment, and the raiders of these worlds belong to no raid: nobody keeps them.
	for k in ["format", "buildings", "harvesters", "amt", "dug", "held", "objective", "step", "pin", "now", "parts", "rules", "next_id", "next_ent"]: want.erase(k)
	for k in want: same_(want[k], e.get(k), "%s: %s" % [v, k])
