extends Node
## settings.cfg: two games on one computer share it, and a value of the wrong kind costs only itself. The real file is not touched: every game here
## is a second `Settings`, and the disk is a ConfigFile.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)

const S := preload("res://scripts/client/settings.gd")
var games := []
static func file(d: Dictionary = {}) -> ConfigFile:
	var c := ConfigFile.new(); c.set_value("options", "fov", 70); c.set_value("me", "name", "Ada")
	for s: String in d: for k: String in d[s]: c.set_value(s, k, d[s][k])
	return c
## A game as it is after its start with this on the disk.
func game(disk: ConfigFile, copy := ConfigFile.new()) -> Node: var g: Node = S.new(); games.append(g); g.take(S._copy(disk), copy); return g
## It writes, and that reaches the disk.
func write(g: Node, disk: ConfigFile) -> ConfigFile: g._was = g._sent; return S._copy(g.sync(S._copy(disk)))
## The keys are one table for the whole program, so the tests put them as they were.
func _keys() -> Array: return [Binds.own.duplicate(), Binds.second.duplicate(), Binds.pads.duplicate(true)]
func _done(keys: Array) -> void: Binds.own = keys[0]; Binds.second = keys[1]; Binds.pads = keys[2]; for g: Node in games: g.free()

func test_settings_of_two_games() -> void:
	var keys := _keys(); games = []
	var disk := file({me = {achievements = {old = "2026-01-01"}}}); var a := game(disk); var b := game(disk)
	a.achievements.one = "2027-01-02"; a.achievements.both = "2027-01-05"; a.v.fov = 90; a.v.sens = 2.0; a.v.music = 0.1
	b.achievements.two = "2027-01-03"; b.achievements.both = "2027-01-04"; b.v.sfx = 0.2; b.v.music = 0.3
	disk = write(a, disk); disk = write(b, disk)
	var all: Dictionary = disk.get_value("me", "achievements")
	ok(all.keys().size() == 4 and all.has_all(["old", "one", "two", "both"]) and all.both == "2027-01-04", "achievements of both, the earlier time: %s" % [all])
	ok(b.achievements == all, "and the second knows of them")
	ok(disk.get_value("options", "fov") == 90 and disk.get_value("options", "sens") == 2.0 and disk.get_value("options", "sfx") == 0.2, "each keeps what it changed")
	ok(disk.get_value("options", "music") == 0.3, "both changed it: the one that writes last")
	ok(b.v.fov == 70, "nothing changes by itself in play")
	disk = write(b, disk); ok(disk.get_value("options", "fov") == 90, "and what was not taken in is not written back")
	disk = write(a, disk); ok(disk.get_value("options", "music") == 0.3 and disk.get_value("me", "achievements") == all, "what it did not change since is the other's now")
	a.v.fov = 70; disk = write(a, disk); ok(disk.get_value("options", "fov") == 70, "changed back is a change")
	# gathered things are joined
	a.profile.tips.append("a"); a.profile.used.map = 2; a.profile.used.build = 1; a.profile.scenes.append("x"); a.profile.planets += 1
	b.profile.tips.append("b"); b.profile.used.map = 3; b.profile.scenes.append("y"); b.profile.planets += 1
	disk = write(a, disk); disk = write(b, disk)
	ok(disk.get_value("me", "tips") == ["b", "a"] and disk.get_value("me", "scenes") == ["y", "x"], "tips and scenes: %s %s" % [disk.get_value("me", "tips"), disk.get_value("me", "scenes")])
	ok(disk.get_value("me", "used") == {map = 3, build = 1} and disk.get_value("me", "planets") == 2, "the most of each use, and every garden: %s" % [disk.get_value("me", "used")])
	ok(b.profile.tips.has("a") and b.learnt("map"), "known in play too")
	disk = write(b, disk); disk = write(a, disk); ok(disk.get_value("me", "planets") == 2 and disk.get_value("me", "tips").size() == 2, "nothing twice")
	# the id that was there first
	a.profile.id = "aaaaaaaaaaaaaaaa"; b.profile.id = "bbbbbbbbbbbbbbbb"; disk = write(a, disk); disk = write(b, disk); ok(disk.get_value("me", "id") == "aaaaaaaaaaaaaaaa" and b.profile.id == "bbbbbbbbbbbbbbbb", "the first id stays")
	_done(keys)

