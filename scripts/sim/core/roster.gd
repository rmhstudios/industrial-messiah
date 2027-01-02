class_name SimRoster
extends RefCounted
## Who plays and has played in this world: their names, what is kept under them, how long they stayed and where they
## arrive.

const FOLK := 64
const DOUBT := 3600

var sim: Sim
var behind := 0 ## seconds for which the clock has shown less than it once did


func _init(world: Sim) -> void:
	sim = world


## An id as a client sends it, or "" for anything that is not one.
static func hex_id(x: Variant) -> String:
	if not x is String or x.length() != 16:
		return ""
	for letter: String in x:
		if not letter in "0123456789abcdefABCDEF":
			return ""
	return x.to_lower()


func folk_key(id: Variant) -> String:
	var x := hex_id(id)
	if x == "":
		return ""
	var key := (sim.salt + x).sha256_text().left(16)
	return sim.kin.get(key, key)


## The name somebody asks for. No new line in it: it stands in chat, toasts and the log of a server.
static func asked_name(name: String) -> String:
	var short := name.strip_escapes().strip_edges().left(20).strip_edges()
	return short if short != "" else "Worker"


## Somebody comes with a word for this world alone for the first time, see `Sim.kin`. Who was here before there were any
## has to be found by the name they asked for, and each of them only once. was: what they would have been called then,
## where that is known.
func claim(id: Variant, name: String, was := "") -> void:
	var key := folk_key(id)
	if key == "" or sim.folk.has(key):
		return
	var unclaimed := func(other: String):
		return (
				other not in sim.kin.values()
				and not sim.players.values().any(func(player: Sim.P): return player.id == other)
		)
	var free := sim.folk.keys().filter(unclaimed)
	free.reverse()
	var asked := asked_name(name).to_lower()
	var old: Array = [was]
	if was not in free:
		old = free.filter(func(other: String): return sim.folk[other][0].to_lower() == asked)
	sim.kin[key] = old[0] if old else key


## The mark of this world, for everybody to see. It stays the same in the gardens after this one, as `salt` does, and
## says nothing of it.
func mark() -> String:
	return ("mark" + sim.salt).sha256_text().left(16)


## Whoever played here for an hour in all, however long ago.
func settled(key: String) -> bool:
	return sim.stays.get(key, [0.0])[0] >= Data.FLOOD.played


## One of the crew, there or not: settled here, and seen within the last week.
func counts(key: String) -> bool:
	return settled(key) and sim.wall.call() - sim.stays[key][1] < Data.FLOOD.away


## A clock may be wrong. One that was far ahead has written times that never pass, so after an hour of play the earlier
## time is believed. Not at once: a machine that starts without the time says 1970 for a moment, and then everybody
## would seem long gone.
func second() -> void:
	var now: float = sim.wall.call()
	behind = behind + 1 if sim.stays.values().any(func(stay): return stay[1] > now) else 0
	if behind >= DOUBT:
		for stay: Array in sim.stays.values():
			stay[1] = minf(stay[1], now)
	for player: Sim.P in sim.players.values():
		if sim.folk.has(player.id):
			var stay: Array = sim.stays.get_or_add(player.id, [0.0, now])
			stay[0] += 1.0
			stay[1] = maxf(stay[1], now)
			if stay[0] >= Data.FLOOD.played and stay[0] < Data.FLOOD.played + 1.0 and another(player):
				grow(player.name)


## There is one kind of world. It begins with the numbers for one, `Data.CREWS[0]`, and gets those for a group the
## moment a second person has played in it for an hour, for good. Asked only at that moment: a world from before, in
## which several had their hour already, stays what somebody chose then. The same name twice is one person on another
## computer, unless both are here.
func another(player: Sim.P) -> bool:
	var differs := func(key: String):
		return (
				key != player.id
				and settled(key)
				and (
						sim.folk[key][0].to_lower() != sim.folk[player.id][0].to_lower()
						or sim.players.values().any(func(other: Sim.P): return other.id == key)
				)
		)
	return sim.folk.keys().any(differs)


## What is left and what was taken grow alike, so nobody is a step nearer to the next rank or farther from it.
func grow(who := "") -> void:
	if sim.crew != 0:
		return
	var factor: float = Data.CREWS[1].reserve / sim.crew_def().reserve
	sim.crew = 1
	sim.widen(factor)
	sim.cap = sim.hub_cap()
	sim.emit.call("grown", [sim.crew, factor], 0)
	sim.toast(
			"%s is a stranger no more. The garden gives twice as much, and asks twice as much" % who if who != ""
			else "There are many of you. The garden gives twice as much, and asks twice as much",
			"faith"
	)
	sim.happen("grown", who)


## What the machine behind this `folk_key` was called when it was last here: [name asked for, name given], or [] for one
## that was never here.
func known_as(key: String) -> Array:
	return sim.folk.get(key, [])


