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
