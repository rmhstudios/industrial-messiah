class_name Arms extends Part
## The weapons: who owns which at what tier, what is set into them, and what their blows do, see docs/designs/2026-12-30-22-armoury-design.md.
## The client says whom a blow met. What it does to them is decided by the static functions here, the same for host and client, as `SimFight.struck` does.
## Numbers are in Data.WEAPONS, Data.ARM_TIERS, Data.IMBUE and Data.ARMS.

const A := Data.ARMS
const HALO := 1; const GUARD := 2          ## what a blow gets past
const SPEAR_SET := 1                       ## `only`: the spear is set against the ground
const LIT := "\nlit"; const EYE := "\neye"; const KNOWN := "\nknown" ## keys of `state` that are no name: names have no line breaks
## Bits of `state()[LIT]`, which holds id << 6 | bits for each raider of whom there is something to see.
const BURNS := 1; const SLOWED := 2; const OUT := 4; const VENOM := 8; const GALLED := 16

var rows := {}      ## name -> {own = {weapon: [tier, [imbue or "", imbue or ""]]}, hold = [first, second or ""], have = [imbue]}. "*": what came in the ark, everybody's
var sick := {}      ## id -> until when venom makes them take more
var _burn := {}     ## id -> [harm left, seconds left, peer, seconds since it last bit, imbues]
var _chill := {}    ## id -> [share slower, until]
var _dull := {}     ## id -> until when they deal less
var _drops := {}    ## id -> when each drop of venom was left
var _bees := {}     ## id -> blows of the swarm so far
var _zap := {}      ## name -> blows towards the next leap
var _mark := {}     ## name -> [id, blows upon it]
var _parried := {}; var _dashed := {}; var _dashing := {}; var _debt := {}   ## name -> when last; _debt: [seconds of blows ahead of time, when]

# ---------------------------------------------------------------- the same on every machine
## The name of a weapon as the wire has it, a number, or as it is. "" for anything else.
static func named(x: Variant) -> String:
	if x is String or x is StringName: return String(x) if Data.WEAPONS.has(x) else ""
	if x is int or x is float: for k: String in Data.WEAPONS: if Data.WEAPONS[k].num == int(x): return k
	return ""
## Weapon and tier in the one byte that goes with the pose. 0: none of these in hand.
static func byte(weapon: String, grade: int) -> int: return Data.WEAPONS[weapon].num | clampi(grade, 1, 5) << 5 if Data.WEAPONS.has(weapon) else 0
## The harm of one blow. 0 1 2 are quick, 3 heavy, 4 what only this weapon can. What the imbuements add depends on what came before and is added by the host.
static func hit(weapon: String, grade: int, blow: int, _imbues: Array = []) -> float:
	var d: Dictionary = Data.WEAPONS.get(weapon, Data.WEAPONS.sword); return float(d.heavy if blow >= 3 else d.quick) * float(Data.ARM_TIERS[clampi(grade, 1, 5) - 1].factor)
## Does a blow of this weapon from `o`, looking `yaw`, meet who stands at `at`? Reach and arc, and the line the breaker's heavy blow runs along the ground.
static func met(weapon: String, blow: int, o: Vector2, yaw: float, at: Vector2, girth := 0.0) -> bool:
	var w: Dictionary = Data.WEAPONS[weapon]; var d := at - o; var f := Vector2(-sin(yaw), -cos(yaw))
	if d.length() < float(w.reach) + (0.4 if blow >= 3 else 0.0) + girth and (d.length() < 1.0 or f.dot(d.normalized()) > float(w.arc)): return true
	return weapon == "breaker" and blow >= 3 and f.dot(d) > 0.0 and f.dot(d) <= A.wave_far and absf(f.cross(d)) < A.line
