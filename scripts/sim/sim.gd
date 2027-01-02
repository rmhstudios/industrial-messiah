class_name Sim
extends RefCounted
## Server side world. Owns all truth. Clients send requests to `request()`, the sim answers through
## `emit` (a Callable(msg: String, data: Variant, peer: int); peer 0 = everyone).
## No nodes and no rendering, so the whole game can run in tests and on a dedicated server.

class P:
	var peer := 1; var name := "Worker"; var pos := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var anim := 0
	var hp := 100.0; var pack := {}; var mine := false; var macc := 0.0; var run := false; var sneak := false
	var arm := 0; var only := 0   ## the weapon in hand and what only it is doing, as their machine says it, see `Arms.byte`
	var block := false; var block_t := 0.0; var dodge := 0.0; var shield := false; var shield_hp := 0.0; var hurt_t := 0.0
	var vehicle := 0; var worm := 0; var greet := 0; var dead := 0.0; var deaths := 0; var parries := 0; var press := ""; var press_t := 0.0; var cd := 0.0; var heavy := 0.0; var moving := false; var inside := false; var land: float = Data.LAND.neither
	var seq := 0; var stamp := 0.0; var steer := Vector3.ZERO; var steer_yaw := 0.0; var guise := PackedByteArray(); var look := 0.0; var hum := false   ## requests handled, time of the last position, what they steer
	var place := 0             ## which of the places round the shack is theirs when they come or rise. Nobody else here has it
	var asked := ""            ## the name they came with, until `greeted`
	var id := ""; var heard := 0   ## id: `folk_key` of their machine, never told to anybody. heard: Net's, ms of the last word from them
	var fair := true; var out := false   ## fair: takes part in pranks, giving and taking. out: has said themselves that they do not. Whoever is still loading may be neither
	var on := 0; var seat := 0   ## what gives them their place: an entity, or minus the peer of a friend, and which place there. Only `hold` and `let_go` change it
	var deeds := {}            ## what `deed` has told them
	var turn := 0.0            ## where the hull under them looked when their yaw and eyes were last counted from it
	var deck := Vector3.ZERO   ## where they are on the deck, in the frame of the hull. Counts for seat WALKS
	var from := 0              ## the hull their last word about their place counted from, or 0: the ground. See Net._apply_state
	var left := -1e9           ## when something last let go of them
	var view := []             ## [yaw, pitch] for whoever has come back to where they were, see Passing: their own machine takes it from `welcome`
	func p2() -> Vector2: return Vector2(pos.x, pos.z)
	## Metres to somebody else. On the deck they are counted there: while it drives or flies every machine has the hull a little elsewhere.
	func apart(q: P) -> float: return deck.distance_to(q.deck) if on > 0 and on == q.on and seat == WALKS and q.seat == WALKS else pos.distance_to(q.pos)
	func load() -> int:
		var n := 0
		for k in pack: n += pack[k]
		return n

class Ent:
	var id := 0; var kind := ""; var sub := ""; var pos := Vector2.ZERO; var y := 0.0; var yaw := 0.0; var hp := 1.0; var maxhp := 1.0
	var state := ""; var t := 0.0; var cd := 0.0; var driver := 0; var auto := false; var hopper := 0.0; var dig := false
	var target := Vector2.ZERO; var tid := 0; var lift := 0.0; var pad := 0; var house := -1; var home := 0; var rogue := false; var kills := 0; var hit := false; var dist := 0.0
	@warning_ignore("shadowed_variable_base_class")
	var call := 0.0; var span := 1.0; var veer := 0.0; var from := Vector2.ZERO; var to := Vector2.ZERO; var quiet := 0.0; var said := 0.0; var queue := 0.0; var bulk := 0.0; var by := ""; var band := 0; var pay := 1.0; var post := Vector2.ZERO; var leash := 0.0; var goal := Vector2.ZERO; var reach := 0.0; var shorn := -1e9; var chain := 0; var wroth := false; var way := 0; var heart := 1.0; var again := 0.0; var owes := false; var turn := 0.0; var firm := -1e9; var row := 0; var row_t := -1e9; var dug := Vector2.INF; var trip: Tracks.Trip   ## by: name of the last player who struck a worm. Giants: seconds until the airlifter is here, its flight, seconds of digging until an old worm hears it. Raiders: band: which they came with, see Wrath, pay: what one is worth of the usual, way: how they fight, one of Raids.WAYS, heart: 0 once their leader has fallen, then they guard no more, firm: until when no blow staggers them, row, row_t: quick blows since they last guarded, and when the last was, auto: would step aside from a slow blow now, the rest as in a row of native/src/foes.rs. Harvesters: the band whose chains hold it, whether a house has seen this load, where it dug last

## A co-op game: each player's machine decides what they hit, what hits them and where their vehicle or worm goes, so
## nothing they do waits for the line. Off in tests and for scripted scenes, where the sim judges by itself.
var trust := false
var emit: Callable = func(_m, _d, _p = 0): pass
var terrain: Terrain
var spice: SpiceField
var fac: Factory
@warning_ignore("shadowed_global_identifier")
var seed := 1; var crew := 0; var planet := 1
var storage := {}; var credits := 0.0; var techs := {}; var psalms := {}; var level := 0; var claims: Array = []
var glut := {}                     ## item -> recently sold units, drives prices down. Below 0 it sells above its value, see the part `caravan`
var players := {}; var ents := {}; var next_ent := 1
var time := 0.0; var clock := 0.30 ## clock: 0..1 day fraction
var days := 0                      ## midnights gone by
var storm := 0.0; var storm_t := 900.0; var storming := false
var threat := 0.0; var worm_cd := 60.0; var rogue_t := Data.ROGUE.every.x
var great := false   ## the raid that rank 15 brings is still to come: none is sent in the dark
var raid := {}; var raid_t := 0.0; var raids_won := 0   ## raid_t: seconds until another raid may come. What brings one is wrath
var contracts: Array = []; var contract_t := 300.0; var rep := [0.0, 0.0, 0.0, 0.0]
var stats := {}; var objective := 0; var obj_n := 0.0; var put_off := ""; var finished := false
var rng := RandomNumberGenerator.new(); var _slow := 0.0; var guards_t := 0.0; var difficulty := 1.0
const PARTS := {   ## name -> script of a feature's rules, see Part. One row for each, so that two branches can add theirs
	carry = "res://scripts/sim/parts/carry.gd",
	fruit = "res://scripts/sim/parts/fruit.gd",
	scapegoat = "res://scripts/sim/parts/scapegoat.gd",
	votes = "res://scripts/sim/parts/votes.gd",
	chronicles = "res://scripts/sim/parts/chronicles.gd",
	callings = "res://scripts/sim/parts/callings.gd",
	tablets = "res://scripts/sim/parts/tablets.gd",
	duel = "res://scripts/sim/parts/duel.gd",
	bearer = "res://scripts/sim/parts/bearer.gd",
	watchmen = "res://scripts/sim/parts/watchmen.gd",
	jawbone = "res://scripts/sim/parts/jawbone.gd",
	bells = "res://scripts/sim/parts/bells.gd",
	chariots = "res://scripts/sim/parts/chariots.gd",
	cords = "res://scripts/sim/parts/cords.gd",
	jonah = "res://scripts/sim/parts/jonah.gd",
	lazarus = "res://scripts/sim/parts/lazarus.gd",
	land = "res://scripts/sim/parts/land.gd",
	beasts = "res://scripts/sim/parts/beasts.gd",
	sabbath = "res://scripts/sim/parts/sabbath.gd",
	games = "res://scripts/sim/parts/games.gd",
	plagues = "res://scripts/sim/parts/plagues.gd",
	village = "res://scripts/sim/parts/village.gd",
	multitude = "res://scripts/sim/parts/multitude.gd",
	flood = "res://scripts/sim/parts/flood.gd",
	law = "res://scripts/sim/parts/law.gd",
	dev = "res://scripts/sim/parts/dev.gd",
	caravan = "res://scripts/sim/parts/caravan.gd",
	harbour = "res://scripts/sim/parts/harbour.gd",
	boats = "res://scripts/sim/parts/boats.gd",
	wrath = "res://scripts/sim/parts/wrath.gd",
	leaders = "res://scripts/sim/parts/leaders.gd",
	opinions = "res://scripts/sim/parts/opinions.gd",
	parley = "res://scripts/sim/parts/parley.gd",
	demands = "res://scripts/sim/parts/demands.gd",
	feuds = "res://scripts/sim/parts/feuds.gd",
	envoys = "res://scripts/sim/parts/envoys.gd",
	war = "res://scripts/sim/parts/war.gd",
	farm = "res://scripts/sim/parts/farm.gd",
	fish = "res://scripts/sim/parts/fish.gd",
	seasons = "res://scripts/sim/parts/seasons.gd",
	trowel = "res://scripts/sim/parts/trowel.gd",
	fertile = "res://scripts/sim/parts/fertile.gd",
	wings = "res://scripts/sim/parts/wings.gd",
	offering = "res://scripts/sim/parts/offering.gd",
	raids = "res://scripts/sim/parts/raids.gd",
	undo = "res://scripts/sim/parts/undo.gd",
	beckon = "res://scripts/sim/parts/beckon.gd",
	ledger = "res://scripts/sim/parts/ledger.gd",
	strongholds = "res://scripts/sim/parts/strongholds.gd",
	diggings = "res://scripts/sim/parts/diggings.gd",
	arms = "res://scripts/sim/parts/arms.gd",
	writings = "res://scripts/sim/parts/writings.gd",
	keep = "res://scripts/sim/parts/keep.gd",
	serpent = "res://scripts/sim/parts/serpent.gd",
	brood = "res://scripts/sim/parts/brood.gd",
	boons = "res://scripts/sim/parts/boons.gd",
	trophies = "res://scripts/sim/parts/trophies.gd",
	scrolls = "res://scripts/sim/parts/scrolls.gd",
	captains = "res://scripts/sim/parts/captains.gd",
	angels = "res://scripts/sim/parts/angels.gd",
	tally = "res://scripts/sim/parts/tally.gd",
	away = "res://scripts/sim/parts/away.gd",
	wonders = "res://scripts/sim/parts/wonders.gd",
	caverns = "res://scripts/sim/parts/caverns.gd",
	tent = "res://scripts/sim/parts/tent.gd",
	clouds = "res://scripts/sim/parts/clouds.gd",
	orders = "res://scripts/sim/parts/orders.gd",
	pins = "res://scripts/sim/parts/pins.gd",
	tasks = "res://scripts/sim/parts/tasks.gd",
	recall = "res://scripts/sim/parts/recall.gd",
	temple = "res://scripts/sim/parts/temple.gd",
	years = "res://scripts/sim/parts/years.gd",
	flow = "res://scripts/sim/parts/flow.gd",
	plans = "res://scripts/sim/parts/plans.gd",
	damage = "res://scripts/sim/parts/damage.gd",
	alerts = "res://scripts/sim/parts/alerts.gd",
	servants = "res://scripts/sim/parts/servants.gd",
	prayer = "res://scripts/sim/parts/prayer.gd",
	moving = "res://scripts/sim/parts/moving.gd",
	switches = "res://scripts/sim/parts/switches.gd",
	visions = "res://scripts/sim/parts/visions.gd",
}
var parts := {}                    ## name -> Part
var _kept := {}                    ## name -> what was saved by a part that is not here. It goes into the next save as it came
var rules := {blades = true, pranks = true, plagues = true, fruit_free = true, raids = "usual", serpents = "usual", manna = "usual", goods = "usual"}   ## what the host allows in this world, and how hard it is: `Data.RULES`, `Data.MEASURES`
func measure(k: String) -> float: return Data.measure(rules, k)
## Is this something the rule can be?
static func _rule_fits(k: Variant, v: Variant) -> bool: return Data.MEASURES[k].steps.has(v) if Data.MEASURES.has(k) else v is bool
## The rules somebody chose elsewhere, for the beginning of a world. What is strange among them stays as it is.
func take_rules(d: Dictionary) -> void:
	for k in rules: if d.has(k) and _rule_fits(k, d[k]): _rule(k, d[k])
## More or less manna is so everywhere: what lies there, what was taken, what a rank asks for.
func _rule(k: String, v: Variant) -> void:
	var was := measure("manna"); rules[k] = v; mods_changed(); var n := measure("manna") / was; if n == 1.0: return
	_widen(n); emit.call("grown", [crew, n], 0)
func _widen(k: float) -> void: spice.widen(k); spice.set_claims(claims); stats.extracted = spice.extracted
## Duels, next to `may_prank`, see the part `duel`.
func may_fight(by: P, on: P) -> bool: return parts.duel.may(by, on)
var archive := Callable()          ## (name) -> "" when this world now lies on the disk a second time, as a save of its own, and could be opened, else why not. Net.host gives it. Without one, as in tests, nothing is written
var kept_as := ""                  ## the name `archive` found for it. Not always the one it was asked for
var desk := Callable()             ## (what, data) -> what only the machine that runs this world can do or know, see Net._desk. Without one, as in tests, nothing happens
var dedicated := false             ## nobody plays on the machine that runs this world. Net says so
var save_name := ""                ## what it is saved under
var due := false                   ## something is done that nobody wants to do twice: Net saves at once
var hush := false                  ## nothing more is said to anybody by itself, see Net._process
var heir: Sim                      ## the garden after this one, once it is there: Net.pass_on takes everybody over
var good := {}                     ## `numbers` as they were in the last save, or as this world was begun or opened, see `mend`

static var strays = null ## what `cleaned` has dropped since, while tests see to it that no world of today writes what it would not take back
static var born = null   ## every world made since, while tests keep count of them, see tests/tidy.gd
func _init(s := 1, crew_i := 0, planet_n := 1, covenant_ := "") -> void:
	if born != null: born.append(weakref(self))
	seed = s; crew = crew_i; planet = planet_n; covenant = covenant_; rng.seed = s
	terrain = Terrain.clean(s); if terrain.nat.dug(): terrain.nat.dig_all(PackedInt32Array())   # another world on the same planet dug there
	spice = SpiceField.new(terrain, reserve_total(), promise().get("fields", [])); fac = Factory.new(self)
	for i in Data.ERGS.size(): claims.append(i == 0)
	difficulty = 1.0 + 0.35 * (planet - 1)
	storage = {plate = 100, gear = 10}
	for k in PARTS: add_part(k, load(PARTS[k]).new())
	good = numbers()
## What was promised before this garden began, one of `Data.COVENANTS`, or "" as in most.
var covenant := ""
func promise() -> Dictionary: return Data.COVENANTS.get(covenant, {})
func add_part(id: String, part: Part) -> void:
	part.s = self; part.id = id; parts[id] = part; _with.clear(); if _kept.get(id) is Dictionary: part.take(_kept[id])
	_kept.erase(id); mods_changed()
## The parts that have an answer of their own for one of the functions in Part, in their order. Most have none for most, and to ask all fifty of them took
## longer than what the few do. Tests take a part out of `parts` by hand, which is seen by how many there are.
func having(what: StringName) -> Array:
	if _with.get(&"") != parts.size(): _with = {&"": parts.size()}
	if not _with.has(what): _with[what] = parts.values().filter(func(q: Part): return _own(q.get_script(), what))
	return _with[what]
var _with := {}   ## function -> [Part], and "" -> how many parts there were
static var _owns := {}   ## script -> {function: how often, once for itself and once for every script it extends}
static func _own(script: Script, what: StringName) -> bool:
	if not _owns.has(script):
		var d := {}; for m in script.get_script_method_list(): d[StringName(m.name)] = d.get(StringName(m.name), 0) + 1
		_owns[script] = d
	return _owns[script].get(what, 0) > 1
## How much of something there is right now, 1 as always: what every part answers for a key in `Data.MODS`, multiplied.
func mod(key: String) -> float:
	if _mods.has(key): return _mods[key]
	if not key in Data.MODS: push_error("No such mod: " + key); return 1.0
	var k := 1.0; for q: Part in having(&"mod"): k *= q.mod(key)
	if key == "raids" and measure(key) <= 0.0: k = 0.0
	elif key == "build_cost": k = maxf(1.0, k) * measure("goods")   # nothing that passes makes it cheaper, or one could take down for more than was paid
	_mods[key] = k; return k
## A part calls this when one of its answers is another. Stores are only counted then, because what they hold is asked all the time.
func mods_changed() -> void:
	_mods.clear(); var k := mod("stores"); if k != _roomy: _roomy = k; _cap = hub_cap()
var _mods := {}; var _roomy := 1.0   ## answers of this tick, and the last one for "stores"
## The crew keeps the seventh day, see Sabbath: what works by itself stands still, and nothing comes upon them. `mod` answers 0 for most of
## it, this is for the rest. Whatever would begin something bad by itself, or lets a clock run towards it, asks this first.
func resting() -> bool: return parts.sabbath.phase == "rest"
## It rains, or what comes after the rain: this world ends, see Flood. No question is put any more that has nothing to do with it.
func ending() -> bool: return parts.flood.phase > 0
## Nothing new comes upon the crew by itself: it rests, or its world ends.
func calm() -> bool: return resting() or ending()
const HUSH := "Not today. The serpents rest too"
## Tells every part of something worth telling. who: a player's name or nobody. The names are in docs/architecture/happenings.md.
func happen(what: String, who := "", data := []) -> void:
	for q: Part in having(&"heard"): q.heard(what, who, data)
## The only place that decides whether one player may do to another what they did not ask for.
func may_prank(by: P, on: P) -> bool: return rules.pranks and by != on and (by.fair and on.fair or parts.games.both(by, on)) and by.dead <= 0.0 and on.dead <= 0.0
## How many items somebody can carry. Whoever has more already loses nothing.
func pack_max(p: P) -> int:
	var n := Data.PACK; for q: Part in having(&"pack_room"): n += q.pack_room(p)
	return n
## Can somebody else who is here help them, now or soon? Whoever has fallen cannot.
func has_friend(p: P) -> bool: return players.values().any(func(q: P): return q != p and q.dead <= 0.0)
## On their own feet, or over the shoulder of a friend who is: what goes for people on the ground can reach them.
func afoot(p: P) -> bool: return p.vehicle == 0 and p.worm == 0 and (p.on == 0 or p.on < 0 and players.has(-p.on) and afoot(players[-p.on]))
## On the ground or on the deck of the Behemoth, held by nothing: free to walk there, or where they fell. The numbers are those of `hold`.
static func stands(on_: int, place: int) -> bool: return on_ == 0 or on_ > 0 and place == WALKS
## Or at the head of a serpent, where sun and raiders reach them just as well. In the caverns and the clouds nothing does.
func exposed(p: P) -> bool: return p.worm != 0 or afoot(p) and not Data.apart(p.pos.x)
## How high the water stands there. On the road through it there is none.
func tide(at: Vector2) -> float: return -INF if parts.has("wonders") and parts.wonders.dry(at) else maxf(fac.water, terrain.level)
## Water over the head of a raider who stands there: they walk through it, but strike nobody from it.
func _over_head(at: Vector2) -> bool: return tide(at) - terrain.height(at.x, at.y) > Data.SWIM.head
## Whoever swims, or is anywhere above such water, is nobody to them. So no raid waits for somebody it cannot get at.
func _out_of_reach(p: P) -> bool: return afoot(p) and (p.anim & 31 == SWIMS or _over_head(p.p2()))
## Counted from one: a world begins on the morning of its first.
func day() -> int: return days + 1
## Who decides about the world: the host, on a dedicated server whoever is there longest.
func chief() -> P: return players.get(1, players.values()[0] if players else null)

static func _to_nobody(_m, _d, _p = 0) -> void: pass   # a function made on the spot would hold the world it was made in
## Its parts and it hold each other. A world that was only opened to look at it lets go of them, or it would stay in memory for good.
## So does every world that is over: about 10 MB each. What it told others with may hold it too.
func forget() -> void:
	for q: Part in parts.values(): q.s = null
	parts.clear(); _with.clear(); fac.sim = null; heir = null; emit = Sim._to_nobody; archive = Callable(); desk = Callable()

func crew_def() -> Dictionary: return Data.CREWS[crew]
func reserve_total() -> float: return Data.reserve(crew, planet, rules)
func cost_mul() -> float: return float(crew_def().cost)
func hub_cap() -> float:
	return fac.cap() * maxf(1.0, cost_mul()) * mod("stores")
func faith_boost() -> float: return (1.0 + minf(0.5, pilgrims() * 0.005)) * Data.psalm(psalms, "labour") * mod("machines")
var _pil := 0
func pilgrims() -> int: return _pil
func sunlight() -> float: return clampf(sin((clock - 0.25) * TAU) * 1.6, 0.0, 1.0) * (1.0 - storm * 0.7) * mod("sun")
## at: where it happened, if it is worth going there.
func warn(code: String, about := [], peer := 0, at := Vector2.INF) -> void: emit.call("warn", [code, about, at] if at.is_finite() else [code, about], peer)   ## a danger everybody has to see. `Warning` has the words
func toast(text: String, kind := "info", peer := 0, at := Vector2.INF) -> void: emit.call("toast", [text, kind, at] if at.is_finite() else [text, kind], peer)
func ach(id: String, peer := 0) -> void: if not parts.has("dev") or not (parts.dev.cheated or parts.dev.busy): emit.call("ach", id, peer)
## A deed that stays done: each of the crew hears of it once, also who comes later.
func deed(id: String) -> void: for p: P in players.values(): if not p.deeds.has(id) and not (parts.has("dev") and (parts.dev.cheated or parts.dev.busy)): p.deeds[id] = true; ach(id, p.peer)
func fx(name: String, p: Vector3, extra = 0) -> void: emit.call("fx", [name, p, extra], 0)
## The same, but not for the player who has shown it already.
func fx_others(name: String, p: Vector3, extra, peer: int) -> void: emit.call("fx", [name, p, extra], -peer if trust else 0)

# ---------------------------------------------------------------- economy
func deposit(item: String, n: int) -> int:
	var take := mini(n, int(_cap - storage.get(item, 0))); if take <= 0: return 0
	storage[item] = storage.get(item, 0) + take
	_obj("feed_hub", take if item == "plate" else 0); return take
## Gives back what the crew already owned. It never vanishes because the stores are full: they hold it above the limit until it is used.
func refund(items: Dictionary) -> void:
	for k in items: if items[k] > 0: storage[k] = storage.get(k, 0) + items[k]
var _cap := Data.BARE_CAP
var wrecks := {}                   ## number in Data.WRECKS -> [place, heading], or [] once it was brought home
## The headquarters that worlds from before 0.3 were given. Showcases and tests of large factories stand around it.
func old_hub() -> void: fac.add("hub", Vector2i(-3, -3), 0); _count_buildings()
## Where the crew lives: the shack, an old hub, or the landing.
func home() -> Vector2: var b := fac.home(); return b.center() if b else Vector2.ZERO
func _trade(peer: int) -> bool:
	if fac.trading(): return true
	toast("Raise a trade mast first", "bad", peer); return false
## type -> how many of them cost nothing: what came with the ark, and in worlds from before stations the first of each kind. Taken down, one is a gift again.
var gifts := {}
var brought: Array = []            ## types that came with the ark. They can do all they do, whether anybody here knows how to build them or not
var goals := []   ## [[kind, id, who chose it], ...]: what the crew saves up for, the first one now and the others after it, see Data.is_goal
var hoard := {}   ## item -> how many of it "All" in the market leaves in the stores, besides what the goals take
## The list with this goal added at the end, moved to the front (`first`) or taken out.
static func aimed(l: Array, g: Array, on: bool, first := false) -> Array:
	var rest := l.filter(func(q): return q[0] != g[0] or q[1] != g[1]); if not on: return rest
	if rest.size() < l.size(): return l.filter(func(q): return not q in rest) + rest if first else l
	return l + [g] if l.size() < Data.GOALS else l
func _reached(kind: String, id: String) -> void: if goals: goals = aimed(goals, [kind, id], false)
func goal_items(g: Array) -> Dictionary: return tech_items(g[1]) if g[0] == "tech" else cost_of(g[1]) if g[0] == "build" else Data.ware(g[1]).cost
## So many of a good are not for sale when somebody sells all of it.
func kept_back(item: String) -> int: return goals.reduce(func(n, g): return n + int(goal_items(g).get(item, 0)), int(hoard.get(item, 0)))
var gear := {}   ## name -> what this person made at a workshop, see Data.GEAR. "*" is what everyone has, from before there were workshops
## The station they stand at. If there is none within reach it says where to go and gives null.
func _at(p: P, type: String) -> Factory.B:
	var b := fac.station(type, p.p2()); var n: String = Data.BUILDINGS[type].name.to_lower()
	if b == null: toast("Build %s%s first" % ["" if type == "law" else "an " if n[0] == "a" else "a ", n], "bad", p.peer); return null
	var d := Factory.gap(b, p.p2()); if d > Factory.use(b) + (20.0 if trust else 0.0): toast("Go to the %s, %d m away" % [n, d], "bad", p.peer); return null   # a bad line never says no to someone who stands there
	b.timer = 5.0; return b
## Open ground for a delivery, as close to the wanted spot as it gets.
func _apron(want: Vector2) -> Vector2:
	var turns := Tracks.half("harvester", "").length() + 0.5
	for i in 160:
		var q := want + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; var free := terrain.is_rock(q.x, q.y); var t := Vector2i(floori(q.x * 0.5), floori(q.y * 0.5))
		for y in range(-3, 4): for x in range(-3, 4): var u := t + Vector2i(x, y); if fac.at(u) or fac.piece(u, 0) or fac.kept((Vector2(u) + Vector2(0.5, 0.5)) * Data.TILE): free = false
		for e: Ent in ents.values(): if e.pos.distance_to(q) < maxf(9.0, Tracks.half(e.kind, e.sub).length() + turns if e.kind != "airlifter" else 0.0): free = false   # each can turn on the spot, or whoever boards the one behind is stuck
		if free: return q
	return want

