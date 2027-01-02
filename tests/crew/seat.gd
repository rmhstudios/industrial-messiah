extends CrewScene
## The guest sits on the harvester the host drives. Both see them on the seat the whole way, then they get off by themselves.

const WAY := 30.0
## How far somebody is drawn from where the seat of the harvester `id` is drawn. Both on this machine.
func _off(b, who: int, id: int) -> float:
	var node: Node3D = b.w.ents.view[id].node; return (node.transform * (EntView.SEATS.harvester[0] as Transform3D).origin).distance_to(b.w.ents.people[who].at)

func host(b) -> void:
	var g: int = b.friend(); var h: Sim.Ent = b.sim.spawn("harvester", b.w.player.p2() + Vector2(9, 0)); h.maxhp = 600.0; h.hp = 600.0
	await b.until(func(): return b.w.ents.view.has(h.id), 3, "the harvester to be seen"); await b.walk_to(h.pos, 7.0); await b.press(KEY_E); b.ok(b.w.player.vehicle == h.id, "at the wheel")
	b.ok(b.sim.seats.hold(b.sim.players[g], h.id, 0), "there is a seat for the guest"); await b.wait_mark("seated"); await b.until(func(): return b.w.ents.people[g].on == h.id, 3, "the guest to be seen on the seat")
	var from := h.pos; var far := [0.0]; b.key(KEY_W, true)
	await b.until(func(): far[0] = maxf(far[0], _off(b, g, h.id)); return h.pos.distance_to(from) > WAY, 20, "%d m on the harvester" % WAY)
	b.key(KEY_W, false); b.ok(far[0] < 1.0, "the guest stays on the seat: %.2f m off at most" % far[0]); b.mark("there")
	await b.wait_mark("walked"); var p: Sim.P = b.sim.players[g]; b.ok(p.on == 0, "the guest is off")
	await b.until(func(): var d := p.p2().distance_to(h.pos); return d > 9.0 and d < 14.0 and b.w.ents.people[g].at.distance_to(p.pos) < 1.0, 3, "the guest to stand 5 m beside the harvester")

func guest(b) -> void:
	var p: Player = b.w.player; await b.until(func(): return p.on > 0, 60, "a seat"); var id := p.on; await b.until(func(): return b.w.ents.view.has(id), 3, "the harvester to be seen"); await b.wait(0.2); b.mark("seated")
	var far := [0.0]; var from := p.p2(); await b.until(func(): far[0] = maxf(far[0], maxf(_off(b, b.w.my_id, id), p.pos.distance_to(b.w.ents.people[b.w.my_id].at))); return b.heard("there"), 30, "the host to have driven")
	b.ok(far[0] < 1.0, "on the seat the whole way: %.2f m off at most" % far[0]); b.ok(p.p2().distance_to(from) > WAY - 5.0, "it came along: %.0f m" % p.p2().distance_to(from))
	await b.press(KEY_E); b.ok(p.on == 0, "off at once"); await b.until(func(): return p.grounded, 3, "ground under the feet")
	var at := p.p2(); var away: Vector2 = (at - b.w.ents.view[id].pos).normalized(); await b.walk_to(at + away * 5.0); b.ok(p.p2().distance_to(at) > 3.5, "walked %.1f m" % p.p2().distance_to(at)); b.mark("walked")
