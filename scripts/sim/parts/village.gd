class_name Village extends Part
## Friends ride along on whatever somebody drives, and hold on behind whoever rides a serpent. Their own machine shows them on the seat at
## once, see scripts/client/features/village.gd. The Behemoth carries more: a deck to walk, build and sleep on, see Deck.

const V := Data.VILLAGE
const NECK := 8.75; const RING := 5.66   ## metres from the head of a serpent to its first ring, and from each ring to the next, see native/src/worm.rs
var _turn := {}    ## serpent with a rider -> [where it looked last, +1 while it turns left, else -1]
var _shook := {}   ## serpent -> when it last shook somebody off

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"along": if a and a[0] is int: _along(p, s.ents.get(a[0]), a[1] if a.size() > 1 and a[1] is int else 0)
		"along_shake": _shake(p)
		"deck_on": if a.size() > 1 and a[0] is int and a[1] is Vector3: board(p, s.ents.get(a[0]), a[1])
		"deck_off": if p.seat == Sim.WALKS and p.on: var e: Sim.Ent = s.ents.get(p.on); s.seats.let_go(p, a[0] if a and a[0] is Vector3 and a[0].is_finite() and e and SimCrawlers.gap(e.kind, e.sub, e.pos, e.yaw, Vector2(a[0].x, a[0].z)) < V.leap else Vector3.INF)
		"deck_build", "deck_line", "deck_raise", "deck_remove", "deck_bed", "deck_load": if p.seat == Sim.WALKS and p.on and p.dead <= 0.0: _work(p, act, a)
		_: return false
	return true

# ---------------------------------------------------------------- riding along
## Nobody rides along on what is lent for a game.
static func seats(e: Sim.Ent) -> int: return 0 if e.sub in Data.LENT else Data.BROOD.seats - 1 if e.sub == "crooked" else V.seats.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, 0)
## About where a serpent's third ring lies, where the first one behind the rider sits, or the one `back` further.
static func ring3(e: Sim.Ent, behind := 0) -> Vector2: return e.pos + Vector2(sin(e.yaw), cos(e.yaw)) * (NECK + RING * (3 + behind)) * Brood.girth(e.sub)
func _along(p: Sim.P, e: Sim.Ent, wish: int) -> void:
	if e == null or e.driver == 0 or p.dead > 0.0 or p.on or not s.afoot(p) or s.harm.safe(p) or s.seats.held_by(-p.peer) or not _reaches(p, e): return   # with somebody on the shoulder their prompt is to set them down
	var free := range(seats(e)); for q: Sim.P in s.seats.held_by(e.id): free.erase(q.seat)
	if free: s.seats.hold(p, e.id, wish if wish in free else free[0])
	elif seats(e): s.toast("No room left", "bad", p.peer)
func _reaches(p: Sim.P, e: Sim.Ent) -> bool:
	if e.kind == "worm": return e.state == "ride" and ring3(e).distance_to(p.p2()) < (V.climb if s.trust else V.flank) * Brood.girth(e.sub)
	var rise := e.y - p.pos.y if e.kind in Data.FLIES else 0.0; return e.lift <= 0.0 and rise < V.high + (V.slack if s.trust else 0.0) and SimCrawlers.gap(e.kind, e.sub, e.pos, e.yaw, p.p2()) < V.near + (V.slack if s.trust else 0.0)
## The last in the row flies off to the outer side of the turn. A prank like any other: whoever will not have it stays, and nobody else goes for them.
func _shake(p: Sim.P) -> void:
	var e: Sim.Ent = s.ents.get(p.worm); if e == null or e.driver != p.peer or s.time - _shook.get(e.id, -1e9) < V.rest - 0.001: return
	var l := s.seats.held_by(e.id).filter(func(q): return q.seat < Sim.BELLY); if l.is_empty(): return
	l.sort_custom(func(x, y): return x.seat > y.seat); var who: Sim.P = l[0]; if not s.may_prank(p, who) or s.parts.carry.weary(who): return
	_shook[e.id] = s.time; var side: float = _turn.get(e.id, [0.0, 1.0])[1]; var v: Vector3 = Vector3(cos(e.yaw), 0, -sin(e.yaw)) * side * V.off + Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * Data.WORM_RIDE + Vector3.UP * V.up
	s.parts.carry.count(who); s.parts.carry.blame[who.peer] = [p.name, s.time]; s.seats.holder_gone(-who.peer); s.seats.let_go(who, who.pos); s.emit.call("flung", [v, p.peer], who.peer)
	s.toast("%s shook %s off the serpent." % [p.name, who.name]); s.happen("thrown", p.name, [who.name])

