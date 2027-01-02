class_name Guess
extends RefCounted
## Shows the result of your own action at once instead of after a trip to the host and back. Each guess remembers the
## number of the request it belongs to. When the host reports that request as handled, its word replaces the guess.
## The host's own client needs none of this: its requests are answered immediately.

const NEVER := 1 << 62                ## the number of a request that no word on handled ones ever reaches
const TEMP := 1 << 30                 ## ids from here on are buildings the host has not confirmed yet
var w; var _next := TEMP; var _temps := {}; var _undo := {}; var _under := {}; var spent: Array = []   ## spent: [request, items taken, solars taken]. _under: number of a guess -> what it took the place of, as `World.placed` takes it
var mine := 0                         ## last request that changed your own health or pack

func act(a: String, d := []) -> void:
	if a == "deck_remove" and int(d[0]) >= TEMP: w.feature("village").fell(0, d[0]); w.hud.refresh(); return
	if a == "remove" and int(d[0]) >= TEMP: _cancel(w.fac.all.get(d[0])); return   # not confirmed yet: remove it once it is
	var b: Factory.B = w.fac.all.get(d[0]) if a in ["remove", "rotate", "recipe", "filter", "tend"] else null; if b and b.id >= TEMP: return
	var q := Net.send(a, d); if Net.sim: return
	if a in ["build", "line", "remove", "raise", "clear", "move"]: w.feature("undo").asked = q
	match a:
		"build": _put(q, d[0], d[1], d[2], false, d[3] if d.size() > 3 else 1, d.slice(4))
		"line":
			for t in d[1]:
				if t.size() > 2: _put(q, "tunnel", t[0], t[1], false, t[2])
				else: _put(q, d[0], t[0], t[1], false, d[2] if d.size() > 2 else 1, d.slice(3))
		"raise": w.feature("trowel").guess(q, d)
		"offer": w.feature("offering").guess(q, d[0])
		"clear": w.feature("undo").guess_clear(q, d[0])
		"move": w.feature("moving").guess(q, d)
		"undo": w.feature("undo").guess(q)
		"remove": if b and b.type not in ["hub", "hatch"] and w.fac.held(b) == "" and not (b.type == "track" and w.fac.rails.over(b.pos.x, b.pos.y)): spend(q, w.back(Factory.worth(b, w.covenant)), 0.0, -1); forget_built(q, b)
		"rotate": if b and Factory.turns(b): w.fac.set_rot(b, (b.rot + 1) % 4); _changed(b, q)
		"recipe": if b: w.fac.set_recipe(b, d[1]); _changed(b, q)
		"filter": if b: w.fac.set_filter(b, d[1]); _changed(b, q)
		"deck_build": _raise(q, d[0], d[1], d[2], d[3] if d.size() > 3 else 1)
		"deck_line": for t in d[1]: _raise(q, d[0], t[0], t[1], d[2] if d.size() > 2 else 1)
		"deck_raise": w.feature("trowel").guess(q, d, true)
		"deck_remove":
			var back := {}; for x: Factory.B in w.feature("village").fell(q, d[0]): for c: Dictionary in [w.back(Tiers.price(x.type, x.tier, w.covenant)), x.data.get("chest", {})]: for k in c: back[k] = back.get(k, 0) + c[k]
			spend(q, back, 0.0, -1)
		"deck_load":
			var f: Factory.B = w.feature("village").deck.piece(d[0]); var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); if f == null or f.kind != "crate": return
			for k in p.keys(): var n := mini(p[k], f.def.cap - Deck.filled(f.data.chest)); if n > 0: f.data.chest[k] = f.data.chest.get(k, 0) + n; p[k] -= n; if p[k] <= 0: p.erase(k)
			w.my_stat()[Rows.Crew.PACK] = p; mine = q
		"sell":
			var n := mini(d[1], w.st.storage.get(d[0], 0) - (w.kept_back(d[0]) if d.size() > 2 and d[2] else 0))
			if n > 0: spend(q, {d[0]: n}, -w.sale(d[0], n))
		"buy": var c: float = Data.ITEMS[d[0]].value * Data.BUY_MARKUP * d[1]; if w.st.credits >= c and w.st.storage.get(d[0], 0) + d[1] <= w.st.cap: spend(q, {d[0]: -d[1]}, c)
		"deposit":
			var p: Dictionary = w.my_stat()[Rows.Crew.PACK]; var got := {}; var left := {}
			for k in p: var n := clampi(int(w.st.cap - w.st.storage.get(k, 0)), 0, p[k]); if n > 0: got[k] = -n
			for k in p: if p[k] + got.get(k, 0) > 0: left[k] = p[k] + got.get(k, 0)
			spend(q, got); w.my_stat()[Rows.Crew.PACK] = left; mine = q
		"sample":
			var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); p[d[0]] = p.get(d[0], 0) - Data.CARAVAN.sample; if p[d[0]] <= 0: p.erase(d[0])
			w.my_stat()[Rows.Crew.PACK] = p; mine = q
		"tend":   # the harvest. What it eats out of your pack the host knows better
			var n := mini(b.data.get("ripe", 0), w.pack_max() - w.pack_load()) if b else 0; if n > 0: n += Farm.more(n, w.pack_max() - w.pack_load() - n, w.gift("glean")); var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); var k: String = Data.recipes_for(b.type)[0]; p[k] = p.get(k, 0) + n; w.my_stat()[Rows.Crew.PACK] = p; mine = q
		"fish": if d[1] > 0: var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); var k := Fish.kind(d[0]); p[k] = p.get(k, 0) + d[1]; w.my_stat()[Rows.Crew.PACK] = p; mine = q
		"feast": if w.cant_afford(Data.FEAST.cost) == "": pay(q, Farm.meal(w.st.storage))
		"wonder_offer": pay(q, Wonders.price(d[0], float(Data.CREWS[w.crew].cost)))
		"ark_give": spend(q, {d[0]: d[1]})
		"temple_give": w.my_stat()[Rows.Crew.PACK] = w.feature("temple").rest(); mine = q
		"feed": if w.have("canned") >= Data.MULTITUDE.feed: pay(q, {canned = Data.MULTITUDE.feed})
		"withdraw":
			var n := mini(d[1], mini(w.st.storage.get(d[0], 0), w.pack_max() - w.pack_load())); var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); if n > 0: spend(q, {d[0]: n}); p[d[0]] = p.get(d[0], 0) + n; w.my_stat()[Rows.Crew.PACK] = p; mine = q
	w.hud.refresh()

