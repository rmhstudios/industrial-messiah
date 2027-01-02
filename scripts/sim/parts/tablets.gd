extends Part
## Tablets: patterns that somebody carved, kept for the whole crew, laid again and paid for as one. What a pattern is and how it is
## checked is in Pattern. The pattern is never lost. The stone can be in somebody's hands, and break.

var list: Array = []       ## {id, name, by, own, size, n, body, whole}. by: the name of who carved it. own: their `Sim.roster.folk_key`, "" if nobody knows, and no client hears of it. body: `Pattern.pack`, deflated
var up := {}               ## peer -> id of the tablet in their hands
var jobs: Array = []       ## what is being laid, or taken back (`back`), first come first: {peer, name, rows or ids, at, price}. price: [type, tier] -> what was paid for one. paid: id -> the [type, tier] it was laid as. With a `plan` it is still being asked about, and not paid
var last := {}             ## name -> {ids, until, price, paid}: what their last laying built, and how long they may take it back
var next := 1
var _pasted := {}          ## peer -> when. Reading a text is work, and a torn one makes the engine write into the host's log
var _eager := {}           ## peers whose small tablet was asked at once in this tick already. Whoever asks for more waits for the next ones
var patience := 4000       ## microseconds a tick may ask about a large tablet, 0 for as long as it takes
var _knelt := {}           ## peer -> [id, since when]: who carves a broken stone again

## What one piece costs these people. The only line to change when prices do, everything else goes by what was paid.
func price(type: String, tier := 1) -> Dictionary: return Pattern.price(type, tier, s.covenant, s.mod("build_cost"))

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "carve" and not act.begins_with("tablet_"): return false
	if p.dead > 0.0 and act not in ["tablet_read", "tablet_back"]:
		if act == "tablet_lay": refuse(p, a)
		if act in ["tablet_name", "tablet_redraw"]: _as_it_is(p, a)
		return true
	match act:
		"carve": if _is(a, [TYPE_STRING, TYPE_RECT2I]): _carve(p, a[0], a[1])
		"tablet_paste": if _is(a, [TYPE_STRING]) and s.time - _pasted.get(p.peer, -INF) >= Data.TABLET.paste: _pasted[p.peer] = s.time; _paste(p, a[0])
		"tablet_read": var t := _find(a); if t: s.emit.call("tablet", [t.id, t.body, _raw(t).size()], p.peer)
		"tablet_erase":
			var t := _find(a); if not t: return true
			if not may_erase(t, p): _tell_one(p); _hand(p.peer, up.get(p.peer, 0)); return true   # their page shows it as gone already, and their hands as empty
			if _holder(t.id): _hand(_holder(t.id), 0)
			list.erase(t); s.toast("%s erased the tablet %s" % [p.name, t.name.replace("{", "(").replace("}", ")")]); _tell()
		"tablet_name": if _is(a, [TYPE_INT, TYPE_STRING]): _rename(p, a)
		"tablet_redraw": if _is(a, [TYPE_INT, TYPE_RECT2I]): _redraw(p, a)
		"tablet_lay":
			if _is(a, [TYPE_INT, TYPE_VECTOR2I, TYPE_INT]) and _find(a) and a[2] >= 0 and a[2] < Pattern.WAYS: _order(p, _find(a), a[1], a[2], a.size() > 3 and a[3] is bool and a[3])
			else: refuse(p, a)
		"tablet_back": take_back_last(p)
		"tablet_kneel": var t := _find(a); if t and not t.whole and _afoot(p): _knelt[p.peer] = [t.id, s.time]
		"tablet_up": _take_up(p, _find(a))
		"tablet_down": if up.has(p.peer): _hand(p.peer, 0); _tell()
		"tablet_give":
			var to: Sim.P = s.players.get(a[0]) if _is(a, [TYPE_INT]) else null
			if up.has(p.peer) and to and to != p and _afoot(to) and not up.has(to.peer) and p.apart(to) < (20.0 if s.trust else 6.0): var slab: int = up[p.peer]; _hand(p.peer, 0); _hand(to.peer, slab); _tell()
			else: _hand(p.peer, up.get(p.peer, 0))   # their machine has let go of it already
		"tablet_slip": brake(p, p.name)
		_: return false
	return true
