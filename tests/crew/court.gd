extends CrewScene
## Both stand in Og's court: the gate falls shut and he rises. The guest stands in a blow and is hurt, dashes through the same and is not, both see him do the
## same in the same place, the guest's blade takes from him, their game drops and they come back to the fight, he falls for both and both answer the vote.

static func world(b, id: String, q: Vector2) -> Vector3: return Vector3(q.x, Keeps.floor_y(b.w.terrain, id), q.y)
static func put(b, at: Vector3) -> void: b.w.player.pos = at; b.w.player.vel = Vector3.ZERO
## So many metres in front of his chair, towards the inner gate, and aside.
static func before(b, id: String, far: float, aside := 0.0) -> Vector3:
	var l := Keeps.all(id, "B"); var sum := Vector2.ZERO; for t: Vector2i in l: sum += KeepRules.spot(b.w.terrain, id, t)
	var seat := sum / l.size(); var to: Vector2 = (Keeps.frame(b.w.terrain, id) * (Keeps.pairs(id, "I")[0][0] as Vector2) - seat).normalized()
	return world(b, id, seat + to * far + to.orthogonal() * aside)
static func hp(b) -> float: return b.w.stat(b.w.my_id)[Rows.Crew.HP]
static func seen(b, id: String) -> Dictionary:
	for c: Dictionary in b.w.feature("captains").list.values(): if c.who == id: return c
	return {}
static func act_of(id: String) -> String:
	for n: String in Data.CAPTAINS[id].acts: var a: Dictionary = Data.CAPTAINS[id].acts[n]; if a.get("shape", [""])[0] == "arc" and a.shape[1] >= 3.0 and a.high != "ground": return n
	return ""
## Both walk into the court with the bars off, and wait until he stands.
static func open_host(b, id: String) -> Captains.Fight:
	var s: Sim = b.sim; var k = s.parts.keep.list[Keeps.IDS.find(id)]; s.parts.dev.still = false; k.bars = 3; s.parts.keep._show(k)
	b.keep("who", id); b.mark("come"); put(b, before(b, id, 7.0, -1.5)); await b.wait_mark("there")
	await b.until(func(): return k.shut, 10, "the inner gate to fall shut"); await b.until(func(): var f = s.parts.captains.fights.get(id); return f != null and f.act == "walk", 20, "%s to rise" % id)
	return s.parts.captains.fights[id]
static func open_guest(b) -> String:
	await b.wait_mark("come", 40); var id: String = b.kept("who"); put(b, before(b, id, 7.0, 1.5)); await b.wait(0.3); b.mark("there"); return id
## One blow of his at the guest, who stands or dashes. Gives nothing: the guest says what it cost.
static func blow_host(b, f: Captains.Fight, dash: bool) -> void:
	var s: Sim = b.sim; var p: Sim.P = s.players[b.friend()]; var act := act_of(f.id); s.parts.dev.still = true
	var to := p.p2() - f.e.pos; var far := minf(to.length(), 2.8); f.e.yaw = atan2(-to.x, -to.y)
	p.hp = Data.PLAYER_HP; b.keep("blow", [f.e.pos + to.normalized() * far, f.e.pos, act, dash]); b.mark("stand"); await b.wait_mark("set"); s.parts.captains.begin(f, act); await b.wait_mark("judged")
static func blow_guest(b, id: String) -> void:
	await b.wait_mark("stand"); var q: Array = b.kept("blow"); var a: Dictionary = Data.CAPTAINS[id].acts[q[2]]; var at := world(b, id, q[0]); put(b, at); await b.wait(1.0); var had := hp(b); b.mark("set")
	var end: float = b.now() + float(a.hit[-1]) + 1.0; var low := had
	while b.now() < end:
		put(b, at); b.w.player.dodge_t = 0.3 if q[3] else 0.0; low = minf(low, hp(b)); await b.get_tree().process_frame
	b.w.player.dodge_t = 0.0; var c := seen(b, id)
	b.ok(low >= had - 0.5 if q[3] else low < had - 5.0, "%s %s the guest %s: %.0f to %.0f" % [q[2], "passes" if q[3] else "strikes", "who dashes" if q[3] else "who stands", had, low])
	b.ok(not c.is_empty() and c.act == q[2] and Vector2(c.at.x, c.at.z).distance_to(q[1]) < 0.5, "%s: the guest sees him do %s at %s, he does it at %s" % [id, c.get("act"), c.get("at"), q[1]]); b.mark("judged")
