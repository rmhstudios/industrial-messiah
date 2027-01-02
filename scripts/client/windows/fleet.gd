extends "res://scripts/client/windows/wares.gd"
## A station where vehicles or beasts are bought: garage, airfield, nest and jetty. `id` says which.

const SIZES := {
	garage = Vector2(940, 590),
	airfield = Vector2(940, 630),
	nest = Vector2(940, 610),
	jetty = Vector2(940, 460),
}


func size() -> Vector2:
	return SIZES[id]


func key() -> String:
	return _fleet_key()


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	match id:
		"garage":
			_garage(c)
		"airfield":
			_airfield(c)
		"nest":
			_nest(c)
		"jetty":
			_jetty(c)


func _garage(c: Control) -> void:
	var ways := UI.h(8)
	ways.add_child(UI.button("Orders", hud.open.bind("orders")))
	ways.add_child(hud.build_button("garage"))
	hud.header(c, Data.BUILDINGS.garage.name, ways)
	var list := UI.v(8)
	hud.add_scroll(c, list, Vector2(860, 420))
	_fleet(list, ["harvester"])
	_mine(list, func(e): return e.kind == "harvester" and e.sub == "")


func _airfield(c: Control) -> void:
	hud.header(c, Data.BUILDINGS.airfield.name, hud.build_button("airfield"))
	var list := UI.v(8)
	hud.add_scroll(c, list, Vector2(860, 460))
	_fleet(list, ["thopter"] + Data.GIANTS.keys())
	_mine(list, func(e): return e.kind in ["thopter", "airlifter"] or Data.GIANTS.has(e.sub))


func _nest(c: Control) -> void:
	hud.header(c, Data.BUILDINGS.nest.name, hud.build_button("nest"))
	var list := UI.v(8)
	hud.add_scroll(c, list, Vector2(860, 460))
	_fleet(list, Data.BIRDS.keys())
	_mine(list, func(e): return Data.BIRDS.has(e.kind))


func _jetty(c: Control) -> void:
	hud.header(c, Data.BUILDINGS.jetty.name, hud.build_button("jetty"))
	var list := UI.v(8)
	hud.add_scroll(c, list, Vector2(860, 310))
	_fleet(list, ["boat"])
	_mine(list, func(e): return e.kind == "boat")


## What the crew already has of these, how full it is and where it stands.
func _mine(list: Control, which: Callable) -> void:
	hud.fill_rows(
			w.ents.view.values().filter(which),
			func(ent):
				var card := UI.card(12)
				var row := UI.h(14)
				card.add_child(row)
				var big: bool = Data.GIANTS.has(ent.sub)
				var full: bool = ent.kind == "harvester"
				if full:
					var ring := UI.Ring.new(40)
					ring.color = UI.SPICE
					row.add_child(ring)
					hud.live.append(
							func():
								var cap: float = Data.GIANTS[ent.sub].cap if big else hud.harvester_spec(ent).cap
								ring.value = ent.hopper / cap
								ring.text = "%d" % (100.0 * ent.hopper / cap),
					)
				var doing_l := UI.label("", UI.NOTE)
				row.add_child(doing_l)
				row.add_child(UI.gap())
				var away := UI.label("", UI.NOTE, UI.DIM)
				row.add_child(away)
				var home: Control = w.feature("recall").button(ent)
				if home:
					row.add_child(home)
				list.add_child(card)
				var name_ := _named(ent)
				hud.live.append(
						func():
							var who: Array = w.st.players.filter(func(q): return q[Rows.Crew.PEER] == ent.driver)
							doing_l.text = name_ + _doing(ent, who)
							away.text = "%d m away" % ent.pos.distance_to(w.player.p2()),
				)
				hud.live.back().call(),
	)


## How the line about one of them begins.
func _named(ent) -> String:
	if Data.GIANTS.has(ent.sub):
		return Data.GIANTS[ent.sub].name + ". "
	if Data.BIRDS.has(ent.kind):
		return Data.BIRDS[ent.kind].name + ". "
	if ent.kind == "boat":
		return "Fishing boat. "
	if ent.kind == "thopter":
		return "Wheel of eyes. "
	return "Cherub. " if ent.kind == "airlifter" else ""


## What it is at. `who` is the row of the player who drives it, if anybody does.
func _doing(ent, who: Array) -> String:
	if who:
		return who[0][Rows.Crew.NAME]
	var chained: bool = w.feature("wrath").chained.has(ent.id)
	if ent.auto and not chained:
		var halt = hud.halt_reason(ent)
		return halt if halt else "On autopilot"
	if chained:
		return "In chains"
	return "On its way" if ent.state in ["away", "land", "out", "home"] else "Stands still"
