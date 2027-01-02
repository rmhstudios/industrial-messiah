class_name EntView
extends Node3D
## Harvesters, wheels of eyes, worms, raiders, guards and other players. NativeTrack plays back what others move.

const WR := 5.34   ## how thick a worm is
var w; var _waves: Array[Vector4] = []; var view := {}; var people := {}; var worm_mm: MultiMeshInstance3D; var worms := NativeWorms.new(); var stamp_t := 0.0; var corpses: Array = []; var now := 0.0; var beat := NativeBeat.new(); var fallen := {}; var last_stamp := -1.0; var _parts := 0; var _seen := {}   ## beat: the server's clock. fallen: enemies you cut down before the server said so

var _cranes := {}   ## flying cranes that wait for work
var ride := NativeRide.new()   ## how vehicles move and hang on their springs

func _ready() -> void:
	ride.setup(w.terrain.nat); worms.setup(w.terrain.nat); worm_mm = Mats.multi(Mats.model("serpent_seg")[0].mesh, NativeWorms.RINGS); worm_mm.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 300, 2400)); add_child(worm_mm)

## Things the server moves, once per tick. A big raid comes in several parts.
func snapshot(stamp: float, es: Array, _part: int, parts: int) -> void:
	beat.heard(stamp); var steered_id: int = steered(); if stamp != last_stamp: last_stamp = stamp; _parts = 0; _seen = {}
	_parts += 1
	for a in es:
		var id: int = a[Rows.Ent.ID]; _seen[id] = true; if fallen.has(id): continue
		var e: Dictionary = view.get(id, {}); if e.is_empty(): e = make(a); view[id] = e; e.track = NativeTrack.new(); e.track.seat(beat, _p3(a), a[Rows.Ent.YAW])
		e.srv = Vector2(a[Rows.Ent.X], a[Rows.Ent.Z]); e.srv_yaw = a[Rows.Ent.YAW]; e.hp = a[Rows.Ent.HEALTH]; e.driver = a[Rows.Ent.DRIVER]; e.hopper = a[Rows.Ent.HOPPER]; e.flag = a[Rows.Ent.FLAG]; e.auto = a[Rows.Ent.AUTO]; e.house = a[Rows.Ent.HOUSE]; e.route = a[Rows.Ent.T]; e.fresh = true; if id != steered_id or e.kind == "harvester":
			if id == steered_id and not aloft(e) and a[Rows.Ent.HIGH] > 0.0 and a[Rows.Ent.HIGH] <= 1.0: e.track.seat(beat, place_of(e), e.yaw)
			e.x = a[Rows.Ent.HIGH]
		if a[Rows.Ent.STATE] == "thrown": _flown(e, a[Rows.Ent.T], stamp)
		elif e.has("flew") and not e.has("down"): e.down = stamp
		if e.state != a[Rows.Ent.STATE] and now > e.get("sure", 0.0): e.state = a[Rows.Ent.STATE]; e.t = a[Rows.Ent.T]
		if id == steered_id and not aloft(e):
			e.driver = w.my_id; if e.kind == "worm": e.state = "ride"
		elif e.get("hold", 0.0) > 0.0 and a[Rows.Ent.DRIVER] == w.my_id: e.driver = 0   # you let go, the server does not know yet
		elif _by_player(e): pass
		else: e.hold = 0.0; e.track.follow(beat, place_of(e), e.yaw); e.track.push(stamp, _p3(a), a[Rows.Ent.YAW])
	if _parts == parts: for id in view.keys(): if not _seen.has(id): drop_view(view[id]); view.erase(id)
	for id in fallen.keys(): if now > fallen[id]: fallen.erase(id)
func _p3(a: Array) -> Vector3: return Vector3(a[Rows.Ent.X], a[Rows.Ent.HIGH] if a[Rows.Ent.KIND] in Data.FLIES or a[Rows.Ent.STATE] == "seized" else (SimAirlift.rise(a[Rows.Ent.SUB], a[Rows.Ent.HIGH]) if a[Rows.Ent.KIND] == "harvester" else (w.terrain.height(a[Rows.Ent.X], a[Rows.Ent.Z]) if a[Rows.Ent.KIND] == "enemy" else 0.0)), a[Rows.Ent.Z])   # a raider can be lifted off the ground
func place_of(e: Dictionary) -> Vector3: return Vector3(e.pos.x, e.x if e.kind in Data.FLIES else (e.get("up", ground(e.pos)) if e.kind == "enemy" else e.get("air", 0.0)), e.pos.y)
## How far somebody on foot is from the side of a vehicle.
func gap(e: Dictionary, p: Vector2) -> float: return SimCrawlers.gap(e.kind, e.sub, e.pos, e.get("yaw", 0.0), p)
## Every other vehicle on the ground that the one of this id could run into, for `Tracks.step`.
func hulls(id: int) -> PackedFloat32Array:
	var r := PackedFloat32Array(); var me: Dictionary = view.get(id, {}); if me.is_empty(): return r
	for e: Dictionary in view.values():
		if e.id != id and grounded(e) and not (e.kind == "wreck" and int(e.hopper) == id) and e.pos.distance_to(me.pos) < 100.0: Tracks.pack(r, e.pos, e.yaw, Tracks.half(e.kind, e.sub))
	return r
func grounded(e: Dictionary) -> bool: return e.sub not in Data.LENT and (e.kind == "harvester" and not aloft(e) and e.state != "thrown" or e.kind == "wreck" or e.kind in ["thopter", "dove", "eagle"] and e.x < w.fac.floor_at(e.pos, w.terrain.height(e.pos.x, e.pos.y)) + 0.5)
## The giant a call for the airlifter means: the one you drive, else the one with a worm close by, else the nearest out on the sand.
func pick() -> Dictionary:
	var best := {}; var least := INF; var me: Vector2 = w.player.p2(); var worms_ := view.values().filter(func(o): return o.sub == "old" and o.state == "approach")
	for e in view.values():
		if not Data.GIANTS.has(e.sub) or aloft(e) or e.x > 1.0: continue
		var q: float = e.pos.distance_to(me); if e.id == steered(): return e
		if w.terrain.is_rock(e.pos.x, e.pos.y): q += 1e5
		elif not worms_.any(func(o): return o.pos.distance_to(e.pos) < 500.0): q += 1e4
		if q < least: least = q; best = e
	return best
## What this player steers right now. Nothing from outside may move it.
func steered() -> int: return 0 if w.player.puppet else (w.player.vehicle if w.player.vehicle else w.player.worm)
## Hanging under a liftwing. A giant that still waits for its airlifter counts down from 2 to 1 instead.
func aloft(e: Dictionary) -> bool: return e.kind == "harvester" and e.get("x", 0.0) > 0.0 and e.x <= 1.0
## What an own vehicle in the air shows comes from the host.
func high(e: Dictionary) -> float: var by := carrier(e); return maxf(0.0, by.x - ground(e.pos)) if by.get("dock", 0.0) >= 1.0 else float(e.get("air", 0.0))
func _by_player(e: Dictionary) -> bool:
	if e.driver == 0 or aloft(e): return false
	var p: Dictionary = people.get(e.driver, {}); return not p.is_empty() and p.stamp > 0.0 and e.id in [p.vehicle, p.worm]
## You let go of a vehicle or worm: from here on it moves as the server says, starting where you left it.
func release(id: int) -> void: var e: Dictionary = view.get(id, {}); if e: e.hold = 3.0; e.driver = 0; e.track.seat(beat, place_of(e), e.yaw)

var hull := 0   ## the Behemoth, there is one at most
## What the track of somebody counts from: the hull they walk about on, or 0 for the ground.
static func frame(on: int, place: int) -> int: return on if on > 0 and place == Sim.WALKS else 0
## The same for a place: from the world into the frame of that hull. A hull that is not here leaves it as it is.
func _into(k: int, at: Vector3, yaw: float) -> Array: var n: Node3D = view.get(k, {}).get("node") if k else null; return [n.transform.affine_inverse() * at, yaw - n.transform.basis.get_euler().y] if n else [at, yaw]

## People and what they steer, each on the clock of their own machine.
func crowd(ps: Array) -> void:
	var seen := {}; var steered_id := steered()
	for a in ps:
		var id: int = a[Rows.Person.PEER]; seen[id] = true; var p: Dictionary = people.get(id, {})
		if p.is_empty(): p = {fig = w.figs.nat.spawn(0, 1.0), pos = a[Rows.Person.POS], yaw = a[Rows.Person.YAW], look = a[Rows.Person.LOOK], shield = null, spd = 0.0, vel = Vector3.ZERO, tag = null, beat = NativeBeat.new(), track = NativeTrack.new(), on = 0, seat = 0, frame = frame(a[Rows.Person.ON], a[Rows.Person.SEAT])}; people[id] = p; dress(id); p.track.seat(p.beat, a[Rows.Person.POS], a[Rows.Person.YAW])
		var late: bool = a[Rows.Person.ON] == -w.my_id and w.player.vehicle != 0 and not w.player.puppet   # you got in, the host has yet to hear
		if (id != w.my_id or w.player.puppet) and not late:
			var on: int = a[Rows.Person.ON]; var place: int = a[Rows.Person.SEAT]; var c: Array = claims.get(id, [])
			if c and (now > c[2] or on == c[0] and c[3]): claims.erase(id)
			elif c: on = c[0]; place = c[1]   # you did it, the host has yet to hear
			var k := frame(on, place)
			if k != p.frame: var q := _into(k, p.get("at", p.pos), p.yaw); p.track.enter(p.beat, q[0], a[Rows.Person.POS] if frame(a[Rows.Person.ON], a[Rows.Person.SEAT]) == k else q[0], q[1]); p.frame = k   # onto the deck and off it, from where you saw them last
			elif p.on and on == 0: p.track.seat(p.beat, p.get("at", p.pos), p.yaw)   # they walk on from where you saw them sit
			p.on = on; p.seat = place
		p.pitch = a[Rows.Person.PITCH]; p.anim = a[Rows.Person.ANIM]; p.vehicle = a[Rows.Person.VEHICLE]; p.worm = a[Rows.Person.WORM]; p.dead = a[Rows.Person.DEAD]; p.sh = a[Rows.Person.SHIELD]; p.stamp = a[Rows.Person.STAMP]; p.look = a[Rows.Person.LOOK]; p.eyes = a[Rows.Person.LOOK]; if id != w.my_id: p.arm = a[Rows.Person.ARM]; p.only = a[Rows.Person.ONLY]
		if id == w.my_id or a[Rows.Person.STAMP] <= 0.0 or late: continue
		p.beat.heard(a[Rows.Person.STAMP]); if frame(a[Rows.Person.ON], a[Rows.Person.SEAT]) == p.frame: p.track.push(a[Rows.Person.STAMP], a[Rows.Person.POS], a[Rows.Person.YAW])   # else it is from before they changed over
		var e: Dictionary = view.get(p.vehicle if p.vehicle else p.worm, {})
		if e and e.id != steered_id and e.driver == id and _by_player(e): e.track.follow(p.beat, place_of(e), e.yaw); e.track.push(a[Rows.Person.STAMP], Vector3(a[Rows.Person.STEER].x, a[Rows.Person.STEER].y if e.kind in Data.FLIES else 0.0, a[Rows.Person.STEER].z), a[Rows.Person.STEER_YAW])
	for id in people.keys(): if not seen.has(id): _let(people[id].fig); if people[id].shield: people[id].shield.queue_free()
	for id in people.keys(): if not seen.has(id): people.erase(id)

## Lifting somebody or letting go of them is seen at once. The host has 0.6 s to say the same, else it did not happen.
var claims := {}   ## peer -> [on, seat, until when, does the first snapshot that says so end it]
func claim(id: int, on: int, place := 0, at := Vector3.INF) -> void:
	var p: Dictionary = people.get(id, {}); if p.is_empty(): return
	claims[id] = [on, place, now + 0.6, not claims.has(id)]; p.on = on; p.seat = place   # one claim after another: an old snapshot may agree by chance
	var k := frame(on, place); if on == 0 or k: var q := _into(k, at if at.is_finite() else p.get("at", p.pos), p.yaw); p.frame = k; p.track.seat(p.beat, q[0], q[1])
## Whom you carry, or 0.
func load_() -> int:
	for id in people: if people[id].on == -w.my_id: return id
	return 0
## Puts on what someone has chosen.
func dress(id: int) -> void: if people.has(id): w.figs.wear(people[id].fig, World.mine() if id == w.my_id else Look.clean(w.looks.get(id)), id)
func _let(f: int) -> void: w.figs.undress(f); w.figs.nat.release(f)

