extends "res://scripts/client/windows/wares.gd"
## The market: selling, the fleet, contracts and the houses, charters and parts to buy.

var tab := 0 ## Sell, Fleet, Contracts, Charters, Buy parts


func key() -> String:
	var state := w.st
	if tab == 1:
		return _fleet_key()
	if tab == 2:
		var deals: Array = state.contracts.map(func(deal): return [deal.on, deal.item, deal.n, deal.house])
		return "%d%s" % [state.level, deals]
	if tab == 3:
		return "%s%d" % [state.claims, state.level]
	return str(w.feature("years").now()) if tab == 0 else ""


func slot() -> String:
	return "market%d" % tab


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	var pick := func(i):
		tab = i
		hud._rebuild()
	var pages := UI.tabs(["Sell", "Fleet", "Contracts", "Charters", "Buy parts"], tab, pick, 13, true)
	hud._head(c, "Market", pages)
	var list := UI.v(8)
	var purse := Hud._count("")
	UI.band(c).add_child(purse)
	UI.band(c).move_child(purse, 3)
	hud.live.append(func(): purse.text = "" if hud.right.visible else "◎ " + UI.short(w.st.credits))
	hud.live.back().call()
	var search: Search = hud._search(c) if tab in [0, 4] else null
	hud._scroll(c, list, Vector2(976, 470 if search else 520))
	if search:
		search.scroll = hud.scroller
		list.add_child(search.none)
		search.group(list, null, false)
		hud.live.append(search.sift)
	match tab:
		0:
			_sell(list, search)
		1:
			_fleet(list, ["harvester", "boat", "dove", "thopter", "eagle"] + Data.GIANTS.keys())
		2:
			_contracts(list)
		3:
			_charters(list)
		4:
			_buy(list, search)


func _sell(list: Control, search: Search) -> void:
	var years: Feature = w.feature("years")
	list.add_child(years.card(hud.live))
	var bare := UI.label("What your machines make is sold here.", 15, UI.DIM)
	list.add_child(bare)
	hud.live.append(
			func():
				bare.visible = not Data.ITEMS.keys().any(
						func(k): return w.st.storage.get(k, 0) > 0 or w.st.price.has(k)
				)
	)
	hud.live.back().call()
	hud._rows(years.first(Data.ITEMS.keys()), func(item): _good(list, search, years, item))


## The card of one good that can be sold.
func _good(list: Control, search: Search, years: Feature, item: String) -> void:
	var card := UI.card(10)
	var row := UI.h(8)
	card.add_child(row)
	row.add_child(UI.Chip.make(item, 26))
	var title := UI.label(Data.ITEMS[item].name, 15)
	row.add_child(title)
	var mark := UI.label("", 13)
	mark.custom_minimum_size.x = 46
	row.add_child(mark)
	var stored := UI.label("", 15, UI.DIM)
	stored.custom_minimum_size.x = 60
	row.add_child(stored)
	var price := UI.label("", 15)
	price.custom_minimum_size.x = 76
	row.add_child(price)
	var gauge := UI.Gauge.new(UI.Gauge.BAR, Vector2(90, 12), UI.GOOD)
	row.add_child(gauge)
	row.add_child(UI.gap())
	var sell_button := func(count):
		var sell := func(): w.guess.act("sell", [item, count])
		return UI.priced(UI.button(str(count), sell, false, 13), 64)
	var sells: Array = [1, 50, 500].map(sell_button)
	for button: Button in sells:
		row.add_child(button)
	var hoard := UI.typed(w.st.get("hoard", {}).get(item, 0), Data.HOARD_MOST, _hoard.bind(item))
	hoard.tooltip_text = '"All" leaves this many'
	var sell_all := func():
		hoard.release_focus()
		w.guess.act("sell", [item, 999999, true])
	var all := UI.priced(UI.button("All", sell_all, false, 13), 64)
	row.add_child(all)
	row.add_child(UI.label("Keep", 13, UI.DIM))
	row.add_child(hoard)
	var also := UI.h(3)
	also.custom_minimum_size.x = 50
	also.tooltip_text = "Also kept, for your goals"
	also.add_child(UI.mark("goal", 14, UI.AMBER))
	var more := UI.label("", 13, UI.AMBER)
	also.add_child(more)
	row.add_child(also)
	var retype := func():
		UI.retype(hoard, w.st.get("hoard", {}).get(item, 0))
		var aim := w.for_goals(item)
		more.text = "+" + UI.short(aim)
		also.modulate.a = float(aim > 0)
	hud.live.append(retype)
	hud.live.back().call()
	var note := UI.label("", 13, UI.DIM)
	note.position.y = 12
	gauge.add_child(note)
	hud.live.append(func(): _sums(item, sells + [all], note))
	hud.live.back().call()
	var update := func():
		var have: int = w.st.storage.get(item, 0)
		stored.text = Data.fmt(have)
		mark.text = years.mark(item)
		mark.visible = mark.text != ""
		mark.add_theme_color_override("font_color", years.tone())
		title.custom_minimum_size.x = 110.0 if mark.visible else 170.0
		var now: float = w.st.price.get(item, w.value(item) * w.season(item))
		price.text = "◎ %.2f" % now
		var full := now / w.value(item)
		gauge.value = minf(1.0, full)
		gauge.custom_minimum_size.x = 90.0 * clampf(full, 1.0, Data.CARAVAN.high)
		gauge.color = UI.GOOD.lerp(UI.BAD, clampf(1.0 - full, 0.0, 1.0))
		card.set_meta("shown", have > 0 or w.st.price.has(item))
		card.visible = card.get_meta("shown") and search.shows(card)
	Search.mark(card, [Data.ITEMS[item].name])
	update.call()
	hud.live.append(update)
	list.add_child(card)
	search.sift()


