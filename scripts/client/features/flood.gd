extends Feature
## What the client knows of the flood: what the host answers to `ark_list`, and that another garden follows.

var rained := 0.0        ## seconds since the first drop, as `w.st.time` counts them
var hurry := 1.0         ## how fast the water rises, for tests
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
	var now: int = d.get("phase", Flood.NONE); w.fac.water = -INF if now == Flood.NONE else Data.flood_level(d.t if now == Flood.RAIN else Data.FLOOD.time, w.terrain.level)
	hurry = d.get("pace", 1.0); rained = (d.t if now == Flood.RAIN else Data.FLOOD.time + d.get("t", 0.0)) / hurry if now != Flood.NONE else 0.0
	if now == Flood.LAND: Net.quiet = -1.0; w.hud.visible = false
