extends Page
## A window that sells vehicles and beasts: the market, and the stations where they are bought.

func _aimer(kind: String, k: String) -> Button: var b := UI.button("", hud._aim.bind(kind, k), false, 13); hud.live.append(func(): b.text = "Drop goal" if hud._goal_is(kind, k) else "Set goal"); hud.live.back().call(); return b
## What can be bought: the same cards in the market, where they only say where to go, and at the station itself.
func _fleet(v: Control, kinds: Array) -> void:
	var seen := w.ents.view.values(); var hc: int = seen.filter(func(e): return e.kind == "harvester" and e.sub == "").size(); var tc: int = seen.filter(func(e): return e.kind == "thopter").size()
	for k in kinds:
		var q: Array = {harvester = [hc >= int(Data.CREWS[w.crew].fleet), "%d of %d in the field" % [hc, Data.CREWS[w.crew].fleet]], thopter = [tc >= int(Data.THOPTER.most), "%d of %d in the field" % [tc, Data.THOPTER.most]]}.get(k, [])
		if Data.BIRDS.has(k): var d: Dictionary = Data.BIRDS[k]; var n: int = seen.filter(func(e): return e.kind == k).size(); q = [n >= int(d.most), "%d of %d in the field\n%s" % [n, d.most, d.say]]
		if k == "boat": var n: int = seen.filter(func(e): return e.kind == k).size(); q = [n >= int(Data.BOAT.most), "%d of %d in the field\n%s" % [n, Data.BOAT.most, Data.BOAT.say]]
		if q.is_empty(): var there: bool = seen.any(func(e): return e.sub == k); q = [there, Data.GIANTS[k].say + (" You have it" if there else "")]
		var cost: Dictionary = Data.ware(k).cost; var price: float = w.ware_price(k)
		var p := UI.card(16); var r := UI.h(20); p.add_child(r); r.add_child(UI.icon(k, 120)); var t := UI.v(6); r.add_child(t); t.add_child(UI.label(Data.ware(k).name, 20, UI.BONE, "body", 600)); t.add_child(UI.label(q[1], 14, UI.DIM)); t.add_child(UI.cost(cost, w.stock(), price, w.st.credits)); r.add_child(UI.gap()); v.add_child(p)
		var at: String = Data.SOLD_AT.get(k, ""); var b := UI.button("", _order.bind(k, at), true); var s := UI.v(8); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(s); s.add_child(b); if not q[0]: s.add_child(_aimer("buy", k))
		hud.live.append(func(): var known_: bool = w.st.techs.has(k); var here: bool = at == "" or hud.off(at) == 0.0; b.text = "Research first" if not known_ else ("Buy" if here else hud._off_text(at)); b.disabled = not known_ or here and (w.st.credits < price or w.cant_afford(cost) != "")); hud.live.back().call()
func _fleet_key() -> String: return "%d,%s" % [w.st.techs.size(), w.ents.view.values().filter(func(e): return e.kind in Data.DRIVEN).map(func(e): return e.id)]
func _order(k: String, at: String) -> void:
	if at != "" and hud.off(at) != 0.0: hud.go_to(at); return
	Net.send(k); hud._rebuild.call_deferred()
