class_name Harbour extends Part
## Ships of Tarshish: what a crew sends to the gardens of friends, what it gives for what comes, and how fast that is carried ashore. The site keeps
## the ships (docs/harbours.md there), and `Ships` speaks with it for whoever hosts. This part never does. It puts words into `say`, and `hear` is
## told how things stand over there. Goods are in one save or on one ship: whatever goes away leaves the stores first, and is spoken of
## only once a save has it, see `serial`.

const D := Data.SHIPS; const HEX := "0123456789abcdef"
var mark := ""                     ## the id of this harbour, drawn here. "": none yet
var place := ""                    ## the world it belongs to: "own", or the id of a world of the site. A copy in another place gets a harbour of its own
var before := ""                   ## the harbour of the garden before this one, whose friends come along
var yard := {}                     ## item -> n: from friends and ashore. To build, learn and make with, not to sell or to send on
var lying := {}                    ## item -> n: from friends and still at the quay
var say := []                      ## words for the site, the oldest first: {do, serial, ...}, see `_word`
var aside := {}                    ## voyage -> goods: what we pay for it when they agree
var landed := []                   ## voyages of which everything that is ours is here. The site forgets them once it hears so
var serial := 0; var kept := 0     ## goes up with every change that a save must have, and the last one that a save has
var heap := 0.0                    ## talents' worth that may come ashore at once
var known := {}                    ## how things stand, as the site told it last: {harbour, friends, voyages}
var ended := {}                    ## voyages that we sent back ourselves since the world was opened: nobody has to be told
var trouble := ""                  ## why there is no word from it, for the window

# ---------------------------------------------------------------- goods
static func stacks(goods: Dictionary) -> int:
	var n := 0; for k in goods: n += ceili(float(goods[k]) / float(Data.ITEMS[k].stack))
	return n
static func worth(goods: Dictionary) -> float:
	var v := 0.0; for k in goods: v += goods[k] * float(Data.ITEMS[k].value)
	return v
## What a crew with these technologies has a use for. Only that is sent to it, and it asks for nothing else.
static func useful(techs: Variant) -> Array:
	var l := ["raw_spice", "ore_fe", "ore_cu", "residue"]
	for q in [["glasswork", "sand"], ["windtraps", "water"], ["worm_pens", "bile"], ["worm_teeth", "tooth"]]: if techs.has(q[0]): l.append(q[1])
	for r: String in Data.RECIPES: if Data.knows(Data.RECIPES[r], techs): for k: String in Data.RECIPES[r].output: if not k in l: l.append(k)
	return Data.ITEMS.keys().filter(func(k): return k in l and (k != "residue" or techs.has("refining")))
## Goods out of anything that came over a line: what we know, and as many as there can be.
static func clean(d: Variant) -> Dictionary:
	var r := {}; if d is Dictionary: for k in d: if (k is String or k is StringName) and Data.ITEMS.has(k) and (d[k] is int or d[k] is float) and is_finite(d[k]) and d[k] >= 1 and d[k] <= 1e6: r[String(k)] = int(d[k])
	return r
