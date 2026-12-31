extends Feature
## The building you point at comes into your hand, as it stands there. On empty ground, the last one you had.

var last := ""      ## the type you had in hand last
var along := []     ## [recipe, filter] that comes with it, [] for a fresh one
var _rot := 0

func command(a: String) -> bool:
	if a != "copy": return false
	var p := w.player; if not p.hands() or not p.stands() or w.playing(): return true
	var b: Factory.B = w.feature("village").pointed(Data.VILLAGE.reach) if p.decked() else under(p.sky.ray()[0], p.sky.ray()[1])
	if b: take(b)
	elif last != "" and (not p.decked() or last in Data.DECK_MAY): if _hand(last, along): p.rot = _rot
	return true

func take(b: Factory.B) -> void:
	if b.type in ["hub", "hatch"]: w.hud.toast("Nobody builds that", "bad"); return
	if not w.may_build(b.type): var d: Dictionary = Data.BUILDINGS[b.type]; w.hud.toast("%s has to be won first" % d.name if d.has("writ") else "%s has to be learned first" % Data.TECHS[d.tech].name, "bad"); return
	var deck := w.player.decked()
	if Tiers.OF.has(b.type): w.feature("trowel").chosen[b.type] = b.tier
	if _hand(b.type, [] if deck else _settings(b)): w.player.rot = b.rot
func _hand(type: String, with: Array) -> bool:
	w.player.set_build(type); if w.player.build != type: return false
	last = type; along = with; Sfx.play("click"); return true
## What was set on it, without the marks of a gift, see `Factory.mark`.
func _settings(b: Factory.B) -> Array:
	if not b.kind in ["crafter", "sorter", "port"] and not Factory.draws(b.type): return []
	var r := str(Factory.keeps(b)) if b.kind == "port" else (b.recipe if Data.RECIPES.has(b.recipe) else "")
	return [r, b.filter.trim_prefix(Factory.GIFT)]

## The first building along the ray, or null: machines and streams by their field and height, pieces of a room where the ray goes through them.
func under(o: Vector3, d: Vector3) -> Factory.B:
	var f: Factory = w.fac; var a := o
	for i in int((Trowel.REACH + o.distance_to(w.player.pos)) * 4.0):
		var q := a + d * 0.25; var t := Factory.tile(q)
		var wall := f.edge(Factory.tile(a), t); if wall and q.y > wall.level and q.y < wall.level + Data.ROOM_H: return _near(wall)
		var roof := f.piece(t, 1); if roof and (a.y - roof.level - Data.ROOM_H) * (q.y - roof.level - Data.ROOM_H) <= 0.0: return _near(roof)
		var g: float = w.terrain.height(q.x, q.z); var m := f.at(t)
		if m:
			var base := f.level_at(m.pos); if q.y < (g if is_nan(base) else base) + (0.6 if Factory.beltlike(m) or m.type == "track" else 1.5 + m.size * 1.4): return _near(m)
		var floor_ := f.piece(t, 0); if floor_ and q.y <= floor_.level: return _near(floor_)
		if q.y < g: return null
		a = q
	return null
func _near(b: Factory.B) -> Factory.B: return b if Factory.gap(b, w.player.p2()) <= Trowel.REACH else null

## Chosen in a menu: a fresh one, whatever came along before.
func chose() -> void: along = []
func step(_dt: float) -> void:
	var p := w.player; if p.build == "": return
	if p.build != last: last = p.build; along = []
	_rot = p.rot
## What the request to build carries after the rest: the tier, then what comes along.
func more(type: String) -> Array:
	var t = w.feature("trowel"); return [t.build_tier(type)] + along if type == last and along else t.more(type)
func ghost_word(type: String, _at: Vector2) -> String:
	if type != last or along.is_empty(): return ""
	var l := PackedStringArray()
	if Data.RECIPES.has(along[0]): l.append(Data.ITEMS[Data.RECIPES[along[0]].output.keys()[0]].name)
	var goods := Factory.picks(along[1]).filter(func(k): return Data.ITEMS.has(k)).map(func(k): return Data.ITEMS[k].name)   # or a group of power, which is no good
	if goods: l.append(("All but " if along[1].begins_with(Factory.BUT) else "") + ", ".join(goods))
	if Data.BUILDINGS[type].kind == "port": l.append("keeps %s" % along[0])
	return ", ".join(l)
