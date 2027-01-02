extends RefCounted
## Stands in for Account and for Online: says what the site would say, at once, and keeps what the menu asked for.
signal changed
var state := "out"; var user := {}; var error := ""; var busy := ""; var world := {}; var did := []; var fail := {}   ## fail: what it answers to, by the name of the question
const ME := {id = "u1", name = "Ilyra", handle = "ilyra"}
var own := [w("w1", "The Long River", ME, 3, true, true, "KQ7M-2XHD"), w("w2", "First Expedition", ME, 0, false, false, "PLMR-88TB"), w("w3", "W".repeat(60), {id = "u2", name = "W".repeat(40), handle = null}, 5, true, true, "AAAA-BBBB")]
static func w(id: String, called: String, by: Dictionary, inside: int, lock: bool, open: bool, code := "") -> Dictionary:
	@warning_ignore("incompatible_ternary")
	var r := {id = id, name = called, owner = by, visibility = "public" if open else "unlisted", locked = lock, running = inside > 0, players = float(inside), maxPlayers = 8.0, version = Data.VERSION, playedSeconds = 51234.0, lastPlayedAt = "2026-12-28T10:00:00.000Z" if inside == 0 and code == "" else null, createdAt = "2026-12-01T10:00:00.000Z", mine = by.id == "u1", member = code != ""}
	if code: r.code = code
	return r
func be(q: String, why := "") -> void: state = q; user = {id = "u1", name = "Ilyra", handle = "ilyra", who = "00000000000000e1"} if q == "in" else {}; error = why; changed.emit()
func sign_in() -> void: did.append(["sign_in"]); be("asking")
func cancel() -> void: be("out")
func sign_out() -> void: did.append(["sign_out"]); be("out")
func _say(q: Array, a: Dictionary) -> Dictionary: did.append(q); return fail.get(q[0], a)
@warning_ignore("incompatible_ternary")
func list(q := "", cursor := "") -> Dictionary: return _say(["list", q, cursor], {worlds = range(12).map(func(i): return w("p%d%s" % [i, cursor], "Bethel %d" % i, {id = "o%d" % i, name = "Tahn", handle = null}, maxi(0, 6 - i), i % 4 == 1, true)), nextCursor = "x" if cursor == "" else null})
func mine() -> Dictionary: return _say(["mine"], {worlds = own.duplicate(true)})
func create(called: String, seen: String, password: String, save := "") -> Dictionary: return _say(["create", called, seen, password, save], {world = w("w9", called, ME, 0, password != "", seen == "public", "NEWW-CDEE")})
func enter(q: Dictionary) -> Dictionary: return _say(["enter", q], {})
func change(id: String, f: Dictionary) -> Dictionary: var x: Dictionary = own.filter(func(k): return k.id == id)[0].duplicate(); x.merge({name = f.get("name", x.name), visibility = f.get("visibility", x.visibility)}, true); return _say(["change", id, f], {world = x})
func remove(id: String) -> Dictionary: own = own.filter(func(k): return k.id != id); return _say(["remove", id], {ok = true})
func forget(id: String) -> Dictionary: own = own.filter(func(k): return k.id != id); return _say(["forget", id], {ok = true})
func saves(id: String) -> Dictionary: return _say(["saves", id], {saves = range(10).map(func(i): return {id = "s%d" % i, createdAt = "2026-12-%02dT10:00:00.000Z" % (28 - i), playedSeconds = 51234.0 - 3000 * i, size = 400000.0, version = "0.5.2", by = "W".repeat(40)})})
func restore(id: String, save: String) -> Dictionary: return _say(["restore", id, save], {ok = true})
func keep_copy(id: String) -> Dictionary: return _say(["keep_copy", id], {name = "Garden"})
func download(id: String, path: String) -> Dictionary: return _say(["download", id, path], {})
func code_in(t: String) -> String: return "KQ7M-2XHD" if "kq7m" in t.to_lower() else ""
func link(code: String) -> String: return "https://example.test/" + code
