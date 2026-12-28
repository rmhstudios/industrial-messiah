extends Feature
## Riding along with others. The seat is taken here at once, from what you see, and whoever gets off keeps the speed of what carried them.
## The rules are in scripts/sim/parts/village.gd.

const V := Data.VILLAGE; const FAST := 60.0   ## FAST: m/s, no leap is faster
var _on := 0; var _seat := 0; var _at := Vector3.INF; var _vel := Vector3.ZERO; var _sure := false   ## where you sat a frame ago, how fast that place moves, and has the host agreed that you sit there
var _yaw := 0.0; var _whip := 0.0; var _side := 0.0; var _rest := 0.0             ## the serpent you steer: where it looked, seconds of a hard turn, to which side
var _said := ""                                                                  ## who shook you off, while you fly

func busy() -> bool: return _said != "" and w.player.tumbling
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var p := w.player; if p.tumbling: return {text = _said} if _said else {}
	if p.on or p.vehicle or p.worm or not p.hands() or w.ents.load_(): return {}   # with a friend on your shoulder the prompt is to set them down, see Carry
	var best := {}; var least := INF
	for e: Dictionary in w.ents.view.values():
		if e.driver == 0 or e.driver == w.my_id or seats(e) == 0: continue
		var far := _far(e); if far < least and place(e) >= 0: least = far; best = {use = "along", id = e.id, text = "Ride along"}
	return best
static func seats(e: Dictionary) -> int: return V.seats.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, 0)
## Metres to where one gets on, or INF.
func _far(e: Dictionary) -> float:
	var at := w.player.p2()
	if e.kind == "worm":
		if e.state != "ride" or e.spd > V.slow or not w.ents.worms.known(e.id): return INF
		var r: Vector3 = w.ents.worms.back(e.id, EntView.RING).origin; var far := Vector2(r.x, r.z).distance_to(at); return far if far < V.flank else INF
	var up: float = e.x - w.player.pos.y if e.kind in Data.FLIES else w.ents.high(e); var gap := w.ents.gap(e, at); return gap if gap < V.near and up < V.high and not w.ents.aloft(e) else INF
## The first place nobody has, or -1.
func place(e: Dictionary) -> int:
	var taken := w.ents.people.values().filter(func(p): return p.on == e.id).map(func(p): return p.seat)
	for i in seats(e): if i not in taken: return i
	return -1
func use(t: Dictionary) -> bool:
	var e: Dictionary = w.ents.view.get(t.get("id", 0), {}); var i := place(e) if e else -1; if t.get("use", "") != "along" or i < 0: return false
	w.player.climb("along", [e.id, i], e.id, i, w.player.pos); Sfx.play("cloth", w.player.pos); return true

func state(d: Dictionary) -> void: w.fac.extra.store = float(d.get("store", 0.0)); w.fac.extra.mast = bool(d.get("mast", false))
## The same deck as on the host, for asking what may stand where. Most worlds never have one.
var deck: Deck: get = _get_deck
var _deck: Deck
func _get_deck() -> Deck:
	if _deck == null: _deck = Deck.new(w)
	return _deck
func hello(d: Dictionary) -> void: if d.has("rows"): deck.load(d.rows)
func on(m: String, d: Variant) -> bool:
	match m:
		"flung": _flung(d)
		"dadd": if deck.piece(d[0]) == null: deck.put(d[1], d[2], d[3], d[0])
		"dchest": var b := deck.piece(d[0]); if b and b.kind == "crate": b.data.chest = d[1]
		"ddel": for i: int in d: deck.take(i)
		"deck": deck.load(d)
		"dshot", "aboard": pass   # nobody walks up there yet, and nothing of it is drawn
		_: return false
	return true
func _flung(d: Array) -> void:
	var p := w.player; p.be_held(0, 0, p.pos); p.fling(d[0]); _on = 0; if not p.tumbling: return
	_said = "%s shook you off" % String(w.stat(d[1])[1]).replace("{", "").replace("}", ""); Pad.buzz(1.0, 1.0, 0.25); w.shake(0.4)

func step(dt: float) -> void:
	var p := w.player; if not p.tumbling: _said = ""
	_leap(p, dt); _steer(p, dt)
func _leap(p: Player, dt: float) -> void:
	var on_: int = p.on if p.on > 0 and p.seat < Sim.BELLY else 0
	if on_ == 0:
		if _on and _sure and p.on == 0 and not (p.dead or p.vehicle or p.worm or p.tumbling): p.vel = _vel.limit_length(FAST) + Vector3.UP * 2.0; p.grounded = false
		_on = 0; return
	if on_ != _on or p.seat != _seat: _on = on_; _seat = p.seat; _vel = Vector3.ZERO
	elif dt > 0.0: _vel = _vel.lerp((p.pos - _at) / dt, 1.0 - exp(-dt * 20.0))
	_at = p.pos; _sure = p.sat
## Two seconds of a hard turn throw off the last one behind you. Who will not have it stays, the host knows.
func _steer(p: Player, dt: float) -> void:
	_rest = maxf(0.0, _rest - dt); var e: Dictionary = w.ents.view.get(p.worm, {}) if p.worm else {}; if e.is_empty(): _whip = 0.0; return
	var by := angle_difference(_yaw, e.yaw) / maxf(dt, 0.001); _yaw = e.yaw; if absf(by) < V.whip or signf(by) != _side: _whip = 0.0; _side = signf(by); return
	_whip += dt; if _whip < V.whip_t or _rest > 0.0 or not w.ents.people.values().any(func(q): return q.on == e.id and q.seat < Sim.BELLY): return
	_whip = 0.0; _rest = V.rest; Net.send("along_shake")
