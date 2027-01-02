## Enemies, how they fight and raid, their leaders, and the watchmen who come along.
extends "res://scripts/data/serpents.gd"

## shield: fast attacks bounce off, slow heavy attacks get through. lead: leads a raid of the house with that number. thing: nobody, it is only in the way, see `Raids`.
const ENEMIES := {
	raider = {name = "Raider", hp = 60.0, dmg = 11.0, speed = 4.6, range = 2.4, wind = 0.55, cd = 1.5, shield = false, cost = 1.0},
	duelist = {name = "Shrouded duelist", hp = 85.0, dmg = 16.0, speed = 4.2, range = 2.6, wind = 0.6, cd = 1.7, shield = true, cost = 2.0},
	gunner = {name = "Dart gunner", hp = 45.0, dmg = 8.0, speed = 4.0, range = 22.0, wind = 0.8, cd = 2.2, shield = false, cost = 1.6},
	saboteur = {name = "Saboteur", hp = 50.0, dmg = 20.0, burn = 90.0, speed = 6.0, range = 2.6, wind = 1.6, cd = 3.0, shield = false, cost = 1.8},
	champion = {name = "Champion of wrath", hp = 420.0, dmg = 30.0, speed = 3.6, range = 3.2, wind = 0.9, cd = 2.0, shield = true, cost = 6.0, firm = true},
	chief0 = {name = "Breaker of gates", hp = 540.0, dmg = 24.0, speed = 3.6, range = 3.2, wind = 0.9, cd = 2.0, shield = true, cost = 8.0, lead = true},
	chief1 = {name = "Thief in the night", hp = 440.0, dmg = 22.0, speed = 4.6, range = 2.8, wind = 0.7, cd = 1.5, shield = true, cost = 8.0, lead = true},
	chief2 = {name = "Master of the bow", hp = 480.0, dmg = 12.0, speed = 4.0, range = 22.0, wind = 0.7, cd = 1.8, shield = false, cost = 6.0, lead = true},
	chief3 = {name = "Layer of snares", hp = 480.0, dmg = 24.0, burn = 80.0, speed = 5.4, range = 2.8, wind = 1.3, cd = 2.6, shield = false, cost = 6.0, lead = true},
	cover = {name = "Shield on wheels", hp = 140.0, dmg = 0.0, speed = 4.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 1.0, firm = true, thing = true},
	## a captain is an enemy to every weapon, the rest of him is in CAPTAINS. His health here is out of reach, so that nobody's own machine decides that he falls
	agag = {name = "Agag", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	agag_shade = {name = "Shrouded one", hp = 10.0, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 0.0, firm = true, captain = true},
	og = {name = "Og of Bashan", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	tubal = {name = "Tubal-cain", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	nimrod = {name = "Nimrod", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	works = {name = "Manna works", hp = 600.0, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 1.0, firm = true, thing = true, girth = 4.0},   # last: see `Wire.SUBS`. It stands still, see the part `diggings`, which has its `hp` by field. girth: metres from its middle at which a blow meets it
}

## Who leads each house, see the part `leaders`. Each has one of the `aims`, all four different in one garden, and two `traits`, never both of a pair (`against`), which nobody knows at first.
## does: a key of BONDS -> how many times that counts with him, "lower" stands for every deed that lowers what he thinks of you. word: chance that he keeps his word, nerve: how willing he is to go to war,
## each as given here unless a trait says another. In `does`, "heal" is how fast wrongs are forgotten, see OPINIONS. deals: a row of `Parley.weigh` -> how many times it is worth to him.
## broke: when he breaks a pact, as a share of its time. proven: pacts that a faithful one keeps to the end until that is known. notice: deeds that touch a trait until it is known. learned: what the crew is told then.
const LEADERS := {notice = 3, word = 0.8, nerve = 1.0, broke = Vector2(0.3, 0.8), proven = 2, learned = "Now you know the leader of the %s better: %s",
	aims = {
		hoard = {name = "Hoarder", text = "Filled contracts please him more, gifts less.", does = {gift = 0.5, filled = 1.5}, deals = {goods = 1.25, give = 0.85}},
		land = {name = "Landholder", text = "He resents charters and digging on his land more.", does = {charter = 1.5, dig = 1.25, giant = 1.25, load = 1.25}, deals = {passage = 1.5}},
		honour = {name = "Man of honour", text = "Broken works, broken strongholds and failed contracts anger him more.", does = {works = 1.5, stronghold = 1.5, failed = 1.5}, deals = {oath = 1.5}},
		splendour = {name = "Lover of splendour", text = "Gifts please him more, filled contracts less.", does = {gift = 1.5, filled = 0.75}, deals = {give = 1.15}}},
	traits = {
		greedy = {name = "Greedy", text = "Gifts please him more.", against = "proud", does = {gift = 1.5}},
		proud = {name = "Proud", text = "Gifts please him less.", against = "greedy", does = {gift = 0.5}},
		faithful = {name = "Faithful", text = "He nearly always keeps his word.", against = "faithless", word = 0.98},
		faithless = {name = "Faithless", text = "He breaks his word as often as he keeps it.", against = "faithful", word = 0.5},
		vengeful = {name = "Vengeful", text = "Wrongs anger him more and are forgotten slowly.", against = "forgiving", does = {lower = 1.25, heal = 0.5}},
		forgiving = {name = "Forgiving", text = "Wrongs anger him less and are soon forgotten.", against = "vengeful", does = {lower = 0.75, heal = 2.0}},
		bold = {name = "Bold", text = "His house raids sooner.", against = "cautious", nerve = 1.3},
		cautious = {name = "Cautious", text = "His house waits longer before it raids.", against = "bold", nerve = 0.7}}}

## How raiders fight, see native/src/foes.rs. firm: seconds in which a slow blow does not stagger again whom one has staggered.
## guard: quick blows in a row that make a raider raise theirs, up: seconds it stays up, open: seconds they are open after it. aside: metres they step from a slow blow they see coming,
## again: seconds until they can once more. ring: how many strike at one person at once, the others go round to the back at `round` metres.
const FIGHT := {firm = 4.0, guard = 2, up = 1.1, open = 0.9, aside = 2.4, again = 5.0, ring = 2, round = 4.5}
## How each house attacks, by its number: way: see `Raids.WAYS`. Leaders come from rank `lead` on. toll: seconds to pay, price: of what a gift costs. ally: seconds until those who help are there, and how many.
## warn: seconds from the horn to the raiders. front: share of a siege that walks ahead with halos. behind: archers for each shield on wheels, covers: how many of those at most.
## Ambush: near: seconds from setting out to the blow, no horn tells of them, low: the last of these, in which lamps within `dim` metres burn low. night: hours between which they set out,
## dawn: when they flee, wait: seconds they wait for a night at most. off: metres from whom they hunt to where they rise. few: how large they are if nobody is at home, ambush: if somebody is.
const RAIDS := {lead = 5, way = ["wall", "hunt", "shoot", "sap"], toll = 60.0, price = 1.5, ally = 20.0, allies = Vector2i(2, 4), warn = 45.0, front = 0.4, behind = 4, covers = 4,
	near = 60.0, low = 12.0, dim = 32.0, night = Vector2(0.78, 0.10), dawn = 0.25, wait = 1200.0, off = 38.0, few = 0.6, ambush = 0.75, leave = 20.0,
	last = 420.0,   ## seconds a raid lasts at most
	alone = 0.7, crew = 0.3,   ## size of a raid: so much of it always, and so much for a crew of the usual size
	great = 2.2,   ## how large the great one is
	far = 215.0,   ## metres from the middle where they set out
	dusk = 0.75,   ## hour at which day ends for those who flee at dawn
	salvage = 27.0, salvage_rank = 21.0,   ## talents for a broken raid by its budget, and more with the square of the rank
	salvage_cost = 0.5,   ## share of how dear building is that the salvage follows
	many = 25,   ## broken raids for the achievement
	price_step = 10.0,   ## talents a toll is rounded to
	late = 2.0,   ## seconds after the time to pay until they will not wait
	spread = 22.0, ambush_spread = 5.0, sap_spread = 6.0,   ## metres they are strewn about where they come from: usually, in an ambush, when they come to wreck
	sap_groups = Vector2i(3, 4), sap_big = 12.0,   ## groups that come to wreck: few, and many from this budget on
	hunted = 3,   ## places at most an ambush rises at
	lead_room = 4, lead_share = 0.5, lead_spread = 3.0,   ## a leader comes if more than this many can still be awake, he costs at most this share of the budget, metres
	shooters = 0.4,   ## share of the budget taken to be archers, for the count of shields
	flee = 6.0, turn = 7.0,   ## m/s they flee with and radians a second they turn
	## A siege: how many walk in one row at least, metres from one to the next and from row to row.
	rows = {wide = 4, side = 2.0, back = 3.0},
	## Shields on wheels. ahead: metres they rise ahead of the archers, spread: strewn about. sight: metres they see somebody to shield against.
	## front: metres the front of the archers counts for, least and most, lead: more ahead of it, way: share of the way to the mark at most. apart: metres from one to the next.
	wheels = {ahead = 14.0, spread = 8.0, sight = 26.0, front_least = 1.0, front_most = 6.0, lead = 2.5, way = 0.6, apart_least = 2.8, apart_most = 5.0, speed = 5.0, turn = 2.0},
	## Friends. One more of them for each `ranks` ranks above `rank`. from: metres from home where they rise, back: metres they go when it is over. reach: metres, pause: seconds between blows, pace: m/s.
	## wait: seconds more they stay while somebody is within `unseen` metres.
	friends = {rank = 3, ranks = 5, from = 30.0, back = 90.0, hp = 160.0, rank_hp = 16.0, reach = 2.6, pause = 1.2, harm = 18.0, rank_harm = 2.5, pace = 5.2, wait = 40.0, unseen = 40.0}}
## Raiders' worth of trouble for one person at a rank. Two come to look at a newcomer, three at rank 3, a finished planet draws two dozen.
## The prayer before a raid, see the part `prayer`. hold: seconds on the knees, near: metres from home, late: seconds of an ambush in which one still can. ward: how much less
## harm, might: how much harder a blow, more: what each friend who prayed adds to both, most: all of them together.
const PRAYER := {hold = 8.0, near = 120.0, late = 20.0, ward = 0.15, might = 0.1, more = 0.03, most = 0.09}
## The sword of light. rest: seconds until the same player can call it again, crew: more of them for every friend. reach: metres. fall: seconds from the call to the blow. great: the
## share it takes of the health of champions, leaders and shields on wheels, captain: a blow against a captain. near: metres in which others lose their footing, next: in which it takes another when he fell before it.
const SWORD := {cost = {refined = 10}, rest = 30.0, crew = 4.0, reach = 45.0, fall = 0.55, great = 0.35, captain = 120.0, near = 4.0, next = 8.0}
static func raid_size(rank: int) -> float: return 3.0 + (rank - 3) * (1.6 if rank > 3 else 0.5)

## Watchmen who come along, see the part `watchmen`. reach: from the tower one takes them, slack: what the line adds. fight: how far from their friend they go for somebody, close: for one who sits and has seen nobody.
## jump: from so far behind they are set down `behind` metres after their friend, and on the way home where nobody is within `unseen`. hurry: m/s when they have fallen behind. again: seconds until a fallen one stands at the tower.
## answer: seconds between the blows of an enemy who has nobody else within `answer_far` metres.
const WATCH := {reach = 3.5, slack = 2.0, fight = 20.0, close = 8.0, jump = 60.0, behind = 14.0, unseen = 50.0, hurry = 9.5, again = 120.0, answer = 2.5, answer_far = 3.5}

## Raiders: how they move and strike.
const SAPPER_SIGHT := 6.0   ## metres at which one that is out to wreck notices somebody
const RAIDER_SIGHT := 26.0   ## and any other
const RAIDER_RANK_HARM := 0.045   ## harder they strike for each rank, as a share
const SHOT_FROM := 6.0   ## a reach beyond this many metres is a shot, below it a blow by hand
const SHOT_AIM := 0.985   ## how straight one has to stand before a shot to be met: cosine
const BLOW_ARC := 0.4   ## and before a blow by hand
const RAIDER_STRETCH := 0.6   ## metres their blow reaches beyond their reach
const SHOT_WALLS := 0.5   ## share of its harm a shot does to a building
const SAPPER_SELF := 25.0   ## health a saboteur loses with each blow
const HEAVY_HELD := 0.25   ## seconds of a held heavy blow within which raiders still see it coming

## The watchmen of a tower.
const GUARD_SIGHT := 70.0   ## metres from which one goes for an enemy
const GUARD_POST := 6.0   ## metres from the tower at which each stands
const GUARD_TURN := 7.0   ## radians a second
const GUARD_REACH := 2.6   ## metres
const GUARD_PAUSE := 1.2   ## seconds from one blow to the next
## Harm of a blow, and more for each rank
const GUARD_HARM := 16.0
const GUARD_RANK_HARM := 2.0
const GUARD_PACE := 5.2   ## m/s
const GUARDS_EVERY := 20.0   ## seconds until a tower that lacks a watchman gets another
## Health of a watchman, and more for each rank
const GUARD_HP := 120.0
const GUARD_RANK_HP := 12.0

## Watching eyes and balm.
const EYES_LEAST := 0.12   ## share of its strength an eye keeps without anything it needs
const EYES_RANK := 0.06   ## harder they strike for each rank, as a share
const BALM_BUILDING := 12.0   ## health a second that balm gives a building
const BALM_HARVESTER := 10.0   ## and a harvester

## What a blow does to them, and what they leave.
const ROW_GAP := 1.5   ## seconds after which the next quick blow begins a new row
const REEL_PARRIED := 2.5   ## seconds a parried raider cannot strike
const REEL_HIT := 0.9   ## and one that is only struck
## Talents for a raider, and more with the square of the rank
const BOUNTY := 4.0
const BOUNTY_RANK := 3.0
const SCALES := 6   ## serpent scales a serpent leaves
const SCALES_RANK := 4.0   ## from twice this rank it leaves more
const BILE_EACH := 6   ## gall for each scale
