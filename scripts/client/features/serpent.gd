extends Feature
## The crooked serpent as it is seen and heard, what its blows do to you, and yours to it. The rules are in scripts/sim/parts/serpent.gd, where it lies and
## how it moves in native/src/crooked.rs. All that moves is one MultiMesh for each part of each model, the plainer ones from `FAR` on.

const D := Data.SERPENT
const FAR := 320.0
const MODELS := {head = 1, neck = 1, neck_open = 1, seg = 25, seg_open = 25, tail = 1, scar = 2, mound = 180, coal = 90, breath = 1}
const WAKE_HOLD := 2.0             ## seconds of {use} at the horn
const UNIT := 1.75                 ## metres of one of the models at the size of a serpent of the grass, as in worm.rs
## What is heard and felt: act -> [seconds into it, sound, volume, pitch, shake].
const HEARD := {
	wake = [[0.0, "rumble", 1.6, 0.6, 0.3], [1.5, "rumble", 2.0, 0.5, 0.4], [3.9, "worm_roar", 2.0, 0.6, 0.6]],
	strike = [[0.1, "wormsign", 1.4, 0.7, 0.0], [1.8, "land", 2.0, 0.5, 0.6], [1.8, "explode", 1.0, 0.6, 0.0]],
	sweep = [[0.0, "rumble", 1.4, 0.8, 0.2], [1.1, "swing_heavy", 2.0, 0.4, 0.45]],
	swim = [[0.0, "rumble", 1.4, 0.7, 0.2]],
	burst = [[0.2, "rumble", 2.0, 0.9, 0.3], [1.5, "explode", 1.6, 0.5, 0.8], [1.8, "worm_roar", 1.8, 0.75, 0.0]],
	caught = [[0.0, "worm_roar", 1.6, 1.1, 0.4], [0.5, "land", 1.6, 0.6, 0.4]],
	breathe = [[0.1, "worm_roar", 1.2, 1.25, 0.0], [1.3, "kindle", 2.0, 0.5, 0.2], [2.3, "kindle", 2.0, 0.6, 0.15]],
	coil = [[0.0, "rumble", 1.6, 0.8, 0.25], [4.0, "rumble", 1.6, 0.9, 0.2], [9.0, "land", 2.0, 0.45, 0.7]],
	lay = [[0.0, "worm_roar", 1.4, 0.45, 0.4], [2.0, "land", 1.6, 0.5, 0.4], [2.6, "choir", 1.0, 0.8, 0.0]]}

var nat := NativeCrooked.new()
var mid := Vector2.ZERO            ## the middle of its place
var act := ""; var since := 0.0; var gone := 0.0; var to := Vector2.ZERO; var ring := D.ring; var whom := 0   ## as the host says, see Serpent._message
var tamed := false                 ## it is overcome in this garden, and nothing wakes it again
var share := 1.0; var open := false; var pinned := false; var coals: Array = []
var shown := {}                    ## model -> instances drawn this frame
var bar: VBoxContainer
var _many := {}                    ## model -> [near, far], each [[MultiMesh, place within the model, name of the part], ...]
var _fresh := true; var _before := 0.0; var _time := 0.0; var _dash := -1e9; var _hold := -1.0; var _what := ""; var _struck := -1e9
var _ring: UI.Ring; var _gauge: UI.Gauge; var _furrow: Array = []; var _bones: Array = []; var _trail: Array = []; var _lamps: Array = []; var _spoor := Vector2.INF; var _still := -1   ## _still: what was drawn last, 0 the furrow near by, 1 from far off, -1 something that moves

