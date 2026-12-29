extends Feature
## What the client knows of the flood: what the host answers to `ark_list`, and that another garden follows.

var offer: Array = []   ## what could still go aboard: [part, kind, id, name, icon]

func on(m: String, d: Variant) -> bool:
	match m:
		"ark_list": offer = d[0]
		"ark_shut": Terrain.ahead(d[0])
		_: return false
	return true
func hello(d: Dictionary) -> void: if d.has("next"): Terrain.ahead(d.next)
## The ark has landed. The host says nothing more until everybody goes over, and that is no reason to worry. Crossing takes the last picture, without the screen's own signs.
func state(d: Dictionary) -> void:
	var was := now; now = d.get("phase", Flood.NONE); if now == Flood.NONE: _dry(); return
	var to: float = d.get("t", t); if was != now or absf(to - t) > 0.5: t = to
	if was == Flood.NONE: _shown = level()
	_rise(0.0)
	if now == Flood.LAND: Net.quiet = -1.0; w.hud.visible = false

# ---------------------------------------------------------------- the water
## Reckoned from the same table as on the host, so that it rises evenly between two of its words.
const LIE := 1.4   ## metres the back of a serpent lies under the water it swims in
var now := Flood.NONE; var t := 0.0; var _shown := 0.0; var _pace := Flood._hurry()
func level() -> float: return Data.flood_level(t if now == Flood.RAIN else Data.FLOOD.time, w.terrain.level)
func _rise(dt: float) -> void:
	var y := level(); _shown = move_toward(_shown, y, dt * 2.0 * _pace) if absf(y - _shown) < 3.0 else y
	w.fac.water = _shown; w.garden.lift(_shown); w.ents.worms.sea(_shown - LIE); w.ents.ride.sea(_shown)
func _dry() -> void:
	if w.fac.water == -INF: return
	w.fac.water = -INF; w.garden.lift(w.terrain.level); w.ents.worms.sea(-INF); w.ents.ride.sea(-INF)
func step(dt: float) -> void:
	rain.step(dt, 0.0 if not now in [Flood.RAIN, Flood.DARK] else 0.4 + 0.6 * smoothstep(5.0, 60.0, t) if now == Flood.RAIN else 1.0, 3.0)
	if now == Flood.NONE: return
	t += dt * _pace; _rise(dt)
var rain: Rain
func _ready() -> void: rain = Rain.new(w); add_child(rain)
func warm(stand: Node3D) -> void: var q := MultiMeshInstance3D.new(); q.multimesh = rain.multimesh; stand.add_child(q)