func test_settings_taken_away_stays_away() -> void:
	var keys := _keys(); games = []
	var disk := file({me = {favourites = ["wall", "hub"], pins = ["plate", "gear"], hidden = ["idle"], worlds = {sort = 0, opened = {Old = 1, Kept = 2}, order = ["Old", "Kept"]}}})
	var a := game(disk); var b := game(disk)
	a.profile.favourites = ["", "hub"]; a.profile.pins = ["gear"]; a.profile.hidden = []; a.profile.worlds.opened.erase("Old"); a.profile.worlds.order.erase("Old")
	disk = write(a, disk); b.profile.worlds.opened.New = 3; b.v.fov = 80; disk = write(b, disk)
	var w: Dictionary = disk.get_value("me", "worlds")
	ok(disk.get_value("me", "favourites") == ["", "hub"] and disk.get_value("me", "pins") == ["gear"] and disk.get_value("me", "hidden") == [], "the other does not bring them back")
	ok(w.opened == {Kept = 2, New = 3} and w.order == ["Kept"], "nor a forgotten world, and its own new one is there: %s" % [w])
	disk = write(b, disk); disk = write(a, disk); w = disk.get_value("me", "worlds"); ok(w.opened == {Kept = 2, New = 3}, "also later: %s" % [w])
	b.profile.worlds.opened.erase("New"); disk = write(b, disk); disk = write(a, disk); ok(disk.get_value("me", "worlds").opened == {Kept = 2}, "one that was only taken out here")
	_done(keys)

func test_settings_keys_of_two_games() -> void:
	var keys := _keys(); games = []; var none := {foot = {}, seat = {}, more = {}}
	var disk := file(); var a := game(disk); var b := game(disk)
	Binds.own = {jump = KEY_J}; Binds.pads = {foot = {a = "b", b = "a"}, seat = {}, more = {}}; disk = write(a, disk)
	Binds.own = {}; Binds.pads = none.duplicate(true); b.v.fov = 80; disk = write(b, disk)
	ok(disk.get_value("keys", "jump") == KEY_J and disk.get_value("pad", "foot/a") == "b", "the other game's keys stay")
	Binds.own = {jump = KEY_J}; Binds.pads = {foot = {a = "b", b = "a"}, seat = {}, more = {}}; disk = write(a, disk)
	Binds.own = {}; Binds.pads = none.duplicate(true); disk = write(a, disk)
	ok(not disk.has_section("keys") and not disk.has_section("pad"), "as it was: gone from the disk")
	disk = write(b, disk); ok(not disk.has_section("keys"), "and stays gone")
	Binds.own = {jump = KEY_U}; disk = write(b, disk); ok(disk.get_value("keys", "jump") == KEY_U, "changed here goes")
	_done(keys)

func test_settings_wrong_kind() -> void:
	var keys := _keys(); games = []
	var good := file({options = {fov = 100, preset = 2, auto = false, sens = 2.0}, me = {achievements = {one = "t"}, planets = 4, pins = ["gear"], used = {map = 3}}, card = {best = 2, name = "x"}})
	for bad: Variant in ["x", 5, NAN, INF, [], {}, true]:
		for at: Array in [["options", "fov"], ["options", "preset"], ["options", "auto"], ["options", "sens"], ["me", "achievements"], ["me", "name"], ["me", "planets"], ["me", "pins"], ["me", "used"], ["card", "best"], ["card", "name"]]:
			var bent := S._copy(good); bent.set_value(at[0], at[1], bad); var was: Variant = good.get_value(at[0], at[1])
			if S._right(bad, was): continue
			var had := game(bent, good); var now: Variant = had._now().get_value(at[0], at[1])
			ok(S._same(now, was), "%s = %s comes from the copy: %s" % [at, bad, now])
			ok(had.profile.planets == 4 and had.achievements == {one = "t"} and had.v.fov == 100 and had.card.best == 2, "and nothing else is lost with %s = %s" % [at, bad])
			had = game(bent); now = had._now().get_value(at[0], at[1])
			ok(S._right(now, was) and (at[0] != "me" or had.v.fov == 100), "without a copy %s = %s is as the game comes: %s" % [at, bad, now])
	var c := S._copy(good); c.set_value("me", "achievements", {"one": "t", "two": 2, 3: "t"}); ok(game(c).achievements == {one = "t"}, "only words for words among the deeds")
	c = S._copy(good); c.set_value("options", "fov", 80.0); c.set_value("options", "sens", 3); var g := game(c); ok(g.v.fov == 80 and g.v.sens == 3, "with a point or without")
	c = S._copy(good); c.set_value("options", "preset", 99); ok(game(c).preset == S.PRESETS.size() - 1, "no preset beyond the last")
	c = S._copy(good); c.erase_section_key("me", "achievements"); ok(game(c, good).achievements == {one = "t"}, "missing comes from the copy")
	g = game(good); var broken := S._copy(good); broken.set_value("me", "achievements", 5); broken.set_value("options", "fov", "x")
	var out := write(g, broken); ok(out.get_value("me", "achievements") == {one = "t"} and out.get_value("options", "fov") == 100, "a bad value on the disk costs nothing when writing")
	out = write(g, ConfigFile.new()); ok(out.get_value("options", "fov") == 100 and out.get_value("me", "planets") == 4 and out.get_value("me", "achievements") == {one = "t"}, "nor a file that is gone: %s" % [out.encode_to_text().left(200)])
	_done(keys)
