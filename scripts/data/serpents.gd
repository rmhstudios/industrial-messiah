## Serpents: deep grass and the horn, riding, baskets, the old, the rogue and the crooked one, and their bellies.
extends "res://scripts/data/nature.gd"

## Deep sand: far from any rock, marked on the map. A drumstake there always calls a worm.
const DEEP_R := 60.0
const DEEPS := ["The Hollow", "Long Quiet", "Swallower", "Old Mother's Bed", "Mile of Nothing"]
const DRUM_TIME := 180.0             ## seconds a drumstake runs once wound
const DRUM_CALL := 12                ## seconds of drumming until a worm answers
const WORM_TURN := 0.9; const WORM_RIDE := 21.0; const WORM_TIRE := 150.0   ## rad/s, m/s, seconds until it throws you off

## Seconds until the first one, from one to the next and that it takes to cross. Metres: from home to where it comes and goes, how near it notices
## somebody, how near to home none comes before the rank `hunts`. From then on every second one goes for whatever is loudest.
const ROAM := {first = 300.0, every = 900.0, time = 240.0, from = 300.0, near = 60.0, shy = 200.0, hunts = 6}

## In the belly of a serpent. time: seconds until it lets go by itself. slow: its pace meanwhile, near: metres it strays from where it swallowed. harm: damage
## that frees them, horn: metres at which a ram's horn does, kneel: seconds its rider kneels for it. cough: m/s at which they fly out. seat, places: the first seat
## in there and how many. blow: seconds between blows on the wall. grace: seconds afterwards in which no serpent hurts them. slime: seconds it clings to them, drip: and drips from them. deep: metres under the ground at which a player's machine builds the belly.
const JONAH := {time = 50.0, slow = 0.5, near = 90.0, harm = 80.0, horn = 60.0, kneel = 2.0, cough = 12.0, seat = 100, places = 8, blow = 0.5, grace = 4.0, slime = 20.0, drip = 12.0, deep = 14.0}

## Seconds without feed until a pen warns and until its worm is out. empty: nobody has moved in yet.
const PEN := {warn = 180.0, out = 420.0, empty = 1e5}
const OLD_WORM := {size = 2.0, hp = 4.0, from = 480.0, bite = 28.0}

## Serpents that nobody called and that want your buildings: from which rank on, and seconds from one to the next.
const ROGUE := {rank = 4, every = Vector2(1500, 2400)}
const WORM_HP := 900.0

## The crooked serpent, see the part `serpent` and docs/designs/2026-12-30-25-serpent-design.md. big: times a serpent of the grass. ring: metres from the
## middle of its deep to the body that lies round it. near: metres from the middle within which somebody fights. empty: seconds with nobody there until it lies down again.
## hp: for one, crew: share more for each further one. body: share of a blow that lands anywhere but on the head. rung: the same while its scales are shut. mend: share
## of its health it wins back in a second, by how many of its guards nobody there can break. shy: seconds in which it leans away from whoever struck it.
## open, pinned: seconds its scales stand up after a heavy blow, and that it bears blows after one out of a dash. heal: what a dive gives back. dive: seconds between two.
## fed: share it wins a second from each line of coals, douse: metres within which a blow puts them out, coals: seconds they burn, most: how many lines.
## under, burns: share of its health below which it dives, and breathes. tame: seconds of {use}, reach: metres from its head. gifts: which breaks which guard.
const SERPENT := {big = 2.2, ring = 62.0, near = 100.0, empty = 20.0, hp = 14000.0, crew = 0.7, body = 0.5, rung = 0.05, mend = [0.0004, 0.0006, 0.03, 0.04, 0.05],
	shy = 2.5, open = 8.0, pinned = 5.0, heal = 0.04, dive = 35.0, fed = 0.0004, douse = 5.0, coals = 40.0, most = 4, under = 0.65, burns = 0.30, tame = 3.0, reach = 16.0,
	gifts = ["bed", "step", "eye", "furnace"],
	acts = {
		wake = {len = 6.0},                                                                                       # it comes up all round them. Nothing hurts yet
		circle = {len = 5.0, pace = 14.0},
		strike = {len = 4.8, aim = 0.7, hit = [1.8], lies = [1.8, 3.3], shape = ["line", 0.0, 6.0], over = 8.0, dmg = 65.0},     # its head comes down upon somebody and lies there
		sweep = {len = 3.4, aim = 0.5, hit = [1.2, 2.2], shape = ["arc", 56.0, 1.2], safe = 16.0, high = 0.9, dmg = 45.0},     # along the ground from one side to the other. Jump, or stand by its neck
		swim = {len = 2.5, legs = 4, pace = 13.0, half = 3.0, dmg = 20.0},                                                # under the ground after somebody, a new way each leg
		burst = {len = 5.5, aim = 0.2, hit = [1.8], lies = [2.5, 4.5], shape = ["spot", 7.0], dmg = 70.0},                  # up in a ring of teeth
		caught = {len = 5.0, lies = [0.5, 4.5]},                                                                   # driven up by a blow where it swam
		breathe = {len = 5.0, aim = 0.6, hit = [1.3, 3.3], shape = ["line", 60.0, 3.5], turn = 0.45, dmg = 12.0, every = 0.25},   # a flame that goes from side to side
		coil = {len = 10.0, hit = [9.0], ring = 24.0, gap = 1.0, dmg = 75.0},                                         # it closes round them. Out by the gap before it draws tight
		lay = {len = 0.0}},                                                                                     # it has bowed
	coal = 8.0, spoil = {tooth = 24, bile = 60}}
