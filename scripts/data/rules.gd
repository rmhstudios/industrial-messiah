## How a world is set up: its switches and measures, crews, covenants, what can be turned up or down, and the console.
extends "res://scripts/data/arms.gd"

## Rules of the world with a switch, by the name on it. A row comes with the first feature that reads the rule. No row: no switch, no
## window, no option. tests/rules/basics.gd reminds you.
static var RULES := {blades = "Blades", pranks = "Pranks", plagues = "Plagues", fruit_free = "Anyone may eat of the forbidden fruit"}
## What the word alone does not tell whoever decides about it. Not every rule needs one.
const RULE_HELP := {blades = "Friends may fight. Each player opts in.", pranks = "Players may carry, throw and sell each other. Anyone may opt out."}
## What all are told when the host changes a rule of the world: off, on. See Sim.rules.
const RULE_SAID := {blades = ["No more duels", "Friends may cross blades"], pranks = ["No more pranks", "Pranks are allowed"], plagues = ["No plagues will come", "Plagues may come"], fruit_free = ["Only the host may eat of the forbidden fruit", "Anyone may eat of the forbidden fruit"]}

## How hard a world is: beside the switches in `Sim.rules`, by the word chosen. usual: what every other number here was made for. raids and serpents: how
## strong they are, none: none comes by itself. manna: how much the fields hold and a rank asks for. goods: what building and research take.
const MEASURES := {
	raids = {name = "Raids", steps = {none = 0.0, weak = 0.5, usual = 1.0, strong = 1.5}},
	serpents = {name = "Serpents", steps = {none = 0.0, weak = 0.5, usual = 1.0, strong = 1.5}},
	manna = {name = "Manna for a rank", steps = {less = 0.6, usual = 1.0, more = 1.5}},
	goods = {name = "Goods to build and research", steps = {less = 0.5, usual = 1.0, more = 1.5}},
}
## How much manna a garden holds.
static func reserve(crew: int, planet: int, rules: Dictionary) -> float: return RESERVE * float(CREWS[crew].reserve) * pow(1.7, planet - 1) * measure(rules, "manna")
static func measure(rules: Dictionary, k: String) -> float: return MEASURES[k].steps[rules.get(k, "usual")]

## What a feature can turn up or down for everybody, see `Sim.mod`. 1 is as always. docs/architecture/world-changes.md says what each one multiplies.
const MODS := ["machines", "streams", "digging", "harvesters", "strike", "sight", "market", "pace", "run", "stores", "regrow", "research", "serpent_ears", "serpents", "raids", "contracts", "heal", "wane", "sun", "halo", "flight", "build_cost", "land_heal", "dry_gift", "day", "storm", "price", "scales", "draw"]
const FOLD := 20.0                 ## seconds to come down once nobody can fly
## The host's side of the console, see Dev. slow, quick: how the world may go. mod: how much of anything in MODS. each: things in one command, most: of a kind in the world at a time. pieces: buildings and
## pieces of rooms. goods, talents: what the stores take. small, large: of a raid. tries, wait: wrong words for rcon, and seconds until the next. words, letters, line: what one command may hold. name: letters of a world's name. lines: rows of a list.
const DEV := {slow = 0.1, quick = 10.0, mod = 10.0, each = 16, most = {harvester = 24, thopter = 8, dove = 8, eagle = 4, worm = 6, enemy = 64, beast = 48}, pieces = 30000, goods = 1000000, talents = 1e12, small = 0.1, large = 5.0,
	tries = 5, wait = 60.0, words = 16, letters = 160, line = 512, name = 40, lines = 60}

## What a crew can promise before the ark lands, one for each garden. mods: factors for keys in `MODS`. cost, chariot: what a building and a chariot
## cost there. fields: the only ones that bear manna, all of it. roam: old serpents come by, see `ROAM`.
const COVENANTS := {
	summer = {name = "Long summer", say = "Always summer, without storms. Days last three times as long, nights as before.", season = "summer", mods = {day = 3.0, storm = 0.0}},
	narrow = {name = "The narrow way", say = "Streams cost double, chariots half", cost = {belt1 = 2.0, belt2 = 2.0, belt3 = 2.0, track = 0.5, beacon = 0.5, stop = 0.5}, chariot = 0.5},
	giants = {name = "Giants in the earth", say = "Old serpents roam from the first day. Their scales sell for double.", mods = {scales = 2.0}, roam = true},
	ear = {name = "The full ear", say = "Half as many fields, each twice as rich", fields = [0, 2, 4, 7]},
	swords = {name = "Swords into plowshares", say = "No raids. Markets pay a tenth less.", mods = {raids = 0.0, price = 0.9}},
	vine = {name = "Every man under his vine", say = "Land and fields heal twice as fast. Machines gain nothing from withered land.", mods = {land_heal = 2.0, regrow = 2.0, dry_gift = 0.0}},
	tongues = {name = "Tongues of fire", say = "Machines a fifth faster, power a third dearer", mods = {machines = 1.2, draw = 1.333}},
	first = {name = "The first garden", say = "No changes"},
}
const VOTE_SHOWN := 6.0             ## seconds everybody may read who voted for what, before the next question

## What a world counts for. Every one begins as the first, and becomes the second for good once somebody else has played in it for `FLOOD.played`, see
## `Sim.roster.grow`. More hands work faster, so the garden is bigger, research costs more and raids hit harder.
const MAX_PLAYERS := 8
const CREWS := [
	{name = "Alone", players = 1, reserve = 1.0, cost = 1.0, raid = 1.0, fleet = 10},
	{name = "Together", players = 4, reserve = 2.0, cost = 2.0, raid = 1.9, fleet = 26},
	{name = "Small crew", players = 3, reserve = 1.75, cost = 1.9, raid = 1.5, fleet = 16},   # this and the next: only in saves from 0.1.0
	{name = "Full crew", players = 8, reserve = 2.6, cost = 3.8, raid = 2.4, fleet = 26},
]

## How far a crew has come.
const GUIDE_REWARD := 15.0   ## talents for a step of the guide, times its place in it
const FIELD_THIN := 0.06   ## share left in a field below which it is called empty
const FIELD_FRESH := 0.25   ## and above which that is forgotten