static func behind(e: Variant, from: Vector2) -> bool: return Vector2(-sin(e.yaw), -cos(e.yaw)).dot(from - e.pos) < 0.0
static func shorn(e: Variant, now: float) -> bool: var u: Variant = e.get("shorn"); return u != null and now < u
## What a blow gets past. ctx: {from: Vector2 where the striker stands, run: they run, parried: within Data.ARMS.after of their parry, stepped: the delicate step, imbues: Array}.
static func through(weapon: String, blow: int, e: Variant, ctx: Dictionary) -> int:
	var heavy := blow >= 3; var r := GUARD if ctx.get("stepped", false) else 0
	if heavy and Data.WEAPONS[weapon].class in ["sword", "breaker"]: r |= HALO
	if weapon == "sword" and ctx.get("parried", false) or weapon == "gideon" and blow == 2: r |= HALO | GUARD
	if weapon == "abishai" and blow != 2 and ctx.get("run", false): r |= HALO   # blow 2 is the sweep with the butt, no thrust
	if weapon == "fang" and behind(e, ctx.from): r |= HALO | GUARD
	return r
## The one rule for a blow of any weapon, host and client alike. `e` is an Ent or what the client keeps of it, as for `SimFight.struck`, and so is what comes back.
static func meet(e: Variant, weapon: String, blow: int, ctx: Dictionary, up: bool, now: float) -> String:
	var marks: Array = ctx.get("imbues", [])
	if blow >= 3 and Data.ENEMIES[e.sub].shield and (weapon == "breaker" or "stars" in marks): e.shorn = now + A.shorn * (2.0 if weapon == "breaker" and "stars" in marks else 1.0)
	return SimFight.struck(e, blow >= 3, up, now, through(weapon, blow, e, ctx))

# ---------------------------------------------------------------- what they cost
static func _with_teeth(goods: Dictionary, n: int) -> Dictionary: return goods.merged({fang = n}) if n > 0 else goods.duplicate()
## A new weapon begins one tier under the best its owner has, never above the fourth.
static func start_tier(best_own: int) -> int: return clampi(best_own - 1, 1, 4)
static func make_cost(weapon: String, start: int) -> Dictionary: return _with_teeth(Data.ARM_TIERS[start - 1].goods, (1 + int(start >= 3)) if Data.WEAPONS[weapon].get("teeth", false) else 0)
static func raise_cost(weapon: String, to: int) -> Dictionary: return _with_teeth(Data.ARM_TIERS[to - 1].goods, int(Data.WEAPONS[weapon].get("teeth", false) and to in [3, 5]))
static func places(grade: int) -> int: return int(grade >= 3) + int(grade >= 5)

# ---------------------------------------------------------------- who has what
## The tier the blade of an older version is worth.
func _old(name: String) -> int:
	var has := func(k: String) -> bool: return k in s.gear.get(name, []) or k in s.gear.get("*", [])
	return 5 if has.call("blade3") else 3 if has.call("blade2") else 1
## All that is theirs, as a copy: what is stored for them, what came in the ark and the blade they had before there were weapons. Everybody has the sword.
func row(name: String) -> Dictionary:
	var r := {own = {sword = [_old(name), ["", ""]]}, hold = ["sword", ""], have = []}
	for k: String in ["*", name]:
		var q: Dictionary = rows.get(k, {}); if q.is_empty(): continue
		for w: String in q.own: var was: Array = r.own.get(w, [0, ["", ""]]); r.own[w] = [maxi(was[0], q.own[w][0]), (q.own[w][1] as Array).duplicate()]
		for i: String in q.have: if not i in r.have: r.have.append(i)
		if k == name: r.hold = (q.hold as Array).duplicate()
	return r
func _mine(name: String) -> Dictionary: rows[name] = row(name); return rows[name]
func tier(name: String, weapon: String) -> int: return row(name).own.get(weapon, [0])[0]
## What acts in a weapon: what is set into it, and the coal that the flaming sword has over and above.
func imbues(name: String, weapon: String) -> Array:
	var q: Array = row(name).own.get(weapon, [0, []]); var l: Array = q[1].slice(0, places(q[0])).filter(func(i): return i != "")
	if weapon == "sword" and q[0] >= 5 and not "coal" in l: l.append("coal")
	return l