## Your blow, judged by what you see and by the same rules as the host's. Shows the result and returns the ids for the host. blow: 0 1 2 quick, 3 heavy.
func cut(heavy: bool, yaw: float, weapon := "sword", blow := -1) -> Array:
	if blow < 0: blow = 3 if heavy else 0
	var o: Vector2 = w.player.p2(); var f := Vector2(-sin(yaw), -cos(yaw)); var ids := []; turned = []
	var arms: Feature = w.feature("arms"); var tier: int = arms.tier(w.my_id, weapon); var num: int = Data.WEAPONS[weapon].num
	var floor_y: float = w.player.pos.y - Data.VILLAGE.below; var dmg: float = Arms.hit(weapon, tier, blow) * w.feature("scapegoat").might() * w.feature("farm").might() * w.feature("prayer").might() * w.gift("might")
	var ctx := {from = o, run = w.player.ground_speed > 4.0, parried = now - w.player.blade.parried_at <= Data.ARMS.after, imbues = arms.imbues(w.my_id, weapon)}
	for e in view.values():
		var d: Vector2 = e.pos - o; var width: float = Data.ENEMIES[e.sub].get("girth", 0.0) if e.kind == "enemy" else 0.0; var far := d.length() - width
		if e.kind == "worm" and e.state in ["circle", "emerge"] and far < 13.0: ids.append(e.id); w.effect("hit", w.terrain.at(o + d.limit_length(3.0)) + Vector3.UP * 1.2, e.id)
		if e.kind != "enemy" or ground(e.pos) < floor_y or e.state == "seized" or not KeepWalls.clear(w.terrain, w.player.pos, e.pos) or not Arms.met(weapon, blow, o, yaw, e.pos, width): continue
		ids.append(e.id); var at: Vector3 = w.terrain.at((e.pos as Vector2).move_toward(o, width)) + Vector3.UP * 1.2
		e.heart = 0.0 if e.flag else 1.0; var was: String = e.state; var by := Arms.meet(e, weapon, blow, ctx, was == "guard", now); if e.state != was: e.sure = now + 0.4
		if by == "guard": turned.append(e.id); w.effect("block", w.terrain.at(e.pos), 0); Sfx.play(weapon + "_block", at); w.tempo.strike(0); continue
		if by: w.effect("shield", at, 0); continue
		w.effect("hit", at, e.id)
		var flesh: bool = e.sub not in ["", "drone", "cover", "works"] and not e.sub in CAPTAINS; if flesh: e.pos += f * (0.55 if heavy else 0.22)   # driven back
		var down := wound(e, dmg)
		if not flesh: continue
		if down: w.tempo.strike(2)
		else: w.tempo.land(num, mini(blow, 3))
	if w.feature("serpent").cut(o, yaw, weapon, blow): w.tempo.land(num, mini(blow, 3))
	return ids
## What your blow takes from a raider, as the host will count it. True: that was all they had, and you see them fall at once.
func wound(e: Dictionary, dmg: float) -> bool:
	if e.sub == "works": e.flash = 1.0; return false   # how much it takes goes by its field: the host says when it breaks
	if e.sub in CAPTAINS: e.flash = 1.0; return false   # only the host says that one has fallen
	var tough: float = Data.KEEPS.keeper if e.sub == "champion" and Keeps.here(w.terrain, e.pos) != "" else 1.0   # a keeper takes more than his sort, and he is not told apart from it
	e.hp -= dmg / (Data.ENEMIES[e.sub].hp * tough * (1.0 + w.st.level * 0.07) * (1.0 + 0.35 * (w.planet - 1))); e.flash = 1.0; if e.hp > 0.001: return false
	w.effect("death", w.terrain.at(e.pos), [e.id, e.sub, e.yaw]); fallen[e.id] = now + 1.5; drop_view(e); view.erase(e.id); return true
## A raider you struck with the jawbone: off to there, before the host has heard of it.
func toss(e: Dictionary, to: Vector2) -> void: e.state = "thrown"; e.t = 0.0; e.sure = now + Data.JAWBONE.air + 0.5; e.way = [e.pos, to]; e.toss = 0.0; e.mine = true; for k in ["next", "flew", "down", "high"]: e.erase(k)
## The host has them in the air, since `t` seconds. A second throw is the same state as the first, only the moment it began tells them apart.
## The first new one after your own blow is that blow, already seen: `flew`, and `down` is the moment from which they no longer do. Any other begins a flight: `next`.
func _flown(e: Dictionary, t: float, stamp: float) -> void:
	var anew: bool = stamp - t > e.get("born", -INF) + 0.05; if anew: e.born = stamp - t
	if anew and e.has("mine"): e.erase("mine"); e.flew = true
	elif anew: e.next = e.born
	if e.has("flew"): e.sure = now + 1.0
## The flight that began at `next` is reached: they are shown where they were a moment ago, so it begins here a moment later too. Until then the one
## before goes on, and what is left of its height sinks away on the new one.
func _take_off(e: Dictionary, dt: float) -> void:
	if e.has("way"): e.slip = e.way[0].lerp(e.way[1], clampf(e.toss / Data.JAWBONE.air, 0.0, 1.0)) - Vector2(e.track.pos.x, e.track.pos.z); e.sure = 0.0
	e.high = _arc(e, e.toss / Data.JAWBONE.air) if e.has("toss") else 0.0; e.toss = beat.t - e.next - dt; for k in ["next", "way", "mine", "flew", "down"]: e.erase(k)
func _arc(e: Dictionary, u: float) -> float: return 4.0 * 1.4 * u * (1.0 - u) + e.get("high", 0.0) * (1.0 - u) if u > 0.0 and u < 1.0 else 0.0
## How high they are on the way. Whoever you struck yourself is drawn where they will be, all others where the host saw them, and that a moment
## late. Down again before the host's own throw is over, which is so on every slow line, they lie there until it is.
func _tossed(e: Dictionary, dt: float) -> float:
	e.toss += dt; var u: float = e.toss / Data.JAWBONE.air
	if e.has("way"): e.pos = e.way[0].lerp(e.way[1], clampf(u, 0.0, 1.0))
	if u < 1.0: return _arc(e, u)
	if e.toss - dt < Data.JAWBONE.air: w.fx.burst("land", w.terrain.at(e.pos))
	if e.has("way"):
		if now < e.sure and beat.t < e.get("down", INF): return 0.0
		e.slip = e.way[1] - Vector2(e.track.pos.x, e.track.pos.z); e.sure = 0.0; for k in ["way", "mine", "flew", "down"]: e.erase(k)
	e.erase("toss"); return 0.0
var turned := []   ## whose guard turned your last blow, for the host: it takes your word for it
func parried(from: Vector2) -> void: for e in view.values(): if e.kind == "enemy" and e.pos.distance_to(from) < 2.0: SimFight.reel(e, true, now); e.sure = now + 0.4
## You draw back for a slow blow: whoever crouches before you steps out of its reach, by the same rule as in native/src/foes.rs. The host says so a moment later.
const LEAP := 0.4
func drawn(yaw: float) -> void:
	var o: Vector2 = w.player.p2(); var f := Vector2(-sin(yaw), -cos(yaw))
	for e in view.values():
		if e.kind != "enemy" or not e.auto or e.state != "walk": continue
		var d: Vector2 = e.pos - o; var far := d.length(); if far > 4.2 or far > 1.0 and f.dot(d / far) < 0.35: continue
		var to: Vector2 = NativeFoes.aside(o, e.pos, e.id, Data.FIGHT.aside) - e.pos; to = Jawbone.path(w.terrain, w.fac, e.pos, to.normalized(), to.length())[0]
		e.state = "aside"; e.t = 0.0; e.auto = false; e.sure = now + LEAP + 0.3; e.leap = [e.pos, to, 0.0]
## Where they are on that step. Seen a moment before the host's own, they stand at its end until that has caught up.
func _leaps(e: Dictionary, dt: float) -> void:
	var l: Array = e.leap; l[2] += dt; var there: Vector2 = e.pos; e.pos = l[0].lerp(l[1], minf(l[2] / LEAP, 1.0))
	if l[2] >= LEAP and (there.distance_to(l[1]) < 0.6 or l[2] > LEAP + 0.5) or e.state in ["thrown", "stagger"]: e.erase("leap"); e.slip = e.pos - there; e.pos = there   # `slip` puts them back and lets go

const CAPTAINS := ["og", "agag", "agag_shade", "nimrod", "tubal"]   ## not figures of the crowd
# `a`: a row of `Rows.Ent`.
func make(a: Array) -> Dictionary:
	var e := {id = a[Rows.Ent.ID], kind = a[Rows.Ent.KIND], sub = a[Rows.Ent.SUB], state = "", t = 0.0, pos = Vector2(a[Rows.Ent.X], a[Rows.Ent.Z]), yaw = a[Rows.Ent.YAW], house = a[Rows.Ent.HOUSE], fig = -1, firm = -1e9, row = 0, row_t = -1e9, heart = 1.0, cd = 0.0, owes = false, auto = false, flag = false, step = 0.0, flash = 0.0, spd = 0.0, node = null}
	match e.kind:
		"harvester":
			if Data.GIANTS.has(e.sub): _giant(e)
			else: _harvester(e)
		"airlifter": e.node = _build("airlifter"); e.dock = 0.0; e.let = 0.0; e.last = ""
		"thopter": e.node = Mats.node("thopter"); add_child(e.node); e.dust = w.fx.emitter("soft", 50, w.fx.proc(1.8, 1.4, Vector2(3, 8), Vector3(0, 0.1, 0), 88.0, Vector3(2, 0.1, 2), Vector3.ZERO, 2.4), 1.8); add_child(e.dust); e.dust.emitting = false
		"dove", "eagle": e.node = Mats.node(e.kind); add_child(e.node); e.dust = w.fx.emitter("soft", 40, w.fx.proc(1.6, 1.1, Vector2(2, 7), Vector3(0, 0.1, 0), 88.0, Vector3(1.6, 0.1, 1.6), Vector3.ZERO, 2.4), 1.6); add_child(e.dust); e.dust.emitting = false
		"boat": e.node = Mats.node("boat"); add_child(e.node)
		"worm":
			e.node = Node3D.new() if e.sub == "crooked" else Mats.node("serpent_head"); add_child(e.node); if e.sub == "crooked": worms.apart(e.id)   # the feature `brood` draws it over the same bones
			e.dust = w.fx.emitter("soil", 70, w.fx.proc(2.2, 1.9, Vector2(1.5, 5), Vector3.UP, 72.0, Vector3(5, 0.4, 5), Vector3(0.5, -3.0, 0.3), 2.0, 0.8), 2.2); e.dust.visibility_aabb = AABB(Vector3(-90, -10, -90), Vector3(180, 60, 180)); add_child(e.dust)
			var k := girth(e.sub); e.pour = w.fx.emitter("petal", 220, w.fx.proc(2.6, 0.95 * k, Vector2(0.3, 3.0), Vector3.DOWN, 80.0, Vector3(3.8, 1.8, 3.8) * k, Vector3(0.6, -7.0, 0.4), 1.0), 2.6); e.pour.visibility_aabb = AABB(Vector3(-30, -60, -30), Vector3(60, 80, 60)); e.pour.emitting = false; add_child(e.pour)
		"wreck": _wreck(e)
		"chariot", "ark": pass   # their features draw them
		"enemy" when e.sub in CAPTAINS: pass   # the feature `captains` draws him
		"enemy", "guard" when not e.sub in ["cover", "works"]:   # the features `raids` and `diggings` draw those
			e.fig = w.figs.nat.spawn(Figures.KIND.get(e.sub, 0), (1.18 if Figures.KIND.get(e.sub, 0) == 2 else 1.0) * (0.96 + 0.08 * fposmod(e.id * 0.618, 1.0)))
			if e.kind == "guard" and e.sub == "light": w.figs.wear(e.fig, Look.light(), "light")
			elif e.kind == "guard": _brother(e.fig, e.id)
			if e.kind == "enemy" and Data.ENEMIES[e.sub].shield: e.shield = bubble(Color(0.35, 0.55, 1.0) if e.sub == "duelist" else Color(1.0, 0.3, 0.15))
	return e
