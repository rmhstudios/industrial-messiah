class_name Undo extends Part
## What each person built, raised, moved or took down last, so that they can take it back. The host keeps the last ten deeds of everybody, in memory only.
## A whole area taken down is one of them.
## Nobody gains by it: what is taken back gives what was paid for it, and what is put up again costs what taking it down gave.
## The person hears `undo`: [their request number, their deeds as [kind, ids, far] with the newest last, ids just taken back or null].
## Of what was moved there is [id, tile, turn, filter] in the place of an id: where it was before.

const MOST := 10                   ## deeds of one person
const REACH := 60.0; const LINE := 170.0   ## metres, as for building
const SLACK := 4.0                 ## a room is measured by its middle, its pieces stand a little farther

const SHOWN := 128                 ## of a larger number that was moved the person is not told where it goes back to: they see it once the host has done it

var deeds := {}                    ## peer -> [{kind, seq, far, recs or job, tried}], the newest last
var _dirty := {}                   ## peers to be told at the next tick: a line is one message, not eighty
var _told := {}                    ## peer -> what they were last told

# ---------------------------------------------------------------- what is done
## The deed of this request, a new one for the first thing of it.
func _deed(p: Sim.P, kind: String, far := REACH) -> Dictionary:
	if not deeds.has(p.peer): deeds[p.peer] = []
	var l: Array = deeds[p.peer]; _dirty[p.peer] = true
	if l and l[-1].seq == p.seq and l[-1].kind == kind: return l[-1]
	l.append({kind = kind, seq = p.seq, far = far, recs = [], tried = false}); if l.size() > MOST: l.pop_front()
	return l[-1]
## `was`: what stood on that tile before, a belt that was replaced or the track under a lamp. `left`: what such a belt gave beyond the price, see Factory.bill.
func built(p: Sim.P, b: Factory.B, cost: Dictionary, line: bool, was: Factory.B, rest := {}) -> void:
	@warning_ignore("incompatible_ternary")
	_deed(p, "built", LINE if line else REACH).recs.append({id = b.id, type = b.type, pos = b.pos, rot = b.rot, tier = b.tier, paid = {} if s.parts.dev.gratis() else cost.duplicate(), was = _snap(was) if was else null, left = rest})
## A belt that was drawn over another way.
func turned(p: Sim.P, b: Factory.B, was: int, line: bool) -> void: _deed(p, "built", LINE if line else REACH).recs.append({id = b.id, type = b.type, pos = b.pos, turn = [was, b.rot]})
## A room was paid as one: what was paid is shared among its pieces by their prices, to the last grain.
func room(p: Sim.P, cost: Dictionary) -> void:
	var l: Array = deeds.get(p.peer, []); if not l or l[-1].seq != p.seq or s.parts.dev.gratis(): return
	l[-1].room = true; var recs: Array = l[-1].recs; var prices := recs.map(func(r): return Factory.price(s.fac.all[r.id], s.covenant)); for r in recs: r.paid = {}
	for k in cost:
		var sum := 0; for c in prices: sum += c.get(k, 0)
		var at := 0; var had := 0
		for i in recs.size():
			at += prices[i].get(k, 0); var upto: int = cost[k] if i == recs.size() - 1 else cost[k] * at / maxi(sum, 1); if upto > had: recs[i].paid[k] = upto - had
			had = upto
## The trowel: rows of [id, was, to, paid, given back, share of its health before].
func raised(p: Sim.P, rows: Array) -> void: _deed(p, "raised").recs.append_array(rows)
## A tablet was ordered. `j` is its job in the part `tablets`.
func laying(p: Sim.P, j: Dictionary) -> void: _deed(p, "tablet").job = j
## Dismantling: `Sim.construction.take_down`, and what it takes to undo it.
func dismantle(p: Sim.P, b: Factory.B) -> String:
	var snap := _snap(b); var roofs := s.fac.shell.values().filter(func(r): return r.def.layer == 1) if b.kind == "shell" and b.def.layer == 2 else []
	var no := s.construction.take_down(b); if no != "" or s.fac.all.has(snap.id): return no
	var recs := [snap]; for r: Factory.B in roofs: if not s.fac.all.has(r.id): recs.append(_snap(r))
	_deed(p, "removed").recs = recs; _track(snap)
	return no
