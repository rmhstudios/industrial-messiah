class_name SimSaveClean
extends RefCounted
## Single bad entries of a save, dropped or mended before anything is built from it.

const MOST_STORED := 2e9 ## what the core counts in, see `Factory.pack`
const MOST_ID := 1 << 29
## Numbers that something is counted or laid out with: key -> [least, most]. `fault` has seen that they are numbers.
const RANGES := {
	planet = [1, 100],
	days = [0, 1000000000],
	next_ent = [1, MOST_ID],
	raids_won = [0, 1000000000],
	time = [0.0, 1e12],
	storm = [0.0, 1.0],
	obj_n = [0.0, 1e12],
	extracted = [0.0, 1e15],
}


## Puts right what is inside a save before anything is built from it: a bad entry is taken out or mended in `d`, so that
## one wrong value does not stop `from_save` halfway or the core altogether. Says what is lost by it, in a few words
## each for the log: "building 412 smelter: direction x". What is mended without loss is only printed. `d` has passed
## `fault` and `Older.bring`. What `from_save`, `Passing` or a part's `take` filters themselves is left to them. A new
## key in a save gets its row here.
static func cleaned(data: Dictionary) -> Array:
	var lost: Array = []
	entries(
			data,
			"storage",
			lost,
			func(key, entry): return Data.ITEMS.has(key) and entry >= -1.0 and entry <= MOST_STORED
	)
	var made := func(key, entry):
		return Data.IDX.has(key) and SimSaveCheck.number(entry) and entry >= 0 and entry <= MOST_STORED
	entries(data, "made", lost, made)
	entries(
			data,
			"glut",
			lost,
			func(key, entry): return Data.ITEMS.has(key) and SimSaveCheck.number(entry) and absf(entry) <= MOST_STORED
	)
	# writings and what captains leave stand there too
	var tech := func(key, _v):
		return (
				Data.TECHS.has(key)
				or Data.RECIPES.get(key, {}).has("writ")
				or Data.TROPHIES.has(key)
				or key in Older.GONE.TECHS
		)
	entries(data, "techs", lost, tech)
	entries(
			data,
			"psalms",
			lost,
			func(key, entry): return Data.PSALMS.has(key) and entry is int and entry >= 0 and entry <= 10000
	)
	entries(data, "stats", lost, func(key, entry): return Data.is_word(key) and SimSaveCheck.number(entry))
	entries(data, "beds", lost, func(key, entry): return Data.is_word(key) and entry is int)
	entries(
			data,
			"gifts",
			lost,
			func(key, entry): return Data.BUILDINGS.has(key) and entry is int and entry >= 0 and entry <= MOST_STORED
	)
	entries(data, "gear", lost, func(key, entry): return Data.is_word(key) and entry is Array)
	var wreck := func(key, entry):
		return (
				key is int
				and key >= 0
				and key < Data.WRECKS.size()
				and entry is Array
				and (entry.is_empty() or entry.size() == 2 and on_map(entry[0], 1.0) and SimSaveCheck.number(entry[1]))
		)
	entries(data, "wrecks", lost, wreck)
	elements(data, "contracts", lost, contract_wrong)
	elements(data, "ruins", lost, ruin_wrong)
	elements(data, "buildings", lost, building_wrong.bind({}))
	elements(data, "harvesters", lost, harvester_wrong.bind({}))
	for i in data.claims.size():
		if not data.claims[i] is bool:
			lost.append("claim %d: %s" % [i, short(data.claims[i])])
			data.claims[i] = i == 0
	for key: String in RANGES:
		if not data.has(key):
			continue
		var range_: Array = RANGES[key]
		var entry: Variant = data[key]
		if SimSaveCheck.number(entry) and entry >= range_[0] and entry <= range_[1]:
			continue
		lost.append("%s is %s" % [key, short(entry)])
		data[key] = range_[0]
	if data.has("clock") and (data.clock < 0.0 or data.clock >= 1.0):
		Note.warn("SAVE", "mended clock %s" % data.clock)
		data.clock = fposmod(data.clock, 1.0)
	if data.has("amt"): # the whole ground, of an older save. The sum is finite only if all of it is
		var sum := 0.0
		for entry in data.amt:
			sum += entry
		if not is_finite(sum):
			lost.append("the ground: not a number")
			for i in data.amt.size():
				if not is_finite(data.amt[i]):
					data.amt[i] = 0.0
	return lost