func tick(dt: float) -> void:
	var hull_ := _hull(); if hull_: hull(hull_, dt)   # also while it stands: it settles
	for p: Sim.P in s.players.values():
		if p.on <= 0 or p.seat >= Sim.BELLY: continue
		var e: Sim.Ent = s.ents.get(p.on); if e and e.kind == "worm" and e.driver == 0: s.seats.let_go(p, p.pos)   # without its rider a serpent carries nobody
	for p: Sim.P in s.players.values():
		var e: Sim.Ent = s.ents.get(p.worm); if e == null: continue
		var was: Array = _turn.get_or_add(e.id, [e.yaw, 1.0]); var by := angle_difference(was[0], e.yaw); was[0] = e.yaw; if absf(by) > 0.001: was[1] = signf(by)
	for d: Dictionary in [_turn, _shook]: for k in d.keys(): if not s.ents.has(k): d.erase(k)

# ---------------------------------------------------------------- the deck
const FULL := "The chest is full"
var deck: Deck: get = _get_deck
var _deck: Deck
func _get_deck() -> Deck:
	if _deck == null: _deck = Deck.new(s)   # most worlds never have one
	return _deck
func _hull() -> Sim.Ent: return s.crawlers.giant("behemoth")
var _ride: NativeRide   ## the springs of the Behemoth
## Where its hull hangs, leaning as every client shows it: on the same springs over the same ground, in the air level beneath the
## cherub, see EntView._up_giant. On a slope the ladder is metres from where it would be on flat ground.
func hull(e: Sim.Ent, dt := 0.0) -> Transform3D:
	if _ride == null: _ride = NativeRide.new(); _ride.setup(s.terrain.nat)
	if e.lift <= 0.0: return _ride.sit(e.id, e.pos, e.yaw, Deck.FEET, dt)
	_ride.forget(e.id); var crane := s.air.crane(); var y := s.terrain.height(e.pos.x, e.pos.y); if crane and int(crane.hopper) == e.id: y = maxf(crane.y, y)
	else: var high := SimAirlift.rise(e.sub, e.lift); y = s.terrain.bed(e.pos, high) + high
	return Transform3D(Basis(Vector3.UP, e.yaw), Vector3(e.pos.x, y, e.pos.y))
func _ground(e: Sim.Ent, q: Vector3) -> Vector3: return hull(e) * q
## A place on the deck they walk on, in the world.
func world(p: Sim.P, q: Vector3) -> Vector3: return _ground(s.ents[p.on], q) if s.ents.has(p.on) else p.pos
## They walk up there from now on. Not while they play a game of the Sabbath: a hull would drive out of the field with them.
func board(p: Sim.P, e: Sim.Ent, q: Vector3) -> void:
	if e == null or e.sub != "behemoth" or p.dead > 0.0 or p.on or not s.afoot(p) or s.harm.safe(p) or s.parts.games.plays(p) or not q.is_finite(): return
	var at := _ground(e, q); if Vector2(at.x, at.z).distance_to(p.p2()) > (V.lag if s.trust else V.stairs): return   # not how high: whoever falls onto it has fallen on since they last said where they are
	p.deck = q; s.seats.hold(p, e.id, Sim.WALKS)