## A whole area, as one deed. Whoever asked hears `cleared`: [their request number, ids that are gone].
func clear(p: Sim.P, ids: Array) -> void:
	var l := []; var seen := {}; var recs := []; var no := []
	for bid in ids.slice(0, Data.CLEAR.pieces): if bid is int and not seen.has(bid): seen[bid] = true; var b: Factory.B = s.fac.all.get(bid); if b and b.type not in ["hub", "hatch"] and b.center().distance_to(p.p2()) <= REACH + SLACK + (20.0 if s.trust else 0.0): l.append(b)
	s.construction.as_one = []; var types := {}
	var down := func(b: Factory.B) -> void:
		var snap := _snap(b); var why := s.construction.take_down(b); if why != "": no.append(_no(b.type, why)); return
		recs.append(snap); types[b.type] = types.get(b.type, 0) + 1; if b.type == "beacon": _track(snap)
	l = Region.order(l); var floors := l.filter(func(b): return Pattern.layer(b.type) == 0)
	for b: Factory.B in l.slice(0, l.size() - floors.size()):
		down.call(b); if b.type == "beacon": var o := s.fac.at(b.pos); if o and o.type == "track": down.call(o)
	for r: Factory.B in s.fac.falling(): recs.append(_snap(r)); s.economy.refund(s.economy.back(Factory.worth(r, s.covenant))); s.construction.destroy(r, false)
	for b in floors: down.call(b)
	var gone := PackedInt32Array(s.construction.as_one); s.construction.as_one = null
	if gone: s.emit.call("bunlay", [gone], 0); s.construction.recount()
	if recs: recs.reverse(); _deed(p, "removed").recs = recs   # as they are put up again: floors first
	for t in types: s.happen("removed", p.name, [t, types[t]])
	for r in recs: if r.type == "beacon": gone.append(r.id)
	if no: s.toast(no[0] + (". %d more stay too" % (no.size() - 1) if no.size() > 1 else ""), "bad", p.peer)
	s.emit.call("cleared", [p.seq, gone], p.peer)
## Buildings were set down elsewhere, see the part `moving`. from: [tile, turn, filter] of each before that.
func moved(p: Sim.P, l: Array, from: Array) -> void: _deed(p, "moved", LINE).recs = range(l.size()).map(func(i): return {id = l[i].id, type = l[i].type, pos = l[i].pos, was = null, from = from[i]})
## Whatever built them or moved them before knows them where they stand now. where: id -> [tile before, tile now].
func shifted(where: Dictionary) -> void:
	for l: Array in deeds.values(): for d: Dictionary in l: if d.kind in ["built", "moved"]: for r: Dictionary in d.recs: if where.has(r.id) and r.pos == where[r.id][0]: r.pos = where[r.id][1]
## Whether a deed could bring back the building of that number.
func knows(id_: int) -> bool: return deeds.values().any(func(l): return l.any(func(d): return d.kind == "removed" and d.recs.any(func(r): return r.id == id_)))
## All that it takes to put one up again as it stands now, and what taking it down gives for it.
func _snap(b: Factory.B) -> Dictionary:
	var shell := b.kind == "shell"
	return {id = b.id, type = b.type, pos = b.pos, rot = b.rot, tier = b.tier, hp = b.hp, recipe = b.recipe, filter = b.filter, inv = {} if shell or b.kind in Factory.RAILS else b.inv, out = {} if shell or b.kind in Factory.RAILS else b.out, gave = s.economy.back(Factory.worth(b, s.covenant)), gift = Factory.given(b)}
## A lamp that comes down leaves a new tile of track: whoever knew the old one knows this one now.
func _track(snap: Dictionary) -> void:
	var o := s.fac.at(snap.pos) if snap.type == "beacon" else null; if o == null or o.type != "track": return
	for l: Array in deeds.values(): for d: Dictionary in l: if d.kind == "built": for r: Dictionary in d.recs: if r.get("was") != null and r.was.type == "track" and r.pos == snap.pos: _moved(r, o.id)
## The track under a lamp of `r` has another number now.
func _moved(r: Dictionary, to: int) -> void: var from: int = r.was.id; r.was.id = to; _rename(from, to)
func _rename(from: int, to: int) -> void:
	for l: Array in deeds.values(): for d: Dictionary in l: if d.kind != "tablet": for r: Variant in d.recs:
		if r is Array:
			if r[0] == from: r[0] = to
		elif r.id == from: r.id = to