func _ready() -> void:
	nat.setup(w.terrain.nat); nat.rules(D); nat.sized(D.big); mid = Serpent.bed(w.terrain)
	var box := AABB(Vector3(-1100, -80, -1100), Vector3(2200, 500, 2200))
	for n: String in MODELS:
		var lods := []
		for lod: String in ["", "_far"]:
			var l := []
			for p: Dictionary in Mats.model("serpent/" + n + lod):
				var m := Mats.multi(p.mesh, MODELS[n]); m.custom_aabb = box; add_child(m); l.append([m.multimesh, p.xf, String(p.name)])
				for i in MODELS[n]: m.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
			lods.append(l)
		_many[n] = lods
	for i in 3: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.55, 0.22); l.omni_range = 22.0; l.light_energy = 3.0; l.light_specular = 0.3; add_child(l); _lamps.append(l)
	bar = UI.v(3); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; var name_l := UI.glow(UI.label("The crooked serpent", UI.LEAD, UI.BONE, "title", 600)); name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bar.add_child(name_l)
	_gauge = UI.Gauge.new(UI.Gauge.BAR, Vector2(400, 12), UI.RUST); bar.add_child(_gauge); bar.visible = false; w.hud.main.add_child(bar)
	_ring = UI.use_ring(); _ring.visible = false; w.hud.main.add_child(_ring)
	_lie_of_the_land()

func warm(stand: Node3D) -> void:
	for n: String in _many:
		for l: Array in _many[n]:
			for q: Array in l: var m := Mats.multi(q[0].mesh, 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m)

## The great furrow round its bed and the bones in the grass, which tell of it from the first day.
func _lie_of_the_land() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 27
	var a := 0.4
	while a < 5.6:
		var r := D.ring + 5.0 * sin(a * 7.0); var q := mid + Vector2.from_angle(a) * r; var way := Vector2.from_angle(a + PI * 0.5 + 0.5 * cos(a * 7.0))
		if not w.terrain.is_rock(q.x, q.y):
			for side in [-1.0, 1.0]:
				var at: Vector2 = q + way.orthogonal() * side * 6.5
				_furrow.append(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y) + side * 0.15) * Basis.from_scale(Vector3(2.0, rng.randf_range(0.8, 1.5), 1.9)), w.terrain.at(at) + Vector3.DOWN * 0.3))
		a += 7.0 / D.ring
	for i in 9:
		var q := mid + Vector2.from_angle(i * 2.4 + 0.7) * rng.randf_range(16.0, D.ring + 18.0); if w.terrain.is_rock(q.x, q.y): continue
		_bones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.2, 2.6)), w.terrain.at(q) + Vector3.DOWN * 0.4))
	for q: Dictionary in Mats.model("ribs"):
		var m := Mats.multi(q.mesh, maxi(1, _bones.size())); add_child(m); m.custom_aabb = AABB(Vector3(-1100, -80, -1100), Vector3(2200, 500, 2200))
		for i in _bones.size(): m.multimesh.set_instance_transform(i, _bones[i] * (q.xf as Transform3D))
		m.multimesh.visible_instance_count = _bones.size()

# ---------------------------------------------------------------- what the host says
func hello(d: Dictionary) -> void: state(d)
func on(m: String, d: Variant) -> bool:
	if m != "serpent": return false
	_begin(d); return true
func _begin(a: Array) -> void:
	var was := act
	act = a[Rows.SerpentWord.ACT]; gone = a[Rows.SerpentWord.GONE]; to = Vector2(a[Rows.SerpentWord.X], a[Rows.SerpentWord.Z]); ring = a[Rows.SerpentWord.RING]; since = a[Rows.SerpentWord.SINCE]; whom = a[Rows.SerpentWord.WHOM]; _before = since
	if act == "": _sleep()
	elif was == "": _fresh = true; share = 1.0; open = false; pinned = false; coals = []
func state(d: Dictionary) -> void:
	tamed = d.get("tamed", false)
	if not d.has("a"):
		if act != "": act = ""; _sleep()
		return
	var a: Array = d.a
	if a[Rows.SerpentWord.ACT] != act or absf(a[Rows.SerpentWord.SINCE] - since) > 1.5 or a[Rows.SerpentWord.GONE] != gone: _begin(a)
	share = d.hp; open = d.open; pinned = d.pinned; coals = d.coals
func _sleep() -> void:
	nat.forget(); coals = []; _trail = []; _hold = -1.0; _ring.visible = false; bar.visible = false; for l: OmniLight3D in _lamps: l.visible = false

