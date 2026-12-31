class_name Seasons extends Part
## The year: which season it is follows from the day alone, or from what was promised, so nothing of it is saved. What it does to fields and fires
## is reckoned in native/src/factory.rs (`season_by`), the light for sunflowers is `mod("sun")`. The numbers and words are `Data.SEASONS`.

const Y := Data.SEASONS
var _now := ""                     ## the season the factory goes by, "" until the first tick
var _day := -1                     ## the day it was looked at last
var _ice := false

func season() -> String: return s.promise().get("season", Data.season_of(s.days))
func mod(key: String) -> float: return float(Y.rows[season()].get("sun", 1.0)) if key == "sun" else 1.0
## Still water bears in winter, but not once the flood has begun.
func ice() -> bool: return season() == "winter" and not s.ending()

## Nobody is told of the season a world is opened in.
func tick(_dt: float) -> void:
	var now := season(); var first := _now == ""
	if now != _now:
		_now = now; var q: Dictionary = Y.rows[now]; s.fac.nat.season_by(PackedFloat32Array([q.get("grow", 1.0), q.get("harvest", 1.0), q.get("fuel", 1.0)])); s.mods_changed()
		if not first: s.toast("%s. %s" % [q.name, q.say], "faith"); s.happen("season", "", [now])
	if s.days != _day:
		if _day >= 0 and now != "winter" and not s.promise().has("season") and Data.season_of(s.days + 1) == "winter": s.toast("Winter comes tomorrow. Lay up what you will need", "faith")
		_day = s.days
	var on := ice()
	if first or on != _ice:   # the first time as well: another world may have left this ground frozen
		_ice = on; if s.terrain.has_method("freeze"): s.terrain.freeze(on)

## left: days of this season, today among them. Not where it never ends.
func state() -> Dictionary:
	var d := {now = season()}; if ice(): d.ice = true
	if not s.promise().has("season"): d.left = Y.days - posmod(s.days, Y.days)
	return d
func hello(_p: Sim.P) -> Dictionary: return state()