## How large a serpent of that kind is.
static func girth(sub: String) -> float: return Brood.girth(sub)
func bubble(c: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new(); m.mesh = Mats.model("shield")[0].mesh.duplicate(); var s := ShaderMaterial.new(); s.shader = load("res://shaders/shield.gdshader"); s.set_shader_parameter("noise_t", Mats.tex("noise")); s.set_shader_parameter("col", c); s.set_shader_parameter("power", 0.45); m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.scale = Vector3(0.62, 1.05, 0.62); add_child(m); return m
func _harvester(e: Dictionary) -> void:
	e.node = Mats.node("harvester"); add_child(e.node); e.vel = 0.0; e.odo = 0.0; _units(e)
	e.dust = w.fx.emitter("soft", 90, w.fx.proc(3.4, 1.9, Vector2(1.5, 5), Vector3(0, 1, 0.4), 62.0, Vector3(2.6, 0.2, 1.0), Vector3(0.8, 0.15, 0.5), 2.5), 3.4); e.node.add_child(e.dust); e.dust.position = Vector3(0, 0.6, -5.2)
	e.trail = w.fx.emitter("thin", 70, w.fx.proc(3.0, 1.6, Vector2(0.4, 1.6), Vector3.UP, 70.0, Vector3(2.9, 0.1, 3.0), Vector3(0.6, 0.1, 0.4), 2.4), 3.0); e.node.add_child(e.trail); e.trail.position = Vector3(0, 0.3, 2.5)
	e.smoke = w.fx.emitter("smoke", 34, w.fx.proc(2.8, 0.55, Vector2(2, 4), Vector3(0, 1, 0.3), 12.0, Vector3(1.1, 0.05, 0.1), Vector3(0.9, 0.3, 0.6), 2.8, 0.7), 2.8); e.node.add_child(e.smoke); e.smoke.position = Vector3(0, 6.6, 4.4)
	e.lamps = []
	for x in [-1.8, 1.8]: var l := SpotLight3D.new(); l.position = Vector3(x, 3.1, -4.2); l.rotation_degrees = Vector3(-12, 0, 0); l.spot_range = 45.0; l.spot_angle = 34.0; l.light_color = Color(1.0, 0.78, 0.5); l.light_energy = 0.0; l.spot_attenuation = 1.2; l.distance_fade_enabled = true; l.distance_fade_begin = 180.0; e.node.add_child(l); e.lamps.append(l)
## The four track units of a harvester. Each follows the ground under it, and the shader runs its plates round by the metres in the custom data.
const UNITS := [Vector3(-2.75, 0.62, -2.35), Vector3(2.75, 0.62, -2.35), Vector3(-2.75, 0.62, 3.05), Vector3(2.75, 0.62, 3.05)]; const LAP := 9.31858   ## LAP: metres once round, see tread() in surf.gdshaderinc
static func treads(node: Node3D) -> void:
	var one: MeshInstance3D = node.get_node("tread"); var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = one.mesh; m.instance_count = 4; m.custom_aabb = AABB(Vector3(-3.6, -0.8, -4.6), Vector3(7.2, 3.0, 10.0))
	for k in 4: m.set_instance_transform(k, Transform3D(Basis.IDENTITY, UNITS[k])); m.set_instance_custom_data(k, Color(0, 0, 0, 0))
	node.remove_child(one); one.free(); var i := MultiMeshInstance3D.new(); i.name = "tread"; i.multimesh = m; node.add_child(i)
func _units(e: Dictionary) -> void: e.units = e.node.get_node("tread").multimesh; e.run = [0.0, 0.0]; e.sag = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
## Moves each side by so many metres and lets every unit find its ground.
func _roll(e: Dictionary, left: float, right: float, dt: float, air: bool) -> void:
	e.run[0] = fposmod(e.run[0] + left, LAP); e.run[1] = fposmod(e.run[1] + right, LAP); var x: Transform3D = e.node.transform; var f := -x.basis.z; var k := 1.0 - exp(-dt * 14.0); var lean := asin(clampf(f.y, -1.0, 1.0))
	for i in 4:
		var y := -0.26; var tip := 0.0
		if not air: var o: Vector3 = x * (UNITS[i] - Vector3(0, 0.62, 0)); var a := ground(Vector2(o.x + f.x * 1.3, o.z + f.z * 1.3)); var b := ground(Vector2(o.x - f.x * 1.3, o.z - f.z * 1.3)); y = clampf((a + b) * 0.5 - o.y - 0.03, -0.30, 0.22); tip = clampf(atan2(a - b, 2.6) - lean, -0.22, 0.22)
		e.sag[i] = (e.sag[i] as Vector2).lerp(Vector2(y, tip), k if dt > 0.0 else 1.0); e.units.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, e.sag[i].y), UNITS[i] + Vector3.UP * e.sag[i].x)); e.units.set_instance_custom_data(i, Color(e.run[i & 1], 0, 0, 0))
## How far each track ran since the last frame: [left, right].
func _run(e: Dictionary, half: float) -> Vector2:
	var step: Vector2 = e.pos - e.get("tp", e.pos); var by: float = step.dot(Vector2(-sin(e.yaw), -cos(e.yaw))); var twist: float = angle_difference(e.get("ty", e.yaw), e.yaw) * half; e.tp = e.pos; e.ty = e.yaw; return Vector2(by - twist, by + twist) if step.length() < 4.0 else Vector2.ZERO
## An engine: hums while someone is at the wheel, labours when it speeds up, climbs or digs. 0 to 1, slow to follow. Shakes its hull a little. -> how much it shakes
func _engine(e: Dictionary, dt: float, on: bool) -> float:
	var push: float = clampf((e.spd - e.get("spd0", e.spd)) / maxf(dt, 0.001) * 0.25, 0.0, 0.5); e.spd0 = e.spd; var want := (0.22 + push + clampf(e.spd / 12.0, 0.0, 0.35) + (0.45 if e.flag else 0.0)) if on else 0.0
	e.load = lerpf(e.get("load", 0.0), minf(want, 1.0), 1.0 - exp(-dt * (3.0 if want > e.get("load", 0.0) else 1.2))); e.lit = move_toward(e.get("lit", 0.0), 1.0 if on else 0.0, dt * 2.2); return e.load
## The drum bites, slows, frees itself: never quite even.
func _drum(e: Dictionary, dt: float, dig: float, roll: float, heavy: float) -> void:
	var v := dig * (0.86 + 0.10 * sin(now * 2.3 + e.id) + 0.07 * sin(now * 5.1 + e.id * 2.0)) if e.flag else roll; e.drum_v = lerpf(e.get("drum_v", 0.0), v, 1.0 - exp(-dt * (heavy if v > e.get("drum_v", 0.0) else heavy * 0.6)))
## Running gear of the big crawlers: the wheels a track runs round [ahead, up, radius], from the front over the top, how far out it sits and half its width.
const TRACKS := {
	leviathan = {loop = [[15.2, 2.0, 1.74], [-15.2, 2.0, 1.74], [-13.4, 0.18, 0.98], [13.4, 0.18, 0.98]], half = 1.7, feet = Vector2(8.6, 14.0), pitch = 0.96, dust = Vector3(0, 1.0, -23.5), smoke = Vector3(0, 19.6, 13.2), lamp = Vector3(6.6, 5.5, -21.9)},
	behemoth = {loop = [[7.125, 1.875, 1.775], [-7.125, 1.875, 1.775]], half = 2.8, feet = Deck.FEET, pitch = 1.025, dust = Vector3(0, 1.0, -30.6), smoke = Vector3(0, 5.25, 36.3), lamp = Vector3(10.5, 6.75, -31.5)},
}
## Points along a track, one per plate: [ahead, up, angle, how far round]. The plates keep this order and slide along it.
static func lap(loop: Array) -> Curve2D:
	var c := Curve2D.new(); var n := loop.size()
	for i in n:
		var a: Array = loop[i]; var q: Array = loop[(i + 1) % n]; var o: Array = loop[(i + n - 1) % n]; var turn := func(u: Array, v: Array) -> float: var d := Vector2(v[0] - u[0], v[1] - u[1]); return d.angle() - acos((u[2] - v[2]) / d.length())
		var from: float = turn.call(o, a); var by := wrapf(turn.call(a, q) - from, 0.0, TAU); var k := maxi(2, ceili(by / 0.16))
		for j in k + 1: c.add_point(Vector2(a[0], a[1]) + Vector2.from_angle(from + by * j / k) * a[2])
	c.add_point(c.get_point_position(0)); return c
func _tracks(e: Dictionary) -> void:
	var d: Dictionary = TRACKS[e.sub]; e.lap = lap(d.loop); e.plates = []; e.turn = [0.0, 0.0]; e.spin = []; var pad: MeshInstance3D = e.node.get_node("pad"); var n := roundi(e.lap.get_baked_length() / d.pitch); pad.visible = false
	e.bogies = e.node.get_children().filter(func(q): return String(q.name).begins_with("bogie")).map(func(q): return [q, q.position])
	for i in 2: var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = pad.mesh; m.instance_count = n; e.plates.append(m)
	for q in e.bogies: var i := MultiMeshInstance3D.new(); i.multimesh = e.plates[int(q[1].x > 0.0)]; q[0].add_child(i)
	for q in e.node.get_children(): if String(q.name).begins_with("roll"): var b: Node3D = e.node.get_node("bogie" + String(q.name).get_slice("_", 0).trim_prefix("roll")); e.spin.append([q, int(q.position.x > 0.0)]); q.reparent(b)
	for i in 2: _plates(e, i, 0.0)
## Turns one side by so many metres.
func _plates(e: Dictionary, side: int, by: float) -> void:
	var c: Curve2D = e.lap; var all := c.get_baked_length(); var m: MultiMesh = e.plates[side]; var n := m.instance_count; e.turn[side] = fposmod(e.turn[side] - by, all); var b := PackedFloat32Array(); b.resize(n * 12)
	for i in n:
		var s := fposmod(e.turn[side] + all * i / n, all); var p := c.sample_baked(s); var q := c.sample_baked(fposmod(s + 0.2, all)) - c.sample_baked(fposmod(s - 0.2, all)); q = q.normalized()
		var k := i * 12; b[k] = 1.0; b[k + 5] = -q.x; b[k + 6] = q.y; b[k + 7] = p.y; b[k + 9] = -q.y; b[k + 10] = -q.x; b[k + 11] = -p.x
	m.buffer = b
	for q in e.spin: if q[1] == side: q[0].rotate_x(-by / 1.6)
## The big crawler. Its track units are parts of their own and follow the ground one by one.
func _giant(e: Dictionary) -> void:
	var d: Dictionary = TRACKS[e.sub]; e.node = Mats.node(e.sub); add_child(e.node); if e.sub == "behemoth": hull = e.id
	e.vel = 0.0; e.odo = 0.0; e.lamps = []; e.wait = 0.0
	e.dust = w.fx.emitter("soft", 170, w.fx.proc(5.0, 4.2, Vector2(2, 8), Vector3(0, 1, 0.5), 60.0, Vector3(6.5, 0.4, 2.0), Vector3(1.0, 0.1, 0.6), 2.6), 5.0); e.dust.position = d.dust
	e.trail = w.fx.emitter("thin", 120, w.fx.proc(4.5, 3.0, Vector2(0.4, 2.0), Vector3.UP, 75.0, Vector3(8.0, 0.1, 18.0), Vector3(0.7, 0.1, 0.4), 2.4), 4.5); e.trail.position = Vector3(0, 0.4, 0)
	e.smoke = w.fx.emitter("smoke", 90, w.fx.proc(6.0, 1.7, Vector2(3, 6), Vector3(0, 1, 0.3), 9.0, Vector3(3.6, 0.1, 4.0), Vector3(1.2, 0.4, 0.8), 3.2, 0.7), 6.0) if e.sub == "leviathan" else w.fx.emitter("soft", 190, w.fx.proc(7.0, 5.0, Vector2(4, 9), Vector3(0, 0.7, 1), 26.0, Vector3(6.0, 0.3, 0.6), Vector3(1.1, -0.1, 0.7), 2.8), 7.0); e.smoke.position = d.smoke
	for q in [e.dust, e.trail, e.smoke]: e.node.add_child(q); q.visibility_aabb = AABB(Vector3(-70, -25, -70), Vector3(140, 90, 140))
	for x in [-1.0, 1.0]: var l := SpotLight3D.new(); l.position = d.lamp * Vector3(x, 1, 1); l.rotation_degrees = Vector3(-11, 0, 0); l.spot_range = 95.0; l.spot_angle = 36.0; l.light_color = Color(1.0, 0.78, 0.5); l.light_energy = 0.0; l.spot_attenuation = 1.1; l.distance_fade_enabled = true; l.distance_fade_begin = 320.0; e.node.add_child(l); e.lamps.append(l)
	_tracks(e)
func drop_view(e: Dictionary) -> void:
	if e.kind == "worm" and e.state != "approach" and not e.has("gone") and worms.known(e.id): e.gone = 0.0; if e.state != "leave": e.state = "leave"; e.t = 0.0   # no serpent dies: it goes back into the ground
	if e.has("gone") and e.gone == 0.0: going.append(e); return
	if e.sub == "lent" and e.node: w.fx.burst("land", e.node.position); w.fx.burst("petals", e.node.position + Vector3.UP * 2.0)
	if _taken(e): e.node = null
	ride.forget(e.id); worms.forget(e.id)
	if e.get("lift"): _park(e)
	for k in ["node", "dust", "shield", "rope", "pour"]: if e.get(k): e[k].queue_free()
	if e.fig >= 0: _let(e.fig)
## The brothers are a dozen different men and women, and each stays who he or she is.
func _brother(f: int, id: int) -> void: w.figs.wear(f, Look.any(100 + id % 12), "brother %d" % (id % 12))
func died(id: int, sub: String, pos: Vector3, yaw: float) -> void:
	if sub in ["cover", "works"] or sub in CAPTAINS: return   # a captain stays lying where he fell, see the feature
	var f: int = w.figs.nat.spawn(Figures.KIND.get(sub, 0), 1.18 if Figures.KIND.get(sub, 0) == 2 else 1.0); if f >= 0 and view.has(id): w.figs.nat.adopt(f, view[id].fig)
	if f >= 0 and sub == "guard": _brother(f, id)
	if f >= 0: corpses.append([f, pos, yaw, 6.0, view.get(id, {}).get("house", 0)])
	if corpses.size() > 14: _let(corpses[0][0]); corpses.pop_front()

