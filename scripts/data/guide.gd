## Where a crew is headed: the ranks, the steps of the guide and the goals it saves up for.
extends "res://scripts/data/deeds.gd"

const SUNG_RANK := 9   ## from this rank on each new one is answered by the song of the throne, see docs/wiki/songs.md
## The campaign's spine. pct = spice taken as a share of what the planet held at the start. After the last one come `LEGEND` steps, for ever.
## pct: of what the garden first held, taken out. offer: goods it asks for besides. captains: how many of the captains must have fallen in this garden, any of them. serpent: the crooked
## serpent must be tamed, unless fewer than so many captains can be fought there. What asks for a fight asks for no more than the garden can give, see `Offering.foe`.
const PROPHECIES := [
	{pct = 0.0, title = "Dust of the Ground", text = "Nobody knows your name. The lilies do not care."},
	{pct = 0.000012, title = "Gleaner", text = "You have learned what the garden is worth."},
	{pct = 0.00014, title = "Husbandman", text = "The temple has opened an account for you. With interest."},
	{pct = 0.000545, title = "Tiller", text = "Four rivers have tasted the smoke you raise."},
	{pct = 0.00117, title = "Manna Merchant", text = "Your prices are quoted in four accents."},
	{pct = 0.00257, offer = {gear = 150}, title = "Foreman of the Field", text = "They sing about your streams. Badly."},
	{pct = 0.0064, offer = {steel = 200, circuit = 60}, title = "Serpent Keeper", text = "You feed what others flee."},
	{pct = 0.0148, offer = {brass = 500, motor = 60}, title = "Baron of Streams", text = "Four houses have sworn to stop you. That is flattering."},
	{pct = 0.0278, offer = {brass = 2000, canned = 400}, title = "Firstfruits", text = "The birds have stopped singing when you pass."},
	{pct = 0.0475, offer = {brass = 6000, frame = 100}, title = "Voice in the Wilderness", text = "Pilgrims come. They ask about the refiner's fires."},
	{pct = 0.0752, offer = {goldwork = 2500}, captains = 1, title = "Prophet of Throughput", text = "It is written: the factory must grow."},
	{pct = 0.121, offer = {goldwork = 8000}, title = "Divider of Waters", text = "They send champions now."},
	{pct = 0.19, offer = {goldwork = 13000, core = 150}, captains = 2, title = "Rider of the Whirlwind", text = "Half the garden is in cans."},
	{pct = 0.29, offer = {cunning = 2000, brass = 12000}, title = "The Awaited", text = "The old serpent stirs in the Land of Nod."},
	{pct = 0.44, offer = {cunning = 6000}, captains = 3, title = "Shadow of the Messiah", text = "Your shadow falls on every hill."},
	{pct = 0.68, offer = {cunning = 14000}, title = "The Last Harvest", text = "All houses. All serpents. One final field."},
	{pct = 1.0, offer = {cunning = 20000}, serpent = 3, title = "Keeper of Eden", text = "To dress it, and to keep it. The garden keeps giving."},
]
const GOALS := 8                   ## so many goals a crew lines up

## Steps climbed after the last rank.
static func legend(taken: float, whole: float) -> int: return maxi(0, floori((taken / whole - 1.0) / LEGEND + 0.000001))
## Spice taken at the current rank or step, and at the next: [from, to].
static func climb(rank: int, taken: float, whole: float) -> Array:
	if rank + 1 < PROPHECIES.size(): return [PROPHECIES[rank].pct * whole, PROPHECIES[rank + 1].pct * whole]
	var n := legend(taken, whole); return [(1.0 + n * LEGEND) * whole, (1.0 + (n + 1) * LEGEND) * whole]
## What a crew has to give, besides digging, for this rank: see the part `offering`.
static func offer(rank: int, crew: int, k := 1.0) -> Dictionary:
	var r := {}; if rank < 1 or rank >= PROPHECIES.size(): return r
	for i in PROPHECIES[rank].get("offer", {}): r[i] = maxi(5, int(snappedf(PROPHECIES[rank].offer[i] * float(CREWS[crew].cost) * k, 5.0)))
	return r
