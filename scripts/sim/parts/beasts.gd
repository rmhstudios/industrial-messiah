class_name Beasts extends Part
## The beasts of the field: whoever meets a kind first names it for everybody, and one that is named can be tamed and helps in its own way.
## Where they walk is reckoned in native/src/herd.rs, the numbers are `Data.HERD`, `Data.BEASTS`, `Data.FEARS` and `Data.HELPS`.

const H := Data.HERD; const F := Data.FEARS; const G := Data.HELPS
const KINDS := ["lamb", "hart", "fox", "hare", "dove", "raven", "ass", "lion"]   ## as in `Data.BEASTS`, the place is the number in the herd
const NO := "%s would rather not be a beast"; const LETTERS := 24; const KNEEL := 15; const FAR := 2.0   ## FAR: metres more than the client allows itself, for what it shows is a moment old. KNEEL: the pose, as in figures.gd
var herd: NativeHerd               ## null until the first tick or the first who joins
var given := {}                    ## kind -> [name, who gave it or "", day]
var asks := {}                     ## kind -> [peer who is finding a name for it, seconds left]
var tame := {}                     ## name of a person -> kind that is theirs, also while they are away
var mine := {}                     ## peer -> number of their beast in the herd
var shy := {}                      ## id of a raider that a lion has made flinch -> true
var _found := {}                   ## name of a person -> seconds their fox has searched
var _shuns := {}                   ## names of people who want no part in pranks and are away -> true
var _come: Array = []              ## kinds that came with the ark: two of each still have to walk ashore
var _due := 0.0; var _rng := RandomNumberGenerator.new(); var _rooms := PackedInt32Array(); var _shell := [0, 0]
var _sent := {}; var _abed := {}; var _looked := {}; var _roared := {}; var _cried := {}; var _heard := {}   ## peer -> is the fox away, where it lies by their bed, when the dove and the lion were last asked. [peer, serpent] and peer -> warned

func open() -> void:
	if herd: return
	herd = NativeHerd.new(); _rng.seed = s.seed + 13; s.parts.land.level(); herd.setup(s.terrain.nat, s.parts.land.nat, s.seed + 13, Data.herd_nums())
## Where a beast can come along. Of whoever has fallen, sits, is sold, swallowed or in a game it waits where it is: beside them it would tell where they
## hide. The only place that says so.
func afoot(p: Sim.P) -> bool: return p.dead <= 0.0 and s.afoot(p) and not s.harm.safe(p) and not s.parts.games.plays(p)
## Has it stayed below, because its person walks on the deck of the Behemoth or is carried there? Then it warns of nothing. An ass has already given them its bags.
func _below(p: Sim.P) -> bool: return Village.up(p) or p.on < 0 and s.players.has(-p.on) and _below(s.players[-p.on])
## The number of their beast if it is of this kind, else 0.
func helper(p: Sim.P, kind: String) -> int: return mine.get(p.peer, 0) if tame.get(p.name) == kind else 0
func _at(beast: int) -> Vector2: var r := herd.row(beast); return Vector2(r[1], r[2]) if r else Vector2.INF
func bring(kind: String, at: Vector2, n: int) -> int: open(); return herd.spawn(KINDS.find(kind), at, n)

# ---------------------------------------------------------------- names
## What somebody typed, as it may stand in a prompt, in the chronicle and on the map. "" when nothing is left.
static func clean(t: String, most := LETTERS) -> String:
	var r := ""
	for c in t.left(400):
		var u := c.unicode_at(0)
		if u < 32 or u >= 127 and u <= 160 or u >= 0x2000 and u <= 0x200A or u in [0x2028, 0x2029, 0x202F, 0x205F, 0x3000]: c = " "
		elif u in [0xAD, 0x34F, 0x61C, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x2800, 0x3164, 0xFFA0] or u >= 0x180B and u <= 0x180F or u >= 0xFE00 and u <= 0xFE0F or u >= 0xFFF0 and u <= 0xFFFB or u >= 0x1D173 and u <= 0x1D17A or u >= 0xE0000: continue   # these take no room, or all of it
		r += c
	r = _is("\\[[^\\[\\]]*\\]|<[^<>]*>").sub(Pattern.seen(r), "", true); for c in "[]<>{}": r = r.replace(c, "")
	return _is("(\\p{M}{2})\\p{M}+").sub(" ".join(r.split(" ", false)), "$1", true).left(most).strip_edges()   # more marks than two on a letter reach into the lines above
