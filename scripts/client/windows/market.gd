extends "res://scripts/client/windows/wares.gd"
## The market: selling, the fleet, contracts and the houses, charters and parts to buy.

var tab := 0   ## Sell, Fleet, Contracts, Charters, Buy parts

func key() -> String:
	var s := w.st
	if tab == 1: return _fleet_key()
	if tab == 2: return "%d%s" % [s.level, s.contracts.map(func(c): return [c.on, c.item, c.n, c.house])]
	return "%s%d" % [s.claims, s.level] if tab == 3 else str(w.feature("years").now()) if tab == 0 else ""
func slot() -> String: return "market%d" % tab
func keeps() -> bool: return true

func draw(c: Control) -> void:
	hud._head(c, "Market", UI.tabs(["Sell", "Fleet", "Contracts", "Charters", "Buy parts"], tab, func(i): tab = i; hud._rebuild(), 13, true)); var v := UI.v(8); var s := w.st; var purse := Hud._count(""); UI.band(c).add_child(purse); UI.band(c).move_child(purse, 3); hud.live.append(func(): purse.text = "" if hud.right.visible else "◎ " + UI.short(w.st.credits)); hud.live.back().call(); var se: Search = hud._search(c) if tab in [0, 4] else null; hud._scroll(c, v, Vector2(976, 470 if se else 520))
	if se: se.scroll = hud.scroller; v.add_child(se.none); se.group(v, null, false); hud.live.append(se.sift)
	match tab:
		0:
			var ys: Feature = w.feature("years"); v.add_child(ys.card(hud.live)); hud._rows(ys.first(Data.ITEMS.keys()), func(k):
				var p := UI.card(10); var r := UI.h(8); p.add_child(r); r.add_child(UI.Chip.make(k, 26)); var n := UI.label(Data.ITEMS[k].name, 15); r.add_child(n); var mk := UI.label("", 13); mk.custom_minimum_size.x = 46; r.add_child(mk); var st := UI.label("", 15, UI.DIM); st.custom_minimum_size.x = 60; r.add_child(st); var pr := UI.label("", 15); pr.custom_minimum_size.x = 76; r.add_child(pr); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(90, 12), UI.GOOD); r.add_child(g); r.add_child(UI.gap())
				var sells: Array = [1, 50, 500].map(func(q): return UI.priced(UI.button(str(q), func(): w.guess.act("sell", [k, q]), false, 13), 64)); for b: Button in sells: r.add_child(b)
				var e := UI.typed(w.st.get("hoard", {}).get(k, 0), Data.HOARD_MOST, _hoard.bind(k)); e.tooltip_text = "\"All\" leaves this many"; var all := UI.priced(UI.button("All", func(): e.release_focus(); w.guess.act("sell", [k, 999999, true]), false, 13), 64); r.add_child(all); r.add_child(UI.label("Keep", 13, UI.DIM)); r.add_child(e)
				var also := UI.h(3); also.custom_minimum_size.x = 50; also.tooltip_text = "Also kept, for your goals"; also.add_child(UI.mark("goal", 14, UI.AMBER)); var more := UI.label("", 13, UI.AMBER); also.add_child(more); r.add_child(also)
				hud.live.append(func(): UI.retype(e, w.st.get("hoard", {}).get(k, 0)); var aim := w.for_goals(k); more.text = "+" + UI.short(aim); also.modulate.a = float(aim > 0)); hud.live.back().call()
				var note := UI.label("", 13, UI.DIM); note.position.y = 12; g.add_child(note); hud.live.append(func(): _sums(k, sells + [all], note)); hud.live.back().call()
				var f := func(): var have: int = w.st.storage.get(k, 0); st.text = Data.fmt(have); mk.text = ys.mark(k); mk.visible = mk.text != ""; mk.add_theme_color_override("font_color", ys.tone()); n.custom_minimum_size.x = 110.0 if mk.visible else 170.0; var now: float = w.st.price.get(k, w.value(k) * w.season(k)); pr.text = "◎ %.2f" % now; var full := now / w.value(k); g.value = minf(1.0, full); g.custom_minimum_size.x = 90.0 * clampf(full, 1.0, Data.CARAVAN.high); g.color = UI.GOOD.lerp(UI.BAD, clampf(1.0 - full, 0.0, 1.0)); p.set_meta("shown", have > 0 or w.st.price.has(k)); p.visible = p.get_meta("shown") and se.shows(p)
				Search.mark(p, [Data.ITEMS[k].name]); f.call(); hud.live.append(f); v.add_child(p); se.sift())
		1:
			_fleet(v, ["harvester", "boat", "dove", "thopter", "eagle"] + Data.GIANTS.keys())
		2:
			if s.contracts.is_empty(): v.add_child(UI.label("No offers. A house sends one every few minutes." if s.level >= 2 else "Houses send contracts once you are a %s." % Data.PROPHECIES[2].title, 15, UI.DIM))
			for i in s.contracts.size():
				var d: Dictionary = s.contracts[i]; var p := UI.card(14); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(d.item, 32)); var t := UI.v(2); r.add_child(t); t.add_child(UI.label("%s wants %d %s" % [Data.HOUSES[d.house].name, d.n, Data.ITEMS[d.item].name.to_lower()], 16)); var l := UI.label("", 14, UI.DIM); t.add_child(l); var b := UI.button("Deliver" if d.on else "Accept", func(): Net.send("deliver" if d.on else "accept", [i, d.item, d.house]), true); hud.live.append(func(): if i < w.st.contracts.size(): var q: Dictionary = w.st.contracts[i]; var got: int = q.get("got", 0); l.text = "Pays ◎ %s     %s left     %syou have %d" % [Data.fmt(d.pay), UI.clock(q.left), "%d delivered     " % got if got else "", w.st.storage.get(d.item, 0)]; b.disabled = d.on and w.st.storage.get(d.item, 0) < 1); hud.live.back().call(); r.add_child(UI.gap()); if d.on: r.add_child(hud._pin_button(d))
				r.add_child(b); v.add_child(p)
			for i in 4: v.add_child(_house(i))
		3:
			hud._rows(range(Data.ERGS.size()).filter(w.spice.bears), func(i): var d: Dictionary = Data.ERGS[i]; var p := UI.card(14); var r := UI.h(16); p.add_child(r); var rg := UI.Ring.new(46); rg.color = UI.SPICE; r.add_child(rg); hud.live.append(func(): rg.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); rg.text = "%d" % (rg.value * 100)); hud.live.back().call(); var t := UI.v(2); r.add_child(t); t.add_child(UI.label(d.name, 17, UI.BONE, "body", 600)); t.add_child(UI.label("%s manna, %d m out" % [UI.short(w.spice.nat.erg_total(i)), d.dist], 14, UI.DIM)); r.add_child(UI.gap()); var have: bool = s.claims[i]; var co := Data.charter_cost(i, w.crew); var b := UI.button("Yours" if have else (("◎ " + UI.short(co)) if s.level >= d.level else "Needs " + Data.PROPHECIES[d.level].title), func(): Net.send("charter", [i]), not have); b.disabled = have or s.level < d.level or s.credits < co; r.add_child(b); v.add_child(p); hud.live.append(func(): b.disabled = w.st.claims[i] or w.st.level < d.level or w.st.credits < co))
		4:
			v.add_child(UI.label("%d times what they sell for." % Data.BUY_MARKUP, 14, UI.DIM)); hud._rows(Data.BUYABLE, func(k): var p := UI.card(12); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); r.add_child(UI.label(Data.ITEMS[k].name, 16)); r.add_child(UI.gap()); v.add_child(p); r.add_child(UI.label("◎ %.1f each" % (Data.ITEMS[k].value * Data.BUY_MARKUP), 14, UI.DIM)); for n in [10, 50, 200]: r.add_child(UI.button("+%d" % n, func(): w.guess.act("buy", [k, n]), false, 13)); Search.mark(p, [Data.ITEMS[k].name]); se.sift())