func ground(p: Vector2) -> float: return w.terrain.height(p.x, p.y)
func update(dt: float) -> void:
	var steered_id := steered(); beat.step(dt); for id in people: people[id].beat.step(dt)
	if _cranes.is_empty(): _cranes = {airlifter = [_build("airlifter")], liftwing = [_build("liftwing"), _build("liftwing")]}   # behind the loading cover
	now += dt; stamp_t += dt; var stamping := stamp_t > 0.12; if stamping: stamp_t = 0.0
	worms.begin(); _waves.clear(); var night: float = 1.0 - smoothstep(0.0, 0.25, w.sky.sun_dir().y);
	_night = night; _stamps = stamping; _rum = Vector4.ZERO; _late = {}
	for e in view.values():
		if e.id == steered_id and e.kind in Data.DRIVEN and not aloft(e): _late = e   # see wheel()
		else: _one(e, dt, night, stamping)
	_see_off(dt, stamping)
	var rings := worms.count(); worm_mm.multimesh.visible_instance_count = rings; if rings > 0: worm_mm.multimesh.buffer = worms.buffer()
	var seen: bool = not w.player.within; worm_mm.visible = seen; for e: Dictionary in view.values() + going: if e.kind == "worm" and e.node.visible != seen: for n: Node3D in [e.node, e.dust, e.pour]: n.visible = seen   # that room hangs where they pass on their way up and down
	var wn := _waves.size(); w.tv.mat.set_shader_parameter("wave_n", wn)
	if wn > 0: _waves.resize(4); w.tv.mat.set_shader_parameter("wave", _waves)
	for id in people: if id != w.my_id and not people[id].on: _up_person(id, people[id], dt)
	for i in range(corpses.size() - 1, -1, -1):
		var c: Array = corpses[i]; c[3] -= dt; w.figs.nat.put(c[0], c[1] - Vector3.UP * maxf(0.0, 1.5 - c[3]) * 0.4, c[2], c[2], Figures.DEAD, 0.0, 0.0, 0, c[4] + 1.0, 0.0); if c[3] <= 0.0: _let(c[0]); corpses.remove_at(i)

## What you drive is drawn after you have moved it and before the camera looks. A frame late, it would tremble in front of it at an uneven frame rate.
## The word beside one that waits for somebody.
static func offer(e: Dictionary) -> String:
	if e.kind == "boat": return "Row the boat"
	if Data.BIRDS.has(e.kind): return "Fly " + Data.BIRDS[e.kind].name.to_lower()
	return "Fly wheel of eyes" if e.kind == "thopter" else "Fly the cherub" if e.kind == "airlifter" else ("Drive %s" % e.sub if e.sub else "Drive harvester")
var _late := {}; var _night := 0.0; var _stamps := false; var _rum := Vector4.ZERO
func wheel(dt: float) -> void:
	if _late and view.has(_late.id): _one(_late, dt, _night, _stamps)
	_shove(dt); _carried(dt, false)
	RenderingServer.global_shader_parameter_set("rumble", _rum)
func _one(e: Dictionary, dt: float, night: float, stamping: bool) -> void:
	var cam: Vector3 = w.cam_pos()
	var old: Vector2 = e.get("was", e.pos); e.hold = maxf(0.0, e.get("hold", 0.0) - dt)
	if e.id != steered() or aloft(e):
		var played: Vector4 = (e.track as NativeTrack).play(dt); e.pos = Vector2(played.x, played.z); e.yaw = played.w
		if e.kind in Data.FLIES: e.x = played.y
		elif e.kind == "enemy": e.up = played.y
		elif e.kind == "harvester": e.air = played.y; if e.air > 0.0 or aloft(e): _steer(e, dt)
	elif e.get("air", 0.0) > 0.0: e.air = maxf(0.0, e.air - dt * 3.0)
	if e.has("leap"): _leaps(e, dt)
	e.was = e.pos; e.shown = e.yaw
	e.t += dt; e.spd = lerpf(e.spd, minf((e.pos - old).length() / maxf(dt, 0.001), 80.0 if Data.BIRDS.has(e.kind) else 40.0), 1.0 - exp(-dt * 8.0))
	match e.kind:
		"harvester":
			var big: bool = Data.GIANTS.has(e.sub); if big: _up_giant(e, dt, night, stamping)
			else: _up_harvester(e, dt, night, stamping)
			var d: float = cam.distance_to(e.node.position); var s := (0.9 if e.flag else (0.35 if e.spd > 1.0 else 0.0)) * (1.0 - d / (180.0 if big else 60.0)); if s > _rum.w: _rum = Vector4(e.node.position.x, e.node.position.y, e.node.position.z, s)
		"wreck": _up_wreck(e, dt)
		"chariot", "ark": pass
		"thopter": _up_thopter(e, dt)
		"airlifter": _up_airlifter(e, dt, night)
		"dove", "eagle": _up_bird(e, dt)
		"boat": w.feature("boats").draw(e, dt)
		"worm": _up_worm(e, dt, stamping)
		_: _up_fighter(e, dt, stamping)
func _up_harvester(e: Dictionary, dt: float, night: float, _stamping: bool) -> void:
	var lift := high(e); var work: bool = e.driver or e.auto; var shake := _engine(e, dt, work and lift < 0.5)
	var g := ground(e.pos); var rock := w.terrain.is_rock(e.pos.x, e.pos.y) as bool; var d := 0.010 * shake; var hum := Vector3(sin(now * 13.1 + e.id) * d, (sin(now * 17.0 + e.id * 3.0) + 0.6 * sin(now * 11.3)) * d, 0.0)
	if lift < 0.5: var on: Transform3D = ride.sit(e.id, e.pos, e.yaw, Vector2(3.0, 4.2), dt); e.node.transform = Transform3D(on.basis * Basis.from_euler(Vector3(sin(now * 9.7 + e.id) * d * 0.22, 0, sin(now * 14.3 + e.id) * d * 0.4)), on.origin + hum + Vector3.UP * lift)
	else: ride.forget(e.id); _hang(e, dt, lift, Vector2(3.0, 4.2), 1.0)
	var run := _run(e, 2.75) if lift < 0.5 else Vector2.ZERO; if w.cam_pos().distance_squared_to(e.node.position) < 90000.0: _roll(e, run.x, run.y, dt, lift >= 0.5)
	e.wait = _count(e.get("wait", 0.0), maxf(0.0, e.x - 0.86), dt / 22.0); _crane(e, dt, e.wait * 22.0, night)   # it needs three seconds to get there and hook on, see high
	_drum(e, dt, 7.0, minf(e.spd * 0.5, 1.6) if lift < 0.5 else 0.0, 2.0); e.node.get_node("drum").rotate_x(-e.drum_v * dt); e.dust.emitting = e.drum_v > 2.0 and lift < 0.5; e.dust.amount_ratio = clampf(e.drum_v / 4.5, 0.2, 1.0)
	e.trail.emitting = e.spd > 0.8 and lift < 0.5 and not rock; e.trail.amount_ratio = clampf(e.spd / 7.0, 0.15, 1.0); e.smoke.emitting = e.load > 0.05; e.smoke.amount_ratio = clampf(e.load, 0.1, 1.0)
	for l in e.lamps: l.light_energy = 7.0 * night * e.lit
	e.odo += e.spd * dt
	if e.odo > 0.55 and lift < 0.5:
		e.odo = 0.0; var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); var at := Vector3(e.pos.x, g, e.pos.y)
		if w.cam_pos().distance_to(at) < 90.0:
			for s in [-1, 1]: w.tv.stamp(at + r * s * 2.75 + f * 2.2, e.yaw, 0.52, 0.36, 0.16, 0.07); w.tv.stamp(at + r * s * 2.75 - f * 3.0, e.yaw, 0.52, 0.16, 0.10, 0.02)
			if e.flag: w.tv.stamp(at + f * 4.6, e.yaw, 2.7, 0.8, 0.34, 0.16)
		w.tv.scuff(at, 4.0, 0.10)

## Smoke that rises as a column, seen from afar: thick from the first metre, and nothing slows it down.
func _column() -> ParticleProcessMaterial:
	var p: ParticleProcessMaterial = w.fx.proc(16.0, 1.7, Vector2(4.2, 5.2), Vector3(0.05, 1, 0.02), 2.5, Vector3(0.5, 0.1, 0.5), Vector3(0.16, -0.05, 0.07), 3.8); p.damping_min = 0.0; p.damping_max = 0.0; p.lifetime_randomness = 0.15
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.0)); g.set_color(1, Color(1, 1, 1, 0.0)); g.add_point(0.02, Color(1, 1, 1, 1.0)); g.add_point(0.35, Color(1, 1, 1, 0.8)); g.add_point(0.7, Color(1, 1, 1, 0.35)); p.color_ramp.gradient = g
	var c := Curve.new(); c.add_point(Vector2(0, 0.34)); c.add_point(Vector2(0.4, 0.62)); c.add_point(Vector2(1, 1.0)); p.scale_curve.curve = c; return p
const LOST := {hull = "husk", hull2 = "rust", house = "husk", copper = "rust", glow = "dark", glass = "dark", sail = "husk", white = "husk", gild = "rust", stem = "rust", lilac = "husk", sun = "dark"}   ## what years in the sand did to a harvester: no light, bare plates
## A lost harvester lies tilted in the sand and smokes. On the cable it stands up and is dragged.
func _wreck(e: Dictionary) -> void:
	e.node = Mats.node("harvester"); add_child(e.node); e.up = 0.0; e.odo = 0.0; _units(e); e.units.mesh = e.units.mesh.duplicate(); for i in e.units.mesh.get_surface_count(): if Mats.kind(e.units.mesh.surface_get_material(i)) in ["sail", "gild"]: e.units.mesh.surface_set_material(i, Mats.slot("husk", 10))
	for m in e.node.get_children(): if m is MeshInstance3D: for i in m.mesh.get_surface_count(): var n: String = LOST.get(Mats.kind(m.mesh.surface_get_material(i)), ""); if n: m.set_surface_override_material(i, Mats.slot(n))
	e.dust = w.fx.emitter("smoke", 170, _column(), 16.0); e.dust.preprocess = 16.0; e.dust.visibility_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 120, 120)); add_child(e.dust)
	e.rope = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.07; c.bottom_radius = 0.07; c.height = 1.0; c.radial_segments = 5; c.rings = 1; e.rope.mesh = c; e.rope.material_override = Mats.slot("rubber"); e.rope.visible = false; add_child(e.rope)
func _up_wreck(e: Dictionary, dt: float) -> void:
	var by: Dictionary = view.get(int(e.hopper), {}); var on := not by.is_empty(); if on: var q := SimSalvage.trail(e.pos, e.yaw, by.pos, dt); e.pos = q[0]; e.yaw = q[1]
	e.up = move_toward(e.up, 1.0 if on else 0.0, dt * 0.6); var k: float = smoothstep(0.0, 1.0, e.up); var at: Vector3 = w.terrain.at(e.pos)
	var sat: Transform3D = ride.sit(e.id, e.pos, e.yaw, Vector2(3.0, 4.2), dt); e.node.transform = Transform3D(sat.basis * Basis.from_euler(Vector3(0.16, 0.0, 0.24) * (1.0 - k)), sat.origin + Vector3.DOWN * lerpf(1.5, 0.35, k)); _roll(e, 0.0, 0.0, dt, false); e.dust.position = at + Vector3.UP * lerpf(3.2, 5.0, k); e.dust.emitting = true   # its tracks are seized
	e.rope.visible = on; if not on: return
	var a: Vector3 = by.node.position + by.node.basis.orthonormalized() * Vector3(0, 1.4, 5.2); var b: Vector3 = e.node.position + e.node.basis.orthonormalized() * Vector3(0, 1.4, -4.6); var d := b - a; if d.length() < 0.3: return
	var y := d.normalized(); var x := y.cross(Vector3.UP).normalized(); e.rope.transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)
	e.odo += e.spd * dt; if e.odo > 0.7: e.odo = 0.0; var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); w.tv.scuff(at, 5.0, 0.16); if w.cam_pos().distance_to(at) < 90.0: for s in [-1, 1]: w.tv.stamp(at + r * s * 2.6, e.yaw, 0.7, 0.9, 0.24, 0.12)
	if e.spd > 1.0 and not w.terrain.is_rock(e.pos.x, e.pos.y) and randf() < dt * 5.0: w.fx.burst("land", at)