## The name as asked for, or with a number if somebody here has it, in whatever letters. Beds, gear, votes and saves go
## by name. Who was here before under that name has the one they were given then. Names of people who are away are not
## kept for them. Who asks for another name than last time takes what is theirs along, see `roster.rename`. Not who is
## `aboard`: nothing of theirs is touched until they come as anybody does.
func own_name(peer: int, asked: String, who: String, aboard_ := false) -> String:
	var others := sim.players.values().filter(func(player: Sim.P): return player.peer != peer)
	var had := others.map(func(player: Sim.P): return player.name.to_lower()) + ["console"]
	var name := asked
	var number := 2 # as that the console of a server speaks, see Dev
	while name.to_lower() in had:
		var tail := " %d" % number
		name = asked.left(20 - tail.length()).strip_edges() + tail
		number += 1
	if who == "":
		return name
	var last := known_as(who)
	var was: Array = last if last else [asked, name]
	var other: bool = was[0].to_lower() != asked.to_lower()
	if other:
		was = [asked, name]
	if not was[1].to_lower() in had:
		name = was[1] # taken today: theirs again next time
	sim.folk.erase(who)
	sim.folk[who] = last if other and aboard_ else was
	if not sim.stays.has(who):
		sim.stays[who] = [0.0, sim.wall.call()]
	if other and last and not aboard_:
		rename(last[1], was[1], who)
	var strangers := sim.folk.keys().filter(func(stranger): return not settled(stranger))
	# who counts stays, however many strangers come by. That many cannot be: each of them has played for an hour this
	# week. And strangers go before anybody who ever had the hour, see `Flood._without`
	for key: String in strangers + sim.folk.keys().filter(settled):
		if sim.folk.size() <= FOLK:
			break
		if (
				key != who
				and not counts(key)
				and not sim.players.values().any(func(player: Sim.P): return player.id == key)
		):
			sim.folk.erase(key)
			sim.stays.erase(key)
			if sim.kin.find_key(key) != null:
				sim.kin.erase(sim.kin.find_key(key))
	return name


## What was stored under the name `from` is `to`'s now, here and in every part, see `Part.renamed`. Shared: somebody
## else goes by `from`, so nothing is taken from under that name. "*" is what everybody has, and no name of anybody's.
func rename(from: String, to: String, who: String) -> void:
	if from == to or from == "*" or to == "*":
		return
	var low := from.to_lower()
	var shared := (
			sim.players.values().any(func(player: Sim.P): return player.id != who and player.name.to_lower() == low)
			or sim.folk.keys().any(func(key: String): return key != who and sim.folk[key][1].to_lower() == low)
	)
	if sim.gear.has(from):
		var things: Array = sim.gear.get(to, []).duplicate()
		for key in sim.gear[from]:
			if not key in things:
				things.append(key)
		sim.gear[to] = things
		if not shared:
			sim.gear.erase(from)
	if not shared:
		Part.pass_on(sim.beds, from, to)
		sim.goals = sim.goals.map(func(goal): return [goal[0], goal[1], to] if goal[2] == from else goal)
	for part: Part in sim.parts.values():
		part.renamed(from, to, shared)


static func known_folk(x: Variant) -> Dictionary:
	var known := {}
	if x is Dictionary:
		for key in x:
			var row = x[key]
			if hex_id(key) != "" and row is Array and row.size() == 2 and row[0] is String and row[1] is String:
				known[hex_id(key)] = [row[0], row[1]]
	return known


## Each stands for somebody in `listed`, and nobody is there twice.
static func known_kin(x: Variant, listed: Dictionary) -> Dictionary:
	var kin := {}
	if x is Dictionary:
		for word in x:
			var key := hex_id(x[word])
			if hex_id(word) != "" and key in listed and key not in kin.values():
				kin[hex_id(word)] = key
	return kin


## A save that does not say it yet, or nothing one could believe: they count, from today on.
static func known_stays(x: Variant, listed: Dictionary) -> Dictionary:
	var result := {}
	var fresh := [Data.FLOOD.played if not x is Dictionary else 0.0, Time.get_unix_time_from_system()]
	var sound := func(number):
		return (number is float or number is int) and is_finite(number) and number >= 0.0
	for key: String in listed:
		var row: Variant = x.get(key, fresh) if x is Dictionary else fresh
		if row is Array and row.size() == 2 and row.all(sound):
			result[key] = [float(row[0]), float(row[1])]
		else:
			result[key] = [Data.FLOOD.played, fresh[1]]
	return result


## At the tent in the field if you wake there, else in your own bunk if you have one. Else beside the shack on the side
## of the first erg, so the spice is what you see.
func arrival(peer: int) -> Vector3:
	var player: Sim.P = sim.players.get(peer)
	var bed: Factory.B = sim.fac.all.get(sim.beds.get(player.name, 0)) if player else null
	var tents: Tents = sim.parts.get("tent")
	var tent: Factory.B = tents.wakes(player.name) if player and tents else null
	if tent:
		return tents.beside(tent)
	if bed and bed.kind == "bed":
		var middle := bed.center()
		var y := sim.fac.deck(Vector3(middle.x, 0, middle.y), -99.0)
		# the floor may be broken under it
		return sim.seats.afloat(
				Vector3(middle.x, (sim.terrain.height(middle.x, middle.y) if is_nan(y) else y) + 0.7, middle.y)
		)
	var out := Data.erg_center(0).angle()
	var place := player.place if player else peer % Data.MAX_PLAYERS
	var free := []
	var any := []
	var radius := 16.0 if sim.fac.count.get("hub", 0) else 10.0
	for i in 57: # once round, to both sides by turns
		@warning_ignore("integer_division") var turns := (i + 1) / 2
		var spot := sim.home() + Vector2.from_angle(out + turns * (0.11 if i % 2 else -0.11)) * radius
		if sim.fac.kept(spot):
			continue # not into the trunk of a tree
		any.append(spot)
		if sim.building_at(spot) == null and sim.fac.piece(Vector2i((spot * 0.5).floor()), 0) == null:
			free.append(spot)
			if free.size() > place:
				break
	if free.size() > place:
		return sim.seats.afloat(sim.terrain.at(free[place]) + Vector3.UP)
	return sim.seats.unbuilt(sim.terrain.at(any[place % any.size()])) + Vector3.UP # not into what is built there