# ---------------------------------------------------------------- taking it back
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act == "clear":
		var ids: Array = Array(a[0]) if a and (a[0] is Array or a[0] is PackedInt32Array) and p.dead <= 0.0 and not s.parts.games.plays(p) else []
		clear(p, ids); return true
	if act != "undo": return false
	var gone := []; if p.dead <= 0.0 and not s.parts.games.plays(p): _undo(p, gone)
	_tell(p, gone); return true
## The newest deed of which something is left.
func _undo(p: Sim.P, gone: Array) -> void:
	var l: Array = deeds.get(p.peer, [])
	while l:
		var d: Dictionary = l[-1]
		if d.kind == "tablet":
			if _tablet(p, d.job): l.pop_back(); return
		else:
			var here := _places(d); if here:
				if here.any(func(at): return at.distance_to(p.p2()) > d.far + SLACK): s.toast("Too far away", "bad", p.peer); return
				var r: Array = call("_un" + d.kind, p, d, gone)   # [how many were done, [what could not be, ...]]
				if r[0] > 0 or r[1]:
					if r[0] > 0 or d.tried: l.pop_back()
					else: d.tried = true   # stores may fill and ground may clear: once more, then it is given up
					if r[1]: s.toast(r[1][0] + (". %d more cannot either" % (r[1].size() - 1) if r[1].size() > 1 else ""), "bad", p.peer)
					return
		l.pop_back()
	s.toast("Nothing to take back", "info", p.peer)
## Where what is left of a deed is. Empty: there is nothing left of it.
func _places(d: Dictionary) -> Array:
	var r := []
	for q: Variant in d.recs:
		if d.kind == "removed":
			if not s.fac.all.has(q.id): r.append((Vector2(q.pos) + Vector2.ONE * Data.BUILDINGS[q.type].size * 0.5) * Data.TILE)
		elif d.kind == "raised":
			var b: Factory.B = s.fac.all.get(q[0]); if b and Tiers.at(b.type, b.tier) == q[2]: r.append(b.center())
		else:
			var b := _same(q); if b and (not q.has("turn") or b.rot == q.turn[1]): r.append(b.center())
	return r
## The same, asked every second: whether there is anything.
func _any(d: Dictionary) -> bool: return d.recs.any(func(r): return not s.fac.all.has(r.id)) if d.kind == "removed" else not _places(d).is_empty()
## The building of a record, if it is still there. The trowel may have made a stream another type.
func _same(r: Dictionary) -> Factory.B:
	var b: Factory.B = s.fac.all.get(r.id); return b if b and b.pos == r.pos and (b.type == r.type or b.type in Tiers.ROADS and r.type in Tiers.ROADS) else null
static func _no(type: String, why: String) -> String: return "%s: %s" % [Data.BUILDINGS[type].name, why]
const POOR := "Not enough materials"

func _unbuilt(p: Sim.P, d: Dictionary, gone: Array) -> Array:
	var done := 0; var no := []; var types := {}
	for i in range(d.recs.size() - 1, -1, -1):
		var r: Dictionary = d.recs[i]; var b := _same(r); if b == null: continue
		if r.has("turn"):
			if b.rot == r.turn[1]: s.fac.set_rot(b, r.turn[0]); s.construction.update(b); done += 1
			continue
		var w := s.economy.back(Factory.worth(b, s.covenant)); var hurt := 1.0 - b.hp / b.maxhp; var unchanged: bool = b.type == r.type and b.tier == r.tier
		var why := held(s.fac, b); if why == "": why = _down(b)
		if why == "" and r.was != null and r.was.type != "track": why = _owed(r, unchanged, w)
		if why != "" or s.fac.all.has(r.id):
			if why != "": no.append(_no(r.type, why))
			continue
		if unchanged:   # what was paid instead of what it is worth, worn as for any dismantling
			for k in w: s.storage[k] -= w[k]
			var back: Dictionary = r.paid
			if hurt >= 0.02: var less := Factory.part(back, Data.MEND * hurt); back = back.duplicate(); for k in back: back[k] -= less[k]
			s.economy.refund(back)
		done += 1; gone.append(r.id); types[r.type] = types.get(r.type, 0) + 1
		if r.was == null: continue
		if r.was.type == "track":
			var o := s.fac.at(r.pos); if o and o.type == "track": _moved(r, o.id)
		elif s.fac.at(r.pos) == null:   # the belt that was replaced: it counted towards the price, so only what it gave beyond that is owed
			s.economy.pay(r.left if unchanged else r.was.gave); if r.was.gift: s.gifts[r.was.type] -= 1; if s.gifts[r.was.type] < 1: s.gifts.erase(r.was.type)
			r.was.hp = minf(r.was.hp, Data.BUILDINGS[r.was.type].hp * (1.0 - hurt)); _stand(p, r.was)
	if types: s.happen("undone", p.name, [{"room": 1} if d.get("room", false) else types])   # a room was told of as one
	return [done, no]