static var _res := {}
static func _is(what: String) -> RegEx:
	if not _res.has(what): _res[what] = RegEx.create_from_string(what)
	return _res[what]
## Whether there is anything to call it by. A mark is no letter.
static func _enough(name: String) -> bool: return _is("[^\\p{M}\\s]").search_all(name).size() >= 2
## The words in it, small and without marks: " fat bo ". Two spaces if there are no letters.
static func _words(t: String) -> String: return " %s " % _is("[^\\p{L}\\p{N}]+").sub(_is("\\p{M}").sub(TextServerManager.get_primary_interface().strip_diacritics(t), "", true).to_lower(), " ", true).strip_edges()
func called(kind: String) -> String: return given[kind][0] if given.has(kind) else "a beast without a name"
## The same at the head of a sentence, about somebody's own. The host may have taken the name away.
func _own(kind: String) -> String: return given[kind][0] if given.has(kind) else "Your beast"
## Only our own letters take an s.
static func many(n: String) -> String: return n + "s" if n and n.unicode_at(n.length() - 1) < 0x250 else n
## Why this kind cannot be called that, or "".
func _wrong(kind: String, name: String) -> String:
	if not _enough(name): return "At least two letters"
	var low := name.to_lower(); for k in given: if k != kind and given[k][0].to_lower() == low: return "That name is taken"
	var here := []; for p: Sim.P in s.players.values(): here.append(p.name); if not p.fair and _means(name, p.name): return (NO if p.out else "%s is still loading") % p.name   # who loads has not been asked yet
	for n: String in _shuns: if not n in here and _means(name, n): return NO % n
	return ""
## Whether somebody of that name would find themselves in it.
static func _means(name: String, who: String) -> bool: var w := _words(who); return w in _words(name) if w != "  " else clean(who).to_lower() == name.to_lower()
func _ask(p: Sim.P, beast: int) -> void:
	var r := herd.row(beast); if r.is_empty() or Vector2(r[1], r[2]).distance_to(p.p2()) > H.name + FAR: return
	var kind: String = KINDS[int(r[0])]; if given.has(kind): return
	if asks.has(kind) and asks[kind][0] != p.peer: s.emit.call("naming", [kind, false, s.players[asks[kind][0]].name, asks[kind][1]], p.peer); return
	_drop(p); asks[kind] = [p.peer, H.name_time]; s.emit.call("naming", [kind, true, p.name, H.name_time], p.peer)
## Whatever they were finding a name for is free again.
func _drop(p: Sim.P) -> void: for k in asks.keys(): if asks[k][0] == p.peer: asks.erase(k)
func _give(p: Sim.P, kind: String, text: String) -> void:
	if not kind in KINDS: return
	if given.has(kind): if given[kind][1] != p.name: s.toast("Somebody has already named it %s" % called(kind), "bad", p.peer)
	if given.has(kind): return
	if not asks.has(kind) or asks[kind][0] != p.peer: s.toast("You took too long to find a name", "bad", p.peer); return
	var name := clean(text); var no := _wrong(kind, name); if no != "": s.toast(no, "bad", p.peer); return
	asks.erase(kind); given[kind] = [name, p.name, s.day()]; _told(kind, p); s.happen("named", p.name, [kind, name])
## The host puts right what somebody called it, or takes the name away. Then nobody is said to have given it: whoever did wrote something else.
func _rename(p: Sim.P, kind: String, text: String) -> void:
	if p != s.chief() or not kind in KINDS: return
	var was := given.get(kind, ["", "", s.day()]) as Array
	if text == "":
		if given.erase(kind): _told(kind, p); s.parts.chronicles.beast_renamed(was[0], "")
		return
	var name := clean(text); var no := _wrong(kind, name); if no != "": s.toast(no, "bad", p.peer); return
	if was[0] == name: return
	asks.erase(kind); given[kind] = [name, "", was[2]]; _told(kind, p); s.parts.chronicles.beast_renamed(was[0], name)
## Names go out here and in `hello`, not in every `state`. p: whose doing it was.
## The list is a row of `Rows.Named`.
func _told(kind: String, p: Sim.P) -> void: var g: Array = given.get(kind, ["", "", 0]); s.emit.call("named", [kind, g[0], p.name, g[1], g[2]], 0)

