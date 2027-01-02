## Friends and what they do together: callings, gestures, carrying, games, rest, marks on the map and pilgrims.
extends "res://scripts/data/trade.gd"

## Callings, see the part `callings`. Each: name, icon, by: what it grows with, gifts: what is opened at each of the three steps, hears: what happens (`Sim.happen`) that teaches it.
const CALLINGS := {
	smith = {name = "Smith", icon = "repair", by = "Building, raising and mending", gifts = ["mend", "thrift", "forge"]},
	shepherd = {name = "Shepherd", icon = "gear_hooks", by = "Calming and riding serpents, naming beasts, feeding pilgrims", gifts = ["calm", "lull", "scales"], hears = ["worm_ridden", "serpent_tamed", "named", "fed"]},
	watchman = {name = "Watchman", icon = "turret", by = "Defeating raiders, parrying, winning raids", gifts = ["might", "eyes", "ward"], hears = ["felled", "parry", "captain", "stronghold"]},
	scribe = {name = "Scribe", icon = "study", by = "Laying tablets, research, carving commandments", gifts = ["lay", "back", "learn"], hears = ["research", "commanded"]},
	husbandman = {name = "Farmer", icon = "field", by = "Tending what grows, and feasts", gifts = ["tend", "glean", "feast"], hears = ["feast"]},
	pilot = {name = "Pilot", icon = "harvester", by = "Driving, digging and flying", gifts = ["drive", "dig", "hull"]},
}
## What a gift is: [its number, what everybody else has, its words].
const GIFTS := {
	mend = [28.0, MEND_REACH, "Mend everything within %d m"], thrift = [0.5, 1.0, "Mending costs half"], forge = [20.0, 0.0, "Damage within %d m of you mends by itself"],
	calm = [60.0, 0.0, "Calm a serpent within %d m"], lull = [120.0, 300.0, "Calm another after %d s"], scales = [2.0, 0.0, "Each serpent you calm leaves %d scales"],
	might = [1.1, 1.0, "Strike a tenth harder"], eyes = [1.25, 1.0, "Watching eyes within 30 m of you strike a quarter harder"], ward = [0.8, 1.0, "You take a fifth less damage"],
	lay = [330.0, TABLET.reach, "Lay tablets from %d m"], back = [120.0, TABLET.back, "Take back a tablet for %d s"], learn = [0.9, 1.0, "Your research costs a tenth fewer talents"],
	tend = [8.0, FARM.reach, "Tend from %d m"], glean = [0.25, 0.0, "A harvest by hand gives a quarter more"], feast = [1.5, 1.0, "Feasts you join last 50% longer"],
	drive = [1.2, 1.0, "Your harvester drives a fifth faster"], dig = [1.2, 1.0, "It digs a fifth faster while you drive it"], hull = [0.5, 1.0, "Serpent bites do it half the damage"],
}
## steps: what has to be learned for each step. pace: how much can be learned in a minute, bank: how much of that is saved up. bed: metres from one to change. post: metres round a
## watchman. metres: driven for one point, digs: points a second for digging. hint: seconds until somebody without a calling hears of them. most: people remembered. teach: points for what happens.
const CALLING := {steps = [0.0, 80.0, 320.0], pace = 4.0, bank = 12.0, bed = 8.0, post = 30.0, metres = 150.0, digs = 0.04, hint = 30, most = 512,
	teach = {built = 1.0, raised = 0.3, worm_ridden = 5.0, serpent_tamed = 40.0, named = 4.0, fed = 3.0, felled = 1.5, parry = 0.5, captain = 12.0, stronghold = 12.0, raid_won = 10.0, research = 8.0, commanded = 4.0, feast = 6.0}}

## The seventh day. every: days from one to the next. clock, till: the hours between which the crew is asked. Seconds: ask to answer, rest. bless: how much faster
## machines run until the next one, for whoever rested to the end. late: with fewer seconds left nobody asks any more whether to work on.
const SABBATH := {every = 7, clock = 0.27, till = 0.75, ask = 60.0, rest = 300.0, bless = 1.08, late = 15.0}

