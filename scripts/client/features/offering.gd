extends Feature
## What is seen of the part `offering`: the goods the next rank asks for besides manna, what of them is given, and the giving at the scriptorium.
## The card stands at the head of the Research window, the lintel shows the same in small (`HUD._owed_now`). The friend or fight that a rank asks for stands with it.

var given := {}; var at := 0   ## item -> how many were given, and the rank they are given for
var _asked := {}               ## number of a request -> [rank, {item: given once the host has done it}]
var can_fight := 0; var felled := []; var tamed := false   ## of this garden, as the host says: a guest does not know which keeps it never gets

func hello(d: Dictionary) -> void: given = d.get("given", {}).duplicate(); at = w.st.level + 1; state(d)
func state(d: Dictionary) -> void: can_fight = d.get("can", 0); felled = d.get("felled", []); tamed = d.get("tamed", false)
## The friend or fight still wanting for that rank, {} for none.
func foe(rank: int) -> Dictionary:
	var oath: Feature = w.features.get("fealty"); return Offering.foe(rank, felled.size(), can_fight, tamed, w.st.get("rep", []), oath.oath.keys() if oath else [])
func on(m: String, d: Variant) -> bool:
	if m != "offered": return false
	given = d[0].duplicate(); at = d[1]; w.hud.refresh(); return true

## What the next rank asks for, {} for nothing.
func asks() -> Dictionary: return w.offer(w.st.level + 1)
## How many of `k` are given, what you have just handed over among them.
func got(k: String) -> int:
	var next: int = w.st.level + 1; var n: int = given.get(k, 0) if at == next else 0
	for q in _asked: if _asked[q][0] == next: n = maxi(n, _asked[q][1].get(k, 0))
	return mini(n, asks().get(k, 0))
## Something of it is still to give.
func waits() -> bool: var a := asks(); return a.keys().any(func(k): return got(k) < a[k])
## How much of it is given, 0 to 1.
func share() -> float:
	var a := asks(); var n := 0.0; var of := 0.0
	for k in a: n += got(k); of += a[k]
	return n / of if of > 0.0 else 1.0
## What the stores could hand over of `k`, "": of all that is asked for. {item: n}
func can(k := "") -> Dictionary:
	var a := asks(); var r := {}
	for i in a:
		var n: int = a[i] - got(i); if not w.gratis: n = mini(n, w.st.storage.get(i, 0))
		if (k == "" or i == k) and n > 0: r[i] = n
	return r
func give(k := "") -> void:
	if w.hud.off("study") == 0.0 and not can(k).is_empty(): w.guess.act("offer", [k])
## For Guess, on the machine of a guest: request `q` hands over `k`.
func guess(q: int, k: String) -> void:
	var take := can(k); if take.is_empty(): return
	var after := {}; for i in take: after[i] = got(i) + take[i]
	_asked[q] = [w.st.level + 1, after]; w.guess._pay(q, take)
## The host has handled every request up to q, and what it gave us says what came of them.
func caught_up(q: int) -> void:
	for n in _asked.keys(): if n <= q: _asked.erase(n)

## The picture of a good, `s` across: its own where it has one, else the mark it goes by everywhere.
static func icon(k: String, s: float) -> Control: return UI.icon(k, s) if ResourceLoader.exists("res://assets/icons/%s.png" % k) else UI.Chip.make(k, s * 0.8)
## The card at the head of the Research window, nothing where the next rank asks for no goods.
func card(v: Control, hud: Node) -> void:
	var a := asks(); if a.is_empty(): return
	var p := UI.card(14); var q := UI.v(10); p.add_child(q); Search.mark(p, a.keys().map(func(k): return Data.ITEMS[k].name)); v.add_child(p); var head := UI.h(12); q.add_child(head)
	head.add_child(UI.label("Offering for %s" % Data.PROPHECIES[w.st.level + 1].title, 17, UI.BONE, "body", 600)); head.add_child(UI.gap())
	if a.size() > 1:
		var all := UI.button("Give all", give.bind(""), true, 13); head.add_child(all)
		var f := func() -> void: all.visible = waits(); all.disabled = hud.off("study") != 0.0 or can().is_empty()
		f.call(); hud.live.append(f)
	var row := UI.h(24); q.add_child(row)
	var fight := UI.label("", 15, UI.AMBER); q.add_child(fight)
	var told := func() -> void: var x := foe(w.st.level + 1); fight.visible = not x.is_empty(); fight.text = Offering.task(x) if x else ""
	told.call(); hud.live.append(told)
	for k: String in a:
		var c := UI.h(12); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(c); var pic := icon(k, 56); pic.custom_minimum_size.x = 56; c.add_child(pic)
		var t := UI.v(3); c.add_child(t); t.add_child(UI.label(Data.ITEMS[k].name, 15)); var line := UI.h(10); t.add_child(line)
		var n := UI.label("", 17, UI.AMBER, "num", 600); line.add_child(n); var have := UI.label("", 13, UI.DIM); have.size_flags_vertical = Control.SIZE_SHRINK_CENTER; line.add_child(have)
		var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(200, 10), Data.ITEMS[k].color); t.add_child(g)
		var b := UI.button("Give", give.bind(k), a.size() == 1, 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.add_child(b)
		var f := func() -> void:
			var had := got(k); var done: bool = had >= a[k]; n.text = "%s / %s" % [Data.fmt(had), Data.fmt(a[k])]; n.add_theme_color_override("font_color", UI.GOOD if done else UI.AMBER)
			have.text = "" if done else "%s in stores" % Data.fmt(w.st.storage.get(k, 0)); g.value = had / float(a[k]); b.visible = not done; b.disabled = hud.off("study") != 0.0 or can(k).is_empty()
		f.call(); hud.live.append(f)