## The mirror of Sim.economy.pay: with `sv_freebuild` the host takes nothing, so nothing is taken here for the meantime.
func pay(q: int, items: Dictionary) -> void: spend(q, {} if w.gratis else items)
func spend(q: int, items: Dictionary, solars := 0.0, times := 1) -> void:
	var d := {}; for k in items: d[k] = items[k] * times
	spent.append([q, d, solars]); _take(d, solars)
## A price that the host pays only a while after it has handled the request. It stays off your stores until the host says that it is paid, `paid`,
## or that it never will be, `spare`. Both take what this gives back, null for whoever hosts.
func owe(items: Dictionary) -> Variant:
	if Net.sim: return null
	pay(NEVER, items); return spent[-1]
func paid(o: Variant) -> void: if o != null: _drop(o)   # the next word on the stores has it taken off
func spare(o: Variant) -> void: if o != null and _drop(o): for k in o[1]: w.st.storage[k] = w.st.storage.get(k, 0) + o[1][k]
## The host did only a part of it: `items` is what stays paid.
func settle(o: Variant, items: Dictionary) -> void:
	if o == null or not _drop(o): return
	for k in o[1]: w.st.storage[k] = w.st.storage.get(k, 0) + o[1][k]
	if items: spend(o[0], items)
func _drop(o: Array) -> bool:
	for i in spent.size(): if is_same(spent[i], o): spent.remove_at(i); return true
	return false
func _take(d: Dictionary, solars: float) -> void: w.st.credits -= solars; for k in d: w.st.storage[k] = w.st.storage.get(k, 0) - d[k]
func _changed(b: Factory.B, q: int) -> void: b.data.asked = q; w.builds.touch(b); w.builds.around(b.pos)

func _put(q: int, type: String, pos: Vector2i, rot: int, prepaid := false, tier := 1, set_up := []) -> void:
	if type == "room":
		var all: Dictionary = w.fac.kit_cost(pos, rot, w.mod("build_cost")); if w.fac.can_place(type, pos, rot) != "" or w.cant_afford(all) != "": return
		pay(q, all); for k in Factory.kit(pos, rot): if not w.fac.shell.has(Factory.key(k[0], k[1], k[2])): _put(q, k[0], k[1], k[2], true)
		return
	var d: Dictionary = Data.BUILDINGS[type]; var there: Factory.B = w.fac.at(pos)
	if there and there.type == type and there.kind == "belt" and there.id < TEMP and there.rot != posmod(rot, 4): w.fac.set_rot(there, posmod(rot, 4)); _changed(there, q); return
	var lamp: bool = type == "beacon" and there != null and there.type == "track" and there.id < TEMP   # it takes the place of a tile that the host knows
	var free := _free(type); var cost: Dictionary = (w.feature("trowel").build_cost(type, tier) if tier > 1 else Data.tile_cost(type, pos, Data.scaled(Data.cost_in(type, w.covenant), w.mod("build_cost")), w.covenant)) if not prepaid and not free else {}; if not Data.knows(d, w.st.techs) and not free or d.kind != "shell" and there != null and not lamp or w.fac.can_place(type, pos, rot) != "" or w.cant_afford(w.outlay(type, cost)) != "": return   # replacing a belt is left to the host
	var moved: Factory.B = null
	if d.get("one", false): for o: Factory.B in w.fac.of(d.kind).duplicate(): moved = _moved(q, o)
	if cost: pay(q, cost)
	# the list is a row of `Rows.Built`
	_stand(q, [0, type, pos, posmod(rot, 4), float(d.hp)] + (Factory.mark(d.kind) if free else ["", ""]), there if lamp else moved)
	if d.kind == "tent": w.feature("tent").wake_here(q)
	if tier > 1 and not free: w.feature("trowel").fit(_next - 1, tier, false)
	if set_up: var b: Factory.B = w.fac.all[_next - 1]; w.fac.set_up(b, set_up, w.can_make); w.builds.touch(b)