func depth(item: String) -> float: return float(Data.ITEMS[item].depth) * cost_mul() * (1.0 + Data.LEGEND_DEPTH * Data.legend(spice.extracted, spice.reserve)) * Data.psalm(psalms, "plenty") * mod("market") * parts.years.deep(item)
## What one is worth while nobody has sold any.
func value(item: String) -> float: return float(Data.ITEMS[item].value) * mod("price") * (mod("scales") if item == "tooth" else 1.0)
## How many times its value is paid just now, see the part `years`.
func season(item: String) -> float: return parts.years.season(item)
func price(item: String) -> float: return value(item) * season(item) * exp(-glut.get(item, 0.0) / depth(item))
func market_sell(item: String, n: int) -> float:
	var d := depth(item); var g: float = glut.get(item, 0.0); var v := value(item) * season(item)
	var gain := v * d * (exp(-g / d) - exp(-(g + n) / d))
	glut[item] = g + n; credits += gain; stats.earned = stats.get("earned", 0.0) + gain; stats.sold = stats.get("sold", 0) + n
	return gain

func extract(p: Vector2, want: float, radius: float) -> float:
	var n := spice.take(p, want, radius); if n > 0.0: stats.extracted = spice.extracted
	return n

## What there is of something to build, learn and make with: the stores, and what friends sent.
func stock(item: String) -> int: return storage.get(item, 0) + parts.harbour.yard.get(item, 0)
func stocks() -> Dictionary:
	var d := storage.duplicate(); for k in parts.harbour.yard: d[k] = stock(k)
	return d
func can_afford(items: Dictionary, solars := 0.0) -> bool:
	if parts.dev.gratis(): return true
	if credits < solars: return false
	for k in items: if stock(k) < items[k]: return false
	return true
## What is short of that price, for the player.
func missing(items: Dictionary, solars := 0.0) -> String:
	var l := []; var c := ceilf(solars - credits); if c > 0.0: l.append("1 talent" if c == 1.0 else "%s talents" % Data.fmt(c))
	for k in items: if stock(k) < items[k]: l.append("%s %s" % [Data.fmt(items[k] - stock(k)), Data.ITEMS[k].name.to_lower()])
	return "Missing: " + ", ".join(l)
## Whether the stores are short of that price, and the player is told of what.
func lacks(p: P, items: Dictionary, solars := 0.0) -> bool:
	if can_afford(items, solars): return false
	toast(missing(items, solars), "bad", p.peer); return true
func pay(items: Dictionary, solars := 0.0) -> void:
	if parts.dev.gratis(): return
	credits -= solars
	for k in items: storage[k] = storage.get(k, 0) - (items[k] - parts.harbour.spend(k, items[k]))   # what friends sent goes first
func tech_items(id: String) -> Dictionary: return Data.tech_items(id, crew, measure("goods"))
func offer(rank: int) -> Dictionary: return Data.offer(rank, crew, measure("goods"))
func psalm_items(id: String, had: int) -> Dictionary: return Data.psalm_items(id, had, crew, measure("goods"))
func tech_cost(id: String) -> float: return Data.tech_cost(id, crew) * mod("research")
## What the crew pays to build one.
func cost_of(type: String) -> Dictionary: return Data.scaled(Data.build_cost(type, gifts, covenant), mod("build_cost"))
## What taking something down gives back of its price: all that was paid where goods are cheaper than usual, and no more than the usual where they are dearer.
func kept() -> float: return minf(1.0, measure("goods"))
func back(cost: Dictionary) -> Dictionary: return Data.scaled(cost, kept())
func charter_cost(e: int) -> float: return Data.charter_cost(e, crew)
func has_tech(def: Dictionary) -> bool: return Data.knows(def, techs)
## Whether a machine may be told to make this.
func can_make(r: String) -> bool: return has_tech(Data.RECIPES[r]) or Data.RECIPES[r].machine in brought and not Data.RECIPES[r].has("writ")
func harv() -> Dictionary: return Data.HARVESTER[2 if techs.has("harvester3") else (1 if techs.has("harvester2") else 0)]
func count_ents(kind: String) -> int:
	var n := 0
	for e: Ent in ents.values(): if e.kind == kind and not Data.GIANTS.has(e.sub) and e.sub not in Data.LENT: n += 1
	return n
func _obj(id: String, n: float) -> void:
	if n <= 0.0 or objective >= Data.OBJECTIVES.size() or Data.OBJECTIVES[objective].id != id: return
	_obj_at(obj_n + n)
func _obj_at(n: float) -> void:
	var was := obj_n; obj_n = n
	if obj_n >= Data.OBJECTIVES[objective].goal:
		parts.tally.step(Data.OBJECTIVES[objective].id)
		credits += 15.0 * (objective + 1); fx("objective", Vector3.ZERO); _step_to(Data.step(put_off) if put_off != "" else objective + 1); put_off = ""; _obj_look()
	elif int(obj_n) != int(was): emit.call("obj", [objective, obj_n], 0)
## `put_off`: where the guide goes on after a step it came back to, or "".
func _step_to(i: int) -> void: objective = i; obj_n = 0.0; emit.call("obj", [objective, 0.0], 0)
## Looks at the world once a second: a step counts however and whenever it was done.
func _obj_look() -> void:
	if objective >= Data.OBJECTIVES.size(): return
	# With fewer fields the second charter comes later. Until then the guide leaves it out, and then it comes back to it.
	if promise().has("fields") and claims.count(true) < 2:
		var c := Data.step("charter"); var can: bool = level >= Data.charter_rank(promise().fields)
		if objective == c and not can: _step_to(c + 1)
		elif objective > c and can: put_off = Data.OBJECTIVES[objective].id; _step_to(c)
	var n := _done(Data.OBJECTIVES[objective].id); if n > obj_n: _obj_at(n)
func _done(id: String) -> float:
	match id:
		"reach":
			for p: P in players.values(): if spice.amount_at(p.p2()) > 0.05: return 1.0
			return float(spice.extracted > 0.0)
		"sift": return spice.extracted
		"deposit": return float(storage.get("raw_spice", 0) > 0 or stats.get("sold", 0) > 0)
		"sell": return float(stats.get("sold", 0) > 0)
		"ore": return 99.0 * int(fac.count.get("miner", 0) > 0)
		"shack", "mast", "study", "garage": return float(fac.count.get(id, 0) + fac.count.get("hub", 0) > 0)
		"room": return float(fac.has_room() or fac.count.get("hub", 0) > 0)
		"miner", "smelter": return float(fac.count.get(id, 0) > 0)
		"more": return float(fac.count.get("smelter", 0))
		"wreck": return float(wrecks.get(0, [0]).is_empty())
		"port": for b: Factory.B in fac.of("port"): if b.filter != "": return 1.0
		"belt": return float(fac.made.get("plate", 0) > 0)
		"wire", "steel", "circuit": return float(fac.made.get(id, 0))
		"gear": return float(fac.made.get("gear", 0))
		"tech_harvester": return float(techs.has("harvester"))
		"harvester": return float(stats.get("drove", 0))
		"pad": return stats.get("unloaded", 0.0)
		"power": return float(fac.count.get("turbine", 0) > 0)
		"refine": return float(fac.made.get("refined", 0))
		"lift": return float(stats.get("auto_sold", 0) > 0)
		"raid": return float(raids_won > 0 or measure("raids") <= 0.0 or promise().get("mods", {}).get("raids", 1.0) <= 0.0)   # none will ever come
		"stake": return float(stats.get("called", 0) > 0)
		"auto": return float(stats.get("autos", 0))
		"charter": return float(claims.count(true) > 1)
		"serpent": return float(parts.serpent.tamed or parts.keep.foes() < Data.PROPHECIES[-1].serpent)   # where no rank asks for it
		"captain": return float(not parts.keep.felled().is_empty() or parts.keep.foes() == 0)
		"squat", "house": return float(parts.strongholds.list.any(func(h): return (h.q.kind == Strongholds.SQUATTERS) == (id == "squat") and h.broken) or promise().get("mods", {}).get("raids", 1.0) <= 0.0)
	return 0.0

# ---------------------------------------------------------------- players
## `was`: who they were in the garden before this one. Then they are that again, and nothing is said about it: nobody has come.
func join(peer: int, name: String, id: Variant = "", was: P = null) -> P:
	var who := was.id if was else folk_key(id); if who != "": for o: P in players.values(): if o.id == who and o.peer != peer: leave(o.peer)   # their game crashed, and nobody had noticed yet
	var stayed: Dictionary = aboard.get(who, {}) if was == null else {}; aboard.erase(who)
	var p := P.new(); p.peer = peer; p.id = who; var had := players.values().filter(func(o: P): return o.peer != peer).map(func(o: P): return o.place); while p.place in had: p.place += 1
	var asked := _asked(name)
	p.name = was.name if was else _own_name(peer, asked, who, not stayed.is_empty())
	players[peer] = p; p.pos = _arrival(peer)
	if was:
		p.seq = was.seq; p.guise = was.guise; p.out = was.out; p.heard = was.heard; for q: Part in parts.values(): q.joined(p)
		return p
	if stayed:   # they never left: another machine has taken over
		for q: Part in parts.values(): q.joined(p)
		Passing.back(self, p, stayed); return p
	if players.size() > 1: toast(p.name + " joined the crew")
	p.asked = asked
	for q: Part in parts.values(): q.joined(p)
	happen("joined", p.name); return p
const REMEMBERED := ["adam", "eve", "noah", "moses", "ruth", "esther", "jonah", "solomon"]
## The deeds of coming here. `Net` calls it once they can be told anything: in `join` nobody hears them yet. Nothing for whoever only came back.
func greeted(peer: int) -> void:
	var p: P = players.get(peer); var tents: Tents = parts.get("tent"); if p and tents: tents.greeted(p)
	if p == null or p.asked == "": return
	if p.asked.to_lower() in REMEMBERED: ach("egg_name", peer); toast("The garden remembers that name.", "faith", peer)
	p.asked = ""; if players.size() >= 8: ach("eight")
## An id as a client sends it, or "" for anything that is not one.
static func hex_id(x: Variant) -> String:
	if not x is String or x.length() != 16: return ""
	for c: String in x: if not c in "0123456789abcdefABCDEF": return ""
	return x.to_lower()
## What the world keeps instead: a save gets passed on, and nobody can take a place with this. `salt` is a word of this world and
## of the gardens that come after it (`Flood.heir`), so that who comes back is known there too. From two saves of other worlds nobody sees that
## the same person played in both. Not the seed: people share those.
var salt := Crypto.new().generate_random_bytes(8).hex_encode()
func folk_key(id: Variant) -> String: var x := hex_id(id); var k := (salt + x).sha256_text().left(16); return kin.get(k, k) if x != "" else ""
## Whose word for themselves is one for this world alone, see "Who is who" in net.gd: what is made of it -> their `folk_key`. That is the same, except for
## those who came before there were such words. What is kept of them stays where it lies. A world of the site leaves this empty: there an account says who it is.
var kin := {}
## Somebody comes with such a word for the first time. Who was here before there were any has to be found by the name they asked for, and each of them only
## once. was: what they would have been called then, where that is known.
func claim(id: Variant, name: String, was := "") -> void:
	var k := folk_key(id); if k == "" or folk.has(k): return
	var free := folk.keys().filter(func(q): return not q in kin.values() and not players.values().any(func(p: P): return p.id == q)); free.reverse()
	var old: Array = [was] if was in free else free.filter(func(q): return folk[q][0].to_lower() == _asked(name).to_lower()); kin[k] = old[0] if old else k
## The mark of this world, for everybody to see. It stays the same in the gardens after this one, as `salt` does, and says nothing of it.
func mark() -> String: return ("mark" + salt).sha256_text().left(16)
static func _asked(name: String) -> String: var t := name.strip_escapes().strip_edges().left(20).strip_edges(); return t if t != "" else "Worker"   # no new line in a name: it stands in chat, toasts and the log of a server
var folk := {}   ## who was here: `folk_key` of their machine -> [name asked for, name given]. In the order they last came
const FOLK := 64
## How long everybody in `folk` has played in this world, and when they were last here: folk_key -> [seconds, seconds since 1970]. By the clock
## on the wall: a server rests while nobody is there, and the time of the world with it.
var stays := {}
var wall: Callable = Time.get_unix_time_from_system
## Whoever played here for an hour in all, however long ago.
func settled(k: String) -> bool: return stays.get(k, [0.0])[0] >= Data.FLOOD.played
## One of the crew, there or not: settled here, and seen within the last week.
func counts(k: String) -> bool: return settled(k) and wall.call() - stays[k][1] < Data.FLOOD.away
const DOUBT := 3600; var _behind := 0   ## seconds for which the clock has shown less than it once did
## A clock may be wrong. One that was far ahead has written times that never pass, so after an hour of play the earlier time is believed. Not at once:
## a machine that starts without the time says 1970 for a moment, and then everybody would seem long gone.
func _folk_second() -> void:
	var now: float = wall.call(); _behind = _behind + 1 if stays.values().any(func(r): return r[1] > now) else 0
	if _behind >= DOUBT: for r: Array in stays.values(): r[1] = minf(r[1], now)
	for p: P in players.values(): if folk.has(p.id): var r: Array = stays.get_or_add(p.id, [0.0, now]); r[0] += 1.0; r[1] = maxf(r[1], now); if r[0] >= Data.FLOOD.played and r[0] < Data.FLOOD.played + 1.0 and _another(p): grow(p.name)
## There is one kind of world. It begins with the numbers for one, `Data.CREWS[0]`, and gets those for a group the moment a second person has played in it
## for an hour, for good. Asked only at that moment: a world from before, in which several had their hour already, stays what somebody chose then.
## The same name twice is one person on another computer, unless both are here.
func _another(p: P) -> bool: return folk.keys().any(func(k: String): return k != p.id and settled(k) and (folk[k][0].to_lower() != folk[p.id][0].to_lower() or players.values().any(func(q: P): return q.id == k)))
## What is left and what was taken grow alike, so nobody is a step nearer to the next rank or farther from it.
func grow(who := "") -> void:
	if crew != 0: return
	var k: float = Data.CREWS[1].reserve / crew_def().reserve; crew = 1; _widen(k); _cap = hub_cap()
	emit.call("grown", [crew, k], 0); toast("%s is a stranger no more. The garden gives twice as much, and asks twice as much" % who if who != "" else "There are many of you. The garden gives twice as much, and asks twice as much", "faith"); happen("grown", who)
## What the machine behind this `folk_key` was called when it was last here: [name asked for, name given], or [] for one that was never here.
func known_as(k: String) -> Array: return folk.get(k, [])
## The name as asked for, or with a number if somebody here has it, in whatever letters. Beds, gear, votes and saves go by name.
## Who was here before under that name has the one they were given then. Names of people who are away are not kept for them. Who asks for another
## name than last time takes what is theirs along, see `_renamed`. Not who is `aboard`: nothing of theirs is touched until they come as anybody does.
func _own_name(peer: int, asked: String, who: String, aboard_ := false) -> String:
	var had := players.values().filter(func(p: P): return p.peer != peer).map(func(p: P): return p.name.to_lower()) + ["console"]; var name := asked; var n := 2   # as that the console of a server speaks, see Dev
	while name.to_lower() in had: var tail := " %d" % n; name = asked.left(20 - tail.length()).strip_edges() + tail; n += 1
	if who == "": return name
	var last := known_as(who); var was: Array = last if last else [asked, name]; var other: bool = was[0].to_lower() != asked.to_lower(); if other: was = [asked, name]
	if not was[1].to_lower() in had: name = was[1]   # taken today: theirs again next time
	folk.erase(who); folk[who] = last if other and aboard_ else was; if not stays.has(who): stays[who] = [0.0, wall.call()]
	if other and last and not aboard_: _renamed(last[1], was[1], who)
	for k: String in folk.keys().filter(func(q): return not settled(q)) + folk.keys().filter(settled):   # who counts stays, however many strangers come by. That many cannot be: each of them has played for an hour this week. And strangers go before anybody who ever had the hour, see `Flood._without`
		if folk.size() <= FOLK: break
		if k != who and not counts(k) and not players.values().any(func(p: P): return p.id == k): folk.erase(k); stays.erase(k); if kin.find_key(k) != null: kin.erase(kin.find_key(k))
	return name
## What was stored under the name `from` is `to`'s now, here and in every part, see `Part.renamed`. Shared: somebody else goes by `from`, so nothing
## is taken from under that name. "*" is what everybody has, and no name of anybody's.
func _renamed(from: String, to: String, who: String) -> void:
	if from == to or from == "*" or to == "*": return
	var low := from.to_lower(); var shared := players.values().any(func(p: P): return p.id != who and p.name.to_lower() == low) or folk.keys().any(func(k: String): return k != who and folk[k][1].to_lower() == low)
	if gear.has(from):
		var l: Array = gear.get(to, []).duplicate(); for k in gear[from]: if not k in l: l.append(k)
		gear[to] = l; if not shared: gear.erase(from)
	if not shared: Part.pass_on(beds, from, to); goals = goals.map(func(g): return [g[0], g[1], to] if g[2] == from else g)
	for q: Part in parts.values(): q.renamed(from, to, shared)
static func _known_folk(x: Variant) -> Dictionary:
	var r := {}; if x is Dictionary: for k in x: var v = x[k]; if hex_id(k) != "" and v is Array and v.size() == 2 and v[0] is String and v[1] is String: r[hex_id(k)] = [v[0], v[1]]
	return r
## A save that does not say it yet, or nothing one could believe: they count, from today on.
static func _known_stays(x: Variant, of: Dictionary) -> Dictionary:
	var r := {}; var fresh := [Data.FLOOD.played if not x is Dictionary else 0.0, Time.get_unix_time_from_system()]
	for k: String in of:
		var v: Variant = x.get(k, fresh) if x is Dictionary else fresh
		r[k] = [float(v[0]), float(v[1])] if v is Array and v.size() == 2 and v.all(func(n): return (n is float or n is int) and is_finite(n) and n >= 0.0) else [Data.FLOOD.played, fresh[1]]
	return r
## At the tent in the field if you wake there, else in your own bunk if you have one. Else beside the shack on the side of the first erg, so the spice is what you see.
func _arrival(peer: int) -> Vector3:
	var p: P = players.get(peer); var bed: Factory.B = fac.all.get(beds.get(p.name, 0)) if p else null
	var tents: Tents = parts.get("tent"); var tent: Factory.B = tents.wakes(p.name) if p and tents else null; if tent: return tents.beside(tent)
	if bed and bed.kind == "bed": var c := bed.center(); var y := fac.deck(Vector3(c.x, 0, c.y), -99.0); return _afloat(Vector3(c.x, (terrain.height(c.x, c.y) if is_nan(y) else y) + 0.7, c.y))   # the floor may be broken under it
	var out := Data.erg_center(0).angle(); var n := p.place if p else peer % Data.MAX_PLAYERS; var free := []; var any := []; var r := 16.0 if fac.count.get("hub", 0) else 10.0
	for i in 57:   # once round, to both sides by turns
		@warning_ignore("integer_division")
		var q := home() + Vector2.from_angle(out + (i + 1) / 2 * (0.11 if i % 2 else -0.11)) * r; if fac.kept(q): continue   # not into the trunk of a tree
		any.append(q); if _tile(q) == null and fac.piece(Vector2i((q * 0.5).floor()), 0) == null: free.append(q); if free.size() > n: break
	if free.size() > n: return _afloat(terrain.at(free[n]) + Vector3.UP)
	return _unbuilt(terrain.at(any[n % any.size()])) + Vector3.UP   # not into what is built there
func leave(peer: int) -> void:
	var p: P = players.get(peer); if not p: return
	for q: Part in parts.values(): q.left(p)
	_exit(p); let_go(p); holder_gone(-peer); refund(p.pack); if p.press != "": refund(Data.PRESS[p.press])
	toast(p.name + " left the crew"); players.erase(peer)

## Those for whom their place and what they carry is kept, while the machine that runs this world is another one than a moment ago: `folk_key` -> what
## `Passing.of` says of them. Whoever joins gets it back. Seconds until it goes to the stores, counted while anybody is here.
var aboard := {}; var _kept_t := 0.0
func _keep_second() -> void:
	_kept_t -= 1.0; if _kept_t > 0.0: return
	for r in aboard.values(): refund(Passing.goods(r))
	aboard = {}

## `peer`: who it is for. Without one the parts have nobody to greet.
func welcome(peer := 0) -> Dictionary:
	var p: P = players.get(peer); var hi := {}; if p: for q: Part in parts.values(): hi[q.id] = q.hello(p)
	var more := {}; if p and p.view: more.view = p.view; if p.vehicle and ents.has(p.vehicle): var e: Ent = ents[p.vehicle]; more.wheel = [e.id, e.pos, e.yaw, e.y]
	return more.merged({seed = seed, crew = crew, planet = planet, covenant = covenant, buildings = fac.save(), amt = spice.nat.amounts().to_byte_array().compress(FileAccess.COMPRESSION_ZSTD), extracted = spice.extracted,
		stats = slow_state(), obj = [objective, obj_n], looks = looks(), parts = hi})
## What everybody looks like, see Look. Who has not said so yet is not in it.
func looks() -> Dictionary:
	var r := {}; for p: P in players.values(): if p.guise: r[p.peer] = p.guise
	return r
func slow_state() -> Dictionary:
	var pr := {}
	for k in glut.keys() + (parts.years.moved() if parts.has("years") else []): pr[k] = snappedf(price(k), 0.001)
	var ps := []
	for p: P in players.values(): ps.append([p.peer, p.name, p.hp, p.pack, p.dead, p.shield_hp, 100.0, p.seq, p.press, snappedf(p.press_t, 0.1), p.fair])   # the 100.0: a free place, others read the ones behind it
	var ex := {}
	for q: Part in having(&"state"): var d := q.state(); if d: ex[q.id] = d
	var md := {}
	for k in Data.MODS: var m := mod(k); if m != 1.0: md[k] = m
	return {storage = storage, credits = credits, techs = techs.keys(), psalms = psalms, level = level, claims = claims, price = pr, gen = fac.gen, draw = fac.draw, sat = fac.sat, shares = fac.nat.shares(), clock = clock, storm = storm, omen = ceili(storm_in()),
		threat = threat, raid = parts.raids.told() if parts.has("raids") else raid, raid_t = raid_t, contracts = contracts, rep = rep, raids_won = raids_won, gifts = gifts, brought = brought, gear = gear, goals = goals, hoard = hoard, ext = spice.extracted, reserve = spice.reserve, left = spice.erg_left, time = time, cap = _cap, pil = _pil, made = fac.made,
		players = ps, won = raids_won, done = finished, parts = ex, rules = rules, mods = md}

