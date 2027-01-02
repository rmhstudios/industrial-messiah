extends Page
## A window that sells vehicles and beasts: the market, and the stations where they are bought.


func _aimer(kind: String, k: String) -> Button:
	var b := UI.button("", hud.toggle_goal.bind(kind, k), false, UI.NOTE)
	hud.live.append(func(): b.text = "Drop goal" if hud.has_goal(kind, k) else "Set goal")
	hud.live.back().call()
	return b


## What can be bought: the same cards in the market, where they only say where to go, and at the station itself.
func _fleet(list: Control, kinds: Array) -> void:
	var seen := w.ents.view.values()
	var hc: int = seen.filter(func(e): return e.kind == "harvester" and e.sub == "").size()
	var tc: int = seen.filter(func(e): return e.kind == "thopter").size()
	for kind in kinds:
		var state: Array = {
			harvester = [hc >= int(Data.CREWS[w.crew].fleet), "%d of %d in the field" % [hc, Data.CREWS[w.crew].fleet]],
			thopter = [tc >= int(Data.THOPTER.most), "%d of %d in the field" % [tc, Data.THOPTER.most]],
		}.get(kind, [])
		if Data.BIRDS.has(kind):
			var info: Dictionary = Data.BIRDS[kind]
			var count: int = seen.filter(func(e): return e.kind == kind).size()
			state = [count >= int(info.most), "%d of %d in the field\n%s" % [count, info.most, info.say]]
		if kind == "boat":
			var count: int = seen.filter(func(e): return e.kind == kind).size()
			state = [count >= int(Data.BOAT.most), "%d of %d in the field\n%s" % [count, Data.BOAT.most, Data.BOAT.say]]
		if state.is_empty():
			var there: bool = seen.any(func(e): return e.sub == kind)
			state = [there, Data.GIANTS[kind].say + (" You have it" if there else "")]
		var cost: Dictionary = Data.ware(kind).cost
		var price: float = w.ware_price(kind)
		var card := UI.card(16)
		var row := UI.h(20)
		card.add_child(row)
		row.add_child(UI.icon(kind, 120))
		var words := UI.v(6)
		row.add_child(words)
		words.add_child(UI.label(Data.ware(kind).name, UI.LEAD, UI.BONE, "body", 600))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var about := UI.label(state[1], UI.NOTE, UI.DIM)
		words.add_child(UI.wrap(about, 300))
		words.add_child(UI.cost(cost, w.stock(), price, w.st.credits))
		list.add_child(card)
		var at: String = Data.SOLD_AT.get(kind, "")
		var button := UI.button("", _order.bind(kind, at), true)
		var side := UI.v(8)
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(side)
		side.add_child(button)
		if not state[0]:
			side.add_child(_aimer("buy", kind))
		hud.live.append(
				func():
					var known_: bool = w.st.techs.has(kind)
					var here: bool = at == "" or hud.off(at) == 0.0
					button.text = "Research first" if not known_ else ("Buy" if here else hud.station_hint(at))
					button.disabled = not known_ or here and (w.st.credits < price or w.cant_afford(cost) != ""),
		)
		hud.live.back().call()


func _fleet_key() -> String:
	var driven := w.ents.view.values().filter(func(e): return e.kind in Data.DRIVEN)
	return "%d,%s" % [w.st.techs.size(), driven.map(func(e): return e.id)]


func _order(k: String, at: String) -> void:
	if at != "" and hud.off(at) != 0.0:
		hud.go_to(at)
		return
	Net.send(k)
	hud.rebuild.call_deferred()
