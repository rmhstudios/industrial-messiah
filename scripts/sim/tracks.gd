class_name Tracks extends RefCounted
## How whatever runs on tracks gets about: round buildings with room to spare, and through nothing that is solid. The autopilot goes by `drive`,
## whoever sits at the wheel by `step`. The ground plan and the way through it are in native/src/roads.rs.

const SIDE := 1.2      ## metres the side of a hull always keeps from a building on its way
const ROOM := 8.0      ## metres more it keeps where there is room for it
const TURN := 0.9      ## radians a second
const DOCK := 14.0     ## metres from the middle of a pad at which it still unloads if it gets no closer
const YARD := 45.0     ## the same for the cottage, round which most people build
const QUEUE := 30.0    ## metres from a pad where the next one waits its turn
const SHUT := 60.0     ## seconds until it tries a place again that it could not reach

## What one vehicle has in mind.
class Trip:
	var to := Vector2.INF; var plan: Array[Vector2] = []; var part := false   ## part: the way ends short of `to`, because something is built round it
	var look := 0.0; var stuck := 0.0; var back := 0.0; var hold := 0.0; var crowd := 0.0   ## seconds: until it looks again, that it has not moved, it rolls back, it lets others go first, it goes round vehicles as well
	var shut := {}; var bad: Array[Vector2] = []; var said := -1e9   ## id of a building -> until when it is not tried again, places in a field it could not get to

static func half(kind: String, sub: String) -> Vector2: return Data.GIANTS[sub].half if Data.GIANTS.has(sub) else Data.FRUIT.hulls.get(kind, Vector2.ZERO)
## One more hull for `NativeRoads`, see there.
static func pack(r: PackedFloat32Array, at: Vector2, yaw: float, h: Vector2) -> void: r.append_array([at.x, at.y, yaw, h.x, h.y])
## Every vehicle on the ground that this one could run into. What it pulls comes along behind it.
static func others(s: Sim, e: Sim.Ent) -> PackedFloat32Array:
	var r := PackedFloat32Array(); var h := half(e.kind, e.sub).length()
	for o: Sim.Ent in s.parked():
		if o == e or o.kind == "wreck" and int(o.hopper) == e.id: continue
		var q := half(o.kind, o.sub); if o.pos.distance_to(e.pos) < h + q.length() + 12.0: pack(r, o.pos, o.yaw, q)
	return r

## Where a hull that wants to go from one place to another comes to: [place, yaw, how much of the way it made, 0 to 1]. It slides along what it
## meets. One that is in something already, because it was built there, may go wherever it is less so.
## steered: somebody is at the wheel. With its nose or tail against something it still turns, and gives way by the little that its corner needs.
static func step(roads: NativeRoads, at: Vector2, yaw: float, to: Vector2, turned: float, h: Vector2, giant: bool, hulls: PackedFloat32Array, steered := false) -> Array:
	if roads.depth(to, turned, h, giant, hulls) <= 0.0: return [to, turned, 1.0]
	var deep := roads.depth(at, yaw, h, giant, hulls) + 1e-4; var far := at.distance_to(to)
	var ways := [[to, turned], [to, yaw], [Vector2(to.x, at.y), turned], [Vector2(at.x, to.y), turned], [Vector2(to.x, at.y), yaw], [Vector2(at.x, to.y), yaw], [at, turned]]
	var arc := absf(angle_difference(yaw, turned)) * h.length()
	if steered and arc > 1e-5:
		var away := Vector2(sin(yaw), cos(yaw)) * arc * (1.0 if (to - at).dot(Vector2(-sin(yaw), -cos(yaw))) >= 0.0 else -1.0)
		ways = ways.slice(0, 4) + [[at, turned], [at + away * 0.5, turned], [at + away * 1.1, turned]] + ways.slice(4, 6)
	for q: Array in ways:
		if roads.depth(q[0], q[1], h, giant, hulls) <= (deep if deep > 1e-3 else 0.0): return [q[0], q[1], clampf(((q[0] as Vector2) - at).dot(to - at) / (far * far), 0.0, 1.0) if steered and far > 1e-5 else (q[0] as Vector2).distance_to(at) / far if far > 1e-5 else 1.0]
	return [at, yaw, 0.0]

