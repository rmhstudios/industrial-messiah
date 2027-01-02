## Trade and the great houses: the market, merchants, fat and lean years, ships, contracts, favour, wrath, war and bargains.
extends "res://scripts/data/captains.gd"

const HOARD_MOST := 999999         ## as many of a good can be kept from "All" in the market
const MARKET_RECOVERY := 540.0     ## seconds for a flooded price to recover by ~63 %
const MARKET_BACK := 0.01          ## a price this near to the full one counts as back, see `World.price_back`
## Merchants camped in the garden from rank `level` on. `sample` of one item raises its price as if `lift` of its depth had not been sold, less the more
## people there are (their number to the power of `crowd`), and never above `high` of its value. They stand near to far metres from home, `apart` from where they were, on ground no more than `flat` uneven.
const CARAVAN := {level = 2, sample = 20, high = 1.25, lift = 0.9, crowd = 0.85, reach = 7.0, near = 220.0, far = 600.0, apart = 250.0, room = 7.0, flat = 1.6}
## Seven fat years and seven lean ones, foretold in a dream, for two goods the crew has `made` so many of. From rank `level` on. Seconds: first, rest until a dream may come, wake from waking to the dream, soon from
## the dream to the fat years, seven for each kind. fat, lean: times the value that is paid then. thin: how much of a good
## the market takes in the lean years before its price falls, against other times, less the more people there are (their number to the power of `crowd`).
const YEARS := {level = 3, first = Vector2(900, 1800), rest = Vector2(5400, 7800), wake = 5.0, soon = 300.0, seven = 840.0, goods = 2, made = 60, fat = 0.4, lean = 3.0, thin = 0.5, crowd = 0.3}

## Trade with the gardens of friends, see the part `harbour`. A ship has `hold` stacks of room. What comes from friends is carried ashore for `ashore`
## talents' worth in a minute at rank 0, `grows` times as much with every rank and more in a larger crew, and `heap` minutes of it are made up for at
## once. So a finished world cannot flood a new one. Nor can those goods be sold, see `Sim.economy.stock`.
const SHIPS := {hold = 8, ashore = 20.0, grows = 1.45, heap = 30.0, out = 12, friends = 16}
static func ashore(level: int, crew: int) -> float: return SHIPS.ashore * pow(SHIPS.grows, level) * float(CREWS[crew].cost)

const CONTRACT_WARN := 300.0       ## seconds before an accepted contract runs out: the crew is told, and its clock turns red

## Original great houses. comp = raid mix weights.
const HOUSES := [
	{name = "House of Hiddekel", color = Color("8f1d1d"), motto = "Thou art weighed, and found wanting.", wants = ["refined", "canned", "steel", "bread"], comp = {raider = 6, gunner = 1, champion = 2}},
	{name = "House of Gihon", color = Color("2c5aa0"), motto = "A time to keep silence.", wants = ["glass", "circuit", "core"], comp = {raider = 3, duelist = 4, saboteur = 1}},
	{name = "House of Pison", color = Color("c9a227"), motto = "The gold of that land is good.", wants = ["canned", "essence", "elixir", "wine"], comp = {raider = 3, gunner = 5}},
	{name = "House of Euphrates", color = Color("3d7a3a"), motto = "The roots break the stone.", wants = ["water", "bile", "motor", "cake"], comp = {raider = 3, saboteur = 5, duelist = 1}},
]

