extends Feature
## How it stands with the houses, and what comes of it: whose field is whose, their parties on the maps, and the chains that hold a harvester until its load is
## gone. Who drives a harvester does so on their own machine, so that machine has to know of the chains as well: see `holds`. The rules are in
## scripts/sim/parts/wrath.gd.

const NEAR := 60.0        ## metres from a harvester, or from the middle of their band, to a raider who may have their hands on it
const FAITH := 1.2        ## seconds in which the host has to say that what looked like chains are chains
const LINKS := 24; const RUNS := 6; const LINK := 0.42; const FAR := 160.0   ## links of one chain at most, chains of a giant, metres from one link to the next, and from the camera to the last that is drawn
var why := []; var gifts := []; var truce := []   ## for each house, as the host says it: what moved it last, how many gifts it remembers, seconds of peace after its captain fell. []: nothing of the kind
var bands := []           ## as the host lists them: [id, kind, house, x, z, living, what they are after]
var chained := {}         ## harvester -> {at, left: seconds until its load is gone or INF, sure: seconds it still counts without the host's word}
var tug := 0.0            ## how hard the driver pulls at them
var _lay := {}            ## band -> [where they lie in wait, how many]. Nobody has told you, so no map tells it
var _mm: MultiMeshInstance3D; var _on := {}; var _hung := []   ## _on: harvester -> how far the chains have come round it, 0 to 1. _hung: how they hung in the last frame
var _t := 0.0

func _ready() -> void: _mm = Mats.multi(_link(), LINKS * RUNS * 4, false); _mm.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(_mm)
static func _link() -> TorusMesh: var m := TorusMesh.new(); m.inner_radius = 0.11; m.outer_radius = 0.25; m.rings = 10; m.ring_segments = 6; m.material = Mats.slot("dark"); return m

# ---------------------------------------------------------------- what the host says
func state(d: Dictionary) -> void:
	why = d.get("why", []); gifts = d.get("gift", []); truce = d.get("truce", []); bands = d.get("bands", []); var told := {}
	for q: Array in d.get("chains", []): told[q[0]] = true; _told(q[0], float(q[1]))
	for eid: int in chained.keys(): if not told.has(eid) and chained[eid].sure <= 0.0: _off(eid)
	_watch()
## What the next gift to that house costs, by the same sum as the host's.
func gift_price(house: int) -> float: return Wrath.price_at(w.st.level, Data.CREWS[w.crew].cost, gifts[house] if gifts else 0)
func _told(eid: int, left_: float) -> void:
	var c: Dictionary = chained.get_or_add(eid, {at = Vector2.INF, left = left_, sure = 0.0}); c.sure = 0.0
	if absf(c.left - left_) > 1.2: c.left = left_   # else it goes on evenly
func _off(eid: int) -> void:
	chained.erase(eid); var e: Dictionary = w.ents.view.get(eid, {}); if e: var at := w.terrain.at(e.pos); w.fx.sparks(at + Vector3.UP, 16); Sfx.play("clang", at)
## The chain has just gone round it, there. The next `state` may be half a second away, and until then its driver would drive on.
## A cable sounds the same, be it a wreck or a giant that it takes, but nobody is after those then.
func caught(eid: int, at: Vector3) -> void:
	if w.ents.view.get(eid, {}).get("kind", "") == "harvester" and _band(eid): chained[eid] = {at = Vector2(at.x, at.z), left = INF, sure = FAITH}
## The band that is after it, or after what it draws. []: none that anybody knows of.
func _band(eid: int) -> Array:
	for b: Array in bands: if b[Rows.BandState.KIND] == "party" and b[Rows.BandState.LIVE] > 0 and (b[Rows.BandState.AFTER] == eid or int(w.ents.view.get(b[Rows.BandState.AFTER], {}).get("hopper", 0)) == eid and w.ents.view[b[Rows.BandState.AFTER]].kind == "wreck"): return b
	return []

## Does it stand in chains? Not once you have cut down the last who held them, though the host has yet to hear.
func holds(eid: int) -> bool:
	if not chained.has(eid): return false
	var e: Dictionary = w.ents.view.get(eid, {}); if e.is_empty() or w.ents.aloft(e): return false
	var b := _band(eid); var far: float = NEAR + (Data.GIANTS[e.sub].half.y if Data.GIANTS.has(e.sub) else 0.0)
	for o: Dictionary in w.ents.view.values(): if o.kind == "enemy" and o.sub != "works" and (b.is_empty() or o.house == b[Rows.BandState.HOUSE]) and (o.pos.distance_to(e.pos) < far or b and o.pos.distance_to(Vector2(b[Rows.BandState.X], b[Rows.BandState.Z])) < NEAR): return true
	return false
