class_name Dev extends Part
## The host's side of the console: who may do what, and what cheats do to the shared world. A client asks with `dev`, or with `rcon` if it is
## not the host and knows the word. With `dev_did` it says that a cheat of its own has had an effect. The console of a server calls `act` itself. Clients make their commands, help and completion from `CMDS` and `vars`.

const D := Data.DEV; const C := Cvars.CHEAT | Cvars.SERVER; const A := Cvars.ADMIN | Cvars.SERVER; const N := Cvars.NOTIFY; const S := Cvars.SERVER
## name -> [help, flags, for each argument the list that `choices` knows or "", how it is used]. What it does is in the function `_do_` and its name.
const CMDS := {
	god = ["Toggle. Nothing hurts you.", C, ["player"], ""], buddha = ["Toggle. You are hurt, but never fall.", C, ["player"], ""], notarget = ["Toggle. Raiders and serpents do not notice you.", C, ["player"], ""],
	kill = ["You fall.", S, ["player"], ""], hurtme = ["Hurts you.", C, ["", "player"], "<health>"], sethealth = ["Sets your health.", C, ["", "player"], "<health>"],
	give = ["Puts goods into your pack.", C, ["item", "", "player"], "<item> [number]"], gear = ["Gives you what is made at a carpenter's shop.", C, ["gear", "player"], "<gear | all>"], arm = ["Gives you a weapon at a tier, 1 to 5.", C, ["weapon", "", "player"], "<weapon | all> [tier]"], imbue = ["Gives you an imbuement.", C, ["imbue", "player"], "<imbuement | all>"], impulse = ["101: all gear and health.", C, ["", "player"], "<number>"],
	talents = ["Gives talents to the crew, or takes them if below zero.", C, [""], "<number>"], stock = ["Puts goods into the stores.", C, ["item", ""], "<item | all> [number]"], research = ["Learns without talents or materials.", C, ["tech"], "<technology | all>"],
	rank = ["Raises the crew to a rank.", C, [""], "<number>"], charter = ["Signs the charter of a field for nothing.", C, ["field"], "<field | all>"], objective = ["Goes to a step of the guide.", C, [""], "<number | next>"], time = ["The hour of the day, 0 to 24.", C, [""], "<hour>"],
	season = ["Moves on to the first day of the next such season.", C, ["season"], "<spring | summer | autumn | winter>"],
	storm = ["Begins or ends a whirlwind.", C, [""], "[0 | 1]"], raid = ["Sends raiders, or ends the raid.", C, ["house", ""], "[house | end] [size]"], relation = ["What a house thinks of the crew, -100 to 100.", C, ["house", ""], "<house | all> <number>"], demand = ["A house asks something of the crew now.", C, ["house"], "[house]"], feud = ["A house claims a field of another now.", C, ["house", "house"], "[attacker] [defender]"], envoy = ["Envoys come to the end of their jobs now, and none is caught.", C, [""], ""], fealty = ["A house swears to the crew now.", C, ["house"], "<house>"], loyalty = ["The loyalty of a house that is sworn to you, 0 to 100.", C, ["house", ""], "<house> <number>"], council = ["The houses meet in council now.", C, ["rule", "rule"], "[rule] [rule]"], plague = ["Brings a plague, or ends it.", C, ["plague"], "<plague | end>"], vision = ["A light with that vision stands before you, if there is something true to show.", C, ["vision"], "<vision>"], wonder = ["A wonder waits to be called, without an offering and once more today.", C, ["wonder"], "<wonder | all>"], sabbath = ["Begins or ends a day of rest.", C, [""], "[0 | 1]"],
	dream = ["You dream of years to come. Again: they come, and pass.", C, ["player"], ""],
	fruit = ["A gift of the forbidden fruit, without the curse.", C, ["gift"], "<gift | all>"], land_heal = ["All land lives.", C, [], ""], land_wither = ["All land withers.", C, [], ""], manna_regrow = ["Every field is full again.", C, [], ""],
	ent_create = ["Puts something where you look.", C, ["kind", ""], "<kind> [number]"], npc_create = ["Puts raiders, beasts or serpents where you look.", C, ["npc", ""], "<kind> [number]"],
	ent_remove = ["Removes what you look at, or the one with that number.", C, [""], "[number]"], ent_remove_all = ["Removes all of a kind.", C, ["thing"], "<kind>"],
	ent_fire = ["Tells something what to do. !picker is what you look at.", C, ["thing", "input", ""], "<kind | number | !picker> <input> [value]"], ent_teleport = ["Moves something to where you look.", C, [""], "<number>"],
	ent_info = ["What is known of the thing or building you look at.", C, [""], "[number]"], ent_list = ["Everything that moves, or all of a kind.", C, ["thing"], "[kind]"],
	build = ["Builds where you look, for nothing.", C, ["building", ""], "<building> [0 to 3 quarter turns]"], build_remove = ["Takes down the building you look at.", C, [""], "[number]"], build_repair = ["Mends the building you look at.", C, [""], "[number | all]"],
	build_raise = ["Makes the building you look at another tier, for nothing.", C, ["", ""], "<tier> [number]"],
	status = ["The world and who is in it.", S, [], ""], users = ["Names and numbers of the players.", S, [], ""], kick = ["Sends a player away.", A, ["player", ""], "<name | #number> [reason]"], say = ["Says something to everybody.", S, [""], "<text>"], save = ["Saves the world.", A, [], ""],
	rcon = ["Runs a command on the host, for whoever knows the word.", S, [""], "<command>"]}
## name -> [default, help, flags, lowest, highest]. NAN: it is a text.
const VARS := {
	sv_cheats = ["0", "Allow cheats on server.", A | N, 0.0, 1.0], host_timescale = ["1", "How fast time goes by.", C | N, D.slow, D.quick], sv_freebuild = ["0", "Building, making and research cost nothing.", C | N, 0.0, 1.0],
	ai_disabled = ["0", "Raiders, serpents and giants stand still.", C | N, 0.0, 1.0], sv_password = ["", "Password for friends who join.", A | N | Cvars.PROTECTED, NAN, NAN], hostname = ["", "Name of this world for others.", A, NAN, NAN]}
const RULE := {blades = "Friends may duel.", pranks = "Players may carry, throw and sell each other.", plagues = "Plagues may come.", fruit_free = "Anyone may eat of the forbidden fruit, not only the host."}
const MOD := {machines = "Speed of machines.", streams = "0: streams, machines and power stand still.", digging = "Speed of harvesters, giants and spires.", harvesters = "Speed of harvesters and giants. 0: they fill no more.", strike = "Strength of eyes, bows and watchmen.",
	sight = "How far watching eyes see.", market = "Goods the market takes before prices fall.", pace = "Speed of walking and running.", run = "0: nobody runs.", stores = "Room in the stores.", regrow = "Speed at which manna returns.", research = "Talents a technology costs.",
	serpent_ears = "How soon noise calls serpents.", serpents = "0: noise calls no serpents.", raids = "How fast the houses grow angry, and how soon they come again. 0: no raid and no party comes.", contracts = "Speed of the clocks of contracts.", heal = "Speed at which wounds heal.", wane = "Speed at which curses pass. 0: they rest.",
	sun = "Light for sunflowers.", halo = "0: no halo works.", flight = "0: nobody flies.", build_cost = "Materials for building. Never below the usual price.", land_heal = "Speed at which withered land heals.", dry_gift = "What withered land gives machines.",
	day = "Length of the day. Nights stay.", storm = "Speed of the clock to the next whirlwind.", price = "What the market pays.", scales = "What the market pays for serpent scales.", draw = "Power that everything needs."}