# ---------------------------------------------------------------- every frame
## Metres its head has gone along the ring by now: only circling does it go on.
func along() -> float: return gone + (D.acts.circle.pace * clampf(since, 0.0, D.acts.circle.len) if act == "circle" else 0.0)
func fighting() -> bool: return act != "" and act != "lay"
## Where its head is, on the ground, as both sides reckon it.
func head_at() -> Vector2: return Serpent.head(mid, act, gone, to, ring, since)

func step(dt: float) -> void:
	_time += dt
	if w.player.dodge_t > 0.0: _dash = _time
	_holding(dt)
	if act != "":
		since += dt; shown = {}
		var head := nat.fight(act, since, along(), mid, ring, to, 0.0 if _fresh else dt)
		if not _fresh: _sounds(_before, since)
		_fresh = false
		_hurt(_before, since); _before = since
		_body(head)
	_bar(); var far := w.cam_pos().distance_to(nat.brow() if act != "" else w.terrain.at(mid)) > Levels.plain(FAR)
	var still := (1 if far else 0) if act == "" and coals.is_empty() else -1
	if still >= 0 and still == _still: return   # asleep: only the furrow is there, and it lies as it did
	_still = still; if act == "": shown = {}
	_ground(dt); _fire()
	for n: String in _many: _commit(n, far)

## Put so many of a model where they belong. What is not put in a frame is not drawn.
func _put(n: String, x: Transform3D, part := {}) -> void:
	if not shown.has(n): shown[n] = []
	shown[n].append([x, part])
func _commit(n: String, far: bool) -> void:
	var l: Array = shown.get(n, []); var count := mini(l.size(), MODELS[n])
	for lod in 2:
		for q: Array in _many[n][lod]:
			q[0].visible_instance_count = count if lod == int(far) else 0
			if lod != int(far): continue
			for i in count:
				var x: Transform3D = l[i][0]; var own: Transform3D = q[1]
				if l[i][1].has(q[2]): own.basis = l[i][1][q[2]]
				q[0].set_instance_transform(i, x * own)

func _body(head: Transform3D) -> void:
	var parts := {jaw = nat.jaw()}; for i in 4: parts["lid%d" % i] = nat.lid(i)
	_put("head", head, parts)
	var body: Array = nat.body(); var o := "_open" if open else ""
	_put("neck" + o, body[0]); for i in range(1, body.size()): _put("seg" + o, body[i])
	_put("tail", nat.tail()); _put("scar", body[4]); _put("scar", body[13] * Transform3D(Basis(Vector3.BACK, PI * 0.9), Vector3.ZERO))
	for x: Transform3D in nat.mounds(): _put("mound", x)
	var breathe: Dictionary = D.acts.breathe
	if act == "breathe" and since > breathe.hit[0] - 0.15 and since < breathe.hit[1] + 0.25:
		var m: Transform3D = nat.mouth(); var k := UNIT * D.big * 1.25 * clampf((since - breathe.hit[0] + 0.15) * 4.0, 0.1, 1.0)
		_put("breath", Transform3D(m.basis * Basis(Vector3.BACK, sin(_time * 23.0) * 0.5) * Basis.from_scale(Vector3(k * 1.2, k * 1.2, k)), m.origin))

## The furrow it leaves where it swims, and the one that was there before anybody came.
func _ground(dt: float) -> void:
	if act == "":
		for x: Transform3D in _furrow: _put("mound", x)
		return
	if act == "swim":
		var b: Vector3 = nat.brow(); var p := Vector2(b.x, b.z)
		if _spoor == Vector2.INF or p.distance_to(_spoor) > 7.0:
			var way := Vector2.ZERO if _spoor == Vector2.INF else (p - _spoor).normalized(); _spoor = p
			if way != Vector2.ZERO: _trail.append([w.terrain.at(p), atan2(-way.x, -way.y), 0.0]); w.fx.burst("land", w.terrain.at(p) + Vector3.UP)
	else: _spoor = Vector2.INF
	for i in range(_trail.size() - 1, -1, -1):
		var q: Array = _trail[i]; q[2] += dt
		if q[2] > 14.0: _trail.remove_at(i); continue
		var k := clampf((14.0 - q[2]) / 5.0, 0.0, 1.0)
		_put("mound", Transform3D(Basis(Vector3.UP, q[1]) * Basis.from_scale(Vector3(2.6, 1.6 * k, 2.2)), q[0] + Vector3.DOWN * 0.4))