func request(peer: int, act: String, a: Array) -> void:
	var p: P = players.get(peer); if not p: return
	p.seq += 1
	if not Wire.sane(a): return
	if p.dead > 0.0 and act in ["attack", "took", "enter", "mount", "deposit", "withdraw", "launch"]: return
	if parts.games.refuses(p, act, a): return
	match act:
		"here": pass   # Net's, see `_deaf`
		"look": var g := Look.clean(a[0]); if g != p.guise: p.guise = g; emit.call("look", [peer, g], -peer)
		"build": _build(p, a[0], a[1], a[2], false, false, a[3] if a.size() > 3 else 1, a.slice(4))
		"line":
			var no := ""; for t in (a[1] as Array).slice(0, 80): if no == "": no = fac.holder((Vector2(t[0]) + Vector2(0.5, 0.5)) * Data.TILE)
			if no: toast(no, "bad", peer)   # once, not for every tile
			for t in (a[1] as Array).slice(0, 80):   # a third value: the stream goes under something there, by a burrow of that tier, see Dive
				if not (_build(p, "tunnel", t[0], t[1], true, false, t[2]) if t.size() > 2 else _build(p, a[0], t[0], t[1], true, false, a[2] if a.size() > 2 else 1, a.slice(3))): break
		"remove":
			var b: Factory.B = fac.all.get(a[0]); var no: String = parts.undo.dismantle(p, b) if b else ""; if no != "": toast(no, "bad", peer)
			elif b and b.type not in ["hub", "hatch"]: happen("removed", p.name, [b.type])
		"recipe":
			var b: Factory.B = fac.all.get(a[0]); if b and b.kind != "port" and b.recipe == str(a[1]): _upd(b, p); return   # the same again: it goes on
			var had: Dictionary = Factory.goods(b) if b and b.kind != "port" else {}
			if b and fac.ask_recipe(b, a[1], can_make):
				if b.kind != "port": refund(had); b.out = {}   # what is done of the old kind would lie there for ever
				_upd(b, p)
		"filter":
			var b: Factory.B = fac.all.get(a[0]); if b and fac.ask_filter(b, a[1]): _upd(b, p)
		"rotate":
			var b: Factory.B = fac.all.get(a[0]); if b and Factory.turns(b): fac.set_rot(b, (b.rot + 1) % 4)
			if b: _upd(b, p)   # also when it stays as it is: their own machine may have turned it already
		"research": _research(p, a[0])
		"psalm": _psalm(p, str(a[0]))
		"use": var b: Factory.B = fac.all.get(a[0]); if b and b.kind == "station" and Factory.gap(b, p.p2()) < 26.0: b.timer = 5.0   # somebody works at it, for everyone to see
		"charter":
			var e: int = a[0]
			if e > 0 and e < claims.size() and not claims[e] and level >= Data.ERGS[e].level and credits >= charter_cost(e) and spice.bears(e):
				credits -= charter_cost(e); claims[e] = true; spice.set_claims(claims); toast("Charter signed: " + Data.ERGS[e].name, "good", 0, Data.erg_center(e)); fx("charter", terrain.at(Data.erg_center(e))); parts.wrath.chartered(e)
		"sell" when a.size() > 1:   # with one number it is the Tower's, and about a friend: see the part `carry`
			var n: int = mini(a[1], storage.get(a[0], 0) - (kept_back(a[0]) if a.size() > 2 and a[2] else 0)); if not _trade(peer): return   # the third: only what is to spare
			if n > 0:
				storage[a[0]] -= n; var g := market_sell(a[0], n); toast("Sold %d %s for %s" % [n, Data.ITEMS[a[0]].name.to_lower(), Data.fmt(g)], "good", peer); ach("first_sale"); _obj("sell", 1); happen("sold", p.name, [g])
				if n == 1 and a[0] == "raw_spice": ach("one_grain", peer)
		"buy":
			if not _trade(peer) or a.size() < 2 or not a[1] is int: return   # nobody buys half of one
			var c: float = Data.ITEMS[a[0]].value * Data.BUY_MARKUP * a[1] if a[0] in Data.BUYABLE and a[1] > 0 else INF
			if credits >= c and storage.get(a[0], 0) + a[1] <= _cap: credits -= c; storage[a[0]] = storage.get(a[0], 0) + a[1]
			else: toast("Cannot buy that much", "bad", peer)
		"deposit":
			if fac.store_near(p.p2()) and p.load() > 0:
				var n := 0; var left := {}
				for k in p.pack: var took := deposit(k, p.pack[k]); n += took; if p.pack[k] > took: left[k] = p.pack[k] - took
				p.pack = left; if n == 0: toast("Your stores are full of what you carry", "bad", peer); return
				parts.multitude.put(p); toast("Unloaded %d items" % n + ("" if left.is_empty() else ". No room for %d" % p.load()), "good", peer); _obj("deposit", 1)
		"withdraw":
			if fac.store_near(p.p2()):
				var n := mini(a[1], mini(storage.get(a[0], 0), pack_max(p) - p.load())); if n > 0: storage[a[0]] -= n; p.pack[a[0]] = p.pack.get(a[0], 0) + n; parts.multitude.took(p, a[0], n)
		"harvester": _buy_harvester(p)
		"behemoth", "leviathan": _buy_giant(p, act)
		"lifter": var e: Ent = ents.get(int(a[0])) if a.size() > 0 else null; if e and Data.GIANTS.has(e.sub): _call_lifter(e)
		"hook": _hook(p, ents.get(int(a[0])))
		"drop": _set_down(p)
		"thopter": buy_flyer(p, act, Data.THOPTER, "wheel of eyes")
		"enter":
			var e: Ent = ents.get(a[0])
			var folded: bool = e != null and e.kind in Data.FLIES and mod("flight") <= 0.0; if folded: toast("Nobody can fly now", "bad", peer)
			var busy: Ent = lifted() if e and e.kind == "airlifter" and not folded else null; if busy: toast("The cherub is busy with the %s" % busy.sub, "bad", peer)
			if e and e.kind in Data.DRIVEN and e.sub not in Data.LENT and not folded and busy == null and e.state not in ["out", "land"] and (e.state != "away" or e.kind == "harvester") and e.driver == 0 and p.vehicle == 0 and p.on == 0 and e.pos.distance_to(p.p2()) < (40.0 if trust else 11.0) + (20.0 if Data.GIANTS.has(e.sub) or e.kind == "airlifter" else 0.0):
				holder_gone(-peer); e.driver = peer; e.auto = false; p.vehicle = e.id; p.steer = Vector3(e.pos.x, e.y, e.pos.y); p.steer_yaw = e.yaw; emit.call("drive", [e.id, e.pos, e.yaw, e.id, p.seq], peer)
				if e.kind == "harvester": ach("first_harvester", peer); stats.drove = 1
				elif e.kind == "thopter": ach("thopter", peer)
			else: emit.call("drive", [0, Vector2.ZERO, 0.0, a[0], p.seq], peer)
		"exit":
			var e: Ent = ents.get(p.vehicle); if trust and e and e.driver == peer and e.lift <= 0.0 and a.size() > 2: e.pos = (a[0] as Vector2).limit_length(1300.0); e.y = clampf(a[1], -Wire.FAR, Wire.FAR); e.yaw = a[2]
			_exit(p)
		"tow":
			var e: Ent = ents.get(a[0])
			if e and e.kind == "wreck" and p.vehicle == 0 and e.pos.distance_to(p.p2()) < (40.0 if trust else 14.0):
				if e.hopper: e.hopper = 0.0; fx("hook", terrain.at(e.pos), e.id)
				else:
					var h := _tug(e.pos)
					if h == null: toast("Bring a harvester closer", "bad", peer)
					else: h.auto = false; h.state = "idle"; e.hopper = float(h.id); fx("hook", terrain.at(e.pos), e.id); parts.wrath.hooked(e)
		"auto":
			var e: Ent = ents.get(a[0])
			if e and e.kind == "harvester" and e.sub not in Data.LENT and e.state != "out":
				if not techs.has("autopilot"): toast("Research the %s first" % Data.TECHS.autopilot.name.to_lower(), "bad", peer); return
				if e.driver == peer: _exit(p)
				self_drive(e, not e.auto)
		"attack": _player_attack(p, a[0], a[1], a[2] if a.size() > 2 else [], a[3] if a.size() > 3 and a[3] is Array else null, a[4] if a.size() > 4 else 1, a[5] if a.size() > 5 else -1)
		"took": take_hit(p, clampf(a[0], 0.0, 400.0), a[1], a[2], a[3])
		"mount":   # no serpent of the grass carries anybody, see Brood
			for e: Ent in ents.values():
				if e.kind == "worm" and (Brood.ours(e.sub) or e.sub == "young") and parts.brood.answers(p, e) and e.state in ["circle", "ride"] and has_gear(p, "hooks") and e.driver == 0 and p.on == 0 and held_by(-peer).is_empty() and e.pos.distance_to(p.p2()) < (60.0 if trust else 24.0) * Brood.girth(e.sub) and (a.is_empty() or a[0] == e.id):
					e.driver = peer; e.state = "ride"; e.t = 0.0; p.worm = e.id; p.vehicle = 0; p.steer = Vector3(e.pos.x, 0.0, e.pos.y); p.steer_yaw = e.yaw; emit.call("ride", [e.id, e.id, p.seq], peer); ach("worm_ride", peer); stats.rides = stats.get("rides", 0) + 1; happen("worm_ridden", p.name); break
			if p.worm == 0 and a.size() > 0: emit.call("ride", [0, a[0], p.seq], peer)
		"dismount": _dismount(p)
		"leave_seat": if p.on > 0 and not in_belly(p) and not parts.flood.keeps(p): let_go(p)
		"seated": _held(p)
		"thump" when calm(): toast(HUSH, "info", peer)
		"thump":
			var b: Factory.B = fac.all.get(a[0]); if b and b.kind == "thumper": b.timer = Data.DRUM_TIME; b.data.call = 0; b.hp = b.maxhp; happen("horn", p.name); parts.brood.horn(p, b.center())
		"launch": fx_others("launch", p.pos, 0, peer); ach("catapult", peer)
		"landed": if a[0] > 150.0: ach("catapult_far", peer)
		"accept": var i := _offer(a); if i >= 0 and not contracts[i].on: contracts[i].on = true; contracts[i].left = 1200.0
		"deliver": _deliver(p, _offer(a))
		"gift":
			if a.size() == 1 and a[0] is int and a[0] >= 0 and a[0] < 4: parts.wrath.gift(p, a[0])
		"shield":
			if a[0] and mod("halo") <= 0.0: toast("Halos do not work now", "bad", peer); return
			p.shield = a[0] and has_gear(p, "shield"); if a[0] and not p.shield and techs.has("shield"): toast("Make a halo at a carpenter's shop first", "bad", peer)
		"craft": _craft(p, str(a[0]))
		"press":
			var k := str(a[0]); if p.press != "" or not Data.PRESS.has(k) or fac.store_near(p.p2(), 20.0 if trust else 0.0) == null: return
			if not can_afford(Data.PRESS[k]): toast("Not enough materials", "bad", peer); return
			pay(Data.PRESS[k]); p.press = k; p.press_t = Data.PRESS_TIME
		"goal", "goal_first":
			if a.size() < 2 or not Data.is_goal(a[0], a[1]) or a[0] == "tech" and techs.has(a[1]): return
			var had := goals.size(); goals = aimed(goals, [str(a[0]), str(a[1]), p.name], act == "goal_first" or a.size() < 3 or a[2] == true, act == "goal_first")
			if goals.size() > had and players.size() > 1: toast("%s set a goal: %s" % [p.name, Data.goal_name(a[0], a[1])])
			elif goals.size() == Data.GOALS and not goals.any(func(g): return g[0] == a[0] and g[1] == a[1]): toast("The crew has %d goals already" % had, "bad", peer)
		"hoard":
			if a.size() < 2 or not Data.ITEMS.has(a[0]) or not a[1] is int: return
			var k := str(a[0]); hoard[k] = clampi(a[1], 0, Data.HOARD_MOST); if hoard[k] == 0: hoard.erase(k)
		"mend": _mend(p)
		"bed": var b: Factory.B = fac.all.get(a[0]); if b and b.kind == "bed": sleeps(p.name, b.id); toast("You will wake here", "good", peer); parts.years.slept(p)
		"egg": if String(a[0]).begins_with("egg_") and Data.ACHIEVEMENTS.has(a[0]): ach(a[0], peer)
		"chat": emit.call("chat", [p.name, String(a[0]).left(160)], 0)
		"fair": if a and a[0] is bool: p.fair = a[0]; p.out = not p.fair; _end_pranks()
		"rule":
			if a.size() < 2 or not rules.has(a[0]) or not _rule_fits(a[0], a[1]) or rules[a[0]] == a[1]: return
			if p != chief(): toast("Only %s can change the rules" % chief().name, "bad", peer); return
			_rule(a[0], a[1]); toast("%s: %s" % [Data.MEASURES[a[0]].name, a[1]] if Data.MEASURES.has(a[0]) else Data.RULE_SAID[a[0]][int(a[1])]); _end_pranks()
		"finale": pass
		_: if not parts.values().any(func(q: Part) -> bool: return q.request(p, act, a)): Note.warn("SIM", "nobody took the request '%s'" % act.left(32))

func gift_cost() -> float: return snappedf(200.0 * pow(2.1, minf(level, 12)) * cost_mul(), 10.0)
func _upd(b: Factory.B, by: P = null) -> void: emit.call("bupd", [b.id, b.rot, b.hp, b.recipe, b.filter, by.peer if by else 0, by.seq if by else 0], 0)

## `piece`: part of a room, which is paid for and told of as one.
func _build(p: P, type: String, pos: Vector2i, rot: int, quiet := false, piece := false, tier: Variant = 1, set_up: Array = []) -> bool:
	if not Data.BUILDINGS.has(type) or type in ["hub", "hatch"]: return false   # neither is built by anybody
	if type == "room": return _build_room(p, pos, rot)
	var def: Dictionary = Data.BUILDINGS[type]
	if not has_tech(def) and not gifts.has(type) or not parts.trowel.may(type, tier): return false
	var c: Vector2 = (Vector2(pos) + Vector2.ONE * def.size * 0.5) * Data.TILE
	if c.distance_to(p.p2()) > (170.0 if quiet else 60.0): return false
	var there := fac.at(pos); if there and there.type == type and there.kind == "belt":   # drawn over again: it turns, for nothing
		if there.rot != posmod(rot, 4): var was := there.rot; fac.set_rot(there, posmod(rot, 4)); _upd(there, p); parts.undo.turned(p, there, was, quiet)
		return true
	if quiet and type == "track" and there and there.kind == "track": return true   # a line goes on over what lies there, that is how tracks cross
	var why := fac.can_place(type, pos, rot)
	if why != "":
		if not quiet: toast(why, "bad", p.peer)
		return quiet
	var list_price := {} if piece else Data.tile_cost(type, pos, cost_of(type), covenant) if tier == 1 else Data.scaled(Tiers.price(type, tier, covenant), mod("build_cost"))
	var bill := fac.bill(type, pos, list_price, covenant, kept()); var cost: Dictionary = bill[0]
	var old: Array = fac.of(def.kind).duplicate() if def.get("one", false) else []   # what the crew has one of moves, and the old one gives its price back
	if not can_afford(outlay(type, cost)): toast("Not enough materials", "bad", p.peer); return false
	for o: Factory.B in old: take_down(o)
	if there and there.kind == "belt" and Factory.given(there): gifts[there.type] = gifts.get(there.type, 0) + 1   # as if it was taken down
	pay(cost); refund(bill[1]); var b := fac.add(type, pos, posmod(rot, 4)); if gifts.has(type):
		fac.present(b); gifts[type] -= 1; if gifts[type] < 1: gifts.erase(type)
	fac.set_up(b, set_up, can_make)
	emit.call("badd", [b.id, type, pos, b.rot, b.hp, b.recipe, b.filter], 0)
	if b.kind == "bed": sleeps(p.name, b.id)
	elif b.kind == "tent": parts.tent.pitched(p, b)
	_clear_ruin(type, pos, b.rot); _built(b); parts.trowel.set_tier(b, tier); parts.undo.built(p, b, cost, quiet, there if b.kind == "belt" or type == "beacon" else null, bill[1]); if not piece: _reached("build", type); happen("built", p.name, [type])
	if b.kind == "thumper" and calm(): toast(HUSH, "info", p.peer)
	elif b.kind == "thumper": parts.brood.horn(p, b.center())
	return true
## What building one costs: of what the crew has one of, the one that stands gives its price back.
func outlay(type: String, cost: Dictionary) -> Dictionary:
	if not Data.BUILDINGS[type].get("one", false): return cost
	var r := cost.duplicate(); for o: Factory.B in fac.of(Data.BUILDINGS[type].kind): var had := back(Factory.worth(o, covenant)); for k in had: r[k] = r.get(k, 0) - had[k]
	return r
## Every piece that is not there yet, paid for as one.
func _build_room(p: P, pos: Vector2i, rot: int) -> bool:
	var why := fac.can_place("room", pos, rot); if ((Vector2(pos) + Vector2(1.5, 1.5)) * Data.TILE).distance_to(p.p2()) > 60.0: return false
	var cost := fac.kit_cost(pos, rot, mod("build_cost")); if why == "" and not can_afford(cost): why = "Not enough materials"
	if why != "": toast(why, "bad", p.peer); return false
	pay(cost); var k_ := minf(1.0, mod("build_cost")); var whole_cost := fac.kit_cost(pos, rot, k_)   # the whole price now. What failed is still missing afterwards
	for q in Factory.kit(pos, rot): if not fac.shell.has(Factory.key(q[0], q[1], q[2])): _build(p, q[0], q[1], q[2], false, true)
	var gone := fac.kit_cost(pos, rot, k_); for k in gone: whole_cost[k] -= gone[k]
	var paid := Data.scaled(whole_cost, maxf(1.0, mod("build_cost"))); for k in paid: cost[k] -= paid[k]
	refund(cost)   # what was charged for the pieces that failed
	parts.undo.room(p, paid)
	_reached("build", "room"); happen("built", p.name, ["room"]); return true

## Gives back what it cost and what lay in it. Why it has to stay, or "". Nobody takes down the hub or a hatch.
func take_down(b: Factory.B) -> String:
	if fac.held(b) != "": return fac.held(b)
	if b.kind == "shaft" and parts.caverns.needed(b): return "Somebody is still down there"
	if b.type == "track" and fac.rails.over(b.pos.x, b.pos.y): return "%s stands on it" % parts.chariots.of(fac.rails.over(b.pos.x, b.pos.y)).get("name", "")
	if b.type in ["hub", "hatch"]: return ""
	if Factory.given(b): gifts[b.type] = gifts.get(b.type, 0) + 1
	refund(back(Factory.worth(b, covenant))); refund(Factory.goods(b)); _kill_building(b, false); if b.type == "temple": parts.temple.undone()
	return ""

## `count` off: whoever builds many at a time counts once, after the last of them.
func _built(b: Factory.B, count := true) -> void:
	match b.kind:
		"belt": ach("first_belt")
		"statue": ach("statue"); toast("The Colossus stands. Very humble.", "faith")
	if b.kind == "thumper" and calm(): b.timer = 0.0
	if b.type == "worm_pen": ach("worm_pen"); fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, -Data.PEN.empty, 0]))   # its worm moves in with the first feed, until then nothing can starve
	if b.kind == "belt" and fac.belts >= 500: ach("belts_500")
	if b.kind in ["shaft", "pillar", "hoist"]: parts.caverns.built(b)
	if count: _count_buildings()
func _count_buildings(known := true) -> void:
	_pil = parts.land.pilgrims() + parts.multitude.home; _cap = hub_cap(); if known and _pil >= 50: ach("pilgrims")
## While this is a list, whoever is taken down is only written into it: whoever made it one tells everybody of all of them together, and looks after the roofs. See `Undo.clear`.
var as_one: Variant = null
## Everybody hears of many new buildings at once. rows: [id, type, tile, rot, recipe, filter]. higher: [id, tier] of those that are not of the first.
func tell_many(rows: Array, higher := []) -> void:
	if rows: var raw := var_to_bytes(rows); emit.call("blay", [raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()], 0); _count_buildings()
	if higher: parts.trowel._said(higher)   # after they are told of, so that there is something to raise
func _kill_building(b: Factory.B, violent := true) -> void:
	if violent and b.type not in ["worm_pen", "thumper", "tent"]: _to_rubble([b.type, b.pos, b.rot, b.recipe, b.filter, b.center(), b.tier, b.id])
	fac.remove(b)
	if as_one == null or b.type == "beacon": emit.call("bdel", [b.id, violent], 0); _count_buildings()
	else: as_one.append(b.id)
	if b.kind in ["shaft", "pillar", "hoist"]: parts.caverns.gone(b)
	if b.type == "beacon": var o := fac.add("track", b.pos, 0); emit.call("badd", [o.id, o.type, o.pos, o.rot, o.hp, "", ""], 0)   # it stood on one
	if violent:
		stats.lost = stats.get("lost", 0) + 1; if not raid.is_empty(): raid.lost = raid.get("lost", 0) + 1
		happen("lost", "", [b.type]); if b.type == "worm_pen": _rogue(b.center())
	if as_one == null and b.kind == "shell" and b.def.layer == 2: for r in fac.falling(): _kill_building(r, violent); if not violent: refund(back(Factory.worth(r, covenant)))

# ---------------------------------------------------------------- mending
var ruins: Array = []              ## what raiders and worms broke: [type, tile, rot, recipe, filter, centre, tier, id]. The last two are missing in older worlds. Never two on the same ground: what broke last counts. Clients hear of it from the part `damage`
var wrecked := 0                   ## counts every change of that list
var _rubble := {}; var _rubble_n := -1 ## [type, tile, rot] of each of them, and how many there were when that was written down
var _under := {}                   ## the ground each lies on, see `_ground` -> its [type, tile, rot]
func _lying() -> Dictionary:
	if _rubble_n != ruins.size(): _rubble = {}; _under = {}; _rubble_n = ruins.size(); for r in ruins: _lay(r)
	return _rubble
func _lay(r: Array) -> void: var k := [r[0], r[1], r[2]]; _rubble[k] = true; for c in _ground(r[0], r[1], r[2]): _under[c] = k
## What a building takes up for itself: its tiles, or its place in a room. A lamp shares its tile with the track under it.
static func _ground(type: String, pos: Vector2i, rot: int) -> Array:
	var d: Dictionary = Data.BUILDINGS[type]; if d.kind == "shell": return [Factory.key(type, pos, rot)]
	if type == "beacon": return [Vector3i(pos.x, pos.y, -1)]
	var n: int = d.get("size", 1); return range(n * n).map(func(j): return pos + Vector2i(j % n, j / n))
## Whatever lay there before was built over, so it is forgotten: else a stream laid another way since would come back as it ran at first.
func _to_rubble(r: Array) -> void:
	_lying(); for c in _ground(r[0], r[1], r[2]): var o: Array = _under.get(c, []); if o: _clear_ruin(o[0], o[1], o[2])
	ruins.append(r); _lay(r); _rubble_n = ruins.size(); wrecked += 1
	if ruins.size() > Data.RUINS.most: _clear_ruin(ruins[0][0], ruins[0][1], ruins[0][2])
var beds := {}                     ## name -> id of the bunk they wake in
## Makes a bed theirs, and with that they no longer wake at the tent in the field.
func sleeps(name: String, id: int) -> void: beds[name] = id; parts.tent.leave(name)
func _clear_ruin(type: String, pos: Vector2i, rot: int) -> void:
	var k := [type, pos, rot]; if not _lying().erase(k): return
	for c in _ground(type, pos, rot): if _under.get(c) == k: _under.erase(c)
	for i in range(ruins.size() - 1, -1, -1): if ruins[i][0] == type and ruins[i][1] == pos and ruins[i][2] == rot: ruins.remove_at(i)
	_rubble_n = ruins.size(); wrecked += 1
## What raising one of `ruins` again costs.
static func mend_cost(r: Array, covenant_ := "", kept_ := 1.0) -> Dictionary:
	var tier: int = r[6] if r.size() > 6 else 1; return Factory.part(Data.scaled(Tiers.price(r[0], tier, covenant_) if tier > 1 else Data.tile_cost(r[0], r[1], Data.cost_in(r[0], covenant_), covenant_), kept_), Data.MEND)
const HELD := "Others hold the ground it stood on"; const POOR := "Not enough materials"
## Pays for one of `ruins` and raises it as it was, or says why not. It gets its old number back: by that burrows know which of them belong together. One in whose place something else stands by now is forgotten.
func raise_ruin(r: Array, share := 1.0) -> String:
	if fac.holder((Vector2(r[1]) + Vector2.ONE * int(Data.BUILDINGS[r[0]].get("size", 1)) * 0.5) * Data.TILE) != "": return HELD   # it waits until the ground is free again
	var no := fac.can_place(r[0], r[1], r[2])
	if no != "":
		if Data.BUILDINGS[r[0]].get("layer", -1) != 1 and (r[0] != "beacon" or fac.at(r[1])): _clear_ruin(r[0], r[1], r[2])   # a roof may only be waiting for its wall, a lamp for its track
		return no
	var c := mend_cost(r, covenant, kept() * share); if not can_afford(c): return POOR
	pay(c); _clear_ruin(r[0], r[1], r[2]); var id: int = r[7] if r.size() > 7 else 0; var b := fac.add(r[0], r[1], r[2], 0 if fac.all.has(id) else id); parts.land.clear([id]); if r[3] != "": fac.set_recipe(b, r[3])
	if r[4] != "": fac.set_filter(b, r[4])
	emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter], 0); if r.size() > 6 and r[6] > 1: parts.trowel.set_tier(b, r[6])
	_count_buildings(); if b.kind in ["shaft", "pillar", "hoist"]: parts.caverns.built(b)
	return ""
static func hurt_cost(b: Factory.B, covenant_ := "", kept_ := 1.0) -> Dictionary: return Factory.part(Data.scaled(Factory.price(b, covenant_), kept_), Data.MEND * (1.0 - b.hp / b.maxhp))
## Mends one that stands and is damaged, or says why not.
func mend_one(b: Factory.B, share := 1.0) -> String:
	var c := hurt_cost(b, covenant, kept() * share); if not can_afford(c): return POOR
	pay(c); b.hp = b.maxhp; _upd(b); return ""
## Puts right everything within reach that the stores can pay for: rebuilds what was broken, then mends what is damaged.
func _mend(p: P) -> void:
	var up := 0; var fixed := 0; var spent := {}; var short := false; var barred := false; var far: float = parts.callings.gift(p, "mend"); var share: float = parts.callings.gift(p, "thrift")
	var order := func(r: Array) -> int: return {0: 0, 2: 1, 1: 2}.get(Data.BUILDINGS[r[0]].get("layer", -1), 4 if r[0] == "beacon" else 3)   # a lamp stands on track
	var near := ruins.filter(func(r): return (r[5] as Vector2).distance_to(p.p2()) < far); near.sort_custom(func(x, y): return order.call(x) < order.call(y))
	for r in near:
		var c := mend_cost(r, covenant, kept() * share)
		match raise_ruin(r, share):
			"": up += 1; for k in c: spent[k] = spent.get(k, 0) + c[k]
			HELD: barred = true
			POOR: short = true
	for b: Factory.B in fac.all.values():
		if b.hp >= b.maxhp * 0.98 or b.center().distance_to(p.p2()) > far: continue
		var c := hurt_cost(b, covenant, kept() * share); if mend_one(b, share) != "": short = true; continue
		fixed += 1; for k in c: spent[k] = spent.get(k, 0) + c[k]
	if up + fixed == 0: toast("Not enough materials to mend" if short else "Others hold the ground it stood on" if barred else "Nothing here needs mending", "bad" if short or barred else "info", p.peer); return
	parts.callings.learn(p, "smith", up * 2.0 + fixed); var t := []; if up: t.append("%d rebuilt" % up)
	if fixed: t.append("%d mended" % fixed)
	var bill := []; for k in spent: if spent[k] > 0: bill.append("%d %s" % [spent[k], Data.ITEMS[k].name.to_lower()])
	toast(", ".join(t) + (" for " + ", ".join(bill) if bill else ""), "good", p.peer)
func hurt_building(b: Factory.B, n: float) -> void:
	if b.def.get("safe", false) or not fac.all.has(b.id): return   # a roof may have come down with its wall a moment ago
	b.hp -= n
	if b.kind == "hub" and b.hp < 1.0:
		b.hp = b.maxhp * 0.5; var lost := credits * 0.08; credits -= lost; toast("Home ransacked: %s talents lost" % Data.fmt(lost), "bad"); _end_raid(false); return
	if b.hp <= 0.0: _kill_building(b)
	else: fac.struck[b.id] = b

