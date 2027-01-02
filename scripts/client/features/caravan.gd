extends Feature
## The merchants' camp: where it stands, what they would take from you, and what that does to its price. The rules are in `Caravan`, the
## numbers in `Data.CARAVAN`. They move on at once, but nothing vanishes before your eyes: the old camp stays until you are out of sight of it.

const C := Data.CARAVAN
const LEAVE := 90.0                    ## metres away from the old camp at which it is gone and the new one stands
const SEEN := 220.0; const NEAR := 14.0   ## between these it is marked in the picture
const WAIT := 1.5                      ## seconds until the host must have heard of a sample
const LAMP := Vector3(0, 1.98, -0.23)  ## the lantern under the awning
## What you walk around: x and z in the camp, which looks to -z, and metres around it. Posts, bales, jars, the table, who is there and their asses
const ROUND := [Vector3(-2.4, 2.75, 0.10), Vector3(2.4, 2.75, 0.10), Vector3(-2.4, -0.35, 0.10), Vector3(2.4, -0.35, 0.10), Vector3(-1.6, 2.05, 0.60), Vector3(-1.75, 1.2, 0.42), Vector3(1.7, 2.1, 0.56), Vector3(1.65, 1.3, 0.38), Vector3(2.1, 0.7, 0.2), Vector3(-2.05, 0.4, 0.3),
	Vector3(-0.5, 0.55, 0.42), Vector3(0.0, 0.55, 0.42), Vector3(0.5, 0.55, 0.42), Vector3(0.1, 1.3, 0.42), Vector3(0.98, -0.1, 0.32), Vector3(1.5, -0.77, 0.4), Vector3(3.2, 0.62, 0.55), Vector3(3.5, 0.08, 0.55), Vector3(-3.13, 1.17, 0.55), Vector3(-3.47, 0.73, 0.55), Vector3(0, 2.75, 0.3), Vector3(-0.9, 2.75, 0.3), Vector3(0.9, 2.75, 0.3)]
var at := Vector2.INF; var last := ""  ## where they are and what they had last, by the host's word
var stands := Vector2.INF              ## where you see them, see LEAVE
var _camp: Node3D; var _lamp := OmniLight3D.new(); var _row := []; var _bare := []; var _given := 0.0   ## _given: seconds in which they have had their sample already

func _ready() -> void: _lamp.light_color = Color(1.0, 0.76, 0.46); _lamp.omni_range = 8.0; _lamp.omni_attenuation = 1.1; _lamp.light_specular = 0.2; _lamp.position = LAMP; _lamp.visible = false

# ---------------------------------------------------------------- what the host tells
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	last = d.get("last", ""); var q: Vector2 = d.get("at", Vector2.INF); if q == at: return
	at = q; _given = 0.0; w.fac.keep_out.erase(_bare); if at.is_finite(): _bare = [at, C.room, "The merchants are camped here"]; w.fac.keep_out.append(_bare)
	if not at.is_finite() or not stands.is_finite() or w.player.p2().distance_to(stands) > LEAVE: _pitch(at)
func _pitch(q: Vector2) -> void:
	if stands.is_finite(): w.statics.erase(_row); w.garden.unroot(stands)
	stands = q; if _camp: _camp.visible = q.is_finite()
	if q.is_finite():
		if _camp == null: _camp = Mats.node("merchants"); _camp.add_child(_lamp); add_child(_camp)
		_camp.transform = _lie(q); _row = ["merchants", _camp.transform]; w.statics.append(_row); w.garden.root(q, 0.0, 5)
	if w.rt: w.rt.rocks.clear(); w.rt.told = []   # what stands still is told to the rays only once
## Its front to your home, and as steep as the ground is there: on a slope no leg hangs in the air.
func _lie(q: Vector2) -> Transform3D:
	var home: Factory.B = w.fac.home(); var to: Vector2 = home.center() - q if home else Vector2.UP; var turn := Basis(Vector3.UP, atan2(-to.x, -to.y)); var h := func(o: Vector2) -> float: return w.terrain.height(q.x + o.x, q.y + o.y)
	var sum := 0.0; var gx := 0.0; var gz := 0.0
	for i in 12: var o := Vector2.from_angle(i * TAU / 12.0) * 3.0; var y: float = h.call(o); sum += y; gx += y * o.x; gz += y * o.y
	var up := Vector3(-gx / 54.0, 1.0, -gz / 54.0).normalized()   # 54: the sum of o.x squared
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * turn, Vector3(q.x, sum / 12.0 + 0.02, q.y))

