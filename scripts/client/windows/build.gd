extends Page
## The build menu: a card for each building of the chosen kind, with search and favourites.

var cat := 0          ## the kind that is open, an index into `Data.CATS`
var up_there := false   ## while loading: as if you stood there

func size() -> Vector2: return Vector2(1152, 378)
func key() -> String: var s := w.st; var t: int = s.techs.size(); return "%d%s%s" % [t, hud.pick(), s.gifts.keys()]
## On the back of the Behemoth the menu is one page of its own.
func slot() -> String: return "deck" if hud._on_deck() else "build%d" % cat
func keeps() -> bool: return true

func draw(c: Control) -> void:
	var r := UI.h(8); var deck: Array = Deck.kinds() if hud._on_deck() else []
	if deck: var n := Hud._count(""); hud._head(c, "Build", n); hud.live.append(func(): n.text = "%d / %d" % [w.feature("village").deck.pieces(), Data.VILLAGE.pieces]); hud.live.back().call()
	else: hud._head(c, "Build", UI.tabs(Data.CATS, cat, func(i): cat = i; hud._rebuild(), 13, true))
	var shelf := Favourites.new(hud, r, deck if deck else Data.BUILDINGS.keys().filter(func(q): return Favourites.known(q) and (not Data.TROPHIES.has(q) or w.may_build(q))), _card); c.add_child(shelf); hud._making.win.set_meta("shelf", shelf); hud._making.win.set_meta("search", shelf.edit); hud.live.append(shelf.refresh)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(1068, 194); sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.add_child(shelf.holder()); UI.bars(sc); c.add_child(sc)
	var all := deck if deck else Data.BUILDINGS.keys().filter(func(q): return Data.BUILDINGS[q].cat == Data.CATS[cat] and (not Data.TROPHIES.has(q) or w.may_build(q))); var first := hud.pick()
	var known_ := func(q): return w.may_build(q)
	hud._rows(all.filter(func(q): return q == first) + all.filter(func(q): return q != first and known_.call(q)) + all.filter(func(q): return q != first and not known_.call(q)), func(k): _card(r, k, shelf))
## The card of one building, put into r.
func _card(r: Control, k: String, shelf: Favourites) -> Button:
	var d: Dictionary = Data.BUILDINGS[k]
	var ok: bool = w.may_build(k); var b := Button.new(); b.custom_minimum_size = Vector2(150, 176); b.focus_mode = Control.FOCUS_NONE; b.disabled = not ok; UI.faces(b, k == hud.pick())
	b.tooltip_text = Data.about(k, w.covenant); var v := UI.v(4); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 10; v.offset_right = -10; v.offset_top = 8; v.offset_bottom = -8; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v); var ic := UI.icon(k, 88); if not ok: ic.modulate = Color(1, 1, 1, 0.35)
	v.add_child(ic); var n := UI.label(d.name, 14, UI.BONE if ok else Color(UI.DIM, 0.75), "body", 500); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(n)
	if ok: var co := UI.h(6); co.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(co); hud.live.append(_price.bind(co, k)); _price(co, k)
	else: var l := UI.label(Data.TECHS[d.tech].name, 13, Color(UI.DIM, 0.75)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var pp: UI.Pips = w.feature("trowel").card_pips(k) if ok else null; if pp: b.add_child(pp); pp.position = Vector2((112.0 if not hud._on_deck() and Data.is_goal("build", k) else 142.0) - pp.size.x, 9); hud.live.append(func(): pp.put(Tiers.rank(k, w.feature("trowel").build_tier(k))))
	if ok: b.pressed.connect(func(): hud.take(k))
	if not hud._on_deck() and Data.is_goal("build", k): var g := UI.signed("goal", "", hud._aim.bind("build", k), false, true); g.custom_minimum_size = Vector2(30, 28); g.position = Vector2(114, 6); UI.box_free(g); b.add_child(g); b.set_meta("also", g); hud.live.append(func(): var on := hud._goal_is("build", k); g.tooltip_text = "Drop goal" if on else "Set goal"; g.modulate = UI.AMBER if on else Color(1, 1, 1, 0.45)); hud.live.back().call()
	shelf.dress(b, k); r.add_child(b); return b
func _price(co: Control, type: String) -> void: hud._fill_cost(co, w.feature("trowel").build_cost(type))