## Somebody comes off the shoulder of a friend who walks up there, and stays there: at `at`, or beside them. False: the friend stands elsewhere.
func set_down(q: Sim.P, by: Sim.P, at := Vector3.INF) -> bool:
	if by.on <= 0 or by.seat != Sim.WALKS or not s.ents.has(by.on) or Deck.hangs(by.deck): return false
	var f: float = by.yaw - s.ents[by.on].yaw; var to := by.deck + (at - by.deck).limit_length(s.parts.carry.NEAR) if at.is_finite() else by.deck + Vector3(sin(f), 0, cos(f))
	return put_up(q, by.on, deck.rest(to if Deck.on_top(to) or Deck.stair_y(to) > 0.0 else by.deck))
## The host has them stand up there. False: that hull is gone.
func put_up(p: Sim.P, piece: int, q: Vector3) -> bool:
	p.deck = q; if not s.seats.hold(p, piece, Sim.WALKS): return false
	s.emit.call("aboard", [piece, q], p.peer); return true
## After a game: where they stood, wherever it stands by now, on what somebody built there meanwhile, or on the ladder.
func back(p: Sim.P, piece: int, q: Vector3) -> void: put_up(p, piece, q if Deck.hangs(q) else deck.rest(q))
## Does a bed stand so near? `q`: a place on the deck.
func bed_by(q: Vector3, far: float) -> bool: return _deck != null and deck.of("bed").any(func(b): return Deck.place(b).distance_to(q) <= far)
## The lampstands up there, and one of them, or null. For the plagues they have the number below zero, as a bed has.
func lamps() -> Array: return deck.of("lamp") if _deck else []
func lamp(piece: int) -> Factory.B: var b := deck.piece(piece) if _deck else null; return b if b and b.kind == "lamp" else null
## Do they walk up there?
static func up(p: Sim.P) -> bool: return p.on > 0 and p.seat == Sim.WALKS
static func near(p: Sim.P, at: Vector3, far: float) -> bool: return p.deck.distance_to(at) <= far
## A piece they can reach, or null.
func piece_of(p: Sim.P, a: Array, far: float) -> Factory.B: var b := deck.piece(a[0]) if a and a[0] is int else null; return b if b and near(p, Deck.place(b), far) else null

func _work(p: Sim.P, act: String, a: Array) -> void:
	var no := s.fac.holder(_hull().pos) if act == "deck_line" and _hull() else ""; if no: s.toast(no, "bad", p.peer); return   # once, not for every piece
	match act:
		"deck_build": if a.size() > 2 and a[0] is String and a[1] is Vector2i and a[2] is int: _put(p, a[0], a[1], a[2], false, a[3] if a.size() > 3 else 1)
		"deck_line": if a.size() > 1 and a[0] is String and a[1] is Array: for t in a[1].slice(0, V.pieces): if not (t is Array and t.size() > 1 and t[0] is Vector2i and t[1] is int and _put(p, a[0], t[0], t[1], true, a[2] if a.size() > 2 else 1)): break
		"deck_raise": _raise(p, a)
		"deck_remove": var b := piece_of(p, a, V.arm); if b: _take(p, b.id)
		"deck_bed": var b := piece_of(p, a, V.hand); if b and b.kind == "bed": s.construction.sleeps(p.name, -b.id); s.toast("You will wake here", "good", p.peer); s.parts.years.slept(p)
		"deck_load": var b := piece_of(p, a, V.hand); if b and b.kind == "crate": _load(p, b)
## Same price, knowledge and words as on the ground, see Sim.construction.build. Gifts are for the ground.
func _put(p: Sim.P, type: String, at: Vector2i, rot: int, quiet := false, tier: Variant = 1) -> bool:
	if Data.BUILDINGS.has(type) and not s.economy.has_tech(Data.BUILDINGS[type]) or not s.parts.trowel.may(type, tier, false): return false
	if not near(p, Deck.AT + Vector3(at.x * 2.0 + 1.0, Deck.Y, at.y * 2.0 + 1.0), V.arm): return false
	var why := s.fac.holder(_hull().pos); if why == "": why = deck.why(type, at, rot)   # nor on what stands there
	if why != "":
		if not quiet: s.toast(why, "bad", p.peer)
		return quiet
	var cost := Data.scaled(Tiers.price(type, tier, s.covenant), s.mod("build_cost")); if s.economy.lacks(p, cost): return false
	# The list is a row of `Rows.DeckAdded`.
	s.economy.pay(cost); var b := deck.put(type, at, rot, 0, tier); s.emit.call("dadd", [b.id, type, at, b.rot, p.peer, p.seq, b.tier], 0); if b.kind == "bed": s.construction.sleeps(p.name, -b.id)
	_count(); s.happen("built", p.name, [type]); return true