## Whether this harvester has a wreck on its cable.
func pulls(id: int) -> bool: return view.values().any(func(e): return e.kind == "wreck" and int(e.hopper) == id)
func _up_giant(e: Dictionary, dt: float, night: float, _stamping: bool) -> void:
	var up := high(e); var g := ground(e.pos); var air := up > 0.4; var work: bool = (e.driver or e.auto) and not air; var node: Node3D = e.node; var at := Vector3(e.pos.x, g, e.pos.y); var trail: Dictionary = TRACKS[e.sub]; var long: float = trail.loop[0][0]
	var crane_ := carrier(e); var flown: bool = not crane_.is_empty() and crane_.dock >= 1.0
	if flown: ride.forget(e.id)   # hangs where the airlifter holds it, see _up_airlifter
	elif not air: node.transform = ride.sit(e.id, e.pos, e.yaw, trail.feet, dt).translated(Vector3.UP * (up + (sin(now * 11.0 + e.id) + 0.6 * sin(now * 7.3)) * 0.011 * e.get("load", 0.0)))
	else: ride.forget(e.id); _hang(e, dt, up, trail.feet, 0.6)
	var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); var k := 1.0 - exp(-dt * 9.0)
	for q in e.bogies:
		var b: Node3D = q[0]; var rest: Vector3 = q[1]; var o: Vector3 = node.transform * rest; var y := -0.9; var tip := 0.0
		if not air: var u := ground(Vector2(o.x + f.x * long, o.z + f.z * long)); var v := ground(Vector2(o.x - f.x * long, o.z - f.z * long)); y = clampf((u + v + 2.0 * ground(Vector2(o.x, o.z))) * 0.25 - o.y - 0.3, -1.6, 1.2); tip = clampf(atan2(u - v, long * 2.0) - node.basis.get_euler().x, -0.2, 0.2)
		b.position.y = lerpf(b.position.y, rest.y + y, k); b.rotation.x = lerp_angle(b.rotation.x, tip, k)
	var run := _run(e, trail.feet.x)
	if not air and w.cam_pos().distance_to(at) < 260.0: for i in 2: var by := run[i]; if absf(by) > 0.0005: _plates(e, i, by)   # the plates that touch the sand stand still on it
	_engine(e, dt, work); _drum(e, dt, 3.4, minf(e.spd * 0.25, 0.8) if not air else 0.0, 1.1); node.get_node("drum").rotate_x(-e.drum_v * dt); if node.has_node("drum2"): node.get_node("drum2").rotate_x(e.drum_v * 1.6 * dt)
	e.dust.emitting = e.drum_v > 1.0 and not air; e.dust.amount_ratio = clampf(e.drum_v / 3.0, 0.1, 1.0); e.trail.emitting = e.spd > 0.4 and not air and not w.terrain.is_rock(e.pos.x, e.pos.y); e.trail.amount_ratio = clampf(e.spd / 5.0, 0.15, 1.0); e.smoke.amount_ratio = clampf(maxf(e.load, 0.35 if e.sub == "leviathan" else e.drum_v / 3.0), 0.1, 1.0); e.smoke.emitting = (work or e.hopper > 1.0 and not air) if e.sub == "leviathan" else e.drum_v > 1.0 and not air
	e.lit = move_toward(e.lit, 1.0 if work or air else 0.0, dt * 1.5); for l in e.lamps: l.light_energy = 16.0 * night * e.lit
	var left: float = maxf(0.0, e.x - 1.0) if e.x <= 2.5 else 0.0; e.wait = _count(e.wait, left, dt / Data.AIRLIFTER.wait); _crane(e, dt, e.wait * Data.AIRLIFTER.wait, night); e.odo += e.spd * dt; var d: float = w.cam_pos().distance_to(at)
	if e.odo < trail.pitch or air: return   # one print per plate
	e.odo = 0.0; w.tv.scuff(at + f * 12.0, 9.0, 0.09); w.tv.scuff(at - f * 12.0, 9.0, 0.09)
	if d < 170.0: for s in [-1, 1]: for z in ([-1.0, 1.0] if d < 60.0 else [-1.0]): w.tv.stamp(at + r * s * trail.feet.x + f * z * trail.feet.y, e.yaw, trail.half, 0.30, 0.26, 0.09)
	if d < 170.0 and e.flag: w.tv.stamp(at + f * (Data.GIANTS[e.sub].half.y - 6.0), e.yaw, Data.GIANTS[e.sub].half.x * 0.6, 1.6, 0.5, 0.25)
## Counts down by itself: the server says it ten times a second only, and a clock that moves in steps makes a flight of steps.
static func _count(shown: float, told: float, by: float) -> float:
	if told <= 0.0 or shown <= 0.0 or absf(shown - told) > 0.1: return told
	shown -= by; return maxf(0.0005, shown + (told - shown) * minf(1.0, by * 20.0))
## Turns like something heavy, however the course jumps: a spring that never swings past.
func _steer(e: Dictionary, dt: float) -> void:
	if e.get("steer_t", -1.0) < now - 0.3: e.head_ = e.get("shown", e.yaw); e.turn_ = 0.0   # what was on screen, not what the server rounded it to: 29 m out in the cab a sixth of a degree is 8 cm
	e.steer_t = now; var h := dt; while h > 0.0: var d := minf(h, 0.01); h -= d; e.turn_ += (angle_difference(e.head_, e.yaw) * 4.0 - e.turn_ * 4.0) * d; e.head_ = wrapf(e.head_ + e.turn_ * d, -PI, PI)
	e.yaw = e.head_
## A crawler in the air: leans back as it is pulled along, into its turns, and takes on the lie of the land before it touches it.
func _hang(e: Dictionary, dt: float, up: float, feet: Vector2, k: float) -> void:
	var at := Vector3(e.pos.x, w.terrain.bed(e.pos, up) + up, e.pos.y); var v: Vector3 = (at - e.get("hung", at)) / maxf(dt, 0.001); if v.length() > 120.0 or e.get("hang_t", -1.0) < now - 0.3: v = Vector3.ZERO; e.pull = Vector3.ZERO; e.hung_v = Vector3.ZERO; e.tilt = e.node.basis.orthonormalized()
	e.hang_t = now; e.hung = at; var was: Vector3 = e.hung_v; e.hung_v = was.lerp(v, 1.0 - exp(-dt * 3.0)); e.pull = e.pull.lerp((e.hung_v - was) / maxf(dt, 0.001), 1.0 - exp(-dt * 2.0))
	var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); ride.forget(e.id); var land: Transform3D = ride.sit(e.id, e.pos, e.yaw, feet, 0.0); ride.forget(e.id)
	var free := Basis.from_euler(Vector3(clampf(e.pull.dot(f) * -0.014 * k, -0.10, 0.10) + sin(now * 0.7) * 0.010, e.yaw, clampf(e.pull.dot(r) * -0.014 * k, -0.10, 0.10) + cos(now * 0.53) * 0.010)); var near := 1.0 - smoothstep(0.4, 9.0, up)
	e.tilt = e.tilt.slerp(free.slerp(land.basis.orthonormalized(), near), 1.0 - exp(-dt * lerpf(2.0, 16.0, near))).orthonormalized(); e.node.transform = Transform3D(e.tilt, at.lerp(Vector3(at.x, land.origin.y + up, at.z), near))
## The flying crane over a crawler: comes from the shack, hooks on, carries, lets go and leaves. left: seconds until it must hold.
func _crane(e: Dictionary, dt: float, left: float, night: float) -> void:
	if (e.x <= 0.0 or e.x > 2.5 or carrier(e)) and not e.get("lift"): return
	var big: bool = e.sub != ""; var kind := "airlifter" if big else "liftwing"; var pose: Transform3D = e.node.transform
	if not e.get("lift"): e.lift = _cranes[kind].pop_back() if _cranes[kind] else _build(kind)
	if e.x > 0.0 and e.x <= 2.5 and (not e.lift.visible or e.lift.off > 0.0): e.lift.fetch(Lifter.HOLD[e.sub if big else "harvester"], left, pose, Vector3(-e.pos.x, 0, -e.pos.y), dt)
	var p: Vector3 = e.lift.position
	if not e.lift.fly(dt, left, e.x > 0.0 and left <= 0.0, pose, ground(Vector2(p.x, p.z)), not w.terrain.is_rock(p.x, p.z), night): _park(e)
## The airlifter that somebody flies: who holds what, and how.
func carrier(e: Dictionary) -> Dictionary:
	if Data.GIANTS.has(e.sub): for o in view.values(): if o.kind == "airlifter" and int(o.hopper) == e.id: return o
	return {}
func nearest_giant(p: Vector2) -> Dictionary:
	var r := {}; for g in view.values(): if g.kind == "harvester" and Data.GIANTS.has(g.sub) and not aloft(g) and (r.is_empty() or g.pos.distance_to(p) < r.pos.distance_to(p)): r = g
	return r
## The giant that could be hooked right now.
func beneath(e: Dictionary) -> Dictionary:
	var g := nearest_giant(e.pos); return g if g and not e.hopper and g.pos.distance_to(e.pos) < Data.AIRLIFTER.reach and e.x - ground(g.pos) < 40.0 and e.x - ground(g.pos) > 2.0 else {}
## Your own while the claws close: it settles over the hull by itself. True as long as that lasts.
func docking(e: Dictionary, dt: float) -> bool:
	var g: Dictionary = view.get(int(e.hopper), {}); var p: Player = w.player; if g.is_empty() or e.dock >= 1.0: return false
	var k := 1.0 - exp(-dt * lerpf(1.5, 9.0, e.dock)); p.vpos = p.vpos.lerp(g.pos, k); p.vyaw = lerp_angle(p.vyaw, g.yaw, k); p.vy = lerpf(p.vy, ground(g.pos), k); p.vspd = 0.0; ride.take(p.vpos, p.vyaw, p.vy); e.bank = 0.0; e.nose = 0.0
	e.pos = p.vpos; e.yaw = p.vyaw; e.x = p.vy; p.pos = Vector3(p.vpos.x, maxf(p.vy, ground(p.vpos)), p.vpos.y); return true
func _up_airlifter(e: Dictionary, dt: float, night: float) -> void:
	var A: Dictionary = Data.AIRLIFTER; var g: Dictionary = view.get(int(e.hopper), {}) if e.hopper else {}; var mine: bool = e.id == w.player.vehicle; var up: bool = e.driver != 0 or e.state == "home"; e.node.visible = e.state != "away" or e.driver != 0
	if g: e.dock = 1.0 if e.dock == 0.0 and e.last == "" and g.x > 0.0 else minf(1.0, e.dock + dt / A.hook); e.last = g.sub; e.let = 1.0   # whoever joins in mid-flight sees it held
	elif e.dock > 0.0:   # let go: its feet are where they were, the hull is no longer part of it
		if mine and e.dock >= 1.0: w.player.vy += A.high - A.perch; ride.take(w.player.vpos, w.player.vyaw, w.player.vy); e.x = w.player.vy
		e.dock = 0.0
	if g.is_empty(): e.let = move_toward(e.let, 0.0, dt / 1.4)
	var y := maxf(e.x if up else -1e9, ground(e.pos)); var high_ := y - ground(e.pos); var top: float = y + lerpf(A.perch, A.high, smoothstep(0.0, 1.0, e.dock)); e.yy = top if mine else lerpf(e.get("yy", top), top, 1.0 - exp(-dt * 9.0))
	var legs := 1.0 - smoothstep(1.5, 12.0, high_); var hold: Dictionary = Lifter.HOLD.perch; var reach := legs; var grip := legs; var line := 0.0
	if e.let > 0.0 and Lifter.HOLD.has(e.last): hold = Lifter.HOLD[e.last]; reach = smoothstep(0.0, 0.45, e.dock) if g else 1.0; grip = smoothstep(0.55, 1.0, e.dock) if g else smoothstep(0.5, 1.0, e.let); line = smoothstep(0.2, 0.9, e.dock) if g else smoothstep(0.3, 1.0, e.let)
	e.power = move_toward(e.get("power", 0.0), 1.0 if up else 0.0, dt * 0.5)
	e.node.pilot(dt, Vector3(e.pos.x, e.yy, e.pos.y), e.yaw, e.get("bank", 0.0) if mine else 0.0, e.get("nose", 0.0) if mine else 0.0, hold, reach, grip, line, e.power, ground(e.pos), not w.terrain.is_rock(e.pos.x, e.pos.y), night)
	if g and e.dock >= 1.0: g.pos = e.pos; g.yaw = e.yaw; var b: Basis = e.node.basis.orthonormalized(); g.node.transform = Transform3D(b, e.node.position - b.y * A.high)
func _build(kind: String) -> Lifter: var l := Lifter.make(kind, w); add_child(l); return l
func _park(e: Dictionary) -> void: e.lift.rest(); _cranes[e.lift.kind].append(e.lift); e.lift = null