## The factor of the best weapon anybody of the crew has: watchmen are armed like that.
func best() -> float:
	var t := 1
	for name: String in rows.keys() + s.players.values().map(func(p: Sim.P): return p.name) + s.gear.keys():
		for q: Array in row(name).own.values(): t = maxi(t, q[0])
	return Data.ARM_TIERS[t - 1].factor
## The byte a client says is in its hand, as far as the host believes it.
func sane(p: Sim.P, x: Variant) -> int:
	if not x is int or x == 0: return 0
	var w := named(x & 31); var t := tier(p.name, w) if w != "" else 0
	return byte(w, t) if t > 0 else 0
## One of the four that cannot be made. False when they have it, or it is none of them.
func grant(p: Sim.P, imbue: String) -> bool:
	if not Data.IMBUE.get(imbue, {}).get("won", false) or imbue in row(p.name).have: return false
	_mine(p.name).have.append(imbue); s.toast("%s is yours" % Data.IMBUE[imbue].name, "good", p.peer); return true
## For the console: the weapon at that tier, or the imbuement, for nothing.
func equip(p: Sim.P, weapon: String, t: int) -> void:
	var q := _mine(p.name); var was: Array = q.own.get(weapon, [0, ["", ""]]); q.own[weapon] = [maxi(was[0], clampi(t, 1, 5)), was[1]]; s.fx("gear", p.pos, weapon)
func gift(p: Sim.P, imbue: String) -> void: var q := _mine(p.name); if not imbue in q.have: q.have.append(imbue)
## Of two of a kind the better one stays, with what is set into it, and all that was made or won. What they hold is what came in their hands.
func renamed(from: String, to: String, shared: bool) -> void:
	if not rows.has(from): return
	var q: Dictionary = rows[from].duplicate(true); var had: Dictionary = rows.get(to, {own = {}, have = []})
	for w: String in had.own:
		var a: Array = had.own[w]; var b: Array = q.own.get(w, [0, ["", ""]])
		if a[0] > b[0] or a[0] == b[0] and b[1] == ["", ""]: q.own[w] = a.duplicate(true)
	for i: String in had.have: if not i in q.have: q.have.append(i)
	rows[to] = q; if not shared: rows.erase(from)

# ---------------------------------------------------------------- the shop
## Whether anybody knows yet how this one is made: the pattern lies in a stronghold. Where no house has any, the rank of its field teaches it.
func known(weapon: String) -> bool:
	var d: Dictionary = Data.WEAPONS[weapon]; if not d.has("pattern"): return true
	if s.promise().get("mods", {}).get("raids", 1.0) <= 0.0: return s.level >= Data.ERGS[int(d.pattern) - 3].level
	return s.parts.strongholds.won(d.pattern)
func _paid(p: Sim.P, goods: Dictionary) -> bool:
	if s.economy.lacks(p, goods): return false
	s.economy.pay(goods); return true
func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"arm_make": if a.size() > 0: _make(p, named(a[0]))
		"arm_raise": if a.size() > 0: _raise(p, named(a[0]))
		"arm_hold": if a.size() > 1: _hold(p, named(a[0]), a[1])
		"imbue_make": if a.size() > 0 and a[0] is String: _imbue_make(p, a[0])
		"imbue_set": if a.size() > 2 and (a[1] is int or a[1] is float) and a[2] is String: _imbue_set(p, named(a[0]), int(a[1]), a[2])
		_: return false
	return true
func _make(p: Sim.P, w: String) -> void:
	var q := row(p.name); if w == "" or q.own.has(w) or not known(w) or s.economy.station_for(p, "workshop") == null: return
	var t := start_tier(q.own.values().reduce(func(m, r): return maxi(m, r[0]), 1))
	if not _paid(p, make_cost(w, t)): return
	_mine(p.name).own[w] = [t, ["", ""]]; s.toast("%s is yours" % Data.WEAPONS[w].name, "good", p.peer); s.fx("gear", p.pos, w)