func _research(p: P, id: String) -> void:
	if techs.has(id) or not Data.TECHS.has(id) or level < Data.TECHS[id].level: return
	if not _at(p, "study"): return
	var it := tech_items(id)
	var c: float = tech_cost(id) * parts.callings.gift(p, "learn"); if not can_afford(it, c): toast("Not enough talents or materials", "bad", p.peer); return
	pay(it, c); techs[id] = true; _reached("tech", id)
	toast("Learned " + Data.TECHS[id].name + (". Make it at a carpenter's shop" if Data.GEAR.has(id) else "") if players.size() < 2 else "%s learned %s" % [p.name, Data.TECHS[id].name], "good"); fx("research", Vector3.ZERO, id); happen("research", p.name, [id])

func _psalm(p: P, id: String) -> void:
	if not Data.PSALMS.has(id) or level < Data.PSALMS[id].level or not _at(p, "study"): return
	var had: int = psalms.get(id, 0); var it := psalm_items(id, had); var c := Data.psalm_cost(id, had, crew)
	if not can_afford(it, c): toast("Not enough talents or materials", "bad", p.peer); return
	pay(it, c); psalms[id] = had + 1; toast("%s, verse %d" % [Data.PSALMS[id].name, had + 1], "good"); fx("research", Vector3.ZERO, id)

func _buy_harvester(p: P) -> void:
	var n := count_ents("harvester"); var c := Data.harvester_price(n, crew) * cost_mul()
	if not techs.has("harvester") or n >= int(crew_def().fleet): return
	var b := _at(p, "garage"); if b == null: return
	if not can_afford(Data.HARVESTER_COST, c): toast("A harvester costs %s talents, %d plates, %d gearsets" % [Data.fmt(c), Data.HARVESTER_COST.plate, Data.HARVESTER_COST.gear], "bad", p.peer); return
	pay(Data.HARVESTER_COST, c); _reached("buy", "harvester"); var e := spawn("harvester", Vector2.ZERO); e.maxhp = 600; e.hp = 600; e.state = "idle"; _roll_out(e, b)
	toast("Your harvester rolls out of the ark" if e.state == "out" else "Your harvester stands outside", "good"); if n + 1 >= 10: ach("fleet")

## Out of the gate and far enough that the next one has room behind it. With something in the way it stands where there is room.
func _roll_out(e: Ent, b: Factory.B) -> void:
	var f := Vector2(Factory.DIRS[b.rot]); var c := b.center(); e.pos = Vector2(-9999, 0)
	if b.type == "garage":
		for far: int in [28, 22, 16]:   # as far as it gets, so that the next one fits behind it
			if not _lane(c, f, far): continue
			e.pos = c - f * 1.25; e.yaw = atan2(-f.x, -f.y); e.to = c + f * far; e.state = "out"; e.cd = 2.2; b.timer = 9.0; return
		e.pos = _apron(c + f * 16.0)
	else: e.pos = _apron(home() + Vector2(-16.0, 18.0))
func _lane(c: Vector2, f: Vector2, far: int) -> bool:
	for o: Ent in ents.values(): var d := o.pos - c; if (o.kind in Data.DRIVEN or o.kind == "wreck") and d.dot(f) > -2.0 and d.dot(f) < far + 11.0 and absf(d.cross(f)) < (16.0 if o.sub != "" or o.kind == "airlifter" else 7.0): return false
	for i in range(7, far + 7): for j in range(-4, 5): var q := c + f * i + f.orthogonal() * j; var t := Vector2i(floori(q.x * 0.5), floori(q.y * 0.5)); if not terrain.is_rock(q.x, q.y) or fac.at(t) or fac.piece(t, 0): return false
	return true

## What flies and is sold at a station, see `Data.SOLD_AT`. d: its row, with cost, price, most and hp.
func buy_flyer(p: P, kind: String, d: Dictionary, name: String) -> void:
	if not techs.has(kind) or count_ents(kind) >= d.most: return
	var at: String = Data.SOLD_AT[kind]; var b := _at(p, at); if b == null: return
	var c: float = d.price * cost_mul(); if not can_afford(d.cost, c): toast("Not enough talents or materials", "bad", p.peer); return
	pay(d.cost, c); _reached("buy", kind); var e := spawn(kind, Vector2.ZERO); e.maxhp = d.hp; e.hp = e.maxhp; e.state = "idle"
	if b.type != at: e.pos = _apron(home() + Vector2(18, -18)); toast("%s ready on the apron" % (name.left(1).to_upper() + name.substr(1)), "good"); return
	var c2 := b.center(); e.to = c2 if room_on(b, e) else _apron(c2 + Vector2(Factory.DIRS[b.rot]) * 14.0)
	var way := (c2 - home()).normalized() if c2.distance_to(home()) > 1.0 else Vector2.RIGHT; e.pos = e.to + way * 260.0; e.y = terrain.height(e.pos.x, e.pos.y) + 60.0; e.yaw = atan2(way.x, way.y); e.state = "land"; b.timer = 16.0; toast("Your %s is coming in" % name, "good")
## Whether nothing but `e` stands there or is on its way there.
func room_on(b: Factory.B, e: Ent) -> bool: return ents.values().all(func(o): return o == e or o.kind not in Data.DRIVEN or (o.to if o.state == "land" else o.pos).distance_to(b.center()) > 9.0)
## Comes in by itself: fast and high from far away, slow over the spot, then straight down. From the ground it rises before it is off, and if somebody
## has built where it wants to stand it looks for another place.
func _land(e: Ent, dt: float) -> void:
	e.to = KeepWalls.landing(terrain, _clear(e.to)); var d := e.pos.distance_to(e.to); var low := fac.floor_at(e.pos, terrain.height(e.pos.x, e.pos.y)); var up := e.y - low
	if d > 8.0 and Data.BIRDS.has(e.kind): e.yaw = rotate_toward(e.yaw, atan2(e.pos.x - e.to.x, e.pos.y - e.to.y), dt * 1.5)
	e.pos = e.pos.move_toward(e.to, dt * clampf(d * 0.45, 1.5, 34.0) * (clampf(up / 10.0, 0.05, 1.0) if d > 40.0 else 1.0)); low = fac.floor_at(e.pos, terrain.height(e.pos.x, e.pos.y))
	e.y = maxf(low, move_toward(e.y, low + (0.0 if d < 0.6 else clampf(2.5 + d * 0.4, 0.0, 60.0)), dt * (16.0 if d > 8.0 else 3.0))); if d < 0.1 and e.y <= low + 0.02: e.state = "idle"
func _buy_giant(p: P, sub: String) -> void:
	var d: Dictionary = Data.GIANTS[sub]; var c: float = d.price * cost_mul(); if not techs.has(sub) or giant(sub): return
	if _at(p, "airfield") == null: return
	if not can_afford(d.cost, c): toast("Not enough talents or materials", "bad", p.peer); return
	if lifted(): toast("The cherub is busy with the %s" % sub_name(lifted()), "bad", p.peer); return
	if _pilot(): toast("%s is flying the cherub" % _pilot().name, "bad", p.peer); return
	var to := _yard(d) if fac.home() else Vector2.INF; if not to.is_finite(): toast("Needs %d by %d m of flat rock by your cottage" % [d.half.y * 2, d.half.x * 2], "bad", p.peer); return
	pay(d.cost, c); _reached("buy", sub); var e := spawn("harvester", Vector2.ZERO, sub); e.maxhp = d.hp; e.hp = e.maxhp; e.state = "idle"
	e.to = to; e.from = to + (to - home()).normalized() * 420.0; e.pos = e.from; e.span = 16.0; e.lift = 0.8; toast("The %s is coming in by air" % sub, "good"); if crane() == null: spawn("airlifter", e.from).state = "away"

func spawn(kind: String, pos: Vector2, sub := "") -> Ent:
	var e := Ent.new(); e.id = next_ent; next_ent += 1; e.kind = kind; e.sub = sub; e.pos = pos; ents[e.id] = e; if raids_won == 0: e.heart = 0.0   # nobody guards or steps aside before you have won your first raid: that is for the blade alone
	return e

func self_drive(e: Ent, on: bool) -> void:
	e.auto = on; e.state = "seek"; e.dig = false; e.pad = 0
	if on: ach("autopilot"); stats.autos = 1
func _exit(p: P) -> void:
	_dismount(p); var e: Ent = ents.get(p.vehicle)
	if e: e.driver = 0; e.dig = false; if e.kind == "harvester": e.state = "idle"
	if e and Data.BIRDS.has(e.kind): parts.wings.open(e, p.peer); if aloft(e): come_down(e)   # it cannot hang in the air as the wheel does
	if p.vehicle: var id := p.vehicle; p.vehicle = 0; emit.call("drive", [0, Vector2.ZERO, 0.0, id, p.seq], p.peer)
func _dismount(p: P) -> void:
	var w: Ent = ents.get(p.worm); if w: w.driver = 0; w.state = "leave"; w.t = 0.0
	if p.worm: var id := p.worm; p.worm = 0; emit.call("ride", [0, id, p.seq], p.peer)

# ---------------------------------------------------------------- held and seated
## A friend who carries, a seat, a belly: something else gives a person their place. On a friend, HELPED is being carried home,
## every other seat is a prank. On a serpent, seats from BELLY on are inside it. WALKS is no seat: whoever has it walks about in the
## frame of what holds them, as many as like.
const HELPED := 1; const BELLY := 100; const WALKS := 255
## Is that seat inside of what it belongs to, where nothing reaches anybody?
static func inner(seat: int) -> bool: return seat >= BELLY and seat < WALKS
## Whoever is held already changes places. False: that place is taken, there is nobody and nothing there, they drive, ride or have
## fallen, the friend drives, or they would end up carrying themselves. Whether one player may do this to another is for whoever asks, see `may_prank`.
func hold(p: P, on: int, seat: int) -> bool:
	if not _holds(on) or seat < 0 or seat > WALKS or p.vehicle or p.worm or p.dead > 0.0 and seat != WALKS and not (on < 0 and seat == HELPED): return false
	if seat != WALKS and held_by(on).any(func(o: P): return o != p and o.seat == seat): return false
	var by := on
	while by < 0:
		if by == -p.peer: return false
		by = (players[-by] as P).on
	var was := [p.on, p.seat]; p.on = on; p.seat = seat; if swamped(p): p.on = was[0]; p.seat = was[1]; return false
	if seat == WALKS: p.turn = ents[on].yaw
	p.pos = seat_pos(p); p.land = Data.LAND.neither; _held(p); return true
## Sets them down at `pos`, or without one on the nearest free ground. Whoever has fallen cannot fall any further, so they always lie on it.
func let_go(p: P, pos := Vector3.INF) -> void:
	if p.on == 0: return
	var by: P = players.get(-p.on); if not pos.is_finite() and by and by.on > 0 and by.seat == WALKS and parts.village.set_down(p, by): return   # their friend stands up there, so do they
	p.pos = (_unbuilt(pos) if p.dead > 0.0 else pos) if pos.is_finite() else _footing(p); p.on = 0; p.seat = 0; p.left = time; _held(p)
## With the number of the last request this takes in, so that their machine can tell an old answer from a new one. Their own request
## `seated` asks for it after every climbing on or off, see Player.seating.climb: that way a refusal is heard, whoever refused and why.
func _held(p: P) -> void: emit.call("held", [p.on, p.seat, p.pos, p.seq], p.peer)
func held_by(on: int) -> Array: return players.values().filter(func(p: P): return p.on == on)
## It vanished, fell or left. What simply disappears from `ents` is noticed within a tick.
func holder_gone(on: int) -> void: for p: P in held_by(on): let_go(p)
## Is their seat under water, or the deck they walk on so deep that they swim? The ark floats, and a chariot looks for itself.
func swamped(p: P) -> bool:
	var e: Ent = ents.get(p.on); if fac.water == -INF or e == null or e.kind in ["ark", "chariot"] or inner(p.seat): return false
	return seat_pos(p).y < fac.water - (Data.FLOOD.swim if p.seat == WALKS else 0.0)
func in_belly(p: P) -> bool: var e: Ent = ents.get(p.on); return inner(p.seat) and e != null and e.kind == "worm"
## Whoever drives is out of sight, so is their shoulder. Riders and those who sit are not.
func _holds(on: int) -> bool: return ents.has(on) if on >= 0 else players.has(-on) and (players[-on] as P).dead <= 0.0 and (players[-on] as P).vehicle == 0
## Where they are, roughly. The exact place is drawn by every client for itself, see EntView.seat_at.
func seat_pos(p: P) -> Vector3:
	if p.on == 0 or not _holds(p.on): return p.pos
	if p.on < 0: return players[-p.on].pos + Vector3.UP * 1.5
	var e: Ent = ents[p.on]; if e.kind == "chariot": return parts.chariots.seat_at(e, p.seat)
	if e.kind == "worm" and p.seat < BELLY: var q := Village.ring3(e, p.seat); return Vector3(q.x, terrain.height(q.x, q.y) + 8.0 * Brood.girth(e.sub), q.y)
	if p.seat == WALKS: return parts.village.hull(e) * p.deck
	if e.kind == "eagle" and p.seat == Data.CLAWS.seat: return parts.wings.hangs(e)
	return Vector3(e.pos.x, (e.y if e.kind in Data.FLIES or e.kind in ["ark", "boat"] else parts.village.hull(e).origin.y if e.lift > 0.0 else terrain.height(e.pos.x, e.pos.y)) + 1.5, e.pos.y)
## Beside a vehicle that is still there, behind a friend, else right below. Not inside a building.
func _footing(p: P) -> Vector3:
	var at := seat_pos(p); var e: Ent = ents.get(p.on if p.on else p.vehicle); if e: at = (at if p.seat < WALKS else terrain.at(e.pos)) + _aside(e, 2.0)
	var by: P = players.get(-p.on); if by: at += Vector3(sin(by.yaw), 0, cos(by.yaw))
	return _unbuilt(at)
## To its right, so many metres from its side.
func _aside(e: Ent, margin: float) -> Vector3: return Vector3(cos(e.yaw), 0, -sin(e.yaw)) * ((Data.GIANTS[e.sub].half.x if Data.GIANTS.has(e.sub) else float(Data.ARK.size.y) if e.kind == "ark" else 4.0) + margin)
## The ground there or as near as nothing is built on it. A roof under their feet carries them over whatever stands below it.
func _unbuilt(at: Vector3) -> Vector3:
	for i in 90:
		var q := Vector2(at.x, at.z) + Vector2.from_angle(i * 2.4) * sqrt(i); var b := _tile(q); if b == null or Factory.low(b) or fac.roof_at(q, at.y): return ground(Vector3(q.x, at.y, q.y))
	return ground(at)
## What somebody at that height stands on: indoors the floor. In the flood they swim over it.
func ground(at: Vector3) -> Vector3: var y := terrain.height(at.x, at.z); var floor_ := fac.deck(at); return _afloat(Vector3(at.x, y if is_nan(floor_) else maxf(y, floor_), at.z))
func _afloat(at: Vector3) -> Vector3: return Vector3(at.x, maxf(at.y, tide(Vector2(at.x, at.z)) - Data.FLOOD.swim), at.z)
func _seats() -> void:
	for p: P in players.values():
		if p.on == 0: continue
		if not _holds(p.on): let_go(p); continue
		if swamped(p): let_go(p, _afloat(seat_pos(p)) if p.seat == WALKS else Vector3.INF); continue
		p.pos = seat_pos(p); if p.seat == WALKS: var by: float = ents[p.on].yaw - p.turn; p.turn += by; p.yaw += by; p.look += by   # it takes them round, also while their own machine is silent
## Somebody opted out, or the host forbade pranks: whoever is carried for fun stands again.
func _end_pranks() -> void: for p: P in players.values(): if p.on < 0 and p.seat != HELPED and not may_prank(players[-p.on], p): let_go(p)

## Something swings at a player. Their own machine judges whether they dodged or blocked in time, by what they saw.
func hurt_player(p: P, n: float, from: Vector2, melee := true, by := 0, reach := 0.0) -> void:
	if p.dead > 0.0 or _safe(p) or parts.dev.god.has(p.peer): return
	n *= parts.scapegoat.ward(p) * float(parts.prayer.ward(p)) * parts.callings.gift(p, "ward"); if parts.dev.buddha.has(p.peer): n = minf(n, p.hp - 1.0); if n <= 0.0: return   # or their own machine would see them fall
	if trust: emit.call("strike", [n, from, melee, by, reach, time], p.peer); return
	if p.dodge > 0.0: return
	var up := p.block and absf(angle_difference(p.yaw, atan2(-(from.x - p.pos.x), -(from.y - p.pos.z)))) < 1.3
	take_hit(p, n, from, melee, "" if not up else ("parry" if p.block_t < 0.28 else "block"))
func take_hit(p: P, n: float, from: Vector2, melee: bool, how: String) -> void:
	if _safe(p) or parts.dev.god.has(p.peer): return   # their own machine may not know it yet
	if not trust and n >= p.hp and how != "parry" and parts.angels.ward(p): return   # in a real game their own machine decides that, see World._struck
	if how != "":
		if how == "parry":
			p.parries += 1; ach("parry", p.peer); if p.parries >= 10: ach("parry_10", p.peer)
			fx_others("parry", p.pos, 0, p.peer); parts.arms.parried(p)
			for e: Ent in ents.values(): if on_foot(e) and e.pos.distance_to(from) < 1.0: reel(e, true, time)
			happen("parry", p.name); return
		n *= 0.25; fx_others("block", p.pos, 0, p.peer)
	if p.shield and p.shield_hp > 0.0 and (not melee or n < 25.0):
		var s := minf(p.shield_hp, n); p.shield_hp -= s; n -= s; fx_others("shield", p.pos, 0, p.peer)
	if n <= 0.0: return
	parts.jonah.struck(p, from); p.hp = maxf(p.hp - n, 1.0 if parts.dev.buddha.has(p.peer) else -INF); p.hurt_t = 6.0; p.parries = 0; if not trust: emit.call("hurt", [n, from], p.peer)
	holder_gone(-p.peer); if p.on < 0: let_go(p)   # a blow parts whoever carries and is carried
	if p.hp <= 0.0: kill_player(p)
func _safe(p: P) -> bool:
	for q: Part in having(&"safe"): if q.safe(p): return true
	return false
func kill_player(p: P) -> void:
	var under: Ent = ents.get(p.vehicle if p.vehicle else p.worm); _exit(p); if p.seat != WALKS: let_go(p)
	elif Deck.hangs(p.deck): let_go(p, p.pos)   # off the ladder one falls
	holder_gone(-p.peer); if p.on == 0: p.pos = _lies(p, under)
	p.hp = 0.0; p.deaths += 1
	if parts.lazarus.lay(p): p.dead = Data.LAZARUS.wait
	else: p.dead = Data.LAZARUS.soon; p.pack = {}
	toast(p.name + " fell", "bad", 0, p.p2()); emit.call("died", p.deaths, p.peer)
	if p.deaths >= 10: ach("egg_ghola", p.peer)
	happen("fell", p.name)

## Where a friend can get at them: on the ground, beside what they drove or rode. That may break just now, and they are no longer in it.
func _lies(p: P, under: Ent) -> Vector3:
	if under == null: for e: Ent in ents.values(): if e.kind in Data.DRIVEN and e.pos.distance_to(p.p2()) < 1.0: under = e; break
	return _unbuilt(terrain.at(under.pos) + _aside(under, 1.5)) if under else ground(p.pos)

func has_gear(p: P, id: String) -> bool: return id in gear.get(p.name, []) or id in gear.get("*", [])
func _craft(p: P, id: String) -> void:
	var d: Dictionary = Data.GEAR.get(id, {}); if d.is_empty() or not d.has("tech") or not techs.has(d.tech) or has_gear(p, id): return
	if _at(p, "workshop") == null: return
	if not can_afford(d.cost): toast("Not enough materials", "bad", p.peer); return
	pay(d.cost); if not gear.has(p.name): gear[p.name] = []
	gear[p.name].append(id); toast("%s is yours" % d.name, "good", p.peer); fx("gear", p.pos, id)
## Such a one only a parry staggers: champions, leaders, and whoever has `firm` in `Data.ENEMIES`.
static func steadfast(sub: String) -> bool: return sub == "champion" or Data.ENEMIES[sub].get("firm", false) or Data.ENEMIES[sub].get("lead", false)
## Those raise a guard against a row of quick blows. A halo needs none.
static func guards(sub: String) -> bool: return fences(sub) and not Data.ENEMIES[sub].shield
## They fight hand to hand with whoever stands before them: they wait for their turn, and those who are not steadfast step aside.
static func fences(sub: String) -> bool: return sub != "saboteur" and Data.ENEMIES[sub].range > 0.0 and Data.ENEMIES[sub].range < 6.0
## The one rule for whatever staggers a raider, host and client alike: `e` is an Ent or what the client keeps of it, `now` their clock. A parry always does. A blow does not
## while they stand firm: `Data.FIGHT.firm` seconds from the last stagger on.
static func reel(e: Variant, parry: bool, now: float) -> bool:
	if not parry and (steadfast(e.sub) or now < e.firm): return false
	e.state = "stagger"; e.t = 0.0; e.cd = maxf(e.cd, 2.5 if parry else 0.9); e.firm = now + Data.FIGHT.firm; e.row = 0; e.owes = false; return true
const ROW_GAP := 1.5   ## seconds after which the next quick blow begins a new row
## What a blow with a blade does to them besides the harm, by the same rule for both. up: was their guard up, as whoever struck saw it.
## past: what the blow gets past, `Arms.HALO` and `Arms.GUARD`, -1: what a sword does. A halo that is out stops nothing. -> what turned it: "halo", "guard", or "" and it went through.
static func struck(e: Variant, heavy: bool, up: bool, now: float, past := -1) -> String:
	if past < 0: past = Arms.HALO if heavy else 0
	var halo: bool = Data.ENEMIES[e.sub].shield and not past & Arms.HALO and not Arms.shorn(e, now)
	if heavy:
		if halo: return "halo"
		if not reel(e, false, now) and e.state == "guard": e.state = "open"; e.t = 0.0; e.owes = false
		return ""
	if halo: return "halo"
	if past & Arms.GUARD:
		if e.state == "guard": e.state = "open"; e.t = 0.0; e.owes = false
	elif up:
		if e.state == "guard": e.owes = true
		return "guard"
	if e.heart <= 0.0 or not guards(e.sub) or not e.state in ["walk", "wind", "aside"]: return ""
	e.row = (e.row if now - e.row_t < ROW_GAP else 0) + 1; e.row_t = now
	if e.row >= Data.FIGHT.guard and e.state == "walk": e.state = "guard"; e.t = 0.0; e.row = 0; e.owes = false
	return ""
## turned: whose guard was up, as they saw it. with: the number of the weapon. blow: 0 1 2 quick, 3 heavy, 4 what only that weapon can. Without them it is the sword.
func _player_attack(p: P, heavy: bool, yaw: float, hits: Array, turned: Variant = null, with: Variant = 1, blow: Variant = -1) -> void:
	if p.vehicle or in_belly(p) or (p.cd > 0.0 and not trust): return
	parts.arms.strike(p, heavy, yaw, hits, turned, with, blow)
	parts.angels.struck(p, hits)
## A raider whom a blow can reach. All of them are aimed by x and z alone, so nobody but the ground touches one whom an eagle has seized.
static func on_foot(e: Ent) -> bool: return e.kind == "enemy" and e.state != "seized"
func hurt_enemy(e: Ent, n: float, peer := 0) -> void:
	if time < parts.arms.sick.get(e.id, 0.0): n *= Data.ARMS.sick
	if Data.CAPTAINS.has(e.sub): n = parts.captains.hurt(e, n, peer)
	e.hp -= n; e.hit = true; fx_others("hit", terrain.at(e.pos) + Vector3.UP * 1.2, e.id, peer)
	if e.hp <= 0.0:
		ents.erase(e.id); if e.sub == "works": parts.diggings.broke(e, peer); return
		fx("death", terrain.at(e.pos), [e.id, e.sub, e.yaw]); if Raids.thing(e): return   # nobody has fallen
		stats.kills = stats.get("kills", 0) + 1; credits += (4.0 + level * level * 3.0) * Data.ENEMIES[e.sub].cost * e.pay
		if peer: ach("first_kill", peer); if e.sub == "champion": ach("champion")
		happen("felled", players[peer].name if players.has(peer) else "", [e.sub]); parts.strongholds.fell(e)
## No serpent dies. At the end of its health one of the grass leaves its skin and flees, one that carries dives and comes again.
func hurt_worm(e: Ent, n: float, by := "") -> void:
	if e.state == "roam" or e.hp <= 0.0: return
	if not Brood.ours(e.sub): parts.jonah.hurt(e, n)
	e.hp -= n; e.hit = true; if by != "": e.by = by
	if e.hp > 0.0: return
	var r: P = players.get(e.driver); if r: _dismount(r)
	e.hp = 0.0; e.state = "leave"; e.t = 0.0
	if Brood.ours(e.sub): parts.brood.dived(e)
	elif e.sub != "young":
		var q := int(6 * maxf(1.0, level / 4.0)); var got := [deposit("tooth", q), deposit("bile", q * 6)]; var fang := deposit("fang", 1); var over: int = q * 7 + 1 - got[0] - got[1] - fang; toast("The serpent sheds its skin and flees: %d scales, %d gall" % got + (", and a tooth" if fang else "") + (". No room for %d" % over if over else ""), "good", 0, e.pos); fx("worm_death", terrain.at(e.pos)); parts.brood.shed(e); happen("worm_slain", e.by)

