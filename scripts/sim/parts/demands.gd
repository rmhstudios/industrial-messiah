class_name Demands extends Part
## What the houses come and ask of the crew unasked, and what they make of the answer: the first greeting, and from then on a demand now and then. One matter is open at a time,
## and silence is an answer too. The numbers are in Data.DEMANDS, what a deed counts with a leader is asked of the part `leaders`. No mast is needed for any of it.

const D := Data.DEMANDS
const DEMAND := ["goods", "talents"]
## kind of a matter -> the answers it takes: answer -> [key of Wrath.WHY, what is said]
const ANSWERS := {
	greeting = {honour = ["greeted", "You honoured the leader of the %s"], plain = ["greeted", "You greeted the leader of the %s"], defy = ["slighted", "You defied the leader of the %s"]},
	goods = {give = ["met", "You met the demand of the %s"], refuse = ["refused", "You refused the demand of the %s"]},
	talents = {give = ["met", "You met the demand of the %s"], refuse = ["refused", "You refused the demand of the %s"]}}

const ODD := {honour = "rival", defy = "defied"}   ## answer that the rival of a house hears of -> key of Wrath.WHY

var matter := {}          ## {id, kind, house, left: seconds, item: good or "", n: how many of it or how many talents, warned}, or {}
var ids := 0              ## the last id given out, so that a late answer never hits the next matter
var greeted := false      ## the greeting of this garden has come, or never will
var greet := 0.0          ## seconds of rank 1 on the way to it
var wait := 0.0           ## seconds until the next demand, 0: not drawn yet
var still := false        ## for tests that count in plain numbers: nobody comes and nothing runs
var _rng := RandomNumberGenerator.new()   ## its own, so that nothing else that chance decides is changed

## Nothing is asked in the flood, nor under a covenant without raids. The day of rest only holds time.
func _off() -> bool: return s.ending() or not s.resting() and s.mod("raids") <= 0.0
func _draw(span: Vector2) -> void: _roll(); wait = _rng.randf_range(span.x, span.y)
func _roll() -> void: _rng.seed = hash([s.seed, s.planet, int(s.time * 10.0), ids, "demands"])
func emit_(house: int, what: String, who: String) -> void: s.emit.call("demand", [house, what, who], 0)

# ---------------------------------------------------------------- time
func second() -> void:
	if still or s.players.is_empty() or not s.raid.is_empty() or s.resting() or _off(): return
	if not matter.is_empty():
		matter.left -= 1.0
		if matter.left <= 0.0: _silence()
		elif matter.left <= D.warn and not matter.warned: matter.warned = true; s.toast("%d minutes left to answer the %s" % [roundi(D.warn / 60.0), Data.HOUSES[matter.house].name], "bad")
		return
	if not greeted:
		if s.level > D.done: greeted = true   # a world from before, whose crew has long met them
		elif s.level >= D.from:
			greet += 1.0
			if greet >= D.greet: greeted = true; _open("greeting", 0, D.answer)
		return
	if s.level < D.level: return
	if wait <= 0.0: _draw(D.first)
	wait -= 1.0
	if wait <= 0.0 and not call_now(): wait = D.retry
## Who may ask something just now.
func _askers() -> Array:
	var w: Wrath = s.parts.wrath
	return range(4).filter(func(h): return w.truce[h] <= 0.0 and s.raid.get("house", -1) != h and w.coming != h and not s.parts.war.at_war(h) and not s.parts.parley.holds(h, "peace"))
## A demand now, of that house or of one drawn, a neutral one rather than another. False if a matter is open or nobody can ask.
func call_now(house := -1) -> bool:
	if not matter.is_empty(): return false
	_roll()
	if house < 0:
		var l := []
		for h: int in _askers():
			for i in D.neutral if Wrath.bond(s.rep[h]) == "neutral" else 1: l.append(h)
		if l.is_empty(): return false
		house = l[_rng.randi() % l.size()]
	var half: float = D.share * Parley.unit(s.level, s.cost_mul())
	var goods: Array = Data.HOUSES[house].wants.filter(func(i): return s.fac.made.get(i, 0) > D.made)
	if not goods.is_empty() and _rng.randf() < D.goods:
		var item: String = goods[_rng.randi() % goods.size()]
		_open("goods", house, D.time, item, maxi(1, roundi(half / float(Data.ITEMS[item].value))))
	else: _open("talents", house, D.time, "", int(maxf(10.0, snappedf(half, 10.0))))
	return true
func _open(kind: String, house: int, seconds: float, item := "", n := 0) -> void:
	ids += 1; matter = {id = ids, kind = kind, house = house, left = seconds, item = item, n = n, warned = false}
	s.toast(("The leader of the %s has come to greet you" if kind == "greeting" else "The %s has a demand for you") % Data.HOUSES[house].name); emit_(house, "came", "")