## Lines of coals where its breath fell.
func _fire() -> void:
	var lit := 0
	for c: Array in coals:
		var a := Vector2(c[0], c[1]); var b := Vector2(c[2], c[3]); var rng := RandomNumberGenerator.new(); rng.seed = int(c[4]) * 7919
		var die := clampf(float(c[5]) / 3.0, 0.15, 1.0); var count := int(a.distance_to(b) / 1.1) + 1
		for i in count + 1:
			var p := a.lerp(b, float(i) / count) + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
			_put("coal", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.4, 2.6) * die), w.terrain.at(p)))
		if lit < _lamps.size(): var l: OmniLight3D = _lamps[lit]; l.visible = true; l.position = w.terrain.at((a + b) * 0.5) + Vector3.UP * 2.0; l.light_energy = 2.4 * die + 0.4 * sin(_time * 11.0 + lit * 2.0); lit += 1
		if randf() < 0.04: w.fx.burst("fire", w.terrain.at(a.lerp(b, randf())) + Vector3.UP * 0.3)
	for i in range(lit, _lamps.size()): _lamps[i].visible = false

func _sounds(a: float, b: float) -> void:
	for q: Array in HEARD.get(act, []):
		if not (q[0] >= a and q[0] < b): continue
		var at: Vector3 = nat.brow(); Sfx.play(q[1], at, q[2], q[3])
		if q[4] > 0.0: w.shake(q[4] * clampf(1.3 - w.cam_pos().distance_to(at) / 130.0, 0.0, 1.0))
		if q[1] in ["land", "explode"]:
			var c := w.terrain.at(Vector2(at.x, at.z))
			w.fx.burst("blast", c)
			for i in 8: w.fx.burst("land", c + Vector3(cos(i * 0.8) * 7.0, 0.3, sin(i * 0.8) * 7.0))

# ---------------------------------------------------------------- its blows on you
## Judged here, for your own player alone. A dash makes safe as it does against raiders, a guard or a parry does nothing against this.
func _hurt(a: float, b: float) -> void:
	var p := w.player; if not fighting() or w.ward == 2 or p.idle() or p.below() or p.dodge_t > 0.0 or w.playing() or Scene.running(): return
	var me := p.p2(); var air := p.pos.y - w.terrain.height(p.pos.x, p.pos.z)
	if not Serpent.meets(mid, act, gone, to, ring, a, b, me, air): return
	var n: float = D.acts[act].dmg; var row := w.my_stat()
	if row[Rows.Crew.SHIELD] > 0.0 and n < 25.0: var s := minf(row[Rows.Crew.SHIELD], n); row[Rows.Crew.SHIELD] -= s; n -= s; w.effect("shield", p.pos, 0)
	if n > 0.0: row[Rows.Crew.HP] = maxf(float(w.ward), row[Rows.Crew.HP] - n); w.on_message("hurt", [n, head_at()])
	w.guess.mine = Net.send("took", [D.acts[act].dmg, head_at(), true, ""]); if row[Rows.Crew.HP] <= 0.0: p.fall()

# ---------------------------------------------------------------- your blows on it
## A blow of yours came down, see EntView.cut. -> the part of it that was met, "" for none.
func cut(o: Vector2, yaw: float, weapon: String, strike: int) -> String:
	if not fighting() or act == "wake": return ""
	var reach: float = Data.WEAPONS[weapon].reach; var f := Vector2(-sin(yaw), -cos(yaw))
	var at := Vector3(o.x, w.player.pos.y + 1.2, o.y) + Vector3(f.x, 0, f.y) * reach * 0.6
	var part: String = ["", "head", "body", "back"][nat.part_at(at, reach * 0.6)]
	if part == "":
		for c: Array in coals:
			if Geometry2D.get_closest_point_to_segment(o, Vector2(c[0], c[1]), Vector2(c[2], c[3])).distance_to(o) <= D.douse: part = "coal"; break
	if part == "": return ""
	var dashed := _time - _dash <= Data.ARMS.stepped; _dash = -1e9
	Net.send("serpent_hit", [weapon, strike, part, dashed]); _ring_of(part, at, strike); return part
