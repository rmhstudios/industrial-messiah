class_name Discord
extends Node
## Your Discord status. Says what you do, where, and what threatens you, and how far the crew has come. See "Discord" in docs/NETWORKING.md.

const GAME := "https://github.com/rmhstudios/industrial-messiah"; const ART := "https://raw.githubusercontent.com/rmhstudios/industrial-messiah/main/"
const GAP := 4.2      ## Discord takes five updates in twenty seconds. A little slower: what arrives a moment early would be the sixth
const LINGER := 12.0  ## work counts this long after the last move, so the text does not jump between two scoops of sand
const READ := 2.5     ## a window counts once it has been open this long
const REST := 180.0   ## without a step or a look around, you are taking a break
const WINDOWS := {market = ["At the market", "mast"], research = ["Choosing research", "reactor"], map = ["Reading the map", "mast"], stores = ["Going through the stores", "rack"], build = ["Choosing what to build", "assembler"], deeds = ["Looking back at the deeds", "statue"], recipes = ["Reading the recipes", "assembler"], pause = ["In the menu", ""], settings = ["In the menu", ""], invite = ["In the menu", ""], crew = ["In the menu", ""], journal = ["In the menu", ""], rules = ["In the menu", ""]}
static var it: Discord   ## null when there is nothing to talk to
var main; var pipe; var _t := 0.0; var _said := ""; var _n := 0; var _began := int(Time.get_unix_time_from_system()); var _was_in := false
## What the last moments were about. work: ["spice", ore or "mend", seconds left]. open and still: seconds a window is open, seconds without moving.
var seen := {work = "", left = 0.0, open = 0.0, still = 0.0, spot = Vector3.ZERO, at = Vector3.ZERO, eyes = Vector2.ZERO}

static func app_id() -> String: var e := OS.get_environment("MESSIAH_DISCORD_ID"); return e if e != "" else str(ProjectSettings.get_setting("discord/application_id", ""))

func _ready() -> void: it = self; process_mode = PROCESS_MODE_ALWAYS; Settings.changed.connect(_switch); _switch()
func _exit_tree() -> void: it = null; pipe = null
func _switch() -> void:
	if Settings.v.discord == (pipe != null): return
	_said = ""; pipe = DiscordPipe.open(app_id()) if Settings.v.discord else null
func _process(dt: float) -> void:
	if pipe == null or main.world == null and Net.hold or Crossing.lies(): return   # between two worlds there is nothing new to say, and the time goes on
	watch(dt); _t += dt; for t in pipe.take(): _heard(JSON.parse_string(t))
	if not pipe.ready(): _said = ""; return
	if _t < GAP: return
	var a := activity(); var s := JSON.stringify(a); if s == _said: _t = GAP - 1.0; return
	_t = 0.0; _said = s; _n += 1; pipe.send(JSON.stringify({cmd = "SET_ACTIVITY", args = {pid = OS.get_process_id(), activity = a}, nonce = str(_n)}))
func _heard(d: Variant) -> void:
	if d is Dictionary and d.get("evt") == "ERROR" and d.get("data") is Dictionary: push_warning("Discord: %s" % d.data.get("message", ""))

func watch(dt: float) -> void:
	var w: World = main.world; if w == null: seen.left = 0.0; seen.open = 0.0; seen.still = 0.0; return
	var p := w.player; seen.left = maxf(0.0, seen.left - dt); seen.open = seen.open + dt if w.hud.win else 0.0
	if p.pos.distance_to(seen.at) > 0.3 or Vector2(p.yaw, p.pitch).distance_to(seen.eyes) > 0.02 or w.hud.win: seen.still = 0.0; seen.at = p.pos; seen.eyes = Vector2(p.yaw, p.pitch)
	else: seen.still += dt
	if p.vehicle or p.worm or p.dead or p.pos.distance_to(seen.spot) > 8.0: seen.left = 0.0
	if p.vehicle or p.worm or p.dead: return
	var job := ""
	if p.kneel_t > 0.5 and p._stake.x == 9999: job = "mend"   # pushing a drumstake in ends with the same movement
	elif p.anim & 31 == Figures.MINE: var q := p.p2() + Vector2(-sin(p.yaw), -cos(p.yaw)) * 1.2; job = w.terrain.ore_at(q); if job == "" and w.spice.amount_at(q) > 0.0: job = "spice"
	if job != "": seen.work = job; seen.left = LINGER; seen.spot = p.pos