const LEAST := {market = 0.01, day = 0.1}   ## the world divides by these
const TOLD := "Server cvar '%s' changed to %s"
static func vars() -> Dictionary:
	var r := VARS.duplicate()
	for k: String in Data.RULES: r["sv_" + k] = ["1", RULE.get(k, ""), A | N, 0.0, 1.0]
	for k: String in Data.MODS: r["sv_mod_" + k] = ["1", MOD.get(k, ""), C | N, LEAST.get(k, 0.0), 1.0 if k == "streams" else D.mod]
	return r

# ---------------------------------------------------------------- names
## What can be put into the world: id in the code -> {name, kind, sub}. npc: only what has a will of its own.
static func _kinds(npc := false) -> Dictionary:
	var r := {}
	if not npc:
		r = {harvester = {name = "Harvester", kind = "harvester", sub = ""}, thopter = {name = "Wheel of eyes", kind = "thopter", sub = ""}, airlifter = {name = "Cherub", kind = "airlifter", sub = ""}, boat = {name = Data.BOAT.name, kind = "boat", sub = ""}}
		for k: String in Data.BIRDS: r[_bird(k)] = {name = Data.BIRDS[k].name, kind = k, sub = ""}
		for k: String in Data.GIANTS: r[k] = {name = Data.GIANTS[k].name, kind = "harvester", sub = k}
	r.worm = {name = "Serpent", kind = "worm", sub = ""}; r.old = {name = "Old serpent", kind = "worm", sub = "old"}
	for k: String in Data.ENEMIES: if not Data.ENEMIES[k].get("captain", false): r[k] = {name = Data.ENEMIES[k].name, kind = "enemy", sub = k}
	for k: String in Data.BEASTS: r[k] = {name = k.capitalize(), kind = "beast", sub = k}
	return r
static func _bird(kind: String) -> String: return Cvars.slug(Data.BIRDS[kind].name)   # there is a dove among the beasts as well
## And what can only be found, told what to do or removed.
static func _things() -> Dictionary:
	return _kinds().merged({guard = {name = "Watchman", kind = "guard", sub = ""}, wreck = {name = "Lost harvester", kind = "wreck", sub = ""}, chariot = {name = "Chariot", kind = "chariot", sub = ""}, ark = {name = "Gopher ark", kind = "ark", sub = ""}})
static func _rows(l: Array) -> Dictionary:
	var r := {}; for i in l.size(): r[str(i)] = l[i]
	return r
const INPUTS := {kill = "kill", sethealth = "sethealth", hurt = "hurt", start = "start", stop = "stop"}
static func table(list: String) -> Dictionary:
	match list:
		"item": return Data.ITEMS
		"building": var r := Data.BUILDINGS.duplicate(); r.erase("hub"); r.erase("hatch"); return r
		"tech": return Data.TECHS
		"gear": return Data.GEAR
		"weapon": return Data.WEAPONS
		"imbue": return Data.IMBUE
		"gift": return Data.FRUIT.gifts
		"plague": return Data.PLAGUE.names
		"rule": return Data.COUNCIL.decrees
		"wonder": return Data.WONDERS
		"vision": return VISION
		"kind": return _kinds()
		"npc": return _kinds(true)
		"thing": return _things()
		"house": return _rows(Data.HOUSES)
		"field": return _rows(Data.ERGS)
		"season": return Data.SEASONS.rows
		"input": return INPUTS
	return {}
## As they are typed and completed. "player" is not here: a client knows who is there.
static func choices(list: String) -> Array: return table(list).values().map(func(d): return Cvars.slug(d.name if d is Dictionary else d))

## Which one a word means, or "". The name on screen counts before an id: some ids are the name of something else.
static func pick(of: Dictionary, word: String) -> String:
	var w := Cvars.slug(word); if w != "": for k in of: if Cvars.slug(of[k].name if of[k] is Dictionary else of[k]) == w: return str(k)
	return Cvars.pick(of, word)

# ---------------------------------------------------------------- who asks
class Ask:
	var p: Sim.P; var admin := false; var w := PackedStringArray(); var at := Vector2.ZERO; var ent := 0; var building := 0   ## p: null for the console of a server
	func word(i: int) -> String: return w[i] if i < w.size() else ""
var cheated := false                   ## a cheat has had an effect here. For good
var busy := false                      ## a cheat is at work: what it fells, builds or ends earns no deed, though `cheated` is only said once it is done
var c := Cvars.new()                   ## what the variables are. Rules and the password live elsewhere, see `value`
var god := {}; var buddha := {}; var unseen := {}   ## peers
var still := false                     ## `ai_disabled`, asked all the time
var say := Callable()                  ## (text, kind): what the console of a server prints
var rcon := ""                         ## the word for it. "": there is none
var now: Callable = Time.get_ticks_msec
var _free := false; var _by := {}; var _said := false   ## `sv_freebuild`. What `mod` answers. Told already what cheating costs
var _salts := {}; var _wrong := {}    ## peer -> bytes for one try. Id and address of a machine -> [wrong words, when the last]

func _init() -> void:
	var l := vars(); for k: String in l: var v: Array = l[k]; c.add_var(k, v[0], v[1], v[2], {low = v[3], high = v[4]})
func cheats() -> bool: return c.on("sv_cheats")
## Nobody pays for anything. In the flood they do: what goes aboard is taken out of the stores, and would be there twice.
func gratis() -> bool: return _free and not s.ending()
func mod(key: String) -> float: return _by.get(key, 1.0)
static func _rule(name: String) -> String: var k := name.trim_prefix("sv_"); return k if Data.RULES.has(k) and k != name else ""
func value(name: String) -> String:
	if _rule(name) != "": return str(int(s.rules[_rule(name)]))
	if name == "sv_password": return "set" if s.desk.is_valid() and s.desk.call("locked", null) else ""
	return c.text(name)
func request(p: Sim.P, act_: String, a: Array) -> bool:
	match act_:
		"dev":
			var x: Variant = a[1] if a.size() > 1 else []; if x is PackedStringArray: x = Array(x)
			if a and (a[0] is String or a[0] is StringName) and x is Array: act(p, p.peer == 1 and not s.dedicated, a[0], x, a[2] if a.size() > 2 and a[2] is Dictionary else {})
		"dev_did": if cheats(): cheated = true   # a cheat of their own machine, which the host never sees: noclip, setpos
		"rcon_ask": _salt(p)
		"rcon": _rcon(p, a)
		_: return false
	return true