## What a decision of the crew stirs up in the house whose land it touches, see the part `wrath`. At first field i belongs to house i % 4, see the part `feuds`.
## Points: dig: the first manna of a load that somebody digs by hand. giant: of one a giant digs where it was set down. load: a load that an autopilot
## brings home, for all of them together never more than one point in `loads` seconds. charter. wreck: a lost harvester hooked on. stronghold: one broken. works: manna works broken.
## filled: a contract, with the rival of whoever is glad of it. failed: a contract. gift: what one takes away again. friend: what is left of all that for a friend.
## Parties: step: wrath that sends one. rest: seconds from one to the next. least, size, crew: how strong, in raiders, in shares of `raid_size`, and for each person
## more within `near` metres. delay: seconds until they are there, off: metres from which they come. lie: metres at which those who lie in wait for a wreck get up.
## cast: metres from the side of a harvester at which chains reach it, hold: seconds until they take its load. linger: seconds they look about once what they came
## for is gone, stay: seconds they are after it at the most, away: seconds they walk off. flee: metres at which an autopilot runs. pay: what is left of what one of them is worth.
## Raids: raid: wrath that sends one, more: for each further person. raid_rest: seconds from one to the next. first: seconds from rank 3 to the first. warn: seconds from full wrath to the
## horn, never less than a hare needs. wave: seconds into the fight until the second wave, wave_size: its share for each further person within `home` metres.
## fair: seconds after which one leaves its whole salvage again, less if it comes sooner: then nobody lives off raids better than when a clock sent them.
## awake: raiders that fit into the messages. never: a `raid_t` above that sends no party either.
const WRATH := {works = 12.0, dig = 16.0, giant = 25.0, load = 0.5, loads = 60.0, charter = 30.0, wreck = 15.0, stronghold = 20.0, filled = 10.0, failed = 15.0, gift = 25.0, friend = 0.5,
	step = 16.0, rest = 300.0, least = 2.0, size = 0.35, crew = 0.55, near = 150.0, delay = Vector2(20, 40), off = 120.0, lie = 30.0, cast = 3.5, hold = 180.0, linger = 30.0, stay = 240.0, away = 40.0, flee = 40.0, pay = 0.2,
	raid = 130.0, more = 0.35, raid_rest = 1800.0, first = 240.0, warn = 60.0, wave = 40.0, wave_size = 0.35, home = 120.0, fair = 3600.0, awake = 40, never = 1e6,
	say = {dig = "The %s saw your %s dig", load = "The %s has counted your loads", charter = "The %s has heard of your charter", wreck = "The %s lies in wait for what you tow", stronghold = "The %s comes to avenge its stronghold", works = "The %s comes for its manna works"}}
## What a house thinks of the crew, -100 to 100, `Sim.rep`. levels: from which number on each begins. gift: what one adds, dearer: how much more the next one to that house costs,
## cool: seconds until that falls back by a step. rival: what is good for one takes this from its rival.
## pays: contracts of a friend and of an ally, of the usual. sworn: how full the measure has to be for a sworn enemy, rest: seconds between two of their raids, large: how much larger they are.
## truce: seconds of peace after a captain has fallen. held: how much smaller a raid is for each stronghold taken from them. A share of these is spent in `Wrath`.
const BONDS := {levels = {sworn = -100.0, hostile = -60.0, neutral = -20.0, friend = 20.0, ally = 60.0}, names = {sworn = "Sworn enemy", hostile = "Hostile", neutral = "Neutral", friend = "Friend", ally = "Ally"},
	works = -6.0, dig = -3.0, giant = -5.0, load = -1.0, loads = 300.0, charter = -8.0, wreck = -4.0, stronghold = -12.0, failed = -8.0, filled = 10.0, gift = 15.0, rival = -8.0, dearer = 2.0, cool = 3600.0,
	pays = {friend = 1.15, ally = 1.3}, sworn = 0.6, rest = 1200.0, large = 1.25, truce = 10800.0, held = 0.2}

## Why a house thinks what it does, see the part `opinions`. last: a reason, by its key in `Wrath.WHY` -> seconds until it has faded away, good and bad alike. default: for the rest.
const OPINIONS := {last = {default = 7200.0, dig = 3600.0, load = 3600.0, giant = 3600.0, wreck = 3600.0, charter = 10800.0, gift = 10800.0, filled = 14400.0, bargain = 10800.0,
	war = 14400.0, treachery = 21600.0, works = 14400.0, stronghold = 14400.0, greeted = 10800.0, slighted = 10800.0, defied = 10800.0, met = 7200.0, refused = 7200.0, silence = 10800.0, stood = 10800.0, against = 10800.0, aside = 7200.0, won = 10800.0, courted = 10800.0, caught = 10800.0, captain = 21600.0, broken = 21600.0, told = 7200.0, before = 14400.0}}