## Where the host holds it: the driver's machine is always a little ahead, so it is drawn back that far.
func place(e: Dictionary) -> Array: var at: Vector2 = chained[e.id].at; return [at if at.is_finite() else e.srv, e.srv_yaw]
## Seconds until its load is gone. INF: nobody has said yet.
func left(eid: int) -> float: return ceilf(chained[eid].left) if chained.has(eid) else INF

# ---------------------------------------------------------------- who lies in wait
## A party that comes for a wreck lies beside the way home, and it is for you to see them. They are on the maps once they get up or lose somebody.
func _watch() -> void:
	var now := {}
	for b: Array in bands:
		if b[Rows.BandState.KIND] != "party" or b[Rows.BandState.LIVE] == 0 or w.ents.view.get(b[Rows.BandState.AFTER], {}).get("kind", "") != "wreck": continue
		var was: Array = _lay.get(b[Rows.BandState.ID], [Vector2(b[Rows.BandState.X], b[Rows.BandState.Z]), b[Rows.BandState.LIVE]]); now[b[Rows.BandState.ID]] = was if was and was[0].distance_to(Vector2(b[Rows.BandState.X], b[Rows.BandState.Z])) < 5.0 and was[1] <= b[Rows.BandState.LIVE] else []
	_lay = now
func lies(b: Array) -> bool: return not _lay.get(b[Rows.BandState.ID], []).is_empty()
## A raider no map, arrow or music may give away.
func hides(e: Dictionary) -> bool:
	if _lay.is_empty() or e.kind != "enemy": return false
	for b: Array in bands: if b[Rows.BandState.HOUSE] == e.house and lies(b) and Vector2(b[Rows.BandState.X], b[Rows.BandState.Z]).distance_to(e.pos) < 16.0: return true
	return false

# ---------------------------------------------------------------- the maps
func map(c: Control, at: Callable) -> void:
	for eid: int in chained:
		var e: Dictionary = w.ents.view.get(eid, {}); var q: Vector2 = at.call(e.pos) if e else Vector2.INF; if q.is_finite(): c.draw_arc(q, 6.5, 0, TAU, 24, Color(UI.INK, 0.85), 4.4, true); c.draw_arc(q, 6.5, 0, TAU, 24, UI.BAD, 2.0, true)
	for b: Array in bands:
		if b[Rows.BandState.KIND] != "party" or b[Rows.BandState.LIVE] == 0 or lies(b): continue
		var q: Vector2 = at.call(Vector2(b[Rows.BandState.X], b[Rows.BandState.Z])); if q.is_finite(): draw_banner(c, q, b[Rows.BandState.HOUSE])
## A pennon on its staff in the colour of the house, its foot where they are.
func draw_banner(c: Control, q: Vector2, house: int, col := Hues.house(house)) -> void:
	var s := 1.45 if Hues.signs else 1.0; var top := q + Vector2(0, -17) * s; var l := PackedVector2Array([top, top + Vector2(13, 4.5) * s, top + Vector2(0, 9) * s])
	c.draw_line(q, top, Color(UI.INK, 0.9), 5.0, true); c.draw_polyline(PackedVector2Array([l[0], l[1], l[2], l[0]]), Color(UI.INK, 0.9), 4.0, true); c.draw_line(q, top, UI.BONE, 1.8, true); Hues.fill(c, l, house, col)
## A field wears the colour of the house whose land it is, for whoever wants to know beforehand whom they will anger there.
func on_map(m: Control, to_map: Callable, k: float) -> void:
	for i in range(Data.ERGS.size()).filter(w.spice.bears): var h: int = w.feature("feuds").of(i); Hues.ring(m, to_map.call(Data.erg_center(i)), Data.ERGS[i].r * k + 3.5, Hues.house(h).lightened(0.12), h)
func map_side(v: VBoxContainer) -> void:
	var g := UI.grid(4, 12); v.add_child(g)
	for i in Data.HOUSES.size(): var h := UI.h(8); h.add_child(Hues.legend(i)); h.add_child(UI.label(Data.HOUSES[i].name.trim_prefix("House of "), UI.NOTE, UI.DIM)); g.add_child(h)