## `admin`: the host, the console of a server, or whoever knew the word. `ctx`: {at, ent, building, yaw} of whoever looks.
func act(p: Sim.P, admin: bool, name: String, args: Array, ctx := {}) -> void:
	name = name.left(64).to_lower(); var q := Ask.new(); q.p = p; q.admin = admin
	for x: Variant in args.slice(0, D.words):
		if not (x is String or x is StringName or x is int or x is float or x is bool): _no(q, "Only words and numbers"); return
		q.w.append((str(int(x)) if x is bool else str(x).left(D.letters)).replace("\n", " ").replace("\r", " ").strip_edges())
	var cmd := CMDS.has(name); if not cmd and not c.vars.has(name): _no(q, "Unknown command: %s" % name); return
	if not cmd and q.w.is_empty(): _describe(q, name); return
	var flags: int = CMDS[name][1] if cmd else c.vars[name].flags
	if flags & Cvars.CHEAT and not cheats(): _no(q, "Can't use cheat %s %s in multiplayer, unless the server has sv_cheats set to 1." % ["command" if cmd else "cvar", name]); return
	if flags & Cvars.ADMIN and not admin: _no(q, "Only the host can use %s." % name if cmd else "Can't change replicated ConVar %s from console of client, only server operator can change its value" % name); return
	_look(q, ctx); if cmd: var was := busy; busy = busy or flags & Cvars.CHEAT != 0; call("_do_" + name, q); busy = was; return
	_change(q, name, " ".join(q.w))
func _look(q: Ask, ctx: Dictionary) -> void:
	q.at = q.p.p2() - Vector2(sin(q.p.yaw), cos(q.p.yaw)) * 8.0 if q.p else s.home() + Vector2(0, 30)
	var v: Variant = ctx.get("at"); if v is Vector3 and v.is_finite(): q.at = Vector2(v.x, v.z)
	q.at = q.at.limit_length(900.0) if q.at.is_finite() else Vector2.ZERO
	if ctx.get("ent") is int: q.ent = ctx.ent
	if ctx.get("building") is int: q.building = ctx.building
func _tell(q: Ask, text: String, kind := "") -> void:
	if q.p: s.emit.call("dev", [kind, text], q.p.peer)
	elif say.is_valid(): say.call(text, kind)
func _no(q: Ask, text: String) -> void: _tell(q, text, "bad")
func _did(q: Ask, text := "") -> void:
	cheated = true; if text != "": _tell(q, text)
func _usage(q: Ask, name: String) -> void: _no(q, ("Usage:  %s %s" % [name, CMDS[name][3]]).strip_edges())
## A number between the two, `none` for no word, NAN for one that is no number.
static func _num(t: String, low: float, high: float, none := NAN) -> float:
	if t == "": return none
	return clampf(t.to_float(), low, high) if t.is_valid_float() and not is_nan(t.to_float()) else NAN
static func _id(t: String) -> int: t = t.trim_prefix("#"); return t.to_int() if t.length() < 12 and t.is_valid_int() else 0
## Who of the crew that is: a name, or # and their number. The number first: somebody may call themselves "#7".
func _named(t: String) -> Sim.P:
	if not t.begins_with("#"): for p: Sim.P in s.players.values(): if p.name.to_lower() == t.to_lower(): return p
	return s.players.get(_id(t))
## Whom it is about: themselves, or whom the host names behind it. Null: that cannot be, and it is said.
func _who(q: Ask, i: int, fallen := false) -> Sim.P:
	var p := q.p
	if q.word(i) != "":
		if not q.admin: _no(q, "Only the host can do that to others"); return null
		p = _named(q.word(i)); if p == null: _no(q, "No player %s here" % q.word(i)); return null
	if p == null: _no(q, "Which player?"); return null
	if p.dead > 0.0 and not fallen: _no(q, "%s has fallen" % p.name); return null
	return p

# ---------------------------------------------------------------- variables
func _describe(q: Ask, name: String) -> void:
	var l := []; c.vars[name].value = value(name); c.out = func(t: String, _k := ""): l.append(t)
	c.describe(name); c.out = func(_t: String, _k := ""): pass
	for t: String in l: _tell(q, t)
func _change(q: Ask, name: String, to: String) -> void:
	var v: Cvars.Var = c.vars[name]; to = Cvars._fit(v, to); if v.high == 1.0: to = str(int(to != "0"))
	if name == "sv_password":
		if not s.desk.is_valid(): _no(q, "No others can join here"); return
		s.desk.call("lock", to); _tell(q, TOLD % [name, "***PROTECTED***"]); return
	if name == "hostname": to = to.left(D.name).strip_edges()
	if to == value(name): return
	var r := _rule(name)
	if r != "": s.rules[r] = to == "1"; s.toast(Data.RULE_SAID[r][int(to == "1")]); s._end_pranks()
	else: v.value = to; _apply(name)
	if v.flags & Cvars.CHEAT and to != v.def: cheated = true
	if q.p == null or s.dedicated: _tell(Ask.new(), TOLD % [name, to])   # clients see it in the state and say so themselves
	if name == "sv_cheats": _cheats(to == "1")
	elif name == "hostname" and s.desk.is_valid(): s.desk.call("name", to)
func _apply(name: String) -> void:
	still = c.on("ai_disabled"); _free = c.on("sv_freebuild"); if not name.begins_with("sv_mod_"): return
	var k := name.trim_prefix("sv_mod_"); _by.erase(k); if c.num(name) != 1.0: _by[k] = c.num(name)
	s.mods_changed()
func _cheats(on: bool) -> void:
	if on:
		if not cheated and not _said: _said = true; s.toast("Cheats on. Using one ends this world's deeds", "bad")
		return
	for k: String in c.vars: var v: Cvars.Var = c.vars[k]; if v.flags & Cvars.CHEAT and v.value != v.def: v.value = v.def; _apply(k)
	god.clear(); buddha.clear(); unseen.clear(); s.emit.call("dev_do", ["cheats", false], 0)

# ---------------------------------------------------------------- of a player
func _toggle(q: Ask, of: Dictionary, name: String) -> void:
	var p := _who(q, 0, true); if p == null: return
	if not of.erase(p.peer): of[p.peer] = true
	_did(q, "%s %s" % [name, "ON" if of.has(p.peer) else "OFF"])
func _do_god(q: Ask) -> void: _toggle(q, god, "godmode")
func _do_buddha(q: Ask) -> void: _toggle(q, buddha, "buddha")
func _do_notarget(q: Ask) -> void: _toggle(q, unseen, "notarget")
## In a belly, aboard the ark and in a game nothing may reach them.
func _reach(q: Ask, p: Sim.P) -> bool:
	if s._safe(p) or s.parts.games.plays(p): _no(q, "Nothing can hurt %s just now" % p.name); return false
	return true
func _do_kill(q: Ask) -> void: var p := _who(q, 0); if p and _reach(q, p): s.kill_player(p)
func _do_hurtme(q: Ask) -> void:
	var n := _num(q.word(0), 0.0, 400.0); if is_nan(n): _usage(q, "hurtme"); return
	var p := _who(q, 1); if p and _reach(q, p): s.take_hit(p, n, p.p2(), true, ""); _did(q)
func _do_sethealth(q: Ask) -> void:
	var n := _num(q.word(0), 1.0, Data.PLAYER_HP); if is_nan(n): _usage(q, "sethealth"); return
	var p := _who(q, 1); if p: p.hp = n; _did(q)
func _do_give(q: Ask) -> void:
	var k := pick(Data.ITEMS, q.word(0)); var n := _num(q.word(1), 1.0, D.goods, 1.0); if k == "" or is_nan(n): _usage(q, "give"); return
	var p := _who(q, 2); if p == null: return
	var m := mini(int(n), s.pack_max(p) - p.load()); if m < 1: _no(q, "The pack is full"); return
	p.pack[k] = p.pack.get(k, 0) + m; s.parts.multitude.took(p, k, m); _did(q, "%d %s" % [m, Data.ITEMS[k].name.to_lower()])
