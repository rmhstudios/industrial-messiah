extends "res://scripts/client/windows/wares.gd"
## A station where vehicles or beasts are bought: garage, airfield, nest and jetty. `id` says which.

const SIZES := {garage = Vector2(940, 590), airfield = Vector2(940, 630), nest = Vector2(940, 610), jetty = Vector2(940, 460)}

func size() -> Vector2: return SIZES[id]
func key() -> String: return _fleet_key()
func keeps() -> bool: return true
func draw(c: Control) -> void:
	match id:
		"garage": _garage(c)
		"airfield": _airfield(c)
		"nest": _nest(c)
		"jetty": _jetty(c)

func _garage(c: Control) -> void:
	var ways := UI.h(8); ways.add_child(UI.button("Orders", hud.open.bind("orders"))); ways.add_child(hud._place("garage")); hud._head(c, Data.BUILDINGS.garage.name, ways); var v := UI.v(8); hud._scroll(c, v, Vector2(860, 420)); _fleet(v, ["harvester"])
	_mine(v, func(e): return e.kind == "harvester" and e.sub == "")
func _airfield(c: Control) -> void:
	hud._head(c, Data.BUILDINGS.airfield.name, hud._place("airfield")); var v := UI.v(8); hud._scroll(c, v, Vector2(860, 460)); _fleet(v, ["thopter"] + Data.GIANTS.keys()); _mine(v, func(e): return e.kind in ["thopter", "airlifter"] or Data.GIANTS.has(e.sub))
func _nest(c: Control) -> void:
	hud._head(c, Data.BUILDINGS.nest.name, hud._place("nest")); var v := UI.v(8); hud._scroll(c, v, Vector2(860, 460)); _fleet(v, Data.BIRDS.keys()); _mine(v, func(e): return Data.BIRDS.has(e.kind))
func _jetty(c: Control) -> void:
	hud._head(c, Data.BUILDINGS.jetty.name, hud._place("jetty")); var v := UI.v(8); hud._scroll(c, v, Vector2(860, 310)); _fleet(v, ["boat"]); _mine(v, func(e): return e.kind == "boat")
## What the crew already has of these, how full it is and where it stands.
func _mine(v: Control, which: Callable) -> void:
	hud._rows(w.ents.view.values().filter(which), func(e):
		var p := UI.card(12); var r := UI.h(14); p.add_child(r); var big: bool = Data.GIANTS.has(e.sub); var full: bool = e.kind == "harvester"
		if full: var ring := UI.Ring.new(40); ring.color = UI.SPICE; r.add_child(ring); hud.live.append(func(): var cap: float = Data.GIANTS[e.sub].cap if big else hud._harv(e).cap; ring.value = e.hopper / cap; ring.text = "%d" % (100.0 * e.hopper / cap))
		var l := UI.label("", 14); r.add_child(l); r.add_child(UI.gap()); var m := UI.label("", 14, UI.DIM); r.add_child(m); var home: Control = w.feature("recall").button(e); if home: r.add_child(home)
		v.add_child(p); var name_: String = Data.GIANTS[e.sub].name + ". " if big else (Data.BIRDS[e.kind].name + ". " if Data.BIRDS.has(e.kind) else "Fishing boat. " if e.kind == "boat" else "Wheel of eyes. " if e.kind == "thopter" else ("Cherub. " if e.kind == "airlifter" else ""))
		hud.live.append(func():
			var who: Array = w.st.players.filter(func(q): return q[0] == e.driver); l.text = name_ + (who[0][1] if who else (hud._halt(e) if hud._halt(e) else "On autopilot") if e.auto and not w.feature("wrath").chained.has(e.id) else "In chains" if w.feature("wrath").chained.has(e.id) else "On its way" if e.state in ["away", "land", "out", "home"] else "Stands still"); m.text = "%d m away" % e.pos.distance_to(w.player.p2())); hud.live.back().call())