## One tick of the autopilot towards `to`. True: it is there, or as near as it gets. Then `e.trip.part` says which.
static func drive(s: Sim, e: Sim.Ent, to: Vector2, speed: float, dt: float) -> bool:
	if e.trip == null: e.trip = Trip.new()
	var t := e.trip; var h := half(e.kind, e.sub); var giant := Data.GIANTS.has(e.sub); var roads := s.fac.roads()
	if t.to.distance_to(to) > 1.0 or not t.to.is_finite():
		if t.to.distance_to(to) > 8.0 or not t.to.is_finite(): t.stuck = 0.0; t.back = 0.0; t.hold = 0.0; t.crowd = 0.0
		t.to = to; t.plan.clear(); t.part = false; t.look = 0.0
	if e.pos.distance_to(to) < 2.5: t.part = false; return true
	var hulls := others(s, e); t.crowd = maxf(0.0, t.crowd - dt); t.look -= dt
	if t.back > 0.0:   # out of a tight spot the way it came in
		t.back -= dt; var b := Vector2(sin(e.yaw), cos(e.yaw)) * 3.0 * dt; var q := step(roads, e.pos, e.yaw, e.pos + b, e.yaw, h, giant, hulls); if q[2] < 0.5: t.back = 0.0
		e.pos = q[0]; return false
	if t.hold > 0.0: t.hold -= dt; return false
	if t.look <= 0.0:
		t.look = 1.0 if not t.plan.is_empty() else 8.0; if t.plan.is_empty() or not roads.clear(e.pos, t.plan[0], h.x, giant): _plan(t, e, roads, h.x + SIDE, giant, hulls)
	if t.plan.is_empty(): return t.part
	var on := t.plan[0]; if e.pos.distance_to(on) < (4.0 if t.plan.size() > 1 else 2.5): t.plan.pop_front(); return t.plan.is_empty()
	var d := on - e.pos; var want := atan2(-d.x, -d.y); var yaw := rotate_toward(e.yaw, want, dt * TURN); var off := absf(angle_difference(yaw, want))
	var go := Vector2(-sin(yaw), -cos(yaw)) * speed * dt * clampf(cos(off), 0.15, 1.0)
	if off > 0.6 and d.length() < 14.0: go *= 0.3   # it would only run in a ring round it
	var r := step(roads, e.pos, e.yaw, e.pos + go, yaw, h, giant, hulls); var turns := absf(angle_difference(e.yaw, r[1])) > 1e-4; e.pos = r[0]; e.yaw = r[1]
	t.stuck = maxf(0.0, t.stuck - dt) if r[2] > 0.3 or turns and off > 0.05 else t.stuck + dt
	if t.stuck > 1.0:
		t.stuck = 0.0; t.back = 1.8; t.crowd = 12.0; t.plan.clear(); t.look = 0.0
		if s.parked().any(func(o: Sim.Ent) -> bool: return o != e and o.kind == e.kind and o.id < e.id and o.pos.distance_to(e.pos) < h.length() * 2.0 + 6.0): t.hold = 3.0   # of two that meet, the older goes first
	return false
static func _plan(t: Trip, e: Sim.Ent, roads: NativeRoads, hard: float, giant: bool, hulls: PackedFloat32Array) -> void:
	t.plan.clear(); t.part = false
	if t.crowd <= 0.0 and roads.clear(e.pos, t.to, hard + ROOM, giant): t.plan.append(t.to); return
	t.plan.assign(roads.way(e.pos, t.to, hard, hard + ROOM, giant, hulls if t.crowd > 0.0 else PackedFloat32Array())); t.part = t.plan.is_empty() or t.plan[-1].distance_to(t.to) > 0.1

# ---------------------------------------------------------------- at the pad
## Whether its load runs into the pad from where it stands: on it, or with its nose or tail at the edge.
static func docks(e: Sim.Ent, b: Factory.B) -> bool:
	var d := b.center().distance_to(e.pos); if d < 7.0: return true
	if d > DOCK: return false
	var f := Vector2(-sin(e.yaw), -cos(e.yaw)) * half(e.kind, e.sub).y; return Factory.gap(b, e.pos + f) < 1.0 or Factory.gap(b, e.pos - f) < 1.0 or short(e)
static func by_home(e: Sim.Ent, at: Vector2) -> bool: var d := e.pos.distance_to(at); return d < 16.0 or d < YARD and short(e)
## It is at the end of a way that leads no nearer.
static func short(e: Sim.Ent) -> bool: return e.auto and e.trip != null and e.trip.part and e.trip.plan.is_empty()
## Somebody is nearer to the same pad: it waits a little way off, so that they can get out again.
static func queues(s: Sim, e: Sim.Ent, b: Factory.B) -> bool:
	var d := e.pos.distance_to(b.center()); if d > QUEUE: return false
	return s.parked().any(func(o: Sim.Ent) -> bool: return o != e and o.auto and o.pad == b.id and o.kind == "harvester" and o.state in ["home", "unload", "wait"] and (o.pos.distance_to(b.center()) < d - 0.01 or o.pos.distance_to(b.center()) <= d + 0.01 and o.id < e.id))