## The guest's blade against him, until the host says enough.
static func strikes(b, id: String, n: int) -> void:
	Settings.put("blades", true); b.w.player.weapon = 1
	for i in n:
		var c := seen(b, id); if c.is_empty() or c.act == "fall": return
		var from: Vector3 = b.w.player.pos - c.at; from.y = 0; put(b, c.at + from.normalized() * 2.0)
		await b.look_at(c.at + Vector3.UP * 1.3); await b.click(); await b.wait(0.7)
static func hurt_host(b, f: Captains.Fight) -> void:
	b.sim.parts.dev.still = true; var had := f.e.hp; b.mark("strike"); await b.wait_mark("struck", 40); b.ok(f.e.hp < had - 1.0, "%s: the guest's blade takes from him: %.0f to %.0f" % [f.id, had, f.e.hp])
static func hurt_guest(b, id: String) -> void: await b.wait_mark("strike"); await strikes(b, id, 4); b.mark("struck")

func host(b) -> void:
	var s: Sim = b.sim; Settings.put("scenes", false); s.raid_t = Data.WRATH.never - 10.0; var g: int = b.friend(); s.parts.dev.god[b.w.my_id] = true
	await b.wait(1.0); var f: Captains.Fight = await open_host(b, "og")
	await blow_host(b, f, false); await blow_host(b, f, true); s.parts.dev.god[g] = true
	# walking: where the guest sees him is where he was a moment before
	s.parts.dev.still = false; var trail := []; var end: float = b.now() + 3.0
	while b.now() < end: trail.append([b.now(), f.e.pos, f.act]); await b.get_tree().process_frame
	b.keep("trail", trail); b.mark("trail"); await b.wait_mark("compared"); await hurt_host(b, f)
	# the guest's game drops in mid fight and joins again
	s.parts.dev.still = false; b.mark("drop"); await b.until(func(): return b.sim.players.size() == 2 and b.friend() != g and b.friend() != 0, 25, "the guest to come back"); g = b.friend(); s.parts.dev.god[g] = true; b.ok(s.parts.captains.fights.has("og"), "he is still awake, gate %s" % s.parts.keep.list[0].shut)
	await b.wait_mark("back", 30); f.e.hp = 30.0; await b.until(func(): return not s.parts.captains.fights.has("og"), 40, "him to fall")
	await b.until(func(): return s.parts.votes.now() != null, 5, "the question"); b.mark("vote"); Net.send("vote", ["keep_og", 0]); await b.until(func(): return s.parts.keep.list[0].stands == false, 70, "the keep to fall"); b.mark("fallen"); await b.wait_mark("end")

func guest(b) -> void:
	Settings.put("scenes", false); var id := await open_guest(b)
	await blow_guest(b, id); await blow_guest(b, id)
	await b.wait_mark("trail", 30); var trail: Array = b.kept("trail"); var c := seen(b, id); var here := Vector2(c.at.x, c.at.z); var at_time: float = b.now(); var best := INF; var lag := 0.0
	for q: Array in trail: var d: float = here.distance_to(q[1]); if d < best: best = d; lag = at_time - q[0]
	b.ok(best < 0.6, "walking, the guest sees him %.2f m off where he was %.2f s ago, act %s, the host said %s" % [best, lag, c.act, trail[-1][2]]); b.mark("compared")
	await hurt_guest(b, id)
	await b.wait_mark("drop"); var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; await b.wait(3.0)
	Net.join(Net.joined); await b.until(func(): return b.w != null and b.w.my_id != me, 25, "the new world"); await b.until(func(): return not seen(b, id).is_empty(), 10, "him to be seen by who joins in mid fight")
	await b.wait(1.0); c = seen(b, id); b.ok(c.act != "sit" and c.view.visible, "who joins sees him fight: %s" % c.act); b.ok(KeepWalls.of(b.w.terrain, id) != null, "and has the walls"); b.note("guest stands at %s, in the court %s" % [b.w.player.p2(), Keeps.here(b.w.terrain, b.w.player.p2())]); b.mark("back"); old.close()
	put(b, before(b, id, 6.0)); await strikes(b, id, 20); await b.until(func(): var q := seen(b, id); return q.is_empty() or q.act == "fall", 30, "him to be seen falling"); b.ok(true, "he falls for the guest")
	await b.wait_mark("vote"); await b.until(func(): return b.w.feature("votes").key == "keep_og", 5, "the question on the guest's screen"); b.ok(b.w.feature("votes").may, "the guest may answer"); Net.send("vote", ["keep_og", 0])
	await b.wait_mark("fallen", 75); await b.until(func(): return b.w.feature("keep").flags(id) & 1 == 0, 10, "the keep to fall for the guest"); b.ok(KeepWalls.of(b.w.terrain, id) == null, "no walls left for the guest"); b.mark("end")