func _raise(p: Sim.P, w: String) -> void:
	var t := tier(p.name, w) + 1 if w != "" else 0; if t < 2 or t > 5: return
	var d: Dictionary = Data.ARM_TIERS[t - 1]; if not s.techs.has(d.tech) or s.level < d.rank or s.economy.station_for(p, "workshop") == null or not _paid(p, raise_cost(w, t)): return
	_mine(p.name).own[w][0] = t; s.fx("gear", p.pos, w); s.toast("%s is now %s" % [Data.WEAPONS[w].name, String(d.name).to_lower()], "good", p.peer)
	if t == 5: s.happen("anointed", p.name, [w])
func _hold(p: Sim.P, first: String, second_: Variant) -> void:
	var own: Dictionary = row(p.name).own; var two := named(second_)
	if not own.has(first) or two != "" and not own.has(two) or two == first: return
	_mine(p.name).hold = [first, two]
func _imbue_make(p: Sim.P, imbue: String) -> void:
	var d: Dictionary = Data.IMBUE.get(imbue, {}); if d.is_empty() or d.get("won", false) or imbue in row(p.name).have or s.economy.station_for(p, "workshop") == null or not _paid(p, d.goods): return
	_mine(p.name).have.append(imbue); s.toast("%s is yours" % d.name, "good", p.peer); s.fx("gear", p.pos, imbue)
## Moved as often as they like. It leaves whatever it sat in, and no weapon holds two of the captains' or one twice.
func _imbue_set(p: Sim.P, w: String, place: int, imbue: String) -> void:
	var q := row(p.name); if w == "" or not q.own.has(w) or place < 0 or place >= places(q.own[w][0]) or s.economy.station_for(p, "workshop") == null: return
	if imbue != "":
		if not imbue in q.have or imbue == "coal" and w == "sword" and q.own[w][0] >= 5: return
		var other: String = q.own[w][1][1 - place]; if other != imbue and other != "" and Data.IMBUE[imbue].get("won", false) and Data.IMBUE[other].get("won", false): return
	q = _mine(p.name)
	if imbue != "": for r: Array in q.own.values(): for i in 2: if r[1][i] == imbue: r[1][i] = ""
	q.own[w][1][place] = imbue