## The trowel up there, as "raise" on the ground, see Trowel: the nearest first, as far as their arm reaches.
func _raise(p: Sim.P, a: Array) -> void:
	if a.size() != 2 or not (a[0] is Array or a[0] is PackedInt32Array) or not a[1] is int: return
	var l := []; var seen := {}
	for bid in Array(a[0]).slice(0, Trowel.MOST): if bid is int and not seen.has(bid): seen[bid] = true; var b := deck.piece(bid); if b and near(p, Deck.place(b), V.arm): l.append(b)
	l.sort_custom(func(x, y): return Deck.place(x).distance_squared_to(p.deck) < Deck.place(y).distance_squared_to(p.deck))
	var done := []; var no := s.fac.holder(_hull().pos)
	if no != "": s.toast(no, "bad", p.peer)
	else: done = s.parts.trowel.work(p, deck.fac, l, a[1])
	s.emit.call("draised", [done, p.peer, p.seq], 0 if done else p.peer)
	if done: _count(); s.happen("raised", p.name, [done.size()])
func _take(p: Sim.P, piece: int) -> void:
	var l := deck.take(piece); if l.is_empty(): return
	for b: Factory.B in l: s.economy.refund(s.economy.back(Tiers.price(b.type, b.tier, s.covenant))); s.economy.refund(b.data.get("chest", {})); if b.kind == "bed": _no_bed(b.id)
	s.emit.call("ddel", l.map(func(b): return b.id), 0); _count(); s.happen("removed", p.name, [l[0].type])
func _no_bed(piece: int) -> void: for k in s.beds.keys(): if s.beds[k] == -piece: s.beds.erase(k)
## Told when it changes: that is rare, while asking for as long as somebody looks at a chest would never stop.
func _tell_chest(b: Factory.B) -> void: s.emit.call("dchest", [b.id, b.data.chest.duplicate()], 0)
func _load(p: Sim.P, b: Factory.B) -> void:
	var chest: Dictionary = b.data.chest; var room: int = b.def.cap - Deck.filled(chest); var n := 0
	for k in p.pack.keys():
		var some := mini(p.pack[k], room - n); if some <= 0: continue
		chest[k] = chest.get(k, 0) + some; n += some; p.pack[k] -= some; if p.pack[k] <= 0: p.pack.erase(k)
	if n: _tell_chest(b); s.toast("Unloaded %d items" % n, "good", p.peer)
	elif p.load(): s.toast(FULL, "bad", p.peer)

func second() -> void:
	if _deck == null or deck.pieces() == 0: return
	var e := _hull(); if e == null: fallen(); return   # a world saved in the moment it was lost
	_count(e); if _home(e): _unload()
	_watch(e); _balm(e)
## Does it stand on the plateau, where what it carries counts as at home?
func _home(e: Sim.Ent) -> bool: return e != null and e.lift <= 0.0 and e.pos.length() < Data.PLATEAU_R and s.terrain.is_rock(e.pos.x, e.pos.y)
## Shelves count while it is at home, a mast anywhere.
func _count(e := _hull()) -> void:
	var x := s.fac.extra; var store: float = deck.of("rack").reduce(func(n, b): return n + b.def.store, 0.0) if _home(e) else 0.0; x.mast = not deck.of("mast").is_empty()
	if x.store != store: x.store = store; s.construction.recount()
