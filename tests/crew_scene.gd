class_name CrewScene
extends RefCounted
## One scene for two players, see tests/crew.sh. tests/crew/NAME.gd extends this. Both parts run at the same time, each in its own game;
## `b` is the bot that plays, see tests/crew_bot.gd. They keep in step with b.mark("x") on one side and await b.wait_mark("x") on the other.

func host(_b) -> void: pass
func guest(_b) -> void: pass

# ---------------------------------------------------------------- the Behemoth and its deck
## A field where a shell can drive about: near a middle of one, on hills, but none it could not climb.
static func hills(s: Sim, room := 90.0) -> Vector2:
	var best := Vector2.INF; var most := 0.0
	for e in Data.ERGS.size(): for i in 24:
		var at := Data.erg_center(e) + Vector2.from_angle(i * 2.4) * i * 6.0; var lo := INF; var hi := -INF; var steep := 0.0; var h: float = s.terrain.height(at.x, at.y)
		for k in 48:
			var q := at + Vector2.from_angle(k * 2.4) * room * sqrt(k / 48.0); if s.terrain.is_rock(q.x, q.y): steep = INF; break
			var y: float = s.terrain.height(q.x, q.y); lo = minf(lo, y); hi = maxf(hi, y); steep = maxf(steep, absf(s.terrain.height(q.x + 36.0, q.y) - y)); steep = maxf(steep, absf(s.terrain.height(q.x, q.y + 36.0) - y))
		if steep < 10.0 and hi - lo > most and absf(h) < 1e3: most = hi - lo; best = at
	return best
## A shell with the host at its wheel. The serpents leave it alone.
static func shell(b, at: Vector2, yaw := 0.0) -> Sim.Ent:
	var e: Sim.Ent = b.sim.spawn("harvester", at, "behemoth"); e.maxhp = Data.GIANTS.behemoth.hp; e.hp = e.maxhp; e.quiet = 1e9; e.yaw = yaw; e.to = at; e.state = "idle"; return e
static func aboard_(b, e: Sim.Ent) -> void:
	var p: Player = b.w.player; b.put_at(e.pos + Vector2(cos(e.yaw), -sin(e.yaw)) * (Data.GIANTS.behemoth.half.x + 1.5)); await b.until(func(): return b.w.ents.view.has(e.id), 5, "the shell to be seen"); await b.wait(0.4); await b.press(KEY_E); await b.until(func(): return p.vehicle == e.id, 3, "the wheel")
## To the foot of its stair, up it and into the garden, all of it on foot.
static func climb(b, garden := Vector3(2.6, 0, 12)) -> void:
	var p: Player = b.w.player; var f = b.w.feature("village"); await b.until(func(): return b.w.ents.hull != 0 and b.w.ents.view.has(b.w.ents.hull) and b.w.ents.view[b.w.ents.hull].node != null, 10, "the shell"); await b.wait(0.5)   # first it is made, then it is put where it stands
	var id: int = b.w.ents.hull; var node: Node3D = b.w.ents.view[id].node; var foot := node.transform * Vector3(2.6, 0, 43); b.put_at(Vector2(foot.x, foot.z)); b.key(KEY_SHIFT, true)
	await b.until(func(): head(b, garden if p.on else Vector3(2.6, 0, 20)); b.key(KEY_W, true); return p.on == id and p.seat == Sim.WALKS and Deck.on_top(f.q) and flat(f.q, garden) < 1.0, 30, "the garden on its back"); b.key(KEY_W, false); b.key(KEY_SHIFT, false)
## When this machine heard nothing from somebody: ask with a moment of `now` whether it was in such a silence, or in the 0.4 s after it. It lets them
## go on as they went for 0.25 s and slides back afterwards, see NativeTrack, so how far off they are then says something about the line or a loaded
## machine, not about frames and seats. Ask only when all is over: that it was silent shows when the next word comes.
const SILENT := 0.333
static func now() -> float: return Time.get_ticks_usec() / 1e6
static func silences(who: int) -> Callable:
	var last := [-INF, now()]; var all := []
	Net.people.connect(func(l):
		for a in l: if a[0] == who and a[9] > last[0]:
			if now() - last[1] > SILENT: all.append([last[1], now() + 0.4])
			last[0] = a[9]; last[1] = now())
	return func(t: float) -> bool: return all.any(func(s): return t >= s[0] and t <= s[1])
static func flat(a: Vector3, c: Vector3) -> float: return Vector2(a.x - c.x, a.z - c.z).length()
## Your eyes to a place on it, as high up as you are: it leans, and 18 m up that shifts everything by some metres.
static func head(b, q: Vector3) -> void: var x: Transform3D = b.w.ents.view[b.w.ents.hull].node.transform; var d: Vector3 = x * Vector3(q.x, (x.affine_inverse() * b.w.player.pos).y, q.z) - b.w.player.pos; b.w.player.yaw = atan2(-d.x, -d.z)
static func on_hull(b, at: Vector3) -> Vector3: return (b.w.ents.view[b.w.ents.hull].node as Node3D).transform.affine_inverse() * at