func _up_thopter(e: Dictionary, dt: float) -> void:
	var g: float = w.fac.floor_at(e.pos, ground(e.pos)); var up: bool = e.driver != 0 or e.state == "land"; var y := maxf(g + 0.05, e.x if up else g + 0.05); var was: float = e.get("yy", y); e.yy = lerpf(was, y, 1.0 - exp(-dt * 9.0)); e.node.position = Vector3(e.pos.x, e.yy, e.pos.y); var lift_h: float = e.yy - g; var mine: bool = e.id == w.player.vehicle
	e.power = move_toward(e.get("power", 0.0), 1.0 if up else 0.0, dt * 0.7); var v: float = e.spd / 45.0; var bank: float = e.get("bank", 0.0) if mine else clampf(angle_difference(e.get("ly", e.yaw), e.yaw) / maxf(dt, 0.001) * 0.10 * e.spd, -0.8, 0.8); e.roll = lerpf(e.get("roll", 0.0), bank, 1.0 - exp(-dt * 3.5)); e.ly = e.yaw; e.dip = lerpf(e.get("dip", 0.0), e.get("nose", 0.0) if mine else 0.0, 1.0 - exp(-dt * 3.0))
	e.climb = lerpf(e.get("climb", 0.0), clampf((e.yy - was) / maxf(dt, 0.001), -40.0, 40.0), 1.0 - exp(-dt * 5.0))
	e.fold = lerpf(e.get("fold", 0.0), smoothstep(7.0, 17.0, -e.climb) * smoothstep(3.0, 9.0, lift_h), 1.0 - exp(-dt * 5.0))   # wings fold back in a dive and open again before the ground
	e.gear = move_toward(e.get("gear", 0.0), 1.0 if up and lift_h > 3.5 else 0.0, dt * 1.1)
	e.node.basis = Basis.from_euler(Vector3(-v * 0.16 - e.dip + clampf(e.climb * 0.022, -0.45, 0.25), e.yaw, e.roll)); var pull := clampf(1.0 - 0.45 * clampf(v, 0.0, 1.0) + e.climb * 0.03, 0.35, 1.0)   # it glides when it is fast, and works to climb
	e.beat = fmod(e.get("beat", 0.0) + dt * lerpf(1.5, 4.2 + 3.2 * pull, e.power), TAU); e.turn = e.get("turn", float(e.id % 7)) + dt * (0.6 + e.power * (0.7 + 1.3 * clampf(v, 0.0, 1.0)))
	Flyer.pose(e.node, e.power * pull, e.beat, e.fold, e.gear, e.turn)
	e.dust.emitting = up and lift_h < 14.0 and e.power > 0.5 and not w.terrain.is_rock(e.pos.x, e.pos.y); e.dust.position = Vector3(e.pos.x, g + 0.2, e.pos.y)

## A silver dove or a great eagle. Your own is posed by what flies it, anybody else's by what can be seen of it: who climbs beats, who sinks glides.
func _up_bird(e: Dictionary, dt: float) -> void:
	var g: float = w.fac.floor_at(e.pos, ground(e.pos)); var mine: bool = e.id == w.player.vehicle; var up: bool = e.driver != 0 or e.x > g + 0.4; var y := maxf(g, e.x if up else g); var was: float = e.get("yy", y)
	e.yy = y if mine or e.driver or absf(y - was) > 20.0 else lerpf(was, y, 1.0 - exp(-dt * 12.0)); e.node.position = Vector3(e.pos.x, e.yy, e.pos.y)
	Flyer.soar(e, dt, e.yy - g, mine, people.get(e.driver, {}), w.feature("wings").reaches(e.id)); w.feature("wings").heard(e, e.yy - g)
	e.dust.emitting = e.beats > 0.35 and e.yy - g < (9.0 if e.kind == "eagle" else 5.0) and not w.terrain.is_rock(e.pos.x, e.pos.y); e.dust.position = Vector3(e.pos.x, g + 0.2, e.pos.y)
	var x: Dictionary = view.get(w.feature("wings").carries(e.id), {}); if x and x.state == "seized": _up_fighter(x, 0.0, false)   # once more, now that the claws are where they are drawn

const SLAM := 4.25   ## seconds into the leap when the head comes down, the same as in worm.rs
func _up_worm(e: Dictionary, dt: float, stamping: bool) -> void:
	var big := girth(e.sub); var p := Vector3(e.pos.x, ground(e.pos), e.pos.y); e.node.transform = worms.step(e.id, e.state, e.t, e.pos, e.yaw, big, dt); var head: Vector3 = e.node.position; e.head = head; _jaws(e, dt)
	var t0: float = e.get("last_t", 0.0) if e.get("last_state", "") == e.state else 0.0; e.last_t = e.t; e.last_state = e.state; var leap: bool = e.state == "emerge"; var on := Vector3(head.x, ground(Vector2(head.x, head.z)), head.z); var hear: float = 1.0 - clampf(w.cam_pos().distance_to(p) / (220.0 * big), 0.0, 1.0)
	if e.state != "emerge": e.prey = {}
	e.perch = minf(1.0, e.get("perch", 1.0) + dt / 1.5)
	if e.has("hand"):   # whoever climbs keeps up with the worm, but never flies: beside rock it coils on the spot and its flank swings round
		var goal := _hold(e); var far: float = goal.distance_to(e.hand); e.hand = e.hand.move_toward(goal, (Data.WORM_RIDE + 14.0) * dt); if e.perch >= 1.0 and far < 0.05: e.erase("hand")
	if leap and t0 < 0.42 and e.t >= 0.42 and e.t < 0.9: w.fx.burst("worm", on); if big > 1.0: w.fx.burst("worm", on + Vector3(9, 0, 4))
	if leap and t0 < 0.42 and e.t >= 0.42 and e.t < 0.9: w.shake(0.75 * hear); w.tv.stamp(on, 0.0, 9.0 * big, 9.0 * big, 0.6, 0.4)
	if leap and t0 < 1.08 and e.t >= 1.08 and e.t < 1.5: w.shake(0.45 * hear); Sfx.play("swing_heavy", head, 1.4); Sfx.caption("wings", head)   # six wings beat once
	if leap and t0 < SLAM and e.t >= SLAM:   # forty tons of neck come down
		var back := Vector3(sin(e.yaw), 0, cos(e.yaw)); w.shake(0.95 * hear); Sfx.play("land", on, 1.3); Sfx.play("explode", on, 0.5); w.fx.burst("worm", on + back * 7.0 * big); w.fx.burst("blast", on + back.cross(Vector3.UP) * 5.0 * big); w.fx.burst("blast", on - back.cross(Vector3.UP) * 5.0 * big)
		w.tv.scuff(on, 20.0 * big, 0.8); w.tv.ripple(on, 17.0, 3.4, 0.16)
	if stamping and e.state != "approach":
		for q: Vector4 in worms.rubs(e.id):
			var at := Vector3(q.x, q.y, q.z); w.tv.scuff(at, 7.0, 0.20); if w.cam_pos().distance_to(at) < 80.0: w.tv.stamp(at, q.w, WR * 0.8 * big, 3.0, 0.45, 0.25)
	var under: bool = e.state == "approach"; var hole := worms.hole(e.id); var rises: bool = leap and e.t < 0.5   # sand boils where the body goes through it, and streams off whatever has just come up
	e.dust.position = Vector3(hole.x, hole.y + 0.5, hole.z) if hole.w >= 0.0 and e.state != "approach" else on + Vector3.UP * 0.5; e.dust.emitting = under or e.state in ["circle", "ride"] or hole.w >= 0.0 or rises
	e.pour.position = head - e.node.basis.z.normalized() * 1.0 * big; e.pour.emitting = leap and head.y > on.y + 1.0 and e.t < 3.6 or e.state == "circle" and e.t < 2.5
	var swell := 1.0 if under else (1.3 if rises else (0.45 if e.state == "leave" and head.y < on.y - WR * big else 0.0)); e.wave = move_toward(e.get("wave", 0.0), swell, dt * (0.7 if under else (1.2 if swell > 0.0 else 1.9))); if e.wave > 0.0 and _waves.size() < 4: _waves.append(Vector4(head.x, head.z, e.yaw, e.wave))
	if stamping and under: w.tv.scuff(p, 9.0, 0.35)
	e.trek = e.get("trek", 0.0) + e.spd * dt; var push := pow(0.5 + 0.5 * sin(e.trek * TAU / (18.0 * big)), 3.0)   # you feel each contraction, not one long buzz
	if hear > 0.0 and e.state not in ["leave", "die"]: w.rumble(hear * (0.10 + 0.14 * push if e.id == w.player.worm else (0.18 + 0.34 * push if under else (0.30 + 0.35 * smoothstep(0.0, 0.42, e.t) * (1.0 - smoothstep(0.42, 1.4, e.t)) if leap else 0.14 + 0.24 * push))))

## The serpent has one eye and no mouth. `wide` lifts the lids, and every few seconds it blinks.
static func lids(node: Node3D, wide: float, t: float) -> void:
	var b := fposmod(t, 5.3); var shut := smoothstep(0.0, 0.09, b) * (1.0 - smoothstep(0.13, 0.30, b)); var a := minf(wide, 1.2) * 0.38 + 0.02 * sin(t * 1.3)
	for i in 4: node.get_node("jaw%d" % i).basis = Basis(Vector3.RIGHT, lerpf(a, -0.80, shut) if i < 2 else lerpf(-a * 0.8, 0.62, shut))
## The eye: wide as it breaks through, narrowed as it strikes, open again at the top and half shut when it goes.
func _jaws(e: Dictionary, dt: float) -> void:
	var t: float = e.t; var o := 0.09 + 0.05 * sin(now * 1.3 + e.id); var fast := 6.0
	match e.state:
		"approach": o = 0.0
		"emerge": o = 1.05 * smoothstep(0.18, 0.55, t) * (1.0 - smoothstep(0.98, 1.09, t)) + 0.62 * smoothstep(1.9, 2.8, t) * (1.0 - smoothstep(3.5, 4.0, t)); fast = 30.0 if t < 1.5 else 8.0; if t > 1.09: o += 0.08 * exp((1.09 - t) * 5.0) * absf(sin((t - 1.09) * 17.0)) + 0.03 * sin(t * 19.0) * smoothstep(2.3, 2.8, t) * (1.0 - smoothstep(3.3, 3.8, t))
		"circle": o = 0.14 + 0.07 * sin(now * 1.1 + e.id) + 0.55 * pow(maxf(0.0, sin(now * 0.37 + e.id)), 14.0)
		"leave": o = 0.02
		"die": o = 0.12 + 0.55 * smoothstep(0.8, 2.6, t); fast = 3.0
	var L: Array = e.get("jaws", [o, o, o, o]); e.jaws = L; e.jaw = o
	for i in 4: L[i] = lerpf(L[i], o, 1.0 - exp(-dt * fast * (1.0 + 0.16 * sin(i * 2.4 + 0.7))))
	if e.sub == "crooked": return   # its head has no wings, see the feature `brood`
	lids(e.node, L[0], now + e.id * 1.7)
	var open := 0.0; var flap := 0.0
	match e.state:
		"emerge": open = smoothstep(0.55, 1.35, t) * (1.0 - 0.65 * smoothstep(3.3, 4.1, t)); flap = 0.24 * smoothstep(1.2, 2.0, t) * (1.0 - smoothstep(3.0, 3.6, t))
		"circle": open = 0.42; flap = 0.07
		"ride": open = 0.96; flap = 0.10
		"die": open = 0.30 * (1.0 - smoothstep(1.0, 3.0, t))
	e.wing = lerpf(e.get("wing", 0.0), open, 1.0 - exp(-dt * (9.0 if open > e.get("wing", 0.0) else 4.0))); e.glide = move_toward(e.get("glide", 0.0), 1.0 if e.state == "ride" else 0.0, dt * 0.8); wings(e.node, e.wing, flap, now * (3.1 - 1.5 * e.glide) + e.id, smoothstep(0.0, 1.0, e.glide))
const WING := [60.0, 12.0, -46.0]; const GLIDE := [6.0, -14.0, -40.0]   ## degrees above level: as built in tools/blender/eden.py, and with a rider, who has to see over them
## Six wings: 0 lies along the neck, 1 spread wide. The lower ones follow the upper ones by a little.
static func wings(node: Node3D, open: float, flap: float, t: float, glide := 0.0) -> void:
	for i in 6:
		var s := -1.0 if i < 3 else 1.0; var droop := deg_to_rad(GLIDE[i % 3] - WING[i % 3]) * glide; var a := deg_to_rad(WING[i % 3]) + droop; var d := Vector3(s * cos(a), sin(a), 0); var ph := t - float(i % 3) * 0.7
		node.get_node("wing%d" % i).basis = Basis(d.cross(Vector3.BACK).normalized(), (1.0 - open) * 1.36 + flap * sin(ph)) * Basis(Vector3.BACK, s * (flap * 0.8 * cos(ph) + droop))

## Worms the simulation is done with: they crawl on until the tail is under, or sink where they died.
var going: Array = []
func _see_off(dt: float, stamping: bool) -> void:
	for i in range(going.size() - 1, -1, -1):
		var e: Dictionary = going[i]; e.t += dt; e.gone += dt; if e.state == "leave": e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 12.0 * dt
		_up_worm(e, dt, stamping); if e.gone > 30.0 or e.gone > 0.5 and worms.under(e.id): going.remove_at(i); drop_view(e)

## What worms do to harvesters: the ground lifts them, the body shoves them aside, and one that will not survive is thrown.
var _lost: Array = []   ## [node, where it stood, seconds, giant, worm]
func _doomed(e: Dictionary, by: Dictionary) -> bool:
	if e.sub != "" or by.state != "emerge" or by.t > 1.7: return false
	var L: Dictionary = by.get("prey", {}); by.prey = L; if not L.has(e.id) and by.t < 0.25: return false
	if not L.has(e.id): L[e.id] = (by.sub == "old" or e.hp < 0.636) and e.pos.distance_to(by.pos) < (Data.OLD_WORM.bite if by.sub == "old" else 12.0)   # settled as it comes up: the bite itself changes the numbers. It takes 380 of 600
	return L[e.id]