## What the crew has one of is pitched elsewhere: the old one goes, and comes back if the host will not have it. Gives it, to be remembered by the new one.
func _moved(q: int, o: Factory.B) -> Factory.B:
	if o.id >= TEMP: _back(o.id); return null   # a guess itself: the host takes it down when it comes to it
	spend(q, w.back(Factory.worth(o, w.covenant)), 0.0, -1); w.gone(o.id, false); return o
## Whether there is a gift of it left, after those that you put up and the host has not counted yet.
func _free(type: String) -> bool:
	var n: int = w.st.gifts.get(type, 0); if n > 0: for id in _temps: var b: Factory.B = w.fac.all.get(id); n -= int(b != null and b.type == type and Factory.given(b))
	return n > 0
func _stand(q: int, d: Array, was: Factory.B) -> void:
	# the list is a row of `Rows.Built`
	var id := _next; _next += 1; _temps[id] = q; if was: _under[id] = [was.id, was.type, was.pos, was.rot, was.hp, was.recipe, was.filter]
	d[Rows.Built.ID] = id; w.placed(d, true)
## Taken down. Where a lamp stood there is track again.
func forget_built(q: int, b: Factory.B) -> void:
	# the list is a row of `Rows.Built`
	w.gone(b.id, false); if b.type == "beacon": _stand(q, [0, "track", b.pos, 0, float(Data.BUILDINGS.track.hp), "", ""], b)
## The host will not have it, or you do not want it after all: what was there before is there again.
func _back(id: int) -> void: _temps.erase(id); w.gone(id, false); if _under.has(id): w.placed(_under[id], false); _under.erase(id)
## The host took it away meanwhile, so it does not come back.
func lost(id: int) -> void: for k in _under.keys(): if _under[k][Rows.Built.ID] == id: _under.erase(k)
## The same on the back of the Behemoth. The feature `village` keeps what stands there.
func _raise(q: int, type: String, at: Vector2i, rot: int, tier: int) -> void:
	var cost: Dictionary = w.feature("trowel").build_cost(type, tier); if w.cant_afford(cost) == "" and w.feature("village").raise(q, type, at, rot, _next, tier): _next += 1; pay(q, cost)
func _cancel(b: Factory.B) -> void: if b: _undo[_name(b.type, b.pos, b.rot)] = true; _back(b.id)
## A real building arrives. Takes away the guess that stood there. True if you have seen this one already.
func confirm(d: Array) -> bool:
	if Net.sim: return false
	if Data.BUILDINGS[d[Rows.Built.TYPE]].kind == "shell":
		var s: Factory.B = w.fac.shell.get(Factory.key(d[Rows.Built.TYPE], d[Rows.Built.POS], d[Rows.Built.ROT])); if s == null or s.id < TEMP: return false
		_temps.erase(s.id); w.gone(s.id, false, true); return s.type == d[Rows.Built.TYPE]
	var n: int = Data.BUILDINGS[d[Rows.Built.TYPE]].size; var same := false
	for y in n: for x in n:
		var o: Factory.B = w.fac.at(d[Rows.Built.POS] + Vector2i(x, y)); if o and o.id >= TEMP: same = same or (o.type == d[Rows.Built.TYPE] and o.pos == d[Rows.Built.POS]); _temps.erase(o.id); _under.erase(o.id); w.gone(o.id, false, true)
	return same
static func _name(type: String, pos: Vector2i, rot: int) -> String: return "%s%s%d" % [type, pos, rot if Data.BUILDINGS[type].kind == "shell" else 0]
func confirmed(d: Array) -> void: var k := _name(d[Rows.Built.TYPE], d[Rows.Built.POS], d[Rows.Built.ROT]); if _undo.has(k): _undo.erase(k); act("remove", [d[Rows.Built.ID]])
## The host has handled every request up to q, and st is its word on the stores. Add only what it cannot know yet.
func caught_up(q: int) -> void:
	for id in _temps.keys(): if _temps[id] <= q: _back(id)   # refused
	w.feature("village").caught_up(q); w.feature("tent").caught_up(q); w.feature("trowel").caught_up(q); w.feature("offering").caught_up(q); spent = spent.filter(func(s): return s[0] > q); for s in spent: _take(s[1], s[2])