func _equip(p: Sim.P, l: Array) -> void:
	for k in l: if not s.has_gear(p, str(k)): s.gear.get_or_add(p.name, []).append(str(k)); s.fx("gear", p.pos, str(k))
func _do_gear(q: Ask) -> void:
	var k := pick(Data.GEAR, q.word(0)); if k == "" and q.word(0) != "all": _usage(q, "gear"); return
	var p := _who(q, 1); if p == null: return
	_equip(p, [k] if k != "" else Data.GEAR.keys()); if k == "": _arm_all(p, 5)
	_did(q)
func _arm_all(p: Sim.P, t: int) -> void:
	for w: String in Data.WEAPONS: s.parts.arms.equip(p, w, t)
	for i: String in Data.IMBUE: s.parts.arms.gift(p, i)
func _do_arm(q: Ask) -> void:
	var w := pick(Data.WEAPONS, q.word(0)); var t := _num(q.word(1), 1.0, 5.0, 1.0); if w == "" and q.word(0) != "all" or is_nan(t): _usage(q, "arm"); return
	var p := _who(q, 2); if p == null: return
	for k: String in [w] if w != "" else Data.WEAPONS.keys(): s.parts.arms.equip(p, k, int(t))
	_did(q)
func _do_imbue(q: Ask) -> void:
	var k := pick(Data.IMBUE, q.word(0)); if k == "" and q.word(0) != "all": _usage(q, "imbue"); return
	var p := _who(q, 1); if p == null: return
	for i: String in [k] if k != "" else Data.IMBUE.keys(): s.parts.arms.gift(p, i)
	_did(q)
func _do_impulse(q: Ask) -> void:
	if q.word(0) == "": _usage(q, "impulse"); return
	if q.word(0) != "101": _no(q, "Nothing answers impulse %s" % q.word(0).left(20)); return
	var p := _who(q, 1); if p == null: return
	_equip(p, Data.GEAR.keys()); _arm_all(p, 5); p.hp = Data.PLAYER_HP; _did(q)

# ---------------------------------------------------------------- of the world
func _do_talents(q: Ask) -> void:
	var n := _num(q.word(0), -D.talents, D.talents); if is_nan(n): _usage(q, "talents"); return
	s.credits = clampf(s.credits + n, 0.0, maxf(s.credits, D.talents)); _did(q, "%s talents" % Data.fmt(s.credits))
func _do_stock(q: Ask) -> void:
	var k := pick(Data.ITEMS, q.word(0)); var n := _num(q.word(1), 1.0, D.goods, 100.0); if k == "" and q.word(0) != "all" or is_nan(n): _usage(q, "stock"); return
	for i in [k] if k != "" else Data.ITEMS.keys(): var had: int = s.storage.get(i, 0); s.storage[i] = maxi(had, mini(had + int(n), D.goods))
	_did(q, "%s %s" % [Data.fmt(s.storage[k]), Data.ITEMS[k].name.to_lower()] if k != "" else "")
func _do_research(q: Ask) -> void:
	var k := pick(Data.TECHS, q.word(0)); if k == "" and q.word(0) != "all": _usage(q, "research"); return
	var l := ([k] if k != "" else Data.TECHS.keys()).filter(func(t): return not s.techs.has(t)); if l.is_empty(): _no(q, "That is known already"); return
	for t in l: s.techs[t] = true; s._reached("tech", t)
	s.fx("research", Vector3.ZERO, str(l[0])); _did(q, Data.TECHS[k].name if k != "" else "%d technologies" % l.size())
func _do_rank(q: Ask) -> void:
	var n := _num(q.word(0), 0.0, Data.PROPHECIES.size() - 1.0); if is_nan(n): _usage(q, "rank"); return
	if int(n) <= s.level: _no(q, "The crew has rank %d already" % s.level); return
	if s.level < 15 and n >= 15.0 and s.calm(): _no(q, _calm()); return   # it brings a serpent
	while s.level < int(n): s.rank_up(s.level + 1 == int(n))
	_did(q)
func _do_charter(q: Ask) -> void:
	var k := pick(table("field"), q.word(0)); if k == "" and q.word(0) != "all": _usage(q, "charter"); return
	var l := (range(s.claims.size()) if k == "" else [int(k)]).filter(func(i): return not s.claims[i] and s.spice.bears(i)); if l.is_empty(): _no(q, "There is no charter to sign"); return
	for i: int in l: s.claims[i] = true; s.fx("charter", s.terrain.at(Data.erg_center(i)))
	s.spice.set_claims(s.claims); _did(q, "Charter signed: " + ", ".join(l.map(func(i): return Data.ERGS[i].name)))
func _do_objective(q: Ask) -> void:
	var most := Data.OBJECTIVES.size(); var n := minf(s.objective + 2, most + 1) if q.word(0) == "next" else _num(q.word(0), 1.0, most + 1.0); if is_nan(n): _usage(q, "objective"); return
	s.put_off = ""; s._step_to(int(n) - 1); _did(q, "Step %d of %d" % [int(n), most] if int(n) <= most else "The guide is done")
func _do_time(q: Ask) -> void:
	var n := _num(q.word(0), 0.0, 24.0); if is_nan(n): _usage(q, "time"); return
	s.clock = fmod(n / 24.0, 1.0); _did(q)
func _do_season(q: Ask) -> void:
	var k := pick(table("season"), q.word(0)); if k == "": _usage(q, "season"); return
	if s.promise().has("season"): _no(q, "It is always %s here" % s.promise().season); return
	var y: int = Data.SEASONS.days * Data.SEASONS.rows.size(); var first: int = Data.SEASONS.days * Data.SEASONS.rows.keys().find(k)
	s.days += posmod(first - s.days - 1, y) + 1; _did(q)
## Why nothing new may come upon the crew.
func _calm() -> String: return "Not in the flood" if s.ending() else "Not on the day of rest" if s.resting() else ""
func _do_storm(q: Ask) -> void:
	var on: bool = not s.storming if q.word(0) == "" else q.word(0) != "0"
	if on == s.storming: _no(q, "It storms already" if on else "There is no whirlwind"); return
	if on and s.calm(): _no(q, _calm()); return
	s.storming = on; s.storm_t = s.rng.randf_range(90.0, 170.0) if on else s.rng.randf_range(900.0, 1700.0); _did(q)
func _do_raid(q: Ask) -> void:
	if q.word(0) in ["end", "0"]:
		if s.raid.is_empty(): _no(q, "There is no raid"); return
		s._end_raid(false); _did(q); return
	var k := pick(table("house"), q.word(0)); var n := _num(q.word(1), D.small, D.large, 1.0); if k == "" and q.word(0) != "" or is_nan(n): _usage(q, "raid"); return
	if s.raid or s.calm(): _no(q, "A raid is under way" if s.raid else _calm()); return
	s.start_raid(int(k) if k != "" else -1, n); _did(q)