static func _put(to: Dictionary, goods: Dictionary) -> void: for k in goods: to[k] = to.get(k, 0) + goods[k]
static func _less(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := {}; for k in a: if a[k] > b.get(k, 0): r[k] = a[k] - b.get(k, 0)
	return r
## Takes up to n from the yard and says how many that were, see `Sim.economy.pay`.
func spend(k: String, n: int) -> int:
	var q := mini(n, yard.get(k, 0)); if q <= 0: return 0
	yard[k] -= q; if yard[k] <= 0: yard.erase(k)
	return q
func _have(goods: Dictionary) -> bool: return goods.keys().all(func(k): return s.storage.get(k, 0) >= goods[k])
func _short(goods: Dictionary) -> String: return "Missing: " + ", ".join(goods.keys().filter(func(k): return s.storage.get(k, 0) < goods[k]).map(func(k): return "%s %s" % [Data.fmt(goods[k] - s.storage.get(k, 0)), Data.ITEMS[k].name.to_lower()]))
func _load(goods: Dictionary) -> void: for k in goods: s.storage[k] -= goods[k]
func stands() -> bool: return s.fac.count.get("harbour", 0) > 0
## Something has changed that must not be forgotten, and is told to everybody.
func touch() -> void: serial += 1; s.due = true; tell()

# ---------------------------------------------------------------- what somebody at the harbour does
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act.begins_with("ship_"): return false
	if s.economy.station_for(p, "harbour") == null: return true
	match act:
		"ship_send" when a.size() == 3 and a[0] is String: _send(p, a[0], clean(a[1]), clean(a[2]))
		"ship_answer" when a.size() == 5 and a[0] is String and a[1] is int and a[2] is String: _answer(p, a[0], a[1], a[2], clean(a[3]), clean(a[4]))
		"ship_friend" when a.size() == 1 and a[0] is String and a[0].length() <= 40: if not say.any(func(w): return w.do == "friend"): _word({do = "friend", code = a[0]}, false)
		"ship_part" when a.size() == 1 and a[0] is String: if not friend(a[0]).is_empty(): _word({do = "part", friend = a[0]}, false)
	return true
func friend(who: String) -> Dictionary: return Harbour.named(known.get("friends", []), who)
func voyage(which: String) -> Dictionary: return Harbour.named(known.get("voyages", []), which)
static func named(l: Array, which: String) -> Dictionary: var i := l.find_custom(func(q): return q.id == which); return l[i] if i >= 0 else {}
func _word(w: Dictionary, goods: bool) -> void:
	w.serial = serial + 1 if goods else 0; say.append(w)
	if goods: touch()
	else: tell()
func out() -> int: return known.get("voyages", []).filter(func(v): return v.side == "from").size() + say.filter(func(w): return w.do == "send").size()
func _no(p: Sim.P, t: String) -> void: s.toast(t, "bad", p.peer)
func _send(p: Sim.P, to: String, goods: Dictionary, pay: Dictionary) -> void:
	var f := friend(to); if f.is_empty() or goods.is_empty(): return
	if out() >= D.out: _no(p, "All your ships are out"); return
	if stacks(goods) > D.hold or stacks(pay) > D.hold: _no(p, "That is too much for one ship"); return
	for k in goods.keys() + pay.keys(): if not k in f.about.knows: _no(p, "%s has no use for %s yet" % [f.name, Data.ITEMS[k].name.to_lower()]); return
	if not _have(goods): _no(p, _short(goods)); return
	_load(goods); _word({do = "send", id = _draw(), to = to, name = f.name, cargo = goods, pay = pay}, true)
	s.toast("%s sent a ship to %s" % [p.name, f.name], "good"); s.happen("ship_sent", p.name, [f.name])
## `rev`: the offer that was read. Another one may have come meanwhile.
func _answer(p: Sim.P, which: String, rev: int, what: String, take_: Dictionary, pay: Dictionary) -> void:
	var v := voyage(which); if v.is_empty() or v.state != "open" or say.any(func(entry): return entry.get("id", "") == which): return
	if v.rev != rev: _no(p, "They have changed their offer"); return
	if what != "end" and (v.turn != v.side or v.side == "to" and v.wait > 0) or what == "end" and v.side == "to" and v.wait > 0: return
	match what:
		"agree": take_ = v.take; pay = v.pay
		"offer" when take_.is_empty() or take_.keys().any(func(k): return take_[k] > v.cargo.get(k, 0)) or stacks(pay) > D.hold: return
		"offer": pass
		"end": take_ = {}; pay = {}
		_: return
	if v.side == "to":
		if not _have(pay): _no(p, _short(pay)); return
		_load(pay); if pay: aside[which] = pay
	if what == "end": ended[which] = true
	var w := {do = "answer", id = which, rev = rev, say = what}; if what == "offer": w.take = take_; w.pay = pay
	_word(w, true)
static func _draw() -> String: return Crypto.new().generate_random_bytes(16).hex_encode()

# ---------------------------------------------------------------- what `Ships` asks and tells
## This world is played at `where` now. Whatever another harbour had not yet said comes back to the stores.
func settle(where: String) -> void:
	if mark != "" and place == where: return
	if mark != "": before = ""; _recall()
	mark = _draw(); place = where; landed = []; known = {}; touch()
func _recall() -> void:
	for w: Dictionary in say: if w.do == "send": s.economy.refund(w.cargo)
	for v in aside: s.economy.refund(aside[v])
	say = []; aside = {}
## The next word that may be spoken, {} for none.
func next() -> Dictionary: return say[0] if say and int(say[0].serial) <= kept else {}
## The site has heard it.
func said(w: Dictionary) -> void: say.erase(w); if w.serial: touch()
## The site will not have it, and never will. What went aside for an answer stays there until `hear` knows what became of the ship.
func refused(w: Dictionary, why: String) -> void:
	if not w in say: return
	if w.do == "send": s.economy.refund(w.cargo); s.toast("The ship to %s is back. %s" % [w.name, why], "bad")
	else: s.toast(why, "bad")
	said(w)
## Voyages that a save knows to be landed.
func done() -> Array: return landed.filter(func(q): return q[1] <= kept and not voyage(q[0]).is_empty()).map(func(q): return q[0])
func _is_landed(which: String) -> bool: return landed.any(func(q): return q[0] == which)
func _land(v: Dictionary, own: Dictionary, theirs: Dictionary) -> void:
	s.economy.refund(own); _put(lying, theirs); landed.append([v.id, serial + 1]); touch()
## How things stand, by the site's word. Believe nothing of it unread.
func hear(d: Dictionary) -> void:
	var q := _read(d); if q.is_empty(): return
	var had := {}; for v: Dictionary in known.get("voyages", []): had[v.id] = v
	var first := known.is_empty(); known = q; trouble = ""
	for v: Dictionary in q.voyages:
		if _is_landed(v.id): continue
		var was: Dictionary = had.get(v.id, {}); var mine: Dictionary = aside.get(v.id, {}); var waits := say.any(func(w): return w.get("id", "") == v.id)
		if v.state == "open":
			if v.side == "to" and v.turn == "to" and not waits and mine: aside.erase(v.id); s.economy.refund(mine); touch()   # they want something else for it
			if v.wait == 0 and v.turn == v.side and (was.is_empty() or was.wait > 0 or was.turn != v.turn): s.toast(("%s is at your harbour" if v.side == "to" else "%s has made a new offer") % ("A ship from " + v.name if v.side == "to" else v.name), "good")
		elif v.side == "to":
			var agreed: bool = v.state == "agreed"; aside.erase(v.id); _land(v, _less(mine, v.pay) if agreed else mine, v.take if agreed else {})
			if agreed: s.toast("%s: the goods are yours" % v.name, "good"); _traded(v)
			elif was and was.wait == 0 and not v.id in ended: s.toast("The ship from %s has sailed again" % v.name, "info")
		elif v.wait == 0:
			var agreed: bool = v.state == "agreed"; _land(v, _less(v.cargo, v.take) if agreed else v.cargo, v.pay if agreed else {})
			s.toast(("Your ship is home from %s" if agreed else "Your ship is home from %s with all it carried") % v.name, "good"); if agreed: _traded(v)
	for v in aside.keys(): if voyage(v).is_empty() and not say.any(func(w): return w.get("id", "") == v): s.economy.refund(aside[v]); aside.erase(v); touch()
	landed = landed.filter(func(l): return not voyage(l[0]).is_empty()); if first: s.due = true
	tell()
func _traded(v: Dictionary) -> void: s.happen("ship_traded", "", [v.name])
static func _hex(x: Variant) -> bool: return x is String and x.length() == 32 and x.lstrip(HEX) == ""
static func _text(x: Variant) -> String: return x.left(60).replace("{", "(").replace("}", ")") if x is String else ""
static func _num(x: Variant) -> int: return int(x) if (x is float or x is int) and is_finite(x) and x >= 0 and x < 1e9 else 0
static func _read(d: Dictionary) -> Dictionary:
	if not d.get("harbour") is Dictionary or not d.get("friends") is Array or not d.get("voyages") is Array: return {}
	var r := {code = _text(d.harbour.get("code")), friends = [], voyages = []}
	for f in d.friends:
		if not f is Dictionary or not _hex(f.get("id")): continue
		var a: Dictionary = f.about if f.get("about") is Dictionary else {}; var knows: Array = a.knows if a.get("knows") is Array else []
		r.friends.append({id = f.id, name = _text(f.get("name")), owner = _text(f.get("owner")), away = _num(f.get("away")), about = {level = clampi(_num(a.get("level")), 0, Data.PROPHECIES.size() - 1), ashore = _num(a.get("ashore")), knows = Data.ITEMS.keys().filter(func(k): return k in knows)}})
	for v in d.voyages:
		if not v is Dictionary or not _hex(v.get("id")) or not v.get("side") in ["from", "to"] or not v.get("turn") in ["from", "to"] or not v.get("state") in ["open", "agreed", "home"]: continue
		r.voyages.append({id = v.id, side = v.side, name = _text(v.get("friendName")) if _text(v.get("friendName")) else "A garden that is gone", cargo = clean(v.get("cargo")), take = clean(v.get("take")), pay = clean(v.get("pay")), state = v.state, turn = v.turn, rev = _num(v.get("rev")), wait = _num(v.get("wait"))})
	return r
## What the harbours of friends are told of us.
func about() -> Dictionary: return {level = s.level, ashore = roundi(rate()), knows = useful(s.techs)}

# ---------------------------------------------------------------- carried ashore
## Talents' worth in a minute.
func rate() -> float: return Data.ashore(s.level, s.crew)
func second() -> void:
	if lying.is_empty() or not stands(): heap = minf(heap + rate() / 60.0, rate() * D.heap); return
	heap = minf(heap + rate() / 60.0, rate() * D.heap); var can := useful(s.techs)
	for k: String in lying.keys():
		if not k in can: continue
		var n := mini(lying[k], floori(heap / float(Data.ITEMS[k].value))); if n <= 0: continue
		heap -= n * float(Data.ITEMS[k].value); yard[k] = yard.get(k, 0) + n; lying[k] -= n; if lying[k] <= 0: lying.erase(k)

# ---------------------------------------------------------------- told and kept
func _all() -> Dictionary: return {known = known, waits = say.map(func(w): return {do = w.do, id = w.get("id", ""), name = w.get("name", ""), cargo = w.get("cargo", {}), pay = w.get("pay", {})}), trouble = trouble, landed = landed.map(func(l): return l[0])}
func tell() -> void: s.emit.call("harbour", _all().duplicate(true), 0)
func hello(_p: Sim.P) -> Dictionary: return _all().merged({yard = yard, lying = lying}).duplicate(true) if mark != "" or yard else {}
func state() -> Dictionary: return {yard = yard, lying = lying} if yard or lying else {}
func keep() -> Dictionary:
	return {id = mark, place = place, before = before, yard = yard, lying = lying, say = say.filter(func(w): return w.serial), aside = aside, landed = landed.map(func(l): return l[0]), heap = heap}.duplicate(true) if mark != "" or before != "" or yard or lying else {}
func take(d: Dictionary) -> void:
	mark = d.id if _hex(d.get("id")) else ""; place = d.place if d.get("place") is String else ""; before = d.before if _hex(d.get("before")) else ""; yard = clean(d.get("yard")); lying = clean(d.get("lying"))
	heap = clampf(d.heap, 0.0, 1e12) if d.get("heap") is float and is_finite(d.heap) else 0.0; say = []; aside = {}; landed = []; known = {}; serial = 0; kept = 0
	if d.get("aside") is Dictionary: for v in d.aside: if _hex(v): aside[v] = clean(d.aside[v])
	if d.get("landed") is Array: for v in d.landed: if _hex(v): landed.append([v, 0])
	if d.get("say") is Array: for w in d.say:
		if not w is Dictionary or not _hex(w.get("id")): continue
		if w.get("do") == "send" and _hex(w.get("to")): say.append({do = "send", id = w.id, to = w.to, name = _text(w.get("name")), cargo = clean(w.get("cargo")), pay = clean(w.get("pay")), serial = 0})
		elif w.get("do") == "answer" and w.get("say") in ["agree", "offer", "end"] and w.get("rev") is int: say.append({do = "answer", id = w.id, rev = w.rev, say = w.say, serial = 0}.merged({take = clean(w.get("take")), pay = clean(w.get("pay"))} if w.say == "offer" else {}))
## Over the flood the friends come along. What lies here stays under the water, as all stores do.
func follow(old: Part) -> void: before = old.mark if old.mark != "" else old.before