# ---------------------------------------------------------------- the sample
func here() -> bool: return at.is_finite() and stands == at and _given <= 0.0 and w.player.p2().distance_to(at) <= C.reach
func price(k: String) -> float: return w.st.price.get(k, w.value(k) * w.season(k))
## In fat years they lift a price above what is paid then, not above what it is worth, see `Caravan`.
func worth(k: String) -> float: return w.value(k) * minf(1.0, w.season(k))
func _cost() -> float: return float(Data.CREWS[w.crew].cost)
func pick() -> String: return Caravan.pick(w.my_stat()[Rows.Crew.PACK], last, worth, price, _cost(), w.st.players.size())
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	if w.player.on or not w.player.hands() or not here(): return {}
	var to := _camp.transform * Vector3(0, 1.1, 0.2) - o; if dir.dot(to) < 0.0 or dir.cross(to).length() > 2.6: return {}
	var k := pick(); if k: return {use = "sample", item = k, text = "Give %d %s  ◎ %.2f → %.2f" % [C.sample, Data.ITEMS[k].name.to_lower(), price(k), Caravan.lifted(price(k), worth(k), _cost(), w.st.players.size())]}
	var pack: Dictionary = w.my_stat()[Rows.Crew.PACK]; var enough := pack.keys().filter(func(i): return pack[i] >= C.sample and Data.ITEMS.has(i))
	if enough.is_empty(): return {use = "", text = "Bring %d of one thing" % C.sample}
	return {use = "", text = "They have %s. Bring another thing" % Data.ITEMS[last].name.to_lower() if enough.size() == 1 and enough[0] == last else "Nothing you carry can rise in price"}
func use(target: Dictionary) -> bool:
	if target.get("use", "") != "sample" or not here(): return true
	_given = WAIT; w.player.tools.gesture(Figures.USE); Sfx.play("silver", _camp.transform * Vector3(0, 1, 0)); w.guess.act("sample", [target.item]); return true
func step(dt: float) -> void:
	_given = maxf(0.0, _given - dt); if stands != at and w.player.p2().distance_to(stands) > LEAVE: _pitch(at)
	if _camp: _lamp.light_energy = 1.1 * w.sky.dark; _lamp.visible = w.sky.dark > 0.02
func round(p: Vector2, r: float) -> Vector2:
	if not stands.is_finite() or p.distance_squared_to(stands) > 36.0: return p
	for i in 2: for c: Vector3 in ROUND:
		var m := _camp.transform * Vector3(c.x, 0, c.y); var d := p - Vector2(m.x, m.z); var n := d.length(); if n < c.z + r: p = Vector2(m.x, m.z) + (d / n if n > 0.01 else Vector2.RIGHT) * (c.z + r)
	return p

# ---------------------------------------------------------------- where to find them
func marks() -> Array:
	var d := w.player.p2().distance_to(at) if at.is_finite() and stands == at else INF; return [[_camp.position + Vector3.UP * 4.4, "Merchants", UI.BONE]] if d > NEAR and d < SEEN else []
func map(c: Control, to: Callable) -> void:
	if not at.is_finite(): return
	var q: Vector2 = to.call(at); if q.is_finite(): c.draw_circle(q, 4.8, Color(UI.INK, 0.85), true, -1, true); c.draw_circle(q, 3.4, UI.GOOD, true, -1, true)
func on_map(m: Control, to_map: Callable, _k: float) -> void: if at.is_finite(): w.hud.draw_name(m, to_map.call(at) + Vector2(0, 12), "Merchants", 13, UI.GOOD)
func warm(stand: Node3D) -> void:
	var n := Mats.node("merchants"); n.scale = Vector3.ONE * 0.04; stand.add_child(n); var l: OmniLight3D = _lamp.duplicate(); l.visible = true; l.light_energy = 0.02; stand.add_child(l)