## What is seen and heard of it: the blow rings and sparks on shut scales, sinks in where they stand up or the head lies.
func _ring_of(part: String, at: Vector3, strike: int) -> void:
	if part == "coal": w.fx.burst("smoke", at + Vector3.DOWN); Sfx.play("sift", at, 1.4, 0.7); return
	var bared := open or part == "back" or part == "head" and Serpent.lies(act, since)
	if bared: w.fx.burst("ink", at); w.fx.sparks(at, 8); Sfx.play("hit", at, 1.4, 0.7)
	else: w.fx.sparks(at, 30); w.fx.flash(at, Color(1.0, 0.9, 0.65), 3.0, 8.0, 0.15); Sfx.play("clang", at, 1.6, 0.7 if strike < 3 else 0.55)
	_struck = _time

# ---------------------------------------------------------------- what you can do there
func _facing(dir: Vector3, at: Vector2) -> bool: var d := at - w.player.p2(); return d.length() < 1.2 or absf(Vector2(dir.x, dir.z).angle_to(d)) < 1.1
func _sounding() -> Factory.B:
	for b: Factory.B in w.fac.of("thumper"):
		if w.builds.active.has(b.id) and b.center().distance_to(mid) <= Data.DEEP_R and b.center().distance_to(w.player.p2()) <= 4.0: return b
	return null
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if p.on or p.vehicle or p.worm or p.dead or w.playing(): return {}
	if act == "":
		var b := _sounding() if not tamed else null; if b == null or not _facing(dir, b.center()): return {}
		if w.have("seal") < 1: return {use = "", text = "You need a seal of wrath"}
		return {use = "serpent_wake", horn = b.id, text = "Hold to wake it"}
	if act == "lay" and p.p2().distance_to(to) <= D.reach and _facing(dir, to):
		if not w.has_gear("hooks"): return {use = "", text = "You need a shepherd's crook"}
		return {use = "serpent_tame", text = "Hold to lay your hand on it"}
	return {}
func use(t: Dictionary) -> bool:
	if t.get("use", "") in ["serpent_wake", "serpent_tame"]: _what = t.use; _hold = 0.0; return true
	return false
func released(_a: String) -> void: _hold = -1.0
func _holding(dt: float) -> void:
	var t: Dictionary = w.player.target; var holding: bool = _hold >= 0.0 and t.get("by", "") == id and t.get("use", "") == _what
	_hold = _hold + dt if holding else -1.0; _ring.visible = holding
	if not holding: return
	var long: float = WAKE_HOLD if _what == "serpent_wake" else D.tame; _ring.value = _hold / long; _ring.position = _ring.get_parent_control().size * 0.5 + Vector2(36, -27)
	if _hold >= long: Net.send(_what, [t.horn] if _what == "serpent_wake" else []); w.player.tools.gesture(Figures.USE); _hold = -1.0; _ring.visible = false

# ---------------------------------------------------------------- the rest
func _bar() -> void:
	bar.visible = fighting() and w.player.p2().distance_to(mid) < D.near * 1.4
	if not bar.visible: return
	_gauge.value = share; _gauge.color = UI.RUST if not open else UI.AMBER
	bar.position = Vector2((bar.get_parent_control().size.x - bar.size.x) * 0.5, 14.0)
func crowns() -> bool: return bar.visible
## Nobody walks through what of it lies on the ground.
func round(p: Vector2, r: float) -> Vector2: return p if act == "" else nat.aside(p, r)
func on_map(m: Control, to_map: Callable, _k: float) -> void:
	w.hud.draw_name(m, to_map.call(mid) + Vector2(0, 15), "The crooked serpent", 13, UI.BONE)   # under the name of the deep