static func _is(a: Array, kinds: Array) -> bool:
	if a.size() < kinds.size(): return false
	for i in kinds.size(): if typeof(a[i]) != kinds[i]: return false
	return true
func _find(a: Array) -> Dictionary:
	if _is(a, [TYPE_INT]): for t in list: if t.id == a[0]: return t
	return {}
func _raw(t: Dictionary) -> PackedByteArray: return t.body.decompress(Data.TABLET.raw, FileAccess.COMPRESSION_DEFLATE)
## An erased one is gone for good, so only its carver does that, or whoever runs the world. A server has no host: there, while the carver is away,
## it is anybody who has played here for an hour.
func may_erase(t: Dictionary, p: Sim.P) -> bool:
	if t.own != "" and t.own == p.id: return true
	return s.roster.settled(p.id) and not s.players.values().any(func(q): return t.own != "" and q.id == t.own) if s.dedicated else p.peer == 1
## [id, name, by, width, depth, pieces, whole, who holds it or 0, may they erase it]
## In the order of `Rows.Tablet`.
func heads(p: Sim.P = null) -> Array: return list.map(func(t): return [t.id, t.name, t.by, t.size.x, t.size.y, t.n, t.whole, _holder(t.id), p != null and may_erase(t, p)])
var _may := {}             ## peer -> what they were last told that they may erase
func _tell() -> void: for p: Sim.P in s.players.values(): _tell_one(p)
func _tell_one(p: Sim.P) -> void: var h := heads(p); _may[p.peer] = h.map(func(q): return q[Rows.Tablet.MAY_ERASE]); s.emit.call("tablets", h, p.peer)
func hello(p: Sim.P) -> Dictionary: return {heads = heads(p)}
## On a server that changes without anybody touching a tablet: a carver comes or goes, an hour is full.
func second() -> void: if s.dedicated and list: for p: Sim.P in s.players.values(): if _may.get(p.peer) != list.map(may_erase.bind(p)): _tell_one(p)

# ---------------------------------------------------------------- the list
func _carve(p: Sim.P, name: String, rect: Rect2i) -> void:
	if not _near(p, rect) or _full(p): return
	var q := _cut(p, rect); if not q: return
	q[0].name = name; _add(Pattern.sound(q[0])[0], p.name, p.id); if q[1]: s.toast("Golden tracks cannot be carved and are left out", "info", p.peer)
func _near(p: Sim.P, rect: Rect2i) -> bool:
	var most: int = Data.TABLET.side; if rect.size.x < 1 or rect.size.y < 1 or rect.size.x > most or rect.size.y > most: return false
	return ((Vector2(rect.position) + Vector2(rect.size) * 0.5) * Data.TILE).distance_to(p.p2()) <= Data.TABLET.reach
## What a frame takes: [the pattern, whether golden tracks were left out], or [] and they are told why.
func _cut(p: Sim.P, rect: Rect2i) -> Array:
	var t := Pattern.take(s.fac, rect); var n: int = t.rows.size()
	var way := range(rect.size.y).any(func(y): return range(rect.size.x).any(func(x): var b := s.fac.at(rect.position + Vector2i(x, y)); return b != null and (b.kind in Factory.RAILS or b.kind == "stop")))
	if n == 0: s.toast("Golden tracks cannot be carved" if way else "No building is completely inside", "bad", p.peer); return []
	if n > Data.TABLET.pieces: s.toast("Too much for one tablet: %d of %d pieces" % [n, Data.TABLET.pieces], "bad", p.peer); return []
	return [t, way]
## Who asked to change one shows it changed already. When it will not be, they are told how it is, and read it again.
func _as_it_is(p: Sim.P, a: Array) -> void:
	_tell_one(p)
	if _find(a): s.emit.call("tablet_anew", [a[0]], p.peer)
