## Living and withered land, farming, feasts, fish, and the beasts of the field.
extends "res://scripts/data/vehicles.gd"

## Living and withered land, 0 to 1. At `alive` all gifts of the one are there, at `dry` all of the other, at `neither` none (native/src/land.rs knows
## the limits, too). more: part of crafts that give one more. fast: how much quicker machines are on withered land. lily: what dew lilies and wind flowers gain and lose.
## field: how much sooner manna is back. heal, wither: seconds from one end to the other. grove: metres it reaches, metres of full healing, how much.
## smoke: what a machine takes from the land. clean: those that take nothing. dig: the same for harvesters, with metres. mend: health a second. pilgrims: share of them that stays on withered land.
## thorn: seconds until one more grows on every `per` streams, share of them at once, speed that is left, metres a blow reaches, how far to the side (1: straight ahead), on: metres in which it does not matter where you look, all of its stream and what a lunge carries you past it. far, blow: the host believes a blow from that far, and so many at once.
const LAND := {alive = 0.65, neither = 0.45, dry = 0.25, more = 0.06, fast = 0.12, lily = 0.20, field = 0.25, heal = 600.0, wither = 240.0,
	grove = {reach = 26.0, full = 10.0, by = 0.6}, smoke = 0.8, clean = ["windtrap", "lampstand", "bakehouse"], dig = {by = 0.9, reach = 15.0, giant = 34.0}, mend = 1.0, pilgrims = 0.5,
	thorn = {every = 240.0, per = 100.0, most = 0.06, pace = 0.5, reach = 2.6, arc = 0.2, on = 1.5, far = 8.0, blow = 3}}

## Milk and honey: what grows only on living land, see the part `farm`. tend: pieces for which one visit by hand waters it, reach: metres from its side to do that, slack: from how far
## the host believes it. bees: metres from hive to blossom, full: how many blossoms a hive needs to work its fastest, alone: how fast a field or a vineyard grows without a hive, flowers: what blossoms.
## near: metres within which players are told what is ripe, every: ticks between two such words.
const FARM := {tend = 16, reach = 4.0, slack = 12.0, bees = 20.0, full = 4, alone = 0.75, flowers = ["field", "vineyard", "grove", "solar"], near = 90.0, every = 5}

## A feast. cost: what each guest eats, out of the stores. time: seconds it does them good, more: for every further guest, together: seconds after the last one sat down in which
## another still joins the same feast. pace: how fast they run, might: how hard they strike.
const FEAST := {cost = {bread = 2, wine = 1, honey = 1}, time = 600.0, more = 150.0, together = 60.0, pace = 1.08, might = 1.15,
	fish = 2, longer = 300.0}   ## how many fish a guest eats as well if there are any, and how many seconds longer the feast does everybody good then

## Fish in the rivers and lakes, see the part `fish`. full: how many there are in a shoal on living land, least: the share of them where the land neither lives nor withers. On withered land there are none.
## back: seconds until one fish has come back, twice that where the land does not live. near: metres from where you look to the middle of a shoal, net: how far one throws a net, wide: how far around the
## place it falls it takes fish, haul: how many at most, line: how far one casts a line, away: how far from the cork one may walk, slack: metres the host allows on top. bite: seconds until one bites where all
## are there, pull: how long it holds on. run: m/s from which feet frighten them, hear: from how far. coin: the chance of a coin in the mouth of one taken with a line, worth: talents.
const FISH := {full = 8, least = 0.4, back = 60.0, near = 4.5, net = 7.0, wide = 2.6, haul = 5, line = 17.0, away = 22.0, slack = 12.0, bite = Vector2(3.0, 8.0), pull = 1.1, run = 4.5, hear = 7.0, coin = 0.04, worth = 60.0,
	deep = {full = 3, back = 240.0, bite = Vector2(6.0, 14.0)},   ## the same for the shoals that only a boat reaches. They take no net
	## The one great fish of a garden. It has to be tired out. tire: how much of its strength a second of pulling takes, help: so much more for each friend in the boat, calm: what comes back while nobody pulls.
	## Of what a line bears a second of pulling takes pull, or tear while the fish runs, and slack gives it back. rests, runs: for how many seconds. drag: how hard it draws the boat, beside the oars.
	## leap: seconds between two times that it leaps, heard: metres from which one sees it.
	great = {full = 1, least = 1.0, back = 5400.0, bite = Vector2(8.0, 16.0), tire = 0.085, help = 0.5, calm = 0.02, pull = 0.14, tear = 0.75, slack = 0.5, rests = Vector2(2.4, 4.2), runs = Vector2(1.6, 3.0), drag = 0.45, leap = Vector2(40.0, 80.0), heard = 260.0}}