# ---------------------------------------------------------------- main tick
func tick(dt := Data.TICK) -> void:
	_mods.clear(); time += dt; clock += Data.day_step(clock, dt, mod("day")); if clock >= 1.0: days += int(clock); clock = fmod(clock, 1.0)
	Probe.go(); fac.tick(dt); Probe.lap("s works"); _players(dt); Probe.lap("s people"); _foes(dt); Probe.lap("s raiders")
	for e: Ent in ents.values():
		if e.sub in Data.LENT: continue   # those in the games are moved by whoever sits on them
		match e.kind:
			"harvester": _harvester(e, dt)
			"airlifter": _airlifter(e, dt)
			"thopter", "dove", "eagle": if e.state == "land": _land(e, dt)
			"wreck": _wreck(e, dt)
			"worm": _worm(e, dt)
			"guard": _guard(e, dt)
	Probe.lap("s others"); _seats()
	for q: Part in having(&"tick"): q.tick(dt)
	Probe.lap("s parts")
	_slow += dt
	if _slow >= 1.0: _slow -= 1.0; _second(); Probe.lap("s second")

func _players(dt: float) -> void:
	for p: P in players.values():
		if p.shield and mod("halo") <= 0.0: p.shield = false; p.shield_hp = 0.0
		if p.press != "": p.press_t -= dt
		if p.press != "" and p.press_t <= 0.0: refund({p.press: Data.PRESS_MAKES}); p.press = ""   # it goes on while you do something else
		if p.dead > 0.0:
			p.dead -= dt
			if p.dead <= 0.0: p.hp = Data.PLAYER_HP; p.dead = 0.0; let_go(p); p.pack = {}; p.pos = _arrival(p.peer); emit.call("spawn", p.pos, p.peer); parts.lazarus.risen(p)
			continue
		p.cd = maxf(0.0, p.cd - dt); p.dodge = maxf(0.0, p.dodge - dt); p.block_t = p.block_t + dt if p.block else 0.0; p.hurt_t = maxf(0.0, p.hurt_t - dt)
		if p.hurt_t <= 0.0: p.hp = minf(Data.PLAYER_HP, p.hp + dt * 6.0 * mod("heal")); p.shield_hp = minf(60.0, p.shield_hp + dt * 12.0) if p.shield else 0.0
		if p.hp < Data.PLAYER_HP: p.hp = minf(Data.PLAYER_HP, p.hp + Data.LAND.mend * NativeLand.green(p.land) * dt)   # living land heals, also right after a blow
		var o := p.p2(); var sand := not terrain.is_rock(o.x, o.y)
		if p.mine and p.vehicle == 0 and p.on == 0 and p.load() < pack_max(p):
			var f := o + Vector2(-sin(p.yaw), -cos(p.yaw)) * 2.0; var ore := terrain.ore_at(f)
			if ore != "":
				p.macc += Data.HAND_ORE * float(Data.ITEMS[ore].get("hard", 1.0)) * dt
				if p.macc >= 1.0: p.macc -= 1.0; p.pack[ore] = p.pack.get(ore, 0) + 1; _obj("ore", 1); fx("chip", terrain.at(f))
			elif sand:
				var n := extract(f, Data.HAND_RATE * dt * spice.fat_at(f), 5.0); p.macc += n
				if p.macc >= 1.0: p.macc -= 1.0; p.pack["raw_spice"] = p.pack.get("raw_spice", 0) + 1; _obj("sift", 1); ach("first_grain", p.peer)
		if p.worm:
			var w: Ent = ents.get(p.worm)
			if w: p.pos = Vector3(w.pos.x, terrain.height(w.pos.x, w.pos.y) + 5.0, w.pos.y)

## Who is indoors and how the land under them does: both change slowly, so once a second is enough.
func _suits() -> void:
	for p: P in players.values():
		p.inside = fac.indoors(Factory.tile(p.pos)) or Data.apart(p.pos.x)
		if fac.count.get("shack", 0): var h := fac.store_near(p.p2(), 3.0); if h and h.kind == "hub" and h.center().distance_to(p.p2()) < 6.0: p.inside = true
		p.land = Data.LAND.neither if p.inside or p.vehicle or p.worm or p.on else parts.land.at(p.p2())

## Room there for the whole load, or for half of what it can hold at all. Never on a pad that is switched off.
func _takes(b: Factory.B, amount: float) -> bool:
	if fac.rested.has(b.id): return false
	var most: float = _cap if b.kind == "hub" else float(b.def.cap); return most - (storage.get("raw_spice", 0) if b.kind == "hub" else fac.nat.out_of(b.id, 1)) >= minf(amount, most * 0.5)
## Where it unloads: a pad, or the cottage while no pad has room or none stands. sure: only what takes the load. Null if there is nothing.
func _haven(e: Ent, sure: bool) -> Factory.B:
	var shut: Dictionary = e.trip.shut if e.trip else {}
	var own: Factory.B = parts.orders.pad(e); if own: return own if shut.get(own.id, 0.0) <= time and (not sure or _takes(own, e.hopper)) else null
	var best: Factory.B = null; var bd := 1e18; var busy := {}; var room := false; var h := fac.home(); if h and shut.get(h.id, 0.0) > time: h = null
	for o: Ent in ents.values(): if o.kind == "harvester" and o != e and o.state in ["home", "unload", "wait"]: busy[o.pad] = busy.get(o.pad, 0) + 1
	for b: Factory.B in fac.of("pad"):
		if shut.get(b.id, 0.0) > time or fac.rested.has(b.id) or sure and not _takes(b, e.hopper): continue
		room = room or fac.nat.out_of(b.id, 1) < b.def.cap
		var d: float = b.center().distance_to(e.pos) + busy.get(b.id, 0) * 160.0 + (400.0 if fac.nat.out_of(b.id, 1) > b.def.cap * 0.8 else 0.0)
		if d < bd: bd = d; best = b
	return h if h and not room and (_takes(h, e.hopper) or best == null and not sure) else best

func _drive(e: Ent, to: Vector2, speed: float, dt: float) -> bool:
	return Tracks.drive(self, e, to, speed, dt)
var _parked: Array = []; var _parked_t := -1.0
## Every vehicle that stands or rolls on the ground, looked up once a tick. Those of a game bump into each other by rules of their own, see the part `games`.
func parked() -> Array:
	if _parked_t != time:
		_parked_t = time; _parked = ents.values().filter(func(e: Ent) -> bool: return (e.kind == "harvester" and e.lift <= 0.0 or e.kind == "wreck" or lands(e) and not aloft(e)) and e.sub not in Data.LENT and e.state != "stage")
	return _parked
## It got as near to where it unloads as it could, and that is not near enough: another place, or it waits and says why.
func _shut_out(e: Ent, b: Factory.B) -> void:
	e.trip.shut[b.id] = time + Tracks.SHUT; e.pad = 0; e.cd = 0.0
	if _haven(e, false) == null:
		e.state = "wait"; e.cd = 10.0
		if time - e.trip.said > Tracks.SHUT * 2.0: e.trip.said = time; toast("No way to the %s: leave a gap of 12 m for the harvester" % b.def.name.to_lower(), "bad", 0, b.center())

## Whatever drives stands still in deep water.
func stalled(e: Ent) -> bool: return fac.water - terrain.height(e.pos.x, e.pos.y) > Data.FLOOD.stall
func _harvester(e: Ent, dt: float) -> void:
	if e.state == "stage": return   # moved by the title screen
	if Data.GIANTS.has(e.sub): _giant(e, dt); return
	e.cd = maxf(0.0, e.cd - dt)
	if e.lift > 0.0: e.lift = maxf(0.0, e.lift - dt / 22.0); return
	if e.state == "out":   # the gate needs a moment, then it rolls
		if e.cd <= 0.0: e.pos = e.pos.move_toward(e.to, dt * 4.0); if e.pos.distance_to(e.to) < 0.1: e.state = "idle"
		return
	if e.chain or stalled(e): e.dig = false; return
	if mod("harvesters") <= 0.0 and e.state != "away" and hunter(e) == null: e.t = maxf(0.0, e.t - dt); return   # only from a serpent that was on its way before does it still run
	var h := harv(); var pad: Factory.B = fac.all.get(e.pad)
	var own: Factory.B = parts.orders.pad(e)
	if e.auto:
		if e.state in ["go", "dig"] and not parts.orders.may(e, e.target): e.state = "seek"; e.dig = false; e.cd = 0.0
		if own and e.pad != own.id and e.hopper > 1.0 and e.state in ["home", "unload", "wait"]: e.state = "home"; e.pad = 0; pad = null; e.cd = 0.0
		var hunts: bool = e.state != "away" and not terrain.is_rock(e.pos.x, e.pos.y) and (hunter(e) != null or parts.wrath.near(e))
		if hunts: e.state = "away"; e.dig = false; e.target = _shore(e); e.cd = 12.0   # nobody at the wheel who could be brave: it runs for the rock and waits there
		match e.state:
			"away":
				if _drive(e, e.target, 9.5, dt) and e.cd <= 0.0 and hunter(e) == null and not parts.wrath.near(e): e.state = "seek"
			"seek", "idle":
				if e.hopper >= h.cap * 0.97: e.state = "home"
				elif e.cd <= 0.0:
					var avoid := []
					for o: Ent in ents.values(): if o.kind == "harvester" and o != e and o.auto: avoid.append(o.target)
					if e.trip: avoid.append_array(e.trip.bad)
					var k: int = parts.orders.seek(e, avoid)
					if k < 0: e.state = "home" if e.hopper > 1.0 else "idle"; e.cd = 5.0   # the hud says why it is idle or waits
					else: e.target = SpiceField.center(k); e.state = "go"
			"go": e.dig = spice.amount_at(e.pos) > 0.0 and parts.orders.may(e, e.pos); if _drive(e, e.target, 7.0, dt):
				e.state = "dig"
				if e.trip and e.trip.part and e.pos.distance_to(e.target) > 6.0:   # something is built round it: it digs right here, or looks elsewhere
					if e.trip.bad.size() > 7: e.trip.bad.pop_front()
					e.trip.bad.append(e.target); if spice.nat.rich_at(e.pos) >= 0.03 and parts.orders.may(e, e.pos): e.target = e.pos
					else: e.state = "seek"; e.dig = false; e.cd = 1.0
			"dig": e.dig = true; _drive(e, e.target + Vector2(3, 0).rotated(time * 0.4), 1.2, dt); if spice.nat.rich_at(e.target) < 0.03: e.state = "seek"; e.dig = false
			"home":
				e.dig = false
				if e.cd <= 0.0 and not (pad and _takes(pad, e.hopper)):   # what has room stays the goal, so that it never turns back and forth
					pad = _haven(e, false); e.pad = pad.id if pad else 0; e.cd = 4.0; if pad == null: e.state = "wait"
				if pad and pad.kind == "hub" and pad.center().distance_to(e.pos) < 14.0: e.state = "unload"; e.cd = 8.0
				elif pad and (pad.kind == "hub" or not Tracks.queues(self, e, pad)) and _drive(e, pad.center(), 8.0, dt):
					if Tracks.by_home(e, pad.center()) if pad.kind == "hub" else Tracks.docks(e, pad): e.state = "unload"; e.cd = 8.0
					else: _shut_out(e, pad)
			"unload", "wait":
				if e.hopper <= 1.0:
					e.state = "seek"; e.pad = 0; e.cd = 0.0; if e.hopper > 0.0: parts.wrath.brought(e)   # a crumb found no room
				elif e.cd <= 0.0:   # nothing was taken for 8 s
					var b := _haven(e, pad != null); e.cd = 5.0; e.state = "wait" if b == null else ("unload" if b == pad else "home"); if b: e.pad = b.id
		if e.hopper >= h.cap and e.state in ["go", "dig"]: e.state = "home"
	if e.dig and e.hopper < h.cap:
		var n := extract(e.pos, minf(h.rate * Data.psalm(psalms, "harvest") * mod("digging") * mod("harvesters") * parts.callings.wheel(e, "dig") * dt * spice.fat_at(e.pos), h.cap - e.hopper), 9.0); e.hopper += n
		if n > 0.0: e.t = 0.6; e.dug = e.pos; if e.driver and not e.auto and not e.wroth: parts.wrath.dug(e)
		if e.hopper >= h.cap - 0.01 and e.driver: ach("full_hopper", e.driver)
	e.t = maxf(0.0, e.t - dt)
	if e.hopper > 0.0:
		for b: Factory.B in fac.of("pad"):
			if (own == null or b == own) and not fac.rested.has(b.id) and Tracks.docks(e, b):
				var room: float = b.def.cap - fac.nat.out_of(b.id, 1); var n := minf(minf(e.hopper, dt * maxf(60.0, h.cap / 6.0)), room); b.acc += n; e.hopper -= n; if n > 0.0 and e.state == "unload": e.cd = 8.0
				var w := int(b.acc); b.acc -= w; fac.nat.put_out(b.id, 1, w); parts.ledger.got("raw_spice", w); stats.unloaded = stats.get("unloaded", 0.0) + n
		if own == null and fac.home() and Tracks.by_home(e, home()):
			var n := clampf(minf(e.hopper, dt * 60.0), 0.0, maxf(0.0, floorf(_cap) - storage.get("raw_spice", 0) - e.dist)); e.hopper -= n; if n > 0.0 and e.state == "unload": e.cd = 8.0
			e.dist += n; var w := int(e.dist); e.dist -= w; parts.ledger.got("raw_spice", deposit("raw_spice", w))
		if e.hopper < 0.01:
			e.hopper = 0.0; if e.auto: parts.wrath.brought(e)
			e.wroth = false

# ---------------------------------------------------------------- the giants
## Factories on tracks, see Data.GIANTS. Too big for roads and pads: an airlifter carries them between field and shack, where they
## unload straight into the stores. An old worm always comes for them in the end. There is one airlifter, so with two of them out somebody waits.
func giant(sub: String) -> Ent:
	for e: Ent in ents.values(): if e.sub == sub and e.kind == "harvester": return e
	return null
func leviathan() -> Ent: return giant("leviathan")
## The rock a harvester reaches soonest, turning included.
func _shore(e: Ent) -> Vector2:
	var best := home(); var least := INF
	for r in range(12, 204, 12):
		for i in 16:
			var d := Vector2.from_angle(i * TAU / 16.0); var q := e.pos + d * r; var far := r + absf(angle_difference(e.yaw, atan2(-d.x, -d.y))) * 8.0
			if far < least and terrain.is_rock(q.x, q.y): least = far; best = q + d * 8.0
		if least < r: break
	return best
func giants() -> Array: return ents.values().filter(func(e): return Data.GIANTS.has(e.sub))
static func sub_name(e: Ent) -> String: return e.sub
## The one the airlifter carries or is on its way to.
func lifted() -> Ent:
	for e: Ent in giants(): if e.call > 0.0 or e.lift > 0.0: return e
	return null
## The worm that is on its way to it.
func hunter(e: Ent) -> Ent:
	for o: Ent in ents.values(): if o.kind == "worm" and o.tid == e.id and o.state == "approach": return o
	return null
## From sand to the shack, from rock to the nearest good field. If the airlifter is taken, it waits its turn.
func _call_lifter(e: Ent, to := Vector2.INF) -> void:
	if e.call > 0.0 or e.lift > 0.0: return
	if not to.is_finite(): to = _yard(Data.GIANTS[e.sub]) if not terrain.is_rock(e.pos.x, e.pos.y) else _field(e)
	if not to.is_finite():
		if e.said <= 0.0: e.said = 12.0; toast(parts.orders.why(e) if terrain.is_rock(e.pos.x, e.pos.y) else _no_place(e), "bad", 0, e.pos)
		return
	var o := lifted(); e.to = to; var by := _pilot()
	if by: if e.queue <= 0.0: e.queue = time + 1.0; toast("The %s waits: %s is flying the cherub" % [e.sub, by.name], "bad", 0, e.pos)
	if by: return
	if o: if e.queue <= 0.0: e.queue = time + 1.0; toast("Cherub busy with the %s. The %s is next" % [o.sub, e.sub], "bad", 0, e.pos)
	if o: return
	e.queue = 0.0; e.call = Data.AIRLIFTER.near if fac.lit("dock") else Data.AIRLIFTER.wait; toast("Cherub at the %s in %d s" % [e.sub, e.call], "good"); fx("carryall", terrain.at(e.pos), e.id)
func _no_place(e: Ent) -> String: var h: Vector2 = Data.GIANTS[e.sub].half; return "The %s needs %d by %d m of flat rock near home" % [e.sub, h.y * 2, h.x * 2]
## The airlifter is free again: first whoever has a worm after it, then whoever has waited longest.
func _next_lift() -> void:
	if lifted() or _pilot(): return
	var best: Ent = null
	for e: Ent in giants(): if e.queue > 0.0 and (best == null or [hunter(e) == null, e.queue] < [hunter(best) == null, best.queue]): best = e
	if best: best.queue = 0.0; _call_lifter(best, Vector2.INF if hunter(best) else best.to)
## A little into the field from the nearest rich cell, so that it does not come down on the rocks beside it. Not where the other one works.
func _field(e: Ent) -> Vector2:
	var avoid := []; for o: Ent in giants(): if o != e: avoid.append(o.to if o.lift > 0.0 else o.pos)
	var k: int = parts.orders.seek(e, avoid); if k < 0: return Vector2.INF
	var c := SpiceField.center(k); c += (Data.erg_center(spice.erg_at(c)) - c).limit_length(18.0)
	for i in 60: var q := c + Vector2.from_angle(i * 2.4) * sqrt(i) * 9.0; if not terrain.is_rock(q.x, q.y) and _lands(q, _across(q), Data.GIANTS[e.sub], false, e): return q
	return Vector2.INF
## It comes down with its side to the shack, so that it lies along the rim.
func _across(q: Vector2) -> float: return (q - home()).angle()
## Flat rock around the shack, long enough for the hull and clear of everything built. INF if there is none. `near`: rather on that side.
func _yard(d: Dictionary, near := Vector2.INF, skip: Ent = null) -> Vector2:
	var h := home(); var a0 := (near - h).angle() if near.is_finite() else 0.0
	for r in range(30, int(d.yard) - 8, 9):
		@warning_ignore("integer_division")
		for i in 28: var a := a0 + (i + 1) / 2 * (1 if i % 2 else -1) * TAU / 28.0; var c := h + Vector2.from_angle(a) * r; if _lands(c, a, d, true, skip): return c
	return Vector2.INF
## Whether the hull fits there, lying across the direction a.
func _lands(c: Vector2, a: float, d: Dictionary, rock := true, skip: Ent = null) -> bool:
	var y := terrain.height(c.x, c.y); var w := int(d.half.x); var l := int(d.half.y)
	for o: Ent in giants():
		if o == skip: continue
		var to := (o.to if o.lift > 0.0 else o.pos) - c; var f := Vector2(-sin(o.yaw), -cos(o.yaw)); var hull: Vector2 = Data.GIANTS[o.sub].half
		if to.length() < 36.0 or Vector2(absf(to.cross(f)) - hull.x, absf(to.dot(f)) - hull.y).max(Vector2.ZERO).length() < d.half.x + 6.0: return false   # a Behemoth is 77 m long: from its middle alone the airlifter would stand over its nose
	var up := crane(); if up and rock and up != skip and up.state != "away" and up.driver == 0 and up.pos.distance_to(c) < d.half.x + 22.0: return false
	@warning_ignore("integer_division")
	if rock: for x in [0, -w + 1, w - 1]: for z in [0, -l, l, -l / 2, l / 2]: var q := c + Vector2(x, z).rotated(a); if not terrain.is_rock(q.x, q.y) or absf(terrain.height(q.x, q.y) - y) > 2.5: return false
	var i := ceili(w / 1.4); var j := ceili(l / 1.4)   # at 1.4 m a step no tile slips through
	for x in range(-i, i + 1): for z in range(-j, j + 1): var q := c + Vector2(x, z).rotated(a) * 1.4; var t := Vector2i(floori(q.x * 0.5), floori(q.y * 0.5)); if fac.at(t) or fac.piece(t, 0) or fac.piece(t, 1) or fac.piece(t, 2) or fac.piece(t, 3) or fac.kept(q): return false
	return true
## The airlifter itself. It stands on its arms near the shack and anybody may fly it, see Data.AIRLIFTER. While nobody does it comes
## when called, and then this one is "away". What it carries: hopper is the id of the giant, whose lift stays at one half.
## How high the airlifter or liftwing holds a crawler: q runs from 1 to 0 on the way.
static func rise(sub: String, q: float) -> float:
	if q <= 0.0 or q > 1.0: return 0.0
	return minf(smoothstep(0.0, 0.26, q), 1.0 - smoothstep(0.74, 1.0, q)) * 58.0 if Data.GIANTS.has(sub) else minf(smoothstep(0.05, 0.30, q), 1.0 - smoothstep(0.66, 0.86, q)) * 34.0
func crane() -> Ent:
	for e: Ent in ents.values(): if e.kind == "airlifter": return e
	return null
func _pilot() -> P: var e := crane(); return players.get(e.driver) if e else null
func _flown(g: Ent) -> bool: var e := crane(); return e != null and int(e.hopper) == g.id and e.driver != 0
## Beside the airfield if there is room, else on the closest flat rock round the shack.
func _perch(e: Ent) -> Vector2:
	var b := fac.station("airfield", e.pos)
	if b and b.type == "airfield": for r: int in [46, 52, 40, 32]: for i in 16: var a := i * TAU / 16.0; var c := b.center() + Vector2.from_angle(a) * r; if _lands(c, _across(c), Data.AIRLIFTER, true, e): return c
	var q := _yard(Data.AIRLIFTER, e.pos, e); return q if q.is_finite() else home() + Vector2(0, 40)
func _hook(p: P, g: Ent) -> void:
	var e: Ent = ents.get(p.vehicle); if e == null or e.kind != "airlifter" or e.hopper or g == null or not Data.GIANTS.has(g.sub) or g.lift > 0.0: return
	if g.pos.distance_to(e.pos) > Data.AIRLIFTER.reach + (8.0 if trust else 0.0) or e.y - terrain.height(g.pos.x, g.pos.y) > 45.0: return
	e.hopper = float(g.id); e.cd = Data.AIRLIFTER.hook; g.call = 0.0; g.queue = 0.0; fx("hook", terrain.at(g.pos), g.id)
func _set_down(p: P) -> void:
	var e: Ent = ents.get(p.vehicle); var g: Ent = ents.get(int(e.hopper)) if e and e.kind == "airlifter" else null; if g == null: return
	if g.lift <= 0.0: e.hopper = 0.0; return   # let go before it held
	var y := terrain.height(e.pos.x, e.pos.y); var rock := terrain.is_rock(e.pos.x, e.pos.y); var d: Dictionary = Data.GIANTS[g.sub]
	if e.y - y > 4.0: toast("Come down first", "bad", p.peer); return
	if not _lands(e.pos, -e.yaw, d, rock, g): toast("Clear %d by %d m of flat rock or grass" % [d.half.y * 2, d.half.x * 2], "bad", p.peer); return
	e.hopper = 0.0; e.y += Data.AIRLIFTER.high - Data.AIRLIFTER.perch; g.pos = e.pos; g.yaw = e.yaw; g.lift = 0.0; g.to = g.pos; g.target = g.pos; g.state = "unload" if rock else "go"; g.wroth = false; g.quiet = rng.randf_range(d.old[0], d.old[1]); fx("landed", terrain.at(g.pos), g.id); stats.flown = stats.get("flown", 0) + 1
func _airlifter(e: Ent, dt: float) -> void:
	var g: Ent = ents.get(int(e.hopper)) if e.hopper else null; e.cd = maxf(0.0, e.cd - dt); var y := terrain.height(e.pos.x, e.pos.y); if g == null: e.hopper = 0.0
	if e.driver:
		e.state = "fly"; if g == null: return
		if g.lift > 0.0: g.pos = e.pos; g.yaw = e.yaw; return
		if g.pos.distance_to(e.pos) > 40.0: e.hopper = 0.0; return
		if e.cd > 0.0: return
		var worm := hunter(g); if worm and worm.pos.distance_to(g.pos) < 70.0: ach("close_call", e.driver)
		g.lift = 0.5; g.dig = false; g.from = g.pos; g.to = g.pos; return
	if g:   # the pilot is gone: it finds its own way with what it holds
		e.hopper = 0.0
		if g.lift > 0.0: var to := _yard(Data.GIANTS[g.sub], e.pos, g); g.from = e.pos; g.to = to if to.is_finite() else g.to; g.lift = 0.8; g.span = 10.0 + e.pos.distance_to(g.to) / Data.AIRLIFTER.fly; toast("The cherub brings the %s home" % g.sub)
	var o := lifted()
	if o: e.state = "away"; e.t = 9.0; e.pos = o.pos; return
	if e.state == "away":
		e.t -= dt; if e.t <= 0.0: e.pos = _perch(e); e.y = terrain.height(e.pos.x, e.pos.y); e.yaw = -_across(e.pos); e.state = "idle"
		return
	if e.state != "home" and e.y > y + 1.5: e.state = "home"; e.to = _perch(e)   # left in the air
	if e.state != "home": e.state = "idle"; e.y = y; return
	var d := e.to - e.pos; if d.length() > 1.0: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 0.5)
	e.pos = e.pos.move_toward(e.to, dt * Data.AIRLIFTER.fly * clampf(d.length() / 60.0, 0.1, 1.0)); y = terrain.height(e.pos.x, e.pos.y); e.y = maxf(y, move_toward(e.y, y + (40.0 if d.length() > 12.0 else 0.0), dt * 9.0)); if d.length() < 0.5 and e.y <= y + 0.1: e.state = "idle"
	return
## How far somebody is from the side of a vehicle.
static func gap(kind: String, sub: String, at: Vector2, yaw: float, p: Vector2) -> float:
	if kind == "airlifter": return at.distance_to(p) - 15.0
	if not Data.GIANTS.has(sub): return at.distance_to(p) - 4.0
	var f := Vector2(-sin(yaw), -cos(yaw)); var h: Vector2 = Data.GIANTS[sub].half; return p.distance_to(at + f * clampf((p - at).dot(f), 8.0 - h.y, h.y - 10.0)) - h.x + 1.0