func _rename(p: Sim.P, a: Array) -> void:
	var t := _find(a); if not t or not may_erase(t, p): _as_it_is(p, a); return
	var q: Dictionary = Pattern.unpack(_raw(t), true)[0]; q.name = Pattern.clean(a[1])
	t.name = q.name; t.body = Pattern.pack(q).compress(FileAccess.COMPRESSION_DEFLATE); _tell()
## The pattern is another one, the tablet the same. The heads need not show it, so all are told to read it anew.
func _redraw(p: Sim.P, a: Array) -> void:
	var t := _find(a); var cut := _cut(p, a[1]) if t and may_erase(t, p) and _near(p, a[1]) else []
	if not cut: _as_it_is(p, a); return
	var q: Dictionary = Pattern.sound(cut[0])[0]; q.name = t.name
	t.size = q.size; t.n = q.rows.size(); t.body = Pattern.pack(q).compress(FileAccess.COMPRESSION_DEFLATE); _tell(); s.emit.call("tablet_anew", [t.id], 0)
	if cut[1]: s.toast("Golden tracks cannot be carved and are left out", "info", p.peer)
func _paste(p: Sim.P, text: String) -> void:
	if _full(p): return
	var q := Pattern.from_text(text); if not q[0]: s.toast("This text is not a tablet", "bad", p.peer); return
	_add(q[0], p.name, p.id); if q[1]: s.toast("1 unknown piece left out" if q[1] == 1 else "%d unknown pieces left out" % q[1], "info", p.peer)
func _full(p: Sim.P) -> bool:
	if list.size() < Data.TABLET.list: return false
	s.toast("%d tablets are carved. Erase one first" % Data.TABLET.list, "bad", p.peer); return true
func _add(t: Dictionary, by: String, own := "") -> void:
	list.append({id = next, name = t.name, by = by, own = own, size = t.size, n = t.rows.size(), body = Pattern.pack(t).compress(FileAccess.COMPRESSION_DEFLATE), whole = true}); next += 1; _tell()

# ---------------------------------------------------------------- laying and taking back
## Who asked shows it already as laid, so they are always told when it will not be. short: what the stores lack for it.
func refuse(p: Sim.P, a: Array, short := {}) -> void:
	if p and _is(a, [TYPE_INT, TYPE_VECTOR2I, TYPE_INT]): s.emit.call("tablet_short", [a[0], short, [a[1], a[2]]], p.peer)
## later: as a plan, see the part `plans`. That one costs nothing yet.
func _order(p: Sim.P, head: Dictionary, corner: Vector2i, way: int, later := false) -> void:
	if p.seat == Sim.WALKS or (Vector2(corner) * Data.TILE).distance_to(p.p2()) > s.parts.callings.gift(p, "lay") or jobs.reduce(func(n, job): return n + int(job.peer == p.peer and not job.has("back")), 0) >= Data.TABLET.wait: refuse(p, [head.id, corner, way]); return
	var t: Dictionary = Pattern.way(Pattern.unpack(_raw(head), true)[0], way)
	var j := {peer = p.peer, name = p.name, what = [head.id, corner, way], plan = Pattern.order(t.rows), states = PackedByteArray(), asked = 0, dream = {}, seen = [], rows = [], at = 0, left = 0, ids = [], price = {}, paid = {}}; jobs.append(j)
	if later: j.later = true; j.size = t.size; j.title = head.name
	else: s.parts.undo.laying(p, j)
	if j.plan.size() <= Data.TABLET.ask and not _eager.has(p.peer): _eager[p.peer] = true; _ask(j, 0)
