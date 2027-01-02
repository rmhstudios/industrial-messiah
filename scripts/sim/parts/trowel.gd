class_name Trowel extends Part
## Raises what stands to another tier, or lowers it, see Tiers. Everybody hears `raised`: [[[id, tier], ...], who, which of their requests]. The tier
## is as in Tiers.at, so that of a stream is its type. What is raised is saved here, so an older game still opens the world and finds first tiers.

const REACH := 60.0                ## metres, as for building
const MOST := 200                  ## at once

## Why this one cannot become that, or "". Goods are not asked for.
static func why(b: Factory.B, to: int, techs: Variant) -> String:
	var now := Tiers.at(b.type, b.tier)
	if not Tiers.has(b.type) or to < 1 or to > Tiers.count(b.type) or to == now: return "It cannot be raised"
	if not Tiers.known(b.type, to, techs): return "Research %s first" % Data.TECHS[missing(b.type, to, techs)].name
	var room: int = Tiers.row(b.type, to).get("cap", 0)
	if b.def.has("cap") and room < int(b.def.cap) and holds(b) > room: return "Empty it first"
	return ""
static func missing(type: String, to: int, techs: Variant) -> String:
	var r := ""
	while to > 1:
		var t := Tiers.tech(type, to); if not techs.has(t): r = t
		to = Tiers.from(type, to)
	return r
static func holds(b: Factory.B) -> int: return [b.inv, b.out, b.data.get("chest", {})].reduce(func(a, d): return a + d.values().reduce(func(x, n): return x + n, 0), 0)
## [what has to be paid, what is given back] to make one out of the other. dearer: Sim.mod("build_cost"), which nobody gets back. A worn one gives less.
## kept: how much of the usual price comes back, where goods are cheaper in this world.
static func bill(b: Factory.B, to: int, covenant := "", dearer := 1.0, kept := 1.0) -> Array:
	var pay := {}; var back := {}; var d := Tiers.step(b.type, Tiers.at(b.type, b.tier), to, covenant)
	for k in d: (pay if d[k] > 0 else back)[k] = absi(d[k])
	return [Data.scaled(pay, dearer), Factory.part_down(back, kept * (1.0 - Data.MEND * (1.0 - b.hp / b.maxhp)))]

## "raise" [ids, tier]: the nearest first, as many as there are goods for. tier 0: the next step of each, the first way where there are two.
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "raise": return false
	if a.size() != 2 or not (a[0] is Array or a[0] is PackedInt32Array) or not a[1] is int or p.dead > 0.0: return true
	var l := []; var seen := {}
	for bid in Array(a[0]).slice(0, MOST): if bid is int and not seen.has(bid): seen[bid] = true; var b: Factory.B = s.fac.all.get(bid); if b and Factory.gap(b, p.p2()) <= REACH: l.append(b)
	l.sort_custom(func(x, y): return x.center().distance_squared_to(p.p2()) < y.center().distance_squared_to(p.p2()))
	var done := work(p, s.fac, l, a[1])
	if done: tell_raised(done, p.peer, p.seq); s.happen("raised", p.name, [done.size()])
	else: s.emit.call("raised", [[], p.peer, p.seq], p.peer)   # so that whoever showed it already takes it back
	return true
## Raises those of `l`, which stand in `fac`, in this order, as far as there are goods, and says what stood in the way. -> [[id, tier], ...]
func work(p: Sim.P, fac: Factory, l: Array, tier: int) -> Array:
	var done := []; var deed := []; var no := ""; var short := {}
	for b: Factory.B in l:
		var to := tier
		if to == 0:
			var n := Tiers.next(b.type, Tiers.at(b.type, b.tier)); if n.is_empty(): continue
			to = n[0]
		var w := why(b, to, s.techs); if w != "": no = w; continue
		var c := bill(b, to, s.covenant, s.mod("build_cost"), s.economy.kept()); if not s.economy.can_afford(c[0]): short = c[0] if short.is_empty() else short; continue
		s.economy.pay(c[0]); s.economy.refund(c[1]); deed.append([b.id, Tiers.at(b.type, b.tier), to, {} if s.parts.dev.gratis() else c[0], c[1], b.hp / b.maxhp]); fac.refit(b, to); done.append([b.id, to])
	if deed and fac == s.fac: s.parts.undo.raised(p, deed)   # not on the back of the Behemoth
	if short: s.toast(s.economy.missing(short), "bad", p.peer)
	elif done.is_empty() and no: s.toast(no, "bad", p.peer)
	return done
func tell_raised(rows: Array, by := 0, nth := 0) -> void: s.emit.call("raised", [rows, by, nth], 0); s.construction.recount(); s.parts.land.forget_balms()
## Whether one may be built at this tier at once: the build menu asks for it with what it sends.
func may(type: String, tier: Variant, gifted := true) -> bool:
	return tier is int and (tier == 1 or Tiers.OF.has(type) and tier > 1 and tier <= Tiers.count(type) and not (gifted and s.gifts.has(type)) and Tiers.known(type, tier, s.techs))
## For whoever builds one of a higher tier at once and has been paid: mending, tablets, the build menu.
func set_tier(b: Factory.B, to: int) -> void:
	if to < 2 or not Tiers.has(b.type) or to > Tiers.count(b.type): return
	s.fac.refit(b, to); tell_raised([[b.id, to]])

func hello(_p: Sim.P) -> Dictionary: return {tiers = s.fac.raised} if s.fac.raised else {}
func keep() -> Dictionary: return {tiers = s.fac.raised.duplicate()} if s.fac.raised else {}
func take(d: Dictionary) -> void:
	var t: Variant = d.get("tiers"); if not t is Dictionary: return
	for bid in t: var b: Factory.B = s.fac.all.get(bid) if bid is int else null; if b and t[bid] is int and t[bid] > 1 and t[bid] <= Tiers.count(b.type) and not b.type in Tiers.ROADS: s.fac.refit(b, t[bid], false)
	s.construction.recount(false); s.parts.land.forget_balms()