func _do_relation(q: Ask) -> void:
	var k := pick(table("house"), q.word(0)); var n := _num(q.word(1), -100.0, 100.0, NAN); if k == "" and q.word(0) != "all" or is_nan(n): _usage(q, "relation"); return
	for h in [int(k)] if k != "" else range(4): s.parts.wrath.move(h, n, "told")
	_did(q, ", ".join(range(4).map(func(h): return "%s %d" % [Data.HOUSES[h].name.trim_prefix("House of "), s.rep[h]])))
func _do_demand(q: Ask) -> void:
	var d: Demands = s.parts.demands; var k := pick(table("house"), q.word(0)); if k == "" and q.word(0) != "": _usage(q, "demand"); return
	var why := _calm()
	if why == "" and not d.matter.is_empty(): why = "A house waits for an answer already"
	if why == "" and not d.call_now(int(k) if k != "" else -1): why = "No house can ask anything now"
	if why != "": _no(q, why); return
	_did(q)
func _do_feud(q: Ask) -> void:
	var d: Feuds = s.parts.feuds; var a := pick(table("house"), q.word(0)); var b := pick(table("house"), q.word(1)); if a == "" and q.word(0) != "" or b == "" and q.word(1) != "": _usage(q, "feud"); return
	var why := _calm()
	if why == "" and not s.parts.demands.matter.is_empty(): why = "A house waits for an answer already"
	if why == "" and not d.fight.is_empty(): why = "Two houses fight already"
	if why == "" and not d.call_now(int(a) if a != "" else -1, int(b) if b != "" else -1): why = "No such claim can be made now"
	if why != "": _no(q, why); return
	_did(q)
func _do_envoy(q: Ask) -> void:
	var e: Envoys = s.parts.envoys
	if e.out.is_empty(): _no(q, "No envoy is away"); return
	for x: Dictionary in e.out.values(): x.left = minf(x.left, 1.0); x.caught = 0.0
	_did(q)
func _do_fealty(q: Ask) -> void:
	var f: Fealty = s.parts.fealty; var k := pick(table("house"), q.word(0)); if k == "": _usage(q, "fealty"); return
	var h := int(k); var why := _calm()
	if why == "" and f.sworn(h): why = "They are sworn to you already"
	if why == "" and f.oath.size() >= Data.FEALTY.most: why = "%d houses are sworn to you already" % Data.FEALTY.most
	if why == "" and s.parts.war.at_war(h): why = "You are at war with them"
	if why != "": _no(q, why); return
	f.swear(h, q.p.name if q.p else ""); _did(q)
func _do_loyalty(q: Ask) -> void:
	var f: Fealty = s.parts.fealty; var k := pick(table("house"), q.word(0)); var n := _num(q.word(1), 0.0, Data.FEALTY.loyalty, NAN); if k == "" or is_nan(n): _usage(q, "loyalty"); return
	if not f.sworn(int(k)): _no(q, "They are not sworn to you"); return
	f.fall(int(k), n - f.oath[int(k)].loyalty); _did(q)
func _do_council(q: Ask) -> void:
	var g: Council = s.parts.council; var a := pick(table("rule"), q.word(0)); var b := pick(table("rule"), q.word(1)); if a == "" and q.word(0) != "" or b == "" and q.word(1) != "": _usage(q, "council"); return
	var why := _calm()
	if why == "" and not g.open.is_empty(): why = "The houses sit in council already"
	if why == "" and not g.meet(a, b): why = "Those two cannot be put up together"
	if why != "": _no(q, why); return
	_did(q)
func _do_plague(q: Ask) -> void:
	var g: Plagues = s.parts.plagues
	if q.word(0) in ["end", "0"]:
		if g.now.is_empty(): _no(q, "There is no plague"); return
		g.finish(false); _did(q); return
	var k := pick(Data.PLAGUE.names, q.word(0)); if k == "": _usage(q, "plague"); return
	var why := _calm()   # the part itself would end it at once, or never have brought it
	if why == "": why = "sv_plagues is 0" if not s.rules.plagues else "Plagues come from rank %d on" % Data.PLAGUE.level if s.level < Data.PLAGUE.level else "A plague is here" if g.now else ""
	if why == "": why = "Not during a raid" if s.raid else "The crew is asked whether it rests" if s.parts.sabbath.phase != "" else "" if g._can(k) else "There is nothing here for it"
	if why != "": _no(q, why); return
	g.begin(k); _did(q)
const VISION := {bones = "Dry bones", wheels = "Wheels", statue = "Statue", writing = "Writing", ladder = "Ladder"}
func _do_vision(q: Ask) -> void:
	var k := pick(VISION, q.word(0)); if k == "": _usage(q, "vision"); return
	var why := _calm(); if why == "" and s.raid: why = "Not during a raid"
	if why == "": var d := q.at - q.p.p2() if q.p else Vector2.ZERO; why = s.parts.visions.force(k, q.p.p2() + (d.normalized() if d else Vector2(-sin(q.p.look), -cos(q.p.look))) * 14.0 if q.p else s.home() + Vector2(0, 40))
	if why != "": _no(q, why)
	else: _did(q)
func _do_wonder(q: Ask) -> void:
	var g: Wonders = s.parts.wonders; var k := pick(Data.WONDERS, q.word(0)); var l := Data.WONDERS.keys() if q.word(0) == "all" else [k]; if l == [""]: _usage(q, "wonder"); return
	for i: String in l: g.called.erase(i); g.ready[i] = true
	_did(q)
func _do_sabbath(q: Ask) -> void:
	var b: Sabbath = s.parts.sabbath; var on: bool = not s.resting() if q.word(0) == "" else q.word(0) not in ["0", "end"]
	if on == s.resting(): _no(q, "The crew rests already" if on else "Nobody rests"); return
	if not on: b._end(false); _did(q); return
	var why := "Not during a raid" if s.raid else "Not during a plague" if s.parts.plagues.now else _calm(); if why != "": _no(q, why); return
	b._take_back(Sabbath.KEY); b.begin(); _did(q)
## One after the other: the dream, the fat years, the lean ones, their end.
func _do_dream(q: Ask) -> void:
	var y: Years = s.parts.years; var why := _calm(); if why != "": _no(q, why); return
	if y.phase != "": y._next(); _did(q); return
	var p := _who(q, 0); if p == null: return
	if y.known().size() < Data.YEARS.goods: _no(q, "The crew has not made enough yet"); return
	y.dream(p); _did(q)
func _do_fruit(q: Ask) -> void:
	var k := pick(Data.FRUIT.gifts, q.word(0)); if k == "" and q.word(0) != "all": _usage(q, "fruit"); return
	var n := 0; for g in [k] if k != "" else Data.FRUIT.gifts.keys(): n += int(s.parts.fruit.give(str(g)))
	if n == 0: _no(q, "There is no more of it"); return
	_did(q, Data.FRUIT.gifts[k].name if k != "" else "%d gifts" % n)
func _land(q: Ask, v: float) -> void: var l: Land = s.parts.land; l._open(); l.nat.fix(v); l._spread(); _did(q)   # not `Land.fix`: it goes on living from there
func _do_land_heal(q: Ask) -> void: _land(q, 1.0)
func _do_land_wither(q: Ask) -> void: _land(q, 0.0)
func _do_manna_regrow(q: Ask) -> void: s.spice.grow(1.0); _did(q)