## Why the belt that was replaced cannot come back, or "". `w`: what taking down the new one gives, if it is not the one that was paid for.
func _owed(r: Dictionary, unchanged: bool, w: Dictionary) -> String:
	if r.was.gift and s.gifts.get(r.was.type, 0) < 1: return "The free one is already used"
	var owed: Dictionary = r.left if unchanged else r.was.gave
	return "" if s.parts.dev.gratis() or owed.keys().all(func(k): return s.storage.get(k, 0) + (0 if unchanged else w.get(k, 0)) >= owed[k]) else POOR
## `Sim.construction.take_down`, and a floor that only meets walls which stood before it and rest on the floor beyond: a room beside another one goes again.
func _down(b: Factory.B) -> String:
	if s.fac.held(b) == "": return s.construction.take_down(b)
	s.economy.refund(s.economy.back(Factory.worth(b, s.covenant))); s.construction.destroy(b, false); return ""
## Why this cannot be taken back, or "". Your machine asks the same.
static func held(fac: Factory, b: Factory.B) -> String:
	var why := fac.held(b); if why == "" or b.def.layer != 0 or fac.at(b.pos) or fac.piece(b.pos, 1): return why
	return why if Factory.DIRS.any(func(d): return fac.edge(b.pos, b.pos + d) != null and fac.piece(b.pos + d, 0) == null) else ""
## All of what is left of it goes back to where it was, or nothing does.
func _unmoved(p: Sim.P, d: Dictionary, _gone: Array) -> Array:
	var l := []; var to := []; for r: Dictionary in d.recs: var b := _same(r); if b: l.append(b); to.append(r.from)
	var no: String = s.parts.moving.go(p, l, to, false); return [l.size(), []] if no == "yes" else [0, [no]]
func _unraised(p: Sim.P, d: Dictionary, _gone: Array) -> Array:
	var done := []; var no := []
	for i in range(d.recs.size() - 1, -1, -1):
		var r: Array = d.recs[i]; var b: Factory.B = s.fac.all.get(r[0]); if b == null or Tiers.at(b.type, b.tier) != r[2]: continue
		var why := Trowel.why(b, r[1], s.techs); if why == "" and not s.economy.can_afford(r[4]): why = s.economy.missing(r[4])
		if why != "": no.append(_no(b.type, why)); continue
		var share := b.hp / b.maxhp; s.economy.pay(r[4]); s.economy.refund(Factory.part_down(r[3], 1.0 - Data.MEND * maxf(0.0, r[5] - share))); s.fac.refit(b, r[1]); done.append([b.id, r[1]])
		if share > r[5] + 0.001: b.hp = b.maxhp * r[5]; s.construction.update(b)   # mended since, at the price of the other tier: that is not carried over
	if done: s.parts.trowel.tell_raised(done, p.peer, p.seq)
	return [done.size(), no]
func _unremoved(p: Sim.P, d: Dictionary, _gone: Array) -> Array:
	var done := 0; var no := []; var gone: Array = d.recs.filter(func(r): return not s.fac.all.has(r.id)); var more := true; var short := false
	@warning_ignore("incompatible_ternary")
	var many: Variant = {rows = [], higher = [], hurt = []} if gone.size() > 1 else null   # told of together
	while more:   # roofs hang from one another, so go on while any of them finds its hold
		more = false; no.clear()
		for r: Dictionary in gone.duplicate():
			var why := _cannot(r); if why != "": no.append(_no(r.type, why)); continue
			s.economy.pay(r.gave); if r.gift: s.gifts[r.type] -= 1; if s.gifts[r.type] < 1: s.gifts.erase(r.type)
			var b := _stand(p, r, many); gone.erase(r); done += 1; more = true
			for side in ["inv", "out"]:
				var got := {}
				for k in r[side]: var n: int = clampi(s.storage.get(k, 0), 0, r[side][k]); short = short or n < r[side][k]; if n > 0: s.storage[k] -= n; got[k] = n
				if got: b.set(side, got)
	if many: s.construction.tell_many(many.rows, many.higher); for b in many.hurt: s.construction.update(b, p)
	if short: s.toast("Some of what was in it is no longer in the stores", "info", p.peer)
	return [done, no]