# ---------------------------------------------------------------- blows
func strike(p: Sim.P, heavy: bool, yaw: float, hits: Array, turned: Variant, with: Variant, blow_: Variant) -> void:
	var w := named(with); if w == "" or tier(p.name, w) == 0: w = "sword"
	var blow: int = clampi(int(blow_), -1, 4) if blow_ is int or blow_ is float else -1; if blow < 0: blow = 3 if heavy else 0
	heavy = blow >= 3; var d: Dictionary = Data.WEAPONS[w]
	if s.trust:   # the rhythm is theirs. Only far more than the weapon can do is not believed, a bad line brings blows in bunches
		var was: Array = _debt.get(p.name, [0.0, s.time]); var owe := maxf(0.0, was[0] - (s.time - was[1])); if owe > 3.0: return
		_debt[p.name] = [owe + float(d.slow if heavy else d.gap) * 0.6, s.time]
	else: p.cd = float(d.slow) * 0.75 if heavy else float(d.gap) * 0.6
	var imb := imbues(p.name, w); var o := p.p2(); var f := Vector2(-sin(yaw), -cos(yaw)); var any := false
	var dmg := hit(w, tier(p.name, w), blow) * float(s.parts.scapegoat.might(p)) * float(s.parts.farm.might(p)) * float(s.parts.prayer.might(p)) * float(s.parts.callings.gift(p, "might"))
	var step: bool = "step" in imb and s.time - _dashed.get(p.name, -1e9) <= A.stepped; if step: _dashed.erase(p.name)
	var ctx := {from = o, run = p.run and p.moving, parried = s.time - _parried.get(p.name, -1e9) <= A.after + (0.2 if s.trust else 0.0), stepped = step, imbues = imb}
	if ctx.parried: _parried.erase(p.name)
	var seen := {}; var landed: Array = []
	for e: Sim.Ent in s.ents.values():
		if SimFight.on_foot(e):
			if not (e.pos.distance_to(o) < 14.0 and hits.has(e.id) if s.trust else met(w, blow, o, yaw, e.pos, Data.ENEMIES[e.sub].get("girth", 0.0))) or not KeepWalls.clear(s.terrain, p.pos, e.pos): continue
			any = true; seen[e.id] = true
			var by := meet(e, w, blow, ctx, e.id in turned if s.trust and turned != null else e.state == "guard", s.time)
			if by:
				s.fx_others("shield" if by == "halo" else "block", s.terrain.at(e.pos) + Vector3.UP * (1.2 if by == "halo" else 0.0), 0, p.peer)
				if by == "halo" and "coal" in imb: set_alight(e, dmg * A.coal, p.peer, imb)   # a halo does not stop the burning
				continue
			if Data.ENEMIES[e.sub].shield: s.ach("slow_blade", p.peer)
			var n := dmg * (2.0 if step else 1.0)
			if "eye" in imb:
				var m: Array = _mark.get(p.name, [0, 0]); var had: int = m[1] if m[0] == e.id else 0; n *= 1.0 + minf(had * A.eye, A.eye_most); _mark[p.name] = [e.id, had + 1]
			landed.append(e.pos); _touch(e, w, imb, n, p.peer); _harm(e, n, p, imb)
		elif e.kind == "worm" and e.state in ["circle", "emerge"] and (e.pos.distance_to(o) < 30.0 and hits.has(e.id) if s.trust else e.pos.distance_to(o) < 13.0): any = true; s.fight.hurt_worm(e, dmg * 0.8, p.name)
	if landed and "lightning" in imb: _leap(p, imb, dmg, landed[0], seen)
	if heavy and "bed" in imb:
		for e: Sim.Ent in s.ents.values():
			if SimFight.on_foot(e) and not seen.has(e.id) and e.pos.distance_to(o) <= A.wave_far and f.dot(o.direction_to(e.pos)) > 0.6 and not (Data.ENEMIES[e.sub].shield and not shorn(e, s.time)): _harm(e, dmg * A.wave, p, imb)
	s.parts.plagues.blow(p); s.fx("swing_hit" if any else "swing", p.pos + Vector3.UP * 1.3, p.peer)
## What a blow leaves on whom it lands.
func _touch(e: Sim.Ent, w: String, imb: Array, n: float, peer: int) -> void:
	var now := s.time
	if "coal" in imb: set_alight(e, n * A.coal, peer, imb)
	if "frost" in imb: var c: Array = _chill.get(e.id, [0.0, 0.0]); _chill[e.id] = [minf((c[0] if now < c[1] else 0.0) + A.chill, A.chill_most), now + A.chilled]
	if "gall" in imb: _dull[e.id] = now + A.galled
	if "bees" in imb:
		_bees[e.id] = _bees.get(e.id, 0) + 1
		if _bees[e.id] >= A.swarm and not SimFight.steadfast(e.sub): _bees.erase(e.id); e.cd = maxf(e.cd, A.swarmed); if e.state == "wind": e.state = "walk"
	if w == "fang":
		var l: Array = _drops.get(e.id, []).filter(func(t): return now - t < A.venom_in); l.append(now); _drops[e.id] = l
		if l.size() >= A.venom: _drops.erase(e.id); sick[e.id] = now + A.sick_for; SimFight.reel(e, false, now)