func _unload() -> void:
	for b: Factory.B in deck.of("crate"):
		var quota: int = V.unload; var chest: Dictionary = b.data.chest
		for k in chest.keys(): var n := s.economy.deposit(k, mini(quota, chest[k])); quota -= n; chest[k] -= n; if chest[k] <= 0: chest.erase(k)
		if quota < V.unload: _tell_chest(b)
## Its eyes and balms need no power.
func _watch(e: Sim.Ent) -> void: s.defence.watch(deck.of("turret"), 1.0, func(b: Factory.B): return _ground(e, Deck.place(b)), func(b: Factory.B, to: Vector3): s.emit.call("dshot", [b.id, to], 0))
func _balm(e: Sim.Ent) -> void:
	var l := deck.of("repair"); if l: e.hp = minf(e.maxhp, e.hp + V.mend)   # however many, else a dozen would make it immortal
	for b: Factory.B in l: var c := _ground(e, Deck.place(b)); s.defence.balm(Vector2(c.x, c.z), b.def.range, 1.0, e)

## Nothing up there can be hurt, but all of it goes with the Behemoth: half of what it cost is found again, and all that lay in the chests.
func fallen() -> void:
	if _deck == null or deck.pieces() == 0: return
	var cost := {}; for b: Factory.B in deck.fac.all.values():
		if b.id <= Deck.FLOORS: continue
		var had := s.economy.back(Tiers.price(b.type, b.tier, s.covenant)); for k in had: cost[k] = cost.get(k, 0) + had[k]
		s.economy.refund(b.data.get("chest", {})); if b.kind == "bed": _no_bed(b.id)
	for k in cost: cost[k] = floori(cost[k] * V.loss)
	s.economy.refund(cost); deck.clear(); s.emit.call("deck", [], 0); s.toast("The village on the Behemoth is destroyed. Half its price is back in your stores", "bad"); _count(null)

# ---------------------------------------------------------------- waking up there
var _called := ""   ## whom a friend raises right now: they stay where they are
func heard(what: String, who: String, data: Array) -> void:
	match what:
		"giant_lost": if data == ["behemoth"]: fallen()
		"called": _called = data[0]
		"rose":
			if _called != who: for p: Sim.P in s.players.values(): if p.name == who: _wake(p)
			_called = ""
func joined(p: Sim.P) -> void: _wake(p)
## Beside their bed, if they made one up there their own and it still stands.
func _wake(p: Sim.P) -> void:
	if s.parts.tent.wakes(p.name): return   # they have pitched a tent since
	var b: Factory.B = deck.piece(-s.beds.get(p.name, 0)) if s.beds.get(p.name, 0) < 0 else null; var e := _hull(); if b == null or b.kind != "bed" or e == null: return   # a strange save may name anything
	put_up(p, e.id, _beside(b))
## On the next tile, where neither a wall nor anything else is in the way. Else on the bed.
func _beside(b: Factory.B) -> Vector3:
	for d: Vector2i in Factory.DIRS:
		var t := b.pos + d; var w := deck.fac.edge(b.pos, t); if Deck.holds(t) and w == null and deck.fac.at(t) == null: return Deck.place(b) + Vector3(d.x, 0, d.y) * 1.6
	return Deck.place(b) + Vector3.UP * Data.TOP.bed

func state() -> Dictionary: var x := s.fac.extra; return {store = x.store, mast = x.mast} if x.store or x.mast else {}
func hello(p: Sim.P) -> Dictionary:
	var r := {}; if _deck and deck.pieces(): r.rows = deck.rows()
	if p.on and p.seat == Sim.WALKS: r.aboard = [p.on, p.deck]
	return r
func keep() -> Dictionary: return {next = deck.fac.next_id, rows = deck.rows()} if _deck and deck.pieces() else {}
func take(d: Dictionary) -> void:
	if not d.get("rows") is Array: return
	deck.load(d.rows); if d.get("next") is int: deck.fac.next_id = maxi(deck.fac.next_id, d.next)
	_count()