func _shove(dt: float) -> void:
	var L := []; for e in view.values(): if e.kind == "worm": L.append(e)
	for e in view.values():
		if e.kind != "harvester" or aloft(e): continue
		var by := {}; for o in L: if o.pos.distance_to(e.pos) < 150.0: by = o
		var off: Vector2 = e.get("off", Vector2.ZERO); if by.is_empty() and off.length_squared() < 0.0001: continue
		var giant: bool = Data.GIANTS.has(e.sub); var at: Vector3 = e.node.position; var want := Vector2.ZERO
		if by and _doomed(e, by): e.stood = e.get("stood", e.node.transform); e.node.transform = _thrown(e.stood, by, by.t); continue
		e.erase("stood")
		if by and not giant: want = worms.aside(at, 3.2)
		if by and giant and by.state == "emerge" and by.t > 0.42 and by.t < 6.0 and by.pos.distance_to(e.pos) < 34.0: var s: float = by.t - 0.42; var away: Vector2 = e.pos - by.pos; away = away.normalized() if away.length() > 0.5 else Vector2(1, 0); e.node.basis = Basis(Vector3(away.y, 0, -away.x), 0.10 * exp(-s * 1.1) * sin(s * 5.2)) * e.node.basis
		off = off.lerp(want, 1.0 - exp(-dt * (7.0 if want.length() > off.length() else 1.3))); e.off = off; var up := _mound(by, e.pos + off) if by and not giant else 0.0
		if not giant: var there := e.pos + off as Vector2; e.node.position += Vector3(off.x, ground(there) - ground(e.pos) + up + off.length() * 0.10, off.y); if off.length() > 0.05: e.node.basis = Basis(Vector3(off.y, 0, -off.x).normalized(), minf(off.length() * 0.035, 0.32)) * e.node.basis
	for i in range(_lost.size() - 1, -1, -1):
		var m: Array = _lost[i]; var old: float = m[2]; m[2] += dt; var t: float = m[2]; var n: Node3D = m[0]
		if m[3]: n.position.y -= dt * (1.0 + t * 2.6); n.rotate_object_local(Vector3.RIGHT, dt * 0.09 * minf(t, 2.0)); n.rotate_object_local(Vector3.BACK, dt * 0.05)
		else: n.transform = _thrown(m[1], m[4], t); if old < LANDS and t >= LANDS: _crash(n.position)
		for q in [LANDS + 0.9, LANDS + 2.3]: if old < q and t >= q: w.fx.burst("soul", Vector3(n.position.x, ground(Vector2(n.position.x, n.position.z)) + 0.4, n.position.z))
		if t > 6.8: n.queue_free(); _lost.remove_at(i)
const LANDS := 1.95   ## seconds into the leap when a harvester it threw comes down
## Where a harvester is that the serpent has thrown: up and over onto its side, then the garden closes over it. stood: where it was. by: the serpent
func _thrown(stood: Transform3D, by: Dictionary, t: float) -> Transform3D:
	var k := clampf((t - 0.66) / (LANDS - 0.66), 0.0, 1.0); var o := stood.origin; var d := Vector2(o.x, o.z) - (by.pos as Vector2); d = d.normalized() if d.length() > 0.5 else Vector2(cos(by.yaw), -sin(by.yaw))
	var p := Vector2(o.x, o.z) + d * 22.0 * k; var tip_over := Basis(Vector3(d.y, 0, -d.x), 1.95 * k * (2.0 - k) - 0.38 * smoothstep(0.0, 0.5, t - LANDS)); var sink := maxf(0.0, t - LANDS - 0.7)
	return Transform3D(tip_over * stood.basis, Vector3(p.x, lerpf(o.y, ground(p) + 2.0, k) + 46.0 * k * (1.0 - k) - 0.28 * sink * sink, p.y))
func _crash(p: Vector3) -> void: w.fx.burst("worm", p); w.fx.burst("clod", p); w.tv.stamp(p, 0.0, 6.0, 4.0, 0.5, 0.3); w.shake(0.6 * (1.0 - clampf(w.cam_pos().distance_to(p) / 120.0, 0.0, 1.0))); Sfx.play("explode", p, 0.7); w.garden.shake(p, 16.0, 0.8)
## The same under something as big as a harvester: it lies on the whole patch, not on the crest, and sinks in a little.
func _mound(e: Dictionary, p: Vector2) -> float: return 0.2 * (_heave(e, p + Vector2(4.5, 0)) + _heave(e, p - Vector2(4.5, 0)) + _heave(e, p + Vector2(0, 4.5)) + _heave(e, p - Vector2(0, 4.5)))
## How far the ground is lifted there by a worm under it. The same shape as in sand.gdshader.
func _heave(e: Dictionary, p: Vector2) -> float:
	var h: float = e.get("wave", 0.0); if h <= 0.0 or w.terrain.is_rock(p.x, p.y): return 0.0
	var d := p - Vector2(e.head.x, e.head.z); var f := Vector2(-sin(e.yaw), -cos(e.yaw)); var s := -d.dot(f); var u := d.dot(Vector2(f.y, -f.x)); var b := 7.5 + clampf(s, 0.0, 60.0) * 0.07; return 6.5 * h * (exp(-s * s / 60.0) if s < 0.0 else exp(-s / 38.0) * (0.86 + 0.14 * cos(s * 0.42))) * exp(-u * u / (b * b))
## A harvester that is gone while a worm rises under it falls and sinks on. True if somebody took the node.
func _taken(e: Dictionary) -> bool:
	if e.kind != "harvester" or aloft(e): return false
	for o in view.values():
		if o.kind != "worm" or o.state != "emerge" or o.t > 3.0 or o.t < 0.8 or o.pos.distance_to(e.pos) > 40.0: continue
		for c in e.node.find_children("*", "GPUParticles3D", true, false): c.emitting = false
		_lost.append([e.node, e.get("stood", e.node.transform), o.t if e.sub == "" else 0.0, e.sub != "", {pos = o.pos, yaw = o.yaw}]); return true
	return false

func _up_fighter(e: Dictionary, dt: float, _s: bool) -> void:
	var air: Array = w.feature("wings").hung(e, dt); if air: w.figs.nat.put(e.fig, air[0], air[1], air[1], air[2], 0.0, 0.0, 0, float(e.house + 1), 0.0); if e.get("shield"): e.shield.visible = false
	if air: return
	if beat.t >= e.get("next", INF): _take_off(e, dt)
	if e.has("slip"): e.pos += e.slip; e.slip *= exp(-dt * 6.0); if e.slip.length() < 0.02: e.erase("slip")
	var up := _tossed(e, dt) if e.has("toss") else 0.0
	var g := ground(e.pos) + up; e.flash = maxf(0.0, e.flash - dt / maxf(Engine.time_scale, 0.05) * 5.0); var an := 0; var gun: bool = e.sub in ["gunner", "chief2"]; if e.fig < 0: return
	match e.state:
		"stagger", "thrown", "open": an = Figures.STAGGER
		"guard": an = Figures.BLOCK
		"aside": an = Figures.DODGE
		"wind": an = Figures.AIM if gun else (Figures.WIND if e.kind == "enemy" else Figures.LIGHT)
		"walk", "fight", "idle", "": an = Figures.AIM if gun and e.spd < 0.4 else Figures.SNEAK if e.kind == "enemy" and e.auto else Figures.IDLE   # whoever crouches would step aside from a slow blow
	if e.kind == "enemy" and e.get("ls", "") == "wind" and e.state in ["walk", "open"]: e.swing = 0.3
	e.ls = e.state; e.swing = maxf(0.0, e.get("swing", 0.0) - dt); if e.swing > 0.0 and not gun: an = Figures.LIGHT if Figures.KIND.get(e.sub, 0) != 2 else Figures.HEAVY
	if up > 0.0: an = Figures.TUMBLE
	var went: Vector2 = e.pos - e.get("last", e.pos); e.last = e.pos; var heading: float = e.yaw; if an == Figures.DODGE: heading = atan2(-went.x, -went.y) if went.length() > 0.001 else e.get("face", heading)   # a roll goes ahead
	e.face = heading; e.act = an
	w.figs.nat.put(e.fig, Vector3(e.pos.x, g, e.pos.y), heading, _watch(e), an, e.spd, 0.0, 2 if gun else 1, float(e.house + 1) if e.kind == "enemy" else 0.0, e.flash)
	if e.get("shield"): e.shield.position = Vector3(e.pos.x, g + 1.0, e.pos.y); e.shield.visible = e.state != "stagger"; e.shield.material_override.set_shader_parameter("power", 0.35 + e.flash * 2.0)
## Heads follow you when you come close.
func _watch(e: Dictionary) -> float: var d: Vector2 = w.player.p2() - e.pos; return atan2(-d.x, -d.y) if d.length_squared() < 500.0 and not w.player.dead else float(e.yaw)
## Prints, dust and sound exactly where and when a foot comes down.
func footfalls() -> void:
	var a: PackedFloat32Array = w.figs.nat.landed(); var cam: Vector3 = w.cam_pos()
	for i in range(0, a.size(), 7): var p := Vector3(a[i + 1], a[i + 2], a[i + 3]); if p.distance_squared_to(cam) < 4900.0:
		w.foot(p, a[i + 4], a[i + 5], a[i + 6] > 0.5); for f: Feature in w.features.values(): f.foot(int(a[i]), p)

## Yourself, after you have moved this frame: a step late, the body would tremble against the camera at an uneven frame rate.
func own(dt: float) -> void:
	if people.has(w.my_id): _up_person(w.my_id, people[w.my_id], dt)
	_carried(dt, true)
## Whoever is carried is drawn after what carries them, in the same frame, so nobody lags behind their own seat. mine: those who
## hang on you, straight or by way of others.
func _carried(dt: float, mine: bool) -> void:
	var L := []; for id in people: if id != w.my_id and people[id].on: var c := _chain(id); if c.has(-w.my_id) == mine: L.append([c.size(), id])
	L.sort_custom(func(x, y): return x[0] < y[0]); for q in L: _up_person(q[1], people[q[1]], dt)
func _chain(id: int) -> Array:
	var r := []; var on: int = people[id].on
	while on and r.size() < Data.MAX_PLAYERS: r.append(on); on = people.get(-on, {}).get("on", 0) if on < 0 else 0
	return r
## You get into a vehicle: whoever hangs on you stands behind you, as in Sim.seats.footing.
func set_down() -> void:
	var at: Vector3 = w.player.pos + Vector3(sin(w.player.yaw), 0, cos(w.player.yaw)); for p in people.values(): if p.on == -w.my_id: p.on = 0; p.track.seat(p.beat, at, p.yaw)
## Places to sit, by `sub` for the giants, else by kind: feet there, facing -Z, in the frame of what one sits on.
const SEATS := {
	harvester = [Transform3D(Basis.IDENTITY, Vector3(0, 5.2, -0.3)), Transform3D(Basis.IDENTITY, Vector3(-1.0, 5.25, 1.6)), Transform3D(Basis.IDENTITY, Vector3(1.0, 5.25, 1.6))],
	eagle = [Flyer.BACK],
	boat = [Transform3D(Basis.IDENTITY, Vector3(0, 0.10, -1.45)), Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 1.55))],
	thopter = [Transform3D(Basis.IDENTITY, Vector3(-0.75, 0.50, -1.2)), Transform3D(Basis.IDENTITY, Vector3(0.75, 0.50, -1.2))],
	airlifter = [Transform3D(Basis.IDENTITY, Vector3(0, 5.8, 6.0)), Transform3D(Basis.IDENTITY, Vector3(0, 5.6, 8.4)), Transform3D(Basis.IDENTITY, Vector3(0, 5.3, 10.8))],   # it is drawn a quarter larger than its model, see Lifter.HOLD
	leviathan = [Transform3D(Basis.IDENTITY, Vector3(-1.3, 14.95, 1.5)), Transform3D(Basis.IDENTITY, Vector3(1.3, 14.95, 1.5)), Transform3D(Basis.IDENTITY, Vector3(-1.3, 14.95, 5.0)), Transform3D(Basis.IDENTITY, Vector3(1.3, 14.95, 5.0)), Transform3D(Basis.IDENTITY, Vector3(-1.3, 14.95, 8.5)), Transform3D(Basis.IDENTITY, Vector3(1.3, 14.95, 8.5))],
}
const RING := 3   ## the ring of a serpent where the first one behind its rider sits, the next one ring further back. Its own places lie on its back, see NativeWorms.back
const POSES := {boat = Figures.SIT, thopter = Figures.SIT, eagle = Figures.SIT, airlifter = Figures.KNEEL, worm = Figures.RIDE, ark = Figures.SIT}   ## how one sits there while the hands do nothing. Else one stands
const SHOULDER := Vector3(-0.20, 0.45, 0.04)   ## the left one, from the joint of the chest
const ASIDE := Vector3(-0.28, 0.16, -0.42)     ## through your own eyes: out, up and ahead, so that a hip and a knee stand at the edge of the picture. Where they really are you could not see them
## Where somebody is who is held: on a friend's shoulder, looking back, or on a seat. A place nobody has made yet is above the middle,
## as in Sim.seats.seat_pos. If what holds `who` is not here, they stay where they were last seen.
func seat_at(on: int, place: int, who := 0) -> Transform3D:
	var by: Dictionary = people.get(-on, {}) if on < 0 else {}; var e: Dictionary = view.get(on, {}) if on > 0 else {}
	if by and by.fig >= 0 and not by.get("vehicle", 0):
		var at: Vector3 = w.figs.nat.joint(by.fig, 1) * SHOULDER; if on == -w.my_id: at += Basis(Vector3.UP, w.player.yaw) * ASIDE * smoothstep(0.0, 1.0, w.player.view.own_blend)
		return Transform3D(Basis(Vector3.UP, by.yaw + PI), at)
	if e and Data.BIRDS.has(e.kind) and place == Data.CLAWS.seat: return Flyer.grip(e)
	if e and e.kind == "chariot": return w.feature("chariots").seat(on, place)
	if e and e.kind == "ark": return w.feature("flood").seat(place)
	if worms.known(on) and e.get("kind", "worm") == "worm" and place < Sim.WALKS: return w.feature("jonah").seat(on, place) if SimSeats.inner(place) else worms.back(on, RING + place)
	if e:
		var L: Array = SEATS.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, []); if e.node and place < L.size(): return e.node.transform * (L[place] as Transform3D)
		var g := ground(e.pos); return Transform3D(Basis(Vector3.UP, e.yaw), Vector3(e.pos.x, (maxf(e.x, g) if e.kind in Data.FLIES else g + float(e.get("air", 0.0))) + 1.5, e.pos.y))
	var p: Dictionary = people.get(who, {}); return Transform3D(Basis(Vector3.UP, p.get("yaw", 0.0)), p.get("at", p.get("pos", Vector3.ZERO)))
