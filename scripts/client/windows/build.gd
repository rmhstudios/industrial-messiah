extends Page
## The build menu: a card for each building of the chosen kind, with search and favourites.

var cat := 0 ## the kind that is open, an index into `Data.CATS`
var up_there := false ## while loading: as if you stood there


func size() -> Vector2:
	return Vector2(1152, 378)


func key() -> String:
	var s := w.st
	var t: int = s.techs.size()
	return "%d%s%s" % [t, hud.pick(), s.gifts.keys()]


## On the back of the Behemoth the menu is one page of its own.
func slot() -> String:
	return "deck" if hud.on_deck() else "build%d" % cat


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	var cards := UI.h(8)
	var deck: Array = Deck.kinds() if hud.on_deck() else []
	if deck:
		var count := Hud.count_label("")
		hud.header(c, "Build", count)
		hud.live.append(func(): count.text = "%d / %d" % [w.feature("village").deck.pieces(), Data.VILLAGE.pieces])
		hud.live.back().call()
	else:
		var pick := func(i):
			cat = i
			hud.rebuild()
		hud.header(c, "Build", UI.tabs(Data.CATS, cat, pick, UI.NOTE, true))
	var among: Array = deck
	if not deck:
		var listed := func(q):
			return Favourites.known(q) and (not Data.TROPHIES.has(q) or w.may_build(q))
		among = Data.BUILDINGS.keys().filter(listed)
	var shelf := Favourites.new(hud, cards, among, _card)
	c.add_child(shelf)
	hud.making.win.set_meta("shelf", shelf)
	hud.making.win.set_meta("search", shelf.edit)
	hud.live.append(shelf.refresh)
	var strip := ScrollContainer.new()
	strip.custom_minimum_size = Vector2(1068, 194)
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.add_child(shelf.holder())
	UI.bars(strip)
	c.add_child(strip)
	var all: Array = deck
	if not deck:
		var of_kind := func(q):
			return Data.BUILDINGS[q].cat == Data.CATS[cat] and (not Data.TROPHIES.has(q) or w.may_build(q))
		all = Data.BUILDINGS.keys().filter(of_kind)
	var first := hud.pick()
	var known_ := func(q): return w.may_build(q)
	hud.fill_rows(
			all.filter(func(q): return q == first)
			+ all.filter(func(q): return q != first and known_.call(q))
			+ all.filter(func(q): return q != first and not known_.call(q)),
			func(k): _card(cards, k, shelf)
	)


## The card of one building, put into r.
func _card(row: Control, kind: String, shelf: Favourites) -> Button:
	var info: Dictionary = Data.BUILDINGS[kind]
	var ok: bool = w.may_build(kind)
	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 176)
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not ok
	UI.faces(button, kind == hud.pick())
	button.tooltip_text = Data.about(kind, w.covenant)
	var column := UI.v(4)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 10
	column.offset_right = -10
	column.offset_top = 8
	column.offset_bottom = -8
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	var ic := UI.icon(kind, 88)
	if not ok:
		ic.modulate = Color(1, 1, 1, 0.35)
	column.add_child(ic)
	var title := UI.label(info.name, UI.NOTE, UI.BONE if ok else UI.FADED, "body", 500)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if ok:
		var co := UI.h(6)
		co.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(co)
		hud.live.append(_price.bind(co, kind))
		_price(co, kind)
	else:
		var needs := UI.label(Data.TECHS[info.tech].name, UI.NOTE, UI.FADED)
		needs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(needs)
	var pp: UI.Pips = w.feature("trowel").card_pips(kind) if ok else null
	if pp:
		button.add_child(pp)
		pp.position = Vector2((112.0 if not hud.on_deck() and Data.is_goal("build", kind) else 142.0) - pp.size.x, 9)
		hud.live.append(func(): pp.put(Tiers.rank(kind, w.feature("trowel").build_tier(kind))))
	if ok:
		button.pressed.connect(func(): hud.take(kind))
	if not hud.on_deck() and Data.is_goal("build", kind):
		var flag := UI.signed("goal", "", hud.toggle_goal.bind("build", kind), false, true)
		flag.custom_minimum_size = Vector2(30, 28)
		flag.position = Vector2(114, 6)
		UI.box_free(flag)
		button.add_child(flag)
		button.set_meta("also", flag)
		hud.live.append(
				func():
					var on := hud.has_goal("build", kind)
					flag.tooltip_text = "Drop goal" if on else "Set goal"
					flag.modulate = UI.AMBER if on else Color(1, 1, 1, 0.45),
		)
		hud.live.back().call()
	shelf.dress(button, kind)
	row.add_child(button)
	return button


func _price(co: Control, type: String) -> void:
	hud.fill_cost(co, w.feature("trowel").build_cost(type))