static func title(rank: int, taken: float, whole: float) -> String: var n := legend(taken, whole) if rank + 1 >= PROPHECIES.size() else 0; return PROPHECIES[rank].title + (" %d" % (n + 1) if n > 0 else "")

## The guide: one new idea per step, each at the moment it is needed. `why` is the one thing the step cannot show by itself.
## goal: how much of it. mark: what the marker in the world and on the radar points at.
## rank: needed first (steps about research take it from there), until then the card counts the spice that is missing. to: draws a dotted way from the mark to there. pick: the building, item or tech to
## light up in the window the step opens. Finished steps are recognised in `Sim.progress.step_done`, so order of play is free.
const OBJECTIVES := [
	{id = "shack", text = "Pitch your cottage on rock with {build}", why = "Stores and a bed. Build the rest yourself.", goal = 1, mark = "", pick = "shack"},
	{id = "reach", text = "Walk to the golden field", why = "", goal = 1, mark = "spice"},
	{id = "sift", text = "Hold {hit} to sift manna", why = "", goal = 40, mark = ""},
	{id = "deposit", text = "Unload at your cottage with {use}", why = "", goal = 1, mark = "hub"},
	{id = "mast", text = "Build a trade mast with {build}", why = "Without one nobody buys from you", goal = 1, mark = "hub", pick = "mast"},
	{id = "sell", text = "Sell the manna with {market}", why = "", goal = 1, mark = "", pick = "raw_spice"},
	{id = "ore", text = "Hold {hit} on the iron vein", why = "", goal = 20, mark = "ore_fe"},
	{id = "miner", text = "Place an ore miner on the vein with {build}", why = "", goal = 1, mark = "ore_fe", pick = "miner"},
	{id = "smelter", text = "Place a refiner's fire near the miner", why = "A few steps towards your cottage", goal = 1, mark = "miner", pick = "smelter"},
	{id = "belt", text = "Draw a stream from the miner to the fire", why = "Items run the way the arrows point", goal = 1, mark = "miner", to = "smelter", pick = "belt1"},
	{id = "feed_hub", text = "Draw a stream from the fire to your cottage", why = "Buildings are paid from your stores", goal = 10, mark = "smelter", to = "hub", pick = "belt1"},
	{id = "wire", text = "Build the same line on copper, set to wire with {use}", why = "", goal = 16, mark = "ore_cu", pick = "miner"},
	{id = "more", text = "Build a second iron line, for three fires in all", why = "Waiting for something? Build its line twice.", goal = 3, mark = "ore_fe", pick = "miner"},
	{id = "port", text = "Place a wellhouse and set it to plates with {use}", why = "It sends goods from your stores onto streams", goal = 1, mark = "hub", pick = "port"},
	{id = "gear", text = "Lead a stream from the wellhouse through a craftsmen's hall and home", why = "One machine's product feeds the next", goal = 10, mark = "port", pick = "assembler"},
	{id = "squat", text = "Drive the squatters from the vein", why = "Defeat them all, then hold {use} at their banner", goal = 1, mark = "squat"},
	{id = "room", text = "Build a whole room against your cottage", why = "Shelter for a bed and shelves", goal = 1, mark = "hub", pick = "room"},
	{id = "study", text = "Build a scriptorium with {build}", why = "All research happens there", goal = 1, mark = "hub", pick = "study"},
	{id = "power", text = "Build a wind flower", why = "Without enough power, machines run slower", goal = 1, mark = "", pick = "turbine"},
	{id = "tech_harvester", text = "Research the harvester at the scriptorium with {use}", why = "", goal = 1, mark = "study", pick = "harvester"},
	{id = "garage", text = "Build an ark near your cottage", why = "Leave open ground in front of its gate", goal = 1, mark = "hub", pick = "garage"},
	{id = "harvester", text = "Buy a harvester at the ark and drive it with {use}", why = "", goal = 1, mark = "harvester", pick = "harvester"},
	{id = "pad", text = "Dig 300 manna and unload on a harvester pad", why = "Serpent coming? Drive onto rock.", goal = 300, mark = "pad", pick = "pad"},
	{id = "wreck", text = "Hook the lost harvester with {use} and tow it home", why = "Follow the smoke. Its load is yours, but towing is loud.", goal = 1, mark = "wreck"},
	{id = "refine", text = "Lead manna through a refinery to your cottage", why = "Research it first. 3 raw sell for 6, refined for 11.", goal = 50, mark = "pad", pick = "refinery"},
	{id = "lift", text = "Lead refined manna into a Tower of Babel", why = "Research it first. Selling a lot lowers the price.", goal = 1, mark = "", pick = "seller"},
	{id = "stake", text = "Plant a ram's horn in deep grass with {plant}", why = "Research it first. Stand clear of it.", goal = 1, mark = "deep", pick = "thumpers"},
	{id = "raid", rank = 3, text = "Survive a raid. {swap} draws your sword", why = "Hold {hit}: a slow blade passes halos", goal = 1, mark = ""},
	{id = "charter", rank = 3, text = "Buy the charter for a second field with {market}", why = "Fields run dry spot by spot", goal = 1, mark = "hub"},
	{id = "auto", text = "Research the autopilot and switch it on with {auto}", why = "Rogue serpents still catch its harvesters", goal = 1, mark = "harvester", pick = "autopilot"},
	{id = "steel", text = "Smelt 50 steel", why = "It uses up residue, which blocks refineries", goal = 50, mark = "", pick = "steelwork"},
	{id = "house", rank = 3, text = "Break the hold of a house", why = "Nobody can build there while its banner stands", goal = 1, mark = "hold"},
	{id = "circuit", text = "Make 40 circuits", why = "Make glass from white sand", goal = 40, mark = "", pick = "electronics"},
	{id = "captain", rank = 8, text = "Defeat a captain in his keep", why = "It makes your works stronger for good. Declare war on his house first", goal = 1, mark = "keep"},
	{id = "serpent", rank = 6, text = "Wake the crooked serpent and overcome it", why = "What the captains leave breaks its guards", goal = 1, mark = ""},
	{id = "messiah", text = "Take all the manna this garden first held", why = "", goal = 1, mark = ""},
]
## The first rank at which one of these fields can be had by charter.
static func charter_rank(fields: Array) -> int: return fields.filter(func(i): return ERGS[i].charter > 0).reduce(func(n, i): return mini(n, ERGS[i].level), PROPHECIES.size())
## The rank a step needs first: that of the research it is about, or its own.
static func step_rank(i: int) -> int:
	var d: Dictionary = OBJECTIVES[i]; var k: String = d.get("pick", ""); if BUILDINGS.has(k) and not TECHS.has(k): k = BUILDINGS[k].get("tech", "")
	return maxi(d.get("rank", 0), TECHS[k].level if TECHS.has(k) else 0)