# ---------------------------------------------------------------- into another garden
func cargo() -> Array: return given.keys().map(func(k): return {kind = "beast", id = String(k), name = given[k][0], icon = "beast_" + k, data = given[k].slice(0, 2)})
func unload(r: Dictionary) -> void:
	if r.id in KINDS and r.data is Array and r.data.size() == 2 and r.data[0] is String and r.data[1] is String: given[r.id] = [r.data[0], r.data[1], 1]; _come.append(r.id)
## Two of a kind come to `at` from 60 m away, side by side, and are gone once they are there: into the ark.
var _called := {}                  ## number in the herd -> [where it goes, seconds left, metres that are near enough: birds circle over it]
func gather(kind: String, at: Vector2) -> void:
	open(); var from := _green(); var way := from - at; from = at + (way.normalized() if way.length() > 1.0 else Vector2.RIGHT) * 60.0
	for i in 2: var beast := bring(kind, from + way.normalized().orthogonal() * (i * 2.0 - 1.0), 1); if beast: herd.tame(beast, -1); herd.errand(beast, at, 1.0); _called[beast] = [at, 90.0, 5.0 if kind in ["dove", "raven"] else 3.0]
func _gathered(dt: float) -> void:
	for beast: int in _called.keys(): _called[beast][1] -= dt; if _called[beast][1] <= 0.0 or _at(beast).distance_to(_called[beast][0]) < _called[beast][2] or not _at(beast).is_finite(): herd.remove(beast); _called.erase(beast)
func _ashore() -> void:
	for k in _come: bring(k, _green(), 2)
	_come.clear()
## The nearest land to home that lives.
func _green() -> Vector2:
	var h := s.home()
	for i in 600: var q := h + Vector2.from_angle(i * 2.4) * (30.0 + sqrt(i) * 20.0); if s.parts.land.at(q) >= Data.LAND.alive and not s.fac.kept(q) and s.building_at(q) == null: return q
	return h + Vector2(0, 40)

# ---------------------------------------------------------------- one of their own
func _tame(p: Sim.P, beast: int) -> void:
	var r := herd.row(beast); if r.is_empty() or r[5] != 0.0 or mine.has(p.peer) or p.pack.get("raw_spice", 0) < H.price or Vector2(r[1], r[2]).distance_to(p.p2()) > H.tame + FAR: return
	var kind: String = KINDS[int(r[0])]; if not given.has(kind): return
	p.pack.raw_spice -= H.price; if p.pack.raw_spice <= 0: p.pack.erase("raw_spice")
	herd.tame(beast, p.peer); mine[p.peer] = beast; tame.erase(p.name); tame[p.name] = kind; s.toast(Data.BEASTS[kind].say % called(kind), "good", p.peer)
	if tame.size() > SimRoster.FOLK: for n: String in tame: if not s.players.values().any(func(q): return q.name == n): tame.erase(n); _found.erase(n); break
func _forget(p: Sim.P) -> void: for d: Dictionary in [mine, _sent, _abed, _looked, _roared, _heard]: d.erase(p.peer)
func joined(p: Sim.P) -> void:
	if tame.has(p.name): open(); var beast := herd.spawn(KINDS.find(tame[p.name]), p.p2() + Vector2(sin(p.yaw), cos(p.yaw)) * 2.0, 1); herd.tame(beast, p.peer); mine[p.peer] = beast
## One beast each: who has one under the new name already keeps that one. Who gave a beast its name is only told, and stays.
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	if Part.pass_on(tame, from, to): _found.erase(to); Part.pass_on(_found, from, to)
	Part.pass_on(_shuns, from, to, func(a, _b): return a)
func left(p: Sim.P) -> void:
	if p.out: _shuns[p.name] = true; if _shuns.size() > SimRoster.FOLK: _shuns.erase(_shuns.keys()[0])
	if p.fair: _shuns.erase(p.name)
	_drop(p); if mine.has(p.peer): herd.remove(mine[p.peer])
	_forget(p)
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["name_ask", "name_give", "name_drop", "name_set", "tame", "send_off", "scout", "shoo"]: return false
	open(); var x: Variant = a[0] if a else null; var text: bool = a.size() > 1 and x is String and a[1] is String
	match act:
		"name_give": if text and not s.parts.games.plays(p): _give(p, x, a[1])
		"name_set": if text: _rename(p, x, a[1])
		"name_drop": if x is String and asks.has(x) and asks[x][0] == p.peer: asks.erase(x)
		"send_off": if mine.has(p.peer): herd.tame(mine[p.peer], 0); _forget(p); tame.erase(p.name); _found.erase(p.name)
		_ when not afoot(p): pass
		"name_ask": if x is int: _ask(p, x)
		"tame": if x is int: _tame(p, x)
		"scout": _scout(p)
		"shoo": herd.scare(p.p2(), F.blow)
	return true