# ---------------------------------------------------------------- things
static func _row(e: Sim.Ent) -> Dictionary: return _things().get(e.sub if e.sub in Data.BIG or e.kind == "enemy" else _bird(e.kind) if Data.BIRDS.has(e.kind) else e.kind, {name = e.kind, kind = e.kind, sub = e.sub})
func _all(d: Dictionary) -> Array: return s.ents.values().filter(func(e: Sim.Ent): return e.kind == d.kind and e.sub == d.sub)
func _herd() -> NativeHerd: s.parts.beasts._open(); return s.parts.beasts.herd
## The nearest place where nothing stands, `gap` metres from everything that moves. INF: there is none.
func _spot(at: Vector2, gap: float) -> Vector2:
	var r := ceili(gap * 0.25)
	for i in 150:
		var q := at + Vector2.from_angle(i * 2.4) * sqrt(i) * maxf(1.0, gap * 0.5); if s.terrain.wet(q.x, q.y) or s.fac.kept(q) or s.ents.values().any(func(e): return e.pos.distance_to(q) < gap): continue
		var t := Vector2i((q / Data.TILE).floor()); var empty := true
		for y in range(-r, r + 1): for x in range(-r, r + 1): if s.fac.at(t + Vector2i(x, y)) or s.fac.piece(t + Vector2i(x, y), 0): empty = false
		if empty: return q
	return Vector2.INF
func _do_ent_create(q: Ask) -> void: _create(q, "ent_create", _kinds())
func _do_npc_create(q: Ask) -> void: _create(q, "npc_create", _kinds(true))
func _create(q: Ask, name: String, of: Dictionary) -> void:
	var k := pick(of, q.word(0)); var n := _num(q.word(1), 1.0, D.each, 1.0); if k == "" or is_nan(n): _usage(q, name); return
	var d: Dictionary = of[k]; if s.ending() or s.resting() and d.kind in ["worm", "enemy"]: _no(q, _calm()); return
	var room := 1
	if not Data.GIANTS.has(d.sub) and d.kind != "airlifter": room = D.most[d.kind] - (_herd().count() if d.kind == "beast" else s.count_ents(d.kind))   # of those the next line finds out by itself
	if room < 1: _no(q, "%d are enough" % D.most[d.kind]); return
	var want := mini(int(n), room); var made := 0; var why := ""
	if d.kind == "beast":
		var had := _herd().count(); s.parts.beasts.bring(d.sub, q.at, want); made = _herd().count() - had; if made == 0: why = "No beast can stand there"
	else:
		while made < want and why == "":
			why = _make(d, q.at); if why == "": made += 1
	if made: _did(q, "%d x %s" % [made, d.name] if made > 1 else d.name)
	if why != "": _no(q, why)
## Why not, or "".
func _make(d: Dictionary, at: Vector2) -> String:
	if Data.GIANTS.has(d.sub): return _giant(d.sub, at)
	if d.kind == "worm":
		if s.terrain.is_rock(at.x, at.y): return "Serpents need open ground"
		var w := s.spawn_worm(at, false, false, d.sub, "loudest noise"); w.pos = at; w.state = "emerge"; w.t = 0.0; s.fx("emerge", s.terrain.at(at), w.id); return ""
	if d.kind == "airlifter":
		if s.crane(): return "There is a cherub already"
		if not s._lands(at, 0.0, Data.AIRLIFTER): return "It needs flat, empty rock"
		var a := s.spawn("airlifter", at); a.state = "idle"; a.y = s.terrain.height(at.x, at.y); return ""
	if d.kind == "boat":
		if s.terrain.level - s.terrain.height(at.x, at.y) < Data.BOAT.draft + 0.1: return "It needs deep water"
		var b := s.spawn("boat", at); b.maxhp = Data.BOAT.hp; b.hp = b.maxhp; b.state = "idle"; b.y = s.parts.boats.high(); return ""
	var to := _spot(at, 2.0 if d.kind == "enemy" else 9.0); if not to.is_finite(): return "There is no room"
	var e := s.spawn(d.kind, to, d.sub); e.state = "idle"
	match d.kind:
		"harvester": e.maxhp = 600.0
		"thopter", "dove", "eagle": e.maxhp = Data.BIRDS.get(d.kind, Data.THOPTER).hp; e.y = s.terrain.height(to.x, to.y)
		"enemy": e.maxhp = Data.ENEMIES[d.sub].hp * (1.0 + s.level * 0.07) * s.difficulty; e.house = s.raid.get("house", 0); e.state = "walk"
	e.hp = e.maxhp; return ""
## It lies there as if the cherub had set it down, and the cherub comes with it.
func _giant(sub: String, at: Vector2) -> String:
	var d: Dictionary = Data.GIANTS[sub]; if s.giant(sub): return "There is only one %s" % d.name
	var turn := _fits(d, at); if is_nan(turn): return "It needs %d by %d metres of flat rock or open grass" % [d.half.y * 2, d.half.x * 2]
	if s.crane() == null: s.spawn("airlifter", at).state = "away"
	var e := s.spawn("harvester", at, sub); e.maxhp = d.hp; e.hp = e.maxhp; e.yaw = -turn; _rests(e); return ""
## How a giant can lie there, or NAN.
func _fits(d: Dictionary, at: Vector2, me: Sim.Ent = null) -> float:
	if not s.terrain.wet(at.x, at.y): for i in 8: if s._lands(at, i * TAU / 16.0, d, s.terrain.is_rock(at.x, at.y), me): return i * TAU / 16.0
	return NAN
func _rests(e: Sim.Ent) -> void:
	var d: Dictionary = Data.GIANTS[e.sub]; e.from = e.pos; e.to = e.pos; e.target = e.pos; e.state = "unload" if s.terrain.is_rock(e.pos.x, e.pos.y) else "go"; e.quiet = s.rng.randf_range(d.old[0], d.old[1]); s.fx("landed", s.terrain.at(e.pos), e.id)
## The one with that number, or the one they look at.
func _ent(q: Ask) -> Sim.Ent:
	var looks := q.word(0) in ["", "!picker"]; var e: Sim.Ent = s.ents.get(q.ent if looks else _id(q.word(0)))
	if e == null: _no(q, "Look at something first" if looks else "There is nothing with that number")
	return e
## Why nobody may lay hands on it, or "".
func _taken(e: Sim.Ent) -> String:
	if e.sub in Data.LENT: return "It belongs to a game"
	if e.kind == "ark": return "The gopher ark stays"
	if e.driver or not s.held_by(e.id).is_empty(): return "Somebody is on it"
	if e.kind == "airlifter" and not s.giants().is_empty(): return "The giants need the cherub"   # they come with it, and nothing else brings them home
	if e.lift > 0.0 or e.call > 0.0 or e.kind == "airlifter" and s.lifted(): return "The cherub is busy with it" if e.kind != "airlifter" else "The cherub is busy"
	return ""
func _remove(e: Sim.Ent) -> String:
	var why := _taken(e); if why != "": return why
	if e.kind == "chariot": s.parts.chariots.sell(s.parts.chariots.of(e.id)); return ""
	if e.kind == "wreck": s.wrecks[e.home] = []
	if e.sub == "behemoth": s.parts.village._fallen()   # half of what stood on it goes back into the stores
	s.ents.erase(e.id); return ""