## What the houses ask of the crew unasked, see the part `demands`. The greeting: `greet` seconds after rank `from`, `answer` seconds to answer it, counted as done in a world that is above rank `done` without one.
## Demands from rank `level` on: `first` seconds until the first, `every` from the end of one to the next, `time` to answer, a warning `warn` seconds before the end, `retry` if no house can ask.
## share: what is asked is worth, of a first gift. goods: share of demands that ask for goods, of which more than `made` were ever made. neutral: how much likelier a neutral house is to ask.
## The rest: points that an answer, or silence, adds to its favour. rival: what the rival of a house makes of it when you honour or defy it.
const DEMANDS := {from = 1, greet = 20.0, answer = 600.0, done = 3, level = 2, first = Vector2(300, 600), every = Vector2(1500, 2100), time = 900.0, warn = 120.0, retry = 60.0,
	share = 0.5, goods = 0.5, made = 30, neutral = 2, honour = 10.0, plain = 3.0, defy = -10.0, rival = {honour = -5.0, defy = 5.0}, give = 8.0, refuse = -6.0, silence = -12.0}
## The houses fight over fields, see the part `feuds`. From rank `level` on and after the first raid of all: `first` seconds until the first claim, `every` from the end of one to the next, `retry` if
## nothing can be claimed or a matter is open. A house never holds more than `most` fields nor less than `least`. rival: how much likelier the rival of the attacker is to be the one it claims from.
## march: seconds from the crew's answer to the end. help: what taking a side costs, of a first gift. stood, against, aside, silence: favour, the last two with both houses. won: favour more, and the
## pact `pact` for free, once the side that the crew backed has won. chance: of the attacker: even, backed more or less by whom the crew helps, field more for each field it holds more, within least and most.
## From rank `tribute_rank` on a house with `strong` fields asks for `tribute` in place of a demand, worth so much of a first gift, and is `likelier` times as likely to be the one that asks.
const FEUDS := {level = 3, first = Vector2(600, 1200), every = Vector2(2400, 3600), retry = 60.0, most = 4, least = 1, rival = 2, march = 180.0, help = 1.0, stood = 12.0, against = -12.0,
	aside = -3.0, silence = -8.0, won = 6.0, pact = "passage", chance = {even = 0.5, backed = 0.3, field = 0.05, least = 0.1, most = 0.9}, tribute_rank = 4, strong = 3, tribute = 1.0, likelier = 2}
## Envoys of the crew, see the part `envoys`. ranks: one envoy more from each of them. share: what sending one costs, of a first gift. time: seconds a job takes. court: favour for winning a house over, caught: for a
## spy who is found out. jobs: catch: the chance of that. owed: the most debts a house can owe. term: points that a debt is worth in a bargain.
const ENVOYS := {ranks = [3, 6, 9], share = 0.5, time = 1440.0, court = 7.0, caught = -10.0, owed = 3, term = 12.0,
	jobs = {
		court = {name = "Court them", catch = 0.0},
		learn = {name = "Spy on them", catch = 0.2},
		sow = {name = "Stir up a fight", catch = 0.4},
	}}