## Under each sell button what it would bring, under the price bar how long until the price is back. Written anew only when something it hangs on has changed.
func _sums(k: String, sells: Array, note: Label) -> void:
	var have: int = w.st.storage.get(k, 0); var now := [have, w.kept_back(k), w.price(k), w.depth(k)]; if note.get_meta("key", []) == now: return
	note.set_meta("key", now); var counts := [mini(1, have), mini(50, have), mini(500, have), maxi(0, have - now[1])]
	for i in 4:
		var b: Button = sells[i]; var n: int = counts[i]; var got := w.sale(k, n); b.disabled = n <= 0; b.get_meta("sum").text = "" if n <= 0 else "◎ " + ("%.1f" % got if got < 100.0 else UI.short(got))
	var t := w.price_back(k); note.text = "back in %d min" % ceili(t / 60.0) if t > 0.0 else ""
## How one house thinks of you, what changed that last, and what a gift to it costs now. Neutral is in the middle of the bar.
static func bond_tone(k: String) -> Color: return {sworn = UI.BAD, hostile = UI.BAD, neutral = UI.AMBER, friend = UI.GOOD, ally = UI.GOOD}[k]
func _house(i: int) -> Control:
	var p := UI.card(12); var r := UI.h(18); p.add_child(r); var f: Feature = w.feature("wrath"); var a := UI.v(1); a.custom_minimum_size.x = 170; r.add_child(a); a.add_child(UI.label(Data.HOUSES[i].name, 15)); a.add_child(UI.label("Rival: " + Data.HOUSES[Wrath.rival(i)].name.trim_prefix("House of "), 13, UI.DIM))
	var b := UI.v(5); b.custom_minimum_size.x = 340; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(340, 12), UI.AMBER); b.add_child(g); var t := UI.h(8); b.add_child(t); var k := UI.label("", 14, UI.BONE, "body", 600); t.add_child(k); t.add_child(UI.gap()); var y := UI.label("", 13, UI.DIM); t.add_child(y)
	r.add_child(UI.gap()); var u := UI.label("", 14, UI.GOOD); r.add_child(u); var o := UI.button("", func(): Net.send("gift", [i]), false, 13); r.add_child(o)
	hud.live.append(func():
		var x: float = w.st.rep[i]; var n := Wrath.bond(x); var q: Array = f.why[i] if f.why else []; var c: float = f.gift_price(i); g.value = (x + 100.0) / 200.0; g.color = bond_tone(n); k.text = Data.BONDS.names[n]
		y.text = "%s  %+d" % [Wrath.WHY[q[0]], q[1]] if q else ""; u.text = "Truce " + UI.clock(f.truce[i]) if f.truce and f.truce[i] > 0 else ""; o.text = "Send gift  ◎ " + UI.short(c); o.disabled = w.st.credits < c or x >= 100.0)
	hud.live.back().call(); return p
func _hoard(n: int, k: String) -> void: Net.send("hoard", [k, n]); var h: Dictionary = w.st.get("hoard", {}).duplicate(); h[k] = n; w.st.hoard = h