# ---------------------------------------------------------------- they live
func tick(dt: float) -> void:
	open(); _ashore(); if _called: _gathered(dt)
	for k in asks.keys(): asks[k][1] -= dt; if asks[k][1] <= 0.001 or s.parts.games.plays(s.players[asks[k][0]]): asks.erase(k)
	_due += dt; if _due > 0.199: herd.alarm(not s.raid.is_empty()); herd.hold(_waiting()); herd.cars(_cars()); herd.step(_due, s.clock, s.fac.nat, _shut(), _folk(), _scares()); _due = 0.0
	for peer: int in mine:
		var p: Sim.P = s.players[peer]; var beast: int = mine[peer]
		match tame[p.name]:
			"lamb": _mend(p, beast, dt)
			"fox": _search(p, beast, dt)
			"raven": _cry(p, beast)
## Whether a beast that wants a name may come to them now: on their feet, on nobody's shoulder, and with nothing else going on that they should look at.
func _meets(p: Sim.P) -> bool:
	if given or not afoot(p) or p.on != 0 or p.inside or not (p.fair or p.out) or not s.raid.is_empty() or s.parts.sabbath.phase == "ask" or s.ending(): return false   # neither: still loading
	return s.parts.plagues.now.is_empty()
func _folk() -> PackedFloat32Array:
	var r := PackedFloat32Array(); for p: Sim.P in s.players.values(): r.append_array([p.peer, p.pos.x, p.pos.z, 2.0 if _meets(p) else float(afoot(p))])
	return r
## Wild ones that have a name wait while somebody kneels beside them with the price in the pack. Told by the same reach as `_tame`.
func _waiting() -> PackedInt32Array:
	var r := PackedInt32Array()
	for p: Sim.P in s.players.values():
		if p.anim & 31 != KNEEL or mine.has(p.peer) or p.pack.get("raw_spice", 0) < H.price or not afoot(p): continue
		for beast in herd.near(p.p2(), H.tame + FAR): var q := herd.row(beast); if q[5] == 0.0 and given.has(KINDS[int(q[0])]): r.append(beast)
	return r
## Every car of the chariots that run, see `NativeHerd.cars`. One in the air passes over them.
func _cars() -> PackedFloat32Array:
	var r := PackedFloat32Array(); for c in s.parts.chariots.list:
		var v: float = s.ents[c.id].hopper; if absf(v) < 0.5: continue
		for i in c.carts + 1: if s.fac.rails.height(c.id, i) <= 0.0: var q: Vector3 = s.fac.rails.car(c.id, i); r.append_array([q.x, q.y, -sin(q.z) * v, -cos(q.z) * v])
	return r
func _scares() -> PackedFloat32Array:
	var r := PackedFloat32Array(); var g: Dictionary = s.parts.plagues.now; if g and g.on and g.kind == "locusts": r.append_array([g.cloud.at.x, g.cloud.at.y, Data.PLAGUE.locusts.wide])
	for p: Sim.P in s.players.values(): if p.run and p.moving and afoot(p): r.append_array([p.pos.x, p.pos.z, -F.run])
	for e: Sim.Ent in s.ents.values():
		var half: float = Data.GIANTS[e.sub].half.y if Data.GIANTS.has(e.sub) else (Data.FRUIT.hulls[e.kind].y if e.kind in ["harvester", "wreck"] else 0.0); if half > 0.0 and e.lift <= 0.0: r.append_array([e.pos.x, e.pos.y, half + (F.wheels if e.driver or e.dig else F.hull)]); continue   # from its middle: a Behemoth is 77 m long
		var far: float = F.worm if e.kind == "worm" and not e.sub in Data.LENT and not Brood.ours(e.sub) else (F.raider if e.kind == "enemy" and e.sub != "works" else (F.wheels if e.driver or e.dig else 0.0)); if far > 0.0: r.append_array([e.pos.x, e.pos.y, far])
	return r