## The games of that day. Seconds: call to come together, soon when everybody has, set to stand in place, cover to hide, most a game may last. Metres: ring how far
## out the gates lie at least, wide a gate's half, from and to how large the ring of the derby is and how small it gets in `over` seconds,
## start where they stand in it, reach how near two harvesters push, area how far from home one may hide, for `out` seconds more. foes: who
## drives when somebody is alone. back: how much of a blow springs back, heavy: weight with the drum lowered, loose: seconds without grip after one.
## near: metres from a gate that the host still believes, last: seconds the others have after the first is home, wait: at most, for whoever the
## line cut off. agree: the same metres for a find, apart: how fast two may have run from each other since, in m/s.
## see, look, touch: how near a seeker finds somebody, for how long they look, and how near without looking. least: players. size: of a young serpent.
## The contest: apart between the two bases, take and home how near a banner is taken and brought, wins points that end it, slack and pace (m/s) what the host
## allows beyond that for somebody who has walked on.
const GAMES := {call = 20.0, soon = 3.0, set = 3.0,
	race = {name = "Serpent race", gates = 8, ring = 150.0, wide = 14.0, near = 40.0, last = 1.0, wait = 10.0, most = 150.0, size = 0.6},
	derby = {name = "Harvester derby", from = 45.0, to = 15.0, over = 90.0, most = 150.0, foes = 3, start = 0.7, reach = 5.6, back = 0.3, heavy = 1.6, loose = 0.8},
	hide = {name = "Hide and seek", cover = 25.0, most = 180.0, area = 60.0, out = 5.0, see = 5.0, look = 0.7, touch = 1.2, least = 2, agree = 8.0, apart = 12.0},
	contest = {name = "Contest of houses", least = 2, most = 240.0, apart = 44.0, wins = 3, take = 2.0, home = 3.0, slack = 4.0, pace = 10.0}}
const LENT := ["young", "lent"]   ## `sub` of the serpents and harvesters of a game: nobody owns them, and no other rule sees them

## A friend on the shoulder. reach: metres to lift from. pace: times the carrier's walk. kicks, most: what frees them, presses or seconds. rest: seconds until
## anybody may lift them again after the first prank, twice as long after each one that follows, longest at most, until they had forgive seconds of peace. throw: m/s ahead and up. silver, again: talents for a friend, and seconds until the same one is worth any. gone, height, fall:
## seconds until they fall from the sky, metres they fall, and seconds that takes. tower: metres from it that still count.
## blame: seconds a throw is remembered for the sale. spit: m/s up at a
## machine's mouth. stand: seconds in a stream before one can stand up. dry: seconds after such a mouth in which no stream takes them.
const CARRY := {reach = 2.2, pace = 0.7, help = 0.85, kicks = 6, most = 8.0, rest = 6.0, longest = 96.0, forgive = 60.0, throw = Vector2(11, 6), silver = 20, again = 120.0, gone = 3.0, height = 60.0, fall = 2.5, tower = 6.0, blame = 120.0, spit = 5.0, stand = 0.5, dry = 2.0}
## What somebody who was not here is told, see the part `away`. least: seconds of world time they were gone at the least. sat: seconds after coming in which going again changes nothing.
## people: records that are kept. techs, kinds, giants, by (names): entries of one record, n: the highest count. deeds: shown behind a name. worth: what one of a deed weighs when names are sorted.
const AWAY := {least = 600.0, sat = 60.0, people = 32, techs = 40, kinds = 24, giants = 4, by = 16, n = 1000000, deeds = 4, worth = {built = 1.0, felled = 3.0, slain = 25.0, found = 20.0, raised = 8.0, sold = 0.01, fell = 0.5}}
## A light where somebody points. life: seconds it stands, most: that many in `per` seconds, reach: metres, never more than one sees.
const BECKON := {life = 8.0, most = 3, per = 10.0, reach = 300.0}
## The wheel of signs, in its order, clockwise from the top. time: seconds each lasts, 0: until you move. The same as `LASTS` in figures.rs,
## and no more than a clip of the crowd holds. reach: how far the mouse goes to choose, and how far it must have gone.
const GESTURES := {names = ["Wave", "Nod", "Bow", "Cheer", "Beckon", "Sit"], time = [1.9, 1.4, 1.9, 1.8, 1.8, 0.0], reach = 100.0, least = 28.0}
## The byte of each sign, in the order of `GESTURES.names`, in the place of what only a weapon can do. Here, for the host checks it. The same as in figures.rs.
const SIGN := {WAVE = 16, NOD = 17, BOW = 18, CHEER = 19, CALL = 20, REST = 21}