# ---------------------------------------------------------------- what the status says
static func _fit(t: String) -> String: return t if t.length() <= 128 else t.left(127) + "…"
static func _many(n: int, one: String) -> String: return "%s %s%s" % [Data.fmt(n), one, "" if n == 1 else "s"]
func activity() -> Dictionary:
	var w: World = main.world; if (w != null) != _was_in: _was_in = w != null; _began = int(Time.get_unix_time_from_system())
	var a := {type = 0, timestamps = {start = _began}, assets = {large_image = ART + "docs/discord/desert.jpg", large_text = "Industrial Messiah"}, buttons = [{label = "Get the game", url = GAME + "/releases"}], instance = false}
	if w == null or w.st.is_empty(): a.details = "At the title screen"; return a
	var d := doing(w, seen); a.details = _fit(d[0] + danger(w, d[0])); a.state = _fit(rank(w.st, w.feature("offering").waits(), w.feature("offering").foe(w.st.level + 1))); a.assets.large_image = ART + "docs/discord/%s.jpg" % d[1]; a.assets.large_text = _fit(works(w))
	if d[2] != "" and ResourceLoader.exists("res://assets/icons/%s.png" % d[2]): a.assets.small_image = ART + "assets/icons/%s.png" % d[2]; a.assets.small_text = _fit(d[3])
	if Net.online and Net.party.id != "": a.party = {id = Net.party.id, size = [clampi(w.st.players.size(), 1, Data.MAX_PLAYERS), Data.MAX_PLAYERS]}   # Discord writes "(3 of 8)" behind the state
	return a
## Rank and the way to the next one.
static func rank(s: Dictionary, goods := false, fight := {}) -> String:   ## goods: the next one asks for some that are not all given, fight: and for a friend or a fight still to be won
	var c := Data.climb(s.level, s.ext, s.reserve); var last: bool = s.level + 1 >= Data.PROPHECIES.size()
	if goods and s.ext >= c[1]: return "%s, gathering the offering for %s" % [Data.title(s.level, s.ext, s.reserve), Data.PROPHECIES[s.level + 1].title]
	if fight.has("friend") and s.ext >= c[1]: return ("%s, an ally is wanting before %s" if fight.friend == "ally" else "%s, a friend is wanting before %s") % [Data.title(s.level, s.ext, s.reserve), Data.PROPHECIES[s.level + 1].title]
	if fight and s.ext >= c[1]: return "%s, a fight stands before %s" % [Data.title(s.level, s.ext, s.reserve), Data.PROPHECIES[s.level + 1].title]
	return "%s, %d%% to %s" % [Data.title(s.level, s.ext, s.reserve), clampi(floori((s.ext - c[0]) / (c[1] - c[0]) * 100.0), 0, 99), "the next step" if last else Data.PROPHECIES[s.level + 1].title]
## What the crew owns.
static func works(w: World) -> String:
	var t := ["Garden %d" % w.planet] if w.planet > 1 else []; t.append("%s manna taken" % UI.short(w.st.ext)); t.append(_many(w.fac.machines.size(), "building"))   # walls and floors do not count
	if w.fac.belts: t.append(_many(w.fac.belts, "stream"))
	var n: int = w.ents.view.values().reduce(func(k, e): return k + int(e.kind == "harvester" and e.sub not in Data.LENT), 0); if n: t.append(_many(n, "harvester"))
	t.append("◎ %s" % UI.short(snappedf(w.st.credits, 100.0))); return ", ".join(t)