## A mauled one crawls.
static func pace(sub: String, health: float) -> float: return Data.GIANTS[sub].speed * lerpf(0.45, 1.0, clampf(health * 1.4, 0.0, 1.0))
func _giant(e: Ent, dt: float) -> void:
	var d: Dictionary = Data.GIANTS[e.sub]; e.cd = maxf(0.0, e.cd - dt); e.t = maxf(0.0, e.t - dt); e.said = maxf(0.0, e.said - dt)
	if e.lift > 0.0 and _flown(e) or e.lift <= 0.0 and parts.dev.still: return
	if e.lift > 0.0:
		if e.lift < 0.3 and e.cd <= 0.0:   # somebody built there in the meantime: another place, or it waits in the air
			e.cd = 2.0; if not parts.orders.may(e, e.to):   # its goal was closed while it hung in the air
				var other := _field(e); if not other.is_finite(): other = _yard(d, Vector2.INF, e)
				if other.is_finite(): e.from = e.pos; e.to = other; e.lift = 0.8; e.span = 10.0 + e.pos.distance_to(other) / Data.AIRLIFTER.fly; return
			var rocky := terrain.is_rock(e.to.x, e.to.y)
			if not _lands(e.to, _across(e.to), d, rocky, e):
				var to := _yard(d, Vector2.INF, e) if rocky else _field(e)
				if to.is_finite(): e.from = e.pos; e.to = to; e.lift = 0.8; e.span = 10.0 + e.pos.distance_to(to) / Data.AIRLIFTER.fly
				else: e.cd = 0.0; e.lift += dt / e.span; if e.said <= 0.0: e.said = 12.0; toast(_no_place(e), "bad", 0, e.pos)
		e.lift = maxf(0.0, e.lift - dt / e.span); var q := 1.0 - e.lift; e.pos = e.from.lerp(e.to, smoothstep(0.14, 0.9, q)); var way := e.to - e.from; if q >= 0.6: way = (e.to - home()).orthogonal(); way *= signf(way.dot(Vector2(-sin(e.yaw), -cos(e.yaw))) + 0.001)
		e.yaw = rotate_toward(e.yaw, atan2(-way.x, -way.y), dt * 0.35)
		if e.lift <= 0.0: e.state = "unload" if terrain.is_rock(e.pos.x, e.pos.y) else "go"; e.wroth = false; e.target = e.to; e.quiet = rng.randf_range(d.old[0], d.old[1]); fx("landed", terrain.at(e.pos), e.id)
		return
	if e.chain: e.dig = false   # the cherub still lifts it out
	if (e.chain or stalled(e)) and e.call <= 0.0: e.dig = false; return
	if mod("harvesters") <= 0.0 and e.call <= 0.0 and hunter(e) == null: return   # the cherub that was called still comes
	var rock := terrain.is_rock(e.pos.x, e.pos.y); var full: bool = e.hopper >= d.cap * 0.97 or d.home and e.hp < e.maxhp * 0.5; var top := pace(e.sub, e.hp / e.maxhp)
	if e.queue > 0.0 and rock and terrain.is_rock(e.to.x, e.to.y): e.queue = 0.0   # it came home by itself
	if not parts.orders.may(e, e.to): e.call = 0.0; e.queue = 0.0; e.to = e.pos if parts.orders.may(e, e.pos) else home(); if e.state != "unload": e.state = "seek"; e.cd = 0.0   # nobody fetches it for a field it may not work on
	if e.queue > 0.0: _next_lift()
	if e.call > 0.0:
		e.call -= dt
		if e.call <= 0.0: e.call = 0.0; e.lift = 1.0; e.dig = false; e.from = e.pos; e.span = 10.0 + e.pos.distance_to(e.to) / Data.AIRLIFTER.fly; var o := hunter(e); if o and o.pos.distance_to(e.pos) < 70.0: ach("close_call", e.driver)
	elif e.auto:
		var o := hunter(e); var flee: bool = o != null and o.pos.distance_to(e.pos) < d.see or not rock and parts.wrath.near(e); if flee and e.said <= 0.0 and e.queue <= 0.0: _call_lifter(e, _yard(d))
		if flee and e.queue > 0.0 and not rock: e.state = "home"   # nobody comes yet: stop digging, and drive if it can
		if e.state in ["go", "dig"] and not parts.orders.may(e, e.target): e.state = "seek"; e.cd = 0.0
		match e.state:
			"seek", "idle":
				e.dig = false
				if full: e.state = "home"
				elif e.cd <= 0.0 and e.queue <= 0.0:
					e.cd = 5.0; var to := _field(e)
					if not to.is_finite(): e.state = "home" if (e.hopper > 0.0 or parts.orders.binds(e)) and not rock else "idle"
					elif rock or to.distance_to(e.pos) > 90.0: _call_lifter(e, to)
					else: e.target = to; e.state = "go"
			"go": e.dig = spice.amount_at(e.pos) > 0.0 and parts.orders.may(e, e.pos); if _drive(e, e.target, top * 0.7, dt): e.state = "dig"; e.t = 1.0
			"dig": e.dig = true; if e.t <= 0.0: e.state = "seek"
			"home":
				e.dig = false
				if rock and e.pos.distance_to(home()) < d.yard: e.state = "unload"
				elif d.home and e.queue > 0.0:   # the airlifter is taken: it sets out on its own tracks
					if e.cd <= 0.0: e.cd = 6.0; e.target = _yard(d, e.pos, e)
					if e.target.is_finite(): _drive(e, e.target, top, dt)
			"unload": e.dig = false; if e.hopper <= 0.5 and e.hp >= e.maxhp * 0.95: e.state = "seek"
		if full and e.state in ["go", "dig"]: e.state = "home"
		if e.state == "home" and not rock and e.said <= 0.0 and e.queue <= 0.0: _call_lifter(e, _yard(d))
	if e.dig and e.hopper < d.cap:
		var per: float = float(Data.RECIPES.refined.input.raw_spice) if d.refines else 1.0; var n := extract(e.pos, minf(d.rate * Data.psalm(psalms, "harvest") * mod("digging") * mod("harvesters") * dt * spice.fat_at(e.pos), (d.cap - e.hopper) * per), d.radius); e.hopper += n / per
		if n > 0.0: e.t = 0.6; e.quiet -= dt * mod("serpent_ears") * measure("serpents"); if not e.wroth: parts.wrath.dug(e)
		if e.quiet <= 0.0 and not parts.brood.keeps_off(e.pos) and not parts.brood.ridden_near(e.pos, Data.BROOD.old): e.quiet = rng.randf_range(d.old[0], d.old[1]); spawn_worm(e.pos, false, false, "old", e.sub)
	if rock and fac.home() and e.pos.distance_to(home()) < d.yard + 10.0:
		var k := "refined" if d.refines else "raw_spice"; e.hp = minf(e.maxhp, e.hp + d.mend * dt); var all := minf(e.hopper, d.unload * dt); var n := clampf(all, 0.0, maxf(0.0, floorf(_cap) - storage.get(k, 0) - e.dist)); if fac.count.get("mast", 0) > 0 or fac.extra.mast: _bulk(e, all - n, d.bulk)
		e.hopper -= n; e.dist += n; var w := int(e.dist); e.dist -= w; parts.ledger.got(k, deposit(k, w)); if d.refines: parts.ledger.got("residue", deposit("residue", w))
		if e.hopper < 0.01: e.wroth = false

## Full stores do not stop a giant: the airlifter takes the rest off-planet at a fixed price, which the market does not feel.
func _bulk(e: Ent, n: float, rate: float) -> void:
	e.hopper -= n; var g := n * rate * cost_mul() * mod("price"); credits += g; stats.earned = stats.get("earned", 0.0) + g; e.bulk += g
	if e.hopper < 0.5 and e.bulk >= 1.0: toast("Stores full: %s sold the rest for %s" % [e.sub, Data.fmt(e.bulk)], "good"); e.bulk = 0.0

# ---------------------------------------------------------------- worms
## Everything making noise on open sand: [pos, loudness, ent id or 0]
## The nearest harvester that can pull. One pulls one.
func _tug(at: Vector2) -> Ent:
	var best: Ent = null
	for h: Ent in ents.values():
		if h.kind == "harvester" and h.sub == "" and h.lift <= 0.0 and h.pos.distance_to(at) < Data.TOW.hook and (best == null or h.pos.distance_to(at) < best.pos.distance_to(at)) and not ents.values().any(func(o): return o.kind == "wreck" and int(o.hopper) == h.id): best = h
	return best
func _lay_wrecks() -> void:
	for i in Data.WRECKS.size():
		var was: Array = wrecks.get(i, [terrain.wrecks[i], i * 1.9 + 0.6]); wrecks[i] = was
		if was: var e := spawn("wreck", was[0]); e.yaw = was[1]; e.home = i
## Pulled on a cable: it follows, never pushes. `hopper` is who pulls.
static func trail(at: Vector2, yaw: float, by: Vector2, dt: float) -> Array:
	var d := at - by; if d.length() <= Data.TOW.rope: return [at, yaw]
	var to := by + d.normalized() * float(Data.TOW.rope); return [to, rotate_toward(yaw, atan2(d.x, d.y), minf(1.0, to.distance_to(at) * 0.25 + dt * 0.2))]
func _wreck(e: Ent, dt: float) -> void:
	if e.hopper == 0.0: return
	var h: Ent = ents.get(int(e.hopper)); if h == null or h.lift > 0.0: e.hopper = 0.0; return
	var q := trail(e.pos, e.yaw, h.pos, dt); e.pos = q[0]; e.yaw = q[1]; wrecks[e.home] = [e.pos, e.yaw]
	var b := fac.home(); if b and e.pos.distance_to(b.center()) < Data.TOW.home: _scrap(e)
func _scrap(e: Ent) -> void:
	var d: Dictionary = Data.WRECKS[e.home]; var n := roundi(d.spice * float(crew_def().reserve)); var got := {raw_spice = n}
	for k in d.items: got[k] = roundi(d.items[k] * float(crew_def().reserve))
	refund(got); spice.nat.extracted += n; wrecks[e.home] = []; ents.erase(e.id); fx("scrap", terrain.at(e.pos), e.id)
	toast("Salvaged: %s" % ", ".join(got.keys().map(func(k): return "%s %s" % [Data.fmt(got[k]), Data.ITEMS[k].name.to_lower()])), "good"); _obj("wreck", 1)

## A shield on open sand is louder than a harvester. It says so when that begins, not every second.
func _hum(p: P) -> void:
	var on := p.shield and p.dead <= 0.0 and afoot(p) and not terrain.is_rock(p.pos.x, p.pos.z)
	if on and not p.hum: toast("Your halo calls serpents off the rock", "bad", p.peer)
	p.hum = on
const SWIMS := 26                    ## what a body does that swims, `Figures.SWIM`. The rules know nothing of figures
const CLIMBS := 25                   ## and one that climbs, `Figures.CLIMB`
const QUIET := [Cords.HANG, SWIMS, CLIMBS]   ## who does that is not heard by serpents
## What serpents hear: the works and whoever is out there, or `lure`: what only those hear that a lure has called. Never both, see _worm.
func noises(lure := false) -> Array:
	var r := []; var more := []; for q: Part in having(&"noises"): more.append_array(q.noises().filter(func(n): return (n.size() > 3) == lure))
	if lure: return more
	for e: Ent in ents.values(): if e.kind == "wreck" and e.hopper and not terrain.is_rock(e.pos.x, e.pos.y): var h: Ent = ents.get(int(e.hopper)); if h and h.driver and h.chain == 0: r.append([e.pos, Data.TOW.noise, h.id])
	for e: Ent in ents.values(): if e.kind == "harvester" and e.sub not in Data.LENT and e.lift <= 0.0 and not terrain.is_rock(e.pos.x, e.pos.y) and e.chain == 0 and (e.dig or e.driver or e.auto): r.append([e.pos, (5.0 if e.dig else 2.0) if e.sub == "" else (Data.GIANTS[e.sub].noise if e.dig else 4.0), e.id])
	for b: Factory.B in fac.of("thumper"): if b.timer > 0.0 and not terrain.is_rock(b.center().x, b.center().y): r.append([b.center(), 28.0, 0])   # one may stand on rock against locusts
	for b: Factory.B in fac.of("derrick"): if b.active: r.append([b.center(), 1.2, 0])
	for b: Factory.B in fac.of("worm_pen"): r.append([b.center(), 0.4, 0])
	for p: P in players.values():
		if p.dead <= 0.0 and afoot(p) and not parts.dev.unseen.has(p.peer) and not terrain.is_rock(p.pos.x, p.pos.z) and p.pos.y < terrain.height(p.pos.x, p.pos.z) + 3.0 and not p.anim & 31 in QUIET:
			var l := (0.0 if p.sneak or not p.moving else (1.1 if p.run else 0.4)) + (8.0 if p.shield else 0.0); if l > 0.0: r.append([p.p2(), l, 0])
	r.append_array(more); r = r.filter(func(n): return not parts.brood.keeps_off(n[0])) if parts.brood.kept else r; return parts.wonders.hidden(r)   # where the crooked one has swum round

## The same, as loud as serpents here take it: a horn is a horn, the rest is more or less. In a world without serpents they heed nothing else.
func _heeded(ns: Array) -> Array:
	var k := measure("serpents"); if k == 1.0: return ns
	return ns.map(func(n): return n if _thumping(n[0]) else [n[0], n[1] * k] + n.slice(2)).filter(func(n): return n[1] > 0.0)
func _pick_noise(ns: Array) -> Array:
	var sum := 0.0
	for n in ns: sum += n[1]
	var x := rng.randf() * sum
	for n in ns:
		x -= n[1]; if x <= 0.0: return n
	return ns.back() if ns.size() > 0 else []

## A called worm (a thumper) comes in over the side with the least rock in its way.
## `home`: peer whose lure calls it, or 0. It stays so for its whole life: it hears nothing but lures, never comes up under anybody, and
## only they are warned, as if by their own steps.
func spawn_worm(at: Vector2, rogue := false, called := false, sub := "", prey := "leviathan", lurer := 0) -> Ent:
	var a := rng.randf() * TAU; if called: a = _open_side(at, a)
	var far: float = Data.OLD_WORM.from if sub == "old" else 330.0; var from := at + Vector2(cos(a), sin(a)) * far
	for i in 12:
		if absf(from.x) < 930.0 and absf(from.y) < 930.0 and not terrain.is_rock(from.x, from.y): break
		a += 0.6; from = at + Vector2(cos(a), sin(a)) * far
	var e := spawn("worm", from, sub); e.home = lurer; e.rogue = rogue; e.target = at; e.state = "approach"; e.maxhp = worm_hp(sub); e.hp = e.maxhp; e.yaw = atan2(-(at.x - from.x), -(at.y - from.y))
	fx("wormsign", terrain.at(from), e.id); if lurer: warn("serpent", [], lurer, at); return e
	if rogue: warn("serpent_rogue", [], 0, at)
	elif called: warn("serpent_called", [], 0, at)
	elif sub != "": warn("serpent_old", [prey], 0, at)
	else: warn("serpent", [], 0, at)
	return e
func worm_hp(sub := "") -> float: return Data.WORM_HP * (1.0 + level * 0.12) * lerpf(1.0, float(crew_def().raid), 0.7) * (Data.OLD_WORM.hp if sub == "old" else 1.0)
func _open_side(at: Vector2, a: float) -> float:
	var best := a; var least := 999
	for i in 16:
		var t := a + i * TAU / 16.0; var n := 0; for k in 40: var q := at + Vector2.from_angle(t) * (k + 1) * 8.25; if terrain.is_rock(q.x, q.y) or absf(q.x) > 930.0 or absf(q.y) > 930.0: n += 1
		if n < least: least = n; best = t
	return best
func _thumping(at: Vector2) -> bool:
	for b: Factory.B in fac.of("thumper"): if b.timer > 0.0 and b.center().distance_to(at) < 8.0: return true
	return false
static func _worm_ground(ter: Terrain, q: Vector2, plateau := true) -> bool: return absf(q.x) < 925.0 and absf(q.y) < 925.0 and (plateau and q.length() < Data.PLATEAU_R + 6.0 or not ter.is_rock(q.x, q.y))
## One step of a ridden worm: turns to where the rider looks, but goes round rock and the edge of the map instead of
## stopping at it. The plateau counts as open, because riding home is how you get off, unless `home` is off. Returns x, y, yaw.
## `bar`: asks whether a place is shut to it besides, a keep for one.
static func steer_worm(ter: Terrain, pos: Vector2, yaw: float, want: float, dt: float, plateau := true, speed := Data.WORM_RIDE, bar := Callable()) -> Vector3:
	if bar.is_valid() and bar.call(pos): bar = Callable()   # already in: nothing holds it there
	var open_ := func(q: Vector2) -> bool: return _worm_ground(ter, q, plateau) and not (bar.is_valid() and bar.call(q))
	var free := func(y: float) -> float:   # metres until something is in the way, 28 at most
		for s in [speed * dt * 0.45, 0.4, 0.9, 1.5, 4.0, 7.0, 10.0, 13.5, 17.0, 21.0, 25.0]: if not open_.call(pos + Vector2(-sin(y), -cos(y)) * s): return s
		return 28.0
	var goal := want
	if free.call(want) < 28.0:
		var least := 1e9
		for i in 24: var y := want + i * TAU / 24.0; var c: float = absf(angle_difference(y, want)) + 0.6 * absf(angle_difference(y, yaw)) + (28.0 - free.call(y)) * 0.4; if c < least: least = c; goal = y
	var ahead: bool = free.call(yaw) > 13.0; yaw = rotate_toward(yaw, yaw + angle_difference(yaw, goal), dt * (Data.WORM_TURN if ahead else 2.6))
	var n := pos + Vector2(-sin(yaw), -cos(yaw)) * speed * dt * (1.0 if ahead else 0.45)
	if not open_.call(n):   # nose against the rock: slide off sideways, or turn on the spot
		n = pos + Vector2(-sin(goal), -cos(goal)) * speed * dt * 0.45; if not open_.call(n) and open_.call(pos): n = pos
	return Vector3(n.x, n.y, yaw)
func _rogue(at: Vector2) -> void: ach("worm_escape"); var e := spawn_worm(at, true); e.pos = at; e.state = "emerge"; e.t = 0.0

func _worm(e: Ent, dt: float) -> void:
	if parts.dev.still and e.state != "ride": return
	e.t += dt; var f := Vector2(-sin(e.yaw), -cos(e.yaw))
	if Brood.ours(e.sub) and e.state not in ["ride", "leave"]: parts.brood.moves(e, dt); return
	match e.state:
		"roam":   # it swims by, `span` metres a second: hears, bites and is hurt by nothing
			if e.sub == "old": parts.flood.roam(e, dt); return
			e.pos = e.pos.move_toward(e.to, e.span * dt); if e.pos == e.to: ents.erase(e.id)
		"approach":
			if not e.rogue or e.tid == 0:
				var best := []; var bs := 0.0
				for n in noises(e.home != 0): var s: float = n[1] / (40.0 + n[0].distance_to(e.pos)); if s > bs: bs = s; best = n
				if best.size() > 0: e.target = best[0]; e.tid = 0 if e.rogue else best[2]
				elif not e.rogue and e.t > 6.0 and e.pos.distance_to(e.target) < 90.0: e.state = "circle"; e.t = 0.0; return
			if e.rogue: var b := _rogue_target(e); if b: e.target = b.center(); e.tid = b.id
			var h: Ent = ents.get(e.tid) if not e.rogue else null
			if h and h.kind == "harvester" and h.sub == "" and h.pos.distance_to(e.pos) < 130.0 and h.lift <= 0.0 and _carryall(h): h.lift = 1.0; fx("carryall", terrain.at(h.pos), h.id); toast("Seraph inbound. Harvester lifted", "good"); e.tid = 0; e.state = "circle"; e.t = 0.0; return
			var sp := 15.0 if e.pos.distance_to(e.target) > 60.0 else 20.0
			var d := e.target - e.pos; e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 1.6); var np := e.pos + f * sp * dt
			if terrain.is_rock(np.x, np.y) and not (e.rogue and np.length() > 70.0): e.yaw += dt * 2.5; e.dist += dt
			else: e.pos = np
			if d.length() < 5.0 and e.home != 0: e.state = "circle"; e.t = 0.0; fx("roar", terrain.at(e.pos), e.id)   # a lure called it: it rushes past
			elif d.length() < 5.0: e.state = "emerge"; e.t = 0.0; e.hit = false; fx("emerge", terrain.at(e.pos), e.id)
			elif e.t > 70.0 or e.dist > 12.0: 
				if h and h.driver: ach("close_call", h.driver)
				if not e.rogue and e.home == 0 and _thumping(e.target): threat = 100.0; worm_cd = 6.0   # it could not get here. The thumper still beats, so another tries
				e.state = "leave"; e.t = 0.0
		"emerge":
			if e.t > 1.1 and e.dist >= 0.0: e.dist = -1.0; _bite(e)
			if e.t > 5.0:
				e.dist = 0.0; e.t = 0.0; e.tid = 0
				e.state = "approach" if e.rogue and e.kills < 5 else "circle"
				for p: P in players.values(): if p.p2().distance_to(e.pos) < 120.0: ach("worm_seen", p.peer)
		"circle":
			e.yaw += dt * 0.32; var np := e.pos + f * 9.0 * (Data.JONAH.slow if parts.jonah.full(e.id) else 1.0) * dt
			if terrain.is_rock(np.x, np.y): e.yaw += dt * 2.0
			else: e.pos = np
			for p: P in players.values(): if exposed(p) and not parts.dev.unseen.has(p.peer) and p.p2().distance_to(e.pos) < 5.0 and not has_gear(p, "hooks") and int(e.t * 2.0) != int((e.t - dt) * 2.0): _maul(p, 15.0, e)
			if e.t > 32.0: e.state = "leave"; e.t = 0.0
		"ride":
			var r: P = players.get(e.driver)
			if not r: e.state = "leave"; e.t = 0.0; return
			if trust:   # steered by the rider's machine, see Net._apply_state
				if e.pos.length() < Data.PLATEAU_R + 4.0: _dismount(r); return
				_trample(e, dt); return
			var to := steer_worm(terrain, e.pos, e.yaw, r.yaw, dt, true, Data.WORM_RIDE, fac.kept if Brood.ours(e.sub) else Callable()); var np := Vector2(to.x, to.y)
			if np.length() < Data.PLATEAU_R + 6.0 and terrain.is_rock(np.x, np.y): _dismount(r); return
			e.dist += np.distance_to(e.pos); e.pos = np; e.yaw = to.z
			_trample(e, dt)
		"leave": e.pos += f * 12.0 * dt; if e.t > 7.0: ents.erase(e.id)

func _trample(e: Ent, dt: float) -> void:
	if e.dist > 2000.0: ach("worm_ride_far", e.driver)
	for o: Ent in ents.values(): if on_foot(o) and o.pos.distance_to(e.pos) < 9.0 * Brood.girth(e.sub): hurt_enemy(o, 400.0 * dt); if o.hp <= 0.0: ach("first_kill", e.driver)
	var r: P = players.get(e.driver); if not r or Brood.ours(e.sub): return   # those of the brood never tire
	if e.t > Data.WORM_TIRE: _dismount(r)
	elif e.t > Data.WORM_TIRE - 15.0 and e.t - dt <= Data.WORM_TIRE - 15.0: toast("The serpent tires. It dives in 15 s", "bad", r.peer)
func _rogue_target(e: Ent) -> Factory.B:
	var cur: Factory.B = fac.all.get(e.tid); if cur: return cur
	return fac.all.get(fac.nat.lured(e.pos.x, e.pos.y))
func _docks() -> int:
	var n := 0
	for b: Factory.B in fac.of("dock"): n += b.def.get("lifts", 3)
	return n
func _carryall(_h: Ent) -> bool:
	var up := 0
	for o: Ent in ents.values(): if o.lift > 0.0 and o.sub == "": up += 1
	return up < _docks() and fac.lit("dock")
## A serpent's blow, as much of it as the parts let through.
func _maul(p: P, n: float, e: Ent, by := 0, reach := 0.0) -> void:
	for q: Part in having(&"spare"): n = q.spare(p, n, e)
	if n > 0.0: hurt_player(p, n, e.pos, true, by, reach)
## How far from it people are still between them.
func jaws(e: Ent) -> float: return Data.OLD_WORM.bite if e.sub == "old" else 12.0
func _bite(e: Ent) -> void:
	var reach := jaws(e); var hard := maxf(measure("serpents"), Data.MEASURES.serpents.steps.weak)   # one that was called bites, too
	for o: Ent in ents.values():
		if o == e or o.sub in Data.LENT or o.lift > 0.0 or o.pos.distance_to(e.pos) > maxf(reach, 26.0 if Data.GIANTS.has(o.sub) else 0.0): continue
		if o.kind == "harvester":
			o.hp -= 380.0 * hard * parts.callings.wheel(o, "hull") if e.sub == "" else (o.maxhp * Data.GIANTS[o.sub].bite * hard if Data.GIANTS.has(o.sub) else 9999.0); o.hopper *= 0.25 if o.sub == "" else 0.7
			if o.hp <= 0.0:
				var d: P = players.get(o.driver); if d: _exit(d); if not parts.jonah.sweep(d, e): _maul(d, 60.0, e)
				ents.erase(o.id); toast("A serpent cast down a harvester" if o.sub == "" else "The old serpent cast down the %s" % o.sub, "bad", 0, o.pos); ach("eaten" if o.sub == "" else "leviathan_eaten"); fx("eaten", terrain.at(o.pos))
				if Data.GIANTS.has(o.sub): happen("giant_lost", "", [o.sub])
				else: happen("eaten", d.name if d else "", [o.sub])
			elif Data.GIANTS.has(o.sub) and e.sub == "old": toast("The %s limps. Bring it home to mend" % o.sub, "bad", 0, o.pos)
		elif o.kind == "chariot": parts.chariots.bitten(o)
		elif on_foot(o): hurt_enemy(o, 500.0)
		elif o.kind == "guard": ents.erase(o.id)
	for p: P in players.values(): if afoot(p) and not parts.dev.unseen.has(p.peer) and p.p2().distance_to(e.pos) < reach - 2.0: _maul(p, minf(85.0 * hard, 95.0), e, e.id, reach)
	for b: Factory.B in fac.all.values(): if b.kind != "hub" and not b.kind in Factory.RAILS and b.center().distance_to(e.pos) < (7.0 if e.sub == "" else reach * 0.5) + b.size: hurt_building(b, 420.0 * hard if b.kind != "thumper" else 999.0); if e.rogue: e.kills += 1
	_seats()   # whoever was on what it cast down stands on the ground now, after the blow