## Bargains with the houses, see the part `parley`. level: rank from which on they listen. gift: points that one first gift is worth, and `take` the same for what they pay. wants: how much more goods they want are worth to them.
## pacts: cost: points it costs them, peace by how they stand. last: seconds. from: how they must stand at least. foe: what holding back another house does to its favour. again: share of its time from which on a pact can be renewed.
## mood: points for each point of favour. fear: for each fortress held, works broken, their captain down, and the most of it. rival: their rival is your friend. oath: you broke your word, `shame` seconds long, and `broken` is what the one it was given to takes ill.
## purse: gifts' worth of talents a house has to give, back after `refill` seconds. kind: favour for a bargain, once in `calm` seconds. beg: for taking only. quit: for ending a pact.
## pays: of a contract under a trade pact. offers: seconds from one offer of theirs to the next, stands: how long it does, cheap: how much cheaper. goods: share of offers that ask for goods, of which more than `made` were ever made.
const PARLEY := {level = 2, gift = 10.0, take = 11.0, wants = 1.3,
	pacts = {
		peace = {name = "Peace", desc = "No parties and no raids from them", cost = {sworn = 30.0, hostile = 14.0, neutral = 5.0}, last = 3600.0, from = "sworn"},
		passage = {name = "Right to dig", desc = "Digging on their fields costs no favour", cost = 12.0, last = 3600.0, from = "sworn"},
		trade = {name = "Trade pact", desc = "Their contracts pay 15% more and come twice as often", cost = -4.0, last = 5400.0, from = "neutral"},
		aid = {name = "Help in raids", desc = "Their fighters come when another house raids you", cost = 12.0, last = 5400.0, from = "friend"},
		hold = {name = "Hold back a house", desc = "That house sends nobody, and thinks 10 less of you", cost = 20.0, last = 3600.0, from = "neutral"},
	},
	again = 0.25, foe = -10.0, mood = 0.2, fear = {fort = 4.0, works = 3.0, captain = 6.0, most = 15.0}, rival = -8.0, oath = -15.0, shame = 7200.0, broken = -10.0,
	purse = 1.5, refill = 7200.0, kind = 3.0, calm = 1800.0, beg = -5.0, quit = -5.0, pays = 1.15, offers = Vector2(900, 1500), stands = 600.0, cheap = 0.1, goods = 0.34, made = 30}
## War with a house, see the part `war`. arm: seconds from declaring it to its beginning. declared: where their favour is at most once it is. glad: what their rival makes of it. peace: points that peace costs them more in a war.
## treachery: an attack without a war: what it takes from their favour, and worst: where that is at most, by how they stood. others: what every other house takes ill.
## league: seconds for which those who join them stand together, joins: below which favour a house does, and their rival below hostile. share: of a raid that comes along from another house, after: seconds into the fight.
## warn: metres from works, a fortress or a gate at which one is told, again: seconds until the next time.
const WAR := {arm = 120.0, declared = -30.0, glad = 5.0, peace = 10.0, treachery = -50.0, worst = {sworn = -40.0, hostile = -40.0, neutral = -40.0, friend = -55.0, ally = -70.0}, others = -15.0,
	league = 7200.0, joins = 0.0, share = 0.5, after = 25.0, warn = 70.0, again = 600.0}
static func charter_cost(e: int, crew: int) -> float: return float(ERGS[e].charter) * float(CREWS[crew].cost)

## Contracts of the houses.
## Seconds until a house asks again
const CONTRACT_EVERY_LEAST := 300.0
const CONTRACT_EVERY_MOST := 540.0
const CONTRACT_MADE := 30   ## how many of a good have been made before a house asks for it
const CONTRACT_PLATES := 100   ## plates made before one asks for those, if it knows of nothing else
const CONTRACT_SHARE := 0.06   ## share of all that was ever made that a contract asks for
const CONTRACT_LEAST := 20.0   ## and so many more, never fewer than that
const CONTRACT_PAY := 1.6   ## times the usual price
const CONTRACT_OPEN := 600.0   ## seconds an offer stands
const CONTRACT_TIME := 1200.0   ## seconds to fill an accepted one
## Talents that a gift is worth, and how many times as much with each rank
const WORKS_GIFT := 200.0
const WORKS_GIFT_GROWTH := 2.1