## [what you are doing, large picture, small picture, its text]
static func doing(w: World, seen: Dictionary) -> Array:
	var s := w.st; var p := w.player; var here := Vector2(p.vpos) if p.vehicle or p.worm else p.p2(); var at := place(w, here); var home := here.length() < Data.PLATEAU_R; var e: Dictionary = w.ents.view.get(p.vehicle, {}); var load := w.pack_load(); var pack := ["rack", "%d in the pack" % load] if load else ["", ""]
	if Net.halt: return ["Paused", "desert", "", ""]
	if p.dead: return ["Returned to dust", "desert", "", ""]
	if p.worm: return ["Riding a serpent %s" % at, "worm", "", ""]
	if e.get("kind", "") == "harvester":
		var big: bool = Data.GIANTS.has(e.sub); var cap: float = Data.GIANTS[e.sub].cap if big else Data.HARVESTER[2 if s.techs.has("harvester3") else (1 if s.techs.has("harvester2") else 0)].cap; var hop := [e.sub if big else "harvester", "Hopper %s of %s" % [Data.fmt(e.hopper), Data.fmt(cap)]]
		if e.x > 0.0: return ["In the air with the %s" % e.sub if big else "Lifted out by a seraph", "harvester"] + hop
		if w.ents.pulls(p.vehicle): return ["Towing a lost harvester %s" % at, "harvester"] + hop
		if e.flag: return ["Harvesting manna %s" % at, "harvester"] + hop
		return [("Hauling a full hopper %s" if e.hopper >= cap else ("Driving the %s " % e.sub if big else "Driving a harvester ") + "%s") % at, "harvester"] + hop
	if e.get("kind", "") == "airlifter":
		var g: Dictionary = w.ents.view.get(int(e.hopper), {}) if e.hopper else {}
		return [("Flying the %s %s" % [g.sub, place(w, here, true)] if g else "At the controls of the cherub %s" % at), "harvester", g.sub if g else "", "Carried by the cherub" if g else ""]
	if e.get("kind", "") == "thopter": return ["Flying %s" % place(w, here, true) if p.vy > w.terrain.height(here.x, here.y) + 2.0 else "In a wheel of eyes %s" % at, "desert", "thopter", "Wheel of eyes"]
	if e.get("kind", "") == "boat": return ["In a fishing boat %s" % at, "desert", "fish", "Fish"]
	if Data.BIRDS.has(e.get("kind", "")): var n: String = Data.BIRDS[e.kind].name; return ["Flying %s" % place(w, here, true) if p.vy > w.terrain.height(here.x, here.y) + 2.0 else "On a %s %s" % [n.to_lower(), at], "desert", e.kind, n]
	if s.raid and s.raid.state != "warn":
		var near: bool = w.ents.view.values().any(func(o): return o.kind == "enemy" and o.sub != "works" and o.pos.distance_to(here) < 45.0); var left := ", %d left" % s.raid.n if s.raid.get("n", 0) else ""
		if near or home: return ["%s %s%s" % ["Fighting" if near else "Defending home against", Data.HOUSES[s.raid.house].name, left], "battle", "turret", _many(s.raids_won, "raid") + " won" if s.raids_won else "First raid"]
	var worm: Dictionary = {}; for o in w.ents.view.values(): if o.kind == "worm" and o.state == "circle" and w.feature("brood").answers(o) and o.driver == 0 and o.pos.distance_to(here) < 70.0: worm = o
	if worm and w.has_gear("hooks") and not home: return ["Waiting to climb a serpent %s" % at, "worm", "", ""]
	if w.terrain.deep_at(here) >= 0: for b: Factory.B in w.fac.machines: if b.kind == "thumper" and w.builds.active.has(b.id) and b.center().distance_to(here) < 90.0: return ["Calling a serpent %s" % at, "worm", "thumper", "Ram's horn"]
	if p.build != "": return ["Building %s" % at, "factory", p.build, Data.BUILDINGS[p.build].name]
	if p.removing: return ["Dismantling %s" % at, "factory", "", ""]
	if seen.open > READ and w.hud.win:
		if w.hud.tab == "machine" and w.hud.machine: return ["Setting up a machine %s" % at, "factory", w.hud.machine.type, w.hud.machine.def.name]
		if WINDOWS.has(w.hud.tab): var q: Array = WINDOWS[w.hud.tab]; return [q[0], "factory" if home else "desert", q[1], q[0]]
	if seen.left > 0.0:
		if seen.work == "mend": return ["Mending %s" % at, "factory", "repair", "Repairs"]
		return ["%s by hand %s" % ["Sifting manna" if seen.work == "spice" else "Digging " + Data.ITEMS[seen.work].name.to_lower(), at], "desert"] + pack
	var roof := w.fac.indoors(Factory.tile(p.pos)); var bare := w.fac.all.is_empty()
	if s.storm > 0.5: return ["Sheltering from a whirlwind %s" % at if roof else "Out in a whirlwind %s" % at, "desert"] + pack
	if seen.still > REST: return ["Taking a break %s" % at, "factory" if home and not bare else "desert", "", ""]
	if home and bare: return ["Just landed, no roof yet", "desert"] + pack
	if home: return [("Indoors at home" if roof else ("Running the works at home" if w.fac.machines.any(func(b): return b.kind in ["miner", "derrick", "crafter", "grower"]) else "Settling in at home")) + night(w), "factory"] + pack
	return [("Treading softly %s" if p.anim & 31 == Figures.SNEAK else "On foot %s") % at + night(w), "desert"] + pack
static func night(w: World) -> String: return " at night" if w.sky.clock < 0.21 or w.sky.clock > 0.82 else ""
## The most pressing trouble around you, unless the text already speaks of it.
static func danger(w: World, said: String) -> String:
	var s := w.st; var p := w.player; var here := Vector2(p.vpos) if p.vehicle or p.worm else p.p2()
	if Net.halt: return ""
	if not p.worm and not "serpent" in said and w.ents.view.values().any(func(e): return e.kind == "worm" and not Brood.ours(e.sub) and e.driver == 0 and e.state in ["approach", "emerge", "circle"] and e.pos.distance_to(here) < 130.0): return ", a serpent close by"
	if s.raid and not Data.HOUSES[s.raid.house].name in said: return ", %s %s" % [Data.HOUSES[s.raid.house].name, "on its way" if s.raid.state == "warn" else "attacking home"]
	return ", in a whirlwind" if s.storm > 0.5 and not "whirlwind" in said else ""
static func place(w: World, p: Vector2, above := false) -> String:
	var on := "over" if above else "in"; var the := func(n: String) -> String: return n if "'s " in n else "the " + n.trim_prefix("The ")
	if p.length() < Data.PLATEAU_R: return ("over " if above else "at ") + ("the landing" if w.fac.all.is_empty() else "home")
	var deep := w.terrain.deep_at(p); if deep >= 0: return "%s %s" % [on, the.call(Data.DEEPS[deep])]
	for i in Data.ERGS.size(): if p.distance_to(Data.erg_center(i)) < Data.ERGS[i].r * 1.1: return "%s %s" % [on, the.call(Data.ERGS[i].name)]
	if w.terrain.is_rock(p.x, p.y): return "over the rocks" if above else "on the rocks"
	return "%s the open garden" % on
