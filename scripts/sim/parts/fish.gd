class_name Fish extends Part
## Fish in the rivers and lakes. Where their shoals stand is reckoned in native/src/fish.rs from the land alone. How many are in one hangs on the life of the
## land around it and on what was taken lately, and that is here. What a player catches their own machine decides. The numbers are `Data.FISH`.

const F := Data.FISH
var nat := NativeFish.new()
var low := {}                      ## cell of a shoal -> how many fish are missing there. Only those where some are
var lines := {}                    ## peer -> [cell, where the cork lies]: what others see of somebody who fishes
var _open := false

func shoals() -> NativeFish:
	if not _open: _open = true; nat.setup(s.terrain.nat, s.terrain.level)
	return nat
## How many fish have room where the land lives so much.
static func room(life: float) -> int: return roundi(F.full * (F.least + (1.0 - F.least) * NativeLand.green(life) - F.least * NativeLand.dry(life)))
static func stay(life: float, missing: float) -> int: return maxi(0, floori(room(life) - missing + 0.001))
## How many come back in a second.
static func back(life: float) -> float: return (0.5 + 0.5 * NativeLand.green(life)) / F.back
## One second for all of them. The client reckons the same, so nobody has to be told.
static func heal(low_: Dictionary, life: Callable, dt: float) -> void:
	for c: int in low_.keys(): low_[c] -= back(life.call(c)) * dt; if low_[c] <= 0.0: low_.erase(c)
func life(cell: int) -> float: var i := shoals().find(cell); return s.parts.land.at(nat.at(i)) if i >= 0 else 0.0
func many(cell: int) -> int: return stay(life(cell), low.get(cell, 0.0)) if shoals().find(cell) >= 0 else 0

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"angle":
			if a.size() == 2 and a[0] is int and a[1] is Vector2 and a[1].is_finite() and _may(p, a[0]): lines[p.peer] = a
			else: lines.erase(p.peer)
		"fish":   # [cell, how many, where, with a line]
			if a.size() == 4 and a[0] is int and a[1] is int and a[2] is Vector2 and a[2].is_finite() and a[3] is bool and _may(p, a[0]): _catch(p, a[0], a[1], a[2], a[3])
		_: return false
	return true
func _may(p: Sim.P, cell: int) -> bool:
	if not s.techs.has("fishing") or s.ending() or s.parts.plagues._is("blood") or p.dead > 0.0 or p.on != 0 or not s.afoot(p): return false
	var i := shoals().find(cell); return i >= 0 and not s.terrain.frozen(nat.at(i)) and nat.at(i).distance_to(p.p2()) < F.away + F.near + (F.slack if s.trust else 0.0)
func _catch(p: Sim.P, cell: int, n: int, at: Vector2, line: bool) -> void:
	n = mini(clampi(n, 0, 1 if line else F.haul), mini(many(cell), s.pack_max(p) - p.load())); var coin: bool = line and n > 0 and randf() < F.coin
	if n > 0:
		p.pack.fish = p.pack.get("fish", 0) + n; low[cell] = low.get(cell, 0.0) + n; s.ach("fishing", p.peer)
		if coin: s.credits += F.worth; s.stats.earned = s.stats.get("earned", 0.0) + F.worth; s.ach("stater", p.peer); s.happen("stater", p.name); s.toast("A coin in its mouth: +%d talents" % F.worth, "good", p.peer)
	s.emit.call("fish", [p.peer, cell, n, at, line, low.get(cell, 0.0)], 0)
func left(p: Sim.P) -> void: lines.erase(p.peer)
func second() -> void:
	if not s.resting(): heal(low, life, 1.0)
	for k: int in lines.keys(): if not s.players.has(k) or not _may(s.players[k], lines[k][0]): lines.erase(k)

func state() -> Dictionary: return {lines = lines.duplicate()} if lines else {}
func hello(_p: Sim.P) -> Dictionary:
	var d := state(); if low: d.low = low.duplicate()
	return d
func keep() -> Dictionary: return {low = low.duplicate()} if low else {}
func take(d: Dictionary) -> void:
	low = {}; lines = {}; if d.get("low") is Dictionary: for k in d.low: if k is int and d.low[k] is float and is_finite(d.low[k]) and d.low[k] > 0.0: low[k] = minf(d.low[k], F.full)