func _do_ent_remove(q: Ask) -> void:
	var e := _ent(q); if e == null: return
	var why := _remove(e); if why != "": _no(q, why); return
	_did(q, "%s removed" % _row(e).name)
func _do_ent_remove_all(q: Ask) -> void:
	var of := _things(); var k := pick(of, q.word(0)); if k == "": _usage(q, "ent_remove_all"); return
	var n := 0; var all := 0
	if of[k].kind == "beast":
		var h := _herd()
		for id in h.near(Vector2.ZERO, 4000.0):
			var r := h.row(id); if Beasts.KINDS[int(r[0])] != k: continue
			all += 1; if r[5] == 0.0: h.remove(id); n += 1   # nobody loses their own
	else: for e: Sim.Ent in _all(of[k]): all += 1; n += int(_remove(e) == "")
	if n: cheated = true
	_tell(q, "%d removed%s" % [n, ", %d in use" % (all - n) if all > n else ""])
func _do_ent_fire(q: Ask) -> void:
	var of := _things(); var k := pick(of, q.word(0)); var to := q.word(1).to_lower(); var v := _num(q.word(2), 1.0, 1e6); if q.word(0) == "" or not INPUTS.has(to) or to in ["sethealth", "hurt"] and is_nan(v): _usage(q, "ent_fire"); return
	var l := _all(of[k]) if k != "" else [_ent(q)]; if l == [null]: return
	var n := 0; var why := "There is none"
	for e: Sim.Ent in l: if s.ents.has(e.id): why = _fire(e, to, v); n += int(why == "")
	if n == 0: _no(q, why); return
	_did(q, "%s: %d" % [to, n])
func _fire(e: Sim.Ent, to: String, v: float) -> String:
	if to == "kill": return _remove(e)
	if e.sub in Data.LENT or e.kind in ["ark", "chariot", "wreck", "airlifter"] or to in ["start", "stop"] and (e.kind != "harvester" or e.sub != "" or e.driver or e.state == "out"): return "It does not listen to that"
	match to:
		"sethealth": e.hp = minf(v, e.maxhp)
		"hurt" when e.kind == "enemy": s.hurt_enemy(e, v)
		"hurt" when e.kind == "worm": s.hurt_worm(e, v)
		"hurt": e.hp = maxf(1.0, e.hp - v)
		_: e.auto = to == "start"; e.state = "seek" if e.auto else "idle"; e.dig = false
	return ""
func _do_ent_teleport(q: Ask) -> void:
	if q.word(0) == "": _usage(q, "ent_teleport"); return
	var e := _ent(q); if e == null: return
	var why := _taken(e); if why == "" and (e.kind in ["chariot", "airlifter", "guard"] or e.state in ["out", "land", "thrown", "seized", "roam"]): why = "It finds its own way"
	if why != "": _no(q, why); return
	var turn := e.yaw; var to := q.at
	if Data.GIANTS.has(e.sub):
		turn = -_fits(Data.GIANTS[e.sub], to, e); if is_nan(turn): why = "It does not fit there"
	elif e.kind == "worm":
		if s.terrain.is_rock(to.x, to.y): why = "Serpents need open ground"
	else:
		to = _spot(to, 2.0 if e.kind == "enemy" else 9.0); if not to.is_finite(): why = "There is no room"
	if why != "": _no(q, why); return
	e.pos = to; e.yaw = turn; if Sim.lands(e): e.y = s.terrain.height(to.x, to.y)
	if e.kind == "wreck": e.hopper = 0.0; s.wrecks[e.home] = [to, turn]
	if Data.GIANTS.has(e.sub): e.dig = false; _rests(e)
	elif e.kind == "harvester": e.dig = false; e.state = "seek" if e.auto else "idle"   # it was on its way somewhere, or stood at a mast to unload: there is none here
	_did(q)
func _line(e: Sim.Ent) -> String: return "#%d  %s  %d %d  %d / %d  %s" % [e.id, _row(e).name, e.pos.x, e.pos.y, ceili(e.hp), ceili(e.maxhp), e.state]
func _do_ent_info(q: Ask) -> void:
	var b: Factory.B = s.fac.all.get(q.building); if q.word(0) == "" and not s.ents.has(q.ent) and b: _tell(q, "#%d  %s  %d %d  %d / %d" % [b.id, b.def.name, b.center().x, b.center().y, ceili(b.hp), ceili(b.maxhp)]); return
	var e := _ent(q); if e == null: return
	_tell(q, _line(e)); if s.players.has(e.driver): _tell(q, "Steered by %s" % s.players[e.driver].name)
func _do_ent_list(q: Ask) -> void:
	var of := _things(); var k := pick(of, q.word(0)); if k == "" and q.word(0) != "": _usage(q, "ent_list"); return
	var l: Array = s.ents.values() if k == "" else _all(of[k]); for e: Sim.Ent in l.slice(0, D.lines): _tell(q, _line(e))
	if l.size() > D.lines: _tell(q, "and %d more" % (l.size() - D.lines))
	if k == "" or of[k].kind == "beast": _tell(q, "%d wild beasts" % _herd().count())
	if k == "" or of[k].kind != "beast": _tell(q, "%d in all" % l.size())

# ---------------------------------------------------------------- buildings
func _b(q: Ask) -> Factory.B:
	var b: Factory.B = s.fac.all.get(_id(q.word(0)) if q.word(0) != "" else q.building); if b == null: _no(q, "There is no building with that number" if q.word(0) != "" else "Look at a building first")
	return b
func _do_build(q: Ask) -> void:
	var of := table("building"); var k := pick(of, q.word(0)); var turns := _num(q.word(1), 0.0, 3.0, 0.0); if k == "" or is_nan(turns): _usage(q, "build"); return
	var r := int(turns); var pos := Vector2i((q.at / Data.TILE - Vector2.ONE * (of[k].size - 1) * 0.5).floor())
	var why := "Not in the flood" if s.parts.flood.phase > 1 else "Nothing more fits into this world" if s.fac.all.size() >= D.pieces else s.fac.can_place(k, pos, r); if why != "": _no(q, why); return
	if k != "room": _put(q, k, pos, r)
	else: for w: Array in Factory.kit(pos, r): if not s.fac.shell.has(Factory.key(w[0], w[1], w[2])) and s.fac.can_place(w[0], w[1], w[2]) == "": _put(q, w[0], w[1], w[2])
	_did(q, of[k].name)
func _put(q: Ask, type: String, pos: Vector2i, rot: int) -> void:
	var b := s.fac.add(type, pos, rot); s.emit.call("badd", [b.id, type, pos, b.rot, b.hp, b.recipe, b.filter], 0); s._clear_ruin(type, pos, b.rot); s._built(b)
	if b.kind == "bed" and q.p: s.sleeps(q.p.name, b.id)
func _do_build_remove(q: Ask) -> void:
	var b := _b(q); if b == null: return
	var why := "The %s stays" % b.def.name.to_lower() if b.type in ["hub", "hatch"] else s.take_down(b); if why != "": _no(q, why); return
	_did(q, "%s removed" % b.def.name)
func _do_build_repair(q: Ask) -> void:
	var l := s.fac.all.values().filter(func(b): return b.hp < b.maxhp) if q.word(0) == "all" else [_b(q)]; if l == [null]: return
	for b: Factory.B in l: b.hp = b.maxhp; s._upd(b)
	_did(q, "%d mended" % l.size())