## Whether its pieces can stand, so many a tick, because all of a large one in one go would be a hitch for whoever hosts. Then it is paid as one, or refused.
func _ask(j: Dictionary, us: int) -> void:
	var rows: Array = j.plan; var corner: Vector2i = j.what[1]; var now := [s.fac.next_id, s.fac.all.size()]; if now != j.seen: j.seen = now; s.fac.stir(j.dream)
	j.asked = Pattern.check(s.fac, s.techs, rows, corner, j.states, j.asked, Data.TABLET.ask, j.dream, us); if j.asked < rows.size(): return
	var states: PackedByteArray = j.states; var p: Sim.P = s.players.get(j.peer); var free := states.count(Pattern.FREE); if j.has("later") and free: jobs.erase(j); s.parts.plans.begin(j); return
	var fit := Pattern.pick(rows, states, s.techs, s.economy.stocks(), price); var cost: Dictionary = fit[0]; var tiers: PackedByteArray = fit[1]; var short := {}
	for k in cost: if s.economy.stock(k) < cost[k]: short[k] = cost[k] - s.economy.stock(k)
	if free == 0 or short:
		if free == 0 and p: s.toast("None of it fits here", "bad", p.peer)
		jobs.erase(j); refuse(p, j.what, short); return
	s.economy.pay(cost); if p: s.emit.call("tablet_paid", [j.what[0], j.what.slice(1)], j.peer)
	j.left = rows.size() - free - states.count(Pattern.SAME)
	for i in rows.size():
		var r: Array = rows[i]; if states[i] != Pattern.FREE: continue
		var k := [r[0], int(tiers[i])]; j.rows.append([r[0], corner + Vector2i(r[1], r[2]), r[3], r[4], r[5], k[1]]); if not j.price.has(k): j.price[k] = price(r[0], k[1])
	for k in ["plan", "states", "dream"]: j.erase(k)
func tick(_dt: float) -> void:
	for peer in up.keys(): if not _holds(s.players.get(peer)): _hand(peer, 0); _tell()
	var n: int = Data.TABLET.tick; _eager.clear()
	while n > 0 and jobs:
		var j: Dictionary = jobs[0]; if j.has("plan"): _ask(j, patience); return   # that is enough for one tick
		n -= _unlay(j, n) if j.has("back") else _lay(j, n)
## Up to n pieces of it. Each is asked once more: since it was paid for, somebody else may have built there.
func _lay(j: Dictionary, n: int) -> int:
	var made := []; var higher := []; var stream: Factory.B = null; n = mini(n, j.rows.size() - j.at)
	for i in n:
		var r: Array = j.rows[j.at]; j.at += 1
		var k := [r[0], r[5]]
		if not Pattern.fits(s.fac, r[0], r[1], r[2]): s.economy.refund(j.price[k]); j.left += 1; continue
		var b := stand(r); j.ids.append(b.id); j.paid[b.id] = k; if r[5] > 1: higher.append([b.id, r[5]])
		s.repair.clear_ruin(b.type, b.pos, b.rot); made.append([b.id, b.type, b.pos, b.rot, b.recipe, b.filter])
		if b.kind == "belt": stream = b
		else: s.construction.built(b, false)
		s.market.reached("build", b.type)
	if stream: s.construction.built(stream, false)   # once for all of them, it tells everybody
	s.construction.tell_many(made, higher)
	if j.at < j.rows.size(): return n
	jobs.erase(j)
	if j.ids: last[j.name] = {ids = j.ids, until = s.time + s.parts.callings.gift(s.players.get(j.peer), "back"), price = j.price, paid = j.paid}
	_laid(j, j.ids.size(), j.left); if j.ids: s.happen("built", j.name, [_dearest(j.ids), j.ids.size(), _kinds(j.ids)])
	return n
## One piece, [type, tile, rot, recipe, filter, tier], paid for and with room to stand. Nobody is told of it yet.
func stand(r: Array) -> Factory.B:
	var b := s.fac.add(r[0], r[1], r[2]); if r[5] > 1: s.fac.refit(b, r[5])
	if r[3] != "" and (b.kind == "port" or s.economy.can_make(r[3])): s.fac.set_recipe(b, r[3])
	elif Data.RECIPES.get(r[3], {}).has("of"): s.fac.set_recipe(b, Data.RECIPES[r[3]].of)   # a writing that is not known here: the usual way
	if r[4] != "": s.fac.set_filter(b, r[4])
	return b
func _laid(j: Dictionary, n: int, remaining: int) -> void:
	if s.players.has(j.peer): s.emit.call("tablet_laid", [n, remaining, maxf(0.0, last[j.name].until - s.time) if last.has(j.name) else 0.0, j.what[0], j.what.slice(1)], j.peer)