## Somebody who walks about on a hull: they are where they are on it, in the same frame it moves.
func _walker(p: Dictionary, dt: float) -> void:
	var o: Vector3 = p.track.pos; var played: Vector4 = (p.track as NativeTrack).play(dt); p.spd = lerpf(p.spd, minf(Vector2(played.x - o.x, played.z - o.z).length() / maxf(dt, 0.001), 14.0), 1.0 - exp(-dt * 8.0))
	var n: Node3D = view.get(p.frame, {}).get("node"); if n == null: return
	var yaw := n.transform.basis.get_euler().y; p.pos = n.transform * Vector3(played.x, played.y, played.z); p.yaw = played.w + yaw; p.look = p.eyes + yaw
## Feet planted on a deck stay on it, though it drives and turns.
func _borne(p: Dictionary) -> void:
	var n: Node3D = view.get(frame(p.on, p.seat), {}).get("node"); if n == null: p.erase("hull"); return
	if p.has("hull") and p.hull != n.transform: w.figs.nat.carry(p.fig, n.transform * (p.hull as Transform3D).affine_inverse())
	p.hull = n.transform
const FIGHTS := [Figures.LIGHT, Figures.HEAVY, Figures.WIND, Figures.BLOCK, Figures.SMITE]   ## what turns a body to where its eyes go, whatever it sits on
var over := {}   ## peer -> [pos, yaw, look, action] to draw instead of what the snapshots say. []: not at all
func _up_person(id: int, p: Dictionary, dt: float) -> void:
	var me: bool = id == w.my_id; var pl = w.player
	if me and not pl.puppet: p.vehicle = pl.vehicle; p.worm = pl.worm; p.dead = pl.dead; p.on = pl.on; p.seat = pl.seat
	if me: p.pos = pl.pos; p.yaw = pl.body_yaw; p.pitch = pl.pitch; p.look = pl.yaw if not pl.puppet else pl.body_yaw; p.anim = pl.anim; p.spd = minf(pl.ground_speed, 14.0); p.vel = pl.vel; p.only = pl.tools.pose_only()
	elif p.frame: _walker(p, dt)
	else:
		var o: Vector3 = p.pos; var played: Vector4 = (p.track as NativeTrack).play(dt); p.pos = Vector3(played.x, played.y, played.z); p.yaw = played.w; p.spd = lerpf(p.spd, minf(Vector2(p.pos.x - o.x, p.pos.z - o.z).length() / maxf(dt, 0.001), 14.0), 1.0 - exp(-dt * 8.0))
	var at: Vector3 = p.pos; var an: int = p.anim & 31; var wp: int = p.anim >> 5; var unseen: bool = p.vehicle != 0
	if unseen and Data.BIRDS.has(view.get(p.vehicle, {}).get("kind", "")) and not (me and pl.cab.on): unseen = false; at = view[p.vehicle].node.transform * (Flyer.BIRDS[view[p.vehicle].kind].pilot as Transform3D).origin; p.yaw = view[p.vehicle].yaw; p.spd = 0.0; an = Figures.SIT; wp = 0   # no cabin: whoever flies a bird is seen on it
	if unseen and view.get(p.vehicle, {}).get("kind", "") == "boat": unseen = false; at = view[p.vehicle].node.transform * Vector3(0, 0.10, 0.1); p.yaw = view[p.vehicle].yaw; p.spd = 0.0; an = Figures.SIT; wp = 0
	if p.worm and p.get("sat", 0) != p.worm and not me and view.has(p.worm): mount(view[p.worm], p.get("at", p.pos))
	p.sat = p.worm
	if p.worm and view.has(p.worm): var e: Dictionary = view[p.worm]; at = seat(e); p.yaw = e.yaw; an = Figures.RIDE; wp = 0; p.spd = 0.0
	if p.on and frame(p.on, p.seat) == 0 and (not me or pl.puppet): var s := seat_at(p.on, p.seat, id); at = s.origin; p.pos = at; p.spd = 0.0; if an not in FIGHTS: p.yaw = s.basis.get_euler().y
	if p.on < 0: an = Figures.CARRIED; wp = wp if wp == Figures.TABLETS else 0   # fallen or not, and whether or not they know it yet. What they hold hangs down with the hands
	elif p.on > 0 and p.seat == Data.CLAWS.seat and view.get(p.on, {}).get("kind", "") == "eagle": an = Figures.CARRIED; wp = 0
	elif p.dead:
		an = Figures.DEAD; var top: float = pl.swim.water(at); if Flood.swims(top - maxf(ground(Vector2(at.x, at.z)), at.y - 0.4), false): an = Figures.FLOAT; wp = 0; at.y = top - 0.06   # where friends can see them
	elif p.on > 0 and SimSeats.inner(p.seat) and an != Figures.POUND: an = Figures.SIT; wp = 0
	elif p.on > 0 and p.seat < Sim.BELLY and an == Figures.IDLE and POSES.has(view.get(p.on, {}).get("kind", "")): an = POSES[view[p.on].kind]; wp = 0 if an == Figures.RIDE else wp
	elif an in [Figures.CLIMB, Figures.HANG]: wp = 0   # both hands are needed
	elif me and an == Figures.WIND and pl.view.inside(): an = Figures.IDLE   # through your own eyes the blade stays in the picture until it is swung
	if me and pl.view.glass: an = Figures.IDLE; wp = 0; p.look = p.yaw + clampf(wrapf(pl.view.glass.turned(), -PI, PI), -0.55, 0.55) * float(absf(wrapf(pl.view.glass.turned(), -PI, PI)) < 2.0)
	if over.has(id):
		var o: Array = over[id]; if o: at = o[0]; p.yaw = o[1]; p.look = o[2]; an = o[3]; wp = 0; p.spd = 0.0
		else: unseen = true
	if frame(p.on, p.seat) or p.has("hull"): _borne(p)
	if not me: _heard(p, an, wp, at)
	var arms: Feature = w.feature("arms")
	if arms: arms.bear(p.fig, id, (pl.blade.arm() if me else p.get("arm", 0)) if wp == 1 else 0, p.get("only", 0))
	w.figs.nat.put(p.fig, at if not unseen else Vector3(0, -500, 0), p.yaw, p.look, an, p.spd, p.pitch, wp, 0.0, 0.0)
	if an == Figures.SWIM: w.figs.nat.meet(p.fig, maxf(pl.swim.water(at) - at.y, 0.0))   # on top or below: a body in a river goes downhill without diving
	elif an in [Figures.WALL_L, Figures.WALL_R] and not unseen: w.figs.nat.meet(p.fig, pl.walls.wall_gap if me and pl.gait.mode() == NativeGait.WALL else _wall_by(at, p.yaw, an == Figures.WALL_L))
	elif me and an == Figures.VAULT and pl.climbing.way_over: w.figs.nat.meet(p.fig, pl.climbing.way_over[1].y - at.y)
	if me: w.figs.nat.eyes(p.fig, pl.view.inside() and pl.view.own_blend > 0.5, pl.yaw, pl.pitch)
	if p.sh and not unseen: if p.shield == null: p.shield = bubble(Color(0.25, 0.6, 1.0))
	if p.shield: p.shield.visible = p.sh and not unseen and not w.hidden(id) and not (me and pl.view.own_blend > 0.5); p.shield.position = at + Vector3.UP
	p.at = at; p.act = an
## What a friend's weapon sounds like: when it comes to hand and when it moves. Your own you hear from `Player` without waiting.
func _heard(p: Dictionary, an: int, wp: int, at: Vector3) -> void:
	var n := Arms.named(p.get("arm", 0) & 31) if wp == 1 else ""; var doing: int = an if an in [Figures.LIGHT, Figures.HEAVY] else 0
	var shown: int = p.get("only", 0)
	if shown >= Figures.WAVE:   # a sleeve is heard with every sign
		if shown != p.get("signed", 0) and an == Figures.IDLE: Sfx.play("cloth", at)
	elif shown: doing = -shown
	p.signed = shown
	if n and n != p.get("held", n): Sfx.play(n + "_draw", at)
	if n: p.held = n
	if n and doing and doing != p.get("did", 0): Sfx.play(n + ("_draw" if doing == -Arms.SPEAR_SET else "_swing"), at, 1.0, 0.85 if doing == Figures.HEAVY else 1.0)
	p.did = doing
## Steel meets something near `at`: a blow that landed (`hit`, whose it was is told) or a raised guard (`block`, the nearest one who holds it up).
func ring(kind: String, at: Vector3, id := 0) -> void:
	if id == 0:
		var best := 2.5
		for i: int in people: var d: float = (people[i].pos as Vector3).distance_to(at); if d < best: best = d; id = i
	if not people.has(id): return
	var n := Arms.named((w.player.blade.arm() if id == w.my_id else people[id].get("arm", 0)) & 31); if n: Sfx.play(n + "_" + kind, at)
## Metres from a friend who runs along a wall to that wall, so that the feet are on it. 0: nobody knows.
func _wall_by(at: Vector3, yaw: float, left: bool) -> float:
	var far: float = Data.GAIT.reach; var o: Vector4 = w.terrain.nat.wall(at, far, Data.GAIT.ramp); var room := o.y if o.w > 0.0 else far; var s: Vector3 = w.solid.beside(at, room); if s: room = s.y
	if not w.fac.shell.is_empty(): var r := Vector3(cos(yaw), 0, -sin(yaw)) * (-1.0 if left else 1.0); room = minf(room, w.player.walls.panel(at, Vector3(signf(r.x), 0, 0) if absf(r.x) > absf(r.z) else Vector3(0, 0, signf(r.z))))
	return room if room < far else 0.0
## The middle of a body and its face. Whoever is carried or floats lies where they are, all others stand on it.
func middle(p: Dictionary) -> Vector3: return p.at + Vector3.UP * (0.08 if lies(p) else 0.42 if low(p) else 0.98)
func face(p: Dictionary) -> Vector3: return p.at + (w.figs.nat.neck(p.fig) if lies(p) or low(p) else Vector3.UP * 1.64)
static func lies(p: Dictionary) -> bool: return p.get("act", 0) in [Figures.CARRIED, Figures.FLOAT]
static func low(p: Dictionary) -> bool: return p.get("act", 0) == Figures.SLIDE or p.get("act", 0) == Figures.IDLE and p.get("only", 0) == Figures.REST
func seat(e: Dictionary) -> Vector3: return e.hand if e.has("hand") else _hold(e)
func _hold(e: Dictionary) -> Vector3:
	var at: Vector3 = worms.seat(e.id) if worms.known(e.id) else w.terrain.at(e.pos) + Vector3.UP * WR; var k: float = e.get("perch", 1.0); if k >= 1.0: return at
	var up := worms.climb(e.id, e.grip, k); up.y = maxf(up.y, w.terrain.height(up.x, up.z)); return up   # on hooks up the flank, always on the hide
## Somebody climbs on from where they stand.
func mount(e: Dictionary, from: Vector3) -> void: e.grip = from; e.perch = 0.0 if from.distance_to(w.terrain.at(e.pos)) < 60.0 * girth(e.sub) else 1.0; worms.grab(e.id, from); if e.perch < 1.0: e.hand = from