func _contracts(list: Control) -> void:
	var state := w.st
	var council: Feature = w.feature("council")
	var ruling := UI.label("", 15, UI.BONE, "body", 700)
	list.add_child(ruling)
	hud.live.append(
			func():
				ruling.text = council.ruling()
				ruling.visible = ruling.text != "",
	)
	hud.live.back().call()
	if state.contracts.is_empty():
		var none: String = (
				"No offers. A house sends one every few minutes." if state.level >= 2
				else "No offers yet. Houses send contracts from the rank %s on." % Data.PROPHECIES[2].title
		)
		list.add_child(UI.label(none, 15, UI.DIM))
	for i in state.contracts.size():
		_contract(list, i)
	for i in 4:
		list.add_child(_house(i))


func _contract(list: Control, i: int) -> void:
	var deal: Dictionary = w.st.contracts[i]
	var card := UI.card(14)
	var row := UI.h(14)
	card.add_child(row)
	row.add_child(UI.Chip.make(deal.item, 32))
	var column := UI.v(2)
	row.add_child(column)
	var wants: Array = [Data.HOUSES[deal.house].name, deal.n, Data.ITEMS[deal.item].name.to_lower()]
	column.add_child(UI.label("%s wants %d %s" % wants, 16))
	var terms := UI.label("", 14, UI.DIM)
	column.add_child(terms)
	var answer := func(): Net.send("deliver" if deal.on else "accept", [i, deal.item, deal.house])
	var button := UI.button("Deliver" if deal.on else "Accept", answer, true)
	hud.live.append(
			func():
				if i < w.st.contracts.size():
					var now: Dictionary = w.st.contracts[i]
					var got: int = now.get("got", 0)
					var delivered: String = "%d delivered     " % got if got else ""
					var have: int = w.st.storage.get(deal.item, 0)
					var said: Array = [Data.fmt(deal.pay), UI.clock(now.left), delivered, have]
					terms.text = "Pays ◎ %s     %s left     %syou have %d" % said
					button.disabled = deal.on and w.st.storage.get(deal.item, 0) < 1,
	)
	hud.live.back().call()
	row.add_child(UI.gap())
	if deal.on:
		row.add_child(hud._pin_button(deal))
	row.add_child(button)
	list.add_child(card)


func _charters(list: Control) -> void:
	hud._rows(range(Data.ERGS.size()).filter(w.spice.bears), func(i): _charter(list, i))


func _charter(list: Control, i: int) -> void:
	var state := w.st
	var info: Dictionary = Data.ERGS[i]
	var card := UI.card(14)
	var row := UI.h(16)
	card.add_child(row)
	var ring := UI.Ring.new(46)
	ring.color = UI.SPICE
	row.add_child(ring)
	hud.live.append(
			func():
				ring.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i))
				ring.text = "%d" % (ring.value * 100),
	)
	hud.live.back().call()
	var column := UI.v(2)
	row.add_child(column)
	column.add_child(UI.label(info.name, 17, UI.BONE, "body", 600))
	var size_and_way: Array = [UI.short(w.spice.nat.erg_total(i)), info.dist]
	column.add_child(UI.label("%s manna, %d m out" % size_and_way, 14, UI.DIM))
	row.add_child(UI.gap())
	var have: bool = state.claims[i]
	var cost := Data.charter_cost(i, w.crew)
	var offer: String = (
			("◎ " + UI.short(cost)) if state.level >= info.level
			else "Needs " + Data.PROPHECIES[info.level].title
	)
	var buy := func(): Net.send("charter", [i])
	var button := UI.button("Claimed" if have else offer, buy, not have)
	button.disabled = have or state.level < info.level or state.credits < cost
	row.add_child(button)
	list.add_child(card)
	hud.live.append(
			func(): button.disabled = w.st.claims[i] or w.st.level < info.level or w.st.credits < cost
	)