## A net from bank to bank. far: metres of water it crosses at most, least: at the least, full: how wide the water has to be for it to fill its fastest, apart: metres between two nets that do not take each other's
## fish, before: how far from the water it may stand.
const SEINE := {far = 40.0, least = 4.0, full = 14.0, apart = 30.0, before = 3.0}

## The beasts of the field. most: wild ones at once, all within `near` metres of somebody. alive: how much life the land they come to has. shy: metres
## they keep from machines and rooms. first: how far off they come. gone, hear: metres from everybody at which one is gone, and within which players
## are told of it. name, tame: metres. name_time: seconds to find a name. tame_time: seconds on the knees. price: raw manna.
## quiet: how near somebody may come who walks. flight: seconds they run. stroll, haste: m/s, wild and at leisure, and the most a tame one does.
## foot: no wild one sets its foot on land with less life. bare: where there is less than that, one is gone after bare_time seconds, if nobody is
## within `lost` metres. lost, stuck: metres from its person, or seconds without getting nearer, after which a tame one is put beside them.
## sits: metres from them at which it stops, and from which it gets up again. night: when they lie down and get up, share of the day. steep: metres up for a metre along that no wild one goes.
## As long as no kind has a name one of them comes to somebody by itself: after first_comes seconds, and again seconds after they went away from the one before, lets metres
## off. meets: how near it comes.
const HERD := {most = 28, near = 220.0, alive = 0.6, shy = 12.0, first = Vector2(90, 190), gone = 260.0, hear = 250.0, name = 7.0, name_time = 40.0, tame = 4.0, tame_time = 3.0, price = 5,
	quiet = 2.0, flight = 5.0, stroll = 1.2, haste = 12.5, foot = 0.45, bare = 0.5, bare_time = 60.0, lost = 60.0, stuck = 3.0, first_comes = 60.0, again = 90.0, meets = 4.0, lets = 14.0, sits = Vector2(3.0, 3.8), night = Vector2(0.80, 0.24), steep = 1.0}
## The order is the number on the wire. group: how many. run: m/s. say: told once when it is tamed, with the given name put in.
const BEASTS := {
	lamb = {group = [3, 5], run = 7.0, say = "%s follows you. Rest beside it to mend."},
	hart = {group = [2, 4], run = 11.0, say = "%s follows you. You run faster beside it."},
	fox = {group = [1, 2], run = 9.0, say = "%s follows you. On open land it finds things."},
	hare = {group = [2, 4], run = 10.0, say = "%%s follows you. It hears raids %d s early." % HELPS.hare},
	dove = {group = [3, 5], run = 11.0, say = "%s follows you. Kneel, and it shows you manna."},
	raven = {group = [1, 3], run = 11.0, say = "%s follows you. It cries before a serpent rises."},
	ass = {group = [1, 3], run = 7.0, say = "%%s follows you. It carries %d for you." % HELPS.ass},
	lion = {group = [1, 2], run = 9.0, say = "%s follows you. Raiders flinch at it."}}
## Metres from which they run: somebody who runs, a machine at work or in the air, a serpent, a raider, a blow, the hull of a crawler that stands.
const FEARS := {run = 14.0, wheels = 30.0, worm = 60.0, raider = 20.0, blow = 6.0, hull = 3.0}
## What a tame one does for its person. Metres and seconds. bed: how far from their bed it still goes to lie there. ass: how many items it carries.
## hare: how long before a raid it hears it. gear: worth 150 talents, as much as a serpent scale. rank, luck: from when on and how often the fox has
## that and not ore.
const HELPS := {bed = 40.0, ass = 60, hare = 60.0, hart = {near = 12.0, pace = 1.12}, lamb = {near = 4.0, mend = 3.0}, lion = {reach = 8.0, near = 12.0, every = 4.0},
	dove = {reach = 150.0, stay = 6.0, every = 10.0}, raven = {near = 120.0, before = 8.0},
	fox = {every = 300.0, away = 8.0, ahead = 25.0, stay = 3.0, ore = 3, gear = 19, rank = 2, luck = 0.15}}
## What native/src/herd.rs is given of these two.
static func herd_nums() -> PackedFloat32Array:
	var r := PackedFloat32Array([HERD.most, HERD.alive, HERD.shy, HERD.first.x, HERD.first.y, HERD.gone, HERD.quiet, HERD.flight, HERD.stroll, HERD.haste, HERD.foot, HERD.bare, HERD.bare_time,
		HERD.lost, HERD.stuck, HERD.sits.x, HERD.sits.y, HERD.night.x, HERD.night.y, HERD.steep, HERD.first_comes, HERD.again, HERD.meets, HERD.lets]); for k in BEASTS: var d: Dictionary = BEASTS[k]; r.append_array([d.group[0], d.group[1], d.run])
	return r