## Every tile with a mosaic floor, gathered again when a piece of a room came or went.
func _shut() -> PackedInt32Array:
	var now := [s.fac.next_id, s.fac.shell.size()]; if now == _shell: return _rooms
	_shell = now; _rooms = PackedInt32Array(); for k: Vector3i in s.fac.shell: if k.z == 0: _rooms.append(k.x); _rooms.append(k.y)
	return _rooms

# ---------------------------------------------------------------- what each is good for
func second() -> void:
	open(); if shy: for eid in shy.keys(): if not s.ents.has(eid): shy.erase(eid)
	for k in _cried.keys(): if not s.ents.has(k[1]): _cried.erase(k)
	var night := (s.clock > H.night.x or s.clock < H.night.y) and s.raid.is_empty(); for peer: int in mine: _rest(s.players[peer], mine[peer], night)
	_prick()
## By the bed of its person for the night, as long as they are not far from it and there is no raid. Asked again each second: there may be another bed,
## or something built beside it.
func _rest(p: Sim.P, beast: int, night: bool) -> void:
	var b: Factory.B = s.fac.all.get(s.beds.get(p.name, 0)); var there := night and afoot(p) and b != null and b.kind == "bed" and b.center().distance_to(p.p2()) < G.bed
	if not there: if _abed.erase(p.peer): herd.bed(beast, Vector2.INF)
	if not there: return
	var at := b.center(); for d: Vector2i in Factory.DIRS: var t := b.pos + d; if s.fac.at(t) == null and s.fac.edge(b.pos, t) == null: at += Vector2(d) * 1.4; break
	if _abed.get(p.peer) != at: _abed[p.peer] = at; herd.bed(beast, at)
func pack_room(p: Sim.P) -> int: return G.ass if helper(p, "ass") else 0
func _mend(p: Sim.P, beast: int, dt: float) -> void:
	if p.moving or p.hp >= Data.PLAYER_HP or not afoot(p) or _at(beast).distance_to(p.p2()) > G.lamb.near: return
	p.hp = minf(Data.PLAYER_HP, p.hp + G.lamb.mend * dt)
## The dove flies to the richest manna near its person.
func _scout(p: Sim.P) -> void:
	var beast := helper(p, "dove"); if beast == 0 or s.time - _looked.get(p.peer, -1e9) < G.dove.every: return
	_looked[p.peer] = s.time; var at := s.spice.nat.richest(p.p2(), G.dove.reach); if at.is_finite(): herd.errand(beast, at, G.dove.stay)
	s.emit.call("scouted", [at], p.peer)
## On open land the fox searches, but not on the day of rest. It runs ahead shortly before the time is over, and is back with what it has found when it is. With no room
## in the pack it waits.
func _search(p: Sim.P, beast: int, dt: float) -> void:
	if not afoot(p): _sent.erase(p.peer); return   # the fox has given it up, too
	if s.resting() or p.inside or p.p2().distance_to(s.home()) <= Data.PLATEAU_R: return
	var t: float = minf(_found.get(p.name, 0.0) + dt, G.fox.every); _found[p.name] = t
	if t >= G.fox.every - G.fox.away and not _sent.has(p.peer): _sent[p.peer] = true; herd.errand(beast, p.p2() + Vector2(-sin(p.yaw), -cos(p.yaw)) * G.fox.ahead, G.fox.stay)
	var room := s.pack_max(p) - p.load(); if t < G.fox.every - 0.001 or room <= 0: return
	_found[p.name] = 0.0; _sent.erase(p.peer); var item: String = ["ore_fe", "ore_cu"][_rng.randi() % 2]; var n: int = G.fox.ore; if s.level >= G.fox.rank and _rng.randf() < G.fox.luck: item = "gear"; n = G.fox.gear
	n = mini(n, room); p.pack[item] = p.pack.get(item, 0) + n; s.toast("%s brought %d %s" % [_own("fox"), n, Data.ITEMS[item].name.to_lower()], "good", p.peer)
## Not of the kinds "worm" and "raid": the hud makes a headline of those and cuts them up, and names may hold anything.
## A serpent comes up in 8 seconds. One that a lure has called never does, it rushes past.
func _cry(p: Sim.P, beast: int) -> void:
	if _below(p): return
	for e: Sim.Ent in s.ents.values():
		if e.kind != "worm" or e.state != "approach" or e.home != 0 or _cried.has([p.peer, e.id]) or p.dead > 0.0 or e.target.distance_to(p.p2()) > G.raven.near: continue
		var d := e.pos.distance_to(e.target); if maxf(0.0, d - 60.0) / 15.0 + (minf(d, 60.0) - 5.0) / 20.0 > G.raven.before: continue
		_cried[[p.peer, e.id]] = true; s.toast("%s cries out. A serpent is under you" % _own("raven"), "bad", p.peer); s.fx("raven", s.terrain.at(_at(beast)))