func _do_build_raise(q: Ask) -> void:
	var n := _num(q.word(0), 1.0, 4.0); if is_nan(n): _usage(q, "build_raise"); return
	var b: Factory.B = s.fac.all.get(_id(q.word(1)) if q.word(1) != "" else q.building); if b == null: _no(q, "There is no building with that number" if q.word(1) != "" else "Look at a building first"); return
	var why := Trowel.why(b, int(n), Data.TECHS); if why != "": _no(q, why); return   # nothing has to be learned for a cheat
	s.fac.refit(b, int(n)); s.parts.trowel._said([[b.id, int(n)]]); _did(q, "%s: %d" % [b.def.name, int(n)])

# ---------------------------------------------------------------- of the server
func _do_status(q: Ask) -> void:
	var here: Dictionary = s.desk.call("here", null) if s.desk.is_valid() else {}; var name := value("hostname"); if name == "": name = here.get("name", "")
	_tell(q, "hostname: %s" % (name if name != "" else s.save_name)); _tell(q, "version : %s" % Data.VERSION); if here.get("at", "") != "": _tell(q, "udp/ip  : %s" % here.at)
	_tell(q, "map     : garden %d, seed %d, day %d, rank %d" % [s.planet, s.seed, s.day(), s.level]); _tell(q, "players : %d (%d max)" % [s.players.size(), Data.MAX_PLAYERS]); _tell(q, "# userid name ping state")
	for p: Sim.P in s.players.values(): var ms: int = s.desk.call("ping", p.peer) if s.desk.is_valid() else -1; _tell(q, "# %d %s %s %s" % [p.peer, Cvars.quote(p.name), str(ms) if ms >= 0 else "-", "fallen" if p.dead > 0.0 else "active"])
func _do_users(q: Ask) -> void:
	for p: Sim.P in s.players.values(): _tell(q, "%d:%s" % [p.peer, Cvars.quote(p.name)])
	_tell(q, "%d users" % s.players.size())
func _do_kick(q: Ask) -> void:
	if q.word(0) == "": _usage(q, "kick"); return
	var p := _named(q.word(0)); if p == null: _no(q, "No player %s here" % q.word(0)); return
	if p.peer == 1 and not s.dedicated: _no(q, "The host cannot be sent away"); return
	if not s.desk.is_valid(): _no(q, "No others can join here"); return
	var why := " ".join(q.w.slice(1)).left(D.letters); s.desk.call("kick", [p.peer, why if why != "" else "The host sent you away"])
func _do_say(q: Ask) -> void:
	var t := " ".join(q.w).left(D.letters).strip_edges(); if t == "": _usage(q, "say"); return
	s.emit.call("chat", [q.p.name if q.p else "Console", t], 0)
func _do_save(q: Ask) -> void: s.due = true; _tell(q, "Saving the world")
## From whoever may already. Everybody else needs the word: `rcon_ask` and `rcon`.
func _do_rcon(q: Ask) -> void:
	if not q.admin: _no(q, "Bad rcon_password." if rcon != "" else "There is no rcon here"); return
	var w := q.w; while w and w[0].to_lower() == "rcon": w = w.slice(1)
	if w.is_empty(): _usage(q, "rcon"); return
	act(q.p, true, w[0], Array(w.slice(1)), {at = Vector3(q.at.x, 0.0, q.at.y), ent = q.ent, building = q.building})

# ---------------------------------------------------------------- rcon
## The word never travels, as with the password of a crew: 16 random bytes go out, and what those, the line and the word make together comes back.
static func mac(salt: PackedByteArray, line: String, password: String) -> PackedByteArray: return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, password.to_utf8_buffer(), salt + line.to_utf8_buffer()) if password != "" else PackedByteArray()
## Under what their wrong words are counted. The id is only what they say of themselves, so the address counts as well: coming back changes nothing.
func _marks(p: Sim.P) -> Array:
	var at: String = s.desk.call("address", p.peer) if s.desk.is_valid() else ""; var l := [p.id, at].filter(func(k): return k != ""); return l if l else ["#%d" % p.peer]
func _shut(p: Sim.P) -> bool:
	var t: int = now.call(); for k in _wrong.keys(): if t - _wrong[k][1] >= D.wait * 1000.0: _wrong.erase(k)
	var no: bool = rcon == "" or _marks(p).any(func(k): return _wrong.get(k, [0])[0] >= D.tries)
	if no: _salts.erase(p.peer); s.emit.call("dev", ["bad", "There is no rcon here" if rcon == "" else "Too many wrong words. Wait a minute"], p.peer)
	return no
func _salt(p: Sim.P) -> void:
	if _shut(p): return
	_salts[p.peer] = Crypto.new().generate_random_bytes(16); s.emit.call("dev_do", ["salt", _salts[p.peer]], p.peer)
func _rcon(p: Sim.P, a: Array) -> void:
	var salt: PackedByteArray = _salts.get(p.peer, PackedByteArray()); if _shut(p): return
	_salts.erase(p.peer); if salt.is_empty() or a.size() != 2 or not a[0] is PackedByteArray or not a[1] is String or a[1].length() > D.line: s.emit.call("dev", ["bad", "Bad rcon request"], p.peer); return
	var who := Cvars.quote(p.name)
	if a[0].size() != 32 or not Crypto.new().constant_time_compare(mac(salt, a[1], rcon), a[0]):
		for k in _marks(p): _wrong[k] = [_wrong.get(k, [0])[0] + 1, now.call()]
		s.emit.call("dev", ["bad", "Bad rcon_password."], p.peer); _tell(Ask.new(), "Bad rcon_password from %s" % who, "bad"); return
	for w: PackedStringArray in Cvars.split(a[1]).slice(0, D.words):
		if s.players.get(p.peer) != p: return   # sent away by their own line
		_tell(Ask.new(), "rcon from %s: %s" % [who, w[0].left(64)]); act(p, true, w[0], Array(w.slice(1)))   # only the name: what follows it may be a password

# ---------------------------------------------------------------- told and kept
func left(p: Sim.P) -> void: for d: Dictionary in [god, buddha, unseen, _salts]: d.erase(p.peer)
func state() -> Dictionary:
	var r := {}; var l := {}
	for k: String in c.vars: var v: Cvars.Var = c.vars[k]; if v.flags & Cvars.SERVER and not v.flags & Cvars.PROTECTED and value(k) != v.def: l[k] = value(k)
	if l: r.vars = l
	if god: r.god = god.keys()
	if buddha: r.buddha = buddha.keys()
	if unseen: r.notarget = unseen.keys()
	if gratis(): r.free = true
	if cheated: r.cheated = true
	return r
func keep() -> Dictionary: return {cheated = true} if cheated else {}
func take(d: Dictionary) -> void: cheated = d.get("cheated") is bool and d.cheated
## The same session goes on, so its variables do too, as with the next map in Source. Nobody is a god over there.
func follow(old: Part) -> void:
	var o := old as Dev; if o == null: return
	cheated = o.cheated; _said = o._said; rcon = o.rcon; say = o.say; now = o.now; _wrong = o._wrong.duplicate(true)
	for k: String in c.vars: if _rule(k) == "" and k != "sv_password" and c.text(k) != o.c.text(k): c.vars[k].value = o.c.text(k); _apply(k)
