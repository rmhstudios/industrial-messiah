extends Feature
## The year as you see it: the look glides into each season, ice bears in winter, and the journal says what each one does. The rules are in
## scripts/sim/parts/seasons.gd, the numbers in `Data.SEASONS`.

const Y := Data.SEASONS
var now := "spring"; var left := 0        ## as `Seasons` has them. left 0: it never ends here
var weights := Vector4(1, 0, 0, 0)        ## spring, summer, autumn, winter: how much of each is to be seen, together 1
var _from := weights; var _k := 1.0       ## what it glides from, and how far it has come
var _ice := false; var _seen := 0.0       ## does it bear, and how much of it is to be seen
const FORMS := 8.0                        ## seconds in which it comes and goes. What bears must look like it, so it does not wait for the rest of the garden

func hello(d: Dictionary) -> void: _take(d); _k = 1.0; _show(); _freeze(d.get("ice", false), true)   # at once for whoever comes in
func state(d: Dictionary) -> void: _take(d); _freeze(d.get("ice", false))
func _take(d: Dictionary) -> void:
	left = d.get("left", 0); var to: String = d.get("now", "spring"); if to == now: return
	_from = weights; _k = 0.0; now = to
func _freeze(still: bool, first := false) -> void:
	if still == _ice and not first: return
	_ice = still; w.terrain.freeze(still)
	if first: _seen = float(still); w.garden.ice(_seen)
func _goal() -> Vector4: var v := Vector4.ZERO; v[Y.rows.keys().find(now)] = 1.0; return v
func step(dt: float) -> void:
	if _k < 1.0: _k = minf(1.0, _k + dt / Y.glide); _show()
	if _seen != float(_ice): _seen = move_toward(_seen, float(_ice), dt / FORMS); w.garden.ice(_seen)
func _show() -> void:
	weights = _from.lerp(_goal(), _k)
	w.season_look(weights); w.garden.rush = lerpf(1.0, Y.rows.spring.rush, weights.x)

## How much of winter is to be seen, for the birds.
func winter() -> float: return weights.w
func title() -> String: return Y.rows[now].name
## Whether this one rests now.
func fallow(b: Factory.B) -> bool: return b.def.get("year", "") in ["crop", "hive"] and Y.rows[now].get("grow", 1.0) <= 0.0
## How many times as fast a building of that type eats its fuel just now.
func thirst(type: String) -> float: return float(Y.rows[now].get("fuel", 1.0)) if Data.BUILDINGS[type].get("year", "") == "bush" else 1.0

# ---------------------------------------------------------------- in the journal
func page() -> Array: return ["seasons", "Seasons"]
## The four of them in their order, the one that is on top of them with what is left of it. Where it is always one season, only that one.
func draw_page(c: Control) -> void:
	w.hud.header(c, "Seasons")
	for k: String in Y.rows:
		if left == 0 and k != now: continue
		var q: Dictionary = Y.rows[k]; var p := UI.card(10); c.add_child(p); var v := UI.v(2); p.add_child(v); var r := UI.h(12); v.add_child(r); r.add_child(UI.label(q.name, UI.LEAD, UI.STAMP if k == now else UI.BONE, "body", 700)); r.add_child(UI.gap())
		var t := UI.label("", UI.NOTE, UI.STAMP, "num", 600); r.add_child(t); v.add_child(UI.wrap(UI.label(q.say, UI.NOTE, UI.DIM), 640))
		if k != now: continue
		var f := func() -> void: t.text = "" if left == 0 else "Ends at midnight" if left == 1 else "%d days left" % left
		f.call(); w.hud.live.append(f)