func _kinds(ids: Array) -> Dictionary:
	var r := {}; for bid in ids: var b: Factory.B = s.fac.all.get(bid); if b: r[b.type] = r.get(b.type, 0) + 1
	return r
func _dearest(ids: Array) -> String:
	var best := ""; var most := -1.0
	for bid in ids:
		var b: Factory.B = s.fac.all.get(bid); if b == null: continue
		var v := 0.0; for k in b.def.cost: v += b.def.cost[k] * Data.ITEMS[k].value
		if v > most: most = v; best = b.type
	return best
## What they are having laid right now, else what was laid last.
func take_back_last(p: Sim.P) -> void:
	for i in range(jobs.size() - 1, -1, -1):
		var j: Dictionary = jobs[i]; if j.has("back") or j.name != p.name: continue
		jobs.remove_at(i); s.economy.refund(_owed(j)); _undo(j); _laid(j, 0, 0); return
	var l: Dictionary = last.get(p.name, {}); if l and s.time < l.until + 1.0: last.erase(p.name); s.happen("undone", p.name, [_kinds(l.ids)]); _undo(l)   # a second for the line
func _undo(what: Dictionary) -> void: var ids: Array = what.ids.duplicate(); ids.reverse(); jobs.append({back = true, ids = ids, at = 0, price = what.price, paid = what.paid, peer = 0})
## What was paid for one that was laid, and since raised or lowered with the trowel: what that cost, or less what it gave back.
func _spent(what: Dictionary, b: Factory.B) -> Dictionary:
	var k: Array = what.paid[b.id]; var sum: Dictionary = what.price[k].duplicate(); var since := Tiers.step(k[0], Tiers.at(k[0], k[1]), Tiers.at(b.type, b.tier), s.covenant)
	for item in since: sum[item] = maxi(0, sum.get(item, 0) + signi(since[item]) * s.economy.back({item: absi(since[item])})[item])
	return sum
func _unlay(j: Dictionary, n: int) -> int:
	var gone := PackedInt32Array(); var loose := false; n = mini(n, j.ids.size() - j.at)
	for i in n:
		var b: Factory.B = s.fac.all.get(j.ids[j.at]); j.at += 1; if b == null: continue   # taken down or lost since, and settled then
		var l := Pattern.layer(b.type); if l == 0 and loose: _fall(gone); loose = false   # or a roof about to fall would hold its floor
		if s.fac.held(b) != "": continue
		s.economy.refund(_spent(j, b)); s.economy.refund(Factory.goods(b)); s.fac.remove(b); gone.append(b.id); loose = loose or l == 2
	if loose: _fall(gone)
	if gone: s.emit.call("bunlay", [gone], 0); s.construction.recount()
	if j.at >= j.ids.size(): jobs.erase(j)
	return n
## Roofs of others that only rested on walls which are gone.
func _fall(gone: PackedInt32Array) -> void: for r: Factory.B in s.fac.falling(): s.economy.refund(s.economy.back(Factory.worth(r, s.covenant))); s.fac.remove(r); gone.append(r.id)
## The price of what is paid for and does not stand yet.
func _owed(j: Dictionary) -> Dictionary:
	var sum := {}; if j.has("back"): return sum
	for i in range(j.at, j.rows.size()): var c: Dictionary = j.price[[j.rows[i][0], j.rows[i][5]]]; for k in c: sum[k] = sum.get(k, 0) + c[k]
	return sum

# ---------------------------------------------------------------- the stone
func _afoot(p: Sim.P) -> bool: return p != null and p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and SimSeats.stands(p.on, p.seat)
## Who is lifted holds on to it. It breaks if they are thrown, see `heard`.
func _holds(p: Sim.P) -> bool: return _afoot(p) or p != null and p.dead <= 0.0 and p.on < 0
func _holder(slab: int) -> int: var peer: Variant = up.find_key(slab); return peer if peer != null else 0
## Puts it into somebody's hands, or with 0 nothing.
func _hand(peer: int, slab: int) -> void:
	if slab: up[peer] = slab
	else: up.erase(peer)
	s.emit.call("tablet_held", [slab], peer)