## How long until its load is gone, over every harvester but your own: that one says so at the foot of the picture.
func marks() -> Array:
	var r := []
	for eid: int in chained:
		var e: Dictionary = w.ents.view.get(eid, {}); var t := left(eid); if e and t < INF and eid != w.player.vehicle: r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + (34.0 if Data.GIANTS.has(e.sub) else 9.0), e.pos.y), "Chains " + UI.clock(t), UI.BAD])
	return r

# ---------------------------------------------------------------- the chains
func step(dt: float) -> void:
	_t += dt; tug = move_toward(tug, 0.0, dt * 2.0)
	for c: Dictionary in chained.values(): c.left = maxf(0.0, c.left - dt); c.sure = maxf(0.0, c.sure - dt)
	for eid: int in _on.keys(): if not holds(eid): _on.erase(eid)
	var cam := w.cam_pos(); var l := []; var now := []
	for eid: int in chained:
		if not holds(eid): continue
		_on[eid] = minf(1.0, _on.get(eid, 0.0) + dt * 2.6); var e: Dictionary = w.ents.view[eid]; var node: Node3D = e.get("node"); var hull := node.global_transform.orthonormalized() if node else Transform3D(Basis(Vector3.UP, e.yaw), w.terrain.at(e.pos))
		if hull.origin.distance_to(cam) < FAR: var pull := tug if eid == w.player.vehicle else 0.0; l.append([e, hull, _on[eid], pull]); now.append([eid, hull, _on[eid], _t if pull else 0.0])
	if now == _hung: return   # they hang still
	_hung = now; var k := 0; for q in l: k = _wind(q[0], q[1], q[2], q[3], k)
	_mm.multimesh.visible_instance_count = k
## Over the shell of a harvester, or from the flank of a giant, down to a peg in the ground on either side. They are flung over it once, then they hang, and stand taut while somebody pulls.
func _wind(e: Dictionary, hull: Transform3D, frac: float, pull: float, k: int) -> int:
	var big: bool = Data.GIANTS.has(e.sub); var h: Vector2 = Data.GIANTS[e.sub].half if big else Vector2(2.4, 3.6); var most := _mm.multimesh.instance_count
	for i in RUNS if big else 4:
		@warning_ignore("integer_division")
		var side := 1.0 if i % 2 else -1.0; var z: float = h.y * (float(i / 2) - 1.0) * 0.75 if big else i / 2 * 2.0; var way := PackedVector3Array()   # down the flank of a giant its garden is in the way
		if big: way.append(hull * Vector3(h.x * 0.8 * side, 5.5, z))
		else: for x in [0.0, 1.0, 2.0, 2.95]: way.append(hull * Vector3(x * side, 5.55 * sqrt(1.0 - pow(x / 4.2, 2.0)), z))
		var peg := hull * Vector3((h.x + 3.8) * side, 0.0, z * 1.2); peg.y = w.terrain.height(peg.x, peg.z); var last := way[-1]; var hangs := (peg - last).length(); var sag := lerpf(0.35, 0.05, pull); way.append(peg)
		var long := 0.0; for q in way.size() - 1: long += way[q].distance_to(way[q + 1])
		var n := mini(LINKS, ceili(long / LINK)); var q := 0; var gone := 0.0; var out := way[-1].direction_to(way[0]).cross(Vector3.UP).normalized()
		for j in n:
			if k >= most: return k
			var s := (j + 0.5) * long / n; if s > frac * long: break
			while q < way.size() - 2 and s > gone + way[q].distance_to(way[q + 1]): gone += way[q].distance_to(way[q + 1]); q += 1
			var u := (s - gone) / way[q].distance_to(way[q + 1]); var y := way[q].direction_to(way[q + 1]); var at := way[q].lerp(way[q + 1], u)
			if q == way.size() - 2: at += Vector3.DOWN * sag * 4.0 * u * (1.0 - u) * hangs * 0.2 + out * sin(_t * 31.0 + j * 1.7 + i) * 0.05 * pull; at.y = maxf(at.y, w.terrain.height(at.x, at.z) + 0.06)
			var x := out.rotated(y, PI * 0.5 * (j % 2)); _mm.multimesh.set_instance_transform(k, Transform3D(Basis(x, x.cross(y), y).orthonormalized() * Basis.from_scale(Vector3(0.8, 1.0, 1.25)), at)); k += 1
	return k
func warm(stand: Node3D) -> void: var m := Mats.multi(_link(), 1, false); m.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m)