## After a demand the next one is drawn. After the greeting the first one still is to come.
func _close() -> void:
	if matter.kind in DEMAND: _draw(D.every)
	matter = {}
func _silence() -> void:
	var h: int = matter.house; _close()
	_move(h, D.silence, "silence", false); s.toast("The %s takes your silence as an insult" % Data.HOUSES[h].name, "bad"); emit_(h, "silence", "")
## What the house thinks changes by so much, more or less by what sort of man leads it.
func _move(house: int, n: float, why: String, loud := true) -> void:
	var L: Leaders = s.parts.leaders
	s.parts.wrath.move(house, s.rep[house] + n * L.weigh(house, why), why, loud); L.notice(house, why)

# ---------------------------------------------------------------- what is asked
## "demand" [id, answer]. The first answer of anybody in the crew counts.
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "demand": return false
	if a.size() != 2 or not a[0] is int or not a[1] is String: return true
	if matter.is_empty() or a[0] != matter.id or _off(): s.toast("That has been settled already", "bad", p.peer); return true
	var say: Variant = ANSWERS[matter.kind].get(a[1])
	if say == null: return true
	var h: int = matter.house
	if a[1] == "give" and not _hand_over(p): return true
	_close(); _move(h, D[a[1]], say[0])
	if D.rival.has(a[1]): _move(Wrath.rival(h), D.rival[a[1]], ODD[a[1]])
	s.toast(say[1] % Data.HOUSES[h].name, "good" if D[a[1]] > 0.0 else "bad"); emit_(h, "answer", p.name); s.happen("demand", p.name, [h])
	return true
## All of it or nothing. False and a word about what is missing: the matter stays open.
func _hand_over(p: Sim.P) -> bool:
	var item: String = matter.item; var n: int = matter.n
	if not s.parts.dev.gratis():
		var lack := ""
		if item != "" and s.stock(item) < n: lack = "%d %s" % [n - s.stock(item), Data.ITEMS[item].name.to_lower()]
		elif item == "" and s.credits < n: lack = "%s talents" % Data.fmt(ceilf(n - s.credits))
		if lack: s.toast("You need %s more" % lack, "bad", p.peer); return false
	s.pay({item: n} if item != "" else {}, 0.0 if item != "" else float(n))
	return true

# ---------------------------------------------------------------- told and kept
## id, kind, house, left: seconds in whole minutes, and of a demand item and n. Nothing when none is open.
func state() -> Dictionary:
	if matter.is_empty() or _off(): return {}
	var d := {id = matter.id, kind = matter.kind, house = matter.house, left = ceili(matter.left / 60.0) * 60}
	if matter.kind == "goods": d.item = matter.item
	if matter.kind != "greeting": d.n = matter.n
	return d
func keep() -> Dictionary:
	var d := {}
	if greeted: d.greeted = true
	elif greet > 0.0: d.greet = greet
	if wait > 0.0: d.wait = wait
	if ids > 0: d.ids = ids
	if not matter.is_empty(): d.matter = matter.duplicate()
	return d
func take(d: Dictionary) -> void:
	greeted = d.get("greeted") is bool and d.greeted; greet = Wrath._num(d.get("greet"), 0.0, D.greet, 0.0); wait = Wrath._num(d.get("wait"), 0.0, D.every.y, 0.0)
	ids = int(Wrath._num(d.get("ids"), 0.0, 1e9, 0.0)); matter = _read(d.get("matter"))
	if not matter.is_empty(): ids = maxi(ids, matter.id); greeted = greeted or matter.kind == "greeting"
## A matter of a save, or {} if it makes no sense.
static func _read(x: Variant) -> Dictionary:
	if not x is Dictionary: return {}
	var which: Variant = x.get("id"); var kind: Variant = x.get("kind"); var h: Variant = x.get("house"); var item: Variant = x.get("item", ""); var n: Variant = x.get("n", 0)
	if not (which is int and which > 0 and which <= 1000000000 and kind is String and ANSWERS.has(kind) and h is int and h >= 0 and h < 4 and item is String and n is int): return {}
	var seconds: float = Wrath._num(x.get("left"), 0.0, D.answer if kind == "greeting" else D.time, 0.0)
	if seconds <= 0.0 or kind == "goods" and not item in Data.HOUSES[h].wants or kind != "goods" and item != "" or kind != "greeting" and (n < 1 or n > 1000000000000000): return {}
	return {id = which, kind = kind, house = h, left = seconds, item = item, n = n, warned = x.get("warned") is bool and x.warned}