# ---------------------------------------------------------------- raids
## How a raid goes is in the part `raids`. `raid`, `raid_t` and `raids_won` stay here, because everybody asks for them.
func start_raid(house := -1, scale := 1.0) -> void: parts.raids.start(house, scale)
func raid_budget() -> float: return parts.raids.size()
func _raid_second() -> void: parts.raids.pace()
func _end_raid(won: bool) -> void: parts.raids.end(won)

func _tile(p: Vector2) -> Factory.B: return fac.at(Vector2i(floori(p.x / Data.TILE), floori(p.y / Data.TILE)))
## Raiders think in Rust, all of them at once, see native/src/foes.rs. Their blows are judged here.
## Whoever is thrown thinks nothing: the part `jawbone` flies them. They go along as a sort Rust does not know, so it leaves them as they are and the others
## still keep out of their way. Whoever hangs in the claws of an eagle, or falls from there, is not among them at all, see the part `wings`.
const FOE := ["walk", "wind", "stagger", "", "", "guard", "open", "aside"]; static var SORTS: Array = Data.ENEMIES.keys(); const ROW := 25   ## numbers in a row there
var _wits: NativeFoes; var _alone := false
func _foes(dt: float) -> void:
	var L := []; var posts := PackedVector2Array(); for p: P in players.values(): p.heavy = p.heavy + dt if p.anim & 31 == 5 else 0.0
	for e: Ent in ents.values():
		if on_foot(e) and e.sub != "works" and not Data.ENEMIES[e.sub].get("captain", false): L.append(e)   # a captain thinks in the part `captains`
		elif e.kind == "guard": posts.append(e.pos)
	if L.is_empty() or parts.dev.still: return
	var alone := raids_won == 0 and not raid.is_empty()   # in the very first raid they come one after the other
	if _wits == null or alone != _alone:
		_alone = alone; _wits = NativeFoes.new(); var v := PackedFloat32Array(); for k in SORTS: var d: Dictionary = Data.ENEMIES[k]; v.append_array([d.speed, d.range, d.wind, d.cd, 0.0 if d.get("thing", false) else 6.0 if k in ["saboteur", "chief3"] else 26.0, float(fences(k) and not steadfast(k)), float(k != "saboteur" and d.range > 0.0), float(steadfast(k))])
		var f := Data.FIGHT; _wits.setup(v, PackedFloat32Array([f.up, f.open, f.aside, f.again, 1 if alone else f.ring, f.round])); _wits.forts(parts.strongholds.fort)
	var prey := PackedVector3Array(); var draws := PackedByteArray(); var ups := PackedFloat32Array(); for p: P in players.values():
		if p.dead <= 0.0 and exposed(p) and not _out_of_reach(p) and not parts.dev.unseen.has(p.peer): prey.append(Vector3(p.pos.x, p.pos.z, p.look)); ups.append(p.pos.y); draws.append(int(p.anim & 31 == 10 or p.heavy > 0.0 and p.heavy < 0.25))   # Figures.WIND, and HEAVY until the blade is down
	var a := PackedFloat32Array()   # a gunner under water comes as close as a raider: there is nothing to shoot at from there
	for e: Ent in L: a.append_array([e.id, SORTS.size() if e.state == "thrown" else 0 if Data.ENEMIES[e.sub].range > 6.0 and _over_head(e.pos) else SORTS.find(e.sub), e.pos.x, e.pos.y, e.yaw, maxi(FOE.find(e.state), 0), e.t, e.cd, e.target.x, e.target.y, e.tid, e.dist, e.veer, e.post.x, e.post.y, e.leash, e.goal.x, e.goal.y, e.reach, e.way, e.heart, e.again, float(e.owes), e.turn, 0.0])
	var bait: Vector3 = parts.scapegoat.bait(); if bait.z > 0.0 and not Array(prey).any(func(q): return q.x == bait.x and q.y == bait.y): bait.z = -1.0
	_aims(L); _wits.walls(terrain.standing, ups); a = _wits.step(dt, a, prey, draws, posts, bait, parts.beasts.lions(), PackedInt32Array(parts.beasts.shy.keys()), _aim[0], _aim[1], fac.nat, terrain.nat); var i := 0; var blows := []
	for e: Ent in L:
		if e.state == "thrown": i += ROW; continue
		var n := int(a[i + 5]); e.pos = parts.strongholds.past(e, e.pos, e.pos.lerp(Vector2(a[i + 2], a[i + 3]), parts.arms.pace(e))); e.yaw = a[i + 4]; e.t = a[i + 6]; e.cd = a[i + 7]; e.target = Vector2(a[i + 8], a[i + 9]); e.tid = int(a[i + 10]); e.dist = a[i + 11]; e.veer = a[i + 12]; e.again = a[i + 21]; e.owes = a[i + 22] > 0.0; e.turn = a[i + 23]; e.auto = a[i + 24] > 0.0; i += ROW
		if n == 3: n = 6 if e.owes else 0; e.owes = false; blows.append(e)
		elif n == 4: n = 2; parts.beasts.flinched(e)
		e.state = FOE[n]
	for e: Ent in blows: if ents.has(e.id): _enemy_strike(e, Data.ENEMIES[e.sub])

## What a wall of raiders and saboteurs go for, looked up once a second while there are such: bulwarks, eyes and bows, and what works.
var _aim := [PackedVector3Array(), PackedVector3Array()]; var _aim_t := [-1e9, -1e9]
func _aims(L: Array) -> void:
	for k in 2:
		if absf(time - _aim_t[k]) < 1.0 or not L.any(func(e): return e.way == [1, 4][k]): continue
		_aim_t[k] = time; var v := PackedVector3Array(); for b: Factory.B in fac.machines: if b.kind in ["wall", "turret", "harpoon"] if k == 0 else b.def.cat in ["Production", "Manna", "Power"]: var c := b.center(); v.append(Vector3(c.x, c.y, b.id))
		_aim[k] = v
func _enemy_strike(e: Ent, d: Dictionary) -> void:
	var dmg: float = d.dmg * (1.0 + level * 0.045) * difficulty * parts.arms.dulled(e)
	if e.dist > 0.5 and _over_head(e.pos): return
	if d.range > 6.0: fx("dart", terrain.at(e.pos) + Vector3.UP * 1.4, terrain.at(e.target) + Vector3.UP * 1.1)
	var done := false
	if e.dist > 0.5:
		var f := Vector2(-sin(e.yaw), -cos(e.yaw))
		for p: P in players.values():
			var q := p.p2() - e.pos
			if p.dead <= 0.0 and (p.vehicle and not _over(p, d.range) or exposed(p)) and not _out_of_reach(p) and not parts.dev.unseen.has(p.peer) and q.length() < d.range + 0.6 and fac.wall(terrain.at(e.pos), p.pos, false) == null and KeepWalls.between(terrain, KeepWalls.feet(terrain, e.pos), p.pos) and parts.strongholds.sees(e.pos, p.p2()) and f.dot(q.normalized()) > (0.985 if d.range > 6.0 else 0.4): hurt_player(p, dmg, e.pos, d.range < 6.0, e.id, d.range if d.range < 6.0 else 0.0); done = true; break
		if not done: for g: Ent in ents.values(): if g.kind == "guard" and g.pos.distance_to(e.pos) < d.range + 0.6 and KeepWalls.clear(terrain, KeepWalls.feet(terrain, e.pos), g.pos) and parts.strongholds.sees(e.pos, g.pos):
			g.hp -= dmg; if g.hp <= 0.0: ents.erase(g.id); fx("death", terrain.at(g.pos), [g.id, "guard", g.yaw])
			break
	else:
		var b: Factory.B = fac.all.get(e.tid)
		if b: hurt_building(b, dmg * float(d.get("burn", d.dmg)) / float(d.dmg) * (1.0 if d.range < 6.0 else 0.5)); fx("bash" if e.sub != "saboteur" else "explode", terrain.at(e.target) + Vector3.UP); if e.sub == "saboteur": hurt_enemy(e, 25.0)
## Whoever flies so high above it that no blow of that reach gets there.
func _over(p: P, reach: float) -> bool: var e: Ent = ents.get(p.vehicle); return e != null and e.kind in Data.FLIES and e.y - terrain.height(e.pos.x, e.pos.y) > reach + 2.0
func _guard(e: Ent, dt: float) -> void:
	e.t += dt; e.cd = maxf(0.0, e.cd - dt); if e.band: parts.raids.ally(e, dt); return
	var station: Factory.B = fac.all.get(e.home)
	if not station: ents.erase(e.id); return
	var lead: P = parts.watchmen.leader(e.home); if lead: parts.watchmen.go_with(e, dt, lead); return   # they went along
	var foe: Ent = null; var bd := 70.0; var post := station.center()   # nobody lures them off, and they pick no fight with a camp that keeps to itself
	for o: Ent in ents.values(): if on_foot(o) and o.sub != "works" and o.pos.distance_to(post) < Data.HELD.watch and not Strongholds.home(o): var q := o.pos.distance_to(e.pos); if q < bd: bd = q; foe = o
	var to := foe.pos if foe else station.center() + Vector2.from_angle(e.id * 2.1) * 6.0; var d := to - e.pos
	if d.length() > 0.5: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 7.0)
	if foe and bd < 2.6:
		e.state = "fight"; if e.cd <= 0.0: e.cd = 1.2; e.state = "wind"; hurt_enemy(foe, (16.0 + level * 2.0) * Data.psalm(psalms, "shelter") * mod("strike") * parts.arms.best() * parts.writings.harm(station))
	elif d.length() > 1.5: e.state = "walk"; e.pos += d.normalized() * 5.2 * dt
	else: e.state = "idle"

# ---------------------------------------------------------------- once a second
## Seconds until a whirlwind that can be seen coming, or 0.
func storm_in() -> float:
	var k := mod("storm"); if storming or storm_t <= 0.0 or k <= 0.0 or storm_t > Data.STORM_WARN * k or calm(): return 0.0
	return storm_t / k
func _second() -> void:
	for k in glut.keys(): glut[k] *= exp(-1.0 / Data.MARKET_RECOVERY); if absf(glut[k]) < 0.5: glut.erase(k)
	if not storming:
		storm = maxf(0.0, storm - 0.05); var seen := storm_in() > 0.0; if not calm(): storm_t -= mod("storm")
		if not seen and storm_in() > 0.0: toast("The wind turns. A whirlwind comes in a minute", "worm")
		if storm_t <= 0.0: storming = true; storm_t = rng.randf_range(90.0, 170.0); toast("A whirlwind. Wind flowers love it, you will not", "worm")
	else:
		storm_t -= 1.0; storm = minf(1.0, storm + 0.05); if storm_t <= 0.0: storming = false; storm_t = rng.randf_range(900.0, 1700.0)
	# worms
	var ns := _heeded(noises()); var loud := 0.0; var wheels := 0.0
	for n in ns:
		if ents.has(n[2]): wheels += n[1]
		else: loud += n[1]
	loud += minf(wheels, Data.FLEET_NOISE)   # what is louder than a harvester calls something else, see _giant
	worm_cd -= 1.0
	@warning_ignore("integer_division")
	if _serpents() < 1 + level / 6: threat += minf(loud, 14.0) * 0.083 * mod("serpent_ears") * mod("serpents") * parts.fertile.stir(ns)
	threat = maxf(0.0, threat - (0.4 if loud < 0.5 and not resting() else 0.0))
	if threat >= 100.0 and worm_cd <= 0.0 and ns.size() > 0 and mod("serpents") > 0.0: threat = 0.0; worm_cd = 45.0; var at: Vector2 = _pick_noise(ns)[0]; spawn_worm(at, false, _thumping(at))
	threat = minf(threat, 100.0)
	if level >= Data.ROGUE.rank: rogue_t -= mod("serpents") * measure("serpents"); if rogue_t <= 0.0: rogue_t = rng.randf_range(Data.ROGUE.every.x, Data.ROGUE.every.y); var b := _rogue_target(Ent.new()); if b: spawn_worm(b.center(), true)
	if not _laid: _laid = true; _lay_wrecks()
	for p: P in players.values(): _hum(p)
	_suits(); _wings(); _raid_second(); _towers(); _contracts_second(); _progress()
	if not calm(): _beasts()
	for b: Factory.B in fac.of("station"): if b.timer > 0.0: b.timer = maxf(0.0, b.timer - 1.0)
	for p: P in players.values(): p.greet += 1; if p.greet == 6 and gifts.has("study") and fac.station("study", p.p2()) == null: toast("Stations needed now. First ones free: {build}", "good", p.peer)
	_folk_second(); if aboard: _keep_second()
	guards_t -= 1.0
	if guards_t <= 0.0:
		guards_t = 20.0; var have := {}
		for e: Ent in ents.values(): if e.kind == "guard": have[e.home] = have.get(e.home, 0) + 1
		for b: Factory.B in fac.of("barracks"): if not fac.rested.has(b.id) and have.get(b.id, 0) + parts.watchmen.down(b.id) < b.def.guards: var g := spawn("guard", b.center() + Vector2(4.5, 0)); g.home = b.id; g.maxhp = 120.0 + level * 12.0; g.hp = g.maxhp
	if fac.made.get("plate", 0) > 0: deed("first_plate")
	_obj_look()
	if credits >= 1000000.0: deed("million")
	if time >= 108000.0: deed("clock_30")
	if stats.get("auto_sold", 0) > 0: deed("first_sale")
	for q: Part in having(&"second"): q.second()

## Horns that sound and pits that starve. On the day of rest and in the flood both wait where they are.
func _beasts() -> void:
	for b: Factory.B in fac.of("thumper").duplicate(): if b.timer > 0.0: b.timer = maxf(0.0, b.timer - 1.0); _drum(b)
	for b: Factory.B in fac.of("worm_pen").duplicate():
		if b.idle > Data.PEN.out: toast("A starving serpent broke out of its basket", "worm", 0, b.center()); _kill_building(b)
		elif b.idle > Data.PEN.warn and b.idle <= Data.PEN.warn + 1.0: toast("A serpent basket has no feed. It breaks out in %d min" % roundi((Data.PEN.out - Data.PEN.warn) / 60.0), "worm", 0, b.center())

## Nobody can fly any more: whoever is up there gets time to come down. Then the wheel lands by itself, the cherub finds its own way.
func _wings() -> void:
	if mod("flight") > 0.0: _fold.clear(); return
	for e: Ent in ents.values():
		var p: P = players.get(e.driver) if e.kind in Data.FLIES else null
		if p == null: _fold.erase(e.id); continue
		if not _fold.has(e.id): _fold[e.id] = Data.FOLD; toast("Wings fold in %d s. Come down" % Data.FOLD, "bad", p.peer); continue
		_fold[e.id] -= 1.0; if _fold[e.id] > 0.0: continue
		_fold.erase(e.id); _exit(p); if lands(e): come_down(e)
var _fold := {}                    ## id of what flies -> seconds until its wings fold
## What comes down by itself once nobody flies it. The cherub knows a way of its own.
static func lands(e: Ent) -> bool: return e.kind in Data.FLIES and e.kind != "airlifter"
func come_down(e: Ent) -> void: e.state = "land"; e.to = _clear(e.pos)
func aloft(e: Ent) -> bool: return e.y > fac.floor_at(e.pos, terrain.height(e.pos.x, e.pos.y)) + 0.5
## Straight down, unless something stands there.
func _clear(q: Vector2) -> Vector2:
	var b := _tile(q); return _apron(q) if b and b.type not in Factory.DECKS or fac.piece(Vector2i((q / Data.TILE).floor()), 0) or fac.kept(q) else q

## Those that a lure called take no place among these, nor those that only pass.
func _serpents() -> int: return ents.values().filter(func(e): return e.kind == "worm" and e.home == 0 and e.sub not in Data.LENT and not Brood.ours(e.sub) and e.hp > 0.0 and e.state != "roam").size()
## In deep sand somebody is always listening. Each stake gets one worm at a time.
func _drum(b: Factory.B) -> void:
	if terrain.deep_at(b.center()) < 0 or parts.brood.keeps_off(b.center()): return
	@warning_ignore("integer_division")
	b.data.call = b.data.get("call", 0) + 1; if b.data.call < Data.DRUM_CALL or _serpents() >= 2 + level / 6: return
	b.data.call = -50; stats.called = stats.get("called", 0) + 1; spawn_worm(b.center())
## Everything that moves for the eye: machines at work and stakes that drum.
func active_ids() -> PackedInt32Array:
	if resting(): return PackedInt32Array()
	var r := fac.nat.active_ids()
	for b: Factory.B in fac.of("thumper") + fac.of("station"): if b.timer > 0.0: r.append(b.id)
	return r

func _towers() -> void:
	for b: Factory.B in fac.struck.values(): if fac.all.has(b.id): _upd(b)
	fac.struck.clear(); for k in 3: watch(fac.of("turret").filter(func(b): return Factory.group(b) == k and not fac.rested.has(b.id)), maxf(0.12, fac.nat.shares()[k]), func(b: Factory.B): return terrain.at(b.center()), func(b: Factory.B, to: Vector3): fx("tracer", terrain.at(b.center()) + Vector3.UP * 2.2, to), parts.writings.fed)
	parts.writings.bows()
	for b: Factory.B in fac.of("repair"): if not fac.rested.has(b.id): balm(b.center(), b.def.range, fac.fed(b))
## Watching eyes, on the ground and on the back of the Behemoth, see Village: each strikes the nearest enemy it sees. power: how much of what they need they get,
## place: where one of them is, shot: called with it and what it strikes.
## fed: has this one been led glass? Those on the deck have no streams.
func watch(eyes: Array, power: float, place: Callable, shot: Callable, fed := Callable()) -> void:
	if eyes.is_empty(): return
	var L := []; var at := PackedVector2Array(); for e: Ent in ents.values(): if on_foot(e) and e.sub != "works": L.append(e); at.append(e.pos)
	var dps := power * (1.0 + level * 0.06) * Data.psalm(psalms, "shelter") * mod("strike"); var sight := mod("sight"); var posts: Array = parts.callings.posts()
	for b: Factory.B in eyes.duplicate():
		if L.is_empty(): return
		var c: Vector3 = place.call(b); var more: bool = fed.is_valid() and fed.call(b); var i := NativeFoes.nearest(at, Vector2(c.x, c.z), (b.def.range + (Data.SUPPLY.more if more else 0.0)) * sight); if i < 0: continue
		if more: fac.nat.burn(b.id, 1.0)
		var e: Ent = L[i]; shot.call(b, terrain.at(e.pos) + Vector3.UP * 1.2); hurt_enemy(e, b.def.dps * dps * Callings.watched(Vector2(c.x, c.z), posts) * (b.def.get("pierce", 0.5) if Data.ENEMIES[e.sub].shield else 1.0))
		if not ents.has(e.id): L.remove_at(i); at.remove_at(i)
## One balm for a second: the first worn piece in reach and every harvester but `not_`.
func balm(c: Vector2, far: float, power: float, not_: Ent = null) -> void:
	for o: Factory.B in fac.worn.keys().map(func(k): return fac.all[k]): if o.center().distance_to(c) < far: o.hp = minf(o.maxhp, o.hp + 12.0 * power); _upd(o); break
	for e: Ent in ents.values(): if e != not_ and e.kind == "harvester" and e.pos.distance_to(c) < far: e.hp = minf(e.maxhp, e.hp + 10.0 * power)

func _contracts_second() -> void:
	for c in contracts.duplicate():
		var was: float = c.left; c.left -= mod("contracts")
		if c.on and was > Data.CONTRACT_WARN and c.left <= Data.CONTRACT_WARN and c.left > 0.0: _warn(c)   # crossed just now, so not again after loading
		if c.left <= 0.0: contracts.erase(c); refund({c.item: c.get("got", 0)}); if c.on: toast("%s is offended: contract failed%s" % [Data.HOUSES[c.house].name, ". What you delivered is back" if c.get("got", 0) else ""], "bad"); parts.wrath.failed(c.house)
	contract_t -= mod("contracts")
	if contract_t <= 0.0 and level >= 2:
		contract_t = rng.randf_range(300.0, 540.0); if contracts.size() >= 3: return
		var l := range(4); if parts.has("parley"): l += parts.parley.traders()   # a trade pact: drawn twice as often
		var h: int = l[rng.randi_range(0, l.size() - 1)]; var opts := []
		for w in Data.HOUSES[h].wants: if fac.made.get(w, 0) > 30: opts.append(w)
		if fac.made.get("plate", 0) > 100 and opts.is_empty(): opts = ["plate", "gear"] if fac.made.get("gear", 0) > 30 else ["plate"]
		if opts.is_empty(): return
		var it: String = opts[rng.randi() % opts.size()]; var n := int(clampf(fac.made[it] * 0.06 + 20.0, 20.0, float(Data.ITEMS[it].depth) * 0.5)); 
		contracts.append({house = h, item = it, n = n, pay = snappedf(n * float(Data.ITEMS[it].value) * 1.6 * parts.wrath.pays(h), 1.0), left = 600.0, on = false}); toast("%s offers a contract" % Data.HOUSES[h].name)
## An accepted contract is about to run out. What is missing is what the house still wants, unless the stores hold it all.
func _warn(c: Dictionary) -> void:
	var n: int = c.n - c.get("got", 0); var what: String = Data.ITEMS[c.item].name.to_lower(); var who: String = Data.HOUSES[c.house].name
	var t := "deliver your %s to %s" % [what, who] if storage.get(c.item, 0) >= n else "%s still wants %d %s" % [who, n, what]
	toast("%d minutes left: %s" % [roundi(Data.CONTRACT_WARN / 60.0), t], "bad")
## Which contract they mean: [place in the list, item, house]. The list may have moved up while the word was on its way. -1: it is gone.
func _offer(a: Array) -> int:
	var fits := func(i: int) -> bool: return a.size() < 3 or contracts[i].item == a[1] and contracts[i].house == a[2]
	if a[0] is int and a[0] >= 0 and a[0] < contracts.size() and fits.call(a[0]): return a[0]
	return -1 if a.size() < 3 else range(contracts.size()).filter(fits).reduce(func(x, i): return i if x < 0 else x, -1)
## As much as there is, as often as they like: the house pays once it has all of it. What came too little for goes back when the time is up.
func _deliver(p: P, i: int) -> void:
	if i < 0: return
	var c: Dictionary = contracts[i]
	var n := mini(storage.get(c.item, 0), c.n - c.get("got", 0))
	if not c.on or n < 1: toast("Not enough %s" % Data.ITEMS[c.item].name.to_lower(), "bad", p.peer); return
	storage[c.item] -= n; c.got = c.get("got", 0) + n; if c.got < c.n: toast("Delivered %d %s, %d to go" % [n, Data.ITEMS[c.item].name.to_lower(), c.n - c.got], "good", p.peer); return
	credits += c.pay; contracts.erase(c); toast("Contract filled: +%s talents" % Data.fmt(c.pay), "good"); parts.wrath.filled(c.house)

## `loud` off: for all but the last of many at once.
func rank_up(loud := true) -> void:
	level += 1; if loud: emit.call("prophecy", level, 0)
	parts.offering.ranked()
	happen("rank", "", [level]); if level == 3: parts.wrath.grown_up()
	if level == 15: great = true; if measure("serpents") > 0.0: spawn_worm(Data.erg_center(7), true)
var _grow := 0.0; var _thin := {}; var _legend := -1   ## seconds of wind not yet used, fields already called empty, steps already told
var _laid := false
func _progress() -> void:
	spice.set_claims(claims); stats.extracted = spice.extracted
	_grow += Data.STORM_GROW if storming else 1.0; if _grow >= 4.0: spice.grow_on(_grow * mod("regrow") / Data.REGROW, parts.land.nat); _grow = 0.0
	for e in claims.size():
		if not claims[e]: continue
		var share := spice.erg_left[e] / spice.erg_total[e]
		if share > 0.25: _thin.erase(e)
		if share < 0.06 and not _thin.has(e):
			_thin[e] = true
			if _legend >= 0: toast("%s is nearly empty. Dew and storms refill it" % Data.ERGS[e].name, "faith", 0, Data.erg_center(e))
	var f := spice.fraction() if spice.extracted < spice.reserve - 1.0 else 1.0
	while level + 1 < Data.PROPHECIES.size() and f >= Data.PROPHECIES[level + 1].pct and not (level == 14 and resting()):   # the last rank brings what may not come now
		if parts.offering.lacks() or parts.offering.wanted(level + 1): parts.offering.want(); break   # goods or a fight are wanting, see the part `offering`
		rank_up()
	if f >= 0.5: ach("half")
	var l := Data.legend(spice.extracted, spice.reserve)
	if l > _legend and _legend >= 0: toast("%s. The market takes %d %% more" % [Data.title(level, spice.extracted, spice.reserve), roundi(l * Data.LEGEND_DEPTH * 100.0)], "faith")
	_legend = l
	if f >= 1.0 and not finished: finished = true; ach("messiah"); emit.call("finale", {time = time, earned = stats.get("earned", 0.0), kills = stats.get("kills", 0), made = fac.made}, 0)