static func is_word(x: Variant) -> bool: return x is String or x is StringName   # the keys of a table are the second
## What a crew can save up for, see Sim.goals. kind: "tech", "build" for one building, "buy" for a vehicle.
static func is_goal(kind: Variant, id: Variant) -> bool:
	if not is_word(kind) or not is_word(id): return false
	match kind:
		"tech": return TECHS.has(id)
		"build": return BUILDINGS.has(id) and id not in ["hub", "hatch"] and BUILDINGS[id].kind != "belt" and BUILDINGS[id].get("per", 1) < 2   # nobody saves up for a length of stream
		"buy": return SOLD_AT.has(id)
	return false
static func goal_name(kind: String, id: String) -> String: return TECHS[id].name if kind == "tech" else BUILDINGS[id].name if kind == "build" else ware(id).name
## The technology it needs first, or "".
static func goal_needs(kind: String, id: String) -> String: return BUILDINGS[id].get("tech", "") if kind == "build" else id if kind == "buy" else ""
static func step(id: String) -> int:
	for i in OBJECTIVES.size(): if OBJECTIVES[i].id == id: return i
	return OBJECTIVES.size()
## The steps of saves from before 0.3.0, which counted positions.
const OLD_STEPS := ["sift", "deposit", "ore", "sell", "miner", "smelter", "feed_hub", "power", "gear", "tech_harvester", "harvester", "pad", "refine", "lift", "raid", "auto", "messiah"]
