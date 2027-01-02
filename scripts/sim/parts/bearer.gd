class_name Bearer extends Part
## The banner of a broken stronghold: whoever takes it up bears it, and whoever strikes them down bears it on. Whoever has it when its time is
## over wears a sash in the colour of that house until the next seventh day. Numbers in Data.BEARER.

const D := Data.BEARER; const KEPT := 64   ## names in `sash`
var house := -1       ## whose banner there is, -1: none
var who := 0          ## the peer who bears it, 0 while it lies
var time_left := 0.0  ## of bearing it. Stands still while it lies
var at := Vector2.ZERO; var lie := 0.0   ## while it lies: where, and seconds until it is gone
var sash := {}        ## name -> [house, day it is put off]

func bears(peer: int) -> bool: return house >= 0 and who == peer
## A house was broken. Only where two could strive for it, and not while one is borne.
func lay(of: int, where: Vector2) -> void:
	if who or s.players.keys().filter(s.parts.duel.wants).size() < 2: return
	house = of; time_left = D.time; _fall(where)
func _fall(where: Vector2) -> void: who = 0; at = where; lie = D.lie; _tell()
## The bearer is one no longer.
func _drop(p: Sim.P) -> void: var k := who; _fall(p.p2() if p else s.home()); s.parts.duel.mend(k)

## Two who may strike each other because of it, and what happens when one yields, see Duel.FRAYS.
func foes(by: Sim.P, on: Sim.P) -> bool: return house >= 0 and who in [by.peer, on.peer] and s.parts.duel.wants(by.peer) and s.parts.duel.wants(on.peer)
func yielded(by: Sim.P, on: Sim.P) -> void:
	if not bears(on.peer): return
	who = by.peer; s.parts.duel.mend(on.peer); _tell()

func request(p: Sim.P, act: String, _a: Array) -> bool:
	if act != "bearer_take": return false
	var du: Duel = s.parts.duel
	if house >= 0 and who == 0 and du.wants(p.peer) and du._stands(p) and not du.kneels(p.peer) and du.of(p.peer).is_empty() and p.p2().distance_to(at) <= D.reach + D.slack: who = p.peer; _tell()
	return true
func tick(dt: float) -> void:
	if house < 0: return
	if who == 0:
		lie -= dt; if lie <= 0.0: house = -1; _tell()
		return
	var p: Sim.P = s.players.get(who)
	if p == null or not s.parts.duel._stands(p) or s.parts.carry.gone.has(who) or not s.parts.duel.wants(who): _drop(p); return
	time_left -= dt; if time_left <= 0.0: _done(p)
func _done(p: Sim.P) -> void:
	var day: int = s.parts.sabbath.next_day(); sash[p.name] = [house, day if day > s.day() else day + Data.SABBATH.every]
	var of := house; house = -1; who = 0; s.parts.duel.mend(p.peer); _tell()
	s.toast("%s wears the sash of the %s" % [p.name, Data.HOUSES[of].name], "good"); s.happen("bearer", p.name, [of])
func second() -> void:
	for n: String in sash.keys(): if s.day() > sash[n][1] or s.day() == sash[n][1] and s.clock >= Data.SABBATH.clock: sash.erase(n); _tell()
func left(p: Sim.P) -> void: if bears(p.peer): _drop(p)

func renamed(from: String, to: String, shared: bool) -> void:
	if not shared: Part.pass_on(sash, from, to)
## Another machine takes over: it lies at home over there until whoever bore it is back.
func luggage(p: Sim.P) -> Dictionary: return {bore = true} if bears(p.peer) else {}
func unpack(p: Sim.P, d: Dictionary) -> void: if d.get("bore") is bool and d.bore and house >= 0 and who == 0: who = p.peer; _tell()
func _tell() -> void: s.emit.call("bearer", state(), 0)
func state() -> Dictionary:
	var d := {}
	if house >= 0: d = {house = house, who = who, left = time_left, at = at, foes = s.players.keys().filter(s.parts.duel.wants)}
	if sash: d.sash = {}; for n: String in sash: d.sash[n] = sash[n][0]
	return d
func keep() -> Dictionary:
	var d := {}; if sash: d.sash = sash
	if house >= 0: d.banner = {house = house, left = time_left}.merged({at = at, lie = lie} if who == 0 else {})
	return d
func take(d: Dictionary) -> void:
	house = -1; who = 0; sash = {}
	if d.get("sash") is Dictionary:
		for k in d.sash: var v = d.sash[k]; if k is String and v is Array and v.size() == 2 and _house(v[0]) and v[1] is int and v[1] >= s.day() and v[1] <= s.day() + Data.SABBATH.every and sash.size() < KEPT: sash[k] = [v[0], v[1]]
	var b = d.get("banner"); if not b is Dictionary or not _house(b.get("house")): return
	house = b.house; time_left = Passing.num(b.get("left"), 1.0, D.time, D.time); lie = Passing.num(b.get("lie"), 0.0, D.lie, D.lie)
	at = b.at if b.get("at") is Vector2 and b.at.is_finite() and maxf(absf(b.at.x), absf(b.at.y)) < Data.WORLD * 0.5 else s.home()
static func _house(x: Variant) -> bool: return x is int and x >= 0 and x < Data.HOUSES.size()