func _buy(list: Control, search: Search) -> void:
	list.add_child(UI.label("%d times what they sell for." % Data.BUY_MARKUP, 14, UI.DIM))
	hud._rows(Data.BUYABLE, func(item): _part(list, search, item))


## The card of one part that can be bought.
func _part(list: Control, search: Search, item: String) -> void:
	var card := UI.card(12)
	var row := UI.h(14)
	card.add_child(row)
	row.add_child(UI.Chip.make(item, 28))
	row.add_child(UI.label(Data.ITEMS[item].name, 16))
	row.add_child(UI.gap())
	list.add_child(card)
	row.add_child(UI.label("◎ %.1f each" % (Data.ITEMS[item].value * Data.BUY_MARKUP), 14, UI.DIM))
	for count in [10, 50, 200]:
		var buy := func(): w.guess.act("buy", [item, count])
		row.add_child(UI.button("+%d" % count, buy, false, 13))
	Search.mark(card, [Data.ITEMS[item].name])
	search.sift()


## Under each sell button what it would bring, under the price bar how long until the price is back. Written anew only
## when something it hangs on has changed.
func _sums(item: String, sells: Array, note: Label) -> void:
	var have: int = w.st.storage.get(item, 0)
	var now := [have, w.kept_back(item), w.price(item), w.depth(item)]
	if note.get_meta("key", []) == now:
		return
	note.set_meta("key", now)
	var counts := [mini(1, have), mini(50, have), mini(500, have), maxi(0, have - now[1])]
	for i in 4:
		var button: Button = sells[i]
		var count: int = counts[i]
		var got := w.sale(item, count)
		button.disabled = count <= 0
		button.get_meta("sum").text = (
				"" if count <= 0
				else "◎ " + ("%.1f" % got if got < 100.0 else UI.short(got))
		)
	var wait := w.price_back(item)
	note.text = "back in %d min" % ceili(wait / 60.0) if wait > 0.0 else ""


static func bond_tone(k: String) -> Color:
	return { sworn = UI.BAD, hostile = UI.BAD, neutral = UI.AMBER, friend = UI.GOOD, ally = UI.GOOD }[k]


## How one house thinks of you, what changed that last, and what a gift to it costs now. Neutral is in the middle of the
## bar.
func _house(i: int) -> Control:
	var card := UI.card(12)
	var row := UI.h(18)
	card.add_child(row)
	var wrath: Feature = w.feature("wrath")
	var names := UI.v(1)
	names.custom_minimum_size.x = 170
	row.add_child(names)
	names.add_child(UI.label(Data.HOUSES[i].name, 15))
	var rival: String = Data.HOUSES[Wrath.rival(i)].name.trim_prefix("House of ")
	names.add_child(UI.label("Rival: " + rival, 13, UI.DIM))
	var middle := UI.v(5)
	middle.custom_minimum_size.x = 340
	middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(middle)
	var gauge := UI.Gauge.new(UI.Gauge.BAR, Vector2(340, 12), UI.AMBER)
	middle.add_child(gauge)
	var line := UI.h(8)
	middle.add_child(line)
	var standing := UI.label("", 14, UI.BONE, "body", 600)
	line.add_child(standing)
	line.add_child(UI.gap())
	var reason := UI.label("", 13, UI.DIM)
	line.add_child(reason)
	row.add_child(UI.gap())
	var truce := UI.label("", 14, UI.GOOD)
	row.add_child(truce)
	var gift := UI.button("", func(): Net.send("gift", [i]), false, 13)
	row.add_child(gift)
	var parley: Feature = w.feature("parley")
	var negotiate := UI.button("Negotiate", func(): parley.open_on(i), false, 13)
	row.add_child(negotiate)
	var seal: Control = parley.Mark.new()
	seal.position = Vector2(-5, -5)
	negotiate.add_child(seal)
	hud.live.append(
			func():
				var rep: float = w.st.rep[i]
				var bond := Wrath.bond(rep)
				var why: Array = wrath.why[i] if wrath.why else []
				var price: float = wrath.gift_price(i)
				gauge.value = (rep + 100.0) / 200.0
				gauge.color = bond_tone(bond)
				standing.text = Data.BONDS.names[bond]
				reason.text = "%s  %+d" % [Wrath.WHY[why[0]], why[1]] if why else ""
				truce.text = "Truce " + UI.clock(wrath.truce[i]) if wrath.truce and wrath.truce[i] > 0 else ""
				gift.text = "Send gift  ◎ " + UI.short(price)
				gift.disabled = w.st.credits < price or rep >= 100.0 or w.feature("war").with(i)
				negotiate.visible = w.st.level >= Data.PARLEY.level
				seal.on = parley.told.offers.has(i),
	)
	hud.live.back().call()
	return card


func _hoard(n: int, item: String) -> void:
	Net.send("hoard", [item, n])
	var hoard: Dictionary = w.st.get("hoard", {}).duplicate()
	hoard[item] = n
	w.st.hoard = hoard