## Serpents that carry you. near: metres from a horn. come: seconds until one is there. waits: seconds it circles for its rider. again: seconds until one that dived hurt comes back.
## seats: places on the crooked one. keeps: seconds in which serpents of the grass stay away from a field it swam round, wide: metres beyond that field that still count.
const BROOD := {near = 60.0, come = 8.0, waits = 60.0, again = 300.0, seats = 8, keeps = 3600.0, wide = 70.0, hp = 6.0,
	ring = 18.0, skin = 120.0, old = 200.0,   # ring: metres round its rider for one of the usual size. skin: seconds a shed one lies. old: so near the ridden crooked one no old serpent comes
	names = ["Rahab", "Tannin", "Nehushtan", "Ophir", "Shiloah", "Bezer", "Zohar", "Jachin"]}

## What serpents hear: how loud each thing is.
const NOISE_HARVESTER_DIG := 5.0   ## a harvester that digs
const NOISE_HARVESTER := 2.0   ## and one that only stands or drives
const NOISE_GIANT := 4.0   ## a giant that does not dig, see `noise` in GIANTS for one that does
const NOISE_THUMPER := 28.0   ## a ram's horn
const NOISE_DERRICK := 1.2   ## a working derrick
const NOISE_PEN := 0.4   ## a serpent basket
const NOISE_RUN := 1.1   ## somebody who runs
const NOISE_WALK := 0.4   ## somebody who walks
const NOISE_HALO := 8.0   ## and whatever their halo adds
const HEARD_LOW := 3.0   ## metres above the ground from which nobody's feet are heard
const THREAT_LOUDEST := 14.0   ## more noise than this stirs up nothing more
const THREAT_GAIN := 0.083   ## threat a second for each unit of noise
const THREAT_EASE := 0.4   ## threat that goes in a quiet second
const THREAT_QUIET := 0.5   ## noise below which a second counts as quiet
const SERPENT_REST := 45.0   ## seconds after one came until the next may
const SERPENT_FROM := 330.0   ## metres off from which a young serpent of the grass sets out
const SERPENT_RANK_HP := 0.12   ## more health for each rank, as a share
const SERPENT_CREW_HP := 0.7   ## how much of the crew's share in raids it has in its health as well
const HORN_REACH := 8.0   ## metres from a ram's horn at which a serpent is at it
const HEARING_NEAR := 40.0   ## metres that are added to the distance when a serpent weighs one noise against another
const CIRCLE_AFTER := 6.0   ## seconds
const CIRCLE_WITHIN := 90.0   ## metres from its noise at which a serpent begins to circle
const HARVESTER_NOTICED := 130.0   ## metres from which it goes for a harvester
## Speed on the way in, in m/s: while it is still far off, and once it is near.
const SERPENT_FAR_SPEED := 15.0
const SERPENT_NEAR_SPEED := 20.0
const SERPENT_FAR := 60.0   ## metres from its goal beyond which it is far off
const SERPENT_STEER := 1.6   ## radians a second on the way in
const SERPENT_SKIRT := 2.5   ## radians a second it turns away from rock
const APPROACH_LONGEST := 70.0   ## seconds after which it gives up getting there
const APPROACH_BLOCKED := 12.0   ## seconds against rock after which it gives up
const SERPENT_RETRY := 6.0   ## seconds until another may try
const EMERGE_BITE := 1.1   ## seconds after it comes up until it bites
const EMERGE_TIME := 5.0   ## seconds it stays up
const ROGUE_KILLS := 5   ## how many an old serpent takes before it goes
const SERPENT_SEEN := 120.0   ## metres from which somebody has seen it
const CIRCLE_TURN := 0.32   ## radians a second
const CIRCLE_SPEED := 9.0   ## m/s
const CIRCLE_BUMP := 5.0   ## metres from it at which somebody on foot is hurt
const CIRCLE_HURT := 15.0   ## what that takes of their health
const CIRCLE_TIME := 32.0   ## seconds it circles before it leaves
const LEAVE_SPEED := 12.0   ## m/s
const LEAVE_TIME := 7.0   ## seconds until it is gone
const RIDE_FAR := 2000.0   ## metres of riding that make a deed
## Metres from a ridden serpent within which it runs raiders down, at the size of a young one
const TRAMPLE_REACH := 9.0
const TRAMPLE := 400.0   ## health it takes of them in a second
const TIRE_WARN := 15.0   ## seconds before it dives that its rider is told

## Its bite.
const MAW := 12.0   ## metres from a young serpent within which people are between its jaws
const MAW_GIANT := 26.0   ## and within which a giant is
const BITE_HARVESTER := 380.0   ## health a young one takes of a harvester
const BITE_SMALL := 9999.0   ## of any other small vehicle: all there is
const BITE_KEEPS := 0.25   ## share of its load a bitten harvester keeps
const BITE_KEEPS_GIANT := 0.7   ## and a giant
const BITE_DRIVER := 60.0   ## health it takes of who sat in what it ate
const BITE_RAIDER := 500.0   ## of a raider
const BITE_PLAYER := 85.0   ## of somebody on foot
const BITE_PLAYER_MOST := 95.0   ## and never more
const BITE_BUILDING := 7.0   ## metres from a young one within which buildings break, beyond their size
const BITE_BUILDING_OLD := 0.5   ## and the share of its reach for the old one
const BITE_WALLS := 420.0   ## health it takes of a building
