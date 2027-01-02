extends CrewScene
## A raid is lost and both lay it on the host, who wears the horns until the next one is over. Digits are votes only while the question
## can be answered. Both read the same at dusk, which takes half a minute. All waits of a side together are less than a game has.

func _goat(b) -> Object: return b.w.feature("scapegoat")
func _book(b) -> Object: return b.w.feature("chronicles")
func _asked(b) -> bool: return b.w.feature("votes").open_
func _last(b) -> String: var d: Array = _book(b).days; return d[-1][1][-1] if d else ""
## Dusk adds its lines after those about the goat, so the last one is only read by whoever reads what dusk said.
func _read(b) -> bool: return _book(b)._label.visible and _book(b)._label.text == _last(b)
## Everything the newest day says, as one word that fits into a mark.
func _sum(b) -> String: var d: Array = _book(b).days; return str(d[-1]).md5_text() if d else ""

func host(b) -> void:
	await b.wait_mark("here", 5); var s: Sim = b.sim; s.start_raid(0); s.raid.t = 1e9; for i in 9: s.happen("lost", "", ["wall"])
	b.mark("raid"); await b.wait_mark("armed", 5); b.ok(not _asked(b) and s.parts.votes.now() == null, "nobody is asked while the raid is on"); s.end_raid(false)
	await b.until(func(): return b.w.feature("votes").hears(), 3, "the question"); await b.press(KEY_1); b.ok(b.w.player.weapon == 0, "a voice, and no sword"); var me: String = b.w.my_stat()[Rows.Crew.NAME]
	await b.until(func(): return _goat(b).who == me, 5, "the horns"); await b.wait(0.2); b.ok(_goat(b).might() == Data.GOAT.might, "my blows count for more"); b.ok(_goat(b).own.visible == b.w.player.view.inside(), "I see their tips when I look through my own eyes")
	await b.wait_mark("seen", 8); s.start_raid(0); s.end_raid(true); await b.until(func(): return _goat(b).who == "", 3, "the horns to fall"); await b.wait(0.2); b.ok(_goat(b).shed.visible and not _goat(b).own.visible and _goat(b).might() == 1.0, "they fall, and that is that"); b.ok(s.parts.votes.now() == null, "no blame for a raid that was borne"); b.ok(_last(b) != "", "it is told: " + _last(b))
	var had: int = _book(b).days[-1][1].size(); s.clock = 0.7499; await b.until(func(): return _book(b).days[-1][1].size() > had, 5, "dusk"); b.ok(_book(b).days.size() == 1, "all of it one day: %s" % [_book(b).days[-1][1]]); b.mark(_sum(b)); b.ok(_book(b).days == s.parts.chronicles.days, "the client has what the host wrote")
	await b.until(_read.bind(b), 40, "the last line of the evening to be read"); await b.wait_mark("read", 6); s.happen("rank", "", [2]); await b.wait_mark("done", 8); b.ok(_book(b).pages.is_empty() and _book(b)._due.is_empty(), "no graphics card, no page, no trouble")

func guest(b) -> void:
	var p: Player = b.w.player; b.mark("here"); await b.wait_mark("raid", 8); await b.press(KEY_2); b.ok(p.weapon == 2, "in the raid a digit is a tool"); await b.press(KEY_3); b.ok(p.weapon == 0, "and hands"); b.mark("armed")
	await b.until(func(): return b.w.feature("votes").hears(), 5, "the question"); await b.press(KEY_1); b.ok(p.weapon == 0 and b.w.feature("votes").picked == 0, "the first digit is a voice, and no sword"); await b.press(KEY_2); b.ok(p.weapon == 2, "the next is a tool again")
	var g: int = b.friend(); var who: String = b.w.feature("votes").options[0]; await b.until(func(): return _goat(b).who == who, 3, "horns on the host"); await b.wait(0.3); b.ok(_goat(b).worn.ids == [g] and _goat(b).worn.at(g) != null and _goat(b).worn.all_of[0][0].visible_instance_count == 1, "they are to be seen on them"); b.ok(_goat(b).might() == 1.0, "and are no help to me")
	var named: Array = b.w.feature("votes")._told; b.ok(named.size() == 3 and named[0].size() == 2 and named[1].is_empty(), "everybody reads who voted for whom: %s" % [named]); b.mark("seen")
	await b.until(func(): return _goat(b).who == "" and _goat(b).shed.visible, 8, "the horns to fall"); await b.until(func(): return _sum(b) != "" and b.heard(_sum(b)), 8, "both to have the same words for the day"); await b.until(_read.bind(b), 40, "the last line of the evening to be read"); b.mark("read")
	var said := [0]; var hear := func(m: String, _d: Variant) -> void: if m == "page": said[0] += 1
	Net.message.connect(hear); await b.until(func(): return said[0] > 0, 8, "the great moment"); await b.wait(0.5); b.ok(_book(b).pages.is_empty(), "without a graphics card there is no page of it"); b.mark("done")
