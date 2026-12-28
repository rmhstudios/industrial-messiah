extends CrewScene
## At dawn of the seventh day both are asked and both say yes. A smelter falls silent on both machines and the games open with Y. Then the
## guest would rather work on, both agree, and it goes on without a blessing.

func _day(b) -> Object: return b.w.feature("sabbath")
func _asked(b) -> bool: return b.w.feature("votes").hears()   # open, and long enough for a digit to count

func host(b) -> void:
	var s: Sim = b.sim; for k in Data.ITEMS: s.storage[k] = 1000
	for k in Data.TECHS: s.techs[k] = true
	load("res://tests/client_bot.gd").make_room(s); s.request(b.w.my_id, "build", ["smelter", Vector2i(8, 12), 0]); var m: Factory.B = s.fac.at(Vector2i(8, 12)); b.ok(m != null, "a smelter"); s.fac.set_recipe(m, "plate"); m.inv = {ore_fe = 5000}
	await b.until(func(): return not b.w.builds.active.is_empty(), 5, "it to run"); await b.wait_mark("runs", 5); s.days = 6; s.clock = 0.2698
	await b.until(func(): return _asked(b), 5, "the question"); b.ok(b.w.feature("votes")._title.text.begins_with("The seventh day. Let the machines rest 5 minutes"), b.w.feature("votes")._title.text); await b.press(KEY_1)
	await b.until(b.w.resting, 5, "the rest"); await _still(b); b.ok(s.resting() and s.parts.sabbath.time_left > Data.SABBATH.rest - 10.0, "%.0f s of it" % s.parts.sabbath.time_left); b.mark("rests")
	await b.until(func(): return _asked(b), 20, "to be asked again"); await b.press(KEY_1); await _over(b); b.ok(not s.parts.sabbath.blessed(), "nobody is blessed"); await b.wait_mark("works", 8)

func guest(b) -> void:
	await b.until(func(): return not b.w.builds.active.is_empty(), 8, "the smelter to run"); b.mark("runs"); await b.until(func(): return _asked(b), 8, "the question"); b.ok(not b.w.resting(), "a day like any other until then"); await b.press(KEY_1)
	await b.until(b.w.resting, 5, "the rest"); await _still(b); await b.wait_mark("rests", 5); b.ok(_day(b).rest > Data.SABBATH.rest - 15.0, "%.0f s of it" % _day(b).rest)
	await b.press(KEY_Y); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "games", 2, "the games"); await b.click_on("Work on"); await b.until(func(): return b.w.hud.win == null, 1, "the window to close")
	await b.until(func(): return _asked(b), Data.VOTE_SHOWN + 5.0, "the question, once the first outcome has been read"); b.ok(b.w.feature("votes")._title.text.begins_with("Work on, and lose"), b.w.feature("votes")._title.text); await b.press(KEY_1); await _over(b); b.mark("works")

func _still(b) -> void:
	await b.until(func(): return b.w.builds.active.is_empty(), 3, "the smelter to fall silent"); await b.until(func(): return b.w.sky.gold > 0.1, 3, "the light to turn"); b.ok(not _day(b).plate.visible, "no blessing yet")
func _over(b) -> void:
	await b.until(func(): return not b.w.resting(), 5, "the work to go on"); await b.until(func(): return not b.w.builds.active.is_empty(), 5, "the smelter to run again"); await b.wait(0.6); b.ok(not _day(b).plate.visible and _day(b).days == 0, "and no sun is hung up for it")
	await b.press(KEY_Y); await b.wait(0.2); b.ok(b.w.hud.win == null, "nor is there a game to call")
