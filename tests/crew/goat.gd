extends CrewScene
## A raid is lost, both lay it on the guest, who wears the horns until the next one is broken. Both read the same chronicle.

func _goat(b) -> Object: return b.w.feature("scapegoat")
func _last(b) -> String: var d: Array = b.w.feature("chronicles").days; return d[-1][1][-1] if d else ""

func host(b) -> void:
	await b.wait_mark("here"); var g: int = b.friend(); var who: String = b.sim.players[g].name; b.sim.happen("raid_lost"); await b.until(func(): return b.w.feature("votes").open_, 3, "the question"); await b.press(KEY_2)
	await b.until(func(): return _goat(b).who == who, 5, "horns on the guest"); await b.wait(0.2); b.ok(_goat(b).crowns.ids == [g] and _goat(b).crowns.at(g) != null, "they are to be seen on them"); b.ok(_goat(b).might() == 1.0, "and are no help to me")
	await b.wait_mark("worn"); b.sim.happen("raid_won"); await b.until(func(): return _goat(b).who == "", 3, "the horns to fall"); await b.wait(0.2); b.ok(_goat(b).shed.visible, "they fall from the guest"); b.ok(_last(b) != "", "it is told: " + _last(b)); b.mark(_last(b).md5_text())

func guest(b) -> void:
	b.mark("here"); await b.until(func(): return b.w.feature("votes").open_, 30, "the question"); await b.press(KEY_2); var me: String = b.w.my_stat()[1]
	await b.until(func(): return _goat(b).who == me, 5, "the horns"); await b.wait(0.2); b.ok(_goat(b).might() == Data.GOAT.might, "my blows count for more"); b.ok(_goat(b).own.visible == b.w.player.inside(), "I see their tips when I look through my own eyes"); b.mark("worn")
	await b.until(func(): return _goat(b).who == "" and _goat(b).shed.visible, 30, "the horns to fall"); b.ok(not _goat(b).own.visible and _goat(b).might() == 1.0, "and that is that"); await b.until(func(): return b.heard(_last(b).md5_text()), 5, "both to have the same line")
