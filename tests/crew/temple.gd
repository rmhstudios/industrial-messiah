extends CrewScene
## The host places the temple, the guest reads its plans, chooses the gift and hands over the last of the goods. Both see it stand, both walk up its stair, and whoever
## comes back later finds it standing.

func _f(b) -> Feature: return b.w.feature("temple")
func _stands(b, n: int) -> bool: var f := _f(b); return f.stage == n and f._up.size() == n and f._firm == [n, 0, false]
func _in(b, q: Vector3) -> Vector3: return _f(b).site().data.xf * q
## Up the front stair, to a place in the court.
func _climb(b, x: float) -> void:
	var p: Player = b.w.player; await b.walk_to(_in(b, Vector3(x, 0, -19.0)), 1.0); await b.walk_to(_in(b, Vector3(x, 0, -11.0)), 0.8); await b.wait(0.4)
	var up: float = p.pos.y - _in(b, Vector3.ZERO).y; b.ok(p.grounded and absf(up - 0.9) < 0.1, "on the floor of the court: %.2f m" % up)

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var t: Temple = s.parts.temple; Stage.rich(s, 9, false); s.parts.land.fix(1.0); var c := Stage.temple(s, 0, 0.0, Vector2i(0, 24)); b.ok(c != null, "room for it"); s.emit.call("badd", [c.id, c.type, c.pos, c.rot, c.hp, "", ""], 0)
	t.have = Data.temple_cost(0, s.crew); t.have.steel -= 12; s.players[g].pack = {steel = 30, wire = 5}; t.haul = false; t._look(); await b.until(func(): return _f(b).stage == 0 and _f(b)._works != null and _f(b)._works.visible, 5, "the scaffolding"); b.ok(t.stage == 0 and t.next == "", "it waits for a gift and twelve of steel"); b.mark("site")
	await b.until(func(): return t.next == "feet", 40, "the guest to choose"); await b.until(func(): return t.stage == 1, 15, "the foundation"); b.ok(t.given == ["feet"] and s.players[g].pack == {steel = 18, wire = 5}, "with that gift, and the rest stays in the pack: %s %s" % [t.given, s.players[g].pack]); b.ok(s.mod("pace") > 1.0, "all are quicker")
	await b.until(func(): return _stands(b, 1), 6, "it to stand here"); await _climb(b, -1.0); b.mark("up"); await b.wait_mark("up", 30); var q: Vector3 = b.w.ents.people[g].pos; b.ok(absf(q.y - b.w.player.pos.y) < 0.15, "the guest stands as high: %.2f, %.2f" % [q.y, b.w.player.pos.y])
	b.mark("off"); await b.until(func(): return s.players.size() == 2 and b.friend() != g and b.friend() != 0, 30, "the guest to come back"); await b.wait_mark("back", 30)

func guest(b) -> void:
	await b.wait_mark("site", 30); await b.until(func(): return _f(b).site() != null and _f(b)._works != null and _f(b)._works.visible, 5, "the scaffolding"); var p: Player = b.w.player; var f := _f(b); var at := Temple.desk(f.site()); var o: Vector3 = _in(b, Vector3.ZERO)
	await b.walk_to(at + (at - Vector2(o.x, o.z)).normalized() * 2.4, 0.8); await b.look_at(Vector3(at.x, o.y + 1.1, at.y)); await b.until(func(): return p.target.get("use", "") == "plans", 3, "the words \"Read the plans\""); await b.press(KEY_E); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "temple", 2, "the plans")
	await b.click_on(Data.TEMPLE.gifts.feet.name); b.ok(f.next == "feet", "chosen at once here"); await b.click_on("Hand over your pack"); b.ok(b.w.my_stat()[Rows.Crew.PACK].get("steel", 0) == 18, "out of the pack at once: %s" % b.w.my_stat()[Rows.Crew.PACK]); await b.press(KEY_ESCAPE)
	await b.until(func(): return _stands(b, 1), 8, "it to stand here"); b.ok(f.given == ["feet"] and f.next == "" and f.have.is_empty(), "the same for both: %s" % [f.given]); await b.until(func(): return b.w.st.mods.get("pace", 1.0) > 1.0, 3, "the gift")
	await _climb(b, 1.0); b.mark("up"); await b.wait_mark("up", 30); await b.wait_mark("off", 20)
	var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; Net.join(Net.joined); await b.until(func(): return b.w != null and b.w.my_id != me, 20, "the new world"); b.ok(_stands(b, 1) and _f(b).given == ["feet"], "it stands from the first picture on"); b.mark("back"); await b.wait(0.2); old.close()