func set_alight(e: Sim.Ent, n: float, peer: int, imb: Array) -> void: var b: Array = _burn.get(e.id, [0.0, 0.0, 0, 0.0, []]); _burn[e.id] = [b[0] + n, A.burn, peer, b[3], imb]
## Hurts, and whoever fells them has what their weapon gives for that.
func _harm(e: Sim.Ent, n: float, p: Sim.P, imb: Array) -> void:
	var at := e.pos; s.fight.hurt_enemy(e, n, p.peer if p else 0)
	if s.ents.has(e.id) or p == null: return
	if "water" in imb: p.hp = minf(Data.PLAYER_HP, p.hp + A.water)
	if "furnace" in imb:
		var near: Sim.Ent = null
		for o: Sim.Ent in s.ents.values(): if SimFight.on_foot(o) and o.pos.distance_to(at) <= A.fury_far and (near == null or o.pos.distance_to(at) < near.pos.distance_to(at)): near = o
		if near: set_alight(near, e.maxhp * A.fury, p.peer, imb)
func _leap(p: Sim.P, imb: Array, dmg: float, from: Vector2, seen: Dictionary) -> void:
	_zap[p.name] = _zap.get(p.name, 0) + 1; if _zap[p.name] < A.leap: return
	_zap[p.name] = 0; var near: Array = s.ents.values().filter(func(e): return SimFight.on_foot(e) and not seen.has(e.id) and e.pos.distance_to(from) <= A.leap_far)
	near.sort_custom(func(a, b): return a.pos.distance_to(from) < b.pos.distance_to(from))
	for e: Sim.Ent in near.slice(0, 2): s.fx("leap", s.terrain.at(from) + Vector3.UP, s.terrain.at(e.pos) + Vector3.UP); _harm(e, dmg * A.leapt, p, imb)
## They have turned a blow aside.
func parried(p: Sim.P) -> void:
	_parried[p.name] = s.time; var w := named(p.arm & 31); if w == "": w = row(p.name).hold[0]
	if "blossom" in imbues(p.name, w):
		for q: Sim.P in s.players.values(): if q.dead <= 0.0 and q.pos.distance_to(p.pos) <= A.blossom: q.hp = minf(Data.PLAYER_HP, q.hp + A.healed)
## How fast they come, how hard they strike.
func pace(e: Sim.Ent) -> float: var c: Array = _chill.get(e.id, [0.0, 0.0]); return 1.0 - c[0] if s.time < c[1] else 1.0
func dulled(e: Sim.Ent) -> float: return A.gall if s.time < _dull.get(e.id, 0.0) else 1.0

# ---------------------------------------------------------------- time
func tick(dt: float) -> void:
	for eid: int in _burn.keys():
		var b: Array = _burn[eid]; var e: Sim.Ent = s.ents.get(eid); if e == null: _burn.erase(eid); continue
		b[3] += dt; if b[3] < 0.5 and b[1] > b[3]: continue   # it bites twice a second, not ten times
		var n: float = b[0] * minf(1.0, b[3] / b[1]); b[0] -= n; b[1] -= b[3]; b[3] = 0.0; if b[1] <= 0.001: _burn.erase(eid)
		_harm(e, n, s.players.get(b[2]), b[4])
	for p: Sim.P in s.players.values():
		if p.dodge > 0.0 and not _dashing.get(p.name, false): _dashed[p.name] = s.time
		_dashing[p.name] = p.dodge > 0.0
		if p.only == SPEAR_SET and p.arm & 31 == Data.WEAPONS.abishai.num and p.dead <= 0.0 and s.afoot(p): _set_spear(p)
## Whoever runs into it is stopped dead, by the rules of every stagger.
func _set_spear(p: Sim.P) -> void:
	var d: Dictionary = Data.WEAPONS.abishai; var o := p.p2(); var f := Vector2(-sin(p.yaw), -cos(p.yaw))
	for e: Sim.Ent in s.ents.values():
		if SimFight.on_foot(e) and e.state == "walk" and e.pos.distance_to(o) <= float(d.reach) and f.dot(o.direction_to(e.pos)) > float(d.arc) and not behind(e, o) and SimFight.reel(e, false, s.time): s.fight.hurt_enemy(e, hit("abishai", tier(p.name, "abishai"), 0), p.peer)