# ---------------------------------------------------------------- snapshots and saves
func ent_snapshot() -> Array:
	var r := []
	for e: Ent in ents.values():
		r.append([e.id, e.kind, e.sub, snappedf(e.pos.x, 0.01), snappedf(e.pos.y, 0.01), snappedf(e.yaw, 0.001), e.state, snappedf(e.t, 0.01), snappedf(e.hp / e.maxhp, 0.01), e.driver, e.hopper, (3.0 if e.queue > 0.0 else (1.0 + e.call / Data.AIRLIFTER.wait if e.call > 0.0 else e.lift)) if e.kind == "harvester" else e.y, e.dig and e.t > 0.0 if e.kind == "harvester" else e.heart <= 0.0 if e.kind == "enemy" else e.rogue, e.house, e.auto])
	return r
func player_snapshot() -> Array:
	var r := []
	for p: P in players.values():
		var e: Ent = ents.get(p.on) if p.on > 0 and p.seat == WALKS else null; var turn := p.turn if e else 0.0   # on the deck all of it counts from the hull, so nobody hears of its turning twice
		r.append([p.peer, p.deck if e else p.pos, snappedf(p.yaw - turn, 0.01), snappedf(p.pitch, 0.01), p.anim, p.vehicle, p.worm, p.dead > 0.0, p.shield and p.shield_hp > 0.0, p.stamp, p.steer, p.steer_yaw, p.look - turn, p.on, p.seat, p.arm, p.only])
	return r
## What a player sees of themselves. seq tells their machine which of its own guesses are now included.
func me(peer: int) -> Array: var p: P = players.get(peer); return [ceilf(p.hp), p.pack, ceilf(p.dead), ceilf(p.shield_hp), 100.0, p.seq] if p else []
func belt_snapshot() -> PackedByteArray: return fac.nat.belt_bytes()

const SAVE_KEYS := ["seed", "crew", "planet", "storage", "credits", "techs", "psalms", "level", "claims", "glut", "time", "clock", "days", "storm", "storm_t", "storming", "threat", "worm_cd", "rogue_t", "raid_t", "great", "raids_won", "contracts", "contract_t", "rep", "stats", "obj_n", "put_off", "finished", "next_ent", "ruins", "beds", "wrecks", "gifts", "gear", "goals", "hoard", "rules", "folk", "kin", "stays", "salt", "covenant", "brought"]
## 4 since 0.5.0: 0.4.19 writes 3, takes a 3 with buildings it does not know for damaged and goes on with an older copy. A 4 it refuses.
## 5 since 0.5.4: the posts of scarlet cords, which 0.5.3 does not know.
## 6 after 0.5.7: `dug` in the place of `amt`. Of the ground only what is missing from it, so a save takes a third of the room.
## 7 since 0.6.0: the nest is a new building, and two kinds of birds stand among the vehicles. An older version would take them for damage as well. One number for all of 0.6.0.
## 8 after 0.6.0: shafts, pillars and hoists, of which some stand in the caverns, the altar, the harbour, the potter's house, the temple of Solomon and the tables of stone are new buildings, and so are fields, vines, hives, folds, houses of bread and tables.
## 9 after 0.6.2: Jacob's ladder, golden pots and brazen rods, of which the last two stand in the clouds.
## It has the golden pot of manna as well, which the treasury of the scrolls brings home.
## And the tent in the field.
const FORMAT := 9
const KINDS := {seed = TYPE_INT, crew = TYPE_INT, planet = TYPE_INT, buildings = TYPE_ARRAY, harvesters = TYPE_ARRAY, storage = TYPE_DICTIONARY, techs = TYPE_DICTIONARY, claims = TYPE_ARRAY, stats = TYPE_DICTIONARY, level = TYPE_INT}
## What else a save may say, and of what kind. A world that goes from hand to hand was written by somebody else's machine.
const SHAPES := {psalms = TYPE_DICTIONARY, glut = TYPE_DICTIONARY, days = TYPE_INT, storming = TYPE_BOOL, great = TYPE_BOOL, raids_won = TYPE_INT, contracts = TYPE_ARRAY, rep = TYPE_ARRAY, finished = TYPE_BOOL, next_ent = TYPE_INT, ruins = TYPE_ARRAY, beds = TYPE_DICTIONARY, wrecks = TYPE_DICTIONARY, gifts = TYPE_DICTIONARY, gear = TYPE_DICTIONARY, pin = TYPE_ARRAY, goals = TYPE_ARRAY, hoard = TYPE_DICTIONARY, made = TYPE_DICTIONARY, parts = TYPE_DICTIONARY}
const NUMBERS := ["credits", "extracted", "time"]; const MAYBE := ["clock", "storm", "storm_t", "threat", "worm_cd", "rogue_t", "raid_t", "contract_t", "obj_n"]
static func _number(x: Variant) -> bool: return (x is float or x is int) and is_finite(x)
## `whole` off leaves the buildings out, for whoever adds them later: `Factory.rows(fac.capture())`.
func to_save(whole := true) -> Dictionary:
	var d := {format = FORMAT, buildings = fac.save() if whole else [], made = fac.made, next_id = fac.next_id, dug = spice.nat.dug(), held = spice.reserve, extracted = spice.extracted, harvesters = []}
	for k in SAVE_KEYS: d[k] = get(k)
	d.parts = _kept.duplicate(); for q: Part in parts.values(): var own := q.keep(); if own: d.parts[q.id] = own
	d.step = Data.OBJECTIVES[objective].id if objective < Data.OBJECTIVES.size() else ""
	d.storage = storage.duplicate(); for p: P in players.values(): for k in p.pack: d.storage[k] = d.storage.get(k, 0) + p.pack[k]
	for p: P in players.values(): if p.press != "": for k in Data.PRESS[p.press]: d.storage[k] = d.storage.get(k, 0) + Data.PRESS[p.press][k]   # nobody is aboard when it is opened again
	for r in aboard.values(): var g := Passing.goods(r); for k in g: d.storage[k] = d.storage.get(k, 0) + g[k]
	for e: Ent in ents.values(): if e.kind in Data.DRIVEN and e.sub not in Data.LENT: d.harvesters.append([e.id, e.kind, e.to if e.state in ["out", "land"] or e.sub != "" and e.lift > 0.0 else _clear(e.pos) if lands(e) and aloft(e) else e.pos, e.yaw, e.hp, e.maxhp, e.hopper, e.auto, e.sub])   # caught in the air, it has landed when the save is opened
	var out := Passing.now(self, ["enemy"]); if out: d.now = out   # or whoever closes the world in time has no raid
	return d
## The whole world for another machine that takes over, while the peers in `staying` stay in it: what they carry and where they are goes along, see
## Passing, and so do the serpents. Everybody else leaves, so their things go to the stores as ever. It opens like any save.
func to_pass(staying: Array, whole := true) -> Dictionary:
	var d := to_save(whole); var going := aboard.duplicate(true)
	for k in going: _take_out(d.storage, Passing.goods(going[k]))
	for p: P in players.values(): if p.peer in staying and p.id != "" and not going.has(p.id): going[p.id] = Passing.of(self, p); _take_out(d.storage, Passing.goods(going[p.id]))
	d.aboard = going; d.now = Passing.now(self); return d
static func _take_out(from: Dictionary, g: Dictionary) -> void: for k in g: from[k] -= g[k]
## Can this be opened? Asked before anything is built from it, so a strange file ends in a message and not in half a world.
static func sound(d: Variant) -> bool: return fault(d) == ""
## Why it cannot, in a few words for the log that name the key: "credits is nan". "" when it can. Also asked before a save is written, on a worker thread,
## so it looks at nothing but what it is given.
static func fault(d: Variant) -> String:
	if not d is Dictionary: return "no save"
	if not d.get("format") is int or d.format < 1 or d.format > FORMAT: return "format is %s" % [d.get("format")]
	for k in KINDS: if typeof(d.get(k)) != KINDS[k]: return "%s is %s" % [k, type_string(typeof(d.get(k)))]
	if d.format < 6 and (not d.get("amt") is PackedFloat32Array or d.amt.size() != 65536): return "amt is not the ground"
	if d.format > 5 and (not d.get("dug") is PackedByteArray or d.dug.size() % 6 or d.dug.size() > 65536 * 6): return "dug is not what was dug"
	if d.format > 5 and not _number(d.get("held")): return "held is %s" % [d.get("held")]
	if d.crew < 0 or d.crew >= Data.CREWS.size(): return "crew is %d" % d.crew
	if not d.has("made"): return "made is missing"
	if d.format > 2 and not d.get("parts") is Dictionary: return "parts is missing"
	for k in SHAPES: if d.has(k) and typeof(d[k]) != SHAPES[k]: return "%s is %s" % [k, type_string(typeof(d[k]))]
	for k in NUMBERS: if not _number(d.get(k)): return "%s is %s" % [k, d.get(k)]
	for k in MAYBE: if d.has(k) and not _number(d[k]): return "%s is %s" % [k, d[k]]
	for k in d.storage: if not _number(d.storage[k]): return "storage %s is %s" % [k, d.storage[k]]
	if d.has("rep") and (d.rep.size() != 4 or not d.rep.all(_number)): return "rep is %s" % [d.rep]
	if d.level < 0 or d.level >= Data.PROPHECIES.size(): return "level is %d" % d.level
	if d.claims.size() != Data.ERGS.size(): return "claims has %d fields" % d.claims.size()
	return ""
## The numbers of `NUMBERS`, `MAYBE`, the standing and the stores, as a copy.
func numbers() -> Dictionary:
	var r := {storage = storage.duplicate(), rep = rep.duplicate()}
	for k in NUMBERS + MAYBE: r[k] = spice.extracted if k == "extracted" else get(k)
	return r
## Puts those that went bad, as a fault in a calculation leaves them, back to what they are in `good`. True if there was one.
func mend() -> bool:
	var was := numbers(); var r := false
	for k in NUMBERS + MAYBE:
		if _number(was[k]): continue
		r = true
		if k == "extracted": spice.nat.extracted = good[k]
		else: set(k, good[k])
	for k in storage.keys(): if not _number(storage[k]): storage[k] = good.storage.get(k, 0); r = true
	for i in rep.size(): if not _number(rep[i]): rep[i] = good.rep[i]; r = true
	for p: P in players.values(): for k in p.pack.keys(): if not _number(p.pack[k]): p.pack.erase(k); r = true   # they are saved with the stores
	return r
## Holds a building this version does not know: a later build wrote it, though it kept our format.
static func strange(d: Dictionary) -> bool: return d.get("buildings") is Array and d.buildings.any(func(b): return b is Array and b.size() > 1 and b[1] is String and not Data.BUILDINGS.has(b[1]))

# ---------------------------------------------------------------- single bad entries
## Puts right what is inside a save before anything is built from it: a bad entry is taken out or mended in `d`, so that one wrong value does not stop
## `from_save` halfway or the core altogether. Says what is lost by it, in a few words each for the log: "building 412 smelter: direction x". What is mended
## without loss is only printed. `d` has passed `fault` and `Older.bring`. What `from_save`, `Passing` or a part's `take` filters themselves is left to them.
## A new key in a save gets its row here.
static func cleaned(d: Dictionary) -> Array:
	var lost: Array = []
	_entries(d, "storage", lost, func(k, v): return Data.ITEMS.has(k) and v >= -1.0 and v <= MOST_STORED)
	_entries(d, "made", lost, func(k, v): return Data.IDX.has(k) and _number(v) and v >= 0 and v <= MOST_STORED)
	_entries(d, "glut", lost, func(k, v): return Data.ITEMS.has(k) and _number(v) and absf(v) <= MOST_STORED)
	_entries(d, "techs", lost, func(k, _v): return Data.TECHS.has(k) or Data.RECIPES.get(k, {}).has("writ") or Data.TROPHIES.has(k) or k in Older.GONE.TECHS)   # writings and what captains leave stand there too
	_entries(d, "psalms", lost, func(k, v): return Data.PSALMS.has(k) and v is int and v >= 0 and v <= 10000)
	_entries(d, "stats", lost, func(k, v): return Data._word(k) and _number(v))
	_entries(d, "beds", lost, func(k, v): return Data._word(k) and v is int)
	_entries(d, "gifts", lost, func(k, v): return Data.BUILDINGS.has(k) and v is int and v >= 0 and v <= MOST_STORED)
	_entries(d, "gear", lost, func(k, v): return Data._word(k) and v is Array)
	_entries(d, "wrecks", lost, func(k, v): return k is int and k >= 0 and k < Data.WRECKS.size() and v is Array and (v.is_empty() or v.size() == 2 and _on_map(v[0], 1.0) and _number(v[1])))
	_elements(d, "contracts", lost, _contract_wrong)
	_elements(d, "ruins", lost, _ruin_wrong)
	_elements(d, "buildings", lost, _building_wrong.bind({}))
	_elements(d, "harvesters", lost, _harvester_wrong.bind({}))
	for i in d.claims.size(): if not d.claims[i] is bool: lost.append("claim %d: %s" % [i, _short(d.claims[i])]); d.claims[i] = i == 0
	for k: String in RANGES:
		if not d.has(k): continue
		var r: Array = RANGES[k]; var v: Variant = d[k]
		if _number(v) and v >= r[0] and v <= r[1]: continue
		lost.append("%s is %s" % [k, _short(v)]); d[k] = r[0]
	if d.has("clock") and (d.clock < 0.0 or d.clock >= 1.0): Note.warn("SAVE", "mended clock %s" % d.clock); d.clock = fposmod(d.clock, 1.0)
	if d.has("amt"):   # the whole ground, of an older save. The sum is finite only if all of it is
		var sum := 0.0; for v in d.amt: sum += v
		if not is_finite(sum): lost.append("the ground: not a number"); for i in d.amt.size(): if not is_finite(d.amt[i]): d.amt[i] = 0.0
	return lost
const MOST_STORED := 2e9           ## what the core counts in, see `Factory.pack`
const MOST_ID := 1 << 29
## Numbers that something is counted or laid out with: key -> [least, most]. `fault` has seen that they are numbers.
const RANGES := {planet = [1, 100], days = [0, 1000000000], next_ent = [1, MOST_ID], raids_won = [0, 1000000000], time = [0.0, 1e12], storm = [0.0, 1.0], obj_n = [0.0, 1e12], extracted = [0.0, 1e15]}
static func _short(v: Variant) -> String: return str(v).left(30)
## A table of the save, entry by entry. ok: (key, value) -> bool.
static func _entries(d: Dictionary, key: String, lost: Array, ok: Callable) -> void:
	var t: Variant = d.get(key); if not t is Dictionary: return
	for k in t.keys(): if not ok.call(k, t[k]): lost.append("%s %s: %s" % [key, _short(k), _short(t[k])]); t.erase(k)
## A list of the save, element by element. wrong: (element) -> why it is dropped, "" if it stays, and it may put the element right.
static func _elements(d: Dictionary, key: String, lost: Array, wrong: Callable) -> void:
	var l: Variant = d.get(key); if not l is Array: return
	var r := []
	for x in l:
		var why: String = wrong.call(x)
		if why == "": r.append(x)
		else: lost.append(why)
	if r.size() != l.size(): d[key] = r
## A place in metres, or in tiles with `tile` metres to one: in the garden, in the caverns beside it or in the clouds on the other side.
static func _on_map(p: Variant, tile: float) -> bool: return (p is Vector2 or p is Vector2i) and absf(p.x) * tile <= Data.WORLD * 2.5 and absf(p.y) * tile <= Data.WORLD * 0.75
static func _contract_wrong(c: Variant) -> String:
	if c is Dictionary and c.get("house") is int and c.house >= 0 and c.house < Data.HOUSES.size() and Data._word(c.get("item")) and Data.ITEMS.has(c.item) and c.get("n") is int and c.n > 0 and _number(c.get("pay")) and _number(c.get("left")) and c.get("on") is bool and _number(c.get("got", 0)): return ""
	return "contract %s" % _short(c)
## What a building of this type can have been told to make or keep. Others have words of their own there, such as how deep a shaft is.
static func _recipe_fits(type: String, recipe: String) -> bool:
	var r := recipe.trim_prefix(Factory.GIFT); var kind: String = Data.BUILDINGS[type].kind
	if r == "": return true
	if kind in ["crafter", "grower"]: return Data.RECIPES.has(r) and Data.RECIPES[r].machine == type
	return Data.port_word(r) if kind == "port" else r.length() <= 64
## [type, tile, rot, recipe, filter, centre, tier, id], the last two are missing in older worlds.
static func _ruin_wrong(r: Variant) -> String:
	if not r is Array or r.size() < 6 or not Data._word(r[0]) or not Data.BUILDINGS.has(r[0]) or not r[1] is Vector2i or not _on_map(r[1], Data.TILE) or not r[2] is int or not Data._word(r[3]) or not Data._word(r[4]) or not r[5] is Vector2 or not r[5].is_finite() or r.size() > 6 and not r[6] is int or r.size() > 7 and not r[7] is int: return "ruin %s" % _short(r)
	r[2] = posmod(r[2], 4); if r.size() > 6: r[6] = clampi(r[6], 1, Tiers.count(r[0]))
	if r.size() > 7 and (r[7] < 0 or r[7] >= MOST_ID): r[7] = 0
	if not _recipe_fits(r[0], r[3]): r[3] = ""
	return ""
## A row of `Factory.rows`: [id, type, tile, rot, hp, recipe, filter] and then, by its kind, nothing that is read, [item, progress] on a conveyor,
## or [goods in, goods out, five numbers of the core, progress, timer]. `ids`: those seen so far. What the row can do without is mended in it, and
## is said in `lost` if something goes with it. Thousands of rows: words are only put together for one that has something wrong.
static func _building_wrong(b: Variant, ids: Dictionary) -> String:
	if not b is Array or b.size() < 7 or not Data._word(b[1]) or not Data.BUILDINGS.has(b[1]): return "building row %s" % _short(b)
	var type: String = b[1]; var kind: String = Data.BUILDINGS[type].kind
	if not b[0] is int or b[0] < 1 or b[0] >= MOST_ID or ids.has(b[0]): return _bad(b, "its number", b[0])
	if not b[2] is Vector2i or not _on_map(b[2], Data.TILE): return _bad(b, "place", b[2])
	if not b[3] is int or b[3] < 0 or b[3] > 3:
		if not _number(b[3]): return _bad(b, "direction", b[3])
		Note.warn("SAVE", "mended building %s %s: direction %s" % [b[0], type, b[3]]); b[3] = posmod(int(b[3]), 4)
	if not _number(b[4]): return _bad(b, "health", b[4])
	if not Data._word(b[5]) or not Data._word(b[6]): return _bad(b, "set to", [b[5], b[6]])
	if kind in Factory.LOGISTICS:
		if b.size() < 9 or not b[7] is int or b[7] < 0 or b[7] >= Data.KEYS.size() or not _number(b[8]): return _bad(b, "what lies on it", b.slice(7))
	elif kind != "shell" and kind not in Factory.RAILS:
		if b.size() < 12 or not b[7] is Dictionary or not b[8] is Dictionary or not b[9] is PackedFloat32Array or not _number(b[10]) or not _number(b[11]): return _bad(b, "state", b.slice(7))
		var c: PackedFloat32Array = b[9]; if c.size() < 5 or not is_finite(c[0] + c[1] + c[2] + c[3] + c[4]): return _bad(b, "state", c)
		if b[7] and not _goods_fit(b[7]): return _bad(b, "goods", b[7])
		if b[8] and not _goods_fit(b[8]): return _bad(b, "goods", b[8])
	ids[b[0]] = true
	if b[5] != "" and not _recipe_fits(type, b[5]): Note.warn("SAVE", "mended building %s %s: recipe %s" % [b[0], type, b[5]]); b[5] = ""
	if b[6] != "" and kind in ["port", "sorter", "splitter", "belt"]:
		var f: String = b[6].trim_prefix(Factory.GIFT); var fit := Factory.proper(type, f)
		if fit != f: Note.warn("SAVE", "mended building %s %s: filter %s" % [b[0], type, b[6]]); b[6] = b[6].left(b[6].length() - f.length()) + fit
	return ""
static func _bad(b: Array, what: String, v: Variant) -> String: return "building %s %s: %s %s" % [_short(b[0]), b[1], what, _short(v)]
static func _goods_fit(g: Dictionary) -> bool:
	for k in g: if not Data.IDX.has(k) or not _number(g[k]) or absf(g[k]) > MOST_STORED: return false
	return true
## [id, kind, place, heading, health, most health, load, works by itself, which kind of it]. The last is missing in older worlds.
static func _harvester_wrong(h: Variant, ids: Dictionary) -> String:
	if not h is Array or h.size() < 8 or not Data._word(h[1]) or not h[1] in Data.DRIVEN: return "vehicle %s" % _short(h)
	var who := "vehicle %s %s" % [_short(h[0]), h[1]]   # a few dozen at most
	if not h[0] is int or h[0] < 1 or h[0] >= MOST_ID or ids.has(h[0]): return who + ": its number"
	if not h[2] is Vector2 or not _on_map(h[2], 1.0): return who + ": place %s" % _short(h[2])
	if not _number(h[3]) or not _number(h[4]) or not _number(h[5]) or h[5] <= 0 or not _number(h[6]) or not h[7] is bool: return who + ": its state"
	if h.size() > 8 and not (Data._word(h[8]) and (h[8] == "" or h[1] == "harvester" and Data.GIANTS.has(h[8]))): return who + ": kind %s" % _short(h[8])
	ids[h[0]] = true; return ""
## The log's share of it: at most 20, then how many more.
static func tell_lost(lost: Array) -> void:
	for i in mini(lost.size(), 20): Note.error("SAVE", "dropped %s" % lost[i])
	if lost.size() > 20: Note.error("SAVE", "and %d more" % (lost.size() - 20))
## `lost`: an Array that gets what `cleaned` had to drop. Without one it goes to the log.
static func from_save(d: Dictionary, lost: Variant = null) -> Sim:
	var gone: Array = []; d = Older.bring(d, gone); gone.append_array(cleaned(d)); if strays != null: strays.append_array(gone)
	if lost is Array: lost.append_array(gone)
	else: tell_lost(gone)
	var s := Sim.new(d.seed, d.crew, d.planet, d.covenant if d.get("covenant") is String and Data.COVENANTS.has(d.covenant) else "")
	var own := s.rules; var word := s.salt; var vow := s.covenant; for k in SAVE_KEYS: if d.has(k) and k != "brought": s.set(k, d[k])
	var lay := s.ruins; s.ruins = []; for r: Array in lay: s._to_rubble(r)   # until 0.6.0 several could lie on the same ground
	s.covenant = vow; if not d.get("put_off") is String or Data.step(d.put_off) >= Data.OBJECTIVES.size(): s.put_off = ""
	s.goals = d.goals.filter(func(g): return g is Array and g.size() == 3 and Data.is_goal(g[0], g[1]) and g[2] is String and not (g[0] == "tech" and s.techs.has(g[1]))).slice(0, Data.GOALS)
	s.hoard = {}; for k in d.get("hoard", {}): if Data.ITEMS.has(k) and _number(d.hoard[k]) and d.hoard[k] >= 1: s.hoard[k] = mini(int(d.hoard[k]), Data.HOARD_MOST)
	s.brought = d.brought.filter(func(k): return k is String and Data.BUILDINGS.has(k)) if d.get("brought") is Array else []
	s.salt = hex_id(d.get("salt")); s.folk = _known_folk(d.get("folk")) if s.salt != "" else {}; s.stays = _known_stays(d.get("stays"), s.folk); if s.salt == "": s.salt = word
	s.kin = {}; if d.get("kin") is Dictionary: for k in d.kin: if hex_id(k) != "" and hex_id(d.kin[k]) in s.folk and not hex_id(d.kin[k]) in s.kin.values(): s.kin[hex_id(k)] = hex_id(d.kin[k])
	s.rules = own; if d.get("rules") is Dictionary: s.take_rules(d.rules)   # before the manna is laid out: how much there is hangs on them
	s.objective = Data.step(d.step)
	s.fac.load_from(d.buildings); s.fac.load_made(d.made); if d.get("next_id") is int and d.next_id < 1 << 29: s.fac.next_id = maxi(s.fac.next_id, d.next_id)   # an id is never given twice: stops and bunks are known by it
	if d.has("amt"): s.spice.nat.load_amounts(d.amt)
	else: s.spice.nat.load_dug(d.dug, d.held)
	s.spice.nat.extracted = d.extracted; s.spice.set_claims(s.claims)
	for h in d.harvesters: var e := Ent.new(); e.id = h[0]; e.kind = h[1]; e.pos = h[2]; e.yaw = h[3]; e.hp = h[4]; e.maxhp = h[5]; e.hopper = h[6]; e.auto = h[7]; e.sub = h[8] if h.size() > 8 and h[8] in Data.BIG else ""; e.quiet = Data.GIANTS.leviathan.old[1]; e.state = "seek"; e.wroth = e.hopper > 0.5; s.ents[e.id] = e; s.next_ent = maxi(s.next_ent, e.id + 1)
	for e: Ent in s.ents.values(): if lands(e): e.y = s.fac.floor_at(e.pos, s.terrain.height(e.pos.x, e.pos.y)); e.state = "idle"
	var up := s.crane(); if up: up.hopper = 0.0; up.y = s.terrain.height(up.pos.x, up.pos.y); up.state = "idle"
	elif s.giants(): up = s.spawn("airlifter", s.home()); up.state = "away"
	s._count_buildings(false)   # how many pilgrims there really are says the part `land`, once it knows its land
	s._kept = d.parts.duplicate(); for k in s.parts: s.add_part(k, s.parts[k])   # last, so that a part finds the whole world
	if d.has("settle"): s.parts.strongholds.settle()
	s.aboard = Passing.clean(d.get("aboard")); s._kept_t = Passing.WAIT; Passing.resume(s, d.get("now"))
	s.good = s.numbers()
	return s
