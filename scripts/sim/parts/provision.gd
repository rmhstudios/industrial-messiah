class_name Provision extends Part
## Food of manna: a few pieces of one kind that somebody has at their belt, and what it does them once it is eaten. The numbers are `Data.PROVISION` and `Data.FOODS`.

const D := Data.PROVISION
var bag := {}        ## player's name -> [food, how many], never of none
var good := {}       ## player's name -> [food, seconds it still does them good]
var _wait := {}      ## peer -> time before which nothing more is eaten

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"provide": if a and a[0] is String and (Data.FOODS.has(a[0]) or a[0] == "") and p.dead <= 0.0 and s.fac.store_near(p.p2()): _provide(p, a[0])
		"eat": _eat(p)
		_: return false
	return true
## Fills the belt with that food. What was there of another kind goes back, and "" only puts it back.
func _provide(p: Sim.P, k: String) -> void:
	var had: Array = bag.get(p.name, ["", 0]); if had[1] > 0 and had[0] != k: s.storage[had[0]] = s.storage.get(had[0], 0) + had[1]; bag.erase(p.name); had = [k, 0]   # five more never burst the stores
	if k == "": return
	var n := mini(D.most - int(had[1]), s.storage.get(k, 0)); if n <= 0: return
	s.storage[k] -= n; bag[p.name] = [k, int(had[1]) + n]
## Whoever unloads at home takes what they have eaten on the way.
func refill(p: Sim.P) -> void: if bag.has(p.name): _provide(p, bag[p.name][0])
func _eat(p: Sim.P) -> void:
	if not bag.has(p.name) or p.dead > 0.0 or s.time < _wait.get(p.peer, 0.0): return
	var k: String = bag[p.name][0]; var d: Dictionary = Data.FOODS[k]; if no(k, p.hp, good.get(p.name, [])) != "": return
	_wait[p.peer] = s.time + D.wait; bag[p.name][1] -= 1; if bag[p.name][1] <= 0: bag.erase(p.name)
	if d.has("heal"): p.hp = minf(Data.PLAYER_HP, p.hp + d.heal)
	if d.has("time"): good[p.name] = [k, d.time]
	s.emit.call("meal", [p.peer, k], 0)
## Why somebody does not eat that now, "" if they do. The client asks the same.
static func no(k: String, hp: float, now: Array) -> String:
	var d: Dictionary = Data.FOODS[k]
	if d.has("heal"): return "You are not hurt" if hp >= Data.PLAYER_HP - 0.5 else ""
	return "It still does you good" if now and now[0] == k and now[1] > d.time - D.soon else ""
func second() -> void:
	if not s.resting(): for n: String in good.keys(): good[n][1] -= 1.0; if good[n][1] <= 0.0: good.erase(n)
func left(p: Sim.P) -> void: _wait.erase(p.peer)
func dig(p: Sim.P) -> float: return Data.FOODS[good[p.name][0]].get("dig", 1.0) if good.has(p.name) else 1.0
## The same for a harvester with somebody at its wheel.
func driven(e: Sim.Ent) -> float: var p: Sim.P = s.players.get(e.driver); return dig(p) if p else 1.0

func state() -> Dictionary:
	var d := {}; if bag: d.bag = bag.duplicate(true)
	if good: d.good = good.duplicate(true)
	return d
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return state()
func take(d: Dictionary) -> void:
	bag = _sound(d.get("bag"), func(_k, n): return clampi(int(n), 0, D.most)); good = _sound(d.get("good"), func(k, n): return clampf(float(n), 0.0, Data.FOODS[k].get("time", 0.0)))
static func _sound(d: Variant, fit: Callable) -> Dictionary:
	var r := {}; if not d is Dictionary: return r
	for n in d:
		var q: Variant = d[n]; if not n is String or not q is Array or q.size() != 2 or not q[0] is String or not Data.FOODS.has(q[0]) or not (q[1] is int or q[1] is float) or not is_finite(q[1]): continue
		var v: Variant = fit.call(q[0], q[1]); if v > 0: r[n] = [q[0], v]
	return r