static func short(thing: Variant) -> String:
	return str(thing).left(30)


## A table of the save, entry by entry. ok: (key, value) -> bool.
static func entries(data: Dictionary, key: String, lost: Array, ok: Callable) -> void:
	var table: Variant = data.get(key)
	if not table is Dictionary:
		return
	for entry in table.keys():
		if not ok.call(entry, table[entry]):
			lost.append("%s %s: %s" % [key, short(entry), short(table[entry])])
			table.erase(entry)


## A list of the save, element by element. wrong: (element) -> why it is dropped, "" if it stays, and it may put the
## element right.
static func elements(data: Dictionary, key: String, lost: Array, wrong: Callable) -> void:
	var list: Variant = data.get(key)
	if not list is Array:
		return
	var result := []
	for x in list:
		var why: String = wrong.call(x)
		if why == "":
			result.append(x)
		else:
			lost.append(why)
	if result.size() != list.size():
		data[key] = result


## A place in metres, or in tiles with `tile` metres to one: in the garden, in the caverns beside it or in the clouds on
## the other side.
static func on_map(place: Variant, tile: float) -> bool:
	return (
			(place is Vector2 or place is Vector2i)
			and absf(place.x) * tile <= Data.WORLD * 2.5
			and absf(place.y) * tile <= Data.WORLD * 0.75
	)


static func contract_wrong(contract: Variant) -> String:
	if (
			contract is Dictionary
			and contract.get("house") is int
			and contract.house >= 0
			and contract.house < Data.HOUSES.size()
			and Data.is_word(contract.get("item"))
			and Data.ITEMS.has(contract.item)
			and contract.get("n") is int
			and contract.n > 0
			and SimSaveCheck.number(contract.get("pay"))
			and SimSaveCheck.number(contract.get("left"))
			and contract.get("on") is bool
			and SimSaveCheck.number(contract.get("got", 0))
	):
		return ""
	return "contract %s" % short(contract)


## What a building of this type can have been told to make or keep. Others have words of their own there, such as how
## deep a shaft is.
static func recipe_fits(type: String, recipe: String) -> bool:
	var wanted := recipe.trim_prefix(Factory.GIFT)
	var kind: String = Data.BUILDINGS[type].kind
	if wanted == "":
		return true
	if kind in ["crafter", "grower"]:
		return Data.RECIPES.has(wanted) and Data.RECIPES[wanted].machine == type
	return Data.port_word(wanted) if kind == "port" else wanted.length() <= 64


## [type, tile, rot, recipe, filter, centre, tier, id], the last two are missing in older worlds.
static func ruin_wrong(ruin: Variant) -> String:
	if (
			not ruin is Array
			or ruin.size() < 6
			or not Data.is_word(ruin[0])
			or not Data.BUILDINGS.has(ruin[0])
			or not ruin[1] is Vector2i
			or not on_map(ruin[1], Data.TILE)
			or not ruin[2] is int
			or not Data.is_word(ruin[3])
			or not Data.is_word(ruin[4])
			or not ruin[5] is Vector2
			or not ruin[5].is_finite()
			or ruin.size() > 6 and not ruin[6] is int
			or ruin.size() > 7 and not ruin[7] is int
	):
		return "ruin %s" % short(ruin)
	ruin[2] = posmod(ruin[2], 4)
	if ruin.size() > 6:
		ruin[6] = clampi(ruin[6], 1, Tiers.count(ruin[0]))
	if ruin.size() > 7 and (ruin[7] < 0 or ruin[7] >= MOST_ID):
		ruin[7] = 0
	if not recipe_fits(ruin[0], ruin[3]):
		ruin[3] = ""
	return ""