func _take_up(p: Sim.P, t: Dictionary) -> void:
	if t and _afoot(p) and _holder(t.id) in [0, p.peer]:
		var k: Array = _knelt.get(p.peer, [0, 0.0]); if k[0] == t.id and s.time - k[1] >= Data.TABLET.kneel - 0.5: t.whole = true   # half a second for the line
		if t.whole: _knelt.erase(p.peer); _hand(p.peer, t.id); _tell(); return
	_hand(p.peer, up.get(p.peer, 0))   # their machine has it in hand already
func left(p: Sim.P) -> void:
	if up.has(p.peer): _hand(p.peer, 0); _tell()
	for d: Dictionary in [_knelt, _pasted, _may]: d.erase(p.peer)
func heard(what: String, who: String, data: Array) -> void:
	if what in ["smote", "thrown", "borne"] and data and data[-1] is String: _strike(data[-1], who)
	elif what == "fell": _strike(who, who)
func _strike(whom: String, by: String) -> void: for peer in up.keys(): if s.players[peer].name == whom: brake(s.players[peer], by)
## The stone in their hands breaks, by whoever caused it. The pattern stays in the list.
func brake(p: Sim.P, by: String) -> void:
	if not up.has(p.peer): return
	_find([up[p.peer]]).whole = false; s.emit.call("tablet_broke", [p.peer, p.pos], 0); s.toast("And %s brake them beneath the mount." % (by if by != "" else p.name), "faith"); _hand(p.peer, 0); _tell()

# ---------------------------------------------------------------- into another garden
## Each takes the newest of the others along.
func cargo() -> Array: return list.map(func(t):
	var all := [t.duplicate()]; for i in range(list.size() - 1, -1, -1): if list[i].id != t.id: all.append(list[i].duplicate()); break
	return {kind = "tablet", id = str(t.id), name = t.name, icon = "study", data = all})
func unload(r: Dictionary) -> void:
	for t in r.data if r.data is Array else []:
		if not t is Dictionary or not t.get("body") is PackedByteArray or list.any(func(q): return q.body == t.body): continue   # two that went aboard may have brought the same one
		var d := {next = next, list = list + [t.merged({id = 0}, true)]}; take(d)

# ---------------------------------------------------------------- saved
## What they were having laid and may still take back. Who carved a tablet is only told, and stays: whose it is goes by `own`.
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	for j: Dictionary in jobs: if not j.has("back") and j.name == from: j.name = to
	Part.pass_on(last, from, to, func(a, b): return a if a.until > b.until else b)
func keep() -> Dictionary:
	var debt := {}; for j in jobs: var o := _owed(j); for k in o: debt[k] = debt.get(k, 0) + o[k]
	return {next = next, list = list.map(func(t): return t.duplicate()), debt = debt} if list or debt else {}
const FAR := 1 << 30   ## no crew ever carves so many. Whatever claims to be beyond it gets a number of its own
func take(d: Dictionary) -> void:
	list = []; next = d.next if d.get("next") is int and d.next > 0 and d.next < FAR else 1; var used := {}
	for q in d.list if d.get("list") is Array else []:
		if list.size() >= Data.TABLET.list or not q is Dictionary or not q.get("body") is PackedByteArray: continue
		var t: Dictionary = Pattern.unpack(_raw(q))[0]; if not t: continue
		var slab: int = q.id if q.get("id") is int and q.id > 0 and q.id < FAR and not used.has(q.id) else 0; used[slab] = true
		list.append({id = slab, name = t.name, by = Pattern.clean(q.by) if q.get("by") is String and q.by != "" else "", own = SimRoster.hex_id(q.get("own")), size = t.size, n = t.rows.size(), body = Pattern.pack(t).compress(FileAccess.COMPRESSION_DEFLATE), whole = q.whole if q.get("whole") is bool else true})
		next = maxi(next, slab + 1)
	for t in list: if t.id == 0: t.id = next; next += 1
	if d.get("debt") is Dictionary: for k in d.debt: if Data.ITEMS.has(k) and d.debt[k] is int: s.economy.refund({k: d.debt[k]})