func _cannot(r: Dictionary) -> String:
	var o := s.fac.at(r.pos) if Data.BUILDINGS[r.type].kind != "shell" else null
	if o and not (r.type == "beacon" and o.type == "track"): return "Something is already here"
	var why := s.fac.can_place(r.type, r.pos, r.rot); if why != "": return why
	if Data.BUILDINGS[r.type].get("one", false) and s.fac.of(Data.BUILDINGS[r.type].kind): return "It already stands somewhere else"
	if r.gift and s.gifts.get(r.type, 0) < 1: return "The free one is already used"
	return "" if s.economy.can_afford(r.gave) else s.economy.missing(r.gave)
## Puts it up again as it was, under its old number: what was told of it before holds of it again.
func _stand(p: Sim.P, r: Dictionary, many: Variant = null) -> Factory.B:
	var b := s.fac.add(r.type, r.pos, r.rot, r.id); s.parts.land.clear([r.id])   # the thorn on it went with it
	if r.recipe != "": s.fac.set_recipe(b, r.recipe)
	elif b.kind == "crafter": b.recipe = ""
	if r.filter != "": s.fac.set_filter(b, r.filter)
	s.repair.clear_ruin(b.type, b.pos, b.rot)
	if many != null:
		many.rows.append([b.id, b.type, b.pos, b.rot, b.recipe, b.filter]); s.construction.built(b, false); if r.tier > 1 and Tiers.has(b.type): s.fac.refit(b, r.tier); many.higher.append([b.id, r.tier])
		if r.hp < b.maxhp: b.hp = r.hp; many.hurt.append(b)
		return b
	# the list is a row of `Rows.Built`
	s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter], 0); s.construction.built(b); s.parts.trowel.set_tier(b, r.tier)
	if r.hp < b.maxhp: b.hp = r.hp; s.construction.update(b, p)
	return b
## Tablets take themselves back, while there is time. False: there is nothing of it, so the deed before it is meant.
func _tablet(p: Sim.P, j: Dictionary) -> bool:
	var t = s.parts.tablets; var coming: Array = t.jobs.filter(func(q): return not q.has("back") and q.name == p.name)
	if coming and is_same(coming[-1], j): t.take_back_last(p); return true
	var ids: Array = j.get("ids", []); if not ids.any(func(bid): return s.fac.all.has(bid)) or t.jobs.any(func(q): return q.has("back") and ids and q.ids.has(ids[0])): return false
	var l: Dictionary = t.last.get(p.name, {})
	if l and is_same(l.ids, ids) and s.time < l.until + 1.0: t.take_back_last(p)
	else: s.toast("Too late to take the tablet back", "bad", p.peer)
	return true

# ---------------------------------------------------------------- what they are told
## Enough for their machine to show it at once: of what was built, the pieces that would go. Deeds of which nothing is left are left out.
func summary(peer: int) -> Array:
	var r := []
	for d: Dictionary in deeds.get(peer, []):
		if d.kind == "tablet":
			var j: Dictionary = d.job; if s.parts.has("tablets") and s.parts.tablets.jobs.any(func(q): return is_same(q, j)) or j.ids.any(func(bid): return s.fac.all.has(bid)): r.append([d.kind, [], d.far])
		elif d.kind == "moved" and _any(d): var back: Array = d.recs.filter(func(q): return _same(q) != null).map(func(q): return [q.id] + q.from); r.append([d.kind, back if back.size() <= SHOWN else [], d.far])
		elif _any(d): r.append([d.kind, d.recs.filter(func(q): return d.kind == "built" and not q.has("turn") and _same(q) != null and (q.was == null or q.was.type == "track")).map(func(q): return q.id), d.far])
	return r
func _tell(p: Sim.P, gone: Variant = null) -> void:
	var l := summary(p.peer); _told[p.peer] = l; _dirty.erase(p.peer); s.emit.call("undo", [p.seq, l, gone], p.peer)
func tick(_dt: float) -> void: for peer in _dirty.keys(): var p: Sim.P = s.players.get(peer); if p: _tell(p)
## Others take down and raise as well.
func second() -> void: for peer in deeds: var p: Sim.P = s.players.get(peer); if p and summary(peer) != _told.get(peer, []): _tell(p)
func left(p: Sim.P) -> void: for d: Dictionary in [deeds, _dirty, _told]: d.erase(p.peer)