## Golden bells. cost: what gives `most` of them. pin: metres from behind a friend, back: the least cosine between the way they look and the way to them. hear: metres at
## which people hear them. noise: how loud they are to serpents. time: seconds until they fall off, call: seconds of steps on open ground that bring a serpent, kneel: seconds on the knees that take them off.
## spare: health a serpent leaves whoever wears them.
const BELLS := {cost = {plate = 2}, most = 3, pin = 1.6, back = 0.3, hear = 40.0, noise = 8.0, time = 180.0, call = 90.0, kneel = 2.0, spare = 25.0}

## The tent in the field, see the part `tent`. All in metres. reach: from its side to whoever makes it theirs. rises: a serpent that comes up so near
## flattens it, passes: so near does a rogue one that only goes by. raiders: a party that comes so near goes for it.
const TENT := {reach = 6.0, rises = 16.0, passes = 7.0, raiders = 45.0}
## Whoever falls beside a friend. soon: seconds until they are up in their bed if nobody can come, and until a serpent lets go of everybody when all are swallowed, wait: if somebody can. bed, home: metres from a bed and from the
## cottage where they are called forth. kneel, here: seconds a friend kneels for that, and to raise them where they fell. reach: metres from the body, clear: no enemy
## may stand so near it. hp, hp_here, share: health they rise with, and what is left of the pack where they fell. linen: seconds they wear it. offer: seconds until waking
## is offered, or a key meant for the fight would give up the body. How fast somebody carries them: CARRY.help. slack: metres the host allows for the line.
const LAZARUS := {soon = 8.0, wait = 120.0, bed = 8.0, home = 14.0, kneel = 2.0, here = 10.0, reach = 2.2, clear = 12.0, hp = 60.0, hp_here = 25.0, share = 0.5, linen = 60.0, offer = 1.0, slack = 1.5}

## Pins on the map: how many the crew has and each player for themselves, letters in a name, and the signs to choose from, by their names in `UI.SIGNS`.
const PINS := {most = 40, own = 20, letters = 24, signs = ["flag", "star", "warn", "home", "dig", "fight", "drop", "eye"], near = 10.0}   ## near: metres at which one that you follow is reached
## Tasks in the crew's own words: open ones at most, letters in one, finished ones that stay, lines of yours on the screen. near: as for pins.
const TASKS := {most = 40, letters = 60, done = 12, shown = 3, near = 10.0}

## The pilgrims as people. top: no name holds more points, or a long day of feeding would lead for hours. What a deed gives beyond it is taken from the others, and nobody falls further below nothing. near: metres from a shrine within which they see a parry or are fed, the other deeds they are told of. lead: points ahead of everybody else that make
## them follow somebody. half: seconds until a deed counts half. call: metres from which a shrine's `each` join, `most` in all. Seconds: time they follow, rest after that,
## pause after any other end, every between two loads, fed until a shrine eats again, told between two lines on what they carried, wave from the first row to the last. foe, alarm: metres to a raider or serpent, from
## whom they follow and from a shrine. gone: how alive the land of a shrine must be for them to stay. They come where all ten do, see `Land.house`. withered: where they follow nobody. help: so many
## carry, to a store within `reach` metres more than its own. feed: pots. sing: the hours of the day.
const MULTITUDE := {top = 100.0, near = 60.0, lead = 10.0, half = 1200.0, call = 30.0, most = 50, each = 10, time = 720.0, rest = 180.0, pause = 10.0, foe = 40.0, alarm = 60.0,
	gone = 0.35, withered = 0.25, help = 10, reach = 80.0, every = 2.0, feed = 10, fed = 120.0, told = 10.0, wave = 1.5, sing = Vector2(0.74, 0.88),
	points = {raid_won = 30.0, felled = 10.0, parry = 2.0, worm_ridden = 20.0, rank = 25.0, called = 25.0, fed = 15.0, plague = 10.0, sold = -20.0, goat = -30.0}}