## The hare hears a raid before its horn is blown: `Wrath` leaves it the time. An ambush has no horn, but the hare hears it all the same, see `Raids.unheard`.
## While none can come it hears nothing, and tells anew what is left of the time after that.
func _prick() -> void:
	var t: float = s.parts.raids.unheard(); if t > G.hare: _heard.clear(); return
	for peer: int in mine: var p: Sim.P = s.players[peer]; if helper(p, "hare") and not _heard.has(peer) and not _below(p): _heard[peer] = true; s.toast("%s pricks up its ears. Raid in %d s" % [_own("hare"), ceili(t)], "bad", peer)
## Whom raiders flinch at, [x, z, reach] each: those on foot with their lion beside them. native/src/foes.rs asks it where a blow begins.
func lions() -> PackedVector3Array:
	var r := PackedVector3Array()
	for peer: int in mine: var p: Sim.P = s.players[peer]; var beast := helper(p, "lion"); if beast and afoot(p) and _at(beast).distance_to(p.p2()) <= G.lion.near: r.append(Vector3(p.pos.x, p.pos.z, G.lion.reach))
	return r
## This one has lost its first blow to a lion, and loses no other.
func flinched(e: Sim.Ent) -> void:
	shy[e.id] = true
	for peer: int in mine:
		var p: Sim.P = s.players[peer]; var beast := helper(p, "lion"); if beast == 0 or p.p2().distance_to(e.pos) > G.lion.reach + 1.0 or s.time - _roared.get(peer, -1e9) < G.lion.every: continue
		_roared[peer] = s.time; s.fx("lion", s.terrain.at(_at(beast))); return

# ---------------------------------------------------------------- told and kept
func swift(p: Sim.P) -> PackedByteArray: return herd.rows(p.p2(), H.hear) if herd else PackedByteArray()
func state() -> Dictionary:
	var l := {}; for peer: int in mine: l[peer] = [mine[peer], tame[s.players[peer].name]]
	return {tame = l} if l else {}
func hello(_p: Sim.P) -> Dictionary:
	var d := state(); if given: d.names = given.duplicate(true)   # the host's own client writes a new name in at once
	return d
## Who wants no part in pranks does not over there either, and may come later.
func follow(old: Part) -> void: for n: String in old.keep().get("shuns", []): _shuns[n] = true
func keep() -> Dictionary:
	var no := _shuns.duplicate(); for p: Sim.P in s.players.values(): if p.fair: no.erase(p.name)
	for p: Sim.P in s.players.values(): if p.out: no[p.name] = true
	return {names = given.duplicate(true), tame = tame.duplicate(), fox = _found.duplicate(), shuns = no.keys(), come = _come.duplicate()} if given or tame or no else {}
func take(d: Dictionary) -> void:
	for beast: int in _called: herd.remove(beast)
	_called = {}; given = {}; tame = {}; _found = {}; asks = {}; _shuns = {}; _come = d.come.filter(func(k): return k in KINDS) if d.get("come") is Array else []
	if d.get("shuns") is Array: for n in d.shuns.slice(-SimRoster.FOLK): if n is String and n != "" and n.length() <= 64: _shuns[n] = true
	if d.get("names") is Dictionary: for k in d.names:
		var v: Variant = d.names[k]; if not str(k) in KINDS or not v is Array or v.size() != 3 or not v[0] is String or not v[1] is String or not v[2] is int: continue
		var n := clean(v[0]); if _enough(n) and not given.values().any(func(q): return q[0].to_lower() == n.to_lower()): given[str(k)] = [n, v[1], v[2]]
	if d.get("tame") is Dictionary: for k in d.tame: if tame.size() < SimRoster.FOLK and d.tame[k] is String and d.tame[k] in KINDS: tame[str(k)] = d.tame[k]
	if d.get("fox") is Dictionary: for k in d.fox: if tame.get(str(k)) == "fox" and d.fox[k] is float and is_finite(d.fox[k]): _found[str(k)] = clampf(d.fox[k], 0.0, G.fox.every)