## A row of `Factory.rows`: [id, type, tile, rot, hp, recipe, filter] and then, by its kind, nothing that is read,
## [item, progress] on a conveyor, or [goods in, goods out, five numbers of the core, progress, timer]. `ids`: those
## seen so far. What the row can do without is mended in it, and is said in `lost` if something goes with it. Thousands
## of rows: words are only put together for one that has something wrong.
static func building_wrong(row: Variant, ids: Dictionary) -> String:
	if not row is Array or row.size() < 7 or not Data.is_word(row[1]) or not Data.BUILDINGS.has(row[1]):
		return "building row %s" % short(row)
	var type: String = row[1]
	var kind: String = Data.BUILDINGS[type].kind
	if not row[0] is int or row[0] < 1 or row[0] >= MOST_ID or ids.has(row[0]):
		return bad(row, "its number", row[0])
	if not row[2] is Vector2i or not on_map(row[2], Data.TILE):
		return bad(row, "place", row[2])
	if not row[3] is int or row[3] < 0 or row[3] > 3:
		if not SimSaveCheck.number(row[3]):
			return bad(row, "direction", row[3])
		Note.warn("SAVE", "mended building %s %s: direction %s" % [row[0], type, row[3]])
		row[3] = posmod(int(row[3]), 4)
	if not SimSaveCheck.number(row[4]):
		return bad(row, "health", row[4])
	if not Data.is_word(row[5]) or not Data.is_word(row[6]):
		return bad(row, "set to", [row[5], row[6]])
	if kind in Factory.LOGISTICS:
		if (
				row.size() < 9
				or not row[7] is int
				or row[7] < 0
				or row[7] >= Data.KEYS.size()
				or not SimSaveCheck.number(row[8])
		):
			return bad(row, "what lies on it", row.slice(7))
	elif kind != "shell" and kind not in Factory.RAILS:
		if (
				row.size() < 12
				or not row[7] is Dictionary
				or not row[8] is Dictionary
				or not row[9] is PackedFloat32Array
				or not SimSaveCheck.number(row[10])
				or not SimSaveCheck.number(row[11])
		):
			return bad(row, "state", row.slice(7))
		var core: PackedFloat32Array = row[9]
		if core.size() < 5 or not is_finite(core[0] + core[1] + core[2] + core[3] + core[4]):
			return bad(row, "state", core)
		if row[7] and not goods_fit(row[7]):
			return bad(row, "goods", row[7])
		if row[8] and not goods_fit(row[8]):
			return bad(row, "goods", row[8])
	ids[row[0]] = true
	if row[5] != "" and not recipe_fits(type, row[5]):
		Note.warn("SAVE", "mended building %s %s: recipe %s" % [row[0], type, row[5]])
		row[5] = ""
	if row[6] != "" and kind in ["port", "sorter", "splitter", "belt"]:
		var filter_: String = row[6].trim_prefix(Factory.GIFT)
		var fit := Factory.proper(type, filter_)
		if fit != filter_:
			Note.warn("SAVE", "mended building %s %s: filter %s" % [row[0], type, row[6]])
			row[6] = row[6].left(row[6].length() - filter_.length()) + fit
	return ""


static func bad(row: Array, what: String, thing: Variant) -> String:
	return "building %s %s: %s %s" % [short(row[0]), row[1], what, short(thing)]


static func goods_fit(goods: Dictionary) -> bool:
	for key in goods:
		if not Data.IDX.has(key) or not SimSaveCheck.number(goods[key]) or absf(goods[key]) > MOST_STORED:
			return false
	return true


## [id, kind, place, heading, health, most health, load, works by itself, which kind of it]. The last is missing in
## older worlds.
static func harvester_wrong(row: Variant, ids: Dictionary) -> String:
	if not row is Array or row.size() < 8 or not Data.is_word(row[1]) or not row[1] in Data.DRIVEN:
		return "vehicle %s" % short(row)
	var who := "vehicle %s %s" % [short(row[0]), row[1]] # a few dozen at most
	if not row[0] is int or row[0] < 1 or row[0] >= MOST_ID or ids.has(row[0]):
		return who + ": its number"
	if not row[2] is Vector2 or not on_map(row[2], 1.0):
		return who + ": place %s" % short(row[2])
	if (
			not SimSaveCheck.number(row[3])
			or not SimSaveCheck.number(row[4])
			or not SimSaveCheck.number(row[5])
			or row[5] <= 0
			or not SimSaveCheck.number(row[6])
			or not row[7] is bool
	):
		return who + ": its state"
	if (
			row.size() > 8
			and not (Data.is_word(row[8]) and (row[8] == "" or row[1] == "harvester" and Data.GIANTS.has(row[8])))
	):
		return who + ": kind %s" % short(row[8])
	ids[row[0]] = true
	return ""


## The log's share of it: at most 20, then how many more.
static func tell_lost(lost: Array) -> void:
	for i in mini(lost.size(), 20):
		Note.error("SAVE", "dropped %s" % lost[i])
	if lost.size() > 20:
		Note.error("SAVE", "and %d more" % (lost.size() - 20))