func second() -> void:
	for l: Dictionary in [sick, _chill, _dull, _drops, _bees]: for eid: int in l.keys(): if not s.ents.has(eid): l.erase(eid)

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	var d := {}; for p: Sim.P in s.players.values(): d[p.name] = row(p.name)
	d[KNOWN] = Data.WEAPONS.keys().filter(func(w): return Data.WEAPONS[w].has("pattern") and known(w))   # a banner may stand again over a pattern that was taken long ago
	var lit := PackedInt32Array()
	for e: Sim.Ent in s.ents.values():
		if e.kind != "enemy": continue
		var m := int(_burn.has(e.id)) * BURNS | int(pace(e) < 1.0) * SLOWED | int(shorn(e, s.time)) * OUT | int(s.time < sick.get(e.id, 0.0)) * VENOM | int(s.time < _dull.get(e.id, 0.0)) * GALLED
		if m: lit.append(e.id << 6 | m)
	if lit: d[LIT] = lit
	var eye := {}; for name: String in _mark: if d.has(name) and s.ents.has(_mark[name][0]): eye[name] = _mark[name][0]
	if eye: d[EYE] = eye
	return d
func keep() -> Dictionary: return {rows = rows} if rows else {}
func take(d: Dictionary) -> void:
	rows = {}; var got: Variant = d.get("rows"); if not got is Dictionary: return
	for name in got:
		var q: Variant = got[name]; if not name is String or not q is Dictionary: continue
		var r := {own = {sword = [1, ["", ""]]}, hold = ["sword", ""], have = []}
		if q.get("have") is Array: for i in q.have: if i is String and Data.IMBUE.has(i) and not i in r.have: r.have.append(i)
		if q.get("own") is Dictionary:
			for w in q.own:
				var v: Variant = q.own[w]; if not (w is String or w is StringName) or not Data.WEAPONS.has(w) or not v is Array or v.size() < 2 or not (v[0] is int or v[0] is float) or not v[1] is Array: continue
				var set_ := ["", ""]; for i in mini(2, v[1].size()): if v[1][i] is String and v[1][i] in r.have and not v[1][i] in set_: set_[i] = v[1][i]
				r.own[w] = [clampi(int(v[0]), 1, 5), set_]
		var h: Variant = q.get("hold")
		if h is Array and h.size() == 2 and h[0] is String and r.own.has(h[0]): r.hold = [h[0], h[1] if h[1] is String and r.own.has(h[1]) and h[1] != h[0] else ""]
		rows[name] = r
## The ark carries the best of each, and what was made or won. Over there it is everybody's.
func cargo() -> Array:
	var tiers := {}; var have := []
	for name: String in rows.keys() + s.players.values().map(func(p: Sim.P): return p.name) + s.gear.keys():
		var q := row(name); for w: String in q.own: tiers[w] = maxi(tiers.get(w, 0), q.own[w][0])
		for i: String in q.have: if not i in have: have.append(i)
	var l := []
	for w: String in tiers: if w != "sword" or tiers[w] > 1: l.append({kind = "arm", id = String(w), name = Data.WEAPONS[w].name, icon = "gear_blade3" if tiers[w] >= 4 else "gear_blade2", data = tiers[w]})
	for i: String in have: l.append({kind = "imbue", id = i, name = Data.IMBUE[i].name, icon = "gear_blade2", data = null})
	return l
func unload(r: Dictionary) -> void:
	var q: Dictionary = rows.get_or_add("*", {own = {}, hold = ["sword", ""], have = []})
	if r.kind == "arm" and Data.WEAPONS.has(r.id) and r.data is int: q.own[r.id] = [clampi(r.data, 1, 5), ["", ""]]
	elif r.kind == "imbue" and Data.IMBUE.has(r.id) and not r.id in q.have: q.have.append(r.id)
