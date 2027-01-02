class_name Sim
extends RefCounted

const P := preload("res://scripts/sim/core/player_state.gd")
const Ent := preload("res://scripts/sim/core/ent.gd")
## A co-op game: each player's machine decides what they hit, what hits them and where their vehicle or worm goes, so
## nothing they do waits for the line. Off in tests and for scripted scenes, where the sim judges by itself.
var trust := false
var emit: Callable = func(_m, _d, _p=0): pass
var terrain: Terrain
var spice: SpiceField
var fac: Factory
@warning_ignore("shadowed_global_identifier") var seed := 1
var crew := 0
var planet := 1
var storage := {}
var credits := 0.0
var techs := {}
var psalms := {}
var level := 0
var claims: Array = []
## item -> recently sold units, drives prices down. Below 0 it sells above its value, see the part `caravan`
var glut := {}
var players := {}
var ents := {}
var next_ent := 1
var time := 0.0
var clock := 0.30 ## 0..1 day fraction
var days := 0 ## midnights gone by
var storm := 0.0
var storm_t := 900.0
var storming := false
var threat := 0.0
var worm_cd := 60.0
var rogue_t := Data.ROGUE.every.x
var great := false ## the raid that rank 15 brings is still to come: none is sent in the dark
var raid := {}
## Seconds until another raid may come. What brings one is wrath.
var raid_t := 0.0
var raids_won := 0
var contracts: Array = []
var contract_t := 300.0
var rep := [0.0, 0.0, 0.0, 0.0]
var stats := {}
var objective := 0
var obj_n := 0.0
var put_off := ""
var finished := false
var rng := RandomNumberGenerator.new()
var _slow := 0.0
var guards_t := 0.0
var difficulty := 1.0
const PARTS := { ## name -> script of a feature's rules, see Part. One row for each, so that two branches can add theirs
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
var parts := {} ## name -> Part
var _kept := {} ## name -> what was saved by a part that is not here. It goes into the next save as it came
## what the host allows in this world, and how hard it is: `Data.RULES`, `Data.MEASURES`
var rules := {
	blades = true,
	pranks = true,
	plagues = true,
	fruit_free = true,
	raids = "usual",
	serpents = "usual",
	manna = "usual",
	goods = "usual",
}


func measure(key: String) -> float:
	return Data.measure(rules, key)


## Is this something the rule can be?
static func _rule_fits(key: Variant, setting: Variant) -> bool:
	return Data.MEASURES[key].steps.has(setting) if Data.MEASURES.has(key) else setting is bool


## The rules somebody chose elsewhere, for the beginning of a world. What is strange among them stays as it is.
func take_rules(chosen: Dictionary) -> void:
	for key in rules:
		if chosen.has(key) and _rule_fits(key, chosen[key]):
			_rule(key, chosen[key])


## More or less manna is so everywhere: what lies there, what was taken, what a rank asks for.
func _rule(key: String, setting: Variant) -> void:
	var was := measure("manna")
	rules[key] = setting
	mods_changed()
	var factor := measure("manna") / was
	if factor == 1.0:
		return
	_widen(factor)
	emit.call("grown", [crew, factor], 0)


func _widen(factor: float) -> void:
	spice.widen(factor)
	spice.set_claims(claims)
	stats.extracted = spice.extracted


## Duels, next to `may_prank`, see the part `duel`.
func may_fight(by: P, on: P) -> bool:
	return parts.duel.may(by, on)


## (name) -> "" when this world now lies on the disk a second time, as a save of its own, and could be opened, else
## why not. Net.host gives it. Without one, as in tests, nothing is written.
var archive := Callable()
var kept_as := "" ## the name `archive` found for it. Not always the one it was asked for
## (what, data) -> what only the machine that runs this world can do or know, see Net._desk. Without one, as in tests,
## nothing happens.
var desk := Callable()
var dedicated := false ## nobody plays on the machine that runs this world. Net says so
var save_name := "" ## what it is saved under
var due := false ## something is done that nobody wants to do twice: Net saves at once
var hush := false ## nothing more is said to anybody by itself, see Net._process
var heir: Sim ## the garden after this one, once it is there: Net.pass_on takes everybody over
var good := {} ## `numbers` as they were in the last save, or as this world was begun or opened, see `mend`
## What `cleaned` has dropped since, while tests see to it that no world of today writes what it would not take back.
static var strays = null
static var born = null ## every world made since, while tests keep count of them, see tests/tidy.gd

## The rules by subject, each in scripts/sim/core. They know this world, and `forget` lets them go.
var economy := SimEconomy.new(self)
var market := SimMarket.new(self)
var deals := SimContracts.new(self)
var progress := SimProgress.new(self)
var roster := SimRoster.new(self)
var views := SimViews.new(self)
var saving := SimSaving.new(self)
var construction := SimBuilding.new(self)
var repair := SimRepair.new(self)
var shop := SimShop.new(self)
var seats := SimSeats.new(self)
var harm := SimHarm.new(self)
var fight := SimFight.new(self)
var bodies := SimBodies.new(self)
var vehicles := SimVehicles.new(self)
var salvage := SimSalvage.new(self)
var harvest := SimHarvest.new(self)
var crawlers := SimCrawlers.new(self)
var air := SimAirlift.new(self)
var serpents := SimSerpents.new(self)
var worms := SimWorms.new(self)
var jaws := SimJaws.new(self)
var raiders := SimRaiders.new(self)
var defence := SimDefence.new(self)


func _init(world_seed := 1, crew_i := 0, planet_n := 1, covenant_ := "") -> void:
	if born != null:
		born.append(weakref(self))
	seed = world_seed
	crew = crew_i
	planet = planet_n
	covenant = covenant_
	rng.seed = world_seed
	terrain = Terrain.clean(world_seed)
	if terrain.nat.dug():
		terrain.nat.dig_all(PackedInt32Array()) # another world on the same planet dug there
	spice = SpiceField.new(terrain, reserve_total(), promise().get("fields", []))
	fac = Factory.new(self)
	for i in Data.ERGS.size():
		claims.append(i == 0)
	difficulty = 1.0 + Data.PLANET_HARDER * (planet - 1)
	storage = { plate = 100, gear = 10 }
	for key in PARTS:
		add_part(key, load(PARTS[key]).new())
	good = saving.numbers()


## What was promised before this garden began, one of `Data.COVENANTS`, or "" as in most.
var covenant := ""


func promise() -> Dictionary:
	return Data.COVENANTS.get(covenant, {})


func add_part(id: String, part: Part) -> void:
	part.s = self
	part.id = id
	parts[id] = part
	_with.clear()
	if _kept.get(id) is Dictionary:
		part.take(_kept[id])
	_kept.erase(id)
	mods_changed()


## The parts that have an answer of their own for one of the functions in Part, in their order. Most have none for most,
## and to ask all fifty of them took longer than what the few do. Tests take a part out of `parts` by hand, which is
## seen by how many there are.
func having(what: StringName) -> Array:
	if _with.get(&"") != parts.size():
		_with = { &"": parts.size() }
	if not _with.has(what):
		_with[what] = parts.values().filter(func(part: Part): return _own(part.get_script(), what))
	return _with[what]


var _with := {} ## function -> [Part], and "" -> how many parts there were
static var _owns := {} ## script -> {function: how often, once for itself and once for every script it extends}


static func _own(script: Script, what: StringName) -> bool:
	if not _owns.has(script):
		var owns := {}
		for method in script.get_script_method_list():
			owns[StringName(method.name)] = owns.get(StringName(method.name), 0) + 1
		_owns[script] = owns
	return _owns[script].get(what, 0) > 1


## How much of something there is right now, 1 as always: what every part answers for a key in `Data.MODS`, multiplied.
func mod(key: String) -> float:
	if _mods.has(key):
		return _mods[key]
	if not key in Data.MODS:
		push_error("No such mod: " + key)
		return 1.0
	var factor := 1.0
	for part: Part in having(&"mod"):
		factor *= part.mod(key)
	if key == "raids" and measure(key) <= 0.0:
		factor = 0.0
	elif key == "build_cost":
		# nothing that passes makes it cheaper, or one could take down for more than was paid
		factor = maxf(1.0, factor) * measure("goods")
	_mods[key] = factor
	return factor


## A part calls this when one of its answers is another. Stores are only counted then, because what they hold is asked
## all the time.
func mods_changed() -> void:
	_mods.clear()
	var room := mod("stores")
	if room != _roomy:
		_roomy = room
		_cap = hub_cap()


## `_mods`: answers of this tick. `_roomy`: the last one for "stores".
var _mods := {}
var _roomy := 1.0


## The crew keeps the seventh day, see Sabbath: what works by itself stands still, and nothing comes upon them. `mod`
## answers 0 for most of it, this is for the rest. Whatever would begin something bad by itself, or lets a clock run
## towards it, asks this first.
func resting() -> bool:
	return parts.sabbath.phase == "rest"


## It rains, or what comes after the rain: this world ends, see Flood. No question is put any more that has nothing to
## do with it.
func ending() -> bool:
	return parts.flood.phase > 0


## Nothing new comes upon the crew by itself: it rests, or its world ends.
func calm() -> bool:
	return resting() or ending()


const HUSH := "Not today. The serpents rest too"


## Tells every part of something worth telling. who: a player's name or nobody. The names are in
## docs/architecture/happenings.md.
func happen(what: String, who := "", data := []) -> void:
	for part: Part in having(&"heard"):
		part.heard(what, who, data)


## The only place that decides whether one player may do to another what they did not ask for.
func may_prank(by: P, on: P) -> bool:
	return (
			rules.pranks
			and by != on
			and (by.fair and on.fair or parts.games.both(by, on))
			and by.dead <= 0.0
			and on.dead <= 0.0
	)


## How many items somebody can carry. Whoever has more already loses nothing.
func pack_max(player: P) -> int:
	var most := Data.PACK
	for part: Part in having(&"pack_room"):
		most += part.pack_room(player)
	return most


## Can somebody else who is here help them, now or soon? Whoever has fallen cannot.
func has_friend(player: P) -> bool:
	return players.values().any(func(other: P): return other != player and other.dead <= 0.0)


## On their own feet, or over the shoulder of a friend who is: what goes for people on the ground can reach them.
func afoot(player: P) -> bool:
	return (
			player.vehicle == 0
			and player.worm == 0
			and (player.on == 0 or player.on < 0 and players.has(-player.on) and afoot(players[-player.on]))
	)


## Or at the head of a serpent, where sun and raiders reach them just as well. In the caverns and the clouds nothing
## does.
func exposed(player: P) -> bool:
	return player.worm != 0 or afoot(player) and not Data.apart(player.pos.x)


## How high the water stands there. On the road through it there is none.
func tide(at: Vector2) -> float:
	return -INF if parts.has("wonders") and parts.wonders.dry(at) else maxf(fac.water, terrain.level)


## Water over the head of a raider who stands there: they walk through it, but strike nobody from it.
func _over_head(at: Vector2) -> bool:
	return tide(at) - terrain.height(at.x, at.y) > Data.SWIM.head


## Whoever swims, or is anywhere above such water, is nobody to them. So no raid waits for somebody it cannot get at.
func _out_of_reach(player: P) -> bool:
	return afoot(player) and (player.anim & 31 == SWIMS or _over_head(player.p2()))


## Counted from one: a world begins on the morning of its first.
func day() -> int:
	return days + 1


## Who decides about the world: the host, on a dedicated server whoever is there longest.
func chief() -> P:
	return players.get(1, players.values()[0] if players else null)


static func _to_nobody(_message, _data, _peer=0) -> void:
	pass # a function made on the spot would hold the world it was made in


## Its parts and it hold each other. A world that was only opened to look at it lets go of them, or it would stay in
## memory for good. So does every world that is over: about 10 MB each. What it told others with may hold it too.
func forget() -> void:
	for part: Part in parts.values():
		part.s = null
	economy.sim = null
	market.sim = null
	deals.sim = null
	progress.sim = null
	roster.sim = null
	views.sim = null
	saving.sim = null
	construction.sim = null
	repair.sim = null
	shop.sim = null
	seats.sim = null
	harm.sim = null
	fight.sim = null
	bodies.sim = null
	vehicles.sim = null
	salvage.sim = null
	harvest.sim = null
	crawlers.sim = null
	air.sim = null
	serpents.sim = null
	worms.sim = null
	jaws.sim = null
	raiders.sim = null
	defence.sim = null
	parts.clear()
	_with.clear()
	fac.sim = null
	heir = null
	emit = Sim._to_nobody
	archive = Callable()
	desk = Callable()


func crew_def() -> Dictionary:
	return Data.CREWS[crew]


func reserve_total() -> float:
	return Data.reserve(crew, planet, rules)


func cost_mul() -> float:
	return float(crew_def().cost)


func hub_cap() -> float:
	return fac.cap() * maxf(1.0, cost_mul()) * mod("stores")


func faith_boost() -> float:
	return (
			(1.0 + minf(Data.PILGRIM_FAITH_MOST, pilgrims() * Data.PILGRIM_FAITH))
			* Data.psalm(psalms, "labour")
			* mod("machines")
	)


var _pil := 0


func pilgrims() -> int:
	return _pil


func sunlight() -> float:
	return clampf(sin((clock - 0.25) * TAU) * Data.SUN_STEEP, 0.0, 1.0) * (1.0 - storm * Data.STORM_SHADE) * mod("sun")


## at: where it happened, if it is worth going there.
func toast(text: String, kind := "info", peer := 0, at := Vector2.INF) -> void:
	emit.call("toast", [text, kind, at] if at.is_finite() else [text, kind], peer)


## A danger everybody has to see. `Warning` has the words.
func warn(code: String, about := [], peer := 0, at := Vector2.INF) -> void:
	emit.call("warn", [code, about, at] if at.is_finite() else [code, about], peer)


func ach(id: String, peer := 0) -> void:
	if not parts.has("dev") or not (parts.dev.cheated or parts.dev.busy):
		emit.call("ach", id, peer)


## A deed that stays done: each of the crew hears of it once, also who comes later.
func deed(id: String) -> void:
	if parts.has("dev") and (parts.dev.cheated or parts.dev.busy):
		return
	for p: P in players.values():
		if not p.deeds.has(id):
			p.deeds[id] = true
			ach(id, p.peer)


func fx(name: String, place: Vector3, extra=0) -> void:
	emit.call("fx", [name, place, extra], 0)


## The same, but not for the player who has shown it already.
func fx_others(name: String, place: Vector3, extra, peer: int) -> void:
	emit.call("fx", [name, place, extra], -peer if trust else 0)


var _cap := Data.BARE_CAP
var wrecks := {} ## number in Data.WRECKS -> [place, heading], or [] once it was brought home


## The headquarters that worlds from before 0.3 were given. Showcases and tests of large factories stand around it.
func old_hub() -> void:
	fac.add("hub", Vector2i(-3, -3), 0)
	construction.recount()


## Where the crew lives: the shack, an old hub, or the landing.
func home() -> Vector2:
	var building := fac.home()
	return building.center() if building else Vector2.ZERO


## type -> how many of them cost nothing: what came with the ark, and in worlds from before stations the first of each
## kind. Taken down, one is a gift again.
var gifts := {}
## types that came with the ark. They can do all they do, whether anybody here knows how to build them or not
var brought: Array = []
## [[kind, id, who chose it], ...]: what the crew saves up for, the first one now and the others after it, see
## Data.is_goal
var goals := []
var hoard := {} ## item -> how many of it "All" in the market leaves in the stores, besides what the goals take
## name -> what this person made at a workshop, see Data.GEAR. "*" is what everyone has, from before there were
## workshops
var gear := {}


func count_ents(kind: String) -> int:
	var count := 0
	for entity: Ent in ents.values():
		if entity.kind == kind and not Data.GIANTS.has(entity.sub) and entity.sub not in Data.LENT:
			count += 1
	return count


## `was`: who they were in the garden before this one. Then they are that again, and nothing is said about it: nobody
## has come.
func join(peer: int, name: String, id: Variant = "", was: P = null) -> P:
	var who := was.id if was else roster.folk_key(id)
	if who != "":
		for other: P in players.values():
			if other.id == who and other.peer != peer:
				leave(other.peer) # their game crashed, and nobody had noticed yet
	var stayed: Dictionary = aboard.get(who, {}) if was == null else {}
	aboard.erase(who)
	var player := P.new()
	player.peer = peer
	player.id = who
	var others := players.values().filter(func(other: P): return other.peer != peer)
	var had := others.map(func(other: P): return other.place)
	while player.place in had:
		player.place += 1
	var asked := SimRoster.asked_name(name)
	player.name = was.name if was else roster.own_name(peer, asked, who, not stayed.is_empty())
	players[peer] = player
	player.pos = roster.arrival(peer)
	if was:
		player.seq = was.seq
		player.guise = was.guise
		player.out = was.out
		player.heard = was.heard
		for part: Part in parts.values():
			part.joined(player)
		return player
	if stayed: # they never left: another machine has taken over
		for part: Part in parts.values():
			part.joined(player)
		Passing.back(self, player, stayed)
		return player
	if players.size() > 1:
		toast(player.name + " joined the crew")
	player.asked = asked
	for part: Part in parts.values():
		part.joined(player)
	happen("joined", player.name)
	return player


const REMEMBERED := ["adam", "eve", "noah", "moses", "ruth", "esther", "jonah", "solomon"]


## The deeds of coming here. `Net` calls it once they can be told anything: in `join` nobody hears them yet. Nothing for
## whoever only came back.
func greeted(peer: int) -> void:
	var player: P = players.get(peer)
	var tents: Tents = parts.get("tent")
	if player and tents:
		tents.greeted(player)
	if player == null or player.asked == "":
		return
	if player.asked.to_lower() in REMEMBERED:
		ach("egg_name", peer)
		toast("The garden remembers that name.", "faith", peer)
	player.asked = ""
	if players.size() >= 8:
		ach("eight")


## What the world keeps instead: a save gets passed on, and nobody can take a place with this. `salt` is a word of this
## world and of the gardens that come after it (`Flood.heir`), so that who comes back is known there too. From two saves
## of other worlds nobody sees that the same person played in both. Not the seed: people share those.
var salt := Crypto.new().generate_random_bytes(8).hex_encode()
var folk := {} ## who was here: `folk_key` of their machine -> [name asked for, name given]. In the order they last came
## How long everybody in `folk` has played in this world, and when they were last here: folk_key -> [seconds, seconds
## since 1970]. By the clock on the wall: a server rests while nobody is there, and the time of the world with it.
var stays := {}
## Whose word for themselves is one for this world alone, see "Who is who" in docs/networking/joining.md: what is made
## of it -> their `folk_key`. That is the same, except for those who came before there were such words. What is kept of
## them stays where it lies. A world of the site leaves this empty: there an account says who it is.
var kin := {}
var wall: Callable = Time.get_unix_time_from_system


func leave(peer: int) -> void:
	var player: P = players.get(peer)
	if not player:
		return
	for part: Part in parts.values():
		part.left(player)
	vehicles.leave_wheel(player)
	seats.let_go(player)
	seats.holder_gone(-peer)
	economy.refund(player.pack)
	if player.press != "":
		economy.refund(Data.PRESS[player.press])
	toast(player.name + " left the crew")
	players.erase(peer)


## Those for whom their place and what they carry is kept, while the machine that runs this world is another one than a
## moment ago: `folk_key` -> what `Passing.of` says of them. Whoever joins gets it back. Seconds until it goes to the
## stores, counted while anybody is here.
var aboard := {}


func request(peer: int, act: String, args: Array) -> void:
	var player: P = players.get(peer)
	if not player:
		return
	player.seq += 1
	if not Wire.sane(args):
		return
	if player.dead > 0.0 and act in ["attack", "took", "enter", "mount", "deposit", "withdraw", "launch"]:
		return
	if parts.games.refuses(player, act, args):
		return
	match act:
		"here":
			pass # Net's, see `_deaf`
		"look":
			var guise := Look.clean(args[0])
			if guise != player.guise:
				player.guise = guise
				emit.call("look", [peer, guise], -peer)
		"build":
			construction.build(
					player,
					args[0],
					args[1],
					args[2],
					false,
					false,
					args[3] if args.size() > 3 else 1,
					args.slice(4)
			)
		"line":
			construction.line_request(peer, player, args)
		"remove":
			construction.remove_request(peer, player, args)
		"recipe":
			construction.recipe_request(player, args)
		"filter":
			construction.filter_request(player, args)
		"rotate":
			construction.rotate_request(player, args)
		"research":
			shop.research(player, args[0])
		"psalm":
			shop.psalm(player, str(args[0]))
		"use":
			construction.use_request(player, args)
		"charter":
			market.charter_request(args)
		"sell" when args.size() > 1: # with one number it is the Tower's, and about a friend: see the part `carry`
			market.sell_request(peer, player, args)
		"buy":
			market.buy_request(peer, args)
		"deposit":
			economy.deposit_request(peer, player)
		"withdraw":
			economy.withdraw_request(player, args)
		"harvester":
			shop.buy_harvester(player)
		"behemoth", "leviathan":
			shop.buy_giant(player, act)
		"lifter":
			var entity: Ent = ents.get(int(args[0])) if args.size() > 0 else null
			if entity and Data.GIANTS.has(entity.sub):
				air.summon(entity)
		"hook":
			air.hook(player, ents.get(int(args[0])))
		"drop":
			air.set_down(player)
		"thopter":
			shop.buy_flyer(player, act, Data.THOPTER, "wheel of eyes")
		"enter":
			vehicles.enter_request(peer, player, args)
		"exit":
			vehicles.exit_request(peer, player, args)
		"tow":
			salvage.tow_request(peer, player, args)
		"auto":
			vehicles.auto_request(peer, player, args)
		"attack":
			fight.player_attack(
					player,
					args[0],
					args[1],
					args[2] if args.size() > 2 else [],
					args[3] if args.size() > 3 and args[3] is Array else null,
					args[4] if args.size() > 4 else 1,
					args[5] if args.size() > 5 else -1
			)
		"took":
			harm.take_hit(player, clampf(args[0], 0.0, 400.0), args[1], args[2], args[3])
		"mount": # no serpent of the grass carries anybody, see Brood
			vehicles.mount_request(peer, player, args)
		"dismount":
			vehicles.dismount(player)
		"leave_seat":
			if player.on > 0 and not seats.in_belly(player) and not parts.flood.keeps(player):
				seats.let_go(player)
		"seated":
			seats.tell(player)
		"thump" when calm():
			toast(HUSH, "info", peer)
		"thump":
			serpents.thump_request(player, args)
		"launch":
			fx_others("launch", player.pos, 0, peer)
			ach("catapult", peer)
		"landed":
			if args[0] > 150.0:
				ach("catapult_far", peer)
		"accept":
			deals.accept_request(args)
		"deliver":
			deals.deliver(player, deals.which(args))
		"gift":
			if args.size() == 1 and args[0] is int and args[0] >= 0 and args[0] < 4:
				parts.wrath.gift(player, args[0])
		"shield":
			harm.shield_request(peer, player, args)
		"craft":
			shop.craft(player, str(args[0]))
		"press":
			shop.press_request(peer, player, args)
		"goal", "goal_first":
			market.goal_request(peer, player, args, act)
		"hoard":
			market.hoard_request(args)
		"mend":
			repair.mend_around(player)
		"bed":
			construction.bed_request(peer, player, args)
		"egg":
			if String(args[0]).begins_with("egg_") and Data.ACHIEVEMENTS.has(args[0]):
				ach(args[0], peer)
		"chat":
			emit.call("chat", [player.name, String(args[0]).left(160)], 0)
		"fair":
			if args and args[0] is bool:
				player.fair = args[0]
				player.out = not player.fair
				seats.end_pranks()
		"rule":
			if (
					args.size() < 2
					or not rules.has(args[0])
					or not _rule_fits(args[0], args[1])
					or rules[args[0]] == args[1]
			):
				return
			if player != chief():
				toast("Only %s can change the rules" % chief().name, "bad", peer)
				return
			_rule(args[0], args[1])
			var said: String
			if Data.MEASURES.has(args[0]):
				said = "%s: %s" % [Data.MEASURES[args[0]].name, args[1]]
			else:
				said = Data.RULE_SAID[args[0]][int(args[1])]
			toast(said)
			seats.end_pranks()
		"finale":
			pass
		_:
			if not parts.values().any(func(part: Part) -> bool: return part.request(player, act, args)):
				Note.warn("SIM", "nobody took the request '%s'" % act.left(32))


## what raiders and worms broke: [type, tile, rot, recipe, filter, centre, tier, id]. The last two are missing in older
## worlds. Never two on the same ground: what broke last counts. Clients hear of it from the part `damage`
var ruins: Array = []
var wrecked := 0 ## counts every change of that list
var beds := {} ## name -> id of the bunk they wake in


func spawn(kind: String, pos: Vector2, sub := "") -> Ent:
	var entity := Ent.new()
	entity.id = next_ent
	next_ent += 1
	entity.kind = kind
	entity.sub = sub
	entity.pos = pos
	ents[entity.id] = entity
	if raids_won == 0:
		# nobody guards or steps aside before you have won your first raid: that is for the blade alone
		entity.heart = 0.0
	return entity


## A friend who carries, a seat, a belly: something else gives a person their place. On a friend, HELPED is being
## carried home, every other seat is a prank. On a serpent, seats from BELLY on are inside it. WALKS is no seat: whoever
## has it walks about in the frame of what holds them, as many as like.
const HELPED := 1
const BELLY := 100
const WALKS := 255


func tick(dt := Data.TICK) -> void:
	_mods.clear()
	time += dt
	clock += Data.day_step(clock, dt, mod("day"))
	if clock >= 1.0:
		days += int(clock)
		clock = fmod(clock, 1.0)
	Probe.go()
	fac.tick(dt)
	Probe.lap("s works")
	bodies.tick(dt)
	Probe.lap("s people")
	raiders.tick(dt)
	Probe.lap("s raiders")
	for entity: Ent in ents.values():
		if entity.sub in Data.LENT:
			continue # those in the games are moved by whoever sits on them
		match entity.kind:
			"harvester":
				harvest.tick(entity, dt)
			"airlifter":
				air.tick(entity, dt)
			"thopter", "dove", "eagle":
				if entity.state == "land":
					vehicles.land(entity, dt)
			"wreck":
				salvage.tick(entity, dt)
			"worm":
				worms.tick(entity, dt)
			"guard":
				raiders.guard_tick(entity, dt)
	Probe.lap("s others")
	seats.tick()
	for part: Part in having(&"tick"):
		part.tick(dt)
	Probe.lap("s parts")
	_slow += dt
	if _slow >= 1.0:
		_slow -= 1.0
		_second()
		Probe.lap("s second")


const SWIMS := 26 ## what a body does that swims, `Figures.SWIM`. The rules know nothing of figures
const CLIMBS := 25 ## and one that climbs, `Figures.CLIMB`


## How a raid goes is in the part `raids`. `raid`, `raid_t` and `raids_won` stay here, because everybody asks for them.
func start_raid(house := -1, scale := 1.0) -> void:
	parts.raids.start(house, scale)


func raid_budget() -> float:
	return parts.raids.size()


func _raid_second() -> void:
	parts.raids.pace()


func _end_raid(won: bool) -> void:
	parts.raids.end(won)


func _tile(place: Vector2) -> Factory.B:
	return fac.at(Vector2i(floori(place.x / Data.TILE), floori(place.y / Data.TILE)))


## Seconds until a whirlwind that can be seen coming, or 0.
func storm_in() -> float:
	var factor := mod("storm")
	if storming or storm_t <= 0.0 or factor <= 0.0 or storm_t > Data.STORM_WARN * factor or calm():
		return 0.0
	return storm_t / factor


func _second() -> void:
	market.second()
	_storm_second()
	serpents.second()
	if not _laid:
		_laid = true
		salvage.lay_wrecks()
	for player: P in players.values():
		bodies.hum(player)
	bodies.suits()
	vehicles.wings()
	_raid_second()
	defence.second()
	deals.second()
	progress.second()
	if not calm():
		serpents.beasts()
	for building: Factory.B in fac.of("station"):
		if building.timer > 0.0:
			building.timer = maxf(0.0, building.timer - 1.0)
	for player: P in players.values():
		player.greet += 1
		if player.greet == 6 and gifts.has("study") and fac.station("study", player.p2()) == null:
			toast("Stations needed now. First ones free: {build}", "good", player.peer)
	roster.second()
	if aboard:
		saving.second()
	defence.muster()
	if fac.made.get("plate", 0) > 0:
		deed("first_plate")
	progress.look()
	if credits >= 1000000.0:
		deed("million")
	if time >= 108000.0:
		deed("clock_30")
	if stats.get("auto_sold", 0) > 0:
		deed("first_sale")
	for part: Part in having(&"second"):
		part.second()


func _storm_second() -> void:
	if not storming:
		storm = maxf(0.0, storm - Data.STORM_EASE)
		var seen := storm_in() > 0.0
		if not calm():
			storm_t -= mod("storm")
		if not seen and storm_in() > 0.0:
			toast("The wind turns. A whirlwind comes in a minute", "worm")
		if storm_t <= 0.0:
			storming = true
			storm_t = rng.randf_range(Data.STORM_LEAST, Data.STORM_MOST)
			toast("A whirlwind. Wind flowers love it, you will not", "worm")
	else:
		storm_t -= 1.0
		storm = minf(1.0, storm + Data.STORM_EASE)
		if storm_t <= 0.0:
			storming = false
			storm_t = rng.randf_range(Data.CALM_LEAST, Data.CALM_MOST)


var _laid := false
const SAVE_KEYS := [
	"seed",
	"crew",
	"planet",
	"storage",
	"credits",
	"techs",
	"psalms",
	"level",
	"claims",
	"glut",
	"time",
	"clock",
	"days",
	"storm",
	"storm_t",
	"storming",
	"threat",
	"worm_cd",
	"rogue_t",
	"raid_t",
	"great",
	"raids_won",
	"contracts",
	"contract_t",
	"rep",
	"stats",
	"obj_n",
	"put_off",
	"finished",
	"next_ent",
	"ruins",
	"beds",
	"wrecks",
	"gifts",
	"gear",
	"goals",
	"hoard",
	"rules",
	"folk",
	"kin",
	"stays",
	"salt",
	"covenant",
	"brought",
]
## 4 since 0.5.0: 0.4.19 writes 3, takes a 3 with buildings it does not know for damaged and goes on with an older copy.
## A 4 it refuses.
## 5 since 0.5.4: the posts of scarlet cords, which 0.5.3 does not know.
## 6 after 0.5.7: `dug` in the place of `amt`. Of the ground only what is missing from it, so a save takes a third of
## the room.
## 7 since 0.6.0: the nest is a new building, and two kinds of birds stand among the vehicles. An older version would
## take them for damage as well. One number for all of 0.6.0.
## 8 after 0.6.0: shafts, pillars and hoists, of which some stand in the caverns, the altar, the harbour, the potter's
## house, the temple of Solomon and the tables of stone are new buildings, and so are fields, vines, hives, folds,
## houses of bread and tables.
## 9 after 0.6.2: Jacob's ladder, golden pots and brazen rods, of which the last two stand in the clouds.
## It has the golden pot of manna as well, which the treasury of the scrolls brings home.
## And the tent in the field.
const FORMAT := 9


## `whole` off leaves the buildings out, for whoever adds them later: `Factory.rows(fac.capture())`.
func to_save(whole := true) -> Dictionary:
	var data := {
		format = FORMAT,
		buildings = fac.save() if whole else [],
		made = fac.made,
		next_id = fac.next_id,
		dug = spice.nat.dug(),
		held = spice.reserve,
		extracted = spice.extracted,
		harvesters = [],
	}
	for key in SAVE_KEYS:
		data[key] = get(key)
	data.parts = _kept.duplicate()
	for part: Part in parts.values():
		var own := part.keep()
		if own:
			data.parts[part.id] = own
	data.step = Data.OBJECTIVES[objective].id if objective < Data.OBJECTIVES.size() else ""
	data.storage = storage.duplicate()
	for player: P in players.values():
		for key in player.pack:
			data.storage[key] = data.storage.get(key, 0) + player.pack[key]
	for player: P in players.values():
		if player.press != "":
			for key in Data.PRESS[player.press]:
				# nobody is aboard when it is opened again
				data.storage[key] = data.storage.get(key, 0) + Data.PRESS[player.press][key]
	for stay in aboard.values():
		var goods := Passing.goods(stay)
		for key in goods:
			data.storage[key] = data.storage.get(key, 0) + goods[key]
	for entity: Ent in ents.values():
		if entity.kind in Data.DRIVEN and entity.sub not in Data.LENT:
			var spot: Vector2 = entity.pos
			if entity.state in ["out", "land"] or entity.sub != "" and entity.lift > 0.0:
				spot = entity.to
			elif SimVehicles.lands(entity) and vehicles.aloft(entity):
				spot = vehicles.clear_spot(entity.pos) # caught in the air, it has landed when the save is opened
			data.harvesters.append(
					[
						entity.id,
						entity.kind,
						spot,
						entity.yaw,
						entity.hp,
						entity.maxhp,
						entity.hopper,
						entity.auto,
						entity.sub,
					]
			)
	var out := Passing.now(self, ["enemy"])
	if out:
		data.now = out # or whoever closes the world in time has no raid
	return data


## `lost`: an Array that gets what `cleaned` had to drop. Without one it goes to the log.
static func from_save(data: Dictionary, lost: Variant = null) -> Sim:
	var gone: Array = []
	data = Older.bring(data, gone)
	gone.append_array(SimSaveClean.cleaned(data))
	if strays != null:
		strays.append_array(gone)
	if lost is Array:
		lost.append_array(gone)
	else:
		SimSaveClean.tell_lost(gone)
	var sworn := ""
	if data.get("covenant") is String and Data.COVENANTS.has(data.covenant):
		sworn = data.covenant
	var world := Sim.new(data.seed, data.crew, data.planet, sworn)
	var own := world.rules
	var word := world.salt
	var vow := world.covenant
	for key in SAVE_KEYS:
		if data.has(key) and key != "brought":
			world.set(key, data[key])
	var lay := world.ruins
	world.ruins = []
	for ruin: Array in lay:
		world.repair.to_rubble(ruin) # until 0.6.0 several could lie on the same ground
	world.covenant = vow
	if not data.get("put_off") is String or Data.step(data.put_off) >= Data.OBJECTIVES.size():
		world.put_off = ""
	var good_goal := func(g) -> bool:
		return (
				g is Array
				and g.size() == 3
				and Data.is_goal(g[0], g[1])
				and g[2] is String
				and not (g[0] == "tech" and world.techs.has(g[1]))
		)
	world.goals = data.goals.filter(good_goal).slice(0, Data.GOALS)
	world.hoard = {}
	for key in data.get("hoard", {}):
		if Data.ITEMS.has(key) and SimSaveCheck.number(data.hoard[key]) and data.hoard[key] >= 1:
			world.hoard[key] = mini(int(data.hoard[key]), Data.HOARD_MOST)
	if data.get("brought") is Array:
		world.brought = data.brought.filter(func(key): return key is String and Data.BUILDINGS.has(key))
	else:
		world.brought = []
	world.salt = SimRoster.hex_id(data.get("salt"))
	world.folk = SimRoster.known_folk(data.get("folk")) if world.salt != "" else {}
	world.kin = SimRoster.known_kin(data.get("kin"), world.folk)
	world.stays = SimRoster.known_stays(data.get("stays"), world.folk)
	if world.salt == "":
		world.salt = word
	world.rules = own
	if data.get("rules") is Dictionary:
		world.take_rules(data.rules) # before the manna is laid out: how much there is hangs on them
	world.objective = Data.step(data.step)
	world.fac.load_from(data.buildings)
	world.fac.load_made(data.made)
	if data.get("next_id") is int and data.next_id < 1 << 29:
		# an id is never given twice: stops and bunks are known by it
		world.fac.next_id = maxi(world.fac.next_id, data.next_id)
	if data.has("amt"):
		world.spice.nat.load_amounts(data.amt)
	else:
		world.spice.nat.load_dug(data.dug, data.held)
	world.spice.nat.extracted = data.extracted
	world.spice.set_claims(world.claims)
	for row in data.harvesters:
		var vehicle_ := Ent.new()
		vehicle_.id = row[0]
		vehicle_.kind = row[1]
		vehicle_.pos = row[2]
		vehicle_.yaw = row[3]
		vehicle_.hp = row[4]
		vehicle_.maxhp = row[5]
		vehicle_.hopper = row[6]
		vehicle_.auto = row[7]
		vehicle_.sub = row[8] if row.size() > 8 and row[8] in Data.BIG else ""
		vehicle_.quiet = Data.GIANTS.leviathan.old[1]
		vehicle_.state = "seek"
		vehicle_.wroth = vehicle_.hopper > 0.5
		world.ents[vehicle_.id] = vehicle_
		world.next_ent = maxi(world.next_ent, vehicle_.id + 1)
	for vehicle_: Ent in world.ents.values():
		if SimVehicles.lands(vehicle_):
			vehicle_.y = world.fac.floor_at(vehicle_.pos, world.terrain.height(vehicle_.pos.x, vehicle_.pos.y))
			vehicle_.state = "idle"
	var up := world.air.crane()
	if up:
		up.hopper = 0.0
		up.y = world.terrain.height(up.pos.x, up.pos.y)
		up.state = "idle"
	elif world.crawlers.giants():
		up = world.spawn("airlifter", world.home())
		up.state = "away"
	world.construction.recount(false) # how many pilgrims there really are says the part `land`, once it knows its land
	world._kept = data.parts.duplicate()
	for key in world.parts:
		world.add_part(key, world.parts[key]) # last, so that a part finds the whole world
	if data.has("settle"):
		world.parts.strongholds.settle()
	world.aboard = Passing.clean(data.get("aboard"))
	world.saving.kept_t = Passing.WAIT
	Passing.resume(world, data.get("now"))
	world.good = world.saving.numbers()
	return world
